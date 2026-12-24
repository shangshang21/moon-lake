extends RefCounted
## 灶火：几点生火、烧得多旺。烟囱的烟、屋里的炉火和灶上的热气都从这里问，所以外面看见的和里面是一回事。
##   三顿饭的时候旺；别的钟点只是煨着，天越冷煨得越旺；夜深了压成余火
##   每天开饭早一点晚一点，由“第几天”定，同一天里不会变

# 每户：[开始生火, 收火, 多旺]
const MEALS := {
	"home": [[6.2, 7.5, 0.85], [11.2, 12.3, 0.75], [17.0, 18.9, 1.0]],
	"shop": [[5.6, 8.6, 0.85], [10.4, 13.4, 1.0], [16.4, 20.2, 1.0]],
	"hut": [[4.1, 4.8, 0.55], [11.5, 12.6, 0.7], [16.9, 18.3, 0.8]],
}
# 每户几点起、几点熄火
const AWAKE := {"home": [5.6, 6.4, 22.4, 23.4], "hut": [3.9, 4.2, 22.8, 23.1], "shop": [5.2, 5.7, 21.0, 21.8]}


static func _shift(house: String, day: int, i: int) -> float:
	return (float(hash("%s %d %d" % [house, day, i]) % 1000) / 1000.0 - 0.5) * 0.6


## 正在做饭吗，0..1。
static func cooking(house: String, hour: float, day: int) -> float:
	var best := 0.0
	var i := 0
	for m in MEALS[house]:
		var s := _shift(house, day, i)
		best = maxf(best, m[2] * smoothstep(m[0] + s, m[0] + s + 0.25, hour) * (1.0 - smoothstep(m[1] + s - 0.4, m[1] + s, hour)))
		i += 1
	return best


## 火有多旺，0..1。
static func level(house: String, hour: float, day: int, temp: float) -> float:
	var cold := 1.0 - smoothstep(2.0, 16.0, temp)
	var awake := smoothstep(AWAKE[house][0], AWAKE[house][1], hour) * (1.0 - smoothstep(AWAKE[house][2], AWAKE[house][3], hour))
	return maxf(cooking(house, hour, day), lerpf(0.10, lerpf(0.16, 0.46, cold), awake))
