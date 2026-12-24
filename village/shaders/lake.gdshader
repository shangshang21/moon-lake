shader_type canvas_item;
render_mode unshaded;

// 湖面。field：A=有水，R=离岸距离×3，G=流速，B=流向。
// 白天、傍晚、夜里各有一套颜色，按时间混合；月亮的倒影、碎光、星星都在这里画。
// 动作按 10 帧/秒取整，像手画的一格一格。

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(1280.0, 720.0);
uniform float night = 1.0;
uniform float dusk = 0.0;
uniform float moon = 1.0;          // 月光强弱
global uniform float n_ice;             // 雪天岸边结一圈薄冰，湖心还是水
uniform sampler2D ice_tex : filter_nearest, repeat_enable;
uniform vec2 moon_at = vec2(772.0, 120.0);

// 烟花只开在水里。boom：炸开的地方、过了几秒（负的是还在往上走）、哪一种；boom_hue：颜色、多大
uniform int booms = 0;
uniform vec4 boom[12];
uniform vec4 boom_hue[12];
uniform vec2 boom_from = vec2(790.0, 160.0);

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }
float vn(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
vec4 cell(vec2 p) { return texture(field, (p + 0.5) / art_size); }
vec3 pick(vec3 d, vec3 u, vec3 n) { return mix(mix(d, u, dusk), n, night); }

vec3 fireworks(vec2 px, float t, vec3 col) {
	// 水波把每一行往左右推一点，隔几行断一下
	vec2 p = px;
	p.x += floor(sin(px.y * 0.85 + t * 2.6) * 1.1 + sin(px.y * 0.31 - t * 1.7) * 1.7 + 0.5);
	float row = hash(vec2(floor(px.y / 2.0), floor(t * 5.0))) > 0.17 ? 1.0 : 0.30;
	float dith = (mod(px.x + px.y * 2.0, 5.0) / 5.0 + vn(px / vec2(9.0, 3.0)) * 0.9 - 0.8) * 0.12;
	for (int i = 0; i < booms; i++) {
		vec2 c = boom[i].xy; float age = boom[i].z, size = boom_hue[i].w; int kind = int(boom[i].w + 0.5); vec3 hue = boom_hue[i].rgb;
		if (age < 0.0) {
			float u = 1.0 + age / 0.95, e = 1.0 - (1.0 - u) * (1.0 - u); vec2 head = mix(boom_from, c, e), dir = normalize(c - boom_from), rel = p - head;
			float al = -dot(rel, dir), ac = abs(rel.x * dir.y - rel.y * dir.x), len = 26.0 * (1.0 - u * 0.65);
			if (al > -1.5 && al < len && ac < (al < 2.0 ? 1.5 : 0.9)) col = mix(col, vec3(1.0, 0.86, 0.58), (1.0 - max(al, 0.0) / len) * row);
			continue;
		}
		vec2 q = p - c; float r0 = length(q);
		if (r0 > size * 2.3) continue;
		float glow = exp(-length((px - c) * vec2(1.0, 1.1)) / (size * 0.52)) * (kind == 1 ? exp(-age * 0.8) * 0.8 : exp(-age * 1.7));
		col += clamp(floor((glow + dith) * 9.0) / 9.0, 0.0, 1.0) * hue * 0.80;
		if (r0 > size * 1.5) continue;
		float life = kind == 1 ? 3.9 : (kind == 2 ? 2.3 : (kind == 3 ? 2.9 : (kind == 4 ? 4.6 : 2.4))), u = age / life;
		if (age < 0.10) { if (r0 < 5.0 + age * 90.0) col = mix(col, vec3(1.0, 0.98, 0.90), 0.95 * row); continue; }
		float ex = 1.0 - exp(-age * (kind == 1 ? 2.1 : 3.4)), big = size * ex, fade = 1.0 - (kind == 1 ? smoothstep(0.42, 0.86, u) : smoothstep(0.58, 1.0, u));
		// 火星往下掉。水里是倒的，所以在画面上往上飘；越靠外掉得越多
		float drop = (kind == 1 ? 11.0 * pow(age, 1.35) : 6.5 * age * age);
		if (kind == 4) {                                             // 一条鱼
			q.y += drop * 0.35;
			for (int k = 0; k < 92; k++) {
				float s = float(k) / 90.0 * 6.2831853; vec2 o = k >= 90 ? vec2(0.62, -0.10) : vec2(cos(s) - sin(s) * sin(s) * 0.7071, cos(s) * sin(s));
				vec2 d = abs(q - o * vec2(big, big * 0.92));
				if (max(d.x, d.y) < 1.6 && hash(vec2(float(k), floor(t * 9.0))) < fade * 1.1 + 0.02) col = mix(col, d.x + d.y < 1.3 || k >= 90 ? vec3(1.0, 0.96, 0.84) : hue, 0.96 * row);
			}
			continue;
		}
		q.y += drop * pow(clamp(r0 / max(big, 1.0), 0.0, 1.2), 1.6);
		float r = length(q), ang = atan(q.y, q.x) / 6.2831853 + 0.5; vec3 best = vec3(0.0); float amt = 0.0;
		int rings = kind == 2 ? 2 : (kind == 1 ? 3 : 4);
		for (int k = 0; k < rings; k++) {
			float fk = float(k), spokes = kind == 2 ? (k == 0 ? 30.0 : 9.0) : floor((kind == 1 ? 26.0 : 28.0) * (1.0 - fk * 0.21)), a = ang * spokes + fk * 0.37 + c.x * 0.013, s = mod(floor(a), spokes), h = hash(vec2(s + fk * 41.0, c.x + c.y));
			float reach = big * (kind == 2 ? (k == 0 ? 1.0 : 0.30) : (1.0 - fk * 0.235) * (0.88 + 0.17 * h));
			float off = (fract(a) - 0.5 - (h - 0.5) * (kind == 2 ? 0.0 : 0.55)) / spokes * 6.2831853 * r, tail = kind == 1 ? reach * 0.82 : (kind == 2 ? 3.0 : 5.0 + size * 0.42 * exp(-age * 1.1));
			if (hash(vec2(s + fk * 17.0, floor(t * 12.0))) > fade + 0.04) continue;      // 快灭的时候一闪一闪
			vec3 hot = kind == 3 && u > 0.38 ? mix(hue, vec3(1.0, 0.97, 0.88), step(0.45, hash(vec2(s, floor(t * 10.0) + fk)))) : (k == rings - 1 && kind == 0 ? mix(hue, vec3(1.0, 0.95, 0.8), 0.6) : hue);
			hot = mix(vec3(1.0, 0.98, 0.90), hot, smoothstep(0.08, 0.40, age));
			if (abs(off) < 1.55 && abs(r - reach) < 1.9) { best = hot; amt = 1.0; }
			else if (abs(off) < 1.0 && r < reach && r > reach - tail) { float v = (r - reach + tail) / tail; if (kind == 1 && hash(vec2(floor(r / 2.0) + s * 7.0, floor(t * 8.0))) > 0.25 + v * 0.7) continue; if (v * 0.85 > amt) { best = hot; amt = v * 0.85; } }
		}
		if (amt > 0.0) col = mix(col, best, amt * row * (0.55 + 0.45 * fade));
	}
	return col;
}

void fragment() {
	vec2 px = floor(UV * art_size);
	vec4 f = cell(px);
	if (f.a < 0.5) discard;
	float t = floor(TIME * 10.0) / 10.0;
	float depth = f.r * 255.0 / 3.0;
	vec3 deep = pick(vec3(0.165, 0.420, 0.640), vec3(0.360, 0.330, 0.640), vec3(0.108, 0.088, 0.420));
	vec3 mid = pick(vec3(0.215, 0.520, 0.710), vec3(0.530, 0.420, 0.700), vec3(0.136, 0.116, 0.490));
	vec3 shal = pick(vec3(0.320, 0.660, 0.760), vec3(0.780, 0.540, 0.700), vec3(0.200, 0.190, 0.590));
	vec3 edge = pick(vec3(0.480, 0.790, 0.810), vec3(0.930, 0.680, 0.680), vec3(0.300, 0.300, 0.680));
	vec3 lite = pick(vec3(0.640, 0.880, 0.900), vec3(1.000, 0.800, 0.700), vec3(0.440, 0.410, 0.860));
	vec3 col;
	if (f.g > 0.02) {
		// 溪水：顺着流向的长条
		float ang = f.b * 6.2831853;
		vec2 dir = vec2(cos(ang), sin(ang)), side = vec2(-dir.y, dir.x);
		float across = floor(dot(px, side) * 0.5), along = dot(px, dir) - t * (22.0 + f.g * 46.0);
		float h = vn(vec2(along / 9.0, across * 1.7));
		col = h > 0.74 ? lite : (h > 0.52 ? edge : (h > 0.28 ? shal : mid));
		if (f.g > 0.95) col = vn(px * 0.45 + vec2(-t * 6.0, t * 3.0)) > 0.42 ? mix(lite, vec3(0.95, 0.97, 1.0), 0.6) : lite;
	} else {
		float w = (vn(px / vec2(34.0, 17.0) + vec2(t * 0.05, 0.0)) - 0.5) * 20.0 + (vn(px / vec2(9.0, 4.0)) - 0.5) * 5.0;
		float d = depth + w;
		col = depth < 2.0 ? edge : (d < 11.0 ? shal : (d < 52.0 ? mid : deep));
		// 白天的云影、夜里的天光：大片、很淡、慢慢漂
		float sky = vn(px / vec2(120.0, 46.0) + vec2(t * 0.02, 3.0)) * 0.65 + vn(px / vec2(50.0, 16.0) + vec2(t * 0.035, 9.0)) * 0.35;
		if (depth > 12.0 && sky > 0.60) col = mix(col, lite, 0.14 + 0.05 * (1.0 - night));
		// 水纹：细长的横线，疏疏几条，会慢慢出现再消失
		float row = floor(px.y / 4.0), yy = mod(px.y, 4.0), rh = hash(vec2(row, 5.0));
		if (yy == floor(rh * 4.0)) {
			float x = px.x + t * (rh > 0.5 ? 2.2 : -1.8) + rh * 311.0, seg = floor(x / 38.0), h = hash(vec2(seg, row)), lx = mod(x, 38.0);
			float life = sin(t * (0.35 + h * 0.5) + h * 40.0), len = 5.0 + 20.0 * fract(h * 17.0) * max(life, 0.0);
			if (h > 0.66 && life > 0.0 && lx < len && depth > 5.0) col = mix(col, lite, life > 0.5 ? 0.62 : 0.34);
		}
		// 轻轻拍岸的一道水线
		float lap = 3.6 + 1.5 * sin(t * 0.9 + vn(px / 40.0) * 9.0);
		if (abs(depth - lap) < 0.6 && vn(px / vec2(7.0, 5.0)) > 0.36) col = mix(col, lite, 0.75);
		// —— 月亮
		if (moon > 0.01) {
			vec2 q = px - moon_at;
			float below = max(q.y, 0.0), rip = sin(q.y * 0.85 + t * 1.7) * 1.1 + sin(q.y * 0.33 - t * 1.1) * 1.3;
			float body = length(vec2(q.x + rip * smoothstep(-14.0, 14.0, q.y), q.y * 1.04));
			float halo = exp(-length(q * vec2(1.0, 0.8)) / 46.0) + 0.55 * exp(-abs(q.x) / (16.0 + below * 0.10)) * exp(-below / 190.0) * step(0.0, q.y);
			// 月晕：交错抖一下再分档，边缘就散开了，不会一圈一圈的
				float dith = (mod(px.x + px.y * 2.0, 5.0) / 5.0 + vn(px / vec2(9.0, 3.0)) * 0.9 - 0.8) * 0.11;
			col += clamp(floor((halo + dith) * 9.0) / 9.0, 0.0, 1.2) * vec3(0.26, 0.24, 0.32) * moon;
			vec3 cream = vec3(1.0, 0.965, 0.800);
			if (body < 13.5) {
				vec3 m = cream;
				if (length(q - vec2(-4.0, -3.0)) < 3.4 || length(q - vec2(4.5, 3.0)) < 2.6 || length(q - vec2(-1.0, 6.0)) < 1.9 || length(q - vec2(5.0, -6.0)) < 1.6) m = vec3(0.905, 0.850, 0.690);
				if (body > 12.3) m = vec3(0.960, 0.905, 0.730);
				if (q.y > 6.0 && mod(px.y, 3.0) < 1.0 && vn(vec2(px.x / 6.0, px.y + t * 2.0)) > 0.45) m = col;
				col = mix(col, m, moon);
			} else if (q.y > 9.0) {
				float reach = 1.0 - clamp(below / 300.0, 0.0, 1.0), half_w = 11.0 + below * 0.16;
				float r2 = floor(px.y / 2.0), on = mod(px.y, 2.0) < 1.0 || hash(vec2(r2, 3.0)) > 0.72 ? 1.0 : 0.0;
				float sway = sin(t * 0.7 + q.y * 0.05) * 3.0 + (hash(vec2(r2, floor(t * 1.3))) - 0.5) * 7.0;
				float n = vn(vec2((q.x + sway) / (6.0 + below * 0.045), r2 * 1.31 + t * 0.75));
				float th = 0.30 + 0.62 * pow(abs(q.x + sway) / half_w, 1.5) + 0.34 * (1.0 - reach);
				if (on > 0.5 && n > th && abs(q.x) < half_w * 1.6) col = mix(col, n > th + 0.16 ? cream : mix(cream, lite, 0.45), moon * (n > th + 0.10 ? 1.0 : 0.72));
			}
			// 星星落在水里
			vec2 cs = vec2(23.0, 17.0), id = floor(px / cs), sp = id * cs + floor(vec2(hash(id + 2.0), hash(id + 5.0)) * cs);
			float hh = hash(id + 31.0), tw = sin(t * (0.7 + hh * 1.6) + hh * 60.0);
			if (hh > 0.55 && depth > 10.0 && tw > 0.2 && (px == sp || (hh > 0.93 && tw > 0.8 && length(px - sp) < 1.1))) col = mix(col, vec3(0.86, 0.86, 1.0), moon * 0.85);
		}
	}
	if (booms > 0 && f.g < 0.02) col = fireworks(px, floor(TIME * 24.0) / 24.0, col);
	if (n_ice > 0.02 && f.g < 0.02) {
		// 冰的边缘是碎的：大块起伏加小缺口；边上一道亮，再往外一道暗，像有厚度
		float reach = -16.0 + n_ice * 44.0 + (vn(px / vec2(46.0, 24.0)) - 0.5) * 30.0 + (vn(px / vec2(11.0, 7.0)) - 0.5) * 11.0;
		if (depth < reach) {
			vec3 c = texture(ice_tex, (px + 0.5) / 156.0).rgb;
			vec3 lit = pick(vec3(0.93, 0.97, 1.0), vec3(1.0, 0.86, 0.84), vec3(0.45, 0.47, 0.86));
			col = c * lit; if (depth > reach - 1.6) col = min(col * 1.16 + 0.04, vec3(1.0));
		} else if (depth < reach + 2.2) col *= 0.72;
	}
	COLOR = vec4(col, 1.0);
}
