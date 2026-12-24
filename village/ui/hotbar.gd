extends Node2D
## 屏幕下方的快捷栏：水壶和三种种子袋，按 1–4 选；右边是篮子，收了多少一目了然。
## 和手账同一种纸面和像素大小。坐下、打开手账时收起来。

const DIGITS := "0123456789:"
const SLOT := 22
const GAP := 4

var game: Node
var selected := 0
var slot_tex: Texture2D
var icons: Texture2D
var digits: Texture2D
var _where := ""
var _bump := {}                   # 篮子里某一格刚加了东西，弹一下


func _ready() -> void:
	slot_tex = load("res://village/art/ui/slot.png")
	icons = load("res://village/art/farm/icons.png")
	digits = load("res://village/art/ui/digits.png")
	game.farm.changed.connect(queue_redraw)


func select(i: int) -> void:
	if i != selected:
		game.sfx("select", -8.0)
	selected = clampi(i, 0, 3)
	queue_redraw()


func bump(crop: int) -> void:
	game.sfx("basket", -6.0)
	_bump[crop] = 0.35
	queue_redraw()


func basket_slot_pos(crop: int) -> Vector2:
	return _origin() + Vector2(4 * (SLOT + GAP) + 18 + crop * (SLOT + GAP), 0) + Vector2(SLOT / 2.0, SLOT / 2.0)


func _origin() -> Vector2:
	if game.region_id == "lane":                              # 篮子自己居中
		return Vector2(floorf((game.view.x - 3 * SLOT - 2 * GAP) / 2.0) - 4 * (SLOT + GAP) - 18, game.view.y - SLOT - 8)
	var total := 7 * SLOT + 6 * GAP + 18
	return Vector2(floorf((game.view.x - total) / 2.0), game.view.y - SLOT - 8)


func _process(delta: float) -> void:
	var hidden: bool = game.hero.seated or (game.journal and game.journal.is_open) or game.region_id == "moon_lake"
	visible = not hidden
	if _where != game.region_id:
		_where = game.region_id
		queue_redraw()
	for k in _bump.keys():
		_bump[k] -= delta
		if _bump[k] <= 0:
			_bump.erase(k)
		queue_redraw()


func _digits(text: String, at: Vector2) -> void:
	var x := at.x
	for ch in text:
		var i := DIGITS.find(ch)
		if i >= 0:
			draw_texture_rect_region(digits, Rect2(x, at.y, 4, 6), Rect2(i * 5, 0, 4, 6))
		x += 5


func _draw() -> void:
	var o := _origin()
	for i in range(4 if game.region_id != "lane" else 0):          # 村口用不上水壶和种子，只留篮子
		var at := o + Vector2(i * (SLOT + GAP), -2 if i == selected else 0)
		draw_texture(slot_tex, at)
		draw_texture_rect_region(icons, Rect2(at + Vector2(3, 3), Vector2(16, 16)), Rect2(i * 16, 0, 16, 16))
		if i > 0:
			var n: int = game.farm.seeds[i - 1]
			_digits(str(n), at + Vector2(SLOT - 5 * str(n).length() - 1, SLOT - 7))
		if i == selected:
			# 选中的那格：纸面提亮一级、外面一圈金边、头上一个小箭头
			draw_rect(Rect2(at + Vector2(-1, -1), Vector2(SLOT + 2, SLOT + 2)), Color("dcb760"), false, 1.0)
			draw_rect(Rect2(at + Vector2(2, 2), Vector2(SLOT - 4, 1)), Color("fbf8ee"))
			for k in range(3):
				draw_rect(Rect2(at + Vector2(SLOT / 2.0 - 2 + k, -6 + k), Vector2(5 - 2 * k, 1)), Color("dcb760"))
	# 篮子
	var bx := o.x + 4 * (SLOT + GAP) + 18
	# 工具和篮子之间：一根小木桩隔开，篮子这边底下垫一条深色，表示只是计数
	if game.region_id != "lane":
		draw_rect(Rect2(bx - 12, o.y - 2, 3, SLOT + 4), Color("573a2f"))
		draw_rect(Rect2(bx - 12, o.y - 2, 1, SLOT + 4), Color("8f6a48"))
	draw_rect(Rect2(bx - 2, o.y + SLOT + 1, 3 * SLOT + 2 * GAP + 4, 2), Color("46302b"))
	for c in range(3):
		var at := Vector2(bx + c * (SLOT + GAP), o.y - (2 if _bump.has(c) else 0))
		draw_texture(slot_tex, at)
		draw_texture_rect_region(icons, Rect2(at + Vector2(3, 3), Vector2(16, 16)), Rect2((4 + c) * 16, 0, 16, 16))
		var n: int = game.farm.basket[c]
		_digits(str(n), at + Vector2(SLOT - 5 * str(n).length() - 1, SLOT - 7))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: select(0)
			KEY_2: select(1)
			KEY_3: select(2)
			KEY_4: select(3)
