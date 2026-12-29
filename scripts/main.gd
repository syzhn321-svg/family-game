@tool
extends Node3D

@onready var players_container: Node3D = $Players
@onready var multiplayer_spawner: MultiplayerSpawner = $MultiplayerSpawner
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var spawn_point: Vector3 = Vector3(11.89, 1.02, 3.24)

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const HOUSE_ENV_SCRIPT := preload("res://scripts/house_environment.gd")
const PONTIANAK_SCENE := preload("res://scenes/pontianak.tscn")
const POCONG_SCENE := preload("res://scenes/pocong.tscn")
const INTRO_CUTSCENE_SCRIPT := preload("res://scripts/intro_cutscene.gd")
const FLASHLIGHT_PICKUP_SCRIPT := preload("res://scripts/flashlight_pickup.gd")
const SANITY_PILLS_PICKUP_SCRIPT := preload("res://scripts/sanity_pills_pickup.gd")
const BATTERY_PICKUP_SCRIPT := preload("res://scripts/battery_pickup.gd")
const PLACED_LANTERN_SCRIPT := preload("res://scripts/placed_lantern.gd")
const WORLD_ITEM_PICKUP_SCRIPT := preload("res://scripts/world_item_pickup.gd")
const DROPPED_ITEM_PHYSICS_SCRIPT := preload("res://scripts/dropped_item_physics.gd")
const RETRO_VHS_SHADER := preload("res://shaders/retro_vhs.gdshader")
const AUDIO_BANK := preload("res://scripts/audio_bank.gd")

signal enemy_revealed_changed(revealed: bool, reason: String)

const CELLAR_SPAWN_POINTS: Array[Vector3] = [
	Vector3(4.1, -3.1, 11.1),  # Cell 1 (North-West)
	Vector3(7.7, -3.1, 11.1),  # Cell 2 (North-East)
	Vector3(4.1, -3.1, 17.3),  # Cell 3 (South-West)
	Vector3(7.7, -3.1, 17.3),  # Cell 4 (South-East)
]

const CELLAR_PICKUP_POINTS: Array[Vector3] = [
	Vector3(4.05, -3.20, 12.25),  # Inside Cell 1 beside CellDoor_1
	Vector3(7.85, -3.20, 12.25),  # Inside Cell 2 beside CellDoor_2
	Vector3(4.05, -3.20, 16.15),  # Inside Cell 3 beside CellDoor_3
	Vector3(7.85, -3.20, 16.15),  # Inside Cell 4 beside CellDoor_4
]

const SANITY_PILLS_MIN: int = 3
const SANITY_PILLS_MAX: int = 4

const INDOOR_TABLE_SPECS: Array[Dictionary] = [
	{"root": "HouseFurniture", "path": "Room1_MasterBedroom/VanityTable", "offset": Vector3(0.34, 0.72, 0.06)},
	{"root": "HouseFurniture", "path": "Room1_MasterBedroom/VanityTable", "offset": Vector3(-0.32, 0.72, 0.06)},
	{"root": "HouseFurniture", "path": "Room5_11_BedroomSuite/StudyDesk", "offset": Vector3(0.38, 0.75, 0.04)},
	{"root": "HouseFurniture", "path": "Room5_11_BedroomSuite/StudyDesk", "offset": Vector3(-0.32, 0.75, 0.04)},
	{"root": "HouseFurniture", "path": "Room7_GuestLivingRoom/GuestCoffeeTable_7", "offset": Vector3(0.0, 0.42, 0.0)},
	{"root": "HouseFurniture", "path": "Room8_GuestLivingRoom/GuestCoffeeTable_8", "offset": Vector3(0.0, 0.45, 0.0)},
	{"root": "HouseFurniture", "path": "Room9_GuestLivingRoom/SofaSideTable_9", "offset": Vector3(0.0, 0.55, 0.0)},
	{"root": "HouseFurniture", "path": "Room10_DiningRoom/CenterWallTabletop", "offset": Vector3(0.0, 0.90, -1.35)},
	{"root": "HouseFurniture", "path": "Room10_DiningRoom/CenterWallTabletop", "offset": Vector3(0.0, 0.90, 1.35)},
	{"root": "HouseFurniture", "path": "Room10_DiningRoom/CircularDiningTable", "offset": Vector3(0.0, 0.78, 0.0)},
	{"root": "HouseFurniture", "path": "Room12_Bedroom/StudyDesk", "offset": Vector3(-0.38, 0.75, 0.04)},
	{"root": "HouseFurniture", "path": "Room12_Bedroom/StudyDesk", "offset": Vector3(0.32, 0.75, 0.04)},
	{"root": "HouseFurniture", "path": "Room15_Bedroom/Nightstand_15_Left", "offset": Vector3(0.0, 0.55, 0.0)},
	{"root": "HouseFurniture", "path": "Room15_Bedroom/Nightstand_15_Right", "offset": Vector3(0.0, 0.55, 0.0)},
	{"root": "HouseFurniture", "path": "Room16_Kitchen/KitchenCounter_Main", "offset": Vector3(0.0, 0.90, -2.05)},
	{"root": "HouseFurniture", "path": "Room16_Kitchen/KitchenCounter_Main", "offset": Vector3(0.0, 0.90, 0.0)},
	{"root": "InteriorMazeFurnishings", "path": "Room6_Furnishings/Rm6_HallConsole_North", "offset": Vector3(0.42, 0.86, 0.02)},
	{"root": "InteriorMazeFurnishings", "path": "Room6_Furnishings/Rm6_LivingCoffeeTable", "offset": Vector3(0.0, 0.44, 0.0)},
	{"root": "InteriorMazeFurnishings", "path": "Room6_Furnishings/Rm6_HallConsole_South", "offset": Vector3(0.0, 0.88, 0.02)},
	{"root": "InteriorMazeFurnishings", "path": "Rooms789_GuestParlorFurnishings/Rm8_ParlorCredenza", "offset": Vector3(0.42, 0.90, 0.02)},
	{"root": "InteriorMazeFurnishings", "path": "Rooms1016_DiningKitchenFurnishings/Rm10_SouthHallConsole", "offset": Vector3(0.55, 0.88, 0.02)},
	{"root": "InteriorMazeFurnishings", "path": "Rooms1016_DiningKitchenFurnishings/Rm16_KitchenIsland", "offset": Vector3(0.0, 0.90, -0.45)},
	{"root": "InteriorMazeFurnishings", "path": "Rooms1016_DiningKitchenFurnishings/Rm16_KitchenIsland", "offset": Vector3(0.0, 0.90, 0.45)},
	{"root": "InteriorMazeFurnishings", "path": "Bedroom_Furnishings/Rm3_Dresser_South", "offset": Vector3(0.0, 0.95, 0.02)},
	{"root": "InteriorMazeFurnishings", "path": "Bedroom_Furnishings/Rm15_Dresser_West", "offset": Vector3(0.38, 1.05, 0.02)},
	{"root": "HouseAttic", "path": "AtticFurnishings/AtticTable_Center", "offset": Vector3(0.0, 0.78, 0.0)},
	{"root": "HouseAttic", "path": "AtticFurnishings/AtticWorkbench_East", "offset": Vector3(0.0, 0.88, 0.0)},
	{"root": "HouseAttic", "path": "AtticFurnishings/AtticCrateStack_West", "offset": Vector3(0.0, 0.86, 0.0)},
]

const GARAGE_TABLE_SPECS: Array[Dictionary] = [
	{"root": "HouseFurniture", "path": "Exterior_RoofedGarage/GarageWorkbench", "offset": Vector3(0.0, 0.90, 0.35)},
	{"root": "GarageBackShack", "path": "BackWallShelves", "offset": Vector3(0.0, 0.96, 0.0)},
	{"root": "GarageBackShack", "path": "ShackStorageCabinet", "offset": Vector3(0.0, 1.09, 0.0)},
	{"root": "GarageBackShack", "path": "ShackToolDresser", "offset": Vector3(0.0, 0.87, 0.0)},
]

const OUTER_CONTAINER_IDS: Array[String] = [
	"garage_workbench",
	"shack_cabinet",
	"shack_tool_drawer",
	"ward_drawer_garagebackshack_shackhidingwardrobe",
]

const MIN_INDOOR_GRILLE_KEYS: int = 2
const OUTDOOR_LOOT_MIN: int = 4
const OUTDOOR_LOOT_MAX: int = 5

const BARN_PEN_SPECS: Array[Dictionary] = [
	{"root": "RaisedAnimalBarn", "path": "Cage_Left_1", "offset": Vector3(40.08, 2.32, 27.64)},
	{"root": "RaisedAnimalBarn", "path": "Cage_Left_2", "offset": Vector3(42.28, 2.32, 27.64)},
	{"root": "RaisedAnimalBarn", "path": "Cage_Left_3", "offset": Vector3(44.48, 2.32, 27.64)},
	{"root": "RaisedAnimalBarn", "path": "Cage_Right_1", "offset": Vector3(40.08, 2.32, 31.46)},
	{"root": "RaisedAnimalBarn", "path": "Cage_Right_2", "offset": Vector3(42.28, 2.32, 31.46)},
	{"root": "RaisedAnimalBarn", "path": "Cage_Right_3", "offset": Vector3(44.48, 2.32, 31.46)},
]

const ESCAPE_ITEM_LABELS := {
	"key_grille_living": "Living Grille Key",
	"key_grille_guest": "Guest Grille Key",
	"key_grille_porch": "Porch Side Key",
	"key_grille_garage": "Garage Grille Key",
	"key_grille_kitchen": "Back Door Key",
	"key_front_gate": "Front Gate Key",
	"key_back_gate": "Back Gate Key",
	"bolt_cutter": "Bolt Cutter",
	"crowbar": "Crowbar",
	"gate_fuse": "Gate Fuse",
	"car_battery": "Car Battery",
	"spark_plug": "Spark Plug",
	"petrol_can": "Petrol Can",
	"air_gun": "Air Gun",
	"car_key": "Car Key",
	"well_crank": "Well Crank",
}

const FRONT_ESCAPE_Z: float = -121.0
const BACK_ESCAPE_Z: float = 36.2
const EXTRACTION_DURATION: float = 20.0

var house_env: Node = null
var pontianak_node: Node = null
var pocong_node: Node = null
var intro_cutscene: Node3D = null
var intro_active: bool = true
var enemy_reveal_mode: String = "triggered"
var enemy_revealed: bool = false
var _current_house_decay_state: int = 0
const DECAY_TRANSITION_DURATION: float = 1.10
const DECAY_SWAP_TIME: float = 0.56
var _decay_transition_active: bool = false
var _decay_transition_time: float = 0.0
var _decay_transition_from: int = 0
var _decay_transition_target: int = 0
var _decay_transition_swapped: bool = false
var _decay_sfx_player: AudioStreamPlayer = null
static var _decay_sfx_cache: Dictionary = {}
var _enemy_reveal_timer: Timer = null
var _spawn_slot: int = 0
var _shuffled_cell_indices: Array[int] = [0, 1, 2, 3]
var _occupied_cells: Dictionary = {}
var _cell_pickups: Dictionary = {}
var current_day: int = 1
const MAX_DAYS: int = 3
var _day_transition_active: bool = false
var _clients_in_world: Dictionary = {1: true}
var _world_players_spawned: bool = false
var _dropped_item_seq: int = 0
var _waiting_cam: Camera3D = null
var _waiting_overlay: CanvasLayer = null  # cell_idx -> {"mode": String, "owner": int}
var _retro_layer: CanvasLayer = null
var _retro_rect: ColorRect = null
var _is_exiting_scene: bool = false
var _escape_item_entries: Array = []
var _container_item_map: Dictionary = {}
var _well_item_id: String = ""
var _sanity_pills_entries: Array = []
var _sanity_pills_container_ids: Array[String] = []
var _battery_pack_entries: Array = []
var _safe_code: String = ""
var _safe_clue_indices: Array = []
var _placed_lanterns: Dictionary = {}  # lantern_id -> Node3D
var _managed_static_omnis: Array[Dictionary] = []
var _static_omni_cull_accum: float = 0.0
var _escaped_peers: Dictionary = {}
var _extraction_active: bool = false
var _extraction_remaining: float = 0.0
var _last_extraction_sec: int = -1
var _match_ended: bool = false
var _match_elapsed_sec: float = 0.0
var _first_escape_route: String = ""
var _extraction_hud: CanvasLayer = null
var _extraction_label: Label = null
var _victory_layer: CanvasLayer = null


func _ready() -> void:
	# Clean up any previous editor preview children if reopening/reloading
	for old_name in ["HouseEnvironment", "HouseDoors", "GarageBackShack", "UndergroundTunnel", "RaisedAnimalBarn", "PerimeterBrickWall", "PathAndRoad", "TropicalFoliage", "GroundTerrain", "BasementCellar", "HouseAttic", "UvSafeClues", "DecorationsRoot", "GarageCar", "StoneWellCrank", "HorrorAmbienceController", "HouseAmbiencePlayer"]:
		var old_node := get_node_or_null(old_name)
		if old_node and is_instance_valid(old_node):
			old_node.queue_free()

	house_env = HOUSE_ENV_SCRIPT.new()
	add_child(house_env)
	house_env.build(self)

	# When running inside the Godot Editor 3D viewport, stop here (preview mode only)
	if Engine.is_editor_hint():
		return

	if OS.has_feature("mobile"):
		Engine.max_physics_steps_per_frame = 2

	randomize()
	_shuffled_cell_indices = [0, 1, 2, 3]
	_shuffled_cell_indices.shuffle()

	_apply_host_environment_settings()
	_setup_retro_filter()
	_spawn_enemies()
	if players_container:
		if not players_container.child_entered_tree.is_connected(_on_player_node_added):
			players_container.child_entered_tree.connect(_on_player_node_added)
		if not players_container.child_exiting_tree.is_connected(_on_player_node_exiting):
			players_container.child_exiting_tree.connect(_on_player_node_exiting)
	if multiplayer_spawner:
		multiplayer_spawner.spawn_function = Callable(self, "_custom_spawn_player")
	_start_intro_cutscene()
	_collect_managed_static_omnis()
	_update_static_omni_culling(true)

	var net := get_node_or_null("/root/NetworkManager")
	var is_singleplayer_game: bool = (net == null) or net.is_singleplayer or (net.host_settings.get("max_players", 4) == 1 and net.players.size() <= 1 and not net.is_webrtc_mode)

	var is_offline: bool = (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
		or (net == null) \
		or (net.get("peer") == null and net.get("webrtc_mp") == null) \
		or is_singleplayer_game

	if net and net.has_signal("visual_presets_changed") and not net.visual_presets_changed.is_connected(_apply_visual_presets):
		net.visual_presets_changed.connect(_apply_visual_presets)

	# If running in single-player / test mode without active multiplayer session
	if is_offline:
		_spawn_escape_items()
		_spawn_sanity_pills()
		_spawn_battery_packs()
		_init_easter_egg_safe_puzzle()
		_spawn_player(1)
		return

	# Connect disconnect/leave handlers on ALL peers (host and clients)
	if net:
		if not net.player_disconnected.is_connected(_on_player_disconnected):
			net.player_disconnected.connect(_on_player_disconnected)
		if net.has_signal("player_left") and not net.player_left.is_connected(_on_player_left):
			net.player_left.connect(_on_player_left)
		if not net.server_disconnected.is_connected(_on_server_disconnected):
			net.server_disconnected.connect(_on_server_disconnected)

	# Only the host/server spawns players once peers have entered main.tscn
	if multiplayer.is_server():
		_spawn_escape_items()
		_spawn_sanity_pills()
		_spawn_battery_packs()
		_init_easter_egg_safe_puzzle()
		_clients_in_world = {1: true}
		_world_players_spawned = false
		if net:
			if not net.player_connected.is_connected(_on_player_connected):
				net.player_connected.connect(_on_player_connected)
			if _are_all_clients_in_world():
				_spawn_all_lobby_players()
			else:
				get_tree().create_timer(3.0).timeout.connect(func() -> void:
					if not _world_players_spawned:
						_spawn_all_lobby_players()
				)
		else:
			_spawn_player(1)
	else:
		_rpc_client_entered_world.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_entered_world() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	_clients_in_world[sender_id] = true
	_sync_world_state_to_peer(sender_id)
	if _world_players_spawned:
		_spawn_player(sender_id)
	elif _are_all_clients_in_world():
		_spawn_all_lobby_players()


func _are_all_clients_in_world() -> bool:
	var net := get_node_or_null("/root/NetworkManager")
	if not net:
		return true
	for pid in net.players:
		if not _clients_in_world.has(pid):
			return false
	return true


func _spawn_all_lobby_players() -> void:
	if _world_players_spawned or not multiplayer.is_server():
		return
	_world_players_spawned = true
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		if not net.players.has(1):
			_spawn_player(1)
		for peer_id in net.players:
			_spawn_player(peer_id)
	else:
		_spawn_player(1)


func _exit_tree() -> void:
	_is_exiting_scene = true
	if Engine.is_editor_hint():
		return
	if OS.has_feature("mobile"):
		Engine.max_physics_steps_per_frame = 8
	if players_container and is_instance_valid(players_container):
		if players_container.child_entered_tree.is_connected(_on_player_node_added):
			players_container.child_entered_tree.disconnect(_on_player_node_added)
		if players_container.child_exiting_tree.is_connected(_on_player_node_exiting):
			players_container.child_exiting_tree.disconnect(_on_player_node_exiting)
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		if net.player_disconnected.is_connected(_on_player_disconnected):
			net.player_disconnected.disconnect(_on_player_disconnected)
		if net.has_signal("player_left") and net.player_left.is_connected(_on_player_left):
			net.player_left.disconnect(_on_player_left)
		if net.server_disconnected.is_connected(_on_server_disconnected):
			net.server_disconnected.disconnect(_on_server_disconnected)
		if net.player_connected.is_connected(_on_player_connected):
			net.player_connected.disconnect(_on_player_connected)
		if net.has_signal("visual_presets_changed") and net.visual_presets_changed.is_connected(_apply_visual_presets):
			net.visual_presets_changed.disconnect(_apply_visual_presets)
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = 1.0


func _setup_retro_filter() -> void:
	if _retro_layer and is_instance_valid(_retro_layer):
		return
	_retro_layer = CanvasLayer.new()
	_retro_layer.name = "RetroFilterLayer"
	_retro_layer.layer = 1
	add_child(_retro_layer)

	_retro_rect = ColorRect.new()
	_retro_rect.name = "RetroVHSOverlay"
	_retro_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_retro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = RETRO_VHS_SHADER
	_retro_rect.material = mat
	_retro_layer.add_child(_retro_rect)

	_apply_visual_presets()


func _apply_visual_presets() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var scale_preset: String = str(net.get_render_scale_preset()) if (net and net.has_method("get_render_scale_preset")) else "Normal"
	var vhs_preset: String = str(net.get_vhs_preset()) if (net and net.has_method("get_vhs_preset")) else "Normal"

	var scale_val := 0.35
	var snap_enabled := true
	match scale_preset:
		"Native":
			scale_val = 1.0
			snap_enabled = false
		"High":
			scale_val = 0.55
		"Low":
			scale_val = 0.22
		_:
			scale_val = 0.35

	var vhs_enabled := (vhs_preset != "Off")
	var mat := _retro_rect.material as ShaderMaterial if _retro_rect else null
	if mat:
		var vp := get_viewport()
		var vp_h := float(vp.get_visible_rect().size.y) if vp else 720.0
		var virt_h := clampf(roundf(vp_h * scale_val), 160.0, 1080.0) if snap_enabled else 360.0
		mat.set_shader_parameter("enable_pixel_snap", snap_enabled)
		mat.set_shader_parameter("enable_vhs_fx", vhs_enabled)
		mat.set_shader_parameter("pixel_height", virt_h)
		match vhs_preset:
			"Light":
				mat.set_shader_parameter("color_levels", 32.0)
				mat.set_shader_parameter("dither_strength", 0.45)
				mat.set_shader_parameter("chromatic_aberration", 0.0012)
				mat.set_shader_parameter("scanline_strength", 0.055)
				mat.set_shader_parameter("noise_strength", 0.018)
				mat.set_shader_parameter("vignette_strength", 0.22)
			"Heavy":
				mat.set_shader_parameter("color_levels", 14.0)
				mat.set_shader_parameter("dither_strength", 1.0)
				mat.set_shader_parameter("chromatic_aberration", 0.0038)
				mat.set_shader_parameter("scanline_strength", 0.16)
				mat.set_shader_parameter("noise_strength", 0.058)
				mat.set_shader_parameter("vignette_strength", 0.48)
			_:
				mat.set_shader_parameter("color_levels", 20.0)
				mat.set_shader_parameter("dither_strength", 0.80)
				mat.set_shader_parameter("chromatic_aberration", 0.0024)
				mat.set_shader_parameter("scanline_strength", 0.11)
				mat.set_shader_parameter("noise_strength", 0.038)
				mat.set_shader_parameter("vignette_strength", 0.36)

	if _retro_layer and is_instance_valid(_retro_layer):
		_retro_layer.visible = snap_enabled or vhs_enabled
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = scale_val


func _apply_host_environment_settings() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var atmosphere: String = "Midnight"
	if net:
		atmosphere = net.host_settings.get("atmosphere", "Midnight")
	
	if not world_env or not world_env.environment:
		return
	
	# Duplicate environment instance so edits don't contaminate disk cache
	world_env.environment = world_env.environment.duplicate()
	var env := world_env.environment
	
	if atmosphere == "Midnight":
		# 1. Extinguish sun completely
		if sun_light:
			sun_light.visible = false
			sun_light.light_energy = 0.0
		
		# 2. Complete pitch black background (no glowing sky)
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.0, 0.0, 0.0, 1.0)
		env.background_energy_multiplier = 0.0
		
		# 3. Disable all ambient bounce lighting
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.0, 0.0, 0.0, 1.0)
		env.ambient_light_energy = 0.0
		
		# 4. Disable sky reflections & glowing aura
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.glow_enabled = false
		print("World: Midnight atmosphere applied — PITCH BLACK mode active.")
	else:
		# Dim twilight dusk
		if sun_light:
			sun_light.visible = true
			sun_light.light_energy = 0.25
			sun_light.light_color = Color(0.9, 0.55, 0.35)
		
		env.background_mode = Environment.BG_SKY
		env.background_energy_multiplier = 0.3
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.12, 0.1, 0.15, 1.0)
		env.ambient_light_energy = 0.15
		print("World: Dusk atmosphere applied.")


func _start_intro_cutscene() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		enemy_reveal_mode = str(net.host_settings.get("enemy_reveal", "triggered"))
	else:
		enemy_reveal_mode = "triggered"

	intro_active = true
	intro_cutscene = INTRO_CUTSCENE_SCRIPT.new()
	intro_cutscene.name = "IntroCutscene"
	intro_cutscene.enemy_reveal_mode = enemy_reveal_mode
	intro_cutscene.spawn_origin = spawn_point
	intro_cutscene.cutscene_finished.connect(_on_intro_cutscene_finished)
	add_child(intro_cutscene)


func _on_player_node_added(node: Node) -> void:
	if not node.has_method("set_cutscene_mode"):
		return
	get_tree().process_frame.connect(func() -> void:
		if not is_instance_valid(node) or not node.is_multiplayer_authority():
			return
		_clear_waiting_for_host_camera()
		if intro_active:
			if intro_cutscene and is_instance_valid(intro_cutscene):
				intro_cutscene.spawn_origin = node.global_position
			node.set_cutscene_mode(true)
		else:
			node.set_cutscene_mode(false)
	, CONNECT_ONE_SHOT)


func _on_intro_cutscene_finished() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var max_days: int = int(net.host_settings.get("max_days", 3)) if net else MAX_DAYS
	var day_layer := _show_day_banner(_get_day_title(1, max_days))
	await get_tree().create_timer(2.2).timeout
	if _is_exiting_scene or not is_inside_tree():
		return
	if day_layer and is_instance_valid(day_layer):
		day_layer.queue_free()

	intro_active = false
	var found_local := false
	if is_instance_valid(players_container):
		for p in players_container.get_children():
			if is_instance_valid(p) and p.is_multiplayer_authority() and p.has_method("set_cutscene_mode"):
				found_local = true
				p.set_cutscene_mode(false)
	if not found_local:
		_show_waiting_for_host_camera()
	_setup_enemy_reveal_rule()
	_update_static_omni_culling(true)


func _show_waiting_for_host_camera() -> void:
	if not _waiting_cam or not is_instance_valid(_waiting_cam):
		_waiting_cam = Camera3D.new()
		_waiting_cam.name = "WaitingForHostCamera"
		_waiting_cam.fov = 64.0
		add_child(_waiting_cam)
		_waiting_cam.global_position = Vector3(11.89, 1.8, 14.2)
		_waiting_cam.look_at(Vector3(11.89, 1.4, 10.0), Vector3.UP)
	_waiting_cam.current = true
	if not _waiting_overlay or not is_instance_valid(_waiting_overlay):
		_waiting_overlay = CanvasLayer.new()
		_waiting_overlay.layer = 50
		add_child(_waiting_overlay)
		var bg := ColorRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.02, 0.02, 0.03, 0.92)
		_waiting_overlay.add_child(bg)
		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_CENTER)
		lbl.text = "SYNCING WITH HOST..."
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 30 if _is_mobile_ui() else 22)
		lbl.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
		_waiting_overlay.add_child(lbl)


func _clear_waiting_for_host_camera() -> void:
	if _waiting_cam and is_instance_valid(_waiting_cam):
		_waiting_cam.queue_free()
	_waiting_cam = null
	if _waiting_overlay and is_instance_valid(_waiting_overlay):
		_waiting_overlay.queue_free()
	_waiting_overlay = null


func _setup_enemy_reveal_rule() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		enemy_reveal_mode = str(net.host_settings.get("enemy_reveal", "triggered"))
	else:
		enemy_reveal_mode = "triggered"

	if enemy_reveal_mode == "immediate":
		reveal_enemy("immediate")
		return

	# Delayed mode uses a 60s grace period; Triggered mode waits for an external
	# trigger (or a 90s backup timer so players cannot stall indefinitely).
	var wait_sec := 60.0 if enemy_reveal_mode == "delayed" else 90.0
	_enemy_reveal_timer = Timer.new()
	_enemy_reveal_timer.name = "EnemyRevealTimer"
	_enemy_reveal_timer.one_shot = true
	_enemy_reveal_timer.wait_time = wait_sec
	_enemy_reveal_timer.timeout.connect(func() -> void:
		reveal_enemy("timer")
	)
	add_child(_enemy_reveal_timer)
	_enemy_reveal_timer.start()


func reveal_enemy(reason: String = "trigger") -> void:
	if enemy_revealed:
		return
	enemy_revealed = true
	if _enemy_reveal_timer and is_instance_valid(_enemy_reveal_timer):
		_enemy_reveal_timer.stop()
	print("World: Enemy revealed (mode=%s, reason=%s)." % [enemy_reveal_mode, reason])
	if pontianak_node and pontianak_node.has_method("set_active"):
		pontianak_node.set_active(true)
	if pocong_node and pocong_node.has_method("set_active"):
		pocong_node.set_active(true)
	var animate_decay: bool = (reason != "immediate" and reason != "sync")
	set_house_decay_state(1, false, animate_decay)
	enemy_revealed_changed.emit(true, reason)


func set_house_decay_state(state: int, force_reset: bool = false, animate: bool = false) -> void:
	var clamped: int = clampi(state, 0, 2)
	var prev_state: int = _current_house_decay_state
	var dressing := get_node_or_null("PsxWorldDressing")
	if dressing and dressing.has_method("set_decay_state"):
		prev_state = maxi(prev_state, int(dressing.get("current_decay_state")))
	var target_state: int = clamped if force_reset else maxi(prev_state, clamped)
	if animate and not force_reset and target_state > prev_state and not intro_active and not _day_transition_active:
		_current_house_decay_state = target_state
		if _decay_transition_active:
			_decay_transition_target = maxi(_decay_transition_target, target_state)
			_decay_transition_swapped = false
			_decay_transition_time = minf(_decay_transition_time, 0.40)
		else:
			_decay_transition_active = true
			_decay_transition_time = 0.0
			_decay_transition_from = prev_state
			_decay_transition_target = target_state
			_decay_transition_swapped = false
		if _retro_layer and is_instance_valid(_retro_layer):
			_retro_layer.visible = true
		_play_decay_transition_sfx(target_state)
		return
	_cancel_decay_transition_fx()
	_current_house_decay_state = target_state
	if dressing and dressing.has_method("set_decay_state"):
		dressing.call("set_decay_state", target_state)
	if house_env and house_env.has_method("apply_decay_visual_state"):
		house_env.call("apply_decay_visual_state", target_state)
	_apply_blackout_to_managed_omnis(target_state)


func _set_decay_dropout_shader(value: float) -> void:
	if _retro_rect and is_instance_valid(_retro_rect):
		var mat := _retro_rect.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("decay_dropout", clampf(value, 0.0, 1.0))


func _set_players_power_surge_mult(elec_mult: float, lantern_mult: float) -> void:
	if not is_inside_tree():
		return
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		if p.has_method("set_power_surge_mult"):
			var is_lantern: bool = (str(p.get("flashlight_mode")) == "lantern")
			p.call("set_power_surge_mult", lantern_mult if is_lantern else elec_mult)


func _cancel_decay_transition_fx() -> void:
	_decay_transition_active = false
	_decay_transition_time = 0.0
	_decay_transition_swapped = false
	_set_decay_dropout_shader(0.0)
	_apply_visual_presets()
	_set_players_power_surge_mult(1.0, 1.0)


func _finish_decay_transition_now() -> void:
	if not _decay_transition_active:
		return
	var final_s: int = _decay_transition_target
	_cancel_decay_transition_fx()
	_current_house_decay_state = final_s
	var dressing := get_node_or_null("PsxWorldDressing")
	if dressing and dressing.has_method("set_decay_state"):
		dressing.call("set_decay_state", final_s)
	if house_env and house_env.has_method("apply_decay_visual_state"):
		house_env.call("apply_decay_visual_state", final_s)
	_apply_blackout_to_managed_omnis(final_s)


func _apply_decay_flicker_to_managed_omnis(mult_s1: float, mult_s2: float, mult_porch: float) -> void:
	for entry in _managed_static_omnis:
		var raw_lt: Variant = entry.get("node")
		if not is_instance_valid(raw_lt) or not (raw_lt is OmniLight3D):
			continue
		var lt := raw_lt as OmniLight3D
		if not lt.is_inside_tree() or lt.is_queued_for_deletion():
			continue
		var role: String = str(entry.get("blackout_role", ""))
		if role.is_empty():
			role = str(lt.get_meta("blackout_role", ""))
			entry["blackout_role"] = role
		var role_mult: float = -1.0
		match role:
			"indoor_s1_out":
				role_mult = mult_s1
			"indoor_s2_out":
				role_mult = mult_s2
			"porch":
				role_mult = mult_porch
		if role_mult < 0.0:
			continue
		var orig_e: float = float(entry.get("orig_base_energy", entry.get("base_energy", lt.light_energy)))
		var e: float = maxf(0.0, orig_e * role_mult)
		lt.light_energy = e
		# Never exceed Forward Mobile's 8-light-per-mesh budget by turning on non-desired lights.
		if bool(entry.get("desired", false)) or lt.visible:
			lt.visible = (e > 0.01)


func _step_decay_transition(delta: float) -> void:
	if not _decay_transition_active:
		return
	_decay_transition_time += maxf(delta, 0.0)
	var t: float = _decay_transition_time
	var from_s: int = _decay_transition_from
	var to_s: int = _decay_transition_target

	var s1: float = 0.0
	var s2: float = 0.0
	var porch: float = 0.0
	var dropout: float = 0.0
	var p_elec_mult: float = 1.0
	var p_lantern_mult: float = 1.0

	if t < 0.46:
		# Beat 1: Electrical surge / stutter before the breaker blows
		var surge: float = 0.08
		if t < 0.08:
			surge = 0.12
		elif t < 0.15:
			surge = 1.38
		elif t < 0.21:
			surge = 0.06
		elif t < 0.28:
			surge = 1.15
		elif t < 0.35:
			surge = 0.04
		elif t < 0.41:
			surge = 1.30
		s1 = surge if from_s == 0 else 0.0
		s2 = surge * (1.0 if from_s == 0 else 0.30)
		porch = surge * (1.0 if from_s == 0 else 0.45)
		dropout = clampf((t / 0.46) * 0.26 + (0.12 if surge < 0.2 else 0.0), 0.0, 0.38)
		var sc: float = clampf(surge, 0.0, 1.0)
		p_elec_mult = lerpf(0.18, 0.90, sc)
		p_lantern_mult = lerpf(0.32, 0.85, sc)
	elif t < 0.68:
		# Beat 2: Blackout cut + peak VHS tape dropout hiding the 3D swap
		s1 = 0.0
		s2 = 0.0
		porch = 0.0
		if t < 0.53:
			dropout = lerpf(0.38, 1.0, (t - 0.46) / 0.07)
		elif t <= 0.61:
			dropout = 1.0
		else:
			dropout = lerpf(1.0, 0.32, (t - 0.61) / 0.07)
		p_elec_mult = 0.05
		p_lantern_mult = 0.15
		if t >= DECAY_SWAP_TIME and not _decay_transition_swapped:
			_decay_transition_swapped = true
			var dressing := get_node_or_null("PsxWorldDressing")
			if dressing and dressing.has_method("set_decay_state"):
				dressing.call("set_decay_state", to_s)
			if house_env and house_env.has_method("apply_decay_visual_state"):
				house_env.call("apply_decay_visual_state", to_s)
			_apply_blackout_to_managed_omnis(to_s)
	elif t < DECAY_TRANSITION_DURATION:
		# Beat 3: Recovery / dying aftermath
		var u: float = (t - 0.68) / (DECAY_TRANSITION_DURATION - 0.68)
		dropout = maxf(0.0, (1.0 - clampf(u * 2.4, 0.0, 1.0)) * 0.32 + (0.14 if (t >= 0.76 and t <= 0.81) else 0.0))
		var rec_p: float = lerpf(0.25, 1.0, clampf((t - 0.68) / 0.16, 0.0, 1.0))
		p_elec_mult = rec_p
		p_lantern_mult = rec_p
		s1 = 0.0
		if to_s == 1:
			var k_rec: float = 1.0
			if t < 0.74:
				k_rec = 0.10
			elif t < 0.80:
				k_rec = 0.55
			elif t < 0.87:
				k_rec = 0.14
			elif t < 0.95:
				k_rec = 0.88
			s2 = 0.30 * k_rec
			porch = 0.45 * k_rec
		else:
			s2 = 0.42 if t < 0.75 else 0.0
			porch = 0.25
	else:
		_finish_decay_transition_now()
		return

	_set_decay_dropout_shader(dropout)
	if house_env and house_env.has_method("apply_blackout_flicker_mult"):
		house_env.call("apply_blackout_flicker_mult", s1, s2, porch)
	_apply_decay_flicker_to_managed_omnis(s1, s2, porch)
	_set_players_power_surge_mult(p_elec_mult, p_lantern_mult)


static func _get_decay_transition_sfx(target_state: int) -> AudioStreamWAV:
	var key: int = 2 if target_state >= 2 else 1
	if _decay_sfx_cache.has(key):
		return _decay_sfx_cache[key] as AudioStreamWAV
	var mix_rate: int = 22050
	var dur: float = 1.08
	var total_samples: int = int(roundf(dur * float(mix_rate)))
	var buf := PackedByteArray()
	buf.resize(total_samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41007 + key * 97
	var sub_phase: float = 0.0
	var whine_phase: float = 0.0
	for i in range(total_samples):
		var t: float = float(i) / float(mix_rate)
		var sample: float = 0.0
		if t < 0.46:
			# 50 Hz mains hum + 150 Hz harmonic + crackling arc bursts aligned with surge dips
			var hum: float = sin(t * TAU * 50.0) * 0.24 + sin(t * TAU * 150.0) * 0.14
			var in_dip: bool = (t < 0.08) or (t >= 0.15 and t < 0.21) or (t >= 0.28 and t < 0.35) or (t >= 0.41)
			var env: float = (0.35 if in_dip else 0.95) * clampf(t / 0.03, 0.0, 1.0)
			var arc: float = rng.randf_range(-1.0, 1.0) * (0.34 if in_dip else 0.10)
			if not in_dip and rng.randf() < 0.04:
				arc *= 2.4
			sample = hum * env + arc
		elif t < 0.66:
			# Sharp breaker clack + harsh VHS tape static hiss + deep sub-bass drop
			var u: float = (t - 0.46) / 0.20
			var clack: float = exp(-(t - 0.46) * 90.0) * (0.65 * rng.randf_range(-1.0, 1.0) + 0.35 * sin((t - 0.46) * TAU * 190.0))
			var hiss_env: float = sin(clampf(u, 0.0, 1.0) * PI)
			var hiss: float = rng.randf_range(-1.0, 1.0) * 0.42 * hiss_env
			var sub_freq: float = lerpf(58.0, 26.0, u)
			sub_phase += (TAU * sub_freq) / float(mix_rate)
			var sub_amp: float = (0.60 if key >= 2 else 0.42) * (1.0 - u * 0.35)
			sample = clack + hiss + sin(sub_phase) * sub_amp
		else:
			# Capacitor power-down decay whine
			var u2: float = clampf((t - 0.66) / (dur - 0.66), 0.0, 1.0)
			var wf: float = lerpf(220.0, 55.0, u2)
			whine_phase += (TAU * wf) / float(mix_rate)
			var tail_env: float = pow(1.0 - u2, 2.1)
			sample = sin(whine_phase) * 0.24 * tail_env + sin(t * TAU * 50.0) * 0.06 * tail_env
		var pcm: int = clampi(int(roundf(clampf(sample, -0.96, 0.96) * 32767.0)), -32768, 32767)
		buf.encode_s16(i * 2, pcm)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = buf
	_decay_sfx_cache[key] = wav
	return wav


func _play_decay_transition_sfx(target_state: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _decay_sfx_player == null or not is_instance_valid(_decay_sfx_player):
		_decay_sfx_player = AudioStreamPlayer.new()
		_decay_sfx_player.name = "DecayTransitionSFX"
		_decay_sfx_player.bus = AUDIO_BANK.resolve_bus(&"SFX")
		add_child(_decay_sfx_player)
	_decay_sfx_player.stream = _get_decay_transition_sfx(target_state)
	_decay_sfx_player.volume_db = -3.5 if target_state >= 2 else -5.0
	_decay_sfx_player.play()


@rpc("authority", "call_local", "reliable")
func _rpc_sync_house_decay_state(state: int, force_reset: bool = false) -> void:
	set_house_decay_state(state, force_reset)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_enemy_revealed(reason: String = "sync") -> void:
	reveal_enemy(reason)


func _apply_blackout_to_managed_omnis(state: int) -> void:
	for entry in _managed_static_omnis:
		var raw_lt: Variant = entry.get("node")
		if not is_instance_valid(raw_lt) or not (raw_lt is OmniLight3D):
			continue
		var lt := raw_lt as OmniLight3D
		var role: String = str(entry.get("blackout_role", ""))
		if role.is_empty():
			role = str(lt.get_meta("blackout_role", ""))
			entry["blackout_role"] = role
		var orig_e: float = float(entry.get("orig_base_energy", entry.get("base_energy", lt.light_energy)))
		var mult: float = 1.0
		if state == 1:
			if role == "indoor_s1_out":
				mult = 0.0
			elif role == "indoor_s2_out":
				mult = 0.30
			elif role == "porch":
				mult = 0.45
		elif state >= 2:
			if role == "indoor_s1_out" or role == "indoor_s2_out":
				mult = 0.0
			elif role == "porch":
				mult = 0.25
		var is_off: bool = mult <= 0.001
		entry["blackout_off"] = is_off
		entry["base_energy"] = orig_e * mult
		if is_off:
			entry["desired"] = false
			lt.visible = false
			lt.light_energy = 0.0
	_update_static_omni_culling(true)


func _spawn_enemies() -> void:
	pontianak_node = PONTIANAK_SCENE.instantiate()
	pontianak_node.name = "Pontianak"
	pontianak_node.position = Vector3(24.0, 0.2, 26.5)
	add_child(pontianak_node)

	pocong_node = POCONG_SCENE.instantiate()
	pocong_node.name = "Pocong"
	add_child(pocong_node)

	if pocong_node.has_signal("jumpscare_triggered") and pontianak_node.has_method("alert_to_noise"):
		pocong_node.jumpscare_triggered.connect(func(world_pos: Vector3) -> void:
			pontianak_node.alert_to_noise(world_pos, 1.5)
		)


func _sync_world_state_to_peer(peer_id: int) -> void:
	if peer_id <= 1 or multiplayer == null or multiplayer.multiplayer_peer == null or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) or not multiplayer.is_server():
		return
	for c_idx in _cell_pickups.keys():
		var cellar_node := get_node_or_null("BasementCellar")
		if cellar_node and cellar_node.has_node("CellFlashlight_%d" % int(c_idx)):
			var info: Dictionary = _cell_pickups[c_idx]
			_rpc_spawn_cell_flashlight.rpc_id(peer_id, int(c_idx), str(info["mode"]), int(info["owner"]))
	var active_items: Array = []
	for entry in _escape_item_entries:
		var n_name := str(entry.get("name", ""))
		if not n_name.is_empty() and get_node_or_null(n_name) != null:
			active_items.append(entry)
	var active_container_map: Dictionary = {}
	if not _container_item_map.is_empty():
		var sc_by_id: Dictionary = {}
		for sc in get_tree().get_nodes_in_group("searchable_containers"):
			if is_instance_valid(sc) and sc.get("container_id") != null:
				sc_by_id[str(sc.get("container_id"))] = sc
		for cid_key in _container_item_map.keys():
			var cid := str(cid_key)
			var item_id := str(_container_item_map[cid_key])
			var sc: Node = sc_by_id.get(cid, null)
			if sc != null and str(sc.get("stored_item_id")) == item_id and is_instance_valid(sc.get("_pickup_node")):
				active_container_map[cid] = item_id
	var active_well_id := ""
	if not _well_item_id.is_empty():
		var well_check := get_node_or_null("StoneWellCrank")
		if well_check and not str(well_check.get("stored_item_id")).is_empty():
			active_well_id = _well_item_id
	if not active_items.is_empty() or not active_container_map.is_empty() or not active_well_id.is_empty():
		_rpc_spawn_escape_items.rpc_id(peer_id, active_items, active_container_map, active_well_id)
	var active_pills: Array = []
	for entry in _sanity_pills_entries:
		var p_name := str(entry.get("name", ""))
		if not p_name.is_empty() and get_node_or_null(p_name) != null:
			active_pills.append(entry)
	var active_pill_cids: Array[String] = []
	for cid in _sanity_pills_container_ids:
		for sc in get_tree().get_nodes_in_group("searchable_containers"):
			if is_instance_valid(sc) and str(sc.get("container_id")) == cid and str(sc.get("stored_item_id")) == "sanity_pills" and is_instance_valid(sc.get("_pickup_node")):
				active_pill_cids.append(cid)
				break
	if not active_pills.is_empty() or not active_pill_cids.is_empty():
		_rpc_spawn_sanity_pills.rpc_id(peer_id, active_pills, active_pill_cids)
	var active_batts: Array = []
	for entry in _battery_pack_entries:
		var b_name := str(entry.get("name", ""))
		if not b_name.is_empty() and get_node_or_null(b_name) != null:
			active_batts.append(entry)
	if not active_batts.is_empty():
		_rpc_spawn_battery_packs.rpc_id(peer_id, active_batts)
	if not _safe_code.is_empty() and _safe_clue_indices.size() >= 4:
		_rpc_sync_safe_puzzle.rpc_id(peer_id, _safe_code, _safe_clue_indices)
	for lid in _placed_lanterns.keys():
		var ln: Node3D = _placed_lanterns[lid]
		if ln and is_instance_valid(ln):
			_rpc_place_lantern.rpc_id(peer_id, str(lid), int(ln.get("owner_peer_id")), ln.global_position)
	var car_node := get_node_or_null("GarageCar")
	if car_node and car_node.has_method("get_state_dict"):
		_rpc_sync_garage_car.rpc_id(peer_id, car_node.get_state_dict())
	var hs_states: Dictionary = {}
	for hs in get_tree().get_nodes_in_group("hiding_spots"):
		if is_instance_valid(hs) and hs.has_method("get_state_dict"):
			hs_states[str(get_path_to(hs))] = hs.get_state_dict()
	if not hs_states.is_empty():
		_rpc_sync_hiding_spots.rpc_id(peer_id, hs_states)
	var tunnel_states := _collect_tunnel_hatch_states()
	if not tunnel_states.is_empty():
		_rpc_sync_tunnel_hatches.rpc_id(peer_id, tunnel_states)
	var attic_hatch_states := _collect_attic_hatch_states()
	if not attic_hatch_states.is_empty():
		_rpc_sync_attic_hatches.rpc_id(peer_id, attic_hatch_states)
	var well_node := get_node_or_null("StoneWellCrank")
	if well_node and well_node.has_method("get_state_dict"):
		_rpc_sync_stone_well.rpc_id(peer_id, well_node.get_state_dict())
	var sc_states := _collect_searchable_container_states()
	if not sc_states.is_empty():
		_rpc_sync_searchable_containers.rpc_id(peer_id, sc_states)
	if enemy_revealed:
		_rpc_sync_enemy_revealed.rpc_id(peer_id, "sync")
	if _current_house_decay_state > 0:
		_rpc_sync_house_decay_state.rpc_id(peer_id, _current_house_decay_state, false)


func _on_player_connected(peer_id: int, _info: Dictionary) -> void:
	_sync_world_state_to_peer(peer_id)
	_spawn_player(peer_id)


func _on_player_disconnected(peer_id: int) -> void:
	_clients_in_world.erase(peer_id)
	for c_idx in _occupied_cells.keys():
		if int(_occupied_cells[c_idx]) == peer_id:
			_occupied_cells.erase(c_idx)
	var car_node := get_node_or_null("GarageCar")
	if car_node and car_node.has_method("remove_peer_from_seat"):
		car_node.remove_peer_from_seat(peer_id)
	for hs in get_tree().get_nodes_in_group("hiding_spots"):
		if is_instance_valid(hs) and hs.has_method("clear_occupant"):
			hs.clear_occupant(peer_id)
	if is_instance_valid(players_container):
		var player_node := players_container.get_node_or_null(str(peer_id))
		if player_node and is_instance_valid(player_node):
			player_node.set("flashlight_is_on", false)
			player_node.set("has_flashlight", false)
			if player_node.is_in_group("players"):
				player_node.remove_from_group("players")
			player_node.queue_free()
	var is_offline_mp := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline_mp and multiplayer.is_server():
		_rpc_remove_player_flashlights.rpc(peer_id)
	else:
		_remove_player_flashlights_local(peer_id)
	if not _is_exiting_scene and is_inside_tree() and not is_queued_for_deletion():
		call_deferred("on_player_life_changed")


func _on_player_node_exiting(_node: Node) -> void:
	if _is_exiting_scene or not is_inside_tree() or is_queued_for_deletion():
		return
	call_deferred("on_player_life_changed")


func _on_player_left(_peer_id: int, player_name: String) -> void:
	_show_network_notice("%s left the game." % player_name, Color(0.95, 0.78, 0.42))


func _on_server_disconnected() -> void:
	if not is_inside_tree():
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	_show_network_notice("Host disconnected, returning to Main Menu...", Color(0.95, 0.45, 0.45))
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")


func _show_network_notice(msg: String, color: Color = Color(0.95, 0.85, 0.55)) -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("NetworkNoticeLayer")
	if old:
		old.queue_free()
	var layer := CanvasLayer.new()
	layer.name = "NetworkNoticeLayer"
	layer.layer = 50
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.anchor_left = 0.2
	lbl.anchor_right = 0.8
	lbl.anchor_top = 0.05
	lbl.anchor_bottom = 0.12
	lbl.add_theme_font_size_override("font_size", 25 if _is_mobile_ui() else 18)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	layer.add_child(lbl)
	add_child(layer)
	var t := get_tree().create_timer(3.5)
	t.timeout.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
	)


func _custom_spawn_player(data: Variant) -> Node:
	var d: Dictionary = data as Dictionary if data is Dictionary else {}
	var peer_id: int = int(d.get("peer_id", 1))
	var p_name: String = str(d.get("player_name", "Player %d" % peer_id))
	var role_to_assign: String = str(d.get("role", "normal"))
	var char_to_assign: String = str(d.get("character", "Syazril"))
	var cell_pos: Vector3 = d.get("pos", CELLAR_SPAWN_POINTS[0])
	var rot_y: float = float(d.get("rot_y", 0.0))

	var player := PLAYER_SCENE.instantiate()
	player.name = str(peer_id)
	player.player_name = p_name
	player.flashlight_mode = role_to_assign
	player.has_flashlight = false
	player.flashlight_is_on = false
	player.character_name = char_to_assign
	player.set_meta("character_name", char_to_assign)
	if d.get("avatar") is Dictionary:
		player.set_meta("custom_avatar", d["avatar"])
	player.position = cell_pos
	player.rotation.y = rot_y
	player.wake_state = 0
	player.wake_progress = 0.0
	return player


func _spawn_player(peer_id: int) -> void:
	if players_container.has_node(str(peer_id)):
		return
	
	var net := get_node_or_null("/root/NetworkManager")
	var p_name: String = "Player %d" % peer_id
	var role_to_assign: String = "normal"
	var char_to_assign: String = "Syazril"
	if net and net.players.has(peer_id):
		p_name = str(net.players[peer_id].get("name", p_name))
		role_to_assign = str(net.players[peer_id].get("role", "normal"))
		char_to_assign = str(net.players[peer_id].get("character", "Syazril"))
	
	if role_to_assign.is_empty() or role_to_assign == "random":
		if net:
			var mode: String = str(net.host_settings.get("flashlight_mode", "normal"))
			if mode in ["crank", "battery", "lantern", "uv", "normal", "disabled"]:
				role_to_assign = mode
			else:
				role_to_assign = "battery"
		else:
			role_to_assign = "normal"

	if net and not bool(net.host_settings.get("flashlight_enabled", true)):
		role_to_assign = "disabled"

	if char_to_assign.is_empty() or char_to_assign == "random":
		char_to_assign = "Custom"

	var avatar_to_assign: Dictionary = {}
	if net and net.players.has(peer_id) and net.players[peer_id].get("avatar") is Dictionary:
		avatar_to_assign = net.players[peer_id]["avatar"]
	elif peer_id == 1:
		var save_mgr := get_node_or_null("/root/SaveManager")
		if save_mgr and save_mgr.has_method("get_custom_avatar"):
			avatar_to_assign = save_mgr.get_custom_avatar()

	var cell_idx: int = _claim_free_shuffled_cell(_occupied_cells, peer_id)
	_spawn_slot += 1
	var cell_pos: Vector3 = CELLAR_SPAWN_POINTS[cell_idx]
	# Face North cells toward +Z corridor (door), South cells toward -Z corridor (door)
	var rot_y: float = PI if cell_pos.z < 14.2 else 0.0

	var spawn_data := {
		"peer_id": peer_id,
		"player_name": p_name,
		"role": role_to_assign,
		"character": char_to_assign,
		"avatar": avatar_to_assign,
		"pos": cell_pos,
		"rot_y": rot_y,
	}

	var is_offline_mp := (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) or (net == null) or (net.get("peer") == null and net.get("webrtc_mp") == null)
	if is_offline_mp or multiplayer_spawner == null:
		var local_player := _custom_spawn_player(spawn_data)
		players_container.add_child(local_player, true)
	else:
		multiplayer_spawner.spawn(spawn_data)

	print("World: Spawned '%s' in Cell %d (Authority ID: %d, Character: %s, Role: %s)" % [p_name, cell_idx + 1, peer_id, char_to_assign, role_to_assign])

	if role_to_assign != "disabled":
		_cell_pickups[cell_idx] = {"mode": role_to_assign, "owner": peer_id}
		if is_offline_mp:
			_spawn_cell_flashlight_local(cell_idx, role_to_assign, peer_id)
		else:
			_rpc_spawn_cell_flashlight.rpc(cell_idx, role_to_assign, peer_id)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_cell_flashlight(cell_idx: int, mode: String, owner_id: int) -> void:
	_spawn_cell_flashlight_local(cell_idx, mode, owner_id)


func _spawn_cell_flashlight_local(cell_idx: int, mode: String, owner_id: int) -> void:
	var cellar_node := get_node_or_null("BasementCellar")
	if not cellar_node:
		return
	var pickup_name := "CellFlashlight_%d" % cell_idx
	var old_pickup := cellar_node.get_node_or_null(pickup_name)
	if old_pickup and is_instance_valid(old_pickup):
		cellar_node.remove_child(old_pickup)
		old_pickup.queue_free()

	var pickup := FLASHLIGHT_PICKUP_SCRIPT.new()
	pickup.name = pickup_name
	pickup.position = CELLAR_PICKUP_POINTS[cell_idx % CELLAR_PICKUP_POINTS.size()]
	cellar_node.add_child(pickup)
	pickup.setup(mode, owner_id)
	var glint := pickup.get_node_or_null("PickupGlint") as OmniLight3D
	if glint:
		register_managed_static_omni(glint, "cellar")
		_update_static_omni_culling(true)


@rpc("authority", "call_local", "reliable")
func _rpc_remove_player_flashlights(peer_id: int) -> void:
	_remove_player_flashlights_local(peer_id)


func _remove_player_flashlights_local(peer_id: int) -> void:
	var cellar_node := get_node_or_null("BasementCellar")
	for c_idx in _cell_pickups.keys():
		var info: Dictionary = _cell_pickups[c_idx]
		if int(info.get("owner", -1)) == peer_id:
			_cell_pickups.erase(c_idx)
			if cellar_node:
				var p := cellar_node.get_node_or_null("CellFlashlight_%d" % int(c_idx))
				if p and is_instance_valid(p):
					p.queue_free()
	if cellar_node:
		for child in cellar_node.get_children():
			if is_instance_valid(child) and child.get("owner_peer_id") != null and int(child.get("owner_peer_id")) == peer_id:
				child.queue_free()


func _resolve_table_spots(specs: Array[Dictionary]) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for spec in specs:
		var root_node := get_node_or_null(str(spec.get("root", ""))) as Node3D
		if root_node == null:
			continue
		var prop := root_node.get_node_or_null(str(spec.get("path", ""))) as Node3D
		if prop == null:
			continue
		var offset: Vector3 = spec.get("offset", Vector3.ZERO)
		out.append(prop.to_global(offset))
	return out


func _spawn_sanity_pills() -> void:
	var candidate_slots: Array[Dictionary] = []
	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if not is_instance_valid(sc) or sc.get("container_id") == null:
			continue
		var cid := str(sc.get("container_id"))
		if cid.is_empty():
			continue
		if _container_item_map.has(cid) and is_instance_valid(sc.get("_pickup_node")):
			continue
		candidate_slots.append({"type": "container", "cid": cid})

	var existing_escape_pos: Array[Vector3] = []
	for ch in get_children():
		if str(ch.name).begins_with("EscapeItem_") and is_instance_valid(ch) and not ch.is_queued_for_deletion() and ch is Node3D:
			existing_escape_pos.append((ch as Node3D).global_position)

	var surface_pools: Array[Vector3] = []
	for pos in _resolve_table_spots(INDOOR_TABLE_SPECS):
		surface_pools.append(pos)
	for pos in _resolve_table_spots(GARAGE_TABLE_SPECS):
		surface_pools.append(pos)
	for pos in _resolve_table_spots(BARN_PEN_SPECS):
		surface_pools.append(pos)

	for pos in surface_pools:
		var occupied := false
		for ep in existing_escape_pos:
			if ep.distance_to(pos) < 0.45:
				occupied = true
				break
		if not occupied:
			candidate_slots.append({"type": "surface", "pos": pos})

	candidate_slots.shuffle()

	var pill_entries: Array = []
	var pill_cids: Array[String] = []
	var target_count := randi_range(SANITY_PILLS_MIN, SANITY_PILLS_MAX)
	var spawned := 0
	for slot: Dictionary in candidate_slots:
		if spawned >= target_count:
			break
		if str(slot["type"]) == "container":
			pill_cids.append(str(slot["cid"]))
		else:
			pill_entries.append({
				"name": "SanityPills_%d" % pill_entries.size(),
				"pos": slot["pos"],
			})
		spawned += 1

	_sanity_pills_entries = pill_entries
	_sanity_pills_container_ids = pill_cids
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and multiplayer.is_server():
		_rpc_spawn_sanity_pills.rpc(pill_entries, pill_cids)
	else:
		_rpc_spawn_sanity_pills(pill_entries, pill_cids)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_sanity_pills(entries: Array, container_ids: Array = []) -> void:
	var next_cids: Array[String] = []
	for cid in container_ids:
		next_cids.append(str(cid))
	_sanity_pills_entries = entries.duplicate()
	_sanity_pills_container_ids = next_cids

	for child in get_children():
		if is_instance_valid(child) and (str(child.name).begins_with("Dropped_sanity_pills_") or str(child.name).begins_with("SanityPills_")):
			remove_child(child)
			child.queue_free()

	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(sc) and sc.has_method("set_stored_item"):
			var cid := str(sc.get("container_id"))
			if cid in _sanity_pills_container_ids:
				sc.set_stored_item("sanity_pills", str(ESCAPE_ITEM_LABELS.get("sanity_pills", "Sanity Pills")))
			elif str(sc.get("stored_item_id")) == "sanity_pills":
				sc.set_stored_item("", "")

	for entry in entries:
		var p_name := str(entry.get("name", ""))
		var pos: Vector3 = entry.get("pos", Vector3.ZERO)
		if p_name.is_empty():
			continue
		var pills := SANITY_PILLS_PICKUP_SCRIPT.new()
		pills.name = p_name
		pills.position = pos
		add_child(pills)
		pills.setup()


func _init_easter_egg_safe_puzzle() -> void:
	var code := "%04d" % randi_range(1000, 9999)
	var clues_node := get_node_or_null("UvSafeClues")
	var total_spots := 16
	if clues_node:
		var scr := clues_node.get_script() as Script
		if scr:
			var spots_arr: Array = scr.get_script_constant_map().get("CLUE_SPOTS", [])
			if spots_arr.size() >= 4:
				total_spots = spots_arr.size()
	var pool: Array[int] = []
	for i in range(total_spots):
		pool.append(i)
	pool.shuffle()
	var chosen: Array = [pool[0], pool[1], pool[2], pool[3]]
	_safe_code = code
	_safe_clue_indices = chosen
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and multiplayer.is_server():
		_rpc_sync_safe_puzzle.rpc(code, chosen)
	else:
		_rpc_sync_safe_puzzle(code, chosen)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_safe_puzzle(code: String, spot_indices: Array) -> void:
	_safe_code = code
	_safe_clue_indices = spot_indices.duplicate()
	var safe := get_node_or_null("HouseAttic/UnderStairSafe")
	if safe and safe.has_method("set_safe_code"):
		safe.call("set_safe_code", code)
	var clues := get_node_or_null("UvSafeClues")
	if clues and clues.has_method("apply_puzzle"):
		clues.call("apply_puzzle", code, spot_indices)


func _spawn_battery_packs() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	var f_mode: String = str(net.host_settings.get("flashlight_mode", "roles")) if net else "roles"
	var should_spawn := is_offline or (f_mode in ["battery", "roles", "roulette"])
	if not should_spawn:
		_battery_pack_entries = []
		return

	var used_pos: Array[Vector3] = []
	for ch in get_children():
		var nm := str(ch.name)
		if (nm.begins_with("EscapeItem_") or nm.begins_with("SanityPills_")) and is_instance_valid(ch) and not ch.is_queued_for_deletion() and ch is Node3D:
			used_pos.append((ch as Node3D).global_position)

	var surface_spots: Array[Vector3] = []
	for pos in _resolve_table_spots(INDOOR_TABLE_SPECS):
		surface_spots.append(pos)
	for pos in _resolve_table_spots(GARAGE_TABLE_SPECS):
		surface_spots.append(pos)

	var candidates: Array[Vector3] = []
	for pos in surface_spots:
		var occ := false
		for up in used_pos:
			if up.distance_to(pos) < 0.45:
				occ = true
				break
		if not occ:
			candidates.append(pos)
	candidates.shuffle()

	var batt_entries: Array = []
	var target_count := randi_range(4, 5)
	for i in range(mini(target_count, candidates.size())):
		batt_entries.append({
			"name": "BatteryPack_%d" % i,
			"pos": candidates[i],
		})
	_battery_pack_entries = batt_entries
	if not is_offline and multiplayer.is_server():
		_rpc_spawn_battery_packs.rpc(batt_entries)
	else:
		_rpc_spawn_battery_packs(batt_entries)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_battery_packs(entries: Array) -> void:
	_battery_pack_entries = entries.duplicate()
	for child in get_children():
		if is_instance_valid(child) and str(child.name).begins_with("BatteryPack_"):
			remove_child(child)
			child.queue_free()
	for entry in entries:
		var b_name := str(entry.get("name", ""))
		var pos: Vector3 = entry.get("pos", Vector3.ZERO)
		if b_name.is_empty():
			continue
		var bp := BATTERY_PICKUP_SCRIPT.new()
		bp.name = b_name
		bp.position = pos
		add_child(bp)
		bp.setup()


func request_place_lantern(world_pos: Vector3, actor: Node) -> void:
	if actor == null:
		return
	var owner_pid := actor.get_multiplayer_authority()
	var lid := "PlacedLantern_%d" % owner_pid
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		_rpc_request_place_lantern.rpc_id(1, lid, owner_pid, world_pos)
	elif not is_offline:
		_rpc_place_lantern.rpc(lid, owner_pid, world_pos)
	else:
		_rpc_place_lantern(lid, owner_pid, world_pos)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_place_lantern(lid: String, owner_pid: int, world_pos: Vector3) -> void:
	if multiplayer.is_server():
		_rpc_place_lantern.rpc(lid, owner_pid, world_pos)


@rpc("authority", "call_local", "reliable")
func _rpc_place_lantern(lid: String, owner_pid: int, world_pos: Vector3) -> void:
	if _placed_lanterns.has(lid):
		var old_l: Node = _placed_lanterns[lid]
		if old_l and is_instance_valid(old_l):
			if old_l.get_parent():
				old_l.get_parent().remove_child(old_l)
			old_l.queue_free()
		_placed_lanterns.erase(lid)

	var lantern := PLACED_LANTERN_SCRIPT.new()
	lantern.name = lid
	lantern.position = world_pos
	add_child(lantern)
	lantern.setup(lid, owner_pid)
	_placed_lanterns[lid] = lantern

	for pl in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(pl) and pl.get_multiplayer_authority() == owner_pid:
			if pl.has_method("on_lantern_placed_state_changed"):
				pl.on_lantern_placed_state_changed(lid)
			else:
				pl.set("_placed_lantern_id", lid)
				pl.set("flashlight_is_on", false)
				pl.set("has_flashlight", false)
			break


func request_pickup_placed_lantern(lid: String, actor: Node) -> void:
	if actor == null:
		return
	var owner_pid := actor.get_multiplayer_authority()
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		_rpc_request_pickup_placed_lantern.rpc_id(1, lid, owner_pid)
	elif not is_offline:
		_rpc_pickup_placed_lantern.rpc(lid, owner_pid)
	else:
		_rpc_pickup_placed_lantern(lid, owner_pid)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_pickup_placed_lantern(lid: String, owner_pid: int) -> void:
	if multiplayer.is_server():
		_rpc_pickup_placed_lantern.rpc(lid, owner_pid)


@rpc("authority", "call_local", "reliable")
func _rpc_pickup_placed_lantern(lid: String, owner_pid: int) -> void:
	if _placed_lanterns.has(lid):
		var old_l: Node = _placed_lanterns[lid]
		if old_l and is_instance_valid(old_l):
			if old_l.get_parent():
				old_l.get_parent().remove_child(old_l)
			old_l.queue_free()
		_placed_lanterns.erase(lid)
	else:
		var node := get_node_or_null(lid)
		if node and is_instance_valid(node):
			remove_child(node)
			node.queue_free()

	for pl in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(pl) and pl.get_multiplayer_authority() == owner_pid:
			if pl.has_method("on_lantern_placed_state_changed"):
				pl.on_lantern_placed_state_changed("")
			else:
				pl.set("_placed_lantern_id", "")
				pl.set("has_flashlight", true)
				pl.set("active_slot", 0)
				pl.set("flashlight_is_on", true)
			break


func _spawn_escape_items() -> void:
	var indoor_tables := _resolve_table_spots(INDOOR_TABLE_SPECS)
	var garage_tables := _resolve_table_spots(GARAGE_TABLE_SPECS)
	var barn_pens := _resolve_table_spots(BARN_PEN_SPECS)

	var inside_keys: Array[String] = [
		"key_grille_living",
		"key_grille_guest",
		"key_grille_porch",
		"key_grille_garage",
		"key_grille_kitchen",
	]
	inside_keys.shuffle()

	var indoor_slots: Array[Dictionary] = []
	var outer_containers: Array[Dictionary] = []
	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(sc) and sc.get("container_id") != null:
			var cid := str(sc.get("container_id"))
			if not cid.is_empty():
				var c_slot := {"type": "container", "cid": cid, "is_large": bool(sc.get("is_large"))}
				if cid in OUTER_CONTAINER_IDS:
					outer_containers.append(c_slot)
				else:
					indoor_slots.append(c_slot)
	for pos in indoor_tables:
		indoor_slots.append({"type": "surface", "pos": pos})
	indoor_slots.shuffle()

	var container_map: Dictionary = {}
	var entries: Array = []

	var guaranteed_count: int = mini(MIN_INDOOR_GRILLE_KEYS, inside_keys.size())
	var key_slot_idx := 0
	for ki in range(guaranteed_count):
		if key_slot_idx >= indoor_slots.size():
			break
		var key_id: String = inside_keys[ki]
		var slot: Dictionary = indoor_slots[key_slot_idx]
		key_slot_idx += 1
		if str(slot["type"]) == "container":
			container_map[str(slot["cid"])] = key_id
		else:
			entries.append({
				"id": key_id,
				"name": "EscapeItem_%s" % key_id,
				"pos": slot["pos"],
			})

	var outdoor_only_slots: Array[Dictionary] = []
	for oc in outer_containers:
		outdoor_only_slots.append(oc)
	for gp in garage_tables:
		outdoor_only_slots.append({"type": "surface", "pos": gp})
	for bp in barn_pens:
		outdoor_only_slots.append({"type": "surface", "pos": bp})
	outdoor_only_slots.shuffle()

	var outer_items: Array[String] = [
		"bolt_cutter",
		"crowbar",
		"gate_fuse",
		"key_front_gate",
		"key_back_gate",
		"car_battery",
		"spark_plug",
		"petrol_can",
		"air_gun",
		"car_key",
	]
	for ki in range(guaranteed_count, inside_keys.size()):
		outer_items.append(inside_keys[ki])
	outer_items.shuffle()

	var well_id := ""
	var outer_idx := 0
	if get_node_or_null("StoneWellCrank") != null:
		well_id = outer_items[0]
		outer_idx = 1

	var remaining_outer: Array[String] = []
	for oi in range(outer_idx, outer_items.size()):
		remaining_outer.append(outer_items[oi])
	if get_node_or_null("StoneWellCrank") != null:
		remaining_outer.append("well_crank")
	remaining_outer.shuffle()

	var bulky_items := ["bolt_cutter", "crowbar", "car_battery", "petrol_can"]

	# Guarantee OUTDOOR_LOOT_MIN..OUTDOOR_LOOT_MAX escape items strictly in outdoor compound slots
	var outdoor_target: int = mini(randi_range(OUTDOOR_LOOT_MIN, OUTDOOR_LOOT_MAX), outdoor_only_slots.size())
	var outdoor_placed: int = 0
	var used_outdoor_slots: Dictionary = {}
	var unplaced_outer: Array[String] = []
	for item_id in remaining_outer:
		if outdoor_placed >= outdoor_target:
			unplaced_outer.append(item_id)
			continue
		var is_bulky := item_id in bulky_items
		var chosen_out_idx := -1
		for si in range(outdoor_only_slots.size()):
			if used_outdoor_slots.has(si):
				continue
			var slot: Dictionary = outdoor_only_slots[si]
			if str(slot["type"]) == "container":
				var cid := str(slot["cid"])
				if container_map.has(cid):
					continue
				if is_bulky and not bool(slot.get("is_large", false)):
					continue
			chosen_out_idx = si
			break
		if chosen_out_idx >= 0:
			used_outdoor_slots[chosen_out_idx] = true
			outdoor_placed += 1
			var chosen_out_slot: Dictionary = outdoor_only_slots[chosen_out_idx]
			if str(chosen_out_slot["type"]) == "container":
				container_map[str(chosen_out_slot["cid"])] = item_id
			else:
				entries.append({
					"id": item_id,
					"name": "EscapeItem_%s" % item_id,
					"pos": chosen_out_slot["pos"],
				})
		else:
			unplaced_outer.append(item_id)

	var combined_slots: Array[Dictionary] = []
	for rem_i in range(key_slot_idx, indoor_slots.size()):
		combined_slots.append(indoor_slots[rem_i])
	for si in range(outdoor_only_slots.size()):
		if not used_outdoor_slots.has(si):
			combined_slots.append(outdoor_only_slots[si])
	combined_slots.shuffle()

	var used_combined_slots: Dictionary = {}
	for item_id in unplaced_outer:
		var is_bulky := item_id in bulky_items
		var chosen_idx := -1
		for si in range(combined_slots.size()):
			if used_combined_slots.has(si):
				continue
			var slot: Dictionary = combined_slots[si]
			if str(slot["type"]) == "container":
				var cid := str(slot["cid"])
				if container_map.has(cid):
					continue
				if is_bulky and not bool(slot.get("is_large", false)):
					continue
			chosen_idx = si
			break
		if chosen_idx >= 0:
			used_combined_slots[chosen_idx] = true
			var chosen_slot: Dictionary = combined_slots[chosen_idx]
			if str(chosen_slot["type"]) == "container":
				container_map[str(chosen_slot["cid"])] = item_id
			else:
				entries.append({
					"id": item_id,
					"name": "EscapeItem_%s" % item_id,
					"pos": chosen_slot["pos"],
				})

	_escape_item_entries = entries
	_container_item_map = container_map
	_well_item_id = well_id
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and multiplayer.is_server():
		_rpc_spawn_escape_items.rpc(entries, container_map, well_id)
	else:
		_rpc_spawn_escape_items(entries, container_map, well_id)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_escape_items(entries: Array, container_map: Dictionary = {}, well_id: String = "") -> void:
	_container_item_map = container_map.duplicate()
	_well_item_id = well_id
	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(sc) and sc.has_method("set_stored_item"):
			var cid := str(sc.get("container_id"))
			if container_map.has(cid):
				var item_id := str(container_map[cid])
				sc.set_stored_item(item_id, str(ESCAPE_ITEM_LABELS.get(item_id, item_id)))
			else:
				sc.set_stored_item("", "")
	var well_node := get_node_or_null("StoneWellCrank")
	if well_node and well_node.has_method("set_stored_item"):
		if not well_id.is_empty():
			well_node.set_stored_item(well_id, str(ESCAPE_ITEM_LABELS.get(well_id, well_id)))
		else:
			well_node.set_stored_item("", "")
	for entry in entries:
		var n_name := str(entry.get("name", ""))
		var item_id := str(entry.get("id", ""))
		var pos: Vector3 = entry.get("pos", Vector3.ZERO)
		if n_name.is_empty() or item_id.is_empty():
			continue
		if get_node_or_null(n_name) != null:
			continue
		var pickup := WORLD_ITEM_PICKUP_SCRIPT.new()
		pickup.name = n_name
		pickup.position = pos
		add_child(pickup)
		pickup.setup(item_id, str(ESCAPE_ITEM_LABELS.get(item_id, item_id)))


func _handle_drop_item(player: Node3D, item_id: String = "", is_silent: bool = false) -> void:
	if player == null or not is_instance_valid(player) or item_id.is_empty():
		return
	_dropped_item_seq += 1
	var pid := player.get_multiplayer_authority()
	var unique_name := "Dropped_%s_%d_%d" % [item_id, pid, _dropped_item_seq]

	var look_fwd := -player.global_transform.basis.z
	var cam := player.get("camera_3d") as Node3D
	if cam == null or not is_instance_valid(cam):
		cam = player.get("head") as Node3D
	if cam and is_instance_valid(cam) and cam.is_inside_tree():
		look_fwd = -cam.global_transform.basis.z
	look_fwd.y = clampf(look_fwd.y, -0.35, 0.35)
	if look_fwd.length_squared() < 0.001:
		look_fwd = Vector3(0.0, 0.0, -1.0)
	look_fwd = look_fwd.normalized()

	var horiz_fwd := Vector3(look_fwd.x, 0.0, look_fwd.z)
	if horiz_fwd.length_squared() < 0.001:
		horiz_fwd = -player.global_transform.basis.z
		horiz_fwd.y = 0.0
	if horiz_fwd.length_squared() < 0.001:
		horiz_fwd = Vector3(0.0, 0.0, -1.0)
	horiz_fwd = horiz_fwd.normalized()

	var hand_y := 0.62 if is_silent else 1.18
	var reach_dist := 0.38 if is_silent else 0.42
	var hand_origin := player.global_position + Vector3(0.0, hand_y, 0.0)
	var start_pos := hand_origin + horiz_fwd * reach_dist
	var space := get_world_3d().direct_space_state
	if space:
		var horiz_query := PhysicsRayQueryParameters3D.create(hand_origin, hand_origin + horiz_fwd * (reach_dist + 0.16), 1)
		horiz_query.exclude = [player]
		var h_hit := space.intersect_ray(horiz_query)
		if not h_hit.is_empty():
			var hit_pos: Vector3 = h_hit.get("position", start_pos)
			start_pos = hand_origin.lerp(hit_pos, 0.70)

	var init_vel := (horiz_fwd * 0.75 + Vector3(0.0, -0.25, 0.0)) if is_silent else (look_fwd * 2.1 + Vector3(0.0, 0.65, 0.0))

	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_spawn_dropped_item.rpc(item_id, start_pos, init_vel, unique_name, is_silent)
	else:
		_rpc_spawn_dropped_item(item_id, start_pos, init_vel, unique_name, is_silent)


@rpc("any_peer", "call_local", "reliable")
func _rpc_spawn_dropped_item(item_id: String, start_pos: Vector3, init_vel: Vector3, unique_name: String, is_silent: bool = false) -> void:
	if get_node_or_null(unique_name) != null:
		return
	var pickup_node: Node3D = null
	match item_id:
		"sanity_pills":
			var pills := SANITY_PILLS_PICKUP_SCRIPT.new()
			pills.name = unique_name
			pills.position = start_pos
			add_child(pills)
			pills.setup()
			pickup_node = pills
		_:
			var item_pickup := WORLD_ITEM_PICKUP_SCRIPT.new()
			item_pickup.name = unique_name
			item_pickup.position = start_pos
			add_child(item_pickup)
			item_pickup.setup(item_id, str(ESCAPE_ITEM_LABELS.get(item_id, item_id)))
			pickup_node = item_pickup
	if pickup_node and is_instance_valid(pickup_node):
		DROPPED_ITEM_PHYSICS_SCRIPT.attach(pickup_node, item_id, init_vel, is_silent)


func on_dropped_item_impact(impact_pos: Vector3, _item_id: String, _is_crouched: bool, noise_strength: float = 1.3) -> void:
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		return
	if is_instance_valid(pontianak_node) and pontianak_node.has_method("alert_to_noise"):
		pontianak_node.alert_to_noise(impact_pos, noise_strength)


@rpc("any_peer", "call_local", "reliable")
func on_player_life_changed() -> void:
	if _day_transition_active or _is_exiting_scene or not is_inside_tree() or is_queued_for_deletion():
		return
	if multiplayer == null or get_tree() == null:
		return
	var is_offline := (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		return

	var players := get_tree().get_nodes_in_group("players")
	if players.is_empty():
		return
	var valid_count := 0
	var alive_count := 0
	var downed_count := 0
	for p in players:
		if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.is_inside_tree():
			continue
		valid_count += 1
		var pid := p.get_multiplayer_authority()
		if _escaped_peers.has(pid):
			continue
		var st := int(p.get("life_state"))
		if st == 0:
			alive_count += 1
		elif st == 1:
			downed_count += 1
	if valid_count == 0 or alive_count > 0 or downed_count > 0:
		return

	if _escaped_peers.size() > 0:
		_finish_match_with_victory()
		return

	_day_transition_active = true
	var net := get_node_or_null("/root/NetworkManager")
	var max_days: int = int(net.host_settings.get("max_days", 3)) if net else MAX_DAYS
	if max_days > 1 and current_day < max_days:
		var next_day := current_day + 1
		var day_used_cells: Dictionary = {}
		var cell_map: Dictionary = {}
		for p in players:
			if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.is_inside_tree():
				continue
			var auth_id := p.get_multiplayer_authority()
			cell_map[auth_id] = _claim_free_shuffled_cell(day_used_cells, auth_id)
		_occupied_cells = day_used_cells.duplicate()
		if is_offline:
			_rpc_start_next_day(next_day, max_days, cell_map)
		else:
			_rpc_start_next_day.rpc(next_day, max_days, cell_map)
	else:
		if is_offline:
			_rpc_trigger_game_over(current_day, max_days)
		else:
			_rpc_trigger_game_over.rpc(current_day, max_days)


func _claim_free_shuffled_cell(used_cells: Dictionary, peer_id: int) -> int:
	# Always shuffle all 4 cells, while enforcing strictly 1 player per cell.
	for existing_cell in used_cells.keys():
		if int(used_cells[existing_cell]) == peer_id:
			return int(existing_cell)
	var candidates := [0, 1, 2, 3]
	candidates.shuffle()
	for c in candidates:
		if not used_cells.has(c):
			used_cells[c] = peer_id
			return c
	# Fallback only if >4 players ever exist
	return candidates[0]


@rpc("authority", "call_local", "reliable")
func _rpc_start_next_day(next_day: int, max_days: int = 3, cell_map: Dictionary = {}) -> void:
	_finish_decay_transition_now()
	current_day = next_day
	_day_transition_active = true
	var layer := _show_day_banner(_get_day_title(next_day, max_days))
	await get_tree().create_timer(2.6).timeout
	if _is_exiting_scene or not is_inside_tree():
		return
	if layer and is_instance_valid(layer):
		layer.queue_free()

	var players := get_tree().get_nodes_in_group("players")
	for i in range(players.size()):
		var p := players[i]
		if is_instance_valid(p) and p.has_method("reset_for_new_day"):
			var auth_id := p.get_multiplayer_authority()
			var cell_idx: int = int(cell_map.get(auth_id, _shuffled_cell_indices[i % _shuffled_cell_indices.size()]))
			p.reset_for_new_day(CELLAR_SPAWN_POINTS[cell_idx % CELLAR_SPAWN_POINTS.size()])
			if not bool(p.get("has_flashlight")) and bool(p.get("flashlight_enabled_by_host")) and str(p.get("flashlight_mode")) != "disabled":
				_remove_player_flashlights_local(auth_id)
				var f_mode := str(p.get("flashlight_mode"))
				_cell_pickups[cell_idx] = {"mode": f_mode, "owner": auth_id}
				_spawn_cell_flashlight_local(cell_idx, f_mode, auth_id)

	for enemy in get_tree().get_nodes_in_group("pontianak"):
		if is_instance_valid(enemy) and enemy.has_method("reset_to_roam"):
			enemy.reset_to_roam()
	if is_instance_valid(pocong_node) and pocong_node.has_method("reset_to_roam"):
		pocong_node.reset_to_roam()
	for lid in _placed_lanterns.keys():
		var old_l: Node = _placed_lanterns[lid]
		if old_l and is_instance_valid(old_l):
			if old_l.get_parent():
				old_l.get_parent().remove_child(old_l)
			old_l.queue_free()
	_placed_lanterns.clear()
	_close_doors_for_new_day(self)
	# Preserve whatever house decay state the previous day ended in (0 -> 0, 1 -> 1, 2 -> 2)
	if house_env and house_env.has_method("apply_decay_visual_state"):
		house_env.call("apply_decay_visual_state", _current_house_decay_state)
	_apply_blackout_to_managed_omnis(_current_house_decay_state)
	_update_static_omni_culling(true)
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if is_offline or multiplayer.is_server():
		_spawn_sanity_pills()
		_spawn_battery_packs()
	_day_transition_active = false


func _close_doors_for_new_day(root: Node) -> void:
	for child in root.get_children():
		if child.has_method("close_for_new_day"):
			child.close_for_new_day()
		if child.get_child_count() > 0:
			_close_doors_for_new_day(child)


@rpc("authority", "call_local", "reliable")
func _rpc_trigger_game_over(final_day: int, max_days: int = 3) -> void:
	_day_transition_active = true
	var sub := "All survivors lost on Day %d of %d. Returning to menu..." % [final_day, max_days] if max_days > 1 else "All survivors lost. Returning to menu..."
	_show_day_banner("GAME OVER", sub)
	await get_tree().create_timer(3.8).timeout
	if _is_exiting_scene or not is_inside_tree():
		return
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("leave_game_gracefully"):
		net.leave_game_gracefully()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")


func _get_day_title(day_num: int, max_days: int) -> String:
	if day_num >= max_days:
		return "FINAL DAY"
	return "DAY %d" % day_num


func _show_day_banner(title_text: String, sub_text: String = "") -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 95
	add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.anchor_left = 0.08
	vbox.anchor_right = 0.92
	vbox.anchor_top = 0.34
	vbox.anchor_bottom = 0.66
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	layer.add_child(vbox)

	var scratch_sys := SystemFont.new()
	scratch_sys.font_names = PackedStringArray(["Chiller", "Papyrus", "Georgia", "Serif"])
	scratch_sys.multichannel_signed_distance_field = true
	var scratch_font := FontVariation.new()
	scratch_font.base_font = scratch_sys
	scratch_font.spacing_glyph = 8
	scratch_font.variation_embolden = 0.25

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", scratch_font)
	title.add_theme_font_size_override("font_size", 76)
	var is_red := ("FINAL" in title_text) or ("GAME OVER" in title_text)
	title.add_theme_color_override("font_color", Color(0.86, 0.14, 0.14) if is_red else Color(0.92, 0.89, 0.84))
	vbox.add_child(title)

	if not sub_text.is_empty():
		var sub := Label.new()
		sub.text = sub_text
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 28 if _is_mobile_ui() else 20)
		sub.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
		vbox.add_child(sub)
	return layer


func _is_mobile_ui() -> bool:
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("is_mobile_ui"):
		return bool(net.is_mobile_ui())
	return OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func _collect_managed_static_omnis() -> void:
	_managed_static_omnis.clear()
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur != self:
			if cur.name in ["Players", "IntroCutscene"] or cur.is_in_group("placed_lantern"):
				continue
			if cur is OmniLight3D:
				if cur.name in ["LanternLight", "PlacedLanternLight"]:
					continue
				register_managed_static_omni(cur as OmniLight3D)
		for ch in cur.get_children():
			stack.append(ch)


func register_managed_static_omni(lt: OmniLight3D, zone_override: String = "") -> void:
	if lt == null or not is_instance_valid(lt):
		return
	if lt.name in ["LanternLight", "PlacedLanternLight"]:
		return
	for entry in _managed_static_omnis:
		var existing: Variant = entry.get("node")
		if is_instance_valid(existing) and existing == lt:
			return
	var path_str: String = str(get_path_to(lt)) if is_ancestor_of(lt) else str(lt.name)
	var zone: String = zone_override
	if zone.is_empty():
		var y: float = lt.global_position.y
		if "UndergroundTunnel" in path_str or y < -2.2:
			zone = "tunnel"
		elif "BasementCellar" in path_str or lt.name == "PickupGlint":
			zone = "cellar"
		elif "AtticBulb" in path_str or y > 5.2:
			zone = "attic"
		elif "HouseLights" in path_str or "TableLamp" in path_str or "StorRoomLight" in path_str:
			zone = "main_indoor"
		else:
			zone = "main"
	var priority_penalty: float = 0.0
	if "TableLamp" in path_str or "StorRoomLight" in path_str or "BarnUndercroftLight" in path_str or lt.name == "PickupGlint":
		priority_penalty = 6.0
	_managed_static_omnis.append({
		"node": lt,
		"zone": zone,
		"orig_base_energy": lt.light_energy,
		"base_energy": lt.light_energy,
		"blackout_role": str(lt.get_meta("blackout_role", "")),
		"blackout_off": false,
		"desired": false,
		"priority_penalty": priority_penalty,
	})


func _count_active_dynamic_omnis() -> int:
	var count: int = 0
	if is_inside_tree():
		for p in get_tree().get_nodes_in_group("players"):
			if not is_instance_valid(p) or p.is_queued_for_deletion():
				continue
			var raw_ll: Variant = p.get("lantern_light")
			if is_instance_valid(raw_ll) and raw_ll is OmniLight3D:
				var ll := raw_ll as OmniLight3D
				if ll.is_visible_in_tree() and ll.light_energy > 0.001:
					count += 1
	for ln in _placed_lanterns.values():
		if not is_instance_valid(ln) or ln.is_queued_for_deletion():
			continue
		var pl_light := (ln as Node).get_node_or_null("PlacedLanternLight") as OmniLight3D
		if pl_light and is_instance_valid(pl_light) and pl_light.is_visible_in_tree() and pl_light.light_energy > 0.001:
			count += 1
	return count


func _get_static_omni_reference_basis() -> Dictionary:
	if is_inside_tree() and get_viewport() != null:
		var cam := get_viewport().get_camera_3d()
		if cam and is_instance_valid(cam):
			return {"pos": cam.global_position, "fwd": -cam.global_basis.z}
		for p in get_tree().get_nodes_in_group("players"):
			if is_instance_valid(p) and p is Node3D and p.is_multiplayer_authority():
				var pn := p as Node3D
				return {"pos": pn.global_position + Vector3(0.0, 1.5, 0.0), "fwd": -pn.global_basis.z}
	return {"pos": spawn_point, "fwd": Vector3.ZERO}


func _update_static_omni_culling(force: bool = false) -> void:
	if _managed_static_omnis.is_empty():
		return
	var basis_info := _get_static_omni_reference_basis()
	var cam_pos: Vector3 = basis_info["pos"]
	var cam_fwd: Vector3 = basis_info["fwd"]
	var has_fwd: bool = cam_fwd.length_squared() > 0.01
	var active_dynamic: int = _count_active_dynamic_omnis()
	var static_budget: int = clampi(8 - active_dynamic, 4, 7)

	var valid_entries: Array[Dictionary] = []
	var candidates: Array[Dictionary] = []
	for entry in _managed_static_omnis:
		var raw_lt: Variant = entry.get("node")
		if not is_instance_valid(raw_lt) or not (raw_lt is OmniLight3D):
			continue
		var lt := raw_lt as OmniLight3D
		if not lt.is_inside_tree() or lt.is_queued_for_deletion():
			continue
		valid_entries.append(entry)
		if bool(entry.get("blackout_off", false)):
			continue
		var zone: String = str(entry.get("zone", "main"))
		var dist: float = cam_pos.distance_to(lt.global_position)
		if dist <= lt.omni_range + 14.0:
			var dir_dot: float = cam_fwd.dot((lt.global_position - cam_pos) / maxf(dist, 0.001)) if has_fwd else 0.0
			var vy: float = lt.global_position.y - cam_pos.y
			var extra_y: float = maxf(0.0, absf(vy) - 3.0)
			var looking_vert: bool = has_fwd and absf(cam_fwd.y) > 0.22 and (cam_fwd.y * vy) > 0.0
			var vertical_penalty: float = extra_y * (0.5 if looking_vert else 2.8)
			var tunnel_penalty: float = 8.0 if (zone == "tunnel" and cam_pos.y > -1.0) else 0.0
			var score: float = dist + float(entry.get("priority_penalty", 0.0)) + tunnel_penalty + vertical_penalty - 5.0 * clampf(dir_dot, -0.5, 1.0) - (1.5 if bool(entry.get("desired", false)) else 0.0)
			candidates.append({"node": lt, "score": score})

	_managed_static_omnis = valid_entries
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)

	var enabled_map: Dictionary = {}
	var limit: int = mini(static_budget, candidates.size())
	for i in range(limit):
		var lt_on := candidates[i]["node"] as OmniLight3D
		enabled_map[lt_on.get_instance_id()] = true

	for entry in _managed_static_omnis:
		var raw_lt2: Variant = entry.get("node")
		if not is_instance_valid(raw_lt2) or not (raw_lt2 is OmniLight3D):
			continue
		var lt := raw_lt2 as OmniLight3D
		if bool(entry.get("blackout_off", false)):
			entry["desired"] = false
			if force:
				lt.visible = false
				lt.light_energy = 0.0
			continue
		var desired: bool = enabled_map.has(lt.get_instance_id())
		entry["desired"] = desired
		if force:
			lt.visible = desired
			lt.light_energy = float(entry.get("base_energy", lt.light_energy))


func _step_static_omni_fades(delta: float) -> void:
	if _managed_static_omnis.is_empty():
		return
	var active_dynamic: int = _count_active_dynamic_omnis()
	var static_budget: int = clampi(8 - active_dynamic, 4, 7)

	# 1. Ramp non-desired visible lights down, and count currently visible static lights
	var cur_vis: int = 0
	var non_desired_vis: Array[Dictionary] = []
	for entry in _managed_static_omnis:
		var raw_lt: Variant = entry.get("node")
		if not is_instance_valid(raw_lt) or not (raw_lt is OmniLight3D):
			continue
		var lt := raw_lt as OmniLight3D
		if not lt.visible:
			continue
		var base_e: float = float(entry.get("base_energy", lt.light_energy))
		if not bool(entry.get("desired", false)):
			lt.light_energy = move_toward(lt.light_energy, 0.0, base_e * 3.5 * delta)
			if lt.light_energy <= 0.01:
				lt.visible = false
				lt.light_energy = base_e
				continue
			non_desired_vis.append(entry)
		cur_vis += 1

	# Sort non-desired visible lights dimmest-first so slot eviction minimizes popping
	non_desired_vis.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var la := a["node"] as OmniLight3D
		var lb := b["node"] as OmniLight3D
		return la.light_energy < lb.light_energy
	)

	# 2. Hard-enforce budget if active dynamic lanterns increased
	while cur_vis > static_budget and not non_desired_vis.is_empty():
		var evict: Dictionary = non_desired_vis.pop_front()
		var lt_e := evict["node"] as OmniLight3D
		lt_e.visible = false
		lt_e.light_energy = float(evict.get("base_energy", lt_e.light_energy))
		cur_vis -= 1

	# 3. Turn on desired lights within budget (evicting dimmest non-desired first if needed) and fade up
	for entry in _managed_static_omnis:
		var raw_lt: Variant = entry.get("node")
		if not is_instance_valid(raw_lt) or not (raw_lt is OmniLight3D):
			continue
		var lt := raw_lt as OmniLight3D
		if bool(entry.get("blackout_off", false)) or not bool(entry.get("desired", false)):
			continue
		var base_e: float = float(entry.get("base_energy", lt.light_energy))
		if not lt.visible:
			if cur_vis >= static_budget:
				if non_desired_vis.is_empty():
					continue
				var evict2: Dictionary = non_desired_vis.pop_front()
				var lt_e2 := evict2["node"] as OmniLight3D
				lt_e2.visible = false
				lt_e2.light_energy = float(evict2.get("base_energy", lt_e2.light_energy))
				cur_vis -= 1
			lt.light_energy = 0.0
			lt.visible = true
			cur_vis += 1
		if lt.light_energy < base_e:
			lt.light_energy = move_toward(lt.light_energy, base_e, base_e * 3.5 * delta)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _is_exiting_scene:
		return
	if _decay_transition_active:
		_step_decay_transition(delta)
	else:
		_static_omni_cull_accum += delta
		if _static_omni_cull_accum >= 0.15:
			_static_omni_cull_accum = 0.0
			_update_static_omni_culling(false)
		_step_static_omni_fades(delta)
	if _match_ended or _day_transition_active or intro_active:
		return
	_match_elapsed_sec += delta

	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		return

	var players := get_tree().get_nodes_in_group("players")
	var remaining_active := 0
	var newly_escaped: Array = []
	for p in players:
		if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.is_inside_tree():
			continue
		var pid := p.get_multiplayer_authority()
		if _escaped_peers.has(pid):
			continue
		var st := int(p.get("life_state"))
		if st != 0:
			if st == 1:
				remaining_active += 1
			continue
		var pos := (p as Node3D).global_position
		var route_name := ""
		if pos.z <= FRONT_ESCAPE_Z:
			var in_car := p.has_method("is_seated_in_car") and bool(p.is_seated_in_car())
			route_name = "Garage Car" if in_car else "Front Main Road"
		elif pos.z >= BACK_ESCAPE_Z and pos.x >= 10.0 and pos.x <= 22.0:
			route_name = "Back Main Gate"
		if not route_name.is_empty():
			var p_name := str(p.get("player_name")) if p.get("player_name") != null else ("Player %d" % pid)
			newly_escaped.append({"id": pid, "name": p_name, "route": route_name})
		else:
			remaining_active += 1

	for esc in newly_escaped:
		var pid: int = int(esc["id"])
		var p_name: String = str(esc["name"])
		var r_name: String = str(esc["route"])
		_escaped_peers[pid] = {"name": p_name, "route": r_name}
		if _first_escape_route.is_empty():
			_first_escape_route = r_name
		if not is_offline and multiplayer.is_server():
			_rpc_mark_player_escaped.rpc(pid, p_name, r_name)
		else:
			_rpc_mark_player_escaped(pid, p_name, r_name)

	if _escaped_peers.size() > 0:
		if remaining_active == 0:
			_finish_match_with_victory()
			return
		if not _extraction_active:
			_extraction_active = true
			_extraction_remaining = EXTRACTION_DURATION
			_last_extraction_sec = int(ceil(_extraction_remaining))
			if not is_offline and multiplayer.is_server():
				_rpc_update_extraction_hud.rpc(true, _last_extraction_sec, _first_escape_route)
			else:
				_rpc_update_extraction_hud(true, _last_extraction_sec, _first_escape_route)
		else:
			_extraction_remaining = maxf(0.0, _extraction_remaining - delta)
			var sec_left := int(ceil(_extraction_remaining))
			if sec_left != _last_extraction_sec:
				_last_extraction_sec = sec_left
				if not is_offline and multiplayer.is_server():
					_rpc_update_extraction_hud.rpc(true, sec_left, _first_escape_route)
				else:
					_rpc_update_extraction_hud(true, sec_left, _first_escape_route)
			if _extraction_remaining <= 0.0:
				_finish_match_with_victory()


func _finish_match_with_victory() -> void:
	if _match_ended:
		return
	_match_ended = true
	var escaped_names: Array = []
	var lost_names: Array = []
	for pid in _escaped_peers.keys():
		escaped_names.append(str(_escaped_peers[pid].get("name", "Survivor")))
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			continue
		var pid := p.get_multiplayer_authority()
		if not _escaped_peers.has(pid):
			var p_name := str(p.get("player_name")) if p.get("player_name") != null else ("Player %d" % pid)
			lost_names.append(p_name)

	var route_txt := _first_escape_route if not _first_escape_route.is_empty() else "Compound Exit"
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and multiplayer.is_server():
		_rpc_trigger_victory.rpc(escaped_names, lost_names, route_txt, current_day, _match_elapsed_sec)
	else:
		_rpc_trigger_victory(escaped_names, lost_names, route_txt, current_day, _match_elapsed_sec)


@rpc("authority", "call_local", "reliable")
func _rpc_mark_player_escaped(peer_id: int, player_name_txt: String, route_name: String) -> void:
	_escaped_peers[peer_id] = {"name": player_name_txt, "route": route_name}
	if _first_escape_route.is_empty():
		_first_escape_route = route_name
	_show_network_notice("%s escaped via %s." % [player_name_txt, route_name], Color(0.75, 0.95, 0.78))
	var car_node := get_node_or_null("GarageCar")
	if car_node and car_node.has_method("remove_peer_from_seat"):
		car_node.remove_peer_from_seat(peer_id)
	for hs in get_tree().get_nodes_in_group("hiding_spots"):
		if is_instance_valid(hs) and hs.has_method("clear_occupant"):
			hs.clear_occupant(peer_id)
	if is_instance_valid(players_container):
		var p_node := players_container.get_node_or_null(str(peer_id))
		if p_node and is_instance_valid(p_node):
			p_node.set("flashlight_is_on", false)
			if p_node.is_multiplayer_authority() and p_node.has_method("set_cutscene_mode"):
				p_node.set_cutscene_mode(true)


@rpc("authority", "call_local", "reliable")
func _rpc_sync_garage_car(state: Dictionary) -> void:
	var car_node := get_node_or_null("GarageCar")
	if car_node and car_node.has_method("apply_state_dict"):
		car_node.apply_state_dict(state)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_hiding_spots(states: Dictionary) -> void:
	for rel_path in states.keys():
		var hs := get_node_or_null(NodePath(str(rel_path)))
		if hs and hs.has_method("apply_state_dict") and states[rel_path] is Dictionary:
			hs.apply_state_dict(states[rel_path] as Dictionary)


func _collect_tunnel_hatch_states() -> Dictionary:
	var out: Dictionary = {}
	var tunnel := get_node_or_null("UndergroundTunnel")
	if tunnel == null:
		return out
	for h_name in ["CellarTunnelEntrance", "ShackTunnelExit"]:
		var hatch := tunnel.get_node_or_null(h_name)
		if hatch and hatch.has_method("get_state_dict"):
			out[h_name] = hatch.get_state_dict()
	return out


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_tunnel_hatches(states: Dictionary) -> void:
	var tunnel := get_node_or_null("UndergroundTunnel")
	if tunnel == null:
		return
	for h_name in states.keys():
		var hatch := tunnel.get_node_or_null(str(h_name))
		if hatch and hatch.has_method("apply_state_dict") and states[h_name] is Dictionary:
			hatch.apply_state_dict(states[h_name] as Dictionary)


func _collect_attic_hatch_states() -> Dictionary:
	var out: Dictionary = {}
	for hatch in get_tree().get_nodes_in_group("attic_escape_hatches"):
		if is_instance_valid(hatch) and hatch.has_method("get_state_dict"):
			var hid := str(hatch.get("hatch_id"))
			if not hid.is_empty():
				out[hid] = hatch.get_state_dict()
	return out


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_attic_hatches(states: Dictionary) -> void:
	for hatch in get_tree().get_nodes_in_group("attic_escape_hatches"):
		if is_instance_valid(hatch) and hatch.has_method("apply_state_dict"):
			var hid := str(hatch.get("hatch_id"))
			if states.has(hid) and states[hid] is Dictionary:
				hatch.apply_state_dict(states[hid] as Dictionary)


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_stone_well(state: Dictionary) -> void:
	var well_node := get_node_or_null("StoneWellCrank")
	if well_node and well_node.has_method("apply_state_dict"):
		well_node.apply_state_dict(state)


func _collect_searchable_container_states() -> Dictionary:
	var out: Dictionary = {}
	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(sc) and sc.get("container_id") != null and sc.has_method("get_state_dict"):
			var cid := str(sc.get("container_id"))
			if not cid.is_empty():
				out[cid] = sc.get_state_dict()
	return out


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_searchable_containers(states: Dictionary) -> void:
	for sc in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(sc) and sc.get("container_id") != null and sc.has_method("apply_state_dict"):
			var cid := str(sc.get("container_id"))
			if states.has(cid) and states[cid] is Dictionary:
				sc.apply_state_dict(states[cid] as Dictionary)


func on_car_smashed_front_gate(seated_peer_ids: Array[int]) -> void:
	var local_id := multiplayer.get_unique_id() if (multiplayer and multiplayer.multiplayer_peer) else 1
	if local_id in seated_peer_ids:
		_show_network_notice("Smashed through the Front Main Gate.", Color(0.82, 0.94, 0.85))
	else:
		_show_network_notice("The car smashed the Front Main Gate, run for the driveway.", Color(0.95, 0.82, 0.45))
	if is_instance_valid(pontianak_node) and pontianak_node.has_method("alert_to_noise"):
		pontianak_node.alert_to_noise(Vector3(16.0, 0.2, -26.0), 2.0)


func on_car_reached_main_road(seated_peer_ids: Array[int]) -> void:
	if _match_ended or _is_exiting_scene:
		return
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		return
	var players := get_tree().get_nodes_in_group("players")
	for p in players:
		if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.is_inside_tree():
			continue
		var pid := p.get_multiplayer_authority()
		if pid in seated_peer_ids and not _escaped_peers.has(pid):
			var p_name := str(p.get("player_name")) if p.get("player_name") != null else ("Player %d" % pid)
			_escaped_peers[pid] = {"name": p_name, "route": "Garage Car"}
			if _first_escape_route.is_empty():
				_first_escape_route = "Garage Car"
			if not is_offline and multiplayer.is_server():
				_rpc_mark_player_escaped.rpc(pid, p_name, "Garage Car")
			else:
				_rpc_mark_player_escaped(pid, p_name, "Garage Car")

	var remaining_active := 0
	for p in players:
		if not is_instance_valid(p) or p.is_queued_for_deletion() or not p.is_inside_tree():
			continue
		var pid := p.get_multiplayer_authority()
		if _escaped_peers.has(pid):
			continue
		var st := int(p.get("life_state"))
		if st == 0 or st == 1:
			remaining_active += 1

	if _escaped_peers.size() > 0:
		if remaining_active == 0:
			_finish_match_with_victory()
		elif not _extraction_active:
			_extraction_active = true
			_extraction_remaining = EXTRACTION_DURATION
			_last_extraction_sec = int(ceil(_extraction_remaining))
			if not is_offline and multiplayer.is_server():
				_rpc_update_extraction_hud.rpc(true, _last_extraction_sec, _first_escape_route)
			else:
				_rpc_update_extraction_hud(true, _last_extraction_sec, _first_escape_route)


@rpc("authority", "call_local", "reliable")
func _rpc_update_extraction_hud(active: bool, seconds_left: int, route_name: String) -> void:
	if not active or _match_ended:
		if _extraction_hud and is_instance_valid(_extraction_hud):
			_extraction_hud.visible = false
		return
	if _extraction_hud == null or not is_instance_valid(_extraction_hud):
		_extraction_hud = CanvasLayer.new()
		_extraction_hud.name = "ExtractionHUD"
		_extraction_hud.layer = 55
		add_child(_extraction_hud)

		var panel := PanelContainer.new()
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.0
		panel.anchor_bottom = 0.0
		panel.offset_left = -240.0
		panel.offset_right = 240.0
		panel.offset_top = 20.0
		panel.offset_bottom = 68.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.04, 0.05, 0.88)
		sb.border_color = Color(0.92, 0.94, 0.96, 0.90)
		sb.set_border_width_all(1)
		panel.add_theme_stylebox_override("panel", sb)
		_extraction_hud.add_child(panel)

		_extraction_label = Label.new()
		_extraction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_extraction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_extraction_label.add_theme_font_size_override("font_size", 22 if _is_mobile_ui() else 15)
		_extraction_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
		panel.add_child(_extraction_label)

	_extraction_hud.visible = true
	if _extraction_label:
		_extraction_label.text = "EXTRACTION CLOSING IN %ds (%s)" % [maxi(0, seconds_left), route_name]


@rpc("authority", "call_local", "reliable")
func _rpc_trigger_victory(escaped_names: Array, lost_names: Array, route_name: String, day_num: int, elapsed_sec: float) -> void:
	_match_ended = true
	_extraction_active = false
	if _extraction_hud and is_instance_valid(_extraction_hud):
		_extraction_hud.visible = false
	if is_instance_valid(players_container):
		for p in players_container.get_children():
			if is_instance_valid(p) and p.is_multiplayer_authority() and p.has_method("set_cutscene_mode"):
				p.set_cutscene_mode(true)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

	if _victory_layer and is_instance_valid(_victory_layer):
		_victory_layer.queue_free()
	_victory_layer = CanvasLayer.new()
	_victory_layer.name = "VictoryOverlay"
	_victory_layer.layer = 96
	add_child(_victory_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.02, 0.03, 0.94)
	_victory_layer.add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_layer.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 340) if not _is_mobile_ui() else Vector2(680, 420)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.04, 0.04, 0.05, 0.98)
	card_sb.border_color = Color(0.92, 0.94, 0.96, 0.92)
	card_sb.set_border_width_all(1)
	card_sb.set_content_margin_all(28)
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "ESCAPED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 54 if _is_mobile_ui() else 44)
	title.add_theme_color_override("font_color", Color(0.94, 0.95, 0.96))
	vbox.add_child(title)

	var total_s := int(roundf(elapsed_sec))
	var mins := total_s / 60
	var secs := total_s % 60
	var meta := Label.new()
	meta.text = "Route: %s, Day %d, Time %02d:%02d" % [route_name, day_num, mins, secs]
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta.add_theme_font_size_override("font_size", 22 if _is_mobile_ui() else 16)
	meta.add_theme_color_override("font_color", Color(0.76, 0.78, 0.80))
	vbox.add_child(meta)

	var esc_lbl := Label.new()
	esc_lbl.text = "Survived: %s" % (", ".join(escaped_names) if not escaped_names.is_empty() else "None")
	esc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	esc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	esc_lbl.add_theme_font_size_override("font_size", 22 if _is_mobile_ui() else 16)
	esc_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.88))
	vbox.add_child(esc_lbl)

	if not lost_names.is_empty():
		var lost_lbl := Label.new()
		lost_lbl.text = "Left Behind: %s" % ", ".join(lost_names)
		lost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lost_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lost_lbl.add_theme_font_size_override("font_size", 20 if _is_mobile_ui() else 14)
		lost_lbl.add_theme_color_override("font_color", Color(0.74, 0.62, 0.62))
		vbox.add_child(lost_lbl)

	var btn := Button.new()
	btn.text = "RETURN TO MAIN MENU"
	btn.custom_minimum_size = Vector2(280, 56) if _is_mobile_ui() else Vector2(240, 42)
	btn.add_theme_font_size_override("font_size", 22 if _is_mobile_ui() else 15)
	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.92, 0.94, 0.96, 1.0)
	btn_sb.border_color = Color(0.92, 0.94, 0.96, 1.0)
	btn_sb.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", btn_sb)
	btn.add_theme_color_override("font_color", Color(0.05, 0.05, 0.06))
	btn.pressed.connect(func() -> void:
		var net := get_node_or_null("/root/NetworkManager")
		if net and net.has_method("leave_game_gracefully"):
			net.leave_game_gracefully()
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")
	)
	vbox.add_child(btn)
