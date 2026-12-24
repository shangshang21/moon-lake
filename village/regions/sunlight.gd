extends Node2D
## 站着的东西跟光的两层关系，都从 region.place() 登记的那些精灵里来：
##   影子  按太阳的方向斜着躺在地上，早晚长、中午短，阴天就没有
##   倒影  水洼里倒过来的一份，只在有水的那几格里看得见
## 影子全部先画进同一层再整层变淡，叠在一起的地方不会更黑。

const SHADE := preload("res://village/shaders/cast_shadow.gdshader")
const LAYER := preload("res://village/shaders/shadow_layer.gdshader")
const PUDDLE := preload("res://village/shaders/puddle_mirror.gdshader")

var region: Node2D
var _shadows: CanvasGroup
var _mirrors: Node2D
var _pairs: Array[Dictionary] = []      # {from, shadow, mirror}
var _shade_mat: ShaderMaterial
var _puddle_mat: ShaderMaterial
var _glow_mat: ShaderMaterial
var _glows: Array[Dictionary] = []
var _cloths: Array[Dictionary] = []     # 撑着的油布：{poly, foot, high}


func build() -> void:
	z_index = 0
	_shadows = CanvasGroup.new()
	_shadows.z_index = -980
	_shadows.fit_margin = 0.0
	_shadows.clear_margin = 0.0
	var lm := ShaderMaterial.new()
	lm.shader = LAYER
	_shadows.material = lm
	add_child(_shadows)
	_mirrors = Node2D.new()
	_mirrors.z_index = -984
	add_child(_mirrors)
	_shade_mat = ShaderMaterial.new()
	_shade_mat.shader = SHADE
	_shade_mat.set_shader_parameter("ground", region.ground_tex)
	_shade_mat.set_shader_parameter("art_size", Vector2(region.SIZE))
	_puddle_mat = ShaderMaterial.new()
	_puddle_mat.shader = PUDDLE
	_puddle_mat.set_shader_parameter("nature", region.nature_tex)
	_puddle_mat.set_shader_parameter("ground", region.ground_tex)
	_puddle_mat.set_shader_parameter("art_size", Vector2(region.SIZE))
	_glow_mat = _puddle_mat.duplicate()
	_glow_mat.set_shader_parameter("glow", 1.0)
	var all: Array = region.standing.duplicate()
	all.sort_custom(func(a, b): return a.position.y < b.position.y)
	for s in all:
		_pair(s)
	for c in region.cloths:                                        # 布是平的，影子得是一整片，不能照着正面的轮廓压扁
		var p := Polygon2D.new()
		p.color = Color.WHITE
		p.antialiased = false
		_shadows.add_child(p)
		_cloths.append({"poly": p, "foot": c["foot"], "high": c["high"]})
	for g in region.lamp_glass:                                    # 亮着的窗和灯，也倒在水里
		var m := Sprite2D.new()
		m.centered = false
		m.texture = g.texture
		m.flip_h = g.flip_h
		m.material = _glow_mat
		m.transform = Transform2D(Vector2(1, 0), Vector2(0, -1), Vector2(g.position.x, 2.0 * (g.z_index - 1) - g.position.y - 1.0))
		_mirrors.add_child(m)
		_glows.append({"from": g, "mirror": m})
	_pair(region.game.partner.sprite)
	_pair(region.game.hero.sprite)
	_pair(region.game.dog.sprite)


func _pair(from: Sprite2D) -> void:
	var a := Sprite2D.new()
	a.centered = false
	a.material = _shade_mat
	_shadows.add_child(a)
	var b := Sprite2D.new()
	b.centered = false
	b.material = _puddle_mat
	_mirrors.add_child(b)
	_pairs.append({"from": from, "shadow": a, "mirror": b, "still": from.get_parent() == region})
	_copy(from, a)
	_copy(from, b)


func _copy(from: Sprite2D, to: Sprite2D) -> void:
	to.texture = from.texture
	to.offset = from.offset
	to.flip_h = from.flip_h
	to.region_enabled = from.region_enabled
	to.region_rect = from.region_rect


func update(view: Rect2, night: float) -> void:
	var n: Node = region.game.nature
	var l: Array = n.light()
	var sun: Vector3 = l[0]
	var strong: float = l[1] * lerpf(1.0, 0.45, night)
	var wet: bool = n.pool > 0.03
	_shadows.visible = strong > 0.03
	_mirrors.visible = wet
	(_shadows.material as ShaderMaterial).set_shader_parameter("strength", 0.40 * strong)
	(_shadows.material as ShaderMaterial).set_shader_parameter("night", night)
	_puddle_mat.set_shader_parameter("night", night)
	for g in _glows:
		g["mirror"].visible = wet and g["from"].visible
		g["mirror"].self_modulate.a = region.lamp_level * g["from"].self_modulate.a
		g["mirror"].texture = g["from"].texture
	# 太阳在画面上方偏左或偏右，影子就往下、往另一边倒；太阳越低影子越长
	var low := clampf(1.0 - sun.z, 0.0, 1.0)
	var lean := Vector2(-sun.x * (0.55 + low * 0.9), 0.20 + low * 0.35)
	var seen := view.grow(140.0)
	for c in _cloths:
		var r: Rect2 = c["foot"]
		var to := (lean * float(c["high"])).round()
		c["poly"].polygon = PackedVector2Array([r.position + to, Vector2(r.end.x, r.position.y) + to, r.end + to, Vector2(r.position.x, r.end.y) + to])
	for p in _pairs:
		var from: Sprite2D = p["from"]
		var at: Vector2 = from.global_position
		var on: bool = from.is_visible_in_tree() and seen.has_point(at)
		p["shadow"].visible = on
		p["mirror"].visible = on
		if not on:
			continue
		if not p["still"] or p["shadow"].texture != from.texture:
			_copy(from, p["shadow"])
			_copy(from, p["mirror"])
		p["shadow"].transform = Transform2D(Vector2(1, 0), Vector2(-lean.x, -lean.y), at + Vector2(0, -4))
		p["mirror"].transform = Transform2D(Vector2(1, 0), Vector2(0, -1), at + Vector2(0, -1))
