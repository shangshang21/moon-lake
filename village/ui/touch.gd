extends Node2D
## 手机上的触屏操作：左半边屏幕按住拖就是摇杆（按在哪儿摇杆就出现在哪儿），
## 右下一个「互动」大圆钮（等于按 E），右上钟盘下面一个「手账」小钮（等于按 Tab）。
## 点快捷栏的格子直接选工具；手账打开时点左右两边翻看收集册。
## 只在有触屏的设备上出现（测试用 --touch 强制打开）。

const FONTS := preload("res://village/ui/fonts.gd")
const STICK_R := 26.0
const ACT_R := 22.0
const PAPER := Color("f6eedb")
const INK := Color("241f2c")

var game: Node
var ACT: Vector2:                          # 互动钮贴着右下角
	get: return game.view - Vector2(46, 62)
var BOOK: Rect2:                           # 叠在钟盘的日期签下面，像第三张小签
	get: return Rect2(game.view.x - 70, 35, 30, 16)
var active := false
var _stick := -1
var _origin := Vector2.ZERO
var _pos := Vector2.ZERO
var _act_down := false
var _hint: Vector2:
	get: return Vector2(62, game.view.y - 68)
var _hint_a := 1.0                         # 左下的提示圈：用过一次摇杆就慢慢淡掉


func _ready() -> void:
	active = DisplayServer.is_touchscreen_available() or game.qa.has("touch")
	visible = active
	set_process_input(active)


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		var book_open: bool = game.journal.is_open
		if event.pressed:
			if BOOK.grow(6).has_point(p):
				_key(KEY_TAB)
				_done()
				return
			if book_open:
				_key(KEY_LEFT if p.x < game.view.x / 2.0 else KEY_RIGHT)
				_done()
				return
			if p.distance_to(ACT) < ACT_R + 8 and _act_visible():
				_act_down = true
				_key(KEY_E)
				queue_redraw()
				_done()
				return
			if game.hotbar.visible:
				for i in 4:
					var o: Vector2 = game.hotbar._origin() + Vector2(i * (game.hotbar.SLOT + game.hotbar.GAP), 0)
					if Rect2(o, Vector2(game.hotbar.SLOT, game.hotbar.SLOT)).grow(3).has_point(p):
						game.hotbar.select(i)
						_done()
						return
			if p.x < game.view.x / 2.0 and _stick == -1:
				_stick = event.index
				_origin = p
				_pos = p
				queue_redraw()
				_done()
		else:
			if event.index == _stick:
				_stick = -1
				game.touch_dir = Vector2.ZERO
				queue_redraw()
			_act_down = false
			queue_redraw()
	elif event is InputEventScreenDrag and event.index == _stick:
		_pos = event.position
		var d := _pos - _origin
		if d.length() > STICK_R:                       # 拖远了，摇杆底座跟着手指走
			_origin += d.normalized() * (d.length() - STICK_R)
			d = _pos - _origin
		var v := d / STICK_R
		game.touch_dir = v if v.length() > 0.22 else Vector2.ZERO
		queue_redraw()
		_done()


func _done() -> void:
	get_viewport().set_input_as_handled()


func _act_visible() -> bool:
	return not game.journal.is_open


func _process(delta: float) -> void:
	if _stick != -1 or _hint_a < 1.0:
		_hint_a = maxf(0.0, _hint_a - delta * 0.8)
	if active:
		queue_redraw()


func _ring(at: Vector2, r: float, fill: Color, line: Color) -> void:
	draw_circle(at, r, fill, true, -1.0, false)
	draw_arc(at, r, 0, TAU, 40, line, 1.0, false)


func _draw() -> void:
	if not active:
		return
	var font := FONTS.main()
	var hide_world: bool = game.journal.is_open
	if not hide_world:
		# 摇杆：没按的时候在左下留一个很淡的圈，提醒这里能拖
		if _stick == -1 and _hint_a > 0.0:
			_ring(_hint, STICK_R, Color(PAPER, 0.10 * _hint_a), Color(PAPER, 0.35 * _hint_a))
			_ring(_hint, 9, Color(PAPER, 0.25 * _hint_a), Color(PAPER, 0.4 * _hint_a))
		else:
			_ring(_origin, STICK_R, Color(PAPER, 0.18), Color(PAPER, 0.6))
			_ring(_pos.limit_length(STICK_R) if false else _origin + (_pos - _origin).limit_length(STICK_R), 10, Color(PAPER, 0.85), INK)
		# 互动钮
		var off := Vector2(0, 1) if _act_down else Vector2.ZERO
		_ring(ACT + Vector2(0, 2), ACT_R, Color(INK, 0.45), Color(INK, 0.0))
		_ring(ACT + off, ACT_R, Color(PAPER, 0.88), INK)
		draw_string(font, ACT + off + Vector2(-12, 5), "互动", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	# 手账钮
	draw_rect(BOOK, PAPER)
	draw_rect(Rect2(BOOK.position + Vector2(0, BOOK.size.y - 2), Vector2(BOOK.size.x, 2)), Color("d8c4a0"))   # 和钟盘小签一样，底下一道暗边
	draw_rect(BOOK, Color("3a2e2b"), false, 1.0)
	draw_string(font, BOOK.position + Vector2(3, 13), "合上" if hide_world else "手账", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
