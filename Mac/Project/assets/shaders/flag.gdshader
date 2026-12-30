shader_type spatial;
render_mode cull_disabled;
// A flag on a pole along its left edge. It hangs in still air and streams out in a gale.
uniform vec3 color : source_color = vec3(0.6, 0.1, 0.08);
uniform vec3 stripe : source_color = vec3(0.85, 0.85, 0.82);
uniform sampler2D weave : source_color, filter_linear_mipmap, repeat_enable;
global uniform vec4 wind;

vec3 shape(vec2 uv) {
	float x = uv.x;
	float t = wind.w;
	float lift = clamp(wind.z * 1.5, 0.12, 1.0);
	float droop = (1.0 - lift) * 1.25;
	vec2 out_d = wind.xy;
	float ripple = sin(x * 9.0 - t * 5.0 + uv.y * 1.6) * 0.13 * x * (0.35 + wind.z) + sin(x * 17.0 - t * 8.3) * 0.035 * x;
	vec2 side = vec2(-out_d.y, out_d.x) * ripple;
	float reach = x * 1.5 * cos(droop * 0.9);
	return vec3(out_d.x * reach + side.x, (uv.y - 0.5) * 0.9 - x * sin(droop) * 1.2 - x * 0.04, out_d.y * reach + side.y);
}

void vertex() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 p = shape(uv);
	vec3 dx = shape(uv + vec2(0.02, 0.0)) - p;
	vec3 dy = shape(uv + vec2(0.0, 0.02)) - p;
	mat3 to_local = inverse(mat3(MODEL_MATRIX));
	VERTEX = to_local * p;
	NORMAL = normalize(to_local * cross(dx, dy));
}

void fragment() {
	vec3 w = texture(weave, UV * vec2(5.0, 3.0)).rgb;
	float band = step(0.36, UV.y) * step(UV.y, 0.64);
	ALBEDO = mix(color, stripe, band) * (0.6 + w.g * 1.6);
	ROUGHNESS = 0.9;
	BACKLIGHT = ALBEDO * 0.5;
}
