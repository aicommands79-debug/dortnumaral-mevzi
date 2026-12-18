shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D feed : filter_linear_mipmap;
uniform int state = 0;
uniform float disturbance : hint_range(0.0, 1.0) = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float gain = 1.0;
uniform float channel_seed = 0.0;

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = UV - vec2(0.5);
	vec2 image_uv = 0.5 + p * (1.0 + dot(p, p) * 0.19);
	float band = exp(-pow((fract(UV.y - TIME * 0.13) - 0.5) * 5.0, 2.0));
	float row = noise(vec2(floor(image_uv.y * 180.0), floor(TIME * 21.0) + channel_seed));
	float jitter = (row - 0.5) * (0.04 + 0.12 * band) * (float(state == 3) * intensity + disturbance);
	float grain = noise(vec2(floor(image_uv.x * 260.0), floor(image_uv.y * 150.0) + floor(TIME * 22.0)));
	vec3 live = texture(feed, image_uv + vec2(jitter, 0.0)).rgb;
	live = pow(max(live, vec3(0.0)), vec3(2.2));
	float luma = dot(live, vec3(0.27, 0.64, 0.09));
	vec3 color = mix(live, vec3(luma * 0.59, luma * 0.79, luma), 0.64);
	color = color * gain + vec3(0.002, 0.004, 0.005) + grain * 0.005;
	if (state == 1) {
		color = vec3(0.002, 0.003, 0.003);
	} else if (state == 2) {
		color = vec3(0.003, 0.005, 0.005) + grain * 0.004;
	} else if (state == 3) {
		color = mix(color, vec3(grain * 0.51 + row * 0.16), (0.32 + band * 0.36) * intensity);
	}
	color *= 1.0 - disturbance * (0.19 + 0.35 * band);
	color += disturbance * band * vec3(0.055, 0.083, 0.072);
	float scan = 0.76 + 0.24 * sin(UV.y * 780.0);
	float edge = 1.0 - smoothstep(0.45, 0.69, length(p));
	float glass = (1.0 - smoothstep(0.38, 0.50, length(p - vec2(-0.24, -0.19)))) * 0.002;
	if (image_uv.x < 0.0 || image_uv.x > 1.0 || image_uv.y < 0.0 || image_uv.y > 1.0) {
		color = vec3(0.001);
	}
	ALBEDO = color * scan * edge + vec3(glass);
}
