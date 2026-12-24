extends SceneTree
## 不开画面，把村子的天气跑上几十天，看看账对不对。
## 用法：godot --headless --path . --script res://tools/test/nature_check.gd
class Clock extends Node:
	var hour := 12.0
	var paused := true
class Game extends Node:
	var qa := {}
	var snowy := true
	var clock := Clock.new()


func _init() -> void:
	for when in [[12, 24, true], [1, 15, false], [2, 25, false], [4, 15, false]]:
		var worst := 0.0
		var white := 0
		var total := 0
		var both := 0
		var slowest := 0.0
		for seed_ in 12:
			var g := Game.new()
			g.snowy = when[2]
			var n: Node = load("res://village/core/nature.gd").new()
			n.setup(g)
			n.month = when[0]
			n.day = when[1]
			n._rng.seed = seed_
			var bare_since := 0.0
			for i in 40 * 24 * 10:                        # 四十天，每步 6 分钟
				g.clock.hour = fposmod(i * 0.1, 24.0)
				n.hour = g.clock.hour
				n.step(0.1)
				total += 1
				white += int(n.snow_average() > 0.35)
				worst = maxf(worst, n.depth(1.0, 0.0))
				both += int(n.flakes > 0.05 and n.drops > 0.05)
				if n.flakes > 0.8 and n.snow_average() < 0.35:      # 下得正紧，地却还没白
					bare_since += 0.1
					slowest = maxf(slowest, bare_since)
				else:
					bare_since = 0.0
		print("%d 月 %d 日前后四十天：" % [when[0], when[1]], "地上有雪 %d%%，最厚处 %.0f 厘米，雨雪同下 %.1f%%，下起雪后最慢 %.1f 小时变白" % [100.0 * white / total, worst, 100.0 * both / total, slowest])
	for start in [2.0, 12.5, 20.5]:
		var left := []
		for seed_ in 60:
			var g := Game.new()
			g.clock.hour = start
			var n: Node = load("res://village/core/nature.gd").new()
			n.setup(g)
			n.month = 1
			n.day = 15
			n._rng.seed = seed_
			n.catch_up(96.0)
			left.append(n.snow_average())
		left.sort()
		print("%.1f 点离开四天再回来：雪厚中间值 %.1f 厘米，没雪的 %d%%" % [start, left[30], 100.0 * left.filter(func(v): return v < 0.35).size() / 60.0])
	quit()
