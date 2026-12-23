class_name UnderStairSafe
extends StaticBody3D

## Steel 4-digit combination safe bolted inside the main hanging wall cabinet
## in the under-stair storeroom (Stor Bawah Tangga).
## Wrong entries emit a loud beep audible to the Pontianak.
## Unlocking opens the door (synced via RPC) and reveals the reusable 3-key Estate Keyring.

const ITEM_MODELS_SCRIPT := preload("res://scripts/item_models.gd")
const KEYRING_ITEM_ID: String = "easter_egg_keyring"

var safe_code: String = "4827"
var is_unlocked: bool = false
var keyring_taken: bool = false

var _door_pivot: Node3D = null
var _led_mat: StandardMaterial3D = null
var _keyring_visual: Node3D = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_unlock: AudioStreamWAV = null
var _sfx_wrong: AudioStreamWAV = null
var _sfx_pickup: AudioStreamWAV = null
var _door_tween: Tween = null


func setup(p_code: String = "4827") -> void:
	safe_code = p_code
	add_to_group("interactable")
	add_to_group("under_stair_safes")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	var col := CollisionShape3D.new()
	col.name = "SafeCollider"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.46, 0.42, 0.34)
	col.shape = bs
	col.position = Vector3(0.0, 0.21, 0.0)
	add_child(col)

	var mat_steel := _make_mat(Color(0.16, 0.17, 0.19), 0.48, 0.72)
	var mat_steel_dark := _make_mat(Color(0.09, 0.10, 0.11), 0.58, 0.65)
	var mat_brass := _make_mat(Color(0.76, 0.60, 0.24), 0.30, 0.85)
	var mat_felt := _make_mat(Color(0.24, 0.10, 0.10), 0.94, 0.0)

	# Merged hollow steel safe body (back, bottom, top, left, right, inner felt shelf)
	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 0.46
	var h := 0.42
	var d := 0.34
	var t := 0.032
	_append_box(st_body, Vector3(w, h, t), Vector3(0.0, h * 0.5, -d * 0.5 + t * 0.5), mat_steel.albedo_color)
	_append_box(st_body, Vector3(w, t, d - t), Vector3(0.0, t * 0.5, t * 0.5), mat_steel.albedo_color)
	_append_box(st_body, Vector3(w, t, d - t), Vector3(0.0, h - t * 0.5, t * 0.5), mat_steel.albedo_color)
	_append_box(st_body, Vector3(t, h - t * 2.0, d - t), Vector3(-w * 0.5 + t * 0.5, h * 0.5, t * 0.5), mat_steel.albedo_color)
	_append_box(st_body, Vector3(t, h - t * 2.0, d - t), Vector3(w * 0.5 - t * 0.5, h * 0.5, t * 0.5), mat_steel.albedo_color)
	_append_box(st_body, Vector3(w - t * 2.0 - 0.01, 0.012, d - t - 0.05), Vector3(0.0, t + 0.006, 0.01), mat_felt.albedo_color)
	var body_mesh := st_body.commit()
	var body_mi := MeshInstance3D.new()
	body_mi.name = "BodyMesh"
	body_mi.mesh = body_mesh
	body_mi.material_override = _make_vcol_mat(0.50, 0.65)
	add_child(body_mi)

	# Hinged steel door pivoted at left edge (-w/2 + t/2, 0, d/2 - 0.018)
	_door_pivot = Node3D.new()
	_door_pivot.name = "DoorPivot"
	_door_pivot.position = Vector3(-w * 0.5 + t * 0.7, 0.0, d * 0.5 - 0.018)
	add_child(_door_pivot)

	var dw := w - t * 1.4
	var dh := h - t * 1.4
	var st_door := SurfaceTool.new()
	st_door.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_door, Vector3(dw, dh, 0.030), Vector3(dw * 0.5, h * 0.5, 0.0), mat_steel.albedo_color)
	# Keypad panel faceplate
	_append_box(st_door, Vector3(0.11, 0.14, 0.016), Vector3(dw * 0.64, h * 0.54, 0.020), mat_steel_dark.albedo_color)
	# Small keypad button grid relief
	for r in range(4):
		for c in range(3):
			_append_box(
				st_door,
				Vector3(0.020, 0.018, 0.008),
				Vector3(dw * 0.64 + (c - 1) * 0.028, h * 0.58 - r * 0.025, 0.030),
				Color(0.58, 0.60, 0.64)
			)
	# Brass handle lever
	_append_box(st_door, Vector3(0.038, 0.038, 0.022), Vector3(dw * 0.28, h * 0.50, 0.024), mat_brass.albedo_color)
	_append_box(st_door, Vector3(0.075, 0.020, 0.016), Vector3(dw * 0.28 + 0.026, h * 0.50, 0.038), mat_brass.albedo_color)
	# Left hinges
	for hy in [0.10, 0.32]:
		_append_box(st_door, Vector3(0.020, 0.048, 0.024), Vector3(0.0, hy, 0.016), mat_steel_dark.albedo_color)
	var door_mi := MeshInstance3D.new()
	door_mi.name = "DoorMesh"
	door_mi.mesh = st_door.commit()
	door_mi.material_override = _make_vcol_mat(0.46, 0.72)
	_door_pivot.add_child(door_mi)

	# Status LED (glows amber locked, flashes red on error, green unlocked)
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.92, 0.58, 0.14)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.92, 0.58, 0.14)
	_led_mat.emission_energy_multiplier = 1.6
	_led_mat.roughness = 0.25
	var led_mi := MeshInstance3D.new()
	led_mi.name = "LedMesh"
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.032, 0.014, 0.010)
	lbm.material = _led_mat
	led_mi.mesh = lbm
	led_mi.position = Vector3(dw * 0.64, h * 0.65, 0.030)
	led_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_door_pivot.add_child(led_mi)

	# Visual 3-Key Estate Keyring resting on the felt floor inside the safe
	_keyring_visual = ITEM_MODELS_SCRIPT.build_easter_egg_keyring()
	if _keyring_visual:
		_keyring_visual.name = "KeyringVisual"
		_keyring_visual.position = Vector3(0.0, t + 0.035, 0.02)
		_keyring_visual.rotation_degrees = Vector3(82.0, 18.0, 0.0)
		_keyring_visual.scale = Vector3(1.15, 1.15, 1.15)
		add_child(_keyring_visual)

	_sfx_unlock = _synth_unlock_clunk()
	_sfx_wrong = _synth_wrong_beep()
	_sfx_pickup = _synth_key_jingle()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "SafeSfx"
	_sfx_player.position = Vector3(0.0, h * 0.5, d * 0.5)
	_sfx_player.unit_size = 5.0
	_sfx_player.max_distance = 20.0
	_sfx_player.volume_db = 2.0
	add_child(_sfx_player)


func set_safe_code(code: String) -> void:
	if code.length() == 4:
		safe_code = code


func get_interact_prompt() -> String:
	if not is_unlocked:
		return "Open Combination Safe"
	if not keyring_taken:
		return "Take Estate Keyring (3 Keys)"
	return ""


func interact(actor: Node = null) -> void:
	if actor == null:
		return
	if not is_unlocked:
		if actor.has_method("open_safe_keypad"):
			actor.call("open_safe_keypad", self)
		return
	if not keyring_taken:
		if actor.has_method("pickup_item"):
			var picked: bool = bool(actor.call("pickup_item", KEYRING_ITEM_ID))
			if picked:
				var mp := get_tree().get_multiplayer() if is_inside_tree() else null
				if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
					_rpc_take_keyring.rpc()
				else:
					_rpc_take_keyring()
				if actor.has_method("show_hotbar_feedback"):
					actor.call("show_hotbar_feedback", "Picked up Estate Keyring (3 Keys)")


func submit_code(entered: String, actor: Node = null) -> bool:
	if is_unlocked:
		return true
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	var is_net: bool = mp != null and mp.multiplayer_peer != null and not (mp.multiplayer_peer is OfflineMultiplayerPeer)
	if entered == safe_code:
		if is_net:
			_rpc_unlock_safe.rpc()
		else:
			_rpc_unlock_safe()
		if actor and actor.has_method("show_hotbar_feedback"):
			actor.call("show_hotbar_feedback", "Safe Unlocked")
		return true

	# Wrong code: loud alert beep audible to the Pontianak
	if is_net:
		_rpc_wrong_code.rpc()
	else:
		_rpc_wrong_code()
	if actor:
		if actor.get("noise_impulse") != null:
			actor.set("noise_impulse", clampf(float(actor.get("noise_impulse")) + 0.65, 0.0, 1.0))
		if actor.get("noise_level") != null:
			actor.set("noise_level", clampf(float(actor.get("noise_level")) + 0.65, 0.0, 1.0))
		if actor.has_method("show_hotbar_feedback"):
			actor.call("show_hotbar_feedback", "Wrong Code")
	return false


@rpc("any_peer", "call_local", "reliable")
func _rpc_unlock_safe() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	if _led_mat:
		_led_mat.albedo_color = Color(0.18, 0.90, 0.34)
		_led_mat.emission = Color(0.18, 0.90, 0.34)
	if _sfx_player and _sfx_unlock:
		_sfx_player.stream = _sfx_unlock
		_sfx_player.volume_db = 2.0
		_sfx_player.play()
	if _door_pivot and is_instance_valid(_door_pivot):
		if _door_tween and is_instance_valid(_door_tween):
			_door_tween.kill()
		_door_tween = create_tween()
		_door_tween.tween_property(_door_pivot, "rotation:y", deg_to_rad(-105.0), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


@rpc("any_peer", "call_local", "reliable")
func _rpc_wrong_code() -> void:
	if _sfx_player and _sfx_wrong:
		_sfx_player.stream = _sfx_wrong
		_sfx_player.volume_db = 5.5
		_sfx_player.play()
	if _led_mat:
		_led_mat.albedo_color = Color(0.98, 0.16, 0.14)
		_led_mat.emission = Color(0.98, 0.16, 0.14)
		if is_inside_tree():
			get_tree().create_timer(0.85).timeout.connect(func() -> void:
				if is_instance_valid(self) and not is_unlocked and _led_mat:
					_led_mat.albedo_color = Color(0.92, 0.58, 0.14)
					_led_mat.emission = Color(0.92, 0.58, 0.14)
			)


@rpc("any_peer", "call_local", "reliable")
func _rpc_take_keyring() -> void:
	keyring_taken = true
	if _keyring_visual and is_instance_valid(_keyring_visual):
		_keyring_visual.visible = false
	if _sfx_player and _sfx_pickup:
		_sfx_player.stream = _sfx_pickup
		_sfx_player.volume_db = 1.0
		_sfx_player.play()


func _make_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _make_vcol_mat(rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	return m


func _append_box(st: SurfaceTool, size: Vector3, center: Vector3, col: Color) -> void:
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var faces := [
		[Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz), Vector3(0, 0, 1)],
		[Vector3(hx, -hy, -hz), Vector3(-hx, -hy, -hz), Vector3(-hx, hy, -hz), Vector3(hx, hy, -hz), Vector3(0, 0, -1)],
		[Vector3(hx, -hy, hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(hx, hy, hz), Vector3(1, 0, 0)],
		[Vector3(-hx, -hy, -hz), Vector3(-hx, -hy, hz), Vector3(-hx, hy, hz), Vector3(-hx, hy, -hz), Vector3(-1, 0, 0)],
		[Vector3(-hx, hy, hz), Vector3(hx, hy, hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz), Vector3(0, 1, 0)],
		[Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, -hy, hz), Vector3(-hx, -hy, hz), Vector3(0, -1, 0)],
	]
	for f in faces:
		var v0: Vector3 = center + f[0]
		var v1: Vector3 = center + f[1]
		var v2: Vector3 = center + f[2]
		var v3: Vector3 = center + f[3]
		var n: Vector3 = f[4]
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(v2)
		st.add_vertex(v0)
		st.add_vertex(v2)
		st.add_vertex(v3)


func _synth_unlock_clunk() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.34
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(mix_rate)
		var beep := sin(TAU * 980.0 * t) * exp(-t * 18.0) * (1.0 if t < 0.14 else 0.0) * 0.45
		var bt := maxf(0.0, t - 0.12)
		var bolt := (sin(TAU * 110.0 * bt) * 0.65 + sin(TAU * 235.0 * bt) * 0.35) * exp(-bt * 22.0) * (1.0 if t >= 0.12 else 0.0) * 0.70
		var s := clampi(int((beep + bolt) * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav


func _synth_wrong_beep() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.48
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(mix_rate)
		var gate := 1.0 if (t < 0.16 or (t >= 0.22 and t < 0.42)) else 0.0
		var sig := (sin(TAU * 310.0 * t) * 0.55 + sin(TAU * 465.0 * t) * 0.45) * gate * 0.78
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav


func _synth_key_jingle() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.24
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(mix_rate)
		var sig := (sin(TAU * 2400.0 * t) * exp(-t * 28.0) * 0.35 + sin(TAU * 3350.0 * maxf(0.0, t - 0.05)) * exp(-maxf(0.0, t - 0.05) * 32.0) * (1.0 if t >= 0.05 else 0.0) * 0.35)
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav
