shader_type spatial;

uniform bool forearm = false;
uniform vec3 upper_direction = vec3(0.0,-1.0,0.0);
uniform vec3 chestnut : source_color = vec3(.49, .33, .25);
uniform vec3 cocoa : source_color = vec3(.30, .18, .145);
uniform vec3 warm_tip : source_color = vec3(.76, .56, .42);

varying vec3 model_point;

void vertex() {
	model_point = VERTEX;
	if (forearm && VERTEX.y < -.5) {
		float blend = smoothstep(0.0,.4,-.5-VERTEX.y);
		vec3 down = vec3(0.0,-1.0,0.0);
		vec3 tangent = normalize(mix(down,upper_direction,blend));
		vec3 across = normalize(vec3(1.0,0.0,0.0)-tangent*tangent.x);
		vec3 outwards = cross(tangent,across);
		vec3 center = vec3(0.0,-.5,0.0) + mix(down,upper_direction,blend)*(abs(VERTEX.y+.5));
		VERTEX = center + VERTEX.x*across + VERTEX.z*outwards;
		NORMAL = normalize(NORMAL.x*across - NORMAL.y*tangent + NORMAL.z*outwards);
	}
}

float grain(vec2 cell) {
	return fract(sin(dot(cell,vec2(77.23,151.7)))*14321.173);
}

void fragment() {
	vec2 stroke = forearm ? UV * vec2(138.0, 26.0) : vec2(model_point.x,model_point.z) * vec2(560.0,94.0);
	float offset = grain(vec2(floor(stroke.x), 0.0));
	stroke.y += offset * 6.7;
	float texture_tone = mix(grain(floor(stroke)),grain(floor(stroke)+vec2(0.0,1.0)),smoothstep(.19,.82,fract(stroke.y)));
	float tone = forearm ? smoothstep(-.14,.48,model_point.y) : 1.0-smoothstep(-.14,.22,model_point.z);
	vec3 coat = mix(chestnut,cocoa,forearm ? .09+tone*.24 : .27+tone*.73);
	float glint = texture_tone*.15 + max(0.0,sin(stroke.x*.14 + sin(stroke.y*.45)))*.06;
	ALBEDO = mix(coat,warm_tip,glint*(forearm ? 1.0 : (1.0-tone*.68)));
	ROUGHNESS = .91;
	SPECULAR = .27;
}
