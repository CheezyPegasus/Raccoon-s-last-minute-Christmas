shader_type spatial;
render_mode cull_disabled;

uniform vec3 shadow_coat : source_color = vec3(0.22, 0.19, 0.17);
uniform vec3 sable_coat : source_color = vec3(0.41, 0.35, 0.29);
uniform vec3 silver_tip : source_color = vec3(0.56, 0.48, 0.39);

float variation(vec2 cell) {
	return fract(sin(dot(cell, vec2(73.71, 161.83))) * 16384.718);
}

float locks(vec2 uv) {
	vec2 warped = vec2(uv.x + 0.018 * sin(uv.y * 8.1), uv.y);
	vec2 strand = warped * vec2(104.0, 8.0);
	float strand_tone = variation(vec2(floor(strand.x), 0.0));
	strand.y += 2.6 * strand_tone;
	float break_up = variation(floor(strand));
	float tip = smoothstep(0.57, 0.89, fract(strand.y));
	return 0.46 * strand_tone + 0.26 * break_up + 0.28 * tip;
}

void fragment() {
	float grain = locks(UV);
	float mottled = sin(UV.x * 28.3 + UV.y * 10.4) * 0.09;
	ALBEDO = mix(shadow_coat, sable_coat, clamp(grain + mottled, 0.0, 0.91));
	ALBEDO = mix(ALBEDO, silver_tip, smoothstep(0.70, 0.98, grain) * 0.42);
	ROUGHNESS = 0.97;
}
