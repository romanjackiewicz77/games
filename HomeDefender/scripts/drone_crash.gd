extends Node2D
## Dron bez operatora spada (maleje i obraca się), po czym rozbija się z błyskiem.

const Sfx := preload("res://scripts/sfx.gd")
const ICON := preload("res://items/drone.png")
const FALL := 0.8
const BREAK := 0.5

var size := 17.6
var _t := 0.0
var _spin := 0.0
var _boomed := false


func _physics_process(delta: float) -> void:
	_t += delta
	_spin += 9.0 * delta
	if _t >= FALL and not _boomed:
		_boomed = true
		Sfx.play_at("boom", position, -8.0)
	if _t >= FALL + BREAK:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if _t < FALL:
		var k := 1.0 - _t / FALL * 0.5
		draw_set_transform(Vector2.ZERO, _spin)
		draw_texture_rect(ICON, Rect2(Vector2(-size, -size) * 0.5 * k, Vector2(size, size) * k), false, Color(1, 1, 1, 1.0 - _t / FALL * 0.3))
		return
	var b := (_t - FALL) / BREAK
	draw_circle(Vector2.ZERO, size * (0.5 + b), Color(1.0, 0.55, 0.1, 0.7 * (1.0 - b)))
	draw_arc(Vector2.ZERO, size * (0.5 + b), 0.0, TAU, 24, Color(1.0, 0.9, 0.3, 1.0 - b), 2.0)
