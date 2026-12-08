class_name HouseDoor
extends StaticBody3D

## Reusable interactable house door supporting swinging wooden doors,
## swinging iron security grilles, sliding glass panels, and sliding security grilles.
## Syncs open/close, locked rattle, and unlock state across multiplayer peers.

enum DoorKind {
	WOOD_SWING,
	GRILLE_SWING,
	GLASS_SLIDE,
	GRILLE_SLIDE,
}

var door_kind: int = DoorKind.WOOD_SWING
var door_label: String = "Door"
var door_width: float = 1.45
var door_height: float = 2.50
var swing_dir: float = 1.0
var slide_offset: Vector3 = Vector3.ZERO
var is_locked: bool = false
var required_item_id: String = ""
var is_open: bool = false

var _base_rot_y: float = 0.0
var _closed_pos: Vector3 = Vector3.ZERO
var _col_shape: CollisionShape3D = null
var _padlock_node: Node3D = null
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_open: AudioStreamWAV = null
var _sfx_locked: AudioStreamWAV = null

static var _cached_sfx_wood_creak: AudioStreamWAV = null
static var _cached_sfx_slide_track: AudioStreamWAV = null
static var _cached_sfx_metal_rattle: AudioStreamWAV = null


func _ready() -> void:
	_closed_pos = position
	_base_rot_y = rotation.y


func setup_wood_swing(width: float, height: float, swing_sign: float, label_txt: String, wood_mat: Material, trim_mat: Material, brass_mat: Material, locked: bool = false) -> void:
	door_kind = DoorKind.WOOD_SWING
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	var thick := 0.055
	_build_collision_box(Vector3(width, height, 0.065))

	# Main wooden door slab
	_add_box_part(Vector3(width, height, thick), wood_mat, Vector3(width * 0.5, height * 0.5, 0.0))

	# Recessed panel framing rails on both +/-Z faces
	var panel_w := maxf(0.28, width * 0.68)
	var upper_h := minf(0.82, height * 0.32)
	var lower_h := minf(0.72, height * 0.28)
	for sz in [-1.0, 1.0]:
		var fz := float(sz) * (thick * 0.5 + 0.006)
		_add_box_part(Vector3(panel_w, upper_h, 0.012), trim_mat, Vector3(width * 0.5, height * 0.68, fz))
		_add_box_part(Vector3(panel_w, lower_h, 0.012), trim_mat, Vector3(width * 0.5, height * 0.27, fz))

	# Brass latch plate & handles near free edge
	var knob_x := maxf(0.20, width - 0.13)
	_add_box_part(Vector3(0.05, 0.14, thick + 0.012), brass_mat, Vector3(knob_x, 1.02, 0.0))
	_add_box_part(Vector3(0.045, 0.045, thick + 0.11), brass_mat, Vector3(knob_x, 1.02, 0.0))

	_init_audio(_synth_wood_creak(), _synth_metal_rattle(), Vector3(knob_x, 1.02, 0.0))


func setup_grille_swing(width: float, height: float, swing_sign: float, label_txt: String, metal_mat: Material, brass_mat: Material, locked: bool = true) -> void:
	door_kind = DoorKind.GRILLE_SWING
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.055))
	_build_grille_visuals(width, height, metal_mat, brass_mat, true)
	_init_audio(_synth_metal_rattle(), _synth_metal_rattle(), Vector3(maxf(0.20, width - 0.12), 1.05, 0.0))


func setup_glass_slide(width: float, height: float, slide_vec: Vector3, label_txt: String, frame_mat: Material, glass_mat: Material, handle_mat: Material, locked: bool = false) -> void:
	door_kind = DoorKind.GLASS_SLIDE
	door_width = width
	door_height = height
	slide_offset = slide_vec
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.055))

	var rail := 0.065
	var frame_d := 0.048
	# Top & bottom rails
	_add_box_part(Vector3(width, rail, frame_d), frame_mat, Vector3(width * 0.5, height - rail * 0.5, 0.0))
	_add_box_part(Vector3(width, rail * 1.2, frame_d), frame_mat, Vector3(width * 0.5, rail * 0.6, 0.0))
	# Left & right vertical stiles + mid mullion bar
	var stile_h := height - rail * 2.2
	var stile_y := rail * 1.2 + stile_h * 0.5
	_add_box_part(Vector3(rail, stile_h, frame_d), frame_mat, Vector3(rail * 0.5, stile_y, 0.0))
	_add_box_part(Vector3(rail, stile_h, frame_d), frame_mat, Vector3(width - rail * 0.5, stile_y, 0.0))
	_add_box_part(Vector3(width - rail * 2.0, 0.04, frame_d * 0.85), frame_mat, Vector3(width * 0.5, 1.02, 0.0))

	# Translucent dusty glass pane
	_add_box_part(Vector3(maxf(0.1, width - rail * 2.0), maxf(0.2, stile_h), 0.014), glass_mat, Vector3(width * 0.5, stile_y, 0.0))

	# Vertical anodized pull handle on lead stile
	var handle_x := width - rail * 1.3 if slide_offset.x < 0.0 else rail * 1.3
	_add_box_part(Vector3(0.035, 0.24, frame_d + 0.045), handle_mat, Vector3(handle_x, 1.08, 0.0))

	_init_audio(_synth_slide_track(), _synth_metal_rattle(), Vector3(width * 0.5, 1.08, 0.0))


func setup_grille_slide(width: float, height: float, slide_vec: Vector3, label_txt: String, metal_mat: Material, brass_mat: Material, locked: bool = true) -> void:
	door_kind = DoorKind.GRILLE_SLIDE
	door_width = width
	door_height = height
	slide_offset = slide_vec
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.055))
	_build_grille_visuals(width, height, metal_mat, brass_mat, slide_offset.x < 0.0)
	_init_audio(_synth_slide_track(), _synth_metal_rattle(), Vector3(width * 0.5, 1.05, 0.0))


func _init_interactable() -> void:
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0


func _build_collision_box(box_sz: Vector3) -> void:
	_col_shape = CollisionShape3D.new()
	_col_shape.name = "CollisionShape3D"
	var bs := BoxShape3D.new()
	bs.size = box_sz
	_col_shape.shape = bs
	_col_shape.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	add_child(_col_shape)


func _build_grille_visuals(width: float, height: float, metal_mat: Material, brass_mat: Material, latch_on_right: bool) -> void:
	var bar := 0.042
	var bar_d := 0.040
	# Outer rectangular tubular steel frame
	_add_box_part(Vector3(width, bar, bar_d), metal_mat, Vector3(width * 0.5, height - bar * 0.5, 0.0))
	_add_box_part(Vector3(width, bar, bar_d), metal_mat, Vector3(width * 0.5, bar * 0.5, 0.0))
	var inner_h := maxf(0.2, height - bar * 2.0)
	_add_box_part(Vector3(bar, inner_h, bar_d), metal_mat, Vector3(bar * 0.5, height * 0.5, 0.0))
	_add_box_part(Vector3(bar, inner_h, bar_d), metal_mat, Vector3(width - bar * 0.5, height * 0.5, 0.0))

	# Horizontal reinforcement crossbars (lower & mid lock rail)
	_add_box_part(Vector3(maxf(0.1, width - bar * 2.0), 0.035, bar_d * 0.85), metal_mat, Vector3(width * 0.5, 0.55, 0.0))
	_add_box_part(Vector3(maxf(0.1, width - bar * 2.0), 0.055, bar_d * 0.90), metal_mat, Vector3(width * 0.5, 1.05, 0.0))

	# Vertical iron grille pickets (~14 cm spacing)
	var span := maxf(0.2, width - bar * 2.0)
	var n_bars := maxi(3, int(round(span / 0.14)) - 1)
	var step := span / float(n_bars + 1)
	for i in range(1, n_bars + 1):
		var bx := bar + float(i) * step
		_add_box_part(Vector3(0.022, inner_h, 0.022), metal_mat, Vector3(bx, height * 0.5, 0.0))

	# Latch housing, steel pull handle & padlock
	var lock_x := (width - 0.11) if latch_on_right else 0.11
	_add_box_part(Vector3(0.10, 0.16, bar_d + 0.025), metal_mat, Vector3(lock_x, 1.05, 0.0))
	_add_box_part(Vector3(0.032, 0.16, bar_d + 0.065), brass_mat, Vector3(lock_x, 1.05, 0.0))

	_padlock_node = Node3D.new()
	_padlock_node.name = "Padlock"
	_padlock_node.position = Vector3(lock_x, 0.91, 0.0)
	_padlock_node.visible = is_locked
	add_child(_padlock_node)

	var shackle := MeshInstance3D.new()
	var s_bm := BoxMesh.new()
	s_bm.size = Vector3(0.036, 0.045, 0.024)
	s_bm.material = brass_mat
	shackle.mesh = s_bm
	shackle.position = Vector3(0.0, 0.032, 0.0)
	_padlock_node.add_child(shackle)

	var body := MeshInstance3D.new()
	var b_bm := BoxMesh.new()
	b_bm.size = Vector3(0.055, 0.065, 0.038)
	b_bm.material = metal_mat
	body.mesh = b_bm
	body.position = Vector3(0.0, -0.01, 0.0)
	_padlock_node.add_child(body)


func _init_audio(open_stream: AudioStreamWAV, locked_stream: AudioStreamWAV, sfx_pos: Vector3) -> void:
	_sfx_open = open_stream
	_sfx_locked = locked_stream
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "HouseDoorSfx"
	_sfx_player.position = sfx_pos
	_sfx_player.unit_size = 4.5
	_sfx_player.max_distance = 16.0
	_sfx_player.volume_db = 0.0
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	if is_locked:
		return "%s (Locked)" % door_label
	return ("Close %s" % door_label) if is_open else ("Open %s" % door_label)


func interact(actor: Node = null) -> void:
	if is_locked:
		if actor and actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(true)
		if actor and actor.get("noise_impulse") != null and actor.get("noise_level") != null:
			actor.noise_impulse = clampf(float(actor.noise_impulse) + 0.22, 0.0, 1.0)
			actor.noise_level = clampf(float(actor.noise_level) + 0.22, 0.0, 1.0)
		var mp := get_tree().get_multiplayer() if is_inside_tree() else null
		if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
			_rpc_rattle_locked.rpc()
		else:
			_apply_rattle_locked()
		return

	if actor and actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	var noise_add := 0.28 if (door_kind == DoorKind.GRILLE_SWING or door_kind == DoorKind.GRILLE_SLIDE) else 0.14
	if actor and actor.get("noise_impulse") != null and actor.get("noise_level") != null:
		actor.noise_impulse = clampf(float(actor.noise_impulse) + noise_add, 0.0, 1.0)
		actor.noise_level = clampf(float(actor.noise_level) + noise_add, 0.0, 1.0)

	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_apply_toggle_open()


func unlock_door() -> void:
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_unlock.rpc()
	else:
		_apply_unlock()


@rpc("any_peer", "call_local", "reliable")
func _rpc_unlock() -> void:
	_apply_unlock()


func _apply_unlock() -> void:
	is_locked = false
	if _padlock_node and is_instance_valid(_padlock_node):
		_padlock_node.visible = false


@rpc("any_peer", "call_local", "reliable")
func _rpc_rattle_locked() -> void:
	_apply_rattle_locked()


func _apply_rattle_locked() -> void:
	if _sfx_player and _sfx_locked:
		_sfx_player.stream = _sfx_locked
		_sfx_player.pitch_scale = randf_range(0.95, 1.06)
		_sfx_player.play()
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	_tween = create_tween()
	if door_kind == DoorKind.GLASS_SLIDE or door_kind == DoorKind.GRILLE_SLIDE:
		var nudge := slide_offset.normalized() * 0.025
		_tween.tween_property(self, "position", _closed_pos + nudge, 0.06)
		_tween.tween_property(self, "position", _closed_pos, 0.09)
	else:
		var nudge_ang := swing_dir * deg_to_rad(2.8)
		_tween.tween_property(self, "rotation:y", _base_rot_y + nudge_ang, 0.06)
		_tween.tween_property(self, "rotation:y", _base_rot_y, 0.09)


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_open() -> void:
	_apply_toggle_open()


func _apply_toggle_open() -> void:
	is_open = not is_open
	if _sfx_player and _sfx_open:
		_sfx_player.stream = _sfx_open
		_sfx_player.pitch_scale = 0.94 if is_open else 1.06
		_sfx_player.play()
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = true
	_tween = create_tween()
	if door_kind == DoorKind.GLASS_SLIDE or door_kind == DoorKind.GRILLE_SLIDE:
		var target_pos := (_closed_pos + slide_offset) if is_open else _closed_pos
		_tween.tween_property(self, "position", target_pos, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		var target_rot_y := (_base_rot_y + swing_dir * deg_to_rad(88.0)) if is_open else _base_rot_y
		_tween.tween_property(self, "rotation:y", target_rot_y, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		if _col_shape and is_instance_valid(_col_shape):
			_col_shape.disabled = false
	)


func close_for_new_day() -> void:
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	is_open = false
	position = _closed_pos
	rotation.y = _base_rot_y
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = false


func _add_box_part(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	add_child(mi)
	return mi


func _synth_wood_creak() -> AudioStreamWAV:
	if _cached_sfx_wood_creak != null:
		return _cached_sfx_wood_creak
	var mix_rate := 22050
	var dur := 0.22
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := exp(-t * 14.0)
		var freq := 142.0 + sin(t * 28.0) * 18.0
		var sig := (sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 2.1 * t) * 0.25) * env * 0.48
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_wood_creak = wav
	return wav


func _synth_slide_track() -> AudioStreamWAV:
	if _cached_sfx_slide_track != null:
		return _cached_sfx_slide_track
	var mix_rate := 22050
	var dur := 0.30
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	var lp := 0.0
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.55
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.14)
		var hum := sin(TAU * 115.0 * t) * 0.25
		var sig := (lp * 0.75 + hum) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_slide_track = wav
	return wav


func _synth_metal_rattle() -> AudioStreamWAV:
	if _cached_sfx_metal_rattle != null:
		return _cached_sfx_metal_rattle
	var mix_rate := 22050
	var dur := 0.20
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var clank1 := exp(-t * 28.0)
		var clank2 := exp(-maxf(0.0, t - 0.07) * 30.0) if t >= 0.07 else 0.0
		var ring := sin(TAU * 620.0 * t) * 0.55 + sin(TAU * 985.0 * t) * 0.40 + sin(TAU * 1490.0 * t) * 0.25
		var sig := ring * (clank1 + clank2 * 0.85) * 0.38
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_metal_rattle = wav
	return wav
