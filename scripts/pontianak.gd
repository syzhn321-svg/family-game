extends CharacterBody3D

## Two-phase Pontianak chaser:
## - ROAM / IDLE: Floating rigidly with dirty white dress + cloth/hair sway only.
## - CHASE: Dress shifts to bloody red, flies toward target.

const GHOST_CLOTH_SHADER := preload("res://shaders/ghost_cloth.gdshader")
const GHOST_MODELS := preload("res://scripts/ghost_models.gd")
const AUDIO_BANK := preload("res://scripts/audio_bank.gd")
const FLASHLIGHT_PROFILES := preload("res://scripts/flashlight_profiles.gd")
var sfx_hum: AudioStream = null
var sfx_chase: AudioStream = null

const ROAM_SPEED: float = 1.65
const CHASE_BURST_SPEED: float = 2.70  # Initial lunge speed when spotting a player
const CHASE_SPEED: float = 2.35        # Settles slightly below player walk (2.45) after burst
const CHASE_RAMP_SPEED: float = 2.55   # Punishes open-hallway kiting on uninterrupted sight
const CHASE_BURST_DURATION: float = 3.0
const CHASE_LOS_RAMP_DELAY: float = 3.5
const CHASE_LOS_RAMP_DURATION: float = 2.5
const SIGHT_RANGE: float = 18.0
const DARK_CROUCH_SIGHT_RANGE: float = 5.5
const CLOSE_SENSE_RANGE: float = 2.6
const DARK_CROUCH_CLOSE_RANGE: float = 1.5
const FOV_COS_HALF_ANGLE: float = 0.15  # ~163 deg total forward vision cone (180 deg when flashlight is on)
const NOISE_HEAR_RANGE: float = 16.0
const LOSE_TARGET_TIME: float = 4.0
const SPOT_TELEGRAPH_TIME: float = 0.45
const CATCH_DISTANCE: float = 1.35

const OUTSIDE_WAYPOINTS: Array[Vector3] = [
	Vector3(24.0, 0.2, 26.5),   # Backyard center (clear west of barn)
	Vector3(16.0, 0.2, 29.0),   # Back gate path
	Vector3(-3.0, 0.2, 26.5),   # Back-left yard / stone well side
	Vector3(-12.5, 0.2, 5.0),   # West side yard corridor
	Vector3(10.33, 0.2, -13.0), # Outside front living sliding door
	Vector3(16.0, 0.2, -21.0),  # Front yard inside gate
	Vector3(21.70, 0.2, -13.0), # Outside front guest sliding door
	Vector3(42.0, 0.2, -16.5),  # Garage driveway apron (north of Evo X)
	Vector3(46.5, 0.2, 8.0),    # East side yard corridor
	Vector3(35.66, 0.2, 24.7),  # Outside back kitchen door (clear north of barn)
]

const INDOOR_WAYPOINTS: Array[Vector3] = [
	Vector3(12.0, 0.04, 3.5),    # Living Room 6 center
	Vector3(6.5, 0.04, 11.2),    # Central hallway
	Vector3(22.0, 0.04, -4.0),   # Dining / front hall
	Vector3(24.5, 0.04, 12.8),   # South-east hallway
	Vector3(34.5, 0.04, 18.0),   # Kitchen
	Vector3(16.5, 0.04, 6.0),    # Living / Dining divider
	Vector3(6.2, -3.16, 14.1),   # Basement cellar corridor
	Vector3(16.0, 5.06, 8.0),    # Attic center
]

const EXTERIOR_PORTALS: Array[Dictionary] = [
	{"name": "Ext_FrontLiving", "outside": Vector3(10.33, 0.2, -12.6), "inside": Vector3(10.33, 0.2, -9.0)},
	{"name": "Ext_FrontGuest", "outside": Vector3(21.70, 0.2, -12.6), "inside": Vector3(21.70, 0.2, -9.0)},
	{"name": "Ext_PorchSide", "outside": Vector3(25.5, 0.2, -12.73), "inside": Vector3(29.0, 0.2, -12.73)},
	{"name": "Ext_EastSide", "outside": Vector3(41.6, 0.2, -6.06), "inside": Vector3(38.1, 0.2, -6.06)},
	{"name": "Ext_BackKitchen", "outside": Vector3(35.66, 0.2, 24.9), "inside": Vector3(35.66, 0.2, 21.3)},
]

enum NavZone {
	EXTERIOR = 0,
	GROUND = 1,
	CELLAR = 2,
	ATTIC = 3,
	BARN = 4,
}

const WAYPOINTS: Array[Vector3] = OUTSIDE_WAYPOINTS

@export var is_active: bool = false
@export var is_chasing: bool = false
var chase_target_peer_id: int = 0

var visual_root: Node3D = null
var audio_player: AudioStreamPlayer3D = null
var _head_group: Node3D = null
var _hair_root: Node3D = null
var _jaw_pivot: Node3D = null
var _mouth_node: MeshInstance3D = null
var _mouth_rim_node: MeshInstance3D = null
var _eye_pivots: Array[Node3D] = []
var _arm_pivots: Array[Node3D] = []
var _forearm_pivots: Array[Node3D] = []

var _dress_mats: Array[ShaderMaterial] = []
var _static_dress_mat: ShaderMaterial = null
var _eye_mat: StandardMaterial3D = null
var _blood_blend: float = 0.0
var _hover_time: float = 0.0
var _head_twitch_timer: float = 0.0
var _head_twitch_target: Vector3 = Vector3.ZERO
var _head_twitch_current: Vector3 = Vector3.ZERO
var _jaw_snap_offset: float = 0.0
var _eye_dart_timer: float = 0.0
var _eye_dart_target: Vector2 = Vector2.ZERO
var _eye_dart_current: Vector2 = Vector2.ZERO
var _waypoint_idx: int = 0
var _wait_timer: float = 0.0
var _lose_timer: float = 0.0
var _telegraph_timer: float = 0.0
var _chase_elapsed: float = 0.0
var _los_ramp_timer: float = 0.0
var _target_player: Node3D = null
var _investigate_pos: Vector3 = Vector3.ZERO
var _has_investigate_pos: bool = false
var _catch_cooldown: float = 0.0
var _net_sync_accum: float = 0.0
var _compromised_hiders: Dictionary = {}
var _last_chase_los_time: float = -99.0
var _last_seen_player_time: Dictionary = {}
var _was_hiding_prev: Dictionary = {}

const INDOOR_GRID_MIN_X: float = -7.0
const INDOOR_GRID_MAX_X: float = 40.0
const INDOOR_GRID_MIN_Z: float = -15.0
const INDOOR_GRID_MAX_Z: float = 23.0
const INDOOR_GRID_CELL: float = 0.25
const INDOOR_BAKE_RADIUS: float = 0.21

const CELLAR_GRID_MIN_X: float = -3.8
const CELLAR_GRID_MAX_X: float = 15.0
const CELLAR_GRID_MIN_Z: float = 9.0
const CELLAR_GRID_MAX_Z: float = 19.4
const CELLAR_GRID_CELL: float = 0.25
const CELLAR_BAKE_RADIUS: float = 0.21

const ATTIC_GRID_MIN_X: float = 1.0
const ATTIC_GRID_MAX_X: float = 33.0
const ATTIC_GRID_MIN_Z: float = -3.0
const ATTIC_GRID_MAX_Z: float = 18.0
const ATTIC_GRID_CELL: float = 0.40
const ATTIC_BAKE_RADIUS: float = 0.22

const EXTERIOR_GRID_MIN_X: float = -20.0
const EXTERIOR_GRID_MAX_X: float = 50.0
const EXTERIOR_GRID_MIN_Z: float = -26.0
const EXTERIOR_GRID_MAX_Z: float = 35.0
const EXTERIOR_GRID_CELL: float = 0.50
const EXTERIOR_BAKE_RADIUS: float = 0.23

const BARN_GRID_MIN_X: float = 38.4
const BARN_GRID_MAX_X: float = 49.2
const BARN_GRID_MIN_Z: float = 26.4
const BARN_GRID_MAX_Z: float = 32.7
const BARN_GRID_CELL: float = 0.35
const BARN_BAKE_RADIUS: float = 0.21

const STAIR_CELLAR_TOP: Vector3 = Vector3(15.35, 0.04, 14.10)
const STAIR_CELLAR_BOT: Vector3 = Vector3(8.85, -3.16, 14.10)
const STAIR_CELLAR_DOWN_WPS: Array[Vector3] = [
	Vector3(14.60, 0.08, 14.10),
	Vector3(12.10, -1.52, 14.10),
	Vector3(9.60, -3.10, 14.10),
	Vector3(8.85, -3.16, 14.10),
]
const STAIR_CELLAR_UP_WPS: Array[Vector3] = [
	Vector3(9.60, -3.10, 14.10),
	Vector3(12.10, -1.52, 14.10),
	Vector3(14.60, 0.08, 14.10),
	Vector3(15.35, 0.04, 14.10),
]

const STAIR_ATTIC_BOT: Vector3 = Vector3(31.20, 0.04, 10.70)
const STAIR_ATTIC_TOP: Vector3 = Vector3(21.15, 5.06, 10.70)
const STAIR_ATTIC_UP_WPS: Array[Vector3] = [
	Vector3(30.40, 0.08, 10.70),
	Vector3(26.80, 2.60, 10.70),
	Vector3(25.60, 2.60, 10.70),
	Vector3(22.00, 5.10, 10.70),
	Vector3(21.15, 5.06, 10.70),
]
const STAIR_ATTIC_DOWN_WPS: Array[Vector3] = [
	Vector3(22.00, 5.10, 10.70),
	Vector3(25.60, 2.60, 10.70),
	Vector3(26.80, 2.60, 10.70),
	Vector3(30.40, 0.08, 10.70),
	Vector3(31.20, 0.04, 10.70),
]

const STAIR_BARN_BOT: Vector3 = Vector3(33.70, 0.04, 29.55)
const STAIR_BARN_TOP: Vector3 = Vector3(39.25, 2.34, 29.55)
const STAIR_BARN_UP_WPS: Array[Vector3] = [
	Vector3(34.40, 0.08, 29.55),
	Vector3(36.45, 1.24, 29.55),
	Vector3(38.50, 2.38, 29.55),
	Vector3(39.25, 2.34, 29.55),
]
const STAIR_BARN_DOWN_WPS: Array[Vector3] = [
	Vector3(38.50, 2.38, 29.55),
	Vector3(36.45, 1.24, 29.55),
	Vector3(34.40, 0.08, 29.55),
	Vector3(33.70, 0.04, 29.55),
]

var _astar: AStar3D = null
var _indoor_grid: AStarGrid2D = null
var _indoor_grid_baked: bool = false
var _indoor_walkable_count: int = 0
var _cellar_grid: AStarGrid2D = null
var _cellar_grid_baked: bool = false
var _cellar_walkable_count: int = 0
var _cellar_lock_sig: String = ""
var _attic_grid: AStarGrid2D = null
var _attic_grid_baked: bool = false
var _attic_walkable_count: int = 0
var _exterior_grid: AStarGrid2D = null
var _exterior_grid_baked: bool = false
var _exterior_walkable_count: int = 0
var _exterior_lock_sig: String = ""
var _barn_grid: AStarGrid2D = null
var _barn_grid_baked: bool = false
var _barn_walkable_count: int = 0
var _barn_lock_sig: String = ""
var _enemy_openable_doors: Array[Node3D] = []
var _doors_cached: bool = false
var _nav_zone_cached: int = -1
var _nav_path: PackedVector3Array = PackedVector3Array()
var _nav_path_idx: int = 0
var _nav_using_indoor: bool = false
var _nav_repath_timer: float = 0.0
var _nav_far_repath_timer: float = 0.0
var _nav_string_pull_timer: float = 0.0
var _door_push_timer: float = 0.0
var _portal_cache_timer: float = 0.0
var _cached_open_portals: Array[Dictionary] = []
var _cached_target_los_frame: int = -1
var _cached_target_los_val: bool = false
var _nav_last_goal: Vector3 = Vector3.INF
var _frame_nav_ignore_rids: Array[RID] = []
var _frame_nav_rids_valid: bool = false
var _reusable_ray_q: PhysicsRayQueryParameters3D = null
var _prebake_zone: int = NavZone.EXTERIOR
var _prebake_col: int = 0
var _prebake_done: bool = false
var _exterior_bake_col: int = 0
var _exterior_bake_in_progress: bool = false
var _indoor_bake_col: int = 0
var _indoor_bake_in_progress: bool = false
var _crossing_portal_name: String = ""
var _crossing_portal_exit: Vector3 = Vector3.ZERO
var _crossing_stair_name: String = ""
var _crossing_stair_waypoints: Array[Vector3] = []
var _crossing_stair_idx: int = 0
var _crossing_stair_target_zone: int = -1
var _portal_edge_ids: Dictionary = {}
var _smooth_move_dir: Vector3 = Vector3.ZERO
var _steer_bias_side: float = 1.0
var _steer_bias_timer: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector3 = Vector3.ZERO
var _stuck_sidestep_dir: float = 1.0
var relocate_count: int = 0

var _flinch_timer: float = 0.0
var _flinch_cooldown: float = 0.0
const LANTERN_BAIT_SIGHT_RANGE: float = 16.0
const LANTERN_BAIT_INSPECT_DURATION: float = 3.2
const LANTERN_BAIT_COOLDOWN: float = 22.0
var _lantern_bait_cooldowns: Dictionary = {}
var _investigating_lantern_id: String = ""
const UV_MIST_SHADER := preload("res://shaders/uv_spectral_mist.gdshader")
const UV_TRAIL_POOL_SIZE: int = 24
const UV_TRAIL_STEP_DIST: float = 1.15
const UV_TRAIL_MAX_AGE: float = 28.0
var _uv_trail_pool: Array[MeshInstance3D] = []
var _uv_trail_mats: Array[ShaderMaterial] = []
var _uv_trail_spawn_times: PackedFloat32Array = PackedFloat32Array()
var _uv_trail_alphas: PackedFloat32Array = PackedFloat32Array()
var _uv_trail_clock: float = 0.0
var _uv_trail_write_idx: int = 0
var _uv_trail_last_pos: Vector3 = Vector3.INF
var _uv_trail_update_accum: float = 0.0


func _ready() -> void:
	add_to_group("pontianak")
	collision_layer = 0
	collision_mask = 1  # Collide with walls/ground only, not players
	_init_nav_graph()
	_stuck_anchor = global_position
	_build_visual_model()
	_setup_audio()
	set_active(is_active)
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		set_process(true)
	else:
		_prebake_done = true
		set_process(false)


func _indoor_cell_size() -> float:
	return 0.35 if OS.has_feature("mobile") else INDOOR_GRID_CELL


func _exterior_cell_size() -> float:
	return 0.65 if OS.has_feature("mobile") else EXTERIOR_GRID_CELL


func _process(_delta: float) -> void:
	if _prebake_done or not is_inside_tree():
		set_process(false)
		return
	# Incrementally pre-bake Exterior then Ground grids while idle (6 columns/frame ~1-2ms)
	if _prebake_zone == NavZone.EXTERIOR:
		var sig := _compute_exterior_lock_sig()
		if _exterior_grid_baked and sig == _exterior_lock_sig:
			_prebake_zone = NavZone.GROUND
			_prebake_col = 0
			return
		if not _exterior_bake_in_progress or sig != _exterior_lock_sig:
			_exterior_lock_sig = sig
			_exterior_walkable_count = 0
			_ensure_doors_cached()
			_exterior_grid = _make_grid(EXTERIOR_GRID_MIN_X, EXTERIOR_GRID_MAX_X, EXTERIOR_GRID_MIN_Z, EXTERIOR_GRID_MAX_Z, _exterior_cell_size())
			_exterior_bake_col = 0
			_exterior_bake_in_progress = true
		var cols_ext := _exterior_grid.region.size.x
		var end_ext := mini(_exterior_bake_col + 6, cols_ext)
		_bake_exterior_columns(_exterior_bake_col, end_ext)
		_exterior_bake_col = end_ext
		if _exterior_bake_col >= cols_ext:
			_apply_wall_margin_weights(_exterior_grid, 1.8)
			_exterior_grid_baked = true
			_exterior_bake_in_progress = false
			_prebake_zone = NavZone.GROUND
			_prebake_col = 0
	elif _prebake_zone == NavZone.GROUND:
		if _indoor_grid_baked:
			_prebake_done = true
			set_process(false)
			return
		if not _indoor_bake_in_progress:
			_indoor_walkable_count = 0
			_ensure_doors_cached()
			_indoor_grid = _make_grid(INDOOR_GRID_MIN_X, INDOOR_GRID_MAX_X, INDOOR_GRID_MIN_Z, INDOOR_GRID_MAX_Z, _indoor_cell_size())
			_indoor_bake_col = 0
			_indoor_bake_in_progress = true
		var cols_in := _indoor_grid.region.size.x
		var end_in := mini(_indoor_bake_col + 6, cols_in)
		_bake_indoor_columns(_indoor_bake_col, end_in)
		_indoor_bake_col = end_in
		if _indoor_bake_col >= cols_in:
			_apply_wall_margin_weights(_indoor_grid, 2.2)
			_indoor_grid_baked = true
			_indoor_bake_in_progress = false
			_prebake_done = true
			set_process(false)
	else:
		_prebake_done = true
		set_process(false)


func set_active(active: bool) -> void:
	is_active = active
	visible = active
	set_physics_process(active)
	if not active:
		_lantern_bait_cooldowns.clear()
		_investigating_lantern_id = ""
	if audio_player:
		if active and not audio_player.playing:
			audio_player.play()
		elif not active and audio_player.playing:
			audio_player.stop()


func reset_to_roam() -> void:
	_target_player = null
	chase_target_peer_id = 0
	_has_investigate_pos = false
	_investigating_lantern_id = ""
	_catch_cooldown = 2.0
	_compromised_hiders.clear()
	_flinch_timer = 0.0
	_flinch_cooldown = 0.0
	_hide_uv_trails()
	_last_chase_los_time = -99.0
	_last_seen_player_time.clear()
	_was_hiding_prev.clear()
	_nav_path.clear()
	_nav_path_idx = 0
	_nav_repath_timer = 0.0
	_nav_far_repath_timer = 0.0
	_nav_string_pull_timer = 0.0
	_door_push_timer = 0.0
	_portal_cache_timer = 0.0
	_cached_open_portals.clear()
	_cached_target_los_frame = -1
	_cached_target_los_val = false
	_frame_nav_rids_valid = false
	_crossing_portal_name = ""
	_crossing_portal_exit = Vector3.ZERO
	_crossing_stair_name = ""
	_crossing_stair_waypoints.clear()
	_crossing_stair_idx = 0
	_crossing_stair_target_zone = -1
	_nav_zone_cached = -1
	_smooth_move_dir = Vector3.ZERO
	_steer_bias_timer = 0.0
	_stuck_timer = 0.0
	_set_chasing(false)
	if not WAYPOINTS.is_empty():
		_waypoint_idx = 0
		global_position = WAYPOINTS[0]
		_stuck_anchor = global_position


func alert_to_noise(world_pos: Vector3, strength: float = 1.0) -> void:
	if not is_active or not _is_authority():
		return
	var dist := global_position.distance_to(world_pos)
	if dist <= NOISE_HEAR_RANGE * clampf(strength, 0.5, 1.5):
		_investigate_pos = world_pos
		_has_investigate_pos = true
		_investigating_lantern_id = ""
		_wait_timer = 0.0


func _is_authority() -> bool:
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return true
	return multiplayer.is_server()


func _physics_process(delta: float) -> void:
	_hover_time += delta
	_update_visual_transition(delta)

	if _catch_cooldown > 0.0:
		_catch_cooldown = maxf(0.0, _catch_cooldown - delta)
	if _flinch_cooldown > 0.0:
		_flinch_cooldown = maxf(0.0, _flinch_cooldown - delta)
	if _flinch_timer > 0.0:
		_flinch_timer = maxf(0.0, _flinch_timer - delta)
		if _flinch_timer <= 0.0 and audio_player and is_instance_valid(audio_player):
			audio_player.pitch_scale = 1.0
	_update_uv_trails(delta)

	if _is_authority():
		if _flinch_timer > 0.0:
			velocity = Vector3.ZERO
			move_and_slide()
		else:
			_run_ai(delta)
			_frame_nav_rids_valid = false
		_net_sync_accum += delta
		if _net_sync_accum >= 0.05 and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_net_sync_accum = 0.0
			_sync_state.rpc(global_position, rotation.y, is_chasing, is_active, chase_target_peer_id)


func _is_player_fully_hiding(p: Node) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	var hm := int(p.get("hide_mode")) if p.get("hide_mode") != null else 0
	if hm == 3:
		return false
	if hm == 2:
		return bool(p.get("is_hiding"))
	var spot := p.get("hiding_spot") as Node
	if spot != null and is_instance_valid(spot) and spot.has_method("is_wardrobe_closed"):
		return bool(spot.is_wardrobe_closed()) and bool(p.get("is_hiding"))
	if hm == 1:
		return false
	return bool(p.get("is_hiding"))


func _run_ai(delta: float) -> void:
	_nav_repath_timer = maxf(0.0, _nav_repath_timer - delta)
	_nav_far_repath_timer = maxf(0.0, _nav_far_repath_timer - delta)
	_nav_string_pull_timer = maxf(0.0, _nav_string_pull_timer - delta)
	_door_push_timer = maxf(0.0, _door_push_timer - delta)
	_portal_cache_timer = maxf(0.0, _portal_cache_timer - delta)
	_frame_nav_ignore_rids = _collect_nav_ignore_rids()
	_frame_nav_rids_valid = true
	var players := get_tree().get_nodes_in_group("players")
	if players.is_empty():
		var world_root := _get_world_root()
		var p_root := world_root.get_node_or_null("Players") if world_root else null
		if p_root:
			for c in p_root.get_children():
				if c is Node3D:
					players.append(c)

	var seen_player: Node3D = null
	var best_dist := INF
	var self_inside := is_point_inside_house(global_position)
	if _portal_cache_timer <= 0.0 or _cached_open_portals.is_empty():
		_cached_open_portals = get_open_exterior_portals()
		_portal_cache_timer = 0.25
	var open_portals := _cached_open_portals
	_sync_portal_edges(open_portals)
	if _door_push_timer <= 0.0:
		_push_open_nearby_doors()
		_door_push_timer = 0.15

	var target_los := false
	_cached_target_los_frame = -1
	if is_chasing and is_instance_valid(_target_player):
		var t_hiding := _is_player_fully_hiding(_target_player)
		if not t_hiding:
			target_los = _has_line_of_sight(_target_player)
			_cached_target_los_frame = Engine.get_physics_frames()
			_cached_target_los_val = target_los
			if target_los:
				_last_chase_los_time = _hover_time

	for p in players:
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		if p.get("life_state") != null and int(p.get("life_state")) != 0:
			continue
		if p.get("_revive_grace_timer") != null and float(p.get("_revive_grace_timer")) > 0.0:
			continue
		var d := global_position.distance_to(p.global_position)
		var p_noise: float = float(p.get("noise_level")) if p.get("noise_level") != null else 0.0
		var pid := _resolve_player_peer_id(p)
		var p_hiding := _is_player_fully_hiding(p)
		var prev_hiding := bool(_was_hiding_prev.get(pid, false))
		_was_hiding_prev[pid] = p_hiding
		var spot := p.get("hiding_spot") as Node
		var spot_front: Vector3 = (p as Node3D).global_position
		if spot and is_instance_valid(spot) and spot.has_method("get_front_stand_world_pos"):
			spot_front = spot.get_front_stand_world_pos()

		if not p_hiding:
			_compromised_hiders.erase(pid)
			# Hearing loud players (running, hand-cranking, loud VoIP)
			if p_noise >= 0.65 and d <= NOISE_HEAR_RANGE * p_noise:
				_set_investigate_target(p.global_position, self_inside, open_portals)
		else:
			if not prev_hiding:
				var last_seen_t: float = float(_last_seen_player_time.get(pid, -99.0))
				var recently_seen := (_hover_time - last_seen_t) <= 1.25
				var saw_entering := d <= SIGHT_RANGE and _has_line_of_sight_to_point(spot_front) and (d <= CLOSE_SENSE_RANGE or _is_in_fov_point(spot_front, FOV_COS_HALF_ANGLE))
				if recently_seen or saw_entering:
					_compromised_hiders[pid] = true
			var p_light_on: bool = bool(p.get("flashlight_is_on")) and bool(p.get("has_flashlight")) and (bool(p.is_flashlight_slot_active()) if p.has_method("is_flashlight_slot_active") else int(p.get("active_slot")) == 0)
			if p_light_on and d <= SIGHT_RANGE and _has_line_of_sight_to_point(spot_front) and (d <= 6.5 or _is_in_fov_point(spot_front, 0.0)):
				_compromised_hiders[pid] = true
			if is_chasing and _target_player == p and (_hover_time - _last_chase_los_time) <= 1.25 and d <= 12.0:
				_compromised_hiders[pid] = true
			if p_noise >= 0.72 and d <= NOISE_HEAR_RANGE * p_noise:
				_set_investigate_target(spot_front, self_inside, open_portals)
				if p_noise >= 0.78 and d <= 4.2:
					_compromised_hiders[pid] = true
			if _compromised_hiders.has(pid) and d < best_dist:
				best_dist = d
				seen_player = p
			continue

		# Sight / close proximity detection (per-flashlight role sight ranges)
		var is_crouch := bool(p.get("crouching")) if p.get("crouching") != null else false
		var light_on := bool(p.get("flashlight_is_on")) if p.get("flashlight_is_on") != null else true
		var p_mode := str(p.get("flashlight_mode")) if p.get("flashlight_mode") != null else "normal"
		var p_high_beam := bool(p.get("is_high_beam")) if p.get("is_high_beam") != null else false
		var eff_sight := DARK_CROUCH_SIGHT_RANGE if (is_crouch and not light_on) else (FLASHLIGHT_PROFILES.get_pontianak_sight_range(p_mode, p_high_beam) if light_on else SIGHT_RANGE)
		var close_sense := DARK_CROUCH_CLOSE_RANGE if (is_crouch and not light_on) else CLOSE_SENSE_RANGE
		var fov_dot := 0.0 if light_on else FOV_COS_HALF_ANGLE
		if d <= eff_sight:
			if (d <= close_sense and _has_line_of_sight(p)) or (_is_in_fov(p, fov_dot) and _has_line_of_sight(p)):
				_last_seen_player_time[pid] = _hover_time
				if d < best_dist:
					best_dist = d
					seen_player = p

	if seen_player:
		if seen_player != _target_player:
			_chase_elapsed = 0.0
			_los_ramp_timer = 0.0
		_target_player = seen_player
		chase_target_peer_id = _resolve_player_peer_id(_target_player)
		_investigating_lantern_id = ""
		_lose_timer = LOSE_TARGET_TIME
		_set_chasing(true)
	elif is_chasing:
		_lose_timer -= delta
		if _lose_timer <= 0.0 or not is_instance_valid(_target_player):
			_target_player = null
			chase_target_peer_id = 0
			_set_chasing(false)

	# Placed Kerosene Lantern bait / curiosity when roaming
	if not is_chasing and not _has_investigate_pos and seen_player == null:
		var best_ln: Node3D = null
		var best_lid := ""
		var best_ld := INF
		for ln in get_tree().get_nodes_in_group("placed_lantern"):
			if not (ln is Node3D) or not is_instance_valid(ln):
				continue
			if not bool(ln.get("is_lit")):
				continue
			var lid := str(ln.get("lantern_id"))
			if lid.is_empty():
				lid = str(ln.name)
			if float(_lantern_bait_cooldowns.get(lid, 0.0)) > _hover_time:
				continue
			var ln_pos := (ln as Node3D).global_position
			var ld := global_position.distance_to(ln_pos)
			if ld > LANTERN_BAIT_SIGHT_RANGE or ld >= best_ld:
				continue
			if _has_line_of_sight_to_point(ln_pos):
				best_ld = ld
				best_ln = ln as Node3D
				best_lid = lid
		if best_ln != null:
			_set_investigate_target(best_ln.global_position, self_inside, open_portals)
			if _has_investigate_pos:
				_investigating_lantern_id = best_lid
				_lantern_bait_cooldowns[best_lid] = _hover_time + LANTERN_BAIT_COOLDOWN
				_wait_timer = 0.0

	var move_target := global_position
	var speed := ROAM_SPEED

	if is_chasing and is_instance_valid(_target_player):
		var target_hiding := _is_player_fully_hiding(_target_player)
		var t_pid := _resolve_player_peer_id(_target_player)
		var target_compromised := _compromised_hiders.has(t_pid)
		var nav_goal := _target_player.global_position
		var target_spot := _target_player.get("hiding_spot") as Node
		if target_hiding and target_spot and is_instance_valid(target_spot) and target_spot.has_method("get_front_stand_world_pos"):
			nav_goal = target_spot.get_front_stand_world_pos()

		if target_hiding and not target_compromised:
			speed = 0.0
		else:
			move_target = _compute_nav_target(nav_goal, self_inside, open_portals, delta)
			if _telegraph_timer > 0.0:
				_telegraph_timer -= delta
				speed = 0.0
			else:
				_chase_elapsed += delta
				var burst_t := clampf(_chase_elapsed / CHASE_BURST_DURATION, 0.0, 1.0)
				speed = lerpf(CHASE_BURST_SPEED, CHASE_SPEED, burst_t)
				if (_cached_target_los_frame == Engine.get_physics_frames() and _cached_target_los_val) if (not target_hiding) else false:
					_los_ramp_timer += delta
					if _los_ramp_timer > CHASE_LOS_RAMP_DELAY:
						var ramp_t := clampf((_los_ramp_timer - CHASE_LOS_RAMP_DELAY) / CHASE_LOS_RAMP_DURATION, 0.0, 1.0)
						speed = maxf(speed, lerpf(CHASE_SPEED, CHASE_RAMP_SPEED, ramp_t))
				else:
					_los_ramp_timer = 0.0

		var can_catch := false
		if target_hiding:
			var flat_front_d := Vector2(global_position.x - nav_goal.x, global_position.z - nav_goal.z).length()
			can_catch = target_compromised and flat_front_d <= 1.45
		else:
			can_catch = global_position.distance_to(_target_player.global_position) <= CATCH_DISTANCE

		if can_catch and _catch_cooldown <= 0.0:
			_catch_cooldown = 2.5
			if target_hiding and target_spot and is_instance_valid(target_spot) and target_spot.has_method("force_open_by_enemy"):
				target_spot.force_open_by_enemy()
				var cur_scene := get_tree().current_scene
				if cur_scene:
					var amb := cur_scene.get_node_or_null("HorrorAmbienceController")
					if amb and amb.has_method("play_tension_stinger"):
						amb.play_tension_stinger()
			_compromised_hiders.erase(t_pid)
			var caught := _target_player
			var target_pid := chase_target_peer_id
			_target_player = null
			chase_target_peer_id = 0
			_set_chasing(false)
			if caught.has_method("receive_caught_by_pontianak"):
				if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and target_pid > 0:
					caught.receive_caught_by_pontianak.rpc_id(target_pid)
				else:
					caught.receive_caught_by_pontianak()
			elif caught.has_method("apply_jumpscare_shake"):
				caught.apply_jumpscare_shake(0.65)
	elif _has_investigate_pos:
		move_target = _compute_nav_target(_investigate_pos, self_inside, open_portals, delta)
		speed = ROAM_SPEED * 1.25
		var arrive_dist := 1.6 if not _investigating_lantern_id.is_empty() else 1.3
		if Vector2(global_position.x - _investigate_pos.x, global_position.z - _investigate_pos.z).length() < arrive_dist and absf(global_position.y - _investigate_pos.y) < 1.2:
			_has_investigate_pos = false
			_nav_path.clear()
			if not _investigating_lantern_id.is_empty():
				_wait_timer = LANTERN_BAIT_INSPECT_DURATION
				_investigating_lantern_id = ""
			else:
				_wait_timer = 1.5
	else:
		if _wait_timer > 0.0:
			_wait_timer -= delta
			velocity = Vector3.ZERO
			move_and_slide()
			return
		var patrol_pool := _get_active_patrol_pool(self_inside, open_portals)
		var wp := patrol_pool[_waypoint_idx % patrol_pool.size()]
		move_target = _compute_nav_target(wp, self_inside, open_portals, delta)
		if Vector2(global_position.x - wp.x, global_position.z - wp.z).length() < 1.4 and absf(global_position.y - wp.y) < 1.2:
			_waypoint_idx = (_waypoint_idx + 1) % patrol_pool.size()
			_nav_path.clear()
			_wait_timer = randf_range(1.2, 2.8)
			return

	var on_stair := not _crossing_stair_name.is_empty()
	var to_target := move_target - global_position
	if on_stair:
		if speed > 0.05 and to_target.length_squared() > 0.001:
			var dir3 := to_target.normalized()
			var flat_dir := Vector2(dir3.x, dir3.z)
			if flat_dir.length_squared() > 0.001:
				var target_yaw := atan2(-dir3.x, -dir3.z)
				rotation.y = lerp_angle(rotation.y, target_yaw, delta * (9.0 if is_chasing else 4.5))
			velocity = dir3 * speed
		else:
			velocity = Vector3.ZERO
		_smooth_move_dir = Vector3.ZERO
	else:
		to_target.y = 0.0
		if speed > 0.05 and to_target.length_squared() > 0.001:
			var dir := _steer_around_obstacles(to_target.normalized(), delta)
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, delta * (9.0 if is_chasing else 4.5))
			velocity = dir * speed
		else:
			_smooth_move_dir = Vector3.ZERO
			velocity = Vector3.ZERO
		var floor_y := _sample_floor_height(global_position)
		velocity.y = clampf(((floor_y + 0.04) - global_position.y) * 8.0, -3.5, 3.5)
		velocity = _clamp_velocity_out_of_vent(velocity, delta)

	var pre_slide_pos := global_position
	move_and_slide()
	_frame_nav_rids_valid = false
	if not on_stair:
		_enforce_outside_crawling_vent(pre_slide_pos)

	if speed > 0.2:
		if global_position.distance_to(_stuck_anchor) >= 0.35:
			_stuck_anchor = global_position
			_stuck_timer = 0.0
		else:
			_stuck_timer += delta
			if _stuck_timer >= 1.4:
				_nav_repath_timer = 0.0
				_nav_path.clear()
				_stuck_sidestep_dir = -_stuck_sidestep_dir
				_push_open_nearby_doors()
			if _stuck_timer >= 3.5:
				_relocate_if_stuck(self_inside)


func _get_world_root() -> Node:
	if is_inside_tree():
		var cs := get_tree().current_scene
		if cs != null:
			return cs
	return get_parent()


func is_point_inside_house_xz(pos: Vector3) -> bool:
	var in_main := pos.x >= -7.0 and pos.x <= 39.6 and pos.z >= -10.6 and pos.z <= 22.9
	var in_bay := pos.x >= 27.3 and pos.x <= 39.6 and pos.z >= -14.8 and pos.z <= -10.6
	return in_main or in_bay


func get_nav_zone(pos: Vector3) -> int:
	if pos.y < -0.55:
		return NavZone.CELLAR
	if pos.y >= 3.60:
		return NavZone.ATTIC
	if pos.y >= 1.50 and pos.x >= 35.0 and pos.x <= 50.0 and pos.z >= 25.5 and pos.z <= 33.5:
		return NavZone.BARN
	if is_point_inside_house_xz(pos):
		return NavZone.GROUND
	return NavZone.EXTERIOR


func is_point_inside_house(pos: Vector3) -> bool:
	var z := get_nav_zone(pos)
	return z == NavZone.GROUND or z == NavZone.CELLAR or z == NavZone.ATTIC


func is_point_in_crawling_vent(pos: Vector3) -> bool:
	if pos.y < -3.35:
		return true
	if pos.y < -0.55 and pos.x >= 3.60 and pos.x <= 7.00 and pos.z >= 13.50 and pos.z <= 14.90:
		return true
	if pos.y < 1.2 and pos.x >= 40.80 and pos.x <= 43.65 and pos.z >= -1.80 and pos.z <= -0.40:
		return true
	return false


func _is_near_crawling_vent(pos: Vector3) -> bool:
	if pos.y < -3.35:
		return true
	if pos.y < -0.55 and pos.x >= 3.42 and pos.x <= 7.18 and pos.z >= 13.32 and pos.z <= 15.08:
		return true
	if pos.y < 1.2 and pos.x >= 40.62 and pos.x <= 43.83 and pos.z >= -1.98 and pos.z <= -0.22:
		return true
	return false


func get_open_exterior_portals() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var scene := _get_world_root()
	if scene == null:
		return result
	var doors_root := scene.get_node_or_null("HouseDoors")
	if doors_root == null:
		return result
	for p_info: Dictionary in EXTERIOR_PORTALS:
		var grp := doors_root.get_node_or_null(str(p_info["name"]))
		if grp == null:
			continue
		var grille_unlocked := false
		for ch in grp.get_children():
			if ch.get("door_kind") == null:
				continue
			var dk := int(ch.get("door_kind"))
			if dk == 1 or dk == 3:
				if not bool(ch.get("is_locked")):
					grille_unlocked = true
					break
		if grille_unlocked:
			result.append(p_info)
	return result


func _get_active_patrol_pool(self_inside: bool, open_portals: Array[Dictionary]) -> Array[Vector3]:
	if not self_inside and open_portals.is_empty():
		return OUTSIDE_WAYPOINTS
	var pool: Array[Vector3] = []
	for p: Vector3 in OUTSIDE_WAYPOINTS:
		pool.append(p)
	for p: Vector3 in INDOOR_WAYPOINTS:
		pool.append(p)
	return pool


func _set_investigate_target(target_pos: Vector3, self_inside: bool, open_portals: Array[Dictionary]) -> void:
	_investigating_lantern_id = ""
	if not self_inside and is_point_inside_house(target_pos) and open_portals.is_empty():
		var best_out := EXTERIOR_PORTALS[0]["outside"] as Vector3
		var best_d := INF
		for p_info: Dictionary in EXTERIOR_PORTALS:
			var out_p := p_info["outside"] as Vector3
			var d := out_p.distance_to(target_pos)
			if d < best_d:
				best_d = d
				best_out = out_p
		_investigate_pos = best_out
	else:
		_investigate_pos = target_pos
	_has_investigate_pos = true


func _is_aligned_in_portal_corridor(pos: Vector3, wp_entry: Vector3, wp_exit: Vector3) -> bool:
	var seg := Vector2(wp_exit.x - wp_entry.x, wp_exit.z - wp_entry.z)
	var seg_len := seg.length()
	if seg_len < 0.1:
		return true
	var seg_dir := seg / seg_len
	var rel := Vector2(pos.x - wp_entry.x, pos.z - wp_entry.z)
	var along := rel.dot(seg_dir)
	var perp := absf(rel.x * (-seg_dir.y) + rel.y * seg_dir.x)
	return perp <= 0.65 and along >= -1.05 and along <= seg_len + 0.4


func _route_across_portals(goal: Vector3, self_inside: bool, open_portals: Array[Dictionary]) -> Vector3:
	var goal_inside := is_point_inside_house(goal)
	if self_inside == goal_inside:
		return goal
	if open_portals.is_empty():
		var nearest_out := EXTERIOR_PORTALS[0]["outside"] as Vector3
		var best_d := INF
		for p_info: Dictionary in EXTERIOR_PORTALS:
			var out_p := p_info["outside"] as Vector3
			var d := global_position.distance_to(out_p)
			if d < best_d:
				best_d = d
				nearest_out = out_p
		return nearest_out
	var chosen := open_portals[0]
	var min_cost := INF
	for p_info: Dictionary in open_portals:
		var entry_pt := (p_info["inside"] if self_inside else p_info["outside"]) as Vector3
		var exit_pt := (p_info["outside"] if self_inside else p_info["inside"]) as Vector3
		var cost := global_position.distance_to(entry_pt) + exit_pt.distance_to(goal)
		if cost < min_cost:
			min_cost = cost
			chosen = p_info
	var wp_entry := (chosen["inside"] if self_inside else chosen["outside"]) as Vector3
	var wp_exit := (chosen["outside"] if self_inside else chosen["inside"]) as Vector3
	if Vector2(global_position.x - wp_entry.x, global_position.z - wp_entry.z).length() <= 1.25 or _is_aligned_in_portal_corridor(global_position, wp_entry, wp_exit):
		return wp_exit
	return wp_entry


func _collect_enemy_doors_recursive(node: Node, out_list: Array[Node3D]) -> void:
	if node is Node3D and node.has_method("open_for_enemy"):
		out_list.append(node as Node3D)
	for ch in node.get_children():
		_collect_enemy_doors_recursive(ch, out_list)


func _ensure_doors_cached() -> void:
	if _doors_cached and not _enemy_openable_doors.is_empty():
		return
	_enemy_openable_doors.clear()
	var scene := _get_world_root()
	if scene == null:
		return
	_doors_cached = true
	for root_name: String in ["HouseDoors", "HouseAttic", "BasementCellar", "ExteriorSideYards", "GarageBackShack", "RaisedAnimalBarn"]:
		var r := scene.get_node_or_null(root_name)
		if r != null:
			_collect_enemy_doors_recursive(r, _enemy_openable_doors)


func _refresh_unlocked_interior_door_rids() -> void:
	_doors_cached = false
	_ensure_doors_cached()


func _get_nav_ignore_rids() -> Array[RID]:
	if _frame_nav_rids_valid:
		return _frame_nav_ignore_rids
	return _collect_nav_ignore_rids()


func _get_reusable_ray_q(from_p: Vector3, to_p: Vector3, ex: Array[RID]) -> PhysicsRayQueryParameters3D:
	if _reusable_ray_q == null:
		_reusable_ray_q = PhysicsRayQueryParameters3D.new()
		_reusable_ray_q.collision_mask = 1
	_reusable_ray_q.from = from_p
	_reusable_ray_q.to = to_p
	_reusable_ray_q.exclude = ex
	return _reusable_ray_q


func _collect_nav_ignore_rids() -> Array[RID]:
	var ex := _collect_player_rids()
	if is_inside_tree():
		_ensure_doors_cached()
	for d: Node3D in _enemy_openable_doors:
		if is_instance_valid(d) and d is CollisionObject3D and not bool(d.get("is_locked")):
			ex.append((d as CollisionObject3D).get_rid())
	return ex


func _push_open_nearby_interior_doors() -> void:
	_push_open_nearby_doors()


func _push_open_nearby_doors() -> void:
	if not is_inside_tree():
		return
	_ensure_doors_cached()
	for leaf: Node3D in _enemy_openable_doors:
		if not is_instance_valid(leaf):
			continue
		if bool(leaf.get("is_locked")) or bool(leaf.get("is_open")):
			continue
		var dw: float = float(leaf.get("door_width")) if leaf.get("door_width") != null else 0.0
		var leaf_center := leaf.to_global(Vector3(dw * 0.5, 0.0, 0.0))
		if absf(global_position.y - leaf_center.y) <= 2.2:
			if Vector2(global_position.x - leaf_center.x, global_position.z - leaf_center.z).length() <= 2.75:
				leaf.call("open_for_enemy")


func _sample_floor_height(pos: Vector3) -> float:
	if not is_inside_tree():
		return pos.y
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, pos.y + 0.65, pos.z),
		Vector3(pos.x, pos.y - 0.85, pos.z),
		1
	)
	q.exclude = _get_nav_ignore_rids()
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return pos.y
	return (hit["position"] as Vector3).y


func _init_nav_graph() -> void:
	_astar = AStar3D.new()
	var ext_pts: Dictionary = {
		0: Vector3(16.0, 0.2, -21.0),    # Front yard inside gate
		1: Vector3(10.33, 0.2, -13.0),   # Ext_FrontLiving outside
		2: Vector3(21.70, 0.2, -13.0),   # Ext_FrontGuest outside
		3: Vector3(25.5, 0.2, -12.73),   # Ext_PorchSide outside
		4: Vector3(-11.5, 0.2, -18.5),   # NW compound corner
		5: Vector3(-12.5, 0.2, 5.0),     # West yard corridor
		6: Vector3(-12.5, 0.2, 25.0),    # SW compound corner (north of well)
		7: Vector3(-3.0, 0.2, 26.5),     # Back-left yard
		8: Vector3(16.0, 0.2, 29.0),     # Back gate path
		9: Vector3(24.0, 0.2, 26.5),     # Backyard center
		10: Vector3(29.2, 0.2, 24.8),    # NW of barn corridor
		11: Vector3(35.66, 0.2, 24.7),   # Ext_BackKitchen outside (north of barn)
		12: Vector3(46.2, 0.2, 24.7),    # SE compound corner (east of barn)
		13: Vector3(46.5, 0.2, 8.0),     # East backyard corridor (south of cement shack)
		14: Vector3(46.8, 0.2, -6.06),   # East garage corridor (east of carport pillars)
		15: Vector3(41.5, 0.2, -6.06),   # Ext_EastSide outside (SW of Evo X)
		16: Vector3(42.0, 0.2, -16.5),   # NE garage apron (north of Evo X)
		17: Vector3(25.0, 0.2, -19.5),   # Front-east lawn (clear west & north of Room 9)
		18: Vector3(46.8, 0.2, -16.5),   # Outer NE garage corner (east & north of carport)
	}
	for pid: int in ext_pts.keys():
		_astar.add_point(pid, ext_pts[pid])

	var ext_edges: Array = [
		[0, 1], [0, 2], [0, 4], [0, 17],
		[1, 2], [1, 4], [2, 3], [2, 17], [3, 17],
		[4, 5], [5, 6], [6, 7], [7, 8], [8, 9],
		[9, 10], [10, 11], [11, 12], [12, 13],
		[14, 15], [14, 18], [15, 16], [18, 16], [16, 17],
	]
	for edge: Variant in ext_edges:
		var e_arr := edge as Array
		_astar.connect_points(int(e_arr[0]), int(e_arr[1]), true)

	var int_pts: Dictionary = {
		20: Vector3(10.33, 0.2, -8.5),   # Ext_FrontLiving inside
		21: Vector3(21.70, 0.2, -8.5),   # Ext_FrontGuest inside
		22: Vector3(29.5, 0.2, -12.73),  # Ext_PorchSide inside (Room 9)
		23: Vector3(37.8, 0.2, -6.06),   # Ext_EastSide inside (Room 8)
		24: Vector3(35.66, 0.2, 20.8),   # Ext_BackKitchen inside (Room 16)
		25: Vector3(11.5, 0.2, 2.5),     # Living Room 6 center
		26: Vector3(6.5, 0.2, 11.2),     # Central Hallway west
		27: Vector3(1.5, 0.2, -3.0),     # Room 1 Master doorway side
		28: Vector3(1.5, 0.2, 6.3),      # Room 3 Bed doorway side
		29: Vector3(1.5, 0.2, 16.8),     # Room 5/11 Suite doorway side
		30: Vector3(23.5, 0.2, 2.5),     # Room 10 Dining Hall
		31: Vector3(32.5, 0.2, -6.0),    # Room 8 Center
		32: Vector3(16.5, 0.2, 12.5),    # South Hallway
		33: Vector3(12.5, 0.2, 17.5),    # Room 12 Bed
		34: Vector3(23.8, 0.2, 18.0),    # Room 15 Bed
		35: Vector3(33.5, 0.2, 16.5),    # Room 16 Kitchen center
	}
	for pid: int in int_pts.keys():
		_astar.add_point(pid, int_pts[pid])

	var int_edges: Array = [
		[20, 25], [20, 21], [21, 30], [21, 31],
		[22, 31], [23, 31],
		[25, 26], [25, 27], [25, 30], [25, 32],
		[26, 28], [26, 29], [26, 32], [26, 33],
		[30, 31], [30, 32], [30, 35],
		[32, 33], [32, 34], [32, 35],
		[35, 24],
	]
	for edge: Variant in int_edges:
		var e_arr := edge as Array
		_astar.connect_points(int(e_arr[0]), int(e_arr[1]), true)

	_portal_edge_ids = {
		"Ext_FrontLiving": Vector2i(1, 20),
		"Ext_FrontGuest": Vector2i(2, 21),
		"Ext_PorchSide": Vector2i(3, 22),
		"Ext_EastSide": Vector2i(15, 23),
		"Ext_BackKitchen": Vector2i(11, 24),
	}


func _sync_portal_edges(open_portals: Array[Dictionary]) -> void:
	if _astar == null:
		return
	var open_names: Dictionary = {}
	for p_info: Dictionary in open_portals:
		open_names[str(p_info["name"])] = true
	for p_name: Variant in _portal_edge_ids.keys():
		var pair := _portal_edge_ids[p_name] as Vector2i
		var should_connect := open_names.has(str(p_name))
		var is_conn := _astar.are_points_connected(pair.x, pair.y)
		if should_connect and not is_conn:
			_astar.connect_points(pair.x, pair.y, true)
		elif not should_connect and is_conn:
			_astar.disconnect_points(pair.x, pair.y, true)


func _make_grid(min_x: float, max_x: float, min_z: float, max_z: float, cell_sz: float) -> AStarGrid2D:
	var cols := int(ceilf((max_x - min_x) / cell_sz))
	var rows := int(ceilf((max_z - min_z) / cell_sz))
	var g := AStarGrid2D.new()
	g.region = Rect2i(0, 0, cols, rows)
	g.cell_size = Vector2(cell_sz, cell_sz)
	g.offset = Vector2(min_x + cell_sz * 0.5, min_z + cell_sz * 0.5)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	return g


func _apply_wall_margin_weights(g: AStarGrid2D, weight: float = 2.2) -> void:
	var cols := g.region.size.x
	var rows := g.region.size.y
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for gx: int in range(cols):
		for gz: int in range(rows):
			var cell := Vector2i(gx, gz)
			if g.is_point_solid(cell):
				continue
			var near_wall := false
			for d: Vector2i in dirs:
				var nx := gx + d.x
				var nz := gz + d.y
				if nx < 0 or nx >= cols or nz < 0 or nz >= rows or g.is_point_solid(Vector2i(nx, nz)):
					near_wall = true
					break
			if near_wall:
				g.set_point_weight_scale(cell, weight)


func _world_to_grid_generic(g: AStarGrid2D, min_x: float, min_z: float, cell_sz: float, pos: Vector3) -> Vector2i:
	var gx := int(floorf((pos.x - min_x) / cell_sz))
	var gz := int(floorf((pos.z - min_z) / cell_sz))
	if g != null:
		gx = clampi(gx, 0, g.region.size.x - 1)
		gz = clampi(gz, 0, g.region.size.y - 1)
	return Vector2i(gx, gz)


func _grid_to_world_generic(min_x: float, min_z: float, cell_sz: float, y_val: float, cell: Vector2i) -> Vector3:
	return Vector3(min_x + (float(cell.x) + 0.5) * cell_sz, y_val, min_z + (float(cell.y) + 0.5) * cell_sz)


func _find_nearest_walkable_generic(g: AStarGrid2D, min_x: float, min_z: float, cell_sz: float, pos: Vector3, max_radius: int = 8) -> Vector2i:
	if g == null:
		return Vector2i(-1, -1)
	var base := _world_to_grid_generic(g, min_x, min_z, cell_sz, pos)
	if not g.is_point_solid(base):
		return base
	var w := g.region.size.x
	var h := g.region.size.y
	var best_cell := Vector2i(-1, -1)
	var best_d2 := INF
	for r: int in range(1, max_radius + 1):
		for dx: int in range(-r, r + 1):
			for dz: int in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var cx := base.x + dx
				var cz := base.y + dz
				if cx < 0 or cx >= w or cz < 0 or cz >= h:
					continue
				var c := Vector2i(cx, cz)
				if not g.is_point_solid(c):
					var d2 := float(dx * dx + dz * dz)
					if d2 < best_d2:
						best_d2 = d2
						best_cell = c
		if best_cell.x >= 0:
			return best_cell
	return best_cell


func _world_to_grid_cell(pos: Vector3) -> Vector2i:
	return _world_to_grid_generic(_indoor_grid, INDOOR_GRID_MIN_X, INDOOR_GRID_MIN_Z, _indoor_cell_size(), pos)


func _grid_cell_to_world(cell: Vector2i) -> Vector3:
	return _grid_to_world_generic(INDOOR_GRID_MIN_X, INDOOR_GRID_MIN_Z, _indoor_cell_size(), 0.04, cell)


func _find_nearest_walkable_cell(pos: Vector3, max_radius: int = 8) -> Vector2i:
	return _find_nearest_walkable_generic(_indoor_grid, INDOOR_GRID_MIN_X, INDOOR_GRID_MIN_Z, _indoor_cell_size(), pos, max_radius)


func _get_zone_grid(zone: int) -> AStarGrid2D:
	match zone:
		NavZone.GROUND:
			return _indoor_grid
		NavZone.CELLAR:
			return _cellar_grid
		NavZone.ATTIC:
			return _attic_grid
		NavZone.EXTERIOR:
			return _exterior_grid
		NavZone.BARN:
			return _barn_grid
	return _exterior_grid


func _world_to_zone_cell(zone: int, pos: Vector3) -> Vector2i:
	match zone:
		NavZone.GROUND:
			return _world_to_grid_generic(_indoor_grid, INDOOR_GRID_MIN_X, INDOOR_GRID_MIN_Z, _indoor_cell_size(), pos)
		NavZone.CELLAR:
			return _world_to_grid_generic(_cellar_grid, CELLAR_GRID_MIN_X, CELLAR_GRID_MIN_Z, CELLAR_GRID_CELL, pos)
		NavZone.ATTIC:
			return _world_to_grid_generic(_attic_grid, ATTIC_GRID_MIN_X, ATTIC_GRID_MIN_Z, ATTIC_GRID_CELL, pos)
		NavZone.BARN:
			return _world_to_grid_generic(_barn_grid, BARN_GRID_MIN_X, BARN_GRID_MIN_Z, BARN_GRID_CELL, pos)
		_:
			return _world_to_grid_generic(_exterior_grid, EXTERIOR_GRID_MIN_X, EXTERIOR_GRID_MIN_Z, _exterior_cell_size(), pos)


func _zone_cell_to_world(zone: int, cell: Vector2i) -> Vector3:
	match zone:
		NavZone.GROUND:
			return _grid_to_world_generic(INDOOR_GRID_MIN_X, INDOOR_GRID_MIN_Z, _indoor_cell_size(), 0.04, cell)
		NavZone.CELLAR:
			return _grid_to_world_generic(CELLAR_GRID_MIN_X, CELLAR_GRID_MIN_Z, CELLAR_GRID_CELL, -3.16, cell)
		NavZone.ATTIC:
			return _grid_to_world_generic(ATTIC_GRID_MIN_X, ATTIC_GRID_MIN_Z, ATTIC_GRID_CELL, 5.06, cell)
		NavZone.BARN:
			return _grid_to_world_generic(BARN_GRID_MIN_X, BARN_GRID_MIN_Z, BARN_GRID_CELL, 2.34, cell)
		_:
			return _grid_to_world_generic(EXTERIOR_GRID_MIN_X, EXTERIOR_GRID_MIN_Z, _exterior_cell_size(), 0.04, cell)


func _find_nearest_walkable_zone_cell(zone: int, pos: Vector3, max_radius: int = 10) -> Vector2i:
	match zone:
		NavZone.GROUND:
			return _find_nearest_walkable_generic(_indoor_grid, INDOOR_GRID_MIN_X, INDOOR_GRID_MIN_Z, _indoor_cell_size(), pos, max_radius)
		NavZone.CELLAR:
			return _find_nearest_walkable_generic(_cellar_grid, CELLAR_GRID_MIN_X, CELLAR_GRID_MIN_Z, CELLAR_GRID_CELL, pos, max_radius)
		NavZone.ATTIC:
			return _find_nearest_walkable_generic(_attic_grid, ATTIC_GRID_MIN_X, ATTIC_GRID_MIN_Z, ATTIC_GRID_CELL, pos, max_radius)
		NavZone.BARN:
			return _find_nearest_walkable_generic(_barn_grid, BARN_GRID_MIN_X, BARN_GRID_MIN_Z, BARN_GRID_CELL, pos, max_radius)
		_:
			return _find_nearest_walkable_generic(_exterior_grid, EXTERIOR_GRID_MIN_X, EXTERIOR_GRID_MIN_Z, _exterior_cell_size(), pos, max_radius)


func _compute_cellar_lock_sig() -> String:
	var scene := _get_world_root()
	if scene == null:
		return ""
	var cellar := scene.get_node_or_null("BasementCellar")
	if cellar == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for d_name: String in ["CellDoor_1", "CellDoor_2", "CellDoor_3", "CellDoor_4", "SecretCellarDoor"]:
		var d := cellar.get_node_or_null(d_name)
		parts.append("1" if (d != null and bool(d.get("is_locked"))) else "0")
	return "".join(parts)


func _compute_exterior_lock_sig() -> String:
	var scene := _get_world_root()
	if scene == null:
		return ""
	var shack_leaf := scene.get_node_or_null("GarageBackShack/Shack_GrilleDoor/Shack_GrilleDoor_Leaf")
	var east_leaf := scene.get_node_or_null("GarageBackShack/Shack_EastDoor/Shack_EastDoor_Leaf")
	return "%s%s" % [
		"1" if (shack_leaf != null and bool(shack_leaf.get("is_locked"))) else "0",
		"1" if (east_leaf != null and bool(east_leaf.get("is_locked"))) else "0",
	]


func _compute_barn_lock_sig() -> String:
	var scene := _get_world_root()
	if scene == null:
		return ""
	var end_pen := scene.get_node_or_null("RaisedAnimalBarn/EndPen_Combined")
	if end_pen == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for ch in end_pen.get_children():
		if ch.has_method("open_for_enemy"):
			parts.append("1" if bool(ch.get("is_locked")) else "0")
	return "".join(parts)


func _ensure_zone_grid_baked(zone: int) -> void:
	match zone:
		NavZone.GROUND:
			_ensure_indoor_grid_baked()
		NavZone.CELLAR:
			_ensure_cellar_grid_baked()
		NavZone.ATTIC:
			_ensure_attic_grid_baked()
		NavZone.EXTERIOR:
			_ensure_exterior_grid_baked()
		NavZone.BARN:
			_ensure_barn_grid_baked()


func _ensure_all_nav_grids_baked() -> void:
	_ensure_indoor_grid_baked()
	_ensure_cellar_grid_baked()
	_ensure_attic_grid_baked()
	_ensure_exterior_grid_baked()
	_ensure_barn_grid_baked()


func _bake_indoor_columns(start_col: int, end_col: int) -> void:
	if _indoor_grid == null or not is_inside_tree():
		return
	var rows := _indoor_grid.region.size.y
	var space := get_world_3d().direct_space_state
	var player_rids := _collect_player_rids()
	var nav_ignore := _collect_nav_ignore_rids()
	var cyl := CylinderShape3D.new()
	cyl.radius = INDOOR_BAKE_RADIUS
	cyl.height = 1.35
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cyl
	shape_q.collision_mask = 1
	shape_q.exclude = nav_ignore
	var floor_q := PhysicsRayQueryParameters3D.new()
	floor_q.collision_mask = 1
	floor_q.exclude = player_rids

	for gx: int in range(start_col, end_col):
		for gz: int in range(rows):
			var cell := Vector2i(gx, gz)
			var world_pt := _grid_cell_to_world(cell)
			if not is_point_inside_house_xz(world_pt):
				_indoor_grid.set_point_solid(cell, true)
				continue
			# Block Attic Flight 1 ramp footprint so Pontianak approaches Attic stairs cleanly from East
			if world_pt.x >= 26.75 and world_pt.x <= 30.55 and world_pt.z >= 10.00 and world_pt.z <= 11.45:
				_indoor_grid.set_point_solid(cell, true)
				continue
			floor_q.from = Vector3(world_pt.x, 0.65, world_pt.z)
			floor_q.to = Vector3(world_pt.x, -0.35, world_pt.z)
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				_indoor_grid.set_point_solid(cell, true)
				continue
			var fy := (floor_hit["position"] as Vector3).y
			if fy < -0.15 or fy > 0.35:
				_indoor_grid.set_point_solid(cell, true)
				continue
			shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(world_pt.x, 0.92, world_pt.z))
			var hits := space.intersect_shape(shape_q, 1)
			if not hits.is_empty():
				_indoor_grid.set_point_solid(cell, true)
			else:
				_indoor_grid.set_point_solid(cell, false)
				_indoor_walkable_count += 1


func _ensure_indoor_grid_baked() -> void:
	if _indoor_grid_baked or not is_inside_tree():
		return
	if not _indoor_bake_in_progress or _indoor_grid == null:
		_indoor_walkable_count = 0
		_ensure_doors_cached()
		_indoor_grid = _make_grid(INDOOR_GRID_MIN_X, INDOOR_GRID_MAX_X, INDOOR_GRID_MIN_Z, INDOOR_GRID_MAX_Z, _indoor_cell_size())
		_indoor_bake_col = 0
		_indoor_bake_in_progress = true
	var cols := _indoor_grid.region.size.x
	if _indoor_bake_col < cols:
		_bake_indoor_columns(_indoor_bake_col, cols)
		_indoor_bake_col = cols
	_apply_wall_margin_weights(_indoor_grid, 2.2)
	_indoor_grid_baked = true
	_indoor_bake_in_progress = false


func _ensure_cellar_grid_baked() -> void:
	if not is_inside_tree():
		return
	var sig := _compute_cellar_lock_sig()
	if _cellar_grid_baked and sig == _cellar_lock_sig:
		return
	_cellar_grid_baked = true
	_cellar_lock_sig = sig
	_cellar_walkable_count = 0
	_ensure_doors_cached()

	_cellar_grid = _make_grid(CELLAR_GRID_MIN_X, CELLAR_GRID_MAX_X, CELLAR_GRID_MIN_Z, CELLAR_GRID_MAX_Z, CELLAR_GRID_CELL)
	var cols := _cellar_grid.region.size.x
	var rows := _cellar_grid.region.size.y
	var space := get_world_3d().direct_space_state
	var player_rids := _collect_player_rids()
	var nav_ignore := _collect_nav_ignore_rids()
	var cyl := CylinderShape3D.new()
	cyl.radius = CELLAR_BAKE_RADIUS
	cyl.height = 1.35
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cyl
	shape_q.collision_mask = 1
	shape_q.exclude = nav_ignore
	var floor_q := PhysicsRayQueryParameters3D.new()
	floor_q.collision_mask = 1
	floor_q.exclude = player_rids

	for gx: int in range(cols):
		for gz: int in range(rows):
			var cell := Vector2i(gx, gz)
			var wp := _grid_to_world_generic(CELLAR_GRID_MIN_X, CELLAR_GRID_MIN_Z, CELLAR_GRID_CELL, -3.16, cell)
			# Strictly exclude UndergroundTunnel crawling vent pit (with X padding so turns stay outside X=3.60)
			# while keeping North (Z=12.79..13.45) & South (Z=14.95..15.61) corridor strips walkable
			if wp.x >= 3.30 and wp.x <= 7.30 and wp.z >= 13.42 and wp.z <= 14.98:
				_cellar_grid.set_point_solid(cell, true)
				continue
			# Exclude cellar stair ramp east of X=9.55
			if wp.x >= 9.55:
				_cellar_grid.set_point_solid(cell, true)
				continue
			floor_q.from = Vector3(wp.x, -2.55, wp.z)
			floor_q.to = Vector3(wp.x, -3.55, wp.z)
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				_cellar_grid.set_point_solid(cell, true)
				continue
			var fy := (floor_hit["position"] as Vector3).y
			if fy < -3.35 or fy > -3.00:
				_cellar_grid.set_point_solid(cell, true)
				continue
			shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(wp.x, -2.28, wp.z))
			if not space.intersect_shape(shape_q, 1).is_empty():
				_cellar_grid.set_point_solid(cell, true)
			else:
				_cellar_grid.set_point_solid(cell, false)
				_cellar_walkable_count += 1

	_apply_wall_margin_weights(_cellar_grid, 2.4)


func _ensure_attic_grid_baked() -> void:
	if _attic_grid_baked or not is_inside_tree():
		return
	_attic_grid_baked = true
	_attic_walkable_count = 0
	_ensure_doors_cached()

	_attic_grid = _make_grid(ATTIC_GRID_MIN_X, ATTIC_GRID_MAX_X, ATTIC_GRID_MIN_Z, ATTIC_GRID_MAX_Z, ATTIC_GRID_CELL)
	var cols := _attic_grid.region.size.x
	var rows := _attic_grid.region.size.y
	var space := get_world_3d().direct_space_state
	var player_rids := _collect_player_rids()
	var nav_ignore := _collect_nav_ignore_rids()
	var cyl := CylinderShape3D.new()
	cyl.radius = ATTIC_BAKE_RADIUS
	cyl.height = 1.35
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cyl
	shape_q.collision_mask = 1
	shape_q.exclude = nav_ignore
	var floor_q := PhysicsRayQueryParameters3D.new()
	floor_q.collision_mask = 1
	floor_q.exclude = player_rids

	for gx: int in range(cols):
		for gz: int in range(rows):
			var cell := Vector2i(gx, gz)
			var wp := _grid_to_world_generic(ATTIC_GRID_MIN_X, ATTIC_GRID_MIN_Z, ATTIC_GRID_CELL, 5.06, cell)
			# Block open stairwell shaft & AtticEscapeHatch
			if wp.x >= 22.00 and wp.x <= 27.65 and wp.z >= 10.00 and wp.z <= 11.45:
				_attic_grid.set_point_solid(cell, true)
				continue
			if wp.x >= 7.35 and wp.x <= 8.85 and wp.z >= 9.35 and wp.z <= 10.85:
				_attic_grid.set_point_solid(cell, true)
				continue
			floor_q.from = Vector3(wp.x, 5.65, wp.z)
			floor_q.to = Vector3(wp.x, 4.65, wp.z)
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				_attic_grid.set_point_solid(cell, true)
				continue
			var fy := (floor_hit["position"] as Vector3).y
			if fy < 4.85 or fy > 5.20:
				_attic_grid.set_point_solid(cell, true)
				continue
			shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(wp.x, 5.94, wp.z))
			if not space.intersect_shape(shape_q, 1).is_empty():
				_attic_grid.set_point_solid(cell, true)
			else:
				_attic_grid.set_point_solid(cell, false)
				_attic_walkable_count += 1

	_apply_wall_margin_weights(_attic_grid, 2.0)


func _bake_exterior_columns(start_col: int, end_col: int) -> void:
	if _exterior_grid == null or not is_inside_tree():
		return
	var rows := _exterior_grid.region.size.y
	var space := get_world_3d().direct_space_state
	var player_rids := _collect_player_rids()
	var nav_ignore := _collect_nav_ignore_rids()
	var cyl := CylinderShape3D.new()
	cyl.radius = EXTERIOR_BAKE_RADIUS
	cyl.height = 1.35
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cyl
	shape_q.collision_mask = 1
	shape_q.exclude = nav_ignore
	var floor_q := PhysicsRayQueryParameters3D.new()
	floor_q.collision_mask = 1
	floor_q.exclude = player_rids

	for gx: int in range(start_col, end_col):
		for gz: int in range(rows):
			var cell := Vector2i(gx, gz)
			var wp := _grid_to_world_generic(EXTERIOR_GRID_MIN_X, EXTERIOR_GRID_MIN_Z, _exterior_cell_size(), 0.04, cell)
			if is_point_inside_house_xz(wp):
				_exterior_grid.set_point_solid(cell, true)
				continue
			# Block Shack crawling vent pit (with safety margin) & Raised Barn ramp footprint
			if wp.x >= 40.55 and wp.x <= 43.90 and wp.z >= -2.05 and wp.z <= -0.15:
				_exterior_grid.set_point_solid(cell, true)
				continue
			if wp.x >= 34.35 and wp.x <= 38.55 and wp.z >= 28.65 and wp.z <= 30.45:
				_exterior_grid.set_point_solid(cell, true)
				continue
			floor_q.from = Vector3(wp.x, 0.70, wp.z)
			floor_q.to = Vector3(wp.x, -0.35, wp.z)
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				_exterior_grid.set_point_solid(cell, true)
				continue
			var fy := (floor_hit["position"] as Vector3).y
			if fy < -0.15 or fy > 0.40:
				_exterior_grid.set_point_solid(cell, true)
				continue
			shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(wp.x, 0.92, wp.z))
			if not space.intersect_shape(shape_q, 1).is_empty():
				_exterior_grid.set_point_solid(cell, true)
			else:
				_exterior_grid.set_point_solid(cell, false)
				_exterior_walkable_count += 1


func _ensure_exterior_grid_baked() -> void:
	if not is_inside_tree():
		return
	var sig := _compute_exterior_lock_sig()
	if _exterior_grid_baked and sig == _exterior_lock_sig:
		return
	if not _exterior_bake_in_progress or sig != _exterior_lock_sig or _exterior_grid == null:
		_exterior_lock_sig = sig
		_exterior_walkable_count = 0
		_ensure_doors_cached()
		_exterior_grid = _make_grid(EXTERIOR_GRID_MIN_X, EXTERIOR_GRID_MAX_X, EXTERIOR_GRID_MIN_Z, EXTERIOR_GRID_MAX_Z, _exterior_cell_size())
		_exterior_bake_col = 0
		_exterior_bake_in_progress = true
	var cols := _exterior_grid.region.size.x
	if _exterior_bake_col < cols:
		_bake_exterior_columns(_exterior_bake_col, cols)
		_exterior_bake_col = cols
	_apply_wall_margin_weights(_exterior_grid, 1.8)
	_exterior_grid_baked = true
	_exterior_bake_in_progress = false


func _ensure_barn_grid_baked() -> void:
	if not is_inside_tree():
		return
	var sig := _compute_barn_lock_sig()
	if _barn_grid_baked and sig == _barn_lock_sig:
		return
	_barn_grid_baked = true
	_barn_lock_sig = sig
	_barn_walkable_count = 0
	_ensure_doors_cached()

	_barn_grid = _make_grid(BARN_GRID_MIN_X, BARN_GRID_MAX_X, BARN_GRID_MIN_Z, BARN_GRID_MAX_Z, BARN_GRID_CELL)
	var cols := _barn_grid.region.size.x
	var rows := _barn_grid.region.size.y
	var space := get_world_3d().direct_space_state
	var player_rids := _collect_player_rids()
	var nav_ignore := _collect_nav_ignore_rids()
	var cyl := CylinderShape3D.new()
	cyl.radius = BARN_BAKE_RADIUS
	cyl.height = 1.35
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cyl
	shape_q.collision_mask = 1
	shape_q.exclude = nav_ignore
	var floor_q := PhysicsRayQueryParameters3D.new()
	floor_q.collision_mask = 1
	floor_q.exclude = player_rids

	for gx: int in range(cols):
		for gz: int in range(rows):
			var cell := Vector2i(gx, gz)
			var wp := _grid_to_world_generic(BARN_GRID_MIN_X, BARN_GRID_MIN_Z, BARN_GRID_CELL, 2.34, cell)
			floor_q.from = Vector3(wp.x, 2.95, wp.z)
			floor_q.to = Vector3(wp.x, 1.95, wp.z)
			var floor_hit := space.intersect_ray(floor_q)
			if floor_hit.is_empty():
				_barn_grid.set_point_solid(cell, true)
				continue
			var fy := (floor_hit["position"] as Vector3).y
			if fy < 2.15 or fy > 2.45:
				_barn_grid.set_point_solid(cell, true)
				continue
			shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(wp.x, 3.22, wp.z))
			if not space.intersect_shape(shape_q, 1).is_empty():
				_barn_grid.set_point_solid(cell, true)
			else:
				_barn_grid.set_point_solid(cell, false)
				_barn_walkable_count += 1

	_apply_wall_margin_weights(_barn_grid, 1.6)


func _is_at_stair_mouth(approach_pt: Vector3) -> bool:
	return Vector2(global_position.x - approach_pt.x, global_position.z - approach_pt.z).length() <= 0.65 and absf(global_position.z - approach_pt.z) <= 0.35


func _begin_stair_crossing(stair_name: String, wps: Array[Vector3], target_zone: int) -> Vector3:
	_crossing_stair_name = stair_name
	_crossing_stair_waypoints = wps.duplicate()
	_crossing_stair_idx = 0
	_crossing_stair_target_zone = target_zone
	_nav_path.clear()
	_nav_zone_cached = -1
	return _crossing_stair_waypoints[0]


func _clamp_goal_outside_vent(goal: Vector3) -> Vector3:
	if not is_point_in_crawling_vent(goal):
		return goal
	var safe_zone := NavZone.CELLAR if goal.x < 25.0 else NavZone.EXTERIOR
	_ensure_zone_grid_baked(safe_zone)
	var sc := _find_nearest_walkable_zone_cell(safe_zone, goal, 12)
	if sc.x >= 0:
		return _zone_cell_to_world(safe_zone, sc)
	return Vector3(2.8, -3.16, 14.1) if safe_zone == NavZone.CELLAR else Vector3(42.6, 0.04, -4.5)


func _compute_nav_target(goal: Vector3, _self_inside: bool, open_portals: Array[Dictionary], _delta: float) -> Vector3:
	goal = _clamp_goal_outside_vent(goal)

	# 1. Continue committed stairway crossing in 3D until reaching the destination floor
	if not _crossing_stair_name.is_empty():
		while _crossing_stair_idx < _crossing_stair_waypoints.size():
			var wp := _crossing_stair_waypoints[_crossing_stair_idx]
			if global_position.distance_to(wp) <= 0.50:
				_crossing_stair_idx += 1
			else:
				return wp
		_crossing_stair_name = ""
		_crossing_stair_waypoints.clear()
		_crossing_stair_idx = 0
		_crossing_stair_target_zone = -1
		_nav_path.clear()
		_nav_zone_cached = -1

	var cur_zone := get_nav_zone(global_position)
	var goal_zone := get_nav_zone(goal)
	var effective_goal := goal
	var effective_zone := goal_zone

	# 2. Continue committed exterior portal crossing straight through the doorway threshold
	if not _crossing_portal_name.is_empty():
		var portal_still_open := false
		for p_info: Dictionary in open_portals:
			if str(p_info["name"]) == _crossing_portal_name:
				portal_still_open = true
				break
		var exit_zone := get_nav_zone(_crossing_portal_exit)
		var want_inside := (goal_zone == NavZone.GROUND or goal_zone == NavZone.CELLAR or goal_zone == NavZone.ATTIC)
		var exit_inside := (exit_zone == NavZone.GROUND)
		if portal_still_open and want_inside == exit_inside and Vector2(global_position.x - _crossing_portal_exit.x, global_position.z - _crossing_portal_exit.z).length() > 0.85:
			_nav_path.clear()
			return _crossing_portal_exit
		_crossing_portal_name = ""

	# 3. Cross-zone routing tree: BARN <-> EXTERIOR <-> GROUND <-> {CELLAR, ATTIC}
	if cur_zone != goal_zone:
		if cur_zone == NavZone.BARN:
			if _is_at_stair_mouth(STAIR_BARN_TOP):
				return _begin_stair_crossing("Stair_Barn", STAIR_BARN_DOWN_WPS, NavZone.EXTERIOR)
			effective_goal = STAIR_BARN_TOP
			effective_zone = NavZone.BARN
		elif cur_zone == NavZone.CELLAR:
			if _is_at_stair_mouth(STAIR_CELLAR_BOT):
				return _begin_stair_crossing("Stair_Cellar", STAIR_CELLAR_UP_WPS, NavZone.GROUND)
			effective_goal = STAIR_CELLAR_BOT
			effective_zone = NavZone.CELLAR
		elif cur_zone == NavZone.ATTIC:
			if _is_at_stair_mouth(STAIR_ATTIC_TOP):
				return _begin_stair_crossing("Stair_Attic", STAIR_ATTIC_DOWN_WPS, NavZone.GROUND)
			effective_goal = STAIR_ATTIC_TOP
			effective_zone = NavZone.ATTIC
		elif cur_zone == NavZone.EXTERIOR:
			if goal_zone == NavZone.BARN:
				if _is_at_stair_mouth(STAIR_BARN_BOT):
					return _begin_stair_crossing("Stair_Barn", STAIR_BARN_UP_WPS, NavZone.BARN)
				effective_goal = STAIR_BARN_BOT
				effective_zone = NavZone.EXTERIOR
			else:
				# Route Exterior -> Ground via unlocked exterior portal
				if open_portals.is_empty():
					var best_out := EXTERIOR_PORTALS[0]["outside"] as Vector3
					var best_d := INF
					for p_info: Dictionary in EXTERIOR_PORTALS:
						var pt := p_info["outside"] as Vector3
						var d := pt.distance_to(goal)
						if d < best_d:
							best_d = d
							best_out = pt
					effective_goal = best_out
					effective_zone = NavZone.EXTERIOR
				else:
					var chosen := open_portals[0]
					var min_cost := INF
					for p_info: Dictionary in open_portals:
						var entry_pt := p_info["outside"] as Vector3
						var exit_pt := p_info["inside"] as Vector3
						var cost := global_position.distance_to(entry_pt) + exit_pt.distance_to(goal)
						if cost < min_cost:
							min_cost = cost
							chosen = p_info
					var wp_entry := chosen["outside"] as Vector3
					var wp_exit := chosen["inside"] as Vector3
					if Vector2(global_position.x - wp_entry.x, global_position.z - wp_entry.z).length() <= 1.15 or _is_aligned_in_portal_corridor(global_position, wp_entry, wp_exit):
						_crossing_portal_name = str(chosen["name"])
						_crossing_portal_exit = Vector3(wp_exit.x, 0.04, wp_exit.z)
						_nav_path.clear()
						return _crossing_portal_exit
					effective_goal = wp_entry
					effective_zone = NavZone.EXTERIOR
		elif cur_zone == NavZone.GROUND:
			if goal_zone == NavZone.CELLAR:
				if _is_at_stair_mouth(STAIR_CELLAR_TOP):
					return _begin_stair_crossing("Stair_Cellar", STAIR_CELLAR_DOWN_WPS, NavZone.CELLAR)
				effective_goal = STAIR_CELLAR_TOP
				effective_zone = NavZone.GROUND
			elif goal_zone == NavZone.ATTIC:
				if _is_at_stair_mouth(STAIR_ATTIC_BOT):
					return _begin_stair_crossing("Stair_Attic", STAIR_ATTIC_UP_WPS, NavZone.ATTIC)
				effective_goal = STAIR_ATTIC_BOT
				effective_zone = NavZone.GROUND
			else:
				# Route Ground -> Exterior/Barn via unlocked exterior portal
				if open_portals.is_empty():
					var best_in := EXTERIOR_PORTALS[0]["inside"] as Vector3
					var best_d := INF
					for p_info: Dictionary in EXTERIOR_PORTALS:
						var pt := p_info["inside"] as Vector3
						var d := pt.distance_to(goal)
						if d < best_d:
							best_d = d
							best_in = pt
					effective_goal = best_in
					effective_zone = NavZone.GROUND
				else:
					var chosen := open_portals[0]
					var min_cost := INF
					for p_info: Dictionary in open_portals:
						var entry_pt := p_info["inside"] as Vector3
						var exit_pt := p_info["outside"] as Vector3
						var cost := global_position.distance_to(entry_pt) + exit_pt.distance_to(goal)
						if cost < min_cost:
							min_cost = cost
							chosen = p_info
					var wp_entry := chosen["inside"] as Vector3
					var wp_exit := chosen["outside"] as Vector3
					if Vector2(global_position.x - wp_entry.x, global_position.z - wp_entry.z).length() <= 1.15 or _is_aligned_in_portal_corridor(global_position, wp_entry, wp_exit):
						_crossing_portal_name = str(chosen["name"])
						_crossing_portal_exit = Vector3(wp_exit.x, 0.04, wp_exit.z)
						_nav_path.clear()
						return _crossing_portal_exit
					effective_goal = wp_entry
					effective_zone = NavZone.GROUND

	# 4. Direct segment inside same zone if unobstructed & clear of crawling vents
	var is_mobile_nav := OS.has_feature("mobile")
	var flat_goal_d := Vector2(global_position.x - effective_goal.x, global_position.z - effective_goal.z).length()
	var try_direct := (cur_zone == effective_zone) and ((_nav_string_pull_timer <= 0.0) if is_mobile_nav else (_nav_path.is_empty() or flat_goal_d <= 6.5 or _nav_string_pull_timer <= 0.0))
	if try_direct:
		if is_mobile_nav:
			_nav_string_pull_timer = 0.16
		if _has_clear_walk_segment(global_position, effective_goal):
			_nav_path.clear()
			return effective_goal

	# 5. Zone-local physics AStarGrid2D pathfinding
	_ensure_zone_grid_baked(cur_zone)
	var zone_grid := _get_zone_grid(cur_zone)
	if zone_grid != null:
		var is_mobile := is_mobile_nav
		var repath_interval := 0.45 if is_mobile else 0.28
		var far_cooldown := 0.30 if is_mobile else 0.12
		var far_dist := 2.5 if is_mobile else 1.0
		var zone_changed := (_nav_zone_cached != cur_zone) or (not _nav_using_indoor)
		var goal_moved_far := (_nav_far_repath_timer <= 0.0) and (_nav_last_goal.distance_to(effective_goal) > far_dist)
		var goal_drifted := (_nav_repath_timer <= 0.0) and (_nav_path.is_empty() or _nav_last_goal.distance_to(effective_goal) > 0.85 or _nav_path_idx >= _nav_path.size())
		var need_grid_repath := zone_changed or goal_moved_far or goal_drifted
		if need_grid_repath:
			_nav_using_indoor = true
			_nav_zone_cached = cur_zone
			var start_cell := _find_nearest_walkable_zone_cell(cur_zone, global_position)
			var end_cell := _find_nearest_walkable_zone_cell(cur_zone, effective_goal)
			_nav_path = PackedVector3Array()
			if start_cell.x >= 0 and end_cell.x >= 0:
				var cell_path: PackedVector2Array = zone_grid.get_point_path(start_cell, end_cell)
				var path_y := _zone_cell_to_world(cur_zone, start_cell).y
				for pt2: Vector2 in cell_path:
					_nav_path.append(Vector3(pt2.x, path_y, pt2.y))
			_nav_path_idx = 0
			_nav_far_repath_timer = far_cooldown
			if _nav_path.is_empty():
				_nav_repath_timer = 0.65 if is_mobile else 0.30
			else:
				_nav_repath_timer = repath_interval
			_nav_last_goal = effective_goal
			var init_skip_r := 0.22 if cur_zone == NavZone.CELLAR else (0.30 if cur_zone == NavZone.GROUND else 0.42)
			while _nav_path_idx < _nav_path.size():
				var cur_pt := _nav_path[_nav_path_idx]
				var flat_cur := Vector2(cur_pt.x - global_position.x, cur_pt.z - global_position.z)
				if flat_cur.length() < init_skip_r:
					_nav_path_idx += 1
					continue
				if _nav_path_idx + 1 < _nav_path.size():
					var nxt_pt := _nav_path[_nav_path_idx + 1]
					var to_next := Vector2(nxt_pt.x - cur_pt.x, nxt_pt.z - cur_pt.z)
					if to_next.dot(flat_cur) < 0.0:
						_nav_path_idx += 1
						continue
				break

		var wp_reach_r := 0.26 if cur_zone == NavZone.CELLAR else (0.36 if cur_zone == NavZone.GROUND else 0.48)
		while _nav_path_idx < _nav_path.size():
			var pt := _nav_path[_nav_path_idx]
			if Vector2(global_position.x - pt.x, global_position.z - pt.z).length() < wp_reach_r:
				_nav_path_idx += 1
			else:
				break

		# Throttled string-pulling lookahead to cut per-frame raycasts on mobile
		if need_grid_repath or _nav_string_pull_timer <= 0.0:
			_nav_string_pull_timer = 0.16 if is_mobile else 0.08
			var max_look := mini(_nav_path_idx + (4 if is_mobile else 6), _nav_path.size() - 1)
			for look_i: int in range(max_look, _nav_path_idx, -1):
				if _has_clear_walk_segment(global_position, _nav_path[look_i]):
					_nav_path_idx = look_i
					break

		if _nav_path_idx < _nav_path.size():
			return _nav_path[_nav_path_idx]

	return effective_goal


func _find_best_graph_node(pos: Vector3, inside_side: bool) -> int:
	if _astar == null:
		return -1
	var min_id := 20 if inside_side else 0
	var max_id := 35 if inside_side else 18
	var best_clear_id := -1
	var best_clear_d := INF
	var best_any_id := -1
	var best_any_d := INF
	for pid: int in _astar.get_point_ids():
		if pid < min_id or pid > max_id:
			continue
		var p_pos := _astar.get_point_position(pid)
		var d := Vector2(pos.x - p_pos.x, pos.z - p_pos.z).length()
		if d < best_any_d:
			best_any_d = d
			best_any_id = pid
		if d < best_clear_d and _has_clear_walk_segment(pos, p_pos):
			best_clear_d = d
			best_clear_id = pid
	return best_clear_id if best_clear_id >= 0 else best_any_id


func _collect_player_rids() -> Array[RID]:
	var ex: Array[RID] = [get_rid()]
	if not is_inside_tree():
		return ex
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is CollisionObject3D:
			ex.append((p as CollisionObject3D).get_rid())
	return ex


func _has_clear_walk_segment(from_pos: Vector3, to_pos: Vector3) -> bool:
	if not is_inside_tree():
		return false
	if absf(from_pos.y - to_pos.y) > 0.8:
		return false
	for t: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		if _is_near_crawling_vent(from_pos.lerp(to_pos, t)):
			return false
	var flat_dist := Vector2(from_pos.x - to_pos.x, from_pos.z - to_pos.z).length()
	if flat_dist < 0.2:
		return true
	var space := get_world_3d().direct_space_state
	var ex := _get_nav_ignore_rids()
	var dir_x := (to_pos.x - from_pos.x) / flat_dist
	var dir_z := (to_pos.z - from_pos.z) / flat_dist
	var side_unit := Vector3(-dir_z, 0.0, dir_x)
	# 5-ray fan spaced ~0.13m apart catches thin iron cell bars (0.30m spacing) and wire frames
	var offsets: Array[Vector3] = [
		Vector3.ZERO,
		side_unit * 0.13,
		-side_unit * 0.13,
		side_unit * 0.26,
		-side_unit * 0.26,
	]
	for y_off: float in [0.48, 0.95]:
		var y_from := from_pos.y + y_off
		var y_to := to_pos.y + y_off
		for off: Vector3 in offsets:
			var p_from := Vector3(from_pos.x + off.x, y_from, from_pos.z + off.z)
			var p_to := Vector3(to_pos.x + off.x, y_to, to_pos.z + off.z)
			if not space.intersect_ray(_get_reusable_ray_q(p_from, p_to, ex)).is_empty():
				return false
	return true


func _steer_around_obstacles(desired_dir: Vector3, delta: float = 0.016) -> Vector3:
	if not is_inside_tree():
		return desired_dir
	_steer_bias_timer = maxf(0.0, _steer_bias_timer - delta)
	var space := get_world_3d().direct_space_state
	var ex := _get_nav_ignore_rids()
	var center_len := 0.72
	var side_len := 0.56
	var side_unit := Vector3(-desired_dir.z, 0.0, desired_dir.x)
	var side_offsets: Array[Vector3] = [
		side_unit * 0.12, -side_unit * 0.12,
		side_unit * 0.22, -side_unit * 0.22,
	]

	var steer_heights: Array[float] = [0.85]
	if not OS.has_feature("mobile"):
		steer_heights = [0.48, 0.95]
	var blocked := false
	if is_point_in_crawling_vent(global_position + desired_dir * 0.45):
		blocked = true
	if not blocked:
		for y_off: float in steer_heights:
			var oy := global_position.y + y_off
			var origin := Vector3(global_position.x, oy, global_position.z)
			if not space.intersect_ray(_get_reusable_ray_q(origin, origin + desired_dir * center_len, ex)).is_empty():
				blocked = true
				break
			for off: Vector3 in side_offsets:
				if not space.intersect_ray(_get_reusable_ray_q(origin + off, origin + off + desired_dir * side_len, ex)).is_empty():
					blocked = true
					break
			if blocked:
				break

	var chosen := desired_dir
	if blocked:
		var s := _steer_bias_side
		var angles: Array[float] = [24.0 * s, 48.0 * s, 72.0 * s, 96.0 * s, -24.0 * s, -48.0 * s, -72.0 * s, -96.0 * s]
		for deg: float in angles:
			var cand := desired_dir.rotated(Vector3.UP, deg_to_rad(deg)).normalized()
			if is_point_in_crawling_vent(global_position + cand * 0.45):
				continue
			var cand_clear := true
			for y_off: float in steer_heights:
				var origin := Vector3(global_position.x, global_position.y + y_off, global_position.z)
				if not space.intersect_ray(_get_reusable_ray_q(origin, origin + cand * center_len, ex)).is_empty():
					cand_clear = false
					break
			if cand_clear:
				chosen = cand
				_steer_bias_side = 1.0 if deg >= 0.0 else -1.0
				_steer_bias_timer = 0.45
				break

	if _smooth_move_dir.length_squared() < 0.001:
		_smooth_move_dir = chosen
	else:
		_smooth_move_dir = _smooth_move_dir.lerp(chosen, clampf(delta * 11.0, 0.0, 1.0)).normalized()
	if is_point_in_crawling_vent(global_position + _smooth_move_dir * 0.28):
		_smooth_move_dir = chosen
	return _smooth_move_dir


func _clamp_velocity_out_of_vent(vel: Vector3, dt: float) -> Vector3:
	var probe_dt := maxf(dt, 0.08)
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length_squared() <= 0.0001:
		return vel
	var look := flat * probe_dt + flat.normalized() * 0.08
	if not is_point_in_crawling_vent(global_position + look):
		return vel
	var out := vel
	var test_x := global_position + Vector3(vel.x * probe_dt + signf(vel.x) * 0.08, 0.0, 0.0)
	var test_z := global_position + Vector3(0.0, 0.0, vel.z * probe_dt + signf(vel.z) * 0.08)
	if is_point_in_crawling_vent(test_x):
		out.x = 0.0
	if is_point_in_crawling_vent(test_z):
		out.z = 0.0
	var out_flat := Vector3(out.x, 0.0, out.z)
	if out_flat.length_squared() > 0.0001:
		var out_look := out_flat * probe_dt + out_flat.normalized() * 0.08
		if is_point_in_crawling_vent(global_position + out_look):
			out.x = 0.0
			out.z = 0.0
	return out


func _enforce_outside_crawling_vent(pre_pos: Vector3) -> void:
	if not is_point_in_crawling_vent(global_position):
		return
	if not is_point_in_crawling_vent(pre_pos):
		global_position.x = pre_pos.x
		global_position.z = pre_pos.z
		return
	var z := NavZone.CELLAR if global_position.x < 25.0 else NavZone.EXTERIOR
	_ensure_zone_grid_baked(z)
	var sc := _find_nearest_walkable_zone_cell(z, global_position, 12)
	if sc.x >= 0:
		var wp := _zone_cell_to_world(z, sc)
		global_position.x = wp.x
		global_position.z = wp.z


func step_nav_chase_sim(goal_pos: Vector3, dt: float) -> void:
	_nav_repath_timer = maxf(0.0, _nav_repath_timer - dt)
	_nav_string_pull_timer = maxf(0.0, _nav_string_pull_timer - dt)
	_frame_nav_ignore_rids = _collect_nav_ignore_rids()
	_frame_nav_rids_valid = true
	var cur_zone := get_nav_zone(global_position)
	_ensure_zone_grid_baked(cur_zone)
	var self_inside := is_point_inside_house(global_position)
	var open_portals := get_open_exterior_portals()
	_sync_portal_edges(open_portals)
	_push_open_nearby_doors()
	var move_target := _compute_nav_target(goal_pos, self_inside, open_portals, dt)
	var on_stair := not _crossing_stair_name.is_empty()
	var to_target := move_target - global_position
	if on_stair:
		if to_target.length_squared() > 0.001:
			var dir3 := to_target.normalized()
			if Vector2(dir3.x, dir3.z).length_squared() > 0.001:
				var target_yaw := atan2(-dir3.x, -dir3.z)
				rotation.y = lerp_angle(rotation.y, target_yaw, dt * 9.0)
			velocity = dir3 * CHASE_SPEED
		else:
			velocity = Vector3.ZERO
		_smooth_move_dir = Vector3.ZERO
	else:
		to_target.y = 0.0
		if to_target.length_squared() > 0.001:
			var dir := _steer_around_obstacles(to_target.normalized(), dt)
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, dt * 9.0)
			velocity = dir * CHASE_SPEED
		else:
			_smooth_move_dir = Vector3.ZERO
			velocity = Vector3.ZERO
		var floor_y := _sample_floor_height(global_position)
		velocity.y = clampf(((floor_y + 0.04) - global_position.y) * 8.0, -3.5, 3.5)
		velocity = _clamp_velocity_out_of_vent(velocity, dt)
	var pre_slide_pos := global_position
	move_and_slide()
	_frame_nav_rids_valid = false
	if not on_stair:
		_enforce_outside_crawling_vent(pre_slide_pos)
	if global_position.distance_to(_stuck_anchor) >= 0.35:
		_stuck_anchor = global_position
		_stuck_timer = 0.0
	else:
		_stuck_timer += dt
		if _stuck_timer >= 1.4:
			_nav_repath_timer = 0.0
			_nav_path.clear()
			_stuck_sidestep_dir = -_stuck_sidestep_dir
			_push_open_nearby_doors()
		if _stuck_timer >= 3.5:
			_relocate_if_stuck(self_inside)


func _relocate_if_stuck(self_inside: bool) -> void:
	relocate_count += 1
	_stuck_timer = 0.0
	_nav_path.clear()
	_nav_repath_timer = 0.0
	_crossing_portal_name = ""
	_crossing_portal_exit = Vector3.ZERO
	_crossing_stair_name = ""
	_crossing_stair_waypoints.clear()
	_crossing_stair_idx = 0
	_crossing_stair_target_zone = -1
	_nav_zone_cached = -1
	if not is_chasing and not _has_investigate_pos:
		var pool := _get_active_patrol_pool(self_inside, get_open_exterior_portals())
		if not pool.is_empty():
			_waypoint_idx = (_waypoint_idx + 1) % pool.size()
	var z := get_nav_zone(global_position)
	_ensure_zone_grid_baked(z)
	var safe_cell := _find_nearest_walkable_zone_cell(z, global_position, 10)
	if safe_cell.x >= 0:
		global_position = _zone_cell_to_world(z, safe_cell)
	else:
		var safe_id := _find_best_graph_node(global_position, self_inside)
		if safe_id >= 0 and _astar != null:
			global_position = _astar.get_point_position(safe_id)
	_stuck_anchor = global_position


func _is_in_fov_point(world_pt: Vector3, min_dot: float = FOV_COS_HALF_ANGLE) -> bool:
	var to_target := world_pt - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.0001:
		return true
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return true
	return forward.normalized().dot(to_target.normalized()) >= min_dot


func _is_in_fov(target: Node3D, min_dot: float = FOV_COS_HALF_ANGLE) -> bool:
	return _is_in_fov_point(target.global_position, min_dot)


func _has_line_of_sight_to_point(world_pt: Vector3) -> bool:
	if not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	var ex := _collect_player_rids()
	var from := global_position + Vector3(0.0, 1.50, 0.0)
	var to := world_pt + Vector3(0.0, 1.15, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.exclude = ex
	return space.intersect_ray(query).is_empty()


func _has_line_of_sight(target: Node3D) -> bool:
	if not is_inside_tree() or target == null or not is_instance_valid(target):
		return false
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	if target is CollisionObject3D:
		ex.append((target as CollisionObject3D).get_rid())
	var from := global_position + Vector3(0.0, 1.50, 0.0)
	var tgt_heights: Array[float] = [1.52, 1.12]
	if (target.get("hide_mode") != null and int(target.get("hide_mode")) == 3) or (target.get("crouching") != null and bool(target.get("crouching"))):
		tgt_heights.append(0.26)
	for tgt_y: float in tgt_heights:
		var to := target.global_position + Vector3(0.0, tgt_y, 0.0)
		var query := PhysicsRayQueryParameters3D.create(from, to, 1)
		query.exclude = ex
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.get("collider") == target:
			return true
	return false


func _set_chasing(chasing: bool) -> void:
	if is_chasing == chasing:
		return
	is_chasing = chasing
	if chasing:
		_telegraph_timer = SPOT_TELEGRAPH_TIME
		_chase_elapsed = 0.0
		_los_ramp_timer = 0.0
	else:
		_los_ramp_timer = 0.0
	if audio_player:
		var target_stream := sfx_chase if chasing else sfx_hum
		if audio_player.stream != target_stream:
			audio_player.stream = target_stream
			if target_stream is AudioStreamWAV:
				target_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			audio_player.volume_db = -3.0 if chasing else -10.0
			audio_player.play()


func _update_visual_transition(delta: float) -> void:
	var target_blend := 1.0 if is_chasing else 0.0
	_blood_blend = move_toward(_blood_blend, target_blend, delta * 2.2)

	for mat in _dress_mats:
		mat.set_shader_parameter("blood_blend", _blood_blend)
		mat.set_shader_parameter("sway_strength", lerpf(0.028, 0.052, _blood_blend))
		mat.set_shader_parameter("sway_speed", lerpf(1.8, 3.4, _blood_blend))
		mat.set_shader_parameter("stream_back", lerpf(0.02, 0.18, _blood_blend))

	if _hair_root:
		# Stream long back hair smoothly behind torso during chase so it never clips through the body
		_hair_root.rotation.x = lerpf(deg_to_rad(10.0), deg_to_rad(22.0), _blood_blend)

	if _static_dress_mat:
		_static_dress_mat.set_shader_parameter("blood_blend", _blood_blend)

	if _eye_mat:
		_eye_mat.emission_enabled = true
		_eye_mat.emission = Color(0.45, 0.48, 0.52).lerp(Color(0.38, 0.04, 0.03), _blood_blend)
		_eye_mat.emission_energy_multiplier = lerpf(0.12, 0.55, _blood_blend)

	if visual_root:
		var hover_amp := 0.11 if is_chasing else 0.075
		var hover_spd := 3.2 if is_chasing else 1.7
		visual_root.position.y = 0.22 + sin(_hover_time * hover_spd) * hover_amp
		# Slight forward flight tilt when chasing
		var target_lean := deg_to_rad(-14.0) if is_chasing else 0.0
		visual_root.rotation.x = lerpf(visual_root.rotation.x, target_lean, clampf(delta * 5.0, 0.0, 1.0))

	# Skeletal arm articulation: limp crooked hang clearly outside gown in roam, reaching claws forward (-Z) in chase
	var reach_u := _blood_blend
	for i in range(_arm_pivots.size()):
		var ap := _arm_pivots[i]
		if not is_instance_valid(ap):
			continue
		var side := -1.0 if i == 0 else 1.0
		var sway := sin(_hover_time * (6.2 if is_chasing else 1.6) + side * 0.9) * (0.065 if is_chasing else 0.03)
		var target_x := lerpf(deg_to_rad(10.0), deg_to_rad(68.0), reach_u) + sway
		var target_z := side * lerpf(deg_to_rad(13.0), deg_to_rad(8.0), reach_u)
		ap.rotation.x = lerpf(ap.rotation.x, target_x, clampf(delta * 6.0, 0.0, 1.0))
		ap.rotation.z = lerpf(ap.rotation.z, target_z, clampf(delta * 6.0, 0.0, 1.0))
	for i in range(_forearm_pivots.size()):
		var fp := _forearm_pivots[i]
		if not is_instance_valid(fp):
			continue
		var side := -1.0 if i == 0 else 1.0
		var claw_tremor := sin(_hover_time * (18.0 if is_chasing else 2.2) + side * 1.4) * (0.08 if is_chasing else 0.025)
		var target_fx := lerpf(deg_to_rad(18.0), deg_to_rad(24.0), reach_u) + claw_tremor
		fp.rotation.x = lerpf(fp.rotation.x, target_fx, clampf(delta * 7.0, 0.0, 1.0))

	# Uncontrollable head twitching (active by default, violently worse when chasing)
	_head_twitch_timer -= delta
	if _head_twitch_timer <= 0.0:
		if is_chasing:
			_head_twitch_timer = randf_range(0.05, 0.16)
			_head_twitch_target = Vector3(
				deg_to_rad(randf_range(-18.0, 20.0)),
				deg_to_rad(randf_range(-22.0, 22.0)),
				deg_to_rad(randf_range(-28.0, 28.0))
			)
			_jaw_snap_offset = randf_range(0.0, 0.018)
		else:
			_head_twitch_timer = randf_range(0.22, 0.90)
			if randf() < 0.72:
				_head_twitch_target = Vector3(
					deg_to_rad(randf_range(-8.0, 10.0)),
					deg_to_rad(randf_range(-10.0, 10.0)),
					deg_to_rad(randf_range(-16.0, 16.0))
				)
				_jaw_snap_offset = randf_range(0.0, 0.008)
			else:
				_head_twitch_target = Vector3.ZERO
				_jaw_snap_offset = 0.0

	var twitch_lerp := 26.0 if is_chasing else 16.0
	_head_twitch_current = _head_twitch_current.lerp(_head_twitch_target, clampf(delta * twitch_lerp, 0.0, 1.0))
	if not is_chasing:
		_head_twitch_target = _head_twitch_target.lerp(Vector3.ZERO, clampf(delta * 4.5, 0.0, 1.0))

	if _head_group:
		var tremor_amp := 0.045 if is_chasing else 0.012
		var tremor_spd := 42.0 if is_chasing else 22.0
		var tremor := Vector3(
			sin(_hover_time * tremor_spd) * tremor_amp,
			cos(_hover_time * (tremor_spd * 1.17)) * tremor_amp,
			sin(_hover_time * (tremor_spd * 0.89)) * tremor_amp * 1.3
		)
		var base_head := Vector3(deg_to_rad(6.0), 0.0, deg_to_rad(6.0))
		_head_group.rotation = base_head + _head_twitch_current + tremor

	# Mouth & jaw animation: subtle creepy breathing/twitch in roam, unhinged screaming tremble in chase
	var jaw_breath := sin(_hover_time * (28.0 if is_chasing else 3.4)) * (0.010 if is_chasing else 0.004)
	var jaw_drop := lerpf(0.0, 0.024, _blood_blend) + _jaw_snap_offset + jaw_breath
	jaw_drop = maxf(-0.005, jaw_drop)
	if _jaw_pivot:
		_jaw_pivot.position.y = -jaw_drop
		_jaw_pivot.rotation.x = deg_to_rad(-jaw_drop * 180.0)
	if _mouth_node:
		_mouth_node.scale.y = 1.10 + jaw_drop * 12.0
		_mouth_node.position.y = -0.098 - jaw_drop * 0.45
	if _mouth_rim_node:
		_mouth_rim_node.scale.y = 1.12 + jaw_drop * 12.0
		_mouth_rim_node.position.y = -0.098 - jaw_drop * 0.45

	# Erratic bloodshot eyeball darting & frantic jitter
	_eye_dart_timer -= delta
	if _eye_dart_timer <= 0.0:
		if is_chasing:
			_eye_dart_timer = randf_range(0.07, 0.20)
			_eye_dart_target = Vector2(
				deg_to_rad(randf_range(-18.0, 22.0)),
				deg_to_rad(randf_range(-20.0, 20.0))
			)
		else:
			_eye_dart_timer = randf_range(0.30, 1.25)
			_eye_dart_target = Vector2(
				deg_to_rad(randf_range(-14.0, 18.0)),
				deg_to_rad(randf_range(-22.0, 22.0))
			)
	_eye_dart_current = _eye_dart_current.lerp(_eye_dart_target, clampf(delta * (28.0 if is_chasing else 18.0), 0.0, 1.0))
	var eye_jitter := Vector2(
		sin(_hover_time * 47.0) * (0.045 if is_chasing else 0.010),
		cos(_hover_time * 53.0) * (0.045 if is_chasing else 0.010)
	)
	for i in range(_eye_pivots.size()):
		var ep := _eye_pivots[i]
		if is_instance_valid(ep):
			# Slight independent drift between left and right eye for uncanny stare
			var asym := 0.04 if i == 0 else -0.03
			ep.rotation = Vector3(_eye_dart_current.x + eye_jitter.x, _eye_dart_current.y + eye_jitter.y + asym, 0.0)


func _resolve_player_peer_id(p: Node3D) -> int:
	if not p or not is_instance_valid(p):
		return 0
	var n_id := p.name.to_int()
	if n_id > 0:
		return n_id
	return p.get_multiplayer_authority()


@rpc("authority", "call_remote", "unreliable_ordered")
func _sync_state(pos: Vector3, yaw: float, chasing: bool, active: bool, target_pid: int = 0) -> void:
	if active != is_active:
		set_active(active)
	global_position = global_position.lerp(pos, 0.35)
	rotation.y = lerp_angle(rotation.y, yaw, 0.35)
	chase_target_peer_id = target_pid if chasing else 0
	_set_chasing(chasing)


func _exit_tree() -> void:
	for q in _uv_trail_pool:
		if q and is_instance_valid(q):
			q.queue_free()
	_uv_trail_pool.clear()
	_uv_trail_mats.clear()
	_uv_trail_spawn_times.clear()
	_uv_trail_alphas.clear()


func request_high_beam_flinch() -> void:
	_rpc_high_beam_flinch()


@rpc("any_peer", "call_local", "reliable")
func _rpc_high_beam_flinch() -> void:
	apply_high_beam_flinch()


func apply_high_beam_flinch() -> bool:
	if not is_active or _flinch_cooldown > 0.0:
		return false
	_flinch_timer = 1.6
	_flinch_cooldown = 18.0
	_head_twitch_target = Vector3(deg_to_rad(-28.0), deg_to_rad(randf_range(-16.0, 16.0)), deg_to_rad(randf_range(-18.0, 18.0)))
	velocity = Vector3.ZERO
	if audio_player and is_instance_valid(audio_player):
		audio_player.pitch_scale = 1.38
	var cur_scene := get_tree().current_scene
	if cur_scene:
		var amb := cur_scene.get_node_or_null("HorrorAmbienceController")
		if amb and amb.has_method("play_tension_stinger"):
			amb.play_tension_stinger()
	return true


func _ensure_uv_trail_pool() -> void:
	if not _uv_trail_pool.is_empty():
		return
	var parent_node := _get_world_root()
	if parent_node == null:
		return
	_uv_trail_spawn_times.resize(UV_TRAIL_POOL_SIZE)
	_uv_trail_alphas.resize(UV_TRAIL_POOL_SIZE)
	for i in range(UV_TRAIL_POOL_SIZE):
		var mi := MeshInstance3D.new()
		mi.name = "PontianakUVTrail_%d" % i
		var qm := QuadMesh.new()
		qm.size = Vector2(1.45, 1.05)
		mi.mesh = qm
		var mat := ShaderMaterial.new()
		mat.shader = UV_MIST_SHADER
		mat.set_shader_parameter("reveal_strength", 0.0)
		mat.set_shader_parameter("phase", randf_range(0.0, 100.0))
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		parent_node.add_child(mi)
		_uv_trail_pool.append(mi)
		_uv_trail_mats.append(mat)
		_uv_trail_spawn_times[i] = -999.0
		_uv_trail_alphas[i] = 0.0


func _hide_uv_trails() -> void:
	for i in range(_uv_trail_pool.size()):
		var q := _uv_trail_pool[i]
		if q and is_instance_valid(q):
			q.visible = false
		if i < _uv_trail_spawn_times.size():
			_uv_trail_spawn_times[i] = -999.0
		if i < _uv_trail_alphas.size():
			_uv_trail_alphas[i] = 0.0
	_uv_trail_last_pos = Vector3.INF


func _update_uv_trails(delta: float) -> void:
	if not is_active:
		return
	if _uv_trail_pool.is_empty():
		_ensure_uv_trail_pool()
	if _uv_trail_pool.is_empty():
		return

	_uv_trail_clock += delta
	if _uv_trail_last_pos == Vector3.INF or global_position.distance_to(_uv_trail_last_pos) >= UV_TRAIL_STEP_DIST:
		_uv_trail_last_pos = global_position
		var idx := _uv_trail_write_idx
		var q := _uv_trail_pool[idx]
		if q and is_instance_valid(q):
			q.global_position = Vector3(
				global_position.x + randf_range(-0.18, 0.18),
				global_position.y + randf_range(0.42, 0.62),
				global_position.z + randf_range(-0.18, 0.18)
			)
			var sc := randf_range(0.88, 1.18)
			q.scale = Vector3(sc, sc, sc)
			q.visible = false
		_uv_trail_spawn_times[idx] = _uv_trail_clock
		_uv_trail_alphas[idx] = 0.0
		_uv_trail_mats[idx].set_shader_parameter("reveal_strength", 0.0)
		_uv_trail_write_idx = (idx + 1) % _uv_trail_pool.size()

	_uv_trail_update_accum += delta
	if _uv_trail_update_accum < 0.05:
		return
	var step_dt := _uv_trail_update_accum
	_uv_trail_update_accum = 0.0

	var local_uv_players: Array[Node] = []
	for pl in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(pl) and pl.is_multiplayer_authority() and str(pl.get("flashlight_mode")) == "uv" and bool(pl.get("flashlight_is_on")) and bool(pl.get("has_flashlight")) and (bool(pl.is_flashlight_slot_active()) if pl.has_method("is_flashlight_slot_active") else int(pl.get("active_slot")) == 0):
			local_uv_players.append(pl)

	var fade_t := clampf(step_dt * 9.0, 0.0, 1.0)
	for i in range(_uv_trail_pool.size()):
		var q := _uv_trail_pool[i]
		if not q or not is_instance_valid(q):
			continue
		var age := _uv_trail_clock - _uv_trail_spawn_times[i]
		if age < 0.0 or age >= UV_TRAIL_MAX_AGE or local_uv_players.is_empty():
			var a_off := lerpf(_uv_trail_alphas[i], 0.0, fade_t)
			_uv_trail_alphas[i] = a_off
			if a_off > 0.015:
				q.visible = true
				_uv_trail_mats[i].set_shader_parameter("reveal_strength", a_off)
			else:
				_uv_trail_alphas[i] = 0.0
				q.visible = false
			continue

		var age_factor := clampf(1.0 - (age / UV_TRAIL_MAX_AGE), 0.0, 1.0)
		var best_s := 0.0
		for pl in local_uv_players:
			if pl.has_method("get_uv_reveal_strength_at"):
				best_s = maxf(best_s, float(pl.get_uv_reveal_strength_at(q.global_position)))
		var target_a := best_s * age_factor
		var next_a := lerpf(_uv_trail_alphas[i], target_a, fade_t)
		_uv_trail_alphas[i] = next_a
		if next_a > 0.015:
			q.visible = true
			_uv_trail_mats[i].set_shader_parameter("reveal_strength", next_a)
		else:
			q.visible = false


func _setup_audio() -> void:
	sfx_hum = AUDIO_BANK.load_sound("sfx_pontianak_hum", true)
	sfx_chase = AUDIO_BANK.load_sound("sfx_pontianak_chase", true)
	audio_player = AudioStreamPlayer3D.new()
	audio_player.name = "PontianakAudio3D"
	audio_player.bus = AUDIO_BANK.resolve_bus(&"Enemies")
	audio_player.stream = sfx_hum
	audio_player.unit_size = 5.5
	audio_player.max_distance = 26.0
	audio_player.volume_db = -10.0
	audio_player.position = Vector3(0.0, 1.5, 0.0)
	add_child(audio_player)


func _make_cloth_mat(base_col: Color, blood_col: Color, sway_str: float, mesh_h: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GHOST_CLOTH_SHADER
	mat.set_shader_parameter("base_color", base_col)
	mat.set_shader_parameter("blood_color", blood_col)
	mat.set_shader_parameter("blood_blend", 0.0)
	mat.set_shader_parameter("sway_strength", sway_str)
	mat.set_shader_parameter("mesh_height", mesh_h)
	_dress_mats.append(mat)
	return mat


static var _cached_face_normal: Texture2D = null
static var _texture_cache: Dictionary = {}


static func _get_or_build_face_normal(src_tex: Texture2D) -> Texture2D:
	if _cached_face_normal != null:
		return _cached_face_normal
	if src_tex == null:
		return null
	var img := src_tex.get_image()
	if img == null or img.is_empty():
		return null
	img = img.duplicate()
	if img.get_width() > 256 or img.get_height() > 256:
		img.resize(256, 256, Image.INTERPOLATE_BILINEAR)
	img.bump_map_to_normal_map(3.5)
	_cached_face_normal = ImageTexture.create_from_image(img)
	return _cached_face_normal


func _load_disk_texture(res_path: String) -> Texture2D:
	if _texture_cache.has(res_path):
		return _texture_cache[res_path]
	var tex: Texture2D = null
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img:
			tex = ImageTexture.create_from_image(img)
	if not tex and ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex:
		_texture_cache[res_path] = tex
	return tex


func _build_visual_model() -> void:
	visual_root = Node3D.new()
	visual_root.name = "VisualRoot"
	visual_root.position = Vector3(0.0, 0.22, 0.0)
	add_child(visual_root)

	var face_tex := _load_disk_texture("res://assets/characters/pontianak_face.png")
	var face_rough_tex := _load_disk_texture("res://assets/characters/pontianak_face_roughness.png")
	var eye_tex := _load_disk_texture("res://assets/characters/pontianak_eye.png")
	var cloth_tex := _load_disk_texture("res://assets/characters/pontianak_cloth.png")
	var blood_tex := _load_disk_texture("res://assets/characters/pontianak_blood_mask.png")

	var face_normal_tex := _get_or_build_face_normal(face_rough_tex if face_rough_tex else face_tex)
	var face_sh := Shader.new()
	face_sh.code = """shader_type spatial;
render_mode depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform sampler2D face_tex : source_color, hint_default_white;
uniform sampler2D rough_tex : hint_default_white;
uniform sampler2D normal_tex : hint_normal;
uniform bool has_face_tex = false;
uniform bool has_rough_tex = false;
uniform bool has_normal_tex = false;

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float base_luma = 0.55;
	if (has_face_tex) {
		vec3 ft = texture(face_tex, UV).rgb;
		base_luma = dot(ft, vec3(0.3, 0.59, 0.11));
	}
	float r_val = has_rough_tex ? texture(rough_tex, UV).r : 0.7;

	// Multi-scale rot & bruised flesh mottling
	float n1 = vnoise(UV * 14.0);
	float n2 = vnoise(UV * 36.0);
	float rot_blotch = smoothstep(0.32, 0.76, n1 * 0.65 + n2 * 0.35);

	// Base rotting darker bloody red flesh
	vec3 deep_rot = vec3(0.055, 0.004, 0.006);
	vec3 bruised_red = vec3(0.18, 0.015, 0.016);
	vec3 raw_flesh = vec3(0.24, 0.010, 0.012);
	vec3 skin_col = mix(deep_rot, bruised_red, clamp(base_luma * 1.25, 0.0, 1.0));
	skin_col = mix(skin_col, deep_rot * 1.05, rot_blotch * 0.55);

	// Peeling skin patches: torn dead edges exposing raw wet bloody flesh underneath
	float peel_field = vnoise(UV * 9.5 + vec2(3.1, 7.4)) * 0.7 + n2 * 0.3;
	float exposed_raw = smoothstep(0.62, 0.70, peel_field);
	float peel_lip = smoothstep(0.56, 0.62, peel_field) * (1.0 - exposed_raw);
	vec3 dead_peel_edge = vec3(0.14, 0.048, 0.042);
	skin_col = mix(skin_col, dead_peel_edge, peel_lip * 0.85);
	skin_col = mix(skin_col, raw_flesh, exposed_raw * 0.92);

	// Jagged dark bloody red scratches across face
	vec2 s_uv1 = vec2(UV.x * 22.0 + UV.y * 14.0, UV.y * 6.0);
	float scratch1 = 1.0 - smoothstep(0.0, 0.08, abs(fract(s_uv1.x + vnoise(UV * 18.0) * 0.35) - 0.5));
	float scratch_mask1 = smoothstep(0.48, 0.78, vnoise(UV * 7.0 + vec2(1.7, 2.3)));
	vec2 s_uv2 = vec2(UV.x * 16.0 - UV.y * 19.0, UV.y * 5.0);
	float scratch2 = 1.0 - smoothstep(0.0, 0.07, abs(fract(s_uv2.x + vnoise(UV * 24.0) * 0.3) - 0.5));
	float scratch_mask2 = smoothstep(0.54, 0.82, vnoise(UV * 8.5 + vec2(9.2, 4.1)));
	float scratches = clamp(scratch1 * scratch_mask1 + scratch2 * scratch_mask2, 0.0, 1.0);
	skin_col = mix(skin_col, vec3(0.10, 0.002, 0.004), scratches * 0.92);

	// Procedural bloody tears, cheek slash, and mouth-corner blood streaks on front face (-Z)
	float gore_wet = 0.0;
	if (v_pos.z < -0.02) {
		vec2 lp = v_pos.xy;
		float wob = (n1 - 0.5) * 0.012;
		float tear_l = (1.0 - smoothstep(0.003, 0.016, abs(lp.x + 0.034 + wob))) * smoothstep(0.018, -0.008, lp.y) * smoothstep(-0.085, -0.025, lp.y);
		float tear_r = (1.0 - smoothstep(0.003, 0.016, abs(lp.x - 0.034 + wob))) * smoothstep(0.015, -0.008, lp.y) * smoothstep(-0.080, -0.022, lp.y);
		float eye_pit = max(1.0 - smoothstep(0.018, 0.036, length(lp - vec2(-0.034, 0.022))), 1.0 - smoothstep(0.018, 0.036, length(lp - vec2(0.034, 0.015))));
		vec2 wp = lp - vec2(-0.044, -0.036);
		float wr = wp.x * 0.72 + wp.y * 0.69;
		float wp2 = -wp.x * 0.69 + wp.y * 0.72;
		float slash = 1.0 - smoothstep(0.003, 0.013, length(vec2(wr * 2.5, wp2 * 0.48)) + wob * 0.4);
		float mouth_streak = (1.0 - smoothstep(0.004, 0.022, abs(lp.x + wob * 0.5))) * smoothstep(-0.028, -0.055, lp.y);
		float gore_mask = clamp(tear_l + tear_r + slash + mouth_streak * 0.85, 0.0, 1.0);
		skin_col = mix(skin_col, vec3(0.02, 0.005, 0.006), eye_pit * 0.82);
		skin_col = mix(skin_col, vec3(0.28, 0.010, 0.014), gore_mask * 0.90);
		gore_wet = gore_mask;
	}

	ALBEDO = skin_col;
	ROUGHNESS = mix(clamp(0.68 + r_val * 0.28, 0.45, 0.96), 0.22, clamp(exposed_raw + scratches * 0.75 + gore_wet, 0.0, 1.0));
	SPECULAR = mix(0.08, 0.38, clamp(exposed_raw + scratches * 0.6 + gore_wet, 0.0, 1.0));
	if (has_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = 2.6;
	}
}
"""
	var mat_skin := ShaderMaterial.new()
	mat_skin.shader = face_sh
	if face_tex:
		mat_skin.set_shader_parameter("face_tex", face_tex)
		mat_skin.set_shader_parameter("has_face_tex", true)
	if face_rough_tex:
		mat_skin.set_shader_parameter("rough_tex", face_rough_tex)
		mat_skin.set_shader_parameter("has_rough_tex", true)
	if face_normal_tex:
		mat_skin.set_shader_parameter("normal_tex", face_normal_tex)
		mat_skin.set_shader_parameter("has_normal_tex", true)

	var mat_gore := StandardMaterial3D.new()
	mat_gore.albedo_color = Color(0.34, 0.012, 0.016)
	mat_gore.roughness = 0.30
	mat_gore.metallic_specular = 0.32
	mat_gore.metallic = 0.0

	var mat_clot := StandardMaterial3D.new()
	mat_clot.albedo_color = Color(0.16, 0.01, 0.015)
	mat_clot.roughness = 0.50

	var mat_socket := StandardMaterial3D.new()
	mat_socket.albedo_color = Color(0.03, 0.02, 0.03)
	mat_socket.roughness = 1.0

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.10, 0.03, 0.03)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(0.32, 0.04, 0.03)
	_eye_mat.emission_energy_multiplier = 0.15

	_static_dress_mat = ShaderMaterial.new()
	_static_dress_mat.shader = GHOST_CLOTH_SHADER
	_static_dress_mat.set_shader_parameter("base_color", Color(0.95, 0.94, 0.90, 1.0))
	_static_dress_mat.set_shader_parameter("blood_color", Color(0.28, 0.015, 0.02, 1.0))
	_static_dress_mat.set_shader_parameter("blood_blend", 0.0)
	_static_dress_mat.set_shader_parameter("sway_strength", 0.0)
	_static_dress_mat.set_shader_parameter("stream_back", 0.0)
	_static_dress_mat.set_shader_parameter("mesh_height", 0.46)
	_static_dress_mat.set_shader_parameter("uv_y_offset", 0.0)
	_static_dress_mat.set_shader_parameter("uv_y_scale", 0.28)
	if cloth_tex:
		_static_dress_mat.set_shader_parameter("cloth_tex", cloth_tex)
		_static_dress_mat.set_shader_parameter("use_textures", true)
	if blood_tex:
		_static_dress_mat.set_shader_parameter("blood_mask", blood_tex)

	var mat_hair_static := StandardMaterial3D.new()
	mat_hair_static.albedo_color = Color(0.04, 0.04, 0.05)
	mat_hair_static.roughness = 0.9

	var mat_dress := _make_cloth_mat(Color(0.95, 0.94, 0.90, 1.0), Color(0.28, 0.015, 0.02, 1.0), 0.032, 1.32)
	mat_dress.set_shader_parameter("uv_y_offset", 0.26)
	mat_dress.set_shader_parameter("uv_y_scale", 0.74)
	if cloth_tex:
		mat_dress.set_shader_parameter("cloth_tex", cloth_tex)
		mat_dress.set_shader_parameter("use_textures", true)
	if blood_tex:
		mat_dress.set_shader_parameter("blood_mask", blood_tex)

	# 1. Draped Pleated Flowing Dress Skirt with tattered hem (open-ended for cloth sway)
	var skirt := MeshInstance3D.new()
	skirt.mesh = GHOST_MODELS.build_pontianak_skirt(1.32)
	skirt.material_override = mat_dress
	skirt.position = Vector3(0.0, 0.66, 0.0)
	visual_root.add_child(skirt)

	# Sculpted gaunt upper torso, sloped shoulders & collarbone mantle
	var torso := MeshInstance3D.new()
	torso.mesh = GHOST_MODELS.build_pontianak_bodice()
	torso.material_override = _static_dress_mat
	torso.position = Vector3(0.0, 1.46, 0.0)
	visual_root.add_child(torso)

	# Slender pale neck
	var neck := MeshInstance3D.new()
	var nk_m := CylinderMesh.new()
	nk_m.top_radius = 0.036
	nk_m.bottom_radius = 0.048
	nk_m.height = 0.22
	neck.mesh = nk_m
	neck.material_override = mat_skin
	neck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	neck.position = Vector3(0.0, 1.68, -0.015)
	visual_root.add_child(neck)

	# 2. Sculpted Gaunt Head (with concave sockets, high cheekbones & shader-painted gore)
	var head_group := Node3D.new()
	head_group.position = Vector3(0.0, 1.82, -0.035)
	head_group.rotation = Vector3(deg_to_rad(6.0), 0.0, deg_to_rad(6.0))
	visual_root.add_child(head_group)
	_head_group = head_group

	var skull := MeshInstance3D.new()
	skull.mesh = GHOST_MODELS.build_pontianak_skull()
	skull.material_override = mat_skin
	head_group.add_child(skull)

	_jaw_pivot = Node3D.new()
	_jaw_pivot.name = "JawPivot"
	head_group.add_child(_jaw_pivot)

	var jaw := MeshInstance3D.new()
	jaw.mesh = GHOST_MODELS.build_pontianak_jaw()
	jaw.material_override = mat_skin
	jaw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jaw_pivot.add_child(jaw)

	var mat_sclera := StandardMaterial3D.new()
	mat_sclera.albedo_color = Color(0.46, 0.38, 0.36) if eye_tex else Color(0.42, 0.30, 0.28)
	mat_sclera.albedo_texture = eye_tex
	mat_sclera.roughness = 0.24
	mat_sclera.metallic_specular = 0.38
	mat_sclera.emission_enabled = true
	mat_sclera.emission = Color(0.14, 0.025, 0.02)
	mat_sclera.emission_energy_multiplier = 0.04

	var mat_tooth := StandardMaterial3D.new()
	mat_tooth.albedo_color = Color(0.58, 0.44, 0.32)
	mat_tooth.roughness = 0.40

	var mat_iris := StandardMaterial3D.new()
	mat_iris.albedo_color = Color(0.03, 0.02, 0.02)
	mat_iris.roughness = 0.15

	# Deeply recessed bloodshot eyeballs inside the sculpted concave orbital hollows
	_eye_pivots.clear()
	for side in [-1.0, 1.0]:
		var eye_y := 0.018 + (0.003 if side < 0.0 else -0.002)
		var sock := MeshInstance3D.new()
		var sock_m := SphereMesh.new()
		sock_m.radius = 0.025
		sock_m.height = 0.056
		sock.mesh = sock_m
		sock.material_override = mat_socket
		sock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sock.position = Vector3(side * 0.034, eye_y, -0.072)
		head_group.add_child(sock)

		var eye_pivot := Node3D.new()
		eye_pivot.position = Vector3(side * 0.034, eye_y, -0.078)
		head_group.add_child(eye_pivot)
		_eye_pivots.append(eye_pivot)

		var sclera := MeshInstance3D.new()
		var scl_m := SphereMesh.new()
		scl_m.radius = 0.0175
		scl_m.height = 0.044
		sclera.mesh = scl_m
		sclera.material_override = mat_sclera
		sclera.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sclera.rotation.y = deg_to_rad(90.0)
		eye_pivot.add_child(sclera)

		var iris := MeshInstance3D.new()
		var iris_m := SphereMesh.new()
		iris_m.radius = 0.0072
		iris_m.height = 0.015
		iris.mesh = iris_m
		iris.material_override = mat_iris
		iris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		iris.position = Vector3(0.0, 0.0, -0.013)
		eye_pivot.add_child(iris)

		var pupil := MeshInstance3D.new()
		var pupil_m := SphereMesh.new()
		pupil_m.radius = 0.0032
		pupil_m.height = 0.007
		pupil.mesh = pupil_m
		pupil.material_override = _eye_mat
		pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pupil.position = Vector3(0.0, 0.0, -0.019)
		eye_pivot.add_child(pupil)

	# Raw bloody rim + long vertically stretched gaping mouth downwards
	var mouth_rim := MeshInstance3D.new()
	var mr_m := SphereMesh.new()
	mr_m.radius = 0.035
	mr_m.height = 0.162
	mouth_rim.mesh = mr_m
	mouth_rim.material_override = mat_gore
	mouth_rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mouth_rim.position = Vector3(0.0, -0.098, -0.056)
	mouth_rim.scale = Vector3(0.84, 1.12, 0.85)
	head_group.add_child(mouth_rim)
	_mouth_rim_node = mouth_rim

	var mouth := MeshInstance3D.new()
	var mouth_m := SphereMesh.new()
	mouth_m.radius = 0.028
	mouth_m.height = 0.145
	mouth.mesh = mouth_m
	mouth.material_override = mat_socket
	mouth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mouth.position = Vector3(0.0, -0.098, -0.065)
	mouth.scale = Vector3(0.76, 1.10, 0.85)
	head_group.add_child(mouth)
	_mouth_node = mouth

	# Combined jagged upper & lower teeth (2 meshes instead of 10)
	var upper_teeth := MeshInstance3D.new()
	upper_teeth.mesh = GHOST_MODELS.build_pontianak_teeth(true)
	upper_teeth.material_override = mat_tooth
	upper_teeth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_group.add_child(upper_teeth)

	var lower_teeth := MeshInstance3D.new()
	lower_teeth.mesh = GHOST_MODELS.build_pontianak_teeth(false)
	lower_teeth.material_override = mat_tooth
	lower_teeth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_jaw_pivot.add_child(lower_teeth)

	# Multi-mesh layered hair: narrow scalp cap + temple locks + single batched flowing back hair veil
	var hair_cap := MeshInstance3D.new()
	var hc_m := SphereMesh.new()
	hc_m.radius = 0.130
	hc_m.height = 0.26
	hair_cap.mesh = hc_m
	hair_cap.material_override = mat_hair_static
	hair_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hair_cap.position = Vector3(0.0, 0.034, 0.020)
	hair_cap.scale = Vector3(0.73, 1.06, 0.90)
	head_group.add_child(hair_cap)

	for side in [-1.0, 1.0]:
		var bang := MeshInstance3D.new()
		var bg_m := SphereMesh.new()
		bg_m.radius = 0.048
		bg_m.height = 0.16
		bang.mesh = bg_m
		bang.material_override = mat_hair_static
		bang.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bang.position = Vector3(side * 0.064, 0.024, -0.032)
		bang.scale = Vector3(0.68, 1.0, 0.85)
		bang.rotation = Vector3(deg_to_rad(10.0), 0.0, side * deg_to_rad(-14.0))
		head_group.add_child(bang)

	_hair_root = Node3D.new()
	_hair_root.name = "BackHairRoot"
	_hair_root.position = Vector3(0.0, 1.80, 0.075)
	_hair_root.rotation = Vector3(deg_to_rad(10.0), 0.0, 0.0)
	visual_root.add_child(_hair_root)

	var nape_veil := MeshInstance3D.new()
	var nv_m := CylinderMesh.new()
	nv_m.top_radius = 0.072
	nv_m.bottom_radius = 0.110
	nv_m.height = 0.34
	nv_m.radial_segments = 14
	nv_m.cap_top = false
	nv_m.cap_bottom = false
	nape_veil.mesh = nv_m
	nape_veil.material_override = mat_hair_static
	nape_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	nape_veil.position = Vector3(0.0, -0.15, 0.035)
	nape_veil.scale = Vector3(1.0, 1.0, 0.65)
	_hair_root.add_child(nape_veil)

	var veil_mat := _make_cloth_mat(Color(0.04, 0.04, 0.05, 1.0), Color(0.02, 0.02, 0.025, 1.0), 0.024, 1.32)
	veil_mat.set_shader_parameter("is_hair", true)
	var veil_mesh := MeshInstance3D.new()
	veil_mesh.mesh = GHOST_MODELS.build_pontianak_hair_veil()
	veil_mesh.material_override = veil_mat
	_hair_root.add_child(veil_mesh)

	# Short face-framing cheek strands on head_group
	for side in [-1.0, 1.0]:
		var strand_len: float = 0.28
		var strand_mat := _make_cloth_mat(Color(0.04, 0.04, 0.05, 1.0), Color(0.02, 0.02, 0.025, 1.0), 0.015, strand_len)
		strand_mat.set_shader_parameter("is_hair", true)
		var strand := MeshInstance3D.new()
		var st_m := QuadMesh.new()
		st_m.size = Vector2(0.058, strand_len)
		st_m.subdivide_width = 3
		st_m.subdivide_depth = 10
		strand.mesh = st_m
		strand.material_override = strand_mat
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strand.position = Vector3(side * 0.092, -strand_len * 0.5 + 0.04, 0.005)
		strand.rotation = Vector3(0.0, side * 0.55, 0.0)
		head_group.add_child(strand)

	# 3. Articulated Gaunt Arms: flared torn upper sleeves + hinged forearms with 5-finger clawed hands
	_arm_pivots.clear()
	_forearm_pivots.clear()
	for side in [-1.0, 1.0]:
		var arm_pivot := Node3D.new()
		arm_pivot.position = Vector3(side * 0.155, 1.565, -0.006)
		arm_pivot.rotation = Vector3(deg_to_rad(10.0), 0.0, side * deg_to_rad(13.0))
		visual_root.add_child(arm_pivot)
		_arm_pivots.append(arm_pivot)

		var sleeve := MeshInstance3D.new()
		sleeve.mesh = GHOST_MODELS.build_pontianak_upper_sleeve(side)
		sleeve.material_override = _static_dress_mat
		arm_pivot.add_child(sleeve)

		var forearm_pivot := Node3D.new()
		forearm_pivot.position = Vector3(0.0, -0.28, 0.0)
		forearm_pivot.rotation = Vector3(deg_to_rad(18.0), 0.0, 0.0)
		arm_pivot.add_child(forearm_pivot)
		_forearm_pivots.append(forearm_pivot)

		var forearm_hand := MeshInstance3D.new()
		forearm_hand.mesh = GHOST_MODELS.build_pontianak_forearm_and_claw_hand(side)
		forearm_hand.material_override = mat_skin
		forearm_pivot.add_child(forearm_hand)
