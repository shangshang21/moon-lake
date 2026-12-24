extends "res://village/regions/region.gd"
## 月见湖：新手村的第一块地方，也是整个游戏的“招牌画面”。
## 地面、水场和摆放都来自 tools/art/lake.py 生成的同一份数据，
## 所以看到的岸线就是走不过去的岸线。

const LAKE_SHADER := preload("res://village/shaders/lake.gdshader")
const MIST_SHADER := preload("res://village/shaders/mist.gdshader")
const REFLECT_SHADER := preload("res://village/shaders/reflection.gdshader")
const ART := "res://village/art/moon_lake/"
const FISHING := preload("res://village/regions/moon_lake/fishing.gd")
const FAR_SHORE := preload("res://village/regions/moon_lake/far_shore.gd")

var field_tex: Texture2D
var field_img: Image
var water_mat: ShaderMaterial
var mist_mat: ShaderMaterial
var fishing: Node2D
var far_shore: Node2D


func _ready() -> void:
	art_dir = ART
	load_layout("res://village/regions/moon_lake/layout.json")
	field_tex = load(ART + "field.png")
	field_img = field_tex.get_image()
	_build_ground()
	_build_props()
	far_shore = FAR_SHORE.new()
	far_shore.name = "FarShore"
	add_child(far_shore)
	far_shore.build(self)
	_build_fireflies()
	_build_foam()
	_build_resting_fireflies()
	_build_collision()
	fishing = FISHING.new()
	fishing.name = "Fishing"


func _build_ground() -> void:
	var water := Sprite2D.new()
	water.name = "Water"
	water.texture = field_tex
	water.centered = false
	water.z_index = -1000
	var wm := ShaderMaterial.new()
	wm.shader = LAKE_SHADER
	wm.set_shader_parameter("field", field_tex)
	wm.set_shader_parameter("art_size", Vector2(SIZE))
	water.material = wm
	water_mat = wm
	if true:
		wm.set_shader_parameter("ice_tex", load("res://village/art/snow/moon_lake/ice.png"))
	add_child(water)
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = load(ART + "ground.png")
	build_ground(ground)
	ground.centered = false
	ground.z_index = -990
	add_child(ground)
	var mist := Sprite2D.new()
	mist.name = "Mist"
	mist.texture = field_tex
	mist.centered = false
	mist.z_index = -945
	mist_mat = ShaderMaterial.new()
	mist_mat.shader = MIST_SHADER
	mist_mat.set_shader_parameter("field", field_tex)
	mist_mat.set_shader_parameter("art_size", Vector2(SIZE))
	mist.material = mist_mat
	add_child(mist)


func water_at(p: Vector2) -> bool:
	var x := int(p.x)
	var y := int(p.y)
	if x < 0 or y < 0 or x >= SIZE.x or y >= SIZE.y:
		return false
	return field_img.get_pixel(x, y).a > 0.5


# --- 摆设 ---------------------------------------------------------------------

func reflect(s: Sprite2D, fade := 40.0) -> void:
	if s == null:
		return
	var r := s.duplicate() as Sprite2D
	r.name = String(s.name) + "_reflection"
	r.scale = Vector2(1, -1)
	r.z_index = -970
	var m := ShaderMaterial.new()
	m.shader = REFLECT_SHADER
	m.set_shader_parameter("field", field_tex)
	m.set_shader_parameter("art_size", Vector2(SIZE))
	m.set_shader_parameter("foot_y", s.position.y)
	m.set_shader_parameter("fade_len", fade)
	r.material = m
	add_child(r)


func _build_props() -> void:
	var p: Dictionary = layout["pier"]
	var pier := Sprite2D.new()
	pier.name = "Pier"
	pier.texture = tex("pier")
	pier.centered = false
	pier.position = Vector2(p["x"] + p["w"] / 2 - 34, p["y"] - 24)
	pier.z_index = -940
	add_child(pier)
	reflect(place("oak", Vector2(layout["oak"][0], layout["oak"][1])), 150.0)
	reflect(place("tree_small", Vector2(layout["tree_small"][0], layout["tree_small"][1])), 60.0)
	for r in layout["rocks"]:
		reflect(place(String(r[2]), Vector2(r[0], r[1])), 30.0)
	for r in layout["reeds"]:
		reflect(place("reeds_%d" % int(r[2]), Vector2(r[0], r[1]), int(r[0]) % 2 == 0), 34.0)
	for l in layout["lilies"]:
		var lily := place("lily_%d" % int(l[2]), Vector2(l[0], l[1]))
		if lily:
			lily.z_index = -955
	for f in layout["flora"]:
		var s := place(String(f[0]), Vector2(f[1], f[2]), bool(f[3]))
		if s and String(f[0]) in ["oak", "tree_small", "tree_blossom", "bush_wide"]:
			see_through.append(s)
	for b in layout["bushes_fg"]:
		place("bush_wide", Vector2(b[0], b[1]), String(b[2]) == "right", 400)
	place("bench", Vector2(layout["bench"][0], layout["bench"][1]))
	if winter:
		_build_winter()
	var li := 0
	for l in layout["lanterns"]:
		var at := Vector2(l[0], l[1])
		var flip := li == 1                       # 右边那盏镜像，两盏灯都朝栈桥挂
		place("lantern", at, flip)
		var g_at := at + Vector2(-15 if flip else -1, -72)
		glass("lantern_glass", g_at, int(at.y) + 1, flip)
		lamp(g_at + Vector2(8, 30), 150.0, 0.62, Vector3(1.0, 0.76, 0.40))
		li += 1


## 雪天才有的几样：路边一个雪人，长椅两头各一盏雪灯。
func _build_winter() -> void:
	melter(SNOWMAN, SNOWMAN_LIMITS, Vector2(726, 632))
	for x in [632, 776]:
		var at := Vector2(x, 546)
		melter(SNOW_LAMP, SNOW_LAMP_LIMITS, at, "snow_lantern_glass", lamp(at + Vector2(0, -6), 74.0, 0.62))


func on_snow(p: Vector2) -> bool:
	return snow_depth(p) > 0.35 and not on_planks(p)


## 踩着木板：栈桥、对岸的小码头、过溪的小桥。
func on_planks(p: Vector2) -> bool:
	var w: Array = layout["pier_walk"]
	return Rect2(w[0] - 4, w[1], w[2] + 8, w[3]).has_point(p) or far_shore.wooden(p)


func on_mud(p: Vector2) -> bool:
	return super(p) and not on_planks(p)


## 溪水在落差处翻白、在入湖口散开：两团像素水花粒子，按 12 帧/秒取整移动。
func _build_foam() -> void:
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color("d7e6dc"))
	var tex := ImageTexture.create_from_image(img)
	for spec in [[layout["cascade"], 40, Vector2(10, 6), Vector2(-30, 30), 0.8], [layout["mouth"], 20, Vector2(10, 8), Vector2(-26, 14), 1.4]]:
		var p := CPUParticles2D.new()
		p.texture = tex
		p.amount = spec[1]
		p.lifetime = spec[4]
		p.preprocess = 2.0
		p.position = Vector2(spec[0][0], spec[0][1])
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = spec[2]
		p.direction = (spec[3] as Vector2).normalized()
		p.spread = 25.0
		p.initial_velocity_min = (spec[3] as Vector2).length() * 0.6
		p.initial_velocity_max = (spec[3] as Vector2).length()
		p.gravity = Vector2.ZERO
		p.fixed_fps = 12
		p.z_index = -940
		add_child(p)


## 停在花丛和高草上的萤火虫：一亮一灭，像在呼吸。
var resting: Array[Sprite2D] = []


func _build_resting_fireflies() -> void:
	var img := Image.create(3, 3, false, Image.FORMAT_RGBA8)
	img.set_pixel(1, 1, Color("fff4cf"))
	for p in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2)]:
		img.set_pixel(p.x, p.y, Color("f4b85c"))
	var tex := ImageTexture.create_from_image(img)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var spots: Array = []
	for b in layout.get("flower_beds", []):
		for k in range(2):
			spots.append(Vector2(b[0] + rng.randf_range(-b[2], b[2]) * 0.7, b[1] + rng.randf_range(-6, 4)))
	for t in layout.get("tallgrass", []):
		spots.append(Vector2(t[0] + rng.randf_range(-10, 10), t[1] - rng.randf_range(12, 24)))
	for at in spots:
		var s := Sprite2D.new()
		s.texture = tex
		s.position = at.round()
		s.z_index = 1200
		var un := CanvasItemMaterial.new()
		un.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		s.material = un
		s.set_meta("phase", rng.randf_range(0, TAU))
		s.set_meta("speed", rng.randf_range(0.5, 1.1))
		add_child(s)
		resting.append(s)


func _blink_fireflies(night: float) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for s in resting:
		var v := sin(t * float(s.get_meta("speed")) + float(s.get_meta("phase")))
		# 三档：灭、只亮中心一点、亮一圈。按 12 帧/秒取整，不做半透明。
		s.visible = night > 0.6 and v > -0.2 and game.nature.month in [5, 6, 7, 8, 9]
		s.region_enabled = v < 0.55
		s.region_rect = Rect2(1, 1, 1, 1)


func set_time(hour: float, night: float) -> void:
	_blink_fireflies(night)
	var dusk: float = game.SKY.dusk_at(hour)
	water_mat.set_shader_parameter("night", night)
	water_mat.set_shader_parameter("dusk", dusk)
	water_mat.set_shader_parameter("moon", smoothstep(0.55, 0.95, night) * (1.0 - smoothstep(0.4, 0.85, game.nature.cloud)))      # 阴天看不见月亮
	mist_mat.set_shader_parameter("strength", maxf(night, dusk * 0.7))
	mist_mat.set_shader_parameter("tint", Vector3(1.0, 0.80, 0.78).lerp(Vector3(0.62, 0.60, 0.92), night))
	if camera:
		# 水里的月亮跟着看的人走，和真的一样：人往左，它也往左；只是不离开湖心
		var c: Vector2 = camera.position
		water_mat.set_shader_parameter("moon_at", Vector2(clampf(c.x + 18.0, 600.0, 900.0), clampf(c.y - game.view.y * 0.30, 70.0, 330.0)).round())
	if game.party.afloat():                                               # 大年夜没有月亮，天留给烟花
		water_mat.set_shader_parameter("moon_at", Vector2(-900, -900))
	set_lamps(night)
	var warm: bool = game.nature.month in [5, 6, 7, 8, 9] and game.nature.drops < 0.1
	fireflies.emitting = night > 0.6 and warm
	fireflies.visible = night > 0.3 and warm


# --- 碰撞 ---------------------------------------------------------------------

func _build_collision() -> void:
	var bitmap := BitMap.new()
	bitmap.create_from_image_alpha(field_img, 0.5)
	var w: Array = layout["pier_walk"]
	var parts: Array = Array(bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, SIZE), 0.5))
	for walk in [Rect2(w[0], w[1], w[2], w[3]), far_shore.JETTY_WALK, far_shore.BRIDGE_WALK]:      # 能走的木板从水里挖掉
		var rest := []
		for outline in parts:
			for part in Geometry2D.clip_polygons(outline, rect_pts(walk)):
				if not Geometry2D.is_polygon_clockwise(part):
					rest.append(part)
		parts = rest
	for part in parts:
		body(part)
	for x in [466, 522]:                 # 栈桥上岸那头的两根木桩
		body(rect_pts(Rect2(x, 498, 12, 20)))
	world_edges()


func camera_target() -> Vector2:
	if fishing and fishing.busy() and fishing.state != fishing.State.CASTING:
		return game.hero.position.lerp(fishing.bob_at, 0.45) + Vector2(0, -10)
	if game.hero.seated:
		var v: Array = layout["seated_view"]
		return Vector2(minf(v[0], layout["bench"][0] + game.view.x * 0.13), v[1] - (95.0 if game.party.afloat() else 0.0))
	return game.hero.position + Vector2(0, -78 if game.party.loud() else -28)      # 湖上热闹的时候，抬头多看一点湖


func camera_speed() -> float:
	return 1.6 if game.hero.seated else 5.0


# --- 长椅：两个人一起坐下，过一会儿她会把头靠过来 ------------------------------

var seated_time := 0.0


## 录演示用：走到栈桥尽头，抛竿，咬钩就收，光点扫进亮区就按，看完结果卡再打开手账。
func fish_demo() -> void:
	game.hero.auto_path.assign([Vector2(500, 420), Vector2(500, 330)])
	while not game.hero.auto_path.is_empty():
		await get_tree().process_frame
	game.hero.facing = game.hero.Facing.UP
	await get_tree().create_timer(0.4).timeout
	fishing.start()
	while fishing.state != fishing.State.BITE:
		await get_tree().process_frame
	await get_tree().create_timer(0.35).timeout
	fishing._press()
	while fishing.state == fishing.State.REELING:
		var width: float = [0.24, 0.19, 0.15][fishing.fish]
		if absf(fishing.glint - fishing.zone) < width / 3.0:
			fishing._press()
			await get_tree().create_timer(0.3).timeout
		await get_tree().process_frame
	await get_tree().create_timer(2.2).timeout
	fishing._press()
	await get_tree().create_timer(0.6).timeout
	game.journal.open()


func at_pier_end() -> bool:
	var hp: Vector2 = game.hero.position
	var p: Dictionary = layout["pier"]
	return hp.x > p["x"] + 4 and hp.x < p["x"] + p["w"] - 4 and hp.y < p["y"] + 44


func near_bench() -> bool:
	var s: Array = layout["seat"]["stand"]
	return game.hero.position.distance_to(Vector2(s[0], s[1])) < 40.0


func sit_together() -> void:
	var s: Dictionary = layout["seat"]
	game.hero.sit(Vector2(s["hero"][0], s["hero"][1]))
	game.partner.join_seat(Vector2(s["partner"][0], s["partner"][1]), Vector2(s["stand"][0], s["stand"][1]))
	seated_time = 0.0


func stand_up() -> void:
	var s: Array = layout["seat"]["stand"]
	game.hero.stand(Vector2(s[0] - 14, s[1]))
	if game.partner.seated:
		game.partner.stand(Vector2(s[0] + 16, s[1] + 4))


func _process(delta: float) -> void:
	if not is_instance_valid(game) or game.hero == null or prompt == null:
		return
	update_camera(delta)
	check_exits()
	if fishing.get_parent() == null:
		fishing.game = game
		fishing.region = self
		add_child(fishing)
	if fishing.busy():
		prompt.visible = false
		return
	if at_pier_end():
		show_prompt(game.hero.position + Vector2(0, -78), true)
		return
	if game.hero.seated:
		seated_time += delta
		if seated_time > 4.0 and game.partner.seated and not game.partner.leaning:
			game.partner.leaning = true
			game.hero.leaning = true
		prompt.visible = false
	else:
		var b: Array = layout["bench"]
		if far_shore.near():
			show_prompt(far_shore.prompt_at(), not far_shore.man.bubble.visible and not far_shore.cook.bubble.visible)
		else:
			show_prompt(Vector2(b[0], b[1] - 60), near_bench())


func _unhandled_input(event: InputEvent) -> void:
	if fishing and fishing.busy():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]:
		if at_pier_end():
			fishing.start()
			get_viewport().set_input_as_handled()
		elif game.hero.seated:
			stand_up()
			get_viewport().set_input_as_handled()
		elif far_shore.near():
			far_shore.talk()
			get_viewport().set_input_as_handled()
		elif near_bench():
			sit_together()
			get_viewport().set_input_as_handled()


func ambience(night: float) -> Dictionary:
	var hp: Vector2 = game.hero.position
	if winter:
		return weather_sound({"amb_snow": 1.0, "amb_stream": clampf(1.0 - game.hero.position.distance_to(Vector2(layout["cascade"][0], layout["cascade"][1])) / 500.0, 0.05, 1.0) * 0.5})
	var near_stream := clampf(1.0 - hp.distance_to(Vector2(layout["cascade"][0], layout["cascade"][1])) / 500.0, 0.1, 1.0)
	return weather_sound({"amb_night": night, "amb_lake_day": 1.0 - night, "amb_stream": near_stream * 0.7})


## 她自己找事做的地方：站哪儿、朝哪边、什么动作、头上冒什么泡泡、待多久（秒）。
## 她一个人也会去坐一会儿。
func own_seat() -> Dictionary:
	var s: Dictionary = layout["seat"]
	return {"pos": Vector2(s["stand"][0] + 14, s["stand"][1] + 2), "face": 1, "pose": "sit", "seat": Vector2(s["partner"][0], s["partner"][1]), "stand": Vector2(s["stand"][0] + 14, s["stand"][1] + 4), "emote": "", "dur": randf_range(8.0, 16.0)}


func idle_spots(night: bool) -> Array:
	var S := func(x, y, face, pose, emote, dur): return {"pos": Vector2(x, y), "face": face, "pose": pose, "emote": emote, "dur": dur}
	if game.party.loud():
		return [S.call(640, 500, 1, "look", "sparkle", 8.0), S.call(836, 500, 1, "look", "heart", 8.0), S.call(600, 498, 1, "look", "sparkle", 8.0)]
	var out := [
		S.call(640, 500, 1, "look", "sparkle" if night else "", 3.2),      # 在岸边看水
		S.call(836, 500, 1, "look", "", 3.0),
		S.call(352, 576, 1, "bend", "flower", 2.6),                         # 蹲下闻花
		S.call(590, 648, 1, "bend", "flower", 2.6),
		S.call(862, 626, 1, "bend", "flower", 2.6),
		S.call(744, 626, 1, "reach", "sparkle", 2.8) if night and fireflies.emitting else null,     # 夜里伸手碰萤火虫
		S.call(812, 612, 1, "reach", "sparkle", 2.8) if night and fireflies.emitting else null,
		S.call(566, 522, 3, "look", "heart" if night else "", 2.6),          # 看灯笼
		S.call(1190, 178, 1, "look", "", 2.6),                               # 对岸：数数钉子上挂了几条鱼
		S.call(1090, 194, 3, "look", "sparkle" if night else "", 3.4),       # 小码头边上看水
		S.call(1190, 316, 3, "look", "", 2.8),                               # 桥头看溪水
	]
	if winter and game.nature.thaw < 17.0:
		out.append(S.call(698, 636, 2, "reach", "heart", 3.0))              # 给雪人正一正围巾
	return out.filter(func(s): return s != null and not (winter and s["emote"] == "flower"))      # 冬天没有花可闻
