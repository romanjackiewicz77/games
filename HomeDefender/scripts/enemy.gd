extends Node2D
## Przeciwnik: szuka gracza, widzi (stoĹĽek + linia widzenia), sĹ‚yszy (gĹ‚oĹ›noĹ›Ä‡ maleje z odlegĹ‚oĹ›ciÄ…),
## strzela z rozrzutem, ginie od jednego trafienia. Typy: Amator / Ĺšredniak / Zawodowiec.

const Sfx := preload("res://scripts/sfx.gd")
signal killed(xp: int)

var RADIUS := 18.0
const SIGHT_RANGE := 900.0
const NOTICE_TIME := 0.25
const ICON_TIME := 7.0
const SHOT_HEARING_RANGE := 1000.0
const BULLET_SPEED := 3600.0
const SLOW_BULLET_SPEED := 2950.0
var MUZZLE := 30.0

const BulletScript := preload("res://scripts/bullet.gd")
const BloodScript := preload("res://scripts/blood.gd")
const CorpseScript := preload("res://scripts/corpse.gd")

# unik, zapominanie strzaĹ‚u, strzaĹ‚ w zwolnionym tempie, nagroda pd
const KINDS := [
	{"name": "Rookie", "color": Color(1.0, 0.9, 0.1), "dodge": 0.0, "forget": 0.30, "slow": 0.10, "cover": 0.15, "spread": 25.0, "fov_search": 45.0, "fov_shoot": 15.0, "xp": 10},
	{"name": "Mercenary", "color": Color(1.0, 0.55, 0.0), "dodge": 0.10, "forget": 0.15, "slow": 0.0, "cover": 0.85, "spread": 10.0, "fov_search": 55.0, "fov_shoot": 25.0, "xp": 20},
	{"name": "Professional", "color": Color(0.6, 0.2, 0.85), "dodge": 0.20, "forget": 0.0, "slow": 0.0, "cover": 1.0, "spread": 3.0, "fov_search": 95.0, "fov_shoot": 95.0, "xp": 40},
	{"name": "Armored", "color": Color(0.35, 0.4, 0.5), "dodge": 0.0, "forget": 0.0, "slow": 0.0, "cover": 0.5, "spread": 8.0, "fov_search": 60.0, "fov_shoot": 40.0, "xp": 60, "hp": 2},
	{"name": "Shotgunner", "color": Color(0.85, 0.15, 0.15), "dodge": 0.1, "forget": 0.0, "slow": 0.0, "cover": 0.0, "spread": 14.0, "fov_search": 70.0, "fov_shoot": 60.0, "xp": 50, "pellets": 6},
	{"name": "Hunter", "color": Color(0.1, 0.45, 0.3), "dodge": 0.0, "forget": 0.0, "slow": 0.0, "cover": 0.6, "spread": 0.4, "fov_search": 40.0, "fov_shoot": 30.0, "xp": 70, "sight": 1400.0},
	{"name": "Thermal", "color": Color(0.2, 0.75, 0.95), "dodge": 0.1, "forget": 0.0, "slow": 0.0, "cover": 0.7, "spread": 8.0, "fov_search": 70.0, "fov_shoot": 35.0, "xp": 55, "thermal": true},
	{"name": "Observer", "color": Color(0.9, 0.9, 0.9), "dodge": 0.0, "forget": 1.0, "slow": 0.0, "cover": 0.0, "spread": 30.0, "fov_search": 0.0, "fov_shoot": 0.0, "xp": 45},
	{"name": "Heavy", "color": Color(0.3, 0.33, 0.22), "dodge": 0.0, "forget": 0.0, "slow": 0.0, "cover": 0.0, "spread": 0.0, "fov_search": 65.0, "fov_shoot": 65.0, "xp": 90, "hp": 3}
]

const ShellScript := preload("res://scripts/shell.gd")
const HEAVY_GUN := preload("res://items/heavy_gun.png")
const HEAVY_RANGE := 1000.0
const HEAVY_HALF_FOV := deg_to_rad(32.5)
const HEAVY_DEPLOY := 15.0
const HEAVY_SPEED := 110.0
var _hv_phase := 0  # 0 marsz, 1 rozkładanie, 2 stanowisko
var _hv_spot := Vector2.ZERO
var _hv_base := 0.0
var _hv_timer := 0.0
var _hv_sweep := 0.0
var _hv_target := false
var _hv_lost := 0.0
var _hv_burst := 0
var _hv_cd := 0.0
var _hv_init := false

const DRONE_SPEED := 170.0
const DRONE_ICON := preload("res://items/drone.png")
const DRONE_FOV := 1.57
const DRONE_RANGE := 520.0
var drone_pos := Vector2.ZERO
var drone_dir := 0.0
var _drone_target := Vector2.ZERO
var _drone_cd := 0.0
var escort: Node2D
var guard_of: Node2D


var drone_down := 0.0
var _drone_vel := Vector2.ZERO
var _drone_path := PackedVector2Array()
var _drone_path_i := 0
var _drone_scan := 0.0
var _drone_hold := 0.0
var _drone_moving := false
var _shot_pos := Vector2.ZERO
var _kamikaze := false
var _kamikaze_lock := false  # kamikadze zobaczył gracza i leci prosto na niego
var _drone_visited: Array[Vector2] = []
var _drone_hear_cd := 0.0
const DRONE_HEAR := 2.5


func _drone_listen(delta: float, lvl: Node) -> void:
	_drone_hear_cd -= delta
	if _drone_hear_cd > 0.0 or _drone_hold > 0.0 or player.dead:
		return
	var r: float = player.noise_radius * DRONE_HEAR
	if r <= 0.0 or drone_pos.distance_to(player.position) > r:
		return
	var p: PackedVector2Array = lvl.find_path(drone_pos, player.position)
	if p.size() < 2:
		return
	_drone_hear_cd = 1.0
	_drone_path = p
	_drone_path_i = 1
	_drone_target = player.position
	_drone_moving = true
	_drone_scan = 0.0
const KAMIKAZE_SPEED := 220.0
const KAMIKAZE_BLAST := 50.0


## Czas odbudowy drona: na mapie 2 o połowę krótszy.
func _rebuild_time() -> float:
	return 30.0 if get_parent().map_index == 1 else 60.0


func _kamikaze_step(delta: float, lvl: Node) -> void:
	if player.dead:
		return
	var to := player.position - drone_pos
	if to.length() <= KAMIKAZE_BLAST:
		var g := Node2D.new()
		g.set_script(preload("res://scripts/grenade.gd"))
		g.position = drone_pos
		g.hostile = true
		lvl.add_child(g)
		g._explode()
		drone_down = _rebuild_time()
		_kamikaze_lock = false
		_shot_pos = position
		say("Preparing a new drone!", 3.0)
		return
	drone_dir = to.angle()
	drone_pos = lvl.resolve_circle(drone_pos + to.normalized() * KAMIKAZE_SPEED * delta, 8.0)

func shoot_drone() -> void:
	drone_down = _rebuild_time()
	_shot_pos = drone_pos
	say("Preparing a new drone!", 3.0)
	Sfx.play_at("kill", drone_pos)
	for o in get_tree().get_nodes_in_group("enemies"):
		if o != self and o.kind != 7 and o.position.distance_to(position) < 700.0:
			o.say("Observer is rebuilding the drone.", 3.0)
			break


func _drone_move(delta: float, lvl: Node) -> void:
	if _drone_path_i >= _drone_path.size():
		if _drone_moving:
			_drone_moving = false
			_drone_scan = 3.0
			if lvl.room_centers.has(_drone_target) and not _drone_visited.has(_drone_target):
				_drone_visited.append(_drone_target)
			return
		var cand: Array[Vector2] = []
		if _drone_target != Vector2.ZERO and drone_pos.distance_to(_drone_target) > 60.0:
			cand.append(_drone_target)
		var rooms: Array = lvl.room_centers.filter(func(r): return not _drone_visited.has(r))
		if rooms.is_empty():
			_drone_visited.clear()
			rooms = lvl.room_centers.duplicate()
		rooms.shuffle()
		for r in rooms:
			cand.append(r)
		for t in cand:
			var p: PackedVector2Array = lvl.find_path(drone_pos, t)
			if p.size() > 1:
				_drone_path = p
				_drone_path_i = 1
				_drone_target = t
				_drone_moving = true
				break
		if not _drone_moving:
			_drone_target = Vector2.ZERO
			_drone_scan = 1.0
			return
	var want := Vector2.ZERO
	if _drone_path_i < _drone_path.size():
		var wp := _drone_path[_drone_path_i]
		if drone_pos.distance_to(wp) < 40.0:
			_drone_path_i += 1
		want = (wp - drone_pos).normalized() * DRONE_SPEED
	_drone_vel = _drone_vel.move_toward(want, 220.0 * delta)
	drone_pos = lvl.resolve_circle(drone_pos + _drone_vel * delta, 8.0)
	if _drone_vel.length() > 20.0:
		drone_dir = rotate_toward(drone_dir, _drone_vel.angle(), 5.0 * delta)


func _drone_step(delta: float) -> void:
	var lvl := get_parent()
	if drone_down > 0.0:
		drone_down -= delta
		drone_pos = position
		if drone_down <= 0.0:
			_drone_target = _shot_pos
			_drone_path = PackedVector2Array()
			_drone_path_i = 0
			_drone_vel = Vector2.ZERO
			drone_dir = (_shot_pos - position).angle()
			_kamikaze = true
			_kamikaze_lock = false
			_drone_cd = 0.0
			say("Kamikaze drone launched!", 2.0)
		return
	if _kamikaze_lock:
		_kamikaze_step(delta, lvl)
		return
	if drone_pos == Vector2.ZERO:
		drone_pos = position
		_drone_target = position
	_drone_cd = maxf(_drone_cd - delta, 0.0)
	_drone_listen(delta, lvl)
	if _drone_hold > 0.0:
		_drone_hold -= delta
		_drone_vel = _drone_vel.move_toward(Vector2.ZERO, 300.0 * delta)
		drone_pos = lvl.resolve_circle(drone_pos + _drone_vel * delta, 8.0)
		if _drone_hold <= 0.0:
			_drone_retreat(lvl)
	elif _drone_scan > 0.0:
		_drone_scan -= delta
		_drone_vel = _drone_vel.move_toward(Vector2.ZERO, 300.0 * delta)
		drone_pos = lvl.resolve_circle(drone_pos + _drone_vel * delta, 8.0)
		drone_dir = wrapf(drone_dir + TAU / 3.0 * delta, -PI, PI)
	else:
		_drone_move(delta, lvl)
	if _drone_cd > 0.0 or player.dead or player.in_shadow or _t < SPAWN_SHIELD:
		return
	var pd := player.position - drone_pos
	if pd.length() > DRONE_RANGE * player.visibility:
		return
	if absf(angle_difference(drone_dir, pd.angle())) > DRONE_FOV * 0.5:
		return
	if not lvl.has_line_of_sight(drone_pos, player.position):
		return
	if _kamikaze:
		_kamikaze_lock = true
		say("Target locked!", 2.0)
		return
	_drone_cd = 8.0
	_arrow_targets = [player.position] as Array[Vector2]
	_arrow_time = 3.0
	say("Found him!", 3.0)
	lvl.director.ambush(player.position, self)
	_drone_scan = 0.0
	_drone_hold = 2.0


func _drone_retreat(lvl: Node) -> void:
	var pp: Vector2 = player.position
	for _i in 30:
		var t := pp + Vector2.from_angle(randf() * TAU) * randf_range(800.0, 900.0)
		if lvl.is_blocked(floori(t.x / lvl.TILE), floori(t.y / lvl.TILE)):
			continue
		var p: PackedVector2Array = lvl.find_path(drone_pos, t)
		if p.size() > 1:
			_drone_path = p
			_drone_path_i = 1
			_drone_target = t
			_drone_moving = true
			_drone_scan = 0.0
			return

enum State { SEARCH, ALERT, ATTACK }
enum Tac { OPEN, TO_COVER, HIDE, PEEK }

const PEEK_NOTICE := 0.08

enum Role { FOLLOWER, LEADER, SCOUT }

var role := Role.FOLLOWER
var scout_target := Vector2.ZERO
var _scout_time := 0.0
var _arrow_targets: Array[Vector2] = []
var group := -1
var _arrow_time := 0.0
var _say_text := ""
var _say_time := 0.0
var _reply_delay := 0.0
var _alert_hold := -1.0
var _flank_time := 0.0
var _extra_leg := false
var _last_dir := Vector2.ZERO
const SAFE_DIST_MIN := 250.0
const SAFE_DIST_MAX := 350.0
var _vigil_time := 0.0
const VIGIL_TIME := 20.0
var _pause := 0.0
var _t := 0.0
var _back_time := 0.0
var _side_queue: Array = []
var _side_t := 0.0
var _side_ang := 0.0
var _side_cd := 0.0
var _back_cd := randf_range(4.0, 12.0)
var _look_base := 0.0
var _tac := Tac.OPEN
var _tac_timer := 0.0
var _peek_shot := false
const GUN_ICONS := [preload("res://items/pistol.png"), preload("res://items/shotgun.png"), preload("res://items/sniper-rifle.png"), preload("res://items/uzi.png")]
var has_uzi := false
var _uzi_rolled := false
var _burst_left := 0
var _burst_t := 0.0

var kind := 0
var player: Node2D
var state := State.SEARCH
var facing := 0.0
var _path := PackedVector2Array()
var _path_i := 0
var _see_timer := 0.0
var _lost_timer := 0.0
var _last_known := Vector2.ZERO
var _shoot_cd := 1.0
var _icon_time := 0.0
var _hear_timer := 0.0
var _repath_timer := 0.0
var _dodge_vel := Vector2.ZERO
var _dodge_time := 0.0
var _fov := 1.0
var _sees := false
var has_grenade := true
var _hp := 1
var _max_hp := 1
var _hp_show := 0.0
var _dead := false
var _charge := 0.0  # snajper: czas do strzału (laser widoczny)
var _flash := 0.0
var stealth_kill := false
var _stuck_time := 0.0
const JUMP_TIME := 0.3
var _jump_t := 0.0
var _jump_cd := 0.0
var _crowd_t := 0.0
var _jump_from := Vector2.ZERO
var _jump_to := Vector2.ZERO
var _stuck_count := 0
var _wp_idx := -1
var _wp_best := INF
var _wp_t := 0.0
var _free_time := 0.0
var _torch: PointLight2D
static var _torch_tex: ImageTexture


static func _make_torch_tex() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx := (x - n * 0.5) / (n * 0.5)
			var dy := (y - n * 0.5) / (n * 0.5)
			var r := sqrt(dx * dx + dy * dy)
			var v := 0.0
			if r < 0.1:
				v = 0.45
			elif dx > 0.0 and r < 1.0:
				var k := clampf(1.0 - absf(atan2(dy, dx)) / 0.42, 0.0, 1.0)
				v = (1.0 - r) * (k * k * (3.0 - 2.0 * k))
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	return ImageTexture.create_from_image(img)


func set_torch(on: bool) -> void:
	if on and _torch == null:
		if _torch_tex == null:
			_torch_tex = _make_torch_tex()
		_torch = PointLight2D.new()
		_torch.texture = _torch_tex
		_torch.texture_scale = 3.4
		_torch.energy = 1.3
		_torch.color = Color(1.0, 0.95, 0.75)
		_torch.rotation = facing
		add_child(_torch)
	elif not on and _torch != null:
		_torch.queue_free()
		_torch = null


func has_torch() -> bool:
	return _torch != null


func _process(_delta: float) -> void:
	if _torch != null:
		_torch.rotation = facing


func _ready() -> void:
	RADIUS *= get_parent().char_scale
	MUZZLE *= get_parent().char_scale
	add_to_group("enemies")
	_hp = KINDS[kind].get("hp", 1)
	_max_hp = _hp
	facing = randf() * TAU
	_pick_patrol()


static var SPAWN_SHIELD := 5.0


func hit(dir: Vector2) -> void:
	if _t < SPAWN_SHIELD or _dead:
		return
	if stealth_kill:
		_hp = 1
	_hp -= 1
	if _hp > 0:
		_flash = 0.15
		_hp_show = 3.0
		Sfx.play_at("broken" if _hp == 1 and _max_hp > 1 else "ping", position)
		return
	_dead = true
	if kind == 7 and drone_down <= 0.0 and drone_pos != Vector2.ZERO:
		var cr := Node2D.new()
		cr.set_script(preload("res://scripts/drone_crash.gd"))
		cr.position = drone_pos
		cr.size = 26.4 if get_parent().map_index == 5 else 17.6
		get_parent().add_child(cr)
	Sfx.play_at("kill", position)
	Sfx.play_at("groan%d" % randi_range(1, 5), position)
	get_parent().on_enemy_killed(self)
	for o in get_tree().get_nodes_in_group("enemies"):
		if o != self and not o.is_queued_for_deletion() and o.position.distance_to(position) < 700.0 \
				and get_parent().has_line_of_sight(position, o.position):
			o.scare(0.8)
	var blood := Node2D.new()
	blood.set_script(BloodScript)
	blood.position = position + dir * 10.0 if get_parent().ray_dist(position, dir.normalized(), 10.0) >= 10.0 else position
	blood.dir = dir.normalized()
	get_parent().add_child(blood)
	get_parent().move_child(blood, 0)
	var corpse := Node2D.new()
	corpse.set_script(CorpseScript)
	corpse.position = position
	corpse.dir = dir.normalized()
	corpse.facing = facing
	corpse.color = Color(0.9, 0.05, 0.05) if role == Role.LEADER else KINDS[kind]["color"]
	get_parent().add_child(corpse)
	get_parent().move_child(corpse, 1)
	killed.emit(KINDS[kind]["xp"])
	get_parent().director.add_body(position)
	queue_free()


func react_shot(pos: Vector2, dir: Vector2, silenced: bool) -> void:
	if kind == 8:
		return
	_try_dodge(pos, dir)
	if silenced:
		return
	var d := position.distance_to(pos)
	if d < SHOT_HEARING_RANGE and randf() < 0.3 + 0.7 * (1.0 - d / SHOT_HEARING_RANGE):
		get_parent().director.boosted = true
		if player.in_shadow and not _sees and kind != 5 and _flee_time <= 0.0 and get_parent().ray_dist(position, (pos - position).normalized(), d) >= d - 20.0:
			_hear(pos)
			_suppress = SUPPRESS_TIME
			_suppress_pos = pos
			_icon_time = ICON_TIME
			return
		_hear(pos)


func _try_dodge(pos: Vector2, dir: Vector2) -> void:
	if _dodge_time > 0.0 or randf() >= KINDS[kind]["dodge"]:
		return
	var rel := position - pos
	var along := rel.dot(dir)
	if along <= 0.0 or absf(rel.cross(dir)) > 36.0:
		return
	if get_parent().ray_dist(pos, dir, along) < along:
		return
	var side := dir.orthogonal() * (1.0 if randf() < 0.5 else -1.0)
	var lvl := get_parent()
	var probe := position + side * 32.0
	if lvl.is_blocked(int(probe.x / lvl.TILE), int(probe.y / lvl.TILE)):
		side = -side
	_dodge_vel = side * 350.0
	_dodge_time = 0.22


## WoĹ‚anie od kolegi z grupy: idĹş w stronÄ™ gracza (bez ikony â€ž!").
func call_alert(pos: Vector2) -> void:
	if state != State.SEARCH:
		return
	_last_known = pos
	state = State.ALERT
	_goto_safe(pos)


## Strzały z cienia: wróg widzi tylko źródło dźwięku, więc ostrzeliwuje to miejsce.
const SUPPRESS_TIME := 4.0
var _suppress := 0.0
var _suppress_pos := Vector2.ZERO


func _suppress_step(delta: float) -> void:
	_suppress -= delta
	var aim := (_suppress_pos - position).angle()
	facing = rotate_toward(facing, aim, 10.0 * delta)
	_shoot_cd -= delta
	if _shoot_cd <= 0.0 and absf(angle_difference(facing, aim)) < 0.2:
		_shoot_cd = randf_range(0.2, 0.4)
		_fire()
	if _suppress <= 0.0 and state != State.ATTACK:
		_goto_safe(_suppress_pos)


## Dbanie o własne życie zależne od typu (0 = lekkomyślny, 1 = bardzo ostrożny).
## Wybuch granatu, zauważenie gracza i śmierć kolegi na oczach wzmagają ostrożność na kilka sekund.
const CAUTION := [0.15, 0.5, 0.85, 0.4, 0.1, 0.9, 0.6, 0.5, 0.0]
const FEAR_TIME := 8.0
var _fear := 0.0
var _wary_cd := 0.0


func _care() -> float:
	var c: float = CAUTION[kind]
	return c if _fear > 0.0 else c * 0.35


func scare(strength := 1.0) -> void:
	_fear = maxf(_fear, FEAR_TIME * strength * (0.5 + CAUTION[kind]))
	if _t < SPAWN_SHIELD or _dead:
		return
	if state == State.ATTACK and not _sees and _tac == Tac.OPEN and randf() < CAUTION[kind]:
		_go_cover()
	elif state == State.SEARCH:
		_pause = maxf(_pause, CAUTION[kind] * 2.0)


## Gracz długo stoi w miejscu: wróg zna jego położenie i idzie go wyeliminować (ostrożni zatrzymują się dalej).
var _revealed := false


func reveal(pos: Vector2) -> void:
	if _sees or state == State.ATTACK or _t < SPAWN_SHIELD or _dead or _flee_time > 0.0:
		return
	if not _revealed:
		say("I'll finish him off in a moment!", 3.0)
	_revealed = true
	_trail_on = false
	_last_known = pos
	state = State.ALERT
	_alert_hold = -1.0
	_icon_time = ICON_TIME
	_goto(pos)
	var stop: float = 130.0 + 150.0 * CAUTION[kind]
	for i in range(_path_i, _path.size()):
		if _path[i].distance_to(pos) <= stop:
			_path.resize(maxi(i, _path_i))
			break


func unreveal() -> void:
	_flank_time = 0.0
	if not _revealed and not (state == State.ALERT and not _sees and _t >= SPAWN_SHIELD):
		return
	_revealed = false
	if not _sees and state == State.ALERT:
		state = State.SEARCH
		_path = PackedVector2Array()
		_path_i = 0
		_icon_time = 0.0


func _hear(pos: Vector2) -> void:
	if kind == 8 or _sees or state == State.ATTACK:
		return
	_icon_time = ICON_TIME
	_trail_on = false
	_last_known = pos
	state = State.ALERT
	_goto_safe(pos)


## Czujnik termalny: ślady butów gracza w stożku. Znaleziony ślad zwołuje kolegów w promieniu 4 m.
const THERMAL_CALL := 400.0
var _print_cd := 0.0


func _visible_prints() -> Array:
	var out: Array = []
	var lvl := get_parent()
	var half := _fov * 0.5 + 0.1
	for p in player.prints:
		var d: float = position.distance_to(p["pos"])
		if d > _sight() or absf(angle_difference(facing, (p["pos"] - position).angle())) > half:
			continue
		if lvl.has_line_of_sight(position, p["pos"]):
			out.append(p)
	return out


func _watch_prints(delta: float) -> void:
	_print_cd -= delta
	if _print_cd > 0.0 or state != State.SEARCH or _flee_time > 0.0 or player.dead:
		return
	_print_cd = 0.3
	var best: Dictionary = {}
	for p in _visible_prints():
		if best.is_empty() or p["age"] < best["age"]:
			best = p
	if best.is_empty():
		return
	_icon_time = ICON_TIME
	say("Thermal tracks!", 2.5)
	for o in get_parent().get_children():
		if o != self and o.has_method("call_prints") and o.position.distance_to(position) < THERMAL_CALL:
			o.call_prints(best["id"], best["pos"])
	call_prints(best["id"], best["pos"])


## Koledzy schodzą się do śladu, potem idą po kolejnych (nowszych) śladach w stronę gracza.
const PRINT_NEXT := 150.0
var _print_follow := false
var _print_cur := 0
var _follow_cd := 0.0


func call_prints(id: int, pos: Vector2) -> void:
	if state != State.SEARCH or _flee_time > 0.0:
		return
	_print_follow = true
	_print_cur = id
	_last_known = pos
	state = State.ALERT
	_goto(pos)
	_alert_hold = -1.0


func _follow_prints(delta: float) -> void:
	if not _print_follow:
		return
	if state != State.ALERT or _flee_time > 0.0 or player.dead:
		_print_follow = false
		return
	_follow_cd -= delta
	if _follow_cd > 0.0 or _path_i < _path.size():
		return
	_follow_cd = 0.25
	var lvl := get_parent()
	var best: Dictionary = {}
	for p in player.prints:
		if p["id"] <= _print_cur or position.distance_to(p["pos"]) > PRINT_NEXT:
			continue
		if not lvl.has_line_of_sight(position, p["pos"]):
			continue
		if best.is_empty() or p["id"] > best["id"]:
			best = p
	if best.is_empty():
		_print_follow = false
		return
	_print_cur = best["id"]
	_last_known = best["pos"]
	_goto(best["pos"])
	_alert_hold = -1.0


func _draw_prints() -> void:
	var pc := Color(0.4, 0.8, 1.0) if player.boots_t > 0.0 else Color(1.0, 0.1, 0.05)
	for p in _visible_prints():
		var a: float = 1.0 - p["age"] / player.PRINT_LIFE
		draw_set_transform(p["pos"] - position, p["ang"], Vector2.ONE)
		draw_rect(Rect2(Vector2(-RADIUS * 0.45, -RADIUS * 0.22), Vector2(RADIUS * 0.9, RADIUS * 0.44)), Color(pc.r, pc.g, pc.b, 0.85 * a))
	draw_set_transform(Vector2.ZERO)


func _sight() -> float:
	return KINDS[kind].get("sight", SIGHT_RANGE) * get_parent().light


## Ucieczka przed granatem gracza: po zauważeniu granatu tylko 10% przeciwników naprawdę ucieka
## (biegnie poza zasięg wybuchu), reszta panikuje chwilę i zastyga.
const GRENADE_NOTICE := 260.0
const FLEE_SUCCESS := 0.10
var _flee_time := 0.0
var _flee_from: Node2D
var _flee_ok := false
var _flee_panic := 0.0
var _flee_rot := 0.0
var _flee_fast := false
var _seen_grenades: Array = []


## Ślad krwi rannego gracza: zauważony ślad zwołuje kolegów, potem idą od kropli do kropli
## (tempo ALERT, stop w bezpiecznej odległości od gracza).
const TRAIL_SEE := 220.0
const TRAIL_STEP := 110.0
var _trail_on := false
var _trail_idx := 0
var _trail_cd := 0.0
var _fov_pts := PackedVector2Array()  # stożek widzenia liczony ok. 17 razy/s, nie co klatkę
var _fov_ok := false
var _fov_stamp := 0


func _trail_drops() -> Array:
	return get_tree().get_nodes_in_group("blood_trail")


func call_trail(idx: int, pos: Vector2) -> void:
	if state != State.SEARCH or _flee_time > 0.0:
		return
	_trail_on = true
	_trail_idx = idx
	state = State.ALERT
	_goto(pos)
	_alert_hold = -1.0


func _watch_trail(delta: float) -> void:
	if state == State.ATTACK or _flee_time > 0.0 or player.dead:
		_trail_on = false
		return
	_trail_cd -= delta
	if _trail_cd > 0.0:
		return
	_trail_cd = 0.25
	var lvl := get_parent()
	if state == State.SEARCH:
		var best: Node2D = null
		for d in _trail_drops():
			if position.distance_to(d.position) > TRAIL_SEE:
				continue
			if absf(angle_difference(facing, (d.position - position).angle())) > _fov * 0.5 + 0.4:
				continue
			if not lvl.has_line_of_sight(position, d.position):
				continue
			if best == null or d.idx > best.idx:
				best = d
		if best == null:
			return
		_icon_time = ICON_TIME
		say("Blood trail!", 2.5)
		var dir = lvl.director
		for o in lvl.get_children():
			if o != self and o.has_method("call_trail") and o.position.distance_to(position) < dir.CALL_RANGE * dir.boost():
				o.call_trail(best.idx, best.position)
		call_trail(best.idx, best.position)
	elif state == State.ALERT and _trail_on and _path_i >= _path.size():
		if position.distance_to(player.position) < SAFE_DIST_MIN:
			_trail_on = false
			return
		var next: Node2D = null
		for d in _trail_drops():
			if d.idx <= _trail_idx or position.distance_to(d.position) > TRAIL_STEP:
				continue
			if next == null or d.idx < next.idx:
				if lvl.has_line_of_sight(position, d.position):
					next = d
		if next == null:
			_trail_on = false
			return
		_trail_idx = next.idx
		_goto(next.position)
		_alert_hold = -1.0


func _watch_grenades(delta: float) -> void:
	if _flee_time > 0.0:
		return
	var lvl := get_parent()
	for g in get_tree().get_nodes_in_group("grenades"):
		if g._boom >= 0.0 or g.smoke_only or g in _seen_grenades:
			continue
		if g.hostile:
			var gd: float = position.distance_to(g.position)
			if g.vel != Vector2.ZERO or gd > g.blast + 60.0 or (gd > 40.0 and not lvl.has_line_of_sight(position, g.position)):
				continue
			_seen_grenades.append(g)
			_flee_from = g
			_flee_ok = true
			_flee_rot = randf_range(-1.3, 1.3)
			_flee_fast = true
			_flee_panic = 0.0
			_flee_time = 8.0
			_path.clear()
			_path_i = 0
			say("Grenade!", 1.5)
			return
		if position.distance_to(g.position) > GRENADE_NOTICE or not lvl.has_line_of_sight(position, g.position):
			continue
		_seen_grenades.append(g)
		_flee_from = g
		_flee_ok = randf() < FLEE_SUCCESS
		_flee_rot = 0.0
		_flee_fast = false
		_flee_panic = 0.6
		_flee_time = 8.0
		_path.clear()
		_path_i = 0
		say("Grenade!", 1.5)
		return


func _flee_step(delta: float) -> void:
	_flee_time -= delta
	if not is_instance_valid(_flee_from) or _flee_from._boom >= 0.0:
		_flee_time = 0.0
		return
	var away: Vector2 = position - _flee_from.position
	if _flee_ok and away.length() > _flee_from.BLAST_RADIUS + 50.0:
		_flee_time = 0.0
		return
	var speed := 0.0
	if _flee_ok:
		speed = 240.0 if _flee_fast else 170.0
	elif _flee_panic > 0.0:
		_flee_panic -= delta
		speed = 70.0
	if speed == 0.0:
		return
	var lvl := get_parent()
	var base := (away.normalized() if away.length() > 1.0 else Vector2.from_angle(randf() * TAU)).rotated(_flee_rot)
	var best := base
	var best_len := -1.0
	for a in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var dir := base.rotated(a)
		var l: float = lvl.ray_dist(position, dir, 60.0)
		if l > best_len + 0.1:
			best_len = l
			best = dir
	facing = rotate_toward(facing, best.angle(), 12.0 * delta)
	position = lvl.resolve_circle(position + best * speed * _map_speed() * delta, RADIUS)


func _physics_process(delta: float) -> void:
	_t += delta
	_flash = maxf(_flash - delta, 0.0)
	_fear = maxf(_fear - delta, 0.0)
	_hp_show = maxf(_hp_show - delta, 0.0)
	if _burst_left > 0:
		_burst_t -= delta
		if _burst_t <= 0.0:
			_burst_t = 0.09
			_burst_left -= 1
			if _dead or player.dead:
				_burst_left = 0
			else:
				_fire()
	if _charge > 0.0:
		_charge -= delta
		if _charge <= 0.0 and not player.dead:
			facing = (player.position - position).angle()
			_fire()
			_shoot_cd = 3.5
	_arrow_time = maxf(_arrow_time - delta, 0.0)
	_say_time = maxf(_say_time - delta, 0.0)
	if _reply_delay > 0.0:
		_reply_delay -= delta
		if _reply_delay <= 0.0:
			say(get_parent().director.REPLIES.pick_random(), 3.0)
	if kind == 7:
		_drone_step(delta)
	if kind == 8:
		_heavy_step(delta)
		return
	_sees = _can_see_player()
	_icon_time = 0.0 if _sees else maxf(_icon_time - delta, 0.0)
	if _t >= SPAWN_SHIELD:
		_hear_player(delta)
	_update_state(delta)
	if _t >= SPAWN_SHIELD:
		_watch_grenades(delta)
		_watch_trail(delta)
		_follow_prints(delta)
		if KINDS[kind].has("thermal") and player.boots_t <= 0.0:
			_watch_prints(delta)
	if _flee_time > 0.0:
		_flee_step(delta)
		queue_redraw()
		return

	if _jump_t > 0.0:
		_jump_t = maxf(_jump_t - delta, 0.0)
		var k := 1.0 - _jump_t / JUMP_TIME
		position = _jump_from.lerp(_jump_to, k)
		queue_redraw()
		return

	var zone: Vector2 = get_parent().director.in_danger(position, 30.0)
	if zone != Vector2.INF:
		var out := (position - zone).normalized() if position.distance_to(zone) > 1.0 else Vector2.from_angle(randf() * TAU)
		facing = rotate_toward(facing, out.angle(), 12.0 * delta)
		position = get_parent().resolve_circle(position + out * 200.0 * _map_speed() * delta, RADIUS)
		queue_redraw()
		return
	if _suppress > 0.0 and not _sees and _t >= SPAWN_SHIELD:
		_suppress_step(delta)
		queue_redraw()
		return
	_suppress = 0.0

	var move_speed := 0.0
	var aim_target := NAN
	match state:
		State.SEARCH:
			move_speed = _search_step(delta)
		State.ALERT:
			move_speed = 130.0 * (1.0 - 0.35 * _care())
			if _path_i >= _path.size():
				move_speed = 0.0
				aim_target = (_last_known - position).angle()
				if _extra_leg:
					_extra_leg = false
					var lvl := get_parent()
					var d: float = minf(lvl.ray_dist(_last_known, _last_dir, 220.0) - 25.0, 220.0)
					if _last_dir != Vector2.ZERO and d > 40.0:
						_last_known += _last_dir * d
						_goto(_last_known)
						return
				if _alert_hold < 0.0:
					_alert_hold = 3.0
				_alert_hold -= delta
				if _alert_hold <= 0.0:
					_alert_hold = -1.0
					state = State.SEARCH
		State.ATTACK:
			if _flank_time > 0.0:
				_flank_time -= delta
				move_speed = 170.0
				if _path_i >= _path.size():
					_flank_time = 0.0
				if _sees:
					aim_target = (player.position - position).angle()
					_try_shoot(delta)
			elif _tac != Tac.OPEN:
				var res := _tactic_step(delta)
				move_speed = res.x
				aim_target = res.y
			elif _sees:
				aim_target = (player.position - position).angle()
				# widzi gracza: strzela z miejsca, z maksymalnej odległości, bez podchodzenia
				_try_shoot(delta)
				if kind == 4 and position.distance_to(player.position) > 220.0:
					_repath_timer -= delta
					if _repath_timer <= 0.0:
						_repath_timer = 0.5
						_goto(player.position)
					move_speed = 170.0
			else:
				move_speed = 250.0 * (1.0 - 0.55 * _care())
				_wary_cd -= delta
				if _wary_cd <= 0.0 and _care() >= 0.3:
					_wary_cd = 4.0
					if randf() < _care():
						_go_cover()
				if _path_i >= _path.size():
					_goto(_last_known)
	_fov = deg_to_rad(KINDS[kind]["fov_shoot"] if (state == State.ATTACK and _sees) else KINDS[kind]["fov_search"])
	if state != State.SEARCH:
		_vigil_time = 0.0
	elif _vigil_time > 0.0:
		_fov *= 2.0

	var vel := Vector2.ZERO
	if _dodge_time > 0.0:
		_dodge_time -= delta
		vel = _dodge_vel
	elif move_speed > 0.0 and _path_i < _path.size():
		var wp: Vector2 = get_parent().resolve_circle(_path[_path_i], RADIUS)
		var to := wp - position
		if to.length() < 8.0 or _wp_stalled(delta, to.length()):
			_path_i += 1
		else:
			vel = to.normalized() * move_speed * _map_speed()
			if get_parent().director.in_danger(position + vel * delta * 3.0, 30.0) != Vector2.INF:
				vel = Vector2.ZERO
			_look_base = vel.angle()
			if is_nan(aim_target) and state != State.SEARCH:
				aim_target = vel.angle()
	var side_glance := false
	if kind == 2 and state == State.SEARCH and vel != Vector2.ZERO:
		_side_cd -= delta
		if _side_t <= 0.0 and _side_queue.is_empty() and _side_cd <= 0.0:
			var lvl = get_parent()
			if lvl.ray_dist(position, Vector2.from_angle(_look_base), 160.0) >= 120.0:
				for s in [-1.0, 1.0]:
					var a: float = _look_base + s * PI * 0.5
					if lvl.ray_dist(position, Vector2.from_angle(a), 160.0) >= 110.0:
						_side_queue.append(a)
			_side_cd = 1.5
		if _side_t <= 0.0 and not _side_queue.is_empty():
			_side_ang = _side_queue.pop_front()
			_side_t = 0.25
		if _side_t > 0.0:
			_side_t -= delta
			aim_target = _side_ang
			side_glance = true
	else:
		_side_queue.clear()
		_side_t = 0.0
	if is_nan(aim_target) and state == State.SEARCH:
		if _vigil_time > 0.0:
			aim_target = sin(_t * 0.7) * PI
		else:
			_back_cd -= delta
			if _back_cd <= 0.0 and _back_time <= 0.0:
				_back_time = 4.0
				_back_cd = randf_range(8.0, 16.0)
			if _back_time > 0.0:
				_back_time -= delta
				aim_target = _look_base + PI
			else:
				aim_target = _look_base + sin(_t * 1.6 + float(get_instance_id() % 7)) * 0.9
	if not is_nan(aim_target):
		facing = rotate_toward(facing, aim_target, (40.0 if side_glance else (14.0 if _back_time > 0.0 else 6.0)) * delta)
	if vel != Vector2.ZERO:
		var before := position
		position = get_parent().resolve_circle(position + vel * delta, RADIUS)
		var moved := position.distance_to(before)
		_check_stuck(delta, vel, moved)
		_crowd_check(delta, vel, moved)
	else:
		_stuck_time = 0.0
		_crowd_t = 0.0
	_separate()
	queue_redraw()


## Tłok: gdy wróg chce iść, ale w grupie prawie stoi, skacze do wolnego miejsca (maks. 4 średnice ciała).
func _crowd_check(delta: float, vel: Vector2, moved: float) -> void:
	_jump_cd = maxf(_jump_cd - delta, 0.0)
	if moved >= vel.length() * delta * 0.4:
		_crowd_t = 0.0
		return
	var near := 0
	for o in get_tree().get_nodes_in_group("enemies"):
		if o != self and not o._dead and position.distance_to(o.position) < RADIUS * 2.6:
			near += 1
	if near < 2:
		_crowd_t = 0.0
		return
	_crowd_t += delta
	if _crowd_t < 0.6 or _jump_cd > 0.0:
		return
	var lvl := get_parent()
	var base := vel.normalized()
	for dist in [RADIUS * 8.0, RADIUS * 6.0, RADIUS * 4.0, RADIUS * 3.0]:
		for a in [0.0, 0.4, -0.4, 0.8, -0.8]:
			var dir := base.rotated(a)
			if lvl.ray_dist(position, dir, dist + RADIUS) < dist + RADIUS:
				continue
			var dest: Vector2 = position + dir * dist
			if lvl.resolve_circle(dest, RADIUS).distance_to(dest) > 1.0 or _spot_taken(dest):
				continue
			_jump_from = position
			_jump_to = dest
			_jump_t = JUMP_TIME
			_jump_cd = 2.0
			_crowd_t = 0.0
			return
	_crowd_t = 0.0


func _spot_taken(p: Vector2) -> bool:
	for o in get_tree().get_nodes_in_group("enemies"):
		if o != self and not o._dead and p.distance_to(o.position) < RADIUS * 2.0:
			return true
	return false


## Wrogowie nie nakładają się na siebie (dopuszczalne 5% zagłębienia) – rozsuwają się nawzajem.
func _separate() -> void:
	var min_d := RADIUS * 2.0 * 0.95
	var push := Vector2.ZERO
	for o in get_tree().get_nodes_in_group("enemies"):
		if o == self or o._dead:
			continue
		var d: Vector2 = position - o.position
		var dist := d.length()
		if dist >= min_d:
			continue
		if dist < 0.01:
			d = Vector2.from_angle(randf() * TAU)
			dist = 0.0
		push += d.normalized() * (min_d - dist) * 0.5
	if push != Vector2.ZERO:
		position = get_parent().resolve_circle(position + push.limit_length(RADIUS * 0.5), RADIUS)


## Postęp do punktu ścieżki: jeśli przez 2 s nie zbliżył się o 12 px (ślizga się po przeszkodzie), pomiń punkt.
func _wp_stalled(delta: float, dist: float) -> bool:
	if _wp_idx != _path_i or dist < _wp_best - 12.0:
		_wp_idx = _path_i
		_wp_best = dist
		_wp_t = 0.0
		return false
	_wp_t += delta
	if _wp_t > 2.0:
		_wp_t = 0.0
		_wp_best = INF
		return true
	return false


## Gdy przeciwnik chce iść, a prawie się nie przesuwa: ominąć punkt, odskoczyć w bok, w końcu zmienić cel.
func _check_stuck(delta: float, vel: Vector2, moved: float) -> void:
	if _dodge_time > 0.0 or moved >= vel.length() * delta * 0.3:
		_stuck_time = 0.0
		_free_time += delta
		if _free_time > 1.5:
			_stuck_count = 0
		return
	_free_time = 0.0
	_stuck_time += delta
	if _stuck_time < 0.5:
		return
	_stuck_time = 0.0
	_stuck_count += 1
	if _stuck_count >= 3:
		_stuck_count = 0
		if state == State.SEARCH:
			_pick_patrol()
		else:
			_goto(_last_known)
		return
	if _path_i < _path.size() - 1:
		_path_i += 1
	_dodge_vel = vel.normalized().orthogonal() * (1.0 if randf() < 0.5 else -1.0) * 120.0
	_dodge_time = 0.3


func _update_state(delta: float) -> void:
	if _sees:
		_see_timer += delta
		_lost_timer = 0.0
		_last_known = player.position
		if player.velocity.length() > 30.0:
			_last_dir = player.velocity.normalized()
		if _see_timer >= NOTICE_TIME and state != State.ATTACK:
			state = State.ATTACK
			_repath_timer = 0.0
			if kind == 0:
				_shoot_cd = maxf(_shoot_cd, 0.6)
			if kind in [1, 2, 3]:
				facing = (player.position - position).angle()
				_shoot_cd = randf_range(0.5, 1.0)
				_fire()
			_fear = maxf(_fear, FEAR_TIME * (0.5 + CAUTION[kind]))
			_start_tactic()
			get_parent().director.alert_group(self)
	else:
		_see_timer = 0.0
		if state == State.ATTACK:
			_lost_timer += delta
			if _lost_timer > 4.5 * get_parent().director.boost():
				state = State.ALERT
				_extra_leg = true
				_flank_time = 0.0
				_goto(_last_known)


func _can_see_player() -> bool:
	if player.dead or _t < SPAWN_SHIELD or kind == 7:
		return false
	var to := player.position - position
	var d := to.length()
	var lim: float = _sight() * player.visibility
	for s in get_tree().get_nodes_in_group("smoke"):
		if s.blocks(position, player.position):
			lim *= s.sight_factor
			break
	if d > lim:
		return false
	if d > 30.0 and absf(angle_difference(facing, to.angle())) > _fov * 0.5:
		return false
	return get_parent().has_line_of_sight(position, player.position)


## Taktyka ataku: podejdĹş do kryjĂłwki (bez linii widzenia do gracza), przeczekaj,
## wychyl siÄ™ na krĂłtko, strzel i wrĂłÄ‡ do osĹ‚ony.
func _start_tactic() -> void:
	_tac = Tac.OPEN
	if randf() < minf(KINDS[kind]["cover"] + _care(), 1.0):
		_go_cover()


func _go_cover() -> bool:
	var lvl := get_parent()
	var best := Vector2.ZERO
	var best_len := 100000
	for _i in 40:
		var t := position + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 350.0)
		if lvl.is_blocked(floori(t.x / lvl.TILE), floori(t.y / lvl.TILE)):
			continue
		if t.distance_to(player.position) < 150.0 or lvl.has_line_of_sight(t, player.position):
			continue
		var p: PackedVector2Array = lvl.find_path(position, t)
		if not p.is_empty() and p.size() < best_len:
			best = t
			best_len = p.size()
	if best_len == 100000:
		_tac = Tac.OPEN
		return false
	_goto(best)
	_tac = Tac.TO_COVER
	return true


func _find_peek() -> bool:
	var lvl := get_parent()
	var best := Vector2.ZERO
	var best_len := 19
	for _i in 30:
		var t := position + Vector2.from_angle(randf() * TAU) * randf_range(25.0, 160.0)
		if lvl.is_blocked(floori(t.x / lvl.TILE), floori(t.y / lvl.TILE)):
			continue
		if t.distance_to(player.position) > _sight() * 0.8 \
				or not lvl.has_line_of_sight(t, player.position):
			continue
		var p: PackedVector2Array = lvl.find_path(position, t)
		if not p.is_empty() and p.size() < best_len:
			best = t
			best_len = p.size()
	if best_len == 19:
		return false
	_goto(best)
	return true


## Zwraca Vector2(prÄ™dkoĹ›Ä‡, kÄ…t celowania lub NAN).
func _tactic_step(delta: float) -> Vector2:
	match _tac:
		Tac.TO_COVER:
			if _path_i >= _path.size():
				_tac = Tac.HIDE
				_tac_timer = randf_range(1.0, 2.5) * (1.0 + _care() * 2.0)
			return Vector2(150.0, NAN)
		Tac.HIDE:
			_tac_timer -= delta
			if _sees:
				_try_shoot(delta)
			if _tac_timer <= 0.0:
				if _find_peek():
					_tac = Tac.PEEK
					_tac_timer = 1.6 * (1.0 - _care() * 0.4)
					_peek_shot = false
				else:
					_tac = Tac.OPEN
			return Vector2(0.0, (_last_known - position).angle())
		Tac.PEEK:
			_tac_timer -= delta
			_try_shoot(delta)
			if _peek_shot or _tac_timer <= 0.0:
				_peek_shot = false
				if not _go_cover():
					_tac = Tac.OPEN
			return Vector2(150.0, (player.position - position).angle())
	return Vector2(0.0, NAN)


func _hear_player(delta: float) -> void:
	_hear_timer -= delta
	if _hear_timer > 0.0 or player.dead:
		return
	_hear_timer = 0.2
	var r: float = player.noise_radius
	if r <= 0.0:
		return
	var d := position.distance_to(player.position)
	if d < r and randf() < 0.4 * (1.0 - d / r):
		_hear(player.position)


func _try_shoot(delta: float) -> void:
	if _t < SPAWN_SHIELD or kind == 7:
		return
	_shoot_cd -= delta
	if _shoot_cd > 0.0 or not get_parent().director.may_shoot(self):
		return
	if _see_timer < (PEEK_NOTICE if _tac == Tac.PEEK else NOTICE_TIME):
		return
	var aim := (player.position - position).angle()
	if absf(angle_difference(facing, aim)) > 0.25:
		return
	if kind == 4 and position.distance_to(player.position) > 320.0:
		return
	if kind == 5:
		if _charge <= 0.0:
			_charge = 1.2
			Sfx.play_at("laser", position)
		return
	_peek_shot = true
	if gun() == 3:
		_burst_left = 6
		_burst_t = 0.0
		_shoot_cd = randf_range(1.4, 2.2)
		Sfx.play_at("uzi", position)
		return
	_shoot_cd = randf_range(0.5, 1.0)
	_fire()


## 0 pistolet, 1 strzelba, 2 snajperka, 3 uzi (losowane raz, po odblokowaniu uzi).
func gun() -> int:
	if not _uzi_rolled:
		_uzi_rolled = true
		has_uzi = kind == 2 and get_parent().is_unlocked("uzi") and randf() < 0.5
	return 3 if has_uzi else (1 if kind == 4 else (2 if kind == 5 else 0))


func _fire() -> void:
	var k: Dictionary = KINDS[kind]
	if randf() < k["forget"]:
		return
	if not has_uzi:
		Sfx.play_at("enemy_shot", position)
	if k.has("pellets"):
		for _i in k["pellets"]:
			var pb := Node2D.new()
			pb.set_script(BulletScript)
			pb.direction = Vector2.from_angle(facing + deg_to_rad(randf_range(-k["spread"], k["spread"])))
			pb.position = position + pb.direction * MUZZLE
			pb.from_player = false
			pb.color = Color(1.0, 0.35, 0.1)
			pb.pellet_size = 3.5
			pb.speed = 1800.0
			pb.life = 0.2
			get_parent().add_child(pb)
		get_parent().muzzle_flash(position + Vector2.from_angle(facing) * MUZZLE, Vector2.from_angle(facing), 1.4)
		return
	var b := Node2D.new()
	b.set_script(BulletScript)
	var far := clampf((position.distance_to(player.position) - 500.0) / 500.0, 0.0, 1.0)
	var spread: float = k["spread"] * (1.0 + far) / get_parent().director.boost()
	if has_uzi:
		spread = maxf(spread, 6.0)
	b.direction = Vector2.from_angle(facing + deg_to_rad(randf_range(-spread, spread)))
	b.position = position + b.direction * MUZZLE
	b.from_player = false
	b.color = Color(1.0, 0.6, 0.1)
	b.speed = SLOW_BULLET_SPEED if randf() < k["slow"] else BULLET_SPEED
	get_parent().add_child(b)
	get_parent().muzzle_flash(b.position, b.direction, 1.0)


func say(text: String, time: float) -> void:
	_say_text = text
	_say_time = time


## Bardzo duĹĽa czujnoĹ›Ä‡: idĹş w najlepsze miejsce widokowe i rozglÄ…daj siÄ™ z podwĂłjnym polem widzenia.
func start_vigil(spot: Vector2) -> void:
	_vigil_time = VIGIL_TIME
	_goto(spot)


## OstroĹĽne poszukiwanie: lider prowadzi, reszta trzyma szyk, zwiadowca przeszukuje wskazany obszar.
func _map_speed() -> float:
	return 1.44 if get_parent().map_index == 5 else 1.0


func _search_step(delta: float) -> float:
	if _vigil_time > 0.0:
		_vigil_time -= delta
		return 90.0 if _path_i < _path.size() else 0.0
	if _pause > 0.0:
		_pause -= delta
		return 0.0
	match role:
		Role.LEADER:
			if _path_i >= _path.size():
				_pause = 1.0
				var dir = get_parent().director
				var skip: Array = dir._busy_rooms(get_parent(), self)
				skip.append(get_parent().room_of(position))
				var t: Vector2 = dir.search_target(position, skip)
				if t != Vector2.ZERO:
					_goto(t)
				if _path.is_empty() or t == Vector2.ZERO:
					_pick_patrol()
			return 70.0
		Role.SCOUT:
			_scout_time -= delta
			if _scout_time <= 0.0:
				role = Role.FOLLOWER
				return 70.0
			if _path_i >= _path.size():
				_pause = 0.8
				var lvl := get_parent()
				if has_grenade and lvl.director.scout_throw(self):
					_pause = 1.5
					return 0.0
				for _i in 15:
					var t: Vector2 = scout_target + Vector2.from_angle(randf() * TAU) * randf_range(40.0, 220.0)
					var p: PackedVector2Array = lvl.find_path(position, t)
					if p.size() > 1:
						_path = p
						_path_i = 1
						break
			return 90.0
		_:
			var leader: Node2D = get_parent().director.leader_of(self)
			if is_instance_valid(guard_of) and not guard_of._dead and kind != 7:
				leader = guard_of
			if leader == null or not is_instance_valid(leader):
				if _path_i >= _path.size():
					_pick_patrol()
				return 90.0
			_repath_timer -= delta
			var spot := leader.position + Vector2.from_angle(float(get_instance_id() % 7) * 0.9) * 80.0
			if _repath_timer <= 0.0:
				_repath_timer = 1.0
				if position.distance_to(spot) > 60.0:
					_goto(spot)
			return 100.0 if position.distance_to(leader.position) > 200.0 else 70.0


func _goto(target: Vector2) -> void:
	_path = get_parent().find_path(position, target)
	_path_i = 1 if _path.size() > 1 else 0


## Idzie w stronÄ™ haĹ‚asu/strzaĹ‚u, ale zatrzymuje siÄ™ w bezpiecznej odlegĹ‚oĹ›ci od ĹşrĂłdĹ‚a.
func _goto_safe(target: Vector2) -> void:
	_goto(target)
	_alert_hold = -1.0
	var safe := randf_range(SAFE_DIST_MIN, SAFE_DIST_MAX) * (1.0 + _care())
	for i in range(_path_i, _path.size()):
		if _path[i].distance_to(target) <= safe:
			_path.resize(maxi(i, _path_i))
			break


func _pick_patrol() -> void:
	var lvl := get_parent()
	for _i in 30:
		var t := position + Vector2.from_angle(randf() * TAU) * randf_range(250.0, 900.0)
		var p: PackedVector2Array = lvl.find_path(position, t)
		if p.size() > 2:
			_path = p
			_path_i = 1
			return
	_path = PackedVector2Array()
	_path_i = 0


## Ciężkozbrojny: szuka miejsca z najdłuższym widokiem, rozkłada karabin (15 s), strzela
## seriami granatów co 0,25 s. Na stanowisku widzi 1000 px w stożku 65°, bardzo czuły na ruch.
func _heavy_pick_spot() -> void:
	var lvl := get_parent()
	var best: Array = []
	for _i in 70:
		var p: Vector2 = lvl._random_floor_pos()
		var mx := 0.0
		var sum := 0.0
		var ang := 0.0
		for k in 16:
			var a := TAU * float(k) / 16.0
			var d: float = lvl.ray_dist(p, Vector2.from_angle(a), HEAVY_RANGE)
			sum += d
			if d > mx:
				mx = d
				ang = a
		best.append({"p": p, "s": mx + 0.5 * sum / 16.0, "a": ang})
	best.sort_custom(func(x, y): return x["s"] > y["s"])
	for i in mini(8, best.size()):
		var path: PackedVector2Array = lvl.find_path(position, best[i]["p"])
		if path.size() > 1:
			_hv_spot = best[i]["p"]
			_hv_base = best[i]["a"]
			_path = path
			_path_i = 1
			return
	_hv_spot = position
	_hv_base = facing
	_path = PackedVector2Array()


func _heavy_sees() -> bool:
	var p: Node2D = player
	if p.dead:
		return false
	var d := position.distance_to(p.position)
	var moving: bool = p.noise_radius > 0.0
	var rng: float = HEAVY_RANGE if moving else HEAVY_RANGE * float(p.visibility)
	if d > rng:
		return false
	if absf(angle_difference(facing, (p.position - position).angle())) > HEAVY_HALF_FOV:
		return false
	var lvl := get_parent()
	if not lvl.has_line_of_sight(position, p.position):
		return false
	for s in get_tree().get_nodes_in_group("smoke"):
		if s.blocks(position, p.position):
			rng *= s.sight_factor
			break
	if d > rng:
		return false
	return true


func _heavy_step(delta: float) -> void:
	if not _hv_init:
		_hv_init = true
		facing = randf() * TAU
		_heavy_pick_spot()
	_sees = false
	if _hv_phase == 0:
		_hv_target = false
		if _heavy_sees():
			_hv_phase = 1
			_hv_timer = HEAVY_DEPLOY
			_hv_base = facing
			say("Contact! Deploying!", 2.0)
		elif _path_i >= _path.size():
			_hv_phase = 1
			_hv_timer = HEAVY_DEPLOY
		else:
			var tgt := _path[_path_i]
			var to := tgt - position
			if to.length() < 8.0:
				_path_i += 1
			else:
				facing = lerp_angle(facing, to.angle(), minf(delta * 6.0, 1.0))
				position += to.normalized() * HEAVY_SPEED * delta
				position = get_parent().resolve_circle(position, RADIUS)
	elif _hv_phase == 1:
		_hv_timer -= delta
		facing = lerp_angle(facing, _hv_base, minf(delta * 2.0, 1.0))
		if _hv_timer <= 0.0:
			_hv_phase = 2
			say("Gun ready.", 2.0)
	else:
		_hv_deployed(delta)
	queue_redraw()


func _hv_deployed(delta: float) -> void:
	_hv_cd = maxf(_hv_cd - delta, 0.0)
	var seen := _heavy_sees()
	if seen:
		_hv_target = true
		_hv_lost = 0.0
		_sees = true
		var want := (player.position - position).angle()
		facing = rotate_toward(facing, want, 3.0 * delta)
	elif _hv_target:
		_hv_lost += delta
		if _hv_lost > 2.0:
			_hv_target = false
			_hv_burst = 0
	if not _hv_target:
		_hv_sweep += delta * 0.6
		facing = lerp_angle(facing, _hv_base + sin(_hv_sweep) * 0.9, minf(delta * 3.0, 1.0))
		return
	if _hv_cd > 0.0:
		return
	if _hv_burst >= 6:
		_hv_burst = 0
		_hv_cd = 1.5
		return
	if seen and absf(angle_difference(facing, (player.position - position).angle())) < 0.12:
		_hv_burst += 1
		_hv_cd = 0.25
		var sh := Node2D.new()
		sh.set_script(ShellScript)
		sh.position = position + Vector2.from_angle(facing) * (RADIUS + 10.0)
		sh.direction = Vector2.from_angle(facing)
		get_parent().add_child(sh)
		Sfx.play_at("enemy_shot", position)


func _draw_heavy_fov() -> void:
	var pts := PackedVector2Array([Vector2.ZERO])
	var lvl := get_parent()
	for i in 17:
		var a := facing - HEAVY_HALF_FOV + 2.0 * HEAVY_HALF_FOV * float(i) / 16.0
		var dv := Vector2.from_angle(a)
		pts.append(dv * lvl.ray_dist(position, dv, HEAVY_RANGE))
	var col := Color(1.0, 0.3, 0.1, 0.14) if _hv_phase == 2 else Color(1.0, 0.8, 0.2, 0.06)
	draw_colored_polygon(pts, col)
	if _hv_phase >= 1:
		var k := 1.0 if _hv_phase == 2 else 1.0 - _hv_timer / HEAVY_DEPLOY
		var sz := 22.0 * maxf(k, 0.2)
		draw_set_transform(Vector2.from_angle(facing) * (RADIUS + 9.0), facing + deg_to_rad(50.0), Vector2.ONE)
		draw_texture_rect(HEAVY_GUN, Rect2(-sz * 0.5, -sz * 0.5, sz, sz), false, Color(1, 1, 1, 0.4 + 0.6 * k))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _hv_phase == 1:
		var f := ThemeDB.fallback_font
		draw_string(f, Vector2(-8.0, -RADIUS - 14.0), str(ceili(_hv_timer)), HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.9, 0.5, 0.1))


func _draw_drone() -> void:
	if drone_down > 0.0:
		var f := ThemeDB.fallback_font
		var s := str(ceili(drone_down))
		var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(f, Vector2(-w * 0.5, -RADIUS - 14.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color(0.8, 0.1, 0.1))
		return
	var c := drone_pos - position
	var a := drone_dir
	var pts := PackedVector2Array([c])
	for i in 13:
		var ang := a - DRONE_FOV * 0.5 + DRONE_FOV * float(i) / 12.0
		var dv := Vector2.from_angle(ang)
		var len: float = get_parent().ray_dist(drone_pos, dv, DRONE_RANGE * 0.6)
		pts.append(c + dv * len)
	var dcol := Color(1.0, 0.15, 0.15) if _kamikaze else Color(0.2, 0.6, 1.0)
	draw_colored_polygon(pts, Color(dcol, 0.12))
	draw_line(position - position, c, Color(dcol, 0.25), 1.0)
	var ds := 26.4 if get_parent().map_index == 5 else 17.6
	if _kamikaze:
		draw_circle(c, ds * 0.6, Color(1.0, 0.1, 0.1, 0.55))
	draw_texture_rect(DRONE_ICON, Rect2(c - Vector2(ds, ds) * 0.5, Vector2(ds, ds)), false, Color(1.0, 0.1, 0.1) if _kamikaze else Color.WHITE)
	if _kamikaze:
		draw_arc(c, ds * 0.6, 0.0, TAU, 24, Color(1.0, 0.1, 0.1), 2.0)


func _draw() -> void:
	if kind == 7:
		_draw_drone()
	elif kind == 8:
		_draw_heavy_fov()
	else:
		_draw_fov()
	if KINDS[kind].has("thermal"):
		_draw_prints()
	get_parent().draw_char_shadow(self, RADIUS)
	var col: Color = Color(0.9, 0.05, 0.05) if role == Role.LEADER else KINDS[kind]["color"]
	if _arrow_time > 0.0:
		var arrow_col := Color(0.0, 0.4, 0.1, 0.5)
		for tg in _arrow_targets:
			var to: Vector2 = tg - position
			var dir := to.normalized()
			var ak: float = get_parent().ui_scale
			draw_line(dir * RADIUS, to, arrow_col, 3.0 * ak)
			draw_line(to, to - dir.rotated(0.5) * 24.0 * ak, arrow_col, 3.0 * ak)
			draw_line(to, to - dir.rotated(-0.5) * 24.0 * ak, arrow_col, 3.0 * ak)
	if _t < SPAWN_SHIELD:
		col = Color(0.3, 0.8, 1.0) if int(_t * 8.0) % 2 == 0 else Color(1, 1, 1)
	if _flash > 0.0:
		col = Color(1, 1, 1)
	draw_circle(Vector2.ZERO, RADIUS, col)
	var letter: String = KINDS[kind]["name"].substr(0, 1)
	var lf := ThemeDB.fallback_font
	var lsz := 24
	match get_parent().map_index:
		1: lsz = 12
		3: lsz = 13
		4: lsz = 10
	var lw := lf.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz).x
	draw_string(lf, Vector2(-lw * 0.5, lf.get_ascent(lsz) * 0.5 - 1.0), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, lsz, Color.BLACK)
	if _hp > 1:
		draw_arc(Vector2.ZERO, RADIUS + 3.0, 0.0, TAU, 24, Color(0.75, 0.8, 0.9), 4.0)
	if _hp_show > 0.0:
		draw_string(ThemeDB.fallback_font, Vector2(-26, -RADIUS - 10.0), "%d%% HP" % roundi(100.0 * _hp / _max_hp), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0, 0, 0))
	if get_local_mouse_position().length() < RADIUS * 1.6:
		var nm: String = KINDS[kind]["name"] + (" (Leader)" if role == Role.LEADER else "")
		var isz: float = 35.7 if get_parent().map_index == 2 else 20.4
		if kind == 8:
			if _hv_phase == 0:
				draw_texture_rect(HEAVY_GUN, Rect2(-isz / 2.0, RADIUS + 6.0, isz, isz), false)
		else:
			draw_texture_rect(GUN_ICONS[gun()], Rect2(-isz / 2.0, RADIUS + 6.0, isz, isz), false)
		draw_string(ThemeDB.fallback_font, Vector2(-80, -RADIUS - 34.0), nm, HORIZONTAL_ALIGNMENT_CENTER, 160, 11 if get_parent().map_index == 1 else (15 if get_parent().map_index == 3 else (13 if get_parent().map_index == 4 else (22 if get_parent().map_index == 5 else 19))), Color(0, 0, 0))
	if _charge > 0.0:
		var ld := Vector2.from_angle(facing)
		var ll: float = get_parent().ray_dist(position, ld, 1300.0)
		draw_line(ld * MUZZLE, ld * ll, Color(1.0, 0.05, 0.05, 0.35 + 0.5 * (1.0 - _charge / 1.2)), 2.0)
	elif kind == 5 and state == State.SEARCH:
		var sd := Vector2.from_angle(facing)
		draw_line(sd * MUZZLE, sd * get_parent().ray_dist(position, sd, _sight()), Color(1.0, 0.05, 0.05, 0.3), 1.5)
	if _say_time > 0.0:
		_draw_bubble(_say_text)
	draw_line(Vector2.from_angle(facing) * RADIUS * 0.6, Vector2.from_angle(facing) * MUZZLE,
		Color(0.15, 0.15, 0.15), 6.0)
	if _icon_time > 0.0:
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-5, -16), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(0.9, 0.05, 0.05))


## Komiksowa chmurka z tekstem nad gĹ‚owÄ….
func _draw_bubble(text: String) -> void:
	var font := ThemeDB.fallback_font
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20)
	var rect := Rect2(Vector2(-size.x * 0.5 - 12.0, -46.0 - size.y), size + Vector2(24.0, 14.0))
	draw_set_transform(Vector2(0, -RADIUS), 0.0, Vector2.ONE * get_parent().ui_scale * (0.5 if get_parent().map_index == 5 else 1.0))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.95)
	box.border_color = Color(0.1, 0.1, 0.1)
	box.set_border_width_all(2)
	box.set_corner_radius_all(14)
	draw_style_box(box, rect)
	var tail_y := rect.end.y
	draw_colored_polygon(PackedVector2Array([
		Vector2(-10, tail_y - 2.0), Vector2(10, tail_y - 2.0), Vector2(0, tail_y + 14.0)]), Color(1, 1, 1, 0.95))
	draw_line(Vector2(-10, tail_y - 1.0), Vector2(0, tail_y + 14.0), Color(0.1, 0.1, 0.1), 2.0)
	draw_line(Vector2(10, tail_y - 1.0), Vector2(0, tail_y + 14.0), Color(0.1, 0.1, 0.1), 2.0)
	draw_string(font, rect.position + Vector2(12.0, size.y + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20,
		Color(0.05, 0.05, 0.05))
	draw_set_transform(Vector2.ZERO)


func _draw_fov() -> void:
	var now := Time.get_ticks_msec()
	if now - _fov_stamp >= 59 or _fov_pts.is_empty():
		_fov_stamp = now + randi() % 20
		var lvl := get_parent()
		var np := PackedVector2Array([Vector2.ZERO])
		var n := 24
		for i in n + 1:
			var a := facing - _fov * 0.5 + _fov * float(i) / n
			var dir := Vector2.from_angle(a)
			np.append(dir * lvl.ray_dist(position, dir, _sight(), lvl.BED_SIGHT))
		_fov_pts = np
		_fov_ok = not Geometry2D.triangulate_polygon(np).is_empty()
	var pts := _fov_pts
	var base := Color(1, 0.1, 0.1) if state == State.ATTACK else Color(0.1, 0.85, 0.1)
	if KINDS[kind].has("thermal") and state != State.ATTACK:
		base = Color(1.0, 0.5, 0.0)
	if _fov_ok:
		draw_colored_polygon(pts, Color(base, 0.12))
	var edge := Color(base, 0.6)
	draw_line(Vector2.ZERO, pts[1], edge, 1.5)
	draw_line(Vector2.ZERO, pts[pts.size() - 1], edge, 1.5)
