shader_type canvas_item;
render_mode unshaded;

// Distort the tube image only. The printed controls and telemetry stay steady.
uniform int state = 0;
uniform float instability : hint_range(0.0, 1.0);
uniform float energy : hint_range(0.0, 1.0) = 1.0;
uniform float surge : hint_range(0.0, 1.0);
uniform bool fault;
uniform bool reduced;

float grain(vec2 pixel) {
	vec3 p = fract(pixel.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	float t = reduced ? 0.0 : TIME;
	float drift = reduced ? 0.0 : 1.0;
	float drop = 1.0 - smoothstep(.02, .26, energy);
	float pulse = floor(t * 18.0);
	float noise = grain(floor(FRAGCOORD.xy) + pulse) - .5;
	float line = grain(vec2(floor(FRAGCOORD.y * .34), pulse)) - .5;
	float sweep = fract(SCREEN_UV.y + t * .14) - .5;
	float bar = exp(-sweep * sweep * 125.0);
	float loss = clamp(instability + float(state == 3) * .6 + drop * .14, .0, 1.0);
	float crackle = (fault ? .07 : .0) + loss;
	vec2 p = UV - .5;
	vec2 q = p * (.975 + .045 * dot(p, p));
	float tilt = sin(t * 1.27) * .0019 + sin(t * 3.6) * .0007;
	vec2 motion = vec2(sin(t * 1.35) + .22 * sin(t * 6.8), cos(t * 2.1));
	q += drift * (tilt * vec2(-p.y, p.x) + motion * (.0017 + .0018 * surge));
	q.x += drift * line * (.0006 + (.01 + bar * .056) * crackle);
	vec3 image = texture(TEXTURE, clamp(q + .5, vec2(.001), vec2(.999))).rgb;
	image = pow(max(image, vec3(.0)), vec3(.79));
	float luma = dot(image, vec3(.24, .65, .11));
	vec3 phosphor = mix(image, vec3(.78, 1.03, .90) * luma, .59);
	phosphor += vec3(.005, .017, .014);
	phosphor *= 1.0 - drop * .4 - .12 * crackle * bar;
	phosphor += vec3(.78, 1.0, .91) * (noise * (.048 + crackle * .29)
		+ line * crackle * .08 + bar * .011);
	phosphor *= .96 + .04 * sin(FRAGCOORD.y * 2.7);
	if (state == 1 || state == 2) {
		phosphor = vec3(.008, .017, .013) + noise * .014;
	}
	vec2 frame = SCREEN_UV - .5;
	float shade = 1.0 - smoothstep(.19, .74, length(frame)) * .52;
	shade *= 1.0 - smoothstep(.31, .5, abs(frame.y)) * .77;
	vec3 afterglow = vec3(.16, .029, .004) * surge * smoothstep(.27, .69, length(frame));
	COLOR = vec4(phosphor * shade + afterglow, 1.0);
}
