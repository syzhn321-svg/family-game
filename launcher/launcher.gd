extends Control

const GITHUB_RELEASES_URL: String = "https://api.github.com/repos/syzhn321-svg/family-game/releases?per_page=1"
const CONFIG_FILENAME: String = "launcher.cfg"
const DOWNLOAD_ZIP_NAME: String = "game_update.zip"
const GAME_SUBDIR: String = "game"
const GAME_EXE_NAME: String = "Family.exe"

var _name_input: LineEdit = null
var _install_path_input: LineEdit = null
var _browse_btn: Button = null
var _folder_dialog: FileDialog = null
var _version_label: Label = null
var _status_label: Label = null
var _progress_bar: ProgressBar = null
var _check_btn: Button = null
var _launch_btn: Button = null
var _http_api: HTTPRequest = null
var _http_dl: HTTPRequest = null

var _custom_install_dir: String = ""
var _installed_version: String = ""
var _remote_version: String = ""
var _remote_zip_url: String = ""
var _remote_html_url: String = ""
var _is_downloading: bool = false
var _update_needed: bool = false
var _launch_after_install: bool = false


func _ready() -> void:
	_build_ui()
	_load_config()
	_setup_http()
	_refresh_installed_state()
	_check_for_updates()


func _make_btn_style(bg_col: Color, border_col: Color, border_w: int = 1, accent_left: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = accent_left
	sb.border_width_top = border_w
	sb.border_width_right = border_w
	sb.border_width_bottom = border_w
	sb.set_corner_radius_all(2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	return sb


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.03, 0.035, 0.045, 1.0)
	add_child(bg)

	var outer_margin := MarginContainer.new()
	outer_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	outer_margin.add_theme_constant_override("margin_left", 16)
	outer_margin.add_theme_constant_override("margin_right", 16)
	outer_margin.add_theme_constant_override("margin_top", 16)
	outer_margin.add_theme_constant_override("margin_bottom", 16)
	add_child(outer_margin)

	var frame := PanelContainer.new()
	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(0.05, 0.058, 0.075, 0.98)
	frame_sb.border_color = Color(0.36, 0.42, 0.52, 0.75)
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(3)
	frame_sb.set_content_margin_all(0)
	frame.add_theme_stylebox_override("panel", frame_sb)
	outer_margin.add_child(frame)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 0)
	frame.add_child(root_vbox)

	# Classic Launcher Top Bar
	var top_bar := PanelContainer.new()
	var top_sb := StyleBoxFlat.new()
	top_sb.bg_color = Color(0.075, 0.088, 0.115, 1.0)
	top_sb.border_color = Color(0.30, 0.36, 0.46, 0.7)
	top_sb.border_width_bottom = 1
	top_sb.content_margin_left = 18
	top_sb.content_margin_right = 18
	top_sb.content_margin_top = 10
	top_sb.content_margin_bottom = 10
	top_bar.add_theme_stylebox_override("panel", top_sb)
	root_vbox.add_child(top_bar)

	var top_row := HBoxContainer.new()
	top_bar.add_child(top_row)

	var bar_title := Label.new()
	bar_title.text = "FAMILY  //  PC LAUNCHER"
	bar_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_title.add_theme_font_size_override("font_size", 13)
	bar_title.add_theme_color_override("font_color", Color(0.82, 0.86, 0.92))
	top_row.add_child(bar_title)

	_version_label = Label.new()
	_version_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_version_label.add_theme_font_size_override("font_size", 12)
	_version_label.add_theme_color_override("font_color", Color(0.86, 0.74, 0.42))
	top_row.add_child(_version_label)

	# Split Body: Left Hero/Config + Right Vertical Command Stack
	var body_margin := MarginContainer.new()
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_left", 20)
	body_margin.add_theme_constant_override("margin_right", 20)
	body_margin.add_theme_constant_override("margin_top", 18)
	body_margin.add_theme_constant_override("margin_bottom", 18)
	root_vbox.add_child(body_margin)

	var split_row := HBoxContainer.new()
	split_row.add_theme_constant_override("separation", 20)
	body_margin.add_child(split_row)

	# Left Pane
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 14)
	split_row.add_child(left_col)

	# Hero Banner Box
	var hero_panel := PanelContainer.new()
	var hero_sb := StyleBoxFlat.new()
	hero_sb.bg_color = Color(0.032, 0.038, 0.052, 0.98)
	hero_sb.border_color = Color(0.26, 0.31, 0.40, 0.65)
	hero_sb.set_border_width_all(1)
	hero_sb.set_corner_radius_all(2)
	hero_sb.content_margin_left = 18
	hero_sb.content_margin_right = 18
	hero_sb.content_margin_top = 16
	hero_sb.content_margin_bottom = 16
	hero_panel.add_theme_stylebox_override("panel", hero_sb)
	left_col.add_child(hero_panel)

	var hero_vbox := VBoxContainer.new()
	hero_vbox.add_theme_constant_override("separation", 4)
	hero_panel.add_child(hero_vbox)

	var title := Label.new()
	title.text = "F A M I L Y"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	hero_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "CO-OP SURVIVAL HORROR"
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.86, 0.74, 0.42))
	hero_vbox.add_child(subtitle)

	var tagline := Label.new()
	tagline.text = "Laluan 189  |  Kandiez Beach Resort"
	tagline.add_theme_font_size_override("font_size", 11)
	tagline.add_theme_color_override("font_color", Color(0.52, 0.58, 0.68))
	hero_vbox.add_child(tagline)

	# Player Name Input
	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", 5)
	left_col.add_child(name_col)

	var name_lbl := Label.new()
	name_lbl.text = "SURVIVOR CALL-SIGN"
	name_lbl.add_theme_font_size_override("font_size", 11)
	name_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.82))
	name_col.add_child(name_lbl)

	var input_sb := StyleBoxFlat.new()
	input_sb.bg_color = Color(0.03, 0.035, 0.048, 0.98)
	input_sb.border_color = Color(0.36, 0.42, 0.52, 0.65)
	input_sb.set_border_width_all(1)
	input_sb.set_corner_radius_all(2)
	input_sb.set_content_margin_all(9)

	var input_focus := input_sb.duplicate() as StyleBoxFlat
	input_focus.border_color = Color(0.86, 0.74, 0.42, 0.95)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Enter your name..."
	_name_input.max_length = 24
	_name_input.custom_minimum_size = Vector2(0, 40)
	_name_input.add_theme_font_size_override("font_size", 14)
	_name_input.add_theme_stylebox_override("normal", input_sb)
	_name_input.add_theme_stylebox_override("focus", input_focus)
	_name_input.text_changed.connect(_on_name_changed)
	name_col.add_child(_name_input)

	# Install Location
	var install_col := VBoxContainer.new()
	install_col.add_theme_constant_override("separation", 5)
	left_col.add_child(install_col)

	var install_lbl := Label.new()
	install_lbl.text = "INSTALL LOCATION"
	install_lbl.add_theme_font_size_override("font_size", 11)
	install_lbl.add_theme_color_override("font_color", Color(0.62, 0.70, 0.82))
	install_col.add_child(install_lbl)

	var install_row := HBoxContainer.new()
	install_row.add_theme_constant_override("separation", 8)
	install_col.add_child(install_row)

	_install_path_input = LineEdit.new()
	_install_path_input.editable = false
	_install_path_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_install_path_input.custom_minimum_size = Vector2(0, 36)
	_install_path_input.add_theme_font_size_override("font_size", 11)
	_install_path_input.add_theme_color_override("font_uneditable_color", Color(0.72, 0.76, 0.82))
	_install_path_input.add_theme_stylebox_override("read_only", input_sb)
	install_row.add_child(_install_path_input)

	var sec_sb := _make_btn_style(Color(0.08, 0.095, 0.125, 0.98), Color(0.38, 0.44, 0.54, 0.75), 1, 2)
	var sec_hover := _make_btn_style(Color(0.14, 0.17, 0.22, 1.0), Color(0.86, 0.74, 0.42, 0.95), 1, 4)

	_browse_btn = Button.new()
	_browse_btn.text = "BROWSE"
	_browse_btn.custom_minimum_size = Vector2(92, 36)
	_browse_btn.focus_mode = Control.FOCUS_NONE
	_browse_btn.add_theme_font_size_override("font_size", 11)
	_browse_btn.add_theme_stylebox_override("normal", sec_sb)
	_browse_btn.add_theme_stylebox_override("hover", sec_hover)
	_browse_btn.add_theme_stylebox_override("pressed", sec_hover)
	_browse_btn.pressed.connect(_on_browse_pressed)
	install_row.add_child(_browse_btn)

	_folder_dialog = FileDialog.new()
	_folder_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_folder_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_folder_dialog.use_native_dialog = true
	_folder_dialog.title = "Select Game Install Folder"
	_folder_dialog.dir_selected.connect(_on_install_dir_selected)
	add_child(_folder_dialog)

	# Status & Download Progress
	var status_col := VBoxContainer.new()
	status_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	status_col.alignment = BoxContainer.ALIGNMENT_END
	status_col.add_theme_constant_override("separation", 6)
	left_col.add_child(status_col)

	_status_label = Label.new()
	_status_label.text = "Checking for updates..."
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.76, 0.80, 0.86))
	status_col.add_child(_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.custom_minimum_size = Vector2(0, 12)
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.show_percentage = false
	_progress_bar.visible = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.10, 0.14, 0.95)
	bar_bg.border_color = Color(0.28, 0.33, 0.42, 0.7)
	bar_bg.set_border_width_all(1)
	bar_bg.set_corner_radius_all(2)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color(0.86, 0.74, 0.42, 0.95)
	bar_fill.set_corner_radius_all(1)
	_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	status_col.add_child(_progress_bar)

	# Vertical Divider
	var vsep := VSeparator.new()
	split_row.add_child(vsep)

	# Right Command Stack (Fallout 3 / New Vegas style)
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(215, 0)
	right_col.add_theme_constant_override("separation", 10)
	split_row.add_child(right_col)

	var pri_sb := _make_btn_style(Color(0.14, 0.16, 0.21, 0.98), Color(0.86, 0.74, 0.42, 0.92), 1, 5)
	var pri_hover := _make_btn_style(Color(0.22, 0.24, 0.30, 1.0), Color(0.96, 0.86, 0.56, 1.0), 2, 6)

	_launch_btn = Button.new()
	_launch_btn.text = "LAUNCH GAME"
	_launch_btn.custom_minimum_size = Vector2(0, 56)
	_launch_btn.focus_mode = Control.FOCUS_NONE
	_launch_btn.add_theme_font_size_override("font_size", 15)
	_launch_btn.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	_launch_btn.add_theme_stylebox_override("normal", pri_sb)
	_launch_btn.add_theme_stylebox_override("hover", pri_hover)
	_launch_btn.add_theme_stylebox_override("pressed", pri_hover)
	_launch_btn.pressed.connect(_on_launch_pressed)
	right_col.add_child(_launch_btn)

	_check_btn = Button.new()
	_check_btn.text = "CHECK UPDATES"
	_check_btn.custom_minimum_size = Vector2(0, 44)
	_check_btn.focus_mode = Control.FOCUS_NONE
	_check_btn.add_theme_font_size_override("font_size", 13)
	_check_btn.add_theme_stylebox_override("normal", sec_sb)
	_check_btn.add_theme_stylebox_override("hover", sec_hover)
	_check_btn.add_theme_stylebox_override("pressed", sec_hover)
	_check_btn.pressed.connect(_check_for_updates)
	right_col.add_child(_check_btn)

	var open_folder_btn := Button.new()
	open_folder_btn.text = "OPEN FOLDER"
	open_folder_btn.custom_minimum_size = Vector2(0, 44)
	open_folder_btn.focus_mode = Control.FOCUS_NONE
	open_folder_btn.add_theme_font_size_override("font_size", 13)
	open_folder_btn.add_theme_stylebox_override("normal", sec_sb)
	open_folder_btn.add_theme_stylebox_override("hover", sec_hover)
	open_folder_btn.add_theme_stylebox_override("pressed", sec_hover)
	open_folder_btn.pressed.connect(_on_open_folder_pressed)
	right_col.add_child(open_folder_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(spacer)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT"
	exit_btn.custom_minimum_size = Vector2(0, 42)
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.add_theme_font_size_override("font_size", 13)
	exit_btn.add_theme_stylebox_override("normal", sec_sb)
	exit_btn.add_theme_stylebox_override("hover", sec_hover)
	exit_btn.add_theme_stylebox_override("pressed", sec_hover)
	exit_btn.pressed.connect(func(): get_tree().quit())
	right_col.add_child(exit_btn)


func _on_open_folder_pressed() -> void:
	var dir_to_open := _get_game_dir()
	if not DirAccess.dir_exists_absolute(dir_to_open):
		dir_to_open = _get_install_root_dir()
	OS.shell_open(dir_to_open)


func _setup_http() -> void:
	_http_api = HTTPRequest.new()
	_http_api.request_completed.connect(_on_api_completed)
	add_child(_http_api)

	_http_dl = HTTPRequest.new()
	_http_dl.request_completed.connect(_on_download_completed)
	add_child(_http_dl)


func _process(_delta: float) -> void:
	if _is_downloading and _http_dl:
		var total := _http_dl.get_body_size()
		var got := _http_dl.get_downloaded_bytes()
		if total > 0:
			var pct := clampf(float(got) / float(total) * 100.0, 0.0, 100.0)
			_progress_bar.value = pct
			_status_label.text = "Downloading update... %.1f / %.1f MB" % [float(got) / 1048576.0, float(total) / 1048576.0]
		elif got > 0:
			_status_label.text = "Downloading update... %.1f MB" % [float(got) / 1048576.0]


func _get_base_dir() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	return OS.get_executable_path().get_base_dir()


func _get_config_path() -> String:
	var local_cfg := _get_base_dir().path_join(CONFIG_FILENAME)
	if FileAccess.file_exists(local_cfg):
		return local_cfg
	# Default to the launcher directory; fall back to user:// only if the folder is read-only.
	var probe := FileAccess.open(local_cfg, FileAccess.WRITE)
	if probe:
		probe.close()
		DirAccess.remove_absolute(local_cfg)
		return local_cfg
	return "user://%s" % CONFIG_FILENAME


func _get_install_root_dir() -> String:
	if not _custom_install_dir.is_empty():
		return _custom_install_dir
	return _get_base_dir()


func _get_game_dir() -> String:
	return _get_install_root_dir().path_join(GAME_SUBDIR)


func _get_download_zip_path() -> String:
	return _get_install_root_dir().path_join(DOWNLOAD_ZIP_NAME)


func _get_game_exe_path() -> String:
	var direct := _get_game_dir().path_join(GAME_EXE_NAME)
	if FileAccess.file_exists(direct):
		return direct
	if _custom_install_dir.is_empty():
		var sibling_win := _get_base_dir().path_join("windows").path_join(GAME_EXE_NAME)
		if FileAccess.file_exists(sibling_win):
			return sibling_win
		var dev_build := _get_base_dir().path_join("builds/windows").path_join(GAME_EXE_NAME)
		if FileAccess.file_exists(dev_build):
			return dev_build
	return direct


func _load_config() -> void:
	var cfg := ConfigFile.new()
	var cfg_path := _get_config_path()
	if cfg.load(cfg_path) != OK:
		cfg.load("user://%s" % CONFIG_FILENAME)
	if _name_input:
		_name_input.text = str(cfg.get_value("launcher", "player_name", ""))
	_custom_install_dir = str(cfg.get_value("launcher", "install_dir", ""))
	_installed_version = str(cfg.get_value("launcher", "installed_version", ""))


func _save_config() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("launcher", "player_name", _name_input.text.strip_edges() if _name_input else "")
	cfg.set_value("launcher", "install_dir", _custom_install_dir)
	cfg.set_value("launcher", "installed_version", _installed_version)
	if cfg.save(_get_config_path()) != OK:
		cfg.save("user://%s" % CONFIG_FILENAME)


func _on_name_changed(_txt: String) -> void:
	_save_config()


func _on_browse_pressed() -> void:
	if _is_downloading or not _folder_dialog:
		return
	_folder_dialog.current_dir = _get_install_root_dir()
	_folder_dialog.popup_centered_ratio(0.65)


func _on_install_dir_selected(dir: String) -> void:
	var cleaned := dir.simplify_path()
	if cleaned == _get_base_dir().simplify_path():
		_custom_install_dir = ""
	else:
		_custom_install_dir = cleaned
	_save_config()
	_refresh_installed_state()
	_update_needed = (not _remote_version.is_empty()) and (_installed_version != _remote_version)
	var exe_exists := FileAccess.file_exists(_get_game_exe_path())
	if not exe_exists and not _remote_zip_url.is_empty():
		_status_label.text = "Game not installed at selected location. Click Download Game."


func _refresh_installed_state() -> void:
	if _install_path_input:
		_install_path_input.text = _get_game_dir()
	var exe_exists := FileAccess.file_exists(_get_game_exe_path())
	if not exe_exists:
		_installed_version = ""
	if _version_label:
		_version_label.text = _installed_version if not _installed_version.is_empty() else ("Installed" if exe_exists else "Not Installed")
	_update_launch_button_text()


func _update_launch_button_text() -> void:
	if not _launch_btn:
		return
	var exe_exists := FileAccess.file_exists(_get_game_exe_path())
	if _check_btn:
		_check_btn.visible = exe_exists
	if _is_downloading:
		_launch_btn.disabled = true
		_launch_btn.text = "UPDATING..." if exe_exists else "DOWNLOADING..."
		return
	_launch_btn.disabled = false
	if not exe_exists:
		_launch_btn.text = "DOWNLOAD GAME"
	elif _update_needed and not _remote_zip_url.is_empty():
		_launch_btn.text = "UPDATE & PLAY (%s)" % _remote_version
	else:
		_launch_btn.text = "LAUNCH GAME"


func _check_for_updates() -> void:
	if _is_downloading or not _http_api:
		return
	_check_btn.disabled = true
	_status_label.text = "Checking GitHub for updates..."
	var headers: PackedStringArray = [
		"User-Agent: FamilyLauncher/1.0",
		"Accept: application/vnd.github.v3+json"
	]
	var err := _http_api.request(GITHUB_RELEASES_URL, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_check_btn.disabled = false
		_status_label.text = "Could not check for updates."


func _on_api_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_check_btn.disabled = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		_status_label.text = "Offline or unable to reach update server."
		_update_launch_button_text()
		return

	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK or not (json.data is Array) or (json.data as Array).is_empty():
		_status_label.text = "Ready to launch."
		_update_launch_button_text()
		return

	var release: Dictionary = json.data[0]
	_remote_version = str(release.get("tag_name", ""))
	_remote_html_url = str(release.get("html_url", ""))
	_remote_zip_url = ""
	for asset in release.get("assets", []):
		if asset is Dictionary and str(asset.get("name", "")).to_lower().ends_with(".zip"):
			_remote_zip_url = str(asset.get("browser_download_url", ""))
			break

	var exe_exists := FileAccess.file_exists(_get_game_exe_path())
	_update_needed = (not _remote_version.is_empty()) and (_installed_version != _remote_version)

	if not exe_exists:
		_status_label.text = "Game not installed yet. Click Download Game." if not _remote_zip_url.is_empty() else "No Windows build found in latest release."
	elif _update_needed and not _remote_zip_url.is_empty():
		_status_label.text = "Update available: %s" % _remote_version
	else:
		_status_label.text = "Up to date (%s)." % (_installed_version if not _installed_version.is_empty() else _remote_version)
	_update_launch_button_text()


func _on_launch_pressed() -> void:
	var p_name := _name_input.text.strip_edges() if _name_input else ""
	if p_name.is_empty():
		_status_label.text = "Please enter your call-sign before launching."
		if _name_input:
			_name_input.grab_focus()
		return
	_save_config()

	var exe_exists := FileAccess.file_exists(_get_game_exe_path())
	if (not exe_exists or _update_needed) and not _remote_zip_url.is_empty():
		_start_download(true)
		return

	if not exe_exists:
		if not _remote_html_url.is_empty():
			OS.shell_open(_remote_html_url)
		_status_label.text = "Game executable not found in game/ folder."
		return

	_launch_game(p_name)


func _start_download(launch_after: bool) -> void:
	_is_downloading = true
	_launch_after_install = launch_after
	_check_btn.disabled = true
	if _browse_btn:
		_browse_btn.disabled = true
	_progress_bar.visible = true
	_progress_bar.value = 0.0
	_update_launch_button_text()
	_status_label.text = "Starting download..."

	var zip_path := _get_download_zip_path()
	DirAccess.make_dir_recursive_absolute(zip_path.get_base_dir())
	_http_dl.download_file = zip_path

	var headers: PackedStringArray = ["User-Agent: FamilyLauncher/1.0"]
	var err := _http_dl.request(_remote_zip_url, headers, HTTPClient.METHOD_GET)
	if err != OK:
		_is_downloading = false
		_progress_bar.visible = false
		_check_btn.disabled = false
		if _browse_btn:
			_browse_btn.disabled = false
		_status_label.text = "Failed to start download."
		_update_launch_button_text()


func _on_download_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	_is_downloading = false
	_progress_bar.visible = false
	_check_btn.disabled = false
	if _browse_btn:
		_browse_btn.disabled = false

	if result != HTTPRequest.RESULT_SUCCESS or response_code < 200 or response_code >= 400:
		_status_label.text = "Download failed (HTTP %d)." % response_code
		_update_launch_button_text()
		return

	_status_label.text = "Extracting game files..."
	if _extract_zip_to_game_dir(_get_download_zip_path()):
		_installed_version = _remote_version
		_update_needed = false
		_save_config()
		_refresh_installed_state()
		_status_label.text = "Updated to %s." % _installed_version
		if _launch_after_install:
			_launch_game(_name_input.text.strip_edges())
	else:
		_status_label.text = "Failed to extract update archive."
		_update_launch_button_text()


func _extract_zip_to_game_dir(zip_path: String) -> bool:
	var zr := ZIPReader.new()
	if zr.open(zip_path) != OK:
		return false
	var entries := zr.get_files()
	if entries.is_empty():
		zr.close()
		return false

	var target_root := _get_game_dir()
	var staging_root := target_root + "_staging"
	_remove_dir_recursive(staging_root)
	DirAccess.make_dir_recursive_absolute(staging_root)

	for file_entry in entries:
		if file_entry.ends_with("/"):
			DirAccess.make_dir_recursive_absolute(staging_root.path_join(file_entry))
			continue
		var out_path := staging_root.path_join(file_entry)
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		var data := zr.read_file(file_entry)
		var out_f := FileAccess.open(out_path, FileAccess.WRITE)
		if not out_f:
			zr.close()
			_remove_dir_recursive(staging_root)
			return false
		out_f.store_buffer(data)
		out_f.close()
	zr.close()

	# Cleanly replace the old game folder with the newly extracted version.
	if DirAccess.dir_exists_absolute(target_root):
		_remove_dir_recursive(target_root)
	if DirAccess.rename_absolute(staging_root, target_root) != OK:
		_remove_dir_recursive(staging_root)
		return false

	DirAccess.remove_absolute(ProjectSettings.globalize_path(zip_path))
	return true


func _remove_dir_recursive(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var da := DirAccess.open(dir_path)
	if not da:
		return
	da.list_dir_begin()
	var item := da.get_next()
	while not item.is_empty():
		if item != "." and item != "..":
			var full := dir_path.path_join(item)
			if da.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		item = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(dir_path)


func _launch_game(player_name: String) -> void:
	var exe_path := _get_game_exe_path()
	if not FileAccess.file_exists(exe_path):
		_status_label.text = "Missing %s" % exe_path
		return
	OS.create_process(exe_path, PackedStringArray(["--", "--name=" + player_name]))
	get_tree().quit()
