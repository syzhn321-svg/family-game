class_name IntroCutscene
extends Node3D

## 4-Act Multiplayer-Aware Horror Intro Cutscene (~40.5s, skippable):
## - Act 1 (0.0 - 11.5s): First-person midnight drive inside the same sedan with 1..4 squad members
##                        in individual seats (Host = driver, clients = passengers, using Story/Custom avatars).
## - Act 2 (11.5 - 19.5s): Car broken down on roadside shoulder (flashing hazards, open smoking hood),
##                         squad looking down the 100m driveway with the house visibly lit in the distance.
## - Act 3 (19.5 - 27.5s): Squad walking along the 100m gravel path and stepping through the open front gate.
## - Act 4 (27.5 - 40.5s): Front gate slams shut; motionless Pocong by garage vanishes in flashlight blink,
##                         slow tense search across empty yard, then ambush from opposite side with knockout.

signal cutscene_finished

const TOTAL_DURATION: float = 40.5
const ACT1_END: float = 11.5
const ACT2_END: float = 19.5
const ACT3_END: float = 27.5

const RETRO_SKELETON_SCRIPT := preload("res://scripts/retro_skeleton.gd")
const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const POCONG_SCENE := preload("res://scenes/pocong.tscn")

const SEAT_LOCAL_POS: Array[Vector3] = [
	Vector3(0.42, 0.08, -0.10),   # Seat 0: Driver (Front Right, RHD)
	Vector3(-0.42, 0.08, -0.10),  # Seat 1: Front Passenger (Front Left)
	Vector3(0.42, 0.08, 0.78),    # Seat 2: Rear Right Passenger
	Vector3(-0.42, 0.08, 0.78),   # Seat 3: Rear Left Passenger
]
const SEAT_EYE_LOCAL: Array[Vector3] = [
	Vector3(0.42, 1.18, -0.12),   # Seat 0 eye
	Vector3(-0.42, 1.18, -0.12),  # Seat 1 eye
	Vector3(0.42, 1.20, 0.76),    # Seat 2 eye
	Vector3(-0.42, 1.20, 0.76),   # Seat 3 eye
]

var enemy_reveal_mode: String = "triggered"
var spawn_origin: Vector3 = Vector3(11.89, 1.02, 3.24)

var _cam: Camera3D = null
var _fp_torch: SpotLight3D = null
var _ui_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _impact_rect: ColorRect = null
var _caption_label: Label = null
var _seat_tag_label: Label = null
var _skip_button: Button = null

var _sfx_player: AudioStreamPlayer = null
var _sfx_fx_player: AudioStreamPlayer = null
var _engine_player: AudioStreamPlayer = null
var _sfx_slam: AudioStream = null
var _sfx_hum: AudioStream = null
var _sfx_pocong_scare: AudioStream = null
var _sfx_click: AudioStream = null
var _sfx_step_1: AudioStream = null
var _sfx_step_2: AudioStream = null
var _sfx_thud: AudioStream = null
var _sfx_engine_blow: AudioStream = null

var _squad_members: Array[Dictionary] = []
var _local_seat_idx: int = 0

var _car_root: Node3D = null
var _car_hood_pivot: Node3D = null
var _hood_prop_rod: MeshInstance3D = null
var _steering_wheel: Node3D = null
var _car_wheels: Array[Node3D] = []
var _headlight_l: SpotLight3D = null
var _headlight_r: SpotLight3D = null
var _taillight_l: SpotLight3D = null
var _taillight_r: SpotLight3D = null
var _headlight_bulb_mat: StandardMaterial3D = null
var _taillight_mat: StandardMaterial3D = null
var _fog_lens_mat: StandardMaterial3D = null
var _warn_light_mat: StandardMaterial3D = null
var _check_eng_mat: StandardMaterial3D = null
var _batt_warn_mat: StandardMaterial3D = null
var _hazard_dash_mat: StandardMaterial3D = null
var _hazard_mats: Array[StandardMaterial3D] = []
var _hazard_lights: Array[SpotLight3D] = []
var _cabin_fill_light: OmniLight3D = null
var _engine_bay_light: OmniLight3D = null
var _blow_flash_light: SpotLight3D = null
var _engine_glow_mat: StandardMaterial3D = null
var _speedo_needle: Node3D = null
var _rpm_needle: Node3D = null
var _temp_needle: Node3D = null
var _smoke_puffs: Array[Dictionary] = []
var _blow_sparks: Array[Dictionary] = []

var _car_actors: Array[Node3D] = []
var _walk_actors: Array[Node3D] = []
var _walk_lights: Array[SpotLight3D] = []
var _pocong_actor: Node3D = null

var _distant_house_light: OmniLight3D = null
var _roadside_fill_light: OmniLight3D = null
var _gate_left_leaf: Node3D = null
var _gate_right_leaf: Node3D = null
var _saved_fog_density: float = -1.0
var _world_env_ref: Environment = null

var _elapsed: float = 0.0
var _last_delta: float = 0.016
var _finished: bool = false

var _user_yaw: float = 0.0
var _user_pitch: float = 0.0

var _slam_played: bool = false
var _hum_played: bool = false
var _pocong_scare_played: bool = false
var _knock_played: bool = false
var _blow_played: bool = false
var _blink_click_played: bool = false
var _last_hop_thud_idx: int = -1
var _last_jerk_idx: int = -1
var _sfx_car_jerk: AudioStream = null
var _sfx_hop_thud: AudioStream = null
var _last_step_bucket: int = -1
var _last_hazard_on: bool = false


func _is_touch_device() -> bool:
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("is_mobile_ui"):
		return bool(net.is_mobile_ui())
	return OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func _ready() -> void:
	_sfx_slam = load("res://assets/audio/sfx_gate_slam.wav") as AudioStream
	_sfx_hum = load("res://assets/audio/sfx_pontianak_hum.wav") as AudioStream
	_sfx_pocong_scare = load("res://assets/audio/sfx_pocong_jumpscare.wav") as AudioStream
	_sfx_click = load("res://assets/audio/sfx_click_switch.wav") as AudioStream
	var audio_bank := preload("res://scripts/audio_bank.gd")
	_sfx_step_1 = audio_bank.load_sound("sfx_footstep_wood_1", false)
	_sfx_step_2 = audio_bank.load_sound("sfx_footstep_wood_2", false)
	_sfx_thud = _make_knockout_thud_wav()
	_sfx_car_jerk = _make_car_jerk_wav()
	_sfx_hop_thud = _make_hop_thud_wav()
	_sfx_engine_blow = _make_engine_blow_wav()

	_cam = Camera3D.new()
	_cam.name = "IntroCamera"
	_cam.fov = 66.0
	_cam.near = 0.06
	_cam.far = 260.0
	_cam.current = true
	add_child(_cam)

	_fp_torch = SpotLight3D.new()
	_fp_torch.name = "IntroTorch"
	_fp_torch.light_color = Color(1.0, 0.91, 0.76)
	_fp_torch.light_energy = 0.0
	_fp_torch.spot_range = 42.0
	_fp_torch.spot_angle = 40.0
	_fp_torch.spot_attenuation = 1.0
	_fp_torch.visible = false
	_fp_torch.shadow_enabled = false
	_cam.add_child(_fp_torch)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -3.0
	add_child(_sfx_player)

	_sfx_fx_player = AudioStreamPlayer.new()
	_sfx_fx_player.volume_db = -10.0
	add_child(_sfx_fx_player)

	_engine_player = AudioStreamPlayer.new()
	_engine_player.stream = _make_engine_hum_wav()
	_engine_player.volume_db = -16.0
	add_child(_engine_player)
	_engine_player.play()

	_cache_world_refs()
	_resolve_squad()
	_build_car()
	_build_squad_actors()
	_build_pocong_prop()
	_build_distant_house_beacon()
	_build_ui()

	if not _is_touch_device():
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	_update_shot(0.0, 0.016)


func _cache_world_refs() -> void:
	var p := get_parent()
	if not p:
		return
	var fg := p.get_node_or_null("FrontMainGate")
	if fg:
		_gate_left_leaf = fg.get_node_or_null("GateLeafLeft") as Node3D
		_gate_right_leaf = fg.get_node_or_null("GateLeafRight") as Node3D
	var we := p.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we and we.environment:
		_world_env_ref = we.environment
		_saved_fog_density = _world_env_ref.fog_density


func _resolve_squad() -> void:
	_squad_members.clear()
	var net := get_node_or_null("/root/NetworkManager")
	var save_mgr := get_node_or_null("/root/SaveManager")
	var fallback_avatar: Dictionary = save_mgr.get_custom_avatar() if (save_mgr and save_mgr.has_method("get_custom_avatar")) else {}

	var my_id: int = 1
	if multiplayer and multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		var uid := multiplayer.get_unique_id()
		if uid > 0:
			my_id = uid

	var is_story: bool = false
	var raw_f_mode: String = "normal"
	if net:
		is_story = str(net.host_settings.get("game_mode", "escape")) == "story"
		raw_f_mode = str(net.host_settings.get("flashlight_mode", "normal"))

	var ordered_pids: Array[int] = []
	if net and net.players is Dictionary and not net.players.is_empty():
		if net.players.has(1):
			ordered_pids.append(1)
		var others: Array[int] = []
		for k in net.players.keys():
			var ik := int(k)
			if ik != 1:
				others.append(ik)
		others.sort()
		ordered_pids.append_array(others)
	else:
		ordered_pids.append(my_id)

	if ordered_pids.size() > 4:
		ordered_pids.resize(4)

	_local_seat_idx = 0
	for i in range(ordered_pids.size()):
		var pid := ordered_pids[i]
		if pid == my_id:
			_local_seat_idx = i

		var p_info: Dictionary = net.players.get(pid, {}) if (net and net.players is Dictionary) else {}
		var p_name: String = str(p_info.get("name", net.local_player_name if (net and pid == my_id) else "Survivor %d" % (i + 1)))
		var p_char: String = str(p_info.get("character", "Custom"))
		if p_char == "random" or p_char.is_empty():
			p_char = "Syazril" if is_story else "Custom"

		var p_avatar: Dictionary = {}
		if p_info.get("avatar") is Dictionary and not (p_info["avatar"] as Dictionary).is_empty():
			p_avatar = p_info["avatar"]
		elif pid == my_id or pid == 1:
			p_avatar = fallback_avatar

		var p_role: String = str(p_info.get("role", raw_f_mode))
		if p_role == "random" or p_role.is_empty():
			p_role = "battery" if raw_f_mode in ["roles", "random", "mystery"] else (raw_f_mode if raw_f_mode != "disabled" else "normal")
		if p_role == "disabled":
			p_role = "normal"

		_squad_members.append({
			"peer_id": pid,
			"name": p_name,
			"character": p_char,
			"avatar": p_avatar,
			"role": p_role,
		})


func _make_mat(col: Color, rough: float = 0.80, metal: float = 0.05, em: Color = Color.BLACK, em_energy: float = 1.4, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if em != Color.BLACK:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = em_energy
	return m


func _add_part(parent: Node3D, sz: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_car() -> void:
	_car_root = Node3D.new()
	_car_root.name = "IntroSedan"
	add_child(_car_root)

	var mat_paint := _make_mat(Color(0.24, 0.25, 0.28), 0.52, 0.25)
	var mat_trim := _make_mat(Color(0.06, 0.06, 0.07), 0.72, 0.10)
	var mat_interior := _make_mat(Color(0.09, 0.085, 0.08), 0.88, 0.02)
	var mat_seat := _make_mat(Color(0.16, 0.14, 0.12), 0.90, 0.0)
	var mat_dash := _make_mat(Color(0.07, 0.07, 0.08), 0.78, 0.04)
	var mat_glass := _make_mat(Color(0.65, 0.78, 0.88), 0.30, 0.0, Color.BLACK, 0.0, 0.05)
	var mat_tire := _make_mat(Color(0.035, 0.035, 0.04), 0.92, 0.0)
	var mat_rim := _make_mat(Color(0.56, 0.58, 0.62), 0.36, 0.75)
	var mat_engine := _make_mat(Color(0.12, 0.12, 0.13), 0.65, 0.45)
	var mat_chrome := _make_mat(Color(0.76, 0.78, 0.82), 0.22, 0.90)
	var mat_grille_dark := _make_mat(Color(0.025, 0.025, 0.03), 0.85, 0.12)
	var mat_headlamp_glass := _make_mat(Color(0.82, 0.88, 0.94), 0.08, 0.15, Color.BLACK, 0.0, 0.14)
	var mat_mirror_face := _make_mat(Color(0.58, 0.66, 0.74), 0.10, 0.92)
	_fog_lens_mat = _make_mat(Color(0.96, 0.90, 0.72), 0.18, 0.05, Color(1.0, 0.88, 0.62), 2.0)
	var mat_reverse_lens := _make_mat(Color(0.78, 0.80, 0.84), 0.24, 0.05)

	_headlight_bulb_mat = _make_mat(Color(1.0, 0.96, 0.84), 0.15, 0.0, Color(1.0, 0.92, 0.72), 4.6)
	_taillight_mat = _make_mat(Color(0.95, 0.08, 0.06), 0.20, 0.0, Color(1.0, 0.08, 0.05), 4.2)
	_warn_light_mat = _make_mat(Color(0.32, 0.05, 0.05), 0.3, 0.0, Color.BLACK, 1.0)
	_check_eng_mat = _make_mat(Color(0.30, 0.16, 0.03), 0.3, 0.0, Color.BLACK, 1.0)
	_batt_warn_mat = _make_mat(Color(0.32, 0.04, 0.04), 0.3, 0.0, Color.BLACK, 1.0)
	_hazard_dash_mat = _make_mat(Color(0.30, 0.12, 0.02), 0.3, 0.0, Color.BLACK, 1.0)
	_engine_glow_mat = _make_mat(Color(0.28, 0.10, 0.04), 0.7, 0.2, Color.BLACK, 1.0)

	# Floor pan, rocker skirts, sealed firewall, trunk deck, and sculpted front & rear bumpers
	_add_part(_car_root, Vector3(1.74, 0.08, 3.82), Vector3(0.0, 0.04, -0.04), mat_trim)
	for rx in [-0.89, 0.89]:
		_add_part(_car_root, Vector3(0.08, 0.13, 2.08), Vector3(rx, 0.14, -0.04), mat_trim)
	_add_part(_car_root, Vector3(1.74, 0.88, 0.10), Vector3(0.0, 0.52, -1.04), mat_interior)
	_add_part(_car_root, Vector3(1.78, 0.56, 0.88), Vector3(0.0, 0.48, 1.60), mat_paint)
	_add_part(_car_root, Vector3(1.74, 0.03, 0.04), Vector3(0.0, 0.77, 2.02), mat_trim)

	# Front bumper assembly (Z = -2.04..-2.125) with lower air dam, fog lamps & front license plate
	_add_part(_car_root, Vector3(1.84, 0.22, 0.14), Vector3(0.0, 0.36, -2.04), mat_paint)
	_add_part(_car_root, Vector3(1.86, 0.042, 0.028), Vector3(0.0, 0.435, -2.106), mat_trim)
	_add_part(_car_root, Vector3(1.76, 0.07, 0.10), Vector3(0.0, 0.215, -2.05), mat_trim)
	_add_part(_car_root, Vector3(0.94, 0.10, 0.024), Vector3(0.0, 0.295, -2.104), mat_grille_dark)
	_add_part(_car_root, Vector3(0.90, 0.014, 0.022), Vector3(0.0, 0.275, -2.112), mat_trim)
	_add_part(_car_root, Vector3(0.90, 0.014, 0.022), Vector3(0.0, 0.315, -2.112), mat_trim)
	for fx in [-0.66, 0.66]:
		_add_part(_car_root, Vector3(0.17, 0.085, 0.016), Vector3(fx, 0.30, -2.110), mat_trim)
		_add_part(_car_root, Vector3(0.12, 0.055, 0.010), Vector3(fx, 0.30, -2.116), _fog_lens_mat)
	_add_part(_car_root, Vector3(0.44, 0.095, 0.014), Vector3(0.0, 0.365, -2.118), mat_trim)
	var front_plate := Label3D.new()
	front_plate.text = "WJA 4718"
	front_plate.position = Vector3(0.0, 0.365, -2.128)
	front_plate.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	front_plate.pixel_size = 0.0020
	front_plate.font_size = 28
	front_plate.modulate = Color(0.95, 0.95, 0.95)
	_car_root.add_child(front_plate)

	# Rear bumper assembly + rear license plate
	_add_part(_car_root, Vector3(1.84, 0.22, 0.14), Vector3(0.0, 0.33, 2.05), mat_paint)
	_add_part(_car_root, Vector3(1.86, 0.042, 0.026), Vector3(0.0, 0.40, 2.116), mat_trim)
	_add_part(_car_root, Vector3(0.44, 0.095, 0.014), Vector3(0.0, 0.54, 2.05), mat_trim)
	var rear_plate := Label3D.new()
	rear_plate.text = "WJA 4718"
	rear_plate.position = Vector3(0.0, 0.54, 2.060)
	rear_plate.pixel_size = 0.0020
	rear_plate.font_size = 28
	rear_plate.modulate = Color(0.95, 0.95, 0.95)
	_car_root.add_child(rear_plate)

	# Front fenders with wheel-arch cutouts, arch brow trim & recessed front fascia support
	for fx_side in [-0.85, 0.85]:
		_add_part(_car_root, Vector3(0.10, 0.22, 0.98), Vector3(fx_side, 0.72, -1.52), mat_paint)
		_add_part(_car_root, Vector3(0.10, 0.38, 0.30), Vector3(fx_side, 0.44, -1.86), mat_paint)
		_add_part(_car_root, Vector3(0.10, 0.38, 0.16), Vector3(fx_side, 0.44, -1.03), mat_paint)
	for arch_z in [-1.36, 1.24]:
		for ax in [-0.90, 0.90]:
			_add_part(_car_root, Vector3(0.05, 0.04, 0.46), Vector3(ax, 0.62, arch_z), mat_trim)
			_add_part(_car_root, Vector3(0.05, 0.22, 0.04), Vector3(ax, 0.50, arch_z - 0.26), mat_trim, Vector3(-26.0, 0.0, 0.0))
			_add_part(_car_root, Vector3(0.05, 0.22, 0.04), Vector3(ax, 0.50, arch_z + 0.26), mat_trim, Vector3(26.0, 0.0, 0.0))
	_add_part(_car_root, Vector3(1.66, 0.20, 0.08), Vector3(0.0, 0.42, -1.94), mat_paint)
	_add_part(_car_root, Vector3(1.64, 0.055, 0.08), Vector3(0.0, 0.765, -1.95), mat_paint)
	_build_engine_bay(mat_paint, mat_trim, mat_rim, mat_engine)

	# Sculpted hinged front hood at Z = -1.04 (clean 2cm gap inside fenders + sloped nose lip + underside pad)
	_car_hood_pivot = Node3D.new()
	_car_hood_pivot.position = Vector3(0.0, 0.84, -1.04)
	_car_root.add_child(_car_hood_pivot)
	_add_part(_car_hood_pivot, Vector3(1.58, 0.045, 0.95), Vector3(0.0, 0.0, -0.475), mat_paint)
	_add_part(_car_hood_pivot, Vector3(0.90, 0.018, 0.84), Vector3(0.0, 0.028, -0.46), mat_paint)
	_add_part(_car_hood_pivot, Vector3(1.58, 0.055, 0.045), Vector3(0.0, -0.022, -0.955), mat_paint, Vector3(-18.0, 0.0, 0.0))
	_add_part(_car_hood_pivot, Vector3(1.34, 0.018, 0.76), Vector3(0.0, -0.030, -0.47), mat_interior)
	_hood_prop_rod = _add_part(_car_root, Vector3(0.025, 0.64, 0.025), Vector3(-0.58, 1.08, -1.36), mat_rim, Vector3(12.0, 0.0, -8.0))
	_hood_prop_rod.visible = false

	# Side doors outer shells, interior door cards, sill trims, armrests, rub-strips & chrome door handles
	for dx_side in [-0.88, 0.88]:
		_add_part(_car_root, Vector3(0.09, 0.64, 2.12), Vector3(dx_side, 0.52, 0.04), mat_paint)
	for side_s in [-1.0, 1.0]:
		_add_part(_car_root, Vector3(0.05, 0.78, 2.20), Vector3(side_s * 0.835, 0.47, 0.06), mat_interior)
		_add_part(_car_root, Vector3(0.07, 0.04, 2.16), Vector3(side_s * 0.835, 0.855, 0.06), mat_trim)
		_add_part(_car_root, Vector3(0.08, 0.06, 0.62), Vector3(side_s * 0.785, 0.60, -0.18), mat_dash)
		_add_part(_car_root, Vector3(0.08, 0.06, 0.62), Vector3(side_s * 0.785, 0.60, 0.68), mat_dash)
		_add_part(_car_root, Vector3(0.025, 0.045, 2.06), Vector3(side_s * 0.925, 0.46, 0.04), mat_trim)
		_add_part(_car_root, Vector3(0.03, 0.032, 0.13), Vector3(side_s * 0.935, 0.74, -0.18), mat_chrome)
		_add_part(_car_root, Vector3(0.03, 0.032, 0.13), Vector3(side_s * 0.935, 0.74, 0.68), mat_chrome)

	# Roof + sealed headliner + sun visors + properly raked A / B / C pillars
	_add_part(_car_root, Vector3(1.64, 0.06, 1.94), Vector3(0.0, 1.58, 0.22), mat_paint)
	_add_part(_car_root, Vector3(1.66, 0.032, 2.04), Vector3(0.0, 1.545, 0.24), mat_interior)
	_add_part(_car_root, Vector3(1.66, 0.042, 0.06), Vector3(0.0, 1.555, -0.755), mat_trim)
	for vx in [-0.42, 0.42]:
		_add_part(_car_root, Vector3(0.46, 0.018, 0.13), Vector3(vx, 1.51, -0.71), mat_interior, Vector3(12.0, 0.0, 0.0))
	for px in [-0.80, 0.80]:
		_add_part(_car_root, Vector3(0.07, 0.80, 0.08), Vector3(px, 1.21, -0.895), mat_trim, Vector3(22.0, 0.0, 0.0))  # A-pillar
		_add_part(_car_root, Vector3(0.07, 0.72, 0.09), Vector3(px * 1.025, 1.21, 0.28), mat_trim)  # B-pillar
		_add_part(_car_root, Vector3(0.08, 0.82, 0.11), Vector3(px, 1.21, 1.335), mat_paint, Vector3(-24.0, 0.0, 0.0))  # C-pillar

	# Angled windshield + trim + cowl vent + wipers + rear window
	var ws_front := _add_part(_car_root, Vector3(1.54, 0.78, 0.014), Vector3(0.0, 1.21, -0.905), mat_glass, Vector3(22.0, 0.0, 0.0))
	ws_front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_part(_car_root, Vector3(1.60, 0.03, 0.035), Vector3(0.0, 1.56, -0.76), mat_trim)
	_add_part(_car_root, Vector3(1.56, 0.028, 0.11), Vector3(0.0, 0.865, -1.035), mat_trim)
	_add_part(_car_root, Vector3(0.54, 0.014, 0.018), Vector3(-0.34, 0.885, -1.025), mat_trim, Vector3(0.0, 0.0, -4.0))
	_add_part(_car_root, Vector3(0.54, 0.014, 0.018), Vector3(0.34, 0.885, -1.025), mat_trim, Vector3(0.0, 0.0, -4.0))
	var ws_rear := _add_part(_car_root, Vector3(1.50, 0.78, 0.014), Vector3(0.0, 1.21, 1.345), mat_glass, Vector3(-24.0, 0.0, 0.0))
	ws_rear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Rear-view mirror at windshield top center (strictly separated Z planes: zero Z-fighting with hanger)
	_add_part(_car_root, Vector3(0.044, 0.014, 0.044), Vector3(0.0, 1.524, -0.785), mat_trim)
	_add_part(_car_root, Vector3(0.016, 0.072, 0.016), Vector3(0.0, 1.482, -0.790), mat_trim, Vector3(12.0, 0.0, 0.0))
	_add_part(_car_root, Vector3(0.22, 0.060, 0.020), Vector3(0.0, 1.435, -0.770), mat_trim)
	_add_part(_car_root, Vector3(0.204, 0.046, 0.004), Vector3(0.0, 1.435, -0.758), mat_mirror_face)

	# Side mirrors anchored at front door beltline (A-pillar base Z = -0.84)
	for sm_s in [-1.0, 1.0]:
		_add_part(_car_root, Vector3(0.07, 0.06, 0.08), Vector3(sm_s * 0.88, 0.87, -0.84), mat_trim)
		_add_part(_car_root, Vector3(0.15, 0.095, 0.09), Vector3(sm_s * 0.99, 0.90, -0.84), mat_paint)
		_add_part(_car_root, Vector3(0.13, 0.075, 0.01), Vector3(sm_s * 0.99, 0.90, -0.792), mat_mirror_face)

	# Upper dash pad, recessed knee bolster, center console, gear shifter, fascia stack, gauges & RHD steering wheel
	_add_part(_car_root, Vector3(1.72, 0.15, 0.40), Vector3(0.0, 0.88, -0.88), mat_dash)
	_add_part(_car_root, Vector3(1.72, 0.30, 0.34), Vector3(0.0, 0.66, -0.90), mat_dash)
	_add_part(_car_root, Vector3(0.24, 0.28, 1.04), Vector3(0.0, 0.28, -0.34), mat_dash)
	_add_part(_car_root, Vector3(0.03, 0.22, 0.03), Vector3(0.0, 0.50, -0.45), mat_trim, Vector3(-10.0, 0.0, 0.0))
	_add_part(_car_root, Vector3(0.055, 0.055, 0.055), Vector3(0.0, 0.61, -0.47), mat_rim)

	# Center stack fascia bezel, twin AC vents, radio deck, hazard switch & retro digital clock (separated Z depths)
	_add_part(_car_root, Vector3(0.32, 0.34, 0.04), Vector3(0.0, 0.74, -0.70), mat_trim)
	for ac_x in [-0.075, 0.075]:
		_add_part(_car_root, Vector3(0.10, 0.05, 0.012), Vector3(ac_x, 0.86, -0.678), mat_grille_dark)
	_add_part(_car_root, Vector3(0.24, 0.08, 0.012), Vector3(0.0, 0.72, -0.678), mat_grille_dark)
	_build_instrument_cluster(mat_dash, mat_trim)
	_add_part(_car_root, Vector3(0.038, 0.026, 0.014), Vector3(0.0, 0.82, -0.676), _hazard_dash_mat)
	var clock_lbl := Label3D.new()
	clock_lbl.position = Vector3(0.0, 0.77, -0.674)
	clock_lbl.pixel_size = 0.0014
	clock_lbl.font_size = 24
	clock_lbl.text = "01:47"
	clock_lbl.modulate = Color(0.95, 0.54, 0.18)
	_car_root.add_child(clock_lbl)

	# Steering column & rotating wheel at RHD Driver X = +0.42 (raked forward -22 deg cleanly below gauges)
	_add_part(_car_root, Vector3(0.065, 0.065, 0.26), Vector3(0.42, 0.79, -0.68), mat_trim, Vector3(-22.0, 0.0, 0.0))
	_steering_wheel = Node3D.new()
	_steering_wheel.position = Vector3(0.42, 0.845, -0.55)
	_steering_wheel.rotation_degrees.x = -22.0
	_car_root.add_child(_steering_wheel)
	for seg_i in range(12):
		var a := float(seg_i) * (TAU / 12.0)
		var rim_seg := _add_part(_steering_wheel, Vector3(0.078, 0.028, 0.028), Vector3(cos(a) * 0.138, sin(a) * 0.138, 0.0), mat_trim)
		rim_seg.rotation.z = a + PI * 0.5
	_add_part(_steering_wheel, Vector3(0.24, 0.030, 0.024), Vector3(0.0, -0.02, 0.0), mat_trim)
	_add_part(_steering_wheel, Vector3(0.032, 0.12, 0.024), Vector3(0.0, -0.07, 0.0), mat_trim)
	_add_part(_steering_wheel, Vector3(0.095, 0.075, 0.035), Vector3(0.0, 0.0, 0.0), mat_dash)

	# 4 Car Seats (cushions + thin backrests + compact headrests so rear seats see cleanly ahead)
	for i in range(4):
		var sp := SEAT_LOCAL_POS[i]
		_add_part(_car_root, Vector3(0.50, 0.12, 0.48), Vector3(sp.x, 0.41, sp.z - 0.04), mat_seat)
		_add_part(_car_root, Vector3(0.48, 0.56, 0.10), Vector3(sp.x, 0.72, sp.z + 0.18), mat_seat, Vector3(-10.0, 0.0, 0.0))
		_add_part(_car_root, Vector3(0.22, 0.13, 0.08), Vector3(sp.x, 1.04, sp.z + 0.22), mat_seat)

	# 4 Wheels with alloy rims, center caps & crossed spokes
	var wheel_coords := [
		Vector3(-0.88, 0.30, -1.36),
		Vector3(0.88, 0.30, -1.36),
		Vector3(-0.88, 0.30, 1.24),
		Vector3(0.88, 0.30, 1.24),
	]
	for wc in wheel_coords:
		var w_pivot := Node3D.new()
		w_pivot.position = wc
		_car_root.add_child(w_pivot)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.30
		cyl.bottom_radius = 0.30
		cyl.height = 0.20
		cyl.radial_segments = 14
		var tire := MeshInstance3D.new()
		tire.mesh = cyl
		tire.material_override = mat_tire
		tire.rotation_degrees.z = 90.0
		w_pivot.add_child(tire)
		var hub := CylinderMesh.new()
		hub.top_radius = 0.17
		hub.bottom_radius = 0.17
		hub.height = 0.21
		hub.radial_segments = 10
		var hub_mi := MeshInstance3D.new()
		hub_mi.mesh = hub
		hub_mi.material_override = mat_rim
		hub_mi.rotation_degrees.z = 90.0
		w_pivot.add_child(hub_mi)
		var cap := CylinderMesh.new()
		cap.top_radius = 0.055
		cap.bottom_radius = 0.055
		cap.height = 0.22
		cap.radial_segments = 8
		var cap_mi := MeshInstance3D.new()
		cap_mi.mesh = cap
		cap_mi.material_override = mat_chrome
		cap_mi.rotation_degrees.z = 90.0
		w_pivot.add_child(cap_mi)
		var out_x := signf(wc.x) * 0.108
		_add_part(w_pivot, Vector3(0.015, 0.28, 0.032), Vector3(out_x, 0.0, 0.0), mat_trim)
		_add_part(w_pivot, Vector3(0.015, 0.032, 0.28), Vector3(out_x, 0.0, 0.0), mat_trim)
		_car_wheels.append(w_pivot)

	# Front Center Grille (chrome surround + 4 horizontal slats + center badge)
	_add_part(_car_root, Vector3(0.80, 0.22, 0.03), Vector3(0.0, 0.625, -1.985), mat_grille_dark)
	_add_part(_car_root, Vector3(0.82, 0.022, 0.028), Vector3(0.0, 0.735, -2.008), mat_chrome)
	_add_part(_car_root, Vector3(0.82, 0.022, 0.028), Vector3(0.0, 0.515, -2.008), mat_chrome)
	for g_sx in [-0.40, 0.40]:
		_add_part(_car_root, Vector3(0.022, 0.24, 0.028), Vector3(g_sx, 0.625, -2.008), mat_chrome)
	for gy in [0.555, 0.595, 0.635, 0.675]:
		_add_part(_car_root, Vector3(0.76, 0.015, 0.026), Vector3(0.0, gy, -2.006), mat_trim)
	_add_part(_car_root, Vector3(0.76, 0.010, 0.024), Vector3(0.0, 0.625, -2.012), mat_chrome)
	_add_part(_car_root, Vector3(0.095, 0.068, 0.016), Vector3(0.0, 0.625, -2.018), mat_trim)
	_add_part(_car_root, Vector3(0.062, 0.044, 0.014), Vector3(0.0, 0.625, -2.027), mat_chrome)

	# Dual-Beam Headlamp Assemblies (housing, chrome bezel, parabolic reflector, dual bulbs, glass cover) & SpotLight3Ds
	for hx in [-0.58, 0.58]:
		var s_hx := signf(hx)
		_add_part(_car_root, Vector3(0.33, 0.21, 0.045), Vector3(hx, 0.625, -1.985), mat_trim)
		_add_part(_car_root, Vector3(0.33, 0.014, 0.020), Vector3(hx, 0.728, -2.006), mat_chrome)
		_add_part(_car_root, Vector3(0.33, 0.014, 0.020), Vector3(hx, 0.522, -2.006), mat_chrome)
		_add_part(_car_root, Vector3(0.29, 0.165, 0.014), Vector3(hx, 0.625, -2.004), mat_chrome)
		_add_part(_car_root, Vector3(0.13, 0.12, 0.014), Vector3(hx + s_hx * 0.065, 0.625, -2.014), _headlight_bulb_mat)
		_add_part(_car_root, Vector3(0.10, 0.10, 0.014), Vector3(hx - s_hx * 0.075, 0.625, -2.014), _headlight_bulb_mat)
		var hl_glass := _add_part(_car_root, Vector3(0.30, 0.175, 0.008), Vector3(hx, 0.625, -2.026), mat_headlamp_glass)
		hl_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_headlight_l = SpotLight3D.new()
	_headlight_l.position = Vector3(-0.58, 0.625, -2.08)
	_headlight_l.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	_headlight_l.light_color = Color(1.0, 0.93, 0.78)
	_headlight_l.light_energy = 7.5
	_headlight_l.spot_range = 48.0
	_headlight_l.spot_angle = 44.0
	_headlight_l.spot_attenuation = 0.85
	_car_root.add_child(_headlight_l)
	_headlight_r = SpotLight3D.new()
	_headlight_r.position = Vector3(0.58, 0.625, -2.08)
	_headlight_r.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	_headlight_r.light_color = Color(1.0, 0.93, 0.78)
	_headlight_r.light_energy = 7.5
	_headlight_r.spot_range = 48.0
	_headlight_r.spot_angle = 44.0
	_headlight_r.spot_attenuation = 0.85
	_car_root.add_child(_headlight_r)

	# Taillight clusters (housing, red lens, white reverse lens) & rear red SpotLight3Ds
	for tx in [-0.64, 0.64]:
		var s_tx := signf(tx)
		_add_part(_car_root, Vector3(0.42, 0.15, 0.03), Vector3(tx, 0.66, 2.045), mat_trim)
		_add_part(_car_root, Vector3(0.28, 0.13, 0.022), Vector3(tx + s_tx * 0.04, 0.66, 2.062), _taillight_mat)
		_add_part(_car_root, Vector3(0.11, 0.11, 0.018), Vector3(tx - s_tx * 0.15, 0.66, 2.060), mat_reverse_lens)
	_taillight_l = SpotLight3D.new()
	_taillight_l.position = Vector3(-0.64, 0.66, 2.12)
	_taillight_l.rotation_degrees = Vector3(-14.0, 180.0, 0.0)
	_taillight_l.light_color = Color(1.0, 0.10, 0.06)
	_taillight_l.light_energy = 3.2
	_taillight_l.spot_range = 9.5
	_taillight_l.spot_angle = 60.0
	_taillight_l.shadow_enabled = false
	_car_root.add_child(_taillight_l)
	_taillight_r = SpotLight3D.new()
	_taillight_r.position = Vector3(0.64, 0.66, 2.12)
	_taillight_r.rotation_degrees = Vector3(-14.0, 180.0, 0.0)
	_taillight_r.light_color = Color(1.0, 0.10, 0.06)
	_taillight_r.light_energy = 3.2
	_taillight_r.spot_range = 9.5
	_taillight_r.spot_angle = 60.0
	_taillight_r.shadow_enabled = false
	_car_root.add_child(_taillight_r)

	# 4 Amber Hazard Blinker Corners (wrap-around front fender corners + rear corners) & 4 Corner OmniLights
	var haz_specs := [
		{"pos": Vector3(-0.80, 0.625, -1.995), "sz": Vector3(0.13, 0.17, 0.085)},
		{"pos": Vector3(0.80, 0.625, -1.995), "sz": Vector3(0.13, 0.17, 0.085)},
		{"pos": Vector3(-0.82, 0.66, 2.055), "sz": Vector3(0.14, 0.13, 0.05)},
		{"pos": Vector3(0.82, 0.66, 2.055), "sz": Vector3(0.14, 0.13, 0.05)},
	]
	for hs in haz_specs:
		var hm := _make_mat(Color(0.48, 0.22, 0.02), 0.25, 0.0, Color.BLACK, 3.2)
		_hazard_mats.append(hm)
		_add_part(_car_root, hs["sz"], hs["pos"], hm)

	var haz_light_specs := [
		{"pos": Vector3(-0.80, 0.58, -2.14), "rot": Vector3(-12.0, 0.0, 0.0), "range": 5.2},
		{"pos": Vector3(0.80, 0.58, -2.14), "rot": Vector3(-12.0, 0.0, 0.0), "range": 5.2},
		{"pos": Vector3(-0.82, 0.64, 2.14), "rot": Vector3(-12.0, 180.0, 0.0), "range": 4.8},
		{"pos": Vector3(0.82, 0.64, 2.14), "rot": Vector3(-12.0, 180.0, 0.0), "range": 4.8},
	]
	for hl_spec in haz_light_specs:
		var hl := SpotLight3D.new()
		hl.position = hl_spec["pos"]
		hl.rotation_degrees = hl_spec["rot"]
		hl.light_color = Color(1.0, 0.54, 0.06)
		hl.light_energy = 0.0
		hl.spot_range = float(hl_spec["range"])
		hl.spot_angle = 55.0
		hl.shadow_enabled = false
		hl.visible = false
		_car_root.add_child(hl)
		_hazard_lights.append(hl)

	# Warm cabin dome light so seated teammates stay visible in the dark car
	_cabin_fill_light = OmniLight3D.new()
	_cabin_fill_light.position = Vector3(0.0, 1.44, 0.18)
	_cabin_fill_light.light_color = Color(0.95, 0.78, 0.55)
	_cabin_fill_light.light_energy = 0.52
	_cabin_fill_light.omni_range = 2.8
	_car_root.add_child(_cabin_fill_light)

	# Thick black/charcoal engine smoke plume pool (36 layered soot puffs across 3 hood seams)
	for si in range(36):
		var puff_r: float = lerpf(0.15, 0.22, fmod(float(si) * 0.37, 1.0))
		var smoke_sphere := SphereMesh.new()
		smoke_sphere.radius = puff_r
		smoke_sphere.height = puff_r * 1.85
		smoke_sphere.radial_segments = 10
		smoke_sphere.rings = 6
		var shade: float = lerpf(0.025, 0.095, fmod(float(si) * 0.61, 1.0))
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color(shade, shade, shade + 0.005, 0.0)
		sm.roughness = 0.98
		sm.metallic = 0.0
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var smi := MeshInstance3D.new()
		smi.mesh = smoke_sphere
		smi.material_override = sm
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		smi.visible = false
		_car_root.add_child(smi)
		_smoke_puffs.append({
			"node": smi,
			"mat": sm,
			"puff_r": puff_r,
			"seam_u": fmod(float(si) * 0.43, 1.0),
			"phase": float(si) / 36.0,
			"lane": -1.0 if (si % 3 == 0) else (1.0 if (si % 3 == 1) else 0.0),
			"drift_x": sin(float(si) * 2.17) * 0.34,
			"drift_z": -0.04 - absf(cos(float(si) * 1.53)) * 0.22,
		})


func _build_engine_bay(mat_paint: Material, mat_trim: Material, mat_rim: Material, mat_engine: Material) -> void:
	var mat_bay_dark := _make_mat(Color(0.045, 0.045, 0.05), 0.92, 0.08)
	var mat_aluminum := _make_mat(Color(0.46, 0.48, 0.50), 0.42, 0.72)
	var mat_rubber := _make_mat(Color(0.04, 0.04, 0.045), 0.90, 0.0)
	var mat_red_cap := _make_mat(Color(0.75, 0.12, 0.09), 0.45, 0.1)
	var mat_oil_cap := _make_mat(Color(0.86, 0.64, 0.08), 0.45, 0.1)
	var mat_coolant_tank := _make_mat(Color(0.68, 0.74, 0.72), 0.45, 0.05, Color.BLACK, 0.0, 0.85)
	var mat_rad_fins := _make_mat(Color(0.24, 0.26, 0.28), 0.48, 0.65)
	var mat_brass := _make_mat(Color(0.68, 0.54, 0.20), 0.35, 0.8)

	# Bay floor pan, frame rails & inner fender aprons (everything kept cleanly below closed hood Y = 0.82)
	_add_part(_car_root, Vector3(1.56, 0.06, 0.92), Vector3(0.0, 0.24, -1.50), mat_bay_dark)
	_add_part(_car_root, Vector3(0.10, 0.10, 0.88), Vector3(-0.48, 0.29, -1.50), mat_trim)
	_add_part(_car_root, Vector3(0.10, 0.10, 0.88), Vector3(0.48, 0.29, -1.50), mat_trim)
	_add_part(_car_root, Vector3(0.18, 0.34, 0.84), Vector3(-0.70, 0.54, -1.50), mat_paint)
	_add_part(_car_root, Vector3(0.18, 0.34, 0.84), Vector3(0.70, 0.54, -1.50), mat_paint)

	# Left & Right strut towers with mounting bolts
	for sx in [-0.62, 0.62]:
		var tower := MeshInstance3D.new()
		var t_cyl := CylinderMesh.new()
		t_cyl.top_radius = 0.11
		t_cyl.bottom_radius = 0.13
		t_cyl.height = 0.32
		t_cyl.radial_segments = 12
		tower.mesh = t_cyl
		tower.material_override = mat_paint
		tower.position = Vector3(sx, 0.56, -1.36)
		_car_root.add_child(tower)
		_add_part(_car_root, Vector3(0.08, 0.025, 0.08), Vector3(sx, 0.725, -1.36), mat_rim)

	# Upper radiator core support bar, ribbed radiator core, fan shroud & brass pressure cap
	_add_part(_car_root, Vector3(1.48, 0.055, 0.09), Vector3(0.0, 0.77, -1.91), mat_trim)
	_add_part(_car_root, Vector3(1.06, 0.44, 0.08), Vector3(0.0, 0.50, -1.87), mat_rad_fins)
	for ri in range(6):
		_add_part(_car_root, Vector3(0.96, 0.015, 0.095), Vector3(0.0, 0.34 + float(ri) * 0.06, -1.87), mat_trim)
	_add_part(_car_root, Vector3(0.44, 0.34, 0.06), Vector3(-0.14, 0.49, -1.80), mat_rubber)
	_add_part(_car_root, Vector3(0.065, 0.03, 0.065), Vector3(0.32, 0.75, -1.87), mat_brass)

	# Transverse Inline-4 engine block + aluminum cylinder head + black ribbed valve cover + oil cap + 4 coil packs
	_add_part(_car_root, Vector3(0.72, 0.24, 0.38), Vector3(-0.04, 0.42, -1.46), mat_engine)
	_add_part(_car_root, Vector3(0.68, 0.12, 0.34), Vector3(-0.04, 0.59, -1.46), mat_aluminum)
	_add_part(_car_root, Vector3(0.62, 0.085, 0.26), Vector3(-0.04, 0.69, -1.46), mat_trim)
	for rib_z in [-1.53, -1.46, -1.39]:
		_add_part(_car_root, Vector3(0.56, 0.018, 0.022), Vector3(-0.04, 0.74, rib_z), mat_aluminum)
	for ci in range(4):
		_add_part(_car_root, Vector3(0.045, 0.045, 0.045), Vector3(-0.22 + float(ci) * 0.12, 0.75, -1.46), mat_red_cap)
	_add_part(_car_root, Vector3(0.055, 0.03, 0.055), Vector3(0.20, 0.75, -1.42), mat_oil_cap)

	# Blown / cracked scorching + glowing hot exhaust manifold pipes curving to front
	_add_part(_car_root, Vector3(0.52, 0.07, 0.11), Vector3(-0.04, 0.56, -1.66), _engine_glow_mat)
	for pi in range(4):
		_add_part(_car_root, Vector3(0.045, 0.16, 0.05), Vector3(-0.22 + float(pi) * 0.12, 0.48, -1.70), _engine_glow_mat, Vector3(24.0, 0.0, 0.0))

	# Upper & lower rubber coolant hoses connecting engine head to radiator
	_add_part(_car_root, Vector3(0.05, 0.05, 0.28), Vector3(0.24, 0.66, -1.72), mat_rubber, Vector3(16.0, 12.0, 0.0))
	_add_part(_car_root, Vector3(0.055, 0.055, 0.32), Vector3(-0.34, 0.38, -1.72), mat_rubber, Vector3(-12.0, -14.0, 0.0))

	# Alternator cylinder + belt pulleys on left side of block
	var alt := MeshInstance3D.new()
	var a_cyl := CylinderMesh.new()
	a_cyl.top_radius = 0.075
	a_cyl.bottom_radius = 0.075
	a_cyl.height = 0.14
	a_cyl.radial_segments = 12
	alt.mesh = a_cyl
	alt.material_override = mat_aluminum
	alt.position = Vector3(-0.42, 0.56, -1.56)
	alt.rotation_degrees.z = 90.0
	_car_root.add_child(alt)
	_add_part(_car_root, Vector3(0.025, 0.22, 0.08), Vector3(-0.46, 0.48, -1.51), mat_rubber, Vector3(22.0, 0.0, 0.0))

	# Air filter box + intake hose on passenger side (+X)
	_add_part(_car_root, Vector3(0.26, 0.19, 0.28), Vector3(0.50, 0.56, -1.56), mat_rubber)
	_add_part(_car_root, Vector3(0.28, 0.03, 0.30), Vector3(0.50, 0.665, -1.56), mat_trim)
	_add_part(_car_root, Vector3(0.28, 0.065, 0.07), Vector3(0.32, 0.67, -1.34), mat_rubber, Vector3(0.0, -24.0, 0.0))

	# 12V Battery on driver side (-X) with red + and dark - terminals, coolant & brake reservoirs on firewall
	_add_part(_car_root, Vector3(0.24, 0.20, 0.18), Vector3(-0.54, 0.50, -1.66), mat_trim)
	_add_part(_car_root, Vector3(0.045, 0.035, 0.045), Vector3(-0.48, 0.615, -1.62), mat_red_cap)
	_add_part(_car_root, Vector3(0.04, 0.035, 0.04), Vector3(-0.59, 0.615, -1.62), mat_rim)
	_add_part(_car_root, Vector3(0.13, 0.18, 0.12), Vector3(0.54, 0.56, -1.24), mat_coolant_tank)
	_add_part(_car_root, Vector3(0.045, 0.025, 0.045), Vector3(0.54, 0.66, -1.24), mat_trim)
	_add_part(_car_root, Vector3(0.18, 0.18, 0.08), Vector3(-0.32, 0.62, -1.12), mat_trim)
	_add_part(_car_root, Vector3(0.11, 0.09, 0.10), Vector3(-0.32, 0.65, -1.20), mat_coolant_tank)

	# Engine bay inspection light (illuminates bay cleanly when hood props open in Act 2)
	_engine_bay_light = OmniLight3D.new()
	_engine_bay_light.position = Vector3(0.0, 1.02, -1.52)
	_engine_bay_light.light_color = Color(0.86, 0.90, 0.98)
	_engine_bay_light.light_energy = 0.0
	_engine_bay_light.omni_range = 2.6
	_car_root.add_child(_engine_bay_light)

	# Engine blowout forward flash SpotLight3D & 10 tiny fiery sparks bursting out of hood seam at t = 6.20s
	_blow_flash_light = SpotLight3D.new()
	_blow_flash_light.position = Vector3(0.0, 0.78, -2.06)
	_blow_flash_light.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	_blow_flash_light.light_color = Color(1.0, 0.44, 0.08)
	_blow_flash_light.light_energy = 0.0
	_blow_flash_light.spot_range = 4.5
	_blow_flash_light.spot_angle = 68.0
	_blow_flash_light.shadow_enabled = false
	_blow_flash_light.visible = false
	_car_root.add_child(_blow_flash_light)

	var mat_spark := _make_mat(Color(1.0, 0.62, 0.15), 0.2, 0.0, Color(1.0, 0.45, 0.06), 3.6)
	for spi in range(10):
		var seam_idx := spi % 3
		var sp_origin: Vector3
		var sp_dir: Vector3
		if seam_idx == 0:
			sp_origin = Vector3(-0.82, 0.84, -1.66)
			sp_dir = Vector3(-randf_range(0.9, 1.5), randf_range(0.45, 1.15), randf_range(-0.45, 0.25))
		elif seam_idx == 1:
			sp_origin = Vector3(0.82, 0.84, -1.66)
			sp_dir = Vector3(randf_range(0.9, 1.5), randf_range(0.45, 1.15), randf_range(-0.45, 0.25))
		else:
			sp_origin = Vector3(lerpf(-0.45, 0.45, float(spi) / 9.0), 0.80, -2.02)
			sp_dir = Vector3(sin(float(spi) * 1.9) * 0.7, randf_range(0.45, 1.15), -randf_range(0.9, 1.4))
		var spk := _add_part(_car_root, Vector3(0.032, 0.032, 0.065), sp_origin, mat_spark)
		spk.visible = false
		_blow_sparks.append({
			"node": spk,
			"origin": sp_origin,
			"dir": sp_dir,
			"delay": float(spi % 3) * 0.06,
		})


func _build_instrument_cluster(mat_dash: Material, mat_trim: Material) -> void:
	var cluster := Node3D.new()
	cluster.name = "InstrumentCluster"
	cluster.position = Vector3(0.42, 0.995, -0.682)
	cluster.rotation_degrees.x = -12.0
	_car_root.add_child(cluster)

	# Hooded matte binnacle casing & dark recessed meter backing (strictly separated Z planes)
	_add_part(cluster, Vector3(0.36, 0.13, 0.06), Vector3(0.0, 0.0, -0.028), mat_dash)
	_add_part(cluster, Vector3(0.36, 0.025, 0.09), Vector3(0.0, 0.068, 0.005), mat_trim)
	_add_part(cluster, Vector3(0.022, 0.13, 0.09), Vector3(-0.175, 0.0, 0.005), mat_trim)
	_add_part(cluster, Vector3(0.022, 0.13, 0.09), Vector3(0.175, 0.0, 0.005), mat_trim)
	var mat_dial_bg := _make_mat(Color(0.025, 0.035, 0.035), 0.7, 0.05)
	_add_part(cluster, Vector3(0.32, 0.105, 0.008), Vector3(0.0, -0.004, 0.008), mat_dial_bg)

	var mat_tick_green := _make_mat(Color(0.28, 0.85, 0.56), 0.3, 0.0, Color(0.26, 0.85, 0.54), 1.35)
	var mat_tick_red := _make_mat(Color(0.95, 0.18, 0.12), 0.3, 0.0, Color(0.95, 0.18, 0.12), 1.55)
	var mat_needle := _make_mat(Color(1.0, 0.32, 0.10), 0.2, 0.0, Color(1.0, 0.28, 0.08), 1.8)
	var mat_ring := _make_mat(Color(0.18, 0.20, 0.22), 0.45, 0.6)

	var dial_offsets: Array[float] = [-0.095, 0.095]
	for d_idx in range(2):
		var dx := dial_offsets[d_idx]
		var bezel := MeshInstance3D.new()
		var bz_cyl := CylinderMesh.new()
		bz_cyl.top_radius = 0.052
		bz_cyl.bottom_radius = 0.052
		bz_cyl.height = 0.006
		bz_cyl.radial_segments = 20
		bezel.mesh = bz_cyl
		bezel.material_override = mat_ring
		bezel.position = Vector3(dx, 0.004, 0.015)
		bezel.rotation_degrees.x = 90.0
		cluster.add_child(bezel)

		var face := MeshInstance3D.new()
		var fc_cyl := CylinderMesh.new()
		fc_cyl.top_radius = 0.047
		fc_cyl.bottom_radius = 0.047
		fc_cyl.height = 0.004
		fc_cyl.radial_segments = 20
		face.mesh = fc_cyl
		face.material_override = mat_dial_bg
		face.position = Vector3(dx, 0.004, 0.017)
		face.rotation_degrees.x = 90.0
		cluster.add_child(face)

		for ti in range(9):
			var frac := float(ti) / 8.0
			var deg := lerpf(115.0, -115.0, frac)
			var rad := deg_to_rad(deg)
			var is_red := (d_idx == 0 and ti >= 7)
			var tick := _add_part(
				cluster,
				Vector3(0.0035, 0.009, 0.003),
				Vector3(dx - sin(rad) * 0.038, 0.004 + cos(rad) * 0.038, 0.022),
				mat_tick_red if is_red else mat_tick_green
			)
			tick.rotation_degrees.z = deg

		# Center hub pin + rotating orange-red needle pivot
		_add_part(cluster, Vector3(0.010, 0.010, 0.004), Vector3(dx, 0.004, 0.025), mat_trim)
		var n_piv := Node3D.new()
		n_piv.position = Vector3(dx, 0.004, 0.029)
		cluster.add_child(n_piv)
		_add_part(n_piv, Vector3(0.0032, 0.034, 0.0025), Vector3(0.0, 0.015, 0.0), mat_needle)
		if d_idx == 0:
			_rpm_needle = n_piv
		else:
			_speedo_needle = n_piv

	# Center mini Temperature & Fuel gauges + warning LED strip
	_add_part(cluster, Vector3(0.038, 0.046, 0.004), Vector3(0.0, 0.016, 0.017), mat_dial_bg)
	for ti in range(5):
		var deg := lerpf(62.0, -62.0, float(ti) / 4.0)
		var rad := deg_to_rad(deg)
		var tick := _add_part(
			cluster,
			Vector3(0.0025, 0.006, 0.0025),
			Vector3(-sin(rad) * 0.017, 0.008 + cos(rad) * 0.017, 0.022),
			mat_tick_red if ti >= 3 else mat_tick_green
		)
		tick.rotation_degrees.z = deg

	_temp_needle = Node3D.new()
	_temp_needle.position = Vector3(0.0, 0.008, 0.028)
	cluster.add_child(_temp_needle)
	_add_part(_temp_needle, Vector3(0.0025, 0.016, 0.002), Vector3(0.0, 0.007, 0.0), mat_needle)

	# Bottom center warning icons: [TEMP] [CHECK ENG] [BATT]
	_add_part(cluster, Vector3(0.020, 0.012, 0.004), Vector3(-0.026, -0.032, 0.022), _warn_light_mat)
	_add_part(cluster, Vector3(0.020, 0.012, 0.004), Vector3(0.0, -0.032, 0.022), _check_eng_mat)
	_add_part(cluster, Vector3(0.020, 0.012, 0.004), Vector3(0.026, -0.032, 0.022), _batt_warn_mat)


func _build_squad_actors() -> void:
	for i in range(_squad_members.size()):
		var m: Dictionary = _squad_members[i]
		var char_name: String = str(m["character"])
		var avatar: Dictionary = m["avatar"]
		var role: String = str(m["role"])

		# 1. Seated Car Actor
		var car_skel: Node3D = RETRO_SKELETON_SCRIPT.create_character(char_name, avatar)
		car_skel.name = "CarActor_%d" % i
		car_skel.position = SEAT_LOCAL_POS[i]
		car_skel.rotation_degrees.y = 0.0  # -Z forward inside car
		_car_root.add_child(car_skel)
		car_skel.apply_seated_pose(i == 0, 0.0, 0.0, 0.0, 0.0, 0.0)
		if i == _local_seat_idx:
			car_skel.set_head_visible(false)
		_car_actors.append(car_skel)

		# 2. Roadside / Walking Actor
		var walk_skel: Node3D = RETRO_SKELETON_SCRIPT.create_character(char_name, avatar)
		walk_skel.name = "WalkActor_%d" % i
		walk_skel.visible = false
		add_child(walk_skel)
		_walk_actors.append(walk_skel)

		var spot := SpotLight3D.new()
		spot.light_color = Color(0.68, 0.42, 1.0) if role == "uv" else Color(1.0, 0.90, 0.72)
		spot.light_energy = 2.0
		spot.spot_range = 18.0
		spot.spot_angle = 36.0
		spot.position = Vector3(0.18, 1.15, -0.35)
		spot.visible = false
		walk_skel.add_child(spot)
		_walk_lights.append(spot)


func _build_pocong_prop() -> void:
	_pocong_actor = POCONG_SCENE.instantiate() as Node3D
	if not _pocong_actor:
		return
	_pocong_actor.name = "CutscenePocongActor"
	_pocong_actor.set("cutscene_controlled", true)
	add_child(_pocong_actor)
	if _pocong_actor.has_method("set_cutscene_mode"):
		_pocong_actor.set_cutscene_mode(true)
	_pocong_actor.position = Vector3(13.1, 0.12, -8.0)
	_pocong_actor.visible = false


func _build_distant_house_beacon() -> void:
	_distant_house_light = OmniLight3D.new()
	_distant_house_light.name = "Act2HouseBeacon"
	_distant_house_light.position = Vector3(14.0, 5.2, -16.5)
	_distant_house_light.light_color = Color(1.0, 0.78, 0.46)
	_distant_house_light.light_energy = 0.0
	_distant_house_light.omni_range = 38.0
	_distant_house_light.omni_attenuation = 1.1
	add_child(_distant_house_light)

	_roadside_fill_light = OmniLight3D.new()
	_roadside_fill_light.name = "Act2RoadsideFill"
	_roadside_fill_light.position = Vector3(11.6, 2.35, -124.6)
	_roadside_fill_light.light_color = Color(0.72, 0.80, 0.96)
	_roadside_fill_light.light_energy = 0.0
	_roadside_fill_light.omni_range = 12.0
	add_child(_roadside_fill_light)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 40
	add_child(_ui_layer)

	# Cinematic top/bottom letterbox bars (46px)
	for is_top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0.02, 0.015, 0.014, 0.92)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_right = 1.0
		if is_top:
			bar.anchor_top = 0.0
			bar.anchor_bottom = 0.0
			bar.offset_bottom = 46
		else:
			bar.anchor_top = 1.0
			bar.anchor_bottom = 1.0
			bar.offset_top = -46
		_ui_layer.add_child(bar)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_fade_rect)

	_impact_rect = ColorRect.new()
	_impact_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_impact_rect.color = Color(0.32, 0.02, 0.02, 0.0)
	_impact_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_impact_rect)

	var mono_font := SystemFont.new()
	mono_font.font_names = PackedStringArray(["Consolas", "Courier New", "Monospace"])

	var is_touch := _is_touch_device()

	_seat_tag_label = Label.new()
	_seat_tag_label.anchor_left = 0.0
	_seat_tag_label.anchor_top = 0.0
	_seat_tag_label.offset_left = 22
	_seat_tag_label.offset_top = 12
	_seat_tag_label.add_theme_font_override("font", mono_font)
	_seat_tag_label.add_theme_font_size_override("font_size", 20 if is_touch else 13)
	_seat_tag_label.add_theme_color_override("font_color", Color(0.84, 0.78, 0.68, 0.72))
	_seat_tag_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_seat_tag_label)

	_caption_label = Label.new()
	_caption_label.anchor_left = 0.06 if is_touch else 0.10
	_caption_label.anchor_right = 0.94 if is_touch else 0.90
	_caption_label.anchor_top = 0.77 if is_touch else 0.80
	_caption_label.anchor_bottom = 0.92 if is_touch else 0.91
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_label.add_theme_font_size_override("font_size", 28 if is_touch else 20)
	_caption_label.add_theme_color_override("font_color", Color(0.90, 0.85, 0.77))
	_caption_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.96))
	_caption_label.add_theme_constant_override("outline_size", 5)
	_caption_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_caption_label)

	var skip_sb := StyleBoxFlat.new()
	skip_sb.bg_color = Color(0.08, 0.06, 0.055, 0.92)
	skip_sb.border_color = Color(0.35, 0.16, 0.14, 0.80)
	skip_sb.set_border_width_all(1)
	skip_sb.set_corner_radius_all(0)

	var skip_hover := skip_sb.duplicate() as StyleBoxFlat
	skip_hover.bg_color = Color(0.18, 0.075, 0.07, 0.96)
	skip_hover.border_color = Color(0.78, 0.24, 0.18, 0.95)

	_skip_button = Button.new()
	_skip_button.anchor_left = 1.0
	_skip_button.anchor_right = 1.0
	_skip_button.anchor_top = 1.0
	_skip_button.anchor_bottom = 1.0
	if is_touch:
		_skip_button.offset_left = -196
		_skip_button.offset_right = -20
		_skip_button.offset_top = -104
		_skip_button.offset_bottom = -50
	else:
		_skip_button.offset_left = -168
		_skip_button.offset_right = -22
		_skip_button.offset_top = -92
		_skip_button.offset_bottom = -54
	_skip_button.text = "SKIP" if is_touch else "SKIP [SPACE]"
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.add_theme_font_override("font", mono_font)
	_skip_button.add_theme_font_size_override("font_size", 21 if is_touch else 13)
	_skip_button.add_theme_color_override("font_color", Color(0.88, 0.83, 0.74))
	_skip_button.add_theme_color_override("font_hover_color", Color(0.98, 0.92, 0.84))
	_skip_button.add_theme_stylebox_override("normal", skip_sb)
	_skip_button.add_theme_stylebox_override("hover", skip_hover)
	_skip_button.add_theme_stylebox_override("pressed", skip_hover)
	_skip_button.pressed.connect(_on_skip_pressed)
	_ui_layer.add_child(_skip_button)


func set_preview_seat(seat_idx: int) -> void:
	if _squad_members.is_empty():
		return
	var clamped := clampi(seat_idx, 0, _squad_members.size() - 1)
	if clamped == _local_seat_idx:
		return
	if _local_seat_idx >= 0 and _local_seat_idx < _car_actors.size() and is_instance_valid(_car_actors[_local_seat_idx]):
		_car_actors[_local_seat_idx].set_head_visible(true)
	_local_seat_idx = clamped
	if _local_seat_idx >= 0 and _local_seat_idx < _car_actors.size() and is_instance_valid(_car_actors[_local_seat_idx]):
		_car_actors[_local_seat_idx].set_head_visible(false)
	_update_shot(_elapsed, 0.016)


func jump_to_time(t: float) -> void:
	_elapsed = clampf(t, 0.0, TOTAL_DURATION - 0.01)
	_update_shot(_elapsed, 0.016)


func _on_skip_pressed() -> void:
	if _finished or _elapsed < 0.6:
		return
	finish()


func _input(event: InputEvent) -> void:
	if _finished:
		return
	var is_touch := _is_touch_device()
	if not is_touch and Input.get_mouse_mode() == Input.MOUSE_MODE_VISIBLE:
		# PC Pause Menu is open; do not skip or rotate cutscene while cursor is unlocked
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if _elapsed >= 0.6 and event.keycode in [KEY_SPACE, KEY_ENTER]:
			finish()
			get_viewport().set_input_as_handled()
			return


func _process(delta: float) -> void:
	if _finished:
		return
	_last_delta = delta
	_elapsed += delta
	if _elapsed >= TOTAL_DURATION:
		finish()
		return
	_update_shot(_elapsed, delta)


func _update_shot(t: float, delta: float) -> void:
	var fade_alpha := 0.0
	var impact_alpha := 0.0

	if t < ACT1_END:
		_update_act1_car_drive(t, delta)
		fade_alpha = clampf(1.0 - (t / 1.1), 0.0, 1.0)
		if t > ACT1_END - 0.85:
			fade_alpha = maxf(fade_alpha, clampf((t - (ACT1_END - 0.85)) / 0.85, 0.0, 1.0))

	elif t < ACT2_END:
		_update_act2_breakdown(t, delta)
		fade_alpha = clampf(1.0 - (t - ACT1_END) / 0.8, 0.0, 1.0)
		if t > ACT2_END - 0.8:
			fade_alpha = maxf(fade_alpha, clampf((t - (ACT2_END - 0.8)) / 0.8, 0.0, 1.0))

	elif t < ACT3_END:
		_update_act3_walk_and_gate(t, delta)
		fade_alpha = clampf(1.0 - (t - ACT2_END) / 0.75, 0.0, 1.0)
		if t > ACT3_END - 0.45:
			fade_alpha = maxf(fade_alpha, clampf((t - (ACT3_END - 0.45)) / 0.45, 0.0, 1.0))

	else:
		var out_alphas := _update_act4_knockout(t, delta)
		fade_alpha = out_alphas.x
		impact_alpha = out_alphas.y
		if t < ACT3_END + 0.35:
			fade_alpha = maxf(fade_alpha, clampf(1.0 - (t - ACT3_END) / 0.35, 0.0, 1.0))

	if _fade_rect:
		_fade_rect.color.a = fade_alpha
	if _impact_rect:
		_impact_rect.color.a = impact_alpha
	if _fp_torch:
		_fp_torch.visible = _fp_torch.light_energy > 0.01


func _update_act1_car_drive(t: float, delta: float) -> void:
	_car_root.visible = true
	# Pop front hood slightly ajar and rattle right on the engine blowout (t >= 6.20s)
	if t >= 6.20:
		var rattle: float = sin(t * 42.0) * 1.2 * exp(-(t - 6.20) * 2.5)
		_car_hood_pivot.rotation.x = deg_to_rad(3.8 + rattle)
	else:
		_car_hood_pivot.rotation.x = 0.0
	_hood_prop_rod.visible = false
	_set_pocong_visible(false)
	_set_distant_beacon(0.0)
	_restore_fog_density()
	_set_walk_actors_visible(false)
	_set_car_actors_visible(true)

	# Drive along Z = -127.6 toward +X, then engine blows at 6.20s and car comes to a dead stop by 8.40s on shoulder (7.5, 0.14, -123.8)
	var car_x: float
	var car_z: float
	var car_yaw_deg: float
	var car_speed: float
	var steer_rad: float
	var jerk_sum := 0.0

	var jerk_hits: Array[float] = [6.20, 6.95, 7.65]
	if t >= 6.20:
		if not _blow_played:
			_blow_played = true
			if _sfx_player and _sfx_engine_blow:
				_sfx_player.stream = _sfx_engine_blow
				_sfx_player.volume_db = -1.5
				_sfx_player.play()
		for ji in range(jerk_hits.size()):
			var ht := jerk_hits[ji]
			if t >= ht:
				jerk_sum += _jerk_wave(t, ht)
				if ji > 0 and ji > _last_jerk_idx and absf(t - ht) < 0.25:
					_last_jerk_idx = ji
					if _sfx_fx_player and _sfx_car_jerk:
						_sfx_fx_player.stream = _sfx_car_jerk
						_sfx_fx_player.volume_db = -5.0
						_sfx_fx_player.play()
	else:
		_last_jerk_idx = -1
		_blow_played = false

	if t < 6.2:
		car_x = lerpf(-70.0, -14.0, t / 6.2)
		car_z = -127.6 + sin(t * 0.7) * 0.14
		car_yaw_deg = -90.0 + cos(t * 0.7) * 1.2
		car_speed = 9.0
		steer_rad = sin(t * 0.9) * 0.08
	else:
		var bd_u := clampf((t - 6.2) / 2.2, 0.0, 1.0)
		var ease_stop := 1.0 - pow(1.0 - bd_u, 2.5)
		car_x = lerpf(-14.0, 7.5, ease_stop) - jerk_sum * 0.24
		var veer_u := smoothstep(0.10, 0.90, bd_u)
		car_z = lerpf(-127.6, -123.8, veer_u)
		car_yaw_deg = -90.0 + sin(bd_u * PI) * 11.0 + veer_u * 8.0 + sin(t * 19.0) * jerk_sum * 2.0
		car_speed = 0.0 if bd_u >= 0.99 else maxf(0.0, lerpf(8.5, 0.0, bd_u) - jerk_sum * 3.8)
		steer_rad = sin(t * 28.0) * jerk_sum * 0.45 + (0.26 if bd_u < 0.75 else 0.0)

	var bump_y := sin(t * 17.0) * 0.009 * clampf(car_speed / 9.0, 0.0, 1.0)
	var jerk_y := -jerk_sum * 0.065
	var car_pitch_deg := -jerk_sum * 4.2 + sin(t * 29.0) * jerk_sum * 2.0
	var car_roll_deg := sin(t * 32.0) * jerk_sum * 3.0
	_car_root.global_position = Vector3(car_x, 0.14 + bump_y + jerk_y, car_z)
	_car_root.rotation_degrees = Vector3(car_pitch_deg, car_yaw_deg, car_roll_deg)

	for w in _car_wheels:
		w.rotation.x -= (car_speed / 0.30) * delta
	if _steering_wheel:
		_steering_wheel.rotation.z = -steer_rad

	# Animate analog instrument needles (Speedo, RPM, Engine Temp)
	var speed_norm := clampf(car_speed / 10.5, 0.0, 1.0)
	var rpm_norm := clampf(0.45 + sin(t * 2.2) * 0.04, 0.0, 1.0) if t < 6.2 else clampf(jerk_sum * 0.48 + (0.14 if t < 7.5 else 0.0) * absf(sin(t * 20.0)), 0.0, 0.95)
	var temp_norm := clampf(lerpf(0.36, 0.99, smoothstep(5.4, 6.8, t)), 0.0, 1.0)
	if _speedo_needle:
		_speedo_needle.rotation_degrees.z = lerpf(115.0, -115.0, speed_norm)
	if _rpm_needle:
		_rpm_needle.rotation_degrees.z = lerpf(115.0, -115.0, rpm_norm)
	if _temp_needle:
		_temp_needle.rotation_degrees.z = lerpf(62.0, -62.0, temp_norm)

	# Headlights & taillights steady -> flicker on blowout -> remain lit on battery low-beam once stopped
	var hl_energy := 7.5
	var tl_energy := 3.2
	if t >= 6.2 and t < 7.6:
		var f_wave := sin(t * 42.0) * cos(t * 27.0)
		var dip := (f_wave > 0.05 or jerk_sum > 0.40)
		hl_energy = 1.6 if dip else 6.2
		tl_energy = 1.2 if dip else 3.2
	elif t >= 7.6:
		hl_energy = 4.8
		tl_energy = 3.2
	_set_headlights(hl_energy)
	_set_taillights(tl_energy)

	# Dashboard red warning lamps & hazard blinkers once stopped; thick black smoke pours out after blowout
	var warn_on := t >= 6.2 and fmod(t * 3.0, 1.0) < 0.62
	_set_warning_lamp(warn_on)
	_update_hazards(t >= 8.2, t)
	_update_smoke_plume(t >= 6.22, 0.88 if t < 8.4 else 1.0, t)
	_update_blow_effects(t)

	# Engine audio sputters & dies rapidly right after blowout
	if _engine_player and _engine_player.playing:
		if t < 6.2:
			_engine_player.pitch_scale = 1.0
			_engine_player.volume_db = -17.0
		elif t < 7.4:
			var stall_u := (t - 6.2) / 1.2
			_engine_player.pitch_scale = lerpf(1.0, 0.42, stall_u)
			_engine_player.volume_db = lerpf(-17.0, -34.0, stall_u)
		else:
			_engine_player.stop()

	# Pre-breakdown (t < 6.20s): everyone watches the road ahead.
	# Engine blowout & jolts (6.20s - 8.05s): forward/downward reaction toward smoking hood & gauges.
	# Post-breakdown (t >= 8.05s): staggered mutual look across the cabin after the engine blows up.
	var target_yaws: Array[float] = [
		deg_to_rad(68.0),                                            # Seat 0 (Driver) turns LEFT toward Seat 1
		deg_to_rad(-70.0),                                           # Seat 1 (Front Pass) turns RIGHT toward Seat 0
		deg_to_rad(58.0 if _squad_members.size() >= 4 else 32.0),    # Seat 2 (Rear Right) turns toward Seat 3 / front
		deg_to_rad(-58.0),                                           # Seat 3 (Rear Left) turns RIGHT toward Seat 2
	]

	var local_start_t := 8.05 + float(_local_seat_idx) * 0.14
	var base_yaw := sin(t * 0.65 + float(_local_seat_idx) * 1.1) * deg_to_rad(2.2)
	var base_pitch := -0.04
	if t >= 6.20 and t < 8.05:
		base_yaw = sin(t * 2.1) * deg_to_rad(5.0)
		base_pitch = -0.06 - jerk_sum * deg_to_rad(6.0)
	elif t >= 8.05:
		if _squad_members.size() > 1:
			var local_turn := smoothstep(local_start_t, local_start_t + 0.85, t)
			base_yaw = local_turn * target_yaws[clampi(_local_seat_idx, 0, 3)]
			base_pitch = lerpf(-0.06, -0.02, local_turn)
		else:
			var solo_glance := smoothstep(8.35, 9.25, t)
			base_yaw = solo_glance * deg_to_rad(28.0)
			base_pitch = lerpf(-0.10, -0.03, solo_glance)

	var total_yaw := base_yaw + _user_yaw
	var total_pitch := clampf(base_pitch + _user_pitch, deg_to_rad(-28.0), deg_to_rad(26.0))

	# Update all seated squad skeletons so teammates visibly turn toward each other after the engine blows
	for i in range(_car_actors.size()):
		var actor := _car_actors[i]
		if not is_instance_valid(actor):
			continue
		var peer_yaw := sin(t * 0.65 + float(i) * 1.1) * deg_to_rad(2.5)
		var peer_pitch := -0.04
		if t >= 6.20 and t < 8.05:
			peer_yaw = sin(t * 2.4 + float(i)) * deg_to_rad(5.0)
			peer_pitch = -0.07 - jerk_sum * deg_to_rad(6.0)
		elif t >= 8.05:
			if _squad_members.size() > 1:
				var seat_start := 8.05 + float(i) * 0.14
				var seat_turn := smoothstep(seat_start, seat_start + 0.85, t)
				peer_yaw = seat_turn * target_yaws[clampi(i, 0, 3)]
				peer_pitch = -0.03
			else:
				peer_yaw = 0.0
		var yaw_i := total_yaw if i == _local_seat_idx else peer_yaw
		var pitch_i := total_pitch if i == _local_seat_idx else peer_pitch
		actor.set_head_visible(i != _local_seat_idx)
		var anim_dt := 0.0 if t <= 0.05 else delta
		actor.apply_seated_pose(i == 0, steer_rad, yaw_i, pitch_i, anim_dt, t + float(i) * 0.7)

	# Place First-Person Camera cleanly at the local player's seat inside the moving car (with physical head-whip on jerks)
	var eye_local := SEAT_EYE_LOCAL[clampi(_local_seat_idx, 0, 3)] + Vector3(sin(t * 36.0) * jerk_sum * 0.015, -jerk_sum * 0.025, -jerk_sum * 0.075)
	_cam.global_position = _car_root.to_global(eye_local)
	var look_local_dir := (Basis(Vector3.UP, total_yaw) * Basis(Vector3.RIGHT, total_pitch)) * Vector3.FORWARD
	var look_world_target := _car_root.to_global(eye_local + look_local_dir * 4.0)
	_cam.look_at(look_world_target, Vector3.UP)
	_cam.fov = 68.0
	_fp_torch.light_energy = 0.0

	if _seat_tag_label:
		var seat_names := ["DRIVER SEAT", "FRONT PASSENGER", "REAR RIGHT SEAT", "REAR LEFT SEAT"]
		_seat_tag_label.text = "%s // %s" % [seat_names[clampi(_local_seat_idx, 0, 3)], str(_squad_members[_local_seat_idx]["name"]).to_upper()]
	if _caption_label:
		if t < 0.7:
			_caption_label.text = ""
		elif t < 6.0:
			_caption_label.text = "Late night on the old highway. Still miles from the nearest town..."
		elif t < 10.6:
			_caption_label.text = "Wait... the temperature gauge is spiking. Something just blew under the hood."
		else:
			_caption_label.text = ""


func _update_act2_breakdown(t: float, delta: float) -> void:
	if _seat_tag_label:
		_seat_tag_label.text = "ROADSIDE // KM 18"
	if _engine_player and _engine_player.playing:
		_engine_player.stop()

	_car_root.visible = true
	_car_root.global_position = Vector3(7.5, 0.14, -123.8)
	_car_root.rotation_degrees = Vector3(0.0, -82.0, 0.0)
	_car_hood_pivot.rotation.x = deg_to_rad(46.0)
	_hood_prop_rod.visible = true
	_set_headlights(4.8)
	_set_taillights(3.2)
	_set_warning_lamp(true)
	_update_hazards(true, t)
	_update_smoke_plume(true, 1.0, t)
	_update_blow_effects(t)

	_set_car_actors_visible(false)
	_set_walk_actors_visible(true)
	_set_pocong_visible(false)

	# Clear distant mist slightly and illuminate the far house so its silhouette & porch lights read down the 100m road
	if _world_env_ref:
		_world_env_ref.fog_density = 0.0032
	_set_distant_beacon(6.5)

	# Squad gathers around the smoking open engine bay, then reacts in staggered head-first turns with footsteps toward the lit house
	var stand_spots: Array[Vector3] = [
		Vector3(10.35, 0.14, -123.35),
		Vector3(10.15, 0.14, -124.45),
		Vector3(10.75, 0.14, -122.25),
		Vector3(9.45, 0.14, -125.15),
	]
	var driveway_spots: Array[Vector3] = [
		Vector3(10.95, 0.14, -122.35),
		Vector3(10.65, 0.14, -123.60),
		Vector3(11.35, 0.14, -121.35),
		Vector3(10.20, 0.14, -124.65),
	]
	var react_times: Array[float] = [14.40, 14.95, 15.35, 15.70]
	var engine_pt := Vector3(9.1, 0.95, -123.6)
	var house_look_pt := Vector3(16.0, 2.5, -24.0)

	for i in range(_walk_actors.size()):
		var skel := _walk_actors[i]
		if not is_instance_valid(skel):
			continue
		skel.visible = true
		if skel.has_method("set_head_visible"):
			skel.set_head_visible(true)

		var ci := clampi(i, 0, 3)
		var sp := stand_spots[ci]
		var dp := driveway_spots[ci]
		var car_dir := Vector3(engine_pt.x - sp.x, 0.0, engine_pt.z - sp.z).normalized()
		var house_dir := Vector3(house_look_pt.x - dp.x, 0.0, house_look_pt.z - dp.z).normalized()
		var car_yaw := atan2(-car_dir.x, -car_dir.z)
		var house_yaw := atan2(-house_dir.x, -house_dir.z)
		var yaw_delta := angle_difference(car_yaw, house_yaw)

		var rt := t - react_times[ci]
		var is_stepping := false
		var look_yaw := 0.0
		var chest_yaw := 0.0
		var look_pitch := deg_to_rad(-18.0)
		var point_w := 0.0

		if rt <= 0.0:
			skel.global_position = sp
			skel.rotation.y = car_yaw
			look_yaw = sin(t * 0.9 + float(i) * 1.4) * deg_to_rad(6.0)
		else:
			var head_lead_u := smoothstep(0.0, 0.55, rt)
			var step_u := smoothstep(0.38, 1.55, rt)
			skel.global_position = sp.lerp(dp, step_u)
			skel.rotation.y = car_yaw + yaw_delta * step_u
			var rem_angle := clampf(yaw_delta * (head_lead_u - step_u), deg_to_rad(-82.0), deg_to_rad(82.0))
			chest_yaw = clampf(rem_angle * 0.28, deg_to_rad(-24.0), deg_to_rad(24.0))
			look_yaw = rem_angle
			look_pitch = lerpf(deg_to_rad(-18.0), deg_to_rad(3.0), head_lead_u)
			is_stepping = rt >= 0.38 and rt <= 1.58
			if i == 0:
				point_w = smoothstep(0.55, 1.05, rt) * (1.0 - smoothstep(2.35, 2.95, rt))

		if skel.has_method("update_pose"):
			skel.update_pose(1.05 if is_stepping else 0.0, is_stepping, false, delta, false, "", false, 0.0, false, 0.0, 2, 1.0)
		if skel.has_method("apply_cutscene_look_and_gesture"):
			skel.apply_cutscene_look_and_gesture(look_yaw, look_pitch, chest_yaw, point_w, delta)
		if i < _walk_lights.size() and is_instance_valid(_walk_lights[i]):
			_walk_lights[i].visible = false

	# Two-beat Act 2 framing:
	# Beat 2A (11.5 - 14.8s): Front-3/4 shot facing the squad clearly as they inspect the smoking open hood
	# Beat 2B (14.8 - 19.5s): Sweep cleanly behind their North-side shoulders as they spot the lit house down the 100m driveway
	var cam_pos: Vector3
	var look_target: Vector3
	var cam_fov: float
	if t < ACT1_END + 3.3:
		var u2a := clampf((t - ACT1_END) / 3.3, 0.0, 1.0)
		var s2a := u2a * u2a * (3.0 - 2.0 * u2a)
		cam_pos = Vector3(lerpf(13.1, 13.2, s2a), lerpf(1.72, 1.76, s2a), lerpf(-126.3, -125.2, s2a))
		look_target = Vector3(9.5, 1.15, -123.6)
		cam_fov = 52.0
	else:
		var u2b := clampf((t - (ACT1_END + 3.3)) / (ACT2_END - (ACT1_END + 3.3)), 0.0, 1.0)
		var s2b := u2b * u2b * (3.0 - 2.0 * u2b)
		cam_pos = Vector3(lerpf(13.2, 11.2, s2b), lerpf(1.76, 2.05, s2b), lerpf(-125.2, -126.4, s2b))
		look_target = Vector3(lerpf(9.5, 16.0, s2b), lerpf(1.15, 2.8, s2b), lerpf(-123.6, -24.0, s2b))
		cam_fov = lerpf(52.0, 45.0, s2b)
	_cam.global_position = cam_pos
	_cam.look_at(look_target, Vector3.UP)
	_cam.fov = cam_fov
	_fp_torch.light_energy = 0.0

	if _caption_label:
		if t < ACT1_END + 3.5:
			_caption_label.text = "The engine is dead. No signal, no passing cars... nothing out here."
		elif t < ACT2_END - 0.6:
			_caption_label.text = "Wait. Down that side road... there is a house with its lights still on."
		else:
			_caption_label.text = ""


func _update_act3_walk_and_gate(t: float, delta: float) -> void:
	if _seat_tag_label:
		_seat_tag_label.text = "DRIVEWAY // FRONT GATE"
	_car_root.visible = false
	_set_headlights(0.0)
	_set_taillights(0.0)
	_set_pocong_visible(false)
	_update_hazards(false, t)
	_update_smoke_plume(false, 0.0, t)
	_update_blow_effects(-1.0)
	_set_distant_beacon(3.2)
	_restore_fog_density()

	# Keep FrontMainGate wide open inward throughout Act 3 so players walk cleanly through Z = -26.0
	_set_front_gate_angles(-95.0, 275.0)

	var u := clampf((t - ACT2_END) / (ACT3_END - ACT2_END), 0.0, 1.0)
	var su_walk := u * u * (3.0 - 2.0 * u)
	var lead_z := lerpf(-48.0, -19.2, su_walk)

	# Calm, measured walking footstep audio
	var step_bucket := int(t * 1.65)
	if step_bucket != _last_step_bucket:
		_last_step_bucket = step_bucket
		if _sfx_fx_player:
			_sfx_fx_player.stream = _sfx_step_1 if (step_bucket % 2 == 0) else _sfx_step_2
			_sfx_fx_player.volume_db = -15.0
			_sfx_fx_player.play()

	var lane_offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),      # Host lead -> lands cleanly at (14.5, -19.2) for Act 4
		Vector3(0.85, 0.0, 0.65),    # Teammate 2
		Vector3(-0.95, 0.0, 1.15),   # Teammate 3
		Vector3(1.25, 0.0, 1.55),    # Teammate 4
	]

	var first_person_beat := t >= ACT2_END + 3.8
	_set_walk_actors_visible(true)

	for i in range(_walk_actors.size()):
		var skel := _walk_actors[i]
		if not is_instance_valid(skel):
			continue
		var off := lane_offsets[clampi(i, 0, 3)]
		var pos_i := Vector3(16.0 + off.x, 0.12, lead_z + off.z)
		if pos_i.z > -26.0:
			var yard_u := clampf((pos_i.z + 26.0) / 6.8, 0.0, 1.0)
			pos_i.x = lerpf(pos_i.x, 14.5 + off.x, yard_u)
		skel.global_position = pos_i
		skel.rotation_degrees.y = 180.0
		var hide_self_fp := first_person_beat and (i == _local_seat_idx)
		skel.visible = not hide_self_fp
		if skel.has_method("set_head_visible"):
			skel.set_head_visible(true)
		if skel.has_method("update_pose"):
			var role := str(_squad_members[i]["role"])
			skel.update_pose(1.32, true, false, delta, false, role, false, 0.0, true, 0.0, 2, 1.0)
		if i < _walk_lights.size() and is_instance_valid(_walk_lights[i]):
			_walk_lights[i].visible = not hide_self_fp

	if not first_person_beat:
		# Beat 3A (19.5 - 23.3s): Smooth steady glide behind the squad approaching the wide-open gate
		var su := clampf((t - ACT2_END) / 3.8, 0.0, 1.0)
		var ease_cam := su * su * (3.0 - 2.0 * su)
		_cam.global_position = Vector3(lerpf(18.2, 17.2, ease_cam), lerpf(2.08, 1.82, ease_cam), lead_z - 4.2)
		_cam.look_at(Vector3(15.6, 1.56, lead_z + 16.0), Vector3.UP)
		_cam.fov = 56.0
		_fp_torch.light_energy = 0.0
	else:
		# Beat 3B (23.3 - 27.5s): Steady, immersive first-person approach through the open gate (minimal shake)
		var my_off := lane_offsets[clampi(_local_seat_idx, 0, 3)]
		var my_x := 16.0 + my_off.x
		var my_z := lead_z + my_off.z
		if my_z > -26.0:
			my_x = lerpf(my_x, 14.5 + my_off.x, clampf((my_z + 26.0) / 6.8, 0.0, 1.0))
		var bob := sin(t * 4.2) * 0.012
		_cam.global_position = Vector3(my_x, 1.62 + bob, my_z)
		_cam.look_at(Vector3(13.2 + sin(t * 0.55) * 0.20, 1.68, -11.0), Vector3.UP)
		_cam.rotation.z = sin(t * 2.1) * 0.0025
		_cam.fov = 66.0
		_fp_torch.light_energy = 2.8

	if _caption_label:
		if not first_person_beat:
			_caption_label.text = "The driveway feels endless... and the front gate is already wide open."
		elif t < ACT3_END - 0.5:
			_caption_label.text = "Hello? Anyone home? Our car broke down on the main road..."
		else:
			_caption_label.text = ""


func _update_act4_knockout(t: float, delta: float) -> Vector2:
	if _seat_tag_label:
		_seat_tag_label.text = "COMPOUND YARD // 01:52"
	_car_root.visible = false
	_set_distant_beacon(0.0)
	_restore_fog_density()

	var local_t := t - ACT3_END
	var fade_alpha := 0.0
	var impact_alpha := 0.0

	# Slam FrontMainGate shut in the first 0.25s
	var slam_u := clampf(local_t / 0.25, 0.0, 1.0)
	var slam_ease := slam_u * slam_u
	_set_front_gate_angles(lerpf(-95.0, 0.0, slam_ease), lerpf(275.0, 180.0, slam_ease))
	if local_t >= 0.12 and not _slam_played:
		_slam_played = true
		if _sfx_player and _sfx_slam:
			_sfx_player.stream = _sfx_slam
			_sfx_player.volume_db = -1.0
			_sfx_player.play()

	var start_pos := Vector3(14.5, 0.12, -19.2)
	var garage_pos := Vector3(40.42, 0.12, -15.72)
	var ambush_pos := Vector3(10.8, 0.12, -17.4)
	var look_base_fwd := Vector3(13.2, 1.66, -11.0)
	var look_gate_back := Vector3(16.0, 1.35, -26.0)
	var look_left_opp := Vector3(7.5, 1.62, -15.5)

	# Drive real Pocong actor (motionless Slendrina-style sighting, blink vanish, slow empty-yard sweep, then fast ambush):
	# - Phase A (0.00 .. 5.25s): Motionless peeking around the garage corner, staring straight back.
	# - Blink + Search Window (5.25 .. 7.80s): Hidden during blink & stunned 1.3s hold on empty garage + yard sweep.
	# - Phase B (>= 7.80s): Manifests on the opposite (-X) side, snapping camera rapidly at 8.30s -> 8.54s until knockout.
	_last_hop_thud_idx = -1
	if local_t < 5.0:
		_blink_click_played = false
	var pocong_visible_now := (local_t < 5.25) or (local_t >= 7.80)
	_set_pocong_visible(pocong_visible_now)

	var pocong_pos := garage_pos if local_t < 7.0 else ambush_pos
	var pocong_look_target := Vector3(start_pos.x, pocong_pos.y, start_pos.z)
	var pocong_chasing := local_t >= 8.54

	if _pocong_actor and is_instance_valid(_pocong_actor):
		_pocong_actor.global_position = pocong_pos
		if _pocong_actor.global_position.distance_to(pocong_look_target) > 0.05:
			_pocong_actor.look_at(pocong_look_target, Vector3.UP)
		_pocong_actor.rotation_degrees.z = -10.0 if local_t < 7.0 else 0.0
		if _pocong_actor.has_method("drive_cutscene_hop"):
			_pocong_actor.drive_cutscene_hop(pocong_chasing, 0.0, 0.0, delta)

	var pocong_face_world := pocong_pos + Vector3(0.0, 1.56, 0.0)
	var garage_face_pt := garage_pos + Vector3(0.0, 1.54, 0.0)

	# Teammates placed strictly clear of all 3 Act 4 sightlines (Gate -Z, Garage +X, Ambush -X/+Z)
	_set_walk_actors_visible(true)
	var clear_spots: Array[Vector3] = [
		Vector3(14.8, 0.12, -15.0),
		Vector3(16.5, 0.12, -14.6),
		Vector3(13.0, 0.12, -21.2),
		Vector3(17.4, 0.12, -21.0),
	]
	var spot_cursor := 0
	for i in range(_walk_actors.size()):
		var skel := _walk_actors[i]
		if not is_instance_valid(skel):
			continue
		if i == _local_seat_idx:
			skel.visible = false
			if i < _walk_lights.size() and is_instance_valid(_walk_lights[i]):
				_walk_lights[i].visible = false
			continue
		skel.visible = true
		skel.global_position = clear_spots[clampi(spot_cursor, 0, clear_spots.size() - 1)]
		spot_cursor += 1
		if local_t < 1.90:
			skel.rotation_degrees.y = 0.0
		elif local_t < 6.75:
			skel.rotation_degrees.y = 90.0
		elif local_t < 8.30:
			skel.rotation_degrees.y = 15.0
		else:
			skel.rotation_degrees.y = -65.0
		if skel.has_method("update_pose"):
			var downed := local_t > 10.90
			skel.update_pose(0.0, false, false, delta, false, str(_squad_members[i]["role"]), false, 0.0, local_t < 10.70, 0.0, 2, 1.0, false, downed)
		if i < _walk_lights.size() and is_instance_valid(_walk_lights[i]):
			_walk_lights[i].visible = local_t < 10.70

	# Camera: Gate Slam -> Garage Peek Sighting -> Blink Vanish -> Stunned Hold + Slow Sweep -> Fast Opposite Snap -> Knockout
	if local_t < 1.90:
		var turn_u := smoothstep(0.08, 0.95, local_t)
		_cam.global_position = Vector3(start_pos.x, 1.62, start_pos.z)
		_cam.look_at(look_base_fwd.lerp(look_gate_back, turn_u), Vector3.UP)
		_cam.fov = 66.0
		_fp_torch.light_energy = 2.8 if (int(local_t * 20.0) % 5 != 0 or local_t > 0.70) else 1.0
		if _caption_label:
			_caption_label.text = "Wait... did the gate just slam shut on its own?" if (local_t >= 0.25 and local_t < 1.85) else ""
	elif local_t < 5.10:
		if not _hum_played and _sfx_fx_player and _sfx_hum:
			_hum_played = true
			_sfx_fx_player.stream = _sfx_hum
			_sfx_fx_player.volume_db = -5.0
			_sfx_fx_player.play()
		var pan_u := smoothstep(1.90, 2.90, local_t)
		var gaze_target := look_gate_back.lerp(garage_face_pt, pan_u)
		_cam.global_position = Vector3(start_pos.x, 1.62, start_pos.z)
		_cam.look_at(gaze_target, Vector3.UP)
		_cam.fov = lerpf(66.0, 40.0, smoothstep(2.70, 4.70, local_t))
		_fp_torch.light_energy = 4.6
		if _caption_label:
			_caption_label.text = "Over by the garage... is someone peeking around the corner?" if (local_t >= 2.55 and local_t < 4.75) else ""
	elif local_t < 8.30:
		_cam.global_position = Vector3(start_pos.x, 1.62, start_pos.z)
		if local_t < 5.45:
			_cam.look_at(garage_face_pt, Vector3.UP)
			_cam.fov = 40.0
			if local_t >= 5.20 and local_t < 5.42:
				if not _blink_click_played and _sfx_player and _sfx_click:
					_blink_click_played = true
					_sfx_player.stream = _sfx_click
					_sfx_player.volume_db = -4.0
					_sfx_player.play()
				_fp_torch.light_energy = 0.0
			else:
				_fp_torch.light_energy = 1.2 if local_t >= 5.10 else 4.6
			if _caption_label:
				_caption_label.text = ""
		elif local_t < 6.75:
			var sway := Vector3(sin(local_t * 3.8) * 0.09, sin(local_t * 2.7) * 0.04, 0.0)
			_cam.look_at(garage_face_pt + sway, Vector3.UP)
			_cam.fov = lerpf(40.0, 58.0, smoothstep(5.45, 6.65, local_t))
			_fp_torch.light_energy = 4.2
			if _caption_label:
				_caption_label.text = "It was right there... where did it go?" if local_t >= 5.65 else ""
		else:
			var sweep_u := smoothstep(6.75, 8.30, local_t)
			var scan_sway := Vector3(0.0, sin((local_t - 6.75) * 4.2) * 0.08, 0.0)
			_cam.look_at(garage_face_pt.lerp(look_base_fwd, sweep_u) + scan_sway, Vector3.UP)
			_cam.fov = 58.0
			_fp_torch.light_energy = 3.2
			if _caption_label:
				_caption_label.text = "It was right there... where did it go?" if local_t < 7.55 else ""
	elif local_t < 8.54:
		# Sharp 0.24s whip-snap toward the opposite left side straight into the waiting Pocong
		var snap_u := clampf((local_t - 8.30) / 0.24, 0.0, 1.0)
		var snap_ease := 1.0 - pow(1.0 - snap_u, 3.0)
		_cam.global_position = Vector3(start_pos.x, 1.62, start_pos.z)
		_cam.look_at(look_base_fwd.lerp(pocong_face_world, snap_ease), Vector3.UP)
		_cam.fov = lerpf(58.0, 44.0, snap_ease)
		_fp_torch.light_energy = 3.4
		if _caption_label:
			_caption_label.text = ""
	elif local_t < 10.75:
		# Camera locked onto & zooming straight into Pocong's face right before knockout
		if not _pocong_scare_played:
			_pocong_scare_played = true
			if _sfx_player and _sfx_pocong_scare:
				_sfx_player.stream = _sfx_pocong_scare
				_sfx_player.volume_db = -1.0
				_sfx_player.play()
		if _caption_label:
			_caption_label.text = ""
		var lock_u := clampf((local_t - 8.54) / 2.21, 0.0, 1.0)
		var shake := Vector3(
			sin(local_t * 48.0) + 0.45 * cos(local_t * 71.0),
			cos(local_t * 43.0) + 0.45 * sin(local_t * 67.0),
			sin(local_t * 39.0) * 0.4
		) * lerpf(0.010, 0.028, lock_u)
		var stagger := Vector3(-0.35, 0.0, 0.18) * smoothstep(0.20, 0.95, lock_u)
		_cam.global_position = Vector3(start_pos.x, 1.62, start_pos.z) + stagger + shake
		_cam.look_at(pocong_face_world + shake * 1.1, Vector3.UP)
		_cam.rotation.z = sin(local_t * 31.0) * lerpf(0.012, 0.052, lock_u)
		_cam.fov = lerpf(44.0, 22.0, smoothstep(0.0, 0.88, lock_u))
		_fp_torch.light_energy = (3.4 if int(local_t * 24.0) % 3 != 0 else 0.45) if lock_u < 0.85 else 0.25
		var edge_pulse := 0.5 + 0.5 * sin(local_t * 16.0)
		impact_alpha = clampf(0.14 + lock_u * 0.36 + edge_pulse * 0.10, 0.0, 0.58)
	else:
		# Overwhelmed -> knocked onto the ground unconscious -> fade to black
		if not _knock_played:
			_knock_played = true
			if _sfx_fx_player and _sfx_thud:
				_sfx_fx_player.stream = _sfx_thud
				_sfx_fx_player.volume_db = -2.0
				_sfx_fx_player.play()
		if _caption_label:
			_caption_label.text = ""
		_fp_torch.light_energy = 0.0

		var faint_u := clampf((local_t - 10.75) / 1.55, 0.0, 1.0)
		var drop_ease := faint_u * faint_u * (3.0 - 2.0 * faint_u)
		_cam.global_position = Vector3(start_pos.x - 0.35 + drop_ease * 0.26, lerpf(1.62, 0.28, drop_ease), start_pos.z + 0.18)
		_cam.look_at(ambush_pos + Vector3(0.0, lerpf(1.56, 0.34, drop_ease), 0.0), Vector3.UP)
		_cam.rotation.z = lerpf(0.0, deg_to_rad(74.0), drop_ease)
		_cam.fov = lerpf(22.0, 34.0, drop_ease)
		impact_alpha = clampf(1.0 - (local_t - 10.75) / 0.45, 0.0, 1.0) * 0.56

		var blink_dark := 0.0
		if local_t >= 10.95 and local_t < 11.90:
			blink_dark = maxf(0.0, sin((local_t - 10.95) * PI * 1.4)) * 0.72
		fade_alpha = maxf(blink_dark, smoothstep(11.75, 13.00, local_t))

	return Vector2(fade_alpha, impact_alpha)


func _set_pocong_visible(vis: bool) -> void:
	if _pocong_actor and is_instance_valid(_pocong_actor):
		_pocong_actor.visible = vis


func _set_car_actors_visible(vis: bool) -> void:
	for a in _car_actors:
		if is_instance_valid(a):
			a.visible = vis


func _set_walk_actors_visible(vis: bool) -> void:
	for a in _walk_actors:
		if is_instance_valid(a):
			a.visible = vis


func _set_headlights(energy: float) -> void:
	var vis := energy > 0.01
	if _headlight_l:
		_headlight_l.light_energy = energy
		_headlight_l.visible = vis
	if _headlight_r:
		_headlight_r.light_energy = energy
		_headlight_r.visible = vis
	if _headlight_bulb_mat:
		_headlight_bulb_mat.emission_enabled = vis
		_headlight_bulb_mat.emission = Color(1.0, 0.92, 0.72) if vis else Color.BLACK
		_headlight_bulb_mat.emission_energy_multiplier = 4.6 if energy > 2.5 else (1.8 if energy > 0.1 else 0.0)
	if _fog_lens_mat:
		_fog_lens_mat.emission_enabled = vis
		_fog_lens_mat.emission = Color(1.0, 0.88, 0.62) if vis else Color.BLACK
		_fog_lens_mat.emission_energy_multiplier = 2.0 if energy > 2.5 else (0.7 if energy > 0.1 else 0.0)


func _set_taillights(energy: float) -> void:
	var vis := energy > 0.01
	if _taillight_l:
		_taillight_l.light_energy = energy
		_taillight_l.visible = vis
	if _taillight_r:
		_taillight_r.light_energy = energy
		_taillight_r.visible = vis
	if _taillight_mat:
		_taillight_mat.emission_enabled = vis
		_taillight_mat.emission = Color(1.0, 0.08, 0.05) if vis else Color.BLACK
		_taillight_mat.emission_energy_multiplier = 4.2 if energy > 1.0 else (1.6 if energy > 0.1 else 0.0)


func _set_warning_lamp(on: bool) -> void:
	if _warn_light_mat:
		_warn_light_mat.emission_enabled = on
		_warn_light_mat.emission = Color(1.0, 0.14, 0.08) if on else Color.BLACK
		_warn_light_mat.emission_energy_multiplier = 2.4 if on else 0.0
	if _check_eng_mat:
		_check_eng_mat.emission_enabled = on
		_check_eng_mat.emission = Color(1.0, 0.52, 0.06) if on else Color.BLACK
		_check_eng_mat.emission_energy_multiplier = 2.0 if on else 0.0
	if _batt_warn_mat:
		_batt_warn_mat.emission_enabled = on
		_batt_warn_mat.emission = Color(0.95, 0.10, 0.08) if on else Color.BLACK
		_batt_warn_mat.emission_energy_multiplier = 1.9 if on else 0.0
	if _engine_glow_mat:
		_engine_glow_mat.emission_enabled = on
		_engine_glow_mat.emission = Color(0.75, 0.20, 0.04) if on else Color.BLACK
		_engine_glow_mat.emission_energy_multiplier = 0.85 if on else 0.0


func _update_hazards(active: bool, t: float) -> void:
	var pulse_on := active and (fmod(t, 0.72) < 0.36)
	if active and pulse_on != _last_hazard_on:
		_last_hazard_on = pulse_on
		if pulse_on and _elapsed >= ACT1_END and _elapsed < ACT2_END and _sfx_fx_player and _sfx_click:
			_sfx_fx_player.stream = _sfx_click
			_sfx_fx_player.volume_db = -21.0
			_sfx_fx_player.play()
	elif not active:
		_last_hazard_on = false

	for hm in _hazard_mats:
		hm.emission_enabled = pulse_on
		hm.albedo_color = Color(1.0, 0.62, 0.08) if pulse_on else Color(0.48, 0.22, 0.02)
		hm.emission = Color(1.0, 0.54, 0.04) if pulse_on else Color.BLACK
		hm.emission_energy_multiplier = 4.2 if pulse_on else 0.0
	if _hazard_dash_mat:
		_hazard_dash_mat.emission_enabled = pulse_on
		_hazard_dash_mat.emission = Color(1.0, 0.25, 0.05) if pulse_on else Color.BLACK
		_hazard_dash_mat.emission_energy_multiplier = 1.8 if pulse_on else 0.0
	for i: int in range(_hazard_lights.size()):
		var hl := _hazard_lights[i]
		hl.visible = pulse_on
		hl.light_energy = (2.4 if i < 2 else 2.0) if pulse_on else 0.0


func _update_smoke_plume(active: bool, intensity: float, t: float) -> void:
	var is_hood_open := (_elapsed >= ACT1_END and _elapsed < ACT2_END) or (_car_hood_pivot and _car_hood_pivot.rotation.x > 0.18)
	for p in _smoke_puffs:
		var node := p["node"] as MeshInstance3D
		var mat := p["mat"] as StandardMaterial3D
		if not active:
			node.visible = false
			continue
		node.visible = true
		var life := fmod(t * 0.58 + float(p["phase"]), 1.0)
		var lane: float = float(p.get("lane", 0.0))
		var seam_u: float = float(p.get("seam_u", 0.5))
		var drift_x: float = float(p["drift_x"])
		var drift_z: float = float(p["drift_z"])
		var px: float
		var py: float
		var pz: float
		var sc: float
		var alpha: float
		if is_hood_open:
			# Open hood in Act 2: thick black plume rises directly out of the exposed engine bay
			var base_x := lane * 0.24 + (seam_u - 0.5) * 0.22
			var base_z := -1.58
			var base_y := 0.74
			var rise_h := 2.55
			px = base_x + drift_x * life * 1.15
			py = base_y + life * rise_h
			pz = base_z + drift_z * life
			sc = lerpf(0.45, 1.95, life)
			alpha = clampf(sin(life * PI) * 0.84 * intensity, 0.0, 0.88)
		else:
			# Closed/ajar hood in Act 1: 3 realistic escape points along left seam, right seam, and front lip/grille
			if lane < -0.5:
				var base_x := -0.82
				var base_z := lerpf(-1.90, -1.42, seam_u)
				var base_y := 0.845
				px = base_x - (0.12 + life * 0.54) + drift_x * life * 0.28
				py = base_y + life * 1.42
				pz = base_z + life * 0.14 + drift_z * life * 0.30
			elif lane > 0.5:
				var base_x := 0.82
				var base_z := lerpf(-1.90, -1.42, seam_u)
				var base_y := 0.845
				px = base_x + (0.12 + life * 0.54) + drift_x * life * 0.28
				py = base_y + life * 1.42
				pz = base_z + life * 0.14 + drift_z * life * 0.30
			else:
				var base_x := lerpf(-0.56, 0.56, seam_u)
				var base_z := -2.03
				var base_y := 0.78
				px = base_x + drift_x * life * 0.62
				py = base_y + life * 1.50
				pz = base_z - (0.10 + 0.20 * sin(life * PI * 0.65)) + life * 0.34 + drift_z * life * 0.25
			sc = lerpf(0.30, 1.25, life)
			alpha = clampf(sin(life * PI) * 0.80 * intensity, 0.0, 0.86)

		# Hard Windshield Anti-Clip Guard: keep every puff clear in front of the raked windshield plane
		var cur_r: float = float(p.get("puff_r", 0.20)) * sc
		if absf(px) < (0.88 + cur_r) and py < (1.68 + cur_r):
			var ws_t := clampf((py - 0.85) / 0.72, 0.0, 1.0)
			var ws_z := lerpf(-1.04, -0.75, ws_t)
			var max_safe_z := ws_z - cur_r - 0.08
			if pz > max_safe_z:
				pz = max_safe_z

		node.position = Vector3(px, py, pz)
		node.scale = Vector3.ONE * sc
		mat.albedo_color.a = alpha


func _update_blow_effects(t: float) -> void:
	if _engine_bay_light and is_instance_valid(_engine_bay_light):
		var bay_on := t >= ACT1_END and t < ACT2_END
		_engine_bay_light.visible = bay_on
		_engine_bay_light.light_energy = 0.85 if bay_on else 0.0

	var blow_dt := t - 6.20
	var blow_active := t >= 6.20 and blow_dt <= 0.85
	if _blow_flash_light and is_instance_valid(_blow_flash_light):
		_blow_flash_light.visible = blow_active
		if blow_active:
			var flicker := 0.6 + 0.4 * sin(t * 68.0)
			_blow_flash_light.light_energy = exp(-blow_dt * 6.0) * 4.2 * flicker
		else:
			_blow_flash_light.light_energy = 0.0

	for sp in _blow_sparks:
		var snode := sp["node"] as MeshInstance3D
		if not is_instance_valid(snode):
			continue
		var sd := blow_dt - float(sp["delay"])
		if not blow_active or sd < 0.0 or sd > 0.65:
			snode.visible = false
			continue
		snode.visible = true
		var dir: Vector3 = sp["dir"]
		var origin: Vector3 = sp.get("origin", Vector3(0.0, 0.80, -2.02))
		snode.position = origin + dir * (sd * 1.9) + Vector3(0.0, -4.5 * sd * sd, 0.0)
		var sc := maxf(0.1, 1.0 - sd / 0.65)
		snode.scale = Vector3.ONE * sc


func _jerk_wave(t: float, hit_t: float) -> float:
	var dt := t - hit_t
	if dt < 0.0 or dt > 0.75:
		return 0.0
	return exp(-dt * 6.5) * (0.65 + 0.55 * sin(dt * 34.0))


func _set_front_gate_angles(left_y_deg: float, right_y_deg: float) -> void:
	if _gate_left_leaf and is_instance_valid(_gate_left_leaf):
		_gate_left_leaf.rotation_degrees.y = left_y_deg
	if _gate_right_leaf and is_instance_valid(_gate_right_leaf):
		_gate_right_leaf.rotation_degrees.y = right_y_deg


func _set_distant_beacon(energy: float) -> void:
	if _distant_house_light and is_instance_valid(_distant_house_light):
		_distant_house_light.visible = energy > 0.01
		_distant_house_light.light_energy = energy
	if _roadside_fill_light and is_instance_valid(_roadside_fill_light):
		var fill_on := _elapsed >= ACT1_END and _elapsed < ACT2_END and energy > 0.0
		_roadside_fill_light.visible = fill_on
		_roadside_fill_light.light_energy = 1.75 if fill_on else 0.0


func _restore_fog_density() -> void:
	if _world_env_ref and _saved_fog_density >= 0.0:
		_world_env_ref.fog_density = _saved_fog_density


func _make_engine_hum_wav() -> AudioStreamWAV:
	var mix_rate := 22050
	var count := mix_rate  # 1s seamless loop
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var ph := float(i) / float(mix_rate)
		var s := sin(ph * TAU * 48.0) * 0.45 + sin(ph * TAU * 96.0) * 0.25 + sin(ph * TAU * 144.0) * 0.12
		data.encode_s16(i * 2, clampi(int(s * 12000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	return wav


func _make_knockout_thud_wav() -> AudioStreamWAV:
	var mix_rate := 22050
	var count := int(mix_rate * 0.9)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var sec := float(i) / float(mix_rate)
		var thud := sin(sec * TAU * lerpf(115.0, 32.0, minf(sec / 0.22, 1.0))) * exp(-sec * 11.0)
		var ring := sin(sec * TAU * 2350.0) * exp(-sec * 2.2) * 0.08 * smoothstep(0.06, 0.22, sec)
		var s := clampf(thud * 0.85 + ring, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(s * 24000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	return wav


func _make_hop_thud_wav() -> AudioStreamWAV:
	var mix_rate := 22050
	var count := int(mix_rate * 0.16)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var sec := float(i) / float(mix_rate)
		var thump := sin(sec * TAU * lerpf(98.0, 34.0, minf(sec / 0.09, 1.0))) * exp(-sec * 24.0)
		data.encode_s16(i * 2, clampi(int(thump * 20000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	return wav


func _make_car_jerk_wav() -> AudioStreamWAV:
	var mix_rate := 22050
	var count := int(mix_rate * 0.36)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var sec := float(i) / float(mix_rate)
		var clunk := sin(sec * TAU * lerpf(160.0, 42.0, minf(sec / 0.14, 1.0))) * exp(-sec * 16.0)
		var sputter := sin(sec * TAU * 64.0) * exp(-sec * 9.0) * 0.45
		var s := clampf(clunk * 0.8 + sputter, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(s * 22000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	return wav


func _make_engine_blow_wav() -> AudioStreamWAV:
	var mix_rate := 22050
	var count := int(mix_rate * 1.15)
	var data := PackedByteArray()
	data.resize(count * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40771
	for i in range(count):
		var sec := float(i) / float(mix_rate)
		var bang := sin(sec * TAU * lerpf(140.0, 28.0, minf(sec / 0.18, 1.0))) * exp(-sec * 12.0) * 0.90
		var crunch := sin(sec * TAU * 310.0) * exp(-sec * 24.0) * 0.35
		var hiss_env := smoothstep(0.03, 0.10, sec) * exp(-maxf(0.0, sec - 0.10) * 3.2)
		var hiss := rng.randf_range(-1.0, 1.0) * hiss_env * 0.42
		var s := clampf(bang + crunch + hiss, -1.0, 1.0)
		data.encode_s16(i * 2, clampi(int(s * 28000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	return wav


func finish() -> void:
	if _finished:
		return
	_finished = true
	_set_front_gate_angles(0.0, 180.0)
	_restore_fog_density()
	_set_distant_beacon(0.0)
	if _cam:
		_cam.current = false
	for ap in [_sfx_player, _sfx_fx_player, _engine_player]:
		if ap and ap.playing:
			ap.stop()
	cutscene_finished.emit()
	queue_free()
