class_name IntroLogoOverlay
extends CanvasLayer

## Quick atmospheric skippable intro logo shown once per session before the Main Menu.

signal finished

const LOGO_PATH: String = "res://assets/branding/family_logo_master.png"
const BG_COLOR := Color(0.0235294, 0.0196078, 0.027451, 1.0)
const BONE_WHITE := Color(0.90, 0.87, 0.82, 1.0)
const CRIMSON_RULE := Color(0.56, 0.09, 0.11, 0.90)
const SUBTITLE_COLOR := Color(0.68, 0.64, 0.60, 0.78)
const HINT_COLOR := Color(0.60, 0.56, 0.54, 0.48)

static var _has_played_session: bool = false

var _root: ColorRect = null
var _content: VBoxContainer = null
var _logo_rect: TextureRect = null
var _skip_hint: Label = null
var _timeline: Tween = null
var _fade_out_tween: Tween = null
var _dismissed: bool = false
var _elapsed: float = 0.0


static func has_played_session() -> bool:
	return _has_played_session


static func reset_session_flag() -> void:
	_has_played_session = false


func _ready() -> void:
	layer = 120
	_build_ui()
	_start_timeline()


func _build_ui() -> void:
	_root = ColorRect.new()
	_root.name = "IntroLogoRoot"
	_root.color = BG_COLOR
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var vp_size := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var is_compact := vp_size.y < 540.0 or OS.has_feature("mobile")
	var logo_dim := clampf(vp_size.y * (0.42 if is_compact else 0.36), 160.0, 290.0)

	_content = VBoxContainer.new()
	_content.name = "IntroLogoContent"
	_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_theme_constant_override("separation", 14 if not is_compact else 10)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.modulate.a = 0.0
	_content.scale = Vector2(0.95, 0.95)
	_content.pivot_offset = Vector2(logo_dim * 0.5 + 32.0, logo_dim * 0.5 + 48.0)
	center.add_child(_content)

	_logo_rect = TextureRect.new()
	_logo_rect.name = "IntroLogoTexture"
	_logo_rect.custom_minimum_size = Vector2(logo_dim, logo_dim)
	_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := ResourceLoader.load(LOGO_PATH) as Texture2D
	if tex != null:
		_logo_rect.texture = tex
	_content.add_child(_logo_rect)

	var rule_wrap := CenterContainer.new()
	rule_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule := ColorRect.new()
	rule.custom_minimum_size = Vector2(180.0 if not is_compact else 130.0, 2.0)
	rule.color = CRIMSON_RULE
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_wrap.add_child(rule)
	_content.add_child(rule_wrap)

	var serif := SystemFont.new()
	serif.font_names = PackedStringArray(["Georgia", "Times New Roman", "Serif"])

	var title := Label.new()
	title.text = "F  A  M  I  L  Y"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", serif)
	title.add_theme_font_size_override("font_size", 38 if not is_compact else 28)
	title.add_theme_color_override("font_color", BONE_WHITE)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "S U R V I V E   T H E   N I G H T"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_override("font", serif)
	subtitle.add_theme_font_size_override("font_size", 13 if not is_compact else 11)
	subtitle.add_theme_color_override("font_color", SUBTITLE_COLOR)
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(subtitle)

	var hint_anchor := Control.new()
	hint_anchor.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_anchor.offset_top = -48.0
	hint_anchor.offset_bottom = -16.0
	hint_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(hint_anchor)

	_skip_hint = Label.new()
	_skip_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skip_hint.text = "Click or tap to skip"
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skip_hint.add_theme_font_size_override("font_size", 13 if not is_compact else 12)
	_skip_hint.add_theme_color_override("font_color", HINT_COLOR)
	_skip_hint.modulate.a = 0.0
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_anchor.add_child(_skip_hint)


func _start_timeline() -> void:
	_timeline = create_tween()
	_timeline.set_parallel(true)
	_timeline.tween_property(_content, "modulate:a", 1.0, 0.70).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(_content, "scale", Vector2(1.02, 1.02), 2.00).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_timeline.tween_property(_skip_hint, "modulate:a", 1.0, 0.45).set_delay(0.55)

	_fade_out_tween = create_tween()
	_fade_out_tween.tween_interval(2.00)
	_fade_out_tween.tween_property(_root, "modulate:a", 0.0, 0.60).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_fade_out_tween.tween_callback(func() -> void:
		dismiss(true)
	)


func _process(delta: float) -> void:
	if _dismissed or _logo_rect == null:
		return
	_elapsed += delta
	var breath := 0.965 + 0.035 * sin(_elapsed * 3.1)
	var flicker := 0.985 + 0.015 * sin(_elapsed * 19.7 + 0.8)
	var v := clampf(breath * flicker, 0.92, 1.0)
	_logo_rect.modulate = Color(1.0, v, v * 0.98, 1.0)


func _input(event: InputEvent) -> void:
	if _dismissed:
		return
	var should_skip := false
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		should_skip = true
	elif event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		should_skip = true
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_SPACE or kc == KEY_ENTER or kc == KEY_KP_ENTER or kc == KEY_ESCAPE:
			should_skip = true
	if should_skip:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		dismiss(false)


func dismiss(instant: bool = false) -> void:
	if _dismissed:
		return
	_dismissed = true
	_has_played_session = true
	if _timeline != null and is_instance_valid(_timeline):
		_timeline.kill()
	if _fade_out_tween != null and is_instance_valid(_fade_out_tween):
		_fade_out_tween.kill()
	if instant or not is_inside_tree():
		finished.emit()
		queue_free()
		return
	var fast := create_tween()
	fast.tween_property(_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fast.tween_callback(func() -> void:
		finished.emit()
		queue_free()
	)
