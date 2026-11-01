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

const ARROW_TIME := 4.0
const REPLIES := [
	"Roger that.", "On my way.", "Copy. Moving.", "Got it, boss.",
	"Checking it now.", "Understood.", "Heading there.", "Yes, sir!"]
const SAYINGS := [
	"Check over there. Alone.", "You, search that area!", "Go. We'll hold here.",
	"Sweep that side. Quietly.", "Take a look. Stay sharp.", "Move out, find him!",
	"Clear that zone. Report back.", "Eyes open. Go!"]
const FIRST_DELEGATE := 10.0  # tyle trwa wstępne zabezpieczanie obszaru przez grupę
const VIGIL_NEW_AFTER := 90.0  # pomieszczenie uznane za „nowe", jeśli nikt w nim nie był tyle sekund

var visited := {}
var _clock := 0.0
var _rooms_ready := false

var leader: Node2D
var _delegate_timer := FIRST_DELEGATE
var player: Node2D
var mode := Mode.ALTERNATE
var _mode_timer := randf_range(MODE_MIN, MODE_MAX)
var _turn_timer := TURN_TIME
var _turn := 0
var _volley_timer := VOLLEY_PERIOD
var _volley_left := 0.0
var _attackers: Array = []


func _manage_group(delta: float) -> void:
	_clock += delta
	var all := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion())
	if all.is_empty():
		leader = null
		return
	var lvl: Node = all[0].get_parent()
	_track_rooms(all, lvl)
	var best = all[0]
	for e in all:
		if e.kind > best.kind or (e.kind == best.kind and e.get_instance_id() < best.get_instance_id()):
			best = e
	leader = best
	for e in all:
		if e == best:
			e.role = e.Role.LEADER
		elif e.role == e.Role.LEADER:
			e.role = e.Role.FOLLOWER
	if not _attackers.is_empty():
		_delegate_timer = maxf(_delegate_timer, 12.0)
		return
	_delegate_timer -= delta
	if _delegate_timer > 0.0:
		return
	_delegate_timer = 10.0
	var scouts := all.filter(func(e): return e.role == e.Role.SCOUT)
	var cands := all.filter(func(e): return e.role == e.Role.FOLLOWER and e.state == e.State.SEARCH)
	if not scouts.is_empty() or cands.is_empty():
		return
	var busy := _busy_rooms(lvl)
	var t := search_target(leader.position, busy)
	if t != Vector2.ZERO:
		var s = cands.pick_random()
		s.role = s.Role.SCOUT
		s.scout_target = t
		s._scout_time = 25.0
		s._goto(t)
		leader._arrow_target = t
		leader._arrow_time = ARROW_TIME
		leader.say(SAYINGS.pick_random(), ARROW_TIME)
		s._reply_delay = 1.6
		_delegate_timer = randf_range(20.0, 30.0)


## Pamięć pomieszczeń: kiedy ostatnio ktoś w nich był. Wejście do nowego pomieszczenia
## uruchamia wysoką czujność jednego „dobrego" przeciwnika.
func _track_rooms(all: Array, lvl: Node) -> void:
	var vigilant := all.any(func(e): return e._vigil_time > 0.0)
	for e in all:
		if e.state != e.State.SEARCH:
			continue
		var r: int = lvl.room_of(e.position)
		if r < 0:
			continue
		if _rooms_ready and not vigilant and _attackers.is_empty() and e.kind >= 1 \
				and e.role != e.Role.SCOUT and _clock - visited.get(r, -1e9) > VIGIL_NEW_AFTER:
			e.start_vigil(lvl.best_view_spot(r, e.SIGHT_RANGE))
			vigilant = true
		visited[r] = _clock
	_rooms_ready = true


func _busy_rooms(lvl: Node) -> Array:
	var busy := [lvl.room_of(leader.position)]
	if not leader._path.is_empty():
		busy.append(lvl.room_of(leader._path[leader._path.size() - 1]))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.role == e.Role.SCOUT:
			busy.append(lvl.room_of(e.scout_target))
	return busy


## Cel przeszukania: najdawniej odwiedzone pomieszczenie (z lekką preferencją bliskich).
func search_target(from: Vector2, skip: Array = []) -> Vector2:
	var lvl := leader.get_parent() if leader != null else null
	if lvl == null:
		return Vector2.ZERO
	var best := -1
	var best_score := INF
	for r in lvl.room_centers.size():
		if r in skip:
			continue
		var score: float = visited.get(r, -1e6) + from.distance_to(lvl.room_centers[r]) / 100.0
		if score < best_score:
			best_score = score
			best = r
	if best < 0:
		return Vector2.ZERO
	return lvl.room_centers[best]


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
	_manage_group(delta)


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
