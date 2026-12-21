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


var _failures: Array[String] = []
var _phase: int = 0
var _wait_frames: int = 0
var _main_inst: Node3D = null
var _test_actor: TestActor = null
var _attic_hatch: Node3D = null


func _init() -> void:
	print("[CI] Starting Family headless verification...")


func _physics_process(_delta: float) -> bool:
	if _wait_frames > 0:
		_wait_frames -= 1
	return false


func _process(_delta: float) -> bool:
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
			_finish_and_quit()
			return true
		2:
			if _wait_frames > 0:
				return false
			_run_escape_routes_stage2()
			_finish_and_quit()
			return true
	return true


func _finish_and_quit() -> void:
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

	_phase = 99
	if _failures.is_empty():
		print("[CI] PASS: All script, scene, invariant, mobile-mode, and escape-route checks succeeded.")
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


func _check_core_invariants() -> void:
	print("[CI] Checking core game invariants...")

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
			for item_id in REQUIRED_ESCAPE_ITEMS:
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
			for expected_txt in ["Tap anywhere to continue", "Tap LIGHT", "Hold CRANK"]:
				if not combined.contains(expected_txt):
					_failures.append("Mobile crank tooltip missing expected text: '%s'" % expected_txt)
			for forbidden_txt in ["[F]", "[SPACE]", "[ENTER]", "[TAB]", "[Q]", "Left-Click"]:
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
	_check_exterior_grilles()
	_check_front_main_gate()
	_check_back_main_gate()
	_check_garage_car_route()
	_check_stone_well_route()
	_check_underground_tunnel_route()
	_prepare_attic_escape_hatch_check()


func _check_match_loot_spawns() -> void:
	var item_counts: Dictionary = {}
	var pill_count := 0
	var containers := get_nodes_in_group("searchable_containers")
	if containers.size() != 64:
		_failures.append("Expected 64 searchable_containers in main.tscn, found %d" % containers.size())

	for child in _main_inst.get_children():
		var nm := str(child.name)
		if nm.begins_with("EscapeItem_"):
			var iid := nm.trim_prefix("EscapeItem_")
			item_counts[iid] = int(item_counts.get(iid, 0)) + 1
		elif nm.begins_with("SanityPills_"):
			pill_count += 1

	for sc in containers:
		if not is_instance_valid(sc):
			continue
		var sid := str(sc.get("stored_item_id"))
		if sid == "sanity_pills":
			pill_count += 1
		elif not sid.is_empty():
			item_counts[sid] = int(item_counts.get(sid, 0)) + 1

	var well := _main_inst.get_node_or_null("StoneWellCrank")
	if well == null:
		_failures.append("StoneWellCrank missing from main.tscn")
	else:
		var wid := str(well.get("stored_item_id"))
		if wid == "well_crank":
			_failures.append("StoneWellCrank must not store 'well_crank' inside itself")
		elif not wid.is_empty():
			item_counts[wid] = int(item_counts.get(wid, 0)) + 1

	for req_id in REQUIRED_ESCAPE_ITEMS:
		var c := int(item_counts.get(req_id, 0))
		if c != 1:
			_failures.append("Escape item '%s' spawned %d time(s), expected exactly 1" % [req_id, c])

	if pill_count < 3 or pill_count > 4:
		_failures.append("Sanity Pills spawned %d time(s), expected 3 or 4" % pill_count)

	print("[CI] Loot spawns verified (16/16 unique escape items, %d sanity pills, %d containers)." % [pill_count, containers.size()])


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
