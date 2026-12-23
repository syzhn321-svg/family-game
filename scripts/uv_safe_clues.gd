class_name UvSafeClues
extends Node3D

## Manages the 4 UV-only code clues scattered across indoor walls and floors.
## Clues are 100% invisible without an active UV Blacklight beam or UV Overcharge Pulse
## and respect wall occlusion so they never glow through walls.

const CLUE_SPOTS: Array[Dictionary] = [
	# --- Existing 16 verified indoor wall spots ---
	{"pos": Vector3(12.50, 6.42, -2.81), "rot_y": 0.0,    "room": "Attic North"},
	{"pos": Vector3(20.80, 6.42, -2.81), "rot_y": 0.0,    "room": "Attic East North"},
	{"pos": Vector3(13.00, 6.42, 17.81), "rot_y": 180.0,  "room": "Attic South"},
	{"pos": Vector3(22.80, 6.42, 17.81), "rot_y": 180.0,  "room": "Attic East South"},
	{"pos": Vector3(1.19,  6.42, 2.60),  "rot_y": 90.0,   "room": "Attic West"},
	{"pos": Vector3(32.81, 6.42, 8.40),  "rot_y": -90.0,  "room": "Attic East"},
	{"pos": Vector3(24.40, 1.56, 9.39),  "rot_y": 180.0,  "room": "Dining South Wall"},
	{"pos": Vector3(30.30, 1.56, 9.39),  "rot_y": 180.0,  "room": "Dining East Corner"},
	{"pos": Vector3(16.31, 1.52, 6.20),  "rot_y": -90.0,  "room": "Living Room East"},
	{"pos": Vector3(17.02, 1.52, 8.20),  "rot_y": 90.0,   "room": "Dining West Wall"},
	{"pos": Vector3(11.40, 1.55, 8.33),  "rot_y": 180.0,  "room": "Hallway North Wall"},
	{"pos": Vector3(28.40, 1.52, 15.22), "rot_y": 180.0,  "room": "Back Corridor South"},
	{"pos": Vector3(26.20, 1.55, -4.00), "rot_y": -90.0,  "room": "Guest Parlor West"},
	{"pos": Vector3(38.91, 1.55, 0.40),  "rot_y": -90.0,  "room": "Dining East Wall"},
	{"pos": Vector3(11.40, 1.55, 9.12),  "rot_y": 0.0,    "room": "Cellar Stair Hall"},
	{"pos": Vector3(2.22, -1.72, 15.20), "rot_y": 90.0,   "room": "Basement Cellar"},
	# --- 6 additional indoor wall spots across bedrooms & kitchen ---
	{"pos": Vector3(1.50,  1.55, 5.27),  "rot_y": 0.0,    "room": "Bedroom 3 North"},
	{"pos": Vector3(-6.77, 1.55, 7.00),  "rot_y": 90.0,   "room": "Bedroom 3 West"},
	{"pos": Vector3(0.50,  1.55, 22.66), "rot_y": 180.0,  "room": "Suite 5 South"},
	{"pos": Vector3(11.50, 1.55, 15.59), "rot_y": 0.0,    "room": "Bedroom 12 North"},
	{"pos": Vector3(26.50, 1.55, 15.59), "rot_y": 0.0,    "room": "Bedroom 15 North"},
	{"pos": Vector3(33.50, 1.55, 22.66), "rot_y": 180.0,  "room": "Kitchen 16 South"},
	# --- 10 flat indoor floor spots across rooms & attic ---
	{"pos": Vector3(-1.20, 0.035, -3.50), "rot_y": 0.0,   "surface": "floor", "room": "Master Bedroom Floor"},
	{"pos": Vector3(1.20,  0.035, 7.20),  "rot_y": 90.0,  "surface": "floor", "room": "Bedroom 3 Floor"},
	{"pos": Vector3(0.60,  0.035, 18.80), "rot_y": 180.0, "surface": "floor", "room": "Suite 5 Floor"},
	{"pos": Vector3(9.20,  0.035, 2.80),  "rot_y": -90.0, "surface": "floor", "room": "Living Room Floor"},
	{"pos": Vector3(23.00, 0.035, -7.20), "rot_y": 90.0,  "surface": "floor", "room": "Guest Parlor Floor"},
	{"pos": Vector3(29.80, 0.035, 2.80),  "rot_y": 0.0,   "surface": "floor", "room": "Dining Room Floor"},
	{"pos": Vector3(11.80, 0.035, 19.20), "rot_y": 180.0, "surface": "floor", "room": "Bedroom 12 Floor"},
	{"pos": Vector3(24.20, 0.035, 19.20), "rot_y": 90.0,  "surface": "floor", "room": "Bedroom 15 Floor"},
	{"pos": Vector3(33.80, 0.035, 17.80), "rot_y": -90.0, "surface": "floor", "room": "Kitchen 16 Floor"},
	{"pos": Vector3(13.20, 5.045, 3.80),  "rot_y": 0.0,   "surface": "floor", "room": "Attic Center Floor"},
]

const UPDATE_INTERVAL: float = 0.08

var _clue_nodes: Array[MeshInstance3D] = []
var _clue_mats: Array[StandardMaterial3D] = []
var _clue_alphas: PackedFloat32Array = PackedFloat32Array()
var _update_accum: float = 0.0
var _active_code: String = ""
var _active_indices: Array[int] = []


func _ready() -> void:
	name = "UvSafeClues"


func apply_puzzle(code: String, spot_indices: Array) -> void:
	if code.length() != 4 or spot_indices.size() < 4:
		return
	_active_code = code
	_active_indices.clear()

	for n in _clue_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_clue_nodes.clear()
	_clue_mats.clear()
	_clue_alphas.resize(4)

	for i in range(4):
		var raw_idx: int = int(spot_indices[i])
		var idx: int = clampi(raw_idx, 0, CLUE_SPOTS.size() - 1)
		_active_indices.append(idx)
		var spot: Dictionary = CLUE_SPOTS[idx]
		var digit_char: String = code.substr(i, 1)

		var tex := _render_clue_texture(i + 1, digit_char)
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = tex
		mat.albedo_color = Color(0.68, 0.90, 1.0, 0.0)
		mat.cull_mode = BaseMaterial3D.CULL_BACK
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

		var mi := MeshInstance3D.new()
		mi.name = "UvClue_%d" % (i + 1)
		var is_floor := str(spot.get("surface", "wall")) == "floor"
		var qm := QuadMesh.new()
		qm.size = Vector2(0.52, 0.34) if is_floor else Vector2(0.46, 0.30)
		mi.mesh = qm
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = spot["pos"] as Vector3
		mi.rotation_degrees = Vector3(-90.0, float(spot["rot_y"]), 0.0) if is_floor else Vector3(0.0, float(spot["rot_y"]), 0.0)
		mi.visible = false
		add_child(mi)

		_clue_nodes.append(mi)
		_clue_mats.append(mat)
		_clue_alphas[i] = 0.0


func get_clue_nodes() -> Array[MeshInstance3D]:
	return _clue_nodes


func get_active_code() -> String:
	return _active_code


func _process(delta: float) -> void:
	if _clue_nodes.is_empty():
		return
	_update_accum += delta
	if _update_accum < UPDATE_INTERVAL:
		return
	var step_dt := _update_accum
	_update_accum = 0.0
	update_visibility_now(step_dt)


func update_visibility_now(step_dt: float = 0.25) -> void:
	var players := get_tree().get_nodes_in_group("players") if is_inside_tree() else []
	var space := get_world_3d().direct_space_state if (is_inside_tree() and get_world_3d()) else null

	for i in range(_clue_nodes.size()):
		var mi := _clue_nodes[i]
		if not is_instance_valid(mi):
			continue
		var mat := _clue_mats[i]
		var target_alpha := 0.0
		var clue_pos := mi.global_position
		var clue_nrm := mi.global_basis.z.normalized()

		for pl in players:
			if not (pl is Node3D) or not is_instance_valid(pl):
				continue
			if pl.get("life_state") != null and int(pl.get("life_state")) != 0:
				continue
			if not pl.has_method("get_uv_reveal_strength_at"):
				continue
			var s: float = float(pl.call("get_uv_reveal_strength_at", clue_pos))
			if s <= 0.02:
				continue
			var fl_node := pl.get("flashlight") as Node3D
			var src_pos: Vector3 = fl_node.global_position if (fl_node and is_instance_valid(fl_node)) else (pl as Node3D).global_position + Vector3(0.0, 1.5, 0.0)
			# Only illuminate from the front side of the wall
			if clue_nrm.dot((src_pos - clue_pos).normalized()) <= 0.05:
				continue
			if space:
				var q := PhysicsRayQueryParameters3D.create(src_pos, clue_pos + clue_nrm * 0.04, 1)
				if pl is CollisionObject3D:
					q.exclude = [(pl as CollisionObject3D).get_rid()]
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					var hpos: Vector3 = hit.get("position", clue_pos)
					if hpos.distance_to(clue_pos) > 0.25:
						continue
			target_alpha = maxf(target_alpha, clampf(s * 1.15, 0.0, 1.0))

		var cur_a: float = _clue_alphas[i]
		var speed: float = 9.0 if target_alpha > cur_a else 4.5
		cur_a = lerpf(cur_a, target_alpha, clampf(step_dt * speed, 0.0, 1.0))
		_clue_alphas[i] = cur_a
		mat.albedo_color.a = cur_a
		mi.visible = cur_a > 0.02


func _render_clue_texture(order_num: int, digit_char: String) -> ImageTexture:
	var w := 128
	var h := 84
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	var bright := Color(0.76, 0.96, 1.0, 1.0)
	var mid := Color(0.56, 0.36, 1.0, 0.85)

	# Draw "#<order>:" on the left side
	_draw_hash(img, 10, 26, 20, 32, mid)
	_draw_digit_7seg(img, str(order_num), 36, 24, 18, 36, 3, mid)
	_fill_rect(img, 61, 34, 4, 5, mid)
	_fill_rect(img, 61, 47, 4, 5, mid)

	# Draw big glowing secret digit on the right side
	_draw_digit_7seg(img, digit_char, 76, 14, 34, 56, 6, bright)

	# Subtle hand-drawn underline beneath the secret digit
	_fill_rect(img, 74, 74, 38, 3, mid)

	# Soft bloom pass for eerie UV fluorescence
	var out := img.duplicate() as Image
	for y in range(2, h - 2):
		for x in range(2, w - 2):
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				continue
			var glow := 0.0
			for oy in [-2, -1, 0, 1, 2]:
				for ox in [-2, -1, 0, 1, 2]:
					if ox == 0 and oy == 0:
						continue
					var nc := img.get_pixel(x + ox, y + oy)
					if nc.a > 0.1:
						glow += nc.a * (1.0 / (1.0 + float(ox * ox + oy * oy)))
			if glow > 0.06:
				out.set_pixel(x, y, Color(0.50, 0.32, 1.0, clampf(glow * 0.24, 0.0, 0.55)))

	return ImageTexture.create_from_image(out)


func _draw_hash(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	_fill_rect(img, x0 + int(w * 0.25), y0, 3, h, col)
	_fill_rect(img, x0 + int(w * 0.68), y0, 3, h, col)
	_fill_rect(img, x0, y0 + int(h * 0.28), w, 3, col)
	_fill_rect(img, x0, y0 + int(h * 0.64), w, 3, col)


func _draw_digit_7seg(img: Image, ch: String, x0: int, y0: int, w: int, h: int, t: int, col: Color) -> void:
	const SEG_MAP := {
		"0": [1, 1, 1, 1, 1, 1, 0],
		"1": [0, 1, 1, 0, 0, 0, 0],
		"2": [1, 1, 0, 1, 1, 0, 1],
		"3": [1, 1, 1, 1, 0, 0, 1],
		"4": [0, 1, 1, 0, 0, 1, 1],
		"5": [1, 0, 1, 1, 0, 1, 1],
		"6": [1, 0, 1, 1, 1, 1, 1],
		"7": [1, 1, 1, 0, 0, 0, 0],
		"8": [1, 1, 1, 1, 1, 1, 1],
		"9": [1, 1, 1, 1, 0, 1, 1],
	}
	var segs: Array = SEG_MAP.get(ch, SEG_MAP["0"])
	var hh := int(h * 0.5)
	if segs[0]: _fill_rect(img, x0 + 1, y0, w - 2, t, col)                # top
	if segs[1]: _fill_rect(img, x0 + w - t, y0 + 1, t, hh - 1, col)       # upper-right
	if segs[2]: _fill_rect(img, x0 + w - t, y0 + hh, t, h - hh - 1, col)  # lower-right
	if segs[3]: _fill_rect(img, x0 + 1, y0 + h - t, w - 2, t, col)        # bottom
	if segs[4]: _fill_rect(img, x0, y0 + hh, t, h - hh - 1, col)          # lower-left
	if segs[5]: _fill_rect(img, x0, y0 + 1, t, hh - 1, col)               # upper-left
	if segs[6]: _fill_rect(img, x0 + 1, y0 + hh - int(t * 0.5), w - 2, t, col) # mid


func _fill_rect(img: Image, x0: int, y0: int, w: int, h: int, col: Color) -> void:
	var iw := img.get_width()
	var ih := img.get_height()
	for y in range(maxi(0, y0), mini(ih, y0 + h)):
		for x in range(maxi(0, x0), mini(iw, x0 + w)):
			img.set_pixel(x, y, col)
