extends RefCounted
## Turns formulas and measured points into a graph made of ordinary ink and text.

const Maths := preload("res://maths.gd")
const N := 700                           # places at which a curve is worked out

var error := ""
var strokes: Array[Stroke] = []
var texts: Array = []                    # [text, place, size, color, align]: 0 left, 1 middle, 2 right
var fit_text := ""
var _x0 := -5.0
var _x1 := 5.0
var _y0 := -5.0
var _y1 := 5.0
var _size := Vector2(480, 320)


## opts: size, x0, x1, y0, y1 (NAN for automatic), funcs [[text, color]], data (text), fit 0-3, grid, numbers,
## special, equal, ink, width
func build(o: Dictionary) -> bool:
	error = ""
	fit_text = ""
	strokes = []
	texts = []
	_size = o["size"]
	_x0 = o["x0"]
	_x1 = o["x1"]
	if not (_x1 > _x0):
		error = "The right end has to be larger than the left"
		return false
	var curves := []                     # [PackedVector2Array with NAN gaps, color, function or null]
	for f: Array in o["funcs"]:
		var t := str(f[0]).strip_edges()
		if t == "":
			continue
		var r := _curve(t, float(o.get("t1", TAU)))
		if r.is_empty():
			return false
		curves.append([r[0], f[1], r[1]])
	var pts := read_points(str(o.get("data", "")))
	var with_data := not pts.is_empty()
	if with_data:
		_x0 = INF
		_x1 = -INF
		for p in pts:
			_x0 = minf(_x0, p.x)
			_x1 = maxf(_x1, p.x)
		var pad := maxf((_x1 - _x0) * 0.08, 0.0001 if _x1 > _x0 else 1.0)
		_x0 = 0.0 if _x0 >= 0.0 and _x0 < (_x1 - _x0) * 0.6 else _x0 - pad
		_x1 += pad
		var fc := _fit(pts, int(o.get("fit", 0)))
		if fc.is_valid():
			var line := PackedVector2Array()
			for i in 201:
				var x := lerpf(_x0, _x1, i / 200.0)
				line.append(Vector2(x, fc.call(x)))
			curves.append([line, o["fit_color"], null])
	if curves.is_empty() and not with_data:
		error = ""
		return false
	_range_y(curves, pts, float(o["y0"]), float(o["y1"]))
	if o.get("equal", false):
		# One unit up is as long as one to the side.
		var mid := (_y0 + _y1) * 0.5
		var half := (_x1 - _x0) * _size.y / _size.x * 0.5
		_y0 = mid - half
		_y1 = mid + half
	_axes(o)
	for e: Array in curves:
		_ink(e[0], e[1], float(o["width"]))
		if o.get("special", false) and e[2] != null:
			_mark(e[2], e[1], o)
	for p in pts:
		if p.y >= _y0 and p.y <= _y1:
			_dot(_at(p), o["dot_color"], float(o["width"]) * 2.6)
	return true


func _at(p: Vector2) -> Vector2:
	return Vector2((p.x - _x0) / (_x1 - _x0) * _size.x, (1.0 - (p.y - _y0) / (_y1 - _y0)) * _size.y)


# y as a function of x, r = ... for polar ones, or two formulas for a path.
func _curve(t: String, t1: float) -> Array:
	var body := t
	var kind := "y"
	var eq := t.find("=")
	if eq >= 0:
		var left := t.substr(0, eq).strip_edges().to_lower()
		body = t.substr(eq + 1)
		if left == "r":
			kind = "r"
	var m := Maths.new()
	var out := PackedVector2Array()
	if kind == "r":
		if not m.parse(body, ["t"]):
			error = m.error
			return []
		for i in N + 1:
			var a := t1 * i / N
			var r := m.value({"t": a})
			out.append(Vector2.from_angle(a) * r if is_finite(r) else Vector2(NAN, NAN))
		return [out, null]
	var cut := _split(body)
	if cut > 0:
		var m2 := Maths.new()
		if not m.parse(body.substr(0, cut), ["t"]) or not m2.parse(body.substr(cut + 1), ["t"]):
			error = m.error if m.error != "" else m2.error
			return []
		for i in N + 1:
			var a := t1 * i / N
			var v := Vector2(m.value({"t": a}), m2.value({"t": a}))
			out.append(v if v.is_finite() else Vector2(NAN, NAN))
		return [out, null]
	if not m.parse(body, ["x"]):
		error = m.error
		return []
	var before := NAN
	for i in N + 1:
		var x := lerpf(_x0, _x1, float(i) / N)
		var y := m.value({"x": x})
		# A jump, as at the poles of tan x, is a gap and not a steep line.
		if is_finite(y) and is_finite(before) and i > 1:
			var mid := m.value({"x": x - (_x1 - _x0) / N * 0.5})
			var lo := minf(y, before)
			var hi := maxf(y, before)
			var tol := (hi - lo) * 0.5 + 1e-9
			if not is_finite(mid) or mid < lo - tol or mid > hi + tol or (hi - lo > 1e-6 and _jumps(m, x - (_x1 - _x0) / N, x, before, y)):
				out.append(Vector2(NAN, NAN))
		out.append(Vector2(x, y) if is_finite(y) else Vector2(NAN, NAN))
		before = y
	return [out, m]


# Whether the change between two places happens all at once.
func _jumps(m: Maths, a: float, b: float, ya: float, yb: float) -> bool:
	var whole := absf(yb - ya)
	if whole < (_x1 - _x0) / N * 40.0:
		return false
	for k in 12:
		var c := (a + b) * 0.5
		var yc := m.value({"x": c})
		if not is_finite(yc):
			return true
		if absf(yc - ya) > absf(yb - yc):
			b = c
			yb = yc
		else:
			a = c
			ya = yc
	return absf(yb - ya) > whole * 0.6


# The comma between two formulas, if there is one outside of brackets.
static func _split(t: String) -> int:
	var depth := 0
	for i in t.length():
		match t[i]:
			"(": depth += 1
			")": depth -= 1
			",", ";", "|":
				if depth == 0 and not (t[i] == "," and i > 0 and i + 1 < t.length() and t[i - 1].is_valid_int() and t[i + 1].is_valid_int()):
					return i
	return -1


## Points from pasted text: two numbers per line, apart by spaces, tabs, semicolons or commas.
static func read_points(t: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	for line in t.split("\n", false):
		var l := line.strip_edges().replace("\t", " ").replace(";", " ").replace("|", " ")
		if not l.contains(" "):
			l = l.replace(",", " ")
		else:
			l = l.replace(", ", " ").replace(",", ".")
		var v := l.split(" ", false)
		if v.size() >= 2 and v[0].is_valid_float() and v[1].is_valid_float():
			out.append(Vector2(v[0].to_float(), v[1].to_float()))
	return out


# 1 straight line, 2 parabola, 3 exponential. Least squares.
func _fit(pts: PackedVector2Array, kind: int) -> Callable:
	if kind == 0 or pts.size() < (3 if kind == 2 else 2):
		return Callable()
	var deg := 2 if kind == 2 else 1
	var k := deg + 1
	var a := []
	for i in k:
		var row := PackedFloat64Array()
		row.resize(k + 1)
		a.append(row)
	var mid := 0.0
	for p in pts:
		mid += p.x / pts.size()
	for p in pts:
		var y := p.y
		if kind == 3:
			if y <= 0.0:
				error = "An exponential curve needs values above zero"
				return Callable()
			y = log(y)
		for i in k:
			for j in k:
				a[i][j] += pow(p.x - mid, i + j)
			a[i][k] += y * pow(p.x - mid, i)
	for i in k:
		var best := i
		for j in range(i + 1, k):
			if absf(a[j][i]) > absf(a[best][i]):
				best = j
		var sw: PackedFloat64Array = a[i]
		a[i] = a[best]
		a[best] = sw
		if absf(a[i][i]) < 1e-12:
			return Callable()
		for j in k:
			if j != i:
				var f: float = a[j][i] / a[i][i]
				for n in range(i, k + 1):
					a[j][n] -= f * a[i][n]
	var b := PackedFloat64Array()
	for i in k:
		b.append(a[i][k] / a[i][i])
	var fc := func(x: float) -> float:
		var u := x - mid
		var y := b[0] + b[1] * u + (b[2] * u * u if deg == 2 else 0.0)
		return exp(y) if kind == 3 else y
	var mean := 0.0
	for p in pts:
		mean += p.y / pts.size()
	var tot := 0.0
	var res := 0.0
	for p in pts:
		tot += (p.y - mean) * (p.y - mean)
		res += pow(p.y - float(fc.call(p.x)), 2.0)
	var r2 := 1.0 - res / tot if tot > 0.0 else 1.0
	match kind:
		1: fit_text = "y = %s x%s" % [Maths.text(b[1], 4), _plus(b[0] - b[1] * mid)]
		2: fit_text = "y = %s x²%s x%s" % [Maths.text(b[2], 4), _plus(b[1] - 2.0 * b[2] * mid), _plus(b[0] - b[1] * mid + b[2] * mid * mid)]
		3: fit_text = "y = %s · e^(%s x)" % [Maths.text(exp(b[0] - b[1] * mid), 4), Maths.text(b[1], 4)]
	fit_text += "\nR² = " + Maths.text(r2, 4)
	return fc


static func _plus(v: float) -> String:
	return (" + " if v >= 0.0 else " - ") + Maths.text(absf(v), 4)


func _range_y(curves: Array, pts: PackedVector2Array, lo: float, hi: float) -> void:
	var ys := PackedFloat32Array()
	for e: Array in curves:
		for p: Vector2 in e[0]:
			if is_finite(p.y) and p.x >= _x0 and p.x <= _x1:
				ys.append(p.y)
	for p in pts:
		ys.append(p.y)
	if ys.is_empty():
		ys = PackedFloat32Array([-1.0, 1.0])
	ys.sort()
	var a := ys[0]
	var b := ys[-1]
	# A pole would push everything else flat: the outermost values are left out where they are far off.
	var q0 := ys[int(ys.size() * 0.06)]
	var q1 := ys[mini(ys.size() - 1, int(ys.size() * 0.94))]
	if pts.is_empty() and b - a > maxf(q1 - q0, 1e-6) * 3.0:
		var add := (q1 - q0) * 0.4
		a = maxf(a, q0 - add)
		b = minf(b, q1 + add)
	if b - a < 1e-9:
		a -= 1.0
		b += 1.0
	var pad := (b - a) * 0.08
	# Zero belongs in the picture unless it is far away.
	if a > 0.0 and a < (b - a) * 0.8:
		a = 0.0
	else:
		a -= pad
	if b < 0.0 and -b < (b - a) * 0.8:
		b = 0.0
	else:
		b += pad
	_y0 = lo if is_finite(lo) else a
	_y1 = hi if is_finite(hi) else b
	if _y1 <= _y0:
		_y1 = _y0 + 1.0


## A round step that divides a range into about n parts.
static func step_for(span: float, n: float) -> float:
	var raw := span / maxf(1.0, n)
	var p := pow(10.0, floorf(log(raw) / log(10.0)))
	for k: float in [1.0, 2.0, 5.0, 10.0]:
		if p * k >= raw * 0.999:
			return p * k
	return p * 10.0


func _axes(o: Dictionary) -> void:
	var ink: Color = o["ink"]
	# Light rather than thin: on a coarse screen a hairline would drop out.
	var soft := Color(0.76, 0.78, 0.82)
	var w := maxf(1.7, float(o["width"]) * 0.7)
	var fs: float = o.get("font", 13.0)
	var sx := step_for(_x1 - _x0, _size.x / 62.0)
	var sy := step_for(_y1 - _y0, _size.y / 46.0)
	var zero := _at(Vector2(clampf(0.0, _x0, _x1), clampf(0.0, _y0, _y1)))
	if o.get("grid", true):
		for v in _steps(_x0, _x1, sx):
			var x := _at(Vector2(v, 0)).x
			_line(Vector2(x, 0), Vector2(x, _size.y), soft, 1.35)
		for v in _steps(_y0, _y1, sy):
			var y := _at(Vector2(0, v)).y
			_line(Vector2(0, y), Vector2(_size.x, y), soft, 1.35)
	_line(Vector2(0, zero.y), Vector2(_size.x + 14.0, zero.y), ink, w, true)
	_line(Vector2(zero.x, _size.y), Vector2(zero.x, -14.0), ink, w, true)
	for v in _steps(_x0, _x1, sx):
		var x := _at(Vector2(v, 0)).x
		_line(Vector2(x, zero.y - 3.5), Vector2(x, zero.y + 3.5), ink, w)
		if o.get("numbers", true) and not is_zero_approx(v / sx):
			texts.append([Maths.text(snappedf(v, sx), 6), Vector2(x, zero.y + 5.0), fs, ink, 1])
	for v in _steps(_y0, _y1, sy):
		var y := _at(Vector2(0, v)).y
		_line(Vector2(zero.x - 3.5, y), Vector2(zero.x + 3.5, y), ink, w)
		if o.get("numbers", true) and not is_zero_approx(v / sy):
			texts.append([Maths.text(snappedf(v, sy), 6), Vector2(zero.x - 7.0, y - fs * 0.7), fs, ink, 2])


static func _steps(a: float, b: float, s: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	var k := ceilf(a / s - 1e-6)
	while k * s <= b + s * 1e-6 and out.size() < 200:
		out.append(k * s)
		k += 1.0
	return out


func _line(a: Vector2, b: Vector2, col: Color, w: float, arrow := false) -> void:
	var s := Stroke.new()
	s.color = Color(col, 1.0)
	s.points = PackedVector2Array([a, b])
	s.widths = PackedFloat32Array([w, w])
	strokes.append(s)
	if arrow:
		var d := (b - a).normalized() * 7.0
		var t := Stroke.new()
		t.color = s.color
		t.points = PackedVector2Array([b - d.rotated(0.45), b, b - d.rotated(-0.45)])
		t.widths = PackedFloat32Array([w, w, w])
		strokes.append(t)


func _dot(p: Vector2, col: Color, w: float) -> void:
	var s := Stroke.new()
	s.color = Color(col, 1.0)
	s.points = PackedVector2Array([p, p + Vector2(0.05, 0)])
	s.widths = PackedFloat32Array([w, w])
	strokes.append(s)


# The curve in as many pieces as it has, cut off at the edges and without points that change nothing.
func _ink(pts: PackedVector2Array, col: Color, w: float) -> void:
	var box := Rect2(Vector2.ZERO, _size)
	var run := PackedVector2Array()
	var last := Vector2(NAN, NAN)
	for p in pts:
		var q := _at(p) if is_finite(p.x) and is_finite(p.y) else Vector2(NAN, NAN)
		if is_finite(q.x):
			q = q.clamp(Vector2(-1e5, -1e5), Vector2(1e5, 1e5))
		if is_finite(q.x) and is_finite(last.x):
			var cut := _inside(last, q, box)
			if cut.is_empty():
				_finish(run, col, w)
				run = PackedVector2Array()
			else:
				if run.is_empty() or run[-1].distance_to(cut[0]) > 0.01:
					_finish(run, col, w)
					run = PackedVector2Array([cut[0]])
				run.append(cut[1])
		elif not run.is_empty():
			_finish(run, col, w)
			run = PackedVector2Array()
		last = q
	_finish(run, col, w)


static func _inside(a: Vector2, b: Vector2, r: Rect2) -> PackedVector2Array:
	var g := PackedVector2Array()
	preload("res://papers.gd")._clip(g, r, a, b)
	return g


func _finish(run: PackedVector2Array, col: Color, w: float) -> void:
	if run.size() < 2:
		return
	var keep := PackedVector2Array([run[0]])
	var from := 0
	for i in range(2, run.size()):
		var far := 0.0
		for k in range(from + 1, i):
			far = maxf(far, Geometry2D.get_closest_point_to_segment(run[k], run[from], run[i]).distance_to(run[k]))
		if far > 0.06 or i - from > 40:
			keep.append(run[i - 1])
			from = i - 1
	keep.append(run[-1])
	var s := Stroke.new()
	s.color = Color(col, 1.0)
	s.points = keep
	s.widths.resize(keep.size())
	s.widths.fill(w)
	strokes.append(s)


# Where the curve crosses zero and where it turns around.
func _mark(m: Maths, col: Color, o: Dictionary) -> void:
	var h := (_x1 - _x0) / N
	var seen: Array[Vector2] = []
	var f := func(x: float) -> float: return m.value({"x": x})
	var add := func(p: Vector2):
		if not p.is_finite() or p.y < _y0 or p.y > _y1 or seen.size() > 14:
			return
		for q in seen:
			if _at(q).distance_to(_at(p)) < 9.0:
				return
		seen.append(p)
		_dot(_at(p), col, float(o["width"]) * 2.4)
		for t: Array in texts:
			if int(t[4]) == 0 and absf(t[1].x - _at(p).x - 6.0) < 64.0 and absf(t[1].y - _at(p).y + float(o.get("font", 13.0)) * 1.6) < 15.0:
				return
		texts.append(["(%s, %s)" % [Maths.text(_near(p.x, h), 3), Maths.text(_near(p.y, (_y1 - _y0) / N), 3)], _at(p) + Vector2(6, -float(o.get("font", 13.0)) * 1.6), float(o.get("font", 13.0)) * 0.9, col, 0])
	for i in N:
		var a := _x0 + h * i
		var b := a + h
		var ya: float = f.call(a)
		var yb: float = f.call(b)
		if not is_finite(ya) or not is_finite(yb):
			continue
		if ya == 0.0 or ya * yb < 0.0:
			var l := a
			var r := b
			for k in 40:
				var c := (l + r) * 0.5
				if float(f.call(c)) * float(f.call(l)) <= 0.0 and float(f.call(l)) != 0.0:
					r = c
				else:
					l = c
			var x := a if ya == 0.0 else r
			# Near a pole the values grow instead of vanishing.
			if absf(f.call(x)) < maxf(absf(ya), absf(yb)) + 1e-9 and absf(f.call(x)) < (_y1 - _y0) * 0.01:
				add.call(Vector2(x, 0.0))
		var y0: float = f.call(a - h)
		if is_finite(y0) and (ya - y0) * (yb - ya) < 0.0 and absf(yb - ya) < (_y1 - _y0) * 0.2:
			var l := a - h
			var r := b
			var up := ya > y0
			for k in 50:
				var c1 := l + (r - l) / 3.0
				var c2 := r - (r - l) / 3.0
				if (float(f.call(c1)) < float(f.call(c2))) == up:
					l = c1
				else:
					r = c2
			add.call(Vector2((l + r) * 0.5, f.call((l + r) * 0.5)))


static func _near(v: float, tol: float) -> float:
	for s: float in [1.0, 0.5, 0.1]:
		if absf(v - snappedf(v, s)) < tol * 0.02:
			return snappedf(v, s)
	return v
