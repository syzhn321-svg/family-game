shader_type spatial;
render_mode cull_back;

uniform sampler2D luma_tex : source_color, filter_nearest;
uniform sampler2D mask_tex : filter_nearest;
uniform sampler2D face_tex : source_color, filter_nearest;
uniform sampler2D top_col_tex : source_color, filter_nearest;
uniform sampler2D top_fx_tex : source_color, filter_nearest;

uniform vec4 skin_color : source_color = vec4(0.84, 0.65, 0.51, 1.0);
uniform vec4 hair_color : source_color = vec4(0.11, 0.11, 0.13, 1.0);
uniform vec4 top_color : source_color = vec4(0.14, 0.20, 0.30, 1.0);
uniform vec4 pants_color : source_color = vec4(0.11, 0.14, 0.22, 1.0);
uniform vec4 shoes_color : source_color = vec4(0.86, 0.86, 0.84, 1.0);

uniform bool tudung_cover = false;
uniform bool gremlin_glow = false;
uniform bool hide_hair_paint = false;
uniform bool has_top_overlay = false;

uniform float fx_beam = 0.0;
uniform float fx_uv = 0.0;
uniform float fx_phosphor = 0.0;
uniform float fx_time = 0.0;

uniform int shoes_style = 0;
uniform float shoe_led_l = 0.0;
uniform float shoe_led_r = 0.0;

varying float v_local_x;
varying float v_local_y;

void vertex() {
	v_local_x = VERTEX.x;
	v_local_y = VERTEX.y;
}

void fragment() {
	float luma = texture(luma_tex, UV).r;
	vec4 m = texture(mask_tex, UV);
	vec3 tint = vec3(1.0);
	if (m.r < 0.06) {
		tint = vec3(1.0);
	} else if (m.r < 0.22) {
		tint = skin_color.rgb;
	} else if (m.r < 0.41) {
		tint = top_color.rgb;
	} else if (m.r < 0.61) {
		tint = pants_color.rgb;
	} else if (m.r < 0.80) {
		tint = hide_hair_paint ? skin_color.rgb : hair_color.rgb;
	} else {
		tint = shoes_color.rgb;
	}

	float shade = luma * 1.15;
	if (tudung_cover && m.g > 0.5) {
		tint = hair_color.rgb;
		shade = mix(0.80, 0.96, luma);
	}

	vec3 col = clamp(tint * shade, vec3(0.0), vec3(1.0));
	vec3 emis = vec3(0.0);

	// Seamless UV-projected fabric & reactive top overlays (hug PSX torso/sleeves/legs!)
	if (has_top_overlay) {
		vec4 tc = texture(top_col_tex, UV);
		if (tc.a > 0.02) {
			col = mix(col, clamp(tc.rgb * shade, vec3(0.0), vec3(1.0)), tc.a);
		}
		vec4 fx = texture(top_fx_tex, UV);
		if (fx.a > 0.10) {
			if (fx.a < 0.38) {
				// Flashlight-reflective stripes (Hi-Vis, Rider, Firefighter)
				col = mix(col, fx.rgb * mix(0.58, 1.0, fx_beam), 0.94);
				emis += fx.rgb * (2.2 * fx_beam);
			} else if (fx.a < 0.62) {
				// Beam-swept shimmering sequins (Sequin Jacket)
				float sw = 0.40 + 0.60 * sin(fx_time * 14.0 + (UV.x + UV.y) * 52.0);
				col = mix(col, fx.rgb * mix(0.50, 1.0, fx_beam * sw), 0.92);
				emis += fx.rgb * (2.3 * fx_beam * sw);
			} else if (fx.a < 0.88) {
				// Phosphorescent glow-in-the-dark (Glow Skeleton, Star & Moon PJs)
				col = mix(col, fx.rgb * mix(0.70, 1.0, fx_phosphor), 0.94);
				emis += fx.rgb * (2.2 * fx_phosphor);
			} else {
				// UV-only hidden markings (Hospital Gown stamp, Lab Coat bio-splatter, Street Graffiti)
				float u_a = smoothstep(0.06, 0.25, fx_uv);
				if (u_a > 0.01) {
					col = mix(col, fx.rgb, u_a);
					emis += fx.rgb * (2.6 * fx_uv);
				}
			}
		}
	}

	// Real 3D PSX shoe reactive styles (midsole/upper LED trim & phosphor glow!)
	if (m.r >= 0.80) {
		if (shoes_style == 1) {
			float is_left = step(0.0, v_local_x);
			vec3 led_col = mix(vec3(1.0, 0.26, 0.30), vec3(0.18, 0.92, 1.0), is_left);
			float led_lv = mix(shoe_led_r, shoe_led_l, is_left);
			float band = 1.0 - smoothstep(0.018, 0.052, v_local_y);
			col = mix(col, led_col * 0.65, 0.35 + band * 0.45);
			emis += led_col * (2.2 * led_lv * (0.45 + 0.55 * band));
		} else if (shoes_style == 2) {
			vec3 pcol = vec3(0.35, 1.0, 0.55);
			col = mix(col, vec3(0.76, 0.92, 0.80) * shade, 0.65);
			emis += pcol * (2.0 * fx_phosphor);
		}
	}

	vec4 f = texture(face_tex, UV);
	col = mix(col, f.rgb, f.a);
	if (gremlin_glow && f.a > 0.5 && f.r > 0.7 && f.g > 0.55 && f.b < 0.35) {
		emis += vec3(1.0, 0.72, 0.08) * 1.4;
	}

	ALBEDO = col;
	ROUGHNESS = 0.90;
	if (length(emis) > 0.001) {
		EMISSION = emis;
	}
}
