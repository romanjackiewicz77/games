extends Node2D
## Wczytuje mapę tekstową (maps/*.txt), rysuje rzut jako tło i buduje kolizje ścian oraz mebli.
## Skala: 1 kafelek = 12 cm = 12 px (1 px = 1 cm). F1 – podgląd siatki, F2 – widok całej mapy.

const Sfx := preload("res://scripts/sfx.gd")
const PlayerScript := preload("res://scripts/player.gd")
const HudScript := preload("res://scripts/hud.gd")
const EnemyScript := preload("res://scripts/enemy.gd")
const START_ENEMIES := 2
const PickupScript := preload("res://scripts/pickup.gd")
const FlashScript := preload("res://scripts/flash.gd")
const BED_SIGHT := 140.0  # widoczność przez łóżka: 20% zasięgu wzroku (700 px)
const DirectorScript := preload("res://scripts/director.gd")
var director: Node
var _astar: AStarGrid2D
const TILE := 12.0
# nagrody za 10 przejętych fal: mapa -> [klucz, nazwa]
const REWARDS := {0: ["mines", "invisible mines"], 1: ["uzi", "Uzi (30-round magazines)"], 2: ["shield", "shield (3 enemy shots)"], 3: ["boots", "thermal insulation boots"]}

const MAP_DEFS := [
	{"map": "res://maps/map_01.txt", "plan": "res://maps/game_map_01.png", "roi": Rect2(250, 95, 1650, 1085), "key": "best", "scale": 1.0, "fx": 1.0, "zoom": 0.5775, "speed": 1.0, "cross": 1.0, "ui": 1.0, "pick": 1.0},
	{"map": "res://maps/map_02.txt", "plan": "res://maps/game_map_02.png", "roi": Rect2(0, 0, 1536, 1020), "key": "best2", "scale": 0.4344116832, "fx": 0.5184, "zoom": 0.867375, "speed": 0.4806, "cross": 0.5625, "ui": 0.65, "pick": 1.05},
	{"map": "res://maps/map_03.txt", "plan": "res://maps/game_map_03.png", "roi": Rect2(120, 140, 2860, 2700), "key": "best3", "scale": 1.0, "fx": 1.0, "zoom": 0.45, "speed": 1.0, "cross": 1.0, "ui": 1.0, "pick": 1.0},
{"map": "res://maps/map_04.txt", "plan": "res://maps/game_map_04.png", "roi": Rect2(20, 40, 980, 900), "key": "best4", "scale": 0.5812, "fx": 0.5, "zoom": 0.726, "speed": 0.45, "cross": 0.55, "ui": 0.65, "pick": 1.05},
	{"map": "res://maps/map_05.txt", "plan": "res://maps/game_map_05.png", "roi": Rect2(0, 0, 1536, 1152), "key": "best5", "scale": 0.494, "fx": 0.5, "zoom": 0.835, "speed": 0.45, "cross": 0.55, "ui": 0.65, "pick": 1.05},
	{"map": "res://maps/map_06.txt", "plan": "res://maps/game_map_06.png", "roi": Rect2(0, 0, 3456, 2592), "key": "best6", "scale": 1.2244284, "fx": 2.0, "zoom": 0.3753, "speed": 0.92575, "cross": 2.2, "ui": 2.6, "pick": 0.714},
]
var map_index := 0
var char_scale := 1.0  # rozmiar gracza i przeciwników
var fx_scale := 1.0  # rozmiar dropów, dymu, krwi, pocisków itd.
var speed_mult := 1.0  # mnożnik prędkości gracza i przeciwników
var ch_scale := 1.0  # rozmiar celownika
var pick_mult := 1.0  # dodatkowy mnożnik ikon dropów
var cam_zoom := 0.5775
var fire_rate := 1.0  # mnożnik szybkostrzelności i przeładowania
var shotgun_only := false  # tylko strzelba, stała noc
var ui_scale := 1.0  # rozmiar strzałki i chmurki wrogów

@export_file("*.txt") var map_path := "res://maps/map_01.txt"
@export var plan_path := "res://maps/game_map_01.png"
@export var plan_roi := Rect2(250, 95, 1650, 1085)

var cols := 0
var rows := 0
var grid: Array[String] = []
var player_start := Vector2.ZERO
var player_spots: Array[Vector2] = []
var enemy_spawns: Array[Vector2] = []
var player: CharacterBody2D
var show_grid := false
var overview := false
var edit_mode := false
var _brush := 1
var _paint_shadow := false
var _shadow_dirty := false
var _shadow_path := ""
var _shadow_col := Color(0, 0, 0, 1)
var _edit_msg := ""


func _paint_shadow_px(left: bool) -> void:
	if _shadow_img == null:
		_shadow_img = Image.create(cols * 4, rows * 4, false, Image.FORMAT_RGBA8)
		_shadow_dirty = true
	elif _shadow_img.get_format() != Image.FORMAT_RGBA8:
		if _shadow_img.is_compressed():
			_shadow_img.decompress()
		_shadow_img.convert(Image.FORMAT_RGBA8)
	var w := _shadow_img.get_width()
	var h := _shadow_img.get_height()
	var m := get_local_mouse_position() / TILE
	var sx := float(w) / cols
	var sy := float(h) / rows
	var cx := m.x * sx
	var cy := m.y * sy
	var rad := _brush * 1.5 * sx
	var feather := rad * 0.6
	for y in range(maxi(int(cy - rad), 0), mini(int(cy + rad) + 1, h)):
		for x in range(maxi(int(cx - rad), 0), mini(int(cx + rad) + 1, w)):
			var k := clampf((rad - Vector2(x - cx, y - cy).length()) / feather, 0.0, 1.0)
			if k <= 0.0:
				continue
			var old := _shadow_img.get_pixel(x, y)
			var a := maxf(old.a, k) if left else old.a * (1.0 - k)
			_shadow_img.set_pixel(x, y, Color(_shadow_col, a))
	if _shadow_tex is ImageTexture:
		(_shadow_tex as ImageTexture).update(_shadow_img)
	else:
		_shadow_tex = ImageTexture.create_from_image(_shadow_img)
	_shadow_dirty = true


## Tryb rysowania kolizji (): LPM = ściana, PPM = usuń, [ ] = rozmiar pędzla, K = zapis do pliku mapy.
func _toggle_edit() -> void:
	edit_mode = not edit_mode
	show_grid = show_grid or edit_mode
	for e in get_tree().get_nodes_in_group("enemies"):
		e.process_mode = Node.PROCESS_MODE_DISABLED if edit_mode else Node.PROCESS_MODE_INHERIT
	_edit_msg = ""
	queue_redraw()


func _edit_paint() -> void:
	queue_redraw()
	var left := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var right := Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not (left or right):
		return
	if _paint_shadow:
		_paint_shadow_px(left)
		return
	var m := get_local_mouse_position() / TILE
	var c0 := int(floorf(m.x))
	var r0 := int(floorf(m.y))
	for dr in range(-_brush + 1, _brush):
		for dc in range(-_brush + 1, _brush):
			var c := c0 + dc
			var r := r0 + dr
			if c < 0 or r < 0 or r >= rows or c >= cols or grid[r][c] == "E" or grid[r][c] == "P":
				continue
			var ch := "#" if left else "."
			grid[r] = grid[r].substr(0, c) + ch + grid[r].substr(c + 1)


func _save_map() -> void:
	var f := FileAccess.open(map_path, FileAccess.READ)
	if f == null:
		_edit_msg = "Błąd odczytu mapy"
		return
	var out: PackedStringArray = []
	var i := 0
	for line in f.get_as_text().split("\n"):
		var text := line.strip_edges(false, true)
		if text.is_empty() or text.begins_with(";"):
			out.append(text)
		else:
			out.append(grid[i])
			i += 1
	f.close()
	var w := FileAccess.open(map_path, FileAccess.WRITE)
	if w == null:
		_edit_msg = "Błąd zapisu mapy"
		return
	w.store_string("\n".join(out))
	w.close()
	if _shadow_dirty and _shadow_img != null:
		_shadow_img.save_png(_shadow_path)
		_shadow_dirty = false
	_edit_msg = "Zapisano %s" % map_path
var _plan: Texture2D
var _shadow_tex: Texture2D
var _shadow_img: Image
var wave := 1
var wins := 0
var countdown := 0.0  # >0: odliczanie do następnej fali
const WAVE_PAUSE := 7.0
const MenuScript := preload("res://scripts/menu.gd")
const IntroScript := preload("res://scripts/intro.gd")
const RewardPopup := preload("res://scripts/reward_popup.gd")
const COMBO_TIME := 4.0
var started := false
var score := 0
var kills := 0
var combo := 0
var combo_t := 0.0
var _multi_n := 0
var _multi_t := 0.0
var light := 1.0  # mnożnik zasięgu widzenia przeciwników (ciemność = 0,55)
var _torch_t := 0.0
var event_text := ""
var event_time := 0.0
var _alarm_timer := 0.0
var _shake := 0.0
var _dark: CanvasModulate
const WAVE_BONUS_XP := 30
const WAVE_HP_BONUS := 0.05


func _ready() -> void:
	# Bazowa rozdzielczość 1920x1080; układ gry i interfejsu zostaje jak w 1280x720 (skala 1,5), ale rysowany natywnie w Full HD.
	get_window().content_scale_factor = 1.5
	map_index = clampi(int(Engine.get_meta("map_index", 0)), 0, MAP_DEFS.size() - 1)
	map_path = MAP_DEFS[map_index]["map"]
	plan_path = MAP_DEFS[map_index]["plan"]
	plan_roi = MAP_DEFS[map_index]["roi"]
	char_scale = MAP_DEFS[map_index]["scale"]
	fx_scale = MAP_DEFS[map_index]["fx"]
	speed_mult = MAP_DEFS[map_index]["speed"] * 1.44 if map_index == 5 else char_scale
	ch_scale = MAP_DEFS[map_index]["cross"]
	ui_scale = MAP_DEFS[map_index]["ui"]
	pick_mult = MAP_DEFS[map_index]["pick"]
	cam_zoom = MAP_DEFS[map_index]["zoom"]
	shotgun_only = MAP_DEFS[map_index].get("shotgun_only", false)
	EnemyScript.SPAWN_SHIELD = 2.0 if shotgun_only else 5.0
	fire_rate = 1.3225 if shotgun_only else 1.0
	Sfx.fire_pitch = fire_rate
	RenderingServer.set_default_clear_color(Color.WHITE)
	_load_map()
	_build_rooms()
	player_start = _center_start()
	_plan = load(plan_path) as Texture2D
	var sp: String = map_path.replace(".txt", "_shadow.png")
	_shadow_path = sp
	if ResourceLoader.exists(sp):
		_shadow_tex = load(sp) as Texture2D
		_shadow_img = _shadow_tex.get_image()
		for sy in range(0, _shadow_img.get_height(), 4):
			var found := false
			for sx in range(0, _shadow_img.get_width(), 4):
				var px := _shadow_img.get_pixel(sx, sy)
				if px.a > 0.5:
					_shadow_col = Color(px, 1.0)
					found = true
					break
			if found:
				break
	_build_collision()
	player = PlayerScript.new()
	player.position = player_start
	add_child(player)
	director = DirectorScript.new()
	director.player = player
	add_child(director)
	_build_nav()
	player.shot_fired.connect(_on_player_shot)
	_spawn_enemies(START_ENEMIES)
	if shotgun_only:
		player.has_shotgun = true
		player.shells = player.SHELLS_MAX
		player.shells_reserve = 8
		player.weapon = 1
	for t in (["shells", "shells", "medkit"] if shotgun_only else ["ammo", "ammo", "medkit", "shotgun", "silencer"]):
		_spawn_pickup(t, _random_floor_pos())
	if is_unlocked("mines"):
		player.mines = 2
	if is_unlocked("uzi") and not shotgun_only:
		player.has_uzi = true
		player.uzi = 30
		player.uzi_reserve = 30
	if is_unlocked("shield"):
		player.shield_hits = 3
		player.shield_taken = true
	var hud := HudScript.new()
	hud.player = player
	hud.level = self
	add_child(hud)
	player.died.connect(_on_player_died)
	Engine.time_scale = 1.0
	started = Engine.get_meta("skip_menu", false)
	if Engine.has_meta("skip_menu"):
		Engine.remove_meta("skip_menu")
	if not started:
		get_tree().paused = true
		if Engine.has_meta("intro_done"):
			_open_menu()
		else:
			Engine.set_meta("intro_done", true)
			var intro := IntroScript.new()
			intro.finished.connect(_open_menu)
			add_child(intro)


func _open_menu() -> void:
	var menu := MenuScript.new()
	menu.level = self
	add_child(menu)
	get_tree().paused = true


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func hitstop(time := 0.06) -> void:
	Engine.time_scale = 0.15
	await get_tree().create_timer(time, true, false, true).timeout
	Engine.time_scale = 1.0


func on_enemy_killed(e: Node) -> void:
	combo = combo + 1 if combo_t > 0.0 else 1
	combo_t = COMBO_TIME
	var gain: int = e.KINDS[e.kind]["xp"] * mini(combo, 5) * (2 if e.stealth_kill else 1)
	score += gain
	kills += 1
	var now := Time.get_ticks_msec() / 1000.0
	_multi_n = _multi_n + 1 if now - _multi_t < 1.0 else 1
	_multi_t = now
	if _multi_n >= 3:
		_multi_n = 0
		Sfx.play("wow_%d" % randi_range(1, 5))
	if e.stealth_kill:
		event_text = "Silent kill! x2"
		event_time = 1.5
	else:
		hitstop()


func is_unlocked(reward: String) -> bool:
	var rc := ConfigFile.new()
	rc.load("user://rewards.cfg")
	return bool(rc.get_value("unlocks", reward, false))


func boots_unlocked() -> bool:
	return is_unlocked("boots")


func best_score(idx := -1) -> int:
	var cfg := ConfigFile.new()
	cfg.load("user://best.cfg")
	return int(cfg.get_value(MAP_DEFS[map_index if idx < 0 else idx]["key"], "score", 0))


func best_wave(idx := -1) -> int:
	var cfg := ConfigFile.new()
	cfg.load("user://best.cfg")
	return int(cfg.get_value(MAP_DEFS[map_index if idx < 0 else idx]["key"], "wave", 0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_best()


func _on_player_died() -> void:
	save_best()
	Sfx.play("hurt")


func save_best() -> void:
	if score > best_score() or (score == best_score() and wave > best_wave()):
		var cfg := ConfigFile.new()
		cfg.load("user://best.cfg")
		var key: String = MAP_DEFS[map_index]["key"]
		cfg.set_value(key, "score", score)
		cfg.set_value(key, "wave", wave)
		cfg.save("user://best.cfg")


func _update_torches() -> void:
	var live: Array = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_queued_for_deletion():
			live.append(e)
	var allowed := live.size() / 4 if light < 1.0 else 0
	var have := 0
	for e in live:
		if e.has_torch():
			have += 1
			if have > allowed:
				e.set_torch(false)
				have -= 1
	live.shuffle()
	for e in live:
		if have >= allowed:
			break
		if not e.has_torch():
			e.set_torch(true)
			have += 1


func _set_night() -> void:
	light = 0.55
	if _dark == null:
		_dark = CanvasModulate.new()
		add_child(_dark)
	_dark.color = Color(0.4, 0.4, 0.55)


func _start_event() -> void:
	light = 1.0
	_alarm_timer = 0.0
	if _dark != null:
		_dark.color = Color.WHITE
	if shotgun_only:
		return
	if wave < 3 or randf() > 0.4:
		return
	if randf() < 0.5:
		light = 0.55
		if _dark == null:
			_dark = CanvasModulate.new()
			add_child(_dark)
		_dark.color = Color(0.4, 0.4, 0.55)
		event_text = "Lights out! Enemies see less"
	else:
		_alarm_timer = randf_range(8.0, 14.0)
		event_text = "Warning: someone may trigger an alarm..."
	event_time = 4.0


func _process(delta: float) -> void:
	if edit_mode:
		_edit_paint()
	combo_t = maxf(combo_t - delta, 0.0)
	if combo_t <= 0.0:
		combo = 0
	event_time = maxf(event_time - delta, 0.0)
	var cam := player.get_node_or_null("Camera")
	if cam != null:
		cam.offset = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * _shake
	_shake = move_toward(_shake, 0.0, 60.0 * delta)
	_torch_t -= delta
	if _torch_t <= 0.0:
		_torch_t = 0.5
		_update_torches()
	if player.dead:
		return
	if _alarm_timer > 0.0:
		_alarm_timer -= delta
		if _alarm_timer <= 0.0:
			Sfx.play("alarm")
			event_text = "ALARM! Reinforcements!"
			event_time = 3.0
			_spawn_enemies(maxi(2, (START_ENEMIES + 2 * (wave - 1)) / 2), wave, true)
			return
		return
	if countdown > 0.0:
		countdown -= delta
		if countdown <= 0.0:
			wave += 1
			_spawn_enemies(START_ENEMIES + 2 * (wave - 1), wave)
		return
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_queued_for_deletion():
			return
	wins += 1
	var rw: Array = REWARDS.get(map_index, [])
	if not rw.is_empty() and wins >= 10 and not is_unlocked(rw[0]):
		var rc := ConfigFile.new()
		rc.load("user://rewards.cfg")
		rc.set_value("unlocks", rw[0], true)
		rc.save("user://rewards.cfg")
		event_text = "Unlocked: %s!" % rw[1]
		event_time = 4.0
		Sfx.play("new_item")
		var pop := RewardPopup.new()
		pop.icon_path = "res://items/%s.png" % {"boots": "boots", "mines": "mine", "shield": "shield", "uzi": "uzi"}[rw[0]]
		pop.title = str(rw[1]).capitalize()
		add_child(pop)
	player.xp += WAVE_BONUS_XP
	player.max_hp *= 1.0 + WAVE_HP_BONUS
	player.hp = player.max_hp
	countdown = WAVE_PAUSE
	Sfx.play("applause_%02d" % randi_range(1, 4))
	if shotgun_only:
		return
	light = 1.0
	if _dark != null:
		_dark.color = Color.WHITE


## Start gracza: wolny kafelek najbliżej środka mapy (z zapasem od ścian i mebli).
func _center_start() -> Vector2:
	var mid := Vector2(cols, rows) * 0.5
	var best := Vector2.ZERO
	var best_d := INF
	for r in rows:
		for c in cols:
			var ok := true
			for dr in range(-1, 2):
				for dc in range(-1, 2):
					var rr := r + dr
					var cc := c + dc
					if rr < 0 or cc < 0 or rr >= rows or cc >= cols or grid[rr][cc] == "#" or grid[rr][cc] == "F":
						ok = false
			if not ok:
				continue
			var d := Vector2(c + 0.5, r + 0.5).distance_squared_to(mid)
			if d < best_d:
				best_d = d
				best = Vector2(c + 0.5, r + 0.5) * TILE
	if best_d == INF:
		return player_spots.pick_random()
	return best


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
					player_spots.append(center)
				"E":
					enemy_spawns.append(center)


## Pomieszczenia: rdzenie = kafelki oddalone od ścian o >= 4 kafelki (wąskie drzwi rozdzielają rdzenie),
## reszta przypisana do najbliższego rdzenia.
var ROOM_ERODE := 6
var room_id := PackedInt32Array()
var room_centers: Array[Vector2] = []
var room_tiles: Array = []


func _is_open(c: int, r: int) -> bool:
	return not (c < 0 or r < 0 or c >= cols or r >= rows or grid[r][c] == "#")


func _build_rooms() -> void:
	var core := PackedByteArray()
	core.resize(rows * cols)
	for r in rows:
		for c in cols:
			if not _is_open(c, r):
				continue
			var ok := true
			for dy in range(-ROOM_ERODE, ROOM_ERODE + 1):
				for dx in range(-ROOM_ERODE, ROOM_ERODE + 1):
					if dx * dx + dy * dy < ROOM_ERODE * ROOM_ERODE and not _is_open(c + dx, r + dy):
						ok = false
						break
				if not ok:
					break
			core[r * cols + c] = 1 if ok else 0
	room_id.resize(rows * cols)
	room_id.fill(-1)
	var queue: Array[Vector2i] = []
	var count := 0
	for start in rows * cols:
		if core[start] == 0 or room_id[start] != -1:
			continue
		var comp: Array[Vector2i] = []
		var stack: Array[Vector2i] = [Vector2i(start % cols, start / cols)]
		room_id[start] = count
		while not stack.is_empty():
			var t: Vector2i = stack.pop_back()
			comp.append(t)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = t + d
				if _is_open(n.x, n.y) and core[n.y * cols + n.x] == 1 and room_id[n.y * cols + n.x] == -1:
					room_id[n.y * cols + n.x] = count
					stack.append(n)
		if comp.size() < 6:
			for t in comp:
				room_id[t.y * cols + t.x] = -2
			continue
		queue.append_array(comp)
		count += 1
	for i in rows * cols:
		if room_id[i] == -2:
			room_id[i] = -1
	var head := 0
	while head < queue.size():
		var t := queue[head]
		head += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = t + d
			if _is_open(n.x, n.y) and room_id[n.y * cols + n.x] == -1:
				room_id[n.y * cols + n.x] = room_id[t.y * cols + t.x]
				queue.append(n)
	room_tiles.clear()
	for i in count:
		room_tiles.append([])
	for r in rows:
		for c in cols:
			var id := room_id[r * cols + c]
			if id >= 0 and grid[r][c] != "F" and grid[r][c] != "B":
				room_tiles[id].append((Vector2(c, r) + Vector2(0.5, 0.5)) * TILE)
	room_centers.clear()
	for id in count:
		var sum := Vector2.ZERO
		for p in room_tiles[id]:
			sum += p
		var mid: Vector2 = sum / maxf(room_tiles[id].size(), 1)
		var best: Vector2 = mid
		var best_d := INF
		for p in room_tiles[id]:
			if p.distance_to(mid) < best_d:
				best_d = p.distance_to(mid)
				best = p
		room_centers.append(best)


func room_of(pos: Vector2) -> int:
	var c := int(pos.x / TILE)
	var r := int(pos.y / TILE)
	if c < 0 or r < 0 or c >= cols or r >= rows:
		return -1
	return room_id[r * cols + c]


## Punkt w pomieszczeniu, z którego widać największy obszar.
func best_view_spot(room: int, max_range: float) -> Vector2:
	var tiles: Array = room_tiles[room]
	var best: Vector2 = room_centers[room]
	var best_score := -1.0
	for _i in 40:
		var p: Vector2 = tiles.pick_random()
		var score := 0.0
		for k in 16:
			score += ray_dist(p, Vector2.from_angle(TAU * k / 16.0), max_range, BED_SIGHT)
		if score > best_score:
			best_score = score
			best = p
	return best


func is_blocked(c: int, r: int) -> bool:
	if c < 0 or r < 0 or r >= rows or c >= cols:
		return true
	return grid[r][c] == "#" or grid[r][c] == "F" or grid[r][c] == "B"


## Wypycha koło (pos, radius) z zablokowanych kafelków; zwraca poprawioną pozycję.
func resolve_circle(pos: Vector2, radius: float) -> Vector2:
	if map_index == 5:
		pos = Vector2(clampf(pos.x, radius, cols * TILE - radius), clampf(pos.y, radius, rows * TILE - radius))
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
	if map_index == 5:
		var size := Vector2(cols, rows) * TILE
		for r2 in [Rect2(-200, -200, size.x + 400, 200), Rect2(-200, size.y, size.x + 400, 200), Rect2(-200, 0, 200, size.y), Rect2(size.x, 0, 200, size.y)]:
			var s2 := CollisionShape2D.new()
			var rc := RectangleShape2D.new()
			rc.size = r2.size
			s2.shape = rc
			s2.position = r2.get_center()
			body.add_child(s2)


func _run_free(used: Array[PackedByteArray], c: int, r: int, w: int) -> bool:
	for cc in range(c, c + w):
		if used[r][cc] == 1 or not is_blocked(cc, r):
			return false
	return true


func tile_char(c: int, r: int) -> String:
	if c < 0 or r < 0 or r >= rows or c >= cols:
		return "#"
	return grid[r][c]


func in_shadow(pos: Vector2) -> bool:
	if _shadow_img == null:
		return false
	var u := pos.x / (cols * TILE)
	var v := pos.y / (rows * TILE)
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return false
	return _shadow_img.get_pixel(int(u * _shadow_img.get_width()), int(v * _shadow_img.get_height())).a > 0.5


## Błysk z lufy; `size` 1.0 = zwykły strzał.
func muzzle_flash(pos: Vector2, dir: Vector2, size: float) -> void:
	var f := Node2D.new()
	f.set_script(FlashScript)
	f.position = pos
	f.direction = dir
	f.size = size * char_scale
	add_child(f)


## Cień postaci: elipsa odchylona od źródła światła w środku mapy. Wołać na początku _draw() postaci.
func draw_char_shadow(ci: CanvasItem, body_radius: float) -> void:
	var radius := body_radius * 0.9
	var away: Vector2 = ci.position - Vector2(cols, rows) * TILE * 0.5
	var dist := away.length()
	if dist < 1.0:
		return
	var st: Vector3 = ci.get_meta("shadow_step", Vector3(ci.position.x, ci.position.y, 0.0))
	var phase: float = st.z + Vector2(st.x, st.y).distance_to(ci.position) * 0.1479
	ci.set_meta("shadow_step", Vector3(ci.position.x, ci.position.y, phase))
	var slen := clampf(dist * 0.036, radius * 0.4, radius * 2.2) * (1.0 + 0.3 * sin(phase))
	var ang := away.angle()
	ci.draw_set_transform(away / dist * slen * 0.5, ang, Vector2.ONE)
	var pts := PackedVector2Array()
	for i in 24:
		var a := TAU * i / 24.0
		pts.append(Vector2(cos(a) * (radius + slen * 0.5), sin(a) * radius))
	ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.3))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Odległość (px) od `from` wzdłuż `dir` (jednostkowy) do pierwszej ściany/mebla, max `max_dist`.
func ray_dist(from: Vector2, dir: Vector2, max_dist: float, bed_range := -1.0) -> float:
	var p := from / TILE
	var cell := Vector2i(p.floor())
	if is_blocked(cell.x, cell.y):
		return 0.0
	var step := Vector2i(signi(int(sign(dir.x))), signi(int(sign(dir.y))))
	var t_max := Vector2(INF, INF)
	var t_delta := Vector2(INF, INF)
	if dir.x != 0.0:
		t_delta.x = absf(1.0 / dir.x)
		t_max.x = (((cell.x + 1) if dir.x > 0.0 else cell.x) - p.x) / dir.x
	if dir.y != 0.0:
		t_delta.y = absf(1.0 / dir.y)
		t_max.y = (((cell.y + 1) if dir.y > 0.0 else cell.y) - p.y) / dir.y
	var limit := max_dist / TILE
	while true:
		var t: float
		if t_max.x < t_max.y:
			t = t_max.x
			t_max.x += t_delta.x
			cell.x += step.x
		else:
			t = t_max.y
			t_max.y += t_delta.y
			cell.y += step.y
		if t >= limit:
			return limit * TILE
		if bed_range >= 0.0 and tile_char(cell.x, cell.y) == "B":
			limit = minf(limit, bed_range / TILE)
		elif is_blocked(cell.x, cell.y):
			return t * TILE
	return max_dist


func has_line_of_sight(a: Vector2, b: Vector2) -> bool:
	var d := b - a
	var len := d.length()
	if len < 1.0:
		return true
	return ray_dist(a, d / len, len, BED_SIGHT) >= len


func _build_nav() -> void:
	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, cols, rows)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.update()
	for r in rows:
		for c in cols:
			if is_blocked(c, r):
				_astar.set_point_solid(Vector2i(c, r), true)
				continue
			# trasy trzymają się z dala od ścian (przeciwnik ma promień 1,5 kafelka)
			var weight := 1.0
			for dr in range(-2, 3):
				for dc in range(-2, 3):
					if is_blocked(c + dc, r + dr):
						weight = maxf(weight, 8.0 if absi(dr) <= 1 and absi(dc) <= 1 else 3.0)
			_astar.set_point_weight_scale(Vector2i(c, r), weight)


## Ścieżka (środki kafelków) z `from` do `to`; pusta, jeśli nie ma przejścia.
func find_path(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := Vector2i((from / TILE).floor())
	var b := Vector2i((to / TILE).floor())
	var out := PackedVector2Array()
	if is_blocked(a.x, a.y) or is_blocked(b.x, b.y):
		return out
	for id in _astar.get_id_path(a, b):
		out.append((Vector2(id) + Vector2(0.5, 0.5)) * TILE)
	return out


## Wejścia przeciwników = spójne grupy kafelków 'E' (czerwone pola na mapie).
func _entry_zones() -> Array:
	var left := {}
	for p in enemy_spawns:
		left[Vector2i(p / TILE)] = p
	var zones := []
	while not left.is_empty():
		var first: Vector2i = left.keys()[0]
		var stack := [first]
		var zone := []
		left.erase(first)
		while not stack.is_empty():
			var t: Vector2i = stack.pop_back()
			zone.append(Vector2(t.x + 0.5, t.y + 0.5) * TILE)
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var n := t + Vector2i(dx, dy)
					if left.has(n):
						left.erase(n)
						stack.append(n)
		zones.append(zone)
	return zones


func _pick_kind(w: int) -> int:
	var obs := w >= 5 and light >= 1.0 and (_dark == null or _dark.color == Color.WHITE) and randf() < 0.12
	if obs and get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == 7).size() < (1 if w <= 10 else 2):
		return 7
	var heavies := get_tree().get_nodes_in_group("enemies").filter(func(e): return e.kind == 8).size()
	if w >= 4 and randf() < 0.10 and heavies < (1 if w <= 10 else 2):
		return 8
	if w >= 8:
		return [2, 2, 3, 4, 5, 6].pick_random()
	var pool := [0, 1, 2]
	if w >= 2:
		pool.append(3)
	if w >= 3:
		pool.append(4)
	if w >= 4:
		pool.append(5)
	if w >= 5:
		pool.append(6)
	return pool.pick_random()


func _spawn_enemies(count: int, wave := 1, extra := false) -> void:
	if not extra:
		director.boosted = false
		director.clear_bodies()
		get_tree().call_group("blood", "queue_free")
		_start_event()
	var zones := _entry_zones()
	if wave == 1 and not extra:
		zones = [zones.pick_random()]
	for z in zones:
		z.shuffle()
	for i in count:
		var e := EnemyScript.new()
		e.kind = _pick_kind(wave)
		var z: Array = zones[i % zones.size()]
		e.position = z[(i / zones.size()) % z.size()]
		e.player = player
		e.killed.connect(func(xp):
			player.xp += xp
			if e.kind == 8:
				_spawn_pickup(["grenade", "smoke", "medkit"].pick_random(), e.position, true)
				if randf() < 0.5 and is_unlocked("shield"):
					_spawn_pickup("shield", e.position, true)
				if randf() < 0.5 and boots_unlocked():
					_spawn_pickup("boots", e.position, true)
				Sfx.play_at("coin_drop", e.position)
				return
			var a0 := randf() * TAU
			_spawn_pickup(_drop_type(e), e.position, true, a0)
			if e.gun() == 1:
				_spawn_pickup("shells", e.position, true, a0 + TAU / 3.0)
				_spawn_pickup("shells", e.position, true, a0 + TAU * 2.0 / 3.0)
			Sfx.play_at("coin_drop", e.position)
			if randf() < 0.15 and not shotgun_only:
				_spawn_pickup("silencer", e.position, true)
			if randf() < 0.07 and boots_unlocked():
				_spawn_pickup("boots", e.position, true)
			if randf() < 0.4 and is_unlocked("mines"):
				_spawn_pickup("mine", e.position, true)
			if randf() < 0.06 and is_unlocked("shield"):
				_spawn_pickup("shield", e.position, true)
			if randf() < 0.4 and is_unlocked("uzi") and not shotgun_only:
				_spawn_pickup("uzi_mag", e.position, true))
		add_child(e)
		if extra:
			e.call_alert(player.position)


func _drop_type(e) -> String:
	if e.gun() == 1:
		return "shells"
	var r := randf()
	if r < 0.80:
		if shotgun_only:
			return "shells"
		return ["ammo", "shells", "ammo", "uzi_mag"][e.gun()]
	if r < 0.88:
		return "grenade"
	return "smoke" if r < 0.94 else "medkit"


func _spawn_pickup(type: String, pos: Vector2, toss := false, ang := -1.0) -> void:
	var p := Node2D.new()
	p.set_script(PickupScript)
	p.type = type
	p.player = player
	p.position = pos
	if toss:
		for _i in 40:
			var a := randf() * TAU if ang < 0.0 or _i > 20 else ang + randf_range(-0.2, 0.2)
			var to := pos + Vector2.from_angle(a) * randf_range(35.0, 75.0)
			if _clear_of_walls(to) and has_line_of_sight(pos, to):
				p.fly_to = to
				break
		if p.fly_to == Vector2.INF and not _clear_of_walls(pos):
			for _i in 40:
				var to2 := pos + Vector2.from_angle(randf() * TAU) * randf_range(10.0, 60.0)
				if _clear_of_walls(to2):
					p.fly_to = to2
					break
	add_child(p)
	var at := 0
	for i in get_child_count():
		var c := get_child(i)
		if c == player:
			break
		if c.is_in_group("blood"):
			at = i + 1
	move_child(p, at)


## Czy ikona przedmiotu (ok. 28 px) w tym punkcie nie zachodzi na ścianę.
func _clear_of_walls(pos: Vector2) -> bool:
	var c := int(floorf(pos.x / TILE))
	var r := int(floorf(pos.y / TILE))
	for dc in range(-1, 2):
		for dr in range(-1, 2):
			if is_blocked(c + dc, r + dr):
				return false
	return true


## Losowe wolne miejsce w pomieszczeniu, z dala od startu gracza.
func _random_floor_pos() -> Vector2:
	for _i in 500:
		var c := randi_range(2, cols - 3)
		var r := randi_range(2, rows - 3)
		var pos := (Vector2(c, r) + Vector2(0.5, 0.5)) * TILE
		if room_of(pos) < 0 or pos.distance_to(player_start) < 300.0:
			continue
		var ok := true
		for dc in range(-2, 3):
			for dr in range(-2, 3):
				if is_blocked(c + dc, r + dr):
					ok = false
		if ok:
			return pos
	return player_start


func _on_player_shot(pos: Vector2, dir: Vector2, silenced: bool) -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.react_shot(pos, dir, silenced)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_F3:
		player.boots_t += player.BOOTS_TIME
	elif event.keycode == KEY_F4:
		player.mines += 2
	elif event.keycode == KEY_F6:
		player.has_uzi = true
		player.uzi_reserve += 30
	elif event.keycode == KEY_F5:
		player.shield_hits += 2 if player.shield_taken else 3
		player.shield_taken = true
	elif event.keycode == KEY_F7:
		for e in get_tree().get_nodes_in_group("enemies"):
			e.queue_free()
		wave = 5
		_spawn_enemies(START_ENEMIES + 2 * (wave - 1), wave)
	elif event.keycode == KEY_QUOTELEFT:
		_toggle_edit()
	elif event.keycode == KEY_K and edit_mode:
		_save_map()
	elif event.keycode == KEY_T and edit_mode:
		_paint_shadow = not _paint_shadow
	elif event.keycode == KEY_BRACKETRIGHT and edit_mode:
		_brush = mini(_brush + 1, 6)
	elif event.keycode == KEY_BRACKETLEFT and edit_mode:
		_brush = maxi(_brush - 1, 1)
	elif event.keycode == KEY_F1:
		show_grid = not show_grid
		queue_redraw()
	elif event.keycode == KEY_F2:
		overview = not overview
		var cam := player.get_node("Camera") as Camera2D
		cam.zoom = Vector2.ONE * (0.5 if overview else cam_zoom)


func _draw() -> void:
	var size := Vector2(cols, rows) * TILE
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)
	if _plan:
		draw_texture_rect_region(_plan, Rect2(Vector2.ZERO, size), plan_roi)
	if _shadow_tex:
		draw_texture_rect(_shadow_tex, Rect2(Vector2.ZERO, size), false, Color(1, 1, 1, 0.4))
	if not show_grid:
		return
	for r in rows:
		for c in cols:
			var color := Color(0, 0, 0, 0)
			match grid[r][c]:
				"#": color = Color(1, 0, 0, 0.45)
				"F", "B": color = Color(0, 0.4, 1, 0.45)
				"E": color = Color(1, 1, 0, 0.8)
				"P": color = Color(0, 1, 0, 0.8)
				"S": color = Color(0.5, 0, 0.5, 0.45)
			if color.a > 0:
				draw_rect(Rect2(Vector2(c, r) * TILE, Vector2(TILE, TILE)), color)
	if edit_mode:
		var m := get_local_mouse_position() / TILE
		var tl := (Vector2(floorf(m.x), floorf(m.y)) - Vector2(_brush - 1, _brush - 1)) * TILE
		draw_rect(Rect2(tl, Vector2(2 * _brush - 1, 2 * _brush - 1) * TILE), Color(1, 1, 1, 0.9), false, 1.0)
		var cam := player.get_node("Camera") as Camera2D
		var pos := cam.get_screen_center_position() - get_viewport_rect().size * 0.5 / cam.zoom
		var s := 1.0 / cam.zoom.x
		draw_set_transform(pos + Vector2(20, 40) * s, 0.0, Vector2(s, s))
		draw_string(ThemeDB.fallback_font, Vector2.ZERO, "EDYCJA [%s]: LPM %s, PPM usuń, T zmień tryb (ściana/cień), [ ] pędzel %d, K zapis,  wyjście  %s" % ["CIEŃ" if _paint_shadow else "KOLIZJA", "cień" if _paint_shadow else "ściana", _brush, _edit_msg], HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color.BLACK)
		draw_set_transform(Vector2.ZERO)
