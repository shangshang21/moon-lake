shader_type canvas_item;
// 地面：同一块地，雪、干草、湿泥、水洼按那几个数一格一格地变，没有半透明的过渡。
// 质感全靠“高度”：雪面有起伏，太阳从哪边来，哪边就亮；雪的断口有厚度，往下投一道影子。
// 雪厚 = 落雪 × 接雪 − 化雪 × 化得多快（和 core/nature.gd 里的 depth() 是同一条式子）。
global uniform float n_fallen;
global uniform float n_melted;
global uniform float n_fresh;
global uniform float n_snowed;
global uniform float n_wet;
global uniform float n_pool;
global uniform float n_rain;
global uniform float n_frozen;
global uniform float n_winter;
uniform sampler2D snow_tex : filter_nearest;
uniform sampler2D deep_tex : filter_nearest;
uniform sampler2D nature : filter_nearest;     // R 接雪  G 化雪  B 地势
uniform vec2 art_size = vec2(1280.0, 720.0);
uniform float night = 0.0;
uniform float dusk = 0.0;
uniform sampler2D trod : filter_linear;        // 踩过的地方：R 踩实了多少  G 踩的时候一共落过多少雪（÷64 厘米）
uniform vec3 sun = vec3(-0.45, -0.45, 0.77);   // 光从哪边来
uniform float direct = 1.0;                    // 直射光有多少：晴天 1，阴天 0

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
float tramp(vec2 at) { vec2 k = texture(trod, at).rg; return k.r * (1.0 - clamp(mod(n_snowed - k.g * 64.0 + 0.3, 64.0) / 5.0, 0.0, 1.0)); }
float depth(vec3 n) { float c = 0.10 + 1.15 * n.r, old = n_fallen * c - n_melted * (0.55 + 1.6 * n.g), add = n_fresh * c; return add > 0.0 ? max(old, 0.0) + add : old; }

float snow_at(vec2 q) { vec2 at = (q + 0.5) / art_size; float d = depth(texture(nature, at).rgb); return d - tramp(at) * min(max(d, 0.0) * 0.9, 8.0); }
// 雪面有多高（格）：厚薄本身 + 底下地形透上来的大起伏 + 风吹出来的横纹
float lift(vec2 q, float wide) {
	float d = clamp(snow_at(q), 0.0, 16.0), soft = clamp(d / 9.0, 0.0, 1.0);
	return d * 0.40 + soft * ((vn(q / vec2(58.0, 26.0)) - 0.5) * 9.0 * wide + (vn(q / vec2(23.0, 8.0) + 7.0) - 0.5) * 2.6 + (vn((q + vec2(q.y * 1.5, 0.0)) / vec2(15.0, 3.2) + 31.0) - 0.5) * 0.55);
}

void fragment() {
	vec2 px = floor(UV * art_size), one = 1.0 / art_size, at = (px + 0.5) * one;
	vec4 c = texture(TEXTURE, at);
	if (c.a < 0.5) discard;
	vec3 n = texture(nature, at).rgb;
	float d = snow_at(px), t = floor(TIME * 10.0) / 10.0;
	vec3 col = c.rgb;
	// 刚下的时候是一粒一粒地白，化的时候是一块一块地剩
	float line = mix(0.12 + 1.1 * hash(floor(px / vec2(2.0, 1.0)) + 3.0), 0.35, clamp((n_melted * 0.8 + (n_fallen - 2.0) * 0.5) * step(n_fresh, 0.6 + n_fallen) + (n_fresh - 2.0) * 0.5, 0.0, 1.0));
	float day = (1.0 - night);
	if (d > line) {
		vec3 s = texture(snow_tex, at).rgb;
		if (d > 15.0 + n.b * 9.0) s = texture(deep_tex, at).rgb;
		float pure = smoothstep(0.46, 0.56, s.b);                    // 是雪，还是露出来的石头和路
		// 高低差：横竖各看一眼，得出这一格朝哪边
		vec2 g = vec2(lift(px + vec2(2.0, 0.0), 1.0) - lift(px - vec2(2.0, 0.0), 1.0), lift(px + vec2(0.0, 2.0), 1.0) - lift(px - vec2(0.0, 2.0), 1.0)) * 0.25;
		vec3 nor = normalize(vec3(-g * vec2(1.0, 1.25), 0.55));
		float flat_ = sun.z, lit = dot(nor, sun) - flat_;                       // 0 = 和平地一样亮
		lit = lit * mix(0.42, 1.0, direct) + (vn(px / vec2(5.0, 3.0)) - 0.5) * 0.05;
		vec3 hi = mix(vec3(1.0, 0.995, 0.965), vec3(1.0, 0.93, 0.86), dusk), base = vec3(0.925, 0.950, 0.995), sh1 = vec3(0.825, 0.875, 0.985), sh2 = vec3(0.715, 0.785, 0.955), sh3 = vec3(0.600, 0.675, 0.900);
		if (dusk > 0.01) { base = mix(base, vec3(0.975, 0.900, 0.945), dusk); sh1 = mix(sh1, vec3(0.850, 0.790, 0.960), dusk); sh2 = mix(sh2, vec3(0.700, 0.660, 0.910), dusk); sh3 = mix(sh3, vec3(0.560, 0.540, 0.850), dusk); }
		vec3 w = lit > 0.075 ? hi : (lit > -0.055 ? base : (lit > -0.165 ? sh1 : (lit > -0.30 ? sh2 : sh3)));
		float grain = dot(s, vec3(0.3, 0.59, 0.11));
		w *= mix(1.0, clamp(grain / 0.925, 0.90, 1.04), 0.55);                  // 手画的那一点细纹留着
		float tr = tramp(at);
		if (tr > 0.12) w = mix(w, w * vec3(0.90, 0.925, 0.965), step(0.35 + (vn(px / 4.0) - 0.5) * 0.5, tr));   // 踩实的雪暗一点，不反光
		// 化着的雪发灰发蓝；重新冻上的面上有一层亮壳
		float old = clamp(n_melted * 0.09, 0.0, 1.0) * (1.0 - smoothstep(2.0, 9.0, d));
		w *= mix(vec3(1.0), vec3(0.93, 0.955, 0.985), old);
		if (old > 0.25 && n_frozen > 0.6 && hash(floor(px / vec2(3.0, 1.0))) > 0.93) w = vec3(1.0);
		// 太阳好的时候，零星几粒在闪，一亮就没
		vec2 cs = vec2(11.0, 9.0), id = floor(px / cs), sp = id * cs + floor(vec2(hash(id + 1.7), hash(id + 9.1)) * cs);
		float tw = sin(t * (1.1 + hash(id + 4.0) * 1.8) + hash(id + 6.0) * 60.0), shine = max(direct * day, night * 0.55 * direct);
		if (hash(id + 12.0) < 0.55 && tw > 1.04 - 0.16 * shine && lit > -0.08) { if (px == sp) w = vec3(1.0); else if (tw > 0.985 && abs(px.x - sp.x) + abs(px.y - sp.y) < 1.5) w = min(w * 1.05 + 0.02, vec3(1.0)); }
		col = mix(s * clamp(1.0 + lit * 0.7, 0.75, 1.08), w, pure);
		if (snow_at(px - vec2(0.0, 1.0)) <= 0.35 && d > 0.8) col = mix(col, hi, 0.75 * pure);      // 靠上的断口迎着光，一道亮边
	} else {
		if (n_winter > 0.5) {
			// 冬天的草是枯的：只换草的颜色，石头和土不动
			if (c.g > c.r * 1.03 && c.g > c.b * 1.02) { float l = clamp(dot(c.rgb, vec3(0.3, 0.59, 0.11)) * 1.75, 0.0, 1.0); col = l < 0.5 ? mix(vec3(0.21, 0.20, 0.19), vec3(0.46, 0.43, 0.29), l * 2.0) : mix(vec3(0.46, 0.43, 0.29), vec3(0.76, 0.69, 0.46), l * 2.0 - 1.0); }
		}
		// 雪的断口：上面是雪、这里没有，就看得见它有多厚，底下再投一道影子
		float face = 0.0, wall = 0.0;
		for (int i = 1; i <= 7; i++) {
			float up = snow_at(px - vec2(0.0, float(i)));
			if (up > 0.9) { float tall = clamp(floor(up * 0.55 + 1.0), 1.0, 5.0); if (float(i) <= tall) { face = float(i) / tall; wall = 1.0; } else if (float(i) <= tall + 2.0) wall = 2.0; break; }
		}
		float soak = n_wet;
		if (n_melted > 0.0 && d > -4.0) soak = 1.0;                      // 刚化开的一圈总是湿的
		col = mix(col, col * vec3(0.66, 0.70, 0.78), soak * 0.85);
		// 水洼：低的地方先积，水面比四周低一格
		float level = n_pool * 0.46, deepw = level - n.b;
		if (deepw > 0.0) {
			float up = level - texture(nature, at - vec2(0.0, one.y)).b;
			vec3 sky = mix(mix(vec3(0.60, 0.74, 0.84), vec3(0.96, 0.70, 0.62), dusk), vec3(0.62, 0.66, 0.98), night);
			float w = vn(px / vec2(13.0, 3.0) + vec2(t * 0.25, 0.0));
			float puff = vn(px / vec2(46.0, 15.0) - vec2(t * 0.10, 0.0)) * 0.7 + vn(px / vec2(15.0, 6.0) - vec2(t * 0.10, 0.0)) * 0.3;      // 水里的云
			if (puff > 0.60) sky = mix(sky, vec3(0.90, 0.94, 0.97), (puff > 0.66 ? 0.55 : 0.28) * (1.0 - night * 0.85)); else if (puff < 0.36) sky *= vec3(0.88, 0.93, 0.98);
			vec3 q = mix(col * 0.62, sky, deepw < 0.02 ? 0.42 : (w > 0.62 ? 0.92 : 0.74));
			if (up <= 0.0) q = col * 0.55;                                 // 靠上的岸投下一道细影
			if (n_frozen > 0.6) { q = mix(q, vec3(0.80, 0.90, 1.0), 0.55); if (abs(vn(px / vec2(8.0, 6.0)) - 0.5) < 0.03) q = vec3(0.96, 0.99, 1.0); }
			else if (n_rain > 0.03) {
				vec2 cs = vec2(15.0, 9.0), id = floor(px / cs); float slot = floor(t * 1.6 + hash(id) * 7.0), hh = hash(id + slot * 3.1);
				if (hh < n_rain * 0.9) { vec2 o = (id + vec2(0.3 + 0.4 * hash(id + slot), 0.35 + 0.3 * hash(id - slot))) * cs; float r = fract(t * 1.6 + hash(id) * 7.0) * 6.0, l = length((px - o) * vec2(1.0, 1.8)); if (abs(l - r) < 0.7) q = mix(q, vec3(1.0), 0.55); }
			}
			col = q;
		} else if (deepw > -0.012 && n_pool > 0.05) col *= 0.80;
		if (wall == 1.0) { col = face < 0.4 ? vec3(0.745, 0.805, 0.955) : (face < 0.8 ? vec3(0.600, 0.675, 0.890) : vec3(0.470, 0.540, 0.785)); if (dusk > 0.01) col = mix(col, col * vec3(1.08, 0.92, 1.0), dusk); }
		else if (wall == 2.0) col *= vec3(0.62, 0.64, 0.76);
	}
	COLOR = vec4(col, 1.0);
}
