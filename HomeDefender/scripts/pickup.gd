extends Node2D
## Przedmiot na mapie: znika po podniesieniu (podejście do niego).
## Typy: mag (+4), mag2 (+2, drop po zabitym), medkit, shotgun, silencer.

const PICK_DIST := 26.0

var type := "mag"
var player: Node2D
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if player.dead or position.distance_to(player.position) > PICK_DIST:
		return
	if type == "medkit" and player.hp >= player.max_hp:
		return
	player.pickup(type)
	queue_free()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_arc(Vector2.ZERO, 17.0 + 2.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.9, 0.2, 0.4 + 0.4 * pulse), 2.0)
	var label := ""
	match type:
		"mag", "mag2":
			var s := 1.0 if type == "mag" else 0.7
			draw_rect(Rect2(Vector2(-6, -9) * s, Vector2(12, 18) * s), Color(0.25, 0.25, 0.3))
			draw_rect(Rect2(Vector2(-4, -11) * s, Vector2(8, 4) * s), Color(0.9, 0.75, 0.2))
			label = "+4" if type == "mag" else "+2"
		"medkit":
			draw_rect(Rect2(-11, -8, 22, 16), Color.WHITE)
			draw_rect(Rect2(-9, -2, 18, 4), Color(0.85, 0.1, 0.1))
			draw_rect(Rect2(-2, -6, 4, 12), Color(0.85, 0.1, 0.1))
			label = "HP"
		"shotgun":
			draw_line(Vector2(-12, 0), Vector2(12, 0), Color(0.6, 0.6, 0.65), 3.0)
			draw_line(Vector2(-12, 3), Vector2(-3, 3), Color(0.5, 0.3, 0.1), 5.0)
			label = "2"
		"silencer":
			draw_rect(Rect2(-10, -4, 20, 8), Color(0.35, 0.35, 0.4))
			draw_rect(Rect2(-12, -2, 3, 4), Color(0.6, 0.6, 0.65))
			label = "SIL"
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-12, 28), label, HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(1, 1, 1))
