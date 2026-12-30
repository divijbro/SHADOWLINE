shader_type spatial;
render_mode blend_mix, depth_draw_never;
// Painted floor lines, scuffed away by a noise mask so no two metres look the same.
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.80, 0.52, 0.09);
global uniform float baked_strength;
global uniform vec3 baked_origin;
global uniform vec3 baked_extent;
global uniform sampler3D baked_light : filter_linear, repeat_disable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(macro_tex, wpos.xz * 0.9).r * 0.55 + texture(macro_tex, wpos.xz * 3.7).g * 0.45;
	ALBEDO = color * (0.65 + a * 0.5);
	ALPHA = smoothstep(0.36, 0.54, a) * 0.85;
	ROUGHNESS = 0.6;
	EMISSION = texture(baked_light, (wpos - baked_origin + vec3(0.0, 0.7, 0.0)) / baked_extent).rgb * ALBEDO * baked_strength;
}
