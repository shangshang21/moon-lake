extends SceneTree
## 站在屋前，快进两天，看渔夫走来走去有没有卡住、瞬移、穿墙
var game: Node
func _init() -> void:
	game = load("res://village/core/boot.gd").new(); root.add_child.call_deferred(game); _run.call_deferred()
func _run() -> void:
	current_scene = game
	await create_timer(0.5).timeout
	var r: Node = game.region
	for to in [Vector2(1176, 330), Vector2(1176, 250), Vector2(1200, 214), Vector2(1030, 184), Vector2(1240, 214)]:
		var way: Array = r.find_way(game.hero.position, to, [], false)
		game.hero.auto_path.assign(way)
		var t := 0.0
		while not game.hero.auto_path.is_empty() and t < 25.0:
			await physics_frame
			t += 1.0 / 60.0
		print("走到 ", to, "：实际 ", game.hero.position.round(), " 用了 %.1f 秒" % t)
	var man: Node = r.far_shore.man
	var was := ""
	var last: Vector2 = man.position
	var seen: bool = man.visible
	var jumps := 0
	var bad_hold := 0.0
	game.clock.minutes_per_second = 6.0
	for i in 60 * 60 * 5:
		await physics_frame
		var k: String = r.far_shore.now
		if k != was:
			print("%02d:%02d " % [int(game.clock.hour), int(fmod(game.clock.hour, 1.0) * 60)], k, " 人在 ", man.position.round() if man.visible else "屋里/船上")
			was = k
		if man.visible and seen and man.position.distance_to(last) > 6.0:
			jumps += 1
		if man.visible and k in ["mend", "look", "hang"] and man.position.distance_to(r.far_shore._spot(k)) > 12.0:
			bad_hold += 1.0 / 60.0
		last = man.position
		seen = man.visible
	print("瞬移 ", jumps, " 次；该到没到加起来 %.1f 秒" % bad_hold)
	quit()
