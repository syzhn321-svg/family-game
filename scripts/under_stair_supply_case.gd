class_name UnderStairSupplyCase
extends StaticBody3D

## Locked olive-steel supply stash case inside the under-stair storeroom.
## Unlocks with the reusable 3-key Estate Keyring (not consumed) and reveals
## 2x Battery Packs and 1x Sanity Pills inside.

const BATTERY_PICKUP_SCRIPT := preload("res://scripts/battery_pickup.gd")
const SANITY_PILLS_PICKUP_SCRIPT := preload("res://scripts/sanity_pills_pickup.gd")
const KEYRING_ITEM_ID: String = "easter_egg_keyring"

var is_unlocked: bool = false

var _lid_pivot: Node3D = null
var _padlock_node: MeshInstance3D = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_unlock: AudioStreamWAV = null
var _sfx_rattle: AudioStreamWAV = null
var _lid_tween: Tween = null


func setup() -> void:
	add_to_group("interactable")
	add_to_group("under_stair_supply_cases")
	set_meta("interactable", true)
	collision_layer = 1
	collision_mask = 0

	var w := 0.58
	var h := 0.24
	var d := 0.36
	var t := 0.025

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h + 0.04, d)
	col.shape = bs
	col.position = Vector3(0.0, (h + 0.04) * 0.5, 0.0)
	add_child(col)

	var c_olive := Color(0.20, 0.24, 0.18)
	var c_trim := Color(0.11, 0.13, 0.11)
	var c_foam := Color(0.14, 0.14, 0.16)

	var st_body := SurfaceTool.new()
	st_body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_body, Vector3(w, t, d), Vector3(0.0, t * 0.5, 0.0), c_olive)
	_append_box(st_body, Vector3(w, h - t, t), Vector3(0.0, t + (h - t) * 0.5, -d * 0.5 + t * 0.5), c_olive)
	_append_box(st_body, Vector3(w, h - t, t), Vector3(0.0, t + (h - t) * 0.5, d * 0.5 - t * 0.5), c_olive)
	_append_box(st_body, Vector3(t, h - t, d - t * 2.0), Vector3(-w * 0.5 + t * 0.5, t + (h - t) * 0.5, 0.0), c_olive)
	_append_box(st_body, Vector3(t, h - t, d - t * 2.0), Vector3(w * 0.5 - t * 0.5, t + (h - t) * 0.5, 0.0), c_olive)
	_append_box(st_body, Vector3(w - t * 2.0 - 0.008, 0.04, d - t * 2.0 - 0.008), Vector3(0.0, t + 0.02, 0.0), c_foam)
	# Corner reinforcing bands
	for sx in [-1.0, 1.0]:
		_append_box(st_body, Vector3(0.04, h + 0.008, d + 0.012), Vector3(float(sx) * (w * 0.5 - 0.022), h * 0.5, 0.0), c_trim)
	var body_mi := MeshInstance3D.new()
	body_mi.name = "CaseBodyMesh"
	body_mi.mesh = st_body.commit()
	body_mi.material_override = _make_vcol_mat(0.58, 0.42)
	add_child(body_mi)

	# Hinged lid pivoted at rear top edge
	_lid_pivot = Node3D.new()
	_lid_pivot.name = "LidPivot"
	_lid_pivot.position = Vector3(0.0, h, -d * 0.5 + 0.012)
	add_child(_lid_pivot)

	var st_lid := SurfaceTool.new()
	st_lid.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box(st_lid, Vector3(w + 0.012, 0.045, d + 0.012), Vector3(0.0, 0.0225, d * 0.5 - 0.012), c_olive)
	_append_box(st_lid, Vector3(0.14, 0.022, 0.036), Vector3(0.0, 0.056, d * 0.5 - 0.012), c_trim)
	_append_box(st_lid, Vector3(0.07, 0.055, 0.024), Vector3(0.0, 0.0, d - 0.006), c_trim)
	var lid_mi := MeshInstance3D.new()
	lid_mi.name = "CaseLidMesh"
	lid_mi.mesh = st_lid.commit()
	lid_mi.material_override = _make_vcol_mat(0.54, 0.48)
	_lid_pivot.add_child(lid_mi)

	# Brass padlock on front clasp
	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.78, 0.62, 0.24)
	mat_brass.metallic = 0.85
	mat_brass.roughness = 0.28
	_padlock_node = MeshInstance3D.new()
	_padlock_node.name = "PadlockMesh"
	var pbm := BoxMesh.new()
	pbm.size = Vector3(0.048, 0.056, 0.026)
	pbm.material = mat_brass
	_padlock_node.mesh = pbm
	_padlock_node.position = Vector3(0.0, h - 0.030, d * 0.5 + 0.018)
	_padlock_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_padlock_node)

	_sfx_unlock = _synth_latch_open()
	_sfx_rattle = _synth_rattle()
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "SupplyCaseSfx"
	_sfx_player.position = Vector3(0.0, h, d * 0.5)
	_sfx_player.unit_size = 4.0
	_sfx_player.max_distance = 14.0
	add_child(_sfx_player)


func get_interact_prompt() -> String:
	if is_unlocked:
		return ""
	return "Locked Supply Case (Needs Estate Keyring)"


func get_interact_prompt_for(actor: Node = null) -> String:
	if is_unlocked:
		return ""
	if actor and str(actor.get("carried_item_id")) == KEYRING_ITEM_ID:
		return "Unlock Supply Case (Estate Keyring)"
	return "Locked Supply Case (Needs Estate Keyring)"


func interact(actor: Node = null) -> void:
	if is_unlocked:
		return
	var held := str(actor.get("carried_item_id")) if actor else ""
	if held == KEYRING_ITEM_ID:
		var mp := get_tree().get_multiplayer() if is_inside_tree() else null
		if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
			_rpc_unlock_case.rpc()
		else:
			_rpc_unlock_case()
		if actor and actor.has_method("show_hotbar_feedback"):
			actor.call("show_hotbar_feedback", "Supply Case Unlocked (Keyring kept)")
	else:
		if _sfx_player and _sfx_rattle:
			_sfx_player.stream = _sfx_rattle
			_sfx_player.play()
		if actor and actor.has_method("show_hint_notice"):
			actor.call("show_hint_notice", "Locked tight. Needs the Estate Keyring from the safe.")


@rpc("any_peer", "call_local", "reliable")
func _rpc_unlock_case() -> void:
	if is_unlocked:
		return
	is_unlocked = true
	if _padlock_node and is_instance_valid(_padlock_node):
		_padlock_node.visible = false
	if _sfx_player and _sfx_unlock:
		_sfx_player.stream = _sfx_unlock
		_sfx_player.play()
	if _lid_pivot and is_instance_valid(_lid_pivot):
		if _lid_tween and is_instance_valid(_lid_tween):
			_lid_tween.kill()
		_lid_tween = create_tween()
		_lid_tween.tween_property(_lid_pivot, "rotation:x", deg_to_rad(-102.0), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_spawn_stash_supplies()


func _spawn_stash_supplies() -> void:
	var target_parent: Node = get_parent().get_parent() if (get_parent() and get_parent().get_parent()) else (get_tree().current_scene if is_inside_tree() else get_parent())
	if target_parent == null:
		return
	var base := global_position + Vector3(0.0, 0.08, 0.0)
	var b1 := BATTERY_PICKUP_SCRIPT.new()
	b1.name = "SupplyStash_Battery_1"
	b1.position = base + Vector3(-0.18, 0.0, 0.02)
	target_parent.add_child(b1)
	b1.setup()

	var b2 := BATTERY_PICKUP_SCRIPT.new()
	b2.name = "SupplyStash_Battery_2"
	b2.position = base + Vector3(0.0, 0.0, -0.02)
	target_parent.add_child(b2)
	b2.setup()

	var pills := SANITY_PILLS_PICKUP_SCRIPT.new()
	pills.name = "SupplyStash_SanityPills"
	pills.position = base + Vector3(0.18, 0.0, 0.02)
	target_parent.add_child(pills)
	pills.setup()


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
		st.set_color(col)
		st.set_normal(f[4])
		st.add_vertex(center + f[0])
		st.add_vertex(center + f[1])
		st.add_vertex(center + f[2])
		st.add_vertex(center + f[0])
		st.add_vertex(center + f[2])
		st.add_vertex(center + f[3])


func _synth_latch_open() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.25
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(mix_rate)
		var sig := (sin(TAU * 420.0 * t) * 0.4 + sin(TAU * 180.0 * t) * 0.5) * exp(-t * 20.0)
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav


func _synth_rattle() -> AudioStreamWAV:
	var mix_rate := 22050
	var dur := 0.16
	var n := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(mix_rate)
		var sig := sin(TAU * 220.0 * t) * exp(-t * 32.0) * 0.55
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	return wav
