extends Node
## 新手村的入口。负责：时钟、区域切换、三层画面（世界 / HUD / 界面）和黑场过渡。
## 区域是可替换的：以后加新地图，只要在 REGIONS 里登记一个脚本。

const CLOCK := preload("res://village/core/clock.gd")
const ACTOR := preload("res://village/actors/actor.gd")
const DOG := preload("res://village/actors/dog.gd")
const HUD := preload("res://village/ui/hud.gd")
const JOURNAL := preload("res://village/ui/journal.gd")
const FARM := preload("res://village/core/farm.gd")
const HOTBAR := preload("res://village/ui/hotbar.gd")
const SKY := preload("res://village/core/sky.gd")
const SAVE := preload("res://village/core/save.gd")
const WEATHER := preload("res://village/core/weather.gd")
const NATURE := preload("res://village/core/nature.gd")
const FOLK := preload("res://village/core/folk.gd")
const MARKET := preload("res://village/core/market.gd")
const PARTY := preload("res://village/core/party.gd")
const TOUCH := preload("res://village/ui/touch.gd")
const REGIONS := {
	"moon_lake": "res://village/regions/moon_lake/moon_lake.gd",
	"yard": "res://village/regions/yard/yard.gd",
	"cottage": "res://village/regions/cottage/cottage.gd",
	"lane": "res://village/regions/lane/lane.gd",
}

var clock: Node
var nature: Node
var folk: Node
var market: Node                 # 村口小馆子的账
var party: Node
var hero: CharacterBody2D
var journal: Control
var farm: Node
var hotbar: Node2D
var partner: CharacterBody2D
var dog: CharacterBody2D
var world: Node2D
var region: Node2D
var region_id := ""
var sky_tint: CanvasModulate
var hud_layer: CanvasLayer
var ui_layer: CanvasLayer
var fade: ColorRect
var light_rect: ColorRect          # 盖住整个世界的灯光层（在 HUD 下面）
var qa := {}
var view := Vector2(640, 360)     # 镜头看得到多大一块（游戏像素），跟着屏幕的形状变
signal view_changed
var touch_dir := Vector2.ZERO    # 触屏摇杆的方向（-1..1）
var fish_best := {}              # 每种鱼钓到过的最大尺寸
var snowy := false              # 今天下不下雪，进游戏时定一次
var saving := false             # 正常开游戏才读写存档；带测试参数时不碰
var _frames := 0


func _ready() -> void:
	_parse_args()
	_parse_url()
	snowy = WEATHER.snowy(qa)
	get_tree().root.size_changed.connect(_fit)
	_fit()
	clock = CLOCK.new()
	clock.name = "Clock"
	add_child(clock)
	if qa.has("hour"):
		clock.set_hour(float(qa["hour"]))
	if qa.has("shot"):
		clock.paused = true
	nature = NATURE.new()
	nature.name = "Nature"
	add_child(nature)
	nature.setup(self)
	folk = FOLK.new()
	folk.name = "Folk"
	add_child(folk)
	folk.setup(self)
	farm = FARM.new()
	farm.name = "Farm"
	add_child(farm)
	clock.day_changed.connect(func(_d): farm.new_day())
	party = PARTY.new()
	party.name = "Party"
	add_child(party)
	party.setup(self)
	market = MARKET.new()
	market.name = "Market"
	add_child(market)
	market.setup(self)
	world = Node2D.new()
	world.name = "World"
	add_child(world)
	sky_tint = CanvasModulate.new()
	world.add_child(sky_tint)
	var light_layer := CanvasLayer.new()
	light_layer.layer = 5
	add_child(light_layer)
	light_rect = ColorRect.new()
	light_rect.size = view
	light_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lm := ShaderMaterial.new()
	lm.shader = load("res://village/shaders/light.gdshader")
	light_rect.material = lm
	light_layer.add_child(light_rect)
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	add_child(hud_layer)
	var hud := HUD.new()
	hud.game = self
	hud.season = [3, 3, 0, 0, 0, 1, 1, 1, 2, 2, 2, 3][nature.month - 1]
	hud_layer.add_child(hud)
	hotbar = HOTBAR.new()
	hotbar.game = self
	hud_layer.add_child(hotbar)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 20
	add_child(ui_layer)
	journal = JOURNAL.new()
	journal.game = self
	ui_layer.add_child(journal)
	var touch_layer := CanvasLayer.new()
	touch_layer.layer = 30
	add_child(touch_layer)
	var touch := TOUCH.new()
	touch.game = self
	touch_layer.add_child(touch)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 50
	add_child(fade_layer)
	fade = ColorRect.new()
	fade.color = Color(0.09, 0.08, 0.12, 0.0)
	fade.size = view
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade)
	hero = ACTOR.new()
	hero.name = "Feng"
	hero.sheet_name = "hero"
	hero.controlled = true
	partner = ACTOR.new()
	partner.name = "Yue"
	partner.sheet_name = "moon"
	partner.leader = hero
	dog = DOG.new()
	dog.name = "Dog"
	dog.game = self
	_fit()
	_save_when_hidden()
	saving = qa.is_empty() or qa.has("save")
	if qa.has("fresh"):
		SAVE.erase()
	var resume := SAVE.read(self) if saving else {}
	if not resume.is_empty():
		journal.refresh()
		go_to(resume["region"], "")
		hero.position = resume["pos"]
		hero.facing = resume["facing"]
		partner.position = hero.position + Vector2(-22, -4)
		partner.facing = hero.facing
		dog.joined = true
		dog.arrive()
		if region.has_method("snap_camera"):
			region.snap_camera()
	else:
		go_to(String(qa.get("region", "moon_lake")), "")
	clock.minute_changed.connect(_on_minute)
	_apply_qa()


## 网页切到后台、手机锁屏时先存一份：那之后页面随时可能被系统收走。
var _on_hidden                                   # 得有人拿着它，不然回调会被回收


func _save_when_hidden() -> void:
	if not OS.has_feature("web"):
		return
	_on_hidden = JavaScriptBridge.create_callback(func(_args):
		if String(str(JavaScriptBridge.eval("document.visibilityState", true))) == "hidden":
			save_game())
	JavaScriptBridge.get_interface("document").addEventListener("visibilitychange", _on_hidden)


## 画面铺满任何形状的屏幕：先定一个整数放大倍数，让短边落在 270～450 像素之间，
## 再用“屏幕 ÷ 倍数”当镜头大小。竖着拿看到的是一长条，横着拿看到的是一宽条，像素始终方方正正。
func _fit() -> void:
	var root := get_tree().root
	var win := Vector2(root.size)
	if qa.has("view"):
		var xy := String(qa["view"]).split("x")
		win = Vector2(float(xy[0]), float(xy[1])) * 2.0
	if win.x < 16 or win.y < 16:
		return
	var short := minf(win.x, win.y)
	var k := maxf(1.0, roundf(short / (380.0 if win.x > win.y else 320.0)))      # 横着的屏幕看得远一点
	while k > 1.0 and short / k < 270.0:
		k -= 1.0
	while win.y / k > 720.0 or win.x / k > 1280.0:      # 特别长的手机屏：再放大一档，别超出地图露黑边
		k += 1.0
	view = (win / k).floor().clamp(Vector2(160, 160), Vector2(1280, 720))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	root.content_scale_size = Vector2i(view)
	if fade:
		fade.size = view
		light_rect.size = view
	if journal and ui_layer:       # 手账是一本摊开的书，窄屏上整本缩小放进来
		var tall := view.x < 432.0 and view.y >= 516.0
		journal.arrange(tall)
		var s := 1.0 if tall else minf(1.0, minf((view.x - 8.0) / 424.0, (view.y - 16.0) / 260.0))
		ui_layer.scale = Vector2(s, s)
		ui_layer.offset = (view / 2.0 - (Vector2(222, 302) if tall else Vector2(320, 182)) * s).round()
	if is_instance_valid(region) and region.has_method("snap_camera") and region.camera:
		region.snap_camera()
	view_changed.emit()


func _on_minute(_h: int, m: int) -> void:
	if nature.drops > 0.25 and nature.wet > 0.6:
		farm.rain()
	if m == 0:
		save_game()


func is_night() -> bool:
	return SKY.night_at(clock.hour) > 0.5


func save_game() -> void:
	if saving:
		SAVE.write(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func _apply_qa() -> void:
	if qa.has("pos"):
		var xy := String(qa["pos"]).split(",")
		hero.position = Vector2(float(xy[0]), float(xy[1]))
		partner.position = hero.position + Vector2(-26, -4)
	if qa.has("face"):
		hero.facing = int(qa["face"])
		partner.facing = int(qa["face"])
	if qa.has("walk"):
		# 演示：沿给定的点走，例如 --walk=520,300;520,0
		var pts: Array[Vector2] = []
		for pair in String(qa["walk"]).split(";"):
			var xy := pair.split(",")
			pts.append(Vector2(float(xy[0]), float(xy[1])))
		hero.auto_path.assign(pts)
	if qa.has("fishdemo") and region.has_method("fish_demo"):
		region.fish_demo()
	if qa.has("farmdemo") and region.has_method("farm_demo"):
		region.farm_demo()
	if qa.has("demo"):
		# 演示：从小路走上来，走到长椅后面，坐下，过一会儿靠在一起。
		var e: Array = region.layout["entries"]["default"]
		hero.position = Vector2(e[0], e[1])
		partner.position = hero.position + Vector2(-12, 10)
		hero.auto_path.assign([Vector2(496, 640), Vector2(510, 590), Vector2(560, 566), Vector2(640, 556), Vector2(704, 552)])
	if qa.has("sit") and region.has_method("sit_together"):
		region.sit_together()
		if qa.has("lean"):
			partner.leaning = true
			hero.leaning = true
	if region.has_method("snap_camera"):
		region.snap_camera()


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--") and "=" in arg:
			var kv := arg.trim_prefix("--").split("=", true, 1)
			qa[kv[0]] = kv[1]
		elif arg.begins_with("--"):
			qa[arg.trim_prefix("--")] = true


## 网页地址后面可以指定天气、钟点、日子，例：?sky=storm&hour=17&date=4-20 。这样打开的是样板间，不碰存档。
func _parse_url() -> void:
	if not OS.has_feature("web"):
		return
	for key in ["sky", "hour", "date", "region"]:
		var v := String(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('%s')||''" % key, true)))
		if v == "" or v == "<null>" or v == "null":
			continue
		if key == "sky" and not NATURE.KINDS.has(v):
			continue
		if key == "date" and v.split("-").size() != 2:
			continue
		if key == "region" and not REGIONS.has(v):
			continue
		qa[key] = v
		qa["music"] = true
	match String(str(JavaScriptBridge.eval("new URLSearchParams(location.search).get('at')||''", true))):
		"fisher":                                  # 直接站到湖对岸
			qa["pos"] = "1184,226"
			qa["face"] = "1"
			qa["music"] = true
		"bench":                                   # 直接坐在长椅上
			qa["pos"] = "704,552"
			qa["bench"] = true
			qa["music"] = true
		"shop":                                    # 直接站到村口的馆子跟前
			qa["region"] = "lane"
			qa["pos"] = "664,430"
			qa["face"] = "1"
			qa["music"] = true
	if String(qa.get("sky", "")) in ["rain", "storm"] and not qa.has("date"):
		qa["date"] = "4-20"
		qa["snow"] = "0"


func go_to(id: String, entry: String) -> void:
	if is_instance_valid(region):
		for a in [hero, partner, dog]:
			if a.get_parent() == region:
				region.remove_child(a)
		region.queue_free()
	if is_instance_valid(partner) and partner.has_method("cancel_errand"):
		partner.cancel_errand()
	region_id = id
	region = (load(REGIONS[id]) as GDScript).new()
	region.name = id
	region.set("game", self)
	world.add_child(region)
	for a in [hero, partner, dog]:
		if a.get_parent():
			a.get_parent().remove_child(a)
		region.add_child(a)
	if region.has_method("enter"):
		region.enter(entry)
	dog.arrive()


## 音效留位：每个关键时刻都调这里，名字就是要配的声音。现在只记录，最后统一配。
var sfx_log: Array[String] = []


var _players: Array[AudioStreamPlayer] = []
var _amb: Dictionary = {}        # 名字 -> AudioStreamPlayer（循环环境声）


func sfx(name: String, volume_db := 0.0, pitch_jitter := 0.06) -> void:
	sfx_log.append(name)
	if qa.has("sfxlog"):
		print("SFX ", name)
	var path := "res://village/audio/%s.wav" % name
	if not ResourceLoader.exists(path):
		return
	var p: AudioStreamPlayer = null
	for q in _players:
		if not q.playing:
			p = q
			break
	if p == null:
		p = AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	p.stream = load(path)
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


## 环境声：每个区域报一张 {名字: 音量 0..1}，这里负责淡入淡出。
func set_ambience(levels: Dictionary) -> void:
	for name in levels.keys():
		if not _amb.has(name):
			var p := AudioStreamPlayer.new()
			var st: AudioStreamWAV = load("res://village/audio/%s.wav" % name)
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = st.get_length() * 22050
			p.stream = st
			p.volume_db = -60
			add_child(p)
			p.play()
			_amb[name] = p
	for name in _amb.keys():
		var target: float = levels.get(name, 0.0)
		var p: AudioStreamPlayer = _amb[name]
		var want := linear_to_db(maxf(0.0001, target * 0.8))
		p.volume_db = lerpf(p.volume_db, want, 0.05)


## 背景音乐：一首放完就停，隔半分钟到一分多钟再放下一首（白天八音盒，夜里钢琴）。
## 按 M 开关。带测试参数时默认不放（--music 可以打开）。
var _music: AudioStreamPlayer
var _music_wait := 6.0
var _radio := false                      # 现在放的是不是馆子那首
var _fading := 0.0
var music_on := true


func _music_tick(delta: float) -> void:
	if not music_on or (not qa.is_empty() and not qa.has("music")):
		return
	if _music == null:
		_music = AudioStreamPlayer.new()
		_music.volume_db = -13.0
		add_child(_music)
		_music.finished.connect(func(): _music_wait = randf_range(35.0, 80.0))
	var shop: bool = region_id == "lane" and market.open(clock.hour)      # 馆子里开着收音机，换那一首
	if _music.playing and shop != _radio and _fading <= 0.0:
		_fading = 1.4
	if _fading > 0.0:
		_fading -= delta
		_music.volume_db -= delta * 26.0
		if _fading <= 0.0:
			_music.stop()
			_music_wait = 0.6 if shop else 14.0
	elif _radio and region_id == "lane":                                  # 离窗口越远，声音越小
		var far: float = clampf(hero.position.distance_to(region.counter()) / 520.0, 0.0, 1.0)
		_music.volume_db = lerpf(_music.volume_db, lerpf(-12.0, -23.0, far), minf(1.0, delta * 3.0))
	if _music.playing:
		return
	if shop and not _radio:
		_music_wait = minf(_music_wait, 1.2)
	_music_wait -= delta
	if _music_wait > 0.0:
		return
	_music_wait = 9999.0
	_radio = shop
	_music.volume_db = -14.0 if shop else -13.0
	_music.stream = load("res://village/audio/%s.ogg" % ("bgm_shop" if shop else ("bgm_night" if is_night() else "bgm_day")))
	_music.play()
	if qa.has("sfxlog"):
		print("MUSIC ", _music.stream.resource_path, " ", _music.stream.get_length())


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		music_on = not music_on
		if not music_on and _music:
			var t := create_tween()
			t.tween_property(_music, "volume_db", -60.0, 0.8)
			t.tween_callback(func(): _music.stop(); _music.volume_db = -9.0; _music_wait = 3.0)
		else:
			_music_wait = 1.0
		toast("音乐：开" if music_on else "音乐：关")


## 屏幕下方一行小字提示，两秒后淡出。
var _toast: Label


func toast(text: String) -> void:
	if text == "":
		return
	if _toast == null:
		_toast = load("res://village/ui/fonts.gd").label("", Color("f6eedb"))
		_toast.add_theme_color_override("font_outline_color", Color("17151f"))
		_toast.add_theme_constant_override("outline_size", 2)
		_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_toast.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		hud_layer.add_child(_toast)
	_toast.text = text
	_toast.size = Vector2(view.x - 24, 16)
	_toast.position = Vector2(12, view.y - 74)
	_toast.modulate.a = 1.0
	var t := create_tween()
	t.tween_interval(1.8)
	t.tween_property(_toast, "modulate:a", 0.0, 0.4)


## 睡觉：慢慢黑下去，时钟拨到第二天早上，再亮起来。
func sleep_until(hour: float) -> void:
	var t := create_tween()
	t.tween_property(fade, "color:a", 1.0, 0.8)
	t.tween_interval(0.6)
	t.tween_callback(func():
		var slept := fposmod(hour - clock.hour, 24.0)
		clock.sleep_to(hour)
		nature.catch_up(slept)                 # 睡一觉，外面真的过了一夜
		nature.rebuild_snowman()
		save_game())
	t.tween_property(fade, "color:a", 0.0, 0.8)


## 走到出口：黑场 0.18 秒，换地方，再亮起来。
func travel(id: String, entry: String) -> void:
	var t := create_tween()
	if id == "cottage" or region_id == "cottage":
		sfx("door", -4.0)
	t.tween_property(fade, "color:a", 1.0, 0.18)
	t.tween_callback(func(): go_to(id, entry); save_game())
	t.tween_property(fade, "color:a", 0.0, 0.22)


## 阴天、下雨下雪的天色：暗一点，冷一点，灰一点。
func _gloomy(c: Color) -> Color:
	var g: float = nature.gloom()
	var grey := c.get_luminance()
	return c.lerp(Color(grey * 0.80, grey * 0.86, grey * 0.96), g * 0.75)


## 把当前区域登记的灯换算成屏幕位置，交给灯光层。最多 16 盏，屏幕外的不算。
func _light() -> void:
	if not is_instance_valid(region) or region.get("lamps") == null or region.camera == null:
		return
	var night := SKY.night_at(clock.hour)
	var spots := PackedVector4Array()
	var hues := PackedVector3Array()
	var corner: Vector2 = region.camera.position - (view / 2.0).floor()
	var frame := Rect2(Vector2.ZERO, view)
	for l in region.lamps:
		var p: Vector2 = l["at"] - corner
		var power: float = l["power"] * l["flicker"] * region.lamp_level
		if power > 0.01 and spots.size() < 16 and frame.grow(l["radius"]).has_point(p):
			spots.append(Vector4(p.x, p.y, l["radius"], power))
			hues.append(l["hue"])
	var m := light_rect.material as ShaderMaterial
	m.set_shader_parameter("count", spots.size())
	spots.resize(16)
	hues.resize(16)
	m.set_shader_parameter("lamp", spots)
	m.set_shader_parameter("hue", hues)
	m.set_shader_parameter("view", view)
	m.set_shader_parameter("ambient", Vector3(sky_tint.color.r, sky_tint.color.g, sky_tint.color.b))
	m.set_shader_parameter("snow", smoothstep(0.5, 4.0, nature.snow_average()) if region_id != "cottage" else 0.0)
	var out_here := region_id != "cottage"
	m.set_shader_parameter("flash", nature.flash * (0.75 if out_here else 0.18))
	m.set_shader_parameter("origin", corner)
	m.set_shader_parameter("clouds", smoothstep(0.02, 0.10, nature.cloud) * (1.0 - smoothstep(0.55, 0.80, nature.cloud)) * (1.0 - night) if out_here else 0.0)
	m.set_shader_parameter("shine", clampf(nature.wet * 1.4 - 0.5, 0.0, 1.0) * (1.0 - smoothstep(0.0, 1.2, nature.snow_average())) if out_here else 0.0)
	m.set_shader_parameter("vignette", 0.08 + 0.18 * night)
	var outside: bool = region_id != "cottage"
	RenderingServer.global_shader_parameter_set("moon_rim", smoothstep(0.55, 0.95, night) if outside else 0.0)


func _process(_delta: float) -> void:
	sky_tint.color = region.tint(clock.hour) if is_instance_valid(region) and region.has_method("tint") else _gloomy(SKY.color_at(clock.hour))
	if is_instance_valid(region) and region.has_method("set_time"):
		region.set_time(clock.hour, SKY.night_at(clock.hour))
	if is_instance_valid(region) and region.has_method("ambience"):
		set_ambience(region.ambience(SKY.night_at(clock.hour)))
	_light()
	_frames += 1
	_music_tick(_delta)
	if qa.has("press"):
		# 例：--press=E@60;E@200  在第 60 帧和第 200 帧各按一次 E
		for item in String(qa["press"]).split(";"):
			var kv := item.split("@")
			if int(kv[1]) == _frames:
				var ev := InputEventKey.new()
				ev.keycode = OS.find_keycode_from_string(kv[0])
				ev.pressed = true
				Input.parse_input_event(ev)
				var up := ev.duplicate()
				up.pressed = false
				Input.parse_input_event(up)
	if qa.has("touchdemo"):
		# 测试触屏：第 40 帧按下左下，往右上拖，按到第 200 帧松开
		if _frames == 40:
			var t := InputEventScreenTouch.new()
			t.index = 0
			t.position = Vector2(80, 292)
			t.pressed = true
			Input.parse_input_event(t)
		elif _frames > 40 and _frames < 200:
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.position = Vector2(80, 292) + Vector2(1, -0.4) * minf(40.0, float(_frames - 40))
			Input.parse_input_event(d)
		elif _frames == 200:
			var t := InputEventScreenTouch.new()
			t.index = 0
			t.position = Vector2(120, 276)
			t.pressed = false
			Input.parse_input_event(t)
	if qa.has("journal") and _frames == int(qa.get("journal_at", int(qa.get("wait", 90)) - 30)):
		journal.open()
	if qa.has("bench") and _frames > 40 and region_id == "moon_lake":
		qa.erase("bench")
		region.sit_together()
	if qa.has("demo") and hero.auto_path.is_empty() and not hero.seated and _frames > 30:
		region.sit_together()
	if qa.has("gif") and _frames >= int(qa.get("wait", 30)) and _frames % int(qa.get("every", 3)) == 0:
		var n := (_frames - int(qa.get("wait", 30))) / int(qa.get("every", 3))
		if n < int(qa.get("count", 120)):
			get_viewport().get_texture().get_image().save_png("%s/f%04d.png" % [qa["gif"], n])
		else:
			get_tree().quit()
	if qa.has("shot") and _frames == int(qa.get("wait", 90)):
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(qa["shot"]))
		print("SHOT ", qa["shot"], " ", img.get_size())
		save_game()
		get_tree().quit()
