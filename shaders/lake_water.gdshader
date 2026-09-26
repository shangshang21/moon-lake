shader_type canvas_item;

// Moon Lake terrain overlay (lit). Reads ONE baked field per native pixel:
//   R = ground height, G = stream surface (-1 none), B/A = simulated flow (px/s)
// Water where R < max(level, G). The land/water test never animates, so the
// shoreline never flickers. Every output colour is an Endesga 64 entry; the
// world's time-of-day tint comes from CanvasModulate like everything else.
// Motion: ripples are a noise field ADVECTED along the simulated flow (two
// half-period phases, the classic flow-map trick), so water visibly runs
// down the stream, fans out at the mouth and idles in the open lake.

uniform sampler2D field : filter_nearest, repeat_disable;
uniform float level = 0.5;
uniform float high_mark = 0.66;
uniform float sun = 1.0;
uniform vec2 art_size = vec2(640.0, 360.0);

const vec3 FOAM = vec3(1.0, 1.0, 1.0);
const vec3 SPRAY = vec3(0.580, 0.992, 1.0);      // 94fdff
const vec3 SHALLOW = vec3(0.0, 0.804, 0.976);    // 00cdf9
const vec3 MID = vec3(0.0, 0.596, 0.863);        // 0098dc
const vec3 DEEP = vec3(0.0, 0.412, 0.667);       // 0069aa
const vec3 DEEPEST = vec3(0.0, 0.224, 0.427);    // 00396d
const vec3 DRY_SAND = vec3(0.965, 0.792, 0.624); // f6ca9f
const vec3 MID_SAND = vec3(0.902, 0.612, 0.412); // e69c69
const vec3 WET_SAND = vec3(0.749, 0.435, 0.290); // bf6f4a
const vec3 PEBBLE = vec3(0.573, 0.631, 0.725);   // 92a1b9
const vec3 GRASS_EDGE = vec3(0.118, 0.435, 0.314); // 1e6f50
const vec3 LEDGE_TOP = vec3(0.749, 0.435, 0.290);  // bf6f4a
const vec3 LEDGE_A = vec3(0.541, 0.282, 0.212);    // 8a4836
const vec3 LEDGE_B = vec3(0.365, 0.173, 0.157);    // 5d2c28
const vec3 LEDGE_DARK = vec3(0.224, 0.122, 0.129); // 391f21

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float bayer4(vec2 p) {
	int i = int(mod(p.x, 4.0)) + int(mod(p.y, 4.0)) * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

vec4 cell(vec2 p) {
	return texture(field, (p + 0.5) / art_size);
}

bool is_water(vec4 c) {
	return c.r < max(level, c.g);
}

// Ripple field stretched along the flow: long thin streaks in running water,
// round lazy blobs in the still lake.
float ripples(vec2 p, vec2 dir, float stretch) {
	vec2 perp = vec2(-dir.y, dir.x);
	vec2 q = vec2(dot(p, dir) / (16.0 * stretch), dot(p, perp) / 5.0);
	return vnoise(q) * 0.7 + vnoise(q * 2.1 + 17.0) * 0.3;
}

vec3 lake_band(float depth, vec2 px) {
	// Terraced bands: light shallows, a dithered drop-off, then the body.
	// Band widths grow as the lake drops, so a low lake still steps down
	// visibly into depth instead of reading as one flat blue.
	float s = 1.0 + (0.64 - level) * 5.0;
	float t = depth / s;
	if (t < 0.03) {
		return MID;
	}
	if (t < 0.06) {
		return bayer4(px) < mix(0.75, 0.25, (t - 0.03) / 0.03) ? MID : DEEP;
	}
	return DEEP;
}

void fragment() {
	// Water motion advances in 12 steps per second, like hand-animated
	// pixel art; smooth 60 fps drift reads as crawling pixels when zoomed.
	float T = floor(TIME * 12.0) / 12.0;
	vec2 px = floor(UV * art_size);
	vec4 c = cell(px);
	float h = c.r;
	float w = max(level, c.g);
	vec3 col;

	if (h >= w) {
		if (h >= high_mark) {
			bool edge = cell(px + vec2(0.0, 1.0)).r < high_mark || cell(px + vec2(1.0, 0.0)).r < high_mark
				|| cell(px - vec2(1.0, 0.0)).r < high_mark || cell(px - vec2(0.0, 1.0)).r < high_mark;
			if (!edge || hash(px) < 0.35) {
				discard;
			}
			col = GRASS_EDGE;
		} else {
			float dry = clamp((h - w) / 0.05, 0.0, 1.0) + (bayer4(px) - 0.5) * 0.3;
			col = dry < 0.33 ? WET_SAND : (dry < 0.66 ? MID_SAND : DRY_SAND);
			if (hash(px) > 0.985) {
				col = PEBBLE;
			}
		}
	} else {
		float depth = w - h;
		bool stream = c.g > level + 0.005;
		vec2 flow = c.ba;
		float speed = length(flow);

		// 3/4 view: earth face under land that stands above the water.
		int face = 0;
		int rows = 0;
		for (int k = 1; k <= 5; k++) {
			vec2 q = px - vec2(0.0, float(k));
			vec4 cq = cell(q);
			if (!is_water(cq)) {
				face = k;
				rows = int(clamp(floor((cell(q - vec2(0.0, 2.0)).r - w) / 0.04), 0.0, stream ? 2.0 : 3.0));
				break;
			}
		}
		if (face >= 1 && face <= rows) {
			if (face == 1) {
				col = LEDGE_TOP;
			} else if (face == rows) {
				col = LEDGE_DARK;
			} else {
				col = hash(vec2(floor((px.x + mod(float(face), 2.0) * 2.0) / 4.0), float(face))) > 0.5 ? LEDGE_A : LEDGE_B;
			}
		} else {
			col = stream ? (depth < 0.03 ? SHALLOW : MID) : lake_band(depth, px);
			if (stream) {
				// Running water: thin lines carried down the channel by the
				// simulated flow (two half-period phases hide the reset).
				vec2 dir = speed > 0.05 ? flow / speed : vec2(1.0, 0.0);
				float period = 2.0;
				float ph0 = fract(T / period);
				float ph1 = fract(T / period + 0.5);
				float r0 = ripples(px - flow * ph0 * period, dir, 1.0 + clamp(speed / 6.0, 0.0, 2.5));
				float r1 = ripples(px - flow * ph1 * period, dir, 1.0 + clamp(speed / 6.0, 0.0, 2.5));
				float r = mix(r0, r1, abs(1.0 - 2.0 * ph0));
				if (abs(fract(r * 2.0) - 0.5) < 0.05) {
					col = SPRAY;
				}
			} else {
				// Still water: a few long, faint lines drifting with the breeze.
				float r = ripples(px - vec2(T * 1.2, T * 0.2), vec2(1.0, 0.0), 1.6);
				if (abs(fract(r * 1.5) - 0.5) < 0.018 && depth > 0.03) {
					col = col == DEEPEST ? DEEP : MID;
				}
				// No painted plume: the foam flecks carried by the simulated
				// current show where the stream's water goes.
			}
			// White water where the stream's own surface steps down.
			if (stream && speed > 0.5) {
				vec4 below = cell(px + floor(flow / speed * 3.0 + 0.5));
				if (c.g - below.g > 0.025 && hash(px + floor(TIME * 8.0)) > 0.35) {
					col = FOAM;
				}
			}
			// Sun glints: brief twinkles, plentiful at noon, rare at dusk.
			if (!stream && depth > 0.04) {
				vec2 size = vec2(6.0, 4.0);
				vec2 cid = floor(px / size);
				float rr = hash(cid);
				if (rr < mix(0.0, 0.22, sun)) {
					vec2 spot = cid * size + floor(vec2(hash(cid + 3.1) * size.x, hash(cid + 7.7) * size.y));
					float tw = pow(max(0.0, sin(TIME * (0.6 + hash(cid + 1.3) * 1.2) + rr * 90.0)), 14.0);
					vec2 d = abs(px - spot);
					if (tw > 0.45 && d.x + d.y < 0.5) {
						col = FOAM;
					} else if (tw > 0.8 && d.x + d.y < 1.5) {
						col = SPRAY;
					}
				}
			}
			// Waterline: wet dark line under ledges, breathing foam on beaches.
			if (rows > 0 && face == rows + 1) {
				col = DEEPEST;
			} else if (rows == 0) {
				float foam_w = 0.006 + 0.008 * (0.5 + 0.5 * sin(T * 0.8 + px.x * 0.06 + px.y * 0.04));
				if (depth < foam_w) {
					col = SPRAY;
				}
			}
		}
	}
	COLOR = vec4(col, 1.0);
}
