extends Node2D
## 新手村每一块地方的共同底子：读布局、按脚底摆精灵、碰撞、跟随镜头、
## 夜里会亮的灯、出口。具体的地方（月见湖、庭院……）继承它，只写自己特有的东西。
##
## layout.json 里和这里有关的字段：
##   size        世界大小
##   entries     {"从哪来": [x, y, 朝向]}，"default" 是第一次进来的位置
##   exits       [{"rect": [x, y, w, h], "to": "区域名", "entry": "在那边的入口名"}]

const LAMP_SHADER := preload("res://village/shaders/lamp_glow.gdshader")

var game: Node
var layout: Dictionary
var SIZE := Vector2i(1280, 720)
var art_dir := ""
var bodies: Node2D
var camera: Camera2D
var prompt: Sprite2D
var lamp_mats: Array[ShaderMaterial] = []
var lamp_glass: Array[CanvasItem] = []
var _cam_pos := Vector2.ZERO
var _leaving := false


func load_layout(path: String) -> void:
	layout = JSON.parse_string(FileAccess.get_file_as_string(path))
	SIZE = Vector2i(layout["size"][0], layout["size"][1])
	bodies = Node2D.new()
	bodies.name = "Collision"
	add_child(bodies)


# --- 摆设 ---------------------------------------------------------------------

func tex(name_key: String) -> Texture2D:
	# 先找本区域的图，找不到再用月见湖的通用摆设（树、灌木、石头……）
	for dir in [art_dir, "res://village/art/moon_lake/"]:
		var path: String = dir + name_key + ".png"
		if ResourceLoader.exists(path):
			return load(path)
	return null


## 以“脚底中点”为锚放一个精灵；z 按脚底的 y 排序，人走到后面就被挡住。
func place(name_key: String, foot: Vector2, flip := false, z_offset := 0) -> Sprite2D:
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
	add_child(s)
	return s


func unshaded() -> CanvasItemMaterial:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	return m


## 一盏夜里会亮的灯：地上一圈暖光（只改色相），加一块不受夜色压暗的发光贴图。
func lamp(glow_at: Vector2, glass_name: String, glass_at: Vector2, glass_z: int, size := Vector2i(230, 170)) -> void:
	var glow := Sprite2D.new()
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	glow.texture = ImageTexture.create_from_image(img)
	glow.position = glow_at
	glow.z_index = 900
	var gm := ShaderMaterial.new()
	gm.shader = LAMP_SHADER
	glow.material = gm
	add_child(glow)
	lamp_mats.append(gm)
	var t := tex(glass_name) if glass_name != "" else null
	if t:
		var glass := Sprite2D.new()
		glass.texture = t
		glass.centered = false
		glass.position = glass_at
		glass.z_index = glass_z
		glass.material = unshaded()
		add_child(glass)
		lamp_glass.append(glass)


func set_lamps(night: float) -> void:
	var lamp_level := clampf(night * 1.6 - 0.3, 0.0, 1.0)
	for m in lamp_mats:
		m.set_shader_parameter("strength", lamp_level)
	for g in lamp_glass:
		g.visible = lamp_level > 0.05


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
	return Vector2(clampf(p.x, 320, SIZE.x - 320), clampf(p.y, 180, SIZE.y - 180))


func camera_speed() -> float:
	return 5.0


func update_camera(delta: float) -> void:
	_cam_pos = _cam_pos.lerp(_clamp_view(camera_target()), 1.0 - exp(-delta * camera_speed()))
	camera.position = _cam_pos.round()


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
	snap_camera()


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
