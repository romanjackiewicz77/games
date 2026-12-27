extends Node2D
## Dym po wybuchu granatu: animowane kłęby, utrzymuje się 7 s i ogranicza widzenie przeciwników.

const LIFETIME := 7.0
const FADE := 1.5
const SIGHT_FACTOR := 0.2  # zasięg widzenia przez dym: -80%

var life := LIFETIME
var puff := 1.0
var sight_factor := SIGHT_FACTOR

var radius := 112.0
var _age := 0.0
var _puffs: Array = []


func _ready() -> void:
	add_to_group("smoke")
	var s := 1.0
	var l := get_parent()
	if "fx_scale" in l:
		s = l.fx_scale
	radius *= s
	scale = Vector2.ONE * s
	for i in 28:
		_puffs.append({
			"p": Vector2.from_angle(randf() * TAU) * radius / s * sqrt(randf()),
			"r": randf_range(22.0, 46.0) * puff,
			"ph": randf() * TAU,
			"sp": randf_range(0.6, 1.6),
			"g": randf_range(0.45, 0.7),
		})


func _process(delta: float) -> void:
	_age += delta
	if _age >= life:
		queue_free()
		return
	queue_redraw()


## Czy odcinek a-b przechodzi przez chmurę dymu.
func blocks(a: Vector2, b: Vector2) -> bool:
	var c := Geometry2D.get_closest_point_to_segment(global_position, a, b)
	return c.distance_to(global_position) < radius * 0.85


func _draw() -> void:
	var grow := clampf(_age / 1.0, 0.0, 1.0)
	var fade := clampf((life - _age) / FADE, 0.0, 1.0)
	for pf in _puffs:
		var t: float = _age * pf["sp"] + pf["ph"]
		var off: Vector2 = pf["p"] * grow + Vector2(cos(t), sin(t * 0.8)) * 8.0 + Vector2(0.0, -_age * 3.0)
		var r: float = pf["r"] * (0.6 + 0.4 * grow) * (1.0 + 0.1 * sin(t * 1.3))
		var g: float = pf["g"]
		draw_circle(off, r, Color(g, g, g, 0.38 * fade))
		draw_circle(off, r * 0.6, Color(g + 0.1, g + 0.1, g + 0.1, 0.2 * fade))
