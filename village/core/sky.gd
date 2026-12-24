extends RefCounted
## 一天的天色。返回给 CanvasModulate 的乘色：白天接近白，夜里是偏蓝的月光色。
## 关键帧之间线性插值，时刻是 0–24 的小时数。

const KEYS := [
	[0.0, Color(0.56, 0.62, 0.88)],
	[4.5, Color(0.56, 0.62, 0.88)],
	[5.8, Color(0.72, 0.64, 0.82)],
	[7.0, Color(0.98, 0.88, 0.86)],
	[9.0, Color(1.0, 1.0, 1.0)],
	[16.0, Color(1.0, 0.98, 0.94)],
	[17.6, Color(1.0, 0.86, 0.72)],
	[18.6, Color(0.92, 0.68, 0.70)],
	[19.4, Color(0.70, 0.60, 0.80)],
	[20.4, Color(0.60, 0.63, 0.88)],
	[24.0, Color(0.56, 0.62, 0.88)],
]


static func color_at(hour: float) -> Color:
	var h := fposmod(hour, 24.0)
	for i in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= a[0] and h <= b[0]:
			return (a[1] as Color).lerp(b[1], (h - a[0]) / maxf(0.001, b[0] - a[0]))
	return KEYS[0][1]


## 0 = 白天，1 = 深夜。灯、萤火、月光都看它。
static func night_at(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h >= 12.0:
		return smoothstep(18.2, 20.2, h)
	return 1.0 - smoothstep(4.6, 6.2, h)
