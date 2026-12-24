shader_type canvas_item;

// 月见湖水面（受光照，夜色由 CanvasModulate 统一压暗）。
// field：A=是否有水，R=离岸距离×3，G=流速，B=流向（0..255 对应 0..2π）。
// 输出的每个颜色都是月见调色板里的 water 色阶，不做半透明混合。
// 动画都按 12 帧/秒取整，像手绘像素动画一样一格一格地动。

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(640.0, 360.0);

const vec3 W0 = vec3(0.063, 0.106, 0.180); // 101b2e
const vec3 W1 = vec3(0.082, 0.145, 0.243); // 15253e
const vec3 W2 = vec3(0.110, 0.196, 0.314); // 1c3250
const vec3 W3 = vec3(0.145, 0.263, 0.392); // 254364
const vec3 W4 = vec3(0.200, 0.349, 0.482); // 33597b
const vec3 W5 = vec3(0.290, 0.451, 0.576); // 4a7393
const vec3 W6 = vec3(0.416, 0.576, 0.671); // 6a93ab
const vec3 W7 = vec3(0.616, 0.741, 0.769); // 9dbdc4
const vec3 W8 = vec3(0.843, 0.902, 0.863); // d7e6dc

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

vec4 cell(vec2 p) {
	return texture(field, (p + 0.5) / art_size);
}

vec3 ramp(int i) {
	if (i <= 0) return W0;
	if (i == 1) return W1;
	if (i == 2) return W2;
	if (i == 3) return W3;
	if (i == 4) return W4;
	if (i == 5) return W5;
	if (i == 6) return W6;
	if (i == 7) return W7;
	return W8;
}

void fragment() {
	vec2 px = floor(UV * art_size);
	vec4 f = cell(px);
	if (f.a < 0.5) {
		discard;
	}
	float t = floor(TIME * 12.0) / 12.0;
	float depth = f.r * 255.0 / 3.0;           // 离岸像素数
	float speed = f.g;
	float b = bayer4(px);

	// 深度分层：岸边浅、湖心深，交界用有序抖动错开一两个像素。
	float d = depth + (hash(floor(px / vec2(3.0, 2.0)) + 17.0) - 0.5) * 3.0;
	int idx = d < 3.0 ? 6 : (d < 7.0 ? 5 : (d < 15.0 ? 4 : (d < 52.0 ? 3 : 2)));

	// 远处的水面映着天光，比近岸亮一点；水草在浅水里压出暗影。
	float far = 1.0 - clamp(UV.y * art_size.y / 470.0, 0.0, 1.0);
	if (far > 0.55 + (hash(floor(px / vec2(4.0, 2.0)) + 3.0) - 0.5) * 0.12 && idx <= 3) {
		idx += 1;
	}
	if (speed < 0.02 && f.b > 0.02) {
		float sway = floor(sin(TIME * 0.9 + px.y * 0.3) * 1.2);
		vec4 g = cell(px + vec2(sway, 0.0));
		if (g.b > 0.02 && g.g < 0.02 && hash(px * 0.5 + 9.0) < 0.35 + f.b * 0.8) {
			idx = max(idx - 1, 2);
		}
	}
	if (speed > 0.02) {
		// 溪水：顺着流向拉长的条纹。
		float ang = f.b * 6.2831853;
		vec2 dir = vec2(cos(ang), sin(ang));
		vec2 side = vec2(-dir.y, dir.x);
		float along = dot(px, dir) - t * (20.0 + speed * 50.0);
		float across = floor(dot(px, side) * 0.5);
		float h = hash(vec2(floor(along / 5.0), across));
		idx = h > 0.72 ? 7 : (h > 0.4 ? 6 : 5);
		if (speed > 0.95) {
			idx = hash(px + floor(TIME * 12.0)) > 0.35 ? 8 : 7; // 落差处翻白
		}
	} else {
		// 静水：一行行短横纹，慢慢左右漂，偶尔闪一下。
		float row = px.y;
		float drift = t * (1.5 + hash(vec2(row, 3.0)) * 2.5) * (hash(vec2(row, 9.0)) > 0.5 ? 1.0 : -1.0);
		float seg = floor((px.x + drift) / 7.0);
		float h = hash(vec2(seg, row));
		float life = sin(TIME * (0.6 + hash(vec2(seg, row + 1.0)) * 1.2) + h * 40.0);
		if (h > 0.86 && life > 0.1 && mod(row, 3.0) == 0.0) {
			idx += depth > 9.0 ? 2 : 1;
		}
	}

	// 南岸（陆地在下方）的白色水线，像浪轻轻拍岸。
	vec4 below = cell(px + vec2(0.0, 1.0));
	vec4 below2 = cell(px + vec2(0.0, 2.0));
	if (below.a < 0.5) {
		idx = hash(vec2(floor((px.x + t * 3.0) / 3.0), 1.0)) > 0.35 ? 7 : 6;
	} else if (below2.a < 0.5 && speed < 0.02) {
		idx = max(idx, 6);
	}
	// 左右与北边贴岸处压暗一格，岸线更清楚。
	if (cell(px + vec2(0.0, -1.0)).a < 0.5 || cell(px + vec2(1.0, 0.0)).a < 0.5 || cell(px + vec2(-1.0, 0.0)).a < 0.5) {
		if (below.a > 0.5) idx = 3;
	}
	COLOR = vec4(ramp(idx), 1.0);
}
