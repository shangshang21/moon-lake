extends Node2D
## 雪地里的脚印：两个人走过，一左一右踩下去；过一会儿雪又把它们盖住。

const LIFE := 70.0
const MAX := 420

var region: Node2D
var _marks: Array[Dictionary] = []
var _last := {}
var _side := {}
var _tick := 0.0


func _ready() -> void:
	z_index = -985


func _process(delta: float) -> void:
	for who in [region.game.hero, region.game.partner]:
		if who == null or who.seated:
			continue
		var p: Vector2 = who.position
		var from: Vector2 = _last.get(who, p)
		var step := p - from
		if step.length() > 60.0 or not _last.has(who):
			_last[who] = p
			continue
		if step.length() < 9.0:
			continue
		_last[who] = p
		if not region.on_snow(p):
			continue
		var s: float = -_side.get(who, 1.0)
		_side[who] = s
		var across := step.normalized().orthogonal() * 3.0 * s
		_marks.append({"at": (p + Vector2(across.x, across.y * 0.7 - 1.0)).round(), "wide": absf(step.x) > absf(step.y), "age": 0.0, "small": who == region.game.partner})
		if _marks.size() > MAX:
			_marks.pop_front()
	_tick += delta
	if _tick > 0.1:                 # 一秒画十次就够了
		for m in _marks:
			m["age"] += _tick
		while not _marks.is_empty() and _marks[0]["age"] > LIFE:
			_marks.pop_front()
		_tick = 0.0
		queue_redraw()


func _draw() -> void:
	for m in _marks:
		var k: float = 1.0 - smoothstep(LIFE * 0.45, LIFE, m["age"])
		var at: Vector2 = m["at"]
		var size := Vector2(4, 2) if m["wide"] else Vector2(2, 4)
		if m["small"]:
			size -= Vector2(1, 0) if m["wide"] else Vector2(0, 1)
		draw_rect(Rect2(at, size), Color(0.36, 0.45, 0.72, 0.92 * k))
		draw_rect(Rect2(at + Vector2(0, size.y), Vector2(size.x, 1)), Color(1, 1, 1, 0.9 * k))      # 下沿被踩起来的一道白
