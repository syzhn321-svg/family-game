extends RefCounted

## Handles the Main Menu Microphone Calibration screen, live RNNoise meter,
## auto noise-floor calibration, and threshold/sensitivity adjustments.

const VOIP_TRANSMITTER_SCRIPT := preload("res://scripts/voip_transmitter.gd")
const MENU_THEME := preload("res://scripts/menu/menu_theme.gd")

var m: Control = null

var calib_last_db: float = -80.0
var calib_last_speech_prob: float = 0.0
var calib_has_audio_signal: bool = false
var is_auto_calibrating: bool = false
var auto_calib_timer: float = 0.0
var auto_calib_samples: Array[float] = []
var is_calib_opened_from_options: bool = false
var style_transmitting: StyleBoxFlat = null
var style_filtered: StyleBoxFlat = null


func _init(p_menu: Control) -> void:
	m = p_menu


func cleanup() -> void:
	if m != null and m.calib_voip_transmitter and is_instance_valid(m.calib_voip_transmitter):
		m.calib_voip_transmitter.stop_capture()
	auto_calib_samples.clear()
	style_transmitting = null
	style_filtered = null
	m = null


func open_mic_calibration_screen(is_startup: bool = false) -> void:
	if m == null:
		return
	is_calib_opened_from_options = not is_startup
	m._hide_all_panels()
	m._update_subpanel_layout()
	if m.main_subtitle:
		m.main_subtitle.text = "CO-OP ESCAPE"
	m._set_player_name_visible(false)

	var net: Node = m.get_node_or_null("/root/NetworkManager")
	var curr_thresh: float = -36.0
	var curr_sens: float = 1.0
	var skip_startup: bool = false
	if net and net.get("local_settings") != null:
		var raw_t: float = float(net.local_settings.get("mic_threshold", -36.0))
		if raw_t > 0.0:
			curr_thresh = linear_to_db(raw_t)
		else:
			curr_thresh = raw_t
		curr_sens = float(net.local_settings.get("mic_sensitivity", 1.0))
		skip_startup = bool(net.local_settings.get("skip_startup_mic_calib", false))

	if m.calib_threshold_slider:
		m.calib_threshold_slider.value = curr_thresh
	update_threshold_label(curr_thresh)

	if m.calib_sens_slider:
		m.calib_sens_slider.value = curr_sens
	update_sensitivity_label(curr_sens)

	if m.calib_dont_show_check:
		m.calib_dont_show_check.button_pressed = skip_startup
		if m.calib_dont_show_check.get_parent():
			m.calib_dont_show_check.get_parent().visible = false

	if m.sliders_vbox:
		m.sliders_vbox.visible = false
	if m.manual_adjust_button:
		m.manual_adjust_button.text = "Show Manual Adjustments"

	if m.save_calib_button:
		m.save_calib_button.text = "BACK"

	setup_calib_microphone()
	is_auto_calibrating = false
	if m.calib_auto_status:
		m.calib_auto_status.text = "Stay quiet and click to sample and filter ambient room noise."
		m.calib_auto_status.add_theme_color_override("font_color", MENU_THEME.BONE_SOFT)
	if m.calib_auto_button:
		m.calib_auto_button.disabled = false
		m.calib_auto_button.text = "Auto-Detect Background Noise"

	if m.mic_calib_screen:
		m.mic_calib_screen.visible = true


func close_mic_calibration_screen() -> void:
	if m == null:
		return
	if m.mic_calib_screen:
		m.mic_calib_screen.visible = false
	if m.mic_calib_modal and m.mic_calib_modal != m.mic_calib_screen:
		m.mic_calib_modal.visible = false
	is_auto_calibrating = false
	calib_has_audio_signal = false
	if is_instance_valid(m.calib_voip_transmitter):
		m.calib_voip_transmitter.stop_capture()
		m.calib_voip_transmitter.queue_free()
		m.calib_voip_transmitter = null


func setup_calib_microphone() -> void:
	if m == null:
		return
	calib_last_db = -80.0
	calib_last_speech_prob = 0.0
	calib_has_audio_signal = false
	if not is_instance_valid(m.calib_voip_transmitter):
		var tx = VOIP_TRANSMITTER_SCRIPT.new()
		tx.name = "CalibVoipTransmitter"
		tx.preview_only = true
		m.add_child(tx)
		tx.level_updated.connect(m._on_calib_level_updated)
		m.calib_voip_transmitter = tx

	var thresh_db: float = m.calib_threshold_slider.value if m.calib_threshold_slider else -36.0
	var sens: float = m.calib_sens_slider.value if m.calib_sens_slider else 1.0
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	var auto_sens: bool = bool(net.local_settings.get("mic_auto_sensitivity", true)) if (net and net.get("local_settings") != null) else true
	m.calib_voip_transmitter.configure_mic_settings(thresh_db, sens, auto_sens)
	m.calib_voip_transmitter.start_capture()


func on_calib_level_updated(db: float, _rms: float, speech_prob: float, _is_transmitting: bool) -> void:
	calib_last_db = db
	calib_last_speech_prob = speech_prob
	calib_has_audio_signal = true


func linear_to_db(lin: float) -> float:
	if lin <= 0.00001:
		return -80.0
	return 20.0 * (log(lin) / log(10.0))


func process_mic_calibration(delta: float) -> void:
	if m == null or not is_instance_valid(m.calib_voip_transmitter) or not calib_has_audio_signal:
		return

	var thresh_db: float = m.calib_threshold_slider.value if m.calib_threshold_slider else -36.0
	var sens: float = m.calib_sens_slider.value if m.calib_sens_slider else 1.0
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	var auto_sens: bool = bool(net.local_settings.get("mic_auto_sensitivity", true)) if (net and net.get("local_settings") != null) else true
	m.calib_voip_transmitter.configure_mic_settings(thresh_db, sens, auto_sens)
	var current_db: float = calib_last_db
	var speech_prob: float = calib_last_speech_prob

	# Auto-calibration sampling on RNNoise-filtered + AGC-normalized dB floor
	if is_auto_calibrating:
		auto_calib_timer += delta
		auto_calib_samples.append(current_db)
		var remaining: float = maxf(0.0, 1.8 - auto_calib_timer)
		if m.calib_auto_status:
			m.calib_auto_status.text = "Sampling RNNoise floor... stay quiet (%.1fs)" % remaining
			m.calib_auto_status.add_theme_color_override("font_color", MENU_THEME.BONE_SOFT)
		if auto_calib_timer >= 1.8:
			is_auto_calibrating = false
			if m.calib_auto_button:
				m.calib_auto_button.disabled = false
				m.calib_auto_button.text = "Re-Detect Background Noise"
			var peak_noise_db: float = -80.0
			for s in auto_calib_samples:
				if s > peak_noise_db:
					peak_noise_db = s
			var recommended_db: float = clampf(peak_noise_db + 7.0, -55.0, -15.0)
			if m.calib_threshold_slider:
				m.calib_threshold_slider.value = recommended_db
			update_threshold_label(recommended_db)
			if m.calib_auto_status:
				m.calib_auto_status.text = "Calibrated! Gate set to %d dB (RNNoise floor: %d dB)" % [int(recommended_db), int(peak_noise_db)]
				m.calib_auto_status.add_theme_color_override("font_color", MENU_THEME.AMBER)

	# Discord-style meter: -60 dB to 0 dB mapped to 0% - 100%
	var pct: float = clampf((current_db + 60.0) / 60.0 * 100.0, 0.0, 100.0)
	if m.calib_progress_bar:
		m.calib_progress_bar.value = lerpf(m.calib_progress_bar.value, pct, delta * 20.0)

	if not style_transmitting:
		style_transmitting = StyleBoxFlat.new()
		style_transmitting.bg_color = Color(MENU_THEME.AMBER.r, MENU_THEME.AMBER.g, MENU_THEME.AMBER.b, 0.95)
		style_transmitting.set_corner_radius_all(0)
	if not style_filtered:
		style_filtered = StyleBoxFlat.new()
		style_filtered.bg_color = Color(0.24, 0.22, 0.20, 0.88)
		style_filtered.set_corner_radius_all(0)

	var is_speaking: bool = (current_db >= thresh_db and speech_prob >= 0.15) or (current_db >= thresh_db + 6.0)
	if is_speaking:
		if m.calib_progress_bar:
			m.calib_progress_bar.add_theme_stylebox_override("fill", style_transmitting)
		if m.calib_meter_status:
			m.calib_meter_status.text = "Voice Active (%d dB | AI %.0f%%)" % [int(current_db), speech_prob * 100.0]
			m.calib_meter_status.add_theme_color_override("font_color", MENU_THEME.AMBER)
	else:
		if m.calib_progress_bar:
			m.calib_progress_bar.add_theme_stylebox_override("fill", style_filtered)
		if m.calib_meter_status:
			if current_db <= -55.0:
				m.calib_meter_status.text = "Silent (RNNoise Gate Closed)"
				m.calib_meter_status.add_theme_color_override("font_color", MENU_THEME.BONE_MUTED)
			else:
				m.calib_meter_status.text = "Noise Suppressed (%d dB)" % int(current_db)
				m.calib_meter_status.add_theme_color_override("font_color", MENU_THEME.BONE_SOFT)


func update_threshold_label(val: float) -> void:
	if m == null or not m.calib_threshold_val:
		return
	m.calib_threshold_val.text = "%d dB" % int(round(val))
	if val < -45.0:
		m.calib_threshold_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	elif val > -25.0:
		m.calib_threshold_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	else:
		m.calib_threshold_val.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))


func update_sensitivity_label(val: float) -> void:
	if m == null or not m.calib_sens_val:
		return
	m.calib_sens_val.text = "%.1fx" % val
	if val < 0.85:
		m.calib_sens_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	elif val > 1.25:
		m.calib_sens_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	else:
		m.calib_sens_val.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))


func on_calibrate_mic_button_pressed() -> void:
	open_mic_calibration_screen(false)


func on_manual_adjust_button_pressed() -> void:
	if m == null or not m.sliders_vbox:
		return
	m.sliders_vbox.visible = not m.sliders_vbox.visible
	if m.manual_adjust_button:
		if m.sliders_vbox.visible:
			m.manual_adjust_button.text = "Hide Manual Adjustments"
		else:
			m.manual_adjust_button.text = "Show Manual Adjustments"


func on_calib_threshold_changed(val: float) -> void:
	update_threshold_label(val)


func on_calib_sensitivity_changed(val: float) -> void:
	update_sensitivity_label(val)


func on_auto_calib_button_pressed() -> void:
	if m == null:
		return
	is_auto_calibrating = true
	auto_calib_timer = 0.0
	auto_calib_samples.clear()
	if m.calib_auto_button:
		m.calib_auto_button.disabled = true


func on_save_calib_button_pressed() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net and net.get("local_settings") != null:
		var th: float = m.calib_threshold_slider.value if m.calib_threshold_slider else -36.0
		var sens: float = m.calib_sens_slider.value if m.calib_sens_slider else 1.0
		var skip_again: bool = m.calib_dont_show_check.button_pressed if m.calib_dont_show_check else false
		net.local_settings["mic_threshold"] = th
		net.local_settings["mic_sensitivity"] = sens
		net.local_settings["mic_calibrated"] = true
		net.local_settings["skip_startup_mic_calib"] = skip_again
		net.save_local_settings()
	close_mic_calibration_screen()
	if is_calib_opened_from_options:
		m._on_options_pressed()
	else:
		m._show_main_buttons()
