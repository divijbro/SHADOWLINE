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
		vec2 uv = d.xz / (d.y + 0.16);
		float n = texture(noise_tex, uv * 0.055 + TIME * 0.0011).r * 0.62 + texture(noise_tex, uv * 0.17 - TIME * 0.0017).g * 0.38;
		float cl = smoothstep(1.0 - cloud_cover - 0.12, 1.0 - cloud_cover + 0.22, n);
		float shade = smoothstep(0.35, 0.8, texture(noise_tex, uv * 0.08 + 0.03).r);
		vec3 cc = mix(cloud_dark, cloud_lit, shade) + glow_color * glow_strength * pow(side, 2.0) * 0.35 * exp(-up * 3.0);
		c = mix(c, cc, cl * smoothstep(0.0, 0.16, d.y) * 0.94);
	}
	COLOR = c * energy;
}
