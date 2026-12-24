extends Node2D
## 馆子的猫。哪儿舒服它就在哪儿，舒不舒服看天气：
##   下雨下雪、天冷  窗台上趴着，挨着灶火
##   晴天上午        路边晒太阳；下午挪到坛子旁边的阴凉里
##   渔夫来了        坐在他凳子边上等
##   今天鱼多        有人不注意的时候，桶里少一条
## 它不挡路，人也推不动它。

const CELL := Vector2i(48, 36)
const FOOT := Vector2(-24, -33)

var game: Node
var region: Node2D
var sprite: Sprite2D
var shadow: Sprite2D
var at := ""                          # 现在待在哪一处
var pose := "sit"
var way: Array = []
var fish := false                     # 嘴里叼着
var _t := 0.0
var _keep := 0.0                      # 还打算待多久
var _flip := false
var _petted := 0.0
var heart: Sprite2D
var stole := -1                       # 哪天偷过了

const FRAMES := {"walk": [0, 1, 2, 3], "sit": [4, 4, 4, 5], "watch": [6], "lick": [7, 4], "sleep": [8, 9], "loaf": [10], "stretch": [11], "steal": [12, 13], "crouch": [14], "back": [15]}
const FPS := {"walk": 7.0, "sit": 0.7, "watch": 1.0, "lick": 2.6, "sleep": 0.6, "loaf": 1.0, "stretch": 1.0, "steal": 7.0, "crouch": 1.0, "back": 1.0}


func _ready() -> void:
	shadow = Sprite2D.new()
	shadow.texture = game.ACTOR._shadow_texture()
	shadow.position = Vector2(0, -1)
	shadow.scale = Vector2(0.9, 0.8)
	add_child(shadow)
	sprite = Sprite2D.new()
	sprite.texture = load("res://village/art/actors/cat.png")
	sprite.region_enabled = true
	sprite.centered = false
	sprite.offset = FOOT
	sprite.material = load("res://village/shaders/rim.tres")
	add_child(sprite)
	heart = Sprite2D.new()
	heart.texture = load("res://village/art/ui/emotes.png")
	heart.region_enabled = true
	heart.region_rect = Rect2(0, 0, 20, 20)
	heart.material = region.unshaded()
	heart.z_index = 300
	heart.visible = false
	add_child(heart)
	at = _wish()
	position = region.cat_spots()[at][0]
	_settle()


## 这会儿最想待在哪儿。
func _wish() -> String:
	var n: Node = game.nature
	var h: float = game.clock.hour
	if game.qa.has("cat"):
		return String(game.qa["cat"])
	if region.diner_here() and region.dry():
		return "diner"
	if region.guests_eating():
		return "table"
	if n.drops > 0.04 or n.flakes > 0.05 or n.temp < 8.0 or n.wet > 0.7 or h > 20.0 or h < 6.5:
		return "sill" if game.market.open(h) or n.temp < 8.0 else "canopy"
	if n.cloud < 0.5 and h < 12.0:
		return "sun"
	return "jar" if n.temp > 20.0 else "sun"


func _settle() -> void:
	var s: Array = region.cat_spots()[at]
	position = s[0]
	z_index = int(position.y) if s.size() < 4 else int(s[3])
	_flip = s[2]
	var opts: Array = s[1]
	pose = opts[randi() % opts.size()]
	_keep = randf_range(14.0, 34.0)
	shadow.visible = at != "sill"


func _process(delta: float) -> void:
	if game == null or game.hero == null:
		return
	_t += delta
	_petted = maxf(0.0, _petted - delta)
	if not way.is_empty():
		var d: Vector2 = way[0] - position
		if d.length() < 2.0:
			way.pop_front()
			if way.is_empty():
				if fish:
					fish = false
					modulate.a = 1.0
					at = "behind"
					visible = false
					_keep = 40.0
				else:
					_settle()
		else:
			if absf(d.x) > 0.5:
				_flip = d.x < 0.0
			position += d.normalized() * minf(d.length(), (70.0 if fish else 42.0) * delta)
			z_index = int(position.y)
			pose = "steal" if fish else "walk"
	else:
		_keep -= delta
		if at != "behind" and _tempted():
			_go_steal()
		elif _keep <= 0.0 or (at != _wish() and _keep < 26.0 and _petted <= 0.0 and at != "behind"):
			visible = true
			var w := _wish()
			if w == at:
				_settle()
			elif pose in ["sleep", "loaf"] and _petted <= 0.0:          # 先伸个懒腰
				pose = "stretch"
				_keep = 1.4
			else:
				at = w
				_walk(region.cat_spots()[w][0])
	_draw_cat()


func _walk(to: Vector2) -> void:
	shadow.visible = true
	var from := position
	if from.y < region.WALL_Y:                                        # 从窗台上跳下来
		from = Vector2(from.x, region.WALL_Y + 22.0)
		position = from
	var goal := to
	if to.y < region.WALL_Y:
		goal = Vector2(to.x, region.WALL_Y + 20.0)
	way = region.find_way(from, goal, [], true)
	if way.is_empty():
		way = [goal]
	if goal != to:
		way.append(to)


## 桶里鱼多，老板娘又转过身去了。
func _tempted() -> bool:
	return not game.qa.has("cat") and region.dry() and stole != game.market.day and game.market.bought >= 3 and game.clock.hour > 13.3 and game.clock.hour < 17.0 and region.cook_away() and at in ["diner", "jar", "sun", "table"]


func _go_steal() -> void:
	stole = game.market.day
	game.market.larder["fish"] = maxi(0, game.market.larder["fish"] - 1)
	position = region.TUB + Vector2(-20, 4)
	fish = true
	_flip = false
	way = region.find_way(position, region.HIDE, [], true)
	game.sfx("splash", -20.0, 0.3)


func near(p: Vector2) -> bool:
	return visible and way.is_empty() and p.distance_to(Vector2(position.x, maxf(position.y, region.WALL_Y + 14.0))) < 30.0


func pet() -> void:
	_petted = 6.0
	_keep = maxf(_keep, 8.0)
	if pose in ["watch", "back", "crouch", "stretch"]:
		pose = "sit"
	game.sfx("purr", -8.0, 0.04)
	heart.visible = true
	heart.modulate.a = 0.0
	heart.position = Vector2(0, -34)
	var t := create_tween()
	t.tween_property(heart, "modulate:a", 1.0, 0.2)
	t.parallel().tween_property(heart, "position:y", -41.0, 0.3)
	t.tween_interval(1.3)
	t.tween_property(heart, "modulate:a", 0.0, 0.3)
	t.tween_callback(func(): heart.visible = false)


func _draw_cat() -> void:
	var f: Array = FRAMES[pose]
	var k: int = f[int(_t * FPS[pose]) % f.size()]
	if _petted > 3.6 and pose == "sit":
		k = 5
	sprite.region_rect = Rect2((k % 8) * CELL.x, int(k / 8.0) * CELL.y, CELL.x, CELL.y)
	sprite.flip_h = _flip
