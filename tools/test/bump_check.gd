extends SceneTree
## 把每块地方的每一件摆设，从八个方向各撞一遍；再从入口漫一遍水，看该去的地方是不是都还走得到。
## 用法：godot --headless --path . --script res://tools/test/bump_check.gd -- --hour=12 --date=4-20 --snow=0
var game: Node
var bad := 0


func _init() -> void:
	game = load("res://village/core/boot.gd").new()
	root.add_child.call_deferred(game)
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func free_at(p: Vector2) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(14, 6)
	q.shape = r
	q.transform = Transform2D(0.0, p + Vector2(0, -3))
	q.collision_mask = 1
	q.exclude = [game.hero.get_rid()]
	return game.region.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _run() -> void:
	current_scene = game
	await _wait(3)
	for id in ["moon_lake", "yard", "cottage", "lane"]:
		game.go_to(id, "")
		await _wait(4)
		game.dog.collision_layer = 0
		game.dog.set_physics_process(false)
		game.partner.set_physics_process(false)
		game.hero.set_physics_process(false)
		var tried := 0
		var names := {}
		for s in game.region.solids:
			var r: Rect2 = s["base"]
			var c := r.get_center() + Vector2(0, 3)
			names[s["name"]] = names.get(s["name"], 0) + 1
			for k in 8:
				var d := Vector2.from_angle(k * TAU / 8.0)
				var from := c + d * (r.size / 2.0 + Vector2(16, 12))
				if not free_at(from):
					continue                      # 起点已经是别的东西
				tried += 1
				if not game.hero.test_move(Transform2D(0.0, from), c - from):
					bad += 1
					print("✗ 穿过去了：", id, " ", s["name"], " ", s["sprite"].position, " 方向 ", k)
		print(id, "：", game.region.solids.size(), " 件实的，撞了 ", tried, " 次 ", names)
		_flood(id)
	print("有问题 ", bad)
	quit(1 if bad else 0)


func _flood(id: String) -> void:
	var L: Dictionary = game.region.layout
	var e: Array = L["entries"]["default"]
	var seen := {}
	var start := Vector2i(Vector2(e[0], e[1]) / 4.0)
	var line := [start]
	seen[start] = true
	while not line.is_empty():
		var c: Vector2i = line.pop_back()
		for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = c + o
			var p := Vector2(q) * 4.0
			if seen.has(q) or p.x < 0 or p.y < 0 or p.x > game.region.SIZE.x or p.y > game.region.SIZE.y or not free_at(p):
				continue
			seen[q] = true
			line.append(q)
	var goals := {}
	for k in L["entries"]:
		goals["入口 " + k] = [Vector2(L["entries"][k][0], L["entries"][k][1]), 6.0]
	for x in L.get("exits", []):
		var r: Array = x["rect"]
		goals["出口 " + str(x["to"])] = [Vector2(r[0] + r[2] / 2.0, r[1] + r[3] / 2.0), maxf(8.0, minf(r[2], r[3]) / 2.0)]
	for night in [false, true]:
		for s in game.region.idle_spots(night):
			goals["她去的地方 " + str(s["pos"])] = [s["pos"], 6.0]
	if L.has("seat"):
		var st: Array = L["seat"]["stand"]
		goals["坐下"] = [Vector2(st[0], st[1]), 28.0]
	for k in ["bed_spot", "desk_spot"]:
		if L.has(k):
			goals[k] = [Vector2(L[k][0], L[k][1]), 26.0]
	goals["狗窝"] = [Vector2(420, 174), 8.0] if id == "cottage" else goals.values()[0]
	for g in goals:
		var ok := false
		for q in seen:
			if (Vector2(q) * 4.0).distance_to(goals[g][0]) <= goals[g][1]:
				ok = true
				break
		if not ok:
			bad += 1
			print("✗ 走不到：", id, " ", g, " ", goals[g][0])
	print(id, " 走得到的格子 ", seen.size(), "，要去的地方 ", goals.size())
