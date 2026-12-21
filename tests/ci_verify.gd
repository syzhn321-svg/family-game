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

var _failures: Array[String] = []


func _init() -> void:
	print("[CI] Starting Family headless verification...")

	_check_all_scripts()
	_check_all_scenes()
	_check_core_invariants()

	if _failures.is_empty():
		print("[CI] PASS: All script, scene, and invariant checks succeeded.")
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
