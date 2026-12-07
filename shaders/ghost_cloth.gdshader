shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

uniform vec4 base_color : source_color = vec4(0.76, 0.74, 0.68, 1.0);
uniform vec4 blood_color : source_color = vec4(0.45, 0.02, 0.03, 1.0);
uniform float blood_blend : hint_range(0.0, 1.0) = 0.0;
uniform float sway_strength : hint_range(0.0, 0.2) = 0.035;
uniform float sway_speed : hint_range(0.0, 8.0) = 2.0;
uniform float dirt_scale : hint_range(1.0, 30.0) = 9.0;
uniform float mesh_height : hint_range(0.1, 3.0) = 1.28;
uniform float stream_back : hint_range(0.0, 0.4) = 0.0;
uniform bool is_hair = false;
uniform sampler2D cloth_tex : source_color, hint_default_white;
uniform sampler2D blood_mask : hint_default_white;
uniform bool use_textures = false;
uniform float uv_y_offset = 0.0;
uniform float uv_y_scale = 1.0;
uniform bool continuous_shroud = false;
uniform vec3 part_offset = vec3(0.0);
uniform vec3 part_scale = vec3(1.0);

varying vec3 v_local_pos;
varying vec3 v_local_normal;

void vertex() {
	v_local_pos = VERTEX;
	v_local_normal = NORMAL;
	// Height-based falloff: 0.0 at top of mesh (+mesh_height*0.5), 1.0 at bottom hem (-mesh_height*0.5)
	float weight = clamp((mesh_height * 0.5 - VERTEX.y) / mesh_height, 0.0, 1.0);
	float w2 = weight * weight;
	float t = TIME * sway_speed;
	float phase = VERTEX.x * 4.2 + VERTEX.z * 3.8;

	if (is_hair) {
		// Taper each lock smoothly toward a wispy tip + sinusoidal wave pushing only backward (+Z)
		VERTEX.x *= mix(1.0, 0.24, w2);
		float wave_x = sin(t + weight * 3.2 + phase) * sway_strength * 0.75 * w2;
		float wave_z = abs(cos(t * 0.75 + weight * 2.6 + phase)) * sway_strength * 0.45 * w2;
		VERTEX.x += wave_x;
		VERTEX.z += (stream_back * w2) + wave_z;
	} else {
		VERTEX.x += sin(t + phase) * sway_strength * w2;
		VERTEX.z += cos(t * 0.83 + phase * 1.2) * sway_strength * 0.8 * w2;
	}
}

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);
	return mix(mix(nx00, nx10, f.y), mix(nx01, nx11, f.y), f.z);
}

float fbm3(vec3 p) {
	return vnoise3(p) * 0.65 + vnoise3(p * 2.13 + vec3(5.2, 1.7, 3.9)) * 0.35;
}

void fragment() {
	float height_t = clamp((mesh_height * 0.5 - v_local_pos.y) / mesh_height, 0.0, 1.0);
	vec3 dirty_white;
	vec3 bloody;
	float wet_blood = 0.0;

	if (continuous_shroud) {
		vec3 p = v_local_pos * part_scale + part_offset;

		// Tile-free continuous 3D aged & dirtied kain kafan linen weave + folds (never bright clean white)
		float weave = sin(p.y * 195.0) * sin((p.x + p.z) * 195.0) * 0.036;
		float coarse_weave = (vnoise3(p * 42.0) - 0.5) * 0.11;
		float fold_angle = atan(p.x, p.z);
		float fold_shade = sin(fold_angle * 7.0 + fbm3(p * 3.0) * 2.2) * 0.068;
		float linen_luma = clamp(0.56 + weave + coarse_weave + fold_shade, 0.32, 0.74);
		vec3 aged_linen = vec3(linen_luma, linen_luma * 0.92, linen_luma * 0.76) * base_color.rgb;

		// Contrast-expanded 3D noise fields so grave soil, mildew, grit & dried blood cover whole shroud
		float soil_grit = vnoise3(p * 26.0 + vec3(3.1, 5.4, 1.9));
		float coarse_earth = clamp((fbm3(p * 3.8 + vec3(1.3, 0.8, 2.7)) - 0.30) * 2.4, 0.0, 1.0);
		float fine_earth = clamp((fbm3(p * 9.5 + vec3(4.7, 1.9, 5.3)) - 0.30) * 2.4, 0.0, 1.0);
		float mud_streaks = clamp((fbm3(vec3(p.x * 5.2, p.y * 2.1, p.z * 5.2) + vec3(2.1, 0.4, 3.7)) - 0.28) * 2.3, 0.0, 1.0);
		float mildew_noise = clamp((fbm3(p * 3.6 + vec3(6.2, 2.1, 1.4)) - 0.32) * 2.5, 0.0, 1.0);

		// Heavy underground caked mud climbing raggedly from feet/ankles + body-wide soil smears & rot
		float lower_mud_ramp = smoothstep(1.08, 0.05, p.y);
		float ankle_mud = clamp(lower_mud_ramp * (0.42 + 0.85 * mud_streaks), 0.0, 1.0);
		float body_soil = coarse_earth * 0.55 + fine_earth * 0.35 + soil_grit * 0.18;
		float tie_crease = exp(-pow((p.y - 0.14) * 30.0, 2.0))
			+ exp(-pow((p.y - 0.52) * 30.0, 2.0))
			+ exp(-pow((p.y - 0.94) * 28.0, 2.0))
			+ exp(-pow((p.y - 1.61) * 30.0, 2.0));

		float soil_field = clamp(ankle_mud * 0.78 + body_soil * 0.62 + tie_crease * 0.22, 0.0, 1.0);
		float clay_cover = smoothstep(0.18, 0.55, soil_field);
		float deep_mud = smoothstep(0.48, 0.85, soil_field);
		float mildew_patch = smoothstep(0.38, 0.78, mildew_noise);

		vec3 grave_clay = vec3(0.24, 0.17, 0.10) * (0.72 + 0.28 * soil_grit);
		vec3 wet_loam = vec3(0.08, 0.055, 0.035) * (0.76 + 0.24 * soil_grit);
		vec3 mildew_col = vec3(0.20, 0.19, 0.11);

		vec3 soiled_cloth = mix(aged_linen, mildew_col, mildew_patch * 0.52);
		soiled_cloth = mix(soiled_cloth, grave_clay, clay_cover * 0.86);
		soiled_cloth = mix(soiled_cloth, wet_loam, deep_mud * 0.90);

		// Seamless 3D oxidized dried bloodstains baked into the exhumed shroud (clearly visible even at blood_blend = 0.0)
		float drip_wobble = fbm3(p * 5.2 + vec3(4.1, 2.3, 1.7)) * 1.5;
		float blotch = clamp((fbm3(p * 3.4 + vec3(2.9, 1.1, 6.4)) - 0.28) * 2.3, 0.0, 1.0);
		float drip = clamp((fbm3(vec3(p.x * 7.5, p.y * 1.6 + drip_wobble, p.z * 7.5)) - 0.28) * 2.3, 0.0, 1.0);
		float fine_spatter = vnoise3(p * 12.0 + vec3(0.4, 3.2, 5.1));

		float front_weight = mix(0.70, 1.25, smoothstep(0.08, -0.14, p.z));
		float collar_bleed = exp(-pow((p.y - 1.54) / 0.30, 2.0)) * front_weight;
		float chest_bleed = exp(-pow((p.y - 1.06) / 0.36, 2.0)) * mix(0.75, 1.12, front_weight - 0.22);
		float foot_seep = smoothstep(0.42, 0.04, p.y);
		float zone = 0.14 + collar_bleed * 0.26 + chest_bleed * 0.22 + foot_seep * 0.18;

		float soak_field = (blotch * 0.48 + drip * 0.36 + fine_spatter * 0.16) * (0.68 + zone * 1.20);

		float dried_halo = smoothstep(0.32, 0.62, soak_field);
		float dried_clot = smoothstep(0.56, 0.86, soak_field);
		vec3 dried_rust = vec3(0.16, 0.032, 0.020) * (0.72 + 0.28 * soil_grit);
		vec3 dried_dark = vec3(0.055, 0.010, 0.008);

		dirty_white = mix(soiled_cloth, dried_rust, dried_halo * 0.82);
		dirty_white = mix(dirty_white, dried_dark, dried_clot * 0.86);

		// Fresh crimson-black seepage when spotted/chasing while keeping mud & grime intact
		float crimson_soak = smoothstep(0.44, 0.76, soak_field);
		float gore_core = smoothstep(0.64, 0.94, soak_field);
		vec3 crimson_col = vec3(0.24, 0.016, 0.018) * (0.70 + 0.30 * linen_luma);
		vec3 clot_col = vec3(0.06, 0.005, 0.007);

		bloody = mix(dirty_white, crimson_col, crimson_soak * 0.88);
		bloody = mix(bloody, clot_col, gore_core * 0.90);
		wet_blood = clamp(crimson_soak * 0.65 + gore_core * 0.45, 0.0, 1.0);
	} else if (use_textures) {
		float mapped_v = clamp(uv_y_offset + height_t * uv_y_scale, 0.0, 1.0);
		vec2 cloth_uv = vec2(UV.x * 2.0, mapped_v);
		vec3 tex_col = texture(cloth_tex, cloth_uv).rgb;
		float b_mask = texture(blood_mask, cloth_uv).r;
		dirty_white = tex_col * base_color.rgb;
		// Keep dirty grave-white cloth visible; only stained/splattered regions soak into dark crimson blood
		float soaked = smoothstep(0.28, 0.78, b_mask);
		float tex_luma = dot(tex_col, vec3(0.3, 0.59, 0.11));
		float stain_darken = mix(0.35, 1.0, smoothstep(0.10, 0.75, tex_luma));
		vec3 stained_cloth = tex_col * base_color.rgb * vec3(0.74, 0.66, 0.62);
		vec3 deep_blood = mix(vec3(0.26, 0.02, 0.025), vec3(0.08, 0.008, 0.012), soaked) * stain_darken;
		bloody = mix(stained_cloth, deep_blood, soaked * 0.92);
	} else if (is_hair) {
		float sheen = sin(v_local_pos.y * 18.0 + v_local_pos.x * 12.0) * 0.012;
		dirty_white = base_color.rgb + vec3(sheen);
		bloody = dirty_white;
	} else {
		float stain = sin(v_local_pos.x * dirt_scale) * cos(v_local_pos.y * dirt_scale * 0.7) * sin(v_local_pos.z * dirt_scale);
		float grime = smoothstep(-0.2, 0.8, stain) * 0.22;
		dirty_white = base_color.rgb * (1.0 - grime) - vec3(0.04, 0.05, 0.07) * height_t;
		float splatter = smoothstep(0.15, 0.85, height_t + stain * 0.25);
		bloody = mix(blood_color.rgb * 1.15, blood_color.rgb * 0.55, splatter);
	}

	ALBEDO = mix(dirty_white, bloody, blood_blend);
	float mat_rough = continuous_shroud ? mix(0.96, 0.50, wet_blood * blood_blend) : mix(0.92, 0.58, blood_blend * 0.65);
	ROUGHNESS = is_hair ? 0.52 : mat_rough;
	float mat_spec = continuous_shroud ? mix(0.06, 0.20, wet_blood * blood_blend) : mix(0.10, 0.28, blood_blend);
	SPECULAR = is_hair ? 0.35 : mat_spec;
	EMISSION = vec3(0.0);
}
