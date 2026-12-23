class_name CellarDoor
extends StaticBody3D

## Lockable hinged iron-bar holding-cell door for the underground BasementCellar.
## Starts locked (`is_locked = true`) with a visible brass padlock.
## Players must pick the 3-pin lock via an interactive timing minigame to unlock it.

var door_width: float = 1.40
var door_height: float = 2.38
var swing_dir: float = 1.0  # +1.0 swings North (-Z), -1.0 swings South (+Z)
var cell_index: int = -1

var is_locked: bool = true
var is_open: bool = false

var _padlock_node: Node3D = null
var _col_shape: CollisionShape3D = null
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_rattle: AudioStreamWAV = null
var _sfx_pin_set: AudioStreamWAV = null
var _sfx_unlock: AudioStreamWAV = null
static var _cached_sfx_clanks: Dictionary = {}

# --- Interactive 3-Pin Lockpick Minigame State ---
const MAX_PINS: int = 3
var _picking_actor: Node = null
var _ui_layer: CanvasLayer = null
var _title_label: Label = null
var _status_label: Label = null
var _pin_pips: Array[ColorRect] = []
var _ring_ctrl: Control = null
var _pins_set: int = 0
var _needle_t: float = 0.0
var _needle_dir: float = 1.0
var _zone_center: float = 0.5
var _zone_half_w: float = 0.11
var _lockpick_cooldown: float = 0.0
var _ui_sfx_player: AudioStreamPlayer = null


func setup(width: float, height: float, swing_sign: float, iron_mat: Material, brass_mat: Material) -> void:
	door_width = width
	door_height = height
	swing_dir = swing_sign
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	_col_shape = CollisionShape3D.new()
	_col_shape.name = "CollisionShape3D"
	var bs := BoxShape3D.new()
	bs.size = Vector3(door_width, door_height, 0.10)
	_col_shape.shape = bs
	_col_shape.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	add_child(_col_shape)

	var bar_thick := 0.055
	var inner_w := door_width - bar_thick * 2.0
	_add_bar(Vector3(inner_w, 0.06, 0.06), iron_mat, Vector3(door_width * 0.5, door_height - 0.03, 0.0))
	_add_bar(Vector3(inner_w, 0.06, 0.06), iron_mat, Vector3(door_width * 0.5, 0.04, 0.0))
	_add_bar(Vector3(bar_thick, door_height, 0.06), iron_mat, Vector3(bar_thick * 0.5, door_height * 0.5, 0.0))
	_add_bar(Vector3(bar_thick, door_height, 0.06), iron_mat, Vector3(door_width - bar_thick * 0.5, door_height * 0.5, 0.0))
	_add_bar(Vector3(inner_w, 0.045, 0.055), iron_mat, Vector3(door_width * 0.5, 1.05, 0.0))

	var n_bars := maxi(4, int(round(door_width / 0.24)))
	for i in range(1, n_bars):
		var bx := (float(i) / float(n_bars)) * door_width
		_add_bar(Vector3(0.034, door_height - 0.12, 0.034), iron_mat, Vector3(bx, door_height * 0.5, 0.0))

	var plate_x := door_width - 0.12
	_add_bar(Vector3(0.16, 0.22, 0.075), iron_mat, Vector3(plate_x, 1.06, 0.0))

	_padlock_node = Node3D.new()
	_padlock_node.name = "Padlock"
	_padlock_node.position = Vector3(plate_x, 0.96, 0.0)
	add_child(_padlock_node)

	var lock_body := _add_bar_to(_padlock_node, Vector3(0.075, 0.095, 0.115), brass_mat, Vector3.ZERO)
	lock_body.name = "LockBody"
	_add_bar_to(_padlock_node, Vector3(0.016, 0.035, 0.09), iron_mat, Vector3(-0.022, 0.065, 0.0))
	_add_bar_to(_padlock_node, Vector3(0.016, 0.035, 0.09), iron_mat, Vector3(0.022, 0.065, 0.0))
	_add_bar_to(_padlock_node, Vector3(0.060, 0.016, 0.09), iron_mat, Vector3(0.0, 0.090, 0.0))

	_sfx_rattle = _synth_clank(185.0, 0.14)
	_sfx_pin_set = _synth_clank(480.0, 0.11)
	_sfx_unlock = _synth_clank(340.0, 0.24)

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "DoorSfx"
	_sfx_player.position = Vector3(plate_x, 1.06, 0.0)
	_sfx_player.unit_size = 4.5
	_sfx_player.max_distance = 16.0
	_sfx_player.volume_db = 2.0
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	if is_locked:
		return "LOCKED CELL DOOR, Lockpick"
	return "Close Cell Door" if is_open else "Open Cell Door"


func get_interact_prompt_for(actor: Node) -> String:
	if is_locked:
		if _actor_needs_flashlight(actor):
			return ""
		if _is_actor_inside_cell(actor):
			if _has_unpicked_cell_flashlight():
				return ""
		else:
			var occupant := _get_occupant_inside_cell(actor)
			if occupant == null:
				return ""
			if _actor_needs_flashlight(occupant) or _has_unpicked_cell_flashlight():
				return ""
	return get_interact_prompt()


func _get_resolved_cell_index() -> int:
	if cell_index >= 0:
		return cell_index
	var n_str := str(name)
	if n_str.begins_with("CellDoor_"):
		return int(n_str.trim_prefix("CellDoor_")) - 1
	return -1


func _is_actor_inside_cell(actor: Node) -> bool:
	if actor == null or not (actor is Node3D):
		return false
	var pos: Vector3 = (actor as Node3D).global_position
	var door_pos: Vector3 = global_position
	var inside_z: bool = (pos.z < door_pos.z - 0.05) if swing_dir > 0.0 else (pos.z > door_pos.z + 0.05)
	var inside_x: bool = (pos.x >= door_pos.x - 2.35) and (pos.x <= door_pos.x + door_width + 0.25)
	return inside_z and inside_x


func _has_unpicked_cell_flashlight() -> bool:
	var c_idx := _get_resolved_cell_index()
	if c_idx < 0 or get_parent() == null:
		return false
	var pickup := get_parent().get_node_or_null("CellFlashlight_%d" % c_idx)
	return pickup != null and is_instance_valid(pickup) and not pickup.is_queued_for_deletion() and not bool(pickup.get("_consumed"))


func _get_occupant_inside_cell(exclude_actor: Node = null) -> Node:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("players"):
		if not is_instance_valid(p) or p.is_queued_for_deletion() or p == exclude_actor:
			continue
		if p.get("life_state") != null and int(p.get("life_state")) == 2:
			continue
		if _is_actor_inside_cell(p):
			return p
	return null


func _actor_needs_flashlight(actor: Node) -> bool:
	if actor == null:
		return false
	var enabled_by_host := bool(actor.get("flashlight_enabled_by_host"))
	var f_mode := str(actor.get("flashlight_mode"))
	if not enabled_by_host or f_mode == "disabled":
		return false
	return not bool(actor.get("has_flashlight"))


func interact(actor: Node = null) -> void:
	if is_locked:
		if actor == null or not actor.is_multiplayer_authority():
			return
		if _actor_needs_flashlight(actor):
			_play_sfx(_sfx_rattle, randf_range(0.92, 1.06))
			_jiggle_door()
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("Too dark to pick the lock, pick up your flashlight first!")
			return
		if _is_actor_inside_cell(actor):
			if _has_unpicked_cell_flashlight():
				_play_sfx(_sfx_rattle, randf_range(0.92, 1.06))
				_jiggle_door()
				if actor.has_method("play_door_reach_anim"):
					actor.play_door_reach_anim(true)
				if actor.has_method("show_hint_notice"):
					actor.show_hint_notice("Too dark to pick the lock, pick up your flashlight first!")
				return
		else:
			var occupant := _get_occupant_inside_cell(actor)
			if occupant == null:
				_play_sfx(_sfx_rattle, randf_range(0.92, 1.06))
				_jiggle_door()
				if actor.has_method("play_door_reach_anim"):
					actor.play_door_reach_anim(true)
				if actor.has_method("show_hint_notice"):
					actor.show_hint_notice("This cell is empty.")
				return
			if _actor_needs_flashlight(occupant) or _has_unpicked_cell_flashlight():
				_play_sfx(_sfx_rattle, randf_range(0.92, 1.06))
				_jiggle_door()
				if actor.has_method("play_door_reach_anim"):
					actor.play_door_reach_anim(true)
				var occ_name: String = str(occupant.get("player_name")) if occupant.get("player_name") != null else "the player inside"
				if actor.has_method("show_hint_notice"):
					actor.show_hint_notice("Wait for %s to pick up their flashlight first!" % occ_name)
				return
		if _ui_layer != null and is_instance_valid(_ui_layer):
			return
		_open_lockpick_ui(actor)
		return

	if actor and actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	if actor and actor.get("noise_impulse") != null and actor.get("noise_level") != null:
		actor.noise_impulse = clampf(float(actor.noise_impulse) + 0.18, 0.0, 1.0)
		actor.noise_level = clampf(float(actor.noise_level) + 0.18, 0.0, 1.0)

	var mp := get_tree().get_multiplayer()
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_apply_toggle_open()


@rpc("any_peer", "call_local", "reliable")
func _rpc_unlock_and_open() -> void:
	_apply_unlock_and_open()


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_open() -> void:
	_apply_toggle_open()


@rpc("any_peer", "call_local", "unreliable")
func _rpc_lock_rattle() -> void:
	_play_sfx(_sfx_rattle, randf_range(0.90, 1.08))
	_jiggle_door()


func _apply_unlock_and_open() -> void:
	is_locked = false
	if _padlock_node and is_instance_valid(_padlock_node):
		_padlock_node.visible = false
	_play_sfx(_sfx_unlock, 1.0)
	_set_open(true)


func open_for_enemy() -> void:
	if is_locked or is_open:
		return
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_apply_toggle_open()


func _apply_toggle_open() -> void:
	if is_locked:
		return
	_play_sfx(_sfx_rattle, 0.85 if is_open else 1.05)
	_set_open(not is_open)


func _set_open(open_state: bool) -> void:
	is_open = open_state
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = true
	_tween = create_tween()
	var target_rot_y := swing_dir * deg_to_rad(94.0) if is_open else 0.0
	_tween.tween_property(self, "rotation:y", target_rot_y, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		if _col_shape and is_instance_valid(_col_shape):
			_col_shape.disabled = false
	)


func close_for_new_day() -> void:
	# Keep unlocked doors unlocked; just snap them closed for the new day.
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	is_open = false
	rotation.y = 0.0
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = false


func _jiggle_door() -> void:
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	_tween = create_tween()
	var nudge := swing_dir * deg_to_rad(3.5)
	_tween.tween_property(self, "rotation:y", nudge, 0.07)
	_tween.tween_property(self, "rotation:y", 0.0, 0.11)


func _open_lockpick_ui(actor: Node) -> void:
	_picking_actor = actor
	var lock_pos: Vector3 = _padlock_node.global_position if (_padlock_node and is_instance_valid(_padlock_node)) else to_global(Vector3(door_width - 0.12, 0.96, 0.0))
	var door_normal: Vector3 = global_transform.basis.z
	door_normal.y = 0.0
	door_normal = door_normal.normalized() if door_normal.length_squared() > 0.001 else Vector3.BACK
	var actor_pos: Vector3 = (actor as Node3D).global_position if actor is Node3D else lock_pos
	var side_sign: float = 1.0 if (actor_pos - lock_pos).dot(door_normal) >= 0.0 else -1.0
	var stand_pos: Vector3 = to_global(Vector3(door_width - 0.26, 0.0, side_sign * 0.54))
	stand_pos.y = actor_pos.y
	if actor.has_method("set_lockpicking"):
		actor.set_lockpicking(true, lock_pos, stand_pos)

	_pins_set = 0
	_needle_t = 0.15
	_needle_dir = 1.0
	_lockpick_cooldown = 0.15

	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "LockpickUI"
	_ui_layer.layer = 35
	add_child(_ui_layer)

	_ui_sfx_player = AudioStreamPlayer.new()
	_ui_sfx_player.volume_db = -3.0
	_ui_layer.add_child(_ui_sfx_player)

	var is_touch: bool = false
	if actor != null and actor.has_method("_is_mobile_profile"):
		is_touch = bool(actor._is_mobile_profile())
	else:
		var net := get_node_or_null("/root/NetworkManager")
		if net and net.has_method("is_mobile_ui"):
			is_touch = bool(net.is_mobile_ui())
		else:
			is_touch = OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios")

	# Semi-transparent dark backdrop so the player's crouched hands-to-lock animation stays visible behind the tumbler ring
	var backdrop := ColorRect.new()
	backdrop.name = "LockpickFocusBackdrop"
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.025, 0.035, 0.36)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and ev.pressed:
			_attempt_pick_pin()
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_attempt_pick_pin()
	)
	_ui_layer.add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14 if is_touch else 11)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "LOCKPICK (0 / 3)"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 28 if is_touch else 16)
	_title_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.88))
	_title_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_title_label.add_theme_constant_override("outline_size", 4)
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_title_label)

	var pip_row := HBoxContainer.new()
	pip_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pip_row.add_theme_constant_override("separation", 14 if is_touch else 12)
	pip_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(pip_row)
	_pin_pips.clear()
	for idx in range(MAX_PINS):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(44, 8) if is_touch else Vector2(36, 6)
		pip.color = Color(0.20, 0.22, 0.25, 0.72)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pip_row.add_child(pip)
		_pin_pips.append(pip)

	# Circular 360-degree tumbler ring (center stays transparent)
	var ring_wrap := CenterContainer.new()
	ring_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(ring_wrap)
	_ring_ctrl = Control.new()
	_ring_ctrl.custom_minimum_size = Vector2(264, 264) if is_touch else Vector2(224, 224)
	_ring_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring_ctrl.draw.connect(_on_ring_draw)
	ring_wrap.add_child(_ring_ctrl)

	_status_label = Label.new()
	_status_label.text = "TAP ANYWHERE WHEN NEEDLE HITS TARGET" if is_touch else "LEFT-CLICK or PRESS [SPACE] / [E] ON TARGET"
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 23 if is_touch else 13)
	_status_label.add_theme_color_override("font_color", Color(0.72, 0.75, 0.78))
	_status_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
	_status_label.add_theme_constant_override("outline_size", 4)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(_status_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 18 if is_touch else 14)
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(btn_row)

	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.05, 0.06, 0.08, 0.85)
	btn_sb.border_color = Color(0.85, 0.88, 0.92, 0.90)
	btn_sb.set_border_width_all(1)
	btn_sb.set_corner_radius_all(6 if is_touch else 4)

	var cancel_btn := Button.new()
	cancel_btn.text = "STEP BACK" if is_touch else "STEP BACK [RIGHT-CLICK]"
	cancel_btn.custom_minimum_size = Vector2(220, 60) if is_touch else Vector2(150, 36)
	cancel_btn.add_theme_font_size_override("font_size", 22 if is_touch else 14)
	cancel_btn.add_theme_stylebox_override("normal", btn_sb)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.pressed.connect(_close_lockpick_ui)
	btn_row.add_child(cancel_btn)

	_configure_pin_target()
	_refresh_pin_pips()
	set_process(true)
	set_process_input(true)


func _configure_pin_target() -> void:
	# Tighter angular sweet spot and faster circular sweep for each successive pin
	var half_widths := [0.105, 0.078, 0.058]
	_zone_half_w = half_widths[mini(_pins_set, MAX_PINS - 1)]
	_zone_center = randf()
	if _ring_ctrl and is_instance_valid(_ring_ctrl):
		_ring_ctrl.queue_redraw()


func _on_ring_draw() -> void:
	if not _ring_ctrl:
		return
	var c := _ring_ctrl.size * 0.5
	var r := minf(c.x, c.y) - 20.0

	# Translucent monochrome circular tumbler track
	_ring_ctrl.draw_arc(c, r, 0.0, TAU, 72, Color(0.05, 0.06, 0.08, 0.60), 16.0, true)
	_ring_ctrl.draw_arc(c, r + 8.0, 0.0, TAU, 72, Color(0.36, 0.40, 0.44, 0.48), 1.5, true)
	_ring_ctrl.draw_arc(c, r - 8.0, 0.0, TAU, 72, Color(0.36, 0.40, 0.44, 0.35), 1.5, true)

	# Muted pale-ash sweet-spot arc around the ring
	var z_start := (_zone_center - _zone_half_w) * TAU - PI * 0.5
	var z_end := (_zone_center + _zone_half_w) * TAU - PI * 0.5
	_ring_ctrl.draw_arc(c, r, z_start, z_end, 32, Color(0.68, 0.74, 0.72, 0.80), 14.0, true)

	# Rotating bone-white pick needle across the circular track
	var n_ang := _needle_t * TAU - PI * 0.5
	var dir_v := Vector2(cos(n_ang), sin(n_ang))
	var p_in := c + dir_v * (r - 12.0)
	var p_out := c + dir_v * (r + 12.0)
	_ring_ctrl.draw_line(p_in, p_out, Color(0.92, 0.94, 0.96, 0.98), 4.0, true)
	_ring_ctrl.draw_circle(c + dir_v * r, 3.8, Color(0.96, 0.97, 0.98, 1.0))


func _refresh_pin_pips() -> void:
	for i in range(_pin_pips.size()):
		if i < _pins_set:
			_pin_pips[i].color = Color(0.84, 0.87, 0.89, 0.92)
		elif i == _pins_set:
			_pin_pips[i].color = Color(0.54, 0.58, 0.62, 0.88)
		else:
			_pin_pips[i].color = Color(0.20, 0.22, 0.25, 0.72)
	if _title_label:
		_title_label.text = "LOCKPICK (%d / %d)" % [_pins_set, MAX_PINS]


func _process(delta: float) -> void:
	if _ui_layer == null or not is_instance_valid(_ui_layer):
		set_process(false)
		return
	if _picking_actor == null or not is_instance_valid(_picking_actor) or not is_locked:
		_close_lockpick_ui()
		return
	if _lockpick_cooldown > 0.0:
		_lockpick_cooldown = maxf(0.0, _lockpick_cooldown - delta)

	var speeds := [0.58, 0.74, 0.92]  # Revolutions per second around the ring
	var spd: float = speeds[mini(_pins_set, MAX_PINS - 1)]
	_needle_t = fposmod(_needle_t + _needle_dir * spd * delta, 1.0)
	if _ring_ctrl and is_instance_valid(_ring_ctrl):
		_ring_ctrl.queue_redraw()


func _input(event: InputEvent) -> void:
	if _ui_layer == null or not is_instance_valid(_ui_layer):
		return
	if _picking_actor != null and is_instance_valid(_picking_actor):
		var mc: Node = _picking_actor.get("mobile_controls")
		if mc and mc.has_method("is_menu_open") and mc.is_menu_open():
			return
	if event is InputEventMouseButton and event.pressed and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_attempt_pick_pin()
			get_viewport().set_input_as_handled()
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_close_lockpick_ui()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_BACKSPACE:
			_close_lockpick_ui()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_SPACE or event.is_action_pressed("interact"):
			_attempt_pick_pin()
			get_viewport().set_input_as_handled()
			return


func _attempt_pick_pin() -> void:
	if _lockpick_cooldown > 0.0 or not is_locked:
		return
	_lockpick_cooldown = 0.22

	if absf(wrapf(_needle_t - _zone_center, -0.5, 0.5)) <= _zone_half_w:
		_pins_set += 1
		_needle_dir *= -1.0
		if _ui_sfx_player and _sfx_pin_set:
			_ui_sfx_player.stream = _sfx_pin_set
			_ui_sfx_player.pitch_scale = 0.95 + float(_pins_set) * 0.08
			_ui_sfx_player.play()
		if _pins_set >= MAX_PINS:
			_close_lockpick_ui()
			var mp := get_tree().get_multiplayer()
			if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
				_rpc_unlock_and_open.rpc()
			else:
				_apply_unlock_and_open()
			return
		if _status_label:
			_status_label.text = "Pin %d set, keep steady..." % _pins_set
			_status_label.add_theme_color_override("font_color", Color(0.84, 0.87, 0.89))
		_configure_pin_target()
		_refresh_pin_pips()
	else:
		# Failed attempt resets 1 pin & emits audible metallic rattle
		_pins_set = maxi(0, _pins_set - 1)
		if _picking_actor and _picking_actor.get("noise_impulse") != null and _picking_actor.get("noise_level") != null:
			_picking_actor.noise_impulse = clampf(float(_picking_actor.noise_impulse) + 0.42, 0.0, 1.0)
			_picking_actor.noise_level = clampf(float(_picking_actor.noise_level) + 0.42, 0.0, 1.0)
		var mp := get_tree().get_multiplayer()
		if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
			_rpc_lock_rattle.rpc()
		else:
			_play_sfx(_sfx_rattle, randf_range(0.90, 1.08))
			_jiggle_door()
		if _status_label:
			_status_label.text = "Lock slipped, time the target arc"
			_status_label.add_theme_color_override("font_color", Color(0.70, 0.56, 0.56))
		_configure_pin_target()
		_refresh_pin_pips()


func _close_lockpick_ui() -> void:
	set_process(false)
	set_process_input(false)
	if _ui_layer and is_instance_valid(_ui_layer):
		_ui_layer.queue_free()
	_ui_layer = null
	_ring_ctrl = null
	_pin_pips.clear()
	if _picking_actor and is_instance_valid(_picking_actor) and _picking_actor.has_method("set_lockpicking"):
		_picking_actor.set_lockpicking(false)
	_picking_actor = null


func _play_sfx(stream: AudioStream, pitch: float) -> void:
	if _sfx_player and stream:
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()


func _add_bar(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	return _add_bar_to(self, sz, mat, pos)


func _add_bar_to(parent_node: Node3D, sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent_node.add_child(mi)
	return mi


func _synth_clank(base_freq: float, dur: float) -> AudioStreamWAV:
	var key := "%d_%.2f" % [int(roundf(base_freq)), dur]
	if _cached_sfx_clanks.has(key):
		return _cached_sfx_clanks[key]
	var mix_rate := 22050
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := exp(-t * (16.0 / maxf(dur, 0.05)))
		var sig := (sin(TAU * base_freq * t) * 0.55 + sin(TAU * base_freq * 2.37 * t) * 0.30 + sin(TAU * base_freq * 4.1 * t) * 0.15) * env * 0.55
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_clanks[key] = wav
	return wav
