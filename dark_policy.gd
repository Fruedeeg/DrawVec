extends RefCounted
## The colors of a dark page, by what is painted: text, lines, areas, gradients. Pure functions, safe in threads.
## How to call it: INTERFACE.md. The same in Python for tries: dark_policy.py

const VERSION := 8       # counts up when colors change
const WRITER := 11       # counts up when the twins written by pdf_dark.gd turn out in another way


## Of everything that decides how a dark page looks. Here, because asking should not need all of pdf_dark.gd.
static func version() -> int:
	return WRITER * 1000 + VERSION


const TEXT := 0
const LINE := 1
const AREA := 2
const STOP := 3

const TOP := 0.60        # how light an area can get
const GROUND := 0.178    # the most light under white text: 4.6 : 1
const SHINE := 0.84      # how light yellow, green and cyan stay
const COLORFUL := 2.2    # how much a strong color counts beside lightness
const ENOUGH := 0.625     # as much light as a strong color needs to be read well. More: easier to read, but paler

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
const AREAS := 9         # TOP and SHINE, as set
const BRIGHT := 10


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
	return PackedFloat64Array([low, lab(Color(white, white, white)).x, a, b, float(look.get("colors", 1.0)), _bright(_rgb(low, a, b)), _bright(Color(white, white, white)), 1.14 * (1.0 - pow(_bright(Color.BLACK), 0.57)), 1.55 / float(look.get("contrast", 1.55)),
		float(look.get("areas", TOP)), float(look.get("shine", SHINE))])


static func _color(l: float, v: Vector3, s: PackedFloat64Array) -> Color:
	var t := 1.0 - 0.6 * clampf((l - s[LOW]) / (s[HIGH] - s[LOW]), 0.0, 1.0)
	return _rgb(l, v.y * s[COLORS] + s[TINT_A] * t, v.z * s[COLORS] + s[TINT_B] * t)


# ---------------------------------------------------------------- Lightness

# Strong and light: pink, orange
static func _vivid(v: Vector3) -> float:
	return _smooth(0.08, 0.16, Vector2(v.y, v.z).length()) * _smooth(0.60, 0.74, v.x)


# Hues (degrees) and how light the purest color of each is that a screen can show
const HUES: Array[float] = [-32.0, 29.2, 109.8, 142.5, 194.8, 264.1, 328.0]
const PURE: Array[float] = [0.702, 0.628, 0.968, 0.866, 0.905, 0.452, 0.702]


## 0..1: yellow, green and cyan are light by nature. A dark yellow is no yellow any more, it is olive. A dark blue is still blue.
static func _bright_hue(v: Vector3) -> float:
	var much := _smooth(0.088, 0.125, Vector2(v.y, v.z).length()) * _smooth(0.74, 0.84, v.x)
	if much <= 0.0:
		return 0.0
	var h := rad_to_deg(atan2(v.z, v.y))
	if h < HUES[0]:
		h += 360.0
	var i := 1
	while i < 6 and h > HUES[i]:
		i += 1
	return much * _smooth(0.70, 0.84, lerpf(PURE[i - 1], PURE[i], clampf((h - HUES[i - 1]) / (HUES[i] - HUES[i - 1]), 0.0, 1.0)))


# Yellow that gets darker looks greenish. A little towards orange it stays yellow.
static func _warm(v: Vector3, l: float) -> Vector3:
	var t := -deg_to_rad(13.0) * clampf(1.0 - absf(rad_to_deg(atan2(v.z, v.y)) - 108.0) / 30.0, 0.0, 1.0) * clampf((v.x - l) / 0.45, 0.0, 1.0)
	return Vector3(v.x, v.y * cos(t) - v.z * sin(t), v.y * sin(t) + v.z * cos(t))


static func _reddish(v: Vector3) -> float:
	return _smooth(0.0, 1.0, 1.0 - absf(rad_to_deg(atan2(v.z, v.y)) - 27.0) / 45.0)


# Red proper, not orange or pink
static func _red(v: Vector3) -> float:
	return _smooth(0.0, 0.6, 1.0 - absf(rad_to_deg(atan2(v.z, v.y)) - 28.0) / 25.0) * _strong(v)


static func _sized(a: float, b: float, size: float) -> float:
	return _smooth(log(a), log(b), log(maxf(size, 0.1)))


static func _strong(v: Vector3) -> float:
	return _smooth(0.05, 0.13, Vector2(v.y, v.z).length())


## 0..1: as easy to see on the dark paper as the color was on white. Color counts as well as lightness.
static func _turned(c: Color, v: Vector3, s: PackedFloat64Array) -> float:
	var f := clampf(1.14 * (1.0 - pow(_bright(c), 0.57)) / s[MOST], 0.0, 1.0)
	f = pow(pow(f, 8.0) + pow(COLORFUL * Vector2(v.y, v.z).length(), 8.0), 0.125)
	return pow(minf(f, 1.0), s[BEND])


## Lightness of a line or letter. A strong color gets no more light than reading needs, or a dark blue would end up pale.
static func _mark(f: float, v: Vector3, s: PackedFloat64Array, kind := TEXT) -> float:
	# Red turns to salmon sooner than blue turns pale.
	var e := pow(ENOUGH - (0.135 if kind == TEXT else 0.20) * _reddish(v) - (0.06 * _red(v) if kind == TEXT else 0.0), s[BEND])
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
	var l := lerpf(s[LOW], minf((lo + hi) * 0.5, s[HIGH]), minf(1.0, f * 50.0))
	return lerpf(l, maxf(l, s[BRIGHT]), _bright_hue(v))


## The same for an area: it gets less light, so that nothing glares and text on it stays easy to read
static func _calm(f: float, v: Vector3, s: PackedFloat64Array, size := 30.0, panel := 0.0) -> float:
	var l := s[LOW] + (s[AREAS] - s[LOW]) * pow(f, 0.65) + 0.14 * _vivid(v)
	# A strong color can stay about as light as it is, then dark red is still darker than red. Only the very dark ones need more light.
	l = lerpf(l, pow(pow(maxf(v.x, 0.0), 6.0) + pow(0.44, 6.0), 1.0 / 6.0), _strong(v) * (1.0 - _smooth(0.60, 0.72, v.x)))
	var y := _lum(_color(l, v, s))
	if y > GROUND:
		l *= pow(GROUND / y, 1.0 / 3.0)      # white text must be readable on it
	# Yellow, green, cyan stay light, with dark text on them. Very large ones a bit less.
	var yellow := clampf(2.0 - absf(rad_to_deg(atan2(v.z, v.y)) - 102.0) / 10.0, 0.0, 1.0)
	return lerpf(l, lerpf(s[BRIGHT], 0.70 + 0.07 * yellow, _sized(30.0, 110.0, size)), _bright_hue(v) * (1.0 - panel * (1.0 - _sized(50.0, 100.0, size))))


## An area on a dark ground, or a dark one with light text on it: stays, but never darker than the page and never glaring
static func _kept(l: float, s: PackedFloat64Array, size: float) -> float:
	var cap := lerpf(0.90, 0.56, _sized(24.0, 80.0, size))
	l = (log(1.0 + exp(cap * 14.0)) - log(1.0 + exp((cap - l) * 14.0))) / 14.0
	var far := _sized(60.0, 110.0, size)
	var soft := pow(pow(maxf(l, 0.0), 4.0) + pow(s[LOW] + lerpf(0.10, 0.05, far), 4.0), 0.25)
	# Near the paper a step that is seen, without moving the others.
	return maxf(soft, pow(pow(maxf(l, 0.0), 8.0) + pow(s[LOW] + lerpf(0.17, 0.05, far), 8.0), 0.125))


## A shaded shape: light stays light. shine: 1 with yellow, green or cyan in it
static func _dimmed(l: float, s: PackedFloat64Array, shine := 0.0, top := 0.0) -> float:
	return s[LOW] + 0.02 + (s[AREAS] - 0.05 + lerpf(top, 0.29, shine) - s[LOW]) * pow(l, 1.2)


## 1 on a shaded shape that was dimmed and not turned: what is lighter than it is a highlight
static func _lit(ground: Color, dark: Color, s: PackedFloat64Array) -> float:
	var v := lab(ground)
	var l := lab(dark).x
	var f := _turned(ground, v, s)
	var off := minf(absf(l - _calm(f, v, s)), minf(absf(l - _calm(f, v, s, 30.0, 1.0)), absf(l - _calm(f, v, s, 1000.0))))
	return _smooth(0.03, 0.08, off - absf(l - _dimmed(v.x, s))) * _smooth(0.35, 0.5, v.x)


## Moves the lightness as far as needed to be read as well as before
static func _readable(l: float, v: Vector3, c: Color, kind: int, ground: Color, dark: Color, s: PackedFloat64Array) -> float:
	var was := ratio(c, ground)
	var seen := apca(c, ground)
	var want := minf(4.6 if kind == TEXT else 3.0, was)
	# APCA sees no difference between two very dark colors.
	var need := minf(0.5 - (0.035 * _reddish(v) + 0.09 * _red(v)) * _strong(v) if kind == TEXT else 0.3, seen) * _smooth(0.08, 0.16, seen)
	if kind == AREA:
		need *= _smooth(1.8, 3.0, was)     # a light disc on a light plate has nothing to be read
	var here := _color(l, v, s)
	if ratio(here, dark) >= want and apca(here, dark) >= need:
		return l
	var top := _color(1.0, v, s)
	var least := 0.0 if kind == TEXT else 0.12
	var bottom := _color(least, v, s)
	var up := apca(top, dark)
	var down := apca(bottom, dark)
	var can_up := ratio(top, dark) >= want and up >= need
	# Black on a middling color has a low APCA, but it is better than white with 3 : 1.
	var can_down := ratio(bottom, dark) >= want and down >= (minf(need, 0.35) if kind == TEXT else need)
	if v.x < lab(ground).x:
		# Something dark on a dark ground: whether it turns light must not depend on how dark exactly it was.
		can_down = can_down and ratio(bottom, dark) >= lerpf(was, 3.0 if kind == TEXT else 2.5, _smooth(1.3, 1.8, was))
	var light := can_up and not can_down or up >= down and not can_down
	if l >= lab(dark).x:
		light = light or can_up or up >= 0.65 and ratio(top, dark) >= 4.0
	var near := l
	var far := 1.0 if light else least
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


# White lettering or a small white sign on a field of a strong color that stayed a color: it stays white, also where the
# field got a little lighter and dark would be read better. A logo, a banner and a button are made of the two.
static func _on_field(c: Color, v: Vector3, behind: Color, behind_dark: Color, s: PackedFloat64Array) -> bool:
	if v.x < 0.93 or _strong(v) > 0.3 or _strong(lab(behind)) < 0.9 or lab(behind_dark).x < s[LOW] + 0.2:
		return false
	return ratio(c, behind) >= 2.3 and ratio(c, behind_dark) >= 2.3


# ---------------------------------------------------------------- What others call

static func paper(look: Dictionary) -> Color:
	var s := _read(look)
	return _rgb(s[LOW], s[TINT_A], s[TINT_B])


## kind: 0 text, 1 line, 2 area. behind: what lies under it, behind_dark: what that became. size: how thick it is, in points.
## panel: 1 for an area with light text on it. opaque: nothing shines through it
static func paint(c: Color, kind: int, behind: Color, behind_dark: Color, look: Dictionary, size := -1.0, panel := 0.0, opaque := true) -> Color:
	var s := _read(look)
	var v := lab(c)
	if size < 0.0:
		size = 0.0 if kind < AREA else 1000.0
	if (kind != AREA or size < 40.0) and _on_field(c, v, behind, behind_dark, s):
		return _color(s[HIGH], v, s)
	if kind == LINE:
		size *= 0.5
	var big := 0.0 if kind == TEXT else _smooth(log(3.0), log(9.0), log(maxf(size, 0.1)))
	var held := _held(behind, behind_dark)
	var f := _turned(c, v, s)
	var out := 0.0
	# A flat area in the white of the paper is no highlight but a hole or a gap, cut out of what is under it.
	var cut := kind == AREA and opaque and minf(c.r, minf(c.g, c.b)) >= 0.985
	var shiny := _lit(behind, behind_dark, s) * _smooth(0.04, 0.12, v.x - lab(behind).x) if kind != TEXT and not cut else 0.0
	# Dark on something that stayed light: stays dark
	var there := lab(behind_dark).x
	var above := _smooth(0.58, 0.65, there) * _smooth(0.0, 0.1, lab(behind).x - v.x)
	if big > 0.0:
		# A white sheet on a dark slide, or a pale box on a frame that is a larger filled box itself
		var card := maxf(_sized(45.0, 75.0, size), _sized(8.0, 16.0, size) * _strong(lab(behind))) * _smooth(0.8, 0.95, v.x)
		var kept := _kept(v.x, s, size)
		# Black: ink while it is a symbol, a dark area with a visible edge when it is large, never a mid gray
		var black := (1.0 - _smooth(0.25, 0.45, v.x)) * (1.0 - _strong(v))
		var calm := _calm(f, v, s, size, panel)
		if black > 0.0:
			calm = lerpf(calm, lerpf(_mark(f, v, s, kind), s[LOW] + 0.16, _sized(17.0, 26.0, size)), black)
		calm = lerpf(calm, _dimmed(v.x, s), shiny)
		calm = lerpf(calm, minf(v.x, there), above)
		var l := lerpf(calm, kept, panel * (1.0 - _smooth(0.60, 0.72, v.x)))
		out += big * lerpf(l, kept, held * (1.0 - card))
	if big < 1.0:
		var r := ratio(c, behind)
		var stay := held * (1.0 - _smooth(2.2, 2.8, r))
		if v.x > lab(behind).x:
			# On a strong color a label goes like text. A thin fill is an arrowhead and goes like its line.
			var solid := _strong(lab(behind)) * _sized(3.0, 6.0, size)
			stay = _smooth(1.1, 1.4, r) if kind == TEXT else (_smooth(1.4, 2.2, r) if kind == LINE else _smooth(2.0 - 0.4 * solid, 2.7 - 0.5 * solid, r))
			# A cut-out on anything but a strong color: a sign only where it stands out well, else a gap.
			# Thin strokes are lettering or a drawing, never a gap.
			if cut and _strong(lab(behind)) < 0.9:
				stay = lerpf(stay, _smooth(2.4, 3.4, r), _sized(2.0, 4.0, size))
			stay = maxf(held, stay * (1.0 - _smooth(0.58, 0.70, lab(behind_dark).x)))
		var l := _mark(f, v, s, kind)
		if kind == AREA:
			# Lighter than its ground: gets darker than it, like a large one.
			l = lerpf(l, _calm(f, v, s), _smooth(0.0, 0.04, v.x - lab(behind).x))
			l = lerpf(l, _dimmed(v.x, s), shiny)
		l = lerpf(l, minf(v.x, s[HIGH]), stay)
		l = lerpf(l, minf(v.x, there), above)
		l = lerpf(l, _kept(v.x, s, size), panel * _strong(v) * (1.0 - _smooth(0.60, 0.72, v.x)))
		out += (1.0 - big) * _readable(l, v, c, kind, behind, behind_dark, s)
	# What had the color of its ground keeps the color of its ground: hidden text, the outline of a shape in its own color
	return _color(out, _warm(v, out), s).lerp(behind_dark, 1.0 - _smooth(0.015, 0.04, v.distance_to(lab(behind))))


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
	var shine := 0.0
	var most := 0.0
	var lo := Vector2(9, 9)
	var hi := Vector2(-9, -9)
	var darkest := 1.0
	var lightest := 0.0
	var tint := Vector2.ZERO
	for v in vs:
		var ab := Vector2(v.y, v.z)
		lo = lo.min(ab)
		hi = hi.max(ab)
		tint += ab / vs.size()
		darkest = minf(darkest, v.x)
		lightest = maxf(lightest, v.x)
		shine = maxf(shine, _bright_hue(v))
		most = maxf(most, Vector2(v.y, v.z).length())
	# Many colors: a colored map or a rainbow, they have to stay as bright as they can. One color: a shaded body, that is dimmed.
	var many := _smooth(0.12, 0.20, (hi - lo).length())
	shine = maxf(shine, many)
	var gray := 1.0 - _smooth(0.04, 0.08, most)      # soft shadows often end just before white
	var melts := 1.0 - _smooth(0.03 + 0.02 * gray, 0.06 + 0.04 * gray, d)
	if shape == 2:
		# A gray net that reaches the color of the page anywhere is a soft shadow.
		melts = maxf(melts, (1.0 - _smooth(0.05, 0.10, apart[int(apart.size() * 0.02)])) * gray)
	var held := _held(behind, behind_dark)
	# All of it light: a large light area like others. From dark to light: a round body, it needs its highlight.
	var pale := _smooth(0.78, 0.88, darkest)
	var wide := _smooth(0.55, 0.95, lightest - darkest)
	var top := lerpf(0.10 * _smooth(0.15, 0.35, lightest - darkest) + 0.16 * wide, -0.20, pale)
	for i in colors.size():
		var v := vs[i]
		var l := _dimmed(v.x, s, shine, top)
		if melts > 0.0:
			l = lerpf(l, lerpf(s[LOW] + (s[AREAS] + 0.25 * wide - s[LOW]) * pow(_turned(colors[i], v, s), 0.65), _kept(v.x, s, 30.0), held), melts)
		if shape == 1 and melts < 1.0:
			# A highlight in the middle of a ball stays about as much lighter than the rim as it was, or the ball goes flat.
			var rim := vs[-1].x
			var more := _smooth(0.12, 0.25, vs[0].x - rim) * (1.0 - pale) * (1.0 - many) * (1.0 - melts)
			l = lerpf(l, maxf(l, minf(_dimmed(rim, s, shine, top) + 0.8 * (v.x - rim), 0.90)), more)
		var k := 1.0 + 0.9 * _smooth(0.6, 0.95, v.x) * (1.0 - melts) * (1.0 - many) * (1.0 - 0.6 * pale)     # a light color looks paler in the dark
		# The white of a blue body becomes a dark blue, not a gray.
		var t := 0.4 * _smooth(0.6, 0.95, v.x) * (1.0 - melts) * (1.0 - many)
		v = _warm(v, l)
		out.append(_color(l, Vector3(v.x, v.y * k + tint.x * t, v.z * k + tint.y * t), s))
	return out


## The flat sides of one solid. The lighter a side is on the page, the lighter it stays.
static func faces(colors: PackedColorArray, look: Dictionary) -> PackedColorArray:
	var s := _read(look)
	var out := PackedColorArray()
	for c in colors:
		var v := lab(c)
		var l := lerpf(s[LOW] + 0.14, s[AREAS], clampf((v.x - 0.35) / 0.55, 0.0, 1.0))
		var k := 1.0 + 0.9 * _smooth(0.6, 0.95, v.x)     # a light color looks paler in the dark
		out.append(_color(l, _warm(Vector3(v.x, v.y * k, v.z * k), l), s))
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
	# The letters under it are light by now, so it can't be.
	var s := _read(look)
	var both := Color(c.r * behind.r, c.g * behind.g, c.b * behind.b)
	var v := lab(both)
	var l := lerpf(_calm(_turned(both, v, s), Vector3(0.0, v.y, v.z), s), 0.565, _bright_hue(v))
	var w := _color(l, _warm(v, l), s)
	var less := minf(1.0, pow(GROUND / maxf(_lum(w), 0.000001), 1.0 / 2.3))
	w = Color(w.r * less, w.g * less, w.b * less)
	# Black is no marker but ink.
	w = w.lerp(_color(_mark(_turned(both, v, s), v, s), v, s), (1.0 - _smooth(0.25, 0.45, v.x)) * (1.0 - _strong(v)))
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
		if k > 0 and _far(colors[keep[k - 1]], colors[keep[k]]) > 0.002:
			step.append(_far(colors[keep[k - 1]], colors[keep[k]]))
	# Only real steps count: the lines of a table are black, black, black, red, and no shape of many colors.
	return none if kinds.size() < 6 or not step.is_empty() and _middle(step) > (0.3 if tiles else 0.15) else keep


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
