shader_type canvas_item;
render_mode unshaded;

uniform bool spider;
uniform bool reduced;
uniform float seed;
uniform float age;

float grit(vec2 v) {
	vec3 a = fract(v.xyx * vec3(.1031, .1030, .0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.), vec2(1.), fract(p));
	return mix(mix(grit(i), grit(i + vec2(1., 0.)), f.x),
		mix(grit(i + vec2(0., 1.)), grit(i + vec2(1.)), f.x), f.y);
}

float oval(vec2 p, vec2 center, vec2 scale) {
	return length((p - center) / scale);
}

float eye(vec2 v) {
	float r = length(v);
	float iris = .48 + .21 * noise(vec2(atan(v.y, v.x) * 38., r * 3.));
	float light = iris * smoothstep(.17, .31, r) * (1. - smoothstep(.46, .81, r));
	light += .9 * (1. - smoothstep(.08, .16, length(v + vec2(.28, .32))));
	return light;
}

void fragment() {
	float opacity = COLOR.a;
	float t = reduced ? 0. : age;
	float roll = seed * .317;
	vec2 p = (UV - .5) * vec2(3.0, 2.0);
	if (!reduced) {
		p *= .94 - .15 * (1. - exp(-10. * t));
		p.x += .021 * sin(95. * t) + .09 * p.y * cos(roll);
		p.y += .029 * sin(53. * t);
	} else {
		p *= 1.25;
	}
	float grain = grit(floor(FRAGCOORD.xy) + floor(t * 17.));
	float coarse = noise(9. * p + roll);
	float fine = noise(46. * p + roll);
	p += .03 * (coarse - .5) + .009 * (fine - .5);
	vec2 q = vec2(abs(p.x), p.y);
	q.y += p.x * .09 * sin(roll);
	float skull = oval(q, vec2(.0, -.16), vec2(.9 - .3 * smoothstep(.12, .9, q.y), 1.54));
	float sockets = oval(q, vec2(.43, -.24 - q.x * .15), vec2(.36, .275));
	float cheek = oval(q, vec2(.69, .01), vec2(.26, .20));
	float brow = oval(q, vec2(.38, -.62), vec2(.43, .14));
	float bridge = oval(q, vec2(.0, -.07), vec2(.12, .34));
	float nose = oval(q, vec2(.082, .115 - q.x * .31), vec2(.065, .112));
	float bone = .4 + .3 * coarse + .22 * fine;
	bone += .22 * exp(-cheek * cheek) + .17 * exp(-brow * brow) + .17 * exp(-bridge * bridge);
	bone *= 1. - .86 * smoothstep(.49, .99, skull);
	bone *= smoothstep(.54, 1.4, nose);
	bone *= smoothstep(.77, 1.53, sockets) * (.89 + .11 * cos(sockets * 37. + coarse * 8.));
	float streak = noise(vec2(q.x * 75., q.y * 4.));
	bone *= 1. - .8 * smoothstep(.53, .84, streak) * smoothstep(.11, .23, q.x) * smoothstep(-.2, -.06, q.y);
	float gleam = eye((q - vec2(.44, -.297)) / vec2(.194, .215));
	if (spider) {
		float extra = oval(q, vec2(.205, -.604), vec2(.139, .122));
		float outer = oval(q, vec2(.665, -.587), vec2(.112, .117));
		bone *= .69 * smoothstep(.83, 1.5, min(extra, outer));
		gleam += eye((q - vec2(.205, -.604)) / .12) + eye((q - vec2(.665, -.587)) / .103);
	}
	// Teeth follow two asymmetric arcs, with empty sockets on the broken jaw.
	float top = .314 - .38 * q.x * q.x + .045 * p.x;
	float bottom = .866 - 1.31 * q.x * q.x;
	float inside = min(q.y - top, bottom - q.y);
	float mouth = min(inside, .606 - q.x);
	bone *= 1. - smoothstep(-.081, .003, mouth);
	vec2 cell = vec2(p.x * 12. + .3 * sin(q.y * 6.), step(q.y - top, bottom - q.y));
	float root = grit(floor(cell) + roll);
	float span = spider ? .275 : .18;
	float tooth = max(0., span * (.39 + .74 * root) - inside);
	float width = abs(fract(cell.x) - .5);
	float enamel = smoothstep(.0, .021, tooth - width * width * .65)
		* smoothstep(.0, .038, mouth) * (.53 + .31 * fine) * smoothstep(.13, .24, root);
	enamel *= (1. - smoothstep(.17, .49, width)) * (.52 + .48 * coarse);
	enamel += .3 * (1. - smoothstep(.11, .23, abs(fract(cell.x) - .36))) * enamel;
	vec3 flesh = mix(vec3(.4, .48, .43), vec3(.95, .81, .66), coarse);
	flesh = mix(flesh, vec3(.49, .16, .094), smoothstep(-.14, .0, mouth));
	vec3 albedo = bone * flesh + vec3(1., .91, .67) * enamel + vec3(.83, 1., .9) * gleam;
	albedo *= 1. - smoothstep(.88, 1.08, skull);
	albedo += .115 * (grain - .46);
	albedo *= .89 + .11 * sin(FRAGCOORD.y * 2.);
	if (reduced) {
		albedo *= .45;
	}
	COLOR = vec4(albedo, opacity);
}
