extends Node
## 菜园的状态：哪一格种了什么、长到第几天、今天浇没浇水；篮子里收了多少；还剩多少种子。
## 跟着游戏走，不跟着地图走：进屋、去湖边再回来，菜还在原地长。

signal changed

const CROPS := ["胡萝卜", "卷心菜", "南瓜"]
const DAYS_TO_RIPE := [3, 4, 5]        # 浇水的天数，攒够就到下一阶段（共 4 阶段）

var plots := {}                         # Vector2i -> {"crop": int, "stage": int, "wet": bool, "days": int}
var basket := [0, 0, 0]
var seeds := [6, 6, 4]
var origin := Vector2(736, 408)
var step := Vector2(24, 30)
var size := Vector2i(13, 5)
var loaded := false                    # 从存档读出来的菜园，不再按开局重新撒


func setup(layout: Dictionary) -> void:
	if loaded or not plots.is_empty():
		return
	# 开局：菜园里已经有一些在长、几株已经熟了，留出空位给新种的
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for cr in layout.get("crops", []):
		var cell := cell_at(Vector2(cr[0], cr[1]))
		if not valid(cell) or plots.has(cell):
			continue
		var kind: int = ([1, 0, 1, 2][int(cr[2])] as int) if int(cr[2]) > 0 else rng.randi_range(0, 2)
		var roll: float = rng.randf()
		var stage: int = 3 if roll < 0.45 else (2 if roll < 0.75 else 1)
		if int(cr[2]) == 0:
			stage = 1
		plots[cell] = {"crop": kind, "stage": stage, "wet": rng.randf() < 0.3, "days": 0}


func cell_at(p: Vector2) -> Vector2i:
	return Vector2i(roundi((p.x - origin.x) / step.x), roundi((p.y - origin.y) / step.y))


func cell_pos(cell: Vector2i) -> Vector2:
	return origin + Vector2(cell) * step


func valid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y


func water(cell: Vector2i) -> bool:
	if not plots.has(cell) or plots[cell]["wet"] or plots[cell]["stage"] >= 3:
		return false
	plots[cell]["wet"] = true
	changed.emit()
	return true


func plant(cell: Vector2i, crop: int) -> bool:
	if plots.has(cell) or seeds[crop] <= 0:
		return false
	seeds[crop] -= 1
	plots[cell] = {"crop": crop, "stage": 0, "wet": false, "days": 0}
	changed.emit()
	return true


func harvest(cell: Vector2i) -> int:
	if not plots.has(cell) or plots[cell]["stage"] < 3:
		return -1
	var crop: int = plots[cell]["crop"]
	plots.erase(cell)
	basket[crop] += 1
	changed.emit()
	return crop


## 下雨了：菜地不用浇，天替你浇。
func rain() -> void:
	var any := false
	for cell in plots:
		if not plots[cell]["wet"]:
			plots[cell]["wet"] = true
			any = true
	if any:
		changed.emit()


## 过了一夜：浇过水的往前长一点，土干了。
func new_day() -> void:
	for cell in plots:
		var p: Dictionary = plots[cell]
		if p["wet"] and p["stage"] < 3:
			p["days"] += 1
			var need: int = DAYS_TO_RIPE[p["crop"]]
			p["stage"] = mini(3, 1 + int(p["days"] * 2 / need)) if p["days"] < need else 3
		p["wet"] = false
	changed.emit()
