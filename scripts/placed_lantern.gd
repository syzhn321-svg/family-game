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
		model.position = Vector3(0.0, 0.16, 0.0)
		add_child(model)

	_omni_light = OmniLight3D.new()
	_omni_light.name = "PlacedLanternLight"
	_omni_light.position = Vector3(0.0, 0.34, 0.0)
	_omni_light.light_color = Color(1.0, 0.82, 0.52)
	_omni_light.omni_range = 9.0
	_omni_light.omni_attenuation = 1.25
	_omni_light.light_energy = 2.0
	_omni_light.distance_fade_enabled = true
	_omni_light.distance_fade_begin = 18.0
	_omni_light.distance_fade_length = 8.0
	var is_mob := OS.get_name() in ["Android", "iOS"] or OS.has_feature("android") or OS.has_feature("ios")
	_omni_light.shadow_enabled = not is_mob
	add_child(_omni_light)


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
