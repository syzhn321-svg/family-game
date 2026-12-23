class_name BarnDorperSheep
extends StaticBody3D

## Easter egg black-and-white Dorper sheep resting inside the locked rear barn pen.
## Merged into just 2 ArrayMeshes (BodyMesh + HeadPivot/HeadMesh) for minimal draw calls.
## Interactable: petting plays a gentle bleat and grants a small sanity charm.

const PET_COOLDOWN: float = 15.0

var _body_mesh: MeshInstance3D = null
var _head_pivot: Node3D = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_bleat: AudioStreamWAV = null
var _anim_t: float = 0.0
var _happy_timer: float = 0.0
var _pet_cooldown: float = 0.0


func setup() -> void:
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.58, 0.92, 1.18)
	col.shape = bs
	col.position = Vector3(0.0, 0.46, 0.0)
	add_child(col)

	var c_wool := Color(0.90, 0.88, 0.83)
	var c_wool_shade := Color(0.82, 0.80, 0.74)
	var c_black := Color(0.09, 0.09, 0.10)
	var c_muzzle := Color(0.14, 0.13, 0.14)
	var c_eye_white := Color(0.90, 0.88, 0.82)
	var c_eye_pupil := Color(0.04, 0.04, 0.05)

	# 1. BodyMesh: woolly cream-white Dorper torso, black shoulder/chest collar, 4 legs + hooves, tail
	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Plump overlapping woolly torso clusters (facing local +Z)
	_append_ellipsoid(st_body, Vector3(0.0, 0.59, -0.05), Vector3(0.28, 0.25, 0.44), c_wool, 10, 8)
	_append_ellipsoid(st_body, Vector3(0.0, 0.61, -0.26), Vector3(0.25, 0.23, 0.26), c_wool_shade, 8, 6)
	_append_ellipsoid(st_body, Vector3(0.0, 0.60, 0.16), Vector3(0.26, 0.24, 0.24), c_wool, 8, 6)
	# Characteristic Dorper black chest & shoulder transition collar
	_append_ellipsoid(st_body, Vector3(0.0, 0.62, 0.30), Vector3(0.21, 0.21, 0.18), c_black, 8, 6)
	# Short woolly tail at rear (-Z)
	_append_ellipsoid(st_body, Vector3(0.0, 0.58, -0.49), Vector3(0.09, 0.12, 0.08), c_wool_shade, 6, 5)
	# 4 sturdy cream-white legs ending in matte black hooves
	for lx in [-0.15, 0.15]:
		for lz in [-0.28, 0.22]:
			_append_cylinder(st_body, Vector3(lx, 0.07, lz), Vector3(lx, 0.48, lz), 0.058, 0.068, c_wool_shade, 8)
			_append_cylinder(st_body, Vector3(lx, 0.0, lz), Vector3(lx, 0.075, lz), 0.052, 0.056, c_black, 8)

	_body_mesh = MeshInstance3D.new()
	_body_mesh.name = "BodyMesh"
	_body_mesh.mesh = st_body.commit()
	_body_mesh.material_override = _make_vcol_mat(0.92, 0.0)
	add_child(_body_mesh)

	# 2. HeadPivot/HeadMesh: iconic jet-black Dorper head, upper neck, drooping ears, eyes, muzzle
	_head_pivot = Node3D.new()
	_head_pivot.name = "HeadPivot"
	_head_pivot.position = Vector3(0.0, 0.68, 0.32)
	add_child(_head_pivot)

	var st_head := SurfaceTool.new()
	st_head.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Neck angled up and forward
	_append_cylinder(st_head, Vector3(0.0, -0.06, -0.02), Vector3(0.0, 0.14, 0.16), 0.135, 0.105, c_black, 8)
	# Cranium + tapered Dorper muzzle
	_append_ellipsoid(st_head, Vector3(0.0, 0.19, 0.21), Vector3(0.115, 0.120, 0.145), c_black, 8, 6)
	_append_ellipsoid(st_head, Vector3(0.0, 0.14, 0.34), Vector3(0.075, 0.072, 0.105), c_muzzle, 8, 6)
	# Soft drooping side ears
	for sx in [-1.0, 1.0]:
		_append_ellipsoid(st_head, Vector3(float(sx) * 0.145, 0.17, 0.17), Vector3(0.065, 0.032, 0.095), c_black, 6, 5)
		# Subtle eyes
		_append_ellipsoid(st_head, Vector3(float(sx) * 0.088, 0.215, 0.275), Vector3(0.022, 0.022, 0.018), c_eye_white, 6, 4)
		_append_ellipsoid(st_head, Vector3(float(sx) * 0.092, 0.215, 0.290), Vector3(0.012, 0.012, 0.010), c_eye_pupil, 5, 4)

	var head_mi := MeshInstance3D.new()
	head_mi.name = "HeadMesh"
	head_mi.mesh = st_head.commit()
	head_mi.material_override = _make_vcol_mat(0.84, 0.02)
	_head_pivot.add_child(head_mi)

	_sfx_bleat = _synth_sheep_bleat()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "SheepSfx"
	_sfx_player.position = Vector3(0.0, 0.85, 0.55)
	_sfx_player.unit_size = 5.0
	_sfx_player.max_distance = 18.0
	_sfx_player.volume_db = 0.5
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	return "Pet Dorper Sheep"


func interact(actor: Node = null) -> void:
	_happy_timer = 1.4
	if _sfx_player and _sfx_bleat:
		_sfx_player.stream = _sfx_bleat
		_sfx_player.pitch_scale = randf_range(0.94, 1.08)
		_sfx_player.play()
	if _pet_cooldown <= 0.0:
		_pet_cooldown = PET_COOLDOWN
		if actor and actor.get("sanity") != null:
			actor.set("sanity", clampf(float(actor.get("sanity")) + 5.0, 0.0, 100.0))
	if actor and actor.has_method("show_hotbar_feedback"):
		actor.call("show_hotbar_feedback", "The Dorper sheep bleats happily.")


func _process(delta: float) -> void:
	_anim_t += delta
	if _pet_cooldown > 0.0:
		_pet_cooldown = maxf(0.0, _pet_cooldown - delta)
	if _body_mesh:
		var breath := 1.0 + sin(_anim_t * 1.9) * 0.018
		_body_mesh.scale = Vector3(breath, 1.0 + (breath - 1.0) * 0.6, 1.0)
	if _head_pivot:
		if _happy_timer > 0.0:
			_happy_timer = maxf(0.0, _happy_timer - delta)
			_head_pivot.rotation = Vector3(sin(_anim_t * 11.0) * 0.14 - 0.06, sin(_anim_t * 7.5) * 0.18, 0.0)
		else:
			_head_pivot.rotation = Vector3(sin(_anim_t * 0.85) * 0.08 + 0.04, sin(_anim_t * 0.45) * 0.16, 0.0)


func _make_vcol_mat(rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	return m


func _append_ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, col: Color, segs: int, rings: int) -> void:
	for ri in range(rings):
		var v0 := float(ri) / float(rings)
		var v1 := float(ri + 1) / float(rings)
		var p0 := (v0 - 0.5) * PI
		var p1 := (v1 - 0.5) * PI
		for si in range(segs):
			var u0 := float(si) / float(segs) * TAU
			var u1 := float(si + 1) / float(segs) * TAU
			var a := Vector3(cos(p0) * cos(u0), sin(p0), cos(p0) * sin(u0))
			var b := Vector3(cos(p0) * cos(u1), sin(p0), cos(p0) * sin(u1))
			var c := Vector3(cos(p1) * cos(u1), sin(p1), cos(p1) * sin(u1))
			var d := Vector3(cos(p1) * cos(u0), sin(p1), cos(p1) * sin(u0))
			st.set_color(col)
			st.set_normal(a)
			st.add_vertex(center + a * radii)
			st.set_normal(c)
			st.add_vertex(center + c * radii)
			st.set_normal(b)
			st.add_vertex(center + b * radii)
			st.set_normal(a)
			st.add_vertex(center + a * radii)
			st.set_normal(d)
			st.add_vertex(center + d * radii)
			st.set_normal(c)
			st.add_vertex(center + c * radii)


func _append_cylinder(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, col: Color, segs: int) -> void:
	var axis := (p1 - p0).normalized()
	var ref := Vector3.RIGHT if absf(axis.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var u := axis.cross(ref).normalized()
	var v := axis.cross(u).normalized()
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		var d0 := u * cos(a0) + v * sin(a0)
		var d1 := u * cos(a1) + v * sin(a1)
		var v00 := p0 + d0 * r0
		var v01 := p0 + d1 * r0
		var v11 := p1 + d1 * r1
		var v10 := p1 + d0 * r1
		st.set_color(col)
		st.set_normal(d0)
		st.add_vertex(v00)
		st.set_normal(d1)
		st.add_vertex(v01)
		st.add_vertex(v11)
		st.set_normal(d0)
		st.add_vertex(v00)
		st.set_normal(d1)
		st.add_vertex(v11)
		st.set_normal(d0)
		st.add_vertex(v10)


func _synth_sheep_bleat() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.58
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(mix_rate)
		var env := sin(clampf(t / dur, 0.0, 1.0) * PI)
		var vibrato := 1.0 + 0.06 * sin(TAU * 13.5 * t)
		var f0 := 195.0 * vibrato
		var amp_mod := 0.65 + 0.35 * sin(TAU * 12.5 * t)
		var sig := (sin(TAU * f0 * t) * 0.45 + sin(TAU * f0 * 2.0 * t) * 0.35 + sin(TAU * f0 * 3.0 * t) * 0.20) * env * amp_mod * 0.55
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav
