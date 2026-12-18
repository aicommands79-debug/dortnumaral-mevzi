shader_type spatial;
render_mode cull_disabled, diffuse_burley;

varying vec3 skin_position;

float grain(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 x = fract(sin(vec4(
		dot(cell, vec3(127.1, 311.7, 74.7)),
		dot(cell + vec3(0, 1, 0), vec3(127.1, 311.7, 74.7)),
		dot(cell + vec3(0, 0, 1), vec3(127.1, 311.7, 74.7)),
		dot(cell + vec3(0, 1, 1), vec3(127.1, 311.7, 74.7))
	)) * 43758.5453);
	vec4 next_x = fract(sin(vec4(
		dot(cell + vec3(1, 0, 0), vec3(127.1, 311.7, 74.7)),
		dot(cell + vec3(1, 1, 0), vec3(127.1, 311.7, 74.7)),
		dot(cell + vec3(1, 0, 1), vec3(127.1, 311.7, 74.7)),
		dot(cell + vec3(1, 1, 1), vec3(127.1, 311.7, 74.7))
	)) * 43758.5453);
	vec4 joined = mix(x, next_x, f.x);
	return mix(mix(joined.x, joined.y, f.y), mix(joined.z, joined.w, f.y), f.z);
}

void vertex() {
	skin_position = VERTEX;
}

void fragment() {
	float patch = grain(skin_position * vec3(18.0, 8.0, 19.0));
	float striation = grain(skin_position * vec3(76.0, 23.0, 72.0));
	float crevice = smoothstep(0.18, 0.47, patch);
	float shine = smoothstep(0.44, 0.87, patch + striation * 0.22);
	ALBEDO = COLOR.rgb * mix(0.42, 1.14, crevice) * mix(0.66, 1.14, striation);
	ROUGHNESS = mix(0.93, 0.51, shine);
	SPECULAR = mix(0.20, 0.38, shine);
	EMISSION = COLOR.rgb * COLOR.a * 1.5;
}
