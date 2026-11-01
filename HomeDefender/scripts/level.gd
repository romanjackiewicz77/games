extends Node2D
## Wczytuje mapę tekstową (maps/*.txt), rysuje rzut jako tło i buduje kolizje ścian oraz mebli.
## Skala: 1 kafelek = 12 cm = 12 px (1 px = 1 cm). F1 – podgląd siatki, F2 – widok całej mapy.

const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const TILE := 12.0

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
	var hud := HudScript.new()
	hud.player = player
	add_child(hud)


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


## Wypycha koło (pos, radius) z zablokowanych kafelków; zwraca poprawioną pozycję.
func resolve_circle(pos: Vector2, radius: float) -> Vector2:
	for _i in 4:
		var moved := false
		var c0 := int(floor((pos.x - radius) / TILE))
		var c1 := int(floor((pos.x + radius) / TILE))
		var r0 := int(floor((pos.y - radius) / TILE))
		var r1 := int(floor((pos.y + radius) / TILE))
		for r in range(r0, r1 + 1):
			for c in range(c0, c1 + 1):
				if not is_blocked(c, r):
					continue
				var rect := Rect2(c * TILE, r * TILE, TILE, TILE)
				var closest := Vector2(
					clampf(pos.x, rect.position.x, rect.end.x), clampf(pos.y, rect.position.y, rect.end.y))
				var d := pos - closest
				var dist := d.length()
				if dist >= radius:
					continue
				if dist > 0.0001:
					pos += d / dist * (radius - dist)
				else:
					# środek koła w kafelku: wypchnij najkrótszą drogą
					var to_edges := [pos.x - rect.position.x, rect.end.x - pos.x, pos.y - rect.position.y, rect.end.y - pos.y]
					var dirs := [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
					var best := 0
					for k in 4:
						if to_edges[k] < to_edges[best]:
							best = k
					pos += dirs[best] * (to_edges[best] + radius)
				moved = true
		if not moved:
			break
	return pos


func _build_collision() -> void:
	var body := StaticBody2D.new()
	body.name = "Walls"
	add_child(body)
	# Łączenie kafelków w jak największe prostokąty usuwa szwy, na których zacina się ruch.
	var used: Array[PackedByteArray] = []
	for r in rows:
		var line := PackedByteArray()
		line.resize(cols)
		used.append(line)
	for r in rows:
		for c in cols:
			if used[r][c] == 1 or not is_blocked(c, r):
				continue
			var w := 1
			while c + w < cols and used[r][c + w] == 0 and is_blocked(c + w, r):
				w += 1
			var h := 1
			while r + h < rows and _run_free(used, c, r + h, w):
				h += 1
			for rr in range(r, r + h):
				for cc in range(c, c + w):
					used[rr][cc] = 1
			var shape := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = Vector2(w, h) * TILE
			shape.shape = rect
			shape.position = Vector2(c + w * 0.5, r + h * 0.5) * TILE
			body.add_child(shape)


func _run_free(used: Array[PackedByteArray], c: int, r: int, w: int) -> bool:
	for cc in range(c, c + w):
		if used[r][cc] == 1 or not is_blocked(cc, r):
			return false
	return true


func tile_char(c: int, r: int) -> String:
	if c < 0 or r < 0 or r >= rows or c >= cols:
		return "#"
	return grid[r][c]


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_F1:
		show_grid = not show_grid
		queue_redraw()
	elif event.keycode == KEY_F2:
		overview = not overview
		var cam := player.get_node("Camera") as Camera2D
		cam.zoom = Vector2.ONE * (0.5 if overview else player.CAMERA_ZOOM)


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
