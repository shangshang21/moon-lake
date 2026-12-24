extends CharacterBody2D
## 小狗。全村只有一只，跟着他们走。
## 它自己拿主意：睡觉、抬头看看、坐着、四处闻、刨雪、撒欢、淋湿了甩毛；人走远了就追上来。
## 人往它身上走，它会让开；睡着了被碰到，先抬头，再挪窝。站到它跟前按 E，可以摸摸它。
## 精灵表格式见 tools/art/dog.py：56×44 一格，脚底在 (28, 42)，侧身的都脸朝左。

const CELL := Vector2i(56, 44)
const FOOT := Vector2(-28, -42)
const HOME := Vector2(782, 540)          # 第一次见它，它在野餐垫旁边打盹
const HOME_WINTER := Vector2(664, 582)
const LAYER := 4
const POSES := {                          # 名字: [第几格们, 一秒几格]
	"sleep": [[9, 18], 0.9], "lie": [[8, 20, 8, 20, 8, 8], 1.4], "sit": [[5, 5, 5, 5, 4, 5, 4, 5, 5], 4.0],
	"watch": [[12, 19], 1.3], "stand": [[1, 1, 16, 1, 16, 1, 1, 1], 5.0], "happy": [[6, 17], 7.0],
	"sniff": [[7], 1.0], "bow": [[10, 21], 7.0], "shake": [[11], 1.0], "dig": [[15, 7], 8.0],
}

var game: Node
var joined := false                       # 醒了，跟上他们了
var in_bed := false
var seated := false                       # 给脚印用的，它不坐长椅
var state := "sleep"
var plan: Array = []                      # 排着队要做的：[动作, 几秒]
var left := 3.0
var sprite: Sprite2D
var shadow: Sprite2D
var heart: Sprite2D
var prompt: Sprite2D
var _t := 0.0
var _way: Array[Vector2] = []
var _speed := 70.0
var _flip := false
var _still := 0.0                         # 他站着不动多久了
var _stuck := 0.0
var _pushed := 0.0
var _blocked := 0.0                       # 刚被挡住过：接下来几秒认真认路，不抄直的
var _ghost := 0.0                         # 实在没地方让了，就从脚边钻过去，不能把路堵死
var _lost := 0.0
var _waiting := false                     # 还在门那头，等他们先进去
var _door := Vector2.ZERO
var _wet := 0.0
var _petted := 0.0                        # 刚摸过，提示先收起来，别一直挂在头上


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(28, 8)
	shape.shape = rect
	shape.position = Vector2(0, -4)
	add_child(shape)
	collision_layer = LAYER
	collision_mask = 1 | 2
	shadow = Sprite2D.new()
	shadow.texture = game.ACTOR._shadow_texture()
	shadow.position = Vector2(0, -1)
	shadow.scale = Vector2(1.3, 1.0)
	shadow.z_index = -1
	add_child(shadow)
	sprite = Sprite2D.new()
	sprite.texture = load("res://village/art/actors/dog.png")
	sprite.region_enabled = true
	sprite.centered = false
	sprite.offset = FOOT
	sprite.material = load("res://village/shaders/rim.tres")
	add_child(sprite)
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	heart = Sprite2D.new()
	heart.texture = load("res://village/art/ui/emotes.png")
	heart.region_enabled = true
	heart.region_rect = Rect2(0, 0, 20, 20)
	heart.material = plain
	heart.z_index = 300
	heart.visible = false
	add_child(heart)
	prompt = Sprite2D.new()
	prompt.texture = load("res://village/art/ui/key_e.png")
	prompt.material = plain
	prompt.z_index = 300
	prompt.visible = false
	add_child(prompt)
	_frame(9)


## 换了一块地方：没醒的留在原处睡；跟着的，等他们先走进来两步，它再从门口钻进来。
func arrive() -> void:
	in_bed = false
	_way.clear()
	plan.clear()
	_still = 0.0
	_lost = 0.0
	if not joined and game.region_id == "moon_lake":
		if game.region.winter:             # 雪天它可不睡外头，它要玩
			joined = true
			position = HOME_WINTER
			_do("bow", 2.0)
		else:
			position = HOME
			_do("sleep", 9999.0)
		z_index = int(position.y)
		return
	joined = true
	_waiting = true
	_t = 0.0
	_door = game.hero.position
	visible = false
	collision_layer = 0


func _come_in() -> void:
	if game.hero.position.distance_to(_door) < 34.0 and _t < 1.6:
		return
	for o in [Vector2.ZERO, Vector2(34, 4), Vector2(-34, 4), Vector2(0, 24), Vector2(0, -24), Vector2(52, 0), Vector2(-52, 0)]:
		if _free(_door + o):
			position = _door + o
			_waiting = false
			visible = true
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.25)
			collision_layer = LAYER
			_do("stand", 0.6)
			return


func _free(p: Vector2, mask := 3) -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	var r := RectangleShape2D.new()
	r.size = Vector2(30, 10)
	q.shape = r
	q.transform = Transform2D(0.0, p + Vector2(0, -4))
	q.collision_mask = mask
	q.exclude = [game.hero.get_rid()] if mask == 1 else []
	return Rect2(Vector2.ZERO, game.region.SIZE).has_point(p) and get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


func _sees(a: Vector2, b: Vector2) -> bool:
	for off in [Vector2(-9, -3), Vector2(9, -3), Vector2(0, -7), Vector2(0, -1)]:
		var q := PhysicsRayQueryParameters2D.create(a + off, b + off, 1, [game.hero.get_rid(), get_rid()])
		if not get_world_2d().direct_space_state.intersect_ray(q).is_empty():
			return false
	return true


## 被东西挡着的时候认路：把这块地方打成 10 像素一格的格子，哪儿能站先量好，再找最短的走法。
const STEP := 10.0
var _grid: AStarGrid2D
var _grid_of: Node


func _route(to: Vector2) -> Array:
	var blocked := _blocked > 0.0
	if not blocked and _sees(position, to):
		return [to]
	if _grid_of != game.region:
		_grid_of = game.region
		_grid = AStarGrid2D.new()
		_grid.region = Rect2i(Vector2i.ZERO, Vector2i((Vector2(game.region.SIZE) / STEP).ceil()))
		_grid.cell_size = Vector2(STEP, STEP)
		_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_grid.update()
		for y in _grid.region.size.y:
			for x in _grid.region.size.x:
				if not _free(Vector2(x, y) * STEP, 1):
					_grid.set_point_solid(Vector2i(x, y))
	var a := _open_cell(position)
	var b := _open_cell(to)
	if a.x < 0 or b.x < 0:
		return []
	var crowd: Array = []                 # 人站着的地方也绕开，别硬挤
	for who in [game.hero, game.partner]:
		var c := Vector2i((who.position / STEP).round())
		for y in range(-1, 2):
			for x in range(-3, 4):
				var q := c + Vector2i(x, y)
				if _grid.is_in_boundsv(q) and who.position.distance_to(to) > 40.0:
					_grid.set_point_weight_scale(q, 25.0)
					crowd.append(q)
	var out: Array = []
	for p in _grid.get_point_path(a, b):
		out.append(p)
	for q in crowd:
		_grid.set_point_weight_scale(q, 1.0)
	while not blocked and out.size() > 2 and _sees(position, out[1]):     # 头几步能抄直的就抄直的
		out.pop_front()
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


func _do(what: String, sec: float, then: Array = []) -> void:
	state = what
	left = sec
	_t = 0.0
	plan = then


func _go(points: Array, speed: float, then: Array = []) -> void:
	_way.assign(points)
	_speed = speed
	_stuck = 0.0
	_do("go", 9999.0, then)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.region) or game.hero == null or not is_inside_tree():
		return
	_t += delta
	if _waiting:
		_come_in()
		return
	var hero: CharacterBody2D = game.hero
	var gap := position.distance_to(hero.position)
	_still = 0.0 if hero.heading != Vector2.ZERO else _still + delta
	_wet = clampf(_wet + (game.nature.drops * 0.25 if game.region.outdoors else 0.0) * delta, 0.0, 1.0)
	_ghost -= delta
	_petted -= delta
	_blocked -= delta
	collision_layer = 0 if in_bed or _ghost > 0.0 else LAYER
	if not in_bed:
		_make_way(delta)
	if not joined:
		if gap < 66.0:                      # 听见脚步声：抬头，伸个懒腰，摇着尾巴过来
			joined = true
			_do("lie", 0.9, [["bow", 1.1], ["happy", 1.4]])
	elif not in_bed and state != "pet" and game.region.outdoors and gap > (150.0 if hero.seated else 88.0):       # 屋里就一间，不用追
		_chase(delta, gap)
	if state == "go":
		_walk(delta, gap)
	else:
		velocity = Vector2.ZERO
		left -= delta
		if left <= 0.0:
			if plan.is_empty():
				_next(gap)
			else:
				var n: Array = plan.pop_front()
				_do(n[0], n[1], plan)
	_draw_dog()
	_offer(gap)


func _walk(delta: float, gap: float) -> void:
	if _way.is_empty():
		_do("stand", 0.4, plan)
		return
	var d := _way[0] - position
	if d.length() < 3.0 or (_way.size() == 1 and _lost > 0.0 and gap < 42.0):
		_way.pop_front()
		return
	velocity = d.normalized() * _speed
	move_and_slide()
	z_index = int(position.y)
	_stuck = _stuck + delta if get_real_velocity().length() < _speed * 0.25 else 0.0
	if _stuck > 0.45:
		_way.clear()
		_stuck = 0.0
		_blocked = 4.0


## 追他：看得见就直接跑过去，看不见就绕着找过去。
func _chase(delta: float, gap: float) -> void:
	_lost += delta
	var pace := 78.0 if gap < 110.0 else (108.0 if gap < 190.0 else 138.0)
	if state == "go" and not _way.is_empty() and _t < 0.3:
		_speed = pace
		return
	if state in ["sleep", "lie"] and _t > 0.0 and plan.is_empty() and state == "sleep":
		_do("lie", 0.5, [["stand", 0.2]])
		return
	var hero: CharacterBody2D = game.hero
	if _sees(position, hero.position):
		_go([hero.position], pace)
		_lost = minf(_lost, 1.0)
		return
	var trail: Array = hero.get("_trail")
	if state != "go" or _t > 0.8:
		var way := _route(hero.position)
		if not way.is_empty():
			_go(way, pace)
			return
	elif state == "go":
		return
	if _lost > 5.0 or gap > 420.0:            # 真跟丢了：从他走过的路上重新冒出来
		for i in range(maxi(0, trail.size() - 40), trail.size(), 6):
			if _free(trail[i]):
				position = trail[i]
				modulate.a = 0.0
				create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
				_lost = 0.0
				_do("stand", 0.3)
				return


## 有人朝它走过来：往旁边让一步。睡着的先抬头，再挪。
func _make_way(delta: float) -> void:
	var held := false
	for who in [game.hero, game.partner]:
		for k in who.get_slide_collision_count():
			held = held or (who.heading != Vector2.ZERO and who.get_slide_collision(k).get_collider() == self)
	_pushed = _pushed + delta if held else maxf(0.0, _pushed - delta * 0.5)
	if _pushed > 0.6:
		_pushed = 0.0
		_ghost = 1.2
	for who in [game.hero, game.partner]:
		if who.seated or who.heading == Vector2.ZERO:
			continue
		var to: Vector2 = position - who.position
		var near := Vector2(to.x, to.y * 1.7).length()
		if near > 38.0 or who.heading.dot(to.normalized()) < 0.45:
			continue
		joined = true
		if state in ["sleep"]:
			_do("lie", 0.18, [["stand", 0.05]])
			return
		if state == "go" and _speed == 118.0 or (state == "lie" and left < 0.2):
			return
		var side: Vector2 = who.heading.orthogonal()
		if side.dot(to) < 0.0:
			side = -side
		for v in [side * 34.0, side * 34.0 + who.heading * 16.0, -side * 40.0, who.heading * 46.0, side * 20.0]:
			var p: Vector2 = position + Vector2(v.x, v.y * 0.75)
			if _free(p) and _sees(position, p):
				_go([p], 118.0, [["happy", 0.9]])
				return
		return


## 没人管它的时候，它自己找事做。
func _next(gap: float) -> void:
	if gap < 100.0:
		_lost = 0.0
	var n: Node = game.nature
	var out: bool = game.region.outdoors
	if not joined:
		_do("sleep", 9999.0)
		return
	if in_bed:
		_do("sleep", 9999.0)
		return
	if _wet > 0.35 and (not out or n.drops < 0.05 or randf() < 0.5):
		_wet = 0.0
		_do("shake", 0.9, [["stand", 0.8]])
		return
	if game.region_id == "cottage" and (_still > 3.0 or randf() < 0.4):
		_to_bed()
		return
	if game.hero.seated or _still > (14.0 if game.is_night() else 26.0):
		if state == "lie":
			_do("sleep", 9999.0 if _still > 5.0 else 6.0)
		elif gap > 60.0 and _sees(position, game.hero.position + Vector2(30, 14)):
			_go([game.hero.position + Vector2(30, 14)], 60.0, [["lie", 5.0]])
		else:
			_do("lie", 5.0)
		return
	if state == "sleep":
		_do("lie", 1.0, [["bow", 1.0]])
		return
	for who in [game.hero, game.partner]:      # 挤在人身后看不见它：挪到旁边空一点的地方
		var d: Vector2 = position - who.position
		if Vector2(d.x, d.y * 1.4).length() < 32.0:
			var side := -1.0 if game.hero.position.x < game.partner.position.x else 1.0
			for o in [Vector2(42 * side, 8), Vector2(46 * side, -4), Vector2(-68 * side, 8), Vector2(0, 30), Vector2(30 * side, 30)]:
				var p: Vector2 = game.hero.position + o
				if _free(p) and _sees(position, p):
					_go([p], 70.0, [["happy", 1.2], ["watch", 2.0]])
					return
			break
	var snow: bool = out and game.region.snow_depth(position) > 2.0
	var r := randf()
	if snow and r < 0.22:
		_do("dig", randf_range(1.4, 2.6), [["shake", 0.6], ["happy", 0.8]])
	elif snow and r < 0.46 and not game.is_night():      # 撒欢：绕着他跑一圈
		var ring: Array = []
		var from: float = (position - game.hero.position).angle()
		for k in range(1, 8):
			var p: Vector2 = game.hero.position + Vector2.from_angle(from + k * TAU / 7.0) * Vector2(58, 34)
			if _free(p) and _sees(position if ring.is_empty() else ring[-1], p):
				ring.append(p)
		_go(ring, 128.0, [["bow", 1.2], ["happy", 1.0]])
	elif r < 0.62:                              # 去旁边闻闻
		for i in 6:
			var p: Vector2 = game.hero.position + Vector2.from_angle(randf() * TAU) * randf_range(34.0, 74.0) * Vector2(1.0, 0.7)
			if _free(p) and _sees(position, p):
				_go([p], 52.0, [["sniff", randf_range(1.2, 2.4)], ["stand", 0.6]])
				return
		_do("sniff", 1.5)
	elif r < 0.80:
		_do("watch" if gap < 60.0 else "sit", randf_range(2.5, 5.0))
	elif r < 0.92:
		_do("sit", randf_range(2.5, 5.0))
	else:
		_do("happy", 1.6)


func _to_bed() -> void:
	var b := Vector2(game.region.layout["dog_bed"][0], game.region.layout["dog_bed"][1])
	var side := b + Vector2(0, 14)
	if position.distance_to(side) > 6.0:
		var way := _route(side)
		if way.is_empty() or not _free(side):      # 他正站在窝跟前
			_do("sit", 3.0)
		else:
			_go(way, 60.0)
		return
	in_bed = true
	var t := create_tween()
	t.tween_property(self, "position", b + Vector2(0, -7), 0.25)
	z_index = int(b.y) + 1
	_do("stand", 0.4, [["lie", 3.0], ["sleep", 9999.0]])


func _offer(gap: float) -> void:
	var hero: CharacterBody2D = game.hero
	var r: Node2D = game.region
	var busy: bool = hero.seated or hero.frozen or hero.heading != Vector2.ZERO or not hero.auto_path.is_empty() or r.prompt == null or r.prompt.visible
	if get_tree().root.has_meta("ui_open") and get_tree().root.get_meta("ui_open"):
		busy = true
	if r.get("cursor") != null and r.get("cursor").visible:
		busy = true
	prompt.visible = not busy and _petted <= 0.0 and _still > 0.2 and state != "go" and gap < 40.0
	prompt.position = Vector2(0, -44 + (1 if int(Time.get_ticks_msec() / 400) % 2 == 0 else 0))


func _unhandled_input(event: InputEvent) -> void:
	if prompt.visible and event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]:
		get_viewport().set_input_as_handled()
		pet()


func pet() -> void:
	joined = true
	_petted = 9.0
	prompt.visible = false
	var d: Vector2 = position - game.hero.position
	game.hero.facing = (2 if d.x > 0 else 3) if absf(d.x) > absf(d.y) else (0 if d.y > 0 else 1)
	game.hero.work("pet", 1.9)
	_flip = game.hero.position.x > position.x
	_do("pet", 2.3, [["lie", 4.0]] if in_bed else [["bow", 0.9], ["watch", 2.5]])
	game.sfx("select", -14.0, 0.2)
	heart.visible = true
	heart.modulate.a = 0.0
	heart.position = Vector2(0, -42)
	var t := create_tween()
	t.tween_property(heart, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(heart, "position:y", -50.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(1.4)
	t.tween_property(heart, "modulate:a", 0.0, 0.3)
	t.tween_callback(func(): heart.visible = false)


func _frame(k: int) -> void:
	sprite.region_rect = Rect2(k * CELL.x, 0, CELL.x, CELL.y)


func _draw_dog() -> void:
	sprite.offset = FOOT
	sprite.flip_h = _flip
	if state == "go":
		var v := velocity
		var k := int(_t * _speed / 9.0) % 4
		if absf(v.x) > absf(v.y) * 0.8:
			_flip = v.x > 0.0
			sprite.flip_h = _flip
			_frame(k)
		else:
			sprite.flip_h = false
			_frame(([13, 22] if v.y < 0.0 else [14, 23])[int(k / 2.0)])
			sprite.offset.y -= k % 2
		return
	if state in ["watch", "happy", "sit"] and not in_bed:
		_flip = game.hero.position.x > position.x
	var p: Array = POSES["happy" if state == "pet" and not in_bed else ("lie" if state == "pet" else state)]
	_frame(p[0][int(_t * p[1]) % p[0].size()])
	if state == "shake":
		sprite.offset.x += [-1, 0, 1, 0][int(_t * 26.0) % 4]
	elif state == "sniff":
		sprite.offset.x += [0, 0, -1, 0, -1, -1][int(_t * 6.0) % 6]
