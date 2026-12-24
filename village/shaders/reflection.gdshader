shader_type canvas_item;
render_mode unshaded;
// 倒影：以脚底为轴翻过来的副本，只画在水上，按行轻轻摆，越远越断。
uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(1280.0, 720.0);
uniform float foot_y = 0.0;
uniform float fade_len = 40.0;
uniform float night = 1.0;
varying vec2 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	vec2 px = floor(world_pos); vec4 f = texture(field, (px + 0.5) / art_size);
	if (f.a < 0.5 || f.g > 0.02) discard;
	float t = floor(TIME * 8.0) / 8.0, dy = abs(px.y - foot_y), k = clamp(dy / fade_len, 0.0, 1.0);
	float wob = floor(sin(t * 2.0 + px.y * 0.55) * (0.6 + k * 1.8) + 0.5);
	vec4 c = texture(TEXTURE, UV + vec2(wob * TEXTURE_PIXEL_SIZE.x, 0.0));
	float row = fract(sin(px.y * 12.9898 + floor(t * 1.5) * 0.37) * 43758.5453);
	if (c.a < 0.5 || row > 1.12 - k * k) discard;
	vec3 day = c.rgb * vec3(0.55, 0.72, 0.80), nt = c.rgb * vec3(0.30, 0.27, 0.55) + vec3(0.030, 0.020, 0.110);
	COLOR = vec4(mix(day, nt, night), 0.62 * (1.0 - k * 0.7));
}
