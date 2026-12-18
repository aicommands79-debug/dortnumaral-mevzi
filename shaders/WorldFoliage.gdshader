shader_type spatial;
render_mode world_vertex_coords;

uniform float wind = 0.6;
uniform vec4 leaf : source_color = vec4(0.27, 0.35, 0.29, 1.0);

void vertex() {
	vec2 stand = MODEL_MATRIX[3].xz;
	float breeze = sin(TIME * 1.23 + dot(stand, vec2(0.44, 0.24)));
	float gust = sin(TIME * 2.13 + dot(stand, vec2(0.66, 0.51)) + VERTEX.y * 0.36);
	float height = max(0.0, VERTEX.y + 0.13);
	float bend = (smoothstep(0.0, 0.50, height) * 0.022 + height * height * 0.0016);
	VERTEX.xz += wind * bend * (0.83 * breeze + 0.30 * gust) * vec2(1.0, 0.42);
	COLOR.rgb *= mix(0.61, 1.14, smoothstep(0.0, 3.5, height));
}

void fragment() {
	ALBEDO = COLOR.rgb * leaf.rgb;
	ROUGHNESS = 0.92;
}
