class_name PlacedLantern
extends Area3D

## Deployable lit kerosene lantern placed on the floor by the Lantern role.
## Acts as a stationary 360-degree sanity ward for all nearby survivors.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const WARD_RADIUS: float = 6.5

var lantern_id: String = ""
var owner_peer_id: int = 1
var is_lit: bool = true

var _omni_light: OmniLight3D = null
var _flame_fx: Node3D = null
var _flicker_t: float = 0.0
var _haunt_phase: float = 0.0
var _base_energy: float = 2.0
var _base_color: Color = Color(1.0, 0.82, 0.52)
var _haunt_mult: float = 1.0


func setup(p_id: String, p_owner: int) -> void:
	lantern_id = p_id
	owner_peer_id = p_owner
	is_lit = true

	add_to_group("interactable")
	add_to_group("placed_lantern")
	set_meta("interactable", true)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	var col := CollisionShape3D.new()
	col.name = "LanternCollision"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.42, 0.56, 0.42)
	col.shape = bs
	col.position = Vector3(0.0, 0.28, 0.0)
	add_child(col)

	var model := ITEM_MODELS_SCRIPT.create_item("lantern", false, true)
	if model:
		model.name = "LanternMesh"
		var base_y: float = float(model.get_meta("base_bottom_y", -0.37))
		model.position = Vector3(0.0, -base_y, 0.0)
		_flame_fx = model.get_meta("flame_fx", null) as Node3D
		add_child(model)

	_omni_light = OmniLight3D.new()
	_omni_light.name = "PlacedLanternLight"
	_omni_light.position = Vector3(0.0, 0.22, 0.0)
	_omni_light.shadow_bias = 0.04
	_omni_light.shadow_normal_bias = 0.20
	_omni_light.light_color = Color(1.0, 0.82, 0.52)
	_omni_light.omni_range = 9.0
	_omni_light.omni_attenuation = 1.25
	_omni_light.light_energy = 2.0
	_omni_light.distance_fade_enabled = true
	_omni_light.distance_fade_begin = 18.0
	_omni_light.distance_fade_length = 8.0
	var is_mob := OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios")
	_omni_light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	_omni_light.shadow_enabled = not is_mob
	add_child(_omni_light)


func _process(delta: float) -> void:
	if not is_lit or _omni_light == null or not is_instance_valid(_omni_light):
		return
	_flicker_t += delta
	var organic: float = 1.0 + 0.065 * sin(_flicker_t * 6.3) + 0.035 * sin(_flicker_t * 14.7)

	var nearest_dist := INF
	var any_chasing := false
	if is_inside_tree():
		for node in get_tree().get_nodes_in_group("pontianak"):
			if not (node is Node3D) or not is_instance_valid(node):
				continue
			if node.get("is_active") == false:
				continue
			var d: float = global_position.distance_to((node as Node3D).global_position)
			if d < nearest_dist:
				nearest_dist = d
			if bool(node.get("is_chasing")) and d <= 20.0:
				any_chasing = true

	const HAUNT_RADIUS: float = 16.0
	var target_mult := 1.0
	var tint_blend := 0.0
	if any_chasing:
		var prox := clampf(1.0 - (nearest_dist / 20.0), 0.30, 1.0)
		_haunt_phase += delta * lerpf(9.5, 16.0, prox) * TAU
		var wave := 0.5 + 0.5 * sin(_haunt_phase)
		var stutter := 0.16 if fmod(_haunt_phase * 0.37, 1.0) > 0.70 else 1.0
		target_mult = clampf(lerpf(0.18, 0.82, wave) * stutter, 0.14, 0.90)
		tint_blend = clampf(0.45 + 0.35 * (1.0 - wave), 0.0, 0.80)
	elif nearest_dist <= HAUNT_RADIUS:
		var prox := clampf(1.0 - (nearest_dist / HAUNT_RADIUS), 0.0, 1.0)
		_haunt_phase += delta * lerpf(2.4, 5.8, prox) * TAU
		var pulse := 0.5 + 0.5 * sin(_haunt_phase)
		var dip := 0.38 if (prox > 0.35 and fmod(_haunt_phase * 0.23, 1.0) > 0.82) else 1.0
		target_mult = clampf(lerpf(lerpf(0.86, 0.30, prox), lerpf(0.98, 0.76, prox), pulse) * dip, 0.20, 1.0)
		tint_blend = prox * 0.45

	_haunt_mult = lerpf(_haunt_mult, target_mult, clampf(delta * 14.0, 0.0, 1.0))
	if _flame_fx and is_instance_valid(_flame_fx) and _flame_fx.has_method("set_haunt_intensity"):
		_flame_fx.call("set_haunt_intensity", clampf(1.0 - _haunt_mult, 0.0, 1.0))
	var flame_mult: float = 1.0
	if _flame_fx and is_instance_valid(_flame_fx) and _flame_fx.has_method("get_flicker_energy_mult"):
		flame_mult = float(_flame_fx.call("get_flicker_energy_mult"))
	_omni_light.light_energy = _base_energy * organic * flame_mult * _haunt_mult
	_omni_light.light_color = _base_color.lerp(Color(0.82, 0.54, 0.38), tint_blend)


func get_interact_prompt() -> String:
	return "Pick Up Kerosene Lantern"


func get_interact_prompt_for(actor: Node) -> String:
	if actor == null:
		return "Kerosene Lantern"
	if actor.get_multiplayer_authority() == owner_peer_id:
		return "Pick Up Kerosene Lantern"
	return "Teammate's Kerosene Lantern (Sanity Ward)"


func interact(actor: Node = null) -> void:
	if actor == null or not actor.is_multiplayer_authority():
		return
	if actor.get_multiplayer_authority() != owner_peer_id:
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Only the owner can pick up this lantern")
		return
	var scene := get_tree().current_scene
	if scene and scene.has_method("request_pickup_placed_lantern"):
		scene.request_pickup_placed_lantern(lantern_id, actor)
