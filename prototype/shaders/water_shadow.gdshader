shader_type canvas_item;

// A cast shadow that exists only on water (the dock's shadow on the lake):
// the quad covers the shadow's footprint; pixels over land are dropped, so
// the shadow can never paint a dark line on the grass. Lit like the water.

uniform sampler2D field : filter_nearest, repeat_disable;
uniform vec2 art_size = vec2(640.0, 360.0);
uniform float level = 0.5;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 px = floor(world_pos);
	vec4 f = texture(field, (px + 0.5) / art_size);
	if (f.r >= max(level, f.g)) {
		discard;
	}
	COLOR = vec4(0.0, 0.224, 0.427, 1.0);   // 00396d
}
