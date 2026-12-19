shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// The same air mass drifts through every sheet. Sample in world space so
// changes of camera never reset its position or direction.
uniform vec4 tint : source_color = vec4(0.43, 0.56, 0.59, 1.0);
uniform float density : hint_range(0.0, 0.5) = 0.24;
uniform float speed : hint_range(0.0, 1.0) = 0.31;
varying vec3 world_at;

float hash21(vec2 p) {
	vec3 p3 = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float field(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float age = TIME * speed;
	vec2 wind = vec2(age, -age * 0.32);
	vec2 coord = (world_at.xz - wind) * 0.22 + world_at.y * vec2(0.09, 0.66);
	float roll = field(coord);
	float fibres = field(coord * 2.9 + vec2(0.0, world_at.y * 2.4 - age * 0.24));
	float height = UV.y + (roll - 0.5) * 0.27;
	float bank = smoothstep(0.11, 0.74, height) * (1.0 - smoothstep(0.76, 1.0, UV.y));
	float edge = smoothstep(0.0, 0.25, min(UV.x, 1.0 - UV.x));
	float distance_to_sheet = length(VERTEX);
	float fade = smoothstep(2.4, 6.0, distance_to_sheet)
			* (1.0 - smoothstep(25.0, 45.0, distance_to_sheet));
	ALBEDO = tint.rgb * (0.48 + 0.35 * fibres);
	ALPHA = density * bank * edge * fade * smoothstep(0.12, 0.97, 0.71 * roll + 0.29 * fibres);
}
