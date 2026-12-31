shader_type canvas_item;
// Sharpening, camera motion blur, split tone, vignette, health veil and film grain in one full-screen pass.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float vignette = 0.26;
uniform float hurt = 0.0;
uniform float hidden = 0.0;
uniform float grain = 0.025;
uniform float sharpen = 0.0;
uniform vec2 motion = vec2(0.0);
// Light shafts: where the sun is on screen, and how strong. Steps come from the graphics preset.
uniform vec2 sun_at = vec2(0.5);
uniform vec3 sun_ray = vec3(0.0);
uniform int ray_steps = 0;
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
// Colour look chosen by the player. contrast pivots round middle grey; split is how far shadows and lights part.
uniform float contrast = 1.0;
uniform float split = 1.0;
uniform float underwater = 0.0;
uniform float clock = 0.0;

vec3 seen(vec2 uv) {
	return texture(screen, uv).rgb;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	if (underwater > 0.0) {
		uv += vec2(sin(uv.y * 21.0 + clock * 1.7), cos(uv.x * 17.0 + clock * 1.3)) * 0.0022 * underwater;
	}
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
	if (ray_steps > 0 && dot(sun_ray, vec3(1.0)) > 0.01) {
		// Bright sky smeared away from the sun: whatever stands in front of it leaves a shaft of shade.
		vec2 to = (sun_at - uv) * 0.72 / float(ray_steps);
		float jitter = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
		float sum = 0.0;
		for (int i = 0; i < ray_steps; i++) {
			vec2 q = uv + to * (float(i) + jitter);
			vec3 s = textureLod(screen, clamp(q, 0.001, 0.999), 0.0).rgb;
			sum += smoothstep(0.62, 0.95, dot(s, vec3(0.35, 0.5, 0.15))) * (1.0 - float(i) / float(ray_steps) * 0.6);
		}
		float near = 1.0 - smoothstep(0.1, 1.1, length((sun_at - uv) * vec2(1.6, 1.0)));
		vec3 beam = sun_ray * sum / float(ray_steps) * near * near;
		c = 1.0 - (1.0 - clamp(c, 0.0, 1.0)) * (1.0 - clamp(beam, 0.0, 0.6));
	}
	float grey_c = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(vec3(grey_c), c, saturation) * tint;
	c = max((c - 0.42) * contrast + 0.42, vec3(0.0));
	if (underwater > 0.0) {
		c = mix(c, vec3(0.10, 0.34, 0.36) * (0.35 + grey_c * 1.4), underwater * 0.45);
	}
	vec2 p = uv - 0.5;
	float r = dot(p, p) * 2.0;
	// Split tone: cold shadows, warm lamps.
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	c += mix(vec3(-0.006, 0.002, 0.007), vec3(0.014, 0.004, -0.012), smoothstep(0.10, 0.75, l)) * smoothstep(0.0, 0.12, l) * split;
	c = mix(c, vec3(l), hurt * 0.75);
	c *= 1.0 - smoothstep(0.12, 1.0, r) * (vignette + hidden * 0.35);
	c = mix(c, vec3(0.42, 0.10, 0.03), hurt * smoothstep(0.15, 0.8, r) * 0.55);
	float n = fract(sin(dot(floor(FRAGCOORD.xy) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(c + (n - 0.5) * grain * (1.0 - l * 0.6), 1.0);
}
