class_name SketchyBatteryIcon
extends Control

## Single white hand-sketched battery icon displaying remaining charge fill and percentage inside.

var battery_pct: float = 100.0
var is_active: bool = false
var is_cranking: bool = false

var _pct_label: Label = null
var _last_drawn_pct: int = -1
var _last_drawn_active: bool = false
var _last_drawn_cranking: bool = false
var _pulse_phase: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_pct_label = Label.new()
	_pct_label.name = "PctLabel"
	_pct_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pct_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pct_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pct_label.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))
	_pct_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.96))
	_pct_label.add_theme_constant_override("outline_size", 4)
	_pct_label.text = "100%"
	add_child(_pct_label)

	resized.connect(_layout_label)
	_layout_label()


func _layout_label() -> void:
	if not _pct_label:
		return
	_pct_label.position = Vector2(0.0, 0.0)
	_pct_label.size = Vector2(size.x * 0.88, size.y)
	var font_sz: int = clampi(int(roundf(size.y * 0.42)), 13, 28)
	_pct_label.add_theme_font_size_override("font_size", font_sz)


func set_battery_state(pct: float, active: bool, cranking: bool) -> void:
	var clamped_pct: float = clampf(pct, 0.0, 100.0)
	var rounded_pct: int = int(roundf(clamped_pct))
	battery_pct = clamped_pct
	is_active = active
	is_cranking = cranking

	if _pct_label:
		_pct_label.text = "%d%%" % rounded_pct

	if rounded_pct != _last_drawn_pct or active != _last_drawn_active or cranking != _last_drawn_cranking:
		_last_drawn_pct = rounded_pct
		_last_drawn_active = active
		_last_drawn_cranking = cranking
		queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if battery_pct <= 20.0 or is_cranking:
		_pulse_phase += delta * (7.0 if is_cranking else 4.5)
		queue_redraw()


func _draw_sketch_line(a: Vector2, b: Vector2, col: Color, width: float, seed_id: int) -> void:
	var segs: int = 5
	var dir := b - a
	var length := dir.length()
	if length < 0.5:
		return
	var perp := Vector2(-dir.y, dir.x) / length

	var pts1 := PackedVector2Array()
	var pts2 := PackedVector2Array()
	for i in range(segs + 1):
		var t: float = float(i) / float(segs)
		var base_pt := a.lerp(b, t)
		var end_fade: float = 0.0 if (i == 0 or i == segs) else 1.0
		var j1: float = sin(float(seed_id * 17 + i * 29)) * 0.9 * end_fade
		var j2: float = cos(float(seed_id * 31 + i * 19)) * 0.9 * end_fade
		pts1.append(base_pt + perp * j1)
		pts2.append(base_pt + perp * (j2 + 0.8))

	draw_polyline(pts1, col, width, true)
	draw_polyline(pts2, Color(col.r, col.g, col.b, col.a * 0.42), maxf(1.0, width * 0.55), true)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w < 10.0 or h < 10.0:
		return

	var x0: float = w * 0.04
	var y0: float = h * 0.12
	var x1: float = w * 0.87
	var y1: float = h * 0.88

	var nx0: float = x1
	var nx1: float = w * 0.96
	var ny0: float = h * 0.31
	var ny1: float = h * 0.69

	var is_low: bool = battery_pct <= 20.0
	var pulse: float = 0.5 + 0.5 * sin(_pulse_phase)

	# Dark backing inside battery body and terminal nub for contrast over any 3D surface
	var bg_col := Color(0.02, 0.02, 0.02, 0.56)
	draw_rect(Rect2(x0, y0, x1 - x0, y1 - y0), bg_col, true)
	draw_rect(Rect2(nx0, ny0, nx1 - nx0, ny1 - ny0), bg_col, true)

	# Remaining battery fill + sketchy diagonal hatch inside body
	var pad: float = maxf(3.0, h * 0.09)
	var inner_x: float = x0 + pad
	var inner_y: float = y0 + pad
	var inner_w: float = maxf(0.0, (x1 - pad) - inner_x)
	var inner_h: float = maxf(0.0, (y1 - pad) - inner_y)
	var fill_ratio: float = clampf(battery_pct / 100.0, 0.0, 1.0)
	var fill_w: float = inner_w * fill_ratio

	if fill_w > 1.0 and inner_h > 1.0:
		var fill_alpha: float = 0.38 if is_active else 0.24
		if is_cranking:
			fill_alpha = lerpf(0.32, 0.48, pulse)
		elif is_low:
			fill_alpha = lerpf(0.18, 0.42, pulse)
		var fill_rect := Rect2(inner_x, inner_y, fill_w, inner_h)
		draw_rect(fill_rect, Color(1.0, 1.0, 1.0, fill_alpha), true)

		# Hand-sketched diagonal hatch strokes clipped strictly to the remaining fill width
		var hatch_alpha: float = 0.24 if is_active else 0.14
		var hatch_col := Color(1.0, 1.0, 1.0, hatch_alpha)
		var step_x: float = maxf(5.5, h * 0.14)
		var hx: float = -inner_h
		while hx < fill_w:
			var p_bot := Vector2(hx, inner_h)
			var p_top := Vector2(hx + inner_h * 0.68, 0.0)
			if p_bot.x < 0.0:
				var t0: float = -p_bot.x / maxf(0.001, p_top.x - p_bot.x)
				p_bot = p_bot.lerp(p_top, clampf(t0, 0.0, 1.0))
			if p_top.x > fill_w:
				var t1: float = (fill_w - p_bot.x) / maxf(0.001, p_top.x - p_bot.x)
				p_top = p_bot.lerp(p_top, clampf(t1, 0.0, 1.0))
			if p_top.x >= 0.0 and p_bot.x <= fill_w and p_bot.distance_to(p_top) > 1.5:
				draw_line(
					Vector2(inner_x + p_bot.x, inner_y + p_bot.y),
					Vector2(inner_x + p_top.x, inner_y + p_top.y),
					hatch_col,
					1.2,
					true
				)
			hx += step_x

		# Crisp sketchy level edge at current charge front
		if fill_ratio < 0.99:
			var front_x: float = inner_x + fill_w
			_draw_sketch_line(
				Vector2(front_x, inner_y),
				Vector2(front_x, inner_y + inner_h),
				Color(1.0, 1.0, 1.0, 0.72 if is_active else 0.50),
				maxf(1.3, h * 0.032),
				9
			)

	# Outer white sketchy ink outline
	var stroke_w: float = maxf(2.0, h * 0.048)
	var line_col: Color
	if is_low:
		var pulse_a: float = lerpf(0.45, 1.0, pulse)
		line_col = Color(0.98, 0.98, 0.98, pulse_a)
	elif is_active:
		line_col = Color(0.98, 0.98, 0.98, 0.96)
	else:
		line_col = Color(0.92, 0.92, 0.92, 0.78)

	# 4 sides of battery body
	_draw_sketch_line(Vector2(x0, y0), Vector2(x1, y0), line_col, stroke_w, 1)
	_draw_sketch_line(Vector2(x1, y0), Vector2(x1, y1), line_col, stroke_w, 2)
	_draw_sketch_line(Vector2(x1, y1), Vector2(x0, y1), line_col, stroke_w, 3)
	_draw_sketch_line(Vector2(x0, y1), Vector2(x0, y0), line_col, stroke_w, 4)

	# 3 outer sides of positive terminal nub + 2 short sketchy hatch ticks inside nub
	_draw_sketch_line(Vector2(nx0, ny0), Vector2(nx1, ny0), line_col, stroke_w, 5)
	_draw_sketch_line(Vector2(nx1, ny0), Vector2(nx1, ny1), line_col, stroke_w, 6)
	_draw_sketch_line(Vector2(nx1, ny1), Vector2(nx0, ny1), line_col, stroke_w, 7)

	var nub_mid_x := (nx0 + nx1) * 0.5
	var nub_hatch_col := Color(line_col.r, line_col.g, line_col.b, line_col.a * 0.55)
	draw_line(Vector2(nub_mid_x - 1.5, ny0 + 3.0), Vector2(nub_mid_x + 1.5, ny0 + (ny1 - ny0) * 0.45), nub_hatch_col, 1.2, true)
	draw_line(Vector2(nub_mid_x - 1.5, ny0 + (ny1 - ny0) * 0.52), Vector2(nub_mid_x + 1.5, ny1 - 3.0), nub_hatch_col, 1.2, true)

	if _pct_label:
		var lbl_a: float = lerpf(0.55, 1.0, pulse) if is_low else (1.0 if is_active else 0.86)
		_pct_label.modulate = Color(1.0, 1.0, 1.0, lbl_a)
