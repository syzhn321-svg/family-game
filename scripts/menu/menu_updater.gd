extends RefCounted

## Handles the GitHub Releases auto-update check, version comparison,
## and update notification modal.

const MENU_THEME := preload("res://scripts/menu/menu_theme.gd")

var m: Control = null

var is_manual_update_check: bool = false
var pending_update_download_url: String = ""
var pending_update_tag: String = ""


func _init(p_menu: Control) -> void:
	m = p_menu


func cleanup() -> void:
	m = null


func open_pending_update_if_any() -> void:
	if not pending_update_tag.is_empty():
		open_update_modal(pending_update_tag, pending_update_download_url)


func check_for_updates(manual: bool = false) -> void:
	if m == null or not m.update_checker:
		return
	is_manual_update_check = manual
	if manual and m.check_updates_button:
		m.check_updates_button.text = "Checking updates..."
		m.check_updates_button.disabled = true

	var headers: PackedStringArray = [
		"User-Agent: FamilyGameClient/%s" % m.CURRENT_GAME_VERSION,
		"Accept: application/vnd.github.v3+json"
	]
	var err: Error = m.update_checker.request(m.GITHUB_RELEASES_URL, headers, HTTPClient.METHOD_GET)
	if err != OK:
		if manual and m.check_updates_button:
			m.check_updates_button.text = "Could not reach server"
			m.check_updates_button.disabled = false
			m.get_tree().create_timer(3.0).timeout.connect(func():
				if m != null and is_instance_valid(m.check_updates_button):
					m.check_updates_button.text = "Check for Updates"
			)


func on_update_checker_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if m == null:
		return
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if is_manual_update_check and m.check_updates_button:
			m.check_updates_button.text = "Update check failed"
			m.check_updates_button.disabled = false
			m.get_tree().create_timer(3.0).timeout.connect(func():
				if m != null and is_instance_valid(m.check_updates_button):
					m.check_updates_button.text = "Check for Updates"
			)
		return

	var json_str := body.get_string_from_utf8()
	var json := JSON.new()
	var parse_err := json.parse(json_str)
	if parse_err != OK:
		return

	var releases = json.data
	if not (releases is Array) or releases.is_empty():
		return

	var latest_release: Dictionary = releases[0]
	var remote_tag: String = latest_release.get("tag_name", "")
	if remote_tag.is_empty():
		return

	if is_remote_version_newer(remote_tag, m.CURRENT_GAME_VERSION):
		var target_url: String = latest_release.get("html_url", "")
		var assets: Array = latest_release.get("assets", [])
		if OS.has_feature("android") or OS.has_feature("mobile"):
			for asset in assets:
				if asset is Dictionary and String(asset.get("name", "")).ends_with(".apk"):
					target_url = asset.get("browser_download_url", target_url)
					break
		else:
			for asset in assets:
				if asset is Dictionary:
					var a_name: String = str(asset.get("name", "")).to_lower()
					if a_name.ends_with(".zip") or a_name.ends_with(".exe"):
						target_url = asset.get("browser_download_url", target_url)
						break

		pending_update_download_url = target_url
		pending_update_tag = remote_tag

		if is_manual_update_check:
			if m.check_updates_button:
				m.check_updates_button.text = "Update Available"
				m.check_updates_button.disabled = false
			open_update_modal(remote_tag, target_url)
		else:
			if m.mic_calib_screen and m.mic_calib_screen.visible:
				pass
			else:
				open_update_modal(remote_tag, target_url)
	else:
		if is_manual_update_check and m.check_updates_button:
			m.check_updates_button.text = "Up to date (%s)" % m.CURRENT_GAME_VERSION
			m.check_updates_button.disabled = false
			m.get_tree().create_timer(3.0).timeout.connect(func():
				if m != null and is_instance_valid(m.check_updates_button):
					m.check_updates_button.text = "Check for Updates"
			)


func is_remote_version_newer(remote_tag: String, local_tag: String) -> bool:
	if remote_tag.is_empty() or remote_tag == local_tag:
		return false

	var r_clean := remote_tag.trim_prefix("v").trim_prefix("V")
	var l_clean := local_tag.trim_prefix("v").trim_prefix("V")

	var r_parts := r_clean.split("-")
	var l_parts := l_clean.split("-")

	var r_nums := r_parts[0].split(".")
	var l_nums := l_parts[0].split(".")

	for i in range(mini(r_nums.size(), l_nums.size())):
		var r_val := r_nums[i].to_int()
		var l_val := l_nums[i].to_int()
		if r_val > l_val:
			return true
		elif r_val < l_val:
			return false

	if r_nums.size() > l_nums.size():
		return true
	elif r_nums.size() < l_nums.size():
		return false

	if l_parts.size() > 1 and r_parts.size() == 1:
		return true

	if r_parts.size() > 1 and l_parts.size() > 1:
		return r_parts[1] > l_parts[1]

	return false


func style_update_modal(is_mobile: bool) -> void:
	if m == null or not m.update_modal:
		return
	if m.update_modal is ColorRect:
		(m.update_modal as ColorRect).color = MENU_THEME.OBSIDIAN_SCRIM
	var card := m.update_modal.get_node_or_null("ModalCenter/ModalCard") as PanelContainer
	if card:
		card.custom_minimum_size = Vector2(780, 0) if is_mobile else Vector2(460, 0)
		MENU_THEME.style_card(card, true, false, 34 if is_mobile else 24, 28 if is_mobile else 20)

	var vbox := m.update_modal.get_node_or_null("ModalCenter/ModalCard/ModalVBox") as VBoxContainer
	if vbox:
		vbox.add_theme_constant_override("separation", 22 if is_mobile else 14)

	var title_box := m.update_modal.get_node_or_null("ModalCenter/ModalCard/ModalVBox/TitleBox") as VBoxContainer
	if title_box:
		title_box.add_theme_constant_override("separation", 8 if is_mobile else 6)

	var title_lbl := m.update_modal.get_node_or_null("ModalCenter/ModalCard/ModalVBox/TitleBox/ModalTitle") as Label
	if title_lbl:
		MENU_THEME.style_title(title_lbl, 30 if is_mobile else 20, 6)
		if title_box:
			MENU_THEME.ensure_title_divider(title_box, title_lbl, 120.0, true)

	if m.update_modal_version:
		m.update_modal_version.add_theme_font_override("font", MENU_THEME.mono_font(2))
		m.update_modal_version.add_theme_font_size_override("font_size", 22 if is_mobile else 13)
		m.update_modal_version.add_theme_color_override("font_color", MENU_THEME.AMBER)

	if m.update_modal_desc:
		MENU_THEME.style_desc(m.update_modal_desc, 20 if is_mobile else 13)

	var btn_row := m.update_modal.get_node_or_null("ModalCenter/ModalCard/ModalVBox/ModalButtonsRow") as HBoxContainer
	if btn_row:
		btn_row.add_theme_constant_override("separation", 20 if is_mobile else 12)

	var later_btn := m.update_modal.get_node_or_null("ModalCenter/ModalCard/ModalVBox/ModalButtonsRow/LaterButton") as Button
	if later_btn:
		later_btn.custom_minimum_size = Vector2(0, 84) if is_mobile else Vector2(0, 40)
		later_btn.add_theme_font_size_override("font_size", 24 if is_mobile else 14)
		MENU_THEME.style_button(later_btn, "secondary", 16, 8)
	var dl_btn := m.update_modal.get_node_or_null("ModalCenter/ModalCard/ModalVBox/ModalButtonsRow/DownloadButton") as Button
	if dl_btn:
		dl_btn.custom_minimum_size = Vector2(0, 84) if is_mobile else Vector2(0, 40)
		dl_btn.add_theme_font_size_override("font_size", 24 if is_mobile else 14)
		MENU_THEME.style_button(dl_btn, "primary", 16, 8)


func open_update_modal(version_tag: String, download_url: String) -> void:
	if m == null:
		return
	pending_update_download_url = download_url
	pending_update_tag = version_tag
	style_update_modal(m._is_mobile_platform())
	if m.update_modal_version:
		m.update_modal_version.text = "New Version: %s" % version_tag
	if m.update_modal_desc:
		m.update_modal_desc.text = "A new update (%s) is available on GitHub with fixes and gameplay improvements.\nWould you like to download it now?" % version_tag
	if m.update_modal:
		m.update_modal.visible = true


func close_update_modal() -> void:
	if m != null and m.update_modal:
		m.update_modal.visible = false


func on_update_later_pressed() -> void:
	close_update_modal()


func on_update_download_pressed() -> void:
	if not pending_update_download_url.is_empty():
		OS.shell_open(pending_update_download_url)
	close_update_modal()


func on_check_updates_button_pressed() -> void:
	check_for_updates(true)
