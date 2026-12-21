class_name HidingSpot
extends Node3D

## Interactive Hiding Spot (Manual Walk-In Wardrobes and Guided Under-Bed Spaces).
## Builds hollow louvered wardrobe cabinets with walkable interiors & manual doors,
## or raised slatted bed frames with raycasted open-side entry/exit, and syncs across peers.

enum SpotKind {
	WARDROBE,
	UNDER_BED,
}

class HideInteractZone extends Area3D:
	var spot_owner: HidingSpot = null

	func can_interact_with(actor: Node) -> bool:
		if spot_owner:
			return spot_owner.can_interact(actor)
		return false

	func get_interact_prompt() -> String:
		if spot_owner:
			return spot_owner.get_prompt_for(null)
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if spot_owner:
			return spot_owner.get_prompt_for(actor)
		return ""

	func interact(actor: Node = null) -> void:
		if spot_owner:
			spot_owner.interact_from(actor)


static var _cached_creak_open: AudioStreamWAV = null
static var _cached_creak_close: AudioStreamWAV = null
static var _cached_slam_open: AudioStreamWAV = null
static var _cached_rustle: AudioStreamWAV = null
const SEARCHABLE_CONTAINER_SCRIPT := preload("res://scripts/searchable_container.gd")

var spot_kind: int = SpotKind.WARDROBE
var spot_label: String = "Wardrobe"
var occupant_peer_id: int = -1
var wardrobe_doors_open: bool = false

var _front_sign: float = 0.0
var _prop_size: Vector3 = Vector3(0.74, 2.1, 1.5)
var _cab_back_x: float = -0.30
var _cab_front_x: float = 0.44
var _bay_z_min: float = -0.36
var _bay_z_max: float = 0.36
var _door_pivot_l: Node3D = null
var _door_pivot_r: Node3D = null
var _door_target_angle: float = 0.0
var _door_current_angle: float = 0.0
var _door_speed: float = 8.5
var _front_door_blocker_col: CollisionShape3D = null
var _interact_zone: HideInteractZone = null
var _active_exit_pos: Vector3 = Vector3.ZERO
var _shelf_drawer: SearchableContainer = null

var _sfx_player: AudioStreamPlayer3D = null


func setup(kind: int, label_txt: String, zone_size: Vector3, zone_offset: Vector3, p_front_sign: float = 0.0) -> void:
	spot_kind = kind
	spot_label = label_txt
	_front_sign = p_front_sign
	add_to_group("hiding_spots")

	var zone := HideInteractZone.new()
	zone.name = "HideInteractZone"
	zone.spot_owner = self
	zone.position = zone_offset
	zone.collision_layer = 4
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = true
	zone.add_to_group("interactable")
	zone.set_meta("interactable", true)
	add_child(zone)
	_interact_zone = zone

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = zone_size
	col.shape = bs
	zone.add_child(col)

	_ensure_cached_sfx()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "HideCreakSfx"
	_sfx_player.position = zone_offset
	_sfx_player.unit_size = 3.5
	_sfx_player.max_distance = 16.0
	add_child(_sfx_player)

	if spot_kind == SpotKind.WARDROBE:
		_upgrade_wardrobe_visuals()
		if _front_sign == 0.0:
			call_deferred("_verify_wardrobe_facing")
	elif spot_kind == SpotKind.UNDER_BED:
		_upgrade_bed_visuals()


func _process(delta: float) -> void:
	if not is_equal_approx(_door_current_angle, _door_target_angle):
		_door_current_angle = lerpf(_door_current_angle, _door_target_angle, minf(1.0, delta * _door_speed))
		if absf(_door_current_angle - _door_target_angle) < 0.002:
			_door_current_angle = _door_target_angle
		_apply_door_pivots()


func _get_effective_front_sign() -> float:
	return -1.0 if _front_sign < 0.0 else 1.0


func _apply_door_pivots() -> void:
	var swing_sign: float = 1.0 if _get_effective_front_sign() >= 0.0 else -1.0
	if _door_pivot_l and is_instance_valid(_door_pivot_l):
		_door_pivot_l.rotation.y = _door_current_angle * swing_sign
	if _door_pivot_r and is_instance_valid(_door_pivot_r):
		_door_pivot_r.rotation.y = -_door_current_angle * swing_sign


func _verify_wardrobe_facing() -> void:
	if spot_kind != SpotKind.WARDROBE or not is_inside_tree():
		return
	var parent_3d := get_parent() as Node3D
	if parent_3d == null:
		return
	var w3d := get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return
	var space := w3d.direct_space_state
	var ex := _collect_exclude_rids()
	var origin := parent_3d.global_position + Vector3(0.0, 1.1, 0.0)
	var axis_x := parent_3d.global_transform.basis.x
	axis_x.y = 0.0
	if axis_x.length_squared() < 0.0001:
		return
	axis_x = axis_x.normalized()
	var pos_clear := _probe_ray_dist(space, origin, axis_x, 1.5, ex)
	var neg_clear := _probe_ray_dist(space, origin, -axis_x, 1.5, ex)
	var desired := 1.0 if pos_clear >= neg_clear else -1.0
	if not is_equal_approx(desired, _get_effective_front_sign()):
		_front_sign = desired
		_upgrade_wardrobe_visuals()


func _upgrade_wardrobe_visuals() -> void:
	if Engine.is_editor_hint():
		return
	var parent_3d := get_parent() as Node3D
	if parent_3d == null:
		return

	if _shelf_drawer and is_instance_valid(_shelf_drawer):
		_shelf_drawer.remove_from_group("searchable_containers")
		_shelf_drawer = null
	var old_root := get_node_or_null("WardrobeCabinetRoot")
	if old_root and is_instance_valid(old_root):
		old_root.queue_free()
	_door_pivot_l = null
	_door_pivot_r = null
	_front_door_blocker_col = null

	var orig_mesh := parent_3d.get_node_or_null("Mesh") as MeshInstance3D
	var sz := Vector3(0.60, 2.10, 1.50)
	var ext_mat: StandardMaterial3D = null
	if orig_mesh and orig_mesh.mesh is BoxMesh:
		var bm := orig_mesh.mesh as BoxMesh
		sz = bm.size
		if bm.material is StandardMaterial3D:
			ext_mat = bm.material as StandardMaterial3D
		orig_mesh.visible = false

	# Disable original solid wardrobe collider so players can physically walk inside
	var orig_col := parent_3d.get_node_or_null("Collision") as CollisionShape3D
	if orig_col:
		orig_col.disabled = true

	if ext_mat == null:
		ext_mat = StandardMaterial3D.new()
		ext_mat.albedo_color = Color(0.42, 0.27, 0.15)
		ext_mat.roughness = 0.78

	var int_mat := StandardMaterial3D.new()
	int_mat.albedo_color = ext_mat.albedo_color * 0.48
	int_mat.roughness = 0.92

	var slat_mat := StandardMaterial3D.new()
	slat_mat.albedo_color = ext_mat.albedo_color * 0.78
	slat_mat.roughness = 0.80

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.64, 0.34)
	brass_mat.metallic = 0.75
	brass_mat.roughness = 0.35

	var cloth_mat_a := StandardMaterial3D.new()
	cloth_mat_a.albedo_color = Color(0.14, 0.16, 0.22)
	cloth_mat_a.roughness = 0.92

	var cloth_mat_b := StandardMaterial3D.new()
	cloth_mat_b.albedo_color = Color(0.24, 0.15, 0.14)
	cloth_mat_b.roughness = 0.92

	var orig_depth: float = sz.x
	var w_height: float = sz.y
	var w_width: float = sz.z
	var f_sign: float = _get_effective_front_sign()
	var t: float = 0.032

	# Size interior depth to 0.74m (0.688m clear inside behind doors) so 1 player fits cleanly
	# while 2 players (r=0.24m, diameter 0.48m) physically cannot fit together inside.
	var target_depth: float = maxf(orig_depth, 0.74)
	_cab_back_x = -f_sign * (orig_depth * 0.5)
	_cab_front_x = _cab_back_x + f_sign * target_depth
	var mid_x: float = (_cab_back_x + _cab_front_x) * 0.5
	_prop_size = Vector3(target_depth, w_height, w_width)

	var root := Node3D.new()
	root.name = "WardrobeCabinetRoot"
	add_child(root)

	var body_h := w_height - t
	var cab_front_start := _cab_back_x + f_sign * t
	var side_span_mid := (cab_front_start + _cab_front_x) * 0.5
	var side_span_len := maxf(0.10, target_depth - t)
	var back_panel_pos := Vector3(_cab_back_x + f_sign * (t * 0.5), body_h * 0.5, 0.0)
	var side_l_pos := Vector3(side_span_mid, body_h * 0.5, -(w_width * 0.5 - t * 0.5))
	var side_r_pos := Vector3(side_span_mid, body_h * 0.5, (w_width * 0.5 - t * 0.5))
	var roof_pos := Vector3(mid_x, w_height - t * 0.5, 0.0)

	# Visual cabinet panels (non-overlapping corners beneath roof)
	_make_box(root, Vector3(t, body_h, w_width), ext_mat, back_panel_pos)
	_make_box(root, Vector3(side_span_len, body_h, t), ext_mat, side_l_pos)
	_make_box(root, Vector3(side_span_len, body_h, t), ext_mat, side_r_pos)
	_make_box(root, Vector3(target_depth, t, w_width), ext_mat, roof_pos)
	_make_box(root, Vector3(side_span_len, 0.012, w_width - t * 2.0), int_mat, Vector3(side_span_mid, 0.006, 0.0))

	# Hollow walkable physics shell (Back, Left, Right, Top + optional built-in shelf half)
	var shell_body := StaticBody3D.new()
	shell_body.name = "WardrobeShellBody"
	shell_body.collision_layer = 1
	shell_body.collision_mask = 0
	root.add_child(shell_body)
	_add_box_collider(shell_body, Vector3(t, body_h, w_width), back_panel_pos)
	_add_box_collider(shell_body, Vector3(side_span_len, body_h, t), side_l_pos)
	_add_box_collider(shell_body, Vector3(side_span_len, body_h, t), side_r_pos)
	_add_box_collider(shell_body, Vector3(target_depth, t, w_width), roof_pos)

	# Front door physics blocker (toggles disabled when wardrobe doors are opened)
	var door_body := StaticBody3D.new()
	door_body.name = "FrontDoorBlocker"
	door_body.collision_layer = 1
	door_body.collision_mask = 0
	root.add_child(door_body)
	_front_door_blocker_col = _add_box_collider(
		door_body,
		Vector3(0.04, maxf(0.5, w_height - 0.06), maxf(0.4, w_width - 0.06)),
		Vector3(_cab_front_x, w_height * 0.5, 0.0)
	)
	_front_door_blocker_col.disabled = wardrobe_doors_open

	var inner_half_z := (w_width * 0.5) - t
	var inner_w := w_width - t * 2.0
	var rail_x := _cab_back_x + f_sign * 0.16
	var rail_y := w_height - 0.22

	if inner_w > 0.90:
		# Classic double-door Malaysian almari baju:
		#   +Z half = exact 1-person hanging bay (0.72m wide x 0.688m deep; 2 r=0.24m players cannot fit)
		#   -Z half = solid built-in wooden shelf & linen drawer unit
		_bay_z_max = inner_half_z
		_bay_z_min = inner_half_z - 0.72

		var div_t := 0.032
		var div_z := _bay_z_min - div_t * 0.5
		var shelf_d := maxf(0.18, side_span_len - 0.03)
		var shelf_cx := cab_front_start + f_sign * (shelf_d * 0.5)
		var shelf_z0 := -inner_half_z
		var shelf_z1 := div_z - div_t * 0.5
		var shelf_w := maxf(0.12, shelf_z1 - shelf_z0)
		var shelf_cz := (shelf_z0 + shelf_z1) * 0.5

		# Full-height vertical divider panel separating hanging bay & shelf compartment
		_make_box(root, Vector3(shelf_d, body_h - 0.012, div_t), ext_mat, Vector3(shelf_cx, 0.012 + (body_h - 0.012) * 0.5, div_z))

		# Real searchable bottom built-in linen drawer (hidden/disabled when doors are closed or player is inside)
		var drawer_h := 0.36
		var grp_part := str(parent_3d.get_parent().name) if parent_3d.get_parent() else "house"
		var raw_cid := "ward_drawer_%s_%s" % [grp_part.to_lower(), str(parent_3d.name).to_lower()]
		var clean_cid := raw_cid.replace(" ", "_").replace("-", "_")
		_shelf_drawer = SEARCHABLE_CONTAINER_SCRIPT.new()
		_shelf_drawer.name = "WardrobeDrawer"
		root.add_child(_shelf_drawer)
		_shelf_drawer.setup_container({
			"id": clean_cid,
			"label": "Wardrobe Drawer",
			"kind": SearchableContainer.ContainerKind.DRAWER,
			"front_dir": Vector3(f_sign, 0.0, 0.0),
			"is_large": false,
			"replace_parent_mesh": false,
			"bay_center": Vector3(shelf_cx, 0.012 + 0.19, shelf_cz),
			"bay_size": Vector3(maxf(0.28, shelf_w - 0.02), drawer_h, maxf(0.24, shelf_d - 0.02)),
			"wood_mat": ext_mat,
			"trim_mat": slat_mat,
			"parent_wardrobe_spot": self,
		})
		_shelf_drawer.set_interact_zones_monitorable(wardrobe_doors_open)

		# 4 horizontal wooden shelves + folded linen stacks / storage box
		var linen_cream := StandardMaterial3D.new()
		linen_cream.albedo_color = Color(0.62, 0.58, 0.50)
		linen_cream.roughness = 0.94
		var box_brown := StandardMaterial3D.new()
		box_brown.albedo_color = Color(0.42, 0.32, 0.21)
		box_brown.roughness = 0.92

		for s_idx: int in range(4):
			var sy: float = [0.44, 0.88, 1.32, 1.74][s_idx]
			_make_box(root, Vector3(shelf_d - 0.01, 0.026, shelf_w), int_mat, Vector3(shelf_cx, sy, shelf_cz))
			var stack_base_y := sy + 0.013
			if s_idx == 0:
				_make_box(root, Vector3(0.32, 0.075, shelf_w * 0.42), cloth_mat_a, Vector3(shelf_cx, stack_base_y + 0.0375, shelf_cz - shelf_w * 0.20))
				_make_box(root, Vector3(0.30, 0.068, shelf_w * 0.38), linen_cream, Vector3(shelf_cx, stack_base_y + 0.075 + 0.034, shelf_cz - shelf_w * 0.20))
				_make_box(root, Vector3(0.30, 0.085, shelf_w * 0.34), cloth_mat_b, Vector3(shelf_cx, stack_base_y + 0.0425, shelf_cz + shelf_w * 0.24))
			elif s_idx == 1:
				_make_box(root, Vector3(0.34, 0.072, shelf_w * 0.44), linen_cream, Vector3(shelf_cx, stack_base_y + 0.036, shelf_cz + shelf_w * 0.16))
				_make_box(root, Vector3(0.31, 0.072, shelf_w * 0.40), cloth_mat_a, Vector3(shelf_cx, stack_base_y + 0.072 + 0.036, shelf_cz + shelf_w * 0.16))
				_make_box(root, Vector3(0.28, 0.065, shelf_w * 0.34), cloth_mat_b, Vector3(shelf_cx, stack_base_y + 0.144 + 0.0325, shelf_cz + shelf_w * 0.16))
			elif s_idx == 2:
				_make_box(root, Vector3(0.36, 0.24, shelf_w * 0.52), box_brown, Vector3(shelf_cx, stack_base_y + 0.12, shelf_cz - shelf_w * 0.12))
			else:
				_make_box(root, Vector3(0.38, 0.16, shelf_w * 0.64), linen_cream, Vector3(shelf_cx, stack_base_y + 0.08, shelf_cz))

		# Split shelf-bay colliders so lower drawer bay (Y=0..0.42) stays raycastable while still blocking entry:
		#   1. Full-height solid vertical divider between hanging bay & shelf/drawer bay
		#   2. Solid upper shelf block (Y=0.42..body_h) across the entire -Z shelf compartment
		var solid_x_len := maxf(0.10, side_span_len - 0.02)
		var solid_x_mid := cab_front_start + f_sign * (solid_x_len * 0.5)
		_add_box_collider(shell_body, Vector3(solid_x_len, body_h, div_t), Vector3(solid_x_mid, body_h * 0.5, div_z))
		var upper_h := maxf(0.20, body_h - 0.42)
		_add_box_collider(shell_body, Vector3(solid_x_len, upper_h, shelf_w), Vector3(solid_x_mid, 0.42 + upper_h * 0.5, shelf_cz))

		# Brass hanging rail across ONLY the 1-person hanging bay (+Z half)
		var bay_w := _bay_z_max - _bay_z_min
		var bay_cz := (_bay_z_min + _bay_z_max) * 0.5
		var rail := MeshInstance3D.new()
		var rail_cm := CylinderMesh.new()
		rail_cm.top_radius = 0.012
		rail_cm.bottom_radius = 0.012
		rail_cm.height = maxf(0.2, bay_w - 0.02)
		rail_cm.material = brass_mat
		rail.mesh = rail_cm
		rail.position = Vector3(rail_x, rail_y, bay_cz)
		rail.rotation_degrees.x = 90.0
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rail)

		# Single hanging garment tucked neatly against outer +Z wall (keeps slat peek line clear)
		_make_box(root, Vector3(0.14, 0.72, 0.14), cloth_mat_b, Vector3(rail_x, rail_y - 0.38, _bay_z_max - 0.09))
	else:
		# Fallback for narrow wardrobes
		_bay_z_min = -inner_half_z
		_bay_z_max = inner_half_z
		var rail := MeshInstance3D.new()
		var rail_cm := CylinderMesh.new()
		rail_cm.top_radius = 0.012
		rail_cm.bottom_radius = 0.012
		rail_cm.height = maxf(0.2, inner_w)
		rail_cm.material = brass_mat
		rail.mesh = rail_cm
		rail.position = Vector3(rail_x, rail_y, 0.0)
		rail.rotation_degrees.x = 90.0
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rail)

		var cloth_z_off := inner_half_z - 0.11
		if cloth_z_off > 0.24:
			_make_box(root, Vector3(0.14, 0.72, 0.14), cloth_mat_a, Vector3(rail_x, rail_y - 0.38, -cloth_z_off))
			_make_box(root, Vector3(0.14, 0.66, 0.14), cloth_mat_b, Vector3(rail_x, rail_y - 0.35, cloth_z_off))

	# Hinged Louvered Front Doors
	var door_x := _cab_front_x - f_sign * 0.018
	var door_w := inner_half_z - 0.005
	var door_h := w_height - 2.0 * t

	_door_pivot_l = Node3D.new()
	_door_pivot_l.name = "DoorPivot_L"
	_door_pivot_l.position = Vector3(door_x, t, -inner_half_z)
	root.add_child(_door_pivot_l)
	_build_louvered_door_leaf(_door_pivot_l, 1.0, door_w, door_h, f_sign, ext_mat, slat_mat, brass_mat)

	_door_pivot_r = Node3D.new()
	_door_pivot_r.name = "DoorPivot_R"
	_door_pivot_r.position = Vector3(door_x, t, inner_half_z)
	root.add_child(_door_pivot_r)
	_build_louvered_door_leaf(_door_pivot_r, -1.0, door_w, door_h, f_sign, ext_mat, slat_mat, brass_mat)

	if _interact_zone and is_instance_valid(_interact_zone):
		var z_bot := 0.48 if _shelf_drawer != null else 0.0
		var z_h := maxf(0.5, w_height - z_bot)
		_interact_zone.position = Vector3(_cab_front_x, z_bot + z_h * 0.5, 0.0)
		for ch in _interact_zone.get_children():
			if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
				((ch as CollisionShape3D).shape as BoxShape3D).size = Vector3(0.32, z_h, w_width)

	_apply_door_pivots()


func _add_box_collider(body: StaticBody3D, sz: Vector3, pos: Vector3) -> CollisionShape3D:
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = pos
	body.add_child(cs)
	return cs


func _build_louvered_door_leaf(pivot: Node3D, z_dir: float, door_w: float, door_h: float, f_sign: float, frame_mat: Material, slat_mat: Material, knob_mat: Material) -> void:
	var leaf_thickness := 0.026
	var stile_w := 0.055
	var outer_z := z_dir * (stile_w * 0.5)
	var inner_z := z_dir * (door_w - stile_w * 0.5)

	_make_box(pivot, Vector3(leaf_thickness, door_h, stile_w), frame_mat, Vector3(0.0, door_h * 0.5, outer_z))
	_make_box(pivot, Vector3(leaf_thickness, door_h, stile_w), frame_mat, Vector3(0.0, door_h * 0.5, inner_z))

	var win_bot := clampf(1.22, 0.45, door_h - 0.45)
	var win_top := clampf(1.66, win_bot + 0.28, door_h - 0.08)
	var center_span_w := maxf(0.08, door_w - 2.0 * stile_w)
	var center_span_z := z_dir * (door_w * 0.5)

	_make_box(pivot, Vector3(leaf_thickness, win_bot, center_span_w), frame_mat, Vector3(0.0, win_bot * 0.5, center_span_z))
	var top_h := door_h - win_top
	if top_h > 0.01:
		_make_box(pivot, Vector3(leaf_thickness, top_h, center_span_w), frame_mat, Vector3(0.0, win_top + top_h * 0.5, center_span_z))

	var slat_count := 6
	var win_h := win_top - win_bot
	var step := win_h / float(slat_count + 1)
	for i: int in range(slat_count):
		var sy := win_bot + float(i + 1) * step
		var slat := _make_box(pivot, Vector3(0.022, 0.014, center_span_w), slat_mat, Vector3(0.0, sy, center_span_z))
		slat.rotation_degrees.z = -16.0 * f_sign

	var knob_x := f_sign * (leaf_thickness * 0.5 + 0.014)
	var knob_z := z_dir * (door_w - 0.065)
	_make_box(pivot, Vector3(0.024, 0.075, 0.020), knob_mat, Vector3(knob_x, minf(1.02, door_h * 0.55), knob_z))


func _upgrade_bed_visuals() -> void:
	if Engine.is_editor_hint():
		return
	var parent_3d := get_parent() as Node3D
	if parent_3d == null:
		return

	var old_root := get_node_or_null("RaisedBedFrameRoot")
	if old_root and is_instance_valid(old_root):
		old_root.queue_free()

	var base_mesh: MeshInstance3D = null
	var bw := 1.60
	var bl := 2.10
	var frame_mat: Material = null

	for ch in parent_3d.get_children():
		if ch is MeshInstance3D and ch.mesh is BoxMesh:
			var bm := ch.mesh as BoxMesh
			var sz := bm.size
			if absf(ch.position.y - 0.14) < 0.06 and sz.y < 0.35:
				base_mesh = ch
				bw = sz.x
				bl = sz.z
				frame_mat = bm.material
				break

	_prop_size = Vector3(bw, 0.65, bl)
	if base_mesh:
		base_mesh.visible = false
		for ch in parent_3d.get_children():
			if ch is MeshInstance3D and ch != base_mesh and ch.mesh is BoxMesh:
				var bsz := (ch.mesh as BoxMesh).size
				var is_headboard := (bsz.z < 0.16 and bsz.y > 0.60)
				if ch.position.y >= 0.35 and not is_headboard and not ch.has_meta("_bed_lifted"):
					ch.position.y += 0.10
					ch.set_meta("_bed_lifted", true)

	if frame_mat == null:
		var fallback := StandardMaterial3D.new()
		fallback.albedo_color = Color(0.28, 0.18, 0.10)
		fallback.roughness = 0.78
		frame_mat = fallback

	var slat_mat := StandardMaterial3D.new()
	slat_mat.albedo_color = Color(0.16, 0.11, 0.07)
	slat_mat.roughness = 0.90

	var root := Node3D.new()
	root.name = "RaisedBedFrameRoot"
	add_child(root)

	var leg_h := 0.304
	var leg_x := bw * 0.5 - 0.05
	var leg_z := bl * 0.5 - 0.05
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_make_box(root, Vector3(0.08, leg_h, 0.08), frame_mat, Vector3(sx * leg_x, 0.006 + leg_h * 0.5, sz * leg_z))

	_make_box(root, Vector3(bw, 0.08, 0.05), frame_mat, Vector3(0.0, 0.35, -bl * 0.5 + 0.025))
	_make_box(root, Vector3(bw, 0.08, 0.05), frame_mat, Vector3(0.0, 0.35, bl * 0.5 - 0.025))
	_make_box(root, Vector3(0.05, 0.08, bl - 0.10), frame_mat, Vector3(-bw * 0.5 + 0.025, 0.35, 0.0))
	_make_box(root, Vector3(0.05, 0.08, bl - 0.10), frame_mat, Vector3(bw * 0.5 - 0.025, 0.35, 0.0))

	_make_box(root, Vector3(bw - 0.10, 0.022, bl - 0.10), slat_mat, Vector3(0.0, 0.382, 0.0))
	for i: int in range(4):
		var slat_z := lerpf(-bl * 0.34, bl * 0.34, float(i) / 3.0)
		_make_box(root, Vector3(bw - 0.10, 0.018, 0.07), frame_mat, Vector3(0.0, 0.360, slat_z))


func _make_box(parent_node: Node3D, sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent_node.add_child(mi)
	return mi


func is_wardrobe_closed() -> bool:
	return spot_kind == SpotKind.WARDROBE and (not wardrobe_doors_open) and _door_current_angle <= deg_to_rad(8.0)


func is_world_point_inside_wardrobe(world_pos: Vector3) -> bool:
	if spot_kind != SpotKind.WARDROBE or not is_inside_tree():
		return false
	var lp := to_local(world_pos)
	var min_x := minf(_cab_back_x, _cab_front_x) - 0.04
	var max_x := maxf(_cab_back_x, _cab_front_x) + 0.04
	return lp.x >= min_x and lp.x <= max_x and lp.z >= (_bay_z_min - 0.04) and lp.z <= (_bay_z_max + 0.04) and lp.y >= -0.35 and lp.y <= _prop_size.y


func can_interact(actor: Node) -> bool:
	if actor != null:
		if actor.has_method("is_seated_in_car") and bool(actor.is_seated_in_car()):
			return false
		if actor.has_method("is_under_bed_hiding") and bool(actor.is_under_bed_hiding()):
			return false
		if spot_kind == SpotKind.UNDER_BED and actor.has_method("is_player_hiding") and bool(actor.is_player_hiding()):
			return false
	return true


func get_prompt_for(_actor: Node) -> String:
	if spot_kind == SpotKind.WARDROBE:
		return "Close Wardrobe" if wardrobe_doors_open else "Open Wardrobe"
	if occupant_peer_id > 0:
		return "Hiding Spot Occupied"
	return "Hide Under Bed"


func get_front_stand_world_pos() -> Vector3:
	if spot_kind == SpotKind.WARDROBE:
		var p3d := get_parent() as Node3D
		if p3d != null:
			var bay_cz := (_bay_z_min + _bay_z_max) * 0.5
			var stand := p3d.to_global(Vector3(_cab_front_x + _get_effective_front_sign() * 0.58, 0.0, bay_cz))
			stand.y = global_position.y
			return stand
	if _active_exit_pos != Vector3.ZERO:
		return _active_exit_pos
	var parent_3d := get_parent() as Node3D
	if parent_3d == null:
		return global_position
	var b := parent_3d.global_transform.basis
	var dir: Vector3 = b.z
	dir.y = 0.0
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	dir = dir.normalized()
	return Vector3(parent_3d.global_position.x, global_position.y, parent_3d.global_position.z) + dir * (_prop_size.z * 0.5 + 0.58)


func _collect_exclude_rids() -> Array[RID]:
	var ex: Array[RID] = []
	var parent_node := get_parent()
	if parent_node:
		if parent_node is CollisionObject3D:
			ex.append((parent_node as CollisionObject3D).get_rid())
		for ch in parent_node.get_children():
			if ch is CollisionObject3D:
				ex.append((ch as CollisionObject3D).get_rid())
	if is_inside_tree():
		for p in get_tree().get_nodes_in_group("players"):
			if is_instance_valid(p) and p is CollisionObject3D:
				ex.append((p as CollisionObject3D).get_rid())
	return ex


func _probe_ray_dist(space: PhysicsDirectSpaceState3D, origin: Vector3, dir_xz: Vector3, max_dist: float, ex: Array[RID]) -> float:
	var q := PhysicsRayQueryParameters3D.create(origin, origin + dir_xz * max_dist, 1, ex)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return max_dist + 0.5
	return origin.distance_to(hit["position"] as Vector3)


func _is_side_clear(space: PhysicsDirectSpaceState3D, center_y: Vector3, dir_w: Vector3, half_ext: float, ex: Array[RID]) -> bool:
	var lat := Vector3(-dir_w.z, 0.0, dir_w.x) * 0.22
	var start_dist := half_ext + 0.08
	var end_dist := half_ext + 0.85
	for off: Vector3 in [Vector3.ZERO, lat, -lat]:
		var p_from := center_y + off + dir_w * start_dist
		var p_to := center_y + off + dir_w * end_dist
		var q := PhysicsRayQueryParameters3D.create(p_from, p_to, 1, ex)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		if not space.intersect_ray(q).is_empty():
			return false
	return true


func toggle_wardrobe_doors(actor: Node = null) -> void:
	if spot_kind != SpotKind.WARDROBE:
		return
	if actor != null and actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	_request_set_wardrobe_doors(not wardrobe_doors_open, false)


func _is_online_mp() -> bool:
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	return mp != null and mp.multiplayer_peer != null and not (mp.multiplayer_peer is OfflineMultiplayerPeer)


func _request_set_wardrobe_doors(open: bool, forced_by_enemy: bool) -> void:
	if not _is_online_mp():
		_apply_wardrobe_doors(open, forced_by_enemy)
	elif multiplayer.is_server():
		_rpc_apply_wardrobe_doors.rpc(open, forced_by_enemy)
	else:
		_rpc_request_wardrobe_doors.rpc_id(1, open)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_wardrobe_doors(open: bool) -> void:
	if not multiplayer.is_server() or spot_kind != SpotKind.WARDROBE:
		return
	_rpc_apply_wardrobe_doors.rpc(open, false)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_wardrobe_doors(open: bool, forced_by_enemy: bool) -> void:
	_apply_wardrobe_doors(open, forced_by_enemy)


func _apply_wardrobe_doors(open: bool, forced_by_enemy: bool) -> void:
	if spot_kind != SpotKind.WARDROBE:
		return
	wardrobe_doors_open = open
	if open:
		_door_speed = 18.0 if forced_by_enemy else 9.0
		_door_target_angle = deg_to_rad(96.0 if forced_by_enemy else 82.0)
		if forced_by_enemy:
			_play_sfx(_cached_slam_open, 1.0, 4.0)
		else:
			_play_sfx(_cached_creak_open, 1.0, 0.0)
	else:
		_door_speed = 9.0
		_door_target_angle = 0.0
		_play_sfx(_cached_creak_close, 1.0, 0.0)
		_nudge_threshold_players()

	if _front_door_blocker_col and is_instance_valid(_front_door_blocker_col):
		_front_door_blocker_col.disabled = open
	_sync_wardrobe_drawer_state()


func _sync_wardrobe_drawer_state() -> void:
	if _shelf_drawer and is_instance_valid(_shelf_drawer):
		_shelf_drawer.set_interact_zones_monitorable(wardrobe_doors_open)
		if not wardrobe_doors_open:
			_shelf_drawer.force_close_local()


func _nudge_threshold_players() -> void:
	if not is_inside_tree():
		return
	var f_sign := _get_effective_front_sign()
	var mid_x := (_cab_back_x + _cab_front_x) * 0.5
	for p in get_tree().get_nodes_in_group("players"):
		if not (p is Node3D) or not is_instance_valid(p):
			continue
		if not p.is_multiplayer_authority():
			continue
		var p3d := p as Node3D
		var lp := to_local(p3d.global_position)
		if absf(lp.x - _cab_front_x) < 0.24 and lp.z >= (_bay_z_min - 0.06) and lp.z <= (_bay_z_max + 0.06):
			var signed_dist := (lp.x - _cab_front_x) * f_sign
			var target_local_x := mid_x if signed_dist <= 0.0 else (_cab_front_x + f_sign * 0.34)
			var nudged := to_global(Vector3(target_local_x, lp.y, lp.z))
			nudged.y = p3d.global_position.y
			p3d.global_position = nudged


func interact_from(actor: Node) -> void:
	if actor == null or not actor.is_multiplayer_authority():
		return
	if not can_interact(actor):
		return
	if spot_kind == SpotKind.WARDROBE:
		toggle_wardrobe_doors(actor)
		return
	if occupant_peer_id > 0:
		if actor.has_method("show_hint_notice"):
			actor.show_hint_notice("Someone is already hiding here.")
		return

	var peer_id := _resolve_peer_id(actor)
	var parent_3d := get_parent() as Node3D
	var center := parent_3d.global_position if parent_3d else global_position
	var actor_pos := (actor as Node3D).global_position
	var floor_y := actor_pos.y
	var w3d := get_world_3d()
	var space := w3d.direct_space_state if w3d else null
	var ex := _collect_exclude_rids()

	var hide_pos := Vector3(center.x, floor_y, center.z)
	var exit_pos := actor_pos
	var out_dir := Vector3(0.0, 0.0, 1.0)

	if parent_3d != null:
		var basis := parent_3d.global_transform.basis
		var to_actor := actor_pos - center
		to_actor.y = 0.0
		var actor_dir := to_actor.normalized() if to_actor.length_squared() > 0.001 else Vector3.BACK
		var candidates: Array[Dictionary] = [
			{"dir": basis.z, "ext": _prop_size.z * 0.5},
			{"dir": basis.x, "ext": _prop_size.x * 0.5},
			{"dir": -basis.x, "ext": _prop_size.x * 0.5},
		]
		var best_dir := Vector3.ZERO
		var best_ext := _prop_size.z * 0.5
		var best_dot := -INF
		var fallback_dir := Vector3.BACK
		var fallback_ext := _prop_size.z * 0.5

		for idx: int in range(candidates.size()):
			var d_vec := candidates[idx]["dir"] as Vector3
			d_vec.y = 0.0
			if d_vec.length_squared() < 0.0001:
				continue
			d_vec = d_vec.normalized()
			var ext := float(candidates[idx]["ext"])
			if idx == 0:
				fallback_dir = d_vec
				fallback_ext = ext
			var clear := true if space == null else _is_side_clear(space, Vector3(center.x, floor_y + 0.35, center.z), d_vec, ext, ex)
			if clear:
				var dot_val := d_vec.dot(actor_dir)
				if dot_val > best_dot:
					best_dot = dot_val
					best_dir = d_vec
					best_ext = ext

		if best_dir == Vector3.ZERO:
			out_dir = fallback_dir
			best_ext = fallback_ext
		else:
			out_dir = best_dir

		hide_pos = Vector3(center.x, floor_y, center.z) + out_dir * (best_ext * 0.32)
		exit_pos = Vector3(center.x, floor_y, center.z) + out_dir * (best_ext + 0.58)

	var face_yaw := atan2(-out_dir.x, -out_dir.z)

	if not _is_online_mp():
		_apply_hiding(true, peer_id, hide_pos, exit_pos, face_yaw)
	elif multiplayer.is_server():
		if occupant_peer_id <= 0:
			_rpc_apply_hiding.rpc(true, peer_id, hide_pos, exit_pos, face_yaw)
	else:
		_rpc_request_hiding.rpc_id(1, true, hide_pos, exit_pos, face_yaw)


func request_exit(actor: Node) -> void:
	if actor == null or not actor.is_multiplayer_authority():
		return
	if spot_kind != SpotKind.UNDER_BED:
		return
	var peer_id := _resolve_peer_id(actor)
	if occupant_peer_id != peer_id:
		return
	if not _is_online_mp():
		_apply_hiding(false, peer_id, Vector3.ZERO, _active_exit_pos, 0.0)
	elif multiplayer.is_server():
		_rpc_apply_hiding.rpc(false, peer_id, Vector3.ZERO, _active_exit_pos, 0.0)
	else:
		_rpc_request_hiding.rpc_id(1, false, Vector3.ZERO, _active_exit_pos, 0.0)


func force_open_by_enemy() -> void:
	if spot_kind == SpotKind.WARDROBE:
		_request_set_wardrobe_doors(true, true)
		return
	if not _is_online_mp():
		_apply_force_open_by_enemy()
	elif multiplayer.is_server():
		_rpc_force_open_by_enemy.rpc()


@rpc("authority", "call_local", "reliable")
func _rpc_force_open_by_enemy() -> void:
	_apply_force_open_by_enemy()


func _apply_force_open_by_enemy() -> void:
	_play_sfx(_cached_rustle, 0.85, 2.0)


func request_clear_occupant(peer_id: int) -> void:
	if not _is_online_mp():
		clear_occupant(peer_id)
	elif multiplayer.is_server():
		_rpc_clear_occupant.rpc(peer_id)
	else:
		_rpc_request_clear_occupant.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_clear_occupant() -> void:
	if not multiplayer.is_server():
		return
	var sid := multiplayer.get_remote_sender_id()
	if sid > 0:
		_rpc_clear_occupant.rpc(sid)


@rpc("authority", "call_local", "reliable")
func _rpc_clear_occupant(peer_id: int) -> void:
	clear_occupant(peer_id)


func clear_occupant(peer_id: int) -> void:
	if spot_kind == SpotKind.WARDROBE:
		if peer_id <= 0:
			wardrobe_doors_open = false
			_door_target_angle = 0.0
			_door_current_angle = 0.0
			_apply_door_pivots()
			if _front_door_blocker_col and is_instance_valid(_front_door_blocker_col):
				_front_door_blocker_col.disabled = false
			_sync_wardrobe_drawer_state()
		return
	if occupant_peer_id == peer_id:
		occupant_peer_id = -1
		_active_exit_pos = Vector3.ZERO


func get_state_dict() -> Dictionary:
	return {
		"doors_open": wardrobe_doors_open,
		"occupant": occupant_peer_id,
		"exit_pos": _active_exit_pos,
	}


func apply_state_dict(d: Dictionary) -> void:
	if spot_kind == SpotKind.WARDROBE:
		wardrobe_doors_open = bool(d.get("doors_open", false))
		_door_target_angle = deg_to_rad(82.0) if wardrobe_doors_open else 0.0
		_door_current_angle = _door_target_angle
		_apply_door_pivots()
		if _front_door_blocker_col and is_instance_valid(_front_door_blocker_col):
			_front_door_blocker_col.disabled = wardrobe_doors_open
		_sync_wardrobe_drawer_state()
	else:
		occupant_peer_id = int(d.get("occupant", -1))
		var ep: Variant = d.get("exit_pos", Vector3.ZERO)
		_active_exit_pos = ep if ep is Vector3 else Vector3.ZERO


func close_for_new_day() -> void:
	wardrobe_doors_open = false
	_door_target_angle = 0.0
	_door_current_angle = 0.0
	_apply_door_pivots()
	if _front_door_blocker_col and is_instance_valid(_front_door_blocker_col):
		_front_door_blocker_col.disabled = false
	_sync_wardrobe_drawer_state()
	occupant_peer_id = -1
	_active_exit_pos = Vector3.ZERO


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_hiding(entering: bool, hide_pos: Vector3, exit_pos: Vector3, face_yaw: float) -> void:
	if not multiplayer.is_server() or spot_kind != SpotKind.UNDER_BED:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	if entering:
		if occupant_peer_id > 0:
			return
		_rpc_apply_hiding.rpc(true, sender_id, hide_pos, exit_pos, face_yaw)
	else:
		if occupant_peer_id != sender_id:
			return
		var resolved_exit := _active_exit_pos if _active_exit_pos != Vector3.ZERO else exit_pos
		_rpc_apply_hiding.rpc(false, sender_id, Vector3.ZERO, resolved_exit, 0.0)


@rpc("authority", "call_local", "reliable")
func _rpc_apply_hiding(entering: bool, peer_id: int, hide_pos: Vector3, exit_pos: Vector3, face_yaw: float) -> void:
	_apply_hiding(entering, peer_id, hide_pos, exit_pos, face_yaw)


func _apply_hiding(entering: bool, peer_id: int, hide_pos: Vector3, exit_pos: Vector3, face_yaw: float) -> void:
	if spot_kind != SpotKind.UNDER_BED:
		return
	if entering:
		if occupant_peer_id > 0:
			return
		occupant_peer_id = peer_id
		_active_exit_pos = exit_pos
		_play_sfx(_cached_rustle, 1.0, 0.0)
		var p_node := _find_player_by_peer_id(peer_id)
		if p_node and p_node.has_method("enter_hiding_spot"):
			p_node.enter_hiding_spot(self, hide_pos, exit_pos, face_yaw, 52.0, spot_kind)
	else:
		if occupant_peer_id != peer_id:
			return
		occupant_peer_id = -1
		var fallback := exit_pos if exit_pos != Vector3.ZERO else get_front_stand_world_pos()
		_active_exit_pos = Vector3.ZERO
		_play_sfx(_cached_rustle, 0.94, 0.0)
		var p_node := _find_player_by_peer_id(peer_id)
		if p_node and p_node.has_method("exit_hiding_spot"):
			p_node.exit_hiding_spot(fallback)


func _resolve_peer_id(actor: Node) -> int:
	var auth := actor.get_multiplayer_authority()
	if auth > 0:
		return auth
	var nm_id := str(actor.name).to_int()
	return nm_id if nm_id > 0 else 1


func _find_player_by_peer_id(peer_id: int) -> Node3D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is Node3D and _resolve_peer_id(p) == peer_id:
			return p as Node3D
	return null


func _play_sfx(stream: AudioStreamWAV, pitch: float, vol_db: float) -> void:
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and stream:
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = pitch
		_sfx_player.volume_db = vol_db
		_sfx_player.play()


static func _ensure_cached_sfx() -> void:
	if _cached_creak_open == null:
		_cached_creak_open = _synth_wood_creak(0.28, 115.0, 230.0, 0.25)
	if _cached_creak_close == null:
		_cached_creak_close = _synth_latch_click()
	if _cached_slam_open == null:
		_cached_slam_open = _synth_wood_slam()
	if _cached_rustle == null:
		_cached_rustle = _synth_cloth_rustle()


static func _synth_wood_creak(dur: float, f1: float, f2: float, amp: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * amp
		var sig := (sin(TAU * f1 * t) * 0.55 + sin(TAU * f2 * t + sin(TAU * 18.0 * t) * 1.4) * 0.35) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


static func _synth_latch_click() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.11
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var thud := sin(TAU * 95.0 * t) * exp(-t * 36.0) * 0.32
		var latch := sin(TAU * 620.0 * t) * exp(-maxf(0.0, t - 0.03) * 85.0) * (0.20 if t >= 0.03 else 0.0)
		var s := clampi(int((thud + latch) * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


static func _synth_wood_slam() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.34
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44109
	for i: int in range(n):
		var t := float(i) / float(rate)
		var boom := sin(TAU * lerpf(130.0, 48.0, minf(1.0, t * 5.0)) * t) * exp(-t * 14.0) * 0.65
		var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 26.0) * 0.45
		var rattle := sin(TAU * 210.0 * t) * exp(-t * 9.0) * 0.22
		var s := clampi(int(clampf(boom + crack + rattle, -0.95, 0.95) * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


static func _synth_cloth_rustle() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.26
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91823
	var lp := 0.0
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.28
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.24)
		var sig := lp * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
