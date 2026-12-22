extends RefCounted

## Handles player flashlight / lantern visibility, role profiles, energy,
## Pontianak haunt flicker (with crank stabilization), Battery High-Beam Overdrive,
## Kerosene Lantern sanity ward & placement, and UV Blacklight sweep / reveal cones.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const PROFILES := preload("res://scripts/flashlight_profiles.gd")

var p: CharacterBody3D = null
var _haunt_flicker_phase: float = 0.0


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	p = null


func update_light_visibility() -> void:
	if p == null or not p.is_inside_tree():
		return
	var active: bool = p.is_flashlight_slot_active() and p.flashlight_is_on
	var is_lantern: bool = (p.flashlight_mode == "lantern")
	var is_fp_view: bool = p.is_multiplayer_authority() or p._spectated_fp

	if p.flashlight:
		p.flashlight.visible = active and not is_lantern

	if p.lantern_light:
		p.lantern_light.visible = active and is_lantern

	if p.torch_body:
		p.torch_body.visible = false

	if p.lantern_body:
		p.lantern_body.visible = false

	if p.lens_glow:
		p.lens_glow.visible = active and (not is_lantern) and (not is_fp_view)

	if p.beam_mesh:
		p.beam_mesh.visible = active and (not is_lantern) and (not is_fp_view)

	var is_lit: bool = active and (p.flashlight_energy > 0.05)
	if p.active_slot == p.HotbarSlot.FLASHLIGHT:
		if p.fp_item_model and is_instance_valid(p.fp_item_model):
			ITEM_MODELS_SCRIPT.set_item_light_state(p.fp_item_model, is_lit, p.flashlight_mode)
		if p.retro_skeleton and is_instance_valid(p.retro_skeleton) and p.retro_skeleton.held_item_model:
			ITEM_MODELS_SCRIPT.set_item_light_state(p.retro_skeleton.held_item_model, is_lit, p.flashlight_mode)

	if p.mobile_controls and p.mobile_controls.has_method("update_flashlight_ui"):
		p.mobile_controls.update_flashlight_ui(active)


func apply_role_profile() -> void:
	if p == null or not p.flashlight:
		return
	var prof: Dictionary = PROFILES.get_profile(p.flashlight_mode)
	if p.flashlight_mode == "lantern":
		if p.lantern_light:
			p.lantern_light.light_color = prof.get("color", Color(1.0, 0.82, 0.52))
			p.lantern_light.omni_range = float(prof.get("omni_range", 9.0))
			p.lantern_light.omni_attenuation = float(prof.get("omni_attenuation", 1.25))
	else:
		p.flashlight.light_color = prof.get("color", Color(1.0, 0.96, 0.88))
		p.flashlight.spot_range = float(prof.get("spot_range", 14.0))
		p.flashlight.spot_angle = float(prof.get("spot_angle", 45.0))

	if p.beam_mesh and p.beam_mesh.material_override:
		var mat := p.beam_mesh.material_override as ShaderMaterial
		if mat:
			mat.set_shader_parameter("beam_color", prof.get("beam_color", Color(1.0, 0.96, 0.88, 0.05)))

	if p.lens_glow and p.lens_glow.material_override:
		var mat := p.lens_glow.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color = prof.get("lens_color", Color(1.0, 0.95, 0.85, 0.75))


func apply_flashlight_energy(energy: float) -> void:
	if p == null:
		return
	var eff_energy: float = energy * p._haunt_light_mult
	if p.flashlight:
		p.flashlight.light_energy = eff_energy
	if p.lantern_light:
		p.lantern_light.light_energy = eff_energy
	if p.beam_mesh and p.beam_mesh.material_override:
		var mat := p.beam_mesh.material_override as ShaderMaterial
		if mat:
			mat.set_shader_parameter("beam_energy", eff_energy / 2.0)
	if p.lens_glow and p.lens_glow.material_override:
		var mat := p.lens_glow.material_override as StandardMaterial3D
		if mat:
			mat.albedo_color.a = clamp(0.75 * (eff_energy / 2.0), 0.0, 1.0)

	var is_lit: bool = p.flashlight_is_on and p.flashlight_enabled_by_host and (eff_energy > 0.05)
	if p.fp_item_model and is_instance_valid(p.fp_item_model):
		ITEM_MODELS_SCRIPT.set_item_light_state(p.fp_item_model, is_lit, p.flashlight_mode)
	if p.retro_skeleton and is_instance_valid(p.retro_skeleton) and p.retro_skeleton.held_item_model:
		ITEM_MODELS_SCRIPT.set_item_light_state(p.retro_skeleton.held_item_model, is_lit, p.flashlight_mode)


func update_pontianak_light_haunt(delta: float) -> void:
	if p == null:
		return
	p._crank_stabilize_timer = maxf(0.0, p._crank_stabilize_timer - delta)

	var nearest_dist := INF
	var chased_me := false
	var my_pid: int = p.name.to_int()
	if my_pid <= 0:
		my_pid = p.get_multiplayer_authority()

	for node in p.get_tree().get_nodes_in_group("pontianak"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node.get("is_active") == false:
			continue
		var d: float = p.global_position.distance_to(node.global_position)
		if d < nearest_dist:
			nearest_dist = d
		if bool(node.get("is_chasing")) and int(node.get("chase_target_peer_id")) == my_pid:
			chased_me = true

	p.is_chased_by_pontianak = chased_me
	const HAUNT_RADIUS: float = 16.0

	if chased_me:
		var proximity := clampf(1.0 - (nearest_dist / 22.0), 0.25, 1.0)
		var tempo := lerpf(9.0, 15.0, proximity)
		_haunt_flicker_phase += delta * tempo * TAU
		var wave := 0.5 + 0.5 * sin(_haunt_flicker_phase)
		var stutter := 0.12 if fmod(_haunt_flicker_phase * 0.37, 1.0) > 0.72 else 1.0
		p._haunt_light_mult = clampf(lerpf(0.18, 0.88, wave) * stutter, 0.08, 1.0)
	elif nearest_dist <= HAUNT_RADIUS:
		var proximity := clampf(1.0 - (nearest_dist / HAUNT_RADIUS), 0.0, 1.0)
		var tempo := lerpf(1.8, 3.6, proximity)
		_haunt_flicker_phase += delta * tempo * TAU
		var pulse := 0.5 + 0.5 * sin(_haunt_flicker_phase)
		var min_dim := lerpf(0.82, 0.35, proximity)
		var max_dim := lerpf(0.96, 0.78, proximity)
		var dip := 0.45 if (proximity > 0.45 and fmod(_haunt_flicker_phase * 0.23, 1.0) > 0.86) else 1.0
		p._haunt_light_mult = clampf(lerpf(min_dim, max_dim, pulse) * dip, 0.20, 1.0)
	else:
		p._haunt_light_mult = lerpf(p._haunt_light_mult, 1.0, minf(1.0, delta * 5.0))

	# Hand-cranking actively powers through Pontianak haunt flicker
	if p.flashlight_mode == "crank" and (p.is_cranking or p._crank_stabilize_timer > 0.0):
		p._haunt_light_mult = maxf(p._haunt_light_mult, 0.88)


func toggle_flashlight(allow_auto_equip: bool = false) -> void:
	if p == null or not p.has_flashlight or not p.flashlight_enabled_by_host or p._hide_state == p.HideState.ENTERING or p._hide_state == p.HideState.EXITING:
		return
	if p.active_slot != p.HotbarSlot.FLASHLIGHT:
		if allow_auto_equip:
			p.flashlight_is_on = true
			p._prev_flashlight_on = true
			if p.flashlight_mode == "lantern":
				p._lantern_ignite_timer = float(PROFILES.get_profile("lantern").get("ignite_delay", 0.38))
			p.select_slot(p.HotbarSlot.FLASHLIGHT)
			p.noise_impulse = clampf(p.noise_impulse + 0.38, 0.0, 1.0)
			p.noise_level = clampf(p.noise_level + 0.38, 0.0, 1.0)
		return
	p.flashlight_is_on = not p.flashlight_is_on
	p._prev_flashlight_on = p.flashlight_is_on
	if p.flashlight_is_on and p.flashlight_mode == "lantern":
		p._lantern_ignite_timer = float(PROFILES.get_profile("lantern").get("ignite_delay", 0.38))
	if not p.flashlight_is_on:
		p.is_high_beam = false
		p._high_beam_flinch_accum = 0.0
	update_light_visibility()
	p._update_flashlight_hud(0.0)
	p._update_inventory_hud()
	p._play_click_sfx()
	p.noise_impulse = clampf(p.noise_impulse + 0.38, 0.0, 1.0)
	p.noise_level = clampf(p.noise_level + 0.38, 0.0, 1.0)
	print("Flashlight: toggled %s (Noise impulse added: +0.38, total: %.2f)" % ["ON" if p.flashlight_is_on else "OFF", p.noise_level])


func handle_secondary_pressed() -> void:
	if p == null or not p.is_multiplayer_authority() or not p.flashlight_enabled_by_host:
		return
	if not p.has_flashlight or not p.is_flashlight_slot_active():
		if p.has_flashlight and bool(PROFILES.get_profile(p.flashlight_mode).get("has_secondary", false)):
			p.show_hotbar_feedback("Equip Light to use" if p._is_mobile_profile() else "Press [TAB] or [Q] to equip Light")
		return
	match p.flashlight_mode:
		"lantern":
			place_lantern_in_world()
		"uv":
			trigger_uv_sweep()
		"battery":
			if not p.flashlight_is_on:
				p.show_hotbar_feedback("Turn on torch for High-Beam")
			elif p.flashlight_battery <= 1.0:
				p.show_hotbar_feedback("Battery too low for High-Beam")
		"crank":
			pass
		_:
			p.show_hint_notice("Standard torch has unlimited power.")


func trigger_uv_sweep() -> void:
	if p == null or p.flashlight_mode != "uv":
		return
	if not p.flashlight_is_on:
		p.show_hotbar_feedback("Turn on UV Blacklight to pulse")
		return
	if p._uv_sweep_cooldown > 0.0:
		p.show_hotbar_feedback("UV Pulse recharging (%ds)" % int(ceilf(p._uv_sweep_cooldown)))
		return
	var prof: Dictionary = PROFILES.get_profile("uv")
	p.is_uv_sweeping = true
	p._uv_sweep_timer = float(prof.get("sweep_duration", 2.5))
	p._uv_sweep_cooldown = float(prof.get("sweep_cooldown", 10.0))
	p._play_click_sfx()
	p.show_hotbar_feedback("UV Overcharge Pulse", 1.4)


func place_lantern_in_world() -> void:
	if p == null or p.flashlight_mode != "lantern" or not p.has_flashlight:
		return
	if p.is_seated_in_car() or p.is_under_bed_hiding():
		p.show_hotbar_feedback("Cannot place lantern here")
		return
	var place_pos: Vector3 = p.global_position + (-p.global_transform.basis.z * 0.85)
	place_pos.y = p.global_position.y
	var world_3d := p.get_world_3d()
	if world_3d and world_3d.direct_space_state:
		var q := PhysicsRayQueryParameters3D.create(place_pos + Vector3(0.0, 1.1, 0.0), place_pos + Vector3(0.0, -1.6, 0.0), 1)
		q.exclude = [p.get_rid()]
		var hit := world_3d.direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			place_pos = hit.get("position", place_pos)
	var scene := p.get_tree().current_scene
	if scene and scene.has_method("request_place_lantern"):
		scene.request_place_lantern(place_pos, p)
		p._play_click_sfx()


func refill_battery(amount: float) -> bool:
	if p == null or p.flashlight_mode != "battery":
		return false
	if p.flashlight_battery >= 99.0:
		return false
	p.flashlight_battery = minf(100.0, p.flashlight_battery + amount)
	p._update_flashlight_hud(0.0)
	p._play_click_sfx()
	p.show_hotbar_feedback("Battery +%d%% (%d%%)" % [int(round(amount)), int(round(p.flashlight_battery))], 1.8)
	return true


func is_in_lantern_sanity_ward() -> bool:
	if p == null or not p.is_inside_tree():
		return false
	var ward_r: float = float(PROFILES.get_profile("lantern").get("ward_radius", 6.5))
	var my_pos: Vector3 = p.global_position
	for other in p.get_tree().get_nodes_in_group("players"):
		if not (other is Node3D) or not is_instance_valid(other):
			continue
		if other.get("life_state") != null and int(other.get("life_state")) != 0:
			continue
		if str(other.get("flashlight_mode")) == "lantern" \
			and bool(other.get("has_flashlight")) \
			and bool(other.get("flashlight_is_on")) \
			and int(other.get("active_slot")) == 0:
			if my_pos.distance_to((other as Node3D).global_position) <= ward_r:
				return true
	for pl in p.get_tree().get_nodes_in_group("placed_lantern"):
		if pl is Node3D and is_instance_valid(pl) and bool(pl.get("is_lit")):
			if my_pos.distance_to((pl as Node3D).global_position) <= ward_r:
				return true
	return false


func get_uv_reveal_strength_at(world_pos: Vector3) -> float:
	if p == null or not p.is_inside_tree():
		return 0.0
	if p.flashlight_mode != "uv" or not p.has_flashlight or not p.flashlight_enabled_by_host:
		return 0.0
	if not p.is_flashlight_slot_active() or not p.flashlight_is_on or p.flashlight_energy <= 0.05:
		return 0.0
	var prof: Dictionary = PROFILES.get_profile("uv")
	var max_range: float = float(prof.get("sweep_range", 16.0)) if p.is_uv_sweeping else float(prof.get("spot_range", 10.0)) + 1.0
	var half_angle_deg: float = (float(prof.get("sweep_angle", 46.0)) if p.is_uv_sweeping else float(prof.get("spot_angle", 32.0))) * 1.15
	var src_node: Node3D = p.flashlight if p.flashlight else p.camera_3d
	if src_node == null or not is_instance_valid(src_node):
		return 0.0
	var src_pos: Vector3 = src_node.global_position
	var delta_v := world_pos - src_pos
	var dist := delta_v.length()
	if dist > max_range or dist < 0.05:
		return 0.0
	var fwd := -src_node.global_basis.z.normalized()
	var dir := delta_v / dist
	var angle_deg := rad_to_deg(acos(clampf(fwd.dot(dir), -1.0, 1.0)))
	if angle_deg > half_angle_deg:
		return 0.0
	var dist_f := clampf(1.0 - (dist / maxf(max_range, 0.1)), 0.0, 1.0)
	var cone_f := clampf(1.0 - (angle_deg / maxf(half_angle_deg, 1.0)) * 0.55, 0.15, 1.0)
	return clampf(dist_f * cone_f * (1.25 if p.is_uv_sweeping else 1.0), 0.0, 1.0)


func execute_crank_tick() -> void:
	if p == null:
		return
	if p.flashlight_battery < 100.0:
		p.flashlight_battery = min(100.0, p.flashlight_battery + p.CRANK_CHARGE_PER_TICK)
	p._crank_stabilize_timer = float(PROFILES.get_profile("crank").get("stabilize_duration", 2.5))
	p.noise_impulse = maxf(p.noise_impulse, 0.90)
	p.noise_level = clampf(p.noise_level + 0.90, 0.0, 1.0)
	p._play_crank_sfx()
	if p.flashlight_is_on:
		p.flashlight_energy = min(2.4, p.flashlight_energy + 0.15)
		apply_flashlight_energy(p.flashlight_energy)
	p._update_flashlight_hud(0.0)
	print("Flashlight: Crank tick! Battery at %.0f%% (Noise emitted: %.1f)" % [p.flashlight_battery, p.noise_level])


func is_draining_mode(mode: String) -> bool:
	return PROFILES.is_draining_mode(mode)


func process_flashlight_power(delta: float) -> void:
	if p == null:
		return

	if p._uv_sweep_cooldown > 0.0:
		p._uv_sweep_cooldown = maxf(0.0, p._uv_sweep_cooldown - delta)
	if p._uv_sweep_timer > 0.0:
		p._uv_sweep_timer = maxf(0.0, p._uv_sweep_timer - delta)
		p.is_uv_sweeping = p._uv_sweep_timer > 0.0
	else:
		p.is_uv_sweeping = false

	if not (p.is_flashlight_slot_active() and p.flashlight_is_on):
		p._high_beam_flinch_accum = 0.0
		return

	var prof: Dictionary = PROFILES.get_profile(p.flashlight_mode)
	if p.is_multiplayer_authority():
		match p.flashlight_mode:
			"normal":
				p.flashlight_battery = 100.0
				p.flashlight_energy = float(prof.get("base_energy", 2.0))
			"lantern":
				p.flashlight_battery = 100.0
				var base_e: float = float(prof.get("base_energy", 2.0))
				if p._lantern_ignite_timer > 0.0:
					p._lantern_ignite_timer = maxf(0.0, p._lantern_ignite_timer - delta)
					var dur: float = maxf(0.01, float(prof.get("ignite_delay", 0.38)))
					var u: float = 1.0 - (p._lantern_ignite_timer / dur)
					p.flashlight_energy = lerpf(0.15, base_e, u * u)
				else:
					p.flashlight_energy = base_e
			"uv":
				p.flashlight_battery = 100.0
				var target_e: float = float(prof.get("sweep_energy", 2.2)) if p.is_uv_sweeping else float(prof.get("base_energy", 1.3))
				var target_r: float = float(prof.get("sweep_range", 16.0)) if p.is_uv_sweeping else float(prof.get("spot_range", 10.0))
				var target_a: float = float(prof.get("sweep_angle", 46.0)) if p.is_uv_sweeping else float(prof.get("spot_angle", 32.0))
				p.flashlight_energy = lerpf(p.flashlight_energy, target_e, clampf(delta * 8.0, 0.0, 1.0))
				if p.flashlight:
					p.flashlight.spot_range = lerpf(p.flashlight.spot_range, target_r, clampf(delta * 8.0, 0.0, 1.0))
					p.flashlight.spot_angle = lerpf(p.flashlight.spot_angle, target_a, clampf(delta * 8.0, 0.0, 1.0))
			"battery":
				var overdrive: bool = bool(p.is_high_beam) and p.flashlight_battery > 1.0
				var drain_speed: float = float(prof.get("overdrive_drain_speed", 1.6)) if overdrive else float(prof.get("drain_speed", 0.5))
				p.flashlight_battery = maxf(0.0, p.flashlight_battery - drain_speed * delta)
				var base_e: float = float(prof.get("overdrive_energy", 3.4)) if overdrive else float(prof.get("base_energy", 2.0))
				var target_r: float = float(prof.get("overdrive_range", 28.0)) if overdrive else float(prof.get("spot_range", 18.0))
				var target_a: float = float(prof.get("overdrive_angle", 26.0)) if overdrive else float(prof.get("spot_angle", 38.0))
				if p.flashlight:
					p.flashlight.spot_range = lerpf(p.flashlight.spot_range, target_r, clampf(delta * 10.0, 0.0, 1.0))
					p.flashlight.spot_angle = lerpf(p.flashlight.spot_angle, target_a, clampf(delta * 10.0, 0.0, 1.0))
				if p.flashlight_battery > 20.0:
					p.flashlight_energy = base_e
				elif p.flashlight_battery > 0.0:
					var ratio: float = p.flashlight_battery / 20.0
					p.flashlight_energy = lerpf(0.4, base_e * 0.9, ratio) * randf_range(0.85, 1.0)
				else:
					p.flashlight_energy = 0.15
					p.is_high_beam = false
				_check_high_beam_pontianak_flinch(delta, overdrive, prof)
			"crank":
				var drain_speed: float = float(prof.get("drain_speed", 0.75))
				p.flashlight_battery = maxf(0.0, p.flashlight_battery - drain_speed * delta)
				if p.flashlight_battery > 20.0:
					p.flashlight_energy = 2.0
				elif p.flashlight_battery > 0.0:
					var ratio: float = p.flashlight_battery / 20.0
					p.flashlight_energy = lerpf(0.4, 1.8, ratio) * randf_range(0.85, 1.0)
				else:
					p.flashlight_energy = 0.15
		apply_flashlight_energy(p.flashlight_energy)
	else:
		apply_flashlight_energy(p.flashlight_energy)

	if p.beam_mesh and p.beam_mesh.visible:
		var target_dist: float = 8.0
		if p.beam_ray_cast:
			p.beam_ray_cast.force_raycast_update()
			if p.beam_ray_cast.is_colliding():
				var hit_pt: Vector3 = p.beam_ray_cast.get_collision_point()
				target_dist = clampf(p.flashlight.global_position.distance_to(hit_pt), 0.05, 8.0)

		if p.beam_mesh.material_override:
			var mat := p.beam_mesh.material_override as ShaderMaterial
			if mat:
				var cur_max: float = mat.get_shader_parameter("max_beam_dist") if mat.get_shader_parameter("max_beam_dist") != null else 8.0
				var next_max: float = target_dist if target_dist < cur_max else lerpf(cur_max, target_dist, delta * 18.0)
				mat.set_shader_parameter("max_beam_dist", next_max)


func _check_high_beam_pontianak_flinch(delta: float, overdrive: bool, prof: Dictionary) -> void:
	if not overdrive or p == null or not p.flashlight:
		p._high_beam_flinch_accum = 0.0
		return
	var max_r: float = float(prof.get("flinch_range", 14.0))
	var hold_needed: float = float(prof.get("flinch_hold_time", 0.45))
	var src_pos: Vector3 = p.flashlight.global_position
	var fwd: Vector3 = -p.flashlight.global_basis.z.normalized()
	var aiming_node: Node3D = null
	var space := p.get_world_3d().direct_space_state if p.get_world_3d() else null

	for node in p.get_tree().get_nodes_in_group("pontianak"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		if node.get("is_active") == false:
			continue
		var head_pos: Vector3 = (node as Node3D).global_position + Vector3(0.0, 1.5, 0.0)
		var to_p := head_pos - src_pos
		var d := to_p.length()
		if d > max_r or d < 0.2:
			continue
		if fwd.dot(to_p / d) < 0.90:
			continue
		if space:
			var q := PhysicsRayQueryParameters3D.create(src_pos, head_pos, 1)
			var excl: Array[RID] = [p.get_rid()]
			if node is CollisionObject3D:
				excl.append((node as CollisionObject3D).get_rid())
			q.exclude = excl
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				continue
		aiming_node = node as Node3D
		break

	if aiming_node:
		p._high_beam_flinch_accum += delta
		if p._high_beam_flinch_accum >= hold_needed:
			p._high_beam_flinch_accum = 0.0
			if aiming_node.has_method("request_high_beam_flinch"):
				var is_offline: bool = (p.multiplayer.multiplayer_peer == null) or (p.multiplayer.multiplayer_peer is OfflineMultiplayerPeer)
				if not is_offline and not p.multiplayer.is_server():
					aiming_node.request_high_beam_flinch.rpc_id(1)
				else:
					aiming_node.request_high_beam_flinch()
	else:
		p._high_beam_flinch_accum = maxf(0.0, p._high_beam_flinch_accum - delta * 2.0)
