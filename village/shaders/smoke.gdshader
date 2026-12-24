shader_type canvas_item;
// 炊烟：一团团圆的，按光的方向分三个颜色，越老越碎，碎成一格一格的窟窿，不靠半透明糊过去。

const int MOST = 44;
uniform vec4 puff[44];       // 位置 xy、半径、老了多少 0..1
uniform vec2 extra[44];      // 随机种子
uniform int count = 0;
uniform vec3 sun = vec3(-0.5, -0.5, 0.7);
uniform float direct = 1.0;
uniform float dusk = 0.0;
uniform float thick = 0.8;
uniform float pale = 0.0;     // 地上是白的：烟就得画深一点，不然看不见
uniform vec2 box = vec2(300.0, 220.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = floor(UV * box) + 0.5;
	float a = 0.0;
	float tone = 0.0;
	for (int i = 0; i < count; i++) {
		vec4 q = puff[i];
		vec2 d = p - floor(q.xy);
		if (abs(d.x) > q.z * 1.3 || abs(d.y) > q.z * 1.3) continue;
		vec2 u = d / q.z;
		vec2 s = d * 0.22 + extra[i].x * 91.0;
		float n = noise(s) * 0.65 + noise(s * 2.3) * 0.35;
		float edge = 1.0 - length(u * vec2(0.95, 1.08)) + (n - 0.5) * 0.55;      // 边上坑坑洼洼
		float body = edge - smoothstep(0.35, 1.0, q.w) * (0.25 + n * 0.95);      // 老了，从里面开始碎
		if (body < 0.0) continue;
		// 晴天看太阳在哪边，阴天就是头顶那片天光；圆的地方才有明暗，所以一团是一团
		vec3 from = normalize(mix(vec3(-0.25, -0.85, 0.35), sun, direct));
		float lit = dot(normalize(vec3(u, 0.55)), from) + (n - 0.5) * 0.45;
		tone = lit > 0.55 ? 2.0 : (lit > 0.10 ? 1.0 : 0.0);
		a = q.w < 0.45 ? 1.0 : (q.w < 0.72 ? 0.74 : 0.46);
	}
	if (a <= 0.0) discard;
	vec3 hi = mix(vec3(0.965, 0.945, 0.945), vec3(1.0, 0.90, 0.80), dusk);
	vec3 mid = mix(vec3(0.830, 0.805, 0.845), vec3(0.88, 0.76, 0.78), dusk);
	vec3 low = vec3(0.640, 0.600, 0.700);
	hi = mix(hi, hi * vec3(0.90, 0.89, 0.93), pale);
	mid = mix(mid, mid * vec3(0.84, 0.83, 0.90), pale);
	low = mix(low, low * vec3(0.76, 0.76, 0.88), pale);
	COLOR = vec4(tone > 1.5 ? hi : (tone > 0.5 ? mid : low), a * thick);
}
