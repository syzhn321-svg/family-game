extends RefCounted

## Handles manual wardrobe hiding, 2-stage under-bed crawl hiding,
## first-person crawl hands, hide vignette overlay, and proximity heartbeat audio.

const HIDE_ENTER_DURATION: float = 0.72
const HIDE_EXIT_DURATION: float = 0.62
const AUDIO_BANK := preload("res://scripts/audio_bank.gd")

static var _cached_heartbeat_wav: AudioStreamWAV = null

var p: CharacterBody3D = null

var _hide_transition_t: float = 0.0
var _hide_start_pos: Vector3 = Vector3.ZERO
var _hide_target_pos: Vector3 = Vector3.ZERO
var _hide_exit_pos: Vector3 = Vector3.ZERO
var _hide_start_yaw: float = 0.0
var _hide_target_yaw: float = 0.0
var _hide_start_head_y: float = 0.0
var _hide_target_head_y: float = 0.0
var _pre_hide_pos: Vector3 = Vector3.ZERO

var _hide_vignette_layer: CanvasLayer = null
var _hide_vignette_rect: ColorRect = null
var _hide_vignette_mat: ShaderMaterial = null
var _hide_heartbeat_player: AudioStreamPlayer = null
var _hide_heartbeat_timer: float = 0.0


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	if _hide_vignette_layer and is_instance_valid(_hide_vignette_layer):
		_hide_vignette_layer.queue_free()
	_hide_vignette_layer = null
	_hide_vignette_rect = null
	_hide_vignette_mat = null
	if _hide_heartbeat_player and is_instance_valid(_hide_heartbeat_player):
		_hide_heartbeat_player.stop()
	_hide_heartbeat_player = null
	p = null


func enter_hiding_spot(spot: Node3D, hide_world_pos: Vector3, exit_world_pos: Vector3, face_yaw: float, peek_limit_deg: float = 40.0, spot_kind: int = 0) -> void:
	if p == null or spot == null or not is_instance_valid(spot):
		return
	_pre_hide_pos = exit_world_pos
	p.hiding_spot = spot
	p.is_hiding = false
	p.hide_mode = 3 if spot_kind == 1 else 1
	p._hide_state = p.HideState.ENTERING
	_hide_transition_t = 0.0
	p._hide_peek_limit_rad = deg_to_rad(peek_limit_deg)
	p._hide_pitch_min_rad = deg_to_rad(-14.0)
	p._hide_pitch_max_rad = deg_to_rad(22.0)

	var nek_y: float = p.nek.position.y if p.nek else 1.64
	_hide_target_head_y = -(nek_y - 0.20)

	_hide_start_pos = p.global_position
	_hide_target_pos = hide_world_pos
	_hide_exit_pos = exit_world_pos
	_hide_start_yaw = p.rotation.y
	_hide_target_yaw = face_yaw
	_hide_start_head_y = p.head.position.y if p.head else 0.0

	p.crouching = false
	p._was_crouching = false
	p.walking = false
	p.is_cranking = false
	p.crank_reach_blend = 0.0
	p.velocity = Vector3.ZERO
	if p.standing_collision_shape:
		p.standing_collision_shape.disabled = true
	if p.crouching_collision_shape:
		p.crouching_collision_shape.disabled = true
	if p.fp_rig and is_instance_valid(p.fp_rig):
		p.fp_rig.visible = p.is_multiplayer_authority()
	if p.fp_item_container and is_instance_valid(p.fp_item_container):
		p.fp_item_container.visible = false
	if p.is_multiplayer_authority():
		ensure_hide_vignette()
		_hide_heartbeat_timer = 0.25
		if p.mobile_controls and p.mobile_controls.has_method("_check_platform_visibility"):
			p.mobile_controls._check_platform_visibility()


func exit_hiding_spot(fallback_exit_pos: Vector3) -> void:
	if p == null or p._hide_state == p.HideState.NONE:
		return
	p.is_hiding = false
	if p.hide_mode == 2:
		p.hide_mode = 3
	p._hide_state = p.HideState.EXITING
	_hide_transition_t = 0.0
	_hide_start_pos = p.global_position
	_hide_start_head_y = p.head.position.y if p.head else _hide_target_head_y
	if _hide_exit_pos == Vector3.ZERO:
		_hide_exit_pos = _pre_hide_pos if _pre_hide_pos != Vector3.ZERO else fallback_exit_pos
	if p.nek:
		_hide_start_yaw = p.rotation.y + p.nek.rotation.y
		p.rotation.y = _hide_start_yaw
		p.nek.rotation.y = 0.0
	else:
		_hide_start_yaw = p.rotation.y
	_hide_target_yaw = _hide_start_yaw


func force_exit_hiding_immediate() -> void:
	if p == null:
		return
	var ward_spot: Node3D = p._inside_wardrobe_spot if (p._inside_wardrobe_spot != null and is_instance_valid(p._inside_wardrobe_spot)) else p.hiding_spot
	if p.hiding_spot != null and is_instance_valid(p.hiding_spot):
		if p.hiding_spot.has_method("request_clear_occupant"):
			p.hiding_spot.request_clear_occupant(p.get_multiplayer_authority())
		elif p.hiding_spot.has_method("clear_occupant"):
			p.hiding_spot.clear_occupant(p.get_multiplayer_authority())
	if p._hide_state != p.HideState.NONE:
		if _hide_exit_pos != Vector3.ZERO:
			p.global_position = _hide_exit_pos
		elif _pre_hide_pos != Vector3.ZERO:
			p.global_position = _pre_hide_pos
	elif ward_spot != null and is_instance_valid(ward_spot) and ward_spot.has_method("get_front_stand_world_pos"):
		p.global_position = ward_spot.get_front_stand_world_pos()
	p.hiding_spot = null
	p._inside_wardrobe_spot = null
	p.is_hiding = false
	p._pocong_was_manifested = false
	p._pocong_hide_immune = false
	p.hide_mode = 0
	p._hide_state = p.HideState.NONE
	_hide_transition_t = 0.0
	p._wardrobe_fov_blend = 0.0
	_hide_exit_pos = Vector3.ZERO
	_pre_hide_pos = Vector3.ZERO
	p.velocity = Vector3.ZERO
	if p.head:
		p.head.position.y = 0.0
		p.head.rotation.x = 0.0
	if p.eyes:
		p.eyes.rotation.z = 0.0
	if p.nek:
		p.nek.rotation.y = 0.0
	if p.camera_3d and is_instance_valid(p.camera_3d):
		p.camera_3d.fov = p._base_camera_fov
	if p.life_state == p.LifeState.ALIVE:
		if p.standing_collision_shape:
			p.standing_collision_shape.disabled = false
		if p.crouching_collision_shape:
			p.crouching_collision_shape.disabled = true
	if p.fp_item_container and is_instance_valid(p.fp_item_container):
		p.fp_item_container.visible = true
	if p.fp_rig and is_instance_valid(p.fp_rig) and not p.is_in_cutscene and p.life_state == p.LifeState.ALIVE:
		p.fp_rig.visible = p.is_multiplayer_authority()
		p._update_fp_item_model()
	set_hide_vignette_amount(0.0)
	p._restore_interact_prompt_layout()
	if p.is_multiplayer_authority() and p.mobile_controls and p.mobile_controls.has_method("_check_platform_visibility"):
		p.mobile_controls._check_platform_visibility()


func update_manual_wardrobe_state(delta: float) -> void:
	if p == null:
		return
	var found_spot: Node3D = null
	if p.is_inside_tree():
		for hs in p.get_tree().get_nodes_in_group("hiding_spots"):
			if is_instance_valid(hs) and hs.has_method("is_world_point_inside_wardrobe"):
				if bool(hs.is_world_point_inside_wardrobe(p.global_position)):
					found_spot = hs as Node3D
					break
	p._inside_wardrobe_spot = found_spot
	var closed_inside := (found_spot != null) and found_spot.has_method("is_wardrobe_closed") and bool(found_spot.is_wardrobe_closed())
	if p.is_multiplayer_authority():
		if closed_inside:
			p.is_hiding = true
			p.hide_mode = 1
			p.hiding_spot = found_spot
			p._wardrobe_fov_blend = move_toward(p._wardrobe_fov_blend, 1.0, delta * 3.5)
			if p.camera_3d and is_instance_valid(p.camera_3d):
				p.camera_3d.fov = lerpf(p._base_camera_fov, p._base_camera_fov - 4.0, p._wardrobe_fov_blend)
			update_hiding_immersion(delta)
		else:
			p.is_hiding = false
			p.hide_mode = 0
			p.hiding_spot = null
			if p._wardrobe_fov_blend > 0.0:
				p._wardrobe_fov_blend = move_toward(p._wardrobe_fov_blend, 0.0, delta * 4.5)
				if p.camera_3d and is_instance_valid(p.camera_3d) and not p._pocong_locked:
					p.camera_3d.fov = lerpf(p._base_camera_fov, p._base_camera_fov - 4.0, p._wardrobe_fov_blend)
				set_hide_vignette_amount(p._wardrobe_fov_blend)
	else:
		if found_spot == null and p.hide_mode == 1 and p.is_inside_tree():
			var best_d := 1.6
			for hs in p.get_tree().get_nodes_in_group("hiding_spots"):
				if is_instance_valid(hs) and hs is Node3D and hs.get("spot_kind") == 0:
					var d: float = p.global_position.distance_to((hs as Node3D).global_position)
					if d < best_d:
						best_d = d
						found_spot = hs as Node3D
		var spot_closed := (found_spot != null) and found_spot.has_method("is_wardrobe_closed") and bool(found_spot.is_wardrobe_closed())
		if p.hide_mode == 2:
			p.is_hiding = true
		elif p.hide_mode == 3:
			p.is_hiding = false
		elif found_spot != null:
			p.is_hiding = spot_closed
			p.hiding_spot = found_spot if spot_closed else null
		else:
			p.is_hiding = false
			p.hiding_spot = null


func update_bed_crawl_fp_hands(u: float, is_crawling: bool, is_entering: bool) -> void:
	if p == null or not p.is_multiplayer_authority() or not p.fp_rig or not is_instance_valid(p.fp_rig):
		return
	p.fp_rig.visible = true
	if p.fp_item_container and is_instance_valid(p.fp_item_container):
		p.fp_item_container.visible = false
	if not is_crawling:
		var brace_y := lerpf(-0.46, -0.30, u) if is_entering else lerpf(-0.30, -0.46, u)
		var brace_z := lerpf(-0.22, -0.40, u) if is_entering else lerpf(-0.40, -0.22, u)
		if p.fp_left_arm and is_instance_valid(p.fp_left_arm):
			p.fp_left_arm.visible = true
			p.fp_left_arm.position = Vector3(-0.24, brace_y, brace_z)
			p.fp_left_arm.rotation_degrees = Vector3(24.0, 12.0, -8.0)
		if p.fp_right_arm and is_instance_valid(p.fp_right_arm):
			p.fp_right_arm.visible = true
			p.fp_right_arm.position = Vector3(0.24, brace_y, brace_z)
			p.fp_right_arm.rotation_degrees = Vector3(24.0, -12.0, 8.0)
	else:
		var stroke := sin(u * TAU)
		var l_z := -0.34 - stroke * 0.12
		var r_z := -0.34 + stroke * 0.12
		var l_y := -0.28 + maxf(0.0, stroke) * 0.04
		var r_y := -0.28 + maxf(0.0, -stroke) * 0.04
		if p.fp_left_arm and is_instance_valid(p.fp_left_arm):
			p.fp_left_arm.visible = true
			p.fp_left_arm.position = Vector3(-0.23, l_y, l_z)
			p.fp_left_arm.rotation_degrees = Vector3(14.0 - stroke * 8.0, 10.0, -6.0)
		if p.fp_right_arm and is_instance_valid(p.fp_right_arm):
			p.fp_right_arm.visible = true
			p.fp_right_arm.position = Vector3(0.23, r_y, r_z)
			p.fp_right_arm.rotation_degrees = Vector3(14.0 + stroke * 8.0, -10.0, 6.0)


func process_hiding_state(delta: float) -> void:
	if p == null:
		return
	p.rotation.x = 0.0
	p.rotation.z = 0.0
	p.velocity = Vector3.ZERO
	p.noise_level = clampf(p.noise_impulse, 0.0, 1.0)
	if p.noise_impulse > 0.0:
		p.noise_impulse = move_toward(p.noise_impulse, 0.0, delta * 1.6)
	p._process_flashlight_power(delta)
	p._process_voice_chat(delta)
	p._maybe_sync_vitals(delta)
	p._update_flashlight_hud(delta)
	p._update_noise_hud(delta)

	var is_auth: bool = p.is_multiplayer_authority()
	var is_touch_ui: bool = p._is_mobile_profile()

	if p._hide_state == p.HideState.ENTERING:
		_hide_transition_t = minf(1.0, _hide_transition_t + delta / HIDE_ENTER_DURATION)
		var lean_pos := _hide_start_pos.lerp(_hide_target_pos, 0.15)
		if is_auth:
			if _hide_transition_t < 0.40:
				var u := clampf(_hide_transition_t / 0.40, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				p.global_position = _hide_start_pos.lerp(lean_pos, s)
				p.rotation.y = lerp_angle(_hide_start_yaw, _hide_target_yaw, s * 0.45)
				if p.head:
					p.head.position.y = lerpf(_hide_start_head_y, _hide_target_head_y + 0.04, s)
					p.head.rotation.x = lerpf(0.0, deg_to_rad(-12.0), s)
				if p.eyes:
					p.eyes.rotation.z = sin(u * PI) * deg_to_rad(-3.5)
				set_hide_vignette_amount(s * 0.35)
				update_bed_crawl_fp_hands(u, false, true)
			else:
				var u := clampf((_hide_transition_t - 0.40) / 0.60, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				p.global_position = lean_pos.lerp(_hide_target_pos, s)
				p.rotation.y = lerp_angle(lerp_angle(_hide_start_yaw, _hide_target_yaw, 0.45), _hide_target_yaw, s)
				if p.nek:
					p.nek.rotation.y = lerp_angle(p.nek.rotation.y, 0.0, s)
				if p.head:
					p.head.position.y = lerpf(_hide_target_head_y + 0.04, _hide_target_head_y, s) + sin(u * TAU) * 0.022
					p.head.rotation.x = lerpf(deg_to_rad(-12.0), 0.0, s)
				if p.eyes:
					p.eyes.rotation.z = sin(u * TAU) * deg_to_rad(5.0)
				if p.camera_3d and is_instance_valid(p.camera_3d):
					p.camera_3d.fov = lerpf(p._base_camera_fov, p._base_camera_fov - 6.0, s)
				set_hide_vignette_amount(lerpf(0.35, 1.0, s))
				update_bed_crawl_fp_hands(u, true, true)
		if _hide_transition_t >= 1.0:
			p._hide_state = p.HideState.HIDING
			p.is_hiding = true
			p.hide_mode = 2
			if is_auth:
				p.global_position = _hide_target_pos
				p.rotation.y = _hide_target_yaw
				if p.head:
					p.head.position.y = _hide_target_head_y
					p.head.rotation.x = 0.0
				if p.eyes:
					p.eyes.rotation.z = 0.0
				if p.camera_3d and is_instance_valid(p.camera_3d):
					p.camera_3d.fov = p._base_camera_fov - 6.0
				if p.fp_rig and is_instance_valid(p.fp_rig):
					p.fp_rig.visible = false
				set_hide_vignette_amount(1.0)

	elif p._hide_state == p.HideState.HIDING:
		if is_auth:
			p.global_position = _hide_target_pos
			if p.head:
				p.head.position.y = _hide_target_head_y
			update_hiding_immersion(delta)

	elif p._hide_state == p.HideState.EXITING:
		_hide_transition_t = minf(1.0, _hide_transition_t + delta / HIDE_EXIT_DURATION)
		var out_edge := _hide_start_pos.lerp(_hide_exit_pos, 0.86)
		if is_auth:
			if _hide_transition_t < 0.58:
				var u := clampf(_hide_transition_t / 0.58, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				p.global_position = _hide_start_pos.lerp(out_edge, s)
				if p.head:
					p.head.position.y = _hide_start_head_y + sin(u * TAU) * 0.020
				if p.eyes:
					p.eyes.rotation.z = -sin(u * TAU) * deg_to_rad(4.5)
				set_hide_vignette_amount(lerpf(1.0, 0.35, s))
				update_bed_crawl_fp_hands(u, true, false)
			else:
				var u := clampf((_hide_transition_t - 0.58) / 0.42, 0.0, 1.0)
				var s := u * u * (3.0 - 2.0 * u)
				p.global_position = out_edge.lerp(_hide_exit_pos, s)
				if p.head:
					p.head.position.y = lerpf(_hide_start_head_y, 0.0, s)
				if p.eyes:
					p.eyes.rotation.z = lerpf(p.eyes.rotation.z, 0.0, s)
				if p.camera_3d and is_instance_valid(p.camera_3d):
					p.camera_3d.fov = lerpf(p._base_camera_fov - 6.0, p._base_camera_fov, s)
				set_hide_vignette_amount(lerpf(0.35, 0.0, s))
				update_bed_crawl_fp_hands(u, false, false)
		if _hide_transition_t >= 1.0:
			if is_auth:
				p.global_position = _hide_exit_pos
				if p.head:
					p.head.position.y = 0.0
				if p.eyes:
					p.eyes.rotation.z = 0.0
				if p.camera_3d and is_instance_valid(p.camera_3d):
					p.camera_3d.fov = p._base_camera_fov
				set_hide_vignette_amount(0.0)
				p._restore_interact_prompt_layout()
			p.hiding_spot = null
			p.is_hiding = false
			p.hide_mode = 0
			p._hide_state = p.HideState.NONE
			_hide_transition_t = 0.0
			_hide_exit_pos = Vector3.ZERO
			_pre_hide_pos = Vector3.ZERO
			if p.standing_collision_shape:
				p.standing_collision_shape.disabled = false
			if p.crouching_collision_shape:
				p.crouching_collision_shape.disabled = true
			if p.fp_item_container and is_instance_valid(p.fp_item_container):
				p.fp_item_container.visible = true
			if p.fp_rig and is_instance_valid(p.fp_rig) and not p.is_in_cutscene and p.life_state == p.LifeState.ALIVE:
				p.fp_rig.visible = is_auth
				p._update_fp_item_model()
			if is_auth and p.mobile_controls and p.mobile_controls.has_method("_check_platform_visibility"):
				p.mobile_controls._check_platform_visibility()

	p._publish_sync_transforms()

	if is_auth:
		var show_exit: bool = (p._hide_state == p.HideState.HIDING)
		var exit_txt := "Crawl Out"
		if is_touch_ui and p.mobile_controls:
			p.mobile_controls.set_drop_visible(false)
			if p.mobile_controls.has_method("set_use_item_visible"):
				p.mobile_controls.set_use_item_visible(false, "USE")
			p.mobile_controls.set_interact_visible(show_exit, exit_txt)
		if p.crosshair_ring:
			p.crosshair_ring.visible = false
		if p.crosshair_dot:
			p.crosshair_dot.visible = false
		p.set_action_progress(false, 0.0)
		if p.interact_prompt_label:
			if show_exit:
				p.interact_prompt_label.anchor_left = 0.14 if is_touch_ui else 0.20
				p.interact_prompt_label.anchor_right = 0.86 if is_touch_ui else 0.80
				p.interact_prompt_label.anchor_top = 0.78 if is_touch_ui else 0.80
				p.interact_prompt_label.anchor_bottom = 0.88 if is_touch_ui else 0.88
				p.interact_prompt_label.add_theme_font_size_override("font_size", 25 if is_touch_ui else 14)
				p.interact_prompt_label.add_theme_constant_override("outline_size", 5 if is_touch_ui else 4)
				p.interact_prompt_label.text = exit_txt if is_touch_ui else ("[E] " + exit_txt)
				p.interact_prompt_label.visible = true
			else:
				p.interact_prompt_label.visible = false


func update_hiding_immersion(delta: float) -> void:
	if p == null:
		return
	var nearest_dist := INF
	for node in p.get_tree().get_nodes_in_group("pontianak"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node.get("is_active") == false:
			continue
		nearest_dist = minf(nearest_dist, p.global_position.distance_to((node as Node3D).global_position))

	var danger := clampf(1.0 - (nearest_dist / 14.0), 0.0, 1.0)
	var pulse := 0.0
	if danger > 0.05:
		_hide_heartbeat_timer -= delta
		var interval := lerpf(1.05, 0.42, danger)
		if _hide_heartbeat_timer <= 0.0:
			_hide_heartbeat_timer = interval
			play_hide_heartbeat(danger)
		pulse = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.001 * lerpf(4.0, 11.0, danger))
	else:
		_hide_heartbeat_timer = minf(_hide_heartbeat_timer, 0.25)

	set_hide_vignette_amount(1.0 + danger * 0.35 * pulse)


func ensure_hide_vignette() -> void:
	if p == null:
		return
	if _hide_vignette_layer and is_instance_valid(_hide_vignette_layer):
		return
	var shader_code := """shader_type canvas_item;
uniform float strength : hint_range(0.0, 1.5) = 0.0;

void fragment() {
	vec2 p = UV - vec2(0.5);
	float ellip = length(vec2(p.x * 1.18, p.y * 1.08));
	float mask = smoothstep(0.24, 0.72, ellip);
	float alpha = clamp(mask * 0.86 * strength, 0.0, 0.92);
	COLOR = vec4(0.01, 0.01, 0.015, alpha);
}
"""
	var sh := Shader.new()
	sh.code = shader_code
	_hide_vignette_mat = ShaderMaterial.new()
	_hide_vignette_mat.shader = sh

	_hide_vignette_layer = CanvasLayer.new()
	_hide_vignette_layer.name = "HideVignetteOverlay"
	_hide_vignette_layer.layer = 16

	_hide_vignette_rect = ColorRect.new()
	_hide_vignette_rect.name = "HideVignette"
	_hide_vignette_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hide_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hide_vignette_rect.material = _hide_vignette_mat
	_hide_vignette_rect.visible = false
	_hide_vignette_layer.add_child(_hide_vignette_rect)
	p.add_child(_hide_vignette_layer)


func set_hide_vignette_amount(amount: float) -> void:
	if amount <= 0.01:
		if _hide_vignette_rect and is_instance_valid(_hide_vignette_rect):
			_hide_vignette_rect.visible = false
		return
	ensure_hide_vignette()
	if _hide_vignette_rect and is_instance_valid(_hide_vignette_rect):
		_hide_vignette_rect.visible = true
	if _hide_vignette_mat:
		_hide_vignette_mat.set_shader_parameter("strength", clampf(amount, 0.0, 1.4))


func play_hide_heartbeat(danger: float) -> void:
	if p == null:
		return
	if not _hide_heartbeat_player or not is_instance_valid(_hide_heartbeat_player):
		_hide_heartbeat_player = AudioStreamPlayer.new()
		_hide_heartbeat_player.name = "HideHeartbeatAudio"
		_hide_heartbeat_player.bus = AUDIO_BANK.resolve_bus(&"SFX")
		_hide_heartbeat_player.stream = get_or_build_heartbeat_wav()
		p.add_child(_hide_heartbeat_player)
	_hide_heartbeat_player.volume_db = lerpf(-16.0, -3.5, danger)
	_hide_heartbeat_player.pitch_scale = lerpf(0.92, 1.16, danger)
	_hide_heartbeat_player.play()


static func get_or_build_heartbeat_wav() -> AudioStreamWAV:
	if _cached_heartbeat_wav != null:
		return _cached_heartbeat_wav
	var rate := 16000
	var dur := 0.34
	var total := int(float(rate) * dur)
	var data := PackedByteArray()
	data.resize(total * 2)
	for i: int in range(total):
		var t := float(i) / float(rate)
		var lub := sin(TAU * 48.0 * t) * exp(-t * 28.0) * 0.72
		var dt2 := maxf(0.0, t - 0.14)
		var dub := (sin(TAU * 42.0 * dt2) * exp(-dt2 * 30.0) * 0.52) if t >= 0.14 else 0.0
		var s := clampf(lub + dub, -0.92, 0.92)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	_cached_heartbeat_wav = wav
	return wav
