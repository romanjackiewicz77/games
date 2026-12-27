extends Node2D
## Nabój granatnika ciężkozbrojnego: średnia prędkość, odbija się od ścian (dużo odprysków),
## wybucha z małym polem rażenia i zostawia dym na 2 s.

const ChipsScript := preload("res://scripts/chips.gd")
const SmokeScript := preload("res://scripts/smoke.gd")
const Sfx := preload("res://scripts/sfx.gd")
const SPEED := 1100.0
const BLAST := 15.0  # pole rażenia wybuchu
const BODY := 20.0  # trafienie bezpośrednie
const DIRECT_DAMAGE := 0.95
const BLAST_DAMAGE := 0.25
const LIFETIME := 1.6
const MAX_BOUNCES := 3
const STEP := 4.0
const BOOM_TIME := 0.3

var direction := Vector2.RIGHT
var _age := 0.0
var _bounces := 0
var _boom := -1.0


func _ready() -> void:
	var l := get_parent()
	if "fx_scale" in l:
		scale = Vector2.ONE * l.fx_scale


func _physics_process(delta: float) -> void:
	if _boom >= 0.0:
		_boom += delta
		if _boom >= BOOM_TIME:
			queue_free()
		queue_redraw()
		return
	_age += delta
	if _age > LIFETIME:
		_explode(false)
		return
	var level := get_parent()
	var dist := SPEED * delta
	while dist > 0.0:
		var s := minf(STEP, dist)
		dist -= s
		var np := position + direction * s
		var p: Node2D = level.player
		if not p.dead and p.position.distance_squared_to(np) < BODY * BODY:
			position = np
			p.take_hit(-direction, DIRECT_DAMAGE)
			_explode(true)
			return
		if level.is_blocked(floori(np.x / level.TILE), floori(np.y / level.TILE)):
			_bounce(level, np)
			if _boom >= 0.0:
				return
			continue
		position = np
	queue_redraw()


func _bounce(level: Node, np: Vector2) -> void:
	var bx: bool = level.is_blocked(floori(np.x / level.TILE), floori(position.y / level.TILE))
	var by: bool = level.is_blocked(floori(position.x / level.TILE), floori(np.y / level.TILE))
	if bx and not by:
		direction.x = -direction.x
	elif by and not bx:
		direction.y = -direction.y
	else:
		direction = -direction
	for _i in 3:
		var fx := Node2D.new()
		fx.set_script(ChipsScript)
		fx.position = position
		fx.normal = direction.rotated(randf_range(-0.4, 0.4))
		level.add_child(fx)
	Sfx.play_at("bounce", position)
	_bounces += 1
	if _bounces > MAX_BOUNCES:
		_explode(false)


func _explode(direct: bool) -> void:
	_boom = 0.0
	var lvl := get_parent()
	Sfx.play_at("boom", position, -6.0)
	var fx: float = lvl.fx_scale if "fx_scale" in lvl else 1.0
	var p: Node2D = lvl.player
	if not direct and not p.dead \
			and p.position.distance_to(position) < BLAST * fx + 18.0 * lvl.char_scale \
			and lvl.has_line_of_sight(position, p.position):
		p.take_hit((position - p.position).normalized(), BLAST_DAMAGE)
	var cloud := Node2D.new()
	cloud.set_script(SmokeScript)
	cloud.life = 2.0
	cloud.radius = 80.0
	cloud.puff = 1.2
	cloud.sight_factor = 0.5
	cloud.position = position
	lvl.add_child(cloud)
	queue_redraw()


func _draw() -> void:
	if _boom >= 0.0:
		var k := _boom / BOOM_TIME
		draw_circle(Vector2.ZERO, BLAST * (0.6 + 1.2 * k), Color(1.0, 0.65, 0.1, 0.8 * (1.0 - k)))
		draw_circle(Vector2.ZERO, BLAST * 0.6 * (1.0 - k), Color(1.0, 1.0, 0.7, 0.9 * (1.0 - k)))
		return
	draw_line(-direction * 16.0, Vector2.ZERO, Color(1.0, 0.5, 0.1, 0.6), 4.0)
	draw_circle(Vector2.ZERO, 5.0, Color(1.0, 0.8, 0.2))
