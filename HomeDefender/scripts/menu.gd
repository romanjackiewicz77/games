extends CanvasLayer

const Sfx := preload("res://scripts/sfx.gd")

const GREEN := Color(0.2, 0.75, 0.3)
const CONTROLS := "WASD  -  move\nMouse  -  aim, left click - shoot\nRight click  -  throw grenade (3 s fuse)\nShift  -  run      Ctrl  -  crouch\nF  -  silent knife kill (from behind)\n1 / 2 / mouse wheel  -  switch weapon\nSpace  -  pause      R  -  reload (restart after death)\n\nSurvive the waves. A single hit kills."

var level: Node
var _main: VBoxContainer
var _help: VBoxContainer
var _settings: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	Sfx.start_music()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := TextureRect.new()
	bg.texture = load(level.plan_path)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.25, 0.25, 0.3)
	add_child(bg)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)
	box.add_child(_label("HOME DEFENDER", 72, Color(1, 1, 1)))
	box.add_child(_label("v2.0", 22, GREEN))
	box.add_child(_spacer(20))
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 12)
	box.add_child(_main)
	_main.add_child(_button("START", _start))
	_main.add_child(_button("SETTINGS", _toggle_settings))
	_main.add_child(_button("CONTROLS", _toggle_help))
	_main.add_child(_button("QUIT", func(): get_tree().quit()))
	_main.add_child(_spacer(10))
	_main.add_child(_label("Best score: %d" % level.best_score(), 22, Color(0.85, 0.85, 0.85)))
	_help = VBoxContainer.new()
	_help.visible = false
	_help.add_theme_constant_override("separation", 14)
	box.add_child(_help)
	_help.add_child(_label(CONTROLS, 22, Color(0.9, 0.9, 0.9)))
	_help.add_child(_button("BACK", _toggle_help))
	_settings = VBoxContainer.new()
	_settings.visible = false
	_settings.add_theme_constant_override("separation", 16)
	box.add_child(_settings)
	_settings.add_child(_label("SETTINGS", 34, Color(1, 1, 1)))
	_settings.add_child(_slider("Music volume", Sfx.music_volume, func(v):
		Sfx.music_volume = v
		Sfx.apply_music_volume(), false))
	var gm := CheckButton.new()
	gm.text = "Play music during game"
	gm.button_pressed = Sfx.game_music
	gm.focus_mode = Control.FOCUS_NONE
	gm.add_theme_font_size_override("font_size", 22)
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
	box.add_child(_label("Press ENTER to start", 16, Color(0.6, 0.6, 0.6)))


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	b.custom_minimum_size = Vector2(320, 54)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 26)
	var colors := {"normal": Color(0.08, 0.1, 0.09, 0.85), "hover": Color(0.1, 0.35, 0.15, 0.95), "pressed": Color(0.05, 0.2, 0.08)}
	for state in colors:
		var sb := StyleBoxFlat.new()
		sb.bg_color = colors[state]
		sb.border_color = GREEN
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override(state, sb)
	b.pressed.connect(action)
	return b


func _slider(title: String, value: float, on_change: Callable, preview: bool) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var lab := _label("%s: %d%%" % [title, roundi(value * 100.0)], 22, Color(0.9, 0.9, 0.9))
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
	Sfx.save_settings()


func _toggle_help() -> void:
	_help.visible = not _help.visible
	_main.visible = not _help.visible


func _start() -> void:
	level.started = true
	Sfx.enter_game()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_start()
