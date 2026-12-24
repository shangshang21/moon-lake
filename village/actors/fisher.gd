extends "res://village/actors/actor.gd"
## 湖对岸的渔夫。几点该干什么由 core/folk.gd 定，这里只管走过去、坐下、把话说出口。
## 图表和两个主角同一种格子；第 8 行是坐着补网的两帧。

const FONTS := preload("res://village/ui/fonts.gd")

var mending := false
var bubble: Node2D
var _panel: PanelContainer
var _text: Label
var _hold := 0.0


func _ready() -> void:
	if sheet_name == "hero":
		sheet_name = "fisher"
	super()
	collision_layer = 4                    # 和狗同一层：人走过来会被挡住，不会穿过去
	collision_mask = 1
	_hurry = 0.62
	bubble = Node2D.new()
	bubble.z_index = 2050
	bubble.visible = false
	get_parent().add_child.call_deferred(bubble)      # 挂在地图上：人进了屋，话还能从窗里出来
	_panel = PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color("f3e6c8")
	box.border_color = Color("4a3530")
	box.set_border_width_all(1)
	box.anti_aliasing = false
	box.content_margin_left = 5
	box.content_margin_right = 5
	box.content_margin_top = 2
	box.content_margin_bottom = 3
	_panel.add_theme_stylebox_override("panel", box)
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_panel.material = plain
	_text = FONTS.label("")
	_text.material = plain
	_panel.add_child(_text)
	bubble.add_child(_panel)


## 说一句话。at 是话从哪儿冒出来（隔着门说的时候，是窗户上头）。
func speak(line: String, at := Vector2.INF) -> void:
	if line == "":
		return
	_text.text = line
	_panel.reset_size()
	var from := at if at != Vector2.INF else global_position + Vector2(0, -64 if mending else -72)
	bubble.global_position = from.round()
	_panel.position = Vector2(-floorf(_panel.get_combined_minimum_size().x / 2.0), -_panel.get_combined_minimum_size().y)
	bubble.visible = true
	_hold = 1.6 + line.length() * 0.12


func _process(delta: float) -> void:
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			bubble.visible = false


func _animate(delta: float, dir: Vector2) -> void:
	if not mending:
		super(delta, dir)
		return
	_anim_t += delta
	_set_frame(7, 1 if fmod(_anim_t, 1.5) > 0.95 else 0)       # 穿一针，拽一下


func turn(to: Vector2) -> void:
	if mending or not auto_path.is_empty():
		return
	var d := to - position
	facing = (Facing.RIGHT if d.x > 0 else Facing.LEFT) if absf(d.x) > absf(d.y) else (Facing.DOWN if d.y > 0 else Facing.UP)
