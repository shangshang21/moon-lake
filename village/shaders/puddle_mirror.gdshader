shader_type canvas_item;
render_mode unshaded;
// 水洼里的倒影：和 ground.gdshader 用同一个判断“这一格有没有水”。雨点打下来，倒影就碎。
global uniform float n_fallen;
global uniform float n_melted;
global uniform float n_fresh;
global uniform float n_pool;
global uniform float n_rain;
global uniform float n_frozen;
uniform sampler2D nature : filter_nearest;
uniform sampler2D ground : filter_nearest;
uniform vec2 art_size = vec2(1280.0, 720.0);
uniform float night = 0.0;
uniform float glow = 0.0;       // 1 = 这是一扇亮着的窗，水里也亮
varying vec2 world_pos;
varying vec4 tone;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; tone = COLOR; }
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13 + p.y * 3.7); }
void fragment() {
	vec2 px = floor(world_pos), at = (px + 0.5) / art_size;
	vec3 n = texture(nature, at).rgb;
	float deepw = n_pool * 0.46 - n.b, c0 = 0.10 + 1.15 * n.r, snow = max(n_fallen * c0 - n_melted * (0.55 + 1.6 * n.g), 0.0) + n_fresh * c0;
	if (deepw < 0.008 || snow > 0.35 || texture(ground, at).a < 0.5) discard;
	if (n_pool * 0.46 - texture(nature, at - vec2(0.0, 1.0 / art_size.y)).b <= 0.0) discard;      // 靠上的岸影盖在倒影上面
	float t = floor(TIME * 10.0) / 10.0;
	float wob = n_frozen > 0.6 ? 0.0 : floor(sin(t * 1.7 + px.y * 0.9) * (0.35 + n_rain * 1.6) + (hash(vec2(px.y, floor(t * 6.0))) - 0.5) * n_rain * 3.0 + 0.5);
	vec4 c = texture(TEXTURE, UV + vec2(wob * TEXTURE_PIXEL_SIZE.x, 0.0));
	if (c.a < 0.5) discard;
	vec3 q = mix(c.rgb * vec3(0.66, 0.76, 0.86) + vec3(0.03, 0.05, 0.08), c.rgb * vec3(0.34, 0.34, 0.60) + vec3(0.02, 0.02, 0.09), night);
	if (glow > 0.5) q = c.rgb * vec3(0.98, 0.86, 0.74);
	COLOR = vec4(q, (n_frozen > 0.6 ? 0.35 : 0.80) * (glow > 0.5 ? tone.a : 1.0));
}
