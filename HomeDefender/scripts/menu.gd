extends CanvasLayer

const Sfx := preload("res://scripts/sfx.gd")

const GREEN := Color(0.2, 0.75, 0.3)
const FONT := preload("res://fonts/kristen.ttf")
const MENU_DB := -3.74  # głośność -35%
const BLOOD := Color(0.6, 0.02, 0.04)
const CONTROLS := "WASD  -  move\nMouse  -  aim, left click - shoot\nRight click  -  throw grenade (3 s fuse)\nShift  -  run      Ctrl  -  crouch\nF  -  silent knife kill (from behind)\n1 / 2 / mouse wheel  -  switch weapon\nSpace  -  pause      R  -  reload (restart after death)\n\nSurvive the waves. A single hit kills."

var level: Node
var _main: VBoxContainer
var _help: VBoxContainer
var _settings: VBoxContainer
var _back_s: Button
var _gm: CheckButton
var _gvol: Control
var _pointer: TextureRect
var _sel := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	Sfx.start_music()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var th := Theme.new()
	th.default_font = FONT
	th.default_font_size = 18
	root.theme = th
	add_child(root)
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_left = 40.0
	box.offset_bottom = -30.0
	root.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	var gun := TextureRect.new()
	gun.texture = load("res://items/shotgun.png")
	gun.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gun.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gun.custom_minimum_size = Vector2(31, 31)
	gun.modulate = Color.BLACK
	head.add_child(gun)
	gun.add_child(_muzzle_smoke(Vector2(27.0, 4.0)))
	head.add_child(_label("Home Defender", 48, Color.BLACK))
	box.add_child(head)
	var body := MarginContainer.new()
	body.add_theme_constant_override("margin_left", 40)
	box.add_child(body)
	var inner := VBoxContainer.new()
	body.add_child(inner)
	box = inner
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 12)
	box.add_child(_main)
	_main.add_child(_button("START", _start))
	_main.add_child(_button("SETTINGS", _toggle_settings))
	_main.add_child(_button("CONTROLS", _toggle_help))
	_main.add_child(_button("QUIT", func(): get_tree().quit()))
	_main.add_child(_spacer(10))
	_main.add_child(_label("Best score: %d" % level.best_score(), 18, Color(0.2, 0.2, 0.2)))
	_help = VBoxContainer.new()
	_help.visible = false
	_help.add_theme_constant_override("separation", 14)
	box.add_child(_help)
	_help.add_child(_label(CONTROLS, 18, Color(0.1, 0.1, 0.1)))
	_help.add_child(_button("BACK", _toggle_help))
	_settings = VBoxContainer.new()
	_settings.visible = false
	_settings.add_theme_constant_override("separation", 16)
	box.add_child(_settings)
	_settings.add_child(_label("SETTINGS", 27, Color.BLACK))
	_settings.add_child(_slider("Music volume", Sfx.music_volume, func(v):
		Sfx.music_volume = v
		Sfx.apply_music_volume(), false))
	var gm := CheckButton.new()
	gm.text = "Play music during game"
	gm.button_pressed = Sfx.game_music
	gm.focus_mode = Control.FOCUS_NONE
	gm.add_theme_font_size_override("font_size", 18)
	gm.add_theme_color_override("font_color", Color.BLACK)
	gm.add_theme_color_override("font_hover_color", Color.BLACK)
	gm.add_theme_color_override("font_pressed_color", Color.BLACK)
	_settings.add_child(gm)
	var gvol := _slider("Game music volume", Sfx.game_music_volume, func(v): Sfx.game_music_volume = v, false)
	gvol.visible = Sfx.game_music
	gm.toggled.connect(func(on):
		Sfx.game_music = on
		gvol.visible = on
		Sfx.save_settings())
	_settings.add_child(gvol)
	_settings.add_child(_slider("Effects volume", Sfx.sfx_volume, func(v): Sfx.sfx_volume = v, true))
	_settings.add_child(_button("BACK", _toggle_settings))
	_back_s = _settings.get_child(_settings.get_child_count() - 1)
	_gm = gm
	_gvol = gvol
	_pointer = TextureRect.new()
	_pointer.texture = load("res://items/pistol.png")
	_pointer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pointer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pointer.custom_minimum_size = Vector2(34, 24)
	_pointer.size = Vector2(34, 24)
	_pointer.modulate = Color.BLACK
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_pointer)
	box.add_child(_label("W/S or arrows - move    Enter / Space - select    Esc - back", 13, Color(0.45, 0.45, 0.45)))


func _items() -> Array:
	if _help.visible:
		return [_help.get_child(1)]
	if _settings.visible:
		var l: Array = [_settings.get_child(1), _gm]
		if _gvol.visible:
			l.append(_gvol)
		l.append(_settings.get_child(4))
		l.append(_back_s)
		return l
	return [_main.get_child(0), _main.get_child(1), _main.get_child(2), _main.get_child(3)]


func _process(_d: float) -> void:
	var items := _items()
	_sel = clampi(_sel, 0, items.size() - 1)
	var r: Rect2 = (items[_sel] as Control).get_global_rect()
	for i in items.size():
		_tint(items[i], BLOOD if i == _sel else Color.BLACK)
	_pointer.position = Vector2(r.position.x - 42.0, r.position.y + minf(r.size.y, 34.0) * 0.5 - 12.0)


func _tint(it: Control, col: Color) -> void:
	if it is VBoxContainer:
		it.get_child(0).add_theme_color_override("font_color", col)
	else:
		for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			it.add_theme_color_override(n, col)


func _activate() -> void:
	var it: Control = _items()[_sel]
	if it is CheckButton:
		it.button_pressed = not it.button_pressed
		Sfx.play("shot", MENU_DB)
	elif it is Button:
		it.pressed.emit()


func _adjust(step: float) -> void:
	var it: Control = _items()[_sel]
	if it is VBoxContainer:
		var s := it.get_child(1) as HSlider
		s.value = clampf(s.value + step, 0.0, 100.0)
		Sfx.save_settings()


func _muzzle_smoke(pos: Vector2) -> CPUParticles2D:
	var tex := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var p := CPUParticles2D.new()
	p.position = pos
	p.texture = tex
	p.amount = 30
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.direction = Vector2(0.2, -1.0)
	p.spread = 7.0
	p.gravity = Vector2(2.0, -3.0)
	p.initial_velocity_min = 7.0
	p.initial_velocity_max = 13.0
	p.damping_min = 0.2
	p.damping_max = 0.6
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -25.0
	p.angular_velocity_max = 25.0
	p.scale_amount_min = 0.1
	p.scale_amount_max = 0.18
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.4))
	sc.add_point(Vector2(1.0, 1.9))
	p.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.25, 0.25, 0.27, 0.6))
	ramp.add_point(0.1, Color(0.3, 0.3, 0.32, 0.55))
	ramp.add_point(0.65, Color(0.5, 0.5, 0.52, 0.25))
	ramp.set_color(ramp.get_point_count() - 1, Color(0.7, 0.7, 0.72, 0.0))
	p.color_ramp = ramp
	p.speed_scale = 0.5
	p.emitting = true
	return p


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(220, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color.BLACK)
	b.add_theme_color_override("font_hover_color", Color(0.55, 0.0, 0.0))
	b.add_theme_color_override("font_pressed_color", Color(0.55, 0.0, 0.0))
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(func():
		Sfx.play("shot", MENU_DB)
		action.call())
	b.mouse_entered.connect(func():
		var i := _items().find(b)
		if i >= 0:
			_sel = i)
	return b

func _slider(title: String, value: float, on_change: Callable, preview: bool) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var lab := _label("%s: %d%%" % [title, roundi(value * 100.0)], 18, Color(0.1, 0.1, 0.1))
	row.add_child(lab)
	var s := HSlider.new()
	s.min_value = 0.0
	s.max_value = 100.0
	s.step = 1.0
	s.value = value * 100.0
	s.focus_mode = Control.FOCUS_NONE
	s.custom_minimum_size = Vector2(320, 28)
	s.value_changed.connect(func(v):
		on_change.call(v / 100.0)
		lab.text = "%s: %d%%" % [title, roundi(v)])
	s.drag_ended.connect(func(_changed):
		Sfx.save_settings()
		if preview:
			Sfx.play("pick%d" % randi_range(1, 3)))
	row.add_child(s)
	return row


func _toggle_settings() -> void:
	_settings.visible = not _settings.visible
	_main.visible = not _settings.visible
	_sel = 0
	Sfx.save_settings()


func _toggle_help() -> void:
	_help.visible = not _help.visible
	_main.visible = not _help.visible
	_sel = 0


func _start() -> void:
	level.started = true
	Sfx.enter_game()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		Sfx.play("reload", MENU_DB)
		if _settings.visible:
			_toggle_settings()
		elif _help.visible:
			_toggle_help()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var n := _items().size()
		match event.keycode:
			KEY_W, KEY_UP:
				_sel = (_sel - 1 + n) % n
			KEY_S, KEY_DOWN:
				_sel = (_sel + 1) % n
			KEY_A, KEY_LEFT:
				_adjust(-5.0)
			KEY_D, KEY_RIGHT:
				_adjust(5.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_activate()
			_:
				return
		get_viewport().set_input_as_handled()
