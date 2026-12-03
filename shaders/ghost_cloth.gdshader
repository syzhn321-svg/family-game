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

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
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

void fragment() {
	float height_t = clamp((mesh_height * 0.5 - v_local_pos.y) / mesh_height, 0.0, 1.0);
	vec3 dirty_white;
	vec3 bloody;

	if (use_textures) {
		vec2 cloth_uv = vec2(UV.x * 2.0, height_t);
		vec3 tex_col = texture(cloth_tex, cloth_uv).rgb;
		float b_mask = texture(blood_mask, cloth_uv).r;
		dirty_white = tex_col * base_color.rgb;
		float soaked = clamp(b_mask * 1.15, 0.0, 1.0);
		float tex_luma = dot(tex_col, vec3(0.3, 0.59, 0.11));
		// Preserve grave dirt and dried dark clots underneath the fresh crimson soak
		float stain_darken = mix(0.28, 1.0, smoothstep(0.10, 0.75, tex_luma));
		vec3 fresh_blood = mix(blood_color.rgb * 1.25, blood_color.rgb * 0.35, soaked) * stain_darken;
		bloody = mix(tex_col * vec3(0.60, 0.16, 0.16), fresh_blood, clamp(soaked * 0.85 + 0.28, 0.0, 1.0));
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
	ROUGHNESS = is_hair ? 0.52 : mix(0.92, 0.42, blood_blend * 0.75);
	SPECULAR = is_hair ? 0.35 : mix(0.12, 0.5, blood_blend);
	EMISSION = use_textures ? bloody * (blood_blend * 0.14) : vec3(0.0);
}
