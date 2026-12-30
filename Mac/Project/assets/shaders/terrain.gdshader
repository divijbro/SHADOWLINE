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
global uniform float surface_detail;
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
	// Three sizes of the same noise. The largest is what keeps a whole hillside from showing a pattern.
	vec3 m0 = texture(macro_tex, wpos.xz * 0.0037 + 0.31).rgb;
	vec3 m = texture(macro_tex, wpos.xz * mat2(vec2(0.018, 0.009), vec2(-0.009, 0.018))).rgb;
	vec3 m2 = texture(macro_tex, wpos.xz * 0.17).rgb;
	float dist = length(VERTEX);
	float far = smoothstep(25.0, 110.0, dist);
	vec2 rv = abs(wnrm.x) > abs(wnrm.z) ? wpos.zy : wpos.xy;
	vec3 ra = mix(texture(rock_a, rv * 0.21).rgb, texture(rock_a, rv * 0.023).rgb, 0.35 + far * 0.45) * (0.7 + m.r * 0.6);
	vec3 rn = mix(texture(rock_n, rv * 0.21).rgb, texture(rock_n, rv * 0.023).rgb, 0.30 + far * 0.55);
	// Strata: broad bands that follow the height, broken by the noise.
	ra *= 0.82 + 0.36 * smoothstep(0.3, 0.7, texture(macro_tex, vec2(wpos.y * 0.031 + m.g * 0.12, 0.37)).r);
	vec2 sv = wpos.xz * 0.22;
	float drift = m.r * 0.6 + m0.g * 0.4;
	vec3 sa = mix(texture(snow_a, sv).rgb, texture(snow_a, sv * 0.13).rgb, 0.5) * (0.86 + drift * 0.24);
	vec3 sn = texture(snow_n, sv).rgb;
	if (surface_detail > 0.5) {
		sn = mix(sn, texture(snow_n, wpos.xz * mat2(vec2(0.055, 0.021), vec2(-0.021, 0.055))).rgb, 0.45);
	}
	vec2 gv = wpos.xz * 0.40;
	vec3 ga = texture(ground_a, gv).rgb * (0.72 + m2.g * 0.5);
	vec3 gn = texture(ground_n, gv).rgb;
	float gr = texture(ground_orm, gv).g;
	// Snow holds in the lee of slopes. Which patches stay bare is decided at two sizes, the larger far away.
	float patchy = mix(m2.r, m.b, 0.35 + far * 0.65) * 0.6 + m0.r * 0.4;
	float rocky = 1.0 - smoothstep(0.62, 0.78, wnrm.y + (patchy - 0.5) * 0.42 + (ra.g - 0.27) * 0.35);
	float stones = dot(ga, vec3(0.5)) - 0.22;
	float path = smoothstep(0.38, 0.58, COLOR.r + (m2.g - 0.5) * 0.45 + (m.r - 0.5) * 0.4 + stones * 0.5);
	// Trodden snow at the edge of a path is grey and packed.
	float slush = smoothstep(0.12, 0.45, COLOR.r + (m2.g - 0.5) * 0.4) * (1.0 - path);
	sa *= mix(vec3(1.0), vec3(0.76, 0.77, 0.79), slush * 0.8);
	vec3 alb = mix(sa, ga, path);
	vec3 nm = mix(sn, gn, path);
	float rough = mix(0.74 - slush * 0.25, gr, path);
	ALBEDO = mix(alb, ra, rocky);
	NORMAL_MAP = mix(nm, rn, rocky);
	NORMAL_MAP_DEPTH = mix(mix(0.95, 1.2, path), 1.5, rocky);
	ROUGHNESS = mix(rough, 0.88, rocky);
	SPECULAR = 0.35;
	float snowy = (1.0 - path) * (1.0 - rocky);
	// Packed snow lets a little cold light through, which keeps the shaded side of drifts blue.
	ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.90, 0.97, 1.07), snowy * (1.0 - m.b * 0.6));
	// Single crystals catch the light as the view moves. Faded out before they turn to shimmer.
	float near = smoothstep(11.0, 2.0, length(VERTEX));
	if (snowy * near > 0.02 && surface_detail > 0.5) {
		vec3 cell = floor(vec3(wpos.xz * 85.0, 7.0));
		vec3 turn = floor(INV_VIEW_MATRIX[3].xyz * 3.0 + wpos * 1.5);
		float flake = step(0.9965, hash(cell)) * step(0.45, hash(cell + turn));
		ROUGHNESS = mix(ROUGHNESS, 0.16, flake * snowy * near);
		SPECULAR = mix(SPECULAR, 1.0, flake * snowy * near);
	}
}
