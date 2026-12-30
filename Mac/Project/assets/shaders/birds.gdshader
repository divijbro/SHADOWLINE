shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A small flock circling far overhead: two triangles a bird, flown here.
uniform vec3 color : source_color = vec3(0.05);
uniform float clock = 0.0;
uniform float awake = 1.0;

void vertex() {
	vec4 r = CUSTOM0;
	float a = clock * (0.075 + r.x * 0.012) + r.y * 1.1 + floor(r.w * 3.0) * 2.1;
	float wide = 46.0 + r.z * 14.0 + sin(clock * 0.05 + r.w * 6.0) * 9.0;
	vec3 at = vec3(cos(a) * wide, 30.0 + r.x * 9.0 + sin(clock * 0.21 + r.y * 9.0) * 3.0, sin(a) * wide);
	vec3 ahead = vec3(-sin(a), 0.0, cos(a));
	vec3 side = vec3(cos(a), 0.0, sin(a));
	float beat = sin(clock * 9.0 + r.y * 40.0) * smoothstep(-0.2, 0.5, sin(clock * 0.6 + r.z * 20.0));
	VERTEX = at + ahead * VERTEX.z + side * VERTEX.x + vec3(0.0, abs(VERTEX.x) * beat * 0.7, 0.0);
	VERTEX *= step(0.5, awake);
}

void fragment() {
	ALBEDO = color;
}
