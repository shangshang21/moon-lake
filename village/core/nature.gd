extends Node
## 村子的“身体”：只记几个数，天气去改这些数，画面全从这些数里来。
##   新雪 fresh、旧雪 fallen、化雪 melted（厘米）
##     某一处的雪厚 = 旧雪 × 这里接得住多少 − 化雪 × 这里化得多快（不到 0 算 0）+ 新雪 × 接得住多少，见 depth()
##     新雪单独记，是为了一下就白：不然化过一场以后，下一场得先“还债”才看得见
##     旧的两个数一起慢慢变小，白的边界不动，只是变薄，所以不会越积越离谱
##   snowed 一共下过多少雪，只给脚印用：新雪盖过 5 厘米，旧脚印就没了
##   thaw 雪人和雪灯堆好以后一共挨了多少化雪；thaw >= GONE 就是没有雪人
##   wet 地面湿度、pool 积水、ice 湖冰、frozen 冻住没有，都是 0..1
## 每帧推进一点；离开一阵子再回来，catch_up() 按一小时一步补算。
## 测试：--sky=snow/heavy_snow/rain/storm/cloudy/clear/fog/windy  --fallen=14 --melted=6 --wet=1 --pool=0.6 --temp=3
##       --rush=30 让游戏里的时间快 30 倍

const SKY := preload("res://village/core/sky.gd")

# 天气：云量、雪（厘米/时）、雨（0..1）、气温偏移、风
const KINDS := {
	"clear": [0.05, 0.0, 0.0, 1.5, 0.25], "cloudy": [0.75, 0.0, 0.0, 0.0, 0.40], "fog": [0.55, 0.0, 0.0, 0.0, 0.05],
	"snow": [0.92, 1.3, 0.0, -2.5, 0.30], "heavy_snow": [1.0, 3.0, 0.0, -3.5, 0.65],
	"windy": [0.35, 0.0, 0.0, -1.0, 0.78],
	"rain": [0.90, 0.0, 0.55, -1.5, 0.35], "storm": [1.0, 0.0, 1.0, -3.0, 0.90],
}
# 每个月白天的平均气温（没有特指哪个地方：温带，四季分明）
const MONTH_TEMP := [-1.0, 2.0, 8.0, 15.0, 20.0, 24.0, 27.0, 26.0, 21.0, 15.0, 8.0, 1.0]

const DAY_LONG := [9.8, 10.8, 12.0, 13.2, 14.3, 14.8, 14.5, 13.5, 12.3, 11.1, 10.1, 9.5]      # 每个月白天有多长（小时），天色和化雪都看它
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
var fresh := 0.0
var snowed := 0.0
var hour := 12.0                  # 村子自己的钟点：平时跟着时钟，补算的时候自己一格一格走
var flakes := 0.0                 # 这会儿真的在飘的雪（太暖的时候会变成雨）
var drops := 0.0                  # 这会儿真的在下的雨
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
var _last_unix := Time.get_unix_time_from_system()
var _rng := RandomNumberGenerator.new()


func setup(g: Node) -> void:
	game = g
	hour = g.clock.hour
	_rng.randomize()
	var d := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + int(Time.get_time_zone_from_system()["bias"]) * 60 - 7200)      # 夜里两点以前，还算前一天
	month = d["month"]
	day = d["day"]
	if g.qa.has("date"):                                  # 例：--date=4-20
		var md := String(g.qa["date"]).split("-")
		month = int(md[0])
		day = int(md[1])
	SKY.long = daylight()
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
	fresh = float(g.qa.get("newsnow", fresh))                # 不能叫 fresh，那是“删掉存档重来”
	if g.qa.has("melted"):
		thaw = melted
	if g.qa.has("sky"):
		sky = String(g.qa["sky"])
		held = not OS.has_feature("web")
		hours_left = 6.0
	_settle()
	if g.qa.has("temp"):
		temp = float(g.qa["temp"])
		temp_held = true
	frozen = 1.0 if temp < -1.0 else 0.0
	_fall()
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


## 今天白天有多长：相邻两个月之间慢慢过渡。
func daylight() -> float:
	var next: float = DAY_LONG[month % 12] if day > 15 else DAY_LONG[(month + 10) % 12]
	return lerpf(DAY_LONG[month - 1], next, absf(day - 15) / 30.0)


func _temp_goal() -> float:
	var a: float = MONTH_TEMP[month - 1]
	var b: float = MONTH_TEMP[month % 12] if day > 15 else MONTH_TEMP[(month + 10) % 12]
	var mean := lerpf(a, b, absf(day - 15) / 30.0)
	var h := hour
	var swing := 5.0 * (1.0 - cloud * 0.6)                       # 阴天昼夜差得少
	var shift: float = KINDS[sky][3]
	if sky == "clear" and winter():                               # 冬天的晴夜，比阴天冷得多
		shift = lerpf(0.0, -3.0, SKY.night_at(h))
	return mean + sin((h - 9.0) / 24.0 * TAU) * swing + shift


func _next() -> void:
	var w: Dictionary
	if month in [12, 1, 2]:
		w = {"clear": 34, "cloudy": 28, "snow": 22, "heavy_snow": 8, "fog": 8, "windy": 10}
	elif month in [3, 4, 5]:
		w = {"clear": 38, "cloudy": 26, "rain": 24, "fog": 10, "windy": 14}
	elif month in [6, 7, 8]:
		w = {"clear": 46, "cloudy": 18, "rain": 18, "storm": 18, "windy": 5}
	else:
		w = {"clear": 48, "cloudy": 26, "rain": 16, "fog": 10, "windy": 12}
	if game.snowy and winter() and w.has("snow"):                 # 日历上该下雪的日子，多下几场
		w["snow"] *= 2
		w["clear"] = int(w["clear"] * 0.7)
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
	hours_left = {"clear": 9.0, "cloudy": 4.0, "fog": 3.0, "windy": 9.0, "snow": 7.0, "heavy_snow": 4.0, "rain": 6.0, "storm": 2.5}[sky] * _rng.randf_range(0.7, 1.4)


func _process(delta: float) -> void:
	if game == null:
		return
	var now := Time.get_unix_time_from_system()
	var gap := now - _last_unix
	_last_unix = now
	if game.clock.paused:
		return
	if gap > 120.0 and gap < 1e8:                                 # 切到后台又回来：外面照样过了这么久
		catch_up(gap / 3600.0)
	hour = game.clock.hour
	_thunder(delta)
	var rush := float(game.qa.get("rush", 1.0))
	if game.qa.has("race"):                                      # 录像用：钟点和天气一起快进
		rush = float(game.qa["race"])
		game.clock.set_hour(game.clock.hour + delta / 60.0 * rush)
		var plan := String(game.qa.get("plan", ""))               # 例：--plan=cloudy@6.5;rain@8;clear@13
		for item in plan.split(";", false):
			var kv := item.split("@")
			if absf(game.clock.hour - float(kv[1])) < 0.06:
				sky = kv[0]
	step(delta * game.clock.minutes_per_second / 60.0 * rush)
	push()


## 暴雨里打雷：先一闪，隔一两秒才听见。flash 给灯光层用。
var flash := 0.0
var _bolt := 5.0


func _thunder(delta: float) -> void:
	flash = maxf(0.0, flash - delta * 3.2)
	if drops < 0.75 or sky != "storm":
		return
	_bolt -= delta
	if _bolt < 0.0:
		_bolt = _rng.randf_range(7.0, 20.0)
		flash = 1.0
		var far := _rng.randf_range(0.5, 2.4)
		get_tree().create_timer(0.16).timeout.connect(func(): flash = maxf(flash, 0.75))
		get_tree().create_timer(far).timeout.connect(func(): game.sfx("thunder_%d" % _rng.randi_range(0, 1), -4.0 - far * 3.0, 0.12))


## 天上掉的是雪还是雨：太暖，落下来就是雨；中间那一段是雨夹雪。
func _fall() -> void:
	var cold := 1.0 - smoothstep(0.5, 2.5, temp)
	flakes = snowing * cold
	drops = maxf(raining, snowing * 0.25 * (1.0 - cold))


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
	var long := daylight()
	SKY.long = long
	var sun := sin(PI * clampf((hour - 12.2 + long / 2.0) / long, 0.0, 1.0)) * (1.0 - cloud)
	_fall()
	fresh += flakes * h * (1.0 - smoothstep(16.0, 28.0, snow_average()))      # 再厚就压实了，不会一直往上长
	snowed += flakes * h
	# 化雪：靠暖，也靠晒；下着雨化得更快。先化新雪，化不掉的压成旧雪
	melt_rate = maxf(0.0, temp) * 0.16 + sun * 0.9 * smoothstep(-4.0, 1.0, temp) + drops * 0.6
	if thaw < GONE:
		thaw = minf(GONE, thaw + melt_rate * h)
	var cover := smoothstep(0.0, 6.0, snow_average())
	var packed := minf(fresh, melt_rate * h * 1.5)
	fresh -= packed
	fallen += packed
	if fallen > 0.0:
		melted += melt_rate * h
		var settle := exp(-0.02 * h)
		fallen *= settle
		melted *= settle
		if fallen * 1.25 - melted * 0.55 <= 0.35:                  # 连最难化的地方也光了
			fallen = 0.0
			melted = 0.0
	var water := minf(melt_rate, 2.0) * cover
	melt_rate *= cover
	var warm := clampf(temp / 13.0, 0.1, 1.5)
	wet = clampf(wet + (drops * 1.1 + water * 0.30) * h - (0.035 + 0.10 * sun * warm + wind * 0.02) * h, 0.0, 1.0)
	pool = clampf(pool + (drops * drops * 0.42 + water * 0.24) * h * smoothstep(0.55, 0.95, wet) - (0.022 + 0.05 * sun * warm + 0.14 * pool * pool) * h, 0.0, 1.0)
	frozen = clampf(frozen + (0.5 if temp < -0.5 else -0.8) * h, 0.0, 1.0)
	ice = clampf(ice + (clampf(-temp, 0.0, 8.0) * 0.012 - clampf(temp, 0.0, 12.0) * 0.012 - sun * 0.004) * h, 0.0, 1.0)


## 一口气补上几个小时：钟点跟着走，补完正好对上现在的时钟。最多补四天。
func catch_up(hours: float) -> void:
	var left := clampf(hours, 0.0, 96.0)
	hour = fposmod(game.clock.hour - left, 24.0)
	while left > 0.001:
		var h := minf(left, 0.5)
		step(h)
		hour = fposmod(hour + h, 24.0)
		left -= h
	hour = game.clock.hour
	push()


## 某一处的雪有多厚（厘米）。c、m 是脾气图里的“接雪”和“化雪”，和着色器里用同一条式子。
func depth(c: float, m: float) -> float:
	return maxf(0.0, fallen * (0.10 + 1.15 * c) - melted * (0.55 + 1.6 * m)) + fresh * (0.10 + 1.15 * c)


func snow_average() -> float:
	return depth(0.77, 0.40)


## 雪又积厚了，雪人已经不像样：趁没人看着（换地方、隔了一夜）重新堆一个。
func rebuild_snowman() -> void:
	if winter() and thaw > 9.0 and snow_average() > 7.0:
		thaw = 0.0


## 光从哪边来、直射光有多少。早上从左边，傍晚从右边；夜里换成月亮，固定在左上。
func light() -> Array:
	var h: float = game.clock.hour
	var night: float = SKY.night_at(h)
	var k := clampf((SKY.sun_hour(h) - 6.0) / 12.5, 0.0, 1.0)                    # 0 日出 → 1 日落
	var dir := Vector3(lerpf(-0.85, 0.85, k), -0.50, 0.42 + 0.60 * sin(k * PI)).lerp(Vector3(-0.55, -0.45, 0.70), night).normalized()
	return [dir, (1.0 - smoothstep(0.35, 0.85, cloud)) * lerpf(1.0, 0.7, night)]


## 太阳有多亮：给天色和影子用。
func gloom() -> float:
	return cloud * (0.55 if flakes > drops else 0.8)


func push() -> void:
	var r := RenderingServer
	r.global_shader_parameter_set("n_fallen", fallen)
	r.global_shader_parameter_set("n_melted", melted)
	r.global_shader_parameter_set("n_fresh", fresh)
	r.global_shader_parameter_set("n_snowed", fposmod(snowed, 64.0))
	r.global_shader_parameter_set("n_wet", wet)
	r.global_shader_parameter_set("n_wind", wind)
	r.global_shader_parameter_set("n_pool", pool)
	r.global_shader_parameter_set("n_rain", drops)
	r.global_shader_parameter_set("n_frozen", frozen)
	r.global_shader_parameter_set("n_ice", ice)
	r.global_shader_parameter_set("n_winter", 1.0 if winter() else 0.0)


func save() -> Dictionary:
	return {"sky": sky, "left": hours_left, "temp": temp, "fallen": fallen, "fresh": fresh, "snowed": snowed, "month": month, "melted": melted, "wet": wet, "pool": pool, "ice": ice, "thaw": thaw, "at": Time.get_unix_time_from_system()}


func restore(d: Dictionary) -> void:
	if d.is_empty() or game.qa.has("sky"):
		return
	sky = String(d.get("sky", sky))
	if not KINDS.has(sky):
		sky = "clear"
	hours_left = float(d.get("left", 3.0))
	if int(d.get("month", month)) != month:                       # 隔了一个月回来，先换一个这个月会有的天气
		_next()
	_settle()
	for k in ["temp", "fallen", "fresh", "snowed", "melted", "wet", "pool", "ice", "thaw"]:
		set(k, float(d.get(k, get(k))))
	# 离开多久，这边就过了多久（最多补四天）
	catch_up((Time.get_unix_time_from_system() - float(d.get("at", 0.0))) / 3600.0)
	# 日历上说今天下雪，就一定看得见雪
	if game.snowy and snow_average() < 8.0:
		fresh += (8.0 - snow_average()) / 0.9855
		thaw = 0.0
		sky = "snow"
		hours_left = 9.0
		_settle()
		push()
