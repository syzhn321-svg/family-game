class_name FlashlightPickup
extends Area3D

## Physical flashlight/lantern pickup placed inside a player's holding cell near their cellar door.
## Displays the exact flashlight variant (`normal`, `battery`, `crank`, `lantern`, `uv`),
## grants the light to the player on interact, and removes itself across all multiplayer peers.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")

var flashlight_mode: String = "normal"
var owner_peer_id: int = 1
var _consumed: bool = false


func setup(p_mode: String, p_owner_id: int) -> void:
	flashlight_mode = p_mode
	owner_peer_id = p_owner_id
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	# Generous pickup hitbox so looking down near the door always catches it easily
	var col := CollisionShape3D.new()
	col.name = "PickupCollision"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.50, 0.36, 0.50)
	col.shape = bs
	col.position = Vector3(0.0, 0.18, 0.0)
	add_child(col)

	# 3D flashlight / lantern mesh resting directly on the cellar floor
	var model := ITEM_MODELS_SCRIPT.create_item(flashlight_mode, false, false)
	if model:
		model.name = "PickupItemModel"
		if flashlight_mode == "lantern":
			model.position = Vector3(0.0, 0.39, 0.0)
			model.rotation_degrees = Vector3(0.0, 22.0, 0.0)
		else:
			model.position = Vector3(0.0, 0.036, 0.0)
			model.rotation_degrees = Vector3(0.0, 34.0, 0.0)
		add_child(model)

	# Subtle dim pickup glint matching each flashlight type so players can spot their light in Midnight mode
	var glint := OmniLight3D.new()
	glint.name = "PickupGlint"
	glint.position = Vector3(0.0, 0.24 if flashlight_mode == "lantern" else 0.16, 0.0)
	glint.omni_range = 1.45
	glint.omni_attenuation = 1.8
	glint.light_energy = 0.32
	glint.shadow_enabled = false
	match flashlight_mode.to_lower():
		"uv":
			glint.light_color = Color(0.68, 0.42, 1.0)
		"crank":
			glint.light_color = Color(1.0, 0.82, 0.38)
		"lantern":
			glint.light_color = Color(1.0, 0.72, 0.35)
		_:
			glint.light_color = Color(0.85, 0.92, 1.0)
	add_child(glint)


static func get_display_name(mode: String) -> String:
	match mode.to_lower():
		"crank":
			return "Hand-Crank Dynamo"
		"lantern":
			return "Kerosene Lantern"
		"uv":
			return "UV Blacklight"
		"battery":
			return "Battery Flashlight"
		_:
			return "Standard Torch"


func get_interact_prompt() -> String:
	return "Pick Up %s" % get_display_name(flashlight_mode)


func can_interact_with(actor: Node) -> bool:
	if _consumed or actor == null:
		return false
	if actor.get("has_flashlight") == true:
		return false
	if owner_peer_id > 0 and actor.get_multiplayer_authority() != owner_peer_id:
		return false
	return true


func get_interact_prompt_for(actor: Node) -> String:
	if not can_interact_with(actor):
		return ""
	return get_interact_prompt()


func interact(actor: Node = null) -> void:
	if not actor or not actor.is_multiplayer_authority() or not can_interact_with(actor):
		return
	if actor.has_method("pickup_flashlight"):
		actor.pickup_flashlight(flashlight_mode)

	var mp := get_tree().get_multiplayer()
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_consumed.rpc()
	else:
		_apply_consumed()


@rpc("any_peer", "call_local", "reliable")
func _rpc_consumed() -> void:
	_apply_consumed()


func _apply_consumed() -> void:
	if _consumed:
		return
	_consumed = true
	queue_free()
