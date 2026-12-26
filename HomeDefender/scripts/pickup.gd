extends Node2D
## Przedmiot na mapie: znika po podniesieniu (podejście do niego).
## Typy: ammo (+4), medkit, shotgun, silencer.

const PICK_DIST := 26.0
const SHOTGUN_ICON := preload("res://items/shotgun.png")
const GRENADE_ICON := preload("res://items/granat.png")
const SHELLS_ICON := preload("res://items/naboje.png")
const MEDKIT_ICON := preload("res://items/apteczka.png")
const AMMO_ICON := preload("res://items/ammo.png")
const BOOTS_ICON := preload("res://items/boots.png")
const MINE_ICON := preload("res://items/mine.png")
const SHIELD_ICON := preload("res://items/shield.png")
const UZI_MAG_ICON := preload("res://items/uzi-magazine.png")

var type := "ammo"
var player: Node2D
var _t := 0.0
var fly_to := Vector2.INF  # cel wylotu po łuku (drop z przeciwnika)
var _from := Vector2.ZERO
var _fly := 0.0
const FLY_TIME := 0.35


func _ready() -> void:
	var l := get_parent()
	if "fx_scale" in l:
		scale = Vector2.ONE * l.fx_scale * l.pick_mult


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if fly_to != Vector2.INF:
		if _fly == 0.0:
			_from = position
		_fly += delta
		var k := minf(_fly / FLY_TIME, 1.0)
		position = _from.lerp(fly_to, k)
		if k < 1.0:
			return
		fly_to = Vector2.INF
	if player.dead or position.distance_to(player.position) > PICK_DIST:
		return
	if type == "medkit" and player.hp >= player.max_hp:
		return
	player.pickup(type)
	queue_free()


func _draw() -> void:
	if fly_to != Vector2.INF and _fly > 0.0:
		draw_set_transform(Vector2(0, -sin(minf(_fly / FLY_TIME, 1.0) * PI) * 22.0))
	var pulse := 0.5 + 0.5 * sin(_t * 4.0)
	draw_arc(Vector2.ZERO, 17.0 + 2.0 * pulse, 0.0, TAU, 24, Color(1.0, 0.9, 0.2, 0.4 + 0.4 * pulse), 2.0)
	var label := ""
	match type:
		"ammo":
			draw_texture_rect(AMMO_ICON, Rect2(-9.1, -9.1, 18.2, 18.2), false)
			label = "+2"
		"medkit":
			draw_texture_rect(MEDKIT_ICON, Rect2(-14, -14, 28, 28), false)
			label = "HP"
		"shotgun":
			draw_texture_rect(SHOTGUN_ICON, Rect2(-16, -16, 32, 32), false)
			label = "2"
		"grenade":
			draw_texture_rect(GRENADE_ICON, Rect2(-13, -13, 26, 26), false)
			label = "+1"
		"smoke":
			draw_texture_rect(GRENADE_ICON, Rect2(-13, -13, 26, 26), false, Color(0.4, 1.0, 0.4))
			label = "G +1"
		"shells":
			draw_texture_rect(SHELLS_ICON, Rect2(-14, -14, 28, 28), false)
			label = "+2"
		"mine":
			draw_texture_rect(MINE_ICON, Rect2(-14, -14, 28, 28), false)
			label = "+1"
		"uzi_mag":
			draw_texture_rect(UZI_MAG_ICON, Rect2(-14, -14, 28, 28), false)
			label = "+30"
		"shield":
			draw_texture_rect(SHIELD_ICON, Rect2(-14, -14, 28, 28), false)
			label = "+2"
		"silencer":
			draw_rect(Rect2(-10, -4, 20, 8), Color(0.35, 0.35, 0.4))
			draw_rect(Rect2(-12, -2, 3, 4), Color(0.6, 0.6, 0.65))
			label = "SIL"
		"boots":
			draw_texture_rect(BOOTS_ICON, Rect2(-14, -14, 28, 28), false)
			label = "+30s"
	if get_local_mouse_position().length() < 20.0:
		_draw_name()
	if label != "":
		draw_string(ThemeDB.fallback_font, Vector2(-12, 28), label, HORIZONTAL_ALIGNMENT_CENTER, 24, 12, Color(1, 1, 1))

const NAMES := {"ammo": "Ammo (+2)", "medkit": "Medkit", "shotgun": "Shotgun",
	"grenade": "Grenade", "smoke": "Smoke grenade (G)", "shells": "Shotgun shells", "silencer": "Silencer", "boots": "Thermal insulation boots", "mine": "Invisible mine", "shield": "Shield", "uzi_mag": "Uzi magazine (+30)"}


func _draw_name() -> void:
	var font := ThemeDB.fallback_font
	var text: String = NAMES.get(type, type)
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
	var rect := Rect2(Vector2(-size.x * 0.5 - 8.0, -52.0 - size.y), size + Vector2(16.0, 10.0))
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.95)
	box.border_color = Color(0.1, 0.1, 0.1)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	draw_style_box(box, rect)
	draw_colored_polygon(PackedVector2Array([
		Vector2(-7, rect.end.y - 1.0), Vector2(7, rect.end.y - 1.0), Vector2(0, rect.end.y + 9.0)]), Color(1, 1, 1, 0.95))
	draw_string(font, rect.position + Vector2(8.0, size.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.05, 0.05, 0.05))
