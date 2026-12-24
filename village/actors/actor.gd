extends CharacterBody2D
## 新手村里的人。风由玩家操作；月跟在后面走，坐下时一起坐。
## 精灵表格式见 tools/art/actors.py：64×80 一格，6 列 8 行，脚底在 (32, 78)。

enum Facing { DOWN, UP, RIGHT, LEFT }

const CELL := Vector2i(64, 80)
const FOOT := Vector2(-32, -78)
const WALK_FPS := 7.0
const SPEED := 92.0

@export var sheet_name := "hero"
var controlled := false
var leader: CharacterBody2D
var facing := Facing.DOWN
var heading := Vector2.ZERO               # 这一刻想往哪边走（走不动也算）：狗靠它知道该让路
var seated := false
var leaning := false
var sprite: Sprite2D
var shadow: Sprite2D
var _anim_t := 0.0
var _trail: Array[Vector2] = []
var _moving := false
var auto_path: Array[Vector2] = []
var _lean_t := 0.0
var _last_step_frame := -1
var _step_k := 0
var frozen := false
var _work_t := 0.0
var _work_kind := ""                  # 钓鱼、看卡片的时候站着不动   # 演示和过场用：按顺序走到这些点
## 她自己找事做：主角站着不动一会儿，她就去附近做点小事（闻花、摸狗、看水、哼着歌晾衣服），
## 他走远了，她做完手里的事再跟上来。地点由各区域的 idle_spots() 给。
var errand := {}
var _errand_t := 0.0
var _stuck_t := 0.0
var _last_spot := Vector2.INF
var emote: Sprite2D
const EMOTES := ["heart", "note", "flower", "sparkle"]


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(14, 6)
	shape.shape = rect
	shape.position = Vector2(0, -3)
	add_child(shape)
	collision_layer = 2 if not controlled else 1
	collision_mask = 1 | 4                # 4 是狗
	shadow = Sprite2D.new()
	shadow.texture = _shadow_texture()
	shadow.centered = false
	shadow.offset = Vector2(-13, -5)
	shadow.z_index = -1
	shadow.z_as_relative = true
	add_child(shadow)
	sprite = Sprite2D.new()
	sprite.texture = load("res://village/art/actors/%s.png" % sheet_name)
	sprite.region_enabled = true
	sprite.centered = false
	sprite.offset = FOOT
	sprite.material = load("res://village/shaders/rim.tres")
	add_child(sprite)
	_set_frame(3, 0)
	emote = Sprite2D.new()
	emote.texture = load("res://village/art/ui/emotes.png")
	emote.region_enabled = true
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED        # 夜里泡泡也看得清
	emote.material = plain
	emote.centered = false
	emote.position = Vector2(-10, -88)
	emote.z_index = 300
	emote.visible = false
	add_child(emote)


static func _shadow_texture() -> ImageTexture:
	# 脚下的影子：两档浓淡的蓝紫色椭圆，中间深、边上浅。
	var img := Image.create(26, 9, false, Image.FORMAT_RGBA8)
	for y in range(9):
		for x in range(26):
			var r := Vector2((x - 12.5) / 13.0, (y - 4.0) / 4.5).length()
			if r <= 1.0:
				img.set_pixel(x, y, Color(0.10, 0.10, 0.27, 0.46 if r < 0.74 else 0.24))
	return ImageTexture.create_from_image(img)


func _set_frame(row: int, col: int, flip := false) -> void:
	sprite.region_rect = Rect2(col * CELL.x, row * CELL.y, CELL.x, CELL.y)
	sprite.flip_h = flip


func _physics_process(delta: float) -> void:
	heading = Vector2.ZERO
	if _late != 0.0:
		_enter_late(delta)
		return
	if not controlled and is_instance_valid(leader):
		_think(delta)
	if seated:
		velocity = Vector2.ZERO
		_animate(delta, Vector2.ZERO)
		return
	var dir := Vector2.ZERO
	if not auto_path.is_empty():
		var d := auto_path[0] - position
		if d.length() < 1.5:
			auto_path.pop_front()
		else:
			dir = d
	elif controlled and frozen:
		dir = Vector2.ZERO
	elif controlled:
		dir.x = float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
		dir.y = float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
		var g := get_tree().current_scene
		if g and g.get("touch_dir") != null:
			dir += g.touch_dir
		if get_tree().root.has_meta("ui_open") and get_tree().root.get_meta("ui_open"):
			dir = Vector2.ZERO
	elif not errand.is_empty():
		dir = Vector2.ZERO
	elif is_instance_valid(leader):
		dir = _follow()
	var speed := SPEED * (0.66 if not errand.is_empty() else (_hurry if not controlled and not auto_path.is_empty() else 1.0))   # 去做小事时慢慢走
	heading = dir.normalized()
	velocity = dir.normalized() * speed if dir != Vector2.ZERO else Vector2.ZERO
	move_and_slide()
	z_index = int(position.y)
	_animate(delta, dir)
	if (controlled or not auto_path.is_empty()) and dir != Vector2.ZERO:
		_trail.append(position)
		if _trail.size() > 120:
			_trail.pop_front()


## 她有自己的日子：陪他走一段，然后想去哪儿就去哪儿。他走远了，她把手上的事做完再来；
## 有时候慢悠悠地来，有时候跑两步。他要是停在那儿不走，她也不会杵在旁边。
var company := 8.0                     # 还想陪他走多久（秒），用完了就去忙自己的
var _calls := 0.0                      # 他走远多久了
var _look := 0.0
var _hurry := 1.0
var _late := 0.0                       # 他先进门了，她还要过多久才跟进来
var _door := Vector2.ZERO
var _beside := Vector2.ZERO
var _seat_wait := false                # 正走过去要和他一起坐下
const FAR := 235.0


func _think(delta: float) -> void:
	var game := get_tree().current_scene
	if game == null or not is_instance_valid(game.region) or _late > 0.0:
		return
	if get_tree().root.has_meta("ui_open") and get_tree().root.get_meta("ui_open"):
		return
	var gap := position.distance_to(leader.position)
	if _seat_wait:
		if auto_path.is_empty():
			_seat_wait = false
			if leader.seated:
				sit(_beside)
		return
	if leader.seated:
		return
	if not errand.is_empty():
		_calls = _calls + delta if gap > FAR else 0.0
		if errand["state"] == "go":
			_stuck_t = _stuck_t + delta if not auto_path.is_empty() and get_real_velocity().length() < 8.0 else 0.0
			if _stuck_t > 0.8 or _calls > 1.5:      # 走不过去，或者他已经走没影了：算了
				_finish(gap)
			elif auto_path.is_empty():
				_begin(game)
			return
		_errand_t -= delta
		if _errand_t <= 0.0 or _calls > errand["patience"]:
			_finish(gap)
		return
	if not auto_path.is_empty():              # 正往他那儿走
		_stuck_t = _stuck_t + delta if get_real_velocity().length() < 8.0 else 0.0
		if _stuck_t > 0.8 or gap < 40.0 or auto_path[-1].distance_to(leader.position) > 90.0:
			auto_path.clear()
			_stuck_t = 0.0
		return
	company -= delta * (1.0 if leader.heading != Vector2.ZERO else 2.4)
	if company <= 0.0 and gap < FAR:
		_start_errand(game)
		company = randf_range(4.0, 9.0) if errand.is_empty() else randf_range(7.0, 20.0)
	elif gap > (90.0 if leader.heading != Vector2.ZERO else 170.0):
		_come(game, gap)
	elif leader.heading == Vector2.ZERO:       # 两个人都站着：东张西望，看看他，看看狗
		_look -= delta
		if _look <= 0.0:
			_look = randf_range(1.6, 4.5)
			var to: Vector2 = (leader.position if randf() < 0.5 else (game.dog.position if randf() < 0.6 else position + Vector2.from_angle(randf() * TAU))) - position
			facing = (Facing.RIGHT if to.x > 0 else Facing.LEFT) if absf(to.x) > absf(to.y) else (Facing.DOWN if to.y > 0 else Facing.UP)


func _come(game: Node, gap: float) -> void:
	var side := Vector2(28.0 if position.x > leader.position.x else -28.0, randf_range(-4.0, 8.0))
	var way: Array = game.region.find_way(position, leader.position + side, [], false)
	if way.is_empty():
		way = game.region.find_way(position, leader.position, [], false)
	_hurry = 1.28 if gap > 200.0 else 1.05
	_stuck_t = 0.0
	auto_path.assign(way)


func _finish(gap: float) -> void:
	var sat := seated
	var back: Vector2 = errand.get("stand", position)
	cancel_errand()
	if sat:
		stand(back)
	_calls = 0.0
	if gap > 170.0:
		_come(get_tree().current_scene, gap)
	elif randf() < 0.55:                         # 不急着回去，顺路再逛一处
		company = randf_range(0.4, 2.0)


func _begin(game: Node) -> void:
	errand["state"] = "do"
	facing = errand["face"]
	_errand_t = float(errand["dur"])
	match String(errand["pose"]):
		"bend":
			work("bend", _errand_t * 0.7)
		"pet":
			work("pet", _errand_t * 0.7)
			if errand.has("dog"):
				if game.dog.position.distance_to(position) > 44.0 or game.dog.state == "go":
					_work_t = 0.0             # 走到跟前，狗已经跑开了
					_errand_t = 0.6
					return
				var d: Vector2 = game.dog.position - position
				facing = Facing.RIGHT if d.x > 0 else Facing.LEFT
				game.dog.enjoy(self, _errand_t * 0.7)
		"sit":
			sit(errand["seat"])
	if errand["emote"] != "":
		_show_emote(errand["emote"])
		if position.distance_to(leader.position) < 260.0:
			game.sfx("select", -16.0, 0.2)


func _start_errand(game: Node) -> void:
	if not is_instance_valid(game.region) or not game.region.has_method("idle_spots"):
		return
	var spots: Array = game.region.idle_spots(game.is_night())
	if game.region.has_method("own_seat"):
		spots.append(game.region.own_seat())
	var d: CharacterBody2D = game.dog
	if d.visible and d.joined and not d.in_bed and d.state != "go" and d.position.distance_to(leader.position) > 34.0:
		var off := Vector2(-30.0 if position.x < d.position.x else 30.0, 2.0)
		if game.region.roomy(d.position + off):
			spots.append({"pos": d.position + off, "face": 2 if off.x < 0 else 3, "pose": "pet", "emote": "heart", "dur": 3.4, "dog": true})
	var options := []
	for spot in spots:
		var p: Vector2 = spot["pos"]
		if p.distance_to(leader.position) > FAR + 60.0 or p.distance_to(position) < 10.0 or p.distance_to(_last_spot) < 4.0 or p.distance_to(leader.position) < 22.0:
			continue
		options.append(spot)
	options.shuffle()
	if game.qa.has("errand") and not options.is_empty():       # 测试用：--errand=0 指定第几个地方
		options = [spots[clampi(int(game.qa["errand"]), 0, spots.size() - 1)]]
	for spot in options:
		var way: Array = game.region.find_way(position, spot["pos"], [leader], false)
		if way.is_empty() or (way[-1] as Vector2).distance_to(spot["pos"]) > 14.0:
			continue
		errand = spot.duplicate()
		errand["state"] = "go"
		errand["patience"] = randf_range(0.6, 4.0)             # 他走远了，她还肯磨蹭几秒
		_last_spot = spot["pos"]
		_stuck_t = 0.0
		_calls = 0.0
		auto_path.assign(way)
		return


func watch_with(at: Vector2) -> void:
	if position.distance_to(at) > 110.0 or _late > 0.0:
		return
	var way: Array = get_tree().current_scene.region.find_way(position, at, [], false)
	if way.is_empty():
		return
	cancel_errand()
	errand = {"pos": at, "face": Facing.UP, "pose": "look", "emote": "", "dur": 9.0, "state": "go", "patience": 1.0}
	_stuck_t = 0.0
	auto_path.assign(way)


## 换地方：他先进门，她在后面。手上正忙着的，做完了再来。
func follow_in(door: Vector2, beside: Vector2, face: int, at_once: bool) -> void:
	var busy := not errand.is_empty()
	cancel_errand()
	seated = false
	stand(beside)
	facing = face as Facing
	company = randf_range(3.0, 9.0)
	_seat_wait = false
	_late = 0.0
	visible = true
	collision_layer = 1 if controlled else 2
	if at_once or controlled:
		return
	_door = door
	_late = randf_range(4.0, 9.0) if busy else randf_range(0.5, 1.4)
	visible = false
	collision_layer = 0


func _enter_late(delta: float) -> void:
	_late -= delta
	if _late > 0.0 or (leader.position.distance_to(_door) < 16.0 and _late > -1.0):
		return
	_late = 0.0
	appear(_door + (Vector2.ZERO if leader.position.distance_to(_door) > 16.0 else Vector2(-24, 6)))


func appear(at: Vector2) -> void:
	_late = 0.0
	visible = true
	collision_layer = 2
	position = at
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


## 他坐下了：她在旁边就一起坐，离得远就走过来再坐。
func join_seat(at: Vector2, stand_at: Vector2) -> void:
	var game := get_tree().current_scene
	if _late > 0.0:
		appear(_door)
	cancel_errand()
	if seated or position.distance_to(stand_at) < 46.0 or game.qa.has("sit") or game.qa.has("demo"):
		sit(at)
		return
	_beside = at
	_seat_wait = true
	_hurry = 1.1
	auto_path.assign(game.region.find_way(position, stand_at + Vector2(14, 2), [], false))


func cancel_errand() -> void:
	errand = {}
	auto_path.clear()
	_work_t = 0.0
	if emote and emote.visible:
		var t := create_tween()
		t.tween_property(emote, "modulate:a", 0.0, 0.2)
		t.tween_callback(func(): emote.visible = false)


func _show_emote(name: String) -> void:
	var k := EMOTES.find(name)
	if k < 0:
		return
	emote.region_rect = Rect2(k * 20, 0, 20, 20)
	emote.visible = true
	emote.modulate.a = 0.0
	emote.position = Vector2(-10, -82)
	var t := create_tween().set_parallel()
	t.tween_property(emote, "modulate:a", 1.0, 0.18)
	t.tween_property(emote, "position:y", -88.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var hold := float(errand.get("dur", 2.0)) - 0.4
	t.chain().tween_interval(maxf(0.6, hold))
	t.chain().tween_property(emote, "modulate:a", 0.0, 0.3)
	t.chain().tween_callback(func(): emote.visible = false)


## 跟随：走在对方身后约 18px 的位置，沿着对方走过的路，不抄近道穿墙。
func _follow() -> Vector2:
	var trail: Array[Vector2] = leader.get("_trail")
	var target := leader.position + Vector2(-26, -6)
	var lag := 24 + int(12.0 * sin(Time.get_ticks_msec() * 0.0004))     # 有时近有时远，不是拴在一根绳上
	if trail.size() > lag:
		target = trail[trail.size() - lag]
	var d := target - position
	if d.length() < 5.0 or position.distance_to(leader.position) < 30.0 or leader.heading == Vector2.ZERO:
		return Vector2.ZERO
	return d


func _footstep() -> void:
	var game := get_tree().current_scene
	if game == null or not game.has_method("sfx"):
		return
	var wood: bool = game.region_id == "cottage"
	if game.region_id == "moon_lake":
		var p: Dictionary = game.region.layout["pier"]
		wood = position.x > p["x"] and position.x < p["x"] + p["w"] and position.y < p["y"] + p["h"]
	_step_k = (_step_k + 1) % 3
	var kind := "wood" if wood else ("snow" if game.region_id != "cottage" and game.region.on_snow(position) else "grass")
	game.sfx("step_%s_%d" % [kind, _step_k], -6.0, 0.1)


## 干活：蹲下（播种、收菜）或提着水壶（浇水），持续一小会儿再起身。
func work(kind: String, duration: float) -> void:
	_work_kind = kind
	_work_t = duration


func _animate(delta: float, dir: Vector2) -> void:
	if _work_t > 0.0:
		_work_t -= delta
		var base := 3 if _work_kind == "water" else 0       # 浇水站着，其余（播种、收菜、闻花、摸狗）都蹲下
		sprite.offset.y = FOOT.y + (1.0 if _work_kind == "pet" and int(_work_t / 0.38) % 2 == 0 else 0.0)
		match facing:
			Facing.DOWN: _set_frame(6, base)
			Facing.UP: _set_frame(6, base + 1)
			Facing.RIGHT: _set_frame(6, base + 2)
			Facing.LEFT: _set_frame(6, base + 2, true)
		return
	if seated:
		_anim_t += delta
		var breathe := int(_anim_t * 0.8) % 2
		if not leaning:
			_lean_t = 0.0
			_set_frame(4, breathe)
		else:
			_lean_t += delta
			var step := int(_lean_t / 0.35)       # 头慢慢靠过去：四帧，每帧 0.35 秒
			if step < 4:
				_set_frame(4, 2 + step)
			else:
				_set_frame(5, breathe)
		return
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y) + 0.1:
			facing = Facing.RIGHT if dir.x > 0 else Facing.LEFT
		else:
			facing = Facing.DOWN if dir.y > 0 else Facing.UP
		_anim_t += delta
		var f := int(_anim_t * WALK_FPS) % 4
		if controlled and f != _last_step_frame and (f == 0 or f == 2):
			_footstep()
		_last_step_frame = f
		match facing:
			Facing.DOWN: _set_frame(0, f)
			Facing.UP: _set_frame(1, f)
			Facing.RIGHT: _set_frame(2, f)
			Facing.LEFT: _set_frame(2, f, true)
	else:
		_anim_t += delta
		var b := int(_anim_t * 1.1) % 2
		match facing:
			Facing.DOWN: _set_frame(3, b)
			Facing.UP: _set_frame(3, 2 + b)
			Facing.RIGHT: _set_frame(3, 4 + b)
			Facing.LEFT: _set_frame(3, 4 + b, true)


## 干活的一下：身子往下一沉再起来（锄地、浇水、拔菜共用）。
func use_pose() -> void:
	var t := create_tween()
	t.tween_property(sprite, "offset:y", FOOT.y + 2.0, 0.06)
	t.tween_property(sprite, "offset:y", FOOT.y, 0.12)


func sit(at: Vector2) -> void:
	if controlled and get_tree().current_scene.has_method("sfx"):
		get_tree().current_scene.sfx("sit", -4.0)
	seated = true
	position = at
	shadow.visible = false
	facing = Facing.UP
	z_index = int(at.y) + (1 if not controlled else 0)
	_trail.clear()


func stand(at: Vector2) -> void:
	seated = false
	leaning = false
	position = at
	shadow.visible = true
	facing = Facing.DOWN
