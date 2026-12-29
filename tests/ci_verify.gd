extends SceneTree

## Headless CI verification script for the Family Godot 4.7.2 project.
## Run with:
##   GODOT_MCP_RUNTIME=0 godot --headless --path . --script res://tests/ci_verify.gd

const STANDALONE_SCENES: Array[String] = [
	"res://scenes/player.tscn",
	"res://scenes/mobile_controls.tscn",
	"res://scenes/door.tscn",
	"res://scenes/window.tscn",
	"res://scenes/pocong.tscn",
	"res://scenes/pontianak.tscn",
]

const REQUIRED_ESCAPE_ITEMS: Array[String] = [
	"key_grille_living",
	"key_grille_guest",
	"key_grille_porch",
	"key_grille_garage",
	"key_grille_kitchen",
	"bolt_cutter",
	"crowbar",
	"gate_fuse",
	"key_front_gate",
	"key_back_gate",
	"car_battery",
	"spark_plug",
	"petrol_can",
	"air_gun",
	"car_key",
	"well_crank",
]

const LOOT_STRESS_ROLLS: int = 25

const INDOOR_GRILLE_KEYS: Array[String] = [
	"key_grille_living",
	"key_grille_guest",
	"key_grille_porch",
	"key_grille_garage",
	"key_grille_kitchen",
]

const BULKY_ESCAPE_ITEMS: Array[String] = [
	"bolt_cutter",
	"crowbar",
	"car_battery",
	"petrol_can",
]

const FLASHLIGHT_MODES: Array[String] = [
	"normal",
	"battery",
	"crank",
	"lantern",
	"uv",
]

class TestActor extends Node3D:
	var carried_item_id: String = ""
	var active_slot: int = 1
	var life_state: int = 0
	var noise_impulse: float = 0.0
	var noise_level: float = 0.0
	var hold_interact: bool = false
	var is_hiding: bool = false
	var hide_mode: int = 0
	var hiding_spot: Node = null
	var crouching: bool = false

	func consume_carried_item() -> void:
		carried_item_id = ""

	func is_interact_held() -> bool:
		return hold_interact

	func play_door_reach_anim(_r: bool = false) -> void:
		pass

	func show_hotbar_feedback(_m: String = "") -> void:
		pass

	func show_hint_notice(_m: String = "") -> void:
		pass

	func set_action_progress(_a: bool = false, _p: float = 0.0) -> void:
		pass

	func set_pouring_animation(_a: bool = false) -> void:
		pass


const RENDER_SIGNALING_URL: String = "wss://family-server-srkg.onrender.com"
const LAN_LOOPBACK_PORT: int = 18910
const LAN_NM_TEST_PORT: int = 18911

var _failures: Array[String] = []
var _phase: int = 0
var _wait_frames: int = 0
var _main_inst: Node3D = null
var _test_actor: TestActor = null
var _attic_hatch: Node3D = null

var _net_timer: float = 0.0
var _lan_server: ENetMultiplayerPeer = null
var _lan_client: ENetMultiplayerPeer = null
var _lan_ping_sent: bool = false

var _sig_host: Node = null
var _sig_client: Node = null
var _rtc_host: WebRTCMultiplayerPeer = null
var _rtc_client: WebRTCMultiplayerPeer = null
var _pc_host: WebRTCPeerConnection = null
var _pc_client: WebRTCPeerConnection = null
var _render_room_code: String = ""
var _render_err: String = ""
var _render_ws_opened: bool = false


func _init() -> void:
	print("[CI] Starting Family headless verification...")


func _physics_process(_delta: float) -> bool:
	if _wait_frames > 0:
		_wait_frames -= 1
	return false


func _process(delta: float) -> bool:
	match _phase:
		0:
			_check_all_scripts()
			_check_all_scenes()
			_check_core_invariants()
			_check_mobile_view_mode()
			_start_escape_routes_check()
			_phase = 1
			_wait_frames = 2
			return false
		1:
			if _wait_frames > 0:
				return false
			_run_escape_routes_stage1()
			if _attic_hatch != null and is_instance_valid(_attic_hatch):
				_phase = 2
				_wait_frames = 2
				return false
			_cleanup_world_nodes()
			_start_phase3_voice_and_lan()
			return false
		2:
			if _wait_frames > 0:
				return false
			_run_escape_routes_stage2()
			_cleanup_world_nodes()
			_start_phase3_voice_and_lan()
			return false
		3:
			return _step_phase3_lan_loopback(delta)
		4:
			return _step_phase4_render_webrtc(delta)
		5:
			return _step_phase5_local_webrtc_fallback(delta)
	return true


func _cleanup_world_nodes() -> void:
	if _test_actor != null and is_instance_valid(_test_actor):
		if _test_actor.get_parent() != null:
			_test_actor.get_parent().remove_child(_test_actor)
		_test_actor.free()
		_test_actor = null
	if _main_inst != null and is_instance_valid(_main_inst):
		if _main_inst.get_parent() != null:
			_main_inst.get_parent().remove_child(_main_inst)
		_main_inst.free()
		_main_inst = null


func _cleanup_lan_peers() -> void:
	if _lan_client != null:
		_lan_client.close()
		_lan_client = null
	if _lan_server != null:
		_lan_server.close()
		_lan_server = null


func _cleanup_webrtc_peers() -> void:
	if _sig_client != null and is_instance_valid(_sig_client):
		_sig_client.call("disconnect_from_server")
		if _sig_client.get_parent() != null:
			_sig_client.get_parent().remove_child(_sig_client)
		_sig_client.free()
	_sig_client = null
	if _sig_host != null and is_instance_valid(_sig_host):
		_sig_host.call("disconnect_from_server")
		if _sig_host.get_parent() != null:
			_sig_host.get_parent().remove_child(_sig_host)
		_sig_host.free()
	_sig_host = null
	if _pc_client != null:
		_pc_client.close()
		_pc_client = null
	if _pc_host != null:
		_pc_host.close()
		_pc_host = null
	if _rtc_client != null:
		_rtc_client.close()
		_rtc_client = null
	if _rtc_host != null:
		_rtc_host.close()
		_rtc_host = null


func _finish_and_quit() -> void:
	_cleanup_world_nodes()
	_cleanup_lan_peers()
	_cleanup_webrtc_peers()

	_phase = 99
	if _failures.is_empty():
		print("[CI] PASS: All script, scene, invariant, mobile-mode, loot, enemy, physics, hiding, day-reset, escape-route, voice, LAN, and online WebRTC checks succeeded.")
		quit(0)
	else:
		print("[CI] FAIL: %d error(s) detected:" % _failures.size())
		for msg in _failures:
			printerr("  - %s" % msg)
		quit(1)


func _collect_files_recursive(dir_path: String, ext: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		_failures.append("Could not open directory: %s" % dir_path)
		return
	da.list_dir_begin()
	var entry := da.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var full := dir_path.path_join(entry)
			if da.current_is_dir():
				_collect_files_recursive(full, ext, out)
			elif entry.to_lower().ends_with(ext):
				out.append(full)
		entry = da.get_next()
	da.list_dir_end()


func _check_all_scripts() -> void:
	var scripts: Array[String] = []
	_collect_files_recursive("res://scripts", ".gd", scripts)
	scripts.sort()
	print("[CI] Checking %d script(s) under res://scripts/..." % scripts.size())
	if scripts.is_empty():
		_failures.append("No .gd files found under res://scripts/")
		return

	var ok_count := 0
	for path in scripts:
		var res: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if res == null or not (res is Script):
			_failures.append("Failed to load script: %s" % path)
		else:
			ok_count += 1
	print("[CI] Scripts loaded: %d / %d" % [ok_count, scripts.size()])


func _check_all_scenes() -> void:
	var scenes: Array[String] = []
	_collect_files_recursive("res://scenes", ".tscn", scenes)
	scenes.sort()
	print("[CI] Checking %d scene(s) under res://scenes/..." % scenes.size())
	if scenes.is_empty():
		_failures.append("No .tscn files found under res://scenes/")
		return

	var ok_count := 0
	for path in scenes:
		var res: Resource = ResourceLoader.load(path)
		if res == null or not (res is PackedScene):
			_failures.append("Failed to load scene: %s" % path)
			continue
		var ps := res as PackedScene
		if not ps.can_instantiate():
			_failures.append("Scene cannot instantiate: %s" % path)
			continue
		ok_count += 1

		if path in STANDALONE_SCENES:
			var inst: Node = ps.instantiate()
			if inst == null:
				_failures.append("Scene instantiate() returned null: %s" % path)
			else:
				inst.free()
	print("[CI] Scenes verified: %d / %d (standalone instantiated: %d)" % [ok_count, scenes.size(), STANDALONE_SCENES.size()])


func _get_expected_escape_items(main_consts: Dictionary, report_missing_baseline: bool = true) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	var has_labels := main_consts.has("ESCAPE_ITEM_LABELS") and (main_consts["ESCAPE_ITEM_LABELS"] is Dictionary)
	if not has_labels:
		if report_missing_baseline:
			_failures.append("main.gd is missing Dictionary constant ESCAPE_ITEM_LABELS")
		for req_id in REQUIRED_ESCAPE_ITEMS:
			out.append(req_id)
		out.sort()
		return out

	var labels: Dictionary = main_consts["ESCAPE_ITEM_LABELS"]
	for raw_key in labels.keys():
		var item_id := str(raw_key)
		if item_id.is_empty() or item_id == "sanity_pills":
			continue
		if not seen.has(item_id):
			seen[item_id] = true
			out.append(item_id)

	for req_id in REQUIRED_ESCAPE_ITEMS:
		if not seen.has(req_id):
			if report_missing_baseline:
				_failures.append("main.gd ESCAPE_ITEM_LABELS missing baseline escape item: %s" % req_id)
			seen[req_id] = true
			out.append(req_id)

	out.sort()
	return out


func _check_core_invariants() -> void:
	print("[CI] Checking core game invariants...")

	# 0. Main script constants (auto-detected escape items & sanity pill bounds)
	var expected_escape_items: Array[String] = []
	var main_scr := ResourceLoader.load("res://scripts/main.gd") as Script
	if main_scr == null:
		_failures.append("Could not load res://scripts/main.gd for invariant checks")
		for req_id in REQUIRED_ESCAPE_ITEMS:
			expected_escape_items.append(req_id)
		expected_escape_items.sort()
	else:
		var main_consts: Dictionary = main_scr.get_script_constant_map()
		expected_escape_items = _get_expected_escape_items(main_consts, true)
		if not main_consts.has("SANITY_PILLS_MIN") or not main_consts.has("SANITY_PILLS_MAX"):
			_failures.append("main.gd is missing SANITY_PILLS_MIN / SANITY_PILLS_MAX constants")
		else:
			var p_min := int(main_consts["SANITY_PILLS_MIN"])
			var p_max := int(main_consts["SANITY_PILLS_MAX"])
			if p_min < 1 or p_min > p_max:
				_failures.append("main.gd SANITY_PILLS_MIN/MAX invalid: %d..%d" % [p_min, p_max])

	# 1. Player item constants
	var player_scr := ResourceLoader.load("res://scripts/player.gd") as Script
	if player_scr == null:
		_failures.append("Could not load res://scripts/player.gd for invariant checks")
	else:
		var p_consts: Dictionary = player_scr.get_script_constant_map()
		if not p_consts.has("ITEM_DISPLAY_NAMES") or not (p_consts["ITEM_DISPLAY_NAMES"] is Dictionary):
			_failures.append("player.gd is missing Dictionary constant ITEM_DISPLAY_NAMES")
		else:
			var item_names: Dictionary = p_consts["ITEM_DISPLAY_NAMES"]
			for item_id in expected_escape_items:
				if not item_names.has(item_id):
					_failures.append("player.gd ITEM_DISPLAY_NAMES missing escape item: %s" % item_id)

		if not p_consts.has("SELF_USABLE_ITEMS"):
			_failures.append("player.gd is missing constant SELF_USABLE_ITEMS")
		else:
			var self_usable = p_consts["SELF_USABLE_ITEMS"]
			if not ("sanity_pills" in self_usable):
				_failures.append("player.gd SELF_USABLE_ITEMS missing 'sanity_pills'")

	# 2. Main menu version constant
	var menu_scr := ResourceLoader.load("res://scripts/main_menu.gd") as Script
	if menu_scr == null:
		_failures.append("Could not load res://scripts/main_menu.gd for invariant checks")
	else:
		var m_consts: Dictionary = menu_scr.get_script_constant_map()
		if not m_consts.has("CURRENT_GAME_VERSION"):
			_failures.append("main_menu.gd is missing constant CURRENT_GAME_VERSION")
		else:
			var ver: String = str(m_consts["CURRENT_GAME_VERSION"])
			if ver.is_empty() or not ver.begins_with("v"):
				_failures.append("main_menu.gd CURRENT_GAME_VERSION invalid: '%s'" % ver)
			else:
				print("[CI] Detected CURRENT_GAME_VERSION = %s" % ver)

	# 3. ItemModels flashlight variants
	var models_scr := ResourceLoader.load("res://scripts/item_models.gd") as Script
	if models_scr == null:
		_failures.append("Could not load res://scripts/item_models.gd for invariant checks")
	else:
		for mode in FLASHLIGHT_MODES:
			var item_node = models_scr.call("create_item", mode)
			if item_node == null or not (item_node is Node3D):
				_failures.append("item_models.gd create_item('%s') did not return Node3D" % mode)
			else:
				(item_node as Node3D).free()

	# 4. Export presets check
	if not FileAccess.file_exists("res://export_presets.cfg"):
		_failures.append("Missing res://export_presets.cfg")
	else:
		var presets_txt := FileAccess.get_file_as_string("res://export_presets.cfg")
		if not presets_txt.contains('name="Android"'):
			_failures.append('export_presets.cfg missing name="Android" preset')
		if not presets_txt.contains('name="Windows Desktop"'):
			_failures.append('export_presets.cfg missing name="Windows Desktop" preset')

	_check_branding_and_intro_logo()


func _check_branding_and_intro_logo() -> void:
	var png_specs := {
		"res://assets/branding/family_logo_master.png": Vector2i(1024, 1024),
		"res://assets/branding/family_icon.png": Vector2i(512, 512),
		"res://assets/branding/android_icon_192.png": Vector2i(192, 192),
		"res://assets/branding/android_adaptive_fg_432.png": Vector2i(432, 432),
		"res://assets/branding/android_adaptive_bg_432.png": Vector2i(432, 432),
		"res://assets/branding/boot_splash.png": Vector2i(1280, 720),
	}
	for path_var in png_specs.keys():
		var path_str: String = str(path_var)
		var want_sz: Vector2i = png_specs[path_var]
		if not FileAccess.file_exists(path_str):
			_failures.append("Missing branding PNG: %s" % path_str)
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(path_str))
		if img == null or img.is_empty():
			_failures.append("Failed to load branding PNG: %s" % path_str)
			continue
		if img.get_width() != want_sz.x or img.get_height() != want_sz.y:
			_failures.append("Branding PNG %s size %dx%d != expected %dx%d" % [path_str, img.get_width(), img.get_height(), want_sz.x, want_sz.y])
		if path_str.ends_with("android_adaptive_fg_432.png"):
			var corner_a := img.get_pixel(4, 4).a
			var center_a := img.get_pixel(216, 216).a
			if corner_a >= 0.05:
				_failures.append("android_adaptive_fg_432.png corner pixel alpha %.2f not transparent" % corner_a)
			if center_a <= 0.90:
				_failures.append("android_adaptive_fg_432.png center pixel alpha %.2f not opaque" % center_a)

	var ico_path := "res://assets/branding/family_icon.ico"
	if not FileAccess.file_exists(ico_path):
		_failures.append("Missing Windows icon: %s" % ico_path)
	else:
		var ico_bytes := FileAccess.get_file_as_bytes(ico_path)
		if ico_bytes.size() < 22 or ico_bytes[0] != 0 or ico_bytes[1] != 0 or ico_bytes[2] != 1 or ico_bytes[3] != 0:
			_failures.append("family_icon.ico has invalid Windows ICO header")
		else:
			var ico_count := int(ico_bytes[4]) | (int(ico_bytes[5]) << 8)
			if ico_count < 5:
				_failures.append("family_icon.ico has only %d icon entries (expected >= 5)" % ico_count)

	if str(ProjectSettings.get_setting("application/config/icon", "")) != "res://assets/branding/family_icon.png":
		_failures.append("project.godot application/config/icon not wired to family_icon.png")
	if str(ProjectSettings.get_setting("application/config/windows_native_icon", "")) != "res://assets/branding/family_icon.ico":
		_failures.append("project.godot application/config/windows_native_icon not wired to family_icon.ico")
	if str(ProjectSettings.get_setting("application/boot_splash/image", "")) != "res://assets/branding/boot_splash.png":
		_failures.append("project.godot application/boot_splash/image not wired to boot_splash.png")
	if not bool(ProjectSettings.get_setting("application/boot_splash/show_image", false)):
		_failures.append("project.godot application/boot_splash/show_image must be true")

	var presets_txt := FileAccess.get_file_as_string("res://export_presets.cfg")
	for req_line: String in [
		'launcher_icons/main_192x192="res://assets/branding/android_icon_192.png"',
		'launcher_icons/adaptive_foreground_432x432="res://assets/branding/android_adaptive_fg_432.png"',
		'launcher_icons/adaptive_background_432x432="res://assets/branding/android_adaptive_bg_432.png"',
		'application/modify_resources=true',
		'application/icon="res://assets/branding/family_icon.ico"',
	]:
		if not presets_txt.contains(req_line):
			_failures.append("export_presets.cfg missing expected branding entry: %s" % req_line)

	var intro_scr := ResourceLoader.load("res://scripts/menu/intro_logo_overlay.gd") as Script
	if intro_scr == null:
		_failures.append("Could not load res://scripts/menu/intro_logo_overlay.gd")
		return
	intro_scr.call("reset_session_flag")
	var overlay := intro_scr.new() as CanvasLayer
	if overlay == null:
		_failures.append("IntroLogoOverlay failed to instantiate")
		return
	root.add_child(overlay)
	var logo_rect := overlay.find_child("IntroLogoTexture", true, false) as TextureRect
	if logo_rect == null or logo_rect.texture == null:
		_failures.append("IntroLogoOverlay missing loaded IntroLogoTexture")
	overlay.call("dismiss", true)
	if not bool(intro_scr.call("has_played_session")):
		_failures.append("IntroLogoOverlay.dismiss() did not set session flag")
	intro_scr.call("reset_session_flag")
	print("[CI] Branding & intro logo verified (7 assets, multi-res ICO, Android adaptive alpha, project/export wiring, IntroLogoOverlay).")


func _collect_label_texts(node: Node, out: Array[String]) -> void:
	if node is Label:
		out.append((node as Label).text)
	for child in node.get_children():
		_collect_label_texts(child, out)


func _check_mobile_view_mode() -> void:
	print("[CI] Checking Mobile View Mode logic & touch HUD...")
	var net := root.get_node_or_null("NetworkManager")
	if net == null:
		_failures.append("NetworkManager autoload missing during mobile mode check")
		return

	var orig_settings: Dictionary = net.get("local_settings")
	var had_tc := orig_settings.has("touch_controls")
	var orig_tc := str(orig_settings.get("touch_controls", "auto"))
	var had_ts := orig_settings.has("touch_size")
	var orig_ts := str(orig_settings.get("touch_size", "Normal"))

	# 1. Profile switching: DESKTOP -> MOBILE
	net.call("set_touch_controls_mode", "off")
	if bool(net.call("is_mobile_ui")) or int(net.call("get_ui_profile")) != int(net.UIProfile.DESKTOP):
		_failures.append("NetworkManager failed to switch to DESKTOP profile when touch_controls='off'")
	net.call("set_touch_controls_mode", "on")
	if not bool(net.call("is_mobile_ui")) or int(net.call("get_ui_profile")) != int(net.UIProfile.MOBILE):
		_failures.append("NetworkManager failed to switch to MOBILE profile when touch_controls='on'")

	# 2. MobileControls scene, touch buttons, size presets, and pause modal
	var mc_ps := ResourceLoader.load("res://scenes/mobile_controls.tscn") as PackedScene
	if mc_ps == null:
		_failures.append("Could not load res://scenes/mobile_controls.tscn")
	else:
		var mc := mc_ps.instantiate()
		root.add_child(mc)

		if not bool(mc.get("is_touch_active")) or not bool(mc.get("visible")):
			_failures.append("MobileControls did not activate in MOBILE UI profile")

		var required_props := [
			"touch_root",
			"joystick_base",
			"joystick_knob",
			"joystick_area",
			"look_area",
			"crouch_button",
			"settings_button",
			"interact_button",
			"drop_button",
			"flashlight_button",
			"crank_button",
			"options_modal",
			"more_options_button",
			"more_options_container",
		]
		for prop_name in required_props:
			if mc.get(prop_name) == null:
				_failures.append("MobileControls missing required node property: %s" % prop_name)

		for preset in ["Small", "Normal", "Large"]:
			mc.call("apply_touch_size_preset", preset)
			if str(mc.get("current_touch_size")) != preset:
				_failures.append("MobileControls failed to apply touch size preset '%s'" % preset)

		mc.call("set_interact_visible", true)
		var ibtn := mc.get("interact_button") as Control
		if ibtn == null or not ibtn.visible:
			_failures.append("MobileControls.set_interact_visible(true) did not show interact_button")
		mc.call("set_interact_visible", false)
		if ibtn != null and ibtn.visible:
			_failures.append("MobileControls.set_interact_visible(false) did not hide interact_button")

		mc.call("set_drop_visible", true)
		var dbtn := mc.get("drop_button") as Control
		if dbtn == null or not dbtn.visible:
			_failures.append("MobileControls.set_drop_visible(true) did not show drop_button")
		mc.call("set_drop_visible", false)
		if dbtn != null and dbtn.visible:
			_failures.append("MobileControls.set_drop_visible(false) did not hide drop_button")

		mc.call("set_use_item_visible", true, "USE")
		mc.call("set_use_item_visible", false, "USE")

		mc.call("open_options_modal")
		var more_btn := mc.get("more_options_button") as Control
		if not bool(mc.call("is_menu_open")):
			_failures.append("MobileControls.open_options_modal() did not open options modal")
		if more_btn == null or not more_btn.visible:
			_failures.append("MobileControls more_options_button should be visible in MOBILE mode")
		mc.call("close_options_modal")
		if bool(mc.call("is_menu_open")):
			_failures.append("MobileControls.close_options_modal() did not close options modal")

		root.remove_child(mc)
		mc.free()

	# 3. Player mobile profile tooltip & HUD preset checks (zero PC key hints)
	var p_ps := ResourceLoader.load("res://scenes/player.tscn") as PackedScene
	if p_ps == null:
		_failures.append("Could not load res://scenes/player.tscn")
	else:
		var p := p_ps.instantiate()
		p.name = "1"
		root.add_child(p)
		p.set_multiplayer_authority(1)

		if not bool(p.call("_is_mobile_profile")):
			_failures.append("Player._is_mobile_profile() returned false in MOBILE mode")

		p.call("pickup_flashlight", "crank")
		if not bool(p.get("is_tooltip_open")):
			_failures.append("Player.pickup_flashlight('crank') did not open mobile tooltip")
		var queued: Array = p.get("_queued_tooltip_pages")
		if not queued.is_empty():
			_failures.append("Mobile flashlight tooltip should be 1 page, found %d queued page(s)" % queued.size())

		var t_layer := p.get("_tooltip_layer") as Node
		if t_layer == null:
			_failures.append("Player._tooltip_layer is null after pickup_flashlight('crank')")
		else:
			var labels: Array[String] = []
			_collect_label_texts(t_layer, labels)
			var combined := "\n".join(labels)
			for expected_txt in ["Tap anywhere to continue", "Tap LIGHT", "Hold LIGHT"]:
				if not combined.contains(expected_txt):
					_failures.append("Mobile crank tooltip missing expected text: '%s'" % expected_txt)
			for forbidden_txt in ["[F]", "[SPACE]", "[ENTER]", "[TAB]", "[Q]", "Left-Click", "Right-Click"]:
				if combined.contains(forbidden_txt):
					_failures.append("Mobile tooltip leaked PC hint: '%s'" % forbidden_txt)

		p.call("close_flashlight_tooltip", true)
		if bool(p.get("is_tooltip_open")):
			_failures.append("Player.close_flashlight_tooltip(true) did not close tooltip")

		for preset in ["Small", "Normal", "Large"]:
			p.call("apply_hud_size_preset", preset)

		root.remove_child(p)
		p.free()

	# 4. Restore original local settings so developer config is untouched
	if had_tc:
		orig_settings["touch_controls"] = orig_tc
	else:
		orig_settings.erase("touch_controls")
	if had_ts:
		orig_settings["touch_size"] = orig_ts
	else:
		orig_settings.erase("touch_size")
	net.call("save_local_settings")
	net.emit_signal("ui_profile_changed", bool(net.call("is_mobile_ui")))
	print("[CI] Mobile View Mode verified (profile switch, touch controls, presets, modal, 1-page touch tooltip).")


func _start_escape_routes_check() -> void:
	print("[CI] Booting res://scenes/main.tscn for end-to-end Escape Routes & Item Progression checks...")
	var main_ps := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	if main_ps == null:
		_failures.append("Could not load res://scenes/main.tscn")
		return
	_main_inst = main_ps.instantiate() as Node3D
	if _main_inst == null:
		_failures.append("res://scenes/main.tscn instantiate() did not return Node3D")
		return
	root.add_child(_main_inst)

	_test_actor = TestActor.new()
	_test_actor.name = "CITestActor"
	root.add_child(_test_actor)
	_test_actor.set_multiplayer_authority(1)


func _reset_actor(item_id: String = "", hold: bool = false, pos: Vector3 = Vector3.ZERO) -> void:
	_test_actor.carried_item_id = item_id
	_test_actor.active_slot = 1
	_test_actor.life_state = 0
	_test_actor.hold_interact = hold
	_test_actor.global_position = pos


func _ray_floor_y(from_pos: Vector3, to_pos: Vector3) -> float:
	if _main_inst == null:
		return -999.0
	var space := _main_inst.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return -999.0
	return (hit["position"] as Vector3).y


func _run_escape_routes_stage1() -> void:
	if _main_inst == null or not is_instance_valid(_main_inst) or _test_actor == null:
		_failures.append("Escape route test aborted: main_inst or test_actor missing")
		return

	_check_match_loot_spawns()
	_check_horror_audio_system()
	_check_flashlight_roles()
	var ponti_pre := _main_inst.get_node_or_null("Pontianak")
	if ponti_pre == null:
		_failures.append("Pontianak missing from main.tscn")
	else:
		var closed_portals: Array = ponti_pre.call("get_open_exterior_portals")
		if not closed_portals.is_empty():
			_failures.append("Pontianak should see 0 open exterior portals when all grilles are closed, found %d" % closed_portals.size())
	_check_exterior_grilles()
	_check_enemy_pathfinding_and_stealth()
	_check_voice_enemy_hearing()
	_check_drop_physics_and_noise()
	_check_hiding_spots_and_wardrobe_drawers()
	_check_front_main_gate()
	_check_back_main_gate()
	_check_garage_car_route()
	_check_stone_well_route()
	_check_underground_tunnel_route()
	_check_easter_egg_safe_puzzle()
	_prepare_attic_escape_hatch_check()


func _clear_spawned_world_items() -> void:
	var to_remove: Array[Node] = []
	for child in _main_inst.get_children():
		var nm := str(child.name)
		if nm.begins_with("EscapeItem_") or nm.begins_with("SanityPills_") or nm.begins_with("Dropped_sanity_pills_"):
			to_remove.append(child)
	for child in to_remove:
		_main_inst.remove_child(child)
		child.free()


func _check_horror_audio_system() -> void:
	# 1. Audio bus layout
	for bus_name in ["Master", "Ambience", "SFX", "Enemies", "Voice", "Music"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			_failures.append("Missing required audio bus: %s" % bus_name)

	# 2. AudioBank loads every starter asset cleanly
	var ab_scr := ResourceLoader.load("res://scripts/audio_bank.gd") as Script
	if ab_scr == null:
		_failures.append("Could not load res://scripts/audio_bank.gd")
		return
	var loop_names := [
		"ambience_outdoor_night",
		"ambience_indoor_house",
		"ambience_cellar_tunnel",
		"ambience_attic",
		"sfx_pocong_lurk",
		"sfx_pocong_stare",
		"sfx_pontianak_hum",
		"sfx_pontianak_chase",
	]
	for nm in loop_names:
		var st = ab_scr.call("load_sound", nm, true)
		if st == null:
			_failures.append("AudioBank failed to load looping sound: %s" % nm)
		elif st is AudioStreamWAV:
			var wav := st as AudioStreamWAV
			var expected_frames: int = int(round(wav.get_length() * float(wav.mix_rate)))
			if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
				_failures.append("Looping AudioStreamWAV '%s' missing LOOP_FORWARD" % nm)
			elif expected_frames <= 0 or absi(wav.loop_end - expected_frames) > 16:
				_failures.append("Looping AudioStreamWAV '%s' loop_end mismatch: got %d expected ~%d (len=%.3fs rate=%d fmt=%d)" % [nm, wav.loop_end, expected_frames, wav.get_length(), wav.mix_rate, wav.format])
		elif "loop" in st:
			if not bool(st.get("loop")) or st.get_length() <= 0.5:
				_failures.append("Looping stream '%s' invalid loop/length (loop=%s len=%.2fs)" % [nm, str(st.get("loop")), st.get_length()])
	var oneshot_names := [
		"sfx_amb_wood_creak", "sfx_amb_water_drip", "sfx_amb_night_animal",
		"sfx_pocong_hop", "sfx_pocong_jumpscare", "sfx_stinger_breach",
	]
	var footstep_counts := {
		"tile": 5, "wood": 5, "stairs": 5, "concrete": 4,
		"gravel": 5, "grass": 6, "dirt": 5, "metal": 5,
	}
	for surf in footstep_counts.keys():
		var cnt: int = int(footstep_counts[surf])
		for idx in range(1, cnt + 1):
			oneshot_names.append("sfx_footstep_%s_%d" % [surf, idx])
	for nm in oneshot_names:
		var st = ab_scr.call("load_sound", nm, false)
		if st == null:
			_failures.append("AudioBank failed to load one-shot sound: %s" % nm)

	# 3. HorrorAmbienceController presence & zone classification
	var amb_ctrl := _main_inst.get_node_or_null("HorrorAmbienceController")
	if amb_ctrl == null:
		_failures.append("HorrorAmbienceController missing from main.tscn")
	else:
		var amb_scr := amb_ctrl.get_script() as Script
		var zone_cases := [
			[Vector3(16.0, 0.2, -30.0), "outdoor"],
			[Vector3(12.0, 0.2, 4.0), "indoor"],
			[Vector3(6.0, -3.1, 14.0), "cellar"],
			[Vector3(15.0, 5.2, 4.0), "attic"],
		]
		for zc in zone_cases:
			var got_z: String = str(amb_scr.call("classify_zone", zc[0]))
			if got_z != str(zc[1]):
				_failures.append("HorrorAmbienceController.classify_zone(%s) returned '%s', expected '%s'" % [str(zc[0]), got_z, str(zc[1])])

	# 4. PlayerAudio 8-surface detection
	var pa_scr := ResourceLoader.load("res://scripts/player/player_audio.gd") as Script
	if pa_scr == null:
		_failures.append("Could not load res://scripts/player/player_audio.gd")
	else:
		var surf_cases := [
			[Vector3(12.0, 0.2, 4.0), "tile"],
			[Vector3(15.0, 5.2, 4.0), "wood"],
			[Vector3(27.5, 2.0, 7.5), "stairs"],
			[Vector3(44.0, 0.2, -8.0), "concrete"],
			[Vector3(6.0, -3.1, 14.0), "concrete"],
			[Vector3(16.0, 0.2, -50.0), "gravel"],
			[Vector3(38.0, 0.2, 24.0), "dirt"],
			[Vector3(-8.0, 0.2, 10.0), "grass"],
		]
		for sc in surf_cases:
			var got_s: String = str(pa_scr.call("detect_surface", sc[0]))
			if got_s != str(sc[1]):
				_failures.append("PlayerAudio.detect_surface(%s) returned '%s', expected '%s'" % [str(sc[0]), got_s, str(sc[1])])

	# 5. Distinct Pocong vs Pontianak audio & Enemies bus routing
	var ponti := _main_inst.get_node_or_null("Pontianak")
	var poc := _main_inst.get_node_or_null("Pocong")
	if ponti != null and poc != null:
		if poc.get("sfx_hum") == ponti.get("sfx_hum"):
			_failures.append("Pocong.sfx_hum is still identical to Pontianak.sfx_hum")
		if poc.get("sfx_chase") == ponti.get("sfx_chase"):
			_failures.append("Pocong.sfx_chase is still identical to Pontianak.sfx_chase")
		var ponti_ap := ponti.get("audio_player") as AudioStreamPlayer3D
		if ponti_ap == null or ponti_ap.bus != &"Enemies":
			_failures.append("Pontianak audio_player is not routed to Enemies bus")
		var poc_ap := poc.get("audio_player") as AudioStreamPlayer3D
		if poc_ap == null or poc_ap.bus != &"Enemies":
			_failures.append("Pocong audio_player is not routed to Enemies bus")

	print("[CI] Horror audio verified (6 buses, 24 AudioBank assets, 4 ambience zones, 5 footstep surfaces, distinct ghost audio).")


func _check_flashlight_roles() -> void:
	var prof_scr := ResourceLoader.load("res://scripts/flashlight_profiles.gd") as Script
	if prof_scr == null:
		_failures.append("Could not load res://scripts/flashlight_profiles.gd")
		return

	# 1. Profile invariants & sight ordering (uv < normal == battery == crank < lantern)
	for mode in FLASHLIGHT_MODES:
		var prof: Dictionary = prof_scr.call("get_profile", mode)
		if prof.is_empty():
			_failures.append("FlashlightProfiles missing profile: %s" % mode)
	var s_uv := float(prof_scr.call("get_pontianak_sight_range", "uv", false))
	var s_norm := float(prof_scr.call("get_pontianak_sight_range", "normal", false))
	var s_batt := float(prof_scr.call("get_pontianak_sight_range", "battery", false))
	var s_batt_hb := float(prof_scr.call("get_pontianak_sight_range", "battery", true))
	var s_lant := float(prof_scr.call("get_pontianak_sight_range", "lantern", false))
	if not (s_uv < s_norm and s_norm == s_batt and s_batt_hb > s_batt and s_lant > s_norm):
		_failures.append("Unexpected Pontianak sight ordering: uv=%.1f norm=%.1f batt=%.1f hb=%.1f lant=%.1f" % [s_uv, s_norm, s_batt, s_batt_hb, s_lant])

	var players := get_nodes_in_group("players")
	if players.is_empty():
		_failures.append("Flashlight roles check: no player in scene")
		return
	var player := players[0] as Node3D
	var orig_mode := str(player.get("flashlight_mode"))
	var orig_has := bool(player.get("has_flashlight"))
	var orig_on := bool(player.get("flashlight_is_on"))
	var orig_batt := float(player.get("flashlight_battery"))
	var orig_slot := int(player.get("active_slot"))
	var orig_carried := str(player.get("carried_item_id"))

	player.set("has_flashlight", true)
	player.set("active_slot", 0)
	player.set("flashlight_enabled_by_host", true)

	# 2. Crank stabilizes haunt flicker
	player.set("flashlight_mode", "crank")
	player.set("flashlight_is_on", true)
	player.set("_crank_stabilize_timer", 2.0)
	player.set("_haunt_light_mult", 0.25)
	player.call("_update_pontianak_light_haunt", 0.016)
	if float(player.get("_haunt_light_mult")) < 0.85:
		_failures.append("Crank stabilize failed to resist haunt flicker: %.2f" % float(player.get("_haunt_light_mult")))

	# 2b. Shoulder-mounted torch stays active while carrying item; Option C Lantern still swaps
	for m_role in ["normal", "battery", "crank", "uv"]:
		player.set("flashlight_mode", m_role)
		player.set("has_flashlight", true)
		player.set("flashlight_is_on", true)
		player.set("carried_item_id", "crowbar")
		player.set("active_slot", 1)
		if not bool(player.call("is_mounted_flashlight")):
			_failures.append("Mounted role '%s' returned is_mounted_flashlight() == false" % m_role)
		if not bool(player.call("is_flashlight_slot_active")):
			_failures.append("Mounted role '%s' should stay active while carrying an item (slot 1)" % m_role)
	player.set("flashlight_mode", "lantern")
	player.set("has_flashlight", true)
	player.set("flashlight_is_on", true)
	player.set("carried_item_id", "crowbar")
	player.set("active_slot", 1)
	if bool(player.call("is_mounted_flashlight")):
		_failures.append("Option C Lantern should NOT be mounted")
	if bool(player.call("is_flashlight_slot_active")):
		_failures.append("Option C Lantern should stow (inactive) while carrying an item in slot 1")
	player.set("carried_item_id", "")
	player.set("active_slot", 0)

	# 2c. PsxFpArms instantiates and applies story + gloved custom profiles
	var fp_arms_scr := ResourceLoader.load("res://scripts/psx_fp_arms.gd") as Script
	if fp_arms_scr == null:
		_failures.append("Could not load res://scripts/psx_fp_arms.gd")
	else:
		var fa := fp_arms_scr.new() as Node3D
		_main_inst.add_child(fa)
		fa.call("apply_profile", {"skin": Color(0.68, 0.49, 0.37), "sleeve": Color(0.78, 0.46, 0.56), "long_sleeve": true, "lace_cuff": true, "arm_slim": 0.90, "gloves": false, "watch_style": "gshock"})
		fa.call("apply_profile", {"skin": Color(0.84, 0.65, 0.51), "sleeve": Color(0.20, 0.22, 0.24), "long_sleeve": true, "cuff_band_col": Color(0.86, 0.88, 0.90, 1.0), "gloves": true})
		fa.queue_free()

	# 3. Battery refill & Pontianak high-beam flinch cooldown
	player.set("flashlight_mode", "battery")
	player.set("flashlight_battery", 30.0)
	player.set("carried_item_id", "")
	var refilled := bool(player.call("refill_flashlight_battery", 45.0))
	if not refilled or absf(float(player.get("flashlight_battery")) - 75.0) > 0.1:
		_failures.append("Battery refill failed: ok=%s batt=%.1f" % [str(refilled), float(player.get("flashlight_battery"))])
	if not str(player.get("carried_item_id")).is_empty():
		_failures.append("Battery refill unexpectedly occupied carried_item_id")

	var bp_scr := ResourceLoader.load("res://scripts/battery_pickup.gd") as Script
	if bp_scr == null:
		_failures.append("Could not load res://scripts/battery_pickup.gd")
	else:
		var bp_test := bp_scr.new() as Area3D
		bp_test.setup()
		if bp_test.collision_layer != 4 or bp_test.monitoring:
			_failures.append("BatteryPickup violated Area3D pickable rules (layer=4, monitoring=false)")
		for ch in bp_test.get_children():
			if ch is OmniLight3D or ch is SpotLight3D:
				_failures.append("BatteryPickup must not contain any light node")
		bp_test.free()

	var ponti := _main_inst.get_node_or_null("Pontianak")
	if ponti != null:
		var was_active := bool(ponti.get("is_active"))
		ponti.set("is_active", true)
		ponti.set("_flinch_timer", 0.0)
		ponti.set("_flinch_cooldown", 0.0)
		var f1 := bool(ponti.call("apply_high_beam_flinch"))
		var f2 := bool(ponti.call("apply_high_beam_flinch"))
		if not f1 or float(ponti.get("_flinch_timer")) <= 0.0 or f2:
			_failures.append("Pontianak high-beam flinch / cooldown failed: f1=%s f2=%s timer=%.2f" % [str(f1), str(f2), float(ponti.get("_flinch_timer"))])
		ponti.set("_flinch_timer", 0.0)
		ponti.set("_flinch_cooldown", 0.0)
		ponti.set("is_active", was_active)

	# 4. Lantern sanity ward + two-phase preview + icon hide + flicker + place/pickup round-trip
	player.set("flashlight_mode", "lantern")
	player.set("flashlight_is_on", true)
	player.set("has_flashlight", true)
	player.set("active_slot", 0)
	if not bool(player.call("is_in_lantern_sanity_ward")) or int(player.call("get_lantern_ward_tier")) != 1:
		_failures.append("Lit held lantern should give ward tier 1 (got %d)" % int(player.call("get_lantern_ward_tier")))
	# Held tier 1 must NOT grant full 8.0s revive grace
	var h_orig_life := int(player.get("life_state"))
	var h_orig_grace := float(player.get("_revive_grace_timer"))
	var h_orig_revs := int(player.get("_revives_used_today"))
	player.set("life_state", 1)
	player.call("request_revive")
	if absf(float(player.get("_revive_grace_timer")) - 5.0) > 0.1:
		_failures.append("Held lantern aura unexpectedly granted %.2fs revive grace (expected 5.0s)" % float(player.get("_revive_grace_timer")))
	player.set("life_state", h_orig_life)
	player.set("_revive_grace_timer", h_orig_grace)
	player.set("_revives_used_today", h_orig_revs)

	# Two-phase preview begin/cancel
	player.call("_on_secondary_light_pressed")
	if not bool(player.call("is_lantern_placement_preview_active")):
		_failures.append("Lantern secondary press did not enter two-phase placement preview")
	player.call("cancel_lantern_placement_preview")
	if bool(player.call("is_lantern_placement_preview_active")):
		_failures.append("Lantern cancel_lantern_placement_preview did not clear preview state")
	if _main_inst.get_node_or_null("LanternPlacementPreview") != null:
		_failures.append("LanternPlacementPreview node leaked after cancel")

	# Sanity Ward visual feedback rises while in ward (outside intro cutscene)
	var par_ctrl = player.call("_paranoia")
	if par_ctrl != null:
		var was_cut := bool(player.get("is_in_cutscene"))
		player.set("is_in_cutscene", false)
		par_ctrl.set("_ward_visual_alpha", 0.0)
		par_ctrl.call("update_sanity_ward_visual", 0.25)
		player.set("is_in_cutscene", was_cut)
		if float(par_ctrl.get("_ward_visual_alpha")) <= 0.05:
			_failures.append("Sanity Ward visual alpha did not increase while in lit lantern ward")

	# Place / pickup round-trip hides & restores flashlight icon + switches slot
	var p_mc := player.get("mobile_controls") as Node
	var p_fbtn := p_mc.get("flashlight_button") as Control if p_mc else null
	_main_inst.call("request_place_lantern", player.global_position + Vector3(0.8, 0.0, 0.0), player)
	var placed_lid := str(player.get("_placed_lantern_id"))
	var placed_node := _main_inst.get_node_or_null(placed_lid) as Node3D if not placed_lid.is_empty() else null
	if placed_lid.is_empty() or bool(player.get("has_flashlight")) or int(player.get("active_slot")) != 1 or placed_node == null:
		_failures.append("Lantern placement failed (lid='%s', has_light=%s, slot=%d)" % [placed_lid, str(player.get("has_flashlight")), int(player.get("active_slot"))])
	else:
		if p_fbtn != null and p_fbtn.visible:
			_failures.append("Mobile flashlight_button stayed visible after placing lantern")
		if int(player.call("get_lantern_ward_tier")) != 2:
			_failures.append("Placed lit lantern should give full ward tier 2 (got %d)" % int(player.call("get_lantern_ward_tier")))
		# Pontianak proximity flicker + bait/curiosity test on PlacedLantern
		if ponti != null:
			var orig_p_act := bool(ponti.get("is_active"))
			var orig_p_pos: Vector3 = (ponti as Node3D).global_position
			var orig_ln_pos: Vector3 = placed_node.global_position
			var orig_hm := int(player.get("hide_mode"))
			var orig_inv_pos: bool = bool(ponti.get("_has_investigate_pos"))
			var orig_inv_lid: String = str(ponti.get("_investigating_lantern_id"))
			ponti.set("is_active", true)
			(ponti as Node3D).global_position = placed_node.global_position + Vector3(4.0, 0.0, 0.0)
			for _i in range(6):
				placed_node.call("_process", 0.08)
			if not bool(placed_node.get("is_lit")):
				_failures.append("PlacedLantern turned off instead of staying permanently lit")
			if float(placed_node.get("_haunt_mult")) >= 0.99:
				_failures.append("PlacedLantern did not flicker/dim near active Pontianak (mult=%.2f)" % float(placed_node.get("_haunt_mult")))
			# Bait test on verified unobstructed indoor line with player hidden
			placed_node.global_position = Vector3(11.5, 0.2, 6.0)
			(ponti as Node3D).global_position = Vector3(11.5, 0.2, 2.5)
			player.set("hide_mode", 2)
			ponti.set("is_chasing", false)
			ponti.set("_target_player", null)
			ponti.set("_has_investigate_pos", false)
			ponti.set("_investigating_lantern_id", "")
			(ponti.get("_lantern_bait_cooldowns") as Dictionary).clear()
			ponti.call("_run_ai", 0.016)
			if not bool(ponti.get("_has_investigate_pos")) or str(ponti.get("_investigating_lantern_id")) != placed_lid:
				_failures.append("Pontianak failed to investigate lit placed lantern bait (has=%s lid='%s' expected='%s' los=%s)" % [str(ponti.get("_has_investigate_pos")), str(ponti.get("_investigating_lantern_id")), placed_lid, str(ponti.call("_has_line_of_sight_to_point", placed_node.global_position))])
			elif not (ponti.get("_lantern_bait_cooldowns") as Dictionary).has(placed_lid):
				_failures.append("Pontianak lantern bait did not record cooldown for '%s'" % placed_lid)
			placed_node.global_position = orig_ln_pos
			player.set("hide_mode", orig_hm)
			ponti.set("_has_investigate_pos", orig_inv_pos)
			ponti.set("_investigating_lantern_id", orig_inv_lid)
			(ponti.get("_lantern_bait_cooldowns") as Dictionary).clear()
			(ponti as Node3D).global_position = orig_p_pos
			ponti.set("is_active", orig_p_act)

		# Safe-Haven Clutch Support: slowed downed bleedout + extended revive grace inside ward
		var orig_life := int(player.get("life_state"))
		var orig_bleed := float(player.get("_downed_bleedout"))
		var orig_grace := float(player.get("_revive_grace_timer"))
		var orig_revs := int(player.get("_revives_used_today"))
		player.set("life_state", 1) # DOWNED
		player.set("_downed_bleedout", 100.0)
		var spec_ctrl = player.call("_spectate")
		if spec_ctrl != null:
			spec_ctrl.call("process_non_alive_state", 1.0)
			var drained := 100.0 - float(player.get("_downed_bleedout"))
			if drained >= 0.55:
				_failures.append("Lantern ward did not slow downed bleedout (drained=%.2f in 1.0s)" % drained)
		player.call("request_revive")
		if float(player.get("_revive_grace_timer")) < 7.5:
			_failures.append("Lantern ward revive grace too short: %.2fs (expected 8.0s)" % float(player.get("_revive_grace_timer")))

		_main_inst.call("request_pickup_placed_lantern", placed_lid, player)
		if not bool(player.get("has_flashlight")) or int(player.get("active_slot")) != 0 or not str(player.get("_placed_lantern_id")).is_empty():
			_failures.append("Picking up placed lantern failed to restore owner's lantern and slot 0")

		# Verify normal revive grace outside ward (5.0s)
		player.set("flashlight_is_on", false)
		player.set("life_state", 1)
		player.call("request_revive")
		if absf(float(player.get("_revive_grace_timer")) - 5.0) > 0.1:
			_failures.append("Non-ward revive grace unexpected: %.2fs (expected 5.0s)" % float(player.get("_revive_grace_timer")))
		player.set("life_state", orig_life)
		player.set("_downed_bleedout", orig_bleed)
		player.set("_revive_grace_timer", orig_grace)
		player.set("_revives_used_today", orig_revs)
	if par_ctrl != null:
		par_ctrl.set("_ward_visual_alpha", 0.0)

	# 5. UV sweep & reveal cone
	player.set("flashlight_mode", "uv")
	player.set("flashlight_is_on", true)
	player.set("flashlight_energy", 1.3)
	player.set("_uv_sweep_cooldown", 0.0)
	player.call("_on_secondary_light_pressed")
	if not bool(player.get("is_uv_sweeping")) or float(player.get("_uv_sweep_cooldown")) <= 0.0:
		_failures.append("UV sweep pulse failed to trigger or set cooldown")
	var spot := player.get("flashlight") as Node3D
	if spot:
		var in_front := spot.global_position + (-spot.global_basis.z.normalized() * 3.0)
		var behind := spot.global_position + (spot.global_basis.z.normalized() * 3.0)
		if float(player.call("get_uv_reveal_strength_at", in_front)) <= 0.05:
			_failures.append("UV reveal strength in front of cone should be > 0")
		if float(player.call("get_uv_reveal_strength_at", behind)) > 0.01:
			_failures.append("UV reveal strength behind cone should be 0")

	# 6. Tooltip hints (PC Right-Click vs Mobile Tap/Hold LIGHT) + unified MobileControls tap/hold
	for r_mode in ["battery", "crank", "lantern", "uv"]:
		var pc_tip: Dictionary = prof_scr.call("get_tooltip_info", r_mode, false)
		var pc_desc := str(pc_tip.get("desc", ""))
		if not pc_desc.contains("Right-Click"):
			_failures.append("PC tooltip for '%s' missing 'Right-Click'" % r_mode)
		var mob_tip: Dictionary = prof_scr.call("get_tooltip_info", r_mode, true)
		var mob_desc := str(mob_tip.get("desc", ""))
		if not mob_desc.contains("Tap LIGHT") or not mob_desc.contains("Hold LIGHT"):
			_failures.append("Mobile tooltip for '%s' missing 'Tap LIGHT'/'Hold LIGHT'" % r_mode)
		for bad in ["Right-Click", "Left-Click", "[C]", "[R]"]:
			if mob_desc.contains(bad):
				_failures.append("Mobile tooltip for '%s' leaked PC hint '%s'" % [r_mode, bad])

	var mc_ps := ResourceLoader.load("res://scenes/mobile_controls.tscn") as PackedScene
	if mc_ps != null:
		var mc := mc_ps.instantiate()
		root.add_child(mc)
		mc.set("is_touch_active", true)
		mc.set("player_ref", player)
		player.set("flashlight_mode", "crank")
		player.set("has_flashlight", true)
		player.set("active_slot", 0)
		mc.call("_check_platform_visibility")
		var cbtn := mc.get("crank_button") as Control
		if cbtn != null and cbtn.visible:
			_failures.append("MobileControls crank_button should remain hidden with unified Tap/Hold LIGHT button")
		var ev := {"fl": 0, "sec": 0, "held_on": 0, "held_off": 0}
		mc.connect("flashlight_pressed", func(): ev["fl"] = int(ev["fl"]) + 1)
		mc.connect("crank_pressed", func(): ev["sec"] = int(ev["sec"]) + 1)
		mc.connect("crank_held", func(active: bool):
			if active:
				ev["held_on"] = int(ev["held_on"]) + 1
			else:
				ev["held_off"] = int(ev["held_off"]) + 1
		)
		# Quick tap -> flashlight_pressed only
		mc.call("_on_flashlight_button_down")
		mc.call("_on_flashlight_button_up")
		mc.call("_on_flashlight_button_pressed")
		if int(ev["fl"]) != 1 or int(ev["sec"]) != 0 or int(ev["held_on"]) != 0:
			_failures.append("MobileControls quick tap failed: %s" % str(ev))
		# Hold >= threshold -> crank_pressed + crank_held(true/false), suppresses flashlight_pressed
		var drag_seen := {"val": Vector2.ZERO}
		mc.connect("look_dragged", func(rel: Vector2): drag_seen["val"] = rel)
		mc.set("is_touch_active", true)
		var fbtn := mc.get("flashlight_button") as Control
		if fbtn:
			fbtn.visible = true
		mc.call("_on_flashlight_button_down")
		mc.set("_fl_touch_id", 7)
		mc.call("_process", 0.30)
		var drag_ev := InputEventScreenDrag.new()
		drag_ev.index = 7
		drag_ev.relative = Vector2(18.0, -6.0)
		mc.call("_input", drag_ev)
		if (drag_seen["val"] as Vector2).distance_to(Vector2(18.0, -6.0)) > 0.01:
			_failures.append("MobileControls failed to emit look_dragged while holding LIGHT button: %s" % str(drag_seen["val"]))
		mc.call("_on_flashlight_button_up")
		mc.call("_on_flashlight_button_pressed")
		if int(ev["fl"]) != 1 or int(ev["sec"]) != 1 or int(ev["held_on"]) != 1 or int(ev["held_off"]) != 1:
			_failures.append("MobileControls hold-for-secondary failed: %s" % str(ev))
		root.remove_child(mc)
		mc.free()

	# Restore player state
	player.set("is_uv_sweeping", false)
	player.set("_uv_sweep_timer", 0.0)
	player.set("_uv_sweep_cooldown", 0.0)
	player.set("is_high_beam", false)
	player.set("_crank_stabilize_timer", 0.0)
	player.set("flashlight_mode", orig_mode)
	player.set("has_flashlight", orig_has)
	player.set("flashlight_is_on", orig_on)
	player.set("flashlight_battery", orig_batt)
	player.set("active_slot", orig_slot)
	player.set("carried_item_id", orig_carried)

	# Verify all 5 classic flashlight/lantern models & animated LanternFlameFX
	var item_models_scr := load("res://scripts/item_models.gd") as Script
	if item_models_scr == null:
		_failures.append("Could not load res://scripts/item_models.gd")
	else:
		var expected_names := {
			"normal": "NormalFlashlight",
			"battery": "BatteryFlashlight",
			"crank": "CrankFlashlight",
			"uv": "UVFlashlight",
			"lantern": "Lantern",
		}
		for m_key in expected_names.keys():
			var mdl: Node3D = item_models_scr.call("create_item", m_key, true, true)
			if mdl == null:
				_failures.append("ItemModels.create_item('%s') returned null" % m_key)
				continue
			if mdl.name != str(expected_names[m_key]):
				_failures.append("ItemModels('%s') expected name '%s', got '%s'" % [m_key, expected_names[m_key], mdl.name])
			var m_stack: Array[Node] = [mdl]
			while not m_stack.is_empty():
				var cur: Node = m_stack.pop_back()
				if cur is MeshInstance3D and (cur as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					_failures.append("ItemModels('%s') mesh '%s' casts shadows" % [m_key, cur.name])
				for ch in cur.get_children():
					m_stack.append(ch)
			if m_key == "crank":
				var ca = mdl.get_meta("crank_arm", null)
				var pc = mdl.get_meta("pull_cord", null)
				var ph = mdl.get_meta("pull_handle", null)
				if ca == null or not is_instance_valid(ca) or pc == null or ph == null or (ph as Node).get_node_or_null("Knob") == null:
					_failures.append("CrankFlashlight (Pull-Cord Dynamo) missing pull_cord/pull_handle/crank_arm meta or Knob child")
			elif m_key == "lantern":
				var ffx: Node3D = mdl.get_meta("flame_fx", null) as Node3D
				if ffx == null or not is_instance_valid(ffx):
					_failures.append("Lantern missing LanternFlameFX 'flame_fx' metadata")
				else:
					if not ffx.visible or not ffx.is_processing():
						_failures.append("Lantern flame_fx should be visible and processing when lit")
					ffx.call("_process", 0.05)
					item_models_scr.call("set_item_light_state", mdl, false, "lantern")
					if ffx.visible or ffx.is_processing():
						_failures.append("Lantern flame_fx should be hidden and idle when turned off")
					item_models_scr.call("set_item_light_state", mdl, true, "lantern")
					if not ffx.visible or not ffx.is_processing():
						_failures.append("Lantern flame_fx did not re-enable when turned back on")
			mdl.free()

	# Verify UV spectral mist shader + trail pool + SearchableContainer 3D X-Ray silhouette
	var mist_sh := load("res://shaders/uv_spectral_mist.gdshader") as Shader
	var xray_sh := load("res://shaders/uv_xray_item.gdshader") as Shader
	if mist_sh == null or xray_sh == null:
		_failures.append("Failed to load UV mist or UV X-Ray shader")
	else:
		var ponti_uv := _main_inst.get_node_or_null("Pontianak")
		if ponti_uv != null:
			ponti_uv.call("_ensure_uv_trail_pool")
			var trail_pool: Array = ponti_uv.get("_uv_trail_pool")
			if trail_pool.size() != 24:
				_failures.append("Expected 24 Pontianak UV mist wisps, got %d" % trail_pool.size())
			elif trail_pool[0] is MeshInstance3D:
				var tm := (trail_pool[0] as MeshInstance3D).material_override as ShaderMaterial
				if tm == null or tm.shader != mist_sh:
					_failures.append("Pontianak UV trail wisp does not use uv_spectral_mist.gdshader")

		var tested_drawer := false
		var tested_cab := false
		for c_node in get_nodes_in_group("searchable_containers"):
			if not (c_node is Node) or str(c_node.get("stored_item_id")).is_empty():
				continue
			var c_kind := int(c_node.get("kind"))
			if c_kind == 0 and not tested_drawer:
				tested_drawer = true
			elif c_kind == 1 and not tested_cab:
				tested_cab = true
			else:
				continue
			c_node.call("_ensure_uv_clue_mesh")
			var clue := c_node.get("_uv_clue_mesh") as Node3D
			if clue == null or clue.name != "UVXRayItemClue":
				_failures.append("Container '%s' failed to create UVXRayItemClue" % c_node.name)
			else:
				var xm := clue.get_node_or_null("XRayItemModel")
				if xm == null:
					_failures.append("Container '%s' UVXRayItemClue missing XRayItemModel" % c_node.name)
				var xmat := c_node.get("_uv_xray_mat") as ShaderMaterial
				if xmat == null or xmat.shader != xray_sh:
					_failures.append("Container '%s' UVXRayItemClue missing uv_xray_item.gdshader" % c_node.name)
				c_node.set("is_open", true)
				if c_kind == 1:
					c_node.set("is_left_open", true)
				c_node.call("_update_uv_clue", 0.1)
				if clue.visible:
					_failures.append("Container '%s' UVXRayItemClue stayed visible when open" % c_node.name)
				c_node.set("is_open", false)
				if c_kind == 1:
					c_node.set("is_left_open", false)
			if tested_drawer and tested_cab:
				break
		if not tested_drawer or not tested_cab:
			_failures.append("Could not find seeded drawer & double cabinet for UV X-Ray check (drawer=%s cab=%s)" % [str(tested_drawer), str(tested_cab)])

	print("[CI] Flashlight roles verified (profiles, classic models + LanternFlameFX, UV mist + X-Ray, crank stabilize, battery refill + flinch, lantern ward/place, UV pulse/cone).")


func _check_match_loot_spawns() -> void:
	var containers := get_nodes_in_group("searchable_containers")
	if containers.size() != 67:
		_failures.append("Expected 67 searchable_containers in main.tscn, found %d" % containers.size())

	var main_consts: Dictionary = (_main_inst.get_script() as Script).get_script_constant_map()
	var expected_items := _get_expected_escape_items(main_consts, false)
	var min_pill_bound: int = int(main_consts.get("SANITY_PILLS_MIN", 3))
	var max_pill_bound: int = int(main_consts.get("SANITY_PILLS_MAX", 4))
	var indoor_specs: Array = main_consts.get("INDOOR_TABLE_SPECS", [])
	var garage_specs: Array = main_consts.get("GARAGE_TABLE_SPECS", [])
	var barn_specs: Array = main_consts.get("BARN_PEN_SPECS", [])
	var indoor_spots: Array = _main_inst.call("_resolve_table_spots", indoor_specs)
	var garage_spots: Array = _main_inst.call("_resolve_table_spots", garage_specs)
	var barn_spots: Array = _main_inst.call("_resolve_table_spots", barn_specs)
	if indoor_specs.is_empty() or indoor_spots.size() != indoor_specs.size():
		_failures.append("Expected %d resolved INDOOR_TABLE_SPECS (non-empty), found %d" % [indoor_specs.size(), indoor_spots.size()])
	if garage_specs.is_empty() or garage_spots.size() != garage_specs.size():
		_failures.append("Expected %d resolved GARAGE_TABLE_SPECS (non-empty), found %d" % [garage_specs.size(), garage_spots.size()])
	if barn_specs.is_empty() or barn_spots.size() != barn_specs.size():
		_failures.append("Expected %d resolved BARN_PEN_SPECS (non-empty), found %d" % [barn_specs.size(), barn_spots.size()])

	var well := _main_inst.get_node_or_null("StoneWellCrank")
	if well == null:
		_failures.append("StoneWellCrank missing from main.tscn")

	# Audit all 16 UvSafeClues.CLUE_SPOTS for solid wall backing, front clearance, and walkable floor
	var clues_node := _main_inst.get_node_or_null("UvSafeClues") as Node3D
	var safe_node := _main_inst.get_node_or_null("HouseAttic/UnderStairSafe")
	var clue_spots: Array = []
	var clue_spots_ok := 0
	if clues_node == null or safe_node == null:
		_failures.append("Missing UvSafeClues or HouseAttic/UnderStairSafe for 25-roll stress check")
	else:
		var c_scr := clues_node.get_script() as Script
		if c_scr != null:
			clue_spots = c_scr.get_script_constant_map().get("CLUE_SPOTS", [])
		var space := _main_inst.get_world_3d().direct_space_state if _main_inst.get_world_3d() else null
		if clue_spots.size() < 4:
			_failures.append("UvSafeClues.CLUE_SPOTS has only %d spots (expected >= 4)" % clue_spots.size())
		elif space != null:
			for si in range(clue_spots.size()):
				var sp: Dictionary = clue_spots[si]
				var pos: Vector3 = sp.get("pos", Vector3.ZERO)
				var rot_y: float = float(sp.get("rot_y", 0.0))
				var room: String = str(sp.get("room", "Spot_%d" % si))
				var is_floor_spot := str(sp.get("surface", "wall")) == "floor"
				var spot_ok := true

				if is_floor_spot:
					# 1. Floor-backing check (solid floor within 0.10m below clue pos)
					var q_down := PhysicsRayQueryParameters3D.create(pos + Vector3(0.0, 0.12, 0.0), pos - Vector3(0.0, 0.25, 0.0), 1)
					var h_down := space.intersect_ray(q_down)
					if h_down.is_empty():
						_failures.append("UV floor clue spot %d (%s) has no solid floor backing at %s" % [si, room, str(pos)])
						spot_ok = false
					else:
						var fl_dist := pos.y - (h_down.get("position", pos) as Vector3).y
						if fl_dist < -0.02 or fl_dist > 0.10:
							_failures.append("UV floor clue spot %d (%s) floats/sinks %.2fm from floor at %s" % [si, room, fl_dist, str(pos)])
							spot_ok = false

					# 2. Furniture/overhead clearance check (center + 4 corners unobstructed)
					for off_spec in [
						{"off": Vector3(0.0, 0.0, 0.0), "h": 1.65},
						{"off": Vector3(-0.22, 0.0, -0.22), "h": 1.10},
						{"off": Vector3(0.22, 0.0, -0.22), "h": 1.10},
						{"off": Vector3(-0.22, 0.0, 0.22), "h": 1.10},
						{"off": Vector3(0.22, 0.0, 0.22), "h": 1.10},
					]:
						var o_pos: Vector3 = pos + (off_spec["off"] as Vector3)
						var o_h: float = float(off_spec["h"])
						var q_up := PhysicsRayQueryParameters3D.create(o_pos + Vector3(0.0, 0.04, 0.0), o_pos + Vector3(0.0, o_h, 0.0), 1)
						var h_up := space.intersect_ray(q_up)
						if not h_up.is_empty():
							var hit_fc: Variant = h_up.get("collider", null)
							var hit_fn: String = str((hit_fc as Node).name) if hit_fc is Node else "unknown"
							_failures.append("UV floor clue spot %d (%s) covered/blocked by '%s' at %s" % [si, room, hit_fn, str(pos)])
							spot_ok = false
							break
				else:
					var nrm := (Basis(Vector3.UP, deg_to_rad(rot_y)) * Vector3(0.0, 0.0, 1.0)).normalized()

					# 1. Wall-backing check (solid wall within 0.15m behind clue pos)
					var q_back := PhysicsRayQueryParameters3D.create(pos + nrm * 0.12, pos - nrm * 0.35, 1)
					var h_back := space.intersect_ray(q_back)
					if h_back.is_empty():
						_failures.append("UV clue spot %d (%s) has no solid wall backing at %s" % [si, room, str(pos)])
						spot_ok = false
					else:
						var back_dist := (h_back.get("position", pos) as Vector3).distance_to(pos)
						if back_dist > 0.15:
							_failures.append("UV clue spot %d (%s) floats %.2fm off wall at %s" % [si, room, back_dist, str(pos)])
							spot_ok = false

					# 2. Front-clearance check (unobstructed 1.30m in front of clue)
					var q_fwd := PhysicsRayQueryParameters3D.create(pos + nrm * 0.05, pos + nrm * 1.30, 1)
					var h_fwd := space.intersect_ray(q_fwd)
					if not h_fwd.is_empty():
						var fwd_dist := (h_fwd.get("position", pos) as Vector3).distance_to(pos)
						var hit_col: Variant = h_fwd.get("collider", null)
						var hit_name: String = str((hit_col as Node).name) if hit_col is Node else "unknown"
						_failures.append("UV clue spot %d (%s) blocked %.2fm in front by '%s' at %s" % [si, room, fwd_dist, hit_name, str(pos)])
						spot_ok = false

					# 3. Walkable-floor check (1.0m in front of clue)
					var view_pos := pos + nrm * 1.0
					var q_flr := PhysicsRayQueryParameters3D.create(view_pos, view_pos - Vector3(0.0, 2.30, 0.0), 1)
					var h_flr := space.intersect_ray(q_flr)
					if h_flr.is_empty():
						_failures.append("UV clue spot %d (%s) has no floor beneath viewing spot %s" % [si, room, str(view_pos)])
						spot_ok = false
					else:
						var floor_y := (h_flr.get("position", view_pos) as Vector3).y
						var height_above := pos.y - floor_y
						if height_above < 0.90 or height_above > 2.10:
							_failures.append("UV clue spot %d (%s) height above floor=%.2fm (expected 0.90..2.10m)" % [si, room, height_above])
							spot_ok = false

				if spot_ok:
					clue_spots_ok += 1

	var seen_safe_codes: Dictionary = {}
	var seen_clue_spots: Dictionary = {}
	var min_pills := 999
	var max_pills := -1
	var rolls_passed := 0

	for roll_idx in range(LOOT_STRESS_ROLLS):
		if roll_idx > 0:
			_clear_spawned_world_items()
			_main_inst.call("_spawn_escape_items")
			_main_inst.call("_spawn_sanity_pills")
			_main_inst.call("_init_easter_egg_safe_puzzle")

		var roll_errors: Array[String] = []
		var item_counts: Dictionary = {}
		var pill_count := 0
		var indoor_grille_keys := 0
		var outdoor_escape_items := 0
		var outer_cids: Array = main_consts.get("OUTER_CONTAINER_IDS", ["garage_workbench"])
		var min_indoor_keys: int = int(main_consts.get("MIN_INDOOR_GRILLE_KEYS", 2))
		var min_outdoor_loot: int = int(main_consts.get("OUTDOOR_LOOT_MIN", 4))
		var surface_entries: Array[Dictionary] = []

		for child in _main_inst.get_children():
			var nm := str(child.name)
			if nm.begins_with("EscapeItem_") and child is Node3D:
				var iid := nm.trim_prefix("EscapeItem_")
				var pos := (child as Node3D).global_position
				item_counts[iid] = int(item_counts.get(iid, 0)) + 1
				surface_entries.append({"name": nm, "pos": pos})
				if pos.x > 40.0 or pos.z > 24.0:
					outdoor_escape_items += 1
				elif iid in INDOOR_GRILLE_KEYS:
					indoor_grille_keys += 1
			elif nm.begins_with("SanityPills_") and child is Node3D:
				pill_count += 1
				surface_entries.append({"name": nm, "pos": (child as Node3D).global_position})

		for sc in containers:
			if not is_instance_valid(sc):
				continue
			var sid := str(sc.get("stored_item_id"))
			var cid := str(sc.get("container_id"))
			if sid == "sanity_pills":
				pill_count += 1
			elif not sid.is_empty():
				item_counts[sid] = int(item_counts.get(sid, 0)) + 1
				if cid in outer_cids:
					outdoor_escape_items += 1
				elif sid in INDOOR_GRILLE_KEYS:
					indoor_grille_keys += 1
				if sid in BULKY_ESCAPE_ITEMS and not bool(sc.get("is_large")):
					roll_errors.append("Bulky item '%s' spawned in small container '%s'" % [sid, cid])

		if well != null:
			var wid := str(well.get("stored_item_id"))
			if wid == "well_crank":
				roll_errors.append("StoneWellCrank must not store 'well_crank' inside itself")
			elif not wid.is_empty():
				item_counts[wid] = int(item_counts.get(wid, 0)) + 1

		if indoor_grille_keys < min_indoor_keys:
			roll_errors.append("Only %d indoor grille key(s) spawned inside the house, expected at least %d" % [indoor_grille_keys, min_indoor_keys])
		if outdoor_escape_items < min_outdoor_loot:
			roll_errors.append("Only %d escape item(s) spawned outdoors, expected at least %d" % [outdoor_escape_items, min_outdoor_loot])

		for req_id in expected_items:
			var c := int(item_counts.get(req_id, 0))
			if c != 1:
				roll_errors.append("Escape item '%s' spawned %d time(s), expected exactly 1" % [req_id, c])

		for i in range(surface_entries.size()):
			var a: Dictionary = surface_entries[i]
			var pa: Vector3 = a["pos"]
			for j in range(i + 1, surface_entries.size()):
				var b: Dictionary = surface_entries[j]
				var pb: Vector3 = b["pos"]
				if pa.distance_to(pb) < 0.05:
					roll_errors.append("Surface pickups overlap (<0.05m): '%s' and '%s' at %s" % [str(a["name"]), str(b["name"]), str(pa)])

		if pill_count < min_pill_bound or pill_count > max_pill_bound:
			roll_errors.append("Sanity Pills spawned %d time(s), expected %d..%d" % [pill_count, min_pill_bound, max_pill_bound])

		if clues_node != null and safe_node != null:
			var scode := str(safe_node.get("safe_code"))
			var ccode := str(clues_node.call("get_active_code"))
			if scode != ccode or scode.length() != 4 or not scode.is_valid_int() or scode.to_int() < 1000 or scode.to_int() > 9999:
				roll_errors.append("Safe code mismatch/invalid: safe='%s' clues='%s'" % [scode, ccode])
			else:
				seen_safe_codes[scode] = true
			var active_idxs: Array = clues_node.get("_active_indices")
			var active_nodes: Array = clues_node.call("get_clue_nodes")
			if active_idxs.size() != 4 or active_nodes.size() != 4:
				roll_errors.append("Expected 4 active UV clues, found idxs=%d nodes=%d" % [active_idxs.size(), active_nodes.size()])
			else:
				var uniq_check: Dictionary = {}
				for idx_v in active_idxs:
					var iv := int(idx_v)
					if iv < 0 or iv >= clue_spots.size():
						roll_errors.append("UV clue index %d out of range 0..%d" % [iv, clue_spots.size() - 1])
					elif uniq_check.has(iv):
						roll_errors.append("Duplicate UV clue index %d in same match" % iv)
					uniq_check[iv] = true
					seen_clue_spots[iv] = true

		min_pills = mini(min_pills, pill_count)
		max_pills = maxi(max_pills, pill_count)

		if not roll_errors.is_empty():
			for err in roll_errors:
				_failures.append("[Roll %d] %s" % [roll_idx, err])
			break
		rolls_passed += 1

	if clues_node != null and safe_node != null and rolls_passed == LOOT_STRESS_ROLLS:
		if seen_safe_codes.size() < 10:
			_failures.append("Safe code randomization too low across %d rolls: %d unique (expected >= 10)" % [LOOT_STRESS_ROLLS, seen_safe_codes.size()])
		if seen_clue_spots.size() < 14:
			_failures.append("UV clue spot randomization too low across %d rolls: %d unique spots (expected >= 14)" % [LOOT_STRESS_ROLLS, seen_clue_spots.size()])

	if rolls_passed == LOOT_STRESS_ROLLS:
		print("[CI] Loot spawns stress-tested across %d random rolls (%d/%d unique items, indoor grille keys & bulky-size rules, pills %d..%d, %d containers, %d+%d+%d tables, %d/%d UV clue spots verified, %d unique safe codes across %d spots)." % [LOOT_STRESS_ROLLS, expected_items.size(), expected_items.size(), min_pills, max_pills, containers.size(), indoor_spots.size(), garage_spots.size(), barn_spots.size(), clue_spots_ok, clue_spots.size(), seen_safe_codes.size(), seen_clue_spots.size()])


func _collect_house_doors_recursive(node: Node, out: Array[Node]) -> void:
	for child in node.get_children():
		if child.has_method("configure_lock") and child.has_method("interact"):
			out.append(child)
		_collect_house_doors_recursive(child, out)


func _check_exterior_grilles() -> void:
	var doors_root := _main_inst.get_node_or_null("HouseDoors")
	if doors_root == null:
		_failures.append("HouseDoors missing from main.tscn")
		return

	var expected_keys := [
		"key_grille_living",
		"key_grille_guest",
		"key_grille_porch",
		"key_grille_garage",
		"key_grille_kitchen",
	]
	var verified: Dictionary = {}
	var all_doors: Array[Node] = []
	_collect_house_doors_recursive(doors_root, all_doors)

	for child in all_doors:
		var req_key := str(child.get("required_item_id"))
		if req_key not in expected_keys or not bool(child.get("is_locked")):
			continue
		if verified.has(req_key):
			continue

		# 1. Empty-hand attempt must keep grille locked
		_reset_actor("", false, Vector3.ZERO)
		child.call("interact", _test_actor)
		if not bool(child.get("is_locked")):
			_failures.append("Grille door '%s' (%s) unlocked empty-handed" % [child.name, req_key])
			continue

		# 2. Matching key unlocks grille and key is kept
		_reset_actor(req_key, false, Vector3.ZERO)
		child.call("interact", _test_actor)
		if bool(child.get("is_locked")):
			_failures.append("Grille door '%s' did not unlock with '%s'" % [child.name, req_key])
			continue
		if _test_actor.carried_item_id != req_key:
			_failures.append("Grille key '%s' was unexpectedly consumed" % req_key)

		# 3. Unlocked grille opens
		_reset_actor("", false, Vector3.ZERO)
		child.call("interact", _test_actor)
		if not bool(child.get("is_open")):
			_failures.append("Grille door '%s' (%s) did not open after unlocking" % [child.name, req_key])

		verified[req_key] = true

	for k in expected_keys:
		if not verified.has(k):
			_failures.append("Missing locked exterior grille using key '%s'" % k)

	print("[CI] Exterior security grilles verified (%d/%d keys)." % [verified.size(), expected_keys.size()])


func _check_front_main_gate() -> void:
	var gate := _main_inst.get_node_or_null("FrontMainGate")
	if gate == null:
		_failures.append("FrontMainGate missing from main.tscn")
		return

	_reset_actor("", false)
	gate.call("interact_from", "center", _test_actor)
	if bool(gate.get("is_open")) or not bool(gate.get("has_chain")) or not bool(gate.get("has_padlock")):
		_failures.append("FrontMainGate changed state on empty-hand interact")

	_reset_actor("bolt_cutter", false)
	gate.call("interact_from", "center", _test_actor)
	if bool(gate.get("has_chain")):
		_failures.append("FrontMainGate chain was not cut by bolt_cutter")
	if _test_actor.carried_item_id != "bolt_cutter":
		_failures.append("bolt_cutter was unexpectedly consumed at FrontMainGate")

	_reset_actor("key_front_gate", false)
	gate.call("interact_from", "center", _test_actor)
	if bool(gate.get("has_padlock")):
		_failures.append("FrontMainGate padlock was not unlocked by key_front_gate")
	if _test_actor.carried_item_id != "key_front_gate":
		_failures.append("key_front_gate was unexpectedly consumed at FrontMainGate")

	_reset_actor("gate_fuse", false)
	gate.call("interact_from", "control", _test_actor)
	if not bool(gate.get("is_powered")):
		_failures.append("FrontMainGate did not power on with gate_fuse")
	if not _test_actor.carried_item_id.is_empty():
		_failures.append("gate_fuse was not consumed at FrontMainGate")

	_reset_actor("", false)
	gate.call("interact_from", "control", _test_actor)
	if not bool(gate.get("is_open")):
		_failures.append("FrontMainGate did not open via control switch after clearing & powering")

	print("[CI] FrontMainGate escape route verified.")


func _check_back_main_gate() -> void:
	var gate := _main_inst.get_node_or_null("BackMainGate")
	if gate == null:
		_failures.append("BackMainGate missing from main.tscn")
		return

	_reset_actor("bolt_cutter", false)
	gate.call("interact_from", "center", _test_actor)
	if bool(gate.get("has_chain")):
		_failures.append("BackMainGate chain was not cut by bolt_cutter")
	if _test_actor.carried_item_id != "bolt_cutter":
		_failures.append("bolt_cutter was unexpectedly consumed at BackMainGate")

	_reset_actor("key_back_gate", false)
	gate.call("interact_from", "center", _test_actor)
	if bool(gate.get("has_padlock")):
		_failures.append("BackMainGate padlock was not unlocked by key_back_gate")
	if _test_actor.carried_item_id != "key_back_gate":
		_failures.append("key_back_gate was unexpectedly consumed at BackMainGate")

	_reset_actor("crowbar", false)
	gate.call("interact_from", "center", _test_actor)
	if bool(gate.get("has_rusted_latch")):
		_failures.append("BackMainGate rusted latch was not pried by crowbar")
	if _test_actor.carried_item_id != "crowbar":
		_failures.append("crowbar was unexpectedly consumed at BackMainGate")

	_reset_actor("", false)
	gate.call("interact_from", "center", _test_actor)
	if not bool(gate.get("is_open")):
		_failures.append("BackMainGate did not open after clearing obstacles")

	print("[CI] BackMainGate escape route verified.")


func _check_garage_car_route() -> void:
	var car := _main_inst.get_node_or_null("GarageCar") as Node3D
	if car == null:
		_failures.append("GarageCar missing from main.tscn")
		return

	if bool(car.call("is_repaired")):
		_failures.append("GarageCar should not start repaired")

	_reset_actor("", false, car.global_position)
	car.call("interact_zone", "hood", _test_actor)
	if not bool(car.get("hood_open")):
		_failures.append("GarageCar hood did not open")

	_reset_actor("car_battery", false, car.global_position)
	car.call("interact_zone", "engine_battery", _test_actor)
	if not bool(car.get("has_battery")):
		_failures.append("GarageCar did not install car_battery")
	if not _test_actor.carried_item_id.is_empty():
		_failures.append("car_battery was not consumed")

	_reset_actor("spark_plug", false, car.global_position)
	car.call("interact_zone", "engine_spark_plug", _test_actor)
	if not bool(car.get("has_spark_plug")):
		_failures.append("GarageCar did not install spark_plug")
	if not _test_actor.carried_item_id.is_empty():
		_failures.append("spark_plug was not consumed")

	var fuel_zone := car.get("_fuel_zone") as Node3D
	var fuel_pos := fuel_zone.global_position if fuel_zone != null else car.global_position
	_reset_actor("", false, fuel_pos)
	car.call("interact_zone", "fuel", _test_actor)
	if not bool(car.get("fuel_flap_open")):
		_failures.append("GarageCar fuel flap did not open")

	_reset_actor("petrol_can", true, fuel_pos)
	car.call("interact_zone", "fuel", _test_actor)
	for _i in range(8):
		if bool(car.get("has_fuel")):
			break
		car.call("_process_refuel", 0.5)
	if not bool(car.get("has_fuel")):
		_failures.append("GarageCar did not complete refueling with petrol_can")
	if not _test_actor.carried_item_id.is_empty():
		_failures.append("petrol_can was not consumed after refueling")

	var wheel_zones: Array = car.get("_wheel_zones")
	for wi in range(4):
		var w_pos := (wheel_zones[wi] as Node3D).global_position if wi < wheel_zones.size() and wheel_zones[wi] != null else car.global_position
		_reset_actor("air_gun", true, w_pos)
		car.call("interact_zone", "wheel_%d" % wi, _test_actor)
		for _step in range(8):
			var tyres: Array = car.get("tyres_inflated")
			if bool(tyres[wi]):
				break
			car.call("_process_inflate", 0.5)
		var tyres_after: Array = car.get("tyres_inflated")
		if not bool(tyres_after[wi]):
			_failures.append("GarageCar wheel_%d did not inflate with air_gun" % wi)
		if _test_actor.carried_item_id != "air_gun":
			_failures.append("air_gun was unexpectedly consumed on wheel_%d" % wi)

	if not bool(car.call("is_repaired")):
		_failures.append("GarageCar.is_repaired() returned false after all repairs completed")

	_reset_actor("", false, car.global_position)
	car.call("interact_zone", "door_0", _test_actor)
	var doors: Array = car.get("door_open")
	if not bool(doors[0]):
		_failures.append("GarageCar driver door_0 did not open")

	_reset_actor("car_key", false, car.global_position)
	car.call("interact_zone", "door_0", _test_actor)
	if not bool(car.get("is_departing")):
		_failures.append("GarageCar did not start departing with car_key")

	print("[CI] GarageCar (Evo X) escape route verified.")


func _check_stone_well_route() -> void:
	var well := _main_inst.get_node_or_null("StoneWellCrank") as Node3D
	if well == null:
		_failures.append("StoneWellCrank missing from main.tscn")
		return

	var stored_id := str(well.get("stored_item_id"))
	_reset_actor("", false, well.global_position)
	well.call("interact_from", _test_actor)
	if bool(well.get("has_crank")):
		_failures.append("StoneWellCrank attached crank with empty hand")

	_reset_actor("well_crank", false, well.global_position)
	well.call("interact_from", _test_actor)
	if not bool(well.get("has_crank")):
		_failures.append("StoneWellCrank did not attach well_crank")
	if not _test_actor.carried_item_id.is_empty():
		_failures.append("well_crank was not consumed when attached to StoneWellCrank")

	_reset_actor("", true, well.global_position)
	well.call("interact_from", _test_actor)
	for _i in range(10):
		if bool(well.get("is_raised")):
			break
		well.call("_process", 0.5)
	if not bool(well.get("is_raised")):
		_failures.append("StoneWellCrank did not finish raising bucket")
	if not stored_id.is_empty() and _main_inst.get_node_or_null("EscapeItem_%s" % stored_id) == null:
		_failures.append("StoneWellCrank did not spawn stored item 'EscapeItem_%s'" % stored_id)

	print("[CI] StoneWellCrank verified (raised item: '%s')." % stored_id)


func _check_underground_tunnel_route() -> void:
	var tunnel := _main_inst.get_node_or_null("UndergroundTunnel")
	if tunnel == null:
		_failures.append("UndergroundTunnel missing from main.tscn")
		return

	var cellar_h := tunnel.get_node_or_null("CellarTunnelEntrance")
	var shack_h := tunnel.get_node_or_null("ShackTunnelExit")
	if cellar_h == null or shack_h == null:
		_failures.append("UndergroundTunnel hatches missing (CellarTunnelEntrance / ShackTunnelExit)")
		return

	# ShackTunnelExit must block opening from underneath even with crowbar
	_reset_actor("crowbar", false, Vector3(42.0, -3.0, -1.1))
	shack_h.call("interact", _test_actor)
	if not bool(shack_h.get("is_sealed")):
		_failures.append("ShackTunnelExit opened from underneath (violates outside_only)")

	# Both hatches open from above with crowbar (crowbar kept)
	for hatch in [cellar_h, shack_h]:
		_reset_actor("crowbar", false, Vector3(0.0, 0.2, 0.0))
		hatch.call("interact", _test_actor)
		if bool(hatch.get("is_sealed")):
			_failures.append("Tunnel hatch '%s' did not pry open with crowbar" % hatch.name)
		if _test_actor.carried_item_id != "crowbar":
			_failures.append("crowbar was unexpectedly consumed at '%s'" % hatch.name)

	print("[CI] UndergroundTunnel hatches verified (outside_only block + crowbar kept).")


func _check_easter_egg_safe_puzzle() -> void:
	var attic := _main_inst.get_node_or_null("HouseAttic")
	var safe := attic.get_node_or_null("UnderStairSafe") if attic else null
	var cab_doors := attic.get_node_or_null("StorMainCabinetDoors") if attic else null
	var supply_case := attic.get_node_or_null("UnderStairSupplyCase") if attic else null
	var clues := _main_inst.get_node_or_null("UvSafeClues")
	var barn_door := _main_inst.get_node_or_null("RaisedAnimalBarn/EndPen_Combined/Door_EndPen")
	var sheep := _main_inst.get_node_or_null("RaisedAnimalBarn/EndPen_Combined/BarnDorperSheep")
	var cellar := _main_inst.get_node_or_null("BasementCellar")
	var secret_door := cellar.get_node_or_null("SecretCellarDoor") if cellar else null
	var lore_note := cellar.get_node_or_null("SecretCellarLoreNote") if cellar else null

	for pair in [
		["UnderStairSafe", safe],
		["StorMainCabinetDoors", cab_doors],
		["UnderStairSupplyCase", supply_case],
		["UvSafeClues", clues],
		["Door_EndPen", barn_door],
		["BarnDorperSheep", sheep],
		["SecretCellarDoor", secret_door],
		["SecretCellarLoreNote", lore_note],
	]:
		if pair[1] == null:
			_failures.append("Easter egg node missing: %s" % str(pair[0]))
			return

	# Ensure UV clues exist (4) and start hidden without UV light
	clues.call("update_visibility_now", 1.0)
	var clue_nodes: Array = clues.call("get_clue_nodes")
	if clue_nodes.size() != 4:
		_failures.append("Expected 4 UvSafeClues, found %d" % clue_nodes.size())
	else:
		for cn in clue_nodes:
			if cn is CanvasItem or cn is Node3D:
				if (cn as Node3D).visible:
					_failures.append("UvSafeClue '%s' must be invisible without UV Blacklight" % cn.name)

		# Verify active UV Blacklight actually reveals UvClue_1 from in front of its wall normal
		var players_grp := get_nodes_in_group("players")
		if not players_grp.is_empty() and players_grp[0] is Node3D:
			var pl := players_grp[0] as Node3D
			var fl := pl.get("flashlight") as Node3D
			var clue1 := clue_nodes[0] as Node3D
			if fl != null and is_instance_valid(fl) and is_instance_valid(clue1):
				var saved_pos := pl.global_position
				var saved_rot := pl.global_rotation
				var saved_fl_rot := fl.rotation
				var saved_has := bool(pl.get("has_flashlight"))
				var saved_mode := str(pl.get("flashlight_mode"))
				var saved_on := bool(pl.get("flashlight_is_on"))
				var saved_energy := float(pl.get("flashlight_energy"))
				var saved_slot := int(pl.get("active_slot"))
				var saved_life := int(pl.get("life_state"))

				var c_pos := clue1.global_position
				var c_nrm := clue1.global_basis.z.normalized()
				pl.set("life_state", 0)
				pl.set("has_flashlight", true)
				pl.set("flashlight_mode", "uv")
				pl.set("flashlight_is_on", true)
				pl.set("flashlight_energy", 1.8)
				pl.set("active_slot", 0)
				if c_nrm.y > 0.7:
					pl.global_position = c_pos + Vector3(0.80, -0.02, 0.0)
				else:
					pl.global_position = c_pos + c_nrm * 1.15 - Vector3(0.0, 1.40, 0.0)
				pl.call("_update_light_visibility")
				fl.look_at(c_pos, Vector3.UP)
				clues.call("update_visibility_now", 1.0)
				if not clue1.visible:
					_failures.append("UvClue_1 stayed hidden even when illuminated directly by UV Blacklight at %s" % str(c_pos))

				pl.global_position = saved_pos
				pl.global_rotation = saved_rot
				fl.rotation = saved_fl_rot
				pl.set("has_flashlight", saved_has)
				pl.set("flashlight_mode", saved_mode)
				pl.set("flashlight_is_on", saved_on)
				pl.set("flashlight_energy", saved_energy)
				pl.set("active_slot", saved_slot)
				pl.set("life_state", saved_life)
				pl.call("_update_light_visibility")
				clues.call("update_visibility_now", 2.0)
				if clue1.visible:
					_failures.append("UvClue_1 failed to hide again after UV Blacklight moved away")

	# Verify wrong code alerts noise, right code unlocks & grants reusable keyring
	var code := str(safe.get("safe_code"))
	if code.length() != 4:
		_failures.append("Invalid safe code length: '%s'" % code)
	var wrong_code := "0000" if code != "0000" else "9999"
	_reset_actor("", false, Vector3(23.45, 0.2, 10.6))
	_test_actor.set("noise_impulse", 0.0)
	_test_actor.set("noise_level", 0.0)
	var wrong_ok := bool(safe.call("submit_code", wrong_code, _test_actor))
	if wrong_ok or bool(safe.get("is_unlocked")):
		_failures.append("UnderStairSafe accepted wrong code '%s'" % wrong_code)
	if float(_test_actor.get("noise_impulse")) < 0.5:
		_failures.append("UnderStairSafe wrong code failed to emit noise impulse")

	var right_ok := bool(safe.call("submit_code", code, _test_actor))
	if not right_ok or not bool(safe.get("is_unlocked")):
		_failures.append("UnderStairSafe rejected correct code '%s'" % code)

	# Simulate player holding reusable 3-key Estate Keyring to unlock all 3 secrets
	_reset_actor("easter_egg_keyring", false, Vector3(45.0, 2.32, 29.5))
	if not bool(barn_door.get("is_locked")) or str(barn_door.get("required_item_id")) != "easter_egg_keyring":
		_failures.append("Door_EndPen must be locked with easter_egg_keyring")
	else:
		barn_door.call("interact", _test_actor)
		if bool(barn_door.get("is_locked")):
			_failures.append("Door_EndPen did not unlock with easter_egg_keyring")
		if str(_test_actor.get("carried_item_id")) != "easter_egg_keyring":
			_failures.append("easter_egg_keyring was consumed at Door_EndPen")

	if not bool(secret_door.get("is_locked")) or str(secret_door.get("required_item_id")) != "easter_egg_keyring":
		_failures.append("SecretCellarDoor must be locked with easter_egg_keyring")
	else:
		secret_door.call("interact", _test_actor)
		if bool(secret_door.get("is_locked")):
			_failures.append("SecretCellarDoor did not unlock with easter_egg_keyring")
		if str(_test_actor.get("carried_item_id")) != "easter_egg_keyring":
			_failures.append("easter_egg_keyring was consumed at SecretCellarDoor")

	supply_case.call("interact", _test_actor)
	if not bool(supply_case.get("is_unlocked")):
		_failures.append("UnderStairSupplyCase did not unlock with easter_egg_keyring")
	if str(_test_actor.get("carried_item_id")) != "easter_egg_keyring":
		_failures.append("easter_egg_keyring was consumed at UnderStairSupplyCase")

	# Verify storeroom supply case spawned 2 batteries + 1 sanity pills (then clean up test-spawned bonus pickups)
	var sb1 := _main_inst.get_node_or_null("SupplyStash_Battery_1")
	var sb2 := _main_inst.get_node_or_null("SupplyStash_Battery_2")
	var sp1 := _main_inst.get_node_or_null("SupplyStash_SanityPills")
	if sb1 == null or sb2 == null or sp1 == null:
		_failures.append("UnderStairSupplyCase did not spawn expected 2 batteries + 1 sanity pills")
	for spawned_node in [sb1, sb2, sp1]:
		if spawned_node != null and is_instance_valid(spawned_node):
			_main_inst.remove_child(spawned_node)
			spawned_node.free()

	# Verify Dorper sheep pet interaction executes cleanly (and boosts sanity if actor tracks it)
	if _test_actor.get("sanity") != null:
		_test_actor.set("sanity", 50.0)
		sheep.call("interact", _test_actor)
		if float(_test_actor.get("sanity")) <= 50.0:
			_failures.append("Petting BarnDorperSheep did not grant sanity boost")
	else:
		sheep.call("interact", _test_actor)

	print("[CI] Easter egg verified (storeroom safe, 4 UV-only clues, reusable keyring -> Dorper barn, secret cellar, supply case).")


func _prepare_attic_escape_hatch_check() -> void:
	var attic := _main_inst.get_node_or_null("HouseAttic")
	if attic == null:
		_failures.append("HouseAttic missing from main.tscn")
		return
	_attic_hatch = attic.get_node_or_null("AtticEscapeHatch") as Node3D
	if _attic_hatch == null:
		_failures.append("HouseAttic/AtticEscapeHatch missing from main.tscn")
		return

	if bool(_attic_hatch.get("is_open")):
		_failures.append("AtticEscapeHatch should start closed")

	var closed_y := _ray_floor_y(Vector3(8.10, 6.0, 10.10), Vector3(8.10, -1.0, 10.10))
	if absf(closed_y - 5.02) > 0.25:
		_failures.append("Closed AtticEscapeHatch ray hit Y=%.2f, expected ~5.02" % closed_y)

	_reset_actor("", false, Vector3(8.10, 0.0, 10.10))
	if not str(_attic_hatch.call("get_interact_prompt_for", _test_actor)).is_empty():
		_failures.append("AtticEscapeHatch should hide prompt from below (Y=0.0)")

	_reset_actor("", false, Vector3(8.10, 5.02, 10.10))
	if str(_attic_hatch.call("get_interact_prompt_for", _test_actor)).is_empty():
		_failures.append("AtticEscapeHatch should show prompt from Attic (Y=5.02)")

	_attic_hatch.call("_apply_toggle_open", false)
	if not bool(_attic_hatch.get("is_open")):
		_failures.append("AtticEscapeHatch._apply_toggle_open(false) did not set is_open=true")


func _run_escape_routes_stage2() -> void:
	if _attic_hatch == null or not is_instance_valid(_attic_hatch):
		return
	var open_y := _ray_floor_y(Vector3(8.10, 6.0, 10.10), Vector3(8.10, -1.0, 10.10))
	if open_y > 0.5 or open_y < -0.5:
		_failures.append("Open AtticEscapeHatch ray hit Y=%.2f, expected unobstructed drop to Room 6 (Y~0.0)" % open_y)
	else:
		print("[CI] AtticEscapeHatch verified (closed block + prompt height gate + open drop to Y=%.2f)." % open_y)
	_check_new_day_reset()
	_check_mobile_perf_and_shadow_layers()


func _count_scene_meshes_recursive(node: Node, stats: Dictionary, skip_intro: bool = false) -> void:
	if skip_intro and node.name == "IntroCutscene":
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			stats["meshes"] = int(stats["meshes"]) + 1
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				stats["shadow_meshes"] = int(stats["shadow_meshes"]) + 1
	elif node is OccluderInstance3D:
		stats["occluders"] = int(stats["occluders"]) + 1
		var occ := (node as OccluderInstance3D).occluder
		if occ is ArrayOccluder3D:
			var idxs: PackedInt32Array = (occ as ArrayOccluder3D).indices
			stats["wall_occ_tris"] = int(stats["wall_occ_tris"]) + (idxs.size() / 3)
	elif node is Light3D:
		stats["lights"] = int(stats["lights"]) + 1
		if (node as Light3D).shadow_enabled:
			stats["shadow_lights"] = int(stats["shadow_lights"]) + 1
	for ch in node.get_children():
		_count_scene_meshes_recursive(ch, stats, skip_intro)


func _check_mobile_perf_and_shadow_layers() -> void:
	if not bool(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling", false)):
		_failures.append("rendering/occlusion_culling/use_occlusion_culling is not enabled in project.godot")

	var occ_root := _main_inst.get_node_or_null("HouseOccluders")
	if occ_root == null:
		_failures.append("HouseOccluders node missing from main.tscn")
	else:
		var occ_count := 0
		for ch in occ_root.get_children():
			if ch is OccluderInstance3D:
				occ_count += 1
		if occ_count < 10:
			_failures.append("HouseOccluders has only %d OccluderInstance3D nodes (expected >= 10)" % occ_count)

	var total_stats := {"meshes": 0, "shadow_meshes": 0, "occluders": 0, "wall_occ_tris": 0, "lights": 0, "shadow_lights": 0}
	var gp_stats := {"meshes": 0, "shadow_meshes": 0, "occluders": 0, "wall_occ_tris": 0, "lights": 0, "shadow_lights": 0}
	_count_scene_meshes_recursive(_main_inst, total_stats, false)
	_count_scene_meshes_recursive(_main_inst, gp_stats, true)
	print("[CI] Render profile AFTER: total_meshes=%d total_shadow=%d | gameplay_meshes=%d gameplay_shadow=%d | lights=%d occluders=%d wall_occ_tris=%d" % [
		int(total_stats["meshes"]), int(total_stats["shadow_meshes"]),
		int(gp_stats["meshes"]), int(gp_stats["shadow_meshes"]),
		int(gp_stats["lights"]), int(gp_stats["occluders"]), int(gp_stats["wall_occ_tris"])
	])
	if int(gp_stats["meshes"]) >= 2600:
		_failures.append("Gameplay MeshInstance3D count %d too high (expected < 2600)" % int(gp_stats["meshes"]))
	if int(gp_stats["shadow_meshes"]) >= 1700:
		_failures.append("Gameplay shadow-casting mesh count %d too high (expected < 1700)" % int(gp_stats["shadow_meshes"]))
	if int(total_stats["meshes"]) >= 3000:
		_failures.append("Total MeshInstance3D count %d too high (expected < 3000)" % int(total_stats["meshes"]))

	# Verify per-player shadow layer isolation (Lantern never casts holder's own shadow; teammate shadows react to other flashlights)
	var player_scene := load("res://scenes/player.tscn") as PackedScene
	if player_scene == null:
		_failures.append("Could not load res://scenes/player.tscn for shadow layer check")
		return
	var p1 := player_scene.instantiate() as CharacterBody3D
	var p2 := player_scene.instantiate() as CharacterBody3D
	p1.name = "1"
	p2.name = "2"
	p1.add_to_group("players")
	p2.add_to_group("players")
	p1.set_multiplayer_authority(1)
	p2.set_multiplayer_authority(2)
	_main_inst.add_child(p1)
	_main_inst.add_child(p2)
	p1.call("_apply_player_shadow_layers")
	p2.call("_apply_player_shadow_layers")

	var b1 := int(p1.get("_shadow_layer_bit"))
	var b2 := int(p2.get("_shadow_layer_bit"))
	if b1 == 1 or b2 == 1 or b1 == b2:
		_failures.append("Invalid per-player shadow layer bits: p1=%d p2=%d (expected distinct non-Layer-1 bits)" % [b1, b2])

	var ll1 := p1.get("lantern_light") as OmniLight3D
	var ll2 := p2.get("lantern_light") as OmniLight3D
	var fl1 := p1.get("flashlight") as SpotLight3D
	var fl2 := p2.get("flashlight") as SpotLight3D
	if ll1 == null or ll2 == null or fl1 == null or fl2 == null:
		_failures.append("Missing lantern_light or flashlight on instantiated Player")
	else:
		if (ll1.light_cull_mask & b1) != 0 or (ll1.light_cull_mask & 1) == 0 or (ll1.light_cull_mask & b2) == 0:
			_failures.append("p1.lantern_light cull_mask invalid: %d (own=%d other=%d)" % [ll1.light_cull_mask, b1, b2])
		if (ll2.light_cull_mask & b2) != 0 or (ll2.light_cull_mask & 1) == 0 or (ll2.light_cull_mask & b1) == 0:
			_failures.append("p2.lantern_light cull_mask invalid: %d (own=%d other=%d)" % [ll2.light_cull_mask, b2, b1])
		if ll1.omni_shadow_mode != OmniLight3D.SHADOW_DUAL_PARABOLOID or ll2.omni_shadow_mode != OmniLight3D.SHADOW_DUAL_PARABOLOID:
			_failures.append("lantern_light omni_shadow_mode expected SHADOW_DUAL_PARABOLOID")
		if not fl1.shadow_enabled or not fl2.shadow_enabled:
			_failures.append("Player flashlight shadow_enabled must remain true")
		if (fl1.light_cull_mask & b1) != 0 or (fl1.light_cull_mask & b2) == 0:
			_failures.append("p1.flashlight cull_mask invalid: %d (own=%d other=%d)" % [fl1.light_cull_mask, b1, b2])
		if (fl2.light_cull_mask & b2) != 0 or (fl2.light_cull_mask & b1) == 0:
			_failures.append("p2.flashlight cull_mask invalid: %d (own=%d other=%d)" % [fl2.light_cull_mask, b2, b1])

	var fp_rig1 := p1.get("fp_rig") as Node
	if fp_rig1 != null:
		var stack: Array[Node] = [fp_rig1]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D and (cur as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_failures.append("fp_rig mesh '%s' still casts shadows" % cur.name)
			for ch in cur.get_children():
				stack.append(ch)

	p1.queue_free()
	p2.queue_free()

	# Verify Forward Mobile OmniLight3D budget (adaptive static culling <= 7 leaving slot for lantern, Cube_001 chunked)
	if _main_inst.has_method("_update_static_omni_culling"):
		_main_inst.call("_update_static_omni_culling", true)
	var static_vis_omnis: Array[OmniLight3D] = []
	var all_gp_meshes: Array[MeshInstance3D] = []
	var scan_stack: Array[Node] = [_main_inst]
	while not scan_stack.is_empty():
		var snode: Node = scan_stack.pop_back()
		if snode != _main_inst and snode.name == "IntroCutscene":
			continue
		if snode is OmniLight3D:
			var ol := snode as OmniLight3D
			var is_player_lantern := ol.name == "LanternLight"
			if not is_player_lantern and ol.is_visible_in_tree() and ol.light_energy > 0.001:
				static_vis_omnis.append(ol)
		elif snode is MeshInstance3D:
			var mi := snode as MeshInstance3D
			if mi.visible and mi.mesh != null:
				all_gp_meshes.append(mi)
		for ch in snode.get_children():
			scan_stack.append(ch)
	if static_vis_omnis.size() > 7:
		_failures.append("Active gameplay static OmniLight3D count %d exceeds budget 7 (Forward Mobile 8-omni limit)" % static_vis_omnis.size())
	var chunks_root := _main_inst.get_node_or_null("home/walls and floors/Cube_001_LitChunks")
	var chunk_count := 0
	if chunks_root != null:
		for ch in chunks_root.get_children():
			if ch is MeshInstance3D:
				chunk_count += 1
	if chunk_count < 6:
		_failures.append("Cube_001_LitChunks has only %d chunk meshes (expected >= 6)" % chunk_count)
	var over_budget_meshes := 0
	for mi in all_gp_meshes:
		var gaabb: AABB = mi.global_transform * mi.get_aabb()
		var hit_cnt := 0
		for ol in static_vis_omnis:
			var cpos := ol.global_position
			var closest := Vector3(
				clampf(cpos.x, gaabb.position.x, gaabb.end.x),
				clampf(cpos.y, gaabb.position.y, gaabb.end.y),
				clampf(cpos.z, gaabb.position.z, gaabb.end.z)
			)
			if closest.distance_squared_to(cpos) <= ol.omni_range * ol.omni_range:
				hit_cnt += 1
		if hit_cnt >= 8:
			over_budget_meshes += 1
	if over_budget_meshes > 0:
		_failures.append("%d gameplay meshes overlap >= 8 active static OmniLight3Ds" % over_budget_meshes)
	# Reset house decay to State 0 before running baseline lighting culling regression tests
	if _main_inst.has_method("set_house_decay_state"):
		_main_inst.call("set_house_decay_state", 0, true)
	# Doorway regression test: standing outside Master Bedroom at (4.5, 1.6, -3.0) looking inside must keep its ceiling light ON
	var prev_cam := _main_inst.get_viewport().get_camera_3d() if _main_inst.get_viewport() else null
	var test_cam := Camera3D.new()
	_main_inst.add_child(test_cam)
	test_cam.global_position = Vector3(4.5, 1.6, -3.0)
	test_cam.look_at(Vector3(-1.5, 4.1, -5.7), Vector3.UP)
	test_cam.current = true
	if _main_inst.has_method("_update_static_omni_culling"):
		_main_inst.call("_update_static_omni_culling", true)
	var house_lights := _main_inst.get_node_or_null("home/HouseLights")
	var found_master_light := false
	var master_light_vis := false
	if house_lights != null:
		for ch in house_lights.get_children():
			if ch is OmniLight3D and (ch as OmniLight3D).global_position.distance_to(Vector3(-1.5, 4.1, -5.7)) < 0.8:
				found_master_light = true
				master_light_vis = (ch as OmniLight3D).visible
				break
	if not found_master_light or not master_light_vis:
		_failures.append("Master Bedroom doorway test failed: ceiling light found=%s visible=%s" % [str(found_master_light), str(master_light_vis)])
	# Stairwell transition regression test 1: top of basement stairs looking down
	test_cam.global_position = Vector3(13.0, 1.6, 14.2)
	test_cam.look_at(Vector3(6.2, -1.5, 14.2), Vector3.UP)
	if _main_inst.has_method("_update_static_omni_culling"):
		_main_inst.call("_update_static_omni_culling", true)
	var cellar_corr_lt := _main_inst.get_node_or_null("BasementCellar/CellarCorridorLight") as OmniLight3D
	var cellar_stairs_vis := cellar_corr_lt != null and cellar_corr_lt.visible
	if not cellar_stairs_vis:
		_failures.append("Basement stairs test failed: CellarCorridorLight visible=%s" % str(cellar_stairs_vis))
	# Stairwell transition regression test 2: bottom of attic stairs looking up
	test_cam.global_position = Vector3(29.5, 1.6, 10.7)
	test_cam.look_at(Vector3(22.0, 5.5, 10.7), Vector3.UP)
	if _main_inst.has_method("_update_static_omni_culling"):
		_main_inst.call("_update_static_omni_culling", true)
	var attic_stair_lt := _main_inst.get_node_or_null("HouseAttic/AtticStairwellLight") as OmniLight3D
	var attic_east_lt := _main_inst.get_node_or_null("HouseAttic/AtticFurnishings/AtticLights/AtticBulb_East_Fixture/AtticBulb_East") as OmniLight3D
	var attic_stairs_vis := attic_stair_lt != null and attic_stair_lt.visible and attic_east_lt != null and attic_east_lt.visible
	if not attic_stairs_vis:
		_failures.append("Attic stairs test failed: stairwell_vis=%s east_vis=%s" % [str(attic_stair_lt != null and attic_stair_lt.visible), str(attic_east_lt != null and attic_east_lt.visible)])
	test_cam.current = false
	_main_inst.remove_child(test_cam)
	test_cam.free()
	if prev_cam != null and is_instance_valid(prev_cam):
		prev_cam.current = true
	if _main_inst.has_method("_update_static_omni_culling"):
		_main_inst.call("_update_static_omni_culling", true)
	# Verify freed PickupGlint entries inside _managed_static_omnis never throw freed-object cast errors
	if _main_inst.has_method("register_managed_static_omni") and _main_inst.has_method("_update_static_omni_culling"):
		var tmp_omni := OmniLight3D.new()
		_main_inst.call("register_managed_static_omni", tmp_omni, "cellar")
		tmp_omni.free()
		_main_inst.call("_update_static_omni_culling", true)

	print("[CI] Mobile perf & per-player shadow layer rules verified (p1_bit=0x%X p2_bit=0x%X, static_omnis=%d, cube_chunks=%d, over_8=%d, master_doorway=%s, cellar_stairs=%s, attic_stairs=%s)." % [b1, b2, static_vis_omnis.size(), chunk_count, over_budget_meshes, str(master_light_vis), str(cellar_stairs_vis), str(attic_stairs_vis)])

	# Verify PsxWorldDressing built and progressive decay states toggle 0 -> 1 -> 2 -> 0 cleanly
	var pwd := _main_inst.get_node_or_null("PsxWorldDressing")
	if pwd == null:
		_failures.append("PsxWorldDressing missing from main.tscn")
	else:
		var ds1 := pwd.get_node_or_null("PsxDynamicDecay/DecayState1") as Node3D
		var ds2 := pwd.get_node_or_null("PsxDynamicDecay/DecayState2") as Node3D
		if ds1 == null or ds2 == null:
			_failures.append("PsxWorldDressing missing DecayState1 or DecayState2 nodes")
		else:
			pwd.call("set_decay_state", 0)
			if ds1.visible or ds2.visible:
				_failures.append("PsxWorldDressing state 0 should hide both DecayState1 and DecayState2")
			pwd.call("set_decay_state", 1)
			if not ds1.visible or ds2.visible:
				_failures.append("PsxWorldDressing state 1 should show DecayState1 only")
			pwd.call("set_decay_state", 2)
			if not ds1.visible or not ds2.visible:
				_failures.append("PsxWorldDressing state 2 should show both DecayState1 and DecayState2")
			pwd.call("set_decay_state", 0)

	# Verify progressive blackout toggles cleanly across State 0 -> 1 -> 2 -> 0
	var he: Variant = _main_inst.get("house_env")
	var lt_liv := _main_inst.get_node_or_null("home/HouseLights/RoomLight_Living") as OmniLight3D
	var lt_door := _main_inst.get_node_or_null("home/HouseLights/RoomLight_LivingDoor") as OmniLight3D
	var lt_hall := _main_inst.get_node_or_null("home/HouseLights/RoomLight_FamilyHall") as OmniLight3D
	var lt_attic_st := _main_inst.get_node_or_null("HouseAttic/AtticStairwellLight") as OmniLight3D
	var m_s1: StandardMaterial3D = he.get("mat_lamp_indoor_s1") if he != null else null
	var m_s2: StandardMaterial3D = he.get("mat_lamp_indoor_s2") if he != null else null
	if lt_liv == null or lt_door == null or lt_hall == null or lt_attic_st == null or m_s1 == null or m_s2 == null:
		_failures.append("Progressive blackout setup missing expected named lights or lamp materials")
	elif _main_inst.has_method("set_house_decay_state"):
		_main_inst.call("set_house_decay_state", 0, true)
		if not m_s1.emission_enabled or not m_s2.emission_enabled:
			_failures.append("Blackout state 0 should keep indoor lamp bulbs emissive")
		_main_inst.call("set_house_decay_state", 1, true)
		if lt_liv.visible or lt_door.visible or m_s1.emission_enabled:
			_failures.append("Blackout state 1 should kill S1 lights and bulb emission")
		if not m_s2.emission_enabled:
			_failures.append("Blackout state 1 should keep S2 surviving bulbs faintly emissive")
		var hall_base_e := -1.0
		var managed_list: Array = _main_inst.get("_managed_static_omnis")
		for e in managed_list:
			if e.get("node") == lt_hall:
				hall_base_e = float(e.get("base_energy", -1.0))
				break
		if hall_base_e <= 0.1 or hall_base_e >= 0.6:
			_failures.append("Blackout state 1 expected dimmed RoomLight_FamilyHall base_energy in (0.1, 0.6), got %.3f" % hall_base_e)
		_main_inst.call("set_house_decay_state", 2, true)
		if lt_liv.visible or lt_hall.visible or lt_attic_st.visible or m_s1.emission_enabled or m_s2.emission_enabled:
			_failures.append("Blackout state 2 should kill all indoor lights and bulb emissions")
		var lt_barn := _main_inst.get_node_or_null("RaisedAnimalBarn/BarnUpperLanternLight") as OmniLight3D
		var lt_shack := _main_inst.get_node_or_null("GarageBackShack/ShackCeilingLight") as OmniLight3D
		var lt_tunnel := _main_inst.get_node_or_null("UndergroundTunnel/TunnelLight_1") as OmniLight3D
		var lt_zoo := _main_inst.get_node_or_null("ExteriorSideYards/MiniZoo/MiniZooLight") as OmniLight3D
		var lt_cellar := _main_inst.get_node_or_null("BasementCellar/CellarCorridorLight") as OmniLight3D
		var lt_secret := _main_inst.get_node_or_null("BasementCellar/SecretCellarLight") as OmniLight3D
		if lt_barn == null or lt_shack == null or lt_tunnel == null or lt_zoo == null or lt_cellar == null or lt_secret == null:
			_failures.append("Compound blackout verification missing one or more expected lights")
		else:
			if lt_barn.visible or lt_shack.visible or lt_tunnel.visible or lt_zoo.visible:
				_failures.append("Blackout state 2 should turn off barn, shack, tunnel, and mini zoo lights")
			var cellar_found := false
			var secret_found := false
			for e in managed_list:
				var en = e.get("node")
				if en == lt_cellar:
					cellar_found = true
					if bool(e.get("blackout_off", false)) or float(e.get("base_energy", 0.0)) <= 0.1:
						_failures.append("Blackout state 2 must keep CellarCorridorLight dimmed (base_energy > 0.1, not off), got %.3f" % float(e.get("base_energy", 0.0)))
				elif en == lt_secret:
					secret_found = true
					if not is_equal_approx(float(e.get("base_energy", -1.0)), float(e.get("orig_base_energy", -2.0))):
						_failures.append("Blackout state 2 must leave SecretCellarLight candles untouched (%.3f vs %.3f)" % [float(e.get("base_energy", -1.0)), float(e.get("orig_base_energy", -2.0))])
			if not cellar_found or not secret_found:
				_failures.append("CellarCorridorLight or SecretCellarLight missing from _managed_static_omnis")
		_main_inst.call("set_house_decay_state", 0, true)
		if not m_s1.emission_enabled or not m_s2.emission_enabled:
			_failures.append("Blackout restore to state 0 should re-enable indoor lamp bulb emissions")
		print("[CI] Progressive blackout verified (State 0 ON -> State 1 partial/dim hall=%.2f -> State 2 total indoor/compound blackout, cellar dimmed, candles untouched -> State 0 restored)." % hall_base_e)

	# Verify world-state sync helpers, State 2 via _apply_unlock, and cell flashlight idempotency
	for req_method in ["_sync_world_state_to_peer", "_rpc_sync_house_decay_state", "_rpc_sync_enemy_revealed"]:
		if not _main_inst.has_method(req_method):
			_failures.append("main.gd missing required multiplayer sync method: %s" % req_method)
	var secret_door := _main_inst.get_node_or_null("BasementCellar/SecretCellarDoor")
	if secret_door != null and secret_door.has_method("_apply_unlock") and m_s1 != null and m_s2 != null and _main_inst.has_method("set_house_decay_state"):
		var prev_intro: bool = bool(_main_inst.get("intro_active"))
		_main_inst.set("intro_active", false)
		_main_inst.call("set_house_decay_state", 0, true)
		secret_door.call("_apply_unlock")
		var ds2_chk: Node3D = pwd.get_node_or_null("PsxDynamicDecay/DecayState2") as Node3D if pwd != null else null
		var retro_rect := _main_inst.get("_retro_rect") as ColorRect
		var retro_mat := retro_rect.material as ShaderMaterial if retro_rect != null else null
		if not bool(_main_inst.get("_decay_transition_active")) or int(_main_inst.get("_current_house_decay_state")) != 2:
			_failures.append("SecretCellarDoor._apply_unlock() must start animated transition to house decay State 2")
		_main_inst.call("_step_decay_transition", 0.25)
		if ds2_chk != null and ds2_chk.visible:
			_failures.append("DecayState2 must remain hidden during Beat 1 electrical surge before blackout cut")
		_main_inst.call("_step_decay_transition", 0.32)
		var mid_dropout: float = float(retro_mat.get_shader_parameter("decay_dropout")) if retro_mat != null else 0.0
		if mid_dropout < 0.90:
			_failures.append("Expected peak VHS blackout dropout >= 0.90 at swap time (t=0.57), got %.3f" % mid_dropout)
		if ds2_chk != null and not ds2_chk.visible:
			_failures.append("DecayState2 must become visible during Beat 2 peak blackout cut (t=0.57)")
		_main_inst.call("_step_decay_transition", 0.60)
		var end_dropout: float = float(retro_mat.get_shader_parameter("decay_dropout")) if retro_mat != null else 1.0
		if bool(_main_inst.get("_decay_transition_active")) or end_dropout > 0.001 or m_s1.emission_enabled or m_s2.emission_enabled:
			_failures.append("Animated decay transition did not finish cleanly to State 2 blackout (active=%s, dropout=%.3f)" % [str(_main_inst.get("_decay_transition_active")), end_dropout])
		_main_inst.call("set_house_decay_state", 0, true)
		_main_inst.set("intro_active", prev_intro)
	var cellar_node := _main_inst.get_node_or_null("BasementCellar")
	if cellar_node != null and _main_inst.has_method("_spawn_cell_flashlight_local"):
		var had_cell0 := cellar_node.has_node("CellFlashlight_0")
		var count_before := cellar_node.get_child_count()
		_main_inst.call("_spawn_cell_flashlight_local", 0, "battery", 1)
		var count_after_first := cellar_node.get_child_count()
		_main_inst.call("_spawn_cell_flashlight_local", 0, "battery", 1)
		var count_after_second := cellar_node.get_child_count()
		if not cellar_node.has_node("CellFlashlight_0"):
			_failures.append("_spawn_cell_flashlight_local did not keep exact node name CellFlashlight_0 on re-sync")
		if count_after_second != count_after_first:
			_failures.append("_spawn_cell_flashlight_local duplicated node on re-sync (%d -> %d)" % [count_after_first, count_after_second])
		if not had_cell0:
			var spawned_f := cellar_node.get_node_or_null("CellFlashlight_0")
			if spawned_f != null:
				cellar_node.remove_child(spawned_f)
				spawned_f.free()
			if cellar_node.get_child_count() != count_before:
				_failures.append("CellFlashlight_0 idempotency cleanup left unexpected cellar child count")
		print("[CI] World-state sync & cell flashlight idempotency checks passed.")

	# Verify GarageBackShack outward East backyard door
	var shack_east_leaf := _main_inst.get_node_or_null("GarageBackShack/Shack_EastDoor/Shack_EastDoor_Leaf") as Node3D
	if shack_east_leaf == null:
		_failures.append("GarageBackShack/Shack_EastDoor/Shack_EastDoor_Leaf missing")
	else:
		if bool(shack_east_leaf.get("is_locked")):
			_failures.append("Shack_EastDoor_Leaf must start unlocked")
		if not is_equal_approx(float(shack_east_leaf.get("swing_dir")), 1.0):
			_failures.append("Shack_EastDoor_Leaf swing_dir must be +1.0 to swing outward East (+X)")
		if _main_inst.get_node_or_null("GarageBackShack/ShackStorageCabinet") == null:
			_failures.append("GarageBackShack/ShackStorageCabinet missing in extended L-shaped wing")
		if _main_inst.get_node_or_null("GarageBackShack/ShackToolDresser") == null:
			_failures.append("GarageBackShack/ShackToolDresser missing in extended L-shaped wing")
		if _main_inst.get_node_or_null("GarageBackShack/ShackHidingWardrobe") == null:
			_failures.append("GarageBackShack/ShackHidingWardrobe missing in extended L-shaped wing")
		var pa_scr_wing := ResourceLoader.load("res://scripts/player/player_audio.gd") as Script
		if pa_scr_wing != null and str(pa_scr_wing.call("detect_surface", Vector3(47.5, 0.2, -2.3))) != "concrete":
			_failures.append("Extended GarageBackShack wing floor must detect as 'concrete' footsteps")
		print("[CI] Shack_EastDoor & extended L-shaped storeroom wing verified.")


func _check_enemy_pathfinding_and_stealth() -> void:
	var ponti := _main_inst.get_node_or_null("Pontianak") as CharacterBody3D
	var pocong := _main_inst.get_node_or_null("Pocong")
	if ponti == null:
		_failures.append("Pontianak missing from main.tscn")
		return
	if pocong == null:
		_failures.append("Pocong missing from main.tscn")
		return

	# 1. Unlock & open Ext_FrontLiving grille + inner glass door (note: unlocking grille permanently unlocks portal)
	var living_grp := _main_inst.get_node_or_null("HouseDoors/Ext_FrontLiving")
	if living_grp != null:
		for ch in living_grp.get_children():
			if ch.get("door_kind") != null:
				var dk := int(ch.get("door_kind"))
				if (dk == 1 or dk == 3) and bool(ch.get("is_locked")) and ch.has_method("unlock_door"):
					ch.call("unlock_door")
				if ch.has_method("open_for_enemy") and not bool(ch.get("is_open")):
					ch.call("open_for_enemy")
	var open_portals: Array = ponti.call("get_open_exterior_portals")
	var found_living := false
	for p_info in open_portals:
		if str((p_info as Dictionary).get("name", "")) == "Ext_FrontLiving":
			found_living = true
			break
	if not found_living:
		_failures.append("Pontianak did not detect Ext_FrontLiving as open after grille & glass opened")
	ponti.call("_sync_portal_edges", open_portals)
	var astar := ponti.get("_astar") as AStar3D
	if astar == null or not astar.are_points_connected(1, 20):
		_failures.append("Pontianak _astar did not connect Ext_FrontLiving portal edge (1, 20)")

	# 2. Bake physics indoor AStarGrid2D and verify stairwell blocked + all rooms/portals reachable
	ponti.call("_ensure_indoor_grid_baked")
	var walkable_count := int(ponti.get("_indoor_walkable_count"))
	if walkable_count <= 1500:
		_failures.append("Pontianak indoor grid walkable count too low: %d (expected >1500)" % walkable_count)

	var grid := ponti.get("_indoor_grid") as AStarGrid2D
	if grid == null:
		_failures.append("Pontianak _indoor_grid is null after bake")
		return

	var stair_cell: Vector2i = ponti.call("_world_to_grid_cell", Vector3(12.0, 0.2, 14.1))
	if not grid.is_point_solid(stair_cell):
		_failures.append("Pontianak indoor grid failed to block BasementCellar stairwell opening at (12.0, 14.1)")

	var hub_cell: Vector2i = ponti.call("_find_nearest_walkable_cell", Vector3(11.5, 0.2, 2.5))
	if hub_cell.x < 0:
		_failures.append("Pontianak could not find walkable hub cell in Living Room 6")
	else:
		var reach_targets := {
			"Room1_Master": Vector3(0.5, 0.2, -3.0),
			"Room3_Bed": Vector3(0.5, 0.2, 6.3),
			"Room5_Suite": Vector3(0.5, 0.2, 16.8),
			"Room8_Parlor": Vector3(32.5, 0.2, -6.0),
			"Room10_Dining": Vector3(23.5, 0.2, 2.5),
			"Room12_Bed": Vector3(12.5, 0.2, 17.5),
			"Room15_Bed": Vector3(23.8, 0.2, 18.0),
			"Room16_Kitchen": Vector3(33.5, 0.2, 16.5),
		}
		var ponti_consts: Dictionary = (ponti.get_script() as Script).get_script_constant_map()
		var portals_const: Array = ponti_consts.get("EXTERIOR_PORTALS", [])
		for p_dict in portals_const:
			var d := p_dict as Dictionary
			reach_targets["Portal_%s" % str(d.get("name", ""))] = d.get("inside", Vector3.ZERO)

		for t_name in reach_targets.keys():
			var t_pos: Vector3 = reach_targets[t_name]
			var t_cell: Vector2i = ponti.call("_find_nearest_walkable_cell", t_pos)
			if t_cell.x < 0:
				_failures.append("Pontianak grid has no walkable cell near %s (%s)" % [t_name, str(t_pos)])
				continue
			var path: PackedVector2Array = grid.get_point_path(hub_cell, t_cell)
			if path.is_empty():
				_failures.append("Pontianak indoor AStarGrid2D has no path from Living Room 6 to %s (%s)" % [t_name, str(t_pos)])

	# 3. Live multi-room chase & anti-spin simulation
	ponti.call("set_active", false)
	ponti.global_position = Vector3(11.5, 0.2, 2.5)
	ponti.set("relocate_count", 0)
	ponti.set("_smooth_move_dir", Vector3.ZERO)
	ponti.set("_stuck_anchor", ponti.global_position)
	ponti.set("_stuck_timer", 0.0)
	ponti.set("_nav_path", PackedVector3Array())
	ponti.set("_nav_repath_timer", 0.0)

	var legs := [
		{"name": "Living->Room1", "goal": Vector3(0.5, 0.2, -3.0)},
		{"name": "Room1->Room10", "goal": Vector3(23.5, 0.2, 2.5)},
		{"name": "Room10->Room16", "goal": Vector3(33.5, 0.2, 16.5)},
		{"name": "Room16->Room15", "goal": Vector3(23.8, 0.2, 18.0)},
	]
	var dt := 1.0 / 60.0
	var total_reversals := 0
	for leg in legs:
		var leg_name := str(leg["name"])
		var goal: Vector3 = leg["goal"]
		var prev_pos := ponti.global_position
		var prev_dir := Vector2.ZERO
		var reversals := 0
		var arrived := false
		for step in range(1200):
			ponti.call("step_nav_chase_sim", goal, dt)
			if Vector2(ponti.global_position.x - goal.x, ponti.global_position.z - goal.z).length() <= 1.6:
				arrived = true
				break
			if (step + 1) % 20 == 0:
				var d2 := Vector2(ponti.global_position.x - prev_pos.x, ponti.global_position.z - prev_pos.z)
				prev_pos = ponti.global_position
				if d2.length() > 0.12:
					var cur_dir := d2.normalized()
					if prev_dir.length_squared() > 0.5 and prev_dir.dot(cur_dir) < -0.42:
						reversals += 1
					prev_dir = cur_dir
		total_reversals += reversals
		if not arrived:
			_failures.append("Pontianak chase leg %s failed to reach %s (ended at %s)" % [leg_name, str(goal), str(ponti.global_position)])
		if reversals > 2:
			_failures.append("Pontianak chase leg %s oscillated/spun (%d sharp reversals)" % [leg_name, reversals])

	if int(ponti.get("relocate_count")) != 0:
		_failures.append("Pontianak triggered stuck-relocate %d time(s) during indoor chase" % int(ponti.get("relocate_count")))

	# 3b. Regression test: Pontianak must cross Ext_FrontLiving smoothly both ways without twisting/oscillating
	for p_test in [
		{"name": "Ext_FrontLiving_OutToIn", "start": Vector3(10.33, 0.2, -13.8), "goal": Vector3(10.33, 0.2, -5.0), "dir_z": 1.0, "target_z": -8.8},
		{"name": "Ext_FrontLiving_InToOut", "start": Vector3(10.33, 0.2, -8.0), "goal": Vector3(10.33, 0.2, -15.5), "dir_z": -1.0, "target_z": -12.5},
	]:
		ponti.global_position = p_test["start"]
		ponti.set("relocate_count", 0)
		ponti.set("_smooth_move_dir", Vector3.ZERO)
		ponti.set("_stuck_anchor", ponti.global_position)
		ponti.set("_stuck_timer", 0.0)
		ponti.set("_nav_path", PackedVector3Array())
		ponti.set("_nav_repath_timer", 0.0)
		ponti.set("_crossing_portal_name", "")
		ponti.set("_crossing_portal_exit", Vector3.ZERO)
		var p_goal: Vector3 = p_test["goal"]
		var p_dir_z: float = float(p_test["dir_z"])
		var p_target_z: float = float(p_test["target_z"])
		var crossed := false
		var back_reversals := 0
		for _step in range(180):
			ponti.call("step_nav_chase_sim", p_goal, 0.03)
			var vz: float = (ponti.velocity as Vector3).z
			if p_dir_z > 0.0 and ponti.global_position.z > -12.6 and vz < -0.15:
				back_reversals += 1
			elif p_dir_z < 0.0 and ponti.global_position.z < -9.0 and vz > 0.15:
				back_reversals += 1
			if (p_dir_z > 0.0 and ponti.global_position.z >= p_target_z) or (p_dir_z < 0.0 and ponti.global_position.z <= p_target_z):
				crossed = true
				break
		if not crossed:
			_failures.append("Pontianak portal test %s failed to cross (ended at %s)" % [str(p_test["name"]), str(ponti.global_position)])
		if back_reversals > 0:
			_failures.append("Pontianak portal test %s oscillated backward %d frame(s)" % [str(p_test["name"]), back_reversals])
		if int(ponti.get("relocate_count")) != 0:
			_failures.append("Pontianak portal test %s triggered stuck-relocate" % str(p_test["name"]))
	ponti.set("_crossing_portal_name", "")
	ponti.set("_crossing_portal_exit", Vector3.ZERO)
	ponti.set("relocate_count", 0)

	# Confirm interior doors along chase routes were pushed open
	for d_name in ["Int_Room1_Master", "Int_Room15_Bedroom"]:
		var grp := _main_inst.get_node_or_null("HouseDoors/%s" % d_name)
		var any_open := false
		if grp != null:
			for ch in grp.get_children():
				if ch.has_method("open_for_enemy") and bool(ch.get("is_open")):
					any_open = true
					break
		if not any_open:
			_failures.append("Pontianak did not push open interior door '%s' during multi-room chase" % d_name)

	# 4. Pontianak LOS & noise alert checks
	ponti.global_position = Vector3(11.5, 0.2, 2.5)
	_reset_actor("", false, Vector3(11.5, 0.2, 5.0))
	if not bool(ponti.call("_has_line_of_sight", _test_actor)):
		_failures.append("Pontianak LOS failed on unobstructed indoor line")
	_reset_actor("", false, Vector3(0.5, 0.2, -3.0))
	if bool(ponti.call("_has_line_of_sight", _test_actor)):
		_failures.append("Pontianak LOS falsely saw through solid interior wall")

	ponti.call("set_active", true)
	ponti.set("_has_investigate_pos", false)
	ponti.call("alert_to_noise", Vector3(14.0, 0.2, 4.0), 1.0)
	if not bool(ponti.get("_has_investigate_pos")):
		_failures.append("Pontianak.alert_to_noise() did not set investigate target")
	ponti.call("set_active", false)

	# 5. Pocong strict hiding immunity rules
	_test_actor.hide_mode = 3
	_test_actor.is_hiding = false
	_test_actor.hiding_spot = null
	if bool(pocong.call("_is_player_hiding", _test_actor)):
		_failures.append("Pocong treated mid-crawl player (hide_mode=3) as hidden")

	var test_wardrobe := _main_inst.get_node_or_null("HouseFurniture/Room1_MasterBedroom/MasterWardrobe")
	if test_wardrobe == null:
		for hs in get_nodes_in_group("hiding_spots"):
			if is_instance_valid(hs) and hs.has_method("is_wardrobe_closed"):
				test_wardrobe = hs
				break
	if test_wardrobe != null:
		test_wardrobe.set("wardrobe_doors_open", true)
		_test_actor.hide_mode = 1
		_test_actor.is_hiding = true
		_test_actor.hiding_spot = test_wardrobe
		if bool(pocong.call("_is_player_hiding", _test_actor)):
			_failures.append("Pocong granted hiding immunity inside an open wardrobe")
		test_wardrobe.set("wardrobe_doors_open", false)

	_test_actor.hide_mode = 2
	_test_actor.is_hiding = true
	_test_actor.hiding_spot = null
	if not bool(pocong.call("_is_player_hiding", _test_actor)):
		_failures.append("Pocong failed to recognize under-bed hiding (hide_mode=2)")

	# 6. Pocong spawn-spot clearance check across all SPAWN_SPOTS
	var pocong_consts: Dictionary = (pocong.get_script() as Script).get_script_constant_map()
	var spawn_spots: Array = pocong_consts.get("SPAWN_SPOTS", [])
	var space := _main_inst.get_world_3d().direct_space_state
	var ex_rids: Array[RID] = [ponti.get_rid()]
	if pocong is CollisionObject3D:
		ex_rids.append((pocong as CollisionObject3D).get_rid())
	for p in get_nodes_in_group("players"):
		if is_instance_valid(p) and p is CollisionObject3D:
			ex_rids.append((p as CollisionObject3D).get_rid())

	var cyl := CylinderShape3D.new()
	cyl.radius = 0.28
	cyl.height = 1.40
	var shape_q := PhysicsShapeQueryParameters3D.new()
	shape_q.shape = cyl
	shape_q.collision_mask = 1
	shape_q.exclude = ex_rids

	var clear_spots := 0
	for spot_var in spawn_spots:
		var spot := spot_var as Vector3
		var floor_q := PhysicsRayQueryParameters3D.create(
			Vector3(spot.x, 0.65, spot.z),
			Vector3(spot.x, -0.35, spot.z),
			1
		)
		floor_q.exclude = ex_rids
		var floor_hit := space.intersect_ray(floor_q)
		if floor_hit.is_empty():
			_failures.append("Pocong spawn spot %s has no floor underneath" % str(spot))
			continue
		var fy := (floor_hit["position"] as Vector3).y
		if fy < -0.20 or fy > 0.40:
			_failures.append("Pocong spawn spot %s floor height Y=%.2f outside -0.20..0.40" % [str(spot), fy])
			continue
		shape_q.transform = Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.95, spot.z))
		var hits := space.intersect_shape(shape_q, 1)
		if not hits.is_empty():
			var blocker_obj := hits[0].get("collider") as Node
			var blocker_name := str(blocker_obj.name) if blocker_obj != null else "unknown"
			_failures.append("Pocong spawn spot %s clips into '%s'" % [str(spot), blocker_name])
			continue
		clear_spots += 1

	# 7. Pocong already-manifested hiding immunity & stare-to-vanish lifecycle
	_test_actor.add_to_group("players")
	_test_actor.set_multiplayer_authority(99)
	pocong.call("set_active", true)

	# Case A: hiding BEFORE manifestation -> immune
	_test_actor.hide_mode = 2
	_test_actor.is_hiding = true
	_test_actor.hiding_spot = null
	pocong.call("_manifest_at_position", Vector3(12.0, 0.2, 3.5), null)
	if not (pocong.get("_manifest_immune_peers") as Dictionary).has(99):
		_failures.append("Pocong did not grant immunity to player hiding before manifestation")
	pocong.call("report_player_staring", 99, true)
	if bool(pocong.get("is_chasing")) or (pocong.get("_staring_peers") as Dictionary).has(99):
		_failures.append("Pocong entered chase or registered stare on immune hidden player")

	# Case B: exposed at manifestation -> stare triggers chase, look away vanishes into cooldown
	_test_actor.hide_mode = 0
	_test_actor.is_hiding = false
	pocong.call("_manifest_at_position", Vector3(12.0, 0.2, 3.5), null)
	if (pocong.get("_manifest_immune_peers") as Dictionary).has(99):
		_failures.append("Pocong wrongly granted immunity to exposed player at manifestation")
	pocong.call("report_player_staring", 99, true)
	if not bool(pocong.get("is_chasing")) or not (pocong.get("_staring_peers") as Dictionary).has(99):
		_failures.append("Pocong did not enter chase when stared at by exposed player")
	pocong.call("report_player_staring", 99, false)
	if bool(pocong.get("is_manifested")) or bool(pocong.get("is_chasing")) or float(pocong.get("_cooldown_timer")) < 39.0:
		_failures.append("Pocong did not vanish cleanly into spotted cooldown after player looked away")

	pocong.call("set_active", false)
	_test_actor.remove_from_group("players")
	_test_actor.set_multiplayer_authority(1)
	_test_actor.hide_mode = 0
	_test_actor.is_hiding = false
	_test_actor.hiding_spot = null

	print("[CI] Enemy pathfinding & stealth verified (grid=%d cells, portal gating, 4 chase legs, reversals=%d, relocates=0, LOS/noise, Pocong %d/%d spots + hiding + stare/vanish)." % [walkable_count, total_reversals, clear_spots, spawn_spots.size()])
	_check_pontianak_full_house_roaming(ponti)


func _snapshot_door_states() -> Array[Dictionary]:
	var snap: Array[Dictionary] = []
	for root_name: String in ["HouseDoors", "HouseAttic", "BasementCellar", "ExteriorSideYards", "GarageBackShack", "RaisedAnimalBarn"]:
		var r := _main_inst.get_node_or_null(root_name)
		if r == null:
			continue
		var stack: Array[Node] = [r]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur.has_method("open_for_enemy"):
				snap.append({
					"node": cur,
					"locked": bool(cur.get("is_locked")) if cur.get("is_locked") != null else false,
					"open": bool(cur.get("is_open")) if cur.get("is_open") != null else false,
				})
			for ch in cur.get_children():
				stack.append(ch)
	return snap


func _restore_door_states(snap: Array[Dictionary]) -> void:
	for entry: Dictionary in snap:
		var d: Node = entry["node"]
		if not is_instance_valid(d):
			continue
		var want_locked: bool = bool(entry["locked"])
		var want_open: bool = bool(entry["open"])
		if d.get("is_locked") != null:
			d.set("is_locked", want_locked)
			var pad := d.get_node_or_null("Padlock")
			if pad is Node3D:
				(pad as Node3D).visible = want_locked
		if d.get("is_open") != null and bool(d.get("is_open")) != want_open:
			if want_open and d.has_method("open_for_enemy"):
				d.call("open_for_enemy")
			elif not want_open and d.has_method("close_for_new_day"):
				d.call("close_for_new_day")
		if d.get("_tween") != null:
			var tw = d.get("_tween")
			if tw is Tween and is_instance_valid(tw) and (tw as Tween).is_running():
				(tw as Tween).kill()
		if d.get("_col_shape") != null:
			var cs = d.get("_col_shape")
			if cs is CollisionShape3D and is_instance_valid(cs):
				(cs as CollisionShape3D).disabled = false


func _force_close_door_instant(d: Node) -> void:
	if d == null or not is_instance_valid(d):
		return
	if d.has_method("close_for_new_day"):
		d.call("close_for_new_day")
	else:
		d.set("is_open", false)
	if d.get("_col_shape") != null:
		var cs = d.get("_col_shape")
		if cs is CollisionShape3D and is_instance_valid(cs):
			(cs as CollisionShape3D).disabled = false


func _check_pontianak_full_house_roaming(ponti: CharacterBody3D) -> void:
	var door_snap := _snapshot_door_states()
	var prev_revealed: bool = bool(_main_inst.get("enemy_revealed"))
	var prev_ponti_pos: Vector3 = ponti.global_position
	var prev_ponti_active: bool = bool(ponti.get("is_active"))

	ponti.call("set_active", false)
	ponti.set("_doors_cached", false)

	# === A. First Exterior Door Unlock & Permanent Access Rule ===
	var doors_root := _main_inst.get_node_or_null("HouseDoors")
	var living_grille: Node = null
	var living_glass: Node = null
	if doors_root != null:
		for grp in doors_root.get_children():
			if not str(grp.name).begins_with("Ext_"):
				continue
			for ch in grp.get_children():
				if ch.get("door_kind") == null:
					continue
				_force_close_door_instant(ch)
				var dk := int(ch.get("door_kind"))
				if dk == 1 or dk == 3:
					ch.set("is_locked", true)
					if str(grp.name) == "Ext_FrontLiving" and living_grille == null:
						living_grille = ch
				elif str(grp.name) == "Ext_FrontLiving" and living_glass == null:
					living_glass = ch

	_main_inst.set("enemy_revealed", false)
	var closed_portals: Array = ponti.call("get_open_exterior_portals")
	if not closed_portals.is_empty():
		_failures.append("Pontianak saw open exterior portals when all Ext_* grilles were locked (%d)" % closed_portals.size())
	ponti.call("_sync_portal_edges", closed_portals)
	var out_pool: Array = ponti.call("_get_active_patrol_pool", false, closed_portals)
	if out_pool.size() != 10:
		_failures.append("Pontianak patrol pool with locked exterior doors expected 10 outside waypoints, got %d" % out_pool.size())
	var astar := ponti.get("_astar") as AStar3D
	if astar != null:
		for pair_var in (ponti.get("_portal_edge_ids") as Dictionary).values():
			var pair := pair_var as Vector2i
			if astar.are_points_connected(pair.x, pair.y):
				_failures.append("Pontianak _astar portal edge (%d, %d) connected while locked" % [pair.x, pair.y])

	# Unlock Ext_FrontLiving grille while leaving BOTH grille and inner glass CLOSED
	if living_grille != null:
		living_grille.call("unlock_door")
	if not bool(_main_inst.get("enemy_revealed")):
		_failures.append("Unlocking first exterior grille (Ext_FrontLiving) did not trigger reveal_enemy()")
	var unlocked_portals: Array = ponti.call("get_open_exterior_portals")
	var living_found := false
	for p_info in unlocked_portals:
		if str((p_info as Dictionary).get("name", "")) == "Ext_FrontLiving":
			living_found = true
			break
	if not living_found:
		_failures.append("Pontianak did not treat unlocked-but-closed Ext_FrontLiving as permanently passable")
	ponti.call("_sync_portal_edges", unlocked_portals)
	var full_pool: Array = ponti.call("_get_active_patrol_pool", false, unlocked_portals)
	if full_pool.size() <= 10:
		_failures.append("Pontianak patrol pool did not expand to include indoor/cellar/attic waypoints after exterior unlock (size=%d)" % full_pool.size())

	# Out -> In through CLOSED unlocked grille + CLOSED glass door
	ponti.global_position = Vector3(10.33, 0.04, -13.8)
	ponti.set("relocate_count", 0)
	ponti.set("_smooth_move_dir", Vector3.ZERO)
	ponti.set("_stuck_anchor", ponti.global_position)
	ponti.set("_stuck_timer", 0.0)
	ponti.set("_nav_path", PackedVector3Array())
	ponti.set("_nav_repath_timer", 0.0)
	ponti.set("_crossing_portal_name", "")
	ponti.set("_crossing_portal_exit", Vector3.ZERO)
	ponti.set("_crossing_stair_name", "")
	var crossed_in := false
	var rev_in := 0
	for _s in range(260):
		ponti.call("step_nav_chase_sim", Vector3(10.33, 0.04, -5.0), 0.025)
		if ponti.global_position.z > -12.6 and (ponti.velocity as Vector3).z < -0.15:
			rev_in += 1
		if ponti.global_position.z >= -8.8:
			crossed_in = true
			break
	if not crossed_in:
		_failures.append("Pontianak failed to push open closed unlocked Ext_FrontLiving (Out->In), ended at %s" % str(ponti.global_position))
	if rev_in > 0:
		_failures.append("Pontianak oscillated backward %d frame(s) crossing closed unlocked Ext_FrontLiving Out->In" % rev_in)
	if int(ponti.get("relocate_count")) != 0:
		_failures.append("Pontianak relocated %d time(s) crossing Ext_FrontLiving Out->In" % int(ponti.get("relocate_count")))
	if living_grille != null and not bool(living_grille.get("is_open")):
		_failures.append("Pontianak did not push open unlocked Ext_FrontLiving outer grille")
	if living_glass != null and not bool(living_glass.get("is_open")):
		_failures.append("Pontianak did not push open Ext_FrontLiving inner glass door")

	# Close both doors again, then test In -> Out permanent access
	_force_close_door_instant(living_grille)
	_force_close_door_instant(living_glass)
	ponti.global_position = Vector3(10.33, 0.04, -7.5)
	ponti.set("relocate_count", 0)
	ponti.set("_smooth_move_dir", Vector3.ZERO)
	ponti.set("_stuck_anchor", ponti.global_position)
	ponti.set("_stuck_timer", 0.0)
	ponti.set("_nav_path", PackedVector3Array())
	ponti.set("_nav_repath_timer", 0.0)
	ponti.set("_crossing_portal_name", "")
	ponti.set("_crossing_portal_exit", Vector3.ZERO)
	ponti.set("_crossing_stair_name", "")
	var crossed_out := false
	for _s in range(260):
		ponti.call("step_nav_chase_sim", Vector3(10.33, 0.04, -15.5), 0.025)
		if ponti.global_position.z <= -12.5:
			crossed_out = true
			break
	if not crossed_out:
		_failures.append("Pontianak failed to push open closed unlocked Ext_FrontLiving (In->Out), ended at %s" % str(ponti.global_position))
	if int(ponti.get("relocate_count")) != 0:
		_failures.append("Pontianak relocated %d time(s) crossing Ext_FrontLiving In->Out" % int(ponti.get("relocate_count")))

	# === B. Exhaustive Per-Zone Grid Reachability Audit + Crawling Vent Exclusion ===
	# Check crawling vent classifier directly
	if not bool(ponti.call("is_point_in_crawling_vent", Vector3(5.2, -3.16, 14.2))):
		_failures.append("is_point_in_crawling_vent failed on Cellar tunnel entry pit")
	if not bool(ponti.call("is_point_in_crawling_vent", Vector3(14.0, -4.8, 14.2))):
		_failures.append("is_point_in_crawling_vent failed on deep UndergroundTunnel")
	if not bool(ponti.call("is_point_in_crawling_vent", Vector3(42.2, 0.04, -1.1))):
		_failures.append("is_point_in_crawling_vent failed on Shack tunnel exit pit")
	if bool(ponti.call("is_point_in_crawling_vent", Vector3(11.5, 0.04, 2.5))):
		_failures.append("is_point_in_crawling_vent falsely flagged Living Room 6")

	# Bake all 5 grids (locked cellar state first to confirm corridor wraps around vent pit)
	ponti.call("_ensure_all_nav_grids_baked")
	var g_ground := ponti.get("_indoor_grid") as AStarGrid2D
	var g_cellar := ponti.get("_cellar_grid") as AStarGrid2D
	var g_attic := ponti.get("_attic_grid") as AStarGrid2D
	var g_ext := ponti.get("_exterior_grid") as AStarGrid2D
	var g_barn := ponti.get("_barn_grid") as AStarGrid2D

	# Ground-floor exhaustive rooms, tight rooms, corners, Stor Bawah Tangga, stair approaches
	var g_hub: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 1, Vector3(11.5, 0.04, 2.5), 8)
	var ground_targets := {
		"Room1_Master": Vector3(0.5, 0.04, -3.0),
		"Room1_Corner": Vector3(-5.0, 0.04, -6.5),
		"Room2_Curtain": Vector3(-1.4, 0.04, 1.5),
		"Room2_Bath": Vector3(1.8, 0.04, 1.9),
		"Room3_Bed": Vector3(0.5, 0.04, 6.3),
		"Room3_Corner": Vector3(-4.5, 0.04, 8.2),
		"Room4_Bath": Vector3(-4.8, 0.04, 13.2),
		"BackLeft_Toilet": Vector3(-4.8, 0.04, 17.2),
		"Room5_Suite": Vector3(0.5, 0.04, 16.8),
		"Room6_NW": Vector3(7.0, 0.04, -6.5),
		"Central_Hall": Vector3(6.5, 0.04, 11.2),
		"Room7_Parlor": Vector3(23.0, 0.04, -5.5),
		"Room8_Guest": Vector3(32.5, 0.04, -6.0),
		"Room8_East": Vector3(36.5, 0.04, -6.0),
		"Room9_Bay": Vector3(33.3, 0.04, -11.8),
		"Room10_Dining": Vector3(23.5, 0.04, 2.5),
		"StorBawahTangga_Entry": Vector3(23.4, 0.04, 10.85),
		"StorBawahTangga_Deep": Vector3(25.2, 0.04, 10.70),
		"Room12_Bed": Vector3(12.5, 0.04, 17.5),
		"Room14_Toilet": Vector3(19.2, 0.04, 20.5),
		"Room15_Bed": Vector3(23.8, 0.04, 18.0),
		"Room16_Kitchen": Vector3(33.5, 0.04, 16.5),
		"Stair_Cellar_Top": Vector3(15.35, 0.04, 14.10),
		"Stair_Attic_Bot": Vector3(31.20, 0.04, 10.70),
	}
	var reach_ok := 0
	var reach_total := 0
	for t_name in ground_targets.keys():
		reach_total += 1
		var t_pos: Vector3 = ground_targets[t_name]
		var tc: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 1, t_pos, 6)
		if g_hub.x < 0 or tc.x < 0 or g_ground.get_point_path(g_hub, tc).is_empty():
			_failures.append("Pontianak Ground grid unreachable: %s (%s)" % [t_name, str(t_pos)])
		else:
			reach_ok += 1

	# Cellar: verify pit is SOLID & corridor E->W works BEFORE unlocking cells
	var pit_cell: Vector2i = ponti.call("_world_to_zone_cell", 2, Vector3(5.2, -3.16, 14.2))
	if not g_cellar.is_point_solid(pit_cell):
		_failures.append("Pontianak Cellar grid failed to mark crawling vent pit solid at (5.2, 14.2)")
	var c_east: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 2, Vector3(8.85, -3.16, 14.1), 6)
	var c_west: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 2, Vector3(2.8, -3.16, 14.1), 6)
	if c_east.x < 0 or c_west.x < 0 or g_cellar.get_point_path(c_east, c_west).is_empty():
		_failures.append("Pontianak Cellar corridor E->W cannot route around crawling vent pit")

	# Unlock CellDoor_1..4 and SecretCellarDoor -> verify all 4 cells + SecretCellarChamber
	var cellar_node := _main_inst.get_node_or_null("BasementCellar")
	if cellar_node != null:
		for dn: String in ["CellDoor_1", "CellDoor_2", "CellDoor_3", "CellDoor_4", "SecretCellarDoor"]:
			var d_node := cellar_node.get_node_or_null(dn)
			if d_node != null:
				d_node.set("is_locked", false)
				var pad := d_node.get_node_or_null("Padlock")
				if pad is Node3D:
					(pad as Node3D).visible = false
	ponti.call("_ensure_cellar_grid_baked")
	g_cellar = ponti.get("_cellar_grid") as AStarGrid2D
	var cellar_targets := {
		"Cellar_WestCorridor": Vector3(2.8, -3.16, 14.1),
		"Cell1": Vector3(4.0, -3.16, 11.0),
		"Cell2": Vector3(7.6, -3.16, 11.0),
		"Cell3": Vector3(4.0, -3.16, 17.4),
		"Cell4": Vector3(7.6, -3.16, 17.4),
		"SecretCellarChamber": Vector3(-0.2, -3.16, 14.2),
	}
	c_east = ponti.call("_find_nearest_walkable_zone_cell", 2, Vector3(8.85, -3.16, 14.1), 6)
	for t_name in cellar_targets.keys():
		reach_total += 1
		var t_pos: Vector3 = cellar_targets[t_name]
		var tc: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 2, t_pos, 6)
		if c_east.x < 0 or tc.x < 0 or g_cellar.get_point_path(c_east, tc).is_empty():
			_failures.append("Pontianak Cellar grid unreachable: %s (%s)" % [t_name, str(t_pos)])
		else:
			reach_ok += 1

	# Attic reachability + shaft/hatch exclusion
	var attic_stair_cell: Vector2i = ponti.call("_world_to_zone_cell", 3, Vector3(24.5, 5.06, 10.7))
	if not g_attic.is_point_solid(attic_stair_cell):
		_failures.append("Pontianak Attic grid failed to block stairwell opening at (24.5, 10.7)")
	var attic_hatch_cell: Vector2i = ponti.call("_world_to_zone_cell", 3, Vector3(8.1, 5.06, 10.1))
	if not g_attic.is_point_solid(attic_hatch_cell):
		_failures.append("Pontianak Attic grid failed to block AtticEscapeHatch at (8.1, 10.1)")
	var a_hub: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 3, Vector3(21.15, 5.06, 10.70), 6)
	var attic_targets := {
		"Attic_EastWing": Vector3(28.5, 5.06, 7.5),
		"Attic_SECorner": Vector3(29.5, 5.06, 14.5),
		"Attic_Center": Vector3(16.0, 5.06, 8.0),
		"Attic_WestWing": Vector3(6.0, 5.06, 7.5),
		"Attic_NWCorner": Vector3(4.0, 5.06, 0.5),
	}
	for t_name in attic_targets.keys():
		reach_total += 1
		var t_pos: Vector3 = attic_targets[t_name]
		var tc: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 3, t_pos, 6)
		if a_hub.x < 0 or tc.x < 0 or g_attic.get_point_path(a_hub, tc).is_empty():
			_failures.append("Pontianak Attic grid unreachable: %s (%s)" % [t_name, str(t_pos)])
		else:
			reach_ok += 1

	# Exterior + Mini Zoo + Shack (pit excluded)
	var shack_leaf := _main_inst.get_node_or_null("GarageBackShack/Shack_GrilleDoor/Shack_GrilleDoor_Leaf")
	if shack_leaf != null and bool(shack_leaf.get("is_locked")):
		shack_leaf.set("is_locked", false)
	ponti.call("_ensure_exterior_grid_baked")
	g_ext = ponti.get("_exterior_grid") as AStarGrid2D
	var shack_pit_cell: Vector2i = ponti.call("_world_to_zone_cell", 0, Vector3(42.2, 0.04, -1.1))
	if not g_ext.is_point_solid(shack_pit_cell):
		_failures.append("Pontianak Exterior grid failed to block Shack crawling vent pit at (42.2, -1.1)")
	var e_hub: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 0, Vector3(24.0, 0.04, 26.5), 6)
	var ext_targets := {
		"Ext_FrontYard": Vector3(16.0, 0.04, -21.0),
		"Ext_NWCorner": Vector3(-11.5, 0.04, -18.5),
		"Ext_WestYard": Vector3(-10.5, 0.04, 5.0),
		"Ext_MiniZoo": Vector3(-13.2, 0.04, 6.5),
		"Ext_SWWell": Vector3(-11.5, 0.04, 25.0),
		"Ext_BackGate": Vector3(16.0, 0.04, 29.0),
		"Ext_SECorner": Vector3(46.2, 0.04, 24.7),
		"Ext_EastYard": Vector3(46.5, 0.04, 8.0),
		"Ext_GarageApron": Vector3(42.0, 0.04, -18.0),
		"Ext_NECorner": Vector3(46.2, 0.04, -17.5),
		"Ext_ShackInterior": Vector3(42.6, 0.06, -2.5),
		"Ext_BarnRampFoot": Vector3(33.70, 0.04, 29.55),
		"PortalOut_FrontLiving": Vector3(10.33, 0.04, -12.6),
		"PortalOut_FrontGuest": Vector3(21.70, 0.04, -12.6),
		"PortalOut_PorchSide": Vector3(25.5, 0.04, -12.73),
		"PortalOut_EastSide": Vector3(41.6, 0.04, -6.06),
		"PortalOut_BackKitchen": Vector3(35.66, 0.04, 24.9),
	}
	for t_name in ext_targets.keys():
		reach_total += 1
		var t_pos: Vector3 = ext_targets[t_name]
		var tc: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 0, t_pos, 6)
		if e_hub.x < 0 or tc.x < 0 or g_ext.get_point_path(e_hub, tc).is_empty():
			_failures.append("Pontianak Exterior grid unreachable: %s (%s)" % [t_name, str(t_pos)])
		else:
			reach_ok += 1

	# Barn walkway
	reach_total += 1
	var b_start: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 4, Vector3(39.25, 2.34, 29.55), 6)
	var b_east: Vector2i = ponti.call("_find_nearest_walkable_zone_cell", 4, Vector3(44.2, 2.34, 29.55), 6)
	if b_start.x < 0 or b_east.x < 0 or g_barn.get_point_path(b_start, b_east).is_empty():
		_failures.append("Pontianak Barn grid unreachable from ramp top to East walkway")
	else:
		reach_ok += 1

	# === C. Continuous Live Multi-Floor Inside-Out Physical Walk Circuit ===
	ponti.global_position = Vector3(24.0, 0.04, 26.5)
	ponti.set("relocate_count", 0)
	ponti.set("_smooth_move_dir", Vector3.ZERO)
	ponti.set("_stuck_anchor", ponti.global_position)
	ponti.set("_stuck_timer", 0.0)
	ponti.set("_nav_path", PackedVector3Array())
	ponti.set("_nav_repath_timer", 0.0)
	ponti.set("_crossing_portal_name", "")
	ponti.set("_crossing_portal_exit", Vector3.ZERO)
	ponti.set("_crossing_stair_name", "")
	var empty_wps: Array[Vector3] = []
	ponti.set("_crossing_stair_waypoints", empty_wps)
	ponti.set("_crossing_stair_idx", 0)
	ponti.set("_nav_zone_cached", -1)

	var circuit := [
		{"name": "Backyard->MiniZoo", "goal": Vector3(-13.2, 0.04, 6.5), "steps": 2200},
		{"name": "MiniZoo->Living", "goal": Vector3(11.5, 0.04, 2.5), "steps": 2200},
		{"name": "Living->Room2Bath", "goal": Vector3(1.8, 0.04, 1.9), "steps": 1600},
		{"name": "Room2Bath->Room4Bath", "goal": Vector3(-4.8, 0.04, 13.2), "steps": 2000},
		{"name": "Room4Bath->Room14Toilet", "goal": Vector3(19.2, 0.04, 20.5), "steps": 2200},
		{"name": "Room14Toilet->StorBawahTangga", "goal": Vector3(23.5, 0.04, 10.85), "steps": 1800},
		{"name": "Stor->CellarWestCorridor", "goal": Vector3(2.8, -3.16, 14.1), "steps": 2400},
		{"name": "CellarWest->Cell1", "goal": Vector3(4.0, -3.16, 11.0), "steps": 1400},
		{"name": "Cell1->SecretCellarChamber", "goal": Vector3(-0.2, -3.16, 14.2), "steps": 1600},
		{"name": "SecretCellar->AtticWestWing", "goal": Vector3(6.0, 5.06, 7.5), "steps": 3600},
		{"name": "Attic->FrontYard", "goal": Vector3(16.0, 0.04, -21.0), "steps": 3600},
		{"name": "FrontYard->Shack", "goal": Vector3(42.6, 0.06, -2.5), "steps": 2600},
		{"name": "Shack->BarnDeck", "goal": Vector3(42.0, 2.34, 29.55), "steps": 2600},
	]
	var vent_violations := 0
	var circuit_ok := 0
	for leg in circuit:
		var l_name: String = str(leg["name"])
		var l_goal: Vector3 = leg["goal"]
		var max_steps: int = int(leg["steps"])
		var prev_leg_rel: int = int(ponti.get("relocate_count"))
		var leg_vents := 0
		var first_vent := Vector3.ZERO
		var first_rel := ""
		var arrived := false
		for _s in range(max_steps):
			var pre_pos: Vector3 = ponti.global_position
			var pre_rel: int = int(ponti.get("relocate_count"))
			ponti.call("step_nav_chase_sim", l_goal, 0.025)
			if int(ponti.get("relocate_count")) > pre_rel and first_rel.is_empty():
				first_rel = "%s -> %s" % [str(pre_pos), str(ponti.global_position)]
			if bool(ponti.call("is_point_in_crawling_vent", ponti.global_position)):
				if leg_vents == 0:
					first_vent = ponti.global_position
				leg_vents += 1
				vent_violations += 1
			var flat_d := Vector2(ponti.global_position.x - l_goal.x, ponti.global_position.z - l_goal.z).length()
			var dy := absf(ponti.global_position.y - l_goal.y)
			if flat_d <= 1.6 and dy <= 0.8:
				arrived = true
				break
		var leg_rel: int = int(ponti.get("relocate_count")) - prev_leg_rel
		if leg_rel > 0 or leg_vents > 0:
			print("[CI] Pontianak leg diag '%s': relocates=%d (first %s) | vents=%d (first %s)" % [l_name, leg_rel, first_rel, leg_vents, str(first_vent)])
		if arrived:
			circuit_ok += 1
		else:
			_failures.append("Pontianak circuit leg '%s' failed to reach %s (ended at %s)" % [l_name, str(l_goal), str(ponti.global_position)])

	if vent_violations > 0:
		_failures.append("Pontianak entered UndergroundTunnel crawling vent during %d simulation frame(s)" % vent_violations)
	if int(ponti.get("relocate_count")) != 0:
		_failures.append("Pontianak triggered stuck-relocate %d time(s) during full-house circuit" % int(ponti.get("relocate_count")))

	# Assert key doors across all zones were pushed open automatically
	var required_open_doors := [
		["MiniZooDoor", _main_inst.get_node_or_null("ExteriorSideYards/WestMiniZoo/MiniZooDoor")],
		["StorBawahTanggaDoor", _main_inst.get_node_or_null("HouseAttic/StorBawahTanggaDoor")],
		["CellDoor_1", _main_inst.get_node_or_null("BasementCellar/CellDoor_1")],
		["SecretCellarDoor", _main_inst.get_node_or_null("BasementCellar/SecretCellarDoor")],
		["Shack_GrilleDoor_Leaf", _main_inst.get_node_or_null("GarageBackShack/Shack_GrilleDoor/Shack_GrilleDoor_Leaf")],
	]
	for entry in required_open_doors:
		var d_label: String = str(entry[0])
		var d_obj: Node = entry[1]
		if d_obj != null and not bool(d_obj.get("is_open")):
			_failures.append("Pontianak did not push open '%s' during full-house roaming circuit" % d_label)

	print("[CI] Pontianak full-house roaming verified (%d/%d zone targets reachable, %d/%d live multi-floor circuit legs, permanent unlock + reveal, vent_violations=%d, relocates=%d)." % [
		reach_ok, reach_total, circuit_ok, circuit.size(), vent_violations, int(ponti.get("relocate_count"))
	])

	# Restore clean world state
	_restore_door_states(door_snap)
	_main_inst.set("enemy_revealed", prev_revealed)
	ponti.global_position = prev_ponti_pos
	ponti.call("set_active", prev_ponti_active)
	ponti.set("relocate_count", 0)
	ponti.set("_crossing_portal_name", "")
	ponti.set("_crossing_stair_name", "")
	var empty_wps_end: Array[Vector3] = []
	ponti.set("_crossing_stair_waypoints", empty_wps_end)
	ponti.set("_crossing_stair_idx", 0)
	ponti.set("_nav_path", PackedVector3Array())
	ponti.set("_nav_zone_cached", -1)


func _check_voice_enemy_hearing() -> void:
	var net := root.get_node_or_null("NetworkManager")
	var ponti := _main_inst.get_node_or_null("Pontianak") as Node3D
	var players := get_nodes_in_group("players")
	if net == null or ponti == null or players.is_empty():
		_failures.append("Voice enemy hearing test missing NetworkManager, Pontianak, or spawned player")
		return

	var player := players[0] as Node3D
	var pid := player.get_multiplayer_authority()
	if pid <= 0:
		pid = 1
	var orig_host_hears := bool(net.get("host_settings").get("enemy_hears_voice", true))
	var orig_pos := player.global_position
	var orig_hiding := bool(player.get("is_hiding"))
	var orig_hide_mode := int(player.get("hide_mode"))
	var orig_spot: Variant = player.get("hiding_spot")
	var orig_imp := float(player.get("noise_impulse"))
	var orig_lvl := float(player.get("noise_level"))
	var orig_ponti_pos := ponti.global_position
	var orig_ponti_rot := ponti.rotation.y

	player.global_position = Vector3(11.5, 0.2, 2.5)
	player.set("is_hiding", false)
	player.set("hide_mode", 0)
	player.set("hiding_spot", null)
	ponti.global_position = Vector3(21.5, 0.2, 2.5)
	ponti.rotation.y = -PI * 0.5  # Face +X away from player so only hearing triggers
	ponti.call("set_active", true)

	# Case A: enemy_hears_voice = false -> loud speech creates zero noise and Pontianak stays unaware
	net.get("host_settings")["enemy_hears_voice"] = false
	player.set("noise_impulse", 0.0)
	player.set("noise_level", 0.0)
	ponti.set("_has_investigate_pos", false)
	player.call("_on_voice_level_updated", -10.0, 0.35, 0.9, true)
	if float(player.get("noise_impulse")) != 0.0:
		_failures.append("Voice raised noise_impulse (%.2f) while enemy_hears_voice=false" % float(player.get("noise_impulse")))
	ponti.call("_run_ai", 0.016)
	if bool(ponti.get("_has_investigate_pos")):
		_failures.append("Pontianak reacted to voice while enemy_hears_voice=false")

	# Case B: enemy_hears_voice = true, exposed loud speech at 10m -> Pontianak investigates player position
	net.get("host_settings")["enemy_hears_voice"] = true
	player.set("noise_impulse", 0.0)
	player.set("noise_level", 0.0)
	ponti.set("_has_investigate_pos", false)
	player.call("_on_voice_level_updated", -12.0, 0.35, 0.9, true)
	var imp_b := float(player.get("noise_impulse"))
	if imp_b < 0.85:
		_failures.append("Exposed loud voice (-12 dB) produced low noise_impulse=%.2f (expected >=0.85)" % imp_b)
	player.set("noise_level", clampf(imp_b, 0.0, 1.0))
	ponti.call("_run_ai", 0.016)
	if not bool(ponti.get("_has_investigate_pos")):
		_failures.append("Pontianak failed to investigate exposed loud voice at 10m")
	elif (ponti.get("_investigate_pos") as Vector3).distance_to(player.global_position) >= 0.5:
		_failures.append("Pontianak investigated wrong position after loud voice")

	# Case C: enemy_hears_voice = true, loud speech while hiding 3.5m away -> investigates & blows cover
	player.set("is_hiding", true)
	player.set("hide_mode", 2)
	player.set("hiding_spot", null)
	player.set("noise_impulse", 0.0)
	player.set("noise_level", 0.0)
	ponti.global_position = Vector3(11.5, 0.2, 6.0)
	ponti.set("_has_investigate_pos", false)
	(ponti.get("_compromised_hiders") as Dictionary).clear()
	ponti.set("_was_hiding_prev", {pid: true})
	player.call("_on_voice_level_updated", -10.0, 0.45, 0.95, true)
	var imp_c := float(player.get("noise_impulse"))
	player.set("noise_level", clampf(imp_c, 0.0, 1.0))
	ponti.call("_run_ai", 0.016)
	if not bool(ponti.get("_has_investigate_pos")):
		_failures.append("Pontianak failed to investigate loud voice while player hid 3.5m away")
	if not (ponti.get("_compromised_hiders") as Dictionary).has(pid):
		_failures.append("Loud voice while hiding 3.5m from Pontianak did not compromise hiding cover")

	# Restore original state
	net.get("host_settings")["enemy_hears_voice"] = orig_host_hears
	player.global_position = orig_pos
	player.set("is_hiding", orig_hiding)
	player.set("hide_mode", orig_hide_mode)
	player.set("hiding_spot", orig_spot)
	player.set("noise_impulse", orig_imp)
	player.set("noise_level", orig_lvl)
	ponti.global_position = orig_ponti_pos
	ponti.rotation.y = orig_ponti_rot
	ponti.call("set_active", false)

	print("[CI] Voice -> enemy hearing verified (off ignored, 10m exposed investigates, 3.5m hiding cover blown).")


func _simulate_drop_check(label: String, drop_pos: Vector3, init_vel: Vector3, is_crouched: bool, ponti_pos: Vector3, expect_heard: bool) -> void:
	var ponti := _main_inst.get_node_or_null("Pontianak") as Node3D
	var pickup_scr := ResourceLoader.load("res://scripts/world_item_pickup.gd") as Script
	var phys_scr := ResourceLoader.load("res://scripts/dropped_item_physics.gd") as Script
	if ponti == null or pickup_scr == null or phys_scr == null:
		_failures.append("Drop physics test missing Pontianak or drop scripts (%s)" % label)
		return

	ponti.global_position = ponti_pos
	ponti.set("_has_investigate_pos", false)
	ponti.call("set_active", true)

	var pickup := pickup_scr.new() as Node3D
	pickup.name = "CIDropTest_%s" % label
	_main_inst.add_child(pickup)
	pickup.global_position = drop_pos
	pickup.call("setup", "crowbar", "Crowbar")
	var phys: Node = phys_scr.call("attach", pickup, "crowbar", init_vel, is_crouched)

	for _t in range(240):
		if bool(phys.get("is_settled")):
			break
		phys.call("_physics_process", 1.0 / 60.0)

	if not bool(phys.get("has_impacted")):
		_failures.append("Drop test '%s' did not record floor impact" % label)
	if not bool(phys.get("is_settled")):
		_failures.append("Drop test '%s' did not settle within 240 physics steps" % label)
	var final_y := pickup.global_position.y
	if final_y < -0.05 or final_y > 0.35:
		_failures.append("Drop test '%s' settled at unexpected Y=%.3f (expected -0.05..0.35)" % [label, final_y])
	var heard := bool(ponti.get("_has_investigate_pos"))
	if heard != expect_heard:
		_failures.append("Drop test '%s' Pontianak heard=%s, expected %s" % [label, str(heard), str(expect_heard)])

	_main_inst.remove_child(pickup)
	pickup.free()
	ponti.call("set_active", false)


func _check_drop_physics_and_noise() -> void:
	_simulate_drop_check("standing_14m", Vector3(11.5, 1.18, 2.5), Vector3(0.5, 0.4, 0.0), false, Vector3(11.5, 0.2, 16.5), true)
	_simulate_drop_check("crouched_14m", Vector3(11.5, 0.62, 2.5), Vector3(0.2, -0.2, 0.0), true, Vector3(11.5, 0.2, 16.5), false)
	_simulate_drop_check("crouched_7m", Vector3(11.5, 0.62, 2.5), Vector3(0.2, -0.2, 0.0), true, Vector3(11.5, 0.2, 9.5), true)
	print("[CI] Drop physics & Option 3 noise verified (standing 14m heard, crouched 14m unheard, crouched 7m heard).")


func _check_hiding_spots_and_wardrobe_drawers() -> void:
	var beds: Array[Node] = []
	var wardrobes: Array[Node] = []
	for hs in get_nodes_in_group("hiding_spots"):
		if not is_instance_valid(hs):
			continue
		var sk := int(hs.get("spot_kind"))
		if sk == 1:
			beds.append(hs)
		elif sk == 0:
			wardrobes.append(hs)

	if beds.size() != 4:
		_failures.append("Expected 4 under-bed hiding spots, found %d" % beds.size())
	if wardrobes.size() != 8:
		_failures.append("Expected 8 wardrobe hiding spots, found %d" % wardrobes.size())

	# 1. Under-bed 1-person occupancy lock
	if not beds.is_empty():
		var bed := beds[0]
		bed.call("_apply_hiding", true, 91, Vector3.ZERO, Vector3.ZERO, 0.0)
		if int(bed.get("occupant_peer_id")) != 91:
			_failures.append("Under-bed hiding spot did not record occupant_peer_id=91")
		if not str(bed.call("get_prompt_for", _test_actor)).contains("Occupied"):
			_failures.append("Occupied under-bed prompt missing 'Occupied' text")
		bed.call("_apply_hiding", true, 92, Vector3.ZERO, Vector3.ZERO, 0.0)
		if int(bed.get("occupant_peer_id")) != 91:
			_failures.append("Under-bed hiding spot allowed a 2nd player to enter while occupied")
		bed.call("_apply_hiding", false, 91, Vector3.ZERO, Vector3.ZERO, 0.0)
		if int(bed.get("occupant_peer_id")) != -1:
			_failures.append("Under-bed hiding spot did not clear occupant_peer_id on exit")

	# 2. All 7 built-in Wardrobe Drawers
	var verified_drawers := 0
	for w in wardrobes:
		var drawer := w.get("_shelf_drawer") as Node
		if drawer == null or not is_instance_valid(drawer):
			_failures.append("Wardrobe '%s' is missing built-in _shelf_drawer" % w.name)
			continue

		w.call("_apply_wardrobe_doors", false, false)
		var zones: Array = drawer.get("_interact_zones")
		for z in zones:
			if z is Area3D and (z as Area3D).monitorable:
				_failures.append("Wardrobe '%s' drawer zone stayed monitorable while doors closed" % w.name)
		var front_pos: Vector3 = w.call("get_front_stand_world_pos")
		_reset_actor("", false, front_pos)
		if bool(drawer.call("can_actor_interact", _test_actor)):
			_failures.append("Wardrobe '%s' drawer allowed interaction while doors closed" % w.name)

		w.call("_apply_wardrobe_doors", true, false)
		var any_monitorable := false
		for z in zones:
			if z is Area3D and (z as Area3D).monitorable:
				any_monitorable = true
				break
		if not any_monitorable:
			_failures.append("Wardrobe '%s' drawer zones not monitorable while doors open" % w.name)

		var mid_x := (float(w.get("_cab_back_x")) + float(w.get("_cab_front_x"))) * 0.5
		var mid_z := (float(w.get("_bay_z_min")) + float(w.get("_bay_z_max"))) * 0.5
		var inside_pos: Vector3 = (w as Node3D).to_global(Vector3(mid_x, 0.2, mid_z))
		_reset_actor("", false, inside_pos)
		if not bool(w.call("is_world_point_inside_wardrobe", inside_pos)):
			_failures.append("Wardrobe '%s' is_world_point_inside_wardrobe returned false at bay center" % w.name)
		if bool(drawer.call("can_actor_interact", _test_actor)):
			_failures.append("Wardrobe '%s' drawer allowed interaction from inside hanging bay" % w.name)

		_reset_actor("", false, front_pos)
		if not bool(drawer.call("can_actor_interact", _test_actor)):
			_failures.append("Wardrobe '%s' drawer blocked interaction from outside with doors open" % w.name)

		drawer.call("interact_from", _test_actor, 0)
		if not bool(drawer.get("is_open")):
			_failures.append("Wardrobe '%s' drawer did not open from outside" % w.name)

		w.call("_apply_wardrobe_doors", false, false)
		if bool(drawer.get("is_open")):
			_failures.append("Wardrobe '%s' drawer did not auto-close when wardrobe doors shut" % w.name)
		verified_drawers += 1

	print("[CI] Hiding spots verified (%d beds 1-person lock, %d/%d wardrobe drawers visibility/auto-close)." % [beds.size(), verified_drawers, wardrobes.size()])


func _check_new_day_reset() -> void:
	var beds: Array[Node] = []
	var wardrobes: Array[Node] = []
	for hs in get_nodes_in_group("hiding_spots"):
		if not is_instance_valid(hs):
			continue
		var sk := int(hs.get("spot_kind"))
		if sk == 1:
			beds.append(hs)
		elif sk == 0:
			wardrobes.append(hs)

	var pickup_scr := ResourceLoader.load("res://scripts/world_item_pickup.gd") as Script
	var test_drop := pickup_scr.new() as Node3D
	test_drop.name = "Dropped_bolt_cutter_1_99"
	_main_inst.add_child(test_drop)
	test_drop.global_position = Vector3(11.5, 0.1, 2.5)
	test_drop.call("setup", "bolt_cutter", "Bolt Cutter")

	if not beds.is_empty():
		beds[0].set("occupant_peer_id", 91)
	if not wardrobes.is_empty():
		wardrobes[0].call("_apply_wardrobe_doors", true, false)

	_main_inst.call("_close_doors_for_new_day", _main_inst)
	_main_inst.call("_spawn_sanity_pills")

	if _main_inst.get_node_or_null("Dropped_bolt_cutter_1_99") == null:
		_failures.append("New-day reset deleted persistent dropped item 'Dropped_bolt_cutter_1_99'")
	if _attic_hatch != null and bool(_attic_hatch.get("is_open")):
		_failures.append("New-day reset did not close AtticEscapeHatch")
	if not beds.is_empty() and int(beds[0].get("occupant_peer_id")) != -1:
		_failures.append("New-day reset did not clear under-bed occupant_peer_id")
	if not wardrobes.is_empty() and bool(wardrobes[0].get("wardrobe_doors_open")):
		_failures.append("New-day reset did not close wardrobe doors")

	var main_consts: Dictionary = (_main_inst.get_script() as Script).get_script_constant_map()
	var p_min: int = int(main_consts.get("SANITY_PILLS_MIN", 3))
	var p_max: int = int(main_consts.get("SANITY_PILLS_MAX", 4))
	var day2_pills := 0
	for ch in _main_inst.get_children():
		if str(ch.name).begins_with("SanityPills_"):
			day2_pills += 1
	for sc in get_nodes_in_group("searchable_containers"):
		if is_instance_valid(sc) and str(sc.get("stored_item_id")) == "sanity_pills":
			day2_pills += 1
	if day2_pills < p_min or day2_pills > p_max:
		_failures.append("Day-2 Sanity Pills spawned %d time(s), expected %d..%d" % [day2_pills, p_min, p_max])

	var still_drop := _main_inst.get_node_or_null("Dropped_bolt_cutter_1_99")
	if still_drop != null:
		_main_inst.remove_child(still_drop)
		still_drop.free()

	# Verify house decay state persists across new days (0 -> 0, 1 -> 1, 2 -> 2)
	if _main_inst.has_method("set_house_decay_state") and _main_inst.has_method("_finish_decay_transition_now"):
		var prev_intro_day: bool = bool(_main_inst.get("intro_active"))
		_main_inst.set("intro_active", false)
		for test_state in [0, 1, 2]:
			_main_inst.call("set_house_decay_state", test_state, true)
			_main_inst.call("_close_doors_for_new_day", _main_inst)
			_main_inst.call("_apply_blackout_to_managed_omnis", int(_main_inst.get("_current_house_decay_state")))
			if int(_main_inst.get("_current_house_decay_state")) != test_state:
				_failures.append("New-day reset changed house decay state %d -> %d" % [test_state, int(_main_inst.get("_current_house_decay_state"))])
		_main_inst.call("set_house_decay_state", 0, true)
		_main_inst.call("set_house_decay_state", 1, false, true)
		_main_inst.call("_finish_decay_transition_now")
		if int(_main_inst.get("_current_house_decay_state")) != 1 or bool(_main_inst.get("_decay_transition_active")):
			_failures.append("_finish_decay_transition_now() did not commit pending State 1 transition cleanly")
		_main_inst.call("set_house_decay_state", 0, true)
		_main_inst.set("intro_active", prev_intro_day)

	print("[CI] New-day reset verified (dropped item kept, hatch/bed/wardrobe reset, decay states 0/1/2 persisted, Day-2 pills=%d)." % day2_pills)


func _check_voice_and_signaling_unit() -> void:
	# 1. Native GDExtensions loaded
	for cls_name in ["TwovoipOpusEncoder", "WebRTCPeerConnection", "WebRTCMultiplayerPeer"]:
		if not ClassDB.class_exists(cls_name):
			_failures.append("Required native class missing: %s" % cls_name)

	# 2. Synthetic 48 kHz Opus encode + RNNoise + AGC + TwoVoipPacket round-trip
	var test_wire_audio := PackedByteArray()
	var test_prefix_len := 4
	if ClassDB.class_exists("TwovoipOpusEncoder"):
		var enc := ClassDB.instantiate("TwovoipOpusEncoder") as TwovoipOpusEncoder
		if enc == null:
			_failures.append("Failed to instantiate TwovoipOpusEncoder")
		else:
			var err: Error = enc.initialize(48000, 48000, 1, TwovoipOpusEncoder.DENOISER_RNNOISE, TwovoipOpusEncoder.AGC_APPLIED, 960)
			if err != OK:
				_failures.append("TwovoipOpusEncoder.initialize failed: %s" % error_string(err))
			else:
				enc.target_agc_gain(1.8)
				enc.set_gain(1.0)
				enc.set_bitrate(24000)
				enc.set_complexity(5)
				enc.set_signal_type(TwovoipOpusEncoder.SIGNAL_VOICE)
				enc.set_inband_perc(15)
				var req_frames := enc.get_required_input_chunk_size()
				if req_frames <= 0:
					req_frames = 960
				var tone := PackedVector2Array()
				tone.resize(req_frames)
				for i in range(req_frames):
					var s := sin(TAU * 440.0 * float(i) / 48000.0) * 0.35
					tone[i] = Vector2(s, s)
				var push_res := -1
				for _c in range(3):
					push_res = enc.push_input_chunk(tone)
					if push_res < 0:
						break
					enc.denoise_chunk(0)
				if push_res < 0:
					_failures.append("TwovoipOpusEncoder.push_input_chunk failed (%d)" % push_res)
				var rms := enc.get_rms()
				if rms <= 0.01:
					var sum_sq := enc.get_chunk_sum_squares(0)
					if sum_sq <= 0.01:
						_failures.append("TwovoipOpusEncoder synthetic tone level too low (rms=%.4f, sum_sq=%.4f)" % [rms, sum_sq])
				var prefix := TwoVoipPacket.make_sequence_chunk_prefix()
				test_prefix_len = prefix.size()
				TwoVoipPacket.set_sequence_chunk_prefix(prefix, 0, 1)
				var raw_opus := enc.encode_chunk(prefix, 0)
				if raw_opus.size() <= prefix.size():
					_failures.append("TwovoipOpusEncoder.encode_chunk returned too few bytes (%d)" % raw_opus.size())
				var wire_audio := TwoVoipPacket.encode_audio_packet(raw_opus, false)
				test_wire_audio = wire_audio
				var decoded_audio := TwoVoipPacket.decode_audio_packet(wire_audio, false)
				if decoded_audio != raw_opus:
					_failures.append("TwoVoipPacket audio encode/decode round-trip mismatch")

	# 3. Control packet round-trip
	var ctrl_hdr := TwoVoipPacket.make_header(TwoVoipPacket.TYPE_START, 960, 48000, 1, 4, 1, 0, 0, 24000, false, 0)
	var ctrl_wire := TwoVoipPacket.encode_control_packet(ctrl_hdr)
	var ctrl_dec := TwoVoipPacket.decode_control_packet(ctrl_wire)
	if ctrl_dec.is_empty() or str(ctrl_dec[0]) != TwoVoipPacket.TYPE_START:
		_failures.append("TwoVoipPacket control packet round-trip failed")

	# 4. VoipTransmitter VAD / mute / PTT gating
	var tx_scr := ResourceLoader.load("res://scripts/voip_transmitter.gd") as Script
	if tx_scr == null:
		_failures.append("Could not load res://scripts/voip_transmitter.gd")
	else:
		var tx := tx_scr.new() as Node
		tx.call("configure_mic_settings", -36.0, 1.0, false)
		tx.set("is_muted", true)
		if bool(tx.call("_evaluate_vad", 0.02, -10.0, 1.0)):
			_failures.append("VoipTransmitter transmitted while muted")
		tx.set("is_muted", false)
		tx.set("voice_mode", 1)  # OPEN_MIC
		if bool(tx.call("_evaluate_vad", 0.02, -70.0, 0.0)):
			_failures.append("VoipTransmitter OPEN_MIC triggered below noise gate (-70 dB)")
		# 40ms click-spike debounce: 1 loud non-speech frame ignored, 2nd consecutive opens
		if bool(tx.call("_evaluate_vad", 0.02, -10.0, 0.0)):
			_failures.append("VoipTransmitter opened on a single 20ms non-speech click spike")
		if not bool(tx.call("_evaluate_vad", 0.02, -10.0, 0.0)):
			_failures.append("VoipTransmitter failed to open after 2 consecutive loud frames (40ms)")
		# Reset hold and verify neural speech trigger
		tx.set("_vad_hold_timer", 0.0)
		tx.set("_loud_spike_frames", 0)
		if not bool(tx.call("_evaluate_vad", 0.02, -18.0, 0.8)):
			_failures.append("VoipTransmitter OPEN_MIC failed to trigger on speech (-18 dB)")
		# 150ms PTT release tail
		tx.set("voice_mode", 0)  # PUSH_TO_TALK
		tx.set("ptt_held", false)
		tx.set("_ptt_tail_timer", 0.0)
		if bool(tx.call("_evaluate_vad", 0.02, -10.0, 1.0)):
			_failures.append("VoipTransmitter PTT transmitted while button released")
		tx.set("ptt_held", true)
		if not bool(tx.call("_evaluate_vad", 0.02, -70.0, 0.0)):
			_failures.append("VoipTransmitter PTT did not transmit while button held")
		tx.set("ptt_held", false)
		if not bool(tx.call("_evaluate_vad", 0.08, -70.0, 0.0)):
			_failures.append("VoipTransmitter PTT cut off before 150ms release tail expired")
		if bool(tx.call("_evaluate_vad", 0.10, -70.0, 0.0)):
			_failures.append("VoipTransmitter PTT stayed active after 150ms release tail expired")
		# Adaptive Auto-Sensitivity noise floor tracking
		tx.set("voice_mode", 1)  # OPEN_MIC
		tx.set("_vad_hold_timer", 0.0)
		tx.set("_loud_spike_frames", 0)
		tx.call("configure_mic_settings", -36.0, 1.0, true)
		for _f in range(20):
			tx.call("_evaluate_vad", 0.2, -42.0, 0.02)
		var auto_thresh := float(tx.call("get_effective_threshold_db"))
		if auto_thresh <= -42.0:
			_failures.append("VoipTransmitter Auto-Sensitivity did not adapt above -42 dB fan noise (eff=%.2f)" % auto_thresh)
		if bool(tx.call("_evaluate_vad", 0.02, -42.0, 0.02)):
			_failures.append("VoipTransmitter Auto-Sensitivity falsely triggered on steady -42 dB fan noise")
		if not bool(tx.call("_evaluate_vad", 0.02, -25.0, 0.8)):
			_failures.append("VoipTransmitter Auto-Sensitivity failed to trigger on -25 dB speech")
		# AndroidMicCapture PCM16 -> stereo float decode round-trip
		var pcm := PackedByteArray()
		pcm.resize(6)
		pcm.encode_s16(0, 0)
		pcm.encode_s16(2, 16384)
		pcm.encode_s16(4, -16384)
		var decoded_pcm: PackedVector2Array = tx_scr.call("decode_pcm16_to_stereo", pcm)
		if decoded_pcm.size() != 3:
			_failures.append("VoipTransmitter.decode_pcm16_to_stereo expected 3 frames, got %d" % decoded_pcm.size())
		elif absf(decoded_pcm[0].x) > 0.0001 or absf(decoded_pcm[1].x - 0.5) > 0.001 or absf(decoded_pcm[2].x + 0.5) > 0.001 or absf(decoded_pcm[1].y - 0.5) > 0.001:
			_failures.append("VoipTransmitter.decode_pcm16_to_stereo values mismatch: %s" % str(decoded_pcm))
		tx.free()

	# 5. TwoVoIP speaker scene instantiates & decodes START -> Opus audio -> END cleanly
	var spk_ps := ResourceLoader.load("res://addons/twovoip/voiphelper/two_voip_speaker.tscn") as PackedScene
	if spk_ps == null:
		_failures.append("Could not load two_voip_speaker.tscn")
	else:
		var spk_host := AudioStreamPlayer3D.new()
		spk_host.name = "CIVoipSpeakerHost"
		root.add_child(spk_host)
		var spk := spk_ps.instantiate()
		if spk == null:
			_failures.append("Failed to instantiate two_voip_speaker.tscn")
		else:
			spk_host.add_child(spk)
			var start_hdr := TwoVoipPacket.make_header(TwoVoipPacket.TYPE_START, 960, 48000, 1, test_prefix_len, 1, 0, Time.get_ticks_usec(), 24000, false, 0)
			spk.call("receive_audio_packet", TwoVoipPacket.encode_control_packet(start_hdr))
			if not bool(spk.get("inopusstream")):
				_failures.append("TwoVoipSpeaker did not enter inopusstream=true after START packet")
			if not test_wire_audio.is_empty():
				spk.call("receive_audio_packet", test_wire_audio)
				if int(spk.get("opusframecount")) < 1:
					_failures.append("TwoVoipSpeaker did not decode synthetic Opus packet (opusframecount=%d)" % int(spk.get("opusframecount")))
				if int(spk.get("dropped_packet_count")) != 0:
					_failures.append("TwoVoipSpeaker dropped synthetic Opus packet (dropped=%d)" % int(spk.get("dropped_packet_count")))
			var end_ftr := TwoVoipPacket.make_footer(1, 1, 0.1, 0.02)
			spk.call("receive_audio_packet", TwoVoipPacket.encode_control_packet(end_ftr))
		root.remove_child(spk_host)
		spk_host.free()

	# 6. WebRTCSignalingClient JSON message parsing
	var sig_scr := ResourceLoader.load("res://scripts/webrtc_signaling.gd") as Script
	if sig_scr == null:
		_failures.append("Could not load res://scripts/webrtc_signaling.gd")
	else:
		var sig := sig_scr.new() as Node
		var seen: Dictionary = {}
		sig.connect("room_created", func(c: String): seen["room_created"] = c)
		sig.connect("room_joined", func(c: String, id: int): seen["room_joined"] = "%s:%d" % [c, id])
		sig.connect("peer_joined", func(id: int, _n: String): seen["peer_joined"] = id)
		sig.connect("offer_received", func(id: int, _s: String): seen["offer"] = id)
		sig.connect("answer_received", func(id: int, _s: String): seen["answer"] = id)
		sig.connect("candidate_received", func(id: int, _m: String, _i: int, _c: String): seen["candidate"] = id)
		sig.connect("peer_left", func(id: int): seen["peer_left"] = id)
		sig.connect("room_closed", func(r: String): seen["room_closed"] = r)
		sig.call("_handle_signaling_message", {"type": "room_created", "code": "ABCD"})
		sig.call("_handle_signaling_message", {"type": "room_joined", "code": "ABCD", "peer_id": 2})
		sig.call("_handle_signaling_message", {"type": "peer_joined", "peer_id": 2, "name": "Guest"})
		sig.call("_handle_signaling_message", {"type": "offer", "from": 1, "sdp": "v=0"})
		sig.call("_handle_signaling_message", {"type": "answer", "from": 2, "sdp": "v=0"})
		sig.call("_handle_signaling_message", {"type": "candidate", "from": 1, "media": "0", "index": 0, "name": "cand"})
		sig.call("_handle_signaling_message", {"type": "peer_left", "peer_id": 2})
		sig.call("_handle_signaling_message", {"type": "room_closed", "message": "bye"})
		for k in ["room_created", "room_joined", "peer_joined", "offer", "answer", "candidate", "peer_left", "room_closed"]:
			if not seen.has(k):
				_failures.append("WebRTCSignalingClient did not emit signal for '%s'" % k)
		sig.free()

	# 7. NetworkManager room-code encoding & host -> leave_game_gracefully reset
	var net := root.get_node_or_null("NetworkManager")
	if net == null:
		_failures.append("NetworkManager autoload missing during LAN/voice check")
	else:
		var code: String = str(net.call("ip_to_code", "192.168.1.42"))
		var decoded_ip: String = str(net.call("code_to_ip", code))
		if code.is_empty() or not decoded_ip.ends_with(".42"):
			_failures.append("NetworkManager ip_to_code/code_to_ip mismatch: '%s' -> '%s'" % [code, decoded_ip])
		var herr: Error = net.call("host_game", LAN_NM_TEST_PORT, {"lobby_name": "CI LAN Test"})
		if herr != OK:
			_failures.append("NetworkManager.host_game failed: %s" % error_string(herr))
		elif net.get("peer") == null or not (net.get("players") as Dictionary).has(1):
			_failures.append("NetworkManager.host_game did not register host peer 1")
		net.call("leave_game_gracefully", "CI cleanup")
		if net.get("peer") != null or not (net.get("players") as Dictionary).is_empty():
			_failures.append("NetworkManager.leave_game_gracefully did not clear peer/players")
		var mp := get_multiplayer()
		if mp == null or not (mp.multiplayer_peer is OfflineMultiplayerPeer):
			_failures.append("NetworkManager.leave_game_gracefully did not restore OfflineMultiplayerPeer")
		# Unplugged headset fallback check
		var ls: Dictionary = net.get("local_settings")
		var orig_dev := str(ls.get("mic_input_device", "Default"))
		ls["mic_input_device"] = "__CI_UNPLUGGED_HEADSET__"
		net.call("apply_audio_input_device")
		ls["mic_input_device"] = orig_dev
		net.call("apply_audio_input_device")

	print("[CI] Voice (twovoip Opus/RNNoise/VAD) & signaling unit checks verified.")


func _start_phase3_voice_and_lan() -> void:
	_check_voice_and_signaling_unit()

	_lan_server = ENetMultiplayerPeer.new()
	var s_err := _lan_server.create_server(LAN_LOOPBACK_PORT, 4)
	if s_err != OK:
		_failures.append("LAN ENet server failed to bind port %d: %s" % [LAN_LOOPBACK_PORT, error_string(s_err)])
		_cleanup_lan_peers()
		_start_phase4_render_webrtc()
		return

	_lan_client = ENetMultiplayerPeer.new()
	var c_err := _lan_client.create_client("127.0.0.1", LAN_LOOPBACK_PORT)
	if c_err != OK:
		_failures.append("LAN ENet client failed to connect to 127.0.0.1:%d: %s" % [LAN_LOOPBACK_PORT, error_string(c_err)])
		_cleanup_lan_peers()
		_start_phase4_render_webrtc()
		return

	_lan_ping_sent = false
	_net_timer = 0.0
	_phase = 3


func _step_phase3_lan_loopback(delta: float) -> bool:
	_net_timer += delta
	if _lan_server != null:
		_lan_server.poll()
	if _lan_client != null:
		_lan_client.poll()

	if _lan_client != null and _lan_client.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		if not _lan_ping_sent:
			_lan_client.set_target_peer(1)
			_lan_client.put_packet("CI_PING".to_utf8_buffer())
			_lan_ping_sent = true

	if _lan_server != null:
		while _lan_server.get_available_packet_count() > 0:
			var pkt_txt := _lan_server.get_packet().get_string_from_utf8()
			if pkt_txt == "CI_PING":
				print("[CI] LAN (ENet) Host <-> Join verified (127.0.0.1 handshake + packet delivery + leave_game_gracefully).")
				_cleanup_lan_peers()
				_start_phase4_render_webrtc()
				return false

	if _net_timer >= 3.0:
		_failures.append("LAN (ENet) loopback timed out after 3.0s (status=%d)" % (_lan_client.get_connection_status() if _lan_client else -1))
		_cleanup_lan_peers()
		_start_phase4_render_webrtc()
		return false
	return false


func _start_phase4_render_webrtc() -> void:
	_cleanup_webrtc_peers()
	_render_room_code = ""
	_render_err = ""
	_render_ws_opened = false
	_net_timer = 0.0

	var sig_scr := ResourceLoader.load("res://scripts/webrtc_signaling.gd") as Script
	if sig_scr == null or not ClassDB.class_exists("WebRTCPeerConnection") or not ClassDB.class_exists("WebRTCMultiplayerPeer"):
		print("::warning::Skipping Render WebRTC check due to missing signaling script or WebRTC classes.")
		_start_phase5_local_webrtc_fallback()
		return

	_sig_host = sig_scr.new() as Node
	_sig_client = sig_scr.new() as Node
	_sig_host.name = "CISigHost"
	_sig_client.name = "CISigClient"
	root.add_child(_sig_host)
	root.add_child(_sig_client)

	_sig_host.connect("connected_to_server", func() -> void:
		_render_ws_opened = true
		_sig_host.call("create_room", "", "CIHost")
	)
	_sig_host.connect("connection_error", func(err_msg: String) -> void:
		if _render_err.is_empty():
			_render_err = "host: %s" % err_msg
	)
	_sig_client.connect("connection_error", func(err_msg: String) -> void:
		if _render_err.is_empty():
			_render_err = "client: %s" % err_msg
	)
	_sig_host.connect("room_created", func(code: String) -> void:
		_render_room_code = code
		_rtc_host = WebRTCMultiplayerPeer.new()
		_rtc_host.create_server()
		_sig_client.call("connect_to_server", RENDER_SIGNALING_URL)
		_sig_client.call("join_room", code, "CIGuest")
	)
	_sig_host.connect("peer_joined", func(pid: int, _nm: String) -> void:
		if _rtc_host == null:
			return
		_pc_host = WebRTCPeerConnection.new()
		_pc_host.initialize({"iceServers": [{"urls": ["stun:stun.l.google.com:19302"]}]})
		_pc_host.session_description_created.connect(func(type_str: String, sdp: String) -> void:
			if _pc_host != null:
				_pc_host.set_local_description(type_str, sdp)
			if _sig_host != null and is_instance_valid(_sig_host):
				_sig_host.call("send_offer", pid, sdp)
		)
		_pc_host.ice_candidate_created.connect(func(media: String, index: int, c_name: String) -> void:
			if _sig_host != null and is_instance_valid(_sig_host):
				_sig_host.call("send_candidate", pid, media, index, c_name)
		)
		_rtc_host.add_peer(_pc_host, pid)
		_pc_host.create_offer()
	)
	_sig_client.connect("room_joined", func(_code: String, my_id: int) -> void:
		_rtc_client = WebRTCMultiplayerPeer.new()
		_rtc_client.create_client(my_id)
		_pc_client = WebRTCPeerConnection.new()
		_pc_client.initialize({"iceServers": [{"urls": ["stun:stun.l.google.com:19302"]}]})
		_pc_client.session_description_created.connect(func(type_str: String, sdp: String) -> void:
			if _pc_client != null:
				_pc_client.set_local_description(type_str, sdp)
			if _sig_client != null and is_instance_valid(_sig_client):
				_sig_client.call("send_answer", 1, sdp)
		)
		_pc_client.ice_candidate_created.connect(func(media: String, index: int, c_name: String) -> void:
			if _sig_client != null and is_instance_valid(_sig_client):
				_sig_client.call("send_candidate", 1, media, index, c_name)
		)
		_rtc_client.add_peer(_pc_client, 1)
	)
	_sig_client.connect("offer_received", func(_from: int, sdp: String) -> void:
		if _pc_client != null:
			_pc_client.set_remote_description("offer", sdp)
	)
	_sig_host.connect("answer_received", func(_from: int, sdp: String) -> void:
		if _pc_host != null:
			_pc_host.set_remote_description("answer", sdp)
	)
	_sig_client.connect("candidate_received", func(_from: int, media: String, index: int, c_name: String) -> void:
		if _pc_client != null:
			_pc_client.add_ice_candidate(media, index, c_name)
	)
	_sig_host.connect("candidate_received", func(_from: int, media: String, index: int, c_name: String) -> void:
		if _pc_host != null:
			_pc_host.add_ice_candidate(media, index, c_name)
	)

	var conn_err: Error = _sig_host.call("connect_to_server", RENDER_SIGNALING_URL)
	if conn_err != OK:
		print("::warning::Render signaling server (%s) unreachable (%s), falling back to local WebRTC P2P loopback." % [RENDER_SIGNALING_URL, error_string(conn_err)])
		_start_phase5_local_webrtc_fallback()
		return

	_phase = 4


func _step_phase4_render_webrtc(delta: float) -> bool:
	_net_timer += delta
	if _rtc_host != null:
		_rtc_host.poll()
	if _rtc_client != null:
		_rtc_client.poll()

	if _pc_host != null and _pc_client != null:
		if _pc_host.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED and _pc_client.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED:
			print("[CI] Online (WebRTC via Live Render) Host <-> Join verified (room=%s, STATE_CONNECTED)." % _render_room_code)
			_cleanup_webrtc_peers()
			_finish_and_quit()
			return true

	if not _render_err.is_empty() or _net_timer >= 7.5:
		var reason := _render_err if not _render_err.is_empty() else ("timeout after %.1fs (ws_open=%s, room='%s')" % [_net_timer, str(_render_ws_opened), _render_room_code])
		print("::warning::Render signaling server (%s) unreachable or timed out (%s), falling back to local WebRTC P2P loopback." % [RENDER_SIGNALING_URL, reason])
		_start_phase5_local_webrtc_fallback()
		return false
	return false


func _start_phase5_local_webrtc_fallback() -> void:
	_cleanup_webrtc_peers()
	_net_timer = 0.0

	_rtc_host = WebRTCMultiplayerPeer.new()
	_rtc_host.create_server()
	_rtc_client = WebRTCMultiplayerPeer.new()
	_rtc_client.create_client(2)

	_pc_host = WebRTCPeerConnection.new()
	_pc_client = WebRTCPeerConnection.new()
	_pc_host.initialize({"iceServers": []})
	_pc_client.initialize({"iceServers": []})

	_pc_host.session_description_created.connect(func(type_str: String, sdp: String) -> void:
		if _pc_host != null:
			_pc_host.set_local_description(type_str, sdp)
		if _pc_client != null:
			_pc_client.set_remote_description(type_str, sdp)
	)
	_pc_client.session_description_created.connect(func(type_str: String, sdp: String) -> void:
		if _pc_client != null:
			_pc_client.set_local_description(type_str, sdp)
		if _pc_host != null:
			_pc_host.set_remote_description(type_str, sdp)
	)
	_pc_host.ice_candidate_created.connect(func(media: String, index: int, c_name: String) -> void:
		if _pc_client != null:
			_pc_client.add_ice_candidate(media, index, c_name)
	)
	_pc_client.ice_candidate_created.connect(func(media: String, index: int, c_name: String) -> void:
		if _pc_host != null:
			_pc_host.add_ice_candidate(media, index, c_name)
	)

	_rtc_host.add_peer(_pc_host, 2)
	_rtc_client.add_peer(_pc_client, 1)
	_pc_host.create_offer()
	_phase = 5


func _step_phase5_local_webrtc_fallback(delta: float) -> bool:
	_net_timer += delta
	if _rtc_host != null:
		_rtc_host.poll()
	if _rtc_client != null:
		_rtc_client.poll()

	if _pc_host != null and _pc_client != null:
		if _pc_host.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED and _pc_client.get_connection_state() == WebRTCPeerConnection.STATE_CONNECTED:
			print("[CI] Online (WebRTC Local Fallback) Host <-> Join verified (Offer/Answer/ICE -> STATE_CONNECTED).")
			_cleanup_webrtc_peers()
			_finish_and_quit()
			return true

	if _net_timer >= 5.0:
		var hs := _pc_host.get_connection_state() if _pc_host else -1
		var cs := _pc_client.get_connection_state() if _pc_client else -1
		_failures.append("Local WebRTC P2P loopback failed to reach STATE_CONNECTED within 5.0s (host=%d, client=%d)" % [hs, cs])
		_cleanup_webrtc_peers()
		_finish_and_quit()
		return true
	return false
