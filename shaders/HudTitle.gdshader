shader_type canvas_item;
render_mode unshaded;

void fragment() {
	// Keep the window and radio in view. Reserve a quieter area for the title.
	float shade = 0.96 - 0.84 * smoothstep(0.16, 0.72, UV.x);
	float edge = 0.65 * smoothstep(0.55, 1.0, abs(UV.y * 2.0 - 1.0));
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00584)))) - 0.5;
	COLOR = vec4(vec3(0.024, 0.050, 0.048) + grain * 0.021, mix(shade, 0.985, edge));
}
