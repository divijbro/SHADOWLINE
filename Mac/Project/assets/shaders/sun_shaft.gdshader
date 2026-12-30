shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Light falling through a window. The far edge of each sheet (COLOR.r = 1) slides along the sun's direction.
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 color : source_color = vec3(0.0);
uniform float strength = 0.1;
uniform float clock = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying float along;
varying float show;
varying vec3 wpos;

void vertex() {
	along = COLOR.r;
	// Only on the side the sun is on, and only when it is high enough to reach the floor inside.
	vec3 inward = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
	float facing = -dot(inward, sun_dir);
	show = smoothstep(0.05, 0.45, facing);
	float len = min(3.4 / max(sun_dir.y, 0.22), 7.0);
	vec4 w = MODEL_MATRIX * vec4(VERTEX, 1.0);
	w.xyz -= sun_dir * len * along;
	wpos = w.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * w).xyz;
	if (show < 0.01) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float edge = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float dust = 0.55 + 0.9 * texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y) * 0.35 + vec2(clock * 0.012, clock * 0.007)).r * texture(noise_tex, vec2(wpos.z - wpos.x, wpos.y) * 0.9 - vec2(clock * 0.017)).g * 2.0;
	float face = mix(0.35, 1.0, abs(dot(normalize(NORMAL), VIEW)));
	ALBEDO = color * strength * show * edge * pow(clamp(1.0 - along, 0.0, 1.0), 1.3) * dust * face * smoothstep(0.3, 1.6, -VERTEX.z);
}
