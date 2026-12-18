shader_type canvas_item;
render_mode unshaded;

uniform float tension : hint_range(0.0, 1.0) = 0.0;
uniform float inside_locker : hint_range(0.0, 1.0) = 0.0;
uniform float motion_strength : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 centered = UV - 0.5;
	float rings = smoothstep(0.24, 0.67, length(centered));
	float blink = 0.12 + motion_strength * 0.08 * sin(TIME * 10.0);
	float gutter = smoothstep(0.09, 0.32, abs(centered.x)) * inside_locker;
	float opacity = clamp(rings * (0.37 + tension * 0.43 + tension * blink) + 0.56 * gutter, 0.0, 0.98);
	COLOR = vec4(tension * 0.10 * rings, 0.009, 0.012, opacity);
}
