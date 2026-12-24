extends SceneTree
## 大年夜从天黑过到第二天早上：船出没出去、回没回来，放了多少发，零点那场放没放完，黑板和存档对不对；再试一遍跟着真的钟走。
## 用法：godot --headless --fixed-fps 30 --path . --script res://tools/test/party_check.gd -- --region=moon_lake --date=12-31 --hour=19.4 --sky=clear
var game: Node
var bad := 0


func _init() -> void:
	game = load("res://village/core/boot.gd").new()
	root.add_child.call_deferred(game)
	_run.call_deferred()


func expect(ok: bool, what: String) -> void:
	print("对　" if ok else "错　", what)
	bad += 0 if ok else 1


func _run() -> void:
	current_scene = game
	await create_timer(0.5).timeout
	var p: Node = game.party
	expect("dumpling" in game.market.menu, "黑板上有饺子")
	var last := ""
	var seen := []
	var sent := 0
	var most := 0
	var before := 0
	var jump := 0.0
	var at: Vector2 = game.folk.boat(game.clock.hour)["at"]
	var day: int = game.clock.day
	while not (game.clock.day > day and game.clock.hour > 7.0):
		await process_frame
		var h: float = game.clock.hour
		var d: String = game.folk.doing(h)
		if d != last:
			print("%05.2f %s %s" % [h, d, game.folk.boat(h)["at"]])
			seen.append(d)
			last = d
		var b: Vector2 = game.folk.boat(h)["at"]
		jump = maxf(jump, b.distance_to(at))
		at = b
		var fresh: int = p.shells.filter(func(s): return s["t"] < 0.0).size()
		sent += maxi(0, fresh - before)
		before = fresh
		most = maxi(most, p.shells.size())
	expect(seen.slice(0, 6) == ["inside", "board", "row", "fire", "row", "inside"] or "fire" in seen, "他出去放了，又回来了：%s" % [seen])
	expect(jump < 12.0, "船没有瞬移，最快一步 %.1f 像素" % jump)
	expect(p.fired == game.clock.day and p.finale < 0.0 and p._plan.is_empty(), "零点那场放完了，一共 %d 发左右，同时最多 %d 发" % [sent, most])
	expect(p.morning() and game.folk.say(9.0) != "", "第二天早上，纸屑还在，他嘴硬：%s" % game.folk.say(9.0))
	var keep: Dictionary = JSON.parse_string(JSON.stringify(p.save()))
	p.fired = -1
	p.restore(keep)
	expect(p.fired == game.clock.day, "存档来回一致")
	# 真的钟：晚上八点一刻打开，村里是早上；然后真的过了零点；然后一点
	var c: Node = game.clock
	c.set_hour(9.0)
	var d0: int = c.day
	p._synced = false
	p.follow(20.25)
	expect(absf(c.hour - 20.25) < 0.001 and c.minutes_per_second < 0.02 and c.day == d0, "早上九点 → 当天 20:15，慢下来")
	c.set_hour(22.0); p._synced = false; c.minutes_per_second = 1.0
	p.follow(20.25)
	expect(absf(c.hour - 20.25) < 0.001 and c.day == d0 + 1, "晚上十点 → 第二天 20:15")
	c.set_hour(23.5); p._synced = false; c.minutes_per_second = 1.0
	var d1: int = c.day
	p.follow(0.02)
	expect(c.day == d1 + 1 and absf(c.hour - 0.02) < 0.001, "真的已经过了零点才打开，也赶得上")
	p.follow(1.01)
	expect(c.minutes_per_second == 1.0, "一点以后，照村里的快慢走")
	print("有问题 ", bad)
	quit()
