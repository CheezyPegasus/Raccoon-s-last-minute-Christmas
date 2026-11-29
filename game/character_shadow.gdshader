shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;

void fragment() {
	ALBEDO = vec3(0.12, 0.075, 0.05);
	ALPHA = 0.37 * (1.0 - smoothstep(0.0, 0.50, length(UV - vec2(0.5))));
}
