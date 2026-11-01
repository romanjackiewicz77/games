extends CanvasLayer

var level: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var label := Label.new()
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 32)
	label.text = "HOME DEFENDER v2.0\n\nNajlepszy wynik: %d\n\nWASD - ruch, mysz - celowanie/strzał, F - nóż (z tyłu)\nG - granat, 1-3 - broń, Spacja - pauza\n\nENTER lub klik - START" % level.best_score()
	add_child(label)


func _unhandled_input(event: InputEvent) -> void:
	var go: bool = event is InputEventMouseButton and event.pressed
	if event is InputEventKey and event.pressed and event.keycode in [KEY_ENTER, KEY_KP_ENTER]:
		go = true
	if go:
		level.started = true
		get_tree().paused = false
		get_viewport().set_input_as_handled()
		queue_free()
