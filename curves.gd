extends RefCounted
## Curves that turn an input, like how hard the pen is pressed, into a value. A curve is a list of points
## [in, out], both from 0 to 1. A third number of 1 makes a corner: the line goes straight there and on.
## Older ones are five heights at 0, 25, 50, 75 and 100 %.

const MOST := 12
const STEPS := 512
const CLOSEST := 0.001                   # how near two points may get
const READY := [
	["Even", [[0.0, 0.0], [1.0, 1.0]]],
	["Light Hand", [[0.0, 0.0], [0.25, 0.52], [0.55, 0.83], [1.0, 1.0]]],
	["Firm Hand", [[0.0, 0.0], [0.45, 0.17], [0.75, 0.48], [1.0, 1.0]]],
	["S-Curve", [[0.0, 0.0], [0.28, 0.1], [0.72, 0.9], [1.0, 1.0]]],
	["Quick Rise", [[0.0, 0.0], [0.12, 0.62], [0.4, 0.92], [1.0, 1.0]]],
	["Late Start", [[0.25, 0.0], [1.0, 1.0]]],
	["Never Zero", [[0.0, 0.3], [1.0, 1.0]]],
	["Early Full", [[0.0, 0.0], [0.6, 1.0]]],
	["Steps", [[0.0, 0.1], [0.32, 0.1], [0.34, 0.55], [0.65, 0.55], [0.67, 1.0], [1.0, 1.0]]],
	["Hill", [[0.0, 0.0], [0.5, 1.0], [1.0, 0.0]]],
	["Reversed", [[0.0, 1.0], [1.0, 0.0]]],
]

static var clip: Array = []              # a copied curve
static var own: Array = []               # curves someone kept
static var _tables := {}
static var _lock := Mutex.new()


static func is_curve(c: Variant) -> bool:
	return c is Array and (c.size() == 5 and c[0] is float or c.size() >= 2 and c[0] is Array)


## A valid curve, or an empty list.
static func tidy(c: Variant) -> Array:
	if not c is Array or c.size() < 2:
		return []
	if not c[0] is Array:
		return c.map(func(x: Variant) -> float: return snappedf(clampf(float(x), 0.0, 1.0), 0.01)) if c.size() == 5 else []
	var out := []
	for p: Variant in c:
		if p is Array and p.size() >= 2 and out.size() < MOST:
			out.append([snappedf(clampf(float(p[0]), 0.0, 1.0), 0.0001), snappedf(clampf(float(p[1]), 0.0, 1.0), 0.001)])
			if is_corner(p):
				out[-1].append(1)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out if out.size() >= 2 else []


static func is_corner(p: Array) -> bool:
	return p.size() > 2 and int(p[2]) == 1


## The points of a curve, also of an older one.
static func points(c: Array) -> Array:
	if c.is_empty():
		return [[0.0, 0.0], [1.0, 1.0]]
	if c[0] is Array:
		return c.duplicate(true)
	var out := []
	for i in 5:
		out.append([i * 0.25, float(c[i])])
	# Those that lie on the way between their neighbors anyway only stand in the way.
	for i in [3, 2, 1]:
		var a: Array = out[i - 1]
		var b: Array = out[i + 1] if i + 1 < out.size() else out[i]
		if absf(lerpf(a[1], b[1], (out[i][0] - a[0]) / maxf(b[0] - a[0], 0.001)) - out[i][1]) < 0.004:
			out.remove_at(i)
	return out


## Heights at even steps, smooth and never beyond the points.
static func table(c: Array) -> PackedFloat32Array:
	var key := c.hash()
	_lock.lock()
	var got: PackedFloat32Array = _tables.get(key, PackedFloat32Array())
	_lock.unlock()
	if not got.is_empty():
		return got
	var p := points(c)
	var n := p.size()
	var slope := PackedFloat32Array()
	for i in n - 1:
		slope.append((p[i + 1][1] - p[i][1]) / maxf(p[i + 1][0] - p[i][0], 0.0002))
	var lean := PackedFloat32Array()
	for i in n:
		if i == 0 or i == n - 1:
			lean.append(slope[0] if i == 0 else slope[n - 2])
		elif slope[i - 1] * slope[i] <= 0.0:
			lean.append(0.0)
		else:
			var h0: float = p[i][0] - p[i - 1][0]
			var h1: float = p[i + 1][0] - p[i][0]
			lean.append((h0 + h1) * 3.0 / ((2.0 * h1 + h0) / slope[i - 1] + (h1 + 2.0 * h0) / slope[i]))
	if n > 2:
		# The ends follow the bend of the rest.
		lean[0] = _end(slope[0], lean[1])
		lean[n - 1] = _end(slope[n - 2], lean[n - 2])
	# On both sides of a point the line leans the same way, but not at a corner. Between two corners it
	# is straight.
	var before := lean.duplicate()
	for i in n:
		if is_corner(p[i]):
			before[i] = slope[i - 1] if i > 0 else 0.0
			lean[i] = slope[i] if i < n - 1 else 0.0
	for i in n:
		# The other end of a line that comes from a corner bends in softly.
		if not is_corner(p[i]) and (i == 0 or i == n - 1):
			if n == 2 or is_corner(p[1 if i == 0 else n - 2]):
				before[i] = slope[n - 2]
				lean[i] = slope[0]
	var k := 0
	for s in STEPS + 1:
		var x := s / float(STEPS)
		while k < n - 2 and x > p[k + 1][0]:
			k += 1
		if x <= p[0][0]:
			got.append(p[0][1])
		elif x >= p[n - 1][0]:
			got.append(p[n - 1][1])
		else:
			var h: float = maxf(p[k + 1][0] - p[k][0], 0.0002)
			var t: float = clampf((x - p[k][0]) / h, 0.0, 1.0)
			var t2 := t * t
			var t3 := t2 * t
			got.append(clampf((2.0 * t3 - 3.0 * t2 + 1.0) * p[k][1] + (t3 - 2.0 * t2 + t) * h * lean[k] + (3.0 * t2 - 2.0 * t3) * p[k + 1][1] + (t3 - t2) * h * before[k + 1], 0.0, 1.0))
	_lock.lock()
	if _tables.size() > 200:
		_tables.clear()
	_tables[key] = got
	_lock.unlock()
	return got


static func _end(slope: float, next: float) -> float:
	var m := (3.0 * slope - next) * 0.5
	if m * slope <= 0.0:
		return 0.0
	return clampf(m, -3.0 * absf(slope), 3.0 * absf(slope))


static func at(tab: Variant, x: float) -> float:
	var n: int = tab.size() - 1
	var i := mini(n - 1, int(x * n))
	return lerpf(tab[i], tab[i + 1], x * n - i)


## Mirrored: what a light touch did, a firm one does now.
static func mirrored(c: Array) -> Array:
	var out := []
	for p: Array in points(c):
		p[0] = 1.0 - p[0]
		out.push_front(p)
	return out


static func upside_down(c: Array) -> Array:
	return points(c).map(func(p: Array) -> Array:
		p[1] = 1.0 - p[1]
		return p)
