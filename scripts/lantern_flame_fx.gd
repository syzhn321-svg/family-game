class_name LanternFlameFX
extends Node3D

## Animated multi-layer kerosene flame rendered inside the hurricane lantern globe.
## Uses unshaded teardrop lathe meshes + a single cached additive radial glow halo
## with zero per-frame allocations. Reacts organically to movement drafts and
## Pontianak haunt proximity.

static var _halo_tex: ImageTexture = null

var is_lit: bool = false
var haunt_intensity: float = 0.0

var _base_scale: float = 1.0
var _t: float = 0.0
var _prev_world_pos: Vector3 = Vector3.ZERO
var _has_prev_pos: bool = false
var _sway_vel: Vector2 = Vector2.ZERO
var _flicker_mult: float = 1.0

var _outer_flame: MeshInstance3D = null
var _inner_core: MeshInstance3D = null
var _blue_base: MeshInstance3D = null
var _halo: MeshInstance3D = null
var _outer_mat: StandardMaterial3D = null
var _inner_mat: StandardMaterial3D = null
var _halo_mat: StandardMaterial3D = null


static func _get_halo_texture() -> ImageTexture:
	if _halo_tex != null:
		return _halo_tex
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz - 1) * 0.5
	for y in range(sz):
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var r: float = sqrt(dx * dx + dy * dy)
			var a: float = pow(clampf(1.0 - r, 0.0, 1.0), 2.2)
			var g: float = lerpf(0.58, 0.96, a)
			var b: float = lerpf(0.14, 0.62, a * a)
			img.set_pixel(x, y, Color(1.0, g, b, a))
	_halo_tex = ImageTexture.create_from_image(img)
	return _halo_tex


static func _build_teardrop_mesh(max_r: float, height: float, segs: int = 16) -> ArrayMesh:
	var profile: Array[Vector2] = [
		Vector2(0.0001 * max_r, 0.0),
		Vector2(0.58 * max_r, height * 0.08),
		Vector2(0.96 * max_r, height * 0.22),
		Vector2(1.00 * max_r, height * 0.34),
		Vector2(0.84 * max_r, height * 0.50),
		Vector2(0.56 * max_r, height * 0.68),
		Vector2(0.28 * max_r, height * 0.85),
		Vector2(0.08 * max_r, height * 0.95),
		Vector2(0.0001 * max_r, height),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = profile.size()
	for r_i in range(rings - 1):
		var p0: Vector2 = profile[r_i]
		var p1: Vector2 = profile[r_i + 1]
		for s in range(segs):
			var a0: float = TAU * float(s) / float(segs)
			var a1: float = TAU * float(s + 1) / float(segs)
			var c0 := cos(a0)
			var s0 := sin(a0)
			var c1 := cos(a1)
			var s1 := sin(a1)
			var v00 := Vector3(p0.x * c0, p0.y, p0.x * s0)
			var v10 := Vector3(p0.x * c1, p0.y, p0.x * s1)
			var v01 := Vector3(p1.x * c0, p1.y, p1.x * s0)
			var v11 := Vector3(p1.x * c1, p1.y, p1.x * s1)
			st.add_vertex(v00)
			st.add_vertex(v01)
			st.add_vertex(v11)
			st.add_vertex(v00)
			st.add_vertex(v11)
			st.add_vertex(v10)
	st.generate_normals()
	return st.commit()


func setup(scale_factor: float = 1.0) -> void:
	_base_scale = scale_factor
	_t = randf_range(0.0, 100.0)

	# 1. Outer amber-orange kerosene flame tongue
	_outer_mat = StandardMaterial3D.new()
	_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_mat.albedo_color = Color(1.0, 0.62, 0.16, 0.92)
	_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_outer_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_outer_flame = MeshInstance3D.new()
	_outer_flame.name = "OuterFlame"
	_outer_flame.mesh = _build_teardrop_mesh(0.0115 * scale_factor, 0.036 * scale_factor, 16)
	_outer_flame.material_override = _outer_mat
	_outer_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_outer_flame)

	# 2. Inner hot yellow-white core
	_inner_mat = StandardMaterial3D.new()
	_inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_inner_mat.albedo_color = Color(1.0, 0.97, 0.82)
	_inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_inner_core = MeshInstance3D.new()
	_inner_core.name = "InnerCore"
	_inner_core.mesh = _build_teardrop_mesh(0.0062 * scale_factor, 0.022 * scale_factor, 14)
	_inner_core.position = Vector3(0.0, 0.002 * scale_factor, 0.0)
	_inner_core.material_override = _inner_mat
	_inner_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_inner_core)

	# 3. Cool translucent blue combustion collar at wick base
	var blue_mat := StandardMaterial3D.new()
	blue_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blue_mat.albedo_color = Color(0.24, 0.56, 1.0, 0.72)
	blue_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blue_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_blue_base = MeshInstance3D.new()
	_blue_base.name = "BlueBase"
	_blue_base.mesh = _build_teardrop_mesh(0.0085 * scale_factor, 0.0075 * scale_factor, 14)
	_blue_base.position = Vector3(0.0, -0.001 * scale_factor, 0.0)
	_blue_base.material_override = blue_mat
	_blue_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_blue_base)

	# 4. Soft additive billboard glow halo around flame
	_halo_mat = StandardMaterial3D.new()
	_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.albedo_texture = _get_halo_texture()
	_halo_mat.albedo_color = Color(1.0, 0.68, 0.24, 0.48)
	_halo_mat.no_depth_test = false
	_halo_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	_halo = MeshInstance3D.new()
	_halo.name = "FlameHalo"
	var qm := QuadMesh.new()
	qm.size = Vector2(0.068, 0.078) * scale_factor
	_halo.mesh = qm
	_halo.position = Vector3(0.0, 0.017 * scale_factor, 0.0)
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halo)

	set_lit(false)


func set_lit(lit: bool) -> void:
	is_lit = lit
	visible = lit
	set_process(lit)
	if lit:
		_has_prev_pos = false
		_sway_vel = Vector2.ZERO
	else:
		_flicker_mult = 1.0


func set_haunt_intensity(val: float) -> void:
	haunt_intensity = clampf(val, 0.0, 1.0)


func get_flicker_energy_mult() -> float:
	if not is_lit:
		return 1.0
	return _flicker_mult


func _process(delta: float) -> void:
	if not is_lit:
		set_process(false)
		return

	_t += delta * (1.0 + haunt_intensity * 1.4)
	var w1 := sin(_t * 6.8)
	var w2 := sin(_t * 13.7 + 1.1)
	var w3 := cos(_t * 9.3 + 2.4)

	# Subtle movement draft lean so walking trails the flame realistically
	var target_sway := Vector2.ZERO
	if is_inside_tree() and delta > 0.0001:
		var cur_pos: Vector3 = global_position
		if _has_prev_pos:
			var vel_world: Vector3 = (cur_pos - _prev_world_pos) / delta
			var vel_local: Vector3 = global_transform.basis.inverse() * vel_world
			target_sway = Vector2(
				clampf(vel_local.z * 0.085, -0.28, 0.28),
				clampf(-vel_local.x * 0.085, -0.28, 0.28)
			)
		_prev_world_pos = cur_pos
		_has_prev_pos = true
	_sway_vel = _sway_vel.lerp(target_sway, clampf(delta * 9.0, 0.0, 1.0))

	var haunt_jolt := 0.0
	if haunt_intensity > 0.01:
		haunt_jolt = sin(_t * 23.0) * 0.16 * haunt_intensity

	var stretch: float = (w1 * 0.07 + w2 * 0.05) - haunt_intensity * 0.28
	var sxz: float = maxf(0.55, 1.0 - stretch * 0.35)
	var sy: float = maxf(0.45, 1.0 + stretch)

	var lean_x: float = _sway_vel.x + (w1 * 0.055 + w3 * 0.035) * (1.0 + haunt_intensity * 1.8) + haunt_jolt
	var lean_z: float = _sway_vel.y + (w2 * 0.045 - w3 * 0.030) * (1.0 + haunt_intensity * 1.8)

	if _outer_flame:
		_outer_flame.scale = Vector3(sxz, sy, sxz)
		_outer_flame.rotation = Vector3(lean_x, 0.0, lean_z)
	if _inner_core:
		var isy: float = maxf(0.45, 1.0 + stretch * 0.72)
		var isxz: float = maxf(0.55, 1.0 - stretch * 0.24)
		_inner_core.scale = Vector3(isxz, isy, isxz)
		_inner_core.rotation = Vector3(lean_x * 0.65, 0.0, lean_z * 0.65)
	if _halo:
		var hsc: float = clampf(1.0 + w1 * 0.06 + w2 * 0.04 - haunt_intensity * 0.30, 0.50, 1.25)
		_halo.scale = Vector3(hsc, hsc, hsc)

	_flicker_mult = clampf(1.0 + w1 * 0.045 + w2 * 0.032, 0.88, 1.10)

	if _outer_mat:
		if haunt_intensity > 0.01:
			_outer_mat.albedo_color = Color(1.0, 0.62, 0.16, 0.92).lerp(Color(0.88, 0.32, 0.12, 0.78), haunt_intensity * 0.65)
		else:
			_outer_mat.albedo_color = Color(1.0, 0.62, 0.16, 0.92)
	if _halo_mat:
		var base_a: float = clampf(0.48 + w2 * 0.05, 0.20, 0.60)
		_halo_mat.albedo_color.a = base_a * (1.0 - haunt_intensity * 0.55)
