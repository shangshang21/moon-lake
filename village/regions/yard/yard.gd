extends "res://village/regions/region.gd"
## 庭院：两个人的小屋、菜园、水井、晾衣绳。北边篱笆门出去是通往月见湖的小路。
## 夜里两扇窗和阁楼小窗透出暖光，门边的小灯亮着，烟囱冒烟。

const ART := "res://village/art/yard/"

var smoke: CPUParticles2D


func _ready() -> void:
	art_dir = ART
	load_layout("res://village/regions/yard/layout.json")
	var ground := Sprite2D.new()
	ground.texture = load(ART + "ground.png")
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
	var glass_tex := tex("cottage_glass")
	var glass := Sprite2D.new()
	glass.texture = glass_tex
	glass.centered = false
	glass.offset = house.offset
	glass.position = at
	glass.z_index = house.z_index + 1
	glass.material = unshaded()
	add_child(glass)
	lamp_glass.append(glass)
	# 窗前和门前地上的暖光
	var top_left := at + house.offset
	for wx in [59, 209]:
		lamp(top_left + Vector2(wx, 262 + 24), "", Vector2.ZERO, 0, Vector2i(110, 64))
	lamp(top_left + Vector2(164, 262 + 30), "", Vector2.ZERO, 0, Vector2i(150, 90))
	# 烟囱的烟：一颗颗慢慢往上飘的浅灰小方块
	smoke = CPUParticles2D.new()
	var img := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color("9b968f"))
	smoke.texture = ImageTexture.create_from_image(img)
	smoke.amount = 18
	smoke.lifetime = 4.0
	smoke.preprocess = 4.0
	smoke.position = top_left + Vector2(209, -2)
	smoke.direction = Vector2(0.25, -1)
	smoke.spread = 12.0
	smoke.initial_velocity_min = 8.0
	smoke.initial_velocity_max = 12.0
	smoke.gravity = Vector2(3, 0)
	smoke.fixed_fps = 12
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.9))
	ramp.set_color(1, Color(1, 1, 1, 0))
	smoke.color_ramp = ramp
	smoke.z_index = 1500
	add_child(smoke)


func _build_fence() -> void:
	var f: Array = layout["fence"]
	var gate: Array = layout["gate"]
	var x0: int = f[0]
	var y0: int = f[1]
	var x1: int = f[2]
	var y1: int = f[3]
	for y in [y0, y1]:
		var x := x0
		while x < x1:
			if not (y == y0 and x + 32 > gate[0] and x < gate[1]):
				place("fence_h", Vector2(x + 16, y))
				body(rect_pts(Rect2(x, y - 6, 32, 6)))
			x += 32
		place("fence_post", Vector2(x1 + 3, y))
	# 东西两边是一排矮树篱，把院子围起来
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for hx in layout.get("hedge_x", [x0, x1]):
		var y := y0 + 26
		while y <= y1 + 8:
			place("bush", Vector2(hx + rng.randi_range(-3, 3), y), rng.randf() < 0.5)
			y += 34
		body(rect_pts(Rect2(hx - 20, y0, 40, y1 - y0 + 10)))
	# 篱笆门两边的门柱
	place("fence_post", Vector2(gate[0] - 2, y0))
	place("fence_post", Vector2(gate[1] + 2, y0))


func _build_props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	place("well", Vector2(layout["well"][0], layout["well"][1]))
	place("mailbox", Vector2(layout["mailbox"][0], layout["mailbox"][1]))
	place("woodpile", Vector2(layout["woodpile"][0], layout["woodpile"][1]))
	place("barrel", Vector2(layout["barrel"][0], layout["barrel"][1]))
	place("clothesline", Vector2(layout["clothesline"][0], layout["clothesline"][1]))
	place("oak", Vector2(layout["oak"][0], layout["oak"][1]))
	place("tree_small", Vector2(layout["tree_small"][0], layout["tree_small"][1]))
	for p in layout.get("pots", []):
		place("pot", Vector2(p[0], p[1]))
	for f in layout.get("flowerbush", []):
		place("flowerbush", Vector2(f[0], f[1]), rng.randf() < 0.5)
	if layout.has("basket"):
		place("basket", Vector2(layout["basket"][0], layout["basket"][1]))
	for b in layout["bushes"]:
		place("bush", Vector2(b[0], b[1]), rng.randf() < 0.5)
	for r in layout["rocks"]:
		place("rock_" + String(r[2]), Vector2(r[0], r[1]))
	_build_farm()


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
	return house.lerp(follow, k)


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
			w.position = at + Vector2(-11, -8)
			w.z_index = -980
			farm_layer.add_child(w)
		var s := Sprite2D.new()
		var a := AtlasTexture.new()
		a.atlas = crop_tex
		a.region = Rect2(int(p["stage"]) * 20, int(p["crop"]) * 24, 20, 24)
		s.texture = a
		s.centered = false
		s.offset = Vector2(-10, -22)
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
			game.hero.work("reach", 0.7)
			game.sfx("water_pour")              # 水壶倒水
			_watering_can(at)
	elif game.farm.plant(cell, tool - 1):
		game.hero.work("bend", 0.4)
		game.sfx("seed_drop")                   # 种子落进土里
		_burst(at + Vector2(0, -2), Color("7f593d"), Vector2(0, -30), 8)
	else:
		game.hero.use_pose()
	return true


## 浇水：人手里出现水壶，壶嘴朝目标格倾斜，一道水流落下去，溅起水珠。
func _watering_can(at: Vector2) -> void:
	var can := Sprite2D.new()
	var a := AtlasTexture.new()
	a.atlas = load(FARM_ART + "icons.png")
	a.region = Rect2(0, 0, 16, 16)
	can.texture = a
	var hp: Vector2 = game.hero.position
	var side := 1.0 if at.x >= hp.x else -1.0
	can.flip_h = side < 0
	can.position = (hp + Vector2(side * 10, -26 if at.y < hp.y else -18)).round()
	can.z_index = int(hp.y) + 1 if at.y > hp.y else int(hp.y) - 1
	add_child(can)
	var stream := CPUParticles2D.new()
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color("9dbdc4"))
	stream.texture = ImageTexture.create_from_image(img)
	stream.amount = 18
	stream.lifetime = 0.35
	stream.position = can.position + Vector2(side * 8, -2)
	stream.direction = (at + Vector2(0, -4) - stream.position).normalized()
	stream.spread = 6.0
	stream.initial_velocity_min = 50.0
	stream.initial_velocity_max = 60.0
	stream.gravity = Vector2(0, 160)
	stream.z_index = 1500
	stream.fixed_fps = 12
	add_child(stream)
	var t := create_tween()
	t.tween_property(can, "rotation", side * 0.5, 0.12)
	t.tween_interval(0.45)
	t.tween_callback(func():
		stream.emitting = false
		_burst(at + Vector2(0, -6), Color("d7e6dc"), Vector2(0, 40), 10))
	t.tween_property(can, "rotation", 0.0, 0.1)
	t.tween_callback(func():
		can.queue_free()
		get_tree().create_timer(0.6).timeout.connect(stream.queue_free))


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
	var world_target := camera.position - Vector2(320, 180) + screen_target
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
	return {"amb_night": night * 0.7, "amb_yard_day": 1.0 - night}


## 她自己找事做的地方：站哪儿、朝哪边、什么动作、头上冒什么泡泡、待多久（秒）。
func idle_spots(night: bool) -> Array:
	var S := func(x, y, face, pose, emote, dur): return {"pos": Vector2(x, y), "face": face, "pose": pose, "emote": emote, "dur": dur}
	var out := [
		S.call(238, 386, 1, "bend", "flower", 2.6),                         # 闻门口的花
		S.call(422, 386, 1, "bend", "flower", 2.6),
		S.call(372, 392, 1, "reach", "note", 2.8),                          # 摆弄花盆，哼着歌
		S.call(574, 230, 1, "reach", "", 2.2),                              # 看看信箱
		S.call(250, 544, 1, "reach", "note", 3.2) if not night else null,    # 白天晾衣服
		S.call(560, 578, 1, "bend", "flower", 2.6),
		S.call(650, 330, 1, "look", "", 2.4),                               # 往井里看一眼
		S.call(1060, 300, 1, "look", "sparkle" if night else "note", 3.0),   # 在大树底下站一会儿

	]
	return out.filter(func(s): return s != null)
