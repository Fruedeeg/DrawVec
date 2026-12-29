extends RefCounted
## The tool in your hand: a picture of a pen whose tip is exactly where the ink comes out, mouse pointers
## to go with it, and what falls off while drawing (pen_trail.gd). All of it comes from the theme or the
## settings, see theme_parts.gd.

const More := preload("res://more_themes.gd")
const Stage := preload("res://theme_stage.gd")
const Skins := preload("res://control_skins.gd")

static var kind := ""                    # "" only the outline of the brush
static var pointer := ""
static var pal: Dictionary = {}
static var size := 1.0
static var alpha := 1.0
static var writing := 1.0                # how clear it is while a line is drawn, 0 hides it
static var mono := false                # below an effect with few shades: black and white is clearest
static var _set_for := ""


# A pixel picture leaning to the upper right, with its tip in the lower left corner.
const PIX := {
	"pixelpen": ["..........oo..", ".........oPPo.", "........oPPPPo", ".......oGPPPo.", "......oYGPPo..", ".....oYYyGo...", "....oYYyyo....", "...oYYyyo.....", "..oYYyyo......", ".oWYyyo.......", ".oWWyo........", "oIWWo.........", "IIoo..........", "I............."],
	"pickaxe": ["...oooooo.....", "..oGGGGGGoo...", "...ooooGGGGo..", ".......ooGGGo.", ".......obooGGo", "......obBo.oGo", ".....obBo..oGo", "....obBo...oGo", "...obBo....oGo", "..obBo......o.", ".obBo.........", "oIBo..........", "IIo...........", "I............."],
	"spoon": ["..........ooo.", ".........oGGGo", ".........oGWGo", ".........oGGGo", "........oGooo.", ".......oGo....", "......oGo.....", ".....oGo......", "....oGo.......", "...oGo........", "..oGo.........", ".oIo..........", "oIo...........", "I............."],
	"twig": ["........ll....", ".......lLLl.ll", "........lLoLLl", ".........oBol.", "........oBo...", ".ll....oBo....", "lLLl..oBbo....", ".lLoo.oBo.....", "...oBoBo......", "....oBbo......", "...oBbo.......", "..oIbo........", ".oIIo.........", "oIoo.........."],
	"glove": ["..............", "......ooooo...", "....ooWWWWWo..", "...oWWWWWWWWo.", "..oWWoWWWWWWWo", ".oWWoWWoWWWWWo", ".oWoWWoWWoWWWo", ".oWoWoWWoWWWWo", ".oWWoWWoWWWWo.", ".oWWWooWWWWo..", "oWWooooooooo..", "oWWoRRRRRRo...", "IWo.oooooo....", "Io............"]
}
const TINT := {"o": "1a1c2c", "W": "f4f4f4", "G": "b9c4d0", "Y": "ffcd75", "y": "ef9a4a", "P": "e0708a", "B": "a3714a", "b": "6f4527", "l": "5f9a4a", "L": "8cc063", "R": "e0214a"}

static var _tex := {}


static func use(k: String, theme: Dictionary) -> void:
	kind = k
	pal = theme


static func _pixels(rows: Array, extra: Dictionary) -> ImageTexture:
	var key := str(rows).hash() ^ str(extra).hash()
	if not _tex.has(key):
		if _tex.size() > 60:
			_tex.clear()
		var cols := {}
		for k: String in TINT:
			cols[k] = Color.html(TINT[k])
		cols.merge(extra, true)
		_tex[key] = ImageTexture.create_from_image(More._image(rows, cols, 1))
	return _tex[key]


static func _box(ci: CanvasItem, r: Rect2, col: Color, rad := 0.0, rim := Color.TRANSPARENT, bw := 0.0) -> void:
	Skins._box(ci, r, col, rad, rim, bw)


## at: the tip. lean: tilt of a real pen or zero. what: "pen", "marker" or "eraser".
static func draw(ci: CanvasItem, at: Vector2, ink: Color, lean: Vector2, left: bool, busy: bool, what := "pen") -> bool:
	if kind == "" or (busy and writing <= 0.0):
		return false
	var a := alpha * (writing if busy else 1.0)
	var turn := -0.66 if left else 0.66
	if lean.length() > 0.12:
		turn = lean.angle() + PI * 0.5
	if what == "eraser":
		_eraser(ci, at, turn, a)
		return true
	if PIX.has(kind):
		var u := More.px() * size * (1.5 if mono else 1.0)
		var paint := {"I": Color(ink, 1.0)}
		if mono:
			paint.merge({"o": Color.BLACK, "W": Color.WHITE, "G": Color.WHITE, "Y": Color.WHITE, "y": Color("c0c0c0"), "P": Color.WHITE, "B": Color.WHITE, "b": Color("c0c0c0"), "R": Color.WHITE, "l": Color.WHITE, "L": Color("c0c0c0")})
		var t := _pixels(PIX[kind], paint)
		# Pixels do not turn, they stay upright.
		ci.draw_set_transform(at.round(), 0.0, Vector2(-u if left else u, u))
		ci.draw_texture_rect(t, Rect2(0, -14, 14, 14), false, Color(1, 1, 1, a))
		ci.draw_set_transform(Vector2.ZERO)
		return true
	ci.draw_set_transform(at, turn, Vector2.ONE * size)
	_vector(ci, ink, a)
	ci.draw_set_transform(Vector2.ZERO)
	if kind in ["dot", "reticle", "caret"]:
		ci.draw_set_transform(at, 0.0, Vector2.ONE * size)
		_flat(ci, ink, a)
		ci.draw_set_transform(Vector2.ZERO)
	return true


static func _tri(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([a, b, c]), col)


# The tip is at zero, the pen goes up from there.
static func _vector(ci: CanvasItem, ink: Color, a: float) -> void:
	var light := bool(pal.get("is_light", true))
	var o := Color(0.10, 0.10, 0.13, 0.9 * a)
	var acc := Color(Color(pal.get("accent", Color.SKY_BLUE)), a)
	var c := Color(ink, a)
	match kind:
		"stylus":
			_box(ci, Rect2(-4, -66, 8, 54), Color(0.96, 0.96, 0.96, a), 3, Color(0.45, 0.45, 0.45, a), 1)
			_tri(ci, Vector2.ZERO, Vector2(-4, -13), Vector2(4, -13), Color(0.80, 0.80, 0.80, a))
			_tri(ci, Vector2.ZERO, Vector2(-1.4, -4.5), Vector2(1.4, -4.5), c)
			ci.draw_polyline([Vector2(-4, -13), Vector2.ZERO, Vector2(4, -13)], Color(0.45, 0.45, 0.45, a), 1.0, true)
		"ballpoint":
			_tri(ci, Vector2.ZERO, Vector2(-3.4, -12), Vector2(3.4, -12), Color(0.82, 0.70, 0.40, a))
			ci.draw_circle(Vector2(0, -0.6), 1.3, c, true, -1.0, true)
			_box(ci, Rect2(-4, -52, 8, 41), Color(0.93, 0.95, 0.97, 0.85 * a), 1, o, 1)
			ci.draw_rect(Rect2(-1.2, -50, 2.4, 38), Color(ink, 0.75 * a))
			_box(ci, Rect2(-4.6, -68, 9.2, 18), c, 2, o, 1)
			_box(ci, Rect2(3.6, -66, 2.4, 22), c.lightened(0.2), 1, o, 1)
		"pencil":
			_tri(ci, Vector2.ZERO, Vector2(-5, -15), Vector2(5, -15), Color(0.95, 0.83, 0.64, a))
			_tri(ci, Vector2.ZERO, Vector2(-1.9, -5.6), Vector2(1.9, -5.6), c)
			for i in 3:
				ci.draw_rect(Rect2(-5 + i * 3.4, -56, 3.4, 42), [Color(0.94, 0.70, 0.16, a), Color(0.98, 0.80, 0.30, a), Color(0.80, 0.54, 0.10, a)][i])
			ci.draw_rect(Rect2(-5.4, -62, 10.8, 6.5), Color(0.75, 0.78, 0.82, a))
			ci.draw_rect(Rect2(-5.4, -60, 10.8, 1.2), Color(0.5, 0.53, 0.58, a))
			_box(ci, Rect2(-5, -69, 10, 8), Color(0.92, 0.50, 0.55, a), 3)
			ci.draw_polyline([Vector2(-5, -61), Vector2(-5, -15), Vector2.ZERO, Vector2(5, -15), Vector2(5, -61)], o, 1.2, true)
		"crayon":
			ci.draw_colored_polygon([Vector2(-1.6, 0), Vector2(1.6, 0), Vector2(5, -11), Vector2(-5, -11)], c)
			_box(ci, Rect2(-7, -58, 14, 48), c, 2)
			_box(ci, Rect2(-7, -52, 14, 34), c.lightened(0.28), 0)
			for y: float in [-50.0, -22.0]:
				ci.draw_polyline([Vector2(-7, y), Vector2(-3.5, y + 2), Vector2(0, y), Vector2(3.5, y + 2), Vector2(7, y)], Color(0.1, 0.1, 0.13, 0.55 * a), 1.3, true)
			ci.draw_circle(Vector2(0, -35), 4.4, Color(1, 1, 1, 0.75 * a), true, -1.0, true)
			ci.draw_rect(Rect2(-5, -56, 2, 44), Color(1, 1, 1, 0.28 * a))
		"marker":
			ci.draw_colored_polygon([Vector2(-1.5, 0), Vector2(4, -4), Vector2(4, -10), Vector2(-4, -10)], c)
			_box(ci, Rect2(-6, -18, 12, 9), Color(0.15, 0.15, 0.17, a), 1)
			_box(ci, Rect2(-8, -62, 16, 45), Color(1, 1, 1, a), 3, o, 2)
			_box(ci, Rect2(-8, -46, 16, 14), c, 0, o, 1)
			_box(ci, Rect2(-7, -70, 14, 9), c, 3, o, 2)
			ci.draw_rect(Rect2(-5.5, -60, 2, 41), Color(0, 0, 0, 0.10 * a))
		"brush":
			var p := PackedVector2Array([Vector2.ZERO])
			for i in 8:
				p.append(Vector2.ZERO.bezier_interpolate(Vector2(8, -6), Vector2(7, -14), Vector2(4, -20), (i + 1) / 8.0))
			for i in 7:
				p.append(Vector2(-4, -20).bezier_interpolate(Vector2(-7, -14), Vector2(-5, -5), Vector2.ZERO, i / 7.0))
			ci.draw_colored_polygon(p, c)
			ci.draw_line(Vector2(-1.5, -16), Vector2(-0.5, -5), Color(1, 1, 1, 0.35 * a), 1.2, true)
			_box(ci, Rect2(-4.6, -33, 9.2, 14), Color(0.78, 0.80, 0.84, a), 1, o, 1)
			ci.draw_rect(Rect2(-4.6, -28, 9.2, 1.2), Color(0.45, 0.47, 0.52, a))
			ci.draw_colored_polygon([Vector2(-4, -33), Vector2(4, -33), Vector2(5, -46), Vector2(1.6, -84), Vector2(-1.6, -84), Vector2(-5, -46)], Color(0.80, 0.22, 0.16, a))
			ci.draw_line(Vector2(-2, -36), Vector2(-0.8, -80), Color(1, 1, 1, 0.5 * a), 1.2, true)
		"bamboo":
			var p := PackedVector2Array([Vector2.ZERO])
			for i in 8:
				p.append(Vector2.ZERO.bezier_interpolate(Vector2(3, -6), Vector2(9, -12), Vector2(5, -21), (i + 1) / 8.0))
			for i in 7:
				p.append(Vector2(-5, -21).bezier_interpolate(Vector2(-9, -12), Vector2(-3, -6), Vector2.ZERO, i / 7.0))
			ci.draw_colored_polygon(p, Color(0.93, 0.90, 0.82, a))
			ci.draw_colored_polygon([Vector2.ZERO, Vector2(3.4, -9), Vector2(0, -11), Vector2(-3.4, -9)], c)
			for i in 3:
				var y := -40.0 - i * 20.0
				_box(ci, Rect2(-4.4, y, 8.8, 20), Color(0.72, 0.70, 0.42, a), 1)
				ci.draw_rect(Rect2(-2.6, y + 1, 1.8, 18), Color(1, 1, 1, 0.30 * a))
				ci.draw_rect(Rect2(-5, y + 18.5, 10, 2), Color(0.42, 0.42, 0.20, a))
			ci.draw_arc(Vector2(0, -84), 4, 0, TAU, 16, Color(0.75, 0.16, 0.16, a), 1.6, true)
		"quill":
			ci.draw_colored_polygon([Vector2.ZERO, Vector2(2.2, -13), Vector2(-2.2, -13)], Color(0.55, 0.42, 0.24, a))
			_tri(ci, Vector2.ZERO, Vector2(-1.2, -6), Vector2(1.2, -6), c)
			var l := PackedVector2Array()
			var r := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				var mid := Vector2(-9.0 * t * t, -14 - 74 * t)
				l.append(mid + Vector2(-13.0 * sin(PI * pow(t, 0.7)), 5.0 * (1.0 - t)))
				r.append(mid + Vector2(7.5 * sin(PI * pow(t, 0.8)), 4.0 * (1.0 - t)))
			r.reverse()
			ci.draw_colored_polygon(l + r.slice(1, r.size() - 1), Color(0.73, 0.55, 0.40, a))
			var rim := l + r
			ci.draw_polyline(rim, Color(0.35, 0.30, 0.25, 0.8 * a), 1.1, true)
			for i in 8:
				var t := 0.14 + i * 0.10
				var mid := Vector2(-9.0 * t * t, -14 - 74 * t)
				ci.draw_line(mid, mid + Vector2(-9.5 * sin(PI * pow(t, 0.7)), -8), Color(0.35, 0.30, 0.25, 0.35 * a), 0.8, true)
			ci.draw_polyline([Vector2(0, -12), Vector2(-1, -40), Vector2(-9, -88)], Color(0.55, 0.42, 0.24, a), 1.6, true)
		"dip":
			# A pen nib, and at its end one of the stones that float over the desert
			var teal := Color(Color("6fc0b4"), a)
			ci.draw_colored_polygon([Vector2.ZERO, Vector2(4.6, -14), Vector2(3, -24), Vector2(-3, -24), Vector2(-4.6, -14)], Color(0.95, 0.86, 0.66, a))
			ci.draw_line(Vector2.ZERO, Vector2(0, -13), o, 1.0, true)
			ci.draw_circle(Vector2(0, -14), 1.5, o, true, -1.0, true)
			_tri(ci, Vector2.ZERO, Vector2(-1.6, -5), Vector2(1.6, -5), c)
			ci.draw_colored_polygon([Vector2(-3, -24), Vector2(3, -24), Vector2(3.6, -40), Vector2(2.2, -70), Vector2(-2.2, -70), Vector2(-3.6, -40)], Color(Color("d9694a"), a))
			for i in 6:
				ci.draw_line(Vector2(0.4, -30 - i * 6), Vector2(3.0, -33 - i * 6), Color(o, 0.7 * a), 0.9, true)
			ci.draw_colored_polygon([Vector2(0, -92), Vector2(8, -84), Vector2(5, -72), Vector2(-5, -72), Vector2(-7, -83)], teal)
			ci.draw_polyline([Vector2(0, -92), Vector2(8, -84), Vector2(5, -72), Vector2(-5, -72), Vector2(-7, -83), Vector2(0, -92), Vector2(1, -80), Vector2(8, -84)], o, 1.2, true)
			ci.draw_polyline([Vector2(-3, -24), Vector2(-4.6, -14), Vector2.ZERO, Vector2(4.6, -14), Vector2(3, -24), Vector2(3.6, -40), Vector2(2.2, -70), Vector2(-2.2, -70), Vector2(-3.6, -40), Vector2(-3, -24)], o, 1.3, true)
		"drafting":
			ci.draw_line(Vector2.ZERO, Vector2(0, -10), Color(0.6, 0.65, 0.72, a), 1.6, true)
			ci.draw_circle(Vector2.ZERO, 1.3, c, true, -1.0, true)
			ci.draw_colored_polygon([Vector2(-1.4, -9), Vector2(1.4, -9), Vector2(4, -20), Vector2(-4, -20)], Color(0.75, 0.80, 0.87, a))
			_box(ci, Rect2(-4.4, -36, 8.8, 16), Color(0.55, 0.61, 0.70, a), 1)
			for i in 6:
				ci.draw_rect(Rect2(-4.4, -35 + i * 2.6, 8.8, 1), Color(0.25, 0.30, 0.38, 0.7 * a))
			_box(ci, Rect2(-4, -70, 8, 34), Color(0.10, 0.24, 0.44, a), 1)
			ci.draw_rect(Rect2(-4, -44, 8, 3), acc)
			_box(ci, Rect2(-2.4, -76, 4.8, 7), Color(0.75, 0.80, 0.87, a), 1)
			ci.draw_line(Vector2(5.4, -68), Vector2(5.4, -44), Color(0.75, 0.80, 0.87, a), 1.6, true)
		"crystal":
			var g := Color(0.62, 0.84, 0.95, a)
			var p := [Vector2.ZERO, Vector2(7, -20), Vector2(6, -48), Vector2(0, -64), Vector2(-6, -46), Vector2(-7, -18)]
			ci.draw_colored_polygon(PackedVector2Array(p), g)
			ci.draw_colored_polygon([p[0], p[1], p[2], p[3], Vector2(1, -30)], g.lightened(0.45))
			_tri(ci, p[0], p[5], Vector2(1, -30), g.darkened(0.16))
			_tri(ci, Vector2.ZERO, Vector2(-1.8, -5.5), Vector2(1.8, -5.5), c)
			p.append(p[0])
			ci.draw_polyline(PackedVector2Array(p), Color(0.18, 0.32, 0.45, 0.9 * a), 1.2, true)
			ci.draw_polyline([Vector2(1, -30), Vector2(0, -64)], Color(1, 1, 1, 0.8 * a), 1.0, true)
		"wand":
			for i in 4:
				ci.draw_circle(Vector2.ZERO, 9.0 - i * 2.0, Color(ink.lightened(0.2), 0.11 * a), true, -1.0, true)
			for i in 12:
				var t := i / 11.0
				ci.draw_circle(Vector2(0, -6 - 60 * t), 2.9 - 0.9 * t, Color("2bf0b0").lerp(Color("a07cff"), t) * Color(1, 1, 1, a), true, -1.0, true)
			ci.draw_line(Vector2(-0.8, -8), Vector2(-0.6, -64), Color(1, 1, 1, 0.75 * a), 1.1, true)
			ci.draw_circle(Vector2(0, -2), 2.4, c, true, -1.0, true)
			Skins._star(ci, Vector2(0, -70), 7, 2.6, 4, Color(1, 1, 1, a), PI * 0.25)
		"lolly":
			ci.draw_line(Vector2(0, -4), Vector2(0, -46), Color(0.55, 0.42, 0.50, a), 5.6, true)
			ci.draw_line(Vector2(0, -4), Vector2(0, -46), Color(1, 1, 1, a), 4.0, true)
			ci.draw_line(Vector2(1.6, -4), Vector2(1.6, -46), Color(0, 0, 0, 0.16 * a), 1.0, true)
			_tri(ci, Vector2.ZERO, Vector2(-2.4, -6), Vector2(2.4, -6), c)
			Skins._sweet(ci, Vector2(0, -58), 14, Color(ink.lightened(0.12), 1.0), a)
			ci.draw_arc(Vector2(0, -58), 14, 0, TAU, 30, Color(0, 0, 0, 0.25 * a), 1.0, true)
		"blade":
			_tri(ci, Vector2.ZERO, Vector2(7, -12), Vector2(-4, -20), Color(0.86, 0.88, 0.90, a))
			_tri(ci, Vector2.ZERO, Vector2(-4, -20), Vector2(-4, -8), Color(0.66, 0.69, 0.73, a))
			ci.draw_colored_polygon([Vector2(7, -12), Vector2(-4, -20), Vector2(-4, -26), Vector2(7, -26)], Color(0.80, 0.82, 0.85, a))
			_box(ci, Rect2(-5, -72, 13, 47), Color(0.17, 0.18, 0.20, a), 2, Color(0, 0, 0, 0.6 * a), 1)
			ci.draw_rect(Rect2(-5, -34, 13, 4), acc)
			ci.draw_circle(Vector2(1.5, -58), 2.4, Color(0.6, 0.62, 0.66, a), true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, 1.6, c, true, -1.0, true)
		"beam":
			for i in 4:
				ci.draw_colored_polygon([Vector2(-0.4, 0), Vector2(0.4, 0), Vector2(2 + i * 1.8, -44), Vector2(-2 - i * 1.8, -44)], Color(ink.lightened(0.25), (0.42 - i * 0.09) * a))
			ci.draw_colored_polygon([Vector2(-6, -43), Vector2(6, -43), Vector2(8, -54), Vector2(4, -84), Vector2(-4, -84), Vector2(-8, -54)], Color(0.88, 0.91, 0.94, a) if light else Color(0.25, 0.28, 0.42, a))
			ci.draw_polyline([Vector2(-6, -43), Vector2(-8, -54), Vector2(-4, -84), Vector2(4, -84), Vector2(8, -54), Vector2(6, -43), Vector2(-6, -43)], o, 1.1, true)
			ci.draw_rect(Rect2(-6, -46, 12, 3), acc)
			ci.draw_line(Vector2(-3, -56), Vector2(-1.6, -80), Color(1, 1, 1, 0.8 * a), 1.5, true)
			for i in 3:
				ci.draw_rect(Rect2(1.4, -60 - i * 6, 3, 2.4), Color(acc, (1.0 - i * 0.28) * a))
			ci.draw_circle(Vector2.ZERO, 2.0, c, true, -1.0, true)
		"laser":
			for i in 3:
				ci.draw_line(Vector2.ZERO, Vector2(0, -40), Color(ink.lightened(0.15), [0.9, 0.28, 0.12][i] * a), [1.4, 5.0, 10.0][i], true)
			ci.draw_colored_polygon([Vector2(-4, -39), Vector2(5, -39), Vector2(7, -76), Vector2(-3, -82)], Color(0.09, 0.06, 0.16, a))
			ci.draw_polyline([Vector2(-4, -39), Vector2(5, -39), Vector2(7, -76), Vector2(-3, -82), Vector2(-4, -39)], acc, 1.6, true)
			ci.draw_line(Vector2(0, -46), Vector2(1.6, -70), Color(Color("21d4f5"), a), 2.0, true)
			ci.draw_circle(Vector2.ZERO, 2.6, Color(1, 1, 1, a), true, -1.0, true)
			ci.draw_arc(Vector2.ZERO, 5, 0, TAU, 20, c, 1.3, true)
		"needle":
			_tri(ci, Vector2.ZERO, Vector2(-1.4, -8), Vector2(1.4, -8), Color(0.85, 0.87, 0.90, a))
			_box(ci, Rect2(-6, -28, 12, 21), Color(0.13, 0.12, 0.10, a), 2, Color(0, 0, 0, 0.7 * a), 1)
			ci.draw_rect(Rect2(-6, -24, 12, 4), acc)
			ci.draw_polyline([Vector2(0, -28), Vector2(0, -62), Vector2(-9, -86)], Color(0.45, 0.46, 0.48, a), 5.0, true)
			ci.draw_polyline([Vector2(-1, -28), Vector2(-1, -62), Vector2(-10, -86)], Color(0.88, 0.89, 0.91, a), 2.2, true)
			ci.draw_circle(Vector2.ZERO, 1.7, c, true, -1.0, true)
		"alchemy":
			_tri(ci, Vector2.ZERO, Vector2(-3.5, -14), Vector2(3.5, -14), Color(0.82, 0.62, 0.28, a))
			_box(ci, Rect2(-4, -64, 8, 50), Color(0.28, 0.16, 0.10, a), 2, Color(0.82, 0.62, 0.28, a), 1.2)
			ci.draw_circle(Vector2(0, -68), 6.5, Color(0.88, 0.72, 0.36, a), true, -1.0, true)
			ci.draw_circle(Vector2(0, -68), 3.4, c, true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, 2.0, c, true, -1.0, true)
		"laser_stylus":
			for i in 3:
				ci.draw_line(Vector2.ZERO, Vector2(0, -28), Color(Color("ff2e9c"), [0.9, 0.3, 0.12][i] * a), [1.5, 4.0, 8.0][i], true)
			_box(ci, Rect2(-4, -72, 8, 44), Color(0.14, 0.06, 0.24, a), 2, Color("2be8ff"), 1.4)
			ci.draw_circle(Vector2.ZERO, 2.2, Color(1, 1, 1, a), true, -1.0, true)
		"glass_pen":
			ci.draw_colored_polygon([Vector2.ZERO, Vector2(-4, -18), Vector2(4, -18)], Color(0.45, 0.74, 0.88, 0.85 * a))
			_box(ci, Rect2(-4.5, -68, 9, 50), Color(0.62, 0.86, 0.96, 0.75 * a), 4, Color(0.20, 0.46, 0.60, 0.9 * a), 1.2)
			ci.draw_line(Vector2(1.6, -24), Vector2(1.6, -62), Color(ink, 0.55 * a), 2.2, true)
			ci.draw_line(Vector2(-2, -18), Vector2(-2, -62), Color(1, 1, 1, 0.75 * a), 1.4, true)
			ci.draw_circle(Vector2.ZERO, 1.8, c, true, -1.0, true)
		"star_wand":
			_box(ci, Rect2(-2.6, -66, 5.2, 64), Color(0.86, 0.72, 0.38, a), 2, Color(0.45, 0.33, 0.12, 0.85 * a), 1)
			Skins._star(ci, Vector2(0, -72), 12, 5, 5, Color(0.45, 0.33, 0.12, 0.85 * a), 0.2)
			Skins._star(ci, Vector2(0, -72), 10, 4, 5, Color(1.0, 0.92, 0.58, a), 0.2)
			ci.draw_circle(Vector2.ZERO, 2.2, c, true, -1.0, true)
		"dive_pen":
			_tri(ci, Vector2.ZERO, Vector2(-3.5, -12), Vector2(3.5, -12), Color("c79a4b"))
			_box(ci, Rect2(-5, -62, 10, 50), Color("183846"), 4, Color("c79a4b"), 1.4)
			ci.draw_circle(Vector2(0, -42), 3.6, Color("3ef0d8"), true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, 2.0, c, true, -1.0, true)
		"gold_nib":
			_tri(ci, Vector2.ZERO, Vector2(-5, -16), Vector2(5, -16), Color("f0c44d"))
			ci.draw_line(Vector2.ZERO, Vector2(0, -14), Color("241c10"), 1.0, true)
			_box(ci, Rect2(-4.5, -68, 9, 52), Color("1d160c"), 2, Color("f0c44d"), 1.6)
			for i in 3:
				ci.draw_rect(Rect2(-4.5, -28 - i * 14, 9, 3), Color("d4a428"))
			ci.draw_circle(Vector2.ZERO, 2.0, c, true, -1.0, true)


static func _flat(ci: CanvasItem, ink: Color, a: float) -> void:
	var acc := Color(Color(pal.get("accent", Color.SKY_BLUE)), a)
	var txt := Color(0.15, 0.15, 0.18, 0.75 * a)
	match kind:
		"dot":
			for i in 12:
				var d := Vector2.from_angle(i * TAU / 12.0) * 13.0
				ci.draw_circle(d, 1.7, acc if i % 3 == 0 else txt, true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, 2.6, Color(ink, a), true, -1.0, true)
		"reticle":
			ci.draw_arc(Vector2.ZERO, 15, 0.25, PI * 0.5 - 0.25, 10, acc, 1.6, true)
			for i in 4:
				var d := Vector2.from_angle(i * PI * 0.5)
				ci.draw_line(d * 6, d * 19, acc, 1.5, true)
				ci.draw_arc(Vector2.ZERO, 15, i * PI * 0.5 + 0.35, (i + 1) * PI * 0.5 - 0.35, 10, acc, 1.5, true)
			for i in 3:
				ci.draw_rect(Rect2(22, -4 + i * 4, 9 - i * 3, 1.4), txt)
			ci.draw_circle(Vector2.ZERO, 1.6, Color(ink, a), true, -1.0, true)
		"caret":
			var blink := 1.0
			ci.draw_rect(Rect2(3, -17, 9, 17), Color(ink, 0.55 * a * blink))
			ci.draw_rect(Rect2(3, -17, 9, 17), Color(ink, a), false, 1.0)
			ci.draw_rect(Rect2(-1.5, -1.5, 3, 3), Color(ink, a))


static func _eraser(ci: CanvasItem, at: Vector2, turn: float, a: float) -> void:
	var o := Color(0.10, 0.10, 0.13, 0.85 * a)
	if PIX.has(kind):
		var t := _pixels(["....ooooo", "...oPPPPo", "..oPPPPPo", ".oPPPPPoo", "oWWPPPoRo", "oWWWPoRRo", "oWWWoRRo.", ".ooooooo."], {"I": Color.WHITE})
		var u := More.px() * size
		ci.draw_set_transform(at.round(), 0.0, Vector2(u, u))
		ci.draw_texture_rect(t, Rect2(2, -10, 9, 8), false, Color(1, 1, 1, a))
		ci.draw_set_transform(Vector2.ZERO)
		return
	ci.draw_set_transform(at, turn, Vector2.ONE * size)
	_box(ci, Rect2(-7, -26, 14, 15), Color(0.98, 0.98, 0.98, a) if kind != "lolly" else Color(1.0, 0.75, 0.85, a), 4, o, 1.2)
	_box(ci, Rect2(-8, -46, 16, 25), Color(Color(pal.get("accent", Color.SKY_BLUE)), a), 1, o, 1.2)
	ci.draw_rect(Rect2(-8, -39, 16, 4), Color(1, 1, 1, 0.75 * a))
	ci.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- Mouse pointers

const ARROW := ["oo..........", "oWo.........", "oWWo........", "oWWWo.......", "oWWWWo......", "oWWWWWo.....", "oWWWWWWo....", "oWWWWWWWo...", "oWWWWWWWWo..", "oWWWWWoooo..", "oWWoWWo.....", "oWo.oWWo....", "oo..oWWo....", ".....oWWo...", ".....oWWo...", "......oo...."]
const HAND := [".....oo.........", "....oWWo........", "....oWWo........", "....oWWo........", "....oWWooo......", "....oWWoWWooo...", "....oWWoWWoWWoo.", ".oo.oWWoWWoWWoWo", "oWWooWWWWWWWWoWo", "oWWWoWWWWWWWWWWo", ".oWWoWWWWWWWWWWo", "..oWWWWWWWWWWWWo", "..oWWWWWWWWWWWo.", "...oWWWWWWWWWWo.", "....oWWWWWWWWo..", "....oRRRRRRRRo..", "....oooooooooo.."]


## Sets the pointers for the arrow and the hand. An empty kind gives back those of the system.
static func use_pointer(k: String, theme: Dictionary, big: float) -> void:
	if OS.has_feature("mobile") or DisplayServer.get_name() == "headless":
		return
	var acc := Color(Color(theme.get("accent", Color.SKY_BLUE)), 1.0)
	var on := DisplayServer.screen_get_scale() * big
	var key := "%s|%s|%.2f" % [k, acc.to_html(), on]
	pointer = k
	if key == _set_for:
		return
	_set_for = key
	if k == "":
		for s in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND]:
			Input.set_custom_mouse_cursor(null, s)
		return
	var arrow: Image
	var hand: Image
	var hot := Vector2.ZERO
	var hot2 := Vector2.ZERO
	if k in ["pixel", "classic", "glove"]:
		var n := maxi(1, roundi((1.0 if k == "classic" else 1.6) * on))
		var cols := {"o": Color.BLACK if k == "classic" else Color("1a1c2c"), "W": Color.WHITE, "R": acc}
		arrow = More._image(HAND if k == "glove" else ARROW, cols, n)
		hand = More._image(HAND, cols, n)
		hot2 = Vector2(5.5, 0) * n
		hot = hot2 if k == "glove" else Vector2.ZERO
	else:
		var body := ""
		var press := ""
		var a := "#" + acc.to_html(false)
		match k:
			"fat":
				body = "<path d=\"M3 3l3 23 6-6 5 9 6-3-5-9 9-2z\" fill=\"#fff\" stroke=\"#101010\" stroke-width=\"3\" stroke-linejoin=\"round\"/>"
			"block":
				body = "<path d=\"M2 2v23l6-6h15z\" fill=\"#0c0c0c\" stroke=\"#fff\" stroke-width=\"1.500\"/><rect x=\"13\" y=\"21\" width=\"8\" height=\"8\" fill=\"%s\"/>" % a
			"sketch":
				body = "<path d=\"M3 3c1 7 2 14 2.500 21 2-2 4-4 6-5 1.500 3 3 6 5 9l3.500-2c-2-3-3.500-5-4.500-8 3-.3 6-.5 8-1C17 12 10 7 3 3z\" fill=\"#fffdf6\" stroke=\"#33303c\" stroke-width=\"1.800\" stroke-linejoin=\"round\" stroke-linecap=\"round\"/><path d=\"M7 19l4-3M8 15l5-3M8 11l3-2\" stroke=\"#33303c\" stroke-width=\".9\" stroke-opacity=\".6\"/>"
			"glass":
				body = "<path d=\"M3 3l5 21 5-7 9-1z\" fill=\"#ffffff\" fill-opacity=\".82\" stroke=\"%s\" stroke-width=\"1.800\" stroke-linejoin=\"round\"/><path d=\"M5 6l3 12 2.500-4z\" fill=\"%s\" fill-opacity=\".35\"/>" % [a, a]
			"neon":
				body = "<path d=\"M4 4l4 21 5-8 10-2z\" fill=\"#120b22\" fill-opacity=\".9\" stroke=\"%s\" stroke-opacity=\".35\" stroke-width=\"5\"/><path d=\"M4 4l4 21 5-8 10-2z\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.800\"/><path d=\"M15 21h10\" stroke=\"#21d4f5\" stroke-width=\"2\"/>" % [a, a]
			"cross":
				body = "<g stroke=\"#fff\" stroke-width=\"3.500\"><path d=\"M16 2v10M16 20v10M2 16h10M20 16h10\"/></g><g stroke=\"%s\" stroke-width=\"1.600\"><path d=\"M16 2v10M16 20v10M2 16h10M20 16h10\"/></g><circle cx=\"16\" cy=\"16\" r=\"1.500\" fill=\"%s\"/>" % [a, a]
		press = body
		if k == "cross":
			press += "<circle cx=\"16\" cy=\"16\" r=\"8\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.600\"/>" % a
			hot = Vector2(16, 16) * on
		else:
			press += "<circle cx=\"25\" cy=\"7\" r=\"4\" fill=\"%s\"/><path d=\"M25 0v3M32 7h-3\" stroke=\"%s\" stroke-width=\"1.600\"/>" % [a, a]
			hot = Vector2(3, 3) * on
		hot2 = hot
		arrow = Image.new()
		hand = Image.new()
		var head := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"34\" height=\"34\" viewBox=\"0 0 34 34\">%s</svg>"
		if arrow.load_svg_from_string(head % body, on) != OK or hand.load_svg_from_string(head % press, on) != OK:
			return
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(arrow), Input.CURSOR_ARROW, hot)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(hand), Input.CURSOR_POINTING_HAND, hot2)
