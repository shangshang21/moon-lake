shader_type canvas_item;
render_mode unshaded;
// 整个画面最后过一遍的灯光。夜色是乘上去的，所以先除回本来的颜色，再把灯照到的那份光加回来：
// 草被照成金绿，木头被照成橙红，都是它自己的颜色，不是往上盖一层黄。
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec3 ambient = vec3(1.0);
uniform int count = 0;
uniform vec4 lamp[16];             // x, y（屏幕像素）、半径、强度
uniform vec3 hue[16];
uniform vec2 view = vec2(640.0, 360.0);
uniform float vignette = 0.0;
uniform float snow = 0.0;          // 雪地本来就快到顶了，灯再照上去要收着点，不然一片死白
uniform vec2 origin = vec2(0.0);
uniform float clouds = 0.0;        // 多云的白天：云的影子从地上慢慢滑过去
uniform float flash = 0.0;
uniform float shine = 0.0;         // 地面湿了多少：灯下拖出一道光
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec3 s = texture(screen_tex, SCREEN_UV).rgb; vec2 p = floor(UV * view) + 0.5;
	if (clouds > 0.01) {
		vec2 w = p + origin - vec2(TIME * 9.0, TIME * 2.5);
		float k = vn(w / vec2(250.0, 150.0)) * 0.72 + vn(w / vec2(74.0, 46.0) + 5.0) * 0.28 + (mod(floor(p.x) + floor(p.y), 2.0) - 0.5) * 0.025;
		s *= mix(vec3(1.0), vec3(0.74, 0.80, 0.93), clouds * (step(0.53, k) * 0.6 + step(0.57, k) * 0.4));
	}
	vec3 base = min(s / max(ambient, vec3(0.05)), vec3(1.15)), add = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec2 d = (p - lamp[i].xy) * vec2(1.0, 1.28); float r = length(d) / lamp[i].z;
		if (shine > 0.02) {                                  // 倒在湿地上的灯光：一条往下拖的碎光
			vec2 e = p - lamp[i].xy - vec2(0.0, 26.0); float len = lamp[i].z * 0.72;
			if (e.y > 0.0 && e.y < len) { float row = floor(e.y / 2.0), wide = 3.0 + e.y * 0.07; if (abs(e.x + (hash(vec2(row, floor(TIME * 3.0))) - 0.5) * 5.0) < wide * (0.4 + hash(vec2(row, 7.0 + floor(TIME * 2.0))))) add += hue[i] * lamp[i].w * shine * 1.5 * (1.0 - e.y / len); }
		}
		if (r < 1.0) { float k = 1.0 - r * r; add += hue[i] * lamp[i].w * k * k * (0.55 + 0.45 * k); }
	}
	vec3 c = s + base * add * 0.95 + add * 0.030;
	if (snow > 0.01) {
		vec3 plain = c, lit = s + base * add / (1.0 + 0.45 * add) * vec3(1.02, 0.90, 0.78);
		float m = max(lit.r, max(lit.g, lit.b)), cap = m > 0.74 ? 0.74 + 0.26 * (1.0 - exp(-(m - 0.74) / 0.36)) : m;
		c = lit * (cap / max(m, 0.001));
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(1.05, 1.0, 0.93), clamp((m - 0.9) * 0.35, 0.0, 0.30));
		c = mix(plain, c, snow);            // 只压亮度，不压颜色：雪被照成暖橙，不发白
	}
	c = 1.0 - max(1.0 - c, vec3(0.0));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.14);
	c = mix(c, min(c * 1.7 + vec3(0.10, 0.12, 0.20), vec3(1.0)), flash);      // 闪电
	vec2 q = (UV - 0.5) * vec2(min(1.0, view.x / view.y), min(1.0, view.y / view.x)) * 2.0;
	c *= 1.0 - vignette * smoothstep(0.35, 1.35, length(q));
	COLOR = vec4(c, 1.0);
}
