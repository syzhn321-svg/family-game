class_name AtticDoor
extends StaticBody3D

## Hinged interactable wooden door for the enclosed Dining Room -> Attic stairwell entrance.
## Syncs open/close state across multiplayer peers via reliable RPC.

var door_width: float = 1.18
var door_height: float = 2.22
var swing_dir: float = -1.0  # -1.0 swings local +Z leaf outward toward -X
var door_label: String = "Attic Door"
var is_open: bool = false

var _col_shape: CollisionShape3D = null
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_creak: AudioStreamWAV = null


func setup(width: float, height: float, swing_sign: float, wood_mat: Material, trim_mat: Material, brass_mat: Material, p_label: String = "Attic Door") -> void:
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = p_label if not p_label.is_empty() else "Attic Door"
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	# Door spans local +Z from hinge (Z=0) to latch (Z=door_width)
	_col_shape = CollisionShape3D.new()
	_col_shape.name = "CollisionShape3D"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.07, door_height, door_width)
	_col_shape.shape = bs
	_col_shape.position = Vector3(0.0, door_height * 0.5, door_width * 0.5)
	add_child(_col_shape)

	# Main wooden door slab
	_add_part(Vector3(0.055, door_height, door_width), wood_mat, Vector3(0.0, door_height * 0.5, door_width * 0.5))

	# Raised trim frame stiles & recessed panels on both faces
	for sx in [-1.0, 1.0]:
		var face_x := float(sx) * 0.030
		_add_part(Vector3(0.012, 0.72, door_width * 0.70), trim_mat, Vector3(face_x, 1.62, door_width * 0.5))
		_add_part(Vector3(0.012, 0.72, door_width * 0.70), trim_mat, Vector3(face_x, 0.62, door_width * 0.5))

	# Brass doorknobs on both sides near latch edge
	var knob_z := door_width - 0.12
	_add_part(Vector3(0.14, 0.045, 0.045), brass_mat, Vector3(0.0, 1.02, knob_z))
	_add_part(Vector3(0.03, 0.12, 0.065), brass_mat, Vector3(0.0, 1.02, knob_z))

	_sfx_creak = _synth_wood_creak()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "AtticDoorSfx"
	_sfx_player.position = Vector3(0.0, 1.02, knob_z)
	_sfx_player.unit_size = 4.5
	_sfx_player.max_distance = 16.0
	_sfx_player.volume_db = 1.0
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	return "Close %s" % door_label if is_open else "Open %s" % door_label


func interact(actor: Node = null) -> void:
	if actor and actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	if actor and actor.get("noise_impulse") != null and actor.get("noise_level") != null:
		actor.noise_impulse = clampf(float(actor.noise_impulse) + 0.16, 0.0, 1.0)
		actor.noise_level = clampf(float(actor.noise_level) + 0.16, 0.0, 1.0)

	var mp := get_tree().get_multiplayer()
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_apply_toggle_open()


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_open() -> void:
	_apply_toggle_open()


func _apply_toggle_open() -> void:
	is_open = not is_open
	if _sfx_player and _sfx_creak:
		_sfx_player.stream = _sfx_creak
		_sfx_player.pitch_scale = 0.94 if is_open else 1.06
		_sfx_player.play()
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = true
	_tween = create_tween()
	var target_rot_y := swing_dir * deg_to_rad(92.0) if is_open else 0.0
	_tween.tween_property(self, "rotation:y", target_rot_y, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		if _col_shape and is_instance_valid(_col_shape):
			_col_shape.disabled = false
	)


func close_for_new_day() -> void:
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	is_open = false
	rotation.y = 0.0
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = false


func _add_part(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	return mi


func _synth_wood_creak() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.22
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := exp(-t * 14.0)
		var freq := 145.0 + sin(t * 28.0) * 18.0
		var sig := (sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.1 * t) * 0.25) * env * 0.5
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav
