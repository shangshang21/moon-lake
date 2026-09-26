extends Node2D
## Moon Lake prototype. Keys: WASD move, E sit/stand, T fast-forward time,
## [ ] hour -/+ 1, L cycle water level, H collision view, F11 fullscreen.
## QA flags (after --): --qa-hour=H --qa-level=L --qa-pos=X,Y --qa-sit
## --qa-debug --qa-wait=N --qa-shot=PATH (captures the native 640x360 frame).

const LAKE_SCRIPT := preload("res://scripts/lake.gd")
const HERO_SCRIPT := preload("res://scripts/hero.gd")
const SKY := preload("res://scripts/sky.gd")
const LEVELS := [0.38, 0.5, 0.62]

var lake: Node2D
var hero: CharacterBody2D
var sky: CanvasModulate
var hour := 11.0
var hours_per_second := 1.0 / 12.0
var fast := false
var level_index := 1
var hud: Label
var hud_timer := 0.0
var qa_shot := ""
var qa_wait := 30
var frames := 0


func _ready() -> void:
	var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/layout.json"))
	var sprites: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites.json"))
	sky = CanvasModulate.new()
	add_child(sky)
	hero = HERO_SCRIPT.new()
	hero.name = "Hero"
	hero.position = Vector2(layout["entry"][0], layout["entry"][1])
	lake = LAKE_SCRIPT.new()
	lake.name = "Lake"
	lake.setup(layout, sprites, hero)
	add_child(hero)
	add_child(lake)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Label.new()
	hud.position = Vector2(6, 4)
	hud.add_theme_font_size_override("font_size", 8)
	hud.add_theme_color_override("font_color", Color("f9e6cf"))
	hud.add_theme_color_override("font_outline_color", Color("1c121c"))
	hud.add_theme_constant_override("outline_size", 2)
	layer.add_child(hud)
	_apply_qa()
	_update_time()
	_flash_hud()


func _apply_qa() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-hour="):
			hour = float(arg.trim_prefix("--qa-hour="))
		elif arg.begins_with("--qa-level="):
			lake.set_level_now(float(arg.trim_prefix("--qa-level=")))
		elif arg.begins_with("--qa-pos="):
			var xy := arg.trim_prefix("--qa-pos=").split(",")
			hero.position = Vector2(float(xy[0]), float(xy[1]))
			hero.z_index = int(hero.position.y)
		elif arg == "--qa-sit":
			hero.sit(lake.sit_spot(), int(lake.bench_foot.y) + 2)
		elif arg == "--qa-debug":
			lake.set_debug(true)
		elif arg.begins_with("--qa-wait="):
			qa_wait = int(arg.trim_prefix("--qa-wait="))
		elif arg.begins_with("--qa-shot="):
			qa_shot = arg.trim_prefix("--qa-shot=")
	if not qa_shot.is_empty():
		hours_per_second = 0.0


func _process(delta: float) -> void:
	hour = fposmod(hour + delta * hours_per_second * (24.0 if fast else 1.0), 24.0)
	_update_time()
	hud_timer -= delta
	hud.visible = hud_timer > 0.0 or fast
	frames += 1
	if not qa_shot.is_empty() and frames == qa_wait:
		var err := get_viewport().get_texture().get_image().save_png(qa_shot)
		print("MOON_LAKE_SHOT=", qa_shot, " ERROR=", err)
		get_tree().quit()


func _update_time() -> void:
	var sun: float = SKY.sun_at(hour)
	sky.color = SKY.color_at(hour)
	lake.update_time(hour, sun)
	hud.text = "%02d:%02d   水位 %s%s" % [int(hour), int(fmod(hour, 1.0) * 60.0), ["低", "中", "高"][level_index], "   ▶▶" if fast else ""]


func _flash_hud() -> void:
	hud_timer = 3.0


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_E, KEY_SPACE:
			if hero.is_seated:
				hero.stand(lake.stand_spot())
			elif lake.near_bench(hero.position):
				hero.sit(lake.sit_spot(), int(lake.bench_foot.y) + 2)
		KEY_T:
			fast = not fast
		KEY_BRACKETLEFT:
			hour = fposmod(hour - 1.0, 24.0)
			_flash_hud()
		KEY_BRACKETRIGHT:
			hour = fposmod(hour + 1.0, 24.0)
			_flash_hud()
		KEY_L:
			level_index = (level_index + 1) % LEVELS.size()
			lake.set_level_target(LEVELS[level_index])
			_flash_hud()
		KEY_H:
			lake.set_debug(not lake.debug_layer.visible)
		KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		KEY_ESCAPE:
			get_tree().quit()
