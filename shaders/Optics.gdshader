shader_type canvas_item;
render_mode unshaded;

uniform float panic = 0.0;
uniform float binoculars = 0.0;
uniform float flash = 0.0;
uniform float shock = 0.0;
uniform float shock_side = 1.0;
uniform sampler2D scene_image : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float falloff = smoothstep(0.31, 1.27, length(p));
	float left_lens = length((p + vec2(0.24, 0.0)) / vec2(0.56, 0.77));
	float right_lens = length((p - vec2(0.24, 0.0)) / vec2(0.56, 0.77));
	float optic = smoothstep(0.97, 1.025, min(left_lens, right_lens));
	float heartbeat = pow(max(0.0, sin(TIME * (7.0 + panic * 8.0))), 6.0);
	float edge = falloff * (0.18 + panic * (0.50 + heartbeat * 0.23));
	float border = max(edge, optic * binoculars * 0.99);
	vec3 undertone = vec3(0.026 + panic * 0.065, 0.009, 0.014);
	float grain = fract(sin(dot(floor(FRAGCOORD.xy), vec2(41.7, 289.1)) + floor(TIME * 18.0)) * 7841.415);
	vec2 offset = vec2(shock_side * 0.023 * cos(TIME * 33.0), sin(TIME * 46.0) * 0.008) * shock * shock;
	vec3 scene = texture(scene_image, SCREEN_UV + offset).rgb;
	float shadow = 1.0 - smoothstep(0.04, 0.56, dot(scene, vec3(0.23, 0.68, 0.09)));
	scene *= mix(vec3(0.79, 0.88, 0.89), vec3(1.0, 0.98, 0.94), 1.0 - shadow);
	float scrape = smoothstep(0.23, 1.04, p.x * shock_side);
	scene = mix(scene, undertone, max(border, shock * scrape * 0.72));
	scene += (grain - 0.5) * (0.022 + 0.049 * shock) + flash * vec3(0.11, 0.062, 0.038);
	COLOR = vec4(max(vec3(0.0), scene), 1.0);
}
