shader_type canvas_item;
render_mode unshaded;

// Fixed to the equipment, so worn paint never crawls when the world moves.
uniform vec2 extent;

float nick(vec2 v) {
	vec3 a = fract(v.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	vec2 p = UV * extent;
	vec2 edge = min(p, extent - p);
	float rim = min(edge.x, edge.y);
	float grain = nick(floor(p));
	float streak = nick(vec2(floor(p.x * .042), floor(p.y)));
	float wear = .32 * (1. - smoothstep(3., 12., rim)) + .12 * (1. - smoothstep(0., 26., rim));
	float lit = (1. - UV.y) * .032 + grain * .019 + .016 * streak;
	float scratch = step(.996, streak) * step(.43, grain);
	vec3 tint = vec3(.74, .71, .59);
	float alpha = lit + scratch * .125 + wear * step(.70, grain);
	if (grain < .46) {
		tint = vec3(.03, .06, .07);
		alpha = .075 + .11 * UV.y - grain * .12;
	}
	COLOR = vec4(tint, alpha * smoothstep(1., 3., rim) * smoothstep(14., 22., edge.x + edge.y));
}
