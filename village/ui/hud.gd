extends Node2D
## 右上角的天色钟盘：日月沿着弧线走，天空跟着变色；旁边两张小纸签写时间和日子。
## 一直显示，不用按键去找。

const DIGITS := "0123456789:"
var game: Node
var frame_tex: Texture2D
var digits_tex: Texture2D
var tag_tex: Texture2D
var season_tex: Texture2D
var sky_tex: ImageTexture
var _last_key := -1
var day := 3
var season := 0
var _coins := -1
var _where := ""
var _jingle := 0.0                 # 铜板刚变过，再显示几秒


func _ready() -> void:
	frame_tex = load("res://village/art/ui/dial_frame.png")
	digits_tex = load("res://village/art/ui/digits.png")
	tag_tex = load("res://village/art/ui/tag_time.png")
	season_tex = load("res://village/art/ui/seasons.png")
	sky_tex = ImageTexture.new()
	game.view_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	# 坐下的时候钟盘慢慢淡出，把画面让给景色
	var want := 0.0 if game.hero.seated else 1.0
	modulate.a = move_toward(modulate.a, want, delta * 1.5)
	if _coins != game.market.purse or _where != game.region_id:
		if _coins >= 0 and _coins != game.market.purse:
			_jingle = 3.0
		_coins = game.market.purse
		_where = game.region_id
		queue_redraw()
	if _jingle > 0.0:
		_jingle -= delta
		if _jingle <= 0.0:
			queue_redraw()
	var key := int(game.clock.hour * 6.0)        # 每 10 分钟重画一次
	if key != _last_key:
		_last_key = key
		_redraw_sky(game.clock.hour)
		queue_redraw()


func _redraw_sky(hour: float) -> void:
	var img := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	var night: float = game.SKY.night_at(hour)
	hour = game.SKY.sun_hour(hour)
	var sky := Color("6a93ab")
	if night > 0.85:
		sky = Color("15253e")
	elif night > 0.45:
		sky = Color("254364")
	elif (hour > 17.0 and hour < 19.5) or (hour > 5.0 and hour < 7.0):
		sky = Color("e08a3c") if hour > 12.0 else Color("b49abd")
	var ground := Color("36513a") if night < 0.5 else Color("1d2b29")
	var c := Vector2(13, 13)
	for y in range(26):
		for x in range(26):
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= 12.6:
				img.set_pixel(x, y, sky if y < 17 else ground)
	if night > 0.6:
		for s in [Vector2i(5, 8), Vector2i(18, 5), Vector2i(21, 11), Vector2i(9, 4)]:
			img.set_pixel(s.x, s.y, Color("d7e6dc"))
	img.set_pixel(1, 17, Color(0, 0, 0, 0))
	for x in range(2, 25):
		if Vector2(x + 0.5, 17.5).distance_to(c) <= 12.6:
			img.set_pixel(x, 17, Color("467046") if night < 0.5 else Color("283d33"))
	# 太阳 6–18 点、月亮 18–6 点，沿半圆从左走到右。
	var is_sun := hour >= 6.0 and hour < 18.0
	var t := (hour - 6.0) / 12.0 if is_sun else fposmod(hour - 18.0, 24.0) / 12.0
	var a := PI * (1.0 - t)
	var p := c + Vector2(cos(a) * 9.0, -sin(a) * 9.0 + 3.0)
	var body := Color("ffe08f") if is_sun else Color("fbf8ee")
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var q := Vector2i(int(p.x) + dx, int(p.y) + dy)
			if Vector2(dx, dy).length() <= 2.3 and q.y < 17 and q.x >= 0 and q.x < 26 and q.y >= 0:
				img.set_pixel(q.x, q.y, body)
	if not is_sun:
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				var q := Vector2i(int(p.x) + dx + 1, int(p.y) + dy - 1)
				if Vector2(dx, dy).length() <= 1.8 and q.y < 17 and q.x >= 0 and q.x < 26 and q.y >= 0:
					img.set_pixel(q.x, q.y, sky)
	sky_tex.set_image(img)


func _digits(text: String, at: Vector2) -> void:
	var x := at.x
	for ch in text:
		var i := DIGITS.find(ch)
		if ch == ":":
			x -= 1
		if i >= 0:
			draw_texture_rect_region(digits_tex, Rect2(x, at.y, 4, 6), Rect2(i * 5, 0, 4, 6))
		x += 5 if ch != ":" else 3


func _draw() -> void:
	var right: float = game.view.x - 6.0
	var dial_at := Vector2(right - 34, 5)
	draw_texture(sky_tex, dial_at + Vector2(4, 4))
	draw_texture(frame_tex, dial_at)
	var h := int(game.clock.hour)
	var m := int(fmod(game.clock.hour, 1.0) * 60.0) / 10 * 10
	var tag_at := Vector2(dial_at.x - 30, 9)
	draw_texture(tag_tex, tag_at)
	_digits("%02d:%02d" % [h, m], tag_at + Vector2(4, 2))
	var day_at := Vector2(dial_at.x - 30, 22)
	draw_texture(tag_tex, day_at)
	draw_texture_rect_region(season_tex, Rect2(day_at.x + 2, day_at.y + 2, 7, 7), Rect2(season * 7, 0, 7, 7))
	_digits("%d" % game.clock.day, day_at + Vector2(12, 2))
	if game.region_id == "lane" or _jingle > 0.0:              # 兜里的铜板：到了村口才掏出来看
		var at := Vector2(tag_at.x - 29, 9)
		draw_texture(tag_tex, at)
		for r in [[Rect2(3, 1, 5, 9), "8a4f2a"], [Rect2(1, 3, 9, 5), "8a4f2a"], [Rect2(2, 2, 7, 7), "8a4f2a"], [Rect2(3, 2, 5, 7), "d9964a"], [Rect2(2, 3, 7, 5), "d9964a"], [Rect2(3, 2, 3, 1), "f4cf84"], [Rect2(2, 3, 1, 3), "f4cf84"], [Rect2(4, 4, 3, 3), "8a4f2a"], [Rect2(5, 5, 1, 1), "3a2422"]]:
			draw_rect(Rect2(at + r[0].position, r[0].size), Color(r[1]))
		_digits(str(game.market.purse), at + Vector2(12, 2))
