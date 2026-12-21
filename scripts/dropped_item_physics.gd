class_name DroppedItemPhysics
extends Node

## Simulates 3D ballistic drop motion, bounce, settle, synthesized impact sound,
## and impact-triggered Pontianak noise alerting on a dropped WorldItemPickup
## or SanityPillsPickup without adding player-blocking physics collision.

const GRAVITY: float = 15.5
const MAX_AIR_TIME: float = 4.5

static var _cached_sfx: Dictionary = {}

var item_id: String = ""
var velocity: Vector3 = Vector3.ZERO
var is_silent: bool = false
var has_impacted: bool = false
var is_settled: bool = false
var impact_pos: Vector3 = Vector3.ZERO
var bounce_count: int = 0

var _pickup: Node3D = null
var _model: Node3D = null
var _spin_vel: Vector3 = Vector3.ZERO
var _elapsed: float = 0.0
var _sfx_player: AudioStreamPlayer3D = null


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

	var spin_scale := 0.25 if is_silent else 1.0
	var h := hash(item_id)
	var sx := 4.5 + float(absi(h) % 5) * 0.7
	var sz := -3.5 + float(absi(h >> 4) % 7) * 0.9
	_spin_vel = Vector3(sx, 2.2, sz) * spin_scale

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "DropImpactSfx"
	_pickup.add_child(_sfx_player)


func _physics_process(delta: float) -> void:
	if _pickup == null or not is_instance_valid(_pickup) or is_settled:
		set_physics_process(false)
		return

	_elapsed += delta
	if _elapsed >= MAX_AIR_TIME:
		_settle()
		return

	var space := _pickup.get_world_3d().direct_space_state if _pickup.get_world_3d() else null
	if space == null:
		_settle()
		return

	var pre_y_vel := velocity.y
	velocity.y -= GRAVITY * delta
	var cur_pos := _pickup.global_position
	var step_vec := velocity * delta
	var next_pos := cur_pos + step_vec

	if _model and is_instance_valid(_model):
		_model.rotation += _spin_vel * delta

	var move_dir := step_vec.normalized() if step_vec.length_squared() > 0.000001 else Vector3.DOWN
	var sweep_from := cur_pos + Vector3(0.0, 0.06, 0.0)
	var sweep_to := next_pos + move_dir * 0.08
	var hit := _raycast_world(space, sweep_from, sweep_to)

	if hit.is_empty() and velocity.y <= 0.0:
		hit = _raycast_world(space, next_pos + Vector3(0.0, 0.08, 0.0), next_pos - Vector3(0.0, 0.04, 0.0))

	if hit.is_empty():
		_pickup.global_position = next_pos
		return

	var hit_pos: Vector3 = hit.get("position", next_pos)
	var normal: Vector3 = (hit.get("normal", Vector3.UP) as Vector3).normalized()

	if normal.y < 0.65:
		_pickup.global_position = hit_pos + normal * 0.09
		var impact_speed := velocity.length()
		velocity = velocity.bounce(normal) * 0.35
		_spin_vel *= 0.4
		if not has_impacted and impact_speed >= 1.6:
			_on_impact(hit_pos)
		return

	# Floor / tabletop / deck impact
	_pickup.global_position = hit_pos
	if not has_impacted:
		_on_impact(hit_pos)

	var props := _get_material_props(item_id)
	var restitution := float(props["restitution"])
	if not is_silent and absf(pre_y_vel) > 1.55 and bounce_count < 2:
		bounce_count += 1
		velocity = Vector3(velocity.x * 0.55, absf(pre_y_vel) * restitution, velocity.z * 0.55)
		_spin_vel *= 0.45
	else:
		_settle()


func _settle() -> void:
	is_settled = true
	velocity = Vector3.ZERO
	if _model and is_instance_valid(_model):
		_model.rotation = Vector3(0.0, _model.rotation.y, 0.0)
	set_physics_process(false)


func _on_impact(pos: Vector3) -> void:
	has_impacted = true
	impact_pos = pos
	var props := _get_material_props(item_id)
	var mat_kind := str(props["kind"])
	var noise_strength := float(props["noise"])

	if _sfx_player and is_instance_valid(_sfx_player):
		_sfx_player.stream = _get_or_build_sfx(mat_kind)
		if is_silent:
			_sfx_player.volume_db = -16.0
			_sfx_player.max_distance = 3.5
			_sfx_player.unit_size = 1.2
			_sfx_player.pitch_scale = 0.90
		else:
			_sfx_player.volume_db = 0.0
			_sfx_player.max_distance = 20.0
			_sfx_player.unit_size = 4.5
			_sfx_player.pitch_scale = 1.0
		_sfx_player.play()

	if is_silent:
		return

	var cur_scene := get_tree().current_scene if get_tree() else null
	if cur_scene == null and _pickup and _pickup.get_parent():
		cur_scene = _pickup.get_parent()
	if cur_scene and cur_scene.has_method("on_dropped_item_impact"):
		cur_scene.on_dropped_item_impact(pos, item_id, false, noise_strength)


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
