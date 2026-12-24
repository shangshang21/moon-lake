extends ColorRect
## 一根烟囱的烟。一团一团从烟囱口冒出来，往后的路全看风：
##   没风就直直往上，到了半空摊开；有风就歪，风大了贴着屋顶跑；下雨压得低、散得快；天冷又白又长
## 每一团都记着自己走到哪儿了，所以风一变，是新冒出来的先拐弯，老的还在原来那条路上。

const SHADER := preload("res://village/shaders/smoke.gdshader")
const MOST := 44
const BEAT := 1.0 / 12.0          # 一秒走 12 格，和水花、萤火虫一个节拍
const BOX := Vector2(300, 220)
const MOUTH := Vector2(70, 206)   # 烟囱口在这块画布里的位置

var game: Node
var level := 0.5                 # 火有多旺，见 core/hearth.gd
var _puffs: Array[Dictionary] = []
var _due := 0.0
var _left := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(g: Node, at: Vector2) -> void:
	game = g
	size = BOX
	position = at - MOUTH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 1500
	var m := ShaderMaterial.new()
	m.shader = SHADER
	material = m


## 刚走进这块地方：烟早就在冒了，先悄悄走上十几秒。
func warm_up() -> void:
	for i in 170:
		_step()
	_show()


func _process(delta: float) -> void:
	_left += minf(delta, 0.25)
	if _left < BEAT:
		return
	while _left >= BEAT:
		_left -= BEAT
		_step()
	_show()


func _step() -> void:
	var n: Node = game.nature
	_t += BEAT
	var gust: float = 1.0 + 0.45 * sin(_t * 0.7) * sin(_t * 0.23 + 1.0)
	var push: float = pow(n.wind, 1.3) * 46.0 * gust
	var calm: float = 1.0 - smoothstep(0.08, 0.30, n.wind)
	_due -= BEAT
	if _due <= 0.0 and level > 0.02 and _puffs.size() < MOST:
		_due = lerpf(0.62, 0.24, level) * lerpf(1.1, 0.62, n.wind) * _rng.randf_range(0.8, 1.25)
		var cold: float = 1.0 - smoothstep(-2.0, 14.0, n.temp)
		var life: float = lerpf(3.4, 8.0, level) * lerpf(0.85, 1.2, cold) * lerpf(1.0, 0.55, clampf(n.drops, 0.0, 1.0))
		_puffs.append({"p": Vector2(_rng.randf_range(-1.5, 1.5), 1.0), "v": Vector2(0.0, -lerpf(13.0, 21.0, level)), "r": lerpf(2.8, 5.0, level) * _rng.randf_range(0.85, 1.15), "grow": _rng.randf_range(1.2, 2.3) * lerpf(0.6, 1.2, level), "age": 0.0, "life": life, "side": _rng.randf_range(-1.0, 1.0), "seed": _rng.randf()})
	for q in _puffs:
		q["age"] += BEAT
		var k: float = q["age"] / q["life"]
		var up: float = -q["p"].y
		var lift: float = -lerpf(17.0, 9.0, k) * lerpf(1.0, 0.45, smoothstep(0.35, 0.95, n.wind)) * lerpf(1.0, 0.7, n.drops)
		lift *= lerpf(1.0, 0.18, calm * smoothstep(62.0, 96.0, up))              # 没风的日子，升到半空就上不去了，往两边摊
		var spread: float = q["side"] * (2.2 + calm * 9.0 * smoothstep(60.0, 96.0, up))
		q["v"] = (q["v"] as Vector2).lerp(Vector2(push + spread + sin(_t * 1.1 + q["seed"] * 6.28) * 1.6, lift), 0.09)
		q["p"] += q["v"] * BEAT
		q["r"] += q["grow"] * BEAT * (1.0 + n.wind * 0.4)
	_puffs = _puffs.filter(func(q): return q["age"] < q["life"])


func _show() -> void:
	var a := PackedVector4Array()
	var b := PackedVector2Array()
	for q in _puffs:                                  # 老的在前、新的在后；着色器里后面的盖住前面的
		var at: Vector2 = MOUTH + q["p"]
		a.append(Vector4(at.x, at.y, q["r"], q["age"] / q["life"]))
		b.append(Vector2(q["seed"], 0.0))
	var m := material as ShaderMaterial
	m.set_shader_parameter("count", a.size())
	a.resize(MOST)
	b.resize(MOST)
	m.set_shader_parameter("puff", a)
	m.set_shader_parameter("extra", b)
	var l: Array = game.nature.light()
	m.set_shader_parameter("sun", l[0])
	m.set_shader_parameter("direct", l[1])
	m.set_shader_parameter("dusk", game.SKY.dusk_at(game.clock.hour))
	m.set_shader_parameter("thick", lerpf(0.62, 0.92, level))
	m.set_shader_parameter("pale", smoothstep(1.0, 5.0, game.nature.snow_average()))
