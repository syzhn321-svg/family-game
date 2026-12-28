class_name PsxFpArms
extends Node3D

## First-person PSX arms rig wrapper built on res://assets/characters/psx/models/psx_fp_arms.glb.
## - Dynamically tints skin, paints cloth long sleeves & cuffs (lace / reflective),
##   and switches between bare and fingerless-glove textures per character profile.
## - Captures independent L/R bone pose snapshots from embedded animations at startup
##   so the right hand (holding items / lantern) and left hand (pull-cord dynamo /
##   door reach / lockpick) never fight each other.
## - Renders the Pull-Cord Chest Dynamo braided ripcord + T-handle stretched live
##   between the left chest anchor and the gripping left hand.

const ARMS_GLB_PATH := "res://assets/characters/psx/models/psx_fp_arms.glb"
const TEX_BARE_PATH := "res://assets/characters/psx/textures/fp_arms_bare.png"
const TEX_GLOVES_PATH := "res://assets/characters/psx/textures/fp_arms_gloves.png"
const SHADER_PATH := "res://shaders/psx_fp_arms.gdshader"

const CORD_CHEST_ANCHOR := Vector3(-0.22, 0.08, -0.22)

static var _cached_scene: PackedScene = null
static var _cached_shader: Shader = null
static var _cached_tex_bare: Texture2D = null
static var _cached_tex_gloves: Texture2D = null

var _arms_root: Node3D = null
var _skel: Skeleton3D = null
var _anim_player: AnimationPlayer = null
var _mat: ShaderMaterial = null
var _cam_bone_y: float = 1.743
var _arm_slim: float = 1.0

var _idx_sh_r: int = -1
var _idx_ua_r: int = -1
var _idx_fa_r: int = -1
var _idx_h_r: int = -1
var _idx_sh_l: int = -1
var _idx_ua_l: int = -1
var _idx_fa_l: int = -1
var _idx_h_l: int = -1

var _bones_r: Array[int] = []
var _bones_l: Array[int] = []

# Per-side pose snapshots: Dictionary[int, Dictionary{"pos": Vector3, "rot": Quaternion}]
var _pose_r_grip: Dictionary = {}
var _pose_r_open: Dictionary = {}
var _pose_l_grab: Dictionary = {}
var _pose_l_push: Dictionary = {}
var _pose_l_relax: Dictionary = {}

var _hand_attach_r: BoneAttachment3D = null
var _hand_attach_l: BoneAttachment3D = null
var _forearm_attach_r: BoneAttachment3D = null
var _wrist_cosmetic: Node3D = null

var _pull_cord_string: MeshInstance3D = null
var _pull_cord_handle: Node3D = null
var _lockpick_tool_r: Node3D = null
var _lockpick_tool_l: Node3D = null

var _current_profile: Dictionary = {}
var _initialized: bool = false


func _ready() -> void:
	_ensure_built()


func _ensure_built() -> void:
	if _initialized:
		return
	_initialized = true

	if _cached_scene == null:
		_cached_scene = ResourceLoader.load(ARMS_GLB_PATH) as PackedScene
	if _cached_shader == null:
		_cached_shader = ResourceLoader.load(SHADER_PATH) as Shader
	if _cached_tex_bare == null:
		_cached_tex_bare = ResourceLoader.load(TEX_BARE_PATH) as Texture2D
	if _cached_tex_gloves == null:
		_cached_tex_gloves = ResourceLoader.load(TEX_GLOVES_PATH) as Texture2D

	if _cached_scene == null:
		push_error("PsxFpArms: failed to load %s" % ARMS_GLB_PATH)
		return

	_arms_root = _cached_scene.instantiate() as Node3D
	_arms_root.name = "ArmsModel"
	# GLB faces +Z while Godot Camera3D looks down -Z
	_arms_root.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(_arms_root)

	_skel = _find_skeleton(_arms_root)
	_anim_player = _find_anim_player(_arms_root)

	_mat = ShaderMaterial.new()
	if _cached_shader:
		_mat.shader = _cached_shader
	if _cached_tex_bare:
		_mat.set_shader_parameter("albedo_tex", _cached_tex_bare)
	_apply_material_recursive(_arms_root, _mat)

	if _skel == null:
		return

	_idx_sh_r = _skel.find_bone("shoulder.R")
	_idx_ua_r = _skel.find_bone("upper_arm.R")
	_idx_fa_r = _skel.find_bone("forearm.R")
	_idx_h_r = _skel.find_bone("hand.R")
	_idx_sh_l = _skel.find_bone("shoulder.L")
	_idx_ua_l = _skel.find_bone("upper_arm.L")
	_idx_fa_l = _skel.find_bone("forearm.L")
	_idx_h_l = _skel.find_bone("hand.L")

	var idx_cam: int = _skel.find_bone("camera")
	if idx_cam >= 0:
		_cam_bone_y = _skel.get_bone_global_rest(idx_cam).origin.y

	_bones_r.clear()
	_bones_l.clear()
	for i in range(_skel.get_bone_count()):
		var bn: String = _skel.get_bone_name(i)
		if bn.ends_with(".R") and not bn.begins_with("handIK") and not bn.begins_with("elbowIK"):
			_bones_r.append(i)
		elif bn.ends_with(".L") and not bn.begins_with("handIK") and not bn.begins_with("elbowIK"):
			_bones_l.append(i)

	# Capture independent pose snapshots for L and R arms
	if _anim_player:
		_pose_r_grip = _sample_anim_pose("knife_idle", 0.20, _bones_r)
		_pose_r_open = _sample_anim_pose("relax", 0.20, _bones_r)
		_pose_l_grab = _sample_anim_pose("grab_L", 0.35, _bones_l)
		_pose_l_push = _sample_anim_pose("push_L", 0.26, _bones_l)
		_pose_l_relax = _sample_anim_pose("relax", 0.20, _bones_l)
		_anim_player.stop()

	_arms_root.position = Vector3(0.0, -_cam_bone_y + 0.03, 0.02)

	# Bone attachments for cosmetics, lockpick tools & pull-cord tracking
	_hand_attach_r = BoneAttachment3D.new()
	_hand_attach_r.name = "HandAttachR"
	_hand_attach_r.bone_name = "hand.R"
	_skel.add_child(_hand_attach_r)

	_hand_attach_l = BoneAttachment3D.new()
	_hand_attach_l.name = "HandAttachL"
	_hand_attach_l.bone_name = "hand.L"
	_skel.add_child(_hand_attach_l)

	_forearm_attach_r = BoneAttachment3D.new()
	_forearm_attach_r.name = "ForearmAttachR"
	_forearm_attach_r.bone_name = "forearm.R"
	_skel.add_child(_forearm_attach_r)

	_build_pull_cord_fx()

	# Default both arms hidden until update_arms() enables them
	_set_arm_visible(true, false)
	_set_arm_visible(false, false)

	if not _current_profile.is_empty():
		apply_profile(_current_profile)


func _sample_anim_pose(anim_name: String, seek_t: float, bone_indices: Array[int]) -> Dictionary:
	var snap: Dictionary = {}
	if _anim_player == null or _skel == null:
		return snap
	if not _anim_player.has_animation(anim_name):
		return snap
	_anim_player.play(anim_name)
	_anim_player.seek(seek_t, true)
	for bi in bone_indices:
		snap[bi] = {
			"pos": _skel.get_bone_pose_position(bi),
			"rot": _skel.get_bone_pose_rotation(bi),
		}
	return snap


func _apply_pose_snap(snap: Dictionary, blend: float = 1.0, snap_b: Dictionary = {}) -> void:
	if _skel == null:
		return
	for bi_var in snap.keys():
		var bi: int = int(bi_var)
		var a: Dictionary = snap[bi_var]
		var pos: Vector3 = a["pos"]
		var rot: Quaternion = a["rot"]
		if blend < 0.999 and snap_b.has(bi_var):
			var b: Dictionary = snap_b[bi_var]
			pos = pos.lerp(b["pos"], 1.0 - blend)
			rot = rot.slerp(b["rot"], 1.0 - blend)
		_skel.set_bone_pose_position(bi, pos)
		_skel.set_bone_pose_rotation(bi, rot)


func _set_arm_visible(is_left: bool, vis: bool) -> void:
	if _skel == null:
		return
	var idx: int = _idx_sh_l if is_left else _idx_sh_r
	if idx >= 0:
		var sc: Vector3 = Vector3.ONE if vis else Vector3(0.0001, 0.0001, 0.0001)
		_skel.set_bone_pose_scale(idx, sc)


func apply_profile(profile: Dictionary) -> void:
	_current_profile = profile.duplicate()
	_ensure_built()
	if _mat == null:
		return

	var skin_col: Color = profile.get("skin", Color(0.80, 0.62, 0.48))
	var sleeve_col: Color = profile.get("sleeve", Color(0.25, 0.25, 0.30))
	var long_sleeve: bool = bool(profile.get("long_sleeve", false))
	var use_gloves: bool = bool(profile.get("gloves", false))
	var has_lace_cuff: bool = bool(profile.get("lace_cuff", false))
	var cuff_band_col: Color = profile.get("cuff_band_col", Color(0.0, 0.0, 0.0, 0.0)) as Color
	var has_cuff: bool = has_lace_cuff or (cuff_band_col.a > 0.1)
	var cuff_col: Color = Color(0.92, 0.90, 0.88) if has_lace_cuff else cuff_band_col

	var chosen_tex: Texture2D = _cached_tex_gloves if (use_gloves and _cached_tex_gloves != null) else _cached_tex_bare
	if chosen_tex:
		_mat.set_shader_parameter("albedo_tex", chosen_tex)
	_mat.set_shader_parameter("skin_tint", skin_col)
	_mat.set_shader_parameter("has_sleeve", long_sleeve)
	_mat.set_shader_parameter("sleeve_col", sleeve_col)
	_mat.set_shader_parameter("has_cuff", has_cuff)
	_mat.set_shader_parameter("cuff_col", cuff_col)
	_mat.set_shader_parameter("is_glove", use_gloves)

	_arm_slim = clampf(float(profile.get("arm_slim", 1.0)), 0.85, 1.05)
	if _arms_root:
		_arms_root.scale = Vector3(_arm_slim, _arm_slim, 1.0)
		_arms_root.position = Vector3(0.0, -_cam_bone_y * _arm_slim + 0.03, 0.02)

	_rebuild_wrist_cosmetic(str(profile.get("watch_style", "")), bool(profile.get("bracelet", false)))


func _rebuild_wrist_cosmetic(watch_style: String, has_bracelet: bool) -> void:
	if _wrist_cosmetic and is_instance_valid(_wrist_cosmetic):
		_wrist_cosmetic.queue_free()
		_wrist_cosmetic = null
	if _forearm_attach_r == null or (watch_style.is_empty() and not has_bracelet):
		return

	_wrist_cosmetic = Node3D.new()
	_wrist_cosmetic.name = "WristCosmetic"
	_forearm_attach_r.add_child(_wrist_cosmetic)
	# Distal end of forearm.R (length ~0.322m along +Y toward hand.R)
	_wrist_cosmetic.position = Vector3(0.0, 0.285, 0.0)

	if watch_style == "gshock":
		var strap_mat := _make_solid_mat(Color(0.08, 0.08, 0.09), 0.72, 0.08)
		var bezel_mat := _make_solid_mat(Color(0.12, 0.125, 0.14), 0.50, 0.18)
		var dial_mat := _make_solid_mat(Color(0.46, 0.52, 0.48), 0.28, 0.22)
		var band := _make_cyl(0.044, 0.044, 0.022, strap_mat)
		_wrist_cosmetic.add_child(band)
		var bezel := _make_box(Vector3(0.034, 0.030, 0.015), bezel_mat)
		bezel.position = Vector3(0.0, 0.0, -0.042)
		_wrist_cosmetic.add_child(bezel)
		var dial := _make_box(Vector3(0.024, 0.020, 0.004), dial_mat)
		dial.position = Vector3(0.0, 0.0, -0.049)
		_wrist_cosmetic.add_child(dial)
	elif has_bracelet:
		var gold_mat := _make_solid_mat(Color(0.86, 0.70, 0.28), 0.28, 0.85)
		var torus_mi := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.036
		tm.outer_radius = 0.044
		tm.rings = 16
		tm.ring_segments = 8
		torus_mi.mesh = tm
		torus_mi.material_override = gold_mat
		torus_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_wrist_cosmetic.add_child(torus_mi)


func _build_pull_cord_fx() -> void:
	# Braided pull-cord cylinder stretched between chest anchor and hand.L
	_pull_cord_string = MeshInstance3D.new()
	_pull_cord_string.name = "PullCordString"
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0045
	cm.bottom_radius = 0.0045
	cm.height = 1.0
	cm.radial_segments = 6
	_pull_cord_string.mesh = cm
	_pull_cord_string.material_override = _make_solid_mat(Color(0.11, 0.11, 0.12), 0.90, 0.02)
	_pull_cord_string.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pull_cord_string.visible = false
	add_child(_pull_cord_string)

	# Ergonomic T-handle inside gripping left fist
	_pull_cord_handle = Node3D.new()
	_pull_cord_handle.name = "PullCordHandle"
	var bar := _make_cyl(0.011, 0.011, 0.068, _make_solid_mat(Color(0.76, 0.56, 0.16), 0.58, 0.12))
	bar.rotation_degrees.z = 90.0
	_pull_cord_handle.add_child(bar)
	for sx in [-1.0, 1.0]:
		var cap := _make_cyl(0.0125, 0.0125, 0.016, _make_solid_mat(Color(0.10, 0.105, 0.115), 0.85, 0.05))
		cap.rotation_degrees.z = 90.0
		cap.position = Vector3(sx * 0.028, 0.0, 0.0)
		_pull_cord_handle.add_child(cap)
	_pull_cord_handle.visible = false
	_hand_attach_l.add_child(_pull_cord_handle)


func set_lockpick_tools(tool_r: Node3D, tool_l: Node3D) -> void:
	_ensure_built()
	_lockpick_tool_r = tool_r
	_lockpick_tool_l = tool_l
	if _lockpick_tool_r and _hand_attach_r and _lockpick_tool_r.get_parent() != _hand_attach_r:
		if _lockpick_tool_r.get_parent():
			_lockpick_tool_r.get_parent().remove_child(_lockpick_tool_r)
		_hand_attach_r.add_child(_lockpick_tool_r)
		_lockpick_tool_r.position = Vector3(0.0, 0.065, -0.02)
		_lockpick_tool_r.rotation_degrees = Vector3(-80.0, 0.0, 0.0)
	if _lockpick_tool_l and _hand_attach_l and _lockpick_tool_l.get_parent() != _hand_attach_l:
		if _lockpick_tool_l.get_parent():
			_lockpick_tool_l.get_parent().remove_child(_lockpick_tool_l)
		_hand_attach_l.add_child(_lockpick_tool_l)
		_lockpick_tool_l.position = Vector3(0.0, 0.065, -0.02)
		_lockpick_tool_l.rotation_degrees = Vector3(-80.0, 0.0, 0.0)


func get_right_hand_item_pos() -> Vector3:
	if _hand_attach_r == null or not is_inside_tree():
		return Vector3(0.22, -0.20, -0.36)
	return to_local(_hand_attach_r.global_position)


func update_arms(params: Dictionary) -> void:
	_ensure_built()
	if _skel == null or _arms_root == null:
		return

	var right_vis: bool = bool(params.get("right_visible", false))
	var right_open: bool = bool(params.get("right_open", false))
	var right_pour_blend: float = float(params.get("pour_blend", 0.0))
	var right_pour_glug: float = float(params.get("pour_glug", 0.0))

	var pull_blend: float = clampf(float(params.get("pull_cord_blend", 0.0)), 0.0, 1.0)
	var pull_phase: float = float(params.get("pull_cord_phase", 0.0))

	var door_blend: float = clampf(float(params.get("door_reach_blend", 0.0)), 0.0, 1.0)
	var door_rattle: bool = bool(params.get("door_reach_rattle", false))
	var door_prog: float = float(params.get("door_reach_prog", 0.0))

	var is_lockpicking: bool = bool(params.get("is_lockpicking", false))
	var is_paranoid: bool = bool(params.get("is_paranoid", false))
	var wake_active: bool = bool(params.get("wake_active", false))
	var wake_prog: float = float(params.get("wake_progress", 1.0))

	var t: float = float(Time.get_ticks_msec()) * 0.001

	# Default root position
	var base_y: float = -_cam_bone_y * _arm_slim + 0.03
	_arms_root.position = Vector3(0.0, base_y, 0.02)
	_arms_root.rotation_degrees = Vector3(0.0, 180.0, 0.0)

	# --- Lockpick / Paranoid / Wake special full-body overrides ---
	if is_lockpicking:
		_set_arm_visible(false, true)
		_set_arm_visible(true, true)
		_apply_pose_snap(_pose_r_grip)
		_apply_pose_snap(_pose_l_grab)
		if _idx_ua_r >= 0:
			_skel.set_bone_pose_rotation(_idx_ua_r, _pose_r_grip[_idx_ua_r]["rot"] * Quaternion(Vector3.RIGHT, deg_to_rad(sin(t * 9.5) * 4.0)))
		if _idx_ua_l >= 0:
			_skel.set_bone_pose_rotation(_idx_ua_l, _pose_l_grab[_idx_ua_l]["rot"] * Quaternion(Vector3.RIGHT, deg_to_rad(sin(t * 3.1) * 1.8)))
		_arms_root.position = Vector3(0.0, base_y + 0.04, -0.04)
		_hide_pull_cord()
		return

	if is_paranoid:
		_set_arm_visible(false, true)
		_set_arm_visible(true, true)
		_apply_pose_snap(_pose_r_open)
		_apply_pose_snap(_pose_l_push)
		var jx := sin(t * 38.0) * 0.010
		var jy := cos(t * 31.0) * 0.010
		_arms_root.position = Vector3(jx, base_y + 0.14 + jy, 0.08)
		_hide_pull_cord()
		return

	if wake_active:
		var vis := (wake_prog >= 0.14 and wake_prog < 0.94)
		_set_arm_visible(false, vis)
		_set_arm_visible(true, vis)
		if vis:
			_apply_pose_snap(_pose_r_open)
			_apply_pose_snap(_pose_l_relax)
			var wy := -0.22 * (1.0 - sin(clampf((wake_prog - 0.14) / 0.80, 0.0, 1.0) * PI))
			_arms_root.position = Vector3(0.0, base_y + wy, 0.04)
		_hide_pull_cord()
		return

	# --- RIGHT ARM (carried item or Option C Lantern) ---
	_set_arm_visible(false, right_vis)
	if right_vis:
		_apply_pose_snap(_pose_r_open if right_open else _pose_r_grip)
		if right_pour_blend > 0.01 and _idx_ua_r >= 0:
			var r_base: Quaternion = (_pose_r_open if right_open else _pose_r_grip)[_idx_ua_r]["rot"]
			var tilt := Quaternion(Vector3.FORWARD, deg_to_rad(-28.0 * right_pour_blend + right_pour_glug * 0.5))
			_skel.set_bone_pose_rotation(_idx_ua_r, r_base * tilt)

	# --- LEFT ARM (Pull-Cord Dynamo ripcord OR Door Reach/Rattle) ---
	if pull_blend > 0.01:
		_set_arm_visible(true, true)
		_apply_pose_snap(_pose_l_grab)
		# Sawtooth yank cycle: 0..0.42 brisk yank down-and-out, 0.42..1.0 elastic snap back
		var cyc := fmod(pull_phase, 1.0)
		var yank: float
		if cyc < 0.42:
			yank = smoothstep(0.0, 0.42, cyc)
		else:
			yank = 1.0 - smoothstep(0.42, 1.0, cyc)
		yank *= pull_blend
		if _idx_ua_l >= 0:
			var base_rot: Quaternion = _pose_l_grab[_idx_ua_l]["rot"]
			# Reach up-left to shoulder strap, then yank diagonally down toward center-left
			var reach_rot := Quaternion(Vector3.RIGHT, deg_to_rad(lerpf(22.0, -18.0, yank)))
			var yaw_rot := Quaternion(Vector3.UP, deg_to_rad(lerpf(-14.0, -32.0, yank)))
			_skel.set_bone_pose_rotation(_idx_ua_l, base_rot * reach_rot * yaw_rot)
		if _idx_fa_l >= 0:
			var f_base: Quaternion = _pose_l_grab[_idx_fa_l]["rot"]
			_skel.set_bone_pose_rotation(_idx_fa_l, f_base * Quaternion(Vector3.RIGHT, deg_to_rad(lerpf(18.0, -18.0, yank))))
		if _idx_sh_l >= 0:
			var s_base: Vector3 = _pose_l_grab[_idx_sh_l]["pos"]
			# Note: _arms_root is rotated 180 deg Y, so -X shifts inward toward screen center-left
			_skel.set_bone_pose_position(_idx_sh_l, s_base + Vector3(-0.07 * pull_blend + 0.03 * yank, 0.05 + 0.05 * (1.0 - yank) - 0.11 * yank, -0.05 * yank))
		_update_pull_cord_mesh()
	elif door_blend > 0.01:
		_set_arm_visible(true, true)
		_apply_pose_snap(_pose_l_push, door_blend, _pose_l_relax)
		if _idx_sh_l >= 0:
			var s_base: Vector3 = _pose_l_push[_idx_sh_l]["pos"]
			var off := Vector3(0.0, 0.0, 0.0)
			if door_rattle:
				var rt := clampf((door_prog - 0.22) / 0.44, 0.0, 1.0)
				var jiggle := sin(rt * TAU * 2.5) * sin(rt * PI)
				off = Vector3(0.012 * jiggle, 0.008 * jiggle, -0.012 * absf(jiggle))
			_skel.set_bone_pose_position(_idx_sh_l, s_base + off * door_blend)
		_hide_pull_cord()
	else:
		_set_arm_visible(true, false)
		_hide_pull_cord()


func _hide_pull_cord() -> void:
	if _pull_cord_string and _pull_cord_string.visible:
		_pull_cord_string.visible = false
	if _pull_cord_handle and _pull_cord_handle.visible:
		_pull_cord_handle.visible = false


func _update_pull_cord_mesh() -> void:
	if _pull_cord_string == null or _pull_cord_handle == null or _skel == null or _idx_h_l < 0:
		return
	if not is_inside_tree():
		return
	_pull_cord_handle.visible = true
	_pull_cord_handle.position = Vector3(0.0, 0.068, 0.015)
	_pull_cord_handle.rotation_degrees = Vector3(0.0, 0.0, 0.0)

	# Use fresh bone global pose directly so the cord never lags 1 frame behind the fist
	var hand_pose: Transform3D = _skel.get_bone_global_pose(_idx_h_l)
	var handle_global: Vector3 = _skel.to_global(hand_pose * _pull_cord_handle.position)

	var start_l: Vector3 = CORD_CHEST_ANCHOR
	var end_l: Vector3 = to_local(handle_global)
	var delta_v := end_l - start_l
	var length := delta_v.length()
	if length < 0.02:
		_pull_cord_string.visible = false
		return

	_pull_cord_string.visible = true
	var mid := (start_l + end_l) * 0.5
	var up_dir := delta_v / length
	var ref := Vector3.FORWARD if absf(up_dir.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis := up_dir.cross(ref).normalized()
	var z_axis := x_axis.cross(up_dir).normalized()
	_pull_cord_string.transform = Transform3D(
		Basis(x_axis, up_dir * length, z_axis),
		mid
	)


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var s := _find_skeleton(c)
		if s != null:
			return s
	return null


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for c in node.get_children():
		var a := _find_anim_player(c)
		if a != null:
			return a
	return null


func _apply_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in node.get_children():
		_apply_material_recursive(c, mat)


func _make_solid_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_cyl(rt: float, rb: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = 10
	mi.mesh = cm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_box(sz: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
