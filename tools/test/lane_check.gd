extends SceneTree
## 在村口待一个中午：看渔夫来卖鱼、坐下、走人；两个人坐下吃一顿；把篮子里的菜卖掉；猫有没有卡住。
## 用法：godot --headless --fixed-fps 60 --path . --script res://tools/test/lane_check.gd -- --region=lane --hour=11.4 --date=4-22 --snow=0 --sky=clear
var game: Node


func _init() -> void:
	game = load("res://village/core/boot.gd").new()
	root.add_child.call_deferred(game)
	_run.call_deferred()


func _press() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.pressed = true
	game.region._unhandled_input(ev)


func _go(to: Vector2) -> void:
	var hero: CharacterBody2D = game.hero
	hero.auto_path.assign(game.region.find_way(hero.position, to, [], false))
	var t := 0.0
	while not hero.auto_path.is_empty() and t < 20.0:
		await physics_frame
		t += 1.0 / 60.0
	print("    走到 ", to, " 实际 ", hero.position.round(), " %.1f 秒" % t)


func _run() -> void:
	current_scene = game
	await create_timer(0.6).timeout
	var r: Node = game.region
	var bad := 0
	print("今天出船 ", game.folk.out, " 打 ", game.folk.catch_today, " 卖 ", game.folk.sold, " 几点来 %.2f 走 %.2f" % [game.folk.lunch(), game.folk.leaves()])
	await _go(Vector2(764, 432))
	game.farm.basket = [4, 2, 1]
	var before: int = game.market.purse
	if not r.near_crate():
		bad += 1
		print("✗ 够不着菜筐")
	_press()
	print("卖菜：兜里 ", before, " → ", game.market.purse, "，篮子剩 ", game.farm.basket, "，她说 ", r.cook._text.text)
	await _go(Vector2(700, 408))
	_press()
	print("窗口：", r.cook._text.text)
	await _go(r.STAND)
	if not r.near_table():
		bad += 1
		print("✗ 够不着桌子")
	_press()
	var was := ""
	var dwas := ""
	var last: Vector2 = r.diner.position
	var seen: bool = r.diner.visible
	var clast: Vector2 = r.cook.position
	var cseen := false
	var jumps := 0
	var ate := false
	var cat_was := ""
	for i in 60 * 170:
		await physics_frame
		if r.meal != was:
			was = r.meal
			print("%02d:%02d 上菜 [%s] %s 她坐着 %s 老板娘 %s %s" % [int(game.clock.hour), int(fmod(game.clock.hour, 1.0) * 60), was, r.dish, game.partner.seated, r.cook.position.round() if r.cook.visible else "窗口里", r.cook._text.text])
			ate = ate or was == "done"
			if was == "done":
				_press.call_deferred()
		if r._dstage != dwas:
			dwas = r._dstage
			print("%02d:%02d 渔夫 [%s] %s  桶里 %d 黑板 %s" % [int(game.clock.hour), int(fmod(game.clock.hour, 1.0) * 60), dwas, r.diner.position.round(), game.market.larder["fish"], game.market.menu])
		if r.cat.at + r.cat.pose != cat_was:
			cat_was = r.cat.at + r.cat.pose
			print("      猫 ", r.cat.at, " ", r.cat.pose, " ", r.cat.position.round())
		if r.diner.visible and seen and r.diner.position.distance_to(last) > 40.0 or r.cook.visible and cseen and r.cook.position.distance_to(clast) > 6.0:
			jumps += 1
			print("✗ 瞬移 ", r.diner.position, last, r.cook.position, clast)
		last = r.diner.position
		seen = r.diner.visible
		clast = r.cook.position
		cseen = r.cook.visible
	if not ate:
		bad += 1
		print("✗ 没吃上")
	print("瞬移 ", jumps, "，别的问题 ", bad, "，兜里 ", game.market.purse, "，日记 ", game.journal.diary.replace("\n", " / "))
	quit(1 if bad + jumps else 0)
