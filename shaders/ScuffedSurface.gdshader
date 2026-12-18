shader_type spatial;

uniform vec4 finish : source_color = vec4(0.26, 0.30, 0.25, 1.0);
uniform vec4 exposed : source_color = vec4(0.16, 0.17, 0.14, 1.0);
uniform float scale_grain = 9.0;
uniform float roughness = 0.8;
uniform float metallic = 0.0;

varying vec3 world_position;

float hash(vec3 cell) {
	cell = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	cell += dot(cell, cell.yxz + 33.33);
	return fract((cell.x + cell.y) * cell.z);
}

float noise_value(vec3 position) {
	vec3 cell = floor(position);
	vec3 frac = fract(position);
	frac = frac * frac * (3.0 - 2.0 * frac);
	return mix(
		mix(mix(hash(cell), hash(cell + vec3(1, 0, 0)), frac.x),
			mix(hash(cell + vec3(0, 1, 0)), hash(cell + vec3(1, 1, 0)), frac.x), frac.y),
		mix(mix(hash(cell + vec3(0, 0, 1)), hash(cell + vec3(1, 0, 1)), frac.x),
			mix(hash(cell + vec3(0, 1, 1)), hash(cell + vec3(1, 1, 1)), frac.x), frac.y), frac.z);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 grain_position = world_position * scale_grain;
	float broad = noise_value(grain_position * vec3(1.0, 0.45, 1.0));
	vec3 micro_position = grain_position * 22.0;
	float micro_footprint = length(fwidth(micro_position));
	float micro_fade = 1.0 - smoothstep(0.25, 1.0, micro_footprint);
	float speckle = (noise_value(micro_position) - 0.5) * 0.16 * micro_fade;
	ALBEDO = mix(finish.rgb, exposed.rgb, smoothstep(0.22, 0.82, broad + speckle));
	ROUGHNESS = roughness;
	METALLIC = metallic;
}
