shader_type canvas_item;
render_mode unshaded;

// The moon reflected in the lake: a small disc whose rows ripple sideways by
// whole pixels, a dithered cool halo, and a few silver glints. Only over
// water, only at night; unshaded so the night tint does not dim it.

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(640.0, 360.0);
uniform float level = 0.5;
uniform float night : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(165.0, 236.0);
uniform float radius = 7.0;

varying vec2 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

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
	if (night < 0.02 || f.r >= max(level, f.g)) {
		discard;
	}
	float wob = floor(sin(TIME * 1.1 + px.y * 0.9) * 0.8 + 0.5);
	vec2 q = px - center - vec2(wob, 0.0);
	q.y *= 1.2;
	float r = length(q);
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (r < radius) {
		bool crease = abs(q.y) > 1.5 && abs(q.y) < radius - 1.0 && hash(vec2(px.y, floor(TIME * 0.8))) > 0.9;
		col = r < radius * 0.55 ? vec3(1.0, 0.922, 0.341) : vec3(1.0, 0.784, 0.145);   // ffeb57 / ffc825
		if (crease) {
			col = vec3(1.0, 0.635, 0.078);                                             // ffa214
		}
		a = 1.0;
	} else if (r < radius * 2.6 && bayer4(px) < (1.0 - (r - radius) / (radius * 1.6)) * 0.45) {
		col = vec3(0.0, 0.412, 0.667);                                                 // halo 0069aa: a faint glow, not a grid
		a = 1.0;
	}
	vec2 size = vec2(5.0, 4.0);
	vec2 cid = floor(px / size);
	float hh = hash(cid + 11.0);
	float ring = length((cid * size + size * 0.5 - center) * vec2(1.0, 1.2));
	if (hh < 0.4 && ring > radius * 1.5 && ring < radius * 6.0) {
		vec2 spot = cid * size + floor(vec2(hash(cid + 2.0) * size.x, hash(cid + 5.0) * size.y));
		float tw = pow(max(0.0, sin(TIME * (0.7 + hh * 2.0) + hh * 60.0)), 12.0);
		if (tw > 0.5 && px == spot) {
			col = vec3(0.780, 0.812, 0.867);                                           // c7cfdd
			a = 1.0;
		}
	}
	if (a < 0.5 || bayer4(px + 7.0) > night) {
		discard;
	}
	COLOR = vec4(col, 1.0);
}
