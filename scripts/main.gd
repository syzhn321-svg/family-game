@tool
extends Node3D

@onready var players_container: Node3D = $Players
@onready var multiplayer_spawner: MultiplayerSpawner = $MultiplayerSpawner
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var spawn_point: Vector3 = Vector3(11.89, 1.02, 3.24)

const PLAYER_SCENE := preload("res://scenes/player.tscn")
const HOUSE_ENV_SCRIPT := preload("res://scripts/house_environment.gd")
const PONTIANAK_SCENE := preload("res://scenes/pontianak.tscn")
const POCONG_SCENE := preload("res://scenes/pocong.tscn")
const INTRO_CUTSCENE_SCRIPT := preload("res://scripts/intro_cutscene.gd")
const FLASHLIGHT_PICKUP_SCRIPT := preload("res://scripts/flashlight_pickup.gd")
const RETRO_VHS_SHADER := preload("res://shaders/retro_vhs.gdshader")

signal enemy_revealed_changed(revealed: bool, reason: String)

const CELLAR_SPAWN_POINTS: Array[Vector3] = [
	Vector3(4.1, -3.1, 11.1),  # Cell 1 (North-West)
	Vector3(7.7, -3.1, 11.1),  # Cell 2 (North-East)
	Vector3(4.1, -3.1, 17.3),  # Cell 3 (South-West)
	Vector3(7.7, -3.1, 17.3),  # Cell 4 (South-East)
]

const CELLAR_PICKUP_POINTS: Array[Vector3] = [
	Vector3(4.05, -3.20, 12.25),  # Inside Cell 1 beside CellDoor_1
	Vector3(7.85, -3.20, 12.25),  # Inside Cell 2 beside CellDoor_2
	Vector3(4.05, -3.20, 16.15),  # Inside Cell 3 beside CellDoor_3
	Vector3(7.85, -3.20, 16.15),  # Inside Cell 4 beside CellDoor_4
]

var house_env: Node = null
var pontianak_node: Node = null
var pocong_node: Node = null
var intro_cutscene: Node3D = null
var intro_active: bool = true
var enemy_reveal_mode: String = "triggered"
var enemy_revealed: bool = false
var _enemy_reveal_timer: Timer = null
var _spawn_slot: int = 0
var _shuffled_cell_indices: Array[int] = [0, 1, 2, 3]
var _cell_pickups: Dictionary = {}
var current_day: int = 1
const MAX_DAYS: int = 3
var _day_transition_active: bool = false
var _clients_in_world: Dictionary = {1: true}
var _world_players_spawned: bool = false
var _waiting_cam: Camera3D = null
var _waiting_overlay: CanvasLayer = null  # cell_idx -> {"mode": String, "owner": int}
var _retro_layer: CanvasLayer = null
var _retro_rect: ColorRect = null


func _ready() -> void:
	# Clean up any previous editor preview children if reopening/reloading
	for old_name in ["HouseEnvironment", "PerimeterBrickWall", "PathAndRoad", "TropicalFoliage", "GroundTerrain", "BasementCellar", "HouseAttic", "DecorationsRoot"]:
		var old_node := get_node_or_null(old_name)
		if old_node and is_instance_valid(old_node):
			old_node.queue_free()

	house_env = HOUSE_ENV_SCRIPT.new()
	add_child(house_env)
	house_env.build(self)

	# When running inside the Godot Editor 3D viewport, stop here (preview mode only)
	if Engine.is_editor_hint():
		return

	randomize()
	_shuffled_cell_indices = [0, 1, 2, 3]
	_shuffled_cell_indices.shuffle()

	_apply_host_environment_settings()
	_setup_retro_filter()
	_spawn_enemies()
	if players_container and not players_container.child_entered_tree.is_connected(_on_player_node_added):
		players_container.child_entered_tree.connect(_on_player_node_added)
	if multiplayer_spawner:
		multiplayer_spawner.spawn_function = Callable(self, "_custom_spawn_player")
	_start_intro_cutscene()

	var net := get_node_or_null("/root/NetworkManager")
	var is_singleplayer_game: bool = (net == null) or net.is_singleplayer or (net.host_settings.get("max_players", 4) == 1 and net.players.size() <= 1 and not net.is_webrtc_mode)

	var is_offline: bool = (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) \
		or (net == null) \
		or (net.get("peer") == null and net.get("webrtc_mp") == null) \
		or is_singleplayer_game

	if net and net.has_signal("visual_presets_changed") and not net.visual_presets_changed.is_connected(_apply_visual_presets):
		net.visual_presets_changed.connect(_apply_visual_presets)

	# If running in single-player / test mode without active multiplayer session
	if is_offline:
		_spawn_player(1)
		return

	# Connect disconnect/leave handlers on ALL peers (host and clients)
	if net:
		if not net.player_disconnected.is_connected(_on_player_disconnected):
			net.player_disconnected.connect(_on_player_disconnected)
		if net.has_signal("player_left") and not net.player_left.is_connected(_on_player_left):
			net.player_left.connect(_on_player_left)
		if not net.server_disconnected.is_connected(_on_server_disconnected):
			net.server_disconnected.connect(_on_server_disconnected)

	# Only the host/server spawns players once peers have entered main.tscn
	if multiplayer.is_server():
		_clients_in_world = {1: true}
		_world_players_spawned = false
		if net:
			if not net.player_connected.is_connected(_on_player_connected):
				net.player_connected.connect(_on_player_connected)
			if _are_all_clients_in_world():
				_spawn_all_lobby_players()
			else:
				get_tree().create_timer(3.0).timeout.connect(func() -> void:
					if not _world_players_spawned:
						_spawn_all_lobby_players()
				)
		else:
			_spawn_player(1)
	else:
		_rpc_client_entered_world.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_client_entered_world() -> void:
	if not multiplayer.is_server():
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	_clients_in_world[sender_id] = true
	if _world_players_spawned:
		_spawn_player(sender_id)
	elif _are_all_clients_in_world():
		_spawn_all_lobby_players()


func _are_all_clients_in_world() -> bool:
	var net := get_node_or_null("/root/NetworkManager")
	if not net:
		return true
	for pid in net.players:
		if not _clients_in_world.has(pid):
			return false
	return true


func _spawn_all_lobby_players() -> void:
	if _world_players_spawned or not multiplayer.is_server():
		return
	_world_players_spawned = true
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		if not net.players.has(1):
			_spawn_player(1)
		for peer_id in net.players:
			_spawn_player(peer_id)
	else:
		_spawn_player(1)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_scale = 1.0


func _setup_retro_filter() -> void:
	if _retro_layer and is_instance_valid(_retro_layer):
		return
	_retro_layer = CanvasLayer.new()
	_retro_layer.name = "RetroFilterLayer"
	_retro_layer.layer = 1
	add_child(_retro_layer)

	_retro_rect = ColorRect.new()
	_retro_rect.name = "RetroVHSOverlay"
	_retro_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_retro_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = RETRO_VHS_SHADER
	_retro_rect.material = mat
	_retro_layer.add_child(_retro_rect)

	_apply_visual_presets()


func _apply_visual_presets() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var scale_preset: String = str(net.get_render_scale_preset()) if (net and net.has_method("get_render_scale_preset")) else "Normal"
	var vhs_preset: String = str(net.get_vhs_preset()) if (net and net.has_method("get_vhs_preset")) else "Normal"

	var scale_val := 0.50
	var snap_enabled := true
	match scale_preset:
		"Native":
			scale_val = 1.0
			snap_enabled = false
		"High":
			scale_val = 0.75
		"Low":
			scale_val = 0.35
		_:
			scale_val = 0.50

	var vhs_enabled := (vhs_preset != "Off")
	var mat := _retro_rect.material as ShaderMaterial if _retro_rect else null
	if mat:
		var vp := get_viewport()
		var vp_h := float(vp.get_visible_rect().size.y) if vp else 720.0
		var virt_h := clampf(roundf(vp_h * scale_val), 160.0, 1080.0) if snap_enabled else 360.0
		mat.set_shader_parameter("enable_pixel_snap", snap_enabled)
		mat.set_shader_parameter("enable_vhs_fx", vhs_enabled)
		mat.set_shader_parameter("pixel_height", virt_h)
		match vhs_preset:
			"Light":
				mat.set_shader_parameter("color_levels", 48.0)
				mat.set_shader_parameter("dither_strength", 0.35)
				mat.set_shader_parameter("chromatic_aberration", 0.0009)
				mat.set_shader_parameter("scanline_strength", 0.035)
				mat.set_shader_parameter("noise_strength", 0.012)
				mat.set_shader_parameter("vignette_strength", 0.18)
			"Heavy":
				mat.set_shader_parameter("color_levels", 20.0)
				mat.set_shader_parameter("dither_strength", 0.80)
				mat.set_shader_parameter("chromatic_aberration", 0.0024)
				mat.set_shader_parameter("scanline_strength", 0.11)
				mat.set_shader_parameter("noise_strength", 0.038)
				mat.set_shader_parameter("vignette_strength", 0.36)
			_:
				mat.set_shader_parameter("color_levels", 32.0)
				mat.set_shader_parameter("dither_strength", 0.55)
				mat.set_shader_parameter("chromatic_aberration", 0.0014)
				mat.set_shader_parameter("scanline_strength", 0.06)
				mat.set_shader_parameter("noise_strength", 0.022)
				mat.set_shader_parameter("vignette_strength", 0.26)

	if _retro_layer and is_instance_valid(_retro_layer):
		_retro_layer.visible = snap_enabled or vhs_enabled
	var vp := get_viewport()
	if vp:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = scale_val


func _apply_host_environment_settings() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	var atmosphere: String = "Midnight"
	if net:
		atmosphere = net.host_settings.get("atmosphere", "Midnight")
	
	if not world_env or not world_env.environment:
		return
	
	# Duplicate environment instance so edits don't contaminate disk cache
	world_env.environment = world_env.environment.duplicate()
	var env := world_env.environment
	
	if atmosphere == "Midnight":
		# 1. Extinguish sun completely
		if sun_light:
			sun_light.visible = false
			sun_light.light_energy = 0.0
		
		# 2. Complete pitch black background (no glowing sky)
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.0, 0.0, 0.0, 1.0)
		env.background_energy_multiplier = 0.0
		
		# 3. Disable all ambient bounce lighting
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.0, 0.0, 0.0, 1.0)
		env.ambient_light_energy = 0.0
		
		# 4. Disable sky reflections & glowing aura
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.glow_enabled = false
		print("World: Midnight atmosphere applied — PITCH BLACK mode active.")
	else:
		# Dim twilight dusk
		if sun_light:
			sun_light.visible = true
			sun_light.light_energy = 0.25
			sun_light.light_color = Color(0.9, 0.55, 0.35)
		
		env.background_mode = Environment.BG_SKY
		env.background_energy_multiplier = 0.3
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.12, 0.1, 0.15, 1.0)
		env.ambient_light_energy = 0.15
		print("World: Dusk atmosphere applied.")


func _start_intro_cutscene() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		enemy_reveal_mode = str(net.host_settings.get("enemy_reveal", "triggered"))
	else:
		enemy_reveal_mode = "triggered"

	intro_active = true
	intro_cutscene = INTRO_CUTSCENE_SCRIPT.new()
	intro_cutscene.name = "IntroCutscene"
	intro_cutscene.enemy_reveal_mode = enemy_reveal_mode
	intro_cutscene.spawn_origin = spawn_point
	intro_cutscene.cutscene_finished.connect(_on_intro_cutscene_finished)
	add_child(intro_cutscene)


func _on_player_node_added(node: Node) -> void:
	if not node.has_method("set_cutscene_mode"):
		return
	get_tree().process_frame.connect(func() -> void:
		if not is_instance_valid(node) or not node.is_multiplayer_authority():
			return
		_clear_waiting_for_host_camera()
		if intro_active:
			if intro_cutscene and is_instance_valid(intro_cutscene):
				intro_cutscene.spawn_origin = node.global_position
			node.set_cutscene_mode(true)
		else:
			node.set_cutscene_mode(false)
	, CONNECT_ONE_SHOT)


func _on_intro_cutscene_finished() -> void:
	intro_active = false
	var found_local := false
	if is_instance_valid(players_container):
		for p in players_container.get_children():
			if is_instance_valid(p) and p.is_multiplayer_authority() and p.has_method("set_cutscene_mode"):
				found_local = true
				p.set_cutscene_mode(false)
	if not found_local:
		_show_waiting_for_host_camera()
	_setup_enemy_reveal_rule()


func _show_waiting_for_host_camera() -> void:
	if not _waiting_cam or not is_instance_valid(_waiting_cam):
		_waiting_cam = Camera3D.new()
		_waiting_cam.name = "WaitingForHostCamera"
		_waiting_cam.fov = 64.0
		add_child(_waiting_cam)
		_waiting_cam.global_position = Vector3(11.89, 1.8, 14.2)
		_waiting_cam.look_at(Vector3(11.89, 1.4, 10.0), Vector3.UP)
	_waiting_cam.current = true
	if not _waiting_overlay or not is_instance_valid(_waiting_overlay):
		_waiting_overlay = CanvasLayer.new()
		_waiting_overlay.layer = 50
		add_child(_waiting_overlay)
		var bg := ColorRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.color = Color(0.02, 0.02, 0.03, 0.92)
		_waiting_overlay.add_child(bg)
		var lbl := Label.new()
		lbl.set_anchors_preset(Control.PRESET_CENTER)
		lbl.text = "SYNCING WITH HOST..."
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 22)
		lbl.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
		_waiting_overlay.add_child(lbl)


func _clear_waiting_for_host_camera() -> void:
	if _waiting_cam and is_instance_valid(_waiting_cam):
		_waiting_cam.queue_free()
	_waiting_cam = null
	if _waiting_overlay and is_instance_valid(_waiting_overlay):
		_waiting_overlay.queue_free()
	_waiting_overlay = null


func _setup_enemy_reveal_rule() -> void:
	var net := get_node_or_null("/root/NetworkManager")
	if net:
		enemy_reveal_mode = str(net.host_settings.get("enemy_reveal", "triggered"))
	else:
		enemy_reveal_mode = "triggered"

	if enemy_reveal_mode == "immediate":
		reveal_enemy("immediate")
		return

	# Delayed mode uses a 60s grace period; Triggered mode waits for an external
	# trigger (or a 90s backup timer so players cannot stall indefinitely).
	var wait_sec := 60.0 if enemy_reveal_mode == "delayed" else 90.0
	_enemy_reveal_timer = Timer.new()
	_enemy_reveal_timer.name = "EnemyRevealTimer"
	_enemy_reveal_timer.one_shot = true
	_enemy_reveal_timer.wait_time = wait_sec
	_enemy_reveal_timer.timeout.connect(func() -> void:
		reveal_enemy("timer")
	)
	add_child(_enemy_reveal_timer)
	_enemy_reveal_timer.start()


func reveal_enemy(reason: String = "trigger") -> void:
	if enemy_revealed:
		return
	enemy_revealed = true
	if _enemy_reveal_timer and is_instance_valid(_enemy_reveal_timer):
		_enemy_reveal_timer.stop()
	print("World: Enemy revealed (mode=%s, reason=%s)." % [enemy_reveal_mode, reason])
	if pontianak_node and pontianak_node.has_method("set_active"):
		pontianak_node.set_active(true)
	if pocong_node and pocong_node.has_method("set_active"):
		pocong_node.set_active(true)
	enemy_revealed_changed.emit(true, reason)


func _spawn_enemies() -> void:
	pontianak_node = PONTIANAK_SCENE.instantiate()
	pontianak_node.name = "Pontianak"
	pontianak_node.position = Vector3(37.5, 0.2, 27.0)
	add_child(pontianak_node)

	pocong_node = POCONG_SCENE.instantiate()
	pocong_node.name = "Pocong"
	add_child(pocong_node)

	if pocong_node.has_signal("jumpscare_triggered") and pontianak_node.has_method("alert_to_noise"):
		pocong_node.jumpscare_triggered.connect(func(world_pos: Vector3) -> void:
			pontianak_node.alert_to_noise(world_pos, 1.5)
		)


func _on_player_connected(peer_id: int, _info: Dictionary) -> void:
	for c_idx in _cell_pickups.keys():
		var cellar_node := get_node_or_null("BasementCellar")
		if cellar_node and cellar_node.has_node("CellFlashlight_%d" % int(c_idx)):
			var info: Dictionary = _cell_pickups[c_idx]
			_rpc_spawn_cell_flashlight.rpc_id(peer_id, int(c_idx), str(info["mode"]), int(info["owner"]))
	_spawn_player(peer_id)


func _on_player_disconnected(peer_id: int) -> void:
	if not is_instance_valid(players_container):
		return
	var player_node := players_container.get_node_or_null(str(peer_id))
	if player_node and is_instance_valid(player_node):
		player_node.queue_free()


func _on_player_left(_peer_id: int, player_name: String) -> void:
	_show_network_notice("%s left the game." % player_name, Color(0.95, 0.78, 0.42))


func _on_server_disconnected() -> void:
	if not is_inside_tree():
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = false
	_show_network_notice("Host disconnected, returning to Main Menu...", Color(0.95, 0.45, 0.45))
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main_menu.tscn")


func _show_network_notice(msg: String, color: Color = Color(0.95, 0.85, 0.55)) -> void:
	if not is_inside_tree():
		return
	var old := get_node_or_null("NetworkNoticeLayer")
	if old:
		old.queue_free()
	var layer := CanvasLayer.new()
	layer.name = "NetworkNoticeLayer"
	layer.layer = 50
	var lbl := Label.new()
	lbl.text = msg
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.anchor_left = 0.2
	lbl.anchor_right = 0.8
	lbl.anchor_top = 0.05
	lbl.anchor_bottom = 0.12
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 4)
	layer.add_child(lbl)
	add_child(layer)
	var t := get_tree().create_timer(3.5)
	t.timeout.connect(func() -> void:
		if is_instance_valid(layer):
			layer.queue_free()
	)


func _custom_spawn_player(data: Variant) -> Node:
	var d: Dictionary = data as Dictionary if data is Dictionary else {}
	var peer_id: int = int(d.get("peer_id", 1))
	var p_name: String = str(d.get("player_name", "Player %d" % peer_id))
	var role_to_assign: String = str(d.get("role", "normal"))
	var char_to_assign: String = str(d.get("character", "Syazril"))
	var cell_pos: Vector3 = d.get("pos", CELLAR_SPAWN_POINTS[0])
	var rot_y: float = float(d.get("rot_y", 0.0))

	var player := PLAYER_SCENE.instantiate()
	player.name = str(peer_id)
	player.player_name = p_name
	player.flashlight_mode = role_to_assign
	player.has_flashlight = false
	player.flashlight_is_on = false
	player.character_name = char_to_assign
	player.set_meta("character_name", char_to_assign)
	player.position = cell_pos
	player.rotation.y = rot_y
	player.wake_state = 0
	player.wake_progress = 0.0
	return player


func _spawn_player(peer_id: int) -> void:
	if players_container.has_node(str(peer_id)):
		return
	
	var net := get_node_or_null("/root/NetworkManager")
	var p_name: String = "Player %d" % peer_id
	var role_to_assign: String = "normal"
	var char_to_assign: String = "Syazril"
	if net and net.players.has(peer_id):
		p_name = str(net.players[peer_id].get("name", p_name))
		role_to_assign = str(net.players[peer_id].get("role", "normal"))
		char_to_assign = str(net.players[peer_id].get("character", "Syazril"))
	
	if role_to_assign.is_empty() or role_to_assign == "random":
		if net:
			var mode: String = str(net.host_settings.get("flashlight_mode", "normal"))
			if mode in ["crank", "battery", "lantern", "uv", "normal", "disabled"]:
				role_to_assign = mode
			else:
				role_to_assign = "battery"
		else:
			role_to_assign = "normal"

	if net and not bool(net.host_settings.get("flashlight_enabled", true)):
		role_to_assign = "disabled"

	if char_to_assign.is_empty() or char_to_assign == "random":
		char_to_assign = "Syazril"

	if _spawn_slot > 0 and _spawn_slot % _shuffled_cell_indices.size() == 0:
		_shuffled_cell_indices.shuffle()
	var cell_idx: int = _shuffled_cell_indices[_spawn_slot % _shuffled_cell_indices.size()]
	_spawn_slot += 1
	var cell_pos: Vector3 = CELLAR_SPAWN_POINTS[cell_idx]
	# Face North cells toward +Z corridor (door), South cells toward -Z corridor (door)
	var rot_y: float = PI if cell_pos.z < 14.2 else 0.0

	var spawn_data := {
		"peer_id": peer_id,
		"player_name": p_name,
		"role": role_to_assign,
		"character": char_to_assign,
		"pos": cell_pos,
		"rot_y": rot_y,
	}

	var is_offline_mp := (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) or (net == null) or (net.get("peer") == null and net.get("webrtc_mp") == null)
	if is_offline_mp or multiplayer_spawner == null:
		var local_player := _custom_spawn_player(spawn_data)
		players_container.add_child(local_player, true)
	else:
		multiplayer_spawner.spawn(spawn_data)

	print("World: Spawned '%s' in Cell %d (Authority ID: %d, Character: %s, Role: %s)" % [p_name, cell_idx + 1, peer_id, char_to_assign, role_to_assign])

	if role_to_assign != "disabled":
		_cell_pickups[cell_idx] = {"mode": role_to_assign, "owner": peer_id}
		if is_offline_mp:
			_spawn_cell_flashlight_local(cell_idx, role_to_assign, peer_id)
		else:
			_rpc_spawn_cell_flashlight.rpc(cell_idx, role_to_assign, peer_id)


@rpc("authority", "call_local", "reliable")
func _rpc_spawn_cell_flashlight(cell_idx: int, mode: String, owner_id: int) -> void:
	_spawn_cell_flashlight_local(cell_idx, mode, owner_id)


func _spawn_cell_flashlight_local(cell_idx: int, mode: String, owner_id: int) -> void:
	var cellar_node := get_node_or_null("BasementCellar")
	if not cellar_node:
		return
	var pickup_name := "CellFlashlight_%d" % cell_idx
	var old_pickup := cellar_node.get_node_or_null(pickup_name)
	if old_pickup and is_instance_valid(old_pickup):
		old_pickup.queue_free()

	var pickup := FLASHLIGHT_PICKUP_SCRIPT.new()
	pickup.name = pickup_name
	pickup.position = CELLAR_PICKUP_POINTS[cell_idx % CELLAR_PICKUP_POINTS.size()]
	cellar_node.add_child(pickup)
	pickup.setup(mode, owner_id)


@rpc("any_peer", "call_local", "reliable")
func on_player_life_changed() -> void:
	if _day_transition_active:
		return
	var is_offline := (multiplayer.multiplayer_peer == null) or (multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
	if not is_offline and not multiplayer.is_server():
		return

	var players := get_tree().get_nodes_in_group("players")
	if players.is_empty():
		return
	var alive_count := 0
	for p in players:
		if is_instance_valid(p) and int(p.get("life_state")) == 0:
			alive_count += 1
	if alive_count > 0:
		return

	_day_transition_active = true
	var net := get_node_or_null("/root/NetworkManager")
	var max_days: int = int(net.host_settings.get("max_days", 3)) if net else MAX_DAYS
	if max_days > 1 and current_day < max_days:
		var next_day := current_day + 1
		if is_offline:
			_rpc_start_next_day(next_day, max_days)
		else:
			_rpc_start_next_day.rpc(next_day, max_days)
	else:
		if is_offline:
			_rpc_trigger_game_over(current_day, max_days)
		else:
			_rpc_trigger_game_over.rpc(current_day, max_days)


@rpc("authority", "call_local", "reliable")
func _rpc_start_next_day(next_day: int, max_days: int = 3) -> void:
	current_day = next_day
	_day_transition_active = true
	var layer := _show_day_banner("DAY %d FAILED" % (next_day - 1), "Waking up on Day %d of %d..." % [next_day, max_days])
	await get_tree().create_timer(3.2).timeout
	if layer and is_instance_valid(layer):
		layer.queue_free()

	var players := get_tree().get_nodes_in_group("players")
	for i in range(players.size()):
		var p := players[i]
		if is_instance_valid(p) and p.has_method("reset_for_new_day"):
			var cell_idx := _shuffled_cell_indices[i % _shuffled_cell_indices.size()]
			p.reset_for_new_day(CELLAR_SPAWN_POINTS[cell_idx])

	for enemy in get_tree().get_nodes_in_group("pontianak"):
		if is_instance_valid(enemy) and enemy.has_method("reset_to_roam"):
			enemy.reset_to_roam()
	_day_transition_active = false


@rpc("authority", "call_local", "reliable")
func _rpc_trigger_game_over(final_day: int, max_days: int = 3) -> void:
	_day_transition_active = true
	var sub := "All survivors lost on Day %d of %d. Returning to menu..." % [final_day, max_days] if max_days > 1 else "All survivors lost. Returning to menu..."
	_show_day_banner("GAME OVER", sub)
	await get_tree().create_timer(3.8).timeout
	var net := get_node_or_null("/root/NetworkManager")
	if net and net.has_method("leave_game_gracefully"):
		net.leave_game_gracefully()
	else:
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _show_day_banner(title_text: String, sub_text: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 95
	add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.01, 0.01, 0.92)
	layer.add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.anchor_left = 0.12
	vbox.anchor_right = 0.88
	vbox.anchor_top = 0.36
	vbox.anchor_bottom = 0.64
	vbox.add_theme_constant_override("separation", 12)
	layer.add_child(vbox)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(0.88, 0.16, 0.16))
	vbox.add_child(title)

	var sub := Label.new()
	sub.text = sub_text
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 20)
	sub.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
	vbox.add_child(sub)
	return layer
