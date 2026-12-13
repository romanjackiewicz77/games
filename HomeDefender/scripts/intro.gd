extends CanvasLayer
## Intro przed menu głównym: białe slajdy z czarnym tekstem, przejścia przez wygaszenie do bieli.

signal finished

const FONT := preload("res://fonts/kristen.ttf")
const Sfx := preload("res://scripts/sfx.gd")
const SLIDES := [
	"Games from Nowhere Studio presents",
	"There are people like that in the world...",
	"...those who watch, spy, calculate, and plan...",
	"...but they do it the wrong way, for their own benefit at the expense of others.",
	"and for those purposes, they might set their sights on your house",
	"So you'll be the one to show them that you are ...",
	"Home Defender",
]
const MUSIC_SLIDE := 5
const BIG_SLIDE := 6
const FADE := 1.0
const HOLD := 2.6

var _label: Label
var _tween: Tween
var _done := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 100
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER)
	_label.anchor_left = 0.1
	_label.anchor_right = 0.9
	_label.anchor_top = 0.0
	_label.anchor_bottom = 1.0
	_label.offset_left = 0.0
	_label.offset_right = 0.0
	_label.offset_top = 0.0
	_label.offset_bottom = 0.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_override("font", FONT)
	_label.add_theme_font_size_override("font_size", 44)
	_label.add_theme_color_override("font_color", Color.BLACK)
	_label.modulate.a = 0.0
	add_child(_label)
	_tween = create_tween()
	for i in SLIDES.size():
		var s: String = SLIDES[i]
		_tween.tween_callback(func():
			_label.text = s
			_label.add_theme_font_size_override("font_size", 110 if i == BIG_SLIDE else 44)
			if i == MUSIC_SLIDE:
				Sfx.start_music())
		_tween.tween_property(_label, "modulate:a", 1.0, FADE)
		_tween.tween_interval(HOLD)
		_tween.tween_property(_label, "modulate:a", 0.0, FADE)
	_tween.tween_interval(0.4)
	_tween.tween_callback(_finish)


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_finish()
		get_viewport().set_input_as_handled()


func _finish() -> void:
	if _done:
		return
	_done = true
	if _tween:
		_tween.kill()
	finished.emit()
	queue_free()
