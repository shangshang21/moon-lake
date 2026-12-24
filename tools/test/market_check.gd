extends SceneTree
## 让村口的馆子自己开四十天，看账对不对：有鱼才写鱼、收的菜会被吃掉、菜卖多了会跌价、欠账能抵、存档来回一致。
## 用法：godot --headless --path . --script res://tools/test/market_check.gd -- --date=5-10 --snow=0 [--sell]
var game: Node


func _init() -> void:
	game = load("res://village/core/boot.gd").new()
	root.add_child.call_deferred(game)
	_run.call_deferred()


func _run() -> void:
	current_scene = game
	await process_frame
	await process_frame
	var m: Node = game.market
	var f: Node = game.folk
	var n: Node = game.nature
	game.clock.paused = true
	var bad := 0
	for d in 40:
		game.clock.sleep_to(4.0)
		n.catch_up(24.0)
		for h in [4.5, 6.0, 9.1, 12.0, 13.5, 16.0, 19.5, 20.5]:
			game.clock.set_hour(h)
			f._watch_sky()
			m.tick()
		var line := "第%3d天 出船%s 打%d卖%d %s| 黑板 %s%s | 厨房 鱼%d 菜%s | 攒%.0f 添%d样 " % [m.day, "√" if f.out else "×" + f.why, f.catch_today.size(), f.sold, "坛子 " if f.jar else "", " ".join(m.menu.map(func(k): return m.DISHES[k][0])), " 鱼看天" if m.no_fish else "", m.larder["fish"], m.larder["veg"], m.saved, m.better()]
		if game.qa.has("sell") and d % 2 == 0:
			game.farm.basket = [2, 3, 1]
			var got: Array = m.sell()
			line += "| 卖菜 %s 兜里%d" % [got, m.purse]
		if game.qa.has("sell"):
			var dish: String = m.choose()
			m.order(dish)
			line += " 吃了%s 剩%d 欠%d" % [m.DISHES[dish][0], m.purse, m.owed]
		if m.larder["fish"] < 0 or (m.larder["veg"] as Array).min() < 0 or m.purse < 0 or m.owed > 0 and m.purse > 0:
			bad += 1
			line += "【账不对】"
		line += " 她说:" + m.say(13.0, d)
		print(line)
	var keep = JSON.parse_string(JSON.stringify(m.save()))
	m.restore(keep)
	print("存档来回一致：", JSON.parse_string(JSON.stringify(m.save())) == keep, "　不对的地方：", bad)
	quit()
