extends Node2D
## Moon Lake world: ground, baked terrain + simulated flow, water, props,
## reflections, moon, fireflies and the bench. Everything is placed from
## data/layout.json and data/sprites.json, the same files the art bakers use,
## so a visible edge is always the physical edge.

const WATER_SHADER := preload("res://shaders/lake_water.gdshader")
const REFLECTION_SHADER := preload("res://shaders/water_reflection.gdshader")
const MOON_SHADER := preload("res://shaders/moon_reflection.gdshader")
const SWAY_SHADER := preload("res://shaders/reed_sway.gdshader")
const SHADOW_SHADER := preload("res://shaders/water_shadow.gdshader")
const LAMP_SHADER := preload("res://shaders/lamp_glow.gdshader")

const SIZE := Vector2i(640, 360)
const HIGH_MARK := 0.66
const LEVEL_RANGE := Vector2(0.36, 0.64)
const LEVEL_SPEED := 0.1
const COLLISION_DEPTH := 0.02

var layout: Dictionary
var sprites: Dictionary
var heights := PackedFloat32Array()
var stream_surface := PackedFloat32Array()
var flow_x := PackedFloat32Array()
var flow_y := PackedFloat32Array()
var field_texture: ImageTexture
var water_material: ShaderMaterial
var moon_material: ShaderMaterial
var level_materials: Array[ShaderMaterial] = []
var bodies: Array[StaticBody2D] = []
var water_bodies: Array[StaticBody2D] = []
var lantern_glows: Array[ShaderMaterial] = []
# Foam: hand-drawn sprites (clumps, streaks) that move as rigid pieces at
# 12 steps per second along the simulated flow, like hand-animated pixel
# art, and only where water really foams: below the cascade, at the mouth
# (two trailing bands) and along the banks of fast water.
const FOAM_TICK := 1.0 / 12.0
const FOAM_MAX := 90
var foam: Array[Dictionary] = []
var foam_layer: Node2D
var foam_sheet: Texture2D
var foam_rows: Dictionary
var foam_cell := 12
var foam_rng := RandomNumberGenerator.new()
var foam_clock := 0.0
var foam_ticks := 0
var cascade_points := PackedVector2Array()
var bank_points := PackedVector2Array()
var mouth_points := PackedVector2Array()
var emit_timers := {"cascade": 0.0, "mouth": 0.0, "bank": 0.0}
var lantern_glass: Array[Sprite2D] = []
var fireflies: CPUParticles2D
var hero: CharacterBody2D
var hero_reflection: Sprite2D
var hero_reflection_material: ShaderMaterial
var debug_layer: Node2D
var level := 0.5
var level_target := 0.5
var collision_level := -1.0
var dock_walk: Rect2
var bench_foot: Vector2


func setup(p_layout: Dictionary, p_sprites: Dictionary, p_hero: CharacterBody2D) -> void:
	layout = p_layout
	sprites = p_sprites
	hero = p_hero


func _ready() -> void:
	var ground := Sprite2D.new()
	ground.name = "Ground"
	ground.texture = load("res://assets/ground.png")
	ground.centered = false
	ground.z_index = -1000
	add_child(ground)
	_build_terrain()
	_build_moon()
	_build_props()
	_build_fireflies()
	_build_hero_reflection()
	_build_foam()
	_build_edges()
	debug_layer = Node2D.new()
	debug_layer.z_index = 3000
	debug_layer.visible = false
	debug_layer.draw.connect(_draw_debug)
	add_child(debug_layer)


# --- terrain ------------------------------------------------------------------

func _build_terrain() -> void:
	var raw := FileAccess.get_file_as_bytes("res://data/terrain.bin").to_float32_array()
	var count := SIZE.x * SIZE.y
	heights.resize(count)
	stream_surface.resize(count)
	flow_x.resize(count)
	flow_y.resize(count)
	for i in range(count):
		heights[i] = raw[i * 4]
		stream_surface[i] = raw[i * 4 + 1]
		flow_x[i] = raw[i * 4 + 2]
		flow_y[i] = raw[i * 4 + 3]
	var image := Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_RGBAF, raw.to_byte_array())
	field_texture = ImageTexture.create_from_image(image)
	var water := Sprite2D.new()
	water.name = "Water"
	water.texture = field_texture
	water.centered = false
	water.z_index = -950
	water_material = ShaderMaterial.new()
	water_material.shader = WATER_SHADER
	water_material.set_shader_parameter("field", field_texture)
	water_material.set_shader_parameter("high_mark", HIGH_MARK)
	water.material = water_material
	level_materials.append(water_material)
	add_child(water)
	var d: Array = layout["dock"]
	dock_walk = Rect2(d[0] + 2, d[1] - 20, d[2] - 4, d[3] + 20)
	_apply_level()
	_rebuild_water_collision(level)


func water_at(x: int, y: int, at_level: float) -> bool:
	if x < 0 or y < 0 or x >= SIZE.x or y >= SIZE.y:
		return false
	var i := y * SIZE.x + x
	return maxf(at_level, stream_surface[i]) - heights[i] > COLLISION_DEPTH


func height_at(at: Vector2) -> float:
	return heights[clampi(int(at.y), 0, SIZE.y - 1) * SIZE.x + clampi(int(at.x), 0, SIZE.x - 1)]


func _rebuild_water_collision(at_level: float) -> void:
	for body in water_bodies:
		bodies.erase(body)
		body.queue_free()
	water_bodies.clear()
	var count := SIZE.x * SIZE.y
	var alpha := PackedByteArray()
	alpha.resize(count * 2)
	for i in range(count):
		if maxf(at_level, stream_surface[i]) - heights[i] > COLLISION_DEPTH:
			alpha[i * 2 + 1] = 255
	var bitmap := BitMap.new()
	bitmap.create_from_image_alpha(Image.create_from_data(SIZE.x, SIZE.y, false, Image.FORMAT_LA8, alpha), 0.5)
	var dock_cut := _rect_points(dock_walk)
	for outline in bitmap.opaque_to_polygons(Rect2i(Vector2i.ZERO, SIZE), 0.5):
		for part in Geometry2D.clip_polygons(outline, dock_cut):
			# Clipper: outer boundaries counter-clockwise, holes clockwise.
			if not Geometry2D.is_polygon_clockwise(part):
				water_bodies.append(_add_body("Water", part))
	collision_level = at_level
	if is_instance_valid(debug_layer):
		debug_layer.queue_redraw()


func _apply_level() -> void:
	for material in level_materials:
		material.set_shader_parameter("level", level)


func set_level_now(value: float) -> void:
	level = clampf(value, LEVEL_RANGE.x, LEVEL_RANGE.y)
	level_target = level
	_apply_level()
	_rebuild_water_collision(level)


## Animate to a new level. Collision follows the higher of old and new until
## the water settles, so nobody walks onto water that is still receding.
func set_level_target(value: float) -> void:
	level_target = clampf(value, LEVEL_RANGE.x, LEVEL_RANGE.y)
	_rebuild_water_collision(maxf(level, level_target))


func _process(delta: float) -> void:
	_sync_hero_reflection()
	_step_foam(clampf(delta, 0.0, 0.05))
	if is_equal_approx(level, level_target):
		return
	level = move_toward(level, level_target, LEVEL_SPEED * delta)
	_apply_level()
	if is_equal_approx(level, level_target):
		_rebuild_water_collision(level_target)


# --- props ------------------------------------------------------------------------

func _sprite(name_key: String, at: Vector2, z: int, flip := false) -> Sprite2D:
	var spec: Dictionary = sprites[name_key]
	var s := Sprite2D.new()
	s.name = name_key
	s.texture = load(spec["file"])
	s.centered = false
	s.offset = -Vector2(spec["anchor"][0], spec["anchor"][1])
	s.position = at
	s.flip_h = flip
	if flip:
		s.offset.x = -(float(spec["size"][0]) - float(spec["anchor"][0]) - 1.0)
	s.z_index = z
	add_child(s)
	return s


func _build_props() -> void:
	var d: Array = layout["dock"]
	var dock := _sprite("dock", Vector2(d[0], d[1]), -920)
	dock.offset = Vector2.ZERO
	# Cast shadow on the water, east and south; drawn only where there is water.
	for r in [Rect2(d[0] + d[2], d[1] + 4, 3, d[3] + 3), Rect2(d[0] + 2, d[1] + d[3] + 7, d[2], 2)]:
		var img := Image.create(int(r.size.x), int(r.size.y), false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
		var shade := Sprite2D.new()
		shade.name = "DockShadow"
		shade.texture = ImageTexture.create_from_image(img)
		shade.centered = false
		shade.position = r.position
		shade.z_index = -936
		var sm := ShaderMaterial.new()
		sm.shader = SHADOW_SHADER
		sm.set_shader_parameter("field", field_texture)
		sm.set_shader_parameter("level", level)
		shade.material = sm
		level_materials.append(sm)
		add_child(shade)
	# Only the deck's front face reflects (a flat deck seen from above does not).
	var face := Sprite2D.new()
	face.texture = dock.texture
	face.region_enabled = true
	face.region_rect = Rect2(0, d[3], d[2], 3)
	face.centered = false
	face.offset = Vector2(0, -3)
	face.position = Vector2(d[0], d[1] + d[3] + 3)
	face.name = "DockFace"
	_reflect(face, d[1] + d[3] + 3, 10.0)
	face.queue_free()
	for tree in layout["trees"]:
		var at := Vector2(tree[1], tree[2])
		var s := _sprite("tree_" + String(tree[0]), at, int(at.y), bool(tree[3]))
		_reflect(s, at.y, 70.0)
		_add_ellipse(at + Vector2(0, -1), Vector2(5, 2.5))
	for b in layout["bushes"]:
		var at := Vector2(b[0], b[1])
		_reflect(_sprite("bush", at, int(at.y)), at.y, 30.0)
	for i in range(layout["rocks"].size()):
		var r: Array = layout["rocks"][i]
		var at := Vector2(r[0], r[1])
		_reflect(_sprite("rock" if i == 0 else "rock_small", at, int(at.y)), at.y, 14.0)
		_add_rect(Rect2(at.x - 5, at.y - 3, 10, 3))
	bench_foot = Vector2(layout["bench"][0], layout["bench"][1])
	_reflect(_sprite("bench", bench_foot, int(bench_foot.y)), bench_foot.y, 24.0)
	_add_rect(Rect2(bench_foot.x - 15, bench_foot.y - 7, 30, 7))
	for l in layout["lanterns"]:
		var at := Vector2(l[0], l[1])
		_reflect(_sprite("lantern", at, int(at.y)), at.y, 26.0)
		_add_rect(Rect2(at.x - 3, at.y - 2, 6, 2))
		# Glass is emissive: an unshaded overlay that fades in at dusk.
		var glass := Sprite2D.new()
		var img := Image.create(3, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color("ffeb57"))
		img.set_pixel(0, 0, Color("ffffff"))
		glass.texture = ImageTexture.create_from_image(img)
		glass.centered = false
		glass.position = at + Vector2(-1, -20)
		glass.z_index = int(at.y) + 1
		var emissive := CanvasItemMaterial.new()
		emissive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		glass.material = emissive
		add_child(glass)
		lantern_glass.append(glass)
		var glow_img := Image.create(80, 80, false, Image.FORMAT_RGBA8)
		glow_img.fill(Color.WHITE)
		var glow := Sprite2D.new()
		glow.name = "LampGlow"
		glow.texture = ImageTexture.create_from_image(glow_img)
		glow.position = at + Vector2(0, -8)
		glow.z_index = 2000
		var gm := ShaderMaterial.new()
		gm.shader = LAMP_SHADER
		glow.material = gm
		add_child(glow)
		lantern_glows.append(gm)
	var rng := RandomNumberGenerator.new()
	rng.seed = 915
	for r in layout["reeds"]:
		var at := Vector2(r[0], r[1])
		var s := _sprite("reeds_%d" % rng.randi_range(0, 3), at, int(at.y), rng.randf() < 0.5)
		var sway := ShaderMaterial.new()
		sway.shader = SWAY_SHADER
		sway.set_shader_parameter("phase", rng.randf_range(0.0, TAU))
		s.material = sway
		_reflect(s, at.y, 16.0)
	for p in layout["lily_pads"]:
		if water_at(int(p[0]), int(p[1]), LEVEL_RANGE.x - 0.04):
			_sprite("lily_flower" if bool(p[2]) else "lily", Vector2(p[0], p[1]), -925)


func _reflect(source: Sprite2D, foot_y: float, fade: float) -> void:
	var copy := source.duplicate() as Sprite2D
	copy.name = String(source.name) + "Reflection"
	copy.scale = Vector2(1, -1)
	copy.z_index = -935
	var m := ShaderMaterial.new()
	m.shader = REFLECTION_SHADER
	m.set_shader_parameter("field", field_texture)
	m.set_shader_parameter("level", level)
	m.set_shader_parameter("foot_y", foot_y)
	m.set_shader_parameter("fade_len", fade)
	copy.material = m
	level_materials.append(m)
	add_child(copy)


func _build_hero_reflection() -> void:
	hero_reflection = Sprite2D.new()
	hero_reflection.name = "HeroReflection"
	hero_reflection.texture = hero.sprite.texture if hero.sprite else load("res://assets/hero.png")
	hero_reflection.region_enabled = true
	hero_reflection.centered = false
	hero_reflection.scale = Vector2(1, -1)
	hero_reflection.z_index = -935
	hero_reflection_material = ShaderMaterial.new()
	hero_reflection_material.shader = REFLECTION_SHADER
	hero_reflection_material.set_shader_parameter("field", field_texture)
	hero_reflection_material.set_shader_parameter("fade_len", 20.0)
	hero_reflection.material = hero_reflection_material
	level_materials.append(hero_reflection_material)
	add_child(hero_reflection)


func _sync_hero_reflection() -> void:
	var body: Sprite2D = hero.sprite
	hero_reflection.visible = not hero.is_seated
	hero_reflection.region_rect = body.region_rect
	hero_reflection.flip_h = body.flip_h
	hero_reflection.offset = body.offset
	hero_reflection.position = hero.position
	hero_reflection_material.set_shader_parameter("foot_y", hero.position.y)


func _build_moon() -> void:
	var quad := Sprite2D.new()
	quad.name = "Moon"
	# A full-size quad texture, not a scaled 1x1: with vertex snapping on, a
	# scaled half-pixel offset would shove the quad off its centre.
	var img := Image.create(72, 56, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	quad.texture = ImageTexture.create_from_image(img)
	var m: Array = layout["moon"]
	quad.position = Vector2(m[0], m[1])
	quad.z_index = -933
	moon_material = ShaderMaterial.new()
	moon_material.shader = MOON_SHADER
	moon_material.set_shader_parameter("field", field_texture)
	moon_material.set_shader_parameter("center", Vector2(m[0], m[1]))
	quad.material = moon_material
	level_materials.append(moon_material)
	add_child(quad)


func _build_fireflies() -> void:
	fireflies = CPUParticles2D.new()
	var img := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	img.fill(Color("ffeb57"))
	fireflies.texture = ImageTexture.create_from_image(img)
	fireflies.amount = 22
	fireflies.lifetime = 7.0
	fireflies.preprocess = 7.0
	fireflies.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fireflies.position = Vector2(320, 130)
	fireflies.emission_rect_extents = Vector2(300, 70)
	fireflies.gravity = Vector2.ZERO
	fireflies.spread = 180.0
	fireflies.initial_velocity_min = 2.0
	fireflies.initial_velocity_max = 6.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0))
	ramp.set_color(1, Color(1, 1, 1, 0))
	ramp.add_point(0.25, Color(1, 1, 1, 1))
	ramp.add_point(0.5, Color(0.83, 0.99, 0.49, 0.3))
	ramp.add_point(0.75, Color(1, 1, 1, 1))
	fireflies.color_ramp = ramp
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	fireflies.material = unshaded
	fireflies.z_index = 1500
	fireflies.emitting = false
	add_child(fireflies)


func _radial_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 96
	t.height = 96
	return t


func update_time(hour: float, sun: float) -> void:
	var night := 1.0 - sun
	water_material.set_shader_parameter("sun", sun)
	moon_material.set_shader_parameter("night", smoothstep(0.85, 1.0, night))
	var lamp := lamp_at(hour)
	for glow in lantern_glows:
		glow.set_shader_parameter("strength", lamp)
	for glass in lantern_glass:
		glass.visible = lamp > 0.005
		glass.modulate.a = lamp
	fireflies.emitting = night > 0.6


# --- foam carried by the simulated flow ------------------------------------------

func _build_foam() -> void:
	foam_rng.seed = 77
	var spec: Dictionary = sprites["foam"]
	foam_sheet = load(spec["file"])
	foam_rows = spec["rows"]
	foam_cell = int(spec["cell"])
	foam_layer = Node2D.new()
	foam_layer.name = "Foam"
	foam_layer.z_index = -930
	foam_layer.draw.connect(_draw_foam)
	add_child(foam_layer)
	for y in range(1, SIZE.y - 1):
		for x in range(1, SIZE.x - 1):
			var i := y * SIZE.x + x
			if not water_at(x, y, level):
				continue
			var v := Vector2(flow_x[i], flow_y[i])
			var in_stream := stream_surface[i] > level
			if in_stream and v.length() > 1.0:
				var ahead := Vector2(x, y) + v.normalized() * 3.0
				var j := clampi(int(ahead.y), 0, SIZE.y - 1) * SIZE.x + clampi(int(ahead.x), 0, SIZE.x - 1)
				if stream_surface[i] - stream_surface[j] > 0.025:
					cascade_points.append(Vector2(x, y))
				var at_bank := not water_at(x + 1, y, level) or not water_at(x - 1, y, level) or not water_at(x, y + 1, level) or not water_at(x, y - 1, level)
				if at_bank and v.length() > 12.0:
					bank_points.append(Vector2(x, y))
			# the mouth: stream water whose next step downstream is lake water
			if in_stream and v.length() > 1.0:
				var next := Vector2(x, y) + v.normalized() * 2.0
				var k := clampi(int(next.y), 0, SIZE.y - 1) * SIZE.x + clampi(int(next.x), 0, SIZE.x - 1)
				if stream_surface[k] <= level:
					var bank := not water_at(x + 2, y, level) or not water_at(x - 2, y, level) or not water_at(x, y + 2, level) or not water_at(x, y - 2, level)
					if bank:
						mouth_points.append(Vector2(x, y))
	for n in range(240):                       # the water has been running a while
		_foam_step(FOAM_TICK)


func _emit(kind: String, at: Vector2, life: float) -> void:
	if foam.size() >= FOAM_MAX:
		return
	foam.append({"kind": kind, "pos": at, "age": 0.0, "life": life,
		"phase": foam_rng.randi_range(0, 3), "drift": Vector2.ZERO})


func _foam_step(dt: float) -> void:
	foam_ticks += 1
	emit_timers["cascade"] += dt
	emit_timers["mouth"] += dt
	emit_timers["bank"] += dt
	if emit_timers["cascade"] > 0.16 and not cascade_points.is_empty():
		emit_timers["cascade"] = 0.0
		_emit("clump_m" if foam_rng.randf() < 0.6 else "clump_s", cascade_points[foam_rng.randi_range(0, cascade_points.size() - 1)], foam_rng.randf_range(3.0, 5.0))
	if emit_timers["mouth"] > 0.45 and not mouth_points.is_empty():
		emit_timers["mouth"] = 0.0
		_emit("streak", mouth_points[foam_rng.randi_range(0, mouth_points.size() - 1)], foam_rng.randf_range(7.0, 11.0))
	if emit_timers["bank"] > 0.7 and not bank_points.is_empty():
		emit_timers["bank"] = 0.0
		_emit("clump_s", bank_points[foam_rng.randi_range(0, bank_points.size() - 1)], foam_rng.randf_range(2.0, 3.5))
	var i := foam.size() - 1
	while i >= 0:
		var f: Dictionary = foam[i]
		var drift: Vector2 = f["drift"]
		drift = drift.lerp(Vector2(foam_rng.randf_range(-1.0, 1.0), foam_rng.randf_range(-1.0, 1.0)) * 2.0, 0.15)
		f["drift"] = drift
		f["pos"] = (f["pos"] as Vector2) + (flow_at(f["pos"]) + drift) * dt
		f["age"] = float(f["age"]) + dt
		var p: Vector2 = f["pos"]
		if float(f["age"]) > float(f["life"]) or not water_at(int(p.x), int(p.y), level):
			foam.remove_at(i)
		i -= 1


func _step_foam(delta: float) -> void:
	foam_clock += delta
	var stepped := false
	while foam_clock >= FOAM_TICK:
		foam_clock -= FOAM_TICK
		_foam_step(FOAM_TICK)
		stepped = true
	if stepped:
		foam_layer.queue_redraw()


func _draw_foam() -> void:
	for f in foam:
		var p: Vector2 = f["pos"]
		var v := flow_at(p)
		var kind: String = f["kind"]
		var key := kind + "_E"
		if kind == "streak":
			if absf(v.x) > absf(v.y) * 2.0:
				key = "streak_E"
			elif absf(v.y) > absf(v.x) * 2.0:
				key = "streak_S"
			else:
				key = "streak_SE" if v.x * v.y > 0.0 else "streak_SW"
		var t := float(f["age"]) / float(f["life"])
		if t > 0.55 or v.length() < 2.5:
			key += "_thin"
		if t > 0.85 and (foam_ticks + int(f["phase"])) % 2 == 0:
			continue                        # the last moments flicker out
		var frame := ((foam_ticks / 3) + int(f["phase"])) % 4
		var src := Rect2(frame * foam_cell, int(foam_rows[key]) * foam_cell, foam_cell, foam_cell)
		var at := p.floor() - Vector2(foam_cell / 2, foam_cell / 2)
		foam_layer.draw_texture_rect_region(foam_sheet, Rect2(at, Vector2(foam_cell, foam_cell)), src)


func flow_at(p: Vector2) -> Vector2:
	# Bilinear sample of the baked flow field (px per second).
	var x := clampf(p.x - 0.5, 0.0, SIZE.x - 1.001)
	var y := clampf(p.y - 0.5, 0.0, SIZE.y - 1.001)
	var x0 := int(x)
	var y0 := int(y)
	var fx := x - x0
	var fy := y - y0
	var i := y0 * SIZE.x + x0
	var a := Vector2(flow_x[i], flow_y[i]).lerp(Vector2(flow_x[i + 1], flow_y[i + 1]), fx)
	var b := Vector2(flow_x[i + SIZE.x], flow_y[i + SIZE.x]).lerp(Vector2(flow_x[i + SIZE.x + 1], flow_y[i + SIZE.x + 1]), fx)
	return a.lerp(b, fy)


## Lamps are lit by someone at dusk and put out at dawn: a short, smooth
## ignition around 18:00 and a fade around 06:00, off all day in between.
static func lamp_at(hour: float) -> float:
	if hour >= 12.0:
		return smoothstep(17.8, 18.2, hour)
	return 1.0 - smoothstep(5.8, 6.2, hour)


# --- bench --------------------------------------------------------------------------

func near_bench(at: Vector2) -> bool:
	return at.distance_to(bench_foot + Vector2(0, 8)) < 18.0


func sit_spot() -> Vector2:
	return bench_foot + Vector2(-7, 2)


func stand_spot() -> Vector2:
	return bench_foot + Vector2(-7, 12)


# --- collision helpers ----------------------------------------------------------

func _build_edges() -> void:
	_add_rect(Rect2(-20, -20, SIZE.x + 40, 20))
	_add_rect(Rect2(-20, 0, 20, SIZE.y))
	_add_rect(Rect2(SIZE.x, 0, 20, SIZE.y))
	_add_rect(Rect2(-20, SIZE.y, SIZE.x + 40, 20))


func _rect_points(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func _add_rect(r: Rect2) -> void:
	_add_body("Solid", _rect_points(r))


func _add_ellipse(c: Vector2, radii: Vector2) -> void:
	var pts := PackedVector2Array()
	for i in range(16):
		pts.append(c + Vector2.RIGHT.rotated(TAU * i / 16.0) * radii)
	_add_body("Trunk", pts)


func _add_body(node_name: String, points: PackedVector2Array) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = node_name
	var shape := CollisionPolygon2D.new()
	shape.polygon = points
	body.add_child(shape)
	add_child(body)
	bodies.append(body)
	return body


func set_debug(value: bool) -> void:
	debug_layer.visible = value
	debug_layer.queue_redraw()


func _draw_debug() -> void:
	for body in bodies:
		if body.is_queued_for_deletion():
			continue
		var pts: PackedVector2Array = (body.get_child(0) as CollisionPolygon2D).polygon
		var closed := pts.duplicate()
		closed.append(pts[0])
		debug_layer.draw_polyline(closed, Color(1, 0.2, 0.2, 0.9), 1.0)
