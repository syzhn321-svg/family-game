extends RefCounted

## Handles the Plug-and-Play Custom Survivor 3-slot hub, delete confirmation
## popup, avatar editor modal, 3D preview viewport, and cosmetic light modes.

const RETRO_SKELETON_SCRIPT := preload("res://scripts/retro_skeleton.gd")

const CUSTOMIZE_GENDER_NAMES := ["Male", "Female"]
const CUSTOMIZE_SKIN_NAMES := ["Fair", "Warm", "Tan", "Brown", "Deep"]
const CUSTOMIZE_SKIN_COLORS := ["#ebc4a8", "#d6a682", "#b38563", "#8c6145", "#5c3d2b"]
const CUSTOMIZE_FACE_NAMES := ["Calm", "Stern", "Tired", "Cheerful", "Scared", "Derp", "Shocked", "Smug", "Gremlin", "Silly Wink", "Dizzy"]
const CUSTOMIZE_HAIR_NAMES := ["Short", "Parted", "Long", "Bald", "Afro", "Spiky", "Mohawk", "Ponytail", "Twin Pigtails", "Curly Bob", "Pompadour", "Bowl Cut"]
const CUSTOMIZE_HAIR_COLORS := ["#1c1c21", "#422b1d", "#733022", "#c49c54", "#6e737b"]
const CUSTOMIZE_HAIR_COLOR_NAMES := ["Black", "Brown", "Auburn", "Blonde", "Gray"]
const CUSTOMIZE_TOP_NAMES := ["Tee", "Hoodie", "Jacket", "Hi-Vis Vest [REFLECT]", "Tuxedo", "Hospital Gown [UV/ECG]", "Cardboard Armor", "Rider Jacket [REFLECT]", "Firefighter Coat [REFLECT]", "Sequin Jacket [REFLECT]", "Glow Skeleton [GLOW/UV]", "UV Lab Coat [UV]", "UV Splatter [UV]", "ECG Tech Jacket [STATE]", "Star Pajamas [GLOW]"]
const CUSTOMIZE_TOP_COLORS := ["#24344d", "#7a1d28", "#2d4a3a", "#26282e", "#d4cfc2", "#8f6b29"]
const CUSTOMIZE_TOP_COLOR_NAMES := ["Navy", "Crimson", "Olive", "Charcoal", "Cream", "Mustard"]
const CUSTOMIZE_PANTS_COLORS := ["#1c2438", "#26282e", "#7a6b52", "#32402d", "#141417"]
const CUSTOMIZE_PANTS_COLOR_NAMES := ["Jeans", "Charcoal", "Khaki", "Olive", "Black"]
const CUSTOMIZE_SHOES_NAMES := ["Classic", "LED Sneakers [MOVE]", "Glow Shoes [GLOW]"]
const CUSTOMIZE_ACCESSORY_NAMES := ["None", "Headscarf", "Beanie", "Cap", "Hardhat", "Moto Helmet [GLINT]", "Tactical [NVG]", "Paper Bag [STATE]", "Traffic Cone [REFLECT]", "Pumpkin", "Glasses [GLINT]", "Cool Shades [GLINT]", "Clown Nose", "Surgical Mask", "Hockey Mask", "Angel Halo", "Devil Horns", "Backpack", "Jetpack [MOVE]", "Tinfoil Hat [REFLECT]", "VOIP Visor [MIC]", "Propeller Beanie [MOVE]", "Miner Hardhat [EMF]", "Glowstick Set [GLOW]", "Phosphor Skull [GLOW]", "Star Stickers [GLOW/UV]"]

var m: Control = null

var _customize_modal: ColorRect = null
var _avatar_delete_confirm_popup: Control = null
var _customize_preview_root: Node3D = null
var _customize_preview_skel: Node3D = null
var _draft_avatar: Dictionary = {}
var _active_customize_tab: String = "APPEARANCE"
var _cust_tab_buttons: Dictionary = {}
var _cust_appearance_rows: Array[Control] = []
var _cust_outfit_rows: Array[Control] = []
var _cust_rgb_boxes: Dictionary = {}
var _cust_is_dragging: bool = false
var _cust_auto_spin_pause: float = 0.0
var _editing_slot_idx: int = 0
var _draft_slot_name: String = ""
var _cust_name_edit: LineEdit = null
var _cust_preview_light_mode: String = "LIGHT"
var _cust_preview_env: Environment = null
var _cust_preview_dir_light: DirectionalLight3D = null
var _cust_preview_spot: SpotLight3D = null
var _cust_preview_light_btns: Dictionary = {}
var _cust_preview_t: float = 0.0


func _init(p_menu: Control) -> void:
	m = p_menu


func cleanup() -> void:
	dismiss_delete_avatar_confirm_popup()
	if _customize_modal and is_instance_valid(_customize_modal):
		if _customize_modal.get_parent():
			_customize_modal.get_parent().remove_child(_customize_modal)
		_customize_modal.queue_free()
	_customize_modal = null
	_customize_preview_root = null
	_customize_preview_skel = null
	_cust_tab_buttons.clear()
	_cust_appearance_rows.clear()
	_cust_outfit_rows.clear()
	_cust_rgb_boxes.clear()
	_cust_preview_light_btns.clear()
	_cust_name_edit = null
	_cust_preview_env = null
	_cust_preview_dir_light = null
	_cust_preview_spot = null
	m = null


func process_preview(delta: float) -> void:
	if _customize_modal and _customize_modal.visible and _customize_preview_skel and is_instance_valid(_customize_preview_skel):
		if _cust_auto_spin_pause > 0.0:
			_cust_auto_spin_pause = maxf(0.0, _cust_auto_spin_pause - delta)
		elif not _cust_is_dragging:
			_customize_preview_skel.rotate_y(delta * 0.45)
		tick_customize_preview_cosmetics(delta)


func handle_back_pressed() -> bool:
	if _avatar_delete_confirm_popup and is_instance_valid(_avatar_delete_confirm_popup) and _avatar_delete_confirm_popup.visible:
		dismiss_delete_avatar_confirm_popup()
		return true
	if _customize_modal and is_instance_valid(_customize_modal) and _customize_modal.visible:
		_customize_modal.queue_free()
		_customize_modal = null
		return true
	return false


func setup_customize_buttons() -> void:
	if m == null:
		return
	var main_btns: VBoxContainer = m.main_buttons_container
	var opts_btn: Button = m.options_button
	if main_btns and main_btns.get_node_or_null("CustomizeButton") == null:
		var btn := Button.new()
		btn.name = "CustomizeButton"
		btn.text = "CUSTOMIZE"
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(m._open_customize_modal)
		main_btns.add_child(btn)
		if opts_btn and opts_btn.get_parent() == main_btns:
			main_btns.move_child(btn, opts_btn.get_index())

	var right_actions := m.get_node_or_null("MobileMainLayout/SplitHBox/RightActions") as VBoxContainer
	var mob_opts_btn: Button = m.mobile_options_button
	if right_actions and right_actions.get_node_or_null("MobileCustomizeButton") == null:
		var m_btn := Button.new()
		m_btn.name = "MobileCustomizeButton"
		m_btn.text = "CUSTOMIZE"
		m_btn.custom_minimum_size = Vector2(0, 56)
		m_btn.focus_mode = Control.FOCUS_NONE
		m_btn.add_theme_font_size_override("font_size", 20)
		m_btn.pressed.connect(m._open_customize_modal)
		right_actions.add_child(m_btn)
		if mob_opts_btn and mob_opts_btn.get_parent() == right_actions:
			right_actions.move_child(m_btn, mob_opts_btn.get_index())

	var lobby_btns := m.get_node_or_null("CenterContainer/VBoxContainer/LobbyPanel/LobbyButtonsBox") as VBoxContainer
	var match_btn: Button = m.match_settings_button
	if lobby_btns and lobby_btns.find_child("LobbyCustomizeButton", true, false) == null:
		var l_btn := Button.new()
		l_btn.name = "LobbyCustomizeButton"
		l_btn.text = "CUSTOMIZE SURVIVOR"
		l_btn.custom_minimum_size = Vector2(0, 40)
		l_btn.focus_mode = Control.FOCUS_NONE
		l_btn.pressed.connect(m._open_customize_modal)
		lobby_btns.add_child(l_btn)
		if match_btn and match_btn.get_parent() == lobby_btns:
			lobby_btns.move_child(l_btn, match_btn.get_index())


func open_customize_modal() -> void:
	open_customize_slots_hub()


func open_customize_slots_hub() -> void:
	if m == null:
		return
	dismiss_delete_avatar_confirm_popup()
	if _customize_modal and is_instance_valid(_customize_modal):
		if _customize_modal.get_parent():
			_customize_modal.get_parent().remove_child(_customize_modal)
		_customize_modal.queue_free()
		_customize_modal = null
	_customize_preview_root = null
	_customize_preview_skel = null

	var is_mobile: bool = m._is_mobile_platform()
	_customize_modal = ColorRect.new()
	_customize_modal.name = "CustomizeModal"
	_customize_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_customize_modal.color = Color(0.0, 0.0, 0.0, 0.82)
	m.add_child(_customize_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_customize_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1060 if is_mobile else 880, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.03, 0.03, 0.03, 0.96)
	card_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(0)
	card_sb.set_content_margin_all(22)
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "SELECT SURVIVOR SLOT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26 if is_mobile else 20)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	vbox.add_child(title)

	var slots_hbox := HBoxContainer.new()
	slots_hbox.add_theme_constant_override("separation", 18)
	slots_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(slots_hbox)

	var save_mgr: Node = m.get_node_or_null("/root/SaveManager")
	var slots: Array = save_mgr.get_saved_avatars() if (save_mgr and save_mgr.has_method("get_saved_avatars")) else [null, null, null]
	var active_slot: int = int(save_mgr.get_active_avatar_slot()) if (save_mgr and save_mgr.has_method("get_active_avatar_slot")) else 0

	var sil_mat := StandardMaterial3D.new()
	sil_mat.albedo_color = Color(0.22, 0.22, 0.22)
	sil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in range(3):
		var slot_data = slots[i] if i < slots.size() else null
		var is_empty: bool = not (slot_data is Dictionary)
		var is_active: bool = (not is_empty) and (i == active_slot)

		var slot_card := PanelContainer.new()
		slot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_card.custom_minimum_size = Vector2(280 if is_mobile else 240, 0)
		var sc_sb := StyleBoxFlat.new()
		sc_sb.bg_color = Color(0.05, 0.05, 0.05, 0.96) if is_active else Color(0.03, 0.03, 0.03, 0.94)
		sc_sb.border_color = Color(0.96, 0.96, 0.96, 0.92) if is_active else Color(1.0, 1.0, 1.0, 0.24)
		sc_sb.set_border_width_all(2 if is_active else 1)
		sc_sb.set_corner_radius_all(0)
		sc_sb.set_content_margin_all(12)
		slot_card.add_theme_stylebox_override("panel", sc_sb)
		slots_hbox.add_child(slot_card)

		var s_vbox := VBoxContainer.new()
		s_vbox.add_theme_constant_override("separation", 10)
		slot_card.add_child(s_vbox)

		var s_title := Label.new()
		s_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s_title.add_theme_font_size_override("font_size", 18 if is_mobile else 15)
		if is_empty:
			s_title.text = "SLOT %d (EMPTY)" % (i + 1)
			s_title.add_theme_color_override("font_color", Color(0.56, 0.56, 0.56))
		else:
			var s_name := str(slot_data.get("name", "Survivor %d" % (i + 1)))
			s_title.text = ("%s (ACTIVE)" % s_name) if is_active else s_name
			s_title.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98) if is_active else Color(0.84, 0.84, 0.84))
		s_vbox.add_child(s_title)

		var vp_box := PanelContainer.new()
		vp_box.custom_minimum_size = Vector2(0, 270 if is_mobile else 240)
		var vp_sb := StyleBoxFlat.new()
		vp_sb.bg_color = Color(0.025, 0.025, 0.025, 1.0)
		vp_sb.border_color = Color(1.0, 1.0, 1.0, 0.16)
		vp_sb.set_border_width_all(1)
		vp_sb.set_corner_radius_all(0)
		vp_box.add_theme_stylebox_override("panel", vp_sb)
		s_vbox.add_child(vp_box)

		var vpc := SubViewportContainer.new()
		vpc.stretch = true
		vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vp_box.add_child(vpc)

		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.size_changed.connect(func() -> void:
			if is_instance_valid(vp):
				vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		)
		vpc.add_child(vp)

		var env := Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.03, 0.03, 0.03)
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.76, 0.76, 0.76)
		env.ambient_light_energy = 0.75
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)

		var dl := DirectionalLight3D.new()
		dl.rotation_degrees = Vector3(-32.0, 35.0, 0.0)
		dl.light_energy = 1.35
		vp.add_child(dl)

		var cam := Camera3D.new()
		cam.position = Vector3(0.0, 1.10, 2.35)
		cam.fov = 42.0
		vp.add_child(cam)
		cam.look_at(Vector3(0.0, 0.96, 0.0), Vector3.UP)

		if is_empty:
			var sil_skel: Node3D = RETRO_SKELETON_SCRIPT.create_character("Custom", { "gender": 0, "hair_style": 0, "top_style": 0, "accessory": 0 })
			sil_skel.rotation.y = PI
			apply_silhouette_material(sil_skel, sil_mat)
			vp.add_child(sil_skel)
		else:
			var av_dict: Dictionary = slot_data.get("avatar", {})
			var fig_skel: Node3D = RETRO_SKELETON_SCRIPT.create_character("Custom", av_dict)
			fig_skel.rotation.y = PI
			vp.add_child(fig_skel)

		var slot_idx: int = i
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		s_vbox.add_child(btn_row)

		var btn_h: int = 54 if is_mobile else 36
		var btn_sz: int = 18 if is_mobile else 13
		if is_empty:
			var create_btn := Button.new()
			create_btn.text = "CREATE"
			create_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			create_btn.custom_minimum_size.y = btn_h
			create_btn.focus_mode = Control.FOCUS_NONE
			create_btn.add_theme_font_size_override("font_size", btn_sz)
			create_btn.pressed.connect(func() -> void:
				_editing_slot_idx = slot_idx
				_draft_slot_name = "Survivor %d" % (slot_idx + 1)
				_draft_avatar = {
					"gender": 0, "skin": 1, "skin_color": "#d6a682", "face_style": 0,
					"hair_style": 0, "hair_color": "#1c1c21", "top_style": 0,
					"top_color": "#24344d", "pants_color": "#1c2438", "shoes_style": 0, "accessory": 0
				}
				rebuild_customize_modal()
			)
			btn_row.add_child(create_btn)
		else:
			if not is_active:
				var equip_btn := Button.new()
				equip_btn.text = "EQUIP"
				equip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				equip_btn.custom_minimum_size.y = btn_h
				equip_btn.focus_mode = Control.FOCUS_NONE
				equip_btn.add_theme_font_size_override("font_size", btn_sz)
				equip_btn.pressed.connect(func() -> void:
					if save_mgr and save_mgr.has_method("set_active_avatar_slot"):
						save_mgr.set_active_avatar_slot(slot_idx)
					var net: Node = m.get_node_or_null("/root/NetworkManager") if m != null else null
					if net and net.has_method("request_set_avatar") and slot_data.get("avatar") is Dictionary:
						net.request_set_avatar(slot_data["avatar"])
					open_customize_slots_hub()
				)
				btn_row.add_child(equip_btn)

			var edit_btn := Button.new()
			edit_btn.text = "EDIT"
			edit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			edit_btn.custom_minimum_size.y = btn_h
			edit_btn.focus_mode = Control.FOCUS_NONE
			edit_btn.add_theme_font_size_override("font_size", btn_sz)
			edit_btn.pressed.connect(func() -> void:
				_editing_slot_idx = slot_idx
				_draft_slot_name = str(slot_data.get("name", "Survivor %d" % (slot_idx + 1)))
				_draft_avatar = (slot_data.get("avatar", {}) as Dictionary).duplicate()
				rebuild_customize_modal()
			)
			btn_row.add_child(edit_btn)

			var slot_name: String = str(slot_data.get("name", "Survivor %d" % (slot_idx + 1)))
			var del_btn := Button.new()
			del_btn.name = "DeleteSlotButton_%d" % slot_idx
			del_btn.text = "DEL"
			del_btn.custom_minimum_size = Vector2(76 if is_mobile else 52, btn_h)
			del_btn.focus_mode = Control.FOCUS_NONE
			del_btn.add_theme_font_size_override("font_size", btn_sz)
			del_btn.pressed.connect(func() -> void:
				show_delete_avatar_confirm_popup(slot_idx, slot_name)
			)
			btn_row.add_child(del_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size.y = 54 if is_mobile else 38
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 19 if is_mobile else 14)
	close_btn.pressed.connect(func() -> void:
		dismiss_delete_avatar_confirm_popup()
		if _customize_modal and is_instance_valid(_customize_modal):
			_customize_modal.queue_free()
		_customize_modal = null
	)
	vbox.add_child(close_btn)


func dismiss_delete_avatar_confirm_popup() -> void:
	if _avatar_delete_confirm_popup and is_instance_valid(_avatar_delete_confirm_popup):
		if _avatar_delete_confirm_popup.get_parent():
			_avatar_delete_confirm_popup.get_parent().remove_child(_avatar_delete_confirm_popup)
		_avatar_delete_confirm_popup.queue_free()
	_avatar_delete_confirm_popup = null


func show_delete_avatar_confirm_popup(slot_idx: int, slot_name: String) -> void:
	if m == null:
		return
	dismiss_delete_avatar_confirm_popup()
	var is_mobile: bool = m._is_mobile_platform()

	var scrim := ColorRect.new()
	scrim.name = "AvatarDeleteConfirmPopup"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.0, 0.0, 0.0, 0.72)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	m.add_child(scrim)
	_avatar_delete_confirm_popup = scrim

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560 if is_mobile else 440, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.03, 0.03, 0.03, 0.98)
	card_sb.border_color = Color(1.0, 1.0, 1.0, 0.35)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(0)
	card_sb.set_content_margin_all(24)
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var title := Label.new()
	title.text = "DELETE SURVIVOR?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24 if is_mobile else 18)
	title.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	vbox.add_child(title)

	var body := Label.new()
	body.text = "Delete \"%s\" (Slot %d)?\nThis action cannot be undone." % [slot_name, slot_idx + 1]
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
	body.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.96))
	vbox.add_child(body)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var btn_h: int = 58 if is_mobile else 40
	var btn_sz: int = 18 if is_mobile else 14

	var cancel_btn := Button.new()
	cancel_btn.name = "CancelDeleteButton"
	cancel_btn.text = "CANCEL"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0, btn_h)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.add_theme_font_size_override("font_size", btn_sz)
	m._style_bw_inverted_button(cancel_btn, false, 14, 8)
	cancel_btn.pressed.connect(dismiss_delete_avatar_confirm_popup)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.name = "ConfirmDeleteButton"
	confirm_btn.text = "DELETE"
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.custom_minimum_size = Vector2(0, btn_h)
	confirm_btn.focus_mode = Control.FOCUS_NONE
	confirm_btn.add_theme_font_size_override("font_size", btn_sz)
	var del_sb: StyleBoxFlat = m._make_horror_box(Color(0.36, 0.08, 0.08, 0.96), Color(0.96, 0.96, 0.96, 0.85), 1, 14, 8)
	var del_hover: StyleBoxFlat = m._make_horror_box(Color(0.56, 0.12, 0.12, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, 14, 8)
	var del_press: StyleBoxFlat = m._make_horror_box(Color(0.70, 0.16, 0.16, 1.0), Color(1.0, 1.0, 1.0, 1.0), 1, 14, 8)
	confirm_btn.add_theme_stylebox_override("normal", del_sb)
	confirm_btn.add_theme_stylebox_override("hover", del_hover)
	confirm_btn.add_theme_stylebox_override("pressed", del_press)
	confirm_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	confirm_btn.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))
	confirm_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	confirm_btn.pressed.connect(func() -> void:
		var save_mgr_ref: Node = m.get_node_or_null("/root/SaveManager") if m != null else null
		if save_mgr_ref and save_mgr_ref.has_method("delete_avatar_slot"):
			save_mgr_ref.delete_avatar_slot(slot_idx)
		dismiss_delete_avatar_confirm_popup()
		open_customize_slots_hub()
		if m != null and m.lobby_panel and m.lobby_panel.visible:
			m._update_lobby_ui()
	)
	btn_row.add_child(confirm_btn)


func apply_silhouette_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for c in node.get_children():
		apply_silhouette_material(c, mat)


func rebuild_customize_modal() -> void:
	if m == null:
		return
	dismiss_delete_avatar_confirm_popup()
	if _customize_modal and is_instance_valid(_customize_modal):
		_customize_modal.queue_free()
		_customize_modal = null

	var is_mobile: bool = m._is_mobile_platform()
	_customize_modal = ColorRect.new()
	_customize_modal.name = "CustomizeModal"
	_customize_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_customize_modal.color = Color(0.0, 0.0, 0.0, 0.80)
	m.add_child(_customize_modal)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_customize_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(1060 if is_mobile else 880, 0)
	var card_sb := StyleBoxFlat.new()
	card_sb.bg_color = Color(0.03, 0.03, 0.03, 0.96)
	card_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	card_sb.set_border_width_all(1)
	card_sb.set_corner_radius_all(0)
	card_sb.set_content_margin_all(20)
	card.add_theme_stylebox_override("panel", card_sb)
	center.add_child(card)

	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 24)
	card.add_child(split)

	# Left: 3D SubViewport Preview + Randomize
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(300 if is_mobile else 280, 0)
	left_col.add_theme_constant_override("separation", 10)
	split.add_child(left_col)

	var preview_panel := PanelContainer.new()
	preview_panel.custom_minimum_size = Vector2(300 if is_mobile else 280, 380 if is_mobile else 360)
	var prev_sb := StyleBoxFlat.new()
	prev_sb.bg_color = Color(0.025, 0.025, 0.025, 1.0)
	prev_sb.border_color = Color(1.0, 1.0, 1.0, 0.24)
	prev_sb.set_border_width_all(1)
	prev_sb.set_corner_radius_all(0)
	preview_panel.add_theme_stylebox_override("panel", prev_sb)
	left_col.add_child(preview_panel)

	var vp_cont := SubViewportContainer.new()
	vp_cont.stretch = true
	vp_cont.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp_cont.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vp_cont.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_panel.add_child(vp_cont)

	preview_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	preview_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			_cust_is_dragging = ev.pressed
			if ev.pressed:
				_cust_auto_spin_pause = 2.0
		elif ev is InputEventMouseMotion and (_cust_is_dragging or (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0):
			_cust_auto_spin_pause = 2.0
			if _customize_preview_skel and is_instance_valid(_customize_preview_skel):
				_customize_preview_skel.rotate_y(ev.relative.x * 0.012)
		elif ev is InputEventScreenTouch:
			_cust_is_dragging = ev.pressed
			if ev.pressed:
				_cust_auto_spin_pause = 2.0
		elif ev is InputEventScreenDrag:
			_cust_is_dragging = true
			_cust_auto_spin_pause = 2.0
			if _customize_preview_skel and is_instance_valid(_customize_preview_skel):
				_customize_preview_skel.rotate_y(ev.relative.x * 0.012)
	)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vp_cont.add_child(vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.76, 0.76, 0.76)
	env.ambient_light_energy = 0.75
	_cust_preview_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32.0, 35.0, 0.0)
	light.light_energy = 1.4
	_cust_preview_dir_light = light
	vp.add_child(light)

	_cust_preview_spot = SpotLight3D.new()
	_cust_preview_spot.position = Vector3(0.0, 1.25, 2.25)
	_cust_preview_spot.spot_range = 8.0
	_cust_preview_spot.spot_angle = 40.0
	_cust_preview_spot.visible = false
	vp.add_child(_cust_preview_spot)
	_cust_preview_spot.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.12, 2.35)
	cam.fov = 42.0
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.98, 0.0), Vector3.UP)

	_customize_preview_root = Node3D.new()
	vp.add_child(_customize_preview_root)
	refresh_customize_preview()

	_cust_preview_light_btns.clear()
	var light_row := HBoxContainer.new()
	light_row.add_theme_constant_override("separation", 4)
	for lm in ["LIGHT", "DARK", "BEAM", "UV"]:
		var lm_btn := Button.new()
		lm_btn.text = lm
		lm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lm_btn.custom_minimum_size.y = 34 if is_mobile else 28
		lm_btn.focus_mode = Control.FOCUS_NONE
		lm_btn.add_theme_font_size_override("font_size", 13 if is_mobile else 11)
		var mode_val: String = lm
		lm_btn.pressed.connect(func() -> void:
			set_cust_preview_light_mode(mode_val)
		)
		light_row.add_child(lm_btn)
		_cust_preview_light_btns[lm] = lm_btn
	left_col.add_child(light_row)
	set_cust_preview_light_mode(_cust_preview_light_mode)

	var rot_hint := Label.new()
	rot_hint.text = "Swipe to rotate" if is_mobile else "Hold & drag to rotate"
	rot_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rot_hint.add_theme_font_size_override("font_size", 13 if is_mobile else 11)
	rot_hint.add_theme_color_override("font_color", Color(0.64, 0.64, 0.64, 0.90))
	left_col.add_child(rot_hint)

	var rand_btn := Button.new()
	rand_btn.text = "RANDOMIZE"
	rand_btn.custom_minimum_size.y = 44 if is_mobile else 36
	rand_btn.focus_mode = Control.FOCUS_NONE
	rand_btn.pressed.connect(on_customize_randomize_pressed)
	left_col.add_child(rand_btn)

	# Right: Tabbed Controls + Save
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 12)
	split.add_child(right_col)

	var title := Label.new()
	title.text = "CUSTOMIZE SLOT %d" % (_editing_slot_idx + 1)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24 if is_mobile else 19)
	right_col.add_child(title)

	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	right_col.add_child(name_row)
	var name_lbl := Label.new()
	name_lbl.text = "Character Name:"
	name_lbl.custom_minimum_size.x = 175 if is_mobile else 130
	name_lbl.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
	name_row.add_child(name_lbl)
	_cust_name_edit = LineEdit.new()
	_cust_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cust_name_edit.custom_minimum_size.y = 46 if is_mobile else 34
	_cust_name_edit.max_length = 20
	_cust_name_edit.text = _draft_slot_name
	_cust_name_edit.placeholder_text = "Survivor %d" % (_editing_slot_idx + 1)
	_cust_name_edit.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
	_cust_name_edit.text_changed.connect(func(txt: String) -> void: _draft_slot_name = txt)
	name_row.add_child(_cust_name_edit)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 10)
	right_col.add_child(tab_bar)
	_cust_tab_buttons.clear()
	for tk in ["APPEARANCE", "OUTFIT"]:
		var tb := Button.new()
		tb.text = tk
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size.y = 46 if is_mobile else 36
		tb.focus_mode = Control.FOCUS_NONE
		tb.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
		tb.pressed.connect(func() -> void: select_customize_tab(tk))
		tab_bar.add_child(tb)
		_cust_tab_buttons[tk] = tb

	_cust_appearance_rows.clear()
	_cust_outfit_rows.clear()
	_cust_rgb_boxes.clear()

	var lbl_w: int = 175 if is_mobile else 130
	var row_h: int = 50 if is_mobile else 36
	var text_sz: int = 17 if is_mobile else 13

	_cust_appearance_rows.append(add_cust_stepper_row(right_col, "Body:", CUSTOMIZE_GENDER_NAMES, int(_draft_avatar.get("gender", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["gender"] = idx
		if idx == 1:
			_draft_avatar["hair_style"] = 2
			rebuild_customize_modal()
		elif idx == 0 and int(_draft_avatar.get("hair_style", 0)) == 2:
			_draft_avatar["hair_style"] = 0
			rebuild_customize_modal()
		else:
			refresh_customize_preview()
	))
	var sc_idx: int = find_color_index(str(_draft_avatar.get("skin_color", CUSTOMIZE_SKIN_COLORS[clampi(int(_draft_avatar.get("skin", 1)), 0, 4)])), CUSTOMIZE_SKIN_COLORS)
	_cust_appearance_rows.append(add_cust_color_row(right_col, "Skin Tone:", "skin_color", CUSTOMIZE_SKIN_NAMES, CUSTOMIZE_SKIN_COLORS, sc_idx, lbl_w, row_h, text_sz, _cust_appearance_rows))
	_cust_appearance_rows.append(add_cust_stepper_row(right_col, "Face:", CUSTOMIZE_FACE_NAMES, int(_draft_avatar.get("face_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["face_style"] = idx
		refresh_customize_preview()
	))
	_cust_appearance_rows.append(add_cust_stepper_row(right_col, "Hair:", CUSTOMIZE_HAIR_NAMES, int(_draft_avatar.get("hair_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["hair_style"] = idx
		refresh_customize_preview()
	))
	var hc_idx: int = find_color_index(str(_draft_avatar.get("hair_color", "#1c1c21")), CUSTOMIZE_HAIR_COLORS)
	_cust_appearance_rows.append(add_cust_color_row(right_col, "Hair Color:", "hair_color", CUSTOMIZE_HAIR_COLOR_NAMES, CUSTOMIZE_HAIR_COLORS, hc_idx, lbl_w, row_h, text_sz, _cust_appearance_rows))

	_cust_outfit_rows.append(add_cust_stepper_row(right_col, "Top Style:", CUSTOMIZE_TOP_NAMES, int(_draft_avatar.get("top_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["top_style"] = idx
		refresh_customize_preview()
	))
	var tc_idx: int = find_color_index(str(_draft_avatar.get("top_color", "#24344d")), CUSTOMIZE_TOP_COLORS)
	_cust_outfit_rows.append(add_cust_color_row(right_col, "Top Color:", "top_color", CUSTOMIZE_TOP_COLOR_NAMES, CUSTOMIZE_TOP_COLORS, tc_idx, lbl_w, row_h, text_sz, _cust_outfit_rows))
	var pc_idx: int = find_color_index(str(_draft_avatar.get("pants_color", "#1c2438")), CUSTOMIZE_PANTS_COLORS)
	_cust_outfit_rows.append(add_cust_color_row(right_col, "Pants Color:", "pants_color", CUSTOMIZE_PANTS_COLOR_NAMES, CUSTOMIZE_PANTS_COLORS, pc_idx, lbl_w, row_h, text_sz, _cust_outfit_rows))
	_cust_outfit_rows.append(add_cust_stepper_row(right_col, "Shoes:", CUSTOMIZE_SHOES_NAMES, int(_draft_avatar.get("shoes_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["shoes_style"] = idx
		refresh_customize_preview()
	))
	_cust_outfit_rows.append(add_cust_stepper_row(right_col, "Accessory:", CUSTOMIZE_ACCESSORY_NAMES, int(_draft_avatar.get("accessory", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["accessory"] = idx
		refresh_customize_preview()
	))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(spacer)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 10)
	right_col.add_child(action_row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size.y = 50 if is_mobile else 40
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.add_theme_font_size_override("font_size", text_sz)
	cancel_btn.pressed.connect(open_customize_slots_hub)
	action_row.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.text = "SAVE & EXIT"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size.y = 50 if is_mobile else 40
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.add_theme_font_size_override("font_size", text_sz)
	save_btn.pressed.connect(save_and_close_customize_modal)
	m._style_bw_inverted_button(save_btn, true, 16, 8)
	action_row.add_child(save_btn)

	select_customize_tab(_active_customize_tab)


func find_color_index(hex_str: String, palette: Array) -> int:
	var norm := hex_str.to_lower()
	for i in range(palette.size()):
		if str(palette[i]).to_lower() == norm:
			return i
	return palette.size()


func add_cust_stepper_row(parent: VBoxContainer, label_txt: String, options: Array, init_idx: int, lbl_w: int, row_h: int, text_sz: int, on_change: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_txt
	row.add_child(lbl)

	var opt := OptionButton.new()
	for i in range(options.size()):
		opt.add_item(str(options[i]), i)
	opt.select(clampi(init_idx, 0, options.size() - 1))
	opt.item_selected.connect(on_change)
	row.add_child(opt)

	# Always use the clean ◀ Value ▶ arrow stepper on both PC and Mobile
	m._sync_segmented_row(row, opt, options, false)
	m._style_options_row(row, lbl_w, row_h, text_sz)
	if m._is_mobile_platform():
		var stepper := row.get_node_or_null("PCStepperGroup") as HBoxContainer
		if stepper:
			for b_name in ["PrevButton", "NextButton"]:
				var b := stepper.get_node_or_null(b_name) as Button
				if b:
					b.custom_minimum_size = Vector2(52, row_h)
					b.add_theme_font_size_override("font_size", 16)
			var vp := stepper.get_node_or_null("ValuePanel") as PanelContainer
			if vp:
				vp.custom_minimum_size.y = row_h
				var vl := vp.get_node_or_null("ValueLabel") as Label
				if vl:
					vl.add_theme_font_size_override("font_size", text_sz)
	return row


func add_cust_color_row(parent: VBoxContainer, label_txt: String, key: String, names: Array, hexes: Array, init_idx: int, lbl_w: int, row_h: int, text_sz: int, tab_rows: Array[Control]) -> HBoxContainer:
	var rgb_box := HBoxContainer.new()
	rgb_box.add_theme_constant_override("separation", 8)
	var cur_col := Color.from_string(str(_draft_avatar.get(key, "#ffffff")), Color.WHITE)
	var sliders: Array[HSlider] = []
	for ch_idx in range(3):
		var ch_lbl := Label.new()
		ch_lbl.text = ["R", "G", "B"][ch_idx]
		ch_lbl.add_theme_font_size_override("font_size", text_sz)
		rgb_box.add_child(ch_lbl)
		var sl := HSlider.new()
		sl.min_value = 0.05
		sl.max_value = 0.95
		sl.step = 0.02
		sl.value = [cur_col.r, cur_col.g, cur_col.b][ch_idx]
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.custom_minimum_size.y = 30
		rgb_box.add_child(sl)
		sliders.append(sl)

	var apply_rgb := func(_v: float) -> void:
		var c := Color(sliders[0].value, sliders[1].value, sliders[2].value)
		_draft_avatar[key] = "#" + c.to_html(false)
		refresh_customize_preview()
	for sl in sliders:
		sl.value_changed.connect(apply_rgb)

	var is_custom_init: bool = (init_idx >= hexes.size())
	var preset_idx: int = clampi(init_idx, 0, hexes.size() - 1)
	var row := add_cust_stepper_row(parent, label_txt, names, preset_idx, lbl_w, row_h, text_sz, func(idx: int) -> void:
		var hex_val := str(hexes[clampi(idx, 0, hexes.size() - 1)])
		_draft_avatar[key] = hex_val
		if key == "skin_color":
			_draft_avatar["skin"] = clampi(idx, 0, CUSTOMIZE_SKIN_NAMES.size() - 1)
		var pc := Color.from_string(hex_val, Color.WHITE)
		for ci in range(3):
			sliders[ci].set_block_signals(true)
			sliders[ci].value = [pc.r, pc.g, pc.b][ci]
			sliders[ci].set_block_signals(false)
		refresh_customize_preview()
	)

	var is_mob: bool = m._is_mobile_platform()
	var rgb_btn := Button.new()
	rgb_btn.name = "RgbToggleBtn"
	rgb_btn.text = "RGB"
	rgb_btn.toggle_mode = true
	rgb_btn.button_pressed = is_custom_init
	rgb_btn.focus_mode = Control.FOCUS_NONE
	rgb_btn.custom_minimum_size = Vector2(64 if is_mob else 50, row_h)
	rgb_btn.add_theme_font_size_override("font_size", text_sz - 1)
	var style_rgb_btn := func(active: bool) -> void:
		if m != null:
			m._style_bw_inverted_button(rgb_btn, active, 10, 6)
	style_rgb_btn.call(is_custom_init)
	rgb_btn.toggled.connect(func(pressed: bool) -> void:
		rgb_box.visible = pressed
		style_rgb_btn.call(pressed)
	)
	row.add_child(rgb_btn)

	parent.add_child(rgb_box)
	rgb_box.visible = is_custom_init
	rgb_box.set_meta("is_rgb_for", key)
	rgb_box.set_meta("rgb_btn", rgb_btn)
	_cust_rgb_boxes[key] = { "box": rgb_box, "btn": rgb_btn }
	tab_rows.append(rgb_box)
	return row


func select_customize_tab(tab_key: String) -> void:
	if m == null:
		return
	if tab_key != "APPEARANCE" and tab_key != "OUTFIT":
		tab_key = "APPEARANCE"
	_active_customize_tab = tab_key
	var show_app: bool = (tab_key == "APPEARANCE")
	var show_out: bool = (tab_key == "OUTFIT")
	for r in _cust_appearance_rows:
		if is_instance_valid(r):
			if r.has_meta("is_rgb_for"):
				var btn := r.get_meta("rgb_btn") as Button
				r.visible = show_app and (btn != null and btn.button_pressed)
			else:
				r.visible = show_app
	for r in _cust_outfit_rows:
		if is_instance_valid(r):
			if r.has_meta("is_rgb_for"):
				var btn := r.get_meta("rgb_btn") as Button
				r.visible = show_out and (btn != null and btn.button_pressed)
			else:
				r.visible = show_out

	for k in _cust_tab_buttons.keys():
		var btn: Button = _cust_tab_buttons[k]
		if not btn:
			continue
		var is_sel: bool = (str(k) == tab_key)
		m._style_bw_inverted_button(btn, is_sel, 12, 6)


func refresh_customize_preview() -> void:
	if not _customize_preview_root or not is_instance_valid(_customize_preview_root):
		return
	var prev_yaw: float = _customize_preview_skel.rotation.y if (_customize_preview_skel and is_instance_valid(_customize_preview_skel)) else PI
	for c in _customize_preview_root.get_children():
		c.queue_free()
	_customize_preview_skel = RETRO_SKELETON_SCRIPT.create_character("Custom", _draft_avatar)
	_customize_preview_skel.rotation.y = prev_yaw
	_customize_preview_root.add_child(_customize_preview_skel)
	if _cust_preview_light_mode == "DARK" and _customize_preview_skel.has_method("set_phosphor_charge"):
		_customize_preview_skel.call("set_phosphor_charge", 0.95)


func set_cust_preview_light_mode(mode: String) -> void:
	if m == null:
		return
	_cust_preview_light_mode = mode
	if _cust_preview_env and _cust_preview_dir_light and _cust_preview_spot:
		match mode:
			"DARK":
				_cust_preview_env.ambient_light_energy = 0.08
				_cust_preview_dir_light.light_energy = 0.05
				_cust_preview_spot.visible = false
				if _customize_preview_skel and is_instance_valid(_customize_preview_skel) and _customize_preview_skel.has_method("get_phosphor_charge"):
					if float(_customize_preview_skel.call("get_phosphor_charge")) < 0.20:
						_customize_preview_skel.call("set_phosphor_charge", 0.95)
			"BEAM":
				_cust_preview_env.ambient_light_energy = 0.12
				_cust_preview_dir_light.light_energy = 0.08
				_cust_preview_spot.visible = true
				_cust_preview_spot.light_color = Color(1.0, 0.96, 0.88)
				_cust_preview_spot.light_energy = 2.6
			"UV":
				_cust_preview_env.ambient_light_energy = 0.12
				_cust_preview_dir_light.light_energy = 0.08
				_cust_preview_spot.visible = true
				_cust_preview_spot.light_color = Color(0.68, 0.28, 0.98)
				_cust_preview_spot.light_energy = 2.8
			_:
				_cust_preview_env.ambient_light_energy = 0.75
				_cust_preview_dir_light.light_energy = 1.4
				_cust_preview_spot.visible = false
	for k in _cust_preview_light_btns.keys():
		var btn: Button = _cust_preview_light_btns[k]
		if is_instance_valid(btn):
			m._style_bw_inverted_button(btn, str(k) == mode, 12, 4)


func tick_customize_preview_cosmetics(delta: float) -> void:
	if not _customize_preview_skel or not is_instance_valid(_customize_preview_skel) or not _customize_preview_skel.has_method("update_cosmetic_reactivity"):
		return
	_cust_preview_t += delta
	var beam_hit := 0.0
	var uv_hit := 0.0
	var ambient_c := 1.0
	match _cust_preview_light_mode:
		"DARK":
			ambient_c = 0.0
		"BEAM":
			beam_hit = 0.68 + 0.32 * sin(_cust_preview_t * 2.2)
			ambient_c = 0.05
		"UV":
			uv_hit = 1.0
			ambient_c = 0.05
		_:
			ambient_c = 1.0
	var shoes_st: int = int(_draft_avatar.get("shoes_style", 0))
	var acc_st: int = int(_draft_avatar.get("accessory", 0))
	var demo_speed: float = 4.8 if (shoes_st == 1 or acc_st in [18, 21]) else 0.0
	if demo_speed > 0.0 and "walk_cycle" in _customize_preview_skel:
		_customize_preview_skel.walk_cycle += delta * 7.0
	var demo_voip: float = 0.45 + 0.45 * absf(sin(_cust_preview_t * 4.5))
	var demo_prox: float = 0.35 if acc_st == 22 else 0.0
	_customize_preview_skel.update_cosmetic_reactivity(
		delta,
		beam_hit,
		uv_hit,
		ambient_c,
		0.72,
		demo_prox,
		false,
		false,
		false,
		demo_speed,
		false,
		demo_voip
	)


func on_customize_randomize_pressed() -> void:
	var cur_gender: int = int(_draft_avatar.get("gender", 0))
	_draft_avatar["gender"] = cur_gender
	var s_idx: int = randi() % CUSTOMIZE_SKIN_NAMES.size()
	_draft_avatar["skin"] = s_idx
	_draft_avatar["skin_color"] = CUSTOMIZE_SKIN_COLORS[s_idx]
	_draft_avatar["face_style"] = randi() % CUSTOMIZE_FACE_NAMES.size()
	var hair_pool: Array = [0, 1, 2, 4, 5, 7, 8, 9] if cur_gender == 1 else [0, 1, 3, 4, 5, 6, 10, 11]
	_draft_avatar["hair_style"] = hair_pool[randi() % hair_pool.size()]
	_draft_avatar["hair_color"] = CUSTOMIZE_HAIR_COLORS[randi() % CUSTOMIZE_HAIR_COLORS.size()]
	_draft_avatar["top_style"] = randi() % CUSTOMIZE_TOP_NAMES.size()
	_draft_avatar["top_color"] = CUSTOMIZE_TOP_COLORS[randi() % CUSTOMIZE_TOP_COLORS.size()]
	_draft_avatar["pants_color"] = CUSTOMIZE_PANTS_COLORS[randi() % CUSTOMIZE_PANTS_COLORS.size()]
	_draft_avatar["shoes_style"] = randi() % CUSTOMIZE_SHOES_NAMES.size()
	_draft_avatar["accessory"] = randi() % CUSTOMIZE_ACCESSORY_NAMES.size()
	if cur_gender == 0 and int(_draft_avatar["accessory"]) == 1:
		_draft_avatar["accessory"] = 0
	rebuild_customize_modal()


func save_and_close_customize_modal() -> void:
	if m == null:
		return
	var save_mgr: Node = m.get_node_or_null("/root/SaveManager")
	var final_name: String = _cust_name_edit.text if (_cust_name_edit and is_instance_valid(_cust_name_edit)) else _draft_slot_name
	if save_mgr and save_mgr.has_method("save_avatar_slot"):
		save_mgr.save_avatar_slot(_editing_slot_idx, final_name, _draft_avatar)
	elif save_mgr and save_mgr.has_method("set_custom_avatar"):
		save_mgr.set_custom_avatar(_draft_avatar)
	var net: Node = m.get_node_or_null("/root/NetworkManager")
	if net and net.has_method("request_set_avatar"):
		net.request_set_avatar(_draft_avatar)
	open_customize_slots_hub()
