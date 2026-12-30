extends RefCounted
## Lines things up with each other, with the pages and with the grid while they are drawn or moved.

const Tuning := preload("res://tuning.gd")

var c: Control
var guides: Array = []                   # thin lines that show what it lines up with: [from, to] on the note
var mark := Vector2.INF                  # the place it caught
var _xs := PackedFloat32Array()          # what can be lined up with, left to right and top to bottom
var _ys := PackedFloat32Array()
var _x_from := PackedFloat32Array()      # where that thing lies on the other axis, for the guides
var _x_to := PackedFloat32Array()
var _y_from := PackedFloat32Array()
var _y_to := PackedFloat32Array()
var _pts := PackedVector2Array()         # corners, ends and middles
var _edges: Array[PackedVector2Array] = []
var _for := -1                           # the drag this was gathered for


func setup(canvas: Control) -> void:
	c = canvas


static func on() -> bool:
	return Tuning.snap_on > 0.5 and not Input.is_key_pressed(KEY_CTRL) and not Input.is_key_pressed(KEY_ALT)


func reach() -> float:
	return Tuning.snap_px / maxf(c.zoom, 0.01)


func clear() -> void:
	guides = []
	mark = Vector2.INF
	_for = -1


# What is on the screen, once for every drag. `skip`: what is being moved itself.
func gather(drag: int, skip := {}) -> void:
	if _for == drag:
		return
	_for = drag
	_xs.clear()
	_ys.clear()
	_x_from.clear()
	_x_to.clear()
	_y_from.clear()
	_y_to.clear()
	_pts.clear()
	_edges = []
	var view := Rect2(c.origin, c.view_px / maxf(c.zoom, 0.01)).grow(20.0)
	var n := 0
	if Tuning.snap_things > 0.5:
		for it: Object in c.draw_order:
			if skip.has(it) or n > 400:
				continue
			if it is Stroke:
				if it.shape_type == "" or it.is_highlighter or not it.bounds.intersects(view):
					continue
				n += 1
				_take_shape(it)
			elif it is NoteText:
				if it.get_bounds().intersects(view):
					n += 1
					_take_box(it.get_bounds())
			elif it is NoteImage and not it.is_pdf_document_page():
				if it.get_bounds().intersects(view):
					n += 1
					_take_box(it.get_bounds())
	if Tuning.snap_pages > 0.5:
		for img: NoteImage in c._cached_pdf_pages:
			if img.rect.intersects(view) and not skip.has(img):
				_take_box(img.rect)


func _take_box(r: Rect2) -> void:
	for x: float in [r.position.x, r.get_center().x, r.end.x]:
		_xs.append(x)
		_x_from.append(r.position.y)
		_x_to.append(r.end.y)
	for y: float in [r.position.y, r.get_center().y, r.end.y]:
		_ys.append(y)
		_y_from.append(r.position.x)
		_y_to.append(r.end.x)
	for y in 3:
		for x in 3:
			_pts.append(r.position + r.size * Vector2(x, y) * 0.5)
	_edges.append(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]))


func _take_shape(s: Stroke) -> void:
	var own := PackedVector2Array()
	match s.shape_type:
		"line":
			own = PackedVector2Array([s.points[0], s.points[-1], (s.points[0] + s.points[-1]) * 0.5])
			_edges.append(PackedVector2Array([s.points[0], s.points[-1]]))
		"arrow":
			own = s.shape_control_points.duplicate()
			_edges.append(s.arrow_line())
		"rect", "grid", "coords":
			for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]:
				own.append(s.shape_center + (v * s.shape_half_size).rotated(s.shape_rotation))
			_edges.append(own.duplicate())
			for i in 4:
				own.append((own[i] + own[i + 1]) * 0.5)
			own.append(s.shape_center)
		"circle":
			for v: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP]:
				own.append(s.shape_center + (v * s.shape_half_size).rotated(s.shape_rotation))
			_edges.append(s.points)
		"triangle":
			var t := s.shape_control_points
			if t.size() >= 3:
				own = PackedVector2Array([t[0], t[1], t[2], (t[0] + t[1]) * 0.5, (t[1] + t[2]) * 0.5, (t[2] + t[0]) * 0.5])
				_edges.append(PackedVector2Array([t[0], t[1], t[2], t[0]]))
		"curve":
			if not s.shape_control_points.is_empty():
				own = PackedVector2Array([s.shape_control_points[0], s.shape_control_points[-1]])
			_edges.append(s.points)
	if own.is_empty():
		return
	_pts.append_array(own)
	var r := Rect2(own[0], Vector2.ZERO)
	for p in own:
		r = r.expand(p)
	for x: float in [r.position.x, r.get_center().x, r.end.x]:
		_xs.append(x)
		_x_from.append(r.position.y)
		_x_to.append(r.end.y)
	for y: float in [r.position.y, r.get_center().y, r.end.y]:
		_ys.append(y)
		_y_from.append(r.position.x)
		_y_to.append(r.end.x)


## A single point: the end of a line, the corner of a shape. First corners and ends of other things, then
## their outlines, then lining up with them, then the grid.
func point(p: Vector2, grid: bool) -> Vector2:
	guides = []
	mark = Vector2.INF
	if not on():
		return p
	var near := reach()
	var best := near
	var out := p
	for q in _pts:
		var d := q.distance_to(p)
		if d < best:
			best = d
			out = q
	if best < near:
		mark = out
		return out
	best = near * 0.8
	for e in _edges:
		for i in e.size() - 1:
			var a := e[i]
			var b := e[i + 1]
			if maxf(a.x, b.x) < p.x - near or minf(a.x, b.x) > p.x + near or maxf(a.y, b.y) < p.y - near or minf(a.y, b.y) > p.y + near:
				continue
			var q := Geometry2D.get_closest_point_to_segment(p, a, b)
			var d := q.distance_to(p)
			if d < best:
				best = d
				out = q
	if best < near * 0.8:
		mark = out
		return out
	var ix := _nearest(_xs, p.x, near * 0.7)
	var iy := _nearest(_ys, p.y, near * 0.7)
	if ix >= 0:
		out.x = _xs[ix]
	if iy >= 0:
		out.y = _ys[iy]
	if ix >= 0:
		guides.append([Vector2(out.x, minf(_x_from[ix], out.y)), Vector2(out.x, maxf(_x_to[ix], out.y))])
	if iy >= 0:
		guides.append([Vector2(minf(_y_from[iy], out.x), out.y), Vector2(maxf(_y_to[iy], out.x), out.y)])
	if grid and c.grid_spacing > 2.0:
		var s: float = c.grid_spacing
		if ix < 0:
			out.x = snappedf(p.x, s)
		if iy < 0:
			out.y = snappedf(p.y, s)
	return out


## How far a box that is moved has to go so that it lines up.
func box(r: Rect2, grid: bool) -> Vector2:
	guides = []
	mark = Vector2.INF
	if not on():
		return Vector2.ZERO
	var near := reach() * 0.8
	var by := Vector2.ZERO
	var got_x := -1
	var got_y := -1
	var best := near
	for x: float in [r.position.x, r.get_center().x, r.end.x]:
		var i := _nearest(_xs, x, best)
		if i >= 0:
			best = absf(_xs[i] - x)
			by.x = _xs[i] - x
			got_x = i
	best = near
	for y: float in [r.position.y, r.get_center().y, r.end.y]:
		var i := _nearest(_ys, y, best)
		if i >= 0:
			best = absf(_ys[i] - y)
			by.y = _ys[i] - y
			got_y = i
	if grid and c.grid_spacing > 2.0:
		var s: float = c.grid_spacing
		if got_x < 0:
			by.x = snappedf(r.position.x, s) - r.position.x
		if got_y < 0:
			by.y = snappedf(r.position.y, s) - r.position.y
	var now := Rect2(r.position + by, r.size)
	if got_x >= 0:
		guides.append([Vector2(_xs[got_x], minf(_x_from[got_x], now.position.y)), Vector2(_xs[got_x], maxf(_x_to[got_x], now.end.y))])
	if got_y >= 0:
		guides.append([Vector2(minf(_y_from[got_y], now.position.x), _ys[got_y]), Vector2(maxf(_y_to[got_y], now.end.x), _ys[got_y])])
	return by


## Turning catches at every eighth of a circle.
static func turn(angle: float) -> float:
	if not on() or Tuning.snap_turn < 0.5:
		return angle
	var to := snappedf(angle, PI * 0.25)
	return to if absf(angle - to) < deg_to_rad(2.5) else angle


static func _nearest(list: PackedFloat32Array, v: float, within: float) -> int:
	var at := -1
	for i in list.size():
		var d := absf(list[i] - v)
		if d < within:
			within = d
			at = i
	return at


func draw(on_what: CanvasItem) -> void:
	if guides.is_empty() and mark == Vector2.INF:
		return
	var col: Color = c._get_sel_accent(0.9)
	for g: Array in guides:
		var a: Vector2 = c.to_screen(g[0])
		var b: Vector2 = c.to_screen(g[1])
		if a.distance_to(b) > 1.0:
			on_what.draw_dashed_line(a, b, col, 1.5, 6.0, true, true)
	if mark != Vector2.INF:
		var m: Vector2 = c.to_screen(mark)
		on_what.draw_circle(m, 7.0, Color(col, 0.22), true, -1.0, true)
		on_what.draw_circle(m, 7.0, col, false, 1.5, true)
