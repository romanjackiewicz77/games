extends Node2D
## Rozpadające się ciało przeciwnika: kawałki odlatują zgodnie z kierunkiem strzału,
## odbijają się od ścian i mebli, znikają po 1,5 s.

const LIFETIME := 2.0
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
	var _l := get_parent()
	if "char_scale" in _l:
		scale = Vector2.ONE * _l.char_scale
	var kinds := ["arm", "arm", "leg", "leg", "head", "heart"]
	for i in kinds.size():
		var c := Vector2.from_angle(TAU * i / kinds.size() + randf() * 0.5) * RADIUS * 0.4
		_pieces.append({
			"kind": kinds[i],
			"p": c,
			"v": dir.rotated(randf_range(-1.4, 1.4)) * randf_range(364.0, 672.0) + c.normalized() * randf_range(84.0, 252.0),
			"rot": randf() * TAU,
			"w": randf_range(-12.0, 12.0),
		})
	var gp := Vector2.from_angle(facing) * RADIUS * 0.8
	_pieces.append({
		"kind": "gun",
		"p": gp,
		"v": dir.rotated(randf_range(-1.4, 1.4)) * randf_range(420.0, 728.0) + Vector2.from_angle(randf() * TAU) * 80.0,
		"rot": facing,
		"w": randf_range(-14.0, 14.0),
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
		var col := Color(color, a)
		match pc["kind"]:
			"gun":
				draw_line(Vector2.ZERO, Vector2(RADIUS * 0.6, 0.0), Color(0.15, 0.15, 0.15, a), 6.0)
			"arm":
				draw_line(Vector2(-7, 0), Vector2(7, 0), col, 5.0)
				draw_circle(Vector2(8, 0), 3.0, col)
			"leg":
				draw_line(Vector2(-9, 0), Vector2(9, 0), col, 6.0)
				draw_line(Vector2(9, 0), Vector2(12, 4), col, 6.0)
			"head":
				draw_circle(Vector2.ZERO, 7.0, col)
			"heart":
				var rc := Color(0.85, 0.05, 0.1, a)
				draw_circle(Vector2(-3, -2), 3.5, rc)
				draw_circle(Vector2(3, -2), 3.5, rc)
				draw_colored_polygon(PackedVector2Array([Vector2(-6.5, 0), Vector2(6.5, 0), Vector2(0, 8)]), rc)
