extends Control
## Tło menu: czarno-biała animacja 3D przelotu przez wnętrza map (ściany, meble, podłoga i sufit jako krawędzie).

const MAP_FILES := ["res://maps/map_01.txt", "res://maps/map_02.txt", "res://maps/map_03.txt"]
const WALL_H := 250.0
const FURN_H := 75.0
const EYE_H := 150.0
const SPEED := 170.0
const CLEAR := 8
const MAP_TIME := 45.0
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var _vp: SubViewport
var _cam: Camera3D
var _holder: Node3D
var _fade: ColorRect
var _mat_face: StandardMaterial3D
var _mat_line: StandardMaterial3D
var _cols := 0
var _rows := 0
var _tile := 12.0
var _ty := PackedByteArray()  # 0 podłoga, 1 ściana, 2 mebel, 3 ściana głęboko we wnętrzu (nie rysowana)
var _clear := PackedByteArray()
var _route := PackedVector2Array()
var _cum := PackedFloat32Array()
var _s := 0.0
var _pos := Vector2.ZERO
var _yaw := 0.0
var _map_i := 0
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
	env.fog_enabled = true
	env.fog_light_color = Color.WHITE
	env.fog_density = 0.0004
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 90.0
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
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_fade = ColorRect.new()
	_fade.color = Color(1, 1, 1, 0)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_load_map(randi() % MAP_FILES.size())


func _load_map(i: int) -> void:
	_map_i = i
	_map_t = 0.0
	for ch in _holder.get_children():
		ch.queue_free()
	_tile = 12.0
	var lines: Array[String] = []
	var f := FileAccess.open(MAP_FILES[i], FileAccess.READ)
	if f == null:
		return
	for line in f.get_as_text().split("\n"):
		var text := line.strip_edges(false, true)
		if text.begins_with("; tile_cm="):
			_tile = float(text.substr(10))
		if text.is_empty() or text.begins_with(";"):
			continue
		lines.append(text)
	_rows = lines.size()
	_cols = lines[0].length()
	_ty.resize(_rows * _cols)
	for r in _rows:
		for c in _cols:
			var ch := lines[r][c]
			_ty[r * _cols + c] = 1 if ch == "#" else (2 if ch == "F" or ch == "B" else 0)
	var open := PackedByteArray()
	open.resize(_rows * _cols)
	for k in open.size():
		open[k] = 1 if _ty[k] != 1 else 0
	var near_open := _dilate(open, 3)
	for k in _ty.size():
		if _ty[k] == 1 and near_open[k] == 0:
			_ty[k] = 3
	var blocked := PackedByteArray()
	blocked.resize(_rows * _cols)
	for k in blocked.size():
		blocked[k] = 1 if _ty[k] != 0 else 0
	for rad in range(CLEAR, -1, -1):
		var d := _dilate(blocked, rad)
		_clear = PackedByteArray()
		_clear.resize(d.size())
		var any := false
		for k in d.size():
			_clear[k] = 1 if d[k] == 0 else 0
			any = any or d[k] == 0
		if any:
			_clear = _largest(_clear)
			var cnt := 0
			for v in _clear:
				cnt += v
			if cnt >= 400 or rad == 0:
				break
	_build_mesh()
	var starts: Array[int] = []
	for k in _clear.size():
		if _clear[k] == 1:
			starts.append(k)
	var s: int = starts[randi() % starts.size()]
	_pos = Vector2((s % _cols + 0.5) * _tile, (s / _cols + 0.5) * _tile)
	_route = PackedVector2Array()
	_cum = PackedFloat32Array()
	_s = 0.0
	_fresh = true


func _dilate(src: PackedByteArray, rad: int) -> PackedByteArray:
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
			out[r * _cols + c] = hit
	return out


func _exposed(c: int, r: int, dc: int, dr: int, k: int) -> bool:
	var nc := c + dc
	var nr := r + dr
	if nc < 0 or nr < 0 or nc >= _cols or nr >= _rows:
		return false
	var nt := _ty[nr * _cols + nc]
	if k == 1:
		return nt == 0 or nt == 2
	return nt == 0


const EDGE := 1.2


func _strip(tri: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tri.append_array(PackedVector3Array([a, b, c, a, c, d]))


func _flat(tri: PackedVector3Array, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	_strip(tri, Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1))


func _quad(faces: PackedVector3Array, edges: PackedVector3Array, p0: Vector2, p1: Vector2, h: float, inset: Vector2) -> void:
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
	var base := Vector3(0.0, 12.0, 0.0)
	_strip(edges, la + base, lb + base, lb + base + w, la + base + w)
	var len2 := la.distance_to(lb)
	var n := int(len2 / 60.0)
	for k in range(1, n + 1):
		var q := la + (lb - la) * (float(k) / float(n + 1))
		_strip(edges, q, q + u, q + u + up, q + up)


func _wall_faces(faces: PackedVector3Array, lines: PackedVector3Array, dc: int, dr: int) -> void:
	var horizontal := dr != 0
	var outer_n := _rows if horizontal else _cols
	var inner_n := _cols if horizontal else _rows
	for a in outer_n:
		var b := 0
		while b < inner_n:
			var c := b if horizontal else a
			var r := a if horizontal else b
			var k := _ty[r * _cols + c]
			if (k == 1 or k == 2) and _exposed(c, r, dc, dr, k):
				var b0 := b
				while b + 1 < inner_n:
					var c2 := b + 1 if horizontal else a
					var r2 := a if horizontal else b + 1
					if _ty[r2 * _cols + c2] != k or not _exposed(c2, r2, dc, dr, k):
						break
					b += 1
				var h := WALL_H if k == 1 else FURN_H
				if horizontal:
					var z := float(r + (1 if dr > 0 else 0)) * _tile
					_quad(faces, lines, Vector2(b0 * _tile, z), Vector2((b + 1) * _tile, z), h, Vector2(0.0, -dr * 0.5))
				else:
					var x := float(c + (1 if dc > 0 else 0)) * _tile
					_quad(faces, lines, Vector2(x, b0 * _tile), Vector2(x, (b + 1) * _tile), h, Vector2(-dc * 0.5, 0.0))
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
			if _ty[r * _cols + c] == 2:
				var c0 := c
				while c + 1 < _cols and _ty[r * _cols + c + 1] == 2:
					c += 1
				var y := FURN_H - 0.3
				var x0 := c0 * _tile
				var x1 := (c + 1) * _tile
				var z0 := r * _tile
				var z1 := (r + 1) * _tile
				faces.append_array(PackedVector3Array([Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)]))
			c += 1
	var w := _cols * _tile
	var d := _rows * _tile
	for yy in [-0.5, WALL_H + 0.5]:
		faces.append_array(PackedVector3Array([Vector3(0, yy, 0), Vector3(w, yy, 0), Vector3(w, yy, d), Vector3(0, yy, 0), Vector3(w, yy, d), Vector3(0, yy, d)]))
	for gx in range(0, int(w) + 1, 60):
		_flat(edges, gx - 1.0, 0.0, gx + 1.0, d, 0.4)
	for gz in range(0, int(d) + 1, 60):
		_flat(edges, 0.0, gz - 1.0, w, gz + 1.0, 0.4)
	for gx in range(0, int(w) + 1, 120):
		_flat(edges, gx - 1.0, 0.0, gx + 1.0, d, WALL_H - 0.4)
	for gz in range(0, int(d) + 1, 120):
		_flat(edges, 0.0, gz - 1.0, w, gz + 1.0, WALL_H - 0.4)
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
	tw.tween_callback(func(): _load_map((_map_i + 1) % MAP_FILES.size()))
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	tw.tween_callback(func(): _busy = false)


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
	var yaw := _yaw + sin(_clock * 0.5) * 0.18
	_cam.position = Vector3(_pos.x, EYE_H + sin(_clock * 5.0) * 1.5, _pos.y)
	_cam.look_at(_cam.position + Vector3(cos(yaw), -0.04, sin(yaw)), Vector3.UP)


func _teleport() -> void:
	var ids: Array[int] = []
	for k in _clear.size():
		if _clear[k] == 1:
			ids.append(k)
	var s: int = ids[randi() % ids.size()]
	_pos = Vector2((s % _cols + 0.5) * _tile, (s / _cols + 0.5) * _tile)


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
