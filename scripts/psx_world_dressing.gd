class_name PsxWorldDressing
extends Node3D

## Non-destructive runtime PSX world dressing & progressive decay (Hybrid B) layer.
## - Upgrades boxy placeholder visuals inside HouseFurniture in-place WITHOUT moving
##   user-aligned nodes or touching StaticBody3D colliders / navmesh / loot spots.
## - Adds framed Classic 64 ancestral paintings, retro wall clock, garage/barn tools,
##   cellar rusted pipes & vent ducts, entrance mat, and TrashAndDebris clutter.
## - Exposes set_decay_state(0 / 1 / 2) to reveal State 1 (lesser decay) on enemy
##   reveal and State 2 (heavy decay + eerie painting swaps) on secret cellar / Dorper unlock.
## - Keeps cast_shadow = OFF on all clutter/dressing meshes to protect mobile performance.

const PROPS_ROOT := "res://assets/props/psx/"

static var _scene_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _psx_mat_cache: Dictionary = {}
static var _debris_meshes: Dictionary = {}
static var _debris_built: bool = false

var current_decay_state: int = 0
var _static_root: Node3D = null
var _dynamic_root: Node3D = null
var _perm_grime: Node3D = null
var _decay_state_1: Node3D = null
var _decay_state_2: Node3D = null
var _wall_art_pending: bool = false
var _wall_art_specs: Array[Dictionary] = []


func _init() -> void:
	name = "PsxWorldDressing"


static func _load_scene(rel_path: String) -> PackedScene:
	var full := PROPS_ROOT + rel_path
	if _scene_cache.has(full):
		return _scene_cache[full] as PackedScene
	if not ResourceLoader.exists(full):
		return null
	var sc := ResourceLoader.load(full) as PackedScene
	if sc:
		_scene_cache[full] = sc
	return sc


static func _load_tex(rel_path: String) -> Texture2D:
	var full := PROPS_ROOT + rel_path
	if _tex_cache.has(full):
		return _tex_cache[full] as Texture2D
	if not ResourceLoader.exists(full):
		return null
	var tex := ResourceLoader.load(full) as Texture2D
	if tex:
		_tex_cache[full] = tex
	return tex


static func _ensure_debris_cache() -> void:
	if _debris_built:
		return
	_debris_built = true
	var sc := _load_scene("debris/TrashAndDebris.glb")
	if sc == null:
		return
	var inst := sc.instantiate()
	var stack: Array[Node] = [inst]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and not _debris_meshes.has(mi.name):
				var entry := {"mesh": mi.mesh, "mat": mi.material_override}
				if entry["mat"] == null and mi.mesh.get_surface_count() > 0:
					entry["mat"] = mi.mesh.surface_get_material(0)
				_debris_meshes[mi.name] = entry
		for ch in cur.get_children():
			stack.append(ch)
	inst.free()


static func _enforce_psx_no_shadow(node: Node, override_tex: Texture2D = null, alpha_cutout: bool = false) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if override_tex != null:
				var tk := "tex_%d_%d" % [override_tex.get_instance_id(), 1 if alpha_cutout else 0]
				var cached_tm: StandardMaterial3D = _psx_mat_cache.get(tk, null) as StandardMaterial3D
				if cached_tm == null:
					cached_tm = StandardMaterial3D.new()
					cached_tm.albedo_texture = override_tex
					cached_tm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
					cached_tm.roughness = 0.80
					cached_tm.metallic = 0.06
					if alpha_cutout:
						cached_tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
						cached_tm.alpha_scissor_threshold = 0.45
						cached_tm.cull_mode = BaseMaterial3D.CULL_DISABLED
					_psx_mat_cache[tk] = cached_tm
				mi.material_override = cached_tm
			elif mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var mk := "%d_%d" % [mat.get_instance_id(), 1 if alpha_cutout else 0]
						var dup: StandardMaterial3D = _psx_mat_cache.get(mk, null) as StandardMaterial3D
						if dup == null:
							dup = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
							dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
							var has_tex_alpha := dup.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or dup.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA
							if alpha_cutout or has_tex_alpha:
								if dup.albedo_color.a >= 0.99 and dup.albedo_texture != null:
									dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
									dup.alpha_scissor_threshold = 0.42
									dup.cull_mode = BaseMaterial3D.CULL_DISABLED
							_psx_mat_cache[mk] = dup
						mi.set_surface_override_material(si, dup)
		for ch in cur.get_children():
			stack.append(ch)


static func _rel_transform(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


static func _compute_local_aabb(root: Node3D, skip_names: Array[String] = [], include_hidden: bool = true, skip_psx: bool = true) -> AABB:
	var has_any := false
	var combined := AABB()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur != root and cur.name in skip_names:
			continue
		if cur != root and ((skip_psx and cur.name.begins_with("Psx")) or cur.name == "HidingSpot" or cur.name == "SearchableContainer"):
			continue
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and (include_hidden or mi.visible):
				var local_bb := mi.get_aabb()
				var xf := _rel_transform(mi, root)
				var transformed := xf * local_bb
				if not has_any:
					combined = transformed
					has_any = true
				else:
					combined = combined.merge(transformed)
		for ch in cur.get_children():
			stack.append(ch)
	return combined if has_any else AABB(Vector3.ZERO, Vector3.ZERO)


func _replace_visuals_autofit(
	target: Node3D,
	rel_path: String,
	extra_rot_deg: Vector3 = Vector3.ZERO,
	fit_mode: String = "uniform_xz",
	y_offset: float = 0.0,
	scale_mult: float = 1.0,
	skip_subnode_names: Array[String] = [],
	alpha_cutout: bool = false,
	align_top: bool = false,
	prop_name: String = ""
) -> Node3D:
	if target == null:
		return null
	var scene := _load_scene(rel_path)
	if scene == null:
		return null

	var old_meshes: Array[MeshInstance3D] = []
	var stack: Array[Node] = [target]
	var has_old := false
	var old_aabb := AABB()
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur != target and (cur.name in skip_subnode_names or cur.name.begins_with("Psx") or cur.name == "HidingSpot" or cur.name == "SearchableContainer"):
			continue
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and mi.visible:
				var bb := _rel_transform(mi, target) * mi.get_aabb()
				if not has_old:
					old_aabb = bb
					has_old = true
				else:
					old_aabb = old_aabb.merge(bb)
				old_meshes.append(mi)
		for ch in cur.get_children():
			stack.append(ch)

	if not has_old or old_aabb.size.length_squared() < 0.0001:
		return null

	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = prop_name if not prop_name.is_empty() else ("Psx_" + rel_path.get_file().get_basename())
	var holder := Node3D.new()
	holder.name = inst.name + "_Fit"
	target.add_child(holder)
	holder.add_child(inst)
	inst.rotation_degrees = extra_rot_deg
	_enforce_psx_no_shadow(inst, null, alpha_cutout)

	var raw_bb := _compute_local_aabb(holder, [], true, false)
	if raw_bb.size.length_squared() < 0.0001:
		holder.queue_free()
		return null

	var target_sz := old_aabb.size
	var s_vec := Vector3.ONE
	if fit_mode == "exact_xyz":
		s_vec = Vector3(
			target_sz.x / maxf(raw_bb.size.x, 0.001),
			target_sz.y / maxf(raw_bb.size.y, 0.001),
			target_sz.z / maxf(raw_bb.size.z, 0.001)
		)
	elif fit_mode == "fit_height":
		var sh := target_sz.y / maxf(raw_bb.size.y, 0.001)
		s_vec = Vector3(sh, sh, sh)
	elif fit_mode == "fit_contain":
		var sc := minf(target_sz.x / maxf(raw_bb.size.x, 0.001), minf(target_sz.y / maxf(raw_bb.size.y, 0.001), target_sz.z / maxf(raw_bb.size.z, 0.001)))
		s_vec = Vector3(sc, sc, sc)
	else:
		# uniform_xz: match footprint average cleanly without warping silhouettes
		var sx := target_sz.x / maxf(raw_bb.size.x, 0.001)
		var sz := target_sz.z / maxf(raw_bb.size.z, 0.001)
		var s := minf(sx, sz)
		s_vec = Vector3(s, s, s)
	s_vec *= scale_mult

	holder.scale = s_vec
	var scaled_min := raw_bb.position * s_vec
	var scaled_max := (raw_bb.position + raw_bb.size) * s_vec
	var scaled_ctr := (scaled_min + scaled_max) * 0.5
	var old_ctr := old_aabb.get_center()
	var pos_y: float = (old_aabb.end.y - scaled_max.y + y_offset) if align_top else (old_aabb.position.y - scaled_min.y + y_offset)
	holder.position = Vector3(old_ctr.x - scaled_ctr.x, pos_y, old_ctr.z - scaled_ctr.z)

	for om in old_meshes:
		om.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		om.visible = false
		if om.get_parent():
			om.get_parent().remove_child(om)
		om.free()
	return holder


func _spawn_prop(parent: Node3D, rel_path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE, override_tex_rel: String = "", prop_name: String = "") -> Node3D:
	var scene := _load_scene(rel_path)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	if not prop_name.is_empty():
		inst.name = prop_name
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = sc
	parent.add_child(inst)
	var o_tex: Texture2D = _load_tex(override_tex_rel) if not override_tex_rel.is_empty() else null
	_enforce_psx_no_shadow(inst, o_tex)
	return inst


func _spawn_debris(parent: Node3D, mesh_key: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	_ensure_debris_cache()
	if not _debris_meshes.has(mesh_key):
		return null
	var entry: Dictionary = _debris_meshes[mesh_key]
	var mi := MeshInstance3D.new()
	mi.name = "Debris_" + mesh_key
	mi.mesh = entry["mesh"] as Mesh
	var mat_src := entry.get("mat") as Material
	if mat_src is StandardMaterial3D:
		var m := (mat_src as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mi.material_override = m
	elif mat_src != null:
		mi.material_override = mat_src
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _add_framed_painting(parent: Node3D, tex_rel: String, pos: Vector3, rot_y_deg: float, size_wh: Vector2) -> Node3D:
	var tex := _load_tex(tex_rel)
	if tex == null:
		return null
	var frame := Node3D.new()
	frame.name = "FramedPainting"
	frame.position = pos
	frame.rotation_degrees = Vector3(0.0, rot_y_deg, 0.0)
	parent.add_child(frame)

	var border := 0.045
	var backing_mat := StandardMaterial3D.new()
	backing_mat.albedo_color = Color(0.18, 0.11, 0.06)
	backing_mat.roughness = 0.72
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(size_wh.x + border * 2.0, size_wh.y + border * 2.0, 0.035)
	back.mesh = bm
	back.material_override = backing_mat
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(back)

	var art_mat := StandardMaterial3D.new()
	art_mat.albedo_texture = tex
	art_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	art_mat.roughness = 0.78
	var art := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size_wh
	art.mesh = qm
	art.material_override = art_mat
	art.position = Vector3(0.0, 0.0, 0.020)
	art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	frame.add_child(art)
	return frame


func build(main_node: Node3D) -> void:
	if _static_root != null:
		return

	_static_root = Node3D.new()
	_static_root.name = "PsxStaticDressing"
	add_child(_static_root)

	_perm_grime = Node3D.new()
	_perm_grime.name = "PermanentGrime"
	_static_root.add_child(_perm_grime)

	_dynamic_root = Node3D.new()
	_dynamic_root.name = "PsxDynamicDecay"
	add_child(_dynamic_root)

	_decay_state_1 = Node3D.new()
	_decay_state_1.name = "DecayState1"
	_decay_state_1.visible = false
	_dynamic_root.add_child(_decay_state_1)

	_decay_state_2 = Node3D.new()
	_decay_state_2.name = "DecayState2"
	_decay_state_2.visible = false
	_dynamic_root.add_child(_decay_state_2)

	var furn := main_node.get_node_or_null("HouseFurniture") as Node3D
	if furn == null:
		furn = main_node.get_node_or_null("DecorationsRoot") as Node3D

	_upgrade_kitchen_and_dining(furn)
	_upgrade_living_and_art(furn)
	_upgrade_bedrooms_and_living(furn)
	_upgrade_bathrooms_and_kitchen(furn)
	_upgrade_ceiling_fans_and_bookcases(main_node)
	_dress_garage_and_barn(furn)
	_dress_cellar_and_attic()
	_dress_exterior_nature()
	_populate_decay_layers()
	set_decay_state(current_decay_state)
	_wall_art_pending = true
	set_physics_process(true)


func _physics_process(_delta: float) -> void:
	if not _wall_art_pending:
		set_physics_process(false)
		return
	var w3d := get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return
	_wall_art_pending = false
	set_physics_process(false)
	_place_wall_art_raycast(w3d.direct_space_state)


func _place_wall_art_raycast(space: PhysicsDirectSpaceState3D) -> void:
	for spec in _wall_art_specs:
		var origin: Vector3 = spec["origin"]
		var dir: Vector3 = (spec["dir"] as Vector3).normalized()
		var max_dist: float = float(spec.get("max_dist", 10.0))
		var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * max_dist, 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			continue
		var nrm: Vector3 = hit.get("normal", Vector3.ZERO)
		if absf(nrm.y) > 0.25 or nrm.length_squared() < 0.5:
			continue
		var hpos: Vector3 = hit.get("position", origin)
		var yaw_deg := rad_to_deg(atan2(nrm.x, nrm.z))
		var base_pos := hpos + nrm * 0.025
		var kind := str(spec.get("kind", "painting"))
		if kind == "clock":
			_spawn_prop(_static_root, "retro/Clock.fbx", base_pos + nrm * 0.015, Vector3(0.0, yaw_deg, 0.0), Vector3(0.95, 0.95, 0.95), "retro/Clock.png", "PsxWallClock")
		elif kind == "drip_s1" or kind == "drip_s2":
			var drip_parent: Node3D = _decay_state_2 if kind == "drip_s2" else _decay_state_1
			var drip_tex := _load_feathered_wall_decal_tex(str(spec.get("tex", "stain_drip_1.png")))
			if drip_tex != null and drip_parent != null:
				var dmi := MeshInstance3D.new()
				dmi.name = "WallDripDecal"
				var dqm := QuadMesh.new()
				dqm.size = spec["size"] as Vector2
				dmi.mesh = dqm
				var dm := StandardMaterial3D.new()
				dm.albedo_texture = drip_tex
				dm.albedo_color = spec.get("tint", Color(0.85, 0.82, 0.78, 0.78)) as Color
				dm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				dm.roughness = 0.95
				dm.cull_mode = BaseMaterial3D.CULL_DISABLED
				dmi.material_override = dm
				dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				dmi.position = hpos + nrm * (0.021 if kind == "drip_s2" else 0.018)
				dmi.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
				drip_parent.add_child(dmi)
		elif kind == "prop":
			var d_off: float = float(spec.get("depth_offset", 0.025))
			var sc: Vector3 = spec.get("scale", Vector3.ONE)
			var extra_rot: Vector3 = spec.get("rot_offset", Vector3.ZERO)
			var target_parent: Node3D = _decay_state_2 if bool(spec.get("s2_only", false)) else _static_root
			_spawn_prop(target_parent, str(spec["glb"]), hpos + nrm * d_off, Vector3(extra_rot.x, yaw_deg + extra_rot.y, extra_rot.z), sc, str(spec.get("override_tex", "")))
		else:
			_add_framed_painting(_static_root, str(spec["tex"]), base_pos, yaw_deg, spec["size"])
			if bool(spec.get("weird_s2", false)):
				_add_framed_painting(_decay_state_2, "art/painting_weird.png", base_pos + nrm * 0.018, yaw_deg, (spec["size"] as Vector2) + Vector2(0.02, 0.02))
	_merge_decay_decals(_decay_state_1)
	_merge_decay_decals(_decay_state_2)


func _merge_decay_decals(layer_node: Node3D) -> void:
	if layer_node == null:
		return
	var groups: Dictionary = {}
	for ch in layer_node.get_children():
		if not (ch is MeshInstance3D):
			continue
		var mi := ch as MeshInstance3D
		if (mi.name != "WallDripDecal" and mi.name != "FloorGrimeSmear") or mi.mesh == null:
			continue
		var sm := mi.material_override as StandardMaterial3D
		if sm == null:
			continue
		var tex_id: int = sm.albedo_texture.get_instance_id() if sm.albedo_texture != null else 0
		var col: Color = sm.albedo_color
		var key := "%d_%03d_%03d_%03d_%03d" % [tex_id, int(roundf(col.r * 255.0)), int(roundf(col.g * 255.0)), int(roundf(col.b * 255.0)), int(roundf(col.a * 255.0))]
		if not groups.has(key):
			groups[key] = {"mat": sm, "items": []}
		(groups[key]["items"] as Array).append(mi)

	var batch_idx := 0
	for key in groups.keys():
		var entry: Dictionary = groups[key]
		var items: Array = entry["items"]
		if items.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added_any := false
		for mi_raw in items:
			var mi := mi_raw as MeshInstance3D
			var xf: Transform3D = mi.transform
			var nrm_basis: Basis = xf.basis.inverse().transposed()
			for si in range(mi.mesh.get_surface_count()):
				var arr := mi.mesh.surface_get_arrays(si)
				if arr.is_empty():
					continue
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				if verts.is_empty():
					continue
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var has_n := norms.size() == verts.size()
				var has_uv := uvs.size() == verts.size()
				if indices.size() > 0:
					for idx in indices:
						if has_n:
							st.set_normal((nrm_basis * norms[idx]).normalized())
						if has_uv:
							st.set_uv(uvs[idx])
						st.add_vertex(xf * verts[idx])
						added_any = true
				else:
					for vi in range(verts.size()):
						if has_n:
							st.set_normal((nrm_basis * norms[vi]).normalized())
						if has_uv:
							st.set_uv(uvs[vi])
						st.add_vertex(xf * verts[vi])
						added_any = true
		if added_any:
			var merged_mi := MeshInstance3D.new()
			merged_mi.name = "MergedDecayDecals_%d" % batch_idx
			merged_mi.mesh = st.commit()
			merged_mi.material_override = entry["mat"] as Material
			merged_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			layer_node.add_child(merged_mi)
			batch_idx += 1
			for mi_raw in items:
				var dmi := mi_raw as MeshInstance3D
				if dmi.get_parent() == layer_node:
					layer_node.remove_child(dmi)
					dmi.free()


func set_decay_state(state: int) -> void:
	current_decay_state = clampi(state, 0, 2)
	if _decay_state_1 and is_instance_valid(_decay_state_1):
		_decay_state_1.visible = (current_decay_state >= 1)
	if _decay_state_2 and is_instance_valid(_decay_state_2):
		_decay_state_2.visible = (current_decay_state >= 2)


func _upgrade_kitchen_and_dining(furn: Node3D) -> void:
	if furn == null:
		return

	# 1. Replace boxy Refrigerator visual in-place (keeps StaticBody3D collider!)
	var fridge := furn.get_node_or_null("Room16_Kitchen/Refrigerator") as Node3D
	if fridge:
		var old_mesh := fridge.get_node_or_null("Mesh") as MeshInstance3D
		if old_mesh:
			old_mesh.visible = false
		_spawn_prop(fridge, "kitchen/fridge_close.glb", Vector3(0.0, 0.933, 0.0), Vector3(0.0, 90.0, 0.0), Vector3(0.95, 0.99, 0.95), "", "PsxFridge")

	# 2. Kitchen Counter props (relative to KitchenCounter_Main, top Y = 0.90)
	var counter := furn.get_node_or_null("Room16_Kitchen/KitchenCounter_Main") as Node3D
	if counter:
		_spawn_prop(counter, "kitchen/microwave.glb", Vector3(0.02, 1.08, -1.65), Vector3(0.0, -90.0, 0.0), Vector3(0.90, 0.90, 0.90), "", "PsxMicrowave")
		_spawn_prop(counter, "kitchen/toaster.glb", Vector3(-0.08, 1.01, -0.25), Vector3(0.0, -90.0, 0.0), Vector3(0.88, 0.88, 0.88), "", "PsxToaster")
		_spawn_prop(counter, "kitchen/knife_block.glb", Vector3(-0.04, 1.05, 0.45), Vector3(0.0, -75.0, 0.0), Vector3(0.82, 0.82, 0.82), "", "PsxKnifeBlock")
		_spawn_prop(counter, "retro/CuttingBoard.fbx", Vector3(-0.08, 0.91, 0.95), Vector3(0.0, 8.0, 0.0), Vector3(0.85, 0.85, 0.85), "retro/CuttingBoard.png", "PsxCuttingBoard")
		_spawn_prop(counter, "kitchen/bowl_01.glb", Vector3(-0.10, 0.95, 1.95), Vector3.ZERO, Vector3(0.92, 0.92, 0.92), "", "PsxBowl")
		_spawn_prop(counter, "kitchen/clean_plate.glb", Vector3(-0.06, 0.915, 2.35), Vector3.ZERO, Vector3(0.92, 0.92, 0.92), "", "PsxPlate")
		_spawn_prop(counter, "kitchen/can_cola_cola.glb", Vector3(0.10, 0.975, 2.08), Vector3(0.0, 22.0, 0.0), Vector3(1.0, 1.0, 1.0), "", "PsxSodaCan")

	# 3. Gas Stove pan
	var stove := furn.get_node_or_null("Room16_Kitchen/GasStove") as Node3D
	if stove:
		_spawn_prop(stove, "kitchen/pan.glb", Vector3(0.02, 0.11, -0.22), Vector3(0.0, 125.0, 0.0), Vector3(0.58, 0.58, 0.58), "", "PsxPan")

	# 4. Dining Table plates/bowl/pizza box (detected relative to TabletopMesh)
	var dtable := furn.get_node_or_null("Room10_DiningRoom/CircularDiningTable") as Node3D
	if dtable:
		var top_y := 0.78
		var tt := dtable.get_node_or_null("TabletopMesh") as MeshInstance3D
		if tt:
			top_y = tt.position.y + 0.035
		_replace_visuals_autofit(dtable, "furniture/dining_table_round.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxDiningTable")
		_spawn_prop(dtable, "kitchen/clean_plate.glb", Vector3(-0.34, top_y + 0.012, 0.12), Vector3.ZERO, Vector3(0.88, 0.88, 0.88))
		_spawn_prop(dtable, "kitchen/dirty_plate.glb", Vector3(0.32, top_y + 0.012, -0.18), Vector3(0.0, 42.0, 0.0), Vector3(0.88, 0.88, 0.88))
		_spawn_prop(dtable, "kitchen/bowl_01.glb", Vector3(0.08, top_y + 0.056, 0.28), Vector3.ZERO, Vector3(0.90, 0.90, 0.90))
		_spawn_prop(dtable, "kitchen/pizza_box_clean.glb", Vector3(-0.08, top_y + 0.028, -0.12), Vector3(0.0, 18.0, 0.0), Vector3(0.52, 0.30, 0.52))


func _upgrade_living_and_art(furn: Node3D) -> void:
	# 1. Replace boxy placeholder CRT TV on Living Room TVConsole (keep wooden base + collider!)
	if furn:
		var tv_con := furn.get_node_or_null("Room6_LivingRoom/TVConsole") as Node3D
		if tv_con:
			for ch in tv_con.get_children():
				if ch is MeshInstance3D and ch.position.y > 0.55:
					(ch as MeshInstance3D).visible = false
			_spawn_prop(tv_con, "retro/Tv.fbx", Vector3(0.0, 0.50, 0.0), Vector3(0.0, 0.0, 0.0), Vector3(0.68, 0.68, 0.68), "retro/Tv.png", "PsxCRT_TV")

	# 2. Queue Framed Ancestral Vintage Paintings & Wall Clock (snapped flush to real walls via raycast!)
	_wall_art_specs = [
		# Living Room walls (west, east, south)
		{"origin": Vector3(8.5, 2.25, -1.0), "dir": Vector3(-1, 0, 0), "max_dist": 9.0, "tex": "art/painting_1.png", "size": Vector2(0.84, 0.62), "weird_s2": true},
		{"origin": Vector3(12.5, 2.25, -1.0), "dir": Vector3(1, 0, 0), "max_dist": 9.0, "tex": "art/painting_2.png", "size": Vector2(0.78, 0.58), "weird_s2": false},
		{"origin": Vector3(10.5, 2.45, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "clock"},
		# Dining Room walls
		{"origin": Vector3(26.5, 2.22, 1.5), "dir": Vector3(0, 0, -1), "max_dist": 10.0, "tex": "art/painting_3.png", "size": Vector2(0.88, 0.64), "weird_s2": true},
		{"origin": Vector3(26.5, 2.20, 4.0), "dir": Vector3(1, 0, 0), "max_dist": 10.0, "tex": "art/painting_4.png", "size": Vector2(0.74, 0.54), "weird_s2": false},
		# Master Bedroom & Guest Living
		{"origin": Vector3(4.5, 2.15, -8.0), "dir": Vector3(-1, 0, 0), "max_dist": 8.0, "tex": "art/painting_5.png", "size": Vector2(0.74, 0.56), "weird_s2": true},
		{"origin": Vector3(20.5, 2.22, -6.5), "dir": Vector3(0, 0, -1), "max_dist": 10.0, "tex": "art/painting_6.png", "size": Vector2(0.76, 0.56), "weird_s2": false},
		{"origin": Vector3(32.5, 2.20, 10.5), "dir": Vector3(1, 0, 0), "max_dist": 10.0, "tex": "art/painting_7.png", "size": Vector2(0.72, 0.52), "weird_s2": false},
		# Utility wall details snapped flush to real walls
		{"origin": Vector3(10.5, 1.48, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "prop", "glb": "utility/thermostat.glb", "depth_offset": 0.020, "scale": Vector3(1.25, 1.25, 1.25)},
		{"origin": Vector3(12.2, 2.40, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "prop", "glb": "utility/junction_box.glb", "depth_offset": 0.022, "scale": Vector3(1.35, 1.35, 1.35)},
		{"origin": Vector3(41.5, 1.48, -8.25), "dir": Vector3(-1, 0, 0), "max_dist": 4.0, "kind": "prop", "glb": "utility/circuit_breaker.glb", "depth_offset": 0.06, "scale": Vector3(1.0, 1.0, 1.0), "rot_offset": Vector3(0.0, 90.0, 0.0)},
		{"origin": Vector3(41.5, 1.35, -7.45), "dir": Vector3(-1, 0, 0), "max_dist": 4.0, "kind": "prop", "glb": "utility/wall_switch.glb", "depth_offset": 0.03, "scale": Vector3(0.022, 0.022, 0.022)},
		{"origin": Vector3(41.5, 1.88, -8.25), "dir": Vector3(-1, 0, 0), "max_dist": 4.0, "kind": "prop", "glb": "utility/sign_chemical_rusty.glb", "depth_offset": 0.022, "scale": Vector3(0.16, 0.16, 0.16)},
		# Eye-level dripping mold/moss seepage wall decals (State 1 & State 2)
		{"origin": Vector3(8.5, 2.75, -2.5), "dir": Vector3(-1, 0, 0), "max_dist": 9.0, "kind": "drip_s1", "tex": "stain_drip_1.png", "size": Vector2(3.8, 2.2), "tint": Color(0.56, 0.57, 0.49, 0.82)},
		{"origin": Vector3(12.5, 2.75, -2.5), "dir": Vector3(1, 0, 0), "max_dist": 9.0, "kind": "drip_s1", "tex": "stain_drip_1.png", "size": Vector2(3.8, 2.2), "tint": Color(0.56, 0.57, 0.49, 0.82)},
		{"origin": Vector3(10.5, 2.75, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "drip_s1", "tex": "stain_drip_1.png", "size": Vector2(3.8, 2.2), "tint": Color(0.56, 0.57, 0.49, 0.82)},
		{"origin": Vector3(26.5, 2.75, 2.2), "dir": Vector3(0, 0, -1), "max_dist": 10.0, "kind": "drip_s1", "tex": "stain_drip_1.png", "size": Vector2(3.8, 2.2), "tint": Color(0.56, 0.57, 0.49, 0.82)},
		{"origin": Vector3(26.5, 2.75, 4.0), "dir": Vector3(1, 0, 0), "max_dist": 10.0, "kind": "drip_s1", "tex": "stain_drip_1.png", "size": Vector2(3.6, 2.2), "tint": Color(0.56, 0.57, 0.49, 0.82)},
		{"origin": Vector3(8.5, 2.60, -2.5), "dir": Vector3(-1, 0, 0), "max_dist": 9.0, "kind": "drip_s2", "tex": "stain_drip_2.png", "size": Vector2(4.2, 2.5), "tint": Color(0.40, 0.43, 0.34, 0.90)},
		{"origin": Vector3(12.5, 2.60, -2.5), "dir": Vector3(1, 0, 0), "max_dist": 9.0, "kind": "drip_s2", "tex": "stain_drip_2.png", "size": Vector2(4.2, 2.5), "tint": Color(0.40, 0.43, 0.34, 0.90)},
		{"origin": Vector3(10.5, 2.60, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "drip_s2", "tex": "stain_drip_2.png", "size": Vector2(4.2, 2.5), "tint": Color(0.40, 0.43, 0.34, 0.90)},
		{"origin": Vector3(26.5, 2.60, 2.2), "dir": Vector3(0, 0, -1), "max_dist": 10.0, "kind": "drip_s2", "tex": "stain_drip_2.png", "size": Vector2(4.2, 2.5), "tint": Color(0.40, 0.43, 0.34, 0.90)},
		{"origin": Vector3(26.5, 2.60, 4.0), "dir": Vector3(1, 0, 0), "max_dist": 10.0, "kind": "drip_s2", "tex": "stain_drip_2.png", "size": Vector2(4.0, 2.5), "tint": Color(0.40, 0.43, 0.34, 0.90)},
		# Localized creeping mold & moss wall patch decals (State 1 & State 2)
		{"origin": Vector3(8.5, 1.35, -5.2), "dir": Vector3(-1, 0, 0), "max_dist": 9.0, "kind": "drip_s1", "tex": "stain_mold_2.png", "size": Vector2(2.4, 1.9), "tint": Color(0.42, 0.48, 0.34, 0.76)},
		{"origin": Vector3(11.8, 1.45, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "drip_s1", "tex": "stain_mold_1.png", "size": Vector2(2.2, 1.8), "tint": Color(0.44, 0.49, 0.36, 0.74)},
		{"origin": Vector3(24.5, 1.40, 2.2), "dir": Vector3(0, 0, -1), "max_dist": 10.0, "kind": "drip_s1", "tex": "stain_mold_2.png", "size": Vector2(2.4, 1.9), "tint": Color(0.42, 0.48, 0.34, 0.76)},
		{"origin": Vector3(8.5, 1.15, -3.5), "dir": Vector3(-1, 0, 0), "max_dist": 9.0, "kind": "drip_s2", "tex": "stain_mold_1.png", "size": Vector2(3.0, 2.2), "tint": Color(0.30, 0.36, 0.24, 0.86)},
		{"origin": Vector3(12.5, 1.55, -4.5), "dir": Vector3(1, 0, 0), "max_dist": 9.0, "kind": "drip_s2", "tex": "stain_mold_2.png", "size": Vector2(2.8, 2.2), "tint": Color(0.30, 0.36, 0.24, 0.86)},
		{"origin": Vector3(26.5, 1.35, 2.5), "dir": Vector3(1, 0, 0), "max_dist": 10.0, "kind": "drip_s2", "tex": "stain_mold_1.png", "size": Vector2(2.8, 2.1), "tint": Color(0.30, 0.36, 0.24, 0.86)},
	]

	# Entrance Mat right outside Living Room sliding door (raised slightly to prevent grass Z-fighting) + flanking porch potted plants
	_spawn_prop(_static_root, "retro/EntranceMat.fbx", Vector3(10.35, 0.042, -11.65), Vector3.ZERO, Vector3(1.15, 1.0, 1.15), "retro/EntranceMat.png", "PsxEntranceMat")
	for px in [6.95, 13.65]:
		var p_porch := _spawn_prop(_static_root, "furniture/potted_plant.glb", Vector3(px, 0.015, -11.60), Vector3(0.0, 22.0 if px < 10.0 else -30.0, 0.0), Vector3(0.92, 0.92, 0.92))
		if p_porch:
			_enforce_psx_no_shadow(p_porch, null, true)


func _dress_garage_and_barn(furn: Node3D) -> void:
	# Garage locker, rolling tool chest, bucket & shovel near workbench (clear of car!)
	var garage: Node3D = furn.get_node_or_null("Exterior_RoofedGarage") as Node3D if furn else null
	if garage:
		var gx: float = garage.position.x
		_spawn_prop(garage, "retro/MetalLockerStorage.fbx", Vector3(40.35 - gx, 0.015, -11.95), Vector3(0.0, 90.0, 0.0), Vector3(0.92, 0.92, 0.92), "retro/MetalLockerStorage.png", "PsxGarageLocker")
		_spawn_prop(garage, "retro/Bucket.fbx", Vector3(40.42 - gx, 0.015, -10.85), Vector3.ZERO, Vector3(0.90, 0.90, 0.90), "retro/Bucket.png", "PsxGarageBucket")
		_spawn_prop(garage, "retro/Shovel.fbx", Vector3(40.28 - gx, 0.015, -12.42), Vector3(8.0, 90.0, 0.0), Vector3(0.95, 0.95, 0.95), "retro/Shovel.png", "PsxGarageShovel")
		_spawn_prop(garage, "utility/rolling_tool_chest.glb", Vector3(44.55 - gx, 0.375, -7.25), Vector3(0.0, -90.0, 0.0), Vector3(0.18, 0.18, 0.18), "", "PsxRollingToolChest")

	# Exterior Dumpster & Power Transformer tucked neatly INSIDE right brick wall (WALL_RIGHT_X = 50.0)
	_spawn_prop(_static_root, "urban/dumpster_closed.glb", Vector3(48.95, 0.0, -18.5), Vector3(0.0, -90.0, 0.0), Vector3(0.95, 0.95, 0.95), "", "PsxDumpster")
	_spawn_prop(_static_root, "utility/transformer.glb", Vector3(48.95, 0.0, -12.8), Vector3(0.0, -90.0, 0.0), Vector3(0.92, 0.92, 0.92), "", "PsxTransformer")

	# Wooden Pallets (Garage Back Shack & Raised Animal Barn corner)
	_spawn_prop(_static_root, "utility/wood_pallet.glb", Vector3(42.6, 0.057, -0.6), Vector3(0.0, 12.0, 0.0), Vector3(0.42, 0.42, 0.42), "", "PsxShackPallet1")
	_spawn_prop(_static_root, "utility/wood_pallet.glb", Vector3(42.65, 0.175, -0.55), Vector3(0.0, -8.0, 0.0), Vector3(0.42, 0.42, 0.42), "", "PsxShackPallet2")
	_spawn_prop(_static_root, "utility/wood_pallet.glb", Vector3(35.6, 0.902, 31.8), Vector3(0.0, 4.0, 0.0), Vector3(0.40, 0.40, 0.40), "", "PsxBarnPallet")

	# Raised Animal Barn farm tools (clear of Dorper sheep pen & ramp)
	_spawn_prop(_static_root, "retro/Bucket.fbx", Vector3(36.2, 0.86, 26.8), Vector3.ZERO, Vector3(0.92, 0.92, 0.92), "retro/Bucket.png", "PsxBarnBucket")
	_spawn_prop(_static_root, "retro/Shovel.fbx", Vector3(35.8, 0.86, 27.6), Vector3(10.0, 15.0, 0.0), Vector3(0.95, 0.95, 0.95), "retro/Shovel.png", "PsxBarnShovel")
	_spawn_prop(_static_root, "retro/Scythe.fbx", Vector3(40.2, 0.86, 26.3), Vector3(8.0, -35.0, 0.0), Vector3(0.95, 0.95, 0.95), "retro/Scythe.png", "PsxBarnScythe")


func _dress_cellar_and_attic() -> void:
	# Basement Cellar ceiling rusted pipes (floor_y = -3.20, ceil_y = -0.72 -> hang at Y = -0.96, well above head)
	for px in [3.2, 4.2, 5.2, 6.2, 7.2, 8.2, 9.2]:
		_spawn_prop(_static_root, "urban/pipe_rusted.glb", Vector3(px, -0.96, 9.55), Vector3(0.0, 0.0, 90.0), Vector3(0.55, 1.0, 0.55))
	_spawn_prop(_static_root, "urban/pipe_corner_rusted.glb", Vector3(2.45, -0.96, 9.55), Vector3(90.0, 0.0, 0.0), Vector3(0.55, 0.55, 0.55))
	_spawn_prop(_static_root, "urban/pipe_end_rusted.glb", Vector3(9.35, -0.96, 9.55), Vector3(0.0, 0.0, -90.0), Vector3(0.55, 0.55, 0.55))

	# Opposite side lower rusted pipe run
	for px in [3.2, 4.2, 5.2, 6.2, 7.2]:
		_spawn_prop(_static_root, "urban/pipe_rusted.glb", Vector3(px, -0.96, 18.85), Vector3(0.0, 0.0, 90.0), Vector3(0.55, 1.0, 0.55))

	# Metal vent ducts along upper cellar north wall & attic beam edge
	for dx in [4.0, 5.9, 7.8]:
		_spawn_prop(_static_root, "urban/duct_long.glb", Vector3(dx, -1.04, 18.70), Vector3.ZERO, Vector3(0.95, 0.44, 0.44))
	_spawn_prop(_static_root, "urban/duct_corner_sharp.glb", Vector3(2.70, -1.04, 18.55), Vector3(0.0, 90.0, 0.0), Vector3(0.44, 0.44, 0.44))
	_spawn_prop(_static_root, "urban/vent_cover_damaged.glb", Vector3(6.8, -1.12, 9.42), Vector3(0.0, 0.0, 0.0), Vector3(0.65, 0.65, 0.65))

	# Eerie cellar painting
	_add_framed_painting(_static_root, "art/painting_weird.png", Vector3(2.22, -1.80, 11.45), 90.0, Vector2(0.76, 0.92))

	# Blender-exported retro plumbing & utility props inside Basement Cellar (floor_y = -3.20)
	_spawn_prop(_static_root, "utility/generator.glb", Vector3(2.85, -3.20, 9.95), Vector3(0.0, 90.0, 0.0), Vector3(0.0115, 0.0115, 0.0115), "", "PsxCellarGenerator")
	_spawn_prop(_static_root, "utility/sump_pump.glb", Vector3(2.75, -3.20, 16.65), Vector3(0.0, 90.0, 0.0), Vector3(0.022, 0.022, 0.022), "", "PsxCellarPump")
	_spawn_prop(_static_root, "utility/metal_rack.glb", Vector3(8.60, -2.69, 9.68), Vector3(0.0, 0.0, 0.0), Vector3(1.15, 1.15, 1.15), "", "PsxCellarRack")
	_spawn_prop(_static_root, "utility/pipe_valve.glb", Vector3(5.20, -0.96, 9.55), Vector3(0.0, 0.0, 0.0), Vector3(0.62, 0.62, 0.62), "", "PsxCellarValve")
	_spawn_prop(_static_root, "utility/circuit_breaker.glb", Vector3(2.24, -1.65, 10.35), Vector3(0.0, 0.0, 0.0), Vector3(1.0, 1.0, 1.0), "", "PsxCellarBreaker")
	_spawn_prop(_static_root, "utility/wall_switch.glb", Vector3(2.22, -1.80, 12.65), Vector3(0.0, 90.0, 0.0), Vector3(0.022, 0.022, 0.022), "", "PsxCellarSwitch")
	_spawn_prop(_static_root, "utility/sign_confined_space.glb", Vector3(2.22, -1.45, 13.05), Vector3(0.0, 0.0, -90.0), Vector3(2.2, 2.2, 2.2), "utility/sign_confined_space.png", "PsxConfinedSign")

	# Redacted family documents inside the Secret Cellar Chamber
	_spawn_prop(_static_root, "utility/redacted_envelope.glb", Vector3(-1.4, -3.19, 14.2), Vector3(0.0, 24.0, 0.0), Vector3(1.25, 1.25, 1.25), "", "PsxSecretEnvelope")
	_spawn_prop(_static_root, "utility/log_stack.glb", Vector3(-1.1, -3.19, 14.6), Vector3(0.0, -18.0, 0.0), Vector3(1.20, 1.20, 1.20), "", "PsxSecretLogs")

	# Attic upper vent duct
	for ax in [8.0, 10.0, 12.0]:
		_spawn_prop(_static_root, "urban/duct_long.glb", Vector3(ax, 6.95, 2.2), Vector3.ZERO, Vector3(1.0, 0.42, 0.42))


func _dress_exterior_nature() -> void:
	# Stone Well (-8.0, 0.0, 28.5): mossy rocks + wild grass clumps around base (zero colliders)
	var well_pos := Vector3(-8.0, 0.0, 28.5)
	var well_rocks := [
		[Vector3(1.48, -0.04, 0.35), 25.0, 0.36],
		[Vector3(-1.55, -0.05, -0.45), 140.0, 0.42],
		[Vector3(0.25, -0.04, -1.62), 260.0, 0.34],
	]
	for wr in well_rocks:
		var r := _spawn_prop(_static_root, "nature/rock_b.glb", well_pos + (wr[0] as Vector3), Vector3(0.0, float(wr[1]), 0.0), Vector3.ONE * float(wr[2]))
		if r:
			_enforce_psx_no_shadow(r, null, false)
	var well_grass := [
		[Vector3(-1.35, -0.02, 1.25), 18.0, 0.85],
		[Vector3(1.62, -0.02, -0.85), 115.0, 0.92],
		[Vector3(-0.45, -0.02, 1.85), 235.0, 0.78],
	]
	for wg in well_grass:
		var g := _spawn_prop(_static_root, "nature/grass_a.glb", well_pos + (wg[0] as Vector3), Vector3(0.0, float(wg[1]), 0.0), Vector3.ONE * float(wg[2]))
		if g:
			_enforce_psx_no_shadow(g, null, true)

	# Front & Back Gate pillars (outside edge so gate swing/walkway stays 100% clear)
	var gate_accents := [
		Vector3(12.2, -0.02, -26.8),
		Vector3(19.8, -0.02, -26.8),
		Vector3(12.7, -0.02, 34.8),
		Vector3(19.3, -0.02, 34.8),
	]
	for gi in range(gate_accents.size()):
		var gp: Vector3 = gate_accents[gi]
		var g := _spawn_prop(_static_root, "nature/grass_a.glb", gp, Vector3(0.0, float(gi * 67), 0.0), Vector3.ONE * 0.82)
		if g:
			_enforce_psx_no_shadow(g, null, true)
		var r := _spawn_prop(_static_root, "nature/rock_b.glb", gp + Vector3(0.65 if (gi % 2 == 1) else -0.65, -0.04, 0.25), Vector3(0.0, float(gi * 91), 0.0), Vector3.ONE * 0.34)
		if r:
			_enforce_psx_no_shadow(r, null, false)

	# Compound perimeter brick wall corners: subtle overgrown grass/bush clusters
	var corners := [
		Vector3(-16.8, -0.02, -24.8),
		Vector3(48.6, -0.02, -24.8),
		Vector3(-16.8, -0.02, 32.8),
		Vector3(48.6, -0.02, 32.8),
	]
	for ci in range(corners.size()):
		var cp: Vector3 = corners[ci]
		var gb := _spawn_prop(_static_root, "nature/grass_b.glb", cp, Vector3(0.0, float(ci * 83), 0.0), Vector3.ONE * 0.72)
		if gb:
			_enforce_psx_no_shadow(gb, null, true)
		var br := _spawn_prop(_static_root, "nature/bush_branch.glb", cp + Vector3(0.0, -0.06, 0.0), Vector3(0.0, float(ci * 57), 0.0), Vector3.ONE * 0.30)
		if br:
			_enforce_psx_no_shadow(br, null, true)


static func _load_horror_tex(file_name: String) -> Texture2D:
	var full := "res://assets/textures/horror/" + file_name
	if _tex_cache.has(full):
		return _tex_cache[full] as Texture2D
	if not ResourceLoader.exists(full):
		return null
	var tex := ResourceLoader.load(full) as Texture2D
	if tex:
		_tex_cache[full] = tex
	return tex


static func _load_feathered_wall_decal_tex(file_name: String) -> Texture2D:
	var cache_key := "feathered_wall::" + file_name
	if _tex_cache.has(cache_key):
		return _tex_cache[cache_key] as Texture2D
	var base_tex := _load_horror_tex(file_name)
	if base_tex == null:
		return null
	var src_img := base_tex.get_image()
	if src_img == null or src_img.is_empty():
		return base_tex
	var img: Image = src_img.duplicate() as Image
	if img == null:
		return base_tex
	if img.is_compressed():
		img.decompress()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var w: int = img.get_width()
	var h: int = img.get_height()
	var is_drip := file_name.begins_with("stain_drip")
	for y in range(h):
		var v := (float(y) + 0.5) / float(h)
		var fy: float = 1.0
		if is_drip:
			fy = smoothstep(0.0, 0.14, v) * smoothstep(0.0, 0.10, 1.0 - v)
		else:
			fy = smoothstep(0.0, 0.24, v) * smoothstep(0.0, 0.24, 1.0 - v)
		for x in range(w):
			var u := (float(x) + 0.5) / float(w)
			var fx: float = smoothstep(0.0, 0.22, u) * smoothstep(0.0, 0.22, 1.0 - u)
			# Irregular organic edge wobble so straight border cut-offs vanish completely
			var wob := 0.85 + 0.15 * sin(v * 17.0 + u * 9.0) * cos(u * 13.0 - v * 7.0)
			var c := img.get_pixel(x, y)
			c.a *= clampf(fx * fy * wob, 0.0, 1.0)
			img.set_pixel(x, y, c)
	var out_tex := ImageTexture.create_from_image(img)
	_tex_cache[cache_key] = out_tex
	return out_tex


func _spawn_mud_smear(parent: Node3D, pos: Vector3, size_xz: Vector2, rot_y_deg: float, tint: Color, stain_tex_rel: String = "stain_mud_1.png") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "FloorGrimeSmear"
	var qm := QuadMesh.new()
	qm.size = size_xz
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = _load_feathered_wall_decal_tex(stain_tex_rel) if stain_tex_rel.begins_with("stain_mold") else _load_horror_tex(stain_tex_rel)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.92
	m.metallic = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = Vector3(-90.0, rot_y_deg, 0.0)
	parent.add_child(mi)
	return mi


func _merge_debris_children(layer_node: Node3D) -> void:
	if layer_node == null:
		return
	var groups: Dictionary = {}
	var to_free: Array[MeshInstance3D] = []
	for ch in layer_node.get_children():
		if not (ch is MeshInstance3D):
			continue
		var mi := ch as MeshInstance3D
		if not mi.name.begins_with("Debris_") or mi.mesh == null:
			continue
		var mat := mi.material_override
		if mat == null and mi.mesh.get_surface_count() > 0:
			mat = mi.mesh.surface_get_material(0)
		var m_key := mat.get_instance_id() if mat != null else 0
		if not groups.has(m_key):
			groups[m_key] = {"mat": mat, "items": []}
		(groups[m_key]["items"] as Array).append(mi)
		to_free.append(mi)

	if to_free.is_empty():
		return

	var batch_idx := 0
	for m_key in groups.keys():
		var entry: Dictionary = groups[m_key]
		var items: Array = entry["items"]
		if items.size() < 2:
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var added_any := false
		for mi_raw in items:
			var mi := mi_raw as MeshInstance3D
			var xf: Transform3D = mi.transform
			var nrm_basis: Basis = xf.basis.inverse().transposed()
			for si in range(mi.mesh.get_surface_count()):
				var arr := mi.mesh.surface_get_arrays(si)
				if arr.is_empty():
					continue
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				if verts.is_empty():
					continue
				var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
				var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
				var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
				var has_n := norms.size() == verts.size()
				var has_uv := uvs.size() == verts.size()
				if indices.size() > 0:
					for idx in indices:
						if has_n:
							st.set_normal((nrm_basis * norms[idx]).normalized())
						if has_uv:
							st.set_uv(uvs[idx])
						st.add_vertex(xf * verts[idx])
						added_any = true
				else:
					for vi in range(verts.size()):
						if has_n:
							st.set_normal((nrm_basis * norms[vi]).normalized())
						if has_uv:
							st.set_uv(uvs[vi])
						st.add_vertex(xf * verts[vi])
						added_any = true
		if added_any:
			var merged_mesh := st.commit()
			var merged_mi := MeshInstance3D.new()
			merged_mi.name = "MergedDebris_%d" % batch_idx
			merged_mi.mesh = merged_mesh
			merged_mi.material_override = entry["mat"] as Material
			merged_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			layer_node.add_child(merged_mi)
			batch_idx += 1
			for mi_raw in items:
				var dmi := mi_raw as MeshInstance3D
				if dmi.get_parent() == layer_node:
					layer_node.remove_child(dmi)
					dmi.free()


func _populate_decay_layers() -> void:
	# --- Permanent Grime (cellar, attic, garage back shack) ---
	var perm_specs: Array = [
		# Cellar floor (Y = -3.20) — boxes shifted clear of NW generator!
		["CardboardBox_1", Vector3(4.35, -2.90, 10.25), Vector3(0, 14, 0), Vector3.ONE * 0.62],
		["CardboardBox_2", Vector3(4.85, -2.90, 10.85), Vector3(0, -32, 0), Vector3.ONE * 0.56],
		["TrashBag_1", Vector3(2.9, -2.65, 17.8), Vector3(0, 22, 0), Vector3.ONE * 0.62],
		["Cinder_Block_1", Vector3(8.5, -3.02, 18.2), Vector3(0, 40, 0), Vector3.ONE * 0.72],
		["GlassBottle_1_Broken", Vector3(4.9, -3.12, 11.2), Vector3(0, 18, 0), Vector3.ONE * 0.85],
		["News_Stack", Vector3(7.6, -3.12, 17.9), Vector3(-90, -12, 0), Vector3.ONE * 0.85],
		# Attic floor (Y = 4.78)
		["CardboardBox_3", Vector3(7.4, 5.06, 1.8), Vector3(0, 12, 0), Vector3.ONE * 0.68],
		["CardboardBox_4", Vector3(8.2, 5.04, 2.1), Vector3(0, -24, 0), Vector3.ONE * 0.62],
		["News_Stack", Vector3(12.2, 4.86, 1.9), Vector3(-90, 35, 0), Vector3.ONE * 0.85],
		["Can_1_Crushed", Vector3(10.5, 4.86, 3.2), Vector3(0, 50, 0), Vector3.ONE * 0.90],
		# Garage Back Shack (concrete Y = 0.015)
		["Sheet_Metal_1", Vector3(43.2, 0.55, 0.4), Vector3(-16, 15, 0), Vector3.ONE * 0.75],
		["Concrete_Debris_1", Vector3(46.8, 0.06, -2.35), Vector3(-90, 28, 0), Vector3.ONE * 0.70],
	]
	for s in perm_specs:
		_spawn_debris(_perm_grime, s[0], s[1], s[2], s[3])

	# --- State 1: Lesser Dilapidated House (revealed when enemy wakes / first exterior door unlocked!) ---
	# Ground floor edges/corners + tracked-in entrance clutter — flat sheets rotated X = -90 to lie flat on tiles!
	var s1_specs: Array = [
		["News_1", Vector3(7.8, 0.025, -3.4), Vector3(-90, 24, 0), Vector3.ONE * 0.90],
		["News_2", Vector3(12.6, 0.025, -2.8), Vector3(-90, -40, 0), Vector3.ONE * 0.85],
		["Can_1_Crushed", Vector3(9.1, 0.095, -3.7), Vector3(0, 62, 0), Vector3.ONE * 0.82],
		["Can_2_Crushed", Vector3(11.4, 0.095, -3.6), Vector3(0, -18, 0), Vector3.ONE * 0.82],
		["Paper_Bag_1", Vector3(6.6, 0.10, -3.8), Vector3(0, 15, 0), Vector3.ONE * 0.72],
		["GlassBottle_2_Broken", Vector3(13.2, 0.095, -3.8), Vector3(0, 32, 0), Vector3.ONE * 0.85],
		["Paper_1", Vector3(24.8, 0.025, -1.2), Vector3(-90, -25, 0), Vector3.ONE * 0.90],
		["News_3", Vector3(26.5, 0.025, 4.1), Vector3(-90, 52, 0), Vector3.ONE * 0.85],
		["Paper_Bag_2", Vector3(34.2, 0.10, 16.8), Vector3(0, -20, 0), Vector3.ONE * 0.70],
		["Can_3_Crushed", Vector3(35.8, 0.095, 19.2), Vector3(0, 14, 0), Vector3.ONE * 0.82],
		["Glass_Shards_1", Vector3(33.4, 0.028, 17.6), Vector3(-90, 40, 0), Vector3.ONE * 0.88],
		# Tracked-in foyer & Living Room entrance clutter (right inside Ext_FrontLiving z = -10.5..-6.5)
		["News_1", Vector3(10.1, 0.026, -9.1), Vector3(-90, -18, 0), Vector3.ONE * 0.95],
		["News_3", Vector3(8.7, 0.026, -7.6), Vector3(-90, 44, 0), Vector3.ONE * 0.92],
		["Paper_1", Vector3(11.6, 0.026, -8.3), Vector3(-90, 12, 0), Vector3.ONE * 0.94],
		["Paper_2", Vector3(9.4, 0.026, -6.4), Vector3(-90, -52, 0), Vector3.ONE * 0.92],
		["Paper_Bag_1", Vector3(12.2, 0.10, -9.5), Vector3(0, -28, 0), Vector3.ONE * 0.76],
		["Paper_Bag_2", Vector3(7.4, 0.10, -6.8), Vector3(0, 35, 0), Vector3.ONE * 0.74],
		["GlassBottle_1_Broken", Vector3(10.9, 0.095, -7.2), Vector3(0, -22, 0), Vector3.ONE * 0.88],
		["Glass_Shards_1", Vector3(10.2, 0.028, -8.4), Vector3(-90, 18, 0), Vector3.ONE * 0.95],
		["Glass_Shards_2", Vector3(11.2, 0.028, -6.9), Vector3(-90, -35, 0), Vector3.ONE * 0.90],
		["Can_1_Crushed", Vector3(8.4, 0.095, -9.3), Vector3(0, 18, 0), Vector3.ONE * 0.86],
		["Can_2_Crushed", Vector3(12.5, 0.095, -7.4), Vector3(0, -40, 0), Vector3.ONE * 0.86],
		["Can_3_Crushed", Vector3(9.7, 0.095, -5.2), Vector3(0, 72, 0), Vector3.ONE * 0.84],
		["CardboardBox_1", Vector3(6.6, 0.28, -9.2), Vector3(0, 26, -12), Vector3.ONE * 0.62],
	]
	for s in s1_specs:
		_spawn_debris(_decay_state_1, s[0], s[1], s[2], s[3])

	# Tracked-in PSX mud/grime puddles leading inward from Ext_FrontLiving + Living/Dining grime
	_spawn_mud_smear(_decay_state_1, Vector3(10.3, 0.022, -9.6), Vector2(1.55, 1.30), 8.0, Color(0.85, 0.80, 0.74, 0.78), "stain_mud_1.png")
	_spawn_mud_smear(_decay_state_1, Vector3(9.8, 0.022, -7.8), Vector2(1.35, 1.35), -14.0, Color(0.85, 0.80, 0.74, 0.78), "stain_mud_2.png")
	_spawn_mud_smear(_decay_state_1, Vector3(10.6, 0.022, -5.8), Vector2(1.20, 1.20), 22.0, Color(0.85, 0.80, 0.74, 0.72), "stain_mud_1.png")
	_spawn_mud_smear(_decay_state_1, Vector3(7.6, 0.022, -2.2), Vector2(1.45, 1.30), -32.0, Color(0.80, 0.75, 0.68, 0.74), "stain_mud_2.png")
	_spawn_mud_smear(_decay_state_1, Vector3(25.8, 0.022, 2.8), Vector2(1.50, 1.35), 16.0, Color(0.80, 0.75, 0.68, 0.74), "stain_mud_1.png")
	# Creeping floor mold/moss patches (State 1)
	_spawn_mud_smear(_decay_state_1, Vector3(7.0, 0.021, -6.2), Vector2(2.1, 1.8), 18.0, Color(0.34, 0.40, 0.27, 0.76), "stain_mold_2.png")
	_spawn_mud_smear(_decay_state_1, Vector3(12.2, 0.021, -3.6), Vector2(1.9, 1.7), -26.0, Color(0.34, 0.40, 0.27, 0.76), "stain_mold_1.png")
	_spawn_mud_smear(_decay_state_1, Vector3(25.2, 0.021, 1.4), Vector2(2.2, 1.8), 12.0, Color(0.34, 0.40, 0.27, 0.76), "stain_mold_2.png")
	# Faint oxidized dried-blood smears (State 1)
	_spawn_mud_smear(_decay_state_1, Vector3(10.8, 0.022, -4.4), Vector2(1.35, 1.25), 35.0, Color(0.38, 0.22, 0.20, 0.74), "stain_blood_1.png")
	_spawn_mud_smear(_decay_state_1, Vector3(26.6, 0.022, 2.2), Vector2(1.40, 1.20), -20.0, Color(0.38, 0.22, 0.20, 0.74), "stain_blood_2.png")

	# --- State 2: Full Cursed/Dilapidated House (revealed on Secret Cellar / Dorper unlock!) ---
	var s2_specs: Array = [
		["Wooden_Plank_1", Vector3(7.4, 0.055, -3.55), Vector3(-90, 22, 0), Vector3.ONE * 0.85],
		["Wooden_Plank_2", Vector3(13.1, 0.055, -3.25), Vector3(-90, -28, 0), Vector3.ONE * 0.82],
		["Wooden_Plank_1", Vector3(9.4, 0.055, -8.2), Vector3(-90, 34, 0), Vector3.ONE * 0.90],
		["TrashBag_1", Vector3(5.85, 0.52, -5.45), Vector3(0, 35, 0), Vector3.ONE * 0.64],
		["TrashBag_2", Vector3(33.9, 0.52, 15.8), Vector3(0, -28, 0), Vector3.ONE * 0.68],
		["Concrete_Debris_2", Vector3(12.2, 0.045, -3.2), Vector3(0, 19, 0), Vector3.ONE * 0.56],
		["Sheet_Metal_2", Vector3(24.0, 0.045, 4.4), Vector3(-90, 26, 0), Vector3.ONE * 0.70],
		["Glass_Shards_2", Vector3(10.5, 0.028, -2.5), Vector3(-90, -15, 0), Vector3.ONE * 0.95],
		["GlassBottle_3_Broken", Vector3(25.2, 0.095, -3.8), Vector3(0, 74, 0), Vector3.ONE * 0.85],
		["Cinder_Block_2", Vector3(35.4, 0.18, 16.0), Vector3(0, -32, 0), Vector3.ONE * 0.68],
	]
	for s in s2_specs:
		_spawn_debris(_decay_state_2, s[0], s[1], s[2], s[3])

	# Heavy oxidized dried-blood stains & creeping floor mold/moss in Living & Dining rooms (State 2) + Secret Cellar ritual chamber
	_spawn_mud_smear(_decay_state_2, Vector3(10.1, 0.023, -6.9), Vector2(1.9, 1.5), -18.0, Color(0.42, 0.24, 0.22, 0.88), "stain_blood_1.png")
	_spawn_mud_smear(_decay_state_2, Vector3(9.2, 0.023, -8.5), Vector2(1.65, 1.40), 24.0, Color(0.42, 0.24, 0.22, 0.88), "stain_blood_2.png")
	_spawn_mud_smear(_decay_state_2, Vector3(8.5, 0.023, -3.4), Vector2(1.7, 1.45), 42.0, Color(0.68, 0.62, 0.58, 0.84), "stain_mud_2.png")
	_spawn_mud_smear(_decay_state_2, Vector3(26.2, 0.023, 3.8), Vector2(1.6, 1.4), 14.0, Color(0.42, 0.24, 0.22, 0.88), "stain_blood_2.png")
	_spawn_mud_smear(_decay_state_2, Vector3(8.8, 0.022, -5.0), Vector2(2.3, 1.9), -15.0, Color(0.24, 0.30, 0.19, 0.84), "stain_mold_2.png")
	_spawn_mud_smear(_decay_state_2, Vector3(24.8, 0.022, 4.4), Vector2(2.4, 2.0), 30.0, Color(0.24, 0.30, 0.19, 0.84), "stain_mold_1.png")
	_spawn_mud_smear(_perm_grime, Vector3(-1.2, -3.18, 14.4), Vector2(1.65, 1.55), 28.0, Color(0.42, 0.24, 0.22, 0.88), "stain_blood_1.png")

	# State 2 sinister redacted family documents revealed on Living Room floor
	_spawn_prop(_decay_state_2, "utility/redacted_envelope.glb", Vector3(9.8, 0.025, -2.2), Vector3(0.0, 32.0, 0.0), Vector3(1.30, 1.30, 1.30), "", "S2RedactedEnvelope")
	_spawn_prop(_decay_state_2, "utility/log_stack.glb", Vector3(10.2, 0.025, -2.0), Vector3(0.0, -18.0, 0.0), Vector3(1.25, 1.25, 1.25), "", "S2LogStack")

	# Merge debris meshes per decay layer into 1-2 draw calls to protect mobile mesh budget
	_merge_debris_children(_perm_grime)
	_merge_debris_children(_decay_state_1)
	_merge_debris_children(_decay_state_2)


func _upgrade_bedrooms_and_living(furn: Node3D) -> void:
	if furn == null:
		return

	# Beds (in-place visual swap; keeps under-bed HidingSpot & colliders untouched!)
	_replace_visuals_autofit(furn.get_node_or_null("Room1_MasterBedroom/MasterBed_King") as Node3D, "furniture/bed_king.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxMasterBed")
	_replace_visuals_autofit(furn.get_node_or_null("Room5_11_BedroomSuite/Bed_Queen_WindowSide") as Node3D, "furniture/bed_queen.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxSuiteBed")
	_replace_visuals_autofit(furn.get_node_or_null("Room13_GapBed/QueenBed_GapFill") as Node3D, "furniture/bed_queen.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxGapBed")
	_replace_visuals_autofit(furn.get_node_or_null("Room15_Bedroom/KingBed_15") as Node3D, "furniture/bed_king.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxBed15")
	_replace_visuals_autofit(furn.get_node_or_null("Room3_FloorMattressBedroom/FloorMattress_Queen") as Node3D, "furniture/floor_mattress.glb", Vector3(0, 90, 0), "exact_xyz", 0.0, 1.0, [], false, false, "PsxFloorMattress")

	# Standing Floor Fan (Room 3) — scaled up to real ~1.2m Malaysian stand-fan height
	_replace_visuals_autofit(furn.get_node_or_null("Room3_FloorMattressBedroom/FloorFanStand") as Node3D, "furniture/floor_fan.glb", Vector3.ZERO, "fit_height", 0.0, 2.65, [], true, false, "PsxFloorFan")

	# Table Lamps (keep OmniLight3D children untouched!)
	for lpath in [
		"Room1_MasterBedroom/Nightstand_Left/TableLamp",
		"Room1_MasterBedroom/Nightstand_Right/TableLamp",
		"Room15_Bedroom/Nightstand_15_Left/TableLamp",
		"Room15_Bedroom/Nightstand_15_Right/TableLamp",
	]:
		_replace_visuals_autofit(furn.get_node_or_null(lpath) as Node3D, "furniture/table_lamp.glb", Vector3.ZERO, "fit_height", 0.0, 1.05, [], false, false, "PsxTableLamp")

	# Alarm clock & retro phone accents on non-blocking tabletop edges
	var ns_l := furn.get_node_or_null("Room1_MasterBedroom/Nightstand_Left") as Node3D
	if ns_l:
		_spawn_prop(ns_l, "furniture/alarm_clock.glb", Vector3(0.14, 0.55, 0.10), Vector3(0.0, -25.0, 0.0), Vector3(0.55, 0.55, 0.55), "", "PsxAlarmClock")

	# Study Desk Chairs
	for cpath in [
		"Room5_11_BedroomSuite/StudyDesk/DeskChair",
		"Room12_Bedroom/StudyDesk/DeskChair",
	]:
		_replace_visuals_autofit(furn.get_node_or_null(cpath) as Node3D, "furniture/desk_chair.glb", Vector3.ZERO, "fit_height", 0.0, 1.0, [], false, false, "PsxDeskChair")

	# Living & Guest Living Sofas / Armchairs / Tables
	_replace_visuals_autofit(furn.get_node_or_null("Room7_GuestLivingRoom/CushionedSofa_2Seater") as Node3D, "furniture/sofa_2seater.glb", Vector3(0, 180, 0), "exact_xyz", 0.0, 1.0, [], false, false, "PsxSofa7")
	_replace_visuals_autofit(furn.get_node_or_null("Room8_GuestLivingRoom/WoodenSofa_1Seater") as Node3D, "furniture/armchair_1seater.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxArmchair8")
	_replace_visuals_autofit(furn.get_node_or_null("Room8_GuestLivingRoom/WoodenSofa_2Seater") as Node3D, "furniture/sofa_2seater.glb", Vector3(0, 180, 0), "exact_xyz", 0.0, 1.0, [], false, false, "PsxSofa8")
	_replace_visuals_autofit(furn.get_node_or_null("Room9_GuestLivingRoom/WoodenSofa_3Seater") as Node3D, "furniture/sofa_3seater.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxSofa9")

	for tpath in [
		"Room6_LivingRoom/LivingRoomCoffeeTable",
		"Room7_GuestLivingRoom/GuestCoffeeTable_7",
		"Room8_GuestLivingRoom/GuestCoffeeTable_8",
	]:
		_replace_visuals_autofit(furn.get_node_or_null(tpath) as Node3D, "furniture/coffee_table.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxCoffeeTable")

	_replace_visuals_autofit(furn.get_node_or_null("Room9_GuestLivingRoom/SofaSideTable_9") as Node3D, "furniture/side_table.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxSideTable9")

	# Dining Chairs (Room 10)
	for i in range(1, 6):
		_replace_visuals_autofit(furn.get_node_or_null("Room10_DiningRoom/DiningChair_%d" % i) as Node3D, "furniture/dining_chair.glb", Vector3.ZERO, "fit_height", 0.0, 1.0, [], false, false, "PsxDiningChair_%d" % i)

	# VCR & Retro Phone on TV Console + 2 tasteful potted plants
	var tv_con := furn.get_node_or_null("Room6_LivingRoom/TVConsole") as Node3D
	if tv_con:
		_spawn_prop(tv_con, "furniture/vcr_player.glb", Vector3(0.42, 0.50, 0.06), Vector3(0.0, 0.0, 0.0), Vector3(0.75, 0.75, 0.75), "", "PsxVCR")
		_spawn_prop(tv_con, "furniture/retro_radio.glb", Vector3(-0.48, 0.50, 0.04), Vector3(0.0, 16.0, 0.0), Vector3(0.75, 0.75, 0.75), "", "PsxRetroRadio")
	var guest_tbl := furn.get_node_or_null("Room9_GuestLivingRoom/SofaSideTable_9") as Node3D
	if guest_tbl:
		_spawn_prop(guest_tbl, "furniture/retro_phone.glb", Vector3(0.0, 0.58, 0.0), Vector3(0.0, -35.0, 0.0), Vector3(0.90, 0.90, 0.90), "", "PsxRetroPhone")

	_spawn_prop(_static_root, "furniture/potted_plant.glb", Vector3(6.45, 0.015, -3.55), Vector3(0.0, 28.0, 0.0), Vector3(0.95, 0.95, 0.95), "", "PsxPlantLiving")
	_enforce_psx_no_shadow(_static_root.get_node_or_null("PsxPlantLiving"), null, true)
	_spawn_prop(_static_root, "furniture/potted_plant.glb", Vector3(25.10, 0.015, -7.80), Vector3(0.0, -40.0, 0.0), Vector3(0.92, 0.92, 0.92), "", "PsxPlantGuest")
	_enforce_psx_no_shadow(_static_root.get_node_or_null("PsxPlantGuest"), null, true)
	_spawn_prop(_static_root, "furniture/potted_plant.glb", Vector3(36.8, 0.015, -13.2), Vector3(0.0, 15.0, 0.0), Vector3(0.92, 0.92, 0.92), "", "PsxPlantGuestSE")
	_enforce_psx_no_shadow(_static_root.get_node_or_null("PsxPlantGuestSE"), null, true)


func _upgrade_bathrooms_and_kitchen(furn: Node3D) -> void:
	if furn == null:
		return

	# Bathrooms (Rooms 2, 4, 14): real PSX Toilets (tank rotated against wall) & Washbasins + child-mounted accessories
	for b_room in ["Room2_Bathroom", "Room4_Bathroom", "Room14_SmallToilet"]:
		var toilet := furn.get_node_or_null(b_room + "/Toilet") as Node3D
		_replace_visuals_autofit(toilet, "furniture/toilet.glb", Vector3(0, 180, 0), "fit_height", 0.0, 0.96, [], false, false, "PsxToilet")
		if toilet:
			_spawn_prop(toilet, "furniture/toilet_paper.glb", Vector3(0.08, 0.73, -0.18), Vector3(0.0, 20.0, 0.0), Vector3(0.95, 0.95, 0.95), "", "PsxToiletPaper")
		var basin := furn.get_node_or_null(b_room + "/WashBasin") as Node3D
		_replace_visuals_autofit(basin, "furniture/washbasin.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxWashBasin")
		if basin:
			_spawn_prop(basin, "furniture/bathroom_cabinet.glb", Vector3(0.0, 1.38, -0.18), Vector3.ZERO, Vector3(0.88, 0.88, 0.88), "", "PsxBathCabinet")

	# Mop in Room 2 Bathroom corner
	var r2 := furn.get_node_or_null("Room2_Bathroom") as Node3D
	if r2:
		_spawn_prop(r2, "furniture/mop.glb", Vector3(-2.60, 0.0, 0.35), Vector3(8.0, 25.0, 6.0), Vector3(0.95, 0.95, 0.95), "", "PsxMop")

	# Kitchen laundry corner (washing machine) + outdoor trash can outside back exit
	_spawn_prop(_static_root, "furniture/washing_machine.glb", Vector3(31.1, 0.015, 21.75), Vector3(0.0, 180.0, 0.0), Vector3(0.76, 0.76, 0.76), "", "PsxWashingMachine")
	_spawn_prop(_static_root, "furniture/trash_can.glb", Vector3(37.4, 0.015, 24.4), Vector3(0.0, -20.0, 0.0), Vector3(0.95, 0.95, 0.95), "", "PsxBackExitTrash")

	# Kitchen countertop coffee maker + trash can & broom corner
	var counter := furn.get_node_or_null("Room16_Kitchen/KitchenCounter_Main") as Node3D
	if counter:
		_spawn_prop(counter, "furniture/coffee_maker.glb", Vector3(-0.04, 0.90, -0.95), Vector3(0.0, -90.0, 0.0), Vector3(0.72, 0.72, 0.72), "", "PsxCoffeeMaker")
	var fridge := furn.get_node_or_null("Room16_Kitchen/Refrigerator") as Node3D
	if fridge:
		_spawn_prop(fridge, "furniture/trash_can.glb", Vector3(0.78, 0.0, 0.15), Vector3(0.0, -15.0, 0.0), Vector3(0.95, 0.95, 0.95), "", "PsxKitchenTrash")
		_spawn_prop(fridge, "furniture/broom.glb", Vector3(-0.72, 0.0, -0.25), Vector3(8.0, 20.0, -6.0), Vector3(0.92, 0.92, 0.92), "", "PsxKitchenBroom")


func _upgrade_ceiling_fans_and_bookcases(main_node: Node3D) -> void:
	var maze := main_node.get_node_or_null("InteriorMazeFurnishings") as Node3D
	if maze == null:
		return

	# Upgrade all procedural ceiling fans cleanly (anchored to ceiling top Y!)
	var ov := maze.get_node_or_null("OverheadFraming") as Node3D
	if ov:
		for ch in ov.get_children():
			if ch is Node3D and "Fan" in ch.name:
				var fan_node := ch as Node3D
				var base_inst := _replace_visuals_autofit(fan_node, "furniture/ceiling_fan_base.glb", Vector3.ZERO, "fit_height", 0.0, 1.0, [], false, true, "PsxFanBase")
				if base_inst:
					var blades := _spawn_prop(fan_node, "furniture/ceiling_fan_blades.glb", Vector3(0.0, -0.68, 0.0), Vector3.ZERO, Vector3(0.68, 0.68, 0.68), "", "PsxFanBlades")
					if blades:
						var old_bb := _compute_local_aabb(fan_node)
						if old_bb.size.y > 0.1:
							blades.position.y = old_bb.position.y + 0.14

	# Upgrade static non-container bookcases in-place
	var bc_paths := [
		"Rooms6_9_LivingFurnishings/Rm6_HallBookcase_Mid",
		"Rooms1016_DiningKitchenFurnishings/Rm10_WestBookcase",
		"Rooms1016_DiningKitchenFurnishings/Rm16_PantryShelf",
		"Bedrooms_Furnishings/Rm1_Bookcase_North",
		"Bedrooms_Furnishings/Rm3_Bookcase_NW",
		"Bedrooms_Furnishings/Rm5_Bookcase_South",
		"Bedrooms_Furnishings/Rm12_Bookcase_North",
	]
	for bp in bc_paths:
		var bc := maze.get_node_or_null(bp) as Node3D
		if bc and bc.get_node_or_null("SearchableContainer") == null:
			_replace_visuals_autofit(bc, "furniture/bookcase.glb", Vector3.ZERO, "exact_xyz", 0.0, 1.0, [], false, false, "PsxBookcase")
