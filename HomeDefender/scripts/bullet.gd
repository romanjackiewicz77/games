extends Node2D
## Pocisk: znika po trafieniu w ścianę lub po czasie.
## Meble: 35% szansy zatrzymania, w przeciwnym razie pocisk przebija i traci energię.

const SPEED := 3700.0
const ChipsScript := preload("res://scripts/chips.gd")
const LIFETIME := 1.2
const STEP := 3.0
const FURNITURE_STOP_CHANCE := 0.35
const FURNITURE_ENERGY_LOSS := 0.35

var direction := Vector2.RIGHT
var life := LIFETIME
var pellet_size := 0.0  # > 0: śrucina rysowana jak odprysk ściany
var energy := 1.0
var speed := SPEED
var from_player := true
var color := Color(1.0, 0.1, 0.1)
var _age := 0.0
var _last_tile := Vector2i(-1, -1)


func _ready() -> void:
	var l := get_parent()
	if "fx_scale" in l:
		scale = Vector2.ONE * l.fx_scale
	if "map_index" in l and l.map_index == 5:
		scale *= 0.325


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > life:
		queue_free()
		return
	var level := get_parent()
	var dist := speed * energy * delta
	while dist > 0.0:
		var s := minf(STEP, dist)
		dist -= s
		position += direction * s
		if _hits_target(level):
			queue_free()
			return
		var tile := Vector2i((position / level.TILE).floor())
		if tile == _last_tile:
			continue
		_last_tile = tile
		var ch: String = level.tile_char(tile.x, tile.y)
		if ch == "#":
			_spawn_chips()
			queue_free()
			return
		if ch == "F" or ch == "B":
			energy -= FURNITURE_ENERGY_LOSS
			if randf() < FURNITURE_STOP_CHANCE or energy <= 0.2:
				queue_free()
				return
	queue_redraw()


func _hits_target(level: Node) -> bool:
	if from_player:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.kind == 7 and e.drone_down <= 0.0 and e.drone_pos.distance_squared_to(position) < 289.0:
				e.shoot_drone()
				return true
			if e.position.			distance_squared_to(position) < 400.0:
				e.hit(direction)
				return true
	else:
		var p: Node2D = level.player
		if not p.dead and p.position.		distance_squared_to(position) < 400.0:
			p.take_hit(-direction)
			return true
	return false


func _spawn_chips() -> void:
	var fx := Node2D.new()
	fx.set_script(ChipsScript)
	fx.position = position - direction * 2.0
	fx.normal = -direction
	get_parent().add_child(fx)


func _draw() -> void:
	if pellet_size > 0.0:
		draw_rect(Rect2(Vector2.ONE * -pellet_size * 0.5, Vector2.ONE * pellet_size), color)
		return
	draw_line(-direction * 15.0, Vector2.ZERO, color, 6.0)
