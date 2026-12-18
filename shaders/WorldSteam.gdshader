shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

void fragment() {
	float y = 1.0 - UV.y;
	float phase = 10.0 * y - 1.65 * TIME;
	float x = UV.x - 0.5 + 0.11 * sin(phase + 1.5 * sin(0.78 * TIME)) * y;
	float roll = 0.089 * cos(phase * 1.39);
	float wisp = 1.0 - smoothstep(0.0, 0.08 + 0.21 * y, abs(x + roll));
	wisp += (1.0 - smoothstep(0.0, 0.04 + 0.14 * y, abs(x * 1.1 - roll))) * 0.6;
	float plume = smoothstep(0.0, 0.09, y) * (1.0 - smoothstep(0.08, 1.0, y));
	ALBEDO = vec3(0.70, 0.73, 0.71);
	ALPHA = (0.064 + 0.025 * sin(phase)) * plume * wisp;
}
