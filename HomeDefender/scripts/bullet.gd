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
var energy := 1.0
var _age := 0.0
var _last_tile := Vector2i(-1, -1)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > LIFETIME:
		queue_free()
		return
	var level := get_parent()
	var dist := SPEED * energy * delta
	while dist > 0.0:
		var s := minf(STEP, dist)
		dist -= s
		position += direction * s
		var tile := Vector2i((position / level.TILE).floor())
		if tile == _last_tile:
			continue
		_last_tile = tile
		var ch: String = level.tile_char(tile.x, tile.y)
		if ch == "#":
			_spawn_chips()
			queue_free()
			return
		if ch == "F":
			energy -= FURNITURE_ENERGY_LOSS
			if randf() < FURNITURE_STOP_CHANCE or energy <= 0.2:
				queue_free()
				return
	queue_redraw()


func _spawn_chips() -> void:
	var fx := Node2D.new()
	fx.set_script(ChipsScript)
	fx.position = position - direction * 2.0
	fx.normal = -direction
	get_parent().add_child(fx)


func _draw() -> void:
	draw_line(-direction * 15.0, Vector2.ZERO, Color(1.0, 0.1, 0.1), 6.0)
