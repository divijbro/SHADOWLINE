shader_type spatial;
// Cheap light shaft used when volumetric fog is off.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.8, 0.5);
uniform float strength = 0.12;

void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 2.2);
	float along = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.7);
	ALBEDO = color * strength * edge * along * smoothstep(0.4, 2.5, -VERTEX.z);
}
