extends CanvasLayer
## HUD na dole ekranu: broń, naboje, HP. Spacja = pauza, R po śmierci = restart.

var player: Node
var level: Node
var _label: Label
var _center: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var bar := ColorRect.new()
	bar.color = Color(0, 0, 0, 0.6)
	bar.anchor_top = 1.0
	bar.anchor_right = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -44.0
	add_child(bar)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 22)
	_label.anchor_top = 1.0
	_label.anchor_right = 1.0
	_label.anchor_bottom = 1.0
	_label.offset_top = -40.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_center = Label.new()
	_center.add_theme_font_size_override("font_size", 40)
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_center)


func _process(_delta: float) -> void:
	var left := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion()).size()
	_label.text = "Fala %d     Wygrane: %d     %s     Ammo: %d     Grenades: %d     HP: %d / %d     XP: %d     Wynik: %d%s     Enemies left: %d" % [
		level.wave, level.wins, player.weapon_name(), player.weapon_ammo(), player.grenades, ceili(player.hp), ceili(player.max_hp), player.xp, level.score, (" (x%d)" % mini(level.combo, 5)) if level.combo > 1 else "", left]
	if player.dead:
		_center.text = "GAME OVER\nFala %d   Zabici: %d   Wynik: %d\nNajlepszy wynik: %d\nR - restart" % [level.wave, level.kills, level.score, maxi(level.best_score(), level.score)]
		_center.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05))
	elif level.countdown > 0.0:
		_center.text = "Fala %d zaliczona!\nNastępna za %d s" % [level.wave, ceili(level.countdown)]
		_center.add_theme_color_override("font_color", Color(0.0, 0.5, 0.1))
	elif level.event_time > 0.0:
		_center.text = level.event_text
		_center.remove_theme_color_override("font_color")
	elif get_tree().paused:
		_center.text = "PAUSE"
		_center.remove_theme_color_override("font_color")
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
