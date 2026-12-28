shader_type spatial;
render_mode cull_back;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec3 skin_tint : source_color = vec3(0.75, 0.56, 0.42);
uniform bool has_sleeve = false;
uniform vec3 sleeve_col : source_color = vec3(0.25, 0.25, 0.30);
uniform bool has_cuff = false;
uniform vec3 cuff_col : source_color = vec3(0.92, 0.90, 0.88);
uniform bool is_glove = false;
uniform float sleeve_start_v = 0.505;
uniform float cuff_band_v = 0.068;
uniform float arm_tex_luma_ref = 0.56;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	float luma = dot(tex, vec3(0.299, 0.587, 0.114));
	float rel = clamp(luma / max(arm_tex_luma_ref, 0.15), 0.55, 1.38);

	bool is_leather = is_glove && (UV.y <= sleeve_start_v) && (luma < 0.24 && (tex.r - tex.b) < 0.06);
	vec3 col = tex;
	if (!is_leather) {
		col = skin_tint * rel;
		vec3 tex_norm = tex / max(luma, 0.05);
		col = mix(col, col * tex_norm, 0.35);
	}

	bool in_sleeve = has_sleeve && (UV.y > sleeve_start_v);
	if (in_sleeve) {
		float weave = 0.92 + 0.16 * hash21(floor(UV * vec2(96.0, 96.0)));
		float shade = mix(0.76, 1.12, clamp(luma / 0.55, 0.0, 1.0));
		if (has_cuff && UV.y < sleeve_start_v + cuff_band_v) {
			col = cuff_col * weave * shade;
		} else {
			col = sleeve_col * weave * shade;
		}
	}

	ALBEDO = col;
	ROUGHNESS = in_sleeve ? 0.88 : (is_leather ? 0.55 : 0.78);
	METALLIC = 0.02;
}
