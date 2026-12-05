extends Node2D
## Dym unoszący się z lufy: powoli w górę, wijący się slalomem, rosnący i zanikający.

const COUNT := 130  # gęsto ułożone obłoczki zlewają się w ciągłą smugę
const LIFE := 65.0  # 65 s * RISE = ok. połowa wysokości ekranu
const RISE := 4.5

var _tex: GradientTexture2D
var _p: Array = []
var _t := 0.0
var active := true  # false = nowy dym przestaje się wydobywać, stary dogasa
var _acc := 0.0


func _ready() -> void:
	_tex = GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 64
	_tex.height = 64
	for i in COUNT:
		_p.append({
			"born": INF,
			"ph": randf_range(-0.25, 0.25),
			"amp": randf_range(0.93, 1.07),
			"freq": 0.36,
			"drift": 0.2,
			"sz": randf_range(0.9, 1.1),
		})


func _process(delta: float) -> void:
	_t += delta
	if active:
		_acc += delta
	var step := LIFE / COUNT
	while _acc >= step:
		_acc -= step
		for pc in _p:
			if float(pc["born"]) == INF:
				pc["born"] = _t
				break
	queue_redraw()


func _draw() -> void:
	for pc in _p:
		if float(pc["born"]) == INF:
			continue
		var age: float = _t - float(pc["born"])
		if age >= LIFE:
			pc["born"] = INF
			continue
		var k := age / LIFE
		var x: float = float(pc["drift"]) * age + sin(age * float(pc["freq"]) + float(pc["ph"])) * (2.0 + 12.0 * k) * float(pc["amp"])
		var y := -age * RISE
		var a: float
		if k < 0.02:
			a = lerpf(0.0, 0.6, k / 0.02)
		elif k < 0.5:
			a = lerpf(0.6, 0.45, (k - 0.02) / 0.48)
		else:
			a = lerpf(0.45, 0.0, (k - 0.5) / 0.5)
		a *= 0.2
		var sz := 64.0 * lerpf(0.15, 0.825, k) * float(pc["sz"])
		var c := Color(0.3, 0.3, 0.32).lerp(Color(0.7, 0.7, 0.72), k)
		draw_texture_rect(_tex, Rect2(Vector2(x, y) - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), false, Color(c, a))
