class_name SearchableContainer
extends Node3D

## Searchable Drawer / Nightstand / Workbench / Cabinet Container.
## Quietly opens on interact (zero noise) and reveals any randomized escape item inside.

const WORLD_ITEM_PICKUP_SCRIPT := preload("res://scripts/world_item_pickup.gd")


class ContainerInteractZone extends Area3D:
	var container_owner: SearchableContainer = null

	func can_interact_with(_actor: Node) -> bool:
		if container_owner:
			return not container_owner.is_opened
		return false

	func get_interact_prompt() -> String:
		if container_owner:
			return container_owner.get_prompt_for(null)
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if container_owner:
			return container_owner.get_prompt_for(actor)
		return ""

	func interact(actor: Node = null) -> void:
		if container_owner:
			container_owner.interact_from(actor)


var container_id: String = ""
var container_label: String = "Drawer"
var is_opened: bool = false
var stored_item_id: String = ""
var stored_item_label: String = ""

var _item_spawn_offset: Vector3 = Vector3(0.0, 0.72, 0.0)
var _slide_offset: Vector3 = Vector3(0.0, 0.0, 0.22)
var _drawer_mesh: MeshInstance3D = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_slide: AudioStreamWAV = null


func setup(p_id: String, label_txt: String, zone_size: Vector3, zone_offset: Vector3, spawn_offset: Vector3, slide_dir: Vector3 = Vector3(0.0, 0.0, 1.0)) -> void:
	container_id = p_id
	container_label = label_txt
	_item_spawn_offset = spawn_offset
	var dir_norm := slide_dir.normalized() if slide_dir.length_squared() > 0.001 else Vector3(0.0, 0.0, 1.0)
	_slide_offset = dir_norm * 0.20
	add_to_group("searchable_containers")

	var zone := ContainerInteractZone.new()
	zone.name = "ContainerInteractZone"
	zone.container_owner = self
	zone.position = zone_offset
	zone.collision_layer = 4
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = true
	zone.add_to_group("interactable")
	zone.set_meta("interactable", true)
	add_child(zone)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = zone_size
	col.shape = bs
	zone.add_child(col)

	# Visual drawer handle strip that slides open smoothly
	var mat_handle := StandardMaterial3D.new()
	mat_handle.albedo_color = Color(0.70, 0.62, 0.42)
	mat_handle.roughness = 0.40
	mat_handle.metallic = 0.65

	_drawer_mesh = MeshInstance3D.new()
	_drawer_mesh.name = "DrawerPullVisual"
	var pull_bm := BoxMesh.new()
	pull_bm.size = Vector3(0.18, 0.04, 0.06)
	pull_bm.material = mat_handle
	_drawer_mesh.mesh = pull_bm
	_drawer_mesh.position = Vector3(0.0, zone_offset.y * 0.72, 0.0) + dir_norm * (zone_size.z * 0.36)
	_drawer_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_drawer_mesh)

	_sfx_slide = _synth_slide()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "DrawerSlideSfx"
	_sfx_player.position = zone_offset
	_sfx_player.unit_size = 3.0
	_sfx_player.max_distance = 12.0
	add_child(_sfx_player)


func set_stored_item(item_id: String, item_label: String) -> void:
	stored_item_id = item_id
	stored_item_label = item_label


func get_prompt_for(_actor: Node) -> String:
	if is_opened:
		return ""
	return "Search %s" % container_label


func interact_from(actor: Node) -> void:
	if is_opened or actor == null or not actor.is_multiplayer_authority():
		return
	if actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	if actor.has_method("show_hotbar_feedback"):
		if stored_item_id.is_empty():
			actor.show_hotbar_feedback("Nothing inside.")
		else:
			actor.show_hotbar_feedback("Found %s" % stored_item_label)

	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_open_container.rpc()
	else:
		_apply_open_container()


@rpc("any_peer", "call_local", "reliable")
func _rpc_open_container() -> void:
	_apply_open_container()


func _apply_open_container() -> void:
	if is_opened:
		return
	is_opened = true
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and _sfx_slide:
		_sfx_player.stream = _sfx_slide
		_sfx_player.pitch_scale = randf_range(0.94, 1.06)
		_sfx_player.play()
	if _drawer_mesh and is_instance_valid(_drawer_mesh):
		var target_pos := _drawer_mesh.position + _slide_offset
		if is_inside_tree():
			var tw := create_tween()
			tw.tween_property(_drawer_mesh, "position", target_pos, 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		else:
			_drawer_mesh.position = target_pos
	_spawn_stored_pickup()


func _spawn_stored_pickup() -> void:
	if stored_item_id.is_empty() or not is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene == null:
		return
	var n_name := "EscapeItem_%s" % stored_item_id
	if scene.get_node_or_null(n_name) != null:
		return
	var pickup := WORLD_ITEM_PICKUP_SCRIPT.new()
	pickup.name = n_name
	pickup.position = (global_transform * Transform3D(Basis.IDENTITY, _item_spawn_offset)).origin
	scene.add_child(pickup)
	pickup.setup(stored_item_id, stored_item_label)


func _synth_slide() -> AudioStreamWAV:
	var rate := 22050
	var dur := 0.20
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.24
		var sig := (sin(TAU * 155.0 * t) * 0.5 + sin(TAU * 310.0 * t) * 0.25) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
