extends CharacterBody3D

## Slendrina-style Pocong apparition stalker (Option A: All Must Look Away):
## - Appears motionless at random dark spots across the house and yard, then waits unseen
##   between encounters.
## - When any alive player aims near or looks toward it, camera magnet-lock activates on that
##   player and the Pocong shifts into blood-soaked, violently twitching state.
## - Once every staring player breaks sight and looks away (_staring_peers empty), the Pocong
##   vanishes into a cooldown before reappearing elsewhere.
## - During intro cutscene Act 4 (cutscene_controlled = true), drive_cutscene_hop() still
##   animates rapid bounding hops and crimson terror transitions on cue.

signal jumpscare_triggered(world_pos: Vector3)

const GHOST_CLOTH_SHADER := preload("res://shaders/ghost_cloth.gdshader")

var sfx_hum: AudioStream = null
var sfx_chase: AudioStream = null
var sfx_jumpscare: AudioStream = null
var sfx_hop_thud: AudioStream = null

const INITIAL_APPEAR_MIN: float = 20.0
const INITIAL_APPEAR_MAX: float = 32.0
const APPEAR_COOLDOWN_MIN: float = 22.0
const APPEAR_COOLDOWN_MAX: float = 38.0
const SPOTTED_COOLDOWN_MIN: float = 40.0
const SPOTTED_COOLDOWN_MAX: float = 60.0
const UNSEEN_LIFETIME_MIN: float = 16.0
const UNSEEN_LIFETIME_MAX: float = 26.0
const MIN_SPAWN_PLAYER_DIST: float = 7.5
const MAX_SPAWN_PLAYER_DIST: float = 24.0
const STARE_HEARTBEAT_TIMEOUT: float = 1.35

# Corner turn-around ambush tuning
const STALK_WINDOW_MIN: float = 12.0
const STALK_WINDOW_MAX: float = 20.0
const CORNER_AMBUSH_CHANCE: float = 0.72
const CORNER_FRONT_WALL_DIST: float = 1.95
const CORNER_DIAG_WALL_DIST: float = 2.15
const CORNER_SIDE_WALL_DIST: float = 2.05
const CORNER_DWELL_MIN: float = 0.55
const CORNER_TURN_MIN_DEG: float = 20.0
const CORNER_TURN_MAX_DEG: float = 105.0
const CORNER_BACK_MIN_DIST: float = 2.5
const CORNER_BACK_MAX_DIST: float = 4.0
const CORNER_RETRY_COOLDOWN: float = 6.0
const CORNER_ANCHOR_MAX_DRIFT: float = 1.85
const CORNER_PREWARM_WINDOW: float = 3.0
const PONTIANAK_SAFE_DIST: float = 5.5

const INDOOR_SPAWN_SPOTS: Array[Vector3] = [
	Vector3(-3.0, 0.2, -5.5),   # Room 1 Master Bedroom
	Vector3(-3.5, 0.2, 8.0),    # Room 3 Bedroom
	Vector3(0.0, 0.2, 18.0),    # Room 5/11 Suite
	Vector3(7.0, 0.2, -6.5),    # Room 6 Living NW
	Vector3(12.0, 0.2, 3.5),    # Room 6 Living Center
	Vector3(6.5, 0.2, 11.2),    # Central Hallway
	Vector3(23.0, 0.2, -5.5),   # Room 7 Guest Living
	Vector3(31.5, 0.2, -6.5),   # Room 8 Guest Living
	Vector3(33.3, 0.2, -11.8),  # Room 9 Guest Bay
	Vector3(24.5, 0.2, 2.0),    # Room 10 Dining Hall
	Vector3(13.0, 0.2, 18.5),   # Room 12 Bedroom
	Vector3(25.0, 0.2, 17.0),   # Room 15 Bedroom
	Vector3(34.5, 0.2, 18.0),   # Room 16 Kitchen
]

const OUTSIDE_SPAWN_SPOTS: Array[Vector3] = [
	Vector3(16.0, 0.2, -16.0),  # Front yard inside gate
	Vector3(38.0, 0.2, -11.5),  # Garage side
	Vector3(28.5, 0.2, 26.8),   # Backyard near barn (clear outside pen)
	Vector3(16.0, 0.2, 29.0),   # Back gate path
	Vector3(-5.0, 0.2, 25.0),   # Stone Well yard
	Vector3(-10.0, 0.2, 16.5),  # West side yard near Mini Zoo & banana grove
]

const SPAWN_SPOTS: Array[Vector3] = [
	Vector3(-3.0, 0.2, -5.5),
	Vector3(-3.5, 0.2, 8.0),
	Vector3(0.0, 0.2, 18.0),
	Vector3(7.0, 0.2, -6.5),
	Vector3(12.0, 0.2, 3.5),
	Vector3(6.5, 0.2, 11.2),
	Vector3(23.0, 0.2, -5.5),
	Vector3(31.5, 0.2, -6.5),
	Vector3(33.3, 0.2, -11.8),
	Vector3(24.5, 0.2, 2.0),
	Vector3(13.0, 0.2, 18.5),
	Vector3(25.0, 0.2, 17.0),
	Vector3(34.5, 0.2, 18.0),
	Vector3(16.0, 0.2, -16.0),
	Vector3(38.0, 0.2, -11.5),
	Vector3(28.5, 0.2, 26.8),
	Vector3(16.0, 0.2, 29.0),
	Vector3(-5.0, 0.2, 25.0),
	Vector3(-10.0, 0.2, 16.5),
]

@export var is_active: bool = false
@export var is_chasing: bool = false
@export var is_manifested: bool = false
var cutscene_controlled: bool = false

var visual_root: Node3D = null
var audio_player: AudioStreamPlayer3D = null
var _scare_player: AudioStreamPlayer3D = null
var _thud_player: AudioStreamPlayer3D = null

var _head_group: Node3D = null
var _eye_pivots: Array[Node3D] = []

var _shroud_mats: Array[ShaderMaterial] = []
var _static_shroud_mats: Array[ShaderMaterial] = []
var _face_mat: ShaderMaterial = null
var _eye_mat: StandardMaterial3D = null
var _blood_blend: float = 0.0
var _anim_time: float = 0.0
var _hop_phase: float = 0.0
var _is_moving_hop: bool = false
var _was_airborne: bool = false

var _head_twitch_timer: float = 0.0
var _head_twitch_target: Vector3 = Vector3.ZERO
var _head_twitch_current: Vector3 = Vector3.ZERO
var _eye_dart_timer: float = 0.0
var _eye_dart_target: Vector2 = Vector2.ZERO
var _eye_dart_current: Vector2 = Vector2.ZERO

var _cooldown_timer: float = 0.0
var _unseen_timer: float = 0.0
var _ever_spotted: bool = false
var _staring_peers: Dictionary = {}  # peer_id (int) -> last_seen _anim_time (float)
var _manifest_immune_peers: Dictionary = {}  # peer_id (int) -> true if hiding when Pocong manifested
var _last_spot_idx: int = -1
var _net_sync_accum: float = 0.0

var _is_stalking: bool = false
var _stalk_timer: float = 0.0
var _corner_probe_accum: float = 0.0
var _corner_states: Dictionary = {}  # peer_id (int) -> Dictionary
var _last_manifest_was_corner_ambush: bool = false

static var _cached_face_normal: Texture2D = null
static var _texture_cache: Dictionary = {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	if not cutscene_controlled:
		add_to_group("pocong")
	_build_visual_model()
	_setup_audio()
	set_active(is_active)


func set_cutscene_mode(enabled: bool) -> void:
	cutscene_controlled = enabled
	collision_mask = 0
	if enabled:
		if is_in_group("pocong"):
			remove_from_group("pocong")
		if is_in_group("pontianak"):
			remove_from_group("pontianak")
		set_physics_process(false)
		if audio_player and audio_player.playing:
			audio_player.stop()
	else:
		if not is_in_group("pocong"):
			add_to_group("pocong")
		if is_in_group("pontianak"):
			remove_from_group("pontianak")
		set_physics_process(is_active)
	_apply_visibility_and_audio()


func set_active(active: bool) -> void:
	is_active = active
	if cutscene_controlled:
		set_physics_process(false)
		visible = active
		if audio_player and audio_player.playing:
			audio_player.stop()
		return
	set_physics_process(active)
	if active:
		# Start hidden on an initial cooldown so players aren't ambushed on frame 1
		if not is_manifested and _cooldown_timer <= 0.0:
			_enter_cooldown(randf_range(INITIAL_APPEAR_MIN, INITIAL_APPEAR_MAX))
	else:
		_staring_peers.clear()
		_manifest_immune_peers.clear()
		_ever_spotted = false
		is_manifested = false
		_is_stalking = false
		_stalk_timer = 0.0
		_corner_probe_accum = 0.0
		_corner_states.clear()
		_set_chasing(false)
	_apply_visibility_and_audio()


func reset_to_roam() -> void:
	_staring_peers.clear()
	_manifest_immune_peers.clear()
	_ever_spotted = false
	is_manifested = false
	_is_moving_hop = false
	_is_stalking = false
	_stalk_timer = 0.0
	_corner_probe_accum = 0.0
	_corner_states.clear()
	_set_chasing(false)
	_enter_cooldown(randf_range(INITIAL_APPEAR_MIN, INITIAL_APPEAR_MAX))
	_apply_visibility_and_audio()


func get_face_world_position() -> Vector3:
	if _head_group and is_instance_valid(_head_group):
		return _head_group.global_position
	return global_position + Vector3(0.0, 1.48, 0.0)


func is_currently_manifested() -> bool:
	return is_active and is_manifested and not cutscene_controlled


func _is_player_hiding(p: Node) -> bool:
	if p == null:
		return false
	var hm := int(p.get("hide_mode")) if p.get("hide_mode") != null else 0
	if hm == 3:
		return false
	if hm == 2:
		return true
	var spot := p.get("hiding_spot") as Node
	if spot != null and is_instance_valid(spot) and spot.has_method("is_wardrobe_closed"):
		return bool(spot.is_wardrobe_closed())
	if hm == 1:
		return false
	return bool(p.get("is_hiding"))


## Called by players when their first-person camera locks onto or breaks away from the Pocong.
## Implements Option A ("All Must Look Away"): vanishes only once every staring player looks away.
@rpc("any_peer", "call_local", "reliable")
func report_player_staring(peer_id: int, staring: bool) -> void:
	if not _is_authority():
		return
	if not is_active or cutscene_controlled or not is_manifested:
		return
	var pid := peer_id if peer_id > 0 else multiplayer.get_remote_sender_id()
	if pid <= 0:
		pid = 1
	if staring and _manifest_immune_peers.has(pid):
		for p in _get_player_nodes():
			if _resolve_player_peer_id(p) == pid and _is_player_hiding(p):
				staring = false
				break
	if staring:
		var first_spot := not _ever_spotted
		_staring_peers[pid] = _anim_time
		_ever_spotted = true
		if first_spot or not is_chasing:
			_set_chasing(true)
			_broadcast_state()
	else:
		_staring_peers.erase(pid)
		if _ever_spotted and _staring_peers.is_empty():
			_vanish_after_stare()


## Kept as a harmless hook in case doors/items emit noise nearby.
func alert_to_noise(_world_pos: Vector3, _strength: float = 1.0) -> void:
	pass


func _is_authority() -> bool:
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return true
	return multiplayer.is_server()


func drive_cutscene_hop(chasing: bool, hop_phase: float, hop_height: float, delta: float) -> void:
	is_chasing = chasing
	_anim_time += delta
	_hop_phase = fmod(maxf(hop_phase, 0.0), 1.0)
	_is_moving_hop = hop_height > 0.005
	_update_visual_transition(delta, true, hop_height)


func _physics_process(delta: float) -> void:
	if cutscene_controlled:
		return
	_anim_time += delta

	if _is_authority():
		_run_ai(delta)
		_net_sync_accum += delta
		if _net_sync_accum >= 0.08 and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_net_sync_accum = 0.0
			_broadcast_state()

	_is_moving_hop = false
	_hop_phase = 0.0
	_was_airborne = false
	_update_visual_transition(delta, false, 0.0)


func _run_ai(delta: float) -> void:
	if not is_manifested:
		if not _is_stalking:
			_cooldown_timer -= delta
			if _cooldown_timer <= CORNER_PREWARM_WINDOW:
				_corner_probe_accum += delta
				if _corner_probe_accum >= 0.10:
					var dt_probe := _corner_probe_accum
					_corner_probe_accum = 0.0
					_update_corner_tracking_and_ambush(dt_probe, false)
			if _cooldown_timer <= 0.0:
				_is_stalking = true
				_stalk_timer = randf_range(STALK_WINDOW_MIN, STALK_WINDOW_MAX)
				_corner_probe_accum = 0.0
			return

		_stalk_timer -= delta
		_corner_probe_accum += delta
		if _corner_probe_accum >= 0.10 or _stalk_timer <= 0.0:
			var dt_probe := _corner_probe_accum
			_corner_probe_accum = 0.0
			if _update_corner_tracking_and_ambush(dt_probe, true):
				return
		if _stalk_timer <= 0.0:
			_is_stalking = false
			_manifest_at_random_spot()
		return

	# Revoke immunity immediately if an immune player opens their closet door or stops hiding
	if not _manifest_immune_peers.is_empty():
		var still_hiding_pids: Dictionary = {}
		for p in _get_player_nodes():
			var pid := _resolve_player_peer_id(p)
			if pid > 0 and _is_player_hiding(p):
				still_hiding_pids[pid] = true
		for pid in _manifest_immune_peers.keys():
			if not still_hiding_pids.has(pid):
				_manifest_immune_peers.erase(pid)

	# Prune stale/downed staring peers so an interrupted or downed client cannot soft-lock vanish
	if not _staring_peers.is_empty():
		var players := _get_player_nodes()
		var alive_by_pid: Dictionary = {}
		for p in players:
			var pid := _resolve_player_peer_id(p)
			var state_ok := p.get("life_state") == null or int(p.get("life_state")) == 0
			var grace_ok := p.get("_revive_grace_timer") == null or float(p.get("_revive_grace_timer")) <= 0.0
			var not_immune := not (_manifest_immune_peers.has(pid) and _is_player_hiding(p))
			if pid > 0 and state_ok and grace_ok and not_immune:
				alive_by_pid[pid] = p

		var to_erase: Array = []
		for pid_key in _staring_peers.keys():
			var pid := int(pid_key)
			var last_t := float(_staring_peers[pid_key])
			if (not alive_by_pid.has(pid)) or (_anim_time - last_t > STARE_HEARTBEAT_TIMEOUT):
				to_erase.append(pid_key)
		for k in to_erase:
			_staring_peers.erase(k)

		if _ever_spotted and _staring_peers.is_empty():
			_vanish_after_stare()
			return

	# Face the nearest staring player (or nearest alive player if not yet spotted)
	var face_target: Node3D = _pick_face_target()
	if face_target and is_instance_valid(face_target):
		var to_target := face_target.global_position - global_position
		to_target.y = 0.0
		if to_target.length_squared() > 0.001:
			var dir := to_target.normalized()
			var target_yaw := atan2(-dir.x, -dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * (8.0 if is_chasing else 3.5), 0.0, 1.0))

	if not _ever_spotted:
		_unseen_timer -= delta
		if _unseen_timer <= 0.0:
			_vanish_after_stare()


func _pick_face_target() -> Node3D:
	var players := _get_player_nodes()
	var best: Node3D = null
	var best_dist := INF
	for p in players:
		if p.get("life_state") != null and int(p.get("life_state")) != 0:
			continue
		var pid := _resolve_player_peer_id(p)
		if _manifest_immune_peers.has(pid) and _is_player_hiding(p):
			continue
		if not _staring_peers.has(pid) and _is_player_hiding(p):
			continue
		if not _staring_peers.is_empty() and not _staring_peers.has(pid):
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_dist:
			best_dist = d
			best = p
	return best


func _get_player_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for n in get_tree().get_nodes_in_group("players"):
		if n is Node3D and is_instance_valid(n):
			out.append(n)
	if out.is_empty() and get_tree().current_scene:
		var p_root := get_tree().current_scene.get_node_or_null("Players")
		if p_root:
			for c in p_root.get_children():
				if c is Node3D and is_instance_valid(c):
					out.append(c)
	return out


func _is_spot_indoor(pos: Vector3) -> bool:
	return (pos.x >= -7.0 and pos.x <= 39.6 and pos.z >= -10.6 and pos.z <= 22.9) or (pos.x >= 27.3 and pos.x <= 39.6 and pos.z >= -14.8 and pos.z <= -10.6)


func _manifest_at_random_spot() -> void:
	var players := _get_player_nodes()
	var indoor_candidates: Array[int] = []
	var outdoor_candidates: Array[int] = []
	var fallback: Array[int] = []
	var any_player_indoor := false
	for p in players:
		if p.get("life_state") != null and int(p.get("life_state")) != 0:
			continue
		if _is_player_hiding(p):
			continue
		if _is_spot_indoor(p.global_position):
			any_player_indoor = true
			break

	for i: int in range(SPAWN_SPOTS.size()):
		if i == _last_spot_idx and SPAWN_SPOTS.size() > 1:
			continue
		var spot := SPAWN_SPOTS[i]
		var min_d := INF
		var any_alive := false
		for p in players:
			if p.get("life_state") != null and int(p.get("life_state")) != 0:
				continue
			if p.get("is_hiding") != null and bool(p.get("is_hiding")):
				continue
			any_alive = true
			min_d = minf(min_d, spot.distance_to(p.global_position))
		if not any_alive:
			fallback.append(i)
		elif min_d >= MIN_SPAWN_PLAYER_DIST:
			fallback.append(i)
			if min_d <= MAX_SPAWN_PLAYER_DIST:
				if _is_spot_indoor(spot):
					indoor_candidates.append(i)
				else:
					outdoor_candidates.append(i)

	var candidates: Array[int] = []
	if any_player_indoor and not indoor_candidates.is_empty():
		if outdoor_candidates.is_empty() or randf() < 0.78:
			candidates = indoor_candidates
		else:
			candidates = outdoor_candidates
	else:
		candidates = indoor_candidates + outdoor_candidates

	var pool := candidates if not candidates.is_empty() else fallback
	if pool.is_empty():
		pool = [0]
	var chosen := int(pool[randi() % pool.size()])
	_last_spot_idx = chosen
	_last_manifest_was_corner_ambush = false
	_manifest_at_position(SPAWN_SPOTS[chosen], null)


func _manifest_at_position(world_pos: Vector3, preferred_target: Node3D = null) -> void:
	global_position = world_pos
	_staring_peers.clear()
	_manifest_immune_peers.clear()
	for p in _get_player_nodes():
		var pid := _resolve_player_peer_id(p)
		if pid > 0 and _is_player_hiding(p):
			_manifest_immune_peers[pid] = true
	_ever_spotted = false
	_is_stalking = false
	_stalk_timer = 0.0
	_corner_probe_accum = 0.0
	_corner_states.clear()
	_unseen_timer = randf_range(UNSEEN_LIFETIME_MIN, UNSEEN_LIFETIME_MAX)
	is_manifested = true
	_set_chasing(false)
	var face_p: Node3D = preferred_target if (preferred_target and is_instance_valid(preferred_target)) else _pick_face_target()
	if face_p:
		var to_p := face_p.global_position - global_position
		to_p.y = 0.0
		if to_p.length_squared() > 0.001:
			var d := to_p.normalized()
			rotation.y = atan2(-d.x, -d.z)
	_apply_visibility_and_audio()
	_broadcast_state()


func _vanish_after_stare() -> void:
	var was_spotted := _ever_spotted
	_staring_peers.clear()
	_manifest_immune_peers.clear()
	_ever_spotted = false
	is_manifested = false
	_set_chasing(false)
	var cd := randf_range(SPOTTED_COOLDOWN_MIN, SPOTTED_COOLDOWN_MAX) if was_spotted else randf_range(APPEAR_COOLDOWN_MIN, APPEAR_COOLDOWN_MAX)
	_enter_cooldown(cd)
	_apply_visibility_and_audio()
	_broadcast_state()


func _enter_cooldown(seconds: float) -> void:
	_cooldown_timer = maxf(seconds, 1.0)
	_manifest_immune_peers.clear()
	is_manifested = false
	_is_stalking = false
	_stalk_timer = 0.0
	_corner_probe_accum = 0.0
	_corner_states.clear()


func _is_player_eligible(p: Node3D) -> bool:
	if p == null or not is_instance_valid(p):
		return false
	if p.get("life_state") != null and int(p.get("life_state")) != 0:
		return false
	if p.get("is_hiding") != null and bool(p.get("is_hiding")):
		return false
	if p.get("_revive_grace_timer") != null and float(p.get("_revive_grace_timer")) > 0.0:
		return false
	if p.has_method("is_seated_in_car") and bool(p.call("is_seated_in_car")):
		return false
	return true


func _get_player_forward_xz(p: Node3D) -> Vector3:
	var cam := p.get("camera_3d") as Node3D
	var fwd: Vector3 = -cam.global_transform.basis.z if (cam and is_instance_valid(cam)) else -p.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		fwd = -p.global_transform.basis.z
		fwd.y = 0.0
	if fwd.length_squared() < 0.0001:
		return Vector3.FORWARD
	return fwd.normalized()


func _get_player_rids(players: Array[Node3D]) -> Array[RID]:
	var rids: Array[RID] = [get_rid()]
	for p in players:
		if p is CollisionObject3D and is_instance_valid(p):
			rids.append((p as CollisionObject3D).get_rid())
	return rids


func _is_pontianak_chasing_near(world_pos: Vector3) -> bool:
	for n in get_tree().get_nodes_in_group("pontianak"):
		if n is Node3D and is_instance_valid(n):
			if bool(n.get("is_active")) and bool(n.get("is_chasing")):
				if (n as Node3D).global_position.distance_to(world_pos) <= PONTIANAK_SAFE_DIST:
					return true
	return false


func _ray_wall_dist(space_state: PhysicsDirectSpaceState3D, origin: Vector3, dir_xz: Vector3, max_dist: float, exclude_rids: Array[RID]) -> float:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir_xz * max_dist, 1, exclude_rids)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit := space_state.intersect_ray(query)
	if hit.is_empty():
		return max_dist + 1.0
	return origin.distance_to(hit["position"] as Vector3)


func _is_trapped_corner(space_state: PhysicsDirectSpaceState3D, pos: Vector3, fwd: Vector3, exclude_rids: Array[RID]) -> bool:
	var origin := pos + Vector3(0.0, 1.15, 0.0)
	var hit_f := _ray_wall_dist(space_state, origin, fwd, CORNER_FRONT_WALL_DIST, exclude_rids) <= CORNER_FRONT_WALL_DIST
	var hit_fl := _ray_wall_dist(space_state, origin, fwd.rotated(Vector3.UP, deg_to_rad(45.0)), CORNER_DIAG_WALL_DIST, exclude_rids) <= CORNER_DIAG_WALL_DIST
	var hit_fr := _ray_wall_dist(space_state, origin, fwd.rotated(Vector3.UP, deg_to_rad(-45.0)), CORNER_DIAG_WALL_DIST, exclude_rids) <= CORNER_DIAG_WALL_DIST
	var hit_l := _ray_wall_dist(space_state, origin, fwd.rotated(Vector3.UP, deg_to_rad(90.0)), CORNER_SIDE_WALL_DIST, exclude_rids) <= CORNER_SIDE_WALL_DIST
	var hit_r := _ray_wall_dist(space_state, origin, fwd.rotated(Vector3.UP, deg_to_rad(-90.0)), CORNER_SIDE_WALL_DIST, exclude_rids) <= CORNER_SIDE_WALL_DIST
	if not ((hit_f or (hit_fl and hit_fr)) and (hit_l or hit_r)):
		return false
	return _ray_wall_dist(space_state, origin, -fwd, CORNER_BACK_MIN_DIST + 0.45, exclude_rids) >= CORNER_BACK_MIN_DIST + 0.45


func _find_behind_ambush_position(space_state: PhysicsDirectSpaceState3D, target_p: Node3D, anchor_fwd: Vector3, current_fwd: Vector3, all_players: Array[Node3D], exclude_rids: Array[RID]) -> Variant:
	var p_pos := target_p.global_position
	var origin := p_pos + Vector3(0.0, 1.15, 0.0)
	var angle_offsets: Array[float] = [0.0, 15.0, -15.0, 28.0, -28.0]
	var cardinal_dirs: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]

	for offset_deg: float in angle_offsets:
		var back_dir := (-anchor_fwd).rotated(Vector3.UP, deg_to_rad(offset_deg)).normalized()
		# Ensure the spawn point is strictly outside the target player's current forward view
		if current_fwd.dot(back_dir) >= 0.05:
			continue
		var wall_d := _ray_wall_dist(space_state, origin, back_dir, CORNER_BACK_MAX_DIST + 0.55, exclude_rids)
		var usable_max := minf(wall_d - 0.55, CORNER_BACK_MAX_DIST)
		if usable_max < CORNER_BACK_MIN_DIST:
			continue
		var dist := usable_max if usable_max <= CORNER_BACK_MIN_DIST + 0.05 else randf_range(CORNER_BACK_MIN_DIST, usable_max)
		var cand_xz := p_pos + back_dir * dist

		# Verify local side clearance so we do not clip walls, closed doors, beds, or the car
		var side_origin := Vector3(cand_xz.x, origin.y, cand_xz.z)
		var blocked := false
		for c_dir: Vector3 in cardinal_dirs:
			if _ray_wall_dist(space_state, side_origin, c_dir, 0.45, exclude_rids) <= 0.45:
				blocked = true
				break
		if blocked:
			continue

		# Snap cleanly onto valid floor geometry at similar elevation
		var down_query := PhysicsRayQueryParameters3D.create(
			Vector3(cand_xz.x, p_pos.y + 1.2, cand_xz.z),
			Vector3(cand_xz.x, p_pos.y - 1.5, cand_xz.z),
			1,
			exclude_rids
		)
		down_query.collide_with_areas = false
		down_query.collide_with_bodies = true
		var down_hit := space_state.intersect_ray(down_query)
		if down_hit.is_empty():
			continue
		var floor_y := (down_hit["position"] as Vector3).y
		if absf(floor_y - p_pos.y) > 0.75:
			continue
		var cand := Vector3(cand_xz.x, floor_y + 0.05, cand_xz.z)

		# Prevent popping in within another alive player's line of sight
		var visible_to_other := false
		for other in all_players:
			if other == target_p or not _is_player_eligible(other):
				continue
			var to_cand := cand - other.global_position
			to_cand.y = 0.0
			if to_cand.length_squared() < 2.25:
				visible_to_other = true
				break
			var other_fwd := _get_player_forward_xz(other)
			if other_fwd.dot(to_cand.normalized()) > 0.25:
				var eye_from := other.global_position + Vector3(0.0, 1.55, 0.0)
				var chest_to := cand + Vector3(0.0, 1.35, 0.0)
				var vis_query := PhysicsRayQueryParameters3D.create(eye_from, chest_to, 1, exclude_rids)
				vis_query.collide_with_areas = false
				vis_query.collide_with_bodies = true
				if space_state.intersect_ray(vis_query).is_empty():
					visible_to_other = true
					break
		if visible_to_other:
			continue

		return cand

	return null


func _update_corner_tracking_and_ambush(dt: float, allow_trigger: bool, force_roll: bool = false) -> bool:
	var w3d := get_world_3d()
	if w3d == null:
		return false
	var space_state := w3d.direct_space_state
	if space_state == null:
		return false

	var players := _get_player_nodes()
	var exclude_rids := _get_player_rids(players)
	var eligible_pids: Dictionary = {}

	for p in players:
		if not _is_player_eligible(p):
			continue
		var pid := _resolve_player_peer_id(p)
		if pid <= 0:
			continue
		eligible_pids[pid] = true

		if _is_pontianak_chasing_near(p.global_position):
			if _corner_states.has(pid):
				var reset_st := _corner_states[pid] as Dictionary
				reset_st["in_corner"] = false
				reset_st["dwell"] = 0.0
			continue

		if not _corner_states.has(pid):
			_corner_states[pid] = {
				"in_corner": false,
				"dwell": 0.0,
				"anchor_fwd": Vector3.FORWARD,
				"anchor_pos": Vector3.ZERO,
				"retry_until": 0.0,
			}
		var st := _corner_states[pid] as Dictionary
		var fwd := _get_player_forward_xz(p)
		var pos := p.global_position

		if not bool(st["in_corner"]):
			if _is_trapped_corner(space_state, pos, fwd, exclude_rids):
				st["in_corner"] = true
				st["dwell"] = dt
				st["anchor_fwd"] = fwd
				st["anchor_pos"] = pos
		else:
			var anchor_pos := st["anchor_pos"] as Vector3
			var anchor_fwd := st["anchor_fwd"] as Vector3
			if pos.distance_to(anchor_pos) > CORNER_ANCHOR_MAX_DRIFT:
				st["in_corner"] = false
				st["dwell"] = 0.0
				continue

			var turn_deg := rad_to_deg(acos(clampf(fwd.dot(anchor_fwd), -1.0, 1.0)))
			if turn_deg < CORNER_TURN_MIN_DEG:
				if _is_trapped_corner(space_state, pos, anchor_fwd, exclude_rids):
					st["dwell"] = float(st["dwell"]) + dt
					st["anchor_pos"] = pos
				else:
					st["in_corner"] = false
					st["dwell"] = 0.0
			elif turn_deg <= CORNER_TURN_MAX_DEG and float(st["dwell"]) >= CORNER_DWELL_MIN:
				if allow_trigger and _anim_time >= float(st["retry_until"]):
					var spot_var: Variant = _find_behind_ambush_position(space_state, p, anchor_fwd, fwd, players, exclude_rids)
					if spot_var != null:
						if force_roll or randf() < CORNER_AMBUSH_CHANCE:
							_last_manifest_was_corner_ambush = true
							_manifest_at_position(spot_var as Vector3, p)
							return true
						else:
							st["retry_until"] = _anim_time + CORNER_RETRY_COOLDOWN
			elif turn_deg > CORNER_TURN_MAX_DEG:
				st["in_corner"] = false
				st["dwell"] = 0.0

	var stale_pids: Array = []
	for pid_key in _corner_states.keys():
		if not eligible_pids.has(int(pid_key)):
			stale_pids.append(pid_key)
	for k in stale_pids:
		_corner_states.erase(k)

	return false


func _apply_visibility_and_audio() -> void:
	visible = is_active and (cutscene_controlled or is_manifested)
	if not audio_player:
		return
	if visible and not cutscene_controlled:
		var target_stream := sfx_chase if is_chasing else sfx_hum
		if audio_player.stream != target_stream:
			audio_player.stream = target_stream
			if target_stream is AudioStreamWAV:
				target_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		audio_player.volume_db = -1.0 if is_chasing else -9.0
		if not audio_player.playing:
			audio_player.play()
	else:
		if audio_player.playing:
			audio_player.stop()


func _set_chasing(chasing: bool) -> void:
	if is_chasing == chasing:
		return
	is_chasing = chasing
	if chasing and is_manifested and not cutscene_controlled:
		if _scare_player and sfx_jumpscare:
			_scare_player.play()
		jumpscare_triggered.emit(global_position)
	_apply_visibility_and_audio()


func _broadcast_state() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_sync_state.rpc(global_position, rotation.y, is_chasing, is_active, is_manifested)


func _update_visual_transition(delta: float, snap_blend: bool = false, hop_h: float = 0.0) -> void:
	var target_blend := 1.0 if is_chasing else 0.0
	if snap_blend and is_chasing and _blood_blend < 0.75:
		_blood_blend = move_toward(_blood_blend, target_blend, maxf(delta * 4.5, 0.05))
	else:
		_blood_blend = move_toward(_blood_blend, target_blend, delta * 2.4)

	for mat in _shroud_mats:
		mat.set_shader_parameter("blood_blend", _blood_blend)
		mat.set_shader_parameter("sway_strength", lerpf(0.016, 0.038, _blood_blend))
		mat.set_shader_parameter("sway_speed", lerpf(1.8, 4.2, _blood_blend))
		mat.set_shader_parameter("stream_back", lerpf(0.0, 0.06, _blood_blend))

	for mat in _static_shroud_mats:
		mat.set_shader_parameter("blood_blend", _blood_blend)

	if _face_mat:
		_face_mat.set_shader_parameter("blood_blend", _blood_blend)

	if _eye_mat:
		_eye_mat.emission_enabled = true
		_eye_mat.emission = Color(0.42, 0.44, 0.39).lerp(Color(0.45, 0.04, 0.03), _blood_blend)
		_eye_mat.emission_energy_multiplier = lerpf(0.14, 0.48, _blood_blend)

	if visual_root:
		if _is_moving_hop and hop_h > 0.005:
			var p := _hop_phase
			if p < 0.20:
				# Crouch/coil on the ground before springing forward
				var coil_u := sin((p / 0.20) * PI)
				visual_root.position.y = 0.0
				visual_root.scale = Vector3(1.0 + 0.08 * coil_u, 1.0 - 0.14 * coil_u, 1.0 + 0.08 * coil_u)
				var crouch_x := deg_to_rad(8.0) * coil_u
				visual_root.rotation = Vector3(lerpf(visual_root.rotation.x, crouch_x, clampf(delta * 18.0, 0.0, 1.0)), 0.0, 0.0)
			else:
				# Parabolic airborne leap with aggressive forward pitch tilt & eerie roll wobble
				var air_u := clampf((p - 0.20) / 0.80, 0.0, 1.0)
				var arc_y := sin(air_u * PI) * hop_h
				var stretch_u := sin(air_u * PI)
				visual_root.position.y = arc_y
				visual_root.scale = Vector3(1.0 - 0.05 * stretch_u, 1.0 + 0.08 * stretch_u, 1.0 - 0.05 * stretch_u)
				var pitch_max := deg_to_rad(-22.0) if is_chasing else deg_to_rad(-12.0)
				var target_pitch := lerpf(pitch_max, deg_to_rad(5.0), air_u)
				var roll_wobble := sin(_anim_time * 11.0) * deg_to_rad(5.0 if is_chasing else 2.5) * stretch_u
				visual_root.rotation = Vector3(target_pitch, 0.0, roll_wobble)
		else:
			visual_root.position.y = 0.0
			visual_root.scale = visual_root.scale.lerp(Vector3.ONE, clampf(delta * 12.0, 0.0, 1.0))
			var idle_sway_z := sin(_anim_time * 1.4) * deg_to_rad(1.8)
			visual_root.rotation = visual_root.rotation.lerp(Vector3(0.0, 0.0, idle_sway_z), clampf(delta * 10.0, 0.0, 1.0))

	# Uncontrollable jerky dead-neck head twitching
	_head_twitch_timer -= delta
	if _head_twitch_timer <= 0.0:
		if is_chasing:
			_head_twitch_timer = randf_range(0.05, 0.16)
			_head_twitch_target = Vector3(
				deg_to_rad(randf_range(-16.0, 18.0)),
				deg_to_rad(randf_range(-20.0, 20.0)),
				deg_to_rad(randf_range(-26.0, 26.0))
			)
		else:
			_head_twitch_timer = randf_range(0.22, 0.90)
			if randf() < 0.72:
				_head_twitch_target = Vector3(
					deg_to_rad(randf_range(-8.0, 10.0)),
					deg_to_rad(randf_range(-10.0, 10.0)),
					deg_to_rad(randf_range(-16.0, 16.0))
				)
			else:
				_head_twitch_target = Vector3.ZERO

	var twitch_lerp := 26.0 if is_chasing else 16.0
	_head_twitch_current = _head_twitch_current.lerp(_head_twitch_target, clampf(delta * twitch_lerp, 0.0, 1.0))
	if not is_chasing:
		_head_twitch_target = _head_twitch_target.lerp(Vector3.ZERO, clampf(delta * 4.5, 0.0, 1.0))

	if _head_group:
		var tremor_amp := 0.042 if is_chasing else 0.012
		var tremor_spd := 42.0 if is_chasing else 22.0
		var tremor := Vector3(
			sin(_anim_time * tremor_spd) * tremor_amp,
			cos(_anim_time * (tremor_spd * 1.17)) * tremor_amp,
			sin(_anim_time * (tremor_spd * 0.89)) * tremor_amp * 1.3
		)
		var base_head := Vector3(deg_to_rad(5.0), 0.0, deg_to_rad(7.0))
		_head_group.rotation = base_head + _head_twitch_current + tremor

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
		sin(_anim_time * 47.0) * (0.045 if is_chasing else 0.010),
		cos(_anim_time * 53.0) * (0.045 if is_chasing else 0.010)
	)
	for i in range(_eye_pivots.size()):
		var ep := _eye_pivots[i]
		if is_instance_valid(ep):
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
func _sync_state(pos: Vector3, yaw: float, chasing: bool, active: bool, manifested: bool = false) -> void:
	if active != is_active:
		is_active = active
	if manifested != is_manifested:
		is_manifested = manifested
	global_position = global_position.lerp(pos, 0.45)
	rotation.y = lerp_angle(rotation.y, yaw, 0.45)
	_set_chasing(chasing)
	_apply_visibility_and_audio()


const AUDIO_BANK := preload("res://scripts/audio_bank.gd")

func _setup_audio() -> void:
	sfx_hum = AUDIO_BANK.load_sound("sfx_pocong_lurk", true)
	sfx_chase = AUDIO_BANK.load_sound("sfx_pocong_stare", true)
	sfx_jumpscare = AUDIO_BANK.load_sound("sfx_pocong_jumpscare", false)
	sfx_hop_thud = AUDIO_BANK.load_sound("sfx_pocong_hop", false)
	if sfx_hop_thud == null:
		sfx_hop_thud = _make_hop_thud_wav()

	var enemies_bus := AUDIO_BANK.resolve_bus(&"Enemies")

	audio_player = AudioStreamPlayer3D.new()
	audio_player.name = "PocongAudio3D"
	audio_player.bus = enemies_bus
	audio_player.stream = sfx_hum
	audio_player.unit_size = 5.5
	audio_player.max_distance = 26.0
	audio_player.volume_db = -9.0
	audio_player.position = Vector3(0.0, 1.5, 0.0)
	add_child(audio_player)

	_scare_player = AudioStreamPlayer3D.new()
	_scare_player.name = "PocongScare3D"
	_scare_player.bus = enemies_bus
	_scare_player.stream = sfx_jumpscare
	_scare_player.unit_size = 7.0
	_scare_player.max_distance = 26.0
	_scare_player.volume_db = 0.0
	_scare_player.position = Vector3(0.0, 1.6, 0.0)
	add_child(_scare_player)

	_thud_player = AudioStreamPlayer3D.new()
	_thud_player.name = "PocongHopThud3D"
	_thud_player.bus = enemies_bus
	_thud_player.stream = sfx_hop_thud
	_thud_player.unit_size = 5.0
	_thud_player.max_distance = 20.0
	_thud_player.volume_db = -4.0
	add_child(_thud_player)


func _make_hop_thud_wav() -> AudioStreamWAV:
	var mix_rate := 22050
	var count := int(mix_rate * 0.16)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var sec := float(i) / float(mix_rate)
		var thump := sin(sec * TAU * lerpf(98.0, 34.0, minf(sec / 0.09, 1.0))) * exp(-sec * 24.0)
		data.encode_s16(i * 2, clampi(int(thump * 20000.0), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.data = data
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	return wav


func _make_shroud_part_mat(cloth_tex: Texture2D, part_offset: Vector3, part_scale: Vector3, sway_str: float, mesh_h: float, is_static: bool, base_tint: Color = Color(0.90, 0.89, 0.84, 1.0)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GHOST_CLOTH_SHADER
	mat.set_shader_parameter("base_color", base_tint)
	mat.set_shader_parameter("blood_color", Color(0.28, 0.015, 0.02, 1.0))
	mat.set_shader_parameter("blood_blend", 0.0)
	mat.set_shader_parameter("sway_strength", sway_str)
	mat.set_shader_parameter("stream_back", 0.0)
	mat.set_shader_parameter("mesh_height", mesh_h)
	mat.set_shader_parameter("continuous_shroud", true)
	mat.set_shader_parameter("part_offset", part_offset)
	mat.set_shader_parameter("part_scale", part_scale)
	if cloth_tex:
		mat.set_shader_parameter("cloth_tex", cloth_tex)
		mat.set_shader_parameter("use_textures", true)
	if is_static:
		_static_shroud_mats.append(mat)
	else:
		_shroud_mats.append(mat)
	return mat


static func _get_or_build_pocong_face_normal() -> Texture2D:
	if _cached_face_normal != null:
		return _cached_face_normal
	var sz := 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RF)
	for y in range(sz):
		var v := float(y) / float(sz)
		for x in range(sz):
			var u := float(x) / float(sz)
			var lump := 0.50 + 0.20 * sin(u * 21.0 + sin(v * 13.0) * 1.4) * cos(v * 19.0)
			var craters := 0.14 * sin(u * 43.0 + v * 29.0) + 0.10 * cos(u * 61.0 - v * 53.0)
			var vertical_fissures := 0.08 * sin(u * 52.0 + sin(v * 9.0) * 2.5)
			var h := clampf(lump + craters + vertical_fissures, 0.0, 1.0)
			img.set_pixel(x, y, Color(h, h, h, 1.0))
	img.bump_map_to_normal_map(4.2)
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
	add_child(visual_root)

	var cloth_tex := _load_disk_texture("res://assets/characters/pontianak_cloth.png")

	var face_normal_tex := _get_or_build_pocong_face_normal()
	var face_sh := Shader.new()
	face_sh.code = """shader_type spatial;
render_mode depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal;
uniform float blood_blend : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_pos;

void vertex() {
	v_pos = VERTEX;
}

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453123);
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
	// Object-space coordinates scaled to front face (-Z front) with zero UV pole distortion
	vec2 f_uv = v_pos.xy * 11.0;
	float n1 = vnoise(f_uv * 2.1 + vec2(1.7, 3.3));
	float n2 = vnoise(f_uv * 5.2 + vec2(7.1, 2.4));
	float n3 = vnoise(f_uv * 11.5);
	float rot_noise = n1 * 0.55 + n2 * 0.30 + n3 * 0.15;

	// Grim gray-olive cadaver base mottled with gangrene & dark bruising
	vec3 corpse_ash = vec3(0.18, 0.19, 0.145);
	vec3 corpse_green = vec3(0.095, 0.115, 0.070);
	vec3 bruise_plum = vec3(0.085, 0.032, 0.038);
	vec3 rot_black = vec3(0.015, 0.010, 0.012);
	vec3 raw_gore = vec3(0.24, 0.012, 0.014);

	vec3 col = mix(corpse_ash, corpse_green, smoothstep(0.28, 0.72, rot_noise));
	col = mix(col, bruise_plum, smoothstep(0.45, 0.78, n2 * 0.65 + n3 * 0.35) * 0.75);

	// Organic anatomical hollows (no floating oval geometry stickers)
	vec2 lp = v_pos.xy;
	float wob = (rot_noise - 0.5) * 0.018;

	// Deep blackened eye socket hollows + dark tear/ichor trails down cheeks
	float d_eye_l = length((lp - vec2(-0.042, 0.020)) * vec2(0.82, 1.08)) + wob;
	float d_eye_r = length((lp - vec2(0.042, 0.016)) * vec2(0.82, 1.08)) + wob;
	float eye_hollow = max(1.0 - smoothstep(0.018, 0.048, d_eye_l), 1.0 - smoothstep(0.018, 0.048, d_eye_r));
	float tear_l = (1.0 - smoothstep(0.004, 0.022, abs(lp.x + 0.042 + wob * 0.4))) * smoothstep(0.020, -0.010, lp.y) * smoothstep(-0.075, -0.025, lp.y);
	float tear_r = (1.0 - smoothstep(0.004, 0.020, abs(lp.x - 0.042 + wob * 0.4))) * smoothstep(0.016, -0.012, lp.y) * smoothstep(-0.070, -0.020, lp.y);
	col = mix(col, rot_black, clamp(eye_hollow * 0.94, 0.0, 1.0));
	col = mix(col, vec3(0.07, 0.008, 0.010), clamp((tear_l + tear_r) * 0.85, 0.0, 1.0));

	// Sunken cheekbone hollows + collapsed dark nose bridge shadow
	float cheek_l = 1.0 - smoothstep(0.018, 0.056, length((lp - vec2(-0.068, -0.028)) * vec2(1.2, 0.75)) + wob);
	float cheek_r = 1.0 - smoothstep(0.018, 0.056, length((lp - vec2(0.068, -0.028)) * vec2(1.2, 0.75)) + wob);
	float nose_dark = 1.0 - smoothstep(0.008, 0.026, length((lp - vec2(0.0, -0.014)) * vec2(1.3, 0.85)) + wob * 0.5);
	col = mix(col, rot_black * 1.4, clamp((cheek_l + cheek_r) * 0.70 + nose_dark * 0.88, 0.0, 1.0));

	// Sealed blackened/cracked mouth smear across lower face
	float mouth_band = 1.0 - smoothstep(0.005, 0.022, length((lp - vec2(0.0, -0.052)) * vec2(0.42, 1.45)) + wob * 0.5);
	float crack_lines = 1.0 - smoothstep(0.0, 0.08, abs(fract(lp.x * 58.0 + n2 * 0.5) - 0.5));
	col = mix(col, vec3(0.05, 0.006, 0.008), clamp(mouth_band * (0.78 + crack_lines * 0.22), 0.0, 1.0));

	// Signature torn rotting left-cheek wound + forehead necrotic ulcer painted seamlessly on skull
	vec2 wp = lp - vec2(-0.052, -0.032);
	float wound_rot = (wp.x * 0.78 + wp.y * 0.62);
	float wound_perp = (-wp.x * 0.62 + wp.y * 0.78);
	float wound_core = 1.0 - smoothstep(0.004, 0.016, length(vec2(wound_rot * 2.2, wound_perp * 0.52)) + wob * 0.6);
	float wound_edge = 1.0 - smoothstep(0.012, 0.028, length(vec2(wound_rot * 2.2, wound_perp * 0.52)) + wob * 0.7);
	float ulcer_spot = smoothstep(0.68, 0.82, rot_noise + (1.0 - smoothstep(0.02, 0.07, length(lp - vec2(0.025, 0.068)))) * 0.35);

	col = mix(col, rot_black, clamp(ulcer_spot * 0.82 + wound_edge * 0.70, 0.0, 1.0));
	col = mix(col, raw_gore, clamp(wound_core * 0.96, 0.0, 1.0));

	// Fine necrotic skin cracks + fresh oozing crimson blood when spotted (blood_blend)
	float fissure_wave = abs(fract(f_uv.x * 1.4 + n1 * 0.9 + f_uv.y * 0.6) - 0.5);
	float fissure = (1.0 - smoothstep(0.0, 0.08, fissure_wave)) * smoothstep(0.42, 0.76, n1);
	col = mix(col, rot_black, fissure * 0.72);

	float blood_seep = clamp((eye_hollow * 0.55 + mouth_band * 0.85 + wound_edge * 0.85 + tear_l + tear_r + fissure * 0.9) * blood_blend, 0.0, 1.0);
	col = mix(col, raw_gore, blood_seep * 0.90);

	float wetness = clamp(wound_core * 0.90 + mouth_band * 0.55 + tear_l + tear_r + blood_seep * 0.92, 0.0, 1.0);
	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.18, wetness);
	SPECULAR = mix(0.08, 0.46, wetness);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 2.6;
}
"""
	_face_mat = ShaderMaterial.new()
	_face_mat.shader = face_sh
	_face_mat.set_shader_parameter("normal_tex", face_normal_tex)
	_face_mat.set_shader_parameter("blood_blend", 0.0)

	var mat_clot := StandardMaterial3D.new()
	mat_clot.albedo_color = Color(0.08, 0.010, 0.012)
	mat_clot.roughness = 0.45

	var mat_socket := StandardMaterial3D.new()
	mat_socket.albedo_color = Color(0.014, 0.009, 0.012)
	mat_socket.roughness = 1.0

	var mat_bone := StandardMaterial3D.new()
	mat_bone.albedo_color = Color(0.46, 0.41, 0.30)
	mat_bone.roughness = 0.55

	var mat_cotton := StandardMaterial3D.new()
	mat_cotton.albedo_color = Color(0.68, 0.61, 0.52)
	mat_cotton.roughness = 0.98

	_eye_mat = StandardMaterial3D.new()
	_eye_mat.albedo_color = Color(0.05, 0.02, 0.02)
	_eye_mat.emission_enabled = true
	_eye_mat.emission = Color(0.32, 0.34, 0.28)
	_eye_mat.emission_energy_multiplier = 0.12

	_shroud_mats.clear()
	_static_shroud_mats.clear()
	var mat_lower_shroud := _make_shroud_part_mat(cloth_tex, Vector3(0.0, 0.48, 0.0), Vector3.ONE, 0.018, 0.92, false)
	var mat_torso_shroud := _make_shroud_part_mat(cloth_tex, Vector3(0.0, 1.24, 0.0), Vector3.ONE, 0.0, 0.64, true)
	var mat_shoulder_shroud := _make_shroud_part_mat(cloth_tex, Vector3(0.0, 1.59, 0.0), Vector3.ONE, 0.0, 0.10, true)
	var mat_hood_back_shroud := _make_shroud_part_mat(cloth_tex, Vector3(0.0, 1.775, 0.025), Vector3(0.95, 1.08, 0.90), 0.0, 0.29, true)
	var mat_hood_chin_shroud := _make_shroud_part_mat(cloth_tex, Vector3(0.0, 1.655, 0.008), Vector3(0.94, 0.80, 0.94), 0.0, 0.15, true)
	var mat_knot_shroud := _make_shroud_part_mat(cloth_tex, Vector3(0.0, 2.01, 0.02), Vector3.ONE, 0.0, 0.22, true)

	# 1. Bound Lower Shroud (ankles to waist, tightly tapered at feet)
	var lower := MeshInstance3D.new()
	var lower_m := CylinderMesh.new()
	lower_m.top_radius = 0.205
	lower_m.bottom_radius = 0.115
	lower_m.height = 0.92
	lower_m.radial_segments = 16
	lower_m.rings = 6
	lower.mesh = lower_m
	lower.material_override = mat_lower_shroud
	lower.position = Vector3(0.0, 0.48, 0.0)
	visual_root.add_child(lower)

	# 2. Bound Upper Torso Shroud (cocooning bound arms tightly inside)
	var torso := MeshInstance3D.new()
	var torso_m := CylinderMesh.new()
	torso_m.top_radius = 0.165
	torso_m.bottom_radius = 0.210
	torso_m.height = 0.64
	torso_m.radial_segments = 16
	torso.mesh = torso_m
	torso.material_override = mat_torso_shroud
	torso.position = Vector3(0.0, 1.24, 0.0)
	visual_root.add_child(torso)

	# Tapered shrouded shoulder collar dome
	var shoulder_dome := MeshInstance3D.new()
	var sd_m := CylinderMesh.new()
	sd_m.top_radius = 0.125
	sd_m.bottom_radius = 0.165
	sd_m.height = 0.10
	sd_m.radial_segments = 16
	shoulder_dome.mesh = sd_m
	shoulder_dome.material_override = mat_shoulder_shroud
	shoulder_dome.position = Vector3(0.0, 1.59, 0.0)
	visual_root.add_child(shoulder_dome)

	# Slim dirty kain kafan cloth strip bindings (ankles, knees, waist, neck) matching the shroud
	for tie_spec in [
		[0.14, 0.131, false],
		[0.52, 0.169, false],
		[0.94, 0.213, true],
		[1.61, 0.130, true],
	]:
		var tie_y: float = float(tie_spec[0])
		var tie_r: float = float(tie_spec[1])
		var tie_static: bool = bool(tie_spec[2])
		var tie := MeshInstance3D.new()
		var tie_m := CylinderMesh.new()
		tie_m.top_radius = tie_r
		tie_m.bottom_radius = tie_r
		tie_m.height = 0.017
		tie_m.radial_segments = 16
		tie.mesh = tie_m
		tie.material_override = _make_shroud_part_mat(cloth_tex, Vector3(0.0, tie_y, 0.0), Vector3.ONE, 0.0 if tie_static else 0.018, 0.017, tie_static, Color(0.74, 0.71, 0.64, 1.0))
		tie.position = Vector3(0.0, tie_y, 0.0)
		visual_root.add_child(tie)

	# 3. Articulated Head, Iconic Top-Knot & Signature Rotting Gory Pocong Face (no jaw)
	var head_group := Node3D.new()
	head_group.position = Vector3(0.0, 1.76, -0.02)
	head_group.rotation = Vector3(deg_to_rad(5.0), 0.0, deg_to_rad(7.0))
	visual_root.add_child(head_group)
	_head_group = head_group

	# Tightly wrapped shroud hood leaving only the rotting face oval exposed
	var hood_back := MeshInstance3D.new()
	var hb_m := SphereMesh.new()
	hb_m.radius = 0.142
	hb_m.height = 0.29
	hood_back.mesh = hb_m
	hood_back.material_override = mat_hood_back_shroud
	hood_back.position = Vector3(0.0, 0.015, 0.045)
	hood_back.scale = Vector3(0.95, 1.08, 0.90)
	head_group.add_child(hood_back)

	# Rounded soft chin cloth wrap binding the lower face neatly into the neck shroud
	var hood_chin_wrap := MeshInstance3D.new()
	var hcw_m := SphereMesh.new()
	hcw_m.radius = 0.128
	hcw_m.height = 0.15
	hood_chin_wrap.mesh = hcw_m
	hood_chin_wrap.material_override = mat_hood_chin_shroud
	hood_chin_wrap.position = Vector3(0.0, -0.105, 0.028)
	hood_chin_wrap.scale = Vector3(0.94, 0.80, 0.94)
	head_group.add_child(hood_chin_wrap)

	# Iconic bunched kain kafan top-knot (pocong crown tie)
	var knot := MeshInstance3D.new()
	var knot_m := CylinderMesh.new()
	knot_m.top_radius = 0.095
	knot_m.bottom_radius = 0.034
	knot_m.height = 0.22
	knot_m.radial_segments = 14
	knot.mesh = knot_m
	knot.material_override = mat_knot_shroud
	knot.position = Vector3(0.0, 0.25, 0.04)
	knot.rotation_degrees.z = -6.0
	head_group.add_child(knot)

	var knot_tie := MeshInstance3D.new()
	var kt_m := CylinderMesh.new()
	kt_m.top_radius = 0.045
	kt_m.bottom_radius = 0.045
	kt_m.height = 0.016
	kt_m.radial_segments = 14
	knot_tie.mesh = kt_m
	knot_tie.material_override = _make_shroud_part_mat(cloth_tex, Vector3(0.0, 1.925, 0.02), Vector3.ONE, 0.0, 0.016, true, Color(0.74, 0.71, 0.64, 1.0))
	knot_tie.position = Vector3(0.0, 0.165, 0.04)
	knot_tie.rotation_degrees.z = -6.0
	head_group.add_child(knot_tie)

	# Gaunt, desiccated single-piece rotting skull (bound chin, no separate hinged jaw)
	var skull := MeshInstance3D.new()
	var skull_m := SphereMesh.new()
	skull_m.radius = 0.112
	skull_m.height = 0.255
	skull.mesh = skull_m
	skull.material_override = _face_mat
	skull.position = Vector3(0.0, 0.0, -0.008)
	skull.scale = Vector3(0.76, 1.06, 0.88)
	head_group.add_child(skull)

	var mat_sclera := StandardMaterial3D.new()
	mat_sclera.albedo_color = Color(0.28, 0.27, 0.21)
	mat_sclera.roughness = 0.24
	mat_sclera.metallic_specular = 0.38
	mat_sclera.emission_enabled = true
	mat_sclera.emission = Color(0.05, 0.04, 0.03)
	mat_sclera.emission_energy_multiplier = 0.05

	var mat_iris := StandardMaterial3D.new()
	mat_iris.albedo_color = Color(0.03, 0.015, 0.015)
	mat_iris.roughness = 0.18

	# Deeply recessed dark orbital pits & dim cloudy dead eyeballs inside shadow
	_eye_pivots.clear()
	for side in [-1.0, 1.0]:
		var eye_y := 0.020 + (0.003 if side < 0.0 else -0.002)

		var sock := MeshInstance3D.new()
		var sock_m := SphereMesh.new()
		sock_m.radius = 0.021
		sock_m.height = 0.036
		sock.mesh = sock_m
		sock.material_override = mat_socket
		sock.position = Vector3(side * 0.031, eye_y, -0.094)
		sock.scale = Vector3(1.12, 0.90, 0.36)
		head_group.add_child(sock)

		var eye_pivot := Node3D.new()
		eye_pivot.position = Vector3(side * 0.031, eye_y, -0.095)
		head_group.add_child(eye_pivot)
		_eye_pivots.append(eye_pivot)

		var sclera := MeshInstance3D.new()
		var scl_m := SphereMesh.new()
		scl_m.radius = 0.0122
		scl_m.height = 0.024
		sclera.mesh = scl_m
		sclera.material_override = mat_sclera
		eye_pivot.add_child(sclera)

		var iris := MeshInstance3D.new()
		var iris_m := SphereMesh.new()
		iris_m.radius = 0.0056
		iris_m.height = 0.012
		iris.mesh = iris_m
		iris.material_override = mat_iris
		iris.position = Vector3(0.0, 0.0, -0.0085)
		eye_pivot.add_child(iris)

		var pupil := MeshInstance3D.new()
		var pupil_m := SphereMesh.new()
		pupil_m.radius = 0.0025
		pupil_m.height = 0.005
		pupil.mesh = pupil_m
		pupil.material_override = _eye_mat
		pupil.position = Vector3(0.0, 0.0, -0.0122)
		eye_pivot.add_child(pupil)

	# Protruding blood-stained burial cotton plugs (kapas) from collapsed nostrils
	for side in [-1.0, 1.0]:
		var cotton := MeshInstance3D.new()
		var ct_m := CapsuleMesh.new()
		ct_m.radius = 0.0048
		ct_m.height = 0.020
		cotton.mesh = ct_m
		cotton.material_override = mat_cotton
		cotton.position = Vector3(side * 0.0072, -0.020, -0.104)
		cotton.rotation = Vector3(deg_to_rad(-28.0), 0.0, side * deg_to_rad(-16.0))
		head_group.add_child(cotton)

	# Tightly sealed dark mouth crease recessed into lower skull (no jaw)
	var mouth_slit := MeshInstance3D.new()
	var ms_m := SphereMesh.new()
	ms_m.radius = 0.019
	ms_m.height = 0.007
	mouth_slit.mesh = ms_m
	mouth_slit.material_override = mat_socket
	mouth_slit.position = Vector3(0.0, -0.056, -0.095)
	mouth_slit.scale = Vector3(1.38, 0.42, 0.34)
	head_group.add_child(mouth_slit)

	# Tiny recessed bone sliver peeking through left torn-cheek wound
	var bone_sliver := MeshInstance3D.new()
	var bs_m := CapsuleMesh.new()
	bs_m.radius = 0.0026
	bs_m.height = 0.020
	bone_sliver.mesh = bs_m
	bone_sliver.material_override = mat_bone
	bone_sliver.position = Vector3(-0.043, -0.032, -0.088)
	bone_sliver.rotation = Vector3(deg_to_rad(8.0), deg_to_rad(-28.0), deg_to_rad(52.0))
	bone_sliver.scale = Vector3(1.0, 1.0, 0.40)
	head_group.add_child(bone_sliver)
