extends Node2D
## 栈桥尽头钓鱼，一条完整的手感闭环：
##   抛竿（浮漂划一道弧落水，溅起水圈）→ 等（浮漂轻轻晃）→ 咬钩（浮漂一沉、头顶冒“!”）
##   → 月影收线（光点在横条里来回扫，扫进亮区时按 E，三下成功、两下落空就跑了）
##   → 结果卡（鱼、名字、尺寸、第一次钓到盖个章）→ 记进手账的收集册。

const ART := "res://village/art/fish/"
const FONTS := preload("res://village/ui/fonts.gd")
const NAMES := ["银鲫", "溪鳟", "月光鲤"]
const NOTES := ["湖里最常见，鳞是银白的。", "从溪口游下来，傍晚爱咬钩。", "只在月夜出来，鳞上沾着月光。"]
const SIZES := [[14, 26], [20, 34], [28, 46]]

enum State { IDLE, CASTING, WAITING, BITE, REELING, RESULT }

var game: Node
var region: Node2D
var state := State.IDLE
var bobber: Sprite2D
var ripple: Sprite2D
var alert: Sprite2D
var rod: Line2D
var line: Line2D
var bob_at := Vector2.ZERO
var _t := 0.0
var _wait := 0.0
var fish := 0
var size_cm := 0
# 收线小游戏
var reel_ui: Node2D
var card: Control
var glint := 0.0
var glint_dir := 1.0
var zone := 0.5
var zone_dir := 1.0
var hits := 0
var misses := 0
var flash := 0.0


func _ready() -> void:
	z_index = 1998
	material = CanvasItemMaterial.new()
	(material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	rod = Line2D.new()
	rod.width = 2
	rod.default_color = Color("72503a")
	rod.z_index = 2000
	rod.visible = false
	add_child(rod)
	line = Line2D.new()
	line.width = 1
	line.default_color = Color("fbf8ee")
	line.material = region.unshaded()
	line.z_index = 1999
	line.visible = false
	add_child(line)
	bobber = _sprite("bobber.png", -930)
	bobber.material = region.unshaded()
	ripple = _sprite("ripple.png", -931)
	ripple.region_enabled = true
	alert = _sprite("alert.png", 2100)
	alert.material = region.unshaded()
	reel_ui = Node2D.new()
	reel_ui.visible = false
	reel_ui.draw.connect(_draw_reel)
	game.hud_layer.add_child(reel_ui)


func _sprite(file: String, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(ART + file)
	s.z_index = z
	s.visible = false
	add_child(s)
	return s


func busy() -> bool:
	return state != State.IDLE


func start() -> void:
	if busy():
		return
	state = State.CASTING
	game.hero.frozen = true
	game.hero.facing = game.hero.Facing.UP
	game.hero.use_pose()
	_t = 0.0
	bob_at = (game.hero.position + Vector2(randf_range(-10, 10), -112)).round()
	game.partner.watch_with(game.hero.position + Vector2(22, 2))      # 她要是在附近，就过来一起看浮漂
	rod.visible = true
	game.sfx("cast", -3.0)


## 鱼线：一像素宽、不断开的弧，逐格画（Line2D 在像素对齐下会断成虚线）。
var _line_px := PackedVector2Array()


func _set_line(a: Vector2, b: Vector2, sag: float) -> void:
	_line_px.clear()
	var n := int(maxf(absf(b.x - a.x), absf(b.y - a.y))) + 1
	for i in range(n + 1):
		var t := float(i) / n
		_line_px.append((a.lerp(b, t) + Vector2(0, sin(t * PI) * sag)).floor())
	line.visible = false
	queue_redraw()


func _draw() -> void:
	if state == State.IDLE or state == State.RESULT:
		return
	for p in _line_px:
		draw_rect(Rect2(p, Vector2(1, 1)), Color("fbf8ee"))


func _rod_tip() -> Vector2:
	return game.hero.position + Vector2(10, -66)


func _process(delta: float) -> void:
	if state == State.IDLE:
		return
	_t += delta
	var hand: Vector2 = game.hero.position + Vector2(5, -34)
	rod.points = PackedVector2Array([hand, _rod_tip()])
	match state:
		State.CASTING:
			# 浮漂沿一道弧飞出去
			var k := minf(1.0, _t / 0.45)
			var p := _rod_tip().lerp(bob_at, k) + Vector2(0, -sin(k * PI) * 26)
			bobber.visible = true
			bobber.position = p.round()
			_set_line(_rod_tip(), bobber.position, 2.0)
			if k >= 1.0:
				_splash()
				state = State.WAITING
				_t = 0.0
				_wait = randf_range(2.0, 4.5) * lerpf(2.4, 0.85, game.folk.stock)      # 湖里鱼少了，等得就久
		State.WAITING:
			bobber.position = bob_at + Vector2(0, roundf(sin(_t * 2.4) * 0.6))
			_set_line(_rod_tip(), bobber.position + Vector2(0, -4), 7.0)
			_animate_ripple()
			if _t > _wait:
				state = State.BITE
				_t = 0.0
				_splash()
				alert.visible = true
				alert.position = game.hero.position + Vector2(-16, -82)
				_pick_fish()
		State.BITE:
			bobber.position = bob_at + Vector2(0, 2 + roundf(sin(_t * 30.0)))
			_set_line(_rod_tip(), bobber.position + Vector2(0, -4), 2.0)
			_animate_ripple()
			alert.position = game.hero.position + Vector2(-16, -82 - (2 if int(_t * 8) % 2 == 0 else 0))
			if _t > 1.3:
				_end("没咬住，鱼游走了。")
		State.REELING:
			bobber.position = bob_at + Vector2(roundf(sin(_t * 9.0) * 1.5), 2)
			_set_line(_rod_tip(), bobber.position + Vector2(0, -4), 0.0)
			var speed: float = [0.9, 1.25, 1.6][fish]
			glint += glint_dir * delta * speed
			if glint > 1.0 or glint < 0.0:
				glint_dir *= -1.0
				glint = clampf(glint, 0.0, 1.0)
			zone += zone_dir * delta * 0.12 * (1 + fish)
			if zone > 0.82 or zone < 0.18:
				zone_dir *= -1.0
			flash = maxf(0.0, flash - delta)
			reel_ui.queue_redraw()


func _splash() -> void:
	game.sfx("splash" if state == State.CASTING else "bite", -2.0)
	ripple.visible = true
	ripple.position = bob_at + Vector2(0, 3)
	ripple.set_meta("t", 0.0)


func _animate_ripple() -> void:
	var t: float = ripple.get_meta("t", 0.0) + get_process_delta_time()
	ripple.set_meta("t", t)
	var f := int(t * 6.0)
	ripple.visible = f < 3
	ripple.region_rect = Rect2(f * 24, 0, 24, 10)


func _pick_fish() -> void:
	var night: float = game.SKY.night_at(game.clock.hour)
	var r := randf()
	if night > 0.6 and game.nature.cloud < 0.6:                  # 月光鲤只在看得见月亮的晚上来
		fish = 2 if r < 0.45 else (0 if r < 0.8 else 1)
	elif game.clock.hour > 16.5:
		fish = 1 if r < 0.55 else 0
	else:
		fish = 0 if r < 0.75 else 1
	size_cm = randi_range(SIZES[fish][0], SIZES[fish][1])


func _press() -> void:
	match state:
		State.WAITING:
			_end("还没咬钩，收早了。")
		State.BITE:
			alert.visible = false
			state = State.REELING
			_t = 0.0
			hits = 0
			misses = 0
			glint = 0.0
			zone = randf_range(0.3, 0.7)
			reel_ui.visible = true
		State.REELING:
			var width: float = [0.24, 0.19, 0.15][fish]
			if absf(glint - zone) < width / 2.0:
				hits += 1
				game.sfx("reel_hit", -2.0, 0.0)
				flash = 0.18
				game.hero.use_pose()
				if hits >= 3:
					_catch()
			else:
				misses += 1
				game.sfx("reel_miss", -2.0)
				if misses >= 2:
					_end("线一松，%s跑掉了。" % NAMES[fish])
			reel_ui.queue_redraw()
		State.RESULT:
			_close_card()


func _catch() -> void:
	game.sfx("catch", -2.0, 0.0)
	reel_ui.visible = false
	state = State.RESULT
	var caught: Dictionary = game.fish_best     # 鱼 -> 最大尺寸，跟着存档走
	var first := not caught.has(fish)
	var record := first or size_cm > int(caught.get(fish, 0))
	caught[fish] = maxi(size_cm, int(caught.get(fish, 0)))
	game.folk.you_caught()
	if game.journal.has_method("record_fish"):
		game.journal.record_fish(fish, NAMES[fish], NOTES[fish])
	var lines := {
		0: "在栈桥尽头钓到一条银鲫，\n%d 厘米。\n她说它亮得像一枚旧硬币。\n我们又看了会儿浮漂。",
		1: "傍晚在栈桥钓到一条溪鳟，\n%d 厘米。\n她说它从山上一路游下来，\n我们把它放回了溪口。",
		2: "在栈桥尽头钓到了\n%s月光鲤，%d 厘米。\n她说它鳞上有月亮，\n回家路上一直在说它。",
	}
	if fish == 2:
		game.journal.write_diary(lines[2] % ["第一条" if first else "一条", size_cm])
	else:
		game.journal.write_diary(lines[fish] % size_cm)
	_show_card(first, record)
	bobber.visible = false
	line.visible = false


func _end(message: String) -> void:
	reel_ui.visible = false
	alert.visible = false
	bobber.visible = false
	ripple.visible = false
	rod.visible = false
	line.visible = false
	state = State.IDLE
	queue_redraw()
	game.hero.frozen = false
	game.toast(message)


# --- 收线条 ---------------------------------------------------------------------

func _draw_reel() -> void:
	# 挂在两个人头顶上方的一张纸条：160×22，深色水槽里一段月光色的亮区，一个小月牙来回扫
	var head: Vector2 = game.hero.get_global_transform_with_canvas().origin
	var o := (head + Vector2(-70, -112)).round()
	o.x = clampf(o.x, 8, game.view.x - 170)
	o.y = clampf(o.y, 8, game.view.y - 60)
	var W := 160.0
	reel_ui.draw_rect(Rect2(o - Vector2(1, 1), Vector2(W + 2, 26)), Color("241f2c"))
	reel_ui.draw_rect(Rect2(o, Vector2(W, 24)), Color("ebdcbd"))
	reel_ui.draw_rect(Rect2(o, Vector2(W, 1)), Color("f6eedb"))
	reel_ui.draw_rect(Rect2(o + Vector2(0, 23), Vector2(W, 1)), Color("b89f7c"))
	var track := Rect2(o + Vector2(5, 5), Vector2(W - 10, 9))
	reel_ui.draw_rect(track, Color("1c3250"))
	var width: float = ([0.24, 0.19, 0.15][fish] as float) * track.size.x
	var zx: float = track.position.x + zone * track.size.x - width / 2.0
	var lit := flash > 0
	reel_ui.draw_rect(Rect2(zx, track.position.y, width, track.size.y), Color("fbf8ee") if lit else Color("4a7393"))
	reel_ui.draw_rect(Rect2(zx, track.position.y, width, 1), Color("9dbdc4"))
	var gx: float = track.position.x + glint * track.size.x
	var g: Texture2D = load(ART + "glint.png")
	reel_ui.draw_texture(g, Vector2(roundf(gx - 4), track.position.y - 1))
	for i in range(3):
		var col := Color("dcb760") if i < hits else Color("8a7258")
		reel_ui.draw_rect(Rect2(o.x + 56 + i * 12, o.y + 17, 8, 3), col)
	for i in range(2):
		var col := Color("b45a55") if i < misses else Color("8a7258")
		reel_ui.draw_rect(Rect2(o.x + 98 + i * 9, o.y + 17, 5, 3), col)


# --- 结果卡 ---------------------------------------------------------------------

func _show_card(first: bool, record: bool) -> void:
	card = Control.new()
	var mid: Vector2 = (game.view / 2.0 - Vector2(100, 60)).round()
	card.position = mid
	card.modulate.a = 0.0
	game.hud_layer.add_child(card)
	var panel := NinePatchRect.new()
	panel.texture = load("res://village/art/ui/paper_panel.png")
	panel.size = Vector2(200, 84)
	for m in ["patch_margin_left", "patch_margin_right", "patch_margin_top", "patch_margin_bottom"]:
		panel.set(m, 10)
	panel.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	panel.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	card.add_child(panel)
	var pic := TextureRect.new()
	var a := AtlasTexture.new()
	a.atlas = load(ART + "fish.png")
	a.region = Rect2(fish * 28, 0, 28, 14)
	pic.texture = a
	pic.position = Vector2(18, 28)
	card.add_child(pic)
	var title := FONTS.label(NAMES[fish], Color("3a2e2b"), 16)
	title.position = Vector2(60, 12)
	card.add_child(title)
	var sz := FONTS.label("%d 厘米" % size_cm, Color("8a7258"))
	sz.position = Vector2(60, 32)
	card.add_child(sz)
	var note := FONTS.label(NOTES[fish], Color("3a2e2b"))
	note.position = Vector2(14, 56)
	note.size = Vector2(176, 20)
	card.add_child(note)
	if first or record:
		var stamp := FONTS.label("第一次!" if first else "新纪录", Color("b45a55"))
		stamp.position = Vector2(140, 32)
		card.add_child(stamp)
	var t := create_tween().set_parallel(true)
	card.position.y = mid.y + 12
	t.tween_property(card, "position:y", mid.y, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(card, "modulate:a", 1.0, 0.12)


func _close_card() -> void:
	if is_instance_valid(card):
		card.queue_free()
	_end("")


func _unhandled_input(event: InputEvent) -> void:
	if state == State.IDLE:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_E, KEY_SPACE]:
		_press()
		get_viewport().set_input_as_handled()
