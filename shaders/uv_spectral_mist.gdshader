shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 mist_outer_color : source_color = vec4(0.36, 0.11, 0.88, 1.0);
uniform vec4 mist_core_color : source_color = vec4(0.76, 0.48, 1.0, 1.0);
uniform float reveal_strength : hint_range(0.0, 1.0) = 0.0;
uniform float phase : hint_range(0.0, 100.0) = 0.0;
uniform float drift_speed : hint_range(0.0, 2.0) = 0.24;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	v += 0.62 * vnoise(p);
	v += 0.38 * vnoise(p * 2.13 + vec2(1.7, -3.1));
	return v;
}

void vertex() {
	vec3 sx = INV_VIEW_MATRIX[0].xyz * length(MODEL_MATRIX[0].xyz);
	vec3 sy = INV_VIEW_MATRIX[1].xyz * length(MODEL_MATRIX[1].xyz);
	vec3 sz = INV_VIEW_MATRIX[2].xyz * length(MODEL_MATRIX[2].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(sx, 0.0),
		vec4(sy, 0.0),
		vec4(sz, 0.0),
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 centered = (UV - vec2(0.5)) * 2.0;
	float dist = length(centered);
	float radial = pow(clamp(1.0 - dist, 0.0, 1.0), 1.85);

	float t = TIME * drift_speed + phase;
	vec2 q = UV * 3.1 + vec2(sin(t * 0.7) * 0.35 + t * 0.14, -t * 0.42);
	float n1 = fbm2(q);
	float n2 = fbm2(q * 1.45 - vec2(t * 0.22, t * 0.18) + n1 * 0.55);
	float cloud = smoothstep(0.24, 0.86, n2);

	float cam_dist = length(VERTEX);
	float cam_fade = smoothstep(0.30, 1.05, cam_dist);

	vec3 col = mix(mist_outer_color.rgb, mist_core_color.rgb, clamp(cloud * 1.15, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(cloud * radial * reveal_strength * cam_fade * 0.62, 0.0, 0.85);
}
