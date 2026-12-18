shader_type canvas_item;
render_mode unshaded;

uniform int state = 0;
uniform float disturbance : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV - vec2(0.5);
	vec2 image_uv = 0.5 + p * (1.0 + dot(p, p) * 0.13);
	float rnd = fract(sin(dot(floor(UV * vec2(360.0, 220.0)), vec2(127.1, 311.7)) + floor(TIME * 26.0)) * 43758.545);
	float band = exp(-pow((fract(UV.y - TIME * 0.22) - 0.5) * 5.0, 2.0));
	float jitter = (rnd - 0.5) * band * (0.11 * float(state == 3) * intensity + disturbance * 0.24);
	vec3 image = texture(TEXTURE, image_uv + vec2(jitter, 0.0)).rgb;
	image = pow(max(image, vec3(0.0)), vec3(0.82));
	float light = dot(image, vec3(0.27, 0.64, 0.09));
	vec3 color = mix(image, vec3(light * 0.71, light * 0.89, light), 0.60);
	color += vec3(0.01, 0.019, 0.024) + rnd * 0.023;
	if (state == 1) {
		color = vec3(0.006, 0.008, 0.009);
	} else if (state == 2) {
		color = vec3(0.008, 0.009, 0.010) + rnd * 0.010;
	} else if (state == 3) {
		color = mix(color, vec3(rnd) * 0.63, (0.28 + band * 0.41) * intensity);
	}
	color *= 1.0 - disturbance * (0.19 + 0.35 * band);
	color += disturbance * band * vec3(0.055, 0.083, 0.072);
	if (image_uv.x < 0.0 || image_uv.x > 1.0 || image_uv.y < 0.0 || image_uv.y > 1.0) {
		color = vec3(0.002, 0.004, 0.004);
	}
	float scan = 0.87 + 0.13 * cos(FRAGCOORD.y * 2.0);
	COLOR = vec4(color * scan * (1.0 - 0.65 * smoothstep(0.36, 0.75, length(p))), 1.0);
}
