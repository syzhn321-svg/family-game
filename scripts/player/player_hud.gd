extends RefCounted

## Handles player HUD overlays: hint notices, flashlight pickup tooltips,
## sketchy battery icon, noise waveform indicator, single inventory slot,
## and interact prompt layout restoration.

const SKETCHY_BATTERY_ICON_SCRIPT := preload("res://scripts/sketchy_battery_icon.gd")
const TOOLTIP_DISMISS_GRACE_MSEC: int = 700

var p: CharacterBody3D = null

# --- Noise Waveform HUD State ---
var _noise_wave_bars: Array[ColorRect] = []
var _noise_visual_level: float = 0.0
var _noise_wave_alpha: float = 0.0
var _noise_wave_t: float = 0.0

# --- Flashlight Battery HUD State ---
var _flash_hud_root: Control = null
var _flash_battery_icon: Control = null

# --- Inventory Slot HUD State ---
var _hotbar_root: Control = null
var _last_hotbar_slot_sz: float = -1.0
var _item_slot_btn: Button = null
var _item_slot_label: Label = null
var _slot_corner_rects: Array[ColorRect] = []


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	_noise_wave_bars.clear()
	_slot_corner_rects.clear()
	_flash_hud_root = null
	_flash_battery_icon = null
	_hotbar_root = null
	_item_slot_btn = null
	_item_slot_label = null
	p = null


func show_hint_notice(msg: String) -> void:
	if p == null or not p.is_multiplayer_authority() or p.is_tooltip_open:
		return
	if p._tooltip_layer and is_instance_valid(p._tooltip_layer):
		p._tooltip_layer.queue_free()
		p._tooltip_layer = null

	var layer := CanvasLayer.new()
	layer.name = "FlashlightTooltipLayer"
	layer.layer = 30
	p.add_child(layer)
	p._tooltip_layer = layer

	var is_touch: bool = p._is_mobile_profile()
	var lbl := Label.new()
	lbl.text = msg
	lbl.anchor_left = 0.12 if is_touch else 0.20
	lbl.anchor_right = 0.88 if is_touch else 0.80
	lbl.anchor_top = 0.63
	lbl.anchor_bottom = 0.73
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 23 if is_touch else 13)
	lbl.add_theme_color_override("font_color", Color(0.78, 0.80, 0.82))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	lbl.add_theme_constant_override("outline_size", 5 if is_touch else 3)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(lbl)

	var tw := p.create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func() -> void:
		if p != null and not p.is_tooltip_open and p._tooltip_layer and is_instance_valid(p._tooltip_layer):
			p._tooltip_layer.queue_free()
			p._tooltip_layer = null
	)


func close_flashlight_tooltip(force_close: bool = false) -> void:
	if p == null:
		return
	if force_close:
		p._queued_tooltip_pages.clear()
	elif not p._queued_tooltip_pages.is_empty():
		var next_page: Dictionary = p._queued_tooltip_pages.pop_front()
		display_tooltip_page(next_page)
		return
	p.is_tooltip_open = false
	if p._tooltip_layer and is_instance_valid(p._tooltip_layer):
		p._tooltip_layer.queue_free()
		p._tooltip_layer = null
	if p.is_multiplayer_authority():
		var menu_open: bool = p.mobile_controls != null and p.mobile_controls.has_method("is_menu_open") and p.mobile_controls.is_menu_open()
		if not p.is_in_cutscene and not p.is_lockpicking and not p._is_mobile_profile() and not menu_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func show_flashlight_tooltip(mode: String) -> void:
	if p == null or not p.is_multiplayer_authority():
		return
	p._queued_tooltip_pages.clear()

	var is_touch: bool = p._is_mobile_profile()
	var light_action := "Tap LIGHT" if is_touch else "Left-Click or press [F]"
	var crank_action := "Hold CRANK" if is_touch else "Hold [C] or [R]"

	var title_txt := "STANDARD TORCH"
	var desc_txt := "%s to toggle your beam.\nUnlimited power, switch off when hiding." % light_action
	match mode.to_lower():
		"battery":
			title_txt = "BATTERY FLASHLIGHT"
			desc_txt = "%s to toggle a focused beam.\nBattery drains over time, turn off when hiding." % light_action
		"crank":
			title_txt = "HAND-CRANK DYNAMO"
			desc_txt = "%s to toggle light.\n%s to wind and recharge (makes loud noise)." % [light_action, crank_action]
		"lantern":
			title_txt = "KEROSENE LANTERN"
			desc_txt = "%s for a 360 degree glow with infinite fuel.\nIlluminates the room, but makes you easy to spot." % light_action
		"uv":
			title_txt = "UV BLACKLIGHT"
			desc_txt = "%s to shine ultraviolet light.\nInfinite charge, reveals hidden paranormal traces." % light_action

	if not is_touch:
		p._queued_tooltip_pages.append({
			"title": "FLASHLIGHT & INVENTORY CONTROLS",
			"desc": "Left-Click or press [F] to toggle your light while holding it.\nPress [TAB] or [Q] to switch between your flashlight and inventory slot.",
			"page_tag": "2 / 2",
		})

	display_tooltip_page({
		"title": title_txt,
		"desc": desc_txt,
		"page_tag": "" if is_touch else "1 / 2",
	})


func display_tooltip_page(page: Dictionary) -> void:
	if p == null:
		return
	if p._tooltip_layer and is_instance_valid(p._tooltip_layer):
		p._tooltip_layer.queue_free()
		p._tooltip_layer = null

	var is_touch: bool = p._is_mobile_profile()
	p.is_tooltip_open = true
	p._tooltip_opened_msec = Time.get_ticks_msec()
	if not is_touch:
		var menu_open: bool = p.mobile_controls != null and p.mobile_controls.has_method("is_menu_open") and p.mobile_controls.is_menu_open()
		if not menu_open:
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if p.crosshair_ring:
		p.crosshair_ring.visible = false
	if p.crosshair_dot:
		p.crosshair_dot.visible = false
	p.set_action_progress(false, 0.0)
	if p.interact_prompt_label:
		p.interact_prompt_label.visible = false

	var layer := CanvasLayer.new()
	layer.name = "FlashlightTooltipLayer"
	layer.layer = 30
	p.add_child(layer)
	p._tooltip_layer = layer

	var scrim := ColorRect.new()
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.0, 0.0, 0.0, 0.58)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(scrim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(center)

	var panel := Panel.new()
	panel.name = "TooltipModalPanel"
	panel.custom_minimum_size = Vector2(860, 380) if is_touch else Vector2(580, 260)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.03, 0.03, 0.96)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.28)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(0)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var header_row := HBoxContainer.new()
	header_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_row.add_theme_constant_override("separation", 12)
	vbox.add_child(header_row)

	var header := Label.new()
	header.text = str(page.get("title", ""))
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_font_size_override("font_size", 28 if is_touch else 19)
	header.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	header_row.add_child(header)

	var page_tag := str(page.get("page_tag", ""))
	if not page_tag.is_empty():
		var page_lbl := Label.new()
		page_lbl.text = page_tag
		page_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		page_lbl.add_theme_font_size_override("font_size", 18 if is_touch else 13)
		page_lbl.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62, 0.92))
		header_row.add_child(page_lbl)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0, 2)
	divider.color = Color(1.0, 1.0, 1.0, 0.78)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(divider)

	var body := Label.new()
	body.text = str(page.get("desc", ""))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("font_size", 24 if is_touch else 15)
	body.add_theme_color_override("font_color", Color(0.88, 0.88, 0.88, 0.96))
	vbox.add_child(body)

	var sub_rule := ColorRect.new()
	sub_rule.custom_minimum_size = Vector2(0, 1)
	sub_rule.color = Color(1.0, 1.0, 1.0, 0.18)
	sub_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(sub_rule)

	var hint_lbl := Label.new()
	hint_lbl.text = "Tap anywhere to continue" if is_touch else "Click anywhere or press any key to continue"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_font_size_override("font_size", 19 if is_touch else 12)
	hint_lbl.add_theme_color_override("font_color", Color(0.68, 0.68, 0.68, 0.90))
	vbox.add_child(hint_lbl)


func apply_hud_size_preset(preset: String) -> void:
	if p == null:
		return
	if preset not in ["Small", "Normal", "Large"]:
		preset = "Normal"
	p._hud_size_preset = preset
	if p.is_inside_tree():
		update_flashlight_hud(0.0)
		update_inventory_hud()


func ensure_flashlight_hud() -> void:
	if p == null or not p.is_multiplayer_authority() or not p.flashlight_hud or not is_instance_valid(p.flashlight_hud):
		return
	if _flash_hud_root and is_instance_valid(_flash_hud_root):
		return

	var net := p.get_node_or_null("/root/NetworkManager")
	if net and net.get("local_settings") != null:
		var saved_preset := str(net.local_settings.get("touch_size", "Normal"))
		if saved_preset in ["Small", "Normal", "Large"]:
			p._hud_size_preset = saved_preset

	_flash_hud_root = Control.new()
	_flash_hud_root.name = "FlashlightBatteryRoot"
	_flash_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash_hud_root.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	p.flashlight_hud.add_child(_flash_hud_root)

	_flash_battery_icon = SKETCHY_BATTERY_ICON_SCRIPT.new()
	_flash_battery_icon.name = "SketchyBatteryIcon"
	_flash_battery_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash_hud_root.add_child(_flash_battery_icon)


func update_flashlight_hud(_delta: float) -> void:
	if p == null or not p.is_multiplayer_authority() or not p.flashlight_hud:
		return

	var src: Node = p
	if p.life_state == p.LifeState.DEAD:
		if p._spectate_target and is_instance_valid(p._spectate_target) and int(p._spectate_target.get("life_state")) == p.LifeState.ALIVE:
			src = p._spectate_target
		else:
			p.flashlight_hud.visible = false
			return
	elif p.is_in_cutscene or p.wake_state != p.WakeState.AWAKE or p.is_lockpicking:
		p.flashlight_hud.visible = false
		return

	var hud_has_light: bool = bool(src.get("has_flashlight"))
	var hud_enabled: bool = (src.get("flashlight_enabled_by_host") != false)
	var hud_mode: String = str(src.get("flashlight_mode"))
	if not hud_has_light or not hud_enabled or not p._is_draining_flashlight_mode(hud_mode):
		p.flashlight_hud.visible = false
		return

	ensure_flashlight_hud()
	if not _flash_hud_root or not is_instance_valid(_flash_hud_root):
		p.flashlight_hud.visible = false
		return

	p.flashlight_hud.visible = true

	var is_spectating: bool = (src != p)
	var is_touch: bool = p._is_mobile_profile()
	if is_touch and not is_spectating:
		var w: float = 114.0
		var h: float = 54.0
		var margin_r: float = 22.0
		var margin_t: float = 26.0
		match p._hud_size_preset:
			"Small":
				w = 88.0
				h = 42.0
				margin_r = 18.0
				margin_t = 24.0
			"Large":
				w = 140.0
				h = 66.0
				margin_r = 24.0
				margin_t = 28.0
		_flash_hud_root.anchor_left = 1.0
		_flash_hud_root.anchor_right = 1.0
		_flash_hud_root.anchor_top = 0.0
		_flash_hud_root.anchor_bottom = 0.0
		_flash_hud_root.offset_left = -(margin_r + w)
		_flash_hud_root.offset_right = -margin_r
		_flash_hud_root.offset_top = margin_t
		_flash_hud_root.offset_bottom = margin_t + h
	else:
		var w: float = 96.0
		var h: float = 44.0
		var margin_r: float = 20.0
		var margin_b: float = 20.0
		_flash_hud_root.anchor_left = 1.0
		_flash_hud_root.anchor_right = 1.0
		_flash_hud_root.anchor_top = 1.0
		_flash_hud_root.anchor_bottom = 1.0
		_flash_hud_root.offset_left = -(margin_r + w)
		_flash_hud_root.offset_right = -margin_r
		_flash_hud_root.offset_top = -(margin_b + h)
		_flash_hud_root.offset_bottom = -margin_b

	var hud_is_on: bool = bool(src.get("flashlight_is_on"))
	var hud_slot_light: bool = (int(src.get("active_slot")) == p.HotbarSlot.FLASHLIGHT)
	var hud_batt: float = clampf(float(src.get("flashlight_battery")), 0.0, 100.0)
	var hud_cranking: bool = bool(src.get("is_cranking"))
	if _flash_battery_icon and is_instance_valid(_flash_battery_icon) and _flash_battery_icon.has_method("set_battery_state"):
		_flash_battery_icon.set_battery_state(hud_batt, hud_is_on and hud_slot_light, hud_cranking)


func ensure_noise_waveform_bars() -> void:
	if p == null or not p.noise_waveform or not is_instance_valid(p.noise_waveform):
		return
	if _noise_wave_bars.size() == 5 and is_instance_valid(_noise_wave_bars[0]):
		return
	_noise_wave_bars.clear()
	for child in p.noise_waveform.get_children():
		child.queue_free()
	for i in range(5):
		var bar := ColorRect.new()
		bar.name = "WaveBar_%d" % i
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = Color(0.45, 0.85, 0.68, 0.92)
		bar.position = Vector2(float(i) * 6.0, 9.0)
		bar.size = Vector2(3.0, 2.0)
		p.noise_waveform.add_child(bar)
		_noise_wave_bars.append(bar)


func update_noise_hud(delta: float) -> void:
	if p == null:
		return
	if not p.is_multiplayer_authority() or not p.is_inside_tree() or p.life_state != p.LifeState.ALIVE:
		if p.noise_waveform and is_instance_valid(p.noise_waveform):
			p.noise_waveform.visible = false
		return

	if not p.noise_waveform or not is_instance_valid(p.noise_waveform):
		return

	ensure_noise_waveform_bars()
	if _noise_wave_bars.size() < 5:
		return

	var target_level: float = clampf(p.noise_level, 0.0, 1.0)
	var rise_rate: float = delta * (20.0 if target_level >= _noise_visual_level else 10.0)
	_noise_visual_level = lerpf(_noise_visual_level, target_level, clampf(rise_rate, 0.0, 1.0))

	var target_alpha: float = 0.0 if _noise_visual_level < 0.05 else clampf((_noise_visual_level - 0.05) / 0.09, 0.0, 1.0)
	var alpha_rate: float = delta * (16.0 if target_alpha >= _noise_wave_alpha else 4.5)
	_noise_wave_alpha = lerpf(_noise_wave_alpha, target_alpha, clampf(alpha_rate, 0.0, 1.0))
	p.noise_waveform.modulate = Color(1.0, 1.0, 1.0, _noise_wave_alpha)
	p.noise_waveform.visible = _noise_wave_alpha > 0.01

	if not p.noise_waveform.visible:
		return

	_noise_wave_t += delta * lerpf(7.0, 22.0, _noise_visual_level)

	var is_danger: bool = _noise_visual_level >= 0.65
	var bar_color: Color = Color(0.45, 0.85, 0.68, 0.92)
	if is_danger:
		var danger_pulse: float = 0.88 + 0.12 * sin(_noise_wave_t * 1.4)
		bar_color = Color(1.0, 0.24 * danger_pulse, 0.20 * danger_pulse, 1.0)
	elif _noise_visual_level >= 0.30:
		bar_color = Color(0.98, 0.78, 0.28, 0.96)

	var weights: Array[float] = [0.48, 0.82, 1.0, 0.78, 0.45]
	var freqs: Array[float] = [1.15, 1.45, 1.0, 1.65, 1.25]
	var phases: Array[float] = [0.0, 1.35, 2.6, 3.85, 5.1]

	for i in range(5):
		var bar := _noise_wave_bars[i]
		if not is_instance_valid(bar):
			continue
		var wave: float = 0.65 + 0.35 * sin(_noise_wave_t * freqs[i] + phases[i])
		var bar_h: float = clampf(2.0 + _noise_visual_level * 16.0 * weights[i] * wave, 2.0, 18.0)
		var jitter_y: float = sin(_noise_wave_t * 3.1 + float(i) * 2.1) * 0.8 if is_danger else 0.0
		var bar_y: float = clampf((20.0 - bar_h) * 0.5 + jitter_y, 0.0, 20.0 - bar_h)
		bar.color = bar_color
		bar.position = Vector2(float(i) * 6.0, bar_y)
		bar.size = Vector2(3.0, bar_h)


func ensure_inventory_hud() -> void:
	if p == null or not p.is_multiplayer_authority() or not p.crosshair_layer or not is_instance_valid(p.crosshair_layer):
		return
	if _hotbar_root and is_instance_valid(_hotbar_root):
		return

	var net: Node = p._get_net_mgr()
	if net and net.get("local_settings") != null:
		var saved_preset := str(net.local_settings.get("touch_size", "Normal"))
		if saved_preset in ["Small", "Normal", "Large"]:
			p._hud_size_preset = saved_preset
	_last_hotbar_slot_sz = -1.0

	const SLOT_SZ: float = 76.0
	const ARM_LEN: float = 14.0
	const ARM_THICK: float = 2.0

	_hotbar_root = Control.new()
	_hotbar_root.name = "HotbarRoot"
	_hotbar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hotbar_root.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar_root.offset_left = -SLOT_SZ * 0.5
	_hotbar_root.offset_right = SLOT_SZ * 0.5
	_hotbar_root.offset_top = -94.0
	_hotbar_root.offset_bottom = -18.0
	p.crosshair_layer.add_child(_hotbar_root)

	var fb_lbl := Label.new()
	fb_lbl.name = "HotbarFeedback"
	fb_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	fb_lbl.offset_left = -150.0
	fb_lbl.offset_right = 150.0
	fb_lbl.offset_top = -28.0
	fb_lbl.offset_bottom = -4.0
	fb_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fb_lbl.add_theme_font_size_override("font_size", 13)
	fb_lbl.add_theme_color_override("font_color", Color(1.0, 0.65, 0.35))
	fb_lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	fb_lbl.add_theme_constant_override("outline_size", 4)
	fb_lbl.visible = false
	_hotbar_root.add_child(fb_lbl)
	p._hotbar_feedback_label = fb_lbl

	var empty_sb := StyleBoxEmpty.new()
	_item_slot_btn = Button.new()
	_item_slot_btn.name = "ItemSlotBtn"
	_item_slot_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_item_slot_btn.focus_mode = Control.FOCUS_NONE
	_item_slot_btn.add_theme_stylebox_override("normal", empty_sb)
	_item_slot_btn.add_theme_stylebox_override("hover", empty_sb)
	_item_slot_btn.add_theme_stylebox_override("pressed", empty_sb)
	_item_slot_btn.add_theme_stylebox_override("focus", empty_sb)
	_item_slot_btn.pressed.connect(func() -> void:
		if p != null and p.has_carried_item():
			p.select_slot(p.HotbarSlot.ITEM)
	)
	_hotbar_root.add_child(_item_slot_btn)

	# Four upside-down / upright L corners forming a clean square bracket frame
	_slot_corner_rects.clear()
	var corner_specs: Array[Rect2] = [
		Rect2(0.0, 0.0, ARM_LEN, ARM_THICK),
		Rect2(0.0, 0.0, ARM_THICK, ARM_LEN),
		Rect2(SLOT_SZ - ARM_LEN, 0.0, ARM_LEN, ARM_THICK),
		Rect2(SLOT_SZ - ARM_THICK, 0.0, ARM_THICK, ARM_LEN),
		Rect2(0.0, SLOT_SZ - ARM_THICK, ARM_LEN, ARM_THICK),
		Rect2(0.0, SLOT_SZ - ARM_LEN, ARM_THICK, ARM_LEN),
		Rect2(SLOT_SZ - ARM_LEN, SLOT_SZ - ARM_THICK, ARM_LEN, ARM_THICK),
		Rect2(SLOT_SZ - ARM_THICK, SLOT_SZ - ARM_LEN, ARM_THICK, ARM_LEN),
	]
	for spec in corner_specs:
		var cr := ColorRect.new()
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.position = spec.position
		cr.size = spec.size
		cr.color = Color(0.68, 0.70, 0.75, 0.34)
		_item_slot_btn.add_child(cr)
		_slot_corner_rects.append(cr)

	_item_slot_label = Label.new()
	_item_slot_label.name = "ItemSlotLabel"
	_item_slot_label.position = Vector2(6.0, 6.0)
	_item_slot_label.size = Vector2(SLOT_SZ - 12.0, SLOT_SZ - 12.0)
	_item_slot_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_item_slot_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_slot_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_item_slot_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_item_slot_label.add_theme_font_size_override("font_size", 12)
	_item_slot_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
	_item_slot_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
	_item_slot_label.add_theme_constant_override("outline_size", 3)
	_item_slot_btn.add_child(_item_slot_label)


func style_item_slot_frame(corner_col: Color) -> void:
	for cr in _slot_corner_rects:
		if is_instance_valid(cr):
			cr.color = corner_col


func update_inventory_hud() -> void:
	if p == null or not p.is_multiplayer_authority():
		return
	if not _hotbar_root or not is_instance_valid(_hotbar_root):
		ensure_inventory_hud()
	if not _hotbar_root or not is_instance_valid(_hotbar_root):
		return

	var src: Node = p
	var is_spectating := false
	if p.life_state == p.LifeState.DEAD:
		if p._spectate_target and is_instance_valid(p._spectate_target) and int(p._spectate_target.get("life_state")) == p.LifeState.ALIVE:
			src = p._spectate_target
			is_spectating = true
			if p.crosshair_layer:
				p.crosshair_layer.visible = true
			if p.crosshair_dot:
				p.crosshair_dot.visible = false
			if p.crosshair_ring:
				p.crosshair_ring.visible = false
			p.set_action_progress(false, 0.0)
			if p.interact_prompt_label:
				p.interact_prompt_label.visible = false
		else:
			_hotbar_root.visible = false
			return
	else:
		var should_show: bool = not p.is_in_cutscene and p.wake_state == p.WakeState.AWAKE and p.life_state == p.LifeState.ALIVE and not p.is_lockpicking
		_hotbar_root.visible = should_show
		if not should_show:
			return

	_hotbar_root.visible = true

	var src_slot := int(src.get("active_slot"))
	var src_carried := str(src.get("carried_item_id"))
	var src_has_carried := not src_carried.is_empty()

	var is_touch: bool = p._is_mobile_profile()
	var slot_sz: float = 76.0
	var margin_b: float = 18.0
	var arm_len: float = 14.0
	var arm_thick: float = 2.0
	var slot_font_sz: int = 12
	if is_touch and not is_spectating:
		match p._hud_size_preset:
			"Small":
				slot_sz = 88.0
				margin_b = 42.0
				arm_len = 16.0
				arm_thick = 2.5
				slot_font_sz = 17
			"Large":
				slot_sz = 126.0
				margin_b = 46.0
				arm_len = 22.0
				arm_thick = 3.5
				slot_font_sz = 23
			_:
				slot_sz = 108.0
				margin_b = 44.0
				arm_len = 19.0
				arm_thick = 3.0
				slot_font_sz = 20

	_hotbar_root.offset_left = -slot_sz * 0.5
	_hotbar_root.offset_right = slot_sz * 0.5
	_hotbar_root.offset_top = -(margin_b + slot_sz)
	_hotbar_root.offset_bottom = -margin_b
	if not is_equal_approx(_last_hotbar_slot_sz, slot_sz):
		layout_inventory_slot(slot_sz, arm_len, arm_thick, slot_font_sz)
		_last_hotbar_slot_sz = slot_sz

	if p._hotbar_feedback_label and is_instance_valid(p._hotbar_feedback_label):
		if is_touch and not is_spectating:
			p._hotbar_feedback_label.offset_left = -260.0
			p._hotbar_feedback_label.offset_right = 260.0
			p._hotbar_feedback_label.offset_top = -140.0
			p._hotbar_feedback_label.offset_bottom = -108.0
			p._hotbar_feedback_label.add_theme_font_size_override("font_size", 22)
		else:
			p._hotbar_feedback_label.offset_left = -150.0
			p._hotbar_feedback_label.offset_right = 150.0
			p._hotbar_feedback_label.offset_top = -28.0
			p._hotbar_feedback_label.offset_bottom = -4.0
			p._hotbar_feedback_label.add_theme_font_size_override("font_size", 13)

	if src_has_carried:
		if src_slot == p.HotbarSlot.ITEM:
			style_item_slot_frame(Color(0.95, 0.80, 0.46, 0.96))
			if _item_slot_label:
				_item_slot_label.text = p.get_item_display_name(src_carried)
				_item_slot_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72, 1.0))
		else:
			style_item_slot_frame(Color(0.76, 0.78, 0.82, 0.65))
			if _item_slot_label:
				_item_slot_label.text = p.get_item_display_name(src_carried)
				_item_slot_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.90, 0.82))
	else:
		style_item_slot_frame(Color(0.95, 0.95, 0.95, 0.88) if src_slot == p.HotbarSlot.ITEM else Color(0.68, 0.70, 0.75, 0.34))
		if _item_slot_label:
			_item_slot_label.text = ""


func layout_inventory_slot(slot_sz: float, arm_len: float, arm_thick: float, font_sz: int) -> void:
	var corner_specs: Array[Rect2] = [
		Rect2(0.0, 0.0, arm_len, arm_thick),
		Rect2(0.0, 0.0, arm_thick, arm_len),
		Rect2(slot_sz - arm_len, 0.0, arm_len, arm_thick),
		Rect2(slot_sz - arm_thick, 0.0, arm_thick, arm_len),
		Rect2(0.0, slot_sz - arm_thick, arm_len, arm_thick),
		Rect2(0.0, slot_sz - arm_len, arm_thick, arm_len),
		Rect2(slot_sz - arm_len, slot_sz - arm_thick, arm_len, arm_thick),
		Rect2(slot_sz - arm_thick, slot_sz - arm_len, arm_thick, arm_len),
	]
	for idx in range(mini(_slot_corner_rects.size(), corner_specs.size())):
		var cr := _slot_corner_rects[idx]
		if is_instance_valid(cr):
			cr.position = corner_specs[idx].position
			cr.size = corner_specs[idx].size
	if _item_slot_label and is_instance_valid(_item_slot_label):
		_item_slot_label.position = Vector2(6.0, 6.0)
		_item_slot_label.size = Vector2(slot_sz - 12.0, slot_sz - 12.0)
		_item_slot_label.add_theme_font_size_override("font_size", font_sz)


func restore_interact_prompt_layout() -> void:
	if p == null or not p.interact_prompt_label or not is_instance_valid(p.interact_prompt_label):
		return
	var is_mob: bool = p._is_mobile_profile()
	p.interact_prompt_label.anchor_left = 0.14 if is_mob else 0.20
	p.interact_prompt_label.anchor_right = 0.86 if is_mob else 0.80
	p.interact_prompt_label.anchor_top = 0.54 if is_mob else 0.55
	p.interact_prompt_label.anchor_bottom = 0.65 if is_mob else 0.63
	p.interact_prompt_label.visible = false
