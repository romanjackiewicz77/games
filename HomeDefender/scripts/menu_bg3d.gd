extends Control
## Tło menu: biała animacja 3D przejścia z pokoju do pokoju (białe ściany, cienkie czarne krawędzie).

const COLS := 4
const ROWS := 3
const WALL_H := 270.0
const DOOR_H := 215.0
const DOOR_W := 110.0
const WIN_W := 130.0
const WIN_B := 90.0
const WIN_T := 200.0
const T := 12.0
const EYE_H := 160.0
const SPEED := 70.0
const REGEN_TIME := 75.0
const SHRINK := 0.4

var _vp: SubViewport
var _cam: Camera3D
var _holder: MeshInstance3D
var _fade: ColorRect
var _xs: Array[float] = []
var _zs: Array[float] = []
var _door_h := {}  # Vector2i(c, r): drzwi między (c,r) i (c+1,r)
var _door_v := {}  # Vector2i(c, r): drzwi między (c,r) i (c,r+1)
var _room := Vector2i.ZERO
var _blood_mat: StandardMaterial3D
var _prev := Vector2i(-1, -1)
var _wps: Array[Vector2] = []
var _pos := Vector2.ZERO
var _yaw := 0.0
var _clock := 0.0
var _regen_t := 0.0
var _busy := false
var _peek_pt := Vector2(-1.0e9, -1.0e9)
var _peek_perp := Vector2.ZERO
var _peek_t := 0.0
var _glance_t := 0.0
var _crouch_t := 0.0
var _crawl_t := 0.0
var _run_t := 0.0
var _run_cd := 25.0
var _jump_t := 0.0
var _jump_cd := 18.0
var _glance_dur := 3.2
const RUN_DUR := 10.0
const JUMP_DUR := 0.9
const JUMP_H := 45.0
var _crawl_cd := 20.0
const CRAWL_DUR := 9.0
const CRAWL_DEPTH := 128.0
var _blood_node: MeshInstance3D
var _blood_v := PackedVector3Array()
var _blood_c := PackedColorArray()
var _blood_count := 0
var _blood_cd := 4.0
var _blood_pending := 0
var _blood_try := 0.0
const BLOOD_EVERY := 3.0
const BLOOD_MAX := 500
var _crouch_cd := 12.0
const CROUCH_DUR := 3.5
const CROUCH_DEPTH := 65.0
var _glance_cd := 8.0
var _glance_side := 1.0
const GLANCE_DUR := 3.2
const PEEK_DUR := 4.5
const PEEK_LEAN := 38.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vp = SubViewport.new()
	_vp.size = Vector2i(960, 540)
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var tr := TextureRect.new()
	tr.texture = _vp.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 75.0
	_cam.near = 5.0
	_cam.far = 5000.0
	_vp.add_child(_cam)
	_holder = MeshInstance3D.new()
	_vp.add_child(_holder)
	_blood_node = MeshInstance3D.new()
	_vp.add_child(_blood_node)
	var veil := ColorRect.new()
	veil.color = Color(1, 1, 1, 0.2)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_fade = ColorRect.new()
	_fade.color = Color(1, 1, 1, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_generate()


func _generate() -> void:
	_xs = [0.0]
	for c in COLS:
		_xs.append(_xs[c] + randf_range(380.0, 700.0))
	_zs = [0.0]
	for r in ROWS:
		_zs.append(_zs[r] + randf_range(380.0, 650.0))
	_door_h.clear()
	_door_v.clear()
	var seen := {Vector2i(randi() % COLS, randi() % ROWS): true}
	var stack: Array[Vector2i] = [seen.keys()[0]]
	while not stack.is_empty():
		var cur: Vector2i = stack.back()
		var opts: Array[Vector2i] = []
		for n in _neighbors(cur):
			if not seen.has(n):
				opts.append(n)
		if opts.is_empty():
			stack.pop_back()
			continue
		var nx: Vector2i = opts[randi() % opts.size()]
		_set_door(cur, nx)
		seen[nx] = true
		stack.append(nx)
	for c in COLS:
		for r in ROWS:
			var a := Vector2i(c, r)
			for n in _neighbors(a):
				if not _has_door(a, n) and randf() < 0.3:
					_set_door(a, n)
	_build_mesh()
	_blood_v.clear()
	_blood_c.clear()
	var placed := 0
	for i in _blood_count + _blood_pending:
		if _add_blood(randi() % COLS, randi() % ROWS, false):
			placed += 1
	_blood_pending = 0
	_blood_count = placed
	_update_blood()
	_room = Vector2i(randi() % COLS, randi() % ROWS)
	_prev = Vector2i(-1, -1)
	_pos = _center(_room)
	_wps.clear()
	_peek_t = 0.0
	_peek_pt = Vector2(-1.0e9, -1.0e9)
	_extend()
	_yaw = (_wps[0] - _pos).angle()
	_regen_t = 0.0


func _neighbors(a: Vector2i) -> Array[Vector2i]:
	var res: Array[Vector2i] = []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = a + d
		if n.x >= 0 and n.x < COLS and n.y >= 0 and n.y < ROWS:
			res.append(n)
	return res


func _set_door(a: Vector2i, b: Vector2i) -> void:
	if a.y == b.y:
		_door_h[Vector2i(mini(a.x, b.x), a.y)] = true
	else:
		_door_v[Vector2i(a.x, mini(a.y, b.y))] = true


func _has_door(a: Vector2i, b: Vector2i) -> bool:
	if a.y == b.y:
		return _door_h.has(Vector2i(mini(a.x, b.x), a.y))
	return _door_v.has(Vector2i(a.x, mini(a.y, b.y)))


func _center(rm: Vector2i) -> Vector2:
	return Vector2((_xs[rm.x] + _xs[rm.x + 1]) * 0.5, (_zs[rm.y] + _zs[rm.y + 1]) * 0.5)


func _door_point(a: Vector2i, b: Vector2i) -> Vector2:
	if a.y == b.y:
		return Vector2(_xs[maxi(a.x, b.x)], (_zs[a.y] + _zs[a.y + 1]) * 0.5)
	return Vector2((_xs[a.x] + _xs[a.x + 1]) * 0.5, _zs[maxi(a.y, b.y)])


func _extend() -> void:
	var opts: Array[Vector2i] = []
	for n in _neighbors(_room):
		if _has_door(_room, n) and n != _prev:
			opts.append(n)
	if opts.is_empty():
		opts.append(_prev)
	var nx: Vector2i = opts[randi() % opts.size()]
	var dp := _door_point(_room, nx)
	if randf() < 0.4:
		var dir := (dp - _center(_room)).normalized()
		_peek_pt = dp - dir * 110.0
		_peek_perp = Vector2(-dir.y, dir.x) * (1.0 if randf() < 0.5 else -1.0)
		_wps.append(_peek_pt)
	_wps.append(dp)
	_wps.append(_center(nx))
	_prev = _room
	_room = nx


func _build_mesh() -> void:
	var fv := PackedVector3Array()
	var fc := PackedColorArray()
	var lv := PackedVector3Array()
	var w := _xs[COLS]
	var d := _zs[ROWS]
	_quad(fv, fc, Vector3(-T, -SHRINK, -T), Vector3(w + T, -SHRINK, -T), Vector3(w + T, -SHRINK, d + T), Vector3(-T, -SHRINK, d + T), Color(0.97, 0.97, 0.97))
	_quad(fv, fc, Vector3(-T, WALL_H + SHRINK, -T), Vector3(w + T, WALL_H + SHRINK, -T), Vector3(w + T, WALL_H + SHRINK, d + T), Vector3(-T, WALL_H + SHRINK, d + T), Color(1, 1, 1))
	var h := T * 0.5
	for xi in COLS + 1:
		for r in ROWS:
			var a := _zs[r] - h
			var b := _zs[r + 1] + h
			var has := xi > 0 and xi < COLS and _door_h.has(Vector2i(xi - 1, r))
			if xi == 0 or xi == COLS:
				_window_wall(fv, fc, lv, false, _xs[xi], a, b)
			elif not has:
				_box(fv, fc, lv, Vector3(_xs[xi] - h, 0, a), Vector3(_xs[xi] + h, WALL_H, b))
			else:
				var zc := (_zs[r] + _zs[r + 1]) * 0.5
				_box(fv, fc, lv, Vector3(_xs[xi] - h, 0, a), Vector3(_xs[xi] + h, WALL_H, zc - DOOR_W * 0.5))
				_box(fv, fc, lv, Vector3(_xs[xi] - h, 0, zc + DOOR_W * 0.5), Vector3(_xs[xi] + h, WALL_H, b))
				_box(fv, fc, lv, Vector3(_xs[xi] - h, DOOR_H, zc - DOOR_W * 0.5), Vector3(_xs[xi] + h, WALL_H, zc + DOOR_W * 0.5))
	for zi in ROWS + 1:
		for c in COLS:
			var a2 := _xs[c] - h
			var b2 := _xs[c + 1] + h
			var has2 := zi > 0 and zi < ROWS and _door_v.has(Vector2i(c, zi - 1))
			if zi == 0 or zi == ROWS:
				_window_wall(fv, fc, lv, true, _zs[zi], a2, b2)
			elif not has2:
				_box(fv, fc, lv, Vector3(a2, 0, _zs[zi] - h), Vector3(b2, WALL_H, _zs[zi] + h))
			else:
				var xc := (_xs[c] + _xs[c + 1]) * 0.5
				_box(fv, fc, lv, Vector3(a2, 0, _zs[zi] - h), Vector3(xc - DOOR_W * 0.5, WALL_H, _zs[zi] + h))
				_box(fv, fc, lv, Vector3(xc + DOOR_W * 0.5, 0, _zs[zi] - h), Vector3(b2, WALL_H, _zs[zi] + h))
				_box(fv, fc, lv, Vector3(xc - DOOR_W * 0.5, DOOR_H, _zs[zi] - h), Vector3(xc + DOOR_W * 0.5, WALL_H, _zs[zi] + h))
	var mesh := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = fv
	arr[Mesh.ARRAY_COLOR] = fc
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var la: Array = []
	la.resize(Mesh.ARRAY_MAX)
	la[Mesh.ARRAY_VERTEX] = lv
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, la)
	var mf := StandardMaterial3D.new()
	mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf.vertex_color_use_as_albedo = true
	mf.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ml := StandardMaterial3D.new()
	ml.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ml.albedo_color = Color.BLACK
	mesh.surface_set_material(0, mf)
	mesh.surface_set_material(1, ml)
	_holder.mesh = mesh


func _window_wall(fv: PackedVector3Array, fc: PackedColorArray, lv: PackedVector3Array, along_x: bool, fixed: float, a: float, b: float) -> void:
	var h := T * 0.5
	var n := maxi(1, int((b - a) / 230.0))
	var slot := (b - a) / n
	_wbox(fv, fc, lv, along_x, fixed - h, fixed + h, a, b, 0.0, WIN_B)
	_wbox(fv, fc, lv, along_x, fixed - h, fixed + h, a, b, WIN_T, WALL_H)
	var prev := a
	for i in n:
		var c := a + slot * (i + 0.5)
		_wbox(fv, fc, lv, along_x, fixed - h, fixed + h, prev, c - WIN_W * 0.5, WIN_B, WIN_T)
		prev = c + WIN_W * 0.5
	_wbox(fv, fc, lv, along_x, fixed - h, fixed + h, prev, b, WIN_B, WIN_T)


func _wbox(fv: PackedVector3Array, fc: PackedColorArray, lv: PackedVector3Array, along_x: bool, f0: float, f1: float, a: float, b: float, y0: float, y1: float) -> void:
	if along_x:
		_box(fv, fc, lv, Vector3(a, y0, f0), Vector3(b, y1, f1))
	else:
		_box(fv, fc, lv, Vector3(f0, y0, a), Vector3(f1, y1, b))


func _quad(fv: PackedVector3Array, fc: PackedColorArray, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	fv.append_array(PackedVector3Array([a, b, c, a, c, d]))
	for i in 6:
		fc.append(col)


func _box(fv: PackedVector3Array, fc: PackedColorArray, lv: PackedVector3Array, p0: Vector3, p1: Vector3) -> void:
	var q0 := p0 + Vector3.ONE * SHRINK
	var q1 := p1 - Vector3.ONE * SHRINK
	var cx := Color(0.92, 0.92, 0.92)
	var cz := Color(0.97, 0.97, 0.97)
	var ct := Color(1, 1, 1)
	_quad(fv, fc, Vector3(q0.x, q0.y, q0.z), Vector3(q1.x, q0.y, q0.z), Vector3(q1.x, q1.y, q0.z), Vector3(q0.x, q1.y, q0.z), cz)
	_quad(fv, fc, Vector3(q0.x, q0.y, q1.z), Vector3(q1.x, q0.y, q1.z), Vector3(q1.x, q1.y, q1.z), Vector3(q0.x, q1.y, q1.z), cz)
	_quad(fv, fc, Vector3(q0.x, q0.y, q0.z), Vector3(q0.x, q0.y, q1.z), Vector3(q0.x, q1.y, q1.z), Vector3(q0.x, q1.y, q0.z), cx)
	_quad(fv, fc, Vector3(q1.x, q0.y, q0.z), Vector3(q1.x, q0.y, q1.z), Vector3(q1.x, q1.y, q1.z), Vector3(q1.x, q1.y, q0.z), cx)
	_quad(fv, fc, Vector3(q0.x, q1.y, q0.z), Vector3(q1.x, q1.y, q0.z), Vector3(q1.x, q1.y, q1.z), Vector3(q0.x, q1.y, q1.z), ct)
	_quad(fv, fc, Vector3(q0.x, q0.y, q0.z), Vector3(q1.x, q0.y, q0.z), Vector3(q1.x, q0.y, q1.z), Vector3(q0.x, q0.y, q1.z), cx)
	var c := [
		Vector3(p0.x, p0.y, p0.z), Vector3(p1.x, p0.y, p0.z), Vector3(p1.x, p0.y, p1.z), Vector3(p0.x, p0.y, p1.z),
		Vector3(p0.x, p1.y, p0.z), Vector3(p1.x, p1.y, p0.z), Vector3(p1.x, p1.y, p1.z), Vector3(p0.x, p1.y, p1.z)]
	for e in [[0, 1], [1, 2], [2, 3], [3, 0], [4, 5], [5, 6], [6, 7], [7, 4], [0, 4], [1, 5], [2, 6], [3, 7]]:
		lv.append(c[e[0]])
		lv.append(c[e[1]])


func _blob(ctr: Vector3, u: Vector3, v: Vector3, r: float, col: Color) -> void:
	var n := 12
	var pts: Array[Vector3] = []
	for i in n:
		var a := TAU * i / n
		var rr := r * randf_range(0.55, 1.3)
		pts.append(ctr + u * cos(a) * rr + v * sin(a) * rr)
	for i in n:
		_blood_v.append(ctr)
		_blood_v.append(pts[i])
		_blood_v.append(pts[(i + 1) % n])
		for k in 3:
			_blood_c.append(col)


func _add_blood(c: int, r: int, check: bool) -> bool:
	var n0 := _blood_v.size()
	_place_blood(c, r)
	var n1 := _blood_v.size()
	if n1 == n0:
		return false
	if check:
		for i in range(n0, n1):
			if _cam.is_position_in_frustum(_blood_v[i]):
				_blood_v.resize(n0)
				_blood_c.resize(n0)
				return false
	return true


func _place_blood(c: int, r: int) -> void:
	var x0 := _xs[c]
	var x1 := _xs[c + 1]
	var z0 := _zs[r]
	var z1 := _zs[r + 1]
	var rad := randf_range(12.0, 38.0)
	var col := Color(randf_range(0.3, 0.5), 0.0, 0.0)
	var hh := T * 0.5 + 1.0
	if randf() < 0.55:
		var p := Vector3(randf_range(x0 + 40.0, x1 - 40.0), 0.6, randf_range(z0 + 40.0, z1 - 40.0))
		_blob(p, Vector3.RIGHT, Vector3.BACK, rad, col)
		for k in randi() % 3:
			_blob(p + Vector3(randf_range(-60, 60), 0, randf_range(-60, 60)), Vector3.RIGHT, Vector3.BACK, rad * 0.25, col)
		return
	var side := randi() % 4
	var outer := (side == 0 and c == 0) or (side == 1 and c == COLS - 1) or (side == 2 and r == 0) or (side == 3 and r == ROWS - 1)
	var door := false
	match side:
		0: door = c > 0 and _door_h.has(Vector2i(c - 1, r))
		1: door = c < COLS - 1 and _door_h.has(Vector2i(c, r))
		2: door = r > 0 and _door_v.has(Vector2i(c, r - 1))
		3: door = r < ROWS - 1 and _door_v.has(Vector2i(c, r))
	var length := (z1 - z0) if side < 2 else (x1 - x0)
	var t := randf_range(40.0, length - 40.0)
	if door and absf(t - length * 0.5) < DOOR_W * 0.5 + rad + 15.0:
		return
	var y := randf_range(20.0, 80.0) if outer else randf_range(25.0, 200.0)
	if outer:
		rad = minf(rad, 25.0)
	match side:
		0: _blob(Vector3(x0 + hh, y, z0 + t), Vector3.UP, Vector3.BACK, rad, col)
		1: _blob(Vector3(x1 - hh, y, z0 + t), Vector3.UP, Vector3.BACK, rad, col)
		2: _blob(Vector3(x0 + t, y, z0 + hh), Vector3.UP, Vector3.RIGHT, rad, col)
		3: _blob(Vector3(x0 + t, y, z1 - hh), Vector3.UP, Vector3.RIGHT, rad, col)


func _update_blood() -> void:
	if _blood_v.is_empty():
		_blood_node.mesh = null
		return
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _blood_v
	arr[Mesh.ARRAY_COLOR] = _blood_c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	if _blood_mat == null:
		_blood_mat = StandardMaterial3D.new()
		_blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blood_mat.vertex_color_use_as_albedo = true
		_blood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.surface_set_material(0, _blood_mat)
	_blood_node.mesh = m


func _process(delta: float) -> void:
	_clock += delta
	_blood_cd -= delta
	if _blood_cd <= 0.0:
		_blood_cd = maxf(0.6, BLOOD_EVERY * exp(-_clock / 240.0))
		if _blood_count + _blood_pending < BLOOD_MAX:
			_blood_pending += 1
	_blood_try -= delta
	if _blood_pending > 0 and _blood_try <= 0.0:
		_blood_try = 0.25
		if _add_blood(_room.x, _room.y, true):
			_blood_pending -= 1
			_blood_count += 1
			_update_blood()
	_regen_t += delta
	if _regen_t > REGEN_TIME and not _busy:
		_busy = true
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.7)
		tw.tween_callback(_generate)
		tw.tween_property(_fade, "color:a", 0.0, 0.7)
		tw.tween_callback(func(): _busy = false)
	var target: Vector2 = _wps[0]
	var dv := target - _pos
	var step := SPEED * delta
	_crawl_cd -= delta
	if _crawl_t <= 0.0 and _crawl_cd <= 0.0 and _peek_t <= 0.0 and _crouch_t <= 0.0 and _run_t <= 0.0:
		_crawl_t = CRAWL_DUR
	var ce := 0.0
	if _crawl_t > 0.0:
		_crawl_t -= delta
		var el := CRAWL_DUR - _crawl_t
		ce = clampf(minf(el / 0.6, _crawl_t / 1.8), 0.0, 1.0)
		ce = ce * ce * (3.0 - 2.0 * ce)
		step *= lerpf(1.0, 0.35, ce)
		if _crawl_t <= 0.0:
			_crawl_cd = randf_range(30.0, 50.0)
	_run_cd -= delta
	if _run_t <= 0.0 and _run_cd <= 0.0 and _crawl_t <= 0.0 and _peek_t <= 0.0 and _crouch_t <= 0.0:
		_run_t = RUN_DUR
		_glance_cd = 0.5
	var re := 0.0
	if _run_t > 0.0:
		_run_t -= delta
		re = clampf(minf((RUN_DUR - _run_t) / 0.8, _run_t / 1.2), 0.0, 1.0)
		step *= lerpf(1.0, 2.8, re)
		if _run_t <= 0.0:
			_run_cd = randf_range(40.0, 70.0)
	_jump_cd -= delta
	if _jump_t <= 0.0 and _jump_cd <= 0.0 and _crawl_t <= 0.0 and _peek_t <= 0.0:
		_jump_t = JUMP_DUR
	var jh := 0.0
	if _jump_t > 0.0:
		_jump_t -= delta
		var ju := clampf(1.0 - _jump_t / JUMP_DUR, 0.0, 1.0)
		jh = 4.0 * ju * (1.0 - ju) * JUMP_H
		if _jump_t <= 0.0:
			_jump_cd = randf_range(15.0, 35.0)
	var env := 0.0
	if _peek_t > 0.0:
		_peek_t -= delta
		env = sin(PI * clampf(1.0 - _peek_t / PEEK_DUR, 0.0, 1.0))
		env = env * env * (3.0 - 2.0 * env)
		step = 0.0
	if dv.length() <= step:
		_pos = target
		_wps.pop_front()
		if target == _peek_pt:
			_peek_pt = Vector2(-1.0e9, -1.0e9)
			_peek_t = PEEK_DUR
		if _wps.size() < 2:
			_extend()
	else:
		_pos += dv.normalized() * step
	var look: Vector2 = _wps[0] - _pos
	if look.length() > 1.0:
		_yaw = lerp_angle(_yaw, look.angle(), 1.0 - exp(-3.0 * delta))
	var lean := _peek_perp * PEEK_LEAN * env
	var yaw_off := -_peek_perp.dot(Vector2(-sin(_yaw), cos(_yaw))) * 0.55 * env
	_glance_cd -= delta
	if _glance_t <= 0.0 and _glance_cd <= 0.0 and _peek_t <= 0.0:
		_glance_dur = 1.1 if re > 0.5 else GLANCE_DUR
		_glance_t = _glance_dur
		_glance_side = 1.0 if randf() < 0.5 else -1.0
	if _glance_t > 0.0:
		_glance_t -= delta
		var g := sin(PI * clampf(1.0 - _glance_t / _glance_dur, 0.0, 1.0))
		yaw_off += _glance_side * 2.7 * g * g * (3.0 - 2.0 * g)
		if _glance_t <= 0.0:
			_glance_cd = randf_range(1.0, 2.2) if re > 0.5 else randf_range(10.0, 20.0)
	_crouch_cd -= delta
	if _crouch_t <= 0.0 and _crouch_cd <= 0.0 and _crawl_t <= 0.0 and _run_t <= 0.0:
		_crouch_t = CROUCH_DUR
	var dip := 0.0
	if _crouch_t > 0.0:
		_crouch_t -= delta
		var cr := clampf(_crouch_t / CROUCH_DUR, 0.0, 1.0)
		dip = minf(1.0, minf(cr, 1.0 - cr) * 6.0)
		dip = dip * dip * (3.0 - 2.0 * dip) * CROUCH_DEPTH
		if _crouch_t <= 0.0:
			_crouch_cd = randf_range(12.0, 25.0)
	dip = maxf(dip, ce * CRAWL_DEPTH)
	var bob := sin(_clock * 2.2) * 0.8 + sin(_clock * 3.5) * 5.0 * ce + sin(_clock * 11.0) * 5.0 * re + jh
	_cam.position = Vector3(_pos.x + lean.x, EYE_H - dip + bob, _pos.y + lean.y)
	var fwd := Vector3(cos(_yaw + yaw_off), 0.0, sin(_yaw + yaw_off))
	var roll := ce * 0.3 + sin(_clock * 1.7) * 0.07 * ce + sin(_clock * 5.5) * 0.04 * re
	_cam.look_at(_cam.position + fwd, Vector3.UP.rotated(fwd, roll))
