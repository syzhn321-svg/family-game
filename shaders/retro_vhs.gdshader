shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;

uniform bool enable_pixel_snap = true;
uniform bool enable_vhs_fx = true;
uniform float pixel_height : hint_range(120.0, 1080.0) = 360.0;
uniform float color_levels : hint_range(8.0, 64.0) = 32.0;
uniform float dither_strength : hint_range(0.0, 1.0) = 0.55;
uniform float chromatic_aberration : hint_range(0.0, 0.005) = 0.0014;
uniform float scanline_strength : hint_range(0.0, 0.25) = 0.06;
uniform float noise_strength : hint_range(0.0, 0.1) = 0.022;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.26;

float bayer4x4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int idx = x + y * 4;
	const float m[16] = float[16](
		 0.0 / 16.0,  8.0 / 16.0,  2.0 / 16.0, 10.0 / 16.0,
		12.0 / 16.0,  4.0 / 16.0, 14.0 / 16.0,  6.0 / 16.0,
		 3.0 / 16.0, 11.0 / 16.0,  1.0 / 16.0,  9.0 / 16.0,
		15.0 / 16.0,  7.0 / 16.0, 13.0 / 16.0,  5.0 / 16.0
	);
	return m[idx] - 0.5;
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.00001);
	vec2 virt_res = vec2(max(floor(pixel_height * aspect), 1.0), max(pixel_height, 1.0));
	vec2 pix_coord = enable_pixel_snap ? floor(SCREEN_UV * virt_res) : floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
	vec2 sample_uv = enable_pixel_snap ? ((pix_coord + 0.5) / virt_res) : SCREEN_UV;

	vec3 col;
	if (enable_vhs_fx) {
		vec2 centered = sample_uv - vec2(0.5);
		float edge_weight = dot(centered, centered) * 2.4;
		float ca = chromatic_aberration * edge_weight;

		float r = texture(screen_tex, clamp(sample_uv + vec2(ca, 0.0), vec2(0.0), vec2(1.0))).r;
		float g = texture(screen_tex, clamp(sample_uv, vec2(0.0), vec2(1.0))).g;
		float b = texture(screen_tex, clamp(sample_uv - vec2(ca, 0.0), vec2(0.0), vec2(1.0))).b;
		col = vec3(r, g, b);

		// 4x4 Bayer ordered dithering + color quantization
		float dither = bayer4x4(pix_coord) * (dither_strength / color_levels);
		col = clamp(col + dither, 0.0, 1.0);
		col = floor(col * color_levels + 0.5) / color_levels;

		// Subtle horizontal scanlines
		float line_res_y = enable_pixel_snap ? virt_res.y : 360.0;
		float scan = sin(sample_uv.y * line_res_y * 3.14159265 * 2.0);
		col *= 1.0 - (scanline_strength * (0.5 - 0.5 * scan));

		// Faint animated analog VHS grain
		float grain = (hash12(pix_coord + vec2(floor(TIME * 24.0) * 17.0, floor(TIME * 18.0) * 31.0)) - 0.5) * noise_strength;
		col = clamp(col + grain, 0.0, 1.0);

		// Soft edge vignette
		float vig = 1.0 - dot(centered, centered) * vignette_strength * 2.0;
		col *= clamp(vig, 0.45, 1.0);
	} else {
		col = texture(screen_tex, clamp(sample_uv, vec2(0.0), vec2(1.0))).rgb;
	}

	COLOR = vec4(col, 1.0);
}
