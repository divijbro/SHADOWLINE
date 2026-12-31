shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Where rain hits: a small crown of water, on whatever is highest at that spot.
uniform float amount = 1.0;
uniform float reach = 11.0;
uniform vec3 color : source_color = vec3(0.7);
uniform float clock = 0.0;
uniform float water_y = -1000.0;
#include "res://assets/shaders/weather.gdshaderinc"
varying float age;
varying float show;

void vertex() {
	vec4 r = CUSTOM0;
	float t = clock * 2.6 + r.w * 31.0;
	float turn = floor(t);
	age = t - turn;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec2 at = vec2(rain_hash(r.xy * 91.0 + turn), rain_hash(r.yz * 77.0 + turn * 1.3)) * 2.0 * reach - reach;
	vec2 xz = floor(cam.xz / 4.0) * 4.0 + at;
	float y = max(roof_at(xz), water_y);
	vec2 corner = UV * 2.0 - 1.0;
	vec3 p = vec3(xz.x, y, xz.y);
	vec3 side = normalize(cross(p - cam, vec3(0.0, 1.0, 0.01)));
	float s = 0.018 + age * 0.05;
	p += side * corner.x * s + vec3(0.0, (corner.y + 1.0) * s * 0.7, 0.0);
	show = step(r.w, amount) * step(-500.0, y);
	if (show < 0.5) {
		p = cam - vec3(0.0, 500.0, 0.0);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float crown = smoothstep(0.35, 0.0, abs(q.y + 0.75 - q.x * q.x * 1.3 * (0.4 + age))) * step(abs(q.x), 0.95);
	ALBEDO = color;
	ALPHA = crown * (1.0 - age) * (1.0 - age) * 0.30;
}
