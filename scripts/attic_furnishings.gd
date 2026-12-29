@tool
class_name AtticFurnishings
extends Node3D

## Modular ancestral-bungalow attic architecture, props, searchable storage,
## hiding wardrobes, surface spawn anchors, and dim hanging lighting.
## Occupies HouseAttic interior: X = 1.0..33.0, Z = -3.0..18.0, Y = 5.02..7.62.

const FLOOR_Y: float = 5.02
const CEIL_Y: float = 7.62
const ATTIC_H: float = 2.60

const SEARCHABLE_CONTAINER_SCRIPT := preload("res://scripts/searchable_container.gd")
const HIDING_SPOT_SCRIPT := preload("res://scripts/hiding_spot.gd")

var mat_wood: Material
var mat_trim: Material
var mat_wall: Material
var mat_teak_dark: StandardMaterial3D
var mat_crate_pine: StandardMaterial3D
var mat_dust_sheet: StandardMaterial3D
var mat_iron: StandardMaterial3D
var mat_brass: StandardMaterial3D
var mat_cardboard: StandardMaterial3D
var mat_rattan: StandardMaterial3D
var mat_runner: StandardMaterial3D
var mat_vent_bg: StandardMaterial3D
var mat_canvas_dark: StandardMaterial3D
var mat_enamel: StandardMaterial3D
var mat_bulb_glow: StandardMaterial3D
var mat_jar_glass: StandardMaterial3D


func _init() -> void:
	name = "AtticFurnishings"


func build(attic_root: Node3D, p_wood: Material, p_trim: Material, p_wall: Material) -> void:
	var old := attic_root.get_node_or_null("AtticFurnishings")
	if old:
		attic_root.remove_child(old)
		old.queue_free()

	mat_wood = p_wood
	mat_trim = p_trim
	mat_wall = p_wall
	_init_materials()

	attic_root.add_child(self)

	_build_structure_and_trusses()
	_build_gable_vents()
	_build_wing_partitions()
	_build_searchable_containers()
	_build_hiding_wardrobes()
	_build_surface_spawn_props()
	_build_shelving_racks()
	_build_sheet_draped_props()
	_build_crates_and_clutter()
	_build_floor_runners()
	_build_hanging_lights()


func _init_materials() -> void:
	mat_teak_dark = _make_mat(Color(0.24, 0.15, 0.09), 0.72, 0.04)
	mat_crate_pine = _make_mat(Color(0.46, 0.35, 0.22), 0.88, 0.02)
	mat_dust_sheet = _make_mat(Color(0.68, 0.65, 0.58), 0.94, 0.0)
	mat_iron = _make_mat(Color(0.16, 0.16, 0.18), 0.52, 0.72)
	mat_brass = _make_mat(Color(0.68, 0.53, 0.22), 0.34, 0.78)
	mat_cardboard = _make_mat(Color(0.50, 0.39, 0.26), 0.95, 0.0)
	mat_rattan = _make_mat(Color(0.52, 0.40, 0.25), 0.86, 0.0)
	mat_runner = _make_mat(Color(0.32, 0.22, 0.16), 0.96, 0.0)
	mat_vent_bg = _make_mat(Color(0.06, 0.07, 0.10), 0.95, 0.0)
	mat_canvas_dark = _make_mat(Color(0.18, 0.16, 0.14), 0.88, 0.0)
	mat_enamel = _make_mat(Color(0.20, 0.24, 0.22), 0.42, 0.55)

	mat_bulb_glow = StandardMaterial3D.new()
	mat_bulb_glow.albedo_color = Color(1.0, 0.88, 0.62)
	mat_bulb_glow.emission_enabled = true
	mat_bulb_glow.emission = Color(0.96, 0.78, 0.46)
	mat_bulb_glow.emission_energy_multiplier = 1.6
	mat_bulb_glow.roughness = 0.2

	mat_jar_glass = StandardMaterial3D.new()
	mat_jar_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_jar_glass.albedo_color = Color(0.62, 0.70, 0.64, 0.42)
	mat_jar_glass.roughness = 0.18


func _build_structure_and_trusses() -> void:
	var g := _make_group("AtticStructure")

	# Longitudinal central ridge beam
	_add_box(g, Vector3(31.4, 0.22, 0.24), mat_trim, Vector3(17.0, CEIL_Y - 0.12, 7.5))

	# Exposed transverse timber tie-beams & corner knee braces (keep braces Y >= 7.05 for headroom)
	for rx: float in [4.5, 9.0, 13.5, 18.0, 22.5, 27.0, 31.0]:
		_add_box(g, Vector3(0.22, 0.24, 20.68), mat_trim, Vector3(rx, CEIL_Y - 0.13, 7.5))
		for sz: float in [-1.0, 1.0]:
			var brace := _add_box(g, Vector3(0.14, 0.14, 0.92), mat_trim, Vector3(rx, CEIL_Y - 0.36, 7.5 + sz * 9.85))
			brace.rotation.x = sz * deg_to_rad(36.0)

	# Structural vertical timber support posts (North row Z=2.2, South row Z=13.2)
	var posts_body := StaticBody3D.new()
	posts_body.name = "SupportPosts"
	posts_body.collision_layer = 1
	posts_body.collision_mask = 0
	g.add_child(posts_body)
	for px: float in [5.5, 11.5, 17.5, 22.5]:
		for pz: float in [2.2, 13.2]:
			_add_col_box(posts_body, Vector3(0.18, ATTIC_H - 0.04, 0.18), mat_trim, Vector3(px, FLOOR_Y + (ATTIC_H - 0.04) * 0.5, pz))
			# Base plinth collar seated cleanly above attic floor
			_add_box(posts_body, Vector3(0.24, 0.08, 0.24), mat_teak_dark, Vector3(px, FLOOR_Y + 0.045, pz))


func _build_gable_vents() -> void:
	var g := _make_group("GableVents")
	for side_x: float in [1.18, 32.82]:
		var sgn: float = 1.0 if side_x < 17.0 else -1.0
		var v_pos := Vector3(side_x, FLOOR_Y + 1.53, 7.5)
		_add_box(g, Vector3(0.05, 1.10, 1.60), mat_vent_bg, v_pos)
		# Outer wooden louver frame (non-overlapping)
		_add_box(g, Vector3(0.09, 0.10, 1.76), mat_teak_dark, v_pos + Vector3(sgn * 0.02, 0.58, 0.0))
		_add_box(g, Vector3(0.09, 0.10, 1.76), mat_teak_dark, v_pos + Vector3(sgn * 0.02, -0.58, 0.0))
		_add_box(g, Vector3(0.09, 1.06, 0.10), mat_teak_dark, v_pos + Vector3(sgn * 0.02, 0.0, -0.83))
		_add_box(g, Vector3(0.09, 1.06, 0.10), mat_teak_dark, v_pos + Vector3(sgn * 0.02, 0.0, 0.83))
		for li: int in range(6):
			var ly := -0.40 + float(li) * 0.16
			var slat := _add_box(g, Vector3(0.06, 0.028, 1.54), mat_crate_pine, v_pos + Vector3(sgn * 0.03, ly, 0.0))
			slat.rotation.z = sgn * deg_to_rad(28.0)


func _build_wing_partitions() -> void:
	var g := _make_group("WingPartitions")
	# East-Central divider at X = 19.5: breaks straight sightline from Upper Attic Door (X=23.8, Z=8.45)
	_build_slatted_partition(g, "EastDiv_North", 19.5, -2.85, 2.20)
	_build_slatted_partition(g, "EastDiv_Center", 19.5, 5.40, 9.40)
	_build_slatted_partition(g, "EastDiv_South", 19.5, 13.20, 17.85)

	# West-Central divider at X = 11.5: wide Z=4.5..12.2 opening into West Escape Wing & Escape Hatch
	_build_slatted_partition(g, "WestDiv_North", 11.5, -2.85, 4.50)
	_build_slatted_partition(g, "WestDiv_South", 11.5, 12.20, 17.85)


func _build_slatted_partition(parent: Node3D, p_name: String, x_pos: float, z0: float, z1: float) -> void:
	var span := z1 - z0
	var cz := (z0 + z1) * 0.5
	var body := StaticBody3D.new()
	body.name = p_name
	body.position = Vector3(x_pos, FLOOR_Y, cz)
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)

	# Single clean collider for navigation reliability
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.14, 2.38, span)
	col.shape = bs
	col.position = Vector3(0.0, 1.19, 0.0)
	body.add_child(col)

	# Bottom kickboard, mid rail, top rail (non-overlapping)
	_add_box(body, Vector3(0.12, 0.72, span), mat_teak_dark, Vector3(0.0, 0.36, 0.0))
	_add_box(body, Vector3(0.14, 0.08, span), mat_trim, Vector3(0.0, 0.76, 0.0))
	_add_box(body, Vector3(0.14, 0.10, span), mat_trim, Vector3(0.0, 2.34, 0.0))

	# Vertical wooden slats above kickboard
	var n_slats := maxi(2, int(floor(span / 0.28)))
	for i: int in range(n_slats):
		var sz := lerpf(-span * 0.5 + 0.12, span * 0.5 - 0.12, float(i) / float(n_slats - 1))
		_add_box(body, Vector3(0.055, 1.48, 0.065), mat_crate_pine, Vector3(0.0, 1.54, sz))


func _build_searchable_containers() -> void:
	var g := _make_group("AtticContainers")
	_build_storage_cabinet(g, "AtticCabinet_NW", Vector3(4.0, FLOOR_Y, -2.25), 0.0, 1.38, 1.72, 0.54, "attic_cabinet_nw", "Attic Storage Cabinet")
	_build_dresser_drawer(g, "AtticDresser_N", Vector3(15.2, FLOOR_Y, -2.25), 0.0, 1.18, 0.88, 0.52, "attic_dresser_n", "Heirloom Dresser Drawer")
	_build_storage_cabinet(g, "AtticCabinet_SW", Vector3(4.2, FLOOR_Y, 17.25), 180.0, 1.38, 1.72, 0.54, "attic_cabinet_sw", "Old Linen Cabinet")
	_build_dresser_drawer(g, "AtticDesk_SE", Vector3(26.2, FLOOR_Y, 17.15), 180.0, 1.30, 0.82, 0.58, "attic_desk_se", "Attic Study Desk Drawer")


func _build_storage_cabinet(
	parent: Node3D,
	p_name: String,
	pos: Vector3,
	rot_deg: float,
	w: float,
	h: float,
	d: float,
	cid: String,
	clabel: String
) -> void:
	var body := StaticBody3D.new()
	body.name = p_name
	body.position = pos
	body.rotation_degrees.y = rot_deg
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)

	var t := 0.045
	# Hollow carcass (plinth, back, sides, top crown - non-overlapping)
	_add_col_box(body, Vector3(w, 0.06, d), mat_teak_dark, Vector3(0.0, 0.03, 0.0))
	_add_col_box(body, Vector3(w, h - 0.12, t), mat_teak_dark, Vector3(0.0, 0.06 + (h - 0.12) * 0.5, -d * 0.5 + t * 0.5))
	_add_col_box(body, Vector3(t, h - 0.12, d - t), mat_teak_dark, Vector3(-w * 0.5 + t * 0.5, 0.06 + (h - 0.12) * 0.5, t * 0.5))
	_add_col_box(body, Vector3(t, h - 0.12, d - t), mat_teak_dark, Vector3(w * 0.5 - t * 0.5, 0.06 + (h - 0.12) * 0.5, t * 0.5))
	_add_col_box(body, Vector3(w + 0.06, 0.06, d + 0.05), mat_trim, Vector3(0.0, h - 0.03, 0.0))

	var sc := SEARCHABLE_CONTAINER_SCRIPT.new()
	sc.name = "SearchableContainer"
	body.add_child(sc)
	sc.setup_container({
		"id": cid,
		"label": clabel,
		"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
		"front_dir": Vector3(0.0, 0.0, 1.0),
		"is_large": true,
		"replace_parent_mesh": false,
		"bay_center": Vector3(0.0, 0.06 + (h - 0.12) * 0.5, 0.02),
		"bay_size": Vector3(w - t * 2.0, h - 0.14, d - t - 0.02),
		"wood_mat": mat_teak_dark,
		"trim_mat": mat_crate_pine,
		"glass_doors": false,
	})


func _build_dresser_drawer(
	parent: Node3D,
	p_name: String,
	pos: Vector3,
	rot_deg: float,
	w: float,
	h: float,
	d: float,
	cid: String,
	clabel: String
) -> void:
	var body := StaticBody3D.new()
	body.name = p_name
	body.position = pos
	body.rotation_degrees.y = rot_deg
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)

	var t := 0.045
	# Legs/lower frame + tabletop + side/back carcass leaving upper front drawer bay hollow
	_add_col_box(body, Vector3(w + 0.06, 0.05, d + 0.06), mat_trim, Vector3(0.0, h - 0.025, 0.0))
	var bay_bot := h - 0.30
	_add_col_box(body, Vector3(w, bay_bot, d), mat_teak_dark, Vector3(0.0, bay_bot * 0.5, 0.0))
	_add_col_box(body, Vector3(t, 0.25, d), mat_teak_dark, Vector3(-w * 0.5 + t * 0.5, bay_bot + 0.125, 0.0))
	_add_col_box(body, Vector3(t, 0.25, d), mat_teak_dark, Vector3(w * 0.5 - t * 0.5, bay_bot + 0.125, 0.0))
	_add_col_box(body, Vector3(w - t * 2.0, 0.25, t), mat_teak_dark, Vector3(0.0, bay_bot + 0.125, -d * 0.5 + t * 0.5))

	var sc := SEARCHABLE_CONTAINER_SCRIPT.new()
	sc.name = "SearchableContainer"
	body.add_child(sc)
	sc.setup_container({
		"id": cid,
		"label": clabel,
		"kind": SearchableContainer.ContainerKind.DRAWER,
		"front_dir": Vector3(0.0, 0.0, 1.0),
		"is_large": false,
		"replace_parent_mesh": false,
		"bay_center": Vector3(0.0, bay_bot + 0.125, 0.02),
		"bay_size": Vector3(w - t * 2.0 - 0.02, 0.23, d - t - 0.02),
		"wood_mat": mat_teak_dark,
		"trim_mat": mat_crate_pine,
	})


func _build_hiding_wardrobes() -> void:
	_create_attic_wardrobe("AtticWardrobe_West", Vector3(1.50, FLOOR_Y, 6.20), 1.0)
	_create_attic_wardrobe("AtticWardrobe_East", Vector3(32.50, FLOOR_Y, 12.60), -1.0)


func _create_attic_wardrobe(p_name: String, pos: Vector3, front_sign: float) -> void:
	var ward := StaticBody3D.new()
	ward.name = p_name
	ward.position = pos
	ward.collision_layer = 1
	ward.collision_mask = 0
	self.add_child(ward)

	var col := CollisionShape3D.new()
	col.name = "Collision"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.60, 2.10, 1.50)
	col.shape = bs
	col.position = Vector3(0.0, 1.05, 0.0)
	ward.add_child(col)

	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(0.60, 2.10, 1.50)
	bm.material = mat_teak_dark
	mi.mesh = bm
	mi.position = Vector3(0.0, 1.05, 0.0)
	ward.add_child(mi)

	var hs := HIDING_SPOT_SCRIPT.new()
	hs.name = "HidingSpot"
	ward.add_child(hs)
	hs.setup(
		HidingSpot.SpotKind.WARDROBE,
		"Attic Wardrobe",
		Vector3(1.15, 2.0, 1.55),
		Vector3(front_sign * 0.62, 1.0, 0.0),
		front_sign
	)


func _build_surface_spawn_props() -> void:
	# 1. AtticTable_Center (direct child; center spawn offset (0, 0.78, 0) kept clear)
	var table := StaticBody3D.new()
	table.name = "AtticTable_Center"
	table.position = Vector3(15.5, FLOOR_Y, 6.5)
	table.collision_layer = 1
	table.collision_mask = 0
	self.add_child(table)
	_add_col_box(table, Vector3(1.80, 0.06, 1.05), mat_teak_dark, Vector3(0.0, 0.75, 0.0))
	for lx: float in [-0.78, 0.78]:
		for lz: float in [-0.40, 0.40]:
			_add_col_box(table, Vector3(0.09, 0.72, 0.09), mat_trim, Vector3(lx, 0.36, lz))
	# Dusty ledgers & unlit brass candlestick off to one corner
	_add_box(table, Vector3(0.26, 0.04, 0.34), mat_cardboard, Vector3(-0.62, 0.80, -0.26))
	_add_box(table, Vector3(0.22, 0.035, 0.30), mat_teak_dark, Vector3(-0.60, 0.838, -0.24))
	_add_cyl(table, 0.055, 0.070, 0.03, mat_brass, Vector3(0.64, 0.795, -0.30))
	_add_cyl(table, 0.014, 0.018, 0.16, mat_brass, Vector3(0.64, 0.89, -0.30))
	_add_cyl(table, 0.011, 0.012, 0.07, mat_dust_sheet, Vector3(0.64, 1.005, -0.30))

	# 2. AtticWorkbench_East (direct child; center spawn offset (0, 0.88, 0) kept clear)
	var bench := StaticBody3D.new()
	bench.name = "AtticWorkbench_East"
	bench.position = Vector3(29.8, FLOOR_Y, 2.2)
	bench.collision_layer = 1
	bench.collision_mask = 0
	self.add_child(bench)
	_add_col_box(bench, Vector3(2.10, 0.07, 0.78), mat_crate_pine, Vector3(0.0, 0.845, 0.0))
	_add_col_box(bench, Vector3(1.94, 0.05, 0.66), mat_trim, Vector3(0.0, 0.24, 0.0))
	for lx: float in [-0.94, 0.94]:
		for lz: float in [-0.30, 0.30]:
			_add_col_box(bench, Vector3(0.08, 0.81, 0.08), mat_trim, Vector3(lx, 0.405, lz))
	_add_box(bench, Vector3(0.42, 0.22, 0.28), mat_iron, Vector3(0.68, 0.99, -0.14))
	_add_cyl(bench, 0.08, 0.08, 0.20, mat_cardboard, Vector3(-0.74, 0.365, 0.06))

	# 3. AtticCrateStack_West (direct child; center spawn offset (0, 0.86, 0) kept clear)
	var crate := StaticBody3D.new()
	crate.name = "AtticCrateStack_West"
	crate.position = Vector3(3.2, FLOOR_Y, 11.8)
	crate.collision_layer = 1
	crate.collision_mask = 0
	self.add_child(crate)
	_build_detailed_crate_parts(crate, Vector3(0.92, 0.86, 0.92))


func _build_shelving_racks() -> void:
	var g := _make_group("ShelvingRacks")
	var specs := [
		{"pos": Vector3(8.0, FLOOR_Y, -2.35), "rot": 0.0, "w": 2.2, "h": 1.95},
		{"pos": Vector3(25.5, FLOOR_Y, -2.35), "rot": 0.0, "w": 2.4, "h": 1.95},
		{"pos": Vector3(8.6, FLOOR_Y, 17.25), "rot": 180.0, "w": 2.1, "h": 1.90},
		{"pos": Vector3(16.5, FLOOR_Y, 17.25), "rot": 180.0, "w": 2.3, "h": 1.95},
	]
	for idx: int in range(specs.size()):
		var sp: Dictionary = specs[idx]
		var w: float = float(sp["w"])
		var h: float = float(sp["h"])
		var d: float = 0.56
		var rack := StaticBody3D.new()
		rack.name = "AtticShelf_%d" % idx
		rack.position = sp["pos"]
		rack.rotation_degrees.y = float(sp["rot"])
		rack.collision_layer = 1
		rack.collision_mask = 0
		g.add_child(rack)

		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w, h, d)
		col.shape = bs
		col.position = Vector3(0.0, h * 0.5, 0.0)
		rack.add_child(col)

		for lx: float in [-w * 0.5 + 0.04, w * 0.5 - 0.04]:
			for lz: float in [-d * 0.5 + 0.04, d * 0.5 - 0.04]:
				_add_box(rack, Vector3(0.06, h, 0.06), mat_trim, Vector3(lx, h * 0.5, lz))
		for sy: float in [0.16, 0.72, 1.28, h - 0.05]:
			_add_box(rack, Vector3(w, 0.04, d), mat_crate_pine, Vector3(0.0, sy, 0.0))

		# Clutter on shelves: cardboard cartons, tins, glass jars, folded linens
		_add_box(rack, Vector3(0.42, 0.32, 0.38), mat_cardboard, Vector3(-w * 0.28, 0.34, 0.0))
		_add_box(rack, Vector3(0.36, 0.26, 0.34), mat_crate_pine, Vector3(w * 0.24, 0.31, 0.02))
		_add_box(rack, Vector3(0.48, 0.22, 0.36), mat_dust_sheet, Vector3(-w * 0.18, 0.85, 0.0))
		_add_cyl(rack, 0.075, 0.075, 0.22, mat_jar_glass, Vector3(w * 0.20, 0.85, 0.0))
		_add_cyl(rack, 0.065, 0.065, 0.18, mat_iron, Vector3(w * 0.35, 0.83, 0.0))
		_add_box(rack, Vector3(0.44, 0.30, 0.36), mat_cardboard, Vector3(w * 0.18, 1.45, 0.0))
		_add_box(rack, Vector3(0.38, 0.28, 0.34), mat_rattan, Vector3(-w * 0.26, 1.44, 0.0))


func _build_sheet_draped_props() -> void:
	var g := _make_group("SheetDrapedProps")

	# Draped vintage armchair near central study table
	var chair := StaticBody3D.new()
	chair.name = "DrapedArmchair"
	chair.position = Vector3(13.8, FLOOR_Y, 5.4)
	chair.rotation_degrees.y = 32.0
	chair.collision_layer = 1
	chair.collision_mask = 0
	g.add_child(chair)
	_add_col_box(chair, Vector3(0.84, 0.48, 0.78), mat_dust_sheet, Vector3(0.0, 0.24, 0.0))
	_add_col_box(chair, Vector3(0.82, 0.56, 0.26), mat_dust_sheet, Vector3(0.0, 0.74, -0.26))
	_add_box(chair, Vector3(0.14, 0.20, 0.64), mat_dust_sheet, Vector3(-0.36, 0.56, 0.04))
	_add_box(chair, Vector3(0.14, 0.20, 0.64), mat_dust_sheet, Vector3(0.36, 0.56, 0.04))
	_add_box(chair, Vector3(0.88, 0.04, 0.82), mat_dust_sheet, Vector3(0.0, 0.02, 0.0))

	# Draped tall leaning mirror against West-Central partition
	var mirror := StaticBody3D.new()
	mirror.name = "DrapedTallMirror"
	mirror.position = Vector3(11.95, FLOOR_Y, 1.0)
	mirror.rotation_degrees.y = 90.0
	mirror.collision_layer = 1
	mirror.collision_mask = 0
	g.add_child(mirror)
	_add_col_box(mirror, Vector3(0.86, 1.88, 0.14), mat_teak_dark, Vector3(0.0, 0.94, -0.05))
	var drape := _add_box(mirror, Vector3(0.92, 1.66, 0.08), mat_dust_sheet, Vector3(0.0, 0.85, 0.06))
	drape.rotation.x = deg_to_rad(-6.0)

	# Draped side table along NE wall
	var side_tbl := StaticBody3D.new()
	side_tbl.name = "DrapedSideTable"
	side_tbl.position = Vector3(22.6, FLOOR_Y, -1.7)
	side_tbl.collision_layer = 1
	side_tbl.collision_mask = 0
	g.add_child(side_tbl)
	_add_col_box(side_tbl, Vector3(0.76, 0.74, 0.76), mat_dust_sheet, Vector3(0.0, 0.37, 0.0))
	_add_box(side_tbl, Vector3(0.82, 0.06, 0.82), mat_dust_sheet, Vector3(0.0, 0.74, 0.0))


func _build_crates_and_clutter() -> void:
	var g := _make_group("CratesAndClutter")

	var crate_specs := [
		{"pos": Vector3(2.4, FLOOR_Y, -1.2), "size": Vector3(1.10, 0.92, 1.10), "rot": 8.0},
		{"pos": Vector3(31.2, FLOOR_Y, -1.2), "size": Vector3(1.05, 0.88, 0.95), "rot": -12.0},
		{"pos": Vector3(31.5, FLOOR_Y, 4.4), "size": Vector3(0.90, 0.74, 1.20), "rot": 5.0},
		{"pos": Vector3(17.0, FLOOR_Y, 11.6), "size": Vector3(1.00, 0.80, 0.90), "rot": -16.0},
		{"pos": Vector3(31.2, FLOOR_Y, 16.0), "size": Vector3(1.15, 1.02, 0.92), "rot": 4.0},
	]
	for idx: int in range(crate_specs.size()):
		var cs: Dictionary = crate_specs[idx]
		var sz: Vector3 = cs["size"]
		var body := StaticBody3D.new()
		body.name = "ShippingCrate_%d" % idx
		body.position = cs["pos"]
		body.rotation_degrees.y = float(cs["rot"])
		body.collision_layer = 1
		body.collision_mask = 0
		g.add_child(body)
		_build_detailed_crate_parts(body, sz)

	# Small stacked cardboard cartons near NW & East corners
	_add_box(g, Vector3(0.54, 0.44, 0.46), mat_cardboard, Vector3(3.4, FLOOR_Y + 0.22, -0.5))
	_add_box(g, Vector3(0.42, 0.36, 0.38), mat_cardboard, Vector3(3.42, FLOOR_Y + 0.62, -0.52))
	_add_box(g, Vector3(0.60, 0.42, 0.50), mat_cardboard, Vector3(23.1, FLOOR_Y + 0.21, 14.5))
	_add_box(g, Vector3(0.48, 0.38, 0.42), mat_cardboard, Vector3(23.1, FLOOR_Y + 0.61, 14.5))

	# Vintage dusty wooden armchairs (seated away from pathways)
	_build_simple_chair(g, Vector3(16.8, FLOOR_Y, 4.2), -145.0)
	_build_simple_chair(g, Vector3(20.6, FLOOR_Y, 15.6), 30.0)

	# Leaning wooden stepladder against SW support post
	var ladder := Node3D.new()
	ladder.name = "WoodenStepladder"
	ladder.position = Vector3(11.12, FLOOR_Y, 12.78)
	ladder.rotation.z = deg_to_rad(-16.0)
	g.add_child(ladder)
	for lz: float in [-0.24, 0.24]:
		_add_box(ladder, Vector3(0.055, 2.05, 0.055), mat_crate_pine, Vector3(0.0, 1.02, lz))
	for ri: int in range(6):
		_add_box(ladder, Vector3(0.045, 0.035, 0.48), mat_trim, Vector3(0.0, 0.28 + float(ri) * 0.30, 0.0))

	# Leaning dusty framed portraits
	_build_leaning_portrait(g, Vector3(19.25, FLOOR_Y, 7.4), -90.0, 0.72, 0.96)
	_build_leaning_portrait(g, Vector3(1.55, FLOOR_Y, 14.5), 90.0, 0.88, 1.12)

	# Woven rotan baskets, galvanized buckets & rolled carpet
	_add_cyl(g, 0.22, 0.17, 0.38, mat_rattan, Vector3(6.4, FLOOR_Y + 0.19, 15.8))
	_add_cyl(g, 0.20, 0.16, 0.34, mat_rattan, Vector3(28.4, FLOOR_Y + 0.17, 15.8))
	_add_cyl(g, 0.18, 0.14, 0.32, mat_iron, Vector3(10.1, FLOOR_Y + 0.16, 8.8))
	var rug_roll := _add_cyl(g, 0.11, 0.11, 1.65, mat_runner, Vector3(27.2, FLOOR_Y + 0.11, -1.6))
	rug_roll.rotation.z = deg_to_rad(90.0)
	rug_roll.rotation.y = deg_to_rad(14.0)

	# Antique brass birdcage hanging cleanly over AtticTable_Center (well above head level)
	var cage := Node3D.new()
	cage.name = "HangingBirdcage"
	cage.position = Vector3(15.5, 6.88, 6.5)
	g.add_child(cage)
	_add_cyl(cage, 0.008, 0.008, 0.66, mat_iron, Vector3(0.0, 0.38, 0.0))
	_add_cyl(cage, 0.22, 0.22, 0.04, mat_brass, Vector3(0.0, -0.22, 0.0))
	_add_cyl(cage, 0.16, 0.22, 0.10, mat_brass, Vector3(0.0, 0.06, 0.0))
	for bi: int in range(8):
		var ang := float(bi) * (TAU / 8.0)
		_add_box(cage, Vector3(0.012, 0.28, 0.012), mat_brass, Vector3(cos(ang) * 0.20, -0.07, sin(ang) * 0.20))


func _build_detailed_crate_parts(parent: StaticBody3D, sz: Vector3) -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	col.position = Vector3(0.0, sz.y * 0.5, 0.0)
	parent.add_child(col)

	_add_box(parent, sz - Vector3(0.04, 0.04, 0.04), mat_crate_pine, Vector3(0.0, sz.y * 0.5, 0.0))
	# Horizontal top/bottom rim battens
	for sy: float in [0.05, sz.y - 0.05]:
		_add_box(parent, Vector3(sz.x, 0.09, sz.z + 0.01), mat_trim, Vector3(0.0, sy, 0.0))
	# Vertical corner iron straps
	for sx: float in [-1.0, 1.0]:
		for sz_s: float in [-1.0, 1.0]:
			_add_box(parent, Vector3(0.07, sz.y, 0.07), mat_iron, Vector3(sx * (sz.x * 0.5 - 0.03), sz.y * 0.5, sz_s * (sz.z * 0.5 - 0.03)))


func _build_simple_chair(parent: Node3D, pos: Vector3, rot_deg: float) -> void:
	var chair := StaticBody3D.new()
	chair.position = pos
	chair.rotation_degrees.y = rot_deg
	chair.collision_layer = 1
	chair.collision_mask = 0
	parent.add_child(chair)
	_add_col_box(chair, Vector3(0.50, 0.05, 0.48), mat_teak_dark, Vector3(0.0, 0.45, 0.0))
	_add_col_box(chair, Vector3(0.50, 0.52, 0.05), mat_teak_dark, Vector3(0.0, 0.72, -0.22))
	for lx: float in [-0.21, 0.21]:
		for lz: float in [-0.20, 0.20]:
			_add_box(chair, Vector3(0.05, 0.44, 0.05), mat_trim, Vector3(lx, 0.22, lz))


func _build_leaning_portrait(parent: Node3D, pos: Vector3, rot_deg: float, w: float, h: float) -> void:
	var frame := Node3D.new()
	frame.position = pos
	frame.rotation_degrees.y = rot_deg
	parent.add_child(frame)
	var holder := Node3D.new()
	holder.rotation.x = deg_to_rad(-11.0)
	frame.add_child(holder)
	_add_box(holder, Vector3(w, h, 0.04), mat_canvas_dark, Vector3(0.0, h * 0.5, 0.0))
	_add_box(holder, Vector3(w + 0.10, 0.06, 0.06), mat_brass, Vector3(0.0, h, 0.01))
	_add_box(holder, Vector3(w + 0.10, 0.06, 0.06), mat_brass, Vector3(0.0, 0.03, 0.01))
	_add_box(holder, Vector3(0.06, h - 0.04, 0.06), mat_brass, Vector3(-w * 0.5 - 0.02, h * 0.5, 0.01))
	_add_box(holder, Vector3(0.06, h - 0.04, 0.06), mat_brass, Vector3(w * 0.5 + 0.02, h * 0.5, 0.01))


func _build_floor_runners() -> void:
	# Thin visual-only faded woven runners guiding eyes from Top of Stairs (X=22.0, Z=10.72) -> Archway -> Center Table -> Escape Hatch
	# (stopped cleanly clear of top stair nosing X=22.0 and north of hatch curb Z=9.32)
	var g := _make_group("FloorRunners")
	_add_box(g, Vector3(3.4, 0.008, 1.25), mat_runner, Vector3(20.1, FLOOR_Y + 0.008, 10.72))
	_add_box(g, Vector3(1.30, 0.008, 3.0), mat_runner, Vector3(17.9, FLOOR_Y + 0.008, 9.35))
	_add_box(g, Vector3(6.2, 0.008, 1.30), mat_runner, Vector3(13.2, FLOOR_Y + 0.008, 8.45))
	_add_box(g, Vector3(2.0, 0.008, 1.52), mat_runner, Vector3(8.1, FLOOR_Y + 0.008, 8.56))


func _build_hanging_lights() -> void:
	var g := _make_group("AtticLights")
	var specs := [
		{"name": "AtticBulb_East", "pos": Vector2(21.2, 10.72), "energy": 0.50, "range": 10.5},
		{"name": "AtticBulb_Center", "pos": Vector2(15.5, 6.50), "energy": 0.48, "range": 11.0},
		{"name": "AtticBulb_WestHatch", "pos": Vector2(8.10, 10.10), "energy": 0.48, "range": 10.5},
	]
	for sp: Dictionary in specs:
		var p: Vector2 = sp["pos"]
		var fixture := Node3D.new()
		fixture.name = str(sp["name"]) + "_Fixture"
		fixture.position = Vector3(p.x, CEIL_Y, p.y)
		g.add_child(fixture)

		# Cord, enamel shade cone, warm bulb mesh
		_add_cyl(fixture, 0.008, 0.008, 0.34, mat_iron, Vector3(0.0, -0.17, 0.0))
		_add_cyl(fixture, 0.06, 0.22, 0.10, mat_enamel, Vector3(0.0, -0.35, 0.0))
		_add_cyl(fixture, 0.036, 0.036, 0.065, mat_bulb_glow, Vector3(0.0, -0.42, 0.0))

		var omni := OmniLight3D.new()
		omni.name = str(sp["name"])
		omni.set_meta("blackout_role", "indoor_s2_out")
		omni.position = Vector3(0.0, -0.50, 0.0)
		omni.light_color = Color(0.92, 0.74, 0.48)
		omni.light_energy = float(sp["energy"])
		omni.omni_range = float(sp["range"])
		omni.omni_attenuation = 1.6
		omni.shadow_enabled = false
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 14.0
		omni.distance_fade_length = 4.0
		fixture.add_child(omni)


func apply_blackout_state(state: int) -> void:
	if mat_bulb_glow == null:
		return
	if state == 0:
		mat_bulb_glow.albedo_color = Color(1.0, 0.92, 0.72)
		mat_bulb_glow.emission_enabled = true
		mat_bulb_glow.emission = Color(0.96, 0.78, 0.46)
		mat_bulb_glow.emission_energy_multiplier = 1.6
	elif state == 1:
		mat_bulb_glow.albedo_color = Color(0.74, 0.58, 0.36)
		mat_bulb_glow.emission_enabled = true
		mat_bulb_glow.emission = Color(0.92, 0.62, 0.28)
		mat_bulb_glow.emission_energy_multiplier = 0.45
	else:
		mat_bulb_glow.albedo_color = Color(0.24, 0.24, 0.22)
		mat_bulb_glow.emission_enabled = false
		mat_bulb_glow.emission_energy_multiplier = 0.0


func apply_blackout_flicker_mult(mult: float) -> void:
	if mat_bulb_glow == null:
		return
	var k: float = maxf(0.0, mult)
	var em_e: float = 1.6 * k
	mat_bulb_glow.emission_enabled = (em_e > 0.02)
	mat_bulb_glow.emission_energy_multiplier = em_e
	if mat_bulb_glow.emission_enabled:
		mat_bulb_glow.albedo_color = Color(0.24, 0.24, 0.22).lerp(Color(1.0, 0.92, 0.72), clampf(k, 0.0, 1.0))
		mat_bulb_glow.emission = Color(0.92, 0.62, 0.28).lerp(Color(0.96, 0.78, 0.46), clampf(k, 0.0, 1.0))
	else:
		mat_bulb_glow.albedo_color = Color(0.24, 0.24, 0.22)


func _make_group(p_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = p_name
	self.add_child(n)
	return n


func _make_mat(col: Color, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _add_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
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


func _add_col_box(parent: StaticBody3D, sz: Vector3, mat: Material, pos: Vector3) -> void:
	_add_box(parent, sz, mat, pos)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	parent.add_child(cs)
