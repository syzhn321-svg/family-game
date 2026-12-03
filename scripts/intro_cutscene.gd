class_name IntroCutscene
extends Node3D

## 3-Act Combined Intro Cutscene (~11.5s, skippable):
## - Act 1 (0.0 - 4.0s): Lost on the dark 100m road, headlights dying as you approach.
## - Act 2 (4.0 - 7.8s): Stepping through the gate into the house before the gates slam shut.
## - Act 3 (7.8 - 11.5s): Waking up trapped on the floor inside the dark house.

signal cutscene_finished

const TOTAL_DURATION: float = 18.5

var enemy_reveal_mode: String = "triggered"
var spawn_origin: Vector3 = Vector3(11.89, 1.02, 3.24)

var _cam: Camera3D = null
var _light: SpotLight3D = null
var _ui_layer: CanvasLayer = null
var _fade_rect: ColorRect = null
var _caption_label: Label = null
var _skip_button: Button = null
var _sfx_player: AudioStreamPlayer = null

var _sfx_slam: AudioStream = null
var _sfx_hum: AudioStream = null

var _elapsed: float = 0.0
var _slam_played: bool = false
var _hum_played: bool = false
var _finished: bool = false


func _ready() -> void:
	_sfx_slam = load("res://assets/audio/sfx_gate_slam.wav") as AudioStream
	_sfx_hum = load("res://assets/audio/sfx_pontianak_hum.wav") as AudioStream

	_cam = Camera3D.new()
	_cam.name = "IntroCamera"
	_cam.fov = 64.0
	_cam.current = true
	add_child(_cam)

	_light = SpotLight3D.new()
	_light.name = "IntroTorch"
	_light.light_color = Color(1.0, 0.92, 0.78)
	_light.light_energy = 2.6
	_light.spot_range = 24.0
	_light.spot_angle = 40.0
	_light.shadow_enabled = false
	_cam.add_child(_light)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.volume_db = -2.0
	add_child(_sfx_player)

	_build_ui()
	_update_shot(0.0)


func _build_ui() -> void:
	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 40
	add_child(_ui_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(_fade_rect)

	_caption_label = Label.new()
	_caption_label.anchor_left = 0.12
	_caption_label.anchor_right = 0.88
	_caption_label.anchor_top = 0.78
	_caption_label.anchor_bottom = 0.90
	_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_caption_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption_label.add_theme_font_size_override("font_size", 21)
	_caption_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
	_caption_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_caption_label.add_theme_constant_override("outline_size", 5)
	_ui_layer.add_child(_caption_label)

	var net := get_node_or_null("/root/NetworkManager")
	var is_touch: bool = bool(net.is_mobile_ui()) if (net and net.has_method("is_mobile_ui")) else (OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios"))

	var skip_sb := StyleBoxFlat.new()
	skip_sb.bg_color = Color(0.06, 0.07, 0.09, 0.90)
	skip_sb.border_color = Color(0.85, 0.88, 0.92, 0.85)
	skip_sb.set_border_width_all(1)
	skip_sb.set_corner_radius_all(6)

	var skip_hover := skip_sb.duplicate() as StyleBoxFlat
	skip_hover.bg_color = Color(0.14, 0.16, 0.19, 0.95)
	skip_hover.border_color = Color(0.95, 0.97, 1.0, 0.95)

	_skip_button = Button.new()
	_skip_button.anchor_left = 1.0
	_skip_button.anchor_right = 1.0
	_skip_button.anchor_top = 1.0
	_skip_button.anchor_bottom = 1.0
	if is_touch:
		# Mobile profile: larger thumb-friendly touch target
		_skip_button.offset_left = -164
		_skip_button.offset_right = -24
		_skip_button.offset_top = -76
		_skip_button.offset_bottom = -24
	else:
		# Desktop profile: compact bottom-right button
		_skip_button.offset_left = -168
		_skip_button.offset_right = -24
		_skip_button.offset_top = -62
		_skip_button.offset_bottom = -24
	_skip_button.text = "SKIP" if is_touch else "SKIP [SPACE]"
	_skip_button.focus_mode = Control.FOCUS_NONE
	_skip_button.add_theme_font_size_override("font_size", 16 if is_touch else 14)
	_skip_button.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96))
	_skip_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	_skip_button.add_theme_stylebox_override("normal", skip_sb)
	_skip_button.add_theme_stylebox_override("hover", skip_hover)
	_skip_button.add_theme_stylebox_override("pressed", skip_hover)
	_skip_button.pressed.connect(_on_skip_pressed)
	_ui_layer.add_child(_skip_button)


func _on_skip_pressed() -> void:
	if _finished or _elapsed < 0.6:
		return
	finish()


func _input(event: InputEvent) -> void:
	if _finished or _elapsed < 0.6:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			finish()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += delta
	if _elapsed >= TOTAL_DURATION:
		finish()
		return
	_update_shot(_elapsed)


func _update_shot(t: float) -> void:
	var fade_alpha := 0.0

	if t < 6.5:
		# Act 1 (0.0 - 6.5s): Slow moody glide down the dark 100m road
		var u := clampf(t / 6.5, 0.0, 1.0)
		var smooth_u := u * u * (3.0 - 2.0 * u)
		fade_alpha = clampf(1.0 - (t / 1.2), 0.0, 1.0)
		var pos := Vector3(16.0, 1.85, lerpf(-96.0, -46.0, smooth_u))
		var look_pt := Vector3(16.0, 2.2, -8.0)
		_cam.global_position = pos
		_cam.look_at(look_pt, Vector3.UP)
		_cam.rotation.z = sin(t * 1.5) * 0.012
		_light.light_energy = 2.6 if t < 4.5 else (0.5 if int(t * 14.0) % 2 == 0 else 2.0)
		_caption_label.text = "Car broke down two miles back. No signal... Just a house down this road."
		if t > 5.8:
			fade_alpha = clampf((t - 5.8) / 0.7, 0.0, 1.0)

	elif t < 13.0:
		# Act 2 (6.5 - 13.0s): Cautious approach past the gate into the house, then SLAM / blackout
		if t < 7.1:
			fade_alpha = clampf(1.0 - (t - 6.5) / 0.6, 0.0, 1.0)
		if t < 9.8:
			var sub_u := clampf((t - 6.5) / 3.3, 0.0, 1.0)
			var smooth_sub := sub_u * sub_u * (3.0 - 2.0 * sub_u)
			_cam.global_position = Vector3(lerpf(16.0, 14.0, smooth_sub), 1.72, lerpf(-30.0, -13.0, smooth_sub))
			_cam.look_at(Vector3(12.5, 1.9, 4.0), Vector3.UP)
			_light.light_energy = 2.4
		else:
			var sub_u := clampf((t - 9.8) / 3.2, 0.0, 1.0)
			var smooth_sub := sub_u * sub_u * (3.0 - 2.0 * sub_u)
			_cam.global_position = Vector3(11.89, 1.65, lerpf(-3.0, 2.0, smooth_sub))
			_cam.look_at(Vector3(11.89, 1.50, 9.0), Vector3.UP)
			_cam.rotation.z = sin(t * 3.8) * 0.010
			_light.light_energy = 1.9 if t < 11.7 else 0.0

		_caption_label.text = "We grabbed our flashlights and stepped inside to check for help..."

		if t >= 11.75 and not _slam_played:
			_slam_played = true
			if _sfx_player and _sfx_slam:
				_sfx_player.stream = _sfx_slam
				_sfx_player.play()
		if t >= 11.75:
			fade_alpha = clampf((t - 11.75) / 0.55, 0.0, 1.0)
			_caption_label.text = ""

	else:
		# Act 3 (13.0 - 18.5s): Groggy eyes opening from the cellar floor inside the locked cell;
		# ends at floor level so player.gd immediately plays the physical waking-up animation.
		var u := clampf((t - 13.0) / 5.5, 0.0, 1.0)
		var smooth_u := u * u * (3.0 - 2.0 * u)
		fade_alpha = clampf(1.0 - (t - 13.0) / 1.4, 0.0, 1.0)

		var floor_y := spawn_origin.y + 0.25
		_cam.global_position = Vector3(spawn_origin.x, floor_y + smooth_u * 0.04, spawn_origin.z)
		var look_z := spawn_origin.z + (4.5 if spawn_origin.z < 14.2 else -4.5)
		var look_dir := Vector3(spawn_origin.x + 0.3, floor_y + 0.22 + smooth_u * 0.12, look_z)
		_cam.look_at(look_dir, Vector3.UP)
		_cam.rotation.z = lerpf(deg_to_rad(20.0), deg_to_rad(14.0), smooth_u) + sin(t * 2.5) * 0.016
		_light.light_energy = lerpf(0.22, 0.48, smooth_u)

		if enemy_reveal_mode == "immediate":
			_caption_label.text = "The cells are locked. She is already awake."
			if not _hum_played and _sfx_player and _sfx_hum:
				_hum_played = true
				_sfx_player.stream = _sfx_hum
				_sfx_player.volume_db = -8.0
				_sfx_player.play()
		else:
			_caption_label.text = "The cells are locked. Something else is in here with us..."

	_fade_rect.color.a = fade_alpha


func finish() -> void:
	if _finished:
		return
	_finished = true
	if _cam:
		_cam.current = false
	if _sfx_player and _sfx_player.playing:
		_sfx_player.stop()
	cutscene_finished.emit()
	queue_free()
