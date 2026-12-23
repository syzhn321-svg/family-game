class_name GhostModels
extends RefCounted

## Procedural organic horror meshes for Pontianak & Pocong.
## All triangles are explicitly wound outward for Godot SurfaceTool.generate_normals()
## ((c - a).cross(b - a) points outward). Front face is -Z.


static func _add_tri_outward(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2, ref_center: Vector3) -> void:
	var desired := ((a + b + c) / 3.0 - ref_center).normalized()
	var n := (c - a).cross(b - a)
	if n.dot(desired) >= 0.0:
		st.set_uv(uva); st.add_vertex(a)
		st.set_uv(uvb); st.add_vertex(b)
		st.set_uv(uvc); st.add_vertex(c)
	else:
		st.set_uv(uva); st.add_vertex(a)
		st.set_uv(uvc); st.add_vertex(c)
		st.set_uv(uvb); st.add_vertex(b)


static func _add_tri_raw(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ref_center: Vector3) -> void:
	var desired := ((a + b + c) / 3.0 - ref_center).normalized()
	var n := (c - a).cross(b - a)
	if n.dot(desired) >= 0.0:
		st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	else:
		st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)


static func _add_tube_into(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], segs: int = 8, cap_end: bool = true) -> void:
	var count := pts.size()
	if count < 2:
		return
	var rings: Array = []
	for i in range(count):
		var p: Vector3 = pts[i]
		var t: Vector3
		if i == 0:
			t = (pts[1] - pts[0]).normalized()
		elif i == count - 1:
			t = (pts[i] - pts[i - 1]).normalized()
		else:
			t = (pts[i + 1] - pts[i - 1]).normalized()
		if t.length_squared() < 0.0001:
			t = Vector3.DOWN
		var ref_up := Vector3.FORWARD if absf(t.dot(Vector3.UP)) > 0.9 else Vector3.UP
		var right := t.cross(ref_up).normalized()
		var up := right.cross(t).normalized()
		var r: float = float(radii[mini(i, radii.size() - 1)])
		var ring: Array[Vector3] = []
		for s in range(segs):
			var ang := TAU * float(s) / float(segs)
			ring.append(p + (right * cos(ang) + up * sin(ang)) * r)
		rings.append(ring)

	for i in range(count - 1):
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[i + 1]
		var mid := (pts[i] + pts[i + 1]) * 0.5
		for s in range(segs):
			var sn := (s + 1) % segs
			_add_tri_raw(st, r0[s], r0[sn], r1[sn], mid)
			_add_tri_raw(st, r0[s], r1[sn], r1[s], mid)

	if cap_end:
		var last_p := pts[count - 1]
		var prev_p := pts[count - 2]
		var tip := last_p + (last_p - prev_p).normalized() * (float(radii[radii.size() - 1]) * 1.4 + 0.004)
		var r_last: Array[Vector3] = rings[count - 1]
		for s in range(segs):
			var sn := (s + 1) % segs
			_add_tri_raw(st, r_last[s], r_last[sn], tip, last_p)


static func _add_ellipsoid_into(st: SurfaceTool, center: Vector3, radii: Vector3, segs: int = 8, rings: int = 6) -> void:
	var lat_rings: Array = []
	for ri in range(rings + 1):
		var v := float(ri) / float(rings)
		var phi := v * PI
		var sy := cos(phi)
		var sr := sin(phi)
		var ring: Array[Vector3] = []
		for si in range(segs):
			var u := float(si) / float(segs)
			var theta := u * TAU
			ring.append(center + Vector3(cos(theta) * sr * radii.x, sy * radii.y, sin(theta) * sr * radii.z))
		lat_rings.append(ring)
	for ri in range(rings):
		var r0: Array[Vector3] = lat_rings[ri]
		var r1: Array[Vector3] = lat_rings[ri + 1]
		for si in range(segs):
			var sn := (si + 1) % segs
			_add_tri_raw(st, r0[si], r0[sn], r1[sn], center)
			_add_tri_raw(st, r0[si], r1[sn], r1[si], center)


# ==============================================================================
# PONTIANAK SCULPTED ANATOMY & DRAPED CLOTH
# ==============================================================================

static func build_pontianak_skirt(height: float = 1.32) -> ArrayMesh:
	## Open-ended pleated dress skirt with vertical cloth folds & jagged tattered hem.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 28
	var v_rings := 12
	var hh := height * 0.5
	var grid: Array = []
	var uvs: Array = []

	for ri in range(v_rings + 1):
		var t := float(ri) / float(v_rings)  # 0 = waist top, 1 = tattered hem
		var base_rx := lerpf(0.156, 0.40, pow(t, 0.92))
		var base_rz := lerpf(0.104, 0.34, pow(t, 0.92))
		var fold_amp := lerpf(0.008, 0.056, pow(t, 1.15))
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var ang := u * TAU
			var fold := sin(ang * 7.0 + t * 1.4) * 0.65 + sin(ang * 11.0 + 0.8 - t * 0.9) * 0.35
			var tear := (sin(ang * 5.0 + 0.4) * 0.5 + sin(ang * 13.0 + 2.1) * 0.35 + sin(ang * 19.0) * 0.15)
			var y_drop := -0.078 * maxf(0.0, t - 0.55) / 0.45 * tear
			var y := lerpf(hh, -hh, t) + y_drop
			var rx := base_rx + fold * fold_amp
			var rz := base_rz + fold * fold_amp * 0.92
			# Subtle backward billow of dress tail
			var z_shift := pow(t, 1.5) * 0.045
			row.append(Vector3(cos(ang) * rx, y, sin(ang) * rz + z_shift))
			uv_row.append(Vector2(u, t))
		grid.append(row)
		uvs.append(uv_row)

	for ri in range(v_rings):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		var yc := lerpf(hh, -hh, (float(ri) + 0.5) / float(v_rings))
		var ref_c := Vector3(0.0, yc, 0.0)
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)

	st.generate_normals()
	return st.commit()


static func build_pontianak_bodice() -> ArrayMesh:
	## Sculpted gaunt upper torso, sloped shoulders, and sunken collarbone mantle.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 22
	# [y, rx, rz, z_off, fold_amp]
	var profile := [
		[-0.175, 0.156, 0.104, 0.000, 0.008], # Waist meeting skirt top
		[-0.080, 0.132, 0.094, -0.002, 0.006], # Narrow gaunt ribcage
		[0.030,  0.148, 0.104, -0.006, 0.005], # Chest
		[0.125,  0.168, 0.096, -0.004, 0.004], # Shoulders
		[0.180,  0.118, 0.074, -0.002, 0.003], # Sloped collarbone
		[0.205,  0.056, 0.052, -0.008, 0.002], # Neckline collar
	]
	var grid: Array = []
	var uvs: Array = []
	for ri in range(profile.size()):
		var p: Array = profile[ri]
		var y: float = float(p[0])
		var rx: float = float(p[1])
		var rz: float = float(p[2])
		var z_off: float = float(p[3])
		var f_amp: float = float(p[4])
		var v := float(ri) / float(profile.size() - 1)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var ang := u * TAU
			var fold := sin(ang * 8.0) * f_amp
			row.append(Vector3(cos(ang) * (rx + fold), y, sin(ang) * (rz + fold) + z_off))
			uv_row.append(Vector2(u, v))
		grid.append(row)
		uvs.append(uv_row)

	for ri in range(profile.size() - 1):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		var ref_c := Vector3(0.0, (float(profile[ri][0]) + float(profile[ri + 1][0])) * 0.5, 0.0)
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)

	st.generate_normals()
	return st.commit()


static func build_pontianak_skull() -> ArrayMesh:
	## Sculpted gaunt female horror skull (front -Z) with brow ridge, concave eye sockets,
	## sharp cheekbones, sunken cheeks, and narrow nose bridge.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var rings := 16
	var grid: Array = []
	var uvs: Array = []

	for ri in range(rings + 1):
		var v := float(ri) / float(rings)
		var phi := v * PI
		var sy := cos(phi)
		var sr := sin(phi)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var theta := u * TAU
			var dir := Vector3(cos(theta) * sr, sy, sin(theta) * sr)
			# Elongated gaunt base cranium
			var pos := Vector3(dir.x * 0.086, dir.y * 0.132 + 0.015, dir.z * 0.104)
			# Taper lower face into sharp gaunt maxilla
			if dir.y < 0.0:
				var tf := clampf(-dir.y, 0.0, 1.0)
				pos.x *= lerpf(1.0, 0.68, tf)
				pos.z *= lerpf(1.0, 0.80, tf)
			# Front facial sculpting (-Z)
			if dir.z < -0.15:
				var front_w := clampf((-dir.z - 0.15) / 0.85, 0.0, 1.0)
				# Brow ridge
				var brow := exp(-pow((pos.y - 0.056) * 42.0, 2.0)) * front_w * (1.0 - clampf(absf(pos.x) / 0.072, 0.0, 1.0))
				pos.z -= brow * 0.010
				# Recessed orbital sockets aligned with _eye_pivots (x = +-0.034, y = 0.018)
				var d_el := Vector2(pos.x + 0.034, (pos.y - 0.018) * 1.15).length()
				var d_er := Vector2(pos.x - 0.034, (pos.y - 0.018) * 1.15).length()
				var eye_pit := maxf(exp(-pow(d_el / 0.025, 2.0)), exp(-pow(d_er / 0.025, 2.0))) * front_w
				pos.z += eye_pit * 0.022
				# High sharp cheekbones
				var d_cl := Vector2(pos.x + 0.056, (pos.y + 0.012) * 1.3).length()
				var d_cr := Vector2(pos.x - 0.056, (pos.y + 0.012) * 1.3).length()
				var cheek_bone := maxf(exp(-pow(d_cl / 0.024, 2.0)), exp(-pow(d_cr / 0.024, 2.0))) * front_w
				pos.z -= cheek_bone * 0.010
				pos.x += signf(pos.x) * cheek_bone * 0.008
				# Hollow sunken cheeks below zygomatic arch
				var d_hl := Vector2(pos.x + 0.048, (pos.y + 0.048) * 1.1).length()
				var d_hr := Vector2(pos.x - 0.048, (pos.y + 0.048) * 1.1).length()
				var hollow := maxf(exp(-pow(d_hl / 0.026, 2.0)), exp(-pow(d_hr / 0.026, 2.0))) * front_w
				pos.z += hollow * 0.016
				pos.x -= signf(pos.x) * hollow * 0.007
				# Narrow nose bridge
				var nose := exp(-pow(pos.x / 0.011, 2.0)) * exp(-pow((pos.y + 0.002) / 0.032, 2.0)) * front_w
				pos.z -= nose * 0.014
			row.append(pos)
			uv_row.append(Vector2(u, v))
		grid.append(row)
		uvs.append(uv_row)

	var ref_c := Vector3(0.0, 0.015, 0.0)
	for ri in range(rings):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)

	st.generate_normals()
	return st.commit()


static func build_pontianak_jaw() -> ArrayMesh:
	## Sculpted gaunt distended mandible bone for _jaw_pivot.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	var rings := 10
	var grid: Array = []
	var uvs: Array = []
	for ri in range(rings + 1):
		var v := float(ri) / float(rings)
		var phi := v * PI
		var sy := cos(phi)
		var sr := sin(phi)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var theta := u * TAU
			var d := Vector3(cos(theta) * sr, sy, sin(theta) * sr)
			var pos := Vector3(d.x * 0.048, d.y * 0.095 - 0.105, d.z * 0.062 - 0.008)
			if d.y < -0.2:
				pos.x *= lerpf(1.0, 0.72, clampf((-d.y - 0.2) / 0.8, 0.0, 1.0))
				if d.z < 0.0:
					pos.z -= 0.008 * clampf((-d.y - 0.2) / 0.8, 0.0, 1.0)
			row.append(pos)
			uv_row.append(Vector2(u, v))
		grid.append(row)
		uvs.append(uv_row)

	var ref_c := Vector3(0.0, -0.105, -0.008)
	for ri in range(rings):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)

	st.generate_normals()
	return st.commit()


static func build_pontianak_teeth(is_upper: bool) -> ArrayMesh:
	## Combines 7 crooked jagged needle-like teeth into 1 ArrayMesh.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base_y := -0.029 if is_upper else -0.165
	var dir_y := -1.0 if is_upper else 1.0
	for i in range(-3, 4):
		var fi := float(i)
		var tx := fi * 0.0064
		var tz := -0.084 + absf(fi) * 0.0038 if is_upper else -0.072 + absf(fi) * 0.0036
		var t_len := (0.021 if (absi(i) == 2) else (0.016 if i % 2 == 0 else 0.013))
		var tilt_x := fi * 0.0014
		var p0 := Vector3(tx, base_y, tz)
		var p1 := Vector3(tx + tilt_x, base_y + dir_y * t_len, tz + (0.003 if is_upper else -0.003))
		_add_tube_into(st, [p0, p1], [0.0034, 0.0006], 6, true)
	st.generate_normals()
	return st.commit()


static func build_pontianak_hair_veil() -> ArrayMesh:
	## Combines 15 layered subdivided hair ribbons into 1 single ArrayMesh for
	## ghost_cloth.gdshader (is_hair = true) wave & trailing animation.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var configs := [
		[-0.105, 0.012, 0.072, 0.84, -0.36],
		[-0.088, 0.020, 0.084, 0.98, -0.25],
		[-0.070, 0.028, 0.094, 1.12, -0.16],
		[-0.048, 0.038, 0.105, 1.24, -0.08],
		[-0.022, 0.046, 0.115, 1.32, -0.03],
		[0.006,  0.048, 0.112, 1.18, 0.02],
		[0.034,  0.044, 0.108, 1.28, 0.06],
		[0.058,  0.034, 0.100, 1.14, 0.13],
		[0.078,  0.024, 0.088, 0.98, 0.22],
		[0.096,  0.014, 0.076, 0.82, 0.34],
		[-0.060, 0.056, 0.106, 0.94, -0.10],
		[-0.024, 0.064, 0.118, 1.06, -0.04],
		[0.016,  0.066, 0.118, 1.02, 0.04],
		[0.052,  0.058, 0.106, 0.90, 0.10],
		[0.0,    0.074, 0.124, 1.20, 0.0],
	]
	var v_segs := 14
	var h_segs := 2
	for cfg in configs:
		var ox: float = float(cfg[0])
		var oz: float = float(cfg[1])
		var w: float = float(cfg[2])
		var ln: float = float(cfg[3])
		var yaw: float = float(cfg[4])
		var top_y: float = -0.03 if absf(ox) > 0.078 else 0.02
		var basis_r := Basis(Vector3.UP, yaw)
		var grid: Array = []
		var uvs: Array = []
		for ri in range(v_segs + 1):
			var vt := float(ri) / float(v_segs)
			var row: Array[Vector3] = []
			var uv_row: Array[Vector2] = []
			var cur_w := w * lerpf(1.0, 0.32, vt * vt)
			for si in range(h_segs + 1):
				var ut := float(si) / float(h_segs)
				var lx := (ut - 0.5) * cur_w
				var ly := top_y - vt * ln
				var lz := sin(vt * PI) * 0.025 + absf(ut - 0.5) * -0.012
				var pt := Vector3(ox, 0.0, oz) + basis_r * Vector3(lx, ly, lz)
				row.append(pt)
				uv_row.append(Vector2(ut, vt))
			grid.append(row)
			uvs.append(uv_row)
		for ri in range(v_segs):
			var r0: Array[Vector3] = grid[ri]
			var r1: Array[Vector3] = grid[ri + 1]
			var uv0: Array[Vector2] = uvs[ri]
			var uv1: Array[Vector2] = uvs[ri + 1]
			for si in range(h_segs):
				st.set_uv(uv0[si]); st.add_vertex(r0[si])
				st.set_uv(uv0[si + 1]); st.add_vertex(r0[si + 1])
				st.set_uv(uv1[si + 1]); st.add_vertex(r1[si + 1])
				st.set_uv(uv0[si]); st.add_vertex(r0[si])
				st.set_uv(uv1[si + 1]); st.add_vertex(r1[si + 1])
				st.set_uv(uv1[si]); st.add_vertex(r1[si])
	st.generate_normals()
	return st.commit()


static func build_pontianak_upper_sleeve(side: float) -> ArrayMesh:
	## Flared, pleated ragged upper sleeve covering shoulder (y=0) to elbow (y=-0.30).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 16
	var rings := 7
	var grid: Array = []
	var uvs: Array = []
	for ri in range(rings + 1):
		var t := float(ri) / float(rings)
		var r := lerpf(0.046, 0.068, pow(t, 1.35))
		var fold_amp := lerpf(0.002, 0.014, t)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var ang := u * TAU
			var fold := sin(ang * 5.0 + side * 0.6) * fold_amp
			var ragged_y := -0.042 * maxf(0.0, t - 0.6) / 0.4 * sin(ang * 3.0 + side * 1.3)
			row.append(Vector3(cos(ang) * (r + fold), -t * 0.30 + ragged_y, sin(ang) * (r + fold)))
			uv_row.append(Vector2(u, t))
		grid.append(row)
		uvs.append(uv_row)
	for ri in range(rings):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		var ref_c := Vector3(0.0, -(float(ri) + 0.5) / float(rings) * 0.30, 0.0)
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)
	st.generate_normals()
	return st.commit()


static func build_pontianak_forearm_and_claw_hand(side: float) -> ArrayMesh:
	## Emaciated forearm (y=0..-0.28) + narrow bony palm + 5 crooked skeletal fingers/claws.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Gaunt bony forearm from elbow (0,0,0) to wrist (0,-0.28,0)
	_add_tube_into(st, [
		Vector3(0.0, 0.02, 0.0),
		Vector3(side * 0.004, -0.10, -0.004),
		Vector3(side * 0.002, -0.21, -0.002),
		Vector3(0.0, -0.285, 0.0),
	], [0.028, 0.023, 0.017, 0.016], 10, false)

	# Narrow gaunt palm
	_add_ellipsoid_into(st, Vector3(0.0, -0.325, -0.002), Vector3(0.013, 0.044, 0.032), 10, 6)

	# 4 long crooked skeletal clawed fingers (index, middle, ring, pinky)
	var f_specs := [
		[-0.022, 0.145, 0.0052, -0.10],
		[-0.008, 0.162, 0.0054, -0.03],
		[0.008,  0.150, 0.0050,  0.04],
		[0.022,  0.122, 0.0044,  0.12],
	]
	for fs in f_specs:
		var fz: float = float(fs[0])
		var fl: float = float(fs[1])
		var fr: float = float(fs[2])
		var splay: float = float(fs[3])
		var p0 := Vector3(side * -0.004, -0.358, fz)
		var p1 := Vector3(side * -0.016, -0.358 - fl * 0.40, fz + splay * 0.06)
		var p2 := Vector3(side * -0.030, -0.358 - fl * 0.78, fz + splay * 0.10)
		var p3 := Vector3(side * -0.050, -0.358 - fl * 1.00, fz + splay * 0.12)
		_add_tube_into(st, [p0, p1, p2, p3], [fr, fr * 0.80, fr * 0.56, 0.0012], 6, true)

	# Long crooked claw thumb
	_add_tube_into(st, [
		Vector3(side * -0.008, -0.318, -0.026),
		Vector3(side * -0.024, -0.352, -0.044),
		Vector3(side * -0.042, -0.398, -0.040),
	], [0.0058, 0.0044, 0.0014], 6, true)

	st.generate_normals()
	return st.commit()


# ==============================================================================
# POCONG SCULPTED KAIN KAFAN SHROUD, TIES & DESICCATED SKULL
# ==============================================================================

static func build_pocong_shroud_body() -> ArrayMesh:
	## Single continuous sculpted kain kafan burial shroud (Y = 0.02 .. 1.65)
	## with pinched cinch-creases at ankles (0.14), knees (0.52), waist (0.94),
	## neck (1.62), subtle bound-arm contours, and organic cloth folds.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 28
	# [y, rx, rz, z_off, fold_amp]
	var profile := [
		[0.02, 0.095, 0.118, -0.015, 0.005], # Bundled feet base
		[0.08, 0.116, 0.128, -0.010, 0.006],
		[0.14, 0.092, 0.090,  0.000, 0.009], # Ankle cinch tie
		[0.24, 0.132, 0.118,  0.005, 0.007], # Calves
		[0.38, 0.156, 0.132,  0.004, 0.007],
		[0.52, 0.130, 0.110,  0.002, 0.010], # Knee cinch tie
		[0.68, 0.178, 0.140,  0.000, 0.007], # Thighs
		[0.82, 0.198, 0.148,  0.002, 0.007], # Hips
		[0.94, 0.158, 0.124,  0.000, 0.011], # Waist cinch tie
		[1.06, 0.192, 0.144, -0.004, 0.008], # Lower bound arms / belly
		[1.20, 0.214, 0.148, -0.006, 0.008], # Folded forearms contour
		[1.34, 0.222, 0.144, -0.004, 0.007], # Chest & upper bound arms
		[1.46, 0.216, 0.136,  0.000, 0.006], # Upper shoulders
		[1.54, 0.178, 0.118,  0.002, 0.006], # Shoulder slope
		[1.62, 0.104, 0.100,  0.004, 0.008], # Neck cinch tie
		[1.66, 0.112, 0.106,  0.004, 0.005], # Collar tuck into hood
	]
	var grid: Array = []
	var uvs: Array = []
	for ri in range(profile.size()):
		var p: Array = profile[ri]
		var y: float = float(p[0])
		var rx: float = float(p[1])
		var rz: float = float(p[2])
		var z_off: float = float(p[3])
		var f_amp: float = float(p[4])
		var v := float(ri) / float(profile.size() - 1)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var ang := u * TAU
			var fold := sin(ang * 7.0 + y * 3.1) * 0.65 + sin(ang * 13.0 - y * 1.9) * 0.35
			# Subtle vertical overlap seam ridge down the front-right shroud edge
			var seam_d := absf(wrapf(ang - (-PI * 0.42), -PI, PI))
			var seam := exp(-pow(seam_d / 0.12, 2.0)) * 0.009
			# Subtle folded-forearm bump across chest (-Z) around Y = 1.15..1.34
			var arm_bump := 0.0
			if y > 1.05 and y < 1.40 and sin(ang) < -0.25:
				arm_bump = exp(-pow((y - 1.24) / 0.085, 2.0)) * (-sin(ang) - 0.25) * 0.022
			var lx := cos(ang) * (rx + fold * f_amp + seam)
			var lz := sin(ang) * (rz + fold * f_amp + seam + arm_bump) + z_off
			row.append(Vector3(lx, y, lz))
			uv_row.append(Vector2(u, v))
		grid.append(row)
		uvs.append(uv_row)

	for ri in range(profile.size() - 1):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		var ref_c := Vector3(0.0, (float(profile[ri][0]) + float(profile[ri + 1][0])) * 0.5, 0.0)
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)

	# Cap bottom bundle cleanly
	var bot_c := Vector3(0.0, 0.015, -0.015)
	var r_bot: Array[Vector3] = grid[0]
	for si in range(segs):
		_add_tri_raw(st, r_bot[si], bot_c, r_bot[si + 1], Vector3(0.0, 0.20, 0.0))

	st.generate_normals()
	return st.commit()


static func build_pocong_ties() -> ArrayMesh:
	## Combines all 4 cinched kain kafan rope ties (ankles, knees, waist, neck)
	## plus a front-offset knot and 2 dangling cloth tie-tails at each binding.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var specs := [
		[0.14, 0.098, 0.096, 0.000, -0.018, 0.08],
		[0.52, 0.136, 0.116, 0.002,  0.025, 0.12],
		[0.94, 0.165, 0.131, 0.000, -0.022, 0.16],
		[1.62, 0.110, 0.106, 0.004,  0.018, 0.12],
	]
	var segs := 22
	for sp in specs:
		var y: float = float(sp[0])
		var rx: float = float(sp[1])
		var rz: float = float(sp[2])
		var z_off: float = float(sp[3])
		var kx: float = float(sp[4])
		var tail_len: float = float(sp[5])
		var ring_pts: Array[Vector3] = []
		var ring_r: Array[float] = []
		for si in range(segs + 1):
			var ang := TAU * float(si) / float(segs)
			ring_pts.append(Vector3(cos(ang) * rx, y, sin(ang) * rz + z_off))
			ring_r.append(0.011)
		_add_tube_into(st, ring_pts, ring_r, 6, false)

		# Small cloth knot on front face (-Z) + 2 limp hanging tie-tails
		var knot_p := Vector3(kx, y, -rz - 0.006 + z_off)
		_add_ellipsoid_into(st, knot_p, Vector3(0.022, 0.017, 0.015), 8, 6)
		for side in [-1.0, 1.0]:
			_add_tube_into(st, [
				knot_p + Vector3(side * 0.008, -0.004, -0.002),
				knot_p + Vector3(side * 0.018, -tail_len * 0.50, -0.006),
				knot_p + Vector3(side * 0.024, -tail_len, -0.004),
			], [0.009, 0.008, 0.005], 6, true)

	st.generate_normals()
	return st.commit()


static func build_pocong_hood_and_knot() -> ArrayMesh:
	## Continuous sculpted kain kafan hood tightly framing the rotting face oval (-Z),
	## hugging chin/cheeks/cranium, pinching at the crown, and flaring into a crinkled top-knot.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Head wrap shell (shifted back slightly so front face oval stays clear)
	var segs := 22
	var rings := 14
	var grid: Array = []
	var uvs: Array = []
	for ri in range(rings + 1):
		var v := float(ri) / float(rings)
		var phi := v * PI
		var sy := cos(phi)
		var sr := sin(phi)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var theta := u * TAU
			var d := Vector3(cos(theta) * sr, sy, sin(theta) * sr)
			var fold := sin(theta * 8.0 + sy * 4.0) * 0.004
			var pos := Vector3(d.x * (0.128 + fold), d.y * 0.148 + 0.010, d.z * (0.122 + fold) + 0.036)
			# Wrap tightly under chin
			if d.y < -0.45:
				pos.z -= (-d.y - 0.45) * 0.018
			row.append(pos)
			uv_row.append(Vector2(u, v))
		grid.append(row)
		uvs.append(uv_row)
	var ref_h := Vector3(0.0, 0.010, 0.036)
	for ri in range(rings):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_h)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_h)

	# 2. Iconic pinched & crinkled flaring top-knot (Y = 0.145 .. 0.36)
	var k_segs := 18
	var k_prof := [
		[0.145, 0.056, 0.052, 0.034, 0.004],
		[0.168, 0.032, 0.030, 0.036, 0.006], # Crown pinch tie
		[0.215, 0.052, 0.044, 0.040, 0.010],
		[0.285, 0.088, 0.068, 0.046, 0.016],
		[0.355, 0.106, 0.076, 0.050, 0.022], # Crinkled fanned crest
	]
	var k_grid: Array = []
	var k_uvs: Array = []
	for ri in range(k_prof.size()):
		var kp: Array = k_prof[ri]
		var ky: float = float(kp[0])
		var krx: float = float(kp[1])
		var krz: float = float(kp[2])
		var kz: float = float(kp[3])
		var kf: float = float(kp[4])
		var kv := float(ri) / float(k_prof.size() - 1)
		var k_row: Array[Vector3] = []
		var k_uv: Array[Vector2] = []
		for si in range(k_segs + 1):
			var ku := float(si) / float(k_segs)
			var kang := ku * TAU
			var pleat := sin(kang * 6.0 + kv * 1.8) * 0.65 + sin(kang * 11.0) * 0.35
			var kx_off := (ky - 0.16) * -0.10
			k_row.append(Vector3(cos(kang) * (krx + pleat * kf) + kx_off, ky, sin(kang) * (krz + pleat * kf) + kz))
			k_uv.append(Vector2(ku, kv))
		k_grid.append(k_row)
		k_uvs.append(k_uv)

	for ri in range(k_prof.size() - 1):
		var kr0: Array[Vector3] = k_grid[ri]
		var kr1: Array[Vector3] = k_grid[ri + 1]
		var kuv0: Array[Vector2] = k_uvs[ri]
		var kuv1: Array[Vector2] = k_uvs[ri + 1]
		var k_ref := Vector3(0.0, (float(k_prof[ri][0]) + float(k_prof[ri + 1][0])) * 0.5, 0.042)
		for si in range(k_segs):
			_add_tri_outward(st, kr0[si], kr0[si + 1], kr1[si + 1], kuv0[si], kuv0[si + 1], kuv1[si + 1], k_ref)
			_add_tri_outward(st, kr0[si], kr1[si + 1], kr1[si], kuv0[si], kuv1[si + 1], kuv1[si], k_ref)

	st.generate_normals()
	return st.commit()


static func build_pocong_skull() -> ArrayMesh:
	## Desiccated gaunt Pocong skull (front -Z) with recessed eye hollows,
	## sunken cheeks, collapsed nose bridge, and sealed lower face.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 22
	var rings := 16
	var grid: Array = []
	var uvs: Array = []
	for ri in range(rings + 1):
		var v := float(ri) / float(rings)
		var phi := v * PI
		var sy := cos(phi)
		var sr := sin(phi)
		var row: Array[Vector3] = []
		var uv_row: Array[Vector2] = []
		for si in range(segs + 1):
			var u := float(si) / float(segs)
			var theta := u * TAU
			var d := Vector3(cos(theta) * sr, sy, sin(theta) * sr)
			var pos := Vector3(d.x * 0.086, d.y * 0.128, d.z * 0.100 - 0.008)
			if d.z < -0.15:
				var fw := clampf((-d.z - 0.15) / 0.85, 0.0, 1.0)
				# Recessed dark eye socket hollows (aligned with x = +-0.031, y = 0.020)
				var d_el := Vector2(pos.x + 0.031, (pos.y - 0.020) * 1.15).length()
				var d_er := Vector2(pos.x - 0.031, (pos.y - 0.020) * 1.15).length()
				var pit := maxf(exp(-pow(d_el / 0.022, 2.0)), exp(-pow(d_er / 0.022, 2.0))) * fw
				pos.z += pit * 0.016
				# Sunken cadaver cheeks
				var d_cl := Vector2(pos.x + 0.050, (pos.y + 0.032) * 1.1).length()
				var d_cr := Vector2(pos.x - 0.050, (pos.y + 0.032) * 1.1).length()
				var cheek := maxf(exp(-pow(d_cl / 0.026, 2.0)), exp(-pow(d_cr / 0.026, 2.0))) * fw
				pos.z += cheek * 0.012
				# Subtle brow ridge
				var brow := exp(-pow((pos.y - 0.054) * 40.0, 2.0)) * fw * (1.0 - clampf(absf(pos.x) / 0.070, 0.0, 1.0))
				pos.z -= brow * 0.007
			row.append(pos)
			uv_row.append(Vector2(u, v))
		grid.append(row)
		uvs.append(uv_row)
	var ref_c := Vector3(0.0, 0.0, -0.008)
	for ri in range(rings):
		var r0: Array[Vector3] = grid[ri]
		var r1: Array[Vector3] = grid[ri + 1]
		var uv0: Array[Vector2] = uvs[ri]
		var uv1: Array[Vector2] = uvs[ri + 1]
		for si in range(segs):
			_add_tri_outward(st, r0[si], r0[si + 1], r1[si + 1], uv0[si], uv0[si + 1], uv1[si + 1], ref_c)
			_add_tri_outward(st, r0[si], r1[si + 1], r1[si], uv0[si], uv1[si + 1], uv1[si], ref_c)
	st.generate_normals()
	return st.commit()
