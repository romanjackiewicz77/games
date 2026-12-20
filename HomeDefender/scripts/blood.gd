extends Node2D
## Plama krwi: znika po 5 sekundach (ostatnia sekunda to płynne zanikanie).

const LIFETIME := 5.0
const FAINT := 0.1  # ślad, który zostaje po wyblaknięciu

var permanent := false  # plama gracza zostaje na stałe
var dir := Vector2.ZERO  # kierunek chlapnięcia (zgodnie z lotem pocisku)
var _age := 0.0
var _blobs: Array = []
var _drops: Array = []


## Skraca przesunięcie tak, żeby krew nie wchodziła w ściany i meble.
func _clip(from: Vector2, off: Vector2) -> Vector2:
	var d := off.length()
	var lvl := get_parent()
	if d < 1.0 or lvl == null or not lvl.has_method("ray_dist"):
		return off
	var r: float = lvl.ray_dist(position + from, off / d, d)
	return off / d * maxf(minf(r - 1.0, d), 0.0)


func _ready() -> void:
	var _l := get_parent()
	if "fx_scale" in _l:
		scale = Vector2.ONE * _l.fx_scale * (0.5 if _l.map_index == 5 else 1.0)
	add_to_group("blood")
	for i in 26:
		var off := _clip(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(0.0, 34.0))
		_blobs.append({"p": off, "r": 2.0 + pow(randf(), 2.5) * 12.0})
	for i in 14:
		var off := _clip(Vector2.ZERO, Vector2.from_angle(randf() * TAU) * randf_range(30.0, 70.0))
		_blobs.append({"p": off, "r": 1.0 + pow(randf(), 2.0) * 4.5})
	_blobs.append({"p": Vector2.ZERO, "r": randf_range(10.0, 20.0)})
	if dir != Vector2.ZERO:
		for i in 28:
			var v := dir.rotated(randf_range(-0.55, 0.55)) * randf_range(140.0, 520.0)
			_drops.append({"p": Vector2.ZERO, "v": v, "r": 1.5 + pow(randf(), 2.0) * 7.0, "fly": true})


func _process(delta: float) -> void:
	for d in _drops:
		if d["fly"]:
			var step: Vector2 = d["v"] * delta
			var moved := _clip(d["p"], step)
			d["p"] += moved
			d["v"] *= maxf(1.0 - 7.0 * delta, 0.0)
			if moved.length() < step.length() - 0.01 or d["v"].length() < 20.0:
				d["fly"] = false
				_blobs.append({"p": d["p"], "r": d["r"]})
	if permanent:
		queue_redraw()
		return
	_age += delta
	if _age >= LIFETIME + 1.0 and _drops.all(func(d): return not d["fly"]):
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var a := 0.85
	if not permanent:
		a = lerpf(FAINT, 0.85, clampf(LIFETIME + 1.0 - _age, 0.0, 1.0))
	var col := Color(0.55, 0.02, 0.02, a)
	for b in _blobs:
		draw_circle(b["p"], b["r"], col)
	for d in _drops:
		if d["fly"]:
			draw_line(d["p"], d["p"] - d["v"] * 0.03, col, d["r"] * 1.4)
			draw_circle(d["p"], d["r"], col)
