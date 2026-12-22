extends RefCounted

## Handles the Multiplayer Lobby panel: profile layout, 3D Front Porch stage,
## loadout stepper bar, roster display, Match Settings modal, and lobby actions.

const LOBBY_STAGE_3D_SCRIPT := preload("res://scripts/lobby_stage_3d.gd")

var m: Control = null

var _modal_tab_bar: HBoxContainer = null
var _modal_tab_buttons: Dictionary = {}
var _active_modal_tab: String = "WORLD"
var _modal_is_story: bool = false
var _lobby_loadout_panel: PanelContainer = null


func _init(p_menu: Control) -> void:
	m = p_menu


func cleanup() -> void:
	_modal_tab_bar = null
	_modal_tab_buttons.clear()
	_lobby_loadout_panel = null
	m = null


func show_lobby_panel() -> void:
	if m == null:
		return
	m._hide_all_panels()
	m._update_subpanel_layout()
	m._set_player_name_visible(false)
	var is_mobile: bool = m._is_mobile_platform()
	var vp: Viewport = m.get_viewport()
	if vp and not vp.size_changed.is_connected(m._on_lobby_viewport_resized):
		vp.size_changed.connect(m._on_lobby_viewport_resized)
	if is_mobile:
		if m.mobile_header:
			m.mobile_header.visible = false
		if m.mobile_back_button:
			m.mobile_back_button.visible = false
	apply_lobby_profile_layout(is_mobile)
	ensure_lobby_stage_3d()
	if m._lobby_stage_container:
		m._lobby_stage_container.visible = true
	if m._lobby_stage_3d and is_instance_valid(m._lobby_stage_3d):
		if m._lobby_stage_3d.has_method("set_mobile_framing"):
			m._lobby_stage_3d.set_mobile_framing(is_mobile)
		m._lobby_stage_3d.set_process(true)
	m.lobby_panel.visible = true
	var is_host: bool = m.multiplayer.is_server()
	m.is_local_ready = is_host
	update_lobby_ui()


func on_lobby_viewport_resized() -> void:
	if m != null and m.lobby_panel and m.lobby_panel.visible:
		apply_lobby_profile_layout(m._is_mobile_platform())


func apply_lobby_profile_layout(is_mobile: bool) -> void:
	if m == null or not m.lobby_panel:
		return
	var cols := m.lobby_panel.get_node_or_null("MobileLobbyColumns") as HBoxContainer
	var desk_scroll := m.lobby_panel.get_node_or_null("DesktopLobbyScroll") as ScrollContainer
	var desk_vbox: VBoxContainer = desk_scroll.get_node_or_null("DesktopLobbyVBox") as VBoxContainer if desk_scroll else null

	var lobby_header: Control = find_lobby_child("LobbyHeader", cols, desk_vbox)
	var roster_card: Control = find_lobby_child("RosterCard", cols, desk_vbox)
	if roster_card:
		roster_card.visible = false
	if m.role_brief_card:
		m.role_brief_card.visible = false
	var lobby_buttons: Control = find_lobby_child("LobbyButtonsBox", cols, desk_vbox)

	if cols:
		cols.visible = false
	if desk_scroll == null:
		desk_scroll = ScrollContainer.new()
		desk_scroll.name = "DesktopLobbyScroll"
		desk_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		desk_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		desk_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.lobby_panel.add_child(desk_scroll)

		desk_vbox = VBoxContainer.new()
		desk_vbox.name = "DesktopLobbyVBox"
		desk_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desk_vbox.add_theme_constant_override("separation", 4)
		desk_scroll.add_child(desk_vbox)

	var vp_sz: Vector2 = m.get_viewport_rect().size
	var target_w: float = minf(1000.0, maxf(760.0, vp_sz.x - 120.0)) if is_mobile else minf(880.0, maxf(760.0, vp_sz.x - 48.0))
	var target_h: float = maxf(664.0, vp_sz.y - 56.0) if is_mobile else maxf(640.0, vp_sz.y - 60.0)
	if m.vbox_container:
		m.vbox_container.custom_minimum_size = Vector2(target_w, target_h)
	m.lobby_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desk_scroll.custom_minimum_size = Vector2(target_w - 20.0, 0)
	desk_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desk_scroll.size_flags_vertical = Control.SIZE_FILL
	desk_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top_bar := m.lobby_panel.get_node_or_null("LobbyTopBar") as HBoxContainer
	if top_bar == null:
		top_bar = HBoxContainer.new()
		top_bar.name = "LobbyTopBar"
		top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		m.lobby_panel.add_child(top_bar)
	top_bar.add_theme_constant_override("separation", 14 if is_mobile else 12)
	m.lobby_panel.move_child(top_bar, 0)
	m.lobby_panel.move_child(desk_scroll, 1)

	if lobby_header:
		if lobby_header.get_parent() != top_bar:
			lobby_header.reparent(top_bar, false)
		lobby_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lobby_header.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_bar.move_child(lobby_header, 0)

	if m.room_code_card:
		if m.room_code_card.get_parent() != top_bar:
			m.room_code_card.reparent(top_bar, false)
		m.room_code_card.size_flags_horizontal = Control.SIZE_SHRINK_END
		m.room_code_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m.room_code_card.custom_minimum_size = Vector2(0, 48 if is_mobile else 38)
		var rc_sb: StyleBoxFlat = m._make_horror_box(Color(0.03, 0.03, 0.03, 0.94), Color(1.0, 1.0, 1.0, 0.30), 1, 10, 4)
		m.room_code_card.add_theme_stylebox_override("panel", rc_sb)

	if m.lobby_ip_row:
		if m.lobby_ip_row.get_parent() != top_bar:
			m.lobby_ip_row.reparent(top_bar, false)
		m.lobby_ip_row.size_flags_horizontal = Control.SIZE_SHRINK_END
		m.lobby_ip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		m.lobby_ip_row.add_theme_constant_override("separation", 10)

	for node in [m.lobby_online_label, roster_card, m.role_brief_card]:
		if node and node.get_parent() != desk_vbox:
			node.reparent(desk_vbox, false)
	desk_scroll.visible = m.lobby_online_label != null and m.lobby_online_label.visible

	# Expanding open middle window so the 4-slot 3D Front Porch stays completely unobstructed
	var spacer := m.lobby_panel.get_node_or_null("LobbyStageSpacer") as Control
	if spacer == null:
		spacer = Control.new()
		spacer.name = "LobbyStageSpacer"
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.lobby_panel.add_child(spacer)
	spacer.custom_minimum_size = Vector2(0, 160 if is_mobile else 290)
	m.lobby_panel.move_child(spacer, mini(2, m.lobby_panel.get_child_count() - 1))

	if m.lobby_status_label:
		if m.lobby_status_label.get_parent() != m.lobby_panel:
			m.lobby_status_label.reparent(m.lobby_panel, false)
		m.lobby_panel.move_child(m.lobby_status_label, m.lobby_panel.get_child_count() - 1)

	if _lobby_loadout_panel and is_instance_valid(_lobby_loadout_panel):
		if _lobby_loadout_panel.get_parent() != m.lobby_panel:
			_lobby_loadout_panel.reparent(m.lobby_panel, false)
		m.lobby_panel.move_child(_lobby_loadout_panel, m.lobby_panel.get_child_count() - 1)

	if lobby_buttons:
		if lobby_buttons.get_parent() != m.lobby_panel:
			lobby_buttons.reparent(m.lobby_panel, false)
		m.lobby_panel.move_child(lobby_buttons, m.lobby_panel.get_child_count() - 1)
		arrange_lobby_action_row(lobby_buttons, is_mobile)


func arrange_lobby_action_row(lobby_buttons: Control, is_mobile: bool) -> void:
	if m == null:
		return
	if lobby_buttons is BoxContainer:
		lobby_buttons.add_theme_constant_override("separation", 8 if is_mobile else 6)
	var cust_btn := lobby_buttons.find_child("LobbyCustomizeButton", true, false) as Button
	if cust_btn == null and m.lobby_panel:
		cust_btn = m.lobby_panel.find_child("LobbyCustomizeButton", true, false) as Button

	var action_row := lobby_buttons.get_node_or_null("LobbyActionRow") as HBoxContainer
	var primary_row := lobby_buttons.get_node_or_null("LobbyPrimaryRow") as HBoxContainer
	var secondary_row := lobby_buttons.get_node_or_null("LobbySecondaryRow") as HBoxContainer

	if is_mobile:
		if action_row:
			action_row.visible = false
		if primary_row == null:
			primary_row = HBoxContainer.new()
			primary_row.name = "LobbyPrimaryRow"
			primary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lobby_buttons.add_child(primary_row)
		primary_row.add_theme_constant_override("separation", 12)
		primary_row.visible = true
		lobby_buttons.move_child(primary_row, 0)

		if secondary_row == null:
			secondary_row = HBoxContainer.new()
			secondary_row.name = "LobbySecondaryRow"
			secondary_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lobby_buttons.add_child(secondary_row)
		secondary_row.add_theme_constant_override("separation", 12)
		secondary_row.visible = true
		lobby_buttons.move_child(secondary_row, mini(1, lobby_buttons.get_child_count() - 1))

		for btn in [m.start_game_button, m.ready_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != primary_row:
					btn.reparent(primary_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 92)
				btn.add_theme_font_size_override("font_size", 26)

		for btn in [cust_btn, m.match_settings_button, m.leave_lobby_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != secondary_row:
					btn.reparent(secondary_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 80)
				btn.add_theme_font_size_override("font_size", 22)

		if cust_btn:
			cust_btn.text = "CUSTOMIZE"
		if m.match_settings_button:
			m.match_settings_button.text = "SETTINGS"
		if m.leave_lobby_button:
			m.leave_lobby_button.text = "LEAVE LOBBY"
	else:
		if primary_row:
			primary_row.visible = false
		if secondary_row:
			secondary_row.visible = false
		if action_row == null:
			action_row = HBoxContainer.new()
			action_row.name = "LobbyActionRow"
			action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			action_row.add_theme_constant_override("separation", 8)
			lobby_buttons.add_child(action_row)
		action_row.visible = true

		for btn in [m.start_game_button, m.ready_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != action_row:
					btn.reparent(action_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 40)
				btn.add_theme_font_size_override("font_size", 13)

		for btn in [cust_btn, m.match_settings_button, m.leave_lobby_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != action_row:
					btn.reparent(action_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 36)
				btn.add_theme_font_size_override("font_size", 12)

		if m.start_game_button and m.start_game_button.get_parent() == action_row:
			action_row.move_child(m.start_game_button, 0)
		if cust_btn:
			cust_btn.text = "CUSTOMIZE SURVIVOR"
		if m.match_settings_button:
			m.match_settings_button.text = "MATCH SETTINGS"
		if m.leave_lobby_button:
			m.leave_lobby_button.text = "LEAVE LOBBY"


func find_lobby_child(node_name: String, cols: HBoxContainer, desk_vbox: VBoxContainer) -> Control:
	if m == null or not m.lobby_panel:
		return null
	var n := m.lobby_panel.get_node_or_null(node_name) as Control
	if n:
		return n
	n = m.lobby_panel.get_node_or_null("LobbyTopBar/" + node_name) as Control
	if n:
		return n
	if cols:
		n = cols.get_node_or_null("LeftCol/" + node_name) as Control
		if n:
			return n
		n = cols.get_node_or_null("RightCol/" + node_name) as Control
		if n:
			return n
	if desk_vbox:
		n = desk_vbox.get_node_or_null(node_name) as Control
		if n:
			return n
	return null


func on_match_settings_button_pressed() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.match_settings_modal:
		return

	var g_mode: String = str(net.host_settings.get("game_mode", "story"))
	var is_story: bool = (g_mode == "story")
	var atmos: String = str(net.host_settings.get("atmosphere", "Midnight"))
	var raw_f_mode: String = str(net.host_settings.get("flashlight_mode", "roles"))
	var raw_enemy_reveal: String = str(net.host_settings.get("enemy_reveal", "triggered"))
	var enemy_hears_voice: bool = bool(net.host_settings.get("enemy_hears_voice", true))
	var show_tags: bool = bool(net.host_settings.get("show_name_tags", true))

	if m.modal_subtitle:
		m.modal_subtitle.text = "Story Mode Convoy Rules" if is_story else "Escape Survival Rules"
	_modal_is_story = is_story

	if m.modal_atmosphere_box:
		m.modal_atmosphere_box.visible = not is_story
	if m.modal_flashlight_box:
		m.modal_flashlight_box.visible = not is_story
	if m.modal_enemy_reveal_box:
		m.modal_enemy_reveal_box.visible = not is_story
	if m.modal_enemy_voice_box:
		m.modal_enemy_voice_box.visible = not is_story
	if m.modal_days_box:
		m.modal_days_box.visible = not is_story
	if m.modal_revives_box:
		m.modal_revives_box.visible = not is_story

	if m.modal_atmosphere_option:
		m.modal_atmosphere_option.select(0 if atmos == "Midnight" else 1)

	if m.modal_flashlight_option:
		var f_idx := 0
		match raw_f_mode:
			"roles": f_idx = 0
			"roulette": f_idx = 1
			"crank": f_idx = 2
			"battery": f_idx = 3
			"normal": f_idx = 4
			"disabled": f_idx = 5
		m.modal_flashlight_option.select(f_idx)

	if m.modal_enemy_reveal_option:
		var e_idx := 0
		match raw_enemy_reveal:
			"triggered": e_idx = 0
			"immediate": e_idx = 1
			"delayed": e_idx = 2
		m.modal_enemy_reveal_option.select(e_idx)

	if m.modal_name_tags_check:
		m.modal_name_tags_check.button_pressed = show_tags
	if m.modal_enemy_voice_check:
		m.modal_enemy_voice_check.set_pressed_no_signal(enemy_hears_voice)
	if m.modal_days_option:
		var m_days: int = int(net.host_settings.get("max_days", 3))
		m.modal_days_option.select(0 if m_days <= 1 else (2 if m_days >= 5 else 1))
	if m.modal_revives_option:
		var r_day: int = int(net.host_settings.get("revives_per_day", 1))
		var r_idx := 1
		match r_day:
			0: r_idx = 0
			1: r_idx = 1
			2: r_idx = 2
			_: r_idx = 3
		m.modal_revives_option.select(r_idx)

	style_match_settings_modal(m._is_mobile_platform())
	m.match_settings_modal.visible = true


func on_modal_done_pressed() -> void:
	if m != null and m.match_settings_modal:
		m.match_settings_modal.visible = false


func on_modal_atmosphere_selected(idx: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	net.update_host_match_settings({
		"atmosphere": "Midnight" if idx == 0 else "Dusk"
	})


func on_modal_flashlight_selected(idx: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	var new_mode := "roles"
	match idx:
		0: new_mode = "roles"
		1: new_mode = "roulette"
		2: new_mode = "crank"
		3: new_mode = "battery"
		4: new_mode = "normal"
		5: new_mode = "disabled"
	net.update_host_match_settings({
		"flashlight_mode": new_mode,
		"flashlight_enabled": (new_mode != "disabled")
	})


func on_modal_enemy_reveal_selected(idx: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	var new_reveal := "triggered"
	match idx:
		0: new_reveal = "triggered"
		1: new_reveal = "immediate"
		2: new_reveal = "delayed"
	net.update_host_match_settings({
		"enemy_reveal": new_reveal
	})


func on_modal_name_tags_toggled(button_pressed: bool) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	net.update_host_match_settings({
		"show_name_tags": button_pressed
	})


func on_modal_enemy_voice_toggled(button_pressed: bool) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	net.update_host_match_settings({
		"enemy_hears_voice": button_pressed
	})


func setup_survival_modal_toggles() -> void:
	if m == null:
		return
	var vbox := m.get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox") as VBoxContainer
	if not vbox:
		return
	var done_idx: int = m.modal_done_button.get_index() if m.modal_done_button else vbox.get_child_count()

	var days_box := HBoxContainer.new()
	days_box.name = "ModalDaysBox"
	var days_lbl := Label.new()
	days_lbl.text = "Survival Days:"
	days_box.add_child(days_lbl)
	var days_opt := OptionButton.new()
	days_opt.name = "ModalDaysOption"
	days_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	days_opt.add_item("1 Day (Sudden Death)", 0)
	days_opt.add_item("3 Days (Classic)", 1)
	days_opt.add_item("5 Days (Extended)", 2)
	days_opt.select(1)
	days_opt.item_selected.connect(m._on_modal_days_selected)
	days_box.add_child(days_opt)
	vbox.add_child(days_box)
	vbox.move_child(days_box, done_idx)
	m.modal_days_box = days_box
	m.modal_days_option = days_opt

	var rev_box := HBoxContainer.new()
	rev_box.name = "ModalRevivesBox"
	var rev_lbl := Label.new()
	rev_lbl.text = "Team Revive:"
	rev_box.add_child(rev_lbl)
	var rev_opt := OptionButton.new()
	rev_opt.name = "ModalRevivesOption"
	rev_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rev_opt.add_item("Disabled (Instant Death)", 0)
	rev_opt.add_item("1 Revive / Day", 1)
	rev_opt.add_item("2 Revives / Day", 2)
	rev_opt.add_item("Unlimited Revives", 3)
	rev_opt.select(1)
	rev_opt.item_selected.connect(m._on_modal_revives_selected)
	rev_box.add_child(rev_opt)
	vbox.add_child(rev_box)
	vbox.move_child(rev_box, done_idx + 1)
	m.modal_revives_box = rev_box
	m.modal_revives_option = rev_opt

	var voice_box := HBoxContainer.new()
	voice_box.name = "ModalEnemyVoiceBox"
	var voice_lbl := Label.new()
	voice_lbl.name = "EnemyVoiceLabel"
	voice_lbl.text = "Enemy Hears Voice:"
	voice_box.add_child(voice_lbl)
	var voice_chk := CheckBox.new()
	voice_chk.name = "ModalEnemyVoiceCheck"
	voice_chk.button_pressed = true
	voice_chk.toggled.connect(m._on_modal_enemy_voice_toggled)
	voice_box.add_child(voice_chk)
	vbox.add_child(voice_box)
	vbox.move_child(voice_box, done_idx + 2)
	m.modal_enemy_voice_box = voice_box
	m.modal_enemy_voice_check = voice_chk

	style_match_settings_modal(m._is_mobile_platform())


func on_modal_days_selected(idx: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	var days := 3
	match idx:
		0: days = 1
		1: days = 3
		2: days = 5
	net.update_host_match_settings({
		"max_days": days,
		"three_day_cycle": (days > 1)
	})


func on_modal_revives_selected(idx: int) -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.multiplayer.is_server():
		return
	var rev := 1
	match idx:
		0: rev = 0
		1: rev = 1
		2: rev = 2
		3: rev = -1
	net.update_host_match_settings({
		"revives_per_day": rev,
		"revive_enabled": (rev != 0)
	})


func style_match_settings_modal(is_mobile: bool) -> void:
	if m == null:
		return
	var card := m.get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard") as PanelContainer
	var vbox := m.get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox") as VBoxContainer
	if not card or not vbox:
		return

	var card_w: int = 900 if is_mobile else 560
	var lbl_w: int = 220 if is_mobile else 155
	var row_h: int = 54 if is_mobile else 36
	var text_sz: int = 18 if is_mobile else 13

	card.custom_minimum_size = Vector2(card_w, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.03, 0.03, 0.03, 0.96)
	card_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(0)
	card_sb.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", card_sb)
	vbox.add_theme_constant_override("separation", 14 if is_mobile else 10)

	var title_lbl := vbox.get_node_or_null("ModalTitle") as Label
	if title_lbl:
		title_lbl.add_theme_font_size_override("font_size", 26 if is_mobile else 19)
	var sub_lbl := vbox.get_node_or_null("ModalSubtitle") as Label
	if sub_lbl:
		sub_lbl.add_theme_font_size_override("font_size", 15 if is_mobile else 12)

	var name_tags_box := vbox.get_node_or_null("ModalNameTagsBox") as HBoxContainer
	if name_tags_box and name_tags_box.get_node_or_null("NameTagsLabel") == null:
		var nt_lbl := Label.new()
		nt_lbl.name = "NameTagsLabel"
		nt_lbl.text = "3D Name Tags:"
		name_tags_box.add_child(nt_lbl)
		name_tags_box.move_child(nt_lbl, 0)

	if _modal_tab_bar == null or not is_instance_valid(_modal_tab_bar):
		_modal_tab_bar = HBoxContainer.new()
		_modal_tab_bar.name = "ModalTabBar"
		_modal_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_child(_modal_tab_bar)
		var sep_node: Node = vbox.get_node_or_null("ModalSep")
		var insert_idx: int = sep_node.get_index() + 1 if sep_node else 2
		vbox.move_child(_modal_tab_bar, insert_idx)
		for tab_key in ["WORLD", "SURVIVAL"]:
			var t_btn := Button.new()
			t_btn.text = tab_key
			t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t_btn.focus_mode = Control.FOCUS_NONE
			t_btn.pressed.connect(func() -> void: select_modal_tab(tab_key))
			_modal_tab_bar.add_child(t_btn)
			_modal_tab_buttons[tab_key] = t_btn

	_modal_tab_bar.visible = not _modal_is_story
	_modal_tab_bar.add_theme_constant_override("separation", 12 if is_mobile else 8)
	for k in _modal_tab_buttons.keys():
		var t_btn: Button = _modal_tab_buttons[k]
		if t_btn:
			t_btn.custom_minimum_size = Vector2(0, 50 if is_mobile else 36)
			t_btn.add_theme_font_size_override("font_size", 18 if is_mobile else 13)

	if m.modal_atmosphere_box and m.modal_atmosphere_option:
		m._sync_segmented_row(m.modal_atmosphere_box, m.modal_atmosphere_option, ["Midnight", "Dusk"], is_mobile, true)
	if m.modal_flashlight_box and m.modal_flashlight_option:
		m._sync_segmented_row(m.modal_flashlight_box, m.modal_flashlight_option, ["Squad Roles", "Roulette", "Hand-Crank", "Battery", "Classic", "Disabled"], is_mobile, true)
	if m.modal_enemy_reveal_box and m.modal_enemy_reveal_option:
		m._sync_segmented_row(m.modal_enemy_reveal_box, m.modal_enemy_reveal_option, ["Triggered", "Immediate", "60s Grace"], is_mobile, true)
	if m.modal_days_box and m.modal_days_option:
		m._sync_segmented_row(m.modal_days_box, m.modal_days_option, ["1 Day", "3 Days", "5 Days"], is_mobile, true)
	if m.modal_revives_box and m.modal_revives_option:
		m._sync_segmented_row(m.modal_revives_box, m.modal_revives_option, ["Disabled", "1 / Day", "2 / Day", "Unlimited"], is_mobile, true)
	if name_tags_box and m.modal_name_tags_check:
		m._sync_bool_toggle_row(name_tags_box, m.modal_name_tags_check, is_mobile)
	if m.modal_enemy_voice_box and m.modal_enemy_voice_check:
		m._sync_bool_toggle_row(m.modal_enemy_voice_box, m.modal_enemy_voice_check, is_mobile)

	for child in vbox.get_children():
		if child is HBoxContainer and child != _modal_tab_bar:
			m._style_options_row(child, lbl_w, row_h, text_sz)

	select_modal_tab("SURVIVAL" if _modal_is_story else _active_modal_tab)

	if m.modal_done_button:
		m.modal_done_button.custom_minimum_size.y = 52 if is_mobile else 40
		m.modal_done_button.add_theme_font_size_override("font_size", text_sz)
		m._style_bw_inverted_button(m.modal_done_button, true, 16, 8)


func select_modal_tab(tab_key: String) -> void:
	if m == null:
		return
	_active_modal_tab = tab_key
	var is_world: bool = (tab_key == "WORLD") and (not _modal_is_story)
	var is_survival: bool = (tab_key == "SURVIVAL") or _modal_is_story
	if m.modal_atmosphere_box: m.modal_atmosphere_box.visible = is_world
	if m.modal_flashlight_box: m.modal_flashlight_box.visible = is_world
	if m.modal_enemy_reveal_box: m.modal_enemy_reveal_box.visible = is_world
	if m.modal_days_box: m.modal_days_box.visible = is_survival and (not _modal_is_story)
	if m.modal_revives_box: m.modal_revives_box.visible = is_survival and (not _modal_is_story)
	var name_tags_box := m.get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalNameTagsBox") as HBoxContainer
	if name_tags_box: name_tags_box.visible = is_survival
	if m.modal_enemy_voice_box: m.modal_enemy_voice_box.visible = is_survival

	for k in _modal_tab_buttons.keys():
		var btn: Button = _modal_tab_buttons[k]
		if not btn:
			continue
		var is_sel: bool = (str(k) == tab_key)
		m._style_bw_inverted_button(btn, is_sel, 12, 6)


func ensure_lobby_stage_3d() -> void:
	if m == null:
		return
	if m._lobby_stage_container != null and is_instance_valid(m._lobby_stage_container):
		return
	var cont := SubViewportContainer.new()
	cont.name = "LobbyStage3DContainer"
	cont.set_anchors_preset(Control.PRESET_FULL_RECT)
	cont.stretch = true
	cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cont.visible = false
	m.add_child(cont)
	var cc: Node = m.get_node_or_null("CenterContainer")
	if cc and cc.get_parent() == m:
		m.move_child(cont, cc.get_index())
	else:
		m.move_child(cont, 1)

	var vp := SubViewport.new()
	vp.name = "LobbyStage3DViewport"
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	cont.add_child(vp)

	var stage: Node3D = LOBBY_STAGE_3D_SCRIPT.new()
	stage.name = "LobbyStage3D"
	vp.add_child(stage)
	stage.set_process(false)
	m._lobby_stage_container = cont
	m._lobby_stage_3d = stage


func update_lobby_loadout_panel(net: Node, my_id: int, is_host: bool, is_story: bool, raw_f_mode: String, taken_story_chars: Dictionary, is_mobile: bool) -> void:
	if m == null or not m.lobby_panel:
		return
	if _lobby_loadout_panel == null or not is_instance_valid(_lobby_loadout_panel):
		_lobby_loadout_panel = PanelContainer.new()
		_lobby_loadout_panel.name = "LobbyLoadoutPanel"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.03, 0.03, 0.94)
		sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(0)
		sb.set_content_margin_all(10)
		_lobby_loadout_panel.add_theme_stylebox_override("panel", sb)
		m.lobby_panel.add_child(_lobby_loadout_panel)
		var l_btns: Node = m.lobby_panel.get_node_or_null("LobbyButtonsBox")
		if l_btns and l_btns.get_parent() == m.lobby_panel:
			m.lobby_panel.move_child(_lobby_loadout_panel, l_btns.get_index())

	for ch in _lobby_loadout_panel.get_children():
		ch.queue_free()

	var my_info: Dictionary = net.players.get(my_id, {})
	var my_char: String = str(my_info.get("character", "random"))
	var my_role: String = str(my_info.get("role", "random"))
	var my_ready: bool = bool(my_info.get("ready", my_id == 1))
	var char_locked: bool = my_ready if is_story else (my_ready and not is_host)
	var role_locked: bool = my_ready and not is_host

	var panel_sb := _lobby_loadout_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if panel_sb:
		panel_sb.content_margin_left = 10.0
		panel_sb.content_margin_right = 10.0
		panel_sb.content_margin_top = 5.0 if is_mobile else 10.0
		panel_sb.content_margin_bottom = 5.0 if is_mobile else 10.0

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4 if is_mobile else 6)
	_lobby_loadout_panel.add_child(vbox)

	var btn_h: int = 68 if is_mobile else 32
	var arrow_w: int = 76 if is_mobile else 34
	var lbl_w: int = 105 if is_mobile else 88
	var font_sz: int = 21 if is_mobile else 12

	var btn_sb := StyleBoxFlat.new()
	btn_sb.bg_color = Color(0.04, 0.04, 0.04, 0.94)
	btn_sb.border_color = Color(0.88, 0.88, 0.88, 0.56)
	btn_sb.set_border_width_all(1)
	btn_sb.set_corner_radius_all(0)

	var btn_hover := btn_sb.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.16, 0.16, 0.16, 0.96)
	btn_hover.border_color = Color(1.0, 1.0, 1.0, 0.95)

	var btn_pressed := btn_sb.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = Color(0.94, 0.94, 0.94, 0.98)
	btn_pressed.border_color = Color(1.0, 1.0, 1.0, 1.0)

	var make_stepper_col := func(title_text: String, val_text: String, is_locked: bool, on_prev: Callable, on_next: Callable, parent_box: BoxContainer) -> void:
		if is_mobile:
			var col := VBoxContainer.new()
			col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			col.add_theme_constant_override("separation", 2)
			parent_box.add_child(col)

			var lbl := Label.new()
			lbl.text = title_text
			lbl.add_theme_font_size_override("font_size", 14)
			lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
			col.add_child(lbl)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			col.add_child(row)

			var prev_btn := Button.new()
			prev_btn.text = "◀"
			prev_btn.custom_minimum_size = Vector2(arrow_w, btn_h)
			prev_btn.focus_mode = Control.FOCUS_NONE
			prev_btn.disabled = is_locked
			prev_btn.add_theme_font_size_override("font_size", font_sz)
			prev_btn.add_theme_stylebox_override("normal", btn_sb)
			prev_btn.add_theme_stylebox_override("hover", btn_hover)
			prev_btn.add_theme_stylebox_override("pressed", btn_pressed)
			prev_btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			prev_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))
			prev_btn.pressed.connect(on_prev)
			row.add_child(prev_btn)

			var val_panel := PanelContainer.new()
			val_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_panel.custom_minimum_size = Vector2(0, btn_h)
			val_panel.add_theme_stylebox_override("panel", btn_sb)
			row.add_child(val_panel)

			var val_lbl := Label.new()
			val_lbl.text = val_text
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			val_lbl.add_theme_font_size_override("font_size", font_sz)
			val_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
			val_panel.add_child(val_lbl)

			var next_btn := Button.new()
			next_btn.text = "▶"
			next_btn.custom_minimum_size = Vector2(arrow_w, btn_h)
			next_btn.focus_mode = Control.FOCUS_NONE
			next_btn.disabled = is_locked
			next_btn.add_theme_font_size_override("font_size", font_sz)
			next_btn.add_theme_stylebox_override("normal", btn_sb)
			next_btn.add_theme_stylebox_override("hover", btn_hover)
			next_btn.add_theme_stylebox_override("pressed", btn_pressed)
			next_btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			next_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))
			next_btn.pressed.connect(on_next)
			row.add_child(next_btn)
		else:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			parent_box.add_child(row)

			var lbl := Label.new()
			lbl.text = title_text
			lbl.custom_minimum_size = Vector2(lbl_w, 0)
			lbl.add_theme_font_size_override("font_size", 11)
			lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
			row.add_child(lbl)

			var prev_btn := Button.new()
			prev_btn.text = "◀"
			prev_btn.custom_minimum_size = Vector2(arrow_w, btn_h)
			prev_btn.focus_mode = Control.FOCUS_NONE
			prev_btn.disabled = is_locked
			prev_btn.add_theme_font_size_override("font_size", font_sz)
			prev_btn.add_theme_stylebox_override("normal", btn_sb)
			prev_btn.add_theme_stylebox_override("hover", btn_hover)
			prev_btn.add_theme_stylebox_override("pressed", btn_pressed)
			prev_btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			prev_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))
			prev_btn.pressed.connect(on_prev)
			row.add_child(prev_btn)

			var val_panel := PanelContainer.new()
			val_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_panel.custom_minimum_size = Vector2(0, btn_h)
			val_panel.add_theme_stylebox_override("panel", btn_sb)
			row.add_child(val_panel)

			var val_lbl := Label.new()
			val_lbl.text = val_text
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			val_lbl.add_theme_font_size_override("font_size", font_sz)
			val_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
			val_panel.add_child(val_lbl)

			var next_btn := Button.new()
			next_btn.text = "▶"
			next_btn.custom_minimum_size = Vector2(arrow_w, btn_h)
			next_btn.focus_mode = Control.FOCUS_NONE
			next_btn.disabled = is_locked
			next_btn.add_theme_font_size_override("font_size", font_sz)
			next_btn.add_theme_stylebox_override("normal", btn_sb)
			next_btn.add_theme_stylebox_override("hover", btn_hover)
			next_btn.add_theme_stylebox_override("pressed", btn_pressed)
			next_btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			next_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))
			next_btn.pressed.connect(on_next)
			row.add_child(next_btn)

	var char_keys: Array[String] = ["random", "Syazril", "Aleysa", "Syahirul", "Amelya"]
	if not is_story:
		char_keys = ["Custom", "random", "Syazril", "Aleysa", "Syahirul", "Amelya"]
	var char_disp := "Random" if my_char == "random" or my_char.is_empty() else my_char
	var step_char := func(dir: int) -> void:
		var cur_i: int = maxi(0, char_keys.find(my_char))
		for step in range(1, char_keys.size() + 1):
			var cand_i: int = posmod(cur_i + dir * step, char_keys.size())
			var cand: String = char_keys[cand_i]
			var is_taken: bool = cand != "random" and cand != "Custom" and taken_story_chars.has(cand) and int(taken_story_chars[cand]) != my_id
			if not is_taken:
				net.request_set_story_character(my_id, cand)
				return

	var has_role_stepper: bool = (not is_story and raw_f_mode == "roles")
	var stepper_parent: BoxContainer = vbox
	if is_mobile:
		var cols_hbox := HBoxContainer.new()
		cols_hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols_hbox.add_theme_constant_override("separation", 16)
		vbox.add_child(cols_hbox)
		stepper_parent = cols_hbox

	make_stepper_col.call(
		"CHARACTER",
		char_disp,
		char_locked,
		func() -> void: step_char.call(-1),
		func() -> void: step_char.call(1),
		stepper_parent
	)

	if has_role_stepper:
		var role_keys: Array[String] = ["battery", "crank", "lantern", "uv", "random"]
		make_stepper_col.call(
			"FLASHLIGHT",
			get_role_display_name(my_role),
			role_locked,
			func() -> void:
				var cur_i: int = maxi(0, role_keys.find(my_role))
				net.request_set_role(my_id, role_keys[posmod(cur_i - 1, role_keys.size())]),
			func() -> void:
				var cur_i: int = maxi(0, role_keys.find(my_role))
				net.request_set_role(my_id, role_keys[posmod(cur_i + 1, role_keys.size())]),
			stepper_parent
		)

		var perk_lbl := Label.new()
		perk_lbl.text = "%s: %s" % [get_role_display_name(my_role), get_role_desc(my_role)]
		perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		perk_lbl.add_theme_font_size_override("font_size", 14 if is_mobile else 11)
		perk_lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.94))
		vbox.add_child(perk_lbl)


func get_role_display_name(role_key: String) -> String:
	match role_key:
		"battery": return "Battery Torch"
		"crank": return "Hand-Crank"
		"lantern": return "Lantern"
		"uv": return "UV Blacklight"
		_: return "Random Role"


func get_role_desc(role_key: String) -> String:
	match role_key:
		"battery": return "Long-range beam (18m). Uses batteries found in the house."
		"crank": return "Hold [C] to recharge infinite power. Makes cranking noise."
		"lantern": return "Wide 360° light. Illuminates the room, but draws attention."
		"uv": return "Purple beam. Reveals secret keypad codes and monster tracks."
		_: return "Mystery pick. Assigned an unpicked role when match begins."


func update_lobby_ui() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if not net or not m.lobby_panel.visible:
		return

	var is_host: bool = m.multiplayer.is_server()
	var my_id: int = m.multiplayer.get_unique_id()
	var is_mobile: bool = m._is_mobile_platform()

	apply_lobby_profile_layout(is_mobile)
	m.lobby_panel.add_theme_constant_override("separation", 6 if is_mobile else 8)
	if m.lobby_title:
		m.lobby_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		m.lobby_title.add_theme_font_size_override("font_size", 26 if is_mobile else 18)
	if m.lobby_settings_label:
		m.lobby_settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		m.lobby_settings_label.add_theme_font_size_override("font_size", 16 if is_mobile else 12)
	if m.player_count_label:
		m.player_count_label.add_theme_font_size_override("font_size", 16 if is_mobile else 13)
	if m.lobby_code_label:
		m.lobby_code_label.custom_minimum_size = Vector2(0, 0)
		m.lobby_code_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		m.lobby_code_label.add_theme_font_size_override("font_size", 22 if is_mobile else 16)
	if m.copy_code_button:
		m.copy_code_button.custom_minimum_size = Vector2(116, 40) if is_mobile else Vector2(78, 30)
		m.copy_code_button.add_theme_font_size_override("font_size", 17 if is_mobile else 12)
	if m.lobby_ip_label:
		m.lobby_ip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		m.lobby_ip_label.add_theme_font_size_override("font_size", 17 if is_mobile else 12)
	if m.copy_ip_button:
		m.copy_ip_button.custom_minimum_size = Vector2(120, 40) if is_mobile else Vector2(72, 28)
		m.copy_ip_button.add_theme_font_size_override("font_size", 16 if is_mobile else 11)
	if m.lobby_status_label:
		m.lobby_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.lobby_status_label.add_theme_font_size_override("font_size", 16 if is_mobile else 13)

	var l_name: String = str(net.host_settings.get("lobby_name", "Family House"))
	var raw_f_mode: String = str(net.host_settings.get("flashlight_mode", "roles"))
	var max_p: int = int(net.host_settings.get("max_players", 4))
	var g_mode: String = str(net.host_settings.get("game_mode", "story"))
	var is_story: bool = (g_mode == "story")
	var mode_title := "Story Mode" if is_story else "Escape"

	m.lobby_title.text = l_name.to_upper() if is_mobile else ("[ %s ] %s" % [mode_title.to_upper(), l_name.to_upper()])
	m.player_count_label.text = "%d / %d" % [net.players.size(), max_p]

	if m.lobby_settings_label:
		m.lobby_settings_label.visible = false

	if m.match_settings_button:
		m.match_settings_button.visible = is_host
	var lobby_cust_btn: Control = find_lobby_child("LobbyButtonsBox", m.lobby_panel.get_node_or_null("MobileLobbyColumns") as HBoxContainer, m.lobby_panel.get_node_or_null("DesktopLobbyScroll/DesktopLobbyVBox") as VBoxContainer)
	if lobby_cust_btn:
		var lc := lobby_cust_btn.find_child("LobbyCustomizeButton", true, false) as Button
		if lc:
			lc.visible = not is_story

	var has_room_code: bool = not str(net.current_room_code).is_empty()
	if has_room_code:
		m.lobby_code_row.visible = true
		m.lobby_code_label.text = str(net.current_room_code)
		m.lobby_ip_row.visible = false
		m.lobby_online_label.visible = false
		if net.is_webrtc_mode:
			m.lobby_online_label.text = "Online (Ready for squad)"
			m.lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
		elif not net.upnp_external_ip.is_empty() and net.upnp_external_ip != "Online":
			m.lobby_online_label.text = "Online & LAN Ready (Port %d)" % net.DEFAULT_PORT
			m.lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
		elif not net.upnp_status_message.is_empty():
			m.lobby_online_label.text = "%s" % net.upnp_status_message
			m.lobby_online_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.94))
		else:
			m.lobby_online_label.text = "Ready (Port %d)" % net.DEFAULT_PORT
			m.lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
	else:
		if net.is_webrtc_mode:
			m.lobby_code_row.visible = true
			m.lobby_code_label.text = "CONNECTING..."
			m.lobby_ip_row.visible = false
			m.lobby_online_label.visible = true
			m.lobby_online_label.text = "Connecting..."
			m.lobby_online_label.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.94))
		else:
			m.lobby_code_row.visible = false
			m.lobby_ip_row.visible = true
			var best_ip: String = net._get_best_host_ip() if is_host else "Host"
			m.lobby_ip_label.text = "LAN Host: %s:%d" % [best_ip, net.DEFAULT_PORT]
			m.lobby_online_label.visible = false

	for child in m.player_list_container.get_children():
		child.queue_free()

	var taken_story_chars: Dictionary = {}
	for l_pid in net.players:
		var l_info: Dictionary = net.players[l_pid]
		var l_char: String = str(l_info.get("character", "random"))
		if l_char in net.STORY_CHARACTERS:
			taken_story_chars[l_char] = int(l_pid)

	var all_ready: bool = true
	for peer_id in net.players:
		var p_info: Dictionary = net.players[peer_id]
		var p_name: String = str(p_info.get("name", "Player %d" % peer_id))
		var is_peer_ready: bool = bool(p_info.get("ready", peer_id == 1))
		var is_peer_host: bool = (peer_id == 1)
		var p_role: String = str(p_info.get("role", "random"))
		var p_char: String = str(p_info.get("character", "random"))

		if not is_peer_ready:
			all_ready = false

		var row := HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 50 if is_mobile else 32)
		row.add_theme_constant_override("separation", 14 if is_mobile else 10)

		var name_lbl := Label.new()
		var role_icon := "[HOST] " if is_peer_host else ""
		var you_tag := " (You)" if peer_id == my_id else ""
		name_lbl.text = "%s%s%s" % [role_icon, p_name, you_tag]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0) if is_peer_ready else Color(0.72, 0.72, 0.72, 1.0))
		name_lbl.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
		row.add_child(name_lbl)

		var char_badge := Label.new()
		char_badge.custom_minimum_size = Vector2(105 if is_mobile else 95, 0)
		var disp_char := "Random" if p_char == "random" or p_char.is_empty() else p_char
		char_badge.text = disp_char
		char_badge.add_theme_color_override("font_color", Color(0.90, 0.90, 0.90, 1.0) if is_peer_ready else Color(0.74, 0.74, 0.74, 1.0))
		char_badge.add_theme_font_size_override("font_size", 15 if is_mobile else 12)
		row.add_child(char_badge)

		if not is_story:
			var role_badge := Label.new()
			role_badge.custom_minimum_size = Vector2(120 if is_mobile else 105, 0)
			if raw_f_mode == "roles":
				role_badge.text = get_role_display_name(p_role)
				role_badge.add_theme_color_override("font_color", Color(0.84, 0.84, 0.84, 1.0))
			elif raw_f_mode == "roulette":
				role_badge.text = "Mystery Role"
				role_badge.add_theme_color_override("font_color", Color(0.84, 0.84, 0.84, 1.0))
			else:
				match raw_f_mode:
					"crank": role_badge.text = "Hand-Crank"
					"battery": role_badge.text = "Battery Torch"
					"normal": role_badge.text = "Standard Torch"
					"disabled": role_badge.text = "Pitch Black"
				role_badge.add_theme_color_override("font_color", Color(0.74, 0.74, 0.74, 1.0))
			role_badge.add_theme_font_size_override("font_size", 15 if is_mobile else 12)
			row.add_child(role_badge)

		var status_badge := Label.new()
		status_badge.custom_minimum_size = Vector2(85 if is_mobile else 75, 0)
		status_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if is_peer_ready:
			status_badge.text = "READY" if is_mobile else "[ READY ]"
			status_badge.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))
		else:
			status_badge.text = "WAIT" if is_mobile else "[ WAITING ]"
			status_badge.add_theme_color_override("font_color", Color(0.62, 0.62, 0.62, 0.92))
		status_badge.add_theme_font_size_override("font_size", 14 if is_mobile else 11)
		row.add_child(status_badge)

		m.player_list_container.add_child(row)

	update_lobby_loadout_panel(net, my_id, is_host, is_story, raw_f_mode, taken_story_chars, is_mobile)
	if m._lobby_stage_3d and is_instance_valid(m._lobby_stage_3d):
		if m._lobby_stage_3d.has_method("set_mobile_framing"):
			m._lobby_stage_3d.set_mobile_framing(is_mobile)
		if m._lobby_stage_3d.has_method("sync_players"):
			m._lobby_stage_3d.sync_players(net.players, my_id, is_story, raw_f_mode)

	if m.role_brief_card:
		m.role_brief_card.visible = false
	apply_lobby_profile_layout(is_mobile)
	if m.role_desc_label:
		var my_info_d: Dictionary = net.players.get(my_id, {})
		var my_char_d: String = str(my_info_d.get("character", "random"))
		var my_char_disp := "Random" if my_char_d == "random" or my_char_d.is_empty() else my_char_d
		if is_story:
			var my_ready_d: bool = bool(my_info_d.get("ready", false))
			if my_char_d == "random" or my_char_d.is_empty():
				m.role_desc_label.text = "Character: Random. Press READY to lock in, or pick Syazril, Aleysa, Syahirul, or Amelya."
			elif my_ready_d:
				m.role_desc_label.text = "Character Locked: %s. Press UNREADY if you want to swap character." % my_char_d
			else:
				m.role_desc_label.text = "Selected: %s. Press READY to lock this character for yourself." % my_char_d
		else:
			var my_role_d: String = str(my_info_d.get("role", "random"))
			var role_part := ""
			if raw_f_mode == "roles":
				role_part = "  •  %s: %s" % [get_role_display_name(my_role_d), get_role_desc(my_role_d)]
			elif raw_f_mode == "roulette":
				role_part = "  •  Mystery Roulette: Flashlight role assigned upon start."
			else:
				role_part = "  •  Flashlight: %s" % raw_f_mode.capitalize()
			m.role_desc_label.text = "Character: %s (Duplicates allowed)%s" % [my_char_disp, role_part]

	var my_info: Dictionary = net.players.get(my_id, {})
	m.is_local_ready = bool(my_info.get("ready", false))
	if is_host:
		m.ready_button.visible = is_story
		if is_story:
			m.ready_button.text = "UNREADY" if m.is_local_ready else "READY"
		m.start_game_button.visible = true

		var can_start: bool = all_ready
		m.start_game_button.disabled = not can_start
		if can_start:
			if net.players.size() > 1:
				m.lobby_status_label.text = "All players ready! Ready to start."
			else:
				m.lobby_status_label.text = "Ready to start solo or wait for others."
			m.lobby_status_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
		else:
			m.lobby_status_label.text = "Pick your character and press READY to lock in." if is_story else "Waiting for squad members to ready up..."
			m.lobby_status_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.94))
	else:
		m.start_game_button.visible = false
		m.ready_button.visible = true
		m.ready_button.text = "UNREADY" if m.is_local_ready else "READY"

		if all_ready:
			m.lobby_status_label.text = "Squad is ready! Waiting for host to start..."
			m.lobby_status_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
		else:
			m.lobby_status_label.text = "Pick a character and press READY to lock in." if is_story else "Click READY when you are ready."
			m.lobby_status_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.94))

	style_lobby_primary_buttons(m.is_local_ready, all_ready)


func style_lobby_primary_buttons(is_ready_state: bool, can_start: bool) -> void:
	if m == null:
		return
	if m.ready_button and is_instance_valid(m.ready_button):
		m.ready_button.size_flags_stretch_ratio = 1.35
		if is_ready_state:
			var unready_sb := StyleBoxFlat.new()
			unready_sb.bg_color = Color(0.05, 0.05, 0.05, 0.96)
			unready_sb.border_color = Color(0.96, 0.96, 0.96, 0.92)
			unready_sb.set_border_width_all(2)
			unready_sb.set_corner_radius_all(0)
			var unready_hover := unready_sb.duplicate() as StyleBoxFlat
			unready_hover.bg_color = Color(0.16, 0.16, 0.16, 0.98)
			m.ready_button.add_theme_stylebox_override("normal", unready_sb)
			m.ready_button.add_theme_stylebox_override("hover", unready_hover)
			m.ready_button.add_theme_stylebox_override("pressed", unready_hover)
			m.ready_button.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
			m.ready_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		else:
			m._style_bw_inverted_button(m.ready_button, true, 16, 8)

	if m.start_game_button and is_instance_valid(m.start_game_button):
		m.start_game_button.size_flags_stretch_ratio = 1.35
		if can_start:
			m._style_bw_inverted_button(m.start_game_button, true, 16, 8)
		else:
			var muted_sb := StyleBoxFlat.new()
			muted_sb.bg_color = Color(0.04, 0.04, 0.04, 0.68)
			muted_sb.border_color = Color(0.45, 0.45, 0.45, 0.30)
			muted_sb.set_border_width_all(1)
			muted_sb.set_corner_radius_all(0)
			m.start_game_button.add_theme_stylebox_override("normal", muted_sb)
			m.start_game_button.add_theme_stylebox_override("disabled", muted_sb)
			m.start_game_button.add_theme_color_override("font_disabled_color", Color(0.46, 0.46, 0.46, 0.80))


func on_ready_button_pressed() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		m.is_local_ready = not m.is_local_ready
		if m.multiplayer.is_server():
			net.set_player_ready(m.is_local_ready)
		else:
			net.set_player_ready.rpc_id(1, m.is_local_ready)


func on_start_game_pressed() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net and m.multiplayer.is_server():
		if net.has_method("host_start_game"):
			net.host_start_game()
		else:
			net.start_game.rpc()


func on_leave_lobby_pressed() -> void:
	if m == null:
		return
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net:
		net.disconnect_game()
	m._show_main_buttons()
