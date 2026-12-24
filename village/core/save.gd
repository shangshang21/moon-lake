extends RefCounted
## 存档：一个 JSON 文件，放在 user://moonlit_save.json。
## 记的东西：日子和钟点、菜园、篮子和种子、钓到过的鱼（最大尺寸）、收集册、日记、人在哪儿。
## 什么时候存：换地方、睡醒、每过一个游戏小时、关窗口。读档只在正常开游戏时（带测试参数时不读不写）。

const PATH := "user://moonlit_save.json"
const VERSION := 1


static func exists() -> bool:
	return FileAccess.file_exists(PATH)


static func write(game: Node) -> void:
	var plots := []
	for cell in game.farm.plots:
		var p: Dictionary = game.farm.plots[cell]
		plots.append([cell.x, cell.y, p["crop"], p["stage"], p["wet"], p["days"]])
	var fish := {}
	for k in game.fish_best:
		fish[str(k)] = game.fish_best[k]
	var stamps := []
	for s in game.journal.STAMPS:
		stamps.append([s[0], s[1], s[2], [s[3].position.x, s[3].position.y, s[3].size.x, s[3].size.y]])
	var data := {
		"version": VERSION,
		"day": game.clock.day,
		"hour": game.clock.hour,
		"region": game.region_id,
		"pos": [game.hero.position.x, game.hero.position.y],
		"facing": game.hero.facing,
		"plots": plots,
		"basket": game.farm.basket,
		"seeds": game.farm.seeds,
		"fish": fish,
		"stamps": stamps,
		"diary": game.journal.diary,
		"nature": game.nature.save(),
		"folk": game.folk.save(),
		"market": game.market.save(),
		"party": game.party.save(),
	}
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH))


## 读档：返回存档里的地方和位置（没有存档或读坏了就返回空字典，照常开新游戏）。
static func read(game: Node) -> Dictionary:
	if not exists():
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != VERSION:
		return {}
	game.clock.day = int(data["day"])
	game.clock.set_hour(float(data["hour"]))
	game.farm.plots.clear()
	for p in data["plots"]:
		game.farm.plots[Vector2i(int(p[0]), int(p[1]))] = {"crop": int(p[2]), "stage": int(p[3]), "wet": bool(p[4]), "days": int(p[5])}
	game.farm.loaded = true
	for i in 3:
		game.farm.basket[i] = int(data["basket"][i])
		game.farm.seeds[i] = int(data["seeds"][i])
	for k in data["fish"]:
		game.fish_best[int(k)] = int(data["fish"][k])
	game.journal.STAMPS.clear()
	for s in data["stamps"]:
		var r: Array = s[3]
		game.journal.STAMPS.append([s[0], s[1], s[2], Rect2(r[0], r[1], r[2], r[3])])
	game.journal.diary = String(data["diary"])
	game.nature.restore(data.get("nature", {}))
	game.party.restore(data.get("party", {}))
	game.market.restore(data.get("market", {}))
	game.folk.restore(data.get("folk", {}))
	return {"region": String(data["region"]), "pos": Vector2(data["pos"][0], data["pos"][1]), "facing": int(data["facing"])}


static func erase() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
