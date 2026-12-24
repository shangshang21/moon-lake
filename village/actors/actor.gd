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
## 他一迈步就放下手里的事跟上来。地点由各区域的 idle_spots() 给。
var errand := {}
var _idle_t := 0.0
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
	if seated:
		velocity = Vector2.ZERO
		_animate(delta, Vector2.ZERO)
		return
	if not controlled and is_instance_valid(leader):
		_think(delta)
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
	var speed := SPEED * (0.62 if not errand.is_empty() else 1.0)   # 去做小事时慢慢走
	heading = dir.normalized()
	velocity = dir.normalized() * speed if dir != Vector2.ZERO else Vector2.ZERO
	move_and_slide()
	z_index = int(position.y)
	_animate(delta, dir)
	if (controlled or not auto_path.is_empty()) and dir != Vector2.ZERO:
		_trail.append(position)
		if _trail.size() > 120:
			_trail.pop_front()


func _think(delta: float) -> void:
	var game := get_tree().current_scene
	var ui_open: bool = get_tree().root.has_meta("ui_open") and get_tree().root.get_meta("ui_open")
	if leader.velocity.length() > 1.0 or leader.seated or leader.frozen or ui_open or game == null:
		if not errand.is_empty():
			cancel_errand()
		elif not auto_path.is_empty() and leader.velocity.length() > 1.0:
			auto_path.clear()                  # 正往他身边走，他又动了：直接跟上
		_idle_t = minf(_idle_t, 0.0)
		return
	if errand.is_empty():
		_idle_t += delta
		if _idle_t > 5.0:
			_idle_t = 0.0
			_start_errand(game)
		return
	if errand["state"] == "go":
		if not auto_path.is_empty():
			# 走不过去（被东西挡住）就算了，过一会儿再找别的事
			_stuck_t = _stuck_t + delta if velocity.length() < 0.1 or get_real_velocity().length() < 8.0 else 0.0
			if _stuck_t > 0.6:
				cancel_errand()
				_idle_t = -3.0
			return
		errand["state"] = "do"
		facing = errand["face"]
		_errand_t = float(errand["dur"])
		if errand["pose"] in ["bend", "pet"]:
			work(errand["pose"], _errand_t * 0.7)
		if errand["emote"] != "":
			_show_emote(errand["emote"])
			game.sfx("select", -16.0, 0.2)
		return
	_errand_t -= delta
	if _errand_t <= 0.0:
		cancel_errand()
		_idle_t = -randf_range(3.0, 7.0)
		_walk_back()


## 做完了走回他身边，站在他旁边，不叠在他身上。
func _walk_back() -> void:
	var space := get_world_2d().direct_space_state
	var near := -1.0 if position.x < leader.position.x else 1.0
	for side in [near, -near]:
		var p: Vector2 = leader.position + Vector2(24.0 * side, 2.0)
		var q := PhysicsRayQueryParameters2D.create(position + Vector2(0, -3), p + Vector2(0, -3), 1, [get_rid(), leader.get_rid()])
		if space.intersect_ray(q).is_empty():
			auto_path.assign([p])
			return


func _start_errand(game: Node) -> void:
	if not is_instance_valid(game.region) or not game.region.has_method("idle_spots"):
		return
	var night := false
	if game.has_method("is_night"):
		night = game.is_night()
	var space := get_world_2d().direct_space_state
	var options := []
	for spot in game.region.idle_spots(night):
		var p: Vector2 = spot["pos"]
		if p.distance_to(leader.position) > 210.0 or p.distance_to(position) < 10.0 or p.distance_to(_last_spot) < 4.0:
			continue
		var route := _route(space, p)
		if route.is_empty():
			continue
		var opt: Dictionary = spot.duplicate()
		opt["route"] = route
		options.append(opt)
	if options.is_empty():
		return
	var pick: int = randi() % options.size()
	if game.qa.has("errand"):                    # 测试用：--errand=0 指定第几个地方
		pick = clampi(int(game.qa["errand"]), 0, options.size() - 1)
	errand = options[pick]
	errand["state"] = "go"
	_last_spot = errand["pos"]
	_stuck_t = 0.0
	auto_path.assign(errand["route"])


## 去那儿怎么走：能直走就直走，不然试试先横着再竖着（或反过来）绕开沙发桌子。
func _route(space: PhysicsDirectSpaceState2D, p: Vector2) -> Array:
	if _clear(space, position, p):
		return [p]
	for mid in [Vector2(p.x, position.y), Vector2(position.x, p.y)]:
		if _clear(space, position, mid) and _clear(space, mid, p):
			return [mid, p]
	return []


func _clear(space: PhysicsDirectSpaceState2D, a: Vector2, b: Vector2) -> bool:
	# 用脚下这么宽的一条去探，左右各偏 6px 各探一次
	for dx in [-6.0, 6.0]:
		var off := Vector2(dx, -3) if absf(b.y - a.y) > absf(b.x - a.x) else Vector2(0, -3 + dx * 0.4)
		var q := PhysicsRayQueryParameters2D.create(a + off, b + off, 1, [get_rid(), leader.get_rid()])
		if not space.intersect_ray(q).is_empty():
			return false
	return true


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
	if trail.size() > 16:
		target = trail[trail.size() - 16]
	var d := target - position
	if d.length() < 5.0 or position.distance_to(leader.position) < 28.0:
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
