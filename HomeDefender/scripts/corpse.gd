extends Node2D
## Rozpadające się ciało przeciwnika: kawałki odlatują zgodnie z kierunkiem strzału,
## odbijają się od ścian i mebli, znikają po 1,5 s.

const LIFETIME := 1.5
const FADE := 0.5
const FRICTION := 4.0
const RADIUS := 18.0
const SLICES := 6

var dir := Vector2.RIGHT
var color := Color(1, 0.9, 0.1)
var facing := 0.0
var _age := 0.0
var _pieces: Array = []


func _ready() -> void:
	for i in SLICES:
		var a0 := TAU * i / SLICES
		var a1 := TAU * (i + 1) / SLICES
		var c := Vector2.from_angle((a0 + a1) * 0.5) * RADIUS * 0.55
		var pts := PackedVector2Array([-c])
		for k in 5:
			pts.append(Vector2.from_angle(lerpf(a0, a1, k / 4.0)) * RADIUS - c)
		_pieces.append({
			"poly": pts,
			"p": c,
			"v": dir * randf_range(260.0, 480.0) + c.normalized() * randf_range(60.0, 180.0),
			"rot": 0.0,
			"w": randf_range(-12.0, 12.0),
			"gun": false,
		})
	var gp := Vector2.from_angle(facing) * RADIUS * 0.8
	_pieces.append({
		"poly": PackedVector2Array(),
		"p": gp,
		"v": dir * randf_range(300.0, 520.0) + Vector2.from_angle(randf() * TAU) * 80.0,
		"rot": facing,
		"w": randf_range(-14.0, 14.0),
		"gun": true,
	})


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	var lvl := get_parent()
	for pc in _pieces:
		var v: Vector2 = pc["v"]
		var p: Vector2 = pc["p"]
		var t: float = lvl.TILE
		var wp := position + p
		var nx := wp.x + v.x * delta
		var ny := wp.y + v.y * delta
		var bx: bool = lvl.is_blocked(int(floorf(nx / t)), int(floorf(wp.y / t)))
		var by: bool = lvl.is_blocked(int(floorf(wp.x / t)), int(floorf(ny / t)))
		if bx:
			v.x = -v.x * 0.6
		if by:
			v.y = -v.y * 0.6
		if bx or by:
			pc["w"] = -float(pc["w"]) * 0.7
		else:
			p += v * delta
		v *= maxf(1.0 - FRICTION * delta, 0.0)
		pc["v"] = v
		pc["p"] = p
		pc["rot"] = float(pc["rot"]) + float(pc["w"]) * delta
	queue_redraw()


func _draw() -> void:
	var a := clampf((LIFETIME - _age) / FADE, 0.0, 1.0)
	for pc in _pieces:
		draw_set_transform(pc["p"], pc["rot"])
		if pc["gun"]:
			draw_line(Vector2.ZERO, Vector2(RADIUS * 0.6, 0.0), Color(0.15, 0.15, 0.15, a), 6.0)
		else:
			draw_colored_polygon(pc["poly"], Color(color, a))
