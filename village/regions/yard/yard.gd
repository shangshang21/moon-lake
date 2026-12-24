extends "res://village/regions/region.gd"
## 庭院：两个人的小屋、菜园、水井、晾衣绳。北边篱笆门出去是通往月见湖的小路。
## 夜里两扇窗和阁楼小窗透出暖光，门边的小灯亮着，烟囱冒烟。

const ART := "res://village/art/yard/"

var smoke: CPUParticles2D
var _smoke: CPUParticles2D


func _ready() -> void:
	art_dir = ART
	load_layout("res://village/regions/yard/layout.json")
	var ground := Sprite2D.new()
	ground.texture = load(ART + "ground.png")
	build_ground(ground)
	ground.centered = false
	ground.z_index = -990
	add_child(ground)
	_build_cottage()
	_build_fence()
	_build_props()
	_build_collision()


func _build_cottage() -> void:
	var at := Vector2(layout["cottage"][0], layout["cottage"][1])
	var house := place("cottage", at)
	var top_left := at + house.offset
	glass("cottage_glass", top_left, house.z_index + 1)
	# 窗前、门前、阁楼小窗的暖光
	for wx in [82, 212]:
		lamp(top_left + Vector2(wx, 196), 84.0, 0.95)
	lamp(top_left + Vector2(150, 214), 150.0, 0.85)
	lamp(top_left + Vector2(131, 100), 40.0, 0.35)
	# 烟囱的烟：一团团慢慢往上飘，越飘越大越淡
	smoke = CPUParticles2D.new()
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)
	for y in range(9):
		for x in range(9):
			var r := Vector2(x - 4, y - 4).length()
			if r < 4.3:
				img.set_pixel(x, y, Color("e6dfe4") if x + y < 8 and r < 3.4 else Color("bdb3c4"))
	smoke.texture = ImageTexture.create_from_image(img)
	var grow := Curve.new()
	grow.max_value = 2.0
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.7))
	smoke.scale_amount_curve = grow
	smoke.amount = 9
	smoke.lifetime = 4.0
	smoke.preprocess = 4.0
	smoke.position = top_left + Vector2(208, 6)
	smoke.direction = Vector2(0.25, -1)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 8.0
	smoke.initial_velocity_max = 12.0
	smoke.gravity = Vector2(3, 0)
	smoke.fixed_fps = 12
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.62))
	ramp.set_color(1, Color(1, 1, 1, 0))
	smoke.color_ramp = ramp
	smoke.z_index = 1500
	_smoke = smoke
	add_child(smoke)


func _build_fence() -> void:
	var f: Array = layout["fence"]
	var gate: Array = layout["gate"]
	var x0: int = f[0]
	var y0: int = f[1]
	var x1: int = f[2]
	var y1: int = f[3]
	# 一段篱笆 54 像素（两根柱子的间距），从门两边往外排，柱子正好叠在一起
	for run in [[x0, gate[0], y0], [gate[1], x1, y0], [x0, x1, y1]]:
		var n := int(round((run[1] - run[0]) / 54.0))
		var start: int = run[1] - n * 54 if run[0] == x0 and run[1] == gate[0] else run[0]
		for k in range(n):
			place("fence_h", Vector2(start + 27 + k * 54, run[2]))
		body(rect_pts(Rect2(run[0], run[2] - 6, run[1] - run[0], 6)))
	# 东西两边是一排矮树篱，把院子围起来
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for hx in layout.get("hedge_x", [x0, x1]):
		var y := y0 + 26
		while y <= y1 + 8:
			var kind: String = ["bush_wide", "bush_wide", "bush_wide", "hydrangea", "fern_1", "tree_small"][rng.randi_range(0, 5)]
			place(kind, Vector2(hx + (-26 if hx < 640 else 26) + rng.randi_range(-14, 14), y), rng.randf() < 0.5)
			y += rng.randi_range(24, 36)
		body(rect_pts(Rect2(hx - 20, y0, 40, y1 - y0 + 10)))


func _build_props() -> void:
	place("well", Vector2(layout["well"][0], layout["well"][1]))
	place("mailbox", Vector2(layout["mailbox"][0], layout["mailbox"][1]))
	place("woodpile", Vector2(layout["woodpile"][0], layout["woodpile"][1]))
	place("barrel", Vector2(layout["barrel"][0], layout["barrel"][1]))
	place("clothesline", Vector2(layout["clothesline"][0], layout["clothesline"][1]))
	for key in ["oak", "tree_small", "basket", "scarecrow", "sign", "pumpkins"]:
		var t := place(key, Vector2(layout[key][0], layout[key][1]))
		if key in ["oak", "tree_small"]:
			see_through.append(t)
	for key in ["pot", "hydrangea"]:
		for p in layout["pots" if key == "pot" else key]:
			place(key, Vector2(p[0], p[1]))
	for r in layout["rocks"]:
		place(String(r[2]), Vector2(r[0], r[1]))
	for f in layout["flora"]:
		var t := place(String(f[0]), Vector2(f[1], f[2]), bool(f[3]))
		if t and String(f[0]) in ["oak", "tree_small", "tree_blossom", "bush_wide"]:
			see_through.append(t)
	if winter:
		_build_winter()
	_build_fireflies()
	_build_farm()


## 雪天才有的几样：门口一棵亮着小灯的树，树下几个包裹，柴堆旁边一架雪橇。
func _build_winter() -> void:
	if game.nature.festive():              # 过节那两周才摆
		var at := Vector2(588, 372)
		var s := place("fir", at)
		glass("fir_glass", at + s.offset, int(at.y) + 1)
		lamp(at + Vector2(0, -40), 120.0, 0.62)
		body(ellipse_pts(at + Vector2(0, -5), Vector2(20, 6)))
		place("parcels", at + Vector2(-4, 14))
	place("sled", Vector2(232, 420))
	melter(SNOWMAN, SNOWMAN_LIMITS, Vector2(676, 372))
	body(ellipse_pts(Vector2(676, 368), Vector2(14, 5)))


func on_snow(p: Vector2) -> bool:
	var g: Array = layout["garden"]
	return snow_depth(p) > 0.35 and not Rect2(g[0], g[1], g[2] - g[0], g[3] - g[1]).has_point(p)


func _build_collision() -> void:
	var at := Vector2(layout["cottage"][0], layout["cottage"][1])
	body(rect_pts(Rect2(at.x - 126, at.y - 110, 252, 104)))
	var w: Array = layout["well"]
	body(ellipse_pts(Vector2(w[0], w[1] - 6), Vector2(26, 8)))
	var p: Array = layout["woodpile"]
	body(rect_pts(Rect2(p[0] - 26, p[1] - 10, 52, 10)))
	var b: Array = layout["barrel"]
	body(rect_pts(Rect2(b[0] - 11, b[1] - 8, 22, 8)))
	# 菜垄有碰撞，垄之间的走道能走：人站在走道里，对着上一垄或下一垄干活
	var g: Array = layout["garden"]
	var row_y: float = g[1] + 18
	while row_y < g[3]:
		body(rect_pts(Rect2(g[0], row_y - 14, g[2] - g[0], 17)))
		row_y += 30
	var m: Array = layout["mailbox"]
	body(rect_pts(Rect2(m[0] - 3, m[1] - 4, 6, 4)))
	for t in [layout["oak"], layout["tree_small"]]:
		body(ellipse_pts(Vector2(t[0] - 10, t[1] - 4), Vector2(18, 6)))
	world_edges()


## 在家门口时，镜头把整栋房子框进来（屋顶、烟囱、烟）；走远了就正常跟着人。
func camera_target() -> Vector2:
	var hp: Vector2 = game.hero.position
	var follow := hp + Vector2(0, -28)
	var house := Vector2(layout["cottage"][0], 250)
	var w := clampf((hp.y - 430.0) / 120.0, 0.0, 1.0)
	var wx := clampf((absf(hp.x - house.x) - 160.0) / 160.0, 0.0, 1.0)
	var k := maxf(w, wx)
	var c := house.lerp(follow, k)
	# 窄屏也不能让人走出画面：镜头再怎么照顾房子，人离边上至少留 56 像素
	var room: Vector2 = (game.view / 2.0 - Vector2(56, 96)).max(Vector2(8, 8))
	return Vector2(clampf(c.x, hp.x - room.x, hp.x + room.x), clampf(c.y, follow.y - room.y, follow.y + room.y))


# --- 菜园 -----------------------------------------------------------------------

const FARM_ART := "res://village/art/farm/"
var farm_layer: Node2D
var cursor: Sprite2D
var crop_tex: Texture2D
var wet_tex: Texture2D


func _build_farm() -> void:
	game.farm.setup(layout)
	crop_tex = load(FARM_ART + "crops.png")
	wet_tex = load(FARM_ART + "wet.png")
	farm_layer = Node2D.new()
	farm_layer.name = "Farm"
	add_child(farm_layer)
	cursor = Sprite2D.new()
	cursor.texture = load(FARM_ART + "cursor.png")
	cursor.z_index = -900
	cursor.material = unshaded()
	cursor.visible = false
	add_child(cursor)
	game.farm.changed.connect(_draw_plots)
	_draw_plots()


func _draw_plots() -> void:
	for c in farm_layer.get_children():
		c.queue_free()
	for cell in game.farm.plots:
		var p: Dictionary = game.farm.plots[cell]
		var at: Vector2 = game.farm.cell_pos(cell)
		if p["wet"]:
			var w := Sprite2D.new()
			w.texture = wet_tex
			w.centered = false
			w.position = at + Vector2(-13, -10)
			w.z_index = -980
			farm_layer.add_child(w)
		var s := Sprite2D.new()
		var a := AtlasTexture.new()
		a.atlas = crop_tex
		a.region = Rect2(int(p["stage"]) * 28, int(p["crop"]) * 26, 28, 26)
		s.texture = a
		s.centered = false
		s.offset = Vector2(-14, -23)
		s.position = at + Vector2(0, 2)
		s.z_index = int(at.y) + 2
		s.flip_h = (cell.x * 7 + cell.y * 3) % 2 == 0
		farm_layer.add_child(s)


func _target_cell() -> Vector2i:
	var hp: Vector2 = game.hero.position
	var g: Array = layout["garden"]
	if hp.x < g[0] - 24 or hp.x > g[2] + 24 or hp.y < g[1] - 16 or hp.y > g[3] + 34:
		return Vector2i(-1, -1)
	var dir: Vector2 = [Vector2(0, 16), Vector2(0, -18), Vector2(18, -4), Vector2(-18, -4)][game.hero.facing]
	var cell: Vector2i = game.farm.cell_at(hp + dir)
	return cell if game.farm.valid(cell) else Vector2i(-1, -1)


func _use_farm() -> bool:
	var cell := _target_cell()
	if cell.x < 0:
		return false
	var at: Vector2 = game.farm.cell_pos(cell)
	var crop: int = game.farm.harvest(cell)
	if crop >= 0:
		game.hero.work("bend", 0.4)
		game.sfx("harvest_pop")                 # 拔菜“啵”的一声
		_fly_to_basket(crop, at)
		return true
	var tool: int = game.hotbar.selected
	if tool == 0:
		if game.farm.water(cell):
			game.hero.work("water", 0.7)
			game.sfx("water_pour")              # 水壶倒水
			_watering_can(at)
	elif game.farm.plant(cell, tool - 1):
		game.hero.work("bend", 0.4)
		game.sfx("seed_drop")                   # 种子落进土里
		_burst(at + Vector2(0, -2), Color("7f593d"), Vector2(0, -30), 8)
	else:
		game.hero.use_pose()
	return true


## 浇水：人提着水壶（画在人物动作里），一道水流落到目标格，溅起水珠。
func _watering_can(at: Vector2) -> void:
	var hp: Vector2 = game.hero.position
	var spout: Vector2 = [Vector2(12, -26), Vector2(26, -38), Vector2(30, -20), Vector2(-30, -20)][game.hero.facing]
	var stream := CPUParticles2D.new()
	var img := Image.create(1, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color("a9dcea"))
	stream.texture = ImageTexture.create_from_image(img)
	stream.amount = 22
	stream.lifetime = 0.35
	stream.position = hp + spout
	stream.direction = (at + Vector2(0, -4) - stream.position).normalized()
	stream.spread = 7.0
	stream.initial_velocity_min = 40.0
	stream.initial_velocity_max = 56.0
	stream.gravity = Vector2(0, 170)
	stream.z_index = 1500
	stream.fixed_fps = 12
	add_child(stream)
	var t := create_tween()
	t.tween_interval(0.5)
	t.tween_callback(func():
		stream.emitting = false
		_burst(at + Vector2(0, -6), Color("cfeef2"), Vector2(0, 40), 10))
	t.tween_interval(0.6)
	t.tween_callback(stream.queue_free)


## 一小撮粒子：浇水是往下落的水珠，播种是蹦起来的土粒。
func _burst(at: Vector2, color: Color, gravity: Vector2, n: int) -> void:
	var p := CPUParticles2D.new()
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(color)
	p.texture = ImageTexture.create_from_image(img)
	p.one_shot = true
	p.amount = n
	p.lifetime = 0.5
	p.explosiveness = 0.9
	p.spread = 70.0
	p.direction = Vector2(0, -1)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 30.0
	p.gravity = gravity
	p.position = at
	p.z_index = 1500
	p.fixed_fps = 12
	p.emitting = true
	add_child(p)
	get_tree().create_timer(1.0).timeout.connect(p.queue_free)


## 收获：菜从地里蹦起来，再飞进屏幕下方的篮子，篮子那一格弹一下。
func _fly_to_basket(crop: int, at: Vector2) -> void:
	var s := Sprite2D.new()
	var a := AtlasTexture.new()
	a.atlas = load(FARM_ART + "icons.png")
	a.region = Rect2((4 + crop) * 16, 0, 16, 16)
	s.texture = a
	s.position = at + Vector2(0, -10)
	s.z_index = 2100
	add_child(s)
	var screen_target: Vector2 = game.hotbar.basket_slot_pos(crop)
	var world_target: Vector2 = camera.position - (game.view / 2.0).floor() + screen_target
	var t := create_tween()
	t.tween_property(s, "position", at + Vector2(0, -30), 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_interval(0.12)
	t.tween_property(s, "position", world_target, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func():
		game.hotbar.bump(crop)
		s.queue_free())
	_burst(at + Vector2(0, -4), Color("624232"), Vector2(0, 60), 6)


## 录演示用：沿最下面一排走，挨个收菜、补种、浇水。
func farm_demo() -> void:
	await get_tree().create_timer(0.6).timeout
	for x in [736, 784, 832, 880, 928, 976]:
		game.hero.auto_path.assign([Vector2(x, 510)])
		while not game.hero.auto_path.is_empty():
			await get_tree().process_frame
		game.hero.facing = game.hero.Facing.UP
		var cell: Vector2i = game.farm.cell_at(Vector2(x, 492))
		var p = game.farm.plots.get(cell)
		if p == null:
			game.hotbar.select(1 + (x / 48) % 3)
			await get_tree().create_timer(0.25).timeout
			_use_farm()
			await get_tree().create_timer(0.45).timeout
			game.hotbar.select(0)
			await get_tree().create_timer(0.25).timeout
			_use_farm()
		elif p["stage"] >= 3:
			_use_farm()
		else:
			game.hotbar.select(0)
			await get_tree().create_timer(0.25).timeout
			_use_farm()
		await get_tree().create_timer(0.7).timeout


func set_time(_hour: float, night: float) -> void:
	set_lamps(night)
	var warm: bool = game.nature.month in [5, 6, 7, 8, 9] and game.nature.drops < 0.1
	if _smoke:                                       # 炊烟跟着风歪
		_smoke.gravity = Vector2(1.0 + game.nature.wind * 22.0, 0)
	fireflies.emitting = night > 0.6 and warm
	fireflies.visible = night > 0.3 and warm


func _process(delta: float) -> void:
	if not is_instance_valid(game) or game.hero == null or camera == null:
		return
	update_camera(delta)
	check_exits()
	var door := Vector2(layout["door"][0], layout["door"][1])
	var near: bool = game.hero.position.distance_to(door + Vector2(0, 30)) < 32.0
	show_prompt(door + Vector2(0, -96), near)
	var cell := _target_cell()
	cursor.visible = cell.x >= 0 and not game.hero.seated
	if cursor.visible:
		cursor.position = (game.farm.cell_pos(cell) + Vector2(0, -6)).round()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]:
		if _use_farm():
			get_viewport().set_input_as_handled()
			return
		var door := Vector2(layout["door"][0], layout["door"][1])
		if game.hero.position.distance_to(door + Vector2(0, 30)) < 32.0 and not _leaving:
			_leaving = true
			game.travel("cottage", "yard")
			get_viewport().set_input_as_handled()


func ambience(night: float) -> Dictionary:
	if winter:
		return weather_sound({"amb_snow": 0.9})
	return weather_sound({"amb_night": night * 0.7, "amb_yard_day": 1.0 - night})


## 她自己找事做的地方：站哪儿、朝哪边、什么动作、头上冒什么泡泡、待多久（秒）。
func idle_spots(night: bool) -> Array:
	var S := func(x, y, face, pose, emote, dur): return {"pos": Vector2(x, y), "face": face, "pose": pose, "emote": emote, "dur": dur}
	var out := [
		S.call(238, 386, 1, "bend", "flower", 2.6),                         # 闻门口的花
		S.call(422, 386, 1, "bend", "flower", 2.6),
		S.call(372, 392, 1, "reach", "note", 2.8),                          # 摆弄花盆，哼着歌
		S.call(574, 230, 1, "reach", "", 2.2),                              # 看看信箱
		S.call(250, 544, 1, "reach", "note", 3.2) if not night and game.nature.drops + game.nature.flakes < 0.05 else null,    # 白天晾衣服
		S.call(560, 578, 1, "bend", "flower", 2.6),
		S.call(650, 330, 1, "look", "", 2.4),                               # 往井里看一眼
		S.call(1060, 300, 1, "look", "sparkle" if night else "note", 3.0),   # 在大树底下站一会儿

	]
	return out.filter(func(s): return s != null)
