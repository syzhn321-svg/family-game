class_name StoneWellCrank
extends Node3D

## Interactive Traditional Stone Well Bucket Crank at (-8.0, 0.0, 28.5).
## Features a scaled-up walkable cobblestone foundation, requires attaching
## the lost "well_crank" pickup item, and uses a hold-to-crank interaction
## with persisted progress to winch the submerged bucket upward and reveal
## one hidden escape item.

const WORLD_ITEM_PICKUP_SCRIPT := preload("res://scripts/world_item_pickup.gd")
const TEX_GRAVEL_PATH := "res://assets/textures/house/path_gravel.png"
const TEX_WOOD_PATH := "res://assets/textures/house/floor_wood.png"

const CRANK_DURATION: float = 4.0
const BUCKET_LOW_Y: float = -1.35
const BUCKET_HIGH_Y: float = 1.38
const AXLE_Y: float = 2.25
const MAX_HOLD_DISTANCE: float = 3.6


class WellInteractZone extends Area3D:
	var well_owner: StoneWellCrank = null

	func can_interact_with(_actor: Node) -> bool:
		if well_owner:
			return not well_owner.is_raised
		return false

	func get_interact_prompt() -> String:
		if well_owner:
			return well_owner.get_prompt_for(null)
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if well_owner:
			return well_owner.get_prompt_for(actor)
		return ""

	func interact(actor: Node = null) -> void:
		if well_owner:
			well_owner.interact_from(actor)


var has_crank: bool = false
var is_raised: bool = false
var crank_progress: float = 0.0
var stored_item_id: String = ""
var stored_item_label: String = ""

var _crank_actor: Node3D = null
var _remote_cranking: bool = false
var _sync_timer: float = 0.0

var _winch_axle: Node3D = null
var _crank_handle_node: Node3D = null
var _bucket_node: Node3D = null
var _rope_mesh: MeshInstance3D = null
var _interact_zone: WellInteractZone = null
var _interact_col: CollisionShape3D = null

var _sfx_player: AudioStreamPlayer3D = null
var _sfx_winch: AudioStreamWAV = null
var _sfx_attach: AudioStreamWAV = null


func _exit_tree() -> void:
	if _sfx_player and is_instance_valid(_sfx_player):
		_sfx_player.stop()
	var prev_actor := _crank_actor
	_crank_actor = null
	if prev_actor and is_instance_valid(prev_actor) and prev_actor.has_method("set_action_progress"):
		prev_actor.set_action_progress(false, 0.0)


func setup() -> void:
	add_to_group("stone_well")

	var tex_gravel := _load_tex(TEX_GRAVEL_PATH)
	var tex_wood := _load_tex(TEX_WOOD_PATH)

	var tex_well_brick: Texture2D = null
	if ResourceLoader.exists("res://assets/textures/horror/brick_well.png"):
		tex_well_brick = ResourceLoader.load("res://assets/textures/horror/brick_well.png") as Texture2D

	var mat_stone_base := _make_triplanar_mat(Color(0.66, 0.64, 0.60), 0.95, 0.0, tex_gravel, Vector3(0.45, 0.45, 0.45))
	var mat_stone_wall := _make_triplanar_mat(Color(0.82, 0.80, 0.78) if tex_well_brick != null else Color(0.54, 0.52, 0.49), 0.94, 0.02, tex_well_brick if tex_well_brick != null else tex_gravel, Vector3(0.65, 0.65, 0.65) if tex_well_brick != null else Vector3(0.55, 0.55, 0.55))
	var mat_stone_coping := _make_triplanar_mat(Color(0.82, 0.80, 0.78) if tex_well_brick != null else Color(0.62, 0.60, 0.57), 0.88, 0.04, tex_well_brick if tex_well_brick != null else tex_gravel, Vector3(0.65, 0.65, 0.65) if tex_well_brick != null else Vector3(0.50, 0.50, 0.50))
	if tex_well_brick != null:
		mat_stone_wall.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mat_stone_coping.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	var mat_timber := _make_triplanar_mat(Color(0.38, 0.25, 0.14), 0.88, 0.04, tex_wood, Vector3(0.50, 0.50, 0.50))
	var mat_shingle := _make_triplanar_mat(Color(0.30, 0.20, 0.12), 0.90, 0.04, tex_wood, Vector3(0.65, 0.65, 0.65))
	var mat_wood_bucket := _make_mat(Color(0.36, 0.23, 0.13), 0.85, 0.05)
	var mat_iron := _make_mat(Color(0.22, 0.24, 0.26), 0.45, 0.78)
	var mat_rope := _make_mat(Color(0.58, 0.50, 0.34), 0.90, 0.0)
	var mat_water := _make_mat(Color(0.06, 0.11, 0.14), 0.12, 0.25)
	var mat_shaft_dark := _make_mat(Color(0.04, 0.04, 0.05), 0.98, 0.0)

	# 1. Walkable 2-tier cobblestone foundation (Y = 0.00 .. 0.14m) with hollow central shaft [-0.96, +0.96]
	for slab_rect in [
		[Vector2(-2.16, -0.96), Vector2(-2.16, 2.16)],
		[Vector2(0.96,  2.16),  Vector2(-2.16, 2.16)],
		[Vector2(-0.96, 0.96),  Vector2(-2.16, -0.96)],
		[Vector2(-0.96, 0.96),  Vector2(0.96,  2.16)],
	]:
		var xr: Vector2 = slab_rect[0]
		var zr: Vector2 = slab_rect[1]
		add_child(_make_box(Vector3(xr.y - xr.x, 0.07, zr.y - zr.x), mat_stone_base, Vector3((xr.x + xr.y) * 0.5, 0.035, (zr.x + zr.y) * 0.5)))

	for upper_rect in [
		[Vector2(-1.98, -0.96), Vector2(-1.98, 1.98)],
		[Vector2(0.96,  1.98),  Vector2(-1.98, 1.98)],
		[Vector2(-0.96, 0.96),  Vector2(-1.98, -0.96)],
		[Vector2(-0.96, 0.96),  Vector2(0.96,  1.98)],
	]:
		var uxr: Vector2 = upper_rect[0]
		var uzr: Vector2 = upper_rect[1]
		add_child(_make_box(Vector3(uxr.y - uxr.x, 0.07, uzr.y - uzr.x), mat_stone_base, Vector3((uxr.x + uxr.y) * 0.5, 0.105, (uzr.x + uzr.y) * 0.5)))

	var base_body := StaticBody3D.new()
	base_body.name = "WalkableFoundationBody"
	base_body.collision_layer = 1
	base_body.collision_mask = 0
	for frustum_pts: PackedVector3Array in [
		PackedVector3Array([
			Vector3(-2.26, 0.0, -2.26), Vector3(-0.96, 0.0, -2.26), Vector3(-0.96, 0.0, 2.26), Vector3(-2.26, 0.0, 2.26),
			Vector3(-1.96, 0.14, -1.96), Vector3(-0.96, 0.14, -1.96), Vector3(-0.96, 0.14, 1.96), Vector3(-1.96, 0.14, 1.96),
		]),
		PackedVector3Array([
			Vector3(0.96, 0.0, -2.26), Vector3(2.26, 0.0, -2.26), Vector3(2.26, 0.0, 2.26), Vector3(0.96, 0.0, 2.26),
			Vector3(0.96, 0.14, -1.96), Vector3(1.96, 0.14, -1.96), Vector3(1.96, 0.14, 1.96), Vector3(0.96, 0.14, 1.96),
		]),
		PackedVector3Array([
			Vector3(-0.96, 0.0, -2.26), Vector3(0.96, 0.0, -2.26), Vector3(0.96, 0.0, -0.96), Vector3(-0.96, 0.0, -0.96),
			Vector3(-0.96, 0.14, -1.96), Vector3(0.96, 0.14, -1.96), Vector3(0.96, 0.14, -0.96), Vector3(-0.96, 0.14, -0.96),
		]),
		PackedVector3Array([
			Vector3(-0.96, 0.0, 0.96), Vector3(0.96, 0.0, 0.96), Vector3(0.96, 0.0, 2.26), Vector3(-0.96, 0.0, 2.26),
			Vector3(-0.96, 0.14, 0.96), Vector3(0.96, 0.14, 0.96), Vector3(0.96, 0.14, 1.96), Vector3(-0.96, 0.14, 1.96),
		]),
	]:
		var base_col := CollisionShape3D.new()
		var frustum := ConvexPolygonShape3D.new()
		frustum.points = frustum_pts
		base_col.shape = frustum
		base_body.add_child(base_col)
	add_child(base_body)

	# 2. Hollow cylindrical masonry well shaft & wall (Y = -2.40 .. 1.16m)
	var wall_body := StaticBody3D.new()
	wall_body.name = "StoneWellRingBody"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	add_child(wall_body)

	var ring_segs := 24
	wall_body.add_child(_build_hollow_stone_ring(0.96, 1.24, -2.40, 0.16, ring_segs, mat_stone_wall, "WellShaftUnderground"))
	wall_body.add_child(_build_hollow_stone_ring(0.96, 1.26, 0.14, 1.08, ring_segs, mat_stone_wall, "WellWallAboveGround"))
	wall_body.add_child(_build_hollow_stone_ring(0.92, 1.32, 1.06, 1.16, ring_segs, mat_stone_coping, "WellRimCoping"))

	var seg_count := 12
	var seg_chord := 2.0 * 1.12 * tan(PI / float(seg_count)) + 0.04
	for si in range(seg_count):
		var ang := (float(si) / float(seg_count)) * TAU
		var wall_cs := CollisionShape3D.new()
		var wall_bs := BoxShape3D.new()
		wall_bs.size = Vector3(seg_chord, 3.56, 0.28)
		wall_cs.shape = wall_bs
		wall_cs.position = Vector3(sin(ang) * 1.12, -0.62, cos(ang) * 1.12)
		wall_cs.rotation.y = ang
		wall_body.add_child(wall_cs)

	# Deep reflective water surface & sealed shaft bottom
	var water_mi := _make_cylinder(0.955, 0.955, 0.03, mat_water, Vector3(0.0, -1.65, 0.0))
	water_mi.name = "DeepWellWaterSurface"
	add_child(water_mi)
	var water_floor_body := StaticBody3D.new()
	water_floor_body.name = "DeepWellWaterCollider"
	water_floor_body.collision_layer = 1
	water_floor_body.collision_mask = 0
	water_floor_body.position = Vector3(0.0, -1.65, 0.0)
	var water_cs := CollisionShape3D.new()
	var water_shape := CylinderShape3D.new()
	water_shape.radius = 0.96
	water_shape.height = 0.04
	water_cs.shape = water_shape
	water_floor_body.add_child(water_cs)
	add_child(water_floor_body)

	var bottom_mi := _make_cylinder(0.96, 0.96, 0.04, mat_shaft_dark, Vector3(0.0, -2.38, 0.0))
	bottom_mi.name = "DeepWellBottom"
	add_child(bottom_mi)

	# 3. Scaled-up timber upright posts, crossbeam, king-posts, and pitched shingle gable roof (non-overlapping joints)
	for sx in [-1.18, 1.18]:
		_add_solid_box(self, Vector3(0.20, 2.78, 0.20), mat_timber, Vector3(sx, 1.53, 0.0))
		add_child(_make_box(Vector3(0.12, 0.44, 0.12), mat_timber, Vector3(sx, 3.16, 0.0)))

	add_child(_make_box(Vector3(2.66, 0.16, 0.16), mat_timber, Vector3(0.0, 2.82, 0.0)))
	add_child(_make_box(Vector3(2.95, 0.12, 0.12), mat_timber, Vector3(0.0, 3.44, 0.0)))

	var roof_slope_deg := 30.0
	var roof_slope_rad := deg_to_rad(roof_slope_deg)
	var half_roof_w := 0.78
	var roof_dz := half_roof_w * cos(roof_slope_rad)
	var roof_dy := half_roof_w * sin(roof_slope_rad)
	var ridge_y := 3.55

	var roof_l := _make_box(Vector3(2.98, 0.09, 1.56), mat_shingle, Vector3(0.0, ridge_y - roof_dy, -roof_dz))
	roof_l.rotation_degrees.x = -roof_slope_deg
	add_child(roof_l)
	var roof_r := _make_box(Vector3(2.98, 0.09, 1.56), mat_shingle, Vector3(0.0, ridge_y - roof_dy, roof_dz))
	roof_r.rotation_degrees.x = roof_slope_deg
	add_child(roof_r)
	add_child(_make_box(Vector3(3.00, 0.07, 0.18), mat_shingle, Vector3(0.0, ridge_y + 0.05, 0.0)))

	# 4. Rotating winch axle + empty socket collar + attachable crank handle (hidden until attached)
	_winch_axle = Node3D.new()
	_winch_axle.name = "WinchAxle"
	_winch_axle.position = Vector3(0.0, AXLE_Y, 0.0)
	add_child(_winch_axle)

	_winch_axle.add_child(_make_box(Vector3(0.76, 0.26, 0.26), mat_wood_bucket, Vector3.ZERO))
	_winch_axle.add_child(_make_box(Vector3(2.60, 0.09, 0.09), mat_iron, Vector3(0.04, 0.0, 0.0)))
	var socket_collar := _make_cylinder(0.065, 0.065, 0.10, mat_iron, Vector3(1.32, 0.0, 0.0))
	socket_collar.rotation_degrees.z = 90.0
	_winch_axle.add_child(socket_collar)

	_crank_handle_node = Node3D.new()
	_crank_handle_node.name = "AttachedCrankHandle"
	_crank_handle_node.visible = false
	_winch_axle.add_child(_crank_handle_node)

	_crank_handle_node.add_child(_make_box(Vector3(0.06, 0.34, 0.06), mat_iron, Vector3(1.36, -0.15, 0.0)))
	_crank_handle_node.add_child(_make_box(Vector3(0.22, 0.06, 0.06), mat_wood_bucket, Vector3(1.46, -0.30, 0.0)))

	# 5. Dynamic rope connecting axle down to rising wooden bucket
	_rope_mesh = _make_box(Vector3(0.042, 1.0, 0.042), mat_rope, Vector3(0.0, 1.0, 0.0))
	add_child(_rope_mesh)

	_bucket_node = Node3D.new()
	_bucket_node.name = "WellBucket"
	_bucket_node.position = Vector3(0.0, BUCKET_LOW_Y, 0.0)
	add_child(_bucket_node)

	_bucket_node.add_child(_build_hollow_stone_ring(0.19, 0.25, -0.18, 0.20, 16, mat_wood_bucket, "BucketWalls"))
	_bucket_node.add_child(_make_cylinder(0.20, 0.19, 0.04, mat_wood_bucket, Vector3(0.0, -0.16, 0.0)))
	_bucket_node.add_child(_build_hollow_stone_ring(0.245, 0.262, 0.09, 0.135, 16, mat_iron, "BucketHoopTop"))
	_bucket_node.add_child(_build_hollow_stone_ring(0.245, 0.260, -0.125, -0.08, 16, mat_iron, "BucketHoopBottom"))
	_bucket_node.add_child(_make_box(Vector3(0.03, 0.16, 0.03), mat_iron, Vector3(-0.23, 0.25, 0.0)))
	_bucket_node.add_child(_make_box(Vector3(0.03, 0.16, 0.03), mat_iron, Vector3(0.23, 0.25, 0.0)))
	_bucket_node.add_child(_make_box(Vector3(0.49, 0.03, 0.03), mat_iron, Vector3(0.0, 0.33, 0.0)))

	# 6. Interact zone covering well rim & crank socket
	_interact_zone = WellInteractZone.new()
	_interact_zone.name = "WellInteractZone"
	_interact_zone.well_owner = self
	_interact_zone.position = Vector3(0.0, 1.30, 0.0)
	_interact_zone.collision_layer = 4
	_interact_zone.collision_mask = 0
	_interact_zone.monitoring = false
	_interact_zone.monitorable = true
	_interact_zone.add_to_group("interactable")
	_interact_zone.set_meta("interactable", true)
	add_child(_interact_zone)

	_interact_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.90, 2.30, 2.90)
	_interact_col.shape = bs
	_interact_zone.add_child(_interact_col)

	_sfx_winch = _synth_winch()
	_sfx_attach = _synth_attach_clank()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "WellWinchSfx"
	_sfx_player.position = Vector3(0.0, AXLE_Y, 0.0)
	_sfx_player.unit_size = 3.5
	_sfx_player.max_distance = 14.0
	add_child(_sfx_player)

	_apply_bucket_pose(0.0)


func set_stored_item(item_id: String, item_label: String) -> void:
	stored_item_id = item_id
	stored_item_label = item_label


func get_state_dict() -> Dictionary:
	return {
		"has_crank": has_crank,
		"crank_progress": crank_progress,
		"is_raised": is_raised,
	}


func apply_state_dict(state: Dictionary) -> void:
	has_crank = bool(state.get("has_crank", false))
	crank_progress = clampf(float(state.get("crank_progress", 0.0)), 0.0, 1.0)
	is_raised = bool(state.get("is_raised", false))
	if _crank_handle_node and is_instance_valid(_crank_handle_node):
		_crank_handle_node.visible = has_crank
	if is_raised:
		crank_progress = 1.0
		_disable_interact_zone()
		_spawn_well_pickup()
	_apply_bucket_pose(crank_progress)


func get_prompt_for(actor: Node) -> String:
	if is_raised:
		return ""
	if not has_crank:
		if actor != null and int(actor.get("active_slot")) == 1 and str(actor.get("carried_item_id")) == "well_crank":
			return "Attach Well Crank"
		return "Stone Well (Needs Well Crank)"
	if _crank_actor != null:
		return ""
	return "Hold to Crank Well"


func interact_from(actor: Node) -> void:
	if is_raised or actor == null or not actor.is_multiplayer_authority():
		return
	if not has_crank:
		var holding_crank := int(actor.get("active_slot")) == 1 and str(actor.get("carried_item_id")) == "well_crank"
		if holding_crank:
			if actor.has_method("consume_carried_item"):
				actor.consume_carried_item()
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			if actor.has_method("show_hotbar_feedback"):
				actor.show_hotbar_feedback("Attached Well Crank")
			var mp := get_tree().get_multiplayer() if is_inside_tree() else null
			if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
				_rpc_attach_crank.rpc()
			else:
				_apply_attach_crank()
		else:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("The well winch is missing its crank handle.")
		return

	if not (actor.has_method("is_interact_held") and bool(actor.is_interact_held())):
		return
	_start_cranking(actor as Node3D)


func _start_cranking(actor: Node3D) -> void:
	if actor == null or not has_crank or is_raised:
		return
	if _crank_actor == actor:
		return
	_crank_actor = actor
	_sync_timer = 0.0
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and _sfx_winch:
		if not _sfx_player.playing or _sfx_player.stream != _sfx_winch:
			_sfx_player.stream = _sfx_winch
			_sfx_player.pitch_scale = 1.0
			_sfx_player.play()
	_update_crank_hud(true)
	_broadcast_progress(crank_progress, true)


func _stop_cranking(broadcast_stop: bool) -> void:
	var prev_actor := _crank_actor
	var had_actor := prev_actor != null
	if prev_actor and is_instance_valid(prev_actor) and prev_actor.has_method("set_action_progress"):
		prev_actor.set_action_progress(false, 0.0)
	_crank_actor = null
	_sync_timer = 0.0
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.playing and _sfx_player.stream == _sfx_winch:
		_sfx_player.stop()
	if broadcast_stop and had_actor:
		_broadcast_progress(crank_progress, false)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or is_raised or not has_crank:
		if _crank_actor != null:
			_stop_cranking(false)
		return

	# Auto-start hold on mobile (button_down sets is_interact_held before pressed fires)
	if _crank_actor == null:
		for p in get_tree().get_nodes_in_group("players"):
			if not is_instance_valid(p) or not (p is Node3D) or not p.is_multiplayer_authority():
				continue
			if int(p.get("life_state")) != 0:
				continue
			if p.has_method("is_interact_held") and bool(p.is_interact_held()):
				var ray := p.get("interact_ray_cast") as RayCast3D
				if ray and ray.is_colliding() and ray.get_collider() == _interact_zone:
					if (p as Node3D).global_position.distance_to(global_position) <= MAX_HOLD_DISTANCE:
						_start_cranking(p as Node3D)
						break
		return

	var valid_hold := is_instance_valid(_crank_actor) \
		and has_crank and not is_raised \
		and int(_crank_actor.get("life_state")) == 0 \
		and _crank_actor.has_method("is_interact_held") and bool(_crank_actor.is_interact_held()) \
		and _crank_actor.global_position.distance_to(global_position) <= MAX_HOLD_DISTANCE

	if not valid_hold:
		_stop_cranking(true)
		return

	crank_progress = minf(1.0, crank_progress + delta / CRANK_DURATION)
	_apply_bucket_pose(crank_progress)
	_update_crank_hud(true)

	_sync_timer += delta
	if _sync_timer >= 0.15:
		_sync_timer = 0.0
		_broadcast_progress(crank_progress, true)

	if crank_progress >= 1.0:
		var actor_done := _crank_actor
		_stop_cranking(false)
		if actor_done and is_instance_valid(actor_done) and actor_done.has_method("show_hotbar_feedback"):
			actor_done.show_hotbar_feedback("Well Bucket Raised")
		var mp := get_tree().get_multiplayer() if is_inside_tree() else null
		if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
			_rpc_complete_well.rpc()
		else:
			_apply_complete_well()


func _broadcast_progress(prog: float, active: bool) -> void:
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_sync_progress.rpc(prog, active)


@rpc("any_peer", "call_local", "reliable")
func _rpc_attach_crank() -> void:
	_apply_attach_crank()


func _apply_attach_crank() -> void:
	if has_crank:
		return
	has_crank = true
	if _crank_handle_node and is_instance_valid(_crank_handle_node):
		_crank_handle_node.visible = true
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and _sfx_attach:
		_sfx_player.stream = _sfx_attach
		_sfx_player.pitch_scale = 1.0
		_sfx_player.play()


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_sync_progress(prog: float, active: bool) -> void:
	if is_raised:
		return
	crank_progress = maxf(crank_progress, clampf(prog, 0.0, 1.0))
	_remote_cranking = active
	_apply_bucket_pose(crank_progress)
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and _sfx_winch:
		if active:
			if not _sfx_player.playing or _sfx_player.stream != _sfx_winch:
				_sfx_player.stream = _sfx_winch
				_sfx_player.pitch_scale = 1.0
				_sfx_player.play()
		elif _sfx_player.playing and _sfx_player.stream == _sfx_winch:
			_sfx_player.stop()


@rpc("any_peer", "call_local", "reliable")
func _rpc_complete_well() -> void:
	_apply_complete_well()


func _apply_complete_well() -> void:
	if is_raised:
		return
	crank_progress = 1.0
	is_raised = true
	_remote_cranking = false
	_stop_cranking(false)
	_apply_bucket_pose(1.0)
	_disable_interact_zone()
	_spawn_well_pickup()


func _disable_interact_zone() -> void:
	if _interact_zone and is_instance_valid(_interact_zone):
		_interact_zone.monitorable = false
	if _interact_col and is_instance_valid(_interact_col):
		_interact_col.disabled = true


func _apply_bucket_pose(t: float) -> void:
	var eased := t * t * (3.0 - 2.0 * t)
	var by := lerpf(BUCKET_LOW_Y, BUCKET_HIGH_Y, eased)
	if _bucket_node and is_instance_valid(_bucket_node):
		_bucket_node.position.y = by
	if _winch_axle and is_instance_valid(_winch_axle):
		_winch_axle.rotation_degrees.x = eased * 900.0
	if _rope_mesh and is_instance_valid(_rope_mesh):
		var rope_top := AXLE_Y
		var rope_bot := by + 0.19
		var r_len := maxf(0.12, rope_top - rope_bot)
		_rope_mesh.scale.y = r_len
		_rope_mesh.position.y = (rope_top + rope_bot) * 0.5


func _spawn_well_pickup() -> void:
	if stored_item_id.is_empty() or not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene == null:
		scene = get_parent()
	if scene == null:
		return
	var n_name := "EscapeItem_%s" % stored_item_id
	if scene.get_node_or_null(n_name) != null:
		return
	var pickup := WORLD_ITEM_PICKUP_SCRIPT.new()
	pickup.name = n_name
	pickup.position = global_position + Vector3(0.0, BUCKET_HIGH_Y + 0.22, 0.0)
	scene.add_child(pickup)
	pickup.setup(stored_item_id, stored_item_label)


func _update_crank_hud(active: bool) -> void:
	if _crank_actor and is_instance_valid(_crank_actor) and _crank_actor.has_method("set_action_progress"):
		_crank_actor.set_action_progress(active, crank_progress)


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func _make_triplanar_mat(col: Color, rough: float, met: float, tex: Texture2D, uv_scale: Vector3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	if tex:
		m.albedo_texture = tex
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = uv_scale
	return m


func _make_mat(col: Color, rough: float, met: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _make_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	return mi


func _build_hollow_stone_ring(
	r_inner: float,
	r_outer: float,
	y_bot: float,
	y_top: float,
	segs: int,
	mat: Material,
	node_name: String = "HollowRing"
) -> MeshInstance3D:
	## Build an open hollow annular cylinder with inner/outer walls and top/bottom caps.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(segs):
		var a0 := (float(i) / float(segs)) * TAU
		var a1 := (float(i + 1) / float(segs)) * TAU
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)

		var o_b0 := Vector3(c0 * r_outer, y_bot, s0 * r_outer)
		var o_b1 := Vector3(c1 * r_outer, y_bot, s1 * r_outer)
		var o_t0 := Vector3(c0 * r_outer, y_top, s0 * r_outer)
		var o_t1 := Vector3(c1 * r_outer, y_top, s1 * r_outer)

		var i_b0 := Vector3(c0 * r_inner, y_bot, s0 * r_inner)
		var i_b1 := Vector3(c1 * r_inner, y_bot, s1 * r_inner)
		var i_t0 := Vector3(c0 * r_inner, y_top, s0 * r_inner)
		var i_t1 := Vector3(c1 * r_inner, y_top, s1 * r_inner)

		var n_out0 := Vector3(c0, 0.0, s0)
		var n_out1 := Vector3(c1, 0.0, s1)
		var n_in0 := -n_out0
		var n_in1 := -n_out1

		# Outer cylindrical face (CW front-face winding)
		st.set_normal(n_out0); st.add_vertex(o_b0)
		st.set_normal(n_out1); st.add_vertex(o_t1)
		st.set_normal(n_out0); st.add_vertex(o_t0)

		st.set_normal(n_out0); st.add_vertex(o_b0)
		st.set_normal(n_out1); st.add_vertex(o_b1)
		st.set_normal(n_out1); st.add_vertex(o_t1)

		# Inner cylindrical face (CW inward winding)
		st.set_normal(n_in0); st.add_vertex(i_b0)
		st.set_normal(n_in0); st.add_vertex(i_t0)
		st.set_normal(n_in1); st.add_vertex(i_t1)

		st.set_normal(n_in0); st.add_vertex(i_b0)
		st.set_normal(n_in1); st.add_vertex(i_t1)
		st.set_normal(n_in1); st.add_vertex(i_b1)

		# Top annular lip (+Y normal, CW from above)
		st.set_normal(Vector3.UP); st.add_vertex(i_t0)
		st.set_normal(Vector3.UP); st.add_vertex(o_t0)
		st.set_normal(Vector3.UP); st.add_vertex(o_t1)

		st.set_normal(Vector3.UP); st.add_vertex(i_t0)
		st.set_normal(Vector3.UP); st.add_vertex(o_t1)
		st.set_normal(Vector3.UP); st.add_vertex(i_t1)

		# Bottom annular cap (-Y normal, CW from below)
		st.set_normal(Vector3.DOWN); st.add_vertex(i_b0)
		st.set_normal(Vector3.DOWN); st.add_vertex(o_b1)
		st.set_normal(Vector3.DOWN); st.add_vertex(o_b0)

		st.set_normal(Vector3.DOWN); st.add_vertex(i_b0)
		st.set_normal(Vector3.DOWN); st.add_vertex(i_b1)
		st.set_normal(Vector3.DOWN); st.add_vertex(o_b1)

	st.set_material(mat)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	return mi


func _make_cylinder(r_top: float, r_bot: float, h: float, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.material = mat
	mi.mesh = cm
	mi.position = pos
	return mi


func _add_solid_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3) -> void:
	parent.add_child(_make_box(sz, mat, pos))
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	body.add_child(cs)
	parent.add_child(body)


func _synth_winch() -> AudioStreamWAV:
	var rate := 22050
	var dur := 1.0
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var pulse := 0.5 + 0.5 * sin(TAU * 3.0 * t)
		var env := 0.20 * (0.50 + 0.50 * pulse)
		var sig := (sin(TAU * 130.0 * t) * 0.6 + sin(TAU * 260.0 * t) * 0.3) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav


func _synth_attach_clank() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.22
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := exp(-16.0 * t) * 0.36
		var sig := (sin(TAU * 420.0 * t) * 0.55 + sin(TAU * 790.0 * t) * 0.35 + sin(TAU * 1180.0 * t) * 0.20) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
