class_name SafeKeypadUI
extends CanvasLayer

## Self-contained UI overlay for the 4-digit Under-Stair Safe Keypad
## and the Secret Cellar Lore Note modal. Works seamlessly on PC & Mobile.

var _owner_player: CharacterBody3D = null
var _active_safe: Node = null
var _entered_code: String = ""
var _mode: String = ""  # "", "keypad", "lore"

var _backdrop: ColorRect = null
var _keypad_panel: PanelContainer = null
var _readout_label: Label = null
var _lore_panel: PanelContainer = null
var _lore_title: Label = null
var _lore_body: Label = null


func setup(p_player: CharacterBody3D) -> void:
	_owner_player = p_player
	layer = 45
	visible = false
	_build_ui()


func is_open() -> bool:
	return not _mode.is_empty()


func open_keypad(safe_node: Node) -> void:
	_active_safe = safe_node
	_entered_code = ""
	_mode = "keypad"
	visible = true
	_keypad_panel.visible = true
	_lore_panel.visible = false
	_refresh_readout(Color(0.84, 0.96, 0.72))
	if _owner_player:
		_owner_player.set("is_ui_overlay_open", true)
		_owner_player.set("velocity", Vector3.ZERO)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func open_lore_note(title: String, body: String) -> void:
	_active_safe = null
	_mode = "lore"
	visible = true
	_keypad_panel.visible = false
	_lore_panel.visible = true
	_lore_title.text = title
	_lore_body.text = body
	if _owner_player:
		_owner_player.set("is_ui_overlay_open", true)
		_owner_player.set("velocity", Vector3.ZERO)
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_overlay() -> void:
	_mode = ""
	_active_safe = null
	_entered_code = ""
	visible = false
	_keypad_panel.visible = false
	_lore_panel.visible = false
	if _owner_player:
		_owner_player.set("is_ui_overlay_open", false)
		var is_mob := false
		if _owner_player.has_method("_is_mobile_profile"):
			is_mob = bool(_owner_player.call("_is_mobile_profile"))
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if is_mob else Input.MOUSE_MODE_CAPTURED)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _mode.is_empty():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			close_overlay()
			get_viewport().set_input_as_handled()
			return
		if _mode == "lore":
			if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]:
				close_overlay()
				get_viewport().set_input_as_handled()
			return
		if _mode == "keypad":
			if event.keycode >= KEY_0 and event.keycode <= KEY_9:
				_press_digit(str(event.keycode - KEY_0))
				get_viewport().set_input_as_handled()
			elif event.keycode >= KEY_KP_0 and event.keycode <= KEY_KP_9:
				_press_digit(str(event.keycode - KEY_KP_0))
				get_viewport().set_input_as_handled()
			elif event.keycode == KEY_BACKSPACE:
				_press_backspace()
				get_viewport().set_input_as_handled()
			elif event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
				_press_submit()
				get_viewport().set_input_as_handled()


func _press_digit(d: String) -> void:
	if _entered_code.length() >= 4:
		return
	_entered_code += d
	_refresh_readout(Color(0.84, 0.96, 0.72))


func _press_backspace() -> void:
	if _entered_code.is_empty():
		return
	_entered_code = _entered_code.substr(0, _entered_code.length() - 1)
	_refresh_readout(Color(0.84, 0.96, 0.72))


func _press_clear() -> void:
	_entered_code = ""
	_refresh_readout(Color(0.84, 0.96, 0.72))


func _press_submit() -> void:
	if _active_safe == null or not is_instance_valid(_active_safe):
		close_overlay()
		return
	if _entered_code.length() < 4:
		_refresh_readout(Color(0.98, 0.74, 0.25))
		return
	var ok := bool(_active_safe.call("submit_code", _entered_code, _owner_player))
	if ok:
		_refresh_readout(Color(0.28, 0.96, 0.42))
		get_tree().create_timer(0.42).timeout.connect(func() -> void:
			if is_instance_valid(self) and _mode == "keypad":
				close_overlay()
		)
	else:
		_entered_code = ""
		_refresh_readout(Color(0.98, 0.26, 0.22), "ERR!")
		get_tree().create_timer(0.65).timeout.connect(func() -> void:
			if is_instance_valid(self) and _mode == "keypad" and _entered_code.is_empty():
				_refresh_readout(Color(0.84, 0.96, 0.72))
		)


func _refresh_readout(col: Color, override_text: String = "") -> void:
	if _readout_label == null:
		return
	if not override_text.is_empty():
		_readout_label.text = override_text
	else:
		var parts: Array[String] = []
		for i in range(4):
			parts.append(_entered_code.substr(i, 1) if i < _entered_code.length() else "_")
		_readout_label.text = "  ".join(parts)
	_readout_label.add_theme_color_override("font_color", col)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.02, 0.03, 0.65)
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	# --- 1. Safe Keypad Panel ---
	_keypad_panel = PanelContainer.new()
	_keypad_panel.visible = false
	var kp_style := StyleBoxFlat.new()
	kp_style.bg_color = Color(0.11, 0.12, 0.14, 0.96)
	kp_style.border_color = Color(0.38, 0.40, 0.44, 0.9)
	kp_style.set_border_width_all(2)
	kp_style.set_corner_radius_all(8)
	kp_style.set_content_margin_all(18)
	_keypad_panel.add_theme_stylebox_override("panel", kp_style)
	center.add_child(_keypad_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_keypad_panel.add_child(vb)

	var title := Label.new()
	title.text = "WALL SAFE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.88, 0.86, 0.80))
	vb.add_child(title)

	var readout_box := PanelContainer.new()
	var rb_style := StyleBoxFlat.new()
	rb_style.bg_color = Color(0.04, 0.06, 0.05, 1.0)
	rb_style.border_color = Color(0.28, 0.34, 0.30, 0.9)
	rb_style.set_border_width_all(2)
	rb_style.set_corner_radius_all(4)
	rb_style.set_content_margin_all(10)
	readout_box.add_theme_stylebox_override("panel", rb_style)
	vb.add_child(readout_box)

	_readout_label = Label.new()
	_readout_label.text = "_  _  _  _"
	_readout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_readout_label.add_theme_font_size_override("font_size", 28)
	_readout_label.add_theme_color_override("font_color", Color(0.84, 0.96, 0.72))
	readout_box.add_child(_readout_label)

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(grid)

	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "CLR", "0", "OK"]
	for k in keys:
		var btn := Button.new()
		btn.text = k
		btn.custom_minimum_size = Vector2(72, 56)
		btn.add_theme_font_size_override("font_size", 20)
		if k == "CLR":
			btn.pressed.connect(_press_clear)
		elif k == "OK":
			btn.pressed.connect(_press_submit)
		else:
			var digit: String = str(k)
			btn.pressed.connect(func() -> void: _press_digit(digit))
		grid.add_child(btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(232, 44)
	close_btn.pressed.connect(close_overlay)
	vb.add_child(close_btn)

	# --- 2. Lore Note Panel ---
	_lore_panel = PanelContainer.new()
	_lore_panel.visible = false
	var ln_style := StyleBoxFlat.new()
	ln_style.bg_color = Color(0.18, 0.14, 0.10, 0.96)
	ln_style.border_color = Color(0.62, 0.50, 0.30, 0.92)
	ln_style.set_border_width_all(2)
	ln_style.set_corner_radius_all(6)
	ln_style.set_content_margin_all(22)
	_lore_panel.add_theme_stylebox_override("panel", ln_style)
	center.add_child(_lore_panel)

	var lvb := VBoxContainer.new()
	lvb.custom_minimum_size = Vector2(360, 0)
	lvb.add_theme_constant_override("separation", 14)
	_lore_panel.add_child(lvb)

	_lore_title = Label.new()
	_lore_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lore_title.add_theme_font_size_override("font_size", 20)
	_lore_title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.62))
	lvb.add_child(_lore_title)

	_lore_body = Label.new()
	_lore_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lore_body.custom_minimum_size = Vector2(360, 0)
	_lore_body.add_theme_font_size_override("font_size", 15)
	_lore_body.add_theme_color_override("font_color", Color(0.90, 0.85, 0.74))
	lvb.add_child(_lore_body)

	var lore_close := Button.new()
	lore_close.text = "Close"
	lore_close.custom_minimum_size = Vector2(180, 44)
	lore_close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lore_close.pressed.connect(close_overlay)
	lvb.add_child(lore_close)
