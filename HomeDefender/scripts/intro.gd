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
const GAP := 1.5

var _label: Label
var _big_row: HBoxContainer
var _slide: Control
var _idx := 0
var _leaving := false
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
	_slide = Control.new()
	_slide.set_anchors_preset(Control.PRESET_FULL_RECT)
	_slide.modulate.a = 0.0
	add_child(_slide)
	_slide.add_child(_label)
	_big_row = HBoxContainer.new()
	_big_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_big_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_big_row.add_theme_constant_override("separation", 30)
	_big_row.visible = false
	_slide.add_child(_big_row)
	var icon := TextureRect.new()
	icon.texture = preload("res://items/shotgun.png")
	icon.custom_minimum_size = Vector2(65, 65)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_big_row.add_child(icon)
	var big := Label.new()
	big.text = SLIDES[BIG_SLIDE]
	big.add_theme_font_override("font", FONT)
	big.add_theme_font_size_override("font_size", 110)
	big.add_theme_color_override("font_color", Color.BLACK)
	_big_row.add_child(big)
	var hint := Label.new()
	hint.text = "Press space to continue"
	hint.anchor_left = 0.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_top = -60.0
	hint.offset_bottom = -20.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_override("font", FONT)
	hint.add_theme_font_size_override("font_size", 22)
	hint.add_theme_color_override("font_color", Color(0.35, 0.35, 0.35))
	_slide.add_child(hint)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(2.0, true, false, true).timeout
	if not _done:
		_show(0)



func _show(i: int) -> void:
	_idx = i
	_leaving = false
	if i >= SLIDES.size():
		_finish()
		return
	_label.text = SLIDES[i]
	_label.visible = i != BIG_SLIDE
	_big_row.visible = i == BIG_SLIDE
	_label.add_theme_font_size_override("font_size", 44)
	if i == MUSIC_SLIDE:
		Sfx.start_music()
	_tween = create_tween()
	_tween.tween_property(_slide, "modulate:a", 1.0, FADE)
	if i == BIG_SLIDE:
		return
	_tween.tween_interval(HOLD + (2.0 if i == 4 else 0.0) + (3.0 if i == 0 else 0.0))
	_tween.tween_callback(_leave)


func _leave(fade := FADE) -> void:
	_leaving = true
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(_slide, "modulate:a", 0.0, fade)
	_tween.tween_interval(GAP)
	_tween.tween_callback(func(): _show(_idx + 1))


func _unhandled_input(event: InputEvent) -> void:
	if _done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_SPACE:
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
