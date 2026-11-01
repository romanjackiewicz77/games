extends Node2D
## Wczytuje mapę tekstową (maps/*.txt), rysuje rzut jako tło i buduje kolizje ścian oraz mebli.
## Skala: 1 kafelek = 12 cm = 12 px (1 px = 1 cm). F1 – podgląd siatki, F2 – widok całej mapy.

const PlayerScript := preload("res://scripts/player.gd")
const TILE := 12.0
const SMOOTHING := 1.5  # tolerancja uproszczenia konturu kolizji (w kafelkach)

@export_file("*.txt") var map_path := "res://maps/map_01.txt"
@export var plan_path := "res://maps/game_map_01.png"
@export var plan_roi := Rect2(250, 95, 1650, 1085)

var cols := 0
var rows := 0
var grid: Array[String] = []
var player_start := Vector2.ZERO
var enemy_spawns: Array[Vector2] = []
var player: CharacterBody2D
var show_grid := false
var overview := false
var _plan: Texture2D


func _ready() -> void:
	_load_map()
	_plan = load(plan_path) as Texture2D
	_build_collision()
	player = PlayerScript.new()
	player.position = player_start
	add_child(player)


func _load_map() -> void:
	var file := FileAccess.open(map_path, FileAccess.READ)
	if file == null:
		push_error("Nie można otworzyć mapy: %s" % map_path)
		return
	for line in file.get_as_text().split("\n"):
		var text := line.strip_edges(false, true)
		if text.is_empty() or text.begins_with(";"):
			continue
		grid.append(text)
	rows = grid.size()
	cols = grid[0].length()
	for r in rows:
		for c in cols:
			var center := Vector2(c + 0.5, r + 0.5) * TILE
			match grid[r][c]:
				"P":
					player_start = center
				"E":
					enemy_spawns.append(center)


func is_blocked(c: int, r: int) -> bool:
	if c < 0 or r < 0 or r >= rows or c >= cols:
		return true
	return grid[r][c] == "#" or grid[r][c] == "F"


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	# Jeden gładki kontur zamiast osobnych prostokątów: brak szwów i schodków, na których zacina się ruch.
	var bits := BitMap.new()
	bits.create(Vector2i(cols, rows))
	for r in rows:
		for c in cols:
			bits.set_bit(c, r, is_blocked(c, r))
	for outline in bits.opaque_to_polygons(Rect2i(0, 0, cols, rows), SMOOTHING):
		var poly := CollisionPolygon2D.new()
		poly.build_mode = CollisionPolygon2D.BUILD_SEGMENTS
		var points := PackedVector2Array()
		for p in outline:
			points.append(p * TILE)
		poly.polygon = points
		body.add_child(poly)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_F1:
		show_grid = not show_grid
		queue_redraw()
	elif event.keycode == KEY_F2:
		overview = not overview
		var cam := player.get_node("Camera") as Camera2D
		cam.zoom = Vector2.ONE * (0.65 if overview else 1.0)


func _draw() -> void:
	var size := Vector2(cols, rows) * TILE
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	if _plan:
		draw_texture_rect_region(_plan, Rect2(Vector2.ZERO, size), plan_roi)
	if not show_grid:
		return
	for r in rows:
		for c in cols:
			var color := Color(0, 0, 0, 0)
			match grid[r][c]:
				"#": color = Color(1, 0, 0, 0.45)
				"F": color = Color(0, 0.4, 1, 0.45)
				"E": color = Color(1, 1, 0, 0.8)
				"P": color = Color(0, 1, 0, 0.8)
			if color.a > 0:
				draw_rect(Rect2(Vector2(c, r) * TILE, Vector2(TILE, TILE)), color)
