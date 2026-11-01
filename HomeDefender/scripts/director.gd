extends Node
## Director: koordynuje grupę przeciwników.
## - tryb ognia zmienia się co 5–9 s: naprzemienny (strzela jeden naraz) albo salwy (wszyscy naraz),
## - atakujący zajmują różne pozycje wokół gracza (okrążanie),
## - gdy jeden zauważy gracza, wzywa pobliskich kolegów.

enum Mode { ALTERNATE, VOLLEY }

const MODE_MIN := 5.0
const MODE_MAX := 9.0
const TURN_TIME := 1.2       # tryb naprzemienny: tyle trwa tura jednego strzelca
const VOLLEY_PERIOD := 2.5   # tryb salw: co tyle otwiera się okno strzału
const VOLLEY_WINDOW := 0.5
const SURROUND_DIST := 260.0
const CALL_RANGE := 600.0

var player: Node2D
var mode := Mode.ALTERNATE
var _mode_timer := randf_range(MODE_MIN, MODE_MAX)
var _turn_timer := TURN_TIME
var _turn := 0
var _volley_timer := VOLLEY_PERIOD
var _volley_left := 0.0
var _attackers: Array = []


func _process(delta: float) -> void:
	_attackers = get_tree().get_nodes_in_group("enemies").filter(
		func(e): return e.state == e.State.ATTACK and e._sees)
	_attackers.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	_mode_timer -= delta
	if _mode_timer <= 0.0:
		_mode_timer = randf_range(MODE_MIN, MODE_MAX)
		mode = Mode.VOLLEY if mode == Mode.ALTERNATE else Mode.ALTERNATE
	_turn_timer -= delta
	if _turn_timer <= 0.0:
		_turn_timer = TURN_TIME
		_turn += 1
	_volley_timer -= delta
	if _volley_timer <= 0.0:
		_volley_timer = VOLLEY_PERIOD
		_volley_left = VOLLEY_WINDOW
	_volley_left = maxf(_volley_left - delta, 0.0)


func may_shoot(e: Node) -> bool:
	if mode == Mode.VOLLEY:
		return _volley_left > 0.0
	return not _attackers.is_empty() and _attackers[_turn % _attackers.size()] == e


## Pozycja wokół gracza przypisana atakującemu.
func slot_pos(e: Node) -> Vector2:
	var i := _attackers.find(e)
	if i < 0:
		return player.position
	var base := ((_attackers[0].position - player.position) as Vector2).angle()
	var a := base + TAU * float(i) / _attackers.size()
	return player.position + Vector2.from_angle(a) * SURROUND_DIST


func alert_group(src: Node) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != src and e.position.distance_to(src.position) < CALL_RANGE:
			e.call_alert(player.position)
