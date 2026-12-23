extends RefCounted

## Handles Pocong gaze-lock & stare reporting, sanity blood overlay,
## dread audio, paranoid scream audio, and local Mindscape arena lifecycle.

const MINDSCAPE_REALM_SCRIPT := preload("res://scripts/mindscape_realm.gd")
const AUDIO_BANK := preload("res://scripts/audio_bank.gd")
const FLASHLIGHT_PROFILES := preload("res://scripts/flashlight_profiles.gd")

static var _cached_scream_wav: AudioStreamWAV = null
static var _cached_pocong_dread_wav: AudioStreamWAV = null

var p: CharacterBody3D = null

var _scream_player_3d: AudioStreamPlayer3D = null
var _pocong_locked_node: Node3D = null
var _pocong_report_accum: float = 0.0

var _sanity_overlay_layer: CanvasLayer = null
var _sanity_overlay_rect: ColorRect = null
var _sanity_overlay_mat: ShaderMaterial = null
var _sanity_dread_player: AudioStreamPlayer = null

var _ward_overlay_layer: CanvasLayer = null
var _ward_overlay_rect: ColorRect = null
var _ward_overlay_mat: ShaderMaterial = null
var _ward_label: Label = null
var _ward_visual_alpha: float = 0.0


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	if p != null and p._mindscape and is_instance_valid(p._mindscape):
		p._mindscape.queue_free()
	if p != null:
		p._mindscape = null
	if _sanity_dread_player and is_instance_valid(_sanity_dread_player):
		_sanity_dread_player.stop()
	_sanity_dread_player = null
	if _scream_player_3d and is_instance_valid(_scream_player_3d):
		_scream_player_3d.stop()
	_scream_player_3d = null
	if _ward_overlay_layer and is_instance_valid(_ward_overlay_layer):
		_ward_overlay_layer.queue_free()
	_ward_overlay_layer = null
	_ward_overlay_rect = null
	_ward_overlay_mat = null
	_ward_label = null
	_sanity_overlay_layer = null
	_sanity_overlay_rect = null
	_sanity_overlay_mat = null
	_pocong_locked_node = null
	p = null


func free_scream_player() -> void:
	if _scream_player_3d and is_instance_valid(_scream_player_3d):
		_scream_player_3d.queue_free()
	_scream_player_3d = null


func ensure_scream_player() -> void:
	if p == null or (_scream_player_3d and is_instance_valid(_scream_player_3d)):
		return
	_scream_player_3d = AudioStreamPlayer3D.new()
	_scream_player_3d.name = "ParanoidScreamPlayer3D"
	_scream_player_3d.bus = AUDIO_BANK.resolve_bus(&"SFX")
	_scream_player_3d.position = Vector3(0.0, 1.4, 0.0)
	_scream_player_3d.max_distance = 18.0
	_scream_player_3d.unit_size = 3.5
	_scream_player_3d.volume_db = -7.0
	_scream_player_3d.stream = get_or_build_scream_wav()
	p.add_child(_scream_player_3d)


func set_screaming_active(active: bool) -> void:
	if active:
		ensure_scream_player()
		if _scream_player_3d and is_instance_valid(_scream_player_3d) and not _scream_player_3d.playing:
			_scream_player_3d.play()
	else:
		if _scream_player_3d and is_instance_valid(_scream_player_3d) and _scream_player_3d.playing:
			_scream_player_3d.stop()


static func get_or_build_scream_wav() -> AudioStreamWAV:
	if _cached_scream_wav != null:
		return _cached_scream_wav
	var sample_rate := 16000
	var duration := 2.4
	var total_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total_samples * 2)

	var phase1 := 0.0
	var phase2 := 0.0
	var phase3 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 44091

	for i in range(total_samples):
		var t := float(i) / float(sample_rate)
		# Two panicked scream/gasp swells per 2.4s loop
		var cycle := fmod(t, 1.2) / 1.2
		var env := sin(cycle * PI)
		env = pow(maxf(env, 0.0), 1.35)
		var tremor := 1.0 + 0.12 * sin(t * 26.0 * TAU)
		var freq := (390.0 - 95.0 * cycle + 28.0 * sin(t * 17.0 * TAU)) * tremor

		phase1 += freq / float(sample_rate)
		phase2 += (freq * 2.02) / float(sample_rate)
		phase3 += (freq * 3.05) / float(sample_rate)

		var vocal := sin(phase1 * TAU) * 0.55 + sin(phase2 * TAU) * 0.28 + sin(phase3 * TAU) * 0.14
		var breath_noise := rng.randf_range(-0.35, 0.35)
		var sample_f := clampf((vocal * 0.68 + breath_noise * 0.32) * env * 0.52, -0.95, 0.95)
		var s16 := int(sample_f * 32767.0)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total_samples
	wav.data = data
	_cached_scream_wav = wav
	return wav


func start_mindscape(enemy_type: String = "pontianak") -> void:
	if p == null:
		return
	cleanup_mindscape(false)
	var parent_scene: Node = p.get_tree().current_scene
	if not parent_scene:
		return
	var realm: Node3D = MINDSCAPE_REALM_SCRIPT.new()
	realm.name = "LocalMindscape_%d" % p.get_multiplayer_authority()
	parent_scene.add_child(realm)
	realm.escaped_mindscape.connect(p._on_mindscape_escaped)
	realm.hallucination_hit.connect(p._on_mindscape_hit)
	realm.setup(p, enemy_type)
	p._mindscape = realm


func cleanup_mindscape(restore_player_cam: bool) -> void:
	if p == null:
		return
	if p._mindscape and is_instance_valid(p._mindscape):
		p._mindscape.queue_free()
	p._mindscape = null
	if restore_player_cam and p.camera_3d and is_instance_valid(p.camera_3d) and p.is_multiplayer_authority():
		p.camera_3d.current = true


func on_mindscape_escaped() -> void:
	if p != null and p.life_state == p.LifeState.DOWNED and p.is_multiplayer_authority():
		p.request_revive()


func on_mindscape_hit(penalty_seconds: float) -> void:
	if p == null or p.life_state != p.LifeState.DOWNED or not p.is_multiplayer_authority():
		return
	p._downed_bleedout = maxf(0.0, p._downed_bleedout - penalty_seconds)
	p._update_life_overlay()
	if p._downed_bleedout <= 0.0:
		p._enter_dead_state()


func update_pocong_gaze_lock(delta: float) -> void:
	if p == null or not p.is_multiplayer_authority():
		return

	var any_manifested := false
	for p_node in p.get_tree().get_nodes_in_group("pocong"):
		if not (p_node is Node3D) or not is_instance_valid(p_node):
			continue
		var p_m := bool(p_node.call("is_currently_manifested")) if p_node.has_method("is_currently_manifested") else (bool(p_node.get("is_active")) and bool(p_node.get("is_manifested")) and not bool(p_node.get("cutscene_controlled")))
		if p_m:
			any_manifested = true
			break
	if not p.is_hiding:
		p._pocong_hide_immune = false
		p._pocong_was_manifested = any_manifested
	else:
		if not p._pocong_was_manifested:
			p._pocong_hide_immune = true
		elif not any_manifested:
			p._pocong_was_manifested = false
			p._pocong_hide_immune = true

	if p.is_in_cutscene or p.wake_state != p.WakeState.AWAKE or p.life_state != p.LifeState.ALIVE or p._revive_grace_timer > 0.0 or p._pocong_hide_immune:
		clear_pocong_lock()
		p._pocong_stare_intensity = move_toward(p._pocong_stare_intensity, 0.0, delta * 4.0)
		if p.camera_3d and is_instance_valid(p.camera_3d) and not p.is_under_bed_hiding() and p._wardrobe_fov_blend <= 0.01:
			if p.is_in_cutscene or p.life_state != p.LifeState.ALIVE:
				p.camera_3d.fov = p._base_camera_fov
			elif absf(p.camera_3d.fov - p._base_camera_fov) >= 0.05:
				p.camera_3d.fov = lerpf(p.camera_3d.fov, p._base_camera_fov, clampf(delta * p.POCONG_ZOOM_OUT_SPEED, 0.0, 1.0))
			else:
				p.camera_3d.fov = p._base_camera_fov
		update_sanity_overlay(delta)
		return

	if not p.camera_3d or not is_instance_valid(p.camera_3d):
		clear_pocong_lock()
		update_sanity_overlay(delta)
		return

	var cam_pos: Vector3 = p.camera_3d.global_position
	var cam_fwd: Vector3 = -p.camera_3d.global_transform.basis.z.normalized()
	var my_pid: int = p.name.to_int()
	if my_pid <= 0:
		my_pid = p.get_multiplayer_authority()
	if my_pid <= 0:
		my_pid = 1

	var locked_poc: Node3D = null
	var locked_face_pos := Vector3.ZERO
	var locked_dist: float = 0.0
	var best_dot := -2.0

	var is_mob: bool = p._is_mobile_profile()
	p._pocong_resist_timer = maxf(0.0, p._pocong_resist_timer - delta)
	var exit_dot: float = p.POCONG_EXIT_DOT_MOBILE if is_mob else p.POCONG_EXIT_DOT

	for node in p.get_tree().get_nodes_in_group("pocong"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var poc := node as Node3D
		var manifested := bool(poc.call("is_currently_manifested")) if poc.has_method("is_currently_manifested") else (bool(poc.get("is_active")) and bool(poc.get("is_manifested")) and not bool(poc.get("cutscene_controlled")))
		if not manifested:
			continue

		var face_pos: Vector3 = poc.call("get_face_world_position") if poc.has_method("get_face_world_position") else (poc.global_position + Vector3(0.0, 1.48, 0.0))
		var to_face := face_pos - cam_pos
		var dist := to_face.length()
		if dist > p.POCONG_LOCK_MAX_DIST or dist < 0.05:
			continue

		var dot_val := cam_fwd.dot(to_face / dist)
		var threshold: float = exit_dot if (p._pocong_locked and _pocong_locked_node == poc) else p.POCONG_ENTER_DOT
		if dot_val >= threshold and has_pocong_los(cam_pos, face_pos, poc):
			if dot_val > best_dot:
				best_dot = dot_val
				locked_poc = poc
				locked_face_pos = face_pos
				locked_dist = dist

	if locked_poc:
		var switched: bool = p._pocong_locked and _pocong_locked_node != locked_poc
		if switched and is_instance_valid(_pocong_locked_node) and _pocong_locked_node.has_method("report_player_staring"):
			send_pocong_stare_report(_pocong_locked_node, my_pid, false)

		if not p._pocong_locked or switched:
			p._pocong_locked = true
			_pocong_locked_node = locked_poc
			_pocong_report_accum = 0.0
			send_pocong_stare_report(locked_poc, my_pid, true)
		else:
			_pocong_report_accum += delta
			if _pocong_report_accum >= 0.40:
				_pocong_report_accum = 0.0
				send_pocong_stare_report(locked_poc, my_pid, true)

		# Camera magnet pull toward the Pocong's face (noticeable lock, lightened on mobile & while turning away)
		if p.free_looking and p.nek:
			p.free_looking = false
			p.nek.rotation.y = lerp_angle(p.nek.rotation.y, 0.0, clampf(delta * 16.0, 0.0, 1.0))

		var ward_tier: int = p.get_lantern_ward_tier() if p.has_method("get_lantern_ward_tier") else (2 if p.is_in_lantern_sanity_ward() else 0)
		var uv_active: bool = p.is_flashlight_slot_active() and p.flashlight_is_on and p.flashlight_mode == "uv" and p.flashlight_energy > 0.05
		var pull_mult: float = float(FLASHLIGHT_PROFILES.get_profile("uv").get("pocong_pull_mult", 0.60)) if uv_active else 1.0
		var drain_mult: float = 1.0
		if ward_tier == 2:
			drain_mult *= float(FLASHLIGHT_PROFILES.get_profile("lantern").get("ward_drain_mult", 0.45))
		elif ward_tier == 1:
			drain_mult *= float(FLASHLIGHT_PROFILES.get_profile("lantern").get("held_ward_drain_mult", 0.75))
		if uv_active:
			drain_mult *= float(FLASHLIGHT_PROFILES.get_profile("uv").get("pocong_drain_mult", 0.75))

		var resist_scale: float = (0.14 if is_mob else 0.18) if p._pocong_resist_timer > 0.0 else 1.0
		var yaw_gain: float = (4.6 if is_mob else 7.5) * pull_mult
		var pitch_gain: float = (4.0 if is_mob else 6.8) * pull_mult
		var max_yaw_deg: float = (115.0 if is_mob else 180.0) * pull_mult
		var max_pitch_deg: float = (95.0 if is_mob else 150.0) * pull_mult

		var horiz := Vector3(locked_face_pos.x - p.global_position.x, 0.0, locked_face_pos.z - p.global_position.z)
		if horiz.length_squared() > 0.002:
			var target_yaw := atan2(-horiz.x, -horiz.z)
			var yaw_diff: float = wrapf(target_yaw - p.rotation.y, -PI, PI)
			var max_yaw_step := deg_to_rad(max_yaw_deg) * resist_scale * delta
			p.rotation.y += clampf(yaw_diff * clampf(delta * yaw_gain * resist_scale, 0.0, 1.0), -max_yaw_step, max_yaw_step)

		if p.head:
			var head_to_face: Vector3 = locked_face_pos - p.head.global_position
			var horiz_len := maxf(Vector2(head_to_face.x, head_to_face.z).length(), 0.001)
			var target_pitch := clampf(atan2(head_to_face.y, horiz_len), deg_to_rad(-80.0), deg_to_rad(80.0))
			var pitch_diff: float = target_pitch - p.head.rotation.x
			var max_pitch_step := deg_to_rad(max_pitch_deg) * resist_scale * delta
			p.head.rotation.x = clampf(p.head.rotation.x + clampf(pitch_diff * clampf(delta * pitch_gain * resist_scale, 0.0, 1.0), -max_pitch_step, max_pitch_step), deg_to_rad(-89.0), deg_to_rad(89.0))

		p._pocong_stare_intensity = move_toward(p._pocong_stare_intensity, 1.0, delta * 6.0)
		var dist_t: float = clampf((locked_dist - 7.0) / 11.0, 0.0, 1.0)
		var target_fov: float = minf(p._base_camera_fov, lerpf(p.POCONG_ZOOM_FOV_NEAR, p.POCONG_ZOOM_FOV_FAR, dist_t))
		p.camera_3d.fov = lerpf(p.camera_3d.fov, target_fov, clampf(delta * p.POCONG_ZOOM_IN_SPEED, 0.0, 1.0))
		if p.eyes:
			p.eyes.rotation.z = sin(p._sanity_anim_t * 34.0) * 0.032 * p._pocong_stare_intensity

		set_dread_audio_active(true)
		p.sanity = maxf(0.0, p.sanity - p.POCONG_SANITY_DRAIN_RATE * drain_mult * delta)
		update_sanity_overlay(delta)

		if p.sanity <= 0.0:
			clear_pocong_lock()
			p._pocong_stare_intensity = 0.0
			p.receive_caught_by_pocong()
	else:
		if p._pocong_locked:
			clear_pocong_lock()
		if absf(p.camera_3d.fov - p._base_camera_fov) >= 0.05:
			p.camera_3d.fov = lerpf(p.camera_3d.fov, p._base_camera_fov, clampf(delta * p.POCONG_ZOOM_OUT_SPEED, 0.0, 1.0))
		else:
			p.camera_3d.fov = p._base_camera_fov
		if p.eyes and absf(p.eyes.rotation.z) > 0.0005:
			p.eyes.rotation.z = lerpf(p.eyes.rotation.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		var ward_tier_calm: int = p.get_lantern_ward_tier() if p.has_method("get_lantern_ward_tier") else (2 if p.is_in_lantern_sanity_ward() else 0)
		var calm_rate: float = 6.3 if ward_tier_calm == 2 else (4.5 if ward_tier_calm == 1 else 3.5)
		p._pocong_stare_intensity = move_toward(p._pocong_stare_intensity, 0.0, delta * calm_rate)
		set_dread_audio_active(false)
		if ward_tier_calm > 0 and p.sanity < p.MAX_SANITY:
			var l_prof: Dictionary = FLASHLIGHT_PROFILES.get_profile("lantern")
			var regen: float = float(l_prof.get("ward_regen_rate", 3.5)) if ward_tier_calm == 2 else float(l_prof.get("held_ward_regen_rate", 1.5))
			p.sanity = minf(p.MAX_SANITY, p.sanity + regen * delta)
		update_sanity_overlay(delta)


func clear_pocong_lock() -> void:
	if p == null:
		return
	if p._pocong_locked and _pocong_locked_node and is_instance_valid(_pocong_locked_node):
		var my_pid: int = p.name.to_int()
		if my_pid <= 0:
			my_pid = p.get_multiplayer_authority()
		if my_pid <= 0:
			my_pid = 1
		send_pocong_stare_report(_pocong_locked_node, my_pid, false)
	p._pocong_locked = false
	_pocong_locked_node = null
	_pocong_report_accum = 0.0
	p._pocong_resist_timer = 0.0
	set_dread_audio_active(false)


func send_pocong_stare_report(poc: Node3D, my_pid: int, staring: bool) -> void:
	if p == null or not poc or not is_instance_valid(poc) or not poc.has_method("report_player_staring"):
		return
	if p.multiplayer.multiplayer_peer != null and not (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and not p.is_multiplayer_authority():
		return
	if p.multiplayer.multiplayer_peer != null and not (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and not p.multiplayer.is_server():
		poc.report_player_staring.rpc_id(1, my_pid, staring)
	else:
		poc.report_player_staring(my_pid, staring)


func has_pocong_los(from_pos: Vector3, to_pos: Vector3, poc: Node3D) -> bool:
	if p == null:
		return false
	var space := p.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, 1)
	query.exclude = [p, poc]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var hit_pos: Vector3 = hit.get("position", from_pos)
	return hit_pos.distance_to(to_pos) < 0.45


func ensure_sanity_overlay() -> void:
	if p == null or (_sanity_overlay_layer and is_instance_valid(_sanity_overlay_layer)):
		return
	var shader_code := """shader_type canvas_item;
uniform float sanity_loss : hint_range(0.0, 1.0) = 0.0;
uniform float stare_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_time = 0.0;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453123);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	vec2 ellip = vec2(centered.x * 1.15, centered.y * 1.05);
	float dist = length(ellip);
	vec2 rdir = normalize(centered + vec2(0.0001));

	float n1 = vnoise(UV * 7.5 + vec2(0.0, pulse_time * 0.07));
	float n2 = vnoise(UV * 19.0 - vec2(pulse_time * 0.05, 0.0));
	float vein_n = vnoise(rdir * 4.2 + vec2(dist * 7.5 - pulse_time * 0.14, n1 * 1.6));
	float splatter = n1 * 0.48 + n2 * 0.28 + vein_n * 0.34;

	float hb = 0.5 + 0.5 * sin(pulse_time * mix(4.2, 11.5, max(sanity_loss, stare_intensity)));
	float creep = clamp(sanity_loss * 0.88 + stare_intensity * 0.32, 0.0, 1.0);
	float inner_clear = mix(0.66, 0.24, pow(creep, 0.85));
	float edge_mask = smoothstep(inner_clear - 0.22, inner_clear + 0.26, dist + (splatter - 0.48) * 0.22);

	float drop_mask = smoothstep(0.62 - sanity_loss * 0.24, 0.90, splatter + (dist - 0.36) * 0.85);
	float alpha = clamp((edge_mask * 0.72 + drop_mask * 0.40 * creep) * (0.72 + 0.28 * hb) * smoothstep(0.01, 0.14, creep), 0.0, 0.88);

	vec3 fresh_blood = vec3(0.56, 0.02, 0.02);
	vec3 dark_clot = vec3(0.16, 0.01, 0.015);
	vec3 col = mix(dark_clot, fresh_blood, clamp(hb * 0.45 + stare_intensity * 0.55, 0.0, 1.0));
	COLOR = vec4(col, alpha);
}
"""
	var sh := Shader.new()
	sh.code = shader_code
	_sanity_overlay_mat = ShaderMaterial.new()
	_sanity_overlay_mat.shader = sh

	_sanity_overlay_layer = CanvasLayer.new()
	_sanity_overlay_layer.name = "SanityBloodOverlay"
	_sanity_overlay_layer.layer = 18

	_sanity_overlay_rect = ColorRect.new()
	_sanity_overlay_rect.name = "BloodVignette"
	_sanity_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sanity_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sanity_overlay_rect.material = _sanity_overlay_mat
	_sanity_overlay_rect.visible = false
	_sanity_overlay_layer.add_child(_sanity_overlay_rect)
	p.add_child(_sanity_overlay_layer)


func ensure_sanity_ward_overlay() -> void:
	if p == null or (_ward_overlay_layer and is_instance_valid(_ward_overlay_layer)):
		return
	var shader_code := """shader_type canvas_item;
uniform float ward_strength : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_time = 0.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	vec2 ellip = vec2(centered.x * 1.12, centered.y * 1.02);
	float dist = length(ellip);
	float breathe = 0.85 + 0.15 * sin(pulse_time * 2.2);
	float rim = smoothstep(0.46, 0.78, dist);
	float alpha = rim * ward_strength * 0.16 * breathe;
	COLOR = vec4(1.0, 0.72, 0.34, alpha);
}
"""
	var sh := Shader.new()
	sh.code = shader_code
	_ward_overlay_mat = ShaderMaterial.new()
	_ward_overlay_mat.shader = sh

	_ward_overlay_layer = CanvasLayer.new()
	_ward_overlay_layer.name = "SanityWardOverlay"
	_ward_overlay_layer.layer = 17

	_ward_overlay_rect = ColorRect.new()
	_ward_overlay_rect.name = "SanityWardVignette"
	_ward_overlay_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ward_overlay_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ward_overlay_rect.material = _ward_overlay_mat
	_ward_overlay_rect.visible = false
	_ward_overlay_layer.add_child(_ward_overlay_rect)

	_ward_label = Label.new()
	_ward_label.name = "SanityWardLabel"
	_ward_label.text = "SANITY WARD"
	_ward_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ward_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_ward_label.offset_left = -120.0
	_ward_label.offset_right = 120.0
	_ward_label.offset_top = 22.0
	_ward_label.offset_bottom = 50.0
	_ward_label.add_theme_font_size_override("font_size", 18 if p._is_mobile_profile() else 13)
	_ward_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58, 0.92))
	_ward_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.88))
	_ward_label.add_theme_constant_override("outline_size", 4)
	_ward_label.visible = false
	_ward_overlay_layer.add_child(_ward_label)

	p.add_child(_ward_overlay_layer)


func update_sanity_ward_visual(delta: float) -> void:
	if p == null or not p.is_multiplayer_authority():
		return
	var ward_tier := 0
	if p.life_state == p.LifeState.ALIVE and not p.is_in_cutscene:
		ward_tier = p.get_lantern_ward_tier() if p.has_method("get_lantern_ward_tier") else (2 if p.is_in_lantern_sanity_ward() else 0)
	var target_a: float = 1.0 if ward_tier == 2 else (0.48 if ward_tier == 1 else 0.0)
	_ward_visual_alpha = move_toward(_ward_visual_alpha, target_a, delta * (3.2 if ward_tier > 0 else 2.2))
	if _ward_visual_alpha <= 0.005:
		if _ward_overlay_rect and is_instance_valid(_ward_overlay_rect):
			_ward_overlay_rect.visible = false
		if _ward_label and is_instance_valid(_ward_label):
			_ward_label.visible = false
		return
	ensure_sanity_ward_overlay()
	if _ward_overlay_rect and is_instance_valid(_ward_overlay_rect):
		_ward_overlay_rect.visible = true
	if _ward_overlay_mat:
		_ward_overlay_mat.set_shader_parameter("ward_strength", _ward_visual_alpha)
		_ward_overlay_mat.set_shader_parameter("pulse_time", p._sanity_anim_t)
	if _ward_label and is_instance_valid(_ward_label):
		_ward_label.text = "SANITY WARD" if ward_tier == 2 else "LANTERN AURA"
		_ward_label.visible = true
		_ward_label.modulate.a = _ward_visual_alpha


func update_sanity_overlay(delta: float) -> void:
	if p == null or not p.is_multiplayer_authority():
		return
	p._sanity_anim_t += delta
	update_sanity_ward_visual(delta)
	var view_sanity: float = p.MAX_SANITY
	var view_stare := 0.0
	if p.life_state == p.LifeState.ALIVE:
		view_sanity = p.sanity
		view_stare = p._pocong_stare_intensity
	elif p.life_state == p.LifeState.DEAD:
		if p._spectate_target and is_instance_valid(p._spectate_target) and int(p._spectate_target.get("life_state")) == p.LifeState.ALIVE:
			view_sanity = float(p._spectate_target.get("sanity"))
			view_stare = float(p._spectate_target.get("_pocong_stare_intensity"))

	var sanity_loss: float = clampf(1.0 - (view_sanity / p.MAX_SANITY), 0.0, 1.0)
	if sanity_loss <= 0.005 and view_stare <= 0.01:
		if _sanity_overlay_rect and is_instance_valid(_sanity_overlay_rect):
			_sanity_overlay_rect.visible = false
		return

	ensure_sanity_overlay()
	if _sanity_overlay_rect and is_instance_valid(_sanity_overlay_rect):
		_sanity_overlay_rect.visible = true
	if _sanity_overlay_mat:
		_sanity_overlay_mat.set_shader_parameter("sanity_loss", sanity_loss)
		_sanity_overlay_mat.set_shader_parameter("stare_intensity", view_stare)
		_sanity_overlay_mat.set_shader_parameter("pulse_time", p._sanity_anim_t)


func set_dread_audio_active(active: bool) -> void:
	if p == null:
		return
	if active:
		if not _sanity_dread_player or not is_instance_valid(_sanity_dread_player):
			_sanity_dread_player = AudioStreamPlayer.new()
			_sanity_dread_player.name = "PocongDreadAudio"
			_sanity_dread_player.bus = AUDIO_BANK.resolve_bus(&"Enemies")
			_sanity_dread_player.stream = get_or_build_pocong_dread_wav()
			_sanity_dread_player.volume_db = -8.0
			p.add_child(_sanity_dread_player)
		if not _sanity_dread_player.playing:
			_sanity_dread_player.play()
		var loss: float = clampf(1.0 - (p.sanity / p.MAX_SANITY), 0.0, 1.0)
		_sanity_dread_player.volume_db = lerpf(-11.0, -2.5, maxf(loss, p._pocong_stare_intensity * 0.5))
		_sanity_dread_player.pitch_scale = lerpf(0.95, 1.24, loss)
	else:
		if _sanity_dread_player and is_instance_valid(_sanity_dread_player) and _sanity_dread_player.playing:
			_sanity_dread_player.stop()


static func get_or_build_pocong_dread_wav() -> AudioStreamWAV:
	if _cached_pocong_dread_wav != null:
		return _cached_pocong_dread_wav
	var sample_rate := 16000
	var duration := 1.6
	var total := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77319
	for i in range(total):
		var t := float(i) / float(sample_rate)
		var sub := sin(t * TAU * 44.0) * 0.42 + sin(t * TAU * 66.5) * 0.25
		var ring := sin(t * TAU * (215.0 + 18.0 * sin(t * TAU * 3.5))) * 0.22
		var hiss := rng.randf_range(-0.18, 0.18)
		var s := clampf((sub + ring + hiss) * 0.55, -0.92, 0.92)
		data.encode_s16(i * 2, int(s * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	wav.data = data
	_cached_pocong_dread_wav = wav
	return wav
