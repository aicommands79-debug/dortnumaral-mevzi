shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;

uniform vec2 repeats = vec2(28.0, 6.0);
uniform vec4 steel : source_color = vec4(0.20, 0.25, 0.24, 1.0);

void fragment() {
	vec2 tile = UV * repeats;
	float a = abs(fract(tile.x + tile.y + 0.5) - 0.5);
	float b = abs(fract(tile.x - tile.y + 0.5) - 0.5);
	float strand = min(a, b);
	float width = clamp(fwidth(strand), 0.014, 0.09);
	ALPHA = 1.0 - smoothstep(0.03, 0.04 + width, strand);
	if (ALPHA < 0.14) {
		discard;
	}
	ALBEDO = steel.rgb;
	ROUGHNESS = 0.78;
	METALLIC = 0.18;
}
