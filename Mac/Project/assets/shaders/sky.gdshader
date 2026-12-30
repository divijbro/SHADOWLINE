shader_type sky;
uniform vec3 zenith : source_color = vec3(0.02, 0.04, 0.09);
uniform vec3 horizon : source_color = vec3(0.16, 0.2, 0.28);
uniform vec3 glow_color : source_color = vec3(0.9, 0.45, 0.2);
uniform float glow_strength = 0.5;
uniform vec3 cloud_lit : source_color = vec3(0.3, 0.33, 0.4);
uniform vec3 cloud_dark : source_color = vec3(0.04, 0.05, 0.08);
uniform float cloud_cover = 0.55;
uniform float stars = 0.5;
uniform float aurora = 0.0;
uniform float moon = 0.0;
uniform float energy = 1.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float density(vec2 uv) {
	return textureLod(noise_tex, uv * 0.030 + TIME * 0.0006, 0.0).r * 0.62 + textureLod(noise_tex, uv * 0.085 - TIME * 0.0008, 0.0).g * 0.27
		+ textureLod(noise_tex, uv * 0.23 + TIME * 0.0010, 0.0).r * 0.11;
}

void sky() {
	vec3 d = EYEDIR;
	float up = max(d.y, 0.0);
	vec3 c = mix(horizon, zenith, pow(up, 0.45));
	vec3 sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 0.1, -1.0);
	float side = max(dot(normalize(vec3(d.x, 0.0, d.z) + 0.0001), normalize(vec3(sun.x, 0.0, sun.z) + 0.0001)), 0.0);
	c += glow_color * glow_strength * pow(side, 3.0) * exp(-up * 6.0);
	if (d.y > 0.0) {
		vec3 cell = floor(d * 190.0);
		float s = step(0.9972, hash(cell)) * smoothstep(0.55, 0.0, length(fract(d * 190.0) - 0.5));
		c += vec3(0.8, 0.88, 1.0) * s * stars * smoothstep(0.02, 0.35, d.y) * (0.6 + 0.4 * sin(TIME * 2.0 + cell.x));
		if (aurora > 0.0) {
			vec2 a = d.xz / (d.y + 0.22);
			float band = texture(noise_tex, vec2(a.x * 0.11 + TIME * 0.0016, a.y * 0.022)).r;
			float ray = texture(noise_tex, vec2(a.x * 0.8 + band * 0.9, TIME * 0.004)).b;
			float curtain = smoothstep(0.44, 0.60, band) * smoothstep(0.82, 0.60, band) * (0.35 + ray);
			c += mix(vec3(0.05, 0.75, 0.45), vec3(0.35, 0.2, 0.8), smoothstep(0.25, 0.8, d.y)) * curtain * aurora * smoothstep(0.04, 0.3, d.y);
		}
		if (moon > 0.0) {
			float m = dot(d, sun);
			c += vec3(0.85, 0.9, 1.0) * (smoothstep(0.99975, 0.99985, m) * 2.5 + pow(max(m, 0.0), 900.0) * 0.35 + pow(max(m, 0.0), 40.0) * 0.05) * moon;
		}
		// Two decks: torn cumulus below, thin streaks above. Each is lit by how much cloud lies towards the sun.
		vec2 toward = normalize(sun.xz + 0.0001) * 0.045;
		vec2 hv = d.xz / (d.y + 0.30);
		float streak = texture(noise_tex, vec2(dot(hv, vec2(0.8, 0.6)) * 0.035, dot(hv, vec2(-0.6, 0.8)) * 0.21) + TIME * 0.0006).g;
		c = mix(c, cloud_lit * 1.15 + glow_color * glow_strength * pow(side, 2.0) * 0.5, smoothstep(0.50, 0.82, streak) * smoothstep(0.06, 0.4, d.y) * 0.45);
		vec2 uv = d.xz / (d.y + 0.34);
		float n = density(uv);
		float cl = smoothstep(1.0 - cloud_cover - 0.08, 1.0 - cloud_cover + 0.20, n);
		float through = clamp((n - density(uv + toward)) * 4.0 + 0.5, 0.0, 1.0);
		float thick = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.40, n);
		vec3 warm = glow_color * glow_strength * (0.05 + 0.95 * pow(side, 2.0)) * exp(-up * 2.6);
		vec3 cc = mix(cloud_dark, cloud_lit, through * 0.55 + (1.0 - thick) * 0.45) + warm * through * 0.8;
		c = mix(c, cc, cl * smoothstep(0.0, 0.14, d.y) * mix(0.72, 0.97, thick));
	}
	// Air near the ground thickens towards the horizon.
	c = mix(c, horizon + glow_color * glow_strength * pow(side, 3.0) * 0.6, exp(-up * 14.0) * 0.6);
	COLOR = c * energy;
}
