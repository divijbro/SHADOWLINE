shader_type canvas_item;
// Sharpening, camera motion blur, split tone, vignette, health veil and film grain in one full-screen pass.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float vignette = 0.26;
uniform float hurt = 0.0;
uniform float hidden = 0.0;
uniform float grain = 0.025;
uniform float sharpen = 0.0;
uniform vec2 motion = vec2(0.0);

vec3 seen(vec2 uv) {
	return texture(screen, uv).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 c = seen(uv);
	if (dot(motion, motion) > 0.000002) {
		// The middle of the view stays sharp, so aiming never suffers.
		vec2 step_uv = motion * smoothstep(0.05, 0.45, length(uv - 0.5)) / 6.0;
		for (int i = 1; i < 6; i++) {
			c += seen(uv - step_uv * float(i));
		}
		c /= 6.0;
	} else if (sharpen > 0.0) {
		vec2 px = SCREEN_PIXEL_SIZE;
		vec3 n = seen(uv + vec2(0.0, -px.y));
		vec3 s = seen(uv + vec2(0.0, px.y));
		vec3 w = seen(uv + vec2(-px.x, 0.0));
		vec3 e = seen(uv + vec2(px.x, 0.0));
		vec3 lo = min(c, min(min(n, s), min(w, e)));
		vec3 hi = max(c, max(max(n, s), max(w, e)));
		// Never brighter or darker than what is already there, so edges gain no halos.
		c = clamp(c + (c * 4.0 - n - s - w - e) * 0.25 * sharpen, lo, hi);
	}
	vec2 p = uv - 0.5;
	float r = dot(p, p) * 2.0;
	// Split tone: cold shadows, warm lamps.
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	c += mix(vec3(-0.008, 0.001, 0.013), vec3(0.014, 0.004, -0.012), smoothstep(0.10, 0.75, l)) * smoothstep(0.0, 0.12, l);
	c = mix(c, vec3(l), hurt * 0.75);
	c *= 1.0 - smoothstep(0.12, 1.0, r) * (vignette + hidden * 0.35);
	c = mix(c, vec3(0.42, 0.10, 0.03), hurt * smoothstep(0.15, 0.8, r) * 0.55);
	float n = fract(sin(dot(floor(FRAGCOORD.xy) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(c + (n - 0.5) * grain * (1.0 - l * 0.6), 1.0);
}
