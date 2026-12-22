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
		print("[CI] PASS: All script, scene, invariant, mobile-mode, loot, enemy, physics, hiding, day-reset, and escape-route checks succeeded.")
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
	var ponti_pre := _main_inst.get_node_or_null("Pontianak")
	if ponti_pre == null:
		_failures.append("Pontianak missing from main.tscn")
	else:
		var closed_portals: Array = ponti_pre.call("get_open_exterior_portals")
		if not closed_portals.is_empty():
			_failures.append("Pontianak should see 0 open exterior portals when all grilles are closed, found %d" % closed_portals.size())
	_check_exterior_grilles()
	_check_enemy_pathfinding_and_stealth()
	_check_drop_physics_and_noise()
	_check_hiding_spots_and_wardrobe_drawers()
	_check_front_main_gate()
	_check_back_main_gate()
	_check_garage_car_route()
	_check_stone_well_route()
	_check_underground_tunnel_route()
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


func _check_match_loot_spawns() -> void:
	var containers := get_nodes_in_group("searchable_containers")
	if containers.size() != 64:
		_failures.append("Expected 64 searchable_containers in main.tscn, found %d" % containers.size())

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

	var min_pills := 999
	var max_pills := -1
	var rolls_passed := 0

	for roll_idx in range(LOOT_STRESS_ROLLS):
		if roll_idx > 0:
			_clear_spawned_world_items()
			_main_inst.call("_spawn_escape_items")
			_main_inst.call("_spawn_sanity_pills")

		var roll_errors: Array[String] = []
		var item_counts: Dictionary = {}
		var pill_count := 0
		var surface_entries: Array[Dictionary] = []

		for child in _main_inst.get_children():
			var nm := str(child.name)
			if nm.begins_with("EscapeItem_") and child is Node3D:
				var iid := nm.trim_prefix("EscapeItem_")
				var pos := (child as Node3D).global_position
				item_counts[iid] = int(item_counts.get(iid, 0)) + 1
				surface_entries.append({"name": nm, "pos": pos})
				if iid in INDOOR_GRILLE_KEYS and (pos.x > 40.0 or pos.z > 24.0):
					roll_errors.append("Indoor grille key '%s' spawned outdoors at %s" % [iid, str(pos)])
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
				if sid in INDOOR_GRILLE_KEYS and cid == "garage_workbench":
					roll_errors.append("Indoor grille key '%s' spawned in garage_workbench" % sid)
				if sid in BULKY_ESCAPE_ITEMS and not bool(sc.get("is_large")):
					roll_errors.append("Bulky item '%s' spawned in small container '%s'" % [sid, cid])

		if well != null:
			var wid := str(well.get("stored_item_id"))
			if wid == "well_crank":
				roll_errors.append("StoneWellCrank must not store 'well_crank' inside itself")
			elif wid in INDOOR_GRILLE_KEYS:
				roll_errors.append("StoneWellCrank must not store indoor grille key '%s'" % wid)
			elif not wid.is_empty():
				item_counts[wid] = int(item_counts.get(wid, 0)) + 1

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

		min_pills = mini(min_pills, pill_count)
		max_pills = maxi(max_pills, pill_count)

		if not roll_errors.is_empty():
			for err in roll_errors:
				_failures.append("[Roll %d] %s" % [roll_idx, err])
			break
		rolls_passed += 1

	if rolls_passed == LOOT_STRESS_ROLLS:
		print("[CI] Loot spawns stress-tested across %d random rolls (%d/%d unique items, indoor grille keys & bulky-size rules, pills %d..%d, %d containers, %d+%d+%d tables)." % [LOOT_STRESS_ROLLS, expected_items.size(), expected_items.size(), min_pills, max_pills, containers.size(), indoor_spots.size(), garage_spots.size(), barn_spots.size()])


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
	_check_new_day_reset()


func _check_enemy_pathfinding_and_stealth() -> void:
	var ponti := _main_inst.get_node_or_null("Pontianak") as CharacterBody3D
	var pocong := _main_inst.get_node_or_null("Pocong")
	if ponti == null:
		_failures.append("Pontianak missing from main.tscn")
		return
	if pocong == null:
		_failures.append("Pocong missing from main.tscn")
		return

	# 1. Open Ext_FrontLiving inner glass door so both grille + glass are open
	var living_grp := _main_inst.get_node_or_null("HouseDoors/Ext_FrontLiving")
	if living_grp != null:
		for ch in living_grp.get_children():
			if str(ch.name).contains("Glass") and ch.has_method("open_for_enemy") and not bool(ch.get("is_open")):
				ch.call("open_for_enemy")
				break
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
	if wardrobes.size() != 7:
		_failures.append("Expected 7 wardrobe hiding spots, found %d" % wardrobes.size())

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

	print("[CI] New-day reset verified (dropped item kept, hatch/bed/wardrobe reset, Day-2 pills=%d)." % day2_pills)
