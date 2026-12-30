shader_type spatial;
// Shared surface for every built object: one PBR texture set, tint, and world-space
// grime, damp and snow that break up tiling and tie separate assets together.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_normal : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 0.25;
uniform float normal_strength = 1.0;
uniform float rough_mul = 1.0;
uniform float metal_add = 0.0;
uniform float grime = 0.6;
uniform float snow = 0.0;
global uniform float world_wet;
global uniform float baked_strength;
global uniform vec3 baked_origin;
global uniform vec3 baked_extent;
global uniform sampler3D baked_light : filter_linear, repeat_disable;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 alb = texture(albedo_tex, uv).rgb;
	vec3 macro = texture(macro_tex, wpos.xz * 0.061 + wpos.y * vec2(0.043, 0.057)).rgb;
	alb *= mix(tint.rgb, vec3(1.0), orm.b * (1.0 - metal_add));
	float dirt = smoothstep(0.42, 0.95, macro.g) * grime * 0.75;
	alb *= mix(vec3(1.0), vec3(0.50, 0.46, 0.41), dirt);
	alb *= 0.86 + macro.r * 0.28;
	float rough = clamp(orm.g * rough_mul + dirt * 0.12, 0.05, 1.0);
	float metal = clamp(orm.b + metal_add, 0.0, 1.0);
	float wet = world_wet * smoothstep(0.30, 0.62, macro.r * 0.6 + macro.b * 0.4);
	alb *= mix(1.0, 0.58, wet * (1.0 - metal));
	rough = mix(rough, 0.13, wet * 0.8);
	vec3 nm = texture(normal_tex, uv).rgb;
	float depth = normal_strength * (1.0 - wet * 0.6);
	if (snow > 0.0) {
		float cover = smoothstep(0.50, 0.78, wnrm.y + (macro.r - 0.5) * 0.7 + (nm.y - 0.5) * 0.4) * snow;
		cover = max(cover, smoothstep(0.62, 0.9, macro.g) * 0.22 * snow * step(-0.2, wnrm.y));
		alb = mix(alb, vec3(0.74, 0.79, 0.86), cover);
		rough = mix(rough, 0.72, cover);
		metal = mix(metal, 0.0, cover);
		nm = mix(nm, texture(snow_normal, wpos.xz * 0.35).rgb, cover);
	}
	if (baked_strength > 0.0) {
		// The bump is folded into the lookup, so relief shows even where only bounced light reaches.
		vec3 bump = vec3((nm.xy * 2.0 - 1.0) * depth, 1.0);
		vec3 vn = normalize(TANGENT * bump.x + BINORMAL * bump.y + NORMAL * bump.z);
		vec3 wn = (INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz;
		vec3 at = wpos - baked_origin;
		vec3 base = texture(baked_light, (at + wnrm * 0.7) / baked_extent).rgb;
		vec3 lit = texture(baked_light, (at + wnrm * 0.7 + (wn - wnrm) * 2.2) / baked_extent).rgb;
		float relief = clamp(1.0 + dot(wn - wnrm, vec3(0.25, 0.75, 0.15)), 0.45, 1.5);
		vec3 glow = lit * relief * alb * (1.0 - metal * 0.6);
		// Sheen: the room's own light, read along the mirror direction. Damp floors and bare metal
		// pick up the lamps around them on every renderer, and dark rooms stay dark.
		float facing = clamp(dot(vn, VIEW), 0.0, 1.0);
		vec3 f0 = mix(vec3(0.04), alb, metal);
		vec3 fres = f0 + vec3((1.0 - rough) * (1.0 - rough)) * 0.55 * pow(1.0 - facing, 5.0);
		vec3 bounce = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, vn), 0.0)).xyz;
		vec3 mirror = texture(baked_light, (at + wnrm * 0.5 + bounce * mix(5.0, 1.5, rough)) / baked_extent).rgb;
		glow += mix(mirror, base, rough * 0.5) * fres * mix(1.3, 0.35, rough);
		EMISSION = glow * baked_strength * orm.r;
	}
	ALBEDO = alb;
	ROUGHNESS = rough;
	METALLIC = metal;
	AO = orm.r;
	AO_LIGHT_AFFECT = 0.25;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = depth;
}
