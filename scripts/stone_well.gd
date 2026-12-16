class_name StoneWellCrank
extends Node3D

## Interactive Traditional Stone Well Bucket Crank at (-8.0, 0.0, 28.5).
## Quietly winches the submerged wooden bucket upward over 2.0s and
## reveals one hidden escape item on top of the raised bucket.

const WORLD_ITEM_PICKUP_SCRIPT := preload("res://scripts/world_item_pickup.gd")
const CRANK_DURATION: float = 2.0
const BUCKET_LOW_Y: float = 0.22
const BUCKET_HIGH_Y: float = 1.04
const AXLE_Y: float = 1.85


class WellInteractZone extends Area3D:
	var well_owner: StoneWellCrank = null

	func can_interact_with(_actor: Node) -> bool:
		if well_owner:
			return not well_owner.is_cranking and not well_owner.is_raised
		return false

	func get_interact_prompt() -> String:
		if well_owner:
			return well_owner.get_prompt_for(null)
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if well_owner:
			return well_owner.get_prompt_for(actor)
		return ""

	func interact(actor: Node = null) -> void:
		if well_owner:
			well_owner.interact_from(actor)


var is_cranking: bool = false
var is_raised: bool = false
var stored_item_id: String = ""
var stored_item_label: String = ""

var _progress: float = 0.0
var _winch_axle: Node3D = null
var _bucket_node: Node3D = null
var _rope_mesh: MeshInstance3D = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_winch: AudioStreamWAV = null


func setup(well_prop_root: Node = null) -> void:
	add_to_group("stone_well")
	if well_prop_root:
		_hide_static_bucket_and_rope(well_prop_root)

	var mat_wood := _make_mat(Color(0.32, 0.21, 0.12), 0.85, 0.05)
	var mat_iron := _make_mat(Color(0.22, 0.24, 0.26), 0.45, 0.78)
	var mat_rope := _make_mat(Color(0.58, 0.50, 0.34), 0.90, 0.0)

	# Rotating winch axle + side crank arm
	_winch_axle = Node3D.new()
	_winch_axle.name = "WinchAxle"
	_winch_axle.position = Vector3(0.0, AXLE_Y, 0.0)
	add_child(_winch_axle)

	var drum := _make_box(Vector3(0.62, 0.22, 0.22), mat_wood, Vector3.ZERO)
	_winch_axle.add_child(drum)
	var rod := _make_box(Vector3(2.22, 0.08, 0.08), mat_iron, Vector3(0.05, 0.0, 0.0))
	_winch_axle.add_child(rod)
	var arm := _make_box(Vector3(0.05, 0.28, 0.05), mat_iron, Vector3(1.12, -0.12, 0.0))
	_winch_axle.add_child(arm)
	var handle := _make_box(Vector3(0.18, 0.05, 0.05), mat_wood, Vector3(1.20, -0.24, 0.0))
	_winch_axle.add_child(handle)

	# Dynamic rope connecting axle down to bucket
	_rope_mesh = _make_box(Vector3(0.035, 1.0, 0.035), mat_rope, Vector3(0.0, 1.0, 0.0))
	add_child(_rope_mesh)

	# Rising wooden bucket
	_bucket_node = Node3D.new()
	_bucket_node.name = "WellBucket"
	_bucket_node.position = Vector3(0.0, BUCKET_LOW_Y, 0.0)
	add_child(_bucket_node)

	var b_cyl := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.17
	cyl.height = 0.34
	cyl.material = mat_wood
	b_cyl.mesh = cyl
	_bucket_node.add_child(b_cyl)

	var b_hoop := MeshInstance3D.new()
	var h_cyl := CylinderMesh.new()
	h_cyl.top_radius = 0.224
	h_cyl.bottom_radius = 0.220
	h_cyl.height = 0.04
	h_cyl.material = mat_iron
	b_hoop.mesh = h_cyl
	b_hoop.position = Vector3(0.0, 0.10, 0.0)
	_bucket_node.add_child(b_hoop)

	# Interact zone covering well rim & crank
	var zone := WellInteractZone.new()
	zone.name = "WellInteractZone"
	zone.well_owner = self
	zone.position = Vector3(0.0, 1.05, 0.0)
	zone.collision_layer = 4
	zone.collision_mask = 0
	zone.monitoring = false
	zone.monitorable = true
	zone.add_to_group("interactable")
	zone.set_meta("interactable", true)
	add_child(zone)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.45, 1.9, 2.45)
	col.shape = bs
	zone.add_child(col)

	_sfx_winch = _synth_winch()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "WellWinchSfx"
	_sfx_player.position = Vector3(0.0, 1.4, 0.0)
	_sfx_player.unit_size = 3.5
	_sfx_player.max_distance = 14.0
	add_child(_sfx_player)

	_apply_bucket_pose(0.0)


func _hide_static_bucket_and_rope(well_root: Node) -> void:
	for child in well_root.get_children():
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh is BoxMesh:
				var sz := (mi.mesh as BoxMesh).size
				var is_old_bucket := absf(sz.x - 0.32) < 0.04 and absf(sz.y - 0.35) < 0.04
				var is_old_rope := absf(sz.x - 0.03) < 0.02 and absf(sz.y - 1.05) < 0.05
				var is_old_drum := absf(sz.x - 0.60) < 0.04 and absf(sz.y - 0.22) < 0.04
				var is_old_handle := absf(sz.x - 0.04) < 0.02 and absf(sz.y - 0.35) < 0.04
				if is_old_bucket or is_old_rope or is_old_drum or is_old_handle:
					mi.visible = false


func set_stored_item(item_id: String, item_label: String) -> void:
	stored_item_id = item_id
	stored_item_label = item_label


func get_prompt_for(_actor: Node) -> String:
	if is_raised:
		return ""
	if is_cranking:
		return "Raising Well Bucket..."
	return "Crank Well Bucket"


func interact_from(actor: Node) -> void:
	if is_cranking or is_raised or actor == null or not actor.is_multiplayer_authority():
		return
	if actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	# Quiet action: zero noise impulse added

	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_crank_well.rpc()
	else:
		_apply_crank_well()


@rpc("any_peer", "call_local", "reliable")
func _rpc_crank_well() -> void:
	_apply_crank_well()


func _apply_crank_well() -> void:
	if is_cranking or is_raised:
		return
	is_cranking = true
	_progress = 0.0
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and _sfx_winch:
		_sfx_player.stream = _sfx_winch
		_sfx_player.pitch_scale = 1.0
		_sfx_player.play()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or not is_cranking or is_raised:
		return
	_progress = minf(1.0, _progress + delta / CRANK_DURATION)
	_apply_bucket_pose(_progress)
	if _progress >= 1.0:
		is_cranking = false
		is_raised = true
		_spawn_well_pickup()


func _apply_bucket_pose(t: float) -> void:
	var eased := t * t * (3.0 - 2.0 * t)
	var by := lerpf(BUCKET_LOW_Y, BUCKET_HIGH_Y, eased)
	if _bucket_node and is_instance_valid(_bucket_node):
		_bucket_node.position.y = by
	if _winch_axle and is_instance_valid(_winch_axle):
		_winch_axle.rotation_degrees.x = eased * 720.0
	if _rope_mesh and is_instance_valid(_rope_mesh):
		var rope_top := AXLE_Y
		var rope_bot := by + 0.16
		var r_len := maxf(0.12, rope_top - rope_bot)
		_rope_mesh.scale.y = r_len
		_rope_mesh.position.y = (rope_top + rope_bot) * 0.5


func _spawn_well_pickup() -> void:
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
	pickup.position = global_position + Vector3(0.0, BUCKET_HIGH_Y + 0.18, 0.0)
	scene.add_child(pickup)
	pickup.setup(stored_item_id, stored_item_label)


func _make_mat(col: Color, rough: float, met: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = met
	return m


func _make_box(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	return mi


func _synth_winch() -> AudioStreamWAV:
	var rate := 22050
	var dur := CRANK_DURATION
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(rate)
		var pulse := 0.5 + 0.5 * sin(TAU * 3.0 * t)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.22 * (0.45 + 0.55 * pulse)
		var sig := (sin(TAU * 130.0 * t) * 0.6 + sin(TAU * 265.0 * t) * 0.3) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
