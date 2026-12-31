// Lake, river and flood water. COLOR.r holds the depth of the ground below as a share of four metres,
// so shallows, foam and colour need no depth buffer and look the same on every device.
uniform sampler2D noise_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.012, 0.03, 0.035);
uniform vec3 shallow : source_color = vec3(0.10, 0.20, 0.17);
uniform vec3 foam_color : source_color = vec3(0.0);
// Height of the largest waves in metres, before the wind has its say.
uniform float swell = 0.0;
uniform float foam = 0.0;
// What the shores around the water look like in it: their colour, and how high they stand (0 for none).
uniform vec3 hills : source_color = vec3(0.0);
uniform float hill_height = 0.0;
// Rings from people and bullets: x, z, the time they began and their strength.
uniform vec4 rings[8];
global uniform vec4 wind;
#include "res://assets/shaders/weather.gdshaderinc"
#ifdef FINE
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#endif
varying vec3 wpos;
varying float bed;
varying float crest;

vec3 wave(vec2 p, vec2 dir, float len, float high, float speed) {
	float k = 6.2832 / len;
	float a = dot(p, dir) * k - rain_now.z * speed * k;
	return vec3(cos(a) * k * high * dir, sin(a) * high);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	bed = COLOR.r * 4.0;
	crest = 0.0;
	if (swell > 0.0) {
		float h = swell * (0.25 + wind.z * 1.1) * smoothstep(0.0, 1.6, bed);
		vec2 d = wind.xy;
		vec2 e = vec2(-d.y, d.x);
		vec3 s = wave(wpos.xz, d, 11.0, h, 2.6) + wave(wpos.xz, normalize(d + e * 0.6), 6.3, h * 0.55, 2.0) + wave(wpos.xz, normalize(d - e * 0.8), 3.7, h * 0.30, 1.6);
		VERTEX.y += s.z;
		wpos.y += s.z;
		crest = s.z / max(swell, 0.001);
		NORMAL = normalize(vec3(-s.x, 1.0, -s.y));
		TANGENT = normalize(vec3(1.0, s.x, 0.0));
		BINORMAL = normalize(cross(NORMAL, TANGENT));
	}
}

void fragment() {
	float t = rain_now.z > 0.0 ? rain_now.z : TIME;
	vec2 blow = wind.xy;
	vec3 a = texture(noise_n, wpos.xz * 0.11 + vec2(t * 0.018, t * 0.011)).rgb;
	vec3 b = texture(noise_n, wpos.zx * 0.23 - vec2(t * 0.021, t * 0.014)).rgb;
	vec2 tilt = (a.xy + b.xy - 1.0) * (0.55 + wind.z * 0.7);
	if (swell > 0.0) {
		tilt += (texture(noise_n, wpos.xz * 0.043 - blow * t * 0.02).xy - 0.5) * (0.4 + wind.z);
	}
	float dist = length(VERTEX);
	if (rain_now.x > 0.02 && dist < 24.0) {
		tilt += rain_rings(wpos.xz, rain_now.x) * 0.45 * open_sky(wpos + vec3(0.0, 1.0, 0.0)) * smoothstep(24.0, 12.0, dist);
	}
	float froth = 0.0;
	for (int i = 0; i < 8; i++) {
		float age = t - rings[i].z;
		if (rings[i].w <= 0.0 || age < 0.0 || age > 2.4) {
			continue;
		}
		vec2 d = wpos.xz - rings[i].xy;
		float len = length(d);
		float front = age * 1.5;
		float near = smoothstep(0.55, 0.0, abs(len - front)) * (1.0 - age / 2.4) * rings[i].w;
		tilt += d / max(len, 0.02) * sin((len - front) * 16.0) * near * 0.8;
		froth += smoothstep(0.22, 0.0, abs(len - front * 0.4)) * smoothstep(0.7, 0.0, age) * rings[i].w;
	}
	NORMAL_MAP = vec3(clamp(tilt * 0.5 + 0.5, 0.0, 1.0), 1.0);
	NORMAL_MAP_DEPTH = 0.55;
	vec3 n = normalize(NORMAL + (TANGENT * tilt.x + BINORMAL * tilt.y) * 0.30);
	float f = pow(1.0 - clamp(abs(dot(n, VIEW)), 0.0, 1.0), 4.0);
	float murk = 1.0 - exp(-bed * 1.15);
	vec3 body = mix(shallow, deep, murk);
	// Froth: two copies of the noise slide over each other, so it churns, and the edge breathes in and out.
	if (foam > 0.0) {
		float lap = 0.16 + 0.07 * sin(t * 0.8 + wpos.x * 0.35 + wpos.z * 0.27) + wind.z * 0.10;
		float churn = texture(foam_tex, wpos.xz * 1.35 + blow * t * 0.05).r * texture(foam_tex, wpos.zx * 2.1 - vec2(t * 0.043)).g;
		froth += smoothstep(lap, 0.0, bed) * smoothstep(0.02, 0.10, bed + lap * 0.3) * smoothstep(0.08, 0.50, churn) * 0.75 * foam;
		froth += smoothstep(0.55, 1.1, crest) * smoothstep(0.55, 1.0, wind.z) * smoothstep(0.24, 0.5, churn) * foam;
	}
	froth = clamp(froth, 0.0, 1.0);
	float seen = mix(0.72, 0.97, f);
	if (swell > 0.0) {
		seen = clamp(max(murk * 0.93, f), 0.0, 0.985) * smoothstep(0.0, 0.05, bed);
	}
	ROUGHNESS = mix(0.06, 0.8, froth);
	SPECULAR = 0.7;
	float shore = 0.0;
	if (hill_height > 0.0 && FRONT_FACING) {
		vec3 up_ray = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.0)).xyz;
		float ridge = hill_height * (0.75 + 0.5 * texture(foam_tex, normalize(up_ray.xz + 0.0001) * 0.32).r);
		shore = (1.0 - smoothstep(ridge - 0.05, ridge + 0.05, up_ray.y)) * (1.0 - froth);
		SPECULAR *= 1.0 - shore;
	}
	vec3 mirrored = hills * shore * (0.03 + f * 0.97);
#ifdef FINE
	if (FRONT_FACING) {
		// Bend what lies below, and find what stands beyond in the picture already drawn.
		vec2 off = SCREEN_UV + n.xy * vec2(0.022, 0.03) * clamp(bed, 0.0, 1.0);
		float behind = textureLod(depth_tex, off, 0.0).r;
		if (behind > FRAGCOORD.z) {
			off = SCREEN_UV;
		}
		vec3 under = textureLod(screen_tex, off, 0.0).rgb;
		body = mix(under * mix(vec3(1.0), shallow * 3.0, clamp(murk, 0.0, 0.8)), body, seen * (1.0 - f));
		vec3 ray = reflect(-VIEW, n);
		vec3 hit = vec3(0.0);
		float got = 0.0;
		float step_len = 0.45;
		vec3 p = VERTEX;
		for (int i = 0; i < 18; i++) {
			p += ray * step_len;
			step_len *= 1.28;
			vec4 q = PROJECTION_MATRIX * vec4(p, 1.0);
			vec3 s = q.xyz / q.w;
			vec2 uv = s.xy * 0.5 + 0.5;
			if (q.w <= 0.0 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
				break;
			}
			float z = textureLod(depth_tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
			vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(uv, z) * 2.0 - 1.0, 1.0);
#else
			vec4 v = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, z, 1.0);
#endif
			float gap = v.z / v.w - p.z;
			if (gap > 0.0 && gap < step_len * 1.6) {
				hit = textureLod(screen_tex, uv, 1.0).rgb;
				got = smoothstep(0.0, 0.12, min(min(uv.x, 1.0 - uv.x), min(uv.y, 1.0 - uv.y)));
				break;
			}
		}
		float share = clamp(0.04 + f * 0.96, 0.0, 1.0);
		mirrored = mix(mirrored, hit * share, got);
		SPECULAR *= 1.0 - got * 0.8;
		seen = mix(seen, 1.0, got * share);
	}
#endif
	EMISSION = mirrored;
	ALBEDO = mix(body, foam_color, froth * 0.9);
	ALPHA = max(seen, froth * 0.95);
}
