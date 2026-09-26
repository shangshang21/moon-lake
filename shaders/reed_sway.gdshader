shader_type canvas_item;

// Plants stay still; now and then a gust leans the tips one whole pixel and
// lets them back. Rows move at most twice per gust: no flicker.

uniform float phase = 0.0;

void fragment() {
	float gust = smoothstep(0.55, 1.0, sin(TIME * 0.45 + phase));
	float from_tip = 1.0 - UV.y;
	float shift = floor(gust * from_tip * from_tip * 2.0 + 0.3);
	COLOR = texture(TEXTURE, UV - vec2(shift * TEXTURE_PIXEL_SIZE.x, 0.0)) * COLOR;
}
