class_name LobbyStage3D
extends Node3D

## 3D Front Car Porch at Midnight Lobby Stage with 4 fixed player slots.
## Displays 1..4 joined players using their chosen Story character or Custom avatar,
## their held flashlight/lantern, idle breathing, and Name + READY status tags.

const RETRO_SKELETON_SCRIPT := preload("res://scripts/retro_skeleton.gd")

const SLOT_POSITIONS: Array[Vector3] = [
	Vector3(-1.42, 0.0, 0.14),
	Vector3(-0.48, 0.0, -0.14),
	Vector3(0.48, 0.0, -0.14),
	Vector3(1.42, 0.0, 0.14),
]
# RetroSkeleton faces -Z by default, so +180 deg turns them to face the camera (+Z)
const SLOT_YAW_DEG: Array[float] = [166.0, 174.0, -174.0, -166.0]

var _cam: Camera3D = null
var _porch_light: OmniLight3D = null
var _time: float = 0.0
var _slot_pads: Array[MeshInstance3D] = []
var _slot_roots: Array[Node3D] = []
var _slot_skels: Array[Node3D] = [null, null, null, null]
var _slot_held_modes: Array[String] = ["", "", "", ""]
var _slot_sigs: Array[String] = ["", "", "", ""]
var _slot_labels: Array[Label3D] = [null, null, null, null]
var _is_mobile_framing: bool = false


func _ready() -> void:
	_build_environment_and_porch()


func set_mobile_framing(is_mobile: bool) -> void:
	_is_mobile_framing = is_mobile
	_apply_camera_framing()


func _apply_camera_framing() -> void:
	if _cam == null or not is_instance_valid(_cam):
		return
	if _is_mobile_framing:
		_cam.fov = 45.0
		_cam.position = Vector3(0.0, 1.25, 7.15)
		_cam.look_at(Vector3(0.0, -0.05, 0.0), Vector3.UP)
	else:
		_cam.fov = 46.0
		_cam.position = Vector3(0.0, 1.34, 5.75)
		_cam.look_at(Vector3(0.0, 0.68, 0.0), Vector3.UP)


func _build_environment_and_porch() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.020, 0.036)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.16, 0.20, 0.30)
	env.ambient_light_energy = 0.42
	env.fog_enabled = true
	env.fog_light_color = Color(0.025, 0.032, 0.055)
	env.fog_density = 0.038
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_cam = Camera3D.new()
	_cam.current = true
	add_child(_cam)
	_apply_camera_framing()

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.45, 0.56, 0.82)
	moon.light_energy = 0.42
	moon.rotation_degrees = Vector3(-48.0, 28.0, 0.0)
	moon.shadow_enabled = true
	add_child(moon)

	_porch_light = OmniLight3D.new()
	_porch_light.position = Vector3(0.0, 2.78, 0.40)
	_porch_light.omni_range = 10.5
	_porch_light.light_energy = 2.85
	_porch_light.light_color = Color(1.0, 0.72, 0.38)
	_porch_light.shadow_enabled = true
	add_child(_porch_light)

	var front_fill := OmniLight3D.new()
	front_fill.position = Vector3(0.0, 1.65, 3.35)
	front_fill.omni_range = 9.0
	front_fill.light_energy = 0.85
	front_fill.light_color = Color(0.66, 0.75, 0.94)
	add_child(front_fill)

	# Materials
	var mat_driveway := _make_mat(Color(0.11, 0.11, 0.12), 0.92)
	var mat_porch_tile := _make_mat(Color(0.18, 0.16, 0.15), 0.84)
	var mat_wall := _make_mat(Color(0.24, 0.23, 0.21), 0.90)
	var mat_roof := _make_mat(Color(0.10, 0.07, 0.06), 0.88)
	var mat_wood := _make_mat(Color(0.18, 0.11, 0.07), 0.82)
	var mat_iron := _make_mat(Color(0.06, 0.06, 0.07), 0.55, 0.35)
	var mat_glass := _make_mat(Color(0.04, 0.05, 0.08), 0.18, 0.1)

	# Driveway & raised porch floor
	_add_box(Vector3(0.0, -0.26, 1.5), Vector3(14.0, 0.5, 10.0), mat_driveway)
	_add_box(Vector3(0.0, -0.04, -1.0), Vector3(7.4, 0.12, 3.6), mat_porch_tile)

	# House facade wall behind the 4 slots
	_add_box(Vector3(0.0, 1.85, -2.35), Vector3(11.0, 3.8, 0.35), mat_wall)
	# Porch roof overhang & two wider concrete support pillars
	_add_box(Vector3(0.0, 3.18, -0.55), Vector3(8.8, 0.22, 3.8), mat_roof)
	_add_box(Vector3(-3.15, 1.55, 0.85), Vector3(0.28, 3.1, 0.28), mat_wall)
	_add_box(Vector3(3.15, 1.55, 0.85), Vector3(0.28, 3.1, 0.28), mat_wall)

	# Front wooden door + frame + brass knob
	_add_box(Vector3(0.0, 1.12, -2.16), Vector3(1.12, 2.24, 0.08), mat_wood)
	var mat_brass := _make_mat(Color(0.75, 0.58, 0.22), 0.32, 0.75)
	_add_box(Vector3(0.42, 1.05, -2.10), Vector3(0.05, 0.08, 0.06), mat_brass)

	# Two dark barred windows on left & right of front door
	for wx in [-1.75, 1.75]:
		_add_box(Vector3(wx, 1.42, -2.16), Vector3(1.10, 1.05, 0.06), mat_glass)
		_add_box(Vector3(wx, 1.42, -2.12), Vector3(1.16, 0.06, 0.05), mat_wood)
		for bx in [-0.32, 0.0, 0.32]:
			_add_box(Vector3(wx + bx, 1.42, -2.11), Vector3(0.025, 1.02, 0.025), mat_iron)

	# Hanging porch lantern fixture
	_add_box(Vector3(0.0, 2.96, 0.40), Vector3(0.03, 0.24, 0.03), mat_iron)
	var mat_bulb := _make_mat(Color(1.0, 0.85, 0.55), 0.2, 0.0, Color(1.0, 0.72, 0.32))
	_add_box(Vector3(0.0, 2.80, 0.40), Vector3(0.14, 0.16, 0.14), mat_bulb)

	# 4 Squad Slot Pads & Anchor Roots
	for i in range(4):
		var slot_root := Node3D.new()
		slot_root.name = "SquadSlot_%d" % i
		slot_root.position = SLOT_POSITIONS[i]
		slot_root.rotation_degrees.y = SLOT_YAW_DEG[i]
		add_child(slot_root)
		_slot_roots.append(slot_root)

		var pad := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.38
		cm.bottom_radius = 0.40
		cm.height = 0.02
		cm.radial_segments = 20
		pad.mesh = cm
		pad.position = Vector3(0.0, 0.01, 0.0)
		var p_mat := _make_mat(Color(0.20, 0.22, 0.26), 0.75)
		pad.material_override = p_mat
		slot_root.add_child(pad)
		_slot_pads.append(pad)


func sync_players(players_dict: Dictionary, my_id: int, is_story: bool, raw_f_mode: String) -> void:
	if _slot_roots.size() < 4:
		return

	# Order peers consistently: Host (1) first, then ascending peer IDs
	var ordered_pids: Array[int] = []
	if players_dict.has(1):
		ordered_pids.append(1)
	var other_pids: Array[int] = []
	for pid in players_dict.keys():
		var ipid := int(pid)
		if ipid != 1:
			other_pids.append(ipid)
	other_pids.sort()
	ordered_pids.append_array(other_pids)

	for slot_i in range(4):
		if slot_i < ordered_pids.size():
			var pid := ordered_pids[slot_i]
			var p_info: Dictionary = players_dict.get(pid, {})
			var p_name := str(p_info.get("name", "Player %d" % pid))
			var p_char := str(p_info.get("character", "random"))
			var p_role := str(p_info.get("role", "random"))
			var p_ready := bool(p_info.get("ready", pid == 1))
			var p_avatar: Dictionary = p_info.get("avatar", {}) if p_info.get("avatar") is Dictionary else {}

			var char_to_build := p_char
			if char_to_build == "random" or char_to_build.is_empty():
				char_to_build = "Custom" if not is_story else "Syazril"

			var held_mode := ""
			if not is_story:
				if raw_f_mode == "roles":
					held_mode = "" if (p_role == "random" or p_role.is_empty()) else p_role
				elif raw_f_mode in ["crank", "battery", "normal", "lantern", "uv"]:
					held_mode = raw_f_mode
			_slot_held_modes[slot_i] = held_mode

			var av_sig := JSON.stringify(p_avatar) if char_to_build == "Custom" else ""
			var sig := "%d|%s|%s" % [pid, char_to_build, av_sig]
			if _slot_sigs[slot_i] != sig or _slot_skels[slot_i] == null or not is_instance_valid(_slot_skels[slot_i]):
				_slot_sigs[slot_i] = sig
				if _slot_skels[slot_i] and is_instance_valid(_slot_skels[slot_i]):
					_slot_skels[slot_i].queue_free()
				var skel: Node3D = RETRO_SKELETON_SCRIPT.create_character(char_to_build, p_avatar)
				skel.name = "LobbyPlayerModel_%d" % slot_i
				_slot_roots[slot_i].add_child(skel)
				_slot_skels[slot_i] = skel

			if _slot_labels[slot_i] == null or not is_instance_valid(_slot_labels[slot_i]):
				var lbl := Label3D.new()
				lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				lbl.no_depth_test = true
				lbl.render_priority = 20
				lbl.outline_render_priority = 19
				lbl.font_size = 34
				lbl.outline_size = 8
				lbl.pixel_size = 0.0022
				lbl.position = Vector3(0.0, 1.96, 0.0)
				_slot_roots[slot_i].add_child(lbl)
				_slot_labels[slot_i] = lbl

			var tag_lbl := _slot_labels[slot_i]
			var you_s := " (You)" if pid == my_id else ""
			var state_s := "READY" if p_ready else "WAIT"
			tag_lbl.text = "%s%s\n[%s]" % [p_name, you_s, state_s]
			tag_lbl.modulate = Color(0.45, 0.95, 0.58) if p_ready else Color(0.95, 0.78, 0.42)
			tag_lbl.visible = true

			var pad_mat := _slot_pads[slot_i].material_override as StandardMaterial3D
			if pad_mat:
				pad_mat.albedo_color = Color(0.24, 0.48, 0.28) if p_ready else Color(0.42, 0.34, 0.18)
		else:
			_slot_sigs[slot_i] = ""
			_slot_held_modes[slot_i] = ""
			if _slot_skels[slot_i] and is_instance_valid(_slot_skels[slot_i]):
				_slot_skels[slot_i].queue_free()
			_slot_skels[slot_i] = null
			if _slot_labels[slot_i] and is_instance_valid(_slot_labels[slot_i]):
				_slot_labels[slot_i].visible = false
			var pad_mat := _slot_pads[slot_i].material_override as StandardMaterial3D
			if pad_mat:
				pad_mat.albedo_color = Color(0.16, 0.17, 0.20)


func _process(delta: float) -> void:
	_time += delta
	if _porch_light:
		_porch_light.light_energy = 2.55 + sin(_time * 7.5) * 0.08 + sin(_time * 19.0) * 0.04
	for i in range(4):
		var skel := _slot_skels[i]
		if skel and is_instance_valid(skel) and skel.has_method("update_pose"):
			skel.update_pose(0.0, false, false, delta, false, _slot_held_modes[i], false, 0.0, true, 0.0, 2, 1.0)


func _add_box(pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)
	return mi


func _make_mat(col: Color, rough: float = 0.85, metal: float = 0.0, em: Color = Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if em != Color.BLACK:
		m.emission_enabled = true
		m.emission = em
		m.emission_energy_multiplier = 1.6
	return m
