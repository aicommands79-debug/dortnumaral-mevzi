shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent;
uniform float voltage : hint_range(0.0, 1.0) = 1.0;
uniform float surge : hint_range(0.0, 1.0);
uniform bool reduced;
uniform bool fault;

float speck(vec2 v) {
	vec3 p = fract(v.xyx * vec3(.1031, .103, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec2 p = UV * extent;
	vec2 edges = min(p, extent - p);
	float rim = smoothstep(1., 7., min(edges.x, edges.y));
	float grit = speck(floor(p));
	float run = speck(vec2(floor(p.x * .22), 1.));
	float drip = 1. - smoothstep(0., 170. * run + 1., p.y);
	float rust = smoothstep(.72, .98, run) * drip;
	float v = length((UV - vec2(.62, .29)) * vec2(.92, 1.24));
	float t = reduced ? 0. : TIME;
	float brownout = 1. - smoothstep(.0, .32, voltage);
	float hum = (.5 + .5 * sin(t * 2.1)) * (.025 + .07 * brownout);
	float stripes = .021 * (1. + sin(FRAGCOORD.y * 2.2));
	float falloff = .13 * smoothstep(.37, .88, v);
	float scuff = step(.994, speck(floor(vec2(p.x + p.y * .35, p.y * .02)))) * step(.35, grit);
	float alpha = hum + falloff + stripes + .034 * grit + .09 * scuff + .26 * rust;
	vec3 pigment = mix(vec3(.018, .051, .043), vec3(.25, .072, .015), rust);
	pigment = mix(pigment, vec3(.72, .72, .61), scuff);
	vec2 lamp = (p - vec2(407., 584.)) / vec2(180., 54.);
	float halo = fault ? .16 * exp(-dot(lamp, lamp)) : .0;
	float warning = halo + .13 * surge * falloff * 4.;
	pigment = mix(pigment, vec3(.92, .21, .04), warning * 4.);
	COLOR = vec4(pigment, rim * min(.45, alpha + warning));
}
