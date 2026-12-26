extends CanvasLayer
## Okno nagrody po odblokowaniu: pauzuje grę do wciśnięcia dowolnego przycisku.

const FONT := preload("res://fonts/kristen.ttf")

var icon_path := ""
var title := ""
var _t0 := 0


func _ready() -> void:
	layer = 95
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t0 = Time.get_ticks_msec()
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	dim.add_child(box)
	box.add_child(_label("NEW ITEM UNLOCKED!", 44, Color(1.0, 0.85, 0.2)))
	var icon := TextureRect.new()
	icon.texture = load(icon_path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(160, 160)
	box.add_child(icon)
	box.add_child(_label(title, 32, Color.WHITE))
	var press := _label("Press any button to continue", 24, Color(0.75, 0.75, 0.75))
	box.add_child(press)
	var tw := create_tween().set_loops()
	tw.tween_property(press, "modulate:a", 0.35, 0.7)
	tw.tween_property(press, "modulate:a", 1.0, 0.7)
	get_tree().paused = true


func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) \
			or (event is InputEventMouseButton and event.pressed) \
			or (event is InputEventJoypadButton and event.pressed)
	if not pressed:
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _t0 < 600:
		return
	get_tree().paused = false
	queue_free()
