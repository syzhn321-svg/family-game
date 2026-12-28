extends RefCounted

## Handles the Main Menu Options panel: tabs, adaptive segmented/stepper rows,
## audio pro options (auto-sensitivity, PC mic device), visual presets, display
## mode / VSync, and Reset / Apply action bar.

const MENU_THEME := preload("res://scripts/menu/menu_theme.gd")

var m: Control = null

var _options_tab_bar: HBoxContainer = null
var _options_tab_buttons: Dictionary = {}
var _active_options_tab: String = "GENERAL"
var _options_action_row: HBoxContainer = null
var _options_reset_btn: Button = null
var _options_apply_btn: Button = null
var _music_vol_slider: HSlider = null
var _music_vol_val: Label = null
var _options_dirty: bool = false


func _init(p_menu: Control) -> void:
	m = p_menu


func cleanup() -> void:
	_options_tab_bar = null
	_options_tab_buttons.clear()
	_options_action_row = null
	_options_reset_btn = null
	_options_apply_btn = null
	_music_vol_slider = null
	_music_vol_val = null
	m = null


func show_options_panel() -> void:
	if m == null:
		return
	m._hide_all_panels()
	m._update_subpanel_layout()
	if m.main_subtitle:
		m.main_subtitle.text = "CO-OP ESCAPE"
	update_platform_options_visibility()
	if m.options_player_name_input:
		m.options_player_name_input.text = m._get_player_name()
	var is_mobile: bool = m._is_mobile_platform()
	if is_mobile and m.vbox_container:
		m.vbox_container.custom_minimum_size = Vector2(1020, 0)
	setup_options_tabs(is_mobile)
	apply_options_profile_styling(is_mobile)
	sync_all_segmented_options(is_mobile)
	_sync_music_volume_slider(is_mobile)
	select_options_tab(_active_options_tab)
	setup_options_action_row(is_mobile)
	_options_dirty = false
	update_options_apply_state()
	m.options_panel.visible = true


func sync_all_segmented_options(is_mobile: bool) -> void:
	if m == null:
		return
	var voice_labels: Array = ["Auto-Detect", "Always On"] if is_mobile else ["Auto-Detect", "Always On", "Push-to-Talk [V]"]
	if m.voice_mode_option and m.voice_mode_option.get_parent() is HBoxContainer:
		sync_segmented_row(m.voice_mode_option.get_parent() as HBoxContainer, m.voice_mode_option, voice_labels, is_mobile)
	if m.render_scale_option and m.render_scale_option.get_parent() is HBoxContainer:
		var scale_labels: Array = ["Native", "High", "Normal", "Low"] if is_mobile else ["Native (100%)", "High (55%)", "Normal (35%)", "Low (22%)"]
		sync_segmented_row(m.render_scale_option.get_parent() as HBoxContainer, m.render_scale_option, scale_labels, is_mobile)
	if m.vhs_preset_option and m.vhs_preset_option.get_parent() is HBoxContainer:
		sync_segmented_row(m.vhs_preset_option.get_parent() as HBoxContainer, m.vhs_preset_option, ["Off", "Light", "Normal", "Heavy"], is_mobile)
	if m.display_mode_option and m.display_mode_option.get_parent() is HBoxContainer and not is_mobile:
		sync_segmented_row(m.display_mode_option.get_parent() as HBoxContainer, m.display_mode_option, ["Windowed", "Fullscreen", "Exclusive"], false)
	if m.touch_size_option and m.touch_size_option.get_parent() is HBoxContainer and is_mobile:
		sync_segmented_row(m.touch_size_option.get_parent() as HBoxContainer, m.touch_size_option, ["Small", "Normal", "Large"], true)
	if m.crosshair_check and m.crosshair_check.get_parent() is HBoxContainer:
		sync_bool_toggle_row(m.crosshair_check.get_parent() as HBoxContainer, m.crosshair_check, is_mobile)
	if m.vsync_check and m.vsync_check.get_parent() is HBoxContainer and not is_mobile:
		sync_bool_toggle_row(m.vsync_check.get_parent() as HBoxContainer, m.vsync_check, false)


func sync_bool_toggle_row(row: HBoxContainer, chk: CheckBox, is_mobile: bool) -> void:
	chk.visible = false
	var grp := row.get_node_or_null("BoolToggleGroup") as HBoxContainer
	if grp == null:
		grp = HBoxContainer.new()
		grp.name = "BoolToggleGroup"
		grp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(grp)

		var enable_btn := Button.new()
		enable_btn.text = "Enabled"
		enable_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		enable_btn.focus_mode = Control.FOCUS_NONE
		enable_btn.pressed.connect(func() -> void:
			chk.button_pressed = true
			refresh_segmented_highlights(grp, 0)
		)
		grp.add_child(enable_btn)

		var disable_btn := Button.new()
		disable_btn.text = "Disabled"
		disable_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disable_btn.focus_mode = Control.FOCUS_NONE
		disable_btn.pressed.connect(func() -> void:
			chk.button_pressed = false
			refresh_segmented_highlights(grp, 1)
		)
		grp.add_child(disable_btn)

	grp.add_theme_constant_override("separation", 10 if is_mobile else 6)
	var btn_h: int = 54 if is_mobile else 36
	var font_sz: int = 18 if is_mobile else 13
	for c in grp.get_children():
		var b := c as Button
		if b:
			b.custom_minimum_size = Vector2(0, btn_h)
			b.add_theme_font_size_override("font_size", font_sz)
	grp.visible = true
	refresh_segmented_highlights(grp, 0 if chk.button_pressed else 1)


func sync_segmented_row(row: HBoxContainer, opt_btn: OptionButton, labels: Array, is_mobile: bool, force_stepper: bool = false) -> void:
	opt_btn.visible = false
	var seg := row.get_node_or_null("SegmentedGroup") as HBoxContainer
	var stepper := row.get_node_or_null("PCStepperGroup") as HBoxContainer

	if (not is_mobile) or force_stepper:
		if seg:
			seg.visible = false
		var rebuild_pc: bool = (stepper == null) or (int(stepper.get_meta("count", -1)) != labels.size())
		if rebuild_pc:
			if stepper:
				stepper.queue_free()
			stepper = HBoxContainer.new()
			stepper.name = "PCStepperGroup"
			stepper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			stepper.add_theme_constant_override("separation", 6)
			stepper.set_meta("count", labels.size())
			row.add_child(stepper)

			var prev_btn := Button.new()
			prev_btn.name = "PrevButton"
			prev_btn.text = "◀"
			prev_btn.custom_minimum_size = Vector2(38, 36)
			prev_btn.focus_mode = Control.FOCUS_NONE
			prev_btn.add_theme_font_size_override("font_size", 12)
			stepper.add_child(prev_btn)

			var val_panel := PanelContainer.new()
			val_panel.name = "ValuePanel"
			val_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_panel.custom_minimum_size = Vector2(0, 36)
			stepper.add_child(val_panel)

			var val_lbl := Label.new()
			val_lbl.name = "ValueLabel"
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			val_lbl.add_theme_font_size_override("font_size", 13)
			val_panel.add_child(val_lbl)

			var next_btn := Button.new()
			next_btn.name = "NextButton"
			next_btn.text = "▶"
			next_btn.custom_minimum_size = Vector2(38, 36)
			next_btn.focus_mode = Control.FOCUS_NONE
			next_btn.add_theme_font_size_override("font_size", 12)
			stepper.add_child(next_btn)

			MENU_THEME.style_stepper_widgets(prev_btn, val_panel, val_lbl, next_btn)

			var step_count: int = labels.size()
			prev_btn.pressed.connect(func() -> void:
				var cur: int = maxi(0, opt_btn.selected)
				var nxt: int = posmod(cur - 1, step_count)
				opt_btn.select(nxt)
				opt_btn.item_selected.emit(nxt)
				val_lbl.text = str(labels[nxt])
			)
			next_btn.pressed.connect(func() -> void:
				var cur: int = maxi(0, opt_btn.selected)
				var nxt: int = posmod(cur + 1, step_count)
				opt_btn.select(nxt)
				opt_btn.item_selected.emit(nxt)
				val_lbl.text = str(labels[nxt])
			)

		stepper.visible = true
		var btn_sz := Vector2(54, 54) if is_mobile else Vector2(38, 36)
		var arrow_fs: int = 18 if is_mobile else 12
		var val_fs: int = 18 if is_mobile else 13
		var prev_b := stepper.get_node_or_null("PrevButton") as Button
		var next_b := stepper.get_node_or_null("NextButton") as Button
		var val_p := stepper.get_node_or_null("ValuePanel") as PanelContainer
		if prev_b:
			prev_b.custom_minimum_size = btn_sz
			prev_b.add_theme_font_size_override("font_size", arrow_fs)
		if next_b:
			next_b.custom_minimum_size = btn_sz
			next_b.add_theme_font_size_override("font_size", arrow_fs)
		if val_p:
			val_p.custom_minimum_size = Vector2(0, btn_sz.y)
		var cur_lbl := stepper.get_node_or_null("ValuePanel/ValueLabel") as Label
		if cur_lbl:
			cur_lbl.add_theme_font_size_override("font_size", val_fs)
			var sel_i: int = clampi(opt_btn.selected, 0, labels.size() - 1)
			cur_lbl.text = str(labels[sel_i])
		return

	if stepper:
		stepper.visible = false

	var rebuild: bool = (seg == null) or (seg.get_child_count() != labels.size())
	if rebuild:
		if seg:
			seg.queue_free()
		seg = HBoxContainer.new()
		seg.name = "SegmentedGroup"
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(seg)
		for idx in range(labels.size()):
			var pill := Button.new()
			pill.text = str(labels[idx])
			pill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pill.focus_mode = Control.FOCUS_NONE
			var chosen_idx: int = idx
			pill.pressed.connect(func() -> void:
				opt_btn.select(chosen_idx)
				opt_btn.item_selected.emit(chosen_idx)
				refresh_segmented_highlights(seg, chosen_idx)
			)
			seg.add_child(pill)

	seg.add_theme_constant_override("separation", 10)
	for idx in range(seg.get_child_count()):
		var pill := seg.get_child(idx) as Button
		if pill:
			pill.text = str(labels[idx])
			pill.custom_minimum_size = Vector2(0, 54)
			pill.add_theme_font_size_override("font_size", 18)
	seg.visible = true
	refresh_segmented_highlights(seg, opt_btn.selected)


func refresh_segmented_highlights(seg: HBoxContainer, active_idx: int) -> void:
	if m == null or not seg:
		return
	for i in range(seg.get_child_count()):
		var pill := seg.get_child(i) as Button
		if not pill:
			continue
		var is_sel: bool = (i == active_idx)
		m._style_bw_inverted_button(pill, is_sel, 10, 6)


func setup_options_tabs(is_mobile: bool) -> void:
	if m == null or not m.options_panel:
		return
	if _options_tab_bar == null or not is_instance_valid(_options_tab_bar):
		_options_tab_bar = HBoxContainer.new()
		_options_tab_bar.name = "OptionsTabBar"
		_options_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_options_tab_bar.add_theme_constant_override("separation", 10)
		m.options_panel.add_child(_options_tab_bar)
		var title_node: Node = m.options_panel.get_node_or_null("OptionsTitle")
		var insert_idx: int = title_node.get_index() + 1 if title_node else 0
		m.options_panel.move_child(_options_tab_bar, insert_idx)

		for tab_key in ["GENERAL", "AUDIO", "VISUALS", "CONTROLS"]:
			var btn := Button.new()
			btn.text = tab_key
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(func() -> void: select_options_tab(tab_key))
			_options_tab_bar.add_child(btn)
			_options_tab_buttons[tab_key] = btn

	if _options_tab_buttons.has("CONTROLS"):
		var ctrl_btn: Button = _options_tab_buttons["CONTROLS"]
		ctrl_btn.visible = is_mobile
		if not is_mobile and _active_options_tab == "CONTROLS":
			_active_options_tab = "GENERAL"


func select_options_tab(tab_key: String) -> void:
	if m == null:
		return
	_active_options_tab = tab_key
	var is_mobile: bool = m._is_mobile_platform()
	var opts_vbox: Node = m.options_panel.get_node_or_null("OptionsScroll/OptionsVBox")
	if not opts_vbox:
		return

	var tab_groups := {
		"GENERAL": ["IdentityLabel", "IdentityBox", "GameplayLabel", "CrosshairBox", "InfoLabel", "UpdateBox"],
		"AUDIO": ["AudioLabel", "MusicVolumeBox", "VoiceBox", "AutoMicSensBox", "MicDeviceBox", "MicBox"],
		"VISUALS": ["RenderScaleBox", "VhsPresetBox", "WindowsSection"],
		"CONTROLS": ["MobileSection"],
	}
	var active_nodes: Array = tab_groups.get(tab_key, [])
	for child in opts_vbox.get_children():
		if child.name == "WindowsSection" or child.name == "MicDeviceBox":
			child.visible = (child.name in active_nodes) and (not is_mobile)
		elif child.name == "MobileSection":
			child.visible = (child.name in active_nodes) and is_mobile
		else:
			child.visible = (child.name in active_nodes)

	for k in _options_tab_buttons.keys():
		var btn: Button = _options_tab_buttons[k]
		if not btn:
			continue
		var is_sel: bool = (k == tab_key)
		m._style_bw_inverted_button(btn, is_sel, 12, 6)


func apply_options_profile_styling(is_mobile: bool) -> void:
	if m == null or not m.options_panel:
		return
	var title_lbl := m.options_panel.get_node_or_null("OptionsTitle") as Label
	if title_lbl:
		MENU_THEME.style_title(title_lbl, 28 if is_mobile else 22, 8)
		MENU_THEME.ensure_title_divider(m.options_panel, title_lbl, 120.0, true)
	var scroll := m.options_panel.get_node_or_null("OptionsScroll") as ScrollContainer
	if scroll:
		scroll.custom_minimum_size = Vector2(0, 340 if is_mobile else 330)
	var opts_vbox := m.options_panel.get_node_or_null("OptionsScroll/OptionsVBox") as VBoxContainer
	if opts_vbox:
		opts_vbox.add_theme_constant_override("separation", 18 if is_mobile else 12)
	if _options_tab_bar:
		_options_tab_bar.add_theme_constant_override("separation", 14 if is_mobile else 8)
		for k in _options_tab_buttons.keys():
			var btn: Button = _options_tab_buttons[k]
			if btn:
				btn.custom_minimum_size = Vector2(0, 52 if is_mobile else 38)
				btn.add_theme_font_size_override("font_size", 18 if is_mobile else 13)

	var back_btn := m.options_panel.get_node_or_null("BackFromOptionsButton") as Button
	if back_btn:
		back_btn.visible = not is_mobile
		back_btn.custom_minimum_size = Vector2(0, 52 if is_mobile else 42)
		back_btn.add_theme_font_size_override("font_size", 18 if is_mobile else 14)
		MENU_THEME.style_button(back_btn, "secondary", 14, 8)

	if not opts_vbox:
		return
	if m.vbox_container and not is_mobile:
		m.vbox_container.custom_minimum_size = Vector2(620, 0)
	var row_h: int = 54 if is_mobile else 36
	var lbl_w: int = 220 if is_mobile else 125
	var header_sz: int = 13 if is_mobile else 11
	var text_sz: int = 19 if is_mobile else 13

	if _music_vol_slider and is_instance_valid(_music_vol_slider):
		_music_vol_slider.custom_minimum_size = Vector2(0, 48 if is_mobile else 36)
	if _music_vol_val and is_instance_valid(_music_vol_val):
		_music_vol_val.custom_minimum_size = Vector2(72 if is_mobile else 54, 0)
		_music_vol_val.add_theme_font_size_override("font_size", text_sz)

	for child in opts_vbox.get_children():
		if child is Label:
			MENU_THEME.style_section_header(child as Label, header_sz)
		elif child is HBoxContainer:
			style_options_row(child, lbl_w, row_h, text_sz)
		elif child is VBoxContainer:
			for sub in child.get_children():
				if sub is Label:
					MENU_THEME.style_section_header(sub as Label, header_sz)
				elif sub is HBoxContainer:
					style_options_row(sub, lbl_w, row_h, text_sz)


func style_options_row(row: HBoxContainer, lbl_w: int, row_h: int, text_sz: int) -> void:
	row.add_theme_constant_override("separation", 16 if text_sz >= 18 else 10)
	for ctrl in row.get_children():
		if ctrl is Label:
			ctrl.custom_minimum_size.x = lbl_w
			ctrl.add_theme_font_override("font", MENU_THEME.mono_font(1))
			ctrl.add_theme_font_size_override("font_size", text_sz)
			ctrl.add_theme_color_override("font_color", MENU_THEME.BONE_SOFT)
		elif ctrl is OptionButton:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
			var pop: PopupMenu = ctrl.get_popup() as PopupMenu
			if pop:
				pop.add_theme_font_size_override("font_size", text_sz)
		elif ctrl is LineEdit:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
			MENU_THEME.style_input(ctrl as LineEdit)
		elif ctrl is CheckBox:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
		elif ctrl is Button:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
			MENU_THEME.style_button(ctrl as Button, "secondary", 12, 6)


func on_voice_mode_selected(index: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		var mode_str := "open_mic"
		if index == 1:
			mode_str = "always_on"
		elif index == 2:
			mode_str = "ptt"
		net.local_settings["voice_mode"] = mode_str
		net.save_local_settings()
	mark_options_dirty()


func on_crosshair_toggled(button_pressed: bool) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["crosshair_enabled"] = button_pressed
		net.save_local_settings()
	mark_options_dirty()


func _update_music_vol_label(pct: float) -> void:
	if _music_vol_val == null or not is_instance_valid(_music_vol_val):
		return
	var iv := int(round(pct))
	_music_vol_val.text = "OFF" if iv <= 0 else ("%d%%" % iv)
	_music_vol_val.add_theme_color_override("font_color", MENU_THEME.BONE_MUTED if iv <= 0 else MENU_THEME.AMBER)


func _sync_music_volume_slider(is_mobile: bool) -> void:
	if _music_vol_slider == null or not is_instance_valid(_music_vol_slider):
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	var vol: float = clampf(float(net.local_settings.get("music_volume", 1.0)), 0.0, 1.0) if net else 1.0
	var pct := roundf(vol * 100.0)
	_music_vol_slider.set_value_no_signal(pct)
	_music_vol_slider.custom_minimum_size = Vector2(0, 48 if is_mobile else 36)
	if _music_vol_val and is_instance_valid(_music_vol_val):
		_music_vol_val.custom_minimum_size = Vector2(72 if is_mobile else 54, 0)
	_update_music_vol_label(pct)


func setup_audio_pro_options() -> void:
	if m == null or not m.voice_mode_option:
		return
	var v_box: Node = m.voice_mode_option.get_parent()
	if not v_box:
		return
	var opts_vbox: Node = v_box.get_parent()
	if not opts_vbox:
		return

	var net: Node = m.get_node_or_null("/root/NetworkManager")
	var is_mobile: bool = m._is_mobile_platform()

	if _music_vol_slider == null or not is_instance_valid(_music_vol_slider):
		var m_box := HBoxContainer.new()
		m_box.name = "MusicVolumeBox"
		m_box.add_theme_constant_override("separation", 10)

		var m_lbl := Label.new()
		m_lbl.custom_minimum_size = Vector2(140, 0)
		m_lbl.add_theme_font_size_override("font_size", 13)
		m_lbl.text = "Menu Music:"
		m_box.add_child(m_lbl)

		var m_slider := HSlider.new()
		m_slider.name = "MusicVolumeSlider"
		m_slider.min_value = 0.0
		m_slider.max_value = 100.0
		m_slider.step = 5.0
		m_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var cur_vol: float = clampf(float(net.local_settings.get("music_volume", 1.0)), 0.0, 1.0) if net else 1.0
		m_slider.value = roundf(cur_vol * 100.0)
		m_box.add_child(m_slider)
		_music_vol_slider = m_slider

		var m_val := Label.new()
		m_val.name = "MusicVolumeValLabel"
		m_val.custom_minimum_size = Vector2(54, 0)
		m_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		m_val.add_theme_font_override("font", MENU_THEME.mono_font(1))
		m_val.add_theme_font_size_override("font_size", 13)
		m_box.add_child(m_val)
		_music_vol_val = m_val
		_update_music_vol_label(m_slider.value)

		m_slider.value_changed.connect(func(new_pct: float) -> void:
			_update_music_vol_label(new_pct)
			var net_ref: Node = m.get_node_or_null("/root/NetworkManager") if m != null else null
			if net_ref:
				net_ref.local_settings["music_volume"] = clampf(new_pct / 100.0, 0.0, 1.0)
				if net_ref.has_method("apply_music_volume"):
					net_ref.apply_music_volume()
			if m != null and m.has_method("_home"):
				var hv = m._home()
				if hv != null and hv.has_method("refresh_music_label_visibility"):
					hv.refresh_music_label_visibility()
			mark_options_dirty()
		)

		opts_vbox.add_child(m_box)
		opts_vbox.move_child(m_box, v_box.get_index())

	if m.auto_mic_sens_check == null or not is_instance_valid(m.auto_mic_sens_check):
		var auto_box := HBoxContainer.new()
		auto_box.name = "AutoMicSensBox"
		auto_box.add_theme_constant_override("separation", 10)

		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(140, 0)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.text = "Auto Sensitivity:"
		auto_box.add_child(lbl)

		var chk := CheckButton.new()
		chk.name = "AutoMicSensCheck"
		chk.text = "Auto Input Sensitivity"
		chk.button_pressed = bool(net.local_settings.get("mic_auto_sensitivity", true)) if net else true
		chk.toggled.connect(m._on_auto_mic_sens_toggled)
		auto_box.add_child(chk)
		m.auto_mic_sens_check = chk

		opts_vbox.add_child(auto_box)
		opts_vbox.move_child(auto_box, v_box.get_index() + 1)

	if m.mic_device_option == null or not is_instance_valid(m.mic_device_option):
		var dev_box := HBoxContainer.new()
		dev_box.name = "MicDeviceBox"
		dev_box.add_theme_constant_override("separation", 10)
		dev_box.visible = not is_mobile

		var lbl_d := Label.new()
		lbl_d.custom_minimum_size = Vector2(140, 0)
		lbl_d.add_theme_font_size_override("font_size", 13)
		lbl_d.text = "Input Device:"
		dev_box.add_child(lbl_d)

		var opt_d := OptionButton.new()
		opt_d.name = "MicDeviceOption"
		opt_d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var saved_dev: String = str(net.local_settings.get("mic_input_device", "Default")) if net else "Default"
		var devices: PackedStringArray = AudioServer.get_input_device_list()
		if devices.is_empty():
			opt_d.add_item("Default", 0)
			opt_d.select(0)
		else:
			var sel_idx := 0
			for i in range(devices.size()):
				var d_name: String = str(devices[i])
				opt_d.add_item(d_name, i)
				if d_name == saved_dev:
					sel_idx = i
			opt_d.select(sel_idx)
		opt_d.item_selected.connect(m._on_mic_device_selected)
		dev_box.add_child(opt_d)
		m.mic_device_option = opt_d

		opts_vbox.add_child(dev_box)
		opts_vbox.move_child(dev_box, v_box.get_index() + 2)


func on_auto_mic_sens_toggled(pressed: bool) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["mic_auto_sensitivity"] = pressed
		net.save_local_settings()
	if is_instance_valid(m.calib_voip_transmitter):
		var thresh_db: float = m.calib_threshold_slider.value if m.calib_threshold_slider else -36.0
		var sens: float = m.calib_sens_slider.value if m.calib_sens_slider else 1.0
		m.calib_voip_transmitter.configure_mic_settings(thresh_db, sens, pressed)
	mark_options_dirty()


func on_mic_device_selected(index: int) -> void:
	if m == null or not m.mic_device_option:
		return
	var dev_name: String = m.mic_device_option.get_item_text(index)
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["mic_input_device"] = dev_name
		net.save_local_settings()
		if net.has_method("apply_audio_input_device"):
			net.apply_audio_input_device()
	if is_instance_valid(m.calib_voip_transmitter):
		m.calib_voip_transmitter.switch_input_device(dev_name)
	mark_options_dirty()


func setup_visual_preset_options(scale_preset: String, vhs_preset: String) -> void:
	if m == null or not m.crosshair_check:
		return
	var ch_box: Node = m.crosshair_check.get_parent()
	if not ch_box:
		return
	var opts_vbox: Node = ch_box.get_parent()
	if not opts_vbox:
		return

	if m.render_scale_option == null or not is_instance_valid(m.render_scale_option):
		var scale_box := HBoxContainer.new()
		scale_box.name = "RenderScaleBox"
		scale_box.add_theme_constant_override("separation", 10)

		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(110, 0)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.text = "3D Resolution:"
		scale_box.add_child(lbl)

		var s_opt := OptionButton.new()
		s_opt.name = "RenderScaleOption"
		s_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s_opt.add_item("Native (Sharp)", 0)
		s_opt.add_item("High (55%)", 1)
		s_opt.add_item("Normal (35%)", 2)
		s_opt.add_item("Low (22%)", 3)
		s_opt.item_selected.connect(m._on_render_scale_selected)
		scale_box.add_child(s_opt)
		m.render_scale_option = s_opt

		opts_vbox.add_child(scale_box)
		opts_vbox.move_child(scale_box, ch_box.get_index() + 1)

	if m.vhs_preset_option == null or not is_instance_valid(m.vhs_preset_option):
		var vhs_box := HBoxContainer.new()
		vhs_box.name = "VhsPresetBox"
		vhs_box.add_theme_constant_override("separation", 10)

		var lbl_v := Label.new()
		lbl_v.custom_minimum_size = Vector2(110, 0)
		lbl_v.add_theme_font_size_override("font_size", 13)
		lbl_v.text = "VHS Filter:"
		vhs_box.add_child(lbl_v)

		var v_opt := OptionButton.new()
		v_opt.name = "VhsPresetOption"
		v_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_opt.add_item("Off", 0)
		v_opt.add_item("Light", 1)
		v_opt.add_item("Normal", 2)
		v_opt.add_item("Heavy", 3)
		v_opt.item_selected.connect(m._on_vhs_preset_selected)
		vhs_box.add_child(v_opt)
		m.vhs_preset_option = v_opt

		opts_vbox.add_child(vhs_box)
		opts_vbox.move_child(vhs_box, ch_box.get_index() + 2)

	match scale_preset:
		"Native": m.render_scale_option.select(0)
		"High": m.render_scale_option.select(1)
		"Low": m.render_scale_option.select(3)
		_: m.render_scale_option.select(2)

	match vhs_preset:
		"Off": m.vhs_preset_option.select(0)
		"Light": m.vhs_preset_option.select(1)
		"Heavy": m.vhs_preset_option.select(3)
		_: m.vhs_preset_option.select(2)


func on_render_scale_selected(index: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net and net.has_method("set_render_scale_preset"):
		var presets := ["Native", "High", "Normal", "Low"]
		net.set_render_scale_preset(presets[clampi(index, 0, presets.size() - 1)])
	mark_options_dirty()


func on_vhs_preset_selected(index: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net and net.has_method("set_vhs_preset"):
		var presets := ["Off", "Light", "Normal", "Heavy"]
		net.set_vhs_preset(presets[clampi(index, 0, presets.size() - 1)])
	mark_options_dirty()


func on_touch_size_selected(index: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		var size_str := "Normal"
		match index:
			0: size_str = "Small"
			2: size_str = "Large"
			_: size_str = "Normal"
		net.local_settings["touch_size"] = size_str
		net.save_local_settings()
	mark_options_dirty()


func update_platform_options_visibility() -> void:
	if m == null:
		return
	var is_mobile: bool = m._is_mobile_platform()
	if m.mobile_section:
		m.mobile_section.visible = is_mobile
	if m.windows_section:
		m.windows_section.visible = not is_mobile


func apply_display_mode(mode_idx: int) -> void:
	match mode_idx:
		0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		1: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func apply_vsync(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED)


func on_display_mode_selected(index: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["display_mode"] = index
		net.save_local_settings()
	apply_display_mode(index)
	mark_options_dirty()


func on_vsync_toggled(button_pressed: bool) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["vsync_enabled"] = button_pressed
		net.save_local_settings()
	apply_vsync(button_pressed)
	mark_options_dirty()


func setup_options_action_row(is_mobile: bool) -> void:
	if m == null or not m.options_panel:
		return
	if _options_action_row == null or not is_instance_valid(_options_action_row):
		_options_action_row = HBoxContainer.new()
		_options_action_row.name = "OptionsActionRow"
		_options_action_row.add_theme_constant_override("separation", 12)
		m.options_panel.add_child(_options_action_row)
		var sep_node: Node = m.options_panel.get_node_or_null("HSeparatorOptions")
		var insert_idx: int = sep_node.get_index() if sep_node else m.options_panel.get_child_count() - 1
		m.options_panel.move_child(_options_action_row, insert_idx)

		_options_reset_btn = Button.new()
		_options_reset_btn.name = "ResetDefaultsButton"
		_options_reset_btn.text = "RESET TO DEFAULTS"
		_options_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_options_reset_btn.focus_mode = Control.FOCUS_NONE
		_options_reset_btn.pressed.connect(m._on_options_reset_defaults_pressed)
		_options_action_row.add_child(_options_reset_btn)

		_options_apply_btn = Button.new()
		_options_apply_btn.name = "ApplyChangesButton"
		_options_apply_btn.text = "APPLY CHANGES"
		_options_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_options_apply_btn.focus_mode = Control.FOCUS_NONE
		_options_apply_btn.pressed.connect(m._on_options_apply_pressed)
		_options_action_row.add_child(_options_apply_btn)

	var btn_h: int = 50 if is_mobile else 38
	var font_sz: int = 17 if is_mobile else 13
	for b in [_options_reset_btn, _options_apply_btn]:
		if b:
			b.custom_minimum_size.y = btn_h
			b.add_theme_font_size_override("font_size", font_sz)
	if _options_reset_btn:
		MENU_THEME.style_button(_options_reset_btn, "secondary", 12, 6)


func mark_options_dirty() -> void:
	_options_dirty = true
	update_options_apply_state()


func update_options_apply_state() -> void:
	if m == null or not _options_apply_btn or not is_instance_valid(_options_apply_btn):
		return
	_options_apply_btn.disabled = not _options_dirty
	_options_apply_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if _options_dirty else Color(0.55, 0.55, 0.55, 0.45)
	if _options_dirty:
		m._style_bw_inverted_button(_options_apply_btn, true, 12, 6)
	else:
		m._style_bw_inverted_button(_options_apply_btn, false, 12, 6)


func on_options_reset_defaults_pressed() -> void:
	if m == null:
		return
	if m.voice_mode_option:
		m.voice_mode_option.select(0)
	if m.crosshair_check:
		m.crosshair_check.button_pressed = false
	if m.render_scale_option:
		m.render_scale_option.select(2)  # Normal (35%)
	if m.vhs_preset_option:
		m.vhs_preset_option.select(2)    # Normal
	if m.touch_size_option:
		m.touch_size_option.select(1)    # Normal
	if m.display_mode_option:
		m.display_mode_option.select(0)  # Windowed
	if m.vsync_check:
		m.vsync_check.button_pressed = true
	if _music_vol_slider and is_instance_valid(_music_vol_slider):
		_music_vol_slider.set_value_no_signal(100.0)
		_update_music_vol_label(100.0)
		var net_r: Node = m.get_node_or_null("/root/NetworkManager")
		if net_r:
			net_r.local_settings["music_volume"] = 1.0
			if net_r.has_method("apply_music_volume"):
				net_r.apply_music_volume()
		if m.has_method("_home"):
			var hv_r = m._home()
			if hv_r != null and hv_r.has_method("refresh_music_label_visibility"):
				hv_r.refresh_music_label_visibility()
	sync_all_segmented_options(m._is_mobile_platform())
	mark_options_dirty()


func on_options_apply_pressed() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if m.options_player_name_input:
		var clean: String = m.options_player_name_input.text.strip_edges()
		if not clean.is_empty():
			var save_mgr: Node = m.get_node_or_null("/root/SaveManager")
			if save_mgr:
				save_mgr.set_player_name(clean)
			if net:
				net.local_player_name = clean
	if net:
		if m.voice_mode_option:
			var v_idx: int = m.voice_mode_option.selected
			net.local_settings["voice_mode"] = "always_on" if v_idx == 1 else ("ptt" if v_idx == 2 else "open_mic")
		if m.crosshair_check:
			net.local_settings["crosshair_enabled"] = m.crosshair_check.button_pressed
		if m.render_scale_option:
			var s_presets := ["Native", "High", "Normal", "Low"]
			net.local_settings["render_scale_preset"] = s_presets[clampi(m.render_scale_option.selected, 0, s_presets.size() - 1)]
		if m.vhs_preset_option:
			var v_presets := ["Off", "Light", "Normal", "Heavy"]
			net.local_settings["vhs_preset"] = v_presets[clampi(m.vhs_preset_option.selected, 0, v_presets.size() - 1)]
		if m.touch_size_option:
			var t_sizes := ["Small", "Normal", "Large"]
			net.local_settings["touch_size"] = t_sizes[clampi(m.touch_size_option.selected, 0, t_sizes.size() - 1)]
		if m.display_mode_option and not m._is_mobile_platform():
			net.local_settings["display_mode"] = m.display_mode_option.selected
			apply_display_mode(m.display_mode_option.selected)
		if m.vsync_check and not m._is_mobile_platform():
			net.local_settings["vsync_enabled"] = m.vsync_check.button_pressed
			apply_vsync(m.vsync_check.button_pressed)
		if _music_vol_slider and is_instance_valid(_music_vol_slider):
			net.local_settings["music_volume"] = clampf(_music_vol_slider.value / 100.0, 0.0, 1.0)
			if net.has_method("apply_music_volume"):
				net.apply_music_volume()
		net.save_local_settings()
		net.visual_presets_changed.emit()

	_options_dirty = false
	update_options_apply_state()
