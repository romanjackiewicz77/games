extends CanvasLayer

const Sfx := preload("res://scripts/sfx.gd")

const GREEN := Color(0.2, 0.75, 0.3)
const FONT := preload("res://fonts/kristen.ttf")
const MENU_DB := -3.74  # głośność -35%
const BLOOD := Color(0.6, 0.02, 0.04)
const MAPS := ["Family Apartment", "Luxury Villa", "Modern House", "Terrace House", "Capsule Hotel", "Camper Camp"]  # lista dostępnych map
const MAP_BUILDINGS := ["res://maps/images/family_apartment_01.png", "res://maps/images/villa_apartment_01.png", "", "", "", ""]  # obraz budynku na podglądzie (pusty = brak)
const MAP_PLANS := ["res://maps/game_map_01.png", "res://maps/game_map_02.png", "res://maps/game_map_03.png", "res://maps/game_map_04.png", "res://maps/game_map_05.png", "res://maps/game_map_06.png"]  # plan do podglądu, w tej samej kolejności co MAPS
const MAP_DESCS := [
	"Defend the family apartment against waves of intruders. They enter through the red entrances and search the rooms. A single hit kills, and without a medkit you bleed out after 45 s. Ammo is scarce, so use the knife from behind, smoke grenades and cover.",
	"A large villa with a pool terrace and a three-car garage. Intruders break in from the garden, the garage side and the pool terrace, and there are many doors and long sight lines. A single hit kills, and without a medkit you bleed out after 45 s. Hold the central hall and use the furniture as cover.",
	"A modern single-storey house with a kitchen, a terrace, bedrooms and a central living room. Intruders enter from several sides, and the open hallways give long sight lines. A single hit kills, and without a medkit you bleed out after 45 s. Watch the doorways and use the walls and furniture as cover.",
	"A symmetrical house with a terrace, a large central living room and bedrooms on every side. Intruders sneak in through the garden and the front entrance, and the open centre offers little cover. A single hit kills, and without a medkit you bleed out after 45 s. Control the hall and use the doorways to your advantage.",
	"A capsule hotel with two sleeping halls, a lounge, a locker room, bathrooms and a lobby. Intruders come in through the main entrance and three side doors, and the narrow aisles between the capsules hide plenty of ambushes. A single hit kills, and without a medkit you bleed out after 45 s. Use the cross passages and the main corridor to stay mobile.",
	"A campsite at night with a camper, tents, a campfire, a toilet block and a reception hut. Intruders come in through four gates in the fence, and the trees, tents and vehicles are the only cover in the open. A single hit kills, and without a medkit you bleed out after 45 s. Keep moving, use the camper and the trees to break line of sight.",
]
var _map_best: Label
var _map_picked := false
var _map_sel := 0
var _preloaded := -1
var _map_desc: Label
var _reward: HBoxContainer
var _reward_lbl: Label
var _reward_icon: TextureRect
var _play: Button
var _count := 0.0
var _intro := 0.0
var _intro_t := 0.0
var _press: Label
var _intro_bg: ColorRect
var _quit_dlg: ColorRect
var _quit_sel := 1
var _quit_btns: Array = []
const INTROS := [
	"It's a quiet evening. Armed intruders are breaking into your home.\nProtect your family. Stay quiet, use cover and stay alive as long as you can.",
	"A big house, many rooms and plenty of places to hide.\nThe intruders are professionals. Use the shadows, listen carefully and defend your home.",
	"A modern house with wide hallways and a quiet garden.\nSomeone is coming in through the doors. Stay calm, watch the entrances and defend your home.",
	"A symmetrical house with a quiet terrace.\nSomeone is sneaking in from the garden and the front door. Stay calm, hold the central hall and defend your home.",
	"A quiet capsule hotel in the middle of the night.\nSomeone is slipping in through the lobby and the side doors. Stay low, use the narrow aisles and defend the guests.",
	"A quiet campsite in the middle of the night.\nSomeone is climbing through the gates in the fence. Stay low, use the trees and the camper for cover and defend the camp.",
]
var _count_shown := 0
var _count_snd: AudioStreamPlayer
var _count_db := 0.0
var _ric_t := 0.0
var _count_label: Label
const HOW := "GOAL\nEarn the Home Defender certificate: survive at least 10 waves on every map. Survive wave after wave of armed intruders. A single hit leaves you almost dead.\n\nWAVES\nClear a wave to get a short break (7 s), then the next one starts. Every wave is bigger. Finish 10 waves on a map to unlock its reward.\n\nWOUNDS\nIf a bullet hits you while you still have a shield you survive. Without one you are left almost dead and start bleeding out: you have 45 s to pick up a medkit.\n\nENEMIES\nThey hunt in groups, check rooms and call for help. A leader sends scouts to search; a scout may throw a grenade at you, even off a wall. Armored ones take 2 hits (the first one breaks their armor). Shotgunners are deadly up close, Hunters and Thermal ones see in the dark or heat. Observers fly a drone that spots you - it can't see you in shadow, and shooting the Observer brings it down. Every rebuilt drone is a red kamikaze that flies at you and blows up. Enemies hear your steps, may dodge shots and forget you once you move - but stand still too long and they come for you.\n\nWEAPONS\nPistol, shotgun (close range), grenade (right click, 3 s fuse), silent knife (F, from behind). Unlocked by rewards: boots, mines, shield, Uzi.\n\nDROPS\nFallen enemies drop ammo for the weapon they used (a Shotgunner leaves 2 shells), sometimes a grenade or a medkit, and rarely a silencer, boots, mines (+2), a shield or an Uzi magazine. Walk over items to pick them up.\n\nSee CONTROLS for the key list."
const CONTROLS := "WASD  -  move\nMouse  -  aim, left click - shoot\nRight click  -  throw grenade (3 s fuse)\nShift  -  run      Ctrl  -  crouch\nF  -  silent knife kill (from behind)\nE  -  place an invisible mine toward the cursor (map 1 reward)\nF next to a mine  -  pick it up again\nMines blow up on their own when an enemy comes close; with a group nearby they wait a moment for more enemies. Beware: the blast can hurt you too.\n1 | 2 | 3 (if UZI) | mouse wheel  -  switch weapon\nSpace  -  pause      R  -  reload (restart after death)\n\nSurvive the waves. A single hit leaves you almost dead - find a medkit within 45 s."

var level: Node
var _main: VBoxContainer
var _help: VBoxContainer
var _how: VBoxContainer
var _about: VBoxContainer
var _maps: VBoxContainer
var _preview: Control
var _bldg: TextureRect
var _map_title: Label
var _map_img: TextureRect
var _settings: VBoxContainer
var _back_s: Button
var _gm: CheckButton
var _gvol: Control
var _tracks: VBoxContainer
var _track_btns: Array = []
var _tr_prev: Button
var _tr_play: Button
var _tr_next: Button
var _tr_stop: Button
var _tr_vol: Control
var _tr_back: Button
var _tr_now: Label
var _tr_row: HBoxContainer
var _eq: Control
var _eq_levels := PackedFloat32Array()
const EQ_BARS := 32
var _pointer: TextureRect
var _sel := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 50
	Sfx.start_music()
	_map_sel = level.map_index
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
	var bg3d := Control.new()
	bg3d.set_script(load("res://scripts/menu_bg3d.gd"))
	bg3d.modulate.a = 0.3
	root.add_child(bg3d)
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
	head.add_child(_label("Home Defender", 48, Color.BLACK))
	head.add_child(_label("BETA v3.0", 20, Color(0.75, 0.0, 0.0)))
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
	_main.add_child(_button("MAPS", _toggle_maps))
	_main.add_child(_button("SETTINGS", _toggle_settings))
	_main.add_child(_button("HOW TO PLAY", _toggle_how))
	_main.add_child(_button("CONTROLS", _toggle_help))
	_main.add_child(_button("ABOUT", _toggle_about))
	_main.add_child(_button("SOUNDTRACK", _toggle_tracks))
	_main.add_child(_button("QUIT", func(): get_tree().quit()))
	_main.add_child(_spacer(10))
	_help = VBoxContainer.new()
	_help.visible = false
	_help.add_theme_constant_override("separation", 14)
	box.add_child(_help)
	_help.add_child(_label(CONTROLS, 13, Color(0.1, 0.1, 0.1)))
	_help.add_child(_button("BACK", _toggle_help))
	_how = VBoxContainer.new()
	_how.visible = false
	_how.add_theme_constant_override("separation", 14)
	box.add_child(_how)
	var how_lbl := _label(HOW, 15, Color(0.1, 0.1, 0.1))
	how_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how_lbl.custom_minimum_size.x = get_viewport().get_visible_rect().size.x - 240.0
	var how_scroll := ScrollContainer.new()
	how_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	how_scroll.custom_minimum_size.y = get_viewport().get_visible_rect().size.y - 280.0
	how_scroll.add_child(how_lbl)
	_how.add_child(how_scroll)
	_how.add_child(_button("BACK", _toggle_how))
	_about = VBoxContainer.new()
	_about.visible = false
	_about.add_theme_constant_override("separation", 14)
	box.add_child(_about)
	_about.add_child(_label("", 15, Color(0.1, 0.1, 0.1)))
	_about.add_child(_button("BACK", _toggle_about))
	_maps = VBoxContainer.new()
	_maps.visible = false
	_maps.add_theme_constant_override("separation", 14)
	box.add_child(_maps)
	_maps.add_child(_label("MAPS", 27, Color.BLACK))
	for mi in MAPS.size():
		_maps.add_child(_button(MAPS[mi], func():
			_map_picked = true
			_sel = MAPS.size()))
	_maps.add_child(_button("BACK", _toggle_maps))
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
	_tracks = VBoxContainer.new()
	_tracks.visible = false
	_tracks.add_theme_constant_override("separation", 12)
	box.add_child(_tracks)
	_tracks.add_child(_label("SOUNDTRACK", 27, Color.BLACK))
	var tlist := Sfx.tracks()
	for i in tlist.size():
		var idx := i
		var tb := _button("", func(): Sfx.play_track(idx))
		_track_btns.append(tb)
		_tracks.add_child(tb)
	if tlist.is_empty():
		_tracks.add_child(_label("No tracks found (put files in audio/music/)", 18, Color(0.3, 0.3, 0.3)))
	_tr_now = _label("", 18, Color(0.1, 0.1, 0.1))
	_tracks.add_child(_tr_now)
	var tr_gap := Control.new()
	tr_gap.custom_minimum_size = Vector2(0, 30)
	_tracks.add_child(tr_gap)
	_tr_prev = _icon_button("prev", func(): Sfx.next_track(-1))
	_tr_play = _icon_button("play", _tr_toggle)
	_tr_stop = _icon_button("stop", func(): Sfx.stop_track())
	_tr_next = _icon_button("next", func(): Sfx.next_track(1))
	_tr_row = HBoxContainer.new()
	_tr_row.add_theme_constant_override("separation", 10)
	for tbtn in [_tr_prev, _tr_play, _tr_stop, _tr_next]:
		_tr_row.add_child(tbtn)
	_tracks.add_child(_tr_row)
	_tr_vol = _slider("Soundtrack volume", Sfx.track_volume, func(v):
		Sfx.track_volume = v
		Sfx.apply_music_volume(), false)
	_tracks.add_child(_tr_vol)
	_tr_back = _button("BACK", _toggle_tracks)
	_tracks.add_child(_tr_back)
	_pointer = TextureRect.new()
	_pointer.texture = load("res://items/pistol.png")
	_pointer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pointer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_pointer.custom_minimum_size = Vector2(34, 24)
	_pointer.size = Vector2(34, 24)
	_pointer.modulate = Color.BLACK
	_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_pointer)
	_build_preview(root)
	_eq = Control.new()
	_eq.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_eq.offset_left = -187.0
	_eq.offset_top = -100.0
	_eq.offset_right = -50.0
	_eq.offset_bottom = -40.0
	_eq.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_eq.visible = false
	_eq.draw.connect(_draw_eq)
	root.add_child(_eq)
	_eq_levels.resize(EQ_BARS)
	box.add_child(_label("W/S or arrows - move    Enter / Space - select    Esc - back", 13, Color(0.45, 0.45, 0.45)))
	var credit := _label("Games from Nowhere Studio", 10, Color(0.8, 0.0, 0.0))
	credit.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credit.offset_left = -900.0
	credit.offset_right = -6.0
	credit.offset_top = -26.0
	credit.offset_bottom = -4.0
	root.add_child(credit)


func _build_preview(root: Control) -> void:
	_preview = Control.new()
	_preview.visible = false
	_preview.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_preview.offset_left = -690.0
	_preview.offset_right = -30.0
	_preview.offset_top = 80.0
	_preview.offset_bottom = 640.0
	root.add_child(_preview)
	_count_label = _label("", 22, BLOOD)
	_count_label.visible = false
	_count_label.size = Vector2(360, 34)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cb := StyleBoxFlat.new()
	cb.bg_color = Color(1, 1, 1, 0.92)
	cb.content_margin_left = 8
	cb.content_margin_right = 8
	_count_label.add_theme_stylebox_override("normal", cb)
	root.add_child(_count_label)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	col.custom_minimum_size = Vector2(660, 0)
	_preview.add_child(col)
	_map_title = _label("", 24, Color.BLACK)
	col.add_child(_map_title)
	_map_desc = _label("", 16, Color(0.25, 0.25, 0.25))
	_map_desc.custom_minimum_size = Vector2(660, 0)
	_map_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_map_desc)
	_reward = HBoxContainer.new()
	_reward.add_theme_constant_override("separation", 8)
	_reward_icon = TextureRect.new()
	var ricon := _reward_icon
	ricon.texture = load("res://items/boots.png")
	ricon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ricon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ricon.custom_minimum_size = Vector2(32, 32)
	_reward.add_child(ricon)
	_reward_lbl = _label("", 16, Color(0.1, 0.1, 0.1))
	_reward_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_reward.add_child(_reward_lbl)
	col.add_child(_reward)
	_map_img = TextureRect.new()
	_map_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_map_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_map_img.custom_minimum_size = Vector2(594, 393)
	col.add_child(_map_img)
	_map_best = _label("", 16, Color(0.2, 0.2, 0.2))
	col.add_child(_map_best)
	var frame := Panel.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0, 0, 0, 0)
	fs.set_border_width_all(2)
	fs.border_color = Color.BLACK
	frame.add_theme_stylebox_override("panel", fs)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_img.add_child(frame)
	_bldg = TextureRect.new()
	_bldg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bldg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bldg.anchor_left = 0.69
	_bldg.anchor_top = 0.018
	_bldg.anchor_right = 0.988
	_bldg.anchor_bottom = 0.422
	_bldg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_img.add_child(_bldg)
	var bframe := Panel.new()
	bframe.add_theme_stylebox_override("panel", fs)
	bframe.set_anchors_preset(Control.PRESET_FULL_RECT)
	bframe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bldg.add_child(bframe)
	var play := Button.new()
	play.text = "Play"
	play.focus_mode = Control.FOCUS_NONE
	play.size_flags_horizontal = Control.SIZE_SHRINK_END
	play.add_theme_font_size_override("font_size", 22)
	play.add_theme_color_override("font_color", Color.BLACK)
	play.add_theme_color_override("font_hover_color", BLOOD)
	for state in ["normal", "hover", "pressed"]:
		play.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	play.pressed.connect(func():
		if _maps.visible and not _map_picked:
			return
		Sfx.play("shot", MENU_DB)
		_start())
	play.mouse_entered.connect(func():
		var i := _items().find(play)
		if i >= 0:
			_sel = i)
	_play = play
	var play_wrap := Control.new()
	play_wrap.custom_minimum_size = Vector2(0, 4)
	play_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	play.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	play.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	play.offset_top = -30.0
	play.offset_bottom = 4.0
	play_wrap.add_child(play)
	col.add_child(play_wrap)


func _items() -> Array:
	if _help.visible:
		return [_help.get_child(1)]
	if _how.visible:
		return [_how.get_child(1)]
	if _about.visible:
		return [_about.get_child(1)]
	if _maps.visible:
		var ml: Array = []
		for i in range(1, _maps.get_child_count() - 1):
			ml.append(_maps.get_child(i))
		if _map_picked:
			ml.append(_play)
		ml.append(_maps.get_child(_maps.get_child_count() - 1))
		return ml
	if _settings.visible:
		var l: Array = [_settings.get_child(1), _gm]
		if _gvol.visible:
			l.append(_gvol)
		l.append(_settings.get_child(4))
		l.append(_back_s)
		return l
	if _tracks.visible:
		var tl: Array = _track_btns.duplicate()
		tl.append_array([_tr_prev, _tr_play, _tr_stop, _tr_next, _tr_vol, _tr_back])
		return tl
	return [_main.get_child(0), _main.get_child(1), _main.get_child(2), _main.get_child(3), _main.get_child(4), _main.get_child(5), _main.get_child(6)]


func _show_intro() -> void:
	_intro = 1.0
	_intro_t = 0.0
	_count_label.visible = false
	var vp := get_viewport().get_visible_rect().size
	var bg := ColorRect.new()
	bg.color = Color.WHITE
	bg.size = vp
	add_child(bg)
	_intro_bg = bg
	var bg3d := Control.new()
	bg3d.set_script(load("res://scripts/menu_bg3d.gd"))
	bg3d.modulate.a = 0.3
	bg.add_child(bg3d)
	var l := Label.new()
	l.text = INTROS[_map_sel]
	l.position = Vector2(vp.x * 0.1, vp.y * 0.5)
	l.size = Vector2(vp.x * 0.8, vp.y * 0.36)
	var pic := TextureRect.new()
	pic.texture = load(MAP_BUILDINGS[_map_sel]) if MAP_BUILDINGS[_map_sel] != "" else null
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.size = Vector2(300, 195)
	pic.position = Vector2((vp.x - pic.size.x) * 0.5, vp.y * 0.1)
	bg.add_child(pic)
	var ttl := Label.new()
	ttl.text = MAPS[_map_sel].to_upper()
	ttl.position = Vector2(0, pic.position.y + pic.size.y + 8.0)
	ttl.size = Vector2(vp.x, 60)
	ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ttl.add_theme_font_override("font", FONT)
	ttl.add_theme_font_size_override("font_size", 44)
	ttl.add_theme_color_override("font_color", Color.BLACK)
	bg.add_child(ttl)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", FONT)
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", Color.BLACK)
	bg.add_child(l)
	_press = Label.new()
	_press.text = "Press any key to start"
	_press.size = Vector2(vp.x, 40)
	_press.position = Vector2(0, vp.y * 0.9)
	_press.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_press.add_theme_font_override("font", FONT)
	_press.add_theme_font_size_override("font_size", 26)
	_press.add_theme_color_override("font_color", Color(0.0, 0.65, 0.1))
	bg.add_child(_press)


func _process(d: float) -> void:
	if _quit_dlg != null:
		for i in _quit_btns.size():
			_tint(_quit_btns[i], BLOOD if i == _quit_sel else Color.BLACK)
	if _intro > 0.0:
		_intro_t += d
		_press.modulate.a = 0.45 + 0.55 * (0.5 + 0.5 * sin(_intro_t * 4.0))
		return
	if _count > 0.0:
		_count -= d
		if _count <= 0.0:
			if _count_snd != null:
				_count_snd.stop()
			_show_intro()
			return
		var n := ceili(_count)
		if _count_snd != null:
			_count_snd.volume_db = _count_db + (linear_to_db(clampf(_count, 0.0, 1.5) / 1.5) if _count < 1.5 else 0.0)
		_count_label.text = "Show them who's boss!   %d" % n
	var items := _items()
	_sel = clampi(_sel, 0, items.size() - 1)
	var r: Rect2 = (items[_sel] as Control).get_global_rect()
	for i in items.size():
		_tint(items[i], BLOOD if i == _sel else Color.BLACK)
	var gap := 30.0 if items[_sel] == _play else 42.0
	_pointer.position = Vector2(r.position.x - gap, r.position.y + minf(r.size.y, 34.0) * 0.5 - 12.0)
	if _tracks.visible and (items[_sel] as Control).get_parent() == _tr_row:
		_pointer.position = Vector2(r.position.x + (r.size.x - 34.0) * 0.5, r.position.y - 28.0)
	if _count > 0.0:
		_count_label.position = Vector2(_pointer.position.x - _count_label.size.x - 10.0, _pointer.position.y + 12.0 - _count_label.size.y * 0.5)
	_eq.visible = _tracks.visible
	if _tracks.visible:
		_update_tracks()
		_update_eq(d)
	_preview.visible = _maps.visible
	if _maps.visible and _sel < MAPS.size():
		_map_picked = false
		_map_sel = _sel
		if _map_sel != level.map_index and _map_sel != _preloaded:
			_preloaded = _map_sel
			ResourceLoader.load_threaded_request(level.MAP_DEFS[_map_sel]["plan"])
	if _maps.visible:
		_map_title.text = MAPS[_map_sel]
		_map_desc.text = MAP_DESCS[_map_sel]
		_reward.visible = level.REWARDS.has(_map_sel)
		if _reward.visible:
			var rw: Array = level.REWARDS[_map_sel]
			_reward_icon.texture = load("res://items/%s.png" % {"boots": "boots", "mines": "mine", "shield": "shield", "uzi": "uzi"}[rw[0]])
			_reward_lbl.text = ("%s: unlocked" % rw[1].capitalize()) if level.is_unlocked(rw[0]) else "Reward: %s (reach wave 10)" % rw[1]
		_map_img.texture = load(MAP_PLANS[_map_sel])
		_update_map_icons(d)
		_bldg.texture = load(MAP_BUILDINGS[_map_sel]) if MAP_BUILDINGS[_map_sel] != "" else null
		_bldg.visible = _bldg.texture != null
		_map_best.text = "Best score: %d   (wave %d)" % [level.best_score(_map_sel), level.best_wave(_map_sel)]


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
	if _tracks.visible:
		var cur: Control = _items()[_sel]
		if cur.get_parent() == _tr_row:
			_sel = clampi(_sel + (1 if step > 0.0 else -1), _track_btns.size(), _track_btns.size() + 3)
			return
	if _maps.visible:
		return
	var it: Control = _items()[_sel]
	if it is VBoxContainer:
		var s := it.get_child(1) as HSlider
		s.value = clampf(s.value + step, 0.0, 100.0)
		Sfx.save_settings()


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


func _update_map_icons(d: float) -> void:
	_ric_t -= d
	var refresh := _ric_t <= 0.0
	if refresh:
		_ric_t = 0.5
	for i in MAPS.size():
		if not level.REWARDS.has(i):
			continue
		var mb: Button = _maps.get_child(i + 1)
		var ic := mb.get_node_or_null("RIcon") as TextureRect
		if ic == null:
			ic = TextureRect.new()
			ic.name = "RIcon"
			ic.texture = load("res://items/%s.png" % {"boots": "boots", "mines": "mine", "shield": "shield", "uzi": "uzi"}[level.REWARDS[i][0]])
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.size = Vector2(21, 21)
			mb.add_child(ic)
			refresh = true
		if refresh:
			ic.visible = level.is_unlocked(level.REWARDS[i][0])
		ic.position = Vector2(mb.size.x + 8.0, (mb.size.y - 21.0) * 0.5)


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 34)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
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
	s.custom_minimum_size = Vector2(320, 40)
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


func _toggle_tracks() -> void:
	_tracks.visible = not _tracks.visible
	_main.visible = not _tracks.visible
	_sel = 0
	if not _tracks.visible:
		Sfx.restore_menu_music()


func _icon_button(kind: String, action: Callable) -> Button:
	var b := _button("", action)
	b.custom_minimum_size = Vector2(56, 40)
	b.draw.connect(func(): _draw_icon(b, kind))
	return b


func _draw_icon(b: Button, kind: String) -> void:
	var c := b.get_theme_color("font_color")
	var m := b.size * 0.5
	match kind:
		"play":
			var info := Sfx.track_info()
			if info["index"] >= 0 and not info["paused"]:
				b.draw_rect(Rect2(m.x - 8.0, m.y - 10.0, 5.0, 20.0), c)
				b.draw_rect(Rect2(m.x + 3.0, m.y - 10.0, 5.0, 20.0), c)
			else:
				b.draw_colored_polygon(PackedVector2Array([m + Vector2(-7, -11), m + Vector2(-7, 11), m + Vector2(11, 0)]), c)
		"stop":
			b.draw_rect(Rect2(m.x - 9.0, m.y - 9.0, 18.0, 18.0), c)
		"prev":
			b.draw_rect(Rect2(m.x - 11.0, m.y - 10.0, 4.0, 20.0), c)
			b.draw_colored_polygon(PackedVector2Array([m + Vector2(11, -10), m + Vector2(11, 10), m + Vector2(-5, 0)]), c)
		"next":
			b.draw_rect(Rect2(m.x + 7.0, m.y - 10.0, 4.0, 20.0), c)
			b.draw_colored_polygon(PackedVector2Array([m + Vector2(-11, -10), m + Vector2(-11, 10), m + Vector2(5, 0)]), c)

func _tr_toggle() -> void:
	if Sfx.track_info()["index"] < 0:
		Sfx.next_track(1)
	else:
		Sfx.toggle_pause()


func _fmt_time(s: float) -> String:
	return "%d:%02d" % [int(s) / 60, int(s) % 60]


func _draw_eq() -> void:
	var w := _eq.size.x / EQ_BARS
	var block := 3.0
	var rows := int(_eq.size.y / block)
	for i in EQ_BARS:
		var lit := int(round(_eq_levels[i] * rows))
		for r in rows:
			var y := _eq.size.y - (r + 1) * block
			var col := Color(0.88, 0.88, 0.88)
			if r < lit:
				col = BLOOD if r == lit - 1 else Color.BLACK
			_eq.draw_rect(Rect2(i * w + 0.25, y + 0.25, w - 0.8, block - 0.6), col)


func _update_eq(delta: float) -> void:
	var lv := Sfx.bands(EQ_BARS)
	for i in EQ_BARS:
		_eq_levels[i] = maxf(lv[i], _eq_levels[i] - delta * 1.6)
	_eq.queue_redraw()


func _update_tracks() -> void:
	_tr_play.queue_redraw()
	var info := Sfx.track_info()
	var list := Sfx.tracks()
	for i in _track_btns.size():
		var mark := "> " if i == info["index"] else "   "
		_track_btns[i].text = "%s%d. %s" % [mark, i + 1, Sfx.track_name(list[i])]
	if info["index"] < 0:
		_tr_now.text = "Stopped"
	else:
		var state := "Paused" if info["paused"] else "Playing"
		_tr_now.text = "%s: %s   %s / %s" % [state, Sfx.track_name(list[info["index"]]), _fmt_time(info["pos"]), _fmt_time(info["len"])]


func _toggle_maps() -> void:
	_maps.visible = not _maps.visible
	_map_picked = false
	_main.visible = not _maps.visible
	_sel = 0


func _toggle_help() -> void:
	_help.visible = not _help.visible
	_main.visible = not _help.visible
	_sel = 0


func _toggle_how() -> void:
	_how.visible = not _how.visible
	_main.visible = not _how.visible
	_sel = 0


func _toggle_about() -> void:
	_about.visible = not _about.visible
	_main.visible = not _about.visible
	_sel = 0


func _start() -> void:
	if _count > 0.0:
		return
	_count = 3.0
	_count_db = Sfx._db(Sfx.sfx_volume)
	if _count_snd == null:
		_count_snd = AudioStreamPlayer.new()
		_count_snd.stream = load("res://audio/sfx/count_clock.mp3")
		add_child(_count_snd)
	_count_snd.volume_db = _count_db
	_count_snd.play()
	_sel = MAPS.size()
	_count_label.visible = true


func _begin() -> void:
	if _map_sel != level.map_index:
		Sfx.enter_game()
		Engine.set_meta("map_index", _map_sel)
		Engine.set_meta("plan_cache", ResourceLoader.load(level.MAP_DEFS[_map_sel]["plan"]))
		Engine.set_meta("skip_menu", true)
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	level.started = true
	Sfx.enter_game()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	queue_free()


func _open_quit() -> void:
	_quit_sel = 1
	_quit_dlg = ColorRect.new()
	_quit_dlg.color = Color(0, 0, 0, 0.6)
	var vp := get_viewport().get_visible_rect().size
	_quit_dlg.size = vp
	var box := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.93, 0.9, 0.82)
	sb.set_border_width_all(3)
	sb.border_color = Color.BLACK
	box.add_theme_stylebox_override("panel", sb)
	box.size = Vector2(460, 190)
	box.position = (vp - box.size) * 0.5
	_quit_dlg.add_child(box)
	var t := _label("Quit the game?\nAre you sure?", 26, Color.BLACK)
	t.size = Vector2(460, 90)
	t.position = Vector2(0, 22)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	_quit_btns = []
	var labels := ["YES", "NO"]
	for i in 2:
		var b := _button(labels[i], func(): _quit_answer(i))
		b.size = Vector2(110, 40)
		b.position = Vector2(95 + i * 160, 125)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override("font_size", 26)
		b.mouse_entered.connect(func(): _quit_sel = i)
		box.add_child(b)
		_quit_btns.append(b)
	_quit_dlg.theme = Theme.new()
	_quit_dlg.theme.default_font = FONT
	add_child(_quit_dlg)


func _quit_answer(i: int) -> void:
	if i == 0:
		get_tree().quit()
	else:
		_quit_dlg.queue_free()
		_quit_dlg = null


func _quit_input(event: InputEvent) -> void:
	if event is InputEventMouse:
		return
	get_viewport().set_input_as_handled()
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_ESCAPE:
			_quit_answer(1)
		KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT:
			_quit_sel = 1 - _quit_sel
			Sfx.play("step", -4.0)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			Sfx.play("shot", MENU_DB)
			_quit_answer(_quit_sel)


func _input(event: InputEvent) -> void:
	if _quit_dlg != null:
		_quit_input(event)
		return
	if _intro > 0.0:
		get_viewport().set_input_as_handled()
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			_intro = 0.0
			_intro_bg.queue_free()
			_sel = MAPS.size()
			Sfx.play("reload", MENU_DB)
			return
		if event.is_pressed() and not event.is_echo() and (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton):
			_intro = 0.0
			_begin()
		return
	if _count > 0.0:
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		Sfx.play("reload", MENU_DB)
		if _settings.visible:
			_toggle_settings()
		elif _maps.visible:
			_toggle_maps()
		elif _tracks.visible:
			_toggle_tracks()
		elif _help.visible:
			_toggle_help()
		elif _how.visible:
			_toggle_how()
		elif _about.visible:
			_toggle_about()
		else:
			_open_quit()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and _how.visible:
		var sc := _how.get_child(0) as ScrollContainer
		var step := 0
		match event.keycode:
			KEY_W, KEY_UP:
				step = -60
			KEY_S, KEY_DOWN:
				step = 60
			KEY_PAGEUP:
				step = -300
			KEY_PAGEDOWN:
				step = 300
		if step != 0:
			sc.scroll_vertical += step
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		var n := _items().size()
		match event.keycode:
			KEY_W, KEY_UP:
				_sel = (_sel - 1 + n) % n
				Sfx.play("step", -4.0)
			KEY_S, KEY_DOWN:
				_sel = (_sel + 1) % n
				Sfx.play("step", -4.0)
			KEY_A, KEY_LEFT:
				_adjust(-5.0)
			KEY_D, KEY_RIGHT:
				_adjust(5.0)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_activate()
			_:
				return
		get_viewport().set_input_as_handled()
