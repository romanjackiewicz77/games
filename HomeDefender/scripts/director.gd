extends Node
## Director: koordynuje grupÄ™ przeciwnikĂłw.
## - tryb ognia zmienia siÄ™ co 5â€“9 s: naprzemienny (strzela jeden naraz) albo salwy (wszyscy naraz),
## - atakujÄ…cy zajmujÄ… rĂłĹĽne pozycje wokĂłĹ‚ gracza (okrÄ…ĹĽanie),
## - gdy jeden zauwaĹĽy gracza, wzywa pobliskich kolegĂłw.

enum Mode { ALTERNATE, VOLLEY }

const MODE_MIN := 5.0
const MODE_MAX := 9.0
const TURN_TIME := 1.2       # tryb naprzemienny: tyle trwa tura jednego strzelca
const VOLLEY_PERIOD := 2.5   # tryb salw: co tyle otwiera siÄ™ okno strzaĹ‚u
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
const FIRST_DELEGATE := 10.0  # tyle trwa wstÄ™pne zabezpieczanie obszaru przez grupÄ™
const VIGIL_NEW_AFTER := 90.0  # pomieszczenie uznane za â€žnowe", jeĹ›li nikt w nim nie byĹ‚ tyle sekund

var visited := {}
const FLANK_STILL := 20.0      # tyle sekund bezruchu gracza uruchamia okrążanie
const REVEAL_STILL := 120.0    # po tylu sekundach bezruchu gracz jest widoczny dla szukających wrogów
var revealed := false
var _reveal_cd := 0.0
const MAX_SHOOTERS := 3
const BODY_SEE := 350.0
var _heat := {}
var boosted := false
const GRENADE_MIN := 170.0
const GRENADE_MAX := 620.0
var _grenade_cd := 15.0

## Po pierwszym wykrytym strzale: +40% do zasięgu wezwania, czasu utraty celu, dokładności i limitu strzelców
## (jednorazowo, do zabicia wszystkich przeciwników fali).
func boost() -> float:
	return 1.4 if boosted else 1.0
var _still_pos := Vector2.ZERO
var _still_time := 0.0
var _flank_cd := 0.0
var _bodies: Array = []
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
	_update_groups(all)
	var pr: int = lvl.room_of(player.position)
	if pr >= 0:
		_heat[pr] = _heat.get(pr, 0.0) + delta
	_try_flank(all, lvl, delta)
	_check_bodies(all)
	if not _attackers.is_empty():
		_delegate_timer = maxf(_delegate_timer, 12.0)
		return
	_delegate_timer -= delta
	if _delegate_timer > 0.0:
		return
	_delegate_timer = 10.0
	var scouts := all.filter(func(e): return e.role == e.Role.SCOUT)
	var cands := all.filter(func(e): return e.role == e.Role.FOLLOWER and e.state == e.State.SEARCH)
	var want := 1 if all.size() < GROUP_SPLIT else 2
	if scouts.size() >= want or cands.is_empty():
		return
	var busy := _busy_rooms(lvl)
	var targets: Array[Vector2] = []
	for _k in want - scouts.size():
		if cands.is_empty():
			break
		var t := search_target(leader.position, busy)
		if t == Vector2.ZERO:
			break
		busy.append(lvl.room_of(t))
		var s = cands.pick_random()
		cands.erase(s)
		s.role = s.Role.SCOUT
		s.scout_target = t
		s._scout_time = 25.0
		s._goto(t)
		s._reply_delay = 1.6
		targets.append(t)
	if targets.is_empty():
		return
	leader._arrow_targets = targets
	leader._arrow_time = ARROW_TIME
	leader.say(SAYINGS.pick_random(), ARROW_TIME)
	_delegate_timer = randf_range(20.0, 30.0)

## PamiÄ™Ä‡ pomieszczeĹ„: kiedy ostatnio ktoĹ› w nich byĹ‚. WejĹ›cie do nowego pomieszczenia
## uruchamia wysokÄ… czujnoĹ›Ä‡ jednego â€ždobrego" przeciwnika.
func _track_rooms(all: Array, lvl: Node) -> void:
	var vigilant := all.any(func(e): return e._vigil_time > 0.0)
	for e in all:
		if e.state != e.State.SEARCH:
			continue
		var r: int = lvl.room_of(e.position)
		if r < 0:
			continue
		if _rooms_ready and not vigilant and _attackers.is_empty() and e.kind >= 1 and e.kind < 7 \
				and e.role != e.Role.SCOUT and _clock - visited.get(r, -1e9) > VIGIL_NEW_AFTER:
			e.start_vigil(lvl.best_view_spot(r, e.SIGHT_RANGE))
			vigilant = true
		visited[r] = _clock
	_rooms_ready = true


const GROUP_SPLIT := 10   # od tylu przeciwników szukający dzielą się na 2 grupy
const GROUP_SPLIT_3 := 21  # powyżej 20 przeciwników: 3 grupy

var group_leaders: Array = []
var _last_groups := 0


func group_count(n: int) -> int:
	return 1 if n < GROUP_SPLIT else (2 if n < GROUP_SPLIT_3 else 3)


## Dzieli przeciwników na grupy (stałe przypisanie) i wybiera lidera każdej grupy.
func _update_groups(all: Array) -> void:
	var g := group_count(all.size())
	var sorted := all.duplicate()
	sorted.sort_custom(func(a, b): return a.get_instance_id() < b.get_instance_id())
	var counts: Array[int] = []
	counts.resize(g)
	counts.fill(0)
	for e in sorted:
		if g != _last_groups or e.group >= g:
			e.group = -1
		if e.group >= 0:
			counts[e.group] += 1
	for e in sorted:
		if e.group < 0:
			var m := 0
			for i in g:
				if counts[i] < counts[m]:
					m = i
			e.group = m
			counts[m] += 1
	_last_groups = g
	group_leaders.clear()
	for gi in g:
		var best = null
		for e in sorted:
			if e.group == gi and e.kind != 7 and e.kind != 8 and (best == null or mini(e.kind, 2) > mini(best.kind, 2)):
				best = e
		if best != null:
			group_leaders.append(best)
	leader = group_leaders[0] if not group_leaders.is_empty() else sorted[0]
	_assign_escorts(all)
	for e in all:
		if e in group_leaders:
			e.role = e.Role.LEADER
		elif e.role == e.Role.LEADER:
			e.role = e.Role.FOLLOWER


func leader_of(e: Node) -> Node2D:
	if e.group >= 0 and e.group < group_leaders.size() and is_instance_valid(group_leaders[e.group]):
		return group_leaders[e.group]
	return leader


## Pomieszczenia zajęte przez liderów (poza `self_e`) i zwiadowców, żeby grupy szukały w różnych miejscach.
func _busy_rooms(lvl: Node, self_e: Node = null) -> Array:
	var busy := []
	for l in group_leaders:
		if l == self_e or not is_instance_valid(l):
			continue
		busy.append(lvl.room_of(l.position))
		if not l._path.is_empty():
			busy.append(lvl.room_of(l._path[l._path.size() - 1]))
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.role == e.Role.SCOUT:
			busy.append(lvl.room_of(e.scout_target))
	return busy

## Cel przeszukania: najdawniej odwiedzone pomieszczenie (z lekkÄ… preferencjÄ… bliskich).
func search_target(from: Vector2, skip: Array = []) -> Vector2:
	var lvl := leader.get_parent() if leader != null else null
	if lvl == null:
		return Vector2.ZERO
	var best := -1
	var best_score := INF
	for r in lvl.room_centers.size():
		if r in skip:
			continue
		var score: float = visited.get(r, -1e6) - minf(_heat.get(r, 0.0), 120.0) * 0.5 + from.distance_to(lvl.room_centers[r]) / 100.0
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
	_try_grenade(delta)


const GRENADE_WARN := 1.0
const DANGER_TIME := 4.5
var danger: Array = []  # strefy zagrożenia granatem: [pozycja, pozostały czas]
var _pending_gren: Node = null
var _pending_t := 0.0
var _pending_target := Vector2.ZERO
var _pending_vel := Vector2.ZERO


## Zwiadowca po dojściu rzuca granat w pozycję gracza; gdy ściana zasłania tor, planuje rzut z odbiciem.
func scout_throw(e: Node) -> bool:
	if _pending_gren != null or player.dead or not e.has_grenade or e._t < e.SPAWN_SHIELD:
		return false
	var d: float = e.position.distance_to(player.position)
	if d < GRENADE_MIN or d > GRENADE_MAX:
		return false
	for o in get_tree().get_nodes_in_group("enemies"):
		if o != e and not o.is_queued_for_deletion() and o.position.distance_to(player.position) < 220.0:
			return false
	var v := _plan_throw(e.position, player.position)
	if v == Vector2.ZERO:
		return false
	e.has_grenade = false
	_grenade_cd = maxf(_grenade_cd, randf_range(12.0, 20.0))
	_pending_gren = e
	_pending_t = GRENADE_WARN
	_pending_target = player.position
	_pending_vel = v
	danger.append([_pending_target, DANGER_TIME])
	var tg: Array[Vector2] = [_pending_target]
	e._arrow_targets = tg
	e._arrow_time = GRENADE_WARN
	e.say("Granat!", 2.0)
	return true


## Symuluje lot granatu (tak jak w grenade.gd) i zwraca miejsce, w którym się zatrzyma.
func _sim_throw(from: Vector2, vel: Vector2) -> Vector2:
	var lvl := get_parent()
	var fr: float = preload("res://scripts/grenade.gd").FRICTION
	var dt := 1.0 / 60.0
	var t: float = lvl.TILE
	var p := from
	var v := vel
	var bounces := 0
	for i in 900:
		var s := maxf(v.length() - fr * dt, 0.0)
		if s < 15.0:
			return p
		v = v.normalized() * s
		var nx := p.x + v.x * dt
		var ny := p.y + v.y * dt
		var bx: bool = lvl.is_blocked(int(floorf(nx / t)), int(floorf(p.y / t)))
		var by: bool = lvl.is_blocked(int(floorf(p.x / t)), int(floorf(ny / t)))
		var bd: bool = lvl.is_blocked(int(floorf(nx / t)), int(floorf(ny / t)))
		if bx or by or bd:
			bounces += 1
			if bounces > 2:
				return p
			if bx or not by:
				v.x = -v.x
			if by or not bx:
				v.y = -v.y
			v *= 0.4
		else:
			p = Vector2(nx, ny)
	return p


func _plan_throw(from: Vector2, target: Vector2) -> Vector2:
	var lvl := get_parent()
	var fr: float = preload("res://scripts/grenade.gd").FRICTION
	var best := Vector2.ZERO
	var best_err := INF
	if lvl.has_line_of_sight(from, target):
		var dd := from.distance_to(target)
		var v0 := (target - from).normalized() * sqrt(2.0 * fr * dd) * 1.05
		var end := _sim_throw(from, v0)
		if end.distance_to(target) < 60.0 and end.distance_to(from) > 150.0:
			return v0
	for k in 96:
		var dir := Vector2.from_angle(TAU * float(k) / 96.0)
		for dist in range(200, 1400, 50):
			var v1 := dir * sqrt(2.0 * fr * float(dist))
			var end2 := _sim_throw(from, v1)
			if end2.distance_to(from) < 150.0:
				continue
			var err := end2.distance_to(target)
			if err < best_err:
				best_err = err
				best = v1
	return best if best_err < 120.0 else Vector2.ZERO


func in_danger(p: Vector2, margin: float) -> Vector2:
	for z in danger:
		if p.distance_to(z[0]) < preload("res://scripts/grenade.gd").BLAST_RADIUS + margin:
			return z[0]
	return Vector2.INF


func _try_grenade(delta: float) -> void:
	for z in danger:
		z[1] -= delta
	danger = danger.filter(func(z): return z[1] > 0.0)
	var lvl := get_parent()
	if _pending_gren != null:
		_pending_t -= delta
		if not is_instance_valid(_pending_gren) or _pending_gren._dead:
			_pending_gren = null
		elif _pending_t <= 0.0:
			var e := _pending_gren
			_pending_gren = null
			var g := Node2D.new()
			g.set_script(preload("res://scripts/grenade.gd"))
			g.hostile = true
			g.position = e.position
			var d: float = e.position.distance_to(_pending_target)
			g.vel = (_pending_target - e.position).normalized() * sqrt(2.0 * g.FRICTION * d) * 1.05
			if _pending_vel != Vector2.ZERO:
				g.vel = _pending_vel
				_pending_vel = Vector2.ZERO
			lvl.add_child(g)
		return
	_grenade_cd -= delta
	if _grenade_cd > 0.0 or player.dead:
		return
	for e in _attackers:
		if not e.has_grenade or e._t < e.SPAWN_SHIELD:
			continue
		var d: float = e.position.distance_to(player.position)
		if d < GRENADE_MIN or d > GRENADE_MAX or not lvl.has_line_of_sight(e.position, player.position):
			continue
		var ally_near := false
		for o in get_tree().get_nodes_in_group("enemies"):
			if o != e and not o.is_queued_for_deletion() and o.position.distance_to(player.position) < 220.0:
				ally_near = true
				break
		if ally_near:
			continue
		e.has_grenade = false
		_grenade_cd = randf_range(12.0, 20.0)  # nie wszyscy naraz
		_pending_gren = e
		_pending_t = GRENADE_WARN
		_pending_target = player.position
		danger.append([_pending_target, DANGER_TIME])
		var tg: Array[Vector2] = [_pending_target]
		e._arrow_targets = tg
		e._arrow_time = GRENADE_WARN
		e.say("Granat!", 2.0)
		return


func may_shoot(e: Node) -> bool:
	if mode == Mode.VOLLEY:
		var i := _attackers.find(e)
		return _volley_left > 0.0 and (i < 0 or posmod(i - _turn, _attackers.size()) < roundi(MAX_SHOOTERS * boost()))
	return not _attackers.is_empty() and _attackers[_turn % _attackers.size()] == e


## Pozycja wokĂłĹ‚ gracza przypisana atakujÄ…cemu.
func slot_pos(e: Node) -> Vector2:
	var i := _attackers.find(e)
	if i < 0:
		return player.position
	var base := ((_attackers[0].position - player.position) as Vector2).angle()
	var a := base + TAU * float(i) / _attackers.size()
	return player.position + Vector2.from_angle(a) * SURROUND_DIST


## Każdy obserwator ma stałego ochroniarza (zwykły przeciwnik), który trzyma się blisko niego.
func _assign_escorts(all: Array) -> void:
	for o in all:
		if o.kind != 7:
			continue
		if is_instance_valid(o.escort) and not o.escort._dead and o.escort.guard_of == o:
			continue
		var best = null
		for e in all:
			if e.kind == 7 or e.kind == 8 or e.role == e.Role.LEADER or is_instance_valid(e.guard_of):
				continue
			if best == null or e.position.distance_to(o.position) < best.position.distance_to(o.position):
				best = e
		o.escort = best
		if best != null:
			best.guard_of = o


## Dron znalazł gracza: informowani przeciwnicy zachodzą go z różnych stron (zasadzka).
func ambush(pos: Vector2, src: Node) -> void:
	var lvl: Node = src.get_parent()
	var who := get_tree().get_nodes_in_group("enemies").filter(func(e): return e != src and e.kind < 7 \
			and not e._dead and e.state != e.State.ATTACK and e._flee_time <= 0.0)
	if who.is_empty():
		return
	var base := randf() * TAU
	for i in who.size():
		var e = who[i]
		var a := base + TAU * float(i) / who.size()
		for dist in [320.0, 400.0, 260.0]:
			var pt: Vector2 = pos + Vector2.from_angle(a) * dist
			if lvl.is_blocked(floori(pt.x / lvl.TILE), floori(pt.y / lvl.TILE)):
				continue
			if lvl.find_path(e.position, pt).size() > 1:
				e._last_known = pos
				e.state = e.State.ALERT
				e._alert_hold = -1.0
				e._goto(pt)
				break


func alert_group(src: Node) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		if e != src and e.position.distance_to(src.position) < CALL_RANGE * boost():
			e.call_alert(player.position)

## Gracz stoi w miejscu: 1–2 przeciwników okrąża go bocznym punktem, reszta go przyszpila.
func _try_flank(all: Array, lvl: Node, delta: float) -> void:
	var pp: Vector2 = player.position
	if pp.distance_to(_still_pos) > 60.0:
		var was_long := _still_time >= FLANK_STILL
		_still_pos = pp
		_still_time = 0.0
		if revealed or was_long:
			revealed = false
			for e in all:
				e.unreveal()
	else:
		_still_time += delta
	if _still_time >= REVEAL_STILL:
		revealed = true
		_reveal_cd -= delta
		if _reveal_cd <= 0.0:
			_reveal_cd = 3.0
			for e in all:
				e.reveal(pp)
	_flank_cd -= delta
	if _still_time < FLANK_STILL or _flank_cd > 0.0:
		return
	if all.filter(func(e): return e._flank_time > 0.0).size() >= 2:
		return
	var att := all.filter(func(e): return e.state == e.State.ATTACK and e._flank_time <= 0.0 and e.role != e.Role.LEADER)
	if att.is_empty():
		return
	var e = att.pick_random()
	var base: float = (e.position - pp).angle()
	var sgn := 1.0 if randf() < 0.5 else -1.0
	for a in [1.6, 1.2, 2.0]:
		for s in [sgn, -sgn]:
			var pt: Vector2 = pp + Vector2.from_angle(base + a * s) * 280.0
			if lvl.find_path(e.position, pt).size() > 1 and lvl.has_line_of_sight(pt, pp):
				e._goto(pt)
				e.say("I'll finish him off in a moment!", 3.0)
				e._flank_time = 8.0
				e._tac = e.Tac.OPEN
				_flank_cd = 10.0
				return


func clear_bodies() -> void:
	_bodies.clear()


func add_body(pos: Vector2) -> void:
	_bodies.append({"pos": pos, "t": _clock})


## Znalezione ciało = alarm: znalazca krzyczy, koledzy w zasięgu schodzą się w to miejsce.
func _check_bodies(all: Array) -> void:
	for b in _bodies.duplicate():
		if _clock - b["t"] > 60.0:
			_bodies.erase(b)
			continue
		for e in all:
			if e.state != e.State.SEARCH or e.position.distance_to(b["pos"]) > BODY_SEE:
				continue
			if absf(angle_difference(e.facing, (b["pos"] - e.position).angle())) > 1.0:
				continue
			if not e.get_parent().has_line_of_sight(e.position, b["pos"]):
				continue
			e._icon_time = e.ICON_TIME
			e.say("Man down!", 2.5)
			for o in all:
				if o.position.distance_to(b["pos"]) < CALL_RANGE * boost():
					o.call_alert(b["pos"])
			_bodies.erase(b)
			break