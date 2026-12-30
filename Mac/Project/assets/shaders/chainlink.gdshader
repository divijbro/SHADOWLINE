shader_type spatial;
render_mode cull_disabled, shadows_disabled;

void fragment() {
	// Diamond mesh drawn analytically, faded to a constant tone before it can alias.
	vec2 p = UV * 11.0;
	vec2 q = abs(fract(vec2(p.x + p.y, p.x - p.y) * 0.5) - 0.5);
	float w = fwidth(p.x) * 0.7 + 0.0001;
	float d = min(q.x, q.y);
	float line = 1.0 - smoothstep(0.035, 0.035 + w, d);
	ALBEDO = vec3(0.34, 0.36, 0.38);
	METALLIC = 0.7;
	ROUGHNESS = 0.5;
	ALPHA = mix(line, 0.16, smoothstep(0.25, 0.7, w));
}
