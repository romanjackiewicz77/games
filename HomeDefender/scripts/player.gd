extends CharacterBody2D
## Tymczasowy gracz (etap 1): ruch WSAD i kolizje. Pełny ruch (bieg, kucanie, bezwładność) w etapie 2.

const SPEED := 200.0
const RADIUS := 9.0


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	var cam := Camera2D.new()
	cam.name = "Camera"
	add_child(cam)


func _physics_process(_delta: float) -> void:
	var dir := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	velocity = dir.normalized() * SPEED
	move_and_slide()
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color(0.2, 0.45, 0.9))
	draw_line(Vector2.ZERO, get_local_mouse_position().normalized() * RADIUS * 1.8, Color.WHITE, 2.0)
