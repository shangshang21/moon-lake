shader_type canvas_item;
render_mode unshaded;

// 月亮在湖面上拉出的一道碎光：一列横向短光条，越靠近岸越宽、越碎；
// 另外湖面上零星落几颗会闪的星星。
// 不受夜色压暗（unshaded），只在夜里出现；出现和消失用抖动渐入，不做半透明。

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(640.0, 360.0);
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float column_x = 300.0;
uniform float top_y = 0.0;
uniform float bottom_y = 228.0;

const vec3 M1 = vec3(0.984, 0.973, 0.933); // fbf8ee
const vec3 M0 = vec3(0.914, 0.902, 0.847); // e9e6d8
const vec3 W8 = vec3(0.843, 0.902, 0.863); // d7e6dc
const vec3 W7 = vec3(0.616, 0.741, 0.769); // 9dbdc4

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

// 返回 0 表示这里没有光；否则 1..4 对应 W7、W8、M0、M1。
int moon_column(vec2 px) {
	float k = clamp((px.y - top_y) / (bottom_y - top_y), 0.0, 1.0);
	// 光带的宽度一行一行在变，整条光柱跟着水纹左右晃。
	float wobble = sin(px.y * 0.21 + TIME * 0.9) * 0.35 + sin(px.y * 0.057 - TIME * 0.5) * 0.4;
	float half_w = mix(3.0, 64.0, pow(k, 1.7)) * (0.8 + wobble * 0.5);
	float sway = sin(TIME * 0.6 + px.y * 0.045) * mix(2.0, 7.0, k) + sin(TIME * 1.7 + px.y * 0.31) * 1.5;
	float dx = abs(px.x - column_x - floor(sway));
	if (dx > half_w * 1.5) return 0;
	// 中段断开两截：远处一条细光，近岸散开成扇形
	if ((k > 0.34 && k < 0.42) || (k > 0.58 && k < 0.62)) {
		if (hash(vec2(floor(px.y / 2.0), floor(TIME * 1.5))) > 0.12) return 0;
	}
	float tick = floor(TIME * 5.0);
	float rowband = floor(px.y / 2.0);
	if (mod(px.y, 2.0) == 1.0 && hash(vec2(rowband, 7.0)) > 0.15) return 0;
	// 近岸更碎：越往下，越多的行整行留空
	if (hash(vec2(rowband, floor(tick / 4.0) + 2.0)) > mix(0.75, 0.55, k)) return 0;
	float seg_len = mix(3.0, 14.0, hash(vec2(rowband, floor(tick / 2.0) * 0.37)));
	float jitter = floor(hash(vec2(rowband, tick)) * seg_len);
	float local = px.x - column_x + jitter + 400.0;
	float gap = mix(1.0, 4.0, k * hash(vec2(rowband, 3.0)));
	if (mod(local, seg_len + gap) >= seg_len) return 0;
	float h = hash(vec2(floor(local / (seg_len + gap)), rowband + tick * 0.13));
	float core = 1.0 - dx / half_w;
	float pick = h * 0.9 + core * 0.7 - 0.22 - k * 0.1;
	if (pick > 0.92) return 4;
	if (pick > 0.7) return 3;
	if (pick > 0.5) return 2;
	if (pick > 0.36 && dx < half_w) return 1;
	return 0;
}

// 湖面上的星点。
int star(vec2 px, float depth) {
	vec2 cs = vec2(9.0, 7.0);
	vec2 cid = floor(px / cs);
	float hh = hash(cid + 31.0);
	if (hh > 0.22 || depth < 6.0) return 0;
	vec2 spot = cid * cs + floor(vec2(hash(cid + 2.0) * cs.x, hash(cid + 5.0) * cs.y));
	float tw = sin(TIME * (0.8 + hh * 3.0) + hh * 50.0);
	if (px != spot || tw < 0.55) return 0;
	return tw > 0.85 ? 2 : 1;
}

void fragment() {
	vec2 px = floor(UV * art_size);
	vec4 f = texture(field, (px + 0.5) / art_size);
	int level = 0;
	if (f.a > 0.5 && strength > 0.01 && f.g < 0.02) {
		level = moon_column(px);
		if (level == 0) {
			level = star(px, f.r * 255.0 / 3.0);
		}
		if (bayer4(px + 3.0) > strength) {
			level = 0;
		}
	}
	if (level == 0) {
		discard;
	}
	vec3 col = level == 4 ? M1 : (level == 3 ? M0 : (level == 2 ? W8 : W7));
	COLOR = vec4(col, 1.0);
}
