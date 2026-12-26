extends CanvasLayer
## HUD na dole ekranu: broń, naboje, HP. Spacja = pauza, R po śmierci = restart.

var player: Node
var level: Node
var _cells: Array[Label] = []
const CELL_WIDTHS := [85, 90, 100, 110, 120, 130, 85, 175, 125]
const ICONS := [2, 3, 4, 5]  # komórki z ikoną: broń, naboje, granaty, HP
const SHOTGUN_ICON := preload("res://items/shotgun.png")
const PISTOL_ICON := preload("res://items/pistol.png")
const UZI_ICON := preload("res://items/uzi.png")
const UZI_MAG_ICON := preload("res://items/uzi-magazine.png")
const AMMO_ICON := preload("res://items/ammo.png")
const SHELLS_ICON := preload("res://items/naboje.png")
const GRENADE_ICON := preload("res://items/granat.png")
const MEDKIT_ICON := preload("res://items/apteczka.png")
var _icons: Array[Control] = []
const MENU_FONT := preload("res://fonts/kristen.ttf")
const Sfx := preload("res://scripts/sfx.gd")
var _font_theme: Theme


func _draw_icon(ic: Control, cell: int) -> void:
	var r := Rect2(Vector2.ZERO, Vector2(34, 34))
	match cell:
		2:
			ic.draw_texture_rect(UZI_ICON if player.weapon == 2 else (SHOTGUN_ICON if player.weapon == 1 else PISTOL_ICON), r, false)
		3:
			ic.draw_texture_rect(UZI_MAG_ICON if player.weapon == 2 else (SHELLS_ICON if player.weapon == 1 else AMMO_ICON), r.grow(-3.4), false)
		4:
			ic.draw_texture_rect(GRENADE_ICON, r.grow(-6.1), false)
		5:
			ic.draw_texture_rect(MEDKIT_ICON, r, false)
var _center: Label
var _panel: PanelContainer
var _placed_center := true
var _dim: ColorRect
const BAR_HEIGHT := 49.4  # ok. 1,3 cm
var _bleed: Label
var _esc: Control
var _esc_btns: Array[Button] = []
var _esc_sel := 0
var _esc_box: VBoxContainer
var _esc_set: VBoxContainer
var _esc_items: Array = []
var _esc_isel := 0


var _marks: Control


func _draw_marks() -> void:
	var live := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion())
	if live.size() > 3 or player.dead:
		return
	var rect := Rect2(Vector2.ZERO, _marks.size).grow(-40.0)
	rect.size.y -= BAR_HEIGHT
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	for e in live:
		var sp: Vector2 = level.get_global_transform_with_canvas() * e.position
		if rect.has_point(sp):
			continue
		var p := Vector2(clampf(sp.x, rect.position.x, rect.end.x), clampf(sp.y, rect.position.y, rect.end.y))
		var col := Color(0.9, 0.05, 0.05, pulse)
		_marks.draw_arc(p, 26.0, 0.0, TAU, 32, col, 4.0)
		if p.distance_to(sp) > 1.0:
			var d := (sp - p).normalized()
			_marks.draw_colored_polygon(PackedVector2Array([p + d * 44.0, p + d * 28.0 + d.orthogonal() * 10.0, p + d * 28.0 - d.orthogonal() * 10.0]), col)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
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
	line.offset_bottom = -BAR_HEIGHT + 9.0
	add_child(line)
	line.draw.connect(_draw_line_ornament.bind(line))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.anchor_top = 1.0
	row.anchor_right = 1.0
	row.anchor_bottom = 1.0
	row.offset_top = -BAR_HEIGHT + 5.0
	row.offset_bottom = 5.0
	row.offset_left = 16.0
	row.offset_right = -16.0
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	for i in CELL_WIDTHS.size():
		if i > 0 and i != 6:
			var sep := Label.new()
			sep.text = "|"
			sep.add_theme_font_size_override("font_size", 26)
			sep.add_theme_color_override("font_color", Color.BLACK)
			sep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(sep)
		var c := Label.new()
		c.add_theme_font_size_override("font_size", 20)
		c.add_theme_color_override("font_color", Color.BLACK)
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c.custom_minimum_size = Vector2(CELL_WIDTHS[i], 0)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		if i in ICONS:
			var box := HBoxContainer.new()
			box.add_theme_constant_override("separation", 6)
			var ic := Control.new()
			ic.custom_minimum_size = Vector2(34, 34)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			ic.draw.connect(_draw_icon.bind(ic, i))
			_icons.append(ic)
			box.add_child(ic)
			box.add_child(c)
			row.add_child(box)
		else:
			row.add_child(c)
		_cells.append(c)
		if i == 6:
			c.visible = false  # XP nadal liczony, tylko ukryty
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.visible = false
	add_child(_dim)
	var cc := Control.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.96)
	sb.border_color = Color.BLACK
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 48.0
	sb.content_margin_right = 48.0
	sb.content_margin_top = 26.0
	sb.content_margin_bottom = 26.0
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.theme = _get_font_theme()
	_panel.visible = false
	cc.add_child(_panel)
	_center = Label.new()
	_center.add_theme_font_size_override("font_size", 26)
	_center.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_panel.add_child(_center)
	_bleed = Label.new()
	_bleed.add_theme_font_size_override("font_size", 34)
	_bleed.add_theme_color_override("font_color", Color(0.9, 0.05, 0.05))
	_bleed.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_bleed.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bleed.offset_right = -16.0
	_bleed.offset_top = 10.0
	add_child(_bleed)
	_build_esc_menu()


func _get_font_theme() -> Theme:
	if _font_theme == null:
		_font_theme = Theme.new()
		_font_theme.default_font = MENU_FONT
	return _font_theme


func _build_esc_menu() -> void:
	_esc = Control.new()
	_esc.theme = _get_font_theme()
	_esc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_esc.visible = false
	add_child(_esc)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_esc.add_child(dim)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.96)
	sb.border_color = Color.BLACK
	sb.set_border_width_all(5)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 56.0
	sb.content_margin_right = 56.0
	sb.content_margin_top = 28.0
	sb.content_margin_bottom = 28.0
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_esc.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_esc_box = box
	var title := Label.new()
	title.text = "PAUSE"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.0, 0.4, 0.1))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var defs := [["Continue", _esc_close], ["Settings", _esc_open_settings], ["Back to menu", _esc_to_menu], ["Quit game", _esc_quit]]
	for i in defs.size():
		var b := Button.new()
		b.text = defs[i][0]
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 26)
		b.add_theme_color_override("font_color", Color.BLACK)
		b.add_theme_color_override("font_hover_color", Color(0.55, 0.0, 0.0))
		b.add_theme_color_override("font_pressed_color", Color(0.55, 0.0, 0.0))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(defs[i][1])
		b.mouse_entered.connect(func(): _esc_select(i))
		box.add_child(b)
		_esc_btns.append(b)
	_esc_set = VBoxContainer.new()
	_esc_set.add_theme_constant_override("separation", 14)
	_esc_set.visible = false
	panel.add_child(_esc_set)
	var st := Label.new()
	st.text = "SETTINGS"
	st.add_theme_font_size_override("font_size", 26)
	st.add_theme_color_override("font_color", Color(0.0, 0.4, 0.1))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_esc_set.add_child(st)
	var gm := CheckButton.new()
	gm.text = "Play music during game"
	gm.button_pressed = Sfx.game_music
	gm.focus_mode = Control.FOCUS_NONE
	gm.add_theme_font_size_override("font_size", 18)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		gm.add_theme_color_override(c, Color.BLACK)
	gm.toggled.connect(func(on):
		Sfx.game_music = on
		Sfx.save_settings())
	_esc_set.add_child(gm)
	var r1 := _esc_slider("Game music volume", Sfx.game_music_volume, func(v): Sfx.game_music_volume = v)
	var r2 := _esc_slider("Effects volume", Sfx.sfx_volume, func(v): Sfx.sfx_volume = v)
	_esc_set.add_child(r1)
	_esc_set.add_child(r2)
	var back := Button.new()
	back.text = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_size_override("font_size", 26)
	back.add_theme_color_override("font_color", Color.BLACK)
	back.add_theme_color_override("font_hover_color", Color(0.55, 0.0, 0.0))
	for s in ["normal", "hover", "pressed"]:
		back.add_theme_stylebox_override(s, StyleBoxEmpty.new())
	back.pressed.connect(_esc_close_settings)
	_esc_set.add_child(back)
	_esc_items = [gm, r1, r2, back]


func _esc_slider(title: String, value: float, on_change: Callable) -> Control:
	var row := VBoxContainer.new()
	var lab := Label.new()
	lab.text = "%s: %d%%" % [title, roundi(value * 100.0)]
	lab.add_theme_font_size_override("font_size", 18)
	lab.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
	row.add_child(lab)
	var s := HSlider.new()
	s.max_value = 100.0
	s.step = 1.0
	s.value = value * 100.0
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(320, 36)
	s.value_changed.connect(func(v):
		on_change.call(v / 100.0)
		lab.text = "%s: %d%%" % [title, roundi(v)])
	s.drag_ended.connect(func(_c): Sfx.save_settings())
	row.add_child(s)
	return row


func _esc_open_settings() -> void:
	_esc_box.visible = false
	_esc_set.visible = true
	_esc_iselect(0)


func _esc_iselect(i: int) -> void:
	_esc_isel = i
	for k in _esc_items.size():
		var it: Control = _esc_items[k]
		var c := Color(0.55, 0.0, 0.0) if k == i else Color.BLACK
		if it is VBoxContainer:
			it.get_child(0).add_theme_color_override("font_color", c)
		else:
			it.add_theme_color_override("font_color", c)
			it.add_theme_color_override("font_hover_color", c)
			it.add_theme_color_override("font_pressed_color", c)


func _esc_settings_key(key: int) -> void:
	var n := _esc_items.size()
	var it: Control = _esc_items[_esc_isel]
	match key:
		KEY_ESCAPE:
			_esc_close_settings()
		KEY_W, KEY_UP:
			_esc_iselect((_esc_isel - 1 + n) % n)
		KEY_S, KEY_DOWN:
			_esc_iselect((_esc_isel + 1) % n)
		KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT:
			if it is VBoxContainer:
				var s: HSlider = it.get_child(1)
				s.value += -5.0 if key == KEY_A or key == KEY_LEFT else 5.0
				Sfx.save_settings()
			elif it is CheckButton:
				it.button_pressed = key == KEY_D or key == KEY_RIGHT
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if it is CheckButton:
				it.button_pressed = not it.button_pressed
			elif it is Button:
				it.pressed.emit()

func _esc_close_settings() -> void:
	_esc_set.visible = false
	_esc_box.visible = true


func _esc_select(i: int) -> void:
	_esc_sel = i
	for k in _esc_btns.size():
		_esc_btns[k].add_theme_color_override("font_color", Color(0.55, 0.0, 0.0) if k == i else Color.BLACK)


func _esc_open() -> void:
	_esc_close_settings()
	_esc.visible = true
	_esc_select(0)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _esc_close() -> void:
	_esc.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


var _leaving := false


func _esc_to_menu() -> void:
	if _leaving:
		return
	_leaving = true
	level.save_best()
	_esc.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().reload_current_scene.call_deferred()


func _esc_quit() -> void:
	if _leaving:
		return
	_leaving = true
	level.save_best()
	get_tree().quit()


func _input(event: InputEvent) -> void:
	if _leaving:
		get_viewport().set_input_as_handled()
		return
	if not _esc.visible or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if _esc_set.visible:
		_esc_settings_key(event.keycode)
		get_viewport().set_input_as_handled()
		return
	var n := _esc_btns.size()
	match event.keycode:
		KEY_ESCAPE:
			_esc_close()
		KEY_W, KEY_UP:
			_esc_select((_esc_sel - 1 + n) % n)
		KEY_S, KEY_DOWN:
			_esc_select((_esc_sel + 1) % n)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			_esc_btns[_esc_sel].pressed.emit()
		_:
			pass
	get_viewport().set_input_as_handled()

func _draw_line_ornament(l: Control) -> void:
	# 9 px: czarna belka z rzędem białych rombów pośrodku i cienkimi białymi kreskami
	var w := l.size.x
	l.draw_rect(Rect2(0, 1, w, 1), Color.WHITE)
	l.draw_rect(Rect2(0, 7, w, 1), Color.WHITE)
	var x := 8.0
	while x < w:
		l.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, 4.5), Vector2(x, 0.5), Vector2(x + 4, 4.5), Vector2(x, 8.5)]), Color.WHITE)
		x += 24.0


func _process(_delta: float) -> void:
	var rest: float = player.BLEED_TIME - player.bleed_t
	_bleed.text = "Bleeding out: %d s" % ceili(rest) if (player.bleed_t > 0.0 and rest <= 30.0 and not player.dead) else ""
	if _bleed.text == "" and player.boots_t > 0.0 and not player.dead:
		_bleed.text = "Thermal boots: %d s" % ceili(player.boots_t)
	if player.shield_hits > 0 and not player.dead:
		_bleed.text += ("   " if _bleed.text != "" else "") + "Shield: %d" % player.shield_hits
	if player.mines > 0 and not player.dead:
		_bleed.text += ("   " if _bleed.text != "" else "") + "Mines: %d  [E]" % player.mines
	var left := get_tree().get_nodes_in_group("enemies").filter(func(e): return not e.is_queued_for_deletion()).size()
	var combo_text := ("x%d" % mini(level.combo, 5)) if level.combo > 1 else ""
	var vals := ["Wave %d" % level.wave, "Wins: %d" % level.wins, player.weapon_name(), "Ammo: %d/%d" % [player.weapon_ammo(), player.weapon_reserve()], "Grenades: %d" % player.grenades + ("  Smoke(G): %d" % player.smoke_grenades if player.smoke_grenades > 0 else ""), "HP: %d / %d" % [ceili(player.hp), ceili(player.max_hp)], "XP: %d" % player.xp, "Score: %d %s" % [level.score, combo_text], "Enemies: %d" % left]
	for k in _cells.size():
		_cells[k].text = vals[k]
	for ic in _icons:
		ic.queue_redraw()
	_marks.queue_redraw()
	_center.add_theme_font_size_override("font_size", 26)
	_dim.visible = player.dead
	if player.dead:
		_center.text = "GAME OVER\nWave %d   Kills: %d   Score: %d\nBest score: %d\nR - restart" % [level.wave, level.kills, level.score, maxi(level.best_score(), level.score)]
		_center.add_theme_color_override("font_color", Color(0.8, 0.0, 0.0))
	elif level.countdown > 0.0:
		_center.text = "Wave %d cleared!\nNext in %d s" % [level.wave, ceili(level.countdown)] + (("\n" + level.event_text) if level.event_time > 0.0 else "")
		_center.add_theme_color_override("font_color", Color(0.0, 0.4, 0.1))
	elif level.event_time > 0.0:
		_center.text = level.event_text
		_center.add_theme_color_override("font_color", Color(0.0, 0.4, 0.1))
	elif get_tree().paused:
		_center.text = "PAUSE"
		_center.add_theme_color_override("font_color", Color(0.0, 0.4, 0.1))
	else:
		_center.text = ""
	_panel.visible = _center.text != "" and not _esc.visible
	if _panel.visible and player.dead != _placed_center:
		_placed_center = player.dead
		_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH if _placed_center else Control.GROW_DIRECTION_BEGIN
		_panel.grow_vertical = Control.GROW_DIRECTION_BOTH if _placed_center else Control.GROW_DIRECTION_END
		if _placed_center:
			_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		else:
			_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			_panel.offset_right = -16.0
			_panel.offset_top = 64.0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	if not level.started:
		return
	if event.keycode == KEY_ESCAPE:
		_esc_open()
	elif event.keycode == KEY_SPACE and not player.dead:
		get_tree().paused = not get_tree().paused
	elif event.keycode == KEY_R and player.dead:
		get_tree().paused = false
		Engine.set_meta("skip_menu", true)
		get_tree().reload_current_scene()
