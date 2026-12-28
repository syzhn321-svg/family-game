extends RefCounted

## Manages the sepia vintage house-porch Main Menu layout (matching #layer-menu
## from the approved VHS intro preview):
##   - Drop-in flashback photo slideshow (auto-discovers res://assets/menu/flashbacks/)
##     falling back to res://assets/menu/porch_fallback.png with Ken Burns drift.
##   - Left-to-right dark gradient scrim + optional sub-panel dim veil.
##   - Left-aligned stark serif FAMILY title, warm-amber hairline divider, and
##     clean monospace actions (CREATE LOBBY, JOIN LOBBY, CUSTOMIZE, OPTIONS, QUIT).
##   - Bottom-right game version, subtle top-right music label.
##   - Subtle permanent CRT scanlines + radial vignette shader overlay.
##   - Auto-discovering Menu Music player (res://assets/audio/music/menu_theme.ogg)
##     with smooth fade-in synced to the VHS intro dissolve and Lobby ducking.

const FALLBACK_BACKDROP_PATH: String = "res://assets/menu/porch_fallback.png"
const MENU_THEME := preload("res://scripts/menu/menu_theme.gd")
const FLASHBACK_DIR: String = "res://assets/menu/flashbacks"
const MUSIC_DIR: String = "res://assets/audio/music"

const BG_COLOR := Color(0.0352941, 0.0352941, 0.0431373, 1.0)  # #09090b
const BONE_WHITE := Color(0.918, 0.894, 0.855, 1.0)            # #eae4da
const AMBER_ACCENT := Color(0.910, 0.812, 0.627, 1.0)          # #e8cfa0
const OSD_GLOW := Color(0.918, 0.894, 0.855, 0.35)

const SLIDE_HOLD_SEC: float = 8.0
const SLIDE_FADE_SEC: float = 2.4
const KEN_BURNS_MAX_SCALE: float = 1.045
const MUSIC_TARGET_DB_DESKTOP: float = -4.5
const MUSIC_TARGET_DB_MOBILE: float = 5.5
const MUSIC_DUCKED_DB_DESKTOP: float = -12.5
const MUSIC_DUCKED_DB_MOBILE: float = -2.5
const MUSIC_SILENT_DB: float = -40.0

const SEPIA_GRADE_SHADER_CODE := """
shader_type canvas_item;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// Gentle vintage sepia film grade & mild shadow lift
	vec3 sepia = vec3(lum * 1.08, lum * 0.92, lum * 0.72);
	vec3 graded = mix(tex.rgb, sepia, 0.68);
	graded = (graded - 0.5) * 0.94 + 0.46;
	COLOR = vec4(clamp(graded, 0.0, 1.0), tex.a);
}
"""

const MENU_CRT_SHADER_CODE := """
shader_type canvas_item;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float vig = smoothstep(0.44, 1.0, length(d)) * 0.68;
	float row = mod(floor(FRAGCOORD.y), 3.0);
	vec4 scan_col = row < 0.5 ? vec4(1.0, 1.0, 1.0, 0.03) : vec4(0.0, 0.0, 0.0, 0.18);
	float out_a = vig + scan_col.a * (1.0 - vig);
	vec3 out_rgb = out_a > 0.001 ? (scan_col.rgb * scan_col.a * (1.0 - vig)) / out_a : vec3(0.0);
	COLOR = vec4(out_rgb, clamp(out_a, 0.0, 0.85));
}
"""

var m: Control = null

var _backdrop_root: Control = null
var _slide_a: TextureRect = null
var _slide_b: TextureRect = null
var _dim_veil: ColorRect = null
var _home_overlay: Control = null
var _crt_overlay: ColorRect = null

var _title_label: Label = null
var _divider_rect: ColorRect = null
var _status_label: Label = null
var _version_label: Label = null
var _music_label: Label = null
var _left_margin: MarginContainer = null
var _home_vbox: VBoxContainer = null
var _actions_vbox: VBoxContainer = null

var _btn_create: Button = null
var _btn_join: Button = null
var _btn_customize: Button = null
var _btn_options: Button = null
var _btn_quit: Button = null
var _quit_spacer: Control = null

var _slides: Array[Dictionary] = []  # { "tex": Texture2D, "is_fallback": bool }
var _sepia_mat: ShaderMaterial = null
var _current_slide_idx: int = 0
var _active_slot_is_a: bool = true
var _slide_timer: float = 0.0
var _crossfade_t: float = 1.0  # 1.0 = fade complete
var _is_crossfading: bool = false
var _slide_a_age: float = 0.0
var _slide_b_age: float = 0.0

var _music_player: AudioStreamPlayer = null
var _music_track_name: String = ""
var _music_tween: Tween = null
var _music_started: bool = false
var _music_ducked: bool = false
var _is_mobile_applied: bool = false
var _setup_done: bool = false


func _init(p_menu: Control) -> void:
	m = p_menu


func setup() -> void:
	if m == null or _setup_done:
		return
	_setup_done = true
	_load_slides()
	_build_backdrop()
	_build_home_overlay()
	_build_crt_overlay()
	_setup_music_player()
	_apply_responsive_layout(m._is_mobile_platform())


func cleanup() -> void:
	if _music_tween != null and is_instance_valid(_music_tween):
		_music_tween.kill()
	_music_tween = null
	if _music_player != null and is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.queue_free()
	_music_player = null
	_slides.clear()
	_backdrop_root = null
	_slide_a = null
	_slide_b = null
	_dim_veil = null
	_home_overlay = null
	_crt_overlay = null
	m = null


func _make_serif_font(glyph_spacing: int) -> FontVariation:
	return MENU_THEME.serif_font(glyph_spacing)


func _make_mono_font(glyph_spacing: int) -> FontVariation:
	return MENU_THEME.mono_font(glyph_spacing)


func _apply_glow(lbl: Label, glow_color: Color, outline_sz: int = 6) -> void:
	lbl.add_theme_color_override("font_shadow_color", glow_color)
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 0)
	lbl.add_theme_constant_override("shadow_outline_size", outline_sz)


func _load_texture_safe(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var loaded := ResourceLoader.load(res_path) as Texture2D
		if loaded != null:
			return loaded
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _load_slides() -> void:
	_slides.clear()
	var seen: Dictionary = {}
	var files: Array[String] = []
	var valid_exts := ["png", "jpg", "jpeg", "webp"]

	var da := DirAccess.open(FLASHBACK_DIR)
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if not da.current_is_dir():
				var clean := fname
				if clean.ends_with(".import"):
					clean = clean.substr(0, clean.length() - 7)
				var ext := clean.get_extension().to_lower()
				if ext in valid_exts and not seen.has(clean):
					seen[clean] = true
					files.append(clean)
			fname = da.get_next()
		da.list_dir_end()
		files.sort()

	for i in range(files.size()):
		var fpath := "%s/%s" % [FLASHBACK_DIR, files[i]]
		var tex := _load_texture_safe(fpath)
		if tex != null:
			_slides.append({
				"tex": tex,
				"is_fallback": false,
			})

	if _slides.is_empty():
		var fb_tex := _load_texture_safe(FALLBACK_BACKDROP_PATH)
		if fb_tex != null:
			_slides.append({
				"tex": fb_tex,
				"is_fallback": true,
			})


func _build_backdrop() -> void:
	_backdrop_root = Control.new()
	_backdrop_root.name = "MenuFlashbackBackdrop"
	_backdrop_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_root.clip_contents = true
	m.add_child(_backdrop_root)

	# Insert right after Background (index 1), behind LobbyStage3DContainer / CenterContainer / modals
	var bg_node := m.get_node_or_null("Background")
	if bg_node != null and bg_node.get_parent() == m:
		m.move_child(_backdrop_root, bg_node.get_index() + 1)

	var sepia_sh := Shader.new()
	sepia_sh.code = SEPIA_GRADE_SHADER_CODE
	_sepia_mat = ShaderMaterial.new()
	_sepia_mat.shader = sepia_sh

	_slide_a = _make_slide_rect("SlideA")
	_slide_b = _make_slide_rect("SlideB")
	_backdrop_root.add_child(_slide_a)
	_backdrop_root.add_child(_slide_b)

	if not _slides.is_empty():
		_apply_slide_to_rect(_slide_a, _slides[0])
		_slide_a.modulate.a = 1.0
		_slide_b.modulate.a = 0.0
		_active_slot_is_a = true
		_current_slide_idx = 0

	# Left-to-right dark gradient scrim matching #layer-menu CSS
	var scrim_grad := Gradient.new()
	scrim_grad.offsets = PackedFloat32Array([0.0, 0.46, 1.0])
	scrim_grad.colors = PackedColorArray([
		Color(0.0352941, 0.0352941, 0.0431373, 0.92),
		Color(0.0352941, 0.0352941, 0.0431373, 0.68),
		Color(0.0352941, 0.0352941, 0.0431373, 0.12),
	])
	var scrim_tex := GradientTexture2D.new()
	scrim_tex.gradient = scrim_grad
	scrim_tex.width = 256
	scrim_tex.height = 4
	scrim_tex.fill_from = Vector2(0.0, 0.5)
	scrim_tex.fill_to = Vector2(1.0, 0.5)

	var scrim := TextureRect.new()
	scrim.name = "MenuLeftScrim"
	scrim.texture = scrim_tex
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scrim.stretch_mode = TextureRect.STRETCH_SCALE
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_root.add_child(scrim)

	# Sub-panel dim veil toggled when sub-panels (Host Setup, Join, Options, etc.) are visible
	_dim_veil = ColorRect.new()
	_dim_veil.name = "MenuSubpanelDimVeil"
	_dim_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim_veil.color = Color(0.0352941, 0.0352941, 0.0431373, 0.56)
	_dim_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_veil.visible = false
	_backdrop_root.add_child(_dim_veil)


func _make_slide_rect(rect_name: String) -> TextureRect:
	var tr := TextureRect.new()
	tr.name = rect_name
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.resized.connect(func() -> void:
		if is_instance_valid(tr):
			tr.pivot_offset = tr.size * 0.5
	)
	return tr


func _apply_slide_to_rect(tr: TextureRect, slide: Dictionary) -> void:
	tr.texture = slide.get("tex") as Texture2D
	tr.material = null if bool(slide.get("is_fallback", false)) else _sepia_mat
	tr.pivot_offset = tr.size * 0.5
	tr.scale = Vector2.ONE


func _find_earliest_modal_index() -> int:
	var idx := m.get_child_count()
	for node_name: String in ["FirstLaunchNameModal", "MatchSettingsModal", "UpdateModal"]:
		var nd := m.get_node_or_null(node_name)
		if nd != null and nd.get_parent() == m:
			idx = mini(idx, nd.get_index())
	return idx


func _make_home_button(btn_name: String, label_text: String, is_primary: bool, idle_alpha: float, on_press: Callable) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = label_text
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(on_press)

	var sb_n := StyleBoxFlat.new()
	sb_n.set_corner_radius_all(0)
	sb_n.content_margin_left = 14
	sb_n.content_margin_right = 18
	sb_n.content_margin_top = 8
	sb_n.content_margin_bottom = 8
	if is_primary:
		sb_n.bg_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.08)
		sb_n.set_border_width_all(1)
		sb_n.border_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.55)
	else:
		sb_n.bg_color = Color(0.0, 0.0, 0.0, 0.0)
		sb_n.set_border_width_all(1)
		sb_n.border_color = Color(0.0, 0.0, 0.0, 0.0)

	var sb_h := StyleBoxFlat.new()
	sb_h.set_corner_radius_all(0)
	sb_h.content_margin_left = 14
	sb_h.content_margin_right = 18
	sb_h.content_margin_top = 8
	sb_h.content_margin_bottom = 8
	sb_h.set_border_width_all(1)
	if is_primary:
		sb_h.bg_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.16)
		sb_h.border_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.92)
	else:
		sb_h.bg_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.08)
		sb_h.border_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.48)

	var sb_p := StyleBoxFlat.new()
	sb_p.set_corner_radius_all(0)
	sb_p.content_margin_left = 14
	sb_p.content_margin_right = 18
	sb_p.content_margin_top = 8
	sb_p.content_margin_bottom = 8
	sb_p.set_border_width_all(1)
	sb_p.bg_color = Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.92 if is_primary else 0.90)
	sb_p.border_color = BONE_WHITE

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 1.0 if is_primary else idle_alpha))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", BG_COLOR)
	return btn


func _build_home_overlay() -> void:
	_home_overlay = Control.new()
	_home_overlay.name = "HomeOverlay"
	_home_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_home_overlay.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_child(_home_overlay)
	m.move_child(_home_overlay, _find_earliest_modal_index())

	# Left-aligned vertically centered title + actions block
	_left_margin = MarginContainer.new()
	_left_margin.name = "HomeLeftMargin"
	_left_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_left_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_home_overlay.add_child(_left_margin)

	_home_vbox = VBoxContainer.new()
	_home_vbox.name = "HomeContentVBox"
	_home_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_home_vbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_home_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_home_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_left_margin.add_child(_home_vbox)

	var title_box := VBoxContainer.new()
	title_box.name = "HomeTitleBlock"
	title_box.add_theme_constant_override("separation", 10)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_vbox.add_child(title_box)

	_title_label = Label.new()
	_title_label.name = "HomeTitleLabel"
	_title_label.text = "FAMILY"
	_title_label.add_theme_color_override("font_color", BONE_WHITE)
	_title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_title_label.add_theme_constant_override("shadow_offset_x", 0)
	_title_label.add_theme_constant_override("shadow_offset_y", 2)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(_title_label)

	_divider_rect = ColorRect.new()
	_divider_rect.name = "HomeTitleDivider"
	_divider_rect.color = Color(AMBER_ACCENT.r, AMBER_ACCENT.g, AMBER_ACCENT.b, 0.45)
	_divider_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_divider_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(_divider_rect)

	_status_label = Label.new()
	_status_label.name = "HomeStatusLabel"
	_status_label.text = ""
	_status_label.visible = false
	_status_label.add_theme_font_override("font", _make_mono_font(2))
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(AMBER_ACCENT.r, AMBER_ACCENT.g, AMBER_ACCENT.b, 0.85))
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.add_child(_status_label)

	_actions_vbox = VBoxContainer.new()
	_actions_vbox.name = "HomeActionsVBox"
	_actions_vbox.mouse_filter = Control.MOUSE_FILTER_PASS
	_home_vbox.add_child(_actions_vbox)

	_btn_create = _make_home_button("HomeCreateLobbyButton", "CREATE LOBBY", true, 1.0, m._on_host_pressed)
	_btn_join = _make_home_button("HomeJoinLobbyButton", "JOIN LOBBY", false, 0.78, m._on_join_pressed)
	_btn_customize = _make_home_button("HomeCustomizeButton", "CUSTOMIZE", false, 0.66, m._open_customize_modal)
	_btn_options = _make_home_button("HomeOptionsButton", "OPTIONS", false, 0.56, m._on_options_pressed)
	_btn_quit = _make_home_button("HomeQuitButton", "QUIT", false, 0.46, m._on_quit_pressed)

	_actions_vbox.add_child(_btn_create)
	_actions_vbox.add_child(_btn_join)
	_actions_vbox.add_child(_btn_customize)
	_actions_vbox.add_child(_btn_options)

	_quit_spacer = Control.new()
	_quit_spacer.name = "HomeQuitSpacer"
	_quit_spacer.custom_minimum_size = Vector2(0, 6)
	_quit_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_actions_vbox.add_child(_quit_spacer)
	_actions_vbox.add_child(_btn_quit)

	# Bottom-right game version label
	_version_label = Label.new()
	_version_label.name = "HomeVersionLabel"
	_version_label.text = str(m.CURRENT_GAME_VERSION)
	_version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_version_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_version_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_version_label.offset_left = -260.0
	_version_label.offset_right = -32.0
	_version_label.offset_top = -44.0
	_version_label.offset_bottom = -20.0
	_version_label.add_theme_font_override("font", _make_mono_font(1))
	_version_label.add_theme_font_size_override("font_size", 13)
	_version_label.add_theme_color_override("font_color", Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.42))
	_version_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_overlay.add_child(_version_label)

	# Top-right optional music indicator (hidden unless a track is loaded)
	var meta_vbox := VBoxContainer.new()
	meta_vbox.name = "TopRightMeta"
	meta_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	meta_vbox.offset_left = -360.0
	meta_vbox.offset_right = -28.0
	meta_vbox.offset_top = 22.0
	meta_vbox.offset_bottom = 60.0
	meta_vbox.add_theme_constant_override("separation", 4)
	meta_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home_overlay.add_child(meta_vbox)

	_music_label = Label.new()
	_music_label.name = "MenuMusicLabel"
	_music_label.text = ""
	_music_label.visible = false
	_music_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_music_label.add_theme_font_override("font", _make_mono_font(1))
	_music_label.add_theme_font_size_override("font_size", 12)
	_music_label.add_theme_color_override("font_color", Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.42))
	_apply_glow(_music_label, OSD_GLOW, 3)
	_music_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meta_vbox.add_child(_music_label)


func _build_crt_overlay() -> void:
	_crt_overlay = ColorRect.new()
	_crt_overlay.name = "MenuCrtOverlay"
	_crt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = MENU_CRT_SHADER_CODE
	var smat := ShaderMaterial.new()
	smat.shader = sh
	_crt_overlay.material = smat
	m.add_child(_crt_overlay)
	# Place immediately above HomeOverlay, below modals
	if _home_overlay != null and _home_overlay.get_parent() == m:
		m.move_child(_crt_overlay, _home_overlay.get_index() + 1)
	else:
		m.move_child(_crt_overlay, _find_earliest_modal_index())


func _apply_responsive_layout(is_mobile: bool) -> void:
	_is_mobile_applied = is_mobile
	if _left_margin:
		_left_margin.add_theme_constant_override("margin_left", 60 if is_mobile else 76)
		_left_margin.add_theme_constant_override("margin_top", 40)
		_left_margin.add_theme_constant_override("margin_bottom", 40)
		_left_margin.add_theme_constant_override("margin_right", 40)
	if _home_vbox:
		_home_vbox.add_theme_constant_override("separation", 18 if not is_mobile else 16)
	if _actions_vbox:
		_actions_vbox.add_theme_constant_override("separation", 10 if not is_mobile else 12)
	if _title_label:
		_title_label.add_theme_font_override("font", _make_serif_font(16 if is_mobile else 18))
		_title_label.add_theme_font_size_override("font_size", 58 if is_mobile else 52)
	if _divider_rect:
		_divider_rect.custom_minimum_size = Vector2(140.0 if is_mobile else 128.0, 1.0)
	if _version_label:
		_version_label.add_theme_font_size_override("font_size", 15 if is_mobile else 13)

	var btn_font := _make_mono_font(4)
	var primary_sz := 20 if is_mobile else 16
	var sec_sz := 18 if is_mobile else 14
	var primary_min := Vector2(270.0, 54.0) if is_mobile else Vector2(220.0, 42.0)
	var sec_min := Vector2(230.0, 48.0) if is_mobile else Vector2(180.0, 36.0)

	if _btn_create:
		_btn_create.add_theme_font_override("font", btn_font)
		_btn_create.add_theme_font_size_override("font_size", primary_sz)
		_btn_create.custom_minimum_size = primary_min
	for b: Button in [_btn_join, _btn_customize, _btn_options, _btn_quit]:
		if b != null:
			b.add_theme_font_override("font", btn_font)
			b.add_theme_font_size_override("font_size", sec_sz)
			b.custom_minimum_size = sec_min
	if _btn_quit:
		_btn_quit.visible = not is_mobile
	if _quit_spacer:
		_quit_spacer.visible = not is_mobile


func show_home(is_mobile: bool) -> void:
	if not _setup_done:
		setup()
	_apply_responsive_layout(is_mobile)
	if _backdrop_root:
		_backdrop_root.visible = true
	if _dim_veil:
		_dim_veil.visible = false
	if _home_overlay:
		_home_overlay.visible = true
	if _crt_overlay:
		_crt_overlay.visible = true
	refresh_music_label_visibility()
	set_music_ducked(false)


func show_subpanel_backdrop() -> void:
	if not _setup_done:
		setup()
	if _backdrop_root:
		_backdrop_root.visible = true
	if _dim_veil:
		_dim_veil.visible = true
	if _home_overlay:
		_home_overlay.visible = false
	if _crt_overlay:
		_crt_overlay.visible = true


func enter_lobby_mode() -> void:
	if not _setup_done:
		setup()
	if _backdrop_root:
		_backdrop_root.visible = false
	if _home_overlay:
		_home_overlay.visible = false
	if _crt_overlay:
		_crt_overlay.visible = false
	set_music_ducked(true)


func set_status_message(msg: String) -> void:
	if _status_label == null:
		return
	var clean := msg.strip_edges()
	_status_label.text = clean.to_upper()
	_status_label.visible = not clean.is_empty()


func _prettify_track_name(filename: String) -> String:
	var base := filename.get_basename()
	base = base.replace("_", " ").replace("-", " ").strip_edges()
	if base.to_lower() == "menu theme":
		return "Aviva Pastoral"
	return base


func _find_music_file() -> String:
	var preferred := ["menu_theme.ogg", "menu_theme.mp3", "menu_theme.wav"]
	var found: Array[String] = []
	var seen: Dictionary = {}
	var valid_exts := ["ogg", "mp3", "wav"]

	var da := DirAccess.open(MUSIC_DIR)
	if da != null:
		da.list_dir_begin()
		var fname := da.get_next()
		while not fname.is_empty():
			if not da.current_is_dir():
				var clean := fname
				if clean.ends_with(".import"):
					clean = clean.substr(0, clean.length() - 7)
				if clean.get_extension().to_lower() in valid_exts and not seen.has(clean):
					seen[clean] = true
					found.append(clean)
			fname = da.get_next()
		da.list_dir_end()
		found.sort()

	for p: String in preferred:
		if seen.has(p):
			return "%s/%s" % [MUSIC_DIR, p]
	if not found.is_empty():
		return "%s/%s" % [MUSIC_DIR, found[0]]
	return ""


func _setup_music_player() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var track_path := _find_music_file()
	if track_path.is_empty():
		return
	if not ResourceLoader.exists(track_path):
		return
	var stream := ResourceLoader.load(track_path) as AudioStream
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD

	var bus_name: StringName = &"Music" if AudioServer.get_bus_index("Music") >= 0 else &"Master"
	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MenuMusicPlayer"
	_music_player.stream = stream
	_music_player.bus = bus_name
	_music_player.volume_db = MUSIC_SILENT_DB
	m.add_child(_music_player)

	_music_track_name = _prettify_track_name(track_path.get_file())
	if _music_label:
		_music_label.text = "♪ %s" % _music_track_name
	refresh_music_label_visibility()


func refresh_music_label_visibility() -> void:
	if _music_label == null or not is_instance_valid(_music_label):
		return
	var has_track := _music_player != null and is_instance_valid(_music_player)
	var vol := 1.0
	if m != null:
		var net := m.get_node_or_null("/root/NetworkManager")
		if net and net.get("local_settings") != null:
			vol = clampf(float(net.local_settings.get("music_volume", 1.0)), 0.0, 1.0)
	_music_label.visible = has_track and vol > 0.001


func _get_music_target_db(ducked: bool) -> float:
	var is_mob := false
	if m != null and m.has_method("_is_mobile_platform"):
		is_mob = bool(m._is_mobile_platform())
	else:
		is_mob = OS.get_name() in ["Android", "iOS"]
	if ducked:
		return MUSIC_DUCKED_DB_MOBILE if is_mob else MUSIC_DUCKED_DB_DESKTOP
	return MUSIC_TARGET_DB_MOBILE if is_mob else MUSIC_TARGET_DB_DESKTOP


func start_music(delay_sec: float = 0.0) -> void:
	if _music_player == null or not is_instance_valid(_music_player):
		return
	if _music_tween != null and is_instance_valid(_music_tween):
		_music_tween.kill()
		_music_tween = null

	var target := _get_music_target_db(_music_ducked)
	if _music_started and _music_player.playing:
		_music_tween = m.create_tween()
		_music_tween.tween_property(_music_player, "volume_db", target, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		return

	_music_tween = m.create_tween()
	if delay_sec > 0.01:
		_music_tween.tween_interval(delay_sec)
	_music_tween.tween_callback(func() -> void:
		if _music_player != null and is_instance_valid(_music_player) and not _music_player.playing:
			_music_player.volume_db = MUSIC_SILENT_DB
			_music_player.play()
			_music_started = true
	)
	_music_tween.tween_property(_music_player, "volume_db", target, 2.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func set_music_ducked(ducked: bool) -> void:
	_music_ducked = ducked
	if not _music_started or _music_player == null or not is_instance_valid(_music_player):
		return
	if _music_tween != null and is_instance_valid(_music_tween):
		_music_tween.kill()
	var target := _get_music_target_db(_music_ducked)
	_music_tween = m.create_tween()
	_music_tween.tween_property(_music_player, "volume_db", target, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func process(delta: float) -> void:
	if not _setup_done or _backdrop_root == null or not _backdrop_root.visible:
		return

	# Gentle Ken Burns drift on visible slide(s)
	var drift_dur := SLIDE_HOLD_SEC + SLIDE_FADE_SEC
	if _slides.size() == 1:
		_slide_a_age += delta
		var s := 1.0 + (KEN_BURNS_MAX_SCALE - 1.0) * (0.5 - 0.5 * cos(_slide_a_age * 0.22))
		_slide_a.scale = Vector2(s, s)
		return

	if _slides.size() > 1:
		_slide_a_age += delta
		_slide_b_age += delta
		var sa := lerpf(1.0, KEN_BURNS_MAX_SCALE, clampf(_slide_a_age / drift_dur, 0.0, 1.0))
		var sb := lerpf(1.0, KEN_BURNS_MAX_SCALE, clampf(_slide_b_age / drift_dur, 0.0, 1.0))
		_slide_a.scale = Vector2(sa, sa)
		_slide_b.scale = Vector2(sb, sb)

		if _is_crossfading:
			_crossfade_t = minf(1.0, _crossfade_t + delta / SLIDE_FADE_SEC)
			var ease_a := _crossfade_t * _crossfade_t * (3.0 - 2.0 * _crossfade_t)
			if _active_slot_is_a:
				_slide_a.modulate.a = ease_a
				_slide_b.modulate.a = 1.0 - ease_a
			else:
				_slide_b.modulate.a = ease_a
				_slide_a.modulate.a = 1.0 - ease_a
			if _crossfade_t >= 1.0:
				_is_crossfading = false
				_slide_timer = 0.0
		else:
			_slide_timer += delta
			if _slide_timer >= SLIDE_HOLD_SEC:
				_current_slide_idx = (_current_slide_idx + 1) % _slides.size()
				var next_slide := _slides[_current_slide_idx]
				_active_slot_is_a = not _active_slot_is_a
				if _active_slot_is_a:
					_apply_slide_to_rect(_slide_a, next_slide)
					_slide_a.modulate.a = 0.0
					_slide_a_age = 0.0
				else:
					_apply_slide_to_rect(_slide_b, next_slide)
					_slide_b.modulate.a = 0.0
					_slide_b_age = 0.0
				_crossfade_t = 0.0
				_is_crossfading = true
