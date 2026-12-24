shader_type canvas_item;
render_mode unshaded;
// 飘雪：四层，远的小而慢，近的大而快。每片雪都落在世界的像素格上，跟着夜色变暗、被灯照亮。
// 位置按 15 帧/秒取整，和水面、人物的动作一个节奏。
uniform vec2 view = vec2(640.0, 360.0);
uniform vec2 origin = vec2(0.0);           // 画面左上角在世界里的位置
uniform float amount = 1.0;
uniform float wind = 0.3;
uniform float night = 1.0;

float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }

void fragment() {
	vec2 px = floor(UV * view);
	float t = floor(TIME * 15.0) / 15.0, a = 0.0, tone = 1.0;
	for (int i = 0; i < 4; i++) {
		float k = float(i), near = k / 3.0;
		vec2 cs = floor(mix(vec2(17.0, 18.0), vec2(66.0, 72.0), near));
		float fall = mix(15.0, 46.0, near), drift = mix(3.0, 11.0, near) * (0.4 + wind * 2.4);
		// 远处的雪几乎不跟镜头动，近处的跟得多一点，就有了深度
		vec2 w = px + floor(origin * mix(0.90, 1.25, near)) + vec2(k * 137.0, k * 71.0);
		w -= vec2(floor(t * drift), 0.0);
		float col = floor(w.x / cs.x), sp = 0.78 + 0.5 * hash(vec2(col, k + 3.0));
		w.y -= floor(t * fall * sp);
		vec2 id = vec2(col, floor(w.y / cs.y)), f = w - id * cs;
		float h = hash(id + k * 19.0);
		if (h > 0.86 * amount) continue;
		vec2 c = floor(vec2(0.2 + 0.6 * hash(id + 7.0 + k), 0.2 + 0.6 * hash(id + 13.0 + k)) * cs);
		c.x += floor(sin(t * (0.7 + h) + h * 40.0) * mix(1.5, 5.0, near) + 0.5);
		vec2 d = f - c;
		bool on = false;
		if (i == 0) on = d == vec2(0.0);
		else if (i == 1) on = d.y == 0.0 && (d.x == 0.0 || (d.x == 1.0 && h > 0.3)) || (h < 0.4 && d.y == 1.0 && d.x >= 0.0 && d.x <= 1.0);
		else if (i == 2) on = d.x >= 0.0 && d.x <= 1.0 && d.y >= 0.0 && d.y <= 1.0;
		else on = abs(d.x) + abs(d.y) <= 1.0 || (h < 0.25 && max(abs(d.x), abs(d.y)) <= 1.0);
		if (on) { a = 1.0; tone = mix(0.80, 1.0, near); }
	}
	if (a < 0.5) discard;
	vec3 c = mix(vec3(1.0), vec3(0.80, 0.86, 1.0), night);
	COLOR = vec4(c * tone, mix(0.92, mix(0.74, 0.98, (tone - 0.8) * 5.0), night));
}
