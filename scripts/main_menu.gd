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
var _options_tab_bar: HBoxContainer = null
var _options_tab_buttons: Dictionary = {}
var _active_options_tab: String = "GENERAL"
var _options_action_row: HBoxContainer = null
var _options_reset_btn: Button = null
var _options_apply_btn: Button = null
var _options_dirty: bool = false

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
var _modal_tab_bar: HBoxContainer = null
const LOBBY_STAGE_3D_SCRIPT := preload("res://scripts/lobby_stage_3d.gd")

var _modal_tab_buttons: Dictionary = {}
var _active_modal_tab: String = "WORLD"
var _lobby_loadout_panel: PanelContainer = null
var _lobby_stage_container: SubViewportContainer = null
var _lobby_stage_3d: Node3D = null
var _modal_is_story: bool = false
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

const CURRENT_GAME_VERSION: String = "v0.2.2-pre-alpha"
const GITHUB_RELEASES_URL: String = "https://api.github.com/repos/syzhn321-svg/family-game/releases?per_page=1"

# Update Checker Nodes
@onready var update_modal: Control = get_node_or_null("UpdateModal")
@onready var update_modal_version: Label = get_node_or_null("UpdateModal/ModalCenter/ModalCard/ModalVBox/TitleBox/ModalVersionLabel")
@onready var update_modal_desc: Label = get_node_or_null("UpdateModal/ModalCenter/ModalCard/ModalVBox/ModalDesc")
@onready var update_checker: HTTPRequest = get_node_or_null("UpdateChecker")
@onready var check_updates_button: Button = get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/UpdateBox/CheckUpdatesButton") if get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/OptionsScroll/OptionsVBox/UpdateBox/CheckUpdatesButton") != null else get_node_or_null("CenterContainer/VBoxContainer/OptionsPanel/UpdateBox/CheckUpdatesButton")

var is_manual_update_check: bool = false
var pending_update_download_url: String = ""
var pending_update_tag: String = ""

const VOIP_TRANSMITTER_SCRIPT := preload("res://scripts/voip_transmitter.gd")
const RETRO_SKELETON_SCRIPT := preload("res://scripts/retro_skeleton.gd")
var calib_voip_transmitter: VoipTransmitter = null
var auto_mic_sens_check: CheckButton = null
var mic_device_option: OptionButton = null
var calib_last_db: float = -80.0
var calib_last_speech_prob: float = 0.0
var calib_has_audio_signal: bool = false
var is_auto_calibrating: bool = false
var auto_calib_timer: float = 0.0
var auto_calib_samples: Array[float] = []
var is_calib_opened_from_options: bool = false
var style_transmitting: StyleBoxFlat = null
var style_filtered: StyleBoxFlat = null

var discovered_servers: Dictionary = {}
var is_local_ready: bool = false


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


func _on_mobile_back_pressed() -> void:
	if _avatar_delete_confirm_popup and is_instance_valid(_avatar_delete_confirm_popup) and _avatar_delete_confirm_popup.visible:
		_dismiss_delete_avatar_confirm_popup()
		return
	if _customize_modal and is_instance_valid(_customize_modal) and _customize_modal.visible:
		_customize_modal.queue_free()
		_customize_modal = null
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
	
	if is_mobile:
		# --- Mobile Presentation: Ergonomic Split Thumb Layout ---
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

	if not pending_update_tag.is_empty():
		_open_update_modal(pending_update_tag, pending_update_download_url)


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
	_hide_all_panels()
	_update_subpanel_layout()
	_set_player_name_visible(false)
	var is_mobile := _is_mobile_platform()
	var vp := get_viewport()
	if vp and not vp.size_changed.is_connected(_on_lobby_viewport_resized):
		vp.size_changed.connect(_on_lobby_viewport_resized)
	if is_mobile:
		if mobile_header:
			mobile_header.visible = false
		if mobile_back_button:
			mobile_back_button.visible = false
	_apply_lobby_profile_layout(is_mobile)
	_ensure_lobby_stage_3d()
	if _lobby_stage_container:
		_lobby_stage_container.visible = true
	if _lobby_stage_3d and is_instance_valid(_lobby_stage_3d):
		if _lobby_stage_3d.has_method("set_mobile_framing"):
			_lobby_stage_3d.set_mobile_framing(is_mobile)
		_lobby_stage_3d.set_process(true)
	lobby_panel.visible = true
	var is_host := multiplayer.is_server()
	is_local_ready = is_host
	_update_lobby_ui()


func _on_lobby_viewport_resized() -> void:
	if lobby_panel and lobby_panel.visible:
		_apply_lobby_profile_layout(_is_mobile_platform())


func _apply_lobby_profile_layout(is_mobile: bool) -> void:
	if not lobby_panel:
		return
	var cols := lobby_panel.get_node_or_null("MobileLobbyColumns") as HBoxContainer
	var desk_scroll := lobby_panel.get_node_or_null("DesktopLobbyScroll") as ScrollContainer
	var desk_vbox := desk_scroll.get_node_or_null("DesktopLobbyVBox") as VBoxContainer if desk_scroll else null

	var lobby_header := _find_lobby_child("LobbyHeader", cols, desk_vbox)
	var roster_card := _find_lobby_child("RosterCard", cols, desk_vbox)
	if roster_card:
		roster_card.visible = false
	if role_brief_card:
		role_brief_card.visible = false
	var lobby_buttons := _find_lobby_child("LobbyButtonsBox", cols, desk_vbox)

	if cols:
		cols.visible = false
	if desk_scroll == null:
		desk_scroll = ScrollContainer.new()
		desk_scroll.name = "DesktopLobbyScroll"
		desk_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		desk_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		desk_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lobby_panel.add_child(desk_scroll)

		desk_vbox = VBoxContainer.new()
		desk_vbox.name = "DesktopLobbyVBox"
		desk_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desk_vbox.add_theme_constant_override("separation", 4)
		desk_scroll.add_child(desk_vbox)

	var vp_sz := get_viewport_rect().size
	var target_w := minf(1000.0, maxf(760.0, vp_sz.x - 120.0)) if is_mobile else minf(880.0, maxf(760.0, vp_sz.x - 48.0))
	var target_h := maxf(664.0, vp_sz.y - 56.0) if is_mobile else maxf(640.0, vp_sz.y - 60.0)
	if vbox_container:
		vbox_container.custom_minimum_size = Vector2(target_w, target_h)
	lobby_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desk_scroll.custom_minimum_size = Vector2(target_w - 20.0, 0)
	desk_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desk_scroll.size_flags_vertical = Control.SIZE_FILL
	desk_scroll.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top_bar := lobby_panel.get_node_or_null("LobbyTopBar") as HBoxContainer
	if top_bar == null:
		top_bar = HBoxContainer.new()
		top_bar.name = "LobbyTopBar"
		top_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		lobby_panel.add_child(top_bar)
	top_bar.add_theme_constant_override("separation", 14 if is_mobile else 12)
	lobby_panel.move_child(top_bar, 0)
	lobby_panel.move_child(desk_scroll, 1)

	if lobby_header:
		if lobby_header.get_parent() != top_bar:
			lobby_header.reparent(top_bar, false)
		lobby_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lobby_header.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top_bar.move_child(lobby_header, 0)

	if room_code_card:
		if room_code_card.get_parent() != top_bar:
			room_code_card.reparent(top_bar, false)
		room_code_card.size_flags_horizontal = Control.SIZE_SHRINK_END
		room_code_card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		room_code_card.custom_minimum_size = Vector2(0, 48 if is_mobile else 38)
		var rc_sb := _make_horror_box(Color(0.03, 0.03, 0.03, 0.94), Color(1.0, 1.0, 1.0, 0.30), 1, 10, 4)
		room_code_card.add_theme_stylebox_override("panel", rc_sb)

	if lobby_ip_row:
		if lobby_ip_row.get_parent() != top_bar:
			lobby_ip_row.reparent(top_bar, false)
		lobby_ip_row.size_flags_horizontal = Control.SIZE_SHRINK_END
		lobby_ip_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lobby_ip_row.add_theme_constant_override("separation", 10)

	for node in [lobby_online_label, roster_card, role_brief_card]:
		if node and node.get_parent() != desk_vbox:
			node.reparent(desk_vbox, false)
	desk_scroll.visible = lobby_online_label != null and lobby_online_label.visible

	# Expanding open middle window so the 4-slot 3D Front Porch stays completely unobstructed
	var spacer := lobby_panel.get_node_or_null("LobbyStageSpacer") as Control
	if spacer == null:
		spacer = Control.new()
		spacer.name = "LobbyStageSpacer"
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lobby_panel.add_child(spacer)
	spacer.custom_minimum_size = Vector2(0, 160 if is_mobile else 290)
	lobby_panel.move_child(spacer, mini(2, lobby_panel.get_child_count() - 1))

	if lobby_status_label:
		if lobby_status_label.get_parent() != lobby_panel:
			lobby_status_label.reparent(lobby_panel, false)
		lobby_panel.move_child(lobby_status_label, lobby_panel.get_child_count() - 1)

	if _lobby_loadout_panel and is_instance_valid(_lobby_loadout_panel):
		if _lobby_loadout_panel.get_parent() != lobby_panel:
			_lobby_loadout_panel.reparent(lobby_panel, false)
		lobby_panel.move_child(_lobby_loadout_panel, lobby_panel.get_child_count() - 1)

	if lobby_buttons:
		if lobby_buttons.get_parent() != lobby_panel:
			lobby_buttons.reparent(lobby_panel, false)
		lobby_panel.move_child(lobby_buttons, lobby_panel.get_child_count() - 1)
		_arrange_lobby_action_row(lobby_buttons, is_mobile)


func _arrange_lobby_action_row(lobby_buttons: Control, is_mobile: bool) -> void:
	if lobby_buttons is BoxContainer:
		lobby_buttons.add_theme_constant_override("separation", 8 if is_mobile else 6)
	var cust_btn := lobby_buttons.find_child("LobbyCustomizeButton", true, false) as Button
	if cust_btn == null and lobby_panel:
		cust_btn = lobby_panel.find_child("LobbyCustomizeButton", true, false) as Button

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

		for btn in [start_game_button, ready_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != primary_row:
					btn.reparent(primary_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 92)
				btn.add_theme_font_size_override("font_size", 26)

		for btn in [cust_btn, match_settings_button, leave_lobby_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != secondary_row:
					btn.reparent(secondary_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 80)
				btn.add_theme_font_size_override("font_size", 22)

		if cust_btn:
			cust_btn.text = "CUSTOMIZE"
		if match_settings_button:
			match_settings_button.text = "SETTINGS"
		if leave_lobby_button:
			leave_lobby_button.text = "LEAVE LOBBY"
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

		for btn in [start_game_button, ready_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != action_row:
					btn.reparent(action_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 40)
				btn.add_theme_font_size_override("font_size", 13)

		for btn in [cust_btn, match_settings_button, leave_lobby_button]:
			if btn and is_instance_valid(btn):
				if btn.get_parent() != action_row:
					btn.reparent(action_row, false)
				btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				btn.custom_minimum_size = Vector2(0, 36)
				btn.add_theme_font_size_override("font_size", 12)

		if start_game_button and start_game_button.get_parent() == action_row:
			action_row.move_child(start_game_button, 0)
		if cust_btn:
			cust_btn.text = "CUSTOMIZE SURVIVOR"
		if match_settings_button:
			match_settings_button.text = "MATCH SETTINGS"
		if leave_lobby_button:
			leave_lobby_button.text = "LEAVE LOBBY"


func _find_lobby_child(node_name: String, cols: HBoxContainer, desk_vbox: VBoxContainer) -> Control:
	var n := lobby_panel.get_node_or_null(node_name) as Control
	if n:
		return n
	n = lobby_panel.get_node_or_null("LobbyTopBar/" + node_name) as Control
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


func _show_options_panel() -> void:
	_hide_all_panels()
	_update_subpanel_layout()
	if main_subtitle:
		main_subtitle.text = "CO-OP ESCAPE"
	_update_platform_options_visibility()
	if options_player_name_input:
		options_player_name_input.text = _get_player_name()
	var is_mobile := _is_mobile_platform()
	if is_mobile and vbox_container:
		vbox_container.custom_minimum_size = Vector2(1020, 0)
	_setup_options_tabs(is_mobile)
	_apply_options_profile_styling(is_mobile)
	_sync_all_segmented_options(is_mobile)
	_select_options_tab(_active_options_tab)
	_setup_options_action_row(is_mobile)
	_options_dirty = false
	_update_options_apply_state()
	options_panel.visible = true


func _sync_all_segmented_options(is_mobile: bool) -> void:
	var voice_labels := ["Auto-Detect", "Always On"] if is_mobile else ["Auto-Detect", "Always On", "Push-to-Talk [V]"]
	if voice_mode_option and voice_mode_option.get_parent() is HBoxContainer:
		_sync_segmented_row(voice_mode_option.get_parent() as HBoxContainer, voice_mode_option, voice_labels, is_mobile)
	if render_scale_option and render_scale_option.get_parent() is HBoxContainer:
		var scale_labels := ["Native", "High", "Normal", "Low"] if is_mobile else ["Native (100%)", "High (55%)", "Normal (35%)", "Low (22%)"]
		_sync_segmented_row(render_scale_option.get_parent() as HBoxContainer, render_scale_option, scale_labels, is_mobile)
	if vhs_preset_option and vhs_preset_option.get_parent() is HBoxContainer:
		_sync_segmented_row(vhs_preset_option.get_parent() as HBoxContainer, vhs_preset_option, ["Off", "Light", "Normal", "Heavy"], is_mobile)
	if display_mode_option and display_mode_option.get_parent() is HBoxContainer and not is_mobile:
		_sync_segmented_row(display_mode_option.get_parent() as HBoxContainer, display_mode_option, ["Windowed", "Fullscreen", "Exclusive"], false)
	if touch_size_option and touch_size_option.get_parent() is HBoxContainer and is_mobile:
		_sync_segmented_row(touch_size_option.get_parent() as HBoxContainer, touch_size_option, ["Small", "Normal", "Large"], true)
	if crosshair_check and crosshair_check.get_parent() is HBoxContainer:
		_sync_bool_toggle_row(crosshair_check.get_parent() as HBoxContainer, crosshair_check, is_mobile)
	if vsync_check and vsync_check.get_parent() is HBoxContainer and not is_mobile:
		_sync_bool_toggle_row(vsync_check.get_parent() as HBoxContainer, vsync_check, false)


func _sync_bool_toggle_row(row: HBoxContainer, chk: CheckBox, is_mobile: bool) -> void:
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
			_refresh_segmented_highlights(grp, 0)
		)
		grp.add_child(enable_btn)

		var disable_btn := Button.new()
		disable_btn.text = "Disabled"
		disable_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		disable_btn.focus_mode = Control.FOCUS_NONE
		disable_btn.pressed.connect(func() -> void:
			chk.button_pressed = false
			_refresh_segmented_highlights(grp, 1)
		)
		grp.add_child(disable_btn)

	grp.add_theme_constant_override("separation", 10 if is_mobile else 6)
	var btn_h := 54 if is_mobile else 36
	var font_sz := 18 if is_mobile else 13
	for c in grp.get_children():
		var b := c as Button
		if b:
			b.custom_minimum_size = Vector2(0, btn_h)
			b.add_theme_font_size_override("font_size", font_sz)
	grp.visible = true
	_refresh_segmented_highlights(grp, 0 if chk.button_pressed else 1)


func _sync_segmented_row(row: HBoxContainer, opt_btn: OptionButton, labels: Array, is_mobile: bool, force_stepper: bool = false) -> void:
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

			var btn_sb := StyleBoxFlat.new()
			btn_sb.bg_color = Color(0.04, 0.04, 0.04, 0.92)
			btn_sb.border_color = Color(0.88, 0.88, 0.88, 0.56)
			btn_sb.set_border_width_all(1)
			btn_sb.set_corner_radius_all(0)

			var btn_hover := btn_sb.duplicate() as StyleBoxFlat
			btn_hover.bg_color = Color(0.16, 0.16, 0.16, 0.96)
			btn_hover.border_color = Color(1.0, 1.0, 1.0, 0.95)

			var btn_pressed := btn_sb.duplicate() as StyleBoxFlat
			btn_pressed.bg_color = Color(0.94, 0.94, 0.94, 0.98)
			btn_pressed.border_color = Color(1.0, 1.0, 1.0, 1.0)

			var prev_btn := Button.new()
			prev_btn.name = "PrevButton"
			prev_btn.text = "◀"
			prev_btn.custom_minimum_size = Vector2(38, 36)
			prev_btn.focus_mode = Control.FOCUS_NONE
			prev_btn.add_theme_font_size_override("font_size", 12)
			prev_btn.add_theme_stylebox_override("normal", btn_sb)
			prev_btn.add_theme_stylebox_override("hover", btn_hover)
			prev_btn.add_theme_stylebox_override("pressed", btn_pressed)
			prev_btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			prev_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))
			stepper.add_child(prev_btn)

			var val_panel := PanelContainer.new()
			val_panel.name = "ValuePanel"
			val_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val_panel.custom_minimum_size = Vector2(0, 36)
			val_panel.add_theme_stylebox_override("panel", btn_sb)
			stepper.add_child(val_panel)

			var val_lbl := Label.new()
			val_lbl.name = "ValueLabel"
			val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			val_lbl.add_theme_font_size_override("font_size", 13)
			val_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
			val_panel.add_child(val_lbl)

			var next_btn := Button.new()
			next_btn.name = "NextButton"
			next_btn.text = "▶"
			next_btn.custom_minimum_size = Vector2(38, 36)
			next_btn.focus_mode = Control.FOCUS_NONE
			next_btn.add_theme_font_size_override("font_size", 12)
			next_btn.add_theme_stylebox_override("normal", btn_sb)
			next_btn.add_theme_stylebox_override("hover", btn_hover)
			next_btn.add_theme_stylebox_override("pressed", btn_pressed)
			next_btn.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			next_btn.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))
			stepper.add_child(next_btn)

			var step_count := labels.size()
			prev_btn.pressed.connect(func() -> void:
				var cur := maxi(0, opt_btn.selected)
				var nxt := posmod(cur - 1, step_count)
				opt_btn.select(nxt)
				opt_btn.item_selected.emit(nxt)
				val_lbl.text = str(labels[nxt])
			)
			next_btn.pressed.connect(func() -> void:
				var cur := maxi(0, opt_btn.selected)
				var nxt := posmod(cur + 1, step_count)
				opt_btn.select(nxt)
				opt_btn.item_selected.emit(nxt)
				val_lbl.text = str(labels[nxt])
			)

		stepper.visible = true
		var btn_sz := Vector2(54, 54) if is_mobile else Vector2(38, 36)
		var arrow_fs := 18 if is_mobile else 12
		var val_fs := 18 if is_mobile else 13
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
			var sel_i := clampi(opt_btn.selected, 0, labels.size() - 1)
			cur_lbl.text = str(labels[sel_i])
		return

	if stepper:
		stepper.visible = false

	var rebuild := (seg == null) or (seg.get_child_count() != labels.size())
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
			var chosen_idx := idx
			pill.pressed.connect(func() -> void:
				opt_btn.select(chosen_idx)
				opt_btn.item_selected.emit(chosen_idx)
				_refresh_segmented_highlights(seg, chosen_idx)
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
	_refresh_segmented_highlights(seg, opt_btn.selected)


func _refresh_segmented_highlights(seg: HBoxContainer, active_idx: int) -> void:
	if not seg:
		return
	for i in range(seg.get_child_count()):
		var pill := seg.get_child(i) as Button
		if not pill:
			continue
		var is_sel := (i == active_idx)
		_style_bw_inverted_button(pill, is_sel, 10, 6)


func _setup_options_tabs(is_mobile: bool) -> void:
	if not options_panel:
		return
	if _options_tab_bar == null or not is_instance_valid(_options_tab_bar):
		_options_tab_bar = HBoxContainer.new()
		_options_tab_bar.name = "OptionsTabBar"
		_options_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		_options_tab_bar.add_theme_constant_override("separation", 10)
		options_panel.add_child(_options_tab_bar)
		var title_node := options_panel.get_node_or_null("OptionsTitle")
		var insert_idx := title_node.get_index() + 1 if title_node else 0
		options_panel.move_child(_options_tab_bar, insert_idx)

		for tab_key in ["GENERAL", "AUDIO", "VISUALS", "CONTROLS"]:
			var btn := Button.new()
			btn.text = tab_key
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.focus_mode = Control.FOCUS_NONE
			btn.pressed.connect(func() -> void: _select_options_tab(tab_key))
			_options_tab_bar.add_child(btn)
			_options_tab_buttons[tab_key] = btn

	if _options_tab_buttons.has("CONTROLS"):
		var ctrl_btn: Button = _options_tab_buttons["CONTROLS"]
		ctrl_btn.visible = is_mobile
		if not is_mobile and _active_options_tab == "CONTROLS":
			_active_options_tab = "GENERAL"


func _select_options_tab(tab_key: String) -> void:
	_active_options_tab = tab_key
	var is_mobile := _is_mobile_platform()
	var opts_vbox := options_panel.get_node_or_null("OptionsScroll/OptionsVBox")
	if not opts_vbox:
		return

	var tab_groups := {
		"GENERAL": ["IdentityLabel", "IdentityBox", "GameplayLabel", "CrosshairBox", "InfoLabel", "UpdateBox"],
		"AUDIO": ["AudioLabel", "VoiceBox", "AutoMicSensBox", "MicDeviceBox", "MicBox"],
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
		_style_bw_inverted_button(btn, is_sel, 12, 6)


func _apply_options_profile_styling(is_mobile: bool) -> void:
	if not options_panel:
		return
	var title_lbl := options_panel.get_node_or_null("OptionsTitle") as Label
	if title_lbl:
		title_lbl.add_theme_font_size_override("font_size", 30 if is_mobile else 20)
	var scroll := options_panel.get_node_or_null("OptionsScroll") as ScrollContainer
	if scroll:
		scroll.custom_minimum_size = Vector2(0, 340 if is_mobile else 330)
	var opts_vbox := options_panel.get_node_or_null("OptionsScroll/OptionsVBox") as VBoxContainer
	if opts_vbox:
		opts_vbox.add_theme_constant_override("separation", 18 if is_mobile else 12)
	if _options_tab_bar:
		_options_tab_bar.add_theme_constant_override("separation", 14 if is_mobile else 8)
		for k in _options_tab_buttons.keys():
			var btn: Button = _options_tab_buttons[k]
			if btn:
				btn.custom_minimum_size = Vector2(0, 52 if is_mobile else 38)
				btn.add_theme_font_size_override("font_size", 18 if is_mobile else 13)

	var back_btn := options_panel.get_node_or_null("BackFromOptionsButton") as Button
	if back_btn:
		back_btn.visible = not is_mobile
		back_btn.custom_minimum_size = Vector2(0, 52 if is_mobile else 42)
		back_btn.add_theme_font_size_override("font_size", 18 if is_mobile else 14)

	if not opts_vbox:
		return
	var is_mobile_w := is_mobile
	if vbox_container and not is_mobile_w:
		vbox_container.custom_minimum_size = Vector2(620, 0)
	var row_h := 54 if is_mobile else 36
	var lbl_w := 220 if is_mobile else 125
	var header_sz := 14 if is_mobile else 11
	var text_sz := 19 if is_mobile else 13

	for child in opts_vbox.get_children():
		if child is Label:
			child.add_theme_font_size_override("font_size", header_sz)
		elif child is HBoxContainer:
			_style_options_row(child, lbl_w, row_h, text_sz)
		elif child is VBoxContainer:
			for sub in child.get_children():
				if sub is Label:
					sub.add_theme_font_size_override("font_size", header_sz)
				elif sub is HBoxContainer:
					_style_options_row(sub, lbl_w, row_h, text_sz)


func _style_options_row(row: HBoxContainer, lbl_w: int, row_h: int, text_sz: int) -> void:
	row.add_theme_constant_override("separation", 16 if text_sz >= 18 else 10)
	var ctrl_sb := StyleBoxFlat.new()
	ctrl_sb.bg_color = Color(0.04, 0.04, 0.04, 0.92)
	ctrl_sb.border_color = Color(0.88, 0.88, 0.88, 0.56)
	ctrl_sb.set_border_width_all(1)
	ctrl_sb.set_corner_radius_all(0)
	ctrl_sb.set_content_margin_all(8)

	var hover_sb := ctrl_sb.duplicate() as StyleBoxFlat
	hover_sb.bg_color = Color(0.15, 0.15, 0.15, 0.96)
	hover_sb.border_color = Color(1.0, 1.0, 1.0, 0.95)

	var pressed_sb := ctrl_sb.duplicate() as StyleBoxFlat
	pressed_sb.bg_color = Color(0.94, 0.94, 0.94, 0.98)
	pressed_sb.border_color = Color(1.0, 1.0, 1.0, 1.0)

	for ctrl in row.get_children():
		if ctrl is Label:
			ctrl.custom_minimum_size.x = lbl_w
			ctrl.add_theme_font_size_override("font_size", text_sz)
		elif ctrl is OptionButton:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
			var pop: PopupMenu = ctrl.get_popup() as PopupMenu
			if pop:
				pop.add_theme_font_size_override("font_size", text_sz)
		elif ctrl is LineEdit:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
			ctrl.add_theme_stylebox_override("normal", ctrl_sb)
			ctrl.add_theme_stylebox_override("focus", hover_sb)
		elif ctrl is CheckBox:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
		elif ctrl is Button:
			ctrl.custom_minimum_size.y = row_h
			ctrl.add_theme_font_size_override("font_size", text_sz)
			ctrl.add_theme_stylebox_override("normal", ctrl_sb)
			ctrl.add_theme_stylebox_override("hover", hover_sb)
			ctrl.add_theme_stylebox_override("pressed", pressed_sb)
			ctrl.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94, 1.0))
			ctrl.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
			ctrl.add_theme_color_override("font_pressed_color", Color(0.04, 0.04, 0.04, 1.0))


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
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		var mode_str := "open_mic"
		if index == 1:
			mode_str = "always_on"
		elif index == 2:
			mode_str = "ptt"
		net.local_settings["voice_mode"] = mode_str
		net.save_local_settings()
	_mark_options_dirty()


func _on_crosshair_toggled(button_pressed: bool) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["crosshair_enabled"] = button_pressed
		net.save_local_settings()
	_mark_options_dirty()


func _setup_audio_pro_options() -> void:
	if not voice_mode_option:
		return
	var v_box := voice_mode_option.get_parent()
	if not v_box:
		return
	var opts_vbox := v_box.get_parent()
	if not opts_vbox:
		return

	var net := get_node_or_null("/root/NetworkManager")
	var is_mobile := _is_mobile_platform()

	if auto_mic_sens_check == null or not is_instance_valid(auto_mic_sens_check):
		var auto_box := HBoxContainer.new()
		auto_box.name = "AutoMicSensBox"
		auto_box.add_theme_constant_override("separation", 10)

		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(140, 0)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.text = "Auto Sensitivity:"
		auto_box.add_child(lbl)

		auto_mic_sens_check = CheckButton.new()
		auto_mic_sens_check.name = "AutoMicSensCheck"
		auto_mic_sens_check.text = "Auto Input Sensitivity"
		auto_mic_sens_check.button_pressed = bool(net.local_settings.get("mic_auto_sensitivity", true)) if net else true
		auto_mic_sens_check.toggled.connect(_on_auto_mic_sens_toggled)
		auto_box.add_child(auto_mic_sens_check)

		opts_vbox.add_child(auto_box)
		opts_vbox.move_child(auto_box, v_box.get_index() + 1)

	if mic_device_option == null or not is_instance_valid(mic_device_option):
		var dev_box := HBoxContainer.new()
		dev_box.name = "MicDeviceBox"
		dev_box.add_theme_constant_override("separation", 10)
		dev_box.visible = not is_mobile

		var lbl_d := Label.new()
		lbl_d.custom_minimum_size = Vector2(140, 0)
		lbl_d.add_theme_font_size_override("font_size", 13)
		lbl_d.text = "Input Device:"
		dev_box.add_child(lbl_d)

		mic_device_option = OptionButton.new()
		mic_device_option.name = "MicDeviceOption"
		mic_device_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var saved_dev := str(net.local_settings.get("mic_input_device", "Default")) if net else "Default"
		var devices: PackedStringArray = AudioServer.get_input_device_list()
		if devices.is_empty():
			mic_device_option.add_item("Default", 0)
			mic_device_option.select(0)
		else:
			var sel_idx := 0
			for i in range(devices.size()):
				var d_name := str(devices[i])
				mic_device_option.add_item(d_name, i)
				if d_name == saved_dev:
					sel_idx = i
			mic_device_option.select(sel_idx)
		mic_device_option.item_selected.connect(_on_mic_device_selected)
		dev_box.add_child(mic_device_option)

		opts_vbox.add_child(dev_box)
		opts_vbox.move_child(dev_box, v_box.get_index() + 2)


func _on_auto_mic_sens_toggled(pressed: bool) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["mic_auto_sensitivity"] = pressed
		net.save_local_settings()
	if is_instance_valid(calib_voip_transmitter):
		var thresh_db: float = calib_threshold_slider.value if calib_threshold_slider else -36.0
		var sens: float = calib_sens_slider.value if calib_sens_slider else 1.0
		calib_voip_transmitter.configure_mic_settings(thresh_db, sens, pressed)
	_mark_options_dirty()


func _on_mic_device_selected(index: int) -> void:
	if not mic_device_option:
		return
	var dev_name := mic_device_option.get_item_text(index)
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["mic_input_device"] = dev_name
		net.save_local_settings()
		if net.has_method("apply_audio_input_device"):
			net.apply_audio_input_device()
	if is_instance_valid(calib_voip_transmitter):
		calib_voip_transmitter.switch_input_device(dev_name)
	_mark_options_dirty()


func _setup_visual_preset_options(scale_preset: String, vhs_preset: String) -> void:
	if not crosshair_check:
		return
	var ch_box := crosshair_check.get_parent()
	if not ch_box:
		return
	var opts_vbox := ch_box.get_parent()
	if not opts_vbox:
		return

	if render_scale_option == null or not is_instance_valid(render_scale_option):
		var scale_box := HBoxContainer.new()
		scale_box.name = "RenderScaleBox"
		scale_box.add_theme_constant_override("separation", 10)

		var lbl := Label.new()
		lbl.custom_minimum_size = Vector2(110, 0)
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.text = "3D Resolution:"
		scale_box.add_child(lbl)

		render_scale_option = OptionButton.new()
		render_scale_option.name = "RenderScaleOption"
		render_scale_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		render_scale_option.add_item("Native (Sharp)", 0)
		render_scale_option.add_item("High (55%)", 1)
		render_scale_option.add_item("Normal (35%)", 2)
		render_scale_option.add_item("Low (22%)", 3)
		render_scale_option.item_selected.connect(_on_render_scale_selected)
		scale_box.add_child(render_scale_option)

		opts_vbox.add_child(scale_box)
		opts_vbox.move_child(scale_box, ch_box.get_index() + 1)

	if vhs_preset_option == null or not is_instance_valid(vhs_preset_option):
		var vhs_box := HBoxContainer.new()
		vhs_box.name = "VhsPresetBox"
		vhs_box.add_theme_constant_override("separation", 10)

		var lbl_v := Label.new()
		lbl_v.custom_minimum_size = Vector2(110, 0)
		lbl_v.add_theme_font_size_override("font_size", 13)
		lbl_v.text = "VHS Filter:"
		vhs_box.add_child(lbl_v)

		vhs_preset_option = OptionButton.new()
		vhs_preset_option.name = "VhsPresetOption"
		vhs_preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vhs_preset_option.add_item("Off", 0)
		vhs_preset_option.add_item("Light", 1)
		vhs_preset_option.add_item("Normal", 2)
		vhs_preset_option.add_item("Heavy", 3)
		vhs_preset_option.item_selected.connect(_on_vhs_preset_selected)
		vhs_box.add_child(vhs_preset_option)

		opts_vbox.add_child(vhs_box)
		opts_vbox.move_child(vhs_box, ch_box.get_index() + 2)

	match scale_preset:
		"Native": render_scale_option.select(0)
		"High": render_scale_option.select(1)
		"Low": render_scale_option.select(3)
		_: render_scale_option.select(2)

	match vhs_preset:
		"Off": vhs_preset_option.select(0)
		"Light": vhs_preset_option.select(1)
		"Heavy": vhs_preset_option.select(3)
		_: vhs_preset_option.select(2)


func _on_render_scale_selected(index: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("set_render_scale_preset"):
		var presets := ["Native", "High", "Normal", "Low"]
		net.set_render_scale_preset(presets[clampi(index, 0, presets.size() - 1)])
	_mark_options_dirty()


func _on_vhs_preset_selected(index: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("set_vhs_preset"):
		var presets := ["Off", "Light", "Normal", "Heavy"]
		net.set_vhs_preset(presets[clampi(index, 0, presets.size() - 1)])
	_mark_options_dirty()


func _on_touch_size_selected(index: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		var size_str := "Normal"
		match index:
			0: size_str = "Small"
			2: size_str = "Large"
			_: size_str = "Normal"
		net.local_settings["touch_size"] = size_str
		net.save_local_settings()
	_mark_options_dirty()


func _update_platform_options_visibility() -> void:
	var is_mobile := _is_mobile_platform()
	if mobile_section:
		mobile_section.visible = is_mobile
	if windows_section:
		windows_section.visible = not is_mobile


func _apply_display_mode(mode_idx: int) -> void:
	match mode_idx:
		0: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		1: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		2: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _apply_vsync(enabled: bool) -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if enabled else DisplayServer.VSYNC_DISABLED)


func _on_display_mode_selected(index: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["display_mode"] = index
		net.save_local_settings()
	_apply_display_mode(index)
	_mark_options_dirty()


func _on_vsync_toggled(button_pressed: bool) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.local_settings["vsync_enabled"] = button_pressed
		net.save_local_settings()
	_apply_vsync(button_pressed)
	_mark_options_dirty()


func _setup_options_action_row(is_mobile: bool) -> void:
	if not options_panel:
		return
	if _options_action_row == null or not is_instance_valid(_options_action_row):
		_options_action_row = HBoxContainer.new()
		_options_action_row.name = "OptionsActionRow"
		_options_action_row.add_theme_constant_override("separation", 12)
		options_panel.add_child(_options_action_row)
		var sep_node := options_panel.get_node_or_null("HSeparatorOptions")
		var insert_idx := sep_node.get_index() if sep_node else options_panel.get_child_count() - 1
		options_panel.move_child(_options_action_row, insert_idx)

		_options_reset_btn = Button.new()
		_options_reset_btn.name = "ResetDefaultsButton"
		_options_reset_btn.text = "RESET TO DEFAULTS"
		_options_reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_options_reset_btn.focus_mode = Control.FOCUS_NONE
		_options_reset_btn.pressed.connect(_on_options_reset_defaults_pressed)
		_options_action_row.add_child(_options_reset_btn)

		_options_apply_btn = Button.new()
		_options_apply_btn.name = "ApplyChangesButton"
		_options_apply_btn.text = "APPLY CHANGES"
		_options_apply_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_options_apply_btn.focus_mode = Control.FOCUS_NONE
		_options_apply_btn.pressed.connect(_on_options_apply_pressed)
		_options_action_row.add_child(_options_apply_btn)

	var btn_h := 50 if is_mobile else 38
	var font_sz := 17 if is_mobile else 13
	for b in [_options_reset_btn, _options_apply_btn]:
		if b:
			b.custom_minimum_size.y = btn_h
			b.add_theme_font_size_override("font_size", font_sz)


func _mark_options_dirty() -> void:
	_options_dirty = true
	_update_options_apply_state()


func _update_options_apply_state() -> void:
	if not _options_apply_btn or not is_instance_valid(_options_apply_btn):
		return
	_options_apply_btn.disabled = not _options_dirty
	_options_apply_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if _options_dirty else Color(0.55, 0.55, 0.55, 0.45)
	if _options_dirty:
		_style_bw_inverted_button(_options_apply_btn, true, 12, 6)
	else:
		_style_bw_inverted_button(_options_apply_btn, false, 12, 6)


func _on_options_reset_defaults_pressed() -> void:
	if voice_mode_option:
		voice_mode_option.select(0)
	if crosshair_check:
		crosshair_check.button_pressed = false
	if render_scale_option:
		render_scale_option.select(2)  # Normal (35%)
	if vhs_preset_option:
		vhs_preset_option.select(2)    # Normal
	if touch_size_option:
		touch_size_option.select(1)    # Normal
	if display_mode_option:
		display_mode_option.select(0)  # Windowed
	if vsync_check:
		vsync_check.button_pressed = true
	_sync_all_segmented_options(_is_mobile_platform())
	_mark_options_dirty()


func _on_options_apply_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if options_player_name_input:
		var clean := options_player_name_input.text.strip_edges()
		if not clean.is_empty():
			var save_mgr := get_node_or_null("/root/SaveManager")
			if save_mgr:
				save_mgr.set_player_name(clean)
			if net:
				net.local_player_name = clean
	if net:
		if voice_mode_option:
			var v_idx := voice_mode_option.selected
			net.local_settings["voice_mode"] = "always_on" if v_idx == 1 else ("ptt" if v_idx == 2 else "open_mic")
		if crosshair_check:
			net.local_settings["crosshair_enabled"] = crosshair_check.button_pressed
		if render_scale_option:
			var s_presets := ["Native", "High", "Normal", "Low"]
			net.local_settings["render_scale_preset"] = s_presets[clampi(render_scale_option.selected, 0, s_presets.size() - 1)]
		if vhs_preset_option:
			var v_presets := ["Off", "Light", "Normal", "Heavy"]
			net.local_settings["vhs_preset"] = v_presets[clampi(vhs_preset_option.selected, 0, v_presets.size() - 1)]
		if touch_size_option:
			var t_sizes := ["Small", "Normal", "Large"]
			net.local_settings["touch_size"] = t_sizes[clampi(touch_size_option.selected, 0, t_sizes.size() - 1)]
		if display_mode_option and not _is_mobile_platform():
			net.local_settings["display_mode"] = display_mode_option.selected
			_apply_display_mode(display_mode_option.selected)
		if vsync_check and not _is_mobile_platform():
			net.local_settings["vsync_enabled"] = vsync_check.button_pressed
			_apply_vsync(vsync_check.button_pressed)
		net.save_local_settings()
		net.visual_presets_changed.emit()

	_options_dirty = false
	_update_options_apply_state()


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
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not match_settings_modal:
		return

	var g_mode: String = str(net.host_settings.get("game_mode", "story"))
	var is_story := (g_mode == "story")
	var atmos: String = str(net.host_settings.get("atmosphere", "Midnight"))
	var raw_f_mode: String = str(net.host_settings.get("flashlight_mode", "roles"))
	var raw_enemy_reveal: String = str(net.host_settings.get("enemy_reveal", "triggered"))
	var enemy_hears_voice: bool = bool(net.host_settings.get("enemy_hears_voice", true))
	var show_tags: bool = bool(net.host_settings.get("show_name_tags", true))

	if modal_subtitle:
		modal_subtitle.text = "Story Mode Convoy Rules" if is_story else "Escape Survival Rules"
	_modal_is_story = is_story

	if modal_atmosphere_box:
		modal_atmosphere_box.visible = not is_story
	if modal_flashlight_box:
		modal_flashlight_box.visible = not is_story
	if modal_enemy_reveal_box:
		modal_enemy_reveal_box.visible = not is_story
	if modal_enemy_voice_box:
		modal_enemy_voice_box.visible = not is_story
	if modal_days_box:
		modal_days_box.visible = not is_story
	if modal_revives_box:
		modal_revives_box.visible = not is_story

	if modal_atmosphere_option:
		modal_atmosphere_option.select(0 if atmos == "Midnight" else 1)

	if modal_flashlight_option:
		var f_idx := 0
		match raw_f_mode:
			"roles": f_idx = 0
			"roulette": f_idx = 1
			"crank": f_idx = 2
			"battery": f_idx = 3
			"normal": f_idx = 4
			"disabled": f_idx = 5
		modal_flashlight_option.select(f_idx)

	if modal_enemy_reveal_option:
		var e_idx := 0
		match raw_enemy_reveal:
			"triggered": e_idx = 0
			"immediate": e_idx = 1
			"delayed": e_idx = 2
		modal_enemy_reveal_option.select(e_idx)

	if modal_name_tags_check:
		modal_name_tags_check.button_pressed = show_tags
	if modal_enemy_voice_check:
		modal_enemy_voice_check.set_pressed_no_signal(enemy_hears_voice)
	if modal_days_option:
		var m_days: int = int(net.host_settings.get("max_days", 3))
		modal_days_option.select(0 if m_days <= 1 else (2 if m_days >= 5 else 1))
	if modal_revives_option:
		var r_day: int = int(net.host_settings.get("revives_per_day", 1))
		var r_idx := 1
		match r_day:
			0: r_idx = 0
			1: r_idx = 1
			2: r_idx = 2
			_: r_idx = 3
		modal_revives_option.select(r_idx)

	_style_match_settings_modal(_is_mobile_platform())
	match_settings_modal.visible = true


func _on_modal_done_pressed() -> void:
	if match_settings_modal:
		match_settings_modal.visible = false


func _on_modal_atmosphere_selected(idx: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
		return
	net.update_host_match_settings({
		"atmosphere": "Midnight" if idx == 0 else "Dusk"
	})


func _on_modal_flashlight_selected(idx: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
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


func _on_modal_enemy_reveal_selected(idx: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
		return
	var new_reveal := "triggered"
	match idx:
		0: new_reveal = "triggered"
		1: new_reveal = "immediate"
		2: new_reveal = "delayed"
	net.update_host_match_settings({
		"enemy_reveal": new_reveal
	})


func _on_modal_name_tags_toggled(button_pressed: bool) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
		return
	net.update_host_match_settings({
		"show_name_tags": button_pressed
	})


func _on_modal_enemy_voice_toggled(button_pressed: bool) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
		return
	net.update_host_match_settings({
		"enemy_hears_voice": button_pressed
	})


func _setup_survival_modal_toggles() -> void:
	var vbox := get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox") as VBoxContainer
	if not vbox:
		return
	var done_idx := modal_done_button.get_index() if modal_done_button else vbox.get_child_count()

	modal_days_box = HBoxContainer.new()
	modal_days_box.name = "ModalDaysBox"
	var days_lbl := Label.new()
	days_lbl.text = "Survival Days:"
	modal_days_box.add_child(days_lbl)
	modal_days_option = OptionButton.new()
	modal_days_option.name = "ModalDaysOption"
	modal_days_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_days_option.add_item("1 Day (Sudden Death)", 0)
	modal_days_option.add_item("3 Days (Classic)", 1)
	modal_days_option.add_item("5 Days (Extended)", 2)
	modal_days_option.select(1)
	modal_days_option.item_selected.connect(_on_modal_days_selected)
	modal_days_box.add_child(modal_days_option)
	vbox.add_child(modal_days_box)
	vbox.move_child(modal_days_box, done_idx)

	modal_revives_box = HBoxContainer.new()
	modal_revives_box.name = "ModalRevivesBox"
	var rev_lbl := Label.new()
	rev_lbl.text = "Team Revive:"
	modal_revives_box.add_child(rev_lbl)
	modal_revives_option = OptionButton.new()
	modal_revives_option.name = "ModalRevivesOption"
	modal_revives_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_revives_option.add_item("Disabled (Instant Death)", 0)
	modal_revives_option.add_item("1 Revive / Day", 1)
	modal_revives_option.add_item("2 Revives / Day", 2)
	modal_revives_option.add_item("Unlimited Revives", 3)
	modal_revives_option.select(1)
	modal_revives_option.item_selected.connect(_on_modal_revives_selected)
	modal_revives_box.add_child(modal_revives_option)
	vbox.add_child(modal_revives_box)
	vbox.move_child(modal_revives_box, done_idx + 1)

	modal_enemy_voice_box = HBoxContainer.new()
	modal_enemy_voice_box.name = "ModalEnemyVoiceBox"
	var voice_lbl := Label.new()
	voice_lbl.name = "EnemyVoiceLabel"
	voice_lbl.text = "Enemy Hears Voice:"
	modal_enemy_voice_box.add_child(voice_lbl)
	modal_enemy_voice_check = CheckBox.new()
	modal_enemy_voice_check.name = "ModalEnemyVoiceCheck"
	modal_enemy_voice_check.button_pressed = true
	modal_enemy_voice_check.toggled.connect(_on_modal_enemy_voice_toggled)
	modal_enemy_voice_box.add_child(modal_enemy_voice_check)
	vbox.add_child(modal_enemy_voice_box)
	vbox.move_child(modal_enemy_voice_box, done_idx + 2)

	_style_match_settings_modal(_is_mobile_platform())


func _on_modal_days_selected(idx: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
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


func _on_modal_revives_selected(idx: int) -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not multiplayer.is_server():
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


func _style_match_settings_modal(is_mobile: bool) -> void:
	var card := get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard") as PanelContainer
	var vbox := get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox") as VBoxContainer
	if not card or not vbox:
		return

	var card_w := 900 if is_mobile else 560
	var lbl_w := 220 if is_mobile else 155
	var row_h := 54 if is_mobile else 36
	var text_sz := 18 if is_mobile else 13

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

	# Build WORLD / SURVIVAL tab bar right after ModalSep so there is zero scrolling on mobile or PC
	if _modal_tab_bar == null or not is_instance_valid(_modal_tab_bar):
		_modal_tab_bar = HBoxContainer.new()
		_modal_tab_bar.name = "ModalTabBar"
		_modal_tab_bar.alignment = BoxContainer.ALIGNMENT_CENTER
		vbox.add_child(_modal_tab_bar)
		var sep_node := vbox.get_node_or_null("ModalSep")
		var insert_idx := sep_node.get_index() + 1 if sep_node else 2
		vbox.move_child(_modal_tab_bar, insert_idx)
		for tab_key in ["WORLD", "SURVIVAL"]:
			var t_btn := Button.new()
			t_btn.text = tab_key
			t_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t_btn.focus_mode = Control.FOCUS_NONE
			t_btn.pressed.connect(func() -> void: _select_modal_tab(tab_key))
			_modal_tab_bar.add_child(t_btn)
			_modal_tab_buttons[tab_key] = t_btn

	_modal_tab_bar.visible = not _modal_is_story
	_modal_tab_bar.add_theme_constant_override("separation", 12 if is_mobile else 8)
	for k in _modal_tab_buttons.keys():
		var t_btn: Button = _modal_tab_buttons[k]
		if t_btn:
			t_btn.custom_minimum_size = Vector2(0, 50 if is_mobile else 36)
			t_btn.add_theme_font_size_override("font_size", 18 if is_mobile else 13)

	# Convert all dropdowns into adaptive Left/Right Arrow Steppers (both PC & Mobile)
	if modal_atmosphere_box and modal_atmosphere_option:
		_sync_segmented_row(modal_atmosphere_box, modal_atmosphere_option, ["Midnight", "Dusk"], is_mobile, true)
	if modal_flashlight_box and modal_flashlight_option:
		_sync_segmented_row(modal_flashlight_box, modal_flashlight_option, ["Squad Roles", "Roulette", "Hand-Crank", "Battery", "Classic", "Disabled"], is_mobile, true)
	if modal_enemy_reveal_box and modal_enemy_reveal_option:
		_sync_segmented_row(modal_enemy_reveal_box, modal_enemy_reveal_option, ["Triggered", "Immediate", "60s Grace"], is_mobile, true)
	if modal_days_box and modal_days_option:
		_sync_segmented_row(modal_days_box, modal_days_option, ["1 Day", "3 Days", "5 Days"], is_mobile, true)
	if modal_revives_box and modal_revives_option:
		_sync_segmented_row(modal_revives_box, modal_revives_option, ["Disabled", "1 / Day", "2 / Day", "Unlimited"], is_mobile, true)
	if name_tags_box and modal_name_tags_check:
		_sync_bool_toggle_row(name_tags_box, modal_name_tags_check, is_mobile)
	if modal_enemy_voice_box and modal_enemy_voice_check:
		_sync_bool_toggle_row(modal_enemy_voice_box, modal_enemy_voice_check, is_mobile)

	for child in vbox.get_children():
		if child is HBoxContainer and child != _modal_tab_bar:
			_style_options_row(child, lbl_w, row_h, text_sz)

	_select_modal_tab("SURVIVAL" if _modal_is_story else _active_modal_tab)

	if modal_done_button:
		modal_done_button.custom_minimum_size.y = 52 if is_mobile else 40
		modal_done_button.add_theme_font_size_override("font_size", text_sz)
		_style_bw_inverted_button(modal_done_button, true, 16, 8)


func _select_modal_tab(tab_key: String) -> void:
	_active_modal_tab = tab_key
	var is_world := (tab_key == "WORLD") and (not _modal_is_story)
	var is_survival := (tab_key == "SURVIVAL") or _modal_is_story
	if modal_atmosphere_box: modal_atmosphere_box.visible = is_world
	if modal_flashlight_box: modal_flashlight_box.visible = is_world
	if modal_enemy_reveal_box: modal_enemy_reveal_box.visible = is_world
	if modal_days_box: modal_days_box.visible = is_survival and (not _modal_is_story)
	if modal_revives_box: modal_revives_box.visible = is_survival and (not _modal_is_story)
	var name_tags_box := get_node_or_null("MatchSettingsModal/ModalCenter/ModalCard/ModalVBox/ModalNameTagsBox") as HBoxContainer
	if name_tags_box: name_tags_box.visible = is_survival
	if modal_enemy_voice_box: modal_enemy_voice_box.visible = is_survival

	for k in _modal_tab_buttons.keys():
		var btn: Button = _modal_tab_buttons[k]
		if not btn:
			continue
		var is_sel: bool = (str(k) == tab_key)
		_style_bw_inverted_button(btn, is_sel, 12, 6)


func _ensure_lobby_stage_3d() -> void:
	if _lobby_stage_container != null and is_instance_valid(_lobby_stage_container):
		return
	_lobby_stage_container = SubViewportContainer.new()
	_lobby_stage_container.name = "LobbyStage3DContainer"
	_lobby_stage_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_stage_container.stretch = true
	_lobby_stage_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lobby_stage_container.visible = false
	add_child(_lobby_stage_container)
	var cc := get_node_or_null("CenterContainer")
	if cc and cc.get_parent() == self:
		move_child(_lobby_stage_container, cc.get_index())
	else:
		move_child(_lobby_stage_container, 1)

	var vp := SubViewport.new()
	vp.name = "LobbyStage3DViewport"
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_lobby_stage_container.add_child(vp)

	_lobby_stage_3d = LOBBY_STAGE_3D_SCRIPT.new()
	_lobby_stage_3d.name = "LobbyStage3D"
	vp.add_child(_lobby_stage_3d)
	_lobby_stage_3d.set_process(false)


func _update_lobby_loadout_panel(net: Node, my_id: int, is_host: bool, is_story: bool, raw_f_mode: String, taken_story_chars: Dictionary, is_mobile: bool) -> void:
	if not lobby_panel:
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
		lobby_panel.add_child(_lobby_loadout_panel)
		var l_btns := lobby_panel.get_node_or_null("LobbyButtonsBox")
		if l_btns and l_btns.get_parent() == lobby_panel:
			lobby_panel.move_child(_lobby_loadout_panel, l_btns.get_index())

	for ch in _lobby_loadout_panel.get_children():
		ch.queue_free()

	var my_info: Dictionary = net.players.get(my_id, {})
	var my_char := str(my_info.get("character", "random"))
	var my_role := str(my_info.get("role", "random"))
	var my_ready := bool(my_info.get("ready", my_id == 1))
	var char_locked := my_ready if is_story else (my_ready and not is_host)
	var role_locked := my_ready and not is_host

	var panel_sb := _lobby_loadout_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if panel_sb:
		panel_sb.content_margin_left = 10.0
		panel_sb.content_margin_right = 10.0
		panel_sb.content_margin_top = 5.0 if is_mobile else 10.0
		panel_sb.content_margin_bottom = 5.0 if is_mobile else 10.0

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4 if is_mobile else 6)
	_lobby_loadout_panel.add_child(vbox)

	var btn_h := 68 if is_mobile else 32
	var arrow_w := 76 if is_mobile else 34
	var lbl_w := 105 if is_mobile else 88
	var font_sz := 21 if is_mobile else 12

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
		var cur_i := maxi(0, char_keys.find(my_char))
		for step in range(1, char_keys.size() + 1):
			var cand_i := posmod(cur_i + dir * step, char_keys.size())
			var cand := char_keys[cand_i]
			var is_taken := cand != "random" and cand != "Custom" and taken_story_chars.has(cand) and int(taken_story_chars[cand]) != my_id
			if not is_taken:
				net.request_set_story_character(my_id, cand)
				return

	var has_role_stepper := (not is_story and raw_f_mode == "roles")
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
			_get_role_display_name(my_role),
			role_locked,
			func() -> void:
				var cur_i := maxi(0, role_keys.find(my_role))
				net.request_set_role(my_id, role_keys[posmod(cur_i - 1, role_keys.size())]),
			func() -> void:
				var cur_i := maxi(0, role_keys.find(my_role))
				net.request_set_role(my_id, role_keys[posmod(cur_i + 1, role_keys.size())]),
			stepper_parent
		)

		var perk_lbl := Label.new()
		perk_lbl.text = "%s: %s" % [_get_role_display_name(my_role), _get_role_desc(my_role)]
		perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		perk_lbl.add_theme_font_size_override("font_size", 14 if is_mobile else 11)
		perk_lbl.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.94))
		vbox.add_child(perk_lbl)


func _get_role_display_name(role_key: String) -> String:
	match role_key:
		"battery": return "Battery Torch"
		"crank": return "Hand-Crank"
		"lantern": return "Lantern"
		"uv": return "UV Blacklight"
		_: return "Random Role"


func _get_role_desc(role_key: String) -> String:
	match role_key:
		"battery": return "Long-range beam (18m). Uses batteries found in the house."
		"crank": return "Hold [C] to recharge infinite power. Makes cranking noise."
		"lantern": return "Wide 360° light. Illuminates the room, but draws attention."
		"uv": return "Purple beam. Reveals secret keypad codes and monster tracks."
		_: return "Mystery pick. Assigned an unpicked role when match begins."


func _update_lobby_ui() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if not net or not lobby_panel.visible:
		return
	
	var is_host := multiplayer.is_server()
	var my_id := multiplayer.get_unique_id()
	var is_mobile := _is_mobile_platform()

	# Profile-specific lobby scaling & layout (mirrors MobileMainLayout proportions on mobile)
	_apply_lobby_profile_layout(is_mobile)
	lobby_panel.add_theme_constant_override("separation", 6 if is_mobile else 8)
	if lobby_title:
		lobby_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lobby_title.add_theme_font_size_override("font_size", 26 if is_mobile else 18)
	if lobby_settings_label:
		lobby_settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		lobby_settings_label.add_theme_font_size_override("font_size", 16 if is_mobile else 12)
	if player_count_label:
		player_count_label.add_theme_font_size_override("font_size", 16 if is_mobile else 13)
	if lobby_code_label:
		lobby_code_label.custom_minimum_size = Vector2(0, 0)
		lobby_code_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lobby_code_label.add_theme_font_size_override("font_size", 22 if is_mobile else 16)
	if copy_code_button:
		copy_code_button.custom_minimum_size = Vector2(116, 40) if is_mobile else Vector2(78, 30)
		copy_code_button.add_theme_font_size_override("font_size", 17 if is_mobile else 12)
	if lobby_ip_label:
		lobby_ip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		lobby_ip_label.add_theme_font_size_override("font_size", 17 if is_mobile else 12)
	if copy_ip_button:
		copy_ip_button.custom_minimum_size = Vector2(120, 40) if is_mobile else Vector2(72, 28)
		copy_ip_button.add_theme_font_size_override("font_size", 16 if is_mobile else 11)
	if lobby_status_label:
		lobby_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lobby_status_label.add_theme_font_size_override("font_size", 16 if is_mobile else 13)
	
	# Settings overview
	var l_name: String = str(net.host_settings.get("lobby_name", "Family House"))
	var atmos: String = str(net.host_settings.get("atmosphere", "Midnight"))
	var raw_f_mode: String = str(net.host_settings.get("flashlight_mode", "roles"))
	var max_p: int = int(net.host_settings.get("max_players", 4))
	var g_mode: String = str(net.host_settings.get("game_mode", "story"))
	var is_story := (g_mode == "story")
	var mode_title := "Story Mode" if is_story else "Escape"
	
	lobby_title.text = l_name.to_upper() if is_mobile else ("[ %s ] %s" % [mode_title.to_upper(), l_name.to_upper()])
	player_count_label.text = "%d / %d" % [net.players.size(), max_p]

	# Hide bloated settings summary line in the 3D lobby (all settings live cleanly in Match Settings modal)
	if lobby_settings_label:
		lobby_settings_label.visible = false

	if match_settings_button:
		match_settings_button.visible = is_host
	var lobby_cust_btn := _find_lobby_child("LobbyButtonsBox", lobby_panel.get_node_or_null("MobileLobbyColumns") as HBoxContainer, lobby_panel.get_node_or_null("DesktopLobbyScroll/DesktopLobbyVBox") as VBoxContainer)
	if lobby_cust_btn:
		var lc := lobby_cust_btn.find_child("LobbyCustomizeButton", true, false) as Button
		if lc:
			lc.visible = not is_story

	# Host Room Code or IP display
	var has_room_code: bool = not str(net.current_room_code).is_empty()
	if has_room_code:
		lobby_code_row.visible = true
		lobby_code_label.text = str(net.current_room_code)
		lobby_ip_row.visible = false
		lobby_online_label.visible = false
		if net.is_webrtc_mode:
			lobby_online_label.text = "Online (Ready for squad)"
			lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
		elif not net.upnp_external_ip.is_empty() and net.upnp_external_ip != "Online":
			lobby_online_label.text = "Online & LAN Ready (Port %d)" % net.DEFAULT_PORT
			lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
		elif not net.upnp_status_message.is_empty():
			lobby_online_label.text = "%s" % net.upnp_status_message
			lobby_online_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.94))
		else:
			lobby_online_label.text = "Ready (Port %d)" % net.DEFAULT_PORT
			lobby_online_label.add_theme_color_override("font_color", Color(0.92, 0.92, 0.92, 1.0))
	else:
		if net.is_webrtc_mode:
			lobby_code_row.visible = true
			lobby_code_label.text = "CONNECTING..."
			lobby_ip_row.visible = false
			lobby_online_label.visible = true
			lobby_online_label.text = "Connecting..."
			lobby_online_label.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.94))
		else:
			lobby_code_row.visible = false
			lobby_ip_row.visible = true
			var best_ip: String = net._get_best_host_ip() if is_host else "Host"
			lobby_ip_label.text = "LAN Host: %s:%d" % [best_ip, net.DEFAULT_PORT]
			lobby_online_label.visible = false

	# Clear and rebuild player rows
	for child in player_list_container.get_children():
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

		# 1. Player Name
		var name_lbl := Label.new()
		var role_icon := "[HOST] " if is_peer_host else ""
		var you_tag := " (You)" if peer_id == my_id else ""
		name_lbl.text = "%s%s%s" % [role_icon, p_name, you_tag]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0) if is_peer_ready else Color(0.72, 0.72, 0.72, 1.0))
		name_lbl.add_theme_font_size_override("font_size", 17 if is_mobile else 13)
		row.add_child(name_lbl)

		# 2. Character Badge (Read-only in roster; edited via Your Loadout bar)
		var char_badge := Label.new()
		char_badge.custom_minimum_size = Vector2(105 if is_mobile else 95, 0)
		var disp_char := "Random" if p_char == "random" or p_char.is_empty() else p_char
		char_badge.text = disp_char
		char_badge.add_theme_color_override("font_color", Color(0.90, 0.90, 0.90, 1.0) if is_peer_ready else Color(0.74, 0.74, 0.74, 1.0))
		char_badge.add_theme_font_size_override("font_size", 15 if is_mobile else 12)
		row.add_child(char_badge)

		# 3. Flashlight Role Badge (Escape mode only)
		if not is_story:
			var role_badge := Label.new()
			role_badge.custom_minimum_size = Vector2(120 if is_mobile else 105, 0)
			if raw_f_mode == "roles":
				role_badge.text = _get_role_display_name(p_role)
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

		# 4. Status Badge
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

		player_list_container.add_child(row)

	_update_lobby_loadout_panel(net, my_id, is_host, is_story, raw_f_mode, taken_story_chars, is_mobile)
	if _lobby_stage_3d and is_instance_valid(_lobby_stage_3d):
		if _lobby_stage_3d.has_method("set_mobile_framing"):
			_lobby_stage_3d.set_mobile_framing(is_mobile)
		if _lobby_stage_3d.has_method("sync_players"):
			_lobby_stage_3d.sync_players(net.players, my_id, is_story, raw_f_mode)

	# Role brief card is hidden when 3D lobby is active since LobbyLoadoutPanel shows perks
	if role_brief_card:
		role_brief_card.visible = false
	_apply_lobby_profile_layout(is_mobile)
	if role_desc_label:
		var my_info: Dictionary = net.players.get(my_id, {})
		var my_char := str(my_info.get("character", "random"))
		var my_char_disp := "Random" if my_char == "random" or my_char.is_empty() else my_char
		if is_story:
			var my_ready := bool(my_info.get("ready", false))
			if my_char == "random" or my_char.is_empty():
				role_desc_label.text = "Character: Random. Press READY to lock in, or pick Syazril, Aleysa, Syahirul, or Amelya."
			elif my_ready:
				role_desc_label.text = "Character Locked: %s. Press UNREADY if you want to swap character." % my_char
			else:
				role_desc_label.text = "Selected: %s. Press READY to lock this character for yourself." % my_char
		else:
			var my_role := str(my_info.get("role", "random"))
			var role_part := ""
			if raw_f_mode == "roles":
				role_part = "  •  %s: %s" % [_get_role_display_name(my_role), _get_role_desc(my_role)]
			elif raw_f_mode == "roulette":
				role_part = "  •  Mystery Roulette: Flashlight role assigned upon start."
			else:
				role_part = "  •  Flashlight: %s" % raw_f_mode.capitalize()
			role_desc_label.text = "Character: %s (Duplicates allowed)%s" % [my_char_disp, role_part]

	# Ready button styling & state (Story Co-op allows Host & Clients to Ready/Unready to lock/swap character)
	var my_info: Dictionary = net.players.get(my_id, {})
	is_local_ready = bool(my_info.get("ready", false))
	if is_host:
		ready_button.visible = is_story
		if is_story:
			ready_button.text = "UNREADY" if is_local_ready else "READY"
		start_game_button.visible = true
		
		var can_start := all_ready
		start_game_button.disabled = not can_start
		if can_start:
			if net.players.size() > 1:
				lobby_status_label.text = "All players ready! Ready to start."
			else:
				lobby_status_label.text = "Ready to start solo or wait for others."
			lobby_status_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
		else:
			lobby_status_label.text = "Pick your character and press READY to lock in." if is_story else "Waiting for squad members to ready up..."
			lobby_status_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.94))
	else:
		start_game_button.visible = false
		ready_button.visible = true
		ready_button.text = "UNREADY" if is_local_ready else "READY"
		
		if all_ready:
			lobby_status_label.text = "Squad is ready! Waiting for host to start..."
			lobby_status_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
		else:
			lobby_status_label.text = "Pick a character and press READY to lock in." if is_story else "Click READY when you are ready."
			lobby_status_label.add_theme_color_override("font_color", Color(0.72, 0.72, 0.72, 0.94))

	_style_lobby_primary_buttons(is_local_ready, all_ready)


func _style_lobby_primary_buttons(is_ready_state: bool, can_start: bool) -> void:
	if ready_button and is_instance_valid(ready_button):
		ready_button.size_flags_stretch_ratio = 1.35
		if is_ready_state:
			var unready_sb := StyleBoxFlat.new()
			unready_sb.bg_color = Color(0.05, 0.05, 0.05, 0.96)
			unready_sb.border_color = Color(0.96, 0.96, 0.96, 0.92)
			unready_sb.set_border_width_all(2)
			unready_sb.set_corner_radius_all(0)
			var unready_hover := unready_sb.duplicate() as StyleBoxFlat
			unready_hover.bg_color = Color(0.16, 0.16, 0.16, 0.98)
			ready_button.add_theme_stylebox_override("normal", unready_sb)
			ready_button.add_theme_stylebox_override("hover", unready_hover)
			ready_button.add_theme_stylebox_override("pressed", unready_hover)
			ready_button.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
			ready_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
		else:
			_style_bw_inverted_button(ready_button, true, 16, 8)

	if start_game_button and is_instance_valid(start_game_button):
		start_game_button.size_flags_stretch_ratio = 1.35
		if can_start:
			_style_bw_inverted_button(start_game_button, true, 16, 8)
		else:
			var muted_sb := StyleBoxFlat.new()
			muted_sb.bg_color = Color(0.04, 0.04, 0.04, 0.68)
			muted_sb.border_color = Color(0.45, 0.45, 0.45, 0.30)
			muted_sb.set_border_width_all(1)
			muted_sb.set_corner_radius_all(0)
			start_game_button.add_theme_stylebox_override("normal", muted_sb)
			start_game_button.add_theme_stylebox_override("disabled", muted_sb)
			start_game_button.add_theme_color_override("font_disabled_color", Color(0.46, 0.46, 0.46, 0.80))


func _on_ready_button_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		is_local_ready = not is_local_ready
		if multiplayer.is_server():
			net.set_player_ready(is_local_ready)
		else:
			net.set_player_ready.rpc_id(1, is_local_ready)


func _on_start_game_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net and multiplayer.is_server():
		if net.has_method("host_start_game"):
			net.host_start_game()
		else:
			net.start_game.rpc()


func _on_leave_lobby_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		net.disconnect_game()
	_show_main_buttons()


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
	is_calib_opened_from_options = not is_startup
	_hide_all_panels()
	_update_subpanel_layout()
	if main_subtitle:
		main_subtitle.text = "CO-OP ESCAPE"
	_set_player_name_visible(false)
	
	var net := get_node_or_null("/root/NetworkManager")
	var curr_thresh: float = -36.0
	var curr_sens: float = 1.0
	var skip_startup: bool = false
	if net and net.get("local_settings") != null:
		var raw_t: float = float(net.local_settings.get("mic_threshold", -36.0))
		# Backward compatibility: if saved threshold was positive linear (e.g. 0.025), convert to dB
		if raw_t > 0.0:
			curr_thresh = _linear_to_db(raw_t)
		else:
			curr_thresh = raw_t
		curr_sens = float(net.local_settings.get("mic_sensitivity", 1.0))
		skip_startup = bool(net.local_settings.get("skip_startup_mic_calib", false))

	if calib_threshold_slider:
		calib_threshold_slider.value = curr_thresh
	_update_threshold_label(curr_thresh)
	
	if calib_sens_slider:
		calib_sens_slider.value = curr_sens
	_update_sensitivity_label(curr_sens)

	if calib_dont_show_check:
		calib_dont_show_check.button_pressed = skip_startup
		if calib_dont_show_check.get_parent():
			calib_dont_show_check.get_parent().visible = false

	if sliders_vbox:
		sliders_vbox.visible = false
	if manual_adjust_button:
		manual_adjust_button.text = "Show Manual Adjustments"

	if save_calib_button:
		save_calib_button.text = "BACK"

	_setup_calib_microphone()
	is_auto_calibrating = false
	if calib_auto_status:
		calib_auto_status.text = "Stay quiet and click to sample and filter ambient room noise."
		calib_auto_status.add_theme_color_override("font_color", Color(0.68, 0.68, 0.68, 0.92))
	if calib_auto_button:
		calib_auto_button.disabled = false
		calib_auto_button.text = "Auto-Detect Background Noise"

	if mic_calib_screen:
		mic_calib_screen.visible = true


func _close_mic_calibration_screen() -> void:
	if mic_calib_screen:
		mic_calib_screen.visible = false
	if mic_calib_modal and mic_calib_modal != mic_calib_screen:
		mic_calib_modal.visible = false
	is_auto_calibrating = false
	calib_has_audio_signal = false
	if is_instance_valid(calib_voip_transmitter):
		calib_voip_transmitter.stop_capture()
		calib_voip_transmitter.queue_free()
		calib_voip_transmitter = null


func _setup_calib_microphone() -> void:
	calib_last_db = -80.0
	calib_last_speech_prob = 0.0
	calib_has_audio_signal = false
	if not is_instance_valid(calib_voip_transmitter):
		calib_voip_transmitter = VOIP_TRANSMITTER_SCRIPT.new()
		calib_voip_transmitter.name = "CalibVoipTransmitter"
		calib_voip_transmitter.preview_only = true
		add_child(calib_voip_transmitter)
		calib_voip_transmitter.level_updated.connect(_on_calib_level_updated)

	var thresh_db: float = calib_threshold_slider.value if calib_threshold_slider else -36.0
	var sens: float = calib_sens_slider.value if calib_sens_slider else 1.0
	var net := get_node_or_null("/root/NetworkManager")
	var auto_sens: bool = bool(net.local_settings.get("mic_auto_sensitivity", true)) if (net and net.get("local_settings") != null) else true
	calib_voip_transmitter.configure_mic_settings(thresh_db, sens, auto_sens)
	calib_voip_transmitter.start_capture()


func _on_calib_level_updated(db: float, _rms: float, speech_prob: float, _is_transmitting: bool) -> void:
	calib_last_db = db
	calib_last_speech_prob = speech_prob
	calib_has_audio_signal = true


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
	if _customize_modal and _customize_modal.visible and _customize_preview_skel and is_instance_valid(_customize_preview_skel):
		if _cust_auto_spin_pause > 0.0:
			_cust_auto_spin_pause = maxf(0.0, _cust_auto_spin_pause - delta)
		elif not _cust_is_dragging:
			_customize_preview_skel.rotate_y(delta * 0.45)
		_tick_customize_preview_cosmetics(delta)


func _exit_tree() -> void:
	if calib_voip_transmitter and is_instance_valid(calib_voip_transmitter):
		calib_voip_transmitter.stop_capture()


func _linear_to_db(lin: float) -> float:
	if lin <= 0.00001:
		return -80.0
	return 20.0 * (log(lin) / log(10.0))


func _process_mic_calibration(delta: float) -> void:
	if not is_instance_valid(calib_voip_transmitter) or not calib_has_audio_signal:
		return

	var thresh_db: float = calib_threshold_slider.value if calib_threshold_slider else -36.0
	var sens: float = calib_sens_slider.value if calib_sens_slider else 1.0
	var net := get_node_or_null("/root/NetworkManager")
	var auto_sens: bool = bool(net.local_settings.get("mic_auto_sensitivity", true)) if (net and net.get("local_settings") != null) else true
	calib_voip_transmitter.configure_mic_settings(thresh_db, sens, auto_sens)
	var current_db: float = calib_last_db
	var speech_prob: float = calib_last_speech_prob

	# Auto-calibration sampling on RNNoise-filtered + AGC-normalized dB floor
	if is_auto_calibrating:
		auto_calib_timer += delta
		auto_calib_samples.append(current_db)
		var remaining: float = maxf(0.0, 1.8 - auto_calib_timer)
		if calib_auto_status:
			calib_auto_status.text = "Sampling RNNoise floor... stay quiet (%.1fs)" % remaining
			calib_auto_status.add_theme_color_override("font_color", Color(0.84, 0.84, 0.84, 1.0))
		if auto_calib_timer >= 1.8:
			is_auto_calibrating = false
			if calib_auto_button:
				calib_auto_button.disabled = false
				calib_auto_button.text = "Re-Detect Background Noise"
			var peak_noise_db: float = -80.0
			for s in auto_calib_samples:
				if s > peak_noise_db:
					peak_noise_db = s
			# With RNNoise active, +7 dB above denoised floor rejects breathing/bleed cleanly
			var recommended_db: float = clampf(peak_noise_db + 7.0, -55.0, -15.0)
			if calib_threshold_slider:
				calib_threshold_slider.value = recommended_db
			_update_threshold_label(recommended_db)
			if calib_auto_status:
				calib_auto_status.text = "Calibrated! Gate set to %d dB (RNNoise floor: %d dB)" % [int(recommended_db), int(peak_noise_db)]
				calib_auto_status.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))

	# Discord-style meter: -60 dB to 0 dB mapped to 0% - 100%
	var pct: float = clampf((current_db + 60.0) / 60.0 * 100.0, 0.0, 100.0)
	if calib_progress_bar:
		calib_progress_bar.value = lerpf(calib_progress_bar.value, pct, delta * 20.0)

	if not style_transmitting:
		style_transmitting = StyleBoxFlat.new()
		style_transmitting.bg_color = Color(0.95, 0.95, 0.95, 0.96)
		style_transmitting.set_corner_radius_all(0)
	if not style_filtered:
		style_filtered = StyleBoxFlat.new()
		style_filtered.bg_color = Color(0.30, 0.30, 0.30, 0.85)
		style_filtered.set_corner_radius_all(0)

	var is_speaking: bool = (current_db >= thresh_db and speech_prob >= 0.15) or (current_db >= thresh_db + 6.0)
	if is_speaking:
		if calib_progress_bar:
			calib_progress_bar.add_theme_stylebox_override("fill", style_transmitting)
		if calib_meter_status:
			calib_meter_status.text = "Voice Active (%d dB | AI %.0f%%)" % [int(current_db), speech_prob * 100.0]
			calib_meter_status.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	else:
		if calib_progress_bar:
			calib_progress_bar.add_theme_stylebox_override("fill", style_filtered)
		if calib_meter_status:
			if current_db <= -55.0:
				calib_meter_status.text = "Silent (RNNoise Gate Closed)"
				calib_meter_status.add_theme_color_override("font_color", Color(0.56, 0.56, 0.56, 0.92))
			else:
				calib_meter_status.text = "Noise Suppressed (%d dB)" % int(current_db)
				calib_meter_status.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 0.96))


func _update_threshold_label(val: float) -> void:
	if not calib_threshold_val:
		return
	calib_threshold_val.text = "%d dB" % int(round(val))
	if val < -45.0:
		calib_threshold_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	elif val > -25.0:
		calib_threshold_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	else:
		calib_threshold_val.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))


func _update_sensitivity_label(val: float) -> void:
	if not calib_sens_val:
		return
	calib_sens_val.text = "%.1fx" % val
	if val < 0.85:
		calib_sens_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	elif val > 1.25:
		calib_sens_val.add_theme_color_override("font_color", Color(0.76, 0.76, 0.76, 1.0))
	else:
		calib_sens_val.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))


func _on_calibrate_mic_button_pressed() -> void:
	_open_mic_calibration_screen(false)


func _on_manual_adjust_button_pressed() -> void:
	if not sliders_vbox:
		return
	sliders_vbox.visible = not sliders_vbox.visible
	if manual_adjust_button:
		if sliders_vbox.visible:
			manual_adjust_button.text = "Hide Manual Adjustments"
		else:
			manual_adjust_button.text = "Show Manual Adjustments"


func _on_calib_threshold_changed(val: float) -> void:
	_update_threshold_label(val)


func _on_calib_sensitivity_changed(val: float) -> void:
	_update_sensitivity_label(val)


func _on_auto_calib_button_pressed() -> void:
	is_auto_calibrating = true
	auto_calib_timer = 0.0
	auto_calib_samples.clear()
	if calib_auto_button:
		calib_auto_button.disabled = true


func _on_save_calib_button_pressed() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.get("local_settings") != null:
		var th: float = calib_threshold_slider.value if calib_threshold_slider else -36.0
		var sens: float = calib_sens_slider.value if calib_sens_slider else 1.0
		var skip_again: bool = calib_dont_show_check.button_pressed if calib_dont_show_check else false
		net.local_settings["mic_threshold"] = th
		net.local_settings["mic_sensitivity"] = sens
		net.local_settings["mic_calibrated"] = true
		net.local_settings["skip_startup_mic_calib"] = skip_again
		net.save_local_settings()
	_close_mic_calibration_screen()
	if is_calib_opened_from_options:
		_on_options_pressed()
	else:
		_show_main_buttons()


# --- Auto-Update & Version Checking System ---

func _check_for_updates(manual: bool = false) -> void:
	if not update_checker:
		return
	is_manual_update_check = manual
	if manual and check_updates_button:
		check_updates_button.text = "Checking updates..."
		check_updates_button.disabled = true
	
	var headers: PackedStringArray = [
		"User-Agent: FamilyGameClient/%s" % CURRENT_GAME_VERSION,
		"Accept: application/vnd.github.v3+json"
	]
	var err := update_checker.request(GITHUB_RELEASES_URL, headers, HTTPClient.METHOD_GET)
	if err != OK:
		if manual and check_updates_button:
			check_updates_button.text = "Could not reach server"
			check_updates_button.disabled = false
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_instance_valid(check_updates_button):
					check_updates_button.text = "Check for Updates"
			)


func _on_update_checker_request_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if is_manual_update_check and check_updates_button:
			check_updates_button.text = "Update check failed"
			check_updates_button.disabled = false
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_instance_valid(check_updates_button):
					check_updates_button.text = "Check for Updates"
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

	if _is_remote_version_newer(remote_tag, CURRENT_GAME_VERSION):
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
			if check_updates_button:
				check_updates_button.text = "Update Available"
				check_updates_button.disabled = false
			_open_update_modal(remote_tag, target_url)
		else:
			if mic_calib_screen and mic_calib_screen.visible:
				# Deferred until user taps PROCEED and main buttons are shown
				pass
			else:
				_open_update_modal(remote_tag, target_url)
	else:
		if is_manual_update_check and check_updates_button:
			check_updates_button.text = "Up to date (%s)" % CURRENT_GAME_VERSION
			check_updates_button.disabled = false
			get_tree().create_timer(3.0).timeout.connect(func():
				if is_instance_valid(check_updates_button):
					check_updates_button.text = "Check for Updates"
			)


func _is_remote_version_newer(remote_tag: String, local_tag: String) -> bool:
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


func _open_update_modal(version_tag: String, download_url: String) -> void:
	pending_update_download_url = download_url
	pending_update_tag = version_tag
	if update_modal_version:
		update_modal_version.text = "New Version: %s" % version_tag
	if update_modal_desc:
		update_modal_desc.text = "A new update (%s) is available on GitHub with fixes and gameplay improvements.\nWould you like to download it now?" % version_tag
	if update_modal:
		update_modal.visible = true


func _close_update_modal() -> void:
	if update_modal:
		update_modal.visible = false


func _on_update_later_pressed() -> void:
	_close_update_modal()


func _on_update_download_pressed() -> void:
	if not pending_update_download_url.is_empty():
		OS.shell_open(pending_update_download_url)
	_close_update_modal()


func _on_check_updates_button_pressed() -> void:
	_check_for_updates(true)


# --- Plug-and-Play Custom Survivor Screen ---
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


func _setup_customize_buttons() -> void:
	if main_buttons_container and main_buttons_container.get_node_or_null("CustomizeButton") == null:
		var btn := Button.new()
		btn.name = "CustomizeButton"
		btn.text = "CUSTOMIZE"
		btn.custom_minimum_size = Vector2(0, 44)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(_open_customize_modal)
		main_buttons_container.add_child(btn)
		if options_button and options_button.get_parent() == main_buttons_container:
			main_buttons_container.move_child(btn, options_button.get_index())

	var right_actions := get_node_or_null("MobileMainLayout/SplitHBox/RightActions") as VBoxContainer
	if right_actions and right_actions.get_node_or_null("MobileCustomizeButton") == null:
		var m_btn := Button.new()
		m_btn.name = "MobileCustomizeButton"
		m_btn.text = "CUSTOMIZE"
		m_btn.custom_minimum_size = Vector2(0, 56)
		m_btn.focus_mode = Control.FOCUS_NONE
		m_btn.add_theme_font_size_override("font_size", 20)
		m_btn.pressed.connect(_open_customize_modal)
		right_actions.add_child(m_btn)
		if mobile_options_button and mobile_options_button.get_parent() == right_actions:
			right_actions.move_child(m_btn, mobile_options_button.get_index())

	var lobby_btns := get_node_or_null("CenterContainer/VBoxContainer/LobbyPanel/LobbyButtonsBox") as VBoxContainer
	if lobby_btns and lobby_btns.find_child("LobbyCustomizeButton", true, false) == null:
		var l_btn := Button.new()
		l_btn.name = "LobbyCustomizeButton"
		l_btn.text = "CUSTOMIZE SURVIVOR"
		l_btn.custom_minimum_size = Vector2(0, 40)
		l_btn.focus_mode = Control.FOCUS_NONE
		l_btn.pressed.connect(_open_customize_modal)
		lobby_btns.add_child(l_btn)
		if match_settings_button and match_settings_button.get_parent() == lobby_btns:
			lobby_btns.move_child(l_btn, match_settings_button.get_index())


func _open_customize_modal() -> void:
	_open_customize_slots_hub()


func _open_customize_slots_hub() -> void:
	_dismiss_delete_avatar_confirm_popup()
	if _customize_modal and is_instance_valid(_customize_modal):
		if _customize_modal.get_parent():
			_customize_modal.get_parent().remove_child(_customize_modal)
		_customize_modal.queue_free()
		_customize_modal = null
	_customize_preview_root = null
	_customize_preview_skel = null

	var is_mobile := _is_mobile_platform()
	_customize_modal = ColorRect.new()
	_customize_modal.name = "CustomizeModal"
	_customize_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_customize_modal.color = Color(0.0, 0.0, 0.0, 0.82)
	add_child(_customize_modal)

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

	var save_mgr := get_node_or_null("/root/SaveManager")
	var slots: Array = save_mgr.get_saved_avatars() if (save_mgr and save_mgr.has_method("get_saved_avatars")) else [null, null, null]
	var active_slot: int = save_mgr.get_active_avatar_slot() if (save_mgr and save_mgr.has_method("get_active_avatar_slot")) else 0

	var sil_mat := StandardMaterial3D.new()
	sil_mat.albedo_color = Color(0.22, 0.22, 0.22)
	sil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	for i in range(3):
		var slot_data = slots[i] if i < slots.size() else null
		var is_empty := not (slot_data is Dictionary)
		var is_active := (not is_empty) and (i == active_slot)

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
			var sil_skel = RETRO_SKELETON_SCRIPT.create_character("Custom", { "gender": 0, "hair_style": 0, "top_style": 0, "accessory": 0 })
			sil_skel.rotation.y = PI
			_apply_silhouette_material(sil_skel, sil_mat)
			vp.add_child(sil_skel)
		else:
			var av_dict: Dictionary = slot_data.get("avatar", {})
			var fig_skel = RETRO_SKELETON_SCRIPT.create_character("Custom", av_dict)
			fig_skel.rotation.y = PI
			vp.add_child(fig_skel)

		var slot_idx := i
		var btn_row := HBoxContainer.new()
		btn_row.add_theme_constant_override("separation", 8)
		s_vbox.add_child(btn_row)

		var btn_h := 54 if is_mobile else 36
		var btn_sz := 18 if is_mobile else 13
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
				_rebuild_customize_modal()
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
					var net := get_node_or_null("/root/NetworkManager")
					if net and net.has_method("request_set_avatar") and slot_data.get("avatar") is Dictionary:
						net.request_set_avatar(slot_data["avatar"])
					_open_customize_slots_hub()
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
				_rebuild_customize_modal()
			)
			btn_row.add_child(edit_btn)

			var slot_name := str(slot_data.get("name", "Survivor %d" % (slot_idx + 1)))
			var del_btn := Button.new()
			del_btn.name = "DeleteSlotButton_%d" % slot_idx
			del_btn.text = "DEL"
			del_btn.custom_minimum_size = Vector2(76 if is_mobile else 52, btn_h)
			del_btn.focus_mode = Control.FOCUS_NONE
			del_btn.add_theme_font_size_override("font_size", btn_sz)
			del_btn.pressed.connect(func() -> void:
				_show_delete_avatar_confirm_popup(slot_idx, slot_name)
			)
			btn_row.add_child(del_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size.y = 54 if is_mobile else 38
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 19 if is_mobile else 14)
	close_btn.pressed.connect(func() -> void:
		_dismiss_delete_avatar_confirm_popup()
		if _customize_modal and is_instance_valid(_customize_modal):
			_customize_modal.queue_free()
		_customize_modal = null
	)
	vbox.add_child(close_btn)


func _dismiss_delete_avatar_confirm_popup() -> void:
	if _avatar_delete_confirm_popup and is_instance_valid(_avatar_delete_confirm_popup):
		if _avatar_delete_confirm_popup.get_parent():
			_avatar_delete_confirm_popup.get_parent().remove_child(_avatar_delete_confirm_popup)
		_avatar_delete_confirm_popup.queue_free()
	_avatar_delete_confirm_popup = null


func _show_delete_avatar_confirm_popup(slot_idx: int, slot_name: String) -> void:
	_dismiss_delete_avatar_confirm_popup()
	var is_mobile := _is_mobile_platform()

	var scrim := ColorRect.new()
	scrim.name = "AvatarDeleteConfirmPopup"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = Color(0.0, 0.0, 0.0, 0.72)
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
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

	var btn_h := 58 if is_mobile else 40
	var btn_sz := 18 if is_mobile else 14

	var cancel_btn := Button.new()
	cancel_btn.name = "CancelDeleteButton"
	cancel_btn.text = "CANCEL"
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.custom_minimum_size = Vector2(0, btn_h)
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.add_theme_font_size_override("font_size", btn_sz)
	_style_bw_inverted_button(cancel_btn, false, 14, 8)
	cancel_btn.pressed.connect(_dismiss_delete_avatar_confirm_popup)
	btn_row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.name = "ConfirmDeleteButton"
	confirm_btn.text = "DELETE"
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.custom_minimum_size = Vector2(0, btn_h)
	confirm_btn.focus_mode = Control.FOCUS_NONE
	confirm_btn.add_theme_font_size_override("font_size", btn_sz)
	var del_sb := _make_horror_box(Color(0.36, 0.08, 0.08, 0.96), Color(0.96, 0.96, 0.96, 0.85), 1, 14, 8)
	var del_hover := _make_horror_box(Color(0.56, 0.12, 0.12, 0.98), Color(1.0, 1.0, 1.0, 1.0), 1, 14, 8)
	var del_press := _make_horror_box(Color(0.70, 0.16, 0.16, 1.0), Color(1.0, 1.0, 1.0, 1.0), 1, 14, 8)
	confirm_btn.add_theme_stylebox_override("normal", del_sb)
	confirm_btn.add_theme_stylebox_override("hover", del_hover)
	confirm_btn.add_theme_stylebox_override("pressed", del_press)
	confirm_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	confirm_btn.add_theme_color_override("font_color", Color(0.98, 0.98, 0.98, 1.0))
	confirm_btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	confirm_btn.pressed.connect(func() -> void:
		var save_mgr_ref := get_node_or_null("/root/SaveManager")
		if save_mgr_ref and save_mgr_ref.has_method("delete_avatar_slot"):
			save_mgr_ref.delete_avatar_slot(slot_idx)
		_dismiss_delete_avatar_confirm_popup()
		_open_customize_slots_hub()
		if lobby_panel and lobby_panel.visible:
			_update_lobby_ui()
	)
	btn_row.add_child(confirm_btn)


func _apply_silhouette_material(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		node.material_override = mat
	for c in node.get_children():
		_apply_silhouette_material(c, mat)


func _rebuild_customize_modal() -> void:
	_dismiss_delete_avatar_confirm_popup()
	if _customize_modal and is_instance_valid(_customize_modal):
		_customize_modal.queue_free()
		_customize_modal = null

	var is_mobile := _is_mobile_platform()
	_customize_modal = ColorRect.new()
	_customize_modal.name = "CustomizeModal"
	_customize_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_customize_modal.color = Color(0.0, 0.0, 0.0, 0.80)
	add_child(_customize_modal)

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
	_refresh_customize_preview()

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
			_set_cust_preview_light_mode(mode_val)
		)
		light_row.add_child(lm_btn)
		_cust_preview_light_btns[lm] = lm_btn
	left_col.add_child(light_row)
	_set_cust_preview_light_mode(_cust_preview_light_mode)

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
	rand_btn.pressed.connect(_on_customize_randomize_pressed)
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
		tb.pressed.connect(func() -> void: _select_customize_tab(tk))
		tab_bar.add_child(tb)
		_cust_tab_buttons[tk] = tb

	_cust_appearance_rows.clear()
	_cust_outfit_rows.clear()
	_cust_rgb_boxes.clear()

	var lbl_w := 175 if is_mobile else 130
	var row_h := 50 if is_mobile else 36
	var text_sz := 17 if is_mobile else 13

	_cust_appearance_rows.append(_add_cust_stepper_row(right_col, "Body:", CUSTOMIZE_GENDER_NAMES, int(_draft_avatar.get("gender", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["gender"] = idx
		if idx == 1:
			_draft_avatar["hair_style"] = 2  # Default female to Long hair
			_rebuild_customize_modal()
		elif idx == 0 and int(_draft_avatar.get("hair_style", 0)) == 2:
			_draft_avatar["hair_style"] = 0  # Default male back to Short hair
			_rebuild_customize_modal()
		else:
			_refresh_customize_preview()
	))
	var sc_idx := _find_color_index(str(_draft_avatar.get("skin_color", CUSTOMIZE_SKIN_COLORS[clampi(int(_draft_avatar.get("skin", 1)), 0, 4)])), CUSTOMIZE_SKIN_COLORS)
	_cust_appearance_rows.append(_add_cust_color_row(right_col, "Skin Tone:", "skin_color", CUSTOMIZE_SKIN_NAMES, CUSTOMIZE_SKIN_COLORS, sc_idx, lbl_w, row_h, text_sz, _cust_appearance_rows))
	_cust_appearance_rows.append(_add_cust_stepper_row(right_col, "Face:", CUSTOMIZE_FACE_NAMES, int(_draft_avatar.get("face_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["face_style"] = idx
		_refresh_customize_preview()
	))
	_cust_appearance_rows.append(_add_cust_stepper_row(right_col, "Hair:", CUSTOMIZE_HAIR_NAMES, int(_draft_avatar.get("hair_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["hair_style"] = idx
		_refresh_customize_preview()
	))
	var hc_idx := _find_color_index(str(_draft_avatar.get("hair_color", "#1c1c21")), CUSTOMIZE_HAIR_COLORS)
	_cust_appearance_rows.append(_add_cust_color_row(right_col, "Hair Color:", "hair_color", CUSTOMIZE_HAIR_COLOR_NAMES, CUSTOMIZE_HAIR_COLORS, hc_idx, lbl_w, row_h, text_sz, _cust_appearance_rows))

	_cust_outfit_rows.append(_add_cust_stepper_row(right_col, "Top Style:", CUSTOMIZE_TOP_NAMES, int(_draft_avatar.get("top_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["top_style"] = idx
		_refresh_customize_preview()
	))
	var tc_idx := _find_color_index(str(_draft_avatar.get("top_color", "#24344d")), CUSTOMIZE_TOP_COLORS)
	_cust_outfit_rows.append(_add_cust_color_row(right_col, "Top Color:", "top_color", CUSTOMIZE_TOP_COLOR_NAMES, CUSTOMIZE_TOP_COLORS, tc_idx, lbl_w, row_h, text_sz, _cust_outfit_rows))
	var pc_idx := _find_color_index(str(_draft_avatar.get("pants_color", "#1c2438")), CUSTOMIZE_PANTS_COLORS)
	_cust_outfit_rows.append(_add_cust_color_row(right_col, "Pants Color:", "pants_color", CUSTOMIZE_PANTS_COLOR_NAMES, CUSTOMIZE_PANTS_COLORS, pc_idx, lbl_w, row_h, text_sz, _cust_outfit_rows))
	_cust_outfit_rows.append(_add_cust_stepper_row(right_col, "Shoes:", CUSTOMIZE_SHOES_NAMES, int(_draft_avatar.get("shoes_style", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["shoes_style"] = idx
		_refresh_customize_preview()
	))
	_cust_outfit_rows.append(_add_cust_stepper_row(right_col, "Accessory:", CUSTOMIZE_ACCESSORY_NAMES, int(_draft_avatar.get("accessory", 0)), lbl_w, row_h, text_sz, func(idx: int) -> void:
		_draft_avatar["accessory"] = idx
		_refresh_customize_preview()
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
	cancel_btn.pressed.connect(_open_customize_slots_hub)
	action_row.add_child(cancel_btn)

	var save_btn := Button.new()
	save_btn.text = "SAVE & EXIT"
	save_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_btn.custom_minimum_size.y = 50 if is_mobile else 40
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.add_theme_font_size_override("font_size", text_sz)
	save_btn.pressed.connect(_save_and_close_customize_modal)
	_style_bw_inverted_button(save_btn, true, 16, 8)
	action_row.add_child(save_btn)

	_select_customize_tab(_active_customize_tab)


func _find_color_index(hex_str: String, palette: Array) -> int:
	var norm := hex_str.to_lower()
	for i in range(palette.size()):
		if str(palette[i]).to_lower() == norm:
			return i
	return palette.size()


func _add_cust_stepper_row(parent: VBoxContainer, label_txt: String, options: Array, init_idx: int, lbl_w: int, row_h: int, text_sz: int, on_change: Callable) -> HBoxContainer:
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
	_sync_segmented_row(row, opt, options, false)
	_style_options_row(row, lbl_w, row_h, text_sz)
	if _is_mobile_platform():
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


func _add_cust_color_row(parent: VBoxContainer, label_txt: String, key: String, names: Array, hexes: Array, init_idx: int, lbl_w: int, row_h: int, text_sz: int, tab_rows: Array[Control]) -> HBoxContainer:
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
		_refresh_customize_preview()
	for sl in sliders:
		sl.value_changed.connect(apply_rgb)

	var is_custom_init := (init_idx >= hexes.size())
	var preset_idx := clampi(init_idx, 0, hexes.size() - 1)
	var row := _add_cust_stepper_row(parent, label_txt, names, preset_idx, lbl_w, row_h, text_sz, func(idx: int) -> void:
		var hex_val := str(hexes[clampi(idx, 0, hexes.size() - 1)])
		_draft_avatar[key] = hex_val
		if key == "skin_color":
			_draft_avatar["skin"] = clampi(idx, 0, CUSTOMIZE_SKIN_NAMES.size() - 1)
		var pc := Color.from_string(hex_val, Color.WHITE)
		for ci in range(3):
			sliders[ci].set_block_signals(true)
			sliders[ci].value = [pc.r, pc.g, pc.b][ci]
			sliders[ci].set_block_signals(false)
		_refresh_customize_preview()
	)

	# Visible RGB toggle button right on the row so players can immediately open RGB sliders
	var rgb_btn := Button.new()
	rgb_btn.name = "RgbToggleBtn"
	rgb_btn.text = "RGB"
	rgb_btn.toggle_mode = true
	rgb_btn.button_pressed = is_custom_init
	rgb_btn.focus_mode = Control.FOCUS_NONE
	rgb_btn.custom_minimum_size = Vector2(64 if _is_mobile_platform() else 50, row_h)
	rgb_btn.add_theme_font_size_override("font_size", text_sz - 1)
	var style_rgb_btn := func(active: bool) -> void:
		_style_bw_inverted_button(rgb_btn, active, 10, 6)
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


func _select_customize_tab(tab_key: String) -> void:
	if tab_key != "APPEARANCE" and tab_key != "OUTFIT":
		tab_key = "APPEARANCE"
	_active_customize_tab = tab_key
	var show_app := (tab_key == "APPEARANCE")
	var show_out := (tab_key == "OUTFIT")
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
		var is_sel := (str(k) == tab_key)
		_style_bw_inverted_button(btn, is_sel, 12, 6)


func _refresh_customize_preview() -> void:
	if not _customize_preview_root or not is_instance_valid(_customize_preview_root):
		return
	var prev_yaw := _customize_preview_skel.rotation.y if (_customize_preview_skel and is_instance_valid(_customize_preview_skel)) else PI
	for c in _customize_preview_root.get_children():
		c.queue_free()
	_customize_preview_skel = RETRO_SKELETON_SCRIPT.create_character("Custom", _draft_avatar)
	_customize_preview_skel.rotation.y = prev_yaw
	_customize_preview_root.add_child(_customize_preview_skel)
	if _cust_preview_light_mode == "DARK" and _customize_preview_skel.has_method("set_phosphor_charge"):
		_customize_preview_skel.call("set_phosphor_charge", 0.95)


func _set_cust_preview_light_mode(mode: String) -> void:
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
			_style_bw_inverted_button(btn, str(k) == mode, 12, 4)


func _tick_customize_preview_cosmetics(delta: float) -> void:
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
	var shoes_st := int(_draft_avatar.get("shoes_style", 0))
	var acc_st := int(_draft_avatar.get("accessory", 0))
	var demo_speed := 4.8 if (shoes_st == 1 or acc_st in [18, 21]) else 0.0
	if demo_speed > 0.0 and "walk_cycle" in _customize_preview_skel:
		_customize_preview_skel.walk_cycle += delta * 7.0
	var demo_voip := 0.45 + 0.45 * absf(sin(_cust_preview_t * 4.5))
	var demo_prox := 0.35 if acc_st == 22 else 0.0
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


func _on_customize_randomize_pressed() -> void:
	# Lock randomization to the currently chosen gender
	var cur_gender: int = int(_draft_avatar.get("gender", 0))
	_draft_avatar["gender"] = cur_gender
	var s_idx := randi() % CUSTOMIZE_SKIN_NAMES.size()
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
	_rebuild_customize_modal()


func _save_and_close_customize_modal() -> void:
	var save_mgr := get_node_or_null("/root/SaveManager")
	var final_name := _cust_name_edit.text if (_cust_name_edit and is_instance_valid(_cust_name_edit)) else _draft_slot_name
	if save_mgr and save_mgr.has_method("save_avatar_slot"):
		save_mgr.save_avatar_slot(_editing_slot_idx, final_name, _draft_avatar)
	elif save_mgr and save_mgr.has_method("set_custom_avatar"):
		save_mgr.set_custom_avatar(_draft_avatar)
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("request_set_avatar"):
		net.request_set_avatar(_draft_avatar)
	_open_customize_slots_hub()
