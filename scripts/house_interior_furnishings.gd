@tool
class_name HouseInteriorFurnishings
extends Node3D

## Modular Malaysian ancestral-bungalow interior furnishings and overhead framing.
## Adds natural sightline dividers, lounge/parlor/dining groupings, bedroom anchors,
## ceiling rafters, fans, and pendant lighting to make the house feel tighter and more
## mazy without obstructing doorways, hiding spots, searchable containers, or AI paths.

const FLOOR_Y: float = 0.015
const CEIL_Y: float = 4.78
const SEARCHABLE_CONTAINER_SCRIPT := preload("res://scripts/searchable_container.gd")

var mat_teak_dark: StandardMaterial3D
var mat_wood_warm: StandardMaterial3D
var mat_rattan_tan: StandardMaterial3D
var mat_cushion_cream: StandardMaterial3D
var mat_cushion_burgundy: StandardMaterial3D
var mat_glass_frosted: StandardMaterial3D
var mat_brass: StandardMaterial3D
var mat_iron_dark: StandardMaterial3D
var mat_ceramic: StandardMaterial3D
var mat_foliage: StandardMaterial3D
var mat_terracotta: StandardMaterial3D
var mat_lamp_shade: StandardMaterial3D
var mat_mirror: StandardMaterial3D
var _book_mats: Array[StandardMaterial3D] = []


func _init() -> void:
	name = "HouseInteriorFurnishings"
	_init_materials()


func _init_materials() -> void:
	mat_teak_dark = _make_mat(Color(0.20, 0.12, 0.07), 0.52)
	mat_wood_warm = _make_mat(Color(0.42, 0.27, 0.15), 0.60)
	mat_rattan_tan = _make_mat(Color(0.56, 0.44, 0.29), 0.72)
	mat_cushion_cream = _make_mat(Color(0.68, 0.63, 0.54), 0.86)
	mat_cushion_burgundy = _make_mat(Color(0.42, 0.16, 0.14), 0.82)
	mat_iron_dark = _make_mat(Color(0.11, 0.11, 0.13), 0.48, 0.65)
	mat_brass = _make_mat(Color(0.74, 0.58, 0.24), 0.30, 0.75)
	mat_ceramic = _make_mat(Color(0.84, 0.82, 0.77), 0.38)
	mat_foliage = _make_mat(Color(0.14, 0.26, 0.13), 0.78)
	mat_terracotta = _make_mat(Color(0.49, 0.25, 0.16), 0.85)
	mat_lamp_shade = _make_mat(Color(0.76, 0.70, 0.56), 0.78)

	mat_glass_frosted = StandardMaterial3D.new()
	mat_glass_frosted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass_frosted.albedo_color = Color(0.72, 0.78, 0.80, 0.30)
	mat_glass_frosted.roughness = 0.22
	mat_glass_frosted.metallic = 0.15

	mat_mirror = _make_mat(Color(0.58, 0.63, 0.66), 0.10, 0.82)

	_book_mats = [
		_make_mat(Color(0.16, 0.22, 0.34), 0.76),  # Navy
		_make_mat(Color(0.24, 0.30, 0.18), 0.78),  # Olive
		_make_mat(Color(0.40, 0.15, 0.14), 0.76),  # Maroon
		_make_mat(Color(0.54, 0.39, 0.17), 0.74),  # Ochre
	]


func _make_mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func build(main_node: Node3D) -> void:
	var saved_transforms: Dictionary = {}
	var old := main_node.get_node_or_null("InteriorMazeFurnishings")
	if old:
		for grp in old.get_children():
			if not (grp is Node3D):
				continue
			for prop in grp.get_children():
				if prop is Node3D:
					saved_transforms["%s/%s" % [grp.name, prop.name]] = (prop as Node3D).transform
		main_node.remove_child(old)
		old.queue_free()

	var root := Node3D.new()
	root.name = "InteriorMazeFurnishings"
	main_node.add_child(root)

	# --- Room 6: Living Room (splits long foyer-to-hall bowling alley) ---
	var r6 := _make_group(root, "Room6_Furnishings")
	_build_slatted_divider(r6, "Rm6_FoyerDivider_West", Vector3(6.6, FLOOR_Y, -5.0), 2.8, 2.25, 0.36, 0.0)
	_build_slatted_divider(r6, "Rm6_FoyerDivider_East", Vector3(14.2, FLOOR_Y, -5.0), 3.0, 2.30, 0.38, 0.0)
	_build_sofa_or_chair(r6, "Rm6_LivingSofa_East", Vector3(13.8, FLOOR_Y, -0.8), 3, -90.0, mat_cushion_cream)
	_build_low_table(r6, "Rm6_LivingCoffeeTable", Vector3(12.4, FLOOR_Y, -0.8), Vector3(0.65, 0.44, 1.35), 0.0)
	_build_sofa_or_chair(r6, "Rm6_LivingArmchair_West", Vector3(7.6, FLOOR_Y, 0.2), 1, 90.0, mat_cushion_burgundy)
	_build_low_table(r6, "Rm6_LivingLampTable", Vector3(7.6, FLOOR_Y, -0.85), Vector3(0.48, 0.55, 0.48), 0.0, true)
	_build_display_cabinet(r6, "Rm6_MidHallDisplay", Vector3(14.5, FLOOR_Y, 4.3), 2.3, 2.20, 0.48, 0.0, "rm6_display_mid", "Display Cabinet")
	_build_console_or_dresser(r6, "Rm6_HallConsole_North", Vector3(4.55, FLOOR_Y, -0.5), 1.7, 0.86, 0.44, 90.0, true, false, "rm6_console_n", "Hall Console Drawer")
	_build_bookcase(r6, "Rm6_HallBookcase_Mid", Vector3(4.55, FLOOR_Y, 4.1), 1.5, 2.10, 0.42, 90.0)
	_build_grandfather_clock(r6, "Rm6_GrandfatherClock", Vector3(4.55, FLOOR_Y, 8.2), 90.0)
	_build_console_or_dresser(r6, "Rm6_HallConsole_South", Vector3(4.60, FLOOR_Y, 12.2), 2.2, 0.88, 0.46, 90.0, false, true, "rm6_console_s", "Hall Console Drawer")
	_build_potted_palm(r6, "Rm6_FoyerPalm_NW", Vector3(4.7, FLOOR_Y, -9.8))
	_build_potted_palm(r6, "Rm6_FoyerPalm_NE", Vector3(15.6, FLOOR_Y, -9.8))

	# --- Rooms 7, 8 & 9: Guest Parlors ---
	var r789 := _make_group(root, "Rooms789_GuestParlorFurnishings")
	_build_display_cabinet(r789, "Rm7_DisplayCabinet_West", Vector3(17.35, FLOOR_Y, -5.8), 2.3, 2.25, 0.50, 90.0, "rm7_display_w", "Parlor Display Cabinet")
	_build_sofa_or_chair(r789, "Rm7_Armchair_East", Vector3(25.0, FLOOR_Y, -5.6), 1, -90.0, mat_cushion_cream)
	_build_slatted_divider(r789, "Rm7_10_Divider_West", Vector3(18.6, FLOOR_Y, -1.8), 2.8, 2.30, 0.38, 0.0)
	_build_slatted_divider(r789, "Rm8_10_Divider_East", Vector3(30.5, FLOOR_Y, -1.8), 3.4, 2.30, 0.38, 0.0)
	_build_console_or_dresser(r789, "Rm8_ParlorCredenza", Vector3(27.55, FLOOR_Y, -7.2), 2.2, 0.90, 0.48, 90.0, true, false, "rm8_credenza", "Parlor Credenza Drawer")
	_build_potted_palm(r789, "Rm8_Palm", Vector3(27.55, FLOOR_Y, -9.4))
	_build_display_cabinet(r789, "Rm9_CurioCabinet", Vector3(39.0, FLOOR_Y, -13.4), 1.6, 2.15, 0.48, -90.0, "rm9_curio", "Curio Cabinet")

	# --- Rooms 10 & 16: Dining Hall & Kitchen ---
	var r1016 := _make_group(root, "Rooms1016_DiningKitchenFurnishings")
	_build_display_cabinet(r1016, "Rm10_ChinaCabinet_East", Vector3(38.62, FLOOR_Y, 6.8), 2.5, 2.30, 0.52, -90.0, "rm10_china", "China Cabinet")
	_build_bookcase(r1016, "Rm10_WestBookcase", Vector3(17.45, FLOOR_Y, 5.6), 2.6, 2.15, 0.48, 90.0)
	_build_console_or_dresser(r1016, "Rm10_SouthHallConsole", Vector3(27.6, FLOOR_Y, 9.10), 3.0, 0.88, 0.44, 180.0, true, false, "rm10_console_s", "Dining Console Drawer")
	_build_kitchen_island(r1016, "Rm16_KitchenIsland", Vector3(35.5, FLOOR_Y, 13.8), 1.15, 2.30, 0.0, "rm16_island", "Kitchen Island Cabinet")
	_build_bookcase(r1016, "Rm16_PantryShelf", Vector3(38.65, FLOOR_Y, 12.50), 2.0, 2.20, 0.48, -90.0)

	# --- Oversized Bedrooms (Rooms 1, 3, 5/11, 12, 15) ---
	var r_bed := _make_group(root, "Bedroom_Furnishings")
	_build_bookcase(r_bed, "Rm1_Bookcase_North", Vector3(-2.5, FLOOR_Y, -9.95), 2.0, 2.15, 0.44, 0.0)
	_build_sofa_or_chair(r_bed, "Rm1_ReadingChair_NW", Vector3(-5.9, FLOOR_Y, -8.3), 1, 45.0, mat_cushion_cream)
	_build_display_cabinet(r_bed, "Rm1_LinenCabinet_SW", Vector3(-5.2, FLOOR_Y, -1.55), 1.35, 1.85, 0.46, 180.0, "rm1_linen", "Linen Cabinet")

	_build_folding_screen(r_bed, "Rm3_FoldingScreen", Vector3(0.9, FLOOR_Y, 8.5), -25.0)
	_build_console_or_dresser(r_bed, "Rm3_Dresser_South", Vector3(1.6, FLOOR_Y, 11.20), 1.4, 0.95, 0.48, 180.0, false, true, "rm3_dresser", "Dresser Drawer")
	_build_bookcase(r_bed, "Rm3_Bookcase_NW", Vector3(-5.6, FLOOR_Y, 5.75), 1.4, 2.05, 0.42, 0.0)

	_build_bookcase(r_bed, "Rm5_Bookcase_South", Vector3(2.3, FLOOR_Y, 22.10), 1.75, 1.80, 0.42, 180.0)
	_build_sofa_or_chair(r_bed, "Rm5_ReadingChair_SW", Vector3(-0.8, FLOOR_Y, 21.3), 1, 35.0, mat_cushion_burgundy)

	_build_bookcase(r_bed, "Rm12_Bookcase_North", Vector3(13.2, FLOOR_Y, 16.05), 1.9, 2.10, 0.44, 0.0)
	_build_sofa_or_chair(r_bed, "Rm12_ReadingChair_SW", Vector3(10.6, FLOOR_Y, 21.3), 1, 40.0, mat_cushion_cream)

	_build_console_or_dresser(r_bed, "Rm15_Dresser_West", Vector3(21.55, FLOOR_Y, 19.2), 2.0, 1.05, 0.48, 90.0, true, false, "rm15_dresser", "Dresser Drawer")
	_build_sofa_or_chair(r_bed, "Rm15_ReadingChair_SW", Vector3(22.5, FLOOR_Y, 22.0), 1, 35.0, mat_cushion_burgundy)
	_build_display_cabinet(r_bed, "Rm15_Armoire_East", Vector3(31.45, FLOOR_Y, 17.6), 1.6, 2.20, 0.48, -90.0, "rm15_armoire", "Armoire Cabinet")

	# --- Overhead Framing (Beams, Ceiling Fans & Dining Pendant; visual only) ---
	var ov := _make_group(root, "OverheadFraming")
	for i_z: int in range(5):
		var bz: float = [-8.5, -4.5, -0.5, 3.5, 7.2][i_z]
		_build_timber_beam(ov, "Rm6_Beam_%d" % i_z, Vector3(4.1, 4.62, bz), Vector3(16.3, 4.62, bz), 0.22, 0.28)
	_build_ceiling_fan(ov, "Rm6_Fan_North", Vector2(10.5, -2.5), 3.65)
	_build_ceiling_fan(ov, "Rm6_Fan_South", Vector2(10.5, 4.5), 3.65)

	for i_x: int in range(5):
		var bx: float = [19.0, 23.0, 29.5, 33.5, 37.5][i_x]
		_build_timber_beam(ov, "Rm78_Beam_%d" % i_x, Vector3(bx, 4.62, -10.9), Vector3(bx, 4.62, -3.3), 0.22, 0.28)
	_build_ceiling_fan(ov, "Rm7_Fan", Vector2(21.5, -7.0), 3.65)
	_build_ceiling_fan(ov, "Rm8_Fan", Vector2(33.2, -7.0), 3.65)

	for i_d: int in range(3):
		var dz: float = [-0.5, 2.7, 5.5][i_d]
		_build_timber_beam(ov, "Rm10_Beam_%d" % i_d, Vector3(17.0, 4.62, dz), Vector3(39.5, 4.62, dz), 0.22, 0.28)
	_build_dining_pendant(ov, "Rm10_DiningPendant", Vector2(35.52, 2.71), 3.20)

	_build_ceiling_fan(ov, "Rm1_Fan", Vector2(-1.5, -5.8), 3.70)
	_build_ceiling_fan(ov, "Rm3_Fan", Vector2(-1.6, 8.5), 3.70)
	_build_ceiling_fan(ov, "Rm12_Fan", Vector2(13.5, 19.0), 3.70)
	_build_ceiling_fan(ov, "Rm15_Fan", Vector2(26.5, 19.4), 3.70)

	if not saved_transforms.is_empty():
		for grp in root.get_children():
			if not (grp is Node3D):
				continue
			for prop in grp.get_children():
				if prop is Node3D:
					var key := "%s/%s" % [grp.name, prop.name]
					if saved_transforms.has(key):
						(prop as Node3D).transform = saved_transforms[key] as Transform3D

	if Engine.is_editor_hint() and main_node.get_tree():
		var scene_root: Node = main_node.get_tree().edited_scene_root
		if scene_root:
			_assign_owner_recursive(root, scene_root)


func _make_group(parent: Node3D, g_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = g_name
	parent.add_child(n)
	return n


func _assign_owner_recursive(node: Node, scene_root: Node) -> void:
	if node is CollisionShape3D or node is Area3D or node is AudioStreamPlayer3D:
		return
	if node != scene_root:
		node.owner = scene_root
	for ch in node.get_children():
		_assign_owner_recursive(ch, scene_root)


func _add_container_or_editor_proxy(body: Node3D, node_name: String, cfg: Dictionary) -> void:
	if Engine.is_editor_hint():
		var mat: Material = mat_glass_frosted if bool(cfg.get("glass_doors", false)) else (cfg.get("wood_mat", mat_wood_warm) as Material)
		var proxy := _add_box(body, cfg["bay_size"] as Vector3, mat, cfg["bay_center"] as Vector3)
		proxy.name = node_name + "_EditorProxy"
		return
	var sc := SEARCHABLE_CONTAINER_SCRIPT.new()
	sc.name = node_name
	body.add_child(sc)
	sc.setup_container(cfg)


func _make_static_prop(parent: Node3D, p_name: String, pos: Vector3, rot_deg: float, col_size: Vector3, col_center: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = p_name
	body.position = pos
	body.rotation_degrees.y = rot_deg
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("_edit_group_", true)
	parent.add_child(body)

	if col_size.x > 0.0 and col_size.y > 0.0 and col_size.z > 0.0:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = col_size
		cs.shape = bs
		cs.position = col_center
		body.add_child(cs)
	return body


func _add_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = 12
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_slatted_divider(parent: Node3D, p_name: String, pos: Vector3, width: float, height: float, depth: float, rot_deg: float) -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3(width, height, depth), Vector3(0.0, height * 0.5, 0.0))

	# Carved plinth base, top cornice, and solid outer pillars (non-overlapping joints)
	var plinth_h := 0.24
	var cap_h := 0.10
	var post_w := 0.11
	var mid_col_h := height - plinth_h - cap_h
	var mid_col_cy := plinth_h + mid_col_h * 0.5
	_add_box(body, Vector3(width, plinth_h, depth), mat_teak_dark, Vector3(0.0, plinth_h * 0.5, 0.0))
	_add_box(body, Vector3(width + 0.04, cap_h, depth + 0.04), mat_teak_dark, Vector3(0.0, height - cap_h * 0.5, 0.0))
	_add_box(body, Vector3(post_w, mid_col_h, depth * 0.92), mat_teak_dark, Vector3(-width * 0.5 + post_w * 0.5, mid_col_cy, 0.0))
	_add_box(body, Vector3(post_w, mid_col_h, depth * 0.92), mat_teak_dark, Vector3(width * 0.5 - post_w * 0.5, mid_col_cy, 0.0))

	# Mid decorative waist rail + rattan lower panel
	var waist_y := 0.78
	var inner_w := width - post_w * 2.0
	_add_box(body, Vector3(inner_w, 0.07, depth * 0.85), mat_teak_dark, Vector3(0.0, waist_y, 0.0))
	_add_box(body, Vector3(inner_w, waist_y - plinth_h - 0.035, depth * 0.55), mat_wood_warm, Vector3(0.0, (plinth_h + waist_y - 0.035) * 0.5, 0.0))

	# Vertical dark-teak slats above waist rail with generous open gaps (trimmed clear of cornice & waist rail)
	var slat_h := (height - cap_h) - (waist_y + 0.035)
	var slat_y := waist_y + 0.035 + slat_h * 0.5
	var slat_count := maxi(4, int(floorf(inner_w / 0.24)))
	for i: int in range(slat_count):
		var frac := (float(i) + 0.5) / float(slat_count) - 0.5
		_add_box(body, Vector3(0.055, slat_h, 0.065), mat_teak_dark, Vector3(frac * inner_w, slat_y, 0.0))


func _add_col_box(body: StaticBody3D, sz: Vector3, mat: Material, pos: Vector3) -> void:
	_add_box(body, sz, mat, pos)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)


func _build_display_cabinet(parent: Node3D, p_name: String, pos: Vector3, width: float, height: float, depth: float, rot_deg: float, container_id: String = "", container_label: String = "Display Cabinet") -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3.ZERO, Vector3.ZERO)

	# Hollow lower sideboard carcass (y = 0.0 .. 0.78) with real openable drawer row & lower cabinet bay
	var low_h := 0.78
	var side_t := 0.05
	var inner_w := width - side_t * 2.0
	var bay_w := minf(width - 0.12, 1.32)
	var wing_w := (width - 0.12 - bay_w) * 0.5
	var has_wings := wing_w > 0.05
	var back_t := 0.035
	var back_z := -depth * 0.5 + back_t * 0.5

	# Plinth, back wall, outer side panels & counter slab
	_add_col_box(body, Vector3(width, 0.05, depth), mat_teak_dark, Vector3(0.0, 0.025, 0.0))
	_add_col_box(body, Vector3(width + 0.05, 0.05, depth + 0.05), mat_wood_warm, Vector3(0.0, low_h + 0.025, 0.0))
	_add_col_box(body, Vector3(side_t, low_h - 0.05, depth - back_t), mat_teak_dark, Vector3(-width * 0.5 + side_t * 0.5, 0.05 + (low_h - 0.05) * 0.5, back_t * 0.5))
	_add_col_box(body, Vector3(side_t, low_h - 0.05, depth - back_t), mat_teak_dark, Vector3(width * 0.5 - side_t * 0.5, 0.05 + (low_h - 0.05) * 0.5, back_t * 0.5))
	_add_col_box(body, Vector3(width, low_h - 0.05, back_t), mat_teak_dark, Vector3(0.0, 0.05 + (low_h - 0.05) * 0.5, back_z))

	# Flanking solid teak stiles if wider than central bay (no fake drawer knobs or fake doors)
	var open_w := bay_w if has_wings else inner_w
	if has_wings:
		_add_col_box(body, Vector3(wing_w + 0.01, low_h - 0.05, depth - back_t), mat_teak_dark, Vector3(-width * 0.5 + side_t + (wing_w + 0.01) * 0.5, 0.05 + (low_h - 0.05) * 0.5, back_t * 0.5))
		_add_col_box(body, Vector3(wing_w + 0.01, low_h - 0.05, depth - back_t), mat_teak_dark, Vector3(width * 0.5 - side_t - (wing_w + 0.01) * 0.5, 0.05 + (low_h - 0.05) * 0.5, back_t * 0.5))

	# Horizontal mid shelf dividing lower double cabinet (0.05..0.47) and drawer row (0.50..0.78)
	var shelf_y := 0.485
	var shelf_d := depth - back_t - 0.01
	_add_col_box(body, Vector3(open_w, 0.03, shelf_d), mat_teak_dark, Vector3(0.0, shelf_y, back_t * 0.5))

	# Vertical center divider between left & right lower drawers (y = 0.50 .. 0.78)
	var div_w := 0.036
	_add_col_box(body, Vector3(div_w, 0.28, depth - back_t - 0.02), mat_teak_dark, Vector3(0.0, 0.64, back_t * 0.5))

	# Upper hollow vitrine shell (recessed back, sides, crown - non-overlapping joints)
	var up_y0 := low_h + 0.05
	var up_h := height - up_y0 - 0.08
	var up_d := depth * 0.86
	var up_wall_d := up_d - back_t - 0.032
	_add_col_box(body, Vector3(width - 0.02, up_h, back_t), mat_teak_dark, Vector3(0.0, up_y0 + up_h * 0.5, -up_d * 0.5 + back_t * 0.5))
	_add_col_box(body, Vector3(0.05, up_h, up_wall_d), mat_teak_dark, Vector3(-width * 0.5 + 0.05, up_y0 + up_h * 0.5, back_t * 0.5 - 0.016))
	_add_col_box(body, Vector3(0.05, up_h, up_wall_d), mat_teak_dark, Vector3(width * 0.5 - 0.05, up_y0 + up_h * 0.5, back_t * 0.5 - 0.016))
	_add_col_box(body, Vector3(width + 0.06, 0.08, up_d + 0.06), mat_teak_dark, Vector3(0.0, height - 0.04, 0.0))

	# Decorative upper shelf at 76% height (leaves central SearchableContainer shelf completely clear!)
	var top_sy := up_y0 + up_h * 0.76
	_add_box(body, Vector3(width - 0.16, 0.028, up_d - 0.08), mat_wood_warm, Vector3(0.0, top_sy, -0.02))
	_add_cyl(body, 0.09, 0.06, 0.12, mat_ceramic, Vector3(-width * 0.20, top_sy + 0.075, -0.02))
	_add_box(body, Vector3(width * 0.24, 0.18, up_d * 0.50), _book_mats[0], Vector3(width * 0.18, top_sy + 0.105, -0.02))

	if has_wings:
		var wing_mat := mat_glass_frosted
		var frame_w := 0.035
		for wsign: float in [-1.0, 1.0]:
			var wx: float = wsign * (width * 0.5 - 0.06 - wing_w * 0.5)
			var glass_w := maxf(wing_w - frame_w * 2.0, 0.04)
			var glass_h := up_h - frame_w * 2.0
			var fz := up_d * 0.5 - 0.015
			_add_col_box(body, Vector3(frame_w, up_h, 0.028), mat_teak_dark, Vector3(wx - wing_w * 0.5 + frame_w * 0.5, up_y0 + up_h * 0.5, fz))
			_add_col_box(body, Vector3(frame_w, up_h, 0.028), mat_teak_dark, Vector3(wx + wing_w * 0.5 - frame_w * 0.5, up_y0 + up_h * 0.5, fz))
			_add_col_box(body, Vector3(glass_w, frame_w, 0.028), mat_teak_dark, Vector3(wx, up_y0 + up_h - frame_w * 0.5, fz))
			_add_col_box(body, Vector3(glass_w, frame_w, 0.028), mat_teak_dark, Vector3(wx, up_y0 + frame_w * 0.5, fz))
			_add_box(body, Vector3(glass_w, glass_h, 0.014), wing_mat, Vector3(wx, up_y0 + up_h * 0.5, fz))

	if not container_id.is_empty():
		# 1. Upper Glass Vitrine (2 individually-openable glass doors)
		_add_container_or_editor_proxy(body, "SearchableContainer", {
			"id": container_id,
			"label": container_label,
			"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
			"front_dir": Vector3(0.0, 0.0, 1.0),
			"is_large": true,
			"replace_parent_mesh": false,
			"bay_center": Vector3(0.0, up_y0 + up_h * 0.5, 0.0),
			"bay_size": Vector3(bay_w, up_h - 0.02, up_d - 0.02),
			"wood_mat": mat_teak_dark,
			"trim_mat": mat_wood_warm,
			"glass_doors": true,
		})

		# 2. Lower Left & Right Openable Drawers (y = 0.50 .. 0.78)
		var dw_each := (open_w - div_w) * 0.5 - 0.008
		var d_center_off := div_w * 0.5 + dw_each * 0.5 + 0.002
		_add_container_or_editor_proxy(body, "SearchableContainer_DrawerL", {
			"id": container_id + "_drawer_l",
			"label": "%s Left Drawer" % container_label,
			"kind": SearchableContainer.ContainerKind.DRAWER,
			"front_dir": Vector3(0.0, 0.0, 1.0),
			"is_large": false,
			"replace_parent_mesh": false,
			"bay_center": Vector3(-d_center_off, 0.64, 0.01),
			"bay_size": Vector3(dw_each, 0.25, depth - 0.03),
			"wood_mat": mat_wood_warm,
			"trim_mat": mat_teak_dark,
		})

		_add_container_or_editor_proxy(body, "SearchableContainer_DrawerR", {
			"id": container_id + "_drawer_r",
			"label": "%s Right Drawer" % container_label,
			"kind": SearchableContainer.ContainerKind.DRAWER,
			"front_dir": Vector3(0.0, 0.0, 1.0),
			"is_large": false,
			"replace_parent_mesh": false,
			"bay_center": Vector3(d_center_off, 0.64, 0.01),
			"bay_size": Vector3(dw_each, 0.25, depth - 0.03),
			"wood_mat": mat_wood_warm,
			"trim_mat": mat_teak_dark,
		})

		# 3. Lower Sideboard Double Cabinet (y = 0.05 .. 0.47, 2 individually-openable wooden doors)
		_add_container_or_editor_proxy(body, "SearchableContainer_Lower", {
			"id": container_id + "_low",
			"label": "%s Lower" % container_label,
			"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
			"front_dir": Vector3(0.0, 0.0, 1.0),
			"is_large": false,
			"replace_parent_mesh": false,
			"bay_center": Vector3(0.0, 0.26, 0.01),
			"bay_size": Vector3(open_w - 0.02, 0.40, depth - 0.03),
			"wood_mat": mat_wood_warm,
			"trim_mat": mat_teak_dark,
			"glass_doors": false,
		})


func _build_bookcase(parent: Node3D, p_name: String, pos: Vector3, width: float, height: float, depth: float, rot_deg: float) -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3(width, height, depth), Vector3(0.0, height * 0.5, 0.0))

	# Side stiles, back panel, top cap & base plinth (non-overlapping joints)
	var mid_h := height - 0.155
	var mid_cy := 0.10 + mid_h * 0.5
	_add_box(body, Vector3(width, 0.10, depth), mat_teak_dark, Vector3(0.0, 0.05, 0.0))
	_add_box(body, Vector3(width + 0.04, 0.055, depth + 0.03), mat_teak_dark, Vector3(0.0, height - 0.0275, 0.0))
	_add_box(body, Vector3(0.045, mid_h, depth), mat_teak_dark, Vector3(-width * 0.5 + 0.0225, mid_cy, 0.0))
	_add_box(body, Vector3(0.045, mid_h, depth), mat_teak_dark, Vector3(width * 0.5 - 0.0225, mid_cy, 0.0))
	_add_box(body, Vector3(width - 0.09, mid_h, 0.03), mat_teak_dark, Vector3(0.0, mid_cy, -depth * 0.5 + 0.015))

	# 4 shelves trimmed cleanly between stiles & in front of back panel
	var shelf_count := 4
	var step_h := (height - 0.22) / float(shelf_count)
	var inner_w := width - 0.09
	for s: int in range(shelf_count):
		var sy := 0.14 + step_h * float(s)
		_add_box(body, Vector3(inner_w, 0.03, depth - 0.045), mat_wood_warm, Vector3(0.0, sy, 0.015))
		var cursor_x := -inner_w * 0.44
		var b_i := 0
		while cursor_x < inner_w * 0.34:
			var bw := 0.14 + float((s + b_i) % 3) * 0.07
			var bh := 0.20 + float((s * 2 + b_i) % 3) * 0.04
			var bmat: StandardMaterial3D = _book_mats[(s + b_i) % _book_mats.size()]
			_add_box(body, Vector3(bw, bh, depth * 0.60), bmat, Vector3(cursor_x + bw * 0.5, sy + 0.015 + bh * 0.5, 0.0))
			cursor_x += bw + 0.04 + float((b_i % 2)) * 0.09
			b_i += 1


func _build_sofa_or_chair(parent: Node3D, p_name: String, pos: Vector3, seats: int, rot_deg: float, cushion_mat: StandardMaterial3D) -> void:
	var width := 0.88 if seats <= 1 else (0.58 * float(seats) + 0.22)
	var depth := 0.82
	var height := 0.86
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3(width, height, depth), Vector3(0.0, height * 0.5, 0.0))

	# Four short teak legs (0.0 .. 0.16, strictly beneath deck)
	for lx: float in [-width * 0.44, width * 0.44]:
		for lz: float in [-depth * 0.40, depth * 0.40]:
			_add_box(body, Vector3(0.06, 0.16, 0.06), mat_teak_dark, Vector3(lx, 0.08, lz))

	# Wooden deck (0.16..0.26), backrest frame between armrests (0.26..0.86), armrests above deck (0.26..0.66)
	_add_box(body, Vector3(width - 0.04, 0.10, depth - 0.04), mat_teak_dark, Vector3(0.0, 0.21, 0.0))
	_add_box(body, Vector3(width - 0.22, 0.60, 0.09), mat_teak_dark, Vector3(0.0, 0.56, -depth * 0.5 + 0.065))
	_add_box(body, Vector3(0.09, 0.40, depth - 0.06), mat_teak_dark, Vector3(-width * 0.5 + 0.045, 0.46, 0.0))
	_add_box(body, Vector3(0.09, 0.40, depth - 0.06), mat_teak_dark, Vector3(width * 0.5 - 0.045, 0.46, 0.0))

	# Cushions per seat seated cleanly above deck
	var inner_w := width - 0.24
	var cw := inner_w / float(maxi(1, seats))
	for i: int in range(maxi(1, seats)):
		var cx := -inner_w * 0.5 + cw * (float(i) + 0.5)
		_add_box(body, Vector3(cw - 0.025, 0.14, depth - 0.22), cushion_mat, Vector3(cx, 0.332, 0.05))
		_add_box(body, Vector3(cw - 0.025, 0.38, 0.13), cushion_mat, Vector3(cx, 0.59, -depth * 0.5 + 0.19), Vector3(-10.0, 0.0, 0.0))


func _build_low_table(parent: Node3D, p_name: String, pos: Vector3, sz: Vector3, rot_deg: float, with_lamp: bool = false) -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, sz, Vector3(0.0, sz.y * 0.5, 0.0))
	_add_box(body, Vector3(sz.x, 0.05, sz.z), mat_teak_dark, Vector3(0.0, sz.y - 0.025, 0.0))
	for lx: float in [-sz.x * 0.42, sz.x * 0.42]:
		for lz: float in [-sz.z * 0.42, sz.z * 0.42]:
			_add_box(body, Vector3(0.05, sz.y - 0.05, 0.05), mat_teak_dark, Vector3(lx, (sz.y - 0.05) * 0.5, lz))
	if with_lamp:
		_add_table_lamp(body, Vector3(0.0, sz.y, 0.0))


func _build_console_or_dresser(parent: Node3D, p_name: String, pos: Vector3, width: float, height: float, depth: float, rot_deg: float, with_mirror: bool, with_lamp: bool, container_id: String = "", container_label: String = "Console Drawer") -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3.ZERO, Vector3.ZERO)

	# Legs (strictly below apron rail) + lower shelf trimmed inside legs
	var top_thick := 0.048
	var drawer_h := clampf(height * 0.26, 0.18, 0.22)
	var dy := height - top_thick - drawer_h * 0.5
	var apron_bot := dy - drawer_h * 0.5 - 0.015
	var leg_h := apron_bot - 0.015
	var leg_x_off := width * 0.45
	var leg_z_off := depth * 0.40
	for lx: float in [-leg_x_off, leg_x_off]:
		for lz: float in [-leg_z_off, leg_z_off]:
			_add_col_box(body, Vector3(0.06, leg_h, 0.06), mat_teak_dark, Vector3(lx, leg_h * 0.5, lz))
	_add_col_box(body, Vector3(width * 0.90 - 0.064, 0.035, depth * 0.80 - 0.064), mat_wood_warm, Vector3(0.0, 0.18, 0.0))

	# Divide full console/dresser apron into 2 or 3 real openable drawers (zero fake flanking drawer faces!)
	var pocket_h := height - top_thick - apron_bot - 0.004
	var pocket_cy := apron_bot + pocket_h * 0.5

	# Countertop & apron back wall & bottom rail
	var back_t := 0.035
	_add_col_box(body, Vector3(width + 0.05, top_thick, depth + 0.05), mat_wood_warm, Vector3(0.0, height - top_thick * 0.5, 0.0))
	_add_col_box(body, Vector3(width - 0.04, 0.03, depth - back_t), mat_teak_dark, Vector3(0.0, apron_bot, back_t * 0.5))
	_add_col_box(body, Vector3(width - 0.04, pocket_h, back_t), mat_teak_dark, Vector3(0.0, pocket_cy, -depth * 0.5 + back_t * 0.5))

	var drawer_count := 3 if width >= 1.85 else 2
	var div_t := 0.032
	var usable_w := width - 0.12
	var drawer_w := minf((usable_w - div_t * float(drawer_count - 1)) / float(drawer_count), 0.84)
	var total_bank_w := drawer_w * float(drawer_count) + div_t * float(drawer_count - 1)
	var end_cheek_w := maxf((width - 0.04 - total_bank_w) * 0.5, 0.04)

	# Plain solid end stiles & internal vertical dividers (between bottom rail and top counter)
	var wall_h := height - top_thick - (apron_bot + 0.015) - 0.004
	var wall_cy := (apron_bot + 0.015) + wall_h * 0.5
	_add_col_box(body, Vector3(end_cheek_w, wall_h, depth - back_t), mat_teak_dark, Vector3(-total_bank_w * 0.5 - end_cheek_w * 0.5, wall_cy, back_t * 0.5))
	_add_col_box(body, Vector3(end_cheek_w, wall_h, depth - back_t), mat_teak_dark, Vector3(total_bank_w * 0.5 + end_cheek_w * 0.5, wall_cy, back_t * 0.5))
	for di: int in range(1, drawer_count):
		var div_x := -total_bank_w * 0.5 + float(di) * (drawer_w + div_t) - div_t * 0.5
		_add_col_box(body, Vector3(div_t, wall_h, depth - back_t - 0.02), mat_teak_dark, Vector3(div_x, wall_cy, back_t * 0.5))

	if with_mirror:
		var mw := minf(width * 0.78, 1.35)
		var mh := 0.88
		var my := height + 0.12 + mh * 0.5
		var mz := -depth * 0.5 + 0.05
		_add_col_box(body, Vector3(mw, mh, 0.045), mat_teak_dark, Vector3(0.0, my, mz))
		_add_box(body, Vector3(mw - 0.12, mh - 0.12, 0.02), mat_mirror, Vector3(0.0, my, mz + 0.026))
		_add_cyl(body, 0.08, 0.06, 0.22, mat_ceramic, Vector3(-width * 0.28, height + 0.11, 0.02))
	elif with_lamp:
		_add_table_lamp(body, Vector3(width * 0.26, height, 0.0))
		_add_cyl(body, 0.07, 0.05, 0.16, mat_ceramic, Vector3(-width * 0.22, height + 0.08, 0.0))

	if not container_id.is_empty():
		var suffixes: Array = ["_l", "_r"] if drawer_count == 2 else ["_l", "_c", "_r"]
		var side_labels: Array = ["Left", "Right"] if drawer_count == 2 else ["Left", "Center", "Right"]
		for di: int in range(drawer_count):
			var d_cx := -total_bank_w * 0.5 + drawer_w * 0.5 + float(di) * (drawer_w + div_t)
			var d_name := "SearchableContainer" if di == 0 else ("SearchableContainer_D%d" % di)
			_add_container_or_editor_proxy(body, d_name, {
				"id": container_id + str(suffixes[di]),
				"label": "%s %s" % [str(side_labels[di]), container_label],
				"kind": SearchableContainer.ContainerKind.DRAWER,
				"front_dir": Vector3(0.0, 0.0, 1.0),
				"is_large": false,
				"replace_parent_mesh": false,
				"bay_center": Vector3(d_cx, dy, 0.01),
				"bay_size": Vector3(drawer_w - 0.008, drawer_h, depth - 0.03),
				"wood_mat": mat_wood_warm,
				"trim_mat": mat_teak_dark,
			})


func _add_table_lamp(parent: Node3D, base_pos: Vector3) -> void:
	_add_cyl(parent, 0.06, 0.09, 0.04, mat_brass, base_pos + Vector3(0.0, 0.02, 0.0))
	_add_cyl(parent, 0.025, 0.04, 0.22, mat_ceramic, base_pos + Vector3(0.0, 0.15, 0.0))
	_add_cyl(parent, 0.11, 0.16, 0.20, mat_lamp_shade, base_pos + Vector3(0.0, 0.34, 0.0))


func _build_folding_screen(parent: Node3D, p_name: String, pos: Vector3, rot_deg: float) -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3(1.55, 1.95, 0.42), Vector3(0.0, 0.975, 0.0))
	var offsets := [
		{"pos": Vector3(-0.52, 0.0, 0.08), "yaw": 22.0},
		{"pos": Vector3(0.0, 0.0, -0.04), "yaw": 0.0},
		{"pos": Vector3(0.52, 0.0, 0.08), "yaw": -22.0},
	]
	for panel_def: Dictionary in offsets:
		var p_node := Node3D.new()
		p_node.position = panel_def["pos"] as Vector3
		p_node.rotation_degrees.y = float(panel_def["yaw"])
		body.add_child(p_node)
		var pw := 0.56
		var ph := 1.95
		_add_box(p_node, Vector3(pw, ph, 0.045), mat_teak_dark, Vector3(0.0, ph * 0.5, 0.0))
		_add_box(p_node, Vector3(pw - 0.10, ph - 0.24, 0.055), mat_rattan_tan, Vector3(0.0, ph * 0.5 + 0.03, 0.0))


func _build_kitchen_island(parent: Node3D, p_name: String, pos: Vector3, width: float, depth: float, rot_deg: float, container_id: String = "", container_label: String = "Kitchen Island Cabinet") -> void:
	var h := 0.90
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3.ZERO, Vector3.ZERO)
	var base_w := width - 0.12
	var base_d := depth - 0.10
	var bay_w := minf(base_d - 0.12, 1.16)
	var wing_d := (base_d - bay_w) * 0.5
	var body_h := h - 0.065

	# Countertop + bottom plinth + left/right wings + West back wall (leaving East +X central cabinet bay open!)
	_add_col_box(body, Vector3(width + 0.12, 0.065, depth + 0.10), mat_wood_warm, Vector3(0.0, h - 0.0325, 0.0))
	_add_col_box(body, Vector3(base_w, 0.05, base_d), mat_teak_dark, Vector3(0.0, 0.025, 0.0))
	_add_col_box(body, Vector3(base_w, body_h - 0.05, wing_d), mat_teak_dark, Vector3(0.0, 0.05 + (body_h - 0.05) * 0.5, -base_d * 0.5 + wing_d * 0.5))
	_add_col_box(body, Vector3(base_w, body_h - 0.05, wing_d), mat_teak_dark, Vector3(0.0, 0.05 + (body_h - 0.05) * 0.5, base_d * 0.5 - wing_d * 0.5))
	_add_col_box(body, Vector3(0.05, body_h - 0.05, bay_w), mat_teak_dark, Vector3(-base_w * 0.5 + 0.025, 0.05 + (body_h - 0.05) * 0.5, 0.0))

	# Two tucked stools along the West edge
	for sz_off: float in [-depth * 0.26, depth * 0.26]:
		var sx := -width * 0.5 - 0.16
		_add_cyl(body, 0.18, 0.18, 0.045, mat_wood_warm, Vector3(sx, 0.62, sz_off))
		_add_cyl(body, 0.028, 0.035, 0.60, mat_iron_dark, Vector3(sx, 0.30, sz_off))
		_add_cyl(body, 0.16, 0.18, 0.025, mat_iron_dark, Vector3(sx, 0.015, sz_off))

	if not container_id.is_empty():
		_add_container_or_editor_proxy(body, "SearchableContainer", {
			"id": container_id,
			"label": container_label,
			"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
			"front_dir": Vector3(1.0, 0.0, 0.0),
			"is_large": true,
			"replace_parent_mesh": false,
			"bay_center": Vector3(0.0, 0.05 + (body_h - 0.05) * 0.5, 0.0),
			"bay_size": Vector3(bay_w - 0.02, body_h - 0.06, base_w - 0.04),
			"wood_mat": mat_wood_warm,
			"trim_mat": mat_teak_dark,
		})


func _build_grandfather_clock(parent: Node3D, p_name: String, pos: Vector3, rot_deg: float) -> void:
	var body := _make_static_prop(parent, p_name, pos, rot_deg, Vector3(0.54, 2.15, 0.38), Vector3(0.0, 1.075, 0.0))
	_add_box(body, Vector3(0.54, 0.42, 0.38), mat_teak_dark, Vector3(0.0, 0.21, 0.0))
	_add_box(body, Vector3(0.42, 1.15, 0.30), mat_teak_dark, Vector3(0.0, 0.995, 0.0))
	_add_box(body, Vector3(0.50, 0.54, 0.36), mat_teak_dark, Vector3(0.0, 1.84, 0.0))
	_add_box(body, Vector3(0.56, 0.07, 0.40), mat_teak_dark, Vector3(0.0, 2.12, 0.0))
	# Brass pendulum window & cream clock face
	_add_box(body, Vector3(0.24, 0.72, 0.02), mat_glass_frosted, Vector3(0.0, 1.00, 0.155))
	_add_cyl(body, 0.055, 0.055, 0.02, mat_brass, Vector3(0.0, 0.82, 0.135))
	_add_box(body, Vector3(0.02, 0.40, 0.015), mat_brass, Vector3(0.0, 1.04, 0.135))
	_add_box(body, Vector3(0.32, 0.32, 0.02), mat_ceramic, Vector3(0.0, 1.84, 0.185))
	_add_box(body, Vector3(0.02, 0.11, 0.025), mat_iron_dark, Vector3(0.0, 1.88, 0.195))
	_add_box(body, Vector3(0.09, 0.02, 0.025), mat_iron_dark, Vector3(0.035, 1.84, 0.195))


func _build_potted_palm(parent: Node3D, p_name: String, pos: Vector3) -> void:
	var body := _make_static_prop(parent, p_name, pos, 0.0, Vector3(0.48, 0.60, 0.48), Vector3(0.0, 0.30, 0.0))
	_add_cyl(body, 0.23, 0.16, 0.44, mat_terracotta, Vector3(0.0, 0.22, 0.0))
	_add_cyl(body, 0.20, 0.20, 0.04, mat_teak_dark, Vector3(0.0, 0.43, 0.0))
	_add_cyl(body, 0.035, 0.05, 0.70, mat_wood_warm, Vector3(0.0, 0.76, 0.0))
	for i: int in range(7):
		var ang := float(i) * TAU / 7.0
		var frond := _add_box(body, Vector3(0.14, 0.02, 0.56), mat_foliage, Vector3(sin(ang) * 0.22, 1.10 + float(i % 2) * 0.12, cos(ang) * 0.22))
		frond.rotation = Vector3(-0.42, ang, 0.0)


func _build_timber_beam(parent: Node3D, p_name: String, start_pos: Vector3, end_pos: Vector3, beam_w: float, beam_h: float) -> void:
	var delta := end_pos - start_pos
	var length := delta.length()
	if length < 0.05:
		return
	var mi := _add_box(parent, Vector3(beam_w, beam_h, length), mat_teak_dark, (start_pos + end_pos) * 0.5)
	mi.name = p_name
	var dir := delta.normalized()
	mi.rotation.y = atan2(dir.x, dir.z)


func _build_ceiling_fan(parent: Node3D, p_name: String, pos_xz: Vector2, drop_y: float) -> void:
	var fan := Node3D.new()
	fan.name = p_name
	fan.position = Vector3(pos_xz.x, CEIL_Y, pos_xz.y)
	fan.set_meta("_edit_group_", true)
	parent.add_child(fan)

	var rod_h := maxf(0.25, CEIL_Y - drop_y)
	_add_cyl(fan, 0.11, 0.08, 0.06, mat_brass, Vector3(0.0, -0.03, 0.0))
	_add_cyl(fan, 0.025, 0.025, rod_h, mat_brass, Vector3(0.0, -rod_h * 0.5, 0.0))
	_add_cyl(fan, 0.16, 0.16, 0.12, mat_teak_dark, Vector3(0.0, -rod_h, 0.0))
	_add_cyl(fan, 0.09, 0.06, 0.11, mat_lamp_shade, Vector3(0.0, -rod_h - 0.10, 0.0))
	for i: int in range(4):
		var ang := float(i) * PI * 0.5 + 0.35
		var blade := _add_box(fan, Vector3(0.18, 0.018, 0.72), mat_wood_warm, Vector3(sin(ang) * 0.44, -rod_h, cos(ang) * 0.44))
		blade.rotation.y = ang


func _build_dining_pendant(parent: Node3D, p_name: String, pos_xz: Vector2, drop_y: float) -> void:
	var pend := Node3D.new()
	pend.name = p_name
	pend.position = Vector3(pos_xz.x, CEIL_Y, pos_xz.y)
	pend.set_meta("_edit_group_", true)
	parent.add_child(pend)

	var rod_h := maxf(0.4, CEIL_Y - drop_y)
	_add_cyl(pend, 0.12, 0.09, 0.06, mat_brass, Vector3(0.0, -0.03, 0.0))
	_add_cyl(pend, 0.022, 0.022, rod_h, mat_brass, Vector3(0.0, -rod_h * 0.5, 0.0))
	_add_cyl(pend, 0.16, 0.36, 0.18, mat_lamp_shade, Vector3(0.0, -rod_h, 0.0))
	_add_cyl(pend, 0.37, 0.37, 0.025, mat_brass, Vector3(0.0, -rod_h - 0.08, 0.0))
