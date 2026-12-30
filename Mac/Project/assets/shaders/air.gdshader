shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Everything that hangs in or falls through the air around the camera: rain, snow, dust and leaves. One mesh
// of small cards, moved entirely here, so thousands of drops cost one draw call on any device. Each card
// carries its own random numbers in CUSTOM0. Nothing falls through a roof.
uniform int kind = 0; // 0 rain, 1 snow, 2 dust, 3 leaves
uniform float amount = 1.0;
uniform vec3 box = vec3(26.0, 16.0, 26.0);
uniform vec3 fall = vec3(1.0, -14.0, 0.4);
uniform vec3 travel = vec3(0.0);
uniform vec3 color : source_color = vec3(0.7);
uniform vec3 sun_color : source_color = vec3(0.0);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform float opacity = 0.35;
uniform float clock = 0.0;
#include "res://assets/shaders/weather.gdshaderinc"
varying float fade;
varying vec3 tone;

void vertex() {
	vec4 r = CUSTOM0;
	vec2 corner = UV * 2.0 - 1.0;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = r.xyz * box + travel * (0.85 + 0.3 * r.w);
	if (kind != 0) {
		p += vec3(sin(clock * 0.9 + r.w * 40.0), sin(clock * 0.5 + r.x * 30.0) * 0.4, cos(clock * 0.7 + r.y * 50.0)) * (kind == 3 ? 0.9 : 0.35);
	}
	p = mod(p - cam + box * 0.5, box) - box * 0.5 + cam + vec3(0.0, box.y * 0.14, 0.0);
	vec3 to = p - cam;
	float d = length(to);
	fade = smoothstep(box.x * 0.5, box.x * 0.32, d) * step(r.w, amount) * step(roof_at(p.xz) - 0.1, p.y);
	tone = color;
	vec3 out_p;
	if (kind == 0) {
		vec3 along = normalize(fall);
		vec3 across = normalize(cross(along, to / max(d, 0.01)));
		// Never thinner than a pixel far away, only fainter.
		float w = max(0.0042, d * 0.0012);
		out_p = p + across * corner.x * w + along * corner.y * 0.36;
		fade *= smoothstep(0.35, 1.4, d) * clamp(0.0055 / w, 0.3, 1.0);
	} else if (kind == 3) {
		float a = clock * (1.5 + r.x * 2.0) + r.y * 20.0;
		vec3 u = vec3(cos(a), sin(a * 0.7) * 0.6, sin(a));
		vec3 v = normalize(cross(u, vec3(0.3, 1.0, sin(a * 1.3))));
		out_p = p + (u * corner.x * 0.035 + v * corner.y * 0.055);
		tone = color * mix(vec3(0.80, 0.42, 0.12), vec3(0.42, 0.52, 0.16), r.z);
		fade *= smoothstep(0.3, 1.0, d);
	} else {
		float size = kind == 1 ? 0.016 * (0.6 + r.y) : 0.006 * (0.6 + r.y);
		size = max(size, d * 0.0012);
		vec3 side = normalize(cross(to, vec3(0.0, 1.0, 0.01)));
		out_p = p + (side * corner.x + cross(side, to / max(d, 0.01)) * corner.y) * size;
		fade *= smoothstep(0.25, 1.0, d);
		if (kind == 2) {
			// Dust shows against the light.
			tone = color * 0.25 + sun_color * (0.15 + 1.6 * pow(max(dot(to / max(d, 0.01), sun_dir), 0.0), 4.0));
		}
	}
	if (fade < 0.01) {
		out_p = cam - vec3(0.0, 500.0, 0.0);
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(out_p, 1.0)).xyz;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float shape = kind == 0 ? (1.0 - q.x * q.x) * (1.0 - q.y * q.y) : kind == 3 ? step(length(q * vec2(1.0 + abs(q.y) * 0.8, 1.0)), 0.95) : smoothstep(1.0, 0.2, length(q));
	ALBEDO = tone;
	ALPHA = shape * fade * opacity;
}
