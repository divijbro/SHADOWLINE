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
uniform vec3 through : source_color = vec3(1.0);
uniform sampler2D macro_tex : filter_linear_mipmap, repeat_enable;
// Share of plants drawn, set by the graphics preset. Only grass uses it.
uniform float share = 1.0;
// Grass fades out here, so it never ends in a line.
uniform float reach = 0.0;
// wind: direction (xy), strength 0..1 (z) and distance the air has travelled (w).
global uniform vec4 wind;
#include "res://assets/shaders/weather.gdshaderinc"
varying vec3 wpos;
varying float tall;
// This plant's own colour (rgb), and how deep inside the crown a point is (a).
varying vec4 own;

void vertex() {
	tall = VERTEX.y * 3.2;
	own = vec4(1.0);
	if (backlight > 0.0 && reach == 0.0) {
		// Every plant is a little yellower, bluer, lighter or darker than its neighbour.
		vec2 root_at = MODEL_MATRIX[3].xz;
		float a = fract(sin(dot(root_at, vec2(12.99, 78.23))) * 437.58);
		float b = fract(sin(dot(root_at, vec2(39.35, 11.14))) * 951.13);
		own.rgb = mix(vec3(1.16, 1.02, 0.78), vec3(0.82, 0.98, 1.02), a) * mix(0.80, 1.14, b);
		own.a = clamp(length(VERTEX.xz) * 0.42 + 0.30, 0.0, 1.0);
	}
	if (reach > 0.0) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float seed = fract(sin(dot(root.xz, vec2(12.99, 78.23))) * 437.58);
		float d = distance(root, CAMERA_POSITION_WORLD);
		VERTEX *= step(seed, share) * smoothstep(reach, reach * 0.7, d + seed * reach * 0.2);
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (sway > 0.0) {
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		// Gusts roll across the valley: the whole tree leans, and the branches flutter on top of that.
		float along = dot(w.xz, wind.xy);
		float gust = (0.40 + wind.z * 1.9) * (0.62 + 0.38 * sin(wind.w * 0.28 - along * 0.045 + w.z * 0.02));
		float k = length(VERTEX.xz) * sway * (0.5 + gust);
		float lean = VERTEX.y * VERTEX.y * sway * 0.035 * gust;
		VERTEX.x += sin(wind.w * 1.7 + w.x * 0.6 + w.y * 0.8) * k + sin(wind.w * 0.9 + w.x * 0.1) * lean;
		VERTEX.y += sin(wind.w * 2.3 + w.x * 1.1 + w.z * 0.9) * k * 0.4;
		VERTEX.z += cos(wind.w * 1.3 + w.z * 0.7) * k * 0.7;
		// The steady push downwind.
		VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(wind.x, 0.0, wind.y)) * lean * wind.z * 2.2;
	}
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 a = texture(albedo_tex, uv);
	vec3 orm = texture(orm_tex, uv).rgb;
	ALBEDO = a.rgb * tint.rgb * own.rgb * mix(0.62, 1.05, own.a);
	// Distant leaves melt away in the smaller copies of the picture, so their edge is pulled back out.
	vec2 px = uv * vec2(textureSize(albedo_tex, 0));
	float lod = max(0.5 * log2(max(dot(dFdx(px), dFdx(px)), dot(dFdy(px), dFdy(px)))), 0.0);
	ALPHA = a.a * (1.0 + min(lod, 5.0) * 0.28);
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	BACKLIGHT = through * backlight * mix(0.45, 1.35, own.a);
	float wet = rain_now.w;
	ALBEDO *= 1.0 - wet * 0.22;
	ROUGHNESS = mix(ROUGHNESS, 0.38, wet * 0.6);
	if (reach > 0.0) {
		// Blades are darker at the root, and follow the colour of the field.
		float field = textureLod(macro_tex, wpos.xz * 0.0037 + 0.31, 0.0).g * 0.6 + textureLod(macro_tex, wpos.xz * 0.02, 0.0).b * 0.4;
		// Lit like the ground it stands on, so a tuft never shows as a dark card.
		NORMAL_MAP_DEPTH = 0.4;
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.85));
		ALBEDO *= mix(0.42, 0.92, clamp(tall, 0.0, 1.0)) * mix(vec3(1.18, 1.03, 0.72), vec3(0.80, 0.95, 0.72), smoothstep(0.35, 0.65, field));
	}
	SPECULAR = 0.2;
	AO = cloud_shade(wpos, macro_tex);
	AO_LIGHT_AFFECT = 0.95;
}
