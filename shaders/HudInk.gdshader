shader_type canvas_item;
render_mode unshaded;

// Fixed print grain on the mark only. Never flicker or animate the lettering.
float speck(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float paper = speck(floor(FRAGCOORD.xy));
	float wear = speck(floor(FRAGCOORD.xy * vec2(0.41, 0.7)));
	COLOR.a *= 0.99 - 0.12 * paper - 0.43 * smoothstep(1.62, 1.94, wear + paper);
}
