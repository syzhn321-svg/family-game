class_name MenuTheme
extends RefCounted

## Unified sepia CRT / obsidian + bone-white + warm-amber design system for all
## Main Menu screens, sub-panels, modals, Lobby HUD, Options, Mic Calibration,
## and Customize Survivor screens. Mirrors the Main Menu Home layout.
##
## Note: Never add L-shaped corner brackets here (reserved strictly for in-game inventory slots).

const OBSIDIAN := Color(0.0352941, 0.0352941, 0.0431373, 1.0)         # #09090b
const OBSIDIAN_CARD := Color(0.0352941, 0.0352941, 0.0431373, 0.90)
const OBSIDIAN_MODAL := Color(0.0352941, 0.0352941, 0.0431373, 0.96)
const OBSIDIAN_INPUT := Color(0.026, 0.026, 0.032, 0.95)
const OBSIDIAN_SCRIM := Color(0.0352941, 0.0352941, 0.0431373, 0.76)

const BONE := Color(0.918, 0.894, 0.855, 1.0)                         # #eae4da
const BONE_SOFT := Color(0.918, 0.894, 0.855, 0.72)
const BONE_MUTED := Color(0.918, 0.894, 0.855, 0.46)

const AMBER := Color(0.910, 0.812, 0.627, 1.0)                        # #e8cfa0
const AMBER_HAIRLINE := Color(0.910, 0.812, 0.627, 0.45)
const AMBER_TOP_LINE := Color(0.910, 0.812, 0.627, 0.65)
const AMBER_SECTION := Color(0.910, 0.812, 0.627, 0.72)

const DANGER_BG := Color(0.36, 0.10, 0.10, 0.96)
const DANGER_HOVER := Color(0.52, 0.14, 0.14, 0.98)
const DANGER_PRESS := Color(0.66, 0.18, 0.18, 1.0)

static var _serif_cache: Dictionary = {}
static var _mono_cache: Dictionary = {}
static var _ui_font_cache: SystemFont = null


static func serif_font(spacing: int = 8) -> FontVariation:
	if _serif_cache.has(spacing):
		return _serif_cache[spacing] as FontVariation
	var base := SystemFont.new()
	base.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif", "Serif"])
	base.multichannel_signed_distance_field = true
	var f := FontVariation.new()
	f.base_font = base
	f.spacing_glyph = spacing
	_serif_cache[spacing] = f
	return f


static func mono_font(spacing: int = 2) -> FontVariation:
	if _mono_cache.has(spacing):
		return _mono_cache[spacing] as FontVariation
	var base := SystemFont.new()
	base.font_names = PackedStringArray(["Consolas", "Courier New", "Liberation Mono", "Monospace"])
	base.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var f := FontVariation.new()
	f.base_font = base
	f.spacing_glyph = spacing
	_mono_cache[spacing] = f
	return f


static func ui_font() -> SystemFont:
	if _ui_font_cache == null:
		_ui_font_cache = SystemFont.new()
		_ui_font_cache.font_names = PackedStringArray(["Segoe UI", "Arial", "Sans-Serif"])
	return _ui_font_cache


static func make_box(
	bg: Color,
	border: Color,
	border_w: int = 1,
	pad_h: int = 14,
	pad_v: int = 8,
	left_w: int = -1,
	top_w: int = -1
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	if left_w >= 0:
		sb.border_width_left = left_w
	if top_w >= 0:
		sb.border_width_top = top_w
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_modal_box(bg: Color, border: Color, top_accent: Color, pad_h: int = 22, pad_v: int = 18) -> StyleBoxFlat:
	var sb := make_box(bg, border, 1, pad_h, pad_v)
	sb.border_width_top = 2
	sb.border_color = top_accent
	return sb


static func build_menu_theme() -> Theme:
	var t := Theme.new()
	t.default_font = ui_font()

	var btn_n := make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.82), Color(BONE.r, BONE.g, BONE.b, 0.26), 1, 16, 10)
	var btn_h := make_box(Color(BONE.r, BONE.g, BONE.b, 0.10), Color(BONE.r, BONE.g, BONE.b, 0.65), 1, 16, 10)
	var btn_p := make_box(BONE, BONE, 1, 16, 10)
	var btn_d := make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.48), Color(BONE.r, BONE.g, BONE.b, 0.14), 1, 16, 10)

	t.set_stylebox("normal", "Button", btn_n)
	t.set_stylebox("hover", "Button", btn_h)
	t.set_stylebox("pressed", "Button", btn_p)
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", btn_d)
	t.set_font("font", "Button", mono_font(2))
	t.set_color("font_color", "Button", Color(BONE.r, BONE.g, BONE.b, 0.86))
	t.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	t.set_color("font_pressed_color", "Button", OBSIDIAN)
	t.set_color("font_disabled_color", "Button", Color(BONE.r, BONE.g, BONE.b, 0.34))

	t.set_stylebox("normal", "OptionButton", btn_n)
	t.set_stylebox("hover", "OptionButton", btn_h)
	t.set_stylebox("pressed", "OptionButton", btn_p)
	t.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	t.set_font("font", "OptionButton", mono_font(1))
	t.set_color("font_color", "OptionButton", BONE)
	t.set_color("font_hover_color", "OptionButton", Color(1.0, 1.0, 1.0, 1.0))
	t.set_color("font_pressed_color", "OptionButton", OBSIDIAN)

	var popup_bg := make_box(Color(0.032, 0.030, 0.036, 0.98), Color(AMBER.r, AMBER.g, AMBER.b, 0.55), 1, 8, 8)
	var popup_hover := make_box(BONE, BONE, 1, 8, 6)
	t.set_stylebox("panel", "PopupMenu", popup_bg)
	t.set_stylebox("hover", "PopupMenu", popup_hover)
	t.set_font("font", "PopupMenu", mono_font(1))
	t.set_color("font_color", "PopupMenu", BONE)
	t.set_color("font_hover_color", "PopupMenu", OBSIDIAN)

	var input_n := make_box(OBSIDIAN_INPUT, Color(BONE.r, BONE.g, BONE.b, 0.26), 1, 12, 8)
	var input_f := make_box(Color(0.048, 0.044, 0.040, 0.98), Color(AMBER.r, AMBER.g, AMBER.b, 0.88), 1, 12, 8)
	t.set_stylebox("normal", "LineEdit", input_n)
	t.set_stylebox("focus", "LineEdit", input_f)
	t.set_font("font", "LineEdit", mono_font(1))
	t.set_color("font_color", "LineEdit", BONE)
	t.set_color("font_placeholder_color", "LineEdit", BONE_MUTED)
	t.set_color("caret_color", "LineEdit", AMBER)
	t.set_color("selection_color", "LineEdit", Color(AMBER.r, AMBER.g, AMBER.b, 0.28))

	var panel_bg := make_box(OBSIDIAN_CARD, Color(BONE.r, BONE.g, BONE.b, 0.22), 1, 14, 12)
	t.set_stylebox("panel", "PanelContainer", panel_bg)
	t.set_color("font_color", "Label", BONE)
	t.set_color("font_color", "CheckBox", BONE)
	t.set_color("font_color", "CheckButton", BONE)
	t.set_color("font_hover_color", "CheckBox", Color(1.0, 1.0, 1.0, 1.0))
	t.set_color("font_hover_color", "CheckButton", Color(1.0, 1.0, 1.0, 1.0))
	t.set_color("font_pressed_color", "CheckBox", AMBER)
	t.set_color("font_pressed_color", "CheckButton", AMBER)

	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color(AMBER.r, AMBER.g, AMBER.b, 0.38)
	sep_sb.thickness = 1
	t.set_stylebox("separator", "HSeparator", sep_sb)

	var slider_rail := StyleBoxFlat.new()
	slider_rail.bg_color = Color(0.16, 0.145, 0.13, 0.95)
	slider_rail.set_corner_radius_all(0)
	slider_rail.content_margin_top = 2
	slider_rail.content_margin_bottom = 2
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = Color(AMBER.r, AMBER.g, AMBER.b, 0.92)
	slider_fill.set_corner_radius_all(0)
	slider_fill.content_margin_top = 2
	slider_fill.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", slider_rail)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	return t


static func style_button(btn: Button, variant: String = "secondary", pad_h: int = 14, pad_v: int = 8) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	var sb_n: StyleBoxFlat
	var sb_h: StyleBoxFlat
	var sb_p: StyleBoxFlat
	var sb_d: StyleBoxFlat
	var fc_n := BONE
	var fc_h := Color(1.0, 1.0, 1.0, 1.0)
	var fc_p := OBSIDIAN
	var fc_d := Color(BONE.r, BONE.g, BONE.b, 0.34)

	match variant:
		"primary":
			sb_n = make_box(Color(BONE.r, BONE.g, BONE.b, 0.10), Color(AMBER.r, AMBER.g, AMBER.b, 0.68), 1, pad_h, pad_v)
			sb_h = make_box(Color(BONE.r, BONE.g, BONE.b, 0.18), Color(AMBER.r, AMBER.g, AMBER.b, 0.95), 1, pad_h, pad_v)
			sb_p = make_box(BONE, BONE, 1, pad_h, pad_v)
			sb_d = make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.50), Color(BONE.r, BONE.g, BONE.b, 0.16), 1, pad_h, pad_v)
			fc_n = BONE
		"inverted":
			sb_n = make_box(BONE, BONE, 1, pad_h, pad_v)
			sb_h = make_box(Color(0.969, 0.953, 0.922, 1.0), Color(1.0, 1.0, 1.0, 1.0), 1, pad_h, pad_v)
			sb_p = make_box(Color(0.79, 0.76, 0.71, 1.0), BONE, 1, pad_h, pad_v)
			sb_d = make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.52), Color(BONE.r, BONE.g, BONE.b, 0.16), 1, pad_h, pad_v)
			fc_n = OBSIDIAN
			fc_h = OBSIDIAN
			fc_p = OBSIDIAN
		"hero":
			sb_n = make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.86), Color(BONE.r, BONE.g, BONE.b, 0.24), 1, pad_h, pad_v, 2)
			sb_n.border_color = Color(AMBER.r, AMBER.g, AMBER.b, 0.72)
			sb_h = make_box(Color(BONE.r, BONE.g, BONE.b, 0.10), Color(AMBER.r, AMBER.g, AMBER.b, 0.90), 1, pad_h, pad_v, 3)
			sb_p = make_box(BONE, BONE, 1, pad_h, pad_v)
			sb_d = make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.48), Color(BONE.r, BONE.g, BONE.b, 0.14), 1, pad_h, pad_v)
			fc_n = BONE
		"danger":
			sb_n = make_box(DANGER_BG, Color(BONE.r, BONE.g, BONE.b, 0.65), 1, pad_h, pad_v)
			sb_h = make_box(DANGER_HOVER, Color(1.0, 1.0, 1.0, 0.95), 1, pad_h, pad_v)
			sb_p = make_box(DANGER_PRESS, Color(1.0, 1.0, 1.0, 1.0), 1, pad_h, pad_v)
			sb_d = make_box(Color(0.20, 0.08, 0.08, 0.55), Color(BONE.r, BONE.g, BONE.b, 0.20), 1, pad_h, pad_v)
			fc_n = BONE
			fc_h = Color(1.0, 1.0, 1.0, 1.0)
			fc_p = Color(1.0, 1.0, 1.0, 1.0)
		_:  # "secondary"
			sb_n = make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.82), Color(BONE.r, BONE.g, BONE.b, 0.26), 1, pad_h, pad_v)
			sb_h = make_box(Color(BONE.r, BONE.g, BONE.b, 0.10), Color(BONE.r, BONE.g, BONE.b, 0.65), 1, pad_h, pad_v)
			sb_p = make_box(BONE, BONE, 1, pad_h, pad_v)
			sb_d = make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.48), Color(BONE.r, BONE.g, BONE.b, 0.14), 1, pad_h, pad_v)
			fc_n = Color(BONE.r, BONE.g, BONE.b, 0.86)

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_font_override("font", mono_font(2))
	btn.add_theme_color_override("font_color", fc_n)
	btn.add_theme_color_override("font_hover_color", fc_h)
	btn.add_theme_color_override("font_pressed_color", fc_p)
	btn.add_theme_color_override("font_disabled_color", fc_d)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func style_card(panel: PanelContainer, is_modal: bool = false, highlight_amber: bool = false, pad_h: int = 16, pad_v: int = 14) -> void:
	if panel == null or not is_instance_valid(panel):
		return
	var sb: StyleBoxFlat
	if highlight_amber:
		sb = make_box(Color(0.055, 0.050, 0.045, 0.95), Color(AMBER.r, AMBER.g, AMBER.b, 0.82), 2, pad_h, pad_v)
	elif is_modal:
		sb = make_box(OBSIDIAN_MODAL, Color(BONE.r, BONE.g, BONE.b, 0.24), 1, pad_h, pad_v, -1, 2)
		sb.border_color = Color(AMBER.r, AMBER.g, AMBER.b, 0.65)
	else:
		sb = make_box(OBSIDIAN_CARD, Color(BONE.r, BONE.g, BONE.b, 0.22), 1, pad_h, pad_v)
	panel.add_theme_stylebox_override("panel", sb)


static func style_title(lbl: Label, font_size: int = 24, spacing: int = 8) -> void:
	if lbl == null or not is_instance_valid(lbl):
		return
	lbl.add_theme_font_override("font", serif_font(spacing))
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", BONE)
	lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)


static func ensure_title_divider(parent: Container, after_node: Node, width_px: float = 120.0, centered: bool = true) -> void:
	if parent == null or after_node == null or not is_instance_valid(parent) or not is_instance_valid(after_node):
		return
	var div_name := "%s_AmberDivider" % after_node.name
	var existing := parent.get_node_or_null(div_name) as Control
	if existing != null:
		var inner := existing.get_node_or_null("Line") as ColorRect
		if inner != null:
			inner.custom_minimum_size = Vector2(width_px, 1.0)
		return
	var line := ColorRect.new()
	line.name = "Line"
	line.custom_minimum_size = Vector2(width_px, 1.0)
	line.color = AMBER_HAIRLINE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if centered:
		var wrap := CenterContainer.new()
		wrap.name = div_name
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(line)
		parent.add_child(wrap)
		parent.move_child(wrap, after_node.get_index() + 1)
	else:
		line.name = div_name
		line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		parent.add_child(line)
		parent.move_child(line, after_node.get_index() + 1)


static func style_section_header(lbl: Label, font_size: int = 11) -> void:
	if lbl == null or not is_instance_valid(lbl):
		return
	lbl.add_theme_font_override("font", mono_font(3))
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", AMBER_SECTION)


static func style_desc(lbl: Label, font_size: int = 12) -> void:
	if lbl == null or not is_instance_valid(lbl):
		return
	lbl.add_theme_font_override("font", mono_font(1))
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", BONE_SOFT)


static func style_input(le: LineEdit, spacing: int = 1) -> void:
	if le == null or not is_instance_valid(le):
		return
	var sb_n := make_box(OBSIDIAN_INPUT, Color(BONE.r, BONE.g, BONE.b, 0.26), 1, 12, 8)
	var sb_f := make_box(Color(0.048, 0.044, 0.040, 0.98), Color(AMBER.r, AMBER.g, AMBER.b, 0.88), 1, 12, 8)
	le.add_theme_stylebox_override("normal", sb_n)
	le.add_theme_stylebox_override("focus", sb_f)
	le.add_theme_font_override("font", mono_font(spacing))
	le.add_theme_color_override("font_color", BONE)
	le.add_theme_color_override("font_placeholder_color", BONE_MUTED)
	le.add_theme_color_override("caret_color", AMBER)
	le.add_theme_color_override("selection_color", Color(AMBER.r, AMBER.g, AMBER.b, 0.28))


static func style_stepper_widgets(prev_btn: Button, val_panel: PanelContainer, val_lbl: Label, next_btn: Button) -> void:
	var btn_n := make_box(Color(OBSIDIAN.r, OBSIDIAN.g, OBSIDIAN.b, 0.88), Color(BONE.r, BONE.g, BONE.b, 0.30), 1, 6, 4)
	var btn_h := make_box(Color(BONE.r, BONE.g, BONE.b, 0.12), Color(AMBER.r, AMBER.g, AMBER.b, 0.88), 1, 6, 4)
	var btn_p := make_box(BONE, BONE, 1, 6, 4)
	var val_sb := make_box(Color(OBSIDIAN_INPUT.r, OBSIDIAN_INPUT.g, OBSIDIAN_INPUT.b, 0.92), Color(BONE.r, BONE.g, BONE.b, 0.22), 1, 10, 4)

	for b: Button in [prev_btn, next_btn]:
		if b != null and is_instance_valid(b):
			b.add_theme_stylebox_override("normal", btn_n)
			b.add_theme_stylebox_override("hover", btn_h)
			b.add_theme_stylebox_override("pressed", btn_p)
			b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			b.add_theme_color_override("font_color", BONE)
			b.add_theme_color_override("font_hover_color", AMBER)
			b.add_theme_color_override("font_pressed_color", OBSIDIAN)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	if val_panel != null and is_instance_valid(val_panel):
		val_panel.add_theme_stylebox_override("panel", val_sb)
	if val_lbl != null and is_instance_valid(val_lbl):
		val_lbl.add_theme_font_override("font", mono_font(1))
		val_lbl.add_theme_color_override("font_color", BONE)
