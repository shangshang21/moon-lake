extends Node2D
## 新手村每一块地方的共同底子：读布局、按脚底摆精灵、碰撞、跟随镜头、
## 夜里会亮的灯、出口。具体的地方（月见湖、庭院……）继承它，只写自己特有的东西。
##
## layout.json 里和这里有关的字段：
##   size        世界大小
##   entries     {"从哪来": [x, y, 朝向]}，"default" 是第一次进来的位置
##   exits       [{"rect": [x, y, w, h], "to": "区域名", "entry": "在那边的入口名"}]

const WARM := Vector3(1.0, 0.66, 0.30)

const PROP := preload("res://village/shaders/prop.gdshader")
const GROUND := preload("res://village/shaders/ground.gdshader")
const RAINFALL := preload("res://village/shaders/rainfall.gdshader")
const RIM := preload("res://village/shaders/rim.tres")
const SUNLIGHT := preload("res://village/regions/sunlight.gd")
const FOOTPRINTS := preload("res://village/regions/footprints.gd")
const SNOWFALL := preload("res://village/shaders/snowfall.gdshader")

const SNOWMAN := ["snowman", "snowman_1", "snowman_2", "snowman_3"]
const SNOWMAN_LIMITS := [8.0, 17.0, 26.0]
const SNOW_LAMP := ["snow_lantern", "snow_lantern_1", "snow_lantern_2", "snow_lantern_3"]
const SNOW_LAMP_LIMITS := [7.0, 14.0, 20.0]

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
var winter := false                     # 冬天：树是光的、草是枯的，花都没了。有没有雪另说，看 game.nature
var nature_tex: Texture2D
var ground_tex: Texture2D
var soft: Array[Sprite2D] = []           # 花草：人走过去会被拨开
var standing: Array[Sprite2D] = []       # 立着的东西：都有影子，也都会倒在水洼里
var cloths: Array[Dictionary] = []                             # 撑起来的油布，影子单独画
var _sunlight: Node2D
var nature_img: Image                   # 每个像素的脾气，见 tools/art/nature.py
var ground_mat: ShaderMaterial
var _rainfall: ColorRect
var _trod: Image
var _trod_tex: ImageTexture
var _trod_clean := true
var _trod_round := 0
var outdoors := true
var _snowfall: ColorRect
var _melters: Array[Dictionary] = []    # 会化掉的东西：雪人、雪灯
var _cam_pos := Vector2.ZERO
var _leaving := false


func load_layout(path: String) -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(path))
	SIZE = Vector2i(layout["size"][0], layout["size"][1])
	winter = outdoors and game.nature.winter()
	game.nature.rebuild_snowman()
	bodies = Node2D.new()
	bodies.name = "Collision"
	if game.qa.has("solids"):           # 配合 --debug-collisions：把实的地方盖在画面最上面看
		bodies.z_index = 1500
	add_child(bodies)


# --- 摆设 ---------------------------------------------------------------------

func tex(name_key: String) -> Texture2D:
	# 先找本区域的图，找不到再用月见湖的通用摆设（树、灌木、石头……）
	var dirs := [art_dir, "res://village/art/moon_lake/", "res://village/art/yard/"]
	if winter:
		dirs = ["res://village/art/nature/bare/"] + dirs + ["res://village/art/snow/moon_lake/"]
	for dir in dirs:
		var path: String = dir + name_key + ".png"
		if ResourceLoader.exists(path):
			return load(path)
	return null


## 以“脚底中点”为锚放一个精灵；z 按脚底的 y 排序，人走到后面就被挡住。
func place(name_key: String, foot: Vector2, flip := false, z_offset := 0) -> Sprite2D:
	if name_key == "dog_sleep" or name_key == "dog_stand":      # 狗是活的，见 actors/dog.gd
		return null
	if winter:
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
	s.material = _coat(name_key, foot, t)
	add_child(s)
	if is_soft(name_key):
		if t.get_height() > 13 and not name_key.begins_with("lily"):
			soft.append(s)
	else:
		make_solid(name_key, s)
	if outdoors and not name_key.begins_with("lily") and t.get_height() > 13:
		standing.append(s)
	return s


## 一件会化掉的东西：limits[i] 是第 i 个样子撑到多少化雪量，names 比 limits 多一个（最后剩下的）。
func melter(names: Array, limits: Array, at: Vector2, glow := "", light := {}) -> void:
	var s := place(names[0], at)
	var g: Sprite2D = glass(glow, at + s.offset, int(at.y) + 1) if glow != "" else null
	_melters.append({"s": s, "names": names, "limits": limits, "at": at, "now": 0, "glow": glow, "g": g, "light": light, "power": light.get("power", 0.0)})


func _melt_things() -> void:
	for m in _melters:
		var i := 0
		while i < m["limits"].size() and game.nature.thaw >= m["limits"][i]:
			i += 1
		var s: Sprite2D = m["s"]
		var gone: bool = game.nature.thaw >= game.nature.GONE
		s.visible = not gone
		if not (m["light"] as Dictionary).is_empty():
			m["light"]["power"] = 0.0 if gone else m["power"]
		if m["g"]:
			m["g"].self_modulate.a = 0.0 if gone else 1.0
		if i == m["now"]:
			continue
		m["now"] = i
		var t := tex(m["names"][i])
		s.texture = t
		s.offset = Vector2(-floorf(t.get_width() / 2.0), -t.get_height())
		if m["g"]:
			m["g"].texture = tex(m["glow"] + ("_%d" % i if i else ""))
			m["g"].position = m["at"] + s.offset


## 给一件摆设配上“压着雪的那张图”。没有雪图的（狗、花盆边的小东西）就只有月光描边。
var _coats := {}


func snow_tex(name_key: String) -> Texture2D:
	for dir in [art_dir.replace("village/art/", "village/art/snow/"), "res://village/art/snow/moon_lake/", "res://village/art/snow/yard/"]:
		var path: String = dir + name_key + ".png"
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _coat(name_key: String, foot: Vector2, t: Texture2D) -> Material:
	if not outdoors or name_key.begins_with("dog") or name_key.begins_with("snow"):
		return RIM
	if _coats.has(name_key):
		return _coats[name_key]
	var m := ShaderMaterial.new()
	m.shader = PROP
	var white := snow_tex(name_key)
	if white and white != t and white.get_size() == t.get_size():
		m.set_shader_parameter("snow_tex", white)
		m.set_shader_parameter("has_snow", 1.0)
	m.set_shader_parameter("sunny", {"cottage": 1.12, "oak": 0.92, "bush_wide": 0.95}.get(name_key, 1.05))
	# 高的东西埋得少，贴地的小草小石头一下就没了
	m.set_shader_parameter("bury", 0.10 if t.get_height() > 80 else (0.22 if t.get_height() > 34 else 0.55))
	if name_key.begins_with("drift"):
		m.set_shader_parameter("need", 5.0)
		m.set_shader_parameter("bury", 0.0)
	m.set_shader_parameter("seed", float(hash(name_key) % 97))
	for k in BENDS:
		if name_key.begins_with(k):
			m.set_shader_parameter("bend", 1.0)
	_coats[name_key] = m
	return m


## 地面：把夏天的底、雪地、深雪和脾气图交给着色器。
func build_ground(sprite: Sprite2D) -> void:
	var id := art_dir.trim_suffix("/").get_file()
	var map: Texture2D = load("res://village/art/nature/%s.png" % id)
	nature_tex = map
	ground_tex = sprite.texture
	nature_img = map.get_image()
	ground_mat = ShaderMaterial.new()
	ground_mat.shader = GROUND
	ground_mat.set_shader_parameter("snow_tex", load("res://village/art/snow/%s/ground.png" % id))
	ground_mat.set_shader_parameter("deep_tex", load("res://village/art/nature/%s_deep.png" % id))
	ground_mat.set_shader_parameter("nature", map)
	ground_mat.set_shader_parameter("art_size", Vector2(SIZE))
	sprite.material = ground_mat
	var key := "trod_" + id                     # 踩过的地方记在 nature 上，出去转一圈回来还在
	if not game.nature.has_meta(key):
		game.nature.set_meta(key, Image.create(int(SIZE.x / 4.0), int(SIZE.y / 4.0), false, Image.FORMAT_RG8))
	_trod = game.nature.get_meta(key)
	_trod_clean = false
	_trod_round = int(game.nature.snowed / 32.0)
	_trod_tex = ImageTexture.create_from_image(_trod)
	ground_mat.set_shader_parameter("trod", _trod_tex)


## 在雪上踩了一脚：那一小块压实一点。走得多了，就成了一条路。
func tread(p: Vector2) -> void:
	var c := Vector2i((p / 4.0).floor())
	var stamp: float = fposmod(game.nature.snowed, 64.0) / 64.0
	for o in [[0, 0, 0.22], [-1, 0, 0.13], [1, 0, 0.13], [0, -1, 0.08], [0, 1, 0.08]]:
		var q: Vector2i = c + Vector2i(o[0], o[1])
		if q.x < 0 or q.y < 0 or q.x >= _trod.get_width() or q.y >= _trod.get_height():
			continue
		var was := _trod.get_pixelv(q)
		var left := was.r * (1.0 - clampf(fposmod(game.nature.snowed - was.g * 64.0 + 0.3, 64.0) / 5.0, 0.0, 1.0))
		_trod.set_pixelv(q, Color(minf(1.0, left + float(o[2])), stamp, 0))
	_trod_tex.update(_trod)
	_trod_clean = false


func snow_depth(p: Vector2) -> float:
	if nature_img == null:
		return 0.0
	var c := nature_img.get_pixel(clampi(int(p.x), 0, SIZE.x - 1), clampi(int(p.y), 0, SIZE.y - 1))
	return game.nature.depth(c.r, c.g)


## 小花小草在雪天换成别的：有的只剩一撮干草，有的成了一个小雪包，大多数埋在雪底下。
const BURIED := ["daisy", "primrose", "buttercup", "lupin", "forget", "clover", "tiny_white", "tiny_yellow", "mush_red", "mush_brown", "tuft_0", "tuft_1", "tuft_2", "picnic", "flowerbush"]


func _winter(name_key: String, foot: Vector2) -> String:
	if name_key.begins_with("lily"):
		return ""
	if not name_key in BURIED:
		return name_key
	var h := int(foot.x * 7.0 + foot.y * 13.0) % 20
	if name_key.begins_with("t") or name_key == "clover":
		return "drygrass" if h < 3 else ""
	return ["drygrass", "drygrass", "drygrass", "seedling", "seedling", "drift_small", "drift_small", "drift_wide"][h] if h < 8 else ""


## 脚下是不是雪：小路、栈桥这些地方由各处自己排除。
func on_snow(p: Vector2) -> bool:
	return outdoors and snow_depth(p) > 0.35


## 脚下是不是烂泥：地湿透了，雪又没了。
func on_mud(p: Vector2) -> bool:
	return outdoors and game.nature.wet > 0.6 and nature_img != null and p.y > 300.0


func _build_snow() -> void:
	if not outdoors:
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
	_rainfall = ColorRect.new()
	_rainfall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rainfall.z_index = 1901
	var r := ShaderMaterial.new()
	r.shader = RAINFALL
	_rainfall.material = r
	add_child(_rainfall)
	if ground_mat:
		_sunlight = SUNLIGHT.new()
		_sunlight.region = self
		add_child(_sunlight)
		_sunlight.build()


## 雪化光了，或者又积了厚厚一层：踩出来的旧路擦掉，免得以后冒出来。
func _wipe_trod() -> void:
	var turn := int(game.nature.snowed / 32.0)
	if not _trod_clean and (game.nature.fallen + game.nature.fresh <= 0.0 or turn != _trod_round):
		_trod.fill(Color(0, 0, 0))
		_trod_tex.update(_trod)
		_trod_clean = true
	_trod_round = turn


func _move_snow() -> void:
	if _snowfall == null:
		return
	if _trod:
		_wipe_trod()
	_melt_things()
	var at: Vector2 = camera.position - (game.view / 2.0).floor()
	_snowfall.position = at
	_snowfall.size = game.view
	var m := _snowfall.material as ShaderMaterial
	m.set_shader_parameter("view", game.view)
	m.set_shader_parameter("origin", at)
	var night: float = game.SKY.night_at(game.clock.hour)
	m.set_shader_parameter("night", night)
	m.set_shader_parameter("amount", clampf(game.nature.flakes / 1.6, 0.0, 1.0))
	m.set_shader_parameter("wind", game.nature.wind)
	_snowfall.visible = game.nature.flakes > 0.03
	_rainfall.visible = game.nature.drops > 0.02
	_rainfall.position = at
	_rainfall.size = game.view
	var r := _rainfall.material as ShaderMaterial
	r.set_shader_parameter("view", game.view)
	r.set_shader_parameter("origin", at)
	r.set_shader_parameter("night", night)
	r.set_shader_parameter("wind", game.nature.wind)
	if _sunlight:
		_sunlight.update(Rect2(at, game.view), night)
	if ground_mat:
		var l: Array = game.nature.light()
		ground_mat.set_shader_parameter("sun", l[0])
		ground_mat.set_shader_parameter("direct", l[1])
		ground_mat.set_shader_parameter("night", night)
		ground_mat.set_shader_parameter("dusk", game.SKY.dusk_at(game.clock.hour))


## 环境声再过一遍天气：雨声大小跟着雨走，雨停了还在滴；刮风有风声；雪积厚了，四周都静下来。
func weather_sound(levels: Dictionary) -> Dictionary:
	var n: Node = game.nature
	var calm: float = 1.0 - clampf(n.drops * 1.6, 0.0, 0.85)          # 下雨的时候虫和鸟都躲起来
	var hush: float = lerpf(1.0, 0.5, smoothstep(4.0, 12.0, n.snow_average()))
	for k in levels:
		levels[k] *= hush * (1.0 if k == "amb_stream" else calm)
	levels["amb_rain"] = smoothstep(0.03, 0.45, n.drops) * (1.0 - 0.6 * smoothstep(0.6, 0.95, n.drops))
	levels["amb_storm"] = smoothstep(0.55, 0.95, n.drops)
	levels["amb_drip"] = smoothstep(0.45, 0.85, maxf(n.wet, minf(n.melt_rate, 1.0))) * (1.0 - smoothstep(0.02, 0.15, n.drops)) * (0.0 if n.frozen > 0.6 else 0.8)
	levels["amb_wind"] = smoothstep(0.45, 0.95, n.wind)
	return levels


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

## 能从身上走过去的只有这些花草，别的摆设一律是实的。以后加新东西，不用记得给它写墙。
const SOFT := ["tuft", "clover", "tiny", "lupin", "daisy", "primrose", "buttercup", "forget", "tallgrass", "fern", "mush", "drygrass", "seedling", "drift", "lily", "reeds", "wall_", "dried", "scarf"]
## 花草里能被拨开、会被风吹弯的
const BENDS := ["tuft", "clover", "tiny", "lupin", "daisy", "primrose", "buttercup", "forget", "tallgrass", "fern", "drygrass", "seedling", "reeds"]
var solids: Array[Dictionary] = []        # {name, sprite, base}：base 是它脚底下占的那一块，自检也用它


static func is_soft(name_key: String) -> bool:
	for k in SOFT:
		if name_key.begins_with(k):
			return true
	return false


## 从图里量：最底下几排不透明的格子有多宽，就占多宽；越高的东西，脚底下占得越深。
static var _bases := {}


func base_of(name_key: String, t: Texture2D) -> Rect2:
	if _bases.has(name_key):
		return _bases[name_key]
	var img := t.get_image()
	var w := img.get_width()
	var h := img.get_height()
	var rows := clampi(int(h * 0.14), 3, 9)
	var x0 := w
	var x1 := -1
	for y in range(h - rows, h):
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
	if x1 < 0:
		return Rect2()
	var deep := clampf(h * 0.22, 5.0, 13.0)
	var r := Rect2(x0 - floorf(w / 2.0), -deep, x1 - x0 + 1, deep)
	_bases[name_key] = r
	return r


func make_solid(name_key: String, s: Sprite2D) -> void:
	var r := base_of(name_key, s.texture)
	if r.size.x < 2.0:
		return
	if s.flip_h:
		r.position.x = -r.end.x
	r.position += s.position
	# 四角磨圆：贴着走的时候能滑过去，不会挂住
	var c := minf(4.0, minf(r.size.x, r.size.y) * 0.4)
	body(PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x - c, r.position.y), Vector2(r.end.x, r.position.y + c), Vector2(r.end.x, r.end.y - c), r.end - Vector2(c, 0), Vector2(r.position.x + c, r.end.y), Vector2(r.position.x, r.end.y - c), Vector2(r.position.x, r.position.y + c)]))
	solids.append({"name": name_key, "sprite": s, "base": r})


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


# --- 认路 ---------------------------------------------------------------------
## 她和狗要自己走去别处，得绕得开东西：把这块地方打成 10 像素一格，哪儿能站先量好，再找最短的走法。

const STEP := 10.0
var _grid: AStarGrid2D


## 这儿站不站得下。mask 1 只看东西和墙，3 连人也算。
func roomy(p: Vector2, mask := 1, size := Vector2(30, 10)) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = size
	q.shape = r
	q.transform = Transform2D(0.0, p + Vector2(0, -4))
	q.collision_mask = mask
	q.exclude = [game.hero.get_rid()] if mask == 1 else []
	return Rect2(Vector2.ZERO, SIZE).has_point(p) and get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func open_between(a: Vector2, b: Vector2) -> bool:
	for off in [Vector2(-9, -3), Vector2(9, -3), Vector2(0, -7), Vector2(0, -1)]:
		var q := PhysicsRayQueryParameters2D.create(a + off, b + off, 1, [game.hero.get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
			return false
	return true


func find_way(from: Vector2, to: Vector2, crowd: Array, careful := false) -> Array:
	if not careful and open_between(from, to):
		return [to]
	if _grid == null:
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(Vector2i.ZERO, Vector2i((Vector2(SIZE) / STEP).ceil()))
		_grid.cell_size = Vector2(STEP, STEP)
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for y in _grid.region.size.y:
			for x in _grid.region.size.x:
				if not roomy(Vector2(x, y) * STEP, 1, Vector2(22, 9)):
					_grid.set_point_solid(Vector2i(x, y))
	var a := _open_cell(from)
	var b := _open_cell(to)
	if a.x < 0 or b.x < 0:
		return []
	var heavy: Array = []                 # 人站着的地方也绕开，别硬挤
	for who in crowd:
		var c := Vector2i((who.position / STEP).round())
		for y in range(-1, 2):
			for x in range(-3, 4):
				var q := c + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and who.position.distance_to(to) > 40.0:
					_grid.set_point_weight_scale(q, 25.0)
					heavy.append(q)
	var out: Array = Array(_grid.get_point_path(a, b))
	for q in heavy:
		_grid.set_point_weight_scale(q, 1.0)
	if out.is_empty():
		return []
	while not careful and out.size() > 2 and open_between(from, out[1]):     # 头几步能抄直的就抄直的
		out.pop_front()
	if open_between(out[-1], to):
		out.append(to)
	return out


func _open_cell(p: Vector2) -> Vector2i:
	var c := Vector2i((p / STEP).round())
	for r in 4:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _grid.is_in_boundsv(q) and not _grid.is_point_solid(q):
					return q
	return Vector2i(-1, -1)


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


## 人和狗走过花草：告诉着色器他们在哪儿，草往两边倒；新碰到一丛，就沙沙响一声。
var _brushed: Sprite2D
var _rustle_t := 0.0


func _brush(delta: float) -> void:
	var r := RenderingServer
	r.global_shader_parameter_set("walker_a", game.hero.position)
	r.global_shader_parameter_set("walker_b", game.partner.position)
	r.global_shader_parameter_set("walker_c", game.dog.position)
	_rustle_t -= delta
	if _rustle_t > 0.0 or game.hero.heading == Vector2.ZERO:
		return
	for s in soft:
		var d: Vector2 = s.position - game.hero.position
		if s != _brushed and absf(d.x) < 11.0 and absf(d.y) < 6.0 and snow_depth(s.position) < 4.0:
			_brushed = s
			_rustle_t = 0.22
			game.sfx("rustle_%d" % (randi() % 3), -8.0, 0.14)
			return


func update_camera(delta: float) -> void:
	_part_leaves(delta)
	_brush(delta)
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
	game.partner.follow_in(Vector2(e[0], e[1]), Vector2(e[0], e[1]) + behind, face, from == "")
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
