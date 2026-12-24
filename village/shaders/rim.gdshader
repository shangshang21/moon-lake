shader_type canvas_item;
// 摆设和人共用：夜里朝着月亮的那一侧（上边和左上边），描边换成一道冷光。
global uniform float moon_rim;
global uniform vec4 rim_color : source_color;
varying vec4 tone;
void vertex() { tone = COLOR; }
void fragment() {
	vec4 c = texture(TEXTURE, UV); vec2 s = TEXTURE_PIXEL_SIZE;
	if (c.a > 0.5 && moon_rim > 0.01) {
		s.x *= dFdx(UV.x) < 0.0 ? -1.0 : 1.0;          // 镜像过的图，光还是从同一边来
		float up = texture(TEXTURE, UV - vec2(0.0, s.y)).a, l = texture(TEXTURE, UV - vec2(s.x, 0.0)).a, ul = texture(TEXTURE, UV - s).a;
		float lum = dot(c.rgb, vec3(0.3, 0.59, 0.11));
		if (up < 0.5) c.rgb = mix(c.rgb, rim_color.rgb, moon_rim * (lum < 0.35 ? 0.92 : 0.55));
		else if (l < 0.5 && ul < 0.5) c.rgb = mix(c.rgb, rim_color.rgb, moon_rim * 0.42);
	}
	COLOR = c * tone;
}
