shader_type canvas_item;
render_mode unshaded;

// The scribe peers through three concentric pupils. The captive peers through
// the locker vanes. The art stays still and farther away in reduced mode.
uniform bool scribe;
uniform bool locker;
uniform bool reduced;
uniform float age : hint_range(0.0, 1.0);

float salt(vec2 v) {
	vec3 p = fract(v.xyx * vec3(.1031, .103, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 v) {
	vec2 p = floor(v);
	vec2 f = smoothstep(vec2(.0), vec2(1.), fract(v));
	return mix(mix(salt(p), salt(p + vec2(1., .0)), f.x),
		mix(salt(p + vec2(.0, 1.)), salt(p + vec2(1.)), f.x), f.y);
}

float ring(float r, float radius, float width) {
	return 1. - smoothstep(width * .72, width, abs(r - radius));
}

float iris(vec2 v, float t) {
	float r = length(v);
	float band = .62 + .32 * noise(vec2(atan(v.y, v.x) * 49., r * 4.));
	float pupil = smoothstep(.24 + .07 * sin(t * 12.), .32 + .07 * sin(t * 12.), r);
	float gleam = 1. - smoothstep(.06, .14, length(v + vec2(.24, .19)));
	return pupil * band * (1. - smoothstep(.59, .85, r)) + gleam
		+ .78 * ring(r, .63, .044) + .38 * ring(r, .92, .027);
}

void fragment() {
	float t = reduced ? .0 : age;
	float frame = floor(t * 19.);
	float grain = salt(floor(FRAGCOORD.xy) + frame);
	vec2 p = (UV - .5) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.) * 2.;
	p *= reduced ? 1.42 : .87 + .72 * exp(-13. * t);
	p.x += .074 * p.y + .018 * sin(t * 52.);
	p.y += .052 * p.x + .026 * sin(t * 29.);
	if (scribe && !reduced) {
		float streak = salt(vec2(floor(FRAGCOORD.y * .21), frame));
		p.x += (streak - .5) * step(.87, streak) * .047;
	}
	float ash = noise(p * 14.);
	float fine = noise(p * 48.);
	float flakes = noise(p * 102.);
	p += .018 * (ash - .5) + .007 * (fine - .5);
	vec2 q = vec2(abs(p.x), p.y);
	float brow = length((q - vec2(.39, -.44 + .13 * q.x)) / vec2(.4, .14));
	float cheek = length((q - vec2(.58, .012)) / vec2(.26, .21));
	float bridge = length((q - vec2(.0, -.07)) / vec2(.096, .32));
	float bone = length((q + vec2(.0, .12)) / vec2(.79 - .28 * smoothstep(.13, 1., q.y), 1.29));
	float cavity = length((q - vec2(.065, .073)) / vec2(.071, .107));
	float structure = .21 + .27 * ash + .22 * fine + .17 * flakes;
	structure *= .16 + .93 * exp(-brow * brow) + .72 * exp(-cheek * cheek) + .55 * exp(-bridge * bridge);
	structure *= (1. - smoothstep(.65, 1.04, bone)) * smoothstep(.57, 1.2, cavity);
	vec2 socket = q - vec2(.339, -.16 - q.x * .085);
	float orbit = length(socket / vec2(.256, .213));
	float lid = smoothstep(-.078, -.061, socket.y + .34 * socket.x);
	float light = iris(socket / vec2(.148, .15), t) * lid;
	if (scribe) {
		vec2 third = p - vec2(.0, -.595);
		light += iris(third / .139, t);
		orbit = min(orbit, length(third / vec2(.23, .21)));
	}
	structure *= smoothstep(.67, 1.25, orbit) + .14 * ring(orbit, 1.23, .073);
	float gutter = noise(vec2(p.x * 113., p.y * 4.));
	structure *= 1. - .73 * smoothstep(.4, .72, gutter) * smoothstep(-.18, .0, q.y);
	// Splintered vertical teeth grow out of a deep curved slit.
	float seam = q.y - (.38 - .49 * q.x * q.x + p.x * .075);
	float gape = .078 + .131 * t + (locker ? .055 : .0);
	float lip = min(.54 - q.x, gape - abs(seam));
	float fang = p.x * 20. + .56 * sin(p.y * 9. + ash);
	float enamel = smoothstep(.06, .1, abs(seam) + .071 * salt(vec2(floor(fang), 1.)));
	enamel *= smoothstep(.0, .028, lip) * (1. - smoothstep(.05, .46, abs(fract(fang) - .5)));
	structure *= 1. - smoothstep(-.055, .0, lip);
	vec3 bone_tint = scribe ? vec3(.42, .57, .51) : vec3(.91, .75, .59);
	vec3 eye_tint = scribe ? vec3(.78, 1., .9) : vec3(1., .71, .44);
	vec3 result = bone_tint * structure + eye_tint * light + vec3(.51, .46, .37) * enamel * fine;
	result += .035 * grain;
	if (locker) {
		float slat = fract((p.y + .35 + p.x * .035) * 1.97);
		result *= .09 + .91 * smoothstep(.12, .18, slat);
		result += vec3(.18, .125, .09) * ring(slat, .118, .028) * fine;
	}
	if (scribe) {
		result *= .91 + .09 * sin(FRAGCOORD.y * 2.4);
		result += (grain - .5) * .10;
	}
	COLOR = vec4(result, COLOR.a);
}
