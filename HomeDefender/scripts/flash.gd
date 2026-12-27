extends Node2D
## Krótki błysk z lufy w kierunku strzału.

const LIFE := 0.06

var direction := Vector2.RIGHT
var size := 1.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	if _t >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var k := 1.0 - _t / LIFE
	var d := direction
	var n := d.orthogonal()
	var l := 26.0 * size * (0.6 + 0.4 * k)
	var w := 9.0 * size
	draw_colored_polygon(PackedVector2Array([n * w, d * l, -n * w, -d * 4.0 * size]), Color(1.0, 0.55, 0.1, 0.75 * k))
	draw_colored_polygon(PackedVector2Array([n * w * 0.5, d * l * 0.6, -n * w * 0.5, -d * 2.0 * size]), Color(1.0, 0.95, 0.6, 0.95 * k))
