extends SceneTree
## 让渔夫自己过一个月，打印他每天的账，看因果对不对：刮风不出船、鱼少待得久、隔几天往你家挂一条、钓多了他也少。
## 用法：godot --headless --path . --script res://tools/test/folk_check.gd -- --date=5-10 --snow=0 [--greedy] [--friend]
var game: Node


func _init() -> void:
	game = load("res://village/core/boot.gd").new()
	root.add_child.call_deferred(game)
	_run.call_deferred()


func _run() -> void:
	current_scene = game
	await process_frame
	await process_frame
	var f: Node = game.folk
	var n: Node = game.nature
	game.clock.paused = true
	var bad := 0
	for d in 30:
		game.clock.sleep_to(4.0)
		n.catch_up(24.0)
		if game.qa.has("greedy"):
			for i in 6:
				f.you_caught()
		f._watch_sky()
		game.clock.set_hour(4.5)
		f._watch_sky()
		var line := "第%3d天 风%.2f 雨%.2f 冰%.2f 湖里%.2f 网破%.2f 熟%.2f | " % [f.day, n.wind, n.drops, n.ice, f.stock, f.holes, f.warmth]
		var was := ""
		var h := 0.0
		while h < 24.0:
			var k: String = f.doing(h)
			if k != was:
				line += "%s@%.1f " % [k, h]
				was = k
			var b: Dictionary = f.boat(h)
			if (b["do"] != "") != (k in ["row", "fish"]):
				bad += 1
				line += "【船和人对不上 %.2f】" % h
			if h > 23.05 and f.lamp_on(h) and not f.late:
				bad += 1
				line += "【灯没灭】"
			h += 0.05
		line += "| 鱼%s 挂%s %s" % [f.catch_today, f.hanging(13.0), ("没去:" + f.why) if not f.out else ""]
		if f.gift:
			line += " 挂了一条%d号在你家" % f.gift
			f.take_gift()
		if f.late:
			line += " 灯没灭:" + f.troubled
		if game.qa.has("friend"):
			line += " 他说:" + f.say(13.0 if f.out else 10.0)
		print(line)
	var keep: Dictionary = JSON.parse_string(JSON.stringify(f.save()))
	f.restore(keep)
	print("存档来回一致：", JSON.parse_string(JSON.stringify(f.save())) == keep, "　对不上的地方：", bad)
	quit()
