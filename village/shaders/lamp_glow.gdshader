shader_type canvas_item;
render_mode unshaded;

// 灯笼的暖光：只改色相、保留明度，所以草地被照成琥珀色而不是荧光黄绿。
// 光圈分三级平涂，边缘用 3×2 像素的块状噪声轻轻咬一下，不用规则网点抖动。

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength = 0.0;
uniform vec3 warm = vec3(1.0, 0.64, 0.34);
uniform float boost = 1.0;   // 本来就是暖色的地面（木地板），再提一点亮度才看得出光

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	d.y *= 1.35;                                   // 光池平躺在地上
	float r = length(d);
	vec2 px = floor(FRAGCOORD.xy);
	float n = (hash(floor(px / vec2(4.0, 3.0))) - 0.5) * 0.035;
	float q = (1.0 - r) * strength + n;
	float amount = q > 0.6 ? 0.8 : (q > 0.34 ? 0.5 : (q > 0.12 ? 0.24 : 0.0));
	if (r > 1.0 || amount <= 0.0) {
		discard;
	}
	vec3 s = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(s, vec3(0.3, 0.59, 0.11));
	vec3 lit = warm * (lum * 1.55 * boost + 0.12);
	COLOR = vec4(mix(s, lit, amount), 1.0);
}
