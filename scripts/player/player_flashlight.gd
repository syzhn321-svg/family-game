extends RefCounted

## Handles player flashlight / lantern visibility, role profiles, energy,
## Pontianak haunt flicker, cranking ticks, battery drain, and beam clipping.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")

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

	# Spotlight is used by flashlights/torches, disabled for lanterns
	if p.flashlight:
		p.flashlight.visible = active and not is_lantern

	# OmniLight3D provides true 360-degree illumination for lanterns
	if p.lantern_light:
		p.lantern_light.visible = active and is_lantern

	# Physical item body meshes (handled cleanly by ItemModels and FP rig)
	if p.torch_body:
		p.torch_body.visible = false

	if p.lantern_body:
		p.lantern_body.visible = false

	# Flare / Glare & Volumetric Cone:
	# - Lanterns NEVER have lens flare glare or focused conical beams
	# - Directional torches hide flare/beam in first-person (including when spectated), visible to 3rd-person observers
	if p.lens_glow:
		p.lens_glow.visible = active and (not is_lantern) and (not is_fp_view)

	if p.beam_mesh:
		p.beam_mesh.visible = active and (not is_lantern) and (not is_fp_view)

	# Physical lens/mantle appearance (only update when Flashlight slot is held)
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
	match p.flashlight_mode:
		"uv":
			p.flashlight.light_color = Color(0.68, 0.28, 0.98)
			p.flashlight.spot_range = 10.0
			p.flashlight.spot_angle = 32.0
		"lantern":
			if p.lantern_light:
				p.lantern_light.light_color = Color(1.0, 0.82, 0.52)
				p.lantern_light.omni_range = 9.0
				p.lantern_light.omni_attenuation = 1.25
		"battery":
			p.flashlight.light_color = Color(0.95, 0.98, 1.0)
			p.flashlight.spot_range = 18.0
			p.flashlight.spot_angle = 38.0
		"crank":
			p.flashlight.light_color = Color(1.0, 0.95, 0.82)
			p.flashlight.spot_range = 12.0
			p.flashlight.spot_angle = 42.0
		_:
			p.flashlight.light_color = Color(1.0, 0.96, 0.88)
			p.flashlight.spot_range = 14.0
			p.flashlight.spot_angle = 45.0

	if p.beam_mesh and p.beam_mesh.material_override:
		var mat := p.beam_mesh.material_override as ShaderMaterial
		if mat:
			if p.flashlight_mode == "uv":
				mat.set_shader_parameter("beam_color", Color(0.68, 0.28, 0.98, 0.08))
			else:
				mat.set_shader_parameter("beam_color", Color(1.0, 0.96, 0.88, 0.05))

	if p.lens_glow and p.lens_glow.material_override:
		var mat := p.lens_glow.material_override as StandardMaterial3D
		if mat:
			if p.flashlight_mode == "uv":
				mat.albedo_color = Color(0.7, 0.3, 1.0, 0.85)
			else:
				mat.albedo_color = Color(1.0, 0.95, 0.85, 0.75)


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


func toggle_flashlight(allow_auto_equip: bool = false) -> void:
	if p == null or not p.has_flashlight or not p.flashlight_enabled_by_host or p._hide_state == p.HideState.ENTERING or p._hide_state == p.HideState.EXITING:
		return
	if p.active_slot != p.HotbarSlot.FLASHLIGHT:
		if allow_auto_equip:
			p.flashlight_is_on = true
			p._prev_flashlight_on = true
			p.select_slot(p.HotbarSlot.FLASHLIGHT)
			p.noise_impulse = clampf(p.noise_impulse + 0.38, 0.0, 1.0)
			p.noise_level = clampf(p.noise_level + 0.38, 0.0, 1.0)
		return
	p.flashlight_is_on = not p.flashlight_is_on
	p._prev_flashlight_on = p.flashlight_is_on
	update_light_visibility()
	p._update_flashlight_hud(0.0)
	p._update_inventory_hud()
	p._play_click_sfx()
	# Mechanical switch click feeds transient impulse into the loud meter (audible even while walking)
	p.noise_impulse = clampf(p.noise_impulse + 0.38, 0.0, 1.0)
	p.noise_level = clampf(p.noise_level + 0.38, 0.0, 1.0)
	print("Flashlight: toggled %s (Noise impulse added: +0.38, total: %.2f)" % ["ON" if p.flashlight_is_on else "OFF", p.noise_level])


func execute_crank_tick() -> void:
	if p == null:
		return
	if p.flashlight_battery < 100.0:
		p.flashlight_battery = min(100.0, p.flashlight_battery + p.CRANK_CHARGE_PER_TICK)
	# Cranking makes loud mechanical ratchet noise that alerts enemies!
	p.noise_impulse = maxf(p.noise_impulse, 0.90)
	p.noise_level = clampf(p.noise_level + 0.90, 0.0, 1.0)
	p._play_crank_sfx()
	if p.flashlight_is_on:
		p.flashlight_energy = min(2.4, p.flashlight_energy + 0.15)  # momentary bright pulse on crank turn
		apply_flashlight_energy(p.flashlight_energy)
	p._update_flashlight_hud(0.0)
	print("Flashlight: Crank tick! Battery at %.0f%% (Noise emitted: %.1f)" % [p.flashlight_battery, p.noise_level])


func is_draining_mode(mode: String) -> bool:
	return mode == "battery" or mode == "crank"


func process_flashlight_power(delta: float) -> void:
	if p == null:
		return
	# Flashlight remote sync & battery processing (stowed flashlight in Slot 2 does not drain)
	if not (p.is_flashlight_slot_active() and p.flashlight_is_on):
		return
	if p.is_multiplayer_authority():
		if p.flashlight_mode in ["normal", "uv", "lantern"]:
			p.flashlight_battery = 100.0
			p.flashlight_energy = 1.3 if p.flashlight_mode == "uv" else 2.0
			apply_flashlight_energy(p.flashlight_energy)
		elif p.flashlight_mode in ["crank", "battery"]:
			var drain_speed: float = p.crank_battery_drain_speed if p.flashlight_mode == "crank" else p.battery_drain_speed
			p.flashlight_battery = max(0.0, p.flashlight_battery - drain_speed * delta)
			if p.flashlight_battery > 20.0:
				p.flashlight_energy = 2.0
			elif p.flashlight_battery > 0.0:
				var ratio: float = p.flashlight_battery / 20.0
				p.flashlight_energy = lerp(0.4, 1.8, ratio) * randf_range(0.85, 1.0)
			else:
				p.flashlight_energy = 0.15
			apply_flashlight_energy(p.flashlight_energy)
	else:
		apply_flashlight_energy(p.flashlight_energy)

	# Raycast to stop volumetric beam at walls, doors, obstacles, and other players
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
