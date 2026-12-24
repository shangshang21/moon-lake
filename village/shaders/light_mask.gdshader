shader_type canvas_item;
render_mode unshaded;

// 带形状的光斑（例如月光从窗格里落到地板上）：形状来自贴图，
// 贴图的红通道 = 亮度等级（1.0 一级、0.5 二级），硬像素边，不做半透明羽化。
// 只改色相、保留明度，和灯笼暖光是同一个思路。

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength = 0.0;
uniform vec3 tint = vec3(0.62, 0.74, 1.0);

void fragment() {
	vec4 m = texture(TEXTURE, UV);
	if (m.a < 0.5 || strength < 0.01) {
		discard;
	}
	float amount = (m.r > 0.75 ? 0.55 : 0.3) * strength;
	vec3 s = texture(screen_tex, SCREEN_UV).rgb;
	float lum = dot(s, vec3(0.3, 0.59, 0.11));
	vec3 lit = tint * (lum * 1.7 + 0.1);
	COLOR = vec4(mix(s, lit, amount), 1.0);
}
