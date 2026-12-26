extends RefCounted
## Efekty dźwiękowe generowane w kodzie (bez plików). Sfx.play("nazwa") lub Sfx.play_at("nazwa", pozycja).
## Miejsce na muzykę: dodaj AudioStreamPlayer z własnym plikiem w Sfx.start_music().

const RATE := 22050
const POOL := 14
## Pominięcie początku pliku (s), żeby dźwięk startował w momencie wylotu pocisku.
const START_OFFSET := {"shot": 0.06, "shotgun": 0.06}

static var _sounds := {}
static var _players: Array = []
static var _next := 0
static var _host: Node


static func _build() -> void:
	load_settings()
	_players.clear()
	_host = Node.new()
	_host.process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		_host.add_child(p)
		_players.append(p)
	var loop := Engine.get_main_loop() as SceneTree
	loop.root.add_child.call_deferred(_host)
	if not _sounds.is_empty():
		return
	_sounds["shot"] = _noise(0.22, 14.0, 0.9, 140.0)
	_sounds["silenced"] = _noise(0.12, 25.0, 0.3, 0.0)
	_sounds["shotgun"] = _noise(0.45, 7.0, 1.0, 90.0)
	_sounds["enemy_shot"] = _noise(0.18, 16.0, 0.6, 200.0)
	_sounds["boom"] = _noise(0.9, 4.0, 1.0, 55.0)
	_sounds["bounce"] = _tone(900.0, 0.05, 40.0, 0.4)
	_sounds["step"] = _noise(0.05, 40.0, 0.25, 80.0)
	_sounds["knife"] = _noise(0.15, 12.0, 0.4, 0.0, true)
	_sounds["coin_drop"] = _tone(1800.0, 0.15, 12.0, 0.4)
	for k in 3:
		_sounds["pick%d" % (k + 1)] = _cash()
	_sounds["kill"] = _tone(180.0, 0.14, 14.0, 0.5, 90.0)
	_sounds["ping"] = _tone(1500.0, 0.12, 14.0, 0.5, 1100.0)
	_sounds["count_clock"] = _tone(1.0, 0.01, 1.0, 0.0)
	_sounds["broken"] = _tone(1.0, 0.01, 1.0, 0.0)
	_sounds["new_item"] = _tone(1.0, 0.01, 1.0, 0.0)
	for k in 5:
		_sounds["wow_%d" % (k + 1)] = _tone(1.0, 0.01, 1.0, 0.0)
	_sounds["hurt"] = _tone(140.0, 0.35, 6.0, 0.8, 60.0)
	_sounds["laser"] = _tone(2200.0, 0.1, 8.0, 0.25)
	_sounds["wave"] = _tone(520.0, 0.5, 4.0, 0.5, 780.0)
	_sounds["alarm"] = _siren()
	_sounds["reload"] = _reload_sound(false)
	_sounds["rack"] = _reload_sound(true)
	_sounds["shotgun_reload"] = _reload_sound(false)
	for k in 5:
		_sounds["groan%d" % (k + 1)] = _groan(95.0 + 22.0 * k, 0.7 + 0.12 * k, 4.0 + k, 0.5 + 0.35 * (k % 3))
	_sounds["uzi"] = _sounds["shot"]
	_sounds["click"] = _tone(600.0, 0.04, 40.0, 0.3)
	_sounds["heartbeat"] = _tone(60.0, 0.8, 6.0, 0.6)
	for k in 4:
		_sounds["applause_%02d" % (k + 1)] = _tone(1.0, 0.01, 1.0, 0.0)
	for k in _sounds.keys():
		for ext in ["ogg", "mp3", "wav"]:
			var path: String = "res://audio/sfx/%s.%s" % [k, ext]
			if ResourceLoader.exists(path):
				_sounds[k] = load(path)
				break


static var music_volume := 0.3  # 0..1
static var sfx_volume := 0.4
static var game_music := false  # muzyka podczas gry
static var game_music_volume := 0.2
static var track_volume := 0.8  # SOUNDTRACK screen volume, independent of settings
static var _in_game := false
static var _loaded := false
const SETTINGS_PATH := "user://settings.cfg"
const MUSIC_BASE_DB := -8.0


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		music_volume = clampf(float(cfg.get_value("audio", "music", music_volume)), 0.0, 1.0)
		sfx_volume = clampf(float(cfg.get_value("audio", "sfx", sfx_volume)), 0.0, 1.0)
		game_music = bool(cfg.get_value("audio", "game_music", game_music))
		game_music_volume = clampf(float(cfg.get_value("audio", "game_music_volume", game_music_volume)), 0.0, 1.0)
		track_volume = clampf(float(cfg.get_value("audio", "track_volume", track_volume)), 0.0, 1.0)


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "game_music", game_music)
	cfg.set_value("audio", "game_music_volume", game_music_volume)
	cfg.set_value("audio", "track_volume", track_volume)
	cfg.save(SETTINGS_PATH)


static func _db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)


static func apply_music_volume() -> void:
	if is_instance_valid(_music):
		var v := track_volume if _track >= 0 else (game_music_volume if _in_game else music_volume)
		_music.volume_db = MUSIC_BASE_DB + _db(v)


## Start gry: muzyka gra dalej tylko gdy włączona w ustawieniach.
static func enter_game() -> void:
	if not game_music:
		stop_music()
		return
	_in_game = true
	apply_music_volume()


static var _music: AudioStreamPlayer


## Muzyka z pliku: wrzuć res://audio/music.ogg (lub .mp3 / .wav). Brak pliku = cisza.
static func start_music() -> void:
	load_settings()
	_in_game = false
	if is_instance_valid(_music):
		apply_music_volume()
		return
	if not is_instance_valid(_host):
		_build()
	var stream: AudioStream = null
	for ext in ["ogg", "mp3", "wav"]:
		var path: String = "res://audio/music." + ext
		if ResourceLoader.exists(path):
			stream = load(path)
			break
	if stream == null:
		return
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = true
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = MUSIC_BASE_DB + _db(music_volume)
	_music.bus = _viz_bus()
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_music)
	_music.play.call_deferred()


## Soundtrack: wszystkie pliki z res://audio/soundtrack/ (gdy pusto: res://audio/music.*).
static var _tracks: Array = []
const VIZ_BUS := "Viz"
static var _track := -1
const TRACK_DIR := "res://audio/soundtrack"


static func tracks() -> Array:
	if not _tracks.is_empty():
		return _tracks
	if DirAccess.dir_exists_absolute(TRACK_DIR):
		var files := DirAccess.get_files_at(TRACK_DIR)
		files.sort()
		for f in files:
			var n := f.trim_suffix(".import").trim_suffix(".remap")
			if n.get_extension().to_lower() in ["ogg", "mp3", "wav"] and not _tracks.has(TRACK_DIR + "/" + n):
				_tracks.append(TRACK_DIR + "/" + n)
	if _tracks.is_empty():
		for ext in ["ogg", "mp3", "wav"]:
			if ResourceLoader.exists("res://audio/music." + ext):
				_tracks.append("res://audio/music." + ext)
				break
	return _tracks

static func track_name(path: String) -> String:
	if path.get_file().get_basename() == "music" and path.get_base_dir() == "res://audio":
		return "Main theme"
	return path.get_file().get_basename().replace("_", " ").capitalize()


static func play_track(i: int) -> void:
	var list := tracks()
	if i < 0 or i >= list.size():
		return
	load_settings()
	_in_game = false
	if not is_instance_valid(_host):
		_build()
	stop_music()
	var stream: AudioStream = load(list[i])
	if stream is AudioStreamOggVorbis or stream is AudioStreamMP3:
		stream.loop = false
	elif stream is AudioStreamWAV:
		stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_music = AudioStreamPlayer.new()
	_music.stream = stream
	_music.volume_db = MUSIC_BASE_DB + _db(track_volume)
	_music.bus = _viz_bus()
	_music.process_mode = Node.PROCESS_MODE_ALWAYS
	_music.finished.connect(func(): next_track(1))
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_music)
	_music.play.call_deferred()
	_track = i


static func next_track(step: int) -> void:
	var n := tracks().size()
	if n == 0:
		return
	var i := (0 if step > 0 else n - 1) if _track < 0 else (_track + step + n) % n
	play_track(i)


static func toggle_pause() -> void:
	if _track >= 0 and is_instance_valid(_music):
		_music.stream_paused = not _music.stream_paused


static func stop_track() -> void:
	stop_music()
	_track = -1


## Informacje o odtwarzanym utworze: index (-1 = nic), paused, pos, len (sekundy).
static func track_info() -> Dictionary:
	var info := {"index": _track, "paused": false, "pos": 0.0, "len": 0.0}
	if _track >= 0 and is_instance_valid(_music):
		info["paused"] = _music.stream_paused
		info["pos"] = _music.get_playback_position()
		info["len"] = _music.stream.get_length()
	return info


## Wyjście z ekranu soundtracku: wraca zwykła zapętlona muzyka menu.
static func restore_menu_music() -> void:
	if _track >= 0 or not is_instance_valid(_music):
		stop_track()
		start_music()

## Szyna z analizatorem widma dla equalizera (muzyka idzie przez nią do Master).
static func _viz_bus() -> String:
	if AudioServer.get_bus_index(VIZ_BUS) < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, VIZ_BUS)
		AudioServer.set_bus_send(i, "Master")
		AudioServer.add_bus_effect(i, AudioEffectSpectrumAnalyzer.new())
	return VIZ_BUS


## Poziomy 0..1 dla n pasm (skala logarytmiczna 40 Hz - 12 kHz).
static func bands(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	var bi := AudioServer.get_bus_index(VIZ_BUS)
	if bi < 0:
		return out
	var inst := AudioServer.get_bus_effect_instance(bi, 0) as AudioEffectSpectrumAnalyzerInstance
	if inst == null:
		return out
	for i in n:
		var f0 := 40.0 * pow(300.0, float(i) / n)
		var f1 := 40.0 * pow(300.0, float(i + 1) / n)
		var m := inst.get_magnitude_for_frequency_range(f0, f1).length()
		out[i] = clampf((linear_to_db(m + 0.00001) + 62.0) / 52.0, 0.0, 1.0)
	return out


static func stop_music() -> void:
	if is_instance_valid(_music):
		_music.queue_free()
	_music = null


static var fire_pitch := 1.0  # przyspieszenie strzałów i przeładowania (dźwięk razem z nimi)


static func play(sound: String, volume_db := 0.0) -> void:
	if not is_instance_valid(_host):
		_build()
		return
	if not _host.is_inside_tree() or not _sounds.has(sound):
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _sounds[sound]
	p.volume_db = volume_db + _db(sfx_volume)
	p.pitch_scale = 1.0 if sound in ["reload", "shotgun_reload", "heartbeat", "count_clock"] else randf_range(0.93, 1.07)
	if sound in ["reload", "shotgun_reload", "shotgun"]:
		p.pitch_scale *= fire_pitch
	p.play(START_OFFSET.get(sound, 0.0))


static func length(sound: String) -> float:
	var s: AudioStream = _sounds.get(sound)
	return s.get_length() if s else 1.0


## Głośność maleje z odległością od gracza.
static func play_at(sound: String, pos: Vector2, volume_db := 0.0) -> void:
	var lvl := (Engine.get_main_loop() as SceneTree).current_scene
	var pl = lvl.get("player") if lvl != null else null
	var d: float = pos.distance_to(pl.position) if pl != null else 0.0
	var att := -clampf(d / 1000.0, 0.0, 1.0) * 24.0
	play(sound, volume_db + att)


static func _wav(data: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(clampf(data[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w


## Szum z zanikaniem (decay), opcjonalnie niski "łomot" (thump Hz) i filtr (hiss = szum wysokotonowy).
static func _noise(length: float, decay: float, amp: float, thump: float, hiss := false) -> AudioStreamWAV:
	var n := int(length * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var env := exp(-decay * t)
		var s := randf_range(-1.0, 1.0)
		if not hiss:
			low += (s - low) * 0.3
			s = low * 1.6
		var v := s * env * amp
		if thump > 0.0:
			v += sin(TAU * thump * t) * env * amp * 0.8
		d[i] = v
	return _wav(d)


static func _tone(freq: float, length: float, decay: float, amp: float, freq_end := 0.0) -> AudioStreamWAV:
	var n := int(length * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := freq if freq_end <= 0.0 else lerpf(freq, freq_end, t / length)
		phase += TAU * f / RATE
		d[i] = sin(phase) * exp(-decay * t) * amp
	return _wav(d)


## Kasa fiskalna: mechaniczne "ka", potem dzwonek "ching".
static func _cash() -> AudioStreamWAV:
	var n := int(0.7 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		if t < 0.05:
			v += (randf() * 2.0 - 1.0) * exp(-t * 90.0) * 0.5 + sin(TAU * 220.0 * t) * exp(-t * 60.0) * 0.4
		if t > 0.07:
			var b := t - 0.07
			v += (sin(TAU * 2093.0 * b) + 0.6 * sin(TAU * 3136.0 * b) + 0.4 * sin(TAU * 4186.0 * b)) * exp(-b * 7.0) * 0.28
		d[i] = clampf(v, -1.0, 1.0)
	return _wav(d)


## Przeładowanie: dwa metaliczne kliknięcia (wyjęcie magazynka) lub mocne "klak" (zamek na końcu).
static func _reload_sound(rack: bool) -> AudioStreamWAV:
	var n := int(0.4 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var second := 0.0 if rack else 0.2
	var freq := 1400.0 if rack else 2200.0
	var decay := 45.0 if rack else 70.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for start in [0.0, second]:
			var age: float = t - start
			if age >= 0.0:
				v += ((randf() * 2.0 - 1.0) * 0.5 + sin(TAU * freq * age) * 0.5) * exp(-age * decay) * 0.6
		d[i] = clampf(v, -1.0, 1.0)
	return _wav(d)


## Jęk agonii: niski głos z wibrato, opadającą wysokością i szumem.
static func _groan(base: float, length: float, vib: float, rough: float) -> AudioStreamWAV:
	var n := int(length * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var k := t / length
		var f := base * (1.25 - 0.45 * k) * (1.0 + 0.04 * sin(TAU * vib * t))
		phase += TAU * f / RATE
		var env := sin(PI * minf(k * 1.3, 1.0)) * (1.0 - 0.5 * k)
		var v := sin(phase) + 0.5 * sin(2.0 * phase) + 0.35 * sin(3.0 * phase) + 0.2 * sin(5.0 * phase)
		v += (randf() * 2.0 - 1.0) * 0.25 * rough
		d[i] = clampf(v * env * 0.4, -1.0, 1.0)
	return _wav(d)


static func _siren() -> AudioStreamWAV:
	var n := int(1.6 * RATE)
	var d := PackedFloat32Array()
	d.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 700.0 + 300.0 * sin(TAU * 1.25 * t)
		phase += TAU * f / RATE
		d[i] = sin(phase) * 0.35
	return _wav(d)
