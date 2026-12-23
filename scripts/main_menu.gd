extends Control

# --- Node References ---
@onready var main_subtitle: Label = get_node_or_null("CenterContainer/VBoxContainer/TitleBox/Subtitle")
@onready var main_buttons_container: VBoxContainer = $CenterContainer/VBoxContainer/MainButtons
@onready var play_alone_button: Button = $CenterContainer/VBoxContainer/MainButtons/PlayAloneButton

# Campaign Nodes
@onready var campaign_panel: VBoxContainer = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel")
@onready var save_status_tag: Label = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/CampaignCard/CardVBox/StatusRow/SaveStatusTag")
@onready var chapter_title_label: Label = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/CampaignCard/CardVBox/ChapterTitleLabel")
@onready var checkpoint_location_label: Label = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/CampaignCard/CardVBox/CheckpointLocationLabel")
@onready var campaign_actions: VBoxContainer = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/CampaignActions")
@onready var continue_game_button: Button = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/CampaignActions/ContinueGameButton")
@onready var new_game_button: Button = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/CampaignActions/NewGameButton")
@onready var new_game_confirm_box: VBoxContainer = get_node_or_null("CenterContainer/VBoxContainer/CampaignPanel/NewGameConfirmBox")

@onready var multiplayer_panel: VBoxContainer = $CenterContainer/VBoxContainer/MultiplayerPanel
@onready var host_setup_panel: VBoxContainer = $CenterContainer/VBoxContainer/HostSetupPanel
@onready var join_methods_panel: VBoxContainer = $CenterContainer/VBoxContainer/JoinMethodsPanel
@onready var join_room_code_panel: VBoxContainer = $CenterContainer/VBoxContainer/JoinRoomCodePanel
@onready var join_lan_panel: VBoxContainer = $CenterContainer/VBoxContainer/JoinLanPanel
@onready var lobby_panel: VBoxContainer = $CenterContainer/VBoxContainer/LobbyPanel
@onready var options_panel: VBoxContainer = $CenterContainer/VBoxContainer/OptionsPanel

# Layout & Player Profile Nodes
@onready var center_container: Control = get_node_or_null("CenterContainer")
@onready var vbox_container: VBoxContainer = get_node_or_null("CenterContainer/VBoxContainer")
@onready var desktop_title_box: Control = get_node_or_null("CenterContainer/VBoxContainer/TitleBox")
@onready var options_player_name_input: LineEdit = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/IdentityBox/OptionsPlayerNameInput") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/IdentityBox/OptionsPlayerNameInput") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/IdentityBox/OptionsPlayerNameInput")
@onready var multiplayer_button: Button = get_node_or_null("CenterContainer/VBoxContainer/MainButtons/MultiplayerButton")
@onready var options_button: Button = get_node_or_null("CenterContainer/VBoxContainer/MainButtons/OptionsButton")
@onready var quit_button: Button = get_node_or_null("CenterContainer/VBoxContainer/MainButtons/QuitButton")

# First Launch Modal Nodes
@onready var first_launch_name_modal: Control = get_node_or_null("FirstLaunchNameModal")
@onready var name_modal_input: LineEdit = get_node_or_null("FirstLaunchNameModal/CenterContainer/NameCard/MarginContainer/CardVBox/NameModalInput")
@onready var name_modal_error: Label = get_node_or_null("FirstLaunchNameModal/CenterContainer/NameCard/MarginContainer/CardVBox/NameModalError")
@onready var name_modal_confirm_btn: Button = get_node_or_null("FirstLaunchNameModal/CenterContainer/NameCard/MarginContainer/CardVBox/NameModalConfirmButton")

# Mobile Dedicated Ergonomic Layout Nodes
@onready var mobile_header: Control = get_node_or_null("MobileHeader")
@onready var mobile_back_button: Button = get_node_or_null("MobileHeader/HeaderHBox/MobileBackButton")
@onready var mobile_main_layout: Control = get_node_or_null("MobileMainLayout")
@onready var mobile_multiplayer_button: Button = get_node_or_null("MobileMainLayout/SplitHBox/RightActions/MobileMultiplayerButton")
@onready var mobile_campaign_button: Button = get_node_or_null("MobileMainLayout/SplitHBox/RightActions/MobileCampaignButton")
@onready var mobile_options_button: Button = get_node_or_null("MobileMainLayout/SplitHBox/RightActions/MobileOptionsButton")
var force_mobile_layout: bool = false

@onready var host_setup_title: Label = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/HostSetupTitle")
@onready var host_setup_desc: Label = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/HostSetupDesc")
@onready var game_mode_option: OptionButton = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/RulesCapacityCard/RulesVBox/GameModeBox/GameModeOption") if get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/RulesCapacityCard/RulesVBox/GameModeBox/GameModeOption") != null else get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/GameModeBox/GameModeOption")
@onready var lobby_name_input: LineEdit = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/SessionIdentityCard/LobbyNameBox/LobbyNameInput") if get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/SessionIdentityCard/LobbyNameBox/LobbyNameInput") != null else get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/LobbyNameBox/LobbyNameInput")
@onready var max_players_option: OptionButton = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/RulesCapacityCard/RulesVBox/MaxPlayersBox/MaxPlayersOption") if get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/RulesCapacityCard/RulesVBox/MaxPlayersBox/MaxPlayersOption") != null else get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/MaxPlayersBox/MaxPlayersOption")
@onready var host_info_label: Label = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/HostInfoLabel")
@onready var start_host_button: Button = get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/StartHostButton")

# Join Nodes
@onready var room_code_input: LineEdit = get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeCard/RoomCodeRow/RoomCodeInput") if get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeCard/RoomCodeRow/RoomCodeInput") != null else get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeRow/RoomCodeInput")
@onready var paste_code_button: Button = get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeCard/RoomCodeRow/PasteCodeButton") if get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeCard/RoomCodeRow/PasteCodeButton") != null else get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeRow/PasteCodeButton")
@onready var join_room_code_button: Button = get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/JoinRoomCodeButton")
@onready var room_code_status_label: Label = get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeStatusLabel")

@onready var searching_label: Label = $CenterContainer/VBoxContainer/JoinLanPanel/SearchingLabel
@onready var lobby_list: VBoxContainer = $CenterContainer/VBoxContainer/JoinLanPanel/LobbyList
@onready var refresh_lan_button: Button = $CenterContainer/VBoxContainer/JoinLanPanel/RefreshLanButton

# Options UI nodes
@onready var voice_mode_option: OptionButton = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/VoiceBox/VoiceModeOption") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/VoiceBox/VoiceModeOption") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/VoiceBox/VoiceModeOption")
@onready var crosshair_check: CheckBox = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/CrosshairBox/CrosshairCheck") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/CrosshairBox/CrosshairCheck") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/CrosshairBox/CrosshairCheck")
@onready var mobile_section: Control = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/MobileSection") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/MobileSection") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/MobileSection")
@onready var touch_size_option: OptionButton = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/MobileSection/TouchSizeBox/TouchSizeOption") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/MobileSection/TouchSizeBox/TouchSizeOption") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/MobileSection/TouchSizeBox/TouchSizeOption")
@onready var windows_section: Control = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/WindowsSection") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/WindowsSection") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/WindowsSection")
@onready var display_mode_option: OptionButton = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/WindowsSection/DisplayModeBox/DisplayModeOption") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/WindowsSection/DisplayModeBox/DisplayModeOption") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/WindowsSection/DisplayModeBox/DisplayModeOption")
@onready var vsync_check: CheckBox = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/WindowsSection/VsyncBox/VsyncCheck") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/WindowsSection/VsyncBox/VsyncCheck") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/WindowsSection/VsyncBox/VsyncCheck")
var render_scale_option: OptionButton = null
var vhs_preset_option: OptionButton = null
const MENU_CUSTOMIZE_SCRIPT := preload("res://scripts/menu/menu_customize.gd")
const MENU_LOBBY_SCRIPT := preload("res://scripts/menu/menu_lobby.gd")
const MENU_OPTIONS_SCRIPT := preload("res://scripts/menu/menu_options.gd")
const INTRO_LOGO_OVERLAY_SCRIPT := preload("res://scripts/menu/intro_logo_overlay.gd")
const MENU_MIC_CALIB_SCRIPT := preload("res://scripts/menu/menu_mic_calib.gd")
const MENU_UPDATER_SCRIPT := preload("res://scripts/menu/menu_updater.gd")

var _customize_ctrl = null
var _lobby_ctrl = null
var _options_ctrl = null
var _mic_calib_ctrl = null
var _updater_ctrl = null

# Lobby UI nodes
@onready var lobby_title: Label = $CenterContainer/VBoxContainer/LobbyPanel/LobbyHeader/LobbyTitle
@onready var lobby_settings_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/LobbyHeader/LobbySettingsLabel
@onready var room_code_card: PanelContainer = $CenterContainer/VBoxContainer/LobbyPanel/RoomCodeCard
@onready var lobby_code_row: Control = $CenterContainer/VBoxContainer/LobbyPanel/RoomCodeCard
@onready var lobby_code_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/RoomCodeCard/LobbyCodeRow/LobbyCodeLabel
@onready var copy_code_button: Button = $CenterContainer/VBoxContainer/LobbyPanel/RoomCodeCard/LobbyCodeRow/CopyCodeButton
@onready var lobby_online_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/LobbyOnlineLabel
@onready var lobby_ip_row: HBoxContainer = $CenterContainer/VBoxContainer/LobbyPanel/LobbyIpRow
@onready var lobby_ip_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/LobbyIpRow/LobbyIpLabel
@onready var copy_ip_button: Button = $CenterContainer/VBoxContainer/LobbyPanel/LobbyIpRow/CopyIpButton
@onready var player_count_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/RosterCard/RosterVBox/RosterHeader/PlayerCountLabel
@onready var player_list_container: VBoxContainer = $CenterContainer/VBoxContainer/LobbyPanel/RosterCard/RosterVBox/PlayerListContainer
@onready var role_brief_card: PanelContainer = get_node_or_null("CenterContainer/VBoxContainer/LobbyPanel/RoleBriefCard")
@onready var role_desc_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/RoleBriefCard/RoleDescLabel
@onready var lobby_status_label: Label = $CenterContainer/VBoxContainer/LobbyPanel/LobbyStatusLabel
@onready var ready_button: Button = $CenterContainer/VBoxContainer/LobbyPanel/LobbyButtonsBox/ReadyButton
@onready var start_game_button: Button = $CenterContainer/VBoxContainer/LobbyPanel/LobbyButtonsBox/StartGameButton
@onready var match_settings_button: Button = get_node_or_null("CenterContainer/VBoxContainer/LobbyPanel/LobbyButtonsBox/MatchSettingsButton")
@onready var leave_lobby_button: Button = $CenterContainer/VBoxContainer/LobbyPanel/LobbyButtonsBox/LeaveLobbyButton

# Match Settings Modal nodes
@onready var match_settings_modal: Control = get_node_or_null("MatchSettingsModal")
@onready var modal_subtitle: Label = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalSubtitle")
@onready var modal_atmosphere_box: HBoxContainer = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalAtmosphereBox")
@onready var modal_atmosphere_option: OptionButton = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalAtmosphereBox/ModalAtmosphereOption")
@onready var modal_flashlight_box: HBoxContainer = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalFlashlightBox")
@onready var modal_flashlight_option: OptionButton = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalFlashlightBox/ModalFlashlightOption")
@onready var modal_enemy_reveal_box: HBoxContainer = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalEnemyRevealBox")
@onready var modal_enemy_reveal_option: OptionButton = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalEnemyRevealBox/ModalEnemyRevealOption")
@onready var modal_name_tags_check: CheckBox = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalNameTagsBox/ModalNameTagsCheck")
@onready var modal_done_button: Button = get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalDoneButton")
var modal_days_box: HBoxContainer = null
var modal_days_option: OptionButton = null
var modal_revives_box: HBoxContainer = null
var modal_revives_option: OptionButton = null
var modal_enemy_voice_box: HBoxContainer = null
var modal_enemy_voice_check: CheckBox = null
var _lobby_stage_container: SubViewportContainer = null
var _lobby_stage_3d: Node3D = null
var _vhs_rec_label: Label = null
var _vhs_time_label: Label = null
var _vhs_chrome_timer: float = 0.0
var _last_vhs_sec: int = -1

# Mic Calibration Fullscreen Slide nodes
@onready var mic_calib_panel: VBoxContainer = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel")
@onready var mic_calib_screen: Control = mic_calib_panel
@onready var calib_meter_status: Label = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/LiveMeterRow/MeterStatus")
@onready var calib_progress_bar: ProgressBar = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/CalibProgressBar")
@onready var manual_adjust_button: Button = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/ManualAdjustButton")
@onready var sliders_vbox: VBoxContainer = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/SlidersVBox")
@onready var calib_threshold_slider: HSlider = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/SlidersVBox/GateRow/ThresholdSlider")
@onready var calib_threshold_val: Label = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/SlidersVBox/GateRow/ThresholdValLabel")
@onready var calib_sens_slider: HSlider = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/SlidersVBox/SensRow/SensitivitySlider")
@onready var calib_sens_val: Label = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/SlidersVBox/SensRow/SensitivityValLabel")
@onready var calib_auto_button: Button = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/AutoCalibBox/AutoCalibButton")
@onready var calib_auto_status: Label = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/AutoCalibBox/AutoCalibStatus")
@onready var calib_dont_show_check: CheckBox = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/DontShowRow/CalibDontShowCheck")
@onready var save_calib_button: Button = get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/ProceedButton")

# Backward compatibility alias
@onready var mic_calib_modal: Control = mic_calib_screen

const CURRENT_GAME_VERSION: String = "v0.2.5-pre-alpha"
const GITHUB_RELEASES_URL: String = "https://api.github.com/repos/syzhn321-svg/family-game/releases?per_page=1"

# Update Checker Nodes
@onready var update_modal: Control = get_node_or_null("UpdateModal")
@onready var update_modal_version: Label = get_node_or_null("UpdateModal/ModalCenter/ModalCard/ModalVBox/TitleBox/ModalVersionLabel")
@onready var update_modal_desc: Label = get_node_or_null("UpdateModal/ModalCenter/ModalCard/ModalVBox/ModalDesc")
@onready var update_checker: HTTPRequest = get_node_or_null("UpdateChecker")
@onready var check_updates_button: Button = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/UpdateBox/CheckUpdatesButton") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/UpdateBox/CheckUpdatesButton") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/UpdateBox/CheckUpdatesButton")

var calib_voip_transmitter: VoipTransmitter = null
var auto_mic_sens_check: CheckButton = null
var mic_device_option: OptionButton = null

var discovered_servers: Dictionary = {}
var is_local_ready: bool = false


func _customize():
	if _customize_ctrl == null:
		_customize_ctrl = MENU_CUSTOMIZE_SCRIPT.new(self)
	return _customize_ctrl


func _lobby():
	if _lobby_ctrl == null:
		_lobby_ctrl = MENU_LOBBY_SCRIPT.new(self)
	return _lobby_ctrl


func _options():
	if _options_ctrl == null:
		_options_ctrl = MENU_OPTIONS_SCRIPT.new(self)
	return _options_ctrl


func _mic_calib():
	if _mic_calib_ctrl == null:
		_mic_calib_ctrl = MENU_MIC_CALIB_SCRIPT.new(self)
	return _mic_calib_ctrl


func _updater():
	if _updater_ctrl == null:
		_updater_ctrl = MENU_UPDATER_SCRIPT.new(self)
	return _updater_ctrl


func _make_horror_box(bg: Color, border: Color, border_w: int = 1, pad_h: int = 14, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _style_bw_inverted_button(btn: Button, inverted: bool = false, pad_h: int = 14, pad_v: int = 8) -> void:
	if not btn or not is_instance_valid(btn):
		return
	var focus_empty := StyleBoxEmpty.new()
	if inverted:
		var sb_n := _make_horror_box(Color(0.94, 0.94, 0.94, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, pad_h, pad_v)
		var sb_h := _make_horror_box(Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0, 1.0), 1, pad_h, pad_v)
		var sb_p := _make_horror_box(Color(0.78, 0.78, 0.78, 1.0), Color(0.92, 0.92, 0.92, 1.0), 1, pad_h, pad_v)
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("focus", focus_empty)
		btn.add_theme_color_override("font_color", Color(0.04, 0.04, 0.04, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(0.02, 0.02, 0.02, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.02, 0.02, 0.02, 1.0))
	else:
		var sb_n := _make_horror_box(Color(0.04, 0.04, 0.04, 0.92), Color(1.0, 1.0, 1.0, 0.34), 1, pad_h, pad_v)
		var sb_h := _make_horror_box(Color(0.15, 0.15, 0.15, 0.96), Color(1.0, 1.0, 1.0, 0.92), 1, pad_h, pad_v)
		var sb_p := _make_horror_box(Color(0.94, 0.94, 0.94, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, pad_h, pad_v)
		btn.add_theme_stylebox_override("normal", sb_n)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_p)
		btn.add_theme_stylebox_override("focus", focus_empty)
		btn.add_theme_color_override("font_color", Color(0.84, 0.84, 0.84, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))


func _apply_horror_ui_theme() -> void:
	var horror_theme := Theme.new()
	var mono_font := SystemFont.new()
	mono_font.font_names = PackedStringArray(["Consolas", "Courier New", "Monospace"])
	mono_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY

	var ui_font := SystemFont.new()
	ui_font.font_names = PackedStringArray(["Segoe UI", "Arial", "Sans-Serif"])
	horror_theme.default_font = ui_font

	# Stark Black & White In-Game HUD Palette
	var btn_normal := _make_horror_box(Color(0.04, 0.04, 0.04, 0.92), Color(0.88, 0.88, 0.88, 0.62), 1, 16, 10)
	var btn_hover := _make_horror_box(Color(0.15, 0.15, 0.15, 0.96), Color(1.0, 1.0, 1.0, 0.95), 1, 16, 10)
	var btn_pressed := _make_horror_box(Color(0.94, 0.94, 0.94, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, 16, 10)
	var btn_disabled := _make_horror_box(Color(0.03, 0.03, 0.03, 0.58), Color(0.45, 0.45, 0.45, 0.28), 1, 16, 10)

	horror_theme.set_stylebox("normal", "Button", btn_normal)
	horror_theme.set_stylebox("hover", "Button", btn_hover)
	horror_theme.set_stylebox("pressed", "Button", btn_pressed)
	horror_theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	horror_theme.set_stylebox("disabled", "Button", btn_disabled)
	horror_theme.set_color("font_color", "Button", Color(0.94, 0.94, 0.94, 1.0))
	horror_theme.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	horror_theme.set_color("font_pressed_color", "Button", Color(0.04, 0.04, 0.04, 1.0))
	horror_theme.set_color("font_disabled_color", "Button", Color(0.46, 0.46, 0.46, 0.72))

	horror_theme.set_stylebox("normal", "OptionButton", btn_normal)
	horror_theme.set_stylebox("hover", "OptionButton", btn_hover)
	horror_theme.set_stylebox("pressed", "OptionButton", btn_pressed)
	horror_theme.set_stylebox("focus", "OptionButton", StyleBoxEmpty.new())
	horror_theme.set_color("font_color", "OptionButton", Color(0.94, 0.94, 0.94, 1.0))
	horror_theme.set_color("font_hover_color", "OptionButton", Color(1.0, 1.0, 1.0, 1.0))

	var popup_bg := _make_horror_box(Color(0.03, 0.03, 0.03, 0.98), Color(0.92, 0.92, 0.92, 0.78), 1, 8, 8)
	var popup_hover := _make_horror_box(Color(0.94, 0.94, 0.94, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, 8, 6)
	horror_theme.set_stylebox("panel", "PopupMenu", popup_bg)
	horror_theme.set_stylebox("hover", "PopupMenu", popup_hover)
	horror_theme.set_color("font_color", "PopupMenu", Color(0.90, 0.90, 0.90, 1.0))
	horror_theme.set_color("font_hover_color", "PopupMenu", Color(0.04, 0.04, 0.04, 1.0))

	var input_normal := _make_horror_box(Color(0.03, 0.03, 0.03, 0.95), Color(0.80, 0.80, 0.80, 0.46), 1, 12, 8)
	var input_focus := _make_horror_box(Color(0.06, 0.06, 0.06, 0.98), Color(1.0, 1.0, 1.0, 0.96), 1, 12, 8)
	horror_theme.set_stylebox("normal", "LineEdit", input_normal)
	horror_theme.set_stylebox("focus", "LineEdit", input_focus)
	horror_theme.set_color("font_color", "LineEdit", Color(0.96, 0.96, 0.96, 1.0))
	horror_theme.set_color("font_placeholder_color", "LineEdit", Color(0.54, 0.54, 0.54, 0.78))

	var panel_bg := _make_horror_box(Color(0.03, 0.03, 0.03, 0.94), Color(1.0, 1.0, 1.0, 0.24), 1, 14, 12)
	horror_theme.set_stylebox("panel", "PanelContainer", panel_bg)
	horror_theme.set_color("font_color", "Label", Color(0.92, 0.92, 0.92, 1.0))
	horror_theme.set_color("font_color", "CheckBox", Color(0.92, 0.92, 0.92, 1.0))

	var sep_sb := StyleBoxLine.new()
	sep_sb.color = Color(1.0, 1.0, 1.0, 0.30)
	sep_sb.thickness = 1
	horror_theme.set_stylebox("separator", "HSeparator", sep_sb)

	var slider_rail := StyleBoxFlat.new()
	slider_rail.bg_color = Color(0.18, 0.18, 0.18, 0.95)
	slider_rail.set_corner_radius_all(0)
	slider_rail.content_margin_top = 2
	slider_rail.content_margin_bottom = 2
	var slider_fill := StyleBoxFlat.new()
	slider_fill.bg_color = Color(0.94, 0.94, 0.94, 0.96)
	slider_fill.set_corner_radius_all(0)
	slider_fill.content_margin_top = 2
	slider_fill.content_margin_bottom = 2
	horror_theme.set_stylebox("slider", "HSlider", slider_rail)
	horror_theme.set_stylebox("grabber_area", "HSlider", slider_fill)
	horror_theme.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)

	self.theme = horror_theme

	# Scratchy serif horror typography for main title & session title
	var scratch_sys := SystemFont.new()
	scratch_sys.font_names = PackedStringArray(["Chiller", "Papyrus", "Georgia", "Serif"])
	scratch_sys.multichannel_signed_distance_field = true
	var scratch_font := FontVariation.new()
	scratch_font.base_font = scratch_sys
	scratch_font.spacing_glyph = 5
	scratch_font.variation_embolden = 0.2

	var desktop_title := get_node_or_null("CenterContainer/VBoxContainer/TitleBox/Title") as Label
	if desktop_title:
		desktop_title.add_theme_font_override("font", scratch_font)
		desktop_title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.97, 1.0))
		desktop_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
		desktop_title.add_theme_constant_override("shadow_offset_x", 2)
		desktop_title.add_theme_constant_override("shadow_offset_y", 3)

	var mobile_title := get_node_or_null("MobileMainLayout/SplitHBox/LeftDossier/MobileTitleBox/MobileTitle") as Label
	if mobile_title:
		mobile_title.add_theme_font_override("font", scratch_font)
		mobile_title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.97, 1.0))
		mobile_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
		mobile_title.add_theme_constant_override("shadow_offset_x", 2)
		mobile_title.add_theme_constant_override("shadow_offset_y", 3)

	if lobby_title:
		lobby_title.add_theme_font_override("font", scratch_font)
		lobby_title.add_theme_font_size_override("font_size", 28)
		lobby_title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.97, 1.0))

	if main_subtitle:
		main_subtitle.add_theme_font_override("font", mono_font)
		main_subtitle.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.92))

	if lobby_code_label:
		lobby_code_label.add_theme_font_override("font", mono_font)
		lobby_code_label.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))

	if lobby_settings_label:
		lobby_settings_label.add_theme_font_override("font", mono_font)
		lobby_settings_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.92))


func _setup_vhs_menu_chrome() -> void:
	if get_node_or_null("VHSChromeOverlay") != null:
		return

	var mono_font := SystemFont.new()
	mono_font.font_names = PackedStringArray(["Consolas", "Courier New", "Monospace"])
	mono_font.antialiasing = TextServer.FONT_ANTIALIASING_GRAY

	var overlay := Control.new()
	overlay.name = "VHSChromeOverlay"
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)

	_vhs_rec_label = Label.new()
	_vhs_rec_label.name = "VHSRecLabel"
	_vhs_rec_label.text = "● REC"
	_vhs_rec_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vhs_rec_label.add_theme_font_override("font", mono_font)
	_vhs_rec_label.add_theme_font_size_override("font_size", 14)
	_vhs_rec_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 0.88))
	_vhs_rec_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_vhs_rec_label.offset_left = 28
	_vhs_rec_label.offset_top = 24
	overlay.add_child(_vhs_rec_label)

	var tape_tag := Label.new()
	tape_tag.name = "VHSTapeTag"
	tape_tag.text = "CAM-01 // ARCHIVE"
	tape_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tape_tag.add_theme_font_override("font", mono_font)
	tape_tag.add_theme_font_size_override("font_size", 13)
	tape_tag.add_theme_color_override("font_color", Color(0.88, 0.88, 0.88, 0.50))
	tape_tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tape_tag.offset_left = -220
	tape_tag.offset_right = -28
	tape_tag.offset_top = 24
	overlay.add_child(tape_tag)

	_vhs_time_label = Label.new()
	_vhs_time_label.name = "VHSTimeLabel"
	_vhs_time_label.text = "SP  00:00:00"
	_vhs_time_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vhs_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_vhs_time_label.add_theme_font_override("font", mono_font)
	_vhs_time_label.add_theme_font_size_override("font_size", 14)
	_vhs_time_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 0.72))
	_vhs_time_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_vhs_time_label.offset_left = -200
	_vhs_time_label.offset_right = -28
	_vhs_time_label.offset_top = -44
	_vhs_time_label.offset_bottom = -22
	overlay.add_child(_vhs_time_label)


func _ready() -> void:
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_setup_default_values()
	_apply_horror_ui_theme()
	_setup_vhs_menu_chrome()
	_sync_vhs_chrome_visibility(_is_mobile_platform())
	
	var net := get_node_or_null("/root/NetworkManager")
	var skip_startup: bool = false
	if net:
		net.connection_succeeded.connect(_on_connection_succeeded)
		net.connection_failed.connect(_on_connection_failed)
		net.server_disconnected.connect(_on_server_disconnected)
		net.server_found.connect(_on_server_found)
		net.lobby_updated.connect(_update_lobby_ui)
		net.upnp_completed.connect(_on_upnp_completed)
		net.room_code_ready.connect(_on_room_code_ready)
		net.signaling_status_changed.connect(_on_signaling_status_changed)
		if net.get("local_settings") != null:
			skip_startup = bool(net.local_settings.get("skip_startup_mic_calib", false))

	if copy_code_button and not copy_code_button.pressed.is_connected(_on_copy_code_pressed):
		copy_code_button.pressed.connect(_on_copy_code_pressed)
	if copy_ip_button and not copy_ip_button.pressed.is_connected(_on_copy_ip_pressed):
		copy_ip_button.pressed.connect(_on_copy_ip_pressed)

	if mobile_back_button and not mobile_back_button.pressed.is_connected(_on_mobile_back_pressed):
		mobile_back_button.pressed.connect(_on_mobile_back_pressed)
	if mobile_multiplayer_button and not mobile_multiplayer_button.pressed.is_connected(_on_multiplayer_pressed):
		mobile_multiplayer_button.pressed.connect(_on_multiplayer_pressed)
	if mobile_campaign_button and not mobile_campaign_button.pressed.is_connected(_on_campaign_pressed):
		mobile_campaign_button.pressed.connect(_on_campaign_pressed)
	if mobile_options_button and not mobile_options_button.pressed.is_connected(_on_options_pressed):
		mobile_options_button.pressed.connect(_on_options_pressed)
	if options_player_name_input and not options_player_name_input.text_changed.is_connected(_on_options_player_name_changed):
		options_player_name_input.text_changed.connect(_on_options_player_name_changed)
	if name_modal_confirm_btn and not name_modal_confirm_btn.pressed.is_connected(_on_first_launch_name_confirm_pressed):
		name_modal_confirm_btn.pressed.connect(_on_first_launch_name_confirm_pressed)
	if name_modal_input and not name_modal_input.text_submitted.is_connected(_on_first_launch_name_submitted):
		name_modal_input.text_submitted.connect(_on_first_launch_name_submitted)

	_check_for_updates(false)
	_setup_customize_buttons()

	_apply_mobile_ui_scaling()

	var save_mgr := get_node_or_null("/root/SaveManager")
	var has_name: bool = save_mgr != null and save_mgr.has_player_name()

	if not has_name:
		_show_first_launch_name_modal()
	else:
		_show_main_buttons()

	if DisplayServer.get_name() != "headless" and not INTRO_LOGO_OVERLAY_SCRIPT.has_played_session():
		var intro_overlay := INTRO_LOGO_OVERLAY_SCRIPT.new()
		intro_overlay.name = "IntroLogoOverlay"
		add_child(intro_overlay)


func _setup_default_values() -> void:
	var cur_name := _get_player_name()
	if lobby_name_input:
		lobby_name_input.text = "%s's Session" % cur_name
	if options_player_name_input:
		options_player_name_input.text = cur_name
	
	# Game Mode options (Story Mode locked for now)
	if game_mode_option:
		game_mode_option.clear()
		game_mode_option.add_item("Story Mode (Coming Soon)", 0)
		game_mode_option.set_item_disabled(0, true)
		game_mode_option.add_item("Escape Mode", 1)
		game_mode_option.select(1)
		if not game_mode_option.item_selected.is_connected(_on_game_mode_option_selected):
			game_mode_option.item_selected.connect(_on_game_mode_option_selected)

	# Setup Modal Controls
	if modal_atmosphere_option:
		modal_atmosphere_option.clear()
		modal_atmosphere_option.add_item("Midnight (Pitch Black)", 0)
		modal_atmosphere_option.add_item("Dusk (Dim Twilight)", 1)
		modal_atmosphere_option.select(0)
		if not modal_atmosphere_option.item_selected.is_connected(_on_modal_atmosphere_selected):
			modal_atmosphere_option.item_selected.connect(_on_modal_atmosphere_selected)

	if modal_flashlight_option:
		modal_flashlight_option.clear()
		modal_flashlight_option.add_item("Squad Roles (Player Choice)", 0)
		modal_flashlight_option.add_item("Mystery Roulette (Random)", 1)
		modal_flashlight_option.add_item("All Hand-Crank (Uniform Panic)", 2)
		modal_flashlight_option.add_item("All Battery (Uniform Scavenger)", 3)
		modal_flashlight_option.add_item("All Classic Normal (Infinite)", 4)
		modal_flashlight_option.add_item("All Disabled (Pitch Black)", 5)
		modal_flashlight_option.select(0)
		if not modal_flashlight_option.item_selected.is_connected(_on_modal_flashlight_selected):
			modal_flashlight_option.item_selected.connect(_on_modal_flashlight_selected)

	if modal_enemy_reveal_option:
		modal_enemy_reveal_option.clear()
		modal_enemy_reveal_option.add_item("Triggered (Explore First)", 0)
		modal_enemy_reveal_option.add_item("Immediate (Granny-Style)", 1)
		modal_enemy_reveal_option.add_item("Delayed (60s Grace)", 2)
		modal_enemy_reveal_option.select(0)
		if not modal_enemy_reveal_option.item_selected.is_connected(_on_modal_enemy_reveal_selected):
			modal_enemy_reveal_option.item_selected.connect(_on_modal_enemy_reveal_selected)

	if modal_name_tags_check:
		modal_name_tags_check.button_pressed = true
		if not modal_name_tags_check.toggled.is_connected(_on_modal_name_tags_toggled):
			modal_name_tags_check.toggled.connect(_on_modal_name_tags_toggled)

	_setup_survival_modal_toggles()

	if match_settings_button and not match_settings_button.pressed.is_connected(_on_match_settings_button_pressed):
		match_settings_button.pressed.connect(_on_match_settings_button_pressed)

	if modal_done_button and not modal_done_button.pressed.is_connected(_on_modal_done_pressed):
		modal_done_button.pressed.connect(_on_modal_done_pressed)

	# Max players options
	max_players_option.clear()
	max_players_option.add_item("2 Players", 2)
	max_players_option.add_item("3 Players", 3)
	max_players_option.add_item("4 Players", 4)
	max_players_option.select(2)  # Default 4 players

	# Platform-tailored Voice Mode options & Layout
	var is_mobile := _is_mobile_platform()
	if vbox_container:
		if is_mobile:
			vbox_container.custom_minimum_size = Vector2(680, 0)
		else:
			vbox_container.custom_minimum_size = Vector2(540, 0)
	if quit_button:
		quit_button.visible = not is_mobile
	voice_mode_option.clear()
	voice_mode_option.add_item("Voice Detection (Auto-detect)", 0)
	voice_mode_option.add_item("Always On (Continuous)", 1)
	if not is_mobile:
		voice_mode_option.add_item("Push-to-Talk (Hold [V])", 2)

	var net := get_node_or_null("/root/NetworkManager")
	if net:
		var v_mode: String = str(net.local_settings.get("voice_mode", "open_mic"))
		if v_mode == "always_on":
			voice_mode_option.select(1)
		elif v_mode == "ptt" and not is_mobile:
			voice_mode_option.select(2)
		else:
			voice_mode_option.select(0)

		crosshair_check.button_pressed = bool(net.local_settings.get("crosshair_enabled", false))
		_setup_audio_pro_options()
		_setup_visual_preset_options(
			net.get_render_scale_preset() if net.has_method("get_render_scale_preset") else "Normal",
			net.get_vhs_preset() if net.has_method("get_vhs_preset") else "Normal"
		)

		if touch_size_option:
			touch_size_option.clear()
			touch_size_option.add_item("Small", 0)
			touch_size_option.add_item("Normal", 1)
			touch_size_option.add_item("Large", 2)
			var current_size: String = str(net.local_settings.get("touch_size", "Normal"))
			match current_size:
				"Small": touch_size_option.select(0)
				"Large": touch_size_option.select(2)
				_: touch_size_option.select(1)

		if display_mode_option:
			display_mode_option.clear()
			display_mode_option.add_item("Windowed", 0)
			display_mode_option.add_item("Fullscreen", 1)
			display_mode_option.add_item("Exclusive Fullscreen", 2)
			var current_display: int = int(net.local_settings.get("display_mode", 0))
			display_mode_option.select(clampi(current_display, 0, 2))
			if not is_mobile:
				_apply_display_mode(current_display)

		if vsync_check:
			var vsync_enabled: bool = bool(net.local_settings.get("vsync_enabled", true))
			vsync_check.button_pressed = vsync_enabled
			if not is_mobile:
				_apply_vsync(vsync_enabled)

		_update_platform_options_visibility()

		if not str(net.last_disconnect_reason).is_empty():
			if main_subtitle:
				main_subtitle.text = str(net.last_disconnect_reason).to_upper()
			net.last_disconnect_reason = ""


func _on_options_player_name_changed(new_text: String) -> void:
	var clean := new_text.strip_edges()
	if not clean.is_empty():
		var save_mgr := get_node_or_null("/root/SaveManager")
		if save_mgr:
			save_mgr.set_player_name(clean)
		var net := get_node_or_null("/root/NetworkManager")
		if net:
			net.local_player_name = clean
		if lobby_name_input and (lobby_name_input.text.is_empty() or lobby_name_input.text.ends_with("'s Session")):
			lobby_name_input.text = "%s's Session" % clean
	_mark_options_dirty()


func _show_first_launch_name_modal() -> void:
	_hide_all_panels()
	if center_container:
		center_container.visible = false
	if mobile_main_layout:
		mobile_main_layout.visible = false
	if mobile_header:
		mobile_header.visible = false
	if first_launch_name_modal:
		first_launch_name_modal.visible = true
		if name_modal_error:
			name_modal_error.visible = false
		if name_modal_input:
			if name_modal_input.text.strip_edges().is_empty():
				var sys_user := OS.get_environment("USERNAME")
				if sys_user.is_empty():
					sys_user = OS.get_environment("USER")
				name_modal_input.text = sys_user if not sys_user.is_empty() else ""
			name_modal_input.grab_focus()


func _on_first_launch_name_confirm_pressed() -> void:
	if not name_modal_input:
		return
	var clean := name_modal_input.text.strip_edges()
	if clean.is_empty():
		if name_modal_error:
			name_modal_error.text = "Please enter a valid call-sign."
			name_modal_error.visible = true
		return
	
	var save_mgr := get_node_or_null("/root/SaveManager")
	if save_mgr:
		save_mgr.set_player_name(clean)
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_player_name = clean
	
	if options_player_name_input:
		options_player_name_input.text = clean
	if lobby_name_input and (lobby_name_input.text.is_empty() or lobby_name_input.text.ends_with("'s Session")):
		lobby_name_input.text = "%s's Session" % clean
	
	if first_launch_name_modal:
		first_launch_name_modal.visible = false
	
	_show_main_buttons()


func _on_first_launch_name_submitted(_text: String) -> void:
	_on_first_launch_name_confirm_pressed()


func _apply_mobile_ui_scaling() -> void:
	if not _is_mobile_platform():
		return

	if vbox_container:
		vbox_container.custom_minimum_size = Vector2(860, 0)

	# 2x size for sub-panel hero and action buttons
	var hero_buttons: Array = [
		get_node_or_null("CenterContainer/VBoxContainer/MultiplayerPanel/HostCoopButton"),
		get_node_or_null("CenterContainer/VBoxContainer/MultiplayerPanel/JoinCoopButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinMethodsPanel/JoinOnlineButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinMethodsPanel/JoinLanButton")
	]
	for btn in hero_buttons:
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(0, 116)
			btn.add_theme_font_size_override("font_size", 24)

	var action_buttons: Array = [
		start_host_button, join_room_code_button
	]
	for btn in action_buttons:
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(0, 100)
			btn.add_theme_font_size_override("font_size", 26)

	var secondary_buttons: Array = [
		get_node_or_null("CenterContainer/VBoxContainer/MultiplayerPanel/BackFromMultiplayerButton"),
		get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/BackFromHostSetupButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinMethodsPanel/BackFromJoinMethodsButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/BackFromRoomCodeButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinLanPanel/BackFromLanButton"),
		get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/BackFromOptionsButton"),
		refresh_lan_button,
		(get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/MicBox/CalibrateMicButton") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/MicBox/CalibrateMicButton") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/MicBox/CalibrateMicButton")),
		check_updates_button
	]
	for btn in secondary_buttons:
		if is_instance_valid(btn):
			btn.custom_minimum_size = Vector2(0, 80)
			btn.add_theme_font_size_override("font_size", 22)

	if paste_code_button:
		paste_code_button.custom_minimum_size = Vector2(140, 80)
		paste_code_button.add_theme_font_size_override("font_size", 22)

	# 2x size for text inputs
	var line_edits: Array = [
		lobby_name_input, room_code_input, options_player_name_input
	]
	for le in line_edits:
		if is_instance_valid(le):
			le.custom_minimum_size = Vector2(0, 80)
			le.add_theme_font_size_override("font_size", 24)

	# 2x size for OptionButtons
	var option_buttons: Array = [
		game_mode_option, max_players_option, voice_mode_option, touch_size_option
	]
	for opt in option_buttons:
		if is_instance_valid(opt):
			opt.custom_minimum_size = Vector2(0, 76)
			opt.add_theme_font_size_override("font_size", 22)

	# 2x size for CheckBoxes
	var check_boxes: Array = [
		crosshair_check, calib_dont_show_check
	]
	for cb in check_boxes:
		if is_instance_valid(cb):
			cb.custom_minimum_size = Vector2(0, 64)
			cb.add_theme_font_size_override("font_size", 22)

	# 2x size for sub-panel titles
	var panel_titles: Array = [
		get_node_or_null("CenterContainer/VBoxContainer/MultiplayerPanel/MultiplayerTitle"),
		host_setup_title,
		get_node_or_null("CenterContainer/VBoxContainer/JoinMethodsPanel/JoinMethodsTitle"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/JoinRoomTitle"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinLanPanel/JoinLanTitle"),
		get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsTitle"),
		get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/CalibHeader")
	]
	for lbl in panel_titles:
		if is_instance_valid(lbl):
			lbl.add_theme_font_size_override("font_size", 32)

	var panel_descs: Array = [
		get_node_or_null("CenterContainer/VBoxContainer/MultiplayerPanel/MultiplayerDesc"),
		host_setup_desc,
		get_node_or_null("CenterContainer/VBoxContainer/JoinMethodsPanel/JoinMethodsDesc"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/RoomCodeDesc"),
		get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/CalibHint"),
		get_node_or_null("CenterContainer/VBoxContainer/MicCalibrationPanel/LiveMeterRow/MeterLabel"),
		calib_meter_status,
		calib_auto_status,
		calib_threshold_val,
		calib_sens_val
	]
	for lbl in panel_descs:
		if is_instance_valid(lbl):
			lbl.add_theme_font_size_override("font_size", 20)

	# Calibration controls
	if calib_progress_bar:
		calib_progress_bar.custom_minimum_size = Vector2(0, 48)
	if calib_auto_button:
		calib_auto_button.custom_minimum_size = Vector2(0, 80)
		calib_auto_button.add_theme_font_size_override("font_size", 22)
	if manual_adjust_button:
		manual_adjust_button.custom_minimum_size = Vector2(0, 68)
		manual_adjust_button.add_theme_font_size_override("font_size", 20)
	if calib_threshold_slider:
		calib_threshold_slider.custom_minimum_size = Vector2(0, 52)
	if calib_sens_slider:
		calib_sens_slider.custom_minimum_size = Vector2(0, 52)
	if save_calib_button:
		save_calib_button.custom_minimum_size = Vector2(0, 96)
		save_calib_button.add_theme_font_size_override("font_size", 26)

	# First launch modal 2x sizing
	if first_launch_name_modal:
		var name_card := first_launch_name_modal.get_node_or_null("CenterContainer/NameCard") as Control
		if name_card:
			name_card.custom_minimum_size = Vector2(750, 0)
		if name_modal_input:
			name_modal_input.custom_minimum_size = Vector2(0, 84)
			name_modal_input.add_theme_font_size_override("font_size", 26)
		if name_modal_confirm_btn:
			name_modal_confirm_btn.custom_minimum_size = Vector2(0, 88)
			name_modal_confirm_btn.add_theme_font_size_override("font_size", 26)
		var tag_lbl := first_launch_name_modal.get_node_or_null("CenterContainer/NameCard/MarginContainer/CardVBox/NameModalTag") as Label
		if tag_lbl:
			tag_lbl.add_theme_font_size_override("font_size", 18)
		var title_lbl := first_launch_name_modal.get_node_or_null("CenterContainer/NameCard/MarginContainer/CardVBox/NameModalTitle") as Label
		if title_lbl:
			title_lbl.add_theme_font_size_override("font_size", 34)
		var desc_lbl := first_launch_name_modal.get_node_or_null("CenterContainer/NameCard/MarginContainer/CardVBox/NameModalDesc") as Label
		if desc_lbl:
			desc_lbl.add_theme_font_size_override("font_size", 20)

	_updater().style_update_modal(true)
	_style_mobile_main_menu()
	_sync_vhs_chrome_visibility(true)


func _sync_vhs_chrome_visibility(is_mobile: bool) -> void:
	var vhs := get_node_or_null("VHSChromeOverlay") as Control
	if vhs:
		vhs.visible = not is_mobile


func _make_borderless_mobile_menu_btn(btn: Button, font_sz: int, min_h: int, is_hero: bool, is_disabled: bool = false) -> void:
	if btn == null or not is_instance_valid(btn):
		return
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.custom_minimum_size = Vector2(0, min_h)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_sz)

	var sb_n := StyleBoxFlat.new()
	sb_n.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb_n.set_border_width_all(0)
	sb_n.set_corner_radius_all(0)
	sb_n.content_margin_left = 18
	sb_n.content_margin_right = 18
	sb_n.content_margin_top = 10
	sb_n.content_margin_bottom = 10

	var sb_h := StyleBoxFlat.new()
	sb_h.bg_color = Color(1.0, 1.0, 1.0, 0.08)
	sb_h.set_border_width_all(0)
	sb_h.border_width_left = 3
	sb_h.border_color = Color(1.0, 1.0, 1.0, 0.88)
	sb_h.set_corner_radius_all(0)
	sb_h.content_margin_left = 18
	sb_h.content_margin_right = 18
	sb_h.content_margin_top = 10
	sb_h.content_margin_bottom = 10

	var sb_p := StyleBoxFlat.new()
	sb_p.bg_color = Color(1.0, 1.0, 1.0, 0.16)
	sb_p.set_border_width_all(0)
	sb_p.border_width_left = 3
	sb_p.border_color = Color(1.0, 1.0, 1.0, 1.0)
	sb_p.set_corner_radius_all(0)
	sb_p.content_margin_left = 18
	sb_p.content_margin_right = 18
	sb_p.content_margin_top = 10
	sb_p.content_margin_bottom = 10

	var sb_d := StyleBoxFlat.new()
	sb_d.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	sb_d.set_border_width_all(0)
	sb_d.set_corner_radius_all(0)
	sb_d.content_margin_left = 18
	sb_d.content_margin_right = 18
	sb_d.content_margin_top = 10
	sb_d.content_margin_bottom = 10

	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_p)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	if is_hero:
		btn.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
	else:
		btn.add_theme_color_override("font_color", Color(0.80, 0.80, 0.80, 0.94))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))

	if is_disabled:
		btn.disabled = true
		btn.add_theme_color_override("font_disabled_color", Color(0.42, 0.42, 0.42, 0.62))


func _style_mobile_main_menu() -> void:
	var ver_badge := get_node_or_null("MobileHeader/HeaderHBox/MobileVersionBadge") as Label
	if ver_badge:
		ver_badge.text = CURRENT_GAME_VERSION
		ver_badge.add_theme_font_size_override("font_size", 14)
		ver_badge.add_theme_color_override("font_color", Color(0.58, 0.58, 0.58, 0.68))

	var story_brief := get_node_or_null("MobileMainLayout/SplitHBox/LeftDossier/MobileStoryBrief") as Control
	if story_brief:
		story_brief.visible = false

	var split_hbox := get_node_or_null("MobileMainLayout/SplitHBox") as HBoxContainer
	if split_hbox:
		split_hbox.custom_minimum_size = Vector2(960, 420)
		split_hbox.add_theme_constant_override("separation", 64)

	var left_dossier := get_node_or_null("MobileMainLayout/SplitHBox/LeftDossier") as VBoxContainer
	if left_dossier:
		left_dossier.custom_minimum_size = Vector2(440, 0)
		left_dossier.add_theme_constant_override("separation", 8)

	var mobile_title := get_node_or_null("MobileMainLayout/SplitHBox/LeftDossier/MobileTitleBox/MobileTitle") as Label
	if mobile_title:
		mobile_title.add_theme_font_size_override("font_size", 74)
		mobile_title.add_theme_color_override("font_color", Color(0.97, 0.97, 0.97, 1.0))

	var mobile_sub := get_node_or_null("MobileMainLayout/SplitHBox/LeftDossier/MobileTitleBox/MobileSubtitle") as Label
	if mobile_sub:
		mobile_sub.text = "CO-OP SURVIVAL ESCAPE"
		mobile_sub.add_theme_font_size_override("font_size", 16)
		mobile_sub.add_theme_color_override("font_color", Color(0.64, 0.64, 0.64, 0.80))

	var right_actions := get_node_or_null("MobileMainLayout/SplitHBox/RightActions") as VBoxContainer
	if right_actions:
		right_actions.custom_minimum_size = Vector2(420, 0)
		right_actions.add_theme_constant_override("separation", 8)

	if mobile_multiplayer_button:
		mobile_multiplayer_button.text = "MULTIPLAYER"
		_make_borderless_mobile_menu_btn(mobile_multiplayer_button, 30, 74, true, false)

	if mobile_campaign_button:
		mobile_campaign_button.text = "CAMPAIGN (COMING SOON)"
		_make_borderless_mobile_menu_btn(mobile_campaign_button, 20, 62, false, true)

	var mob_custom_btn := get_node_or_null("MobileMainLayout/SplitHBox/RightActions/MobileCustomizeButton") as Button
	if mob_custom_btn:
		mob_custom_btn.text = "CUSTOMIZE"
		_make_borderless_mobile_menu_btn(mob_custom_btn, 26, 68, false, false)

	if mobile_options_button:
		mobile_options_button.text = "OPTIONS"
		_make_borderless_mobile_menu_btn(mobile_options_button, 26, 68, false, false)


func _on_mobile_back_pressed() -> void:
	if _customize().handle_back_pressed():
		return
	if host_setup_panel and host_setup_panel.visible:
		_on_back_to_multiplayer_pressed()
	elif join_room_code_panel and join_room_code_panel.visible:
		_on_back_to_join_methods_pressed()
	elif join_lan_panel and join_lan_panel.visible:
		_on_back_to_join_methods_pressed()
	elif join_methods_panel and join_methods_panel.visible:
		_on_back_to_multiplayer_pressed()
	elif multiplayer_panel and multiplayer_panel.visible:
		_show_main_buttons()
	elif options_panel and options_panel.visible:
		_show_main_buttons()
	elif mic_calib_screen and mic_calib_screen.visible:
		_on_save_calib_button_pressed()
	elif campaign_panel and campaign_panel.visible:
		_show_main_buttons()
	elif lobby_panel and lobby_panel.visible:
		_on_leave_lobby_pressed()
	else:
		_show_main_buttons()


func _is_mobile_platform() -> bool:
	if force_mobile_layout:
		return true
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("is_mobile_ui"):
		return bool(net.is_mobile_ui())
	return OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios") or OS.has_feature("mobile")


func _update_subpanel_layout() -> void:
	var is_mobile := _is_mobile_platform()
	_sync_vhs_chrome_visibility(is_mobile)
	if center_container:
		center_container.visible = true
	if mobile_main_layout:
		mobile_main_layout.visible = false
	if is_mobile:
		if mobile_header: mobile_header.visible = true
		if mobile_back_button: mobile_back_button.visible = true
		if vbox_container: vbox_container.custom_minimum_size = Vector2(860, 0)
	else:
		if mobile_header: mobile_header.visible = false
		if mobile_back_button: mobile_back_button.visible = false
		if vbox_container: vbox_container.custom_minimum_size = Vector2(520, 0)

	# Hide redundant bottom centered BACK buttons on mobile view (mobile uses top-left < BACK).
	# Keep bottom centered BACK buttons on desktop/PC view.
	var bottom_back_buttons: Array = [
		get_node_or_null("CenterContainer/VBoxContainer/MultiplayerPanel/BackFromMultiplayerButton"),
		get_node_or_null("CenterContainer/VBoxContainer/HostSetupPanel/BackFromHostSetupButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinMethodsPanel/BackFromJoinMethodsButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinRoomCodePanel/BackFromRoomCodeButton"),
		get_node_or_null("CenterContainer/VBoxContainer/JoinLanPanel/BackFromLanButton"),
		get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/BackFromOptionsButton"),
		get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/HSeparatorOptions"),
	]
	for btn in bottom_back_buttons:
		if btn and is_instance_valid(btn):
			btn.visible = not is_mobile


# --- Navigation Helpers ---
func _set_player_name_visible(_p_visible: bool) -> void:
	pass



func _hide_all_panels() -> void:
	main_buttons_container.visible = false
	if mobile_main_layout: mobile_main_layout.visible = false
	if desktop_title_box: desktop_title_box.visible = false
	if campaign_panel: campaign_panel.visible = false
	if multiplayer_panel: multiplayer_panel.visible = false
	if host_setup_panel: host_setup_panel.visible = false
	if join_methods_panel: join_methods_panel.visible = false
	if join_room_code_panel: join_room_code_panel.visible = false
	if join_lan_panel: join_lan_panel.visible = false
	lobby_panel.visible = false
	if _lobby_stage_container:
		_lobby_stage_container.visible = false
	if _lobby_stage_3d and is_instance_valid(_lobby_stage_3d):
		_lobby_stage_3d.set_process(false)
	options_panel.visible = false
	if match_settings_modal: match_settings_modal.visible = false
	if mic_calib_screen: mic_calib_screen.visible = false
	if mic_calib_modal and mic_calib_modal != mic_calib_screen: mic_calib_modal.visible = false
	if first_launch_name_modal: first_launch_name_modal.visible = false


func _show_main_buttons() -> void:
	_hide_all_panels()
	var is_mobile := _is_mobile_platform()
	_sync_vhs_chrome_visibility(is_mobile)
	
	if is_mobile:
		# --- Mobile Presentation: Clean Borderless Typographic Layout ---
		_style_mobile_main_menu()
		if center_container:
			center_container.visible = false
		if mobile_main_layout:
			mobile_main_layout.visible = true
		if mobile_header:
			mobile_header.visible = true
		if mobile_back_button:
			mobile_back_button.visible = false
		if desktop_title_box:
			desktop_title_box.visible = false
		if main_buttons_container:
			main_buttons_container.visible = false
	else:
		# --- Desktop Presentation: Restored Classic Horror Centered Look ---
		if mobile_main_layout:
			mobile_main_layout.visible = false
		if mobile_header:
			mobile_header.visible = false
		if center_container:
			center_container.visible = true
		if desktop_title_box:
			desktop_title_box.visible = true
		if main_buttons_container:
			main_buttons_container.visible = true
		if vbox_container:
			vbox_container.custom_minimum_size = Vector2(520, 0)
		if multiplayer_button:
			multiplayer_button.custom_minimum_size = Vector2(0, 44)
			multiplayer_button.text = "MULTIPLAYER"
		if play_alone_button:
			play_alone_button.custom_minimum_size = Vector2(0, 44)
			play_alone_button.disabled = true
			play_alone_button.text = "CAMPAIGN (COMING SOON)"
			play_alone_button.tooltip_text = "Campaign mode is currently in development."
		if options_button:
			options_button.custom_minimum_size = Vector2(0, 44)
			options_button.text = "OPTIONS"
		if quit_button:
			quit_button.custom_minimum_size = Vector2(0, 38)
			quit_button.visible = true
			quit_button.text = "QUIT"

	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.stop_listening()

	_updater().open_pending_update_if_any()


func _show_campaign_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	if main_subtitle:
		main_subtitle.text = "CO-OP ESCAPE"
	if campaign_panel:
		campaign_panel.visible = true
	if campaign_actions:
		campaign_actions.visible = true
	if new_game_confirm_box:
		new_game_confirm_box.visible = false

	var save_mgr := get_node_or_null("/root/SaveManager")
	var has_save: bool = save_mgr and save_mgr.has_campaign_save()
	if has_save:
		var summary: Dictionary = save_mgr.get_campaign_save_summary()
		var ch_title: String = str(summary.get("chapter_title", "Chapter 1: The Midnight Return"))
		var cp_disp: String = str(summary.get("checkpoint_display", "Checkpoint"))
		if save_status_tag:
			save_status_tag.text = "ACTIVE CHECKPOINT"
			save_status_tag.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
		if chapter_title_label:
			chapter_title_label.text = ch_title
		if checkpoint_location_label:
			checkpoint_location_label.text = "Checkpoint: %s" % cp_disp
		if continue_game_button:
			continue_game_button.visible = true
			continue_game_button.text = "CONTINUE"
		if new_game_button:
			new_game_button.text = "NEW GAME"
	else:
		if save_status_tag:
			save_status_tag.text = "NO SAVE FILE"
			save_status_tag.add_theme_color_override("font_color", Color(0.60, 0.60, 0.60, 0.92))
		if chapter_title_label:
			chapter_title_label.text = "Fresh Journey"
		if checkpoint_location_label:
			checkpoint_location_label.text = "Begin your survival inside the dark."
		if continue_game_button:
			continue_game_button.visible = false
		if new_game_button:
			new_game_button.text = "START NEW GAME"


func _show_multiplayer_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	if main_subtitle:
		main_subtitle.text = "CO-OP ESCAPE"
	multiplayer_panel.visible = true


func _show_host_setup_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	if main_subtitle:
		main_subtitle.text = "CO-OP ESCAPE"
	host_setup_panel.visible = true
	
	var p_name := _get_player_name()
	if lobby_name_input.text.is_empty() or lobby_name_input.text.ends_with("'s House") or lobby_name_input.text.ends_with("'s Convoy") or lobby_name_input.text.ends_with("'s Session"):
		lobby_name_input.text = "%s's Session" % p_name
	
	var net := get_node_or_null("/root/NetworkManager")
	var local_ip: String = net._get_local_ip() if net else "127.0.0.1"
	var default_port: int = net.DEFAULT_PORT if net else 8910
	
	host_setup_title.text = "CREATE LOBBY"
	host_setup_desc.text = "Session Settings"
	host_info_label.text = "Local IP: %s (Port %d)" % [local_ip, default_port]
	start_host_button.text = "START LOBBY"


func _on_game_mode_option_selected(_idx: int) -> void:
	pass


func _show_join_methods_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	join_methods_panel.visible = true


func _show_join_room_code_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	join_room_code_panel.visible = true
	room_code_status_label.text = ""


func _show_join_lan_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	join_lan_panel.visible = true
	_refresh_lan_search()


func _show_lobby_panel() -> void:
	_lobby().show_lobby_panel()


func _on_lobby_viewport_resized() -> void:
	_lobby().on_lobby_viewport_resized()


func _apply_lobby_profile_layout(is_mobile: bool) -> void:
	_lobby().apply_lobby_profile_layout(is_mobile)


func _arrange_lobby_action_row(lobby_buttons: Control, is_mobile: bool) -> void:
	_lobby().arrange_lobby_action_row(lobby_buttons, is_mobile)


func _find_lobby_child(node_name: String, cols: HBoxContainer, desk_vbox: VBoxContainer) -> Control:
	return _lobby().find_lobby_child(node_name, cols, desk_vbox)

func _show_options_panel() -> void:
	_options().show_options_panel()


func _sync_all_segmented_options(is_mobile: bool) -> void:
	_options().sync_all_segmented_options(is_mobile)


func _sync_bool_toggle_row(row: HBoxContainer, chk: CheckBox, is_mobile: bool) -> void:
	_options().sync_bool_toggle_row(row, chk, is_mobile)


func _sync_segmented_row(row: HBoxContainer, opt_btn: OptionButton, labels: Array, is_mobile: bool, force_stepper: bool = false) -> void:
	_options().sync_segmented_row(row, opt_btn, labels, is_mobile, force_stepper)


func _refresh_segmented_highlights(seg: HBoxContainer, active_idx: int) -> void:
	_options().refresh_segmented_highlights(seg, active_idx)


func _setup_options_tabs(is_mobile: bool) -> void:
	_options().setup_options_tabs(is_mobile)


func _select_options_tab(tab_key: String) -> void:
	_options().select_options_tab(tab_key)


func _apply_options_profile_styling(is_mobile: bool) -> void:
	_options().apply_options_profile_styling(is_mobile)


func _style_options_row(row: HBoxContainer, lbl_w: int, row_h: int, text_sz: int) -> void:
	_options().style_options_row(row, lbl_w, row_h, text_sz)

func _get_player_name() -> String:
	var save_mgr := get_node_or_null("/root/SaveManager")
	if save_mgr:
		var n: String = save_mgr.get_player_name()
		if not n.is_empty():
			return n
	var net := get_node_or_null("/root/NetworkManager")
	if net and not net.local_player_name.is_empty() and net.local_player_name != "Player":
		return net.local_player_name
	var sys_user := OS.get_environment("USERNAME")
	if sys_user.is_empty():
		sys_user = OS.get_environment("USER")
	return sys_user if not sys_user.is_empty() else "Player"


# --- Auto LAN Discovery Callback ---
func _on_server_found(ip: String, port: int, server_name: String, room_code: String = "") -> void:
	if discovered_servers.has(ip):
		return
	
	discovered_servers[ip] = { "name": server_name, "port": port, "room_code": room_code }
	searching_label.visible = false
	
	var btn := Button.new()
	btn.text = "%s, Join" % server_name
	btn.custom_minimum_size = Vector2(0, 48)
	btn.pressed.connect(func() -> void:
		for child in lobby_list.get_children():
			if child is Button:
				child.disabled = true
		btn.text = "CONNECTING..."
		if searching_label:
			searching_label.visible = true
			searching_label.text = "Connecting to %s..." % server_name
			searching_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.86, 1.0))
		_join_target(ip, port, room_code)
	)
	lobby_list.add_child(btn)


# --- Connection Logic ---
func _join_target(ip: String, port: int, room_code: String = "") -> void:
	var p_name := _get_player_name()
	if searching_label and join_lan_panel.visible:
		searching_label.visible = true
		searching_label.text = "Connecting to %s..." % ip
		searching_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.86, 1.0))
	if room_code_status_label and join_room_code_panel.visible:
		room_code_status_label.text = "Connecting to %s:%d as '%s'..." % [ip, port, p_name]
	
	var net := get_node_or_null("/root/NetworkManager")
	if not net:
		return
	net.is_singleplayer = false
	
	var err: int = OK
	if not room_code.is_empty():
		err = net.join_online_room(room_code, p_name)
		if err != OK:
			err = net.join_game(ip, port, p_name)
	else:
		err = net.join_game(ip, port, p_name)
	
	if err != OK:
		if searching_label and join_lan_panel.visible:
			searching_label.text = "Failed to connect to %s" % ip
			searching_label.add_theme_color_override("font_color", Color(0.95, 0.52, 0.52, 1.0))
		if room_code_status_label and join_room_code_panel.visible:
			room_code_status_label.text = "Failed to connect to %s" % ip
		for child in lobby_list.get_children():
			if child is Button:
				child.disabled = false
				child.text = "%s, Join" % ip


func _refresh_lan_search() -> void:
	discovered_servers.clear()
	for child in lobby_list.get_children():
		child.queue_free()
	searching_label.visible = true
	searching_label.text = "Searching local network..."
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.start_listening()


# --- Button Signal Handlers ---
func _on_campaign_pressed() -> void:
	# Campaign mode is locked (Coming Soon)
	return


func _on_load_game_pressed() -> void:
	var save_mgr := get_node_or_null("/root/SaveManager")
	if save_mgr and save_mgr.has_campaign_save():
		save_mgr.load_campaign_save()
	_start_solo_campaign()


func _on_new_game_pressed() -> void:
	var save_mgr := get_node_or_null("/root/SaveManager")
	var has_save: bool = save_mgr and save_mgr.has_campaign_save()
	if has_save:
		if campaign_actions:
			campaign_actions.visible = false
		if new_game_confirm_box:
			new_game_confirm_box.visible = true
	else:
		_start_solo_campaign()


func _on_confirm_new_game_pressed() -> void:
	var save_mgr := get_node_or_null("/root/SaveManager")
	if save_mgr:
		save_mgr.delete_campaign_save()
	_start_solo_campaign()


func _on_cancel_new_game_pressed() -> void:
	if campaign_actions:
		campaign_actions.visible = true
	if new_game_confirm_box:
		new_game_confirm_box.visible = false


func _on_back_from_campaign_pressed() -> void:
	_show_main_buttons()


func _start_solo_campaign() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.is_singleplayer = true
		var settings := {
			"player_name": _get_player_name(),
			"lobby_name": "Solo Session",
			"game_mode": "story",
			"show_name_tags": false,
			"enemy_hears_voice": true,
			"flashlight_mode": "normal",
			"flashlight_enabled": true,
			"atmosphere": "Midnight",
			"max_players": 1
		}
		net.host_game(8910, settings)
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_multiplayer_pressed() -> void:
	_show_multiplayer_panel()


func _on_host_pressed() -> void:
	_show_host_setup_panel()


func _on_join_pressed() -> void:
	_show_join_methods_panel()


func _on_back_to_multiplayer_pressed() -> void:
	_show_multiplayer_panel()


func _on_back_to_join_methods_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.stop_listening()
	_show_join_methods_panel()


func _on_start_host_session_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net:
		return
	net.is_singleplayer = false

	# Multiplayer Story mode is locked for now; enforce escape mode
	var g_mode := "escape"

	var default_lobby_name := "Convoy Road Trip" if g_mode == "story" else "Escape Squad"
	var final_lobby_name := lobby_name_input.text.strip_edges()
	if final_lobby_name.is_empty():
		final_lobby_name = default_lobby_name

	var settings := {
		"player_name": _get_player_name(),
		"lobby_name": final_lobby_name,
		"game_mode": g_mode,
		"atmosphere": "Midnight",
		"flashlight_mode": "roles",
		"flashlight_enabled": true,
		"enemy_reveal": "triggered",
		"enemy_hears_voice": true,
		"show_name_tags": true,
		"max_players": max_players_option.get_item_id(max_players_option.selected)
	}

	var err: int = net.host_online_room("", settings)
	if err == OK:
		_show_lobby_panel()
	else:
		host_info_label.text = "Error starting server (Port %d busy?)" % net.DEFAULT_PORT


func _on_join_method_online_pressed() -> void:
	_show_join_room_code_panel()


func _on_join_method_lan_pressed() -> void:
	_show_join_lan_panel()


func _on_refresh_lan_pressed() -> void:
	_refresh_lan_search()


func _on_options_pressed() -> void:
	_show_options_panel()


func _on_voice_mode_selected(index: int) -> void:
	_options().on_voice_mode_selected(index)


func _on_crosshair_toggled(button_pressed: bool) -> void:
	_options().on_crosshair_toggled(button_pressed)


func _setup_audio_pro_options() -> void:
	_options().setup_audio_pro_options()


func _on_auto_mic_sens_toggled(pressed: bool) -> void:
	_options().on_auto_mic_sens_toggled(pressed)


func _on_mic_device_selected(index: int) -> void:
	_options().on_mic_device_selected(index)


func _setup_visual_preset_options(scale_preset: String, vhs_preset: String) -> void:
	_options().setup_visual_preset_options(scale_preset, vhs_preset)


func _on_render_scale_selected(index: int) -> void:
	_options().on_render_scale_selected(index)


func _on_vhs_preset_selected(index: int) -> void:
	_options().on_vhs_preset_selected(index)


func _on_touch_size_selected(index: int) -> void:
	_options().on_touch_size_selected(index)


func _update_platform_options_visibility() -> void:
	_options().update_platform_options_visibility()


func _apply_display_mode(mode_idx: int) -> void:
	_options().apply_display_mode(mode_idx)


func _apply_vsync(enabled: bool) -> void:
	_options().apply_vsync(enabled)


func _on_display_mode_selected(index: int) -> void:
	_options().on_display_mode_selected(index)


func _on_vsync_toggled(button_pressed: bool) -> void:
	_options().on_vsync_toggled(button_pressed)


func _setup_options_action_row(is_mobile: bool) -> void:
	_options().setup_options_action_row(is_mobile)


func _mark_options_dirty() -> void:
	_options().mark_options_dirty()


func _update_options_apply_state() -> void:
	_options().update_options_apply_state()


func _on_options_reset_defaults_pressed() -> void:
	_options().on_options_reset_defaults_pressed()


func _on_options_apply_pressed() -> void:
	_options().on_options_apply_pressed()

func _on_paste_code_pressed() -> void:
	var clip_text := DisplayServer.clipboard_get().strip_edges()
	if not clip_text.is_empty():
		room_code_input.text = clip_text
		room_code_status_label.text = "Pasted: %s" % clip_text
		room_code_status_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))


func _on_join_room_code_pressed() -> void:
	var code := room_code_input.text.strip_edges()
	if code.is_empty():
		room_code_status_label.text = "Please enter a Room Code (e.g. 1E0UVS0-1HGE10B) or Host IP."
		room_code_status_label.add_theme_color_override("font_color", Color(0.95, 0.52, 0.52, 1.0))
		return

	var p_name := _get_player_name()
	room_code_status_label.text = "Connecting to '%s' as '%s'..." % [code, p_name]
	room_code_status_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.86, 1.0))

	var net := get_node_or_null("/root/NetworkManager")
	if net:
		var err: int = net.join_online_room(code, p_name)
		if err != OK:
			room_code_status_label.text = "Invalid room code or IP format."
			room_code_status_label.add_theme_color_override("font_color", Color(0.95, 0.52, 0.52, 1.0))


func _on_copy_ip_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var ip_to_copy := "127.0.0.1"
	if net and not net.upnp_external_ip.is_empty() and net.upnp_external_ip != "Online":
		ip_to_copy = net.upnp_external_ip
	elif net:
		ip_to_copy = net._get_best_host_ip()
	DisplayServer.clipboard_set(ip_to_copy)
	copy_ip_button.text = "COPIED!"
	var timer := get_tree().create_timer(1.8)
	timer.timeout.connect(func() -> void:
		if is_instance_valid(copy_ip_button):
			copy_ip_button.text = "COPY IP"
	)


func _on_copy_code_pressed() -> void:
	var code_to_copy := ""
	var net := get_node_or_null("/root/NetworkManager")
	if net and not net.current_room_code.is_empty():
		code_to_copy = net.current_room_code
	elif lobby_code_label and not lobby_code_label.text.is_empty() and lobby_code_label.text != "CONNECTING...":
		code_to_copy = lobby_code_label.text

	if not code_to_copy.is_empty():
		DisplayServer.clipboard_set(code_to_copy)
		copy_code_button.text = "COPIED!"
		var timer := get_tree().create_timer(1.8)
		timer.timeout.connect(func() -> void:
			if is_instance_valid(copy_code_button):
				copy_code_button.text = "COPY"
		)


func _on_room_code_ready(code: String) -> void:
	if lobby_code_label:
		lobby_code_label.text = code
	if copy_code_button:
		copy_code_button.visible = true


func _on_signaling_status_changed(message: String) -> void:
	if join_room_code_panel and join_room_code_panel.visible and room_code_status_label:
		room_code_status_label.text = message
	if join_lan_panel and join_lan_panel.visible and searching_label:
		searching_label.visible = true
		searching_label.text = message
		searching_label.add_theme_color_override("font_color", Color(0.86, 0.86, 0.86, 1.0))


func _on_upnp_completed(success: bool, ext_ip: String, msg: String) -> void:
	if not lobby_online_label:
		return
	if success and not ext_ip.is_empty() and ext_ip != "Online":
		lobby_online_label.text = "Online Public IP: %s (Port 8910 Open)" % ext_ip
		lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
	else:
		lobby_online_label.text = msg
		lobby_online_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.92))


func _on_back_pressed() -> void:
	_show_main_buttons()


func _on_quit_pressed() -> void:
	get_tree().quit()


# --- Match Settings Modal Callbacks ---
func _on_match_settings_button_pressed() -> void:
	_lobby().on_match_settings_button_pressed()


func _on_modal_done_pressed() -> void:
	_lobby().on_modal_done_pressed()


func _on_modal_atmosphere_selected(idx: int) -> void:
	_lobby().on_modal_atmosphere_selected(idx)


func _on_modal_flashlight_selected(idx: int) -> void:
	_lobby().on_modal_flashlight_selected(idx)


func _on_modal_enemy_reveal_selected(idx: int) -> void:
	_lobby().on_modal_enemy_reveal_selected(idx)


func _on_modal_name_tags_toggled(button_pressed: bool) -> void:
	_lobby().on_modal_name_tags_toggled(button_pressed)


func _on_modal_enemy_voice_toggled(button_pressed: bool) -> void:
	_lobby().on_modal_enemy_voice_toggled(button_pressed)


func _setup_survival_modal_toggles() -> void:
	_lobby().setup_survival_modal_toggles()


func _on_modal_days_selected(idx: int) -> void:
	_lobby().on_modal_days_selected(idx)


func _on_modal_revives_selected(idx: int) -> void:
	_lobby().on_modal_revives_selected(idx)


func _style_match_settings_modal(is_mobile: bool) -> void:
	_lobby().style_match_settings_modal(is_mobile)


func _select_modal_tab(tab_key: String) -> void:
	_lobby().select_modal_tab(tab_key)


func _ensure_lobby_stage_3d() -> void:
	_lobby().ensure_lobby_stage_3d()


func _update_lobby_loadout_panel(net: Node, my_id: int, is_host: bool, is_story: bool, raw_f_mode: String, taken_story_chars: Dictionary, is_mobile: bool) -> void:
	_lobby().update_lobby_loadout_panel(net, my_id, is_host, is_story, raw_f_mode, taken_story_chars, is_mobile)


func _get_role_display_name(role_key: String) -> String:
	return _lobby().get_role_display_name(role_key)


func _get_role_desc(role_key: String) -> String:
	return _lobby().get_role_desc(role_key)


func _update_lobby_ui() -> void:
	_lobby().update_lobby_ui()


func _style_lobby_primary_buttons(is_ready_state: bool, can_start: bool) -> void:
	_lobby().style_lobby_primary_buttons(is_ready_state, can_start)


func _on_ready_button_pressed() -> void:
	_lobby().on_ready_button_pressed()


func _on_start_game_pressed() -> void:
	_lobby().on_start_game_pressed()


func _on_leave_lobby_pressed() -> void:
	_lobby().on_leave_lobby_pressed()

# --- Network Callbacks ---
func _on_connection_succeeded() -> void:
	_show_lobby_panel()


func _on_connection_failed() -> void:
	if searching_label and join_lan_panel.visible:
		searching_label.visible = true
		searching_label.text = "Connection timed out. Check that host is active."
		searching_label.add_theme_color_override("font_color", Color(0.95, 0.52, 0.52, 1.0))
		for child in lobby_list.get_children():
			if child is Button:
				child.disabled = false
				child.text = "Retry Join"
	if room_code_status_label and join_room_code_panel.visible:
		room_code_status_label.text = "Connection timed out.\nEnsure Host is running and both devices are connected."
		room_code_status_label.add_theme_color_override("font_color", Color(0.95, 0.52, 0.52, 1.0))


func _on_server_disconnected() -> void:
	_show_main_buttons()
	var net := get_node_or_null("/root/NetworkManager")
	var msg := "Host closed the lobby or game ended."
	if net and net.get("last_disconnect_reason") != null and not str(net.last_disconnect_reason).is_empty():
		msg = str(net.last_disconnect_reason)
		net.last_disconnect_reason = ""
	if room_code_status_label:
		room_code_status_label.text = msg
	if main_subtitle:
		main_subtitle.text = msg.to_upper()


# --- Microphone Calibration Fullscreen Slide ---

func _open_mic_calibration_screen(is_startup: bool = false) -> void:
	_mic_calib().open_mic_calibration_screen(is_startup)


func _close_mic_calibration_screen() -> void:
	_mic_calib().close_mic_calibration_screen()


func _setup_calib_microphone() -> void:
	_mic_calib().setup_calib_microphone()


func _on_calib_level_updated(db: float, rms: float, speech_prob: float, is_transmitting: bool) -> void:
	_mic_calib().on_calib_level_updated(db, rms, speech_prob, is_transmitting)

func _process(delta: float) -> void:
	_vhs_chrome_timer += delta
	if _vhs_rec_label and is_instance_valid(_vhs_rec_label):
		_vhs_rec_label.modulate.a = 1.0 if fmod(_vhs_chrome_timer, 1.3) < 0.78 else 0.18
	if _vhs_time_label and is_instance_valid(_vhs_time_label):
		var total_s := int(_vhs_chrome_timer)
		if total_s != _last_vhs_sec:
			_last_vhs_sec = total_s
			var hrs := total_s / 3600
			var mins := (total_s % 3600) / 60
			var secs := total_s % 60
			_vhs_time_label.text = "SP  %02d:%02d:%02d" % [hrs, mins, secs]
	if mic_calib_screen and mic_calib_screen.visible:
		_process_mic_calibration(delta)
	if _customize_ctrl != null:
		_customize_ctrl.process_preview(delta)


func _exit_tree() -> void:
	if calib_voip_transmitter and is_instance_valid(calib_voip_transmitter):
		calib_voip_transmitter.stop_capture()
	if _customize_ctrl != null:
		_customize_ctrl.cleanup()
		_customize_ctrl = null
	if _lobby_ctrl != null:
		_lobby_ctrl.cleanup()
		_lobby_ctrl = null
	if _options_ctrl != null:
		_options_ctrl.cleanup()
		_options_ctrl = null
	if _mic_calib_ctrl != null:
		_mic_calib_ctrl.cleanup()
		_mic_calib_ctrl = null
	if _updater_ctrl != null:
		_updater_ctrl.cleanup()
		_updater_ctrl = null


func _linear_to_db(lin: float) -> float:
	return _mic_calib().linear_to_db(lin)


func _process_mic_calibration(delta: float) -> void:
	_mic_calib().process_mic_calibration(delta)


func _update_threshold_label(val: float) -> void:
	_mic_calib().update_threshold_label(val)


func _update_sensitivity_label(val: float) -> void:
	_mic_calib().update_sensitivity_label(val)


func _on_calibrate_mic_button_pressed() -> void:
	_mic_calib().on_calibrate_mic_button_pressed()


func _on_manual_adjust_button_pressed() -> void:
	_mic_calib().on_manual_adjust_button_pressed()


func _on_calib_threshold_changed(val: float) -> void:
	_mic_calib().on_calib_threshold_changed(val)


func _on_calib_sensitivity_changed(val: float) -> void:
	_mic_calib().on_calib_sensitivity_changed(val)


func _on_auto_calib_button_pressed() -> void:
	_mic_calib().on_auto_calib_button_pressed()


func _on_save_calib_button_pressed() -> void:
	_mic_calib().on_save_calib_button_pressed()


# --- Auto-Update & Version Checking System ---
func _check_for_updates(manual: bool = false) -> void:
	_updater().check_for_updates(manual)


func _on_update_checker_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	_updater().on_update_checker_request_completed(result, response_code, headers, body)


func _is_remote_version_newer(remote_tag: String, local_tag: String) -> bool:
	return _updater().is_remote_version_newer(remote_tag, local_tag)


func _open_update_modal(version_tag: String, download_url: String) -> void:
	_updater().open_update_modal(version_tag, download_url)


func _close_update_modal() -> void:
	_updater().close_update_modal()


func _on_update_later_pressed() -> void:
	_updater().on_update_later_pressed()


func _on_update_download_pressed() -> void:
	_updater().on_update_download_pressed()


func _on_check_updates_button_pressed() -> void:
	_updater().on_check_updates_button_pressed()


# --- Plug-and-Play Custom Survivor Screen ---
func _setup_customize_buttons() -> void:
	_customize().setup_customize_buttons()


func _open_customize_modal() -> void:
	_customize().open_customize_modal()


func _open_customize_slots_hub() -> void:
	_customize().open_customize_slots_hub()


func _dismiss_delete_avatar_confirm_popup() -> void:
	_customize().dismiss_delete_avatar_confirm_popup()


func _show_delete_avatar_confirm_popup(slot_idx: int, slot_name: String) -> void:
	_customize().show_delete_avatar_confirm_popup(slot_idx, slot_name)


func _apply_silhouette_material(node: Node, mat: Material) -> void:
	_customize().apply_silhouette_material(node, mat)


func _rebuild_customize_modal() -> void:
	_customize().rebuild_customize_modal()


func _find_color_index(hex_str: String, palette: Array) -> int:
	return _customize().find_color_index(hex_str, palette)


func _add_cust_stepper_row(parent: VBoxContainer, label_txt: String, options: Array, init_idx: int, lbl_w: int, row_h: int, text_sz: int, on_change: Callable) -> HBoxContainer:
	return _customize().add_cust_stepper_row(parent, label_txt, options, init_idx, lbl_w, row_h, text_sz, on_change)


func _add_cust_color_row(parent: VBoxContainer, label_txt: String, key: String, names: Array, hexes: Array, init_idx: int, lbl_w: int, row_h: int, text_sz: int, tab_rows: Array[Control]) -> HBoxContainer:
	return _customize().add_cust_color_row(parent, label_txt, key, names, hexes, init_idx, lbl_w, row_h, text_sz, tab_rows)


func _select_customize_tab(tab_key: String) -> void:
	_customize().select_customize_tab(tab_key)


func _refresh_customize_preview() -> void:
	_customize().refresh_customize_preview()


func _set_cust_preview_light_mode(mode: String) -> void:
	_customize().set_cust_preview_light_mode(mode)


func _tick_customize_preview_cosmetics(delta: float) -> void:
	_customize().tick_customize_preview_cosmetics(delta)


func _on_customize_randomize_pressed() -> void:
	_customize().on_customize_randomize_pressed()


func _save_and_close_customize_modal() -> void:
	_customize().save_and_close_customize_modal()
