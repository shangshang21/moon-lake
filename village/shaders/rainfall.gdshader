shader_type canvas_item;
render_mode unshaded;
// 雨丝和落地的小水花。三层雨丝，风大就斜；全落在像素格上。
global uniform float n_rain;
uniform vec2 view = vec2(640.0, 360.0);
uniform vec2 origin = vec2(0.0);
uniform float night = 0.0;
uniform float wind = 0.3;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }
void fragment() {
	vec2 px = floor(UV * view); float t = floor(TIME * 24.0) / 24.0, a = 0.0;
	for (int i = 0; i < 3; i++) {
		float k = float(i); vec2 cs = vec2(13.0 + k * 7.0, 58.0 + k * 26.0), w = px + floor(origin * (1.0 + k * 0.08)) + vec2(k * 91.0, k * 37.0);
		w.x += floor(w.y * wind * 0.34);
		float col = floor(w.x / cs.x); w.y -= floor(t * (300.0 + k * 130.0) + hash(vec2(col, k)) * 900.0);
		vec2 id = vec2(col, floor(w.y / cs.y)), f = w - id * cs; float h = hash(id + k * 17.0);
		if (h > n_rain * 0.95) continue;
		float x = floor(hash(id + 5.0) * cs.x), len = 7.0 + k * 5.0;
		if (f.x == x && f.y < len) a = max(a, (0.22 + 0.12 * k) * (0.55 + 0.45 * f.y / len));
	}
	// 水花：一格亮点，再散成一小截横线
	vec2 w = px + floor(origin), cs = vec2(17.0, 13.0), id = floor(w / cs); float ph = t * 3.0 + hash(id) * 9.0, slot = floor(ph), fr = fract(ph);
	if (hash(id + slot * 2.7) < n_rain * 0.55) { vec2 o = id * cs + floor(vec2(hash(id + slot), hash(id - slot)) * (cs - 4.0)) + 2.0, d = w - o; if (fr < 0.25 ? d == vec2(0.0) : (fr < 0.55 && d.y == 0.0 && abs(d.x) == 1.0 || fr < 0.55 && d == vec2(0.0, -1.0))) a = max(a, 0.62); }
	if (a < 0.02) discard;
	COLOR = vec4(mix(vec3(0.90, 0.95, 1.0), vec3(0.70, 0.76, 1.0), night), a);
}
