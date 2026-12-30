shader_type canvas_item;
// Vignette, low-health desaturation, exposure veil and optional film grain. One full-screen pass.
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float vignette = 0.32;
uniform float hurt = 0.0;
uniform float hidden = 0.0;
uniform float grain = 0.025;

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	vec2 p = SCREEN_UV - 0.5;
	float r = dot(p, p) * 2.0;
	// Split tone: cold shadows, warm lamps.
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	c += mix(vec3(-0.010, 0.000, 0.014), vec3(0.016, 0.004, -0.014), smoothstep(0.10, 0.75, l)) * smoothstep(0.0, 0.12, l);
	c = mix(c, vec3(l), hurt * 0.75);
	c *= 1.0 - smoothstep(0.12, 1.0, r) * (vignette + hidden * 0.35);
	c = mix(c, vec3(0.42, 0.10, 0.03), hurt * smoothstep(0.15, 0.8, r) * 0.55);
	float n = fract(sin(dot(floor(FRAGCOORD.xy) + fract(TIME) * 61.0, vec2(12.9898, 78.233))) * 43758.5453);
	COLOR = vec4(c + (n - 0.5) * grain, 1.0);
}
