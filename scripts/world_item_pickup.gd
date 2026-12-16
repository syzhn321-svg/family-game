class_name WorldItemPickup
extends Area3D

## Reusable multiplayer-synced Area3D pickup for keys, tools, and puzzle parts.
## Uses collision_layer = 4 (Areas only, no physical collision, no light emission).

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")

var item_id: String = ""
var display_name: String = "Item"
var _consumed: bool = false


func setup(p_item_id: String, p_display_name: String) -> void:
	item_id = p_item_id
	display_name = p_display_name if not p_display_name.is_empty() else p_item_id
	add_to_group("interactable")
	add_to_group("world_item_pickup")
	set_meta("interactable", true)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	var col := CollisionShape3D.new()
	col.name = "PickupCollision"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.48, 0.36, 0.48)
	col.shape = bs
	col.position = Vector3(0.0, 0.18, 0.0)
	add_child(col)

	var model := ITEM_MODELS_SCRIPT.create_item(p_item_id, false, false)
	if model:
		model.name = "ItemModel"
		var is_tool := p_item_id in ["bolt_cutter", "crowbar"]
		var sc := 1.15 if is_tool else 1.45
		model.scale = Vector3(sc, sc, sc)
		model.position = Vector3(0.0, 0.02, 0.0)
		model.rotation_degrees = Vector3(0.0, 26.0, 0.0)
		add_child(model)


func get_interact_prompt() -> String:
	return "Pick Up %s" % display_name


func get_interact_prompt_for(actor: Node) -> String:
	if actor != null and actor.has_method("can_pickup_item") and not actor.can_pickup_item():
		return "Hands Full (Drop Item First)"
	return "Pick Up %s" % display_name


func interact(actor: Node = null) -> void:
	if _consumed or actor == null or not actor.is_multiplayer_authority():
		return
	if actor.has_method("can_pickup_item") and not actor.can_pickup_item():
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Hands full (drop item first)")
		return
	if not actor.has_method("pickup_item"):
		return
	if not bool(actor.pickup_item(item_id)):
		return

	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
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
