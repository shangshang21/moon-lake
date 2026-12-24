extends RefCounted
## 一天的天色。返回给 CanvasModulate 的乘色：白天接近白，夜里是偏蓝的月光色。
## 关键帧之间线性插值，时刻是 0–24 的小时数。

const KEYS := [
	[0.0, Color(0.50, 0.57, 0.82)],
	[4.5, Color(0.50, 0.57, 0.82)],
	[5.8, Color(0.66, 0.58, 0.82)],
	[7.0, Color(1.0, 0.88, 0.86)],
	[9.0, Color(1.0, 1.0, 1.0)],
	[16.0, Color(1.0, 0.98, 0.94)],
	[17.4, Color(1.0, 0.86, 0.76)],
	[18.4, Color(1.0, 0.76, 0.78)],
	[19.3, Color(0.76, 0.64, 0.86)],
	[20.4, Color(0.54, 0.58, 0.83)],
	[24.0, Color(0.50, 0.57, 0.82)],
]


## 上面那张表是按春秋天写的：六点出太阳，差一刻七点落。冬天白天短，夏天白天长，
## 所以查表之前先把钟点换成"太阳走到哪儿了"。long 由 nature 按日子推。
const NOON := 12.4
const SPRING := 12.8

static var long := SPRING


static func sun_hour(hour: float) -> float:
	var d := fposmod(hour - NOON + 12.0, 24.0) - 12.0
	var half := long / 2.0
	var out := absf(d) * SPRING / long if absf(d) <= half else 12.0 - (12.0 - absf(d)) * (24.0 - SPRING) / (24.0 - long)
	return fposmod(NOON + signf(d) * out, 24.0)


static func color_at(hour: float) -> Color:
	var h := sun_hour(hour)
	for i in range(KEYS.size() - 1):
		var a: Array = KEYS[i]
		var b: Array = KEYS[i + 1]
		if h >= a[0] and h <= b[0]:
			return (a[1] as Color).lerp(b[1], (h - a[0]) / maxf(0.001, b[0] - a[0]))
	return KEYS[0][1]


## 0 = 白天，1 = 深夜。灯、萤火、月光都看它。
static func night_at(hour: float) -> float:
	var h := sun_hour(hour)
	if h >= 12.0:
		return smoothstep(18.2, 20.2, h)
	return 1.0 - smoothstep(4.6, 6.2, h)


## 0 = 不是黄昏，1 = 晚霞最浓。水面和薄雾看它变色。
static func dusk_at(hour: float) -> float:
	var h := sun_hour(hour)
	return maxf(smoothstep(16.4, 18.2, h) * (1.0 - smoothstep(19.6, 20.6, h)), smoothstep(4.8, 5.8, h) * (1.0 - smoothstep(6.6, 8.0, h)))
