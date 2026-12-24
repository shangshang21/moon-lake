extends "res://village/regions/region.gd"
## 村口：北边一条石头路通小院，大路往东绕到湖对岸，往西出村（路在修）。
## 路边一间小馆子。菜单、价钱、来没来鱼，全从 core/market.gd 问；这里只管让人看见。

const ART := "res://village/art/lane/"
const CHIMNEY := preload("res://village/regions/chimney.gd")
const HEARTH := preload("res://village/core/hearth.gd")
const FISHER := preload("res://village/actors/fisher.gd")
const COOK := preload("res://village/actors/cook.gd")
const CAT := preload("res://village/actors/cat.gd")
const FONTS := preload("res://village/ui/fonts.gd")

const SHOP := Vector2(660, 384)
const WALL_Y := 384.0
const CANOPY := Vector2(900, 428)
const TABLE := Vector2(900, 430)               # 棚子底下那张桌
const SEATS := [Vector2(887, 408), Vector2(914, 408)]
const STAND := Vector2(900, 452)
const FAR_TABLE := Vector2(1010, 470)          # 老陈爱坐的那张，在棚子外头
const FAR_SEAT := Vector2(1010, 446)
const BOARD := Vector2(522, 420)
const CRATE := Vector2(752, 412)
const TUB := Vector2(804, 416)
const JAR := Vector2(788, 390)
const HIDE := Vector2(1040, 392)               # 猫叼了鱼往哪儿跑
const EAST := Vector2(1262, 498)

var info: Dictionary
var corner: Vector2                            # 屋子图的左上角
var hatch: Rect2                               # 窗口在地图上的位置
var smoke: ColorRect
var inner: Sprite2D                            # 窗口里的灯光
var shut: Sprite2D                             # 打烊以后上的板
var cook: CharacterBody2D
var half: Sprite2D                             # 窗口里的半身
var diner: CharacterBody2D
var cat: Node2D
var steam: Array[CPUParticles2D] = []
var bowls: Array[Sprite2D] = []
var his_bowl: Sprite2D
var crate: Sprite2D
var tub: Sprite2D
var chalk: Node2D
var slate: PanelContainer                      # 走近黑板，看得清上面写什么
var slate_text: VBoxContainer
var _slate_for := -1
var room_lamp := {}
var signs: Array[Dictionary] = []              # 灯笼：{glass, lamp, need}
var dots: Node2D
var pots: Array[Sprite2D] = []
var _t := 0.0

# 上菜：""没人 / "call" 刚坐下 / "bring" 端来 / "eat" 在吃 / "done" 吃完了
var meal := ""
var dish := ""
var _meal_t := 0.0
var _asked := 0
var _asked_day := -1
var _took_seat := false


func _ready() -> void:
	art_dir = ART
	load_layout("res://village/regions/lane/layout.json")
	info = layout["shop_info"]
	var ground := Sprite2D.new()
	ground.texture = load(ART + "ground.png")
	build_ground(ground)
	ground.centered = false
	ground.z_index = -990
	add_child(ground)
	_build_shop()
	_build_yard()
	_build_props()
	_build_fireflies()
	fireflies.position = Vector2(640, 620)
	fireflies.emission_rect_extents = Vector2(560, 70)
	fireflies.amount = 26
	_build_people()
	world_edges()
	body(rect_pts(Rect2(0, 440, 34, 130)))


# --- 屋子 ------------------------------------------------------------------------

func _build_shop() -> void:
	var house := place("shop", SHOP)
	corner = SHOP + house.offset
	var half_: float = house.texture.get_width() / 2.0 - 10.0
	body(rect_pts(Rect2(SHOP.x - half_, SHOP.y - 100, half_ * 2.0, 96)))
	var r: Array = info["hatch"]
	hatch = Rect2(corner + Vector2(r[0], r[1]), Vector2(r[2] - r[0], r[3] - r[1]))
	inner = _layer("shop_glass", corner, house.z_index + 1)
	inner.material = unshaded()
	shut = _layer("shop_shut", corner, house.z_index + 5)
	half = Sprite2D.new()
	half.texture = load("res://village/art/actors/cook.png")
	half.region_enabled = true
	half.centered = false
	half.z_index = house.z_index + 2
	half.material = RIM
	add_child(half)
	room_lamp = lamp(hatch.get_center() + Vector2(0, 26), 150.0, 0.0)
	var pipe: Array = info["pipe"]
	smoke = CHIMNEY.new()
	smoke.setup(game, corner + Vector2(pipe[0], pipe[1]))
	smoke.level = _fire()
	smoke.warm_up()
	add_child(smoke)
	# 窗台上：一摞蒸笼，后来还会有两盆花
	var top := hatch.end.y
	_layer("steamers", Vector2(hatch.end.x - 25, top - 21), house.z_index + 3)
	steam.append(_steam(Vector2(hatch.end.x - 13, top - 22), house.z_index + 4, 7.0))
	steam.append(_steam(Vector2(hatch.position.x + 22, top - 6), house.z_index + 1, 12.0))
	for x in [14, 32]:
		var p := _layer("sill_pot", Vector2(hatch.position.x + x - 6, top - 13), house.z_index + 3)
		pots.append(p)
	# 灯笼：门口一盏；她攒够了钱，棚子上再挂一盏
	var hook: Array = info["hook"]
	_lantern(corner + Vector2(hook[0], hook[1]), house.z_index + 4, 0)
	_lantern(CANOPY + Vector2(52, -tex("canopy").get_height() + 36), int(CANOPY.y) + 2, 1)


func _layer(key: String, at: Vector2, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = key
	s.texture = tex(key)
	s.centered = false
	s.position = at.round()
	s.z_index = z
	add_child(s)
	return s


func _lantern(at: Vector2, z: int, need: int) -> void:
	var t := tex("red_lantern")
	var body_ := _layer("red_lantern", at - Vector2(floorf(t.get_width() / 2.0), 0), z)
	body_.material = RIM
	var g := _layer("red_lantern_glass", body_.position, z + 1)
	g.material = unshaded()
	signs.append({"body": body_, "glass": g, "lamp": lamp(at + Vector2(0, 20), 104.0, 0.0, Vector3(1.0, 0.52, 0.26)), "need": need})


func _steam(at: Vector2, z: int, wide: float) -> CPUParticles2D:
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	for p in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
		img.set_pixel(p.x, p.y, Color(1, 1, 1, 0.8))
	var s := CPUParticles2D.new()
	s.texture = ImageTexture.create_from_image(img)
	s.amount = 9
	s.lifetime = 2.2
	s.preprocess = 2.0
	s.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	s.emission_rect_extents = Vector2(wide, 1)
	s.position = at.round()
	s.direction = Vector2(0, -1)
	s.spread = 16.0
	s.gravity = Vector2.ZERO
	s.initial_velocity_min = 7.0
	s.initial_velocity_max = 12.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 0.98, 0.94, 0.0))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	ramp.add_point(0.2, Color(1, 0.98, 0.94, 0.55))
	ramp.add_point(0.6, Color(1, 1, 1, 0.28))
	s.color_ramp = ramp
	s.fixed_fps = 12
	s.z_index = z
	add_child(s)
	return s


# --- 门前 ------------------------------------------------------------------------

func _build_yard() -> void:
	# 棚子是搭出来的，人在底下走动，只有两根杆子是实的
	var roof := tex("canopy")
	var c := Sprite2D.new()
	c.name = "canopy"
	c.texture = roof
	c.centered = false
	c.offset = Vector2(-floorf(roof.get_width() / 2.0), -roof.get_height())
	c.position = CANOPY
	c.z_index = int(CANOPY.y)
	c.material = _coat("canopy", CANOPY, roof)
	add_child(c)
	cloths.append({"foot": Rect2(CANOPY.x - 66, CANOPY.y - 44, 132, 40), "high": 78.0})
	for side in [-1, 1]:
		body(rect_pts(Rect2(CANOPY.x + side * (roof.get_width() / 2.0 - 3.0) - 3, CANOPY.y - 6, 6, 6)))
	dots = Node2D.new()
	dots.material = unshaded()
	dots.z_index = c.z_index + 1
	dots.position = CANOPY + Vector2(0, -roof.get_height() + 38)
	dots.draw.connect(_draw_dots)
	add_child(dots)
	place("bench_low", TABLE + Vector2(0, -20))
	place("table_out", TABLE)
	place("table_out", FAR_TABLE)
	place("stool_round", FAR_SEAT + Vector2(0, -1))
	for i in 2:
		bowls.append(_layer("bowl", TABLE + Vector2(-21 + i * 27, -41), int(TABLE.y) + 1))
		bowls[i].visible = false
		steam.append(_steam(bowls[i].position + Vector2(8, 0), int(TABLE.y) + 2, 4.0))
		steam[-1].emitting = false
	his_bowl = _layer("bowl", FAR_TABLE + Vector2(-8, -41), int(FAR_TABLE.y) + 1)
	his_bowl.visible = false
	crate = place("crate_empty", CRATE)
	tub = place("tub", TUB)
	place("jar", JAR)
	place("jar", JAR + Vector2(24, 1), true)
	place("bicycle", Vector2(478, 398))
	place("signpost", Vector2(384, 446))
	place("barrier", Vector2(70, 556))
	place("barrier", Vector2(58, 508))
	place("chalkboard", BOARD)
	chalk = Node2D.new()
	chalk.position = BOARD + Vector2(0, -tex("chalkboard").get_height())
	chalk.z_index = int(BOARD.y) + 1
	chalk.draw.connect(_draw_chalk)
	add_child(chalk)
	_build_slate()


func _build_props() -> void:
	for r in layout["rocks"]:
		place(String(r[2]), Vector2(r[0], r[1]))
	for f in layout["flora"]:
		var t := place(String(f[0]), Vector2(f[1], f[2]), bool(f[3]))
		if t and String(f[0]) in ["oak", "tree_small", "tree_blossom", "bush_wide"]:
			see_through.append(t)


## 棚子边上那串小灯。
func _draw_dots() -> void:
	if game.market.better() < 2 or lamp_level < 0.05:
		return
	var w := 116.0
	for i in 11:
		var u := i / 10.0
		var y := roundf(5.0 * sin(u * PI * 2.0) * sin(u * PI * 2.0))
		var x := roundf(-w / 2.0 + u * w)
		var on := 0.7 + 0.3 * sin(_t * 1.3 + i * 1.9)
		dots.draw_rect(Rect2(x - 1, y, 3, 3), Color(1.0, 0.66, 0.30, 0.38 * lamp_level))
		dots.draw_rect(Rect2(x, y, 1, 2), Color(1.0, 0.93, 0.66, on * lamp_level))


# --- 黑板 ------------------------------------------------------------------------

## 远看只是几道粉笔印：几样菜就几道，有鱼的那道是蓝的。
func _draw_chalk() -> void:
	var m: Array = game.market.menu
	var b: Array = info.get("board", [6, 7, 22, 24])
	var left := -floorf(tex("chalkboard").get_width() / 2.0) + float(b[0])
	for i in m.size():
		var c := Color("9fd0dc") if m[i] in ["redfish", "soup"] else (Color("f0c48a") if m[i] in ["pumpkin", "carrot"] else Color("e9e4d6"))
		c.a = 0.85
		var y := float(b[1]) + 1 + i * 4
		var x := left + 1
		var r := RandomNumberGenerator.new()
		r.seed = hash(m[i])
		for k in 4:
			var w := float(r.randi_range(2, 4))
			if x + w > left + b[2] - b[0] - 5:
				break
			chalk.draw_rect(Rect2(x, y + (k % 2), w, 1), c)
			x += w + 1
		chalk.draw_rect(Rect2(left + b[2] - b[0] - 3, y, 2, 1), c)


func _build_slate() -> void:
	slate = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("26352f")
	box.border_color = Color("7a5136")
	box.set_border_width_all(2)
	box.anti_aliasing = false
	for side in ["left", "right"]:
		box.set("content_margin_" + side, 7)
	box.content_margin_top = 4
	box.content_margin_bottom = 5
	slate.add_theme_stylebox_override("panel", box)
	slate.material = unshaded()
	slate.z_index = 2040
	slate.visible = false
	slate_text = VBoxContainer.new()
	slate_text.add_theme_constant_override("separation", 0)
	slate.add_child(slate_text)
	add_child(slate)


const NUM := "零一二三四五六七八九"


func _write_slate() -> void:
	for c in slate_text.get_children():
		slate_text.remove_child(c)
		c.queue_free()
	var rows := []
	for d in game.market.menu:
		rows.append([game.market.DISHES[d][0], ("%s文" % NUM[game.market.DISHES[d][1]]) if game.market.DISHES[d][1] > 0 else "不收钱", Color("9fd0dc") if d in ["redfish", "soup"] else (Color("f0c48a") if d in ["pumpkin", "carrot"] else Color("ece7d8"))])
	if game.market.no_fish:
		rows.append(["鱼", "看天", Color("7f9a94")])
	for r in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		var a := FONTS.label(r[0], r[2])
		var b := FONTS.label(r[1], r[2])
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		a.material = unshaded()
		b.material = unshaded()
		line.add_child(a)
		line.add_child(b)
		slate_text.add_child(line)
	if game.market.owed > 0:                              # 欠着的，画在最底下
		var t := FONTS.label("正".repeat(int(game.market.owed / 5.0)) + "一丅下止".substr(0, 4)[maxi(0, game.market.owed % 5 - 1)] if game.market.owed % 5 else "正".repeat(int(game.market.owed / 5.0)), Color("e8a08a"))
		t.material = unshaded()
		slate_text.add_child(t)
	slate.reset_size()


func _watch_board() -> void:
	var on: bool = game.hero.position.distance_to(BOARD + Vector2(0, 14)) < 40.0 and not game.hero.seated
	if on and not slate.visible:
		_write_slate()
	slate.visible = on
	if on:
		var s := slate.get_combined_minimum_size()
		slate.position = (BOARD + Vector2(-s.x / 2.0, -52.0 - s.y)).round()
	var now: int = game.market.written * 100 + game.market.rewrote
	if _slate_for != now:
		_slate_for = now
		slate.visible = false
		chalk.queue_redraw()


# --- 人和猫 ----------------------------------------------------------------------

func _build_people() -> void:
	cook = COOK.new()
	cook.name = "Cook"
	add_child(cook)
	cook.visible = false
	cook.collision_layer = 0
	diner = FISHER.new()
	diner.name = "Diner"
	add_child(diner)
	diner.visible = false
	diner.collision_layer = 0
	cat = CAT.new()
	cat.name = "Cat"
	cat.game = game
	cat.region = self


func door() -> Vector2:
	return Vector2(corner.x + float(info["door"]), SHOP.y + 7)


func dry() -> bool:
	return game.nature.drops < 0.06 and game.nature.flakes < 0.1


func cook_away() -> bool:
	return cook.visible or not half.visible or _back


## 猫待的地方：[站哪儿, 可能的姿势, 脸朝左吗, 画在第几层]
func cat_spots() -> Dictionary:
	return {
		"sill": [Vector2(hatch.position.x + hatch.size.x * 0.56, hatch.end.y + 1), ["loaf", "sleep", "loaf", "sit"], true, int(SHOP.y) + 3],
		"canopy": [Vector2(862, 418), ["sleep", "loaf", "sit"], false],
		"sun": [Vector2(690, 470), ["sleep", "lick", "sit", "loaf"], false],
		"jar": [Vector2(832, 398), ["loaf", "sleep", "sit"], false],
		"diner": [Vector2(FAR_SEAT.x - 34, FAR_SEAT.y + 8), ["watch", "watch", "sit"], false],
		"table": [Vector2(TABLE.x - 50, TABLE.y + 4), ["watch", "sit"], false],
	}


# 窗口里：在灶台和窗台之间来回，隔一会儿转过身去忙
var _hx := 0.5
var _hto := 0.5
var _hwait := 1.0
var _back := false
var _hface := 0


func _tend(delta: float) -> void:
	var h: float = game.clock.hour
	var in_: bool = game.market.open(h) and not cook.visible
	half.visible = in_
	if not in_:
		return
	var x0 := hatch.position.x + 16.0
	var wide := hatch.size.x - 44.0
	var row := 3
	var col := 0
	var flip := false
	if absf(_hx - _hto) * wide > 1.0:
		_hx = move_toward(_hx, _hto, delta * 26.0 / wide)
		row = 2
		col = int(_t * 6.0) % 4
		flip = _hto < _hx
	else:
		_hwait -= delta
		col = (2 if _back else 0) + int(_t * 1.1) % 2
		if _back and HEARTH.cooking("shop", h, game.clock.day) > 0.3:       # 背着身子颠勺
			col = 2 + int(_t * 3.0) % 2
		if _hwait <= 0.0:
			_hwait = randf_range(2.5, 7.0)
			_back = randf() < 0.45
			_hto = randf()
		if game.hero.position.distance_to(counter()) < 60.0:                 # 有人来了，迎过来
			_hto = clampf((game.hero.position.x - x0) / wide, 0.0, 1.0)
			_back = false
	var up := mini(38, int(hatch.size.y) - 1)              # 头顶留一格，往下能露多少露多少
	half.region_rect = Rect2(col * 64, row * 80 + 14, 64, up)
	half.flip_h = flip
	half.position = Vector2(roundf(x0 + _hx * wide) - 32, hatch.end.y - up)


func counter() -> Vector2:
	return Vector2(hatch.get_center().x, SHOP.y + 18)


# 老陈：几点来几点走问 folk，这儿只管走路、放鱼、坐下
var _dstage := ""
var _dwait := 0.0


func diner_here() -> bool:
	return _dstage == "eat"


func _dine(delta: float) -> void:
	var f: Node = game.folk
	var h: float = game.clock.hour
	var due: bool = f.sold > 0 and h > f.lunch() + 0.12 and h < f.leaves()
	if game.qa.get("fisher", "") == "shop":
		due = true
	if _dstage == "":                                    # 刚走进这块地方
		_dstage = "off"
		if due and (h > f.lunch() + 0.4 or game.qa.has("fisher")):
			_sit_down()
	match _dstage:
		"off":
			if due and h < f.leaves() - 0.3:
				diner.position = EAST
				diner.visible = true
				diner.collision_layer = 4
				_walk_to(diner, counter() + Vector2(14, 4))
				_dstage = "come"
		"come":
			if _arrived(diner):
				diner.facing = diner.Facing.UP
				_dstage = "hand"
				_dwait = 2.4
				f._deliver()
				tub.set_meta("shake", 1.0)
				game.sfx("splash", -14.0, 0.1)
				if game.hero.position.distance_to(diner.position) < 220.0:
					cook.speak(["今天有几条？放桶里。", "又是网沉？", "还是老样子，一碗面？"][f.day % 3], hatch.get_center() + Vector2(0, -22))
		"hand":
			_dwait -= delta
			if _dwait <= 0.0:
				_walk_to(diner, FAR_SEAT + Vector2(34, 6))
				_dstage = "seat"
		"seat":
			if _arrived(diner):
				_sit_down()
		"eat":
			if not due:
				diner.mending = false
				diner.collision_layer = 4
				diner.position = FAR_SEAT + Vector2(34, 6)
				_walk_to(diner, EAST)
				_dstage = "go"
		"go":
			if _arrived(diner):
				diner.visible = false
				diner.collision_layer = 0
				_dstage = "off"
	his_bowl.visible = _dstage == "eat"


func _sit_down() -> void:
	_dstage = "eat"
	diner.visible = true
	diner.collision_layer = 0
	diner.auto_path.clear()
	diner.position = FAR_SEAT
	diner.z_index = int(FAR_SEAT.y)
	diner.mending = true


func _walk_to(who: CharacterBody2D, to: Vector2) -> void:
	who.auto_path.assign(find_way(who.position, to, [], false))
	who.set_meta("to", to)
	who.set_meta("late", 0.0)
	who.set_meta("tries", 0)


## 到了没有。被人挡住太久，就重新找路；实在过不去，也算到了。
func _arrived(who: CharacterBody2D) -> bool:
	if who.auto_path.is_empty():
		who.collision_mask = 1
		return true
	var stuck: float = who.get_meta("late", 0.0)
	stuck = stuck + get_process_delta_time() if who.get_real_velocity().length() < 6.0 else 0.0
	who.set_meta("late", stuck)
	if stuck > 1.0:                                     # 有人站在路上：绕开他；再绕不开，侧身挤过去
		var tries: int = who.get_meta("tries", 0) + 1
		var to: Vector2 = who.get_meta("to")
		who.auto_path.assign(find_way(who.position, to, [game.hero, game.partner], true))
		who.set_meta("late", 0.0)
		who.set_meta("tries", tries)
		who.collision_mask = 0 if tries >= 3 else 1
	return false


# --- 吃饭 ------------------------------------------------------------------------

func guests_eating() -> bool:
	return meal in ["eat", "done"]


func near_table() -> bool:
	return game.hero.position.distance_to(STAND) < 34.0


func sit_together() -> void:
	game.hero.sit(SEATS[1])
	game.partner.join_seat(SEATS[0], STAND)
	game.hero.z_index = int(TABLE.y) - 2
	meal = "call" if game.market.open(game.clock.hour) else ""
	_meal_t = 0.0
	if meal == "":
		return
	dish = game.market.choose()


func stand_up() -> void:
	game.hero.stand(STAND + Vector2(-14, 0))
	if game.partner.seated:
		game.partner.stand(STAND + Vector2(16, 4))
	if meal in ["call", "bring"]:                       # 菜还没来就走了，不收钱
		if cook.visible:
			cook.speak("哎，不吃啦？")
			cook.tray = false
			_walk_to(cook, door())
		meal = ""
	elif meal != "":
		meal = "clear"
		_meal_t = 0.0


func _serve(delta: float) -> void:
	_meal_t += delta
	if game.partner.seated and game.hero.seated:
		game.partner.z_index = int(TABLE.y) - 3
	match meal:
		"call":
			if _meal_t > 0.9 and not _took_seat:
				_took_seat = true
				cook.speak("%s，两碗？坐着，就来。" % game.market.DISHES[dish][0] if game.market.menu.size() > 1 else "只有阳春面了，两碗，就来。", hatch.get_center() + Vector2(0, -22))
			if _meal_t > 5.0:
				meal = "bring"
				cook.position = door()
				cook.visible = true
				cook.collision_layer = 0
				cook.tray = true
				game.sfx("door", -14.0)
				_walk_to(cook, TABLE + Vector2(-58, 10))
		"bring":
			if _arrived(cook):
				meal = "eat"
				_meal_t = 0.0
				cook.tray = false
				cook.facing = cook.Facing.RIGHT
				game.sfx("bowl", -6.0)
				for i in 2:
					bowls[i].texture = tex("bowl")
					bowls[i].visible = true
				steam[2].emitting = true
				steam[3].emitting = true
				var debt: int = game.market.owed
				game.market.order(dish)
				cook.speak({"redfish": "小心刺。", "soup": "趁热，豆腐烫。", "ginger": "都喝完，别剩。", "bean": "井水里镇过的。", "dumpling": "吃着谁包的，都是我包的。"}.get(dish, "趁热。") if game.market.owed == debt else "钱不够？记墙上，不急。")
				_diary()
		"eat":
			if _meal_t > 2.2 and cook.visible and cook.auto_path.is_empty() and cook.position.distance_to(door()) > 12.0:
				_walk_to(cook, door())
			if _meal_t > 4.0 and int(_meal_t / 3.1) != int((_meal_t - delta) / 3.1):
				game.sfx("slurp_%d" % (randi() % 2), -14.0, 0.12)
			if _meal_t > 21.0:
				meal = "done"
				for i in 2:
					bowls[i].texture = tex("bowl_empty")
				steam[2].emitting = false
				steam[3].emitting = false
				if game.partner.seated:
					game.partner.leaning = true
					game.hero.leaning = true
		"clear":
			steam[2].emitting = false
			steam[3].emitting = false
			if _meal_t > 6.0:
				bowls[0].visible = false
				bowls[1].visible = false
				meal = ""
	if meal == "":
		_took_seat = false
	if cook.visible and meal != "bring" and cook.auto_path.is_empty() and cook.position.distance_to(door()) <= 12.0:
		cook.visible = false


const NOTES := {
	"redfish": "红烧鱼，酱汁拌了半碗饭。\n她把鱼肚子那块夹给我了。",
	"soup": "豆腐鱼汤，白的，撒了葱。\n先喝汤，鱼留到最后。",
	"cabbage": "白菜肉丝面，白菜是甜的。\n她碗里的肉丝少了两根，在我这儿。",
	"dumpling": "饺子，白菜馅的，管够。\n她不肯收钱。",
	"carrot": "胡萝卜焖饭，锅底那层最香。\n老板娘特意给刮了一块。",
	"pumpkin": "南瓜粥，喝到后来不用勺子。\n她嘴角沾了一点，没告诉她。",
	"ginger": "热姜汤，辣得两个人都不说话。\n手倒是暖了。",
	"bean": "绿豆汤，碗外头结了一层水珠。\n坐到汤喝完，也没起身。",
	"plain": "阳春面，什么都没放，\n就是好吃。"}


func _diary() -> void:
	var h: float = game.clock.hour
	var when := "早上" if h < 10.0 else ("中午" if h < 14.0 else ("下午" if h < 17.0 else "晚上"))
	var from := ""
	if dish in ["redfish", "soup"]:
		from = "鱼是湖对岸那位打的。"
	elif game.market.last_sold == game.market.day and dish in ["cabbage", "carrot", "pumpkin"]:
		from = "菜是我们自己种的。"
	elif not dry():
		from = "雨打在棚子上，挺响。" if game.nature.drops > 0.05 else "棚子外头在下雪。"
	game.journal.write_diary("%s在村口吃的。\n%s\n%s" % [when, NOTES[dish], from])


# --- 收菜 ------------------------------------------------------------------------

func near_crate() -> bool:
	return game.hero.position.distance_to(CRATE + Vector2(0, 14)) < 30.0


func _sell() -> void:
	var m: Node = game.market
	if not m.open(game.clock.hour):
		return
	var have := 0
	for c in 3:
		have += int(game.farm.basket[c])
	var owed: int = m.owed
	var got: Array = m.sell()
	var from := hatch.get_center() + Vector2(0, -22)
	if got.is_empty():
		cook.speak("筐在这儿，有菜就搁里头。" if have == 0 else "够了够了，今天吃不完，明天再拿来。", from)
		game.hero.use_pose()
		return
	var total := 0
	game.hero.work("bend", 0.5)
	for i in got.size():
		total += int(got[i][1])
		_toss(int(got[i][0]), i)
	var word := "%s文，" % (NUM[total] if total < 10 else "十" + (NUM[total - 10] if total > 10 else "")) if total < 20 else ""
	cook.speak(word + ("墙上的账抹了。" if owed > 0 and m.owed == 0 else ("泥还是湿的，好菜。" if dry() else "下着雨还送来，快进棚子。")), from)


func _toss(crop: int, i: int) -> void:
	var s := Sprite2D.new()
	var a := AtlasTexture.new()
	a.atlas = load("res://village/art/farm/icons.png")
	a.region = Rect2((4 + crop) * 16, 0, 16, 16)
	s.texture = a
	s.z_index = 1500
	s.visible = false
	add_child(s)
	var from: Vector2 = game.hero.position + Vector2(0, -30)
	var to := CRATE + Vector2(randf_range(-9, 9), -12)
	var t := create_tween()
	t.tween_interval(0.15 + i * 0.13)
	t.tween_callback(func(): s.visible = true)
	t.tween_method(func(u: float): s.position = (from.lerp(to, u) + Vector2(0, -26.0 * sin(u * PI))).round(), 0.0, 1.0, 0.34)
	t.tween_callback(func():
		game.sfx("coin", -9.0, 0.08)
		s.queue_free())


# --- 每一帧 -----------------------------------------------------------------------

func _fire() -> float:
	return HEARTH.level("shop", game.clock.hour, game.clock.day, game.nature.temp)


func set_time(h: float, night: float) -> void:
	set_lamps(night)
	smoke.level = _fire()
	var warm: bool = game.nature.month in [5, 6, 7, 8, 9] and game.nature.drops < 0.1
	fireflies.emitting = night > 0.6 and warm
	fireflies.visible = night > 0.3 and warm
	var up: bool = game.market.open(h)
	shut.visible = not up
	var late: bool = h >= game.market.CLOSE and h < 21.8 or h < game.market.OPEN and h > 5.2      # 上了板，里头还在收拾
	inner.visible = up and lamp_level > 0.03
	inner.modulate.a = lamp_level
	room_lamp["power"] = 0.95 if up else (0.25 if late else 0.0)
	var more: int = game.market.better()
	for s in signs:
		var here: bool = more >= s["need"]
		s["body"].visible = here
		s["glass"].visible = here and up and lamp_level > 0.05
		s["glass"].modulate.a = lamp_level
		s["lamp"]["power"] = 0.72 if here and up else 0.0
		s["lamp"]["flicker"] = 1.0 + 0.04 * sin(_t * 3.1 + s["need"]) * sin(_t * 1.3)
	for p in pots:
		p.visible = more >= 3 and up and not winter
	var busy: float = HEARTH.cooking("shop", h, game.clock.day)
	steam[0].emitting = up and busy > 0.15
	steam[1].emitting = up and busy > 0.4
	dots.queue_redraw()
	var full: bool = (game.market.larder["veg"] as Array).reduce(func(a, b): return a + b, 0) >= 5
	var want := tex("crate_full" if full else "crate_empty")
	if crate.texture != want:
		crate.texture = want
		crate.offset = Vector2(-floorf(want.get_width() / 2.0), -want.get_height())


func _process(delta: float) -> void:
	if not is_instance_valid(game) or game.hero == null or camera == null:
		return
	_t += delta
	if cat.get_parent() == null:
		add_child(cat)
	update_camera(delta)
	check_exits()
	_tend(delta)
	_dine(delta)
	_serve(delta)
	_watch_board()
	if game.hero.seated:
		prompt.visible = false
		return
	var up: bool = game.market.open(game.clock.hour)
	if _near_diner():
		show_prompt(diner.position + Vector2(0, -66), not diner.bubble.visible)
	elif cat.near(game.hero.position) and cat._petted <= 0.0:
		show_prompt(cat.position + Vector2(0, -40), true)
	elif near_table():
		show_prompt(TABLE + Vector2(0, -98), true)
	elif near_crate():
		show_prompt(CRATE + Vector2(0, -34), up)
	elif near_counter():
		show_prompt(hatch.get_center() + Vector2(0, -40), up and not cook.bubble.visible and not cook.visible)
	else:
		prompt.visible = false


func near_counter() -> bool:
	var hp: Vector2 = game.hero.position
	return hp.x > hatch.position.x - 6 and hp.x < hatch.end.x - 14 and hp.y < SHOP.y + 34


func _near_diner() -> bool:
	return _dstage == "eat" and game.hero.position.distance_to(FAR_SEAT + Vector2(0, 14)) < 46.0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]):
		return
	var hp: Vector2 = game.hero.position
	if game.hero.seated:
		stand_up()
	elif _near_diner():
		var line: String = game.folk.say(game.clock.hour)
		diner.speak(line)
		game.sfx("select", -14.0, 0.1)
	elif cat.near(hp) and cat._petted <= 0.0:
		var d: Vector2 = cat.position - hp
		game.hero.facing = (2 if d.x > 0 else 3) if absf(d.x) > absf(d.y) else (0 if d.y > 0 else 1)
		game.hero.work("pet" if cat.position.y > WALL_Y else "bend", 1.7)
		cat.pet()
	elif near_table():
		sit_together()
	elif near_crate():
		_sell()
	elif near_counter() and game.market.open(game.clock.hour) and not cook.visible:
		if _asked_day != game.market.day:
			_asked_day = game.market.day
			_asked = 0
		cook.speak(game.market.say(game.clock.hour, _asked), hatch.get_center() + Vector2(0, -22))
		_asked += 1
		game.sfx("select", -14.0, 0.1)
	else:
		return
	get_viewport().set_input_as_handled()


## 在馆子跟前，镜头把屋顶和烟囱也框进来；坐下以后看着桌子。
func camera_target() -> Vector2:
	var hp: Vector2 = game.hero.position
	if game.hero.seated:
		return Vector2(clampf(TABLE.x - 70.0, hp.x - game.view.x / 2.0 + 60.0, hp.x + game.view.x / 2.0 - 60.0), TABLE.y - 46.0)
	var follow := hp + Vector2(0, -28)
	var look := Vector2(SHOP.x + 60, SHOP.y - 62)
	var k := maxf(clampf((hp.y - 470.0) / 110.0, 0.0, 1.0), clampf((absf(hp.x - look.x) - 170.0) / 170.0, 0.0, 1.0))
	var c := look.lerp(follow, k)
	var room: Vector2 = (game.view / 2.0 - Vector2(56, 68)).max(Vector2(8, 8))
	return Vector2(clampf(c.x, hp.x - room.x, hp.x + room.x), clampf(c.y, follow.y - room.y, follow.y + room.y))


func camera_speed() -> float:
	return 2.2 if game.hero.seated else 5.0


func ambience(night: float) -> Dictionary:
	var near := clampf(1.0 - game.hero.position.distance_to(counter()) / 420.0, 0.0, 1.0)
	var busy: float = HEARTH.cooking("shop", game.clock.hour, game.clock.day) if game.market.open(game.clock.hour) else 0.0
	var out := weather_sound({"amb_snow": 0.9} if winter else {"amb_night": night * 0.6, "amb_yard_day": 1.0 - night})
	out["amb_wok"] = busy * near * near * 0.9
	if game.hero.position.distance_to(CANOPY) < 80.0 and game.nature.drops > 0.05:           # 躲在棚子底下，雨是打在油布上的
		out["amb_rain_roof"] = out.get("amb_rain", 0.0) * 1.0
		out["amb_rain"] = out.get("amb_rain", 0.0) * 0.45
	return out


func idle_spots(night: bool) -> Array:
	var S := func(x, y, face, pose, emote, dur): return {"pos": Vector2(x, y), "face": face, "pose": pose, "emote": emote, "dur": dur}
	var up: bool = game.market.open(game.clock.hour)
	var out := [
		S.call(BOARD.x + 4, BOARD.y + 14, 1, "look", "", 3.4),                      # 念黑板上的菜
		S.call(TUB.x - 4, TUB.y + 16, 1, "look", "", 2.8),                           # 看桶里的鱼
		S.call(700, 408, 1, "look", "note", 3.0) if up else null,                    # 跟老板娘说两句
		S.call(536, 396, 1, "bend", "flower", 2.4),
		S.call(384, 462, 1, "look", "", 2.4),                                        # 看路牌
		S.call(1090, 388, 1, "look", "sparkle" if night else "", 3.0),
		S.call(476, 414, 1, "reach", "note", 2.2),                                   # 按一下车铃
	]
	if cat.get_parent() and cat.visible and cat.way.is_empty() and cat.position.y > WALL_Y and cat.at in ["sun", "jar"]:
		out.append(S.call(cat.position.x - 26, cat.position.y + 2, 2, "pet", "heart", 3.2))
	return out.filter(func(s): return s != null and not (winter and s["emote"] == "flower"))
