shader_type canvas_item;

// Reflection of a standing prop or the hero: a copy mirrored about its foot
// line, kept only over water, each row swayed by a whole pixel, tinted with a
// dark water blue and dithered (not alpha-blended) so it stays pixel art.
// Lit, so the time-of-day colour and lantern light apply.

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(640.0, 360.0);
uniform float level = 0.5;
uniform float foot_y = 0.0;
uniform float fade_len = 60.0;

varying vec2 world_pos;

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 px = floor(world_pos);
	vec4 f = texture(field, (px + 0.5) / art_size);
	float surface = max(level, f.g);
	if (f.r >= surface || surface - f.r < 0.01) {
		discard;
	}
	float wob = floor(sin(TIME * 1.3 + px.y * 0.8) * 0.9 + 0.5);
	vec4 c = texture(TEXTURE, UV + vec2(wob * TEXTURE_PIXEL_SIZE.x, 0.0));
	if (c.a < 0.5) {
		discard;
	}
	float fade = 1.0 - clamp((px.y - foot_y) / fade_len, 0.0, 1.0);
	if (bayer4(px) > fade * 0.85) {
		discard;
	}
	// Two-tone reflection: light parts read as mid water, dark parts as deep.
	float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	COLOR = vec4(lum > 0.45 ? vec3(0.0, 0.412, 0.667) : vec3(0.0, 0.224, 0.427), 1.0);
}
