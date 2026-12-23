extends RefCounted

## Handles downed/dead life state transitions, teammate spectating (including
## first-person spectating and Mindscape spectator view), and life state overlays.

const MINDSCAPE_REALM_SCRIPT := preload("res://scripts/mindscape_realm.gd")
const FLASHLIGHT_PROFILES := preload("res://scripts/flashlight_profiles.gd")

var p: CharacterBody3D = null

var _life_overlay: CanvasLayer = null
var _life_label: Label = null
var _life_sub_label: Label = null
var _spectate_idx: int = 0
var _empty_spectate_recheck_timer: float = 0.0
var _last_spectate_cycle_msec: int = 0
var _mindscape_sync_timer: float = 0.0

var _last_fp_has_flashlight: bool = false
var _last_fp_mode: String = ""
var _last_fp_light_on: bool = false
var _last_fp_slot: int = -1
var _last_fp_carried: String = ""


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	if p != null:
		if p._spectate_mindscape and is_instance_valid(p._spectate_mindscape):
			p._spectate_mindscape.queue_free()
		p._spectate_mindscape = null
		p._spectate_mindscape_target = null
		if p._spectate_cam and is_instance_valid(p._spectate_cam):
			p._spectate_cam.queue_free()
		p._spectate_cam = null
		p._spectate_target = null
	_life_overlay = null
	_life_label = null
	_life_sub_label = null
	p = null


func reset_empty_recheck_timer() -> void:
	_empty_spectate_recheck_timer = 0.0


func handle_caught_by_enemy(enemy_type: String) -> void:
	if p == null or not p.is_multiplayer_authority() or p.life_state != p.LifeState.ALIVE or p._revive_grace_timer > 0.0:
		return
	if p.is_player_hiding():
		p.force_exit_hiding_immediate()
	if p.has_method("apply_jumpscare_shake"):
		p.call("apply_jumpscare_shake", 0.65)
	p.flashlight_is_on = false

	var net := p.get_node_or_null("/root/NetworkManager")
	var rev_limit: int = int(net.host_settings.get("revives_per_day", 1)) if net else 1
	var can_revive: bool = (rev_limit < 0) or (rev_limit > 0 and p._revives_used_today < rev_limit)

	if can_revive:
		enter_downed_state(enemy_type)
	else:
		enter_dead_state()


func enter_downed_state(enemy_type: String = "pontianak") -> void:
	if p == null:
		return
	p._clear_pocong_lock()
	p._pocong_stare_intensity = 0.0
	if p.camera_3d and is_instance_valid(p.camera_3d):
		p.camera_3d.fov = p._base_camera_fov
	p._update_sanity_overlay(0.0)
	p.life_state = p.LifeState.DOWNED
	p._downed_bleedout = p.DOWNED_BLEEDOUT_DURATION
	if p.head:
		p.head.position.y = -0.35
	if p.fp_rig and is_instance_valid(p.fp_rig):
		p.fp_rig.visible = true
	if p.fp_item_container:
		p.fp_item_container.visible = false
	p._set_screaming_active(true)
	p._start_mindscape(enemy_type)
	if p.multiplayer.multiplayer_peer != null and not (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		p._sync_life_state.rpc(p.LifeState.DOWNED)
	update_life_overlay()
	notify_main_life_changed()


func enter_dead_state() -> void:
	if p == null:
		return
	p._clear_pocong_lock()
	p._pocong_stare_intensity = 0.0
	if p.camera_3d and is_instance_valid(p.camera_3d):
		p.camera_3d.fov = p._base_camera_fov
	p._update_sanity_overlay(0.0)
	if p.is_multiplayer_authority() and p.has_carried_item():
		p.drop_carried_item(true)
	p.life_state = p.LifeState.DEAD
	p._set_body_collision_enabled(false)
	p.flashlight_is_on = false
	p._update_light_visibility()
	if p.torch_body:
		p.torch_body.visible = false
	if p.lantern_body:
		p.lantern_body.visible = false
	if p.interact_ray_cast:
		p.interact_ray_cast.enabled = false
	p.close_flashlight_tooltip(true)
	p.crouching = false
	p.walking = false
	p.is_cranking = false
	p.crank_reach_blend = 0.0
	p.noise_level = 0.0
	p.velocity = Vector3.ZERO
	p.touch_move_vector = Vector2.ZERO
	p.touch_crouch_active = false
	p.touch_crank_held = false
	p.touch_interact_held = false
	p.is_pouring_petrol = false
	p._pour_blend = 0.0
	p._set_screaming_active(false)
	p._paranoia().free_scream_player()
	p._cleanup_mindscape(false)
	if p.head:
		p.head.position = Vector3.ZERO
	if p.eyes:
		p.eyes.rotation.z = 0.0
	if p.fp_rig and is_instance_valid(p.fp_rig):
		p.fp_rig.visible = false
	if p.fp_item_container and is_instance_valid(p.fp_item_container):
		p.fp_item_container.visible = false
	if p.voice_transmitter and is_instance_valid(p.voice_transmitter):
		p.voice_transmitter.is_muted = true
	if p.is_multiplayer_authority():
		if p.mobile_controls:
			p.mobile_controls.visible = false
		p.set_action_progress(false, 0.0)
		if p.crosshair_dot:
			p.crosshair_dot.visible = false
		if p.crosshair_layer:
			p.crosshair_layer.visible = false
		if p.flashlight_hud:
			p.flashlight_hud.visible = false
		if p.voice_hud:
			p.voice_hud.visible = false
	if p.retro_skeleton and is_instance_valid(p.retro_skeleton):
		p.retro_skeleton.set_paranoid_outline(false)
		p.retro_skeleton.set_first_person(false)
		p.retro_skeleton.visible = true
	if p.name_tag:
		p.name_tag.visible = false
	if p.voice_indicator:
		p.voice_indicator.visible = false
	if p.multiplayer.multiplayer_peer != null and not (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		p._sync_life_state.rpc(p.LifeState.DEAD)
	setup_spectate_camera()
	update_spectate_camera(0.0)
	p._update_sanity_overlay(0.0)
	p._update_flashlight_hud(0.0)
	p._update_inventory_hud()
	update_life_overlay()
	notify_main_life_changed()


func apply_remote_life_visuals() -> void:
	if p == null:
		return
	p._set_body_collision_enabled(p.life_state != p.LifeState.DEAD)
	if p.retro_skeleton and is_instance_valid(p.retro_skeleton):
		p.retro_skeleton.visible = true
		p.retro_skeleton.position.y = 0.0
		p.retro_skeleton.rotation_degrees.x = 0.0
		p.retro_skeleton.set_paranoid_outline(p.life_state == p.LifeState.DOWNED, p._paranoid_pulse_t)
	p._set_screaming_active(p.life_state == p.LifeState.DOWNED)
	if p.life_state != p.LifeState.ALIVE:
		p.flashlight_is_on = false
		p._update_light_visibility()
		if p.torch_body:
			p.torch_body.visible = false
		if p.lantern_body:
			p.lantern_body.visible = false
	if p.name_tag and not p.is_multiplayer_authority():
		var net := p.get_node_or_null("/root/NetworkManager")
		var show_tags: bool = bool(net.host_settings.get("show_name_tags", true)) if net else true
		p.name_tag.visible = show_tags and (p.life_state != p.LifeState.DEAD)


func notify_main_life_changed() -> void:
	if p == null:
		return
	var scene := p.get_tree().current_scene
	if scene and scene.has_method("on_player_life_changed"):
		if p.multiplayer.multiplayer_peer != null and not (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and not p.multiplayer.is_server():
			scene.on_player_life_changed.rpc_id(1)
		else:
			scene.on_player_life_changed()


func process_non_alive_state(delta: float) -> void:
	if p == null:
		return
	p._clear_pocong_lock()
	p._pocong_stare_intensity = move_toward(p._pocong_stare_intensity, 0.0, delta * 3.5)
	p.velocity = Vector3.ZERO
	if p.life_state != p.LifeState.DEAD:
		p.move_and_slide()
	if not p.is_multiplayer_authority():
		return
	if p.life_state == p.LifeState.DOWNED:
		p._update_sanity_overlay(delta)
		var full_ward: bool = p.has_method("get_lantern_ward_tier") and int(p.get_lantern_ward_tier()) == 2
		var bleed_mult: float = float(FLASHLIGHT_PROFILES.get_profile("lantern").get("ward_bleedout_mult", 0.45)) if full_ward else 1.0
		p._downed_bleedout -= delta * bleed_mult
		p._paranoid_pulse_t += delta
		_mindscape_sync_timer += delta
		if _mindscape_sync_timer >= 0.055:
			_mindscape_sync_timer = 0.0
			if p._mindscape and is_instance_valid(p._mindscape) and p._mindscape.is_in_mindscape_phase():
				if p.multiplayer.multiplayer_peer != null and not (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
					p._sync_mindscape_state.rpc(p._mindscape.get_sync_state(), p._downed_bleedout)
		if p.head:
			p.head.position.x = sin(p._paranoid_pulse_t * 36.0) * 0.016
			p.head.position.y = -0.35 + cos(p._paranoid_pulse_t * 29.0) * 0.014
		if p.eyes:
			p.eyes.rotation.z = sin(p._paranoid_pulse_t * 24.0) * 0.045
		update_life_overlay()
		if p._downed_bleedout <= 0.0:
			enter_dead_state()
	elif p.life_state == p.LifeState.DEAD:
		update_spectate_camera(delta)
		p._update_sanity_overlay(delta)
		p._update_flashlight_hud(delta)
		p._update_inventory_hud()


func get_alive_teammates() -> Array[Node3D]:
	var res: Array[Node3D] = []
	if p == null:
		return res
	for n in p.get_tree().get_nodes_in_group("players"):
		if n == p or not (n is Node3D) or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		if int(n.get("life_state")) == p.LifeState.ALIVE:
			res.append(n)
	return res


func get_downed_teammates() -> Array[Node3D]:
	var res: Array[Node3D] = []
	if p == null:
		return res
	for n in p.get_tree().get_nodes_in_group("players"):
		if n == p or not (n is Node3D) or not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		if int(n.get("life_state")) == p.LifeState.DOWNED:
			res.append(n)
	return res


func get_spectate_targets() -> Array[Node3D]:
	var res := get_alive_teammates()
	res.append_array(get_downed_teammates())
	return res


func find_nearby_downed_teammate() -> Node:
	if p == null:
		return null
	var best: Node = null
	var best_d := 2.6
	for n in p.get_tree().get_nodes_in_group("players"):
		if n == p or not (n is Node3D) or not is_instance_valid(n):
			continue
		if int(n.get("life_state")) == p.LifeState.DOWNED:
			var d: float = p.global_position.distance_to(n.global_position)
			if d <= best_d:
				best_d = d
				best = n
	return best


func setup_spectate_camera() -> void:
	if p == null:
		return
	if p._spectate_cam and is_instance_valid(p._spectate_cam):
		p._spectate_cam.current = true
		return
	var cam := Camera3D.new()
	cam.name = "SpectateCamera"
	cam.fov = 68.0
	p.get_tree().current_scene.add_child(cam)
	cam.current = true
	p._spectate_cam = cam


func cycle_spectate_target() -> void:
	var now_msec := Time.get_ticks_msec()
	if now_msec - _last_spectate_cycle_msec < 120:
		return
	_last_spectate_cycle_msec = now_msec
	_spectate_idx += 1
	update_life_overlay()


func set_spectated_first_person(enabled: bool, _delta: float = 0.0) -> void:
	if p == null:
		return
	var state_changed: bool = (p._spectated_fp != enabled)
	p._spectated_fp = enabled
	if not enabled:
		if p.fp_rig and is_instance_valid(p.fp_rig):
			p.fp_rig.visible = false
		if state_changed:
			p._update_light_visibility()
			p._sync_light_positions()
		return
	var need_refresh := state_changed
	if p.fp_rig == null or not is_instance_valid(p.fp_rig):
		p._setup_fp_rig()
		_last_fp_has_flashlight = p.has_flashlight
		_last_fp_mode = p.flashlight_mode
		_last_fp_light_on = p.flashlight_is_on
		_last_fp_slot = p.active_slot
		_last_fp_carried = p.carried_item_id
		need_refresh = true
	elif p.has_flashlight != _last_fp_has_flashlight or p.flashlight_mode != _last_fp_mode or p.flashlight_is_on != _last_fp_light_on or p.active_slot != _last_fp_slot or p.carried_item_id != _last_fp_carried:
		_last_fp_has_flashlight = p.has_flashlight
		_last_fp_mode = p.flashlight_mode
		_last_fp_light_on = p.flashlight_is_on
		_last_fp_slot = p.active_slot
		_last_fp_carried = p.carried_item_id
		p._update_fp_item_model()
		need_refresh = true
	if need_refresh:
		p._update_fp_rig(0.0)
		p._sync_light_positions()
		p._update_light_visibility()


func restore_spectate_target_body() -> void:
	if p == null:
		return
	if p._spectate_target and is_instance_valid(p._spectate_target):
		if not p._spectate_target.is_multiplayer_authority():
			var old_cam: Camera3D = p._spectate_target.get("camera_3d") as Camera3D
			if old_cam and is_instance_valid(old_cam):
				old_cam.current = false
				var old_base_fov: float = float(p._spectate_target.get("_base_camera_fov")) if p._spectate_target.get("_base_camera_fov") != null else 75.0
				old_cam.fov = old_base_fov
		if p._spectate_target.has_method("set_spectated_first_person"):
			p._spectate_target.set_spectated_first_person(false)
		var skel: Variant = p._spectate_target.get("retro_skeleton")
		if skel and is_instance_valid(skel):
			skel.set_first_person(false)
		if p._spectate_target.has_method("_apply_remote_life_visuals"):
			p._spectate_target._apply_remote_life_visuals()
	p._spectate_target = null
	if p.life_state == p.LifeState.DEAD and p._spectate_cam and is_instance_valid(p._spectate_cam):
		p._spectate_cam.current = true


func cleanup_spectate_mindscape() -> void:
	if p == null:
		return
	if p._spectate_mindscape and is_instance_valid(p._spectate_mindscape):
		p._spectate_mindscape.queue_free()
	p._spectate_mindscape = null
	p._spectate_mindscape_target = null


func update_spectate_camera(delta: float) -> void:
	if p == null:
		return
	if p._spectate_target != null and (not is_instance_valid(p._spectate_target) or p._spectate_target.is_queued_for_deletion()):
		p._spectate_target = null
	var mates := get_spectate_targets()
	if mates.is_empty():
		restore_spectate_target_body()
		cleanup_spectate_mindscape()
		if p._spectate_cam and is_instance_valid(p._spectate_cam):
			p._spectate_cam.current = true
		if not _life_label or _life_label.text.begins_with("SPECTATING:") or _life_label.text.is_empty():
			update_life_overlay()
		_empty_spectate_recheck_timer += delta
		if _empty_spectate_recheck_timer >= 1.5:
			_empty_spectate_recheck_timer = 0.0
			var scene := p.get_tree().current_scene
			var trans_active: bool = bool(scene.get("_day_transition_active")) if scene else false
			if not trans_active:
				notify_main_life_changed()
		return
	_empty_spectate_recheck_timer = 0.0
	_spectate_idx = _spectate_idx % mates.size()
	var target := mates[_spectate_idx]
	if p._spectate_target != target:
		restore_spectate_target_body()
		p._spectate_target = target
		update_life_overlay()

	var has_alive := not get_alive_teammates().is_empty()
	var target_is_downed: bool = int(target.get("life_state")) == p.LifeState.DOWNED
	var show_mindscape: bool = target_is_downed and (not has_alive)

	if show_mindscape:
		if p._spectate_mindscape_target != target or not (p._spectate_mindscape and is_instance_valid(p._spectate_mindscape)):
			cleanup_spectate_mindscape()
			var parent_scene := p.get_tree().current_scene
			if parent_scene:
				var realm: Node3D = MINDSCAPE_REALM_SCRIPT.new()
				realm.name = "SpectatorMindscape_%d" % target.get_multiplayer_authority()
				parent_scene.add_child(realm)
				realm.setup_spectator(target)
				p._spectate_mindscape = realm
				p._spectate_mindscape_target = target
				update_life_overlay()
		if p._spectate_mindscape and is_instance_valid(p._spectate_mindscape):
			var st: Variant = target.get("_remote_mindscape_state")
			if st is Array:
				p._spectate_mindscape.apply_spectator_state(st, delta)
		update_life_overlay()
		return

	cleanup_spectate_mindscape()
	if p._spectate_target and is_instance_valid(p._spectate_target):
		if p._spectate_target.has_method("set_spectated_first_person"):
			p._spectate_target.set_spectated_first_person(not target_is_downed, delta)
		var t_skel: Variant = p._spectate_target.get("retro_skeleton")
		if t_skel and is_instance_valid(t_skel):
			t_skel.set_first_person(not target_is_downed)
		var t_nt: Variant = p._spectate_target.get("name_tag")
		if t_nt and is_instance_valid(t_nt):
			t_nt.visible = false
		var t_vi: Variant = p._spectate_target.get("voice_indicator")
		if t_vi and is_instance_valid(t_vi):
			t_vi.visible = false

	var t_cam: Camera3D = target.get("camera_3d") as Camera3D
	if target_is_downed:
		if t_cam and is_instance_valid(t_cam) and not target.is_multiplayer_authority():
			t_cam.current = false
		if p._spectate_cam and is_instance_valid(p._spectate_cam):
			p._spectate_cam.current = true
			var back_dir := target.global_transform.basis.z.normalized()
			var desired_pos := target.global_position + Vector3(0.0, 1.55, 0.0) + back_dir * 2.0
			p._spectate_cam.global_position = p._spectate_cam.global_position.lerp(desired_pos, minf(1.0, delta * 8.0))
			p._spectate_cam.look_at(target.global_position + Vector3(0.0, 0.90, 0.0), Vector3.UP)
			p._spectate_cam.fov = 68.0
	else:
		if t_cam and is_instance_valid(t_cam):
			if p._spectate_cam and is_instance_valid(p._spectate_cam):
				p._spectate_cam.current = false
			var t_base_fov: float = float(target.get("_base_camera_fov")) if target.get("_base_camera_fov") != null else 75.0
			var t_stare: float = clampf(float(target.get("_pocong_stare_intensity")), 0.0, 1.0)
			var t_target_fov: float = lerpf(t_base_fov, 32.0, t_stare)
			t_cam.fov = lerpf(t_cam.fov, t_target_fov, clampf(delta * (p.POCONG_ZOOM_IN_SPEED if t_stare > 0.05 else p.POCONG_ZOOM_OUT_SPEED), 0.0, 1.0))
			if absf(t_cam.fov - t_base_fov) < 0.05 and t_stare <= 0.01:
				t_cam.fov = t_base_fov
			t_cam.current = true
		elif p._spectate_cam and is_instance_valid(p._spectate_cam):
			p._spectate_cam.current = true
			p._spectate_cam.global_position = target.global_position + Vector3(0.0, 1.55, 0.0)
			p._spectate_cam.global_rotation = target.global_rotation


func update_life_overlay() -> void:
	if p == null:
		return
	if not _life_overlay or not is_instance_valid(_life_overlay):
		_life_overlay = CanvasLayer.new()
		_life_overlay.name = "LifeStateOverlay"
		_life_overlay.layer = 35
		p.add_child(_life_overlay)

		var vbox := VBoxContainer.new()
		vbox.anchor_left = 0.15
		vbox.anchor_right = 0.85
		vbox.anchor_top = 0.08
		vbox.anchor_bottom = 0.24
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_life_overlay.add_child(vbox)

		var is_touch: bool = p._is_mobile_profile()
		_life_label = Label.new()
		_life_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_life_label.add_theme_font_size_override("font_size", 32 if is_touch else 24)
		_life_label.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
		_life_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_life_label.add_theme_constant_override("outline_size", 5)
		vbox.add_child(_life_label)

		_life_sub_label = Label.new()
		_life_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_life_sub_label.add_theme_font_size_override("font_size", 23 if is_touch else 16)
		_life_sub_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
		_life_sub_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		_life_sub_label.add_theme_constant_override("outline_size", 4)
		vbox.add_child(_life_sub_label)

	if p.life_state == p.LifeState.DOWNED:
		if _life_label:
			_life_label.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
		var rem_total := maxi(0, int(ceilf(p._downed_bleedout)))
		_life_label.text = "PARANOID MINDSCAPE (%d:%02d)" % [rem_total / 60, rem_total % 60]
		var full_ward_ui: bool = p.has_method("get_lantern_ward_tier") and int(p.get_lantern_ward_tier()) == 2
		if full_ward_ui:
			_life_sub_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.58))
			_life_sub_label.text = "SANITY WARD ACTIVE: Mindscape timer slowed! Reach the Reality Anchor or wait for Sanity Pills."
		else:
			_life_sub_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
			_life_sub_label.text = "Reach the glowing Reality Anchor to wake up, or wait for Sanity Pills."
	elif p.life_state == p.LifeState.DEAD:
		var mates := get_spectate_targets()
		if mates.is_empty():
			_life_label.add_theme_color_override("font_color", Color(0.95, 0.22, 0.22))
			_life_label.text = "UNCONSCIOUS"
			_life_sub_label.text = "Waiting for the next day..."
		else:
			var t := mates[_spectate_idx % mates.size()]
			var t_name: String = str(t.get("player_name")) if t.get("player_name") != null else "Player"
			_life_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.95))
			_life_label.text = "SPECTATING: %s" % t_name
			_life_sub_label.text = ""


func clear_life_overlay() -> void:
	if p == null:
		return
	restore_spectate_target_body()
	cleanup_spectate_mindscape()
	if _life_overlay and is_instance_valid(_life_overlay):
		_life_overlay.queue_free()
	_life_overlay = null
	_life_label = null
	_life_sub_label = null
	if p._spectate_cam and is_instance_valid(p._spectate_cam):
		p._spectate_cam.current = false
		p._spectate_cam.queue_free()
	p._spectate_cam = null
	if p.camera_3d and is_instance_valid(p.camera_3d) and p.is_multiplayer_authority():
		p.camera_3d.current = true
		if p.crosshair_layer:
			p.crosshair_layer.visible = true
		if p.voice_hud:
			p.voice_hud.visible = true
		if p.flashlight_hud:
			p.flashlight_hud.visible = p.has_flashlight and p.flashlight_enabled_by_host and p._is_draining_flashlight_mode(p.flashlight_mode)
		if p.mobile_controls and p.mobile_controls.has_method("_check_platform_visibility"):
			p.mobile_controls._check_platform_visibility()
