extends Node
## 村子的“身体”：只记几个数，天气去改这些数，画面全从这些数里来。
##   落雪 fallen、化雪 melted（厘米，只增不减；雪化光了两个一起归零）
##     某一处的雪厚 = 落雪 × 这里接得住多少 − 化雪 × 这里化得多快，见 depth_at()
##   thaw 雪人和雪灯堆好以后一共挨了多少化雪；thaw >= GONE 就是没有雪人
##   wet 地面湿度、pool 积水、ice 湖冰、frozen 冻住没有，都是 0..1
## 每帧推进一点；离开一阵子再回来，catch_up() 按一小时一步补算。
## 测试：--sky=snow/heavy_snow/rain/storm/cloudy/clear/fog  --fallen=14 --melted=6 --wet=1 --pool=0.6 --temp=3
##       --rush=30 让游戏里的时间快 30 倍

const SKY := preload("res://village/core/sky.gd")

# 天气：云量、雪（厘米/时）、雨（0..1）、气温偏移、风
const KINDS := {
	"clear": [0.05, 0.0, 0.0, 1.5, 0.25], "cloudy": [0.75, 0.0, 0.0, 0.0, 0.40], "fog": [0.55, 0.0, 0.0, 0.0, 0.05],
	"snow": [0.92, 1.3, 0.0, -2.5, 0.30], "heavy_snow": [1.0, 3.0, 0.0, -3.5, 0.65],
	"rain": [0.90, 0.0, 0.55, -1.5, 0.35], "storm": [1.0, 0.0, 1.0, -3.0, 0.90],
}
# 每个月白天的平均气温（没有特指哪个地方：温带，四季分明）
const MONTH_TEMP := [-1.0, 2.0, 8.0, 15.0, 20.0, 24.0, 27.0, 26.0, 21.0, 15.0, 8.0, 1.0]

const GONE := 60.0                # 化到这个数，连掉在地上的围巾也收走了

var game: Node
var sky := "clear"
var hours_left := 6.0
var temp := 0.0
var cloud := 0.0
var snowing := 0.0
var raining := 0.0
var wind := 0.3
var fallen := 0.0
var melted := 0.0
var wet := 0.0
var pool := 0.0
var ice := 0.0
var frozen := 0.0
var melt_rate := 0.0
var thaw := GONE
var month := 12
var day := 24
var held := false                # 测试时按住天气不让它自己换
var temp_held := false
var _rng := RandomNumberGenerator.new()


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	var d := Time.get_date_dict_from_system()
	month = d["month"]
	day = d["day"]
	if g.qa.has("date"):                                  # 例：--date=4-20
		var md := String(g.qa["date"]).split("-")
		month = int(md[0])
		day = int(md[1])
	if g.snowy:
		month = 12 if not winter() else month
		sky = "snow"
		hours_left = 9.0
		fallen = 14.0
		thaw = 0.0
		ice = 0.7
		frozen = 1.0
	else:
		_next()
	for k in ["fallen", "melted", "wet", "pool", "ice"]:
		if g.qa.has(k):
			set(k, float(g.qa[k]))
	if g.qa.has("melted"):
		thaw = melted
	if g.qa.has("sky"):
		sky = String(g.qa["sky"])
		held = true
	_settle()
	if g.qa.has("temp"):
		temp = float(g.qa["temp"])
		temp_held = true
	frozen = 1.0 if temp < -1.0 else 0.0
	push()


func winter() -> bool:
	return month in [12, 1, 2]


func festive() -> bool:
	return (month == 12 and day >= 20) or (month == 1 and day <= 6)


func _settle() -> void:
	var k: Array = KINDS[sky]
	cloud = k[0]
	snowing = k[1]
	raining = k[2]
	wind = k[4]
	temp = _temp_goal()


func _temp_goal() -> float:
	var a: float = MONTH_TEMP[month - 1]
	var b: float = MONTH_TEMP[month % 12] if day > 15 else MONTH_TEMP[(month + 10) % 12]
	var mean := lerpf(a, b, absf(day - 15) / 30.0)
	var h: float = game.clock.hour
	var swing := 5.0 * (1.0 - cloud * 0.6)                       # 阴天昼夜差得少
	return mean + sin((h - 9.0) / 24.0 * TAU) * swing + KINDS[sky][3]


func _next() -> void:
	var w: Dictionary
	if month in [12, 1, 2]:
		w = {"clear": 34, "cloudy": 28, "snow": 22, "heavy_snow": 8, "fog": 8}
	elif month in [3, 4, 5]:
		w = {"clear": 38, "cloudy": 26, "rain": 26, "fog": 10}
	elif month in [6, 7, 8]:
		w = {"clear": 46, "cloudy": 18, "rain": 18, "storm": 18}
	else:
		w = {"clear": 48, "cloudy": 26, "rain": 16, "fog": 10}
	w.erase(sky)
	if sky in ["clear", "fog"]:                                  # 不能上一刻大晴天、下一刻就下起来：先阴一会儿
		for k in ["snow", "heavy_snow", "rain", "storm"]:
			w.erase(k)
	var total := 0
	for k in w:
		total += w[k]
	var r := _rng.randi_range(1, total)
	for k in w:
		r -= w[k]
		if r <= 0:
			sky = k
			break
	hours_left = {"clear": 9.0, "cloudy": 4.0, "fog": 3.0, "snow": 7.0, "heavy_snow": 4.0, "rain": 6.0, "storm": 2.5}[sky] * _rng.randf_range(0.7, 1.4)


func _process(delta: float) -> void:
	if game == null or game.clock.paused:
		return
	var rush := float(game.qa.get("rush", 1.0))
	step(delta * game.clock.minutes_per_second / 60.0 * rush)
	push()


## 往前走 h 个游戏小时。
func step(h: float) -> void:
	if not held:
		hours_left -= h
		if hours_left <= 0.0:
			_next()
	var k: Array = KINDS[sky]
	var ease := 1.0 - exp(-h * 2.6)                               # 天气换过来大约要二十多分钟（游戏里）
	cloud = lerpf(cloud, k[0], ease)
	snowing = lerpf(snowing, k[1], ease)
	raining = lerpf(raining, k[2], ease)
	wind = lerpf(wind, k[4], ease)
	if not temp_held:
		temp = lerpf(temp, _temp_goal(), 1.0 - exp(-h * 0.9))
	var day_light: float = 1.0 - SKY.night_at(game.clock.hour)
	var sun := day_light * (1.0 - cloud)
	if temp > 1.5 and snowing > 0.0:                               # 太暖，落下来就是雨
		raining = maxf(raining, snowing * 0.25)
		fallen += snowing * 0.15 * h
	else:
		fallen += snowing * h
	# 化雪：靠暖，也靠晒；下着雨化得更快
	melt_rate = maxf(0.0, temp) * 0.16 + (sun * 1.0 if temp > -2.0 else 0.0) + raining * 0.6
	if thaw < GONE:
		thaw = minf(GONE, thaw + melt_rate * h)
	if fallen > 0.0:
		melted += melt_rate * h
		if fallen * 1.25 - melted * 0.55 <= 0.0:                   # 连最难化的地方也光了
			fallen = 0.0
			melted = 0.0
	else:
		melt_rate = 0.0
		for key in get_meta_list():                                   # 雪没了，踩出来的路也就没了
			if key.begins_with("trod_"):
				(get_meta(key) as Image).fill(Color(0, 0, 0))
	wet = clampf(wet + (raining * 1.1 + minf(melt_rate, 2.0) * 0.30) * h - (0.035 + 0.10 * sun * clampf(temp / 15.0, 0.1, 1.5) + wind * 0.02) * h, 0.0, 1.0)
	pool = clampf(pool + (raining * raining * 0.30 + minf(melt_rate, 2.0) * 0.075) * h * smoothstep(0.55, 0.95, wet) - (0.022 + 0.05 * sun * clampf(temp / 12.0, 0.1, 1.5)) * h, 0.0, 1.0)
	frozen = clampf(frozen + (0.5 if temp < -0.5 else -0.8) * h, 0.0, 1.0)
	ice = clampf(ice + (clampf(-temp, 0.0, 8.0) * 0.012 - clampf(temp, 0.0, 12.0) * 0.012 - sun * 0.004) * h, 0.0, 1.0)


func catch_up(hours: float) -> void:
	for i in range(int(clampf(hours, 0.0, 96.0))):
		step(1.0)
	push()


## 某一处的雪有多厚（厘米）。c、m 是脾气图里的“接雪”和“化雪”，和着色器里用同一条式子。
func depth(c: float, m: float) -> float:
	return fallen * (0.10 + 1.15 * c) - melted * (0.55 + 1.6 * m)


func snow_average() -> float:
	return maxf(0.0, depth(0.77, 0.40))


## 雪又积厚了，雪人已经不像样：趁没人看着（换地方、隔了一夜）重新堆一个。
func rebuild_snowman() -> void:
	if winter() and thaw > 9.0 and snow_average() > 7.0:
		thaw = 0.0


## 光从哪边来、直射光有多少。早上从左边，傍晚从右边；夜里换成月亮，固定在左上。
func light() -> Array:
	var h: float = game.clock.hour
	var night: float = SKY.night_at(h)
	var k := clampf((h - 6.0) / 12.5, 0.0, 1.0)                    # 0 日出 → 1 日落
	var dir := Vector3(lerpf(-0.85, 0.85, k), -0.50, 0.42 + 0.60 * sin(k * PI)).lerp(Vector3(-0.55, -0.45, 0.70), night).normalized()
	return [dir, (1.0 - smoothstep(0.35, 0.85, cloud)) * lerpf(1.0, 0.7, night)]


## 太阳有多亮：给天色和影子用。
func gloom() -> float:
	return cloud * (0.55 if snowing > raining else 0.8)


func push() -> void:
	var r := RenderingServer
	r.global_shader_parameter_set("n_fallen", fallen)
	r.global_shader_parameter_set("n_melted", melted)
	r.global_shader_parameter_set("n_wet", wet)
	r.global_shader_parameter_set("n_pool", pool)
	r.global_shader_parameter_set("n_rain", raining)
	r.global_shader_parameter_set("n_frozen", frozen)
	r.global_shader_parameter_set("n_ice", ice)
	r.global_shader_parameter_set("n_winter", 1.0 if winter() else 0.0)


func save() -> Dictionary:
	return {"sky": sky, "left": hours_left, "temp": temp, "fallen": fallen, "melted": melted, "wet": wet, "pool": pool, "ice": ice, "thaw": thaw, "at": Time.get_unix_time_from_system()}


func restore(d: Dictionary) -> void:
	if d.is_empty() or game.qa.has("sky"):
		return
	sky = String(d.get("sky", sky))
	if not KINDS.has(sky):
		sky = "clear"
	hours_left = float(d.get("left", 3.0))
	_settle()
	for k in ["temp", "fallen", "melted", "wet", "pool", "ice", "thaw"]:
		set(k, float(d.get(k, get(k))))
	# 离开多久，这边就过了多久（最多补四天）
	catch_up((Time.get_unix_time_from_system() - float(d.get("at", 0.0))) / 3600.0)
