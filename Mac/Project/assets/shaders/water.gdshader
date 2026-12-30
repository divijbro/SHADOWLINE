shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform sampler2D noise_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.03, 0.035);
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 a = texture(noise_n, wpos.xz * 0.11 + vec2(TIME * 0.018, TIME * 0.011)).rgb;
	vec3 b = texture(noise_n, wpos.zx * 0.23 - vec2(TIME * 0.021, TIME * 0.014)).rgb;
	NORMAL_MAP = (a + b) * 0.5;
	NORMAL_MAP_DEPTH = 0.55;
	ALBEDO = deep;
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = mix(0.72, 0.97, f);
}
