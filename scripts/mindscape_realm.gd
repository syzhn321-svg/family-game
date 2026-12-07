class_name MindscapeRealm
extends Node3D

## Local-only Jumpscare transition + Individual Solo Mindscape for a Paranoid (DOWNED) player.
## Both phases render in an isolated SubViewport (own_world_3d = true) so Midnight darkness
## never hides the jumpscare or the Mindscape arena.

signal escaped_mindscape
signal hallucination_hit(penalty_seconds: float)

const PONTIANAK_SCENE := preload("res://scenes/pontianak.tscn")
const POCONG_SCENE := preload("res://scenes/pocong.tscn")
const VIGNETTE_SHADER := preload("res://shaders/menu_vignette.gdshader")
const JUMPSCARE_SFX_PATH := "res://assets/audio/sfx_pocong_jumpscare.wav"

const JUMPSCARE_DURATION: float = 1.65
const WALK_SPEED: float = 3.85
const STALKER_SPEED: float = 2.35

var _owner_player: Node3D = null
var _phase_time: float = 0.0
var _in_jumpscare: bool = true
var _in_mindscape: bool = false
var _is_spectator_mode: bool = false
var _hit_cooldown: float = 0.0
var _finished: bool = false

# Isolated SubViewport UI
var _overlay_layer: CanvasLayer = null
var _vp_container: SubViewportContainer = null
var _vp: SubViewport = null
var _world_env: WorldEnvironment = null
var _jumpscare_root: Node3D = null
var _jumpscare_cam: Camera3D = null
var _jumpscare_ghost: Node3D = null
var _jumpscare_enemy_type: String = "pontianak"
var _vignette_rect: ColorRect = null
var _vignette_mat: ShaderMaterial = null
var _fade_rect: ColorRect = null
var _jumpscare_sfx: AudioStreamPlayer = null

# Mindscape 3D world (inside _vp)
var _arena_root: Node3D = null
var _avatar: CharacterBody3D = null
var _avatar_head: Node3D = null
var _avatar_cam: Camera3D = null
var _yaw: float = 0.0
var _pitch: float = 0.0
var _anchor_pos: Vector3 = Vector3.ZERO
var _anchor_orb: MeshInstance3D = null
var _stalkers: Array[Node3D] = []
var _stalker_spawns: Array[Vector3] = []
var _mouse_sens: float = 0.0028


func setup(player_node: Node3D, enemy_type: String = "pontianak") -> void:
	_owner_player = player_node
	_jumpscare_enemy_type = enemy_type
	_is_spectator_mode = false
	_build_viewport_and_ui()
	_build_jumpscare_stage()
	_build_mindscape_arena()
	_start_jumpscare()


func setup_spectator(player_node: Node3D) -> void:
	_owner_player = player_node
	_is_spectator_mode = true
	_build_viewport_and_ui()
	_build_mindscape_arena()
	_enter_mindscape_phase()


func is_in_mindscape_phase() -> bool:
	return _in_mindscape and not _finished


func get_sync_state() -> Array:
	if not _in_mindscape or not _avatar:
		return []
	var s0 := _stalkers[0].position if _stalkers.size() > 0 and is_instance_valid(_stalkers[0]) else Vector3(-6.5, 0.05, -2.0)
	var s1 := _stalkers[1].position if _stalkers.size() > 1 and is_instance_valid(_stalkers[1]) else Vector3(6.5, 0.05, -6.0)
	return [_avatar.position, _yaw, _pitch, s0, s1]


func apply_spectator_state(state: Array, delta: float) -> void:
	if not _is_spectator_mode or state.size() < 5:
		return
	var blend := minf(1.0, delta * 14.0)
	if _avatar and state[0] is Vector3:
		_avatar.position = _avatar.position.lerp(state[0], blend)
		_avatar.rotation.y = lerp_angle(_avatar.rotation.y, float(state[1]), blend)
	if _avatar_head:
		_avatar_head.rotation.x = lerpf(_avatar_head.rotation.x, float(state[2]), blend)
	if _stalkers.size() > 0 and is_instance_valid(_stalkers[0]) and state[3] is Vector3:
		_stalkers[0].position = _stalkers[0].position.lerp(state[3], blend)
		if _avatar:
			_stalkers[0].look_at(Vector3(_avatar.position.x, _stalkers[0].position.y, _avatar.position.z), Vector3.UP)
			_stalkers[0].rotate_y(PI)
	if _stalkers.size() > 1 and is_instance_valid(_stalkers[1]) and state[4] is Vector3:
		_stalkers[1].position = _stalkers[1].position.lerp(state[4], blend)
		if _avatar:
			_stalkers[1].look_at(Vector3(_avatar.position.x, _stalkers[1].position.y, _avatar.position.z), Vector3.UP)
			_stalkers[1].rotate_y(PI)


func _exit_tree() -> void:
	if _overlay_layer and is_instance_valid(_overlay_layer):
		_overlay_layer.queue_free()
	_overlay_layer = null


func is_active() -> bool:
	return not _finished


func handle_look(relative: Vector2, sens_mult: float = 1.0) -> void:
	if not _in_mindscape or _finished or not _avatar_head:
		return
	_yaw -= relative.x * _mouse_sens * sens_mult
	_pitch = clampf(_pitch - relative.y * _mouse_sens * sens_mult, deg_to_rad(-75.0), deg_to_rad(75.0))
	if _avatar:
		_avatar.rotation.y = _yaw
	_avatar_head.rotation.x = _pitch


func _build_viewport_and_ui() -> void:
	_overlay_layer = CanvasLayer.new()
	_overlay_layer.name = "MindscapeOverlayLayer"
	_overlay_layer.layer = 32
	add_child(_overlay_layer)

	_vp_container = SubViewportContainer.new()
	_vp_container.name = "MindscapeViewportContainer"
	_vp_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vp_container.stretch = true
	_vp_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay_layer.add_child(_vp_container)

	_vp = SubViewport.new()
	_vp.name = "MindscapeViewport"
	_vp.own_world_3d = true
	_vp.transparent_bg = false
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_vp)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.22, 0.06, 0.06)
	env.ambient_light_energy = 0.14
	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	_vp.add_child(_world_env)

	# Transparent-center vignette overlay so the face & arena remain crystal clear
	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "MindscapeVignette"
	_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = VIGNETTE_SHADER
	_vignette_mat.set_shader_parameter("base_color", Color(0.12, 0.0, 0.0, 0.0))
	_vignette_mat.set_shader_parameter("vignette_color", Color(0.02, 0.0, 0.0, 0.92))
	_vignette_mat.set_shader_parameter("vignette_intensity", 1.05)
	_vignette_mat.set_shader_parameter("vignette_radius", 0.36)
	_vignette_mat.set_shader_parameter("breathing_speed", 4.0)
	_vignette_mat.set_shader_parameter("breathing_strength", 0.035)
	_vignette_rect.material = _vignette_mat
	_overlay_layer.add_child(_vignette_rect)

	_fade_rect = ColorRect.new()
	_fade_rect.name = "TransitionFade"
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_overlay_layer.add_child(_fade_rect)

	_jumpscare_sfx = AudioStreamPlayer.new()
	_jumpscare_sfx.name = "JumpscareSfx"
	if ResourceLoader.exists(JUMPSCARE_SFX_PATH):
		_jumpscare_sfx.stream = load(JUMPSCARE_SFX_PATH)
	_jumpscare_sfx.volume_db = -1.5
	add_child(_jumpscare_sfx)


func _build_jumpscare_stage() -> void:
	_jumpscare_root = Node3D.new()
	_jumpscare_root.name = "JumpscareStage"
	_vp.add_child(_jumpscare_root)

	# Pontianak head is at visual_root.y (0.22) + head_group.y (1.82) = 2.04m
	_jumpscare_cam = Camera3D.new()
	_jumpscare_cam.fov = 52.0
	_jumpscare_cam.position = Vector3(0.0, 2.00, 0.44)
	_jumpscare_cam.current = true
	_jumpscare_root.add_child(_jumpscare_cam)

	# Dramatic horror under-side SpotLight (carves shadows, avoids flat frontal wash)
	var key_light := SpotLight3D.new()
	key_light.position = Vector3(-0.36, 1.62, 0.48)
	key_light.spot_range = 3.5
	key_light.spot_angle = 52.0
	key_light.light_energy = 2.6
	key_light.light_color = Color(0.95, 0.80, 0.72)
	key_light.shadow_enabled = true
	_jumpscare_root.add_child(key_light)
	key_light.look_at(Vector3(0.0, 2.02, 0.0), Vector3.UP)

	var rim_light := OmniLight3D.new()
	rim_light.position = Vector3(0.42, 2.18, -0.10)
	rim_light.omni_range = 2.8
	rim_light.light_energy = 1.6
	rim_light.light_color = Color(0.95, 0.12, 0.06)
	_jumpscare_root.add_child(rim_light)

	if _jumpscare_enemy_type == "pocong":
		_jumpscare_ghost = POCONG_SCENE.instantiate()
		if _jumpscare_ghost:
			_jumpscare_ghost.set("cutscene_controlled", true)
			_jumpscare_ghost.set("is_active", true)
			_jumpscare_ghost.set("is_chasing", true)
			_jumpscare_ghost.position = Vector3(0.0, 0.28, 0.0)
			_jumpscare_ghost.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			_jumpscare_root.add_child(_jumpscare_ghost)
			_jumpscare_ghost.set("_blood_blend", 1.0)
			if _jumpscare_ghost.has_method("_update_visual_transition"):
				_jumpscare_ghost.call("_update_visual_transition", 1.0, true, 0.0)
			_configure_visual_only_ghost(_jumpscare_ghost)
	else:
		_jumpscare_ghost = PONTIANAK_SCENE.instantiate()
		if _jumpscare_ghost:
			_jumpscare_ghost.set("is_active", false)
			_jumpscare_ghost.set("is_chasing", true)
			_jumpscare_ghost.position = Vector3(0.0, 0.0, 0.0)
			_jumpscare_ghost.rotation_degrees = Vector3(0.0, 180.0, 0.0)
			_jumpscare_root.add_child(_jumpscare_ghost)
			_configure_visual_only_ghost(_jumpscare_ghost)


func _start_jumpscare() -> void:
	_in_jumpscare = true
	_in_mindscape = false
	_phase_time = 0.0
	if _jumpscare_root:
		_jumpscare_root.visible = true
	if _arena_root:
		_arena_root.visible = false
	if _jumpscare_cam:
		_jumpscare_cam.current = true
	if _jumpscare_sfx and _jumpscare_sfx.stream:
		_jumpscare_sfx.play()


func _build_mindscape_arena() -> void:
	_arena_root = Node3D.new()
	_arena_root.name = "MindscapeArena"
	_arena_root.visible = false
	_vp.add_child(_arena_root)

	var mat_floor := StandardMaterial3D.new()
	mat_floor.albedo_color = Color(0.24, 0.09, 0.10)
	mat_floor.roughness = 0.88

	var mat_wall := StandardMaterial3D.new()
	mat_wall.albedo_color = Color(0.32, 0.12, 0.14)
	mat_wall.roughness = 0.85

	# Floor (26m x 28m)
	_add_static_box(_arena_root, Vector3(0.0, -0.25, 0.0), Vector3(26.0, 0.5, 28.0), mat_floor)
	# Ceiling
	_add_static_box(_arena_root, Vector3(0.0, 4.4, 0.0), Vector3(26.0, 0.5, 28.0), mat_wall)
	# Perimeter walls
	_add_static_box(_arena_root, Vector3(0.0, 2.0, -14.0), Vector3(26.0, 4.5, 0.8), mat_wall)
	_add_static_box(_arena_root, Vector3(0.0, 2.0, 14.0), Vector3(26.0, 4.5, 0.8), mat_wall)
	_add_static_box(_arena_root, Vector3(-13.0, 2.0, 0.0), Vector3(0.8, 4.5, 28.0), mat_wall)
	_add_static_box(_arena_root, Vector3(13.0, 2.0, 0.0), Vector3(0.8, 4.5, 28.0), mat_wall)

	# Nightmare labyrinth pillars / partitions
	var obstacles: Array[Array] = [
		[Vector3(-4.5, 2.0, 5.5), Vector3(6.0, 4.2, 0.9)],
		[Vector3(4.5, 2.0, 5.5), Vector3(6.0, 4.2, 0.9)],
		[Vector3(0.0, 2.0, 0.5), Vector3(7.5, 4.2, 0.9)],
		[Vector3(-7.0, 2.0, -3.5), Vector3(5.5, 4.2, 0.9)],
		[Vector3(7.0, 2.0, -3.5), Vector3(5.5, 4.2, 0.9)],
		[Vector3(-3.2, 2.0, -7.5), Vector3(1.2, 4.2, 3.6)],
		[Vector3(3.2, 2.0, -7.5), Vector3(1.2, 4.2, 3.6)],
	]
	for obs in obstacles:
		_add_static_box(_arena_root, obs[0], obs[1], mat_wall)

	# Bright eerie ember ambient lights inside Mindscape
	for lpos in [Vector3(0, 3.2, 9.5), Vector3(-6.5, 3.2, 0.0), Vector3(6.5, 3.2, 0.0), Vector3(0, 3.2, -9.5)]:
		var ol := OmniLight3D.new()
		ol.position = lpos
		ol.omni_range = 18.0
		ol.light_energy = 2.6
		ol.light_color = Color(1.0, 0.24, 0.12)
		_arena_root.add_child(ol)

	# Reality Anchor (Exit) at far North end with tall glowing light beam
	_anchor_pos = Vector3(0.0, 1.25, -11.4)
	_anchor_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.52
	sm.height = 1.04
	_anchor_orb.mesh = sm
	var anchor_mat := StandardMaterial3D.new()
	anchor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	anchor_mat.albedo_color = Color(1.0, 0.95, 0.78)
	_anchor_orb.material_override = anchor_mat
	_anchor_orb.position = _anchor_pos
	_arena_root.add_child(_anchor_orb)

	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.22
	bm.bottom_radius = 0.45
	bm.height = 4.2
	beam.mesh = bm
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(1.0, 0.90, 0.55, 0.42)
	beam.material_override = beam_mat
	beam.position = Vector3(_anchor_pos.x, 2.1, _anchor_pos.z)
	_arena_root.add_child(beam)

	var anchor_light := OmniLight3D.new()
	anchor_light.position = _anchor_pos + Vector3(0.0, 0.6, 0.0)
	anchor_light.omni_range = 16.0
	anchor_light.light_energy = 4.5
	anchor_light.light_color = Color(1.0, 0.88, 0.62)
	_arena_root.add_child(anchor_light)

	# Mindscape Avatar (local single-player controller)
	_avatar = CharacterBody3D.new()
	_avatar.name = "MindscapeAvatar"
	_avatar.position = Vector3(0.0, 0.05, 11.2)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.34
	cap.height = 1.65
	col.shape = cap
	col.position = Vector3(0.0, 0.85, 0.0)
	_avatar.add_child(col)

	_avatar_head = Node3D.new()
	_avatar_head.position = Vector3(0.0, 1.52, 0.0)
	_avatar.add_child(_avatar_head)

	_avatar_cam = Camera3D.new()
	_avatar_cam.fov = 76.0
	_avatar_cam.current = false
	_avatar_head.add_child(_avatar_cam)

	var self_light := OmniLight3D.new()
	self_light.position = Vector3(0.0, 0.1, 0.0)
	self_light.omni_range = 10.5
	self_light.light_energy = 1.8
	self_light.light_color = Color(1.0, 0.55, 0.35)
	_avatar_head.add_child(self_light)
	_arena_root.add_child(_avatar)

	# 2 Shadow Pontianak Hallucinations
	_stalker_spawns = [Vector3(-6.5, 0.05, -2.0), Vector3(6.5, 0.05, -6.0)]
	for s_pos in _stalker_spawns:
		var st := PONTIANAK_SCENE.instantiate()
		if st:
			st.set("is_active", false)
			st.set("is_chasing", true)
			st.position = s_pos
			_arena_root.add_child(st)
			_configure_visual_only_ghost(st)
			_stalkers.append(st)


func _configure_visual_only_ghost(ghost: Node3D) -> void:
	ghost.visible = true
	ghost.set_physics_process(false)
	ghost.set_process(false)
	if ghost.is_in_group("pontianak"):
		ghost.remove_from_group("pontianak")
	if ghost.is_in_group("pocong"):
		ghost.remove_from_group("pocong")
	for player_prop in ["audio_player", "_scare_player", "_thud_player"]:
		var ap: Variant = ghost.get(player_prop)
		if ap and is_instance_valid(ap) and ap is AudioStreamPlayer3D:
			(ap as AudioStreamPlayer3D).stop()


func _add_static_box(parent: Node3D, pos: Vector3, box_size: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = box_size
	col.shape = bs
	sb.add_child(col)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box_size
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	parent.add_child(sb)


func _process(delta: float) -> void:
	if _finished:
		return
	_phase_time += delta
	if _hit_cooldown > 0.0:
		_hit_cooldown = maxf(0.0, _hit_cooldown - delta)

	if _in_jumpscare:
		if _jumpscare_cam:
			_jumpscare_cam.position = Vector3(
				sin(_phase_time * 48.0) * 0.024,
				2.00 + cos(_phase_time * 41.0) * 0.020,
				lerpf(0.56, 0.34, minf(_phase_time / 0.30, 1.0))
			)
			_jumpscare_cam.rotation.z = sin(_phase_time * 32.0) * 0.09
		if _jumpscare_ghost:
			_jumpscare_ghost.rotation.y = PI + sin(_phase_time * 24.0) * 0.14
		if _fade_rect:
			if _phase_time >= JUMPSCARE_DURATION - 0.30:
				var u := clampf((_phase_time - (JUMPSCARE_DURATION - 0.30)) / 0.30, 0.0, 1.0)
				_fade_rect.color.a = u
		if _phase_time >= JUMPSCARE_DURATION:
			_enter_mindscape_phase()
		return

	if _in_mindscape:
		if _fade_rect and _fade_rect.color.a > 0.0:
			_fade_rect.color.a = maxf(0.0, _fade_rect.color.a - delta * 2.4)
		if _anchor_orb:
			_anchor_orb.position.y = _anchor_pos.y + sin(_phase_time * 3.0) * 0.15
			var s := 1.0 + sin(_phase_time * 4.5) * 0.12
			_anchor_orb.scale = Vector3(s, s, s)
		if _vignette_mat:
			var base_a := 0.0 if _hit_cooldown <= 0.0 else lerpf(0.0, 0.55, _hit_cooldown / 1.5)
			_vignette_mat.set_shader_parameter("base_color", Color(0.32, 0.0, 0.0, base_a))


func _physics_process(delta: float) -> void:
	if _finished or not _in_mindscape or not _avatar or _is_spectator_mode:
		return

	# Local single-player movement inside the Mindscape
	var input_dir := Input.get_vector("left", "right", "forward", "backward")
	if _owner_player and _owner_player.get("touch_move_vector") is Vector2:
		var tv: Vector2 = _owner_player.get("touch_move_vector")
		if tv.length() > 0.05:
			input_dir = tv
	var dir := (_avatar.transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	_avatar.velocity.x = dir.x * WALK_SPEED
	_avatar.velocity.z = dir.z * WALK_SPEED
	_avatar.velocity.y = 0.0
	_avatar.move_and_slide()

	# Check Reality Anchor escape
	if _avatar.position.distance_to(Vector3(_anchor_pos.x, _avatar.position.y, _anchor_pos.z)) <= 1.65:
		_finished = true
		escaped_mindscape.emit()
		return

	# Move Shadow Hallucinations toward avatar
	for i in range(_stalkers.size()):
		var st := _stalkers[i]
		if not is_instance_valid(st):
			continue
		var to_avatar := _avatar.position - st.position
		to_avatar.y = 0.0
		var dist := to_avatar.length()
		if dist > 0.05:
			var move_v := (to_avatar / dist) * STALKER_SPEED * delta
			st.position += move_v
			st.look_at(Vector3(_avatar.position.x, st.position.y, _avatar.position.z), Vector3.UP)
			st.rotate_y(PI)
		if dist <= 1.25 and _hit_cooldown <= 0.0:
			_hit_cooldown = 1.5
			if _jumpscare_sfx and _jumpscare_sfx.stream:
				_jumpscare_sfx.play()
			if i < _stalker_spawns.size():
				st.position = _stalker_spawns[i]
			hallucination_hit.emit(15.0)


func _enter_mindscape_phase() -> void:
	_in_jumpscare = false
	_in_mindscape = true
	if _jumpscare_root:
		_jumpscare_root.visible = false
	if _arena_root:
		_arena_root.visible = true
	if _avatar_cam:
		_avatar_cam.current = true
	if _world_env and _world_env.environment:
		var env := _world_env.environment
		env.background_color = Color(0.08, 0.01, 0.015)
		env.ambient_light_color = Color(0.58, 0.16, 0.14)
		env.ambient_light_energy = 0.72
		env.fog_enabled = true
		env.fog_light_color = Color(0.24, 0.02, 0.02)
		env.fog_density = 0.045
	if _vignette_mat:
		_vignette_mat.set_shader_parameter("base_color", Color(0.0, 0.0, 0.0, 0.0))
		_vignette_mat.set_shader_parameter("vignette_intensity", 0.92)
		_vignette_mat.set_shader_parameter("vignette_radius", 0.42)
