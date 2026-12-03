shader_type spatial;

uniform vec4 pigment_0 : source_color;
uniform vec4 pigment_1 : source_color;
uniform vec4 pigment_2 : source_color;
uniform vec4 pigment_3 : source_color;
uniform float stripe_count = 3.0;
uniform float lane_spacing = 0.53;
uniform bool brush_loaded = false;
uniform float paint_progress = 0.0;

varying vec3 sphere_point;

void vertex() {
	sphere_point = VERTEX / 0.55;
}

void fragment() {
	// Latitude along the bauble as seen from the tilted workbench camera.
	float vertical = dot(sphere_point, vec3(0.0, -0.54, 0.84));
	float width = sqrt(max(0.0, 1.0 - vertical * vertical));
	float wave = sin(vertical * 8.0) * 0.09;
	float divisions = (0.5 + 0.5 * (sphere_point.x / max(width, 0.001) - wave)) * stripe_count;
	float band = floor(clamp(divisions, 0.0, stripe_count - 0.001));
	vec3 pigment = pigment_0.rgb;
	if (band >= 1.0) { pigment = pigment_1.rgb; }
	if (band >= 2.0) { pigment = pigment_2.rgb; }
	if (band >= 3.0) { pigment = pigment_3.rgb; }

	float fraction = paint_progress - band;
	float front = clamp((vertical + 0.82) / 1.64, 0.0, 1.0);
	float coverage = fraction >= 1.0 ? 1.0 : (
		fraction <= 0.0 ? 0.0 : 1.0 - smoothstep(fraction - 0.02, fraction + 0.02, front));
	float boundary = round(divisions);
	float edge = abs(divisions - boundary) * width * 2.0 / stripe_count;
	float seam = (boundary > 0.0 && boundary < stripe_count)
		? 1.0 - smoothstep(0.005, 0.018, edge) : 0.0;
	float dashes = step(0.42, fract((vertical + 1.0) * 10.0));
	vec3 ceramic = mix(vec3(0.90, 0.84, 0.72), vec3(0.65, 0.52, 0.35), seam * dashes * 0.65);
	ALBEDO = mix(ceramic, mix(pigment, vec3(0.93, 0.73, 0.36), seam * 0.8), coverage);
	ROUGHNESS = mix(0.66, 0.29, coverage);

	// One downward chevron marks the live lane, including a resumed stroke.
	float active_band = floor(paint_progress);
	float arrow_x = (active_band - (stripe_count - 1.0) * 0.5) * lane_spacing;
	float arrow_y = min(0.63, -0.68 + fract(paint_progress) * 1.48);
	vec2 marker = vec2(sphere_point.x - arrow_x, vertical - arrow_y);
	float arms = 1.0 - smoothstep(0.014, 0.027, abs(marker.y - 0.045 + abs(marker.x)));
	float arrow = arms * (1.0 - smoothstep(0.068, 0.086, abs(marker.x)));
	float facing_camera = step(0.0, dot(sphere_point, vec3(0.0, 0.84, 0.54)));
	if (brush_loaded && active_band < stripe_count) {
		float ink = arrow * facing_camera;
		ALBEDO = mix(ALBEDO, vec3(0.88, 0.60, 0.27), ink);
		EMISSION = vec3(0.32, 0.19, 0.05) * ink;
	}
}
