extends CanvasLayer

const Sfx := preload("res://scripts/sfx.gd")

const GREEN := Color(0.2, 0.75, 0.3)
const CONTROLS := "WASD  -  move\nMouse  -  aim, left click - shoot\nRight click  -  throw grenade (3 s fuse)\nShift  -  run      Ctrl  -  crouch\nF  -  silent knife kill (from behind)\n1 / 2 / mouse wheel  -  switch weapon\nSpace  -  pause      R  -  reload (restart after death)\n\nSurvive the waves. A single hit kills."

var level: Node
var _main: VBoxContainer
var _help: VBoxContainer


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


func _toggle_help() -> void:
	_help.visible = not _help.visible
	_main.visible = not _help.visible


func _start() -> void:
	level.started = true
	Sfx.stop_music()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		_start()
