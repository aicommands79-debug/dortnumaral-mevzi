shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform float strength : hint_range(0.0, 1.0) = 0.4;
uniform float shift = 0.0;
varying vec3 silhouette_position;

void vertex() {
	silhouette_position = VERTEX;
	VERTEX.x += 0.021 * sin(VERTEX.y * 19.0 + shift * 4.0);
}

void fragment() {
	float edge = pow(clamp(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 1.6);
	float bands = sin(silhouette_position.y * 15.0 + silhouette_position.x * 21.0 - shift * 2.1);
	float tears = smoothstep(-0.81, 0.22, bands);
	ALBEDO = mix(vec3(0.014, 0.024, 0.028), COLOR.rgb * 0.41, edge * 0.76 + 0.10);
	ALPHA = clamp(strength * COLOR.a * (0.65 + edge * 0.37) * (0.54 + tears * 0.46), 0.0, 0.88);
}
