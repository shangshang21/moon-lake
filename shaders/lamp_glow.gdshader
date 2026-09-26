shader_type canvas_item;
render_mode unshaded;

// Lamplight that shifts HUE instead of adding brightness: inside the pool the
// scene's colour is pulled towards warm orange (keeping its luminance), so
// green grass turns amber rather than neon yellow-green. The falloff is
// stepped and Bayer-dithered so the pool's edge stays on the pixel grid.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength = 0.0;
uniform vec3 warm = vec3(1.0, 0.64, 0.34);

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	d.y *= 1.35;                                   // pools lie flat on the ground
	float r = length(d);
	vec2 px = floor(FRAGCOORD.xy);
	float q = (1.0 - r) * strength + (bayer4(px) - 0.5) * 0.22;
	float amount = q > 0.62 ? 0.85 : (q > 0.36 ? 0.55 : (q > 0.14 ? 0.28 : 0.0));
	if (r > 1.0 || amount <= 0.0) {
		discard;
	}
	vec3 s = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(s, vec3(0.3, 0.59, 0.11));
	vec3 lit = warm * (lum * 1.55 + 0.12);
	COLOR = vec4(mix(s, lit, amount), 1.0);
}
