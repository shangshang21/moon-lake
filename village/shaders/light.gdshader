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
void fragment() {
	vec3 s = texture(screen_tex, SCREEN_UV).rgb; vec2 p = floor(UV * view) + 0.5;
	vec3 base = min(s / max(ambient, vec3(0.05)), vec3(1.15)), add = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec2 d = (p - lamp[i].xy) * vec2(1.0, 1.28); float r = length(d) / lamp[i].z;
		if (r < 1.0) { float k = 1.0 - r * r; add += hue[i] * lamp[i].w * k * k * (0.55 + 0.45 * k); }
	}
	vec3 c = s + base * add * 0.95 + add * 0.030;
	if (snow > 0.5) {
		vec3 lit = s + base * add / (1.0 + 0.45 * add) * vec3(1.02, 0.90, 0.78);
		float m = max(lit.r, max(lit.g, lit.b)), cap = m > 0.74 ? 0.74 + 0.26 * (1.0 - exp(-(m - 0.74) / 0.36)) : m;
		c = lit * (cap / max(m, 0.001));
		c = mix(c, vec3(dot(c, vec3(0.3, 0.59, 0.11))) * vec3(1.05, 1.0, 0.93), clamp((m - 0.9) * 0.35, 0.0, 0.30));            // 只压亮度，不压颜色：雪被照成暖橙，不发白
	}
	c = 1.0 - max(1.0 - c, vec3(0.0));
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.14);
	vec2 q = (UV - 0.5) * vec2(min(1.0, view.x / view.y), min(1.0, view.y / view.x)) * 2.0;
	c *= 1.0 - vignette * smoothstep(0.35, 1.35, length(q));
	COLOR = vec4(c, 1.0);
}
