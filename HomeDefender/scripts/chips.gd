extends Node2D
## Odpryski po uderzeniu pocisku w ścianę: kilka okruchów odlatuje i szybko znika.

const LIFETIME := 0.5

var normal := Vector2.LEFT  # kierunek odbicia (przeciwny do lotu pocisku)
var _chips: Array = []
var _age := 0.0


func _ready() -> void:
	var _l := get_parent()
	if "char_scale" in _l:
		scale = Vector2.ONE * _l.char_scale
	for i in 20:
		var dir := normal.rotated(randf_range(-1.1, 1.1))
		_chips.append({"dir": dir, "speed": randf_range(94.0, 229.0), "size": randf_range(2.5, 5.0)})


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var fade := 1.0 - _age / LIFETIME
	for c in _chips:
		var p: Vector2 = c["dir"] * c["speed"] * _age
		draw_rect(Rect2(p - Vector2.ONE * c["size"] * 0.5, Vector2.ONE * c["size"]),
			Color(0.45, 0.42, 0.4, fade))
