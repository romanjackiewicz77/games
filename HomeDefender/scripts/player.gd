extends CharacterBody2D
## Tymczasowy gracz (etap 1): ruch WSAD i kolizje. Pełny ruch (bieg, kucanie, bezwładność) w etapie 2.

const SPEED := 200.0
const RADIUS := 9.0


func _ready() -> void:
	var cam := Camera2D.new()
	cam.name = "Camera"
	add_child(cam)


func _physics_process(delta: float) -> void:
	var dir := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	velocity = dir.normalized() * SPEED
	# Własne kolizje koło-kafelek (gładkie ślizganie, bez zacinania na szwach fizyki).
	position = (get_parent() as Node2D).call("resolve_circle", position + velocity * delta, RADIUS)
	queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, RADIUS, Color(0.2, 0.45, 0.9))
	draw_line(Vector2.ZERO, get_local_mouse_position().normalized() * RADIUS * 1.8, Color.WHITE, 2.0)
