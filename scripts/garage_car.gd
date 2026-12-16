class_name GarageCar
extends Node3D

## Driveable Escape Car inside Roofed Garage (2015 Mitsubishi Lancer Evolution).
## Independent 3rd Escape Route:
## - Install Car Battery & Spark Plug under the opened Hood
## - Pour Petrol Can into rear-left Fuel Cap
## - Inflate all 4 flat tyres individually using reusable Air Gun (moderate noise)
## - Teammates (up to 3 passengers) can board passenger seats anytime before departure
## - Driver uses Car Key to start engine (moderate noise), drive across front yard,
##   smash open FrontMainGate (remaining open for stragglers), and escape down main road.

const CAR_GLTF_SCENE: PackedScene = preload("res://assets/2015_mitsubishi_lancer_evolution_final_edition/scene.gltf")
const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")

const CRANK_DURATION: float = 1.65
const REFUEL_DURATION: float = 3.0
const WHEEL_RADIUS: float = 0.33
const DOOR_OPEN_DEG: float = 64.0
const FUEL_FLAP_OPEN_DEG: float = -78.0
const CAR_PARK_POS := Vector3(43.9, 0.015, -10.2)

const DOOR_LABELS: Array[String] = [
	"Driver Door",
	"Front Passenger Door",
	"Rear Left Door",
	"Rear Right Door",
]

const SEAT_LOCAL_OFFSETS: Array[Vector3] = [
	Vector3(0.36, -0.68, -0.05),   # Slot 0: Driver (Front Right, RHD)
	Vector3(-0.36, -0.68, -0.05),  # Slot 1: Front Passenger (Front Left)
	Vector3(-0.36, -0.68, 0.62),   # Slot 2: Rear Left Passenger
	Vector3(0.36, -0.68, 0.62),    # Slot 3: Rear Right Passenger
]

const SEAT_EXIT_OFFSETS: Array[Vector3] = [
	Vector3(1.45, 0.0, -0.10),
	Vector3(-1.45, 0.0, -0.10),
	Vector3(-1.45, 0.0, 0.65),
	Vector3(1.45, 0.0, 0.65),
]

const WHEEL_NAMES: Array[String] = [
	"3DWheel Front L",
	"3DWheel Front R",
	"3DWheel Rear L",
	"3DWheel Rear R",
]

const WHEEL_LABELS: Array[String] = [
	"Front Left",
	"Front Right",
	"Rear Left",
	"Rear Right",
]

const DRIVE_WAYPOINTS: Array[Vector3] = [
	Vector3(43.9, 0.015, -10.2),
	Vector3(43.9, 0.015, -18.5),
	Vector3(35.0, 0.015, -21.5),
	Vector3(22.0, 0.015, -22.2),
	Vector3(16.0, 0.015, -23.5),
	Vector3(16.0, 0.015, -29.0),
	Vector3(16.0, 0.015, -125.0),
]


class CarInteractZone extends Area3D:
	var car_owner: GarageCar = null
	var zone_role: String = ""

	func can_interact_with(actor: Node) -> bool:
		if car_owner:
			return car_owner.can_interact_zone(zone_role, actor)
		return false

	func get_interact_prompt() -> String:
		if car_owner:
			return car_owner.get_prompt_for(zone_role, null)
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if car_owner:
			return car_owner.get_prompt_for(zone_role, actor)
		return ""

	func interact(actor: Node = null) -> void:
		if car_owner:
			car_owner.interact_zone(zone_role, actor)


var hood_open: bool = false
var fuel_flap_open: bool = false
var door_open: Array[bool] = [false, false, false, false]
var has_battery: bool = false
var has_spark_plug: bool = false
var has_fuel: bool = false
var tyres_inflated: Array[bool] = [false, false, false, false]
var seated_peers: Array[int] = [-1, -1, -1, -1]
var is_departing: bool = false

var _visual_root: Node3D = null
var _body_collider: StaticBody3D = null
var _body_col_shape: CollisionShape3D = null
var _hood_pivot: Node3D = null
var _hood_tween: Tween = null
var _door_pivots: Array[Node3D] = [null, null, null, null]
var _door_tweens: Array[Tween] = [null, null, null, null]
var _door_close_zones: Array[Area3D] = [null, null, null, null]
var _fuel_flap_pivot: Node3D = null
var _fuel_flap_tween: Tween = null
var _fuel_screw_cap: Node3D = null
var _wheel_nodes: Array[Node3D] = []
var _wheel_base_xforms: Array[Transform3D] = []
var _wheel_inflate_t: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _battery_vis: Node3D = null
var _spark_plug_vis: Node3D = null
var _headlights: Array[SpotLight3D] = []
var _taillight_mats: Array[StandardMaterial3D] = []
var _tyre_flat_mats: Array[ShaderMaterial] = []
var _hood_zone: Area3D = null
var _fuel_zone: Area3D = null
var _hl_mat: ShaderMaterial = null
var _hl_wheels: Array[Node3D] = []
var _hl_fuel: Node3D = null
var _hl_battery: Node3D = null
var _hl_spark_plug_well: Node3D = null

var _refuel_actor: Node3D = null
var _refuel_progress: float = 0.0
var _refuel_hud: CanvasLayer = null
var _refuel_bar: ProgressBar = null
var _refuel_label: Label = null

var _sfx_player: AudioStreamPlayer3D = null
var _sfx_pour_player: AudioStreamPlayer3D = null
var _sfx_wrench: AudioStreamWAV = null
var _sfx_air_gun: AudioStreamWAV = null
var _sfx_pour: AudioStreamWAV = null
var _sfx_engine: AudioStreamWAV = null
var _sfx_crash: AudioStreamWAV = null
var _sfx_door_open: AudioStreamWAV = null
var _sfx_door_close: AudioStreamWAV = null

var _depart_elapsed: float = 0.0
var _drive_dist: float = 0.0
var _wheel_roll_rad: float = 0.0
var _has_smashed_gate: bool = false
var _has_reached_road: bool = false
var _path_cum_dist: Array[float] = []
var _path_total_len: float = 0.0


func setup() -> void:
	_build_visual_car()
	_build_body_collider()
	_build_engine_bay_parts()
	_build_lights()
	_build_interact_zones()
	_build_tool_highlights()
	_build_audio()
	_precompute_drive_path()
	_apply_wheel_transforms()


func _build_visual_car() -> void:
	_visual_root = Node3D.new()
	_visual_root.name = "CarVisualRoot"
	_visual_root.scale = Vector3(100.0, 100.0, 100.0)
	_visual_root.rotation.y = PI
	add_child(_visual_root)

	if CAR_GLTF_SCENE:
		var inst := CAR_GLTF_SCENE.instantiate()
		inst.name = "LancerModel"
		_visual_root.add_child(inst)
		_bind_wheels_and_hood(inst)
		_apply_evo_customizations(inst)


func _bind_wheels_and_hood(model_root: Node) -> void:
	_wheel_nodes.clear()
	_wheel_base_xforms.clear()
	for w_name: String in WHEEL_NAMES:
		var found := model_root.find_child(w_name, true, false) as Node3D
		if found:
			_wheel_nodes.append(found)
			_wheel_base_xforms.append(found.transform)

	var hood_nodes: Array[Node3D] = []
	_collect_hood_nodes(model_root, hood_nodes)
	if not hood_nodes.is_empty():
		var hood_parent := hood_nodes[0].get_parent() as Node3D
		if hood_parent:
			_hood_pivot = Node3D.new()
			_hood_pivot.name = "HoodPivot"
			_hood_pivot.position = Vector3(0.0, 0.96, 0.92)
			hood_parent.add_child(_hood_pivot)
			var inv_pivot := _hood_pivot.transform.affine_inverse()
			for hn: Node3D in hood_nodes:
				var old_xf := hn.transform
				var old_parent := hn.get_parent()
				if old_parent:
					old_parent.remove_child(hn)
				_hood_pivot.add_child(hn)
				hn.transform = inv_pivot * old_xf


func _collect_hood_nodes(node: Node, out_list: Array[Node3D]) -> void:
	for child in node.get_children():
		if child is Node3D and str(child.name).contains("Hood0a_"):
			out_list.append(child as Node3D)
		elif child.get_child_count() > 0:
			_collect_hood_nodes(child, out_list)


func _build_body_collider() -> void:
	_body_collider = StaticBody3D.new()
	_body_collider.name = "CarBodyCollider"
	_body_collider.collision_layer = 1
	_body_collider.collision_mask = 0
	add_child(_body_collider)

	_body_col_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.86, 1.38, 4.30)
	_body_col_shape.shape = bs
	_body_col_shape.position = Vector3(0.0, 0.72, 0.0)
	_body_collider.add_child(_body_col_shape)


func _build_engine_bay_parts() -> void:
	var bay_root := Node3D.new()
	bay_root.name = "EngineBayInstalledParts"
	bay_root.position = Vector3(0.0, 0.70, -1.55)
	add_child(bay_root)

	_battery_vis = ITEM_MODELS_SCRIPT.create_item("car_battery", false, false)
	_battery_vis.name = "InstalledBatteryVisual"
	_battery_vis.position = Vector3(-0.34, 0.0, 0.05)
	_battery_vis.scale = Vector3(1.1, 1.1, 1.1)
	_battery_vis.visible = false
	bay_root.add_child(_battery_vis)

	_spark_plug_vis = ITEM_MODELS_SCRIPT.create_item("spark_plug", false, false)
	_spark_plug_vis.name = "InstalledSparkPlugVisual"
	_spark_plug_vis.position = Vector3(0.16, 0.04, -0.05)
	_spark_plug_vis.scale = Vector3(1.3, 1.3, 1.3)
	_spark_plug_vis.visible = false
	bay_root.add_child(_spark_plug_vis)


func _build_lights() -> void:
	_headlights.clear()
	for sx: float in [-0.66, 0.66]:
		var spot := SpotLight3D.new()
		spot.name = "CarHeadlight_%s" % ("L" if sx < 0.0 else "R")
		spot.position = Vector3(sx, 0.74, -2.18)
		spot.light_color = Color(1.0, 0.96, 0.86)
		spot.light_energy = 5.5
		spot.spot_range = 42.0
		spot.spot_angle = 44.0
		spot.shadow_enabled = false
		spot.visible = false
		add_child(spot)
		_headlights.append(spot)


func _build_interact_zones() -> void:
	# Hood latch edge + dedicated engine bay sockets (positioned so raised hood never blocks engine bay)
	_hood_zone = _add_zone("HoodZone", "hood", Vector3(0.0, 0.90, -1.78), Vector3(1.45, 0.56, 1.05))
	_add_zone("EngineBatteryZone", "engine_battery", Vector3(-0.34, 0.76, -1.55), Vector3(0.46, 0.44, 0.46))
	_add_zone("EngineSparkPlugZone", "engine_spark_plug", Vector3(0.16, 0.80, -1.55), Vector3(0.68, 0.36, 0.44))
	# Fuel cap zone (rear left fender)
	_fuel_zone = _add_zone("FuelCapZone", "fuel", Vector3(-0.94, 0.92, 1.48), Vector3(0.36, 0.40, 0.44))
	# 4 individual wheel zones (clear below door handles)
	var wheel_zone_pos: Array[Vector3] = [
		Vector3(-1.04, 0.34, -1.33),
		Vector3(1.04, 0.34, -1.33),
		Vector3(-1.04, 0.34, 1.31),
		Vector3(1.04, 0.34, 1.31),
	]
	for i: int in range(4):
		_add_zone("WheelZone_%d" % i, "wheel_%d" % i, wheel_zone_pos[i], Vector3(0.46, 0.66, 0.74))
	# Tight upper-door zones so boarding/door prompts never block tyres or fuel cap
	_add_zone("DriverDoorZone", "door_0", Vector3(0.95, 1.04, -0.22), Vector3(0.24, 0.48, 0.70))
	_add_zone("PassengerDoorZone_FL", "door_1", Vector3(-0.95, 1.04, -0.22), Vector3(0.24, 0.48, 0.70))
	_add_zone("PassengerDoorZone_RL", "door_2", Vector3(-0.95, 1.04, 0.50), Vector3(0.24, 0.48, 0.58))
	_add_zone("PassengerDoorZone_RR", "door_3", Vector3(0.95, 1.04, 0.50), Vector3(0.24, 0.48, 0.58))

	# Close zones aligned to each swung-open door panel (disabled while door is closed)
	_door_close_zones = [
		_add_zone("DoorCloseZone_0", "door_close_0", Vector3(1.31, 1.04, -0.55), Vector3(0.22, 0.54, 0.92)),
		_add_zone("DoorCloseZone_1", "door_close_1", Vector3(-1.31, 1.04, -0.55), Vector3(0.22, 0.54, 0.92)),
		_add_zone("DoorCloseZone_2", "door_close_2", Vector3(-1.24, 1.04, 0.49), Vector3(0.22, 0.54, 0.82)),
		_add_zone("DoorCloseZone_3", "door_close_3", Vector3(1.24, 1.04, 0.49), Vector3(0.22, 0.54, 0.82)),
	]
	_door_close_zones[0].rotation_degrees.y = DOOR_OPEN_DEG
	_door_close_zones[1].rotation_degrees.y = -DOOR_OPEN_DEG
	_door_close_zones[2].rotation_degrees.y = -DOOR_OPEN_DEG
	_door_close_zones[3].rotation_degrees.y = DOOR_OPEN_DEG
	for d_i: int in range(4):
		_door_close_zones[d_i].monitorable = door_open[d_i]


func _add_zone(z_name: String, role: String, pos: Vector3, sz: Vector3) -> Area3D:
	var zone := CarInteractZone.new()
	zone.name = z_name
	zone.car_owner = self
	zone.zone_role = role
	zone.position = pos
	zone.collision_layer = 4
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = true
	zone.add_to_group("interactable")
	zone.set_meta("interactable", true)
	add_child(zone)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	zone.add_child(col)
	return zone


func _build_audio() -> void:
	_sfx_wrench = _synth_clank()
	_sfx_air_gun = _synth_air_gun()
	_sfx_pour = _synth_pour_fuel()
	_sfx_engine = _synth_engine_roar()
	_sfx_crash = _synth_crash()
	_sfx_door_open = _synth_door_open()
	_sfx_door_close = _synth_door_close()

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "CarSfxPlayer"
	_sfx_player.position = Vector3(0.0, 0.85, -0.8)
	_sfx_player.unit_size = 7.0
	_sfx_player.max_distance = 45.0
	add_child(_sfx_player)

	_sfx_pour_player = AudioStreamPlayer3D.new()
	_sfx_pour_player.name = "CarPourSfxPlayer"
	_sfx_pour_player.position = Vector3(-0.94, 0.92, 1.48)
	_sfx_pour_player.unit_size = 5.0
	_sfx_pour_player.max_distance = 22.0
	add_child(_sfx_pour_player)


func _precompute_drive_path() -> void:
	_path_cum_dist.clear()
	_path_cum_dist.append(0.0)
	var acc := 0.0
	for i: int in range(1, DRIVE_WAYPOINTS.size()):
		acc += DRIVE_WAYPOINTS[i - 1].distance_to(DRIVE_WAYPOINTS[i])
		_path_cum_dist.append(acc)
	_path_total_len = acc


func is_repaired() -> bool:
	if not has_battery or not has_spark_plug or not has_fuel:
		return false
	for ok: bool in tyres_inflated:
		if not ok:
			return false
	return true


func get_flat_tyre_count() -> int:
	var cnt := 0
	for ok: bool in tyres_inflated:
		if not ok:
			cnt += 1
	return cnt


func get_passenger_count() -> int:
	var cnt := 0
	for i: int in range(1, 4):
		if seated_peers[i] > 0:
			cnt += 1
	return cnt


func get_seated_peer_ids() -> Array[int]:
	var ids: Array[int] = []
	for pid: int in seated_peers:
		if pid > 0 and not ids.has(pid):
			ids.append(pid)
	return ids


func get_seat_world_transform(slot: int) -> Transform3D:
	var idx := clampi(slot, 0, SEAT_LOCAL_OFFSETS.size() - 1)
	return global_transform * Transform3D(Basis.IDENTITY, SEAT_LOCAL_OFFSETS[idx])


func get_wheel_node_count() -> int:
	return _wheel_nodes.size()


func _normalize_zone_role(role: String) -> String:
	if role == "driver_door":
		return "door_0"
	if role == "passenger_door":
		return "door_1"
	return role


func can_interact_zone(role: String, _actor: Node) -> bool:
	if is_departing:
		return false
	var r := _normalize_zone_role(role)
	if r == "engine_battery":
		return hood_open and not has_battery
	if r == "engine_spark_plug":
		return hood_open and not has_spark_plug
	if r == "fuel":
		return true
	if r.begins_with("door_close_"):
		var d_idx := int(r.trim_prefix("door_close_"))
		return d_idx >= 0 and d_idx < 4 and door_open[d_idx]
	if r.begins_with("door_"):
		var d_idx := int(r.trim_prefix("door_"))
		return d_idx >= 0 and d_idx < 4
	if r.begins_with("wheel_"):
		var w_idx := int(r.trim_prefix("wheel_"))
		return w_idx >= 0 and w_idx < 4 and not tyres_inflated[w_idx]
	return true


func get_prompt_for(role: String, actor: Node) -> String:
	if is_departing:
		return ""
	var r := _normalize_zone_role(role)
	var carried := str(actor.get("carried_item_id")) if actor != null else ""

	if r == "hood":
		if not hood_open:
			return "Open Car Hood"
		if not has_battery and carried == "car_battery":
			return "Install Car Battery"
		if not has_spark_plug and carried == "spark_plug":
			return "Install Spark Plug"
		return "Close Car Hood"

	if r == "engine_battery":
		if has_battery or not hood_open:
			return ""
		if carried == "car_battery":
			return "Install Car Battery"
		return "Battery Bay (Needs Car Battery)"

	if r == "engine_spark_plug":
		if has_spark_plug or not hood_open:
			return ""
		if carried == "spark_plug":
			return "Install Spark Plug"
		return "Spark Plug Well (Needs Spark Plug)"

	if r == "fuel":
		if not fuel_flap_open:
			return "Open Fuel Flap"
		if not has_fuel and carried == "petrol_can":
			return "Hold to Pour Petrol"
		if not has_fuel:
			return "Close Fuel Flap (Needs Petrol Can)"
		return "Close Fuel Flap"

	if r.begins_with("wheel_"):
		var w_idx := int(r.trim_prefix("wheel_"))
		if w_idx < 0 or w_idx >= 4 or tyres_inflated[w_idx]:
			return ""
		if carried == "air_gun":
			return "Inflate %s Tyre (Air Gun)" % WHEEL_LABELS[w_idx]
		return "Flat %s Tyre (Needs Air Gun)" % WHEEL_LABELS[w_idx]

	if r.begins_with("door_close_"):
		var d_idx := int(r.trim_prefix("door_close_"))
		if d_idx < 0 or d_idx >= 4 or not door_open[d_idx]:
			return ""
		return "Close %s" % DOOR_LABELS[d_idx]

	if r.begins_with("door_"):
		var d_idx := int(r.trim_prefix("door_"))
		if d_idx < 0 or d_idx >= 4:
			return ""
		if not door_open[d_idx]:
			return "Open %s" % DOOR_LABELS[d_idx]
		if d_idx == 0:
			if is_repaired():
				if carried == "car_key":
					return "Start Car and Escape"
				return "Driver Seat (Needs Car Key)"
			return "Car Needs %s" % _get_missing_summary()
		if is_repaired() and carried == "car_key":
			return "Start Car and Escape"
		var free_slot := _find_free_passenger_slot()
		if free_slot != -1:
			return "Board Car (%d/3 Passengers)" % get_passenger_count()
		return "Car Passenger Seats Full"

	return ""


func _get_missing_summary() -> String:
	var missing: Array[String] = []
	if not has_battery:
		missing.append("Battery")
	if not has_spark_plug:
		missing.append("Spark Plug")
	if not has_fuel:
		missing.append("Petrol")
	var flats := get_flat_tyre_count()
	if flats > 0:
		missing.append("%d Tyre%s" % [flats, "s" if flats > 1 else ""])
	return ", ".join(missing)


func interact_zone(role: String, actor: Node) -> void:
	if is_departing or actor == null or not actor.is_multiplayer_authority():
		return
	var r := _normalize_zone_role(role)
	var carried := str(actor.get("carried_item_id"))
	var peer_id := _resolve_peer_id(actor)

	if r == "hood":
		if not hood_open:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			_sync_action("hood_open", -1, peer_id)
			return
		if not has_battery and carried == "car_battery":
			if actor.has_method("consume_carried_item"):
				actor.consume_carried_item()
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			if actor.has_method("show_hotbar_feedback"):
				actor.show_hotbar_feedback("Car Battery Installed")
			_sync_action("install_battery", -1, peer_id)
			return
		if not has_spark_plug and carried == "spark_plug":
			if actor.has_method("consume_carried_item"):
				actor.consume_carried_item()
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			if actor.has_method("show_hotbar_feedback"):
				actor.show_hotbar_feedback("Spark Plug Installed")
			_sync_action("install_spark_plug", -1, peer_id)
			return
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(false)
		_sync_action("hood_close", -1, peer_id)
		return

	if r == "engine_battery":
		if not hood_open or has_battery:
			return
		if carried == "car_battery":
			if actor.has_method("consume_carried_item"):
				actor.consume_carried_item()
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			if actor.has_method("show_hotbar_feedback"):
				actor.show_hotbar_feedback("Car Battery Installed")
			_sync_action("install_battery", -1, peer_id)
		else:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("Engine bay needs a Car Battery.")
		return

	if r == "engine_spark_plug":
		if not hood_open or has_spark_plug:
			return
		if carried == "spark_plug":
			if actor.has_method("consume_carried_item"):
				actor.consume_carried_item()
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			if actor.has_method("show_hotbar_feedback"):
				actor.show_hotbar_feedback("Spark Plug Installed")
			_sync_action("install_spark_plug", -1, peer_id)
		else:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("Spark plug well needs a Spark Plug.")
		return

	if r == "fuel":
		if not fuel_flap_open:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			_sync_action("fuel_flap_open", -1, peer_id)
			return
		if not has_fuel and carried == "petrol_can":
			_start_refuel(actor as Node3D)
			return
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(false)
		_sync_action("fuel_flap_close", -1, peer_id)
		return

	if r.begins_with("wheel_"):
		var w_idx := int(r.trim_prefix("wheel_"))
		if w_idx < 0 or w_idx >= 4 or tyres_inflated[w_idx]:
			return
		if carried == "air_gun":
			# Reusable tool: NOT consumed on use!
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			if actor.has_method("show_hotbar_feedback"):
				actor.show_hotbar_feedback("%s Tyre Inflated" % WHEEL_LABELS[w_idx])
			_add_actor_noise(actor, 0.55)
			_alert_enemy_to_noise(global_position, 0.85)
			_sync_action("inflate_wheel", w_idx, peer_id)
		else:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("Tyre is flat, needs the Air Gun.")
		return

	if r.begins_with("door_close_"):
		var d_idx := int(r.trim_prefix("door_close_"))
		if d_idx >= 0 and d_idx < 4 and door_open[d_idx]:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			_sync_action("door_close", d_idx, peer_id)
		return

	if r.begins_with("door_"):
		var d_idx := int(r.trim_prefix("door_"))
		if d_idx < 0 or d_idx >= 4:
			return
		if not door_open[d_idx]:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			_sync_action("door_open", d_idx, peer_id)
			return
		if is_repaired() and carried == "car_key":
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(false)
			_add_actor_noise(actor, 0.65)
			_alert_enemy_to_noise(global_position, 1.35)
			_sync_action("start_escape", 0, peer_id)
			return

		if d_idx == 0:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("Find the Car Key to start the engine." if is_repaired() else ("Car needs %s." % _get_missing_summary()))
			return

		var target_slot := d_idx if (d_idx >= 1 and d_idx <= 3 and seated_peers[d_idx] <= 0) else _find_free_passenger_slot()
		if target_slot != -1:
			_sync_action("board_passenger", target_slot, peer_id)
		elif actor.has_method("show_hint_notice"):
			actor.show_hint_notice("All passenger seats are full.")


func request_exit_seat(actor: Node) -> void:
	if is_departing or actor == null or not actor.is_multiplayer_authority():
		return
	var peer_id := _resolve_peer_id(actor)
	var slot := _find_peer_slot(peer_id)
	if slot >= 0:
		_sync_action("exit_seat", slot, peer_id)


func remove_peer_from_seat(peer_id: int) -> void:
	var slot := _find_peer_slot(peer_id)
	if slot >= 0:
		seated_peers[slot] = -1


func _find_free_passenger_slot() -> int:
	for s: int in range(1, 4):
		if seated_peers[s] <= 0:
			return s
	return -1


func _find_peer_slot(peer_id: int) -> int:
	for s: int in range(4):
		if seated_peers[s] == peer_id:
			return s
	return -1


func _resolve_peer_id(actor: Node) -> int:
	var auth := actor.get_multiplayer_authority()
	if auth > 0:
		return auth
	var nm_id := str(actor.name).to_int()
	return nm_id if nm_id > 0 else 1


func _find_player_by_peer_id(peer_id: int) -> Node3D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is Node3D and _resolve_peer_id(p) == peer_id:
			return p as Node3D
	return null


func _sync_action(action: String, idx: int, peer_id: int) -> void:
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_car_action.rpc(action, idx, peer_id)
	else:
		_apply_car_action(action, idx, peer_id)


@rpc("any_peer", "call_local", "reliable")
func _rpc_car_action(action: String, idx: int, peer_id: int) -> void:
	_apply_car_action(action, idx, peer_id)


func _apply_car_action(action: String, idx: int, peer_id: int) -> void:
	match action:
		"hood_open":
			_set_hood_open(true)
			_play_sfx(_sfx_wrench, 1.08)
		"hood_close":
			_set_hood_open(false)
			_play_sfx(_sfx_wrench, 0.85)
		"fuel_flap_open":
			_set_fuel_flap_open(true)
			_play_sfx(_sfx_door_open, 1.25)
		"fuel_flap_close":
			_set_fuel_flap_open(false)
			_play_sfx(_sfx_door_close, 1.35)
		"door_open":
			if idx >= 0 and idx < 4:
				_set_door_open(idx, true)
				_play_sfx(_sfx_door_open, randf_range(0.95, 1.05))
		"door_close":
			if idx >= 0 and idx < 4:
				_set_door_open(idx, false)
				_play_sfx(_sfx_door_close, randf_range(0.94, 1.06))
		"install_battery":
			has_battery = true
			if _battery_vis and is_instance_valid(_battery_vis):
				_battery_vis.visible = true
			_play_sfx(_sfx_wrench, 1.0)
		"install_spark_plug":
			has_spark_plug = true
			if _spark_plug_vis and is_instance_valid(_spark_plug_vis):
				_spark_plug_vis.visible = true
			_play_sfx(_sfx_wrench, 1.25)
		"fill_fuel":
			has_fuel = true
			_play_sfx(_sfx_wrench, 0.78)
		"inflate_wheel":
			if idx >= 0 and idx < 4 and not tyres_inflated[idx]:
				tyres_inflated[idx] = true
				_play_sfx(_sfx_air_gun, randf_range(0.95, 1.06))
				var tw := create_tween()
				tw.tween_method(func(val: float) -> void:
					_wheel_inflate_t[idx] = val
					_apply_wheel_transforms()
				, 0.0, 1.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"board_passenger":
			if is_departing or idx < 1 or idx >= 4 or seated_peers[idx] > 0:
				return
			remove_peer_from_seat(peer_id)
			seated_peers[idx] = peer_id
			var p_node := _find_player_by_peer_id(peer_id)
			if p_node and p_node.has_method("enter_car_seat"):
				p_node.enter_car_seat(self, idx)
			if door_open[idx]:
				_set_door_open(idx, false)
			_play_sfx(_sfx_door_close, 1.0)
		"exit_seat":
			if is_departing:
				return
			var slot := _find_peer_slot(peer_id)
			if slot >= 0:
				seated_peers[slot] = -1
				var p_node := _find_player_by_peer_id(peer_id)
				if p_node and p_node.has_method("exit_car_seat"):
					var exit_world := (global_transform * Transform3D(Basis.IDENTITY, SEAT_EXIT_OFFSETS[slot])).origin
					p_node.exit_car_seat(exit_world)
				if not door_open[slot]:
					_set_door_open(slot, true)
				_play_sfx(_sfx_door_open, 1.0)
		"start_escape":
			if is_departing or not is_repaired():
				return
			is_departing = true
			_depart_elapsed = 0.0
			_drive_dist = 0.0
			_has_smashed_gate = false
			_has_reached_road = false
			remove_peer_from_seat(peer_id)
			seated_peers[0] = peer_id
			var driver := _find_player_by_peer_id(peer_id)
			if driver and driver.has_method("enter_car_seat"):
				driver.enter_car_seat(self, 0)
			if hood_open:
				_set_hood_open(false)
			if fuel_flap_open:
				_set_fuel_flap_open(false)
			for d_i: int in range(4):
				if door_open[d_i]:
					_set_door_open(d_i, false)
			if _body_col_shape and is_instance_valid(_body_col_shape):
				_body_col_shape.disabled = true
			for spot: SpotLight3D in _headlights:
				if is_instance_valid(spot):
					spot.visible = true
			for t_mat: StandardMaterial3D in _taillight_mats:
				if is_instance_valid(t_mat):
					t_mat.emission_enabled = true
					t_mat.emission = Color(1.0, 0.08, 0.06)
					t_mat.emission_energy_multiplier = 2.8
			_play_sfx(_sfx_engine, 1.0)


func _set_hood_open(open_val: bool) -> void:
	hood_open = open_val
	if _hood_zone and is_instance_valid(_hood_zone):
		_hood_zone.position = Vector3(0.0, 1.48, -1.48) if open_val else Vector3(0.0, 0.90, -1.78)
	if not _hood_pivot or not is_instance_valid(_hood_pivot):
		return
	var target_x := -44.0 if open_val else 0.0
	if is_inside_tree():
		if _hood_tween and is_instance_valid(_hood_tween):
			_hood_tween.kill()
		_hood_tween = create_tween()
		_hood_tween.tween_property(_hood_pivot, "rotation_degrees:x", target_x, 0.42).set_trans(Tween.TRANS_BACK if open_val else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_hood_pivot.rotation_degrees.x = target_x


func _set_door_open(idx: int, open_val: bool) -> void:
	if idx < 0 or idx >= 4:
		return
	door_open[idx] = open_val
	if idx < _door_close_zones.size() and is_instance_valid(_door_close_zones[idx]):
		_door_close_zones[idx].monitorable = open_val
	var pivot := _door_pivots[idx] if idx < _door_pivots.size() else null
	if pivot == null or not is_instance_valid(pivot):
		return
	# Right-side doors (FR=0, RR=3) sit at GLTF -X and swing +Y; Left-side doors (FL=1, RL=2) sit at +X and swing -Y
	var sign_y := 1.0 if (idx == 0 or idx == 3) else -1.0
	var target_y := sign_y * DOOR_OPEN_DEG if open_val else 0.0
	if is_inside_tree():
		if idx < _door_tweens.size() and _door_tweens[idx] and is_instance_valid(_door_tweens[idx]):
			_door_tweens[idx].kill()
		var tw := create_tween()
		tw.tween_property(pivot, "rotation_degrees:y", target_y, 0.34).set_trans(Tween.TRANS_BACK if open_val else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if open_val else Tween.EASE_IN_OUT)
		_door_tweens[idx] = tw
	else:
		pivot.rotation_degrees.y = target_y


func _set_fuel_flap_open(open_val: bool) -> void:
	fuel_flap_open = open_val
	if not _fuel_flap_pivot or not is_instance_valid(_fuel_flap_pivot):
		return
	var target_y := FUEL_FLAP_OPEN_DEG if open_val else 0.0
	if is_inside_tree():
		if _fuel_flap_tween and is_instance_valid(_fuel_flap_tween):
			_fuel_flap_tween.kill()
		_fuel_flap_tween = create_tween()
		_fuel_flap_tween.tween_property(_fuel_flap_pivot, "rotation_degrees:y", target_y, 0.26).set_trans(Tween.TRANS_BACK if open_val else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		_fuel_flap_pivot.rotation_degrees.y = target_y


func _apply_wheel_transforms() -> void:
	var flat_sum := 0.0
	var count := mini(4, _wheel_nodes.size())
	for i: int in range(count):
		var wn := _wheel_nodes[i]
		if not is_instance_valid(wn):
			continue
		var base_xf := _wheel_base_xforms[i]
		var t_inf := clampf(_wheel_inflate_t[i], 0.0, 1.0)
		var flat_amt := 1.0 - t_inf
		flat_sum += flat_amt
		var roll_basis := Basis(Vector3.RIGHT, _wheel_roll_rad)
		var drop_y := -0.072 * flat_amt
		var side_sign := 1.0 if (i == 0 or i == 2) else -1.0
		var tilt_z := deg_to_rad(2.5 * side_sign * flat_amt)
		var rot_tilt := Basis(Vector3.FORWARD, tilt_z)
		wn.transform = Transform3D(rot_tilt * roll_basis * base_xf.basis, base_xf.origin + Vector3(0.0, drop_y, 0.0))
		if i < _tyre_flat_mats.size() and is_instance_valid(_tyre_flat_mats[i]):
			_tyre_flat_mats[i].set_shader_parameter("flat_amount", flat_amt)

	if count > 0 and _visual_root and is_instance_valid(_visual_root) and not is_departing:
		var avg_flat := flat_sum / float(count)
		_visual_root.position.y = -0.055 * avg_flat


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	_update_tool_highlights()
	_process_refuel(delta)
	if not is_departing or _has_reached_road:
		return
	_depart_elapsed += delta

	# Phase 1: Engine crank vibration before launching
	if _depart_elapsed < CRANK_DURATION:
		if _visual_root and is_instance_valid(_visual_root):
			_visual_root.position.y = sin(_depart_elapsed * 52.0) * 0.012
			_visual_root.rotation_degrees.z = sin(_depart_elapsed * 37.0) * 0.6
		return

	if _visual_root and is_instance_valid(_visual_root):
		_visual_root.position.y = 0.0
		_visual_root.rotation_degrees.z = 0.0

	var drive_t := _depart_elapsed - CRANK_DURATION
	var speed := lerpf(4.5, 13.0, clampf(drive_t / 1.8, 0.0, 1.0))
	if _has_smashed_gate:
		speed = lerpf(13.0, 24.0, clampf((drive_t - 3.0) / 1.8, 0.0, 1.0))

	var step_dist := speed * delta
	_drive_dist = minf(_drive_dist + step_dist, _path_total_len)
	_wheel_roll_rad += step_dist / WHEEL_RADIUS
	_apply_wheel_transforms()

	var sampled := _sample_drive_path(_drive_dist)
	global_position = sampled["pos"]
	var fwd: Vector3 = sampled["dir"]
	if fwd.length_squared() > 0.001:
		var target_yaw := atan2(-fwd.x, -fwd.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 9.0))

	if not _has_smashed_gate and global_position.z <= -24.8 and global_position.x <= 20.5:
		_trigger_front_gate_smash()

	if not _has_reached_road and (global_position.z <= -121.0 or _drive_dist >= _path_total_len - 0.5):
		_has_reached_road = true
		var scene := get_tree().current_scene
		if scene == null:
			scene = get_parent()
		if scene and scene.has_method("on_car_reached_main_road"):
			scene.on_car_reached_main_road(get_seated_peer_ids())


func _sample_drive_path(dist: float) -> Dictionary:
	if _path_cum_dist.size() < 2:
		return {"pos": CAR_PARK_POS, "dir": Vector3(0.0, 0.0, -1.0)}
	var clamped := clampf(dist, 0.0, _path_total_len)
	for i: int in range(1, _path_cum_dist.size()):
		if clamped <= _path_cum_dist[i] or i == _path_cum_dist.size() - 1:
			var seg_start := _path_cum_dist[i - 1]
			var seg_len := maxf(0.001, _path_cum_dist[i] - seg_start)
			var t := clampf((clamped - seg_start) / seg_len, 0.0, 1.0)
			var p0 := DRIVE_WAYPOINTS[i - 1]
			var p1 := DRIVE_WAYPOINTS[i]
			var dir := (p1 - p0).normalized()
			return {"pos": p0.lerp(p1, t), "dir": dir}
	return {"pos": DRIVE_WAYPOINTS[DRIVE_WAYPOINTS.size() - 1], "dir": Vector3(0.0, 0.0, -1.0)}


func _trigger_front_gate_smash() -> void:
	_has_smashed_gate = true
	_play_sfx(_sfx_crash, 0.92)
	var scene := get_tree().current_scene
	if scene == null:
		scene = get_parent()
	if scene:
		var gate := scene.get_node_or_null("FrontMainGate")
		if gate and gate.has_method("smash_open"):
			gate.smash_open()
		if scene.has_method("on_car_smashed_front_gate"):
			scene.on_car_smashed_front_gate(get_seated_peer_ids())
	_alert_enemy_to_noise(Vector3(16.0, 0.2, -26.0), 2.0)


func _add_actor_noise(actor: Node, amount: float) -> void:
	if actor.get("noise_impulse") != null and actor.get("noise_level") != null:
		actor.noise_impulse = clampf(float(actor.noise_impulse) + amount, 0.0, 1.0)
		actor.noise_level = clampf(float(actor.noise_level) + amount, 0.0, 1.0)


func _alert_enemy_to_noise(world_pos: Vector3, intensity: float) -> void:
	if not is_inside_tree():
		return
	for enemy in get_tree().get_nodes_in_group("pontianak"):
		if is_instance_valid(enemy) and enemy.has_method("alert_to_noise"):
			enemy.alert_to_noise(world_pos, intensity)
	for pocong in get_tree().get_nodes_in_group("pocong"):
		if is_instance_valid(pocong) and pocong.has_method("alert_to_noise"):
			pocong.alert_to_noise(world_pos, intensity)


func get_state_dict() -> Dictionary:
	return {
		"hood_open": hood_open,
		"fuel_flap_open": fuel_flap_open,
		"door_open": door_open.duplicate(),
		"has_battery": has_battery,
		"has_spark_plug": has_spark_plug,
		"has_fuel": has_fuel,
		"tyres_inflated": tyres_inflated.duplicate(),
		"seated_peers": seated_peers.duplicate(),
		"is_departing": is_departing,
	}


func apply_state_dict(d: Dictionary) -> void:
	hood_open = bool(d.get("hood_open", false))
	fuel_flap_open = bool(d.get("fuel_flap_open", false))
	var doors_arr: Array = d.get("door_open", [false, false, false, false])
	for i: int in range(mini(4, doors_arr.size())):
		door_open[i] = bool(doors_arr[i])
		_set_door_open(i, door_open[i])
	has_battery = bool(d.get("has_battery", false))
	has_spark_plug = bool(d.get("has_spark_plug", false))
	has_fuel = bool(d.get("has_fuel", false))
	var tyres_arr: Array = d.get("tyres_inflated", [false, false, false, false])
	for i: int in range(mini(4, tyres_arr.size())):
		tyres_inflated[i] = bool(tyres_arr[i])
		_wheel_inflate_t[i] = 1.0 if tyres_inflated[i] else 0.0
	var seats_arr: Array = d.get("seated_peers", [-1, -1, -1, -1])
	for i: int in range(mini(4, seats_arr.size())):
		seated_peers[i] = int(seats_arr[i])
	if _battery_vis and is_instance_valid(_battery_vis):
		_battery_vis.visible = has_battery
	if _spark_plug_vis and is_instance_valid(_spark_plug_vis):
		_spark_plug_vis.visible = has_spark_plug
	_set_hood_open(hood_open)
	_set_fuel_flap_open(fuel_flap_open)
	_apply_wheel_transforms()


func _play_sfx(stream: AudioStream, pitch: float) -> void:
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and stream:
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()


func _synth_clank() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.22
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := exp(-t * 20.0)
		var sig := (sin(TAU * 280.0 * t) * 0.55 + sin(TAU * 610.0 * t) * 0.35) * env * 0.45
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _synth_air_gun() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.55
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.5
		var hiss := sin(TAU * 1350.0 * t + sin(TAU * 18.0 * t) * 2.5) * 0.35
		var pulse := sin(TAU * 240.0 * t) * (0.5 + 0.5 * sin(TAU * 24.0 * t)) * 0.4
		var s := clampi(int((hiss + pulse) * env * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _synth_engine_roar() -> AudioStreamWAV:
	var rate := 22050
	var dur := 4.5
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var crank_mod := 0.55 if t < CRANK_DURATION else 1.0
		var freq := lerpf(58.0, 145.0, clampf((t - CRANK_DURATION) / 2.2, 0.0, 1.0)) if t >= CRANK_DURATION else (42.0 + 14.0 * sin(TAU * 6.5 * t))
		var env := minf(1.0, t * 4.0) * (1.0 - maxf(0.0, (t - 3.8) / 0.7)) * 0.42
		var sig := (sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.0 * t) * 0.3) * crank_mod * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _synth_crash() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.75
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := exp(-t * 7.5) * 0.7
		var sig := (sin(TAU * 92.0 * t) * 0.65 + sin(TAU * 235.0 * t + sin(TAU * 43.0 * t) * 3.0) * 0.45) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _synth_door_open() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.24
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var click := sin(TAU * 920.0 * t) * exp(-t * 55.0) * 0.45
		var clunk := sin(TAU * 220.0 * t) * exp(-maxf(0.0, t - 0.04) * 28.0) * (1.0 if t >= 0.04 else 0.0) * 0.38
		var s := clampi(int((click + clunk) * 0.55 * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _synth_door_close() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.28
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var thud := sin(TAU * 86.0 * t) * exp(-t * 22.0) * 0.72
		var latch := sin(TAU * 480.0 * t) * exp(-t * 44.0) * 0.25
		var s := clampi(int((thud + latch) * 0.65 * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _apply_evo_customizations(model_root: Node) -> void:
	_convert_interior_to_rhd(model_root)
	_rig_doors_and_fuel_flap(model_root)
	_swap_te37_rims()
	_bind_flat_tyre_shaders()
	_paint_spoiler_gloss_black(model_root)
	_mount_custom_plates(model_root)
	_bind_gltf_taillights(model_root)


func _convert_interior_to_rhd(model_root: Node) -> void:
	var interior_meshes: Array[MeshInstance3D] = []
	for substr: String in ["Interior_Geo_lodA", "InteriorTillingColourZone_Geo_lodA", "SeatBelt_Geo_lodA"]:
		_collect_meshes_matching(model_root, substr, interior_meshes)

	for mi: MeshInstance3D in interior_meshes:
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var arr_mesh := mi.mesh as ArrayMesh
		var new_mesh := ArrayMesh.new()
		for s: int in range(mi.mesh.get_surface_count()):
			var prim: Mesh.PrimitiveType = arr_mesh.surface_get_primitive_type(s) if arr_mesh != null else Mesh.PRIMITIVE_TRIANGLES
			var surf_fmt: int = arr_mesh.surface_get_format(s) if arr_mesh != null else 0
			var custom_fmt_mask: int = (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
				| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
				| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) \
				| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
			var custom_flags: int = surf_fmt & custom_fmt_mask
			var arrays := mi.mesh.surface_get_arrays(s)
			if arrays.size() <= Mesh.ARRAY_VERTEX:
				continue

			var verts_raw: Variant = arrays[Mesh.ARRAY_VERTEX]
			if not (verts_raw is PackedVector3Array):
				continue
			var verts: PackedVector3Array = verts_raw
			for i: int in range(verts.size()):
				var v := verts[i]
				v.x = -v.x
				verts[i] = v
			arrays[Mesh.ARRAY_VERTEX] = verts

			if arrays.size() > Mesh.ARRAY_NORMAL and arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
				var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
				for i: int in range(norms.size()):
					var n := norms[i]
					n.x = -n.x
					norms[i] = n
				arrays[Mesh.ARRAY_NORMAL] = norms

			if arrays.size() > Mesh.ARRAY_TANGENT and arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
				var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
				for i: int in range(0, tangents.size() - 3, 4):
					tangents[i] = -tangents[i]
					tangents[i + 3] = -tangents[i + 3]
				arrays[Mesh.ARRAY_TANGENT] = tangents

			if prim == Mesh.PRIMITIVE_TRIANGLES:
				var has_idx := arrays.size() > Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if has_idx else PackedInt32Array()
				if has_idx and indices.size() >= 3:
					for t: int in range(0, indices.size() - 2, 3):
						var tmp := indices[t + 1]
						indices[t + 1] = indices[t + 2]
						indices[t + 2] = tmp
					arrays[Mesh.ARRAY_INDEX] = indices
				else:
					_reverse_nonindexed_tri_arrays(arrays)

			new_mesh.add_surface_from_arrays(prim, arrays, [], {}, custom_flags)
			var surf_mat := mi.mesh.surface_get_material(s)
			if surf_mat != null and new_mesh.get_surface_count() > 0:
				new_mesh.surface_set_material(new_mesh.get_surface_count() - 1, surf_mat)

		if new_mesh.get_surface_count() > 0:
			mi.mesh = new_mesh


func _reverse_nonindexed_tri_arrays(arrays: Array) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var v_count := verts.size()
	for t: int in range(0, v_count - 2, 3):
		var v1 := verts[t + 1]
		verts[t + 1] = verts[t + 2]
		verts[t + 2] = v1
	arrays[Mesh.ARRAY_VERTEX] = verts

	for attr: int in [Mesh.ARRAY_NORMAL]:
		if arrays.size() > attr and arrays[attr] is PackedVector3Array:
			var arr3: PackedVector3Array = arrays[attr]
			for t: int in range(0, arr3.size() - 2, 3):
				var tmp3 := arr3[t + 1]
				arr3[t + 1] = arr3[t + 2]
				arr3[t + 2] = tmp3
			arrays[attr] = arr3

	for attr2: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if arrays.size() > attr2 and arrays[attr2] is PackedVector2Array:
			var arr2: PackedVector2Array = arrays[attr2]
			for t: int in range(0, arr2.size() - 2, 3):
				var tmp2 := arr2[t + 1]
				arr2[t + 1] = arr2[t + 2]
				arr2[t + 2] = tmp2
			arrays[attr2] = arr2

	if arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
		var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for t: int in range(0, cols.size() - 2, 3):
			var tmpc := cols[t + 1]
			cols[t + 1] = cols[t + 2]
			cols[t + 2] = tmpc
		arrays[Mesh.ARRAY_COLOR] = cols

	if arrays.size() > Mesh.ARRAY_TANGENT and arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
		var tans: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for t: int in range(0, int(tans.size() / 4) - 2, 3):
			var b1 := (t + 1) * 4
			var b2 := (t + 2) * 4
			for k: int in range(4):
				var tmpf := tans[b1 + k]
				tans[b1 + k] = tans[b2 + k]
				tans[b2 + k] = tmpf
		arrays[Mesh.ARRAY_TANGENT] = tans


func _rig_doors_and_fuel_flap(model_root: Node) -> void:
	var target_list: Array = []
	var stack: Array[Node] = [model_root]
	var body_parent: Node3D = null
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var kind := _classify_door_rig_mesh(str(cur.name))
			if kind != "":
				target_list.append({"mi": cur as MeshInstance3D, "kind": kind})
				if kind == "paint" and cur.get_parent() is Node3D:
					body_parent = cur.get_parent() as Node3D
		for ch in cur.get_children():
			stack.append(ch)

	if body_parent == null:
		return

	# 4 doors (0=FR Driver, 1=FL, 2=RL, 3=RR) + rear-left Fuel Flap in GLTF body_parent local space
	var p0 := Node3D.new()
	p0.name = "DoorPivot_0"
	p0.position = Vector3(-0.818, 0.430, 0.795)
	body_parent.add_child(p0)

	var p1 := Node3D.new()
	p1.name = "DoorPivot_1"
	p1.position = Vector3(0.818, 0.430, 0.795)
	body_parent.add_child(p1)

	var p2 := Node3D.new()
	p2.name = "DoorPivot_2"
	p2.position = Vector3(0.805, 0.470, -0.275)
	body_parent.add_child(p2)

	var p3 := Node3D.new()
	p3.name = "DoorPivot_3"
	p3.position = Vector3(-0.805, 0.470, -0.275)
	body_parent.add_child(p3)

	_door_pivots = [p0, p1, p2, p3]

	_fuel_flap_pivot = Node3D.new()
	_fuel_flap_pivot.name = "FuelFlapPivot"
	_fuel_flap_pivot.position = Vector3(0.862, 0.740, -1.390)
	body_parent.add_child(_fuel_flap_pivot)

	_build_fuel_pocket(body_parent)

	var pivots: Dictionary = {
		"door_0": p0,
		"door_1": p1,
		"door_2": p2,
		"door_3": p3,
		"fuel": _fuel_flap_pivot,
	}

	for entry: Variant in target_list:
		var d := entry as Dictionary
		_partition_mesh_to_pivots(d["mi"] as MeshInstance3D, str(d["kind"]), pivots)


func _classify_door_rig_mesh(nm: String) -> String:
	if nm.contains("Kit0_Paint") and nm.contains("PaintTNR"):
		return "paint"
	if nm.contains("Kit0_Coloured") and nm.contains("Coloured_Material1"):
		return "coloured"
	if nm.contains("Kit0_Coloured") and nm.contains("chrome_0"):
		return "chrome"
	if nm.contains("Kit0_Base"):
		return "base"
	if nm.contains("Kit0_Light"):
		return "light"
	if nm.contains("Kit0_WindowInside") and nm.contains("WindowFront"):
		return "window_in"
	if nm.contains("Kit0_Window_Geo_lodA") and nm.contains("Window_Material1"):
		return "window_out"
	if nm.contains("Interior_Geo_lodA") and nm.contains("InteriorA_Material1"):
		return "interior"
	return ""


func _build_fuel_pocket(body_parent: Node3D) -> void:
	var pocket := Node3D.new()
	pocket.name = "FuelPocketRoot"
	pocket.position = Vector3(0.842, 0.740, -1.484)
	body_parent.add_child(pocket)

	var mat_cavity := StandardMaterial3D.new()
	mat_cavity.albedo_color = Color(0.035, 0.036, 0.040)
	mat_cavity.roughness = 0.88
	mat_cavity.metallic = 0.05

	var mat_neck := StandardMaterial3D.new()
	mat_neck.albedo_color = Color(0.18, 0.19, 0.21)
	mat_neck.roughness = 0.42
	mat_neck.metallic = 0.75

	var mat_cap := StandardMaterial3D.new()
	mat_cap.albedo_color = Color(0.05, 0.05, 0.055)
	mat_cap.roughness = 0.65
	mat_cap.metallic = 0.10

	var back_bm := BoxMesh.new()
	back_bm.size = Vector3(0.06, 0.16, 0.21)
	back_bm.material = mat_cavity
	var back_mi := MeshInstance3D.new()
	back_mi.name = "FuelPocketBack"
	back_mi.mesh = back_bm
	back_mi.position = Vector3(-0.045, 0.0, 0.0)
	back_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pocket.add_child(back_mi)

	var neck_cm := CylinderMesh.new()
	neck_cm.top_radius = 0.036
	neck_cm.bottom_radius = 0.036
	neck_cm.height = 0.055
	neck_cm.radial_segments = 18
	neck_cm.material = mat_neck
	var neck_mi := MeshInstance3D.new()
	neck_mi.name = "FuelFillerNeck"
	neck_mi.mesh = neck_cm
	neck_mi.rotation_degrees.z = 90.0
	neck_mi.position = Vector3(-0.025, 0.0, 0.0)
	neck_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pocket.add_child(neck_mi)

	_fuel_screw_cap = Node3D.new()
	_fuel_screw_cap.name = "FuelScrewCap"
	_fuel_screw_cap.position = Vector3(-0.004, 0.0, 0.0)
	pocket.add_child(_fuel_screw_cap)

	var cap_cm := CylinderMesh.new()
	cap_cm.top_radius = 0.038
	cap_cm.bottom_radius = 0.038
	cap_cm.height = 0.020
	cap_cm.radial_segments = 18
	cap_cm.material = mat_cap
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = cap_cm
	cap_mi.rotation_degrees.z = 90.0
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fuel_screw_cap.add_child(cap_mi)

	var grip_bm := BoxMesh.new()
	grip_bm.size = Vector3(0.014, 0.055, 0.014)
	grip_bm.material = mat_cap
	var grip_mi := MeshInstance3D.new()
	grip_mi.mesh = grip_bm
	grip_mi.position = Vector3(0.010, 0.0, 0.0)
	grip_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fuel_screw_cap.add_child(grip_mi)


func _partition_mesh_to_pivots(mi: MeshInstance3D, mesh_kind: String, pivots: Dictionary) -> void:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return
	var arr_mesh := mi.mesh as ArrayMesh
	var custom_fmt_mask: int = (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) \
		| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) \
		| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) \
		| (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)

	var body_mesh := ArrayMesh.new()
	var moved_any := false

	for s: int in range(mi.mesh.get_surface_count()):
		var prim: Mesh.PrimitiveType = arr_mesh.surface_get_primitive_type(s) if arr_mesh != null else Mesh.PRIMITIVE_TRIANGLES
		var surf_fmt: int = arr_mesh.surface_get_format(s) if arr_mesh != null else 0
		var custom_flags: int = surf_fmt & custom_fmt_mask
		var surf_mat := mi.mesh.surface_get_material(s)
		var override_mat := mi.get_surface_override_material(s)
		var arrays := mi.mesh.surface_get_arrays(s)

		var can_split := prim == Mesh.PRIMITIVE_TRIANGLES \
			and arrays.size() > Mesh.ARRAY_INDEX \
			and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array \
			and arrays[Mesh.ARRAY_INDEX] is PackedInt32Array
		if not can_split:
			body_mesh.add_surface_from_arrays(prim, arrays, [], {}, custom_flags)
			if surf_mat != null and body_mesh.get_surface_count() > 0:
				body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, surf_mat)
			continue

		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var v_count := verts.size()
		if v_count == 0 or indices.size() < 3:
			body_mesh.add_surface_from_arrays(prim, arrays, [], {}, custom_flags)
			if surf_mat != null and body_mesh.get_surface_count() > 0:
				body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, surf_mat)
			continue

		# Pure index connectivity (never weld vertices by distance so door cards & panels stay independent)
		var uf := PackedInt32Array()
		uf.resize(v_count)
		for i: int in range(v_count):
			uf[i] = i
		for t: int in range(0, indices.size() - 2, 3):
			var i0 := indices[t]
			var i1 := indices[t + 1]
			var i2 := indices[t + 2]
			_uf_union(uf, i0, i1)
			_uf_union(uf, i1, i2)

		var comp_stats: Dictionary = {}
		for i: int in range(v_count):
			var r := _uf_find(uf, i)
			var v := verts[i]
			if not comp_stats.has(r):
				comp_stats[r] = [v.x, v.x, v.y, v.y, v.z, v.z, 1]
			else:
				var st_arr: Array = comp_stats[r]
				st_arr[0] = minf(float(st_arr[0]), v.x)
				st_arr[1] = maxf(float(st_arr[1]), v.x)
				st_arr[2] = minf(float(st_arr[2]), v.y)
				st_arr[3] = maxf(float(st_arr[3]), v.y)
				st_arr[4] = minf(float(st_arr[4]), v.z)
				st_arr[5] = maxf(float(st_arr[5]), v.z)
				st_arr[6] = int(st_arr[6]) + 1

		var comp_tag: Dictionary = {}
		for r_key: Variant in comp_stats.keys():
			var r_id := int(r_key)
			var st_arr: Array = comp_stats[r_id]
			comp_tag[r_id] = _classify_door_island(
				mesh_kind,
				float(st_arr[0]), float(st_arr[1]),
				float(st_arr[2]), float(st_arr[3]),
				float(st_arr[4]), float(st_arr[5]),
				int(st_arr[6])
			)

		var buckets: Dictionary = {
			"body": PackedInt32Array(),
			"door_0": PackedInt32Array(),
			"door_1": PackedInt32Array(),
			"door_2": PackedInt32Array(),
			"door_3": PackedInt32Array(),
			"fuel": PackedInt32Array(),
		}
		for t: int in range(0, indices.size() - 2, 3):
			var i0 := indices[t]
			var i1 := indices[t + 1]
			var i2 := indices[t + 2]
			var tag := str(comp_tag.get(_uf_find(uf, i0), "body"))
			var b_arr: PackedInt32Array = buckets[tag]
			b_arr.append(i0)
			b_arr.append(i1)
			b_arr.append(i2)
			buckets[tag] = b_arr

		var has_moving := false
		for mv_tag: String in ["door_0", "door_1", "door_2", "door_3", "fuel"]:
			if (buckets[mv_tag] as PackedInt32Array).size() > 0:
				has_moving = true
				moved_any = true
				break

		if not has_moving:
			body_mesh.add_surface_from_arrays(prim, arrays, [], {}, custom_flags)
			if surf_mat != null and body_mesh.get_surface_count() > 0:
				body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, surf_mat)
			continue

		var body_tris: PackedInt32Array = buckets["body"]
		if body_tris.size() > 0:
			var body_arrays := arrays.duplicate()
			body_arrays[Mesh.ARRAY_INDEX] = body_tris
			body_mesh.add_surface_from_arrays(prim, body_arrays, [], {}, custom_flags)
			if surf_mat != null and body_mesh.get_surface_count() > 0:
				body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, surf_mat)

		for mv_tag: String in ["door_0", "door_1", "door_2", "door_3", "fuel"]:
			var mv_tris: PackedInt32Array = buckets[mv_tag]
			if mv_tris.is_empty():
				continue
			var pivot := pivots[mv_tag] as Node3D
			var sub_mesh := _extract_submesh_for_pivot(arrays, mv_tris, pivot.position, prim, custom_flags, surf_mat)
			if sub_mesh and sub_mesh.get_surface_count() > 0:
				var sub_mi := MeshInstance3D.new()
				sub_mi.name = "%s_%s" % [mv_tag, mesh_kind]
				sub_mi.mesh = sub_mesh
				if override_mat != null:
					sub_mi.set_surface_override_material(0, override_mat)
				pivot.add_child(sub_mi)

	if moved_any and body_mesh.get_surface_count() > 0:
		mi.mesh = body_mesh
	elif moved_any and body_mesh.get_surface_count() == 0:
		mi.visible = false


func _classify_door_island(mesh_kind: String, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, v_cnt: int) -> String:
	if mesh_kind == "paint" and x0 > 0.78 and y0 > 0.65 and y1 < 0.83 and z0 > -1.60 and z1 < -1.37:
		return "fuel"
	if not (x0 > 0.50 or x1 < -0.50):
		return "body"

	var is_left := x0 > 0.50
	var ax0 := minf(absf(x0), absf(x1))
	var ax1 := maxf(absf(x0), absf(x1))
	var in_front := (z0 >= -0.370 and z1 <= 0.840)
	var in_rear := (z0 >= -1.330 and z1 <= -0.255)
	if in_front and in_rear:
		return "body"

	if mesh_kind == "interior":
		if not (ax0 >= 0.648 or (ax1 >= 0.735 and y1 >= 1.10)):
			return "body"
	else:
		if mesh_kind in ["paint", "coloured"] and y1 < 0.25 and v_cnt < 100:
			return "body"
		if mesh_kind == "coloured" and z0 >= 0.74 and ax1 < 0.84:
			in_front = false
		if mesh_kind == "paint" and z0 >= 0.75 and y1 < 0.66:
			in_front = false
		if mesh_kind == "coloured" and ax1 < 0.66 and y1 < 0.70:
			return "body"

	if in_front:
		return "door_1" if is_left else "door_0"
	if in_rear:
		return "door_2" if is_left else "door_3"
	return "body"


func _extract_submesh_for_pivot(orig_arrays: Array, tri_indices: PackedInt32Array, pivot_pos: Vector3, prim: Mesh.PrimitiveType, custom_flags: int, surf_mat: Material) -> ArrayMesh:
	var orig_verts: PackedVector3Array = orig_arrays[Mesh.ARRAY_VERTEX]
	var orig_v_count := orig_verts.size()
	var old_to_new: Dictionary = {}
	var used_old: PackedInt32Array = PackedInt32Array()
	var new_indices: PackedInt32Array = PackedInt32Array()
	new_indices.resize(tri_indices.size())

	for k: int in range(tri_indices.size()):
		var old_idx := tri_indices[k]
		if old_to_new.has(old_idx):
			new_indices[k] = int(old_to_new[old_idx])
		else:
			var new_idx := used_old.size()
			old_to_new[old_idx] = new_idx
			used_old.append(old_idx)
			new_indices[k] = new_idx

	var new_v_count := used_old.size()
	if new_v_count == 0:
		return null

	var out_arrays: Array = []
	out_arrays.resize(Mesh.ARRAY_MAX)

	var out_verts := PackedVector3Array()
	out_verts.resize(new_v_count)
	for ni: int in range(new_v_count):
		out_verts[ni] = orig_verts[used_old[ni]] - pivot_pos
	out_arrays[Mesh.ARRAY_VERTEX] = out_verts

	if orig_arrays.size() > Mesh.ARRAY_NORMAL and orig_arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		var orig_n: PackedVector3Array = orig_arrays[Mesh.ARRAY_NORMAL]
		var out_n := PackedVector3Array()
		out_n.resize(new_v_count)
		for ni: int in range(new_v_count):
			out_n[ni] = orig_n[used_old[ni]]
		out_arrays[Mesh.ARRAY_NORMAL] = out_n

	if orig_arrays.size() > Mesh.ARRAY_TANGENT and orig_arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
		var orig_t: PackedFloat32Array = orig_arrays[Mesh.ARRAY_TANGENT]
		var out_t := PackedFloat32Array()
		out_t.resize(new_v_count * 4)
		for ni: int in range(new_v_count):
			var ob := used_old[ni] * 4
			var nb := ni * 4
			for c: int in range(4):
				out_t[nb + c] = orig_t[ob + c]
		out_arrays[Mesh.ARRAY_TANGENT] = out_t

	if orig_arrays.size() > Mesh.ARRAY_COLOR and orig_arrays[Mesh.ARRAY_COLOR] is PackedColorArray:
		var orig_c: PackedColorArray = orig_arrays[Mesh.ARRAY_COLOR]
		var out_c := PackedColorArray()
		out_c.resize(new_v_count)
		for ni: int in range(new_v_count):
			out_c[ni] = orig_c[used_old[ni]]
		out_arrays[Mesh.ARRAY_COLOR] = out_c

	for uv_slot: int in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		if orig_arrays.size() > uv_slot and orig_arrays[uv_slot] is PackedVector2Array:
			var orig_uv: PackedVector2Array = orig_arrays[uv_slot]
			var out_uv := PackedVector2Array()
			out_uv.resize(new_v_count)
			for ni: int in range(new_v_count):
				out_uv[ni] = orig_uv[used_old[ni]]
			out_arrays[uv_slot] = out_uv

	for c_slot: int in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
		if orig_arrays.size() <= c_slot or orig_arrays[c_slot] == null:
			continue
		if orig_arrays[c_slot] is PackedFloat32Array:
			var orig_cf: PackedFloat32Array = orig_arrays[c_slot]
			var stride := maxi(1, int(orig_cf.size() / orig_v_count))
			var out_cf := PackedFloat32Array()
			out_cf.resize(new_v_count * stride)
			for ni: int in range(new_v_count):
				var ob := used_old[ni] * stride
				var nb := ni * stride
				for k_s: int in range(stride):
					out_cf[nb + k_s] = orig_cf[ob + k_s]
			out_arrays[c_slot] = out_cf
		elif orig_arrays[c_slot] is PackedByteArray:
			var orig_cb: PackedByteArray = orig_arrays[c_slot]
			var stride := maxi(1, int(orig_cb.size() / orig_v_count))
			var out_cb := PackedByteArray()
			out_cb.resize(new_v_count * stride)
			for ni: int in range(new_v_count):
				var ob := used_old[ni] * stride
				var nb := ni * stride
				for k_s: int in range(stride):
					out_cb[nb + k_s] = orig_cb[ob + k_s]
			out_arrays[c_slot] = out_cb

	out_arrays[Mesh.ARRAY_INDEX] = new_indices

	var sub_mesh := ArrayMesh.new()
	sub_mesh.add_surface_from_arrays(prim, out_arrays, [], {}, custom_flags)
	if surf_mat != null and sub_mesh.get_surface_count() > 0:
		sub_mesh.surface_set_material(0, surf_mat)
	return sub_mesh


func _bind_flat_tyre_shaders() -> void:
	_tyre_flat_mats.clear()
	var sh := _get_flat_tyre_shader()
	for i: int in range(mini(4, _wheel_nodes.size())):
		var wn := _wheel_nodes[i]
		var tyre_mi: MeshInstance3D = null
		var stack: Array[Node] = [wn]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is MeshInstance3D and str(cur.name).contains("polySurface"):
				tyre_mi = cur as MeshInstance3D
				break
			for ch in cur.get_children():
				stack.append(ch)
		if tyre_mi and tyre_mi.mesh:
			var orig_mat := tyre_mi.get_active_material(0)
			var sm := ShaderMaterial.new()
			sm.shader = sh
			sm.set_shader_parameter("tyre_center", tyre_mi.mesh.get_aabb().get_center())
			sm.set_shader_parameter("flat_amount", 1.0 - clampf(_wheel_inflate_t[i], 0.0, 1.0))
			if orig_mat is BaseMaterial3D:
				var bm := orig_mat as BaseMaterial3D
				sm.set_shader_parameter("albedo_col", bm.albedo_color)
				sm.set_shader_parameter("roughness_val", bm.roughness)
				if bm.albedo_texture:
					sm.set_shader_parameter("use_tex", true)
					sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
			tyre_mi.set_surface_override_material(0, sm)
			_tyre_flat_mats.append(sm)
		else:
			_tyre_flat_mats.append(null)


func _get_flat_tyre_shader() -> Shader:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
uniform sampler2D albedo_tex : source_color;
uniform bool use_tex = false;
uniform vec4 albedo_col : source_color = vec4(0.16, 0.16, 0.17, 1.0);
uniform float roughness_val = 0.55;
uniform vec3 tyre_center = vec3(0.0);
uniform float flat_amount = 1.0;

void vertex() {
	vec3 rel = VERTEX - tyre_center;
	float bottom_t = clamp((-rel.y - 0.02) / 0.30, 0.0, 1.0);
	float t2 = bottom_t * bottom_t;
	float bulge = sin(bottom_t * 3.14159265) * 0.75 + t2 * 0.45;
	VERTEX.y += flat_amount * 0.105 * t2;
	VERTEX.x += sign(rel.x) * flat_amount * 0.072 * bulge;
	VERTEX.z += sign(rel.z) * flat_amount * 0.032 * t2;
}

void fragment() {
	vec3 col = use_tex ? texture(albedo_tex, UV).rgb * albedo_col.rgb : albedo_col.rgb;
	ALBEDO = col;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
}
"""
	return sh


func _build_tool_highlights() -> void:
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled;
void fragment() {
	float fres = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.8);
	float pulse = 0.65 + 0.35 * sin(TIME * 4.8);
	ALBEDO = vec3(1.0, 0.12, 0.08);
	ALPHA = (0.20 + 0.52 * fres) * pulse;
}
"""
	_hl_mat = ShaderMaterial.new()
	_hl_mat.shader = sh

	# 1. Flat tyre ring highlights on each wheel
	_hl_wheels.clear()
	var wheel_hl_mesh := _build_hollow_ring_mesh(0.215, 0.336, -0.132, 0.132, 28, _hl_mat)
	for wn: Node3D in _wheel_nodes:
		if not is_instance_valid(wn):
			continue
		var hl := MeshInstance3D.new()
		hl.name = "Highlight_Wheel"
		hl.mesh = wheel_hl_mesh
		hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hl.visible = false
		wn.add_child(hl)
		_hl_wheels.append(hl)

	# 2. Fuel cap highlight (flap + nozzle cap cylinder)
	_hl_fuel = Node3D.new()
	_hl_fuel.name = "Highlight_FuelCap"
	_hl_fuel.position = Vector3(-0.88, 0.92, 1.48)
	_hl_fuel.visible = false
	add_child(_hl_fuel)
	var flap_bm := BoxMesh.new()
	flap_bm.size = Vector3(0.04, 0.17, 0.19)
	flap_bm.material = _hl_mat
	var flap_mi := MeshInstance3D.new()
	flap_mi.mesh = flap_bm
	flap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hl_fuel.add_child(flap_mi)
	var cap_cm := CylinderMesh.new()
	cap_cm.top_radius = 0.045
	cap_cm.bottom_radius = 0.045
	cap_cm.height = 0.055
	cap_cm.material = _hl_mat
	var cap_mi := MeshInstance3D.new()
	cap_mi.mesh = cap_cm
	cap_mi.rotation_degrees.z = 90.0
	cap_mi.position = Vector3(-0.03, 0.0, 0.0)
	cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hl_fuel.add_child(cap_mi)

	# 3. Battery silhouette highlight in engine bay
	_hl_battery = Node3D.new()
	_hl_battery.name = "Highlight_Battery"
	_hl_battery.position = Vector3(-0.34, 0.70, -1.55)
	_hl_battery.visible = false
	add_child(_hl_battery)
	var bat_bm := BoxMesh.new()
	bat_bm.size = Vector3(0.24, 0.16, 0.16)
	bat_bm.material = _hl_mat
	var bat_mi := MeshInstance3D.new()
	bat_mi.mesh = bat_bm
	bat_mi.position = Vector3(0.0, 0.08, 0.0)
	bat_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hl_battery.add_child(bat_mi)
	for px: float in [-0.07, 0.07]:
		var post_cm := CylinderMesh.new()
		post_cm.top_radius = 0.015
		post_cm.bottom_radius = 0.015
		post_cm.height = 0.04
		post_cm.material = _hl_mat
		var post_mi := MeshInstance3D.new()
		post_mi.mesh = post_cm
		post_mi.position = Vector3(px, 0.175, -0.04)
		post_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hl_battery.add_child(post_mi)

	# 4. Entire spark plug well channel highlight on valve cover (4-cylinder inline valley)
	_hl_spark_plug_well = Node3D.new()
	_hl_spark_plug_well.name = "Highlight_SparkPlugWell"
	_hl_spark_plug_well.position = Vector3(0.16, 0.78, -1.55)
	_hl_spark_plug_well.visible = false
	add_child(_hl_spark_plug_well)
	var well_bm := BoxMesh.new()
	well_bm.size = Vector3(0.54, 0.07, 0.16)
	well_bm.material = _hl_mat
	var well_mi := MeshInstance3D.new()
	well_mi.mesh = well_bm
	well_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hl_spark_plug_well.add_child(well_mi)
	var cyl_cm := CylinderMesh.new()
	cyl_cm.top_radius = 0.026
	cyl_cm.bottom_radius = 0.026
	cyl_cm.height = 0.09
	cyl_cm.material = _hl_mat
	for wx: float in [-0.18, -0.06, 0.06, 0.18]:
		var c_mi := MeshInstance3D.new()
		c_mi.mesh = cyl_cm
		c_mi.position = Vector3(wx, 0.02, 0.0)
		c_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hl_spark_plug_well.add_child(c_mi)


func _update_tool_highlights() -> void:
	var local_p := _find_local_authority_player()
	var held := ""
	if local_p and not is_departing and not bool(local_p.get("is_in_cutscene")) and int(local_p.get("life_state")) == 0:
		if int(local_p.get("active_slot")) == 1:
			held = str(local_p.get("carried_item_id"))

	var cam := local_p.get("camera_3d") as Camera3D if local_p else null
	var cam_pos := cam.global_position if (cam and is_instance_valid(cam)) else (local_p.global_position + Vector3(0.0, 1.65, 0.0) if local_p else Vector3.ZERO)

	for i: int in range(mini(_hl_wheels.size(), _wheel_nodes.size())):
		var show_w := (held == "air_gun") and (not tyres_inflated[i]) and local_p != null and _is_unblocked_by_walls(cam_pos, _wheel_nodes[i].global_position, local_p)
		_hl_wheels[i].visible = show_w

	if _hl_fuel and is_instance_valid(_hl_fuel):
		_hl_fuel.visible = (held == "petrol_can") and (not has_fuel) and local_p != null and _is_unblocked_by_walls(cam_pos, _hl_fuel.global_position, local_p)

	if _hl_battery and is_instance_valid(_hl_battery):
		_hl_battery.visible = (held == "car_battery") and hood_open and (not has_battery) and local_p != null and _is_unblocked_by_walls(cam_pos, _hl_battery.global_position, local_p)

	if _hl_spark_plug_well and is_instance_valid(_hl_spark_plug_well):
		_hl_spark_plug_well.visible = (held == "spark_plug") and hood_open and (not has_spark_plug) and local_p != null and _is_unblocked_by_walls(cam_pos, _hl_spark_plug_well.global_position, local_p)


func _is_unblocked_by_walls(cam_pos: Vector3, target_pos: Vector3, local_p: Node3D) -> bool:
	if not is_inside_tree():
		return false
	if cam_pos.distance_to(target_pos) > 22.0:
		return false
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam_pos, target_pos, 1)
	var ex: Array[RID] = []
	if local_p is CollisionObject3D:
		ex.append((local_p as CollisionObject3D).get_rid())
	if _body_collider and is_instance_valid(_body_collider):
		ex.append(_body_collider.get_rid())
	q.exclude = ex
	return space.intersect_ray(q).is_empty()


func _find_local_authority_player() -> Node3D:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("players"):
		if is_instance_valid(p) and p is Node3D and p.is_multiplayer_authority():
			return p as Node3D
	return null


func _start_refuel(actor: Node3D) -> void:
	if actor == null or has_fuel or is_departing or not fuel_flap_open:
		return
	if _refuel_actor != actor:
		_refuel_actor = actor
		_refuel_progress = 0.0
	if _fuel_screw_cap and is_instance_valid(_fuel_screw_cap):
		_fuel_screw_cap.visible = false
	if actor.has_method("set_pouring_animation"):
		actor.set_pouring_animation(true)
	if _sfx_pour_player and is_instance_valid(_sfx_pour_player) and _sfx_pour_player.is_inside_tree() and _sfx_pour:
		if not _sfx_pour_player.playing:
			_sfx_pour_player.stream = _sfx_pour
			_sfx_pour_player.play()
	_update_refuel_hud(true)


func _stop_refuel() -> void:
	if _refuel_actor and is_instance_valid(_refuel_actor) and _refuel_actor.has_method("set_pouring_animation"):
		_refuel_actor.set_pouring_animation(false)
	_refuel_actor = null
	_refuel_progress = 0.0
	if _fuel_screw_cap and is_instance_valid(_fuel_screw_cap):
		_fuel_screw_cap.visible = true
	if _sfx_pour_player and is_instance_valid(_sfx_pour_player) and _sfx_pour_player.playing:
		_sfx_pour_player.stop()
	_update_refuel_hud(false)


func _process_refuel(delta: float) -> void:
	if _refuel_actor == null or not is_instance_valid(_refuel_actor):
		if _refuel_hud and is_instance_valid(_refuel_hud) and _refuel_hud.visible:
			_stop_refuel()
		return
	var valid_hold := fuel_flap_open and (not has_fuel) and (not is_departing) \
		and int(_refuel_actor.get("life_state")) == 0 \
		and int(_refuel_actor.get("active_slot")) == 1 \
		and str(_refuel_actor.get("carried_item_id")) == "petrol_can" \
		and _refuel_actor.has_method("is_interact_held") and bool(_refuel_actor.is_interact_held()) \
		and (_fuel_zone == null or _refuel_actor.global_position.distance_to(_fuel_zone.global_position) <= 3.2)

	if not valid_hold:
		_stop_refuel()
		return

	_refuel_progress = minf(1.0, _refuel_progress + delta / REFUEL_DURATION)
	_update_refuel_hud(true)
	if _refuel_progress >= 1.0:
		var actor_done := _refuel_actor
		var peer_id := _resolve_peer_id(actor_done)
		_stop_refuel()
		if actor_done.has_method("consume_carried_item"):
			actor_done.consume_carried_item()
		if actor_done.has_method("show_hotbar_feedback"):
			actor_done.show_hotbar_feedback("Fuel Tank Filled")
		_sync_action("fill_fuel", -1, peer_id)


func _update_refuel_hud(active: bool) -> void:
	if not active:
		if _refuel_hud and is_instance_valid(_refuel_hud):
			_refuel_hud.visible = false
		return
	if _refuel_hud == null or not is_instance_valid(_refuel_hud):
		_refuel_hud = CanvasLayer.new()
		_refuel_hud.name = "RefuelProgressHUD"
		_refuel_hud.layer = 52
		add_child(_refuel_hud)

		var panel := PanelContainer.new()
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.72
		panel.anchor_bottom = 0.72
		panel.offset_left = -160.0
		panel.offset_right = 160.0
		panel.offset_top = -32.0
		panel.offset_bottom = 26.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.04, 0.05, 0.88)
		sb.border_color = Color(0.92, 0.94, 0.96, 0.90)
		sb.set_border_width_all(1)
		sb.set_content_margin_all(8)
		panel.add_theme_stylebox_override("panel", sb)
		_refuel_hud.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		panel.add_child(vbox)

		_refuel_label = Label.new()
		_refuel_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_refuel_label.add_theme_font_size_override("font_size", 14)
		_refuel_label.add_theme_color_override("font_color", Color(0.94, 0.94, 0.94))
		vbox.add_child(_refuel_label)

		_refuel_bar = ProgressBar.new()
		_refuel_bar.min_value = 0.0
		_refuel_bar.max_value = 100.0
		_refuel_bar.show_percentage = false
		_refuel_bar.custom_minimum_size = Vector2(280.0, 12.0)
		vbox.add_child(_refuel_bar)

	_refuel_hud.visible = true
	if _refuel_bar:
		_refuel_bar.value = _refuel_progress * 100.0
	if _refuel_label:
		_refuel_label.text = "POURING PETROL... %d%%" % int(round(_refuel_progress * 100.0))


func _synth_pour_fuel() -> AudioStreamWAV:
	var rate := 22050
	var dur := 1.2
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var glug := sin(TAU * (170.0 + 90.0 * sin(TAU * 7.5 * t)) * t) * 0.35
		var hiss := sin(TAU * 780.0 * t + sin(TAU * 29.0 * t) * 2.2) * 0.18
		var s := clampi(int((glug + hiss) * 0.38 * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = pcm
	return wav


func _bind_gltf_taillights(model_root: Node) -> void:
	_taillight_mats.clear()
	var stack: Array[Node] = [model_root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh:
				for s: int in range(mi.mesh.get_surface_count()):
					var mat := mi.get_active_material(s)
					if mat is StandardMaterial3D and str(mat.resource_name).to_lower().contains("red_glass"):
						var dup_mat := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
						dup_mat.emission_enabled = false
						mi.set_surface_override_material(s, dup_mat)
						_taillight_mats.append(dup_mat)
		for ch in cur.get_children():
			stack.append(ch)


func _make_gloss_black_mat() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.022, 0.024, 0.028)
	mat.metallic = 0.22
	mat.roughness = 0.08
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.04
	return mat


func _swap_te37_rims() -> void:
	var mat_rim := _make_gloss_black_mat()
	var mat_sidewall := StandardMaterial3D.new()
	mat_sidewall.albedo_color = Color(0.055, 0.055, 0.060)
	mat_sidewall.roughness = 0.88
	mat_sidewall.metallic = 0.0
	var mat_rotor := StandardMaterial3D.new()
	mat_rotor.albedo_color = Color(0.32, 0.34, 0.37)
	mat_rotor.metallic = 0.82
	mat_rotor.roughness = 0.36
	var mat_lug := StandardMaterial3D.new()
	mat_lug.albedo_color = Color(0.70, 0.72, 0.76)
	mat_lug.metallic = 0.90
	mat_lug.roughness = 0.20

	# 18-inch TE37 geometry (0.229m radius) + 18-inch rubber sidewall adapter (0.222m..0.254m)
	var mesh_sidewall := _build_hollow_ring_mesh(0.222, 0.254, 0.068, 0.118, 32, mat_sidewall)
	var mesh_lip := _build_hollow_ring_mesh(0.207, 0.229, 0.090, 0.128, 32, mat_rim)
	var mesh_barrel := _build_hollow_ring_mesh(0.194, 0.209, -0.095, 0.094, 32, mat_rim)

	for wn: Node3D in _wheel_nodes:
		if not is_instance_valid(wn):
			continue
		for ch in wn.get_children():
			if str(ch.name).contains("WheelFL6_Mesh") and ch is Node3D:
				(ch as Node3D).visible = false
		if wn.get_node_or_null("TE37_18_Rim") != null:
			continue

		var rim_root := Node3D.new()
		rim_root.name = "TE37_18_Rim"
		wn.add_child(rim_root)

		var sw := MeshInstance3D.new()
		sw.name = "Sidewall18Adapter"
		sw.mesh = mesh_sidewall
		rim_root.add_child(sw)

		var lip := MeshInstance3D.new()
		lip.name = "OuterLip18"
		lip.mesh = mesh_lip
		rim_root.add_child(lip)

		var barrel := MeshInstance3D.new()
		barrel.name = "InnerBarrel18"
		barrel.mesh = mesh_barrel
		rim_root.add_child(barrel)

		# 6 iconic flat concave Volk TE37 spokes
		var spokes_root := Node3D.new()
		spokes_root.name = "TE37Spokes"
		rim_root.add_child(spokes_root)
		var spoke_box := BoxMesh.new()
		spoke_box.size = Vector3(0.022, 0.172, 0.052)
		spoke_box.material = mat_rim
		for s_i: int in range(6):
			var arm := Node3D.new()
			arm.rotation_degrees.x = float(s_i) * 60.0
			spokes_root.add_child(arm)
			var spoke := MeshInstance3D.new()
			spoke.name = "Spoke_%d" % s_i
			spoke.mesh = spoke_box
			spoke.position = Vector3(0.081, 0.133, 0.0)
			spoke.rotation_degrees.z = -17.1
			arm.add_child(spoke)

		# Deep concave hub, center cap, and 5 lug nuts
		var hub_cyl := CylinderMesh.new()
		hub_cyl.top_radius = 0.068
		hub_cyl.bottom_radius = 0.068
		hub_cyl.height = 0.044
		hub_cyl.radial_segments = 24
		hub_cyl.material = mat_rim
		var hub := MeshInstance3D.new()
		hub.mesh = hub_cyl
		hub.rotation_degrees.z = 90.0
		hub.position = Vector3(0.048, 0.0, 0.0)
		rim_root.add_child(hub)

		var cap_cyl := CylinderMesh.new()
		cap_cyl.top_radius = 0.036
		cap_cyl.bottom_radius = 0.036
		cap_cyl.height = 0.018
		cap_cyl.radial_segments = 20
		cap_cyl.material = mat_rim
		var cap := MeshInstance3D.new()
		cap.mesh = cap_cyl
		cap.rotation_degrees.z = 90.0
		cap.position = Vector3(0.068, 0.0, 0.0)
		rim_root.add_child(cap)

		var lug_cyl := CylinderMesh.new()
		lug_cyl.top_radius = 0.008
		lug_cyl.bottom_radius = 0.008
		lug_cyl.height = 0.018
		lug_cyl.radial_segments = 10
		lug_cyl.material = mat_lug
		for l_i: int in range(5):
			var lang := deg_to_rad(float(l_i) * 72.0)
			var lug := MeshInstance3D.new()
			lug.mesh = lug_cyl
			lug.rotation_degrees.z = 90.0
			lug.position = Vector3(0.068, cos(lang) * 0.050, sin(lang) * 0.050)
			rim_root.add_child(lug)

		# Brake disc rotor backing behind spokes
		var rotor_cyl := CylinderMesh.new()
		rotor_cyl.top_radius = 0.168
		rotor_cyl.bottom_radius = 0.168
		rotor_cyl.height = 0.018
		rotor_cyl.radial_segments = 24
		rotor_cyl.material = mat_rotor
		var rotor := MeshInstance3D.new()
		rotor.mesh = rotor_cyl
		rotor.rotation_degrees.z = 90.0
		rotor.position = Vector3(-0.012, 0.0, 0.0)
		rim_root.add_child(rotor)


func _build_hollow_ring_mesh(r_in: float, r_out: float, x0: float, x1: float, segs: int, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var c0 := cos(a0)
		var s0 := sin(a0)
		var c1 := cos(a1)
		var s1 := sin(a1)

		var i0_a := Vector3(x0, c0 * r_in, s0 * r_in)
		var i0_b := Vector3(x0, c1 * r_in, s1 * r_in)
		var o0_a := Vector3(x0, c0 * r_out, s0 * r_out)
		var o0_b := Vector3(x0, c1 * r_out, s1 * r_out)

		var i1_a := Vector3(x1, c0 * r_in, s0 * r_in)
		var i1_b := Vector3(x1, c1 * r_in, s1 * r_in)
		var o1_a := Vector3(x1, c0 * r_out, s0 * r_out)
		var o1_b := Vector3(x1, c1 * r_out, s1 * r_out)

		var n_out0 := Vector3(0.0, c0, s0)
		var n_out1 := Vector3(0.0, c1, s1)
		var n_in0 := Vector3(0.0, -c0, -s0)
		var n_in1 := Vector3(0.0, -c1, -s1)

		# Outer face
		_add_quad_st(st, o0_a, o1_a, o1_b, o0_b, n_out0, n_out0, n_out1, n_out1)
		# Inner face
		_add_quad_st(st, i0_b, i1_b, i1_a, i0_a, n_in1, n_in1, n_in0, n_in0)
		# Front lip cap (+X)
		_add_quad_st(st, i1_a, i1_b, o1_b, o1_a, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT, Vector3.RIGHT)
		# Back lip cap (-X)
		_add_quad_st(st, o0_a, o0_b, i0_b, i0_a, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT, Vector3.LEFT)

	var am := st.commit()
	if am and am.get_surface_count() > 0:
		am.surface_set_material(0, mat)
	return am


func _add_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, n3: Vector3) -> void:
	st.set_normal(n0)
	st.add_vertex(p0)
	st.set_normal(n1)
	st.add_vertex(p1)
	st.set_normal(n2)
	st.add_vertex(p2)

	st.set_normal(n0)
	st.add_vertex(p0)
	st.set_normal(n2)
	st.add_vertex(p2)
	st.set_normal(n3)
	st.add_vertex(p3)


func _paint_spoiler_gloss_black(model_root: Node) -> void:
	var mat_spoiler := _make_gloss_black_mat()
	var wing_meshes: Array[MeshInstance3D] = []
	_collect_meshes_matching(model_root, "Wing0a_", wing_meshes)
	for mi: MeshInstance3D in wing_meshes:
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var orig_mesh := mi.mesh
		var mdt := MeshDataTool.new()
		if mdt.create_from_surface(orig_mesh, 0) != OK:
			continue

		var v_count := mdt.get_vertex_count()
		if v_count == 0:
			continue

		# Union-Find over mesh edges & welded vertex positions to isolate trunk lid vs rear spoiler
		var uf: PackedInt32Array = PackedInt32Array()
		uf.resize(v_count)
		for i: int in range(v_count):
			uf[i] = i
		var pos_map: Dictionary = {}
		for i: int in range(v_count):
			var v := mdt.get_vertex(i)
			var key := Vector3i(roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0))
			if pos_map.has(key):
				_uf_union(uf, i, int(pos_map[key]))
			else:
				pos_map[key] = i
		for e: int in range(mdt.get_edge_count()):
			_uf_union(uf, mdt.get_edge_vertex(e, 0), mdt.get_edge_vertex(e, 1))

		var comp_min_y: Dictionary = {}
		for i: int in range(v_count):
			var r := _uf_find(uf, i)
			var vy := mdt.get_vertex(i).y
			if not comp_min_y.has(r) or vy < float(comp_min_y[r]):
				comp_min_y[r] = vy

		var st_trunk := SurfaceTool.new()
		var st_spoiler := SurfaceTool.new()
		st_trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
		st_spoiler.begin(Mesh.PRIMITIVE_TRIANGLES)
		var trunk_tris := 0
		var spoiler_tris := 0

		for f: int in range(mdt.get_face_count()):
			var i0 := mdt.get_face_vertex(f, 0)
			var i1 := mdt.get_face_vertex(f, 1)
			var i2 := mdt.get_face_vertex(f, 2)
			var is_wing := float(comp_min_y.get(_uf_find(uf, i0), 0.0)) >= 0.85
			var dst := st_spoiler if is_wing else st_trunk
			if is_wing:
				spoiler_tris += 1
			else:
				trunk_tris += 1
			for vi: int in [i0, i1, i2]:
				dst.set_normal(mdt.get_vertex_normal(vi))
				dst.set_uv(mdt.get_vertex_uv(vi))
				dst.add_vertex(mdt.get_vertex(vi))

		if spoiler_tris == 0:
			continue
		if trunk_tris == 0:
			mi.material_override = mat_spoiler
			continue

		var split_mesh := ArrayMesh.new()
		var orig_mat := orig_mesh.surface_get_material(0)
		st_trunk.commit(split_mesh)
		if split_mesh.get_surface_count() > 0 and orig_mat != null:
			split_mesh.surface_set_material(0, orig_mat)
		st_spoiler.commit(split_mesh)
		var wing_surf := split_mesh.get_surface_count() - 1
		if wing_surf >= 1:
			split_mesh.surface_set_material(wing_surf, mat_spoiler)
		mi.mesh = split_mesh


func _uf_find(uf: PackedInt32Array, a: int) -> int:
	var cur := a
	while uf[cur] != cur:
		uf[cur] = uf[uf[cur]]
		cur = uf[cur]
	return cur


func _uf_union(uf: PackedInt32Array, a: int, b: int) -> void:
	var ra := _uf_find(uf, a)
	var rb := _uf_find(uf, b)
	if ra != rb:
		uf[ra] = rb


func _collect_meshes_matching(node: Node, substr: String, out_list: Array[MeshInstance3D]) -> void:
	for child in node.get_children():
		if child is MeshInstance3D and str(child.name).contains(substr):
			out_list.append(child as MeshInstance3D)
		if child.get_child_count() > 0:
			_collect_meshes_matching(child, substr, out_list)


func _mount_custom_plates(model_root: Node) -> void:
	var old_plates: Array[MeshInstance3D] = []
	_collect_meshes_matching(model_root, "ManufacturerPlate", old_plates)
	for mi: MeshInstance3D in old_plates:
		mi.visible = false

	var mat_frame := _make_gloss_black_mat()
	var tex_front := _load_plate_texture("res://assets/textures/evo_plate_wuy1103_front.png")
	var tex_rear := _load_plate_texture("res://assets/textures/evo_plate_wuy1103_rear.png")

	var rear_plate := _build_plate_assembly("RearPlate_WUY1103", Vector2(0.330, 0.105), tex_rear, mat_frame)
	rear_plate.position = Vector3(0.0, 0.398, 2.196)
	add_child(rear_plate)

	var front_plate := _build_plate_assembly("FrontPlate_WUY1103", Vector2(0.360, 0.095), tex_front, mat_frame)
	front_plate.position = Vector3(-0.49, 0.335, -2.208)
	front_plate.rotation_degrees.y = 193.0
	add_child(front_plate)


func _build_plate_assembly(p_name: String, sz: Vector2, tex: Texture2D, mat_frame: Material) -> Node3D:
	var plate := Node3D.new()
	plate.name = p_name

	var backing_mesh := BoxMesh.new()
	backing_mesh.size = Vector3(sz.x + 0.012, sz.y + 0.012, 0.010)
	backing_mesh.material = mat_frame
	var backing := MeshInstance3D.new()
	backing.mesh = backing_mesh
	backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.add_child(backing)

	var face_mat := StandardMaterial3D.new()
	face_mat.albedo_texture = tex
	face_mat.roughness = 0.22
	face_mat.metallic = 0.06
	face_mat.cull_mode = BaseMaterial3D.CULL_BACK

	var quad := QuadMesh.new()
	quad.size = sz
	quad.material = face_mat
	var face := MeshInstance3D.new()
	face.name = "PlateFace"
	face.mesh = quad
	face.position = Vector3(0.0, 0.0, 0.006)
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plate.add_child(face)

	return plate


func _load_plate_texture(res_path: String) -> Texture2D:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path) or FileAccess.file_exists(res_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	var res := ResourceLoader.load(res_path)
	return res as Texture2D
