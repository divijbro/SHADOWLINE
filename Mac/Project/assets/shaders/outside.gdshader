shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// What is seen through the windows of a map that has no land of its own: a picture of the valley all the way
// round, under the sky of the moment. It is looked up by direction, so it stays put behind the glass like
// anything far away, and costs two or three texture reads where a real valley would cost a thousand draws.
uniform sampler2D valley : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith = vec3(0.1, 0.2, 0.5);
uniform vec3 horizon = vec3(0.5, 0.6, 0.7);
uniform vec3 light = vec3(1.0);
uniform vec3 haze_color = vec3(0.6);
uniform float haze = 0.2;
uniform float cover = 0.4;
uniform float flash = 0.0;
uniform vec2 drift = vec2(0.0);
// The photograph spans 60 degrees of height. It is hung at half size, as if from further back, so that ridges and
// sky fit into a window. It therefore goes round twice, which two opposite walls never show at once.
const float LOW = -0.24;
const float SPAN = 0.52360;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 d = normalize(wpos - CAMERA_POSITION_WORLD);
	float up = asin(clamp(d.y, -1.0, 1.0));
	vec3 sky = mix(horizon, zenith, smoothstep(0.0, 0.9, max(d.y, 0.0)));
	vec2 c = d.xz / max(d.y + 0.12, 0.12) * 0.16 + drift;
	float cloud = texture(noise_tex, c).r * 0.65 + texture(noise_tex, c * 2.7 + 0.3).r * 0.35;
	cloud = smoothstep(0.78 - cover * 0.62, 1.02 - cover * 0.55, cloud) * smoothstep(0.02, 0.22, d.y);
	sky = mix(sky, haze_color * 1.25 + light * 0.10, cloud * 0.85);
	// atan jumps once round the circle, which would pick the smallest mipmap there: the level is worked out by hand.
	vec2 at = vec2(atan(d.x, -d.z) / 3.1415927, 1.0 - (up - LOW) / SPAN);
	vec2 step_ = fwidth(d.xz) * 1304.0;
	vec4 land = textureLod(valley, vec2(at.x, clamp(at.y, 0.002, 0.998)), max(log2(max(step_.x, step_.y)), 0.0));
	// Past the top of the picture there is only sky.
	land.a *= step(0.004, at.y);
	vec3 slope = mix(land.rgb * light * 0.82, haze_color, haze * (0.45 + 0.55 * smoothstep(0.05, 0.25, up)));
	vec3 seen = mix(sky, slope, land.a);
	// Old glass: a little grey, and never quite clean.
	float grime = texture(noise_tex, UV * 0.7 + floor(wpos.xz) * 0.13).r;
	seen = mix(seen, haze_color * 0.9, 0.05 + 0.10 * grime);
	ALBEDO = seen + vec3(0.8, 0.88, 1.0) * flash * 1.6;
}
