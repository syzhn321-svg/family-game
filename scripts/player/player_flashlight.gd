extends RefCounted

## Handles player flashlight / lantern visibility, role profiles, energy,
## Pontianak haunt flicker (with crank stabilization), Battery High-Beam Overdrive,
## Kerosene Lantern sanity ward & placement, and UV Blacklight sweep / reveal cones.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const PROFILES := preload("res://scripts/flashlight_profiles.gd")

const LANTERN_QUICK_PLACE_HOLD: float = 0.65
const LANTERN_PREVIEW_MAX_RANGE: float = 2.6

var p: CharacterBody3D = null
var _haunt_flicker_phase: float = 0.0

var _lantern_preview_active: bool = false
var _lantern_preview_valid: bool = false
var _lantern_preview_pos: Vector3 = Vector3.ZERO
var _lantern_preview_node: Node3D = null
var _lantern_preview_mat_valid: StandardMaterial3D = null
var _lantern_preview_mat_invalid: StandardMaterial3D = null
var _lantern_quick_hold_armed: bool = false
var _lantern_quick_hold_time: float = 0.0


func _init(p_player: CharacterBody3D) -> void:
	p = p_player


func cleanup() -> void:
	cancel_lantern_placement_preview()
	_lantern_preview_mat_valid = null
	_lantern_preview_mat_invalid = null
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
		var lantern_was_vis: bool = p.lantern_light.visible
		p.lantern_light.visible = active and is_lantern
		if not lantern_was_vis and p.lantern_light.visible:
			if p.has_method("_sync_light_positions"):
				p._sync_light_positions()
			p.lantern_light.force_update_transform()
			# Force clean Positional Shadow Atlas slot re-allocation when lantern turns on alone
			p.lantern_light.shadow_enabled = false
			p.lantern_light.shadow_enabled = true
			apply_flashlight_energy(p.flashlight_energy)

	if p.torch_body:
		p.torch_body.visible = false

	if p.lantern_body:
		p.lantern_body.visible = false

	if p.lens_glow:
		p.lens_glow.visible = active and (not is_lantern) and (not is_fp_view)

	if p.beam_mesh:
		p.beam_mesh.visible = active and (not is_lantern) and (not is_fp_view)

	var is_lit: bool = active and (p.flashlight_energy > 0.05)
	if p.active_slot == p.HotbarSlot.FLASHLIGHT or p.flashlight_mode != "lantern":
		if p.fp_item_model and is_instance_valid(p.fp_item_model) and p.flashlight_mode == "lantern":
			ITEM_MODELS_SCRIPT.set_item_light_state(p.fp_item_model, is_lit, p.flashlight_mode)
		if p.retro_skeleton and is_instance_valid(p.retro_skeleton):
			if p.retro_skeleton.held_item_model and p.flashlight_mode == "lantern":
				ITEM_MODELS_SCRIPT.set_item_light_state(p.retro_skeleton.held_item_model, is_lit, p.flashlight_mode)
			if p.retro_skeleton.chest_light_model and p.flashlight_mode != "lantern":
				ITEM_MODELS_SCRIPT.set_item_light_state(p.retro_skeleton.chest_light_model, is_lit, p.flashlight_mode)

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
	var eff_energy: float = energy * p._haunt_light_mult * p._surge_light_mult
	var is_lit: bool = p.flashlight_is_on and p.flashlight_enabled_by_host and (eff_energy > 0.05)
	var active_model: Node3D = p.fp_item_model if (p.fp_item_model and is_instance_valid(p.fp_item_model)) else (p.retro_skeleton.held_item_model if (p.retro_skeleton and is_instance_valid(p.retro_skeleton) and p.retro_skeleton.held_item_model) else null)
	if p.flashlight_mode == "lantern" and active_model and is_instance_valid(active_model):
		var flame_fx = active_model.get_meta("flame_fx", null) if active_model.has_meta("flame_fx") else null
		if flame_fx and is_instance_valid(flame_fx):
			if flame_fx.has_method("set_haunt_intensity"):
				flame_fx.call("set_haunt_intensity", clampf(maxf(1.0 - p._haunt_light_mult, 1.0 - p._surge_light_mult), 0.0, 1.0))
			if is_lit and flame_fx.has_method("get_flicker_energy_mult"):
				eff_energy *= float(flame_fx.call("get_flicker_energy_mult"))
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

	if p.fp_item_model and is_instance_valid(p.fp_item_model) and p.flashlight_mode == "lantern":
		ITEM_MODELS_SCRIPT.set_item_light_state(p.fp_item_model, is_lit, p.flashlight_mode)
	if p.retro_skeleton and is_instance_valid(p.retro_skeleton):
		if p.retro_skeleton.held_item_model and p.flashlight_mode == "lantern":
			ITEM_MODELS_SCRIPT.set_item_light_state(p.retro_skeleton.held_item_model, is_lit, p.flashlight_mode)
		if p.retro_skeleton.chest_light_model and p.flashlight_mode != "lantern":
			ITEM_MODELS_SCRIPT.set_item_light_state(p.retro_skeleton.chest_light_model, is_lit, p.flashlight_mode)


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

	# Keep held lantern flame & world light smoothly synchronized every frame
	if p.flashlight_mode == "lantern" and p.flashlight_is_on and p.is_flashlight_slot_active():
		apply_flashlight_energy(p.flashlight_energy)


func toggle_flashlight(allow_auto_equip: bool = false) -> void:
	if p == null or not p.has_flashlight or not p.flashlight_enabled_by_host or p._hide_state == p.HideState.ENTERING or p._hide_state == p.HideState.EXITING:
		return
	if p.flashlight_mode == "lantern" and p.active_slot != p.HotbarSlot.FLASHLIGHT:
		if allow_auto_equip:
			p.flashlight_is_on = true
			p._prev_flashlight_on = true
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
			if _lantern_preview_active:
				confirm_lantern_placement()
			else:
				begin_lantern_placement_preview()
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
			pass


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


func is_lantern_placement_preview_active() -> bool:
	return _lantern_preview_active


func begin_lantern_placement_preview() -> void:
	if p == null or p.flashlight_mode != "lantern" or not p.has_flashlight:
		return
	if p.is_seated_in_car() or p.is_under_bed_hiding():
		p.show_hotbar_feedback("Cannot place lantern here")
		return
	_lantern_preview_active = true
	_lantern_quick_hold_armed = true
	_lantern_quick_hold_time = 0.0
	_ensure_lantern_preview_node()
	_refresh_lantern_preview_transform()
	p.show_hotbar_feedback("Hold to quick-place, or Tap/Click to confirm" if p._is_mobile_profile() else "Hold to quick-place, or Click to confirm", 2.0)


func cancel_lantern_placement_preview() -> void:
	var was_armed := _lantern_quick_hold_armed
	_lantern_preview_active = false
	_lantern_preview_valid = false
	_lantern_quick_hold_armed = false
	_lantern_quick_hold_time = 0.0
	if was_armed and p != null and is_instance_valid(p) and p.has_method("set_action_progress"):
		p.set_action_progress(false, 0.0)
	if _lantern_preview_node and is_instance_valid(_lantern_preview_node):
		if _lantern_preview_node.get_parent():
			_lantern_preview_node.get_parent().remove_child(_lantern_preview_node)
		_lantern_preview_node.queue_free()
	_lantern_preview_node = null


func confirm_lantern_placement() -> bool:
	if not _lantern_preview_active or p == null or not is_instance_valid(p):
		return false
	var target := _compute_lantern_placement_target()
	if not bool(target.get("valid", false)):
		p.show_hotbar_feedback("Cannot place lantern here", 1.4)
		return false
	var place_pos: Vector3 = target.get("pos", _lantern_preview_pos)
	cancel_lantern_placement_preview()
	var scene := p.get_tree().current_scene
	if scene and scene.has_method("request_place_lantern"):
		scene.request_place_lantern(place_pos, p)
		p._play_click_sfx()
		return true
	return false


func update_lantern_placement_preview(delta: float, sec_held: bool) -> void:
	if not _lantern_preview_active:
		return
	if p == null or not is_instance_valid(p) or p.flashlight_mode != "lantern" or not p.has_flashlight \
		or not p.is_flashlight_slot_active() or int(p.get("life_state")) != 0 \
		or p.is_seated_in_car() or p.is_under_bed_hiding():
		cancel_lantern_placement_preview()
		return

	_ensure_lantern_preview_node()
	_refresh_lantern_preview_transform()

	if _lantern_quick_hold_armed:
		if sec_held:
			_lantern_quick_hold_time += delta
			var prog := clampf(_lantern_quick_hold_time / LANTERN_QUICK_PLACE_HOLD, 0.0, 1.0)
			if p.has_method("set_action_progress"):
				p.set_action_progress(true, prog)
			if _lantern_quick_hold_time >= LANTERN_QUICK_PLACE_HOLD:
				if p.has_method("set_action_progress"):
					p.set_action_progress(false, 0.0)
				_lantern_quick_hold_armed = false
				_lantern_quick_hold_time = 0.0
				confirm_lantern_placement()
		else:
			_lantern_quick_hold_armed = false
			_lantern_quick_hold_time = 0.0
			if p.has_method("set_action_progress"):
				p.set_action_progress(false, 0.0)


func _ensure_lantern_preview_node() -> void:
	if p == null or not is_instance_valid(p) or not p.is_inside_tree():
		return
	if _lantern_preview_mat_valid == null:
		_lantern_preview_mat_valid = StandardMaterial3D.new()
		_lantern_preview_mat_valid.albedo_color = Color(0.22, 0.95, 0.45, 0.42)
		_lantern_preview_mat_valid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lantern_preview_mat_valid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lantern_preview_mat_valid.no_depth_test = false
		_lantern_preview_mat_valid.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _lantern_preview_mat_invalid == null:
		_lantern_preview_mat_invalid = StandardMaterial3D.new()
		_lantern_preview_mat_invalid.albedo_color = Color(0.95, 0.28, 0.24, 0.42)
		_lantern_preview_mat_invalid.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lantern_preview_mat_invalid.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lantern_preview_mat_invalid.no_depth_test = false
		_lantern_preview_mat_invalid.cull_mode = BaseMaterial3D.CULL_DISABLED

	if _lantern_preview_node == null or not is_instance_valid(_lantern_preview_node):
		var model := ITEM_MODELS_SCRIPT.create_item("lantern", false, false)
		if model == null:
			model = Node3D.new()
		model.name = "LanternPlacementPreview"
		var host: Node = p.get_tree().current_scene if p.get_tree().current_scene else p.get_parent()
		if host:
			host.add_child(model)
		_lantern_preview_node = model
		_apply_preview_material(_lantern_preview_mat_valid)


func _apply_preview_material(mat: StandardMaterial3D) -> void:
	if _lantern_preview_node == null or not is_instance_valid(_lantern_preview_node):
		return
	var stack: Array[Node] = [_lantern_preview_node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			(cur as MeshInstance3D).material_override = mat
			(cur as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ch in cur.get_children():
			stack.append(ch)


func _refresh_lantern_preview_transform() -> void:
	var target := _compute_lantern_placement_target()
	_lantern_preview_valid = bool(target.get("valid", false))
	_lantern_preview_pos = target.get("pos", _lantern_preview_pos)
	if _lantern_preview_node and is_instance_valid(_lantern_preview_node):
		var base_y: float = float(_lantern_preview_node.get_meta("base_bottom_y", -0.37))
		_lantern_preview_node.global_position = _lantern_preview_pos + Vector3(0.0, -base_y, 0.0)
		_lantern_preview_node.rotation = Vector3(0.0, p.rotation.y, 0.0)
		_apply_preview_material(_lantern_preview_mat_valid if _lantern_preview_valid else _lantern_preview_mat_invalid)


func _compute_lantern_placement_target() -> Dictionary:
	if p == null or not is_instance_valid(p):
		return {"valid": false, "pos": Vector3.ZERO}
	var fallback_pos: Vector3 = p.global_position + (-p.global_transform.basis.z * 0.95)
	var world_3d := p.get_world_3d()
	if world_3d == null or world_3d.direct_space_state == null:
		return {"valid": true, "pos": fallback_pos}
	var space := world_3d.direct_space_state
	var excl: Array[RID] = [p.get_rid()]
	var cam: Node3D = p.camera_3d if p.camera_3d else p
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_basis.z.normalized()
	var end_pt: Vector3 = origin + fwd * LANTERN_PREVIEW_MAX_RANGE

	var q_fwd := PhysicsRayQueryParameters3D.create(origin, end_pt, 1)
	q_fwd.exclude = excl
	var hit := space.intersect_ray(q_fwd)
	if not hit.is_empty():
		var nrm: Vector3 = hit.get("normal", Vector3.UP)
		var hpos: Vector3 = hit.get("position", fallback_pos)
		if nrm.y >= 0.72 and hpos.distance_to(p.global_position) <= 2.9:
			return {"valid": true, "pos": hpos}
		# Wall / steep surface: pull back along normal and drop down to floor/table
		var drop_start := hpos + nrm * 0.32 + Vector3(0.0, 0.12, 0.0)
		var q_down := PhysicsRayQueryParameters3D.create(drop_start, drop_start + Vector3(0.0, -2.0, 0.0), 1)
		q_down.exclude = excl
		var dhit := space.intersect_ray(q_down)
		if not dhit.is_empty():
			var dnrm: Vector3 = dhit.get("normal", Vector3.ZERO)
			var dpos: Vector3 = dhit.get("position", hpos)
			var hdist := Vector2(dpos.x - p.global_position.x, dpos.z - p.global_position.z).length()
			if dnrm.y >= 0.72 and hdist <= LANTERN_PREVIEW_MAX_RANGE:
				return {"valid": true, "pos": dpos}
		return {"valid": false, "pos": hpos + nrm * 0.25}

	# No forward hit: check chest forward ray so we never drop through walls, then raycast down
	var chest := p.global_position + Vector3(0.0, 1.1, 0.0)
	var flat_fwd := Vector3(-p.global_transform.basis.z.x, 0.0, -p.global_transform.basis.z.z).normalized()
	if flat_fwd.length_squared() < 0.01:
		flat_fwd = Vector3.FORWARD
	var chest_end := chest + flat_fwd * 1.25
	var q_chest := PhysicsRayQueryParameters3D.create(chest, chest_end, 1)
	q_chest.exclude = excl
	var chit := space.intersect_ray(q_chest)
	var drop_origin := chest_end
	if not chit.is_empty():
		var cnrm: Vector3 = chit.get("normal", Vector3.UP)
		drop_origin = (chit.get("position", chest_end) as Vector3) + cnrm * 0.28
	var q_floor := PhysicsRayQueryParameters3D.create(drop_origin, drop_origin + Vector3(0.0, -2.6, 0.0), 1)
	q_floor.exclude = excl
	var fhit := space.intersect_ray(q_floor)
	if not fhit.is_empty():
		var fnrm: Vector3 = fhit.get("normal", Vector3.ZERO)
		var fpos: Vector3 = fhit.get("position", fallback_pos)
		return {"valid": fnrm.y >= 0.72, "pos": fpos}
	return {"valid": false, "pos": fallback_pos}


func place_lantern_in_world() -> void:
	if p == null or p.flashlight_mode != "lantern" or not p.has_flashlight:
		return
	if p.is_seated_in_car() or p.is_under_bed_hiding():
		p.show_hotbar_feedback("Cannot place lantern here")
		return
	var target := _compute_lantern_placement_target()
	if not bool(target.get("valid", false)):
		p.show_hotbar_feedback("Cannot place lantern here", 1.4)
		return
	var place_pos: Vector3 = target.get("pos", p.global_position)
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


func get_lantern_ward_tier() -> int:
	if p == null or not p.is_inside_tree():
		return 0
	var prof: Dictionary = PROFILES.get_profile("lantern")
	var placed_r: float = float(prof.get("ward_radius", 6.5))
	var held_r: float = float(prof.get("held_ward_radius", 3.5))
	var my_pos: Vector3 = p.global_position
	for pl in p.get_tree().get_nodes_in_group("placed_lantern"):
		if pl is Node3D and is_instance_valid(pl) and bool(pl.get("is_lit")):
			if my_pos.distance_to((pl as Node3D).global_position) <= placed_r:
				return 2
	for other in p.get_tree().get_nodes_in_group("players"):
		if not (other is Node3D) or not is_instance_valid(other):
			continue
		if other.get("life_state") != null and int(other.get("life_state")) != 0:
			continue
		if str(other.get("flashlight_mode")) == "lantern" \
			and bool(other.get("has_flashlight")) \
			and bool(other.get("flashlight_is_on")) \
			and int(other.get("active_slot")) == 0:
			if my_pos.distance_to((other as Node3D).global_position) <= held_r:
				return 1
	return 0


func is_in_lantern_sanity_ward() -> bool:
	return get_lantern_ward_tier() > 0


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
