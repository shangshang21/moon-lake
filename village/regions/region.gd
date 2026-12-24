extends Node2D
## 新手村每一块地方的共同底子：读布局、按脚底摆精灵、碰撞、跟随镜头、
## 夜里会亮的灯、出口。具体的地方（月见湖、庭院……）继承它，只写自己特有的东西。
##
## layout.json 里和这里有关的字段：
##   size        世界大小
##   entries     {"从哪来": [x, y, 朝向]}，"default" 是第一次进来的位置
##   exits       [{"rect": [x, y, w, h], "to": "区域名", "entry": "在那边的入口名"}]

const WARM := Vector3(1.0, 0.66, 0.30)

const RIM := preload("res://village/shaders/rim.tres")
const FOOTPRINTS := preload("res://village/regions/footprints.gd")
const SNOWFALL := preload("res://village/shaders/snowfall.gdshader")

var game: Node
var layout: Dictionary
var SIZE := Vector2i(1280, 720)
var art_dir := ""
var bodies: Node2D
var camera: Camera2D
var prompt: Sprite2D
var lamps: Array[Dictionary] = []      # {at, radius, power, hue, on}：交给 boot 的灯光层去画
var lamp_level := 0.0
var lamp_glass: Array[CanvasItem] = []
var see_through: Array[Sprite2D] = []   # 会挡住人的大树：人走到后面就变淡
var fireflies: CPUParticles2D
var snow := false                       # 今天下不下雪；下的话，摆设先去 art/snow 里找冬天那一版
var outdoors := true
var _snowfall: ColorRect
var _cam_pos := Vector2.ZERO
var _leaving := false


func load_layout(path: String) -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(path))
	SIZE = Vector2i(layout["size"][0], layout["size"][1])
	snow = outdoors and game.snowy
	bodies = Node2D.new()
	bodies.name = "Collision"
	add_child(bodies)


# --- 摆设 ---------------------------------------------------------------------

func tex(name_key: String) -> Texture2D:
	# 先找本区域的图，找不到再用月见湖的通用摆设（树、灌木、石头……）
	var dirs := [art_dir, "res://village/art/moon_lake/"]
	if snow:
		dirs = [art_dir.replace("village/art/", "village/art/snow/"), "res://village/art/snow/moon_lake/"] + dirs
	for dir in dirs:
		var path: String = dir + name_key + ".png"
		if ResourceLoader.exists(path):
			return load(path)
	return null


## 以“脚底中点”为锚放一个精灵；z 按脚底的 y 排序，人走到后面就被挡住。
func place(name_key: String, foot: Vector2, flip := false, z_offset := 0) -> Sprite2D:
	if snow:
		if name_key == "dog_sleep":
			foot = Vector2(664, 582)
		name_key = _winter(name_key, foot)
		if name_key == "":
			return null
	var t := tex(name_key)
	if t == null:
		return null
	var s := Sprite2D.new()
	s.name = name_key
	s.texture = t
	s.centered = false
	s.flip_h = flip
	s.offset = Vector2(-floorf(t.get_width() / 2.0), -t.get_height())
	s.position = foot
	s.z_index = int(foot.y) + z_offset
	s.material = RIM
	add_child(s)
	return s


## 小花小草在雪天换成别的：有的只剩一撮干草，有的成了一个小雪包，大多数埋在雪底下。
const BURIED := ["daisy", "primrose", "buttercup", "lupin", "forget", "clover", "tiny_white", "tiny_yellow", "mush_red", "mush_brown", "tuft_0", "tuft_1", "tuft_2", "picnic", "flowerbush"]


func _winter(name_key: String, foot: Vector2) -> String:
	if name_key.begins_with("lily"):
		return ""
	if name_key == "dog_sleep":          # 下雪天狗可不睡外头，它要玩
		return "dog_stand"
	if not name_key in BURIED:
		return name_key
	var h := int(foot.x * 7.0 + foot.y * 13.0) % 20
	if name_key.begins_with("t") or name_key == "clover":
		return "drygrass" if h < 3 else ""
	return ["drygrass", "drygrass", "drygrass", "seedling", "seedling", "drift_small", "drift_small", "drift_wide"][h] if h < 8 else ""


## 脚下是不是雪：小路、栈桥这些地方由各处自己排除。
func on_snow(_p: Vector2) -> bool:
	return snow


func _build_snow() -> void:
	if not snow:
		return
	var f := FOOTPRINTS.new()
	f.region = self
	add_child(f)
	_snowfall = ColorRect.new()
	_snowfall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_snowfall.z_index = 1900
	var m := ShaderMaterial.new()
	m.shader = SNOWFALL
	_snowfall.material = m
	add_child(_snowfall)


func _move_snow() -> void:
	if _snowfall == null:
		return
	var at: Vector2 = camera.position - (game.view / 2.0).floor()
	_snowfall.position = at
	_snowfall.size = game.view
	var m := _snowfall.material as ShaderMaterial
	m.set_shader_parameter("view", game.view)
	m.set_shader_parameter("origin", at)
	m.set_shader_parameter("night", game.SKY.night_at(game.clock.hour))


func unshaded() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m


## 一盏夜里会亮的灯：登记一圈光（由最上面的灯光层照到画面上），再加一块自己发亮的贴图。
func lamp(at: Vector2, radius: float, power := 1.0, hue := WARM) -> Dictionary:
	var l := {"at": at, "radius": radius, "power": power, "hue": hue, "flicker": 1.0}
	lamps.append(l)
	return l


func glass(name_key: String, at: Vector2, z: int, flip := false) -> Sprite2D:
	var t := tex(name_key)
	if t == null:
		return null
	var g := Sprite2D.new()
	g.texture = t
	g.centered = false
	g.flip_h = flip
	g.position = at
	g.z_index = z
	g.material = unshaded()
	add_child(g)
	lamp_glass.append(g)
	return g


func set_lamps(night: float) -> void:
	lamp_level = clampf(night * 1.6 - 0.3, 0.0, 1.0)
	for g in lamp_glass:
		g.visible = lamp_level > 0.05
		g.modulate.a = lamp_level


# --- 萤火虫 -------------------------------------------------------------------

func _build_fireflies() -> void:
	fireflies = CPUParticles2D.new()
	var img := Image.create(9, 9, false, Image.FORMAT_RGBA8)       # 中间一点亮，外面一圈很淡的光
	for y in range(9):
		for x in range(9):
			var r := Vector2(x - 4, y - 4).length()
			img.set_pixel(x, y, Color("fff3b0") if r < 0.5 else (Color(0.95, 0.90, 0.40, 0.55) if r < 1.2 else Color(0.80, 0.88, 0.35, 0.20 if r < 2.6 else (0.08 if r < 4.2 else 0.0))))
	fireflies.texture = ImageTexture.create_from_image(img)
	fireflies.amount = 46
	fireflies.lifetime = 8.0
	fireflies.preprocess = 8.0
	fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fireflies.position = Vector2(640, 470)
	fireflies.emission_rect_extents = Vector2(560, 120)
	fireflies.gravity = Vector2.ZERO
	fireflies.spread = 180.0
	fireflies.initial_velocity_min = 1.5
	fireflies.initial_velocity_max = 5.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.2, Color(1, 1, 1, 1))
	ramp.add_point(0.45, Color(1, 1, 1, 0))
	ramp.add_point(0.6, Color(1, 1, 1, 1))
	ramp.add_point(0.85, Color(1, 1, 1, 1))
	fireflies.color_ramp = ramp
	var un := CanvasItemMaterial.new()
	un.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	un.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	fireflies.material = un
	fireflies.z_index = 800
	add_child(fireflies)


# --- 碰撞 ---------------------------------------------------------------------

func rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func ellipse_pts(c: Vector2, radii: Vector2) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(14):
		pts.append(c + Vector2.RIGHT.rotated(TAU * i / 14.0) * radii)
	return pts


func body(points: PackedVector2Array) -> void:
	var b := StaticBody2D.new()
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	b.add_child(shape)
	bodies.add_child(b)


func world_edges() -> void:
	for e in [Rect2(-20, -20, SIZE.x + 40, 20), Rect2(-20, 0, 20, SIZE.y), Rect2(SIZE.x, 0, 20, SIZE.y), Rect2(-20, SIZE.y, SIZE.x + 40, 20)]:
		body(rect_pts(e))


# --- 镜头 -----------------------------------------------------------------------

func camera_target() -> Vector2:
	return game.hero.position + Vector2(0, -28)


func snap_camera() -> void:
	_cam_pos = _clamp_view(camera_target())
	camera.position = _cam_pos.round()


func _clamp_view(p: Vector2) -> Vector2:
	var h: Vector2 = (game.view / 2.0).floor()
	# 地方比镜头还小（小屋里）就居中，四周留黑
	return Vector2(
		clampf(p.x, h.x, SIZE.x - h.x) if SIZE.x > h.x * 2.0 else SIZE.x / 2.0,
		clampf(p.y, h.y, SIZE.y - h.y) if SIZE.y > h.y * 2.0 else SIZE.y / 2.0)


func camera_speed() -> float:
	return 5.0


## 人走到大树后面，树就淡下去，看得见人在哪儿。
func _part_leaves(delta: float) -> void:
	var hp: Vector2 = game.hero.position
	for s in see_through:
		var size: Vector2 = s.texture.get_size()
		var crown := Rect2(s.position + s.offset, size * Vector2(1.0, 0.86)).grow(-6.0)
		var hidden := hp.y < s.position.y and crown.intersects(Rect2(hp + Vector2(-12, -62), Vector2(24, 60)))
		s.modulate.a = move_toward(s.modulate.a, 0.42 if hidden else 1.0, delta * 3.0)


func update_camera(delta: float) -> void:
	_part_leaves(delta)
	_cam_pos = _cam_pos.lerp(_clamp_view(camera_target()), 1.0 - exp(-delta * camera_speed()))
	camera.position = _cam_pos.round()
	_move_snow()


# --- 进出 -----------------------------------------------------------------------

func enter(from: String) -> void:
	camera = Camera2D.new()
	camera.name = "Camera"
	add_child(camera)
	camera.make_current()
	var entries: Dictionary = layout.get("entries", {})
	var e: Array = entries.get(from, entries.get("default", [SIZE.x / 2, SIZE.y / 2, 0]))
	var face: int = int(e[2]) if e.size() > 2 else 0
	game.hero.stand(Vector2(e[0], e[1]))
	game.hero.facing = face
	var behind := Vector2(-26, 10) if face == 1 else (Vector2(-26, -10) if face == 0 else Vector2(-24, 4))
	game.partner.stand(Vector2(e[0], e[1]) + behind)
	game.partner.facing = face
	(game.hero.get("_trail") as Array).clear()
	prompt = Sprite2D.new()
	prompt.texture = load("res://village/art/ui/key_e.png")
	prompt.z_index = 2000
	prompt.visible = false
	prompt.material = unshaded()
	add_child(prompt)
	_build_snow()
	snap_camera()
	_move_snow()


func show_prompt(at: Vector2, on: bool) -> void:
	prompt.visible = on
	prompt.position = at + Vector2(0, 1 if int(Time.get_ticks_msec() / 400) % 2 == 0 else 0)


func check_exits() -> void:
	if _leaving or game.hero.seated:
		return
	for x in layout.get("exits", []):
		var r := Rect2(x["rect"][0], x["rect"][1], x["rect"][2], x["rect"][3])
		if r.has_point(game.hero.position):
			_leaving = true
			game.travel(String(x["to"]), String(x["entry"]))
			return
