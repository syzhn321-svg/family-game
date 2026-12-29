class_name ExteriorSideYards
extends RefCounted

## Populates both empty exterior side yards beside the house:
## - West side yard (X: -18..-8, Z: -22..26.5): Kampung laundry (ampaian),
##   drainage channel (longkang), AC units, outdoor tap + water drums,
##   stepping-stone footpath, banana grove, frangipani tree, and a walk-in
##   Kampung Mini Zoo with cement-brick foundation, thin wooden poles,
##   iron wire enclosure, simple 4-wooden-bar framed door, and 3 separated
##   multi-level cages (taller Bird Aviary, Rabbit cage, Guinea Pig cage).
## - South-East side yard (X: 40.1..50, Z: 1.5..25.5): Firewood lean-to,
##   gas cylinder wire cage, outdoor concrete sink, crates, burning barrel,
##   wheelbarrow, feed sacks, service stepping path, and tropical greenery.
## Uses 8 shared opaque materials so HouseEnvironment._batch_static_meshes()
## collapses hundreds of props cleanly within mobile render budgets.

const HOUSE_DOOR_SCRIPT := preload("res://scripts/house_door.gd")

var mat_cement_brick: StandardMaterial3D
var mat_wood_thin: StandardMaterial3D
var mat_iron_wire: StandardMaterial3D
var mat_zinc_roof: StandardMaterial3D
var mat_cloth_white: StandardMaterial3D
var mat_foliage_green: StandardMaterial3D
var mat_hay_bedding: StandardMaterial3D
var mat_utility_blue: StandardMaterial3D


func build(main_node: Node3D, env: Node) -> void:
	var old := main_node.get_node_or_null("ExteriorSideYards")
	if old:
		main_node.remove_child(old)
		old.queue_free()

	_init_shared_materials(env)

	var root := Node3D.new()
	root.name = "ExteriorSideYards"
	main_node.add_child(root)

	_build_west_mini_zoo(root)
	_build_west_yard_props(root)
	_build_east_yard_props(root)


func _init_shared_materials(env: Node) -> void:
	var src_cement: StandardMaterial3D = env.get("mat_shack_cement") as StandardMaterial3D if env else null
	if src_cement:
		mat_cement_brick = src_cement.duplicate() as StandardMaterial3D
		mat_cement_brick.albedo_color = Color(0.76, 0.77, 0.78)
		mat_cement_brick.roughness = 0.94
	else:
		mat_cement_brick = _make_mat(Color(0.56, 0.57, 0.58), 0.94, 0.0)

	var src_wood: StandardMaterial3D = env.get("mat_shack_shelf_wood") as StandardMaterial3D if env else null
	if src_wood:
		mat_wood_thin = src_wood.duplicate() as StandardMaterial3D
		mat_wood_thin.albedo_color = Color(0.50, 0.36, 0.23)
		mat_wood_thin.roughness = 0.84
	else:
		mat_wood_thin = _make_mat(Color(0.46, 0.33, 0.21), 0.84, 0.0)

	mat_iron_wire = _make_mat(Color(0.24, 0.26, 0.28), 0.44, 0.72)

	mat_zinc_roof = StandardMaterial3D.new()
	var tex_roof: Texture2D = env.get("tex_roof") as Texture2D if env else null
	if tex_roof:
		mat_zinc_roof.albedo_texture = tex_roof
		mat_zinc_roof.uv1_triplanar = true
		mat_zinc_roof.uv1_world_triplanar = true
		mat_zinc_roof.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat_zinc_roof.albedo_color = Color(0.42, 0.45, 0.47)
	mat_zinc_roof.metallic = 0.45
	mat_zinc_roof.roughness = 0.62

	mat_cloth_white = _make_mat(Color(0.84, 0.83, 0.80), 0.92, 0.0)
	mat_foliage_green = _make_mat(Color(0.20, 0.36, 0.15), 0.84, 0.0)
	mat_hay_bedding = _make_mat(Color(0.64, 0.50, 0.24), 0.94, 0.0)
	mat_utility_blue = _make_mat(Color(0.16, 0.36, 0.56), 0.48, 0.15)


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3, with_col: bool = false, cast_shad: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shad else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if with_col:
		_add_collider(parent, sz, pos)
	return mi


func _add_cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3, with_col: bool = false, cast_shad: bool = true, segs: int = 10) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = segs
	cm.rings = 1
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shad else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	if with_col:
		var r := maxf(r_top, r_bot)
		_add_collider(parent, Vector3(r * 2.0, h, r * 2.0), pos)
	return mi


func _add_collider(parent: Node3D, sz: Vector3, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)
	return body


func _add_wire_panel(parent: Node3D, p0: Vector3, p1: Vector3, y_bot: float, y_top: float, spacing: float = 0.24, with_col: bool = true) -> void:
	## Builds vertical & horizontal iron wire mesh bars (cast_shadow = OFF) plus 1 thin collider.
	var delta := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var span := delta.length()
	var h := y_top - y_bot
	if span < 0.08 or h < 0.08:
		return

	var panel := Node3D.new()
	panel.position = Vector3((p0.x + p1.x) * 0.5, (y_bot + y_top) * 0.5, (p0.z + p1.z) * 0.5)
	panel.rotation.y = atan2(-delta.z, delta.x)
	parent.add_child(panel)

	var v_count := maxi(2, int(round(span / spacing)) - 1)
	for vi in range(v_count):
		var vx := lerpf(-span * 0.5, span * 0.5, float(vi + 1) / float(v_count + 1))
		_add_box(panel, Vector3(0.012, h, 0.012), mat_iron_wire, Vector3(vx, 0.0, 0.0), false, false)

	var h_count := maxi(2, int(round(h / spacing)) - 1)
	for hi in range(h_count):
		var hy := lerpf(-h * 0.5, h * 0.5, float(hi + 1) / float(h_count + 1))
		_add_box(panel, Vector3(span, 0.012, 0.012), mat_iron_wire, Vector3(0.0, hy, 0.0), false, false)

	if with_col:
		_add_collider(panel, Vector3(span, h, 0.06), Vector3.ZERO)


func _add_wire_roof_cap(parent: Node3D, x0: float, x1: float, z0: float, z1: float, y: float, spacing: float = 0.24) -> void:
	var w := x1 - x0
	var d := z1 - z0
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var nx := maxi(2, int(round(w / spacing)) - 1)
	for xi in range(nx):
		var px := lerpf(x0, x1, float(xi + 1) / float(nx + 1))
		_add_box(parent, Vector3(0.012, 0.012, d), mat_iron_wire, Vector3(px, y, cz), false, false)
	var nz := maxi(2, int(round(d / spacing)) - 1)
	for zi in range(nz):
		var pz := lerpf(z0, z1, float(zi + 1) / float(nz + 1))
		_add_box(parent, Vector3(w, 0.012, 0.012), mat_iron_wire, Vector3(cx, y, pz), false, false)


func _add_banana_cluster(parent: Node3D, pos: Vector3, count: int, seed_id: int) -> void:
	var cluster := Node3D.new()
	cluster.position = pos
	parent.add_child(cluster)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + seed_id * 137

	for ti in range(count):
		var ang := TAU * float(ti) / maxf(float(count), 1.0) + rng.randf_range(-0.4, 0.4)
		var dist := 0.0 if ti == 0 else rng.randf_range(0.32, 0.56)
		var tp := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var h := rng.randf_range(2.2, 3.3)
		var trunk := _add_cyl(cluster, 0.065, 0.11, h, mat_wood_thin, tp + Vector3(0.0, h * 0.5, 0.0), ti == 0, true, 8)
		trunk.rotation_degrees = Vector3(rng.randf_range(-7.0, 7.0), 0.0, rng.randf_range(-7.0, 7.0))
		var top_y := h - 0.15
		for li in range(5):
			var lang := float(li) * 72.0 + rng.randf_range(-12.0, 12.0)
			var leaf_len := rng.randf_range(1.15, 1.55)
			var leaf_pivot := Node3D.new()
			leaf_pivot.position = tp + Vector3(0.0, top_y, 0.0)
			leaf_pivot.rotation_degrees = Vector3(0.0, lang, 0.0)
			cluster.add_child(leaf_pivot)
			var leaf := _add_box(leaf_pivot, Vector3(0.36, 0.035, leaf_len), mat_foliage_green, Vector3(0.0, -0.05, leaf_len * 0.48), false, false)
			leaf.rotation_degrees.x = rng.randf_range(16.0, 30.0)


func _add_frangipani_tree(parent: Node3D, pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)
	_add_cyl(tree, 0.11, 0.16, 2.2, mat_wood_thin, Vector3(0.0, 1.1, 0.0), true, true, 8)
	var branches := [
		{"pos": Vector3(-0.65, 2.45, 0.40), "rot": Vector3(26.0, 0.0, 38.0), "len": 1.6},
		{"pos": Vector3(0.65, 2.55, -0.25), "rot": Vector3(-18.0, 0.0, -40.0), "len": 1.5},
		{"pos": Vector3(0.10, 2.70, 0.60), "rot": Vector3(36.0, 0.0, -10.0), "len": 1.4},
	]
	for b in branches:
		var br := _add_cyl(tree, 0.045, 0.075, float(b["len"]), mat_wood_thin, b["pos"], false, false, 6)
		br.rotation_degrees = b["rot"]
		_add_box(tree, Vector3(1.15, 0.48, 1.15), mat_foliage_green, (b["pos"] as Vector3) + Vector3(0.0, 0.55, 0.0), false, false)


# ==============================================================================
# 1. WALK-IN KAMPUNG MINI ZOO (West Side Yard: X = -17.4..-11.6, Z = 1.5..11.5)
# ==============================================================================
func _build_west_mini_zoo(parent: Node3D) -> void:
	var zoo := Node3D.new()
	zoo.name = "MiniZoo"
	parent.add_child(zoo)

	var x_w := -17.4
	var x_e := -11.6
	var z_n := 1.5
	var z_s := 11.5
	var bw := x_e - x_w   # 5.8m
	var bd := z_s - z_n   # 10.0m
	var cx := (x_w + x_e) * 0.5  # -14.5
	var cz := (z_n + z_s) * 0.5  # 6.5

	var door_z0 := 5.85
	var door_z1 := 7.15
	var found_h := 0.42
	var found_t := 0.20
	var eave_w := 2.38
	var eave_e := 2.68

	# Flush cement floor slab (top at Y = 0.025, zero tripping step)
	_add_box(zoo, Vector3(bw + 0.16, 0.05, bd + 0.16), mat_cement_brick, Vector3(cx, 0.0, cz), false, false)

	# Simple cement-brick foundation perimeter wall (0.42m tall + thin brick cap strip)
	_add_box(zoo, Vector3(bw + 0.20, found_h, found_t), mat_cement_brick, Vector3(cx, found_h * 0.5, z_n), true, true)
	_add_box(zoo, Vector3(bw + 0.20, found_h, found_t), mat_cement_brick, Vector3(cx, found_h * 0.5, z_s), true, true)
	_add_box(zoo, Vector3(found_t, found_h, bd - 0.16), mat_cement_brick, Vector3(x_w, found_h * 0.5, cz), true, true)
	# East foundation split cleanly around entrance doorway (Z = 5.85..7.15)
	var e_n_len := door_z0 - z_n
	var e_s_len := z_s - door_z1
	_add_box(zoo, Vector3(found_t, found_h, e_n_len), mat_cement_brick, Vector3(x_e, found_h * 0.5, z_n + e_n_len * 0.5), true, true)
	_add_box(zoo, Vector3(found_t, found_h, e_s_len), mat_cement_brick, Vector3(x_e, found_h * 0.5, door_z1 + e_s_len * 0.5), true, true)

	# Brick foundation cap lips for authentic cement-brick masonry silhouette
	_add_box(zoo, Vector3(bw + 0.24, 0.045, found_t + 0.04), mat_cement_brick, Vector3(cx, found_h + 0.015, z_n), false, false)
	_add_box(zoo, Vector3(bw + 0.24, 0.045, found_t + 0.04), mat_cement_brick, Vector3(cx, found_h + 0.015, z_s), false, false)
	_add_box(zoo, Vector3(found_t + 0.04, 0.045, bd - 0.12), mat_cement_brick, Vector3(x_w, found_h + 0.015, cz), false, false)
	_add_box(zoo, Vector3(found_t + 0.04, 0.045, e_n_len), mat_cement_brick, Vector3(x_e, found_h + 0.015, z_n + e_n_len * 0.5), false, false)
	_add_box(zoo, Vector3(found_t + 0.04, 0.045, e_s_len), mat_cement_brick, Vector3(x_e, found_h + 0.015, door_z1 + e_s_len * 0.5), false, false)

	# Thin wooden poles/pillars rising from cement-brick foundation to roof eaves
	# Aligned with internal partition walls at Z = 4.7 (Bird Aviary) & Z = 8.3 (Guinea Pigs)
	var pole_sz := 0.085
	var east_zs := [z_n, 4.7, door_z0, door_z1, 8.3, z_s]
	for pz in east_zs:
		var is_door_post: bool = (absf(pz - door_z0) < 0.02 or absf(pz - door_z1) < 0.02)
		var base_y: float = 0.025 if is_door_post else found_h
		var ph: float = eave_e - base_y
		_add_box(zoo, Vector3(pole_sz, ph, pole_sz), mat_wood_thin, Vector3(x_e, base_y + ph * 0.5, pz), is_door_post, true)

	var west_zs := [z_n, 4.7, 8.3, z_s]
	for pz in west_zs:
		var ph := eave_w - found_h
		_add_box(zoo, Vector3(pole_sz, ph, pole_sz), mat_wood_thin, Vector3(x_w, found_h + ph * 0.5, pz), false, true)

	# Mid-North & Mid-South wooden poles
	var mid_eave := (eave_w + eave_e) * 0.5
	for pz in [z_n, z_s]:
		var ph := mid_eave - found_h
		_add_box(zoo, Vector3(pole_sz, ph, pole_sz), mat_wood_thin, Vector3(cx, found_h + ph * 0.5, pz), false, true)

	# Top horizontal wooden eave beams & sloped roof rafters
	_add_box(zoo, Vector3(0.085, 0.085, bd + 0.10), mat_wood_thin, Vector3(x_e, eave_e - 0.04, cz), false, false)
	_add_box(zoo, Vector3(0.085, 0.085, bd + 0.10), mat_wood_thin, Vector3(x_w, eave_w - 0.04, cz), false, false)
	_add_box(zoo, Vector3(0.085, 0.085, door_z1 - door_z0 + 0.04), mat_wood_thin, Vector3(x_e, 2.22, (door_z0 + door_z1) * 0.5), false, false)

	var slope_len := sqrt(bw * bw + (eave_e - eave_w) * (eave_e - eave_w))
	var slope_ang := atan2(eave_e - eave_w, bw)
	for rz in [z_n, 4.7, 8.3, z_s]:
		var rafter := _add_box(zoo, Vector3(slope_len + 0.50, 0.08, 0.07), mat_wood_thin, Vector3(cx, mid_eave, rz), false, false)
		rafter.rotation.z = slope_ang

	# Sloped corrugated zinc roof sheet with slight overhang
	var roof := _add_box(zoo, Vector3(slope_len + 0.75, 0.05, bd + 0.65), mat_zinc_roof, Vector3(cx, mid_eave + 0.06, cz), false, true)
	roof.rotation.z = slope_ang

	# Iron wire perimeter enclosure between outer poles (open ONLY at East doorway Z = 5.85..7.15)
	_add_wire_panel(zoo, Vector3(x_w, 0.0, z_n), Vector3(x_e, 0.0, z_n), found_h, eave_w, 0.25, true)
	_add_wire_panel(zoo, Vector3(x_w, 0.0, z_s), Vector3(x_e, 0.0, z_s), found_h, eave_w, 0.25, true)
	_add_wire_panel(zoo, Vector3(x_w, 0.0, z_n), Vector3(x_w, 0.0, z_s), found_h, eave_w, 0.25, true)
	_add_wire_panel(zoo, Vector3(x_e, 0.0, z_n), Vector3(x_e, 0.0, door_z0), found_h, eave_e, 0.25, true)
	_add_wire_panel(zoo, Vector3(x_e, 0.0, door_z1), Vector3(x_e, 0.0, z_s), found_h, eave_e, 0.25, true)
	_add_wire_panel(zoo, Vector3(x_e, 0.0, door_z0), Vector3(x_e, 0.0, door_z1), 2.24, eave_e, 0.24, false)

	# Simple 4-wooden-bar framed main door swinging cleanly outward East (+X)
	var door = HOUSE_DOOR_SCRIPT.new()
	door.name = "MiniZooDoor"
	door.position = Vector3(x_e, 0.025, door_z0 + 0.05)
	door.rotation.y = -PI * 0.5
	zoo.add_child(door)
	door.setup_wire_frame_door_swing(1.20, 2.15, 1.0, "Mini Zoo Door", mat_wood_thin, mat_iron_wire, mat_iron_wire, false)

	# === INTEGRATED WALL-SHARING ANIMAL SECTIONS ===
	# Walk-in entry hall stays open right inside MiniZooDoor: X = -14.8..-11.6, Z = 4.7..8.3
	_build_bird_aviary_section(zoo, x_w, x_e, z_n, 4.7, eave_w, eave_e)
	_build_rabbit_section(zoo, x_w, -14.8, 4.7, 8.3)
	_build_guinea_pig_section(zoo, x_w, x_e, 8.3, z_s)

	# Single feed bucket tucked neatly in entry-hall North-East corner
	_add_cyl(zoo, 0.14, 0.11, 0.26, mat_utility_blue, Vector3(-12.05, 0.155, 5.05), false, false, 8)

	# Dim hanging warm bulb centered inside the walk-in entry hall (non-shadow for mobile perf)
	_add_box(zoo, Vector3(0.03, 0.22, 0.03), mat_iron_wire, Vector3(-13.2, 2.52, cz), false, false)
	_add_box(zoo, Vector3(0.14, 0.06, 0.14), mat_iron_wire, Vector3(-13.2, 2.40, cz), false, false)
	var bulb := OmniLight3D.new()
	bulb.name = "MiniZooLight"
	bulb.set_meta("blackout_role", "indoor_s2_out")
	bulb.position = Vector3(-13.2, 2.30, cz)
	bulb.light_color = Color(1.0, 0.86, 0.62)
	bulb.light_energy = 0.85
	bulb.omni_range = 9.0
	bulb.shadow_enabled = false
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 16.0
	bulb.distance_fade_length = 4.0
	zoo.add_child(bulb)


func _build_bird_aviary_section(parent: Node3D, x0: float, x1: float, z0: float, z1: float, eave_w: float, eave_e: float) -> void:
	## Integrated full-height Bird Aviary sharing the Mini Zoo's North, West, and East outer walls
	## and sloped zinc roof — towering noticeably taller than the Rabbit & Guinea Pig sections.
	var sec := Node3D.new()
	sec.name = "BirdAviarySection"
	parent.add_child(sec)

	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var floor_y := 0.04

	# Single interior partition wall along Z = 4.7 (bolted directly into outer West & East poles)
	for px: float in [-14.8, -13.2]:
		var t_x: float = (px - x0) / (x1 - x0)
		var top_x: float = lerpf(eave_w, eave_e, t_x)
		_add_box(sec, Vector3(0.06, top_x - floor_y, 0.06), mat_wood_thin, Vector3(px, floor_y + (top_x - floor_y) * 0.5, z1), false, true)
	for py in [floor_y + 0.02, 1.05, 1.72]:
		_add_box(sec, Vector3((x1 - x0) - 0.10, 0.04, 0.04), mat_wood_thin, Vector3(cx, py, z1), false, false)

	_add_wire_panel(sec, Vector3(x0 + 0.05, 0.0, z1), Vector3(-14.8, 0.0, z1), floor_y, lerpf(eave_w, eave_e, (-14.8 - x0) / (x1 - x0)) - 0.04, 0.22, true)
	_add_wire_panel(sec, Vector3(-14.8, 0.0, z1), Vector3(-13.2, 0.0, z1), floor_y, lerpf(eave_w, eave_e, (-13.2 - x0) / (x1 - x0)) - 0.04, 0.22, true)
	_add_wire_panel(sec, Vector3(-13.2, 0.0, z1), Vector3(x1 - 0.05, 0.0, z1), floor_y, eave_e - 0.06, 0.22, true)

	# Small keeper-hatch wooden frame on front wire divider (facing entry hall)
	_add_box(sec, Vector3(0.035, 0.68, 0.035), mat_wood_thin, Vector3(-13.95, 1.38, z1 + 0.015), false, false)
	_add_box(sec, Vector3(0.035, 0.68, 0.035), mat_wood_thin, Vector3(-13.35, 1.38, z1 + 0.015), false, false)
	_add_box(sec, Vector3(0.63, 0.035, 0.035), mat_wood_thin, Vector3(-13.65, 1.04, z1 + 0.015), false, false)
	_add_box(sec, Vector3(0.63, 0.035, 0.035), mat_wood_thin, Vector3(-13.65, 1.72, z1 + 0.015), false, false)

	# Level 1 (cement floor): feeding board, hay scatter, seed & water bowls
	_add_box(sec, Vector3(1.50, 0.03, 0.90), mat_wood_thin, Vector3(cx - 1.15, floor_y, cz + 0.35), false, false)
	_add_box(sec, Vector3(2.20, 0.02, 1.30), mat_hay_bedding, Vector3(cx + 0.85, floor_y - 0.005, cz - 0.25), false, false)
	_add_cyl(sec, 0.10, 0.08, 0.06, mat_cloth_white, Vector3(cx - 0.75, floor_y + 0.04, cz + 0.35), false, false, 8)
	_add_cyl(sec, 0.09, 0.07, 0.055, mat_utility_blue, Vector3(cx - 1.15, floor_y + 0.038, cz + 0.20), false, false, 8)

	# Level 2 (mid perches spanning outer walls + feeding shelf anchored to West outer poles)
	_add_box(sec, Vector3((x1 - x0) - 0.28, 0.04, 0.045), mat_wood_thin, Vector3(cx, 1.05, z0 + 0.75), false, false)
	_add_box(sec, Vector3(3.20, 0.04, 0.045), mat_wood_thin, Vector3(cx + 0.85, 1.05, z1 - 0.85), false, false)
	_add_box(sec, Vector3(0.62, 0.035, 1.40), mat_wood_thin, Vector3(x0 + 0.42, 1.05, cz), false, false)
	_add_cyl(sec, 0.08, 0.065, 0.05, mat_cloth_white, Vector3(x0 + 0.42, 1.095, cz), false, false, 8)

	# Level 3 (high cross perch + 3 wooden nesting boxes anchored straight onto North & West outer walls)
	_add_box(sec, Vector3(0.045, 0.045, (z1 - z0) - 0.30), mat_wood_thin, Vector3(-14.6, 1.82, cz), false, false)
	_add_box(sec, Vector3(2.80, 0.045, 0.045), mat_wood_thin, Vector3(-13.6, 1.92, z0 + 1.05), false, false)
	for nb_pos in [
		Vector3(x0 + 0.28, 1.90, z0 + 0.85),
		Vector3(-15.5, 1.92, z0 + 0.28),
		Vector3(-13.3, 1.98, z0 + 0.28),
	]:
		_add_box(sec, Vector3(0.28, 0.30, 0.28), mat_wood_thin, nb_pos, false, false)
		_add_box(sec, Vector3(0.10, 0.025, 0.04), mat_wood_thin, nb_pos + Vector3(0.0, -0.09, 0.16), false, false)


func _build_rabbit_section(parent: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	## Integrated 3-level Rabbit section (1.65m tall) directly ahead of MiniZooDoor,
	## using the Mini Zoo's West outer wall (X = x0) and the Bird Aviary divider (Z = z0).
	var sec := Node3D.new()
	sec.name = "RabbitSection"
	parent.add_child(sec)

	var w := x1 - x0     # 2.6m
	var d := z1 - z0     # 3.6m
	var cx := (x0 + x1) * 0.5
	var cz := (z0 + z1) * 0.5
	var floor_y := 0.04
	var levels := [floor_y, 0.60, 1.14]
	var top_y := 1.65

	# Front wire-and-wood partition wall along X = x1 (facing walk-in entry hall)
	for pz in [cz]:
		_add_box(sec, Vector3(0.055, top_y - floor_y, 0.055), mat_wood_thin, Vector3(x1, floor_y + (top_y - floor_y) * 0.5, pz), false, true)
	for py in [levels[1], levels[2], top_y]:
		_add_box(sec, Vector3(0.045, 0.04, d), mat_wood_thin, Vector3(x1, py, cz), false, false)
		_add_box(sec, Vector3(w - 0.10, 0.035, 0.035), mat_wood_thin, Vector3(cx, py, z1), false, false)
	_add_wire_panel(sec, Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), floor_y, top_y, 0.20, true)
	# Partial wire side divider separating Rabbit & Guinea Pig ends inside West wall
	_add_wire_panel(sec, Vector3(x0 + 0.05, 0.0, z1), Vector3(x1, 0.0, z1), 1.48, top_y, 0.20, false)

	# Solid wooden top deck at Y = 1.65 (leaves clear headroom below the 2.5m Mini Zoo roof)
	_add_box(sec, Vector3(w - 0.04, 0.045, d - 0.04), mat_wood_thin, Vector3(cx + 0.02, top_y, cz), false, true)

	# 3 integrated wooden gallery floor levels anchored straight to West outer wall
	_add_box(sec, Vector3(w - 0.16, 0.035, d * 0.72), mat_wood_thin, Vector3(cx + 0.04, levels[1], z0 + d * 0.36), false, false)
	_add_box(sec, Vector3(w - 0.16, 0.035, d * 0.72), mat_wood_thin, Vector3(cx + 0.04, levels[2], z1 - d * 0.36), false, false)

	# Sloped wooden ramps connecting Level 1 -> Level 2 and Level 2 -> Level 3
	var ramp1 := _add_box(sec, Vector3(0.42, 0.028, 1.15), mat_wood_thin, Vector3(x1 - 0.45, 0.32, z1 - 0.56), false, false)
	ramp1.rotation_degrees.x = 29.0
	var ramp2 := _add_box(sec, Vector3(0.42, 0.028, 1.12), mat_wood_thin, Vector3(x0 + 0.62, 0.87, z0 + 0.62), false, false)
	ramp2.rotation_degrees.x = -29.0

	# Hay bedding, sleeping hutches tucked against West outer wall, food bowls, hanging water bottle
	_add_box(sec, Vector3(1.25, 0.025, 1.25), mat_hay_bedding, Vector3(cx - 0.22, floor_y + 0.01, z0 + 1.05), false, false)
	_add_box(sec, Vector3(0.56, 0.34, 0.60), mat_wood_thin, Vector3(x0 + 0.45, floor_y + 0.17, cz + 0.45), false, false)
	_add_box(sec, Vector3(0.54, 0.32, 0.54), mat_wood_thin, Vector3(x0 + 0.45, levels[1] + 0.18, z0 + 0.48), false, false)
	_add_box(sec, Vector3(1.15, 0.025, 1.10), mat_hay_bedding, Vector3(cx + 0.25, levels[2] + 0.03, z1 - 0.72), false, false)
	_add_cyl(sec, 0.09, 0.072, 0.055, mat_cloth_white, Vector3(x1 - 0.42, floor_y + 0.028, z0 + 0.85), false, false, 8)
	_add_cyl(sec, 0.08, 0.064, 0.050, mat_cloth_white, Vector3(x1 - 0.42, levels[2] + 0.042, z1 - 1.15), false, false, 8)
	_add_cyl(sec, 0.042, 0.042, 0.22, mat_cloth_white, Vector3(x1 + 0.03, levels[1] + 0.28, cz), false, false, 8)


func _build_guinea_pig_section(parent: Node3D, x0: float, x1: float, z0: float, z1: float) -> void:
	## Integrated 3-level Guinea Pig section (1.48m tall — shortest section) sharing the Mini Zoo's
	## South, West, and East outer walls. Front wire divider faces the walk-in entry hall.
	var sec := Node3D.new()
	sec.name = "GuineaPigSection"
	parent.add_child(sec)

	var w := x1 - x0     # 5.8m
	var d := z1 - z0     # 3.2m
	var cx := (x0 + x1) * 0.5
	var floor_y := 0.04
	var levels := [floor_y, 0.56, 1.02]
	var top_y := 1.48

	# Continuous front wire-and-wood partition wall along Z = 8.3 (bolted to West & East outer poles)
	for px in [-14.8, -13.2]:
		_add_box(sec, Vector3(0.055, top_y - floor_y, 0.055), mat_wood_thin, Vector3(px, floor_y + (top_y - floor_y) * 0.5, z0), false, true)
	for py in [levels[1], levels[2], top_y]:
		_add_box(sec, Vector3(w - 0.10, 0.038, 0.042), mat_wood_thin, Vector3(cx, py, z0), false, false)

	_add_wire_panel(sec, Vector3(x0 + 0.05, 0.0, z0), Vector3(-14.8, 0.0, z0), floor_y, top_y, 0.18, true)
	_add_wire_panel(sec, Vector3(-14.8, 0.0, z0), Vector3(-13.2, 0.0, z0), floor_y, top_y, 0.18, true)
	_add_wire_panel(sec, Vector3(-13.2, 0.0, z0), Vector3(x1 - 0.05, 0.0, z0), floor_y, top_y, 0.18, true)
	_add_wire_roof_cap(sec, x0 + 0.08, x1 - 0.08, z0 + 0.02, z1 - 0.08, top_y, 0.22)

	# 3 integrated wooden gallery decks anchored along the South outer wall
	_add_box(sec, Vector3(4.05, 0.032, 1.98), mat_wood_thin, Vector3(-15.22, levels[1], 10.35), false, false)
	_add_box(sec, Vector3(3.85, 0.032, 1.90), mat_wood_thin, Vector3(-13.68, levels[2], 10.40), false, false)

	# Sloped wooden ramps connecting Level 1 -> Level 2 and Level 2 -> Level 3
	var ramp1 := _add_box(sec, Vector3(0.98, 0.026, 0.36), mat_wood_thin, Vector3(-12.78, 0.30, 10.65), false, false)
	ramp1.rotation_degrees.z = -31.0
	var ramp2 := _add_box(sec, Vector3(0.94, 0.026, 0.36), mat_wood_thin, Vector3(-16.00, 0.79, 10.60), false, false)
	ramp2.rotation_degrees.z = 29.0

	# Cozy wooden hidey houses tucked against South brick foundation, hay bedding & food dishes
	_add_box(sec, Vector3(0.42, 0.26, 0.40), mat_wood_thin, Vector3(-16.65, floor_y + 0.13, 10.95), false, false)
	_add_box(sec, Vector3(0.40, 0.24, 0.38), mat_wood_thin, Vector3(-14.25, floor_y + 0.12, 10.98), false, false)
	_add_box(sec, Vector3(0.38, 0.24, 0.38), mat_wood_thin, Vector3(-12.15, levels[2] + 0.14, 10.96), false, false)
	_add_box(sec, Vector3(1.85, 0.022, 1.05), mat_hay_bedding, Vector3(-15.55, levels[1] + 0.028, 10.30), false, false)
	_add_box(sec, Vector3(1.55, 0.022, 1.00), mat_hay_bedding, Vector3(-13.30, floor_y + 0.01, 9.45), false, false)
	_add_cyl(sec, 0.075, 0.060, 0.045, mat_cloth_white, Vector3(-14.20, levels[1] + 0.04, 9.75), false, false, 8)
	_add_cyl(sec, 0.072, 0.058, 0.045, mat_cloth_white, Vector3(-13.20, levels[2] + 0.04, 9.85), false, false, 8)


# ==============================================================================
# 2. WEST SIDE YARD: LAUNDRY (AMPAIAN), UTILITY & GARDEN
# ==============================================================================
func _build_west_yard_props(parent: Node3D) -> void:
	var wy := Node3D.new()
	wy.name = "WestSideYard"
	parent.add_child(wy)

	# Concrete longkang (drainage channel curbs) along West house wall (no collider, flush)
	_add_box(wy, Vector3(0.10, 0.07, 37.5), mat_cement_brick, Vector3(-8.22, 0.035, 3.75), false, false)
	_add_box(wy, Vector3(0.10, 0.07, 37.5), mat_cement_brick, Vector3(-8.62, 0.035, 3.75), false, false)

	# 2 Wall-mounted AC outdoor compressor units
	for az in [-8.0, 15.5]:
		_add_box(wy, Vector3(0.36, 0.62, 0.88), mat_zinc_roof, Vector3(-8.24, 1.38, az), false, true)
		var fan := _add_cyl(wy, 0.22, 0.22, 0.05, mat_iron_wire, Vector3(-8.43, 1.38, az - 0.10), false, false, 12)
		fan.rotation_degrees.z = 90.0
		_add_box(wy, Vector3(0.38, 0.04, 0.05), mat_iron_wire, Vector3(-8.22, 1.05, az - 0.30), false, false)
		_add_box(wy, Vector3(0.38, 0.04, 0.05), mat_iron_wire, Vector3(-8.22, 1.05, az + 0.30), false, false)

	# Kampung Ampaian (clothesline) with eerie white hanging kain/shirts
	for lz in [-7.5, -5.8]:
		for lx in [-15.2, -12.4]:
			_add_cyl(wy, 0.03, 0.032, 2.05, mat_iron_wire, Vector3(lx, 1.025, lz), true, true, 6)
		_add_box(wy, Vector3(2.84, 0.014, 0.014), mat_iron_wire, Vector3(-13.8, 1.98, lz), false, false)
		_add_box(wy, Vector3(2.84, 0.014, 0.014), mat_iron_wire, Vector3(-13.8, 1.68, lz), false, false)

	var cloths := [
		{"pos": Vector3(-14.6, 1.54, -7.5), "sz": Vector3(0.54, 0.86, 0.04), "rot": 4.0},
		{"pos": Vector3(-13.7, 1.44, -7.5), "sz": Vector3(0.62, 1.06, 0.04), "rot": -5.0},
		{"pos": Vector3(-12.9, 1.58, -7.5), "sz": Vector3(0.46, 0.78, 0.04), "rot": 3.0},
		{"pos": Vector3(-14.4, 1.38, -5.8), "sz": Vector3(0.70, 1.18, 0.04), "rot": -3.0},
		{"pos": Vector3(-13.2, 1.56, -5.8), "sz": Vector3(0.52, 0.82, 0.04), "rot": 6.0},
	]
	for cl in cloths:
		var sheet := _add_box(wy, cl["sz"], mat_cloth_white, cl["pos"], false, false)
		sheet.rotation_degrees.x = float(cl["rot"])

	# Outdoor standpipe faucet + 2 blue water drums (tong air) + 3 potted plants
	_add_cyl(wy, 0.025, 0.025, 0.92, mat_iron_wire, Vector3(-8.88, 0.46, -2.0), false, false, 6)
	_add_box(wy, Vector3(0.20, 0.03, 0.03), mat_iron_wire, Vector3(-8.98, 0.86, -2.0), false, false)
	_add_cyl(wy, 0.28, 0.26, 0.88, mat_utility_blue, Vector3(-9.28, 0.44, -2.25), true, true, 12)
	_add_cyl(wy, 0.26, 0.24, 0.76, mat_utility_blue, Vector3(-9.25, 0.38, -1.48), true, true, 12)
	for pp in [Vector3(-9.05, 0.0, 12.6), Vector3(-9.08, 0.0, 13.35), Vector3(-9.12, 0.0, 14.05)]:
		_add_cyl(wy, 0.19, 0.14, 0.34, mat_hay_bedding, pp + Vector3(0.0, 0.17, 0.0), false, false, 8)
		_add_box(wy, Vector3(0.38, 0.42, 0.38), mat_foliage_green, pp + Vector3(0.0, 0.50, 0.0), false, false)

	# Winding stepping-stone footpath (batu pijak) from front yard past Mini Zoo to Stone Well
	var stone_z := -20.0
	var si := 0
	while stone_z <= 26.5:
		var sx := -10.1 + sin(float(si) * 0.55) * 0.22
		_add_box(wy, Vector3(0.66, 0.035, 0.46), mat_cement_brick, Vector3(sx, 0.018, stone_z), false, false)
		stone_z += 1.35
		si += 1
	# Short spur leading directly into the Mini Zoo doorway (Z = 6.5)
	_add_box(wy, Vector3(0.56, 0.035, 0.52), mat_cement_brick, Vector3(-10.75, 0.018, 6.5), false, false)
	_add_box(wy, Vector3(0.56, 0.035, 0.52), mat_cement_brick, Vector3(-11.35, 0.018, 6.5), false, false)

	# Overgrown banana grove & frangipani tree tucked along West brick wall (clear X = -11.5..-8.5)
	var west_bananas := [
		Vector3(-16.1, 0.0, -18.5),
		Vector3(-15.8, 0.0, -13.0),
		Vector3(-16.2, 0.0, -1.5),
		Vector3(-16.0, 0.0, 14.5),
		Vector3(-15.6, 0.0, 20.5),
		Vector3(-15.9, 0.0, 24.8),
	]
	for bi in range(west_bananas.size()):
		_add_banana_cluster(wy, west_bananas[bi], 2 if bi % 2 == 0 else 3, bi + 1)
	_add_frangipani_tree(wy, Vector3(-15.5, 0.0, 17.2))


# ==============================================================================
# 3. SOUTH-EAST SIDE YARD: KITCHEN UTILITY & BARN TRANSITION
# ==============================================================================
func _build_east_yard_props(parent: Node3D) -> void:
	var ey := Node3D.new()
	ey.name = "EastSideYard"
	parent.add_child(ey)

	# Firewood lean-to & sloped zinc awning against East house wall (X = 40.25..42.15, Z = 12.8..16.4)
	for pz in [12.9, 16.3]:
		_add_box(ey, Vector3(0.08, 2.05, 0.08), mat_wood_thin, Vector3(42.05, 1.025, pz), true, true)
		_add_box(ey, Vector3(0.08, 2.35, 0.08), mat_wood_thin, Vector3(40.30, 1.175, pz), false, false)
	var lt_roof := _add_box(ey, Vector3(2.05, 0.05, 3.85), mat_zinc_roof, Vector3(41.20, 2.22, 14.6), false, true)
	lt_roof.rotation_degrees.z = -9.0
	for row in range(4):
		for col in range(5):
			var log_z := 13.3 + float(col) * 0.62
			var log_y := 0.14 + float(row) * 0.24
			var log_m := _add_cyl(ey, 0.10, 0.11, 0.68, mat_wood_thin, Vector3(40.85, log_y, log_z), false, false, 6)
			log_m.rotation_degrees.z = 90.0

	# Gas cylinder (tong gas) iron wire lock-cage
	_add_box(ey, Vector3(0.95, 0.06, 1.25), mat_cement_brick, Vector3(40.72, 0.03, 17.8), true, false)
	for gz in [17.50, 18.10]:
		_add_cyl(ey, 0.18, 0.18, 0.62, mat_utility_blue, Vector3(40.70, 0.37, gz), false, true, 10)
		_add_cyl(ey, 0.09, 0.10, 0.14, mat_iron_wire, Vector3(40.70, 0.72, gz), false, false, 8)
	_add_wire_panel(ey, Vector3(41.18, 0.0, 17.18), Vector3(41.18, 0.0, 18.42), 0.06, 0.92, 0.20, true)
	_add_wire_panel(ey, Vector3(40.25, 0.0, 17.18), Vector3(41.18, 0.0, 17.18), 0.06, 0.92, 0.20, false)
	_add_wire_panel(ey, Vector3(40.25, 0.0, 18.42), Vector3(41.18, 0.0, 18.42), 0.06, 0.92, 0.20, false)
	_add_wire_roof_cap(ey, 40.25, 41.18, 17.18, 18.42, 0.92, 0.22)

	# Outdoor concrete wash basin & stacked blue plastic crates
	_add_box(ey, Vector3(0.68, 0.80, 1.10), mat_cement_brick, Vector3(40.66, 0.40, 19.75), true, true)
	_add_box(ey, Vector3(0.48, 0.18, 0.88), mat_iron_wire, Vector3(40.68, 0.76, 19.75), false, false)
	_add_cyl(ey, 0.025, 0.025, 0.36, mat_iron_wire, Vector3(40.38, 0.98, 19.75), false, false, 6)
	_add_box(ey, Vector3(0.56, 0.34, 0.72), mat_utility_blue, Vector3(40.76, 0.17, 21.30), true, true)
	_add_box(ey, Vector3(0.54, 0.34, 0.70), mat_utility_blue, Vector3(40.76, 0.51, 21.28), false, false)

	# Rusty burning barrel (tong bakar sampah) on East side near wall
	_add_cyl(ey, 0.31, 0.30, 0.88, mat_zinc_roof, Vector3(47.6, 0.44, 16.5), true, true, 12)
	_add_cyl(ey, 0.28, 0.28, 0.06, mat_iron_wire, Vector3(47.6, 0.86, 16.5), false, false, 12)

	# Concrete service stepping slabs connecting Shack_EastDoor -> RaisedAnimalBarn
	_add_box(ey, Vector3(0.52, 0.035, 0.84), mat_cement_brick, Vector3(46.05, 0.018, -0.38), false, false)
	_add_box(ey, Vector3(0.84, 0.035, 0.52), mat_cement_brick, Vector3(46.20, 0.018, 0.65), false, false)
	_add_box(ey, Vector3(0.84, 0.035, 0.52), mat_cement_brick, Vector3(45.45, 0.018, 1.65), false, false)
	var ez := 2.5
	var ei := 0
	while ez <= 25.0:
		var ex := 44.5 + sin(float(ei) * 0.45) * 0.28
		_add_box(ey, Vector3(0.84, 0.035, 0.52), mat_cement_brick, Vector3(ex, 0.018, ez), false, false)
		ez += 1.45
		ei += 1

	# Wheelbarrow + 3 burlap feed sacks transitioning to RaisedAnimalBarn
	var wb := Node3D.new()
	wb.position = Vector3(47.4, 0.0, 21.6)
	wb.rotation_degrees.y = -24.0
	ey.add_child(wb)
	_add_box(wb, Vector3(0.62, 0.34, 0.92), mat_zinc_roof, Vector3(0.0, 0.50, 0.0), true, true)
	_add_cyl(wb, 0.19, 0.19, 0.10, mat_iron_wire, Vector3(0.0, 0.19, -0.52), false, false, 10).rotation_degrees.z = 90.0
	for sx in [-0.24, 0.24]:
		_add_box(wb, Vector3(0.05, 0.05, 1.55), mat_wood_thin, Vector3(sx, 0.38, 0.22), false, false)
		_add_box(wb, Vector3(0.05, 0.36, 0.05), mat_wood_thin, Vector3(sx, 0.18, 0.36), false, false)

	for sp in [
		Vector3(46.8, 0.22, 23.1),
		Vector3(47.35, 0.22, 23.25),
		Vector3(47.05, 0.58, 23.18),
	]:
		var sack := _add_box(ey, Vector3(0.50, 0.42, 0.38), mat_cloth_white, sp, false, false)
		sack.rotation_degrees.y = sp.x * 11.0

	# Banana clusters along East brick wall
	var east_bananas := [
		Vector3(48.3, 0.0, 4.5),
		Vector3(48.5, 0.0, 10.0),
		Vector3(48.2, 0.0, 13.8),
		Vector3(48.4, 0.0, 24.0),
	]
	for bi in range(east_bananas.size()):
		_add_banana_cluster(ey, east_bananas[bi], 2, 20 + bi)
