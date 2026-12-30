shader_type sky;
// Sky for matches: sun, moon, stars and clouds follow world/climate.gd. Nothing reads the shader clock, so
// every player sees the same clouds.
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 glow : source_color;
uniform float glow_k = 0.5;
uniform vec3 sun_color : source_color;
uniform float sun_power = 1.0;
uniform float moon = 0.0;
uniform float stars = 0.0;
uniform float cover = 0.5;
uniform float grey = 0.0;
// What moves every frame comes in as globals: changing a sky's own values makes the engine blur its whole
// reflection again, which is far too much work to do each frame.
global uniform vec4 sky_sun;
global uniform vec4 sky_moon;
global uniform vec4 sky_flash;
global uniform vec4 sky_drift;
#define sun_dir sky_sun.xyz
#define moon_dir sky_moon.xyz
#define flash_dir sky_flash.xyz
#define flash sky_flash.w
#define drift sky_drift.xy
#define clock sky_drift.z
uniform float energy = 1.0;
// Rain and fog swallow the sky exactly as they swallow the hills in front of it.
uniform float haze = 0.0;
uniform vec3 haze_color : source_color = vec3(0.5);
// Steps through the cloud layer. 0 draws one flat deck, for phones.
uniform int steps = 0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Broad banks first, then rounded heaps on them, then a little grain. The heaps are folded noise, which gives
// cloud its cauliflower outline. Under a few clouds the banks count for more, so they gather and leave clear sky.
float puffs(vec2 uv) {
	float bank = textureLod(noise_tex, uv * 0.045 + drift, 0.0).r;
	float heap = textureLod(noise_tex, uv.yx * 0.13 + drift * 1.7, 0.0).g;
	float knob = 1.0 - abs(textureLod(noise_tex, uv * 0.31 + drift * 2.6, 0.0).r * 2.0 - 1.0);
	float grain = 1.0 - abs(textureLod(noise_tex, uv.yx * 0.83 + drift * 4.0, 0.0).b * 2.0 - 1.0);
	return bank * 0.46 + heap * 0.36 + knob * 0.12 + grain * 0.06;
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 flat_d = normalize(vec3(d.x, 0.0, d.z) + 0.0001);
	float side = max(dot(flat_d, normalize(vec3(sun_dir.x, 0.0, sun_dir.z) + 0.0001)), 0.0);
	float to_sun = max(dot(d, sun_dir), 0.0);
	vec3 c = mix(horizon, zenith, pow(up, 0.42));
	c += glow * glow_k * (pow(side, 2.5) * exp(-up * 5.0) + 0.35 * exp(-up * 9.0));
	c += sun_color * sun_power * (pow(to_sun, 6.0) * 0.05 + pow(to_sun, 60.0) * 0.14);
	if (d.y > -0.02 && !AT_CUBEMAP_PASS) {
		c += sun_color * smoothstep(0.99985, 0.99995, to_sun) * sun_power * 9.0;
		if (stars > 0.01) {
			vec3 cell = floor(d * 170.0);
			float seed = hash(cell);
			float dot_s = smoothstep(0.55, 0.0, length(fract(d * 170.0) - 0.5));
			float twinkle = 0.7 + 0.3 * sin(clock * 2.2 + seed * 900.0);
			c += mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.86, 0.7), fract(seed * 77.0)) * step(0.9955, seed) * dot_s * (0.4 + 2.2 * fract(seed * 311.0)) * twinkle * stars * smoothstep(0.0, 0.25, d.y);
			// The Milky Way: a faint, broken band.
			float band = exp(-pow(dot(d, normalize(vec3(0.5, 0.45, 0.74))) * 4.5, 2.0));
			c += vec3(0.10, 0.12, 0.19) * band * stars * textureLod(noise_tex, d.xz * 0.9 + d.y, 1.0).r * 0.9;
		}
	}
	if (moon > 0.01) {
		float m = dot(d, moon_dir);
		vec3 right = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.01)));
		vec2 on = vec2(dot(d, right), dot(d, cross(right, moon_dir))) * 30.0;
		float disc = smoothstep(1.0, 0.94, length(on)) * step(0.0, m);
		float seas = textureLod(noise_tex, on * 0.16 + 0.4, 1.0).r;
		c = mix(c, vec3(0.86, 0.90, 1.0) * (0.55 + seas * 0.9) * 1.3, disc * moon);
		c += vec3(0.42, 0.52, 0.78) * (pow(max(m, 0.0), 220.0) * 0.30 + pow(max(m, 0.0), 14.0) * 0.045) * moon;
	}
	if (d.y > 0.0) {
		vec3 high = mix(zenith, horizon, 0.6);
		vec3 key = moon_dir * step(sun_dir.y, -0.06) + sun_dir * step(-0.06, sun_dir.y);
		vec3 light = mix(sun_color, vec3(1.0, 0.93, 0.80), 0.45) * min(sun_power, 1.8) * 0.42 + glow * glow_k * 0.35 + vec3(0.30, 0.37, 0.55) * moon * 0.22;
		// Cloud is white: it shows the light that falls on it, with only a little of the blue behind it.
		float bare = dot(high, vec3(0.3, 0.55, 0.15));
		vec3 plain = mix(vec3(bare) * vec3(0.98, 1.0, 1.0), high, 0.10);
		vec3 bright = plain * 1.25 + light;
		vec3 shade = plain * mix(0.80, 0.42, grey);
		// Even a clear day has a few clouds.
		float edge = min(1.0 - cover, 0.71);
		// Thin high cloud: soft veils drawn out along the wind, with finer threads in them.
		vec2 hv = d.xz / (d.y + 0.30);
		vec2 along = vec2(dot(hv, vec2(0.8, 0.6)), dot(hv, vec2(-0.6, 0.8)));
		along.y += textureLod(noise_tex, along * 0.03, 3.0).b * 1.2;
		float streak = textureLod(noise_tex, along * vec2(0.030, 0.085) + drift * 0.7, 3.0).g * 0.72 + textureLod(noise_tex, along * vec2(0.05, 0.40) + drift * 0.8, 2.0).r * 0.28;
		c = mix(c, bright, smoothstep(0.48, 0.86, streak) * smoothstep(0.04, 0.35, d.y) * 0.34 * (1.0 - grey));
		vec2 uv = d.xz / (d.y + 0.30);
		vec2 toward = key.xz * 0.05;
		float a = 0.0;
		vec3 cc = vec3(0.0);
		if (steps == 0 || AT_CUBEMAP_PASS) {
			float n = puffs(uv);
			a = smoothstep(edge - 0.10, edge + 0.16, n);
			float lit = clamp((n - puffs(uv + toward)) * 4.0 + 0.5, 0.0, 1.0);
			float thick = smoothstep(edge, edge + 0.42, n);
			cc = mix(shade, bright, lit * 0.6 + (1.0 - thick) * 0.4);
		} else {
			// Walk up through the layer. Cloud is widest low down and domed on top, and each step is lit by how
			// much cloud lies between it and the sun.
			float open = 1.0;
			float jitter = hash(vec3(FRAGCOORD.xy, 1.0)) / float(steps);
			for (int i = 0; i < steps; i++) {
				float h = (float(i) + 0.5) / float(steps) + jitter * 0.6;
				vec2 p = uv * (1.0 + h * 0.028);
				float n = puffs(p) - h * h * 0.16;
				// Air tears at the edges: finer wisps are cut out where the cloud is thin, never from its heart.
				if (n > edge - 0.12 && n < edge + 0.26) {
					n -= (1.0 - textureLod(noise_tex, p * 2.9 + drift * 5.0, 0.0).g) * 0.07 * smoothstep(edge + 0.26, edge - 0.02, n);
				}
				n += 0.035;
				float dens = smoothstep(edge - 0.06, edge + 0.20, n);
				if (dens > 0.01) {
					float block = smoothstep(edge - 0.05, edge + 0.32, puffs(p + toward * (1.2 - h)) - h * 0.10);
					vec3 s = mix(shade, bright, clamp((1.0 - block) * 0.75 + h * 0.45, 0.0, 1.0));
					float soak = 1.0 - exp(-dens * 5.0 / float(steps));
					cc += s * soak * open;
					open *= 1.0 - soak;
				}
			}
			a = 1.0 - open;
			cc /= max(a, 0.001);
			a = clamp(a * 1.08, 0.0, 1.0);
		}
		// Sunlight leaks round thin edges near the sun.
		cc += sun_color * sun_power * pow(to_sun, 10.0) * (1.0 - a) * 0.6;
		cc += glow * glow_k * pow(side, 2.0) * exp(-up * 3.4) * 0.30;
		float veil = smoothstep(0.0, 0.12, d.y);
		cc += vec3(0.75, 0.82, 1.0) * flash * (0.25 + 1.6 * pow(max(dot(d, flash_dir), 0.0), 6.0));
		c = mix(c, cc, a * veil * mix(0.94, 0.99, grey));
	}
	c = mix(c, horizon + glow * glow_k * pow(side, 3.0) * 0.5, exp(-up * 13.0) * 0.6);
	c = mix(c * energy, haze_color, haze * mix(1.0, 0.8, up));
	c += vec3(0.5, 0.6, 0.85) * flash * (0.12 + 0.5 * haze * pow(max(dot(d, flash_dir), 0.0), 3.0));
	COLOR = c;
}
