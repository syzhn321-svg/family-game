class_name SanityPillsPickup
extends Area3D

## Physical Sanity Pills bottle pickup placed around the house.
## Grants +1 Sanity Pills to an alive player on interact and removes itself across all peers.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")

var _consumed: bool = false


func setup() -> void:
	add_to_group("interactable")
	add_to_group("sanity_pills_pickup")
	set_meta("interactable", true)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	var col := CollisionShape3D.new()
	col.name = "PickupCollision"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.42, 0.36, 0.42)
	col.shape = bs
	col.position = Vector3(0.0, 0.18, 0.0)
	add_child(col)

	var model := ITEM_MODELS_SCRIPT.build_sanity_pills()
	if model:
		model.name = "SanityPillsModel"
		model.scale = Vector3(1.35, 1.35, 1.35)
		model.rotation_degrees = Vector3(0.0, 28.0, 0.0)
		add_child(model)


func get_interact_prompt() -> String:
	return "Pick Up Sanity Pills"


func get_interact_prompt_for(actor: Node) -> String:
	if actor != null and actor.has_method("can_pickup_item") and not actor.can_pickup_item():
		return "Hands Full (Drop Item First)"
	return "Pick Up Sanity Pills"


func interact(actor: Node = null) -> void:
	if _consumed or actor == null or not actor.is_multiplayer_authority():
		return
	if actor.has_method("can_pickup_item") and not actor.can_pickup_item():
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Hands full (drop item first)")
		return
	var picked := false
	if actor.has_method("pickup_item"):
		picked = bool(actor.pickup_item("sanity_pills"))
	elif actor.has_method("pickup_sanity_pills"):
		picked = bool(actor.pickup_sanity_pills(1))
	if not picked:
		return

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
