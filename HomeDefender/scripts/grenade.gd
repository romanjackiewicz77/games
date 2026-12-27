extends Node2D
## Granat: toczy siÄ™ z tarciem, odbija siÄ™ od Ĺ›cian (max 2 odbicia, trzecie = wybuch),
## po zatrzymaniu od razu wybucha. Zabija w promieniu wybuchu (z liniÄ… widzenia), takĹĽe gracza.

const Sfx := preload("res://scripts/sfx.gd")
const FRICTION := 580.0
const BLAST_RADIUS := 140.0
const NOISE_RADIUS := 900.0
const MAX_BOUNCES := 2
const BOOM_TIME := 0.45
const ENEMY_FUSE := 1.7  # granat przeciwnika wybucha tyle sekund po zatrzymaniu
const PLAYER_FUSE := 3.0  # granat gracza rzucony pod nogi (bliĹĽej niĹĽ promieĹ„ wybuchu)
const PLAYER_FAR_FUSE := 0.5  # daleki rzut gracza: tyle sekund po zatrzymaniu

var blast := BLAST_RADIUS
var vel := Vector2.ZERO
var hostile := false  # granat przeciwnika: rani gracza i innych przeciwnikow
var smoke_only := false  # granat dymny: nikogo nie zabija, tylko wytwarza dym
var _bounces := 0
var _boom := -1.0
var _fuse := 0.0
var _origin := Vector2.INF
var _spin := 0.0
const ICON := preload("res://items/granat.png")
const SmokeScript := preload("res://scripts/smoke.gd")


func _ready() -> void:
	add_to_group("grenades")


func _physics_process(delta: float) -> void:
	if _boom >= 0.0:
		_boom += delta
		if _boom > BOOM_TIME:
			queue_free()
		queue_redraw()
		return
	var lvl := get_parent()
	_spin += (9.0 if vel != Vector2.ZERO else 4.0) * delta
	queue_redraw()
	if _origin == Vector2.INF:
		_origin = position
	if vel == Vector2.ZERO:
		_fuse += delta
		if _fuse >= _fuse_time():
			_explode()
		return
	var speed := maxf(vel.length() - FRICTION * delta, 0.0)
	vel = vel.normalized() * speed
	if speed < 15.0:
		vel = Vector2.ZERO
		return
	var t: float = lvl.TILE
	var nx := position.x + vel.x * delta
	var ny := position.y + vel.y * delta
	var bx: bool = lvl.is_blocked(int(floorf(nx / t)), int(floorf(position.y / t)))
	var by: bool = lvl.is_blocked(int(floorf(position.x / t)), int(floorf(ny / t)))
	var bd: bool = lvl.is_blocked(int(floorf(nx / t)), int(floorf(ny / t)))
	if bx or by or bd:
		_bounces += 1
		Sfx.play_at("bounce", position, -6.0)
		if _bounces > MAX_BOUNCES:
			vel = Vector2.ZERO
			return
		if bx or not by:
			vel.x = -vel.x
		if by or not bx:
			vel.y = -vel.y
		vel *= 0.4
	else:
		position = Vector2(nx, ny)
	queue_redraw()


func _fuse_time() -> float:
	if smoke_only:
		return 0.5
	if hostile:
		return ENEMY_FUSE
	return PLAYER_FUSE if position.distance_to(_origin) < BLAST_RADIUS else PLAYER_FAR_FUSE


func _explode() -> void:
	if smoke_only:
		Sfx.play_at("bounce", position, -2.0)
		var cloud := Node2D.new()
		cloud.set_script(SmokeScript)
		cloud.life = 15.0
		cloud.radius = 170.0
		cloud.sight_factor = 0.06
		cloud.position = position
		get_parent().add_child(cloud)
		queue_free()
		return
	_boom = 0.0
	var lvl := get_parent()
	Sfx.play_at("boom", position)
	var smoke := Node2D.new()
	smoke.set_script(SmokeScript)
	smoke.position = position
	lvl.add_child(smoke)
	lvl.shake(clampf(34.0 * (1.0 - position.distance_to(lvl.player.position) / 1100.0), 8.0, 34.0))
	if not hostile:
		lvl.director.boosted = true
	for m in get_tree().get_nodes_in_group("mines"):
		if not m.is_queued_for_deletion() and m.position.distance_to(position) < blast \
				and lvl.has_line_of_sight(position, m.position):
			m._detonate()
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.is_queued_for_deletion():
			continue
		var d: float = e.position.distance_to(position)
		if d < blast and lvl.has_line_of_sight(position, e.position):
			e.hit((e.position - position).normalized())
		elif d < NOISE_RADIUS and not hostile:
			e.scare(1.2)
			e._hear(position)
	var p: Node2D = lvl.player
	if not p.dead and p.position.distance_to(position) < blast \
			and lvl.has_line_of_sight(position, p.position):
		p.hp = 0.0
		p.take_hit((position - p.position).normalized())


func _draw() -> void:
	if _boom < 0.0:
		draw_set_transform(Vector2.ZERO, _spin)
		var gs: float = get_parent().fx_scale if "fx_scale" in get_parent() else 1.0
		if "map_index" in get_parent() and get_parent().map_index == 5:
			gs *= 0.85
		draw_texture_rect(ICON, Rect2(Vector2(-10, -10) * gs, Vector2(20, 20) * gs), false, Color(1.0, 0.6, 0.6) if hostile else (Color(0.4, 1.0, 0.4) if smoke_only else Color.WHITE))
		return
	var k := _boom / BOOM_TIME
	draw_circle(Vector2.ZERO, blast * minf(k * 2.0, 1.0), Color(1.0, 0.55, 0.1, 0.6 * (1.0 - k)))
	draw_arc(Vector2.ZERO, blast * minf(k * 2.0, 1.0), 0.0, TAU, 48, Color(1.0, 0.9, 0.3, 1.0 - k), 3.0)
