class_name MobileControls
extends CanvasLayer

# --- Signals to Player ---
signal move_vector_changed(vec: Vector2)
signal look_dragged(relative: Vector2)
signal crouch_toggled(active: bool)
signal flashlight_pressed()
signal crank_pressed()
signal crank_held(active: bool)
signal interact_pressed()
signal interact_held(active: bool)
signal drop_pressed()
signal use_item_pressed()

# --- Config & Textures ---
@export var max_joystick_radius: float = 80.0
@export var deadzone: float = 0.08

const ICON_CREEP_STAND := preload("res://assets/ui/creep_stand_icon.png")
const ICON_CROUCH := preload("res://assets/ui/crouch_icon.png")
const PATH_FLASHLIGHT_ICON := "res://assets/ui/flashlight_icon.png"
const FLASHLIGHT_PROFILES := preload("res://scripts/flashlight_profiles.gd")

# --- UI Nodes ---
@onready var touch_root: Control = $TouchRoot
@onready var joystick_base: Panel = $TouchRoot/JoystickArea/Base
@onready var joystick_knob: Panel = $TouchRoot/JoystickArea/Base/Knob
@onready var joystick_area: Control = $TouchRoot/JoystickArea
@onready var look_area: Control = $TouchRoot/LookArea

@onready var crouch_button: Button = $TouchRoot/CrouchButton
@onready var settings_button: Button = $TouchRoot/SettingsButton
@onready var interact_button: Button = $TouchRoot/InteractButton
@onready var drop_button: Button = $TouchRoot/DropButton
var use_item_button: Button = null
@onready var flashlight_button: Button = $TouchRoot/FlashlightButton
@onready var crank_button: Button = $TouchRoot/CrankButton

# --- In-Game Options Modal ---
@onready var options_modal: Panel = $TouchRoot/OptionsModal
@onready var sens_vbox: VBoxContainer = $TouchRoot/OptionsModal/SensVBox
@onready var sens_slider: HSlider = $TouchRoot/OptionsModal/SensVBox/SensSlider
@onready var music_checkbox: CheckBox = $TouchRoot/OptionsModal/MusicVBox/MusicCheckBox
@onready var more_options_button: Button = $TouchRoot/OptionsModal/MoreOptionsButton
@onready var more_options_container: VBoxContainer = $TouchRoot/OptionsModal/MoreOptionsContainer
@onready var btn_size_smallest: Button = $TouchRoot/OptionsModal/MoreOptionsContainer/SizeHBox/BtnSmallest
@onready var btn_size_medium: Button = $TouchRoot/OptionsModal/MoreOptionsContainer/SizeHBox/BtnMedium
@onready var btn_size_large: Button = $TouchRoot/OptionsModal/MoreOptionsContainer/SizeHBox/BtnLarge
@onready var main_menu_button: Button = $TouchRoot/OptionsModal/MainMenuButton

var _disconnect_confirm_backdrop: ColorRect = null
var _disconnect_confirm_panel: Panel = null
var _disconnect_confirm_title: Label = null
var _disconnect_confirm_msg: Label = null
var _disconnect_confirm_btn: Button = null
var _disconnect_cancel_btn: Button = null
var _is_returning_to_menu: bool = false

# --- State ---
var player_ref: Node = null

var joystick_active: bool = false
var joystick_touch_id: int = -1
var joystick_center_pos: Vector2 = Vector2.ZERO
var move_vector: Vector2 = Vector2.ZERO

var look_active: bool = false
var look_touch_id: int = -1
var last_look_pos: Vector2 = Vector2.ZERO

var crouch_enabled: bool = false
var is_more_options_expanded: bool = false
var current_touch_size: String = "Normal"
var is_touch_active: bool = false
const FLASHLIGHT_HOLD_THRESHOLD: float = 0.24
var _fl_down: bool = false
var _fl_hold_time: float = 0.0
var _fl_hold_triggered: bool = false
var _fl_suppress_next_pressed: bool = false
var _fl_last_is_on: bool = false
var _fl_touch_id: int = -1

var _external_interact_visible: bool = false
var _external_drop_visible: bool = false
var _external_use_item_visible: bool = false


func _ready() -> void:
	_ensure_use_item_button()
	_check_platform_visibility()
	_reset_joystick_visuals()
	update_crouch_ui(false)
	
	# Load Touch Size Preset from persistent settings
	var net: Node = get_node_or_null("/root/NetworkManager")
	if net:
		if net.get("local_settings") != null:
			current_touch_size = str(net.local_settings.get("touch_size", "Normal"))
		if net.has_signal("ui_profile_changed") and not net.ui_profile_changed.is_connected(_on_ui_profile_changed):
			net.ui_profile_changed.connect(_on_ui_profile_changed)
	apply_touch_size_preset(current_touch_size)

	if crank_button:
		crank_button.button_down.connect(_on_crank_button_down)
		crank_button.button_up.connect(_on_crank_button_up)
	if interact_button:
		interact_button.button_down.connect(_on_interact_button_down)
		interact_button.button_up.connect(_on_interact_button_up)

	if flashlight_button:
		var fl_icon := _load_ui_icon(PATH_FLASHLIGHT_ICON)
		if fl_icon:
			flashlight_button.text = ""
			flashlight_button.icon = fl_icon
			flashlight_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			flashlight_button.expand_icon = true
		if not flashlight_button.button_down.is_connected(_on_flashlight_button_down):
			flashlight_button.button_down.connect(_on_flashlight_button_down)
		if not flashlight_button.button_up.is_connected(_on_flashlight_button_up):
			flashlight_button.button_up.connect(_on_flashlight_button_up)

	if main_menu_button:
		main_menu_button.text = "Main Menu"
	_apply_bw_hud_modal_theme()
	_apply_mobile_modal_typography()
	_update_size_buttons_ui(current_touch_size)
	_build_disconnect_confirm_modal()


func _on_ui_profile_changed(_is_mobile: bool) -> void:
	_check_platform_visibility()


func _check_platform_visibility() -> void:
	var net: Node = get_node_or_null("/root/NetworkManager")
	if net and net.has_method("is_mobile_ui"):
		is_touch_active = bool(net.is_mobile_ui())
	else:
		is_touch_active = OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")

	# MobileControls CanvasLayer must ALWAYS remain visible so OptionsModal can render on both PC and mobile!
	visible = true
	layer = 60

	var suppress_touch: bool = (player_ref != null) and (bool(player_ref.get("is_in_cutscene")) or bool(player_ref.get("is_lockpicking")))
	var is_hiding_now: bool = (player_ref != null) and player_ref.has_method("is_under_bed_hiding") and bool(player_ref.is_under_bed_hiding())
	var show_touch: bool = is_touch_active and not suppress_touch
	var show_unhidden_touch: bool = show_touch and not is_hiding_now

	# On-screen touch gameplay controls are only visible when touch controls are active
	if joystick_area:
		joystick_area.visible = show_unhidden_touch
	if look_area:
		look_area.visible = show_touch
	if crouch_button:
		crouch_button.visible = show_unhidden_touch
	if settings_button:
		settings_button.visible = show_touch
	if interact_button:
		interact_button.visible = show_touch and _external_interact_visible
	if drop_button:
		drop_button.visible = show_unhidden_touch and _external_drop_visible
	if use_item_button:
		use_item_button.visible = show_unhidden_touch and _external_use_item_visible
	_layout_item_action_buttons()
	var has_light: bool = (player_ref != null and player_ref.get("has_flashlight") == true)
	var f_mode: String = str(player_ref.get("flashlight_mode")) if player_ref else ""
	var light_enabled: bool = (player_ref == null) or (player_ref.get("flashlight_enabled_by_host") != false)
	var slot_is_light: bool = (player_ref == null) or (int(player_ref.get("active_slot")) == 0)
	if flashlight_button:
		flashlight_button.visible = show_touch and has_light and light_enabled and (f_mode != "disabled")
	if crank_button:
		crank_button.visible = false

	# Touch Controls Size options are only visible on mobile touch devices
	if more_options_button:
		more_options_button.visible = is_touch_active


func setup(player: Node) -> void:
	player_ref = player
	_check_platform_visibility()
	if player_ref and is_instance_valid(player_ref) and player_ref.has_method("apply_hud_size_preset"):
		player_ref.apply_hud_size_preset(current_touch_size)


# --- Touch Size Presets ("Small", "Normal", "Large") ---

func apply_touch_size_preset(preset: String) -> void:
	if preset not in ["Small", "Normal", "Large"]:
		preset = "Normal"
	current_touch_size = preset
	var net: Node = get_node_or_null("/root/NetworkManager")
	if net and net.get("local_settings") != null:
		net.local_settings["touch_size"] = preset
		net.save_local_settings()
	
	match preset:
		"Small":
			_apply_size_small()
		"Large":
			_apply_size_large()
		_:
			_apply_size_normal()
	
	_update_size_buttons_ui(preset)
	if player_ref and is_instance_valid(player_ref) and player_ref.has_method("apply_hud_size_preset"):
		player_ref.apply_hud_size_preset(preset)


func _apply_size_small() -> void:
	max_joystick_radius = 100.0
	_set_joystick_size(210.0, 88.0, 105, 44, 52.0, 52.0)
	_set_control_rect(crouch_button, Vector2(116, 162), 38.0, 22.0, 154.0, 184.0)
	_set_control_rect(settings_button, Vector2(76, 76), 178.0, 38.0, 254.0, 114.0)
	_set_control_rect(interact_button, Vector2(120, 120), -184.0, -60.0, -64.0, 60.0)
	if interact_button:
		interact_button.anchor_top = 0.30
		interact_button.anchor_bottom = 0.30
	_set_flashlight_size(118.0, 16, 59, -210.0, -210.0, -92.0, -92.0)
	_set_crank_size(118.0, 59, -304.0, -270.0, -186.0, -152.0)
	_layout_item_action_buttons()


func _apply_size_normal() -> void:
	# Previously the "Large" preset; now the default "Normal" mobile size
	max_joystick_radius = 130.0
	_set_joystick_size(270.0, 112.0, 135, 56, 40.0, 40.0)
	_set_control_rect(crouch_button, Vector2(144, 202), 35.0, 20.0, 179.0, 222.0)
	_set_control_rect(settings_button, Vector2(92, 92), 205.0, 36.0, 297.0, 128.0)
	_set_control_rect(interact_button, Vector2(156, 156), -225.0, -78.0, -69.0, 78.0)
	if interact_button:
		interact_button.anchor_top = 0.30
		interact_button.anchor_bottom = 0.30
	_set_flashlight_size(148.0, 20, 74, -250.0, -250.0, -102.0, -102.0)
	_set_crank_size(148.0, 74, -360.0, -320.0, -212.0, -172.0)
	_layout_item_action_buttons()


func _apply_size_large() -> void:
	max_joystick_radius = 150.0
	_set_joystick_size(310.0, 128.0, 155, 64, 34.0, 34.0)
	_set_control_rect(crouch_button, Vector2(164, 230), 32.0, 18.0, 196.0, 248.0)
	_set_control_rect(settings_button, Vector2(104, 104), 225.0, 34.0, 329.0, 138.0)
	_set_control_rect(interact_button, Vector2(176, 176), -248.0, -88.0, -72.0, 88.0)
	if interact_button:
		interact_button.anchor_top = 0.30
		interact_button.anchor_bottom = 0.30
	_set_flashlight_size(168.0, 22, 84, -276.0, -276.0, -108.0, -108.0)
	_set_crank_size(168.0, 84, -396.0, -352.0, -228.0, -184.0)
	_layout_item_action_buttons()


func _ensure_use_item_button() -> void:
	if not touch_root or use_item_button != null:
		return
	var empty_sb := StyleBoxEmpty.new()
	use_item_button = Button.new()
	use_item_button.name = "UseItemButton"
	use_item_button.visible = false
	use_item_button.text = "USE"
	use_item_button.focus_mode = Control.FOCUS_NONE
	use_item_button.layout_mode = 1
	use_item_button.anchors_preset = Control.PRESET_BOTTOM_RIGHT
	use_item_button.anchor_left = 1.0
	use_item_button.anchor_right = 1.0
	use_item_button.anchor_top = 1.0
	use_item_button.anchor_bottom = 1.0
	use_item_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	use_item_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	use_item_button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.95))
	use_item_button.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.75))
	use_item_button.add_theme_constant_override("shadow_offset_y", 2)
	use_item_button.add_theme_stylebox_override("normal", empty_sb)
	use_item_button.add_theme_stylebox_override("pressed", empty_sb)
	use_item_button.add_theme_stylebox_override("hover", empty_sb)
	use_item_button.add_theme_stylebox_override("focus", empty_sb)
	use_item_button.pressed.connect(_on_use_item_button_pressed)
	touch_root.add_child(use_item_button)
	if drop_button and drop_button.get_parent() == touch_root:
		touch_root.move_child(use_item_button, drop_button.get_index() + 1)


func _layout_item_action_buttons() -> void:
	var btn_w := 176.0
	var btn_h := 60.0
	var gap_y := 184.0
	var font_sz := 34
	var use_rect := Rect2(-254.0, -344.0, 156.0, 64.0)
	match current_touch_size:
		"Small":
			btn_w = 150.0
			btn_h = 52.0
			gap_y = 160.0
			font_sz = 28
			use_rect = Rect2(-216.0, -288.0, 130.0, 52.0)
		"Large":
			btn_w = 196.0
			btn_h = 66.0
			gap_y = 206.0
			font_sz = 38
			use_rect = Rect2(-279.0, -370.0, 174.0, 68.0)

	var top_y := -(gap_y + btn_h)
	var bot_y := -gap_y
	if drop_button:
		_set_control_rect(drop_button, Vector2(btn_w, btn_h), -btn_w * 0.5, top_y, btn_w * 0.5, bot_y)
		drop_button.add_theme_font_size_override("font_size", font_sz)

	if use_item_button:
		_set_control_rect(
			use_item_button,
			use_rect.size,
			use_rect.position.x,
			use_rect.position.y,
			use_rect.position.x + use_rect.size.x,
			use_rect.position.y + use_rect.size.y
		)
		use_item_button.add_theme_font_size_override("font_size", font_sz)


func _load_ui_icon(res_path: String) -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	if ResourceLoader.exists(res_path):
		return ResourceLoader.load(res_path) as Texture2D
	return null


func _set_control_rect(ctrl: Control, min_sz: Vector2, l: float, t: float, r: float, b: float) -> void:
	if not ctrl:
		return
	ctrl.custom_minimum_size = min_sz
	ctrl.offset_left = l
	ctrl.offset_top = t
	ctrl.offset_right = r
	ctrl.offset_bottom = b


func _set_joystick_size(base_sz: float, knob_sz: float, base_radius: int, knob_radius: int, margin_x: float, margin_bottom: float) -> void:
	if joystick_base:
		joystick_base.custom_minimum_size = Vector2(base_sz, base_sz)
		joystick_base.layout_mode = 1
		joystick_base.anchors_preset = Control.PRESET_BOTTOM_LEFT
		joystick_base.anchor_left = 0.0
		joystick_base.anchor_top = 1.0
		joystick_base.anchor_right = 0.0
		joystick_base.anchor_bottom = 1.0
		joystick_base.offset_left = margin_x
		joystick_base.offset_right = margin_x + base_sz
		joystick_base.offset_bottom = -margin_bottom
		joystick_base.offset_top = -margin_bottom - base_sz
		var base_sb: StyleBoxFlat = joystick_base.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if base_sb:
			base_sb.set_corner_radius_all(base_radius)
			joystick_base.add_theme_stylebox_override("panel", base_sb)

	if joystick_knob:
		var half_k := knob_sz * 0.5
		joystick_knob.custom_minimum_size = Vector2(knob_sz, knob_sz)
		joystick_knob.layout_mode = 1
		joystick_knob.anchors_preset = Control.PRESET_CENTER
		joystick_knob.anchor_left = 0.5
		joystick_knob.anchor_top = 0.5
		joystick_knob.anchor_right = 0.5
		joystick_knob.anchor_bottom = 0.5
		joystick_knob.offset_left = -half_k
		joystick_knob.offset_top = -half_k
		joystick_knob.offset_right = half_k
		joystick_knob.offset_bottom = half_k
		var knob_sb: StyleBoxFlat = joystick_knob.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
		if knob_sb:
			knob_sb.set_corner_radius_all(knob_radius)
			joystick_knob.add_theme_stylebox_override("panel", knob_sb)
			joystick_knob.add_theme_stylebox_override("panel", knob_sb)


func _set_flashlight_size(sz: float, font_sz: int, radius: int, l: float, t: float, r: float, b: float) -> void:
	if not flashlight_button:
		return
	flashlight_button.custom_minimum_size = Vector2(sz, sz)
	flashlight_button.offset_left = l
	flashlight_button.offset_top = t
	flashlight_button.offset_right = r
	flashlight_button.offset_bottom = b
	flashlight_button.add_theme_font_size_override("font_size", font_sz)
	
	var sb: StyleBoxFlat = flashlight_button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	if sb:
		var pad := roundf(sz * 0.12)
		sb.content_margin_left = pad
		sb.content_margin_top = pad
		sb.content_margin_right = pad
		sb.content_margin_bottom = pad
		sb.set_corner_radius_all(radius)
		flashlight_button.add_theme_stylebox_override("normal", sb)
		flashlight_button.add_theme_stylebox_override("pressed", sb)
		flashlight_button.add_theme_stylebox_override("hover", sb)


func _set_crank_size(sz: float, radius: int, l: float, t: float, r: float, b: float) -> void:
	if not crank_button:
		return
	crank_button.custom_minimum_size = Vector2(sz, sz)
	crank_button.offset_left = l
	crank_button.offset_top = t
	crank_button.offset_right = r
	crank_button.offset_bottom = b
	var sb: StyleBoxFlat = crank_button.get_theme_stylebox("normal").duplicate() as StyleBoxFlat
	if sb:
		sb.set_corner_radius_all(radius)
		crank_button.add_theme_stylebox_override("normal", sb)
		crank_button.add_theme_stylebox_override("pressed", sb)
		crank_button.add_theme_stylebox_override("hover", sb)


func _make_bw_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	return sb


func _style_bw_button(btn: Button, primary_inverted: bool = false) -> void:
	if not btn:
		return
	var focus_empty := StyleBoxEmpty.new()
	if primary_inverted:
		var sb_n := _make_bw_btn_style(Color(0.94, 0.94, 0.94, 0.98), Color(1.0, 1.0, 1.0, 1.0))
		var sb_h := _make_bw_btn_style(Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 1.0))
		var sb_p := _make_bw_btn_style(Color(0.76, 0.76, 0.76, 1.0), Color(0.90, 0.90, 0.90, 1.0))
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("focus", focus_empty)
		btn.add_theme_color_override("font_color", Color(0.04, 0.04, 0.04, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.02, 0.02, 0.02, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.02, 0.02, 0.02, 1.0))
	else:
		var sb_n := _make_bw_btn_style(Color(0.04, 0.04, 0.04, 0.92), Color(0.88, 0.88, 0.88, 0.78))
		var sb_h := _make_bw_btn_style(Color(0.15, 0.15, 0.15, 0.96), Color(1.0, 1.0, 1.0, 0.95))
		var sb_p := _make_bw_btn_style(Color(0.94, 0.94, 0.94, 0.98), Color(1.0, 1.0, 1.0, 1.0))
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("focus", focus_empty)
		btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))


func _apply_bw_hud_modal_theme() -> void:
	if not options_modal:
		return
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.03, 0.03, 0.03, 0.94)
	panel_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	panel_sb.set_border_width_all(1)
	panel_sb.set_corner_radius_all(0)
	options_modal.add_theme_stylebox_override("panel", panel_sb)

	var underline := options_modal.get_node_or_null("Underline") as ColorRect
	if underline:
		underline.color = Color(1.0, 1.0, 1.0, 0.78)

	for btn in [
		main_menu_button,
		more_options_button,
		options_modal.get_node_or_null("ResumeButton") as Button
	]:
		_style_bw_button(btn, false)


func _update_size_buttons_ui(active_preset: String) -> void:
	var btns := {
		"Small": btn_size_smallest,
		"Normal": btn_size_medium,
		"Large": btn_size_large
	}
	for k in btns.keys():
		var b: Button = btns[k]
		if b:
			b.modulate = Color(1.0, 1.0, 1.0, 1.0)
			if k == active_preset:
				_style_bw_button(b, true)
			else:
				_style_bw_button(b, false)
				b.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.88))


# --- Input Handling & Drag / Look ---

func _input(event: InputEvent) -> void:
	if not visible:
		return

	if is_menu_open():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			if is_touch_active and flashlight_button and flashlight_button.is_visible_in_tree() and flashlight_button.get_global_rect().has_point(event.position) and _fl_touch_id == -1:
				_fl_touch_id = event.index
			_handle_touch_down(event.index, event.position)
		else:
			if event.index == _fl_touch_id:
				_fl_touch_id = -1
				if _fl_down:
					_on_flashlight_button_up()
			_handle_touch_up(event.index)

	elif event is InputEventScreenDrag:
		if event.index == _fl_touch_id:
			if _fl_down and (_fl_hold_triggered or _fl_hold_time >= 0.12):
				look_dragged.emit(event.relative)
			return
		_handle_touch_drag(event.index, event.position, event.relative)


func _handle_touch_down(id: int, pos: Vector2) -> void:
	if _is_touch_on_interactive_ui(pos):
		return

	var vp_size := get_viewport().get_visible_rect().size

	if pos.x < vp_size.x * 0.45:
		if not joystick_active:
			joystick_active = true
			joystick_touch_id = id
			joystick_center_pos = pos
			joystick_base.global_position = pos - (joystick_base.size * 0.5)
			joystick_base.visible = true
			_update_joystick(pos)
	else:
		if not look_active:
			look_active = true
			look_touch_id = id
			last_look_pos = pos


func _handle_touch_drag(id: int, pos: Vector2, rel: Vector2) -> void:
	if id == joystick_touch_id:
		_update_joystick(pos)
	elif id == look_touch_id:
		look_dragged.emit(rel)


func _handle_touch_up(id: int) -> void:
	if id == joystick_touch_id:
		joystick_active = false
		joystick_touch_id = -1
		move_vector = Vector2.ZERO
		move_vector_changed.emit(Vector2.ZERO)
		_reset_joystick_visuals()

	elif id == look_touch_id:
		look_active = false
		look_touch_id = -1


func _update_joystick(touch_pos: Vector2) -> void:
	var diff := touch_pos - joystick_center_pos
	var dist := diff.length()

	if dist > max_joystick_radius:
		diff = diff.normalized() * max_joystick_radius

	joystick_knob.position = (joystick_base.size * 0.5) + diff - (joystick_knob.size * 0.5)

	var norm_vec := diff / max_joystick_radius
	if norm_vec.length() < deadzone:
		norm_vec = Vector2.ZERO

	move_vector = Vector2(norm_vec.x, norm_vec.y)
	move_vector_changed.emit(move_vector)


func _reset_joystick_visuals() -> void:
	if joystick_knob and joystick_base:
		joystick_knob.position = (joystick_base.size * 0.5) - (joystick_knob.size * 0.5)
		joystick_base.visible = true


func _is_touch_on_interactive_ui(pos: Vector2) -> bool:
	var buttons: Array[Control] = [
		interact_button,
		drop_button,
		use_item_button,
		crouch_button,
		settings_button,
		flashlight_button,
		crank_button
	]
	for btn in buttons:
		if btn and btn.is_visible_in_tree() and btn.get_global_rect().has_point(pos):
			return true
	return false


# --- Context-Sensitive Granny USE & DROP Controls ---

func set_interact_visible(can_interact: bool, _unused: String = "") -> void:
	_external_interact_visible = can_interact
	var suppress_touch: bool = (player_ref != null) and (bool(player_ref.get("is_in_cutscene")) or bool(player_ref.get("is_lockpicking")))
	if interact_button:
		var now_vis := is_touch_active and not suppress_touch and can_interact
		interact_button.visible = now_vis
		if not now_vis:
			interact_held.emit(false)


func set_drop_visible(can_drop: bool) -> void:
	_external_drop_visible = can_drop
	var suppress_touch: bool = (player_ref != null) and (bool(player_ref.get("is_in_cutscene")) or bool(player_ref.get("is_lockpicking")))
	var is_hiding_now: bool = (player_ref != null) and player_ref.has_method("is_under_bed_hiding") and bool(player_ref.is_under_bed_hiding())
	if drop_button:
		drop_button.visible = is_touch_active and not suppress_touch and not is_hiding_now and can_drop
	_layout_item_action_buttons()


func set_use_item_visible(can_use: bool, label_txt: String = "USE") -> void:
	_external_use_item_visible = can_use
	var suppress_touch: bool = (player_ref != null) and (bool(player_ref.get("is_in_cutscene")) or bool(player_ref.get("is_lockpicking")))
	var is_hiding_now: bool = (player_ref != null) and player_ref.has_method("is_under_bed_hiding") and bool(player_ref.is_under_bed_hiding())
	if use_item_button:
		use_item_button.text = label_txt
		use_item_button.visible = is_touch_active and not suppress_touch and not is_hiding_now and can_use
	_layout_item_action_buttons()


# --- Crouch Toggle & Design Change ---

func _on_crouch_button_pressed() -> void:
	crouch_enabled = not crouch_enabled
	update_crouch_ui(crouch_enabled)
	crouch_toggled.emit(crouch_enabled)


func update_crouch_ui(active: bool) -> void:
	crouch_enabled = active
	if crouch_button:
		# Standing posture when standing, crouching posture when crouching
		crouch_button.icon = ICON_CROUCH if active else ICON_CREEP_STAND


# --- Settings / Options Modal Logic ---

func is_disconnect_confirm_open() -> bool:
	return _disconnect_confirm_backdrop != null and _disconnect_confirm_backdrop.visible


func is_menu_open() -> bool:
	return (options_modal != null and options_modal.visible) or is_disconnect_confirm_open()


func open_options_modal() -> void:
	if not options_modal:
		return
	visible = true
	layer = 60
	close_disconnect_confirm_modal()
	joystick_active = false
	joystick_touch_id = -1
	look_active = false
	look_touch_id = -1
	move_vector = Vector2.ZERO
	move_vector_changed.emit(Vector2.ZERO)
	_reset_joystick_visuals()
	if player_ref and is_instance_valid(player_ref) and player_ref.has_method("cancel_lantern_placement_preview"):
		player_ref.cancel_lantern_placement_preview()
	_cancel_flashlight_hold()
	options_modal.visible = true
	_apply_mobile_modal_typography()
	_set_more_options_expanded(false)
	if more_options_button:
		more_options_button.visible = is_touch_active
	if player_ref and player_ref.get("mouse_sens") != null and sens_slider:
		sens_slider.value = float(player_ref.get("mouse_sens"))
	if music_checkbox:
		var bus_idx := AudioServer.get_bus_index("Music")
		if bus_idx != -1:
			music_checkbox.button_pressed = not AudioServer.is_bus_mute(bus_idx)
		else:
			var m_idx := AudioServer.get_bus_index("Master")
			if m_idx != -1:
				music_checkbox.button_pressed = not AudioServer.is_bus_mute(m_idx)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_options_modal() -> void:
	close_disconnect_confirm_modal()
	if not options_modal:
		return
	options_modal.visible = false
	_check_platform_visibility()
	if not is_touch_active:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func toggle_options_modal() -> void:
	if is_disconnect_confirm_open():
		close_disconnect_confirm_modal()
		return
	if is_menu_open():
		close_options_modal()
	else:
		open_options_modal()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		toggle_options_modal()


func _on_settings_button_pressed() -> void:
	toggle_options_modal()


func _on_resume_button_pressed() -> void:
	close_options_modal()


func _build_disconnect_confirm_modal() -> void:
	if not touch_root or _disconnect_confirm_backdrop != null:
		return

	_disconnect_confirm_backdrop = ColorRect.new()
	_disconnect_confirm_backdrop.name = "DisconnectConfirmBackdrop"
	_disconnect_confirm_backdrop.process_mode = Node.PROCESS_MODE_ALWAYS
	_disconnect_confirm_backdrop.visible = false
	_disconnect_confirm_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_disconnect_confirm_backdrop.color = Color(0.0, 0.0, 0.0, 0.72)
	_disconnect_confirm_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	touch_root.add_child(_disconnect_confirm_backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	_disconnect_confirm_backdrop.add_child(center)

	_disconnect_confirm_panel = Panel.new()
	_disconnect_confirm_panel.name = "DisconnectConfirmModal"
	_disconnect_confirm_panel.custom_minimum_size = Vector2(440, 210)
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = Color(0.03, 0.03, 0.03, 0.96)
	panel_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	panel_sb.set_border_width_all(1)
	panel_sb.set_corner_radius_all(0)
	_disconnect_confirm_panel.add_theme_stylebox_override("panel", panel_sb)
	center.add_child(_disconnect_confirm_panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	_disconnect_confirm_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = "MAIN MENU"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	vbox.add_child(title)
	_disconnect_confirm_title = title

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(1.0, 1.0, 1.0, 0.75)
	vbox.add_child(divider)

	_disconnect_confirm_msg = Label.new()
	_disconnect_confirm_msg.text = "Return to the Main Menu and disconnect from the current game?"
	_disconnect_confirm_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_disconnect_confirm_msg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_disconnect_confirm_msg.add_theme_font_size_override("font_size", 15)
	_disconnect_confirm_msg.add_theme_color_override("font_color", Color(0.88, 0.88, 0.88, 0.94))
	vbox.add_child(_disconnect_confirm_msg)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18)
	vbox.add_child(btn_row)

	_disconnect_cancel_btn = Button.new()
	_disconnect_cancel_btn.name = "CancelDisconnectButton"
	_disconnect_cancel_btn.text = "Cancel"
	_disconnect_cancel_btn.custom_minimum_size = Vector2(150, 44)
	_disconnect_cancel_btn.focus_mode = Control.FOCUS_NONE
	_disconnect_cancel_btn.add_theme_font_size_override("font_size", 15)
	_style_bw_button(_disconnect_cancel_btn, false)
	_disconnect_cancel_btn.pressed.connect(_on_cancel_disconnect_pressed)
	btn_row.add_child(_disconnect_cancel_btn)

	_disconnect_confirm_btn = Button.new()
	_disconnect_confirm_btn.name = "ConfirmDisconnectButton"
	_disconnect_confirm_btn.text = "Main Menu"
	_disconnect_confirm_btn.custom_minimum_size = Vector2(150, 44)
	_disconnect_confirm_btn.focus_mode = Control.FOCUS_NONE
	_disconnect_confirm_btn.add_theme_font_size_override("font_size", 15)
	_style_bw_button(_disconnect_confirm_btn, true)
	_disconnect_confirm_btn.pressed.connect(_on_confirm_disconnect_pressed)
	btn_row.add_child(_disconnect_confirm_btn)


func open_disconnect_confirm_modal() -> void:
	if _is_returning_to_menu or _disconnect_confirm_backdrop == null:
		return
	var is_mp_host: bool = false
	var net: Node = get_node_or_null("/root/NetworkManager")
	if net and not bool(net.get("is_singleplayer")):
		if multiplayer and multiplayer.multiplayer_peer and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			if multiplayer.is_server() and multiplayer.get_peers().size() > 0:
				is_mp_host = true
	if _disconnect_confirm_msg:
		if is_mp_host:
			_disconnect_confirm_msg.text = "Return to the Main Menu and disconnect from the current game?\nAs host, this will end the session for all players."
		else:
			_disconnect_confirm_msg.text = "Return to the Main Menu and disconnect from the current game?"
	if _disconnect_confirm_btn:
		_disconnect_confirm_btn.disabled = false
	if _disconnect_confirm_panel:
		_disconnect_confirm_panel.custom_minimum_size = Vector2(580, 270) if is_touch_active else Vector2(440, 210)
	if _disconnect_confirm_title:
		_disconnect_confirm_title.add_theme_font_size_override("font_size", 26 if is_touch_active else 20)
	if _disconnect_confirm_msg:
		_disconnect_confirm_msg.add_theme_font_size_override("font_size", 21 if is_touch_active else 15)
	if _disconnect_cancel_btn:
		_disconnect_cancel_btn.custom_minimum_size = Vector2(190, 54) if is_touch_active else Vector2(150, 44)
		_disconnect_cancel_btn.add_theme_font_size_override("font_size", 20 if is_touch_active else 15)
	if _disconnect_confirm_btn:
		_disconnect_confirm_btn.custom_minimum_size = Vector2(190, 54) if is_touch_active else Vector2(150, 44)
		_disconnect_confirm_btn.add_theme_font_size_override("font_size", 20 if is_touch_active else 15)
	_disconnect_confirm_backdrop.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func close_disconnect_confirm_modal() -> void:
	if _disconnect_confirm_backdrop:
		_disconnect_confirm_backdrop.visible = false


func _on_main_menu_button_pressed() -> void:
	open_disconnect_confirm_modal()


func _on_cancel_disconnect_pressed() -> void:
	close_disconnect_confirm_modal()


func _on_confirm_disconnect_pressed() -> void:
	if _is_returning_to_menu:
		return
	_is_returning_to_menu = true
	if _disconnect_confirm_btn:
		_disconnect_confirm_btn.disabled = true
	close_disconnect_confirm_modal()
	if options_modal:
		options_modal.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var tree := get_tree()
	if tree == null:
		return
	tree.paused = false
	var net: Node = get_node_or_null("/root/NetworkManager")
	if net:
		if net.has_method("leave_game_gracefully"):
			net.leave_game_gracefully("Left the game.")
		elif net.has_method("disconnect_game"):
			net.disconnect_game()
	tree.call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")


func _on_sens_slider_value_changed(value: float) -> void:
	if player_ref and player_ref.get("mouse_sens") != null:
		player_ref.set("mouse_sens", value)
	var net: Node = get_node_or_null("/root/NetworkManager")
	if net and net.get("local_settings") != null:
		net.local_settings["mouse_sensitivity"] = value
		net.save_local_settings()


func _on_music_check_box_toggled(pressed: bool) -> void:
	var bus_idx := AudioServer.get_bus_index("Music")
	if bus_idx != -1:
		AudioServer.set_bus_mute(bus_idx, not pressed)
	else:
		var m_idx := AudioServer.get_bus_index("Master")
		if m_idx != -1:
			AudioServer.set_bus_mute(m_idx, not pressed)


func _on_more_options_button_pressed() -> void:
	_set_more_options_expanded(not is_more_options_expanded)


func _apply_mobile_modal_typography() -> void:
	if not is_touch_active or not options_modal:
		return
	options_modal.custom_minimum_size = Vector2(640, 350)
	options_modal.offset_left = -320.0
	options_modal.offset_right = 320.0

	var opt_title := options_modal.get_node_or_null("OptionsTitle") as Label
	if opt_title:
		opt_title.offset_right = 240.0
		opt_title.offset_bottom = 58.0
		opt_title.add_theme_font_size_override("font_size", 26)
	var opt_line := options_modal.get_node_or_null("Underline") as ColorRect
	if opt_line:
		opt_line.offset_top = 56.0
		opt_line.offset_bottom = 58.0
		opt_line.offset_right = 150.0
	var music_vbox := options_modal.get_node_or_null("MusicVBox") as Control
	if music_vbox:
		music_vbox.offset_left = -140.0
		music_vbox.offset_right = -32.0
		music_vbox.offset_bottom = 96.0
	var music_lbl := options_modal.get_node_or_null("MusicVBox/MusicLabel") as Label
	if music_lbl:
		music_lbl.add_theme_font_size_override("font_size", 22)
	if sens_vbox:
		sens_vbox.offset_left = -220.0
		sens_vbox.offset_right = 220.0
	var sens_lbl := options_modal.get_node_or_null("SensVBox/SensLabel") as Label
	if sens_lbl:
		sens_lbl.add_theme_font_size_override("font_size", 22)
	if more_options_container:
		more_options_container.offset_left = -260.0
		more_options_container.offset_right = 260.0
		more_options_container.offset_top = 14.0
		more_options_container.offset_bottom = 122.0
	var size_lbl := options_modal.get_node_or_null("MoreOptionsContainer/SizeLabel") as Label
	if size_lbl:
		size_lbl.add_theme_font_size_override("font_size", 20)
	for btn in [btn_size_smallest, btn_size_medium, btn_size_large]:
		if btn:
			btn.custom_minimum_size = Vector2(134, 46)
			btn.add_theme_font_size_override("font_size", 18)
	if main_menu_button:
		main_menu_button.offset_left = 28.0
		main_menu_button.offset_right = 186.0
		main_menu_button.offset_top = -72.0
		main_menu_button.offset_bottom = -20.0
		main_menu_button.add_theme_font_size_override("font_size", 19)
	if more_options_button:
		more_options_button.offset_left = -102.0
		more_options_button.offset_right = 102.0
		more_options_button.offset_top = -72.0
		more_options_button.offset_bottom = -20.0
		more_options_button.add_theme_font_size_override("font_size", 18)
	var resume_btn := options_modal.get_node_or_null("ResumeButton") as Button
	if resume_btn:
		resume_btn.offset_left = -178.0
		resume_btn.offset_right = -28.0
		resume_btn.offset_top = -72.0
		resume_btn.offset_bottom = -20.0
		resume_btn.add_theme_font_size_override("font_size", 19)


func _set_more_options_expanded(expanded: bool) -> void:
	is_more_options_expanded = expanded
	if more_options_container:
		more_options_container.visible = expanded
	if more_options_button:
		more_options_button.text = "Less Options ▴" if expanded else "More Options ▾"

	if options_modal:
		if is_touch_active:
			if expanded:
				options_modal.offset_top = -225.0
				options_modal.offset_bottom = 225.0
				if sens_vbox:
					sens_vbox.offset_top = -88.0
					sens_vbox.offset_bottom = -12.0
			else:
				options_modal.offset_top = -175.0
				options_modal.offset_bottom = 175.0
				if sens_vbox:
					sens_vbox.offset_top = -42.0
					sens_vbox.offset_bottom = 36.0
		else:
			if expanded:
				options_modal.offset_top = -180.0
				options_modal.offset_bottom = 180.0
				if sens_vbox:
					sens_vbox.offset_top = -65.0
					sens_vbox.offset_bottom = 0.0
			else:
				options_modal.offset_top = -145.0
				options_modal.offset_bottom = 145.0
				if sens_vbox:
					sens_vbox.offset_top = -30.0
					sens_vbox.offset_bottom = 35.0


func _on_btn_size_smallest_pressed() -> void:
	apply_touch_size_preset("Small")


func _on_btn_size_medium_pressed() -> void:
	apply_touch_size_preset("Normal")


func _on_btn_size_large_pressed() -> void:
	apply_touch_size_preset("Large")


# --- Action Signal Handlers ---

func _on_interact_button_pressed() -> void:
	interact_pressed.emit()


func _on_interact_button_down() -> void:
	interact_held.emit(true)


func _on_interact_button_up() -> void:
	interact_held.emit(false)


func _on_drop_button_pressed() -> void:
	drop_pressed.emit()


func _on_use_item_button_pressed() -> void:
	use_item_pressed.emit()


func _process(delta: float) -> void:
	if not _fl_down:
		return
	if is_menu_open() or not is_touch_active or flashlight_button == null or not flashlight_button.visible:
		_cancel_flashlight_hold()
		return
	_fl_hold_time += delta
	if not _fl_hold_triggered and _fl_hold_time >= FLASHLIGHT_HOLD_THRESHOLD:
		var f_mode: String = str(player_ref.get("flashlight_mode")) if player_ref else ""
		var prof: Dictionary = FLASHLIGHT_PROFILES.get_profile(f_mode)
		var is_hiding_now: bool = (player_ref != null) and player_ref.has_method("is_under_bed_hiding") and bool(player_ref.is_under_bed_hiding())
		if bool(prof.get("has_secondary", false)) and not is_hiding_now:
			_fl_hold_triggered = true
			_fl_suppress_next_pressed = true
			if f_mode == "lantern" and player_ref != null and bool(player_ref.get("has_flashlight")) and int(player_ref.get("active_slot")) != 0 and player_ref.has_method("select_slot"):
				player_ref.select_slot(0)
			crank_pressed.emit()
			if str(prof.get("secondary_mode", "none")) == "hold" or f_mode == "lantern":
				crank_held.emit(true)
			if flashlight_button:
				flashlight_button.modulate = Color(0.82, 0.55, 1.0, 1.0) if f_mode == "uv" else Color(1.0, 0.88, 0.42, 1.0)


func _on_flashlight_button_down() -> void:
	_fl_down = true
	_fl_hold_time = 0.0
	_fl_hold_triggered = false
	_fl_suppress_next_pressed = false


func _on_flashlight_button_up() -> void:
	if _fl_hold_triggered:
		crank_held.emit(false)
	_fl_down = false
	_fl_hold_time = 0.0
	_fl_hold_triggered = false
	update_flashlight_ui(_fl_last_is_on)


func _cancel_flashlight_hold() -> void:
	_fl_touch_id = -1
	_on_flashlight_button_up()
	_fl_suppress_next_pressed = false


func _on_flashlight_button_pressed() -> void:
	if _fl_suppress_next_pressed:
		_fl_suppress_next_pressed = false
		return
	flashlight_pressed.emit()


func update_flashlight_ui(is_on: bool) -> void:
	_fl_last_is_on = is_on
	if flashlight_button and not _fl_hold_triggered:
		flashlight_button.modulate = Color(1.0, 0.95, 0.60, 1.0) if is_on else Color(0.85, 0.88, 0.95, 0.75)


func _on_crank_button_pressed() -> void:
	crank_pressed.emit()


func _on_crank_button_down() -> void:
	crank_held.emit(true)
	if crank_button:
		crank_button.modulate = Color(1.0, 0.92, 0.55, 0.95)


func _on_crank_button_up() -> void:
	crank_held.emit(false)
	if crank_button:
		crank_button.modulate = Color(0.75, 0.78, 0.82, 0.65)
