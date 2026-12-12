extends Control
## Tlo menu: czarno-biala animacja 3D przelotu przez losowo generowane mieszkania.

const WALL_H := 250.0
const FURN_H := 75.0
const EYE_H := 120.0
const SPEED := 42.0
const CLEAR := 12
const MAP_TIME := 50.0
const GW := 280
const GH := 140
const MINR := 36
const DOOR := 26
const T_HALL := 32
const EDGE := 2.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D
var _fade: ColorRect
var _mat_face: StandardMaterial3D
var _mat_line: StandardMaterial3D
var _cols := GW
var _rows := GH
var _tile := 20.0
var _ty := PackedByteArray()  # 0 podloga, 1 sciana, 2 mebel
var _door := PackedByteArray()
var _leaves: Array = []
var _clear := PackedByteArray()
var _route := PackedVector2Array()
var _cum := PackedFloat32Array()
var _s := 0.0
var _pos := Vector2.ZERO
var _yaw := 0.0
var _map_t := 0.0
var _clock := 0.0
var _busy := false
var _fresh := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	var box := SubViewportContainer.new()
	box.stretch = true
	box.stretch_shrink = 2
	box.size = Vector2(1920, 1080)
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	box.add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.WHITE
	env.fog_enabled = false
	env.fog_light_color = Color.WHITE
	env.fog_density = 0.00012
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 100.0
	_cam.near = 5.0
	_cam.far = 6000.0
	_vp.add_child(_cam)
	_holder = Node3D.new()
	_vp.add_child(_holder)
	_mat_face = StandardMaterial3D.new()
	_mat_face.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_face.albedo_color = Color.WHITE
	_mat_face.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_line = StandardMaterial3D.new()
	_mat_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_line.albedo_color = Color.BLACK
	_mat_line.cull_mode = BaseMaterial3D.CULL_DISABLED
	var veil := ColorRect.new()
	veil.color = Color(1, 1, 1, 0.12)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_fade = ColorRect.new()
	_fade.color = Color(1, 1, 1, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_generate()


func _split(x0: int, y0: int, x1: int, y1: int) -> void:
	var w := x1 - x0
	var h := y1 - y0
	var cv := w >= 2 * MINR
	var ch := h >= 2 * MINR
	if (not cv and not ch) or (w * h < 2800 and randf() < 0.55):
		_leaves.append([x0, y0, x1, y1, false])
		return
	var vert := cv
	if cv and ch:
		vert = randf() < float(w) / float(w + h)
	if vert:
		var k := randi_range(x0 + MINR, x1 - MINR)
		_split(x0, y0, k, y1)
		_split(k, y0, x1, y1)
	else:
		var k2 := randi_range(y0 + MINR, y1 - MINR)
		_split(x0, y0, x1, k2)
		_split(x0, k2, x1, y1)


func _find(p: PackedInt32Array, a: int) -> int:
	while p[a] != a:
		a = p[a]
	return a


func _carve_door(vertical_line: bool, k: int, lo: int, hi: int) -> bool:
	var len_ := hi - lo
	if len_ < DOOR + 2:
		return false
	var st := randi_range(lo + 1, lo + len_ - DOOR - 1)
	for i in DOOR:
		var x := k if vertical_line else st + i
		var y := st + i if vertical_line else k
		_ty[y * _cols + x] = 0
		_door[y * _cols + x] = 1
	return true


func _generate() -> void:
	_map_t = 0.0
	for ch in _holder.get_children():
		ch.queue_free()
	_cols = GW
	_rows = GH
	_tile = 20.0
	_ty = PackedByteArray()
	_ty.resize(_cols * _rows)
	_ty.fill(1)
	_door = PackedByteArray()
	_door.resize(_cols * _rows)
	_leaves = []
	var cy := randi_range(40, GH - 1 - T_HALL - 40)
	var hx := randi_range(110, 160)
	_split(0, 0, GW - 1, cy)
	_leaves.append([0, cy, hx, cy + T_HALL, true])
	_split(hx, cy, GW - 1, cy + T_HALL)
	_split(0, cy + T_HALL, GW - 1, GH - 1)
	for lf in _leaves:
		for y in range(lf[1] + 1, lf[3]):
			for x in range(lf[0] + 1, lf[2]):
				_ty[y * _cols + x] = 0
	_make_doors()
	_make_furniture()
	_make_clear()
	_build_mesh()
	var ids: Array[int] = []
	for k in _clear.size():
		if _clear[k] == 1:
			ids.append(k)
	var s: int = ids[randi() % ids.size()]
	_pos = Vector2((s % _cols + 0.5) * _tile, (s / _cols + 0.5) * _tile)
	_route = PackedVector2Array()
	_cum = PackedFloat32Array()
	_s = 0.0
	_fresh = true


func _make_doors() -> void:
	var n := _leaves.size()
	var par := PackedInt32Array()
	par.resize(n)
	for i in n:
		par[i] = i
	var pairs: Array = []
	for i in n:
		for j in range(i + 1, n):
			var a: Array = _leaves[i]
			var b: Array = _leaves[j]
			var hall: bool = a[4] or b[4]
			if a[2] == b[0] or b[2] == a[0]:
				var k: int = a[2] if a[2] == b[0] else a[0]
				var lo: int = maxi(a[1], b[1]) + 1
				var hi: int = mini(a[3], b[3])
				if hi - lo >= DOOR + 2:
					pairs.append([i, j, true, k, lo, hi, hall])
			elif a[3] == b[1] or b[3] == a[1]:
				var k2: int = a[3] if a[3] == b[1] else a[1]
				var lo2: int = maxi(a[0], b[0]) + 1
				var hi2: int = mini(a[2], b[2])
				if hi2 - lo2 >= DOOR + 2:
					pairs.append([i, j, false, k2, lo2, hi2, hall])
	pairs.shuffle()
	pairs.sort_custom(func(p, q): return int(p[6]) > int(q[6]))
	for p in pairs:
		var ra := _find(par, p[0])
		var rb := _find(par, p[1])
		var want := ra != rb or randf() < (0.9 if p[6] else 0.25)
		if want and _carve_door(p[2], p[3], p[4], p[5]):
			par[ra] = rb


func _place(x: int, y: int, w: int, h: int, k: int, lf: Array) -> bool:
	if x < lf[0] + 1 or y < lf[1] + 1 or x + w > lf[2] or y + h > lf[3]:
		return false
	for yy in range(y - 4, y + h + 4):
		for xx in range(x - 4, x + w + 4):
			if xx >= 0 and yy >= 0 and xx < _cols and yy < _rows and _door[yy * _cols + xx] == 1:
				return false
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			if _ty[yy * _cols + xx] != 0:
				return false
	for yy in range(y, y + h):
		for xx in range(x, x + w):
			_ty[yy * _cols + xx] = k
	return true


func _make_furniture() -> void:
	for lf in _leaves:
		var x0: int = lf[0]
		var y0: int = lf[1]
		var x1: int = lf[2]
		var y1: int = lf[3]
		if lf[4] or x1 - x0 < 24 or y1 - y0 < 24:
			continue
		if randf() < 0.75:
			var ww := randi_range(5, 9)
			var wx := x0 + 1 if randf() < 0.5 else x1 - ww
			var wy := y0 + 1 if randf() < 0.5 else y1 - 3
			_place(wx, wy, ww, 3, 3, lf)
		if randf() < 0.6:
			var tw := randi_range(8, 12)
			var th := randi_range(5, 7)
			var tx := (x0 + x1) / 2 - tw / 2
			var ty := (y0 + y1) / 2 - th / 2
			if _place(tx, ty, tw, th, 2, lf):
				_place(tx + 1, ty - 3, 2, 2, 4, lf)
				_place(tx + tw - 3, ty - 3, 2, 2, 4, lf)
				_place(tx + 1, ty + th + 1, 2, 2, 4, lf)
				_place(tx + tw - 3, ty + th + 1, 2, 2, 4, lf)
		if randf() < 0.6:
			var ax := x0 + 1 if randf() < 0.5 else x1 - 4
			var ay := y0 + randi_range(8, maxi(9, y1 - y0 - 12))
			_place(ax, ay, 4, 4, 4, lf)


func _make_clear() -> void:
	var blocked := PackedByteArray()
	blocked.resize(_rows * _cols)
	for k in blocked.size():
		blocked[k] = 1 if _ty[k] != 0 else 0
	for rad in range(CLEAR, -1, -1):
		_clear = _largest(_dilate_inv(blocked, rad))
		var cnt := 0
		for v in _clear:
			cnt += v
		if cnt >= 800 or rad == 0:
			break


func _dilate_inv(src: PackedByteArray, rad: int) -> PackedByteArray:
	var tmp := PackedByteArray()
	tmp.resize(src.size())
	for r in _rows:
		for c in _cols:
			var hit := 0
			for dc in range(-rad, rad + 1):
				var cc := c + dc
				if cc >= 0 and cc < _cols and src[r * _cols + cc] != 0:
					hit = 1
					break
			tmp[r * _cols + c] = hit
	var out := PackedByteArray()
	out.resize(src.size())
	for r in _rows:
		for c in _cols:
			var hit := 0
			for dr in range(-rad, rad + 1):
				var rr := r + dr
				if rr >= 0 and rr < _rows and tmp[rr * _cols + c] != 0:
					hit = 1
					break
			out[r * _cols + c] = 1 - hit
	return out


func _largest(src: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(src.size())
	var best: Array[int] = []
	for k in src.size():
		if src[k] == 0 or seen[k] == 1:
			continue
		var comp: Array[int] = [k]
		seen[k] = 1
		var h := 0
		while h < comp.size():
			var cur: int = comp[h]
			h += 1
			var cx := cur % _cols
			var cy := cur / _cols
			for dd in DIRS.slice(0, 4):
				var nx: int = cx + dd.x
				var ny: int = cy + dd.y
				if nx < 0 or ny < 0 or nx >= _cols or ny >= _rows:
					continue
				var ni := ny * _cols + nx
				if src[ni] == 1 and seen[ni] == 0:
					seen[ni] = 1
					comp.append(ni)
		if comp.size() > best.size():
			best = comp
	var out := PackedByteArray()
	out.resize(src.size())
	for i in best:
		out[i] = 1
	return out


func _fh(k: int) -> float:
	if k == 3:
		return 200.0
	if k == 4:
		return 50.0
	return FURN_H


func _exposed(c: int, r: int, dc: int, dr: int, k: int) -> bool:
	var nc := c + dc
	var nr := r + dr
	if nc < 0 or nr < 0 or nc >= _cols or nr >= _rows:
		return false
	var nt := _ty[nr * _cols + nc]
	if k == 1:
		return nt == 0 or nt >= 2
	return nt == 0


func _strip(tri: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri.append_array(PackedVector3Array([a, b, c, a, c, d]))


func _flat(tri: PackedVector3Array, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	_strip(tri, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1))


func _quad(faces: PackedVector3Array, edges: PackedVector3Array, p0: Vector2, p1: Vector2, h: float, inset: Vector2, wall: bool) -> void:
	var a := Vector3(p0.x + inset.x, 0.0, p0.y + inset.y)
	var b := Vector3(p1.x + inset.x, 0.0, p1.y + inset.y)
	var up := Vector3(0.0, h, 0.0)
	faces.append_array(PackedVector3Array([a, b, b + up, a, b + up, a + up]))
	var o := Vector3(-inset.x * 0.6, 0.0, -inset.y * 0.6)
	var la := Vector3(p0.x, 0.0, p0.y) + o
	var lb := Vector3(p1.x, 0.0, p1.y) + o
	var u := (lb - la).normalized() * EDGE
	var w := Vector3(0.0, EDGE, 0.0)
	_strip(edges, la, lb, lb + w, la + w)
	_strip(edges, la + up - w, lb + up - w, lb + up, la + up)
	_strip(edges, la, la + u, la + u + up, la + up)
	_strip(edges, lb - u, lb, lb + up, lb - u + up)
	var inward := -o.normalized() * 5.0
	_strip(edges, la + up, lb + up, lb + up + inward, la + up + inward)
	var base := Vector3(0.0, 12.0, 0.0)
	_strip(edges, la + base, lb + base, lb + base + w, la + base + w)
	var span := la.distance_to(lb)
	if wall and span >= 150.0:
		var dir := (lb - la).normalized()
		var nrm := o.normalized()
		var cnt := int(span / 300.0) + 1
		for i in cnt:
			if randf() > 0.7:
				continue
			var cw := minf(110.0, span / float(cnt) * 0.6) * 0.5
			var cen := span * (float(i) + 0.5) / float(cnt)
			var w0 := la + dir * (cen - cw)
			var w1 := la + dir * (cen + cw)
			var pm := la + dir * cen
			var ya := Vector3(0.0, 95.0, 0.0)
			var yb := Vector3(0.0, 200.0, 0.0)
			var t := Vector3(0.0, 3.0, 0.0)
			var td := dir * 3.0
			_strip(edges, w0 + ya, w1 + ya, w1 + ya + t, w0 + ya + t)
			_strip(edges, w0 + yb - t, w1 + yb - t, w1 + yb, w0 + yb)
			_strip(edges, w0 + ya, w0 + ya + td, w0 + yb + td, w0 + yb)
			_strip(edges, w1 + ya - td, w1 + ya, w1 + yb, w1 + yb - td)
			_strip(edges, pm + ya - td * 0.5, pm + ya + td * 0.5, pm + yb + td * 0.5, pm + yb - td * 0.5)
			var sl := dir * 8.0
			var sy := Vector3(0.0, 95.0, 0.0)
			var dep := nrm * 9.0
			_strip(edges, w0 - sl + sy, w1 + sl + sy, w1 + sl + sy + dep, w0 - sl + sy + dep)


func _wall_faces(faces: PackedVector3Array, edges: PackedVector3Array, dc: int, dr: int) -> void:
	var horizontal := dr != 0
	var outer_n := _rows if horizontal else _cols
	var inner_n := _cols if horizontal else _rows
	for a in outer_n:
		var b := 0
		while b < inner_n:
			var c := b if horizontal else a
			var r := a if horizontal else b
			var k := _ty[r * _cols + c]
			if k >= 1 and _exposed(c, r, dc, dr, k):
				var b0 := b
				while b + 1 < inner_n:
					var c2 := b + 1 if horizontal else a
					var r2 := a if horizontal else b + 1
					if _ty[r2 * _cols + c2] != k or not _exposed(c2, r2, dc, dr, k):
						break
					b += 1
				var h := WALL_H if k == 1 else _fh(k)
				if horizontal:
					var z := float(r + (1 if dr > 0 else 0)) * _tile
					_quad(faces, edges, Vector2(b0 * _tile, z), Vector2((b + 1) * _tile, z), h, Vector2(0.0, -dr * 0.5), k == 1)
				else:
					var x := float(c + (1 if dc > 0 else 0)) * _tile
					_quad(faces, edges, Vector2(x, b0 * _tile), Vector2(x, (b + 1) * _tile), h, Vector2(-dc * 0.5, 0.0), k == 1)
			b += 1


func _build_mesh() -> void:
	var faces := PackedVector3Array()
	var edges := PackedVector3Array()
	_wall_faces(faces, edges, 0, -1)
	_wall_faces(faces, edges, 0, 1)
	_wall_faces(faces, edges, -1, 0)
	_wall_faces(faces, edges, 1, 0)
	for r in _rows:
		var c := 0
		while c < _cols:
			if _ty[r * _cols + c] >= 2:
				var kk := _ty[r * _cols + c]
				var c0 := c
				while c + 1 < _cols and _ty[r * _cols + c + 1] == kk:
					c += 1
				var y := _fh(kk) - 0.3
				var x0 := c0 * _tile
				var x1 := (c + 1) * _tile
				var z0 := r * _tile
				var z1 := (r + 1) * _tile
				faces.append_array(PackedVector3Array([Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]))
			c += 1
	var w := _cols * _tile
	var d := _rows * _tile
	var flo := PackedVector3Array()
	var cei := PackedVector3Array()
	for yy in [-1.0, WALL_H + 1.0]:
		var quad := PackedVector3Array([Vector3(0, yy, 0), Vector3(w, yy, 0), Vector3(w, yy, d), Vector3(0, yy, 0), Vector3(w, yy, d), Vector3(0, yy, d)])
		if yy < 0.0:
			flo.append_array(quad)
		else:
			cei.append_array(quad)
	for gx in range(0, int(w) + 1, 240):
		_flat(edges, gx - 4.0, 0.0, gx + 4.0, d, 2.0)
	for gz in range(0, int(d) + 1, 240):
		_flat(edges, 0.0, gz - 4.0, w, gz + 4.0, 2.0)
	for gx in range(0, int(w) + 1, 480):
		pass
	for gz in range(0, int(d) + 1, 480):
		pass
	var mesh := ArrayMesh.new()
	var arr3: Array = []
	arr3.resize(Mesh.ARRAY_MAX)
	arr3[Mesh.ARRAY_VERTEX] = edges
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr3)
	mesh.surface_set_material(0, _mat_line)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = faces
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(1, _mat_face)
	var si := 2
	for pair in [[flo, 0.72], [cei, 0.96]]:
		var ar: Array = []
		ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX] = pair[0]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ar)
		var m := _mat_face.duplicate() as StandardMaterial3D
		m.albedo_color = Color(pair[1], pair[1], pair[1])
		mesh.surface_set_material(si, m)
		si += 1
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_holder.add_child(mi)


func _nearest_clear(t: Vector2i) -> int:
	t = Vector2i(clampi(t.x, 0, _cols - 1), clampi(t.y, 0, _rows - 1))
	for rad in 12:
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				var x := t.x + dx
				var y := t.y + dy
				if x >= 0 and y >= 0 and x < _cols and y < _rows and _clear[y * _cols + x] == 1:
					return y * _cols + x
	return -1


func _pick_route() -> void:
	var si := _nearest_clear(Vector2i(int(_pos.x / _tile), int(_pos.y / _tile)))
	if si < 0:
		return
	var n := _cols * _rows
	var dist := PackedInt32Array()
	dist.resize(n)
	dist.fill(-1)
	var par := PackedInt32Array()
	par.resize(n)
	par.fill(-1)
	var q := PackedInt32Array()
	q.append(si)
	dist[si] = 0
	var head := 0
	while head < q.size():
		var cur := q[head]
		head += 1
		var cx := cur % _cols
		var cy := cur / _cols
		for dd in DIRS:
			var nx := cx + dd.x
			var ny := cy + dd.y
			if nx < 0 or ny < 0 or nx >= _cols or ny >= _rows:
				continue
			var ni := ny * _cols + nx
			if _clear[ni] == 0 or dist[ni] >= 0:
				continue
			if dd.x != 0 and dd.y != 0 and (_clear[cy * _cols + nx] == 0 or _clear[ny * _cols + cx] == 0):
				continue
			dist[ni] = dist[cur] + 1
			par[ni] = cur
			q.append(ni)
	var far := 0
	for i in q:
		far = maxi(far, dist[i])
	var lo := mini(60, far / 2)
	var cand: Array[int] = []
	for i in q:
		if dist[i] >= lo and dist[i] <= lo * 3:
			cand.append(i)
	if cand.size() < 1 or far < 8:
		_route = PackedVector2Array()
		return
	var target: int = cand[randi() % cand.size()]
	var pts := PackedVector2Array()
	var cur2 := target
	while cur2 >= 0:
		pts.append(Vector2((cur2 % _cols + 0.5) * _tile, (cur2 / _cols + 0.5) * _tile))
		cur2 = par[cur2]
	pts.reverse()
	for _pass in 2:
		var sm := PackedVector2Array()
		sm.resize(pts.size())
		for i in pts.size():
			var acc := Vector2.ZERO
			for k in range(-3, 4):
				acc += pts[clampi(i + k, 0, pts.size() - 1)]
			sm[i] = acc / 7.0
		pts = sm
	_route = pts
	if _fresh and pts.size() > 6:
		_yaw = (pts[6] - pts[0]).angle()
		_fresh = false
	_cum = PackedFloat32Array()
	_cum.resize(pts.size())
	for i in range(1, pts.size()):
		_cum[i] = _cum[i - 1] + pts[i].distance_to(pts[i - 1])
	_s = 0.0


func _at(s: float) -> Vector2:
	var n := _cum.size()
	if s >= _cum[n - 1]:
		return _route[n - 1]
	var i := clampi(_cum.bsearch(s), 1, n - 1)
	var span := maxf(_cum[i] - _cum[i - 1], 0.001)
	return _route[i - 1].lerp(_route[i], clampf((s - _cum[i - 1]) / span, 0.0, 1.0))


func _switch() -> void:
	_busy = true
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_callback(_generate)
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _busy = false)


func _teleport() -> void:
	var ids: Array[int] = []
	for k in _clear.size():
		if _clear[k] == 1:
			ids.append(k)
	var s: int = ids[randi() % ids.size()]
	_pos = Vector2((s % _cols + 0.5) * _tile, (s / _cols + 0.5) * _tile)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _busy:
		return
	_clock += delta
	_map_t += delta
	if _map_t > MAP_TIME:
		_switch()
		return
	if _route.size() < 2 or _s >= _cum[_cum.size() - 1] - 1.0:
		_pick_route()
		if _route.size() < 2:
			_teleport()
			return
	_s += SPEED * delta
	_pos = _at(_s)
	var look := _at(_s + 140.0)
	if _pos.distance_to(look) > 5.0:
		_yaw = lerp_angle(_yaw, (look - _pos).angle(), 1.0 - exp(-2.2 * delta))
	var yaw := _yaw + sin(_clock * 0.5) * 0.15
	_cam.position = Vector3(_pos.x, EYE_H + sin(_clock * 3.0) * 1.2, _pos.y)
	_cam.look_at(_cam.position + Vector3(cos(yaw), -0.6, sin(yaw)), Vector3.UP)
