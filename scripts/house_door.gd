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
	PVC_SWING,
	ACCORDION_FOLD,
	BIFOLD_DOOR,
	PLASTIC_CURTAIN,
}

var door_kind: int = DoorKind.WOOD_SWING
var door_label: String = "Door"
var door_width: float = 1.45
var door_height: float = 2.50
var swing_dir: float = 1.0
var slide_offset: Vector3 = Vector3.ZERO
var is_locked: bool = false
var required_item_id: String = ""
var required_item_label: String = ""
var consume_required_item: bool = false
var paired_door: HouseDoor = null
var is_open: bool = false

var _base_rot_y: float = 0.0
var _closed_pos: Vector3 = Vector3.ZERO
var _col_shape: CollisionShape3D = null
var _padlock_node: Node3D = null
var _fold_root: Node3D = null
var _fold_open_scale_x: float = 0.16
var _bifold_panel_a: Node3D = null
var _bifold_panel_b: Node3D = null
var _bifold_angle: float = 0.0
var _tween: Tween = null
var _sfx_player: AudioStreamPlayer3D = null
var _sfx_open: AudioStreamWAV = null
var _sfx_locked: AudioStreamWAV = null

static var _cached_sfx_wood_creak: AudioStreamWAV = null
static var _cached_sfx_slide_track: AudioStreamWAV = null
static var _cached_sfx_metal_rattle: AudioStreamWAV = null
static var _cached_sfx_pvc_swing: AudioStreamWAV = null
static var _cached_sfx_accordion_slide: AudioStreamWAV = null
static var _cached_sfx_curtain_swish: AudioStreamWAV = null


func _ready() -> void:
	_closed_pos = position
	_base_rot_y = rotation.y


func setup_wood_swing(width: float, height: float, swing_sign: float, label_txt: String, wood_mat: Material, trim_mat: Material, brass_mat: Material, locked: bool = false, glass_mat: Material = null, glass_lites: int = 0) -> void:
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

	if glass_lites == 4 and glass_mat != null:
		# Open-frame door with a 2x2 grid of patterned glass panes
		var stile_w := 0.14
		var top_h := 0.16
		var bot_h := 0.46
		var mid_h := 0.14
		var mid_y := 1.12
		var muntin_w := 0.06
		var inner_w := maxf(0.24, width - stile_w * 2.0)

		_add_box_part(Vector3(stile_w, height, thick), wood_mat, Vector3(stile_w * 0.5, height * 0.5, 0.0))
		_add_box_part(Vector3(stile_w, height, thick), wood_mat, Vector3(width - stile_w * 0.5, height * 0.5, 0.0))
		_add_box_part(Vector3(inner_w, top_h, thick), wood_mat, Vector3(width * 0.5, height - top_h * 0.5, 0.0))
		_add_box_part(Vector3(inner_w, bot_h, thick), wood_mat, Vector3(width * 0.5, bot_h * 0.5, 0.0))
		_add_box_part(Vector3(inner_w, mid_h, thick), wood_mat, Vector3(width * 0.5, mid_y, 0.0))

		var upper_y0 := mid_y + mid_h * 0.5
		var upper_y1 := height - top_h
		var upper_h := maxf(0.18, upper_y1 - upper_y0)
		var lower_y0 := bot_h
		var lower_y1 := mid_y - mid_h * 0.5
		var lower_h := maxf(0.18, lower_y1 - lower_y0)

		_add_box_part(Vector3(muntin_w, upper_h, thick * 0.92), wood_mat, Vector3(width * 0.5, upper_y0 + upper_h * 0.5, 0.0))
		_add_box_part(Vector3(muntin_w, lower_h, thick * 0.92), wood_mat, Vector3(width * 0.5, lower_y0 + lower_h * 0.5, 0.0))

		var pane_w := maxf(0.08, (inner_w - muntin_w) * 0.5)
		var pane_lx := stile_w + pane_w * 0.5
		var pane_rx := width - stile_w - pane_w * 0.5
		for px in [pane_lx, pane_rx]:
			_add_box_part(Vector3(pane_w, upper_h, 0.014), glass_mat, Vector3(px, upper_y0 + upper_h * 0.5, 0.0))
			_add_box_part(Vector3(pane_w, lower_h, 0.014), glass_mat, Vector3(px, lower_y0 + lower_h * 0.5, 0.0))

		# Molding trim bordering glazing openings on both +/-Z faces
		for sz in [-1.0, 1.0]:
			var fz := float(sz) * (thick * 0.5 + 0.005)
			for opening_y in [[upper_y0, upper_y1], [lower_y0, lower_y1]]:
				var oy0: float = opening_y[0]
				var oy1: float = opening_y[1]
				var oh := oy1 - oy0
				_add_box_part(Vector3(inner_w + 0.02, 0.022, 0.010), trim_mat, Vector3(width * 0.5, oy1 + 0.011, fz))
				_add_box_part(Vector3(inner_w + 0.02, 0.022, 0.010), trim_mat, Vector3(width * 0.5, oy0 - 0.011, fz))
				_add_box_part(Vector3(0.022, oh, 0.010), trim_mat, Vector3(stile_w - 0.011, oy0 + oh * 0.5, fz))
				_add_box_part(Vector3(0.022, oh, 0.010), trim_mat, Vector3(width - stile_w + 0.011, oy0 + oh * 0.5, fz))
				_add_box_part(Vector3(0.024, oh, 0.010), trim_mat, Vector3(width * 0.5, oy0 + oh * 0.5, fz))

		var knob_x := width - stile_w * 0.5
		_add_box_part(Vector3(0.05, 0.14, thick + 0.012), brass_mat, Vector3(knob_x, 1.08, 0.0))
		_add_box_part(Vector3(0.045, 0.045, thick + 0.11), brass_mat, Vector3(knob_x, 1.08, 0.0))
		_merge_opaque_child_boxes()
		_init_audio(_synth_wood_creak(), _synth_metal_rattle(), Vector3(knob_x, 1.08, 0.0))
		return

	if glass_lites == 1 and glass_mat != null:
		# Open-frame door with a single large inner patterned glass pane and bottom kickplate
		var stile_w := 0.16
		var top_h := 0.18
		var bot_h := 0.58
		var inner_w := maxf(0.24, width - stile_w * 2.0)
		var glass_h := maxf(0.30, height - top_h - bot_h)
		var glass_cy := bot_h + glass_h * 0.5

		_add_box_part(Vector3(stile_w, height, thick), wood_mat, Vector3(stile_w * 0.5, height * 0.5, 0.0))
		_add_box_part(Vector3(stile_w, height, thick), wood_mat, Vector3(width - stile_w * 0.5, height * 0.5, 0.0))
		_add_box_part(Vector3(inner_w, top_h, thick), wood_mat, Vector3(width * 0.5, height - top_h * 0.5, 0.0))
		_add_box_part(Vector3(inner_w, bot_h, thick), wood_mat, Vector3(width * 0.5, bot_h * 0.5, 0.0))
		_add_box_part(Vector3(inner_w, glass_h, 0.014), glass_mat, Vector3(width * 0.5, glass_cy, 0.0))

		for sz in [-1.0, 1.0]:
			var fz := float(sz) * (thick * 0.5 + 0.005)
			_add_box_part(Vector3(inner_w + 0.02, 0.024, 0.010), trim_mat, Vector3(width * 0.5, bot_h + glass_h + 0.012, fz))
			_add_box_part(Vector3(inner_w + 0.02, 0.024, 0.010), trim_mat, Vector3(width * 0.5, bot_h - 0.012, fz))
			_add_box_part(Vector3(0.024, glass_h, 0.010), trim_mat, Vector3(stile_w - 0.012, glass_cy, fz))
			_add_box_part(Vector3(0.024, glass_h, 0.010), trim_mat, Vector3(width - stile_w + 0.012, glass_cy, fz))
			_add_box_part(Vector3(maxf(0.24, inner_w * 0.82), bot_h * 0.58, 0.012), trim_mat, Vector3(width * 0.5, bot_h * 0.5, fz))

		var knob_x := width - stile_w * 0.5
		_add_box_part(Vector3(0.05, 0.14, thick + 0.012), brass_mat, Vector3(knob_x, 1.02, 0.0))
		_add_box_part(Vector3(0.045, 0.045, thick + 0.11), brass_mat, Vector3(knob_x, 1.02, 0.0))
		_merge_opaque_child_boxes()
		_init_audio(_synth_wood_creak(), _synth_metal_rattle(), Vector3(knob_x, 1.02, 0.0))
		return

	# Main solid door slab
	_add_box_part(Vector3(width, height, thick), wood_mat, Vector3(width * 0.5, height * 0.5, 0.0))

	# Recessed molded panel framing rails on both +/-Z faces
	var panel_w := maxf(0.28, width * 0.68)
	var upper_h := minf(0.82, height * 0.32)
	var lower_h := minf(0.72, height * 0.28)
	for sz in [-1.0, 1.0]:
		var fz := float(sz) * (thick * 0.5 + 0.006)
		var fz_in := float(sz) * (thick * 0.5 + 0.010)
		_add_box_part(Vector3(panel_w, upper_h, 0.012), trim_mat, Vector3(width * 0.5, height * 0.68, fz))
		_add_box_part(Vector3(panel_w * 0.78, upper_h * 0.76, 0.008), wood_mat, Vector3(width * 0.5, height * 0.68, fz_in))
		_add_box_part(Vector3(panel_w, lower_h, 0.012), trim_mat, Vector3(width * 0.5, height * 0.27, fz))
		_add_box_part(Vector3(panel_w * 0.78, lower_h * 0.76, 0.008), wood_mat, Vector3(width * 0.5, height * 0.27, fz_in))

	# Brass latch plate & handles near free edge
	var knob_x := maxf(0.20, width - 0.13)
	_add_box_part(Vector3(0.05, 0.14, thick + 0.012), brass_mat, Vector3(knob_x, 1.02, 0.0))
	_add_box_part(Vector3(0.045, 0.045, thick + 0.11), brass_mat, Vector3(knob_x, 1.02, 0.0))
	_merge_opaque_child_boxes()

	_init_audio(_synth_wood_creak(), _synth_metal_rattle(), Vector3(knob_x, 1.02, 0.0))


func setup_wood_gate_swing(width: float, height: float, swing_sign: float, label_txt: String, wood_mat: Material, rail_mat: Material, latch_mat: Material, locked: bool = false) -> void:
	door_kind = DoorKind.WOOD_SWING
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.055))

	var stile_w := 0.065
	var stile_d := 0.052
	var inner_w := maxf(0.10, width - stile_w * 2.0)

	# Left & right vertical wooden stiles (stop beneath top cap rail)
	var stile_h := maxf(0.20, height - 0.065)
	_add_box_part(Vector3(stile_w, stile_h, stile_d), rail_mat, Vector3(stile_w * 0.5, stile_h * 0.5, 0.0))
	_add_box_part(Vector3(stile_w, stile_h, stile_d), rail_mat, Vector3(width - stile_w * 0.5, stile_h * 0.5, 0.0))

	# Bottom kick-plank + 3 horizontal wooden fence rails + top cap rail
	_add_box_part(Vector3(inner_w, 0.18, 0.036), wood_mat, Vector3(width * 0.5, 0.11, 0.0))
	for ri in range(3):
		var ry := lerpf(0.38, maxf(0.42, height - 0.16), float(ri) / 2.0)
		_add_box_part(Vector3(inner_w, 0.095, 0.036), wood_mat, Vector3(width * 0.5, ry, 0.0))
	_add_box_part(Vector3(width, 0.065, stile_d + 0.012), rail_mat, Vector3(width * 0.5, height - 0.0325, 0.0))

	# Diagonal wooden Z-brace across gate span
	var brace_dx := maxf(0.10, width - stile_w * 2.2)
	var brace_dy := maxf(0.16, height - 0.24)
	var brace_len := sqrt(brace_dx * brace_dx + brace_dy * brace_dy)
	var brace := _add_box_part(Vector3(brace_len, 0.055, 0.024), rail_mat, Vector3(width * 0.5, height * 0.5, 0.0))
	brace.rotation.z = atan2(brace_dy, brace_dx)

	# Simple wooden/dark latch bar near free stile
	var latch_x := maxf(0.14, width - 0.09)
	_add_box_part(Vector3(0.09, 0.04, stile_d + 0.03), latch_mat, Vector3(latch_x, maxf(0.35, height - 0.18), 0.0))
	_merge_opaque_child_boxes()

	_init_audio(_synth_wood_creak(), _synth_metal_rattle(), Vector3(maxf(0.18, width - 0.10), height * 0.78, 0.0))


func setup_wire_frame_door_swing(width: float, height: float, swing_sign: float, label_txt: String, wood_mat: Material, wire_mat: Material, latch_mat: Material, locked: bool = false) -> void:
	## Simple 4-bar wooden frame shaped like a door with iron wire mesh infill.
	door_kind = DoorKind.WOOD_SWING
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.055))

	var fw := 0.065
	var fd := 0.048
	var inner_w := maxf(0.10, width - fw * 2.0)
	var inner_h := maxf(0.20, height - fw * 2.0)

	# 4 simple wooden frame pieces (left stile, right stile, bottom rail, top rail)
	_add_box_part(Vector3(fw, height, fd), wood_mat, Vector3(fw * 0.5, height * 0.5, 0.0))
	_add_box_part(Vector3(fw, height, fd), wood_mat, Vector3(width - fw * 0.5, height * 0.5, 0.0))
	_add_box_part(Vector3(inner_w, fw, fd), wood_mat, Vector3(width * 0.5, fw * 0.5, 0.0))
	_add_box_part(Vector3(inner_w, fw, fd), wood_mat, Vector3(width * 0.5, height - fw * 0.5, 0.0))

	# Iron wire mesh grid infill (no shadow casting to keep mobile draw budget lean)
	var v_count := maxi(2, int(round(inner_w / 0.20)) - 1)
	for vi in range(v_count):
		var vx := fw + inner_w * float(vi + 1) / float(v_count + 1)
		var v_wire := _add_box_part(Vector3(0.011, inner_h, 0.011), wire_mat, Vector3(vx, height * 0.5, 0.0))
		v_wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var h_count := maxi(3, int(round(inner_h / 0.22)) - 1)
	for hi in range(h_count):
		var hy := fw + inner_h * float(hi + 1) / float(h_count + 1)
		var h_wire := _add_box_part(Vector3(inner_w, 0.011, 0.011), wire_mat, Vector3(width * 0.5, hy, 0.0))
		h_wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Simple metal sliding latch bar near free stile
	var latch_x := maxf(0.14, width - 0.08)
	_add_box_part(Vector3(0.10, 0.036, fd + 0.028), latch_mat, Vector3(latch_x, height * 0.52, 0.0))
	_merge_opaque_child_boxes()

	_init_audio(_synth_wood_creak(), _synth_metal_rattle(), Vector3(maxf(0.18, width - 0.10), height * 0.55, 0.0))


func _merge_opaque_child_boxes() -> void:
	var groups: Dictionary = {}
	var to_free: Array[MeshInstance3D] = []
	for ch in get_children():
		if not (ch is MeshInstance3D):
			continue
		var mi := ch as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() < 1:
			continue
		var mat: Material = mi.material_override
		if mat == null:
			mat = mi.mesh.surface_get_material(0)
		if mat == null:
			continue
		if mat is StandardMaterial3D and (mat as StandardMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue
		var key: int = mat.get_instance_id()
		if not groups.has(key):
			groups[key] = {"mat": mat, "items": []}
		(groups[key]["items"] as Array).append(mi)
		to_free.append(mi)
	if to_free.size() < 2:
		return
	var combined := ArrayMesh.new()
	var added_surf := false
	for key in groups.keys():
		var entry: Dictionary = groups[key]
		var items: Array = entry["items"]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for mi_raw in items:
			var mi := mi_raw as MeshInstance3D
			st.append_from(mi.mesh, 0, mi.transform)
		st.set_material(entry["mat"] as Material)
		st.commit(combined)
		added_surf = true
	if not added_surf:
		return
	var merged_mi := MeshInstance3D.new()
	merged_mi.name = "DoorBodyMesh"
	merged_mi.mesh = combined
	merged_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(merged_mi)
	for mi in to_free:
		remove_child(mi)
		mi.free()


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


func setup_pvc_swing(width: float, height: float, swing_sign: float, label_txt: String, pvc_mat: Material, frame_mat: Material, handle_mat: Material, locked: bool = false) -> void:
	door_kind = DoorKind.PVC_SWING
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = label_txt
	is_locked = locked
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	var thick := 0.042
	_build_collision_box(Vector3(width, height, 0.055))

	var stile_w := 0.11
	var top_h := 0.12
	var mid_h := 0.11
	var mid_y := 0.84
	var bot_h := 0.18
	var inner_w := maxf(0.20, width - stile_w * 2.0)

	# Perimeter PVC frame stiles & rails
	_add_box_part(Vector3(stile_w, height, thick), frame_mat, Vector3(stile_w * 0.5, height * 0.5, 0.0))
	_add_box_part(Vector3(stile_w, height, thick), frame_mat, Vector3(width - stile_w * 0.5, height * 0.5, 0.0))
	_add_box_part(Vector3(inner_w, top_h, thick), frame_mat, Vector3(width * 0.5, height - top_h * 0.5, 0.0))
	_add_box_part(Vector3(inner_w, mid_h, thick), frame_mat, Vector3(width * 0.5, mid_y, 0.0))
	_add_box_part(Vector3(inner_w, bot_h, thick), frame_mat, Vector3(width * 0.5, bot_h * 0.5, 0.0))

	# Upper recessed smooth PVC panel
	var upper_y0 := mid_y + mid_h * 0.5
	var upper_h := maxf(0.20, (height - top_h) - upper_y0)
	_add_box_part(Vector3(inner_w, upper_h, thick * 0.62), pvc_mat, Vector3(width * 0.5, upper_y0 + upper_h * 0.5, 0.0))
	for sz in [-1.0, 1.0]:
		var fz := float(sz) * (thick * 0.36)
		_add_box_part(Vector3(inner_w * 0.86, upper_h * 0.88, 0.010), frame_mat, Vector3(width * 0.5, upper_y0 + upper_h * 0.5, fz))
		_add_box_part(Vector3(inner_w * 0.78, upper_h * 0.82, 0.012), pvc_mat, Vector3(width * 0.5, upper_y0 + upper_h * 0.5, fz + float(sz) * 0.004))

	# Lower bathroom ventilation louver slats
	var lower_y0 := bot_h
	var lower_y1 := mid_y - mid_h * 0.5
	var lower_h := maxf(0.18, lower_y1 - lower_y0)
	_add_box_part(Vector3(inner_w, lower_h, 0.010), frame_mat, Vector3(width * 0.5, lower_y0 + lower_h * 0.5, 0.0))
	var n_louvers := 7
	for i in range(n_louvers):
		var ly := lower_y0 + (float(i) + 0.5) * (lower_h / float(n_louvers))
		var slat := _add_box_part(Vector3(inner_w * 0.94, 0.022, thick * 0.72), pvc_mat, Vector3(width * 0.5, ly, 0.0))
		slat.rotation_degrees.x = 28.0

	# Toilet lever/knob handle on right stile
	var knob_x := width - stile_w * 0.5
	_add_box_part(Vector3(0.045, 0.13, thick + 0.012), handle_mat, Vector3(knob_x, 1.00, 0.0))
	_add_box_part(Vector3(0.095, 0.028, thick + 0.09), handle_mat, Vector3(knob_x - 0.025, 1.00, 0.0))

	_init_audio(_synth_pvc_swing(), _synth_metal_rattle(), Vector3(knob_x, 1.00, 0.0))


func setup_accordion_fold(width: float, height: float, label_txt: String, slat_mat: Material, seam_mat: Material, track_mat: Material, handle_mat: Material, locked: bool = false) -> void:
	door_kind = DoorKind.ACCORDION_FOLD
	door_width = width
	door_height = height
	door_label = label_txt
	is_locked = locked
	_fold_open_scale_x = 0.16
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.075))

	# Fixed top overhead track rail
	_add_box_part(Vector3(width, 0.05, 0.068), track_mat, Vector3(width * 0.5, height - 0.025, 0.0))

	_fold_root = Node3D.new()
	_fold_root.name = "FoldRoot"
	add_child(_fold_root)

	var n_slats := 8
	var slat_span := width / float(n_slats)
	var slat_h := height - 0.06
	var slat_cy := slat_h * 0.5 + 0.005
	for i in range(n_slats):
		var sx := (float(i) + 0.5) * slat_span
		var slat := _add_box_part_to(_fold_root, Vector3(slat_span * 1.06, slat_h, 0.026), slat_mat, Vector3(sx, slat_cy, 0.0))
		slat.rotation_degrees.y = 16.0 if (i % 2 == 0) else -16.0
		if i > 0:
			var seam_z := 0.020 if (i % 2 == 1) else -0.020
			_add_box_part_to(_fold_root, Vector3(0.018, slat_h, 0.018), seam_mat, Vector3(float(i) * slat_span, slat_cy, seam_z))

	# Vertical lead edge bar & pull handles on both sides
	_add_box_part_to(_fold_root, Vector3(0.042, slat_h, 0.048), seam_mat, Vector3(width - 0.021, slat_cy, 0.0))
	_add_box_part_to(_fold_root, Vector3(0.026, 0.18, 0.095), handle_mat, Vector3(width - 0.035, 1.02, 0.0))

	_init_audio(_synth_accordion_slide(), _synth_metal_rattle(), Vector3(width * 0.5, 1.02, 0.0))


func setup_bifold_door(width: float, height: float, swing_sign: float, label_txt: String, frame_mat: Material, panel_mat: Material, track_mat: Material, handle_mat: Material, locked: bool = false) -> void:
	door_kind = DoorKind.BIFOLD_DOOR
	door_width = width
	door_height = height
	swing_dir = swing_sign
	door_label = label_txt
	is_locked = locked
	_bifold_angle = 0.0
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.07))

	# Fixed top track rail
	_add_box_part(Vector3(width, 0.05, 0.064), track_mat, Vector3(width * 0.5, height - 0.025, 0.0))

	var half_w := width * 0.5
	var panel_h := height - 0.05
	_bifold_panel_a = Node3D.new()
	_bifold_panel_a.name = "BifoldPanelA"
	add_child(_bifold_panel_a)

	_bifold_panel_b = Node3D.new()
	_bifold_panel_b.name = "BifoldPanelB"
	_bifold_panel_b.position = Vector3(half_w, 0.0, 0.0)
	_bifold_panel_a.add_child(_bifold_panel_b)

	for p_node in [_bifold_panel_a, _bifold_panel_b]:
		var rail := 0.065
		var thick := 0.038
		var inner_w := maxf(0.12, half_w - rail * 2.0)
		_add_box_part_to(p_node, Vector3(rail, panel_h, thick), frame_mat, Vector3(rail * 0.5, panel_h * 0.5, 0.0))
		_add_box_part_to(p_node, Vector3(rail, panel_h, thick), frame_mat, Vector3(half_w - rail * 0.5, panel_h * 0.5, 0.0))
		_add_box_part_to(p_node, Vector3(inner_w, rail, thick), frame_mat, Vector3(half_w * 0.5, panel_h - rail * 0.5, 0.0))
		_add_box_part_to(p_node, Vector3(inner_w, rail, thick), frame_mat, Vector3(half_w * 0.5, rail * 0.5, 0.0))
		_add_box_part_to(p_node, Vector3(inner_w, 0.07, thick), frame_mat, Vector3(half_w * 0.5, 1.02, 0.0))

		var up_y0 := 1.055
		var up_h := maxf(0.16, (panel_h - rail) - up_y0)
		var lo_y0 := rail
		var lo_h := maxf(0.16, 0.985 - lo_y0)
		_add_box_part_to(p_node, Vector3(inner_w, up_h, 0.018), panel_mat, Vector3(half_w * 0.5, up_y0 + up_h * 0.5, 0.0))
		_add_box_part_to(p_node, Vector3(inner_w, lo_h, 0.018), panel_mat, Vector3(half_w * 0.5, lo_y0 + lo_h * 0.5, 0.0))

	# Center fold hinge knuckles & pull handles on Panel B
	for hy in [0.38, 1.15, 1.92]:
		_add_box_part_to(_bifold_panel_a, Vector3(0.022, 0.07, 0.048), track_mat, Vector3(half_w, hy, 0.0))
	_add_box_part_to(_bifold_panel_b, Vector3(0.032, 0.16, 0.085), handle_mat, Vector3(0.09, 1.02, 0.0))

	_init_audio(_synth_accordion_slide(), _synth_metal_rattle(), Vector3(width * 0.5, 1.02, 0.0))


func setup_plastic_curtain(width: float, height: float, label_txt: String, curtain_mat: Material, rod_mat: Material, ring_mat: Material) -> void:
	door_kind = DoorKind.PLASTIC_CURTAIN
	door_width = width
	door_height = height
	door_label = label_txt
	is_locked = false
	_fold_open_scale_x = 0.18
	_closed_pos = position
	_base_rot_y = rotation.y
	_init_interactable()

	_build_collision_box(Vector3(width, height, 0.085))

	var rod_y := height - 0.07
	_add_box_part(Vector3(width, 0.032, 0.032), rod_mat, Vector3(width * 0.5, rod_y, 0.0))
	_add_box_part(Vector3(0.04, 0.06, 0.06), rod_mat, Vector3(0.02, rod_y, 0.0))
	_add_box_part(Vector3(0.04, 0.06, 0.06), rod_mat, Vector3(width - 0.02, rod_y, 0.0))

	_fold_root = Node3D.new()
	_fold_root.name = "FoldRoot"
	add_child(_fold_root)

	var n_folds := 10
	var fold_span := width / float(n_folds)
	var drape_h := height - 0.14
	var drape_cy := 0.04 + drape_h * 0.5
	for i in range(n_folds):
		var fx := (float(i) + 0.5) * fold_span
		var z_off := 0.018 if (i % 2 == 0) else -0.018
		_add_box_part_to(_fold_root, Vector3(0.022, 0.045, 0.045), ring_mat, Vector3(fx, rod_y - 0.01, 0.0))
		var strip := _add_box_part_to(_fold_root, Vector3(fold_span * 1.24, drape_h, 0.012), curtain_mat, Vector3(fx, drape_cy, z_off))
		strip.rotation_degrees.y = 14.0 if (i % 2 == 0) else -14.0

	_init_audio(_synth_curtain_swish(), _synth_curtain_swish(), Vector3(width * 0.5, 1.2, 0.0))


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


func configure_lock(p_item_id: String, p_item_label: String, p_consume: bool = false) -> void:
	required_item_id = p_item_id
	required_item_label = p_item_label
	consume_required_item = p_consume


func get_interact_prompt() -> String:
	if is_locked:
		if not required_item_label.is_empty():
			return "%s (Needs %s)" % [door_label, required_item_label]
		return "%s (Locked)" % door_label
	if door_kind == DoorKind.PLASTIC_CURTAIN:
		return ("Close %s" % door_label) if is_open else ("Swipe %s" % door_label)
	return ("Close %s" % door_label) if is_open else ("Open %s" % door_label)


func get_interact_prompt_for(actor: Node) -> String:
	if is_locked:
		if required_item_id.is_empty():
			return "%s (Locked)" % door_label
		if actor != null and str(actor.get("carried_item_id")) == required_item_id:
			return "Unlock %s (%s)" % [door_label, required_item_label]
		return "%s (Needs %s)" % [door_label, required_item_label]
	return get_interact_prompt()


func interact(actor: Node = null) -> void:
	if is_locked:
		if actor != null and not required_item_id.is_empty() and str(actor.get("carried_item_id")) == required_item_id:
			if actor.is_multiplayer_authority():
				if consume_required_item and actor.has_method("consume_carried_item"):
					actor.consume_carried_item()
				if actor.has_method("play_door_reach_anim"):
					actor.play_door_reach_anim(false)
				if actor.has_method("show_hotbar_feedback"):
					actor.show_hotbar_feedback("Unlocked %s" % door_label)
				unlock_door()
				if paired_door and is_instance_valid(paired_door) and paired_door.is_locked:
					paired_door.unlock_door()
				if required_item_id == "easter_egg_keyring":
					var d_cur: Node = self
					while d_cur != null:
						if d_cur.has_method("set_house_decay_state"):
							d_cur.call("set_house_decay_state", 2)
							break
						d_cur = d_cur.get_parent()
			return
		if actor and actor.has_method("play_door_reach_anim"):
			actor.play_door_reach_anim(true)
		if actor and actor.is_multiplayer_authority() and not required_item_label.is_empty() and actor.has_method("show_hint_notice"):
			actor.show_hint_notice("Locked, needs %s." % required_item_label)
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
	var noise_add := 0.14
	if door_kind == DoorKind.PLASTIC_CURTAIN:
		noise_add = 0.08
	elif door_kind == DoorKind.GRILLE_SWING or door_kind == DoorKind.GRILLE_SLIDE:
		noise_add = 0.28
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


func open_for_enemy() -> void:
	if is_locked or is_open:
		return
	var mp := get_tree().get_multiplayer() if is_inside_tree() else null
	if mp and mp.multiplayer_peer and not (mp.multiplayer_peer is OfflineMultiplayerPeer):
		_rpc_toggle_open.rpc()
	else:
		_apply_toggle_open()


@rpc("any_peer", "call_local", "reliable")
func _rpc_unlock() -> void:
	_apply_unlock()


func _apply_unlock() -> void:
	is_locked = false
	if _padlock_node and is_instance_valid(_padlock_node):
		_padlock_node.visible = false
	if _sfx_player and _sfx_open and _sfx_player.is_inside_tree():
		_sfx_player.stream = _sfx_open
		_sfx_player.pitch_scale = 1.22
		_sfx_player.play()
	if is_inside_tree():
		var p := get_parent()
		if p != null and str(p.name).begins_with("Ext_"):
			var cur: Node = p
			while cur != null:
				if cur.has_method("reveal_enemy"):
					cur.call("reveal_enemy", "exterior_door_unlocked")
					break
				cur = cur.get_parent()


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
	elif door_kind == DoorKind.ACCORDION_FOLD and _fold_root:
		_tween.tween_property(_fold_root, "scale:x", 0.96, 0.06)
		_tween.tween_property(_fold_root, "scale:x", 1.0, 0.09)
	elif door_kind == DoorKind.BIFOLD_DOOR:
		var nudge_ang := swing_dir * deg_to_rad(3.0)
		_tween.tween_method(_set_bifold_angle, _bifold_angle, nudge_ang, 0.06)
		_tween.tween_method(_set_bifold_angle, nudge_ang, 0.0, 0.09)
	else:
		var nudge_ang := swing_dir * deg_to_rad(2.8)
		_tween.tween_property(self, "rotation:y", _base_rot_y + nudge_ang, 0.06)
		_tween.tween_property(self, "rotation:y", _base_rot_y, 0.09)


@rpc("any_peer", "call_local", "reliable")
func _rpc_toggle_open() -> void:
	_apply_toggle_open()


func _apply_toggle_open() -> void:
	var next_open := not is_open
	_set_open_state_local(next_open, true)
	if paired_door and is_instance_valid(paired_door) and not paired_door.is_locked and paired_door.is_open != next_open:
		paired_door._set_open_state_local(next_open, false)


func _set_open_state_local(target_open: bool, play_sfx: bool = true) -> void:
	is_open = target_open
	if play_sfx and _sfx_player and _sfx_open and _sfx_player.is_inside_tree():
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
	elif (door_kind == DoorKind.ACCORDION_FOLD or door_kind == DoorKind.PLASTIC_CURTAIN) and _fold_root:
		var target_sx := _fold_open_scale_x if is_open else 1.0
		var dur := 0.32 if door_kind == DoorKind.PLASTIC_CURTAIN else 0.40
		_tween.tween_property(_fold_root, "scale:x", target_sx, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	elif door_kind == DoorKind.BIFOLD_DOOR:
		var target_ang := (swing_dir * deg_to_rad(82.0)) if is_open else 0.0
		_tween.tween_method(_set_bifold_angle, _bifold_angle, target_ang, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		var target_rot_y := (_base_rot_y + swing_dir * deg_to_rad(88.0)) if is_open else _base_rot_y
		_tween.tween_property(self, "rotation:y", target_rot_y, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func() -> void:
		_update_door_collision_for_state()
		if _col_shape and is_instance_valid(_col_shape):
			_col_shape.disabled = false
	)


func _set_bifold_angle(ang: float) -> void:
	_bifold_angle = ang
	if _bifold_panel_a and is_instance_valid(_bifold_panel_a):
		_bifold_panel_a.rotation.y = ang
	if _bifold_panel_b and is_instance_valid(_bifold_panel_b):
		_bifold_panel_b.rotation.y = -2.0 * ang


func _update_door_collision_for_state() -> void:
	if _col_shape == null or not is_instance_valid(_col_shape) or not (_col_shape.shape is BoxShape3D):
		return
	var bs := _col_shape.shape as BoxShape3D
	if door_kind == DoorKind.ACCORDION_FOLD or door_kind == DoorKind.PLASTIC_CURTAIN:
		var col_d := 0.075 if door_kind == DoorKind.ACCORDION_FOLD else 0.085
		if is_open:
			var open_w := maxf(0.24, door_width * _fold_open_scale_x)
			bs.size = Vector3(open_w, door_height, col_d)
			_col_shape.position = Vector3(open_w * 0.5, door_height * 0.5, 0.0)
		else:
			bs.size = Vector3(door_width, door_height, col_d)
			_col_shape.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)
	elif door_kind == DoorKind.BIFOLD_DOOR:
		if is_open:
			bs.size = Vector3(0.26, door_height, door_width * 0.5)
			_col_shape.position = Vector3(0.15, door_height * 0.5, -swing_dir * door_width * 0.25)
		else:
			bs.size = Vector3(door_width, door_height, 0.07)
			_col_shape.position = Vector3(door_width * 0.5, door_height * 0.5, 0.0)


func close_for_new_day() -> void:
	if _tween and is_instance_valid(_tween):
		_tween.kill()
	is_open = false
	position = _closed_pos
	rotation.y = _base_rot_y
	if _fold_root and is_instance_valid(_fold_root):
		_fold_root.scale.x = 1.0
	if door_kind == DoorKind.BIFOLD_DOOR:
		_set_bifold_angle(0.0)
	_update_door_collision_for_state()
	if _col_shape and is_instance_valid(_col_shape):
		_col_shape.disabled = false


func _add_box_part(sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	return _add_box_part_to(self, sz, mat, pos)


func _add_box_part_to(parent_node: Node3D, sz: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	parent_node.add_child(mi)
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


func _synth_pvc_swing() -> AudioStreamWAV:
	if _cached_sfx_pvc_swing != null:
		return _cached_sfx_pvc_swing
	var mix_rate := 22050
	var dur := 0.16
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := exp(-t * 22.0)
		var sig := (sin(TAU * 290.0 * t) * 0.45 + sin(TAU * 520.0 * t) * 0.25) * env * 0.42
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_pvc_swing = wav
	return wav


func _synth_accordion_slide() -> AudioStreamWAV:
	if _cached_sfx_accordion_slide != null:
		return _cached_sfx_accordion_slide
	var mix_rate := 22050
	var dur := 0.28
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	var lp := 0.0
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.50
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.22)
		var clatter := 0.65 + 0.35 * sin(TAU * 24.0 * t)
		var sig := lp * clatter * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_accordion_slide = wav
	return wav


func _synth_curtain_swish() -> AudioStreamWAV:
	if _cached_sfx_curtain_swish != null:
		return _cached_sfx_curtain_swish
	var mix_rate := 22050
	var dur := 0.22
	var n_samples := int(dur * float(mix_rate))
	var pcm := PackedByteArray()
	pcm.resize(n_samples * 2)
	var lp := 0.0
	for i in range(n_samples):
		var t := float(i) / float(mix_rate)
		var env := sin(PI * clampf(t / dur, 0.0, 1.0)) * 0.42
		var raw := randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.32)
		var sig := lp * env
		var s := clampi(int(sig * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.data = pcm
	_cached_sfx_curtain_swish = wav
	return wav
