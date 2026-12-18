shader_type spatial;

uniform sampler2D surface_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface_arm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int surface_kind : hint_enum("Wall", "Floor", "Metal", "Wood") = 0;
uniform vec3 upper_tint : source_color = vec3(0.71, 0.68, 0.51);
uniform vec3 lower_tint : source_color = vec3(0.29, 0.41, 0.36);
uniform vec2 map_size = vec2(1.8);
uniform float bump_strength : hint_range(0.0, 2.0) = 0.75;
uniform float finish_strength : hint_range(0.0, 2.0) = 1.0;
varying vec3 point_in_world;
varying vec3 normal_in_world;

float hash21(vec2 cell) {
	vec3 seed = fract(vec3(cell.xyx) * 0.1031);
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float soft_noise(vec2 position) {
	vec2 cell = floor(position);
	vec2 weight = fract(position);
	weight = weight * weight * (3.0 - 2.0 * weight);
	return mix(
		mix(hash21(cell), hash21(cell + vec2(1, 0)), weight.x),
		mix(hash21(cell + vec2(0, 1)), hash21(cell + vec2(1, 1)), weight.x),
		weight.y
	);
}

void vertex() {
	point_in_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	normal_in_world = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 p = point_in_world;
	vec3 dominant = abs(normalize(normal_in_world));
	vec2 point = p.xz;
	if (dominant.x > dominant.y && dominant.x > dominant.z) {
		point = vec2(-p.z, p.y);
	} else if (dominant.z > dominant.y) {
		point = p.xy;
	}
	vec2 material_uv = point / map_size;
	vec3 scan = texture(surface_albedo, material_uv).rgb;
	vec3 arm = texture(surface_arm, material_uv).rgb;
	float scanned_value = dot(scan, vec3(0.24, 0.61, 0.15));
	vec3 color = scan * upper_tint;
	float roughness = arm.g * finish_strength;
	float metal = arm.b;
	if (surface_kind == 0) {
		float border = 1.095 + 0.011 * soft_noise(vec2(point.x * 36.0, 2.0));
		float paint_divide = smoothstep(border - 0.01, border + 0.003, p.y);
		float damp = soft_noise(vec2(point.x * 2.7, p.y * 0.34));
		float wear_zones = smoothstep(0.21, 0.84, soft_noise(material_uv * 0.78));
		vec3 secondary_wear = texture(surface_albedo, material_uv * 0.73 + vec2(0.32, 0.67)).rgb;
		scanned_value = mix(scanned_value, dot(secondary_wear, vec3(0.24, 0.61, 0.15)), wear_zones * 0.85);
		float floor_damp = mix(0.50, 1.0, smoothstep(0.01, 0.43 + damp * 0.62, p.y));
		float stains = smoothstep(0.48, 0.78, damp * soft_noise(point * vec2(0.8, 3.5)));
		vec3 pigment = mix(lower_tint, upper_tint, paint_divide);
		color = pigment * mix(0.33, 1.16, clamp(scanned_value * 1.42, 0.0, 1.0));
		color *= floor_damp * (1.0 - stains * 0.22);
		roughness = mix(0.52, 0.96, paint_divide * 0.5 + arm.g * 0.5);
		metal = 0.0;
	} else if (surface_kind == 1) {
		float patches = soft_noise(p.xz * 0.42) * 0.74 + soft_noise(p.xz * 2.0) * 0.26;
		float wet = smoothstep(0.56, 0.77, patches);
		color = mix(vec3(scanned_value), scan, 0.46) * upper_tint * mix(0.93, 0.51, wet);
		roughness = mix(clamp(arm.g * 0.85, 0.33, 0.86), 0.19, wet * 0.87);
		metal = 0.0;
	} else if (surface_kind == 2) {
		color = upper_tint * mix(0.34, 1.33, clamp(scanned_value * 1.6, 0.0, 1.0));
		roughness = clamp(arm.g * finish_strength, 0.27, 0.86);
		metal = clamp(arm.b * 0.52, 0.13, 0.56);
	} else {
		color = mix(vec3(scanned_value), scan, 0.63) * upper_tint;
		metal = 0.0;
	}
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metal;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.37;
	NORMAL_MAP = texture(surface_normal, material_uv).rgb;
	NORMAL_MAP_DEPTH = bump_strength;
	SPECULAR = 0.44;
}
