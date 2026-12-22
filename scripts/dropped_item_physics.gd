class_name DroppedItemPhysics
extends Node

## Simulates 3D ballistic drop motion, bounce, natural multi-face settling,
## synthesized impact sound, and impact-triggered Pontianak noise alerting on
## a dropped WorldItemPickup or SanityPillsPickup without adding player-blocking
## physics collision.

enum PhysicsState { AIRBORNE, SETTLING, SETTLED }

const GRAVITY: float = 15.5
const MAX_AIR_TIME: float = 4.5
const GROUND_CLEARANCE: float = 0.002

static var _cached_sfx: Dictionary = {}

var item_id: String = ""
var velocity: Vector3 = Vector3.ZERO
var is_silent: bool = false
var has_impacted: bool = false
var is_settled: bool = false
var impact_pos: Vector3 = Vector3.ZERO
var bounce_count: int = 0

var _state: int = PhysicsState.AIRBORNE
var _pickup: Node3D = null
var _model: Node3D = null
var _model_scale: Vector3 = Vector3.ONE
var _mesh_corners: PackedVector3Array = PackedVector3Array()
var _center_scaled: Vector3 = Vector3.ZERO
var _air_center_y: float = 0.06
var _wall_radius: float = 0.09
var _rot_q: Quaternion = Quaternion.IDENTITY
var _spin_vel: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _sfx_player: AudioStreamPlayer3D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _settle_normal: Vector3 = Vector3.UP
var _settle_start_q: Quaternion = Quaternion.IDENTITY
var _settle_target_q: Quaternion = Quaternion.IDENTITY
var _settle_elapsed: float = 0.0
var _settle_duration: float = 0.22
var _slide_vel: Vector3 = Vector3.ZERO


static func attach(pickup: Node3D, p_item_id: String, init_vel: Vector3, p_silent: bool) -> Node:
	var comp := new()
	comp.name = "DroppedItemPhysics"
	comp.item_id = p_item_id
	comp.velocity = init_vel
	comp.is_silent = p_silent
	pickup.add_child(comp)
	return comp


func _ready() -> void:
	_pickup = get_parent() as Node3D
	if _pickup == null:
		set_physics_process(false)
		return
	_model = _pickup.get_node_or_null("ItemModel") as Node3D
	if _model == null:
		_model = _pickup.get_node_or_null("SanityPillsModel") as Node3D

	var seed_source := str(_pickup.name)
	if seed_source.is_empty():
		seed_source = item_id
	_rng.seed = hash(seed_source)

	if _model and is_instance_valid(_model):
		_model_scale = _model.scale
		_mesh_corners.clear()
		_collect_model_bounds(_model, Transform3D.IDENTITY)
		if _mesh_corners.is_empty():
			var fallback := 0.06
			for sx: float in [-fallback, fallback]:
				for sy: float in [0.0, fallback * 2.0]:
					for sz: float in [-fallback, fallback]:
						_mesh_corners.append(Vector3(sx, sy, sz))

		var min_v: Vector3 = _mesh_corners[0]
		var max_v: Vector3 = _mesh_corners[0]
		for pt: Vector3 in _mesh_corners:
			min_v.x = minf(min_v.x, pt.x)
			min_v.y = minf(min_v.y, pt.y)
			min_v.z = minf(min_v.z, pt.z)
			max_v.x = maxf(max_v.x, pt.x)
			max_v.y = maxf(max_v.y, pt.y)
			max_v.z = maxf(max_v.z, pt.z)

		_center_scaled = (min_v + max_v) * 0.5
		_air_center_y = maxf(0.05, _center_scaled.y)
		var max_xz_half := maxf((max_v.x - min_v.x) * 0.5, (max_v.z - min_v.z) * 0.5)
		_wall_radius = clampf(max_xz_half, 0.06, 0.16)

		var horiz := Vector2(velocity.x, velocity.z)
		var base_yaw: float = atan2(-velocity.x, -velocity.z) if horiz.length() > 0.05 else _model.rotation.y
		var init_yaw := base_yaw + _rng.randf_range(-0.55, 0.55)
		var tilt_lim := 0.18 if is_silent else 0.45
		var init_pitch := _rng.randf_range(-tilt_lim, tilt_lim)
		var init_roll := _rng.randf_range(-tilt_lim, tilt_lim)
		_rot_q = Quaternion.from_euler(Vector3(init_pitch, init_yaw, init_roll)).normalized()

		var weight_spin := 0.68 if item_id.to_lower() in ["car_battery", "petrol_can"] else 1.0
		if is_silent:
			_spin_vel = Vector3(
				_rng.randf_range(-2.0, 2.0),
				_rng.randf_range(-1.5, 1.5),
				_rng.randf_range(-2.0, 2.0)
			) * weight_spin
		else:
			var sx := -1.0 if _rng.randf() < 0.5 else 1.0
			var sy := -1.0 if _rng.randf() < 0.5 else 1.0
			var sz := -1.0 if _rng.randf() < 0.5 else 1.0
			_spin_vel = Vector3(
				sx * _rng.randf_range(4.2, 8.5),
				sy * _rng.randf_range(1.8, 5.0),
				sz * _rng.randf_range(3.2, 7.2)
			) * weight_spin

		_apply_airborne_pose()

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "DropImpactSfx"
	_pickup.add_child(_sfx_player)


func _collect_model_bounds(node: Node, parent_xf: Transform3D) -> void:
	for child: Node in node.get_children():
		var child_xf := parent_xf
		if child is Node3D:
			child_xf = parent_xf * (child as Node3D).transform
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh != null:
				var aabb: AABB = mi.mesh.get_aabb()
				for i: int in range(8):
					var local_pt: Vector3 = child_xf * aabb.get_endpoint(i)
					_mesh_corners.append(local_pt * _model_scale)
		_collect_model_bounds(child, child_xf)


func _min_projection(rot_basis: Basis, dir: Vector3) -> float:
	if _mesh_corners.is_empty():
		return 0.0
	var min_p := INF
	for pt: Vector3 in _mesh_corners:
		var proj := (rot_basis * pt).dot(dir)
		if proj < min_p:
			min_p = proj
	return min_p


func _apply_airborne_pose() -> void:
	if _model == null or not is_instance_valid(_model):
		return
	var b := Basis(_rot_q)
	_model.quaternion = _rot_q
	_model.scale = _model_scale
	_model.position = Vector3(0.0, _air_center_y, 0.0) - (b * _center_scaled)


func _apply_grounded_pose(q: Quaternion, normal: Vector3) -> void:
	if _model == null or not is_instance_valid(_model):
		return
	var n := normal.normalized()
	var b := Basis(q)
	var rot_center := b * _center_scaled
	var min_proj := _min_projection(b, n)
	var perp_center := rot_center - n * rot_center.dot(n)
	_model.quaternion = q
	_model.scale = _model_scale
	_model.position = -perp_center + n * (GROUND_CLEARANCE - min_proj)


func _physics_process(delta: float) -> void:
	if _pickup == null or not is_instance_valid(_pickup) or _state == PhysicsState.SETTLED:
		set_physics_process(false)
		return

	var space := _pickup.get_world_3d().direct_space_state if _pickup.get_world_3d() else null
	if space == null:
		_settle_normal = Vector3.UP
		_settle_target_q = _compute_resting_quat(_rot_q, _settle_normal)
		_finish_settle()
		return

	if _state == PhysicsState.AIRBORNE:
		_step_airborne(delta, space)
	elif _state == PhysicsState.SETTLING:
		_step_settling(delta, space)


func _step_airborne(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	_elapsed += delta
	if _elapsed >= MAX_AIR_TIME:
		_settle_normal = Vector3.UP
		_settle_target_q = _compute_resting_quat(_rot_q, _settle_normal)
		_finish_settle()
		return

	var pre_y_vel := velocity.y
	velocity.y -= GRAVITY * delta

	var spin_speed := _spin_vel.length()
	if spin_speed > 0.001:
		var dq := Quaternion(_spin_vel / spin_speed, spin_speed * delta)
		_rot_q = (dq * _rot_q).normalized()

	var center_offset := Vector3(0.0, _air_center_y, 0.0)
	var cur_c := _pickup.global_position + center_offset
	var step_vec := velocity * delta
	var next_c := cur_c + step_vec

	var b := Basis(_rot_q)
	var rot_center_y := (b * _center_scaled).y
	var lowest_y_rel_c := _min_projection(b, Vector3.UP) - rot_center_y

	var move_dir := step_vec.normalized() if step_vec.length_squared() > 0.000001 else Vector3.DOWN
	var hit := _raycast_world(space, cur_c, next_c + move_dir * _wall_radius)

	if hit.is_empty() and velocity.y <= 0.0:
		var down_from := Vector3(next_c.x, cur_c.y + 0.04, next_c.z)
		var down_to := Vector3(next_c.x, next_c.y + lowest_y_rel_c - 0.015, next_c.z)
		hit = _raycast_world(space, down_from, down_to)

	if hit.is_empty():
		_pickup.global_position = next_c - center_offset
		_apply_airborne_pose()
		return

	var hit_pos: Vector3 = hit.get("position", next_c)
	var normal: Vector3 = (hit.get("normal", Vector3.UP) as Vector3).normalized()

	if normal.y < 0.65:
		var new_c := hit_pos + normal * (_wall_radius + 0.015)
		_pickup.global_position = new_c - center_offset
		var impact_speed := velocity.length()
		velocity = velocity.bounce(normal) * 0.35
		_spin_vel *= 0.45
		_apply_airborne_pose()
		if not has_impacted and impact_speed >= 1.6:
			_on_impact(hit_pos)
		return

	# Floor / tabletop / deck impact
	if not has_impacted:
		_on_impact(hit_pos)

	var props := _get_material_props(item_id)
	var restitution := float(props["restitution"])
	if not is_silent and absf(pre_y_vel) > 1.35 and bounce_count < 2:
		bounce_count += 1
		var rot_center_n := (b * _center_scaled).dot(normal)
		var min_proj := _min_projection(b, normal)
		var bounce_c := hit_pos + normal * (rot_center_n - min_proj + 0.005)
		_pickup.global_position = bounce_c - center_offset
		velocity = Vector3(velocity.x * 0.52, absf(pre_y_vel) * restitution, velocity.z * 0.52)
		_spin_vel = _spin_vel * 0.50 + Vector3(
			_rng.randf_range(-2.4, 2.4),
			_rng.randf_range(-1.4, 1.4),
			_rng.randf_range(-2.4, 2.4)
		)
		_apply_airborne_pose()
	else:
		_begin_settle(hit_pos, normal)


func _begin_settle(hit_pos: Vector3, normal: Vector3) -> void:
	_state = PhysicsState.SETTLING
	_settle_normal = normal.normalized()
	_pickup.global_position = hit_pos
	_settle_start_q = _rot_q
	_settle_target_q = _compute_resting_quat(_rot_q, _settle_normal)
	_settle_elapsed = 0.0
	_settle_duration = clampf(0.12 + _settle_start_q.angle_to(_settle_target_q) * 0.16, 0.14, 0.34)
	_slide_vel = Vector3(velocity.x, 0.0, velocity.z) * (0.20 if is_silent else 0.42)
	velocity = Vector3.ZERO
	_apply_grounded_pose(_rot_q, _settle_normal)


func _step_settling(delta: float, space: PhysicsDirectSpaceState3D) -> void:
	_settle_elapsed += delta
	var u := clampf(_settle_elapsed / _settle_duration, 0.0, 1.0)
	var ease_u := 1.0 - pow(1.0 - u, 3.0)
	_rot_q = _settle_start_q.slerp(_settle_target_q, ease_u).normalized()

	if _slide_vel.length_squared() > 0.0004:
		var step := _slide_vel * delta
		var cur_pos := _pickup.global_position
		var wall_from := cur_pos + _settle_normal * 0.06
		var wall_to := wall_from + step + step.normalized() * _wall_radius
		var w_hit := _raycast_world(space, wall_from, wall_to)
		var next_pos := cur_pos + step
		if not w_hit.is_empty():
			var w_normal: Vector3 = (w_hit.get("normal", Vector3.UP) as Vector3).normalized()
			if w_normal.y < 0.65:
				next_pos = cur_pos
				_slide_vel = Vector3.ZERO

		var f_hit := _raycast_world(space, next_pos + Vector3(0.0, 0.10, 0.0), next_pos - Vector3(0.0, 0.14, 0.0))
		if not f_hit.is_empty():
			var f_normal: Vector3 = (f_hit.get("normal", Vector3.UP) as Vector3).normalized()
			if f_normal.y >= 0.65:
				_pickup.global_position = f_hit.get("position", next_pos)
				_settle_normal = f_normal
				_slide_vel *= exp(-9.5 * delta)
			else:
				_pickup.global_position = next_pos
				velocity = _slide_vel
				_spin_vel = Vector3(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-1.2, 1.2), _rng.randf_range(-2.0, 2.0))
				_slide_vel = Vector3.ZERO
				_state = PhysicsState.AIRBORNE
				_apply_airborne_pose()
				return
		else:
			# Slid off a ledge/tabletop: resume airborne drop naturally
			_pickup.global_position = next_pos
			velocity = _slide_vel
			_spin_vel = Vector3(_rng.randf_range(-2.4, 2.4), _rng.randf_range(-1.2, 1.2), _rng.randf_range(-2.4, 2.4))
			_slide_vel = Vector3.ZERO
			_state = PhysicsState.AIRBORNE
			_apply_airborne_pose()
			return

	_apply_grounded_pose(_rot_q, _settle_normal)

	if u >= 1.0 and _slide_vel.length_squared() <= 0.0025:
		_finish_settle()


func _finish_settle() -> void:
	_state = PhysicsState.SETTLED
	is_settled = true
	velocity = Vector3.ZERO
	_slide_vel = Vector3.ZERO
	_rot_q = _settle_target_q.normalized()
	_apply_grounded_pose(_rot_q, _settle_normal)
	if _pickup and is_instance_valid(_pickup) and _model and is_instance_valid(_model):
		var col := _pickup.get_node_or_null("PickupCollision") as CollisionShape3D
		if col:
			var center_local_y := (_model.position + Basis(_rot_q) * _center_scaled).y
			col.position.y = maxf(0.14, center_local_y)
	set_physics_process(false)


func _get_resting_local_ups(p_item_id: String) -> Array[Vector3]:
	var lid := p_item_id.to_lower()
	if lid.begins_with("key_") or lid in ["car_key", "bolt_cutter", "well_crank"]:
		return [Vector3.UP, Vector3.DOWN]
	if lid == "air_gun":
		return [Vector3.RIGHT, Vector3.LEFT]
	if lid == "spark_plug":
		return [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	if lid == "crowbar":
		return [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT]
	return [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]


func _compute_resting_quat(cur_q: Quaternion, normal: Vector3) -> Quaternion:
	var n := normal.normalized()
	var b := Basis(cur_q)
	var candidates := _get_resting_local_ups(item_id)
	var best_world_up: Vector3 = (b * candidates[0]).normalized()
	var best_dot: float = best_world_up.dot(n)
	for i: int in range(1, candidates.size()):
		var world_up: Vector3 = (b * candidates[i]).normalized()
		var d := world_up.dot(n)
		if d > best_dot:
			best_dot = d
			best_world_up = world_up
	var align_q := _shortest_arc_quat(best_world_up, n)
	return (align_q * cur_q).normalized()


static func _shortest_arc_quat(from_v: Vector3, to_v: Vector3) -> Quaternion:
	var f := from_v.normalized()
	var t := to_v.normalized()
	var d := clampf(f.dot(t), -1.0, 1.0)
	if d > 0.9999:
		return Quaternion.IDENTITY
	if d < -0.9999:
		var ortho := Vector3.RIGHT if absf(f.x) < 0.9 else Vector3.FORWARD
		var axis := f.cross(ortho).normalized()
		return Quaternion(axis, PI)
	var c := f.cross(t)
	return Quaternion(c.x, c.y, c.z, 1.0 + d).normalized()


func _on_impact(pos: Vector3) -> void:
	has_impacted = true
	impact_pos = pos
	var props := _get_material_props(item_id)
	var mat_kind := str(props["kind"])
	var noise_strength := float(props["noise"])

	if _sfx_player and is_instance_valid(_sfx_player):
		_sfx_player.stream = _get_or_build_sfx(mat_kind)
		if is_silent:
			_sfx_player.volume_db = -8.0
			_sfx_player.max_distance = 10.0
			_sfx_player.unit_size = 2.6
			_sfx_player.pitch_scale = 0.92
		else:
			_sfx_player.volume_db = 0.0
			_sfx_player.max_distance = 20.0
			_sfx_player.unit_size = 4.5
			_sfx_player.pitch_scale = 1.0
		_sfx_player.play()

	var effective_noise := noise_strength * 0.5 if is_silent else noise_strength
	var cur_scene := get_tree().current_scene if get_tree() else null
	if cur_scene == null and _pickup and _pickup.get_parent():
		cur_scene = _pickup.get_parent()
	if cur_scene and cur_scene.has_method("on_dropped_item_impact"):
		cur_scene.on_dropped_item_impact(pos, item_id, is_silent, effective_noise)


func _raycast_world(space: PhysicsDirectSpaceState3D, from_pos: Vector3, to_pos: Vector3) -> Dictionary:
	if from_pos.distance_squared_to(to_pos) < 0.000001:
		return {}
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	return space.intersect_ray(q)


func _get_material_props(p_item_id: String) -> Dictionary:
	var lid := p_item_id.to_lower()
	if lid in ["car_battery", "petrol_can"]:
		return {"kind": "heavy", "restitution": 0.18, "noise": 1.45}
	if lid in ["sanity_pills", "gate_fuse"]:
		return {"kind": "plastic", "restitution": 0.32, "noise": 1.15}
	return {"kind": "metal", "restitution": 0.28, "noise": 1.35}


static func _get_or_build_sfx(mat_kind: String) -> AudioStreamWAV:
	if _cached_sfx.has(mat_kind):
		return _cached_sfx[mat_kind] as AudioStreamWAV
	var rate := 22050
	var dur := 0.32 if mat_kind == "metal" else 0.24
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var sig := 0.0
		if mat_kind == "heavy":
			var env := exp(-16.0 * t) * 0.55
			var body := sin(TAU * (82.0 * exp(-5.0 * t) + 52.0) * t) * 0.75 + sin(TAU * 135.0 * t) * 0.25
			sig = body * env
		elif mat_kind == "plastic":
			var rattle := 1.0 if t < 0.08 else exp(-28.0 * (t - 0.08))
			var env := exp(-18.0 * t) * 0.42 * rattle
			sig = (sin(TAU * 520.0 * t) * 0.50 + sin(TAU * 980.0 * t) * 0.35 + sin(TAU * 1450.0 * t) * 0.15) * env
		else:
			var env := exp(-12.5 * t) * 0.46
			var hit2 := 0.45 * exp(-22.0 * maxf(0.0, t - 0.07)) if t >= 0.07 else 0.0
			var env_sum := env + hit2 * 0.35
			sig = (sin(TAU * 740.0 * t) * 0.48 + sin(TAU * 1290.0 * t) * 0.32 + sin(TAU * 2040.0 * t) * 0.20) * env_sum
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	_cached_sfx[mat_kind] = wav
	return wav
