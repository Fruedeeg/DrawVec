extends RefCounted
## The colors of a dark page, by what is painted: text, lines, areas, gradients. Pure functions, safe in threads.
## How to call it: INTERFACE.md. The same in Python for tries: dark_policy.py

const VERSION := 2       # counts up when colors change

const TEXT := 0
const LINE := 1
const AREA := 2
const STOP := 3

const TOP := 0.60        # how light an area can get
const COLORFUL := 2.2    # how much a strong color counts beside lightness
const ENOUGH := 0.605     # as much light as a strong color needs to be read well. More: easier to read, but paler

# What the settings say, worked out once per call
const LOW := 0           # how light the paper is (Oklab), and the text
const HIGH := 1
const TINT_A := 2
const TINT_B := 3
const COLORS := 4
const PAPER_Y := 5       # how bright the paper is, and the text
const TEXT_Y := 6
const MOST := 7
const BEND := 8


# ---------------------------------------------------------------- Colors

static func _lin(c: float) -> float:
	return c / 12.92 if c < 0.04045 else pow((c + 0.055) / 1.055, 2.4)


static func _srgb(c: float) -> float:
	return c * 12.92 if c < 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055


static func _smooth(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## How light, how much from green to red, how much from blue to yellow
static func lab(c: Color) -> Vector3:
	var r := _lin(clampf(c.r, 0.0, 1.0))
	var g := _lin(clampf(c.g, 0.0, 1.0))
	var b := _lin(clampf(c.b, 0.0, 1.0))
	var l := pow(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b, 1.0 / 3.0)
	var m := pow(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b, 1.0 / 3.0)
	var s := pow(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b, 1.0 / 3.0)
	return Vector3(0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s, 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s, 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


## Color of this lightness and hue. What a screen can't show moves towards gray of the same lightness.
static func _rgb(light: float, a: float, b: float) -> Color:
	light = clampf(light, 0.0, 1.0)
	var l := light + 0.3963377774 * a + 0.2158037573 * b
	var m := light - 0.1055613458 * a - 0.0638541728 * b
	var s := light - 0.0894841775 * a - 1.2914855480 * b
	l = l * l * l
	m = m * m * m
	s = s * s * s
	var r := 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
	var g := -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
	var u := -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
	var gray := light * light * light
	var hi := maxf(r, maxf(g, u))
	var lo := minf(r, minf(g, u))
	var t := 1.0
	if hi > 1.0:
		t = (1.0 - gray) / maxf(hi - gray, 0.0001)
	if lo < 0.0:
		t = minf(t, gray / maxf(gray - lo, 0.0001))
	return Color(_srgb(clampf(gray + (r - gray) * t, 0.0, 1.0)), _srgb(clampf(gray + (g - gray) * t, 0.0, 1.0)), _srgb(clampf(gray + (u - gray) * t, 0.0, 1.0))).clamp()


## How bright the eye finds it, as the contrast formula APCA wants it
static func _bright(c: Color) -> float:
	var y := 0.2126729 * pow(clampf(c.r, 0.0, 1.0), 2.4) + 0.7151522 * pow(clampf(c.g, 0.0, 1.0), 2.4) + 0.0721750 * pow(clampf(c.b, 0.0, 1.0), 2.4)
	return y + pow(maxf(0.022 - y, 0.0), 1.414)


## Contrast 0..1.08, whatever is lighter
static func apca(c: Color, ground: Color) -> float:
	var a := _bright(c)
	var b := _bright(ground)
	var d := 1.14 * (pow(b, 0.56) - pow(a, 0.57)) if b > a else 1.14 * (pow(a, 0.62) - pow(b, 0.65))
	return maxf(d - 0.027, 0.0)


static func _lum(c: Color) -> float:
	return 0.2126 * _lin(clampf(c.r, 0.0, 1.0)) + 0.7152 * _lin(clampf(c.g, 0.0, 1.0)) + 0.0722 * _lin(clampf(c.b, 0.0, 1.0))


## Contrast 1..21 like WCAG
static func ratio(c: Color, ground: Color) -> float:
	var a := _lum(c) + 0.05
	var b := _lum(ground) + 0.05
	return maxf(a / b, b / a)


# ---------------------------------------------------------------- Settings

static func _read(look: Dictionary) -> PackedFloat64Array:
	var gray := float(look.get("paper", 0.085))
	var white := float(look.get("text", 0.91))
	var low := lab(Color(gray, gray, gray)).x
	var a := 0.0
	var b := 0.0
	if look.get("tint") is Color:
		var t: Color = look["tint"]
		low = t.r if t.r > 0.0 else low
		a = t.g
		b = t.b
	return PackedFloat64Array([low, lab(Color(white, white, white)).x, a, b, float(look.get("colors", 1.0)), _bright(_rgb(low, a, b)), _bright(Color(white, white, white)), 1.14 * (1.0 - pow(_bright(Color.BLACK), 0.57)), 1.55 / float(look.get("contrast", 1.55))])


static func _color(l: float, v: Vector3, s: PackedFloat64Array) -> Color:
	var t := 1.0 - 0.6 * clampf((l - s[LOW]) / (s[HIGH] - s[LOW]), 0.0, 1.0)
	return _rgb(l, v.y * s[COLORS] + s[TINT_A] * t, v.z * s[COLORS] + s[TINT_B] * t)


# ---------------------------------------------------------------- Lightness

# Yellow, light green, pink: markers
static func _vivid(v: Vector3) -> float:
	return _smooth(0.10, 0.19, Vector2(v.y, v.z).length()) * _smooth(0.60, 0.74, v.x)


static func _strong(v: Vector3) -> float:
	return _smooth(0.05, 0.13, Vector2(v.y, v.z).length())


## 0..1: as easy to see on the dark paper as the color was on white. Color counts as well as lightness.
static func _turned(c: Color, v: Vector3, s: PackedFloat64Array) -> float:
	var f := clampf(1.14 * (1.0 - pow(_bright(c), 0.57)) / s[MOST], 0.0, 1.0)
	f = pow(pow(f, 8.0) + pow(COLORFUL * Vector2(v.y, v.z).length(), 8.0), 0.125)
	return pow(minf(f, 1.0), s[BEND])


## Lightness of a line or letter. A strong color gets no more light than reading needs, or a dark blue would end up pale.
static func _mark(f: float, v: Vector3, s: PackedFloat64Array) -> float:
	var e := pow(ENOUGH, s[BEND])
	f = lerpf(f, minf(f, e + (f - e) * 0.12), _strong(v))
	var y := pow(lerpf(pow(s[PAPER_Y], 0.62), pow(s[TEXT_Y], 0.62), f), 1.0 / 0.62)
	var lo := 0.0
	var hi := 1.0
	for i in 14:
		var m := (lo + hi) * 0.5
		if _bright(_color(m, v, s)) < y:
			lo = m
		else:
			hi = m
	return lerpf(s[LOW], minf((lo + hi) * 0.5, s[HIGH]), minf(1.0, f * 50.0))


## The same for an area: it gets less light, so that nothing glares and text on it stays easy to read
static func _calm(f: float, v: Vector3, s: PackedFloat64Array) -> float:
	# Yellow and light green need some light to stay what they are.
	return s[LOW] + (TOP - s[LOW]) * pow(f, 0.65) + 0.14 * _vivid(v)


## An area on a dark ground, or a dark one with light text on it: stays, but never darker than the page and never glaring
static func _kept(l: float, s: PackedFloat64Array) -> float:
	var cap := 0.53 + 0.03 * _smooth(0.6, 1.0, l)
	l = (log(1.0 + exp(cap * 14.0)) - log(1.0 + exp((cap - l) * 14.0))) / 14.0
	return pow(pow(maxf(l, 0.0), 4.0) + pow(s[LOW] + 0.05, 4.0), 0.25)


## Moves the lightness as far as needed to be read as well as before
static func _readable(l: float, v: Vector3, c: Color, kind: int, ground: Color, dark: Color, s: PackedFloat64Array) -> float:
	var was := ratio(c, ground)
	var seen := apca(c, ground)
	var want := minf(4.6 if kind == TEXT else 3.0, was)
	# APCA sees no difference between two very dark colors.
	var need := minf(0.5 if kind == TEXT else 0.3, seen) * _smooth(0.08, 0.16, seen)
	if kind == AREA:
		need *= _smooth(1.8, 3.0, was)     # a light disc on a light plate has nothing to be read
	var here := _color(l, v, s)
	if ratio(here, dark) >= want and apca(here, dark) >= need:
		return l
	var top := _color(1.0, v, s)
	var bottom := _color(0.12, v, s)
	var up := apca(top, dark)
	var down := apca(bottom, dark)
	var can_up := ratio(top, dark) >= want and up >= need
	var can_down := ratio(bottom, dark) >= want and down >= need
	if v.x < lab(ground).x:
		# Something dark on a dark ground: whether it turns light must not depend on how dark exactly it was.
		can_down = can_down and ratio(bottom, dark) >= lerpf(was, 3.0 if kind == TEXT else 2.5, _smooth(1.3, 1.8, was))
	var light := can_up and not can_down or up >= down and not can_down
	if l >= lab(dark).x:
		light = light or can_up or up >= 0.65
	var near := l
	var far := 1.0 if light else 0.12
	for i in 12:
		var m := (near + far) * 0.5
		var q := _color(m, v, s)
		if ratio(q, dark) >= want and apca(q, dark) >= need:
			far = m
		else:
			near = m
	return far


## 1 on a dark ground that stayed dark
static func _held(ground: Color, dark: Color) -> float:
	return (1.0 - _smooth(0.42, 0.54, lab(ground).x)) * (1.0 - _smooth(0.50, 0.60, lab(dark).x))


# ---------------------------------------------------------------- What others call

static func paper(look: Dictionary) -> Color:
	var s := _read(look)
	return _rgb(s[LOW], s[TINT_A], s[TINT_B])


## kind: 0 text, 1 line, 2 area. behind: what lies under it, behind_dark: what that became. size: how thick it is, in points.
## panel: 1 for an area with light text on it
static func paint(c: Color, kind: int, behind: Color, behind_dark: Color, look: Dictionary, size := -1.0, panel := 0.0) -> Color:
	var s := _read(look)
	var v := lab(c)
	if size < 0.0:
		size = 0.0 if kind < AREA else 1000.0
	if kind == LINE:
		size *= 0.5
	var big := 0.0 if kind == TEXT else _smooth(log(3.0), log(9.0), log(maxf(size, 0.1)))
	var held := _held(behind, behind_dark)
	var f := _turned(c, v, s)
	var out := 0.0
	if big > 0.0:
		var card := _smooth(log(50.0), log(100.0), log(size)) * _smooth(0.8, 0.95, v.x)     # a white sheet on a dark slide
		var kept := _kept(v.x, s) + 0.12 * _vivid(v)
		# Black: ink while it is a symbol, a dark area with a visible edge when it is large, never a mid gray
		var black := (1.0 - _smooth(0.25, 0.45, v.x)) * (1.0 - _strong(v))
		var calm := _calm(f, v, s)
		if black > 0.0:
			calm = lerpf(calm, lerpf(_mark(f, v, s), s[LOW] + 0.13, _smooth(log(14.0), log(40.0), log(size))), black)
		var l := lerpf(calm, kept, panel * (1.0 - _smooth(0.60, 0.72, v.x)))
		out += big * lerpf(l, kept, held * (1.0 - card))
	if big < 1.0:
		var r := ratio(c, behind)
		var stay := held * (1.0 - _smooth(2.2, 2.8, r))
		if v.x > lab(behind).x:
			stay = _smooth(1.1, 1.4, r) if kind == TEXT else (_smooth(1.4, 2.2, r) if kind == LINE else _smooth(2.4, 3.4, r))
			stay = maxf(held, stay * (1.0 - _smooth(0.58, 0.70, lab(behind_dark).x)))
		var l := _mark(f, v, s)
		if kind == AREA:
			# Lighter than its ground: gets darker than it, like a large one.
			l = lerpf(l, _calm(f, v, s), _smooth(0.0, 0.04, v.x - lab(behind).x))
		l = lerpf(l, minf(v.x, s[HIGH]), stay)
		l = lerpf(l, _kept(v.x, s), panel * _strong(v) * (1.0 - _smooth(0.60, 0.72, v.x)))
		out += (1.0 - big) * _readable(l, v, c, kind, behind, behind_dark, s)
	return _color(out, v, s)


## All colors of one gradient, in order. shape: 0 from one side to the other, 1 round (the last is outside), 2 any order
static func paint_ramp(colors: PackedColorArray, behind: Color, behind_dark: Color, look: Dictionary, shape := 0) -> PackedColorArray:
	var out := PackedColorArray()
	if colors.is_empty():
		return out
	var s := _read(look)
	var ground := lab(behind)
	var vs := PackedVector3Array()
	var apart := PackedFloat64Array()
	for c in colors:
		vs.append(lab(c))
		apart.append(vs[-1].distance_to(ground))
	var d := apart[-1]
	if shape == 0:
		d = minf(d, apart[0])
	elif shape == 2:
		apart.sort()
		d = apart[int(apart.size() * 0.3)]
	# One that ends in what is behind it goes on doing so. One with a border of its own is a shaded shape: light stays light.
	var melts := 1.0 - _smooth(0.03, 0.06, d)
	var held := _held(behind, behind_dark)
	for i in colors.size():
		var v := vs[i]
		var l := s[LOW] + 0.02 + (TOP - 0.05 - s[LOW]) * pow(v.x, 1.2)
		if melts > 0.0:
			l = lerpf(l, lerpf(_calm(_turned(colors[i], v, s), v, s), _kept(v.x, s), held), melts)
		var k := 1.0 + 0.9 * _smooth(0.6, 0.95, v.x) * (1.0 - melts)     # a light color looks paler in the dark
		out.append(_color(l, Vector3(v.x, v.y * k, v.z * k), s))
	return out


## Fills of a strong color all count as big as the biggest of that color on the page
static func shared(c: Color) -> bool:
	var v := lab(c)
	return Vector2(v.y, v.z).length() > 0.05


## What a see-through color looks like on this ground
static func flat(c: Color, alpha: float, behind: Color) -> Color:
	return Color(lerpf(behind.r, c.r, alpha), lerpf(behind.g, c.g, alpha), lerpf(behind.b, c.b, alpha))


## The color for /Screen that does in the dark what this one does with /Multiply on a light page
static func through(c: Color, behind: Color, behind_dark: Color, look: Dictionary) -> Color:
	var w := paint(Color(c.r * behind.r, c.g * behind.g, c.b * behind.b), AREA, behind, behind_dark, look)
	return Color(1.0 - (1.0 - w.r) / maxf(1.0 - behind_dark.r, 0.01), 1.0 - (1.0 - w.g) / maxf(1.0 - behind_dark.g, 0.01), 1.0 - (1.0 - w.b) / maxf(1.0 - behind_dark.b, 0.01)).clamp()


# ---------------------------------------------------------------- Shapes made of many pieces

## Shapes made of many flat fills: blends in strips, colored maps, surfaces. All objects of a page in the order they are painted:
## kinds, original colors, boxes (points on the page). Gives lists of numbers, each is one shape for paint_ramp(..., 2).
static func groups(kinds: PackedInt32Array, colors: PackedColorArray, boxes: Array[Rect2]) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	var n := kinds.size()
	var i := 0
	while i < n:
		if kinds[i] != AREA:
			i += 1
			continue
		var run := PackedInt32Array([i])
		var lines := PackedInt32Array()      # outlines of pieces, and whose
		var owners := PackedInt32Array()
		var box := boxes[i]
		var j := i + 1
		while j < n:
			if kinds[j] == LINE and _touch(boxes[j], box, 1.0):
				if _far(colors[j], colors[run[-1]]) <= 0.2:
					lines.append(j)
					owners.append(run[-1])
			elif kinds[j] == AREA and _touch(boxes[j], box, 1.0):
				run.append(j)
				box = box.merge(boxes[j])
			else:
				break
			j += 1
		i = j
		var keep := _pieces(run, colors, boxes, box)
		if keep.is_empty():
			continue
		var mine := {}
		for k in keep:
			mine[k] = true
		for k in lines.size():
			if mine.has(owners[k]):
				keep.append(lines[k])
		keep.sort()
		out.append(keep)
	return out


# Which of the fills in a row belong to one shape. Empty: they are none
static func _pieces(run: PackedInt32Array, colors: PackedColorArray, boxes: Array[Rect2], box: Rect2) -> PackedInt32Array:
	var none := PackedInt32Array()
	var n := run.size()
	if n < 6:
		return none
	# Pieces of one shape lie next to or on each other.
	var close := 0
	var sizes := PackedFloat64Array()
	var step := PackedFloat64Array()
	for k in n:
		sizes.append(_extent(boxes[run[k]]))
		if k > 0:
			step.append(_far(colors[run[k - 1]], colors[run[k]]))
		for q in range(maxi(0, k - 12), k):
			if _touch(boxes[run[q]], boxes[run[k]], 0.5):
				close += 1
				break
	if close < 0.8 * n:
		return none
	var most := clampf(3.0 * _middle(step), 0.03, 0.15)
	var whole := _extent(box)
	var tiles := n >= 30 and _middle(sizes) < whole / 20.0
	var keep := PackedInt32Array()
	var first := 0
	while first < n:
		var last := first
		while last < step.size() and step[last] <= most:
			last += 1
		var seen := {}
		for q in range(first, last + 1):
			seen[_key(colors[run[q]])] = true
		for q in range(first, last + 1):
			# A single color of another size belongs to something else.
			if seen.size() < 3:
				if tiles:
					if sizes[q] > whole / 5.0:
						continue
				elif not (first > 0 and _alike(boxes[run[q]], boxes[run[first - 1]]) or last + 1 < n and _alike(boxes[run[q]], boxes[run[last + 1]])):
					continue
			keep.append(run[q])
		first = last + 1
	if keep.size() < 6:
		return none
	step.clear()
	var kinds := {}
	for k in keep.size():
		kinds[_key(colors[keep[k]])] = true
		if k > 0:
			step.append(_far(colors[keep[k - 1]], colors[keep[k]]))
	return none if kinds.size() < 6 or _middle(step) > (0.3 if tiles else 0.15) else keep


static func _key(c: Color) -> Vector3i:
	return Vector3i(roundi(c.r * 1000.0), roundi(c.g * 1000.0), roundi(c.b * 1000.0))


static func _touch(a: Rect2, b: Rect2, room: float) -> bool:
	return a.position.x <= b.end.x + room and b.position.x <= a.end.x + room and a.position.y <= b.end.y + room and b.position.y <= a.end.y + room


static func _far(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


static func _middle(v: PackedFloat64Array) -> float:
	var s := v.duplicate()
	s.sort()
	return s[s.size() / 2]


static func _extent(b: Rect2) -> float:
	return maxf(b.size.x, 0.1) * maxf(b.size.y, 0.1)


static func _alike(a: Rect2, b: Rect2) -> bool:
	return maxf(a.size.x, b.size.x) < 1.3 * minf(a.size.x, b.size.x) + 1.0 and maxf(a.size.y, b.size.y) < 1.3 * minf(a.size.y, b.size.y) + 1.0
