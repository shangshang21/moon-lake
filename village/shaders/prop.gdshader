shader_type canvas_item;
// 摆设：有两张图，没雪的和压着雪的，尺寸一样、脚底对齐。雪一撮一撮地落上去，也一撮一撮地化掉。
// 雪厚了，脚底下几格会被埋住；小草整棵不见。夜里的月光描边和 rim.gdshader 一样。
global uniform float moon_rim;
global uniform vec4 rim_color : source_color;
global uniform float n_fallen;
global uniform float n_melted;
global uniform float n_fresh;
global uniform float n_wet;
uniform sampler2D snow_tex : filter_nearest;
uniform float has_snow = 0.0;
uniform float sunny = 1.0;           // 化得多快：屋顶朝南快，树荫里慢
uniform float bury = 1.0;            // 一厘米雪埋掉几格
uniform float seed = 0.0;
uniform float need = 0.0;             // 雪包：雪厚过这么多厘米才堆得起来
varying vec4 tone;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void vertex() { tone = COLOR; }
void fragment() {
	vec2 s = TEXTURE_PIXEL_SIZE, size = 1.0 / s, px = floor(UV * size);
	vec4 c = texture(TEXTURE, UV);
	float d = max(n_fallen * 0.98 - n_melted * sunny, 0.0) + n_fresh * 0.98;
	bool white = false;
	if (has_snow > 0.5 && d > need) {
		float o = vn(px / vec2(9.0, 7.0) + seed) * 0.72 + vn(px / 3.0 + seed * 3.0) * 0.08 + 0.30 * px.y / size.y - 0.05;
		if (o < (d - need) / 5.0) { c = texture(snow_tex, UV); white = true; }
	}
	if (c.a > 0.5) {
		if (!white) c.rgb *= mix(vec3(1.0), vec3(0.80, 0.83, 0.90), n_wet * 0.7);
		float low = size.y - 1.0 - px.y, sink = floor((d - 4.0) * bury + (vn(vec2(px.x / 7.0 + seed, 1.0)) - 0.5) * 3.0);
		if (low < sink) discard;
		if (d > 4.0 && low < sink + 1.0) c.rgb = vec3(0.93, 0.96, 1.0);
	}
	if (c.a > 0.5 && moon_rim > 0.01) {
		vec2 q = s; q.x *= dFdx(UV.x) < 0.0 ? -1.0 : 1.0;
		float up = texture(TEXTURE, UV - vec2(0.0, q.y)).a, l = texture(TEXTURE, UV - vec2(q.x, 0.0)).a, ul = texture(TEXTURE, UV - q).a, lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		if (up < 0.5) c.rgb = mix(c.rgb, rim_color.rgb, moon_rim * (lum < 0.35 ? 0.92 : 0.55));
		else if (l < 0.5 && ul < 0.5) c.rgb = mix(c.rgb, rim_color.rgb, moon_rim * 0.42);
	}
	COLOR = c * tone;
}
