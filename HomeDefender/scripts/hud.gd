extends CanvasLayer
## HUD na dole ekranu: broń, naboje, HP. Spacja = pauza, R po śmierci = restart.

var player: Node
var level: Node
var _cells: Array[Label] = []
const CELL_WIDTHS := [110, 150, 190, 150, 170, 170, 130, 250, 190]
var _center: Label
const BAR_HEIGHT := 76.0  # ok. 2 cm
var _bleed: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 1)
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -BAR_HEIGHT
	add_child(bar)
	var line := ColorRect.new()
	line.color = Color.BLACK
	line.anchor_top = 1.0
	line.anchor_right = 1.0
	line.anchor_bottom = 1.0
	line.offset_top = -BAR_HEIGHT
	line.offset_bottom = -BAR_HEIGHT + 3.0
	add_child(line)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.anchor_top = 1.0
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.offset_top = -BAR_HEIGHT
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	for w in CELL_WIDTHS:
		var c := Label.new()
		c.add_theme_font_size_override("font_size", 22)
		c.add_theme_color_override("font_color", Color.BLACK)
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.custom_minimum_size = Vector2(w, 0)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(c)
		_cells.append(c)
	_center = Label.new()
	_center.add_theme_font_size_override("font_size", 40)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_center)
	_bleed = Label.new()
	_bleed.add_theme_font_size_override("font_size", 34)
	_bleed.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05))
	_bleed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_bleed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bleed.offset_right = -16.0
	_bleed.offset_top = 10.0
	add_child(_bleed)


func _process(_delta: float) -> void:
	var rest: float = player.BLEED_TIME - player.bleed_t
	_bleed.text = "Bleeding out: %d s" % ceili(rest) if (player.bleed_t > 0.0 and rest <= 30.0 and not player.dead) else ""
	var left := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion()).size()
	var combo_text := ("x%d" % mini(level.combo, 5)) if level.combo > 1 else ""
	var vals := ["Wave %d" % level.wave, "Wins: %d" % level.wins, player.weapon_name(), "Ammo: %d/%d" % [player.weapon_ammo(), player.weapon_reserve()], "Grenades: %d" % player.grenades, "HP: %d / %d" % [ceili(player.hp), ceili(player.max_hp)], "XP: %d" % player.xp, "Score: %d %s" % [level.score, combo_text], "Enemies: %d" % left]
	for k in _cells.size():
		_cells[k].text = vals[k]
	if player.dead:
		_center.text = "GAME OVER\nWave %d   Kills: %d   Score: %d\nBest score: %d\nR - restart" % [level.wave, level.kills, level.score, maxi(level.best_score(), level.score)]
		_center.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05))
	elif level.countdown > 0.0:
		_center.text = "Wave %d cleared!\nNext in %d s" % [level.wave, ceili(level.countdown)]
		_center.add_theme_color_override("font_color", Color(0.0, 0.5, 0.1))
	elif level.event_time > 0.0:
		_center.text = level.event_text
		_center.add_theme_color_override("font_color", Color(0.0, 0.5, 0.1))
	elif get_tree().paused:
		_center.text = "PAUSE"
		_center.add_theme_color_override("font_color", Color(0.0, 0.5, 0.1))
	else:
		_center.text = ""


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if not level.started:
		return
	if event.keycode == KEY_SPACE and not player.dead:
		get_tree().paused = not get_tree().paused
	elif event.keycode == KEY_R and player.dead:
		get_tree().paused = false
		Engine.set_meta("skip_menu", true)
		get_tree().reload_current_scene()
