class_name ItemModels
extends RefCounted

## Factory for 3D Flashlight, Hand-Crank Dynamo, UV Blacklight, and Lantern models.
## Used in both 1st Person (FPS view rig) and 3rd Person (held in character hand).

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
		"crank":
			item = build_crank_flashlight(is_fp)
		"uv":
			item = build_uv_flashlight(is_fp)
		"lantern":
			item = build_lantern(is_fp)
		_:
			# "normal", "battery", and default
			item = build_normal_flashlight(is_fp)
	if item and is_fp:
		if lower_mode in ["key_grille_living", "key_grille_guest", "key_grille_porch", "key_grille_garage", "key_grille_kitchen", "key_front_gate", "key_back_gate", "bolt_cutter", "crowbar", "gate_fuse", "spark_plug", "air_gun", "car_key", "well_crank"]:
			item.scale = Vector3(1.12, 1.12, 1.12)
			item.position = Vector3(0.0, -0.02, -0.03)
		elif lower_mode in ["car_battery", "petrol_can"]:
			item.scale = Vector3(0.76, 0.76, 0.76)
			item.position = Vector3(0.02, -0.06, -0.04)
	if item and lower_mode in ["normal", "battery", "crank", "uv", "lantern"]:
		set_item_light_state(item, is_active, mode)
	return item


static func build_normal_flashlight(is_fp: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "NormalFlashlight"
	var scale_factor: float = 1.0 if is_fp else 0.85

	var mat_body := _make_mat(Color(0.12, 0.12, 0.14), 0.7, 0.35) # Matte black metal
	var mat_bezel := _make_mat(Color(0.72, 0.74, 0.78), 0.3, 0.85) # Silver aluminum bezel
	var mat_lens := _make_mat(Color(0.11, 0.11, 0.13), 0.25, 0.15) # Default unlit dark grey/black
	var mat_switch := _make_mat(Color(0.24, 0.24, 0.28), 0.8, 0.2)

	# 1. Main cylindrical handle barrel
	var barrel := _create_cylinder(0.022 * scale_factor, 0.022 * scale_factor, 0.16 * scale_factor, mat_body)
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0.0, 0.0, 0.02 * scale_factor)
	root.add_child(barrel)

	# 2. Grip ribs
	for i in range(3):
		var rib := _create_cylinder(0.0235 * scale_factor, 0.0235 * scale_factor, 0.012 * scale_factor, _make_mat(Color(0.18, 0.18, 0.22), 0.9, 0.1))
		rib.rotation_degrees.x = 90.0
		rib.position = Vector3(0.0, 0.0, (-0.03 + i * 0.035) * scale_factor)
		root.add_child(rib)

	# 3. Flared front reflector head
	var bezel := _create_cylinder(0.035 * scale_factor, 0.022 * scale_factor, 0.045 * scale_factor, mat_bezel)
	bezel.rotation_degrees.x = 90.0
	bezel.position = Vector3(0.0, 0.0, -0.08 * scale_factor)
	root.add_child(bezel)

	# 4. Front lens face
	var lens := _create_cylinder(0.032 * scale_factor, 0.032 * scale_factor, 0.005 * scale_factor, mat_lens)
	lens.name = "Lens"
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.0, -0.103 * scale_factor)
	root.add_child(lens)

	# 5. Power switch toggle on top (+Y)
	var sw := _create_box(Vector3(0.012, 0.008, 0.024) * scale_factor, mat_switch)
	sw.position = Vector3(0.0, 0.023 * scale_factor, -0.01 * scale_factor)
	root.add_child(sw)

	# Metadata markers
	root.set_meta("lens_mesh", lens)
	root.set_meta("item_mode", "normal")
	root.set_meta("light_offset", Vector3(0.0, 0.0, -0.11 * scale_factor))
	return root


static func build_crank_flashlight(is_fp: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "CrankFlashlight"
	var scale_factor: float = 1.0 if is_fp else 0.85

	var mat_casing := _make_mat(Color(0.92, 0.70, 0.14), 0.65, 0.15) # Industrial safety amber/yellow
	var mat_rubber := _make_mat(Color(0.10, 0.10, 0.12), 0.85, 0.1) # Black rubberized grip
	var mat_lens := _make_mat(Color(0.11, 0.11, 0.13), 0.25, 0.15) # Default unlit dark grey/black
	var mat_metal := _make_mat(Color(0.75, 0.76, 0.80), 0.25, 0.85)

	# 1. Main chunky rectangular housing
	var body := _create_box(Vector3(0.062, 0.082, 0.155) * scale_factor, mat_casing)
	body.position = Vector3(0.0, 0.0, 0.01 * scale_factor)
	root.add_child(body)

	# 2. Side rubber grip inserts (left & right)
	for sx in [-1.0, 1.0]:
		var grip := _create_box(Vector3(0.006, 0.065, 0.095) * scale_factor, mat_rubber)
		grip.position = Vector3(sx * 0.032 * scale_factor, 0.0, 0.02 * scale_factor)
		root.add_child(grip)

	# 3. Front lens cluster bezel
	var bezel := _create_box(Vector3(0.058, 0.076, 0.022) * scale_factor, mat_rubber)
	bezel.position = Vector3(0.0, 0.0, -0.075 * scale_factor)
	root.add_child(bezel)

	# 4. Front triple-LED transparent emitter window
	var lens := _create_box(Vector3(0.048, 0.062, 0.006) * scale_factor, mat_lens)
	lens.name = "Lens"
	lens.position = Vector3(0.0, 0.0, -0.087 * scale_factor)
	root.add_child(lens)

	# 5. Mechanical Crank Assembly on side (+X)
	var crank_pivot := Node3D.new()
	crank_pivot.name = "CrankPivot"
	crank_pivot.position = Vector3(0.033 * scale_factor, 0.0, 0.02 * scale_factor)
	root.add_child(crank_pivot)

	# Hub pin
	var hub := _create_cylinder(0.016 * scale_factor, 0.016 * scale_factor, 0.012 * scale_factor, mat_rubber)
	hub.rotation_degrees.z = 90.0
	crank_pivot.add_child(hub)

	# Rotatable Crank Arm node
	var crank_arm := Node3D.new()
	crank_arm.name = "CrankArm"
	crank_pivot.add_child(crank_arm)

	var lever := _create_box(Vector3(0.008, 0.055, 0.012) * scale_factor, mat_metal)
	lever.position = Vector3(0.006 * scale_factor, 0.022 * scale_factor, 0.0)
	crank_arm.add_child(lever)

	var knob := _create_cylinder(0.012 * scale_factor, 0.012 * scale_factor, 0.022 * scale_factor, mat_rubber)
	knob.name = "Knob"
	knob.rotation_degrees.z = 90.0
	knob.position = Vector3(0.018 * scale_factor, 0.045 * scale_factor, 0.0)
	crank_arm.add_child(knob)

	root.set_meta("crank_arm", crank_arm)
	root.set_meta("lens_mesh", lens)
	root.set_meta("item_mode", "crank")
	root.set_meta("light_offset", Vector3(0.0, 0.0, -0.095 * scale_factor))
	return root


static func build_uv_flashlight(is_fp: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "UVFlashlight"
	var scale_factor: float = 1.0 if is_fp else 0.85

	var mat_body := _make_mat(Color(0.14, 0.13, 0.16), 0.65, 0.45) # Tactical anodized dark slate
	var mat_purple_ring := _make_mat(Color(0.68, 0.18, 0.95), 0.35, 0.65) # Metallic violet anodized bezel ring
	var mat_lens := _make_mat(Color(0.11, 0.11, 0.13), 0.25, 0.15) # Default unlit dark grey/black
	var mat_button := _make_mat(Color(0.20, 0.18, 0.24), 0.8, 0.2)

	# 1. Main tactical knurled cylindrical barrel
	var barrel := _create_cylinder(0.023 * scale_factor, 0.023 * scale_factor, 0.17 * scale_factor, mat_body)
	barrel.rotation_degrees.x = 90.0
	barrel.position = Vector3(0.0, 0.0, 0.015 * scale_factor)
	root.add_child(barrel)

	# 2. Knurling pattern bands
	for i in range(4):
		var band := _create_cylinder(0.0245 * scale_factor, 0.0245 * scale_factor, 0.015 * scale_factor, _make_mat(Color(0.22, 0.20, 0.25), 0.9, 0.3))
		band.rotation_degrees.x = 90.0
		band.position = Vector3(0.0, 0.0, (-0.035 + i * 0.032) * scale_factor)
		root.add_child(band)

	# 3. Flared tactical bezel with Purple Ring
	var bezel_base := _create_cylinder(0.032 * scale_factor, 0.023 * scale_factor, 0.030 * scale_factor, mat_body)
	bezel_base.rotation_degrees.x = 90.0
	bezel_base.position = Vector3(0.0, 0.0, -0.075 * scale_factor)
	root.add_child(bezel_base)

	# Signature Violet Anodized Accent Ring
	var purple_ring := _create_cylinder(0.0345 * scale_factor, 0.032 * scale_factor, 0.016 * scale_factor, mat_purple_ring)
	purple_ring.rotation_degrees.x = 90.0
	purple_ring.position = Vector3(0.0, 0.0, -0.095 * scale_factor)
	root.add_child(purple_ring)

	# 4. Deep Violet/Purple UV Filter Lens
	var lens := _create_cylinder(0.031 * scale_factor, 0.031 * scale_factor, 0.005 * scale_factor, mat_lens)
	lens.name = "Lens"
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.0, -0.105 * scale_factor)
	root.add_child(lens)

	# 5. Tactical tailcap button on back (+Z)
	var button := _create_cylinder(0.015 * scale_factor, 0.015 * scale_factor, 0.010 * scale_factor, mat_button)
	button.rotation_degrees.x = 90.0
	button.position = Vector3(0.0, 0.0, 0.103 * scale_factor)
	root.add_child(button)

	root.set_meta("lens_mesh", lens)
	root.set_meta("item_mode", "uv")
	root.set_meta("light_offset", Vector3(0.0, 0.0, -0.11 * scale_factor))
	return root


static func build_lantern(is_fp: bool = false) -> Node3D:
	var root := Node3D.new()
	root.name = "Lantern"
	# Enlarged lantern model for both first-person and third-person view
	var scale_factor: float = 1.38 if is_fp else 1.25

	var mat_metal := _make_mat(Color(0.22, 0.24, 0.20), 0.55, 0.65) # Weathered dark forest bronze
	var mat_cap := _make_mat(Color(0.18, 0.19, 0.16), 0.65, 0.55)
	var mat_glass := StandardMaterial3D.new()
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.albedo_color = Color(0.18, 0.18, 0.20, 0.35) # Default unlit dark grey tinted glass
	mat_glass.roughness = 0.25
	var mat_mantle := _make_mat(Color(0.12, 0.12, 0.12), 0.9, 0.0) # Default unlit cold dark grey/black wick
	var mat_wire := _make_mat(Color(0.35, 0.35, 0.38), 0.4, 0.85)

	# The root origin (0,0,0) is placed at the TOP HANDLE GRIP so hand holds it naturally,
	# and the lantern body hangs down beneath it (-Y).

	# 1. Wooden Handle Grip + Connected Wire Bail Arms
	var grip_bar := _create_cylinder(0.011 * scale_factor, 0.011 * scale_factor, 0.096 * scale_factor, _make_mat(Color(0.45, 0.32, 0.18), 0.8, 0.1))
	grip_bar.rotation_degrees.z = 90.0
	grip_bar.position = Vector3(0.0, 0.0, 0.0)
	root.add_child(grip_bar)

	var cap_y := -0.168 * scale_factor
	var hinge_y := cap_y - 0.007 * scale_factor
	var bail_x := 0.062 * scale_factor

	for sx in [-1.0, 1.0]:
		# Angled top shoulder elbow connecting grip bar end (0.047) out to vertical bail arm (0.062)
		var elbow := _create_cylinder(0.0045 * scale_factor, 0.0045 * scale_factor, 0.026 * scale_factor, mat_wire)
		elbow.position = Vector3(sx * 0.0545 * scale_factor, -0.009 * scale_factor, 0.0)
		elbow.rotation_degrees.z = sx * 38.0
		root.add_child(elbow)

		# Vertical bail arm running cleanly down to the lantern body hinge lug
		var bail_h := absf(hinge_y) - 0.017 * scale_factor
		var wire := _create_cylinder(0.0045 * scale_factor, 0.0045 * scale_factor, bail_h, mat_wire)
		wire.position = Vector3(sx * bail_x, -0.017 * scale_factor - bail_h * 0.5, 0.0)
		root.add_child(wire)

		# Side hinge lug clamping the bail arm directly onto the lantern hood/frame
		var lug := _create_box(Vector3(0.024 * scale_factor, 0.018 * scale_factor, 0.018 * scale_factor), mat_metal)
		lug.position = Vector3(sx * 0.053 * scale_factor, hinge_y, 0.0)
		root.add_child(lug)

	# 2. Top Vented Heat Dome Cap
	var cap_hood := _create_cylinder(0.044 * scale_factor, 0.054 * scale_factor, 0.036 * scale_factor, mat_cap)
	cap_hood.position = Vector3(0.0, cap_y, 0.0)
	root.add_child(cap_hood)

	var chimney_cap := _create_cylinder(0.024 * scale_factor, 0.024 * scale_factor, 0.024 * scale_factor, mat_metal)
	chimney_cap.position = Vector3(0.0, cap_y + 0.028 * scale_factor, 0.0)
	root.add_child(chimney_cap)

	# 3. Cylindrical Glass Chimney / Globe
	var globe_y := cap_y - 0.056 * scale_factor
	var globe := _create_cylinder(0.038 * scale_factor, 0.038 * scale_factor, 0.084 * scale_factor, mat_glass)
	globe.name = "Globe"
	globe.position = Vector3(0.0, globe_y, 0.0)
	root.add_child(globe)

	# 4. Glowing Internal Wick / Mantle
	var wick := _create_cylinder(0.009 * scale_factor, 0.009 * scale_factor, 0.036 * scale_factor, mat_mantle)
	wick.name = "Wick"
	wick.position = Vector3(0.0, globe_y, 0.0)
	root.add_child(wick)

	# 5. Base Fuel Reservoir Tank + Side Support Struts connecting hood to tank
	var base_y := globe_y - 0.062 * scale_factor
	var tank := _create_cylinder(0.054 * scale_factor, 0.054 * scale_factor, 0.050 * scale_factor, mat_metal)
	tank.position = Vector3(0.0, base_y, 0.0)
	root.add_child(tank)

	var strut_h := absf(cap_y - base_y)
	for sx in [-1.0, 1.0]:
		var strut := _create_cylinder(0.0045 * scale_factor, 0.0045 * scale_factor, strut_h, mat_metal)
		strut.position = Vector3(sx * 0.048 * scale_factor, (cap_y + base_y) * 0.5, 0.0)
		root.add_child(strut)

	root.set_meta("globe_mesh", globe)
	root.set_meta("wick_mesh", wick)
	root.set_meta("item_mode", "lantern")
	# OmniLight attachment center (inside the globe)
	root.set_meta("light_offset", Vector3(0.0, globe_y, 0.0))
	return root


## Updates the physical lens/mantle appearance: dark grey or black when turned off, glowing emissive when turned on.
static func set_item_light_state(item_root: Node3D, is_active: bool, mode: String = "") -> void:
	if not item_root or not is_instance_valid(item_root):
		return

	var item_mode: String = mode.to_lower()
	if item_mode.is_empty() and item_root.has_meta("item_mode"):
		item_mode = str(item_root.get_meta("item_mode"))
	if item_mode not in ["normal", "battery", "crank", "uv", "lantern", ""]:
		return

	if item_mode == "lantern":
		var globe: MeshInstance3D = item_root.get_meta("globe_mesh", null) if item_root.has_meta("globe_mesh") else null
		var wick: MeshInstance3D = item_root.get_meta("wick_mesh", null) if item_root.has_meta("wick_mesh") else null

		if globe and is_instance_valid(globe):
			var mat_g := StandardMaterial3D.new()
			mat_g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			if is_active:
				mat_g.albedo_color = Color(1.0, 0.92, 0.65, 0.45) # Warm glowing glass
				mat_g.roughness = 0.15
			else:
				mat_g.albedo_color = Color(0.18, 0.18, 0.20, 0.35) # Dark grey tinted unlit glass
				mat_g.roughness = 0.25
			mat_g.cull_mode = BaseMaterial3D.CULL_BACK
			globe.material_override = mat_g

		if wick and is_instance_valid(wick):
			var mat_w := StandardMaterial3D.new()
			if is_active:
				mat_w.albedo_color = Color(1.0, 0.85, 0.45)
				mat_w.emission_enabled = true
				mat_w.emission = Color(1.0, 0.82, 0.45) * 2.2
				mat_w.roughness = 0.1
			else:
				mat_w.albedo_color = Color(0.10, 0.10, 0.10) # Dark charcoal black extinguished wick
				mat_w.emission_enabled = false
				mat_w.roughness = 0.9
			mat_w.cull_mode = BaseMaterial3D.CULL_BACK
			wick.material_override = mat_w
		return

	# Flashlights (normal, crank, uv, battery):
	var lens: MeshInstance3D = item_root.get_meta("lens_mesh", null) if item_root.has_meta("lens_mesh") else null
	if not lens or not is_instance_valid(lens):
		lens = item_root.find_child("Lens", true, false) as MeshInstance3D
	if not lens or not is_instance_valid(lens):
		return

	var mat := StandardMaterial3D.new()
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	if not is_active:
		# Dark grey or black when turned off from all of the light source tools
		mat.albedo_color = Color(0.11, 0.11, 0.13) # Dark charcoal black unlit glass lens
		mat.roughness = 0.25
		mat.metallic = 0.15
		mat.emission_enabled = false
	else:
		match item_mode:
			"uv":
				mat.albedo_color = Color(0.42, 0.12, 0.75)
				mat.roughness = 0.1
				mat.metallic = 0.1
				mat.emission_enabled = true
				mat.emission = Color(0.68, 0.25, 0.98) * 1.8
			"crank":
				mat.albedo_color = Color(0.95, 0.98, 1.0)
				mat.roughness = 0.1
				mat.metallic = 0.05
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.96, 0.88) * 1.5
			_:
				# "normal", "battery", and default
				mat.albedo_color = Color(1.0, 0.98, 0.90)
				mat.roughness = 0.1
				mat.metallic = 0.1
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.96, 0.85) * 1.5
	lens.material_override = mat


static func build_fp_arm(skin_col: Color, sleeve_col: Color, is_left: bool = false) -> Node3D:
	var arm_root := Node3D.new()
	arm_root.name = "LeftArm" if is_left else "RightArm"
	var sx: float = -1.0 if is_left else 1.0

	var mat_skin := _make_mat(skin_col, 0.85, 0.05)
	var mat_sleeve := _make_mat(sleeve_col, 0.88, 0.05)

	# Forearm sleeve (angled forward/inward into the screen, extended backward past screen edge)
	var forearm_rot := Vector3(14.0, sx * -16.0, sx * 12.0)
	var forearm_back := Basis.from_euler(Vector3(deg_to_rad(forearm_rot.x), deg_to_rad(forearm_rot.y), deg_to_rad(forearm_rot.z))) * Vector3(0.0, 0.0, 1.0)
	var forearm := _create_box(Vector3(0.070, 0.070, 0.38), mat_sleeve)
	forearm.position = Vector3(sx * 0.04, -0.02, 0.10) + forearm_back * 0.08
	forearm.rotation_degrees = forearm_rot
	arm_root.add_child(forearm)

	# Wrist cuff / transition
	var wrist := _create_box(Vector3(0.064, 0.060, 0.04), mat_skin)
	wrist.position = Vector3(0.0, 0.0, -0.01)
	arm_root.add_child(wrist)

	# Hand palm & fingers in grip pose
	var palm := _create_box(Vector3(0.058, 0.068, 0.075), mat_skin)
	palm.position = Vector3(0.0, 0.0, -0.045)
	arm_root.add_child(palm)

	# Curled fingers wrapped around handle
	var fingers := _create_box(Vector3(0.062, 0.052, 0.048), mat_skin)
	fingers.position = Vector3(sx * -0.012, -0.015, -0.052)
	arm_root.add_child(fingers)

	# Thumb resting on top / side
	var thumb := _create_box(Vector3(0.022, 0.022, 0.042), mat_skin)
	thumb.position = Vector3(sx * 0.026, 0.024, -0.038)
	thumb.rotation_degrees = Vector3(18.0, sx * 22.0, 0.0)
	arm_root.add_child(thumb)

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


static func _create_cylinder(r_top: float, r_bot: float, h: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r_top
	cyl.bottom_radius = r_bot
	cyl.height = h
	cyl.radial_segments = 14
	mi.mesh = cyl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
