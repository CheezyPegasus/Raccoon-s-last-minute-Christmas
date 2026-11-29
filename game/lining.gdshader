shader_type spatial;
render_mode cull_disabled;

uniform vec4 paper_ink : source_color = vec4(0.8, 0.7, 0.5, 1.0);
uniform bool guide = false;
varying vec2 paper_position;

float hash(vec2 point) {
	return fract(sin(dot(point, vec2(17.13, 97.73))) * 43758.545);
}

void vertex() {
	paper_position = VERTEX.xz;
}

void fragment() {
	vec2 p = paper_position;
	float fibers = hash(floor(p * vec2(700.0, 205.0)));
	float crease = abs(p.y - .14*p.x - sin(p.x*19.0)*.011);
	float emboss = .91 + .040 * fibers + .07 * exp(-crease*95.0);
	ALBEDO = paper_ink.rgb * (guide ? .57 : emboss);
	ROUGHNESS = .96;
}
