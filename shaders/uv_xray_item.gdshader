shader_type spatial;
render_mode blend_add, depth_test_disabled, depth_draw_never, cull_back, unshaded;

uniform vec4 core_color : source_color = vec4(0.42, 0.14, 0.94, 1.0);
uniform vec4 rim_color : source_color = vec4(0.86, 0.56, 1.0, 1.0);
uniform float reveal_strength : hint_range(0.0, 1.0) = 0.0;
uniform float fresnel_power : hint_range(0.5, 5.0) = 1.85;

void fragment() {
	float ndv = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, fresnel_power);
	float body = 0.20 + fresnel * 0.80;
	float scan = 0.88 + 0.12 * sin(FRAGCOORD.y * 0.42 - TIME * 4.2);

	ALBEDO = mix(core_color.rgb, rim_color.rgb, clamp(fresnel * 1.15, 0.0, 1.0));
	ALPHA = clamp(body * scan * reveal_strength * 0.88, 0.0, 0.92);
}
