shader_type canvas_item;
render_mode unshaded;
// 影子里的一件：只留轮廓。落到湖里的那部分不画（水面有自己的倒影）。
uniform sampler2D ground : filter_nearest;
uniform vec2 art_size = vec2(1280.0, 720.0);
varying vec2 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	if (texture(TEXTURE, UV).a < 0.5 || texture(ground, (floor(world_pos) + 0.5) / art_size).a < 0.5) discard;
	COLOR = vec4(1.0);
}
