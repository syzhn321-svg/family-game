class_name IntroLogoOverlay
extends CanvasLayer

## Skippable VHS tape continuation launch intro shown once per session before the Main Menu.
## Matches Mode 1 ("Studio Tape") of the approved VHS intro preview: VCR lock-in,
## headphones/microphone recommendation, and the InfiSy studio card using the monochrome
## VHS F-Mark with warm-amber hairline divider, then dissolves smoothly into the Main Menu.

signal finished

const LOGO_PATH: String = "res://assets/branding/family_logo_master.png"
const BG_COLOR := Color(0.0352941, 0.0352941, 0.0431373, 1.0)  # #09090b
const BONE_WHITE := Color(0.918, 0.894, 0.855, 1.0)            # #eae4da
const AMBER_DIVIDER := Color(0.910, 0.812, 0.627, 0.55)        # rgba(232,207,160,0.55)
const OSD_GLOW := Color(0.918, 0.894, 0.855, 0.35)             # rgba(234,228,218,0.35)
const TOTAL_DURATION: float = 5.75

const VHS_OVERLAY_SHADER_CODE := """
shader_type canvas_item;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float vig = smoothstep(0.44, 1.0, length(d)) * 0.72;
	float row = mod(floor(FRAGCOORD.y), 3.0);
	vec4 scan_col = row < 0.5 ? vec4(1.0, 1.0, 1.0, 0.03) : vec4(0.0, 0.0, 0.0, 0.18);
	float out_a = vig + scan_col.a * (1.0 - vig);
	vec3 out_rgb = out_a > 0.001 ? (scan_col.rgb * scan_col.a * (1.0 - vig)) / out_a : vec3(0.0);
	COLOR = vec4(out_rgb, clamp(out_a, 0.0, 0.85));
}
"""

static var _has_played_session: bool = false

var _root: ColorRect = null
var _notice_layer: CenterContainer = null
var _studio_layer: CenterContainer = null
var _studio_content: VBoxContainer = null
var _logo_rect: TextureRect = null
var _tracking_layer: Control = null
var _track_bars: Array[ColorRect] = []
var _track_bar_heights: Array[float] = []
var _osd_play_row: HBoxContainer = null
var _osd_counter: Label = null

var _sfx_clunk: AudioStreamPlayer = null
var _sfx_hiss: AudioStreamPlayer = null

var _dismissed: bool = false
var _elapsed: float = 0.0
var _last_counter_sec: int = -1
var _fade_out_tween: Tween = null


static func has_played_session() -> bool:
	return _has_played_session


static func reset_session_flag() -> void:
	_has_played_session = false


func _ready() -> void:
	layer = 120
	_build_ui()
	_setup_audio()


func _make_osd_font(glyph_spacing: int) -> FontVariation:
	var base := SystemFont.new()
	base.font_names = PackedStringArray(["Consolas", "Courier New", "Liberation Mono", "Monospace"])
	var f := FontVariation.new()
	f.base_font = base
	f.spacing_glyph = glyph_spacing
	return f


func _apply_osd_glow(lbl: Label) -> void:
	lbl.add_theme_color_override("font_shadow_color", OSD_GLOW)
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 0)
	lbl.add_theme_constant_override("shadow_outline_size", 6)


func _make_tracking_bar(h_px: float, solid_snow: bool = false) -> ColorRect:
	var bar := ColorRect.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_top = -h_px
	bar.offset_bottom = 0.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if solid_snow:
		bar.color = Color(1.0, 1.0, 1.0, 0.45)
		return bar

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.48, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.918, 0.894, 0.855, 0.0),
		Color(0.918, 0.894, 0.855, 0.16),
		Color(1.0, 1.0, 1.0, 0.32),
		Color(0.918, 0.894, 0.855, 0.08),
		Color(0.918, 0.894, 0.855, 0.0),
	])
	var gtex := GradientTexture2D.new()
	gtex.gradient = grad
	gtex.width = 4
	gtex.height = 32
	gtex.fill_from = Vector2(0.5, 0.0)
	gtex.fill_to = Vector2(0.5, 1.0)
	var tr := TextureRect.new()
	tr.texture = gtex
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.color = Color(0.0, 0.0, 0.0, 0.0)
	bar.add_child(tr)
	return bar


func _build_ui() -> void:
	var vp_size := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1280.0, 720.0)
	var is_compact := vp_size.y < 540.0 or OS.has_feature("mobile")
	var osd_font := _make_osd_font(2)

	_root = ColorRect.new()
	_root.name = "IntroLogoRoot"
	_root.color = BG_COLOR
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	# Layer 1: Headphones & Microphone recommendation card
	_notice_layer = CenterContainer.new()
	_notice_layer.name = "NoticeLayer"
	_notice_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_notice_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_layer.modulate.a = 0.0
	_root.add_child(_notice_layer)

	var notice_lbl := Label.new()
	notice_lbl.text = "HEADPHONES & MICROPHONE\nRECOMMENDED"
	notice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	notice_lbl.add_theme_font_override("font", _make_osd_font(5))
	notice_lbl.add_theme_font_size_override("font_size", 22 if not is_compact else 16)
	notice_lbl.add_theme_color_override("font_color", BONE_WHITE)
	notice_lbl.add_theme_constant_override("line_spacing", 10 if not is_compact else 6)
	_apply_osd_glow(notice_lbl)
	notice_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice_layer.add_child(notice_lbl)

	# Layer 2: Studio Tape card (VHS F-Mark + InfiSy + warm-amber hairline divider)
	_studio_layer = CenterContainer.new()
	_studio_layer.name = "StudioLayer"
	_studio_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_studio_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_layer.modulate.a = 0.0
	_root.add_child(_studio_layer)

	var logo_dim := clampf(vp_size.y * (0.25 if is_compact else 0.22), 110.0, 175.0)

	_studio_content = VBoxContainer.new()
	_studio_content.name = "IntroLogoContent"
	_studio_content.alignment = BoxContainer.ALIGNMENT_CENTER
	_studio_content.add_theme_constant_override("separation", 12 if not is_compact else 8)
	_studio_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_layer.add_child(_studio_content)

	_logo_rect = TextureRect.new()
	_logo_rect.name = "IntroLogoTexture"
	_logo_rect.custom_minimum_size = Vector2(logo_dim, logo_dim)
	_logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := ResourceLoader.load(LOGO_PATH) as Texture2D
	if tex != null:
		_logo_rect.texture = tex
	_studio_content.add_child(_logo_rect)

	var studio_lbl := Label.new()
	studio_lbl.name = "StudioNameLabel"
	studio_lbl.text = "InfiSy"
	studio_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	studio_lbl.add_theme_font_override("font", _make_osd_font(7))
	studio_lbl.add_theme_font_size_override("font_size", 24 if not is_compact else 18)
	studio_lbl.add_theme_color_override("font_color", BONE_WHITE)
	_apply_osd_glow(studio_lbl)
	studio_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_content.add_child(studio_lbl)

	var divider_wrap := CenterContainer.new()
	divider_wrap.name = "StudioDividerWrap"
	divider_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_studio_content.add_child(divider_wrap)

	var divider := ColorRect.new()
	divider.name = "StudioDivider"
	divider.custom_minimum_size = Vector2(180.0 if not is_compact else 130.0, 1.0)
	divider.color = AMBER_DIVIDER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider_wrap.add_child(divider)

	# Layer 3: Rolling VHS tracking noise bars
	_tracking_layer = Control.new()
	_tracking_layer.name = "TrackingLayer"
	_tracking_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tracking_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tracking_layer.modulate.a = 0.0
	_root.add_child(_tracking_layer)

	var bar1_h := maxf(44.0, vp_size.y * 0.11)
	var bar2_h := maxf(22.0, vp_size.y * 0.055)
	var snow_h := 2.0
	var bar_defs := [
		{"h": bar1_h, "snow": false},
		{"h": bar2_h, "snow": false},
		{"h": snow_h, "snow": true},
	]
	for bd: Dictionary in bar_defs:
		var bh: float = bd["h"]
		var bar := _make_tracking_bar(bh, bool(bd["snow"]))
		_tracking_layer.add_child(bar)
		_track_bars.append(bar)
		_track_bar_heights.append(bh)

	# Layer 4: VCR OSD (PLAY ▶  SP, ticking counter)
	var osd_margin_x := 28.0 if not is_compact else 18.0
	var osd_margin_y := 22.0 if not is_compact else 14.0
	var osd_size := 17 if not is_compact else 14

	_osd_play_row = HBoxContainer.new()
	_osd_play_row.name = "OsdPlayRow"
	_osd_play_row.position = Vector2(osd_margin_x, osd_margin_y)
	_osd_play_row.add_theme_constant_override("separation", 12)
	_osd_play_row.modulate.a = 0.0
	_osd_play_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_osd_play_row)

	var play_lbl := Label.new()
	play_lbl.name = "OsdPlayLabel"
	play_lbl.text = "PLAY ▶"
	play_lbl.add_theme_font_override("font", osd_font)
	play_lbl.add_theme_font_size_override("font_size", osd_size)
	play_lbl.add_theme_color_override("font_color", BONE_WHITE)
	_apply_osd_glow(play_lbl)
	play_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd_play_row.add_child(play_lbl)

	var sp_lbl := Label.new()
	sp_lbl.name = "OsdSpLabel"
	sp_lbl.text = "SP"
	sp_lbl.add_theme_font_override("font", osd_font)
	sp_lbl.add_theme_font_size_override("font_size", osd_size)
	sp_lbl.add_theme_color_override("font_color", Color(BONE_WHITE.r, BONE_WHITE.g, BONE_WHITE.b, 0.75))
	_apply_osd_glow(sp_lbl)
	sp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_osd_play_row.add_child(sp_lbl)

	_osd_counter = Label.new()
	_osd_counter.name = "OsdCounterLabel"
	_osd_counter.text = "00:00:00"
	_osd_counter.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_osd_counter.offset_left = osd_margin_x
	_osd_counter.offset_top = -(osd_margin_y + 28.0)
	_osd_counter.offset_right = osd_margin_x + 180.0
	_osd_counter.offset_bottom = -osd_margin_y
	_osd_counter.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_osd_counter.add_theme_font_override("font", osd_font)
	_osd_counter.add_theme_font_size_override("font_size", osd_size)
	_osd_counter.add_theme_color_override("font_color", BONE_WHITE)
	_apply_osd_glow(_osd_counter)
	_osd_counter.modulate.a = 0.0
	_osd_counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_osd_counter)

	# Layer 5: CRT scanlines + radial vignette shader
	var crt_overlay := ColorRect.new()
	crt_overlay.name = "CrtOverlay"
	crt_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crt_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VHS_OVERLAY_SHADER_CODE
	var smat := ShaderMaterial.new()
	smat.shader = sh
	crt_overlay.material = smat
	_root.add_child(crt_overlay)


func _setup_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var bus_name: StringName = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"

	_sfx_clunk = AudioStreamPlayer.new()
	_sfx_clunk.name = "VcrClunkSfx"
	_sfx_clunk.bus = bus_name
	_sfx_clunk.volume_db = -8.0
	_sfx_clunk.stream = _synth_vcr_clunk()
	add_child(_sfx_clunk)
	_sfx_clunk.play()

	_sfx_hiss = AudioStreamPlayer.new()
	_sfx_hiss.name = "VcrTapeHissSfx"
	_sfx_hiss.bus = bus_name
	_sfx_hiss.volume_db = -26.0
	_sfx_hiss.stream = _synth_tape_hiss()
	add_child(_sfx_hiss)
	_sfx_hiss.play()


func _synth_vcr_clunk() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.95
	var samples := int(mix_rate * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 19990814
	var motor_phase := 0.0
	for i in range(samples):
		var t := float(i) / float(mix_rate)
		var sig := 0.0

		# Mechanical cassette thud at t = 0.05s
		if t >= 0.05 and t < 0.25:
			var dt := t - 0.05
			var env := exp(-dt * 28.0)
			var freq := lerpf(74.0, 36.0, clampf(dt / 0.16, 0.0, 1.0))
			sig += sin(dt * TAU * freq) * env * 0.72
			if dt < 0.028:
				sig += rng.randf_range(-1.0, 1.0) * exp(-dt * 120.0) * 0.45

		# Latch engage click at t = 0.19s
		if t >= 0.19 and t < 0.26:
			var dt2 := t - 0.19
			sig += (sin(dt2 * TAU * 420.0) * 0.28 + rng.randf_range(-1.0, 1.0) * 0.35) * exp(-dt2 * 140.0)

		# Subtle head-drum spin-up whirr from t = 0.22s .. 0.95s
		if t >= 0.22:
			var dt3 := t - 0.22
			var ramp := clampf(dt3 / 0.55, 0.0, 1.0)
			var f_motor := lerpf(165.0, 315.0, ramp)
			motor_phase += f_motor / float(mix_rate)
			var env_m := clampf(dt3 / 0.12, 0.0, 1.0) * (1.0 - clampf((t - 0.72) / 0.23, 0.0, 1.0))
			sig += (sin(motor_phase * TAU) * 0.12 + sin(motor_phase * TAU * 2.0) * 0.03) * env_m

		var pcm := int(round(clampf(sig, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav


func _synth_tape_hiss() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 2.0
	var samples := int(mix_rate * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4201999
	var lp := 0.0
	for i in range(samples):
		var t := float(i) / float(mix_rate)
		var white := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.72 + white * 0.28
		var hp := white - lp * 0.65
		var hum := sin(t * TAU * 60.0) * 0.05 + sin(t * TAU * 120.0) * 0.025
		var sig := hp * 0.22 + hum
		var pcm := int(round(clampf(sig, -1.0, 1.0) * 32767.0))
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = samples
	wav.data = data
	return wav


func _smooth_fade(t: float, a: float, b: float, fade_in: float, fade_out: float) -> float:
	if t < a or t > b:
		return 0.0
	var in_a := clampf((t - a) / fade_in, 0.0, 1.0) if fade_in > 0.0 else 1.0
	var out_a := clampf((b - t) / fade_out, 0.0, 1.0) if fade_out > 0.0 else 1.0
	return minf(in_a, out_a)


func _process(delta: float) -> void:
	if _dismissed or _root == null:
		return
	_elapsed += delta
	var t := minf(_elapsed, TOTAL_DURATION)
	var h := _root.size.y if _root.size.y > 0.0 else 720.0

	# Timeline matching Mode 1 ("Studio Tape") of vhs_intro_preview.html:
	#   0.00 - 1.20s : VCR clunk & rolling tracking bars lock-in
	#   1.15 - 2.65s : HEADPHONES & MICROPHONE RECOMMENDED
	#   2.60 - 4.95s : VHS F-Mark + InfiSy + warm-amber hairline divider
	#   4.70 - 5.60s : Dissolve straight into Main Menu
	var op_play := _smooth_fade(t, 0.25, 5.15, 0.15, 0.35)
	var op_counter := _smooth_fade(t, 0.25, 5.15, 0.15, 0.35)
	var op_notice := _smooth_fade(t, 1.15, 2.65, 0.32, 0.30)
	var op_studio := _smooth_fade(t, 2.60, 4.95, 0.35, 0.45)

	var op_tracking := 0.0
	if t < 1.25:
		op_tracking = (1.0 - clampf((t - 0.85) / 0.40, 0.0, 1.0)) * 0.95
	elif t > 4.65 and t < 5.00:
		op_tracking = 0.22
	else:
		op_tracking = 0.04

	_notice_layer.modulate.a = op_notice
	_studio_layer.modulate.a = op_studio
	_osd_play_row.modulate.a = op_play * 0.85
	_osd_counter.modulate.a = op_counter * 0.72

	# Offset the CenterContainers themselves (never _studio_content, which CenterContainer manages)
	var jx := sin(t * 47.0) * 2.2 if t < 1.20 else 0.0
	var jy := cos(t * 63.0) * 1.1 if t < 1.20 else 0.0
	_notice_layer.position = Vector2(jx * 0.4, 0.0)
	_studio_layer.position = Vector2(jx, jy)

	# Ultra-subtle CRT phosphor breathing on the VHS F-Mark
	var breath := 0.97 + 0.03 * sin(t * 3.1)
	var flicker := 0.985 + 0.015 * sin(t * 19.7 + 0.8)
	var v := clampf(breath * flicker, 0.93, 1.0)
	_logo_rect.modulate = Color(1.0, v, v * 0.985, 1.0)

	# Scroll tracking bars vertically while preserving full-width anchoring
	_tracking_layer.modulate.a = op_tracking
	if _track_bars.size() >= 3 and _track_bar_heights.size() >= 3:
		var ys := [
			(fmod(t * 1.85, 1.20) - 0.15) * h,
			(1.0 - fmod(t * 1.30, 1.15)) * h,
			fmod(t * 2.60, 1.0) * h,
		]
		for i in range(3):
			var bar := _track_bars[i]
			var bh := _track_bar_heights[i]
			bar.offset_top = ys[i]
			bar.offset_bottom = ys[i] + bh

	# Update ticking VCR counter once per second
	var cur_sec := int(floor(t))
	if cur_sec != _last_counter_sec:
		_last_counter_sec = cur_sec
		_osd_counter.text = "00:00:%02d" % cur_sec

	# Smooth final dissolve into Main Menu
	if t >= 4.70:
		var dissolve := clampf((t - 4.70) / 0.90, 0.0, 1.0)
		_root.modulate.a = 1.0 - dissolve
		if _sfx_hiss != null and is_instance_valid(_sfx_hiss):
			_sfx_hiss.volume_db = lerpf(-26.0, -60.0, dissolve)

	if t >= TOTAL_DURATION:
		dismiss(true)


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


func _stop_audio() -> void:
	for p: AudioStreamPlayer in [_sfx_clunk, _sfx_hiss]:
		if p != null and is_instance_valid(p):
			p.stop()
			p.queue_free()
	_sfx_clunk = null
	_sfx_hiss = null


func dismiss(instant: bool = false) -> void:
	if _dismissed:
		return
	_dismissed = true
	_has_played_session = true
	if _fade_out_tween != null and is_instance_valid(_fade_out_tween):
		_fade_out_tween.kill()
	if instant or not is_inside_tree():
		_stop_audio()
		finished.emit()
		queue_free()
		return
	if _sfx_hiss != null and is_instance_valid(_sfx_hiss):
		var at := create_tween()
		at.tween_property(_sfx_hiss, "volume_db", -60.0, 0.22)
	_fade_out_tween = create_tween()
	_fade_out_tween.tween_property(_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_fade_out_tween.tween_callback(func() -> void:
		_stop_audio()
		finished.emit()
		queue_free()
	)
