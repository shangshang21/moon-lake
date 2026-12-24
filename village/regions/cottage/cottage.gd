extends "res://village/regions/region.gd"
## 小屋里面：炉火、沙发、床、书桌上的手账、睡着的小狗。
## 一屏大小，镜头不动。夜里屋里靠炉火和灯照亮，月光从两扇窗斜斜落在地板上。

const ART := "res://village/art/inside/"
const HEARTH := preload("res://village/core/hearth.gd")
const MOON_COLOR := Vector3(0.62, 0.74, 1.0)

var fire: Sprite2D
var fire_light: Dictionary
var moon_mats: Array[ShaderMaterial] = []
var night_glass: Sprite2D
var kettle: CPUParticles2D             # 灶上那把壶冒的热气：做饭的时候才有
var seated_time := 0.0
var _fire_t := 0.0


func _ready() -> void:
	art_dir = ART
	outdoors = false
	load_layout("res://village/regions/cottage/layout.json")
	var room := Sprite2D.new()
	room.texture = load(ART + "room.png")
	room.centered = false
	room.z_index = -990
	add_child(room)
	night_glass = Sprite2D.new()
	night_glass.texture = load(ART + "windows_night.png")
	night_glass.centered = false
	night_glass.z_index = -985
	night_glass.material = unshaded()
	add_child(night_glass)
	for key in ["fireplace", "bookshelf", "kitchen", "desk", "dog_bed", "floor_lamp", "sofa", "table", "bed"]:
		var s := place(key, Vector2(layout[key][0], layout[key][1]))
		if key in ["fireplace", "bookshelf", "kitchen"]:
			s.z_index = 100           # 靠后墙的东西永远在人后面
	for p in layout["plants"]:
		place("plant", Vector2(p[0], p[1]))
	# 炉火：三帧轮播，不受室内光影响；地上一大圈会呼吸的暖光
	fire = Sprite2D.new()
	fire.texture = tex("fire")
	fire.region_enabled = true
	fire.region_rect = Rect2(0, 0, 34, 34)
	fire.centered = false
	fire.position = Vector2(layout["fire"][0], layout["fire"][1])
	fire.z_index = 101
	fire.material = unshaded()
	add_child(fire)
	fire_light = lamp(Vector2(320, 150), 240.0, 0.82, Vector3(1.0, 0.64, 0.34))
	var fl: Array = layout["floor_lamp"]
	lamp(Vector2(fl[0], fl[1] - 40), 90.0, 0.55)
	glass("floor_lamp_glass", Vector2(fl[0] - 14, fl[1] - 61), int(fl[1]) + 1)
	var d: Array = layout["desk"]
	lamp(Vector2(d[0] + 24, d[1] - 30), 70.0, 0.5)
	# 月光：从窗格里斜斜落到地板上的一块光，带十字窗格的暗线
	var beam_shader: Shader = load("res://village/shaders/light_mask.gdshader")
	for w in layout["windows"]:
		var beam := Sprite2D.new()
		beam.texture = load(ART + "moonbeam.png")
		beam.centered = false
		beam.position = Vector2(w[0] + 10, 132)
		beam.z_index = 900
		var m := ShaderMaterial.new()
		m.shader = beam_shader
		beam.material = m
		add_child(beam)
		moon_mats.append(m)
	# 墙上两个人的东西
	for key in layout.get("wall", {}):
		var at: Array = layout["wall"][key]
		var s := place(key, Vector2(at[0], at[1]))
		if s:
			s.z_index = 99
	_build_kettle()
	_build_collision()


func _build_kettle() -> void:
	kettle = CPUParticles2D.new()
	var img := Image.create(5, 5, false, Image.FORMAT_RGBA8)
	for y in 5:
		for x in 5:
			if Vector2(x - 2, y - 2).length() < 2.3:
				img.set_pixel(x, y, Color("fbf4ec") if x + y < 5 else Color("dccfd0"))
	kettle.texture = ImageTexture.create_from_image(img)
	kettle.amount = 12
	kettle.lifetime = 1.9
	kettle.position = Vector2(515, 67)
	kettle.direction = Vector2(-0.3, -1)
	kettle.spread = 9.0
	kettle.initial_velocity_min = 11.0
	kettle.initial_velocity_max = 17.0
	kettle.gravity = Vector2(3, -3)
	kettle.fixed_fps = 12
	var grow := Curve.new()
	grow.max_value = 2.0
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 2.0))
	kettle.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.8))
	ramp.set_color(1, Color(1, 1, 1, 0))
	kettle.color_ramp = ramp
	kettle.z_index = 102
	kettle.preprocess = 2.0
	kettle.emitting = cooking() > 0.1
	add_child(kettle)


func cooking() -> float:
	return HEARTH.cooking("home", game.clock.hour, game.clock.day)


func _build_collision() -> void:
	body(rect_pts(Rect2(0, 0, 640, 118)))                       # 后墙
	body(rect_pts(Rect2(0, 0, 42, 360)))
	body(rect_pts(Rect2(598, 0, 42, 360)))
	body(rect_pts(Rect2(0, 330, 296, 30)))
	body(rect_pts(Rect2(344, 330, 296, 30)))
	body(rect_pts(Rect2(296, 352, 48, 8)))
	var b: Array = layout["bed"]                                       # 床是躺着的一大块，不只脚底那一条
	body(rect_pts(Rect2(b[0] - 52, b[1] - 96, 104, 96)))
	var t: Array = layout["table"]
	body(rect_pts(Rect2(t[0] - 48, t[1] - 22, 96, 22)))


func tint(hour: float) -> Color:
	# 屋里不跟着外面黑下去：白天暖白，夜里压暗一些，主要靠炉火和灯
	var night: float = game.SKY.night_at(hour)
	return Color(1.0, 0.97, 0.92).lerp(Color(0.60, 0.54, 0.70), night)


func set_time(_hour: float, night: float) -> void:
	kettle.emitting = cooking() > 0.1
	fire_light["power"] = lerpf(0.66, 0.90, HEARTH.level("home", game.clock.hour, game.clock.day, game.nature.temp))
	set_lamps(maxf(night, 0.36))           # 白天炉火和灯也亮着一点
	night_glass.visible = night > 0.5
	for m in moon_mats:
		m.set_shader_parameter("strength", smoothstep(0.6, 1.0, night) * (1.0 - smoothstep(0.4, 0.85, game.nature.cloud)))


func _process(delta: float) -> void:
	if not is_instance_valid(game) or game.hero == null or camera == null:
		return
	update_camera(delta)
	check_exits()
	_fire_t += delta
	fire.region_rect = Rect2((int(_fire_t * 7.0) % 4) * 34, 0, 34, 34)
	fire_light["flicker"] = 1.0 + sin(_fire_t * 7.0) * 0.05 + sin(_fire_t * 13.0) * 0.03
	if game.hero.seated:
		seated_time += delta
		if seated_time > 4.0 and game.partner.seated and not game.partner.leaning:
			game.partner.leaning = true
			game.hero.leaning = true
		prompt.visible = false
		return
	var near := _nearest()
	match near:
		"sofa":
			show_prompt(Vector2(layout["sofa"][0], layout["sofa"][1] - 64), true)
		"bed":
			show_prompt(Vector2(layout["bed"][0], layout["bed"][1] - 104), true)
		"desk":
			show_prompt(Vector2(layout["desk"][0], layout["desk"][1] - 60), true)
		_:
			prompt.visible = false


func _nearest() -> String:
	var hp: Vector2 = game.hero.position
	var spots := {"sofa": layout["seat"]["stand"], "bed": layout["bed_spot"], "desk": layout["desk_spot"]}
	for key in spots:
		var p: Array = spots[key]
		if hp.distance_to(Vector2(p[0], p[1])) < 30.0:
			return key
	return ""


func sit_together() -> void:
	var s: Dictionary = layout["seat"]
	game.hero.sit(Vector2(s["hero"][0], s["hero"][1]))
	game.partner.join_seat(Vector2(s["partner"][0], s["partner"][1]), Vector2(s["stand"][0], s["stand"][1]))
	seated_time = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]):
		return
	if game.hero.seated:
		var st: Array = layout["seat"]["stand"]
		game.hero.stand(Vector2(st[0] - 14, st[1]))
		if game.partner.seated:
			game.partner.stand(Vector2(st[0] + 16, st[1] + 4))
		get_viewport().set_input_as_handled()
		return
	match _nearest():
		"sofa":
			sit_together()
		"bed":
			game.sleep_until(7.0)
		"desk":
			game.journal.open()
		_:
			return
	get_viewport().set_input_as_handled()


func ambience(night: float) -> Dictionary:
	return {"amb_fire": 0.9, "amb_night": 0.0 if game.nature.winter() else night * 0.15 * (1.0 - clampf(game.nature.drops * 2.0, 0.0, 1.0)), "amb_rain_roof": smoothstep(0.05, 0.6, game.nature.drops)}


## 她自己找事做的地方：站哪儿、朝哪边、什么动作、头上冒什么泡泡、待多久（秒）。
## 她一个人也会去坐一会儿。
func own_seat() -> Dictionary:
	var s: Dictionary = layout["seat"]
	return {"pos": Vector2(s["stand"][0] + 14, s["stand"][1] + 2), "face": 1, "pose": "sit", "seat": Vector2(s["partner"][0], s["partner"][1]), "stand": Vector2(s["stand"][0] + 14, s["stand"][1] + 4), "emote": "", "dur": randf_range(8.0, 16.0)}


func idle_spots(night: bool) -> Array:
	var S := func(x, y, face, pose, emote, dur): return {"pos": Vector2(x, y), "face": face, "pose": pose, "emote": emote, "dur": dur}
	var out := [
		S.call(440, 172, 3, "pet", "heart", 3.4) if game.dog.in_bed else null,                          # 摸摸狗
		S.call(300, 156, 1, "reach", "sparkle", 3.0),                       # 在炉火前烤手
		S.call(380, 136, 1, "look", "heart", 2.8),                          # 看墙上的照片
		S.call(214, 146, 1, "reach", "note", 2.8),                          # 翻书架
		S.call(540, 156, 1, "reach", "note", 3.0),                          # 在灶台边哼歌
		S.call(560, 332, 2, "reach", "", 2.2),                              # 给盆栽浇水

	]
	if cooking() > 0.3:                                                     # 饭点：她多半在灶台边看着火
		for k in 5:
			out.append(S.call(540, 156, 1, "reach", ["note", "", "heart"][k % 3], 5.0))
	return out.filter(func(s): return s != null and not (winter and s["emote"] == "flower"))      # 冬天没有花可闻
