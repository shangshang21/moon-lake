shader_type canvas_item;
render_mode unshaded;
// 所有影子合成一层，再统一染成蓝紫、统一变淡。
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float strength = 0.4;
uniform float night = 0.0;
void fragment() {
	float a = texture(screen_tex, SCREEN_UV).a;
	COLOR = vec4(mix(vec3(0.20, 0.24, 0.52), vec3(0.05, 0.05, 0.24), night), step(0.5, a) * strength);
}
