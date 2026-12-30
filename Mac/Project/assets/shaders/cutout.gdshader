shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 1.0;
uniform float cutoff = 0.4;
uniform float sway = 0.0;
uniform float backlight = 0.0;

void vertex() {
	if (sway > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float k = length(VERTEX.xz) * sway;
		VERTEX.x += sin(TIME * 1.7 + w.x * 0.6 + w.y * 0.8) * k;
		VERTEX.z += cos(TIME * 1.3 + w.z * 0.7) * k * 0.7;
	}
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 a = texture(albedo_tex, uv);
	vec3 orm = texture(orm_tex, uv).rgb;
	ALBEDO = a.rgb * tint.rgb;
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	BACKLIGHT = vec3(backlight);
}
