shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec2 pane_size = vec2(1.5, 0.8);
uniform float seed_offset = 0.0;
uniform float condensation = 0.26;
uniform float rain = 0.0;

vec2 hash22(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xx + q.yz) * q.zy);
}

void fragment() {
	// The center was wiped by hand. Mist and highlights cling to the frame.
	vec2 edge = min(UV, 1.0 - UV) * pane_size;
	vec2 pos = UV * pane_size;
	float smudge = 0.012 * sin(pos.x * 37.0 + pos.y * 19.0) + 0.005 * sin(pos.y * 104.0);
	float frost = 1.0 - smoothstep(0.0, 0.13, min(edge.x, edge.y) + smudge);
	float pane = 0.006 + condensation * frost * (0.24 + 0.76 * frost);
	vec2 bead = pos * 51.0 + seed_offset;
	vec2 rnd = hash22(floor(bead));
	vec2 local = fract(bead) - (rnd * 0.72 + 0.14);
	float spec = 1.0 - smoothstep(0.01, 0.11, length(local + vec2(0.02, 0.05)));
	float drops = spec * rnd.x * rnd.x * (frost + 0.9 * rain);
	if (rain > 0.0) {
		float column = pos.x * 24.0 + seed_offset;
		vec2 lane = hash22(vec2(floor(column), 1.0));
		float phase = TIME * (0.14 + lane.x * 0.19) + lane.y;
		float head = fract(phase + 0.026 * sin(phase * 25.0)) * 1.38 - 0.13;
		float dx = abs(fract(column) - (0.2 + 0.6 * lane.x + 0.027 * sin(UV.y * 39.0 + lane.y * 15.0)));
		float dy = head - UV.y;
		float bead_tip = 1.0 - smoothstep(0.01, 0.09, length(vec2(dx, dy * 11.0)));
		float tail = (1.0 - smoothstep(0.0, 0.052, dx)) * step(0.0, dy) * (1.0 - smoothstep(0.0, 0.41, dy));
		drops += bead_tip * 0.9 + tail * 0.21;
	}
	// At high magnification the near glass is out of focus.
	float clear = smoothstep(1.7, 3.1, PROJECTION_MATRIX[1][1]);
	ALBEDO = mix(vec3(0.105, 0.145, 0.16), vec3(0.41, 0.47, 0.52), clamp(drops, 0.0, 1.0));
	ALPHA = min(0.47, pane + 0.42 * drops) * (1.0 - clear);
}
