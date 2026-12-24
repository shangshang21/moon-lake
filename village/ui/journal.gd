extends Control
## 手账：一本真的布面手账。左页写今天，右页是收集册。
## 右边的布页签以后放背包、鱼鉴、菜谱、备忘；这一期只开放手账。
## 打开时书从下面浮上来，背景压暗；Tab 或 Esc 合上。

const FONTS := preload("res://village/ui/fonts.gd")
const UI := "res://village/art/ui/"
const INK := Color("3a2e2b")
const INK_SOFT := Color("8a7258")

var game: Node
var book: Control
var veil: ColorRect
var is_open := false
var _tween: Tween
var _selected := 0
var photo: TextureRect
var diary := "和月在湖边坐了很久。\n她说月亮在水里碎成了一条路，\n好像踩着就能走到对岸。\n回家的路上，灯笼还亮着。"


## 今天发生了什么，就写什么（钓到鱼、收了菜……）。
## 读档以后：日记和收集册按存档重画一遍。
func refresh() -> void:
	write_diary(diary)
	_selected = clampi(_selected, 0, maxi(0, STAMPS.size() - 1))
	_right_page()


func write_diary(text: String) -> void:
	diary = text
	var l := book.get_node_or_null("Diary")
	if l:
		l.text = text

var STAMPS := [
	["睡莲", "长在浅水里，夜里会合上。", "res://village/art/ui/stamps.png", Rect2(0, 0, 16, 16)],
	["萤火瓶", "芦苇边装的，放窗台上当灯。", "res://village/art/ui/stamps.png", Rect2(16, 0, 16, 16)],
	["月亮石", "湖岸捡的，摸起来是凉的。", "res://village/art/ui/stamps.png", Rect2(32, 0, 16, 16)],
	["香蒲", "风一吹就沙沙响。", "res://village/art/ui/stamps.png", Rect2(48, 0, 16, 16)],
]
var right_page: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil = ColorRect.new()
	veil.color = Color(0.09, 0.08, 0.12, 0.0)
	veil.position = Vector2(-1400, -1400)      # 比任何屏幕都大
	veil.size = Vector2(3440, 3160)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	book = Control.new()
	book.position = Vector2(108, 52)
	book.size = Vector2(424, 260)
	book.modulate.a = 0.0
	add_child(book)
	arrange(false)
	visible = false


func _patch(tex_name: String, rect: Rect2, margin: int) -> NinePatchRect:
	var p := NinePatchRect.new()
	p.texture = load(UI + tex_name + ".png")
	p.position = rect.position
	p.size = rect.size
	p.patch_margin_left = margin
	p.patch_margin_right = margin
	p.patch_margin_top = margin
	p.patch_margin_bottom = margin
	p.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	p.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return p


func _sprite(tex_name: String, at: Vector2, region := Rect2()) -> TextureRect:
	var t := TextureRect.new()
	var tex: Texture2D = load(UI + tex_name + ".png")
	if region.size != Vector2.ZERO:
		var a := AtlasTexture.new()
		a.atlas = tex
		a.region = region
		tex = a
	t.texture = tex
	t.position = at
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return t


## 竖屏：两页上下摞着，像往上翻的本子；横屏：左右摊开。字都是原大，不缩。
var stacked := false
var flip := Vector2.ZERO                 # 右页（收集册）整体要挪到哪儿


func arrange(tall: bool) -> void:
	if tall == stacked and book.get_child_count() > 0:
		return
	stacked = tall
	flip = Vector2(-202, 240) if stacked else Vector2.ZERO
	book.size = Vector2(222, 500) if stacked else Vector2(424, 260)
	var shot: Texture2D = photo.texture if is_instance_valid(photo) else null
	for c in book.get_children():
		book.remove_child(c)
		c.queue_free()
	right_page = null
	_build()
	photo.texture = shot


func _build() -> void:
	var w := book.size.x
	# 布页签压在封皮下面，先画
	for k in range(5):
		var active := k == 0
		var tab := _sprite("tabs", Vector2(w - 8 + (5 if active else 0), 22 + k * 26), Rect2(k * 20, 0, 20, 22))
		book.add_child(tab)
		var icon := _sprite("tab_icons", tab.position + Vector2(9, 6), Rect2([1, 0, 2, 3, 4][k] * 9, 0, 9, 9))
		icon.modulate = Color(1, 1, 1, 1.0 if active else 0.55)
		book.add_child(icon)
	book.add_child(_patch("cloth_panel", Rect2(Vector2.ZERO, book.size), 10))
	# 纸张厚度：页下面露出两层页边
	for o: Vector2 in [Vector2.ZERO, Vector2(202, 0) + flip]:
		_rect(Rect2(o + Vector2(12, 13), Vector2(200, 240)), "b89f7c")
		_rect(Rect2(o + Vector2(11, 12), Vector2(201, 240)), "d8c4a0")
		book.add_child(_patch("paper_panel", Rect2(o + Vector2(10, 10), Vector2(202, 240)), 10))
	# 装订的那条缝：越靠近越暗，像纸页往里弯下去
	var gutter := ["ebdcbd", "ebdcbd", "d8c4a0", "d8c4a0", "b89f7c", "8a7258"]
	for i in range(gutter.size()):
		if stacked:
			_rect(Rect2(11, 244 + i, 200, 1), gutter[i])
			_rect(Rect2(11, 255 - i, 200, 1), gutter[i])
		else:
			_rect(Rect2(206 + i, 11, 1, 238), gutter[i])
			_rect(Rect2(217 - i, 11, 1, 238), gutter[i])
	if stacked:
		for x in range(16, 206, 7):
			_rect(Rect2(x, 249, 3, 2), "5e4a3c")
	else:
		for y in range(16, 246, 7):
			_rect(Rect2(211, y, 2, 3), "5e4a3c")
	book.add_child(_sprite("ribbon", Vector2(336, 4) if not stacked else Vector2(176, 4)))
	_left_page()
	_right_page()


func _left_page() -> void:
	var season := _sprite("seasons", Vector2(26, 24), Rect2([3, 3, 0, 0, 0, 1, 1, 1, 2, 2, 2, 3][game.nature.month - 1] * 7, 0, 7, 7))
	book.add_child(season)
	var title := FONTS.label("春 · 第三日", INK, 16)
	title.position = Vector2(38, 17)
	book.add_child(title)
	var sub := FONTS.label("", INK_SOFT)
	sub.name = "When"
	sub.position = Vector2(26, 38)
	book.add_child(sub)
	_dotted(Vector2(26, 58), 170)
	var body := FONTS.label(diary, INK)
	body.name = "Diary"
	body.position = Vector2(26, 66)
	body.size = Vector2(172, 76)
	body.max_lines_visible = 4           # 日记最多四行，下面是照片
	body.clip_text = true
	book.add_child(body)
	# 今天的照片：打开手账时从画面里取一小块，贴在左页下方。
	var edge := ColorRect.new()
	edge.color = Color("b89f7c")
	edge.position = Vector2(29, 147)
	edge.size = Vector2(166, 94)
	book.add_child(edge)
	var frame := ColorRect.new()
	frame.color = Color("fbf8ee")
	frame.position = Vector2(30, 148)
	frame.size = Vector2(164, 92)
	book.add_child(frame)
	var shade := ColorRect.new()
	shade.color = Color("b89f7c")
	shade.position = Vector2(32, 241)
	shade.size = Vector2(164, 2)
	book.add_child(shade)
	var shade2 := ColorRect.new()
	shade2.color = Color("b89f7c")
	shade2.position = Vector2(194, 150)
	shade2.size = Vector2(2, 92)
	book.add_child(shade2)
	photo = TextureRect.new()
	photo.position = Vector2(34, 152)
	photo.size = Vector2(156, 78)
	photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	book.add_child(photo)
	for corner: Vector2 in [Vector2(30, 148), Vector2(186, 148), Vector2(30, 232), Vector2(186, 232)]:
		var flip_x: bool = corner.x > 100
		var flip_y: bool = corner.y > 200
		for k in range(8):
			for j in range(8 - k):
				var px: Vector2 = corner + Vector2((7 - j) if flip_x else j, (7 - k) if flip_y else k)
				_rect(Rect2(px, Vector2(1, 1)), "3a2e2b" if j + k < 7 else "5e4a3c")
	var tape := ColorRect.new()
	tape.color = Color("b49abd")
	tape.position = Vector2(94, 143)
	tape.size = Vector2(34, 8)
	book.add_child(tape)
	var tape_hi := ColorRect.new()
	tape_hi.color = Color("d8c6dc")
	tape_hi.position = Vector2(94, 143)
	tape_hi.size = Vector2(34, 1)
	book.add_child(tape_hi)



func _right_page() -> void:
	if is_instance_valid(right_page):
		right_page.queue_free()
	right_page = Control.new()
	right_page.name = "RightPage"
	right_page.position = flip
	book.add_child(right_page)
	var title := FONTS.label("收集册", INK, 16)
	title.position = Vector2(228, 17)
	right_page.add_child(title)
	var count := FONTS.label("%d / 12" % STAMPS.size(), INK_SOFT)
	count.position = Vector2(366, 20)
	right_page.add_child(count)
	for x in range(0, 170, 3):
		var d := ColorRect.new()
		d.color = Color("b89f7c")
		d.position = Vector2(228 + x, 40)
		d.size = Vector2(1, 1)
		right_page.add_child(d)
	for i in range(12):
		var at := Vector2(244 + (i % 4) * 34, 52 + int(i / 4) * 32)
		if i < STAMPS.size():
			right_page.add_child(_sprite("slot", at))
			var icon := TextureRect.new()
			var a := AtlasTexture.new()
			a.atlas = load(STAMPS[i][2])
			a.region = STAMPS[i][3]
			icon.texture = a
			icon.position = at + Vector2(3, 3)
			icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			right_page.add_child(icon)
		else:
			# 还没收集到：虚线框 + 淡淡的剪影，一眼看出“这里还缺一件”
			right_page.add_child(_sprite("slot_empty", at))
			right_page.add_child(_sprite("silhouettes", at + Vector2(3, 3), Rect2(((i - 4) % 8) * 16, 0, 16, 16)))
	var cursor := ColorRect.new()
	cursor.name = "Cursor"
	cursor.color = Color("b45a55")
	cursor.size = Vector2(24, 1)
	right_page.add_child(cursor)
	var cap := FONTS.label("", INK)
	cap.name = "Caption"
	cap.position = Vector2(228, 160)
	cap.size = Vector2(172, 60)
	cap.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	right_page.add_child(cap)
	_select(STAMPS.size() - 1 if _selected >= STAMPS.size() else _selected)


## 钓到一种新鱼：收集册里多一格，并把光标停在它上面。
func record_fish(kind: int, fish_name: String, note: String) -> void:
	for s in STAMPS:
		if s[0] == fish_name:
			return
	STAMPS.append([fish_name, note, "res://village/art/fish/fish_icons.png", Rect2(kind * 16, 0, 16, 16)])
	_selected = STAMPS.size() - 1
	_right_page()


func _select(i: int) -> void:
	if is_open:
		game.sfx("select", -8.0)
	_selected = clampi(i, 0, STAMPS.size() - 1)
	var at := Vector2(244 + (_selected % 4) * 34, 52 + int(_selected / 4) * 32)
	var cursor: ColorRect = right_page.get_node("Cursor")
	cursor.position = at + Vector2(-1, 24)
	var cap: Label = right_page.get_node("Caption")
	cap.text = "%s\n%s" % [STAMPS[_selected][0], STAMPS[_selected][1]]


func _rect(r: Rect2, hex: String) -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(hex)
	c.position = r.position
	c.size = r.size
	book.add_child(c)
	return c


func _dotted(at: Vector2, width: int) -> void:
	for x in range(0, width, 3):
		var d := ColorRect.new()
		d.color = Color("b89f7c")
		d.position = at + Vector2(x, 0)
		d.size = Vector2(1, 1)
		book.add_child(d)


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open() -> void:
	_take_photo()
	var h: float = game.clock.hour
	var part := "清晨" if h < 9.0 and h >= 5.0 else ("白天" if h < 17.0 and h >= 9.0 else ("傍晚" if h < 19.5 and h >= 17.0 else "夜里"))
	(book.get_node("When") as Label).text = "晴　%s %02d:%02d" % [part, int(h), int(fmod(h, 1.0) * 60.0)]
	is_open = true
	visible = true
	game.sfx("page", -2.0)
	get_tree().root.set_meta("ui_open", true)
	if _tween:
		_tween.kill()
	book.position.y = 66
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(book, "position:y", 52.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(book, "modulate:a", 1.0, 0.12)
	_tween.tween_property(veil, "color:a", 0.55, 0.18)


func _take_photo() -> void:
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	var center := Vector2(320, 200)
	if is_instance_valid(game.hero):
		center = game.hero.get_global_transform_with_canvas().origin
		if game.hero.seated:
			center += Vector2(14, 0)
	var r := Rect2i(int(center.x) - 90, int(center.y) - 62, 156, 78)
	r.position.x = clampi(r.position.x, 0, img.get_width() - r.size.x)
	r.position.y = clampi(r.position.y, 0, img.get_height() - r.size.y)
	photo.texture = ImageTexture.create_from_image(img.get_region(r))


func close() -> void:
	game.sfx("book_close", -4.0)
	is_open = false
	get_tree().root.set_meta("ui_open", false)
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(book, "position:y", 62.0, 0.12).set_ease(Tween.EASE_IN)
	_tween.tween_property(book, "modulate:a", 0.0, 0.12)
	_tween.tween_property(veil, "color:a", 0.0, 0.12)
	_tween.chain().tween_callback(func(): visible = is_open)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_TAB or (is_open and event.keycode == KEY_ESCAPE):
		toggle()
		get_viewport().set_input_as_handled()
	elif is_open and event.keycode in [KEY_LEFT, KEY_A]:
		_select(_selected - 1)
		get_viewport().set_input_as_handled()
	elif is_open and event.keycode in [KEY_RIGHT, KEY_D]:
		_select(_selected + 1)
		get_viewport().set_input_as_handled()
