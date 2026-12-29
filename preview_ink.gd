extends RefCounted
## Smooth ink for the note thumbnails, painted on a worker thread. Coverage is collected per color
## and mixed into the picture once, so joints and crossings stay clean.

var w := 0
var h := 0
var px := PackedByteArray()            # RGBA8 of the picture
var _cov := PackedByteArray()
var _col := Color.BLACK
var _alpha := 1.0
var _multiply := false
var _x0 := 1 << 30
var _y0 := 1 << 30
var _x1 := -1
var _y1 := -1


func begin(img: Image) -> void:
	w = img.get_width()
	h = img.get_height()
	px = img.get_data()
	_cov.resize(w * h)
	_cov.fill(0)


func finish(img: Image) -> void:
	flush()
	img.set_data(w, h, false, Image.FORMAT_RGBA8, px)


func set_ink(col: Color, alpha := 1.0, multiply := false) -> void:
	if col == _col and is_equal_approx(alpha, _alpha) and multiply == _multiply:
		return
	flush()
	_col = col
	_alpha = alpha
	_multiply = multiply


## Mixes what was collected into the picture.
func flush() -> void:
	if _x1 < _x0:
		return
	var r := _col.r * 255.0
	var g := _col.g * 255.0
	var b := _col.b * 255.0
	for y in range(_y0, _y1 + 1):
		var row := y * w
		for i in range(row + _x0, row + _x1 + 1):
			var c := _cov[i]
			if c == 0:
				continue
			_cov[i] = 0
			var a := c * _alpha / 255.0
			var o := i * 4
			if _multiply:
				px[o] = int(px[o] * (1.0 - a + a * _col.r) + 0.5)
				px[o + 1] = int(px[o + 1] * (1.0 - a + a * _col.g) + 0.5)
				px[o + 2] = int(px[o + 2] * (1.0 - a + a * _col.b) + 0.5)
			else:
				px[o] = int(px[o] + (r - px[o]) * a + 0.5)
				px[o + 1] = int(px[o + 1] + (g - px[o + 1]) * a + 0.5)
				px[o + 2] = int(px[o + 2] + (b - px[o + 2]) * a + 0.5)
	_x0 = 1 << 30
	_y0 = 1 << 30
	_x1 = -1
	_y1 = -1


func _touch(x0: int, y0: int, x1: int, y1: int) -> void:
	_x0 = mini(_x0, x0)
	_y0 = mini(_y0, y0)
	_x1 = maxi(_x1, x1)
	_y1 = maxi(_y1, y1)


## A line with its own thickness per point, in picture coordinates.
func line(pts: PackedVector2Array, radii: PackedFloat32Array) -> void:
	var n := pts.size()
	if n == 0:
		return
	var last := pts[0]
	if n == 1:
		_segment(last, last, radii[0])
		return
	for i in range(1, n):
		var p := pts[i]
		var r := radii[i]
		if i < n - 1 and p.distance_squared_to(last) < maxf(0.7, r * r * 0.12):
			continue
		var d := p.distance_to(last)
		var parts := maxi(1, ceili(d / 14.0))
		var a := last
		for k in range(1, parts + 1):
			var b := last.lerp(p, float(k) / parts)
			_segment(a, b, r)
			a = b
		last = p


func _segment(a: Vector2, b: Vector2, radius: float) -> void:
	var r := maxf(radius, 0.5)
	var full := 255.0 * clampf(radius / 0.5, 0.45, 1.0)
	var reach := r + 0.5
	var x0 := maxi(0, floori(minf(a.x, b.x) - reach))
	var x1 := mini(w - 1, ceili(maxf(a.x, b.x) + reach))
	var y0 := maxi(0, floori(minf(a.y, b.y) - reach))
	var y1 := mini(h - 1, ceili(maxf(a.y, b.y) + reach))
	if x1 < x0 or y1 < y0:
		return
	_touch(x0, y0, x1, y1)
	var dx := b.x - a.x
	var dy := b.y - a.y
	var len2 := dx * dx + dy * dy
	var inv := 1.0 / len2 if len2 > 0.0001 else 0.0
	var out2 := reach * reach
	var in2 := maxf(0.0, r - 0.5) * maxf(0.0, r - 0.5)
	for y in range(y0, y1 + 1):
		var py := y + 0.5 - a.y
		var row := y * w
		for x in range(x0, x1 + 1):
			var qx := x + 0.5 - a.x
			var t := clampf((qx * dx + py * dy) * inv, 0.0, 1.0)
			var ex := qx - dx * t
			var ey := py - dy * t
			var d2 := ex * ex + ey * ey
			if d2 >= out2:
				continue
			var c := int(full if d2 <= in2 else full * (reach - sqrt(d2)))
			if c > _cov[row + x]:
				_cov[row + x] = c


func polygon(poly: PackedVector2Array) -> void:
	var n := poly.size()
	if n < 3:
		return
	var lo := poly[0].y
	var hi := lo
	for p in poly:
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
	var y0 := clampi(floori(lo), 0, h - 1)
	var y1 := clampi(ceili(hi), 0, h - 1)
	if hi < 0.0 or lo > h:
		return
	var sum := PackedFloat32Array()
	sum.resize(w)
	var xs := PackedFloat32Array()
	for y in range(y0, y1 + 1):
		sum.fill(0.0)
		var any := false
		for sub in 3:
			var sy := y + (sub + 0.5) / 3.0
			xs.clear()
			var j := n - 1
			for i in n:
				var a := poly[i]
				var b := poly[j]
				if (a.y > sy) != (b.y > sy):
					xs.append(a.x + (sy - a.y) / (b.y - a.y) * (b.x - a.x))
				j = i
			xs.sort()
			var k := 0
			while k + 1 < xs.size():
				var l := clampf(xs[k], 0.0, w)
				var r := clampf(xs[k + 1], 0.0, w)
				k += 2
				if r <= l:
					continue
				any = true
				var li := int(l)
				var ri := mini(int(r), w - 1)
				if li == ri:
					sum[li] += (r - l) / 3.0
					continue
				if li < w:
					sum[li] += (li + 1.0 - l) / 3.0
				for x in range(li + 1, ri):
					sum[x] += 1.0 / 3.0
				sum[ri] += (r - ri) / 3.0
		if not any:
			continue
		_touch(0, y, w - 1, y)
		var row := y * w
		for x in w:
			if sum[x] > 0.0:
				var c := mini(255, int(sum[x] * 255.0))
				if c > _cov[row + x]:
					_cov[row + x] = c


## Points and widths of a stored stroke, either form, moved into picture coordinates.
static func from_dict(d: Dictionary, scale: float, off: Vector2) -> Array:
	var raw: Array = d.get("pts", [])
	var pts := PackedVector2Array()
	var rad := PackedFloat32Array()
	if raw.is_empty():
		return [pts, rad]
	if raw.has(null):
		raw = raw.map(func(v: Variant) -> Variant: return 2.0 if v == null else v)
	if raw[0] is Array:
		var r := float(d.get("base_w", 3.0)) * scale * 0.5
		for p in raw:
			if p is Array and p.size() >= 2:
				pts.append(Vector2(float(p[0]), float(p[1])) * scale + off)
				rad.append(r)
	else:
		for i in range(0, raw.size() - 2, 3):
			pts.append(Vector2(float(raw[i]), float(raw[i + 1])) * scale + off)
			rad.append(float(raw[i + 2]) * scale * 0.5)
	return [pts, rad]
