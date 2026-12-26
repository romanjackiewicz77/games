extends Node2D
## Niewidzialna mina gracza. Gdy wróg wejdzie w jej zasięg, sama wybiera moment wybuchu:
## przy jednym wrogu wybucha od razu, a gdy w pobliżu jest więcej wrogów, chwilę czeka,
## aż skupisko przestanie rosnąć (maks. WAIT_MAX).

const GrenadeScript := preload("res://scripts/grenade.gd")
const ARM_TIME := 1.0
const TRIGGER := 40.0
const CLUSTER := 170.0
const SETTLE := 0.35
const WAIT_MAX := 2.0
const SHOW_DIST := 90.0

var _age := 0.0
var _armed := false
var _wait := 0.0
var _settle := 0.0
var _peak := 0
const ICON := preload("res://items/mine.png")


func _ready() -> void:
	add_to_group("mines")
	var l := get_parent()
	if "map_index" in l and l.map_index == 5:
		scale = Vector2.ONE * 1.5


func _live_enemies() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion() and e._t >= e.SPAWN_SHIELD)


func _physics_process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age < ARM_TIME:
		return
	var enemies := _live_enemies()
	if not _armed:
		for e in enemies:
			if e.position.distance_to(position) < TRIGGER:
				_armed = true
				_wait = 0.0
				_settle = 0.0
				_peak = 0
				break
		return
	var near := 0
	var closest := INF
	for e in enemies:
		var d: float = e.position.distance_to(position)
		if d < CLUSTER:
			near += 1
			closest = minf(closest, d)
	if near == 0:
		_armed = false
		return
	_wait += delta
	if near > _peak:
		_peak = near
		_settle = 0.0
	else:
		_settle += delta
	if _peak <= 1 or _settle >= SETTLE or _wait >= WAIT_MAX or closest < 20.0:
		_detonate()


func _detonate() -> void:
	queue_free()
	var g := Node2D.new()
	g.set_script(GrenadeScript)
	g.position = position
	g.blast = _blast()
	get_parent().add_child(g)
	g._explode()


func _is_map2() -> bool:
	var l := get_parent()
	return "map_index" in l and l.map_index == 1


func _blast() -> float:
	return GrenadeScript.BLAST_RADIUS * (0.65 if _is_map2() else 1.0)


func _draw() -> void:
	var s := 12.0 if _is_map2() else 20.0
	draw_texture_rect(ICON, Rect2(-s / 2, -s / 2, s, s), false, Color(1, 1, 1, 0.5))
	if get_local_mouse_position().length() < 16.0:
		var r: float = _blast()
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.55, 0.1, 0.15))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 64, Color(1.0, 0.55, 0.1, 0.8), 2.0)
