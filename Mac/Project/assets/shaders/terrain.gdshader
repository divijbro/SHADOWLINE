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

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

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
	vec3 sn = mix(texture(snow_n, wpos.xz * 0.16).rgb, texture(snow_n, wpos.xz * mat2(vec2(0.52, 0.10), vec2(-0.14, 1.05))).rgb, 0.42);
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
	NORMAL_MAP_DEPTH = mix(mix(0.62, 0.8, path), 1.3, rocky);
	ROUGHNESS = mix(rough, 0.88, rocky);
	SPECULAR = 0.35;
	float snowy = (1.0 - path) * (1.0 - rocky);
	// Packed snow lets a little cold light through, which keeps the shaded side of drifts blue.
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.90, 0.97, 1.07), snowy * (1.0 - m.b * 0.6));
	// Single crystals catch the light as the view moves. Faded out before they turn to shimmer.
	float near = smoothstep(11.0, 2.0, length(VERTEX));
	if (snowy * near > 0.02) {
		vec3 cell = floor(vec3(wpos.xz * 85.0, 7.0));
		vec3 turn = floor(INV_VIEW_MATRIX[3].xyz * 3.0 + wpos * 1.5);
		float flake = step(0.9965, hash(cell)) * step(0.45, hash(cell + turn));
		ROUGHNESS = mix(ROUGHNESS, 0.16, flake * snowy * near);
		SPECULAR = mix(SPECULAR, 1.0, flake * snowy * near);
	}
}
