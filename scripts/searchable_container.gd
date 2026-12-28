class_name SearchableContainer
extends Node3D

## Physically openable & closable storage container (drawer, double cabinet, or fridge).
## Builds a hollow openable bay with animated drawer tray or swinging doors and hosts
## any stored WorldItemPickup physically inside its interior anchor.

enum ContainerKind {
	DRAWER = 0,
	DOUBLE_CABINET = 1,
	FRIDGE = 2,
}

const WORLD_ITEM_PICKUP_SCRIPT := preload("res://scripts/world_item_pickup.gd")
const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const UV_XRAY_SHADER := preload("res://shaders/uv_xray_item.gdshader")
static var _uv_halo_tex: ImageTexture = null


class ContainerInteractZone extends Area3D:
	var container_owner: SearchableContainer = null
	var door_side: int = 0  # 0 = single drawer/fridge, -1 = left cabinet door, +1 = right cabinet door

	func can_interact_with(actor: Node) -> bool:
		return container_owner != null and container_owner.can_actor_interact(actor)

	func get_interact_prompt() -> String:
		if container_owner:
			return container_owner.get_prompt_for_side(door_side)
		return ""

	func interact(actor: Node = null) -> void:
		if container_owner:
			container_owner.interact_from(actor, door_side)


var container_id: String = ""
var container_label: String = "Drawer"
var kind: int = ContainerKind.DRAWER
var is_large: bool = false
var is_open: bool = false
var is_left_open: bool = false
var is_right_open: bool = false
var stored_item_id: String = ""
var stored_item_label: String = ""
var parent_wardrobe_spot: Node = null

var _open_t: float = 0.0
var _open_left_t: float = 0.0
var _open_right_t: float = 0.0
var _slide_dist: float = 0.36
var _swing_angle: float = 1.85

var _anim_root: Node3D = null
var _drawer_node: Node3D = null
var _door_left_pivot: Node3D = null
var _door_right_pivot: Node3D = null
var _item_anchor: Node3D = null
var _pickup_node: Node3D = null
var _interact_zones: Array[ContainerInteractZone] = []

var _sfx_player: AudioStreamPlayer3D = null
var _sfx_slide: AudioStreamWAV = null
var _uv_clue_mesh: Node3D = null
var _uv_xray_mat: ShaderMaterial = null
var _uv_halo_mat: StandardMaterial3D = null
var _uv_xray_item_id: String = ""
var _uv_clue_alpha: float = 0.0
var _uv_clue_target: float = 0.0
var _uv_clue_accum: float = 0.0


func setup(
	p_id: String,
	p_label: String,
	box_size: Vector3,
	zone_offset: Vector3 = Vector3(0.0, 0.5, 0.0),
	_spawn_offset: Vector3 = Vector3(0.0, 0.85, 0.0),
	pull_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
) -> void:
	## Legacy positional wrapper forwarding to setup_container().
	var resolved_kind := ContainerKind.DRAWER
	var lower_lbl := p_label.to_lower()
	if "fridge" in lower_lbl or "refrigerator" in lower_lbl:
		resolved_kind = ContainerKind.FRIDGE
	elif "cabinet" in lower_lbl or "cupboard" in lower_lbl or "display" in lower_lbl or "armoire" in lower_lbl or "island" in lower_lbl:
		resolved_kind = ContainerKind.DOUBLE_CABINET
	setup_container({
		"id": p_id,
		"label": p_label,
		"kind": resolved_kind,
		"front_dir": pull_dir,
		"is_large": resolved_kind != ContainerKind.DRAWER,
		"replace_parent_mesh": true,
		"fallback_size": box_size,
		"zone_offset_hint": zone_offset,
	})


func setup_container(cfg: Dictionary) -> void:
	container_id = str(cfg.get("id", ""))
	container_label = str(cfg.get("label", "Drawer"))
	kind = int(cfg.get("kind", ContainerKind.DRAWER))
	is_large = bool(cfg.get("is_large", kind != ContainerKind.DRAWER))
	parent_wardrobe_spot = cfg.get("parent_wardrobe_spot", null) as Node

	add_to_group("searchable_containers")

	var raw_front: Vector3 = cfg.get("front_dir", Vector3(0.0, 0.0, 1.0)) as Vector3
	var front := Vector3(raw_front.x, 0.0, raw_front.z)
	if front.length_squared() < 0.001:
		front = Vector3(0.0, 0.0, 1.0)
	front = front.normalized()

	var replace_parent := bool(cfg.get("replace_parent_mesh", false))
	var bay_center := Vector3.ZERO
	var bay_size := Vector3(0.46, 0.24, 0.40) # (width, height, depth) in container axes
	var body_mat: Material = cfg.get("wood_mat", null) as Material
	var trim_mat: Material = cfg.get("trim_mat", null) as Material
	var body_style := str(cfg.get("style", "pedestal"))

	if replace_parent:
		var info := _extract_parent_box_info(cfg.get("fallback_size", Vector3(0.6, 0.6, 0.6)) as Vector3)
		var p_size: Vector3 = info["size"]
		var p_center: Vector3 = info["center"]
		if body_mat == null:
			body_mat = info["material"] as Material
		if body_mat == null:
			body_mat = _make_mat(Color(0.44, 0.28, 0.16), 0.78, 0.05)

		_hide_original_box_mesh(info["mesh_node"] as MeshInstance3D, info["col_node"] as CollisionShape3D)
		var desk_chair := get_parent().get_node_or_null("DeskChair") as Node3D if get_parent() else null
		if desk_chair:
			desk_chair.position += _basis_right(front) * 0.65 + front * 0.25
			desk_chair.rotation.y -= 0.48

		# Convert parent world-axis BoxMesh (x, y, z) into container-local (width along X, height along Y, depth along Z)
		var depth_along_x := absf(front.x) > absf(front.z)
		var span_w := p_size.z if depth_along_x else p_size.x
		var span_d := p_size.x if depth_along_x else p_size.z
		var span_h := p_size.y

		var requested_w := float(cfg.get("bay_width", 0.0))
		var bay_w := clampf(requested_w if requested_w > 0.05 else span_w, 0.36, span_w)
		var offset_along_right := float(cfg.get("bay_right_offset", 0.0))

		if kind == ContainerKind.FRIDGE:
			bay_size = Vector3(bay_w, span_h, span_d)
			bay_center = p_center
			_build_hollow_fridge_shell(p_center, bay_size, front)
		elif kind == ContainerKind.DOUBLE_CABINET:
			var bay_h := float(cfg.get("bay_height", span_h))
			bay_size = Vector3(bay_w, bay_h, span_d)
			bay_center = p_center + _basis_right(front) * offset_along_right
			_build_hollow_cabinet_shell(p_center, Vector3(span_w, span_h, span_d), bay_size, offset_along_right, front, body_mat)
		else:
			# DRAWER style: apron drawer under top (desk/vanity/workbench) or top drawer of pedestal (nightstand)
			var drawer_h := clampf(float(cfg.get("bay_height", minf(span_h * 0.36, 0.22))), 0.15, span_h - 0.06)
			var top_thick := 0.045
			var bay_y := (p_center.y + span_h * 0.5) - top_thick - drawer_h * 0.5
			var d_width := clampf(requested_w if requested_w > 0.05 else minf(span_w - 0.08, 0.92), 0.34, span_w - 0.04)
			bay_size = Vector3(d_width, drawer_h, span_d)
			bay_center = Vector3(p_center.x, bay_y, p_center.z) + _basis_right(front) * offset_along_right
			_build_hollow_drawer_housing(
				p_center,
				Vector3(span_w, span_h, span_d),
				bay_size,
				bay_y,
				offset_along_right,
				front,
				body_mat,
				body_style
			)
	else:
		# Modular furnishings built their own outer frame & recessed colliders; we only populate the openable bay.
		bay_center = cfg.get("bay_center", Vector3.ZERO) as Vector3
		bay_size = cfg.get("bay_size", Vector3(0.75, 0.65, 0.42)) as Vector3
		if body_mat == null:
			body_mat = _make_mat(Color(0.42, 0.27, 0.16), 0.78, 0.05)

	if trim_mat == null:
		trim_mat = _make_mat(Color(0.24, 0.15, 0.09), 0.76, 0.06)

	var metal_mat := _make_mat(Color(0.72, 0.64, 0.42), 0.32, 0.78)
	if kind == ContainerKind.FRIDGE:
		metal_mat = _make_mat(Color(0.78, 0.80, 0.84), 0.25, 0.85)

	_anim_root = Node3D.new()
	_anim_root.name = "ContainerBay"
	_anim_root.transform = Transform3D(_container_basis(front), bay_center)
	add_child(_anim_root)

	if kind == ContainerKind.DRAWER:
		_build_drawer_mechanism(bay_size, body_mat, trim_mat, metal_mat)
	elif kind == ContainerKind.FRIDGE:
		_build_fridge_door_mechanism(bay_size, metal_mat)
	else:
		_build_double_cabinet_doors(bay_size, body_mat, trim_mat, metal_mat, bool(cfg.get("glass_doors", false)))

	_sfx_slide = _synth_slide()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "ContainerSfx"
	_sfx_player.position = bay_center + front * (bay_size.z * 0.45)
	_sfx_player.unit_size = 2.5
	_sfx_player.max_distance = 10.0
	add_child(_sfx_player)

	_apply_animation_poses(0.0, 0.0)
	_sync_pickup_visibility()
	_refresh_processing()


func set_stored_item(item_id: String, item_label: String) -> void:
	stored_item_id = item_id
	stored_item_label = item_label
	_clear_uv_xray_clue()
	_spawn_stored_pickup()
	_refresh_processing()


func get_prompt() -> String:
	return get_prompt_for_side(0)


func get_prompt_for_side(side: int = 0) -> String:
	if kind == ContainerKind.DOUBLE_CABINET:
		if side < 0:
			return "Close %s Left Door" % container_label if is_left_open else "Open %s Left Door" % container_label
		if side > 0:
			return "Close %s Right Door" % container_label if is_right_open else "Open %s Right Door" % container_label
	return "Close %s" % container_label if is_open else "Open %s" % container_label


func get_state_dict() -> Dictionary:
	return {
		"is_open": is_open,
		"is_left_open": is_left_open,
		"is_right_open": is_right_open,
	}


func apply_state_dict(state: Dictionary) -> void:
	if kind == ContainerKind.DOUBLE_CABINET:
		var fallback := bool(state.get("is_open", false))
		var target_l := bool(state.get("is_left_open", fallback))
		var target_r := bool(state.get("is_right_open", fallback))
		if target_l == is_left_open and target_r == is_right_open and (target_l or target_r) == is_open:
			return
		is_left_open = target_l
		is_right_open = target_r
		is_open = is_left_open or is_right_open
		_open_left_t = 1.0 if is_left_open else 0.0
		_open_right_t = 1.0 if is_right_open else 0.0
		_open_t = 1.0 if is_open else 0.0
		_apply_animation_poses(_open_left_t, _open_right_t)
		_sync_pickup_visibility()
		_refresh_processing()
		return

	var target_open := bool(state.get("is_open", false))
	if target_open == is_open:
		return
	is_open = target_open
	_open_t = 1.0 if is_open else 0.0
	_apply_animation_poses(_open_t, _open_t)
	_sync_pickup_visibility()
	_refresh_processing()


func can_actor_interact(actor: Node) -> bool:
	if parent_wardrobe_spot != null and is_instance_valid(parent_wardrobe_spot):
		if not bool(parent_wardrobe_spot.get("wardrobe_doors_open")):
			return false
		if actor is Node3D and parent_wardrobe_spot.has_method("is_world_point_inside_wardrobe"):
			if bool(parent_wardrobe_spot.is_world_point_inside_wardrobe((actor as Node3D).global_position)):
				return false
	return true


func set_interact_zones_monitorable(enabled: bool) -> void:
	for z in _interact_zones:
		if z and is_instance_valid(z):
			z.monitorable = enabled
	if _pickup_node and is_instance_valid(_pickup_node) and _pickup_node is Area3D:
		(_pickup_node as Area3D).monitorable = enabled and ((is_left_open or is_right_open) if kind == ContainerKind.DOUBLE_CABINET else is_open)


func force_close_local() -> void:
	if is_open or is_left_open or is_right_open:
		_apply_open_state(false, false)


func interact_from(actor: Node = null, side: int = 0) -> void:
	if not can_actor_interact(actor):
		return
	var is_offline := (multiplayer == null) or (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if kind == ContainerKind.DOUBLE_CABINET and side != 0:
		var cur_side := is_left_open if side < 0 else is_right_open
		var next_side := not cur_side
		if is_offline:
			_apply_side_open_state(side, next_side, true)
		elif multiplayer.is_server():
			_rpc_set_side_open.rpc(side, next_side)
		else:
			_rpc_request_toggle_side.rpc_id(1, side)
		return

	var next_open := not is_open
	if is_offline:
		_apply_open_state(next_open, true)
	elif multiplayer.is_server():
		_rpc_set_open.rpc(next_open)
	else:
		_rpc_request_toggle.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_toggle() -> void:
	if multiplayer.is_server():
		_rpc_set_open.rpc(not is_open)


@rpc("authority", "call_local", "reliable")
func _rpc_set_open(target_open: bool) -> void:
	_apply_open_state(target_open, true)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_toggle_side(side: int) -> void:
	if multiplayer.is_server():
		if kind == ContainerKind.DOUBLE_CABINET and side != 0:
			var cur_side := is_left_open if side < 0 else is_right_open
			_rpc_set_side_open.rpc(side, not cur_side)
		else:
			_rpc_set_open.rpc(not is_open)


@rpc("authority", "call_local", "reliable")
func _rpc_set_side_open(side: int, target_open: bool) -> void:
	_apply_side_open_state(side, target_open, true)


func _is_closed_for_uv() -> bool:
	if kind == ContainerKind.DOUBLE_CABINET:
		return (not is_left_open) and (not is_right_open)
	return not is_open


func _refresh_processing() -> void:
	var needs_anim := false
	if kind == ContainerKind.DOUBLE_CABINET:
		var tl := 1.0 if is_left_open else 0.0
		var tr := 1.0 if is_right_open else 0.0
		needs_anim = absf(_open_left_t - tl) > 0.001 or absf(_open_right_t - tr) > 0.001
	else:
		var t := 1.0 if is_open else 0.0
		needs_anim = absf(_open_t - t) > 0.001
	var needs_uv_clue := (
		(not stored_item_id.is_empty())
		and _is_closed_for_uv()
		and _pickup_node != null
		and is_instance_valid(_pickup_node)
	)
	set_process(needs_anim or needs_uv_clue or _uv_clue_alpha > 0.005)


func _process(delta: float) -> void:
	var anim_dirty := false
	if kind == ContainerKind.DOUBLE_CABINET:
		var tl := 1.0 if is_left_open else 0.0
		var tr := 1.0 if is_right_open else 0.0
		if absf(_open_left_t - tl) > 0.001:
			_open_left_t = move_toward(_open_left_t, tl, delta * 4.8)
			anim_dirty = true
		if absf(_open_right_t - tr) > 0.001:
			_open_right_t = move_toward(_open_right_t, tr, delta * 4.8)
			anim_dirty = true
		if anim_dirty:
			_open_t = maxf(_open_left_t, _open_right_t)
			_apply_animation_poses(_open_left_t, _open_right_t)
	else:
		var target := 1.0 if is_open else 0.0
		if absf(_open_t - target) > 0.001:
			_open_t = move_toward(_open_t, target, delta * 4.8)
			_apply_animation_poses(_open_t, _open_t)
			anim_dirty = true

	_update_uv_clue(delta)
	if not anim_dirty:
		_refresh_processing()


static func _get_uv_halo_texture() -> ImageTexture:
	if _uv_halo_tex != null:
		return _uv_halo_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - r, 0.0, 1.0), 2.3)
			img.set_pixel(x, y, Color(0.68, 0.34, 1.0, a))
	_uv_halo_tex = ImageTexture.create_from_image(img)
	return _uv_halo_tex


func _clear_uv_xray_clue() -> void:
	if _uv_clue_mesh != null and is_instance_valid(_uv_clue_mesh):
		if _uv_clue_mesh.get_parent():
			_uv_clue_mesh.get_parent().remove_child(_uv_clue_mesh)
		_uv_clue_mesh.queue_free()
	_uv_clue_mesh = null
	_uv_xray_mat = null
	_uv_halo_mat = null
	_uv_xray_item_id = ""
	_uv_clue_alpha = 0.0
	_uv_clue_target = 0.0


func _apply_xray_material_recursive(node: Node, mat: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in node.get_children():
		_apply_xray_material_recursive(ch, mat)


func _ensure_uv_clue_mesh() -> void:
	if _uv_clue_mesh != null and is_instance_valid(_uv_clue_mesh) and _uv_xray_item_id == stored_item_id:
		return
	_clear_uv_xray_clue()
	if stored_item_id.is_empty():
		return

	var xray_root := Node3D.new()
	xray_root.name = "UVXRayItemClue"
	xray_root.visible = false

	var host_parent: Node = self
	var anchor_pos := Vector3(0.0, 0.55, 0.0)
	if _item_anchor and is_instance_valid(_item_anchor):
		if _item_anchor.get_parent():
			host_parent = _item_anchor.get_parent()
		anchor_pos = _item_anchor.position
	elif _anim_root and is_instance_valid(_anim_root):
		host_parent = _anim_root
	host_parent.add_child(xray_root)
	xray_root.position = anchor_pos

	_uv_xray_mat = ShaderMaterial.new()
	_uv_xray_mat.shader = UV_XRAY_SHADER
	_uv_xray_mat.set_shader_parameter("reveal_strength", 0.0)

	var ghost_model: Node3D = ITEM_MODELS_SCRIPT.create_item(stored_item_id, false, false)
	if ghost_model:
		ghost_model.name = "XRayItemModel"
		var is_tool := stored_item_id in ["bolt_cutter", "crowbar"]
		var sc: float = 1.15 if is_tool else 1.45
		if not is_large:
			sc *= 0.75
		var is_small_clue := stored_item_id.begins_with("key_") or stored_item_id in ["car_key", "spark_plug", "gate_fuse", "sanity_pills"]
		if is_small_clue:
			sc *= 1.22
		ghost_model.scale = Vector3(sc, sc, sc)
		ghost_model.position = Vector3(0.0, 0.02, 0.0)
		ghost_model.rotation_degrees = Vector3(0.0, 26.0, 0.0)
		_apply_xray_material_recursive(ghost_model, _uv_xray_mat)
		xray_root.add_child(ghost_model)

	_uv_halo_mat = StandardMaterial3D.new()
	_uv_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_uv_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_uv_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_uv_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_uv_halo_mat.no_depth_test = true
	_uv_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_uv_halo_mat.albedo_texture = _get_uv_halo_texture()
	_uv_halo_mat.albedo_color = Color(0.72, 0.36, 1.0, 0.0)

	var halo := MeshInstance3D.new()
	halo.name = "UVXRayHalo"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.36, 0.36)
	halo.mesh = qm
	halo.position = Vector3(0.0, 0.08, 0.0)
	halo.material_override = _uv_halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	xray_root.add_child(halo)

	_uv_clue_mesh = xray_root
	_uv_xray_item_id = stored_item_id


func _update_uv_clue(delta: float) -> void:
	if stored_item_id.is_empty() or not _is_closed_for_uv() or _pickup_node == null or not is_instance_valid(_pickup_node):
		if _uv_clue_mesh and is_instance_valid(_uv_clue_mesh):
			_uv_clue_mesh.visible = false
		_uv_clue_alpha = 0.0
		_uv_clue_target = 0.0
		_refresh_processing()
		return
	_uv_clue_accum += delta
	if _uv_clue_accum >= 0.06:
		_uv_clue_accum = 0.0
		_ensure_uv_clue_mesh()
		var best_s := 0.0
		if _uv_clue_mesh and is_instance_valid(_uv_clue_mesh):
			for pl in get_tree().get_nodes_in_group("players"):
				if is_instance_valid(pl) and pl.is_multiplayer_authority():
					if str(pl.get("flashlight_mode")) == "uv" and bool(pl.get("flashlight_is_on")) and bool(pl.get("has_flashlight")) and (bool(pl.is_flashlight_slot_active()) if pl.has_method("is_flashlight_slot_active") else int(pl.get("active_slot")) == 0) and pl.has_method("get_uv_reveal_strength_at"):
						best_s = maxf(best_s, float(pl.get_uv_reveal_strength_at(_uv_clue_mesh.global_position)))
					break
		_uv_clue_target = best_s

	if _uv_clue_mesh == null or not is_instance_valid(_uv_clue_mesh):
		return

	_uv_clue_alpha = lerpf(_uv_clue_alpha, _uv_clue_target, clampf(delta * 10.0, 0.0, 1.0))
	if _uv_clue_alpha > 0.015:
		_uv_clue_mesh.visible = true
		if _uv_xray_mat:
			_uv_xray_mat.set_shader_parameter("reveal_strength", _uv_clue_alpha)
		if _uv_halo_mat:
			_uv_halo_mat.albedo_color.a = _uv_clue_alpha * 0.28
	else:
		_uv_clue_alpha = 0.0
		_uv_clue_mesh.visible = false


func _apply_side_open_state(side: int, next_open: bool, play_sfx: bool) -> void:
	if kind != ContainerKind.DOUBLE_CABINET or side == 0:
		_apply_open_state(next_open, play_sfx)
		return
	if side < 0:
		if is_left_open == next_open:
			return
		is_left_open = next_open
	else:
		if is_right_open == next_open:
			return
		is_right_open = next_open
	is_open = is_left_open or is_right_open
	if play_sfx and _sfx_player and is_instance_valid(_sfx_player) and _sfx_slide:
		_sfx_player.stream = _sfx_slide
		_sfx_player.pitch_scale = 1.04 if next_open else 0.88
		_sfx_player.play()
	_sync_pickup_visibility()
	_refresh_processing()


func _apply_open_state(next_open: bool, play_sfx: bool) -> void:
	if kind == ContainerKind.DOUBLE_CABINET:
		if is_left_open == next_open and is_right_open == next_open and is_open == next_open:
			return
		is_left_open = next_open
		is_right_open = next_open
		is_open = next_open
	else:
		if is_open == next_open:
			return
		is_open = next_open
	if play_sfx and _sfx_player and is_instance_valid(_sfx_player) and _sfx_slide:
		_sfx_player.stream = _sfx_slide
		_sfx_player.pitch_scale = 1.04 if is_open else 0.88
		_sfx_player.play()
	_sync_pickup_visibility()
	_refresh_processing()


func _apply_animation_poses(t_left: float, t_right: float) -> void:
	var eased_l := 1.0 - pow(1.0 - clampf(t_left, 0.0, 1.0), 3.0)
	var eased_r := 1.0 - pow(1.0 - clampf(t_right, 0.0, 1.0), 3.0)
	if _drawer_node and is_instance_valid(_drawer_node):
		_drawer_node.position = Vector3(0.0, 0.0, eased_l * _slide_dist)
	if _door_left_pivot and is_instance_valid(_door_left_pivot):
		_door_left_pivot.rotation.y = -eased_l * _swing_angle
	if _door_right_pivot and is_instance_valid(_door_right_pivot):
		_door_right_pivot.rotation.y = eased_r * _swing_angle


func _sync_pickup_visibility() -> void:
	var visible_now := (is_left_open or is_right_open) if kind == ContainerKind.DOUBLE_CABINET else is_open
	if _item_anchor and is_instance_valid(_item_anchor):
		_item_anchor.visible = visible_now
	if _pickup_node and is_instance_valid(_pickup_node):
		_pickup_node.visible = visible_now
		if _pickup_node is Area3D:
			var a := _pickup_node as Area3D
			a.monitorable = visible_now
		var pcol := _pickup_node.get_node_or_null("PickupCollision") as CollisionShape3D
		if pcol:
			pcol.disabled = not visible_now


func _spawn_stored_pickup() -> void:
	if _pickup_node and is_instance_valid(_pickup_node):
		if _pickup_node.get_parent():
			_pickup_node.get_parent().remove_child(_pickup_node)
		_pickup_node.queue_free()
		_pickup_node = null
	if stored_item_id.is_empty():
		return
	if _item_anchor == null or not is_instance_valid(_item_anchor):
		return

	var label := stored_item_label if not stored_item_label.is_empty() else stored_item_id.capitalize()
	var pickup := WORLD_ITEM_PICKUP_SCRIPT.new()
	pickup.name = "ContainerPickup_%s_%s" % [container_id, stored_item_id]
	_item_anchor.add_child(pickup)
	pickup.setup(stored_item_id, label)
	# Slightly scale down oversized pickups only inside compact drawers while keeping pickable Area3D generous
	if not is_large:
		var mdl := pickup.get_node_or_null("ItemModel") as Node3D
		if mdl:
			mdl.scale = Vector3(0.75, 0.75, 0.75)
	_pickup_node = pickup
	_sync_pickup_visibility()
	_refresh_processing()


func _build_drawer_mechanism(bay_size: Vector3, wood_mat: Material, trim_mat: Material, metal_mat: Material) -> void:
	var w := bay_size.x - 0.025
	var h := bay_size.y - 0.022
	var d := maxf(bay_size.z - 0.04, 0.28)
	_slide_dist = clampf(d * 0.82, 0.30, 0.44)

	_drawer_node = Node3D.new()
	_drawer_node.name = "DrawerSlideTray"
	_anim_root.add_child(_drawer_node)

	var inner_mat := _make_mat(Color(0.28, 0.20, 0.13), 0.90, 0.0)
	var wall_t := 0.022

	# Hollow 5-wall wooden drawer tray (walls seated cleanly above bottom & behind faceplate)
	_drawer_node.add_child(_make_box(Vector3(w, 0.024, d), inner_mat, Vector3(0.0, -h * 0.5 + 0.012, 0.0)))
	var side_d := maxf(d - wall_t - 0.032, 0.16)
	var side_z := wall_t * 0.5 - 0.016
	var side_h := maxf(h - 0.026, 0.06)
	_drawer_node.add_child(_make_box(Vector3(wall_t, side_h, side_d), wood_mat, Vector3(-w * 0.5 + wall_t * 0.5, 0.012, side_z)))
	_drawer_node.add_child(_make_box(Vector3(wall_t, side_h, side_d), wood_mat, Vector3(w * 0.5 - wall_t * 0.5, 0.012, side_z)))
	_drawer_node.add_child(_make_box(Vector3(w - wall_t * 2.0, side_h, wall_t), inner_mat, Vector3(0.0, 0.012, -d * 0.5 + wall_t * 0.5)))

	# Drawer front faceplate + proud bevel trim + handle sitting at front edge +bay_size.z * 0.5
	var front_z := bay_size.z * 0.5 - 0.015
	_drawer_node.add_child(_make_box(Vector3(w + 0.018, h + 0.008, 0.032), wood_mat, Vector3(0.0, 0.0, front_z)))
	_drawer_node.add_child(_make_box(Vector3(w * 0.88, h * 0.65, 0.010), trim_mat, Vector3(0.0, 0.0, front_z + 0.022)))
	_drawer_node.add_child(_make_box(Vector3(minf(w * 0.28, 0.16), 0.024, 0.034), metal_mat, Vector3(0.0, 0.0, front_z + 0.044)))

	# Physical item anchor inside the open drawer tray floor (clear of front face)
	_item_anchor = Node3D.new()
	_item_anchor.name = "ItemAnchor"
	_item_anchor.position = Vector3(0.0, -h * 0.5 + 0.045, 0.05)
	_drawer_node.add_child(_item_anchor)

	# InteractZone ONLY on the front faceplate/handle so looking down into the open tray hits WorldItemPickup cleanly!
	_attach_interact_zone(_drawer_node, Vector3(w + 0.01, maxf(h - 0.02, 0.10), 0.06), Vector3(0.0, -0.012, front_z + 0.025), "DrawerFrontInteract", 0)


func _build_double_cabinet_doors(bay_size: Vector3, wood_mat: Material, trim_mat: Material, metal_mat: Material, is_glass: bool) -> void:
	var w := bay_size.x
	var h := bay_size.y
	var d := bay_size.z
	var door_w := w * 0.5 - 0.012
	var door_h := h - 0.02
	var front_z := d * 0.5 - 0.015

	# Interior middle shelf (recessed behind front plane)
	var shelf_mat := _make_mat(Color(0.32, 0.22, 0.14), 0.85, 0.02)
	if h >= 0.55:
		_anim_root.add_child(_make_box(Vector3(w - 0.06, 0.028, d - 0.08), shelf_mat, Vector3(0.0, -h * 0.08, -0.02)))

	var door_fill_mat := trim_mat
	if is_glass:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.68, 0.80, 0.86, 0.36)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.14
		gm.metallic = 0.10
		door_fill_mat = gm

	# Left door hinge (swings outward via negative Y rotation) - independent click target
	_door_left_pivot = Node3D.new()
	_door_left_pivot.name = "DoorLeftPivot"
	_door_left_pivot.position = Vector3(-w * 0.5 + 0.008, 0.0, front_z)
	_anim_root.add_child(_door_left_pivot)
	_populate_door_leaf(_door_left_pivot, door_w, door_h, +1.0, wood_mat, door_fill_mat, metal_mat, is_glass)
	var zone_w := maxf(door_w - 0.03, 0.08)
	_attach_interact_zone(_door_left_pivot, Vector3(zone_w, door_h, 0.06), Vector3(zone_w * 0.5 + 0.005, 0.0, 0.012), "CabinetLeftInteract", -1)

	# Right door hinge (swings outward via positive Y rotation) - independent click target
	_door_right_pivot = Node3D.new()
	_door_right_pivot.name = "DoorRightPivot"
	_door_right_pivot.position = Vector3(w * 0.5 - 0.008, 0.0, front_z)
	_anim_root.add_child(_door_right_pivot)
	_populate_door_leaf(_door_right_pivot, door_w, door_h, -1.0, wood_mat, door_fill_mat, metal_mat, is_glass)
	_attach_interact_zone(_door_right_pivot, Vector3(zone_w, door_h, 0.06), Vector3(-zone_w * 0.5 - 0.005, 0.0, 0.012), "CabinetRightInteract", 1)

	# Item anchor sits on the interior shelf / floor inside the open cavity
	_item_anchor = Node3D.new()
	_item_anchor.name = "ItemAnchor"
	var anchor_y := (-h * 0.08 + 0.045) if h >= 0.55 else (-h * 0.5 + 0.055)
	_item_anchor.position = Vector3(0.0, anchor_y, -0.02)
	_anim_root.add_child(_item_anchor)


func _populate_door_leaf(
	pivot: Node3D,
	door_w: float,
	door_h: float,
	dir_sign: float,
	frame_mat: Material,
	inset_mat: Material,
	handle_mat: Material,
	is_glass: bool
) -> void:
	var cx := dir_sign * (door_w * 0.5)
	if is_glass:
		var stile := 0.045
		pivot.add_child(_make_box(Vector3(stile, door_h, 0.028), frame_mat, Vector3(dir_sign * stile * 0.5, 0.0, 0.0)))
		pivot.add_child(_make_box(Vector3(stile, door_h, 0.028), frame_mat, Vector3(dir_sign * (door_w - stile * 0.5), 0.0, 0.0)))
		pivot.add_child(_make_box(Vector3(door_w - stile * 2.0, stile, 0.028), frame_mat, Vector3(cx, door_h * 0.5 - stile * 0.5, 0.0)))
		pivot.add_child(_make_box(Vector3(door_w - stile * 2.0, stile, 0.028), frame_mat, Vector3(cx, -door_h * 0.5 + stile * 0.5, 0.0)))
		pivot.add_child(_make_box(Vector3(maxf(door_w - stile * 2.0, 0.05), maxf(door_h - stile * 2.0, 0.05), 0.014), inset_mat, Vector3(cx, 0.0, 0.0)))
	else:
		pivot.add_child(_make_box(Vector3(door_w, door_h, 0.028), frame_mat, Vector3(cx, 0.0, 0.0)))
		pivot.add_child(_make_box(Vector3(maxf(door_w * 0.72, 0.06), maxf(door_h * 0.74, 0.08), 0.010), inset_mat, Vector3(cx, 0.0, 0.020)))

	var handle_x := dir_sign * (door_w - 0.055)
	pivot.add_child(_make_box(Vector3(0.024, minf(door_h * 0.24, 0.14), 0.032), handle_mat, Vector3(handle_x, 0.0, 0.038)))


func _build_fridge_door_mechanism(bay_size: Vector3, metal_mat: Material) -> void:
	var w := bay_size.x - 0.028
	var h := bay_size.y - 0.04
	var d := bay_size.z
	var door_w := w
	var front_z := d * 0.5 - 0.022

	var door_mat := _make_mat(Color(0.86, 0.88, 0.90), 0.32, 0.12)
	var seal_mat := _make_mat(Color(0.55, 0.58, 0.62), 0.70, 0.05)

	# Single tall hinged door pivoted on the right edge (handle on left edge)
	_door_right_pivot = Node3D.new()
	_door_right_pivot.name = "FridgeDoorPivot"
	_door_right_pivot.position = Vector3(bay_size.x * 0.5 - 0.014, 0.0, front_z)
	_anim_root.add_child(_door_right_pivot)

	var cx := -door_w * 0.5
	_door_right_pivot.add_child(_make_box(Vector3(door_w, h, 0.055), door_mat, Vector3(cx, 0.0, 0.0)))
	_door_right_pivot.add_child(_make_box(Vector3(door_w - 0.04, h - 0.04, 0.014), seal_mat, Vector3(cx, 0.0, -0.036)))
	# Horizontal freezer divider seam & twin stainless handle bars (inset on X so edges don't Z-fight door frame)
	_door_right_pivot.add_child(_make_box(Vector3(door_w - 0.020, 0.018, 0.060), seal_mat, Vector3(cx, h * 0.18, 0.0)))
	_door_right_pivot.add_child(_make_box(Vector3(0.030, 0.42, 0.044), metal_mat, Vector3(-door_w + 0.075, -0.06, 0.052)))
	_door_right_pivot.add_child(_make_box(Vector3(0.030, 0.24, 0.044), metal_mat, Vector3(-door_w + 0.075, h * 0.32, 0.052)))

	_attach_interact_zone(_door_right_pivot, Vector3(door_w, h, 0.10), Vector3(cx, 0.0, 0.02), "FridgeDoorInteract", 0)

	_item_anchor = Node3D.new()
	_item_anchor.name = "ItemAnchor"
	_item_anchor.position = Vector3(0.0, -h * 0.16 + 0.045, -0.02)
	_anim_root.add_child(_item_anchor)


func _build_hollow_fridge_shell(p_center: Vector3, bay_size: Vector3, front: Vector3) -> void:
	var outer_mat := _make_mat(Color(0.84, 0.86, 0.88), 0.35, 0.10)
	var liner_mat := _make_mat(Color(0.88, 0.93, 0.96), 0.28, 0.02)
	var shelf_mat := _make_mat(Color(0.72, 0.86, 0.92, 0.55), 0.15, 0.05)
	shelf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var shell := _create_shell_root(p_center, front)
	var w := bay_size.x
	var h := bay_size.y
	var d := bay_size.z
	var t := 0.055

	# Outer shell: full height sides, inset top/bottom & back so zero corners overlap
	_add_shell_part(shell, Vector3(t, h, d - 0.04), outer_mat, Vector3(-w * 0.5 + t * 0.5, 0.0, -0.02), true)
	_add_shell_part(shell, Vector3(t, h, d - 0.04), outer_mat, Vector3(w * 0.5 - t * 0.5, 0.0, -0.02), true)
	_add_shell_part(shell, Vector3(w - t * 2.0, t, d - 0.04), outer_mat, Vector3(0.0, h * 0.5 - t * 0.5, -0.02), true)
	_add_shell_part(shell, Vector3(w - t * 2.0, t, d - 0.04), outer_mat, Vector3(0.0, -h * 0.5 + t * 0.5, -0.02), true)
	_add_shell_part(shell, Vector3(w - t * 2.0, h - t * 2.0, t), outer_mat, Vector3(0.0, 0.0, -d * 0.5 + t * 0.5), true)

	# Pale interior back liner (strictly inside shell walls) + visual shelves
	shell.add_child(_make_box(Vector3(w - t * 2.04, h - t * 2.04, 0.018), liner_mat, Vector3(0.0, 0.0, -d * 0.5 + t + 0.010)))
	for sy in [-h * 0.16, h * 0.16]:
		_add_shell_part(shell, Vector3(w - t * 2.2, 0.025, d - t - 0.10), shelf_mat, Vector3(0.0, sy, -0.02), false)


func _build_hollow_cabinet_shell(
	p_center: Vector3,
	full_size: Vector3,
	bay_size: Vector3,
	bay_right_offset: float,
	front: Vector3,
	mat: Material
) -> void:
	var shell := _create_shell_root(p_center, front)
	var fw := full_size.x
	var fh := full_size.y
	var fd := full_size.z
	var bw := bay_size.x
	var bh := minf(bay_size.y, fh - 0.06)
	var t := 0.04

	# Continuous top counter/cap slab + bottom kickplate
	var top_h := maxf((fh - bh) * 0.5, 0.045)
	_add_shell_part(shell, Vector3(fw, top_h, fd), mat, Vector3(0.0, fh * 0.5 - top_h * 0.5, 0.0), true)
	_add_shell_part(shell, Vector3(fw, 0.045, fd - 0.03), mat, Vector3(0.0, -fh * 0.5 + 0.0225, -0.015), true)

	# Solid left & right flanking wings (stop cleanly clear of bay walls)
	var bay_left_edge := bay_right_offset - bw * 0.5
	var bay_right_edge := bay_right_offset + bw * 0.5
	var left_wing_w := bay_left_edge - (-fw * 0.5)
	var right_wing_w := (fw * 0.5) - bay_right_edge
	var body_h := fh - top_h - 0.045
	var body_y := -fh * 0.5 + 0.045 + body_h * 0.5

	if left_wing_w > 0.06:
		_add_shell_part(shell, Vector3(left_wing_w, body_h, fd), mat, Vector3(-fw * 0.5 + left_wing_w * 0.5, body_y, 0.0), true)
	if right_wing_w > 0.06:
		_add_shell_part(shell, Vector3(right_wing_w, body_h, fd), mat, Vector3(fw * 0.5 - right_wing_w * 0.5, body_y, 0.0), true)

	# Hollow bay side walls + inset back wall (zero corner overlaps with wings or back)
	var wall_d := fd - 0.04 - t
	var wall_z := -0.02 + t * 0.5
	_add_shell_part(shell, Vector3(t, body_h, wall_d), mat, Vector3(bay_left_edge + t * 0.5 + 0.002, body_y, wall_z), true)
	_add_shell_part(shell, Vector3(t, body_h, wall_d), mat, Vector3(bay_right_edge - t * 0.5 - 0.002, body_y, wall_z), true)
	_add_shell_part(shell, Vector3(bw - 0.004, body_h, t), mat, Vector3(bay_right_offset, body_y, -fd * 0.5 + t * 0.5), true)


func _build_hollow_drawer_housing(
	p_center: Vector3,
	full_size: Vector3,
	bay_size: Vector3,
	bay_world_y: float,
	bay_right_offset: float,
	front: Vector3,
	mat: Material,
	body_style: String
) -> void:
	var shell := _create_shell_root(p_center, front)
	var fw := full_size.x
	var fh := full_size.y
	var fd := full_size.z
	var bw := bay_size.x
	var bh := bay_size.y
	var top_thick := 0.045
	var local_bay_y := bay_world_y - p_center.y

	# Solid tabletop / counter surface across full width & depth
	_add_shell_part(shell, Vector3(fw, top_thick, fd), mat, Vector3(0.0, fh * 0.5 - top_thick * 0.5, 0.0), true)

	# Drawer pocket back wall & side rails (non-overlapping corners)
	var rail_t := 0.032
	var pocket_d := maxf(fd - 0.04 - rail_t, 0.16)
	var pocket_z := -0.012 + rail_t * 0.5
	_add_shell_part(shell, Vector3(bw + rail_t * 2.0, bh + 0.02, rail_t), mat, Vector3(bay_right_offset, local_bay_y, -fd * 0.5 + rail_t * 0.5 + 0.005), true)
	_add_shell_part(shell, Vector3(rail_t, bh + 0.02, pocket_d), mat, Vector3(bay_right_offset - bw * 0.5 - rail_t * 0.5, local_bay_y, pocket_z), true)
	_add_shell_part(shell, Vector3(rail_t, bh + 0.02, pocket_d), mat, Vector3(bay_right_offset + bw * 0.5 + rail_t * 0.5, local_bay_y, pocket_z), true)

	var lower_h := (local_bay_y - bh * 0.5) - (-fh * 0.5) - 0.014
	if lower_h > 0.05:
		var lower_y := -fh * 0.5 + lower_h * 0.5
		if body_style == "desk" or body_style == "workbench":
			# Open knee/leg space with sturdy left & right end leg panels + inset back modesty panel
			var panel_w := maxf((fw - bw) * 0.5 - 0.055, 0.06)
			_add_shell_part(shell, Vector3(panel_w, lower_h, fd - 0.04), mat, Vector3(-fw * 0.5 + panel_w * 0.5 + 0.006, lower_y, -0.01), true)
			_add_shell_part(shell, Vector3(panel_w, lower_h, fd - 0.04), mat, Vector3(fw * 0.5 - panel_w * 0.5 - 0.006, lower_y, -0.01), true)
			var mid_span := maxf(fw - panel_w * 2.0 - 0.016, 0.10)
			if body_style == "desk":
				_add_shell_part(shell, Vector3(mid_span, lower_h * 0.72, 0.035), mat, Vector3(0.0, lower_y + lower_h * 0.14, -fd * 0.5 + 0.025), true)
			else:
				# Workbench lower cross-shelf trimmed between leg panels
				_add_shell_part(shell, Vector3(mid_span, 0.04, fd - 0.08), mat, Vector3(0.0, -fh * 0.5 + 0.14, 0.0), true)
		else:
			# Nightstand / closed lower pedestal carcass below the top drawer
			_add_shell_part(shell, Vector3(fw, lower_h, fd - 0.006), mat, Vector3(0.0, lower_y, 0.003), true)


func _create_shell_root(p_center: Vector3, front: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "HollowShellBody"
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = Transform3D(_container_basis(front), p_center)
	add_child(body)
	return body


func _add_shell_part(shell: StaticBody3D, sz: Vector3, mat: Material, pos: Vector3, with_col: bool) -> void:
	shell.add_child(_make_box(sz, mat, pos))
	if with_col:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		cs.position = pos
		shell.add_child(cs)


func _attach_interact_zone(parent_node: Node3D, sz: Vector3, pos: Vector3, zone_name: String, p_door_side: int = 0) -> void:
	var zone := ContainerInteractZone.new()
	zone.name = zone_name
	zone.container_owner = self
	zone.door_side = p_door_side
	zone.position = pos
	zone.collision_layer = 4
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = true
	zone.add_to_group("interactable")
	zone.set_meta("interactable", true)
	parent_node.add_child(zone)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	zone.add_child(col)
	_interact_zones.append(zone)


func _extract_parent_box_info(fallback_size: Vector3) -> Dictionary:
	var p := get_parent()
	var best_mesh: MeshInstance3D = null
	var best_col: CollisionShape3D = null
	if p:
		var direct_mesh := p.get_node_or_null("Mesh") as MeshInstance3D
		if direct_mesh and direct_mesh.mesh is BoxMesh:
			best_mesh = direct_mesh
		else:
			var largest_vol := -1.0
			for ch in p.get_children():
				if ch is MeshInstance3D:
					var mi := ch as MeshInstance3D
					if mi.mesh is BoxMesh and mi.position.y < 1.1:
						var bs := (mi.mesh as BoxMesh).size
						var vol := bs.x * bs.y * bs.z
						if vol > largest_vol:
							largest_vol = vol
							best_mesh = mi

		var direct_col := p.get_node_or_null("Collision") as CollisionShape3D
		if direct_col:
			best_col = direct_col
		elif best_mesh:
			var m_pos := best_mesh.position
			for ch in p.get_children():
				if ch is StaticBody3D:
					for sub in ch.get_children():
						if sub is CollisionShape3D and (sub as CollisionShape3D).position.distance_to(m_pos) < 0.08:
							best_col = sub as CollisionShape3D
							break

	var out_size := fallback_size
	var out_center := Vector3(0.0, fallback_size.y * 0.5, 0.0)
	var out_mat: Material = null
	if best_mesh and best_mesh.mesh is BoxMesh:
		var bm := best_mesh.mesh as BoxMesh
		out_size = bm.size
		out_center = best_mesh.position
		out_mat = bm.material

	return {
		"mesh_node": best_mesh,
		"col_node": best_col,
		"size": out_size,
		"center": out_center,
		"material": out_mat,
	}


func _hide_original_box_mesh(mi: MeshInstance3D, cs: CollisionShape3D) -> void:
	if mi and is_instance_valid(mi):
		mi.visible = false
	if cs and is_instance_valid(cs):
		cs.disabled = true


func _container_basis(front: Vector3) -> Basis:
	var z_axis := front.normalized()
	var y_axis := Vector3.UP
	var x_axis := y_axis.cross(z_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)


func _basis_right(front: Vector3) -> Vector3:
	return Vector3.UP.cross(front.normalized()).normalized()


func _make_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	return mi


func _make_mat(col: Color, rough: float, met: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _synth_slide() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.24
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.30
		var rumble := sin(TAU * (150.0 + t * 180.0) * t) * 0.55 + sin(TAU * 310.0 * t) * 0.25
		var s := clampi(int(rumble * env * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
