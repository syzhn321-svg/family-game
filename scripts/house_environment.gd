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
const HOUSE_DECORATIONS_SCRIPT := preload("res://scripts/house_decorations.gd")
const CELLAR_DOOR_SCRIPT := preload("res://scripts/cellar_door.gd")
const ATTIC_DOOR_SCRIPT := preload("res://scripts/attic_door.gd")
const HOUSE_DOOR_SCRIPT := preload("res://scripts/house_door.gd")
const COMPOUND_GATE_SCRIPT := preload("res://scripts/compound_gate.gd")
const GARAGE_CAR_SCRIPT := preload("res://scripts/garage_car.gd")
const HIDING_SPOT_SCRIPT := preload("res://scripts/hiding_spot.gd")
const SEARCHABLE_CONTAINER_SCRIPT := preload("res://scripts/searchable_container.gd")
const STONE_WELL_SCRIPT := preload("res://scripts/stone_well.gd")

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
var mat_wall: StandardMaterial3D
var mat_roof: StandardMaterial3D
var mat_grass: StandardMaterial3D
var mat_metal_dark: StandardMaterial3D
var mat_wood_trim: StandardMaterial3D
var mat_concrete: StandardMaterial3D
var mat_cellar_wall: StandardMaterial3D
var mat_cellar_floor: StandardMaterial3D
var mat_lamp_glow: StandardMaterial3D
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
	_build_house_doors(main_node)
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
	if main_node.get_node_or_null("GarageCar") == null:
		var car := GARAGE_CAR_SCRIPT.new()
		car.name = "GarageCar"
		car.position = Vector3(43.9, 0.015, -10.2)
		main_node.add_child(car)
		car.setup()
	_attach_slice3_interactables(main_node)


func _attach_slice3_interactables(main_node: Node3D) -> void:
	var furn_root := main_node.get_node_or_null("HouseFurniture")
	if furn_root == null:
		furn_root = main_node.get_node_or_null("DecorationsRoot")
	if furn_root == null:
		return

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

	# 3. Searchable Containers (9)
	var container_specs: Array[Dictionary] = [
		{"path": "Room1_MasterBedroom/Nightstand_Left", "id": "rm1_nightstand_l", "label": "Nightstand Drawer", "size": Vector3(0.75, 0.75, 0.72), "zoff": Vector3(0.0, 0.42, 0.0), "soff": Vector3(0.0, 0.60, 0.0), "dir": Vector3(0.0, 0.0, 1.0)},
		{"path": "Room1_MasterBedroom/Nightstand_Right", "id": "rm1_nightstand_r", "label": "Nightstand Drawer", "size": Vector3(0.75, 0.75, 0.72), "zoff": Vector3(0.0, 0.42, 0.0), "soff": Vector3(0.0, 0.60, 0.0), "dir": Vector3(0.0, 0.0, 1.0)},
		{"path": "Room1_MasterBedroom/VanityTable", "id": "rm1_vanity", "label": "Vanity Drawer", "size": Vector3(1.25, 0.88, 0.72), "zoff": Vector3(0.0, 0.56, 0.0), "soff": Vector3(0.0, 0.80, 0.0), "dir": Vector3(0.0, 0.0, 1.0)},
		{"path": "Room5_11_BedroomSuite/StudyDesk", "id": "rm5_desk", "label": "Study Desk Drawer", "size": Vector3(1.35, 0.88, 0.80), "zoff": Vector3(0.0, 0.56, 0.0), "soff": Vector3(0.0, 0.80, 0.0), "dir": Vector3(0.0, 0.0, 1.0)},
		{"path": "Room10_DiningRoom/CenterWallTabletop", "id": "rm10_sideboard", "label": "Sideboard Cabinet", "size": Vector3(0.95, 1.0, 2.2), "zoff": Vector3(0.0, 0.58, 0.0), "soff": Vector3(0.0, 0.94, 0.0), "dir": Vector3(1.0, 0.0, 0.0)},
		{"path": "Room12_Bedroom/StudyDesk", "id": "rm12_desk", "label": "Study Desk Drawer", "size": Vector3(1.35, 0.88, 0.80), "zoff": Vector3(0.0, 0.56, 0.0), "soff": Vector3(0.0, 0.80, 0.0), "dir": Vector3(0.0, 0.0, 1.0)},
		{"path": "Room15_Bedroom/Nightstand_15_Left", "id": "rm15_nightstand_l", "label": "Nightstand Drawer", "size": Vector3(0.75, 0.75, 0.72), "zoff": Vector3(0.0, 0.42, 0.0), "soff": Vector3(0.0, 0.60, 0.0), "dir": Vector3(0.0, 0.0, 1.0)},
		{"path": "Room16_Kitchen/KitchenCounter_Main", "id": "rm16_kitchen", "label": "Kitchen Cabinet", "size": Vector3(1.10, 1.0, 1.8), "zoff": Vector3(0.0, 0.56, 0.0), "soff": Vector3(0.0, 0.94, 0.0), "dir": Vector3(-1.0, 0.0, 0.0)},
		{"path": "Exterior_RoofedGarage/GarageWorkbench", "id": "garage_workbench", "label": "Garage Workbench Drawer", "size": Vector3(1.0, 1.0, 2.2), "zoff": Vector3(0.0, 0.56, 0.0), "soff": Vector3(0.0, 0.94, 0.0), "dir": Vector3(-1.0, 0.0, 0.0)},
	]
	for c_spec: Dictionary in container_specs:
		var prop := furn_root.get_node_or_null(str(c_spec["path"])) as Node3D
		if prop and prop.get_node_or_null("SearchableContainer") == null:
			var sc := SEARCHABLE_CONTAINER_SCRIPT.new()
			sc.name = "SearchableContainer"
			prop.add_child(sc)
			sc.setup(
				str(c_spec["id"]),
				str(c_spec["label"]),
				c_spec["size"] as Vector3,
				c_spec["zoff"] as Vector3,
				c_spec["soff"] as Vector3,
				c_spec["dir"] as Vector3
			)

	# 4. Traditional Stone Well Bucket Crank (1)
	if main_node.get_node_or_null("StoneWellCrank") == null:
		var well_prop := furn_root.get_node_or_null("Exterior_TraditionalStoneWell")
		var well_crank := STONE_WELL_SCRIPT.new()
		well_crank.name = "StoneWellCrank"
		well_crank.position = Vector3(-8.0, 0.0, 28.5)
		main_node.add_child(well_crank)
		well_crank.setup(well_prop)


func _load_textures_and_materials() -> void:
	tex_brick  = _get_texture("brick_wall.png")
	tex_road   = _get_texture("asphalt_road.png")
	tex_gravel = _get_texture("path_gravel.png")
	tex_wood   = _get_texture("floor_wood.png")
	tex_tiles  = _get_texture("floor_tiles.png")
	tex_wall   = _get_texture("wall_plaster.png")
	tex_roof   = _get_texture("roof_tiles.png")
	tex_grass  = _get_texture("grass_ground.png")
	tex_cellar_wall  = _get_texture("cellar_concrete_mold.png")
	tex_cellar_floor = _get_texture("cellar_floor_tiles_blood.png")

	mat_brick = StandardMaterial3D.new()
	mat_brick.albedo_texture = tex_brick
	mat_brick.uv1_scale = Vector3(3.5, 1.2, 3.5)
	mat_brick.roughness = 0.92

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

	mat_wall = StandardMaterial3D.new()
	mat_wall.albedo_texture = tex_wall
	mat_wall.uv1_triplanar = true
	mat_wall.uv1_world_triplanar = true
	mat_wall.uv1_scale = Vector3(0.42, 0.42, 0.42)
	mat_wall.roughness = 0.88

	mat_roof = StandardMaterial3D.new()
	mat_roof.albedo_texture = tex_roof
	mat_roof.uv1_scale = Vector3(4.0, 4.0, 4.0)
	mat_roof.roughness = 0.90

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

	mat_lamp_glow = StandardMaterial3D.new()
	mat_lamp_glow.albedo_color = Color(1.0, 0.92, 0.75)
	mat_lamp_glow.emission_enabled = true
	mat_lamp_glow.emission = Color(1.0, 0.92, 0.75)
	mat_lamp_glow.emission_energy_multiplier = 2.5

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
			tex = ImageTexture.create_from_image(img)
	if not tex and ResourceLoader.exists(path):
		tex = load(path)
	if tex:
		_texture_cache[filename] = tex
	return tex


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
				# Apply tile floor to kitchen/bathrooms/backrooms, wood parquet to living/bedrooms
				elif mi.name in ["Plane_005", "Plane_006", "Plane_010", "Plane_011", "Plane_016", "Plane_017"]:
					mi.material_override = mat_tiles
				else:
					mi.material_override = mat_wood
			elif "Cube" in mi.name:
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

	# Exterior Hipped Clay Shingle Roof Structure (raised above attic ceiling at local Y = 19.0+)
	var r_tier1 := MeshInstance3D.new()
	var b_tier1 := BoxMesh.new()
	b_tier1.size = Vector3(110.0, 1.4, 90.0)
	b_tier1.material = mat_roof
	r_tier1.mesh = b_tier1
	r_tier1.position = Vector3(35.7, 19.0, 8.7)
	roof_node.add_child(r_tier1)

	var r_tier2 := MeshInstance3D.new()
	var b_tier2 := BoxMesh.new()
	b_tier2.size = Vector3(92.0, 1.8, 72.0)
	b_tier2.material = mat_roof
	r_tier2.mesh = b_tier2
	r_tier2.position = Vector3(35.7, 20.4, 8.7)
	roof_node.add_child(r_tier2)

	var r_ridge := MeshInstance3D.new()
	var b_ridge := BoxMesh.new()
	b_ridge.size = Vector3(70.0, 1.6, 50.0)
	b_ridge.material = mat_roof
	r_ridge.mesh = b_ridge
	r_ridge.position = Vector3(35.7, 21.9, 8.7)
	roof_node.add_child(r_ridge)

	var r_peak := MeshInstance3D.new()
	var b_peak := BoxMesh.new()
	b_peak.size = Vector3(48.0, 0.9, 28.0)
	b_peak.material = mat_roof
	r_peak.mesh = b_peak
	r_peak.position = Vector3(35.7, 23.0, 8.7)
	roof_node.add_child(r_peak)

	# --- Interior Room Lighting ---
	# In world coordinates (scale 0.45 applied)
	var lights_group := Node3D.new()
	lights_group.name = "HouseLights"
	home_node.add_child(lights_group)

	var room_lights := [
		# Living Room Hall (Plane_014)
		{"pos": Vector3(23.08, 10.5, -2.35), "col": Color(1.0, 0.88, 0.70), "energy": 1.4, "range": 22.0},
		# Right Family Hall (Plane_019)
		{"pos": Vector3(62.47, 10.5, 13.58), "col": Color(1.0, 0.85, 0.65), "energy": 1.3, "range": 24.0},
		# Left Front Bedroom (Plane_002)
		{"pos": Vector3(-3.51, 10.5, -12.70), "col": Color(0.95, 0.82, 0.68), "energy": 1.1, "range": 16.0},
		# Left Mid Bedroom (Plane_003)
		{"pos": Vector3(-3.51, 10.5, 3.80), "col": Color(0.95, 0.82, 0.68), "energy": 1.1, "range": 16.0},
		# Back Kitchen / Dining (Plane_006)
		{"pos": Vector3(29.84, 10.5, 42.55), "col": Color(1.0, 0.92, 0.80), "energy": 1.3, "range": 18.0},
		# Back Right Bedroom (Plane_020)
		{"pos": Vector3(79.09, 10.5, 43.34), "col": Color(0.95, 0.80, 0.65), "energy": 1.1, "range": 16.0},
		# Front Porch Light (above front door)
		{"pos": Vector3(9.02, 6.2, -8.5), "col": Color(1.0, 0.82, 0.55), "energy": 1.5, "range": 14.0},
		# Back Porch Light (above Room 16 kitchen back door)
		{"pos": Vector3(76.5, 6.2, 53.5), "col": Color(1.0, 0.82, 0.55), "energy": 1.5, "range": 14.0},
	]

	var is_mobile := OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios")
	for ld in room_lights:
		var lt := OmniLight3D.new()
		lt.position = ld["pos"]
		lt.light_color = ld["col"]
		lt.light_energy = ld["energy"]
		lt.omni_range = ld["range"]
		lt.omni_attenuation = 1.35
		lt.shadow_enabled = not is_mobile
		lt.distance_fade_enabled = true
		lt.distance_fade_begin = 20.0
		lt.distance_fade_shadow = 16.0
		lt.distance_fade_length = 6.0
		lights_group.add_child(lt)

		# Visual ceiling light fixture bulb
		var bulb := MeshInstance3D.new()
		var s_mesh := SphereMesh.new()
		s_mesh.radius = 0.35
		s_mesh.height = 0.55
		s_mesh.material = mat_lamp_glow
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
	var pole := _create_box(Vector3(0.24, pole_h, 0.24), mat_wood_trim, Vector3(0.0, pole_h * 0.5, 0.0))
	pole_root.add_child(pole)

	# Curved metal arm reaching out toward the path
	var arm := _create_box(Vector3(1.8, 0.08, 0.08), mat_metal_dark, Vector3(0.9, pole_h - 0.2, 0.0))
	pole_root.add_child(arm)

	# Cobra-head lamp fixture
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

	# Ground plane (X: -120 to +160, Z: -170 to +80) split into 4 slabs around the
	# entire interior BasementCellar footprint (X: 2.0..15.0, Z: 9.0..19.4) so grass never
	# Z-fights with the basement ceiling or hallway floor slabs.
	var slabs := [
		[Vector2(-120.0, 2.0),   Vector2(-170.0, 80.0)],   # West of cellar
		[Vector2(15.0,  160.0),  Vector2(-170.0, 80.0)],   # East of cellar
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
		var step_vis := _create_box(Vector3(step_w + 0.04, step_h, width), mat, Vector3(sx, sy, start_pos.z))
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
		_add_solid_box(cellar, Vector3(hx1 - hx0, 0.10, hz1 - hz0), mat_wood, Vector3((hx0 + hx1) * 0.5, -0.045, (hz0 + hz1) * 0.5))

	# Full-height molded concrete stairwell side walls (Y=-3.20..+0.005) + West doorway header (Y=-0.72..+0.005)
	# Encloses both sides of the staircase down to the cellar floor so players cannot slip behind/under stairs.
	_add_solid_box(cellar, Vector3(5.025, 3.205, 0.14), mat_cellar_wall, Vector3(12.1125, -1.5975, 12.93))
	_add_solid_box(cellar, Vector3(5.025, 3.205, 0.14), mat_cellar_wall, Vector3(12.1125, -1.5975, 15.27))
	_add_solid_box(cellar, Vector3(0.14,  0.725, 2.48), mat_cellar_wall, Vector3(9.53,    -0.3575, 14.10))

	# Guard railings seated flush on top of the stairwell collar (open on East X=14.625 to descend)
	_add_solid_box(cellar, Vector3(0.12,  0.90, 2.46), mat_wood_trim, Vector3(9.53,    0.455, 14.10))
	_add_solid_box(cellar, Vector3(5.025, 0.90, 0.12), mat_wood_trim, Vector3(12.1125, 0.455, 12.93))
	_add_solid_box(cellar, Vector3(5.025, 0.90, 0.12), mat_wood_trim, Vector3(12.1125, 0.455, 15.27))

	# 2. Underground Cellar directly beneath the house center: X = 2.0..14.8, Z = 9.2..19.2, Floor Y = -3.20
	var floor_y := -3.20
	var ceil_y := -0.72
	var wall_h := 2.48
	var wall_cy := floor_y + wall_h * 0.5

	# Cellar Floor (small squared cellar tiles stained with dried blood)
	_add_solid_box(cellar, Vector3(13.0, 0.30, 10.2), mat_cellar_floor, Vector3(8.4, floor_y - 0.15, 14.2))

	# Cellar Ceiling (molded damp concrete, stops cleanly at collar outer faces X=9.46, Z=12.86, Z=15.34)
	_add_solid_box(cellar, Vector3(7.46, 0.30, 10.30), mat_cellar_wall, Vector3(5.73, ceil_y + 0.15, 14.20))
	_add_solid_box(cellar, Vector3(5.49, 0.30, 3.81),  mat_cellar_wall, Vector3(12.205, ceil_y + 0.15, 10.955))
	_add_solid_box(cellar, Vector3(5.49, 0.30, 4.01),  mat_cellar_wall, Vector3(12.205, ceil_y + 0.15, 17.345))

	# Outer Molded Concrete Cellar Walls
	_add_solid_box(cellar, Vector3(0.35, wall_h, 10.2), mat_cellar_wall, Vector3(2.0, wall_cy, 14.2))
	_add_solid_box(cellar, Vector3(0.35, wall_h, 10.2), mat_cellar_wall, Vector3(14.8, wall_cy, 14.2))
	_add_solid_box(cellar, Vector3(13.0, wall_h, 0.35), mat_cellar_wall, Vector3(8.4, wall_cy, 9.2))
	_add_solid_box(cellar, Vector3(13.0, wall_h, 0.35), mat_cellar_wall, Vector3(8.4, wall_cy, 19.2))

	# Basement Stairs: smooth walkable ramp (32.6 deg) descending East (X=14.6, Y=0.0) -> West (X=9.6, Y=-3.20)
	_build_stair_flight_x(cellar, Vector3(9.6, floor_y, 14.1), Vector3(14.6, 0.0, 14.1), 2.18, 16, mat_cellar_wall)
	# Solid masonry fill under steps so nothing can crouch or wedge underneath the stairs
	var b_step_run := 5.0 / 16.0
	var b_step_rise := 3.20 / 16.0
	for bi in range(1, 16):
		var fill_h := float(bi) * b_step_rise
		var fill_x := 9.6 + (float(bi) + 0.5) * b_step_run
		_add_solid_box(cellar, Vector3(b_step_run, fill_h, 2.16), mat_cellar_wall, Vector3(fill_x, floor_y + fill_h * 0.5, 14.1))

	# 3. 4 Individual Holding Cells along North (Z=9.4..12.8) and South (Z=15.6..19.0)
	# Central corridor runs along Z=12.8..15.6 straight from the bottom of the stairs (X=9.6).
	# East cell walls (X=9.48) meet the outer walls and stairwell side walls cleanly so no empty back room is reachable.
	_add_solid_box(cellar, Vector3(0.24, wall_h, 3.4),   mat_cellar_wall, Vector3(5.9,  wall_cy, 11.1))
	_add_solid_box(cellar, Vector3(0.24, wall_h, 3.4),   mat_cellar_wall, Vector3(5.9,  wall_cy, 17.3))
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
	cellar_light.light_color = Color(0.85, 0.65, 0.42)
	cellar_light.light_energy = 0.60
	cellar_light.omni_range = 9.0
	cellar_light.omni_attenuation = 1.6
	cellar_light.position = Vector3(6.2, floor_y + 2.55, 14.2)
	cellar.add_child(cellar_light)


func _build_attic_and_stairs(parent: Node3D) -> void:
	var attic := Node3D.new()
	attic.name = "HouseAttic"
	parent.add_child(attic)

	# 1. Ground-floor Ceiling / Attic Wooden Floor (Y = 4.90, top surface at Y = 5.02)
	# Covers the house (-11..41, -13..25) around the Dining Room Attic Stairwell Opening (X: 24.6..30.5, Z: 6.2..9.2)
	var attic_y := 5.02
	var ceil_slabs := [
		[Vector2(-11.0, 24.6), Vector2(-13.0, 25.0)],  # West of stairwell
		[Vector2(30.5,  41.0), Vector2(-13.0, 25.0)],  # East of stairwell
		[Vector2(24.6,  30.5), Vector2(-13.0, 6.2)],   # North of stairwell
		[Vector2(24.6,  30.5), Vector2(9.2,   25.0)],  # South of stairwell
	]
	for cs in ceil_slabs:
		var x0: float = cs[0].x
		var x1: float = cs[0].y
		var z0: float = cs[1].x
		var z1: float = cs[1].y
		_add_solid_box(attic, Vector3(x1 - x0, 0.24, z1 - z0), mat_wood, Vector3((x0 + x1) * 0.5, attic_y - 0.12, (z0 + z1) * 0.5))

	# 2. 2-Flight Switchback Attic Staircase in the open Dining Room space (X: 24.8..30.4, Z: 6.25..9.15)
	# Clear of CenterWallTabletop (X<=23.53), CircularDiningTable (X>=34.0), and Cube_011 wall (Z>=9.42).
	# Flight 1: X=24.8 (Y=0.0) -> X=28.8 (Y=2.51) along Z=6.95 (North side, facing Dining Room)
	_build_stair_flight_x(attic, Vector3(24.8, 0.0, 6.95), Vector3(28.8, 2.51, 6.95), 1.25, 14, mat_wood_trim)
	# Mid-Landing at X=28.8..30.4, Z=6.25..9.15, top Y=2.51
	_add_solid_box(attic, Vector3(1.6, 0.22, 2.9), mat_wood_trim, Vector3(29.6, 2.40, 7.70))
	# Flight 2: X=28.8 (Y=2.51) -> X=24.8 (Y=5.02) along Z=8.45 (South side along wall)
	_build_stair_flight_x(attic, Vector3(28.8, 2.51, 8.45), Vector3(24.8, attic_y, 8.45), 1.25, 14, mat_wood_trim)

	# Cleanly seal off the staircase interior (no exposed poles or clunky frames):
	# 1. Solid center partition wall separating Flight 1 (North) and Flight 2 (South)
	_add_solid_box(attic, Vector3(4.14, attic_y, 0.18), mat_wall, Vector3(26.73, attic_y * 0.5, 7.70))
	# 2. Seal off the hollow void underneath the Mid-Landing (X >= 28.80, Y = 0.0..2.30)
	_add_solid_box(attic, Vector3(0.16, 2.30, 2.96), mat_wall, Vector3(28.80, 1.15, 7.70))
	# 3. Sloped under-stair soffits sealing the undersides of Flight 1 and Flight 2
	var soffit_len := sqrt(4.0 * 4.0 + 2.51 * 2.51)
	var soffit_ang := atan2(2.51, 4.0)
	var soffit_1 := _create_box(Vector3(soffit_len, 0.24, 1.38), mat_wall, Vector3(26.80, 1.14, 6.91))
	soffit_1.rotation.z = soffit_ang
	attic.add_child(soffit_1)
	var soffit_2 := _create_box(Vector3(soffit_len, 0.24, 1.38), mat_wall, Vector3(26.80, 3.65, 8.49))
	soffit_2.rotation.z = -soffit_ang
	attic.add_child(soffit_2)

	# 2b. Full-height Enclosed Attic Stairwell Walls (Y=0.0..4.78, meeting ceiling slab bottom)
	# Hides the switchback staircase from the Dining Room behind a proper one-way attic entrance & door.
	var sw_h := attic_y - 0.24  # 4.78m
	var sw_cy := sw_h * 0.5
	# North, South, and East enclosing walls
	_add_solid_box(attic, Vector3(6.12, sw_h, 0.16), mat_wall, Vector3(27.56, sw_cy, 6.14))
	_add_solid_box(attic, Vector3(6.12, sw_h, 0.16), mat_wall, Vector3(27.56, sw_cy, 9.26))
	_add_solid_box(attic, Vector3(0.16, sw_h, 2.96), mat_wall, Vector3(30.54, sw_cy, 7.70))
	# West entrance wall (X=24.58): South wall seals under Flight 2, header + jamb frame a 1.18m x 2.22m doorway at Z=6.33..7.51
	_add_solid_box(attic, Vector3(0.16, sw_h,        1.62), mat_wall, Vector3(24.58, sw_cy,       8.37))
	_add_solid_box(attic, Vector3(0.16, sw_h - 2.24, 1.34), mat_wall, Vector3(24.58, 2.24 + (sw_h - 2.24) * 0.5, 6.89))
	_add_solid_box(attic, Vector3(0.16, 2.24,        0.11), mat_wall, Vector3(24.58, 1.12,        6.275))

	# Dark wood doorframe trim around the Attic entrance
	_add_solid_box(attic, Vector3(0.20, 2.24, 0.06), mat_wood_trim, Vector3(24.58, 1.12, 6.31))
	_add_solid_box(attic, Vector3(0.20, 2.24, 0.06), mat_wood_trim, Vector3(24.58, 1.12, 7.53))
	_add_solid_box(attic, Vector3(0.20, 0.08, 1.28), mat_wood_trim, Vector3(24.58, 2.26, 6.92))

	# Interactable hinged wooden Attic Door
	var attic_brass := StandardMaterial3D.new()
	attic_brass.albedo_color = Color(0.76, 0.60, 0.24)
	attic_brass.metallic = 0.78
	attic_brass.roughness = 0.35
	var attic_door := ATTIC_DOOR_SCRIPT.new()
	attic_door.name = "AtticDoor"
	attic_door.position = Vector3(24.58, 0.0, 6.33)
	attic.add_child(attic_door)
	attic_door.setup(1.18, 2.22, -1.0, mat_wood_trim, mat_wood, attic_brass)

	# Warm stairwell sconce light inside the enclosed alcove so stairs are visible when opened
	var stair_light := OmniLight3D.new()
	stair_light.name = "AtticStairwellLight"
	stair_light.light_color = Color(0.95, 0.78, 0.52)
	stair_light.light_energy = 0.42
	stair_light.omni_range = 7.5
	stair_light.omni_attenuation = 1.5
	stair_light.position = Vector3(29.5, 4.2, 7.7)
	attic.add_child(stair_light)

	# 3. Walkable Attic Room above the house (X: 1.0..33.0, Z: -3.0..18.0, Floor Y=5.02, Ceiling Y=7.62)
	var attic_h := 2.60
	var attic_cy := attic_y + attic_h * 0.5
	_add_solid_box(attic, Vector3(0.30, attic_h, 21.0), mat_wood_trim, Vector3(1.0, attic_cy, 7.5))
	_add_solid_box(attic, Vector3(0.30, attic_h, 21.0), mat_wood_trim, Vector3(33.0, attic_cy, 7.5))
	_add_solid_box(attic, Vector3(32.0, attic_h, 0.30), mat_wood_trim, Vector3(17.0, attic_cy, -3.0))
	_add_solid_box(attic, Vector3(32.0, attic_h, 0.30), mat_wood_trim, Vector3(17.0, attic_cy, 18.0))
	# Attic ceiling / underside of roof
	_add_solid_box(attic, Vector3(32.4, 0.25, 21.4), mat_wood, Vector3(17.0, attic_y + attic_h + 0.125, 7.5))

	# Guard railings around the Attic Stairwell Opening at Y=5.02 (West X=24.6 is open exit onto Attic floor)
	_add_solid_box(attic, Vector3(5.9, 0.90, 0.12), mat_wood_trim, Vector3(27.55, attic_y + 0.45, 6.20))
	_add_solid_box(attic, Vector3(5.9, 0.90, 0.12), mat_wood_trim, Vector3(27.55, attic_y + 0.45, 9.20))
	_add_solid_box(attic, Vector3(0.12, 0.90, 3.0), mat_wood_trim, Vector3(30.50, attic_y + 0.45, 7.70))

	# Timber attic rafters & dusty storage crates
	for rx in [4.5, 9.0, 13.5, 18.0, 22.5, 27.0, 31.0]:
		var beam := _create_box(Vector3(0.22, 0.28, 21.0), mat_wood_trim, Vector3(float(rx), attic_y + attic_h - 0.14, 7.5))
		attic.add_child(beam)
	_add_solid_box(attic, Vector3(1.1, 0.95, 1.1), mat_wood_trim, Vector3(3.2, attic_y + 0.475, 2.5))
	_add_solid_box(attic, Vector3(0.9, 0.75, 1.4), mat_wood_trim, Vector3(20.0, attic_y + 0.375, 14.5))
	_add_solid_box(attic, Vector3(1.3, 1.10, 0.9), mat_wood_trim, Vector3(16.0, attic_y + 0.55, 1.5))

	# Dim eerie Attic bulb
	var attic_light := OmniLight3D.new()
	attic_light.name = "AtticBulbLight"
	attic_light.light_color = Color(0.90, 0.72, 0.48)
	attic_light.light_energy = 0.45
	attic_light.omni_range = 10.0
	attic_light.omni_attenuation = 1.6
	attic_light.position = Vector3(21.0, attic_y + 2.25, 7.7)
	attic.add_child(attic_light)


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


func _create_coconut_palm(parent: Node3D, pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	parent.add_child(tree)

	var trunk_mat := mat_wood_trim
	var frond_mat := StandardMaterial3D.new()
	frond_mat.albedo_color = Color(0.18, 0.32, 0.14)
	frond_mat.roughness = 0.85

	# Segmented leaning trunk
	var h := 8.5 + randf_range(-1.0, 1.5)
	var lean := randf_range(3.0, 8.0)
	var trunk := _create_box(Vector3(0.38, h, 0.38), trunk_mat, Vector3(0.0, h * 0.5, 0.0))
	trunk.rotation_degrees.z = lean
	tree.add_child(trunk)

	# Palm crown fronds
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

	if not Engine.is_editor_hint() and not parent.has_node("HouseAmbiencePlayer"):
		var amb_stream := load("res://assets/audio/ambience_house_wind.wav") as AudioStreamWAV
		if amb_stream:
			amb_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			var amb_player := AudioStreamPlayer.new()
			amb_player.name = "HouseAmbiencePlayer"
			amb_player.stream = amb_stream
			amb_player.volume_db = -19.0
			amb_player.autoplay = true
			parent.add_child(amb_player)
			amb_player.play()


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
							bm.size.x = 8.60
							r_mi.mesh = bm
							r_mi.position.x = 44.38 - gar.position.x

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
		{"sz": Vector3(total_w, header_h, wall_depth), "pos": Vector3(total_w * 0.5, total_h - header_h * 0.5, 0.0)},
	]
	if with_sill:
		parts.append({"sz": Vector3(total_w, 0.025, wall_depth), "pos": Vector3(total_w * 0.5, 0.0125, 0.0)})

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
		var gx := clampi(int(((cx + 1.0) * 0.5) * float(cols)), 0, cols - 1)
		var gz := clampi(int(((cz + 1.0) * 0.5) * float(rows)), 0, rows - 1)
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
