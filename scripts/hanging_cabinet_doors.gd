class_name HangingCabinetDoors
extends StaticBody3D

## Double hinged wooden doors for the main hanging wall cabinet inside the
## under-stair storeroom. Disables its own collider while open so the player
## can aim at and interact with the hidden steel combination safe bolted inside.

var is_open: bool = false
var _left_pivot: Node3D = null
var _right_pivot: Node3D = null
var _col_shape: CollisionShape3D = null
var _tween: Tween = null


func setup(width: float, height: float, wood_mat: Material, trim_mat: Material, brass_mat: Material) -> void:
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	_col_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, 0.06)
	_col_shape.shape = bs
	_col_shape.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(_col_shape)

	var leaf_w := width * 0.5 - 0.008
	_left_pivot = Node3D.new()
	_left_pivot.name = "LeftDoorPivot"
	_left_pivot.position = Vector3(-width * 0.5, 0.0, 0.0)
	add_child(_left_pivot)
	_build_leaf(_left_pivot, leaf_w, height, 1.0, wood_mat, trim_mat, brass_mat)

	_right_pivot = Node3D.new()
	_right_pivot.name = "RightDoorPivot"
	_right_pivot.position = Vector3(width * 0.5, 0.0, 0.0)
	add_child(_right_pivot)
	_build_leaf(_right_pivot, leaf_w, height, -1.0, wood_mat, trim_mat, brass_mat)


func _build_leaf(pivot: Node3D, leaf_w: float, height: float, dir_x: float, wood_mat: Material, trim_mat: Material, brass_mat: Material) -> void:
	var c_wood := Color(0.46, 0.30, 0.17)
	if wood_mat is StandardMaterial3D and (wood_mat as StandardMaterial3D).albedo_texture == null:
		c_wood = (wood_mat as StandardMaterial3D).albedo_color
	var c_trim: Color = (trim_mat as StandardMaterial3D).albedo_color if (trim_mat is StandardMaterial3D and (trim_mat as StandardMaterial3D).albedo_texture == null) else Color(0.22, 0.14, 0.08)
	var c_brass: Color = (brass_mat as StandardMaterial3D).albedo_color if brass_mat is StandardMaterial3D else Color(0.76, 0.60, 0.24)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cx := dir_x * (leaf_w * 0.5)
	_append_box(st, Vector3(leaf_w, height, 0.026), Vector3(cx, height * 0.5, 0.0), c_wood)
	# Frame rails
	_append_box(st, Vector3(leaf_w - 0.06, 0.036, 0.012), Vector3(cx, height - 0.06, 0.016), c_trim)
	_append_box(st, Vector3(leaf_w - 0.06, 0.036, 0.012), Vector3(cx, 0.06, 0.016), c_trim)
	_append_box(st, Vector3(0.036, height - 0.12, 0.012), Vector3(cx - (leaf_w * 0.5 - 0.048), height * 0.5, 0.016), c_trim)
	_append_box(st, Vector3(0.036, height - 0.12, 0.012), Vector3(cx + (leaf_w * 0.5 - 0.048), height * 0.5, 0.016), c_trim)
	# Brass knob near center seam
	var knob_x := dir_x * (leaf_w - 0.055)
	_append_box(st, Vector3(0.028, 0.028, 0.034), Vector3(knob_x, height * 0.42, 0.026), c_brass)

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.72
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(mi)


func get_interact_prompt() -> String:
	return "Close Wall Cabinet" if is_open else "Open Wall Cabinet"


func interact(_actor: Node = null) -> void:
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_rpc_toggle_open()


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_open() -> void:
	is_open = not is_open
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = is_open
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	var ang := deg_to_rad(-108.0) if is_open else 0.0
	if _left_pivot:
		_tween.tween_property(_left_pivot, "rotation:y", ang, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _right_pivot:
		_tween.tween_property(_right_pivot, "rotation:y", -ang, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _append_box(st: SurfaceTool, size: Vector3, center: Vector3, col: Color) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		[Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3(0, 0, 1)],
		[Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(0, 0, -1)],
		[Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(1, 0, 0)],
		[Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz), Vector3(-1, 0, 0)],
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(0, 1, 0)],
		[Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Vector3(0, -1, 0)],
	]
	for f in faces:
		st.set_color(col)
		st.set_normal(f[4])
		st.add_vertex(center + f[0])
		st.add_vertex(center + f[1])
		st.add_vertex(center + f[2])
		st.add_vertex(center + f[0])
		st.add_vertex(center + f[2])
		st.add_vertex(center + f[3])
