extends Node2D
## 湖对岸：小木桥过去，渔夫的屋子、门口的钉子和晾网的架子、小码头、他的船。
## 他这会儿在哪儿全由 core/folk.gd 按钟点和天气算出来，所以什么时候走进来看见的都对得上。

const FISHER := preload("res://village/actors/fisher.gd")
const CHIMNEY := preload("res://village/regions/chimney.gd")
const HEARTH := preload("res://village/core/hearth.gd")
const REFLECT := preload("res://village/shaders/reflection.gdshader")

const COOK := preload("res://village/actors/cook.gd")
const PARTY_COOK := Vector2(826, 506)
const HUT := Vector2(1186, 158)
const BRIDGE := Vector2(1177, 304)              # 桥的下沿中点
const JETTY := Vector2(1040, 206)
const JETTY_WALK := Rect2(996, 172, 92, 22)
const BRIDGE_WALK := Rect2(1161, 234, 32, 72)
const RACK := Vector2(1114, 234)
const STOOL := Vector2(1222, 186)
const PEGS := Vector2(1190, 172)
const BOARD := Vector2(1030, 184)
const LOOK := Vector2(1012, 184)
const EAST := Vector2(1258, 388)                # 去村口的路口
const CELL := Vector2i(144, 84)                  # 船的图：一格多大，水线中点在 (72, 64)

var region: Node2D
var game: Node
var man: CharacterBody2D
var boat: Sprite2D
var boat_mirror: Sprite2D
var boat_lamp := {}
var boat_glass: Sprite2D
var window_glass: Sprite2D
var window_lamp := {}
var smoke: ColorRect
var net: Sprite2D
var stool: Sprite2D
var net_bare: Sprite2D
var fish: Array[Sprite2D] = []
var glint: Node2D
var jar: Sprite2D                          # 别人搁在他门口的坛子
var cook: CharacterBody2D                 # 大年夜，老板娘带着猫来湖边看
var cat: Sprite2D
var fuse: Node2D
var _scraps: Array = []
var now := ""
var door := Vector2(1154, 168)
var _t := 0.0
var _stuck := 0.0
var _oar := -1
var _on_water := false


func build(r: Node2D) -> void:
	region = r
	game = r.game
	var hut: Sprite2D = r.place("hut", HUT)
	if hut == null:
		return
	r.body(r.rect_pts(Rect2(HUT.x - 80, HUT.y - 66, 160, 62)))
	var corner := HUT + hut.offset
	var m: Dictionary = r.layout.get("hut", {})
	var g: Array = m.get("glass", [100, 70])
	window_glass = Sprite2D.new()
	window_glass.texture = r.tex("hut_glass")
	window_glass.centered = false
	window_glass.position = corner
	window_glass.z_index = hut.z_index + 1
	window_glass.material = r.unshaded()
	add_child(window_glass)
	window_lamp = r.lamp(corner + Vector2(g[0], g[1] + 26), 128.0, 0.0)
	door = Vector2(corner.x + float(m.get("door", 44)), HUT.y + 9)
	smoke = CHIMNEY.new()
	var pipe: Array = m.get("pipe", [30, 4])
	smoke.setup(game, corner + Vector2(pipe[0], pipe[1]))
	smoke.level = _fire()
	smoke.warm_up()
	add_child(smoke)
	var pegs: Array = m.get("pegs", [[70, 60], [80, 60], [90, 60]])
	for k in 3:
		var f := Sprite2D.new()
		f.centered = false
		f.position = corner + Vector2(pegs[k][0], pegs[k][1])
		f.z_index = hut.z_index + 1
		f.visible = false
		add_child(f)
		fish.append(f)
	jar = _plain("jar", Vector2(door.x + 22, HUT.y + 6))
	jar.visible = false
	net = r.place("net_rack", RACK)
	net_bare = r.place("net_rack_bare", RACK)
	r.place("crate_rope", Vector2(1110, 176))
	r.place("bucket", STOOL + Vector2(26, 3))
	r.place("chop_stump", Vector2(1262, 212))
	stool = _plain("stool", STOOL + Vector2(0, -1))
	for spec in [["jetty", JETTY], ["footbridge", BRIDGE]]:
		var s := Sprite2D.new()
		s.name = spec[0]
		s.texture = r.tex(spec[0])
		s.centered = false
		s.offset = Vector2(-floorf(s.texture.get_width() / 2.0), -s.texture.get_height())
		s.position = spec[1]
		s.z_index = -938
		s.material = r._coat(spec[0], spec[1], s.texture)
		add_child(s)
	_build_boat()
	man = FISHER.new()
	man.name = "Fisher"
	r.add_child(man)
	man.visible = false
	_build_party()


func _build_party() -> void:
	cook = COOK.new()
	cook.name = "Cook"
	region.add_child(cook)
	cook.position = PARTY_COOK
	cook.z_index = int(PARTY_COOK.y)
	cook.visible = false
	cook.collision_layer = 0
	cat = Sprite2D.new()
	cat.texture = load("res://village/art/actors/cat.png")
	cat.region_enabled = true
	cat.region_rect = Rect2(15 % int(cat.texture.get_width() / 48.0) * 48, int(15 / (cat.texture.get_width() / 48.0)) * 36, 48, 36)
	cat.centered = false
	cat.offset = Vector2(-24, -33)
	cat.position = PARTY_COOK + Vector2(27, -2)
	cat.z_index = int(cat.position.y)
	cat.material = load("res://village/shaders/rim.tres")
	cat.visible = false
	add_child(cat)
	fuse = Node2D.new()
	fuse.material = region.unshaded()
	fuse.z_index = 1300
	fuse.draw.connect(_draw_fuse)
	add_child(fuse)


func _party(h: float) -> void:
	var here: bool = game.party.eve() and (h >= 21.4 or h < 1.25)
	if here != cook.visible:
		cook.visible = here
		cook.position = PARTY_COOK
		cook.collision_layer = 4 if here else 0
		cat.visible = here
	if here and not cook.bubble.visible:
		cook.facing = cook.Facing.UP
	fuse.visible = game.party.afloat() or game.party.morning()
	if fuse.visible:
		fuse.z_index = -930 if game.party.morning() else 1300
		fuse.queue_redraw()


## 船头的箱子，火星子往上蹿；第二天，小码头边上一地红纸屑。
func _draw_fuse() -> void:
	if game.party.morning():
		if _scraps.is_empty():
			var r := RandomNumberGenerator.new()
			r.seed = 11
			while _scraps.size() < 96:
				var c: Array = [[1052, 184, 44, 15], [1104, 204, 40, 22], [872, 500, 50, 14]][r.randi() % 3]
				var p := Vector2(r.randfn(c[0], c[2] * 0.6), r.randfn(c[1], c[3] * 0.6)).round()
				if not region.water_at(p) or JETTY_WALK.has_point(p):
					_scraps.append([p, r.randi_range(1, 3), [Color("b8322e"), Color("d8483c"), Color("8e2430"), Color("e0a050")][r.randi() % 13 % 4]])
		for q in _scraps:
			fuse.draw_rect(Rect2(q[0], Vector2(q[1], 1 if q[1] < 3 else 2)), (q[2] as Color).lerp(Color("3a2a58"), region.lamp_level * 0.55))
		return
	var at: Vector2 = boat.position + Vector2(-26 if boat.flip_h else 26, -16)
	fuse.draw_rect(Rect2(at + Vector2(-8, 0), Vector2(16, 9)), Color("2a1420"))
	fuse.draw_rect(Rect2(at + Vector2(-7, 1), Vector2(14, 7)), Color("8e2a34"))
	fuse.draw_rect(Rect2(at + Vector2(-7, 1), Vector2(14, 2)), Color("c0463c"))
	for i in 4:
		fuse.draw_rect(Rect2(at + Vector2(-6 + i * 4, -4), Vector2(2, 5)), Color("d8644a") if i % 2 else Color("d9a050"))
	for s in game.party.shells:
		var u: float = (s["t"] + game.party.RISE) / 0.75
		if u > 1.0:
			continue
		var top: Vector2 = at + Vector2((s["at"].x - at.x) * 0.10 * u, -4.0 - 260.0 * u * u)
		for k in 14:                                    # 往上蹿的那道光
			fuse.draw_rect(Rect2((top + Vector2(0, k * 2)).round(), Vector2(2 if k < 2 else 1, 2)), Color(1.0, 0.93 - k * 0.03, 0.70 - k * 0.035, 1.0 - k / 15.0))
		if u < 0.45:
			for k in 9:
				var a := float(hash("s%d%d" % [k, int(u * 14.0)]) % 628) / 100.0
				fuse.draw_rect(Rect2((at + Vector2(0, -4) + Vector2.from_angle(a) * Vector2(9, 6) * (0.4 + u)).round(), Vector2.ONE), Color("ffe2a0"))


## 只是看得见、挡不住人的东西
func _plain(key: String, foot: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = key
	s.texture = region.tex(key)
	s.centered = false
	s.offset = Vector2(-floorf(s.texture.get_width() / 2.0), -s.texture.get_height())
	s.position = foot
	s.z_index = int(foot.y)
	s.material = region._coat(key, foot, s.texture)
	add_child(s)
	return s


func _build_boat() -> void:
	boat = Sprite2D.new()
	boat.name = "Boat"
	boat.texture = region.tex("boat")
	boat.region_enabled = true
	boat.centered = false
	boat.offset = Vector2(-72, -64)
	boat.material = load("res://village/shaders/rim.tres")
	add_child(boat)
	boat_mirror = boat.duplicate()
	boat_mirror.scale = Vector2(1, -1)
	boat_mirror.z_index = -970
	var m := ShaderMaterial.new()
	m.shader = REFLECT
	m.set_shader_parameter("field", region.field_tex)
	m.set_shader_parameter("art_size", Vector2(region.SIZE))
	m.set_shader_parameter("fade_len", 34.0)
	boat_mirror.material = m
	add_child(boat_mirror)
	boat_lamp = region.lamp(Vector2.ZERO, 96.0, 0.0, Vector3(1.0, 0.74, 0.38))
	boat_glass = Sprite2D.new()
	boat_glass.texture = region.tex("boat_glass")
	boat_glass.centered = false
	boat_glass.offset = Vector2(-72, -64)
	boat_glass.material = region.unshaded()
	add_child(boat_glass)
	glint = Node2D.new()
	glint.material = region.unshaded()
	glint.z_index = -944
	glint.draw.connect(_draw_glint)
	add_child(glint)


func _fire() -> float:
	var h: float = game.clock.hour
	if game.folk.sold > 0 and h > 11.0 and h < 13.6:                       # 今天在外头吃，家里不开火
		return HEARTH.level("hut", 14.5, game.clock.day, game.nature.temp)
	return HEARTH.level("hut", h, game.clock.day, game.nature.temp)


func ready_shadows() -> void:
	if region._sunlight and man:
		region._sunlight._pair(man.sprite)


func _process(delta: float) -> void:
	if man == null or not is_instance_valid(game) or game.hero == null or region.camera == null:
		return
	if now == "":
		ready_shadows()
	_t += delta
	var h: float = game.clock.hour
	smoke.level = _fire()
	_light(h)
	_row(h)
	_hang(h)
	_party(h)
	_live(delta, h)


func _light(h: float) -> void:
	var on: bool = game.folk.lamp_on(h)
	var dark: float = maxf(region.lamp_level, 0.0)
	window_glass.visible = on and dark > 0.05
	window_glass.modulate.a = dark
	window_lamp["power"] = 1.0 if on else 0.0
	window_lamp["flicker"] = 1.0 + 0.04 * sin(_t * 5.3) * sin(_t * 1.7)


func _row(h: float) -> void:
	var b: Dictionary = game.folk.boat(h)
	var aboard: bool = b["do"] != ""
	var at: Vector2 = (b["at"] as Vector2).round()
	var bob := int(roundf(sin(_t * 1.5) * 0.7))
	var frame := 0
	if b["do"] == "row":
		var beat := int(_t * 2.6) % 4
		frame = [1, 2, 3, 2][beat]
		if beat == 0 and _oar != 0 and at.distance_to(game.hero.position) < 300.0:
			game.sfx("splash", -22.0, 0.25)
		_oar = beat
	elif b["do"] == "fish":
		frame = 5 if fmod(_t, 17.0) > 13.0 else 4
	elif b["do"] == "fire":
		frame = 2
	boat.region_rect = Rect2(frame * CELL.x, 0, CELL.x, CELL.y)
	boat.flip_h = int(b["way"]) < 0
	boat.position = at + Vector2(0, bob)
	boat.z_index = int(at.y)
	boat_mirror.region_rect = boat.region_rect
	boat_mirror.flip_h = boat.flip_h
	boat_mirror.position = at + Vector2(0, 1 - bob)
	(boat_mirror.material as ShaderMaterial).set_shader_parameter("foot_y", at.y)
	(boat_mirror.material as ShaderMaterial).set_shader_parameter("night", game.SKY.night_at(h))
	var lit: bool = aboard and region.lamp_level > 0.05
	boat_glass.visible = lit
	boat_glass.flip_h = boat.flip_h
	boat_glass.position = boat.position
	boat_glass.z_index = boat.z_index + 1
	boat_glass.modulate.a = region.lamp_level
	var pole := 44.0 if boat.flip_h else -44.0
	boat_lamp["at"] = boat.position + Vector2(pole, -38)
	boat_lamp["power"] = 0.8 if lit else 0.0
	boat_lamp["flicker"] = 1.0 + 0.06 * sin(_t * 4.1) * sin(_t * 2.3)
	glint.visible = lit
	glint.position = Vector2(boat.position.x + pole, at.y)
	if lit or b["do"] == "row":
		glint.visible = true
		glint.queue_redraw()
	_on_water = b["do"] == "row"


## 船灯在水里拖的一道碎光；划着的时候，船后头再添几道水纹。
func _draw_glint() -> void:
	var t := floorf(_t * 8.0) / 8.0
	if boat_lamp["power"] > 0.0:
		var lv: float = region.lamp_level
		for i in 15:
			var y := 3 + i * 3
			var w := 3.0 + 5.0 * absf(sin(i * 1.9 + t * 1.6)) * (1.0 - i / 18.0) + (3.0 if i < 3 else 0.0)
			if sin(i * 2.7 + t * 2.2) < -0.55 + i * 0.02:
				continue
			var x := roundf(sin(i * 0.9 + t * 1.3) * (1.0 + i * 0.16) - w / 2.0)
			var c := Color("ffe0a0") if i < 5 else Color("f0a860")
			c.a = lv * (0.85 - i * 0.045)
			glint.draw_rect(Rect2(x, y, roundf(w), 1), c)
	if _on_water:
		var back := 1.0 if boat.flip_h else -1.0
		var mid: float = boat.position.x - glint.position.x
		for i in 5:
			var u := fposmod(t * 0.7 + i * 0.2, 1.0)
			var len := roundf(4.0 + u * 12.0)
			var c := Color("dcefee") if region.lamp_level < 0.5 else Color("9a94dc")
			c.a = 0.75 * (1.0 - u)
			glint.draw_rect(Rect2(roundf(mid + back * (52.0 + u * 34.0) - len / 2.0), roundf(-3 + (i % 3) * 3 + u * 3.0), len, 1), c)


func _hang(h: float) -> void:
	var up: Array = game.folk.hanging(h)
	for k in 3:
		fish[k].visible = k < up.size()
		if k < up.size():
			var t: Texture2D = region.tex("fish_%d" % up[up.size() - 1 - k])
			fish[k].texture = t
			fish[k].offset = Vector2(-floorf(t.get_width() / 2.0), 0)
	stool.visible = not man.mending
	if jar:
		jar.visible = game.folk.jar
	var away: bool = game.folk.boat(h)["do"] != ""
	if net and net_bare:
		net.visible = not away and now != "mend"
		net_bare.visible = not net.visible


# --- 他这个人 -------------------------------------------------------------------

func _spot(what: String) -> Vector2:
	match what:
		"mend": return STOOL
		"look": return LOOK
		"hang": return PEGS
		"board": return BOARD
		"shop": return EAST
	return door


func _live(delta: float, h: float) -> void:
	var want: String = game.folk.doing(h)
	if now == "":                                       # 刚走进这块地方：他早就在那儿了
		now = want
		man.position = _spot(want)
		man.visible = want in ["mend", "look", "hang", "board"]
		_settle()
		return
	if want != now:
		var was := now
		now = want
		man.mending = false
		if want in ["row", "fish", "fire"]:
			man.visible = false
			man.auto_path.clear()
		else:
			if not man.visible:
				if want in ["inside", "sleep"] and was != "shop":
					return
				man.position = BOARD if was in ["row", "fish", "fire"] else (EAST if was == "shop" else door)
				man.visible = true
			_go()
		return
	if not man.visible or man.mending:
		return
	if man.auto_path.is_empty():
		if man.position.distance_to(_spot(now)) > 10.0:
			_go()
		else:
			_settle()
	else:
		_stuck = _stuck + delta if man.get_real_velocity().length() < 6.0 else 0.0
		if _stuck > 1.2:                                # 有人挡着：等一等再走
			_stuck = -1.5
			_go()


func _go() -> void:
	man.collision_layer = 4
	man.auto_path.assign(region.find_way(man.position, _spot(now), [], false))


func _settle() -> void:
	man.collision_layer = 4 if man.visible else 0
	match now:
		"mend":
			man.mending = true
			man.z_index = int(man.position.y)
		"look":
			man.facing = man.Facing.LEFT if man.bubble == null or not man.bubble.visible else man.facing
		"hang":
			man.facing = man.Facing.UP
		"board":
			man.facing = man.Facing.LEFT
		"inside", "sleep", "shop":
			man.visible = false
			man.collision_layer = 0


# --- 跟他搭话 -------------------------------------------------------------------

func near() -> bool:
	if man == null:
		return false
	var hp: Vector2 = game.hero.position
	if _by_cook():
		return true
	if man.visible and hp.distance_to(man.position) < 40.0:
		return true
	return not man.visible and now == "inside" and hp.distance_to(door) < 26.0


func _by_cook() -> bool:
	return cook != null and cook.visible and game.hero.position.distance_to(cook.position) < 38.0


func prompt_at() -> Vector2:
	if _by_cook():
		return cook.position + Vector2(0, -78)
	return man.position + Vector2(0, -66 if man.mending else -78) if man.visible else door + Vector2(0, -62)


func talk() -> void:
	if _by_cook():
		var done: bool = game.party.fired == game.clock.day and game.party.finale < 0.0
		cook.turn(game.hero.position)
		cook.speak("完了。回去吃饺子，锅里温着。" if done else ("看湖里，别看我。" if game.party.loud() else "没到点呢。他在等。"))
		game.sfx("select", -14.0, 0.1)
		return
	var line: String = game.folk.say(game.clock.hour)
	if man.visible:
		man.turn(game.hero.position)
		man.speak(line)
	else:
		man.speak(line, door + Vector2(30, -66))
	game.sfx("select", -14.0, 0.1)


func wooden(p: Vector2) -> bool:
	return JETTY_WALK.has_point(p) or BRIDGE_WALK.has_point(p)
