extends RefCounted
## Time-of-day colour for the whole world (CanvasModulate). Keys ease with
## smoothstep: lilac-peach dawn, white day, gold afternoon, rose-violet
## sunset, a blue hour, then a night that stays blue and readable.

const KEYS := [
	[0.0, Color(0.34, 0.38, 0.62)],
	[4.5, Color(0.34, 0.38, 0.62)],
	[5.5, Color(0.52, 0.50, 0.72)],
	[6.5, Color(0.96, 0.82, 0.76)],
	[8.0, Color(1.0, 0.97, 0.93)],
	[10.0, Color(1.0, 1.0, 1.0)],
	[15.5, Color(1.0, 1.0, 1.0)],
	[17.0, Color(1.0, 0.91, 0.76)],
	[18.3, Color(0.97, 0.73, 0.60)],
	[19.3, Color(0.66, 0.55, 0.72)],
	[20.5, Color(0.40, 0.43, 0.67)],
	[21.5, Color(0.34, 0.38, 0.62)],
	[24.0, Color(0.34, 0.38, 0.62)],
]


static func color_at(hour: float) -> Color:
	var t := fposmod(hour, 24.0)
	for index in range(1, KEYS.size()):
		if t <= float(KEYS[index][0]):
			var a: Array = KEYS[index - 1]
			var b: Array = KEYS[index]
			var k := smoothstep(0.0, 1.0, (t - float(a[0])) / (float(b[0]) - float(a[0])))
			return (a[1] as Color).lerp(b[1] as Color, k)
	return KEYS[0][1]


## 1 at full day, 0 at night.
static func sun_at(hour: float) -> float:
	var t := fposmod(hour, 24.0)
	if t < 5.0 or t >= 20.5:
		return 0.0
	if t < 8.0:
		return smoothstep(5.0, 8.0, t)
	if t < 16.0:
		return 1.0
	return 1.0 - smoothstep(16.0, 20.5, t)
