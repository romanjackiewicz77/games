extends Node2D
## Plama krwi: znika po 5 sekundach (ostatnia sekunda to płynne zanikanie).

const LIFETIME := 5.0

var permanent := false  # plama gracza zostaje na stałe
var _age := 0.0
var _blobs: Array = []


func _ready() -> void:
	for i in 30:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(0.0, 34.0)
		_blobs.append({"p": off, "r": randf_range(3.0, 10.0)})
	for i in 14:
		var off := Vector2.from_angle(randf() * TAU) * randf_range(30.0, 70.0)
		_blobs.append({"p": off, "r": randf_range(1.5, 4.0)})
	_blobs.append({"p": Vector2.ZERO, "r": 16.0})


func _process(delta: float) -> void:
	if permanent:
		queue_redraw()
		return
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var a := 0.85 if permanent else clampf(LIFETIME - _age, 0.0, 1.0) * 0.85
	for b in _blobs:
		draw_circle(b["p"], b["r"], Color(0.55, 0.02, 0.02, a))
