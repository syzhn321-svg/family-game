@tool
class_name HouseEnvironment
extends Node3D

## Procedural Builder for Escape Mode:
## - House Structure Fixes (Ceilings, hipped roof, parquet/tile floors, plaster walls, back door, room lights)
## - Surrounding 1.5m Brick Wall (10m setback on all sides) with Front Main Gate and Back Main Gate
## - 100-Meter Path leading from the Main Road into the Front Gate
## - Main Road (asphalt highway at Z = -126m) with road markings, guardrails, and streetlights
## - Ground plane and tropical roadside foliage

const TEXTURE_DIR := "res://assets/textures/house/"
const FLOOR_TILE_1FT_SCALE: float = 1.0 / (4.0 * 0.3048) # 4x4 grid of exact 1-ft (0.3048 m) tiles
const HOUSE_DECORATIONS_SCRIPT := preload("res://scripts/house_decorations.gd")
const CELLAR_DOOR_SCRIPT := preload("res://scripts/cellar_door.gd")
const ATTIC_ESCAPE_HATCH_SCRIPT := preload("res://scripts/attic_escape_hatch.gd")
const UNDER_STAIR_SAFE_SCRIPT := preload("res://scripts/under_stair_safe.gd")
const UV_SAFE_CLUES_SCRIPT := preload("res://scripts/uv_safe_clues.gd")
const UNDER_STAIR_SUPPLY_CASE_SCRIPT := preload("res://scripts/under_stair_supply_case.gd")
const BARN_DORPER_SHEEP_SCRIPT := preload("res://scripts/barn_dorper_sheep.gd")
const PSX_WORLD_DRESSING_SCRIPT := preload("res://scripts/psx_world_dressing.gd")
const LORE_NOTE_PROP_SCRIPT := preload("res://scripts/lore_note_prop.gd")
const HANGING_CABINET_DOORS_SCRIPT := preload("res://scripts/hanging_cabinet_doors.gd")
const ATTIC_FURNISHINGS_SCRIPT := preload("res://scripts/attic_furnishings.gd")
const HOUSE_DOOR_SCRIPT := preload("res://scripts/house_door.gd")
const TUNNEL_HATCH_SCRIPT := preload("res://scripts/tunnel_hatch.gd")
const COMPOUND_GATE_SCRIPT := preload("res://scripts/compound_gate.gd")
const GARAGE_CAR_SCRIPT := preload("res://scripts/garage_car.gd")
const HIDING_SPOT_SCRIPT := preload("res://scripts/hiding_spot.gd")
const SEARCHABLE_CONTAINER_SCRIPT := preload("res://scripts/searchable_container.gd")
const STONE_WELL_SCRIPT := preload("res://scripts/stone_well.gd")
const EXTERIOR_SIDE_YARDS_SCRIPT := preload("res://scripts/exterior_side_yards.gd")
const HOUSE_INTERIOR_FURNISHINGS_SCRIPT := preload("res://scripts/house_interior_furnishings.gd")
const HORROR_AMBIENCE_SCRIPT := preload("res://scripts/horror_ambience_controller.gd")

static var _texture_cache: Dictionary = {}

# Preloaded Textures
var tex_brick: Texture2D
var tex_road: Texture2D
var tex_gravel: Texture2D
var tex_wood: Texture2D
var tex_tiles: Texture2D
var tex_wall: Texture2D
var tex_roof: Texture2D
var tex_grass: Texture2D
var tex_cellar_wall: Texture2D
var tex_cellar_floor: Texture2D

# Materials
var mat_brick: StandardMaterial3D
var mat_brick_coping: StandardMaterial3D
var mat_road: StandardMaterial3D
var mat_gravel: StandardMaterial3D
var mat_wood: StandardMaterial3D
var mat_tiles: StandardMaterial3D
var mat_tile_living: StandardMaterial3D
var mat_tile_parlor: StandardMaterial3D
var mat_tile_dining: StandardMaterial3D
var mat_tile_kitchen: StandardMaterial3D
var mat_tile_bedroom_warm: StandardMaterial3D
var mat_tile_bedroom_cool: StandardMaterial3D
var mat_tile_bathroom: StandardMaterial3D
var mat_wall: StandardMaterial3D
var _living_rug_mat: StandardMaterial3D = null
var _living_rug_orig_color: Color = Color(1.0, 1.0, 1.0)
var mat_roof: StandardMaterial3D
var mat_roof_soffit: StandardMaterial3D
var mat_roof_ridge: StandardMaterial3D
var mat_grass: StandardMaterial3D
var mat_metal_dark: StandardMaterial3D
var mat_wood_trim: StandardMaterial3D
var mat_concrete: StandardMaterial3D
var mat_cellar_wall: StandardMaterial3D
var mat_cellar_floor: StandardMaterial3D
var mat_shack_cement: StandardMaterial3D
var mat_shack_cement_floor: StandardMaterial3D
var mat_shack_grille_rusty: StandardMaterial3D
var mat_shack_shelf_wood: StandardMaterial3D
var mat_lamp_glow: StandardMaterial3D
var mat_lamp_indoor_s1: StandardMaterial3D
var mat_lamp_indoor_s2: StandardMaterial3D
var mat_lamp_porch: StandardMaterial3D
var mat_door_wood_int: StandardMaterial3D
var mat_door_wood_ext: StandardMaterial3D
var mat_door_trim: StandardMaterial3D
var mat_door_brass: StandardMaterial3D
var mat_door_grille: StandardMaterial3D
var mat_door_grille_white: StandardMaterial3D
var mat_door_alu: StandardMaterial3D
var mat_door_glass: StandardMaterial3D
var mat_door_glass_tinted: StandardMaterial3D
var mat_door_flower_glass: StandardMaterial3D
var mat_door_green_int: StandardMaterial3D
var mat_door_green_int_trim: StandardMaterial3D
var mat_door_green_ext: StandardMaterial3D
var mat_door_green_ext_trim: StandardMaterial3D
var mat_door_cream: StandardMaterial3D
var mat_door_cream_trim: StandardMaterial3D
var mat_door_white: StandardMaterial3D
var mat_door_white_trim: StandardMaterial3D
var mat_door_pvc_blue: StandardMaterial3D
var mat_door_pvc_blue_trim: StandardMaterial3D
var mat_door_chrome: StandardMaterial3D
var mat_door_fold_brown: StandardMaterial3D
var mat_door_fold_brown_seam: StandardMaterial3D
var mat_door_fold_cream: StandardMaterial3D
var mat_door_fold_cream_seam: StandardMaterial3D
var mat_door_bifold_white_frame: StandardMaterial3D
var mat_door_bifold_white_panel: StandardMaterial3D
var mat_door_curtain_blue: StandardMaterial3D
var roadside_streetlights: Array = []
var _wall_occluder_verts: PackedVector3Array = PackedVector3Array()
var _wall_occluder_indices: PackedInt32Array = PackedInt32Array()

# Compound Boundary Coordinates (Calculated with 10m setback from house)
# House AABB: X [-7.98, 40.11], Z [-15.72, 23.55], Center (16.07, 3.91)
const WALL_FRONT_Z: float = -26.0
const WALL_BACK_Z: float  =  34.0
const WALL_LEFT_X: float  = -18.0
const WALL_RIGHT_X: float =  50.0
const WALL_HEIGHT: float  =   1.5
const WALL_THICK: float   =   0.30

# Road & Path Coordinates
# 100 meters path from Road to Front Gate
const ROAD_Z: float = -126.0   # WALL_FRONT_Z (-26.0) - 100.0m = -126.0m
const ROAD_WIDTH: float = 8.0
const PATH_WIDTH: float = 5.6
const GATE_CENTER_X: float = 16.0
const FRONT_GATE_WIDTH: float = 6.0
const BACK_GATE_WIDTH: float = 5.0


func _init() -> void:
	name = "HouseEnvironment"
	_load_textures_and_materials()


func build(main_node: Node3D) -> void:
	var home_node: Node3D = main_node if main_node.name == "home" else main_node.get_node_or_null("home")
	if home_node:
		_fix_house_structure(home_node)
	_build_ground(main_node)
	_build_basement_cellar(main_node)
	_build_attic_and_stairs(main_node)
	_build_occlusion_cullers(main_node)
	_build_house_doors(main_node)
	_build_garage_back_shack(main_node)
	_build_underground_tunnel(main_node)
	roadside_streetlights.clear()
	_build_perimeter_brick_walls(main_node)
	_build_path_and_road(main_node)
	var front_gate := main_node.get_node_or_null("FrontMainGate")
	if front_gate and front_gate.has_method("set_streetlights"):
		front_gate.set_streetlights(roadside_streetlights)
	_build_foliage(main_node)
	_setup_mood_lighting(main_node)
	# Build interior decorations and exterior structures if not already instanced in scene
	if main_node.get_node_or_null("HouseFurniture") == null and main_node.get_node_or_null("DecorationsRoot") == null:
		var dec = HOUSE_DECORATIONS_SCRIPT.new()
		dec.build(main_node, home_node)
	_build_raised_animal_barn(main_node)
	var side_yards = EXTERIOR_SIDE_YARDS_SCRIPT.new()
	side_yards.build(main_node, self)
	if main_node.get_node_or_null("GarageCar") == null:
		var car := GARAGE_CAR_SCRIPT.new()
		car.name = "GarageCar"
		car.position = Vector3(42.35, 0.015, -9.35)
		main_node.add_child(car)
		car.setup()
	_attach_slice3_interactables(main_node)
	if not Engine.is_editor_hint() or main_node.get_node_or_null("InteriorMazeFurnishings") == null:
		var interior_furn := HOUSE_INTERIOR_FURNISHINGS_SCRIPT.new()
		interior_furn.build(main_node)
		interior_furn.free()
	var old_dressing := main_node.get_node_or_null("PsxWorldDressing")
	if old_dressing:
		main_node.remove_child(old_dressing)
		old_dressing.queue_free()
	if not Engine.is_editor_hint():
		var dressing := PSX_WORLD_DRESSING_SCRIPT.new()
		dressing.name = "PsxWorldDressing"
		main_node.add_child(dressing)
		dressing.build(main_node)
	_tune_furniture_lights(main_node)
	if not Engine.is_editor_hint():
		for batch_root_name in [
			"InteriorMazeFurnishings",
			"HouseAttic",
			"RaisedAnimalBarn",
			"BasementCellar",
			"GarageBackShack",
			"UndergroundTunnel",
			"TropicalFoliage",
			"HouseFurniture",
			"HouseDoors",
			"DecorationsRoot",
		]:
			var b_root := main_node.get_node_or_null(batch_root_name) as Node3D
			if b_root:
				var skip_b: Array = []
				if batch_root_name in ["HouseFurniture", "DecorationsRoot"]:
					_ensure_living_rug_mat()
					var rug_mi := b_root.get_node_or_null("Room6_LivingRoom/LivingRoomRug/Mesh")
					if rug_mi:
						skip_b.append(rug_mi)
				_batch_static_meshes(b_root, 16.0, skip_b)
		var ext_yards := main_node.get_node_or_null("ExteriorSideYards") as Node3D
		if ext_yards:
			_batch_static_meshes(ext_yards, 80.0)
		var psx_static := main_node.get_node_or_null("PsxWorldDressing/PsxStaticDressing") as Node3D
		if psx_static:
			_batch_static_meshes(psx_static, 32.0)
		_batch_rigid_interactable_submeshes(main_node)


func _attach_slice3_interactables(main_node: Node3D) -> void:
	if not Engine.is_editor_hint():
		var furn_root := main_node.get_node_or_null("HouseFurniture")
		if furn_root == null:
			furn_root = main_node.get_node_or_null("DecorationsRoot")
		if furn_root != null:
			# 1. Wardrobe Hiding Spots (5)
			var wardrobe_specs: Array[Dictionary] = [
				{"path": "Room1_MasterBedroom/Wardrobe", "front_sign": 1.0},
				{"path": "Room3_FloorMattressBedroom/Wardrobe", "front_sign": 1.0},
				{"path": "Room5_11_BedroomSuite/SuiteWardrobe", "front_sign": 1.0},
				{"path": "Room12_Bedroom/Wardrobe_12", "front_sign": -1.0},
				{"path": "Room15_Bedroom/Wardrobe_15", "front_sign": -1.0},
			]
			for w_spec: Dictionary in wardrobe_specs:
				var prop := furn_root.get_node_or_null(str(w_spec["path"])) as Node3D
				if prop and prop.get_node_or_null("HidingSpot") == null:
					var hs := HIDING_SPOT_SCRIPT.new()
					hs.name = "HidingSpot"
					prop.add_child(hs)
					hs.setup(HIDING_SPOT_SCRIPT.SpotKind.WARDROBE, "Wardrobe", Vector3(1.5, 2.2, 1.5), Vector3(0.0, 1.1, 0.0), float(w_spec["front_sign"]))

			# 2. Under-Bed Hiding Spots (4 raised frame beds)
			var bed_specs: Array[Dictionary] = [
				{"path": "Room1_MasterBedroom/MasterBed_King", "size": Vector3(2.2, 0.72, 2.35)},
				{"path": "Room5_11_BedroomSuite/Bed_Queen_WindowSide", "size": Vector3(1.8, 0.72, 2.2)},
				{"path": "Room13_GapBed/QueenBed_GapFill", "size": Vector3(1.85, 0.72, 2.25)},
				{"path": "Room15_Bedroom/KingBed_15", "size": Vector3(2.2, 0.72, 2.35)},
			]
			for b_spec: Dictionary in bed_specs:
				var prop := furn_root.get_node_or_null(str(b_spec["path"])) as Node3D
				if prop and prop.get_node_or_null("HidingSpot") == null:
					var hs := HIDING_SPOT_SCRIPT.new()
					hs.name = "HidingSpot"
					prop.add_child(hs)
					hs.setup(HIDING_SPOT_SCRIPT.SpotKind.UNDER_BED, "Bed", b_spec["size"] as Vector3, Vector3(0.0, 0.36, 0.0))

			# 3. Searchable Containers (12 HouseFurniture physical openable drawers, cabinets, and fridge)
			var container_specs: Array[Dictionary] = [
				{
					"path": "Room1_MasterBedroom/Nightstand_Left",
					"id": "rm1_nightstand_l",
					"label": "Nightstand Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(0.0, 0.0, 1.0),
					"is_large": false,
					"style": "pedestal",
					"fallback_size": Vector3(0.48, 0.55, 0.45),
				},
				{
					"path": "Room1_MasterBedroom/Nightstand_Right",
					"id": "rm1_nightstand_r",
					"label": "Nightstand Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(-1.0, 0.0, 0.0),
					"is_large": false,
					"style": "pedestal",
					"fallback_size": Vector3(0.48, 0.55, 0.45),
				},
				{
					"path": "Room1_MasterBedroom/VanityTable",
					"id": "rm1_vanity",
					"label": "Vanity Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(0.0, 0.0, 1.0),
					"is_large": false,
					"style": "desk",
					"bay_width": 0.58,
					"fallback_size": Vector3(1.10, 0.72, 0.48),
				},
				{
					"path": "Room5_11_BedroomSuite/StudyDesk",
					"id": "rm5_desk",
					"label": "Study Desk Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(0.0, 0.0, 1.0),
					"is_large": false,
					"style": "desk",
					"bay_width": 0.68,
					"fallback_size": Vector3(1.30, 0.75, 0.65),
				},
				{
					"path": "Room10_DiningRoom/CenterWallTabletop",
					"id": "rm10_sideboard",
					"label": "Sideboard Cabinet",
					"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
					"front_dir": Vector3(1.0, 0.0, 0.0),
					"is_large": true,
					"bay_width": 1.40,
					"bay_height": 0.76,
					"fallback_size": Vector3(0.80, 0.90, 2.20),
				},
				{
					"path": "Room12_Bedroom/StudyDesk",
					"id": "rm12_desk",
					"label": "Study Desk Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(0.0, 0.0, 1.0),
					"is_large": false,
					"style": "desk",
					"bay_width": 0.68,
					"fallback_size": Vector3(1.30, 0.75, 0.65),
				},
				{
					"path": "Room15_Bedroom/Nightstand_15_Left",
					"id": "rm15_nightstand_l",
					"label": "Nightstand Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(0.0, 0.0, 1.0),
					"is_large": false,
					"style": "pedestal",
					"fallback_size": Vector3(0.48, 0.55, 0.45),
				},
				{
					"path": "Room15_Bedroom/Nightstand_15_Right",
					"id": "rm15_nightstand_r",
					"label": "Nightstand Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(0.0, 0.0, 1.0),
					"is_large": false,
					"style": "pedestal",
					"fallback_size": Vector3(0.48, 0.55, 0.45),
				},
				{
					"path": "Room16_Kitchen/KitchenCounter_Main",
					"id": "rm16_kitchen",
					"label": "Kitchen Cabinet",
					"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
					"front_dir": Vector3(-1.0, 0.0, 0.0),
					"is_large": true,
					"bay_width": 1.05,
					"bay_height": 0.76,
					"bay_right_offset": 0.0,
					"fallback_size": Vector3(0.80, 0.90, 5.0),
				},
				{
					"path": "Room16_Kitchen/KitchenCupboards",
					"id": "rm16_cupboards",
					"label": "Overhead Cupboard",
					"kind": SearchableContainer.ContainerKind.DOUBLE_CABINET,
					"front_dir": Vector3(-1.0, 0.0, 0.0),
					"is_large": true,
					"bay_width": 1.10,
					"bay_height": 0.60,
					"bay_right_offset": 0.0,
					"fallback_size": Vector3(0.50, 0.70, 5.0),
				},
				{
					"path": "Room16_Kitchen/Refrigerator",
					"id": "rm16_fridge",
					"label": "Refrigerator",
					"kind": SearchableContainer.ContainerKind.FRIDGE,
					"front_dir": Vector3(1.0, 0.0, 0.0),
					"is_large": true,
					"fallback_size": Vector3(0.85, 1.85, 0.85),
				},
				{
					"path": "Exterior_RoofedGarage/GarageWorkbench",
					"id": "garage_workbench",
					"label": "Garage Workbench Drawer",
					"kind": SearchableContainer.ContainerKind.DRAWER,
					"front_dir": Vector3(-1.0, 0.0, 0.0),
					"is_large": false,
					"style": "workbench",
					"bay_width": 0.95,
					"fallback_size": Vector3(0.70, 0.90, 2.20),
				},
			]
			for c_spec: Dictionary in container_specs:
				var prop := furn_root.get_node_or_null(str(c_spec["path"])) as Node3D
				if prop and prop.get_node_or_null("SearchableContainer") == null:
					var sc := SEARCHABLE_CONTAINER_SCRIPT.new()
					sc.name = "SearchableContainer"
					prop.add_child(sc)
					var cfg := c_spec.duplicate()
					cfg["replace_parent_mesh"] = true
					sc.setup_container(cfg)

	# 4. Traditional Stone Well Bucket Crank (1)
	if main_node.get_node_or_null("StoneWellCrank") == null:
		var well_crank := STONE_WELL_SCRIPT.new()
		well_crank.name = "StoneWellCrank"
		well_crank.position = Vector3(-8.0, 0.0, 28.5)
		main_node.add_child(well_crank)
		well_crank.setup()


func _load_textures_and_materials() -> void:
	tex_brick  = _get_horror_texture("brick_perimeter.png")
	if tex_brick == null:
		tex_brick = _get_texture("brick_wall.png")
	tex_road   = _get_texture("asphalt_road.png")
	tex_gravel = _get_texture("path_gravel.png")
	tex_wood   = _get_texture("floor_wood.png")
	tex_tiles  = _get_texture("floor_tiles.png")
	tex_wall   = _get_horror_texture("wall_s0.png")
	if tex_wall == null:
		tex_wall = _get_texture("wall_plaster.png")
	tex_roof   = _get_texture("roof_tiles.png")
	tex_grass  = _get_texture("grass_ground.png")
	tex_cellar_wall  = _get_texture("cellar_concrete_mold.png")
	tex_cellar_floor = _get_texture("cellar_floor_tiles_blood.png")

	mat_brick = StandardMaterial3D.new()
	mat_brick.albedo_texture = tex_brick
	mat_brick.uv1_triplanar = true
	mat_brick.uv1_world_triplanar = true
	mat_brick.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat_brick.roughness = 0.92
	mat_brick.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	mat_brick_coping = StandardMaterial3D.new()
	mat_brick_coping.albedo_color = Color(0.82, 0.80, 0.76)
	mat_brick_coping.roughness = 0.85

	mat_road = StandardMaterial3D.new()
	mat_road.albedo_texture = tex_road
	mat_road.uv1_scale = Vector3(25.0, 1.0, 1.0)
	mat_road.roughness = 0.88

	mat_gravel = StandardMaterial3D.new()
	mat_gravel.albedo_texture = tex_gravel
	mat_gravel.uv1_scale = Vector3(2.0, 10.0, 2.0)
	mat_gravel.roughness = 0.95

	mat_wood = StandardMaterial3D.new()
	mat_wood.albedo_texture = tex_wood
	mat_wood.uv1_scale = Vector3(2.5, 2.5, 2.5)
	mat_wood.roughness = 0.82

	mat_tiles = StandardMaterial3D.new()
	mat_tiles.albedo_texture = tex_tiles
	mat_tiles.uv1_scale = Vector3(2.0, 2.0, 2.0)
	mat_tiles.roughness = 0.65

	mat_tile_living = _make_floor_tile_mat("floor_tile_living.png", 0.42)
	mat_tile_parlor = _make_floor_tile_mat("floor_tile_parlor.png", 0.50)
	mat_tile_dining = _make_floor_tile_mat("floor_tile_dining.png", 0.48)
	mat_tile_kitchen = _make_floor_tile_mat("floor_tile_kitchen.png", 0.60)
	mat_tile_bedroom_warm = _make_floor_tile_mat("floor_tile_bedroom_warm.png", 0.52)
	mat_tile_bedroom_cool = _make_floor_tile_mat("floor_tile_bedroom_cool.png", 0.54)
	mat_tile_bathroom = _make_floor_tile_mat("floor_tile_bathroom.png", 0.58)

	mat_wall = StandardMaterial3D.new()
	mat_wall.albedo_texture = tex_wall
	mat_wall.uv1_triplanar = true
	mat_wall.uv1_world_triplanar = true
	mat_wall.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat_wall.roughness = 0.88
	mat_wall.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	var tex_clay_roof := _get_texture("roof_clay_tiles.jpg")
	if tex_clay_roof == null:
		tex_clay_roof = tex_roof
	mat_roof = StandardMaterial3D.new()
	mat_roof.albedo_texture = tex_clay_roof
	mat_roof.albedo_color = Color(0.84, 0.78, 0.74)
	mat_roof.uv1_scale = Vector3.ONE
	mat_roof.roughness = 0.90
	mat_roof.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	mat_roof_soffit = StandardMaterial3D.new()
	mat_roof_soffit.albedo_texture = _get_texture("roof_soffit.jpg")
	mat_roof_soffit.albedo_color = Color(0.75, 0.70, 0.64)
	mat_roof_soffit.roughness = 0.92
	mat_roof_soffit.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	mat_roof_ridge = StandardMaterial3D.new()
	mat_roof_ridge.albedo_color = Color(0.36, 0.20, 0.14)
	mat_roof_ridge.roughness = 0.88

	mat_grass = StandardMaterial3D.new()
	mat_grass.albedo_texture = tex_grass
	mat_grass.uv1_scale = Vector3(18.0, 18.0, 18.0)
	mat_grass.roughness = 0.96

	mat_metal_dark = StandardMaterial3D.new()
	mat_metal_dark.albedo_color = Color(0.12, 0.13, 0.14)
	mat_metal_dark.metallic = 0.6
	mat_metal_dark.roughness = 0.45

	mat_wood_trim = StandardMaterial3D.new()
	mat_wood_trim.albedo_color = Color(0.24, 0.16, 0.10)
	mat_wood_trim.roughness = 0.75

	mat_concrete = StandardMaterial3D.new()
	mat_concrete.albedo_color = Color(0.68, 0.66, 0.62)
	mat_concrete.roughness = 0.90

	mat_cellar_wall = StandardMaterial3D.new()
	mat_cellar_wall.albedo_texture = tex_cellar_wall
	mat_cellar_wall.uv1_triplanar = true
	mat_cellar_wall.uv1_world_triplanar = true
	mat_cellar_wall.uv1_scale = Vector3(0.32, 0.32, 0.32)
	mat_cellar_wall.roughness = 0.94

	mat_cellar_floor = StandardMaterial3D.new()
	mat_cellar_floor.albedo_texture = tex_cellar_floor
	mat_cellar_floor.uv1_triplanar = true
	mat_cellar_floor.uv1_world_triplanar = true
	mat_cellar_floor.uv1_scale = Vector3(0.34, 0.34, 0.34)
	mat_cellar_floor.roughness = 0.62

	var tex_shack_cement := _get_horror_texture("stone_concrete.png")
	if tex_shack_cement == null:
		tex_shack_cement = _get_texture("shack_raw_cement.png")
	mat_shack_cement = StandardMaterial3D.new()
	mat_shack_cement.albedo_texture = tex_shack_cement
	mat_shack_cement.albedo_color = Color(0.92, 0.93, 0.94)
	mat_shack_cement.uv1_triplanar = true
	mat_shack_cement.uv1_world_triplanar = true
	mat_shack_cement.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat_shack_cement.roughness = 0.93
	mat_shack_cement.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	mat_shack_cement_floor = StandardMaterial3D.new()
	mat_shack_cement_floor.albedo_texture = tex_shack_cement
	mat_shack_cement_floor.albedo_color = Color(0.78, 0.79, 0.80)
	mat_shack_cement_floor.uv1_triplanar = true
	mat_shack_cement_floor.uv1_world_triplanar = true
	mat_shack_cement_floor.uv1_scale = Vector3(0.55, 0.55, 0.55)
	mat_shack_cement_floor.roughness = 0.88
	mat_shack_cement_floor.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	mat_shack_grille_rusty = StandardMaterial3D.new()
	mat_shack_grille_rusty.albedo_texture = _get_texture("shack_rusty_white_grille.png")
	mat_shack_grille_rusty.uv1_triplanar = true
	mat_shack_grille_rusty.uv1_world_triplanar = true
	mat_shack_grille_rusty.uv1_scale = Vector3(1.4, 1.4, 1.4)
	mat_shack_grille_rusty.roughness = 0.68
	mat_shack_grille_rusty.metallic = 0.42
	mat_shack_grille_rusty.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	mat_shack_shelf_wood = StandardMaterial3D.new()
	mat_shack_shelf_wood.albedo_texture = tex_wood
	mat_shack_shelf_wood.albedo_color = Color(0.56, 0.44, 0.31)
	mat_shack_shelf_wood.roughness = 0.84

	mat_lamp_glow = StandardMaterial3D.new()
	mat_lamp_glow.albedo_color = Color(1.0, 0.92, 0.75)
	mat_lamp_glow.emission_enabled = true
	mat_lamp_glow.emission = Color(1.0, 0.92, 0.75)
	mat_lamp_glow.emission_energy_multiplier = 2.5

	mat_lamp_indoor_s1 = mat_lamp_glow.duplicate() as StandardMaterial3D
	mat_lamp_indoor_s2 = mat_lamp_glow.duplicate() as StandardMaterial3D
	mat_lamp_porch = mat_lamp_glow.duplicate() as StandardMaterial3D

	mat_door_wood_int = StandardMaterial3D.new()
	mat_door_wood_int.albedo_texture = tex_wood
	mat_door_wood_int.albedo_color = Color(0.58, 0.42, 0.28)
	mat_door_wood_int.roughness = 0.72

	mat_door_wood_ext = StandardMaterial3D.new()
	mat_door_wood_ext.albedo_texture = tex_wood
	mat_door_wood_ext.albedo_color = Color(0.42, 0.28, 0.18)
	mat_door_wood_ext.roughness = 0.68

	mat_door_trim = StandardMaterial3D.new()
	mat_door_trim.albedo_color = Color(0.20, 0.12, 0.07)
	mat_door_trim.roughness = 0.76

	mat_door_brass = StandardMaterial3D.new()
	mat_door_brass.albedo_color = Color(0.76, 0.60, 0.28)
	mat_door_brass.metallic = 0.85
	mat_door_brass.roughness = 0.30

	mat_door_grille = StandardMaterial3D.new()
	mat_door_grille.albedo_color = Color(0.11, 0.12, 0.13)
	mat_door_grille.metallic = 0.72
	mat_door_grille.roughness = 0.42

	mat_door_grille_white = StandardMaterial3D.new()
	mat_door_grille_white.albedo_color = Color(0.90, 0.91, 0.89)
	mat_door_grille_white.metallic = 0.18
	mat_door_grille_white.roughness = 0.48

	mat_door_alu = StandardMaterial3D.new()
	mat_door_alu.albedo_color = Color(0.76, 0.78, 0.81)
	mat_door_alu.metallic = 0.78
	mat_door_alu.roughness = 0.28

	mat_door_glass = StandardMaterial3D.new()
	mat_door_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_door_glass.albedo_color = Color(0.62, 0.68, 0.72, 0.28)
	mat_door_glass.roughness = 0.24
	mat_door_glass.metallic = 0.15
	mat_door_glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat_door_glass_tinted = StandardMaterial3D.new()
	mat_door_glass_tinted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_door_glass_tinted.albedo_color = Color(0.05, 0.06, 0.07, 0.74)
	mat_door_glass_tinted.roughness = 0.16
	mat_door_glass_tinted.metallic = 0.22
	mat_door_glass_tinted.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat_door_flower_glass = StandardMaterial3D.new()
	mat_door_flower_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_door_flower_glass.albedo_texture = _get_flower_glass_texture()
	mat_door_flower_glass.albedo_color = Color(0.96, 0.99, 1.0, 1.0)
	mat_door_flower_glass.uv1_scale = Vector3(2.0, 2.0, 1.0)
	mat_door_flower_glass.roughness = 0.30
	mat_door_flower_glass.metallic = 0.08
	mat_door_flower_glass.cull_mode = BaseMaterial3D.CULL_DISABLED

	mat_door_green_int = StandardMaterial3D.new()
	mat_door_green_int.albedo_color = Color(0.28, 0.45, 0.31)
	mat_door_green_int.roughness = 0.60

	mat_door_green_int_trim = StandardMaterial3D.new()
	mat_door_green_int_trim.albedo_color = Color(0.20, 0.34, 0.23)
	mat_door_green_int_trim.roughness = 0.64

	mat_door_green_ext = StandardMaterial3D.new()
	mat_door_green_ext.albedo_color = Color(0.20, 0.39, 0.25)
	mat_door_green_ext.roughness = 0.58

	mat_door_green_ext_trim = StandardMaterial3D.new()
	mat_door_green_ext_trim.albedo_color = Color(0.14, 0.29, 0.18)
	mat_door_green_ext_trim.roughness = 0.62

	mat_door_cream = StandardMaterial3D.new()
	mat_door_cream.albedo_color = Color(0.91, 0.87, 0.76)
	mat_door_cream.roughness = 0.54

	mat_door_cream_trim = StandardMaterial3D.new()
	mat_door_cream_trim.albedo_color = Color(0.80, 0.75, 0.64)
	mat_door_cream_trim.roughness = 0.58

	mat_door_white = StandardMaterial3D.new()
	mat_door_white.albedo_color = Color(0.91, 0.92, 0.90)
	mat_door_white.roughness = 0.54

	mat_door_white_trim = StandardMaterial3D.new()
	mat_door_white_trim.albedo_color = Color(0.82, 0.84, 0.82)
	mat_door_white_trim.roughness = 0.58

	mat_door_pvc_blue = StandardMaterial3D.new()
	mat_door_pvc_blue.albedo_color = Color(0.24, 0.49, 0.74)
	mat_door_pvc_blue.roughness = 0.34

	mat_door_pvc_blue_trim = StandardMaterial3D.new()
	mat_door_pvc_blue_trim.albedo_color = Color(0.18, 0.38, 0.60)
	mat_door_pvc_blue_trim.roughness = 0.38

	mat_door_chrome = StandardMaterial3D.new()
	mat_door_chrome.albedo_color = Color(0.84, 0.87, 0.90)
	mat_door_chrome.metallic = 0.85
	mat_door_chrome.roughness = 0.25

	mat_door_fold_brown = StandardMaterial3D.new()
	mat_door_fold_brown.albedo_color = Color(0.24, 0.14, 0.09)
	mat_door_fold_brown.roughness = 0.42

	mat_door_fold_brown_seam = StandardMaterial3D.new()
	mat_door_fold_brown_seam.albedo_color = Color(0.14, 0.08, 0.05)
	mat_door_fold_brown_seam.roughness = 0.50

	mat_door_fold_cream = StandardMaterial3D.new()
	mat_door_fold_cream.albedo_color = Color(0.86, 0.82, 0.73)
	mat_door_fold_cream.roughness = 0.44

	mat_door_fold_cream_seam = StandardMaterial3D.new()
	mat_door_fold_cream_seam.albedo_color = Color(0.68, 0.63, 0.54)
	mat_door_fold_cream_seam.roughness = 0.50

	mat_door_bifold_white_frame = StandardMaterial3D.new()
	mat_door_bifold_white_frame.albedo_color = Color(0.93, 0.94, 0.94)
	mat_door_bifold_white_frame.metallic = 0.16
	mat_door_bifold_white_frame.roughness = 0.36

	mat_door_bifold_white_panel = StandardMaterial3D.new()
	mat_door_bifold_white_panel.albedo_color = Color(0.89, 0.91, 0.92)
	mat_door_bifold_white_panel.roughness = 0.44

	mat_door_curtain_blue = StandardMaterial3D.new()
	mat_door_curtain_blue.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_door_curtain_blue.albedo_color = Color(0.18, 0.52, 0.86, 0.82)
	mat_door_curtain_blue.roughness = 0.24
	mat_door_curtain_blue.cull_mode = BaseMaterial3D.CULL_DISABLED


func _get_texture(filename: String) -> Texture2D:
	if _texture_cache.has(filename):
		return _texture_cache[filename]
	var tex: Texture2D = null
	var path := TEXTURE_DIR + filename
	var global_path := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(global_path):
		var img := Image.load_from_file(global_path)
		if img != null and not img.is_empty():
			if not img.has_mipmaps():
				img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
	if not tex and ResourceLoader.exists(path):
		tex = load(path)
	if tex:
		_texture_cache[filename] = tex
	return tex


func _make_floor_tile_mat(filename: String, roughness_val: float, metallic_val: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _get_texture(filename)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(FLOOR_TILE_1FT_SCALE, FLOOR_TILE_1FT_SCALE, FLOOR_TILE_1FT_SCALE)
	mat.roughness = roughness_val
	mat.metallic = metallic_val
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static func _get_horror_texture(filename: String) -> Texture2D:
	var cache_key := "horror_" + filename
	if _texture_cache.has(cache_key):
		return _texture_cache[cache_key]
	var path := "res://assets/textures/horror/" + filename
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = ResourceLoader.load(path) as Texture2D
	if tex != null:
		_texture_cache[cache_key] = tex
	return tex


func _ensure_decay_textures() -> void:
	if _tex_wall_mold_s1 != null and _tex_wall_mold_s2 != null and _tex_floor_grime_s1 != null and _tex_floor_grime_s2 != null:
		return
	# Load high-frequency CC0 floor grime texture for grit/scuff modulation inside the broad harmonic wash
	var grime_img: Image = null
	var fg_tex := _get_horror_texture("floor_grime.png")
	if fg_tex != null:
		var tmp_img := fg_tex.get_image()
		if tmp_img != null and not tmp_img.is_empty():
			grime_img = tmp_img.duplicate()
			if grime_img.is_compressed():
				grime_img.decompress()
			if grime_img.get_format() != Image.FORMAT_RGBA8:
				grime_img.convert(Image.FORMAT_RGBA8)
	var gw := grime_img.get_width() if grime_img != null else 0
	var gh := grime_img.get_height() if grime_img != null else 0

	# Seamless low-frequency room-scale damp/grime & wall mold/moss filters (periodic harmonics over [0..TAU) -> zero seams & no repeating dots)
	var sz := 256
	var f1 := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var f2 := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var w1 := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var w2 := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v := float(y) / float(sz) * TAU
		for x in range(sz):
			var u := float(x) / float(sz) * TAU
			var n := 0.0
			n += 0.36 * sin(u + 0.6 * cos(v))
			n += 0.28 * cos(v * 2.0 - 0.5 * sin(u))
			n += 0.20 * sin(u * 2.0 + v * 2.0 + 1.1)
			n += 0.16 * cos(u * 3.0 - v * 2.0 - 0.4)
			var w := clampf(0.5 + 0.5 * n, 0.0, 1.0)
			var mask := smoothstep(0.28, 0.85, w)
			var core_f := smoothstep(0.68, 0.94, w)

			var n_w := 0.0
			n_w += 0.34 * cos(u + 0.7 * sin(v + 0.8))
			n_w += 0.28 * sin(v * 2.0 + 0.5 * cos(u + 1.3))
			n_w += 0.22 * cos(u * 2.0 - v * 2.0 + 0.9)
			n_w += 0.16 * sin(u * 3.0 + v * 2.0 - 1.2)

			var n_b := 0.0
			n_b += 0.36 * sin(u * 2.0 + 1.9 + 0.5 * cos(v - 0.7))
			n_b += 0.32 * cos(v * 2.0 - 1.4 - 0.5 * sin(u + 0.6))
			n_b += 0.20 * sin(u * 3.0 - v * 2.0 + 2.3)
			n_b += 0.12 * cos(u + v * 3.0 - 0.8)

			var grit := 0.0
			if grime_img != null and gw > 0 and gh > 0:
				var gx := (x * 4 * gw / sz) % gw
				var gy := (y * 4 * gh / sz) % gh
				var gp := grime_img.get_pixel(gx, gy)
				var lum := gp.r * 0.299 + gp.g * 0.587 + gp.b * 0.114
				grit = clampf((lum - 0.5) * 1.4, -0.35, 0.25)

			var f_raw := clampf(0.5 + 0.5 * n + grit * 0.24, 0.0, 1.0)
			var b_raw := clampf(0.5 + 0.5 * n_b + grit * 0.26, 0.0, 1.0)

			# Floor State 1: broad dusty/damp wash + creeping mold/moss patches + subtle dried-blood traces
			var g1 := clampf(lerpf(0.98, 0.66, mask) + grit * (0.28 + 0.50 * mask), 0.52, 1.0)
			var moss_f1 := smoothstep(0.60, 0.90, f_raw)
			var blood_f1 := smoothstep(0.76, 0.95, b_raw)
			var fc1 := Color(g1, g1 * 0.975, g1 * 0.935, 1.0).lerp(Color(0.42, 0.48, 0.34, 1.0), moss_f1 * 0.72)
			fc1 = fc1.lerp(Color(0.46, 0.22, 0.19, 1.0), blood_f1 * 0.58)
			f1.set_pixel(x, y, fc1)

			# Floor State 2: heavy damp/soot wash + stronger creeping mold/moss + dark oxidized dried-blood pools
			var g2 := clampf(lerpf(0.92, 0.44, mask) + grit * (0.40 + 0.65 * mask), 0.30, 0.96)
			var moss_f2 := smoothstep(0.50, 0.84, f_raw)
			var blood_f2 := smoothstep(0.68, 0.90, b_raw)
			var fc2 := Color(g2, g2 * 0.96, g2 * 0.90, 1.0).lerp(Color(0.24, 0.30, 0.19, 1.0), moss_f2 * 0.82)
			fc2 = fc2.lerp(Color(0.36, 0.14, 0.12, 1.0), blood_f2 * 0.78)
			f2.set_pixel(x, y, fc2)

			# Wall Mold/Moss Filter: keeps original fixed plaster visible, adds localized damp stains & mossy-olive cores
			var w_raw := clampf(0.5 + 0.5 * n_w + grit * 0.22, 0.0, 1.0)
			var damp1 := smoothstep(0.50, 0.82, w_raw)
			var moss1 := smoothstep(0.72, 0.94, w_raw)
			var wc1 := Color(0.99, 0.98, 0.96, 1.0).lerp(Color(0.66, 0.63, 0.57, 1.0), damp1)
			wc1 = wc1.lerp(Color(0.38, 0.43, 0.31, 1.0), moss1)
			w1.set_pixel(x, y, wc1)

			var damp2 := smoothstep(0.38, 0.76, w_raw)
			var moss2 := smoothstep(0.60, 0.88, w_raw)
			var wc2 := Color(0.93, 0.91, 0.88, 1.0).lerp(Color(0.48, 0.45, 0.40, 1.0), damp2)
			wc2 = wc2.lerp(Color(0.22, 0.27, 0.18, 1.0), moss2)
			w2.set_pixel(x, y, wc2)

	_tex_floor_grime_s1 = ImageTexture.create_from_image(f1)
	_tex_floor_grime_s2 = ImageTexture.create_from_image(f2)
	_tex_wall_mold_s1 = ImageTexture.create_from_image(w1)
	_tex_wall_mold_s2 = ImageTexture.create_from_image(w2)


func _ensure_living_rug_mat() -> void:
	if _living_rug_mat != null:
		return
	var host := get_parent()
	if host == null:
		return
	var rug_mesh: MeshInstance3D = host.get_node_or_null("HouseFurniture/Room6_LivingRoom/LivingRoomRug/Mesh") as MeshInstance3D
	if rug_mesh == null:
		rug_mesh = host.get_node_or_null("DecorationsRoot/Room6_LivingRoom/LivingRoomRug/Mesh") as MeshInstance3D
	if rug_mesh == null:
		return
	var src := rug_mesh.material_override as StandardMaterial3D
	if src == null and rug_mesh.mesh != null and rug_mesh.mesh.get_surface_count() > 0:
		src = rug_mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if src == null:
		return
	_living_rug_mat = src.duplicate() as StandardMaterial3D
	_living_rug_orig_color = _living_rug_mat.albedo_color
	rug_mesh.material_override = _living_rug_mat


func apply_decay_visual_state(state: int) -> void:
	var s := clampi(state, 0, 2)
	if s >= 1:
		_ensure_decay_textures()
	_ensure_living_rug_mat()

	var tile_mats: Array = [
		[mat_tile_living, 0.42],
		[mat_tile_parlor, 0.50],
		[mat_tile_dining, 0.48],
		[mat_tile_kitchen, 0.60],
		[mat_tile_bedroom_warm, 0.52],
		[mat_tile_bedroom_cool, 0.54],
		[mat_tile_bathroom, 0.58],
		[mat_tiles, 0.65],
	]

	if s == 0:
		if mat_wall:
			mat_wall.albedo_texture = tex_wall
			mat_wall.albedo_color = Color(1.0, 1.0, 1.0)
			mat_wall.roughness = 0.88
			mat_wall.detail_enabled = false
		for pair in tile_mats:
			var tm := pair[0] as StandardMaterial3D
			if tm:
				tm.albedo_color = Color(1.0, 1.0, 1.0)
				tm.roughness = float(pair[1])
				tm.detail_enabled = false
		if _living_rug_mat:
			_living_rug_mat.albedo_color = _living_rug_orig_color
			_living_rug_mat.detail_enabled = false
		if mat_wood:
			mat_wood.albedo_color = Color(1.0, 1.0, 1.0)
			mat_wood.roughness = 0.82
		if mat_wood_trim:
			mat_wood_trim.albedo_color = Color(0.24, 0.16, 0.10)
			mat_wood_trim.roughness = 0.75
		if mat_concrete:
			mat_concrete.albedo_color = Color(0.68, 0.66, 0.62)
			mat_concrete.roughness = 0.90
	elif s == 1:
		if mat_wall:
			mat_wall.albedo_texture = tex_wall
			mat_wall.albedo_color = Color(0.79, 0.78, 0.75)
			mat_wall.roughness = 0.95
			mat_wall.uv2_triplanar = true
			mat_wall.uv2_world_triplanar = true
			mat_wall.uv2_scale = Vector3(0.12, 0.12, 0.12)
			mat_wall.detail_enabled = (_tex_wall_mold_s1 != null)
			if _tex_wall_mold_s1 != null:
				mat_wall.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				mat_wall.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
				mat_wall.detail_albedo = _tex_wall_mold_s1
		for pair in tile_mats:
			var tm := pair[0] as StandardMaterial3D
			if tm:
				tm.albedo_color = Color(0.72, 0.70, 0.66)
				tm.roughness = minf(float(pair[1]) + 0.22, 0.94)
				tm.uv2_triplanar = true
				tm.uv2_world_triplanar = true
				tm.uv2_scale = Vector3(0.09, 0.09, 0.09)
				tm.detail_enabled = (_tex_floor_grime_s1 != null)
				if _tex_floor_grime_s1 != null:
					tm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
					tm.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
					tm.detail_albedo = _tex_floor_grime_s1
		if _living_rug_mat:
			_living_rug_mat.albedo_color = _living_rug_orig_color * Color(0.68, 0.66, 0.62)
			_living_rug_mat.uv2_triplanar = true
			_living_rug_mat.uv2_world_triplanar = true
			_living_rug_mat.uv2_scale = Vector3(0.09, 0.09, 0.09)
			_living_rug_mat.detail_enabled = (_tex_floor_grime_s1 != null)
			if _tex_floor_grime_s1 != null:
				_living_rug_mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				_living_rug_mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
				_living_rug_mat.detail_albedo = _tex_floor_grime_s1
		if mat_wood:
			mat_wood.albedo_color = Color(0.76, 0.73, 0.69)
			mat_wood.roughness = 0.90
		if mat_wood_trim:
			mat_wood_trim.albedo_color = Color(0.18, 0.13, 0.09)
			mat_wood_trim.roughness = 0.84
		if mat_concrete:
			mat_concrete.albedo_color = Color(0.56, 0.54, 0.50)
			mat_concrete.roughness = 0.95
	else:
		if mat_wall:
			mat_wall.albedo_texture = tex_wall
			mat_wall.albedo_color = Color(0.66, 0.65, 0.61)
			mat_wall.roughness = 0.98
			mat_wall.uv2_triplanar = true
			mat_wall.uv2_world_triplanar = true
			mat_wall.uv2_scale = Vector3(0.12, 0.12, 0.12)
			mat_wall.detail_enabled = (_tex_wall_mold_s2 != null)
			if _tex_wall_mold_s2 != null:
				mat_wall.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				mat_wall.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
				mat_wall.detail_albedo = _tex_wall_mold_s2
		for pair in tile_mats:
			var tm := pair[0] as StandardMaterial3D
			if tm:
				tm.albedo_color = Color(0.55, 0.53, 0.49)
				tm.roughness = minf(float(pair[1]) + 0.32, 0.97)
				tm.uv2_triplanar = true
				tm.uv2_world_triplanar = true
				tm.uv2_scale = Vector3(0.09, 0.09, 0.09)
				tm.detail_enabled = (_tex_floor_grime_s2 != null)
				if _tex_floor_grime_s2 != null:
					tm.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
					tm.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
					tm.detail_albedo = _tex_floor_grime_s2
		if _living_rug_mat:
			_living_rug_mat.albedo_color = _living_rug_orig_color * Color(0.50, 0.48, 0.44)
			_living_rug_mat.uv2_triplanar = true
			_living_rug_mat.uv2_world_triplanar = true
			_living_rug_mat.uv2_scale = Vector3(0.09, 0.09, 0.09)
			_living_rug_mat.detail_enabled = (_tex_floor_grime_s2 != null)
			if _tex_floor_grime_s2 != null:
				_living_rug_mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
				_living_rug_mat.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
				_living_rug_mat.detail_albedo = _tex_floor_grime_s2
		if mat_wood:
			mat_wood.albedo_color = Color(0.58, 0.55, 0.50)
			mat_wood.roughness = 0.95
		if mat_wood_trim:
			mat_wood_trim.albedo_color = Color(0.13, 0.10, 0.07)
			mat_wood_trim.roughness = 0.90
		if mat_concrete:
			mat_concrete.albedo_color = Color(0.44, 0.42, 0.39)
			mat_concrete.roughness = 0.97

	_apply_blackout_lamp_materials(s)


func _apply_blackout_lamp_materials(state: int) -> void:
	if state == 0:
		for m in [mat_lamp_indoor_s1, mat_lamp_indoor_s2, mat_lamp_porch]:
			if m:
				m.albedo_color = Color(1.0, 0.92, 0.75)
				m.roughness = 0.25
				m.emission_enabled = true
				m.emission = Color(1.0, 0.92, 0.75)
				m.emission_energy_multiplier = 2.5
	elif state == 1:
		if mat_lamp_indoor_s1:
			mat_lamp_indoor_s1.albedo_color = Color(0.24, 0.24, 0.22)
			mat_lamp_indoor_s1.roughness = 0.65
			mat_lamp_indoor_s1.emission_enabled = false
			mat_lamp_indoor_s1.emission_energy_multiplier = 0.0
		if mat_lamp_indoor_s2:
			mat_lamp_indoor_s2.albedo_color = Color(0.75, 0.60, 0.38)
			mat_lamp_indoor_s2.roughness = 0.35
			mat_lamp_indoor_s2.emission_enabled = true
			mat_lamp_indoor_s2.emission = Color(0.95, 0.68, 0.32)
			mat_lamp_indoor_s2.emission_energy_multiplier = 0.55
		if mat_lamp_porch:
			mat_lamp_porch.albedo_color = Color(0.85, 0.75, 0.56)
			mat_lamp_porch.roughness = 0.30
			mat_lamp_porch.emission_enabled = true
			mat_lamp_porch.emission = Color(1.0, 0.80, 0.48)
			mat_lamp_porch.emission_energy_multiplier = 1.1
	else:
		for m in [mat_lamp_indoor_s1, mat_lamp_indoor_s2]:
			if m:
				m.albedo_color = Color(0.24, 0.24, 0.22)
				m.roughness = 0.65
				m.emission_enabled = false
				m.emission_energy_multiplier = 0.0
		if mat_lamp_porch:
			mat_lamp_porch.albedo_color = Color(0.68, 0.56, 0.38)
			mat_lamp_porch.roughness = 0.40
			mat_lamp_porch.emission_enabled = true
			mat_lamp_porch.emission = Color(0.95, 0.70, 0.36)
			mat_lamp_porch.emission_energy_multiplier = 0.55
	var host := get_parent()
	if host:
		var attic_furn := host.get_node_or_null("HouseAttic/AtticFurnishings")
		if attic_furn and attic_furn.has_method("apply_blackout_state"):
			attic_furn.call("apply_blackout_state", state)


func apply_blackout_flicker_mult(mult_s1: float, mult_s2: float, mult_porch: float) -> void:
	var pairs := [
		[mat_lamp_indoor_s1, mult_s1],
		[mat_lamp_indoor_s2, mult_s2],
		[mat_lamp_porch, mult_porch],
	]
	for pair in pairs:
		var m := pair[0] as StandardMaterial3D
		var k: float = maxf(0.0, float(pair[1]))
		if m == null:
			continue
		var em_e: float = 2.5 * k
		m.emission_enabled = (em_e > 0.02)
		m.emission_energy_multiplier = em_e
		if m.emission_enabled:
			m.albedo_color = Color(0.24, 0.24, 0.22).lerp(Color(1.0, 0.90, 0.70), clampf(k, 0.0, 1.0))
			m.emission = Color(0.95, 0.68, 0.32).lerp(Color(1.0, 0.92, 0.75), clampf(k, 0.0, 1.0))
			m.roughness = lerpf(0.60, 0.25, clampf(k, 0.0, 1.0))
		else:
			m.albedo_color = Color(0.24, 0.24, 0.22)
			m.roughness = 0.65
	var host := get_parent()
	if host:
		var attic_furn := host.get_node_or_null("HouseAttic/AtticFurnishings")
		if attic_furn and attic_furn.has_method("apply_blackout_flicker_mult"):
			attic_furn.call("apply_blackout_flicker_mult", mult_s2)


func _get_flower_glass_texture() -> Texture2D:
	if _texture_cache.has("flower_glass"):
		return _texture_cache["flower_glass"]
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var centers: Array[Vector2] = [
		Vector2(0.5, 0.5),
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(0.0, 1.0),
		Vector2(1.0, 1.0),
	]
	for y in range(sz):
		var v := (float(y) + 0.5) / float(sz)
		for x in range(sz):
			var u := (float(x) + 0.5) / float(sz)
			var uv := Vector2(u, v)
			# Subtle pebbled/hammered frosted glass grain
			var pebble := 0.5 + 0.5 * sin(u * TAU * 12.0) * cos(v * TAU * 12.0)
			var alpha := 0.40 + 0.08 * pebble
			var shade := 0.80 + 0.06 * pebble

			# Delicate diagonal frosted diamond lattice lines
			var d1 := absf(fposmod(u + v, 0.5) - 0.25)
			var d2 := absf(fposmod(u - v + 2.0, 0.5) - 0.25)
			if minf(d1, d2) < 0.014:
				alpha = maxf(alpha, 0.62)
				shade = maxf(shade, 0.88)

			# Embossed 5-petal Malaysian kaca bunga motif at center & tile corners
			for c: Vector2 in centers:
				var d: Vector2 = uv - c
				var r: float = d.length()
				if r < 0.27:
					var ang := atan2(d.y, d.x)
					var petal_r := 0.15 + 0.085 * cos(5.0 * ang)
					if r <= petal_r:
						var edge := clampf((petal_r - r) / 0.03, 0.0, 1.0)
						alpha = lerpf(alpha, 0.78, edge)
						shade = lerpf(shade, 0.95, edge)
					if r < 0.045:
						alpha = 0.88
						shade = 0.99

			img.set_pixel(x, y, Color(shade * 0.94, shade * 0.98, shade, alpha))
	var tex := ImageTexture.create_from_image(img)
	_texture_cache["flower_glass"] = tex
	return tex


# ==============================================================================
# 1. FIX HOUSE STRUCTURE (Ceilings, Roof, Materials, Back Door, Room Lighting)
# ==============================================================================
func _fix_house_structure(home_node: Node3D) -> void:
	_wall_occluder_verts = PackedVector3Array()
	_wall_occluder_indices = PackedInt32Array()
	var wf := home_node.get_node_or_null("walls and floors")
	if wf:
		for child in wf.get_children():
			if not (child is MeshInstance3D):
				continue
			var mi: MeshInstance3D = child
			if "Plane" in mi.name:
				if mi.name == "Plane_015":
					# Replaced by 4 procedural floor slabs around the interior Basement stairwell
					mi.visible = false
					var p_col := mi.get_node_or_null("StaticBody3D/CollisionShape3D") as CollisionShape3D
					if p_col:
						p_col.disabled = true
				elif mi.name == "Plane_014":
					mi.material_override = mat_tile_living
				elif mi.name in ["Plane_008", "Plane_012", "Plane_013"]:
					mi.material_override = mat_tile_parlor
				elif mi.name == "Plane_019":
					mi.material_override = mat_tile_dining
				elif mi.name == "Plane_020":
					mi.material_override = mat_tile_kitchen
				elif mi.name in ["Plane_002", "Plane_007"]:
					mi.material_override = mat_tile_bedroom_warm
				elif mi.name in ["Plane_004", "Plane_005", "Plane_006", "Plane_010", "Plane_016", "Plane_017"]:
					mi.material_override = mat_tile_bedroom_cool
				elif mi.name in ["Plane_003", "Plane_009", "Plane_011", "Plane_018", "Plane_021"]:
					mi.material_override = mat_tile_bathroom
				else:
					mi.material_override = mat_tile_living
				if mi.name != "Plane_015":
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif "Cube" in mi.name:
				if mi.mesh != null:
					var wall_xf: Transform3D = home_node.transform * (wf as Node3D).transform * mi.transform
					_append_mesh_to_occluder_arrays(mi.mesh, wall_xf)
				if mi.name == "Cube_001":
					# Split giant perimeter shell mesh into 12 local chunks so Mobile renderer's
					# 8-lights-per-mesh limit never drops room lights or flashlights.
					if mi.mesh != null and wf.get_node_or_null("Cube_001_LitChunks") == null:
						_build_cube_lit_chunks(wf, mi)
					mi.material_override = mat_wall
				else:
					mi.material_override = mat_wall

	# Clean up any stale tool-generated nodes on home_node before rebuilding
	for old_h_name in ["back_door", "RoofStructure", "HouseLights"]:
		var old_h := home_node.get_node_or_null(old_h_name)
		if old_h:
			home_node.remove_child(old_h)
			old_h.queue_free()

	# Hide static placeholder door mesh inside home.tscn so interactive HouseDoors replace it cleanly
	var static_door := home_node.get_node_or_null("door")
	if static_door:
		if static_door is Node3D:
			static_door.visible = false
		_disable_all_colliders_recursive(static_door)

	# Note: Interior ceiling/attic floor & stairwell are built in world space by _build_attic_and_stairs().
	# Raise exterior roof shell above world Y = 7.62m (local Y >= 18.9) so the attic inside is hollow.
	var roof_node := Node3D.new()
	roof_node.name = "RoofStructure"
	home_node.add_child(roof_node)

	# Front Car Porch Support Pillars (supports roof overhang over front driveway)
	var porch_pillar_l := _create_box(Vector3(1.2, 12.0, 1.2), mat_concrete, Vector3(26.0, 6.0, -32.0))
	var porch_pillar_r := _create_box(Vector3(1.2, 12.0, 1.2), mat_concrete, Vector3(48.0, 6.0, -32.0))
	roof_node.add_child(porch_pillar_l)
	roof_node.add_child(porch_pillar_r)

	# Hollow 4-beam Exterior Roof Fascia / Eaves Trim (no solid center box blocking the attic!)
	var f_w := 115.0
	var f_d := 95.0
	var f_thick := 4.0
	roof_node.add_child(_create_box(Vector3(f_w, 0.8, f_thick), mat_wood_trim, Vector3(35.7, 12.55, 8.7 - f_d * 0.5 + f_thick * 0.5)))
	roof_node.add_child(_create_box(Vector3(f_w, 0.8, f_thick), mat_wood_trim, Vector3(35.7, 12.55, 8.7 + f_d * 0.5 - f_thick * 0.5)))
	roof_node.add_child(_create_box(Vector3(f_thick, 0.8, f_d), mat_wood_trim, Vector3(35.7 - f_w * 0.5 + f_thick * 0.5, 12.55, 8.7)))
	roof_node.add_child(_create_box(Vector3(f_thick, 0.8, f_d), mat_wood_trim, Vector3(35.7 + f_w * 0.5 - f_thick * 0.5, 12.55, 8.7)))
	# Proper hollow pitched Malaysian hipped clay-tile roof (bumbung limas) is built in world space under HouseAttic.

	# --- Interior Room Lighting ---
	# In world coordinates (scale 0.45 applied)
	var lights_group := Node3D.new()
	lights_group.name = "HouseLights"
	home_node.add_child(lights_group)

	var room_lights := [
		# Living Room Hall (Plane_014)
		{"name": "RoomLight_Living", "role": "indoor_s1_out", "pos": Vector3(23.08, 10.5, -2.35), "col": Color(1.0, 0.88, 0.70), "energy": 1.4, "range": 13.0},
		# Right Family Hall (Plane_019) — dying survivor in State 1, dead in State 2
		{"name": "RoomLight_FamilyHall", "role": "indoor_s2_out", "pos": Vector3(62.47, 10.5, 13.58), "col": Color(1.0, 0.85, 0.65), "energy": 1.3, "range": 14.0},
		# Left Front Bedroom (Plane_002)
		{"name": "RoomLight_MasterBed", "role": "indoor_s1_out", "pos": Vector3(-3.51, 10.5, -12.70), "col": Color(0.95, 0.82, 0.68), "energy": 1.1, "range": 9.5},
		# Left Mid Bedroom (Plane_003)
		{"name": "RoomLight_MidBed", "role": "indoor_s1_out", "pos": Vector3(-3.51, 10.5, 3.80), "col": Color(0.95, 0.82, 0.68), "energy": 1.1, "range": 9.5},
		# Back Kitchen / Dining (Plane_006)
		{"name": "RoomLight_KitchenDining", "role": "indoor_s1_out", "pos": Vector3(29.84, 10.5, 42.55), "col": Color(1.0, 0.92, 0.80), "energy": 1.3, "range": 11.0},
		# Back Right Bedroom (Plane_020)
		{"name": "RoomLight_BackRightBed", "role": "indoor_s1_out", "pos": Vector3(79.09, 10.5, 43.34), "col": Color(0.95, 0.80, 0.65), "energy": 1.1, "range": 9.5},
		# Above green Master Bedroom door inside Living Room
		{"name": "RoomLight_LivingDoor", "role": "indoor_s1_out", "pos": Vector3(9.02, 6.2, -8.5), "col": Color(1.0, 0.82, 0.55), "energy": 1.5, "range": 9.5},
		# Back Porch Light (above Room 16 kitchen back door)
		{"name": "PorchLight_Back", "role": "porch", "pos": Vector3(76.5, 6.2, 53.5), "col": Color(1.0, 0.82, 0.55), "energy": 1.5, "range": 9.5},
	]

	var is_mobile := OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios")
	for ld in room_lights:
		var lt := OmniLight3D.new()
		lt.name = str(ld["name"])
		lt.set_meta("blackout_role", str(ld["role"]))
		lt.position = ld["pos"]
		lt.light_color = ld["col"]
		lt.light_energy = ld["energy"]
		lt.omni_range = ld["range"]
		lt.omni_attenuation = 1.35
		lt.shadow_enabled = not is_mobile
		lt.distance_fade_enabled = true
		lt.distance_fade_begin = 16.0 if is_mobile else 20.0
		lt.distance_fade_shadow = 16.0
		lt.distance_fade_length = 5.0 if is_mobile else 6.0
		lights_group.add_child(lt)

		# Visual ceiling light fixture bulb
		var bulb := MeshInstance3D.new()
		bulb.name = str(ld["name"]) + "_Bulb"
		var s_mesh := SphereMesh.new()
		s_mesh.radius = 0.35
		s_mesh.height = 0.55
		var role_str: String = str(ld["role"])
		if role_str == "indoor_s2_out":
			s_mesh.material = mat_lamp_indoor_s2
		elif role_str == "porch":
			s_mesh.material = mat_lamp_porch
		else:
			s_mesh.material = mat_lamp_indoor_s1
		bulb.mesh = s_mesh
		bulb.position = ld["pos"] + Vector3(0.0, 0.8, 0.0)
		lights_group.add_child(bulb)


# ==============================================================================
# 2. PERIMETER BRICK WALL & GATES (1.5m tall, 10m setback, Front & Back Gates)
# ==============================================================================
func _build_perimeter_brick_walls(parent: Node3D) -> void:
	var wall_root := StaticBody3D.new()
	wall_root.name = "PerimeterBrickWall"
	parent.add_child(wall_root)

	var y_wall_center := WALL_HEIGHT * 0.5  # 0.75m

	# --- LEFT WALL (X = WALL_LEFT_X = -18.0, Z from -26.0 to +34.0, length = 60.0m) ---
	_add_wall_segment(wall_root,
		Vector3(WALL_LEFT_X, y_wall_center, (WALL_FRONT_Z + WALL_BACK_Z) * 0.5),
		Vector3(WALL_THICK, WALL_HEIGHT, (WALL_BACK_Z - WALL_FRONT_Z) + WALL_THICK)
	)

	# --- RIGHT WALL (X = WALL_RIGHT_X = 50.0, Z from -26.0 to +34.0, length = 60.0m) ---
	_add_wall_segment(wall_root,
		Vector3(WALL_RIGHT_X, y_wall_center, (WALL_FRONT_Z + WALL_BACK_Z) * 0.5),
		Vector3(WALL_THICK, WALL_HEIGHT, (WALL_BACK_Z - WALL_FRONT_Z) + WALL_THICK)
	)

	# --- FRONT WALL (Z = WALL_FRONT_Z = -26.0) with FRONT MAIN GATE ---
	# Gate opening is from (GATE_CENTER_X - FRONT_GATE_WIDTH/2) to (GATE_CENTER_X + FRONT_GATE_WIDTH/2)
	# i.e. X = 13.0m to X = 19.0m
	var f_gate_left_x  := GATE_CENTER_X - FRONT_GATE_WIDTH * 0.5  # 13.0m
	var f_gate_right_x := GATE_CENTER_X + FRONT_GATE_WIDTH * 0.5  # 19.0m

	# Front Wall Left Segment (from WALL_LEFT_X to f_gate_left_x: -18.0 to 13.0, len = 31.0m)
	var f_left_len := f_gate_left_x - WALL_LEFT_X
	_add_wall_segment(wall_root,
		Vector3(WALL_LEFT_X + f_left_len * 0.5, y_wall_center, WALL_FRONT_Z),
		Vector3(f_left_len, WALL_HEIGHT, WALL_THICK)
	)

	# Front Wall Right Segment (from f_gate_right_x to WALL_RIGHT_X: 19.0 to 50.0, len = 31.0m)
	var f_right_len := WALL_RIGHT_X - f_gate_right_x
	_add_wall_segment(wall_root,
		Vector3(f_gate_right_x + f_right_len * 0.5, y_wall_center, WALL_FRONT_Z),
		Vector3(f_right_len, WALL_HEIGHT, WALL_THICK)
	)

	# Front Main Gate Structure (Pillars, Caps, Lanterns, Iron Gate panels)
	_build_main_gate(parent, WALL_FRONT_Z, f_gate_left_x, f_gate_right_x, "FrontMainGate", true)

	# --- BACK WALL (Z = WALL_BACK_Z = 34.0) with BACK MAIN GATE ---
	var b_gate_left_x  := GATE_CENTER_X - BACK_GATE_WIDTH * 0.5  # 13.5m
	var b_gate_right_x := GATE_CENTER_X + BACK_GATE_WIDTH * 0.5  # 18.5m

	# Back Wall Left Segment (from WALL_LEFT_X to b_gate_left_x: -18.0 to 13.5, len = 31.5m)
	var b_left_len := b_gate_left_x - WALL_LEFT_X
	_add_wall_segment(wall_root,
		Vector3(WALL_LEFT_X + b_left_len * 0.5, y_wall_center, WALL_BACK_Z),
		Vector3(b_left_len, WALL_HEIGHT, WALL_THICK)
	)

	# Back Wall Right Segment (from b_gate_right_x to WALL_RIGHT_X: 18.5 to 50.0, len = 31.5m)
	var b_right_len := WALL_RIGHT_X - b_gate_right_x
	_add_wall_segment(wall_root,
		Vector3(b_gate_right_x + b_right_len * 0.5, y_wall_center, WALL_BACK_Z),
		Vector3(b_right_len, WALL_HEIGHT, WALL_THICK)
	)

	# Back Main Gate Structure
	_build_main_gate(parent, WALL_BACK_Z, b_gate_left_x, b_gate_right_x, "BackMainGate", false)


func _add_wall_segment(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	# Brick wall body
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat_brick
	mi.mesh = bm
	mi.position = center
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = center
	body.add_child(cs)

	# Decorative concrete coping slab on top of the 1.5m brick wall
	var coping_mi := MeshInstance3D.new()
	var coping_mesh := BoxMesh.new()
	# Coping extends 4cm wider on sides
	var cop_size := Vector3(
		size.x + (0.08 if size.z > size.x else 0.0),
		0.08,
		size.z + (0.08 if size.x > size.z else 0.0)
	)
	coping_mesh.size = cop_size
	coping_mesh.material = mat_brick_coping
	coping_mi.mesh = coping_mesh
	coping_mi.position = center + Vector3(0.0, size.y * 0.5 + 0.04, 0.0)
	body.add_child(coping_mi)


func _build_main_gate(parent: Node3D, z_pos: float, left_x: float, right_x: float, gate_name: String, has_lights: bool) -> void:
	var old_gate := parent.get_node_or_null(gate_name)
	if old_gate:
		parent.remove_child(old_gate)
		old_gate.queue_free()

	var gate_root := COMPOUND_GATE_SCRIPT.new()
	gate_root.name = gate_name
	parent.add_child(gate_root)

	var pillar_w := 0.70
	var pillar_h := 1.90
	var pillar_d := 0.70

	# Left Pillar
	_create_gate_pillar(gate_root, Vector3(left_x, pillar_h * 0.5, z_pos), Vector3(pillar_w, pillar_h, pillar_d), has_lights)
	# Right Pillar
	_create_gate_pillar(gate_root, Vector3(right_x, pillar_h * 0.5, z_pos), Vector3(pillar_w, pillar_h, pillar_d), has_lights)

	# Wrought Iron Gates (left and right leaf, closed)
	var leaf_w := ((right_x - left_x) - 0.50) * 0.5
	var leaf_h := 1.55
	var leaf_thick := 0.06

	# Left Gate leaf hinged at left pillar, extending +X toward center
	var gate_l := _create_iron_gate_leaf(leaf_w, leaf_h, leaf_thick)
	gate_l.name = "GateLeafLeft"
	gate_l.position = Vector3(left_x + 0.25, 0.05, z_pos)
	gate_l.rotation_degrees.y = 0.0
	gate_root.add_child(gate_l)
	var col_l := _add_gate_leaf_collider(gate_l, leaf_w, leaf_h)

	# Right Gate leaf hinged at right pillar, rotated 180 deg so it extends -X toward center
	var gate_r := _create_iron_gate_leaf(leaf_w, leaf_h, leaf_thick)
	gate_r.name = "GateLeafRight"
	gate_r.position = Vector3(right_x - 0.25, 0.05, z_pos)
	gate_r.rotation_degrees.y = 180.0
	gate_root.add_child(gate_r)
	var col_r := _add_gate_leaf_collider(gate_r, leaf_w, leaf_h)

	gate_root.setup(has_lights, z_pos, left_x, right_x, gate_l, gate_r, col_l, col_r)


func _add_gate_leaf_collider(leaf: Node3D, leaf_w: float, leaf_h: float) -> CollisionShape3D:
	var body := StaticBody3D.new()
	body.name = "LeafColliderBody"
	body.collision_layer = 1
	body.collision_mask = 0
	leaf.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(leaf_w, leaf_h, 0.12)
	cs.shape = bs
	cs.position = Vector3(leaf_w * 0.5, leaf_h * 0.5, 0.0)
	body.add_child(cs)
	return cs


func _create_gate_pillar(parent: Node3D, pos: Vector3, size: Vector3, with_light: bool) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	parent.add_child(body)

	# Sturdy brick pillar
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat_brick
	mi.mesh = bm
	body.add_child(mi)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)

	# Pyramid / tiered concrete pier cap
	var cap1 := MeshInstance3D.new()
	var c1_mesh := BoxMesh.new()
	c1_mesh.size = Vector3(size.x + 0.14, 0.12, size.z + 0.14)
	c1_mesh.material = mat_brick_coping
	cap1.mesh = c1_mesh
	cap1.position = Vector3(0.0, size.y * 0.5 + 0.06, 0.0)
	body.add_child(cap1)

	var cap2 := MeshInstance3D.new()
	var c2_mesh := BoxMesh.new()
	c2_mesh.size = Vector3(size.x * 0.65, 0.10, size.z * 0.65)
	c2_mesh.material = mat_brick_coping
	cap2.mesh = c2_mesh
	cap2.position = Vector3(0.0, size.y * 0.5 + 0.17, 0.0)
	body.add_child(cap2)

	# Cast iron gate lantern perched on the pier cap
	if with_light:
		var lantern_base := MeshInstance3D.new()
		var l_mesh := BoxMesh.new()
		l_mesh.size = Vector3(0.24, 0.32, 0.24)
		l_mesh.material = mat_lamp_glow
		lantern_base.mesh = l_mesh
		lantern_base.position = Vector3(0.0, size.y * 0.5 + 0.38, 0.0)
		body.add_child(lantern_base)

		var l_cap := MeshInstance3D.new()
		var lc_mesh := BoxMesh.new()
		lc_mesh.size = Vector3(0.30, 0.08, 0.30)
		lc_mesh.material = mat_metal_dark
		l_cap.mesh = lc_mesh
		l_cap.position = Vector3(0.0, size.y * 0.5 + 0.58, 0.0)
		body.add_child(l_cap)

		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.88, 0.65)
		omni.light_energy = 1.35
		omni.omni_range = 10.0
		omni.omni_attenuation = 1.2
		omni.shadow_enabled = not (OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios"))
		omni.distance_fade_enabled = true
		omni.distance_fade_begin = 28.0
		omni.distance_fade_shadow = 20.0
		omni.distance_fade_length = 8.0
		omni.position = Vector3(0.0, size.y * 0.5 + 0.42, 0.0)
		body.add_child(omni)


func _create_iron_gate_leaf(width: float, height: float, thick: float) -> Node3D:
	var leaf := Node3D.new()

	# Outer rectangular steel frame
	var top_bar := _create_box(Vector3(width, 0.05, thick), mat_metal_dark, Vector3(width * 0.5, height - 0.025, 0.0))
	var bot_bar := _create_box(Vector3(width, 0.06, thick), mat_metal_dark, Vector3(width * 0.5, 0.03, 0.0))
	var mid_bar := _create_box(Vector3(width, 0.04, thick), mat_metal_dark, Vector3(width * 0.5, height * 0.52, 0.0))
	var post_l  := _create_box(Vector3(0.06, height, thick), mat_metal_dark, Vector3(0.03, height * 0.5, 0.0))
	var post_r  := _create_box(Vector3(0.06, height, thick), mat_metal_dark, Vector3(width - 0.03, height * 0.5, 0.0))

	leaf.add_child(top_bar)
	leaf.add_child(bot_bar)
	leaf.add_child(mid_bar)
	leaf.add_child(post_l)
	leaf.add_child(post_r)

	# Vertical decorative pickets
	var n_pickets := int(width / 0.18)
	for i in range(1, n_pickets):
		var px := i * (width / float(n_pickets))
		var picket := _create_box(Vector3(0.022, height * 0.96, thick * 0.8), mat_metal_dark, Vector3(px, height * 0.50, 0.0))
		leaf.add_child(picket)
		# Spear spearhead point
		var tip := _create_box(Vector3(0.034, 0.06, thick * 0.9), mat_metal_dark, Vector3(px, height + 0.03, 0.0))
		leaf.add_child(tip)

	return leaf


# ==============================================================================
# 3. 100-METER PATH & MAIN ROAD (Beside the road, 100m path to house)
# ==============================================================================
func _build_path_and_road(parent: Node3D) -> void:
	var path_root := StaticBody3D.new()
	path_root.name = "PathAndRoad"
	parent.add_child(path_root)

	# --- 100-METER PATH (Driveway) ---
	# Starts at the road (ROAD_Z = -126.0m) and ends at the Front Gate (WALL_FRONT_Z = -26.0m)
	# Length = 100.0 meters!
	var path_len := WALL_FRONT_Z - ROAD_Z  # 100.0m
	var path_mid_z := (WALL_FRONT_Z + ROAD_Z) * 0.5 # -76.0m

	var path_mesh := MeshInstance3D.new()
	var p_box := BoxMesh.new()
	p_box.size = Vector3(PATH_WIDTH, 0.12, path_len)
	p_box.material = mat_gravel
	path_mesh.mesh = p_box
	path_mesh.position = Vector3(GATE_CENTER_X, 0.06, path_mid_z)
	path_root.add_child(path_mesh)

	var p_col := CollisionShape3D.new()
	var pc_box := BoxShape3D.new()
	pc_box.size = Vector3(PATH_WIDTH, 0.12, path_len)
	p_col.shape = pc_box
	p_col.position = Vector3(GATE_CENTER_X, 0.06, path_mid_z)
	path_root.add_child(p_col)

	# Stone/grass verges lining both sides of the 100-meter path
	var verge_l := _create_box(Vector3(0.35, 0.16, path_len), mat_concrete, Vector3(GATE_CENTER_X - PATH_WIDTH * 0.5 - 0.175, 0.08, path_mid_z))
	var verge_r := _create_box(Vector3(0.35, 0.16, path_len), mat_concrete, Vector3(GATE_CENTER_X + PATH_WIDTH * 0.5 + 0.175, 0.08, path_mid_z))
	path_root.add_child(verge_l)
	path_root.add_child(verge_r)

	# --- Streetlight Utility Poles along the 100-meter path ---
	# Spaced every 25m: at Z = -110m, -85m, -60m, -35m
	var pole_zs := [-110.0, -85.0, -60.0, -35.0]
	for pz in pole_zs:
		_create_roadside_streetlight(parent, Vector3(GATE_CENTER_X - PATH_WIDTH * 0.5 - 1.2, 0.0, pz), true)

	# --- MAIN ROAD (Tarmac Highway at ROAD_Z = -126.0m) ---
	# Runs perpendicular (along X) from X = -80.0m to X = +120.0m (length = 200m)
	var road_len := 200.0
	var road_mid_x := 20.0

	var road_mesh := MeshInstance3D.new()
	var r_box := BoxMesh.new()
	r_box.size = Vector3(road_len, 0.14, ROAD_WIDTH)
	r_box.material = mat_road
	road_mesh.mesh = r_box
	road_mesh.position = Vector3(road_mid_x, 0.07, ROAD_Z)
	path_root.add_child(road_mesh)

	var road_col := CollisionShape3D.new()
	var rc_box := BoxShape3D.new()
	rc_box.size = Vector3(road_len, 0.14, ROAD_WIDTH)
	road_col.shape = rc_box
	road_col.position = Vector3(road_mid_x, 0.07, ROAD_Z)
	path_root.add_child(road_col)

	# Roadside Guardrails along the road edges (with gap for the driveway entrance)
	_build_road_guardrails(path_root, road_len, road_mid_x, ROAD_Z)

	# Rural Entrance Signboard at the junction of Road and 100m path
	_create_entrance_signboard(parent, Vector3(GATE_CENTER_X + PATH_WIDTH * 0.5 + 1.8, 0.0, ROAD_Z + 4.5))


func _create_roadside_streetlight(parent: Node3D, pos: Vector3, cast_light: bool) -> void:
	var pole_root := Node3D.new()
	pole_root.position = pos
	parent.add_child(pole_root)

	var pole_h := 6.5
	var sl_path := "res://assets/props/psx/urban/street_light.glb"
	var used_glb := false
	if ResourceLoader.exists(sl_path):
		var sl_sc := ResourceLoader.load(sl_path) as PackedScene
		if sl_sc:
			var sl_inst := sl_sc.instantiate() as Node3D
			if sl_inst:
				sl_inst.name = "StreetLightMesh"
				# street_light.glb is ~6.61m tall with arm reaching +X, base at Y=0
				sl_inst.scale = Vector3(1.0, 1.0, 1.0)
				pole_root.add_child(sl_inst)
				var stack: Array[Node] = [sl_inst]
				while not stack.is_empty():
					var cur: Node = stack.pop_back()
					if cur is MeshInstance3D:
						(cur as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					for ch in cur.get_children():
						stack.append(ch)
				used_glb = true
	if not used_glb:
		var pole := _create_box(Vector3(0.24, pole_h, 0.24), mat_wood_trim, Vector3(0.0, pole_h * 0.5, 0.0))
		pole_root.add_child(pole)
		var arm := _create_box(Vector3(1.8, 0.08, 0.08), mat_metal_dark, Vector3(0.9, pole_h - 0.2, 0.0))
		pole_root.add_child(arm)
		var lamp := _create_box(Vector3(0.55, 0.18, 0.30), mat_metal_dark, Vector3(1.7, pole_h - 0.3, 0.0))
		pole_root.add_child(lamp)

	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.albedo_color = Color(0.18, 0.19, 0.21)
	bulb_mat.emission_enabled = false
	var bulb := _create_box(Vector3(0.38, 0.06, 0.20), bulb_mat, Vector3(1.7, pole_h - 0.40, 0.0))
	bulb.name = "StreetBulb"
	pole_root.add_child(bulb)

	if cast_light:
		var spot := SpotLight3D.new()
		spot.name = "StreetSpot"
		spot.visible = false
		spot.position = Vector3(1.7, pole_h - 0.45, 0.0)
		spot.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		spot.light_color = Color(1.0, 0.88, 0.65)
		spot.light_energy = 2.2
		spot.spot_range = 14.0
		spot.spot_angle = 54.0
		spot.shadow_enabled = not (OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios"))
		spot.distance_fade_enabled = true
		spot.distance_fade_begin = 34.0
		spot.distance_fade_shadow = 24.0
		spot.distance_fade_length = 10.0
		pole_root.add_child(spot)

	roadside_streetlights.append(pole_root)


func _build_road_guardrails(body: StaticBody3D, road_len: float, road_x: float, road_z: float) -> void:
	var rail_mat := mat_metal_dark
	var hw := ROAD_WIDTH * 0.5

	# Far side guardrail (Z = road_z - hw - 0.3)
	var far_rail := _create_box(Vector3(road_len, 0.70, 0.15), rail_mat, Vector3(road_x, 0.45, road_z - hw - 0.25))
	body.add_child(far_rail)

	# Near side guardrail with gap for the 100m path driveway (X: 13.0 to 19.0)
	var gap_l := GATE_CENTER_X - PATH_WIDTH * 0.5 - 0.5 # 12.7
	var gap_r := GATE_CENTER_X + PATH_WIDTH * 0.5 + 0.5 # 19.3
	var left_len := gap_l - (road_x - road_len * 0.5)
	var right_len := (road_x + road_len * 0.5) - gap_r

	var near_rail_l := _create_box(Vector3(left_len, 0.70, 0.15), rail_mat, Vector3(gap_l - left_len * 0.5, 0.45, road_z + hw + 0.25))
	var near_rail_r := _create_box(Vector3(right_len, 0.70, 0.15), rail_mat, Vector3(gap_r + right_len * 0.5, 0.45, road_z + hw + 0.25))
	body.add_child(near_rail_l)
	body.add_child(near_rail_r)


func _create_entrance_signboard(parent: Node3D, pos: Vector3) -> void:
	var sign_root := Node3D.new()
	sign_root.position = pos
	parent.add_child(sign_root)

	# Timber posts
	var post_l := _create_box(Vector3(0.12, 2.0, 0.12), mat_wood_trim, Vector3(-0.85, 1.0, 0.0))
	var post_r := _create_box(Vector3(0.12, 2.0, 0.12), mat_wood_trim, Vector3(0.85, 1.0, 0.0))
	sign_root.add_child(post_l)
	sign_root.add_child(post_r)

	# Signboard plank
	var board := _create_box(Vector3(1.85, 0.85, 0.08), mat_wood_trim, Vector3(0.0, 1.45, 0.0))
	sign_root.add_child(board)

	var label := Label3D.new()
	label.position = Vector3(0.0, 1.45, -0.05)
	label.rotation_degrees.y = 180.0
	label.pixel_size = 0.0035
	label.text = "✦ LOT 184 • KG. SUNGAI BAKAU ✦\n[ PRIVATE PROPERTY • KELUARGA SHUHA ]\nKEEP OUT"
	label.font_size = 32
	label.modulate = Color(0.92, 0.88, 0.78)
	label.outline_modulate = Color(0.1, 0.08, 0.05)
	label.outline_size = 4
	sign_root.add_child(label)


# ==============================================================================
# 4. GROUND TERRAIN & TROPICAL FOLIAGE
# ==============================================================================
func _build_ground(parent: Node3D) -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "GroundTerrain"
	parent.add_child(ground_body)

	# Ground plane (X: -120 to +160, Z: -170 to +80) split around the
	# BasementCellar footprint (X: 2.0..15.0, Z: 9.0..19.4) and the GarageBackShack
	# tunnel exit shaft (X: 40.80..44.20, Z: -1.80..-0.40) so grass never covers or
	# Z-fights with underground openings.
	var slabs := [
		[Vector2(-120.0, -9.0),  Vector2(-170.0, 80.0)],   # West of well shaft
		[Vector2(-7.0,   2.0),   Vector2(-170.0, 80.0)],   # Between well shaft and cellar
		[Vector2(-9.0,  -7.0),   Vector2(-170.0, 27.5)],   # North of well shaft
		[Vector2(-9.0,  -7.0),   Vector2(29.5,   80.0)],   # South of well shaft
		[Vector2(15.0,  40.80),  Vector2(-170.0, 80.0)],   # Between cellar and Shack shaft
		[Vector2(43.65, 160.0),  Vector2(-170.0, 80.0)],   # East of Shack shaft
		[Vector2(40.80, 43.65),  Vector2(-170.0, -1.80)],  # North of Shack shaft
		[Vector2(40.80, 43.65),  Vector2(-0.40,  80.0)],   # South of Shack shaft
		[Vector2(2.0,   15.0),   Vector2(-170.0, 9.0)],    # North of cellar
		[Vector2(2.0,   15.0),   Vector2(19.4,   80.0)],   # South of cellar
	]
	for slab in slabs:
		var x0: float = slab[0].x
		var x1: float = slab[0].y
		var z0: float = slab[1].x
		var z1: float = slab[1].y
		var s_size := Vector3(x1 - x0, 0.4, z1 - z0)
		var s_pos := Vector3((x0 + x1) * 0.5, -0.2, (z0 + z1) * 0.5)

		var g_mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s_size
		bm.material = mat_grass
		g_mesh.mesh = bm
		g_mesh.position = s_pos
		g_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ground_body.add_child(g_mesh)

		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s_size
		cs.shape = bs
		cs.position = s_pos
		ground_body.add_child(cs)

	# Paved compound walkway inside the front gate to the front porch
	var walk_front := _create_box(Vector3(3.2, 0.04, 12.0), mat_concrete, Vector3(9.0, 0.02, -18.0))
	walk_front.rotation_degrees.y = -22.0
	ground_body.add_child(walk_front)

	# Paved compound walkway from Room 16 kitchen back door out into backyard
	var walk_back_exit := _create_box(Vector3(3.0, 0.04, 6.5), mat_concrete, Vector3(34.4, 0.02, 26.0))
	ground_body.add_child(walk_back_exit)

	# Cross walkway connecting kitchen path to back gate
	var walk_back_cross := _create_box(Vector3(20.0, 0.04, 2.6), mat_concrete, Vector3(25.0, 0.02, 28.5))
	ground_body.add_child(walk_back_cross)

	# Paved compound walkway leading directly to back gate
	var walk_back_gate := _create_box(Vector3(4.0, 0.04, 6.5), mat_concrete, Vector3(16.0, 0.02, 31.5))
	ground_body.add_child(walk_back_gate)


func _add_solid_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> void:
	var mi := _create_box(size, mat, pos)
	parent.add_child(mi)
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _build_stair_flight_x(parent: Node3D, start_pos: Vector3, end_pos: Vector3, width: float, n_steps: int, mat: Material) -> void:
	var dx := end_pos.x - start_pos.x
	var dy := end_pos.y - start_pos.y
	var run_len := absf(dx)
	var step_w := run_len / float(n_steps)
	var step_h := dy / float(n_steps)
	var dir_x := 1.0 if dx >= 0.0 else -1.0

	for i in range(n_steps):
		var sx := start_pos.x + dir_x * (float(i) + 0.5) * step_w
		var sy := start_pos.y + (float(i) + 0.5) * step_h
		var step_vis := _create_box(Vector3(step_w, step_h, width), mat, Vector3(sx, sy, start_pos.z))
		parent.add_child(step_vis)

	var ramp_len := sqrt(run_len * run_len + dy * dy)
	var slope := atan2(dy, run_len)
	var rot_z := slope if dx >= 0.0 else -slope
	var ramp_thick := 0.22
	var normal := Basis(Vector3.BACK, rot_z) * Vector3.UP
	var mid := Vector3((start_pos.x + end_pos.x) * 0.5, (start_pos.y + end_pos.y) * 0.5, start_pos.z) - normal * (ramp_thick * 0.5)

	var ramp_body := StaticBody3D.new()
	ramp_body.position = mid
	ramp_body.rotation.z = rot_z
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(ramp_len, ramp_thick, width)
	cs.shape = bs
	ramp_body.add_child(cs)
	parent.add_child(ramp_body)


func _build_basement_cellar(parent: Node3D) -> void:
	var cellar := Node3D.new()
	cellar.name = "BasementCellar"
	parent.add_child(cellar)

	# 1. Replace Plane_015 ground-floor hallway (X: 3.83..16.91, Z: 9.03..15.60) with 4 slabs
	# inset slightly (0.03m) from adjacent room planes and stopping outside the brick stairwell collar
	# (X: 9.46..14.625, Z: 12.86..15.34) around clear stairwell opening (X: 9.6..14.625, Z: 13.0..15.2).
	var hall_slabs := [
		[Vector2(3.86, 9.46),   Vector2(9.06, 15.56)],
		[Vector2(14.625, 16.88), Vector2(9.06, 15.56)],
		[Vector2(9.46, 14.625), Vector2(9.06, 12.86)],
		[Vector2(9.46, 14.625), Vector2(15.34, 15.56)],
	]
	for hs in hall_slabs:
		var hx0: float = hs[0].x
		var hx1: float = hs[0].y
		var hz0: float = hs[1].x
		var hz1: float = hs[1].y
		_add_solid_box(cellar, Vector3(hx1 - hx0, 0.10, hz1 - hz0), mat_tile_living, Vector3((hx0 + hx1) * 0.5, -0.045, (hz0 + hz1) * 0.5))

	# Full-height molded concrete stairwell side walls (Y=-3.50..+0.004) + West doorway header (Y=-0.72..+0.004)
	# Encloses both sides of the staircase down below the cellar floor slab so zero coplanar seam occurs.
	_add_solid_box(cellar, Vector3(5.025, 3.504, 0.14), mat_cellar_wall, Vector3(12.1125, -1.748, 12.93))
	_add_solid_box(cellar, Vector3(5.025, 3.504, 0.14), mat_cellar_wall, Vector3(12.1125, -1.748, 15.27))
	_add_solid_box(cellar, Vector3(0.14,  0.724, 2.20), mat_cellar_wall, Vector3(9.53,    -0.358, 14.10))

	# Guard railings seated cleanly above the stairwell collar (open on East X=14.625 to descend)
	_add_solid_box(cellar, Vector3(0.12,  0.90, 2.20), mat_wood_trim, Vector3(9.53,    0.456, 14.10))
	_add_solid_box(cellar, Vector3(5.025, 0.90, 0.12), mat_wood_trim, Vector3(12.1125, 0.456, 12.93))
	_add_solid_box(cellar, Vector3(5.025, 0.90, 0.12), mat_wood_trim, Vector3(12.1125, 0.456, 15.27))

	# 2. Underground Cellar directly beneath the house center: X = 2.0..14.8, Z = 9.2..19.2, Floor Y = -3.20
	var floor_y := -3.20
	var ceil_y := -0.72
	var wall_h := 2.48
	var wall_cy := floor_y + wall_h * 0.5

	# Cellar Floor split around tunnel entry shaft (X: 3.60..7.00, Z: 13.50..14.90)
	# Bottom at Y = -3.46 (cleanly above UndergroundTunnel ceiling top Y = -3.50)
	_add_solid_box(cellar, Vector3(1.70, 0.26, 10.20), mat_cellar_floor, Vector3(2.75, floor_y - 0.13, 14.20))
	_add_solid_box(cellar, Vector3(7.90, 0.26, 10.20), mat_cellar_floor, Vector3(10.95, floor_y - 0.13, 14.20))
	_add_solid_box(cellar, Vector3(3.40, 0.26, 4.40),  mat_cellar_floor, Vector3(5.30, floor_y - 0.13, 11.30))
	_add_solid_box(cellar, Vector3(3.40, 0.26, 4.40),  mat_cellar_floor, Vector3(5.30, floor_y - 0.13, 17.10))

	# Cellar Ceiling (molded damp concrete, stops cleanly at collar outer faces X=9.46, Z=12.86, Z=15.34)
	_add_solid_box(cellar, Vector3(7.285, 0.30, 9.65), mat_cellar_wall, Vector3(5.8175, ceil_y + 0.15, 14.20))
	_add_solid_box(cellar, Vector3(5.165, 0.30, 3.485), mat_cellar_wall, Vector3(12.0425, ceil_y + 0.15, 11.1175))
	_add_solid_box(cellar, Vector3(5.165, 0.30, 3.685), mat_cellar_wall, Vector3(12.0425, ceil_y + 0.15, 17.1825))

	# Outer Molded Concrete Cellar Walls (non-overlapping corners)
	# West wall (X = 2.0) is split around the locked Secret Cellar Room doorway (Z = 13.55..14.85, Y = -3.20..-0.96)
	_add_solid_box(cellar, Vector3(0.35, wall_h, 4.525), mat_cellar_wall, Vector3(2.0, wall_cy, 11.2875))
	_add_solid_box(cellar, Vector3(0.35, wall_h, 4.525), mat_cellar_wall, Vector3(2.0, wall_cy, 17.1125))
	_add_solid_box(cellar, Vector3(0.35, 0.24,   1.30),  mat_cellar_wall, Vector3(2.0, ceil_y - 0.12, 14.20))
	_add_solid_box(cellar, Vector3(0.35, wall_h, 10.35), mat_cellar_wall, Vector3(14.8, wall_cy, 14.2))
	_add_solid_box(cellar, Vector3(12.45, wall_h, 0.35), mat_cellar_wall, Vector3(8.4, wall_cy, 9.2))
	_add_solid_box(cellar, Vector3(12.45, wall_h, 0.35), mat_cellar_wall, Vector3(8.4, wall_cy, 19.2))

	# Locked Secret Cellar Doorway Casing & Door (opposite cellar stairs)
	var sc_jamb_w := 0.06
	_add_solid_box(cellar, Vector3(0.38, 2.24, sc_jamb_w), mat_wood_trim, Vector3(2.0, floor_y + 1.12, 13.58))
	_add_solid_box(cellar, Vector3(0.38, 2.24, sc_jamb_w), mat_wood_trim, Vector3(2.0, floor_y + 1.12, 14.82))
	_add_solid_box(cellar, Vector3(0.38, 0.07, 1.30), mat_wood_trim, Vector3(2.0, floor_y + 2.205, 14.20))

	var secret_door = HOUSE_DOOR_SCRIPT.new()
	secret_door.name = "SecretCellarDoor"
	secret_door.position = Vector3(2.0, floor_y, 13.61)
	secret_door.rotation.y = -PI * 0.5
	cellar.add_child(secret_door)
	secret_door.setup_wood_swing(1.18, 2.17, -1.0, "Secret Cellar Door", mat_door_wood_ext, mat_door_trim, mat_door_brass, true)
	secret_door.configure_lock("easter_egg_keyring", "Estate Keyring", false)

	# Forbidden Ancestral Ritual Chamber (Bilik Rahsia: X = -3.60..2.00, Z = 11.20..17.20)
	_build_secret_cellar_chamber(cellar, floor_y, ceil_y, wall_h)

	# Basement Stairs: smooth walkable ramp (32.6 deg) descending East (X=14.6, Y=0.0) -> West (X=9.6, Y=-3.20)
	_build_stair_flight_x(cellar, Vector3(9.6, floor_y, 14.1), Vector3(14.6, 0.0, 14.1), 2.18, 16, mat_cellar_wall)
	# Solid masonry fill under steps (stopped slightly below treads/walls so zero faces Z-fight)
	var b_step_run := 5.0 / 16.0
	var b_step_rise := 3.20 / 16.0
	for bi in range(1, 16):
		var fill_h := float(bi) * b_step_rise - 0.006
		var fill_x := 9.6 + (float(bi) + 0.5) * b_step_run
		_add_solid_box(cellar, Vector3(b_step_run, fill_h, 2.16), mat_cellar_wall, Vector3(fill_x, floor_y + fill_h * 0.5, 14.1))

	# 3. 4 Individual Holding Cells along North (Z=9.4..12.8) and South (Z=15.6..19.0)
	# Central corridor runs along Z=12.8..15.6 straight from the bottom of the stairs (X=9.6).
	# East cell walls (X=9.48) meet the outer walls and stairwell side walls cleanly so no empty back room is reachable.
	_add_solid_box(cellar, Vector3(0.24, wall_h, 3.32), mat_cellar_wall, Vector3(5.9,  wall_cy, 11.035))
	_add_solid_box(cellar, Vector3(0.24, wall_h, 3.32), mat_cellar_wall, Vector3(5.9,  wall_cy, 17.365))
	_add_solid_box(cellar, Vector3(0.24, wall_h, 3.485), mat_cellar_wall, Vector3(9.48, wall_cy, 11.1175))
	_add_solid_box(cellar, Vector3(0.24, wall_h, 3.685), mat_cellar_wall, Vector3(9.48, wall_cy, 17.1825))

	# Iron-bar cell fronts with locked hinged cell doors into the shared corridor
	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.72, 0.54, 0.20)
	brass_mat.metallic = 0.75
	brass_mat.roughness = 0.38

	var door_idx := 1
	for cell_z in [12.75, 15.65]:
		var cz := float(cell_z)
		var swing_sign := 1.0 if cz < 14.2 else -1.0
		# Solid top transom header above bars/doors so cells seal flush to cellar ceiling (Y=-0.82..-0.72)
		_add_solid_box(cellar, Vector3(3.605, 0.10, 0.10), mat_cellar_wall, Vector3(3.9775, ceil_y - 0.05, cz))
		_add_solid_box(cellar, Vector3(3.34,  0.10, 0.10), mat_cellar_wall, Vector3(7.69,   ceil_y - 0.05, cz))

		for cell_def in [
			{"bar_start": 2.2, "door_x": 4.35, "door_w": 1.42},
			{"bar_start": 6.0, "door_x": 8.15, "door_w": 1.20},
		]:
			var bar_span := 2.10
			var bar_start := float(cell_def["bar_start"])
			_add_solid_box(cellar, Vector3(bar_span, 0.08, 0.08), mat_metal_dark, Vector3(bar_start + bar_span * 0.5, floor_y + 2.34, cz))
			_add_solid_box(cellar, Vector3(bar_span, 0.08, 0.08), mat_metal_dark, Vector3(bar_start + bar_span * 0.5, floor_y + 0.04, cz))
			for b_i in range(7):
				var bx := bar_start + 0.14 + float(b_i) * 0.30
				_add_solid_box(cellar, Vector3(0.035, 2.34, 0.035), mat_metal_dark, Vector3(bx, floor_y + 1.19, cz))

			# Vertical steel hinge jamb post & locked iron-bar door closing each cell
			var door_x := float(cell_def["door_x"])
			var door_w := float(cell_def["door_w"])
			_add_solid_box(cellar, Vector3(0.06, 2.38, 0.08), mat_metal_dark, Vector3(door_x - 0.03, floor_y + 1.19, cz))

			var cell_door := CELLAR_DOOR_SCRIPT.new()
			cell_door.name = "CellDoor_%d" % door_idx
			cell_door.cell_index = door_idx - 1
			cell_door.position = Vector3(door_x, floor_y, cz)
			cellar.add_child(cell_door)
			cell_door.setup(door_w, 2.38, swing_sign, mat_metal_dark, brass_mat)
			door_idx += 1

	# Dim eerie cellar bulb in the corridor
	var cellar_light := OmniLight3D.new()
	cellar_light.name = "CellarCorridorLight"
	cellar_light.set_meta("blackout_role", "porch")
	cellar_light.light_color = Color(0.85, 0.65, 0.42)
	cellar_light.light_energy = 0.60
	cellar_light.omni_range = 9.0
	cellar_light.omni_attenuation = 1.6
	cellar_light.shadow_enabled = false
	cellar_light.distance_fade_enabled = true
	cellar_light.distance_fade_begin = 14.0
	cellar_light.distance_fade_length = 4.0
	cellar_light.position = Vector3(6.2, floor_y + 2.55, 14.2)
	cellar.add_child(cellar_light)


func _add_oriented_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	out_hint: Vector3,
	ua: Vector2,
	ub: Vector2,
	uc: Vector2
) -> void:
	# Godot 4 SurfaceTool CULL_BACK uses CW front-face winding when viewed from outside:
	# (c - a).cross(b - a) points outward.
	var p_b := b
	var p_c := c
	var u_b := ub
	var u_c := uc
	if (p_c - a).cross(p_b - a).dot(out_hint) < 0.0:
		p_b = c
		p_c = b
		u_b = uc
		u_c = ub
	var n := (p_c - a).cross(p_b - a).normalized()
	st.set_normal(n)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(u_b)
	st.add_vertex(p_b)
	st.set_normal(n)
	st.set_uv(u_c)
	st.add_vertex(p_c)


func _add_roof_cap_beam(parent: Node3D, p0: Vector3, p1: Vector3, mat: Material, width: float = 0.26, height: float = 0.16) -> void:
	var seg := p1 - p0
	var seg_len := seg.length()
	if seg_len < 0.01:
		return
	var z_axis := seg / seg_len
	var x_axis := Vector3.UP.cross(z_axis).normalized()
	var y_axis := z_axis.cross(x_axis).normalized()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, height, seg_len + 0.12)
	bm.material = mat
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (p0 + p1) * 0.5 + y_axis * (height * 0.35))
	parent.add_child(mi)


func _build_pitched_hipped_roof(parent: Node3D) -> void:
	var roof_root := Node3D.new()
	roof_root.name = "HousePitchedRoof"
	parent.add_child(roof_root)

	# World eaves & ridge bounds (clears HouseAttic X=0.85..33.15, Z=-3.15..18.15, Y_top=7.87 by >=0.27m)
	var x0 := -10.20
	var x1 := 42.20
	var z0 := -17.80
	var z1 := 25.60
	var y_eave := 5.02

	var rx0 := 1.0
	var rx1 := 33.0
	var rz := 7.5
	var y_ridge := 12.60

	var c_nw := Vector3(x0, y_eave, z0)
	var c_ne := Vector3(x1, y_eave, z0)
	var c_sw := Vector3(x0, y_eave, z1)
	var c_se := Vector3(x1, y_eave, z1)
	var r_w := Vector3(rx0, y_ridge, rz)
	var r_e := Vector3(rx1, y_ridge, rz)

	var tile_scale := 1.0 / 2.2
	var st_tiles := SurfaceTool.new()
	st_tiles.begin(Mesh.PRIMITIVE_TRIANGLES)

	# North Trapezoid (slope-aligned UVs so barrel tile channels run straight down the slope)
	var n_slope := Vector3(0.0, y_ridge - y_eave, rz - z0).normalized()
	var n_out := Vector3(0.0, 1.0, -1.0)
	var uv_n_nw := Vector2(0.0, 0.0)
	var uv_n_ne := Vector2((x1 - x0) * tile_scale, 0.0)
	var uv_n_re := Vector2((rx1 - x0) * tile_scale, (r_e - c_nw).dot(n_slope) * tile_scale)
	var uv_n_rw := Vector2((rx0 - x0) * tile_scale, (r_w - c_nw).dot(n_slope) * tile_scale)
	_add_oriented_tri(st_tiles, c_nw, c_ne, r_e, n_out, uv_n_nw, uv_n_ne, uv_n_re)
	_add_oriented_tri(st_tiles, c_nw, r_e, r_w, n_out, uv_n_nw, uv_n_re, uv_n_rw)

	# South Trapezoid
	var s_slope := Vector3(0.0, y_ridge - y_eave, rz - z1).normalized()
	var s_out := Vector3(0.0, 1.0, 1.0)
	var uv_s_se := Vector2(0.0, 0.0)
	var uv_s_sw := Vector2((x1 - x0) * tile_scale, 0.0)
	var uv_s_rw := Vector2((x1 - rx0) * tile_scale, (r_w - c_sw).dot(s_slope) * tile_scale)
	var uv_s_re := Vector2((x1 - rx1) * tile_scale, (r_e - c_sw).dot(s_slope) * tile_scale)
	_add_oriented_tri(st_tiles, c_se, c_sw, r_w, s_out, uv_s_se, uv_s_sw, uv_s_rw)
	_add_oriented_tri(st_tiles, c_se, r_w, r_e, s_out, uv_s_se, uv_s_rw, uv_s_re)

	# West Hip Triangle
	var w_slope := Vector3(rx0 - x0, y_ridge - y_eave, 0.0).normalized()
	var w_out := Vector3(-1.0, 1.0, 0.0)
	_add_oriented_tri(
		st_tiles, c_sw, c_nw, r_w, w_out,
		Vector2(0.0, 0.0),
		Vector2((z1 - z0) * tile_scale, 0.0),
		Vector2((z1 - rz) * tile_scale, (r_w - c_nw).dot(w_slope) * tile_scale)
	)

	# East Hip Triangle
	var e_slope := Vector3(rx1 - x1, y_ridge - y_eave, 0.0).normalized()
	var e_out := Vector3(1.0, 1.0, 0.0)
	_add_oriented_tri(
		st_tiles, c_ne, c_se, r_e, e_out,
		Vector2(0.0, 0.0),
		Vector2((z1 - z0) * tile_scale, 0.0),
		Vector2((rz - z0) * tile_scale, (r_e - c_ne).dot(e_slope) * tile_scale)
	)

	var tiles_mi := MeshInstance3D.new()
	tiles_mi.name = "PitchedRoofTilesMesh"
	tiles_mi.mesh = st_tiles.commit()
	tiles_mi.material_override = mat_roof
	tiles_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof_root.add_child(tiles_mi)

	# Downward-facing vented eaves soffit sealing the overhang strips outside HouseAttic ceil_slabs
	var st_sof := SurfaceTool.new()
	st_sof.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sof_y := 4.96
	var sof_scale := 1.0 / 1.8
	var sof_rects := [
		Rect2(x0, z0, x1 - x0, -13.00 - z0),      # Front Car Porch ceiling overhang
		Rect2(x0, 25.00, x1 - x0, z1 - 25.00),    # Rear overhang strip
		Rect2(41.00, -13.00, x1 - 41.00, 38.00),  # East overhang strip
	]
	for rc: Rect2 in sof_rects:
		var p_nw := Vector3(rc.position.x, sof_y, rc.position.y)
		var p_ne := Vector3(rc.end.x, sof_y, rc.position.y)
		var p_se := Vector3(rc.end.x, sof_y, rc.end.y)
		var p_sw := Vector3(rc.position.x, sof_y, rc.end.y)
		var u_nw := Vector2(rc.position.x * sof_scale, rc.position.y * sof_scale)
		var u_ne := Vector2(rc.end.x * sof_scale, rc.position.y * sof_scale)
		var u_se := Vector2(rc.end.x * sof_scale, rc.end.y * sof_scale)
		var u_sw := Vector2(rc.position.x * sof_scale, rc.end.y * sof_scale)
		_add_oriented_tri(st_sof, p_nw, p_sw, p_se, Vector3.DOWN, u_nw, u_sw, u_se)
		_add_oriented_tri(st_sof, p_nw, p_se, p_ne, Vector3.DOWN, u_nw, u_se, u_ne)

	var sof_mi := MeshInstance3D.new()
	sof_mi.name = "PitchedRoofSoffitMesh"
	sof_mi.mesh = st_sof.commit()
	sof_mi.material_override = mat_roof_soffit
	sof_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof_root.add_child(sof_mi)

	# 5 dark terracotta ridge & hip cap beams (auto-batched into 1 draw call by _batch_static_meshes)
	_add_roof_cap_beam(roof_root, r_w, r_e, mat_roof_ridge, 0.30, 0.18)
	_add_roof_cap_beam(roof_root, c_nw, r_w, mat_roof_ridge, 0.24, 0.15)
	_add_roof_cap_beam(roof_root, c_sw, r_w, mat_roof_ridge, 0.24, 0.15)
	_add_roof_cap_beam(roof_root, c_ne, r_e, mat_roof_ridge, 0.24, 0.15)
	_add_roof_cap_beam(roof_root, c_se, r_e, mat_roof_ridge, 0.24, 0.15)


func _build_attic_and_stairs(parent: Node3D) -> void:
	var attic := Node3D.new()
	attic.name = "HouseAttic"
	parent.add_child(attic)

	# 1. Ground-floor Ceiling / Attic Wooden Floor (Y = 4.78..5.02, top surface at Y = 5.02)
	# Covers the house (-11..41, -13..25) using 7 exact non-overlapping slabs leaving ONLY two openings:
	#   (a) Attic Escape Hatch shaft: X = 7.40..8.80, Z = 9.40..10.80
	#   (b) Open Stairwell shaft: X = 22.00..27.60, Z = 10.04..11.42 (flush against Cube_011 South face Z=10.04)
	# Area above lower Flight 1 (X = 27.60..30.40) stays solid attic floor (headroom >= 2.83m at X=27.60).
	var attic_y := 5.02
	var ceil_slabs := [
		[Vector2(-11.00, 7.40),  Vector2(-13.00, 25.00)],  # West of Escape Hatch
		[Vector2(7.40,   8.80),  Vector2(-13.00, 9.40)],   # North of Escape Hatch
		[Vector2(7.40,   8.80),  Vector2(10.80,  25.00)],  # South of Escape Hatch
		[Vector2(8.80,   22.00), Vector2(-13.00, 25.00)],  # Between Escape Hatch & Stairwell
		[Vector2(22.00,  27.60), Vector2(-13.00, 10.04)],  # North of Stairwell (flush to Cube_011 Z=10.04)
		[Vector2(22.00,  27.60), Vector2(11.42,  25.00)],  # South of Stairwell
		[Vector2(27.60,  41.00), Vector2(-13.00, 25.00)],  # East of Stairwell (over lower Flight 1)
	]
	for cs in ceil_slabs:
		var x0: float = cs[0].x
		var x1: float = cs[0].y
		var z0: float = cs[1].x
		var z1: float = cs[1].y
		var sx: float = x1 - x0
		var sz: float = z1 - z0
		var slab_size := Vector3(sx, 0.24, sz)
		var slab_pos := Vector3((x0 + x1) * 0.5, attic_y - 0.12, (z0 + z1) * 0.5)
		var slab_mi := MeshInstance3D.new()
		var slab_bm := BoxMesh.new()
		slab_bm.size = slab_size
		slab_bm.subdivide_width = maxi(1, int(ceil(sx / 4.0)))
		slab_bm.subdivide_depth = maxi(1, int(ceil(sz / 4.0)))
		slab_bm.material = mat_wood
		slab_mi.mesh = slab_bm
		slab_mi.position = slab_pos
		slab_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		attic.add_child(slab_mi)
		var slab_body := StaticBody3D.new()
		slab_body.position = slab_pos
		var slab_cs := CollisionShape3D.new()
		var slab_bs := BoxShape3D.new()
		slab_bs.size = slab_size
		slab_cs.shape = slab_bs
		slab_body.add_child(slab_cs)
		attic.add_child(slab_body)

	# 2. Open Malaysian Timber-and-Plaster Staircase along South side of Cube_011 (Z = 10.04..11.42)
	# Straight run with mid-height rest landing ascending East -> West:
	#   Flight 1 (Lower): 12 steps, X=30.40 (Y=0.00) -> X=26.80 (Y=2.51)
	#   Mid-Landing:      X=25.60..26.80 (1.20m), top Y=2.51
	#   Flight 2 (Upper): 12 steps, X=25.60 (Y=2.51) -> X=22.00 (Y=5.02)
	# Cube_011 is a 1.268m dwarf wall from X=18.89..29.60, so add a seamless full-height plaster
	# backing wall behind the stairwell (X=21.97..29.595) and trim the remaining open West ledge.
	_add_solid_box(attic, Vector3(7.625, 3.510, 0.623), mat_wall, Vector3(25.7825, 3.025, 9.7285))
	_add_box_no_col(attic, Vector3(3.08, 0.045, 0.67), mat_wood_trim, Vector3(20.43, 1.290, 9.7285), false)
	_add_box_no_col(attic, Vector3(0.04, 3.47, 0.65), mat_wood_trim, Vector3(21.96, 3.045, 9.7285), false)

	var wall_z := 10.04
	var stair_back_z := wall_z + 0.005  # Slight 5mm inset from Cube_011 to avoid coplanar Z-fighting
	var riser_z1 := 11.355
	var riser_depth := riser_z1 - stair_back_z
	var riser_cz := (stair_back_z + riser_z1) * 0.5
	var landing_y := attic_y * 0.5  # 2.51m
	var rail_z := 11.37
	var wall_rail_z := wall_z + 0.085

	# Flight 1 (solid masonry forms East wall of storeroom) & Flight 2 (hollow walkable storeroom below!)
	_build_heritage_stair_flight_x(attic, 30.40, 26.80, 0.0, landing_y, 12, stair_back_z, riser_z1, true, false)
	_build_heritage_stair_flight_x(attic, 25.60, 22.00, landing_y, attic_y, 12, stair_back_z, riser_z1, false, true)

	# Sloped white-plaster soffit ceiling sealing the underside of hollow Flight 2
	var f2_run := 3.60
	var f2_rise := attic_y - landing_y
	var f2_len := sqrt(f2_run * f2_run + f2_rise * f2_rise)
	var f2_ang := -atan2(f2_rise, f2_run)
	var f2_nrm := Basis(Vector3.BACK, f2_ang) * Vector3.UP
	var soffit_2 := _create_box(Vector3(f2_len + 0.18, 0.16, riser_depth + 0.02), mat_wall, Vector3(23.80, landing_y + f2_rise * 0.5, riser_cz) - f2_nrm * 0.27)
	soffit_2.rotation.z = f2_ang
	attic.add_child(soffit_2)

	# Mid-Landing dark-teak decking over horizontal plastered ceiling slab (clear headroom below = 2.29m)
	_add_box_no_col(attic, Vector3(1.20, 0.17, riser_depth), mat_wall, Vector3(26.20, 2.375, riser_cz))
	_add_box_no_col(attic, Vector3(1.20, 0.05, 1.37), mat_wood_trim, Vector3(26.20, landing_y - 0.025, wall_z + 0.685))
	# Mid-landing horizontal floor/ceiling slab collider (leaves X=25.60..26.80, Y=0.0..2.29 walkable!)
	_add_collider_box(attic, Vector3(1.20, 0.22, 1.34), Vector3(26.20, landing_y - 0.11, wall_z + 0.67))

	# Flight 1 solid under-stair colliders (East side of storeroom; X=26.80 becomes East storeroom wall)
	_add_collider_box(attic, Vector3(1.40, 1.40, 1.32), Vector3(27.50, 0.70, wall_z + 0.66))   # Flight 1 upper-half (ramp >= 1.53m at X=28.20)
	_add_collider_box(attic, Vector3(1.30, 0.54, 1.32), Vector3(28.85, 0.27, wall_z + 0.66))   # Flight 1 lower-mid (ramp >= 0.63m at X=29.50)
	_add_collider_box(attic, Vector3(0.10, 2.32, 1.32), Vector3(26.85, 1.16, wall_z + 0.66))   # East storeroom interior wall closure

	# West end closure wall beneath ceiling slab (X = 22.00, Y = 0.00..4.78) + corner trim & ceiling cornice
	var west_h := attic_y - 0.24  # 4.78m
	_add_solid_box(attic, Vector3(0.06, west_h, riser_depth), mat_wall, Vector3(22.00, west_h * 0.5, riser_cz))
	_add_box_no_col(attic, Vector3(0.05, west_h, 0.05), mat_wood_trim, Vector3(21.985, west_h * 0.5, 11.37), false)
	_add_box_no_col(attic, Vector3(0.06, 0.08, 1.40), mat_wood_trim, Vector3(21.98, west_h - 0.04, wall_z + 0.70), false)

	# Hollow Storeroom South enclosing wall (Z=11.27..11.355) framed around walk-in doorway X=22.90..23.90, Y=0.0..2.02
	var sw_t := 0.085
	var sw_cz := 11.3125
	_add_solid_box(attic, Vector3(0.90, 4.18, sw_t), mat_wall, Vector3(22.45, 2.09, sw_cz))     # West pier (X=22.00..22.90)
	_add_solid_box(attic, Vector3(1.00, 1.56, sw_t), mat_wall, Vector3(23.40, 2.80, sw_cz))     # Door header (Y=2.02..3.58)
	_add_solid_box(attic, Vector3(0.85, 3.06, sw_t), mat_wall, Vector3(24.325, 1.53, sw_cz))    # East segment A (X=23.90..24.75)
	_add_solid_box(attic, Vector3(0.85, 2.48, sw_t), mat_wall, Vector3(25.175, 1.24, sw_cz))    # East segment B (X=24.75..25.60)
	_add_solid_box(attic, Vector3(1.20, 2.29, sw_t), mat_wall, Vector3(26.20, 1.145, sw_cz))    # Under Mid-Landing (X=25.60..26.80)

	# Continuous dark-teak floor baseboard along South wall (split cleanly at doorway X=22.90..23.90) & West end
	_add_box_no_col(attic, Vector3(0.90, 0.14, 0.035), mat_wood_trim, Vector3(22.45, 0.07, 11.378), false)
	_add_box_no_col(attic, Vector3(6.48, 0.14, 0.035), mat_wood_trim, Vector3(27.14, 0.07, 11.378), false)
	_add_box_no_col(attic, Vector3(0.035, 0.14, 1.36), mat_wood_trim, Vector3(21.958, 0.07, wall_z + 0.68), false)

	# Real Walk-In Storeroom Door (StorBawahTanggaDoor, swings outward +Z into corridor)
	_build_storeroom_door_and_interior(attic, parent, wall_z)

	# Outer dark-teak sloped stringer fascia (Z = 11.355..11.395, proud of plaster wall Z=11.355)
	var f_run := 3.60
	var f_rise := landing_y
	var f_len := sqrt(f_run * f_run + f_rise * f_rise)
	var f_ang := -atan2(f_rise, f_run)  # Ascending -X (West)
	var str_1 := _create_box(Vector3(f_len + 0.10, 0.22, 0.04), mat_wood_trim, Vector3(28.60, f_rise * 0.5 - 0.06, rail_z))
	str_1.rotation.z = f_ang
	attic.add_child(str_1)
	var str_mid := _create_box(Vector3(1.24, 0.22, 0.04), mat_wood_trim, Vector3(26.20, landing_y - 0.11, rail_z))
	attic.add_child(str_mid)
	var str_2 := _create_box(Vector3(f_len + 0.10, 0.22, 0.04), mat_wood_trim, Vector3(23.80, landing_y + f_rise * 0.5 - 0.06, rail_z))
	str_2.rotation.z = f_ang
	attic.add_child(str_2)

	# Wall-side dark-teak skirting trim along Cube_011 (Z = 10.055)
	var w_sk1 := _create_box(Vector3(f_len + 0.06, 0.12, 0.025), mat_wood_trim, Vector3(28.60, f_rise * 0.5 + 0.06, wall_z + 0.018))
	w_sk1.rotation.z = f_ang
	w_sk1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attic.add_child(w_sk1)
	var w_skm := _create_box(Vector3(1.22, 0.12, 0.025), mat_wood_trim, Vector3(26.20, landing_y + 0.06, wall_z + 0.018))
	w_skm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attic.add_child(w_skm)
	var w_sk2 := _create_box(Vector3(f_len + 0.06, 0.12, 0.025), mat_wood_trim, Vector3(23.80, landing_y + f_rise * 0.5 + 0.06, wall_z + 0.018))
	w_sk2.rotation.z = f_ang
	w_sk2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attic.add_child(w_sk2)

	# Carved square dark-teak newel posts along the South balustrade
	_add_newel_post(attic, Vector3(30.38, 0.00, rail_z), 1.12)
	_add_newel_post(attic, Vector3(26.80, landing_y, rail_z), 1.04)
	_add_newel_post(attic, Vector3(25.60, landing_y, rail_z), 1.04)
	_add_newel_post(attic, Vector3(22.00, attic_y, rail_z), 1.04)

	# Sloped & level South dark-teak handrails + vertical balusters + safety rail colliders
	var rh_off := 0.92
	_build_sloped_railing_segment(attic, Vector3(30.38, 0.00 + rh_off, rail_z), Vector3(26.80, landing_y + rh_off, rail_z), 21, 0.04)
	_build_sloped_railing_segment(attic, Vector3(26.80, landing_y + rh_off + 0.02, rail_z), Vector3(25.60, landing_y + rh_off + 0.02, rail_z), 6, 0.02)
	_build_sloped_railing_segment(attic, Vector3(25.60, landing_y + rh_off, rail_z), Vector3(22.00, attic_y + rh_off, rail_z), 21, 0.04)

	# Invisible safety rail colliders along South edge so players cannot walk sideways off stairs
	_add_sloped_rail_collider(attic, Vector3(30.38, 0.00, rail_z), Vector3(26.80, landing_y, rail_z), 1.18)
	_add_collider_box(attic, Vector3(1.24, 1.18, 0.08), Vector3(26.20, landing_y + 0.59, rail_z))
	_add_sloped_rail_collider(attic, Vector3(25.60, landing_y, rail_z), Vector3(22.00, attic_y, rail_z), 1.18)

	# Wall-mounted dark-teak handrail along Cube_011 with dark-metal brackets
	_build_wall_handrail(attic, Vector3(30.30, 0.00 + rh_off, wall_rail_z), Vector3(26.80, landing_y + rh_off, wall_rail_z), 4)
	_build_wall_handrail(attic, Vector3(26.80, landing_y + rh_off, wall_rail_z), Vector3(25.60, landing_y + rh_off, wall_rail_z), 2)
	_build_wall_handrail(attic, Vector3(25.60, landing_y + rh_off, wall_rail_z), Vector3(22.08, attic_y + rh_off, wall_rail_z), 4)

	# Warm brass wall sconce centered above the mid-height rest landing on Cube_011
	_add_box_no_col(attic, Vector3(0.14, 0.24, 0.025), mat_metal_dark, Vector3(26.20, 3.88, wall_z + 0.015), false)
	_add_box_no_col(attic, Vector3(0.035, 0.035, 0.14), mat_door_brass, Vector3(26.20, 3.86, wall_z + 0.09), false)
	_add_box_no_col(attic, Vector3(0.14, 0.18, 0.14), mat_lamp_indoor_s2, Vector3(26.20, 3.92, wall_z + 0.18), false)
	_add_box_no_col(attic, Vector3(0.18, 0.025, 0.18), mat_door_brass, Vector3(26.20, 4.02, wall_z + 0.18), false)

	var stair_light := OmniLight3D.new()
	stair_light.name = "AtticStairwellLight"
	stair_light.set_meta("blackout_role", "indoor_s2_out")
	stair_light.light_color = Color(0.96, 0.78, 0.50)
	stair_light.light_energy = 0.52
	stair_light.omni_range = 8.5
	stair_light.omni_attenuation = 1.5
	stair_light.shadow_enabled = false
	stair_light.distance_fade_enabled = true
	stair_light.distance_fade_begin = 14.0
	stair_light.distance_fade_length = 4.0
	stair_light.position = Vector3(26.20, 3.82, 10.35)
	attic.add_child(stair_light)

	# 3. Walkable Attic Room above the house (X: 1.0..33.0, Z: -3.0..18.0, Floor Y=5.02, Ceiling Y=7.62)
	var attic_h := 2.60
	var attic_cy := attic_y + attic_h * 0.5
	_add_solid_box(attic, Vector3(0.30, attic_h, 21.30), mat_wood_trim, Vector3(1.0, attic_cy, 7.5))
	_add_solid_box(attic, Vector3(0.30, attic_h, 21.30), mat_wood_trim, Vector3(33.0, attic_cy, 7.5))
	_add_solid_box(attic, Vector3(31.70, attic_h, 0.30), mat_wood_trim, Vector3(17.0, attic_cy, -3.0))
	_add_solid_box(attic, Vector3(31.70, attic_h, 0.30), mat_wood_trim, Vector3(17.0, attic_cy, 18.0))
	# Attic ceiling / underside of roof
	_add_solid_box(attic, Vector3(32.4, 0.25, 21.4), mat_wood, Vector3(17.0, attic_y + attic_h + 0.125, 7.5))
	# Proper hollow pitched Malaysian hipped clay-tile roof enclosing HouseAttic down to eaves fascia
	_build_pitched_hipped_roof(attic)

	# 3b. Open Attic Stairwell Rim Trim & 3-Sided Dark-Teak Balustrade (X = 22.00..27.60, Z = 10.04..11.42)
	# West edge (X = 22.00) stays completely open for stepping smoothly onto/off Flight 2.
	var open_n_z := 10.06
	var open_s_z := rail_z  # 11.37
	# Dark-teak fascia apron lining North, South, and East inner faces of the floor slab opening
	_add_box_no_col(attic, Vector3(5.60, 0.26, 0.04), mat_wood_trim, Vector3(24.80, attic_y - 0.12, 10.055))
	_add_box_no_col(attic, Vector3(5.60, 0.26, 0.04), mat_wood_trim, Vector3(24.80, attic_y - 0.12, 11.405))
	_add_box_no_col(attic, Vector3(0.04, 0.26, 1.38), mat_wood_trim, Vector3(27.585, attic_y - 0.12, 10.73))

	# Corner and mid-span carved newel posts around the 3 enclosed sides (SW corner post shared with top of Flight 2)
	_add_newel_post(attic, Vector3(22.00, attic_y, open_n_z), 1.04)
	_add_newel_post(attic, Vector3(24.80, attic_y, open_n_z), 1.04)
	_add_newel_post(attic, Vector3(27.60, attic_y, open_n_z), 1.04)
	_add_newel_post(attic, Vector3(27.60, attic_y, open_s_z), 1.04)
	_add_newel_post(attic, Vector3(24.80, attic_y, open_s_z), 1.04)

	# Upper balustrade runs (shoe rail, balusters, handrail)
	_build_level_balustrade_run(attic, Vector3(22.00, attic_y, open_n_z), Vector3(24.80, attic_y, open_n_z), 15)
	_build_level_balustrade_run(attic, Vector3(24.80, attic_y, open_n_z), Vector3(27.60, attic_y, open_n_z), 15)
	_build_level_balustrade_run(attic, Vector3(27.60, attic_y, open_n_z), Vector3(27.60, attic_y, open_s_z), 7)
	_build_level_balustrade_run(attic, Vector3(27.60, attic_y, open_s_z), Vector3(24.80, attic_y, open_s_z), 15)
	_build_level_balustrade_run(attic, Vector3(24.80, attic_y, open_s_z), Vector3(22.00, attic_y, open_s_z), 15)

	# Solid safety colliders (1.25m tall) on North, East, and South edges (West edge stays open!)
	_add_collider_box(attic, Vector3(5.68, 1.25, 0.10), Vector3(24.80, attic_y + 0.625, open_n_z))
	_add_collider_box(attic, Vector3(0.10, 1.25, 1.38), Vector3(27.60, attic_y + 0.625, (open_n_z + open_s_z) * 0.5))
	_add_collider_box(attic, Vector3(5.68, 1.25, 0.10), Vector3(24.80, attic_y + 0.625, open_s_z))

	# 3c. Secondary Emergency Escape Hatch (West Escape Wing -> Room 6 Central Hallway)
	var attic_brass := StandardMaterial3D.new()
	attic_brass.albedo_color = Color(0.76, 0.60, 0.24)
	attic_brass.metallic = 0.78
	attic_brass.roughness = 0.35
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.16, 0.16, 0.18)
	iron_mat.metallic = 0.72
	iron_mat.roughness = 0.52
	var escape_hatch := ATTIC_ESCAPE_HATCH_SCRIPT.new()
	escape_hatch.name = "AtticEscapeHatch"
	escape_hatch.position = Vector3(8.10, attic_y, 10.10)
	attic.add_child(escape_hatch)
	escape_hatch.setup("attic_escape_hatch", "Attic Escape Hatch", mat_wood, mat_wood_trim, iron_mat, attic_brass)

	# Thin visual-only weathered burlap landing rug directly under Escape Hatch on Room 6 floor
	var rug_mat := StandardMaterial3D.new()
	rug_mat.albedo_color = Color(0.32, 0.25, 0.18)
	rug_mat.roughness = 0.96
	var landing_rug := _create_box(Vector3(1.75, 0.010, 1.75), rug_mat, Vector3(8.10, 0.015, 10.10))
	landing_rug.name = "AtticHatchLandingRug"
	attic.add_child(landing_rug)

	# 3d. Detailed Attic Furnishings (trusses, partitions, 4 searchable containers, 2 wardrobes, clutter & lighting)
	var attic_furn := ATTIC_FURNISHINGS_SCRIPT.new()
	attic_furn.build(attic, mat_wood, mat_wood_trim, mat_wall)


func _add_box_no_col(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, cast_shadows: bool = true) -> MeshInstance3D:
	var mi := _create_box(size, mat, pos)
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_heritage_stair_flight_x(parent: Node3D, start_x: float, end_x: float, start_y: float, end_y: float, n_steps: int, z0: float, z1: float, flare_first: bool, hollow_under: bool = false) -> void:
	var dx := end_x - start_x
	var dy := end_y - start_y
	var run_len := absf(dx)
	var step_w := run_len / float(n_steps)
	var step_h := dy / float(n_steps)
	var dir_x := 1.0 if dx >= 0.0 else -1.0
	var base_depth := z1 - z0
	var base_cz := (z0 + z1) * 0.5
	var tread_h := 0.042

	for i in range(n_steps):
		var sx := start_x + dir_x * (float(i) + 0.5) * step_w
		var top_y := start_y + float(i + 1) * step_h
		var riser_top := top_y - tread_h
		if hollow_under:
			var r_h := step_h - tread_h
			if r_h > 0.005:
				_add_box_no_col(parent, Vector3(step_w, r_h, base_depth), mat_wall, Vector3(sx, riser_top - r_h * 0.5, base_cz), false)
		elif riser_top > 0.005:
			# Merged solid plaster riser + under-stair wall down to ground Y=0.0
			_add_box_no_col(parent, Vector3(step_w, riser_top, base_depth), mat_wall, Vector3(sx, riser_top * 0.5, base_cz))

		# Overhanging dark-teak tread slab with forward bullnose nosing toward ascent origin (-dir_x)
		var extra_fwd := 0.050 if (flare_first and i == 0) else 0.032
		var extra_south := 0.060 if (flare_first and i == 0) else 0.055
		var tread_w := step_w + extra_fwd
		var tread_d := base_depth + extra_south
		var tread_cx := sx - dir_x * (extra_fwd * 0.5)
		var tread_cz := z0 + tread_d * 0.5
		_add_box_no_col(parent, Vector3(tread_w, tread_h, tread_d), mat_wood_trim, Vector3(tread_cx, top_y - tread_h * 0.5, tread_cz))

	# Single smooth angled ramp collider aligned to the step nosing plane (width 1.30m)
	var ramp_len := sqrt(run_len * run_len + dy * dy)
	var slope := atan2(dy, run_len)
	var rot_z := slope if dx >= 0.0 else -slope
	var ramp_thick := 0.22
	var normal := Basis(Vector3.BACK, rot_z) * Vector3.UP
	var mid := Vector3((start_x + end_x) * 0.5, (start_y + end_y) * 0.5, base_cz) - normal * (ramp_thick * 0.5)

	var ramp_body := StaticBody3D.new()
	ramp_body.position = mid
	ramp_body.rotation.z = rot_z
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(ramp_len, ramp_thick, 1.30)
	cs.shape = bs
	ramp_body.add_child(cs)
	parent.add_child(ramp_body)


func _build_storeroom_door_and_interior(attic: Node3D, main_node: Node3D, wall_z: float) -> void:
	var floor_y := 0.015
	# Dark-teak doorframe casing around X = 22.90..23.90, Y = 0.015..2.02
	var jamb_w := 0.05
	var header_h := 0.06
	var frame_d := 0.14
	var frame_cz := 11.335
	_add_box_no_col(attic, Vector3(jamb_w, 2.005, frame_d), mat_wood_trim, Vector3(22.925, floor_y + 1.0025, frame_cz), false)
	_add_box_no_col(attic, Vector3(jamb_w, 2.005, frame_d), mat_wood_trim, Vector3(23.875, floor_y + 1.0025, frame_cz), false)
	_add_box_no_col(attic, Vector3(1.04, header_h, frame_d + 0.02), mat_wood_trim, Vector3(23.40, floor_y + 2.005 + header_h * 0.5, frame_cz), false)

	# Outward-swinging unlocked wooden Storeroom Door (hinge at X=22.95, Z=11.355; swing_dir=-1.0 opens +Z outward)
	var stor_door = HOUSE_DOOR_SCRIPT.new()
	stor_door.name = "StorBawahTanggaDoor"
	stor_door.position = Vector3(22.95, floor_y, 11.355)
	stor_door.rotation.y = 0.0
	attic.add_child(stor_door)
	stor_door.setup_wood_swing(0.90, 1.97, -1.0, "Storeroom Door", mat_wood, mat_wood_trim, mat_door_brass, false)

	# Hanging Wall Cabinet #1 (Main, X = 22.85..24.05, Y = 1.38..2.12, Z = 10.045..10.48)
	# Houses the hidden steel combination safe bolted to Cube_011 inside!
	var c1_x := 23.45
	var c1_w := 1.20
	var c1_h := 0.74
	var c1_d := 0.435
	var c1_y0 := 1.38
	var c1_z0 := wall_z + 0.005
	var ct := 0.032
	_add_solid_box(attic, Vector3(c1_w, ct, c1_d), mat_wood_trim, Vector3(c1_x, c1_y0 + ct * 0.5, c1_z0 + c1_d * 0.5))
	_add_solid_box(attic, Vector3(c1_w, ct, c1_d), mat_wood_trim, Vector3(c1_x, c1_y0 + c1_h - ct * 0.5, c1_z0 + c1_d * 0.5))
	_add_solid_box(attic, Vector3(ct, c1_h - ct * 2.0, c1_d), mat_wood_trim, Vector3(c1_x - c1_w * 0.5 + ct * 0.5, c1_y0 + c1_h * 0.5, c1_z0 + c1_d * 0.5))
	_add_solid_box(attic, Vector3(ct, c1_h - ct * 2.0, c1_d), mat_wood_trim, Vector3(c1_x + c1_w * 0.5 - ct * 0.5, c1_y0 + c1_h * 0.5, c1_z0 + c1_d * 0.5))
	_add_box_no_col(attic, Vector3(c1_w - ct * 2.0, c1_h - ct * 2.0, 0.02), mat_wood, Vector3(c1_x, c1_y0 + c1_h * 0.5, c1_z0 + 0.01), false)

	var cab_doors := HANGING_CABINET_DOORS_SCRIPT.new()
	cab_doors.name = "StorMainCabinetDoors"
	cab_doors.position = Vector3(c1_x, c1_y0 + ct, c1_z0 + c1_d + 0.004)
	attic.add_child(cab_doors)
	cab_doors.setup(c1_w - ct * 2.0, c1_h - ct * 2.0, mat_wood, mat_wood_trim, mat_door_brass)

	# Steel Combination Safe bolted inside Hanging Wall Cabinet #1
	var wall_safe := UNDER_STAIR_SAFE_SCRIPT.new()
	wall_safe.name = "UnderStairSafe"
	wall_safe.position = Vector3(c1_x, c1_y0 + ct + 0.005, c1_z0 + 0.21)
	attic.add_child(wall_safe)
	wall_safe.setup("4827")

	# Hanging Wall Cabinet #2 (Secondary static storeroom cabinet + dusty jars, X = 24.45..25.55)
	_add_solid_box(attic, Vector3(1.10, 0.66, 0.36), mat_wood, Vector3(25.00, 1.81, c1_z0 + 0.18))
	_add_box_no_col(attic, Vector3(1.14, 0.04, 0.38), mat_wood_trim, Vector3(25.00, 2.15, c1_z0 + 0.19), false)
	_add_box_no_col(attic, Vector3(1.06, 0.03, 0.30), mat_wood_trim, Vector3(25.00, 1.24, c1_z0 + 0.15), false)
	_add_box_no_col(attic, Vector3(0.16, 0.18, 0.16), mat_metal_dark, Vector3(24.75, 1.345, c1_z0 + 0.16), false)
	_add_box_no_col(attic, Vector3(0.14, 0.14, 0.14), mat_shack_shelf_wood, Vector3(25.25, 1.325, c1_z0 + 0.16), false)

	# Low wooden crate in East end holding the locked Supply Stash Case
	_add_solid_box(attic, Vector3(0.96, 0.50, 0.62), mat_shack_shelf_wood, Vector3(26.10, floor_y + 0.25, c1_z0 + 0.31))
	_add_box_no_col(attic, Vector3(0.42, 0.30, 0.36), mat_wood_trim, Vector3(22.40, floor_y + 0.15, c1_z0 + 0.22), false)

	var supply_case := UNDER_STAIR_SUPPLY_CASE_SCRIPT.new()
	supply_case.name = "UnderStairSupplyCase"
	supply_case.position = Vector3(26.10, floor_y + 0.50, c1_z0 + 0.31)
	attic.add_child(supply_case)
	supply_case.setup()

	# Dim overhead dangling storeroom bulb
	_add_box_no_col(attic, Vector3(0.03, 0.16, 0.03), mat_metal_dark, Vector3(24.20, 2.38, 10.68), false)
	_add_box_no_col(attic, Vector3(0.10, 0.08, 0.10), mat_lamp_indoor_s2, Vector3(24.20, 2.28, 10.68), false)
	var stor_lt := OmniLight3D.new()
	stor_lt.name = "StorRoomLight"
	stor_lt.set_meta("blackout_role", "indoor_s2_out")
	stor_lt.position = Vector3(24.20, 2.20, 10.68)
	stor_lt.light_color = Color(0.96, 0.78, 0.50)
	stor_lt.light_energy = 0.50
	stor_lt.omni_range = 5.5
	stor_lt.omni_attenuation = 1.6
	stor_lt.shadow_enabled = false
	stor_lt.distance_fade_enabled = true
	stor_lt.distance_fade_begin = 12.0
	stor_lt.distance_fade_length = 4.0
	attic.add_child(stor_lt)

	# Attach UV-only scattered code clues controller outside batched static roots
	var old_clues := main_node.get_node_or_null("UvSafeClues")
	if old_clues:
		main_node.remove_child(old_clues)
		old_clues.queue_free()
	var clues := UV_SAFE_CLUES_SCRIPT.new()
	clues.name = "UvSafeClues"
	main_node.add_child(clues)


func _build_secret_cellar_chamber(cellar: Node3D, floor_y: float, ceil_y: float, wall_h: float) -> void:
	var chamber_cy := floor_y + wall_h * 0.5
	# Damp concrete chamber: X = -3.60..2.00, Z = 11.20..17.20
	_add_solid_box(cellar, Vector3(5.60, 0.26, 6.00), mat_cellar_floor, Vector3(-0.80, floor_y - 0.13, 14.20))
	_add_solid_box(cellar, Vector3(5.60, 0.30, 6.00), mat_cellar_wall, Vector3(-0.80, ceil_y + 0.15, 14.20))
	_add_solid_box(cellar, Vector3(0.32, wall_h, 6.32), mat_cellar_wall, Vector3(-3.60, chamber_cy, 14.20))
	_add_solid_box(cellar, Vector3(5.44, wall_h, 0.32), mat_cellar_wall, Vector3(-0.80, chamber_cy, 11.20))
	_add_solid_box(cellar, Vector3(5.44, wall_h, 0.32), mat_cellar_wall, Vector3(-0.80, chamber_cy, 17.20))

	# Dark teak ancestral ritual altar table
	var tbl_x := -1.65
	var tbl_z := 14.20
	_add_solid_box(cellar, Vector3(1.06, 0.06, 1.80), mat_wood_trim, Vector3(tbl_x, floor_y + 0.79, tbl_z))
	for lx in [-0.44, 0.44]:
		for lz in [-0.78, 0.78]:
			_add_box_no_col(cellar, Vector3(0.08, 0.76, 0.08), mat_wood_trim, Vector3(tbl_x + lx, floor_y + 0.38, tbl_z + lz), false)

	# Weathered yellow cloth runner (kain kuning)
	var mat_kuning := StandardMaterial3D.new()
	mat_kuning.albedo_color = Color(0.76, 0.58, 0.14)
	mat_kuning.roughness = 0.90
	_add_box_no_col(cellar, Vector3(0.78, 0.015, 1.94), mat_kuning, Vector3(tbl_x, floor_y + 0.825, tbl_z), false)

	# Brass kemenyan incense bowl with dim glowing ember
	var mat_ember := StandardMaterial3D.new()
	mat_ember.albedo_color = Color(0.95, 0.28, 0.08)
	mat_ember.emission_enabled = true
	mat_ember.emission = Color(0.98, 0.32, 0.08)
	mat_ember.emission_energy_multiplier = 2.0
	_add_box_no_col(cellar, Vector3(0.20, 0.10, 0.20), mat_door_brass, Vector3(tbl_x, floor_y + 0.88, tbl_z), false)
	_add_box_no_col(cellar, Vector3(0.12, 0.03, 0.12), mat_ember, Vector3(tbl_x, floor_y + 0.94, tbl_z), false)

	# 4 melted wax candles with warm flame tips
	var mat_wax := StandardMaterial3D.new()
	mat_wax.albedo_color = Color(0.86, 0.82, 0.70)
	mat_wax.roughness = 0.78
	for cz_off in [-0.66, 0.66]:
		for cx_off in [-0.28, 0.28]:
			var ch := 0.18 if (cx_off < 0.0) else 0.14
			_add_box_no_col(cellar, Vector3(0.045, ch, 0.045), mat_wax, Vector3(tbl_x + cx_off, floor_y + 0.83 + ch * 0.5, tbl_z + cz_off), false)
			_add_box_no_col(cellar, Vector3(0.024, 0.045, 0.024), mat_lamp_glow, Vector3(tbl_x + cx_off, floor_y + 0.83 + ch + 0.024, tbl_z + cz_off), false)

	# Eerie painted dark ritual tally marks on West wall behind table
	var mat_mark := StandardMaterial3D.new()
	mat_mark.albedo_color = Color(0.28, 0.06, 0.06)
	mat_mark.roughness = 0.96
	for mi in range(5):
		_add_box_no_col(cellar, Vector3(0.02, 0.52, 0.045), mat_mark, Vector3(-3.42, floor_y + 1.48, tbl_z - 0.36 + float(mi) * 0.18), false)
	_add_box_no_col(cellar, Vector3(0.02, 0.045, 0.96), mat_mark, Vector3(-3.42, floor_y + 1.48, tbl_z), false)

	# Interactive readable journal page on table
	var note := LORE_NOTE_PROP_SCRIPT.new()
	note.name = "SecretCellarLoreNote"
	note.position = Vector3(tbl_x + 0.22, floor_y + 0.832, tbl_z - 0.30)
	cellar.add_child(note)
	note.setup()

	var sc_lt := OmniLight3D.new()
	sc_lt.name = "SecretCellarLight"
	sc_lt.position = Vector3(tbl_x + 0.15, floor_y + 1.75, tbl_z)
	sc_lt.light_color = Color(1.0, 0.68, 0.34)
	sc_lt.light_energy = 0.62
	sc_lt.omni_range = 7.0
	sc_lt.omni_attenuation = 1.5
	sc_lt.shadow_enabled = false
	sc_lt.distance_fade_enabled = true
	sc_lt.distance_fade_begin = 14.0
	sc_lt.distance_fade_length = 4.0
	cellar.add_child(sc_lt)


func _add_newel_post(parent: Node3D, base_pos: Vector3, height: float) -> void:
	# Square dark-teak shaft
	_add_box_no_col(parent, Vector3(0.11, height, 0.11), mat_wood_trim, base_pos + Vector3(0.0, height * 0.5, 0.0))
	# Wider base plinth collar
	_add_box_no_col(parent, Vector3(0.145, 0.14, 0.145), mat_wood_trim, base_pos + Vector3(0.0, 0.07, 0.0), false)
	# Neck molding ring
	_add_box_no_col(parent, Vector3(0.13, 0.035, 0.13), mat_wood_trim, base_pos + Vector3(0.0, height - 0.08, 0.0), false)
	# Tiered stepped cap
	_add_box_no_col(parent, Vector3(0.14, 0.035, 0.14), mat_wood_trim, base_pos + Vector3(0.0, height + 0.0175, 0.0), false)
	_add_box_no_col(parent, Vector3(0.095, 0.030, 0.095), mat_wood_trim, base_pos + Vector3(0.0, height + 0.050, 0.0), false)


func _build_sloped_railing_segment(parent: Node3D, start_top: Vector3, end_top: Vector3, n_balusters: int, bot_clearance: float) -> void:
	var diff := end_top - start_top
	var run_len := absf(diff.x)
	var dy := diff.y
	var seg_len := sqrt(run_len * run_len + dy * dy)
	var ang := -atan2(dy, run_len) if diff.x < 0.0 else atan2(dy, run_len)
	var rail := _create_box(Vector3(seg_len + 0.04, 0.055, 0.065), mat_wood_trim, (start_top + end_top) * 0.5)
	rail.rotation.z = ang
	parent.add_child(rail)

	for i in range(n_balusters):
		var t := float(i + 1) / float(n_balusters + 1)
		var pt := start_top.lerp(end_top, t)
		var bal_h := 0.92 - bot_clearance
		var bal := _create_box(Vector3(0.036, bal_h, 0.036), mat_wood_trim, Vector3(pt.x, pt.y - 0.025 - bal_h * 0.5, pt.z))
		bal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(bal)


func _add_sloped_rail_collider(parent: Node3D, start_floor: Vector3, end_floor: Vector3, height: float) -> void:
	var diff := end_floor - start_floor
	var run_len := absf(diff.x)
	var seg_len := sqrt(run_len * run_len + diff.y * diff.y)
	var ang := -atan2(diff.y, run_len) if diff.x < 0.0 else atan2(diff.y, run_len)
	var mid := (start_floor + end_floor) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
	var body := StaticBody3D.new()
	body.position = mid
	body.rotation.z = ang
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(seg_len, height, 0.08)
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _build_wall_handrail(parent: Node3D, start_pos: Vector3, end_pos: Vector3, n_brackets: int) -> void:
	var diff := end_pos - start_pos
	var run_len := absf(diff.x)
	var seg_len := sqrt(run_len * run_len + diff.y * diff.y)
	var ang := -atan2(diff.y, run_len) if diff.x < 0.0 else atan2(diff.y, run_len)
	var rail := _create_box(Vector3(seg_len + 0.04, 0.048, 0.052), mat_wood_trim, (start_pos + end_pos) * 0.5)
	rail.rotation.z = ang
	rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(rail)
	for i in range(n_brackets):
		var t := float(i + 1) / float(n_brackets + 1) if n_brackets > 1 else 0.5
		var pt := start_pos.lerp(end_pos, t)
		_add_box_no_col(parent, Vector3(0.032, 0.055, 0.08), mat_metal_dark, Vector3(pt.x, pt.y - 0.035, pt.z - 0.045), false)


func _build_level_balustrade_run(parent: Node3D, p0: Vector3, p1: Vector3, n_balusters: int) -> void:
	var diff := p1 - p0
	var length := diff.length()
	var mid := (p0 + p1) * 0.5
	var yaw := atan2(diff.z, diff.x)
	# Bottom shoe rail & top handrail
	var shoe := _create_box(Vector3(length, 0.05, 0.065), mat_wood_trim, Vector3(mid.x, mid.y + 0.025, mid.z))
	shoe.rotation.y = -yaw
	shoe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(shoe)
	var hand := _create_box(Vector3(length, 0.055, 0.065), mat_wood_trim, Vector3(mid.x, mid.y + 0.96, mid.z))
	hand.rotation.y = -yaw
	parent.add_child(hand)
	# Vertical balusters
	for i in range(n_balusters):
		var t := float(i + 1) / float(n_balusters + 1)
		var pt := p0.lerp(p1, t)
		_add_box_no_col(parent, Vector3(0.036, 0.89, 0.036), mat_wood_trim, Vector3(pt.x, pt.y + 0.49, pt.z), false)


func _build_foliage(parent: Node3D) -> void:
	var foliage_root := Node3D.new()
	foliage_root.name = "TropicalFoliage"
	parent.add_child(foliage_root)

	# Tree positions along the 100m path (flanking both left and right sides)
	var path_trees := [
		Vector3(GATE_CENTER_X - PATH_WIDTH * 0.5 - 3.8, 0.0, -38.0),
		Vector3(GATE_CENTER_X + PATH_WIDTH * 0.5 + 4.2, 0.0, -48.0),
		Vector3(GATE_CENTER_X - PATH_WIDTH * 0.5 - 4.5, 0.0, -68.0),
		Vector3(GATE_CENTER_X + PATH_WIDTH * 0.5 + 3.9, 0.0, -78.0),
		Vector3(GATE_CENTER_X - PATH_WIDTH * 0.5 - 4.2, 0.0, -98.0),
		Vector3(GATE_CENTER_X + PATH_WIDTH * 0.5 + 4.5, 0.0, -108.0),
		Vector3(GATE_CENTER_X - PATH_WIDTH * 0.5 - 5.0, 0.0, -118.0),
	]

	# Tree positions surrounding the exterior perimeter wall
	var perimeter_trees := [
		# Outside Left Wall (X = -23.0)
		Vector3(-23.0, 0.0, -20.0),
		Vector3(-24.5, 0.0, -5.0),
		Vector3(-23.8, 0.0, 10.0),
		Vector3(-24.0, 0.0, 25.0),
		# Outside Right Wall (X = +55.0)
		Vector3(55.0, 0.0, -18.0),
		Vector3(56.5, 0.0, -2.0),
		Vector3(55.8, 0.0, 14.0),
		Vector3(56.2, 0.0, 28.0),
		# Outside Back Wall (Z = +40.0)
		Vector3(-10.0, 0.0, 40.0),
		Vector3(4.0, 0.0, 42.0),
		Vector3(28.0, 0.0, 41.5),
		Vector3(42.0, 0.0, 40.8),
	]

	for pos in path_trees:
		_create_coconut_palm(foliage_root, pos)
		_create_banana_bush(foliage_root, pos + Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5)))

	for pos in perimeter_trees:
		_create_coconut_palm(foliage_root, pos)


static var _nature_cache: Dictionary = {}
static var _tex_wall_mold_s1: Texture2D = null
static var _tex_wall_mold_s2: Texture2D = null
static var _tex_floor_grime_s1: ImageTexture = null
static var _tex_floor_grime_s2: ImageTexture = null


static func _load_nature_scene(file_name: String) -> PackedScene:
	var full := "res://assets/props/psx/nature/" + file_name
	if _nature_cache.has(full):
		return _nature_cache[full] as PackedScene
	if not ResourceLoader.exists(full):
		return null
	var sc := ResourceLoader.load(full) as PackedScene
	if sc:
		_nature_cache[full] = sc
	return sc


static func _prep_psx_foliage(root: Node, alpha_cutout: bool = true) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						var mname := dup.resource_name.to_lower()
						var is_leaf := alpha_cutout and ("branch" in mname or "grass" in mname or "leaf" in mname or dup.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
						if is_leaf:
							dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
							dup.alpha_scissor_threshold = 0.42
							dup.cull_mode = BaseMaterial3D.CULL_DISABLED
						mi.set_surface_override_material(si, dup)
		for ch in cur.get_children():
			stack.append(ch)


func _create_coconut_palm(parent: Node3D, pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)

	var h_seed := int(absf(pos.x * 73.0 + pos.z * 139.0))
	var variants := [
		{"glb": "tree_a.glb", "scale": 0.78},
		{"glb": "tree_b.glb", "scale": 0.58},
		{"glb": "tree_tall.glb", "scale": 0.56},
	]
	var pick: Dictionary = variants[h_seed % variants.size()]
	var sc := _load_nature_scene(str(pick["glb"]))
	if sc != null:
		var inst := sc.instantiate() as Node3D
		if inst != null:
			var s := float(pick["scale"]) * lerpf(0.92, 1.12, float(h_seed % 17) / 16.0)
			inst.scale = Vector3(s, s, s)
			inst.rotation_degrees.y = float((h_seed * 47) % 360)
			tree.add_child(inst)
			_prep_psx_foliage(inst, true)
			# Subtle base rock / grass accent around driveway & perimeter trees
			var r_sc := _load_nature_scene("rock_a.glb" if (h_seed % 2 == 0) else "rock_b.glb")
			if r_sc != null and (h_seed % 3 == 0):
				var rock := r_sc.instantiate() as Node3D
				if rock != null:
					rock.position = Vector3(1.15, -0.08, 0.75).rotated(Vector3.UP, deg_to_rad(float(h_seed % 360)))
					rock.scale = Vector3.ONE * 0.42
					rock.rotation_degrees.y = float((h_seed * 23) % 360)
					tree.add_child(rock)
					_prep_psx_foliage(rock, false)
			return

	# Fallback procedural palm if nature GLB is unavailable
	var trunk_mat := mat_wood_trim
	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.18, 0.32, 0.14)
	frond_mat.roughness = 0.85

	var h := 8.5 + randf_range(-1.0, 1.5)
	var lean := randf_range(3.0, 8.0)
	var trunk := _create_box(Vector3(0.38, h, 0.38), trunk_mat, Vector3(0.0, h * 0.5, 0.0))
	trunk.rotation_degrees.z = lean
	tree.add_child(trunk)

	var crown_y := h
	for i in range(8):
		var ang := i * 45.0 + randf_range(-8.0, 8.0)
		var frond := _create_box(Vector3(0.45, 0.08, 3.2), frond_mat, Vector3(0.0, crown_y, 1.5))
		frond.rotation_degrees.y = ang
		frond.rotation_degrees.x = -24.0 + randf_range(-4.0, 4.0)
		tree.add_child(frond)


func _create_banana_bush(parent: Node3D, pos: Vector3) -> void:
	var bush := Node3D.new()
	bush.position = pos
	parent.add_child(bush)

	var h_seed := int(absf(pos.x * 59.0 + pos.z * 97.0))
	var g_sc := _load_nature_scene("grass_b.glb" if (h_seed % 2 == 0) else "grass_a.glb")
	if g_sc != null:
		var grass := g_sc.instantiate() as Node3D
		if grass != null:
			var gs := 0.85 if (h_seed % 2 == 0) else 1.25
			grass.scale = Vector3(gs, gs, gs)
			grass.rotation_degrees.y = float((h_seed * 31) % 360)
			bush.add_child(grass)
			_prep_psx_foliage(grass, true)
		var b_sc := _load_nature_scene("bush_branch.glb")
		if b_sc != null and (h_seed % 2 == 0):
			var br := b_sc.instantiate() as Node3D
			if br != null:
				br.scale = Vector3(0.42, 0.42, 0.42)
				br.position = Vector3(0.0, -0.05, 0.0)
				br.rotation_degrees.y = float((h_seed * 71) % 360)
				bush.add_child(br)
				_prep_psx_foliage(br, true)
		return

	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.25, 0.44, 0.18)
	leaf_mat.roughness = 0.8

	for i in range(5):
		var ang := i * 72.0
		var leaf := _create_box(Vector3(0.40, 0.04, 1.6), leaf_mat, Vector3(0.0, 0.8, 0.7))
		leaf.rotation_degrees.y = ang
		leaf.rotation_degrees.x = -32.0
		bush.add_child(leaf)


# ==============================================================================
# 5. MOOD LIGHTING & ATMOSPHERE
# ==============================================================================
func _setup_mood_lighting(parent: Node3D) -> void:
	var we: WorldEnvironment = parent.get_node_or_null("WorldEnvironment")
	if we and we.environment:
		var env := we.environment
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.012, 0.016, 0.024)
		env.fog_enabled = true
		env.fog_light_color = Color(0.03, 0.04, 0.07)
		env.fog_density = 0.009
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.12, 0.15, 0.22)
		env.ambient_light_energy = 0.55

	var moon: DirectionalLight3D = parent.get_node_or_null("DirectionalLight3D")
	if moon:
		moon.visible = true
		moon.light_color = Color(0.68, 0.78, 0.95)
		moon.light_energy = 0.45
		moon.shadow_enabled = true
		moon.rotation_degrees = Vector3(-45.0, 35.0, 0.0)

	if not Engine.is_editor_hint() and not parent.has_node("HorrorAmbienceController"):
		var amb_ctrl := HORROR_AMBIENCE_SCRIPT.new()
		amb_ctrl.name = "HorrorAmbienceController"
		parent.add_child(amb_ctrl)


# ==============================================================================
# HELPER: Primitive Box Creator & House Doors Builder
# ==============================================================================
func _disable_all_colliders_recursive(node: Node) -> void:
	for c in node.get_children():
		if c is CollisionShape3D:
			c.disabled = true
		elif c is CollisionObject3D:
			c.collision_layer = 0
			c.collision_mask = 0
		if c.get_child_count() > 0:
			_disable_all_colliders_recursive(c)


func _build_house_doors(parent: Node3D) -> void:
	var old := parent.get_node_or_null("HouseDoors")
	if old:
		parent.remove_child(old)
		old.queue_free()

	# Hide obsolete static Room 2 & Room 8 props and trim garage roof flush with East wall (X = 40.05)
	for furn_root_name in ["HouseFurniture", "DecorationsRoot"]:
		var furn_root := parent.get_node_or_null(furn_root_name)
		if furn_root:
			var rm2 := furn_root.get_node_or_null("Room2_Bathroom")
			if rm2:
				for prop_name in ["ClothCurtainDoorway", "AccordionBiFoldDoor"]:
					var static_prop := rm2.get_node_or_null(prop_name)
					if static_prop:
						if static_prop is Node3D:
							static_prop.visible = false
						_disable_all_colliders_recursive(static_prop)
			var rm8 := furn_root.get_node_or_null("Room8_GuestLivingRoom")
			if rm8:
				var df := rm8.get_node_or_null("DoorFrame")
				if df:
					if df is Node3D:
						df.visible = false
					_disable_all_colliders_recursive(df)
			var gar := furn_root.get_node_or_null("Exterior_RoofedGarage") as Node3D
			if gar:
				for ch in gar.get_children():
					if ch is MeshInstance3D:
						var r_mi := ch as MeshInstance3D
						if r_mi.mesh is BoxMesh and r_mi.position.y > 2.5:
							var bm := (r_mi.mesh as BoxMesh).duplicate() as BoxMesh
							bm.size.x = 5.65
							bm.size.z = 9.65
							r_mi.mesh = bm
							r_mi.position.x = 42.875 - gar.position.x
							r_mi.position.z = -8.225 - gar.position.z
						elif r_mi.mesh is BoxMesh and r_mi.position.y < 0.1 and (r_mi.mesh as BoxMesh).size.z > 6.0:
							var fm := (r_mi.mesh as BoxMesh).duplicate() as BoxMesh
							fm.size.x = 5.20
							fm.size.z = 9.20
							r_mi.mesh = fm
							r_mi.position.x = 42.65 - gar.position.x
							r_mi.position.z = -8.10 - gar.position.z

	var doors_root := Node3D.new()
	doors_root.name = "HouseDoors"
	parent.add_child(doors_root)

	var y_floor := 0.01

	# --- 1. Two Wide Front Openings: Inner Sliding Glass + Outer Locked White Sliding Grille ---
	_build_wide_sliding_exit(doors_root, "Ext_FrontLiving", 7.700, 12.967, -10.52, -11.12, y_floor, 3.102, ["F", "<S", "S>", "F"], mat_door_grille_white, "key_grille_living", "Living Grille Key")
	_build_wide_sliding_exit(doors_root, "Ext_FrontGuest", 18.357, 25.039, -10.52, -11.12, y_floor, 3.256, ["F", "<S", "S>", "F"], mat_door_grille_white, "key_grille_guest", "Guest Grille Key")

	# --- 2. Three Standard Exterior Openings: Inner Door + Outer Locked Security Grille ---
	_build_standard_double_exit(doors_root, "Ext_PorchSide", false, -13.533, -11.920, 27.42, 27.07, y_floor, 2.603, 1.0, -1.0, "Front Side Door", null, null, null, null, 0, false, "key_grille_porch", "Porch Side Key")
	_build_standard_double_exit(doors_root, "Ext_EastSide", false, -6.864, -5.252, 39.66, 40.05, y_floor, 2.603, 1.0, -1.0, "Garage Side Door", mat_door_cream, mat_door_cream_trim, mat_door_grille_white, mat_door_flower_glass, 4, true, "key_grille_garage", "Garage Grille Key")
	_build_standard_double_exit(doors_root, "Ext_BackKitchen", true, 34.850, 36.463, 22.80, 23.42, y_floor, 2.603, 1.0, -1.0, "Back Door", mat_door_green_ext, mat_door_green_ext_trim, mat_door_grille_white, mat_door_flower_glass, 4, false, "key_grille_kitchen", "Back Door Key")

	# --- 3. Interior Ground-Floor Doors & Room 2 Doorways (All Unlocked) ---
	_build_interior_wood_door(doors_root, "Int_Room1_Master", false, -3.830, -2.217, 4.018, 0.28, y_floor, 2.603, 1.0, mat_door_green_int, mat_door_green_int_trim, true)
	_build_interior_wood_door(doors_root, "Int_Room3_Bedroom", false, 5.493, 7.106, 3.933, 0.43, y_floor, 2.603, -1.0)
	_build_interior_wood_door(doors_root, "Int_Room5_Suite", false, 15.942, 17.554, 3.976, 0.31, y_floor, 2.603, -1.0)
	_build_interior_pvc_door(doors_root, "Int_Room4_Bath", false, 12.434, 14.047, -2.391, 0.38, y_floor, 2.603, -1.0, mat_door_pvc_blue, mat_door_pvc_blue_trim, mat_door_chrome, "Toilet Door")
	_build_interior_pvc_door(doors_root, "Int_BackLeft_Room", false, 16.377, 17.990, -2.391, 0.38, y_floor, 2.603, 1.0, mat_door_pvc_blue, mat_door_pvc_blue_trim, mat_door_chrome, "Toilet Door", true)
	_build_interior_wood_door(doors_root, "Int_Room12_West", false, 15.942, 17.554, 9.459, 0.33, y_floor, 2.603, 1.0)
	_build_interior_accordion_door(doors_root, "Int_Room12_East", false, 19.579, 21.191, 17.688, 0.56, y_floor, 2.603, mat_door_fold_brown, mat_door_fold_brown_seam, mat_door_fold_brown_seam, mat_door_fold_brown_seam, mat_door_brass, "Folding Door")
	_build_interior_bifold_door(doors_root, "Int_Room14_Toilet", true, 18.456, 20.069, 18.366, 0.28, y_floor, 2.603, -1.0, mat_door_bifold_white_frame, mat_door_bifold_white_panel, mat_door_chrome, mat_door_chrome, "Toilet Door")
	_build_interior_wood_door(doors_root, "Int_Room15_Bedroom", true, 22.949, 24.562, 15.408, 0.32, y_floor, 2.603, -1.0)
	_build_interior_curtain_door(doors_root, "Int_Room2_Curtain", true, -2.190, -0.577, -0.919, 0.58, y_floor, 2.603, mat_door_curtain_blue, mat_door_chrome, mat_door_white, "Blue Curtain")
	_build_interior_accordion_door(doors_root, "Int_Room2_BathDoor", false, 1.089, 2.702, 4.033, 0.26, y_floor, 2.603, mat_door_fold_cream, mat_door_fold_cream_seam, mat_door_fold_cream, mat_door_chrome, mat_door_chrome, "Toilet Folding Door")


func _add_door_casing(container: Node3D, origin: Vector3, rot_y: float, total_w: float, total_h: float, wall_depth: float, jamb_w: float, header_h: float, mat: Material, with_sill: bool = false) -> Node3D:
	var casing := StaticBody3D.new()
	casing.name = "Casing"
	casing.position = origin
	casing.rotation.y = rot_y
	casing.collision_layer = 1
	casing.collision_mask = 0
	container.add_child(casing)

	var parts := [
		{"sz": Vector3(jamb_w, total_h, wall_depth), "pos": Vector3(jamb_w * 0.5, total_h * 0.5, 0.0)},
		{"sz": Vector3(jamb_w, total_h, wall_depth), "pos": Vector3(total_w - jamb_w * 0.5, total_h * 0.5, 0.0)},
		{"sz": Vector3(maxf(0.05, total_w - jamb_w * 2.0), header_h, wall_depth), "pos": Vector3(total_w * 0.5, total_h - header_h * 0.5, 0.0)},
	]
	if with_sill:
		parts.append({"sz": Vector3(maxf(0.05, total_w - jamb_w * 2.0), 0.025, wall_depth), "pos": Vector3(total_w * 0.5, 0.0125, 0.0)})

	for p in parts:
		casing.add_child(_create_box(p["sz"], mat, p["pos"]))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = p["sz"]
		cs.shape = bs
		cs.position = p["pos"]
		casing.add_child(cs)
	return casing


func _build_fixed_glass_panel(parent: Node3D, panel_name: String, origin: Vector3, width: float, height: float) -> void:
	var body := StaticBody3D.new()
	body.name = panel_name
	body.position = origin
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.055)
	cs.shape = bs
	cs.position = Vector3(width * 0.5, height * 0.5, 0.0)
	body.add_child(cs)

	var rail := 0.06
	var fd := 0.046
	var st_h := maxf(0.2, height - rail * 2.1)
	var st_y := rail * 1.1 + st_h * 0.5
	body.add_child(_create_box(Vector3(width, rail, fd), mat_door_alu, Vector3(width * 0.5, height - rail * 0.5, 0.0)))
	body.add_child(_create_box(Vector3(width, rail * 1.1, fd), mat_door_alu, Vector3(width * 0.5, rail * 0.55, 0.0)))
	body.add_child(_create_box(Vector3(rail, st_h, fd), mat_door_alu, Vector3(rail * 0.5, st_y, 0.0)))
	body.add_child(_create_box(Vector3(rail, st_h, fd), mat_door_alu, Vector3(width - rail * 0.5, st_y, 0.0)))
	body.add_child(_create_box(Vector3(width - rail * 2.0, 0.036, fd * 0.85), mat_door_alu, Vector3(width * 0.5, 1.02, 0.0)))
	body.add_child(_create_box(Vector3(maxf(0.1, width - rail * 2.0), st_h, 0.014), mat_door_glass_tinted, Vector3(width * 0.5, st_y, 0.0)))


func _build_fixed_grille_panel(parent: Node3D, panel_name: String, origin: Vector3, width: float, height: float, grille_mat: Material = null) -> void:
	var g_mat: Material = grille_mat if grille_mat != null else mat_door_grille
	var body := StaticBody3D.new()
	body.name = panel_name
	body.position = origin
	body.collision_layer = 1
	body.collision_mask = 0
	parent.add_child(body)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.055)
	cs.shape = bs
	cs.position = Vector3(width * 0.5, height * 0.5, 0.0)
	body.add_child(cs)

	var bar := 0.042
	var bd := 0.040
	var inner_h := maxf(0.2, height - bar * 2.0)
	body.add_child(_create_box(Vector3(width, bar, bd), g_mat, Vector3(width * 0.5, height - bar * 0.5, 0.0)))
	body.add_child(_create_box(Vector3(width, bar, bd), g_mat, Vector3(width * 0.5, bar * 0.5, 0.0)))
	body.add_child(_create_box(Vector3(bar, inner_h, bd), g_mat, Vector3(bar * 0.5, height * 0.5, 0.0)))
	body.add_child(_create_box(Vector3(bar, inner_h, bd), g_mat, Vector3(width - bar * 0.5, height * 0.5, 0.0)))
	body.add_child(_create_box(Vector3(maxf(0.1, width - bar * 2.0), 0.035, bd * 0.85), g_mat, Vector3(width * 0.5, 0.55, 0.0)))
	body.add_child(_create_box(Vector3(maxf(0.1, width - bar * 2.0), 0.045, bd * 0.85), g_mat, Vector3(width * 0.5, 1.05, 0.0)))

	var span := maxf(0.2, width - bar * 2.0)
	var n_bars := maxi(3, int(round(span / 0.14)) - 1)
	var step := span / float(n_bars + 1)
	for i in range(1, n_bars + 1):
		body.add_child(_create_box(Vector3(0.022, inner_h, 0.022), g_mat, Vector3(bar + float(i) * step, height * 0.5, 0.0)))


func _build_wide_sliding_exit(parent: Node3D, exit_name: String, x_min: float, x_max: float, z_inner: float, z_outer: float, y_floor: float, y_top: float, panel_layout: Array, grille_mat: Material = null, grille_key_id: String = "", grille_key_label: String = "") -> void:
	var g_mat: Material = grille_mat if grille_mat != null else mat_door_grille
	var grp := Node3D.new()
	grp.name = exit_name
	parent.add_child(grp)

	var total_w := x_max - x_min
	var total_h := y_top - y_floor
	var jamb_w := 0.08
	var header_h := 0.08
	var z_center := (z_inner + z_outer) * 0.5
	var z_depth := absf(z_inner - z_outer) + 0.24
	_add_door_casing(grp, Vector3(x_min, y_floor, z_center), 0.0, total_w, total_h, z_depth, jamb_w, header_h, mat_door_alu, true)

	var num_panels := panel_layout.size()
	var clear_w := total_w - jamb_w * 2.0
	var panel_h := total_h - header_h - 0.025
	var panel_y := y_floor + 0.025
	var panel_w := clear_w / float(num_panels)
	var sliding_glasses: Array = []
	var sliding_grilles: Array = []

	for i in range(num_panels):
		var px := x_min + jamb_w + float(i) * panel_w
		var code := str(panel_layout[i])
		if code == "<S" or code == "S>":
			var slide_dir_x := -1.0 if code == "<S" else 1.0
			var slide_vec := Vector3(slide_dir_x * maxf(0.5, panel_w - 0.10), 0.0, 0.0)
			var glass_door = HOUSE_DOOR_SCRIPT.new()
			glass_door.name = "%s_Glass_%d" % [exit_name, i]
			glass_door.position = Vector3(px, panel_y, z_inner + 0.065)
			grp.add_child(glass_door)
			glass_door.setup_glass_slide(panel_w, panel_h, slide_vec, "Sliding Glass Door", mat_door_alu, mat_door_glass, mat_door_chrome, false)
			sliding_glasses.append(glass_door)

			var grille_door = HOUSE_DOOR_SCRIPT.new()
			grille_door.name = "%s_Grille_%d" % [exit_name, i]
			grille_door.position = Vector3(px, panel_y, z_outer - 0.065)
			grp.add_child(grille_door)
			grille_door.setup_grille_slide(panel_w, panel_h, slide_vec, "Sliding Grille", g_mat, mat_door_brass, true)
			if not grille_key_id.is_empty():
				grille_door.configure_lock(grille_key_id, grille_key_label, false)
			sliding_grilles.append(grille_door)
		else:
			_build_fixed_glass_panel(grp, "%s_FixedGlass_%d" % [exit_name, i], Vector3(px, panel_y, z_inner), panel_w, panel_h)
			_build_fixed_grille_panel(grp, "%s_FixedGrille_%d" % [exit_name, i], Vector3(px, panel_y, z_outer), panel_w, panel_h, g_mat)

	if sliding_glasses.size() == 2:
		sliding_glasses[0].paired_door = sliding_glasses[1]
		sliding_glasses[1].paired_door = sliding_glasses[0]
	if sliding_grilles.size() == 2:
		sliding_grilles[0].paired_door = sliding_grilles[1]
		sliding_grilles[1].paired_door = sliding_grilles[0]


func _build_standard_double_exit(parent: Node3D, exit_name: String, is_z_wall: bool, span_min: float, span_max: float, wall_inner: float, wall_outer: float, y_floor: float, y_top: float, inner_swing_dir: float, outer_swing_dir: float, door_label: String, wood_mat: Material = null, trim_mat: Material = null, grille_mat: Material = null, glass_mat: Material = null, glass_lites: int = 0, hinge_at_max: bool = false, grille_key_id: String = "", grille_key_label: String = "") -> void:
	var w_mat: Material = wood_mat if wood_mat != null else mat_door_wood_ext
	var t_mat: Material = trim_mat if trim_mat != null else mat_door_trim
	var g_mat: Material = grille_mat if grille_mat != null else mat_door_grille

	var grp := Node3D.new()
	grp.name = exit_name
	parent.add_child(grp)

	var total_w := span_max - span_min
	var total_h := y_top - y_floor
	var jamb_w := 0.08
	var header_h := 0.09
	var rot_y := 0.0 if is_z_wall else -PI * 0.5
	var wall_center := (wall_inner + wall_outer) * 0.5
	var wall_depth := absf(wall_outer - wall_inner) + 0.12

	var casing_pos := Vector3(span_min, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, span_min)
	_add_door_casing(grp, casing_pos, rot_y, total_w, total_h, wall_depth, jamb_w, header_h, t_mat, false)

	var leaf_w := total_w - jamb_w * 2.0
	var leaf_h := total_h - header_h
	var leaf_rot_y: float = (PI if hinge_at_max else 0.0) if is_z_wall else ((PI * 0.5) if hinge_at_max else (-PI * 0.5))
	var hinge_span: float = (span_max - jamb_w) if hinge_at_max else (span_min + jamb_w)

	var wood_door = HOUSE_DOOR_SCRIPT.new()
	wood_door.name = exit_name + "_Wood"
	wood_door.position = Vector3(hinge_span, y_floor, wall_inner) if is_z_wall else Vector3(wall_inner, y_floor, hinge_span)
	wood_door.rotation.y = leaf_rot_y
	grp.add_child(wood_door)
	wood_door.setup_wood_swing(leaf_w, leaf_h, inner_swing_dir, door_label, w_mat, t_mat, mat_door_brass, false, glass_mat, glass_lites)

	var grille_door = HOUSE_DOOR_SCRIPT.new()
	grille_door.name = exit_name + "_Grille"
	grille_door.position = Vector3(hinge_span, y_floor, wall_outer) if is_z_wall else Vector3(wall_outer, y_floor, hinge_span)
	grille_door.rotation.y = leaf_rot_y
	grp.add_child(grille_door)
	grille_door.setup_grille_swing(leaf_w, leaf_h, outer_swing_dir, "Security Grille", g_mat, mat_door_brass, true)
	if not grille_key_id.is_empty():
		grille_door.configure_lock(grille_key_id, grille_key_label, false)


func _build_interior_wood_door(parent: Node3D, door_name: String, is_z_wall: bool, span_min: float, span_max: float, wall_center: float, wall_depth: float, y_floor: float, y_top: float, swing_dir: float, wood_mat: Material = null, trim_mat: Material = null, hinge_at_max: bool = false) -> void:
	var w_mat: Material = wood_mat if wood_mat != null else mat_door_wood_int
	var t_mat: Material = trim_mat if trim_mat != null else mat_door_trim

	var grp := Node3D.new()
	grp.name = door_name
	parent.add_child(grp)

	var total_w := span_max - span_min
	var total_h := y_top - y_floor
	var jamb_w := 0.08
	var header_h := 0.09
	var rot_y := 0.0 if is_z_wall else -PI * 0.5

	var casing_pos := Vector3(span_min, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, span_min)
	_add_door_casing(grp, casing_pos, rot_y, total_w, total_h, wall_depth + 0.04, jamb_w, header_h, t_mat, false)

	var leaf_w := total_w - jamb_w * 2.0
	var leaf_h := total_h - header_h
	var leaf_rot_y: float = (PI if hinge_at_max else 0.0) if is_z_wall else ((PI * 0.5) if hinge_at_max else (-PI * 0.5))
	var hinge_span: float = (span_max - jamb_w) if hinge_at_max else (span_min + jamb_w)

	var door = HOUSE_DOOR_SCRIPT.new()
	door.name = door_name + "_Leaf"
	door.position = Vector3(hinge_span, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, hinge_span)
	door.rotation.y = leaf_rot_y
	grp.add_child(door)
	door.setup_wood_swing(leaf_w, leaf_h, swing_dir, "Door", w_mat, t_mat, mat_door_brass, false)


func _build_interior_pvc_door(parent: Node3D, door_name: String, is_z_wall: bool, span_min: float, span_max: float, wall_center: float, wall_depth: float, y_floor: float, y_top: float, swing_dir: float, pvc_mat: Material, frame_mat: Material, handle_mat: Material, label_txt: String = "Toilet Door", hinge_at_max: bool = false) -> void:
	var grp := Node3D.new()
	grp.name = door_name
	parent.add_child(grp)

	var total_w := span_max - span_min
	var total_h := y_top - y_floor
	var jamb_w := 0.075
	var header_h := 0.085
	var rot_y := 0.0 if is_z_wall else -PI * 0.5

	var casing_pos := Vector3(span_min, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, span_min)
	_add_door_casing(grp, casing_pos, rot_y, total_w, total_h, wall_depth + 0.04, jamb_w, header_h, frame_mat, false)

	var leaf_w := total_w - jamb_w * 2.0
	var leaf_h := total_h - header_h
	var leaf_rot_y: float = (PI if hinge_at_max else 0.0) if is_z_wall else ((PI * 0.5) if hinge_at_max else (-PI * 0.5))
	var hinge_span: float = (span_max - jamb_w) if hinge_at_max else (span_min + jamb_w)

	var door = HOUSE_DOOR_SCRIPT.new()
	door.name = door_name + "_Leaf"
	door.position = Vector3(hinge_span, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, hinge_span)
	door.rotation.y = leaf_rot_y
	grp.add_child(door)
	door.setup_pvc_swing(leaf_w, leaf_h, swing_dir, label_txt, pvc_mat, frame_mat, handle_mat, false)


func _build_interior_accordion_door(parent: Node3D, door_name: String, is_z_wall: bool, span_min: float, span_max: float, wall_center: float, wall_depth: float, y_floor: float, y_top: float, slat_mat: Material, seam_mat: Material, casing_mat: Material, track_mat: Material, handle_mat: Material, label_txt: String = "Folding Door") -> void:
	var grp := Node3D.new()
	grp.name = door_name
	parent.add_child(grp)

	var total_w := span_max - span_min
	var total_h := y_top - y_floor
	var jamb_w := 0.07
	var header_h := 0.085
	var rot_y := 0.0 if is_z_wall else -PI * 0.5

	var casing_pos := Vector3(span_min, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, span_min)
	_add_door_casing(grp, casing_pos, rot_y, total_w, total_h, wall_depth + 0.04, jamb_w, header_h, casing_mat, false)

	var leaf_w := total_w - jamb_w * 2.0
	var leaf_h := total_h - header_h
	var hinge_span := span_min + jamb_w

	var door = HOUSE_DOOR_SCRIPT.new()
	door.name = door_name + "_Leaf"
	door.position = Vector3(hinge_span, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, hinge_span)
	door.rotation.y = rot_y
	grp.add_child(door)
	door.setup_accordion_fold(leaf_w, leaf_h, label_txt, slat_mat, seam_mat, track_mat, handle_mat, false)


func _build_interior_bifold_door(parent: Node3D, door_name: String, is_z_wall: bool, span_min: float, span_max: float, wall_center: float, wall_depth: float, y_floor: float, y_top: float, swing_dir: float, frame_mat: Material, panel_mat: Material, track_mat: Material, handle_mat: Material, label_txt: String = "Toilet Door") -> void:
	var grp := Node3D.new()
	grp.name = door_name
	parent.add_child(grp)

	var total_w := span_max - span_min
	var total_h := y_top - y_floor
	var jamb_w := 0.07
	var header_h := 0.085
	var rot_y := 0.0 if is_z_wall else -PI * 0.5

	var casing_pos := Vector3(span_min, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, span_min)
	_add_door_casing(grp, casing_pos, rot_y, total_w, total_h, wall_depth + 0.04, jamb_w, header_h, frame_mat, false)

	var leaf_w := total_w - jamb_w * 2.0
	var leaf_h := total_h - header_h
	var hinge_span := span_min + jamb_w

	var door = HOUSE_DOOR_SCRIPT.new()
	door.name = door_name + "_Leaf"
	door.position = Vector3(hinge_span, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, hinge_span)
	door.rotation.y = rot_y
	grp.add_child(door)
	door.setup_bifold_door(leaf_w, leaf_h, swing_dir, label_txt, frame_mat, panel_mat, track_mat, handle_mat, false)


func _build_interior_curtain_door(parent: Node3D, door_name: String, is_z_wall: bool, span_min: float, span_max: float, wall_center: float, _wall_depth: float, y_floor: float, y_top: float, curtain_mat: Material, rod_mat: Material, ring_mat: Material, label_txt: String = "Blue Curtain") -> void:
	var grp := Node3D.new()
	grp.name = door_name
	parent.add_child(grp)

	var total_w := span_max - span_min
	var total_h := y_top - y_floor
	var rot_y := 0.0 if is_z_wall else -PI * 0.5

	var door = HOUSE_DOOR_SCRIPT.new()
	door.name = door_name + "_Leaf"
	door.position = Vector3(span_min, y_floor, wall_center) if is_z_wall else Vector3(wall_center, y_floor, span_min)
	door.rotation.y = rot_y
	grp.add_child(door)
	door.setup_plastic_curtain(total_w, total_h, label_txt, curtain_mat, rod_mat, ring_mat)


func _build_cube_lit_chunks(wf: Node, cube_mi: MeshInstance3D) -> void:
	if cube_mi.mesh == null or cube_mi.mesh.get_surface_count() == 0:
		return
	var mdt := MeshDataTool.new()
	if mdt.create_from_surface(cube_mi.mesh, 0) != OK:
		return

	var cols := 4
	var rows := 3
	var mesh_aabb: AABB = cube_mi.mesh.get_aabb()
	var span_x: float = maxf(mesh_aabb.size.x, 0.001)
	var span_z: float = maxf(mesh_aabb.size.z, 0.001)
	var builders: Array[SurfaceTool] = []
	var has_tris: Array[bool] = []
	for idx: int in range(cols * rows):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		builders.append(st)
		has_tris.append(false)

	for f: int in range(mdt.get_face_count()):
		var i0 := mdt.get_face_vertex(f, 0)
		var i1 := mdt.get_face_vertex(f, 1)
		var i2 := mdt.get_face_vertex(f, 2)
		var v0 := mdt.get_vertex(i0)
		var v1 := mdt.get_vertex(i1)
		var v2 := mdt.get_vertex(i2)
		var cx := (v0.x + v1.x + v2.x) / 3.0
		var cz := (v0.z + v1.z + v2.z) / 3.0
		var gx := clampi(int(((cx - mesh_aabb.position.x) / span_x) * float(cols)), 0, cols - 1)
		var gz := clampi(int(((cz - mesh_aabb.position.z) / span_z) * float(rows)), 0, rows - 1)
		var cell := gz * cols + gx
		has_tris[cell] = true
		var st := builders[cell]
		for vi: int in [i0, i1, i2]:
			st.set_normal(mdt.get_vertex_normal(vi))
			st.set_uv(mdt.get_vertex_uv(vi))
			st.add_vertex(mdt.get_vertex(vi))

	var chunks_root := Node3D.new()
	chunks_root.name = "Cube_001_LitChunks"
	chunks_root.transform = cube_mi.transform
	wf.add_child(chunks_root)

	for cell: int in range(cols * rows):
		if not has_tris[cell]:
			continue
		var chunk_mesh := builders[cell].commit()
		if chunk_mesh:
			var chunk_mi := MeshInstance3D.new()
			chunk_mi.name = "Chunk_%d_%d" % [cell % cols, cell / cols]
			chunk_mi.mesh = chunk_mesh
			chunk_mi.material_override = mat_wall
			chunks_root.add_child(chunk_mi)

	# Keep cube_mi node and its child StaticBody3D collision intact while rendering the chunked meshes.
	cube_mi.mesh = null


func _create_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	return mi


func _build_garage_back_shack(parent: Node3D) -> void:
	var old := parent.get_node_or_null("GarageBackShack")
	if old:
		parent.remove_child(old)
		old.queue_free()

	var shack := Node3D.new()
	shack.name = "GarageBackShack"
	parent.add_child(shack)

	# Raw grey cement floor slab (X: 40.05..45.25, Z: -3.50..+1.30, top flush at Y = 0.03)
	# Split cleanly around ShackTunnelExit shaft (X: 40.80..43.65, Z: -1.80..-0.40) leaving 0.85m East landing
	_add_solid_box(shack, Vector3(0.75, 0.10, 4.80), mat_shack_cement_floor, Vector3(40.425, -0.02, -1.10))
	_add_solid_box(shack, Vector3(1.60, 0.10, 4.80), mat_shack_cement_floor, Vector3(44.45,  -0.02, -1.10))
	_add_solid_box(shack, Vector3(2.85, 0.10, 1.70), mat_shack_cement_floor, Vector3(42.225, -0.02, -2.65))
	_add_solid_box(shack, Vector3(2.85, 0.10, 1.70), mat_shack_cement_floor, Vector3(42.225, -0.02,  0.45))
	# Extended North-East Wing floor slab (X: 45.25..49.85, Z: -3.50..-1.10, top flush at Y = 0.03)
	_add_solid_box(shack, Vector3(4.60, 0.10, 2.40), mat_shack_cement_floor, Vector3(47.55, -0.02, -2.30))

	# North Front Wall facing Garage (Z centered at -3.38, thickness 0.24, seated above floor Y = 0.03)
	# Left pier (X: 40.05..41.85), Doorway (X: 41.85..43.35), Right pier + Barred Window (X: 43.35..45.25)
	_add_solid_box(shack, Vector3(1.80, 2.82, 0.24), mat_shack_cement, Vector3(40.95, 1.44, -3.38))
	_add_solid_box(shack, Vector3(1.50, 0.47, 0.24), mat_shack_cement, Vector3(42.60, 2.615, -3.38))
	_add_solid_box(shack, Vector3(0.45, 2.82, 0.24), mat_shack_cement, Vector3(43.575, 1.44, -3.38))
	_add_solid_box(shack, Vector3(0.45, 2.82, 0.24), mat_shack_cement, Vector3(45.025, 1.44, -3.38))
	_add_solid_box(shack, Vector3(1.00, 1.35, 0.24), mat_shack_cement, Vector3(44.30, 0.705, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.71, 0.24), mat_shack_cement, Vector3(44.30, 2.495, -3.38))

	# Front barred window white rusty grille (X: 43.80..44.80, Y: 1.38..2.14)
	_add_solid_box(shack, Vector3(1.00, 0.04, 0.05), mat_shack_grille_rusty, Vector3(44.30, 1.40, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.04, 0.05), mat_shack_grille_rusty, Vector3(44.30, 2.12, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.03, 0.03), mat_shack_grille_rusty, Vector3(44.30, 1.76, -3.38))
	for bx in [43.92, 44.11, 44.30, 44.49, 44.68]:
		_add_solid_box(shack, Vector3(0.026, 0.70, 0.026), mat_shack_grille_rusty, Vector3(bx, 1.76, -3.38))

	# Extended North Wing Wall (X: 45.25..49.85, Z = -3.38) with matching barred utility window (X: 47.05..48.05)
	_add_solid_box(shack, Vector3(1.80, 2.82, 0.24), mat_shack_cement, Vector3(46.15, 1.44, -3.38))
	_add_solid_box(shack, Vector3(1.80, 2.82, 0.24), mat_shack_cement, Vector3(48.95, 1.44, -3.38))
	_add_solid_box(shack, Vector3(1.00, 1.35, 0.24), mat_shack_cement, Vector3(47.55, 0.705, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.71, 0.24), mat_shack_cement, Vector3(47.55, 2.495, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.04, 0.05), mat_shack_grille_rusty, Vector3(47.55, 1.40, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.04, 0.05), mat_shack_grille_rusty, Vector3(47.55, 2.12, -3.38))
	_add_solid_box(shack, Vector3(1.00, 0.03, 0.03), mat_shack_grille_rusty, Vector3(47.55, 1.76, -3.38))
	for bx2 in [47.17, 47.36, 47.55, 47.74, 47.93]:
		_add_solid_box(shack, Vector3(0.026, 0.70, 0.026), mat_shack_grille_rusty, Vector3(bx2, 1.76, -3.38))

	# Main South & West walls + L-shaped Extended Wing walls (open interior passage at X=45.13, Z=-3.26..-1.34)
	_add_solid_box(shack, Vector3(5.20, 2.82, 0.24), mat_shack_cement, Vector3(42.65, 1.44, 1.18))
	_add_solid_box(shack, Vector3(0.16, 2.82, 4.32), mat_shack_cement, Vector3(40.13, 1.44, -1.10))
	# Extended Wing Far East wall (flush inside perimeter brick wall X=49.85..50.15)
	_add_solid_box(shack, Vector3(0.24, 2.82, 1.92), mat_shack_cement, Vector3(49.73, 1.44, -2.30))
	# Extended Wing South wall (Z=-1.22, spanning X=45.01..49.85)
	_add_solid_box(shack, Vector3(4.84, 2.82, 0.24), mat_shack_cement, Vector3(47.43, 1.44, -1.22))
	# Step-Back East wall (X=45.13, Z=-1.10..+1.06) framing Shack_EastDoor at Z=-0.98..+0.22
	_add_solid_box(shack, Vector3(0.24, 2.82, 0.12), mat_shack_cement, Vector3(45.13, 1.44, -1.04))
	_add_solid_box(shack, Vector3(0.24, 0.47, 1.20), mat_shack_cement, Vector3(45.13, 2.615, -0.38))
	_add_solid_box(shack, Vector3(0.24, 2.82, 0.84), mat_shack_cement, Vector3(45.13, 1.44, 0.64))

	# Two coplanar, non-overlapping South-sloped (1.5 deg) L-shaped roof slabs + colliders
	var roof_pitch_deg := 1.5
	var roof_west_sz := Vector3(5.37, 0.18, 5.10)
	var roof_west_pos := Vector3(42.665, 3.02, -1.10)
	var roof_east_sz := Vector3(4.60, 0.18, 2.70)
	var roof_east_pos := Vector3(47.65, 3.02 + 1.20 * sin(deg_to_rad(roof_pitch_deg)), -2.30)
	for rspec in [[roof_west_sz, roof_west_pos], [roof_east_sz, roof_east_pos]]:
		var rsz: Vector3 = rspec[0]
		var rpos: Vector3 = rspec[1]
		var rmesh := _create_box(rsz, mat_shack_cement, rpos)
		rmesh.rotation_degrees.x = roof_pitch_deg
		shack.add_child(rmesh)
		var rbody := StaticBody3D.new()
		rbody.position = rpos
		rbody.rotation_degrees.x = roof_pitch_deg
		var rcs := CollisionShape3D.new()
		var rbs := BoxShape3D.new()
		rbs.size = rsz
		rcs.shape = rbs
		rbody.add_child(rcs)
		shack.add_child(rbody)

	# Interactive White Rusty Security Grille Door (swings outward North into the garage apron)
	var door_grp := Node3D.new()
	door_grp.name = "Shack_GrilleDoor"
	shack.add_child(door_grp)
	var jamb_w := 0.055
	var header_h := 0.055
	var y_door_floor := 0.03
	var total_w := 1.50
	var total_h := 2.35
	_add_door_casing(door_grp, Vector3(41.85, y_door_floor, -3.38), 0.0, total_w, total_h, 0.26, jamb_w, header_h, mat_shack_grille_rusty, false)
	var grille_door = HOUSE_DOOR_SCRIPT.new()
	grille_door.name = "Shack_GrilleDoor_Leaf"
	grille_door.position = Vector3(41.85 + jamb_w, y_door_floor, -3.38)
	grille_door.rotation.y = 0.0
	door_grp.add_child(grille_door)
	grille_door.setup_grille_swing(total_w - jamb_w * 2.0, total_h - header_h, 1.0, "Storage Shack Grille", mat_shack_grille_rusty, mat_metal_dark, false)

	# Outward-opening rustic wooden utility door on the step-back East wall leading to the backyard
	var east_door_grp := Node3D.new()
	east_door_grp.name = "Shack_EastDoor"
	shack.add_child(east_door_grp)
	var e_total_w := 1.20
	var e_total_h := 2.35
	_add_door_casing(east_door_grp, Vector3(45.13, y_door_floor, -0.98), -PI * 0.5, e_total_w, e_total_h, 0.26, jamb_w, header_h, mat_wood_trim, false)
	var east_door = HOUSE_DOOR_SCRIPT.new()
	east_door.name = "Shack_EastDoor_Leaf"
	east_door.position = Vector3(45.13, y_door_floor, -0.98 + jamb_w)
	east_door.rotation.y = -PI * 0.5
	east_door_grp.add_child(east_door)
	east_door.setup_wood_swing(e_total_w - jamb_w * 2.0, e_total_h - header_h, 1.0, "Backyard Shack Door", mat_wood, mat_wood_trim, mat_metal_dark, false)

	# Multi-level wooden shelves in main bay + interactive containers & hiding cupboard in extended North-East wing
	_build_shack_shelf_rack(shack, "WestWallShelves", Vector3(40.48, 0.03, -1.25), 3.40, 0.48, PI * 0.5, 1)
	_build_shack_shelf_rack(shack, "BackWallShelves", Vector3(42.61, 0.03, 0.80), 3.40, 0.48, 0.0, 3, true)
	_build_shack_storage_cabinet(shack, "ShackStorageCabinet", Vector3(46.00, 0.03, -1.64), 180.0, 1.10, 1.08, 0.52, "shack_cabinet", "Storeroom Cabinet")
	_build_shack_tool_dresser(shack, "ShackToolDresser", Vector3(47.45, 0.03, -1.64), 180.0, 1.15, 0.86, 0.52, "shack_tool_drawer", "Storeroom Tool Drawer")
	_build_shack_hiding_wardrobe(shack, "ShackHidingWardrobe", Vector3(49.30, 0.03, -2.30), -1.0)

	# Dim caged storeroom ceiling bulb
	shack.add_child(_create_box(Vector3(0.06, 0.14, 0.06), mat_metal_dark, Vector3(42.65, 2.78, -1.10)))
	shack.add_child(_create_box(Vector3(0.14, 0.10, 0.14), mat_lamp_indoor_s2, Vector3(42.65, 2.66, -1.10)))
	var bulb := OmniLight3D.new()
	bulb.name = "ShackCeilingLight"
	bulb.set_meta("blackout_role", "indoor_s2_out")
	bulb.position = Vector3(42.65, 2.58, -1.10)
	bulb.light_color = Color(1.0, 0.84, 0.62)
	bulb.light_energy = 0.72
	bulb.omni_range = 7.5
	bulb.distance_fade_enabled = true
	bulb.distance_fade_begin = 14.0
	bulb.distance_fade_length = 4.0
	bulb.shadow_enabled = false
	shack.add_child(bulb)


func _build_shack_storage_cabinet(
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
	_add_solid_box(body, Vector3(w, 0.06, d), mat_shack_shelf_wood, Vector3(0.0, 0.03, 0.0))
	_add_solid_box(body, Vector3(w, h - 0.12, t), mat_shack_shelf_wood, Vector3(0.0, 0.06 + (h - 0.12) * 0.5, -d * 0.5 + t * 0.5))
	_add_solid_box(body, Vector3(t, h - 0.12, d - t), mat_shack_shelf_wood, Vector3(-w * 0.5 + t * 0.5, 0.06 + (h - 0.12) * 0.5, t * 0.5))
	_add_solid_box(body, Vector3(t, h - 0.12, d - t), mat_shack_shelf_wood, Vector3(w * 0.5 - t * 0.5, 0.06 + (h - 0.12) * 0.5, t * 0.5))
	_add_solid_box(body, Vector3(w + 0.06, 0.06, d + 0.05), mat_wood_trim, Vector3(0.0, h - 0.03, 0.0))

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
		"wood_mat": mat_shack_shelf_wood,
		"trim_mat": mat_wood_trim,
		"glass_doors": false,
	})


func _build_shack_tool_dresser(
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
	# Lower frame + tabletop + side/back carcass leaving upper front drawer bay hollow
	_add_solid_box(body, Vector3(w + 0.06, 0.05, d + 0.06), mat_wood_trim, Vector3(0.0, h - 0.025, 0.0))
	var bay_bot := h - 0.30
	_add_solid_box(body, Vector3(w, bay_bot, d), mat_shack_shelf_wood, Vector3(0.0, bay_bot * 0.5, 0.0))
	_add_solid_box(body, Vector3(t, 0.25, d), mat_shack_shelf_wood, Vector3(-w * 0.5 + t * 0.5, bay_bot + 0.125, 0.0))
	_add_solid_box(body, Vector3(t, 0.25, d), mat_shack_shelf_wood, Vector3(w * 0.5 - t * 0.5, bay_bot + 0.125, 0.0))
	_add_solid_box(body, Vector3(w - t * 2.0, 0.25, t), mat_shack_shelf_wood, Vector3(0.0, bay_bot + 0.125, -d * 0.5 + t * 0.5))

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
		"wood_mat": mat_shack_shelf_wood,
		"trim_mat": mat_wood_trim,
	})


func _build_shack_hiding_wardrobe(parent: Node3D, p_name: String, pos: Vector3, front_sign: float) -> void:
	var ward := StaticBody3D.new()
	ward.name = p_name
	ward.position = pos
	ward.collision_layer = 1
	ward.collision_mask = 0
	parent.add_child(ward)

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
	bm.material = mat_shack_shelf_wood
	mi.mesh = bm
	mi.position = Vector3(0.0, 1.05, 0.0)
	ward.add_child(mi)

	var hs := HIDING_SPOT_SCRIPT.new()
	hs.name = "HidingSpot"
	ward.add_child(hs)
	hs.setup(
		HidingSpot.SpotKind.WARDROBE,
		"Storeroom Cupboard",
		Vector3(1.15, 2.0, 1.55),
		Vector3(front_sign * 0.62, 1.0, 0.0),
		front_sign
	)


func _build_shack_shelf_rack(parent: Node3D, rack_name: String, base_pos: Vector3, length: float, depth: float, rot_y: float, seed_id: int, clear_center_mid_bay: bool = false) -> void:
	var rack := Node3D.new()
	rack.name = rack_name
	rack.position = base_pos
	rack.rotation.y = rot_y
	parent.add_child(rack)

	var total_h := 2.24
	var half_l := length * 0.5
	var half_d := depth * 0.5
	var post_sz := 0.055

	# Single clean static collision hull for the shelf footprint
	var col_body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, total_h, depth)
	cs.shape = bs
	cs.position = Vector3(0.0, total_h * 0.5, 0.0)
	col_body.add_child(cs)
	rack.add_child(col_body)

	# Vertical wooden posts (3 bays along length)
	var post_xs := [-half_l + 0.03, -half_l / 3.0, half_l / 3.0, half_l - 0.03]
	for px in post_xs:
		for pz in [-half_d + 0.03, half_d - 0.03]:
			rack.add_child(_create_box(Vector3(post_sz, total_h, post_sz), mat_shack_shelf_wood, Vector3(px, total_h * 0.5, pz)))

	# 4 multi-level wooden shelf planks + rear support cleats
	var shelf_ys := [0.36, 0.94, 1.52, 2.10]
	for sy in shelf_ys:
		rack.add_child(_create_box(Vector3(length, 0.04, depth), mat_shack_shelf_wood, Vector3(0.0, sy, 0.0)))
		rack.add_child(_create_box(Vector3(length - 0.04, 0.06, 0.025), mat_wood_trim, Vector3(0.0, sy + 0.04, -half_d + 0.02)))

	# Sparse storeroom clutter props on shelves (crates, tins, boxes)
	var box_mat_a := StandardMaterial3D.new()
	box_mat_a.albedo_color = Color(0.46, 0.36, 0.25)
	box_mat_a.roughness = 0.88
	var box_mat_b := StandardMaterial3D.new()
	box_mat_b.albedo_color = Color(0.32, 0.34, 0.36)
	box_mat_b.roughness = 0.65
	var can_mat := StandardMaterial3D.new()
	can_mat.albedo_color = Color(0.55, 0.24, 0.18)
	can_mat.metallic = 0.35
	can_mat.roughness = 0.55

	var bay_centers := [-length * 0.32, 0.0, length * 0.32]
	for si in range(shelf_ys.size()):
		var top_y: float = shelf_ys[si] + 0.02
		for bi in range(bay_centers.size()):
			if clear_center_mid_bay and si == 1 and bi == 1:
				continue
			var pick := (seed_id * 7 + si * 3 + bi * 5) % 4
			var bx: float = bay_centers[bi]
			if pick == 0:
				rack.add_child(_create_box(Vector3(0.42, 0.28, 0.32), box_mat_a, Vector3(bx, top_y + 0.14, 0.02)))
			elif pick == 1:
				rack.add_child(_create_box(Vector3(0.22, 0.24, 0.22), can_mat, Vector3(bx - 0.12, top_y + 0.12, 0.04)))
				rack.add_child(_create_box(Vector3(0.18, 0.18, 0.18), box_mat_b, Vector3(bx + 0.14, top_y + 0.09, 0.02)))
			elif pick == 2:
				rack.add_child(_create_box(Vector3(0.50, 0.22, 0.34), mat_wood_trim, Vector3(bx, top_y + 0.11, 0.0)))


func _add_smooth_ramp_x(parent: Node3D, x0: float, y0: float, x1: float, y1: float, z_center: float, width_z: float, thickness: float, mat: Material, is_ceiling: bool = false) -> void:
	var dx: float = x1 - x0
	var dy: float = y1 - y0
	var ramp_len: float = sqrt(dx * dx + dy * dy)
	var angle: float = atan2(dy, dx)
	var mid := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z_center)
	var offset_sign: float = 1.0 if is_ceiling else -1.0
	var normal_offset := Vector3(-sin(angle), cos(angle), 0.0) * (thickness * 0.5 * offset_sign)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(ramp_len, thickness, width_z)
	bm.material = mat
	mi.mesh = bm
	mi.position = mid + normal_offset
	mi.rotation.z = angle
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.position = mi.position
	body.rotation.z = angle
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(ramp_len, thickness, width_z)
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _build_underground_tunnel(parent: Node3D) -> void:
	var old := parent.get_node_or_null("UndergroundTunnel")
	if old:
		parent.remove_child(old)
		old.queue_free()

	var tunnel := Node3D.new()
	tunnel.name = "UndergroundTunnel"
	parent.add_child(tunnel)

	var wall_t := 0.16
	var slab_t := 0.16
	var deep_floor := -5.00
	var deep_ceil := -3.50
	var deep_wall_h := 1.82
	var deep_wall_cy := -4.25

	# 1. Cellar Entry Pit & Descent (X: 3.60..7.00, Z: 13.50..14.90, Y: -3.20 -> -5.00)
	_add_smooth_ramp_x(tunnel, 3.60, -3.20, 6.60, deep_floor, 14.20, 1.38, 0.18, mat_cellar_wall, false)
	_add_solid_box(tunnel, Vector3(0.40, slab_t, 1.40), mat_cellar_wall, Vector3(6.80, deep_floor - slab_t * 0.5, 14.20))
	# Pit enclosure walls stop strictly at Y = -3.50 (beneath BasementCellar 0.30m floor slab) so zero faces Z-fight at -3.20
	_add_solid_box(tunnel, Vector3(wall_t, 1.66, 1.40), mat_cellar_wall, Vector3(3.52, -4.33, 14.20))
	_add_solid_box(tunnel, Vector3(3.56, 1.66, wall_t), mat_cellar_wall, Vector3(5.22, -4.33, 13.42))
	_add_solid_box(tunnel, Vector3(3.56, 1.66, wall_t), mat_cellar_wall, Vector3(5.22, -4.33, 14.98))

	# 2. Eastbound Leg under Dining Hall stopping strictly before Spine Corner 1 (X: 7.00..20.40, Z: 13.50..14.90)
	_add_solid_box(tunnel, Vector3(13.39, slab_t, 1.40), mat_cellar_wall, Vector3(13.705, deep_floor - slab_t * 0.5, 14.20))
	_add_solid_box(tunnel, Vector3(13.39, slab_t, 1.40), mat_cellar_wall, Vector3(13.705, deep_ceil + slab_t * 0.5, 14.20))
	_add_solid_box(tunnel, Vector3(13.39, deep_wall_h, wall_t), mat_cellar_wall, Vector3(13.705, deep_wall_cy, 14.98))
	_add_solid_box(tunnel, Vector3(13.23, deep_wall_h, wall_t), mat_cellar_wall, Vector3(13.625, deep_wall_cy, 13.42))

	# 3. Northbound Spine owning BOTH Corner 1 (Z: 13.50..14.90) and Corner 2 (Z: -1.80..-0.40), X: 20.40..21.80
	_add_solid_box(tunnel, Vector3(1.40, slab_t, 16.70), mat_cellar_wall, Vector3(21.10, deep_floor - slab_t * 0.5, 6.55))
	_add_solid_box(tunnel, Vector3(1.40, slab_t, 16.70), mat_cellar_wall, Vector3(21.10, deep_ceil + slab_t * 0.5, 6.55))
	_add_solid_box(tunnel, Vector3(wall_t, deep_wall_h, 15.30), mat_cellar_wall, Vector3(20.32, deep_wall_cy, 5.85))
	_add_solid_box(tunnel, Vector3(wall_t, deep_wall_h, 15.30), mat_cellar_wall, Vector3(21.88, deep_wall_cy, 7.25))
	_add_solid_box(tunnel, Vector3(1.56, deep_wall_h, wall_t), mat_cellar_wall, Vector3(21.18, deep_wall_cy, 14.98))
	_add_solid_box(tunnel, Vector3(1.56, deep_wall_h, wall_t), mat_cellar_wall, Vector3(21.02, deep_wall_cy, -1.88))

	# 4. Eastbound Level Run starting strictly at X = 21.80 (X: 21.80..34.80, Z: -1.80..-0.40)
	_add_solid_box(tunnel, Vector3(13.00, slab_t, 1.40), mat_shack_cement, Vector3(28.30, deep_floor - slab_t * 0.5, -1.10))
	_add_solid_box(tunnel, Vector3(13.00, slab_t, 1.40), mat_shack_cement, Vector3(28.30, deep_ceil + slab_t * 0.5, -1.10))
	_add_solid_box(tunnel, Vector3(13.00, deep_wall_h, wall_t), mat_shack_cement, Vector3(28.30, deep_wall_cy, -1.88))
	_add_solid_box(tunnel, Vector3(12.84, deep_wall_h, wall_t), mat_shack_cement, Vector3(28.38, deep_wall_cy, -0.32))

	# 5. Approach Rising Ramp toward Shack Shaft (X: 34.80..40.80, Z: -1.80..-0.40)
	var mid_pit_floor := -1.84
	var mid_pit_ceil := -0.40
	_add_smooth_ramp_x(tunnel, 34.80, deep_floor, 40.80, mid_pit_floor, -1.10, 1.38, 0.16, mat_shack_cement, false)
	_add_smooth_ramp_x(tunnel, 34.80, deep_ceil,  40.80, mid_pit_ceil,  -1.10, 1.38, 0.14, mat_shack_cement, true)
	# Sealed outer concrete ramp walls (Y: -5.16..-0.26)
	_add_solid_box(tunnel, Vector3(6.00, 4.90, wall_t), mat_shack_cement, Vector3(37.80, -2.71, -1.88))
	_add_solid_box(tunnel, Vector3(6.00, 4.90, wall_t), mat_shack_cement, Vector3(37.80, -2.71, -0.32))

	# 6. Shack Exit Pit & Final Ascent Ramp (X: 40.80..43.65, Z: -1.80..-0.40, Y: -1.84 -> +0.03)
	# Pit enclosure walls stop strictly at Y = -0.07 (beneath GarageBackShack floor slab Y = -0.07..+0.03)
	_add_solid_box(tunnel, Vector3(0.194, 0.16, 1.37), mat_shack_cement_floor, Vector3(40.903, mid_pit_floor - 0.08, -1.10))
	_add_smooth_ramp_x(tunnel, 41.00, mid_pit_floor, 43.65, 0.03, -1.10, 1.38, 0.18, mat_shack_cement_floor, false)
	_add_solid_box(tunnel, Vector3(3.01, 1.95, wall_t), mat_shack_cement, Vector3(42.305, -1.045, -1.88))
	_add_solid_box(tunnel, Vector3(3.01, 1.95, wall_t), mat_shack_cement, Vector3(42.305, -1.045, -0.32))
	_add_solid_box(tunnel, Vector3(wall_t, 1.95, 1.40), mat_shack_cement, Vector3(43.73, -1.045, -1.10))
	_add_solid_box(tunnel, Vector3(wall_t, 0.33, 1.40), mat_shack_cement, Vector3(40.72, -0.235, -1.10))

	# Atmospheric utility pipe + structural ribs + dim caged bulbs
	tunnel.add_child(_create_box(Vector3(14.00, 0.05, 0.05), mat_shack_grille_rusty, Vector3(14.20, -3.55, 13.68)))
	tunnel.add_child(_create_box(Vector3(0.05, 0.05, 14.80), mat_shack_grille_rusty, Vector3(20.58, -3.55, 6.20)))
	tunnel.add_child(_create_box(Vector3(13.60, 0.05, 0.05), mat_shack_grille_rusty, Vector3(27.80, -3.55, -1.62)))
	for rib_x in [8.5, 11.5, 15.0, 18.5]:
		tunnel.add_child(_create_box(Vector3(0.08, 1.50, 0.07), mat_metal_dark, Vector3(rib_x, -4.25, 13.54)))
		tunnel.add_child(_create_box(Vector3(0.08, 1.50, 0.07), mat_metal_dark, Vector3(rib_x, -4.25, 14.86)))
	for rib_z in [1.0, 5.0, 9.0]:
		tunnel.add_child(_create_box(Vector3(0.07, 1.50, 0.08), mat_metal_dark, Vector3(20.44, -4.25, rib_z)))
		tunnel.add_child(_create_box(Vector3(0.07, 1.50, 0.08), mat_metal_dark, Vector3(21.76, -4.25, rib_z)))
	for rib_x in [24.5, 29.0, 33.5]:
		tunnel.add_child(_create_box(Vector3(0.08, 1.50, 0.07), mat_metal_dark, Vector3(rib_x, -4.25, -1.76)))
		tunnel.add_child(_create_box(Vector3(0.08, 1.50, 0.07), mat_metal_dark, Vector3(rib_x, -4.25, -0.44)))

	var bulb_positions := [
		Vector3(10.0, -3.62, 14.20),
		Vector3(21.1, -3.62, 13.20),
		Vector3(21.1, -3.62, 4.00),
		Vector3(21.1, -3.62, -1.10),
		Vector3(31.5, -3.62, -1.10),
	]
	for b_idx in range(bulb_positions.size()):
		var bpos: Vector3 = bulb_positions[b_idx]
		tunnel.add_child(_create_box(Vector3(0.10, 0.06, 0.10), mat_lamp_indoor_s2, bpos + Vector3(0.0, 0.08, 0.0)))
		var t_bulb := OmniLight3D.new()
		t_bulb.name = "TunnelLight_%d" % (b_idx + 1)
		t_bulb.set_meta("blackout_role", "indoor_s2_out")
		t_bulb.position = bpos
		t_bulb.light_color = Color(0.95, 0.72, 0.44)
		t_bulb.light_energy = 0.36
		t_bulb.omni_range = 6.5
		t_bulb.distance_fade_enabled = true
		t_bulb.distance_fade_begin = 14.0
		t_bulb.distance_fade_length = 4.0
		t_bulb.shadow_enabled = false
		tunnel.add_child(t_bulb)

	# 7. Sealed Interactive Hatches (CellarTunnelEntrance & ShackTunnelExit)
	_build_tunnel_hatch_node(
		tunnel,
		"CellarTunnelEntrance",
		"Cellar Tunnel Grate",
		3.60, 7.00, 13.50, 14.90, -3.20,
		true, -1.75, mat_metal_dark, false, -0.35
	)
	_build_tunnel_hatch_node(
		tunnel,
		"ShackTunnelExit",
		"Shack Floor Hatch",
		40.80, 43.65, -1.80, -0.40, 0.03,
		false, 1.76, mat_shack_grille_rusty, true, -0.35
	)


func _build_tunnel_hatch_node(
	parent: Node3D,
	node_name: String,
	label: String,
	x_min: float, x_max: float,
	z_min: float, z_max: float,
	floor_y: float,
	hinge_north: bool,
	open_rot_x: float,
	grille_mat: Material,
	outside_only: bool,
	outside_min_y: float
) -> void:
	var span_x: float = x_max - x_min
	var span_z: float = z_max - z_min
	var cx: float = (x_min + x_max) * 0.5
	var cz: float = (z_min + z_max) * 0.5

	# Fixed perimeter iron curb frame seated slightly above floor opening (non-overlapping corners)
	var curb_cy := floor_y + 0.022
	parent.add_child(_create_box(Vector3(span_x + 0.14, 0.036, 0.07), mat_metal_dark, Vector3(cx, curb_cy, z_min - 0.038)))
	parent.add_child(_create_box(Vector3(span_x + 0.14, 0.036, 0.07), mat_metal_dark, Vector3(cx, curb_cy, z_max + 0.038)))
	parent.add_child(_create_box(Vector3(0.07, 0.036, span_z + 0.006), mat_metal_dark, Vector3(x_min - 0.038, curb_cy, cz)))
	parent.add_child(_create_box(Vector3(0.07, 0.036, span_z + 0.006), mat_metal_dark, Vector3(x_max + 0.038, curb_cy, cz)))

	var hatch := TUNNEL_HATCH_SCRIPT.new()
	hatch.name = node_name
	hatch.position = Vector3(cx, floor_y, cz)
	parent.add_child(hatch)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(span_x, 0.08, span_z)
	col.shape = bs
	col.position = Vector3(0.0, -0.02, 0.0)
	hatch.add_child(col)

	var pivot := Node3D.new()
	pivot.name = "HatchPivot"
	var hinge_z_local: float = -span_z * 0.5 if hinge_north else span_z * 0.5
	pivot.position = Vector3(0.0, 0.025, hinge_z_local)
	hatch.add_child(pivot)

	var z_off: float = -hinge_z_local
	# Perimeter leaf frame (rails trimmed inside stiles so corners never double-draw)
	pivot.add_child(_create_box(Vector3(span_x - 0.128, 0.036, 0.058), grille_mat, Vector3(0.0, 0.0, z_off - span_z * 0.5 + 0.031)))
	pivot.add_child(_create_box(Vector3(span_x - 0.128, 0.036, 0.058), grille_mat, Vector3(0.0, 0.0, z_off + span_z * 0.5 - 0.031)))
	pivot.add_child(_create_box(Vector3(0.058, 0.036, span_z - 0.004), grille_mat, Vector3(-span_x * 0.5 + 0.031, 0.0, z_off)))
	pivot.add_child(_create_box(Vector3(0.058, 0.036, span_z - 0.004), grille_mat, Vector3(span_x * 0.5 - 0.031, 0.0, z_off)))
	# Center spine & cross iron grille bars (elevated cleanly above curb bottom)
	pivot.add_child(_create_box(Vector3(span_x - 0.12, 0.024, 0.04), grille_mat, Vector3(0.0, 0.0, z_off)))
	var num_bars := 11
	for bi in range(num_bars):
		var bx: float = lerpf(-span_x * 0.5 + 0.22, span_x * 0.5 - 0.22, float(bi) / float(num_bars - 1))
		pivot.add_child(_create_box(Vector3(0.028, 0.020, span_z - 0.12), grille_mat, Vector3(bx, 0.0, z_off)))
	# Solid hinge knuckles on hinge edge
	for hx in [-span_x * 0.34, 0.0, span_x * 0.34]:
		pivot.add_child(_create_box(Vector3(0.16, 0.050, 0.052), mat_metal_dark, Vector3(hx, 0.015, 0.0)))

	# Heavy rusted seal lock-straps seated cleanly above curb & grille leaf
	var seal_mat := StandardMaterial3D.new()
	seal_mat.albedo_color = Color(0.28, 0.13, 0.09)
	seal_mat.metallic = 0.72
	seal_mat.roughness = 0.52

	var seal_bars: Array[Node3D] = []
	for sx in [-span_x * 0.28, span_x * 0.28]:
		var strap := _create_box(Vector3(0.11, 0.022, span_z + 0.12), seal_mat, Vector3(sx, 0.058, 0.0))
		hatch.add_child(strap)
		seal_bars.append(strap)
		var bolt := _create_box(Vector3(0.15, 0.026, 0.12), mat_metal_dark, Vector3(sx, 0.082, 0.0 if hinge_north else -span_z * 0.42))
		hatch.add_child(bolt)
		seal_bars.append(bolt)

	hatch.setup(
		node_name,
		label,
		pivot,
		col,
		seal_bars,
		Vector3(open_rot_x, 0.0, 0.0),
		outside_only,
		outside_min_y
	)


func _add_collider_box(parent: Node3D, size: Vector3, pos: Vector3, rot_z: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.z = rot_z
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _build_wood_fence_segment(parent: Node3D, p0: Vector3, p1: Vector3, base_y: float, fence_h: float, plank_mat: Material, rail_mat: Material, with_collision: bool = true) -> void:
	var delta := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var span := delta.length()
	if span < 0.02:
		return
	var mid_xz := (Vector3(p0.x, 0.0, p0.z) + Vector3(p1.x, 0.0, p1.z)) * 0.5
	var fence := Node3D.new()
	fence.position = Vector3(mid_xz.x, base_y, mid_xz.z)
	fence.rotation.y = atan2(-delta.z, delta.x)
	parent.add_child(fence)

	# Bottom wooden kick-plank (inset 0.004m above deck top so fence bottom never Z-fights pillars at 2.30)
	fence.add_child(_create_box(Vector3(span, 0.216, 0.055), plank_mat, Vector3(0.0, 0.112, 0.0)))
	# 3 horizontal wooden rails with open rustic gaps
	for ry in [0.42, 0.68, 0.94]:
		fence.add_child(_create_box(Vector3(span, 0.10, 0.045), plank_mat, Vector3(0.0, ry, 0.0)))
	# Top wooden cap rail
	fence.add_child(_create_box(Vector3(span, 0.08, 0.09), rail_mat, Vector3(0.0, fence_h - 0.04, 0.0)))

	# Intermediate vertical wooden stiffener battens (trimmed between kick-plank and top cap, thinner than rails)
	if span > 0.55:
		var n_battens := maxi(1, int(floor(span / 0.80)))
		var batten_h := maxf(0.20, fence_h - 0.30)
		for bi in range(n_battens):
			var bx := 0.0 if n_battens == 1 else lerpf(-span * 0.5 + 0.22, span * 0.5 - 0.22, float(bi) / float(n_battens - 1))
			fence.add_child(_create_box(Vector3(0.05, batten_h, 0.034), rail_mat, Vector3(bx, 0.22 + batten_h * 0.5, 0.0)))

	if with_collision:
		_add_collider_box(fence, Vector3(span, fence_h, 0.11), Vector3(0.0, fence_h * 0.5, 0.0))


func _build_raised_animal_barn(parent: Node3D) -> void:
	var old := parent.get_node_or_null("RaisedAnimalBarn")
	if old:
		parent.remove_child(old)
		old.queue_free()

	var barn := Node3D.new()
	barn.name = "RaisedAnimalBarn"
	parent.add_child(barn)

	var mat_barn_timber := StandardMaterial3D.new()
	mat_barn_timber.albedo_texture = tex_wood
	mat_barn_timber.albedo_color = Color(0.32, 0.22, 0.14)
	mat_barn_timber.roughness = 0.88
	mat_barn_timber.uv1_triplanar = true
	mat_barn_timber.uv1_world_triplanar = true
	mat_barn_timber.uv1_scale = Vector3(0.45, 0.45, 0.45)

	var mat_barn_plank := StandardMaterial3D.new()
	mat_barn_plank.albedo_texture = tex_wood
	mat_barn_plank.albedo_color = Color(0.46, 0.33, 0.21)
	mat_barn_plank.roughness = 0.86
	mat_barn_plank.uv1_triplanar = true
	mat_barn_plank.uv1_world_triplanar = true
	mat_barn_plank.uv1_scale = Vector3(0.55, 0.55, 0.55)

	var mat_barn_roof := StandardMaterial3D.new()
	var tex_zinc := _get_horror_texture("metal_zinc.png")
	mat_barn_roof.albedo_texture = tex_zinc if tex_zinc != null else tex_roof
	mat_barn_roof.albedo_color = Color(0.82, 0.82, 0.80) if tex_zinc != null else Color(0.34, 0.36, 0.38)
	mat_barn_roof.metallic = 0.28 if tex_zinc != null else 0.35
	mat_barn_roof.roughness = 0.74 if tex_zinc != null else 0.68
	mat_barn_roof.uv1_triplanar = true
	mat_barn_roof.uv1_world_triplanar = true
	mat_barn_roof.uv1_scale = Vector3(0.45, 0.45, 0.45) if tex_zinc != null else Vector3(0.35, 0.35, 0.35)
	if tex_zinc != null:
		mat_barn_roof.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST

	var mat_barn_hay := StandardMaterial3D.new()
	mat_barn_hay.albedo_color = Color(0.62, 0.52, 0.26)
	mat_barn_hay.roughness = 0.95

	var mat_barn_dirt := StandardMaterial3D.new()
	mat_barn_dirt.albedo_texture = tex_gravel
	mat_barn_dirt.albedo_color = Color(0.28, 0.24, 0.19)
	mat_barn_dirt.roughness = 0.96
	mat_barn_dirt.uv1_triplanar = true
	mat_barn_dirt.uv1_world_triplanar = true
	mat_barn_dirt.uv1_scale = Vector3(0.50, 0.50, 0.50)

	# 1-level elevated stilt barn footprint (3 small cage bays + spacious 4.0m x 6.2m combined rear pen)
	var x0 := 38.50
	var x1 := 49.10
	var bw := x1 - x0              # 10.60m
	var mid_x := (x0 + x1) * 0.5   # 43.80m

	var z0 := 26.45
	var z1 := 32.65
	var bd := z1 - z0              # 6.20m
	var mid_z := (z0 + z1) * 0.5   # 29.55m

	var deck_top_y := 2.30
	var deck_thick := 0.10
	var deck_bot_y := deck_top_y - deck_thick  # 2.20m
	var beam_h := 0.12
	var beam_cy := deck_bot_y - beam_h * 0.5   # 2.14m (clear headroom beneath = 2.08m)
	var cage_h := 1.18                         # Half-height wooden cages (top at Y = 3.48m)
	var eave_y := 4.65

	# Packed dirt ground pad under the stilt pillars (visual only, flush on ground)
	barn.add_child(_create_box(Vector3(bw + 0.60, 0.016, bd + 0.60), mat_barn_dirt, Vector3(mid_x, 0.008, mid_z)))

	# Elevated wooden deck slab (Y = 2.20 .. 2.30)
	_add_solid_box(barn, Vector3(bw, deck_thick, bd), mat_barn_plank, Vector3(mid_x, deck_top_y - deck_thick * 0.5, mid_z))
	for si in range(9):
		var sz := lerpf(z0 + 0.35, z1 - 0.35, float(si) / 8.0)
		barn.add_child(_create_box(Vector3(bw - 0.04, 0.006, 0.03), mat_barn_timber, Vector3(mid_x, deck_top_y + 0.003, sz)))

	# Under-deck structural girders & transverse joists (offset thicknesses so girders, joists, and deck never Z-fight)
	var pillar_xs: Array[float] = [38.62, 40.70, 42.90, 45.10, 47.10, 48.98]
	var pillar_zs: Array[float] = [26.57, 28.65, 30.45, 32.53]
	for pz in pillar_zs:
		_add_solid_box(barn, Vector3(bw, 0.116, 0.16), mat_barn_timber, Vector3(mid_x, beam_cy, pz))
	for px in pillar_xs:
		_add_solid_box(barn, Vector3(0.16, 0.104, bd - 0.04), mat_barn_timber, Vector3(px, beam_cy, mid_z))

	# 24 tall timber stilt pillars (6x4 grid): seated cleanly on pier pads (Y = 0.066)
	for xi in range(pillar_xs.size()):
		var px := pillar_xs[xi]
		for zi in range(pillar_zs.size()):
			var pz := pillar_zs[zi]
			barn.add_child(_create_box(Vector3(0.28, 0.05, 0.28), mat_concrete, Vector3(px, 0.041, pz)))
			var is_outer_row := (zi == 0 or zi == pillar_zs.size() - 1)
			if is_outer_row:
				var lower_h := 2.016
				_add_solid_box(barn, Vector3(0.22, lower_h, 0.22), mat_barn_timber, Vector3(px, 0.066 + lower_h * 0.5, pz))
				var upper_h := (eave_y - 0.14) - deck_top_y
				_add_solid_box(barn, Vector3(0.20, upper_h, 0.20), mat_barn_timber, Vector3(px, deck_top_y + upper_h * 0.5, pz))
			else:
				var inner_h := 2.016
				_add_solid_box(barn, Vector3(0.22, inner_h, 0.22), mat_barn_timber, Vector3(px, 0.066 + inner_h * 0.5, pz))
				if xi < 4:
					_add_solid_box(barn, Vector3(0.12, cage_h - 0.004, 0.12), mat_barn_timber, Vector3(px, deck_top_y + 0.004 + (cage_h - 0.004) * 0.5, pz))

	# West wooden ramp stair connecting ground (X=34.40, Y=0.00) to central walkway (X=38.50, Y=2.30)
	var ramp_x0 := 34.40
	var ramp_x1 := x0
	var ramp_w := 1.64
	_add_smooth_ramp_x(barn, ramp_x0, 0.00, ramp_x1, deck_top_y, mid_z, ramp_w, 0.14, mat_barn_plank, false)

	var ramp_dx := ramp_x1 - ramp_x0
	var ramp_dy := deck_top_y
	var ramp_len := sqrt(ramp_dx * ramp_dx + ramp_dy * ramp_dy)
	var slope_ang := atan2(ramp_dy, ramp_dx)
	var ramp_mid_x := (ramp_x0 + ramp_x1) * 0.5
	var ramp_mid_y := deck_top_y * 0.5
	var ramp_support_x := ramp_mid_x  # 36.45

	# Anti-slip wooden cross cleats on ramp surface (visual only so movement stays smooth)
	var n_cleats := 14
	for ci in range(n_cleats):
		var t := (float(ci) + 0.5) / float(n_cleats)
		var cleat := _create_box(Vector3(0.045, 0.024, 1.54), mat_barn_timber, Vector3(lerpf(ramp_x0, ramp_x1, t), lerpf(0.0, deck_top_y, t) + 0.012, mid_z))
		cleat.rotation.z = slope_ang
		barn.add_child(cleat)

	# Ramp side stringer beams, mid-span support posts, and wooden handrails
	var rail_zs: Array[float] = [mid_z - 0.79, mid_z + 0.79]
	for rz in rail_zs:
		var stringer_normal := Vector3(-sin(slope_ang), cos(slope_ang), 0.0) * (-0.16)
		var stringer := _create_box(Vector3(ramp_len + 0.06, 0.14, 0.09), mat_barn_timber, Vector3(ramp_mid_x, ramp_mid_y, rz) + stringer_normal)
		stringer.rotation.z = slope_ang
		barn.add_child(stringer)

		_add_solid_box(barn, Vector3(0.14, 1.10, 0.14), mat_barn_timber, Vector3(ramp_support_x, 0.55, rz))

		# Handrail vertical posts (bottom, mid, top)
		_add_solid_box(barn, Vector3(0.08, 0.94, 0.08), mat_barn_timber, Vector3(34.52, 0.47, rz))
		_add_solid_box(barn, Vector3(0.08, 0.96, 0.08), mat_barn_timber, Vector3(ramp_support_x, 1.60, rz))
		_add_solid_box(barn, Vector3(0.08, 0.98, 0.08), mat_barn_timber, Vector3(38.42, 2.73, rz))

		# Sloped top & mid handrails + thin guard collider along ramp edges
		var top_rail := _create_box(Vector3(ramp_len + 0.10, 0.06, 0.07), mat_barn_timber, Vector3(ramp_mid_x, ramp_mid_y + 0.88, rz))
		top_rail.rotation.z = slope_ang
		barn.add_child(top_rail)

		var mid_rail := _create_box(Vector3(ramp_len + 0.10, 0.05, 0.06), mat_barn_timber, Vector3(ramp_mid_x, ramp_mid_y + 0.46, rz))
		mid_rail.rotation.z = slope_ang
		barn.add_child(mid_rail)

		_add_collider_box(barn, Vector3(ramp_len + 0.10, 0.90, 0.08), Vector3(ramp_mid_x, ramp_mid_y + 0.45, rz), slope_ang)

	# Tie beam between mid-ramp support posts
	_add_solid_box(barn, Vector3(0.10, 0.10, 1.48), mat_barn_timber, Vector3(ramp_support_x, 0.85, mid_z))

	# Outer Left (-Z), Right (+Z), and East Back half-height wooden fences (trimmed cleanly between intersections)
	_build_wood_fence_segment(barn, Vector3(x0, 0.0, 26.52), Vector3(x1 - 0.10, 0.0, 26.52), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)
	_build_wood_fence_segment(barn, Vector3(x0, 0.0, 32.58), Vector3(x1 - 0.10, 0.0, 32.58), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)
	_build_wood_fence_segment(barn, Vector3(49.04, 0.0, 26.58), Vector3(49.04, 0.0, 32.52), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)

	# Half-height wooden transverse divider fences for the 6 small cages (inset from front & outer fences)
	var divider_xs: Array[float] = [38.56, 40.70, 42.90, 45.10]
	for dx in divider_xs:
		_build_wood_fence_segment(barn, Vector3(dx, 0.0, 26.58), Vector3(dx, 0.0, 28.59), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)
		_build_wood_fence_segment(barn, Vector3(dx, 0.0, 30.51), Vector3(dx, 0.0, 32.52), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)

	# 6 Small Half-Height Wooden Room Cages: 3 on the Left (-Z) and 3 on the Right (+Z)
	var bay_bounds := [
		[38.50, 40.70],
		[40.70, 42.90],
		[42.90, 45.10],
	]
	var row_configs := [
		{"prefix": "Cage_Left",  "front_z": 28.65, "outer_z": 26.52, "swing_sign": 1.0,  "inner_dir_z": -1.0},
		{"prefix": "Cage_Right", "front_z": 30.45, "outer_z": 32.58, "swing_sign": -1.0, "inner_dir_z": 1.0},
	]

	for row_cfg: Dictionary in row_configs:
		var prefix: String = row_cfg["prefix"]
		var front_z: float = row_cfg["front_z"]
		var outer_z: float = row_cfg["outer_z"]
		var swing_sign: float = row_cfg["swing_sign"]
		var inner_dir_z: float = row_cfg["inner_dir_z"]

		for bi in range(bay_bounds.size()):
			var bx0: float = bay_bounds[bi][0]
			var bx1: float = bay_bounds[bi][1]

			var cage := Node3D.new()
			cage.name = "%s_%d" % [prefix, bi + 1]
			barn.add_child(cage)

			# Doorway on West portion of each cage front (0.96m outer frame -> 0.86m clear wooden gate, open air above 3.48m)
			var door_x0 := bx0 + 0.14
			var door_x1 := door_x0 + 0.96
			var jamb_w := 0.06
			_add_solid_box(cage, Vector3(jamb_w, cage_h - 0.005, 0.09), mat_barn_timber, Vector3(door_x0 + jamb_w * 0.5, deck_top_y + 0.005 + (cage_h - 0.005) * 0.5, front_z))
			_add_solid_box(cage, Vector3(jamb_w, cage_h - 0.005, 0.09), mat_barn_timber, Vector3(door_x1 - jamb_w * 0.5, deck_top_y + 0.005 + (cage_h - 0.005) * 0.5, front_z))

			var door = HOUSE_DOOR_SCRIPT.new()
			door.name = "Door_%s" % cage.name
			door.position = Vector3(door_x0 + 0.05, deck_top_y, front_z)
			door.rotation.y = 0.0
			cage.add_child(door)
			door.setup_wood_gate_swing(0.86, 1.12, swing_sign, "Cage Gate", mat_barn_plank, mat_barn_timber, mat_barn_timber, false)

			# Fixed half-height wooden fence section to the East of doorway (trimmed before post at bx1)
			_build_wood_fence_segment(cage, Vector3(door_x1 + 0.01, 0.0, front_z), Vector3(bx1 - 0.06, 0.0, front_z), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)

			# Interior wooden trough & straw bedding tucked in East-outer corner, clear of inward gate swing
			var trough_pos := Vector3(bx1 - 0.56, deck_top_y + 0.175, outer_z - inner_dir_z * 0.34)
			_add_solid_box(cage, Vector3(0.82, 0.34, 0.34), mat_barn_timber, trough_pos)
			cage.add_child(_create_box(Vector3(0.74, 0.08, 0.26), mat_barn_hay, trough_pos + Vector3(0.0, 0.16, 0.0)))
			cage.add_child(_create_box(Vector3(1.00, 0.02, 1.00), mat_barn_hay, Vector3(bx1 - 0.62, deck_top_y + 0.015, outer_z - inner_dir_z * 1.12)))
			if bi % 2 == 0:
				_add_solid_box(cage, Vector3(0.32, 0.30, 0.32), mat_barn_timber, Vector3(bx1 - 0.30, deck_top_y + 0.155, outer_z - inner_dir_z * 1.62))

	# Combined Full-Width Rear Pen (EndPen_Combined: X = 45.10..49.10, Z = 26.45..32.65 -> 4.00m x 6.20m)
	var end_pen := Node3D.new()
	end_pen.name = "EndPen_Combined"
	barn.add_child(end_pen)

	var end_gate_x := 45.10
	_build_wood_fence_segment(end_pen, Vector3(end_gate_x, 0.0, 28.72), Vector3(end_gate_x, 0.0, 28.88), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)
	_build_wood_fence_segment(end_pen, Vector3(end_gate_x, 0.0, 30.22), Vector3(end_gate_x, 0.0, 30.38), deck_top_y, cage_h, mat_barn_plank, mat_barn_timber, true)
	_add_solid_box(end_pen, Vector3(0.09, cage_h - 0.005, 0.06), mat_barn_timber, Vector3(end_gate_x, deck_top_y + 0.005 + (cage_h - 0.005) * 0.5, 28.91))
	_add_solid_box(end_pen, Vector3(0.09, cage_h - 0.005, 0.06), mat_barn_timber, Vector3(end_gate_x, deck_top_y + 0.005 + (cage_h - 0.005) * 0.5, 30.19))

	var end_door = HOUSE_DOOR_SCRIPT.new()
	end_door.name = "Door_EndPen"
	end_door.position = Vector3(end_gate_x, deck_top_y, 28.94)
	end_door.rotation.y = -PI * 0.5
	end_pen.add_child(end_door)
	end_door.setup_wood_gate_swing(1.22, 1.12, 1.0, "Barn End Gate", mat_barn_plank, mat_barn_timber, mat_barn_timber, true)
	end_door.configure_lock("easter_egg_keyring", "Estate Keyring", false)

	# Easter egg black-and-white Dorper sheep resting inside the locked rear pen
	var dorper_sheep := BARN_DORPER_SHEEP_SCRIPT.new()
	dorper_sheep.name = "BarnDorperSheep"
	dorper_sheep.position = Vector3(47.10, deck_top_y, 29.55)
	dorper_sheep.rotation.y = -PI * 0.5
	end_pen.add_child(dorper_sheep)
	dorper_sheep.setup()

	# Spacious rear pen interior details along East back fence (center X=45.2..48.4 wide open left-to-right)
	for tz in [27.70, 31.40]:
		var et_pos := Vector3(48.66, deck_top_y + 0.175, tz)
		_add_solid_box(end_pen, Vector3(0.36, 0.34, 1.50), mat_barn_timber, et_pos)
		end_pen.add_child(_create_box(Vector3(0.28, 0.08, 1.40), mat_barn_hay, et_pos + Vector3(0.0, 0.16, 0.0)))
	end_pen.add_child(_create_box(Vector3(1.70, 0.02, 1.65), mat_barn_hay, Vector3(47.40, deck_top_y + 0.015, 27.65)))
	end_pen.add_child(_create_box(Vector3(1.70, 0.02, 1.65), mat_barn_hay, Vector3(47.40, deck_top_y + 0.015, 31.45)))
	_add_solid_box(end_pen, Vector3(0.42, 0.36, 0.42), mat_barn_timber, Vector3(48.68, deck_top_y + 0.185, 26.82))
	_add_solid_box(end_pen, Vector3(0.42, 0.36, 0.42), mat_barn_timber, Vector3(48.68, deck_top_y + 0.185, 32.28))

	# Overhead timber trusses, ridge beam, and pitched corrugated roof (non-overlapping joints)
	for px in pillar_xs:
		barn.add_child(_create_box(Vector3(0.14, 0.14, bd), mat_barn_timber, Vector3(px, eave_y - 0.07, mid_z)))
		barn.add_child(_create_box(Vector3(0.12, 0.88, 0.12), mat_barn_timber, Vector3(px, eave_y + 0.44, mid_z)))
	barn.add_child(_create_box(Vector3(bw + 0.40, 0.14, 0.14), mat_barn_timber, Vector3(mid_x, eave_y + 0.95, mid_z)))

	var roof_slope_deg := 18.5
	var roof_slope_rad := deg_to_rad(roof_slope_deg)
	var half_roof_w := 1.80
	var roof_dx := half_roof_w * cos(roof_slope_rad)
	var roof_dy := half_roof_w * sin(roof_slope_rad)
	var ridge_y := 5.72

	var roof_l := _create_box(Vector3(11.20, 0.08, 3.60), mat_barn_roof, Vector3(mid_x, ridge_y - roof_dy, mid_z - roof_dx))
	roof_l.rotation_degrees.x = -roof_slope_deg
	barn.add_child(roof_l)
	var roof_r := _create_box(Vector3(11.20, 0.08, 3.60), mat_barn_roof, Vector3(mid_x, ridge_y - roof_dy, mid_z + roof_dx))
	roof_r.rotation_degrees.x = roof_slope_deg
	barn.add_child(roof_r)
	barn.add_child(_create_box(Vector3(11.22, 0.07, 0.28), mat_barn_roof, Vector3(mid_x, ridge_y + 0.05, mid_z)))

	# Barn lighting: upper hanging aisle lantern + dim under-deck bulb
	var is_mobile_gpu := OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios")

	barn.add_child(_create_box(Vector3(0.04, 0.30, 0.04), mat_metal_dark, Vector3(mid_x, 4.50, mid_z)))
	barn.add_child(_create_box(Vector3(0.22, 0.26, 0.22), mat_metal_dark, Vector3(mid_x, 4.35, mid_z)))
	barn.add_child(_create_box(Vector3(0.16, 0.18, 0.16), mat_lamp_indoor_s2, Vector3(mid_x, 4.35, mid_z)))
	var upper_lt := OmniLight3D.new()
	upper_lt.name = "BarnUpperLanternLight"
	upper_lt.set_meta("blackout_role", "indoor_s2_out")
	upper_lt.position = Vector3(mid_x, 4.30, mid_z)
	upper_lt.light_color = Color(1.0, 0.82, 0.55)
	upper_lt.light_energy = 1.4
	upper_lt.omni_range = 14.5
	upper_lt.shadow_enabled = not is_mobile_gpu
	upper_lt.distance_fade_enabled = true
	upper_lt.distance_fade_begin = 22.0
	upper_lt.distance_fade_shadow = 16.0
	upper_lt.distance_fade_length = 6.0
	barn.add_child(upper_lt)

	barn.add_child(_create_box(Vector3(0.14, 0.08, 0.14), mat_metal_dark, Vector3(mid_x, 2.16, mid_z)))
	barn.add_child(_create_box(Vector3(0.10, 0.08, 0.10), mat_lamp_indoor_s2, Vector3(mid_x, 2.08, mid_z)))
	var under_lt := OmniLight3D.new()
	under_lt.name = "BarnUndercroftLight"
	under_lt.set_meta("blackout_role", "indoor_s2_out")
	under_lt.position = Vector3(mid_x, 2.02, mid_z)
	under_lt.light_color = Color(1.0, 0.84, 0.62)
	under_lt.light_energy = 0.55
	under_lt.omni_range = 8.5
	under_lt.shadow_enabled = false
	under_lt.distance_fade_enabled = true
	under_lt.distance_fade_begin = 16.0
	under_lt.distance_fade_length = 4.0
	barn.add_child(under_lt)


func _append_mesh_to_occluder_arrays(mesh: Mesh, xf: Transform3D) -> void:
	for s in range(mesh.get_surface_count()):
		if mesh is ArrayMesh and (mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var arr := mesh.surface_get_arrays(s)
		if arr.is_empty():
			continue
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var base_idx: int = _wall_occluder_verts.size()
		for v: Vector3 in verts:
			_wall_occluder_verts.append(xf * v)
		var idxs_raw = arr[Mesh.ARRAY_INDEX]
		if idxs_raw is PackedInt32Array and (idxs_raw as PackedInt32Array).size() > 0:
			var idxs: PackedInt32Array = idxs_raw
			for idx: int in idxs:
				_wall_occluder_indices.append(base_idx + idx)
		else:
			for i in range(verts.size()):
				_wall_occluder_indices.append(base_idx + i)


func _add_box_occluder(parent: Node3D, occ_name: String, size: Vector3, pos: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = occ_name
	var bo := BoxOccluder3D.new()
	bo.size = size
	occ.occluder = bo
	occ.position = pos
	parent.add_child(occ)


func _build_occlusion_cullers(main_node: Node3D) -> void:
	var old := main_node.get_node_or_null("HouseOccluders")
	if old:
		main_node.remove_child(old)
		old.queue_free()

	var occ_root := Node3D.new()
	occ_root.name = "HouseOccluders"
	main_node.add_child(occ_root)

	if _wall_occluder_verts.size() > 0 and _wall_occluder_indices.size() <= 36000:
		var wall_occ := OccluderInstance3D.new()
		wall_occ.name = "HouseWallsOccluder"
		var ao := ArrayOccluder3D.new()
		ao.set_arrays(_wall_occluder_verts, _wall_occluder_indices)
		wall_occ.occluder = ao
		occ_root.add_child(wall_occ)

	# 7 solid attic ceiling/floor slabs (inset 0.02m so Escape Hatch & stairwell shafts stay clear)
	var attic_slabs := [
		[Vector2(-11.00, 7.40),  Vector2(-13.00, 25.00)],
		[Vector2(7.40,   8.80),  Vector2(-13.00, 9.40)],
		[Vector2(7.40,   8.80),  Vector2(10.80,  25.00)],
		[Vector2(8.80,   22.00), Vector2(-13.00, 25.00)],
		[Vector2(22.00,  27.60), Vector2(-13.00, 10.04)],
		[Vector2(22.00,  27.60), Vector2(11.42,  25.00)],
		[Vector2(27.60,  41.00), Vector2(-13.00, 25.00)],
	]
	for si in range(attic_slabs.size()):
		var sl: Array = attic_slabs[si]
		var x0: float = sl[0].x + 0.02
		var x1: float = sl[0].y - 0.02
		var z0: float = sl[1].x + 0.02
		var z1: float = sl[1].y - 0.02
		if x1 > x0 and z1 > z0:
			_add_box_occluder(occ_root, "AtticSlabOcc_%d" % si, Vector3(x1 - x0, 0.18, z1 - z0), Vector3((x0 + x1) * 0.5, 4.90, (z0 + z1) * 0.5))

	# 3 solid cellar ceiling slabs (keeps cellar stairwell opening 100% clear)
	_add_box_occluder(occ_root, "CellarSlabOcc_0", Vector3(7.24, 0.22, 9.60), Vector3(5.8175, -0.57, 14.20))
	_add_box_occluder(occ_root, "CellarSlabOcc_1", Vector3(5.12, 0.22, 3.44), Vector3(12.0425, -0.57, 11.1175))
	_add_box_occluder(occ_root, "CellarSlabOcc_2", Vector3(5.12, 0.22, 3.64), Vector3(12.0425, -0.57, 17.1825))

	# Full-height backing wall occluder sealing the Cube_011 stairwell span
	_add_box_occluder(occ_root, "StairBackingWallOcc", Vector3(7.50, 3.40, 0.50), Vector3(25.78, 3.02, 9.73))


func _tune_furniture_lights(main_node: Node3D) -> void:
	for root_name in ["HouseFurniture", "DecorationsRoot"]:
		var r := main_node.get_node_or_null(root_name)
		if r:
			_tune_lights_recursive(r)


func _tune_lights_recursive(node: Node) -> void:
	if node is Light3D:
		var lt := node as Light3D
		lt.shadow_enabled = false
		lt.distance_fade_enabled = true
		lt.distance_fade_begin = 14.0
		lt.distance_fade_length = 4.0
		if lt is OmniLight3D:
			var np := str(lt.get_path())
			if "TableLamp" in np:
				lt.set_meta("blackout_role", "indoor_s2_out" if "Nightstand_15_Right" in np else "indoor_s1_out")
	for ch in node.get_children():
		_tune_lights_recursive(ch)


func _material_batch_key(mat: StandardMaterial3D) -> String:
	if (
		mat.albedo_texture != null
		or mat.normal_texture != null
		or mat.roughness_texture != null
		or mat.metallic_texture != null
		or mat.emission_texture != null
		or mat.detail_albedo != null
		or mat.uv1_scale != Vector3.ONE
		or mat.uv1_triplanar
	):
		return "id_%d" % mat.get_instance_id()
	var c := mat.albedo_color
	var e := mat.emission
	return "flat_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d_%d" % [
		int(round(c.r * 1000.0)), int(round(c.g * 1000.0)), int(round(c.b * 1000.0)), int(round(c.a * 1000.0)),
		int(round(mat.roughness * 100.0)), int(round(mat.metallic * 100.0)),
		1 if mat.emission_enabled else 0,
		int(round(e.r * 100.0)), int(round(e.g * 100.0)), int(round(e.b * 100.0)),
		int(round(mat.emission_energy_multiplier * 100.0)),
		int(mat.cull_mode), int(mat.shading_mode),
	]


func _batch_rigid_interactable_submeshes(main_node: Node3D) -> void:
	var stack: Array[Node] = []
	for ch in main_node.get_children():
		if ch.name in ["Players", "Pontianak", "Pocong", "GarageCar", "IntroCutscene"]:
			continue
		stack.append(ch)
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var scr := n.get_script() as Script
		var scr_path: String = scr.resource_path if scr != null else ""
		if scr_path.ends_with("hiding_spot.gd"):
			var cab_root := n.get_node_or_null("WardrobeCabinetRoot") as Node3D
			if cab_root != null:
				var skip_w: Array = []
				var dp_l := cab_root.get_node_or_null("DoorPivot_L") as Node3D
				var dp_r := cab_root.get_node_or_null("DoorPivot_R") as Node3D
				var w_drawer := cab_root.get_node_or_null("WardrobeDrawer") as Node3D
				if dp_l:
					skip_w.append(dp_l)
				if dp_r:
					skip_w.append(dp_r)
				if w_drawer:
					skip_w.append(w_drawer)
				_batch_static_meshes(cab_root, 64.0, skip_w)
				if dp_l:
					_batch_static_meshes(dp_l, 64.0)
				if dp_r:
					_batch_static_meshes(dp_r, 64.0)
				if w_drawer:
					stack.append(w_drawer)
			continue
		if scr_path.ends_with("house_door.gd"):
			var kind_val = n.get("door_kind")
			if kind_val is int and int(kind_val) in [0, 1, 2, 3, 4]:
				var skip_d: Array = []
				var padlock = n.get("_padlock_node")
				if padlock is Node and is_instance_valid(padlock):
					skip_d.append(padlock)
				_batch_static_meshes(n as Node3D, 64.0, skip_d)
				if padlock is Node3D and is_instance_valid(padlock):
					_batch_static_meshes(padlock as Node3D, 64.0)
			continue
		if scr_path.ends_with("cellar_door.gd"):
			var skip_cd: Array = []
			var cd_padlock = n.get("_padlock_node")
			if cd_padlock is Node and is_instance_valid(cd_padlock):
				skip_cd.append(cd_padlock)
			_batch_static_meshes(n as Node3D, 64.0, skip_cd)
			if cd_padlock is Node3D and is_instance_valid(cd_padlock):
				_batch_static_meshes(cd_padlock as Node3D, 64.0)
			continue
		if scr_path.ends_with("compound_gate.gd"):
			for leaf_name in ["GateLeafLeft", "GateLeafRight"]:
				var leaf := n.get_node_or_null(leaf_name) as Node3D
				if leaf:
					_batch_static_meshes(leaf, 64.0)
			continue
		if scr_path.ends_with("searchable_container.gd"):
			var skip_c: Array = []
			var anim_root = n.get("_anim_root")
			var uv_clue = n.get("_uv_clue_mesh")
			var pickup = n.get("_pickup_node")
			if anim_root is Node and is_instance_valid(anim_root):
				skip_c.append(anim_root)
			if uv_clue is Node and is_instance_valid(uv_clue):
				skip_c.append(uv_clue)
			if pickup is Node and is_instance_valid(pickup):
				skip_c.append(pickup)
			_batch_static_meshes(n as Node3D, 64.0, skip_c)
			if anim_root is Node3D and is_instance_valid(anim_root):
				var skip_part: Array = []
				if uv_clue is Node and is_instance_valid(uv_clue):
					skip_part.append(uv_clue)
				if pickup is Node and is_instance_valid(pickup):
					skip_part.append(pickup)
				for part_name in ["DrawerSlideTray", "DoorLeftPivot", "DoorRightPivot"]:
					var part := (anim_root as Node3D).get_node_or_null(part_name) as Node3D
					if part:
						_batch_static_meshes(part, 64.0, skip_part)
			continue
		for ch in n.get_children():
			stack.append(ch)


func _batch_static_meshes(root_node: Node3D, chunk_size: float = 16.0, skip_nodes: Array = []) -> void:
	var old_batch := root_node.get_node_or_null("StaticBatchedMeshes")
	if old_batch:
		root_node.remove_child(old_batch)
		old_batch.queue_free()

	var entries: Array = []
	_collect_batchable_meshes(root_node, Transform3D.IDENTITY, root_node, entries, chunk_size, skip_nodes)
	if entries.is_empty():
		return

	var buckets: Dictionary = {}
	var mesh_total_surfs: Dictionary = {}
	var mesh_batched_surfs: Dictionary = {}

	for e_raw in entries:
		var e: Dictionary = e_raw
		var key: String = e["bucket"]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(e)
		var mi_id: int = (e["mi"] as MeshInstance3D).get_instance_id()
		mesh_total_surfs[mi_id] = int(e["surf_count"])

	# Determine which MeshInstance3Ds have ALL their surfaces in buckets of size >= 2
	for key in buckets.keys():
		var list: Array = buckets[key]
		if list.size() < 2:
			var single_mi: MeshInstance3D = list[0]["mi"]
			single_mi.cast_shadow = int(list[0]["shadow"]) as GeometryInstance3D.ShadowCastingSetting
			continue
		for e_raw in list:
			var mi_id: int = ((e_raw as Dictionary)["mi"] as MeshInstance3D).get_instance_id()
			mesh_batched_surfs[mi_id] = int(mesh_batched_surfs.get(mi_id, 0)) + 1

	var batch_root := Node3D.new()
	batch_root.name = "StaticBatchedMeshes"
	root_node.add_child(batch_root)

	var fully_merged_mis: Dictionary = {}
	var batch_idx: int = 0
	for key in buckets.keys():
		var list: Array = buckets[key]
		if list.size() < 2:
			continue
		var valid_entries: Array = []
		for e_raw in list:
			var e: Dictionary = e_raw
			var mi: MeshInstance3D = e["mi"]
			var mi_id: int = mi.get_instance_id()
			if int(mesh_batched_surfs.get(mi_id, 0)) == int(mesh_total_surfs.get(mi_id, -1)):
				valid_entries.append(e)
			else:
				mi.cast_shadow = int(e["shadow"]) as GeometryInstance3D.ShadowCastingSetting
		if valid_entries.size() < 2:
			for e_raw in valid_entries:
				var e_rem: Dictionary = e_raw
				var mi_rem: MeshInstance3D = e_rem["mi"]
				mi_rem.cast_shadow = int(e_rem["shadow"]) as GeometryInstance3D.ShadowCastingSetting
				var rem_id: int = mi_rem.get_instance_id()
				mesh_batched_surfs[rem_id] = int(mesh_batched_surfs.get(rem_id, 0)) - 1
			continue

		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var mat: Material = valid_entries[0]["mat"]
		var eff_shadow: int = int(valid_entries[0]["shadow"])
		for e_raw in valid_entries:
			var e: Dictionary = e_raw
			st.append_from(e["mesh"] as Mesh, int(e["surface"]), e["xform"] as Transform3D)
			var src_mi: MeshInstance3D = e["mi"]
			fully_merged_mis[src_mi.get_instance_id()] = src_mi
		st.set_material(mat)
		var merged_mesh := st.commit()
		if merged_mesh != null:
			var merged_mi := MeshInstance3D.new()
			merged_mi.name = "Batch_%d" % batch_idx
			merged_mi.mesh = merged_mesh
			merged_mi.cast_shadow = eff_shadow as GeometryInstance3D.ShadowCastingSetting
			batch_root.add_child(merged_mi)
			batch_idx += 1

	for mi_id in fully_merged_mis.keys():
		var mi: MeshInstance3D = fully_merged_mis[mi_id]
		if not is_instance_valid(mi):
			continue
		if mi.get_child_count() > 0:
			mi.mesh = null
		else:
			var p := mi.get_parent()
			if p:
				p.remove_child(mi)
			mi.free()


func _collect_batchable_meshes(node: Node, rel_xform: Transform3D, root_node: Node3D, out_entries: Array, chunk_size: float, skip_nodes: Array = []) -> void:
	if node != root_node:
		if not skip_nodes.is_empty() and skip_nodes.has(node):
			return
		if node is Area3D or node is CharacterBody3D or node is RigidBody3D or node is AnimationPlayer or node is Light3D or node is OccluderInstance3D:
			return
		if node.get_script() != null and node.name != "AtticFurnishings":
			return
		if node.is_in_group("interactable") or node.is_in_group("searchable_containers") or node.is_in_group("hiding_spots") or node.is_in_group("placed_lantern"):
			return
		if node is Node3D and not (node as Node3D).visible:
			return

	var cur_xf: Transform3D = rel_xform
	if node != root_node and node is Node3D:
		cur_xf = rel_xform * (node as Node3D).transform

	if node != root_node and node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var has_skel := false
		if not mi.skeleton.is_empty():
			var sk_node := mi.get_node_or_null(mi.skeleton)
			has_skel = (sk_node is Skeleton3D)
		if mi.mesh != null and mi.skin == null and not has_skel and mi.visibility_range_end <= 0.0:
			var surf_count: int = mi.mesh.get_surface_count()
			if surf_count > 0:
				var all_ok: bool = true
				var surf_mats: Array[Material] = []
				for s in range(surf_count):
					if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
						all_ok = false
						break
					var mat: Material = mi.material_override
					if mat == null:
						mat = mi.get_surface_override_material(s)
					if mat == null:
						mat = mi.mesh.surface_get_material(s)
					if not (mat is StandardMaterial3D):
						all_ok = false
						break
					var sm := mat as StandardMaterial3D
					if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.next_pass != null:
						all_ok = false
						break
					surf_mats.append(mat)
				if all_ok:
					var aabb := mi.mesh.get_aabb()
					var scale_abs := cur_xf.basis.get_scale().abs()
					var ext := aabb.size * scale_abs
					var eff_shadow: int = int(mi.cast_shadow)
					if (maxf(ext.x, maxf(ext.y, ext.z)) < 0.65 and (ext.x * ext.y * ext.z) < 0.12) or ext.y < 0.05:
						eff_shadow = int(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
					var center: Vector3 = cur_xf * aabb.get_center()
					var cx: int = int(floor(center.x / chunk_size))
					var cy: int = int(floor(center.y / 6.0))
					var cz: int = int(floor(center.z / chunk_size))
					for s in range(surf_count):
						var mat: StandardMaterial3D = surf_mats[s] as StandardMaterial3D
						out_entries.append({
							"mi": mi,
							"mesh": mi.mesh,
							"surface": s,
							"surf_count": surf_count,
							"mat": mat,
							"xform": cur_xf,
							"shadow": eff_shadow,
							"bucket": "%d_%d_%d_%s_%d" % [cx, cy, cz, _material_batch_key(mat), eff_shadow],
						})

	for ch in node.get_children():
		_collect_batchable_meshes(ch, cur_xf, root_node, out_entries, chunk_size, skip_nodes)
