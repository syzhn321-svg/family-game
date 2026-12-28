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


static func _enforce_psx_no_shadow(node: Node, override_tex: Texture2D = null) -> void:
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if override_tex != null:
				var m := StandardMaterial3D.new()
				m.albedo_texture = override_tex
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				m.roughness = 0.80
				m.metallic = 0.06
				mi.material_override = m
			elif mi.mesh != null:
				for si in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(si)
					if mat is StandardMaterial3D:
						var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
						mi.set_surface_override_material(si, dup)
		for ch in cur.get_children():
			stack.append(ch)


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
	_dress_garage_and_barn(furn)
	_dress_cellar_and_attic()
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
		{"origin": Vector3(4.5, 2.15, -8.0), "dir": Vector3(-1, 0, 0), "max_dist": 8.0, "tex": "art/painting_5.png", "size": Vector2(0.74, 0.56), "weird_s2": false},
		{"origin": Vector3(20.5, 2.22, -6.5), "dir": Vector3(0, 0, -1), "max_dist": 10.0, "tex": "art/painting_6.png", "size": Vector2(0.76, 0.56), "weird_s2": false},
		{"origin": Vector3(32.5, 2.20, 10.5), "dir": Vector3(1, 0, 0), "max_dist": 10.0, "tex": "art/painting_7.png", "size": Vector2(0.72, 0.52), "weird_s2": false},
		# Utility wall details snapped flush to real walls
		{"origin": Vector3(10.5, 1.48, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "prop", "glb": "utility/thermostat.glb", "depth_offset": 0.020, "scale": Vector3(1.25, 1.25, 1.25)},
		{"origin": Vector3(12.2, 2.40, 2.0), "dir": Vector3(0, 0, 1), "max_dist": 10.0, "kind": "prop", "glb": "utility/junction_box.glb", "depth_offset": 0.022, "scale": Vector3(1.35, 1.35, 1.35)},
		{"origin": Vector3(44.5, 1.45, -14.2), "dir": Vector3(1, 0, 0), "max_dist": 8.0, "kind": "prop", "glb": "utility/circuit_breaker.glb", "depth_offset": 0.06, "scale": Vector3(1.0, 1.0, 1.0), "rot_offset": Vector3(0.0, 90.0, 0.0)},
		{"origin": Vector3(44.5, 1.35, -13.3), "dir": Vector3(1, 0, 0), "max_dist": 8.0, "kind": "prop", "glb": "utility/wall_switch.glb", "depth_offset": 0.03, "scale": Vector3(0.022, 0.022, 0.022)},
		{"origin": Vector3(44.5, 1.85, -14.2), "dir": Vector3(1, 0, 0), "max_dist": 8.0, "kind": "prop", "glb": "utility/sign_chemical_rusty.glb", "depth_offset": 0.022, "scale": Vector3(0.16, 0.16, 0.16)},
	]

	# Entrance Mat just inside main front doorway
	_spawn_prop(_static_root, "retro/EntranceMat.fbx", Vector3(10.5, 0.025, -14.8), Vector3.ZERO, Vector3(1.15, 1.0, 1.15), "retro/EntranceMat.png", "PsxEntranceMat")


func _dress_garage_and_barn(furn: Node3D) -> void:
	# Garage locker, rolling tool chest, bucket & shovel near workbench (clear of car!)
	var garage: Node3D = furn.get_node_or_null("Exterior_RoofedGarage") as Node3D if furn else null
	if garage:
		_spawn_prop(garage, "retro/MetalLockerStorage.fbx", Vector3(45.55, 0.015, -12.35), Vector3(0.0, 90.0, 0.0), Vector3(0.92, 0.92, 0.92), "retro/MetalLockerStorage.png", "PsxGarageLocker")
		_spawn_prop(garage, "retro/Bucket.fbx", Vector3(44.95, 0.015, -13.35), Vector3.ZERO, Vector3(0.90, 0.90, 0.90), "retro/Bucket.png", "PsxGarageBucket")
		_spawn_prop(garage, "retro/Shovel.fbx", Vector3(45.85, 0.015, -15.35), Vector3(8.0, -90.0, 0.0), Vector3(0.95, 0.95, 0.95), "retro/Shovel.png", "PsxGarageShovel")
		_spawn_prop(garage, "utility/rolling_tool_chest.glb", Vector3(45.55, 0.375, -10.85), Vector3(0.0, -90.0, 0.0), Vector3(0.18, 0.18, 0.18), "", "PsxRollingToolChest")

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
		["Concrete_Debris_1", Vector3(46.8, 0.12, -1.2), Vector3(-90, 28, 0), Vector3.ONE * 0.70],
	]
	for s in perm_specs:
		_spawn_debris(_perm_grime, s[0], s[1], s[2], s[3])

	# --- State 1: Lesser Dilapidated House (revealed when enemy wakes!) ---
	# Ground floor edges/corners — flat sheets rotated X = -90 to lie flat on tiles!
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
	]
	for s in s1_specs:
		_spawn_debris(_decay_state_1, s[0], s[1], s[2], s[3])

	# --- State 2: Full Cursed/Dilapidated House (revealed on Secret Cellar / Dorper unlock!) ---
	var s2_specs: Array = [
		["Wooden_Plank_1", Vector3(7.4, 0.055, -3.55), Vector3(-90, 22, 0), Vector3.ONE * 0.85],
		["Wooden_Plank_2", Vector3(13.1, 0.055, -3.25), Vector3(-90, -28, 0), Vector3.ONE * 0.82],
		["TrashBag_1", Vector3(6.2, 0.52, -3.4), Vector3(0, 35, 0), Vector3.ONE * 0.68],
		["TrashBag_2", Vector3(33.9, 0.52, 15.8), Vector3(0, -28, 0), Vector3.ONE * 0.68],
		["Concrete_Debris_2", Vector3(12.2, 0.10, -3.2), Vector3(-90, 19, 0), Vector3.ONE * 0.72],
		["Sheet_Metal_2", Vector3(24.0, 0.045, 4.4), Vector3(-90, 26, 0), Vector3.ONE * 0.70],
		["Glass_Shards_2", Vector3(10.5, 0.028, -2.5), Vector3(-90, -15, 0), Vector3.ONE * 0.95],
		["GlassBottle_3_Broken", Vector3(25.2, 0.095, -3.8), Vector3(0, 74, 0), Vector3.ONE * 0.85],
		["Cinder_Block_2", Vector3(35.4, 0.18, 16.0), Vector3(0, -32, 0), Vector3.ONE * 0.68],
	]
	for s in s2_specs:
		_spawn_debris(_decay_state_2, s[0], s[1], s[2], s[3])

	# State 2 sinister redacted family documents revealed on Living Room floor
	_spawn_prop(_decay_state_2, "utility/redacted_envelope.glb", Vector3(9.8, 0.025, -2.2), Vector3(0.0, 32.0, 0.0), Vector3(1.30, 1.30, 1.30), "", "S2RedactedEnvelope")
	_spawn_prop(_decay_state_2, "utility/log_stack.glb", Vector3(10.2, 0.025, -2.0), Vector3(0.0, -18.0, 0.0), Vector3(1.25, 1.25, 1.25), "", "S2LogStack")
