shader_type spatial;
// Skinned fighters. orm: occlusion, roughness, and how much of the surface is cloth. Cloth takes the colours
// of the chosen uniform, while faces, boots, buckles and equipment keep their own. Bands on the arms and
// helmet show the team: UV2 holds how far along the upper arm, and how far up the helmet, a point is.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform vec3 tone_light : source_color = vec3(0.5);
uniform vec3 tone_dark : source_color = vec3(0.2);
uniform float dyed = 0.0;
uniform vec3 band : source_color = vec3(0.5);
uniform float banded = 0.0;
global uniform float baked_strength;
global uniform vec3 baked_origin;
global uniform vec3 baked_extent;
global uniform sampler3D baked_light : filter_linear, repeat_disable;
#include "res://assets/shaders/weather.gdshaderinc"
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 alb = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 nm = texture(normal_tex, UV).rgb;
	float l = dot(alb, vec3(0.3, 0.6, 0.1));
	// Warm, saturated and not cloth: that is skin. Light passes a little way through it.
	float skin = (1.0 - orm.b) * smoothstep(1.18, 1.45, alb.r / max(alb.b, 0.004)) * smoothstep(0.03, 0.09, l);
	alb = mix(alb, vec3(l), 0.22 * skin);
	// Flash photography made the pattern harsh, so bring the light and dark parts of the cloth closer.
	float soft = 0.95 * pow(max(l, 0.001), 0.8) * 0.72;
	alb = mix(alb, alb * soft / max(l, 0.001), orm.b);
	// Blurred copies of the picture hold the printed pattern. Its small squares are left out, or their edges would
	// look like scribbles on light cloth, and only part of what remains, creases and weave, is kept.
	const vec3 grey = vec3(0.3, 0.6, 0.1);
	float broad = dot(textureLod(albedo_tex, UV, 5.0).rgb, grey);
	float near = dot(textureLod(albedo_tex, UV, 3.0).rgb, grey);
	float weave = clamp(l / max(near, 0.02), 0.5, 1.4);
	vec3 cloth = mix(tone_dark, tone_light, smoothstep(0.085, 0.20, mix(broad, near, 0.35)));
	cloth *= mix(1.0, weave, mix(0.9, 0.38, smoothstep(0.1, 0.6, dot(cloth, grey)))) * 0.62;
	alb = mix(alb, cloth, orm.b * dyed * smoothstep(0.012, 0.05, l));
	float edge = fwidth(UV2.x) + 0.002;
	float on_arm = smoothstep(0.40 - edge, 0.40, UV2.x) * (1.0 - smoothstep(0.66, 0.66 + edge, UV2.x));
	edge = fwidth(UV2.y) + 0.002;
	float on_head = smoothstep(0.0, edge, UV2.y) * (1.0 - smoothstep(1.0, 1.0 + edge, UV2.y)) * orm.b;
	float mark = clamp(on_arm + on_head, 0.0, 1.0) * banded;
	alb = mix(alb, mix(band * band, band, 0.35) * clamp(0.22 + l * 1.5, 0.22, 0.7), mark);
	if (baked_strength > 0.0) {
		vec3 at = wpos - baked_origin;
		vec3 vn = normalize(TANGENT * (nm.x * 2.0 - 1.0) + BINORMAL * (nm.y * 2.0 - 1.0) + NORMAL);
		vec3 wn = (INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz;
		vec3 lit = texture(baked_light, (at + wn * 1.1) / baked_extent).rgb;
		float relief = clamp(1.0 + dot(wn - wnrm, vec3(0.25, 0.75, 0.15)), 0.45, 1.5);
		EMISSION = lit * relief * alb * baked_strength;
	}
	ALBEDO = alb;
	float wet = rain_now.w > 0.01 ? rain_now.w * open_sky(wpos + vec3(0.0, 2.0, 0.0)) : 0.0;
	ALBEDO *= 1.0 - wet * 0.32 * orm.b;
	ROUGHNESS = mix(orm.g, 0.30, wet * 0.6);
	BACKLIGHT = alb * vec3(0.55, 0.20, 0.13) * skin;
	METALLIC = 0.0;
	SPECULAR = 0.4;
	// Woven cloth is fuzzy, so it glows faintly where the eye looks along it. This is what keeps it from reading as plastic.
	RIM = 0.30 * orm.b * (1.0 - wet);
	RIM_TINT = 0.75;
	NORMAL_MAP = nm;
}
