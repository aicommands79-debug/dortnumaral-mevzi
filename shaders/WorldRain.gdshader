shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

varying float strength;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float fall = 5.3 + INSTANCE_CUSTOM.x * 2.5;
	float offset = mod(origin.y - TIME * fall, 7.0) - 0.09;
	// The top of the sheet stays above the poles. Angle varies with the gust.
	float gust = 0.072 + 0.04 * sin(TIME * 0.75 + origin.z * 0.38);
	vec3 position = vec3(origin.x + gust * (3.5 - offset), offset, origin.z);
	float range_m = distance(position, CAMERA_POSITION_WORLD);
	vec3 side = INV_VIEW_MATRIX[0].xyz;
	vec3 line = vec3(-gust, 1.0, 0.0) * (0.75 + INSTANCE_CUSTOM.y * 0.5);
	position += side * VERTEX.x * clamp(range_m * 0.39, 0.8, 4.0) + line * VERTEX.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(position, 1.0);
	strength = smoothstep(0.58, 2.5, range_m) * (1.0 - smoothstep(5.0, 17.0, range_m));
	strength *= (0.07 + 0.15 * INSTANCE_CUSTOM.z) * smoothstep(0.0, 0.35, offset);
}

void fragment() {
	ALBEDO = vec3(0.24, 0.33, 0.39);
	ALPHA = strength * (1.0 - smoothstep(0.0, 1.0, length(2.0 * UV - 1.0)));
}
