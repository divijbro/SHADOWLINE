shader_type spatial;
// Snow, rock and trodden ground blended by slope, height noise and a painted path mask (COLOR.r).
uniform sampler2D snow_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 m = texture(macro_tex, wpos.xz * 0.021).rgb;
	vec3 m2 = texture(macro_tex, wpos.xz * 0.17).rgb;
	vec2 rv = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
	vec3 ra = mix(texture(rock_a, rv * 0.045).rgb, texture(rock_a, rv * 0.19).rgb, 0.4) * (0.7 + m.r * 0.6);
	vec3 rn = mix(texture(rock_n, rv * 0.045).rgb, texture(rock_n, rv * 0.19).rgb, 0.45);
	vec3 sa = texture(snow_a, wpos.xz * 0.16).rgb * (0.88 + m.g * 0.2);
	vec3 sn = texture(snow_n, wpos.xz * 0.16).rgb;
	vec3 ga = texture(ground_a, wpos.xz * 0.27).rgb;
	vec3 gn = texture(ground_n, wpos.xz * 0.27).rgb;
	float gr = texture(ground_orm, wpos.xz * 0.27).g;
	float rocky = 1.0 - smoothstep(0.60, 0.80, wnrm.y + (m2.r - 0.5) * 0.32);
	float path = smoothstep(0.35, 0.62, COLOR.r + (m2.g - 0.5) * 0.55 + (m2.r - 0.5) * 0.3);
	vec3 alb = mix(sa, ga, path);
	vec3 nm = mix(sn, gn, path);
	float rough = mix(0.74, gr, path);
	ALBEDO = mix(alb, ra, rocky);
	NORMAL_MAP = mix(nm, rn, rocky);
	NORMAL_MAP_DEPTH = mix(mix(0.32, 0.8, path), 1.3, rocky);
	ROUGHNESS = mix(rough, 0.88, rocky);
	SPECULAR = 0.35;
}
