shader_type spatial;
// Skinned fighters. orm: occlusion, roughness, and how much of the surface is cloth. Cloth is dyed in the
// team's colour, while faces, boots, webbing buckles and equipment keep their own.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap;
uniform vec4 dye : source_color = vec4(0.3, 0.3, 0.3, 1.0);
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
	vec3 alb = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec3 nm = texture(normal_tex, UV).rgb;
	float l = dot(alb, vec3(0.3, 0.6, 0.1));
	// The photographed weave and pattern stay, only their hue changes.
	vec3 dyed = dye.rgb * l * 2.5;
	alb = mix(alb, mix(alb * 0.5, dyed, 0.72), orm.b * smoothstep(0.012, 0.06, l));
	if (baked_strength > 0.0) {
		vec3 at = wpos - baked_origin;
		vec3 vn = normalize(TANGENT * (nm.x * 2.0 - 1.0) + BINORMAL * (nm.y * 2.0 - 1.0) + NORMAL);
		vec3 wn = (INV_VIEW_MATRIX * vec4(vn, 0.0)).xyz;
		vec3 lit = texture(baked_light, (at + wn * 1.1) / baked_extent).rgb;
		float relief = clamp(1.0 + dot(wn - wnrm, vec3(0.25, 0.75, 0.15)), 0.45, 1.5);
		EMISSION = lit * relief * alb * baked_strength;
	}
	ALBEDO = alb;
	ROUGHNESS = orm.g;
	METALLIC = 0.0;
	SPECULAR = 0.4;
	NORMAL_MAP = nm;
}
