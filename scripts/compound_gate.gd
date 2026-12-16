class_name CompoundGate
extends Node3D

## Interactable Perimeter Main Gate (Front or Back) with multi-step escape locks.
## - FrontMainGate: Chain (Bolt Cutter) + Front Gate Padlock (Front Gate Key) + Fuse Box / Auto-Gate Switch (Gate Fuse -> powers 100m driveway streetlights)
## - BackMainGate: Chain (Bolt Cutter) + Back Gate Padlock (Back Gate Key) + Rusted Latch (Crowbar)
## Also supports smash_open() for the Garage Car escape route.

class GateInteractBox extends StaticBody3D:
	var gate_owner: CompoundGate = null
	var role: String = "center"  # "center" or "control"

	func get_interact_prompt() -> String:
		if gate_owner:
			return gate_owner.get_prompt_for(role, null)
		return ""

	func get_interact_prompt_for(actor: Node) -> String:
		if gate_owner:
			return gate_owner.get_prompt_for(role, actor)
		return ""

	func interact(actor: Node = null) -> void:
		if gate_owner:
			gate_owner.interact_from(role, actor)


var is_front_gate: bool = true
var has_chain: bool = true
var has_padlock: bool = true
var has_rusted_latch: bool = false
var requires_power: bool = false
var is_powered: bool = false
var is_open: bool = false
var is_smashed: bool = false

var gate_left: Node3D = null
var gate_right: Node3D = null
var col_left: CollisionShape3D = null
var col_right: CollisionShape3D = null

var _center_col: CollisionShape3D = null
var _chain_vis: Node3D = null
var _padlock_vis: Node3D = null
var _latch_vis: Node3D = null
var _fuse_led_mat: StandardMaterial3D = null
var _streetlights: Array = []
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_clank: AudioStreamWAV = null
var _sfx_motor: AudioStreamWAV = null


func setup(
	p_is_front: bool,
	z_pos: float,
	left_x: float,
	right_x: float,
	p_gate_left: Node3D,
	p_gate_right: Node3D,
	p_col_left: CollisionShape3D,
	p_col_right: CollisionShape3D
) -> void:
	is_front_gate = p_is_front
	requires_power = p_is_front
	has_chain = true
	has_padlock = true
	has_rusted_latch = not p_is_front
	is_powered = false
	is_open = false
	is_smashed = false

	gate_left = p_gate_left
	gate_right = p_gate_right
	col_left = p_col_left
	col_right = p_col_right

	var mid_x := (left_x + right_x) * 0.5
	var mat_steel := _make_mat(Color(0.16, 0.17, 0.19), 0.45, 0.78)
	var mat_brass := _make_mat(Color(0.76, 0.58, 0.24), 0.32, 0.85)
	var mat_rust := _make_mat(Color(0.42, 0.22, 0.12), 0.82, 0.35)

	# --- 1. Center Gate Lock Hitbox + Visual Chain / Padlock / Latch ---
	var center_box := GateInteractBox.new()
	center_box.name = "GateCenterInteract"
	center_box.gate_owner = self
	center_box.role = "center"
	center_box.position = Vector3(mid_x, 0.95, z_pos)
	center_box.collision_layer = 1
	center_box.collision_mask = 0
	center_box.add_to_group("interactable")
	center_box.set_meta("interactable", true)
	add_child(center_box)

	_center_col = CollisionShape3D.new()
	var c_bs := BoxShape3D.new()
	c_bs.size = Vector3(2.4, 1.5, 0.55)
	_center_col.shape = c_bs
	center_box.add_child(_center_col)

	# Chain wrapped around the two meeting gate posts
	_chain_vis = Node3D.new()
	_chain_vis.name = "ChainVisual"
	_chain_vis.position = Vector3(mid_x, 0.90, z_pos)
	add_child(_chain_vis)
	for dy in [-0.04, 0.04]:
		_chain_vis.add_child(_make_box(Vector3(0.46, 0.045, 0.14), mat_steel, Vector3(0.0, dy, 0.0)))
	for lx in [-0.16, -0.05, 0.05, 0.16]:
		_chain_vis.add_child(_make_box(Vector3(0.05, 0.09, 0.16), mat_steel, Vector3(lx, 0.0, 0.0)))

	# Heavy brass padlock hanging below chain
	_padlock_vis = Node3D.new()
	_padlock_vis.name = "PadlockVisual"
	_padlock_vis.position = Vector3(mid_x, 0.74, z_pos)
	add_child(_padlock_vis)
	_padlock_vis.add_child(_make_box(Vector3(0.11, 0.13, 0.15), mat_brass, Vector3.ZERO))
	_padlock_vis.add_child(_make_box(Vector3(0.08, 0.07, 0.12), mat_steel, Vector3(0.0, 0.09, 0.0)))

	# Rusted slide latch bar (Back Gate only)
	if has_rusted_latch:
		_latch_vis = Node3D.new()
		_latch_vis.name = "RustedLatchVisual"
		_latch_vis.position = Vector3(mid_x, 1.15, z_pos)
		add_child(_latch_vis)
		_latch_vis.add_child(_make_box(Vector3(0.56, 0.07, 0.14), mat_rust, Vector3.ZERO))
		_latch_vis.add_child(_make_box(Vector3(0.08, 0.15, 0.16), mat_rust, Vector3(-0.22, 0.0, 0.0)))
		_latch_vis.add_child(_make_box(Vector3(0.08, 0.15, 0.16), mat_rust, Vector3(0.22, 0.0, 0.0)))

	# --- 2. Front Gate Electric Auto-Gate Control Box (Left Pillar, Yard Side) ---
	if is_front_gate:
		var ctrl_pos := Vector3(left_x, 1.16, z_pos + 0.42)
		var ctrl_box := GateInteractBox.new()
		ctrl_box.name = "AutoGateControlBox"
		ctrl_box.gate_owner = self
		ctrl_box.role = "control"
		ctrl_box.position = ctrl_pos
		ctrl_box.collision_layer = 1
		ctrl_box.collision_mask = 0
		ctrl_box.add_to_group("interactable")
		ctrl_box.set_meta("interactable", true)
		add_child(ctrl_box)

		var ctrl_col := CollisionShape3D.new()
		var ctrl_bs := BoxShape3D.new()
		ctrl_bs.size = Vector3(0.42, 0.56, 0.28)
		ctrl_col.shape = ctrl_bs
		ctrl_box.add_child(ctrl_col)

		var mat_panel := _make_mat(Color(0.26, 0.28, 0.30), 0.60, 0.45)
		var mat_btn := _make_mat(Color(0.75, 0.78, 0.80), 0.35, 0.70)
		_fuse_led_mat = StandardMaterial3D.new()
		_fuse_led_mat.albedo_color = Color(0.85, 0.15, 0.15)
		_fuse_led_mat.emission_enabled = true
		_fuse_led_mat.emission = Color(0.85, 0.12, 0.12)
		_fuse_led_mat.emission_energy_multiplier = 0.8

		ctrl_box.add_child(_make_box(Vector3(0.32, 0.44, 0.12), mat_panel, Vector3.ZERO))
		ctrl_box.add_child(_make_box(Vector3(0.06, 0.06, 0.04), _fuse_led_mat, Vector3(0.0, 0.12, 0.07)))
		ctrl_box.add_child(_make_box(Vector3(0.09, 0.09, 0.05), mat_btn, Vector3(0.0, -0.04, 0.07)))

	_sfx_clank = _synth_tone(320.0, 0.18)
	_sfx_motor = _synth_motor(1.4)
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "CompoundGateSfx"
	_sfx_player.position = Vector3(mid_x, 1.0, z_pos)
	_sfx_player.unit_size = 6.0
	_sfx_player.max_distance = 32.0
	add_child(_sfx_player)


func set_streetlights(lights: Array) -> void:
	_streetlights = lights
	_apply_streetlight_power()


func _apply_streetlight_power() -> void:
	for pole in _streetlights:
		if not is_instance_valid(pole):
			continue
		var spot := pole.get_node_or_null("StreetSpot") as SpotLight3D
		if spot:
			spot.visible = is_powered
		var bulb := pole.get_node_or_null("StreetBulb") as MeshInstance3D
		if bulb and bulb.mesh is BoxMesh:
			var bm := bulb.mesh as BoxMesh
			if bm.material is StandardMaterial3D:
				var mat := bm.material as StandardMaterial3D
				if is_powered:
					mat.albedo_color = Color(1.0, 0.92, 0.75)
					mat.emission_enabled = true
					mat.emission = Color(1.0, 0.92, 0.75)
					mat.emission_energy_multiplier = 2.5
				else:
					mat.albedo_color = Color(0.18, 0.19, 0.21)
					mat.emission_enabled = false


func get_prompt_for(role: String, actor: Node) -> String:
	if is_open or is_smashed:
		return ""
	var carried := str(actor.get("carried_item_id")) if actor != null else ""

	if role == "control":
		if not is_powered:
			if carried == "gate_fuse":
				return "Install Gate Fuse"
			return "Gate Fuse Box (Needs Gate Fuse)"
		if has_chain or has_padlock:
			return "Auto-Gate Switch (Remove Chain and Padlock First)"
		return "Press Auto-Gate Switch"

	# Center gate hitbox
	if has_chain and carried == "bolt_cutter":
		return "Cut Gate Chain (Bolt Cutter)"
	var needed_key := "key_front_gate" if is_front_gate else "key_back_gate"
	if has_padlock and carried == needed_key:
		return "Unlock Gate Padlock"
	if has_rusted_latch and carried == "crowbar":
		return "Pry Rusted Latch (Crowbar)"

	var missing: Array[String] = []
	if has_chain:
		missing.append("Bolt Cutter")
	if has_padlock:
		missing.append("Front Gate Key" if is_front_gate else "Back Gate Key")
	if has_rusted_latch:
		missing.append("Crowbar")
	if not missing.is_empty():
		return "Locked Gate (Needs %s)" % ", ".join(missing)

	if is_front_gate:
		if not is_powered:
			return "Auto-Gate Has No Power (Need Gate Fuse)"
		return "Use Auto-Gate Switch on Left Pillar"
	return "Open Back Main Gate"


func interact_from(role: String, actor: Node) -> void:
	if is_open or is_smashed or actor == null or not actor.is_multiplayer_authority():
		return
	var carried := str(actor.get("carried_item_id"))

	if role == "control":
		if not is_powered:
			if carried == "gate_fuse":
				if actor.has_method("consume_carried_item"):
					actor.consume_carried_item()
				if actor.has_method("play_door_reach_anim"):
					actor.play_door_reach_anim(false)
				if actor.has_method("show_hotbar_feedback"):
					actor.show_hotbar_feedback("Power Restored to Gate and Driveway")
				_sync_action("power_on")
			else:
				if actor.has_method("play_door_reach_anim"):
					actor.play_door_reach_anim(true)
				if actor.has_method("show_hint_notice"):
					actor.show_hint_notice("Fuse box is dead, needs a Gate Fuse.")
			return
		if has_chain or has_padlock:
			if actor.has_method("play_door_reach_anim"):
				actor.play_door_reach_anim(true)
			if actor.has_method("show_hint_notice"):
				actor.show_hint_notice("Remove the gate chain and padlock first.")
			return
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(false)
		if actor.get("noise_impulse") != null and actor.get("noise_level") != null:
			actor.noise_impulse = clampf(float(actor.noise_impulse) + 0.45, 0.0, 1.0)
			actor.noise_level = clampf(float(actor.noise_level) + 0.45, 0.0, 1.0)
		_sync_action("open_gate")
		return

	# Center gate interaction
	if has_chain and carried == "bolt_cutter":
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(false)
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Gate Chain Cut")
		_sync_action("cut_chain")
		return

	var needed_key := "key_front_gate" if is_front_gate else "key_back_gate"
	if has_padlock and carried == needed_key:
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(false)
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Gate Padlock Unlocked")
		_sync_action("unlock_padlock")
		return

	if has_rusted_latch and carried == "crowbar":
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(false)
		if actor.has_method("show_hotbar_feedback"):
			actor.show_hotbar_feedback("Rusted Latch Pried Open")
		_sync_action("pry_latch")
		return

	if has_chain or has_padlock or has_rusted_latch:
		if actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(true)
		if actor.has_method("show_hint_notice"):
			actor.show_hint_notice(get_prompt_for("center", actor))
		return

	if is_front_gate:
		if actor.has_method("show_hint_notice"):
			actor.show_hint_notice("Auto-gate needs power and the left pillar switch." if not is_powered else "Press the Auto-Gate Switch on the left pillar.")
		return

	# Back gate: all physical obstacles cleared -> open manually
	if actor.has_method("play_door_reach_anim"):
		actor.play_door_reach_anim(false)
	_sync_action("open_gate")


func smash_open() -> void:
	_sync_action("smash_open")


func _sync_action(action: String) -> void:
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_gate_action.rpc(action)
	else:
		_apply_gate_action(action)


@rpc("any_peer", "call_local", "reliable")
func _rpc_gate_action(action: String) -> void:
	_apply_gate_action(action)


func _apply_gate_action(action: String) -> void:
	match action:
		"cut_chain":
			has_chain = false
			if _chain_vis and is_instance_valid(_chain_vis):
				_chain_vis.visible = false
			_play_sfx(_sfx_clank, 1.12)
		"unlock_padlock":
			has_padlock = false
			if _padlock_vis and is_instance_valid(_padlock_vis):
				_padlock_vis.visible = false
			_play_sfx(_sfx_clank, 1.25)
		"pry_latch":
			has_rusted_latch = false
			if _latch_vis and is_instance_valid(_latch_vis):
				_latch_vis.visible = false
			_play_sfx(_sfx_clank, 0.90)
		"power_on":
			is_powered = true
			if _fuse_led_mat:
				_fuse_led_mat.albedo_color = Color(0.18, 0.90, 0.28)
				_fuse_led_mat.emission = Color(0.18, 0.92, 0.30)
				_fuse_led_mat.emission_energy_multiplier = 1.6
			_apply_streetlight_power()
			_play_sfx(_sfx_clank, 1.45)
		"open_gate":
			if is_open or is_smashed:
				return
			is_open = true
			_disable_gate_blocking()
			_play_sfx(_sfx_motor, 1.0)
			if _tween and is_instance_valid(_tween):
				_tween.kill()
			_tween = create_tween().set_parallel(true)
			var dur := 2.4 if is_front_gate else 2.6
			if gate_left and is_instance_valid(gate_left):
				_tween.tween_property(gate_left, "rotation_degrees:y", -95.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			if gate_right and is_instance_valid(gate_right):
				_tween.tween_property(gate_right, "rotation_degrees:y", 275.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		"smash_open":
			if is_smashed:
				return
			is_smashed = true
			is_open = true
			has_chain = false
			has_padlock = false
			has_rusted_latch = false
			if _chain_vis and is_instance_valid(_chain_vis):
				_chain_vis.visible = false
			if _padlock_vis and is_instance_valid(_padlock_vis):
				_padlock_vis.visible = false
			if _latch_vis and is_instance_valid(_latch_vis):
				_latch_vis.visible = false
			_disable_gate_blocking()
			_play_sfx(_sfx_clank, 0.65)
			if _tween and is_instance_valid(_tween):
				_tween.kill()
			_tween = create_tween().set_parallel(true)
			if gate_left and is_instance_valid(gate_left):
				_tween.tween_property(gate_left, "rotation_degrees:y", 108.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			if gate_right and is_instance_valid(gate_right):
				_tween.tween_property(gate_right, "rotation_degrees:y", 72.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _disable_gate_blocking() -> void:
	if col_left and is_instance_valid(col_left):
		col_left.disabled = true
	if col_right and is_instance_valid(col_right):
		col_right.disabled = true
	if _center_col and is_instance_valid(_center_col):
		_center_col.disabled = true


func _play_sfx(stream: AudioStream, pitch: float) -> void:
	if _sfx_player and is_instance_valid(_sfx_player) and _sfx_player.is_inside_tree() and stream:
		_sfx_player.stream = stream
		_sfx_player.pitch_scale = pitch
		_sfx_player.play()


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


func _synth_tone(freq: float, dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(rate)
		var env := exp(-t * 18.0)
		var sig := (sin(TAU * freq * t) * 0.55 + sin(TAU * freq * 2.2 * t) * 0.3) * env * 0.5
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav


func _synth_motor(dur: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * float(rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.35
		var sig := (sin(TAU * 95.0 * t) * 0.6 + sin(TAU * 190.0 * t) * 0.25) * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
