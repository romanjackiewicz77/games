extends CharacterBody2D
## Gracz: WSAD (ruch względem świata, z bezwładnością), Shift = bieg, Ctrl = kucanie,
## natychmiastowe celowanie myszą, kursor-celownik i zielona linia od lufy do kursora.
## Skala: 1 px = 1 cm.

const Sfx := preload("res://scripts/sfx.gd")
var RADIUS := 18.0
const WALK_SPEED := 190.0
const RUN_SPEED := 260.0
const CROUCH_SPEED := 70.0
const ACCEL := 1000.0  # przyspieszenie px/s^2 (delikatna bezwładność)
const DECEL := 1300.0  # hamowanie px/s^2
var MUZZLE_DIST := 34.0
const CAMERA_ZOOM := 0.5775  # oddalone o 25% względem 0.77

## Promień słyszalności ruchu (px) do ustalenia; kucanie = bezgłośnie.
const NOISE_WALK := 40.0
const NOISE_RUN := 400.0
const NOISE_CROUCH := 0.0

const BODY_COLOR := Color(0.2, 0.45, 0.9)
const BODY_COLOR_CROUCH := Color(0.09, 0.2, 0.42)

var crouching := false
var running := false
const AIM_TURN_SPEED := 14.0  # rad/s, prędkość celowania (było natychmiast)
var aim_angle := 0.0
## Mnożnik widoczności dla przeciwników (kucanie = 50% mniej).
var visibility := 1.0
var in_shadow := false
const SHADOW_VISIBILITY := 0.1  # w cieniu wrogowie widzą gracza z 10% normalnego zasięgu
var noise_radius := 0.0


var _crosshair: Node2D


func _ready() -> void:
	RADIUS *= get_parent().char_scale
	MUZZLE_DIST *= get_parent().char_scale
	var cam := Camera2D.new()
	cam.name = "Camera"
	cam.zoom = Vector2.ONE * get_parent().cam_zoom
	add_child(cam)
	_crosshair = Node2D.new()
	_crosshair.z_index = 100
	_crosshair.draw.connect(_draw_crosshair)
	add_child(_crosshair)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


const DOUBLE_TAP := 0.3
const BulletScript := preload("res://scripts/bullet.gd")
const HIT_DAMAGE := 0.99  # trafiony gracz traci 99% maks. HP

signal shot_fired(position: Vector2, direction: Vector2, silenced: bool)
signal died

var max_hp := 100.0
var hp := 100.0
var ammo := 4  # pistolet: naboje w magazynku na starcie (max 8)
var ammo_reserve := 0
var shells := 0  # strzelba: naboje w komorze (max 4)
var shells_reserve := 0
var reload_left := 0.0
var _reload_total := 1.0
var has_shotgun := false
var has_uzi := false
var uzi := 0
var uzi_reserve := 0
const UZI_MAG := 30
const UZI_DELAY := 0.07
const UZI_RELOAD := 3.0
var silencer := false
var silencer_shots := 0
var boots_t := 0.0  # buty izolacyjne: wróg termiczny nie widzi gracza
var mines := 0
var shield_hits := 0  # tarcza: tyle wrogich strzałów nie zabiera zdrowia
var shield_taken := false  # pierwszy drop daje 3 strzały, każdy kolejny +2
const MINE_RANGE := 220.0
const MINE_PICK := 45.0
const MineScript := preload("res://scripts/mine.gd")
const BOOTS_TIME := 30.0
const SILENCER_SHOTS := 16  # 2 magazynki
var grenades := 2
var smoke_grenades := 0
var weapon := 0  # 0 = pistolet, 1 = strzelba
var _cooldown := 0.0
const GrenadeScript := preload("res://scripts/grenade.gd")
const SHELLS_MAX := 4  # pojemność strzelby; zapas nie ma limitu
const AMMO_PICKUP := 2  # naboje do zapasu pistoletu z jednego dropu
const MAG_SIZE := 8
const PISTOL_RELOAD := 1.2   # = długość dźwięku reload.mp3
const SHOTGUN_RELOAD := 1.5  # = długość dźwięku shotgun_reload.mp3
const PELLETS := 20
const PELLET_SPREAD := 9.0
const PELLET_LIFE := 0.75
const SHOTGUN_DELAY := 0.6
var dead := false
const LOW_HP := 0.3  # poniżej tego ułamka zdrowia słychać bicie serca
var _heart_t := 0.0
const BloodTrailScript := preload("res://scripts/blood_trail.gd")
var _last_drop := Vector2.INF
var _trail_n := 0
const BLEED_TIME := 45.0  # bez apteczki gracz wykrwawia się po 1,5 minuty
var bleed_t := 0.0
var _drop_t := 0.0


const HEAL_TIME := 4.0  # apteczka: po 4 s zdrowie wraca do 100%
var heal_left := 0.0


func _heal(delta: float) -> void:
	if heal_left <= 0.0:
		return
	heal_left = maxf(heal_left - delta, 0.0)
	if heal_left <= 0.0:
		hp = max_hp


## Ranny gracz traci krew: krople spływają losowo, a po BLEED_TIME bez apteczki umiera.
func _bleed(delta: float) -> void:
	_heal(delta)
	if heal_left > 0.0:
		bleed_t = 0.0
		return
	if hp >= max_hp:
		bleed_t = 0.0
		return
	bleed_t += delta
	if bleed_t >= BLEED_TIME:
		hp = 0.0
		_die()
		return
	var severity := (1.0 - hp / max_hp) * (0.5 + 0.5 * bleed_t / BLEED_TIME)
	_drop_t -= delta
	if _drop_t > 0.0:
		return
	_drop_t = lerpf(0.5, 0.12, clampf(severity, 0.0, 1.0))
	_trail_n += 1
	var drop := Node2D.new()
	drop.set_script(BloodTrailScript)
	drop.idx = _trail_n
	drop.position = position + Vector2.from_angle(randf() * TAU) * randf_range(3.0, 10.0 + 20.0 * severity)
	drop.scale = Vector2.ONE * (1.0 + severity)
	get_parent().add_child(drop)
	get_parent().move_child(drop, 0)


func _die() -> void:
	dead = true
	velocity = Vector2.ZERO
	var blood := Node2D.new()
	blood.set_script(preload("res://scripts/blood.gd"))
	blood.permanent = true
	blood.position = position
	get_parent().add_child(blood)
	died.emit()
var hit_dir := Vector2.ZERO
var hit_time := 0.0
var _knife_cd := 0.0
var _step_t := 0.0
const KNIFE_RANGE := 48.0
var xp := 0  # suma punktów doświadczenia z całej gry


func weapon_name() -> String:
	return "Uzi" if weapon == 2 else "Shotgun" if weapon == 1 else ("Pistol (silenced)" if silencer else "Pistol")


func weapon_ammo() -> int:
	return uzi if weapon == 2 else (shells if weapon == 1 else ammo)


func weapon_reserve() -> int:
	return uzi_reserve if weapon == 2 else (shells_reserve if weapon == 1 else ammo_reserve)


func select_weapon(w: int) -> void:
	if (w == 1 and not has_shotgun) or (w == 2 and not has_uzi):
		return
	if w != 1 and get_parent().shotgun_only:
		return
	if w != weapon:
		reload_left = 0.0
	weapon = w


func pickup(type: String) -> void:
	Sfx.play("pick%d" % randi_range(1, 3))
	match type:
		"ammo": ammo_reserve += AMMO_PICKUP
		"grenade": grenades += 1
		"smoke": smoke_grenades += 1
		"shells": shells_reserve += 2
		"medkit": heal_left = HEAL_TIME
		"silencer":
			silencer = true
			silencer_shots += SILENCER_SHOTS
		"uzi_mag": uzi_reserve += UZI_MAG
		"boots": boots_t += BOOTS_TIME
		"mine": mines += 2
		"shield":
			shield_hits += 2 if shield_taken else 3
			shield_taken = true
		"shotgun":
			has_shotgun = true
			shells = SHELLS_MAX
			weapon = 1


## Cicha eliminacja nożem: tylko przeciwnik, który nie widzi gracza.
func melee() -> void:
	if dead or get_tree().paused or _knife_cd > 0.0:
		return
	_knife_cd = 0.6
	Sfx.play("knife")
	var best: Node2D = null
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_queued_for_deletion() or e._sees or e._t < e.SPAWN_SHIELD:
			continue
		if e.position.distance_to(position) < KNIFE_RANGE and (best == null or e.position.distance_to(position) < best.position.distance_to(position)):
			best = e
	if best != null:
		best.stealth_kill = true
		best.hit((best.position - position).normalized())


func place_mine() -> void:
	if dead or get_tree().paused or mines <= 0:
		return
	var lvl := get_parent()
	var dist := clampf((get_global_mouse_position() - global_position).length(), 30.0, MINE_RANGE)
	var dir := Vector2.from_angle(aim_angle)
	dist = minf(dist, lvl.ray_dist(position, dir, dist) - 10.0)
	mines -= 1
	Sfx.play("click")
	var m := Node2D.new()
	m.set_script(MineScript)
	m.position = position + dir * maxf(dist, 0.0)
	lvl.add_child(m)
	lvl.move_child(m, 0)


## F: podnieś minę leżącą obok gracza, a jeśli żadnej nie ma - cicha eliminacja nożem.
func use_action() -> void:
	if dead or get_tree().paused:
		return
	var best: Node2D = null
	for m in get_tree().get_nodes_in_group("mines"):
		if m.is_queued_for_deletion():
			continue
		if m.position.distance_to(position) < MINE_PICK and (best == null or m.position.distance_to(position) < best.position.distance_to(position)):
			best = m
	if best != null:
		best.queue_free()
		mines += 1
		Sfx.play("pick%d" % randi_range(1, 3))
		return
	melee()


func throw_grenade(smoke := false) -> void:
	if dead or get_tree().paused:
		return
	if smoke:
		if smoke_grenades <= 0:
			return
		smoke_grenades -= 1
	else:
		if grenades <= 0:
			return
		grenades -= 1
	Sfx.play("click")
	var g := Node2D.new()
	g.set_script(GrenadeScript)
	g.smoke_only = smoke
	g.position = global_position
	var dist := (get_global_mouse_position() - global_position).length()
	g.vel = Vector2.from_angle(aim_angle) * sqrt(2.0 * g.FRICTION * clampf(dist, 20.0, 560.0))
	get_parent().add_child(g)


func shoot() -> void:
	if dead or get_tree().paused or _cooldown > 0.0:
		return
	if weapon_ammo() <= 0:
		return
	var level := get_parent()
	var muzzle := muzzle_position()
	# lufa wsunięta w ścianę/mebel: pocisk zaczyna od środka gracza
	var tile := Vector2i((muzzle / level.TILE).floor())
	if level.is_blocked(tile.x, tile.y):
		muzzle = global_position
	if weapon == 2:
		uzi -= 1
		_cooldown = UZI_DELAY
		_recoil = (_recoil - Vector2.from_angle(aim_angle) * UZI_KICK).limit_length(RECOIL_MAX)
		level.shake(2.0)
		var ub := Node2D.new()
		ub.set_script(BulletScript)
		ub.position = muzzle
		ub.direction = Vector2.from_angle(aim_angle + deg_to_rad(randf_range(-2.5, 2.5)))
		level.add_child(ub)
		_uzi_sound()
		level.muzzle_flash(muzzle, ub.direction, 0.8)
		shot_fired.emit(muzzle, ub.direction, false)
		return
	if weapon == 1:
		shells -= 1
		_cooldown = SHOTGUN_DELAY / get_parent().fire_rate
		_recoil = (_recoil - Vector2.from_angle(aim_angle) * SHOTGUN_KICK).limit_length(SHOTGUN_KICK)
		for i in PELLETS:
			var p := Node2D.new()
			p.set_script(BulletScript)
			p.position = muzzle
			p.direction = Vector2.from_angle(aim_angle + deg_to_rad(randf_range(-PELLET_SPREAD, PELLET_SPREAD)))
			p.life = PELLET_LIFE
			p.speed = p.SPEED * 1.125
			p.pellet_size = randf_range(2.5, 5.0)
			level.add_child(p)
		Sfx.play("shotgun")
		level.muzzle_flash(muzzle, Vector2.from_angle(aim_angle), 1.6)
		level.shake(7.0)
		shot_fired.emit(muzzle, Vector2.from_angle(aim_angle), false)
		return
	ammo -= 1
	_recoil = (_recoil - Vector2.from_angle(aim_angle) * PISTOL_KICK).limit_length(PISTOL_KICK)
	level.shake(3.0 if silencer else 4.5)
	var b := Node2D.new()
	b.set_script(BulletScript)
	b.position = muzzle
	b.direction = Vector2.from_angle(aim_angle)
	b.speed = b.SPEED * 2.25
	level.add_child(b)
	Sfx.play("silenced" if silencer else "shot")
	level.muzzle_flash(muzzle, b.direction, 0.45 if silencer else 1.0)
	shot_fired.emit(muzzle, b.direction, silencer)
	if silencer:
		silencer_shots -= 1
		if silencer_shots <= 0:
			silencer = false
			level.event_text = "Silencer worn out!"
			level.event_time = 2.5


func take_hit(from_dir := Vector2.ZERO, damage := HIT_DAMAGE) -> void:
	if dead:
		return
	if shield_hits > 0 and hp > 0.0:
		shield_hits -= 1
		Sfx.play("broken" if shield_hits == 0 else "click")
		get_parent().shake(6.0)
		return
	hit_dir = from_dir
	hit_time = 0.9
	Sfx.play("hurt")
	get_parent().shake(12.0)
	hp = maxf(hp - max_hp * damage, 0.0)
	if hp <= 0.0:
		_die()
const RING_INTERVAL := 0.4
const RING_LIFETIME := 1.2
var _rings: Array = []
## Ślady termalne butów (widoczne tylko dla przeciwnika z czujnikiem termalnym).
const PRINT_LIFE := 24.0
var prints: Array = []
var _print_pos := Vector2.ZERO
var _print_left := false
var _print_id := 0
var _ring_timer := 0.0
var crouch_lock := false
var run_lock := false
var _last_ctrl := -1.0
var _last_shift := -1.0


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and get_parent().edit_mode:
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		shoot()
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			throw_grenade()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select_weapon(_next_weapon(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1))
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_1:
			select_weapon(0)
		elif event.physical_keycode == KEY_2:
			select_weapon(1)
		elif event.physical_keycode == KEY_3:
			select_weapon(2)
		elif event.physical_keycode == KEY_F:
			use_action()
		elif event.physical_keycode == KEY_E:
			place_mine()
		elif event.physical_keycode == KEY_G:
			throw_grenade(true)
		elif event.physical_keycode == KEY_R:
			manual_reload()
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var other_lock := run_lock if event.physical_keycode == KEY_CTRL else crouch_lock
	if (event.physical_keycode == KEY_CTRL or event.physical_keycode == KEY_SHIFT) and other_lock:
		crouch_lock = false
		run_lock = false
		_last_ctrl = -1.0
		_last_shift = -1.0
		return
	if event.physical_keycode == KEY_CTRL:
		if crouch_lock:
			crouch_lock = false
			_last_ctrl = -1.0
		elif now - _last_ctrl < DOUBLE_TAP:
			crouch_lock = true
		else:
			_last_ctrl = now
	elif event.physical_keycode == KEY_SHIFT:
		if run_lock:
			run_lock = false
			_last_shift = -1.0
		elif now - _last_shift < DOUBLE_TAP:
			run_lock = true
		else:
			_last_shift = now


func _update_reload(delta: float) -> void:
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			if weapon == 2:
				var n := mini(UZI_MAG - uzi, uzi_reserve)
				uzi += n
				uzi_reserve -= n
			elif weapon == 1:
				var n := mini(SHELLS_MAX - shells, shells_reserve)
				shells += n
				shells_reserve -= n
			else:
				var n := mini(MAG_SIZE - ammo, ammo_reserve)
				ammo += n
				ammo_reserve -= n
	elif not dead and weapon_ammo() <= 0 and weapon_reserve() > 0:
		_start_reload()


func _start_reload() -> void:
	_reload_total = UZI_RELOAD if weapon == 2 else (SHOTGUN_RELOAD if weapon == 1 else PISTOL_RELOAD)
	_reload_total /= get_parent().fire_rate
	reload_left = _reload_total
	Sfx.play("shotgun_reload" if weapon == 1 else "reload")


## Ręczne przeładowanie (R): tylko gdy magazynek nie jest pełny i są zapasowe naboje.
func manual_reload() -> void:
	var cap := UZI_MAG if weapon == 2 else (SHELLS_MAX if weapon == 1 else MAG_SIZE)
	if dead or get_tree().paused or reload_left > 0.0 or weapon_ammo() >= cap or weapon_reserve() <= 0:
		return
	_start_reload()


var _recoil := Vector2.ZERO
const UZI_KICK := 43.0
const PISTOL_KICK := 45.0
const RECOIL_MAX := 166.0
const SHOTGUN_KICK := 130.0
var _uzi_player: AudioStreamPlayer
var _uzi_last := -1.0


func _uzi_sound() -> void:
	_uzi_last = Time.get_ticks_msec() / 1000.0
	if _uzi_player == null:
		if not Sfx._sounds.has("uzi"):
			Sfx.play("uzi")
			return
		_uzi_player = AudioStreamPlayer.new()
		var s: AudioStream = Sfx._sounds["uzi"].duplicate()
		if "loop" in s:
			s.loop = true
		_uzi_player.stream = s
		add_child(_uzi_player)
	if not _uzi_player.playing:
		_uzi_player.volume_db = Sfx._db(Sfx.sfx_volume)
		_uzi_player.play()


func _uzi_sound_stop() -> void:
	if _uzi_player != null and _uzi_player.playing:
		_uzi_player.stop()


func _next_weapon(step: int) -> int:
	var w := weapon
	for i in 3:
		w = posmod(w + step, 3)
		if (w == 0) or (w == 1 and has_shotgun) or (w == 2 and has_uzi):
			return w
	return weapon


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if weapon == 2 and not dead and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not get_parent().edit_mode:
		shoot()
	if _uzi_player != null and _uzi_player.playing and (dead or weapon != 2 or Time.get_ticks_msec() / 1000.0 - _uzi_last > 0.12):
		_uzi_sound_stop()
	_update_reload(delta)
	if dead:
		return
	var dir := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	crouching = crouch_lock or Input.is_physical_key_pressed(KEY_CTRL)
	running = (run_lock or Input.is_physical_key_pressed(KEY_SHIFT)) and not crouching
	var speed := CROUCH_SPEED if crouching else (RUN_SPEED if running else WALK_SPEED)
	var target: Vector2 = dir.normalized() * speed * get_parent().speed_mult
	var rate := ACCEL if dir != Vector2.ZERO else DECEL
	velocity = velocity.move_toward(target, rate * delta)

	# Własne kolizje koło-kafelek (gładkie ślizganie, bez zacinania na szwach fizyki).
	var new_pos: Vector2 = (get_parent() as Node2D).call("resolve_circle", position + velocity * delta, RADIUS)
	# Po zderzeniu zostaje tylko składowa ruchu, która faktycznie się wykonała.
	velocity = (new_pos - position) / delta if delta > 0.0 else velocity
	position = new_pos
	if _recoil.length() > 1.0:
		position = (get_parent() as Node2D).call("resolve_circle", position + _recoil * delta, RADIUS)
		_recoil = _recoil.move_toward(Vector2.ZERO, 260.0 * delta)
	else:
		_recoil = Vector2.ZERO

	_bleed(delta)
	boots_t = maxf(boots_t - delta, 0.0)
	in_shadow = (get_parent() as Node2D).call("in_shadow", position)
	if in_shadow:
		for e in get_tree().get_nodes_in_group("enemies"):
			if e.is_queued_for_deletion() or not e.has_torch():
				continue
			var tp: Vector2 = position - e.position
			if tp.length() < 380.0 and absf(angle_difference(e.facing, tp.angle())) < 0.4 \
					and (get_parent() as Node2D).call("has_line_of_sight", e.position, position):
				in_shadow = false
				break
	visibility = (0.5 if crouching else 1.0) * (SHADOW_VISIBILITY if in_shadow else 1.0)
	var moving := velocity.length() > 10.0
	noise_radius = 0.0
	if moving:
		noise_radius = NOISE_CROUCH if crouching else (NOISE_RUN if running else NOISE_WALK)


func _process(delta: float) -> void:
	_knife_cd = maxf(_knife_cd - delta, 0.0)
	hit_time = maxf(hit_time - delta, 0.0)
	_heart_t -= delta
	if not dead and hp <= max_hp * LOW_HP and not get_tree().paused and _heart_t <= 0.0:
		Sfx.play("heartbeat")
		_heart_t = Sfx.length("heartbeat")
	if not dead and velocity.length() > 20.0 and not crouching:
		_step_t -= delta
		if _step_t <= 0.0:
			_step_t = 0.22 if running else 0.4
			Sfx.play("step", -10.0)
	aim_angle = rotate_toward(aim_angle, (get_global_mouse_position() - global_position).angle(), AIM_TURN_SPEED * delta)
	if running and noise_radius > 0.0:
		_ring_timer -= delta
		if _ring_timer <= 0.0:
			_ring_timer = RING_INTERVAL
			_rings.append({"pos": global_position, "age": 0.0})
	else:
		_ring_timer = 0.0
	for r in _rings:
		r["age"] += delta
	_rings = _rings.filter(func(r): return r["age"] < RING_LIFETIME)
	for p in prints:
		p["age"] += delta
	prints = prints.filter(func(p): return p["age"] < PRINT_LIFE)
	if not dead and velocity.length() > 20.0 and global_position.distance_to(_print_pos) >= RADIUS * 2.6:
		_print_pos = global_position
		_print_left = not _print_left
		var side := velocity.normalized().orthogonal() * RADIUS * 0.5 * (1.0 if _print_left else -1.0)
		prints.append({"pos": global_position + side, "ang": velocity.angle(), "age": 0.0, "id": _print_id})
		_print_id += 1
	queue_redraw()


func muzzle_position() -> Vector2:
	return global_position + Vector2.from_angle(aim_angle) * MUZZLE_DIST


func _draw() -> void:
	var aim := Vector2.from_angle(aim_angle)
	var mouse := get_local_mouse_position()
	get_parent().draw_char_shadow(self, RADIUS)
	if shield_hits > 0:
		draw_arc(Vector2.ZERO, RADIUS + 5.0, 0.0, TAU, 32, Color(0.3, 0.7, 1.0, 0.8), 3.0)
	# fala hałasu: rozszerzające się kręgi (linia 50% przezroczysta), zanikają przy granicy: rozszerzające się kręgi (linia 50% przezroczysta), zanikają przy granicy
	for r in _rings:
		var t: float = r["age"] / RING_LIFETIME
		var fade := 1.0 - t
		var c := BODY_COLOR
		draw_circle(to_local(r["pos"]), NOISE_RUN * t, Color(0.5, 0.72, 1.0, 0.25 * fade))
		draw_arc(to_local(r["pos"]), NOISE_RUN * t, 0.0, TAU, 64,
			Color(c.r, c.g, c.b, 0.75 * fade), 2.0)
	if hit_time > 0.0 and hit_dir != Vector2.ZERO:
		var ha := hit_dir.angle()
		draw_arc(Vector2.ZERO, RADIUS + 14.0, ha - 0.6, ha + 0.6, 16, Color(1.0, 0.05, 0.05, hit_time / 0.9), 6.0)
	# zielona linia lufa -> kursor
	var line_col := BODY_COLOR_CROUCH if crouching else BODY_COLOR
	line_col.a = 0.5
	var muzzle := aim * MUZZLE_DIST
	var seg := mouse - muzzle
	if seg.length() > 1.0 and get_parent().ray_dist(position + muzzle, seg.normalized(), seg.length()) < seg.length():
		line_col = Color(1.0, 0.1, 0.1, 0.6)
	draw_line(muzzle, mouse, line_col, 1.5)
	# postać i broń
	draw_circle(Vector2.ZERO, RADIUS, BODY_COLOR_CROUCH if (crouching or in_shadow) else BODY_COLOR)
	draw_line(aim * RADIUS * 0.6, aim * MUZZLE_DIST, Color(0.85, 0.85, 0.85), 6.0)
	if reload_left > 0.0:
		draw_string(ThemeDB.fallback_font, Vector2(-30, -RADIUS - 12.0), "%.1f s" % reload_left, HORIZONTAL_ALIGNMENT_CENTER, 60, 18, Color(0.2, 0.5, 1.0))
	if heal_left > 0.0:
		var hy := -RADIUS - (36.0 if reload_left > 0.0 else 12.0)
		draw_string(ThemeDB.fallback_font, Vector2(-20, hy), "%.1f s" % heal_left, HORIZONTAL_ALIGNMENT_CENTER, 40, 12, Color(0.2, 0.8, 0.2))
	_crosshair.queue_redraw()


func _draw_crosshair() -> void:
	var mouse := get_local_mouse_position()
	mouse += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _recoil.length() * 0.07
	var ch := Color(0.65, 0.05, 0.05)
	var k: float = get_parent().ch_scale
	_crosshair.draw_arc(mouse, 8.0 * k, 0.0, TAU, 24, ch, 3.0 * k)
	for d in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		_crosshair.draw_line(mouse + d * 4.0 * k, mouse + d * 13.0 * k, ch, 3.0 * k)
	if get_parent().in_shadow(get_global_mouse_position()):
		var f := ThemeDB.fallback_font
		var fs := int(16.0 * k)
		var p: Vector2 = mouse + Vector2(-100.0, -22.0 * k)
		_crosshair.draw_string(f, p, "Shadow. Hide here!", HORIZONTAL_ALIGNMENT_CENTER, 200, fs, Color(0, 0, 0))
