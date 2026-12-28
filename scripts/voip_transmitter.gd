class_name VoipTransmitter
extends Node

## Industry-standard VOIP capture pipeline backed by native C++ TwoVoIP
## (libopus 1.5.2 + RNNoise neural denoiser + SpeexDSP resampler & AGC) and
## direct AudioServer hardware microphone pulling (`get_input_frames`).

signal control_packet_ready(packet: PackedByteArray)
signal audio_packet_ready(packet: PackedByteArray)
signal level_updated(db: float, rms: float, speech_prob: float, is_transmitting: bool)
signal capture_state_changed(active: bool, err: int)

enum VoiceMode { PUSH_TO_TALK, OPEN_MIC, ALWAYS_ON }

const OPUS_SAMPLE_RATE: int = 48000
const OPUS_FRAME_MS: int = 20
const OPUS_CHUNK_SAMPLES: int = 960  # 48000 * 20 / 1000
const OPUS_CHANNELS: int = 1
const OPUS_BITRATE: int = 24000
const OPUS_COMPLEXITY: int = 5
const OPUS_INBAND_FEC_PERC: int = 15

const LEAD_TIME_SEC: float = 0.04        # 40ms lookback captures initial plosives without network burst
const HANG_TIME_SEC: float = 0.35        # 350ms Discord-style tail hold after speech stops
const PTT_RELEASE_TAIL_SEC: float = 0.15 # 150ms tail prevents chopping last syllable on PTT release
const LOUD_SPIKE_FRAMES_REQUIRED: int = 2 # 40ms debounce ignores single-frame key/desk spikes
const AUTO_FLOOR_INIT_DB: float = -50.0
const AUTO_FLOOR_MIN_DB: float = -62.0
const AUTO_FLOOR_MAX_DB: float = -30.0
const AUTO_THRESHOLD_MARGIN_DB: float = 7.0
const AUTO_THRESHOLD_MIN_DB: float = -48.0
const AUTO_THRESHOLD_MAX_DB: float = -22.0
const INPUT_GAP_THRESHOLD_SEC: float = 0.35
const TIMESTAMP_HISTORY_SEC: float = 1.0

@export var preview_only: bool = false

var voice_mode: VoiceMode = VoiceMode.OPEN_MIC
var is_muted: bool = false
var ptt_held: bool = false
var mic_threshold_db: float = -36.0
var mic_sensitivity: float = 1.0
var auto_sensitivity_enabled: bool = true

var _encoder: TwovoipOpusEncoder = null
var _chunk_prefix: PackedByteArray = PackedByteArray()
var _configured_input_rate: int = 0
var _capture_active: bool = false
var _capture_starting: bool = false
var _resume_flush_pending: bool = false
var _app_paused: bool = false
var _input_recovery_needed: bool = false
var _input_recovery_cooldown: float = 0.0
var _android_mic: Object = null
var _use_android_plugin: bool = false

var _currently_talking: bool = false
var _opus_stream_count: int = 0
var _opus_frame_count: int = 0
var _frame0_usec: int = 0
var _talking_start_sec: float = 0.0
var _talking_sum_squares: float = 0.0

var _vad_hold_timer: float = 0.0
var _noise_floor_db: float = AUTO_FLOOR_INIT_DB
var _loud_spike_frames: int = 0
var _ptt_tail_timer: float = 0.0
var _input_chunk_number: int = -1
var _input_chunk_times_usec: PackedInt64Array = PackedInt64Array()

var _last_db: float = -80.0
var _last_rms: float = 0.0
var _last_speech_prob: float = 0.0


func _ready() -> void:
	set_process(false)
	_chunk_prefix = TwoVoipPacket.make_sequence_chunk_prefix()


func _exit_tree() -> void:
	stop_capture()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if OS.get_name() == "Android" and _capture_active:
			_app_paused = true
			if _currently_talking:
				_end_talk_episode()
			if not _use_android_plugin:
				AudioServer.set_input_device_active(false)
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		# Reset any in-flight episode after mobile background/suspend so clock doesn't jump.
		_app_paused = false
		_resume_flush_pending = true
		if _capture_active and not _use_android_plugin:
			var err: Error = AudioServer.set_input_device_active(true)
			if err != OK:
				_input_recovery_needed = true
				_input_recovery_cooldown = 0.35


## Decodes little-endian signed 16-bit mono PCM bytes into stereo float frames.
static func decode_pcm16_to_stereo(pcm: PackedByteArray) -> PackedVector2Array:
	var n: int = pcm.size() >> 1
	var out := PackedVector2Array()
	if n <= 0:
		return out
	out.resize(n)
	for i in range(n):
		var s: float = float(pcm.decode_s16(i * 2)) / 32768.0
		out[i] = Vector2(s, s)
	return out


## Starts OS hardware microphone capture and initializes native Opus/RNNoise DSP.
func start_capture() -> void:
	if _capture_active or _capture_starting:
		return
	if not ClassDB.class_exists("TwovoipOpusEncoder"):
		push_warning("VoipTransmitter: TwovoipOpusEncoder native extension unavailable.")
		capture_state_changed.emit(false, ERR_UNAVAILABLE)
		return

	_capture_starting = true
	if OS.get_name() == "Android":
		var granted: PackedStringArray = OS.get_granted_permissions()
		if not granted.has("android.permission.RECORD_AUDIO"):
			if not OS.request_permission("android.permission.RECORD_AUDIO"):
				var res: Array = await get_tree().on_request_permissions_result
				if res.size() < 2 or not bool(res[1]):
					push_warning("VoipTransmitter: Android RECORD_AUDIO permission denied.")
					_capture_starting = false
					capture_state_changed.emit(false, ERR_UNAUTHORIZED)
					return

	if OS.get_name() == "Android":
		if Engine.has_singleton("AndroidMicCapture"):
			_android_mic = Engine.get_singleton("AndroidMicCapture")
			var started: bool = bool(_android_mic.call("startCapture", OPUS_SAMPLE_RATE))
			if not started:
				push_warning("VoipTransmitter: AndroidMicCapture.startCapture failed.")
				_android_mic = null
				_use_android_plugin = false
				_capture_starting = false
				capture_state_changed.emit(false, ERR_CANT_OPEN)
				return
			_use_android_plugin = true
		else:
			push_warning("VoipTransmitter: AndroidMicCapture plugin unavailable; skipping mic capture on Android to avoid Godot OpenSL #125545 crash.")
			_android_mic = null
			_use_android_plugin = false
			_capture_starting = false
			capture_state_changed.emit(false, ERR_UNAVAILABLE)
			return
	else:
		var err: Error = AudioServer.set_input_device_active(true)
		if err != OK:
			push_warning("VoipTransmitter: AudioServer.set_input_device_active(true) returned %s." % error_string(err))
			_capture_starting = false
			capture_state_changed.emit(false, err)
			return

	var ok: bool = _init_encoder()
	_capture_starting = false
	_capture_active = ok
	if ok:
		set_process(true)
		var src_label := "AndroidMicCapture" if _use_android_plugin else "Direct hardware pull"
		print("VoipTransmitter: %s started (%d Hz -> %d Hz Opus/RNNoise/AGC)." % [
			src_label, _configured_input_rate, OPUS_SAMPLE_RATE
		])
	elif _use_android_plugin and _android_mic != null:
		_android_mic.call("stopCapture")
		_android_mic = null
		_use_android_plugin = false
	elif not _use_android_plugin:
		AudioServer.set_input_device_active(false)
	capture_state_changed.emit(ok, OK if ok else ERR_CANT_CREATE)


## Ends any open speech stream and shuts down hardware microphone capture.
func stop_capture() -> void:
	set_process(false)
	if _currently_talking:
		_end_talk_episode()
	if _capture_active:
		if _use_android_plugin:
			if _android_mic != null:
				_android_mic.call("stopCapture")
		else:
			AudioServer.set_input_device_active(false)
	_use_android_plugin = false
	_android_mic = null
	_capture_active = false
	_capture_starting = false
	_app_paused = false
	_input_recovery_needed = false
	_input_recovery_cooldown = 0.0
	capture_state_changed.emit(false, OK)


func _trigger_input_recovery() -> void:
	if _currently_talking:
		_end_talk_episode()
	_input_recovery_needed = true
	_input_recovery_cooldown = 0.35


func _get_safe_input_buffer_len() -> int:
	if AudioServer.has_method("get_input_buffer_length_frames"):
		return int(AudioServer.get_input_buffer_length_frames())
	return 4096


func _safe_pull_input_frames(requested: int) -> PackedVector2Array:
	if requested <= 0 or not _capture_active or _app_paused:
		return PackedVector2Array()
	if _use_android_plugin and _android_mic != null:
		var pcm: PackedByteArray = _android_mic.call("readFramesPcm16", requested)
		if pcm.size() != requested * 2:
			return PackedVector2Array()
		return decode_pcm16_to_stereo(pcm)
	var buf_len: int = _get_safe_input_buffer_len()
	if buf_len <= 0:
		_trigger_input_recovery()
		return PackedVector2Array()
	var avail: int = AudioServer.get_input_frames_available()
	if avail <= 0:
		return PackedVector2Array()
	if avail >= buf_len or requested >= buf_len:
		_trigger_input_recovery()
		return PackedVector2Array()
	var pull_n: int = mini(requested, mini(avail, buf_len - 1))
	if pull_n <= 0:
		return PackedVector2Array()
	return AudioServer.get_input_frames(pull_n)


func _safe_drain_input_frames() -> void:
	if _use_android_plugin and _android_mic != null:
		_android_mic.call("clearBuffer")
		return
	var buf_len: int = _get_safe_input_buffer_len()
	if buf_len <= 0:
		_trigger_input_recovery()
		return
	var avail: int = AudioServer.get_input_frames_available()
	if avail <= 0:
		return
	if avail >= buf_len:
		_trigger_input_recovery()
		return
	var steps: int = 0
	while steps < 4:
		buf_len = _get_safe_input_buffer_len()
		if buf_len <= 0:
			_trigger_input_recovery()
			return
		avail = AudioServer.get_input_frames_available()
		if avail <= 0:
			return
		if avail >= buf_len:
			_trigger_input_recovery()
			return
		var slice: int = mini(avail, maxi(1, buf_len / 2))
		var drained := AudioServer.get_input_frames(slice)
		if drained.is_empty():
			return
		steps += 1


## Updates sensitivity gain inside the native C++ encoder, dB noise gate, and auto-sensitivity flag.
func configure_mic_settings(p_threshold_db: float, p_sensitivity: float, p_auto_sensitivity: bool = true) -> void:
	mic_threshold_db = p_threshold_db
	mic_sensitivity = clampf(p_sensitivity, 0.25, 4.0)
	auto_sensitivity_enabled = p_auto_sensitivity
	if _encoder:
		_encoder.set_gain(mic_sensitivity)


func get_effective_threshold_db() -> float:
	if auto_sensitivity_enabled:
		return clampf(_noise_floor_db + AUTO_THRESHOLD_MARGIN_DB, AUTO_THRESHOLD_MIN_DB, AUTO_THRESHOLD_MAX_DB)
	return mic_threshold_db


func switch_input_device(device_name: String) -> void:
	var devices: PackedStringArray = AudioServer.get_input_device_list()
	if devices.is_empty():
		return
	var target := device_name.strip_edges()
	if target.is_empty() or not (target in devices):
		target = "Default" if ("Default" in devices) else devices[0]
	var was_active := _capture_active
	if was_active:
		stop_capture()
	AudioServer.input_device = target
	_noise_floor_db = AUTO_FLOOR_INIT_DB
	if was_active:
		start_capture()


## Emits a fresh START control packet snapshot for peers who connect mid-sentence.
func get_midstream_control_packets() -> Array[PackedByteArray]:
	if not _currently_talking or not _encoder:
		return []
	var hdr: Array = TwoVoipPacket.make_header(
		TwoVoipPacket.TYPE_START,
		OPUS_CHUNK_SAMPLES,
		OPUS_SAMPLE_RATE,
		OPUS_CHANNELS,
		_chunk_prefix.size(),
		_opus_stream_count,
		_opus_frame_count,
		_get_next_frame_time_usec(),
		_encoder.get_bitrate(),
		false,
		0
	)
	return [TwoVoipPacket.encode_control_packet(hdr)]


func _init_encoder() -> bool:
	var input_rate: int = 0
	if _use_android_plugin and _android_mic != null:
		input_rate = int(_android_mic.call("getSampleRate"))
	else:
		input_rate = int(round(AudioServer.get_input_mix_rate()))
	if input_rate <= 0:
		input_rate = int(round(AudioServer.get_mix_rate()))
	if input_rate <= 0:
		input_rate = OPUS_SAMPLE_RATE

	_encoder = TwovoipOpusEncoder.new()
	var frame_secs: float = float(OPUS_FRAME_MS) / 1000.0
	_input_chunk_times_usec.resize(ceili(TIMESTAMP_HISTORY_SEC / frame_secs) + 2)
	_input_chunk_times_usec.fill(0)
	_input_chunk_number = -1
	_configured_input_rate = input_rate

	var err: Error = _encoder.initialize(
		input_rate,
		OPUS_SAMPLE_RATE,
		OPUS_CHANNELS,
		TwovoipOpusEncoder.DENOISER_RNNOISE,
		TwovoipOpusEncoder.AGC_APPLIED,
		OPUS_CHUNK_SAMPLES
	)
	if err != OK:
		push_error("VoipTransmitter: TwovoipOpusEncoder.initialize failed (%s)." % error_string(err))
		_encoder = null
		return false

	_encoder.target_agc_gain(1.8)
	_encoder.set_gain(mic_sensitivity)
	_encoder.set_bitrate(OPUS_BITRATE)
	_encoder.set_complexity(OPUS_COMPLEXITY)
	_encoder.set_signal_type(TwovoipOpusEncoder.SIGNAL_VOICE)
	_encoder.set_inband_perc(OPUS_INBAND_FEC_PERC)
	return true


func _process(delta: float) -> void:
	if not _capture_active or not _encoder or _app_paused:
		return

	if _input_recovery_needed and not _use_android_plugin:
		_input_recovery_cooldown -= delta
		if _input_recovery_cooldown > 0.0:
			return
		AudioServer.set_input_device_active(false)
		var rec_err: Error = AudioServer.set_input_device_active(true)
		if rec_err == OK:
			_input_recovery_needed = false
			_resume_flush_pending = true
		else:
			_input_recovery_cooldown = 0.75
		return

	if OS.get_name() == "Android" and delta > 0.25:
		_resume_flush_pending = true
		return

	# Reconfigure SpeexDSP resampler automatically if OS hardware input rate changes (e.g. BT HFP).
	var live_in_rate: int = int(_android_mic.call("getSampleRate")) if (_use_android_plugin and _android_mic != null) else int(round(AudioServer.get_input_mix_rate()))
	if live_in_rate > 0 and live_in_rate != _configured_input_rate:
		if _currently_talking:
			_end_talk_episode()
		if not _init_encoder():
			return

	if _resume_flush_pending:
		_resume_flush_pending = false
		if _currently_talking:
			_end_talk_episode()
		_safe_drain_input_frames()
		return

	var req_frames: int = _encoder.get_required_input_chunk_size()
	if req_frames <= 0:
		return

	var processed_any: bool = false
	var chunk_secs: float = float(OPUS_FRAME_MS) / 1000.0
	var chunks_processed: int = 0

	while chunks_processed < 2:
		var avail: int = 0
		if _use_android_plugin and _android_mic != null:
			avail = int(_android_mic.call("getAvailableFrames"))
		else:
			var buf_len: int = _get_safe_input_buffer_len()
			if buf_len <= 0:
				_trigger_input_recovery()
				break
			avail = AudioServer.get_input_frames_available()
			if avail >= buf_len:
				_trigger_input_recovery()
				break
		var first_frame_usec: int = Time.get_ticks_usec() - roundi(
			float(avail) * 1000000.0 / float(_configured_input_rate)
		)

		var gap_plan: Dictionary = _plan_input_gap(first_frame_usec)
		if not gap_plan.is_empty():
			var discard_frames: int = 0 if bool(gap_plan.end_episode) else int(gap_plan.discard_input_frames)
			if avail < discard_frames:
				break
			if discard_frames > 0:
				var discarded := _safe_pull_input_frames(discard_frames)
				if discarded.size() != discard_frames:
					break
				first_frame_usec = int(gap_plan.next_frame_time_usec)
			_apply_input_gap(gap_plan)
			avail -= discard_frames

		if avail < req_frames:
			break

		var raw_chunk: PackedVector2Array = _safe_pull_input_frames(req_frames)
		if raw_chunk.size() != req_frames:
			break

		if _encoder.push_input_chunk(raw_chunk) < 0:
			break

		_input_chunk_number += 1
		_input_chunk_times_usec[_input_chunk_number % _input_chunk_times_usec.size()] = first_frame_usec
		chunks_processed += 1

		# Run RNNoise + AGC on chunk 0 in C++
		_encoder.denoise_chunk(0)
		_last_rms = _encoder.get_rms()
		_last_db = _linear_to_db(_last_rms)
		_last_speech_prob = _encoder.get_speech_probability()
		processed_any = true

		var should_transmit: bool = _evaluate_vad(chunk_secs, _last_db, _last_speech_prob)
		if not preview_only:
			if should_transmit and not _currently_talking:
				_begin_talk_episode()
			elif should_transmit and _currently_talking:
				_emit_opus_chunk(0)
			elif not should_transmit and _currently_talking:
				_end_talk_episode()
		elif _currently_talking:
			_end_talk_episode()

	if not processed_any:
		# Advance hold countdown smoothly even while waiting for next OS hardware block.
		if not is_muted and voice_mode == VoiceMode.OPEN_MIC:
			_vad_hold_timer = maxf(0.0, _vad_hold_timer - delta)
			if _vad_hold_timer <= 0.0 and _currently_talking and not preview_only:
				_end_talk_episode()
		elif not is_muted and voice_mode == VoiceMode.PUSH_TO_TALK and not ptt_held:
			_ptt_tail_timer = maxf(0.0, _ptt_tail_timer - delta)
			if _ptt_tail_timer <= 0.0 and _currently_talking and not preview_only:
				_end_talk_episode()

	level_updated.emit(_last_db, _last_rms, _last_speech_prob, _currently_talking or _should_indicator_active())


func _should_indicator_active() -> bool:
	if is_muted:
		return false
	if voice_mode == VoiceMode.ALWAYS_ON:
		return true
	if voice_mode == VoiceMode.PUSH_TO_TALK:
		return ptt_held or _ptt_tail_timer > 0.0
	return _vad_hold_timer > 0.0


func _evaluate_vad(step_delta: float, current_db: float, speech_prob: float) -> bool:
	if is_muted:
		_vad_hold_timer = 0.0
		_loud_spike_frames = 0
		_ptt_tail_timer = 0.0
		return false
	if voice_mode == VoiceMode.ALWAYS_ON:
		return true
	if voice_mode == VoiceMode.PUSH_TO_TALK:
		if ptt_held:
			_ptt_tail_timer = PTT_RELEASE_TAIL_SEC
			return true
		_ptt_tail_timer = maxf(0.0, _ptt_tail_timer - step_delta)
		return _ptt_tail_timer > 0.0

	# Adaptive rolling non-speech noise floor (Discord-style auto sensitivity)
	if auto_sensitivity_enabled and not _currently_talking and speech_prob < 0.15 and current_db > -78.0:
		if current_db < _noise_floor_db:
			_noise_floor_db = lerpf(_noise_floor_db, current_db, clampf(step_delta * 1.4, 0.0, 1.0))
		elif current_db <= _noise_floor_db + 12.0:
			_noise_floor_db = lerpf(_noise_floor_db, current_db, clampf(step_delta * 0.25, 0.0, 1.0))
		_noise_floor_db = clampf(_noise_floor_db, AUTO_FLOOR_MIN_DB, AUTO_FLOOR_MAX_DB)

	# Hybrid neural VAD + dB gate with 40ms click-spike debounce
	var eff_thresh := get_effective_threshold_db()
	var neural_speech: bool = (current_db > eff_thresh and speech_prob >= 0.22)
	var loud_non_speech: bool = (current_db > (eff_thresh + 6.0))
	_loud_spike_frames = (_loud_spike_frames + 1) if loud_non_speech else 0
	var speech_triggered: bool = neural_speech or (_loud_spike_frames >= LOUD_SPIKE_FRAMES_REQUIRED)
	if speech_triggered:
		_vad_hold_timer = HANG_TIME_SEC
	elif _vad_hold_timer > 0.0 and current_db > (eff_thresh - 4.0):
		# Sustain smoothly down to -4 dB hysteresis band on tail consonants
		_vad_hold_timer = maxf(0.0, _vad_hold_timer - step_delta * 0.5)
	else:
		_vad_hold_timer = maxf(0.0, _vad_hold_timer - step_delta)
	return _vad_hold_timer > 0.0


func _begin_talk_episode() -> void:
	if _input_chunk_number < 0 or not _encoder:
		return
	var frame_secs: float = float(OPUS_FRAME_MS) / 1000.0
	var avail_back: int = mini(_input_chunk_number, _input_chunk_times_usec.size() - 1)
	var lead_chunks: int = mini(int(LEAD_TIME_SEC / frame_secs), avail_back)
	var start_usec: int = _get_history_time_usec(lead_chunks)
	_talking_start_sec = Time.get_ticks_msec() * 0.001 - float(lead_chunks) * frame_secs

	var hdr: Array = TwoVoipPacket.make_header(
		TwoVoipPacket.TYPE_START,
		OPUS_CHUNK_SAMPLES,
		OPUS_SAMPLE_RATE,
		OPUS_CHANNELS,
		_chunk_prefix.size(),
		_opus_stream_count,
		0,
		start_usec,
		_encoder.get_bitrate(),
		false,
		lead_chunks
	)
	control_packet_ready.emit(TwoVoipPacket.encode_control_packet(hdr))

	_encoder.reset_opus_encoder()
	_opus_frame_count = 0
	_frame0_usec = start_usec
	_talking_sum_squares = 0.0
	_currently_talking = true

	# Encode pre-rolled C++ chunks oldest -> newest (0 = current chunk)
	for i in range(lead_chunks + 1):
		_emit_opus_chunk(lead_chunks - i)


func _emit_opus_chunk(chunks_back: int) -> void:
	if not _currently_talking or not _encoder:
		return
	TwoVoipPacket.set_sequence_chunk_prefix(_chunk_prefix, _opus_frame_count, _opus_stream_count)
	var raw_opus: PackedByteArray = _encoder.encode_chunk(_chunk_prefix, chunks_back)
	audio_packet_ready.emit(TwoVoipPacket.encode_audio_packet(raw_opus, false))
	_opus_frame_count += 1
	_talking_sum_squares += _encoder.get_chunk_sum_squares(chunks_back)


func _end_talk_episode() -> void:
	if not _currently_talking:
		return
	_currently_talking = false
	var end_sec: float = Time.get_ticks_msec() * 0.001
	var duration_sec: float = maxf(0.0, end_sec - _talking_start_sec)
	var sent_rms: float = sqrt(_talking_sum_squares / float(_opus_frame_count * OPUS_CHUNK_SAMPLES)) \
		if _opus_frame_count > 0 else 0.0
	var footer: Array = TwoVoipPacket.make_footer(
		_opus_stream_count,
		_opus_frame_count,
		duration_sec,
		end_sec,
		sent_rms
	)
	control_packet_ready.emit(TwoVoipPacket.encode_control_packet(footer))
	_opus_stream_count += 1


func _get_next_frame_time_usec() -> int:
	return _frame0_usec + _opus_frame_count * OPUS_FRAME_MS * 1000


func _get_history_time_usec(chunks_back: int) -> int:
	if chunks_back < 0 or chunks_back > mini(_input_chunk_number, _input_chunk_times_usec.size() - 1):
		return 0
	return _input_chunk_times_usec[(_input_chunk_number - chunks_back) % _input_chunk_times_usec.size()]


func _plan_input_gap(frame_usec: int) -> Dictionary:
	if not _currently_talking or frame_usec == 0 or _frame0_usec == 0:
		return {}
	var frame_dur_usec: int = OPUS_FRAME_MS * 1000
	var predicted_usec: int = _frame0_usec + _opus_frame_count * frame_dur_usec
	var gap_usec: int = frame_usec - predicted_usec
	if gap_usec >= roundi(INPUT_GAP_THRESHOLD_SEC * 1000000.0):
		var missing_frames: int = ceili(float(gap_usec) / float(frame_dur_usec))
		if missing_frames <= 0:
			return {}
		var next_usec: int = predicted_usec + missing_frames * frame_dur_usec
		var discard_frames: int = ceili(maxi(0, next_usec - frame_usec) * float(_configured_input_rate) / 1000000.0)
		return {
			"missing_frame_count": missing_frames,
			"next_frame_time_usec": next_usec,
			"discard_input_frames": discard_frames,
			"end_episode": float(gap_usec) > HANG_TIME_SEC * 1000000.0,
		}
	return {}


func _apply_input_gap(gap_plan: Dictionary) -> void:
	if gap_plan.is_empty():
		return
	if bool(gap_plan.end_episode):
		_end_talk_episode()
		return
	var missing_frames: int = int(gap_plan.missing_frame_count)
	var next_usec: int = int(gap_plan.next_frame_time_usec)
	var stored: int = _encoder.push_silent_input_chunks(missing_frames)
	for c in range(maxi(0, stored)):
		_input_chunk_number += 1
		_input_chunk_times_usec[_input_chunk_number % _input_chunk_times_usec.size()] = \
			next_usec - (stored - c) * OPUS_FRAME_MS * 1000
	_opus_frame_count += missing_frames
	var mid: Array = TwoVoipPacket.make_mid(_opus_stream_count, _opus_frame_count, next_usec, _encoder.get_bitrate())
	control_packet_ready.emit(TwoVoipPacket.encode_control_packet(mid))


static func _linear_to_db(lin: float) -> float:
	if lin <= 0.00001:
		return -80.0
	return 20.0 * (log(lin) / log(10.0))
