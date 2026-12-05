extends Node2D
## Kropla krwi rannego gracza. Przeciwnicy mogą ją zauważyć i iść śladem (rosnące idx = świeższy ślad).

const LIFETIME := 30.0

var idx := 0
var _age := 0.0
var _r := randf_range(2.5, 5.0)


func _ready() -> void:
	var _l := get_parent()
	if "char_scale" in _l:
		scale = Vector2.ONE * _l.char_scale
	add_to_group("blood")
	add_to_group("blood_trail")


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := 0.8 * clampf((LIFETIME - _age) / 5.0, 0.0, 1.0)
	draw_circle(Vector2.ZERO, _r, Color(0.55, 0.02, 0.02, a))
