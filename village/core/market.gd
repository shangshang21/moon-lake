extends Node
## 村口小馆子的账。菜、鱼、铜板在三家之间转：你种的菜、渔夫打的鱼卖到这儿，她拿来做饭，来吃饭的人付钱。
## 规矩和 core/folk.gd 一样：不提示、不弹窗，每个变化都追得到原因。
##   larder 厨房里还有什么：fish 几条，veg 三样菜各几棵。来吃饭的人一天天把它吃掉
##   menu   黑板上今天写的菜，早上九点照着厨房里有的东西写。有什么写什么，没有就没有
##   price  收菜的价：她那儿缺就贵，堆满了就不要了
##   saved  她攒下的钱。菜单上样数多，来的人就多，攒得就快；攒够了，门口会多出点东西
##   purse  你兜里的铜板；owed 你欠她的，墙上画着正字
## 测试：--market=lunch|busy|poor|rich

const VEG := ["胡萝卜", "卷心菜", "南瓜"]
const FULL := 6                       # 一样菜最多囤几棵
const DAILY := 3                      # 一样菜一天最多收几棵，多了她搬不动
const BETTER := [36.0, 84.0, 150.0]   # 攒到多少，门口添一样东西：第二盏灯笼、一串小灯、窗台的花
const OPEN := 6.0
const CLOSE := 21.0

## 每样菜：黑板上的名字、价钱、说法。前面的先写
const DISHES := {
	"redfish": ["红烧鱼", 5], "soup": ["豆腐鱼汤", 4], "cabbage": ["白菜肉丝面", 3], "carrot": ["胡萝卜焖饭", 3],
	"pumpkin": ["南瓜粥", 2], "ginger": ["热姜汤", 1], "bean": ["绿豆汤", 1], "plain": ["阳春面", 2], "dumpling": ["饺子", 0]}

var game: Node
var day := -1
var larder := {"fish": 1, "veg": [2, 1, 0]}
var menu: Array = ["carrot", "plain"]
var no_fish := false                   # 黑板最后一行写着“鱼 看天”
var took := [0, 0, 0]                  # 今天收了你几棵
var saved := 12.0
var purse := 6
var owed := 0
var eaten := {}                        # 哪样菜哪天吃的：老吃一样，她会给你换一样
var written := -1                      # 哪天的黑板已经写了
var last_sold := -9
var guests := 0                        # 今天来了几桌
var rewrote := 0                      # 黑板改过几回，画面看它重画
var bought := 0                        # 今天收了渔夫几条鱼


func setup(g: Node) -> void:
	game = g
	day = g.clock.day
	g.clock.day_changed.connect(func(_d): _catch_up())
	g.clock.minute_changed.connect(func(_h, _m): tick())
	tick()
	match String(g.qa.get("market", "")):
		"rich":
			saved = 200.0
			larder = {"fish": 4, "veg": [5, 5, 4]}
			purse = 30
		"poor":
			larder = {"fish": 0, "veg": [0, 0, 0]}
			purse = 0
	if g.qa.has("market"):
		written = -1
		tick()


func _rng(d: int, what: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash("shop %d %s" % [d, what])
	return r


func tick() -> void:
	if day < game.clock.day:
		_catch_up()
	if written < day and game.clock.hour >= 9.0:
		_write()


func _catch_up() -> void:
	while day < game.clock.day:
		if written < day:
			_write()
		_close()
		day += 1


## 早上九点，照着厨房里有的写黑板。
func _write() -> void:
	written = day
	var v: Array = larder["veg"]
	menu = []
	if larder["fish"] >= 3:
		menu.append("redfish")
	if larder["fish"] >= 1:
		menu.append("soup")
	for k in [["cabbage", 1], ["carrot", 0], ["pumpkin", 2]]:
		if v[k[1]] >= 1:
			menu.append(k[0])
	var n: Node = game.nature
	if n.temp < 7.0 or n.drops > 0.3:
		menu.append("ginger")
	elif n.temp > 26.0:
		menu.append("bean")
	if feast():
		menu.push_front("dumpling")
	menu = menu.slice(0, 4)
	menu.append("plain")                        # 阳春面什么时候都有
	no_fish = larder["fish"] < 1


## 大年夜和第二天：饺子，谁来都有，不收钱。
func feast() -> bool:
	return game.party != null and (game.party.eve() or game.party.fired == game.clock.day)


## 打烊结账：来了几桌、吃掉什么、攒下多少。
func _close() -> void:
	var r := _rng(day, "guests")
	var n: Node = game.nature
	var foul: float = maxf(n.drops, maxf(n.flakes * 0.4, n.wind - 0.5))
	guests = maxi(1, int(round((1.0 + menu.size() * 0.9) * r.randf_range(0.8, 1.2) * (1.0 - 0.6 * clampf(foul, 0.0, 1.0)))))
	for i in guests:
		var d: String = menu[r.randi_range(0, menu.size() - 1)]
		saved += float(DISHES[d][1]) * 0.5            # 一半是本钱
		use(d)
	var v: Array = larder["veg"]
	if day % 4 == 0:                                  # 她屋后自己也种一点
		for i in 3:
			v[i] = mini(FULL, v[i] + (1 if i != 2 or day % 8 == 0 else 0))
	larder["fish"] = mini(larder["fish"], 5)
	if n.temp > 10.0 and larder["fish"] > 1:          # 鱼放不住，天热一夜少一条
		larder["fish"] -= 1
	took = [0, 0, 0]
	bought = 0


func use(d: String) -> void:
	var v: Array = larder["veg"]
	match d:
		"redfish", "soup": larder["fish"] = maxi(0, larder["fish"] - 1)
		"cabbage": v[1] = maxi(0, v[1] - 1)
		"carrot": v[0] = maxi(0, v[0] - 1)
		"pumpkin": v[2] = maxi(0, v[2] - 1)


func open(h: float) -> bool:
	return h >= OPEN and h < CLOSE


## 门口添了几样东西了，0..3。
func better() -> int:
	var k := 0
	for b in BETTER:
		k += int(saved >= b)
	return k


# --- 收菜 ----------------------------------------------------------------------

## 这会儿一棵给几个铜板；0 是不要。
func price(crop: int) -> int:
	var have: int = larder["veg"][crop]
	if have >= FULL or took[crop] >= DAILY:
		return 0
	return (3 if crop == 2 else 2) + (1 if have <= 1 else 0) - (1 if have >= 4 else 0)


## 把篮子里她要的菜都给她。返回 [[哪种, 几个铜板], …]
func sell() -> Array:
	var out := []
	for c in 3:
		while game.farm.basket[c] > 0 and price(c) > 0:
			var p := price(c)
			game.farm.basket[c] -= 1
			larder["veg"][c] += 1
			took[c] += 1
			out.append([c, p])
			if owed > 0:                                # 先抵欠账
				var pay := mini(owed, p)
				owed -= pay
				p -= pay
			purse += p
	if not out.is_empty():
		last_sold = day
		game.farm.changed.emit()
	return out


## 渔夫送来几条。
func fish_in(n: int) -> void:
	larder["fish"] += n
	bought += n
	saved = maxf(0.0, saved - n * 0.6)
	if written == day and no_fish:                    # 黑板上“鱼 看天”那行擦了，添上
		no_fish = false
		menu = (["redfish", "soup"] if larder["fish"] >= 3 else ["soup"]) + menu
		menu = menu.slice(0, menu.size() - 1).slice(0, 4) + ["plain"]
		rewrote += 1


# --- 吃饭 ----------------------------------------------------------------------

## 坐下来，她给你们上什么：菜单上最久没吃过的那样，差不多久就挑靠前的。
func choose() -> String:
	var best := "plain"
	var old := -999
	if "dumpling" in menu and int(eaten.get("dumpling", -9)) < day:
		return "dumpling"
	for d in menu:
		var gap: int = day - int(eaten.get(d, -30))
		if d in ["ginger", "bean"]:
			gap -= 20                                   # 汤水不当饭
		if gap > old:
			old = gap
			best = d
	return best


func order(d: String) -> void:
	eaten[d] = day
	use(d)
	var p: int = DISHES[d][1]
	saved += p * 0.5
	if purse >= p:
		purse -= p
	else:
		owed += p - purse
		purse = 0


## 她在窗口里跟你说的话。知道什么说什么，不编。
func say(h: float, asked: int) -> String:
	var f: Node = game.folk
	var lines: Array = []
	if not open(h):
		return ""
	if game.party and game.party.eve() and h > 12.0:
		lines.append("今晚早些关门，去湖边站站。")
		lines.append("饺子不收钱，坐。")
	elif game.party and game.party.morning():
		lines.append("他那一箱子，攒了一年。别跟他说我说的。")
		lines.append("昨晚剩的饺子，煎一煎更香。")
	if owed > 0:
		lines.append("墙上那几笔不急，记着就行。")
	if f.troubled == "poor":
		lines.append("湖对岸那位两天没打着鱼了，嘴上不说。")
	elif no_fish and not f.out and h > 5.0:
		lines.append({"wind": "今天没鱼。风大，他准说网破了。", "rain": "今天没鱼，雨太大。", "ice": "湖上冻住了，鱼是没有的。", "snow": "雪下成这样，谁出船。"}.get(f.why, "鱼要等明天。"))
	elif bought > 0:
		lines.append("鱼是中午刚送来的，%s。" % ("他今天话都多了半句" if bought >= 4 else "还动呢"))
	if f.yours > 5.0:
		lines.append("老陈说湖里的鱼叫人钓瘦了。")
	var v: Array = larder["veg"]
	for c in [2, 1, 0]:
		if v[c] == 0:
			lines.append("%s没了，你地里有就拿来。" % VEG[c])
			break
	if last_sold == day:
		lines.append("你那菜新鲜，中午就叫人吃了。" if h > 12.5 else "泥都没干，好菜。")
	if h < 9.0:
		lines.append("粥刚好，黑板还没写。")
	elif h > 19.5:
		lines.append("锅还热着。")
	elif h > 14.0 and h < 16.0:
		lines.append("这会儿清静，坐着歇歇。")
	else:
		lines.append("坐，别站着。")
	return lines[asked % lines.size()]


# --- 存档 ----------------------------------------------------------------------

func save() -> Dictionary:
	return {"day": day, "fish": larder["fish"], "veg": larder["veg"], "menu": menu, "no_fish": no_fish, "took": took, "saved": saved, "purse": purse, "owed": owed, "eaten": eaten, "written": written, "last_sold": last_sold, "guests": guests, "bought": bought}


func restore(d: Dictionary) -> void:
	if d.is_empty():
		day = game.clock.day
		written = -1
		tick()
		return
	var ints := func(a): return (a as Array).map(func(v): return int(v))
	day = int(d["day"]); larder = {"fish": int(d["fish"]), "veg": ints.call(d["veg"])}; menu = d["menu"]; no_fish = bool(d["no_fish"])
	took = ints.call(d["took"]); saved = float(d["saved"]); purse = int(d["purse"]); owed = int(d["owed"]); eaten = d["eaten"]
	written = int(d["written"]); last_sold = int(d["last_sold"]); guests = int(d["guests"]); bought = int(d["bought"])
	_catch_up()
	tick()
