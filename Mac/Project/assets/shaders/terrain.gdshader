shader_type spatial;
// Snow or grass, rock and trodden ground blended by slope, height noise and a painted path mask (COLOR.r).
uniform sampler2D snow_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_orm : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
// Stillwater: the top layer is grass, and pebbles take over by the water's edge.
uniform bool grassy = false;
uniform sampler2D shore_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shore_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float water_y = -1000.0;
uniform vec3 caustic_light : source_color = vec3(0.0);
global uniform float surface_detail;
#include "res://assets/shaders/weather.gdshaderinc"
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
	if (surface_detail > 0.5) {
		// Up close a finer copy of the rock adds grain. Weathered faces turn from warm to grey, and moss or
		// lichen settles wherever the rock lies flat enough to hold it.
		float grain = 1.0 - smoothstep(4.0, 22.0, dist);
		if (grain > 0.01) {
			ra *= mix(1.0, clamp(texture(rock_a, rv * 0.93 + 0.4).g / 0.24, 0.55, 1.5), grain * 0.55);
			rn.xy = clamp(rn.xy + (texture(rock_n, rv * 0.93 + 0.4).xy - 0.5) * 0.7 * grain, 0.0, 1.0);
		}
		ra *= mix(vec3(1.06, 1.0, 0.92), vec3(0.92, 0.98, 1.05), smoothstep(0.35, 0.65, m0.b));
		if (grassy) {
			float moss = smoothstep(0.34, 0.62, wnrm.y + (m2.b - 0.5) * 0.5) * smoothstep(0.38, 0.62, m.b);
			ra = mix(ra, vec3(dot(ra, vec3(0.4))) * vec3(0.80, 0.98, 0.42), moss * 0.75);
		}
	}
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
	if (surface_detail > 1.5) {
		float fine = 1.0 - smoothstep(2.0, 9.0, dist);
		if (fine > 0.01) {
			gn.xy = clamp(gn.xy + (texture(ground_n, gv * 3.7 + 0.2).xy - 0.5) * 0.6 * fine, 0.0, 1.0);
			sn.xy = clamp(sn.xy + (texture(snow_n, sv * 4.3 + 0.6).xy - 0.5) * 0.5 * fine, 0.0, 1.0);
		}
	}
	// Snow holds in the lee of slopes. Which patches stay bare is decided at two sizes, the larger far away.
	float patchy = mix(m2.r, m.b, 0.35 + far * 0.65) * 0.6 + m0.r * 0.4;
	float rocky = 1.0 - smoothstep(0.62, 0.78, wnrm.y + (patchy - 0.5) * 0.42 + (ra.g - 0.27) * 0.35);
	float stones = dot(ga, vec3(0.5)) - 0.22;
	float path = smoothstep(0.38, 0.58, COLOR.r + (m2.g - 0.5) * 0.45 + (m.r - 0.5) * 0.4 + stones * 0.5);
	// Trodden snow at the edge of a path is grey and packed.
	float slush = smoothstep(0.12, 0.45, COLOR.r + (m2.g - 0.5) * 0.4) * (1.0 - path);
	sa *= mix(vec3(1.0), grassy ? vec3(0.82, 0.78, 0.66) : vec3(0.76, 0.77, 0.79), slush * 0.8);
	if (grassy) {
		// Meadow: lusher and drier patches at the size of a field.
		sa *= mix(vec3(1.12, 1.02, 0.80), vec3(0.82, 0.96, 0.78), smoothstep(0.35, 0.65, m0.g * 0.6 + m.b * 0.4));
	}
	vec3 alb = mix(sa, ga, path);
	vec3 nm = mix(sn, gn, path);
	float rough = mix(grassy ? 0.92 : 0.74 - slush * 0.25, gr, path);
	if (grassy) {
		float beach = 1.0 - smoothstep(0.10, 0.75, wpos.y - water_y + (m2.g - 0.5) * 0.9);
		alb = mix(alb, texture(shore_a, wpos.xz * 0.45).rgb * (0.75 + m2.r * 0.4), beach);
		nm = mix(nm, texture(shore_n, wpos.xz * 0.45).rgb, beach);
		rough = mix(rough, 0.72, beach);
		// Stones near the waterline are always damp, and light dances on the bed.
		float damp = smoothstep(0.30, 0.02, wpos.y - water_y);
		alb *= mix(1.0, 0.55, damp);
		rough = mix(rough, 0.22, damp * step(water_y, wpos.y));
		if (wpos.y < water_y && surface_detail > 0.5) {
			float t = rain_now.z * 0.05;
			float net = min(texture(macro_tex, wpos.xz * 0.31 + vec2(t, t * 0.7)).g, texture(macro_tex, wpos.zx * 0.27 - vec2(t * 0.8, t)).r);
			EMISSION = caustic_light * alb * smoothstep(0.42, 0.62, net) * 2.0 * exp(-(water_y - wpos.y) * 0.7);
		}
	}
	ALBEDO = mix(alb, ra, rocky);
	if (grassy) {
		// Far slopes carry woods: dark, clumped, with a speckle the size of a tree, thinning on steep and high ground.
		float wood = smoothstep(90.0, 200.0, dist) * smoothstep(0.40, 0.50, m0.b * 0.45 + m.g * 0.55) * smoothstep(0.50, 0.68, wnrm.y) * (1.0 - smoothstep(95.0, 175.0, wpos.y + m.r * 50.0));
		ALBEDO = mix(ALBEDO, vec3(0.050, 0.085, 0.028) * (0.4 + m2.r * 1.3), wood * 0.9);
	}
	NORMAL_MAP = mix(nm, rn, rocky);
	NORMAL_MAP_DEPTH = mix(mix(0.95, 1.2, path), 1.5, rocky);
	ROUGHNESS = mix(rough, 0.88, rocky);
	SPECULAR = 0.35;
	float wet = rain_now.w;
	if (wet > 0.01) {
		float pool = rain_now.y * path * smoothstep(0.94, 0.985, wnrm.y) * smoothstep(0.56, 0.40, m2.r * 0.35 + m.g * 0.65) * (1.0 - rocky);
		ALBEDO *= mix(1.0, mix(0.90, 0.55, max(path, rocky)), wet);
		ROUGHNESS = mix(ROUGHNESS, 0.36, wet * max(path, rocky) * 0.8);
		if (pool > 0.01) {
			ROUGHNESS = mix(ROUGHNESS, 0.04, pool);
			ALBEDO *= 1.0 - pool * 0.45;
			NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), pool);
			if (surface_detail > 0.5 && dist < 16.0) {
				NORMAL_MAP.xy += rain_rings(wpos.xz, rain_now.x) * pool * 0.5;
			}
		}
	}
	float shade = cloud_shade(wpos, macro_tex);
	AO = shade;
	AO_LIGHT_AFFECT = 0.95;
	float snowy = grassy ? 0.0 : (1.0 - path) * (1.0 - rocky);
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
