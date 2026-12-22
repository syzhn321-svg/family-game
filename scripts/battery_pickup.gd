class_name BatteryPickup
extends Area3D

## Spare AA battery pack pickup for the Battery Torch role.
## Auto-refills flashlight_battery without occupying the carried item slot.
## Strictly zero physics collision and zero light/emission.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const REFILL_AMOUNT: float = 45.0

var _consumed: bool = false


func setup() -> void:
	add_to_group("interactable")
	add_to_group("battery_pickup")
	set_meta("interactable", true)
	collision_layer = 4
	collision_mask = 0
	monitoring = false
	monitorable = true

	var col := CollisionShape3D.new()
	col.name = "PickupCollision"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.38, 0.28, 0.38)
	col.shape = bs
	col.position = Vector3(0.0, 0.14, 0.0)
	add_child(col)

	var model := ITEM_MODELS_SCRIPT.build_battery_pack()
	if model:
		model.name = "BatteryPackModel"
		model.rotation_degrees = Vector3(0.0, 22.0, 0.0)
		add_child(model)


func get_interact_prompt() -> String:
	return "Take Spare Batteries (+45%)"


func get_interact_prompt_for(actor: Node) -> String:
	if actor == null:
		return "Take Spare Batteries (+45%)"
	if str(actor.get("flashlight_mode")) != "battery":
		return "Spare Batteries (Battery Torch Only)"
	if float(actor.get("flashlight_battery")) >= 99.0:
		return "Spare Batteries (Battery Full)"
	return "Take Spare Batteries (+45%)"


func interact(actor: Node = null) -> void:
	if _consumed or actor == null or not actor.is_multiplayer_authority():
		return
	if str(actor.get("flashlight_mode")) != "battery":
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Only Battery Torch uses spare batteries")
		return
	if float(actor.get("flashlight_battery")) >= 99.0:
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Battery is already full")
		return
	var refilled := false
	if actor.has_method("refill_flashlight_battery"):
		refilled = bool(actor.refill_flashlight_battery(REFILL_AMOUNT))
	if not refilled:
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
