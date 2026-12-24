extends CharacterBody2D
## The hero: 16x24 native-pixel sheet (rows down, up, left, seated; right is
## the mirrored left). Node origin = the soles, so depth is simply z = y.

const SHEET := preload("res://assets/hero.png")
const FRAME := Vector2i(16, 24)
const SPEED := 62.0
const STEP_PIXELS := 7.0

enum Facing { DOWN, UP, LEFT, RIGHT }

var sprite: Sprite2D
var facing := Facing.DOWN
var walked := 0.0
var is_seated := false
var qa_direction := Vector2.ZERO


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.name = "Body"
	sprite.texture = SHEET
	sprite.region_enabled = true
	sprite.centered = false
	sprite.offset = Vector2(-8, -23)
	add_child(sprite)
	var shape := CapsuleShape2D.new()
	shape.radius = 4.0
	shape.height = 9.0
	var collision := CollisionShape2D.new()
	collision.name = "Feet"
	collision.shape = shape
	collision.rotation = PI / 2.0
	collision.position = Vector2(0, -2)
	add_child(collision)
	_show(0)


func _physics_process(_delta: float) -> void:
	if is_seated:
		velocity = Vector2.ZERO
		return
	var dir := qa_direction
	if dir == Vector2.ZERO:
		dir = Vector2(
			float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),
			float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if dir.length_squared() > 1.0:
		dir = dir.normalized()
	velocity = dir * SPEED
	var before := position
	move_and_slide()
	var moved := position.distance_to(before)
	if dir != Vector2.ZERO:
		if absf(dir.x) > absf(dir.y):
			facing = Facing.RIGHT if dir.x > 0.0 else Facing.LEFT
		else:
			facing = Facing.DOWN if dir.y > 0.0 else Facing.UP
	walked = walked + moved if moved > 0.05 else 0.0
	_show(int(walked / STEP_PIXELS) % 4 if moved > 0.05 else 0)
	z_index = int(position.y)


func _show(step: int) -> void:
	var row := 0
	match facing:
		Facing.UP: row = 1
		Facing.LEFT, Facing.RIGHT: row = 2
	sprite.flip_h = facing == Facing.RIGHT
	sprite.region_rect = Rect2(Vector2(step * FRAME.x, row * FRAME.y), Vector2(FRAME))


func sit(at: Vector2, depth: int) -> void:
	is_seated = true
	position = at
	z_index = depth
	facing = Facing.DOWN
	sprite.flip_h = false
	sprite.region_rect = Rect2(Vector2(0, 3 * FRAME.y), Vector2(FRAME))
	collision_mask = 0


func stand(at: Vector2) -> void:
	is_seated = false
	position = at
	collision_mask = 1
	_show(0)
	z_index = int(position.y)
