// What the weather does to every surface. Values come from world/living_sky.gd and are zero everywhere else.
// rain_now: rain 0..1, puddles 0..1, match clock in seconds, wetness 0..1 under open sky.
global uniform vec4 rain_now;
// cloud_now: drift of the cloud noise (xy), its edge (z), how strongly clouds shade the ground (w).
global uniform vec4 cloud_now;
// The highest solid thing above each half metre of the map: what is under a roof stays dry.
global uniform sampler2D cover_map : filter_nearest, repeat_disable;
global uniform vec4 cover_box;

float roof_at(vec2 xz) {
	vec2 uv = (xz - cover_box.xy) * cover_box.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0 || cover_box.z == 0.0) {
		return -1000.0;
	}
	return textureLod(cover_map, uv, 0.0).r;
}

float open_sky(vec3 p) {
	return smoothstep(-0.75, -0.45, p.y - roof_at(p.xz));
}

float cloud_shade(vec3 p, sampler2D noise) {
	if (cloud_now.w < 0.01) {
		return 1.0;
	}
	float n = textureLod(noise, p.xz * 0.0042 + cloud_now.xy * 3.0, 2.0).r;
	return 1.0 - cloud_now.w * smoothstep(cloud_now.z - 0.04, cloud_now.z + 0.10, n);
}

float rain_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Rings where drops land: how far to tilt the surface. One ring per cell, each on its own clock.
vec2 rain_rings(vec2 xz, float rain) {
	vec2 sum = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 p = xz * (layer == 0 ? 3.1 : 4.7) + float(layer) * 7.3;
		vec2 cell = floor(p);
		float r = rain_hash(cell);
		float t = rain_now.z * (0.9 + r * 0.7) + r * 17.0;
		float turn = floor(t);
		if (rain_hash(cell + turn * 0.37) > rain) {
			continue;
		}
		float age = t - turn;
		vec2 mid = vec2(rain_hash(cell + turn * 1.7), rain_hash(cell + turn * 2.9 + 4.0)) * 0.5 + 0.25;
		vec2 d = fract(p) - mid;
		float len = length(d);
		float wave = sin((len - age * 0.42) * 42.0) * smoothstep(0.07, 0.0, abs(len - age * 0.42)) * (1.0 - age);
		sum += d / max(len, 0.01) * wave;
	}
	return sum;
}
