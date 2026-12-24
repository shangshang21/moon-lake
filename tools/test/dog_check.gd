extends SceneTree
## 让人在每块地方乱走几分钟，看狗会不会丢、会不会挡路、会不会卡进东西里，都干了些什么。
## 用法：godot --headless --fixed-fps 60 --path . --script res://tools/test/dog_check.gd -- --hour=12 --date=4-20 --snow=0
var game: Node


func _init() -> void:
	game = load("res://village/core/boot.gd").new()
	root.add_child.call_deferred(game)
	_run.call_deferred()


func _run() -> void:
	current_scene = game
	seed(int(game.qa.get("seed", 1)))
	var bad := 0
	for id in ["moon_lake", "yard", "cottage", "yard", "lane", "moon_lake"]:
		game.travel(id, "yard" if id != "yard" else ("lake" if game.region_id == "moon_lake" else "cottage"))
		await create_timer(0.4).timeout
		var did := {}
		var away := 0.0
		var worst_away := 0.0
		var held := 0.0
		var worst_held := 0.0
		var inside := 0
		var rest := 0.0
		var her := {}
		var her_far := 0.0
		var her_worst := 0.0
		var her_gap := 0.0
		var her_n := 0
		var hero: CharacterBody2D = game.hero
		for i in 60 * 100:
			await physics_frame
			if game.region_id != id:                    # 不小心走出门了，拉回来
				game.region._leaving = true
				game.go_to(id, "")
			game.region._leaving = true
			rest -= 1.0 / 60.0
			if hero.auto_path.is_empty() and rest <= 0.0:
				if randf() < 0.4:
					rest = randf_range(2.0, 14.0)
				else:
					var p := hero.position + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 260.0)
					if randf() < 0.35 and game.dog.visible:
						p = game.dog.position + (game.dog.position - hero.position).normalized() * 50.0
					hero.auto_path.assign([p])
			var w: CharacterBody2D = game.partner
			if w.visible:
				var doing: String = "坐着" if w.seated else ("去" if not w.errand.is_empty() and w.errand["state"] == "go" else (w.errand["pose"] if not w.errand.is_empty() else ("找他" if not w.auto_path.is_empty() else ("陪走" if w.heading != Vector2.ZERO else "站"))))
				her[doing] = her.get(doing, 0.0) + 1.0 / 60.0
				her_gap += w.position.distance_to(hero.position)
				her_n += 1
				her_far = her_far + 1.0 / 60.0 if w.position.distance_to(hero.position) > 300.0 else 0.0
				her_worst = maxf(her_worst, her_far)
			var d: CharacterBody2D = game.dog
			var moving: bool = hero.heading != Vector2.ZERO and hero.get_real_velocity().length() < 15.0
			var by_dog := false
			for k in hero.get_slide_collision_count():
				by_dog = by_dog or hero.get_slide_collision(k).get_collider() == d
			held = held + 1.0 / 60.0 if moving and by_dog else 0.0
			worst_held = maxf(worst_held, held)
			if moving and not by_dog:
				hero.auto_path.clear()                    # 撞墙了，换个方向
			if d._waiting:
				continue
			did[d.state] = did.get(d.state, 0.0) + 1.0 / 60.0
			away = away + 1.0 / 60.0 if d.joined and not d.in_bed and d.position.distance_to(hero.position) > 200.0 else 0.0
			worst_away = maxf(worst_away, away)
			if not d.in_bed and i % 10 == 0 and d.collision_layer != 0:
				var q := PhysicsPointQueryParameters2D.new()
				q.position = d.position + Vector2(0, -4)
				q.collision_mask = 1
				q.exclude = [hero.get_rid()]
				var hit := d.get_world_2d().direct_space_state.intersect_point(q, 1)
				if not hit.is_empty():
					inside += 1
					if inside == 1:
						print("   卡住的地方 ", d.position, " ", d.state, " 他在 ", hero.position)
		for k in did:
			did[k] = snappedf(did[k], 0.1)
		print(id, " 挡路最久 ", snappedf(worst_held, 0.01), " 秒，离开最久 ", snappedf(worst_away, 0.1), " 秒，卡进东西里 ", inside, " 次，做了 ", did)
		for k in her:
			her[k] = snappedf(her[k], 0.1)
		print("   她：平均离他 ", int(her_gap / maxf(1.0, her_n)), " 像素，离太远最久 ", snappedf(her_worst, 0.1), " 秒，", her)
		bad += int(her_worst > 16.0)
		bad += int(worst_held > 1.6) + int(worst_away > 9.0) + int(inside > 0)
	print("有问题 ", bad)
	quit(1 if bad else 0)
