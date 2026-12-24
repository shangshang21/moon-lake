shader_type canvas_item;

// 倒影：以物件脚底为轴翻转的副本，只画在水上；每行按整像素轻轻摆，
// 颜色压成两级水色并用有序抖动渐隐，不做半透明混合。受光照。

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(640.0, 360.0);
uniform float foot_y = 0.0;
uniform float fade_len = 40.0;

varying vec2 world_pos;

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 px = floor(world_pos);
	vec4 f = texture(field, (px + 0.5) / art_size);
	if (f.a < 0.5 || f.g > 0.02) {
		discard;
	}
	float wob = floor(sin(floor(TIME * 8.0) / 8.0 * 2.2 + px.y * 0.7) * 0.9 + 0.5);
	vec4 c = texture(TEXTURE, UV + vec2(wob * TEXTURE_PIXEL_SIZE.x, 0.0));
	if (c.a < 0.5) {
		discard;
	}
	// 越远越淡：整行整行地断开，像水面把倒影切成一条条，不用棋盘格抖动。
	float fade = 1.0 - clamp(abs(px.y - foot_y) / fade_len, 0.0, 1.0);
	float rowkey = fract(sin(px.y * 12.9898 + floor(TIME * 2.0) * 0.37) * 43758.5453);
	if (rowkey > fade * 1.1 || (mod(px.y, 2.0) == 1.0 && fade < 0.55)) {
		discard;
	}
	float lum = dot(c.rgb, vec3(0.3, 0.55, 0.15));
	COLOR = vec4(lum > 0.42 ? vec3(0.200, 0.349, 0.482) : vec3(0.110, 0.196, 0.314), 1.0); // 33597b / 1c3250
}
