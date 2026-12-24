shader_type canvas_item;
render_mode unshaded;
// 夜里贴着水面漂的薄雾：两层慢慢错开的噪声，分三档浓淡，没有渐变糊边。
uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(1280.0, 720.0);
uniform float strength = 0.0;
uniform vec3 tint = vec3(0.62, 0.60, 0.92);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }
void fragment() {
	vec2 px = floor(UV * art_size); vec4 f = texture(field, (px + 0.5) / art_size);
	if (f.a < 0.5 || f.g > 0.02 || strength < 0.01) discard;
	float t = floor(TIME * 8.0) / 8.0;
	float n = vn(px / vec2(150.0, 34.0) + vec2(t * 0.030, 0.0)) * 0.55 + vn(px / vec2(52.0, 13.0) + vec2(-t * 0.045, t * 0.01)) * 0.30 + vn(px / vec2(17.0, 5.0) + vec2(t * 0.08, 0.0)) * 0.15;
	float a = n > 0.70 ? 0.17 : (n > 0.64 ? 0.11 : (n > 0.585 ? 0.06 : 0.0));
	if (a <= 0.0) discard;
	COLOR = vec4(tint, a * strength);
}
