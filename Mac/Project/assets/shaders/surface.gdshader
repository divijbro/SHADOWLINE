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
// Set on guns and fighters: dirt and texture stick to the object instead of sliding through it as it moves.
uniform bool carried = false;
// Set on scanned objects: their texture is one picture of the whole thing, so nothing may tile, slide or repeat it.
uniform bool scanned = false;
// Set on guns with a picture of their own. dye repaints them for a bought finish: colour, and how strongly.
uniform bool held = false;
uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);
// Shader level of detail, set by the graphics preset. 0: plain. 1: breaks up tiling. 2: adds fine grain and depth.
global uniform float surface_detail;
global uniform float world_wet;
global uniform float baked_strength;
global uniform vec3 baked_origin;
global uniform vec3 baked_extent;
global uniform sampler3D baked_light : filter_linear, repeat_disable;
#include "res://assets/shaders/weather.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;
varying vec3 lpos;
varying vec3 lnrm;

void vertex() {
	lpos = VERTEX;
	lnrm = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 at_p = wpos;
	if (carried) {
		vec3 n = abs(lnrm);
		uv = (n.x > n.y && n.x > n.z ? lpos.zy : n.y > n.z ? lpos.xz : lpos.xy) * uv_scale * 1.7;
		at_p = lpos * 5.0 + 3.7;
	}
	if (held) {
		at_p = lpos * 5.0 + 3.7;
	}
	float close = surface_detail > 1.5 && !scanned ? smoothstep(7.0, 2.0, length(VERTEX)) : 0.0;
	if (close > 0.01 && !carried) {
		// Joints and pits sink away from the eye: one step of parallax read from the occlusion map.
		vec2 slope = vec2(dot(VIEW, TANGENT), dot(VIEW, BINORMAL)) / max(dot(VIEW, NORMAL), 0.35);
		// Along a wall one step is not enough and tears into stripes, so the effect fades out there.
		close *= smoothstep(0.12, 0.45, dot(VIEW, NORMAL));
		uv -= slope * (1.0 - texture(orm_tex, uv).r) * 0.010 * uv_scale * close;
	}
	vec3 orm = texture(orm_tex, uv).rgb;
	vec3 alb = texture(albedo_tex, uv).rgb;
	if (held) {
		// Bare metal turns black where there is nothing bright to mirror, so guns count as partly painted.
		orm.b *= 0.6;
	}
	if (carried) {
		// Kit is looked after: wear shows as faint scuffs, not bare patches.
		alb = mix(alb, vec3(0.80), orm.b * (1.0 - metal_add) * 0.55);
		orm.b *= mix(0.25, 1.0, metal_add);
	}
	if (dye.a > 0.0) {
		alb = mix(alb, dye.rgb * clamp(0.45 + dot(alb, vec3(0.3, 0.6, 0.1)) * 2.2, 0.45, 1.5), dye.a);
	}
	vec3 macro = texture(macro_tex, at_p.xz * 0.061 + at_p.y * vec2(0.043, 0.057)).rgb;
	if (surface_detail > 0.5 && !carried && !scanned) {
		// The same photograph, turned and much larger, shades the first copy so repeats do not line up.
		// Read from a small mip, so only soft stains come through and never the joints.
		float wide = textureLod(albedo_tex, uv * mat2(vec2(0.31, 0.17), vec2(-0.17, 0.31)) + 0.37, 5.0).g;
		float mean = textureLod(albedo_tex, uv, 9.0).g;
		alb *= clamp(1.0 + (wide / max(mean, 0.03) - 1.0) * 1.1, 0.6, 1.4);
	}
	alb *= scanned ? tint.rgb : mix(tint.rgb, vec3(1.0), orm.b * (1.0 - metal_add));
	float dirt = smoothstep(0.42, 0.95, macro.g) * grime * 0.6;
	alb *= mix(vec3(1.0), vec3(0.60, 0.56, 0.51), dirt);
	alb *= 0.86 + macro.r * 0.28;
	float streak = 0.0;
	if (surface_detail > 0.5 && !carried && !scanned) {
		// Whole areas lean warm or cold, as concrete and paint do with age, so no two walls match.
		float across = abs(wnrm.x) > abs(wnrm.z) ? wpos.z : wpos.x;
		vec2 face = abs(wnrm.y) > 0.55 ? wpos.xz : vec2(across + (abs(wnrm.x) > abs(wnrm.z) ? wpos.x : wpos.z) * 3.1, wpos.y);
		float lean = textureLod(macro_tex, face * 0.019, 3.0).b;
		alb *= mix(vec3(1.07, 1.01, 0.91), vec3(0.94, 0.99, 1.05), smoothstep(0.32, 0.68, lean));
		// Water has run down upright faces for years: long thin stains, broken along their length.
		float upright = 1.0 - smoothstep(0.25, 0.55, abs(wnrm.y));
		if (upright > 0.01) {
			// The second, finer set of stains is only read where it can be seen.
			float run = texture(macro_tex, vec2(across * 0.41, wpos.y * 0.016 + 0.3)).g * 0.65 + (length(VERTEX) < 14.0 ? texture(macro_tex, vec2(across * 1.35 + 0.5, wpos.y * 0.045)).r : 0.5) * 0.35;
			streak = smoothstep(0.50, 0.74, run) * smoothstep(0.25, 0.60, macro.b + 0.12) * upright * clamp(grime, 0.0, 1.0);
			alb *= mix(vec3(1.0), vec3(0.58, 0.54, 0.48), streak * 0.75);
		}
	}
	float rough = clamp(orm.g * rough_mul + dirt * 0.12 - streak * 0.10, 0.05, 1.0);
	float metal = clamp(orm.b + metal_add, 0.0, 1.0);
	float wet = world_wet * smoothstep(0.30, 0.62, macro.r * 0.6 + macro.b * 0.4);
	float pool = 0.0;
	float shade = 1.0;
	if (!carried && !held && (rain_now.w > 0.01 || cloud_now.w > 0.01)) {
		float open = open_sky(wpos);
		// Rain darkens everything it reaches. On flat ground it gathers in the low spots.
		float soak = rain_now.w * open;
		wet = max(wet, soak * (0.55 + 0.45 * smoothstep(0.2, 0.6, macro.b)));
		pool = rain_now.y * open * smoothstep(0.93, 0.985, wnrm.y) * smoothstep(0.60, 0.44, texture(macro_tex, wpos.xz * 0.083 + 0.4).r) * (1.0 - snow);
		wet = max(wet, pool);
		shade = mix(1.0, cloud_shade(wpos, macro_tex), open);
	}
	alb *= mix(1.0, 0.58, wet * (1.0 - metal));
	rough = mix(mix(rough, 0.13, wet * 0.8), 0.035, pool);
	vec3 nm = texture(normal_tex, uv).rgb;
	if (close > 0.01) {
		vec3 fine = texture(normal_tex, uv * 5.3 + 0.21).rgb;
		nm.xy = clamp(nm.xy + (fine.xy - 0.5) * 0.45 * close, 0.0, 1.0);
	}
	float depth = normal_strength * (1.0 - wet * 0.6);
	if (pool > 0.01) {
		nm = mix(nm, vec3(0.5, 0.5, 1.0), pool);
		if (surface_detail > 0.5 && length(VERTEX) < 16.0) {
			nm.xy += rain_rings(wpos.xz, rain_now.x) * pool * 0.5;
		}
	}
	if (snow > 0.0) {
		float cover = smoothstep(0.50, 0.78, wnrm.y + (macro.r - 0.5) * 0.7 + (nm.y - 0.5) * 0.4) * snow;
		cover = max(cover, smoothstep(0.62, 0.9, macro.g) * 0.22 * snow * step(-0.2, wnrm.y));
		alb = mix(alb, vec3(0.80, 0.84, 0.89) * (0.90 + macro.b * 0.14), cover);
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
	AO = orm.r * shade;
	AO_LIGHT_AFFECT = mix(0.95, 0.25, shade);
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = depth;
}
