extends RefCounted

## Drop-in audio loader with format priority (.ogg > .mp3 > .wav).
## Replace any file under res://assets/audio/ with the same base name
## (e.g. drop ambience_outdoor_night.ogg) and zero code changes are needed.

const AUDIO_DIR := "res://assets/audio/"
const FORMAT_EXTS: Array[String] = [".ogg", ".mp3", ".wav"]

static var _cache: Dictionary = {}


static func load_sound(base_name: String, loop: bool = false) -> AudioStream:
	var cache_key := "%s:%s" % [base_name, str(loop)]
	if _cache.has(cache_key):
		return _cache[cache_key] as AudioStream

	var resolved_path := ""
	for ext in FORMAT_EXTS:
		var cand := AUDIO_DIR + base_name + ext
		if ResourceLoader.exists(cand):
			resolved_path = cand
			break

	if resolved_path.is_empty():
		return null

	var stream := ResourceLoader.load(resolved_path) as AudioStream
	if stream == null:
		return null

	if loop:
		if stream is AudioStreamWAV:
			var wav := stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			if wav.loop_end <= 0 and wav.data.size() > 0:
				var bytes_per_sample := 2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1
				var channels := 2 if wav.stereo else 1
				var frame_bytes := bytes_per_sample * channels
				if frame_bytes > 0:
					wav.loop_end = wav.data.size() / frame_bytes
		elif "loop" in stream:
			stream.set("loop", true)

	_cache[cache_key] = stream
	return stream


static func resolve_bus(bus_name: StringName) -> StringName:
	return bus_name if AudioServer.get_bus_index(bus_name) >= 0 else &"Master"


static func clear_cache() -> void:
	_cache.clear()
