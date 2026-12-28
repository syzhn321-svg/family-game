class_name ItemModels
extends RefCounted

## Factory for 3D Flashlight, Hand-Crank Dynamo, UV Blacklight, and Lantern models.
## Used in both 1st Person (FPS view rig) and 3rd Person (held in character hand).

const LANTERN_FLAME_FX_SCRIPT := preload("res://scripts/lantern_flame_fx.gd")

static func create_item(mode: String, is_fp: bool = false, is_active: bool = false) -> Node3D:
	var item: Node3D = null
	var lower_mode := mode.to_lower()
	match lower_mode:
		"sanity_pills":
			item = build_sanity_pills()
			if item:
				var sc := 1.15 if is_fp else 0.95
				item.scale = Vector3(sc, sc, sc)
				item.position = Vector3(0.0, -0.04, -0.02)
		"key_grille_living":
			item = build_key(Color(0.24, 0.52, 0.86))
		"key_grille_guest":
			item = build_key(Color(0.86, 0.72, 0.22))
		"key_grille_porch":
			item = build_key(Color(0.55, 0.34, 0.20))
		"key_grille_garage":
			item = build_key(Color(0.88, 0.83, 0.70), Color(0.78, 0.81, 0.85))
		"key_grille_kitchen":
			item = build_key(Color(0.24, 0.60, 0.34))
		"key_front_gate":
			item = build_key(Color(0.82, 0.22, 0.22), Color(0.32, 0.34, 0.38))
		"key_back_gate":
			item = build_key(Color(0.88, 0.48, 0.16))
		"bolt_cutter":
			item = build_bolt_cutter()
		"crowbar":
			item = build_crowbar()
		"gate_fuse":
			item = build_fuse()
		"car_battery":
			item = build_car_battery()
		"spark_plug":
			item = build_spark_plug()
		"petrol_can":
			item = build_petrol_can()
		"air_gun":
			item = build_air_gun()
		"car_key":
			item = build_car_key()
		"well_crank":
			item = build_well_crank()
		"easter_egg_keyring":
			item = build_easter_egg_keyring()
		"crank":
			item = build_crank_flashlight(is_fp)
		"uv":
			item = build_uv_flashlight(is_fp)
		"lantern":
			item = build_lantern(is_fp)
		"battery":
			item = build_battery_flashlight(is_fp)
		_:
			# "normal" and default
			item = build_normal_flashlight(is_fp)
	if item and is_fp:
		if lower_mode in ["key_grille_living", "key_grille_guest", "key_grille_porch", "key_grille_garage", "key_grille_kitchen", "key_front_gate", "key_back_gate", "bolt_cutter", "crowbar", "gate_fuse", "spark_plug", "air_gun", "car_key", "well_crank", "easter_egg_keyring"]:
			item.scale = Vector3(1.12, 1.12, 1.12)
			item.position = Vector3(0.0, -0.02, -0.03)
		elif lower_mode in ["car_battery", "petrol_can"]:
			item.scale = Vector3(0.76, 0.76, 0.76)
			item.position = Vector3(0.02, -0.06, -0.04)
	if item and lower_mode in ["normal", "battery", "crank", "uv", "lantern"]:
		set_item_light_state(item, is_active, mode)
	return item


static func build_normal_flashlight(is_fp: bool = false) -> Node3D:
	## Classic matte-black anodized aluminum 2-D cell police/Maglite torch.
	var root := Node3D.new()
	root.name = "NormalFlashlight"
	var sf: float = 1.0 if is_fp else 0.88

	var mat_body := _make_mat(Color(0.11, 0.115, 0.125), 0.42, 0.68)
	var mat_knurl := _make_mat(Color(0.085, 0.09, 0.10), 0.78, 0.35)
	var mat_ring := _make_mat(Color(0.68, 0.70, 0.74), 0.24, 0.90)
	var mat_rubber := _make_mat(Color(0.08, 0.08, 0.09), 0.88, 0.05)
	var mat_reflector := _make_mat(Color(0.88, 0.90, 0.92), 0.14, 0.92)
	var mat_bulb := _make_mat(Color(0.58, 0.56, 0.50), 0.20, 0.55)
	var mat_lens := _make_glass_mat(Color(0.16, 0.18, 0.20, 0.45), 0.08)

	# 1. Lathe-turned stepped barrel, tailcap, flared head cone & front bezel lip (facing -Z)
	var body_profile: Array = [
		Vector2(0.001, 0.102 * sf),
		Vector2(0.017 * sf, 0.102 * sf),
		Vector2(0.0225 * sf, 0.097 * sf),
		Vector2(0.0225 * sf, 0.072 * sf),
		Vector2(0.0205 * sf, 0.070 * sf),
		Vector2(0.0205 * sf, -0.028 * sf),
		Vector2(0.0225 * sf, -0.032 * sf),
		Vector2(0.0225 * sf, -0.048 * sf),
		Vector2(0.0315 * sf, -0.072 * sf),
		Vector2(0.0355 * sf, -0.078 * sf),
		Vector2(0.0355 * sf, -0.106 * sf),
		Vector2(0.0335 * sf, -0.111 * sf),
		Vector2(0.0310 * sf, -0.111 * sf),
		Vector2(0.0310 * sf, -0.100 * sf),
		Vector2(0.0295 * sf, -0.098 * sf),
	]
	root.add_child(_create_lathe_mesh(body_profile, mat_body, 24, true, false))

	# 2. Machined diamond-knurl grip sleeve + subtle silver trim rings
	var grip := _create_cylinder(0.0213 * sf, 0.0213 * sf, 0.072 * sf, mat_knurl)
	grip.rotation_degrees.x = 90.0
	grip.position = Vector3(0.0, 0.0, 0.024 * sf)
	root.add_child(grip)

	for rz in [-0.016, 0.064]:
		var trim := _create_cylinder(0.0218 * sf, 0.0218 * sf, 0.004 * sf, mat_ring)
		trim.rotation_degrees.x = 90.0
		trim.position = Vector3(0.0, 0.0, rz * sf)
		root.add_child(trim)

	# 3. Recessed anodized bezel face trim ring
	var bezel_lip := _create_lathe_mesh([
		Vector2(0.0310 * sf, -0.110 * sf),
		Vector2(0.0342 * sf, -0.110 * sf),
		Vector2(0.0348 * sf, -0.106 * sf),
		Vector2(0.0310 * sf, -0.106 * sf),
	], mat_ring, 24, true, false)
	root.add_child(bezel_lip)

	# 4. Deep mirror parabolic reflector bowl inside head
	var refl_profile: Array = [
		Vector2(0.006 * sf, -0.068 * sf),
		Vector2(0.013 * sf, -0.074 * sf),
		Vector2(0.022 * sf, -0.086 * sf),
		Vector2(0.0285 * sf, -0.101 * sf),
		Vector2(0.0305 * sf, -0.103 * sf),
	]
	root.add_child(_create_lathe_mesh(refl_profile, mat_reflector, 24, true, true))

	# 5. Visible tungsten/LED bulb dome inside reflector
	var bulb := _create_sphere(0.0065 * sf, mat_bulb)
	bulb.name = "Bulb"
	bulb.position = Vector3(0.0, 0.0, -0.075 * sf)
	root.add_child(bulb)

	# 6. Recessed clear glass lens seated inside bezel lip
	var lens := _create_cylinder(0.0308 * sf, 0.0308 * sf, 0.003 * sf, mat_lens)
	lens.name = "Lens"
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.0, -0.105 * sf)
	root.add_child(lens)

	# 7. Classic stepped rubber thumb push-switch boot on head collar (+Y)
	var sw_collar := _create_cylinder(0.0105 * sf, 0.0115 * sf, 0.008 * sf, mat_ring)
	sw_collar.position = Vector3(0.0, 0.0225 * sf, -0.038 * sf)
	root.add_child(sw_collar)
	var sw_boot := _create_cylinder(0.0072 * sf, 0.0082 * sf, 0.008 * sf, mat_rubber)
	sw_boot.position = Vector3(0.0, 0.0275 * sf, -0.038 * sf)
	root.add_child(sw_boot)

	# 8. Rear lanyard D-ring
	var ring_pts: Array[Vector3] = []
	for i in range(9):
		var a := lerpf(-PI * 0.55, PI * 0.55, float(i) / 8.0)
		ring_pts.append(Vector3(sin(a) * 0.010 * sf, 0.0, (0.103 + cos(a) * 0.010) * sf))
	root.add_child(_create_tube_path(ring_pts, 0.0018 * sf, mat_ring, 8))

	root.set_meta("lens_mesh", lens)
	root.set_meta("lens_mat", mat_lens)
	root.set_meta("bulb_mesh", bulb)
	root.set_meta("bulb_mat", mat_bulb)
	root.set_meta("item_mode", "normal")
	root.set_meta("light_offset", Vector3(0.0, 0.0, -0.118 * sf))
	return root


static func build_battery_flashlight(is_fp: bool = false) -> Node3D:
	## Classic vintage heavy-duty chrome & deep crimson-red searchlight torch.
	var root := Node3D.new()
	root.name = "BatteryFlashlight"
	var sf: float = 1.0 if is_fp else 0.88

	var mat_chrome := _make_mat(Color(0.76, 0.78, 0.81), 0.24, 0.90)
	var mat_red := _make_mat(Color(0.62, 0.11, 0.10), 0.36, 0.25)
	var mat_rubber := _make_mat(Color(0.09, 0.09, 0.10), 0.86, 0.05)
	var mat_reflector := _make_mat(Color(0.92, 0.93, 0.95), 0.12, 0.94)
	var mat_bulb := _make_mat(Color(0.62, 0.58, 0.48), 0.18, 0.55)
	var mat_lens := _make_glass_mat(Color(0.16, 0.17, 0.19, 0.42), 0.08)

	# 1. Chrome-steel barrel body
	var barrel_profile: Array = [
		Vector2(0.001, 0.105 * sf),
		Vector2(0.020 * sf, 0.105 * sf),
		Vector2(0.0245 * sf, 0.100 * sf),
		Vector2(0.0245 * sf, 0.086 * sf),
		Vector2(0.0225 * sf, 0.084 * sf),
		Vector2(0.0225 * sf, -0.024 * sf),
		Vector2(0.0240 * sf, -0.028 * sf),
		Vector2(0.0240 * sf, -0.044 * sf),
	]
	root.add_child(_create_lathe_mesh(barrel_profile, mat_chrome, 24, true, false))

	# 6 longitudinal vintage fluted ribs around chrome barrel
	for ri in range(6):
		var ang := TAU * float(ri) / 6.0
		var rib := _create_box(Vector3(0.004 * sf, 0.004 * sf, 0.094 * sf), mat_chrome)
		rib.position = Vector3(cos(ang) * 0.0222 * sf, sin(ang) * 0.0222 * sf, 0.030 * sf)
		rib.rotation.z = ang
		root.add_child(rib)

	# 2. Classic vintage deep-red painted collar band & wide flared head hood
	var head_profile: Array = [
		Vector2(0.0238 * sf, -0.042 * sf),
		Vector2(0.0340 * sf, -0.064 * sf),
		Vector2(0.0420 * sf, -0.084 * sf),
		Vector2(0.0425 * sf, -0.106 * sf),
		Vector2(0.0385 * sf, -0.112 * sf),
		Vector2(0.0365 * sf, -0.104 * sf),
	]
	root.add_child(_create_lathe_mesh(head_profile, mat_red, 24, true, false))

	# Chrome trim ring behind red head hood
	var collar := _create_cylinder(0.0265 * sf, 0.0248 * sf, 0.012 * sf, mat_chrome)
	collar.rotation_degrees.x = 90.0
	collar.position = Vector3(0.0, 0.0, -0.040 * sf)
	root.add_child(collar)

	# 3. Black rubber shock-guard bumper rim wrapping front bezel
	var bumper_profile: Array = [
		Vector2(0.0372 * sf, -0.115 * sf),
		Vector2(0.0442 * sf, -0.115 * sf),
		Vector2(0.0458 * sf, -0.108 * sf),
		Vector2(0.0450 * sf, -0.098 * sf),
		Vector2(0.0422 * sf, -0.098 * sf),
		Vector2(0.0422 * sf, -0.108 * sf),
		Vector2(0.0372 * sf, -0.110 * sf),
	]
	root.add_child(_create_lathe_mesh(bumper_profile, mat_rubber, 24, true, false))

	# 4. Wide deep mirror parabolic reflector bowl
	var refl_profile: Array = [
		Vector2(0.007 * sf, -0.062 * sf),
		Vector2(0.017 * sf, -0.070 * sf),
		Vector2(0.029 * sf, -0.086 * sf),
		Vector2(0.036 * sf, -0.103 * sf),
		Vector2(0.0375 * sf, -0.107 * sf),
	]
	root.add_child(_create_lathe_mesh(refl_profile, mat_reflector, 24, true, true))

	# 5. Warm halogen bulb dome + recessed glass lens
	var bulb := _create_sphere(0.0080 * sf, mat_bulb)
	bulb.name = "Bulb"
	bulb.position = Vector3(0.0, 0.0, -0.071 * sf)
	root.add_child(bulb)

	var lens := _create_cylinder(0.0370 * sf, 0.0370 * sf, 0.003 * sf, mat_lens)
	lens.name = "Lens"
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.0, -0.109 * sf)
	root.add_child(lens)

	# 6. Riveted brushed-steel thumb-slide switch housing (+Y)
	var sw_plate := _create_box(Vector3(0.016 * sf, 0.006 * sf, 0.044 * sf), mat_chrome)
	sw_plate.position = Vector3(0.0, 0.0235 * sf, -0.006 * sf)
	root.add_child(sw_plate)
	var sw_knob := _create_box(Vector3(0.011 * sf, 0.0075 * sf, 0.017 * sf), mat_red)
	sw_knob.position = Vector3(0.0, 0.0285 * sf, -0.011 * sf)
	root.add_child(sw_knob)
	for rvz in [-0.022, 0.010]:
		var rivet := _create_cylinder(0.0020 * sf, 0.0020 * sf, 0.003 * sf, mat_rubber)
		rivet.position = Vector3(0.0, 0.0268 * sf, rvz * sf)
		root.add_child(rivet)

	# 7. Folded rear hang ring
	var ring_pts: Array[Vector3] = []
	for i in range(9):
		var a := lerpf(-PI * 0.55, PI * 0.55, float(i) / 8.0)
		ring_pts.append(Vector3(sin(a) * 0.012 * sf, 0.0, (0.106 + cos(a) * 0.011) * sf))
	root.add_child(_create_tube_path(ring_pts, 0.0020 * sf, mat_chrome, 8))

	root.set_meta("lens_mesh", lens)
	root.set_meta("lens_mat", mat_lens)
	root.set_meta("bulb_mesh", bulb)
	root.set_meta("bulb_mat", mat_bulb)
	root.set_meta("item_mode", "battery")
	root.set_meta("light_offset", Vector3(0.0, 0.0, -0.125 * sf))
	return root


static func build_chest_mount_bracket() -> Node3D:
	## Compact dark nylon shoulder-strap clip plate behind chest-mounted torches in 3rd person.
	var root := Node3D.new()
	root.name = "ChestMountBracket"
	var mat_nylon := _make_mat(Color(0.09, 0.095, 0.105), 0.90, 0.04)
	var mat_metal := _make_mat(Color(0.42, 0.44, 0.47), 0.36, 0.80)
	var strap := _create_box(Vector3(0.052, 0.145, 0.010), mat_nylon)
	strap.position = Vector3(0.0, 0.0, 0.024)
	root.add_child(strap)
	var plate := _create_box(Vector3(0.046, 0.058, 0.012), mat_metal)
	plate.position = Vector3(0.0, 0.0, 0.016)
	root.add_child(plate)
	var clip_lip := _create_box(Vector3(0.036, 0.010, 0.018), mat_nylon)
	clip_lip.position = Vector3(0.0, 0.032, 0.014)
	root.add_child(clip_lip)
	return root


static func build_crank_flashlight(is_fp: bool = false) -> Node3D:
	## Clip-on Pull-Cord Chest Dynamo emergency torch with hanging T-handle ripcord.
	var root := Node3D.new()
	root.name = "CrankFlashlight"
	var sf: float = 1.0 if is_fp else 0.85

	var mat_olive := _make_mat(Color(0.24, 0.27, 0.21), 0.62, 0.20)
	var mat_ochre := _make_mat(Color(0.76, 0.56, 0.16), 0.56, 0.12)
	var mat_rubber := _make_mat(Color(0.10, 0.105, 0.115), 0.88, 0.06)
	var mat_steel := _make_mat(Color(0.68, 0.70, 0.74), 0.28, 0.86)
	var mat_reflector := _make_mat(Color(0.88, 0.90, 0.92), 0.16, 0.90)
	var mat_bulb := _make_mat(Color(0.72, 0.74, 0.76), 0.20, 0.45)
	var mat_lens := _make_glass_mat(Color(0.16, 0.18, 0.20, 0.40), 0.08)

	# 1. Compact clip-on dynamo housing (taller, shallower for chest-strap mounting)
	var core := _create_box(Vector3(0.068 * sf, 0.088 * sf, 0.056 * sf), mat_olive)
	core.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(core)

	var top_bumper := _create_box(Vector3(0.072 * sf, 0.012 * sf, 0.060 * sf), mat_rubber)
	top_bumper.position = Vector3(0.0, 0.044 * sf, 0.0)
	root.add_child(top_bumper)
	var bot_bumper := _create_box(Vector3(0.072 * sf, 0.012 * sf, 0.060 * sf), mat_rubber)
	bot_bumper.position = Vector3(0.0, -0.044 * sf, 0.0)
	root.add_child(bot_bumper)

	# Safety-ochre diagonal side trim panels
	for sx in [-1.0, 1.0]:
		var side_trim := _create_box(Vector3(0.006 * sf, 0.062 * sf, 0.044 * sf), mat_ochre)
		side_trim.position = Vector3(sx * 0.035 * sf, 0.002 * sf, 0.0)
		root.add_child(side_trim)

	# Rear metal alligator/strap clip
	var chest_clip := _create_box(Vector3(0.042 * sf, 0.064 * sf, 0.010 * sf), mat_steel)
	chest_clip.name = "ChestClip"
	chest_clip.position = Vector3(0.0, 0.006 * sf, 0.033 * sf)
	root.add_child(chest_clip)

	# 2. Front circular rubber-armored reflector bezel & triple-LED cluster (facing -Z)
	var bezel_profile: Array = [
		Vector2(0.025 * sf, -0.024 * sf),
		Vector2(0.032 * sf, -0.032 * sf),
		Vector2(0.033 * sf, -0.044 * sf),
		Vector2(0.030 * sf, -0.048 * sf),
		Vector2(0.027 * sf, -0.048 * sf),
		Vector2(0.0265 * sf, -0.040 * sf),
	]
	var bezel := _create_lathe_mesh(bezel_profile, mat_rubber, 20, true, false)
	bezel.position = Vector3(0.0, 0.010 * sf, 0.0)
	root.add_child(bezel)

	var refl_profile: Array = [
		Vector2(0.015 * sf, -0.029 * sf),
		Vector2(0.022 * sf, -0.035 * sf),
		Vector2(0.0265 * sf, -0.043 * sf),
	]
	var refl := _create_lathe_mesh(refl_profile, mat_reflector, 20, true, true)
	refl.position = Vector3(0.0, 0.010 * sf, 0.0)
	root.add_child(refl)

	var backplate := _create_cylinder(0.020 * sf, 0.020 * sf, 0.004 * sf, mat_reflector)
	backplate.rotation_degrees.x = 90.0
	backplate.position = Vector3(0.0, 0.010 * sf, -0.028 * sf)
	root.add_child(backplate)

	var bulbs: Array[MeshInstance3D] = []
	for li in range(3):
		var a := deg_to_rad(90.0 + float(li) * 120.0)
		var led := _create_sphere(0.0058 * sf, mat_bulb)
		led.name = "LED_%d" % li
		led.position = Vector3(cos(a) * 0.0105 * sf, 0.010 * sf + sin(a) * 0.0105 * sf, -0.032 * sf)
		root.add_child(led)
		bulbs.append(led)

	var lens := _create_cylinder(0.0265 * sf, 0.0265 * sf, 0.003 * sf, mat_lens)
	lens.name = "Lens"
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.010 * sf, -0.044 * sf)
	root.add_child(lens)

	# 3. Top toggle switch & tiny red dynamo charge pip
	var sw_base := _create_box(Vector3(0.022 * sf, 0.006 * sf, 0.022 * sf), mat_rubber)
	sw_base.position = Vector3(0.0, 0.052 * sf, -0.004 * sf)
	root.add_child(sw_base)
	var sw_tab := _create_box(Vector3(0.014 * sf, 0.006 * sf, 0.010 * sf), mat_ochre)
	sw_tab.position = Vector3(0.0, 0.057 * sf, -0.006 * sf)
	root.add_child(sw_tab)
	var pip := _create_sphere(0.0032 * sf, _make_mat(Color(0.65, 0.14, 0.10), 0.35, 0.1))
	pip.position = Vector3(0.022 * sf, 0.052 * sf, -0.004 * sf)
	root.add_child(pip)

	# 4. Bottom grommet + braided pull cord + ergonomic T-handle (both pull_cord & legacy crank_arm metadata)
	var grommet := _create_cylinder(0.008 * sf, 0.009 * sf, 0.010 * sf, mat_rubber)
	grommet.position = Vector3(0.0, -0.052 * sf, -0.006 * sf)
	root.add_child(grommet)

	var pull_cord_pivot := Node3D.new()
	pull_cord_pivot.name = "PullCordPivot"
	pull_cord_pivot.position = Vector3(0.0, -0.054 * sf, -0.006 * sf)
	root.add_child(pull_cord_pivot)

	var cord_mesh := _create_cylinder(0.0032 * sf, 0.0032 * sf, 0.056 * sf, mat_rubber)
	cord_mesh.name = "CordMesh"
	cord_mesh.position = Vector3(0.0, -0.028 * sf, 0.0)
	pull_cord_pivot.add_child(cord_mesh)

	var pull_handle := Node3D.new()
	pull_handle.name = "PullHandle"
	pull_handle.position = Vector3(0.0, -0.060 * sf, 0.0)
	pull_cord_pivot.add_child(pull_handle)

	var knob := _create_cylinder(0.0085 * sf, 0.0085 * sf, 0.048 * sf, mat_ochre)
	knob.name = "Knob"
	knob.rotation_degrees.z = 90.0
	pull_handle.add_child(knob)
	for sx in [-1.0, 1.0]:
		var end_cap := _create_cylinder(0.0095 * sf, 0.0095 * sf, 0.010 * sf, mat_rubber)
		end_cap.rotation_degrees.z = 90.0
		end_cap.position = Vector3(sx * 0.021 * sf, 0.0, 0.0)
		pull_handle.add_child(end_cap)

	root.set_meta("pull_cord", pull_cord_pivot)
	root.set_meta("pull_handle", pull_handle)
	root.set_meta("crank_arm", pull_cord_pivot)
	root.set_meta("lens_mesh", lens)
	root.set_meta("lens_mat", mat_lens)
	root.set_meta("bulb_meshes", bulbs)
	root.set_meta("bulb_mat", mat_bulb)
	root.set_meta("item_mode", "crank")
	root.set_meta("light_offset", Vector3(0.0, 0.010 * sf, -0.045 * sf))
	return root


static func build_uv_flashlight(is_fp: bool = false) -> Node3D:
	## Classic forensic / tactical machined-aluminum UV blacklight torch.
	var root := Node3D.new()
	root.name = "UVFlashlight"
	var sf: float = 1.0 if is_fp else 0.88

	var mat_gunmetal := _make_mat(Color(0.14, 0.145, 0.165), 0.36, 0.78)
	var mat_knurl := _make_mat(Color(0.10, 0.10, 0.12), 0.80, 0.45)
	var mat_violet := _make_mat(Color(0.46, 0.16, 0.72), 0.30, 0.78)
	var mat_steel := _make_mat(Color(0.32, 0.33, 0.36), 0.38, 0.86)
	var mat_rubber := _make_mat(Color(0.08, 0.08, 0.09), 0.88, 0.05)
	var mat_reflector := _make_mat(Color(0.76, 0.74, 0.82), 0.16, 0.88)
	var mat_bulb := _make_mat(Color(0.28, 0.14, 0.42), 0.18, 0.45)
	var mat_lens := _make_glass_mat(Color(0.12, 0.04, 0.22, 0.68), 0.06)

	# 1. Lathe-turned tactical barrel with shrouded tailcap & stepped head
	var body_profile: Array = [
		Vector2(0.001, 0.104 * sf),
		Vector2(0.021 * sf, 0.104 * sf),
		Vector2(0.0235 * sf, 0.098 * sf),
		Vector2(0.0235 * sf, 0.072 * sf),
		Vector2(0.0205 * sf, 0.069 * sf),
		Vector2(0.0205 * sf, -0.022 * sf),
		Vector2(0.0255 * sf, -0.028 * sf),
		Vector2(0.0255 * sf, -0.056 * sf),
		Vector2(0.0325 * sf, -0.072 * sf),
		Vector2(0.0345 * sf, -0.082 * sf),
		Vector2(0.0345 * sf, -0.108 * sf),
		Vector2(0.0315 * sf, -0.112 * sf),
		Vector2(0.0295 * sf, -0.112 * sf),
		Vector2(0.0295 * sf, -0.102 * sf),
	]
	root.add_child(_create_lathe_mesh(body_profile, mat_gunmetal, 24, true, false))

	# 2. Machined knurling grip sleeve
	var grip := _create_cylinder(0.0214 * sf, 0.0214 * sf, 0.064 * sf, mat_knurl)
	grip.rotation_degrees.x = 90.0
	grip.position = Vector3(0.0, 0.0, 0.024 * sf)
	root.add_child(grip)

	# 3. 4 crisp radial heat-sink cooling fins at the head neck
	for fi in range(4):
		var fin := _create_cylinder(0.0290 * sf, 0.0290 * sf, 0.0028 * sf, mat_gunmetal)
		fin.rotation_degrees.x = 90.0
		fin.position = Vector3(0.0, 0.0, (-0.030 - float(fi) * 0.0072) * sf)
		root.add_child(fin)

	# 4. Refined dark-violet anodized accent ring on bezel shoulder
	var v_ring := _create_cylinder(0.0352 * sf, 0.0350 * sf, 0.007 * sf, mat_violet)
	v_ring.rotation_degrees.x = 90.0
	v_ring.position = Vector3(0.0, 0.0, -0.095 * sf)
	root.add_child(v_ring)

	# 5. Recessed reflector + 3-die UV emitter cluster behind smoky-purple Woods glass lens
	var refl_profile: Array = [
		Vector2(0.015 * sf, -0.076 * sf),
		Vector2(0.023 * sf, -0.088 * sf),
		Vector2(0.029 * sf, -0.102 * sf),
	]
	root.add_child(_create_lathe_mesh(refl_profile, mat_reflector, 24, true, true))

	var uv_plate := _create_cylinder(0.020 * sf, 0.020 * sf, 0.004 * sf, mat_reflector)
	uv_plate.rotation_degrees.x = 90.0
	uv_plate.position = Vector3(0.0, 0.0, -0.076 * sf)
	root.add_child(uv_plate)

	var bulbs: Array[MeshInstance3D] = []
	for li in range(3):
		var a := deg_to_rad(90.0 + float(li) * 120.0)
		var die := _create_sphere(0.0055 * sf, mat_bulb)
		die.name = "UVDie_%d" % li
		die.position = Vector3(cos(a) * 0.010 * sf, sin(a) * 0.010 * sf, -0.080 * sf)
		root.add_child(die)
		bulbs.append(die)

	var lens := _create_cylinder(0.0295 * sf, 0.0295 * sf, 0.003 * sf, mat_lens)
	lens.name = "Lens"
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.0, -0.106 * sf)
	root.add_child(lens)

	# 6. Tactical steel side pocket clip (-X) + shrouded tailcap button (+Z)
	var clip_bar := _create_box(Vector3(0.003 * sf, 0.008 * sf, 0.068 * sf), mat_steel)
	clip_bar.position = Vector3(-0.026 * sf, 0.0, 0.036 * sf)
	root.add_child(clip_bar)
	var clip_mount := _create_cylinder(0.0238 * sf, 0.0238 * sf, 0.009 * sf, mat_steel)
	clip_mount.rotation_degrees.x = 90.0
	clip_mount.position = Vector3(0.0, 0.0, 0.066 * sf)
	root.add_child(clip_mount)

	var tail_btn := _create_cylinder(0.011 * sf, 0.012 * sf, 0.007 * sf, mat_rubber)
	tail_btn.rotation_degrees.x = 90.0
	tail_btn.position = Vector3(0.0, 0.0, 0.106 * sf)
	root.add_child(tail_btn)

	root.set_meta("lens_mesh", lens)
	root.set_meta("lens_mat", mat_lens)
	root.set_meta("bulb_meshes", bulbs)
	root.set_meta("bulb_mat", mat_bulb)
	root.set_meta("item_mode", "uv")
	root.set_meta("light_offset", Vector3(0.0, 0.0, -0.118 * sf))
	return root


static func build_lantern(is_fp: bool = false) -> Node3D:
	## Classic hurricane kerosene lantern (Dietz / Feuerhand style) with curved
	## air-draft tubes, bulbous blown glass globe, wire guard cage, and live
	## animated kerosene flame inside. Root (0,0,0) sits at the top handle grip.
	var root := Node3D.new()
	root.name = "Lantern"
	var sf: float = 0.80 if is_fp else 1.15

	var mat_iron := _make_mat(Color(0.20, 0.215, 0.19), 0.50, 0.72)
	var mat_iron_dark := _make_mat(Color(0.14, 0.15, 0.14), 0.62, 0.62)
	var mat_brass := _make_mat(Color(0.76, 0.58, 0.24), 0.30, 0.86)
	var mat_wood := _make_mat(Color(0.38, 0.24, 0.13), 0.76, 0.06)
	var mat_wire := _make_mat(Color(0.42, 0.43, 0.44), 0.38, 0.85)
	var mat_glass := _make_glass_mat(Color(0.84, 0.88, 0.90, 0.22), 0.08)
	var mat_wick := _make_mat(Color(0.10, 0.09, 0.08), 0.95, 0.0)

	# 1. Turned barrel-shaped wooden grip handle at (0,0,0) + brass end ferrules
	var grip_profile: Array = [
		Vector2(0.008 * sf, -0.044 * sf),
		Vector2(0.011 * sf, -0.036 * sf),
		Vector2(0.0135 * sf, 0.0),
		Vector2(0.011 * sf, 0.036 * sf),
		Vector2(0.008 * sf, 0.044 * sf),
	]
	var grip := _create_lathe_mesh(grip_profile, mat_wood, 18, false, false)
	grip.rotation_degrees.z = 90.0
	root.add_child(grip)
	for sx in [-1.0, 1.0]:
		var ferrule := _create_cylinder(0.0095 * sf, 0.0095 * sf, 0.009 * sf, mat_brass)
		ferrule.rotation_degrees.z = 90.0
		ferrule.position = Vector3(sx * 0.042 * sf, 0.0, 0.0)
		root.add_child(ferrule)

	# 2. Arched curved steel wire bail handle sweeping cleanly to side hinge lugs
	var hood_y := -0.140 * sf
	var hinge_y := hood_y - 0.014 * sf
	for sx in [-1.0, 1.0]:
		var bail_pts: Array[Vector3] = [
			Vector3(sx * 0.044 * sf, 0.0, 0.0),
			Vector3(sx * 0.068 * sf, -0.008 * sf, 0.0),
			Vector3(sx * 0.080 * sf, -0.038 * sf, 0.0),
			Vector3(sx * 0.079 * sf, -0.095 * sf, 0.0),
			Vector3(sx * 0.072 * sf, hinge_y + 0.008 * sf, 0.0),
			Vector3(sx * 0.062 * sf, hinge_y, 0.0),
		]
		root.add_child(_create_tube_path(bail_pts, 0.0030 * sf, mat_wire, 8))

		var lug := _create_box(Vector3(0.014 * sf, 0.016 * sf, 0.016 * sf), mat_brass)
		lug.position = Vector3(sx * 0.060 * sf, hinge_y, 0.0)
		root.add_child(lug)

	# 3. Tiered vented hurricane chimney cap & heat dome
	var cap_profile: Array = [
		Vector2(0.001, -0.092 * sf),
		Vector2(0.024 * sf, -0.094 * sf),
		Vector2(0.033 * sf, -0.104 * sf),
		Vector2(0.026 * sf, -0.112 * sf),
		Vector2(0.026 * sf, -0.128 * sf),
		Vector2(0.042 * sf, -0.138 * sf),
		Vector2(0.056 * sf, -0.150 * sf),
		Vector2(0.052 * sf, -0.162 * sf),
		Vector2(0.040 * sf, -0.165 * sf),
	]
	root.add_child(_create_lathe_mesh(cap_profile, mat_iron_dark, 24, false, true))

	# Small brass chimney finial ring at top of dome
	var top_ring := _create_cylinder(0.016 * sf, 0.016 * sf, 0.004 * sf, mat_brass)
	top_ring.position = Vector3(0.0, -0.096 * sf, 0.0)
	root.add_child(top_ring)

	# 4. Classic bulbous blown-glass hurricane globe
	var globe_y := -0.212 * sf
	var globe_profile: Array = [
		Vector2(0.036 * sf, -0.261 * sf),
		Vector2(0.041 * sf, -0.249 * sf),
		Vector2(0.050 * sf, -0.228 * sf),
		Vector2(0.052 * sf, -0.212 * sf),
		Vector2(0.048 * sf, -0.194 * sf),
		Vector2(0.039 * sf, -0.174 * sf),
		Vector2(0.035 * sf, -0.163 * sf),
	]
	var globe := _create_lathe_mesh(globe_profile, mat_glass, 24, false, true)
	globe.name = "Globe"
	root.add_child(globe)

	# Upper & lower brass globe retainer collars
	var top_collar := _create_cylinder(0.039 * sf, 0.041 * sf, 0.010 * sf, mat_brass)
	top_collar.position = Vector3(0.0, -0.164 * sf, 0.0)
	root.add_child(top_collar)
	var bot_collar := _create_cylinder(0.042 * sf, 0.047 * sf, 0.014 * sf, mat_brass)
	bot_collar.position = Vector3(0.0, -0.264 * sf, 0.0)
	root.add_child(bot_collar)

	# 5. Curved left & right hollow hurricane air-draft tubes arching tank -> chimney
	for sx in [-1.0, 1.0]:
		var draft_pts: Array[Vector3] = [
			Vector3(sx * 0.048 * sf, -0.276 * sf, 0.0),
			Vector3(sx * 0.068 * sf, -0.266 * sf, 0.0),
			Vector3(sx * 0.074 * sf, -0.240 * sf, 0.0),
			Vector3(sx * 0.074 * sf, -0.192 * sf, 0.0),
			Vector3(sx * 0.066 * sf, -0.162 * sf, 0.0),
			Vector3(sx * 0.049 * sf, -0.146 * sf, 0.0),
			Vector3(sx * 0.025 * sf, -0.132 * sf, 0.0),
		]
		root.add_child(_create_tube_path(draft_pts, 0.0080 * sf, mat_iron, 12))

	# 6. 4 curved protective wire cage guards + horizontal belly wire ring
	for ang_deg in [35.0, 145.0, -35.0, -145.0]:
		var a := deg_to_rad(ang_deg)
		var ca := cos(a)
		var sa := sin(a)
		var guard_pts: Array[Vector3] = [
			Vector3(ca * 0.045 * sf, -0.262 * sf, sa * 0.045 * sf),
			Vector3(ca * 0.056 * sf, -0.232 * sf, sa * 0.056 * sf),
			Vector3(ca * 0.058 * sf, -0.212 * sf, sa * 0.058 * sf),
			Vector3(ca * 0.054 * sf, -0.190 * sf, sa * 0.054 * sf),
			Vector3(ca * 0.043 * sf, -0.164 * sf, sa * 0.043 * sf),
		]
		root.add_child(_create_tube_path(guard_pts, 0.0018 * sf, mat_wire, 6))

	var belly_pts: Array[Vector3] = []
	for bi in range(25):
		var a := TAU * float(bi) / 24.0
		belly_pts.append(Vector3(cos(a) * 0.0575 * sf, -0.212 * sf, sin(a) * 0.0575 * sf))
	root.add_child(_create_tube_path(belly_pts, 0.0016 * sf, mat_wire, 6))

	# 7. Domed kerosene fuel tank (fount) seated flush at base_bottom_y = -0.325 * sf
	var base_bottom_y := -0.325 * sf
	var tank_profile: Array = [
		Vector2(0.001, base_bottom_y),
		Vector2(0.072 * sf, base_bottom_y),
		Vector2(0.076 * sf, -0.319 * sf),
		Vector2(0.074 * sf, -0.306 * sf),
		Vector2(0.068 * sf, -0.285 * sf),
		Vector2(0.058 * sf, -0.273 * sf),
		Vector2(0.044 * sf, -0.268 * sf),
	]
	root.add_child(_create_lathe_mesh(tank_profile, mat_iron, 24, false, false))

	# Miniature brass fuel filler cap on front-left tank shoulder
	var filler := _create_cylinder(0.0085 * sf, 0.0095 * sf, 0.011 * sf, mat_brass)
	filler.position = Vector3(-0.040 * sf, -0.274 * sf, 0.032 * sf)
	filler.rotation_degrees = Vector3(14.0, 0.0, 18.0)
	root.add_child(filler)

	# 8. Brass burner cone, wick-adjuster wheel (+X), and flat charred wick
	var burner := _create_cylinder(0.013 * sf, 0.025 * sf, 0.022 * sf, mat_brass)
	burner.position = Vector3(0.0, -0.252 * sf, 0.0)
	root.add_child(burner)

	var stem := _create_cylinder(0.0022 * sf, 0.0022 * sf, 0.052 * sf, mat_brass)
	stem.rotation_degrees.z = 90.0
	stem.position = Vector3(0.036 * sf, -0.256 * sf, 0.010 * sf)
	root.add_child(stem)
	var wheel := _create_cylinder(0.009 * sf, 0.009 * sf, 0.004 * sf, mat_brass)
	wheel.rotation_degrees.z = 90.0
	wheel.position = Vector3(0.062 * sf, -0.256 * sf, 0.010 * sf)
	root.add_child(wheel)

	var wick := _create_box(Vector3(0.011 * sf, 0.012 * sf, 0.003 * sf), mat_wick)
	wick.name = "Wick"
	wick.position = Vector3(0.0, -0.239 * sf, 0.0)
	root.add_child(wick)

	# 9. Live animated multi-layer kerosene flame inside the globe
	var flame_fx: Node3D = LANTERN_FLAME_FX_SCRIPT.new()
	flame_fx.name = "FlameRoot"
	flame_fx.position = Vector3(0.0, -0.235 * sf, 0.0)
	flame_fx.call("setup", sf)
	root.add_child(flame_fx)

	root.set_meta("globe_mesh", globe)
	root.set_meta("globe_mat", mat_glass)
	root.set_meta("wick_mesh", wick)
	root.set_meta("wick_mat", mat_wick)
	root.set_meta("flame_fx", flame_fx)
	root.set_meta("base_bottom_y", base_bottom_y)
	root.set_meta("item_mode", "lantern")
	root.set_meta("light_offset", Vector3(0.0, globe_y, 0.0))
	return root


## Zero-allocation in-place lens / bulb / flame state updates.
static func set_item_light_state(item_root: Node3D, is_active: bool, mode: String = "") -> void:
	if not item_root or not is_instance_valid(item_root):
		return

	if item_root.has_meta("_last_lit_state") and bool(item_root.get_meta("_last_lit_state")) == is_active:
		return
	item_root.set_meta("_last_lit_state", is_active)

	var item_mode: String = mode.to_lower()
	if item_mode.is_empty() and item_root.has_meta("item_mode"):
		item_mode = str(item_root.get_meta("item_mode"))
	if item_mode not in ["normal", "battery", "crank", "uv", "lantern", ""]:
		return

	if item_mode == "lantern":
		var mat_g: StandardMaterial3D = item_root.get_meta("globe_mat", null) as StandardMaterial3D if item_root.has_meta("globe_mat") else null
		if mat_g:
			mat_g.emission_enabled = true
			if is_active:
				mat_g.albedo_color = Color(1.0, 0.88, 0.56, 0.24)
				mat_g.emission = Color(1.0, 0.72, 0.30) * 0.22
				mat_g.emission_energy_multiplier = 1.0
				mat_g.roughness = 0.08
			else:
				mat_g.albedo_color = Color(0.84, 0.88, 0.90, 0.22)
				mat_g.emission = Color.BLACK
				mat_g.emission_energy_multiplier = 0.0
				mat_g.roughness = 0.08

		var mat_w: StandardMaterial3D = item_root.get_meta("wick_mat", null) as StandardMaterial3D if item_root.has_meta("wick_mat") else null
		if mat_w:
			mat_w.emission_enabled = true
			if is_active:
				mat_w.albedo_color = Color(0.28, 0.14, 0.05)
				mat_w.emission = Color(1.0, 0.48, 0.12) * 1.4
				mat_w.emission_energy_multiplier = 1.0
			else:
				mat_w.albedo_color = Color(0.10, 0.09, 0.08)
				mat_w.emission = Color.BLACK
				mat_w.emission_energy_multiplier = 0.0

		var flame_fx = item_root.get_meta("flame_fx", null) if item_root.has_meta("flame_fx") else null
		if flame_fx and is_instance_valid(flame_fx) and flame_fx.has_method("set_lit"):
			flame_fx.call("set_lit", is_active)
		return

	# Flashlights (normal, battery, crank, uv): update cached glass lens & internal bulb/LED material
	var lens_mat: StandardMaterial3D = item_root.get_meta("lens_mat", null) as StandardMaterial3D if item_root.has_meta("lens_mat") else null
	var bulb_mat: StandardMaterial3D = item_root.get_meta("bulb_mat", null) as StandardMaterial3D if item_root.has_meta("bulb_mat") else null

	# Keep emission_enabled=true and modulate energy/color to prevent Forward Mobile
	# Vulkan pipeline variant thrashing during rapid haunt flicker at low battery.
	if not is_active:
		if lens_mat:
			if item_mode == "uv":
				lens_mat.albedo_color = Color(0.12, 0.04, 0.22, 0.68)
			else:
				lens_mat.albedo_color = Color(0.16, 0.18, 0.20, 0.42)
			lens_mat.emission_enabled = true
			lens_mat.emission = Color.BLACK
			lens_mat.emission_energy_multiplier = 0.0
		if bulb_mat:
			if item_mode == "uv":
				bulb_mat.albedo_color = Color(0.28, 0.14, 0.42)
			else:
				bulb_mat.albedo_color = Color(0.60, 0.58, 0.52)
			bulb_mat.emission_enabled = true
			bulb_mat.emission = Color.BLACK
			bulb_mat.emission_energy_multiplier = 0.0
	else:
		match item_mode:
			"uv":
				if lens_mat:
					lens_mat.albedo_color = Color(0.46, 0.16, 0.85, 0.62)
					lens_mat.emission_enabled = true
					lens_mat.emission = Color(0.65, 0.22, 1.0) * 1.1
					lens_mat.emission_energy_multiplier = 1.0
				if bulb_mat:
					bulb_mat.albedo_color = Color(0.88, 0.62, 1.0)
					bulb_mat.emission_enabled = true
					bulb_mat.emission = Color(0.75, 0.28, 1.0) * 2.8
					bulb_mat.emission_energy_multiplier = 1.0
			"crank":
				if lens_mat:
					lens_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.36)
					lens_mat.emission_enabled = true
					lens_mat.emission = Color(0.95, 0.98, 1.0) * 0.65
					lens_mat.emission_energy_multiplier = 1.0
				if bulb_mat:
					bulb_mat.albedo_color = Color(1.0, 1.0, 1.0)
					bulb_mat.emission_enabled = true
					bulb_mat.emission = Color(0.95, 0.98, 1.0) * 2.6
					bulb_mat.emission_energy_multiplier = 1.0
			"battery":
				if lens_mat:
					lens_mat.albedo_color = Color(1.0, 0.96, 0.86, 0.38)
					lens_mat.emission_enabled = true
					lens_mat.emission = Color(1.0, 0.95, 0.82) * 0.75
					lens_mat.emission_energy_multiplier = 1.0
				if bulb_mat:
					bulb_mat.albedo_color = Color(1.0, 0.97, 0.85)
					bulb_mat.emission_enabled = true
					bulb_mat.emission = Color(1.0, 0.92, 0.70) * 3.0
					bulb_mat.emission_energy_multiplier = 1.0
			_:
				if lens_mat:
					lens_mat.albedo_color = Color(1.0, 0.97, 0.88, 0.36)
					lens_mat.emission_enabled = true
					lens_mat.emission = Color(1.0, 0.95, 0.82) * 0.70
					lens_mat.emission_energy_multiplier = 1.0
				if bulb_mat:
					bulb_mat.albedo_color = Color(1.0, 0.96, 0.84)
					bulb_mat.emission_enabled = true
					bulb_mat.emission = Color(1.0, 0.94, 0.76) * 2.6
					bulb_mat.emission_energy_multiplier = 1.0


static func build_fp_arm(skin_col: Color, sleeve_col: Color, is_left: bool = false, options: Dictionary = {}) -> Node3D:
	## Smooth anatomical low-poly 1st-person arm & gripping hand with optional
	## character-aware sleeve length, cuff trim, watch, or bracelet.
	var arm_root := Node3D.new()
	arm_root.name = "LeftArm" if is_left else "RightArm"
	var sx: float = -1.0 if is_left else 1.0

	var long_sleeve: bool = bool(options.get("long_sleeve", true))
	var arm_slim: float = clampf(float(options.get("arm_slim", 1.0)), 0.72, 1.15)
	var r_sc: float = 0.78 * arm_slim
	var grip_style: String = str(options.get("grip_style", "tube"))
	arm_root.set_meta("grip_style", grip_style)
	var watch_style: String = str(options.get("watch_style", ""))
	var has_bracelet: bool = bool(options.get("bracelet", false))
	var has_lace_cuff: bool = bool(options.get("lace_cuff", false))
	var cuff_band_col: Color = options.get("cuff_band_col", Color(0.0, 0.0, 0.0, 0.0)) as Color

	var mat_skin := _make_mat(skin_col, 0.78, 0.04)
	var mat_skin_shade := _make_mat(skin_col.darkened(0.08), 0.80, 0.04)
	var mat_sleeve := _make_mat(sleeve_col, 0.86, 0.04)
	var mat_cuff := _make_mat(Color(0.92, 0.90, 0.88) if has_lace_cuff else sleeve_col.darkened(0.10), 0.84, 0.05)

	# Tapered forearm & sleeve pivot centered inside wrist_ball for seamless joint bending
	var forearm_rot := Vector3(26.0, sx * 12.0, sx * 10.0)
	var arm_pivot := Node3D.new()
	arm_pivot.name = "ForearmPivot"
	arm_pivot.position = Vector3(0.0, -0.002, -0.010)
	arm_pivot.rotation_degrees = forearm_rot
	arm_pivot.set_meta("default_rot", forearm_rot)
	arm_root.add_child(arm_pivot)

	if long_sleeve:
		# Full tapered cloth sleeve from wrist cuff (z = 0.040) to elbow (z = 0.46)
		var sleeve_prof: Array = [
			Vector2(0.001, 0.465),
			Vector2(0.044 * r_sc, 0.460),
			Vector2(0.042 * r_sc, 0.320),
			Vector2(0.038 * r_sc, 0.185),
			Vector2(0.033 * r_sc, 0.080),
			Vector2(0.0325 * r_sc, 0.044),
			Vector2(0.028 * r_sc, 0.040),
		]
		arm_pivot.add_child(_create_lathe_mesh(sleeve_prof, mat_sleeve, 18, true, false))

		# Stitched cuff rim / lace trim
		var cuff_prof: Array = [
			Vector2(0.031 * r_sc, 0.072 if has_lace_cuff else 0.060),
			Vector2(0.0365 * r_sc, 0.068 if has_lace_cuff else 0.058),
			Vector2(0.0362 * r_sc, 0.042),
			Vector2(0.0295 * r_sc, 0.040),
		]
		arm_pivot.add_child(_create_lathe_mesh(cuff_prof, mat_cuff, 18, true, false))

		if cuff_band_col.a > 0.1:
			var band_mat := _make_mat(cuff_band_col, 0.34, 0.45)
			var band := _create_cylinder(0.0355 * r_sc, 0.0360 * r_sc, 0.028, band_mat)
			band.rotation_degrees.x = 90.0
			band.position = Vector3(0.0, 0.0, 0.092)
			arm_pivot.add_child(band)

		# Smooth bare skin wrist bridge closing cleanly inside wrist_ball
		var wrist_skin := _create_lathe_mesh([
			Vector2(0.029 * r_sc, 0.048),
			Vector2(0.028 * r_sc, 0.020),
			Vector2(0.026 * r_sc, 0.0),
			Vector2(0.001, -0.005),
		], mat_skin, 16, true, false)
		arm_pivot.add_child(wrist_skin)
	else:
		# Smooth bare tapered forearm emerging from a short-sleeve hem, closed inside wrist_ball
		var bare_prof: Array = [
			Vector2(0.001, 0.385),
			Vector2(0.039 * r_sc, 0.380),
			Vector2(0.037 * r_sc, 0.240),
			Vector2(0.032 * r_sc, 0.130),
			Vector2(0.028 * r_sc, 0.035),
			Vector2(0.026 * r_sc, 0.0),
			Vector2(0.001, -0.005),
		]
		arm_pivot.add_child(_create_lathe_mesh(bare_prof, mat_skin, 18, true, false))

		var short_sleeve := _create_lathe_mesh([
			Vector2(0.001, 0.485),
			Vector2(0.050 * r_sc, 0.480),
			Vector2(0.048 * r_sc, 0.340),
			Vector2(0.0445 * r_sc, 0.295),
			Vector2(0.0385 * r_sc, 0.292),
		], mat_sleeve, 18, true, false)
		arm_pivot.add_child(short_sleeve)

	# Character-specific wrist watch (left arm) or gold bracelet (right arm)
	if is_left and watch_style == "gshock":
		var strap_mat := _make_mat(Color(0.10, 0.10, 0.12), 0.55, 0.25)
		var dial_mat := _make_mat(Color(0.62, 0.66, 0.70), 0.25, 0.85)
		var strap := _create_cylinder(0.0315 * r_sc, 0.0315 * r_sc, 0.018, strap_mat)
		strap.rotation_degrees.x = 90.0
		strap.position = Vector3(0.0, 0.0, 0.042)
		arm_pivot.add_child(strap)
		var bezel := _create_cylinder(0.0125 * r_sc, 0.0135 * r_sc, 0.007, strap_mat)
		bezel.position = Vector3(0.0, 0.0315 * r_sc, 0.042)
		arm_pivot.add_child(bezel)
		var dial := _create_cylinder(0.0095 * r_sc, 0.0095 * r_sc, 0.008, dial_mat)
		dial.position = Vector3(0.0, 0.0323 * r_sc, 0.042)
		arm_pivot.add_child(dial)
	elif (not is_left) and has_bracelet:
		var gold_mat := _make_mat(Color(0.88, 0.72, 0.28), 0.24, 0.88)
		var bangle := _create_cylinder(0.0315 * r_sc, 0.0315 * r_sc, 0.008, gold_mat)
		bangle.rotation_degrees.x = 90.0
		bangle.position = Vector3(0.0, 0.0, 0.026)
		arm_pivot.add_child(bangle)

	# Contoured elliptical palm & rounded wrist heel
	var wrist_ball := _create_sphere(0.026 * r_sc, mat_skin, 12, 8)
	wrist_ball.scale = Vector3(1.06, 0.94, 0.98)
	wrist_ball.position = Vector3(0.0, -0.002, -0.010)
	arm_root.add_child(wrist_ball)

	if grip_style == "fist":
		# Forward-facing punching fist enclosing a horizontal bar along X
		var palm := _create_sphere(0.032 * r_sc, mat_skin, 14, 10)
		palm.scale = Vector3(1.18, 0.58, 1.15)
		palm.position = Vector3(0.0, 0.004, -0.036)
		arm_root.add_child(palm)

		var f_x_offsets := [-0.021, -0.007, 0.007, 0.020]
		var f_radii := [0.0080 * r_sc, 0.0082 * r_sc, 0.0078 * r_sc, 0.0070 * r_sc]
		for fi in range(4):
			var fx: float = sx * f_x_offsets[fi] * arm_slim
			var fr: float = f_radii[fi]
			var arch: float = absf(float(fi) - 1.2)
			var ky: float = 0.009 - arch * 0.0015
			var kz: float = -0.056 + arch * 0.003

			var knuckle := _create_sphere(fr * 1.12, mat_skin, 10, 6)
			knuckle.position = Vector3(fx, ky, kz)
			arm_root.add_child(knuckle)

			var finger_pts: Array[Vector3] = [
				Vector3(fx, ky, kz),
				Vector3(fx, ky - 0.002, kz - 0.016),
				Vector3(fx, ky - 0.020, kz - 0.017),
				Vector3(fx, ky - 0.027, kz - 0.002),
			]
			var finger_mesh := _create_tube_path(finger_pts, fr, mat_skin_shade if fi % 2 == 1 else mat_skin, 8)
			arm_root.add_child(finger_mesh)

		# Thumb wrapping along inner side and curling across front fingers
		var thumb_pts: Array[Vector3] = [
			Vector3(sx * -0.024 * arm_slim, 0.000, -0.028),
			Vector3(sx * -0.031 * arm_slim, -0.006, -0.046),
			Vector3(sx * -0.020 * arm_slim, -0.014, -0.062),
		]
		arm_root.add_child(_create_tube_path(thumb_pts, 0.0088 * r_sc, mat_skin, 8))
	else:
		var palm := _create_sphere(0.034 * r_sc, mat_skin, 14, 10)
		palm.scale = Vector3(0.82, 0.84, 1.08)
		palm.position = Vector3(sx * 0.003, -0.002, -0.039)
		arm_root.add_child(palm)

		# 4 smoothly tapered curved gripping fingers wrapping inward around the handle
		var f_z_offsets := [-0.024, -0.035, -0.046, -0.056]
		var f_radii := [0.0080 * r_sc, 0.0082 * r_sc, 0.0078 * r_sc, 0.0070 * r_sc]
		var f_lengths := [0.044, 0.048, 0.046, 0.039]
		for fi in range(4):
			var fz: float = f_z_offsets[fi]
			var fr: float = f_radii[fi]
			var fl: float = f_lengths[fi]

			var knuckle := _create_sphere(fr * 1.10, mat_skin, 10, 6)
			knuckle.position = Vector3(sx * -0.012, 0.013 - float(fi) * 0.0017, fz)
			arm_root.add_child(knuckle)

			var finger_pts: Array[Vector3] = [
				Vector3(sx * -0.012, 0.013 - float(fi) * 0.0017, fz),
				Vector3(sx * -0.022, -0.003 - float(fi) * 0.0017, fz),
				Vector3(sx * -0.017, -0.022 - float(fi) * 0.0009, fz),
				Vector3(sx * -0.003, -0.025 - float(fi) * 0.0009, fz),
			]
			var finger_mesh := _create_tube_path(finger_pts, fr * (fl / 0.046), mat_skin_shade if fi % 2 == 1 else mat_skin, 8)
			arm_root.add_child(finger_mesh)

		# Sculpted opposable thumb angled along the upper inner grip
		var thumb_pts: Array[Vector3] = [
			Vector3(sx * 0.014, 0.003, -0.020),
			Vector3(sx * 0.021, 0.016, -0.035),
			Vector3(sx * 0.018, 0.022, -0.052),
		]
		arm_root.add_child(_create_tube_path(thumb_pts, 0.0088 * r_sc, mat_skin, 8))

	return arm_root


static func build_sanity_pills() -> Node3D:
	var root := Node3D.new()
	root.name = "SanityPillsModel"

	var mat_amber := _make_mat(Color(0.76, 0.34, 0.08), 0.25, 0.05)
	var mat_cap := _make_mat(Color(0.92, 0.90, 0.86), 0.45, 0.0)
	var mat_label := _make_mat(Color(0.95, 0.94, 0.90), 0.65, 0.0)
	var mat_cross := _make_mat(Color(0.86, 0.14, 0.14), 0.40, 0.0)

	# Amber bottle body
	var body := _create_cylinder(0.032, 0.032, 0.088, mat_amber)
	body.position = Vector3(0.0, 0.044, 0.0)
	root.add_child(body)

	# White prescription label wrap
	var label := _create_cylinder(0.0332, 0.0332, 0.052, mat_label)
	label.position = Vector3(0.0, 0.044, 0.0)
	root.add_child(label)

	# Red medical cross on front of label
	var cross_v := _create_box(Vector3(0.009, 0.024, 0.004), mat_cross)
	cross_v.position = Vector3(0.0, 0.045, 0.033)
	root.add_child(cross_v)

	var cross_h := _create_box(Vector3(0.022, 0.009, 0.004), mat_cross)
	cross_h.position = Vector3(0.0, 0.045, 0.033)
	root.add_child(cross_h)

	# Bottle neck + white ribbed cap
	var neck := _create_cylinder(0.025, 0.028, 0.014, mat_amber)
	neck.position = Vector3(0.0, 0.095, 0.0)
	root.add_child(neck)

	var cap := _create_cylinder(0.030, 0.030, 0.022, mat_cap)
	cap.position = Vector3(0.0, 0.112, 0.0)
	root.add_child(cap)

	return root


static func build_key(tag_color: Color, metal_color: Color = Color(0.76, 0.60, 0.28)) -> Node3D:
	var root := Node3D.new()
	root.name = "KeyModel"

	var mat_metal := _make_mat(metal_color, 0.30, 0.85)
	var mat_tag := _make_mat(tag_color, 0.55, 0.08)
	var mat_ring := _make_mat(Color(0.78, 0.80, 0.84), 0.25, 0.90)

	# Key bow (handle) + key ring
	var bow := _create_cylinder(0.022, 0.022, 0.008, mat_metal)
	bow.position = Vector3(0.0, 0.004, 0.035)
	root.add_child(bow)

	var ring := _create_cylinder(0.014, 0.014, 0.005, mat_ring)
	ring.position = Vector3(0.0, 0.004, 0.058)
	root.add_child(ring)

	# Colored identification fob tag
	var tag := _create_box(Vector3(0.030, 0.007, 0.042), mat_tag)
	tag.position = Vector3(0.012, 0.004, 0.082)
	tag.rotation_degrees.y = 14.0
	root.add_child(tag)

	# Key blade shaft & 2 teeth notches
	var blade := _create_box(Vector3(0.010, 0.006, 0.072), mat_metal)
	blade.position = Vector3(0.0, 0.004, -0.020)
	root.add_child(blade)

	var tooth1 := _create_box(Vector3(0.012, 0.006, 0.009), mat_metal)
	tooth1.position = Vector3(0.009, 0.004, -0.034)
	root.add_child(tooth1)

	var tooth2 := _create_box(Vector3(0.014, 0.006, 0.010), mat_metal)
	tooth2.position = Vector3(0.010, 0.004, -0.050)
	root.add_child(tooth2)

	return root


static func build_bolt_cutter() -> Node3D:
	var root := Node3D.new()
	root.name = "BoltCutterModel"

	var mat_grip := _make_mat(Color(0.76, 0.14, 0.14), 0.72, 0.05)
	var mat_steel := _make_mat(Color(0.24, 0.26, 0.29), 0.35, 0.80)
	var mat_jaw := _make_mat(Color(0.68, 0.71, 0.75), 0.25, 0.88)

	# Twin arms & rubber handles
	for sx in [-1.0, 1.0]:
		var arm := _create_box(Vector3(0.016, 0.014, 0.14), mat_steel)
		arm.position = Vector3(sx * 0.020, 0.010, 0.02)
		arm.rotation_degrees.y = -sx * 7.0
		root.add_child(arm)

		var grip := _create_cylinder(0.012, 0.012, 0.12, mat_grip)
		grip.rotation_degrees.x = 90.0
		grip.rotation_degrees.z = sx * 7.0
		grip.position = Vector3(sx * 0.029, 0.010, 0.105)
		root.add_child(grip)

	# Center pivot head & angled shear jaws
	var head := _create_box(Vector3(0.044, 0.018, 0.046), mat_steel)
	head.position = Vector3(0.0, 0.010, -0.062)
	root.add_child(head)

	for sx in [-1.0, 1.0]:
		var jaw := _create_box(Vector3(0.016, 0.014, 0.058), mat_jaw)
		jaw.position = Vector3(sx * 0.010, 0.010, -0.105)
		jaw.rotation_degrees.y = sx * 14.0
		root.add_child(jaw)

	return root


static func build_crowbar() -> Node3D:
	var root := Node3D.new()
	root.name = "CrowbarModel"

	var mat_bar := _make_mat(Color(0.58, 0.16, 0.14), 0.45, 0.55)
	var mat_tip := _make_mat(Color(0.66, 0.68, 0.72), 0.28, 0.85)

	# Main steel shaft
	var shaft := _create_cylinder(0.011, 0.011, 0.34, mat_bar)
	shaft.rotation_degrees.x = 90.0
	shaft.position = Vector3(0.0, 0.012, 0.01)
	root.add_child(shaft)

	# Curved gooseneck claw at front (-Z)
	var neck := _create_box(Vector3(0.022, 0.016, 0.055), mat_bar)
	neck.position = Vector3(0.0, 0.026, -0.17)
	neck.rotation_degrees.x = -38.0
	root.add_child(neck)

	var claw := _create_box(Vector3(0.026, 0.010, 0.042), mat_tip)
	claw.position = Vector3(0.0, 0.044, -0.195)
	claw.rotation_degrees.x = -72.0
	root.add_child(claw)

	# Flattened chisel pry tail at rear (+Z)
	var chisel := _create_box(Vector3(0.026, 0.008, 0.050), mat_tip)
	chisel.position = Vector3(0.0, 0.015, 0.195)
	chisel.rotation_degrees.x = 12.0
	root.add_child(chisel)

	return root


static func build_fuse() -> Node3D:
	var root := Node3D.new()
	root.name = "FuseModel"

	var mat_ceramic := _make_mat(Color(0.92, 0.91, 0.88), 0.45, 0.05)
	var mat_brass := _make_mat(Color(0.80, 0.62, 0.24), 0.25, 0.88)
	var mat_band := _make_mat(Color(0.20, 0.56, 0.82), 0.40, 0.20)

	var body := _create_cylinder(0.018, 0.018, 0.075, mat_ceramic)
	body.rotation_degrees.x = 90.0
	body.position = Vector3(0.0, 0.018, 0.0)
	root.add_child(body)

	var band := _create_cylinder(0.0186, 0.0186, 0.014, mat_band)
	band.rotation_degrees.x = 90.0
	band.position = Vector3(0.0, 0.018, 0.0)
	root.add_child(band)

	for sz in [-1.0, 1.0]:
		var cap := _create_cylinder(0.020, 0.020, 0.022, mat_brass)
		cap.rotation_degrees.x = 90.0
		cap.position = Vector3(0.0, 0.018, sz * 0.046)
		root.add_child(cap)

	return root


	return root


static func build_car_battery() -> Node3D:
	var root := Node3D.new()
	root.name = "CarBatteryModel"

	var mat_case := _make_mat(Color(0.10, 0.11, 0.12), 0.78, 0.08)
	var mat_lid := _make_mat(Color(0.16, 0.17, 0.19), 0.65, 0.12)
	var mat_pos := _make_mat(Color(0.78, 0.15, 0.15), 0.55, 0.10)
	var mat_neg := _make_mat(Color(0.14, 0.28, 0.65), 0.55, 0.10)
	var mat_lead := _make_mat(Color(0.66, 0.68, 0.72), 0.32, 0.85)
	var mat_label := _make_mat(Color(0.84, 0.85, 0.86), 0.60, 0.05)

	var body := _create_box(Vector3(0.21, 0.13, 0.14), mat_case)
	body.position = Vector3(0.0, 0.065, 0.0)
	root.add_child(body)

	var lid := _create_box(Vector3(0.218, 0.022, 0.148), mat_lid)
	lid.position = Vector3(0.0, 0.138, 0.0)
	root.add_child(lid)

	var lbl := _create_box(Vector3(0.14, 0.065, 0.004), mat_label)
	lbl.position = Vector3(0.0, 0.072, 0.071)
	root.add_child(lbl)

	var handle := _create_box(Vector3(0.11, 0.014, 0.016), mat_lid)
	handle.position = Vector3(0.0, 0.168, 0.0)
	root.add_child(handle)

	var post_pos := _create_cylinder(0.012, 0.014, 0.022, mat_lead)
	post_pos.position = Vector3(-0.07, 0.158, -0.04)
	root.add_child(post_pos)
	var cap_pos := _create_box(Vector3(0.030, 0.008, 0.030), mat_pos)
	cap_pos.position = Vector3(-0.07, 0.150, -0.04)
	root.add_child(cap_pos)

	var post_neg := _create_cylinder(0.012, 0.014, 0.022, mat_lead)
	post_neg.position = Vector3(0.07, 0.158, -0.04)
	root.add_child(post_neg)
	var cap_neg := _create_box(Vector3(0.030, 0.008, 0.030), mat_neg)
	cap_neg.position = Vector3(0.07, 0.150, -0.04)
	root.add_child(cap_neg)

	return root


static func build_spark_plug() -> Node3D:
	var root := Node3D.new()
	root.name = "SparkPlugModel"

	var mat_ceramic := _make_mat(Color(0.92, 0.92, 0.90), 0.38, 0.05)
	var mat_steel := _make_mat(Color(0.68, 0.70, 0.74), 0.28, 0.88)
	var mat_dark := _make_mat(Color(0.28, 0.30, 0.33), 0.48, 0.78)

	var thread := _create_cylinder(0.012, 0.012, 0.032, mat_dark)
	thread.position = Vector3(0.0, 0.018, 0.0)
	root.add_child(thread)

	var hex_nut := _create_cylinder(0.019, 0.019, 0.022, mat_steel)
	hex_nut.position = Vector3(0.0, 0.044, 0.0)
	root.add_child(hex_nut)

	var ceramic := _create_cylinder(0.013, 0.014, 0.056, mat_ceramic)
	ceramic.position = Vector3(0.0, 0.083, 0.0)
	root.add_child(ceramic)

	var rib1 := _create_cylinder(0.0145, 0.0145, 0.007, mat_ceramic)
	rib1.position = Vector3(0.0, 0.095, 0.0)
	root.add_child(rib1)

	var stud := _create_cylinder(0.006, 0.006, 0.016, mat_steel)
	stud.position = Vector3(0.0, 0.118, 0.0)
	root.add_child(stud)

	var electrode := _create_box(Vector3(0.005, 0.008, 0.014), mat_steel)
	electrode.position = Vector3(0.0, 0.002, 0.004)
	root.add_child(electrode)

	return root


static func build_petrol_can() -> Node3D:
	var root := Node3D.new()
	root.name = "PetrolCanModel"

	var mat_red := _make_mat(Color(0.76, 0.12, 0.12), 0.52, 0.12)
	var mat_dark_red := _make_mat(Color(0.48, 0.08, 0.08), 0.58, 0.12)
	var mat_spout := _make_mat(Color(0.88, 0.72, 0.16), 0.45, 0.08)

	var tank := _create_box(Vector3(0.18, 0.21, 0.10), mat_red)
	tank.position = Vector3(0.0, 0.105, 0.0)
	root.add_child(tank)

	for sgn: float in [-1.0, 1.0]:
		var brace := _create_box(Vector3(0.12, 0.018, 0.008), mat_dark_red)
		brace.position = Vector3(0.0, 0.10, sgn * 0.051)
		brace.rotation_degrees.z = sgn * 32.0
		root.add_child(brace)

	var handle := _create_box(Vector3(0.10, 0.020, 0.028), mat_red)
	handle.position = Vector3(0.03, 0.228, 0.0)
	root.add_child(handle)

	var cap_neck := _create_cylinder(0.018, 0.020, 0.024, mat_spout)
	cap_neck.position = Vector3(-0.055, 0.218, 0.0)
	root.add_child(cap_neck)

	var spout := _create_cylinder(0.009, 0.015, 0.075, mat_spout)
	spout.position = Vector3(-0.075, 0.245, -0.018)
	spout.rotation_degrees = Vector3(-28.0, 0.0, 22.0)
	root.add_child(spout)

	return root


static func build_air_gun() -> Node3D:
	var root := Node3D.new()
	root.name = "AirGunModel"

	var mat_grip := _make_mat(Color(0.12, 0.12, 0.14), 0.85, 0.05)
	var mat_red := _make_mat(Color(0.72, 0.16, 0.16), 0.45, 0.35)
	var mat_steel := _make_mat(Color(0.70, 0.72, 0.76), 0.26, 0.88)
	var mat_brass := _make_mat(Color(0.78, 0.62, 0.24), 0.30, 0.86)
	var mat_dial := _make_mat(Color(0.90, 0.90, 0.88), 0.40, 0.05)

	var grip := _create_box(Vector3(0.032, 0.11, 0.042), mat_grip)
	grip.position = Vector3(0.0, -0.025, 0.02)
	grip.rotation_degrees.x = 14.0
	root.add_child(grip)

	var fitting := _create_cylinder(0.010, 0.012, 0.024, mat_brass)
	fitting.position = Vector3(0.0, -0.086, 0.032)
	root.add_child(fitting)

	var housing := _create_box(Vector3(0.042, 0.052, 0.12), mat_red)
	housing.position = Vector3(0.0, 0.038, -0.005)
	root.add_child(housing)

	var barrel := _create_cylinder(0.015, 0.017, 0.085, mat_steel)
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0.0, 0.042, -0.10)
	root.add_child(barrel)

	var tip := _create_cylinder(0.009, 0.012, 0.030, mat_brass)
	tip.rotation_degrees.x = 90.0
	tip.position = Vector3(0.0, 0.042, -0.152)
	root.add_child(tip)

	var gauge_rim := _create_cylinder(0.020, 0.020, 0.014, mat_grip)
	gauge_rim.position = Vector3(0.0, 0.072, 0.01)
	root.add_child(gauge_rim)
	var gauge_face := _create_cylinder(0.016, 0.016, 0.015, mat_dial)
	gauge_face.position = Vector3(0.0, 0.073, 0.01)
	root.add_child(gauge_face)

	return root


static func build_car_key() -> Node3D:
	var root := Node3D.new()
	root.name = "CarKeyModel"

	var mat_fob := _make_mat(Color(0.11, 0.12, 0.14), 0.55, 0.15)
	var mat_btn := _make_mat(Color(0.76, 0.16, 0.16), 0.45, 0.10)
	var mat_steel := _make_mat(Color(0.78, 0.80, 0.84), 0.25, 0.90)

	var fob := _create_box(Vector3(0.034, 0.011, 0.052), mat_fob)
	fob.position = Vector3(0.0, 0.006, 0.032)
	root.add_child(fob)

	var logo := _create_box(Vector3(0.014, 0.003, 0.014), mat_btn)
	logo.position = Vector3(0.0, 0.012, 0.028)
	root.add_child(logo)

	var ring := _create_cylinder(0.013, 0.013, 0.004, mat_steel)
	ring.position = Vector3(0.0, 0.006, 0.068)
	root.add_child(ring)

	var blade := _create_box(Vector3(0.009, 0.004, 0.062), mat_steel)
	blade.position = Vector3(0.0, 0.006, -0.025)
	root.add_child(blade)

	return root


static func build_well_crank() -> Node3D:
	var root := Node3D.new()
	root.name = "WellCrankItem"

	var mat_iron := _make_mat(Color(0.22, 0.24, 0.26), 0.45, 0.78)
	var mat_wood := _make_mat(Color(0.36, 0.23, 0.13), 0.84, 0.05)

	# Cylindrical iron socket hub that slips onto the well winch axle
	var hub := _create_cylinder(0.032, 0.032, 0.06, mat_iron)
	hub.rotation_degrees.z = 90.0
	hub.position = Vector3(-0.08, 0.02, 0.0)
	root.add_child(hub)

	# Forged iron crank arm extending radially from hub
	var arm := _create_box(Vector3(0.24, 0.032, 0.028), mat_iron)
	arm.position = Vector3(0.03, 0.02, 0.0)
	root.add_child(arm)

	# Turned rustic wooden grip handle mounted perpendicularly at outer end
	var grip := _create_cylinder(0.022, 0.022, 0.14, mat_wood)
	grip.rotation_degrees.x = 90.0
	grip.position = Vector3(0.14, 0.02, 0.07)
	root.add_child(grip)

	# Iron end-cap washers on grip
	for cap_z in [0.005, 0.135]:
		var cap := _create_cylinder(0.026, 0.026, 0.012, mat_iron)
		cap.rotation_degrees.x = 90.0
		cap.position = Vector3(0.14, 0.02, cap_z)
		root.add_child(cap)

	return root


static func build_battery_pack() -> Node3D:
	## Matte black & amber twin-AA spare battery pack (zero emission, zero light).
	var root := Node3D.new()
	root.name = "SpareBatteryPack"

	var mat_black := _make_mat(Color(0.10, 0.10, 0.12), 0.55, 0.15)
	var mat_amber := _make_mat(Color(0.84, 0.62, 0.14), 0.45, 0.10)
	var mat_metal := _make_mat(Color(0.76, 0.78, 0.82), 0.25, 0.90)

	for sx in [-0.032, 0.032]:
		var body_lower := _create_cylinder(0.026, 0.026, 0.088, mat_black)
		body_lower.rotation_degrees.z = 90.0
		body_lower.position = Vector3(sx * 0.0, 0.028, sx)
		root.add_child(body_lower)

		var band := _create_cylinder(0.0268, 0.0268, 0.034, mat_amber)
		band.rotation_degrees.z = 90.0
		band.position = Vector3(0.022, 0.028, sx)
		root.add_child(band)

		var cap_pos := _create_cylinder(0.011, 0.011, 0.010, mat_metal)
		cap_pos.rotation_degrees.z = 90.0
		cap_pos.position = Vector3(0.048, 0.028, sx)
		root.add_child(cap_pos)

		var cap_neg := _create_cylinder(0.022, 0.022, 0.006, mat_metal)
		cap_neg.rotation_degrees.z = 90.0
		cap_neg.position = Vector3(-0.046, 0.028, sx)
		root.add_child(cap_neg)

	var strap := _create_box(Vector3(0.026, 0.056, 0.122), _make_mat(Color(0.18, 0.18, 0.20), 0.72, 0.0))
	strap.position = Vector3(-0.006, 0.028, 0.0)
	root.add_child(strap)

	return root


# --- Internal Mesh Helpers ---
static func _make_mat(col: Color, roughness: float = 0.8, metallic: float = 0.0, emission_col: Color = Color.BLACK) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = metallic
	if emission_col != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission_col
	return mat


static func _create_box(box_size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = box_size
	mi.mesh = box
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _make_glass_mat(col: Color, roughness: float = 0.08) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = roughness
	mat.metallic = 0.08
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _create_sphere(radius: float, mat: Material, segs: int = 14, rings: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = segs
	sm.rings = rings
	mi.mesh = sm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _create_cylinder(r_top: float, r_bot: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bot
	cyl.height = h
	cyl.radial_segments = 20
	mi.mesh = cyl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _create_lathe_mesh(profile: Array, mat: Material, radial_segments: int = 24, axis_z: bool = false, double_sided: bool = false) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: int = profile.size()
	for r_i in range(rings - 1):
		var p0: Vector2 = profile[r_i]
		var p1: Vector2 = profile[r_i + 1]
		for s in range(radial_segments):
			var a0: float = TAU * float(s) / float(radial_segments)
			var a1: float = TAU * float(s + 1) / float(radial_segments)
			var c0 := cos(a0)
			var s0 := sin(a0)
			var c1 := cos(a1)
			var s1 := sin(a1)
			var v00: Vector3
			var v10: Vector3
			var v01: Vector3
			var v11: Vector3
			if axis_z:
				v00 = Vector3(p0.x * c0, p0.x * s0, p0.y)
				v10 = Vector3(p0.x * c1, p0.x * s1, p0.y)
				v01 = Vector3(p1.x * c0, p1.x * s0, p1.y)
				v11 = Vector3(p1.x * c1, p1.x * s1, p1.y)
				st.add_vertex(v00)
				st.add_vertex(v10)
				st.add_vertex(v11)
				st.add_vertex(v00)
				st.add_vertex(v11)
				st.add_vertex(v01)
			else:
				v00 = Vector3(p0.x * c0, p0.y, p0.x * s0)
				v10 = Vector3(p0.x * c1, p0.y, p0.x * s1)
				v01 = Vector3(p1.x * c0, p1.y, p1.x * s0)
				v11 = Vector3(p1.x * c1, p1.y, p1.x * s1)
				st.add_vertex(v00)
				st.add_vertex(v01)
				st.add_vertex(v11)
				st.add_vertex(v00)
				st.add_vertex(v11)
				st.add_vertex(v10)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if double_sided and mat is StandardMaterial3D:
		(mat as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _create_tube_path(points: Array[Vector3], radius: float, mat: Material, radial_segs: int = 10) -> MeshInstance3D:
	var n_pts: int = points.size()
	if n_pts < 2:
		return MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_verts: Array = []
	var prev_n: Vector3 = Vector3.ZERO
	for i in range(n_pts):
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == n_pts - 1:
			tangent = (points[n_pts - 1] - points[n_pts - 2]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP

		var normal: Vector3
		if i == 0:
			var ref := Vector3.FORWARD if absf(tangent.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
			normal = tangent.cross(ref).normalized()
		else:
			normal = (prev_n - tangent * prev_n.dot(tangent))
			if normal.length_squared() < 0.0001:
				var ref2 := Vector3.FORWARD if absf(tangent.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
				normal = tangent.cross(ref2).normalized()
			else:
				normal = normal.normalized()
		prev_n = normal
		var binormal := tangent.cross(normal).normalized()

		var ring: Array[Vector3] = []
		for s in range(radial_segs):
			var a := TAU * float(s) / float(radial_segs)
			ring.append(points[i] + (normal * cos(a) + binormal * sin(a)) * radius)
		ring_verts.append(ring)

	for i in range(n_pts - 1):
		var r0: Array[Vector3] = ring_verts[i]
		var r1: Array[Vector3] = ring_verts[i + 1]
		for s in range(radial_segs):
			var sn := (s + 1) % radial_segs
			st.add_vertex(r0[s])
			st.add_vertex(r1[s])
			st.add_vertex(r1[sn])
			st.add_vertex(r0[s])
			st.add_vertex(r1[sn])
			st.add_vertex(r0[sn])

	# End caps
	var c_start: Vector3 = points[0]
	var r_start: Array[Vector3] = ring_verts[0]
	var c_end: Vector3 = points[n_pts - 1]
	var r_end: Array[Vector3] = ring_verts[n_pts - 1]
	for s in range(radial_segs):
		var sn := (s + 1) % radial_segs
		st.add_vertex(c_start)
		st.add_vertex(r_start[sn])
		st.add_vertex(r_start[s])
		st.add_vertex(c_end)
		st.add_vertex(r_end[s])
		st.add_vertex(r_end[sn])

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func build_easter_egg_keyring() -> Node3D:
	## Single-mesh brass split-ring carrying 3 distinct colored keys (Barn, Secret Cellar, Supply Case).
	var root := Node3D.new()
	root.name = "EstateKeyring"

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var append_b := func(sz: Vector3, ctr: Vector3, col: Color) -> void:
		var hx := sz.x * 0.5
		var hy := sz.y * 0.5
		var hz := sz.z * 0.5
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
			st.add_vertex(ctr + f[0])
			st.add_vertex(ctr + f[1])
			st.add_vertex(ctr + f[2])
			st.add_vertex(ctr + f[0])
			st.add_vertex(ctr + f[2])
			st.add_vertex(ctr + f[3])

	# Octagonal brass split-ring
	var c_ring := Color(0.84, 0.68, 0.28)
	for i in range(8):
		var a0 := float(i) / 8.0 * TAU
		var px := cos(a0) * 0.030
		var py := sin(a0) * 0.030
		append_b.call(Vector3(0.016, 0.010, 0.010), Vector3(px, py, 0.0), c_ring)

	# 3 compact hanging keys (bow + shaft + teeth)
	var key_specs := [
		{"col": Color(0.56, 0.36, 0.18), "x": -0.026, "y": -0.056}, # Barn key
		{"col": Color(0.24, 0.26, 0.30), "x": 0.0,    "y": -0.068}, # Secret cellar key
		{"col": Color(0.86, 0.72, 0.30), "x": 0.026,  "y": -0.054}, # Supply case key
	]
	for ks in key_specs:
		var kc: Color = ks["col"]
		var kx: float = float(ks["x"])
		var ky: float = float(ks["y"])
		append_b.call(Vector3(0.024, 0.022, 0.008), Vector3(kx, ky + 0.020, 0.0), kc)
		append_b.call(Vector3(0.009, 0.062, 0.007), Vector3(kx, ky - 0.018, 0.0), kc)
		append_b.call(Vector3(0.018, 0.008, 0.007), Vector3(kx + 0.009, ky - 0.036, 0.0), kc)
		append_b.call(Vector3(0.014, 0.008, 0.007), Vector3(kx + 0.007, ky - 0.022, 0.0), kc)

	var mi := MeshInstance3D.new()
	mi.name = "KeyringMesh"
	mi.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.metallic = 0.78
	mat.roughness = 0.30
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root
