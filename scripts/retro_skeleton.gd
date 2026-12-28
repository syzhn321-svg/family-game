class_name RetroSkeleton
extends Node3D

## Fears to Fathom Retro Low-Poly Character Skeleton Generator
## Forward orientation: -Z (Standard Godot forward axis)
##
## Visual design:
## - Faces use clean, front-aligned, background-removed portraits from charefs/
##   mapped onto a sculpted low-poly PS1/Fears-to-Fathom head (seamless skin match).
## - All body garments, hair, tudung (hijab), and accessories are built using
##   clean simple-colored low-poly geometry matching each character's reference photo.

@export var character_name: String = "Syazril"
@export var is_male: bool = true
@export var custom_avatar: Dictionary = {}

const CUSTOM_SKIN_TONES: Array[Color] = [
	Color(0.92, 0.77, 0.66), # Fair
	Color(0.84, 0.65, 0.51), # Warm Light
	Color(0.70, 0.52, 0.39), # Tan / Medium
	Color(0.55, 0.38, 0.27), # Brown
	Color(0.36, 0.24, 0.17), # Deep Brown
]

const PATH_ALEYSA_FACE   := "res://assets/characters/aleysa_face.png"
const PATH_AMELYA_FACE   := "res://assets/characters/amelya_face.png"
const PATH_SYAZRIL_FACE  := "res://assets/characters/syazril_face.png"
const PATH_SYAHIRUL_FACE := "res://assets/characters/syahirul_face.png"
const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const PSX_RIG_SCRIPT     := preload("res://scripts/psx_character_rig.gd")
const USE_PSX_RIG        := true

static var _texture_cache: Dictionary = {}

static func _get_tex(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	var tex: Texture2D = null
	# Prefer direct PNG load from disk in workspace so freshly processed textures
	# take effect immediately without stale .ctex cache; fall back to ResourceLoader in exports.
	var global_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(global_path):
		var img := Image.load_from_file(global_path)
		if img:
			tex = ImageTexture.create_from_image(img)
	if not tex and ResourceLoader.exists(path):
		var res = ResourceLoader.load(path)
		if res is Texture2D:
			tex = res
	_texture_cache[path] = tex
	return tex

var pelvis_node: Node3D = null
var chest_node: Node3D = null
var neck_node: Node3D = null
var head_node: Node3D = null

var left_shoulder: Node3D = null
var left_upper_arm: Node3D = null
var left_elbow: Node3D = null
var left_forearm: Node3D = null
var left_hand: Node3D = null

var right_shoulder: Node3D = null
var right_upper_arm: Node3D = null
var right_elbow: Node3D = null
var right_forearm: Node3D = null
var right_hand: Node3D = null
var held_item_mount: Node3D = null
var held_item_model: Node3D = null
var current_held_mode: String = ""
var chest_light_mount: Node3D = null
var chest_light_model: Node3D = null
var current_mounted_light_mode: String = ""
var _visual_layer_mask: int = 1
var crank_arm_ref: Node3D = null
var _lockpick_tool_r: Node3D = null
var _lockpick_tool_l: Node3D = null

var left_hip: Node3D = null
var left_thigh: Node3D = null
var left_knee: Node3D = null
var left_shin: Node3D = null
var left_foot: Node3D = null

var right_hip: Node3D = null
var right_thigh: Node3D = null
var right_knee: Node3D = null
var right_shin: Node3D = null
var right_foot: Node3D = null

var anim_timer: float = 0.0
var walk_cycle: float = 0.0
var base_pelvis_y: float = 0.88
var _paranoid_outline_meshes: Array[MeshInstance3D] = []
var _paranoid_aura_mat: ShaderMaterial = null
var _paranoid_outline_built: bool = false

# --- Interactive / Reactive Cosmetic State ---
var _reflective_mats: Array[Dictionary] = []
var _glint_mats: Array[Dictionary] = []
var _uv_entries: Array[Dictionary] = []
var _phosphor_mats: Array[Dictionary] = []
var _phosphor_charge: float = 0.0
var _ecg_bar_mats: Array[StandardMaterial3D] = []
var _ecg_phase: float = 0.0
var _voip_bar_nodes: Array[Node3D] = []
var _voip_bar_mats: Array[StandardMaterial3D] = []
var _propeller_rotor: Node3D = null
var _nvg_mats: Array[StandardMaterial3D] = []
var _emf_lamp_mat: StandardMaterial3D = null
var _emf_phase: float = 0.0
var _jetpack_flame_mats: Array[StandardMaterial3D] = []
var _jetpack_flame_nodes: Array[Node3D] = []
var _sneaker_led_l_mat: StandardMaterial3D = null
var _sneaker_led_r_mat: StandardMaterial3D = null
var _paper_bag_calm: Array[Node3D] = []
var _paper_bag_panic: Array[Node3D] = []
var _paper_bag_downed: Array[Node3D] = []
var _stealth_dim_mats: Array[Dictionary] = []
var _cosmetic_anim_t: float = 0.0
var _psx_rig: PsxCharacterRig = null


static func create_character(p_name: String, avatar: Dictionary = {}) -> RetroSkeleton:
	var skel := RetroSkeleton.new()
	skel.character_name = p_name
	skel.custom_avatar = avatar.duplicate()
	var norm_name := p_name.to_lower()
	if "syazril" in norm_name or "syahirul" in norm_name:
		skel.is_male = true
	elif "amelya" in norm_name or "aleysa" in norm_name:
		skel.is_male = false
	elif norm_name == "custom" or norm_name == "survivor":
		skel.is_male = (int(avatar.get("gender", 0)) == 0)
	else:
		skel.is_male = true
	skel._build_skeleton()
	return skel


func _build_skeleton() -> void:
	for child in get_children():
		child.queue_free()
	_reset_cosmetic_tracking()

	var norm := character_name.to_lower()
	var is_aleysa   := ("aleysa" in norm)
	var is_amelya   := ("amelya" in norm)
	var is_syazril  := ("syazril" in norm)
	var is_syahirul := ("syahirul" in norm)
	var is_custom   := (norm == "custom" or norm == "survivor") or (not (is_aleysa or is_amelya or is_syazril or is_syahirul))
	var is_female   := is_aleysa or is_amelya
	var is_custom_headscarf := is_custom and int(custom_avatar.get("accessory", 0)) == 1
	var is_custom_full_head := is_custom and (int(custom_avatar.get("accessory", 0)) in [1, 5, 7, 9])

	# Proportions: Male (~1.82m), Female (~1.66m)
	var height_mult: float = 1.05 if is_male else 0.92

	var shoulder_hw: float = 0.22 if is_male else 0.17
	var hip_hw: float = 0.11 if is_male else 0.072
	var chest_w: float = 0.38 if is_male else 0.295
	var chest_h: float = 0.44 * height_mult
	var chest_d: float = 0.21 if is_male else 0.17
	var limb_thickness: float = 1.08 if is_male else 0.89

	base_pelvis_y = 0.86 * height_mult

	# Select face texture (Story Mode characters use photo portraits; Custom Survivor uses procedural retro face)
	var face_tex: Texture2D = null
	if is_custom:
		face_tex = null
	elif is_aleysa:
		face_tex = _get_tex(PATH_ALEYSA_FACE)
	elif is_amelya:
		face_tex = _get_tex(PATH_AMELYA_FACE)
	elif is_syazril:
		face_tex = _get_tex(PATH_SYAZRIL_FACE)
	elif is_syahirul:
		face_tex = _get_tex(PATH_SYAHIRUL_FACE)

	var p := _get_custom_palette() if is_custom else _get_palette()
	var skin_mat   := _make_mat(p.skin)
	var shirt_mat  := _make_mat(p.shirt)
	var pants_mat  := _make_mat(p.pants)
	var shoes_mat  := _make_mat(p.shoes)
	var hair_mat   := _make_mat(p.hair)
	var tudung_mat := _make_mat(p.get("tudung", p.hair))

	if USE_PSX_RIG:
		_build_psx_skeleton(is_aleysa, is_amelya, is_syazril, is_syahirul, is_custom, p, height_mult, shoulder_hw, hip_hw, chest_w, chest_h, chest_d, limb_thickness, hair_mat, tudung_mat)
		return

	# === ROOT / PELVIS ===
	pelvis_node = Node3D.new()
	pelvis_node.name = "Pelvis"
	pelvis_node.position.y = base_pelvis_y
	add_child(pelvis_node)

	var pelvis_mat := shirt_mat if is_female else pants_mat
	var pelvis_mesh := _create_superellipse_column(
		chest_w * 0.90, chest_d * 0.92,
		chest_w * 0.93, chest_d * 0.95,
		chest_w * 0.91, chest_d * 0.93,
		0.16 * height_mult,
		pelvis_mat,
		Vector3(0.0, 0.0, 0.0),
		3.2, 16
	)
	pelvis_node.add_child(pelvis_mesh)

	if is_female:
		# Baju Kurung long tunic hem falling gracefully over hips/upper thighs
		var tunic_hem := _create_superellipse_column(
			chest_w * 0.95, chest_d * 0.96,
			chest_w * 1.01, chest_d * 1.02,
			chest_w * 1.06, chest_d * 1.06,
			0.24 * height_mult,
			shirt_mat,
			Vector3(0.0, -0.10 * height_mult, 0.0),
			3.2, 16
		)
		pelvis_node.add_child(tunic_hem)
	else:
		# Male belt & subtle buckle (front -Z)
		var belt_mesh := _create_superellipse_column(
			chest_w * 0.94, chest_d * 0.96,
			chest_w * 0.95, chest_d * 0.97,
			chest_w * 0.94, chest_d * 0.96,
			0.038,
			_make_mat(Color(0.11, 0.09, 0.08)),
			Vector3(0.0, 0.07 * height_mult, 0.0),
			3.2, 16
		)
		pelvis_node.add_child(belt_mesh)

		var belt_buckle := _create_box(
			Vector3(0.052, 0.038, 0.012),
			_make_mat(Color(0.80, 0.66, 0.28)),
			Vector3(0.0, 0.07 * height_mult, -chest_d * 0.485)
		)
		pelvis_node.add_child(belt_buckle)

	# === CHEST / TORSO ===
	chest_node = Node3D.new()
	chest_node.name = "Chest"
	chest_node.position.y = 0.08 * height_mult
	pelvis_node.add_child(chest_node)

	var torso_mesh := _create_superellipse_column(
		chest_w * 1.02, chest_d * 1.00,
		chest_w * 0.98, chest_d * 1.02,
		chest_w * 0.90, chest_d * 0.93,
		chest_h,
		shirt_mat,
		Vector3(0.0, chest_h * 0.5, 0.0),
		3.2, 16
	)
	chest_node.add_child(torso_mesh)

	# Simple-colored Character Chest & Attire Details
	if is_aleysa:
		# Dusty mauve-pink hijab chest wrap + pointed front drape + black/white nametag badge
		var drape_main := _create_box(
			Vector3(chest_w * 0.86, 0.16 * height_mult, 0.026),
			tudung_mat,
			Vector3(0.0, chest_h * 0.84, -chest_d * 0.5 - 0.013)
		)
		chest_node.add_child(drape_main)

		var drape_tip := _create_box(
			Vector3(chest_w * 0.56, 0.11 * height_mult, 0.022),
			_make_mat(p.tudung.darkened(0.08)),
			Vector3(0.0, chest_h * 0.63, -chest_d * 0.5 - 0.011)
		)
		chest_node.add_child(drape_tip)

		# Name tag badge flush on left chest (-X in Godot space -> viewer's right, matching photo)
		var badge_bg := _create_box(
			Vector3(0.056, 0.018, 0.004),
			_make_mat(Color(0.10, 0.10, 0.12)),
			Vector3(-0.072, chest_h * 0.68, -chest_d * 0.5 - 0.025)
		)
		var badge_tag := _create_box(
			Vector3(0.018, 0.013, 0.005),
			_make_mat(Color(0.92, 0.92, 0.92)),
			Vector3(-0.090, chest_h * 0.68, -chest_d * 0.5 - 0.026)
		)
		chest_node.add_child(badge_bg)
		chest_node.add_child(badge_tag)

	elif is_amelya:
		# Sage green tudung long draped shawl across chest
		var drape_top := _create_box(
			Vector3(chest_w * 0.86, 0.19 * height_mult, 0.026),
			tudung_mat,
			Vector3(0.0, chest_h * 0.80, -chest_d * 0.5 - 0.013)
		)
		chest_node.add_child(drape_top)

		var drape_long := _create_box(
			Vector3(chest_w * 0.52, 0.24 * height_mult, 0.020),
			_make_mat(p.tudung.darkened(0.08)),
			Vector3(-0.012, chest_h * 0.44, -chest_d * 0.5 - 0.012)
		)
		chest_node.add_child(drape_long)

		# Delicate white lace shoulder embroidery (matching Amelya.png)
		var lace_mat := _make_mat(Color(0.96, 0.95, 0.93))
		var lace_shoulder := _create_box(
			Vector3(0.088, 0.045, 0.092),
			lace_mat,
			Vector3(-chest_w * 0.40, chest_h * 0.88, 0.0)
		)
		chest_node.add_child(lace_shoulder)

	elif is_syazril:
		# Flush white Adidas shoulder stripes across top of shoulders & white Trefoil badge
		var white_mat := _make_mat(Color(0.93, 0.93, 0.93))
		for s in range(3):
			var z_off: float = -0.036 + s * 0.036
			var sh_str_l := _create_box(Vector3(0.105, 0.005, 0.016), white_mat, Vector3(-chest_w * 0.37, chest_h + 0.001, z_off))
			var sh_str_r := _create_box(Vector3(0.105, 0.005, 0.016), white_mat, Vector3(chest_w * 0.37, chest_h + 0.001, z_off))
			chest_node.add_child(sh_str_l)
			chest_node.add_child(sh_str_r)

		# White minimalist geometric Adidas trefoil emblem on right chest (+X / viewer's left, matching photo)
		var logo_x := 0.095
		var logo_y := chest_h * 0.69
		var logo_z := -chest_d * 0.5 - 0.004
		var petal_c := _create_box(Vector3(0.014, 0.032, 0.006), white_mat, Vector3(logo_x, logo_y + 0.006, logo_z))
		var petal_l := _create_box(Vector3(0.012, 0.026, 0.006), white_mat, Vector3(logo_x - 0.015, logo_y + 0.001, logo_z))
		petal_l.rotation_degrees.z = 32.0
		var petal_r := _create_box(Vector3(0.012, 0.026, 0.006), white_mat, Vector3(logo_x + 0.015, logo_y + 0.001, logo_z))
		petal_r.rotation_degrees.z = -32.0
		var logo_bar := _create_box(Vector3(0.044, 0.008, 0.006), white_mat, Vector3(logo_x, logo_y - 0.016, logo_z))
		chest_node.add_child(petal_c)
		chest_node.add_child(petal_l)
		chest_node.add_child(petal_r)
		chest_node.add_child(logo_bar)

		# Navy crewneck rim
		var collar_rim := _create_box(Vector3(0.16, 0.018, 0.14), _make_mat(Color(0.06, 0.10, 0.21)), Vector3(0.0, chest_h + 0.005, -0.015))
		chest_node.add_child(collar_rim)

	elif is_syahirul:
		# Subtle darker red crewneck collar ribbing (matching red crewneck tee)
		var collar_rim := _create_box(Vector3(0.16, 0.020, 0.14), _make_mat(Color(0.56, 0.07, 0.14)), Vector3(0.0, chest_h + 0.005, -0.015))
		chest_node.add_child(collar_rim)

	if is_custom:
		_build_custom_top_and_accessory(chest_w, chest_h, chest_d, shirt_mat, p)

	# === NECK ===
	neck_node = Node3D.new()
	neck_node.name = "Neck"
	neck_node.position.y = chest_h
	chest_node.add_child(neck_node)

	var neck_mat := tudung_mat if (is_female or is_custom_headscarf) else skin_mat
	var neck_mesh := _create_cylinder(0.064 * limb_thickness, 0.074 * limb_thickness, 0.095 * height_mult, neck_mat, Vector3(0.0, 0.036 * height_mult, 0.0))
	neck_node.add_child(neck_mesh)

	# === HEAD (Sculpted Retro Low-Poly Head with Planar-Projected Photo Face) ===
	head_node = Node3D.new()
	head_node.name = "Head"
	head_node.position.y = 0.055 * height_mult
	neck_node.add_child(head_node)

	var head_scale := 1.0 if is_male else 0.93
	var head_mesh := _create_sculpted_head(head_scale, face_tex, skin_mat)
	head_node.add_child(head_mesh)
	if is_custom:
		_build_custom_face(head_scale, skin_mat)

	# Ears for male characters (hidden under headscarf or full-head helmets/masks)
	if not is_female and not is_custom_full_head:
		var ear_l := _create_ellipsoid(0.013 * head_scale, 0.026 * head_scale, 0.019 * head_scale, skin_mat, Vector3(-0.093 * head_scale, 0.122 * head_scale, 0.004 * head_scale), 8, 6)
		var ear_r := _create_ellipsoid(0.013 * head_scale, 0.026 * head_scale, 0.019 * head_scale, skin_mat, Vector3(0.093 * head_scale, 0.122 * head_scale, 0.004 * head_scale), 8, 6)
		head_node.add_child(ear_l)
		head_node.add_child(ear_r)

	# === HEADWEAR: SIMPLE-COLORED HIJAB (TUDUNG) OR HAIR + SUNGLASSES ===
	if is_custom:
		_build_custom_headwear(head_scale, hair_mat, tudung_mat)
	elif is_female:
		# Smooth rounded tudung hood hugging the sculpted head & jaw cleanly without boxy blinders or chin gaps
		var tudung_top := _create_ellipsoid(
			0.100 * head_scale, 0.060 * head_scale, 0.102 * head_scale,
			tudung_mat,
			Vector3(0.0, 0.194 * head_scale, 0.012 * head_scale)
		)
		head_node.add_child(tudung_top)

		# Soft curved awning halves gently framing forehead right above brows (authentic Malay tudung curve)
		var arch_l := _create_ellipsoid(
			0.048 * head_scale, 0.017 * head_scale, 0.028 * head_scale,
			tudung_mat,
			Vector3(-0.038 * head_scale, 0.194 * head_scale, -0.060 * head_scale),
			10, 6
		)
		arch_l.rotation_degrees.z = 16.0
		var arch_r := _create_ellipsoid(
			0.048 * head_scale, 0.017 * head_scale, 0.028 * head_scale,
			tudung_mat,
			Vector3(0.038 * head_scale, 0.194 * head_scale, -0.060 * head_scale),
			10, 6
		)
		arch_r.rotation_degrees.z = -16.0
		head_node.add_child(arch_l)
		head_node.add_child(arch_r)

		# Smooth contoured back drapery enclosing back skull & neck cleanly
		var tudung_back := _create_superellipse_column(
			0.184 * head_scale, 0.105 * head_scale,
			0.196 * head_scale, 0.118 * head_scale,
			0.186 * head_scale, 0.110 * head_scale,
			0.215 * head_scale,
			tudung_mat,
			Vector3(0.0, 0.098 * head_scale, 0.048 * head_scale),
			2.1, 14
		)
		head_node.add_child(tudung_back)

		# Cheek-to-jaw drapes tapering subtly inward toward chin while staying flush with crown width
		var tudung_side_l := _create_tapered_limb(
			0.022 * head_scale, 0.064 * head_scale,
			0.020 * head_scale, 0.056 * head_scale,
			0.185 * head_scale,
			tudung_mat,
			Vector3(-0.076 * head_scale, 0.096 * head_scale, 0.002 * head_scale),
			10
		)
		tudung_side_l.rotation_degrees = Vector3(0.0, -8.0, 5.0)
		var tudung_side_r := _create_tapered_limb(
			0.022 * head_scale, 0.064 * head_scale,
			0.020 * head_scale, 0.056 * head_scale,
			0.185 * head_scale,
			tudung_mat,
			Vector3(0.076 * head_scale, 0.096 * head_scale, 0.002 * head_scale),
			10
		)
		tudung_side_r.rotation_degrees = Vector3(0.0, 8.0, -5.0)
		head_node.add_child(tudung_side_l)
		head_node.add_child(tudung_side_r)

		# Rounded wrap-around chin & collar base sealing under jawline into neck
		var tudung_chin := _create_superellipse_column(
			0.168 * head_scale, 0.168 * head_scale,
			0.174 * head_scale, 0.174 * head_scale,
			0.158 * head_scale, 0.158 * head_scale,
			0.054 * head_scale,
			tudung_mat,
			Vector3(0.0, -0.004 * head_scale, 0.004 * head_scale),
			2.0, 14
		)
		tudung_chin.rotation_degrees.x = 6.0
		head_node.add_child(tudung_chin)

	else:
		# --- Male Hair & Accessories ---
		# Smooth rounded hair crown hugging cranium cleanly above forehead
		var hair_top := _create_ellipsoid(
			0.095 * head_scale, 0.054 * head_scale, 0.100 * head_scale,
			hair_mat,
			Vector3(0.0, 0.196 * head_scale, 0.012 * head_scale)
		)
		head_node.add_child(hair_top)

		# Smooth rounded hair back panel
		var hair_back := _create_superellipse_column(
			0.176 * head_scale, 0.086 * head_scale,
			0.184 * head_scale, 0.094 * head_scale,
			0.166 * head_scale, 0.082 * head_scale,
			0.155 * head_scale,
			hair_mat,
			Vector3(0.0, 0.130 * head_scale, 0.056 * head_scale),
			2.1, 14
		)
		head_node.add_child(hair_back)

		# Side temples & sideburns (cleanly behind face front at z > -0.045)
		var temple_l := _create_tapered_limb(0.014 * head_scale, 0.044 * head_scale, 0.011 * head_scale, 0.036 * head_scale, 0.102 * head_scale, hair_mat, Vector3(-0.083 * head_scale, 0.164 * head_scale, 0.020 * head_scale), 8)
		var temple_r := _create_tapered_limb(0.014 * head_scale, 0.044 * head_scale, 0.011 * head_scale, 0.036 * head_scale, 0.102 * head_scale, hair_mat, Vector3(0.083 * head_scale, 0.164 * head_scale, 0.020 * head_scale), 8)
		head_node.add_child(temple_l)
		head_node.add_child(temple_r)

		if is_syazril:
			# Voluminous stylish wavy dark hair & textured bangs framing upper forehead
			var hair_vol := _create_ellipsoid(0.092, 0.026, 0.088, hair_mat, Vector3(0.0, 0.222, -0.002))
			var fringe_l := _create_ellipsoid(0.046, 0.017, 0.022, hair_mat, Vector3(-0.038, 0.196, -0.066), 10, 6)
			fringe_l.rotation_degrees.z = 9.0
			var fringe_r := _create_ellipsoid(0.048, 0.017, 0.022, hair_mat, Vector3(0.036, 0.193, -0.068), 10, 6)
			fringe_r.rotation_degrees.z = -9.0
			head_node.add_child(hair_vol)
			head_node.add_child(fringe_l)
			head_node.add_child(fringe_r)

		elif is_syahirul:
			# Tidy short dark hairline (leaves forehead clearly open) + 3D BLACK SUNGLASSES perched on top!
			var hairline := _create_ellipsoid(0.078, 0.016, 0.022, hair_mat, Vector3(0.0, 0.200, -0.070), 10, 6)
			head_node.add_child(hairline)

			# Perched Black Sunglasses resting flush on the rounded hair crown (y=0.226..0.234, z=-0.058..-0.064)
			var sg_frame_mat := _make_mat(Color(0.09, 0.09, 0.11))
			var sg_lens_mat := _make_mat(Color(0.03, 0.03, 0.04))
			sg_lens_mat.roughness = 0.22
			sg_lens_mat.metallic = 0.25

			var sg_bridge := _create_box(Vector3(0.162, 0.018, 0.022), sg_frame_mat, Vector3(0.0, 0.234, -0.058))
			var sg_lens_l := _create_box(Vector3(0.060, 0.034, 0.016), sg_lens_mat, Vector3(-0.044, 0.226, -0.064))
			sg_lens_l.rotation_degrees.x = 24.0
			var sg_lens_r := _create_box(Vector3(0.060, 0.034, 0.016), sg_lens_mat, Vector3(0.044, 0.226, -0.064))
			sg_lens_r.rotation_degrees.x = 24.0
			# Sunglass temple arms sweeping back flush over rounded hair sides
			var sg_arm_l := _create_box(Vector3(0.010, 0.012, 0.105), sg_frame_mat, Vector3(-0.089, 0.214, -0.006))
			sg_arm_l.rotation_degrees.x = -14.0
			var sg_arm_r := _create_box(Vector3(0.010, 0.012, 0.105), sg_frame_mat, Vector3(0.089, 0.214, -0.006))
			sg_arm_r.rotation_degrees.x = -14.0
			head_node.add_child(sg_bridge)
			head_node.add_child(sg_lens_l)
			head_node.add_child(sg_lens_r)
			head_node.add_child(sg_arm_l)
			head_node.add_child(sg_arm_r)

	# === SHOULDERS & ARMS (Simple Colored) ===
	var arm_len := 0.26 * height_mult
	var forearm_len := 0.24 * height_mult

	# Left Arm (-X)
	left_shoulder = Node3D.new()
	left_shoulder.name = "LeftShoulder"
	left_shoulder.position = Vector3(-shoulder_hw, chest_h * 0.90, 0.0)
	left_shoulder.rotation_degrees.z = -7.0
	chest_node.add_child(left_shoulder)

	left_upper_arm = Node3D.new()
	left_upper_arm.name = "LeftUpperArm"
	left_shoulder.add_child(left_upper_arm)

	if is_female:
		var l_sleeve := _create_tapered_limb(0.048 * limb_thickness, 0.048 * limb_thickness, 0.042 * limb_thickness, 0.042 * limb_thickness, arm_len * 1.04, shirt_mat, Vector3(0.0, -arm_len * 0.50, 0.0))
		left_upper_arm.add_child(l_sleeve)
	else:
		var l_sleeve := _create_tapered_limb(0.052 * limb_thickness, 0.052 * limb_thickness, 0.048 * limb_thickness, 0.048 * limb_thickness, arm_len * 0.56, shirt_mat, Vector3(0.0, -arm_len * 0.27, 0.0))
		var l_uarm_skin := _create_tapered_limb(0.043 * limb_thickness, 0.043 * limb_thickness, 0.039 * limb_thickness, 0.039 * limb_thickness, arm_len * 0.54, skin_mat, Vector3(0.0, -arm_len * 0.76, 0.0))
		left_upper_arm.add_child(l_sleeve)
		left_upper_arm.add_child(l_uarm_skin)
		if is_syazril:
			# 3 white Adidas stripes running down outer sleeve
			var white_mat := _make_mat(Color(0.93, 0.93, 0.93))
			for s in range(3):
				var str_l := _create_box(Vector3(0.008 * limb_thickness, arm_len * 0.44, 0.014 * limb_thickness), white_mat, Vector3(-0.049 * limb_thickness, -arm_len * 0.28, (-0.022 + s * 0.022) * limb_thickness))
				left_upper_arm.add_child(str_l)

	left_elbow = Node3D.new()
	left_elbow.name = "LeftElbow"
	left_elbow.position.y = -arm_len
	left_upper_arm.add_child(left_elbow)

	left_forearm = Node3D.new()
	left_forearm.name = "LeftForearm"
	left_elbow.add_child(left_forearm)

	if is_aleysa:
		var l_farm_mesh := _create_tapered_limb(0.042 * limb_thickness, 0.042 * limb_thickness, 0.036 * limb_thickness, 0.036 * limb_thickness, forearm_len * 1.06, shirt_mat, Vector3(0.0, -forearm_len * 0.48, 0.0))
		left_forearm.add_child(l_farm_mesh)
	elif is_amelya:
		var l_farm_mesh := _create_tapered_limb(0.042 * limb_thickness, 0.042 * limb_thickness, 0.036 * limb_thickness, 0.036 * limb_thickness, forearm_len * 1.06, shirt_mat, Vector3(0.0, -forearm_len * 0.48, 0.0))
		var lace_cuff := _create_cylinder(0.042 * limb_thickness, 0.040 * limb_thickness, 0.056, _make_mat(Color(0.91, 0.89, 0.88)), Vector3(0.0, -forearm_len * 0.80, 0.0))
		left_forearm.add_child(l_farm_mesh)
		left_forearm.add_child(lace_cuff)
	else:
		var l_farm_mesh := _create_tapered_limb(0.039 * limb_thickness, 0.039 * limb_thickness, 0.032 * limb_thickness, 0.032 * limb_thickness, forearm_len * 1.06, skin_mat, Vector3(0.0, -forearm_len * 0.48, 0.0))
		left_forearm.add_child(l_farm_mesh)

	# Syazril G-Shock Watch on Left Wrist
	if is_syazril:
		var watch_mesh := _create_cylinder(0.036 * limb_thickness, 0.036 * limb_thickness, 0.028, _make_mat(Color(0.11, 0.11, 0.13)), Vector3(0.0, -forearm_len * 0.85, 0.0))
		var watch_dial := _create_box(Vector3(0.032, 0.030, 0.012), _make_mat(Color(0.62, 0.66, 0.68)), Vector3(0.0, -forearm_len * 0.85, -0.036 * limb_thickness))
		left_forearm.add_child(watch_mesh)
		left_forearm.add_child(watch_dial)

	left_hand = Node3D.new()
	left_hand.name = "LeftHand"
	left_hand.position.y = -forearm_len
	left_forearm.add_child(left_hand)
	left_hand.add_child(_create_sculpted_hand_mesh(limb_thickness, skin_mat))

	# Right Arm (+X)
	right_shoulder = Node3D.new()
	right_shoulder.name = "RightShoulder"
	right_shoulder.position = Vector3(shoulder_hw, chest_h * 0.90, 0.0)
	right_shoulder.rotation_degrees.z = 7.0
	chest_node.add_child(right_shoulder)

	right_upper_arm = Node3D.new()
	right_upper_arm.name = "RightUpperArm"
	right_shoulder.add_child(right_upper_arm)

	if is_female:
		var r_sleeve := _create_tapered_limb(0.048 * limb_thickness, 0.048 * limb_thickness, 0.042 * limb_thickness, 0.042 * limb_thickness, arm_len * 1.04, shirt_mat, Vector3(0.0, -arm_len * 0.50, 0.0))
		right_upper_arm.add_child(r_sleeve)
	else:
		var r_sleeve := _create_tapered_limb(0.052 * limb_thickness, 0.052 * limb_thickness, 0.048 * limb_thickness, 0.048 * limb_thickness, arm_len * 0.56, shirt_mat, Vector3(0.0, -arm_len * 0.27, 0.0))
		var r_uarm_skin := _create_tapered_limb(0.043 * limb_thickness, 0.043 * limb_thickness, 0.039 * limb_thickness, 0.039 * limb_thickness, arm_len * 0.54, skin_mat, Vector3(0.0, -arm_len * 0.76, 0.0))
		right_upper_arm.add_child(r_sleeve)
		right_upper_arm.add_child(r_uarm_skin)
		if is_syazril:
			var white_mat := _make_mat(Color(0.93, 0.93, 0.93))
			for s in range(3):
				var str_r := _create_box(Vector3(0.008 * limb_thickness, arm_len * 0.44, 0.014 * limb_thickness), white_mat, Vector3(0.049 * limb_thickness, -arm_len * 0.28, (-0.022 + s * 0.022) * limb_thickness))
				right_upper_arm.add_child(str_r)

	right_elbow = Node3D.new()
	right_elbow.name = "RightElbow"
	right_elbow.position.y = -arm_len
	right_upper_arm.add_child(right_elbow)

	right_forearm = Node3D.new()
	right_forearm.name = "RightForearm"
	right_elbow.add_child(right_forearm)

	if is_aleysa:
		var r_farm_mesh := _create_tapered_limb(0.042 * limb_thickness, 0.042 * limb_thickness, 0.036 * limb_thickness, 0.036 * limb_thickness, forearm_len * 1.06, shirt_mat, Vector3(0.0, -forearm_len * 0.48, 0.0))
		right_forearm.add_child(r_farm_mesh)
		# Subtle gold bracelet on right wrist matching Aleysa.png
		var bracelet := _create_cylinder(0.039 * limb_thickness, 0.039 * limb_thickness, 0.016, _make_mat(Color(0.86, 0.70, 0.28)), Vector3(0.0, -forearm_len * 0.92, 0.0))
		right_forearm.add_child(bracelet)
	elif is_amelya:
		var r_farm_mesh := _create_tapered_limb(0.042 * limb_thickness, 0.042 * limb_thickness, 0.036 * limb_thickness, 0.036 * limb_thickness, forearm_len * 1.06, shirt_mat, Vector3(0.0, -forearm_len * 0.48, 0.0))
		var lace_cuff := _create_cylinder(0.042 * limb_thickness, 0.040 * limb_thickness, 0.056, _make_mat(Color(0.91, 0.89, 0.88)), Vector3(0.0, -forearm_len * 0.80, 0.0))
		right_forearm.add_child(r_farm_mesh)
		right_forearm.add_child(lace_cuff)
	else:
		var r_farm_mesh := _create_tapered_limb(0.039 * limb_thickness, 0.039 * limb_thickness, 0.032 * limb_thickness, 0.032 * limb_thickness, forearm_len * 1.06, skin_mat, Vector3(0.0, -forearm_len * 0.48, 0.0))
		right_forearm.add_child(r_farm_mesh)

	right_hand = Node3D.new()
	right_hand.name = "RightHand"
	right_hand.position.y = -forearm_len
	right_forearm.add_child(right_hand)
	right_hand.add_child(_create_sculpted_hand_mesh(limb_thickness, skin_mat))

	# Mount point for held 3D light sources / items in right hand
	held_item_mount = Node3D.new()
	held_item_mount.name = "HeldItemMount"
	held_item_mount.position = Vector3(0.0, -0.045, -0.035)
	right_hand.add_child(held_item_mount)

	chest_light_mount = Node3D.new()
	chest_light_mount.name = "ChestLightMount"
	chest_light_mount.position = Vector3(-0.105, 0.135, -0.172) if is_male else Vector3(-0.085, 0.115, -0.142)
	chest_node.add_child(chest_light_mount)

	# === HIPS & LEGS (Simple Colored) ===
	var thigh_len := 0.40 * height_mult
	var shin_len := 0.38 * height_mult

	# Left Leg (-X)
	left_hip = Node3D.new()
	left_hip.name = "LeftHip"
	left_hip.position = Vector3(-hip_hw, -0.06, 0.0)
	pelvis_node.add_child(left_hip)

	left_thigh = Node3D.new()
	left_thigh.name = "LeftThigh"
	left_hip.add_child(left_thigh)
	left_thigh.add_child(_create_tapered_limb((0.074 if is_female else 0.068) * limb_thickness, (0.076 if is_female else 0.071) * limb_thickness, (0.068 if is_female else 0.058) * limb_thickness, (0.070 if is_female else 0.061) * limb_thickness, thigh_len * 1.06, pants_mat, Vector3(0.0, -thigh_len * 0.50, 0.0)))

	left_knee = Node3D.new()
	left_knee.name = "LeftKnee"
	left_knee.position.y = -thigh_len
	left_thigh.add_child(left_knee)

	left_shin = Node3D.new()
	left_shin.name = "LeftShin"
	left_knee.add_child(left_shin)
	left_shin.add_child(_create_tapered_limb((0.069 if is_female else 0.058) * limb_thickness, (0.071 if is_female else 0.061) * limb_thickness, (0.066 if is_female else 0.047) * limb_thickness, (0.068 if is_female else 0.050) * limb_thickness, shin_len * 1.08, pants_mat, Vector3(0.0, -shin_len * 0.48, 0.0)))

	left_foot = Node3D.new()
	left_foot.name = "LeftFoot"
	left_foot.position.y = -shin_len
	left_shin.add_child(left_foot)
	var sole_col := Color(0.12, 0.08, 0.06) if is_amelya else Color(0.84, 0.84, 0.84)
	left_foot.add_child(_create_sculpted_shoe(limb_thickness, shoes_mat, _make_mat(sole_col)))

	# Right Leg (+X)
	right_hip = Node3D.new()
	right_hip.name = "RightHip"
	right_hip.position = Vector3(hip_hw, -0.06, 0.0)
	pelvis_node.add_child(right_hip)

	right_thigh = Node3D.new()
	right_thigh.name = "RightThigh"
	right_hip.add_child(right_thigh)
	right_thigh.add_child(_create_tapered_limb((0.074 if is_female else 0.068) * limb_thickness, (0.076 if is_female else 0.071) * limb_thickness, (0.068 if is_female else 0.058) * limb_thickness, (0.070 if is_female else 0.061) * limb_thickness, thigh_len * 1.06, pants_mat, Vector3(0.0, -thigh_len * 0.50, 0.0)))

	right_knee = Node3D.new()
	right_knee.name = "RightKnee"
	right_knee.position.y = -thigh_len
	right_thigh.add_child(right_knee)

	right_shin = Node3D.new()
	right_shin.name = "RightShin"
	right_knee.add_child(right_shin)
	right_shin.add_child(_create_tapered_limb((0.069 if is_female else 0.058) * limb_thickness, (0.071 if is_female else 0.061) * limb_thickness, (0.066 if is_female else 0.047) * limb_thickness, (0.068 if is_female else 0.050) * limb_thickness, shin_len * 1.08, pants_mat, Vector3(0.0, -shin_len * 0.48, 0.0)))

	right_foot = Node3D.new()
	right_foot.name = "RightFoot"
	right_foot.position.y = -shin_len
	right_shin.add_child(right_foot)
	right_foot.add_child(_create_sculpted_shoe(limb_thickness, shoes_mat, _make_mat(sole_col)))

	if is_custom:
		_build_custom_limb_details(height_mult, limb_thickness, arm_len, forearm_len, thigh_len, shin_len)


func _create_sculpted_head(head_scale: float, face_tex: Texture2D, fallback_skin_mat: Material) -> MeshInstance3D:
	## Sculpted retro Fears-to-Fathom low-poly head mesh.
	## Front facial facet is UV-mapped directly onto face_tex using canonical anatomical scaling
	## (eye separation ~6.6cm, full face fill) while temples, jaw, sides, and back skull sample skin corner.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Rings: wider front facial plane (w_f up to 0.074 = 14.8cm wide!) so cheeks, eyes, brows,
	# and mouth sit completely across the front face without pinching or wrapping sideways onto temples!
	# [y, w_f, w_m, w_b, z_f, z_fc, z_sf, z_sb, z_b]
	var ring_defs := [
		[0.020, 0.050, 0.068, 0.048, -0.084, -0.078, -0.020, 0.052, 0.078], # 0: Chin / Jawline
		[0.072, 0.068, 0.084, 0.058, -0.094, -0.088, -0.022, 0.060, 0.086], # 1: Cheeks / Mouth
		[0.133, 0.074, 0.088, 0.060, -0.096, -0.090, -0.020, 0.064, 0.092], # 2: Eyes / Brow ridge
		[0.192, 0.066, 0.080, 0.054, -0.088, -0.082, -0.014, 0.058, 0.086], # 3: Forehead crown
		[0.218, 0.036, 0.048, 0.034, -0.058, -0.054, -0.008, 0.040, 0.062], # 4: Upper cranium
	]

	var rings: Array = []
	for def in ring_defs:
		var y: float = def[0] * head_scale
		var wf: float = def[1] * head_scale
		var wm: float = def[2] * head_scale
		var wb: float = def[3] * head_scale
		var zf: float = def[4] * head_scale
		var zfc: float = def[5] * head_scale
		var zsf: float = def[6] * head_scale
		var zsb: float = def[7] * head_scale
		var zb: float = def[8] * head_scale
		rings.append([
			Vector3(0.0, y, zf),   # 0 Front center
			Vector3(-wf, y, zfc),  # 1 Front left
			Vector3(-wm, y, zsf),  # 2 Side-front left
			Vector3(-wm * 0.92, y, zsb), # 3 Side-back left
			Vector3(-wb, y, zb),   # 4 Back left
			Vector3(wb, y, zb),    # 5 Back right
			Vector3(wm * 0.92, y, zsb),  # 6 Side-back right
			Vector3(wm, y, zsf),   # 7 Side-front right
			Vector3(wf, y, zfc),   # 8 Front right
		])

	var bot_pole := Vector3(0.0, 0.006 * head_scale, -0.010 * head_scale)
	var top_pole := Vector3(0.0, 0.226 * head_scale, 0.004 * head_scale)
	var skin_uv := Vector2(0.03, 0.03)

	var front_uv := func(vtx: Vector3, is_front_face: bool) -> Vector2:
		if not is_front_face:
			return skin_uv
		var nx := vtx.x / head_scale
		var ny := vtx.y / head_scale
		# Scale 0.240 x 0.226 aligns canonical eye span (~0.274 U) to 6.6cm anatomical eye spacing
		# and keeps the full face oval spanning cleanly cheek-to-cheek and chin-to-forehead
		var u := clampf(0.5 - nx / 0.224, 0.02, 0.98)
		var v := clampf(0.398 + (0.122 - ny) / 0.234, 0.02, 0.98)
		return Vector2(u, v)

	var add_tri_outward := func(a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, ref_center: Vector3) -> void:
		var tri_center := (a + b + c) / 3.0
		var desired := (tri_center - ref_center).normalized()
		# Godot/Vulkan front-face normal for vertices added in order (a, b, c)
		var n_ab_ac := (b - a).cross(c - a)
		var n_ac_ab := (c - a).cross(b - a)
		# Note: SurfaceTool.generate_normals() uses (c - a).cross(b - a) in Godot (clockwise front face).
		if n_ac_ab.dot(desired) >= 0.0:
			st.set_uv(uva); st.add_vertex(a)
			st.set_uv(uvb); st.add_vertex(b)
			st.set_uv(uvc); st.add_vertex(c)
		else:
			st.set_uv(uva); st.add_vertex(a)
			st.set_uv(uvc); st.add_vertex(c)
			st.set_uv(uvb); st.add_vertex(b)

	var head_center := Vector3(0.0, 0.115 * head_scale, 0.0)
	var n_pts := 9

	# Side bands between rings 0..4
	for r_idx in range(rings.size() - 1):
		var r0: Array = rings[r_idx]
		var r1: Array = rings[r_idx + 1]
		for i in range(n_pts):
			var j := (i + 1) % n_pts
			# Front facial UVs strictly on rings 0..3 front-facing wedges (slots 7-8, 8-0, 0-1, 1-2)
			var is_front := (r_idx <= 2) and (i == 7 or i == 8 or i == 0 or i == 1)
			var v00: Vector3 = r0[i]
			var v01: Vector3 = r0[j]
			var v10: Vector3 = r1[i]
			var v11: Vector3 = r1[j]
			var uv00: Vector2 = front_uv.call(v00, is_front)
			var uv01: Vector2 = front_uv.call(v01, is_front)
			var uv10: Vector2 = front_uv.call(v10, is_front)
			var uv11: Vector2 = front_uv.call(v11, is_front)
			add_tri_outward.call(v00, v01, v11, uv00, uv01, uv11, head_center)
			add_tri_outward.call(v00, v11, v10, uv00, uv11, uv10, head_center)

	# Bottom cap (ring 0 -> bot_pole)
	var r_bot: Array = rings[0]
	for i in range(n_pts):
		var j := (i + 1) % n_pts
		add_tri_outward.call(r_bot[i], bot_pole, r_bot[j], skin_uv, skin_uv, skin_uv, head_center)

	# Top cap (ring 4 -> top_pole)
	var r_top: Array = rings[rings.size() - 1]
	for i in range(n_pts):
		var j := (i + 1) % n_pts
		add_tri_outward.call(r_top[i], r_top[j], top_pole, skin_uv, skin_uv, skin_uv, head_center)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if face_tex:
		mi.material_override = _make_textured_mat(face_tex, Color.WHITE, false)
	else:
		mi.material_override = fallback_skin_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func update_held_item(mode: String, is_light_on: bool = false) -> void:
	if mode == current_held_mode and is_instance_valid(held_item_model):
		return
	current_held_mode = mode

	if is_instance_valid(held_item_model):
		held_item_model.queue_free()
		held_item_model = null
		crank_arm_ref = null

	if mode.is_empty() or mode == "disabled" or held_item_mount == null:
		return

	held_item_model = ITEM_MODELS_SCRIPT.create_item(mode, false, is_light_on)
	if held_item_model:
		held_item_mount.add_child(held_item_model)
		if mode == "lantern":
			# Lantern held hanging under fist with base vertical compensation
			held_item_model.position = Vector3(0.0, -0.055, -0.015)
			held_item_model.rotation_degrees = Vector3(-60.0, 0.0, 0.0)
		else:
			# Flashlights (normal, crank, uv) point forward horizontally in the gripped hand
			held_item_model.position = Vector3(0.0, -0.025, -0.015)
			held_item_model.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		if _visual_layer_mask != 1:
			_apply_visual_layer_recursive(held_item_model, _visual_layer_mask)
		crank_arm_ref = held_item_model.get_meta("crank_arm") if held_item_model.has_meta("crank_arm") else null


func update_mounted_light(mode: String, is_light_on: bool = false) -> void:
	var want_mounted: bool = (not mode.is_empty()) and mode != "disabled" and mode != "lantern"
	if not want_mounted:
		current_mounted_light_mode = ""
		if is_instance_valid(chest_light_model):
			chest_light_model.queue_free()
		chest_light_model = null
		if current_held_mode != "crank":
			crank_arm_ref = null
		return
	if mode == current_mounted_light_mode and is_instance_valid(chest_light_model):
		ITEM_MODELS_SCRIPT.set_item_light_state(chest_light_model, is_light_on, mode)
		return
	current_mounted_light_mode = mode
	if is_instance_valid(chest_light_model):
		chest_light_model.queue_free()
		chest_light_model = null
	if chest_light_mount == null:
		return
	chest_light_model = ITEM_MODELS_SCRIPT.create_item(mode, false, is_light_on)
	if chest_light_model:
		chest_light_model.scale = Vector3(0.86, 0.86, 0.86)
		chest_light_mount.add_child(chest_light_model)
		var bracket := ITEM_MODELS_SCRIPT.build_chest_mount_bracket()
		if bracket:
			chest_light_model.add_child(bracket)
		if _visual_layer_mask != 1:
			_apply_visual_layer_recursive(chest_light_model, _visual_layer_mask)
		if mode == "crank":
			crank_arm_ref = chest_light_model.get_meta("pull_cord", null) as Node3D if chest_light_model.has_meta("pull_cord") else (chest_light_model.get_meta("crank_arm", null) as Node3D if chest_light_model.has_meta("crank_arm") else null)


func update_pose(speed: float, is_moving: bool, is_crouching: bool, delta: float, is_sprinting: bool = false, held_mode: String = "", is_cranking: bool = false, head_pitch: float = 0.0, is_light_on: bool = false, crank_reach_blend: float = 0.0, wake_state: int = 2, wake_progress: float = 1.0, is_paranoid: bool = false, is_dead: bool = false, is_lockpicking: bool = false, door_reach_blend: float = 0.0, hide_mode: int = 0, mounted_light_mode: String = "", is_mounted_light_on: bool = false) -> void:
	anim_timer += delta

	var hide_held: bool = is_paranoid or is_dead or is_lockpicking or (hide_mode == 2 or hide_mode == 3)
	var has_item: bool = (not hide_held) and not (held_mode.is_empty() or held_mode == "disabled")
	var is_lantern: bool = (held_mode == "lantern")
	var is_held_crank: bool = (held_mode == "crank")
	var is_crank_item: bool = is_held_crank or (mounted_light_mode == "crank")

	# Sync chest/shoulder-mounted flashlight (hidden when dead/laying/hiding/lockpicking)
	if is_dead or wake_state != 2 or hide_mode == 2 or hide_mode == 3:
		if chest_light_model and is_instance_valid(chest_light_model):
			chest_light_model.visible = false
	else:
		update_mounted_light(mounted_light_mode, is_mounted_light_on)
		if chest_light_model and is_instance_valid(chest_light_model):
			chest_light_model.visible = true

	# Check and synchronize held item in 3rd person
	if hide_held:
		if held_item_model and is_instance_valid(held_item_model):
			held_item_model.visible = false
	elif held_mode != current_held_mode or (has_item and (held_item_model == null or not is_instance_valid(held_item_model))):
		update_held_item(held_mode, is_light_on)
	elif held_item_model and is_instance_valid(held_item_model):
		held_item_model.visible = true
		ITEM_MODELS_SCRIPT.set_item_light_state(held_item_model, is_light_on, held_mode)

	if is_dead:
		_update_unconscious_pose(delta)
		if _psx_rig: _psx_rig.sync_from_retro_joints(self)
		return

	if is_paranoid:
		_update_paranoid_pose(delta)
		if _psx_rig: _psx_rig.sync_from_retro_joints(self)
		return

	if wake_state != 2:
		if _lockpick_tool_r and is_instance_valid(_lockpick_tool_r):
			_lockpick_tool_r.visible = false
		if _lockpick_tool_l and is_instance_valid(_lockpick_tool_l):
			_lockpick_tool_l.visible = false
		_update_laying_or_waking_pose(delta, wake_state, wake_progress)
		if _psx_rig: _psx_rig.sync_from_retro_joints(self)
		return

	if is_lockpicking:
		_ensure_lockpick_tools()
		if _lockpick_tool_r and is_instance_valid(_lockpick_tool_r):
			_lockpick_tool_r.visible = true
		if _lockpick_tool_l and is_instance_valid(_lockpick_tool_l):
			_lockpick_tool_l.visible = true
		_update_lockpicking_pose(delta)
		if _psx_rig: _psx_rig.sync_from_retro_joints(self)
		return
	else:
		if _lockpick_tool_r and is_instance_valid(_lockpick_tool_r):
			_lockpick_tool_r.visible = false
		if _lockpick_tool_l and is_instance_valid(_lockpick_tool_l):
			_lockpick_tool_l.visible = false

	if hide_mode == 2 or hide_mode == 3:
		_update_hiding_pose(delta, hide_mode, head_pitch)
		if _psx_rig: _psx_rig.sync_from_retro_joints(self)
		return

	# Animate pull-cord dynamo ripcord stretch when pulling
	if crank_arm_ref and is_instance_valid(crank_arm_ref):
		if is_cranking and is_crank_item:
			var pc := fmod(anim_timer * 2.6, 1.0)
			var yank := smoothstep(0.0, 0.42, pc) if pc < 0.42 else (1.0 - smoothstep(0.42, 1.0, pc))
			crank_arm_ref.scale = Vector3(1.0, 1.0 + yank * 1.45, 1.0)
			crank_arm_ref.rotation.x = deg_to_rad(-16.0 * yank)
		else:
			crank_arm_ref.scale = crank_arm_ref.scale.lerp(Vector3.ONE, minf(1.0, delta * 12.0))
			crank_arm_ref.rotation.x = lerpf(crank_arm_ref.rotation.x, 0.0, minf(1.0, delta * 12.0))

	# === BIOMECHANICAL AIM KINEMATICS (Hips, Spine, Neck, Head) ===
	# Natural multi-joint distribution of player aim pitch across the full skeletal chain:
	# Pelvis (10%) + Torso/Chest (22%) + Neck (18%) + Head (44%) = 94% aim line-of-sight tracking.
	var pitch_clamped := clampf(head_pitch, deg_to_rad(-80.0), deg_to_rad(80.0))
	var pelvis_pitch: float = pitch_clamped * 0.10
	var hip_balance_z: float = -pitch_clamped * 0.045
	var chest_pitch: float = pitch_clamped * 0.22
	var neck_pitch: float = pitch_clamped * 0.18
	var head_sub_pitch: float = pitch_clamped * 0.44

	# Head and Neck actively follow player aim pitch (and smoothly reset any roll/yaw from waking up)
	if pelvis_node:
		pelvis_node.rotation.y = lerpf(pelvis_node.rotation.y, 0.0, delta * 8.0)
	if neck_node:
		neck_node.rotation.x = lerpf(neck_node.rotation.x, neck_pitch, delta * 12.0)
		neck_node.rotation.y = lerpf(neck_node.rotation.y, 0.0, delta * 10.0)
		neck_node.rotation.z = lerpf(neck_node.rotation.z, 0.0, delta * 10.0)
	if head_node:
		head_node.rotation.x = lerpf(head_node.rotation.x, head_sub_pitch, delta * 12.0)
		head_node.rotation.y = lerpf(head_node.rotation.y, 0.0, delta * 10.0)
		head_node.rotation.z = lerpf(head_node.rotation.z, 0.0, delta * 10.0)
	if left_hip:
		left_hip.rotation.z = lerpf(left_hip.rotation.z, 0.0, delta * 8.0)
	if right_hip:
		right_hip.rotation.z = lerpf(right_hip.rotation.z, 0.0, delta * 8.0)

	# === CROUCHING / STANDING KINEMATICS ===
	if is_crouching:
		# Pelvis drops down and shifts back to balance center of gravity over feet
		pelvis_node.position.y = lerpf(pelvis_node.position.y, base_pelvis_y - 0.28, delta * 9.0)
		pelvis_node.position.z = lerpf(pelvis_node.position.z, 0.05 + hip_balance_z, delta * 9.0)
		pelvis_node.rotation.x = lerpf(pelvis_node.rotation.x, deg_to_rad(-4.0) + pelvis_pitch, delta * 8.0)
		pelvis_node.rotation.z = lerpf(pelvis_node.rotation.z, 0.0, delta * 8.0)
		if chest_node:
			chest_node.rotation.x = lerpf(chest_node.rotation.x, deg_to_rad(-16.0) + chest_pitch, delta * 8.0)
			chest_node.rotation.y = lerpf(chest_node.rotation.y, 0.0, delta * 8.0)
			chest_node.rotation.z = lerpf(chest_node.rotation.z, 0.0, delta * 8.0)

		# Anatomical crouch: thighs angle FORWARD (+X), knees bend BACKWARD (-X), feet level (+X)
		# Counter-rotate hip angle by pelvis_pitch so feet remain firmly planted on the ground
		var crouch_hip_angle := deg_to_rad(45.0) - pelvis_pitch
		var crouch_knee_angle := deg_to_rad(-80.0)
		var crouch_foot_angle := deg_to_rad(35.0)

		if is_moving and speed > 0.1:
			# Low, stealthy crouch-walk / creep gait
			walk_cycle += delta * (speed * 2.8)
			var creep_step := sin(walk_cycle) * 0.18
			if left_hip: left_hip.rotation.x = crouch_hip_angle - creep_step
			if right_hip: right_hip.rotation.x = crouch_hip_angle + creep_step
			if left_knee: left_knee.rotation.x = crouch_knee_angle - maxf(0.0, -creep_step) * 0.25
			if right_knee: right_knee.rotation.x = crouch_knee_angle - maxf(0.0, creep_step) * 0.25
			if left_foot: left_foot.rotation.x = crouch_foot_angle - creep_step * 0.3
			if right_foot: right_foot.rotation.x = crouch_foot_angle + creep_step * 0.3
		else:
			# Idle crouch pose
			if left_hip: left_hip.rotation.x = lerpf(left_hip.rotation.x, crouch_hip_angle, delta * 8.0)
			if right_hip: right_hip.rotation.x = lerpf(right_hip.rotation.x, crouch_hip_angle, delta * 8.0)
			if left_knee: left_knee.rotation.x = lerpf(left_knee.rotation.x, crouch_knee_angle, delta * 8.0)
			if right_knee: right_knee.rotation.x = lerpf(right_knee.rotation.x, crouch_knee_angle, delta * 8.0)
			if left_foot: left_foot.rotation.x = lerpf(left_foot.rotation.x, crouch_foot_angle, delta * 8.0)
			if right_foot: right_foot.rotation.x = lerpf(right_foot.rotation.x, crouch_foot_angle, delta * 8.0)

	else:
		# Standing posture (Walking, Sprinting, or Idle)
		pelvis_node.position.z = lerpf(pelvis_node.position.z, hip_balance_z, delta * 8.0)

		if is_moving and speed > 0.1:
			var cadence := 3.4 if is_sprinting else 2.8
			walk_cycle += delta * (speed * cadence)
			var stride := 0.45 if is_sprinting else 0.32
			var leg_sin := sin(walk_cycle)

			# Pelvis vertical bounce (double-frequency) & subtle lateral hip sway
			var bounce_amp := 0.024 if is_sprinting else 0.014
			var bounce := sin(walk_cycle * 2.0) * bounce_amp
			pelvis_node.position.y = lerpf(pelvis_node.position.y, base_pelvis_y + bounce, delta * 12.0)
			pelvis_node.rotation.z = sin(walk_cycle) * (0.026 if is_sprinting else 0.016)

			# Torso: forward lean when sprinting, natural counter-rotation around Y + aim chest pitch
			var lean_x := deg_to_rad(-8.5) if is_sprinting else deg_to_rad(-1.5)
			pelvis_node.rotation.x = lerpf(pelvis_node.rotation.x, (deg_to_rad(-4.0) if is_sprinting else 0.0) + pelvis_pitch, delta * 8.0)
			if chest_node:
				chest_node.rotation.x = lerpf(chest_node.rotation.x, lean_x + chest_pitch, delta * 8.0)
				chest_node.rotation.y = -sin(walk_cycle) * (0.048 if is_sprinting else 0.032)
				chest_node.rotation.z = lerpf(chest_node.rotation.z, 0.0, delta * 8.0)

			# Leg swing & knee flexion (counter-compensating pelvis_pitch so feet stay grounded):
			var knee_flex := 0.70 if is_sprinting else 0.48
			if left_hip: left_hip.rotation.x = -leg_sin * stride - pelvis_pitch
			if right_hip: right_hip.rotation.x = leg_sin * stride - pelvis_pitch

			if left_knee: left_knee.rotation.x = -maxf(0.0, -leg_sin) * knee_flex
			if right_knee: right_knee.rotation.x = -maxf(0.0, leg_sin) * knee_flex

			# Ankle flexion
			if left_foot: left_foot.rotation.x = maxf(0.0, -leg_sin) * 0.15
			if right_foot: right_foot.rotation.x = maxf(0.0, leg_sin) * 0.15

		else:
			# Idle standing with whole-body aim pitch responsiveness
			pelvis_node.position.y = lerpf(pelvis_node.position.y, base_pelvis_y, delta * 8.0)
			pelvis_node.rotation.x = lerpf(pelvis_node.rotation.x, pelvis_pitch, delta * 8.0)
			pelvis_node.rotation.z = lerpf(pelvis_node.rotation.z, 0.0, delta * 8.0)

			var breath := sin(anim_timer * 1.6) * 0.012
			if chest_node:
				chest_node.rotation.x = lerpf(chest_node.rotation.x, chest_pitch, delta * 8.0)
				chest_node.rotation.y = lerpf(chest_node.rotation.y, 0.0, delta * 8.0)
				chest_node.rotation.z = lerpf(chest_node.rotation.z, 0.0, delta * 8.0)
				chest_node.scale = Vector3(1.0 + breath, 1.0 + breath * 0.5, 1.0 + breath)

			if left_hip: left_hip.rotation.x = lerpf(left_hip.rotation.x, -pelvis_pitch, delta * 8.0)
			if right_hip: right_hip.rotation.x = lerpf(right_hip.rotation.x, -pelvis_pitch, delta * 8.0)
			if left_knee: left_knee.rotation.x = lerpf(left_knee.rotation.x, 0.0, delta * 8.0)
			if right_knee: right_knee.rotation.x = lerpf(right_knee.rotation.x, 0.0, delta * 8.0)
			if left_foot: left_foot.rotation.x = lerpf(left_foot.rotation.x, 0.0, delta * 8.0)
			if right_foot: right_foot.rotation.x = lerpf(right_foot.rotation.x, 0.0, delta * 8.0)

	# === ARM ANIMATIONS & ITEM HOLDING ===
	if has_item:
		# RIGHT ARM: Holds the active light source
		if is_lantern:
			# Natural exploratory lantern holding pose with relaxed elbow (54°) and dynamic pendulum sway
			var sway_period: float = walk_cycle if is_moving else (anim_timer * 1.5)
			var sway_amp: float = 0.05 if is_sprinting else (0.03 if is_moving else 0.012)
			var arm_bob: float = sin(sway_period) * sway_amp
			var lantern_pendulum: float = cos(sway_period) * (0.14 if is_sprinting else (0.07 if is_moving else 0.022))
			var lateral_sway: float = sin(sway_period * 0.5) * (0.05 if is_sprinting else (0.025 if is_moving else 0.012))

			if right_shoulder:
				right_shoulder.rotation.x = lerpf(right_shoulder.rotation.x, deg_to_rad(14.0) + pitch_clamped * 0.14 + arm_bob, delta * 10.0)
				right_shoulder.rotation.y = lerpf(right_shoulder.rotation.y, deg_to_rad(-8.0), delta * 8.0)
				right_shoulder.rotation.z = lerpf(right_shoulder.rotation.z, deg_to_rad(-3.0), delta * 8.0)
			if right_elbow:
				right_elbow.rotation.x = lerpf(right_elbow.rotation.x, deg_to_rad(54.0) + pitch_clamped * 0.10, delta * 10.0)
				right_elbow.rotation.y = lerpf(right_elbow.rotation.y, deg_to_rad(-8.0), delta * 8.0)
			if right_hand:
				right_hand.rotation.x = lerpf(right_hand.rotation.x, deg_to_rad(-8.0), delta * 10.0)
				right_hand.rotation.y = lerpf(right_hand.rotation.y, deg_to_rad(-6.0), delta * 8.0)

			# Dynamic Lantern Pendulum Gravity Swing:
			# Lantern always hangs straight down under gravity (-Y) from the hand grip,
			# naturally compensating for full-body kinematic pitch (pelvis + chest + arm) plus swinging with stride inertia!
			if held_item_model and is_instance_valid(held_item_model):
				held_item_model.position = Vector3(0.0, -0.055, -0.015)
				var total_body_pitch: float = (pelvis_node.rotation.x if pelvis_node else 0.0) \
					+ (chest_node.rotation.x if chest_node else 0.0) \
					+ (right_shoulder.rotation.x if right_shoulder else 0.0) \
					+ (right_elbow.rotation.x if right_elbow else 0.0) \
					+ (right_hand.rotation.x if right_hand else 0.0)
				var target_rot_x: float = -total_body_pitch + lantern_pendulum
				var target_rot_z: float = lateral_sway
				held_item_model.rotation.x = lerpf(held_item_model.rotation.x, target_rot_x, delta * 12.0)
				held_item_model.rotation.z = lerpf(held_item_model.rotation.z, target_rot_z, delta * 10.0)
				held_item_model.rotation.y = lerpf(held_item_model.rotation.y, 0.0, delta * 8.0)
		else:
			# Flashlight, Hand-Crank Dynamo, or UV Blacklight aimed forward (tracks head pitch seamlessly with torso)
			var hold_bob := sin(walk_cycle if is_moving else (anim_timer * 1.6)) * (0.025 if is_moving else 0.01)
			var crank_blend_amt: float = 1.0 if is_cranking else clampf(crank_reach_blend, 0.0, 1.0)
			if (is_cranking or crank_blend_amt > 0.01) and is_held_crank:
				# Bring right arm towards chest center so the right-side crank is accessible to the left hand
				var tgt_rs_x: float = deg_to_rad(30.0) + pitch_clamped * 0.25
				var tgt_rs_y: float = deg_to_rad(14.0)
				var tgt_rs_z: float = deg_to_rad(-2.0)
				var tgt_re_x: float = deg_to_rad(80.0)
				var tgt_re_y: float = deg_to_rad(12.0)
				var tgt_rh_x: float = deg_to_rad(2.0)
				var tgt_rh_y: float = deg_to_rad(10.0)

				var base_rs_x: float = deg_to_rad(36.0) + pitch_clamped * 0.44 + hold_bob
				var base_re_x: float = deg_to_rad(68.0) + pitch_clamped * 0.24

				if right_shoulder:
					right_shoulder.rotation.x = lerpf(right_shoulder.rotation.x, lerpf(base_rs_x, tgt_rs_x, crank_blend_amt), delta * 12.0)
					right_shoulder.rotation.y = lerpf(right_shoulder.rotation.y, lerpf(0.0, tgt_rs_y, crank_blend_amt), delta * 12.0)
					right_shoulder.rotation.z = lerpf(right_shoulder.rotation.z, lerpf(0.0, tgt_rs_z, crank_blend_amt), delta * 12.0)
				if right_elbow:
					right_elbow.rotation.x = lerpf(right_elbow.rotation.x, lerpf(base_re_x, tgt_re_x, crank_blend_amt), delta * 12.0)
					right_elbow.rotation.y = lerpf(right_elbow.rotation.y, lerpf(0.0, tgt_re_y, crank_blend_amt), delta * 12.0)
				if right_hand:
					right_hand.rotation.x = lerpf(right_hand.rotation.x, lerpf(0.0, tgt_rh_x, crank_blend_amt), delta * 12.0)
					right_hand.rotation.y = lerpf(right_hand.rotation.y, lerpf(0.0, tgt_rh_y, crank_blend_amt), delta * 12.0)
			else:
				if right_shoulder:
					right_shoulder.rotation.x = lerpf(right_shoulder.rotation.x, deg_to_rad(36.0) + pitch_clamped * 0.44 + hold_bob, delta * 10.0)
					right_shoulder.rotation.y = lerpf(right_shoulder.rotation.y, 0.0, delta * 8.0)
					right_shoulder.rotation.z = lerpf(right_shoulder.rotation.z, 0.0, delta * 8.0)
				if right_elbow:
					right_elbow.rotation.x = lerpf(right_elbow.rotation.x, deg_to_rad(68.0) + pitch_clamped * 0.24, delta * 10.0)
					right_elbow.rotation.y = lerpf(right_elbow.rotation.y, 0.0, delta * 8.0)
				if right_hand:
					right_hand.rotation.x = lerpf(right_hand.rotation.x, 0.0, delta * 10.0)
					right_hand.rotation.y = lerpf(right_hand.rotation.y, 0.0, delta * 8.0)

		# LEFT ARM:
		var left_crank_blend: float = 1.0 if is_cranking else clampf(crank_reach_blend, 0.0, 1.0)
		if (is_cranking or left_crank_blend > 0.01) and is_held_crank:
			# Left arm reaches across chest to right side where the crank handle physically sits on the flashlight!
			var crank_phase := fmod(anim_timer * 24.0, TAU)
			var rot_wobble_x := (sin(crank_phase) * 0.18) if is_cranking else 0.0
			var rot_wobble_y := (cos(crank_phase) * 0.18) if is_cranking else 0.0

			var arm_swing_base := sin(walk_cycle) * (0.48 if is_sprinting else 0.32) if (is_moving and speed > 0.1) else (sin(anim_timer * 1.2) * 0.04)
			var base_ls_x: float = arm_swing_base
			var base_ls_y: float = 0.0
			var base_ls_z: float = deg_to_rad(-7.0) if (is_moving and speed > 0.1) else deg_to_rad(-8.0)
			var base_le_x: float = maxf(0.0, arm_swing_base) * 0.35 if (is_moving and speed > 0.1) else deg_to_rad(12.0)
			var base_le_y: float = 0.0
			var base_lh_x: float = 0.0
			var base_lh_y: float = 0.0
			var base_lh_z: float = 0.0

			var tgt_ls_x := deg_to_rad(30.0)
			var tgt_ls_y := deg_to_rad(-50.0)
			var tgt_ls_z := deg_to_rad(-16.0)
			var tgt_le_x := deg_to_rad(88.0)
			var tgt_le_y := deg_to_rad(14.0)
			var tgt_lh_x := deg_to_rad(-10.0) + rot_wobble_x
			var tgt_lh_y := deg_to_rad(16.0) + rot_wobble_y
			var tgt_lh_z := deg_to_rad(10.0)

			if left_shoulder:
				left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, lerpf(base_ls_x, tgt_ls_x, left_crank_blend), delta * 14.0)
				left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, lerpf(base_ls_y, tgt_ls_y, left_crank_blend), delta * 14.0)
				left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, lerpf(base_ls_z, tgt_ls_z, left_crank_blend), delta * 14.0)
			if left_elbow:
				left_elbow.rotation.x = lerpf(left_elbow.rotation.x, lerpf(base_le_x, tgt_le_x, left_crank_blend), delta * 14.0)
				left_elbow.rotation.y = lerpf(left_elbow.rotation.y, lerpf(base_le_y, tgt_le_y, left_crank_blend), delta * 14.0)
			if left_hand:
				left_hand.rotation.x = lerpf(left_hand.rotation.x, lerpf(base_lh_x, tgt_lh_x, left_crank_blend), delta * 14.0)
				left_hand.rotation.y = lerpf(left_hand.rotation.y, lerpf(base_lh_y, tgt_lh_y, left_crank_blend), delta * 14.0)
				left_hand.rotation.z = lerpf(left_hand.rotation.z, lerpf(base_lh_z, tgt_lh_z, left_crank_blend), delta * 14.0)
		else:
			# Free left arm: swings naturally during walking/running
			if is_moving and speed > 0.1:
				var arm_swing := sin(walk_cycle) * (0.48 if is_sprinting else 0.32)
				if left_shoulder:
					left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, arm_swing, delta * 10.0)
					left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, 0.0, delta * 8.0)
					left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, deg_to_rad(-7.0), delta * 8.0)
				if left_elbow:
					left_elbow.rotation.x = lerpf(left_elbow.rotation.x, maxf(0.0, arm_swing) * 0.35, delta * 8.0)
				if left_hand:
					left_hand.rotation.x = lerpf(left_hand.rotation.x, 0.0, delta * 8.0)
					left_hand.rotation.y = lerpf(left_hand.rotation.y, 0.0, delta * 8.0)
			else:
				if left_shoulder:
					left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, sin(anim_timer * 1.2) * 0.04, delta * 8.0)
					left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, 0.0, delta * 8.0)
					left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, deg_to_rad(-7.0), delta * 8.0)
				if left_elbow:
					left_elbow.rotation.x = lerpf(left_elbow.rotation.x, 0.0, delta * 8.0)
				if left_hand:
					left_hand.rotation.x = lerpf(left_hand.rotation.x, 0.0, delta * 8.0)
					left_hand.rotation.y = lerpf(left_hand.rotation.y, 0.0, delta * 8.0)

	else:
		# NO ITEM HELD: Both arms swing symmetrically
		if is_moving and speed > 0.1:
			var swing_amp := 0.50 if is_sprinting else 0.32
			var arm_sin := sin(walk_cycle) * swing_amp
			if left_shoulder:
				left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, arm_sin, delta * 10.0)
				left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, 0.0, delta * 8.0)
				left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, deg_to_rad(-7.0), delta * 8.0)
			if right_shoulder:
				right_shoulder.rotation.x = lerpf(right_shoulder.rotation.x, -arm_sin, delta * 10.0)
				right_shoulder.rotation.y = lerpf(right_shoulder.rotation.y, 0.0, delta * 8.0)
				right_shoulder.rotation.z = lerpf(right_shoulder.rotation.z, deg_to_rad(7.0), delta * 8.0)
			if left_elbow:
				left_elbow.rotation.x = lerpf(left_elbow.rotation.x, maxf(0.0, arm_sin) * 0.35, delta * 8.0)
			if right_elbow:
				right_elbow.rotation.x = lerpf(right_elbow.rotation.x, maxf(0.0, -arm_sin) * 0.35, delta * 8.0)
			if left_hand:
				left_hand.rotation.x = lerpf(left_hand.rotation.x, 0.0, delta * 8.0)
				left_hand.rotation.y = lerpf(left_hand.rotation.y, 0.0, delta * 8.0)
			if right_hand:
				right_hand.rotation.x = lerpf(right_hand.rotation.x, 0.0, delta * 8.0)
				right_hand.rotation.y = lerpf(right_hand.rotation.y, 0.0, delta * 8.0)
		else:
			# Idle arms
			var idle_sway := sin(anim_timer * 1.2) * 0.04
			if left_shoulder:
				left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, idle_sway, delta * 8.0)
				left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, 0.0, delta * 8.0)
				left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, deg_to_rad(-7.0), delta * 8.0)
			if right_shoulder:
				right_shoulder.rotation.x = lerpf(right_shoulder.rotation.x, -idle_sway, delta * 8.0)
				right_shoulder.rotation.y = lerpf(right_shoulder.rotation.y, 0.0, delta * 8.0)
				right_shoulder.rotation.z = lerpf(right_shoulder.rotation.z, deg_to_rad(7.0), delta * 8.0)
			if left_elbow:
				left_elbow.rotation.x = lerpf(left_elbow.rotation.x, 0.0, delta * 8.0)
			if right_elbow:
				right_elbow.rotation.x = lerpf(right_elbow.rotation.x, 0.0, delta * 8.0)
			if left_hand:
				left_hand.rotation.x = lerpf(left_hand.rotation.x, 0.0, delta * 8.0)
			if right_hand:
				right_hand.rotation.x = lerpf(right_hand.rotation.x, 0.0, delta * 8.0)

	var is_cranking_left: bool = is_crank_item and (is_cranking or crank_reach_blend > 0.01)
	if is_cranking_left:
		# Pull-Cord Chest Dynamo: left hand reaches straight up to LEFT chest strap and yanks down
		var lb: float = 1.0 if is_cranking else clampf(crank_reach_blend, 0.0, 1.0)
		var pc_l := fmod(anim_timer * 2.6, 1.0)
		var yank_l := (smoothstep(0.0, 0.42, pc_l) if pc_l < 0.42 else (1.0 - smoothstep(0.42, 1.0, pc_l))) if is_cranking else 0.0
		var tgt_ls_x := lerpf(deg_to_rad(42.0), deg_to_rad(14.0), yank_l)
		var tgt_ls_y := lerpf(deg_to_rad(-16.0), deg_to_rad(-6.0), yank_l)
		var tgt_ls_z := lerpf(deg_to_rad(-12.0), deg_to_rad(-6.0), yank_l)
		var tgt_le_x := lerpf(deg_to_rad(100.0), deg_to_rad(52.0), yank_l)
		if left_shoulder:
			left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, tgt_ls_x, lb * minf(1.0, delta * 16.0))
			left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, tgt_ls_y, lb * minf(1.0, delta * 16.0))
			left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, tgt_ls_z, lb * minf(1.0, delta * 16.0))
		if left_elbow:
			left_elbow.rotation.x = lerpf(left_elbow.rotation.x, tgt_le_x, lb * minf(1.0, delta * 16.0))
		if left_hand:
			left_hand.rotation.x = lerpf(left_hand.rotation.x, deg_to_rad(-12.0), lb * minf(1.0, delta * 16.0))
			left_hand.rotation.z = lerpf(left_hand.rotation.z, deg_to_rad(4.0), lb * minf(1.0, delta * 16.0))
	elif not is_cranking_left:
		if door_reach_blend > 0.01:
			var b := clampf(door_reach_blend, 0.0, 1.0)
			if left_shoulder:
				left_shoulder.rotation.x = lerpf(left_shoulder.rotation.x, deg_to_rad(54.0) + pitch_clamped * 0.35, b)
				left_shoulder.rotation.y = lerpf(left_shoulder.rotation.y, deg_to_rad(-16.0), b)
				left_shoulder.rotation.z = lerpf(left_shoulder.rotation.z, deg_to_rad(-4.0), b)
			if left_elbow:
				left_elbow.rotation.x = lerpf(left_elbow.rotation.x, deg_to_rad(30.0), b)
			if left_hand:
				left_hand.rotation.x = lerpf(left_hand.rotation.x, deg_to_rad(-8.0), b)
				left_hand.rotation.z = lerpf(left_hand.rotation.z, deg_to_rad(-18.0), b)
		elif left_hand:
			left_hand.rotation.z = lerpf(left_hand.rotation.z, 0.0, delta * 10.0)
	if _psx_rig:
		_psx_rig.sync_from_retro_joints(self)


func _build_psx_skeleton(is_aleysa: bool, is_amelya: bool, is_syazril: bool, is_syahirul: bool, is_custom: bool, p: Dictionary, height_mult: float, shoulder_hw: float, hip_hw: float, chest_w: float, chest_h: float, chest_d: float, limb_thickness: float, hair_mat: StandardMaterial3D, tudung_mat: StandardMaterial3D) -> void:
	# Lightweight invisible joint-pivot hierarchy driving ALL existing procedural animation math
	pelvis_node = Node3D.new()
	pelvis_node.name = "Pelvis"
	pelvis_node.position.y = base_pelvis_y
	add_child(pelvis_node)

	chest_node = Node3D.new()
	chest_node.name = "Chest"
	chest_node.position.y = 0.08 * height_mult
	pelvis_node.add_child(chest_node)

	neck_node = Node3D.new()
	neck_node.name = "Neck"
	neck_node.position.y = chest_h
	chest_node.add_child(neck_node)

	head_node = Node3D.new()
	head_node.name = "Head"
	head_node.position.y = 0.075 * height_mult
	neck_node.add_child(head_node)

	var arm_len := 0.26 * height_mult
	var forearm_len := 0.24 * height_mult

	left_shoulder = Node3D.new(); left_shoulder.position = Vector3(-shoulder_hw, chest_h * 0.90, 0.0); chest_node.add_child(left_shoulder)
	left_upper_arm = Node3D.new(); left_shoulder.add_child(left_upper_arm)
	left_elbow = Node3D.new(); left_elbow.position.y = -arm_len; left_upper_arm.add_child(left_elbow)
	left_forearm = Node3D.new(); left_elbow.add_child(left_forearm)
	left_hand = Node3D.new(); left_hand.position.y = -forearm_len; left_forearm.add_child(left_hand)

	right_shoulder = Node3D.new(); right_shoulder.position = Vector3(shoulder_hw, chest_h * 0.90, 0.0); chest_node.add_child(right_shoulder)
	right_upper_arm = Node3D.new(); right_shoulder.add_child(right_upper_arm)
	right_elbow = Node3D.new(); right_elbow.position.y = -arm_len; right_upper_arm.add_child(right_elbow)
	right_forearm = Node3D.new(); right_elbow.add_child(right_forearm)
	right_hand = Node3D.new(); right_hand.position.y = -forearm_len; right_forearm.add_child(right_hand)

	var thigh_len := 0.40 * height_mult
	var shin_len := 0.38 * height_mult

	left_hip = Node3D.new(); left_hip.position = Vector3(-hip_hw, -0.06, 0.0); pelvis_node.add_child(left_hip)
	left_thigh = Node3D.new(); left_hip.add_child(left_thigh)
	left_knee = Node3D.new(); left_knee.position.y = -thigh_len; left_thigh.add_child(left_knee)
	left_shin = Node3D.new(); left_knee.add_child(left_shin)
	left_foot = Node3D.new(); left_foot.position.y = -shin_len; left_shin.add_child(left_foot)

	right_hip = Node3D.new(); right_hip.position = Vector3(hip_hw, -0.06, 0.0); pelvis_node.add_child(right_hip)
	right_thigh = Node3D.new(); right_hip.add_child(right_thigh)
	right_knee = Node3D.new(); right_knee.position.y = -thigh_len; right_thigh.add_child(right_knee)
	right_shin = Node3D.new(); right_knee.add_child(right_shin)
	right_foot = Node3D.new(); right_foot.position.y = -shin_len; right_shin.add_child(right_foot)

	# Build real Mixamo PSX rig
	_psx_rig = PSX_RIG_SCRIPT.new()
	_psx_rig.name = "PsxCharacterRig"
	add_child(_psx_rig)
	if is_custom:
		_psx_rig.setup_custom(is_male, p, custom_avatar)
	else:
		var char_key := "syazril"
		if is_aleysa: char_key = "aleysa"
		elif is_amelya: char_key = "amelya"
		elif is_syahirul: char_key = "syahirul"
		_psx_rig.setup_story(char_key)

	# Mount held item right on the PSX Mixamo right hand BoneAttachment3D
	held_item_mount = Node3D.new()
	held_item_mount.name = "HeldItemMount"
	held_item_mount.position = Vector3(0.0, -0.045, -0.025)
	if _psx_rig.right_hand_anchor:
		_psx_rig.right_hand_anchor.add_child(held_item_mount)
	else:
		right_hand.add_child(held_item_mount)

	chest_light_mount = Node3D.new()
	chest_light_mount.name = "ChestLightMount"
	chest_light_mount.position = Vector3(-0.105, 0.135, -0.172) if is_male else Vector3(-0.085, 0.115, -0.142)
	if _psx_rig.chest_anchor:
		_psx_rig.chest_anchor.add_child(chest_light_mount)
	else:
		chest_node.add_child(chest_light_mount)

	# Attach ALL Custom Survivor cosmetics onto Mixamo BoneAttachment3Ds (save/restore joint refs!)
	if is_custom:
		var saved_chest := chest_node
		var saved_head := head_node
		var saved_lua := left_upper_arm
		var saved_rua := right_upper_arm
		var saved_lfa := left_forearm
		var saved_rfa := right_forearm
		var saved_lth := left_thigh
		var saved_rth := right_thigh
		var saved_lsh := left_shin
		var saved_rsh := right_shin
		var saved_lft := left_foot
		var saved_rft := right_foot

		if _psx_rig.chest_anchor: chest_node = _psx_rig.chest_anchor
		if _psx_rig.head_anchor: head_node = _psx_rig.head_anchor
		if _psx_rig.left_upper_arm_anchor: left_upper_arm = _psx_rig.left_upper_arm_anchor
		if _psx_rig.right_upper_arm_anchor: right_upper_arm = _psx_rig.right_upper_arm_anchor
		if _psx_rig.left_forearm_anchor: left_forearm = _psx_rig.left_forearm_anchor
		if _psx_rig.right_forearm_anchor: right_forearm = _psx_rig.right_forearm_anchor
		if _psx_rig.left_thigh_anchor: left_thigh = _psx_rig.left_thigh_anchor
		if _psx_rig.right_thigh_anchor: right_thigh = _psx_rig.right_thigh_anchor
		if _psx_rig.left_shin_anchor: left_shin = _psx_rig.left_shin_anchor
		if _psx_rig.right_shin_anchor: right_shin = _psx_rig.right_shin_anchor
		if _psx_rig.left_foot_anchor: left_foot = _psx_rig.left_foot_anchor
		if _psx_rig.right_foot_anchor: right_foot = _psx_rig.right_foot_anchor

		var shirt_mat := _make_mat(p.shirt)
		_build_custom_top_and_accessory(chest_w, chest_h, chest_d, shirt_mat, p)
		var head_scale: float = (1.03 if is_male else 0.96) * _psx_rig.head_scale_mult
		_build_custom_headwear(head_scale, hair_mat, tudung_mat)
		_build_custom_limb_details(height_mult, limb_thickness, arm_len, forearm_len, thigh_len, shin_len)

		chest_node = saved_chest
		head_node = saved_head
		left_upper_arm = saved_lua
		right_upper_arm = saved_rua
		left_forearm = saved_lfa
		right_forearm = saved_rfa
		left_thigh = saved_lth
		right_thigh = saved_rth
		left_shin = saved_lsh
		right_shin = saved_rsh
		left_foot = saved_lft
		right_foot = saved_rft

	# Relax arms out of A-pose immediately for static Lobby/Customize previews
	_psx_rig.sync_from_retro_joints(self)


func _update_laying_or_waking_pose(delta: float, wake_state: int, wake_progress: float) -> void:
	## Poses the 3rd-person skeleton laying flat on its back while in cutscene (`wake_state == 0`),
	## or rising smoothly through 4 grounded biomechanical stages (`wake_state == 1`, progress 0..1):
	## laying -> propping onto braced hands & bent knees -> deep forward crouch -> half-crouch -> standing.
	var p := 0.0 if wake_state == 0 else clampf(wake_progress, 0.0, 1.0)
	var breath := sin(anim_timer * 1.65) * 0.045
	var stir := sin(anim_timer * 0.85) * 0.075
	var hand_twitch := sin(anim_timer * 1.2 + 0.9) * 0.06
	var idle_weight := clampf(1.0 - p / 0.14, 0.0, 1.0)

	# 5 keyframes (t = 0.00, 0.24, 0.52, 0.76, 1.00) evaluated with C2 quintic smootherstep
	var k_times: Array[float] = [0.00, 0.24, 0.52, 0.76, 1.00]
	var k_pelvis_pos: Array[Vector3] = [
		Vector3(0.0, base_pelvis_y * 0.15 + absf(breath) * 0.12 * idle_weight, 0.08),
		Vector3(0.02, base_pelvis_y * 0.22, 0.06),
		Vector3(-0.02, base_pelvis_y * 0.55, -0.04),
		Vector3(0.01, base_pelvis_y * 0.81, 0.02),
		Vector3(0.0, base_pelvis_y, 0.0),
	]
	var k_pelvis_rot: Array[Vector3] = [
		Vector3(deg_to_rad(85.0), 0.0, 0.0),
		Vector3(deg_to_rad(54.0), deg_to_rad(10.0), deg_to_rad(-8.0)),
		Vector3(deg_to_rad(-6.0), deg_to_rad(-6.0), deg_to_rad(4.0)),
		Vector3(deg_to_rad(-4.0), deg_to_rad(-3.0), deg_to_rad(-2.0)),
		Vector3.ZERO,
	]
	var k_chest_rot: Array[Vector3] = [
		Vector3(deg_to_rad(-4.0) + breath * idle_weight, 0.0, 0.0),
		Vector3(deg_to_rad(-24.0), deg_to_rad(-6.0), deg_to_rad(6.0)),
		Vector3(deg_to_rad(-34.0), deg_to_rad(8.0), deg_to_rad(-3.0)),
		Vector3(deg_to_rad(-18.0), deg_to_rad(4.0), deg_to_rad(2.0)),
		Vector3.ZERO,
	]
	var k_neck_rot: Array[Vector3] = [
		Vector3(deg_to_rad(-14.0) + breath * 0.6 * idle_weight, deg_to_rad(8.0) + stir * idle_weight, 0.0),
		Vector3(deg_to_rad(-12.0), deg_to_rad(-6.0), 0.0),
		Vector3(deg_to_rad(14.0), deg_to_rad(-4.0), 0.0),
		Vector3(deg_to_rad(8.0), deg_to_rad(-2.0), 0.0),
		Vector3.ZERO,
	]
	var k_head_rot: Array[Vector3] = [
		Vector3(deg_to_rad(-10.0), deg_to_rad(10.0) + stir * 1.4 * idle_weight, deg_to_rad(12.0) + stir * 0.5 * idle_weight),
		Vector3(deg_to_rad(-14.0), deg_to_rad(8.0), deg_to_rad(6.0)),
		Vector3(deg_to_rad(16.0), 0.0, deg_to_rad(-2.0)),
		Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(1.0)),
		Vector3.ZERO,
	]
	var k_l_hip: Array[Vector3] = [
		Vector3(deg_to_rad(8.0), 0.0, deg_to_rad(-5.0)),
		Vector3(deg_to_rad(66.0), 0.0, deg_to_rad(-6.0)),
		Vector3(deg_to_rad(56.0), 0.0, deg_to_rad(-5.0)),
		Vector3(deg_to_rad(46.0), 0.0, deg_to_rad(-3.0)),
		Vector3.ZERO,
	]
	var k_r_hip: Array[Vector3] = [
		Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(5.0)),
		Vector3(deg_to_rad(82.0), 0.0, deg_to_rad(6.0)),
		Vector3(deg_to_rad(102.0), 0.0, deg_to_rad(5.0)),
		Vector3(deg_to_rad(52.0), 0.0, deg_to_rad(3.0)),
		Vector3.ZERO,
	]
	var k_l_knee: Array[float] = [deg_to_rad(-12.0), deg_to_rad(-90.0), deg_to_rad(-118.0), deg_to_rad(-76.0), 0.0]
	var k_r_knee: Array[float] = [deg_to_rad(-6.0), deg_to_rad(-116.0), deg_to_rad(-108.0), deg_to_rad(-82.0), 0.0]
	var k_l_foot: Array[float] = [deg_to_rad(14.0), deg_to_rad(-20.0), deg_to_rad(46.0), deg_to_rad(34.0), 0.0]
	var k_r_foot: Array[float] = [deg_to_rad(10.0), deg_to_rad(-20.0), deg_to_rad(12.0), deg_to_rad(34.0), 0.0]
	var k_l_sh: Array[Vector3] = [
		Vector3(deg_to_rad(-6.0) + hand_twitch * idle_weight, 0.0, deg_to_rad(-22.0)),
		Vector3(deg_to_rad(-36.0), deg_to_rad(-8.0), deg_to_rad(-18.0)),
		Vector3(deg_to_rad(42.0), deg_to_rad(-8.0), deg_to_rad(-6.0)),
		Vector3(deg_to_rad(16.0), deg_to_rad(-4.0), deg_to_rad(-12.0)),
		Vector3(0.0, 0.0, deg_to_rad(-7.0)),
	]
	var k_r_sh: Array[Vector3] = [
		Vector3(deg_to_rad(4.0) - hand_twitch * idle_weight, 0.0, deg_to_rad(20.0)),
		Vector3(deg_to_rad(-42.0), deg_to_rad(8.0), deg_to_rad(22.0)),
		Vector3(deg_to_rad(38.0), deg_to_rad(18.0), deg_to_rad(10.0)),
		Vector3(deg_to_rad(24.0), deg_to_rad(10.0), deg_to_rad(8.0)),
		Vector3(0.0, 0.0, deg_to_rad(7.0)),
	]
	var k_l_el: Array[float] = [deg_to_rad(16.0) + hand_twitch * 0.8 * idle_weight, deg_to_rad(12.0), deg_to_rad(8.0), deg_to_rad(24.0), 0.0]
	var k_r_el: Array[float] = [deg_to_rad(24.0) - hand_twitch * 0.8 * idle_weight, deg_to_rad(18.0), deg_to_rad(46.0), deg_to_rad(38.0), 0.0]

	var seg := 0
	for i in range(k_times.size() - 1):
		if p >= k_times[i]:
			seg = i
	var u := clampf((p - k_times[seg]) / maxf(k_times[seg + 1] - k_times[seg], 0.0001), 0.0, 1.0)
	var s := u * u * u * (u * (u * 6.0 - 15.0) + 10.0)

	var pelvis_pos: Vector3 = k_pelvis_pos[seg].lerp(k_pelvis_pos[seg + 1], s)
	var pelvis_rot: Vector3 = k_pelvis_rot[seg].lerp(k_pelvis_rot[seg + 1], s)
	var chest_rot: Vector3 = k_chest_rot[seg].lerp(k_chest_rot[seg + 1], s)
	var neck_rot: Vector3 = k_neck_rot[seg].lerp(k_neck_rot[seg + 1], s)
	var head_rot: Vector3 = k_head_rot[seg].lerp(k_head_rot[seg + 1], s)
	var l_hip_rot: Vector3 = k_l_hip[seg].lerp(k_l_hip[seg + 1], s)
	var r_hip_rot: Vector3 = k_r_hip[seg].lerp(k_r_hip[seg + 1], s)
	var l_knee_x: float = lerpf(k_l_knee[seg], k_l_knee[seg + 1], s)
	var r_knee_x: float = lerpf(k_r_knee[seg], k_r_knee[seg + 1], s)
	var l_foot_x: float = lerpf(k_l_foot[seg], k_l_foot[seg + 1], s)
	var r_foot_x: float = lerpf(k_r_foot[seg], k_r_foot[seg + 1], s)
	var l_sh_rot: Vector3 = k_l_sh[seg].lerp(k_l_sh[seg + 1], s)
	var r_sh_rot: Vector3 = k_r_sh[seg].lerp(k_r_sh[seg + 1], s)
	var l_el_x: float = lerpf(k_l_el[seg], k_l_el[seg + 1], s)
	var r_el_x: float = lerpf(k_r_el[seg], k_r_el[seg + 1], s)

	var blend := 1.0 if wake_state == 0 else (1.0 - exp(-delta * 16.0))
	if pelvis_node:
		pelvis_node.position = pelvis_node.position.lerp(pelvis_pos, blend)
		pelvis_node.rotation = pelvis_node.rotation.lerp(pelvis_rot, blend)
	if chest_node:
		chest_node.rotation = chest_node.rotation.lerp(chest_rot, blend)
		chest_node.scale = Vector3(1.0 + breath * 0.5 * idle_weight, 1.0, 1.0 + breath * 0.5 * idle_weight)
	if neck_node:
		neck_node.rotation = neck_node.rotation.lerp(neck_rot, blend)
	if head_node:
		head_node.rotation = head_node.rotation.lerp(head_rot, blend)
	if left_hip: left_hip.rotation = left_hip.rotation.lerp(l_hip_rot, blend)
	if right_hip: right_hip.rotation = right_hip.rotation.lerp(r_hip_rot, blend)
	if left_knee: left_knee.rotation.x = lerpf(left_knee.rotation.x, l_knee_x, blend)
	if right_knee: right_knee.rotation.x = lerpf(right_knee.rotation.x, r_knee_x, blend)
	if left_foot: left_foot.rotation.x = lerpf(left_foot.rotation.x, l_foot_x, blend)
	if right_foot: right_foot.rotation.x = lerpf(right_foot.rotation.x, r_foot_x, blend)
	if left_shoulder: left_shoulder.rotation = left_shoulder.rotation.lerp(l_sh_rot, blend)
	if right_shoulder: right_shoulder.rotation = right_shoulder.rotation.lerp(r_sh_rot, blend)
	if left_elbow: left_elbow.rotation.x = lerpf(left_elbow.rotation.x, l_el_x, blend)
	if right_elbow: right_elbow.rotation.x = lerpf(right_elbow.rotation.x, r_el_x, blend)
	if left_hand: left_hand.rotation = left_hand.rotation.lerp(Vector3.ZERO, blend)
	if right_hand: right_hand.rotation = right_hand.rotation.lerp(Vector3.ZERO, blend)


func _ensure_lockpick_tools() -> void:
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.76, 0.78, 0.82)
	steel_mat.metallic = 0.72
	steel_mat.roughness = 0.32
	var handle_mat := StandardMaterial3D.new()
	handle_mat.albedo_color = Color(0.14, 0.14, 0.16)
	handle_mat.roughness = 0.75

	var target_r: Node3D = _psx_rig.right_hand_anchor if (_psx_rig and _psx_rig.right_hand_anchor) else right_hand
	var target_l: Node3D = _psx_rig.left_hand_anchor if (_psx_rig and _psx_rig.left_hand_anchor) else left_hand
	if _lockpick_tool_r == null and target_r and is_instance_valid(target_r):
		_lockpick_tool_r = Node3D.new()
		_lockpick_tool_r.name = "LockpickToolRight"
		_lockpick_tool_r.position = Vector3(0.0, -0.055, -0.018)
		var grip := _create_box(Vector3(0.012, 0.048, 0.012), handle_mat, Vector3(0.0, -0.020, 0.0))
		var pick_rod := _create_box(Vector3(0.005, 0.082, 0.005), steel_mat, Vector3(0.0, -0.080, 0.0))
		var pick_tip := _create_box(Vector3(0.005, 0.012, 0.012), steel_mat, Vector3(0.0, -0.120, -0.004))
		_lockpick_tool_r.add_child(grip)
		_lockpick_tool_r.add_child(pick_rod)
		_lockpick_tool_r.add_child(pick_tip)
		_lockpick_tool_r.visible = false
		target_r.add_child(_lockpick_tool_r)

	if _lockpick_tool_l == null and target_l and is_instance_valid(target_l):
		_lockpick_tool_l = Node3D.new()
		_lockpick_tool_l.name = "LockpickToolLeft"
		_lockpick_tool_l.position = Vector3(0.0, -0.055, -0.018)
		var wrench_arm := _create_box(Vector3(0.010, 0.068, 0.008), steel_mat, Vector3(0.0, -0.036, 0.0))
		var wrench_tip := _create_box(Vector3(0.007, 0.036, 0.007), steel_mat, Vector3(0.010, -0.082, 0.0))
		wrench_tip.rotation_degrees.z = -18.0
		_lockpick_tool_l.add_child(wrench_arm)
		_lockpick_tool_l.add_child(wrench_tip)
		_lockpick_tool_l.visible = false
		target_l.add_child(_lockpick_tool_l)


func _update_lockpicking_pose(delta: float) -> void:
	var t := anim_timer
	var b := clampf(delta * 10.0, 0.0, 1.0)

	# Deep focused crouch facing forward (-Z) toward the brass padlock (~0.96m height)
	if pelvis_node:
		pelvis_node.position = pelvis_node.position.lerp(Vector3(0.0, base_pelvis_y - 0.34, 0.08), b)
		pelvis_node.rotation = pelvis_node.rotation.lerp(Vector3(deg_to_rad(-6.0), 0.0, 0.0), b)
	if chest_node:
		var chest_tgt := Vector3(deg_to_rad(-22.0) + sin(t * 2.8) * 0.025, sin(t * 4.2) * 0.02, 0.0)
		chest_node.rotation = chest_node.rotation.lerp(chest_tgt, b)
		chest_node.scale = Vector3.ONE
	if neck_node:
		neck_node.rotation = neck_node.rotation.lerp(Vector3(deg_to_rad(-6.0), 0.0, 0.0), b)
	if head_node:
		var head_tgt := Vector3(deg_to_rad(-12.0), sin(t * 1.7) * 0.04, sin(t * 2.1) * 0.05)
		head_node.rotation = head_node.rotation.lerp(head_tgt, b)

	# Asymmetric kneeling / deep squat stance
	if left_hip:
		left_hip.rotation = left_hip.rotation.lerp(Vector3(deg_to_rad(52.0), 0.0, deg_to_rad(-3.0)), b)
	if right_hip:
		right_hip.rotation = right_hip.rotation.lerp(Vector3(deg_to_rad(44.0), 0.0, deg_to_rad(3.0)), b)
	if left_knee:
		left_knee.rotation.x = lerpf(left_knee.rotation.x, deg_to_rad(-92.0), b)
	if right_knee:
		right_knee.rotation.x = lerpf(right_knee.rotation.x, deg_to_rad(-84.0), b)
	if left_foot:
		left_foot.rotation.x = lerpf(left_foot.rotation.x, deg_to_rad(40.0), b)
	if right_foot:
		right_foot.rotation.x = lerpf(right_foot.rotation.x, deg_to_rad(40.0), b)

	# Left arm holds tension wrench steady inside padlock keyway
	if left_shoulder:
		var ls_tgt := Vector3(deg_to_rad(46.0) + sin(t * 2.6) * 0.025, deg_to_rad(-24.0), deg_to_rad(-8.0))
		left_shoulder.rotation = left_shoulder.rotation.lerp(ls_tgt, b)
	if left_elbow:
		var le_tgt := Vector3(deg_to_rad(68.0) + sin(t * 3.1) * 0.03, deg_to_rad(10.0), 0.0)
		left_elbow.rotation = left_elbow.rotation.lerp(le_tgt, b)
	if left_hand:
		var lh_tgt := Vector3(deg_to_rad(-8.0), deg_to_rad(10.0), deg_to_rad(12.0) + sin(t * 3.4) * 0.09)
		left_hand.rotation = left_hand.rotation.lerp(lh_tgt, b)

	# Right arm actively probes and rakes lock pins toward the center padlock
	var pick_jab: float = sin(t * 11.0) * 0.075 + sin(t * 4.6) * 0.045
	var pick_twist: float = cos(t * 8.8) * 0.16
	if right_shoulder:
		var rs_tgt := Vector3(deg_to_rad(48.0) + pick_jab * 0.60, deg_to_rad(25.0) + sin(t * 3.8) * 0.035, deg_to_rad(8.0))
		right_shoulder.rotation = right_shoulder.rotation.lerp(rs_tgt, b)
	if right_elbow:
		var re_tgt := Vector3(deg_to_rad(70.0) + pick_jab * 1.15, deg_to_rad(-10.0), 0.0)
		right_elbow.rotation = right_elbow.rotation.lerp(re_tgt, b)
	if right_hand:
		var rh_tgt := Vector3(deg_to_rad(-10.0) + pick_jab * 1.4, deg_to_rad(-10.0), deg_to_rad(-10.0) + pick_twist)
		right_hand.rotation = right_hand.rotation.lerp(rh_tgt, b)


func _update_hiding_pose(delta: float, hide_mode: int, head_pitch: float) -> void:
	var b := clampf(delta * 10.0, 0.0, 1.0)
	var breath := sin(anim_timer * 2.1) * 0.015
	var pitch_clamped := clampf(head_pitch, deg_to_rad(-28.0), deg_to_rad(28.0))

	if hide_mode == 2 or hide_mode == 3:
		# Prone lying flat under raised bed facing outward (-Z)
		if pelvis_node:
			pelvis_node.position = pelvis_node.position.lerp(Vector3(0.0, 0.14 + absf(breath) * 0.12, 0.22), b)
			pelvis_node.rotation = pelvis_node.rotation.lerp(Vector3(deg_to_rad(-85.0), 0.0, 0.0), b)
		if chest_node:
			chest_node.rotation = chest_node.rotation.lerp(Vector3(deg_to_rad(10.0) + breath, 0.0, 0.0), b)
			chest_node.scale = Vector3.ONE
		if neck_node:
			neck_node.rotation = neck_node.rotation.lerp(Vector3(deg_to_rad(32.0), 0.0, 0.0), b)
		if head_node:
			head_node.rotation = head_node.rotation.lerp(Vector3(deg_to_rad(42.0) + pitch_clamped * 0.55, 0.0, 0.0), b)
		if left_hip:
			left_hip.rotation = left_hip.rotation.lerp(Vector3(deg_to_rad(-4.0), 0.0, deg_to_rad(-3.0)), b)
		if right_hip:
			right_hip.rotation = right_hip.rotation.lerp(Vector3(deg_to_rad(-4.0), 0.0, deg_to_rad(3.0)), b)
		if left_knee:
			left_knee.rotation.x = lerpf(left_knee.rotation.x, deg_to_rad(-8.0), b)
		if right_knee:
			right_knee.rotation.x = lerpf(right_knee.rotation.x, deg_to_rad(-10.0), b)
		if left_foot:
			left_foot.rotation.x = lerpf(left_foot.rotation.x, deg_to_rad(28.0), b)
		if right_foot:
			right_foot.rotation.x = lerpf(right_foot.rotation.x, deg_to_rad(28.0), b)
		if left_shoulder:
			left_shoulder.rotation = left_shoulder.rotation.lerp(Vector3(deg_to_rad(52.0), deg_to_rad(-18.0), deg_to_rad(-10.0)), b)
		if right_shoulder:
			right_shoulder.rotation = right_shoulder.rotation.lerp(Vector3(deg_to_rad(52.0), deg_to_rad(18.0), deg_to_rad(10.0)), b)
		if left_elbow:
			left_elbow.rotation = left_elbow.rotation.lerp(Vector3(deg_to_rad(72.0), 0.0, 0.0), b)
		if right_elbow:
			right_elbow.rotation = right_elbow.rotation.lerp(Vector3(deg_to_rad(72.0), 0.0, 0.0), b)
		if left_hand:
			left_hand.rotation = left_hand.rotation.lerp(Vector3.ZERO, b)
		if right_hand:
			right_hand.rotation = right_hand.rotation.lerp(Vector3.ZERO, b)
	else:
		# Compact tucked standing hunch inside wardrobe
		if pelvis_node:
			pelvis_node.position = pelvis_node.position.lerp(Vector3(0.0, base_pelvis_y - 0.06, 0.0), b)
			pelvis_node.rotation = pelvis_node.rotation.lerp(Vector3(deg_to_rad(-3.0), 0.0, 0.0), b)
		if chest_node:
			chest_node.rotation = chest_node.rotation.lerp(Vector3(deg_to_rad(-6.0) + breath, 0.0, 0.0), b)
			chest_node.scale = Vector3.ONE
		if neck_node:
			neck_node.rotation = neck_node.rotation.lerp(Vector3(pitch_clamped * 0.35, 0.0, 0.0), b)
		if head_node:
			head_node.rotation = head_node.rotation.lerp(Vector3(pitch_clamped * 0.65, 0.0, 0.0), b)
		if left_hip:
			left_hip.rotation = left_hip.rotation.lerp(Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(-2.0)), b)
		if right_hip:
			right_hip.rotation = right_hip.rotation.lerp(Vector3(deg_to_rad(14.0), 0.0, deg_to_rad(2.0)), b)
		if left_knee:
			left_knee.rotation.x = lerpf(left_knee.rotation.x, deg_to_rad(-22.0), b)
		if right_knee:
			right_knee.rotation.x = lerpf(right_knee.rotation.x, deg_to_rad(-22.0), b)
		if left_foot:
			left_foot.rotation.x = lerpf(left_foot.rotation.x, deg_to_rad(10.0), b)
		if right_foot:
			right_foot.rotation.x = lerpf(right_foot.rotation.x, deg_to_rad(10.0), b)
		if left_shoulder:
			left_shoulder.rotation = left_shoulder.rotation.lerp(Vector3(deg_to_rad(24.0), deg_to_rad(-16.0), deg_to_rad(-4.0)), b)
		if right_shoulder:
			right_shoulder.rotation = right_shoulder.rotation.lerp(Vector3(deg_to_rad(24.0), deg_to_rad(16.0), deg_to_rad(4.0)), b)
		if left_elbow:
			left_elbow.rotation = left_elbow.rotation.lerp(Vector3(deg_to_rad(72.0), 0.0, 0.0), b)
		if right_elbow:
			right_elbow.rotation = right_elbow.rotation.lerp(Vector3(deg_to_rad(72.0), 0.0, 0.0), b)
		if left_hand:
			left_hand.rotation = left_hand.rotation.lerp(Vector3.ZERO, b)
		if right_hand:
			right_hand.rotation = right_hand.rotation.lerp(Vector3.ZERO, b)


func set_first_person(first_person: bool) -> void:
	# Completely remove player's own 3rd-person body in 1st person view (zero camera clipping, zero visual clutter)
	visible = not first_person


func set_visual_layer_mask(mask: int) -> void:
	_visual_layer_mask = mask
	_apply_visual_layer_recursive(self, mask)


func _apply_visual_layer_recursive(node: Node, mask: int) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).layers = mask
	for ch in node.get_children():
		_apply_visual_layer_recursive(ch, mask)


func set_head_visible(vis: bool) -> void:
	if _psx_rig:
		_psx_rig.set_head_visible(vis)
	if neck_node and is_instance_valid(neck_node):
		neck_node.visible = vis
	if head_node and is_instance_valid(head_node):
		head_node.visible = vis


func apply_seated_pose(is_driver: bool, steering_rad: float, head_yaw: float, head_pitch: float, delta: float, anim_t: float) -> void:
	anim_timer = anim_t
	if held_item_model and is_instance_valid(held_item_model):
		held_item_model.visible = false

	var blend: float = 1.0 if delta <= 0.0 else minf(delta * 7.5, 1.0)
	var breath: float = sin(anim_t * 2.0) * 0.015
	var torso_yaw: float = head_yaw * (0.14 if is_driver else 0.28)
	var neck_yaw: float = head_yaw * 0.34
	var head_sub_yaw: float = head_yaw * 0.52

	if pelvis_node:
		pelvis_node.position = pelvis_node.position.lerp(Vector3(0.0, 0.44, 0.04), blend)
		pelvis_node.rotation = pelvis_node.rotation.lerp(Vector3(deg_to_rad(-6.0), 0.0, 0.0), blend)
	if chest_node:
		chest_node.rotation = chest_node.rotation.lerp(Vector3(deg_to_rad(8.0) + breath, torso_yaw, 0.0), blend)
		chest_node.scale = Vector3.ONE
	if neck_node:
		neck_node.rotation = neck_node.rotation.lerp(Vector3(head_pitch * 0.35, neck_yaw, 0.0), blend)
	if head_node:
		head_node.rotation = head_node.rotation.lerp(Vector3(head_pitch * 0.65, head_sub_yaw, 0.0), blend)

	if left_hip:
		left_hip.rotation = left_hip.rotation.lerp(Vector3(deg_to_rad(84.0), 0.0, deg_to_rad(-4.0)), blend)
	if right_hip:
		right_hip.rotation = right_hip.rotation.lerp(Vector3(deg_to_rad(84.0), 0.0, deg_to_rad(4.0)), blend)
	if left_knee:
		left_knee.rotation.x = lerpf(left_knee.rotation.x, deg_to_rad(-86.0), blend)
	if right_knee:
		right_knee.rotation.x = lerpf(right_knee.rotation.x, deg_to_rad(-86.0), blend)
	if left_foot:
		left_foot.rotation.x = lerpf(left_foot.rotation.x, deg_to_rad(8.0), blend)
	if right_foot:
		right_foot.rotation.x = lerpf(right_foot.rotation.x, deg_to_rad(8.0), blend)

	if is_driver:
		var l_sh := Vector3(deg_to_rad(62.0) + steering_rad * 0.35, deg_to_rad(-12.0), deg_to_rad(-10.0))
		var r_sh := Vector3(deg_to_rad(62.0) - steering_rad * 0.35, deg_to_rad(12.0), deg_to_rad(10.0))
		if left_shoulder:
			left_shoulder.rotation = left_shoulder.rotation.lerp(l_sh, blend)
		if right_shoulder:
			right_shoulder.rotation = right_shoulder.rotation.lerp(r_sh, blend)
		if left_elbow:
			left_elbow.rotation = left_elbow.rotation.lerp(Vector3(deg_to_rad(30.0), 0.0, 0.0), blend)
		if right_elbow:
			right_elbow.rotation = right_elbow.rotation.lerp(Vector3(deg_to_rad(30.0), 0.0, 0.0), blend)
		if left_hand:
			left_hand.rotation = left_hand.rotation.lerp(Vector3.ZERO, blend)
		if right_hand:
			right_hand.rotation = right_hand.rotation.lerp(Vector3.ZERO, blend)
	if _psx_rig:
		_psx_rig.sync_from_retro_joints(self)
	else:
		if left_shoulder:
			left_shoulder.rotation = left_shoulder.rotation.lerp(Vector3(deg_to_rad(28.0), 0.0, deg_to_rad(-10.0)), blend)
		if right_shoulder:
			right_shoulder.rotation = right_shoulder.rotation.lerp(Vector3(deg_to_rad(28.0), 0.0, deg_to_rad(10.0)), blend)
		if left_elbow:
			left_elbow.rotation = left_elbow.rotation.lerp(Vector3(deg_to_rad(56.0), 0.0, 0.0), blend)
		if right_elbow:
			right_elbow.rotation = right_elbow.rotation.lerp(Vector3(deg_to_rad(56.0), 0.0, 0.0), blend)
		if left_hand:
			left_hand.rotation = left_hand.rotation.lerp(Vector3.ZERO, blend)
		if right_hand:
			right_hand.rotation = right_hand.rotation.lerp(Vector3.ZERO, blend)
	if _psx_rig:
		_psx_rig.sync_from_retro_joints(self)


func apply_cutscene_look_and_gesture(head_yaw: float, head_pitch: float, chest_yaw: float, point_weight: float = 0.0, _delta: float = 0.016) -> void:
	var clamped_yaw := clampf(head_yaw, deg_to_rad(-82.0), deg_to_rad(82.0))
	var clamped_chest := clampf(chest_yaw, deg_to_rad(-28.0), deg_to_rad(28.0))
	var remaining_yaw := clamped_yaw - clamped_chest
	if chest_node:
		chest_node.rotation.y = clamped_chest
	if neck_node:
		neck_node.rotation.y = remaining_yaw * 0.42
		neck_node.rotation.x = head_pitch * 0.35
	if head_node:
		head_node.rotation.y = remaining_yaw * 0.58
		head_node.rotation.x = head_pitch * 0.65

	var pw := clampf(point_weight, 0.0, 1.0)
	if pw > 0.001:
		if right_shoulder:
			right_shoulder.rotation = right_shoulder.rotation.lerp(Vector3(deg_to_rad(54.0), deg_to_rad(-8.0), deg_to_rad(6.0)), pw)
		if right_elbow:
			right_elbow.rotation = right_elbow.rotation.lerp(Vector3(deg_to_rad(16.0), 0.0, 0.0), pw)
	if _psx_rig:
		_psx_rig.sync_from_retro_joints(self)


func set_paranoid_outline(enabled: bool, pulse_t: float = 0.0) -> void:
	if not _paranoid_outline_built:
		_paranoid_outline_built = true
		var sh := Shader.new()
		sh.code = """shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_front, blend_mix;
uniform vec4 rim_color : source_color = vec4(1.0, 0.34, 0.06, 0.92);
uniform float pulse = 0.5;
void vertex() {
	VERTEX += NORMAL * 0.014;
}
void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.9);
	float edge = smoothstep(0.16, 0.82, fresnel);
	ALBEDO = rim_color.rgb * (1.25 + 0.35 * pulse);
	ALPHA = edge * rim_color.a * (0.65 + 0.35 * pulse);
}
"""
		_paranoid_aura_mat = ShaderMaterial.new()
		_paranoid_aura_mat.shader = sh
		if _psx_rig:
			_paranoid_outline_meshes.append_array(_psx_rig.build_outline_meshes(_paranoid_aura_mat))
		else:
			_build_skeleton_outline_recursive(self)

	for om in _paranoid_outline_meshes:
		if is_instance_valid(om):
			var par := om.get_parent()
			om.visible = enabled and (par == null or not (par is Node3D) or (par as Node3D).visible)
	if enabled and _paranoid_aura_mat:
		var p := 0.5 + 0.5 * sin(pulse_t * 5.0)
		_paranoid_aura_mat.set_shader_parameter("pulse", p)
		_paranoid_aura_mat.set_shader_parameter("rim_color", Color(1.0, lerpf(0.22, 0.46, p), 0.05, 0.90))


func _build_skeleton_outline_recursive(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and not child.name.begins_with("SkeletonOutline_"):
			var src := child as MeshInstance3D
			if src.mesh != null and src != held_item_model and (held_item_mount == null or not held_item_mount.is_ancestor_of(src)):
				var om := MeshInstance3D.new()
				om.name = "SkeletonOutline_" + src.name
				om.mesh = src.mesh
				om.position = src.position
				om.rotation = src.rotation
				om.scale = src.scale * Vector3(1.16, 1.06, 1.16)
				om.material_override = _paranoid_aura_mat
				om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				om.visible = false
				node.add_child(om)
				_paranoid_outline_meshes.append(om)
		_build_skeleton_outline_recursive(child)


func _update_unconscious_pose(delta: float) -> void:
	## Completely still unconscious body laying flat on the floor.
	var blend := minf(delta * 10.0, 1.0)
	if pelvis_node:
		pelvis_node.position = pelvis_node.position.lerp(Vector3(0.0, 0.14, 0.0), blend)
		pelvis_node.rotation = pelvis_node.rotation.lerp(Vector3(deg_to_rad(88.0), 0.0, 0.0), blend)
	if chest_node:
		chest_node.rotation = chest_node.rotation.lerp(Vector3(deg_to_rad(-3.0), 0.0, 0.0), blend)
		chest_node.scale = Vector3.ONE
	if neck_node:
		neck_node.rotation = neck_node.rotation.lerp(Vector3(deg_to_rad(-10.0), deg_to_rad(14.0), 0.0), blend)
	if head_node:
		head_node.rotation = head_node.rotation.lerp(Vector3(deg_to_rad(-8.0), deg_to_rad(18.0), deg_to_rad(16.0)), blend)
	if left_hip: left_hip.rotation = left_hip.rotation.lerp(Vector3(deg_to_rad(6.0), 0.0, deg_to_rad(-6.0)), blend)
	if right_hip: right_hip.rotation = right_hip.rotation.lerp(Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(7.0)), blend)
	if left_knee: left_knee.rotation.x = lerpf(left_knee.rotation.x, deg_to_rad(-10.0), blend)
	if right_knee: right_knee.rotation.x = lerpf(right_knee.rotation.x, deg_to_rad(-6.0), blend)
	if left_foot: left_foot.rotation.x = lerpf(left_foot.rotation.x, deg_to_rad(12.0), blend)
	if right_foot: right_foot.rotation.x = lerpf(right_foot.rotation.x, deg_to_rad(10.0), blend)
	if left_shoulder: left_shoulder.rotation = left_shoulder.rotation.lerp(Vector3(deg_to_rad(-4.0), 0.0, deg_to_rad(-26.0)), blend)
	if right_shoulder: right_shoulder.rotation = right_shoulder.rotation.lerp(Vector3(deg_to_rad(4.0), 0.0, deg_to_rad(24.0)), blend)
	if left_elbow: left_elbow.rotation = left_elbow.rotation.lerp(Vector3(deg_to_rad(12.0), 0.0, 0.0), blend)
	if right_elbow: right_elbow.rotation = right_elbow.rotation.lerp(Vector3(deg_to_rad(18.0), 0.0, 0.0), blend)
	if left_hand: left_hand.rotation = left_hand.rotation.lerp(Vector3.ZERO, blend)
	if right_hand: right_hand.rotation = right_hand.rotation.lerp(Vector3.ZERO, blend)


func _update_paranoid_pose(delta: float) -> void:
	## Frozen in place, hunched/kneeling in terror, both hands raised over face & eyes, violently shaking.
	var shake_fast := sin(anim_timer * 34.0) * 0.065
	var shake_mid := cos(anim_timer * 23.0 + 0.7) * 0.055
	var shake_head := sin(anim_timer * 28.0) * 0.14
	var breath_panic := sin(anim_timer * 11.0) * 0.04
	var blend := minf(delta * 16.0, 1.0)

	var pelvis_pos := Vector3(shake_fast * 0.18, base_pelvis_y - 0.30, 0.0)
	var pelvis_rot := Vector3(deg_to_rad(-8.0), shake_mid * 0.5, shake_fast * 0.4)
	var chest_rot := Vector3(deg_to_rad(-22.0) + breath_panic, shake_fast * 0.6, shake_mid * 0.6)
	var neck_rot := Vector3(deg_to_rad(-12.0), shake_head * 0.5, shake_mid * 0.4)
	var head_rot := Vector3(deg_to_rad(-16.0) + shake_fast * 0.5, shake_head, shake_mid * 0.6)

	var l_hip_rot := Vector3(deg_to_rad(56.0), 0.0, deg_to_rad(-5.0))
	var r_hip_rot := Vector3(deg_to_rad(52.0), 0.0, deg_to_rad(5.0))
	var l_knee_x := deg_to_rad(-95.0)
	var r_knee_x := deg_to_rad(-90.0)
	var l_foot_x := deg_to_rad(38.0)
	var r_foot_x := deg_to_rad(36.0)

	# Both arms raised up and inward so hands cover face/eyes
	var l_sh_rot := Vector3(deg_to_rad(88.0) + shake_fast, deg_to_rad(-18.0), deg_to_rad(14.0) + shake_mid)
	var r_sh_rot := Vector3(deg_to_rad(88.0) - shake_fast, deg_to_rad(18.0), deg_to_rad(-14.0) - shake_mid)
	var l_el_rot := Vector3(deg_to_rad(98.0) + shake_mid, deg_to_rad(-12.0), 0.0)
	var r_el_rot := Vector3(deg_to_rad(98.0) - shake_mid, deg_to_rad(12.0), 0.0)
	var l_hand_rot := Vector3(deg_to_rad(16.0), deg_to_rad(-10.0), 0.0)
	var r_hand_rot := Vector3(deg_to_rad(16.0), deg_to_rad(10.0), 0.0)

	if pelvis_node:
		pelvis_node.position = pelvis_node.position.lerp(pelvis_pos, blend)
		pelvis_node.rotation = pelvis_node.rotation.lerp(pelvis_rot, blend)
	if chest_node:
		chest_node.rotation = chest_node.rotation.lerp(chest_rot, blend)
		chest_node.scale = Vector3(1.0 + absf(breath_panic) * 0.6, 1.0, 1.0 + absf(breath_panic) * 0.6)
	if neck_node:
		neck_node.rotation = neck_node.rotation.lerp(neck_rot, blend)
	if head_node:
		head_node.rotation = head_node.rotation.lerp(head_rot, blend)
	if left_hip: left_hip.rotation = left_hip.rotation.lerp(l_hip_rot, blend)
	if right_hip: right_hip.rotation = right_hip.rotation.lerp(r_hip_rot, blend)
	if left_knee: left_knee.rotation.x = lerpf(left_knee.rotation.x, l_knee_x, blend)
	if right_knee: right_knee.rotation.x = lerpf(right_knee.rotation.x, r_knee_x, blend)
	if left_foot: left_foot.rotation.x = lerpf(left_foot.rotation.x, l_foot_x, blend)
	if right_foot: right_foot.rotation.x = lerpf(right_foot.rotation.x, r_foot_x, blend)
	if left_shoulder: left_shoulder.rotation = left_shoulder.rotation.lerp(l_sh_rot, blend)
	if right_shoulder: right_shoulder.rotation = right_shoulder.rotation.lerp(r_sh_rot, blend)
	if left_elbow: left_elbow.rotation = left_elbow.rotation.lerp(l_el_rot, blend)
	if right_elbow: right_elbow.rotation = right_elbow.rotation.lerp(r_el_rot, blend)
	if left_hand: left_hand.rotation = left_hand.rotation.lerp(l_hand_rot, blend)
	if right_hand: right_hand.rotation = right_hand.rotation.lerp(r_hand_rot, blend)


func _get_custom_palette() -> Dictionary:
	var skin_idx: int = clampi(int(custom_avatar.get("skin", 1)), 0, CUSTOM_SKIN_TONES.size() - 1)
	var fallback_skin := CUSTOM_SKIN_TONES[skin_idx]
	var skin_col := Color.from_string(str(custom_avatar.get("skin_color", "")), fallback_skin)
	var hair_col := Color.from_string(str(custom_avatar.get("hair_color", "#1c1c21")), Color(0.11, 0.11, 0.13))
	var top_col := Color.from_string(str(custom_avatar.get("top_color", "#24344d")), Color(0.14, 0.20, 0.30))
	var pants_col := Color.from_string(str(custom_avatar.get("pants_color", "#1c2438")), Color(0.11, 0.14, 0.22))
	return {
		"skin": skin_col,
		"shirt": top_col,
		"pants": pants_col,
		"shoes": Color(0.86, 0.86, 0.84),
		"hair": hair_col,
		"tudung": hair_col,
	}


func _build_custom_face(head_scale: float, skin_mat: StandardMaterial3D) -> void:
	var face_style: int = clampi(int(custom_avatar.get("face_style", 0)), 0, 10)
	var eye_mat := _make_mat(Color(0.07, 0.07, 0.09))
	var white_mat := _make_mat(Color(0.96, 0.96, 0.95))
	var tongue_mat := _make_mat(Color(0.88, 0.34, 0.42))
	var brow_mat := _make_mat(Color(0.12, 0.10, 0.10))
	var mouth_mat := _make_mat(Color(0.45, 0.24, 0.24))
	var nose_mat := _make_mat(skin_mat.albedo_color.darkened(0.08))
	var bag_mat := _make_mat(skin_mat.albedo_color.darkened(0.16))

	for sx in [-1.0, 1.0]:
		var eye_w := 0.022
		var eye_h := 0.016
		var eye_y := 0.132
		var brow_y := 0.152
		var brow_tilt := 0.0
		if face_style == 1: # Stern
			brow_y = 0.148
			brow_tilt = -sx * 14.0
		elif face_style == 2: # Tired
			eye_h = 0.011
			brow_y = 0.147
			brow_tilt = sx * 8.0
			var bag := _create_box(Vector3(0.024, 0.007, 0.008) * head_scale, bag_mat, Vector3(sx * 0.036, 0.119, -0.089) * head_scale)
			head_node.add_child(bag)
		elif face_style == 3: # Cheerful
			brow_y = 0.157
		elif face_style == 4: # Scared
			eye_h = 0.022
			brow_y = 0.160
			brow_tilt = sx * 12.0
		elif face_style == 5: # Derp (one giant googly eye, one tiny squint)
			if sx < 0.0:
				eye_w = 0.032
				eye_h = 0.030
				eye_y = 0.138
				brow_y = 0.164
				brow_tilt = 15.0
				var sclera := _create_box(Vector3(0.034, 0.032, 0.008) * head_scale, white_mat, Vector3(sx * 0.036, eye_y, -0.088) * head_scale)
				var pupil := _create_box(Vector3(0.013, 0.013, 0.010) * head_scale, eye_mat, Vector3(sx * 0.030, eye_y + 0.004, -0.091) * head_scale)
				head_node.add_child(sclera)
				head_node.add_child(pupil)
			else:
				eye_w = 0.020
				eye_h = 0.009
				eye_y = 0.128
				brow_y = 0.144
				brow_tilt = -18.0
		elif face_style == 6: # Shocked (huge pop-eyes)
			eye_w = 0.032
			eye_h = 0.032
			brow_y = 0.166
			brow_tilt = sx * 14.0
			var sclera := _create_box(Vector3(0.034, 0.034, 0.009) * head_scale, white_mat, Vector3(sx * 0.038, eye_y, -0.088) * head_scale)
			var pupil := _create_box(Vector3(0.011, 0.011, 0.011) * head_scale, eye_mat, Vector3(sx * 0.038, eye_y, -0.091) * head_scale)
			head_node.add_child(sclera)
			head_node.add_child(pupil)
		elif face_style == 7: # Smug (cool half-lids + 1 raised brow)
			eye_h = 0.010
			brow_y = 0.160 if sx > 0.0 else 0.146
			brow_tilt = -12.0 if sx > 0.0 else 4.0
		elif face_style == 8: # Gremlin (glowing yellow eyes + V-brows)
			eye_w = 0.025
			eye_h = 0.014
			brow_y = 0.148
			brow_tilt = -sx * 24.0
			var g_mat := _make_mat(Color(1.0, 0.85, 0.12))
			g_mat.emission_enabled = true
			g_mat.emission = Color(1.0, 0.72, 0.08)
			g_mat.emission_energy_multiplier = 1.4
			var g_eye := _create_box(Vector3(eye_w, eye_h, 0.010) * head_scale, g_mat, Vector3(sx * 0.036, eye_y, -0.089) * head_scale)
			head_node.add_child(g_eye)
		elif face_style == 9: # Silly Wink
			if sx > 0.0:
				eye_w = 0.026
				eye_h = 0.007
				brow_y = 0.149
			else:
				eye_h = 0.020
				brow_y = 0.158
		elif face_style == 10: # Dizzy (X eyes)
			brow_y = 0.156
			for ang in [-42.0, 42.0]:
				var bar := _create_box(Vector3(0.028, 0.007, 0.010) * head_scale, eye_mat, Vector3(sx * 0.036, eye_y, -0.089) * head_scale)
				bar.rotation_degrees.z = ang
				head_node.add_child(bar)

		if not (face_style in [6, 8, 10]) and not (face_style == 5 and sx < 0.0):
			var eye := _create_box(Vector3(eye_w, eye_h, 0.010) * head_scale, eye_mat, Vector3(sx * 0.036, eye_y, -0.089) * head_scale)
			head_node.add_child(eye)
		var brow := _create_box(Vector3(0.030, 0.009, 0.010) * head_scale, brow_mat, Vector3(sx * 0.036, brow_y, -0.089) * head_scale)
		brow.rotation_degrees.z = brow_tilt
		head_node.add_child(brow)

	var nose := _create_box(Vector3(0.016, 0.028, 0.014) * head_scale, nose_mat, Vector3(0.0, 0.112, -0.093) * head_scale)
	head_node.add_child(nose)

	if face_style == 3: # Cheerful smile
		var mouth := _create_box(Vector3(0.042, 0.011, 0.008) * head_scale, mouth_mat, Vector3(0.0, 0.072, -0.088) * head_scale)
		head_node.add_child(mouth)
		for sx in [-1.0, 1.0]:
			var corner := _create_box(Vector3(0.010, 0.009, 0.008) * head_scale, mouth_mat, Vector3(sx * 0.022, 0.077, -0.088) * head_scale)
			head_node.add_child(corner)
	elif face_style in [4, 6]: # Scared / Shocked gaping mouth
		var m_w := 0.034 if face_style == 6 else 0.024
		var m_h := 0.032 if face_style == 6 else 0.022
		var mouth := _create_box(Vector3(m_w, m_h, 0.009) * head_scale, _make_mat(Color(0.16, 0.08, 0.09)), Vector3(0.0, 0.068, -0.089) * head_scale)
		head_node.add_child(mouth)
	elif face_style in [5, 9]: # Derp / Silly Wink (:P tongue sticking out)
		var mouth := _create_box(Vector3(0.042, 0.010, 0.008) * head_scale, mouth_mat, Vector3(0.0, 0.074, -0.088) * head_scale)
		var tongue := _create_box(Vector3(0.018, 0.022, 0.010) * head_scale, tongue_mat, Vector3(0.012, 0.062, -0.090) * head_scale)
		tongue.rotation_degrees.z = -12.0 if face_style == 5 else 0.0
		head_node.add_child(mouth)
		head_node.add_child(tongue)
	elif face_style == 7: # Smug smirk
		var smirk := _create_box(Vector3(0.038, 0.010, 0.008) * head_scale, mouth_mat, Vector3(0.006, 0.074, -0.088) * head_scale)
		smirk.rotation_degrees.z = 12.0
		head_node.add_child(smirk)
	elif face_style == 8: # Gremlin jagged tooth grin
		var grin := _create_box(Vector3(0.058, 0.018, 0.009) * head_scale, _make_mat(Color(0.12, 0.06, 0.08)), Vector3(0.0, 0.070, -0.089) * head_scale)
		head_node.add_child(grin)
		for fx in [-0.018, 0.0, 0.018]:
			var fang := _create_box(Vector3(0.009, 0.010, 0.010) * head_scale, white_mat, Vector3(fx, 0.074, -0.090) * head_scale)
			head_node.add_child(fang)
	elif face_style == 10: # Dizzy squiggle mouth
		var sq := _create_box(Vector3(0.042, 0.010, 0.008) * head_scale, mouth_mat, Vector3(0.0, 0.072, -0.088) * head_scale)
		sq.rotation_degrees.z = -14.0
		head_node.add_child(sq)
	else:
		var mouth := _create_box(Vector3(0.036, 0.010, 0.008) * head_scale, mouth_mat, Vector3(0.0, 0.072, -0.088) * head_scale)
		head_node.add_child(mouth)


func _build_custom_top_and_accessory(chest_w: float, chest_h: float, chest_d: float, shirt_mat: StandardMaterial3D, p: Dictionary) -> void:
	var top_style: int = int(custom_avatar.get("top_style", 0))
	var psx_mode := (_psx_rig != null)
	var cw: float = _psx_rig.chest_width if psx_mode else chest_w
	var ch: float = _psx_rig.chest_height if psx_mode else chest_h
	var cd: float = _psx_rig.chest_depth if psx_mode else chest_d
	var fz: float = -cd * 0.5
	var bz: float = cd * 0.5

	if top_style == 1:
		# Hoodie: folded hood collar at back + drawstrings flush on front chest
		var hood_mat := _make_mat(p.shirt.darkened(0.12))
		var hood := _create_box(Vector3(cw * 0.48, 0.085, 0.095), hood_mat, Vector3(0.0, ch - 0.025, bz + 0.022))
		chest_node.add_child(hood)
		var cord_mat := _make_mat(Color(0.86, 0.86, 0.84))
		for sx in [-1.0, 1.0]:
			var cord := _create_box(Vector3(0.011, 0.105, 0.010), cord_mat, Vector3(sx * 0.038, ch - 0.075, fz - 0.004))
			chest_node.add_child(cord)
	elif top_style == 2:
		# Jacket: collar trim (white inner tee is UV-painted seamlessly on PSX!)
		if not psx_mode:
			var inner_mat := _make_mat(Color(0.84, 0.84, 0.82))
			chest_node.add_child(_create_box(Vector3(0.085, ch * 0.88, 0.012), inner_mat, Vector3(0.0, ch * 0.48, fz - 0.006)))
		var collar_mat := _make_mat(shirt_mat.albedo_color.darkened(0.18))
		var collar := _create_box(Vector3(cw * 0.48, 0.040, cd * 0.65), collar_mat, Vector3(0.0, ch - 0.012, 0.01))
		chest_node.add_child(collar)
	elif top_style == 3:
		# Hi-Vis Safety Vest (UV-painted directly on PSX torso with reflective bands!)
		if not psx_mode:
			var vest_mat := _make_mat(Color(0.76, 0.96, 0.12))
			var stripe_mat := _make_reflective_mat(Color(0.56, 0.58, 0.60), Color(0.95, 1.0, 0.98), 2.8)
			chest_node.add_child(_create_box(Vector3(cw * 1.04, ch * 0.82, cd * 1.06), vest_mat, Vector3(0.0, ch * 0.45, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.06, 0.036, cd * 1.08), stripe_mat, Vector3(0.0, ch * 0.28, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.06, 0.036, cd * 1.08), stripe_mat, Vector3(0.0, ch * 0.55, 0.0)))
			for sx in [-1.0, 1.0]:
				chest_node.add_child(_create_box(Vector3(0.040, ch * 0.34, cd * 1.08), stripe_mat, Vector3(sx * cw * 0.28, ch * 0.78, 0.0)))
	elif top_style == 4:
		# Tuxedo: suit & white V-front UV-painted on PSX; crisp 3D red bowtie at collar!
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(0.11, ch * 0.84, 0.014), _make_mat(Color(0.94, 0.94, 0.92)), Vector3(0.0, ch * 0.50, fz - 0.006)))
		var bow_mat := _make_mat(Color(0.75, 0.10, 0.14))
		var bowtie := _create_box(Vector3(0.068, 0.028, 0.016), bow_mat, Vector3(0.0, ch - 0.042, fz - 0.008))
		chest_node.add_child(bowtie)
	elif top_style == 5:
		# Hospital Gown: UV-painted cloth + hidden UV stamp; 3D ECG heartbeat bars flush on front chest!
		if not psx_mode:
			var gown_mat := _make_mat(Color(0.68, 0.84, 0.82))
			var tie_mat := _make_mat(Color(0.90, 0.92, 0.92))
			chest_node.add_child(_create_box(Vector3(cw * 1.02, ch * 0.92, cd * 1.04), gown_mat, Vector3(0.0, ch * 0.46, 0.0)))
			chest_node.add_child(_create_box(Vector3(0.16, 0.020, 0.014), tie_mat, Vector3(0.0, ch * 0.78, bz + 0.008)))
			chest_node.add_child(_create_box(Vector3(0.16, 0.020, 0.014), tie_mat, Vector3(0.0, ch * 0.44, bz + 0.008)))
			var uv_stamp_mat := _make_uv_mat(Color(0.18, 0.88, 1.0))
			var uv_nodes: Array[Node3D] = []
			var stamp_a := _create_box(Vector3(0.11, 0.024, 0.008), uv_stamp_mat, Vector3(-cw * 0.20, ch * 0.52, fz - 0.008))
			var stamp_b := _create_box(Vector3(0.14, 0.032, 0.008), uv_stamp_mat, Vector3(0.0, ch * 0.62, bz + 0.008))
			for n in [stamp_a, stamp_b]:
				n.visible = false
				chest_node.add_child(n)
				uv_nodes.append(n)
			_uv_entries.append({"mat": uv_stamp_mat, "nodes": uv_nodes, "uv_col": Color(0.18, 0.88, 1.0), "max_energy": 2.6, "hide_when_unlit": true})
		_add_chest_ecg_bars(ch, cd, Vector3(cw * 0.18, ch * 0.72, fz - 0.006), 3)
	elif top_style == 6:
		# Chaotic Cardboard Armor with duct tape sized around real PSX torso
		var box_mat := _make_mat(Color(0.66, 0.50, 0.32))
		var tape_mat := _make_mat(Color(0.62, 0.65, 0.68))
		var plate := _create_box(Vector3(cw * 1.04, ch * 0.82, cd * 1.08), box_mat, Vector3(0.0, ch * 0.48, 0.0))
		var tape := _create_box(Vector3(cw * 1.06, 0.044, cd * 1.10), tape_mat, Vector3(0.0, ch * 0.50, 0.0))
		tape.rotation_degrees.z = 14.0
		chest_node.add_child(plate)
		chest_node.add_child(tape)
	elif top_style == 7:
		# Rider Jacket [REFLECT]: UV-painted on PSX!
		if not psx_mode:
			var r_shell := _make_mat(Color(0.11, 0.12, 0.15))
			var refl := _make_reflective_mat(Color(0.55, 0.58, 0.62), Color(0.96, 1.0, 1.0), 3.0)
			chest_node.add_child(_create_box(Vector3(cw * 1.05, ch * 0.96, cd * 1.08), r_shell, Vector3(0.0, ch * 0.49, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.07, 0.032, cd * 1.10), refl, Vector3(0.0, ch * 0.68, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.07, 0.026, cd * 1.10), refl, Vector3(0.0, ch * 0.20, 0.0)))
			chest_node.add_child(_create_box(Vector3(0.028, ch * 0.58, 0.012), refl, Vector3(0.0, ch * 0.46, fz - 0.008)))
	elif top_style == 8:
		# Firefighter Coat [REFLECT]: UV-painted on PSX!
		if not psx_mode:
			var coat_mat := _make_mat(Color(0.16, 0.14, 0.12))
			var lime_mat := _make_reflective_mat(Color(0.58, 0.68, 0.18), Color(0.88, 1.0, 0.22), 2.8)
			var sil_mat := _make_reflective_mat(Color(0.58, 0.60, 0.62), Color(0.98, 1.0, 1.0), 2.8)
			chest_node.add_child(_create_box(Vector3(cw * 1.07, ch * 0.98, cd * 1.10), coat_mat, Vector3(0.0, ch * 0.49, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.09, 0.065, cd * 1.12), lime_mat, Vector3(0.0, ch * 0.24, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.095, 0.026, cd * 1.125), sil_mat, Vector3(0.0, ch * 0.24, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.09, 0.055, cd * 1.12), lime_mat, Vector3(0.0, ch * 0.64, 0.0)))
			chest_node.add_child(_create_box(Vector3(cw * 1.095, 0.022, cd * 1.125), sil_mat, Vector3(0.0, ch * 0.64, 0.0)))
	elif top_style == 9:
		# Sequin Jacket [SHIMMER]: UV-painted on PSX!
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(cw * 1.04, ch * 0.94, cd * 1.06), _make_mat(Color(0.09, 0.08, 0.14)), Vector3(0.0, ch * 0.48, 0.0)))
			for fi in range(12):
				var row := fi / 4
				var col_i := fi % 4
				var px: float = (-0.11 + float(col_i) * 0.072) * (cw / 0.38)
				var py: float = ch * (0.24 + float(row) * 0.24)
				var flare_c := Color(0.95, 0.88, 1.0) if (fi % 2 == 0) else Color(0.75, 0.96, 1.0)
				var seq_mat := _make_reflective_mat(Color(0.45, 0.44, 0.56), flare_c, 2.8, float(fi) * 0.85, true)
				chest_node.add_child(_create_box(Vector3(0.036, 0.036, 0.010), seq_mat, Vector3(px, py, fz - 0.008)))
				chest_node.add_child(_create_box(Vector3(0.036, 0.036, 0.010), seq_mat, Vector3(-px, py, bz + 0.008)))
	elif top_style == 10:
		# Glow Skeleton Hoodie [GLOW]: ribcage/bones UV-painted on PSX; keep snug back hood!
		var sk_black := _make_mat(Color(0.06, 0.06, 0.07))
		chest_node.add_child(_create_box(Vector3(cw * 0.46, 0.08, 0.09), sk_black, Vector3(0.0, ch - 0.025, bz + 0.022)))
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(cw * 1.04, ch * 0.96, cd * 1.07), sk_black, Vector3(0.0, ch * 0.49, 0.0)))
			var bone_mat := _make_phosphor_mat(Color(0.78, 0.82, 0.76), Color(0.32, 1.0, 0.48), 2.7)
			chest_node.add_child(_create_box(Vector3(0.032, ch * 0.70, 0.012), bone_mat, Vector3(0.0, ch * 0.48, fz - 0.008)))
			chest_node.add_child(_create_box(Vector3(0.032, ch * 0.70, 0.012), bone_mat, Vector3(0.0, ch * 0.48, bz + 0.008)))
			for ri in range(4):
				var ry: float = ch * (0.28 + float(ri) * 0.14)
				var rw: float = cw * (0.58 + float(ri) * 0.07)
				chest_node.add_child(_create_box(Vector3(rw, 0.024, 0.012), bone_mat, Vector3(0.0, ry, fz - 0.008)))
				chest_node.add_child(_create_box(Vector3(rw, 0.024, 0.012), bone_mat, Vector3(0.0, ry, bz + 0.008)))
	elif top_style == 11:
		# UV Forensics Lab Coat [UV]: UV-painted on PSX!
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(cw * 1.05, ch * 0.98, cd * 1.08), _make_mat(Color(0.93, 0.94, 0.95)), Vector3(0.0, ch * 0.49, 0.0)))
			chest_node.add_child(_create_box(Vector3(0.09, 0.10, 0.012), _make_mat(Color(0.82, 0.84, 0.87)), Vector3(cw * 0.28, ch * 0.30, fz - 0.008)))
			var uv_bio := _make_uv_mat(Color(0.24, 1.0, 0.55))
			var bio_nodes: Array[Node3D] = []
			for sp_data in [
				[Vector3(-cw * 0.20, ch * 0.58, fz - 0.010), Vector3(0.11, 0.09, 0.008), -15.0],
				[Vector3(cw * 0.14, ch * 0.36, fz - 0.010), Vector3(0.08, 0.06, 0.008), 8.0],
				[Vector3(-cw * 0.08, ch * 0.72, fz - 0.010), Vector3(0.05, 0.10, 0.008), 31.0],
				[Vector3(0.0, ch * 0.52, bz + 0.010), Vector3(0.15, 0.12, 0.008), 54.0],
			]:
				var sp := _create_box(sp_data[1], uv_bio, sp_data[0])
				sp.rotation_degrees.z = float(sp_data[2])
				sp.visible = false
				chest_node.add_child(sp)
				bio_nodes.append(sp)
			_uv_entries.append({"mat": uv_bio, "nodes": bio_nodes, "uv_col": Color(0.24, 1.0, 0.55), "max_energy": 2.9, "hide_when_unlit": true})
	elif top_style == 12:
		# UV Splatter Street Hoodie [UV]: graffiti UV-painted on PSX; keep snug back hood!
		var street_mat := _make_mat(Color(0.09, 0.09, 0.12))
		chest_node.add_child(_create_box(Vector3(cw * 0.46, 0.08, 0.09), street_mat, Vector3(0.0, ch - 0.025, bz + 0.022)))
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(cw * 1.04, ch * 0.96, cd * 1.07), street_mat, Vector3(0.0, ch * 0.49, 0.0)))
			var uv_mag := _make_uv_mat(Color(1.0, 0.20, 0.85))
			var uv_cyn := _make_uv_mat(Color(0.18, 0.92, 1.0))
			var mag_nodes: Array[Node3D] = []
			var cyn_nodes: Array[Node3D] = []
			for mi in range(3):
				var mb := _create_box(Vector3(0.09, 0.04, 0.008), uv_mag, Vector3(-0.08 + float(mi) * 0.08, ch * (0.34 + float(mi) * 0.18), fz - 0.008))
				mb.rotation_degrees.z = -25.0 + float(mi) * 28.0
				mb.visible = false
				chest_node.add_child(mb)
				mag_nodes.append(mb)
				var cb := _create_box(Vector3(0.07, 0.05, 0.008), uv_cyn, Vector3(0.08 - float(mi) * 0.07, ch * (0.64 - float(mi) * 0.16), bz + 0.008))
				cb.rotation_degrees.z = 18.0 - float(mi) * 22.0
				cb.visible = false
				chest_node.add_child(cb)
				cyn_nodes.append(cb)
			_uv_entries.append({"mat": uv_mag, "nodes": mag_nodes, "uv_col": Color(1.0, 0.20, 0.85), "max_energy": 3.0, "hide_when_unlit": true})
			_uv_entries.append({"mat": uv_cyn, "nodes": cyn_nodes, "uv_col": Color(0.18, 0.92, 1.0), "max_energy": 3.0, "hide_when_unlit": true})
	elif top_style == 13:
		# ECG Tech Jacket [STATE]: UV-painted jacket + sleek 3D tactical ECG rig flush on front chest!
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(cw * 1.04, ch * 0.96, cd * 1.08), _make_mat(Color(0.10, 0.12, 0.15)), Vector3(0.0, ch * 0.49, 0.0)))
		var rig_mat := _make_mat(Color(0.05, 0.05, 0.07))
		chest_node.add_child(_create_box(Vector3(0.145, 0.068, 0.016), rig_mat, Vector3(0.0, ch * 0.62, fz - 0.006)))
		_add_chest_ecg_bars(ch, cd, Vector3(0.0, ch * 0.62, fz - 0.016), 4)
	elif top_style == 14:
		# Star & Moon Pajamas [GLOW]: UV-painted on PSX!
		if not psx_mode:
			chest_node.add_child(_create_box(Vector3(cw * 1.03, ch * 0.95, cd * 1.06), _make_mat(Color(0.11, 0.14, 0.28)), Vector3(0.0, ch * 0.48, 0.0)))
			var star_mat := _make_phosphor_mat(Color(0.75, 0.86, 0.90), Color(0.42, 0.96, 1.0), 2.4)
			for st_pos in [
				Vector3(-0.09, ch * 0.72, fz - 0.008),
				Vector3(0.08,  ch * 0.56, fz - 0.008),
				Vector3(-0.04, ch * 0.30, fz - 0.008),
				Vector3(0.09,  ch * 0.28, fz - 0.008),
				Vector3(0.0,   ch * 0.64, bz + 0.008),
				Vector3(-0.08, ch * 0.36, bz + 0.008),
			]:
				var st := _create_box(Vector3(0.032, 0.032, 0.008), star_mat, st_pos)
				st.rotation_degrees.z = 45.0
				chest_node.add_child(st)

	var acc: int = int(custom_avatar.get("accessory", 0))
	if acc == 17:
		# Backpack flush against PSX back
		var pack_mat := _make_mat(Color(0.18, 0.19, 0.22))
		var pack := _create_box(Vector3(cw * 0.68, ch * 0.68, 0.115), pack_mat, Vector3(0.0, ch * 0.50, bz + 0.052))
		var pocket := _create_box(Vector3(cw * 0.52, ch * 0.28, 0.038), _make_mat(Color(0.26, 0.27, 0.30)), Vector3(0.0, ch * 0.35, bz + 0.118))
		chest_node.add_child(pack)
		chest_node.add_child(pocket)
	elif acc == 18:
		# Chaotic Twin-Thruster Jetpack [MOVE] flush against PSX back
		var tank_mat := _make_mat(Color(0.75, 0.18, 0.16))
		var metal_mat := _make_mat(Color(0.35, 0.38, 0.42))
		for sx in [-1.0, 1.0]:
			var flame_mat := _make_mat(Color(1.0, 0.55, 0.10))
			flame_mat.emission_enabled = true
			flame_mat.emission = Color(1.0, 0.45, 0.05)
			flame_mat.emission_energy_multiplier = 0.6
			_jetpack_flame_mats.append(flame_mat)
			var tank := _create_cylinder(0.050, 0.050, 0.26, tank_mat, Vector3(sx * 0.078, ch * 0.52, bz + 0.048))
			var noz := _create_cylinder(0.030, 0.044, 0.055, metal_mat, Vector3(sx * 0.078, ch * 0.21, bz + 0.048))
			var glow := _create_cylinder(0.024, 0.009, 0.055, flame_mat, Vector3(sx * 0.078, ch * 0.13, bz + 0.048))
			_jetpack_flame_nodes.append(glow)
			chest_node.add_child(tank)
			chest_node.add_child(noz)
			chest_node.add_child(glow)
	elif acc == 23:
		# Glowstick Necklace [GLOW]: slim glowing torus hugging collarbone
		var ring_mat := _make_phosphor_mat(Color(0.68, 0.90, 0.72), Color(0.28, 1.0, 0.65), 2.8)
		var neck_torus := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.068
		tm.outer_radius = 0.084
		tm.rings = 16
		tm.ring_segments = 8
		tm.material = ring_mat
		neck_torus.mesh = tm
		neck_torus.position = Vector3(0.0, ch * 0.94, 0.0)
		neck_torus.rotation_degrees.x = 14.0
		chest_node.add_child(neck_torus)


func _build_custom_headwear(head_scale: float, hair_mat: StandardMaterial3D, scarf_mat: StandardMaterial3D) -> void:
	var hair_style: int = int(custom_avatar.get("hair_style", 0))
	var acc: int = int(custom_avatar.get("accessory", 0))
	var full_head_hat := acc in [1, 5, 7, 9]

	# 1. Hair Layer (when using PSX rig, hair styles 0/1/2 already use the sculpted tinted PSX base hair)
	if not full_head_hat and hair_style != 3 and not (_psx_rig != null and hair_style in [0, 1, 2]):  # 3 = Bald
		if hair_style == 4:
			# Afro (rounded fluffy dome)
			var afro := _create_ellipsoid(0.132 * head_scale, 0.095 * head_scale, 0.130 * head_scale, hair_mat, Vector3(0.0, 0.228 * head_scale, 0.014 * head_scale), 16, 10)
			head_node.add_child(afro)
		elif hair_style == 5:
			# Spiky chaotic punk hair
			var base_h := _create_ellipsoid(0.095 * head_scale, 0.052 * head_scale, 0.100 * head_scale, hair_mat, Vector3(0.0, 0.196 * head_scale, 0.012 * head_scale))
			head_node.add_child(base_h)
			for sx in [-0.055, 0.0, 0.055]:
				for sz in [-0.055, 0.010, 0.065]:
					var spike := _create_cylinder(0.004 * head_scale, 0.021 * head_scale, 0.075 * head_scale, hair_mat, Vector3(sx, 0.252, sz) * head_scale)
					spike.rotation_degrees = Vector3(sz * 180.0, 0.0, -sx * 220.0)
					head_node.add_child(spike)
		elif hair_style == 6:
			# Mohawk
			var mohawk := _create_box(Vector3(0.046, 0.095, 0.185) * head_scale, hair_mat, Vector3(0.0, 0.255 * head_scale, 0.005 * head_scale))
			head_node.add_child(mohawk)
		elif hair_style == 7:
			# Ponytail: sleek rounded cap + tapered tail down back
			var top_p := _create_ellipsoid(0.095 * head_scale, 0.054 * head_scale, 0.100 * head_scale, hair_mat, Vector3(0.0, 0.196 * head_scale, 0.012 * head_scale))
			var back_p := _create_superellipse_column(0.176 * head_scale, 0.086 * head_scale, 0.184 * head_scale, 0.094 * head_scale, 0.166 * head_scale, 0.082 * head_scale, 0.140 * head_scale, hair_mat, Vector3(0.0, 0.135 * head_scale, 0.056 * head_scale), 2.1, 14)
			var tail := _create_tapered_limb(0.028 * head_scale, 0.026 * head_scale, 0.016 * head_scale, 0.016 * head_scale, 0.220 * head_scale, hair_mat, Vector3(0.0, 0.055 * head_scale, 0.120 * head_scale), 10)
			tail.rotation_degrees.x = 12.0
			head_node.add_child(top_p)
			head_node.add_child(back_p)
			head_node.add_child(tail)
		elif hair_style == 8:
			# Twin Pigtails
			var top_t := _create_ellipsoid(0.095 * head_scale, 0.054 * head_scale, 0.100 * head_scale, hair_mat, Vector3(0.0, 0.196 * head_scale, 0.012 * head_scale))
			var back_t := _create_superellipse_column(0.176 * head_scale, 0.086 * head_scale, 0.184 * head_scale, 0.094 * head_scale, 0.166 * head_scale, 0.082 * head_scale, 0.140 * head_scale, hair_mat, Vector3(0.0, 0.135 * head_scale, 0.056 * head_scale), 2.1, 14)
			head_node.add_child(top_t)
			head_node.add_child(back_t)
			for sx in [-1.0, 1.0]:
				var pig := _create_tapered_limb(0.024 * head_scale, 0.024 * head_scale, 0.014 * head_scale, 0.014 * head_scale, 0.200 * head_scale, hair_mat, Vector3(sx * 0.118, 0.085, 0.020) * head_scale, 10)
				pig.rotation_degrees.z = sx * 12.0
				head_node.add_child(pig)
		elif hair_style == 9:
			# Curly Bob (rounded fluffy shoulder curls)
			var bob_top := _create_ellipsoid(0.106 * head_scale, 0.058 * head_scale, 0.108 * head_scale, hair_mat, Vector3(0.0, 0.198 * head_scale, 0.012 * head_scale))
			var bob_back := _create_superellipse_column(0.196 * head_scale, 0.106 * head_scale, 0.212 * head_scale, 0.120 * head_scale, 0.204 * head_scale, 0.112 * head_scale, 0.195 * head_scale, hair_mat, Vector3(0.0, 0.115 * head_scale, 0.048 * head_scale), 2.0, 14)
			head_node.add_child(bob_top)
			head_node.add_child(bob_back)
			for sx in [-1.0, 1.0]:
				var curl := _create_ellipsoid(0.028 * head_scale, 0.088 * head_scale, 0.064 * head_scale, hair_mat, Vector3(sx * 0.096, 0.125, 0.015) * head_scale, 10, 8)
				head_node.add_child(curl)
		elif hair_style == 10:
			# Pompadour (tall retro swept crest)
			var base_p := _create_ellipsoid(0.095 * head_scale, 0.052 * head_scale, 0.100 * head_scale, hair_mat, Vector3(0.0, 0.196 * head_scale, 0.012 * head_scale))
			var back_p := _create_superellipse_column(0.174 * head_scale, 0.086 * head_scale, 0.182 * head_scale, 0.094 * head_scale, 0.164 * head_scale, 0.080 * head_scale, 0.145 * head_scale, hair_mat, Vector3(0.0, 0.132 * head_scale, 0.056 * head_scale), 2.1, 14)
			var pomp := _create_ellipsoid(0.078 * head_scale, 0.046 * head_scale, 0.082 * head_scale, hair_mat, Vector3(0.0, 0.252 * head_scale, -0.022 * head_scale))
			pomp.rotation_degrees.x = 14.0
			head_node.add_child(base_p)
			head_node.add_child(back_p)
			head_node.add_child(pomp)
		elif hair_style == 11:
			# Bowl Cut (rounded mushroom dome)
			var bowl := _create_superellipse_column(0.182 * head_scale, 0.184 * head_scale, 0.212 * head_scale, 0.214 * head_scale, 0.204 * head_scale, 0.206 * head_scale, 0.074 * head_scale, hair_mat, Vector3(0.0, 0.212 * head_scale, 0.002 * head_scale), 2.0, 16)
			var back_b := _create_superellipse_column(0.194 * head_scale, 0.096 * head_scale, 0.200 * head_scale, 0.100 * head_scale, 0.188 * head_scale, 0.092 * head_scale, 0.110 * head_scale, hair_mat, Vector3(0.0, 0.155 * head_scale, 0.054 * head_scale), 2.0, 14)
			head_node.add_child(bowl)
			head_node.add_child(back_b)
		else:
			# 0 = Short, 1 = Parted, 2 = Long
			var hair_top := _create_ellipsoid(0.095 * head_scale, 0.054 * head_scale, 0.100 * head_scale, hair_mat, Vector3(0.0, 0.196 * head_scale, 0.012 * head_scale))
			var hair_back := _create_superellipse_column(
				0.178 * head_scale, 0.088 * head_scale,
				0.186 * head_scale, 0.096 * head_scale,
				0.170 * head_scale, 0.084 * head_scale,
				(0.245 if hair_style == 2 else 0.155) * head_scale,
				hair_mat,
				Vector3(0.0, (0.088 if hair_style == 2 else 0.130) * head_scale, 0.056 * head_scale),
				2.1, 14
			)
			var temple_l := _create_tapered_limb(0.014 * head_scale, 0.044 * head_scale, 0.011 * head_scale, 0.036 * head_scale, (0.185 if hair_style == 2 else 0.105) * head_scale, hair_mat, Vector3(-0.083 * head_scale, (0.122 if hair_style == 2 else 0.165) * head_scale, 0.020 * head_scale), 8)
			var temple_r := _create_tapered_limb(0.014 * head_scale, 0.044 * head_scale, 0.011 * head_scale, 0.036 * head_scale, (0.185 if hair_style == 2 else 0.105) * head_scale, hair_mat, Vector3(0.083 * head_scale, (0.122 if hair_style == 2 else 0.165) * head_scale, 0.020 * head_scale), 8)
			head_node.add_child(hair_top)
			head_node.add_child(hair_back)
			head_node.add_child(temple_l)
			head_node.add_child(temple_r)
			if hair_style == 1:
				var fringe := _create_ellipsoid(0.068 * head_scale, 0.018 * head_scale, 0.022 * head_scale, hair_mat, Vector3(0.020 * head_scale, 0.192 * head_scale, -0.074 * head_scale), 10, 6)
				fringe.rotation_degrees.z = -8.0
				head_node.add_child(fringe)

	# 2. Unified Accessory Layer (Hats, Helmets, Masks, Glasses, Halo, Horns)
	# Clearances tuned for calibrated PSX head_anchor (-Z forward, nose clears ~-0.115*hs)
	var face_dz := (-0.015 * head_scale) if _psx_rig != null else 0.0
	var full_sc := 1.12 if _psx_rig != null else 1.0
	var full_dy := (-0.010 * head_scale) if _psx_rig != null else 0.0
	match acc:
		1: # Headscarf (PSX rig renders the 3-bone skinned tudung natively when _psx_rig != null!)
			if _psx_rig == null:
				var sc_top := _create_ellipsoid(0.100 * head_scale, 0.064 * head_scale, 0.106 * head_scale, scarf_mat, Vector3(0.0, 0.198 * head_scale, 0.012 * head_scale))
				var sc_back := _create_superellipse_column(0.186 * head_scale, 0.106 * head_scale, 0.198 * head_scale, 0.120 * head_scale, 0.188 * head_scale, 0.112 * head_scale, 0.220 * head_scale, scarf_mat, Vector3(0.0, 0.102 * head_scale, 0.048 * head_scale), 2.1, 14)
				var sc_chin := _create_superellipse_column(0.170 * head_scale, 0.170 * head_scale, 0.176 * head_scale, 0.176 * head_scale, 0.160 * head_scale, 0.160 * head_scale, 0.056 * head_scale, scarf_mat, Vector3(0.0, -0.004 * head_scale, 0.004 * head_scale), 2.0, 14)
				head_node.add_child(sc_top)
				head_node.add_child(sc_back)
				head_node.add_child(sc_chin)
		2: # Beanie
			var beanie := _create_ellipsoid(0.104 * head_scale, 0.074 * head_scale, 0.108 * head_scale, _make_mat(Color(0.22, 0.24, 0.28)), Vector3(0.0, 0.214 * head_scale, 0.010 * head_scale))
			var cuff := _create_superellipse_column(0.210 * head_scale, 0.218 * head_scale, 0.214 * head_scale, 0.222 * head_scale, 0.210 * head_scale, 0.218 * head_scale, 0.036 * head_scale, _make_mat(Color(0.14, 0.16, 0.20)), Vector3(0.0, 0.192 * head_scale, 0.008 * head_scale), 2.0, 16)
			head_node.add_child(beanie)
			head_node.add_child(cuff)
		3: # Cap
			var cap_mat := _make_mat(Color(0.16, 0.26, 0.44))
			var crown := _create_ellipsoid(0.102 * head_scale, 0.064 * head_scale, 0.106 * head_scale, cap_mat, Vector3(0.0, 0.212 * head_scale, 0.010 * head_scale))
			var brim := _create_superellipse_column(0.178 * head_scale, 0.104 * head_scale, 0.184 * head_scale, 0.108 * head_scale, 0.178 * head_scale, 0.104 * head_scale, 0.015 * head_scale, _make_mat(Color(0.11, 0.18, 0.32)), Vector3(0.0, 0.194 * head_scale, -0.116 * head_scale), 2.4, 14)
			brim.rotation_degrees.x = 8.0
			head_node.add_child(crown)
			head_node.add_child(brim)
		4: # Construction Hardhat
			var hh_mat := _make_mat(Color(0.95, 0.76, 0.10))
			var dome := _create_ellipsoid(0.108 * head_scale, 0.072 * head_scale, 0.114 * head_scale, hh_mat, Vector3(0.0, 0.216 * head_scale, 0.008 * head_scale))
			var ridge := _create_ellipsoid(0.022 * head_scale, 0.018 * head_scale, 0.104 * head_scale, _make_mat(Color(0.98, 0.84, 0.24)), Vector3(0.0, 0.278 * head_scale, 0.008 * head_scale), 10, 6)
			var brim := _create_superellipse_column(0.228 * head_scale, 0.078 * head_scale, 0.232 * head_scale, 0.082 * head_scale, 0.228 * head_scale, 0.078 * head_scale, 0.016 * head_scale, hh_mat, Vector3(0.0, 0.196 * head_scale, -0.104 * head_scale), 2.4, 14)
			head_node.add_child(dome)
			head_node.add_child(ridge)
			head_node.add_child(brim)
		5: # Motorcycle Helmet [GLINT]: glossy rounded shell + flashlight-glinting dark tinted visor
			var shell_mat := _make_mat(Color(0.78, 0.12, 0.16))
			shell_mat.roughness = 0.25
			var visor_mat := _make_glint_mat(Color(0.05, 0.06, 0.08), Color(0.95, 0.98, 1.0), 2.4)
			visor_mat.roughness = 0.12
			visor_mat.metallic = 0.35
			var shell := _create_superellipse_column(0.208 * head_scale * full_sc, 0.214 * head_scale * full_sc, 0.236 * head_scale * full_sc, 0.244 * head_scale * full_sc, 0.218 * head_scale * full_sc, 0.226 * head_scale * full_sc, 0.245 * head_scale * full_sc, shell_mat, Vector3(0.0, 0.132 * head_scale + full_dy, 0.004 * head_scale), 2.2, 16)
			var visor := _create_box(Vector3(0.190, 0.082, 0.032) * head_scale * full_sc, visor_mat, Vector3(0.0, 0.145 * head_scale + full_dy, -0.112 * head_scale * full_sc))
			head_node.add_child(shell)
			head_node.add_child(visor)
		6: # Tactical Helmet + NVG Mount [DARK]: NVG lenses softly glow green in pitch dark
			var tac_mat := _make_mat(Color(0.22, 0.26, 0.19))
			var shell := _create_ellipsoid(0.110 * head_scale, 0.078 * head_scale, 0.116 * head_scale, tac_mat, Vector3(0.0, 0.208 * head_scale, 0.010 * head_scale))
			var nvg_mount := _create_box(Vector3(0.048, 0.042, 0.040) * head_scale, _make_mat(Color(0.10, 0.11, 0.12)), Vector3(0.0, 0.210 * head_scale, -0.116 * head_scale))
			var goggle_l := _create_cylinder(0.018 * head_scale, 0.018 * head_scale, 0.052 * head_scale, _make_mat(Color(0.10, 0.18, 0.12)), Vector3(-0.028 * head_scale, 0.232 * head_scale, -0.125 * head_scale))
			goggle_l.rotation_degrees.x = 90.0
			var goggle_r := _create_cylinder(0.018 * head_scale, 0.018 * head_scale, 0.052 * head_scale, _make_mat(Color(0.10, 0.18, 0.12)), Vector3(0.028 * head_scale, 0.232 * head_scale, -0.125 * head_scale))
			goggle_r.rotation_degrees.x = 90.0
			var lens_mat := _make_mat(Color(0.18, 0.55, 0.24))
			lens_mat.emission_enabled = true
			lens_mat.emission = Color(0.22, 0.98, 0.35)
			lens_mat.emission_energy_multiplier = 0.0
			_nvg_mats.append(lens_mat)
			var lens_l := _create_cylinder(0.015 * head_scale, 0.015 * head_scale, 0.010 * head_scale, lens_mat, Vector3(-0.028 * head_scale, 0.232 * head_scale, -0.152 * head_scale))
			lens_l.rotation_degrees.x = 90.0
			var lens_r := _create_cylinder(0.015 * head_scale, 0.015 * head_scale, 0.010 * head_scale, lens_mat, Vector3(0.028 * head_scale, 0.232 * head_scale, -0.152 * head_scale))
			lens_r.rotation_degrees.x = 90.0
			head_node.add_child(shell)
			head_node.add_child(nvg_mount)
			head_node.add_child(goggle_l)
			head_node.add_child(goggle_r)
			head_node.add_child(lens_l)
			head_node.add_child(lens_r)
		7: # Reactive Paper Bag [STATE]: calm holes, wide panicked O_O + sweat when scared, X_X when downed
			var bag_mat := _make_mat(Color(0.68, 0.52, 0.34))
			var bag := _create_box(Vector3(0.224, 0.258, 0.224) * head_scale * full_sc, bag_mat, Vector3(0.0, 0.132 * head_scale + full_dy, 0.0))
			head_node.add_child(bag)
			var hole_mat := _make_mat(Color(0.04, 0.04, 0.05))
			var bag_fz := -0.112 * head_scale * full_sc
			for sx in [-1.0, 1.0]:
				var hole := _create_box(Vector3(0.032, 0.028, 0.010) * head_scale, hole_mat, Vector3(sx * 0.042 * head_scale, 0.140 * head_scale + full_dy, bag_fz))
				head_node.add_child(hole)
				_paper_bag_calm.append(hole)
				var p_eye := _create_box(Vector3(0.042, 0.044, 0.010) * head_scale, hole_mat, Vector3(sx * 0.042 * head_scale, 0.144 * head_scale + full_dy, bag_fz))
				p_eye.visible = false
				head_node.add_child(p_eye)
				_paper_bag_panic.append(p_eye)
				for ang in [-42.0, 42.0]:
					var x_bar := _create_box(Vector3(0.042, 0.010, 0.010) * head_scale, hole_mat, Vector3(sx * 0.042 * head_scale, 0.142 * head_scale + full_dy, bag_fz))
					x_bar.rotation_degrees.z = ang
					x_bar.visible = false
					head_node.add_child(x_bar)
					_paper_bag_downed.append(x_bar)
			var p_mouth := _create_box(Vector3(0.040, 0.042, 0.010) * head_scale, hole_mat, Vector3(0.0, 0.072 * head_scale + full_dy, bag_fz))
			var sweat := _create_box(Vector3(0.016, 0.028, 0.010) * head_scale, _make_mat(Color(0.32, 0.72, 1.0)), Vector3(0.078 * head_scale, 0.180 * head_scale + full_dy, bag_fz))
			var d_mouth := _create_box(Vector3(0.048, 0.010, 0.010) * head_scale, hole_mat, Vector3(0.0, 0.076 * head_scale + full_dy, bag_fz))
			d_mouth.rotation_degrees.z = -12.0
			for pn in [p_mouth, sweat]:
				pn.visible = false
				head_node.add_child(pn)
				_paper_bag_panic.append(pn)
			d_mouth.visible = false
			head_node.add_child(d_mouth)
			_paper_bag_downed.append(d_mouth)
		8: # Chaotic Traffic Cone [REFLECT]: reflective white band flares under flashlights
			var cone_mat := _make_mat(Color(0.95, 0.38, 0.06))
			var stripe_mat := _make_reflective_mat(Color(0.76, 0.78, 0.80), Color(0.98, 1.0, 1.0), 2.8)
			var base := _create_box(Vector3(0.240, 0.026, 0.240) * head_scale, cone_mat, Vector3(0.0, 0.210 * head_scale, 0.005 * head_scale))
			var body := _create_cylinder(0.025 * head_scale, 0.095 * head_scale, 0.320 * head_scale, cone_mat, Vector3(0.0, 0.375 * head_scale, 0.005 * head_scale))
			var stripe := _create_cylinder(0.050 * head_scale, 0.072 * head_scale, 0.085 * head_scale, stripe_mat, Vector3(0.0, 0.350 * head_scale, 0.005 * head_scale))
			head_node.add_child(base)
			head_node.add_child(body)
			head_node.add_child(stripe)
		9: # Pumpkin Mask (dims when hiding so stealth stays fair)
			var pump_mat := _make_mat(Color(0.88, 0.42, 0.06))
			var glow_mat := _make_mat(Color(1.0, 0.78, 0.15))
			glow_mat.emission_enabled = true
			glow_mat.emission = Color(1.0, 0.65, 0.10)
			glow_mat.emission_energy_multiplier = 1.6
			_stealth_dim_mats.append({"mat": glow_mat, "base_energy": 1.6})
			var pumpkin := _create_ellipsoid(0.128 * head_scale * full_sc, 0.118 * head_scale * full_sc, 0.122 * head_scale * full_sc, pump_mat, Vector3(0.0, 0.132 * head_scale + full_dy, 0.0), 14, 10)
			var stem := _create_cylinder(0.015 * head_scale, 0.018 * head_scale, 0.055 * head_scale, _make_mat(Color(0.22, 0.36, 0.14)), Vector3(0.0, 0.268 * head_scale * full_sc + full_dy, 0.0))
			head_node.add_child(pumpkin)
			head_node.add_child(stem)
			for sx in [-1.0, 1.0]:
				var eye := _create_box(Vector3(0.036, 0.032, 0.012) * head_scale, glow_mat, Vector3(sx * 0.048 * head_scale, 0.150 * head_scale + full_dy, -0.118 * head_scale * full_sc))
				head_node.add_child(eye)
			var grin := _create_box(Vector3(0.110, 0.028, 0.012) * head_scale, glow_mat, Vector3(0.0, 0.082 * head_scale + full_dy, -0.118 * head_scale * full_sc))
			head_node.add_child(grin)
		10: # Glasses [GLINT]: rims + flashlight-glinting lenses
			var g_mat := _make_mat(Color(0.08, 0.08, 0.10))
			var g_lens_mat := _make_glint_mat(Color(0.62, 0.72, 0.80), Color(0.96, 0.99, 1.0), 2.5)
			g_lens_mat.roughness = 0.08
			var bridge := _create_box(Vector3(0.150, 0.010, 0.012) * head_scale, g_mat, Vector3(0.0, 0.136 * head_scale, -0.095 * head_scale + face_dz))
			var rim_l := _create_box(Vector3(0.048, 0.030, 0.012) * head_scale, g_mat, Vector3(-0.036 * head_scale, 0.132 * head_scale, -0.094 * head_scale + face_dz))
			var rim_r := _create_box(Vector3(0.048, 0.030, 0.012) * head_scale, g_mat, Vector3(0.036 * head_scale, 0.132 * head_scale, -0.094 * head_scale + face_dz))
			var lens_l := _create_box(Vector3(0.036, 0.020, 0.008) * head_scale, g_lens_mat, Vector3(-0.036 * head_scale, 0.132 * head_scale, -0.098 * head_scale + face_dz))
			var lens_r := _create_box(Vector3(0.036, 0.020, 0.008) * head_scale, g_lens_mat, Vector3(0.036 * head_scale, 0.132 * head_scale, -0.098 * head_scale + face_dz))
			head_node.add_child(bridge)
			head_node.add_child(rim_l)
			head_node.add_child(rim_r)
			head_node.add_child(lens_l)
			head_node.add_child(lens_r)
		11: # Oversized Cool Shades [GLINT]
			var s_mat := _make_glint_mat(Color(0.03, 0.03, 0.04), Color(0.95, 0.98, 1.0), 2.6)
			s_mat.roughness = 0.15
			s_mat.metallic = 0.35
			var bar := _create_box(Vector3(0.172, 0.034, 0.018) * head_scale, s_mat, Vector3(0.0, 0.134 * head_scale, -0.098 * head_scale + face_dz))
			head_node.add_child(bar)
		12: # Red Clown Nose
			var c_mat := _make_mat(Color(0.95, 0.12, 0.12))
			c_mat.roughness = 0.25
			var nose_ball := _create_ellipsoid(0.018 * head_scale, 0.018 * head_scale, 0.018 * head_scale, c_mat, Vector3(0.0, 0.108 * head_scale, -0.106 * head_scale + face_dz), 10, 8)
			head_node.add_child(nose_ball)
		13: # Surgical Mask
			var mask_mat := _make_mat(Color(0.68, 0.85, 0.94))
			var mask := _create_box(Vector3(0.148, 0.068, 0.024) * head_scale, mask_mat, Vector3(0.0, 0.072 * head_scale, -0.088 * head_scale + face_dz))
			head_node.add_child(mask)
		14: # Hockey Mask
			var h_mat := _make_mat(Color(0.92, 0.90, 0.86))
			var h_mask := _create_box(Vector3(0.168, 0.175, 0.018) * head_scale, h_mat, Vector3(0.0, 0.112 * head_scale, -0.094 * head_scale + face_dz))
			var hole_m := _make_mat(Color(0.05, 0.05, 0.06))
			head_node.add_child(h_mask)
			for sx in [-1.0, 1.0]:
				var eh := _create_box(Vector3(0.030, 0.022, 0.012) * head_scale, hole_m, Vector3(sx * 0.038 * head_scale, 0.134 * head_scale, -0.100 * head_scale + face_dz))
				head_node.add_child(eh)
		15: # Floating Golden Angel Halo (dims when hiding so stealth stays fair)
			var halo_mat := _make_mat(Color(1.0, 0.86, 0.22))
			halo_mat.emission_enabled = true
			halo_mat.emission = Color(1.0, 0.80, 0.15)
			halo_mat.emission_energy_multiplier = 1.6
			_stealth_dim_mats.append({"mat": halo_mat, "base_energy": 1.6})
			var halo := MeshInstance3D.new()
			var halo_torus := TorusMesh.new()
			halo_torus.inner_radius = 0.068 * head_scale
			halo_torus.outer_radius = 0.088 * head_scale
			halo_torus.rings = 16
			halo_torus.ring_segments = 8
			halo_torus.material = halo_mat
			halo.mesh = halo_torus
			halo.position = Vector3(0.0, 0.305 * head_scale, 0.0)
			halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			head_node.add_child(halo)
		16: # Devil Horns
			var horn_mat := _make_mat(Color(0.76, 0.08, 0.10))
			for sx in [-1.0, 1.0]:
				var horn := _create_cylinder(0.008 * head_scale, 0.024 * head_scale, 0.095 * head_scale, horn_mat, Vector3(sx * 0.062, 0.242, -0.040) * head_scale)
				horn.rotation_degrees = Vector3(18.0, 0.0, -sx * 22.0)
				head_node.add_child(horn)
		19: # Tinfoil Hat [REFLECT]: shimmering metallic cone
			var foil_mat := _make_reflective_mat(Color(0.68, 0.70, 0.74), Color(0.98, 0.99, 1.0), 2.8, 0.4, true)
			foil_mat.metallic = 0.75
			foil_mat.roughness = 0.22
			var f_brim := _create_superellipse_column(0.225 * head_scale, 0.225 * head_scale, 0.232 * head_scale, 0.232 * head_scale, 0.225 * head_scale, 0.225 * head_scale, 0.022 * head_scale, foil_mat, Vector3(0.0, 0.205 * head_scale, 0.006 * head_scale), 2.0, 14)
			var f_cone := _create_cylinder(0.015 * head_scale, 0.092 * head_scale, 0.175 * head_scale, foil_mat, Vector3(0.0, 0.295 * head_scale, 0.006 * head_scale))
			head_node.add_child(f_brim)
			head_node.add_child(f_cone)
		20: # VOIP LED Visor [MIC]: 5 equalizer bars across eyes driven by voice amplitude
			var v_housing := _create_box(Vector3(0.180, 0.046, 0.022) * head_scale, _make_mat(Color(0.05, 0.05, 0.07)), Vector3(0.0, 0.132 * head_scale, -0.096 * head_scale + face_dz))
			head_node.add_child(v_housing)
			for bi in range(5):
				var bx: float = (-0.056 + float(bi) * 0.028) * head_scale
				var bar_mat := _make_mat(Color(0.10, 0.85, 0.95))
				bar_mat.emission_enabled = true
				bar_mat.emission = Color(0.12, 0.95, 1.0)
				bar_mat.emission_energy_multiplier = 0.15
				var bar_n := _create_box(Vector3(0.016, 0.028, 0.008) * head_scale, bar_mat, Vector3(bx, 0.132 * head_scale, -0.107 * head_scale + face_dz))
				head_node.add_child(bar_n)
				_voip_bar_nodes.append(bar_n)
				_voip_bar_mats.append(bar_mat)
		21: # Propeller Beanie [MOVE]: colorful cap + spinning rotor driven by speed/chase
			var b_l := _create_ellipsoid(0.068 * head_scale, 0.062 * head_scale, 0.104 * head_scale, _make_mat(Color(0.86, 0.20, 0.22)), Vector3(-0.042, 0.212, 0.008) * head_scale, 12, 8)
			var b_r := _create_ellipsoid(0.068 * head_scale, 0.062 * head_scale, 0.104 * head_scale, _make_mat(Color(0.18, 0.48, 0.86)), Vector3(0.042, 0.212, 0.008) * head_scale, 12, 8)
			var brim := _create_superellipse_column(0.176 * head_scale, 0.088 * head_scale, 0.182 * head_scale, 0.092 * head_scale, 0.176 * head_scale, 0.088 * head_scale, 0.014 * head_scale, _make_mat(Color(0.95, 0.78, 0.16)), Vector3(0.0, 0.194, -0.104) * head_scale, 2.4, 14)
			var pin := _create_cylinder(0.010 * head_scale, 0.012 * head_scale, 0.036 * head_scale, _make_mat(Color(0.92, 0.92, 0.94)), Vector3(0.0, 0.272 * head_scale, 0.008 * head_scale))
			_propeller_rotor = Node3D.new()
			_propeller_rotor.name = "PropellerRotor"
			_propeller_rotor.position = Vector3(0.0, 0.290 * head_scale, 0.008 * head_scale)
			var blade_a := _create_box(Vector3(0.220, 0.008, 0.026) * head_scale, _make_mat(Color(0.98, 0.86, 0.14)), Vector3.ZERO)
			var blade_b := _create_box(Vector3(0.026, 0.008, 0.220) * head_scale, _make_mat(Color(0.22, 0.82, 0.36)), Vector3.ZERO)
			_propeller_rotor.add_child(blade_a)
			_propeller_rotor.add_child(blade_b)
			head_node.add_child(b_l)
			head_node.add_child(b_r)
			head_node.add_child(brim)
			head_node.add_child(pin)
			head_node.add_child(_propeller_rotor)
		22: # Miner Hardhat [EMF]: yellow helmet + brass front lamp that flickers near ghosts
			var mh_mat := _make_mat(Color(0.92, 0.68, 0.14))
			var dome := _create_ellipsoid(0.108 * head_scale, 0.072 * head_scale, 0.114 * head_scale, mh_mat, Vector3(0.0, 0.216 * head_scale, 0.008 * head_scale))
			var housing := _create_box(Vector3(0.056, 0.050, 0.044) * head_scale, _make_mat(Color(0.30, 0.28, 0.24)), Vector3(0.0, 0.226 * head_scale, -0.106 * head_scale))
			_emf_lamp_mat = _make_mat(Color(1.0, 0.90, 0.60))
			_emf_lamp_mat.emission_enabled = true
			_emf_lamp_mat.emission = Color(1.0, 0.88, 0.55)
			_emf_lamp_mat.emission_energy_multiplier = 0.5
			var bulb := _create_box(Vector3(0.040, 0.036, 0.012) * head_scale, _emf_lamp_mat, Vector3(0.0, 0.226 * head_scale, -0.130 * head_scale))
			head_node.add_child(dome)
			head_node.add_child(housing)
			head_node.add_child(bulb)
		24: # Phosphor Skull Mask [GLOW]: matte-black lower skull + charge-and-fade bone teeth & eye rings
			var mask_bg := _make_mat(Color(0.06, 0.06, 0.07))
			var jaw_bone := _make_phosphor_mat(Color(0.80, 0.84, 0.78), Color(0.35, 1.0, 0.50), 2.7)
			var skull_face := _create_box(Vector3(0.168, 0.132, 0.022) * head_scale, mask_bg, Vector3(0.0, 0.095 * head_scale, -0.094 * head_scale + face_dz))
			var grin_bar := _create_box(Vector3(0.105, 0.026, 0.010) * head_scale, jaw_bone, Vector3(0.0, 0.074 * head_scale, -0.106 * head_scale + face_dz))
			var nose_bone := _create_box(Vector3(0.020, 0.028, 0.010) * head_scale, jaw_bone, Vector3(0.0, 0.108 * head_scale, -0.106 * head_scale + face_dz))
			head_node.add_child(skull_face)
			head_node.add_child(grin_bar)
			head_node.add_child(nose_bone)
			for sx in [-1.0, 1.0]:
				var ring := _create_box(Vector3(0.040, 0.032, 0.010) * head_scale, jaw_bone, Vector3(sx * 0.038 * head_scale, 0.142 * head_scale, -0.106 * head_scale + face_dz))
				head_node.add_child(ring)
		25: # Glow Star Face Stickers [GLOW + UV]: phosphor cheek stars that also pop extra bright under UV
			var sticker_mat := _make_phosphor_mat(Color(0.90, 0.82, 0.96), Color(0.75, 0.45, 1.0), 2.3)
			var sticker_nodes: Array[Node3D] = []
			for st_pos in [
				Vector3(-0.056, 0.096, -0.092) * head_scale,
				Vector3(0.056,  0.096, -0.092) * head_scale,
				Vector3(0.0,    0.172, -0.090) * head_scale,
			]:
				var st := _create_box(Vector3(0.022, 0.022, 0.008) * head_scale, sticker_mat, st_pos)
				st.rotation_degrees.z = 45.0
				head_node.add_child(st)
				sticker_nodes.append(st)
			_uv_entries.append({"mat": sticker_mat, "nodes": sticker_nodes, "uv_col": Color(0.86, 0.48, 1.0), "max_energy": 2.9, "hide_when_unlit": false})


func _get_palette() -> Dictionary:
	return get_character_palette(character_name)


static func get_character_palette(p_name: String) -> Dictionary:
	var norm := p_name.to_lower()
	if "syazril" in norm:
		return {
			"skin":  Color(0.678, 0.490, 0.369), # Exact syazril_face.png cheek-matched skin
			"shirt": Color(0.085, 0.135, 0.270), # Dark navy blue Adidas tee
			"pants": Color(0.11, 0.15, 0.24),    # Dark wash denim jeans
			"shoes": Color(0.91, 0.91, 0.89),    # White sneakers
			"hair":  Color(0.11, 0.11, 0.13),    # Textured black hair
		}
	elif "syahirul" in norm:
		return {
			"skin":  Color(0.804, 0.596, 0.549), # Exact syahirul_face.png edge skin
			"shirt": Color(0.74, 0.10, 0.19),    # Vivid crimson red crewneck tee
			"pants": Color(0.66, 0.58, 0.46),    # Khaki/beige chinos
			"shoes": Color(0.15, 0.13, 0.12),    # Dark casual shoes
			"hair":  Color(0.12, 0.11, 0.12),    # Dark hair
		}
	elif "amelya" in norm:
		return {
			"skin":   Color(0.698, 0.557, 0.502), # Exact amelya_face.png cheek-matched skin
			"shirt":  Color(0.24, 0.44, 0.34),    # Rich emerald/sage green baju kurung moden
			"tudung": Color(0.44, 0.62, 0.52),    # Soft sage green tudung
			"pants":  Color(0.20, 0.38, 0.29),    # Deep forest emerald silk skirt
			"shoes":  Color(0.18, 0.16, 0.15),    # Modest dark espresso shoes
			"hair":   Color(0.44, 0.62, 0.52),
		}
	elif "aleysa" in norm:
		return {
			"skin":   Color(0.843, 0.643, 0.510), # Exact aleysa_face.png cheek-matched skin
			"shirt":  Color(0.78, 0.46, 0.56),    # Pastel blossom rose baju kurung
			"tudung": Color(0.84, 0.56, 0.65),    # Soft pastel rose blush tudung
			"pants":  Color(0.72, 0.40, 0.50),    # Matching blossom rose skirt
			"shoes":  Color(0.92, 0.90, 0.88),    # Light off-white/cream flats
			"hair":   Color(0.84, 0.56, 0.65),
		}
	return {
		"skin":  Color(0.80, 0.62, 0.48),
		"shirt": Color(0.30, 0.34, 0.40),
		"pants": Color(0.18, 0.20, 0.24),
		"shoes": Color(0.80, 0.80, 0.80),
		"hair":  Color(0.12, 0.10, 0.09),
	}


func _make_mat(col: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	return mat


func _make_textured_mat(tex: Texture2D, tint: Color = Color.WHITE, flip_h: bool = false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.roughness = 0.88
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if flip_h:
		mat.uv1_scale = Vector3(-1.0, 1.0, 1.0)
		mat.uv1_offset = Vector3(1.0, 0.0, 0.0)
	return mat


func _create_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mi.mesh = box
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _create_cylinder(r_top: float, r_bot: float, height: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bot
	cyl.height = height
	cyl.radial_segments = 14
	cyl.material = mat
	mi.mesh = cyl
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func get_fp_arm_profile() -> Dictionary:
	## Returns matching colors and wrist/sleeve cosmetic details for the 1st-person arm viewmodel.
	var norm := character_name.to_lower()
	var is_aleysa := ("aleysa" in norm)
	var is_amelya := ("amelya" in norm)
	var is_syazril := ("syazril" in norm)
	var is_syahirul := ("syahirul" in norm)
	var is_custom := (norm == "custom" or norm == "survivor") or (not (is_aleysa or is_amelya or is_syazril or is_syahirul))
	var pal: Dictionary = _get_custom_palette() if is_custom else _get_palette()
	var top_style: int = int(custom_avatar.get("top_style", 0)) if is_custom else 0
	var long_sleeve: bool = is_aleysa or is_amelya or (is_custom and ((not is_male) or (top_style in [1, 2, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14])))
	var watch_style: String = "gshock" if is_syazril else ""
	var cuff_band_col := Color(0.0, 0.0, 0.0, 0.0)
	if is_custom and top_style == 7:
		cuff_band_col = Color(0.86, 0.88, 0.90, 1.0)
	elif is_custom and top_style == 8:
		cuff_band_col = Color(0.84, 0.94, 0.22, 1.0)
	return {
		"skin": pal.get("skin", Color(0.80, 0.62, 0.48)),
		"sleeve": pal.get("shirt", Color(0.25, 0.25, 0.30)),
		"long_sleeve": long_sleeve,
		"arm_slim": 0.88 if (is_aleysa or is_amelya or (is_custom and not is_male)) else 1.0,
		"watch_style": watch_style,
		"bracelet": is_aleysa,
		"lace_cuff": is_amelya,
		"cuff_band_col": cuff_band_col,
		"gloves": is_custom and (top_style in [7, 8]),
	}


func _add_tri_outward_raw(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ref_center: Vector3) -> void:
	var desired := ((a + b + c) / 3.0 - ref_center).normalized()
	var n_ac_ab := (c - a).cross(b - a)
	if n_ac_ab.dot(desired) >= 0.0:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	else:
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)


func _create_superellipse_column(w_top: float, d_top: float, w_mid: float, d_mid: float, w_bot: float, d_bot: float, height: float, mat: Material, pos: Vector3, exponent: float = 3.2, segs: int = 16) -> MeshInstance3D:
	## Smoothly beveled superellipse column keeping front/back faces nearly flat
	## so existing chest badges, hijabs, collars, and vests remain 100% flush.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := height * 0.5
	var p_exp: float = 2.0 / maxf(exponent, 1.0)
	var ring_specs := [
		[-hh, w_bot * 0.88, d_bot * 0.88],
		[-hh * 0.72, w_bot, d_bot],
		[0.0, w_mid, d_mid],
		[hh * 0.72, w_top, d_top],
		[hh, w_top * 0.88, d_top * 0.88],
	]
	var rings: Array = []
	for sp in ring_specs:
		var ry: float = float(sp[0])
		var rx: float = float(sp[1]) * 0.5
		var rz: float = float(sp[2]) * 0.5
		var ring: Array[Vector3] = []
		for s in range(segs):
			var a: float = TAU * float(s) / float(segs)
			var ca := cos(a)
			var sa := sin(a)
			var sx: float = signf(ca) * pow(absf(ca), p_exp) * rx
			var sz: float = signf(sa) * pow(absf(sa), p_exp) * rz
			ring.append(Vector3(sx, ry, sz))
		rings.append(ring)

	var center := Vector3.ZERO
	for r_i in range(rings.size() - 1):
		var r0: Array[Vector3] = rings[r_i]
		var r1: Array[Vector3] = rings[r_i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			_add_tri_outward_raw(st, r0[s], r0[sn], r1[sn], center)
			_add_tri_outward_raw(st, r0[s], r1[sn], r1[s], center)

	var bot_c := Vector3(0.0, -hh, 0.0)
	var top_c := Vector3(0.0, hh, 0.0)
	var r_bot: Array[Vector3] = rings[0]
	var r_top: Array[Vector3] = rings[rings.size() - 1]
	for s in range(segs):
		var sn := (s + 1) % segs
		_add_tri_outward_raw(st, r_bot[s], bot_c, r_bot[sn], center)
		_add_tri_outward_raw(st, r_top[s], r_top[sn], top_c, center)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _create_ellipsoid(rx: float, ry: float, rz: float, mat: Material, pos: Vector3, segs: int = 14, rings: int = 8) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = segs
	sm.rings = rings
	sm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.scale = Vector3(rx, ry, rz)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _create_tapered_limb(rx_top: float, rz_top: float, rx_bot: float, rz_bot: float, height: float, mat: Material, pos: Vector3, segs: int = 12) -> MeshInstance3D:
	## Smooth tapered elliptical limb with rounded dome caps at joints.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh := height * 0.5
	var cap_top := minf(hh * 0.32, (rx_top + rz_top) * 0.42)
	var cap_bot := minf(hh * 0.32, (rx_bot + rz_bot) * 0.42)
	var ring_specs := [
		[-hh, rx_bot * 0.42, rz_bot * 0.42],
		[-hh + cap_bot * 0.45, rx_bot * 0.88, rz_bot * 0.88],
		[-hh + cap_bot, rx_bot, rz_bot],
		[0.0, (rx_top + rx_bot) * 0.51, (rz_top + rz_bot) * 0.51],
		[hh - cap_top, rx_top, rz_top],
		[hh - cap_top * 0.45, rx_top * 0.88, rz_top * 0.88],
		[hh, rx_top * 0.42, rz_top * 0.42],
	]
	var rings: Array = []
	for sp in ring_specs:
		var ry: float = float(sp[0])
		var rx: float = float(sp[1])
		var rz: float = float(sp[2])
		var ring: Array[Vector3] = []
		for s in range(segs):
			var a: float = TAU * float(s) / float(segs)
			ring.append(Vector3(cos(a) * rx, ry, sin(a) * rz))
		rings.append(ring)

	var center := Vector3.ZERO
	for r_i in range(rings.size() - 1):
		var r0: Array[Vector3] = rings[r_i]
		var r1: Array[Vector3] = rings[r_i + 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			_add_tri_outward_raw(st, r0[s], r0[sn], r1[sn], center)
			_add_tri_outward_raw(st, r0[s], r1[sn], r1[s], center)

	var bot_c := Vector3(0.0, -hh - cap_bot * 0.14, 0.0)
	var top_c := Vector3(0.0, hh + cap_top * 0.14, 0.0)
	var r_bot: Array[Vector3] = rings[0]
	var r_top: Array[Vector3] = rings[rings.size() - 1]
	for s in range(segs):
		var sn := (s + 1) % segs
		_add_tri_outward_raw(st, r_bot[s], bot_c, r_bot[sn], center)
		_add_tri_outward_raw(st, r_top[s], r_top[sn], top_c, center)

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


func _create_sculpted_hand_mesh(limb_thickness: float, skin_mat: Material) -> Node3D:
	var hand_root := Node3D.new()
	var palm := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.036
	sm.height = 0.072
	sm.radial_segments = 10
	sm.rings = 6
	sm.material = skin_mat
	palm.mesh = sm
	palm.scale = Vector3(0.92 * limb_thickness, 1.05, 0.66 * limb_thickness)
	palm.position = Vector3(0.0, -0.036, 0.0)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hand_root.add_child(palm)

	var fingers := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.028
	fm.height = 0.056
	fm.radial_segments = 10
	fm.rings = 5
	fm.material = skin_mat
	fingers.mesh = fm
	fingers.scale = Vector3(1.06 * limb_thickness, 0.90, 0.72 * limb_thickness)
	fingers.position = Vector3(0.0, -0.068, -0.008 * limb_thickness)
	fingers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	hand_root.add_child(fingers)
	return hand_root


func _create_sculpted_shoe(limb_thickness: float, shoes_mat: Material, sole_mat: Material) -> Node3D:
	var shoe_root := Node3D.new()
	var upper := _create_superellipse_column(
		0.098 * limb_thickness, 0.195 * limb_thickness,
		0.112 * limb_thickness, 0.222 * limb_thickness,
		0.110 * limb_thickness, 0.220 * limb_thickness,
		0.082, shoes_mat, Vector3(0.0, -0.042, -0.04),
		2.6, 14
	)
	shoe_root.add_child(upper)
	var sole := _create_superellipse_column(
		0.114 * limb_thickness, 0.230 * limb_thickness,
		0.116 * limb_thickness, 0.234 * limb_thickness,
		0.114 * limb_thickness, 0.230 * limb_thickness,
		0.025, sole_mat, Vector3(0.0, -0.085, -0.04),
		2.6, 14
	)
	shoe_root.add_child(sole)
	return shoe_root


func _reset_cosmetic_tracking() -> void:
	_reflective_mats.clear()
	_glint_mats.clear()
	_uv_entries.clear()
	_phosphor_mats.clear()
	_phosphor_charge = 0.0
	_ecg_bar_mats.clear()
	_ecg_phase = 0.0
	_voip_bar_nodes.clear()
	_voip_bar_mats.clear()
	_propeller_rotor = null
	_nvg_mats.clear()
	_emf_lamp_mat = null
	_emf_phase = 0.0
	_jetpack_flame_mats.clear()
	_jetpack_flame_nodes.clear()
	_sneaker_led_l_mat = null
	_sneaker_led_r_mat = null
	_paper_bag_calm.clear()
	_paper_bag_panic.clear()
	_paper_bag_downed.clear()
	_stealth_dim_mats.clear()
	_cosmetic_anim_t = 0.0


func _make_reflective_mat(base_col: Color, flare_col: Color, max_energy: float = 2.8, phase: float = 0.0, shimmer: bool = false) -> StandardMaterial3D:
	var mat := _make_mat(base_col)
	mat.roughness = 0.35
	mat.metallic = 0.35
	mat.emission_enabled = true
	mat.emission = flare_col
	mat.emission_energy_multiplier = 0.0
	_reflective_mats.append({
		"mat": mat,
		"base_col": base_col,
		"flare_col": flare_col,
		"max_energy": max_energy,
		"phase": phase,
		"shimmer": shimmer,
	})
	return mat


func _make_glint_mat(base_col: Color, glint_col: Color, max_energy: float = 2.4) -> StandardMaterial3D:
	var mat := _make_mat(base_col)
	mat.emission_enabled = true
	mat.emission = glint_col
	mat.emission_energy_multiplier = 0.0
	_glint_mats.append({
		"mat": mat,
		"base_col": base_col,
		"glint_col": glint_col,
		"max_energy": max_energy,
	})
	return mat


func _make_uv_mat(uv_col: Color) -> StandardMaterial3D:
	var mat := _make_mat(uv_col)
	mat.emission_enabled = true
	mat.emission = uv_col
	mat.emission_energy_multiplier = 0.0
	return mat


func _make_phosphor_mat(base_col: Color, glow_col: Color, max_energy: float = 2.5) -> StandardMaterial3D:
	var mat := _make_mat(base_col)
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = 0.0
	_phosphor_mats.append({
		"mat": mat,
		"base_col": base_col,
		"glow_col": glow_col,
		"max_energy": max_energy,
	})
	return mat


func _add_chest_ecg_bars(_chest_h: float, _chest_d: float, center_pos: Vector3, count: int) -> void:
	var span := 0.11
	for i in range(count):
		var bx: float = center_pos.x + lerpf(-span * 0.5, span * 0.5, float(i) / maxf(float(count - 1), 1.0))
		var bar_mat := _make_mat(Color(0.20, 0.95, 0.42))
		bar_mat.emission_enabled = true
		bar_mat.emission = Color(0.20, 0.95, 0.42)
		bar_mat.emission_energy_multiplier = 0.8
		_ecg_bar_mats.append(bar_mat)
		var bar_h: float = 0.036 if (i % 2 == 1) else 0.022
		chest_node.add_child(_create_box(Vector3(0.018, bar_h, 0.008), bar_mat, Vector3(bx, center_pos.y, center_pos.z)))


func _build_custom_limb_details(_height_mult: float, limb_thickness: float, arm_len: float, forearm_len: float, thigh_len: float, shin_len: float) -> void:
	var top_style: int = int(custom_avatar.get("top_style", 0))
	var acc: int = int(custom_avatar.get("accessory", 0))
	var shoes_style: int = clampi(int(custom_avatar.get("shoes_style", 0)), 0, 2)
	var psx_mode := (_psx_rig != null)

	# 1. Sleeve cuffs / arm stripes for Rider (7), Firefighter (8), Glow Skeleton (10), PJ stars (14)
	# (Painted directly on the real 3D PSX sleeves/legs when psx_mode == true!)
	if not psx_mode:
		if top_style == 7 or top_style == 8:
			var band_c := Color(0.96, 1.0, 1.0) if top_style == 7 else Color(0.88, 1.0, 0.22)
			var base_c := Color(0.58, 0.60, 0.64) if top_style == 7 else Color(0.58, 0.68, 0.18)
			var band_mat := _make_reflective_mat(base_c, band_c, 2.8)
			for f_arm in [left_forearm, right_forearm]:
				if f_arm:
					f_arm.add_child(_create_box(Vector3(0.092 * limb_thickness, 0.042, 0.092 * limb_thickness), band_mat, Vector3(0.0, -forearm_len * 0.72, 0.0)))
		elif top_style == 10:
			var bone_mat := _make_phosphor_mat(Color(0.78, 0.82, 0.76), Color(0.32, 1.0, 0.48), 2.5)
			for u_arm in [left_upper_arm, right_upper_arm]:
				if u_arm:
					u_arm.add_child(_create_box(Vector3(0.098 * limb_thickness, arm_len * 0.68, 0.022), bone_mat, Vector3(0.0, -arm_len * 0.48, 0.0)))
			for leg_part in [[left_thigh, thigh_len], [right_thigh, thigh_len], [left_shin, shin_len], [right_shin, shin_len]]:
				var limb_n: Node3D = leg_part[0]
				var seg_l: float = float(leg_part[1])
				if limb_n:
					limb_n.add_child(_create_box(Vector3(0.024, seg_l * 0.76, 0.145 * limb_thickness), bone_mat, Vector3(0.0, -seg_l * 0.48, 0.0)))
		elif top_style == 14:
			var pj_star := _make_phosphor_mat(Color(0.75, 0.86, 0.90), Color(0.42, 0.96, 1.0), 2.2)
			for leg_pair in [left_thigh, right_thigh]:
				if leg_pair:
					var st := _create_box(Vector3(0.030, 0.030, 0.145 * limb_thickness), pj_star, Vector3(0.0, -thigh_len * 0.52, 0.0))
					st.rotation_degrees.z = 45.0
					leg_pair.add_child(st)

	# 2. Glowstick Wristbands paired with Glowstick Necklace (accessory 23)
	if acc == 23:
		var wrist_mat := _make_phosphor_mat(Color(0.68, 0.90, 0.72), Color(0.28, 1.0, 0.65), 2.8)
		if psx_mode:
			for wa in [_psx_rig.left_wrist_anchor, _psx_rig.right_wrist_anchor]:
				if wa:
					var wr := MeshInstance3D.new()
					var tm := TorusMesh.new()
					tm.inner_radius = 0.030
					tm.outer_radius = 0.042
					tm.rings = 14
					tm.ring_segments = 6
					tm.material = wrist_mat
					wr.mesh = tm
					wa.add_child(wr)
		else:
			for f_arm in [left_forearm, right_forearm]:
				if f_arm:
					f_arm.add_child(_create_box(Vector3(0.094 * limb_thickness, 0.026, 0.094 * limb_thickness), wrist_mat, Vector3(0.0, -forearm_len * 0.88, 0.0)))

	# 3. Shoes Style (1 = LED Sneakers, 2 = Glow-in-the-Dark Shoes — shader-painted on real PSX shoes!)
	if not psx_mode:
		if shoes_style == 1:
			_sneaker_led_l_mat = _make_mat(Color(0.18, 0.85, 1.0))
			_sneaker_led_l_mat.emission_enabled = true
			_sneaker_led_l_mat.emission = Color(0.18, 0.92, 1.0)
			_sneaker_led_l_mat.emission_energy_multiplier = 0.0
			_sneaker_led_r_mat = _make_mat(Color(1.0, 0.25, 0.30))
			_sneaker_led_r_mat.emission_enabled = true
			_sneaker_led_r_mat.emission = Color(1.0, 0.28, 0.32)
			_sneaker_led_r_mat.emission_energy_multiplier = 0.0
			if left_foot:
				left_foot.add_child(_create_box(Vector3(0.122 * limb_thickness, 0.020, 0.236 * limb_thickness), _sneaker_led_l_mat, Vector3(0.0, -0.072, -0.04)))
			if right_foot:
				right_foot.add_child(_create_box(Vector3(0.122 * limb_thickness, 0.020, 0.236 * limb_thickness), _sneaker_led_r_mat, Vector3(0.0, -0.072, -0.04)))
		elif shoes_style == 2:
			var glow_shoe_mat := _make_phosphor_mat(Color(0.80, 0.90, 0.82), Color(0.35, 1.0, 0.55), 2.4)
			for foot_n in [left_foot, right_foot]:
				if foot_n:
					foot_n.add_child(_create_box(Vector3(0.120 * limb_thickness, 0.022, 0.234 * limb_thickness), glow_shoe_mat, Vector3(0.0, -0.072, -0.04)))
					foot_n.add_child(_create_box(Vector3(0.068 * limb_thickness, 0.014, 0.110 * limb_thickness), glow_shoe_mat, Vector3(0.0, 0.002, -0.065)))


func set_phosphor_charge(val: float) -> void:
	_phosphor_charge = clampf(val, 0.0, 1.0)


func get_phosphor_charge() -> float:
	return _phosphor_charge


func update_cosmetic_reactivity(
	delta: float,
	beam_hit: float,
	uv_hit: float,
	ambient_charge: float,
	sanity_ratio: float,
	ghost_proximity: float,
	is_chased: bool,
	is_hiding: bool,
	is_downed: bool,
	move_speed: float,
	is_crouching: bool,
	voip_level: float
) -> void:
	_cosmetic_anim_t += delta

	# Phosphor Glow-in-the-Dark charge & 22-second dark fade decay
	var total_charge_rate: float = beam_hit * 0.65 + uv_hit * 2.6 + (ambient_charge * 0.35 if ambient_charge >= 0.25 else 0.0)
	if total_charge_rate > 0.02:
		_phosphor_charge = clampf(_phosphor_charge + total_charge_rate * delta, 0.0, 1.0)
	else:
		_phosphor_charge *= exp(-delta / 22.0)

	# 1. Flashlight-Reflective Strips & Shimmer Panels
	var safe_beam := clampf(beam_hit, 0.0, 1.0)
	for entry in _reflective_mats:
		var mat: StandardMaterial3D = entry["mat"]
		if not is_instance_valid(mat):
			continue
		var level := safe_beam
		if bool(entry.get("shimmer", false)) and safe_beam > 0.01:
			var wave := 0.45 + 0.55 * sin(_cosmetic_anim_t * 14.0 + float(entry.get("phase", 0.0)))
			level *= wave
		mat.emission_energy_multiplier = float(entry["max_energy"]) * level
		mat.albedo_color = (entry["base_col"] as Color).lerp(entry["flare_col"] as Color, clampf(level * 0.75, 0.0, 1.0))

	# 2. Eyewear & Visor Lens Glint (tight angular flash)
	var glint_lv := pow(safe_beam, 1.55)
	for entry in _glint_mats:
		var mat: StandardMaterial3D = entry["mat"]
		if is_instance_valid(mat):
			mat.emission_energy_multiplier = float(entry["max_energy"]) * glint_lv

	# 3. UV-Only Reactive Markings
	var safe_uv := clampf(uv_hit, 0.0, 1.0)
	for entry in _uv_entries:
		var mat: StandardMaterial3D = entry["mat"]
		if is_instance_valid(mat):
			mat.emission_energy_multiplier = float(entry["max_energy"]) * safe_uv
		if bool(entry.get("hide_when_unlit", false)):
			var vis := safe_uv > 0.06
			for n in (entry["nodes"] as Array):
				if is_instance_valid(n):
					(n as Node3D).visible = vis

	# 4. Glow-in-the-Dark (Phosphorescent): stands out in darkness, pops immediately under UV
	var darkness_contrast := clampf(1.0 - ambient_charge * 0.65, 0.25, 1.0)
	var phosphor_vis := clampf(maxf(_phosphor_charge * darkness_contrast, safe_uv * 1.05), 0.0, 1.0)
	for entry in _phosphor_mats:
		var mat: StandardMaterial3D = entry["mat"]
		if not is_instance_valid(mat):
			continue
		mat.emission_energy_multiplier = float(entry["max_energy"]) * phosphor_vis
		mat.albedo_color = (entry["base_col"] as Color).lerp(entry["glow_col"] as Color, clampf(phosphor_vis * 0.85, 0.0, 1.0))

	# 5. ECG Heartbeat Strip (Hospital Gown / ECG Tech Jacket)
	if not _ecg_bar_mats.is_empty():
		var stress := clampf(maxf(1.0 - sanity_ratio, maxf(ghost_proximity, 1.0 if is_chased else 0.0)), 0.0, 1.0)
		_ecg_phase += delta * lerpf(4.0, 16.0, stress)
		var ecg_col := Color(0.20, 0.95, 0.42)
		if stress > 0.65 or is_downed:
			ecg_col = Color(1.0, 0.18, 0.18)
		elif stress > 0.30:
			ecg_col = Color(1.0, 0.78, 0.16)
		var hide_mult := 0.08 if is_hiding else 1.0
		for bi in range(_ecg_bar_mats.size()):
			var bmat: StandardMaterial3D = _ecg_bar_mats[bi]
			if not is_instance_valid(bmat):
				continue
			var pulse := clampf(0.35 + 0.65 * sin(_ecg_phase - float(bi) * 0.9), 0.08, 1.0)
			bmat.albedo_color = ecg_col
			bmat.emission = ecg_col
			bmat.emission_energy_multiplier = (1.6 * pulse) * hide_mult

	# 6. VOIP LED Visor
	if not _voip_bar_mats.is_empty():
		var safe_voip := 0.0 if is_hiding else clampf(voip_level, 0.0, 1.0)
		for vi in range(_voip_bar_mats.size()):
			var vmat := _voip_bar_mats[vi]
			var vnode := _voip_bar_nodes[vi]
			var bar_wave := 0.65 + 0.35 * sin(_cosmetic_anim_t * 22.0 + float(vi) * 1.4)
			var bar_lv := safe_voip * bar_wave
			if is_instance_valid(vmat):
				vmat.emission_energy_multiplier = (0.10 if is_hiding else 0.18) + bar_lv * 2.2
			if is_instance_valid(vnode):
				vnode.scale.y = clampf(0.35 + bar_lv * 1.35, 0.35, 1.75)

	# 7. Propeller Beanie Rotor
	if _propeller_rotor and is_instance_valid(_propeller_rotor):
		if not is_hiding:
			var spin_rate := 0.6 + move_speed * 2.4 + (8.0 if is_chased else 0.0)
			_propeller_rotor.rotate_y(spin_rate * delta)

	# 8. Tactical NVG Lenses (soft green glow in pitch dark, off while hiding)
	for nmat in _nvg_mats:
		if is_instance_valid(nmat):
			var nvg_on := (not is_hiding) and (ambient_charge < 0.45)
			nmat.emission_energy_multiplier = (0.95 if is_crouching else 0.55) if nvg_on else 0.0

	# 9. Miner Hardhat EMF Lamp (flickers near ghosts, off when hiding)
	if _emf_lamp_mat and is_instance_valid(_emf_lamp_mat):
		if is_hiding:
			_emf_lamp_mat.emission_energy_multiplier = 0.0
		else:
			var emf_stress := clampf(maxf(ghost_proximity, 1.0 if is_chased else 0.0), 0.0, 1.0)
			if emf_stress > 0.12:
				_emf_phase += delta * lerpf(8.0, 26.0, emf_stress)
				var flick := 0.15 if fmod(_emf_phase, 1.7) > 1.15 else (0.7 + 0.5 * sin(_emf_phase * 2.3))
				_emf_lamp_mat.emission_energy_multiplier = clampf(flick * 1.35, 0.1, 1.8)
			else:
				_emf_lamp_mat.emission_energy_multiplier = 0.42

	# 10. Twin-Thruster Jetpack Flames (embers idle, sprint roar, off crouching/hiding)
	if not _jetpack_flame_mats.is_empty():
		var show_flames := (not is_hiding) and (not is_crouching)
		var sprint_ratio := clampf((move_speed - 3.0) / 3.5, 0.0, 1.0) if show_flames else 0.0
		var energy := 0.0 if not show_flames else lerpf(0.35, 2.6, sprint_ratio)
		var y_sc := lerpf(0.65, 1.75 + 0.25 * sin(_cosmetic_anim_t * 32.0), sprint_ratio)
		for ji in range(_jetpack_flame_mats.size()):
			var jmat := _jetpack_flame_mats[ji]
			var jnode := _jetpack_flame_nodes[ji]
			if is_instance_valid(jmat):
				jmat.emission_energy_multiplier = energy
			if is_instance_valid(jnode):
				jnode.visible = show_flames
				jnode.scale = Vector3(1.0 + sprint_ratio * 0.25, y_sc, 1.0 + sprint_ratio * 0.25)

	# 11. LED Sneakers alternating step flash (dark when crouched/idle/hiding)
	var led_l := 0.0
	var led_r := 0.0
	if (move_speed > 0.35) and (not is_crouching) and (not is_hiding):
		var s_sin := sin(walk_cycle)
		led_l = clampf(s_sin, 0.0, 1.0)
		led_r = clampf(-s_sin, 0.0, 1.0)
	if _sneaker_led_l_mat and _sneaker_led_r_mat:
		_sneaker_led_l_mat.emission_energy_multiplier = led_l * 2.2
		_sneaker_led_r_mat.emission_energy_multiplier = led_r * 2.2

	if _psx_rig:
		_psx_rig.update_custom_shader_fx(safe_beam, safe_uv, phosphor_vis, _cosmetic_anim_t, led_l, led_r)

	# 12. Paper Bag Expression (Downed X_X -> Panicked O_O -> Calm)
	if not _paper_bag_calm.is_empty():
		var show_downed := is_downed
		var show_panic := (not is_downed) and (is_chased or sanity_ratio < 0.45 or ghost_proximity > 0.55)
		var show_calm := (not show_downed) and (not show_panic)
		for n in _paper_bag_calm:
			if is_instance_valid(n): n.visible = show_calm
		for n in _paper_bag_panic:
			if is_instance_valid(n): n.visible = show_panic
		for n in _paper_bag_downed:
			if is_instance_valid(n): n.visible = show_downed

	# 13. Stealth-Safe Dimming for static-emissive items (Pumpkin / Angel Halo) when hiding
	for entry in _stealth_dim_mats:
		var smat: StandardMaterial3D = entry["mat"]
		if is_instance_valid(smat):
			smat.emission_energy_multiplier = float(entry["base_energy"]) * (0.04 if is_hiding else 1.0)
