class_name PsxCharacterRig
extends Node3D

## Shared Mixamo PSX Character Rig wrapper used by RetroSkeleton.
## Supports:
## - 4 Story Mode characters (Syazril, Syahirul, Aleysa, Amelya) using 3 shared FBX meshes
##   and 256x256 Nearest-filtered textures.
## - Custom Survivors (Male/Female neutral luma+mask shader + 11 baked expression overlays)
##   preserving all RGB sliders and mounting all 25+ reactive cosmetics on Mixamo BoneAttachment3Ds.
## - Exact top-down global-basis procedural pose mapping from RetroSkeleton joints so
##   every existing pose (walk, crouch, flashlight, lantern, crank, lockpick, hide, seated,
##   waking, paranoid, dead) works immediately out of the box.
## - Automatic Mixamo .res AnimationPlayer hook: drop idle.res / walk.res / crouch_idle.res /
##   crouch_walk.res / run.res into res://assets/animations/ later to blend real animations.

const MODEL_SPECS := {
	"male_slim": {
		"fbx": "res://assets/characters/psx/models/psx_male_slim.fbx",
		"cx": -0.0404,
		"scale": 1.085,
		"hips_y": 0.804,
		"apose_arm_deg": 34.0,
		"head_y_offset": -0.032,
		"head_z_offset": 0.024,
		"head_scale_mult": 1.12,
		"chest_y_offset": -0.095,
		"chest_z_offset": 0.028,
		"chest_width": 0.390,
		"chest_height": 0.395,
		"chest_depth": 0.295,
	},
	"male_broad": {
		"fbx": "res://assets/characters/psx/models/psx_male_broad.fbx",
		"cx": -0.0431,
		"scale": 1.005,
		"hips_y": 0.940,
		"apose_arm_deg": 32.0,
		"head_y_offset": -0.028,
		"head_z_offset": 0.020,
		"head_scale_mult": 1.16,
		"chest_y_offset": -0.105,
		"chest_z_offset": 0.026,
		"chest_width": 0.420,
		"chest_height": 0.415,
		"chest_depth": 0.310,
	},
	"female": {
		"fbx": "res://assets/characters/psx/models/psx_female.fbx",
		"cx": -0.0507,
		"scale": 0.985,
		"hips_y": 0.913,
		"apose_arm_deg": 40.0,
		"head_y_offset": -0.068,
		"head_z_offset": 0.016,
		"head_scale_mult": 1.02,
		"chest_y_offset": -0.085,
		"chest_z_offset": 0.030,
		"chest_width": 0.280,
		"chest_height": 0.340,
		"chest_depth": 0.240,
	},
}

const STORY_CONFIG := {
	"syazril": {
		"model": "male_slim",
		"tex": "res://assets/characters/psx/textures/syazril.png",
		"tudung": null,
		"crown_extra": 0.0,
	},
	"syahirul": {
		"model": "male_broad",
		"tex": "res://assets/characters/psx/textures/syahirul.png",
		"tudung": null,
		"crown_extra": 0.0,
	},
	"aleysa": {
		"model": "female",
		"tex": "res://assets/characters/psx/textures/aleysa.png",
		"tudung": Color(0.75, 0.49, 0.58),
		"crown_extra": 0.0,
	},
	"amelya": {
		"model": "female",
		"tex": "res://assets/characters/psx/textures/amelya.png",
		"tudung": Color(0.44, 0.62, 0.52),
		"crown_extra": 0.003,
	},
}

const CUSTOM_SHADER_PATH := "res://shaders/psx_custom_survivor.gdshader"
const FEMALE_ENV_PATH := "res://assets/characters/psx/female_head_envelope.json"
const ANIM_DIR := "res://assets/animations/"

const MIXAMO_BONES: Array[String] = [
	"mixamorig_Hips",
	"mixamorig_Spine",
	"mixamorig_Spine1",
	"mixamorig_Spine2",
	"mixamorig_Neck",
	"mixamorig_Head",
	"mixamorig_LeftShoulder",
	"mixamorig_LeftArm",
	"mixamorig_LeftForeArm",
	"mixamorig_LeftHand",
	"mixamorig_RightShoulder",
	"mixamorig_RightArm",
	"mixamorig_RightForeArm",
	"mixamorig_RightHand",
	"mixamorig_LeftUpLeg",
	"mixamorig_LeftLeg",
	"mixamorig_LeftFoot",
	"mixamorig_RightUpLeg",
	"mixamorig_RightLeg",
	"mixamorig_RightFoot",
]

static var _scene_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _env_pts_loaded: bool = false
static var _female_env_pts: Array[Vector3] = []
static var _custom_shader: Shader = null

var _model_key: String = "male_slim"
var _model_scale: float = 1.0
var _apose_arm_deg: float = 30.0
var _model_root: Node3D = null
var _skel: Skeleton3D = null
var _body_meshes: Array[MeshInstance3D] = []
var _tudung_mesh: MeshInstance3D = null
var _custom_mat: ShaderMaterial = null
var _anim_player: AnimationPlayer = null
var _has_mixamo_anims: bool = false

# Bone lookup & cached global rest bases
var _bone_idx: Dictionary = {}
var _rest_g: Dictionary = {}
var _rest_hips_pos: Vector3 = Vector3.ZERO
var _head_hidden: bool = false

# -Z-forward anchor Node3Ds mounted via BoneAttachment3D (matching RetroSkeleton conventions)
var head_anchor: Node3D = null
var chest_anchor: Node3D = null
var left_upper_arm_anchor: Node3D = null
var right_upper_arm_anchor: Node3D = null
var left_forearm_anchor: Node3D = null
var right_forearm_anchor: Node3D = null
var left_hand_anchor: Node3D = null
var right_hand_anchor: Node3D = null
var left_wrist_anchor: Node3D = null
var right_wrist_anchor: Node3D = null
var left_thigh_anchor: Node3D = null
var right_thigh_anchor: Node3D = null
var left_shin_anchor: Node3D = null
var right_shin_anchor: Node3D = null
var left_foot_anchor: Node3D = null
var right_foot_anchor: Node3D = null
var head_scale_mult: float = 1.0
var chest_width: float = 0.38
var chest_height: float = 0.40
var chest_depth: float = 0.28


static func _get_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	var ps := ResourceLoader.load(path) as PackedScene
	_scene_cache[path] = ps
	return ps


static func _get_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	var tex: Texture2D = null
	var gp := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(gp):
		var img := Image.load_from_file(gp)
		if img:
			tex = ImageTexture.create_from_image(img)
	if not tex and ResourceLoader.exists(path):
		var r = ResourceLoader.load(path)
		if r is Texture2D:
			tex = r as Texture2D
	_tex_cache[path] = tex
	return tex


static func _get_custom_shader() -> Shader:
	if _custom_shader == null:
		_custom_shader = ResourceLoader.load(CUSTOM_SHADER_PATH) as Shader
	return _custom_shader


static func _ensure_female_env_pts() -> void:
	if _env_pts_loaded:
		return
	_env_pts_loaded = true
	if not FileAccess.file_exists(FEMALE_ENV_PATH):
		return
	var f := FileAccess.open(FEMALE_ENV_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Array:
		for item in parsed:
			if item is Array and item.size() >= 3:
				_female_env_pts.append(Vector3(float(item[0]), float(item[1]), float(item[2])))


func setup_story(char_key: String) -> void:
	var cfg: Dictionary = STORY_CONFIG.get(char_key, STORY_CONFIG["syazril"])
	var model_key: String = str(cfg["model"])
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_tex(str(cfg["tex"]))
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.90
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	_setup_common(model_key, mat, cfg["tudung"], float(cfg["crown_extra"]))


func setup_custom(is_male: bool, palette: Dictionary, custom_avatar: Dictionary) -> void:
	var model_key := "male_slim" if is_male else "female"
	var prefix := "male" if is_male else "female"
	var face_style: int = clampi(int(custom_avatar.get("face_style", 0)), 0, 10)
	var acc: int = int(custom_avatar.get("accessory", 0))
	var hair_style: int = int(custom_avatar.get("hair_style", 0))
	var top_style: int = int(custom_avatar.get("top_style", 0))
	var shoes_style: int = clampi(int(custom_avatar.get("shoes_style", 0)), 0, 2)
	var has_tudung: bool = (acc == 1)
	var has_overlay: bool = top_style in [2, 3, 4, 5, 7, 8, 9, 10, 11, 12, 13, 14]
	var empty_tex := _get_tex("res://assets/characters/psx/textures/custom_tops/empty.png")

	var smat := ShaderMaterial.new()
	smat.shader = _get_custom_shader()
	smat.set_shader_parameter("luma_tex", _get_tex("res://assets/characters/psx/textures/custom_%s_luma.png" % prefix))
	smat.set_shader_parameter("mask_tex", _get_tex("res://assets/characters/psx/textures/custom_%s_mask.png" % prefix))
	smat.set_shader_parameter("face_tex", _get_tex("res://assets/characters/psx/textures/custom_faces/%s_%d.png" % [prefix, face_style]))
	smat.set_shader_parameter("top_col_tex", _get_tex("res://assets/characters/psx/textures/custom_tops/%s_top_%d_col.png" % [prefix, top_style]) if has_overlay else empty_tex)
	smat.set_shader_parameter("top_fx_tex", _get_tex("res://assets/characters/psx/textures/custom_tops/%s_top_%d_fx.png" % [prefix, top_style]) if has_overlay else empty_tex)
	smat.set_shader_parameter("has_top_overlay", has_overlay)
	smat.set_shader_parameter("shoes_style", shoes_style)
	smat.set_shader_parameter("skin_color", palette.get("skin", Color(0.84, 0.65, 0.51)))
	smat.set_shader_parameter("hair_color", palette.get("hair", Color(0.11, 0.11, 0.13)))
	smat.set_shader_parameter("top_color", palette.get("shirt", Color(0.14, 0.20, 0.30)))
	smat.set_shader_parameter("pants_color", palette.get("pants", Color(0.11, 0.14, 0.22)))
	smat.set_shader_parameter("shoes_color", palette.get("shoes", Color(0.86, 0.86, 0.84)))
	smat.set_shader_parameter("tudung_cover", has_tudung)
	smat.set_shader_parameter("gremlin_glow", face_style == 8)
	smat.set_shader_parameter("hide_hair_paint", hair_style == 3)
	_custom_mat = smat

	var tud_col = palette.get("hair", Color(0.14, 0.14, 0.16)) if (has_tudung and not is_male) else null
	_setup_common(model_key, smat, tud_col, 0.002)
	# Male headscarf fallback wraps softly if a Custom Male equips accessory==1
	if has_tudung and is_male and head_anchor:
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = palette.get("hair", Color(0.14, 0.14, 0.16))
		hmat.roughness = 0.90
		var sm := SphereMesh.new()
		sm.radius = 0.118
		sm.height = 0.236
		sm.material = hmat
		var wrap := MeshInstance3D.new()
		wrap.mesh = sm
		wrap.position = Vector3(0.0, 0.125, 0.015)
		wrap.scale = Vector3(1.0, 1.06, 1.04)
		head_anchor.add_child(wrap)


func _setup_common(model_key: String, mat: Material, tudung_col, crown_extra: float) -> void:
	_model_key = model_key
	var spec: Dictionary = MODEL_SPECS.get(model_key, MODEL_SPECS["male_slim"])
	_model_scale = float(spec["scale"])
	_apose_arm_deg = float(spec["apose_arm_deg"])
	head_scale_mult = float(spec["head_scale_mult"])
	chest_width = float(spec["chest_width"])
	chest_height = float(spec["chest_height"])
	chest_depth = float(spec["chest_depth"])

	var ps := _get_scene(str(spec["fbx"]))
	if ps == null:
		push_warning("PsxCharacterRig: Missing FBX " + str(spec["fbx"]))
		return

	_model_root = Node3D.new()
	_model_root.name = "PsxModelRoot"
	_model_root.rotation_degrees.y = 180.0
	_model_root.scale = Vector3.ONE * _model_scale
	# Mixamo FBX faces +Z and is slightly offset in X; rotate 180° Y -> faces -Z and center X!
	_model_root.position = Vector3(float(spec["cx"]) * _model_scale, 0.0, 0.0)
	add_child(_model_root)

	var inst := ps.instantiate() as Node3D
	_model_root.add_child(inst)

	_body_meshes.clear()
	_skel = null
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Skeleton3D:
			_skel = cur as Skeleton3D
		elif cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_body_meshes.append(mi)
		for ch in cur.get_children():
			stack.append(ch)

	if _skel == null:
		return

	_cache_bones()
	if tudung_col is Color and model_key == "female":
		_tudung_mesh = _build_skinned_tudung(_skel, tudung_col as Color, crown_extra)
	_build_bone_anchors(spec)
	_try_setup_mixamo_animations()


func _cache_bones() -> void:
	_bone_idx.clear()
	_rest_g.clear()
	for bn in MIXAMO_BONES:
		var bi := _skel.find_bone(bn)
		if bi >= 0:
			_bone_idx[bn] = bi
			_rest_g[bn] = _skel.get_bone_global_rest(bi).basis.orthonormalized()
	var hi: int = int(_bone_idx.get("mixamorig_Hips", -1))
	if hi >= 0:
		_rest_hips_pos = _skel.get_bone_rest(hi).origin


func _make_bone_anchor(bone_name: String, local_offset: Vector3, local_rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var bi: int = int(_bone_idx.get(bone_name, -1))
	if bi < 0:
		var fallback := Node3D.new()
		add_child(fallback)
		return fallback
	var ba := BoneAttachment3D.new()
	ba.name = "Attach_" + bone_name
	ba.bone_name = bone_name
	_skel.add_child(ba)

	# Compensate bone's rest orientation so the child anchor sits upright with -Z forward
	# (identical to RetroSkeleton's coordinate convention in character space!).
	var r_g: Basis = _rest_g[bone_name]
	var anchor := Node3D.new()
	anchor.name = "Anchor_" + bone_name
	# Cancel bone rest basis so anchor local axes align with skeleton axes, then flip 180° Y -> -Z forward!
	var align_basis := r_g.inverse() * Basis(Vector3.UP, PI)
	if local_rot_deg != Vector3.ZERO:
		align_basis = align_basis * Basis.from_euler(Vector3(deg_to_rad(local_rot_deg.x), deg_to_rad(local_rot_deg.y), deg_to_rad(local_rot_deg.z)))
	anchor.transform = Transform3D(align_basis, r_g.inverse() * local_offset)
	# Counter-scale so child cosmetics & flashlights are sized in real world meters
	anchor.scale = Vector3.ONE / _model_scale
	ba.add_child(anchor)
	return anchor


func _build_bone_anchors(spec: Dictionary) -> void:
	head_anchor = _make_bone_anchor("mixamorig_Head", Vector3(0.0, float(spec["head_y_offset"]), float(spec["head_z_offset"])))
	chest_anchor = _make_bone_anchor("mixamorig_Spine1", Vector3(0.0, float(spec["chest_y_offset"]), float(spec["chest_z_offset"])))
	left_upper_arm_anchor = _make_bone_anchor("mixamorig_LeftArm", Vector3.ZERO)
	right_upper_arm_anchor = _make_bone_anchor("mixamorig_RightArm", Vector3.ZERO)
	left_forearm_anchor = _make_bone_anchor("mixamorig_LeftForeArm", Vector3.ZERO)
	right_forearm_anchor = _make_bone_anchor("mixamorig_RightForeArm", Vector3.ZERO)
	left_hand_anchor = _make_bone_anchor("mixamorig_LeftHand", Vector3(0.0, -0.02, 0.0))
	right_hand_anchor = _make_bone_anchor("mixamorig_RightHand", Vector3(0.0, -0.02, 0.0))
	left_wrist_anchor = _make_bone_anchor("mixamorig_LeftHand", Vector3(0.0, 0.015, 0.0))
	right_wrist_anchor = _make_bone_anchor("mixamorig_RightHand", Vector3(0.0, 0.015, 0.0))
	left_thigh_anchor = _make_bone_anchor("mixamorig_LeftUpLeg", Vector3.ZERO)
	right_thigh_anchor = _make_bone_anchor("mixamorig_RightUpLeg", Vector3.ZERO)
	left_shin_anchor = _make_bone_anchor("mixamorig_LeftLeg", Vector3.ZERO)
	right_shin_anchor = _make_bone_anchor("mixamorig_RightLeg", Vector3.ZERO)
	left_foot_anchor = _make_bone_anchor("mixamorig_LeftFoot", Vector3(0.0, 0.018, 0.0))
	right_foot_anchor = _make_bone_anchor("mixamorig_RightFoot", Vector3(0.0, 0.018, 0.0))


func _try_setup_mixamo_animations() -> void:
	# Future drop-in hook: place exported Godot .res clips in res://assets/animations/
	var clip_names := ["idle", "walk", "run", "crouch_idle", "crouch_walk"]
	var found := false
	var lib := AnimationLibrary.new()
	for cname: String in clip_names:
		var path: String = ANIM_DIR + cname + ".res"
		if ResourceLoader.exists(path):
			var anim = ResourceLoader.load(path)
			if anim is Animation:
				lib.add_animation(cname, anim as Animation)
				found = true
	if found:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "MixamoAnimPlayer"
		_model_root.add_child(_anim_player)
		_anim_player.add_animation_library("", lib)
		_has_mixamo_anims = true


func sync_from_retro_joints(retro: Node) -> void:
	if _skel == null:
		return
	var r_flip := Basis(Vector3.UP, PI)
	var posed_g: Dictionary = {}

	# Helper closure: computes exact local pose quaternion from desired character-space rotation
	var apply_bone := func(bname: String, parent_name: String, r_char: Basis) -> void:
		var bi: int = int(_bone_idx.get(bname, -1))
		if bi < 0:
			return
		var r_skel := r_flip * r_char * r_flip
		var desired_g: Basis = r_skel * (_rest_g[bname] as Basis)
		var parent_g: Basis = posed_g.get(parent_name, Basis.IDENTITY) as Basis
		var local_b := (parent_g.inverse() * desired_g).orthonormalized()
		_skel.set_bone_pose_rotation(bi, local_b.get_rotation_quaternion())
		posed_g[bname] = desired_g

	var pelvis_n: Node3D = retro.pelvis_node
	var chest_n: Node3D = retro.chest_node
	var neck_n: Node3D = retro.neck_node
	var head_n: Node3D = retro.head_node

	# Hips position (match crouching, walk bounce, wake-up laying, hiding under bed, paranoid kneeling!)
	var hi: int = int(_bone_idx.get("mixamorig_Hips", -1))
	if hi >= 0 and pelvis_n:
		var base_py: float = float(retro.base_pelvis_y)
		var dp := pelvis_n.position - Vector3(0.0, base_py, 0.0)
		# Keep feet grounded on crouch (slight upward compensation since Mixamo knees flex forward)
		var dy: float = dp.y
		if dp.y < -0.15 and dp.y > -0.40:
			dy = dp.y * 0.72
		_skel.set_bone_pose_position(hi, _rest_hips_pos + Vector3(-dp.x, dy, -dp.z) / _model_scale)

	# 1. Hips & Spine chain (distribute chest rotation smoothly across Spine -> Spine1 -> Spine2)
	var r_hips: Basis = pelvis_n.basis.orthonormalized() if pelvis_n else Basis.IDENTITY
	apply_bone.call("mixamorig_Hips", "", r_hips)

	var chest_euler: Vector3 = chest_n.rotation if chest_n else Vector3.ZERO
	var r_sp0 := r_hips * Basis.from_euler(chest_euler * 0.25)
	var r_sp1 := r_hips * Basis.from_euler(chest_euler * 0.60)
	var r_sp2 := r_hips * Basis.from_euler(chest_euler)
	apply_bone.call("mixamorig_Spine", "mixamorig_Hips", r_sp0)
	apply_bone.call("mixamorig_Spine1", "mixamorig_Spine", r_sp1)
	apply_bone.call("mixamorig_Spine2", "mixamorig_Spine1", r_sp2)

	# 2. Neck & Head
	var r_neck := r_sp2 * (neck_n.basis.orthonormalized() if neck_n else Basis.IDENTITY)
	var r_head := r_neck * (head_n.basis.orthonormalized() if head_n else Basis.IDENTITY)
	apply_bone.call("mixamorig_Neck", "mixamorig_Spine2", r_neck)
	apply_bone.call("mixamorig_Head", "mixamorig_Neck", r_head)
	var head_bi: int = int(_bone_idx.get("mixamorig_Head", -1))
	if head_bi >= 0:
		_skel.set_bone_pose_scale(head_bi, Vector3.ZERO if _head_hidden else Vector3.ONE)

	# 3. Left & Right Clavicles + Arms (MUST propagate through Mixamo LeftShoulder/RightShoulder!)
	apply_bone.call("mixamorig_LeftShoulder", "mixamorig_Spine2", r_sp2)
	var l_sh: Node3D = retro.left_shoulder
	var l_el: Node3D = retro.left_elbow
	var l_ha: Node3D = retro.left_hand
	var r_drop_l := Basis(Vector3.BACK, deg_to_rad(_apose_arm_deg)) # -X,-Y -> down toward 0,-1 (positive Z!)
	var r_larm := r_sp2 * (l_sh.basis.orthonormalized() if l_sh else Basis.IDENTITY) * r_drop_l
	var r_lfore := r_larm * (l_el.basis.orthonormalized() if l_el else Basis.IDENTITY)
	var r_lhand := r_lfore * (l_ha.basis.orthonormalized() if l_ha else Basis.IDENTITY)
	apply_bone.call("mixamorig_LeftArm", "mixamorig_LeftShoulder", r_larm)
	apply_bone.call("mixamorig_LeftForeArm", "mixamorig_LeftArm", r_lfore)
	apply_bone.call("mixamorig_LeftHand", "mixamorig_LeftForeArm", r_lhand)

	apply_bone.call("mixamorig_RightShoulder", "mixamorig_Spine2", r_sp2)
	var r_sh: Node3D = retro.right_shoulder
	var r_el: Node3D = retro.right_elbow
	var r_ha: Node3D = retro.right_hand
	var r_drop_r := Basis(Vector3.BACK, deg_to_rad(-_apose_arm_deg)) # +X,-Y -> down toward 0,-1 (negative Z!)
	var r_rarm := r_sp2 * (r_sh.basis.orthonormalized() if r_sh else Basis.IDENTITY) * r_drop_r
	var r_rfore := r_rarm * (r_el.basis.orthonormalized() if r_el else Basis.IDENTITY)
	var r_rhand := r_rfore * (r_ha.basis.orthonormalized() if r_ha else Basis.IDENTITY)
	apply_bone.call("mixamorig_RightArm", "mixamorig_RightShoulder", r_rarm)
	apply_bone.call("mixamorig_RightForeArm", "mixamorig_RightArm", r_rfore)
	apply_bone.call("mixamorig_RightHand", "mixamorig_RightForeArm", r_rhand)

	# 4. Left & Right Legs
	var l_hip: Node3D = retro.left_hip
	var l_kn: Node3D = retro.left_knee
	var l_ft: Node3D = retro.left_foot
	var r_lul := r_hips * (l_hip.basis.orthonormalized() if l_hip else Basis.IDENTITY)
	var r_llg := r_lul * (l_kn.basis.orthonormalized() if l_kn else Basis.IDENTITY)
	var r_lft := r_llg * (l_ft.basis.orthonormalized() if l_ft else Basis.IDENTITY)
	apply_bone.call("mixamorig_LeftUpLeg", "mixamorig_Hips", r_lul)
	apply_bone.call("mixamorig_LeftLeg", "mixamorig_LeftUpLeg", r_llg)
	apply_bone.call("mixamorig_LeftFoot", "mixamorig_LeftLeg", r_lft)

	var r_hip: Node3D = retro.right_hip
	var r_kn: Node3D = retro.right_knee
	var r_ft: Node3D = retro.right_foot
	var r_rul := r_hips * (r_hip.basis.orthonormalized() if r_hip else Basis.IDENTITY)
	var r_rlg := r_rul * (r_kn.basis.orthonormalized() if r_kn else Basis.IDENTITY)
	var r_rft := r_rlg * (r_ft.basis.orthonormalized() if r_ft else Basis.IDENTITY)
	apply_bone.call("mixamorig_RightUpLeg", "mixamorig_Hips", r_rul)
	apply_bone.call("mixamorig_RightLeg", "mixamorig_RightUpLeg", r_rlg)
	apply_bone.call("mixamorig_RightFoot", "mixamorig_RightLeg", r_rft)


func update_custom_shader_fx(beam_hit: float, uv_hit: float, phosphor_vis: float, anim_t: float, led_l: float, led_r: float) -> void:
	if _custom_mat == null:
		return
	_custom_mat.set_shader_parameter("fx_beam", clampf(beam_hit, 0.0, 1.0))
	_custom_mat.set_shader_parameter("fx_uv", clampf(uv_hit, 0.0, 1.0))
	_custom_mat.set_shader_parameter("fx_phosphor", clampf(phosphor_vis, 0.0, 1.0))
	_custom_mat.set_shader_parameter("fx_time", anim_t)
	_custom_mat.set_shader_parameter("shoe_led_l", clampf(led_l, 0.0, 1.0))
	_custom_mat.set_shader_parameter("shoe_led_r", clampf(led_r, 0.0, 1.0))


func set_head_visible(vis: bool) -> void:
	_head_hidden = not vis
	if head_anchor and is_instance_valid(head_anchor):
		head_anchor.visible = vis
	if _tudung_mesh and is_instance_valid(_tudung_mesh):
		_tudung_mesh.visible = vis
	var head_bi: int = int(_bone_idx.get("mixamorig_Head", -1))
	if _skel and head_bi >= 0:
		_skel.set_bone_pose_scale(head_bi, Vector3.ONE if vis else Vector3.ZERO)


func build_outline_meshes(aura_mat: Material) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var sources: Array[MeshInstance3D] = []
	sources.append_array(_body_meshes)
	if _tudung_mesh and is_instance_valid(_tudung_mesh):
		sources.append(_tudung_mesh)
	for src in sources:
		if not is_instance_valid(src) or src.mesh == null:
			continue
		var om := MeshInstance3D.new()
		om.name = "SkinnedOutline_" + src.name
		om.mesh = src.mesh
		om.skin = src.skin
		om.material_override = aura_mat
		om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		om.visible = false
		src.get_parent().add_child(om)
		om.skeleton = src.skeleton
		out.append(om)
	return out


func _outer_head_radius(center: Vector3, dir: Vector3, min_r: float) -> float:
	if _female_env_pts.is_empty():
		return maxf(min_r, 0.128)
	var nd := dir.normalized()
	var best_r := min_r
	for p in _female_env_pts:
		var rel := p - center
		var plen := rel.length()
		if plen < 0.02:
			continue
		if (rel / plen).dot(nd) > 0.80:
			best_r = maxf(best_r, plen + 0.018)
	return best_r


func _make_tudung_texture(base: Color) -> ImageTexture:
	var w := 64
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var v := float(y) / float(h - 1)
		for x in range(w):
			var u := float(x) / float(w - 1)
			var fold := sin(u * TAU * 6.0 + v * 1.4) * 0.042 + sin(u * TAU * 13.0 - v * 2.1) * 0.018
			var weave := sin(float(x) * 2.1) * cos(float(y) * 2.1) * 0.013
			var shade := (1.0 + fold + weave) * lerpf(0.92, 1.02, smoothstep(0.0, 0.35, v)) * lerpf(1.0, 0.86, smoothstep(0.78, 1.0, v))
			img.set_pixel(x, y, Color(
				clampf(base.r * shade, 0.0, 1.0),
				clampf(base.g * shade, 0.0, 1.0),
				clampf(base.b * shade, 0.0, 1.0),
				1.0
			))
	return ImageTexture.create_from_image(img)


func _build_skinned_tudung(skel: Skeleton3D, base_col: Color, crown_extra: float) -> MeshInstance3D:
	_ensure_female_env_pts()
	var cx := -0.0507
	var head_c := Vector3(cx, 1.526, 0.014)
	var head_idx: int = int(_bone_idx.get("mixamorig_Head", 0))
	var neck_idx: int = int(_bone_idx.get("mixamorig_Neck", head_idx))
	var spine_idx: int = int(_bone_idx.get("mixamorig_Spine2", neck_idx))

	var t_skin := Skin.new()
	for b_idx in [head_idx, neck_idx, spine_idx]:
		t_skin.add_bind(b_idx, skel.get_bone_global_rest(b_idx).affine_inverse())

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 24
	var hood_rings := 9
	var hood_grid := []
	for r in range(hood_rings + 1):
		var rt := float(r) / float(hood_rings)
		var row := []
		for s in range(segs + 1):
			var u := float(s) / float(segs)
			var ang := u * TAU
			var sa := sin(ang)
			var ca := cos(ang)
			var rim_p := Vector3(
				cx + sa * 0.069,
				1.500 + ca * 0.084,
				(0.082 + crown_extra * 2.0) + maxf(0.0, ca) * (0.032 + crown_extra) + maxf(0.0, -ca) * 0.012
			)
			var back_pole := Vector3(cx, 1.522, -0.132)
			var dir_oval := (rim_p - head_c).normalized()
			var dir_back := Vector3(0.0, 0.0, -1.0)
			var phi := rt * (PI * 0.99)
			var side_dir := Vector3(sa * 0.85, ca * 0.95, 0.0).normalized()
			var sph_dir := (side_dir * sin(phi * 0.88) + dir_oval * (1.0 - rt) * 0.40 + dir_back * pow(rt, 0.82)).normalized()
			var env_r := _outer_head_radius(head_c, sph_dir, 0.120)
			var crown_pad := (0.010 + crown_extra * 2.5) * maxf(0.0, ca - 0.15) * smoothstep(0.0, 0.18, rt) * (1.0 - smoothstep(0.45, 0.72, rt))
			var bun_bulge := smoothstep(0.35, 0.90, rt) * (1.0 - maxf(0.0, -ca) * 0.5) * 0.016
			var dome_p := head_c + Vector3(sph_dir.x * (env_r * 1.01), sph_dir.y * (env_r * 1.04 + crown_pad), sph_dir.z * (env_r * 1.07 + bun_bulge + crown_pad))
			var p := rim_p.lerp(dome_p, smoothstep(0.0, 0.26, rt))
			if r == hood_rings:
				p = back_pole
			if r == 0:
				p = rim_p + Vector3(-sa * 0.004, -ca * 0.003, 0.002)
			var low_fac := maxf(0.0, -ca)
			var w_neck := smoothstep(0.25, 0.85, low_fac) * 0.35
			var rad_n := Vector3(0.0, 0.0, -1.0) if r == hood_rings else (p - head_c).normalized()
			row.append({"p": p, "n": rad_n, "uv": Vector2(u, rt * 0.55), "b": [1.0 - w_neck, w_neck, 0.0]})
		hood_grid.append(row)

	for r in range(hood_rings):
		for s in range(segs):
			var a: Dictionary = hood_grid[r][s]
			var b: Dictionary = hood_grid[r][s + 1]
			var c: Dictionary = hood_grid[r + 1][s + 1]
			var d: Dictionary = hood_grid[r + 1][s]
			for pt in [a, c, b, a, d, c]:
				st.set_normal(pt["n"])
				st.set_uv(pt["uv"])
				st.set_bones(PackedInt32Array([0, 1, 2, 0]))
				st.set_weights(PackedFloat32Array([pt["b"][0], pt["b"][1], pt["b"][2], 0.0]))
				st.add_vertex(pt["p"])

	var d_segs := 28
	var d_rings := 9
	var drape_grid := []
	for r in range(d_rings + 1):
		var dt := float(r) / float(d_rings)
		var row := []
		for s in range(d_segs + 1):
			var u := float(s) / float(d_segs)
			var ang := u * TAU
			var sa := sin(ang)
			var ca := cos(ang)
			var front_fac := maxf(0.0, ca)
			var back_fac := maxf(0.0, -ca)
			var y_top := 1.428 - back_fac * 0.016
			var drop := lerpf(0.115, 0.215, pow(front_fac, 1.35)) + back_fac * 0.085
			var py := y_top - dt * drop + sin(ang * 5.0) * 0.004 * dt
			var arch := sin(dt * PI * 0.75)
			var rx := lerpf(0.078, 0.252, pow(dt, 0.72)) + arch * 0.025
			var rz_f := lerpf(0.084, 0.150, pow(dt, 0.82)) + arch * 0.014
			var rz_b := lerpf(0.104, 0.148, pow(dt, 0.70)) + arch * 0.030
			var pleat := sin(ang * 7.0 + dt * 0.8) * 0.004 * dt
			var px := cx + sa * (rx + pleat)
			var pz := (ca * (rz_f + pleat) if ca >= 0.0 else ca * (rz_b + pleat)) + 0.006
			var w_h := maxf(0.0, 0.55 * (1.0 - smoothstep(0.0, 0.35, dt)))
			var w_s := smoothstep(0.12, 0.72, dt)
			var w_n := maxf(0.0, 1.0 - w_h - w_s)
			var ws := w_h + w_n + w_s
			var dn := Vector3(sa, -0.32 + dt * 0.18, ca).normalized()
			row.append({"p": Vector3(px, py, pz), "n": dn, "uv": Vector2(u, 0.45 + dt * 0.55), "b": [w_h / ws, w_n / ws, w_s / ws]})
		drape_grid.append(row)

	for r in range(d_rings):
		for s in range(d_segs):
			var a: Dictionary = drape_grid[r][s]
			var b: Dictionary = drape_grid[r][s + 1]
			var c: Dictionary = drape_grid[r + 1][s + 1]
			var d: Dictionary = drape_grid[r + 1][s]
			for pt in [a, b, c, a, c, d]:
				st.set_normal(pt["n"])
				st.set_uv(pt["uv"])
				st.set_bones(PackedInt32Array([0, 1, 2, 0]))
				st.set_weights(PackedFloat32Array([pt["b"][0], pt["b"][1], pt["b"][2], 0.0]))
				st.add_vertex(pt["p"])

	st.index()
	var arr_mesh := st.commit()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _make_tudung_texture(base_col)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.roughness = 0.90
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mi := MeshInstance3D.new()
	mi.name = "PsxTudung"
	mi.mesh = arr_mesh
	mi.skin = t_skin
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	skel.add_child(mi)
	mi.skeleton = NodePath("..")
	return mi
