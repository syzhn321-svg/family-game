class_name TunnelHatch
extends StaticBody3D

## Permanently sealed floor grate / trapdoor for UndergroundTunnel endpoints.
## Requires holding the Crowbar ("crowbar", not consumed) to pry open.
## When `outside_only` is true (e.g. ShackTunnelExit), actors underneath
## (`global_position.y < outside_min_y`) cannot pry it open even with the Crowbar.

var hatch_id: String = ""
var hatch_label: String = "Tunnel Hatch"
var outside_only: bool = false
var outside_min_y: float = -0.35
var required_item_id: String = "crowbar"
var is_sealed: bool = true

var _pivot: Node3D = null
var _panel_collider: CollisionShape3D = null
var _seal_bar_nodes: Array[Node3D] = []
var _closed_rot: Vector3 = Vector3.ZERO
var _open_rot: Vector3 = Vector3(0.0, 0.0, 1.85)
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null

static var _cached_pry_stream: AudioStreamWAV = null
static var _cached_rattle_stream: AudioStreamWAV = null


func _ready() -> void:
	add_to_group("interactable")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0


func setup(
	p_id: String,
	p_label: String,
	p_pivot: Node3D,
	p_panel_collider: CollisionShape3D,
	p_seal_bars: Array[Node3D],
	p_open_rot: Vector3,
	p_outside_only: bool = false,
	p_outside_min_y: float = -0.35
) -> void:
	hatch_id = p_id
	hatch_label = p_label
	_pivot = p_pivot
	_panel_collider = p_panel_collider
	_seal_bar_nodes = p_seal_bars
	_closed_rot = _pivot.rotation if _pivot != null else Vector3.ZERO
	_open_rot = p_open_rot
	outside_only = p_outside_only
	outside_min_y = p_outside_min_y

	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "HatchSfx"
	_sfx_player.max_distance = 18.0
	_sfx_player.unit_size = 2.6
	_sfx_player.volume_db = -3.0
	_sfx_player.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	if not is_sealed:
		return ""
	return "[E] %s (Sealed Tight - Needs Crowbar)" % hatch_label


func get_interact_prompt_for(actor: Node) -> String:
	if not is_sealed:
		return ""
	if outside_only and actor is Node3D and (actor as Node3D).global_position.y < outside_min_y:
		return "[E] %s (Bolted From Above - Shack Only)" % hatch_label
	var carried: String = str(actor.get("carried_item_id")) if actor != null else ""
	if carried == required_item_id:
		return "[E] Pry Open %s [Crowbar]" % hatch_label
	return "[E] %s (Sealed Tight - Needs Crowbar)" % hatch_label


func interact(actor: Node) -> void:
	if not is_sealed:
		return

	var is_local_actor: bool = actor != null and (not multiplayer.has_multiplayer_peer() or actor.is_multiplayer_authority())

	if outside_only and actor is Node3D and (actor as Node3D).global_position.y < outside_min_y:
		if actor.has_method("play_door_reach_anim"):
			actor.call("play_door_reach_anim", true)
		if is_local_actor:
			_add_actor_noise(actor, 0.18)
			if actor.has_method("show_hint_notice"):
				actor.call("show_hint_notice", "%s is bolted shut from inside the Storage Shack above." % hatch_label)
		_trigger_rattle()
		return

	var carried: String = str(actor.get("carried_item_id")) if actor != null else ""
	if carried != required_item_id:
		if actor != null and actor.has_method("play_door_reach_anim"):
			actor.call("play_door_reach_anim", true)
		if is_local_actor:
			_add_actor_noise(actor, 0.16)
			if actor.has_method("show_hint_notice"):
				actor.call("show_hint_notice", "%s is sealed tight. Bring a Crowbar to pry it open." % hatch_label)
		_trigger_rattle()
		return

	# Valid pry with Crowbar (Crowbar is reusable and NOT consumed).
	if actor != null and actor.has_method("play_door_reach_anim"):
		actor.call("play_door_reach_anim", false)
	if is_local_actor:
		_add_actor_noise(actor, 0.42)
		if actor.has_method("show_hotbar_feedback"):
			actor.call("show_hotbar_feedback", "Pried open %s (Crowbar kept)" % hatch_label)

	if multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		_rpc_pry_open.rpc()
	else:
		_apply_pry_open(true)


func _add_actor_noise(actor: Node, amount: float) -> void:
	if actor == null:
		return
	var cur_impulse: float = float(actor.get("noise_impulse"))
	var cur_level: float = float(actor.get("noise_level"))
	actor.set("noise_impulse", clampf(cur_impulse + amount, 0.0, 1.0))
	actor.set("noise_level", clampf(cur_level + amount, 0.0, 1.0))


func _trigger_rattle() -> void:
	if multiplayer.has_multiplayer_peer() and multiplayer.get_peers().size() > 0:
		_rpc_rattle.rpc()
	else:
		_play_rattle_fx()


@rpc("any_peer", "call_local", "reliable")
func _rpc_rattle() -> void:
	_play_rattle_fx()


@rpc("any_peer", "call_local", "reliable")
func _rpc_pry_open() -> void:
	_apply_pry_open(true)


func _apply_pry_open(animate: bool) -> void:
	if not is_sealed:
		return
	is_sealed = false

	# Keep hatch un-interactable once pried open so crouching through is unobstructed.
	remove_from_group("interactable")
	set_meta("interactable", false)
	collision_layer = 0

	if _panel_collider != null:
		_panel_collider.set_deferred("disabled", true)

	for bar in _seal_bar_nodes:
		if is_instance_valid(bar):
			bar.visible = false

	if _tween != null and _tween.is_valid():
		_tween.kill()

	if animate:
		_play_pry_fx()
		if _pivot != null:
			_tween = create_tween()
			_tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_pivot, "rotation", _open_rot, 0.45)
	else:
		if _pivot != null:
			_pivot.rotation = _open_rot


func get_state_dict() -> Dictionary:
	return {"sealed": is_sealed}


func apply_state_dict(state: Dictionary) -> void:
	var want_sealed: bool = bool(state.get("sealed", true))
	if not want_sealed and is_sealed:
		_apply_pry_open(false)


func _play_rattle_fx() -> void:
	if _sfx_player != null:
		_sfx_player.stream = _get_rattle_stream()
		_sfx_player.pitch_scale = randf_range(0.94, 1.06)
		_sfx_player.play()
	if _pivot != null and is_sealed:
		if _tween != null and _tween.is_valid():
			_tween.kill()
		_tween = create_tween()
		_tween.tween_property(_pivot, "rotation", _closed_rot + Vector3(0.0, 0.0, 0.04), 0.05)
		_tween.tween_property(_pivot, "rotation", _closed_rot - Vector3(0.0, 0.0, 0.025), 0.06)
		_tween.tween_property(_pivot, "rotation", _closed_rot, 0.06)


func _play_pry_fx() -> void:
	if _sfx_player != null:
		_sfx_player.stream = _get_pry_stream()
		_sfx_player.pitch_scale = randf_range(0.95, 1.05)
		_sfx_player.play()


static func _get_pry_stream() -> AudioStreamWAV:
	if _cached_pry_stream != null:
		return _cached_pry_stream
	var sample_rate: int = 22050
	var duration: float = 0.42
	var total: int = int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 44109
	for i in range(total):
		var t: float = float(i) / float(sample_rate)
		var snap_env: float = exp(-t * 24.0)
		var creak_env: float = clampf(t / 0.05, 0.0, 1.0) * exp(-maxf(t - 0.05, 0.0) * 6.5)
		var metallic: float = sin(TAU * (310.0 - 95.0 * t) * t) * 0.45 + sin(TAU * 790.0 * t) * 0.25
		var scrape: float = rng.randf_range(-1.0, 1.0) * 0.42
		var sig: float = (metallic * creak_env + scrape * snap_env) * 0.75
		var sample_i: int = clampi(int(sig * 32767.0), -32768, 32767)
		data[i * 2] = sample_i & 0xFF
		data[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = data
	_cached_pry_stream = wav
	return wav


static func _get_rattle_stream() -> AudioStreamWAV:
	if _cached_rattle_stream != null:
		return _cached_rattle_stream
	var sample_rate: int = 22050
	var duration: float = 0.22
	var total: int = int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90821
	for i in range(total):
		var t: float = float(i) / float(sample_rate)
		var pulse1: float = exp(-t * 36.0)
		var pulse2: float = exp(-maxf(t - 0.085, 0.0) * 38.0) if t > 0.085 else 0.0
		var clang: float = sin(TAU * 245.0 * t) * 0.45 + sin(TAU * 520.0 * t) * 0.25 + rng.randf_range(-0.35, 0.35)
		var sig: float = clang * (pulse1 + pulse2 * 0.85) * 0.72
		var sample_i: int = clampi(int(sig * 32767.0), -32768, 32767)
		data[i * 2] = sample_i & 0xFF
		data[i * 2 + 1] = (sample_i >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = data
	_cached_rattle_stream = wav
	return wav
