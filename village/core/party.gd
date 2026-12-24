extends Node
## 过年。12 月 31 日，还有除夕，湖对岸那位天黑以后把船划到湖心，放一晚上烟花。
## 这个村子里看不见天，月亮也只在水里，所以烟花也开在水里。
##   九点起     隔一会儿试一发
##   十一点半起 越来越勤，零点前停一小会儿，他在等
##   零点       七十几秒，一口气放完
##   天亮       雪地上剩些红纸屑；问他，他说睡得早
## 真到了那一晚，八点以后村里的钟和你的钟走得一样快，零点就是零点。
## 测试：--date=12-31 --hour=23.95

const EVES := {2027: [2, 5], 2028: [1, 25], 2029: [2, 12], 2030: [2, 2], 2031: [1, 22], 2032: [2, 10]}      # 除夕
const FROM := Vector2(790, 160)        # 船停在哪儿放
const RISE := 0.95                     # 从船上到炸开，几秒
const LIFE := [2.4, 3.9, 2.3, 2.9, 4.6]      # 圆 / 金柳 / 环 / 变色带响 / 鱼
const SLOTS := 12
const GOLD := Vector3(1.0, 0.76, 0.36)
const HUES := [Vector3(1.0, 0.36, 0.32), Vector3(1.0, 0.76, 0.36), Vector3(0.42, 0.95, 0.62), Vector3(0.52, 0.66, 1.0), Vector3(1.0, 0.52, 0.80), Vector3(0.80, 0.56, 1.0), Vector3(0.95, 0.94, 0.86)]

var game: Node
var fired := -9                        # 哪天半夜放完的（村里的日子）
var shells: Array[Dictionary] = []     # {at, t, kind, size, hue, said}
var finale := -1.0
var flash := 0.0                       # 这会儿天上有多亮
var tint := Vector3.ONE
var quiet := 99.0                      # 离上一声响过去几秒
var _plan: Array = []
var _wait := 2.0
var _rng := RandomNumberGenerator.new()
var _lamps: Array = []
var _lamps_of: Node = null
var _synced := false


func setup(g: Node) -> void:
	game = g
	_rng.randomize()


## 今天是不是大年夜（夜里两点以前都算前一天，见 nature.gd）
func eve() -> bool:
	var n: Node = game.nature
	if n.month == 12 and n.day == 31:
		return true
	var y: int = Time.get_date_dict_from_system()["year"]
	return EVES.has(y) and EVES[y][0] == n.month and EVES[y][1] == n.day


func on() -> bool:
	return eve() and (game.clock.hour >= 19.5 or game.clock.hour < 1.7)


## 船在湖心
func afloat() -> bool:
	return eve() and (game.clock.hour >= 20.7 or game.clock.hour < 1.4)


## 正热闹：狗害怕，人都看着湖
func loud() -> bool:
	return quiet < 7.0


## 放完了的那个白天
func morning() -> bool:
	return fired == game.clock.day and game.clock.hour > 3.0


# --- 和真的钟对上 ---------------------------------------------------------------

func _sync() -> void:
	if not game.qa.is_empty() or not eve():
		return
	var d := Time.get_datetime_dict_from_system()
	follow(d["hour"] + d["minute"] / 60.0 + d["second"] / 3600.0)


## real：真的钟这会儿几点。
func follow(real: float) -> void:
	var c: Node = game.clock
	if not _synced:
		if real >= 20.0 or real < 1.0:
			_synced = true
			var before: float = c.hour
			if real < before and not (before > 20.0 and real < 1.0):
				c.sleep_to(real)
			else:
				if real < before:
					c.day += 1
					c.day_changed.emit(c.day)
				c.set_hour(real)
			c.minutes_per_second = 1.0 / 60.0
	elif c.minutes_per_second < 0.5:
		var off := absf(fposmod(real - c.hour + 12.0, 24.0) - 12.0)
		if real >= 1.0 and real < 20.0 or off > 0.2:      # 一点了，或者他去睡了：照村里的快慢走
			c.minutes_per_second = 1.0


# --- 放 --------------------------------------------------------------------------

func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game.region) or game.nature == null:
		return
	_sync()
	quiet += delta
	var h: float = game.clock.hour
	if on():
		var n: Node = game.nature
		if n.sky != "clear" and not n.held:              # 天给面子，雪停了
			n.sky = "clear"
			n.hours_left = 7.0
	if afloat():
		if h < 0.6 and fired != game.clock.day:
			fired = game.clock.day
			finale = 0.0
			_write_plan()
		if finale >= 0.0:
			finale += delta
			while not _plan.is_empty() and _plan[0][0] <= finale:
				var p: Array = _plan.pop_front()
				_send(p[1], p[2], p[3], p[4])
			if _plan.is_empty() and shells.is_empty():
				finale = -1.0
				_wait = 9.0
		elif h > 20.95 or h < 1.1:
			_wait -= delta
			if _wait <= 0.0:
				_wait = _rng.randf_range(14.0, 28.0)
				if h > 23.5:
					_wait = _rng.randf_range(3.0, 6.0) if h < 23.86 else 30.0
				if h < 23.94:
					_send(Vector2(_rng.randf_range(640, 940), _rng.randf_range(250, 350)), [0, 0, 2, 3][_rng.randi() % 4], _rng.randf_range(46, 74), HUES[_rng.randi() % HUES.size()])
	_fly(delta)
	_shine()


## 零点那一场，按秒写好的。
func _write_plan() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1231
	_plan = [[1.0, Vector2(790, 300), 1, 124.0, GOLD]]
	var t := 5.0
	for k in 7:                                        # 一左一右，两发一对
		var hue: Vector3 = HUES[[0, 3, 2, 4, 1, 5, 6][k]]
		_plan.append([t, Vector2(690 - (k % 3) * 34, 290 + (k % 2) * 46), [0, 3][k % 2], 72.0, hue])
		_plan.append([t + 0.35, Vector2(890 + (k % 3) * 34, 290 + (k % 2) * 46), [0, 3][k % 2], 72.0, hue])
		t += 1.9
	for k in 5:                                        # 一串环，从西到东
		_plan.append([t + k * 0.32, Vector2(600 + k * 95, 330 - absf(k - 2.0) * 22.0), 2, 50.0, HUES[[4, 5, 3, 5, 4][k]]])
	t += 4.4
	_plan.append([t, Vector2(790, 306), 4, 104.0, Vector3(1.0, 0.58, 0.30)])      # 他自己最喜欢的那一发
	t += 5.6
	for k in 26:
		_plan.append([t, Vector2(r.randf_range(590, 990), r.randf_range(230, 390)), [0, 0, 3, 2, 0, 3][k % 6], r.randf_range(50, 88), HUES[r.randi() % HUES.size()]])
		t += r.randf_range(0.45, 0.75)
	t += 2.6
	for k in 18:
		_plan.append([t + k * 0.24, Vector2(r.randf_range(600, 980), r.randf_range(240, 370)), 0 if k % 3 else 3, r.randf_range(44, 70), HUES[[6, 1, 0][k % 3]]])
	t += 5.4
	for k in 3:                                        # 最后三棵金柳，慢慢垂下来
		_plan.append([t + [0.5, 0.0, 0.9][k], Vector2([640, 790, 940][k], [320, 285, 320][k]), 1, [112.0, 138.0, 112.0][k], GOLD])


func _send(at: Vector2, kind: int, size: float, hue: Vector3) -> void:
	if shells.size() >= SLOTS:
		shells.pop_front()
	shells.append({"at": at, "t": -RISE, "kind": kind, "size": size, "hue": hue, "said": false})
	_sound("fw_rise_%d" % (_rng.randi() % 2), -25.0 if finale >= 0.0 else -17.0)


func _fly(delta: float) -> void:
	flash = 0.0
	var mix := Vector3.ZERO
	for s in shells:
		s["t"] += delta
		var t: float = s["t"]
		if t > 0.22 and not s["said"]:                   # 光先到，声音后到
			s["said"] = true
			quiet = 0.0
			var big: float = clampf((s["size"] - 44.0) / 80.0, 0.0, 1.0)
			_sound("fw_boom_%d" % (_rng.randi() % 3), lerpf(-15.0, -7.0, big))
			if s["kind"] in [1, 3]:
				_sound("fw_crackle", -17.0)
		if t > 0.0:
			var k: float = s["size"] / 80.0 * (exp(-t * 2.0) if s["kind"] != 1 else exp(-t * 0.9) * 0.8) * minf(1.0, t / 0.06)
			flash += k
			mix += (s["hue"] as Vector3) * k
	shells.assign(shells.filter(func(s): return s["t"] < LIFE[s["kind"]]))
	tint = mix / flash if flash > 0.001 else Vector3.ONE


func _sound(what: String, db: float) -> void:
	var off: float = {"moon_lake": 0.0, "yard": -9.0, "lane": -8.0}.get(game.region_id, -19.0)
	if off < 0.0 and what != "" and not what.begins_with("fw_boom"):
		return
	game.sfx(what, db + off, 0.12)


## 光：湖边每朵各照各的；别的地方只看见北边天上一闪一闪。
func _shine() -> void:
	var r: Node = game.region
	if _lamps_of != r:
		_lamps_of = r
		_lamps.clear()
	var lake: bool = game.region_id == "moon_lake"
	if lake:
		var a := PackedVector4Array()
		var b := PackedVector4Array()
		for s in shells:
			a.append(Vector4(s["at"].x, s["at"].y, floorf(s["t"] * 24.0) / 24.0, s["kind"]))
			b.append(Vector4(s["hue"].x, s["hue"].y, s["hue"].z, s["size"]))
		r.water_mat.set_shader_parameter("booms", a.size())
		if not a.is_empty():
			a.resize(SLOTS)
			b.resize(SLOTS)
			r.water_mat.set_shader_parameter("boom", a)
			r.water_mat.set_shader_parameter("boom_hue", b)
	if shells.is_empty() and _lamps.is_empty() or r.get("lamps") == null or r.camera == null or game.region_id == "cottage":
		return
	if _lamps.is_empty():
		for k in (4 if lake else 1):
			_lamps.append(r.lamp(Vector2.ZERO, 330.0 if lake else 520.0, 0.0))
	if not lake:
		_lamps[0]["at"] = r.camera.position + Vector2(0, -game.view.y * 0.5)
		_lamps[0]["hue"] = tint
		_lamps[0]["power"] = minf(flash, 1.6) * 0.55
		return
	var live := shells.filter(func(s): return s["t"] > 0.0)
	live.sort_custom(func(x, y): return x["t"] < y["t"])
	for k in 4:
		var l: Dictionary = _lamps[k]
		if k >= live.size():
			l["power"] = 0.0
			continue
		var s: Dictionary = live[k]
		l["at"] = s["at"]
		l["hue"] = s["hue"]
		l["radius"] = 190.0 + s["size"] * 2.1
		l["power"] = s["size"] / 80.0 * (exp(-s["t"] * 1.9) if s["kind"] != 1 else exp(-s["t"] * 0.8) * 0.8) * 1.7


func save() -> Dictionary:
	return {"fired": fired}


func restore(d: Dictionary) -> void:
	fired = int(d.get("fired", -9))
