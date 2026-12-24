extends "res://village/actors/fisher.gd"
## 小馆子的老板娘。平时在窗口里头忙，由 regions/lane/lane.gd 画半身；端面出来的时候才是这个人。

var tray := false                     # 手里端着两碗
var _bowls: Array[Sprite2D] = []


func _ready() -> void:
	sheet_name = "cook"
	super()
	_hurry = 0.74
	for i in 2:
		var b := Sprite2D.new()
		b.texture = load("res://village/art/lane/bowl.png")
		b.visible = false
		add_child(b)
		_bowls.append(b)


func _animate(delta: float, dir: Vector2) -> void:
	super(delta, dir)
	var front: bool = facing == Facing.DOWN
	if tray and front:                 # 正面端着托盘是单独一张
		_set_frame(7, 0)
		sprite.offset.y = FOOT.y + (float(int(_anim_t * WALK_FPS) % 2) if dir != Vector2.ZERO else 0.0)
	else:
		sprite.offset.y = FOOT.y
	for i in 2:
		_bowls[i].visible = tray and facing in [Facing.RIGHT, Facing.LEFT]
		var side := 1.0 if facing == Facing.RIGHT else -1.0
		_bowls[i].position = Vector2(side * (13.0 + i * 3.0), -25.0 - i * 2.0 + float(int(_anim_t * WALK_FPS) % 2))
		_bowls[i].z_index = 1 - i
