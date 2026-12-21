class_name AtticEscapeHatch
extends StaticBody3D

## Multiplayer-synced hinged wooden floor trapdoor providing a secondary
## emergency escape drop from the Attic West Escape Wing down into the
## Room 6 Central Hallway (Y = 0.0).

class HatchInteractZone extends Area3D:
	var hatch_owner: AtticEscapeHatch = null

	func get_interact_prompt() -> String:
		if hatch_owner:
			return hatch_owner.get_interact_prompt()
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if hatch_owner:
			return hatch_owner.get_interact_prompt_for(actor)
		return ""

	func interact(actor: Node = null) -> void:
		if hatch_owner:
			hatch_owner.interact(actor)


var hatch_id: String = "attic_escape_hatch"
var hatch_label: String = "Attic Escape Hatch"
var is_open: bool = false
var min_interact_y: float = 4.2

var _pivot: Node3D = null
var _panel_collider: CollisionShape3D = null
var _interact_zone: HatchInteractZone = null
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null

static var _cached_creak_wav: AudioStreamWAV = null


func _ready() -> void:
	add_to_group("attic_escape_hatches")
	collision_layer = 1
	collision_mask = 0


func setup(
	p_id: String,
	p_label: String,
	wood_mat: Material,
	trim_mat: Material,
	iron_mat: Material,
	brass_mat: Material
) -> void:
	hatch_id = p_id
	hatch_label = p_label if not p_label.is_empty() else "Attic Escape Hatch"
	add_to_group("attic_escape_hatches")

	# Opening clear span: 1.40m x 1.40m (local X/Z in -0.70..+0.70)
	# Outer finished curb lining the floor shaft from Y=-0.24..+0.035 (non-overlapping corners)
	var curb_h := 0.275
	var curb_cy := -0.24 + curb_h * 0.5
	var curb_t := 0.08
	_add_mesh_box(self, Vector3(1.56, curb_h, curb_t), trim_mat, Vector3(0.0, curb_cy, -0.74))
	_add_mesh_box(self, Vector3(1.56, curb_h, curb_t), trim_mat, Vector3(0.0, curb_cy, 0.74))
	_add_mesh_box(self, Vector3(curb_t, curb_h, 1.40), trim_mat, Vector3(-0.74, curb_cy, 0.0))
	_add_mesh_box(self, Vector3(curb_t, curb_h, 1.40), trim_mat, Vector3(0.74, curb_cy, 0.0))

	# Hinged trapdoor leaf pivoted along the North edge (Z = -0.70, Y = 0.015)
	_pivot = Node3D.new()
	_pivot.name = "HatchLeafPivot"
	_pivot.position = Vector3(0.0, 0.015, -0.70)
	add_child(_pivot)

	# Planked wooden door slab (local +Z from 0..1.40)
	var leaf_w := 1.38
	var leaf_d := 1.38
	_add_mesh_box(_pivot, Vector3(leaf_w, 0.055, leaf_d), wood_mat, Vector3(0.0, -0.025, 0.70))

	# Subtle dark plank seam dividers on top face
	for px in [-0.34, 0.0, 0.34]:
		_add_mesh_box(_pivot, Vector3(0.012, 0.008, leaf_d - 0.08), trim_mat, Vector3(float(px), 0.005, 0.70))

	# 3 cross battens on underside & top framing stiles
	for bz in [0.22, 0.70, 1.18]:
		_add_mesh_box(_pivot, Vector3(leaf_w - 0.10, 0.036, 0.10), trim_mat, Vector3(0.0, -0.068, float(bz)))

	# 2 dark iron strap hinges on North edge
	for hx in [-0.46, 0.46]:
		_add_mesh_box(_pivot, Vector3(0.075, 0.014, 0.34), iron_mat, Vector3(float(hx), 0.012, 0.17))
		_add_mesh_box(_pivot, Vector3(0.11, 0.032, 0.05), iron_mat, Vector3(float(hx), 0.016, 0.01))

	# Brass pull-ring & slide bolt on South edge
	_add_mesh_box(_pivot, Vector3(0.14, 0.014, 0.12), brass_mat, Vector3(0.0, 0.010, 1.24))
	_add_mesh_box(_pivot, Vector3(0.085, 0.026, 0.022), brass_mat, Vector3(0.0, 0.024, 1.24))
	_add_mesh_box(_pivot, Vector3(0.022, 0.026, 0.085), iron_mat, Vector3(0.32, 0.018, 1.26))
	_add_mesh_box(_pivot, Vector3(0.09, 0.016, 0.03), brass_mat, Vector3(0.32, 0.022, 1.32))

	# Solid floor collider while closed (disabled cleanly when open)
	_panel_collider = CollisionShape3D.new()
	_panel_collider.name = "HatchFloorCollider"
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.42, 0.08, 1.42)
	_panel_collider.shape = bs
	_panel_collider.position = Vector3(0.0, -0.02, 0.0)
	add_child(_panel_collider)

	# Area3D interact zone stays raycastable even while the floor panel collider is disabled
	_interact_zone = HatchInteractZone.new()
	_interact_zone.name = "HatchInteractZone"
	_interact_zone.hatch_owner = self
	_interact_zone.position = Vector3(0.0, 0.12, 0.0)
	_interact_zone.collision_layer = 4
	_interact_zone.collision_mask = 0
	_interact_zone.monitoring = false
	_interact_zone.monitorable = true
	_interact_zone.add_to_group("interactable")
	_interact_zone.set_meta("interactable", true)
	add_child(_interact_zone)

	var z_col := CollisionShape3D.new()
	var z_box := BoxShape3D.new()
	z_box.size = Vector3(1.56, 0.36, 1.56)
	z_col.shape = z_box
	_interact_zone.add_child(z_col)

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "AtticHatchSfx"
	_sfx_player.position = Vector3(0.0, 0.05, 0.55)
	_sfx_player.unit_size = 4.2
	_sfx_player.max_distance = 18.0
	_sfx_player.volume_db = 0.5
	_sfx_player.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	return "Close %s" % hatch_label if is_open else "Open %s" % hatch_label


func get_interact_prompt_for(actor: Node) -> String:
	if actor is Node3D and (actor as Node3D).global_position.y < min_interact_y:
		return ""
	return get_interact_prompt()


func interact(actor: Node = null) -> void:
	if actor is Node3D and (actor as Node3D).global_position.y < min_interact_y:
		return
	if actor and actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	if actor and actor.get("noise_impulse") != null and actor.get("noise_level") != null:
		actor.noise_impulse = clampf(float(actor.noise_impulse) + 0.22, 0.0, 1.0)
		actor.noise_level = clampf(float(actor.noise_level) + 0.22, 0.0, 1.0)

	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_apply_toggle_open(true)


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_open() -> void:
	_apply_toggle_open(true)


func _apply_toggle_open(animate: bool) -> void:
	is_open = not is_open
	if _panel_collider and is_instance_valid(_panel_collider):
		_panel_collider.set_deferred("disabled", is_open)

	# Negative X rotation lifts local +Z (South edge) upward toward +Y cleanly out of the opening
	var target_rot_x := deg_to_rad(-102.0) if is_open else 0.0
	if _tween and is_instance_valid(_tween):
		_tween.kill()

	if animate:
		if _sfx_player and is_instance_valid(_sfx_player):
			_sfx_player.stream = _get_or_build_creak_wav()
			_sfx_player.pitch_scale = 0.90 if is_open else 1.08
			_sfx_player.play()
		if _pivot and is_instance_valid(_pivot):
			_tween = create_tween()
			_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_pivot, "rotation:x", target_rot_x, 0.42)
	else:
		if _pivot and is_instance_valid(_pivot):
			_pivot.rotation.x = target_rot_x


func get_state_dict() -> Dictionary:
	return {"open": is_open}


func apply_state_dict(state: Dictionary) -> void:
	var want_open := bool(state.get("open", false))
	if want_open != is_open:
		_apply_toggle_open(false)


func close_for_new_day() -> void:
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	is_open = false
	if _pivot and is_instance_valid(_pivot):
		_pivot.rotation.x = 0.0
	if _panel_collider and is_instance_valid(_panel_collider):
		_panel_collider.set_deferred("disabled", false)


func _add_mesh_box(parent: Node3D, sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _get_or_build_creak_wav() -> AudioStreamWAV:
	if _cached_creak_wav != null:
		return _cached_creak_wav
	var mix_rate := 22050
	var dur := 0.30
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i: int in range(n):
		var t := float(i) / float(mix_rate)
		var env := exp(-t * 10.5)
		var freq := 115.0 + sin(t * 24.0) * 16.0
		var thud := sin(TAU * 68.0 * t) * exp(-t * 28.0) * 0.45
		var sig := (sin(TAU * freq * t) * 0.55 + sin(TAU * freq * 2.2 * t) * 0.22) * env * 0.5 + thud
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_creak_wav = wav
	return wav
