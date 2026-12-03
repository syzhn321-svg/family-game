extends Node3D

## Passive Pocong apparition:
## Stands completely still in dark corners, doorways, well, or barn.
## Triggers a sudden jumpscare sting + brief lunge when a player gets close
## or shines a flashlight on it, then vanishes and relocates.

signal jumpscare_triggered(world_pos: Vector3)

var sfx_jumpscare: AudioStream = null

const AMBUSH_SPOTS: Array[Vector3] = [
	Vector3(36.0, 0.0, 29.0),   # Inside backyard barn
	Vector3(5.5, 0.0, 23.5),    # Beside stone well
	Vector3(16.0, 0.0, 31.5),   # Near back gate
	Vector3(16.0, 0.0, -23.0),  # Near front gate
	Vector3(44.5, 0.0, -12.0),  # Garage corner
	Vector3(6.5, 0.0, 6.0),     # House corner
	Vector3(24.5, 0.0, 2.0),    # House hallway
	Vector3(14.0, 0.0, -7.5),   # Front room corner
]

@export var is_active: bool = false

var visual_root: Node3D = null
var audio_player: AudioStreamPlayer3D = null

var _spot_idx: int = 0
var _relocate_timer: float = 18.0
var _vanish_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _is_lunging: bool = false
var _lunge_target: Vector3 = Vector3.ZERO
var _is_hidden_cooldown: bool = false


func _ready() -> void:
	_build_visual_model()
	_setup_audio()
	set_active(is_active)


func set_active(active: bool) -> void:
	is_active = active
	visible = active and not _is_hidden_cooldown
	set_process(active)
	if active and _is_authority():
		_relocate_to_next_spot(true)


func _is_authority() -> bool:
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return true
	return multiplayer.is_server()


func _process(delta: float) -> void:
	if _is_lunging and visual_root:
		global_position = global_position.lerp(_lunge_target, delta * 14.0)
		_vanish_timer -= delta
		if _vanish_timer <= 0.0:
			_is_lunging = false
			_enter_cooldown()
		return

	if not _is_authority():
		return

	if _is_hidden_cooldown:
		_cooldown_timer -= delta
		if _cooldown_timer <= 0.0:
			_is_hidden_cooldown = false
			_relocate_to_next_spot(false)
		return

	var players := _get_players()
	if not players.is_empty():
		var nearest: Node3D = null
		var best_d := INF
		for p in players:
			var d := global_position.distance_to(p.global_position)
			if d < best_d:
				best_d = d
				nearest = p

		if nearest:
			# Slowly face nearest player when unseen
			var to_p := nearest.global_position - global_position
			to_p.y = 0.0
			if to_p.length_squared() > 0.01:
				rotation.y = atan2(-to_p.x, -to_p.z)

			# Trigger jumpscare on close proximity OR flashlight beam hit
			var light_hit := false
			var f_on = nearest.get("flashlight_is_on")
			if f_on == true and best_d <= 9.5:
				var p_fwd := -nearest.global_transform.basis.z
				var dir_to_pocong := (global_position - nearest.global_position).normalized()
				if p_fwd.dot(dir_to_pocong) > 0.90:
					light_hit = true

			if best_d <= 3.0 or light_hit:
				_trigger_jumpscare(nearest.global_position)
				return

	_relocate_timer -= delta
	if _relocate_timer <= 0.0:
		_relocate_to_next_spot(false)


func _get_players() -> Array[Node3D]:
	var out: Array[Node3D] = []
	var p_root := get_tree().current_scene.get_node_or_null("Players")
	if p_root:
		for c in p_root.get_children():
			if c is Node3D and is_instance_valid(c):
				out.append(c)
	return out


func _trigger_jumpscare(player_pos: Vector3) -> void:
	var dir := (player_pos - global_position)
	dir.y = 0.0
	var lunge_to := global_position + (dir.normalized() * 1.4 if dir.length_squared() > 0.01 else Vector3.ZERO)
	if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_jumpscare.rpc(lunge_to)
	else:
		_do_jumpscare_local(lunge_to)
	jumpscare_triggered.emit(global_position)


@rpc("authority", "call_local", "reliable")
func _rpc_jumpscare(lunge_to: Vector3) -> void:
	_do_jumpscare_local(lunge_to)


func _do_jumpscare_local(lunge_to: Vector3) -> void:
	_is_lunging = true
	_lunge_target = lunge_to
	_vanish_timer = 0.55
	if audio_player:
		audio_player.play()


func _enter_cooldown() -> void:
	_is_hidden_cooldown = true
	visible = false
	_cooldown_timer = randf_range(16.0, 26.0)


func _relocate_to_next_spot(force: bool) -> void:
	var players := _get_players()
	for _attempt in range(AMBUSH_SPOTS.size()):
		_spot_idx = (_spot_idx + randi_range(1, AMBUSH_SPOTS.size() - 1)) % AMBUSH_SPOTS.size()
		var candidate := AMBUSH_SPOTS[_spot_idx]
		var too_close := false
		if not force:
			for p in players:
				if p.global_position.distance_to(candidate) < 8.0:
					too_close = true
					break
		if not too_close:
			global_position = candidate
			visible = is_active
			_relocate_timer = randf_range(22.0, 34.0)
			if not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
				_rpc_sync_spot.rpc(candidate, true)
			return


@rpc("authority", "call_remote", "reliable")
func _rpc_sync_spot(pos: Vector3, show_now: bool) -> void:
	global_position = pos
	_is_hidden_cooldown = not show_now
	visible = is_active and show_now


func _setup_audio() -> void:
	sfx_jumpscare = load("res://assets/audio/sfx_pocong_jumpscare.wav") as AudioStream
	audio_player = AudioStreamPlayer3D.new()
	audio_player.name = "PocongJumpscare3D"
	audio_player.stream = sfx_jumpscare
	audio_player.unit_size = 7.0
	audio_player.max_distance = 24.0
	audio_player.volume_db = 2.0
	audio_player.position = Vector3(0.0, 1.4, 0.0)
	add_child(audio_player)


func _build_visual_model() -> void:
	visual_root = Node3D.new()
	visual_root.name = "VisualRoot"
	add_child(visual_root)

	var mat_shroud := StandardMaterial3D.new()
	mat_shroud.albedo_color = Color(0.74, 0.72, 0.65)
	mat_shroud.roughness = 0.92

	var mat_tie := StandardMaterial3D.new()
	mat_tie.albedo_color = Color(0.45, 0.42, 0.36)
	mat_tie.roughness = 0.95

	var mat_face := StandardMaterial3D.new()
	mat_face.albedo_color = Color(0.32, 0.33, 0.30)
	mat_face.roughness = 0.9

	var mat_socket := StandardMaterial3D.new()
	mat_socket.albedo_color = Color(0.02, 0.02, 0.02)
	mat_socket.roughness = 1.0

	var mat_pupil := StandardMaterial3D.new()
	mat_pupil.albedo_color = Color(0.9, 0.9, 0.9)
	mat_pupil.emission_enabled = true
	mat_pupil.emission = Color(0.85, 0.85, 0.8)
	mat_pupil.emission_energy_multiplier = 0.7

	# Bound lower shroud (ankles to waist)
	var lower := MeshInstance3D.new()
	var lower_m := CylinderMesh.new()
	lower_m.top_radius = 0.21
	lower_m.bottom_radius = 0.13
	lower_m.height = 0.92
	lower.mesh = lower_m
	lower.material_override = mat_shroud
	lower.position = Vector3(0.0, 0.46, 0.0)
	visual_root.add_child(lower)

	# Bound upper shroud (waist to shoulders)
	var upper := MeshInstance3D.new()
	var upper_m := CylinderMesh.new()
	upper_m.top_radius = 0.18
	upper_m.bottom_radius = 0.22
	upper_m.height = 0.64
	upper.mesh = upper_m
	upper.material_override = mat_shroud
	upper.position = Vector3(0.0, 1.24, 0.0)
	visual_root.add_child(upper)

	# Shroud hood around head
	var hood := MeshInstance3D.new()
	var hood_m := SphereMesh.new()
	hood_m.radius = 0.16
	hood_m.height = 0.34
	hood.mesh = hood_m
	hood.material_override = mat_shroud
	hood.position = Vector3(0.0, 1.68, 0.02)
	visual_root.add_child(hood)

	# Iconic top knot (*pocong* bundle tie)
	var knot := MeshInstance3D.new()
	var knot_m := CylinderMesh.new()
	knot_m.top_radius = 0.09
	knot_m.bottom_radius = 0.035
	knot_m.height = 0.20
	knot.mesh = knot_m
	knot.material_override = mat_shroud
	knot.position = Vector3(0.0, 1.92, 0.02)
	visual_root.add_child(knot)

	# Rope / cloth binding rings (ankles, waist, neck, top knot)
	for tie_y in [0.16, 0.92, 1.54, 1.83]:
		var tie := MeshInstance3D.new()
		var tie_m := CylinderMesh.new()
		var r := 0.145 if tie_y < 0.5 else (0.225 if tie_y < 1.1 else (0.145 if tie_y < 1.6 else 0.05))
		tie_m.top_radius = r
		tie_m.bottom_radius = r
		tie_m.height = 0.035
		tie.mesh = tie_m
		tie.material_override = mat_tie
		tie.position = Vector3(0.0, tie_y, 0.0 if tie_y < 1.6 else 0.02)
		visual_root.add_child(tie)

	# Exposed gaunt face inside shroud opening
	var face := MeshInstance3D.new()
	var face_m := SphereMesh.new()
	face_m.radius = 0.105
	face_m.height = 0.23
	face.mesh = face_m
	face.material_override = mat_face
	face.position = Vector3(0.0, 1.67, -0.075)
	visual_root.add_child(face)

	for side in [-1.0, 1.0]:
		var sock := MeshInstance3D.new()
		var sock_m := SphereMesh.new()
		sock_m.radius = 0.026
		sock_m.height = 0.038
		sock.mesh = sock_m
		sock.material_override = mat_socket
		sock.position = Vector3(side * 0.038, 1.69, -0.165)
		visual_root.add_child(sock)

		var pupil := MeshInstance3D.new()
		var pupil_m := SphereMesh.new()
		pupil_m.radius = 0.008
		pupil_m.height = 0.016
		pupil.mesh = pupil_m
		pupil.material_override = mat_pupil
		pupil.position = Vector3(side * 0.038, 1.69, -0.185)
		visual_root.add_child(pupil)
