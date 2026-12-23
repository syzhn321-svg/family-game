extends Node3D

## 4-zone crossfading horror ambience controller with spatial one-shots,
## dynamic bus reverb/muffling (cellar reverb + hiding low-pass), and
## tension stinger playback on Pontianak house breach / wardrobe rip.

const AUDIO_BANK := preload("res://scripts/audio_bank.gd")

const ZONE_PEAK_DB := {
	"outdoor": -18.0,
	"indoor": -22.0,
	"cellar": -19.0,
	"attic": -21.0,
}

const ZONE_BASE_NAMES := {
	"outdoor": "ambience_outdoor_night",
	"indoor": "ambience_indoor_house",
	"cellar": "ambience_cellar_tunnel",
	"attic": "ambience_attic",
}

const ZONE_ONESHOTS := {
	"outdoor": ["sfx_amb_night_animal"],
	"indoor": ["sfx_amb_wood_creak"],
	"cellar": ["sfx_amb_water_drip"],
	"attic": ["sfx_amb_wood_creak"],
}

var _zone_players: Dictionary = {}
var _zone_weights: Dictionary = {
	"outdoor": 1.0,
	"indoor": 0.0,
	"cellar": 0.0,
	"attic": 0.0,
}
var _oneshot_player: AudioStreamPlayer3D = null
var _oneshot_timer: float = 18.0
var _stinger_player: AudioStreamPlayer = null

var _reverb_wet_amb: float = 0.0
var _reverb_wet_sfx: float = 0.0
var _cutoff_amb: float = 20500.0
var _cutoff_sfx: float = 20500.0
var _cutoff_enemies: float = 20500.0

var _was_pontianak_inside: bool = false
var _stinger_cooldown: float = 0.0
var _initialized_zone: bool = false


static func classify_zone(pos: Vector3) -> String:
	if pos.y < -0.6:
		return "cellar"
	if pos.y >= 4.4:
		return "attic"
	if pos.x >= -0.5 and pos.x <= 40.0 and pos.z >= -16.5 and pos.z <= 20.5:
		return "indoor"
	return "outdoor"


static func _is_inside_house_footprint(pos: Vector3) -> bool:
	return pos.y >= -0.6 and pos.x >= -0.5 and pos.x <= 40.0 and pos.z >= -16.5 and pos.z <= 20.5


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	var amb_bus := AUDIO_BANK.resolve_bus(&"Ambience")
	for z_key in ["outdoor", "indoor", "cellar", "attic"]:
		var player := AudioStreamPlayer.new()
		player.name = "Ambience_%s" % z_key
		player.bus = amb_bus
		player.volume_db = -80.0
		var stream: AudioStream = AUDIO_BANK.load_sound(str(ZONE_BASE_NAMES[z_key]), true)
		if stream:
			player.stream = stream
			player.autoplay = true
		add_child(player)
		if stream:
			player.play()
		_zone_players[z_key] = player

	_oneshot_player = AudioStreamPlayer3D.new()
	_oneshot_player.name = "AmbienceOneShot3D"
	_oneshot_player.bus = amb_bus
	_oneshot_player.unit_size = 9.0
	_oneshot_player.max_distance = 28.0
	_oneshot_player.volume_db = -2.0
	add_child(_oneshot_player)

	_stinger_player = AudioStreamPlayer.new()
	_stinger_player.name = "TensionStingerPlayer"
	_stinger_player.bus = AUDIO_BANK.resolve_bus(&"Enemies")
	_stinger_player.volume_db = -3.0
	var stinger_stream: AudioStream = AUDIO_BANK.load_sound("sfx_stinger_breach", false)
	if stinger_stream:
		_stinger_player.stream = stinger_stream
	add_child(_stinger_player)

	_oneshot_timer = randf_range(7.0, 13.0)


func _exit_tree() -> void:
	_reset_bus_effects()


func _reset_bus_effects() -> void:
	_set_bus_reverb_wet(&"Ambience", 0, 0.0)
	_set_bus_reverb_wet(&"SFX", 0, 0.0)
	_set_bus_lowpass(&"Ambience", 1, 20500.0)
	_set_bus_lowpass(&"SFX", 1, 20500.0)
	_set_bus_lowpass(&"Enemies", 0, 20500.0)


func play_tension_stinger() -> void:
	if _stinger_cooldown > 0.0:
		return
	if _stinger_player and is_instance_valid(_stinger_player) and _stinger_player.stream:
		_stinger_cooldown = 25.0
		_stinger_player.play()


func _find_local_player() -> Node3D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and is_instance_valid(p) and p.is_multiplayer_authority():
			return p as Node3D
	return null


func _get_listener_position(local_player: Node3D) -> Vector3:
	if local_player and is_instance_valid(local_player):
		return local_player.global_position
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam and is_instance_valid(cam):
		return cam.global_position
	return Vector3.ZERO


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_inside_tree():
		return

	if _stinger_cooldown > 0.0:
		_stinger_cooldown = maxf(0.0, _stinger_cooldown - delta)

	var local_player := _find_local_player()
	var listen_pos := _get_listener_position(local_player)
	var active_zone := classify_zone(listen_pos)

	# 1. Smoothly crossfade the 4 ambient zone loops (snap on first frame)
	if not _initialized_zone:
		_initialized_zone = true
		for z_key in _zone_players.keys():
			_zone_weights[z_key] = 1.0 if z_key == active_zone else 0.0
	var fade_t := clampf(delta * 1.4, 0.0, 1.0)
	for z_key in _zone_players.keys():
		var target_w := 1.0 if z_key == active_zone else 0.0
		var cur_w := float(_zone_weights.get(z_key, 0.0))
		cur_w = lerpf(cur_w, target_w, fade_t)
		_zone_weights[z_key] = cur_w
		var pl := _zone_players[z_key] as AudioStreamPlayer
		if pl and is_instance_valid(pl):
			var peak_db := float(ZONE_PEAK_DB.get(z_key, -10.0))
			if cur_w <= 0.005:
				pl.volume_db = -80.0
			else:
				pl.volume_db = clampf(linear_to_db(cur_w) + peak_db, -80.0, peak_db)

	# 2. Update dynamic bus FX (cellar/indoor reverb + hiding low-pass muffling)
	var target_reverb_amb := 0.0
	var target_reverb_sfx := 0.0
	match active_zone:
		"cellar":
			target_reverb_amb = 0.30
			target_reverb_sfx = 0.24
		"indoor", "attic":
			target_reverb_amb = 0.08
			target_reverb_sfx = 0.05

	var is_hiding := false
	if local_player and is_instance_valid(local_player):
		var hm := int(local_player.get("hide_mode")) if local_player.get("hide_mode") != null else 0
		is_hiding = bool(local_player.get("is_hiding")) or hm == 1 or hm == 2

	var target_cut_amb := 950.0 if is_hiding else 20500.0
	var target_cut_sfx := 1400.0 if is_hiding else 20500.0
	var target_cut_en := 1600.0 if is_hiding else 20500.0

	var fx_t := clampf(delta * 4.0, 0.0, 1.0)
	_reverb_wet_amb = lerpf(_reverb_wet_amb, target_reverb_amb, fx_t)
	_reverb_wet_sfx = lerpf(_reverb_wet_sfx, target_reverb_sfx, fx_t)
	_cutoff_amb = lerpf(_cutoff_amb, target_cut_amb, fx_t)
	_cutoff_sfx = lerpf(_cutoff_sfx, target_cut_sfx, fx_t)
	_cutoff_enemies = lerpf(_cutoff_enemies, target_cut_en, fx_t)

	_set_bus_reverb_wet(&"Ambience", 0, _reverb_wet_amb)
	_set_bus_reverb_wet(&"SFX", 0, _reverb_wet_sfx)
	_set_bus_lowpass(&"Ambience", 1, _cutoff_amb)
	_set_bus_lowpass(&"SFX", 1, _cutoff_sfx)
	_set_bus_lowpass(&"Enemies", 0, _cutoff_enemies)

	# 3. Spatial ambient horror one-shots (suppressed during intro cutscene or downed/dead)
	var scene := get_tree().current_scene
	var intro_on := bool(scene.get("intro_active")) if (scene and scene.get("intro_active") != null) else false
	var life_ok := (local_player != null) and int(local_player.get("life_state")) == 0
	if not intro_on and life_ok:
		_oneshot_timer -= delta
		if _oneshot_timer <= 0.0:
			_oneshot_timer = randf_range(11.0, 20.0)
			_play_zone_oneshot(active_zone, listen_pos)

	# 4. Pontianak house breach detection -> tension stinger
	var any_ponti_inside := false
	for gn in get_tree().get_nodes_in_group("pontianak"):
		if not (gn is Node3D) or not is_instance_valid(gn):
			continue
		if gn.get("is_active") == false:
			continue
		if _is_inside_house_footprint((gn as Node3D).global_position):
			any_ponti_inside = true
			break

	if any_ponti_inside and not _was_pontianak_inside and not intro_on and active_zone in ["indoor", "attic", "cellar"]:
		play_tension_stinger()
	_was_pontianak_inside = any_ponti_inside


func _play_zone_oneshot(zone: String, center_pos: Vector3) -> void:
	if not _oneshot_player or not is_instance_valid(_oneshot_player):
		return
	var pool: Array = ZONE_ONESHOTS.get(zone, [])
	if pool.is_empty():
		return
	var chosen_name := str(pool[randi() % pool.size()])
	var stream: AudioStream = AUDIO_BANK.load_sound(chosen_name, false)
	if stream == null:
		return
	var angle := randf() * TAU
	var dist := randf_range(4.5, 10.5)
	var y_off := 2.2 if zone == "attic" else (0.5 if zone == "cellar" else randf_range(0.6, 2.8))
	_oneshot_player.global_position = center_pos + Vector3(cos(angle) * dist, y_off, sin(angle) * dist)
	_oneshot_player.stream = stream
	_oneshot_player.pitch_scale = randf_range(0.90, 1.12)
	_oneshot_player.volume_db = randf_range(-6.0, -2.0)
	_oneshot_player.play()


func _set_bus_reverb_wet(bus_name: StringName, effect_idx: int, wet_val: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx < 0 or AudioServer.get_bus_effect_count(bus_idx) <= effect_idx:
		return
	var fx := AudioServer.get_bus_effect(bus_idx, effect_idx)
	if fx is AudioEffectReverb:
		(fx as AudioEffectReverb).wet = clampf(wet_val, 0.0, 1.0)


func _set_bus_lowpass(bus_name: StringName, effect_idx: int, cutoff_hz: float) -> void:
	var bus_idx := AudioServer.get_bus_index(bus_name)
	if bus_idx < 0 or AudioServer.get_bus_effect_count(bus_idx) <= effect_idx:
		return
	var fx := AudioServer.get_bus_effect(bus_idx, effect_idx)
	if fx is AudioEffectLowPassFilter:
		(fx as AudioEffectLowPassFilter).cutoff_hz = clampf(cutoff_hz, 200.0, 20500.0)
