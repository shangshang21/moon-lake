extends Node
## 村里别人过的日子，和大家共用的一本账。眼下只有湖对岸的渔夫一户。
## 规矩：
##   他做什么都有原因，原因全在下面这几个数里，没有一处是掷骰子糊弄的“随机事件”
##   不提示、不弹窗。你不去看，他照样过；你要追着问为什么，追得到
## 账上记的：
##   stock  湖里还有多少鱼 0..1。他打得多、你钓得多，它就少；每天自己长回来一点
##   holes  他的网破了多少 0..1。出一趟船破一点，补一次就好
##   rack   门口钉子上挂着的鱼（1 小 … 4 大）。中午吃一条，晚上吃一条，剩下的第二天一早拿去换东西
##   warmth 他跟你熟到什么份上 0..1，只看得见它的后果：挂来的鱼从小变大
##   gift   挂在你家门上的那条，0 是没有
##   sold   中午拿去村口小馆子换铜板的几条。打得多才去，在那儿吃完饭再回来；馆子的账在 core/market.gd
##   jar    他门口多出来的一个坛子：连着空手，老板娘傍晚送来的。下回去卖鱼才还
## 测试：--fisher=mend|fish|hang|look|gift|late 直接看某一刻

const SPOTS := [Vector2(872, 214), Vector2(760, 152), Vector2(604, 176), Vector2(930, 128), Vector2(430, 262), Vector2(764, 318)]
const DOCK := Vector2(1020, 166)
const ROW := 1000.0                # 划船：一个钟头划多远（像素），等于一秒十六七格

var game: Node
var day := -1
var out := false                   # 今天出不出船
var why := ""                      # 不出船的真原因：wind / rain / ice / snow。他嘴上不认
var leave := 4.9
var back := 10.0
var spots: Array = []
var catch_today: Array = []
var stock := 0.8
var holes := 0.3
var rack: Array = []                # 昨天剩下的
var warmth := 0.0
var met := -9                      # 上次搭话是哪天
var gift := 0
var last_gift := -9
var sold := 0                      # 今天卖了几条
var delivered := -1                # 哪天的鱼已经送到了
var jar := false
var asked := 0                     # 这一回问了他几句
var poor := 0                      # 连着几天空手
var yours := 0.0                   # 你最近钓走多少，慢慢淡忘
var late := false                  # 今晚灯不灭：心里有事
var troubled := ""                 # 什么事：poor / missing
var _asked_do := ""
var decided := -1                  # 哪天的主意已经拿定了


func setup(g: Node) -> void:
	game = g
	g.clock.day_changed.connect(func(_d): _catch_up())
	g.clock.minute_changed.connect(func(_h, _m): _watch_sky())
	_watch_sky()


func _rng(d: int, what: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("fisher %d %s" % [d, what])
	return r


## 隔了几天没管他，一天一天补上。
func _catch_up() -> void:
	if day < 0:
		day = game.clock.day - 1
		last_gift = day                                # 刚认识，哪有头一天就送鱼的
	while day < game.clock.day:
		if decided < day:
			_decide()
		_close()
		day += 1


## 一天过完，结账。
func _close() -> void:
	if out:
		holes = minf(1.0, holes + _rng(day, "net").randf_range(0.10, 0.26))
	else:
		holes = 0.0                                    # 没出船的日子，网补好了
	if holes > 0.55:
		holes = 0.1                                    # 下午补的
	rack = _left(23.0)
	_deliver()
	if troubled == "poor":
		jar = true
	poor = 0 if not catch_today.is_empty() else poor + 1
	sold = 0
	out = false                                        # 新的一天，天还没亮，船都在码头
	catch_today = []
	stock = clampf(stock + 0.16 * (1.0 - stock), 0.05, 1.0)
	yours *= 0.6


## 凌晨四点多，他推开门看看天，决定今天怎么过。
func _decide() -> void:
	decided = day
	var r := _rng(day, "dawn")
	var n: Node = game.nature
	# 昨天剩得多，出门前绕过去，往你家门上挂一条。越熟，隔得越短，挑得越大
	if rack.size() >= 1 and gift == 0 and day - last_gift >= int(lerpf(6.0, 3.0, warmth)):
		rack.sort()
		gift = mini(1 + int(warmth * 3.9), rack[-1])
		last_gift = day
	catch_today = []
	why = ""
	if n.ice > 0.75:
		why = "ice"
	elif n.wind > 0.6:
		why = "wind"
	elif n.drops > 0.6:
		why = "rain"
	elif n.flakes > 1.6:
		why = "snow"
	out = why == ""
	leave = r.randf_range(4.6, 5.1)
	spots.clear()
	if out:
		var pool := SPOTS.duplicate()
		for i in 2:
			spots.append(pool.pop_at(r.randi_range(0, pool.size() - 1)))
		# 鱼少就空得多、待得久；网破了漏一半；下小雨鱼爱咬
		var luck: float = stock * r.randf_range(0.7, 1.25) * (1.0 - 0.55 * holes) * (1.2 if n.drops > 0.05 else 1.0)
		for i in int(round(luck * 4.6)):
			catch_today.append(clampi(int(round(r.randfn(1.9 + stock * 0.7, 0.8))), 1, 4))
		back = lerpf(11.2, 8.8, clampf(luck, 0.0, 1.0)) + r.randf_range(-0.3, 0.3)
		stock = maxf(0.05, stock - 0.022 * catch_today.size())
	sold = maxi(0, catch_today.size() - keep()) if catch_today.size() >= 3 else 0
	troubled = "poor" if poor >= 2 else ("missing" if warmth > 0.3 and met >= 0 and day - met >= 4 else "")
	late = troubled != ""


## 在湖上的时候天变了，提前往回划。
func _watch_sky() -> void:
	if day < game.clock.day:
		_catch_up()
	var h: float = game.clock.hour
	if decided < day and h >= 4.2:
		_decide()
	if sold > 0 and h > lunch() + 0.4:
		_deliver()
	if troubled == "poor" and h > 19.0:
		jar = true                                     # 天擦黑，有人往他门口搁了个坛子
	if out and h > leave and h < back and (game.nature.wind > 0.72 or game.nature.drops > 0.85):
		back = minf(back, h + 0.05)


## 自己留几条：晚上一条；快该给你家挂一条的日子，多留一条。
func keep() -> int:
	return 2 if gift == 0 and day + 1 - last_gift >= int(lerpf(6.0, 3.0, warmth)) else 1


func _deliver() -> void:
	if sold > 0 and delivered < day and game.market:
		delivered = day
		jar = false                                    # 坛子顺手还了
		game.market.fish_in(sold)


## 几点动身去馆子，几点吃完往回走。
func lunch() -> float:
	return maxf(11.7, back + (_leg(spots[1], DOCK) if spots.size() > 1 else 0.0) + 0.36)


func leaves() -> float:
	return lunch() + 1.25


# --- 这会儿他在干什么 -----------------------------------------------------------

func _leg(a: Vector2, b: Vector2) -> float:
	return a.distance_to(b) / ROW


## sleep 睡着 / inside 在屋里 / board 往船上走 / row 划船 / fish 在船上 / hang 往钉子上挂鱼 / mend 坐门口补网 / look 站在小码头上看水 / shop 去村口的馆子
func doing(h: float) -> String:
	if game.qa.has("fisher"):
		var k := String(game.qa["fisher"])
		if k in ["mend", "fish", "hang", "look", "row", "inside", "shop"]:
			return k
	if game.party and game.party.eve() and not game.qa.has("fisher"):      # 大年夜
		if h >= 20.2 and h < 20.4:
			return "board"
		if h >= 20.4 or h < 1.7:
			return String(boat(h)["do"])
		if h < 2.2:
			return "inside"
	var wet: bool = game.nature.drops > 0.12 or game.nature.flakes > 0.5 or game.nature.wind > 0.8
	if h < 4.1 or h >= 23.0:
		return "inside" if late and (h >= 23.0 or h < 1.4) else "sleep"
	if out:
		if h < leave:
			return "inside" if h < leave - 0.14 else "board"
		if h < back + _leg(spots[1], DOCK):
			return String(boat(h)["do"])
		if h < back + _leg(spots[1], DOCK) + 0.35:
			return "hang"
		if sold > 0 and h >= lunch() and h < leaves() + 0.45:
			return "shop"
		if h < 11.5:
			return "inside" if wet else "mend"
		if h > 14.8 and h < 16.8 and holes > 0.55:
			return "inside" if wet else "mend"
	else:
		if h > 7.2 and h < 11.5 or h > 14.6 and h < 16.8:
			return "inside" if game.nature.drops > 0.12 or game.nature.flakes > 0.5 else "mend"
	if h > 15.2 and h < 16.6 or h > 18.7 and h < 20.6:
		return "inside" if wet else "look"
	return "inside"


## 船在哪儿、船头朝哪边（1 右 -1 左）、划着还是停着。
func boat(h: float) -> Dictionary:
	if game.qa.get("fisher", "") == "fish":
		return {"at": SPOTS[5], "way": -1, "do": "fish"}
	if game.qa.get("fisher", "") == "row":
		var u := fposmod(h * 3.0, 1.0)
		return {"at": DOCK.lerp(SPOTS[5], u), "way": -1, "do": "row"}
	if game.party and game.party.eve() and (h >= 20.4 or h < 1.7):
		var mid: Vector2 = game.party.FROM
		if h >= 20.4 and h < 20.7:
			return {"at": DOCK.lerp(mid, smoothstep(0.0, 1.0, (h - 20.4) / 0.3)), "way": -1, "do": "row"}
		if h >= 1.4 and h < 1.7:
			return {"at": mid.lerp(DOCK, smoothstep(0.0, 1.0, (h - 1.4) / 0.3)), "way": 1, "do": "row"}
		return {"at": mid, "way": -1, "do": "fire"}
	if not out or h < leave or spots.size() < 2:
		return {"at": DOCK, "way": -1, "do": ""}
	var t1 := leave + _leg(DOCK, spots[0])
	var mid := lerpf(t1, back, 0.55)
	var t2 := mid + _leg(spots[0], spots[1])
	var home := back + _leg(spots[1], DOCK)
	for leg in [[leave, t1, DOCK, spots[0]], [mid, t2, spots[0], spots[1]], [back, home, spots[1], DOCK]]:
		if h >= leg[0] and h < leg[1]:
			var u: float = smoothstep(0.0, 1.0, (h - leg[0]) / (leg[1] - leg[0])) * 0.35 + (h - leg[0]) / (leg[1] - leg[0]) * 0.65
			return {"at": (leg[2] as Vector2).lerp(leg[3], u), "way": 1 if leg[3].x > leg[2].x else -1, "do": "row"}
	if h >= home:
		return {"at": DOCK, "way": -1, "do": ""}
	return {"at": spots[0] if h < mid else spots[1], "way": -1, "do": "fish"}


## 门口钉子上这会儿挂着几条。
func hanging(h: float) -> Array:
	if game.qa.has("fisher"):
		return [2, 3, 1]
	if not out or h < back + _leg(spots[1], DOCK) + 0.2:
		return []
	return _left(h).slice(-3)


## 今天打的鱼，到这个钟点还剩哪几条：打得多，中午拿去卖，只留小的；打得少，中午自己吃一条。晚上再吃一条。
func _left(h: float) -> Array:
	var left := catch_today.duplicate()
	left.sort()
	if sold > 0:
		if h > lunch() - 0.05:
			left = left.slice(0, keep())
	elif h > 11.4 and not left.is_empty():
		left.pop_front()
	if h > 17.2 and not left.is_empty():
		left.pop_front()
	return left


## 窗里亮不亮灯。十一点准时灭；没灭，就是心里有事。
func lamp_on(h: float) -> bool:
	if game.qa.get("fisher", "") == "late":
		return true
	var d := doing(h)
	if d == "sleep":
		return false
	return (h > 4.0 and h < 7.0 and d == "inside") or h > 17.4 or h < 1.5 or game.nature.cloud > 0.9 and d == "inside"


# --- 跟他搭话 -------------------------------------------------------------------

func say(h: float) -> String:
	var d := doing(h)
	if d != _asked_do or met != day:
		_asked_do = d
		asked = 0
	var away := day - met if met >= 0 else 0
	var lines: Array
	if away >= 4:
		lines = ["桥没坏吧。", "没坏就行。"]
	elif day == last_gift:
		lines = ["拿错了。", "挂错门了，有什么好问的。"]
	elif game.party.morning():
		lines = ["昨晚？睡得早，没听见。", "受潮的东西，留着占地方。"]
	elif jar:
		lines = ["坛子？她自己忘这儿的。", "汤是咸了点。喝完了。"]
	elif d == "shop":
		lines = ["吃饭。", "她家的面，还行。"] if sold < 4 else ["鱼多，占地方。", "放她那儿，省得我看着。"]
	elif yours > 5.0:
		lines = ["湖里的鱼，认得你了。", "让它们长长。"]
	elif d == "mend" and not out:
		lines = {
			"wind": ["网破了。", "破了就是破了，跟风没关系。"],
			"rain": ["网破了。", "湿线好补。"],
			"snow": ["船底要晾晾。", "雪天晾，怎么了。"],
			"ice": ["船歇着。", "冰底下的鱼也歇着。"]}.get(why, ["今天歇着。", "歇着就是歇着。"])
	elif d == "mend":
		lines = ["站边上点，挡光。", "线都是好线。"] if holes > 0.4 else ["闲着也是闲着。", "手别碰，有钩子。"]
	elif d == "hang":
		lines = ["今天没去。", "去了，跟没去一样。"] if catch_today.is_empty() else (["就这几条。", "多了占地方。"] if catch_today.size() < 4 else ["网沉。", "不是鱼多，是网沉。"])
	elif d == "look":
		if game.nature.wind > 0.5:
			lines = ["今晚把门闩好。", "我？我又不怕风。"]
		elif game.nature.cloud > 0.7:
			lines = ["没看什么。", "云厚了。"]
		else:
			lines = ["没看什么。", "水平了。"]
	elif d == "inside":
		lines = ["不早了。", "灯是忘了关。"] if h > 21.5 or h < 2.0 else ["门没锁，别进来。", "鱼汤，不多。"]
	else:
		return ""
	var line: String = lines[asked] if asked < lines.size() else "……"
	asked += 1
	if met != day:
		met = day
		warmth = minf(1.0, warmth + 0.07)
	return line


## 你从湖里钓走一条。
func you_caught() -> void:
	stock = maxf(0.05, stock - 0.02)
	yours += 1.0


func take_gift() -> int:
	var g := gift
	gift = 0
	warmth = minf(1.0, warmth + 0.05)
	return g


func save() -> Dictionary:
	return {"day": day, "out": out, "why": why, "leave": leave, "back": back, "spots": spots.map(func(p): return [p.x, p.y]), "catch": catch_today, "stock": stock, "holes": holes, "rack": rack, "warmth": warmth, "met": met, "gift": gift, "last_gift": last_gift, "poor": poor, "yours": yours, "late": late, "sold": sold, "delivered": delivered, "jar": jar, "decided": decided, "troubled": troubled}


func restore(d: Dictionary) -> void:
	if d.is_empty():                                   # 老存档里还没有他
		_watch_sky()
		return
	day = int(d["day"]); out = bool(d["out"]); why = String(d["why"]); leave = float(d["leave"]); back = float(d["back"])
	spots = (d["spots"] as Array).map(func(p): return Vector2(p[0], p[1]))
	catch_today = (d["catch"] as Array).map(func(v): return int(v))
	rack = (d["rack"] as Array).map(func(v): return int(v))
	stock = float(d["stock"]); holes = float(d["holes"]); warmth = float(d["warmth"]); met = int(d["met"]); gift = int(d["gift"])
	last_gift = int(d["last_gift"]); poor = int(d["poor"]); yours = float(d["yours"]); late = bool(d["late"]); decided = int(d["decided"]); troubled = String(d["troubled"])
	sold = int(d.get("sold", 0)); delivered = int(d.get("delivered", -1)); jar = bool(d.get("jar", false))
	_catch_up()
