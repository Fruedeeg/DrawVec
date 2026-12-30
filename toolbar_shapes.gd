extends RefCounted
## What the floating toolbar is made of and how the colors on it look. A shape gets room around the
## buttons (PAD) and may draw a little beyond it; the buttons themselves stay where fingers expect them.

const More := preload("res://more_themes.gd")
const Stage := preload("res://theme_stage.gd")
const Skins := preload("res://control_skins.gd")

## Room at the ends of the bar, above and below it, for a bar that lies flat
const PAD := {"glass": [16, 8, 8], "ice": [18, 8, 8], "tray": [26, 8, 8], "slab": [10, 8, 8], "dimension": [10, 8, 8], "bauhaus": [36, 8, 8], "skiff": [20, 9, 10], "wing": [24, 8, 10], "lamps": [30, 8, 8], "tape": [32, 9, 10], "neon": [24, 8, 8], "toolwin": [8, 21, 8], "cartridge": [16, 15, 10], "desk": [50, 9, 12], "hotbar": [8, 8, 8], "platter": [22, 9, 11],
	"bracket": [16, 10, 10], "ascii": [16, 16, 13], "pad": [62, 10, 10], "sign": [18, 11, 11], "chrome": [22, 8, 8], "lacquer": [22, 8, 8], "sacred_bar": [22, 9, 9]}


## How far a shape reaches above and below the bar
const OVER := {"desk": [20, 8], "hotbar": [20, 4], "pad": [16, 0], "dimension": [0, 18], "ice": [4, 6], "slab": [0, 4], "sign": [8, 4], "cartridge": [4, 4]}


static func over(kind: String, below := false) -> float:
	return float((OVER.get(kind, [0, 0]) as Array)[int(below)])


static func pad(kind: String, flat: bool) -> Array:
	var p: Array = PAD.get(kind, [6, 6, 6])
	# left, top, right, bottom
	return [p[0], p[1], p[0], p[2]] if flat else [maxi(8, p[1]), p[0] if kind != "toolwin" else 21, maxi(8, p[2]), p[0]]


static func _poly(ci: CanvasItem, p: PackedVector2Array, fill: Color, line := Color.TRANSPARENT, w := 0.0) -> void:
	ci.draw_colored_polygon(p, fill)
	if w > 0.0:
		var c := p.duplicate()
		c.append(p[0])
		c.append(p[1])
		ci.draw_polyline(c, line, w, true)
	elif fill.a > 0.9:
		var c := p.duplicate()
		c.append(p[0])
		ci.draw_polyline(c, fill, 1.0, true)


static func _k(c: Color) -> String:
	return c.to_html()


static func _moved(p: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * p


static func _box(ci: CanvasItem, r: Rect2, col: Color, rad := 0.0, rim := Color.TRANSPARENT, bw := 0.0, shade := 0, shade_col := Color(0, 0, 0, 0.28)) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.corner_detail = 10
	if bw > 0.0:
		sb.border_color = rim
		sb.set_border_width_all(ceili(bw))
	if shade > 0:
		sb.shadow_size = shade
		sb.shadow_color = shade_col
		sb.shadow_offset = Vector2(0, shade * 0.35)
	ci.draw_style_box(sb, r)


## r: the whole bar. page: where the bar lies on the page, for ropes and the like.
static func paint(ci: Control, kind: String, pal: Dictionary, flat: bool) -> void:
	var r := Rect2(Vector2.ZERO, ci.size)
	var light := bool(pal.get("is_light", false))
	var bg := Color(pal.get("bar_bg", pal["hud_bg"]), 1.0)
	var line := Color(pal["border"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var a := r.position
	var e := r.end
	var w := r.size.x
	var h := r.size.y
	var u := More.px()
	var spin := float(Stage.live.get("ink", 0.0))
	var dark := Color(0, 0, 0, 0.25 if light else 0.5)
	match kind:
		"glass":
			var rad := minf(h if flat else w, 74.0) * 0.5
			_box(ci, r, Color(bg, 0.90), rad, Color(1, 1, 1, 0.55 if light else 0.18), 1.0, 12, Color(0, 0, 0, 0.16))
			_box(ci, Rect2(a + Vector2(rad * 0.7, 3), Vector2(w - rad * 1.4, minf(h * 0.32, 18))), Color(1, 1, 1, 0.24 if light else 0.05), 9)
		"ice":
			var p := PackedVector2Array([a + Vector2(14, 0), Vector2(a.x + w * 0.34, -3), Vector2(a.x + w * 0.6, 1), Vector2(e.x - 10, -2), Vector2(e.x + 2, h * 0.4), Vector2(e.x - 12, h), Vector2(a.x + w * 0.66, h + 3), Vector2(a.x + w * 0.4, h - 1), Vector2(a.x + 12, h + 2), Vector2(a.x - 2, h * 0.55)])
			_poly(ci, _moved(p, Vector2(0, 5)), Color(dark, 0.18))
			_poly(ci, p, bg, acc.lightened(0.25), 1.5)
			for t: Array in [[0, 1, 9], [3, 4, 2], [5, 6, 4], [8, 9, 7]]:
				ci.draw_colored_polygon([p[t[0]], p[t[1]], p[t[2]].lerp(p[t[0]], 0.72)], Color(acc.lightened(0.5), 0.20))
			ci.draw_line(p[9], p[0].lerp(p[1], 0.35), Color(1, 1, 1, 0.45), 1.0, true)
			ci.draw_line(p[4], p[3].lerp(p[2], 0.25), Color(1, 1, 1, 0.45), 1.0, true)
		"tray":
			var wood := Color("b98a56") if light else Color("4a3a26")
			_box(ci, r, wood, 14, wood.darkened(0.35), 2, 6)
			for i in 6:
				ci.draw_rect(Rect2(a.x + 8, a.y + 6 + i * (h - 12) / 6.0, w - 16, 1), Color(0, 0, 0, 0.09))
			_box(ci, r.grow_individual(-16, -5, -16, -5) if flat else r.grow_individual(-5, -16, -5, -16), bg, 9, wood.darkened(0.45), 1)
			for i in 2:
				var c := Vector2(a.x + 8 + i * (w - 16), h * 0.5) if flat else Vector2(w * 0.5, 8 + i * (h - 16))
				_box(ci, Rect2(c - (Vector2(3, 13) if flat else Vector2(13, 3)), Vector2(6, 26) if flat else Vector2(26, 6)), wood.darkened(0.6), 3)
		"slab":
			ci.draw_rect(Rect2(a + Vector2(4, 4), r.size), line)
			ci.draw_rect(r, line)
			ci.draw_rect(r.grow(-2), bg)
		"dimension":
			ci.draw_rect(r, Color(bg, 0.95))
			for i in floori(w / 12.0) + 1:
				ci.draw_rect(Rect2(i * 12.0, 0, 1, h), Color(line, 0.10))
			for i in floori(h / 12.0) + 1:
				ci.draw_rect(Rect2(0, i * 12.0, w, 1), Color(line, 0.10))
			ci.draw_rect(r, line, false, 1.5)
			var y := h + 11.0
			ci.draw_line(Vector2(0, h + 3), Vector2(0, y + 5), Color(line, 0.8), 1.0)
			ci.draw_line(Vector2(w, h + 3), Vector2(w, y + 5), Color(line, 0.8), 1.0)
			ci.draw_line(Vector2(0, y), Vector2(w, y), Color(line, 0.8), 1.0)
			ci.draw_colored_polygon([Vector2(1, y), Vector2(9, y - 3), Vector2(9, y + 3)], line)
			ci.draw_colored_polygon([Vector2(w - 1, y), Vector2(w - 9, y - 3), Vector2(w - 9, y + 3)], line)
			var f := ci.get_theme_font("font", "Label")
			var t := "%d" % roundi(w)
			var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10
			ci.draw_rect(Rect2(w * 0.5 - tw * 0.5, y - 6, tw, 12), Color(pal["tab_bg"], 1.0) if not light else Color("f4f8ff"))
			ci.draw_string(f, Vector2(w * 0.5 - tw * 0.5, y + 4), t, HORIZONTAL_ALIGNMENT_CENTER, tw, 10, txt)
			for i in 2:
				var c := Vector2(i * w, h * 0.5)
				ci.draw_line(c - Vector2(9, 0), c + Vector2(9, 0), Color(acc, 0.9), 1.0)
				ci.draw_line(c - Vector2(0, 9), c + Vector2(0, 9), Color(acc, 0.9), 1.0)
		"bauhaus":
			_box(ci, r, bg, 0, line, 1, 5, Color(0, 0, 0, 0.16))
			var ink: Array = pal.get("inks", [Color("cf4a30"), Color("2f57a8"), Color("e5b53a")])
			# Circle, square and triangle, small and only at one end
			for i in 3:
				var c := Vector2(18, h * 0.5 + (i - 1) * 16.0) if flat else Vector2(w * 0.5 + (i - 1) * 16.0, 18)
				match i:
					0: ci.draw_circle(c, 5.5, ink[0], true, -1.0, true)
					1: ci.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), ink[1])
					2: ci.draw_colored_polygon([c + Vector2(-6, 5), c + Vector2(6, 5), c + Vector2(0, -5.5)], ink[2])
		"skiff":
			var rad := 16.0
			_box(ci, r, bg, rad, line, 1, 6, Color(0, 0, 0, 0.14))
			# A little hatching where the shadow would be, and one stone
			for i in 7:
				var q := r.end - Vector2(20.0 + i * 6.0, 4)
				ci.draw_line(q, q + Vector2(1, -1) * (7.0 - i * 0.7), Color(line, 0.45), 0.8, true)
			var c := Vector2(1, h * 0.5) if flat else Vector2(w * 0.5, 1)
			_poly(ci, PackedVector2Array([c + Vector2(-5, 1), c + Vector2(-1, -6), c + Vector2(5, -3), c + Vector2(5, 4), c + Vector2(-1, 7)]), (pal["inks"][0] if pal.has("inks") else acc), line, 1.0)
		"wing":
			var rad := minf(minf(w, h) * 0.5, 26.0)
			_box(ci, r, bg, rad, bg.lightened(0.5) if light else Color(1, 1, 1, 0.10), 1, 12, Color(0.05, 0.08, 0.14, 0.24))
			# Light from above, a warm reflection from below
			var top := Rect2(a + Vector2(rad * 0.6, 2), Vector2(w - rad * 1.2, minf(h * 0.42, 30.0)))
			More._shade(ci, "wing%s" % light, [Color(1, 1, 1, 0.75 if light else 0.11), Color(1, 1, 1, 0.0)], top)
			var warm: Color = (pal["inks"][1] if pal.has("inks") else acc)
			More._shade(ci, "wingl%s" % _k(acc), [Color(acc, 0.0), Color(acc, 0.8), warm, Color(acc, 0.0)], Rect2(rad, h - 2.5, w - rad * 2.0, 1.5), true)
		"lamps":
			_box(ci, r, bg, minf(w, h) * 0.5 if minf(w, h) < 60 else 30.0, line, 1, 5)
			for s in 2:
				for k in 3:
					var q := Vector2(15, h * 0.5 + (k - 1) * 9.0) if flat else Vector2(w * 0.5 + (k - 1) * 9.0, 15)
					ci.draw_circle(q if s == 0 else r.end - q, 1.9, acc if k == int(spin / 90.0) % 3 else Color(txt, 0.22), true, -1.0, true)
		"tape":
			var shell := bg.darkened(0.05) if light else bg.lightened(0.03)
			_box(ci, r, shell, 10, shell.darkened(0.30 if light else 0.5), 1, 6, Color(0, 0, 0, 0.18))
			ci.draw_rect(Rect2(10, 1, w - 20, 1), Color(1, 1, 1, 0.65 if light else 0.10))
			var inner := r.grow_individual(-26, -5, -8, -6) if flat else r.grow_individual(-5, -26, -6, -8)
			_box(ci, inner, bg.lightened(0.18) if light else bg.darkened(0.14), 6, shell.darkened(0.16), 1)
			var ink: Array = pal.get("inks", [Color("d4602a"), Color("dfa03c"), Color("3d8a86")])
			for i in 3:
				ci.draw_rect(Rect2(8 + i * 4.0, 14, 2.5, h - 28) if flat else Rect2(14, 8 + i * 4.0, w - 28, 2.5), ink[i])
		"neon":
			var c := 18.0
			var p := PackedVector2Array([Vector2(c, 0), Vector2(w, 0), Vector2(w, h - c), Vector2(w - c, h), Vector2(0, h), Vector2(0, c)]) if flat else PackedVector2Array([Vector2(c, 0), Vector2(w, 0), Vector2(w, h - c), Vector2(w - c, h), Vector2(0, h), Vector2(0, c)])
			var closed := p.duplicate()
			closed.append(p[0])
			closed.append(p[1])
			for i in 3:
				ci.draw_polyline(closed, Color(acc, 0.045), 10.0 - i * 3.0, true)
			_poly(ci, p, Color(bg, 0.96), Color(acc, 0.85), 1.4)
			var c2 := Color("21d4f5")
			ci.draw_line(Vector2(w * 0.30, 0), Vector2(w * 0.52, 0), c2, 4.0)
			ci.draw_line(Vector2(w * 0.60, h), Vector2(w * 0.74, h), c2, 4.0)
			if flat:
				for i in 4:
					ci.draw_line(Vector2(7 + i * 4.0, h - 7), Vector2(13 + i * 4.0, h - 17), Color(acc, 0.8), 1.6, true)
		"toolwin":
			_box(ci, Rect2(a + Vector2(u, u) * 2, r.size), Color(0, 0, 0, 0.3), 0)
			ci.draw_rect(r, line)
			ci.draw_rect(r.grow(-u), bg)
			ci.draw_rect(Rect2(u, u, w - u * 2, 14), acc.lerp(bg, 0.25))
			ci.draw_rect(Rect2(u, u, w - u * 2, u), Color(1, 1, 1, 0.4))
			ci.draw_rect(Rect2(0, 14 + u, w, u), line)
			ci.draw_string(Stage.font("Galmuri11Bold.ttf"), Vector2(7, 13), "Tools", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)
			for i in 3:
				ci.draw_rect(Rect2(w - 12 - i * 11, 5, 7, 7), line)
				ci.draw_rect(Rect2(w - 12 - i * 11 + u, 5 + u, 7 - u * 2, 7 - u * 2), bg)
		"cartridge":
			_cartridge(ci, r, light, flat, u)
		"desk":
			_desk(ci, r, bg, line, acc, light, flat)
		"hotbar":
			ci.draw_rect(r.grow(u * 2), Color("0d0d0d"))
			ci.draw_rect(r.grow(u), Color("c6c6c6") if light else Color("6a6a72"))
			ci.draw_rect(Rect2(a - Vector2(u, u), Vector2(w + u * 2, u)), Color(1, 1, 1, 0.7 if light else 0.25))
			ci.draw_rect(Rect2(-u, h, w + u * 2, u), Color(0, 0, 0, 0.45))
			ci.draw_rect(r, Color("8b8b8b") if light else Color("36363d"))
			ci.draw_rect(Rect2(0, 0, w, u), Color(0, 0, 0, 0.35))
			ci.draw_rect(Rect2(0, 0, u, h), Color(0, 0, 0, 0.35))
			if flat and w > 260:
				# Experience: the bar fills up with everything that is drawn.
				var got := fmod(spin / 4000.0, 1.0)
				ci.draw_rect(Rect2(-u, -u * 5, w + u * 2, u * 3), Color("0d0d0d"))
				ci.draw_rect(Rect2(0, -u * 4, w, u), Color("2c3a22"))
				ci.draw_rect(Rect2(0, -u * 4, roundf(w * maxf(got, 0.04) / u) * u, u), Color("8ae234"))
				for i in range(1, 20):
					ci.draw_rect(Rect2(roundf(w * i / 20.0), -u * 4, u, u), Color("0d0d0d"))
		"platter":
			var metal := Color("b9a48c") if light else Color("5a4333")
			_box(ci, Rect2(a.x, a.y + 5, w, h - 2), Color(0, 0, 0, 0.18), 10)
			ci.draw_rect(Rect2(u * 2, 0, w - u * 4, h), line)
			ci.draw_rect(Rect2(0, u * 2, w, h - u * 4), line)
			ci.draw_rect(Rect2(u * 2, u, w - u * 4, h - u * 2), metal)
			ci.draw_rect(Rect2(u, u * 2, w - u * 2, h - u * 4), metal)
			ci.draw_rect(Rect2(u * 2, u, w - u * 4, u), metal.lightened(0.45))
			var i2 := r.grow_individual(-14, -u * 3, -14, -u * 4) if flat else r.grow_individual(-u * 3, -14, -u * 4, -14)
			ci.draw_rect(i2, bg)
			ci.draw_rect(i2, metal.darkened(0.3), false, u)
			for s in 2:
				var q := Rect2(u * 2 + s * (w - u * 9), h * 0.5 - u * 5, u * 5, u * 10) if flat else Rect2(w * 0.5 - u * 5, u * 2 + s * (h - u * 9), u * 10, u * 5)
				ci.draw_rect(q, metal.darkened(0.5))
				ci.draw_rect(q.grow(-u), metal.darkened(0.2))
		"bracket":
			ci.draw_rect(r, Color(bg, 0.96))
			for i in 4:
				var c := Vector2(w if i in [1, 2] else 0.0, h if i > 1 else 0.0)
				var d := Vector2(-1.0 if i in [1, 2] else 1.0, -1.0 if i > 1 else 1.0)
				ci.draw_rect(Rect2(c, Vector2(d.x * 22, d.y * 3)).abs(), acc)
				ci.draw_rect(Rect2(c, Vector2(d.x * 3, d.y * 22)).abs(), acc)
			for i in floori((w - 60) / 8.0):
				var long := i % 5 == 0
				ci.draw_rect(Rect2(30 + i * 8.0, 0, 1, 6 if long else 3), Color(line, 0.8))
				ci.draw_rect(Rect2(30 + i * 8.0, h - (6 if long else 3), 1, 6), Color(line, 0.8))
			ci.draw_colored_polygon([Vector2(w * 0.5, 7), Vector2(w * 0.5 - 5, -1), Vector2(w * 0.5 + 5, -1)], acc)
		"ascii":
			ci.draw_rect(r, Color(bg, 0.96))
			var f := Stage.font("DepartureMono.otf")
			var cw := 7.0
			var n := maxi(4, int(w / cw))
			var step := w / n
			for y: float in [11.0, h - 2.0]:
				for i in n:
					ci.draw_char(f, Vector2(i * step, y), "+" if i in [0, n - 1] else "-", 11, Color(txt, 0.8))
			for i in maxi(1, floori((h - 20) / 11.0)):
				for x: float in [0.0, w - step]:
					ci.draw_char(f, Vector2(x, 22 + i * 11.0), "|", 11, Color(txt, 0.8))
			ci.draw_rect(Rect2(step * 2 - 2, 0, cw * 9 + 4, 14), bg)
			ci.draw_string(f, Vector2(step * 2, 11), "[ TOOLS ]", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, acc)
		"pad":
			_pad(ci, r, light, flat, bg, line)
		"sign":
			_sign(ci, r, light, u)
		"chrome":
			var p := PackedVector2Array([Vector2(12, 0), Vector2(w, 0), Vector2(w - 12, h), Vector2(0, h)])
			_poly(ci, p, Color(bg, 0.96), Color(acc, 0.85), 1.4)
			ci.draw_line(Vector2(w * 0.35, 1), Vector2(w * 0.65, 1), Color("2be8ff"), 1.5)
		"lacquer":
			_box(ci, r, bg, 2, line, 1, 5, Color(0, 0, 0, 0.16))
			ci.draw_rect(r.grow(-3), Color(line, 0.35), false, 1.0)
			var red: Color = pal["inks"][1] if pal.has("inks") else Color("b8452f")
			var c := Vector2(13, h * 0.5) if flat else Vector2(w * 0.5, 13)
			_box(ci, Rect2(c - Vector2(5, 5), Vector2(10, 10)), red, 2)
		"sacred_bar":
			_box(ci, r, bg, minf(22, h * 0.46), Color("4c78a8", 0.62), 1.4, 5)
			ci.draw_arc(Vector2(18, h * 0.5), 9, 0, TAU, 20, Color("d89878", 0.42), 1.3, true)
			ci.draw_arc(Vector2(w - 18, h * 0.5), 9, 0, TAU, 20, Color("e8cf82", 0.52), 1.3, true)


static func _cartridge(ci: Control, r: Rect2, light: bool, flat: bool, u: float) -> void:
	var w := r.size.x
	var h := r.size.y
	var g := Color("b9b8ae") if light else Color("2f454d")
	ci.draw_rect(Rect2(u * 2, u * 3, w, h), Color(0, 0, 0, 0.25))
	var line := g.darkened(0.55)
	# Two steps at the shoulders
	ci.draw_rect(Rect2(u * 6, -u * 2, w - u * 12, u * 8), line)
	ci.draw_rect(Rect2(0, u * 2, w, h - u * 2), line)
	ci.draw_rect(Rect2(u * 7, -u, w - u * 14, u * 8), g)
	ci.draw_rect(Rect2(u, u * 3, w - u * 2, h - u * 4), g)
	ci.draw_rect(Rect2(u * 7, -u, w - u * 14, u), g.lightened(0.45))
	# Ridges to hold it by
	for i in 3:
		ci.draw_rect(Rect2(u * 9, u + i * u * 2.4, w - u * 18, u), g.darkened(0.22))
		ci.draw_rect(Rect2(u * 9, u * 2 + i * u * 2.4, w - u * 18, u * 0.7), g.lightened(0.25))
	for i in floori((h - 30) / (u * 3)):
		for x: float in [u * 2, w - u * 6]:
			ci.draw_rect(Rect2(x, u * 10 + i * u * 3, u * 4, u), g.darkened(0.25))
	# The label
	var l := Rect2(12, 13, w - 24, h - 20) if flat else Rect2(8, 16, w - 16, h - 30)
	ci.draw_rect(l.grow(u), line)
	ci.draw_rect(l, Color("d4dfa8") if light else Color("0e2a33"))
	ci.draw_rect(Rect2(l.position, Vector2(l.size.x, u)), Color(1, 1, 1, 0.35))
	if flat:
		ci.draw_colored_polygon([Vector2(w * 0.5 - 5, h - 5), Vector2(w * 0.5 + 5, h - 5), Vector2(w * 0.5, h - 1)], line)


static func _desk(ci: Control, r: Rect2, bg: Color, line: Color, acc: Color, light: bool, flat: bool) -> void:
	var w := r.size.x
	var h := r.size.y
	var side := Color("3a2a8a") if light else Color("241a52")
	if not flat:
		_box(ci, r, side, 4, line, 2, 6)
		_box(ci, Rect2(6, 48, w - 12, h - 96), bg, 2)
		for i in 3:
			var stripe: Color = [Color("ff3ea5"), Color("ffd23f"), Color("35e0ff")][i]
			ci.draw_rect(Rect2(6, 40 + i * 2.5, w - 12, 1.5), stripe)
			ci.draw_rect(Rect2(6, h - 46 + i * 2.5, w - 12, 1.5), stripe)
		_desk_keys(ci, Vector2(w * 0.5, 27), line, [Vector2(w * 0.5 - 24, h - 20), Vector2(w * 0.5, h - 25), Vector2(w * 0.5 + 24, h - 20)])
		return
	var p := PackedVector2Array([Vector2(14, 0), Vector2(w - 14, 0), Vector2(w + 10, h), Vector2(-10, h)])
	_poly(ci, _moved(p, Vector2(0, 8)), Color(0, 0, 0, 0.3))
	_poly(ci, p, side, line, 2.0)
	ci.draw_colored_polygon([Vector2(-10, h), Vector2(w + 10, h), Vector2(w + 8, h + 7), Vector2(-8, h + 7)], side.darkened(0.4))
	for i in 3:
		ci.draw_line(Vector2(14 - i * 5, 5 + i * 11), Vector2(40, 5 + i * 11), [Color("ff3ea5"), Color("ffd23f"), Color("35e0ff")][i], 2.0)
		ci.draw_line(Vector2(w - 40, 5 + i * 11), Vector2(w - 14 + i * 5, 5 + i * 11), [Color("ff3ea5"), Color("ffd23f"), Color("35e0ff")][i], 2.0)
	_box(ci, Rect2(44, 5, w - 88, h - 13), bg, 3, line, 1)
	_desk_keys(ci, Vector2(20, h * 0.62), line, [Vector2(w - 31, h * 0.28), Vector2(w - 17, h * 0.51), Vector2(w - 31, h * 0.74)])


static func _desk_keys(ci: Control, c: Vector2, line: Color, keys: Array) -> void:
	# A stick that leans the way the page moves
	var lean: Vector2 = (Stage.live.get("push", Vector2.ZERO) as Vector2).limit_length(1.0) * 7.0
	ci.draw_circle(c, 13, Color("0c0820"), true, -1.0, true)
	ci.draw_arc(c, 13, 0, TAU, 28, line, 1.5, true)
	ci.draw_line(c, c + Vector2(0, -22) + lean, Color("c9c6da"), 4.0, true)
	ci.draw_circle(c + Vector2(0, -25) + lean, 9, Color("e0214a"), true, -1.0, true)
	ci.draw_circle(c + Vector2(-3, -28) + lean, 2.6, Color(1, 1, 1, 0.75), true, -1.0, true)
	for i in 3:
		var q: Vector2 = keys[i]
		ci.draw_circle(q + Vector2(0, 1.5), 7, Color("0c0820"), true, -1.0, true)
		ci.draw_circle(q, 5.6, [Color("ffd23f"), Color("35e0ff"), Color("ff3ea5")][i], true, -1.0, true)
		ci.draw_circle(q - Vector2(1.6, 1.8), 1.5, Color(1, 1, 1, 0.8), true, -1.0, true)


static func _pad(ci: Control, r: Rect2, light: bool, flat: bool, bg: Color, line: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	var g := Color("d6d4cd") if light else Color("3a3a43")
	_box(ci, r, g, 6, line, 2, 6)
	if not flat:
		_box(ci, r.grow(-6), Color("1b1b20"), 3)
		_box(ci, Rect2(6, 54, w - 12, h - 108), bg, 0)
		ci.draw_rect(Rect2(6, 52, w - 12, 2), Color("c8232c"))
		ci.draw_rect(Rect2(6, h - 54, w - 12, 2), Color("c8232c"))
		_pad_keys(ci, Vector2(w * 0.5, 29), Vector2(w * 0.5 - 12, h - 26), Vector2(w * 0.5 + 12, h - 33))
		return
	_box(ci, Rect2(6, 6, w - 12, h - 12), Color("1b1b20"), 3)
	_box(ci, Rect2(52, 6, w - 108, h - 12), bg, 0)
	ci.draw_rect(Rect2(50, 6, 2, h - 12), Color("c8232c"))
	ci.draw_rect(Rect2(w - 56, 6, 2, h - 12), Color("c8232c"))
	_pad_keys(ci, Vector2(29, h * 0.5), Vector2(w - 41, h * 0.5 + 4), Vector2(w - 18, h * 0.5 - 4))


static func _pad_keys(ci: Control, c: Vector2, b1: Vector2, b2: Vector2) -> void:
	for q: Rect2 in [Rect2(-15, -5, 30, 10), Rect2(-5, -15, 10, 30)]:
		_box(ci, Rect2(q.position + c, q.size), Color("e8e6e0"), 2)
	for q: Rect2 in [Rect2(-13, -3, 26, 6), Rect2(-3, -13, 6, 26)]:
		_box(ci, Rect2(q.position + c, q.size), Color("33333b"), 1)
	for b: Vector2 in [b1, b2]:
		_box(ci, Rect2(b - Vector2(10.5, 10.5), Vector2(21, 21)), Color("e8e6e0"), 4)
		ci.draw_circle(b, 8, Color("c8232c"), true, -1.0, true)
		ci.draw_circle(b - Vector2(2.4, 2.6), 2.0, Color(1, 1, 1, 0.6), true, -1.0, true)


static func _sign(ci: Control, r: Rect2, light: bool, u: float) -> void:
	var w := r.size.x
	var h := r.size.y
	var wood := {"a": Color("b98a55") if light else Color("5a4028"), "b": Color("a3744a") if light else Color("4c3421"), "c": Color("8a5f3c") if light else Color("3b2818")}
	# Ropes up to the branches
	var up := minf(ci.position.y + 4.0, 260.0)
	if up < 200.0:
		for x: float in [w * 0.14, w * 0.86]:
			ci.draw_rect(Rect2(x, -up, u * 2, up + 4), Color("6b4a2c"))
			for i in ceili(up / (u * 4)):
				ci.draw_rect(Rect2(x, -up + i * u * 4, u * 2, u), Color("d9b880"))
	ci.draw_rect(Rect2(u * 2, u * 3, w, h), Color(0, 0, 0, 0.22))
	ci.draw_rect(Rect2(u, 0, w - u * 2, h), wood["c"])
	ci.draw_rect(Rect2(0, u, w, h - u * 2), wood["c"])
	More._tile(ci, "signw%s" % light, ["aaaaaaabaaaaaaaaaaaa", "aabbaaaaaaaaaabbbaaa", "aaaaaaaaabbaaaaaaaaa", "aaaaaaaaaaaaaaaaaaab", "abbbaaaaaaaaabaaaaaa", "aaaaaaabbaaaaaaaaaaa", "bbbbbbbbbbbbbbbbbbbb"], wood, Rect2(u, u, w - u * 2, h - u * 2))
	var i2 := r.grow_individual(-12, -8, -12, -8)
	ci.draw_rect(i2, Color(0, 0, 0, 0.13))
	for q: Vector2 in [Vector2(5, 5), Vector2(w - 8, 5), Vector2(5, h - 8), Vector2(w - 8, h - 8)]:
		ci.draw_rect(Rect2(q, Vector2(u * 2, u * 2)), Color("4a4a50"))
		ci.draw_rect(Rect2(q, Vector2(u, u)), Color("b0b0ba"))
	var leaf := {"g": Color("5f9a4a") if light else Color("3a6a40"), "G": Color("437a3a") if light else Color("28502f"), "l": Color("8cc063") if light else Color("5a9058")}
	More._tile(ci, "signl", ["..gg....", ".gllg.gg", "gGgggglg", ".GGg.gG.", "..G....."], leaf, Rect2(-u * 2, -u * 2, u * 8, u * 5))
	More._tile(ci, "signr", [".gg..g..", "glgg.lg.", "gGgggggG", ".gG.gGg.", "....G..."], leaf, Rect2(w - u * 6, -u * 2, u * 8, u * 5))


# ---------------------------------------------------------------- Colors on the toolbar

## c: as it is to be shown. on: chosen. no: which one, some kinds change from one to the next.
static func swatch(ci: Control, kind: String, c: Color, on: bool, no: int, pal: Dictionary, seen: Callable) -> void:
	var s := ci.size
	var m := s * 0.5
	var r := minf(s.x, s.y) * 0.5
	var u := maxf(1.0, More.px())
	var light := bool(pal.get("is_light", false))
	var line := Color(pal["border"], 1.0)
	var txt := Color(pal["text"], 1.0)
	var acc := Color(pal["accent"], 1.0)
	var ink := Color.WHITE if c.get_luminance() < 0.6 else Color(0.08, 0.08, 0.10)
	var checked := false
	# A color that is close to the bar gets a pale spot behind it.
	var under := Color(pal["hud_bg"], 1.0)
	if absf(c.r - under.r) + absf(c.g - under.g) + absf(c.b - under.b) < 0.42:
		_box(ci, Rect2(Vector2.ZERO, s).grow(-0.5), Color(txt, 0.26), minf(r, 7.0))
	match kind:
		"round":
			ci.draw_circle(m, r - 2, c, true, -1.0, true)
			ci.draw_arc(m, r - 2, 0, TAU, 32, Color(txt, 0.45), 1.0, true)
		"gem":
			var d := r * (1.0 if on else 0.88)
			var p := PackedVector2Array([m + Vector2(-0.5, -0.8) * d, m + Vector2(0.5, -0.8) * d, m + Vector2(0.95, -0.2) * d, m + Vector2(0, 0.95) * d, m + Vector2(-0.95, -0.2) * d])
			_poly(ci, p, c, Color(txt, 0.75), 1.2)
			ci.draw_colored_polygon([p[0], p[1], m + Vector2(0.3, -0.2) * d, m + Vector2(-0.3, -0.2) * d], c.lightened(0.45))
			ci.draw_colored_polygon([p[1], p[2], m + Vector2(0.3, -0.2) * d], c.lightened(0.22))
			ci.draw_colored_polygon([p[4], p[3], m + Vector2(-0.3, -0.2) * d], c.darkened(0.16))
		"bead":
			if on:
				for i in 4:
					ci.draw_circle(m, r + 1 - i * 1.5, Color(c.lightened(0.3), 0.18), true, -1.0, true)
			ci.draw_circle(m, r - 3, c, true, -1.0, true)
			ci.draw_circle(m + Vector2(0, r * 0.25), r * 0.52, Color(c.lightened(0.45), 0.55), true, -1.0, true)
			ci.draw_circle(m - Vector2(r, r) * 0.28, r * 0.19, Color(1, 1, 1, 0.85), true, -1.0, true)
			ci.draw_arc(m, r - 3, 0, TAU, 32, Color(1, 1, 1, 0.55), 1.2, true)
		"leaf":
			ci.draw_set_transform(m, -0.7)
			Skins._leaf(ci, r * 0.98, c)
			ci.draw_set_transform(Vector2.ZERO)
		"block":
			ci.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), line)
			ci.draw_rect(Rect2(3, 3, s.x - 6, s.y - 6), c)
			if on:
				ci.draw_rect(Rect2(3, s.y - 10, s.x - 6, 7), ink)
			checked = true
		"chip":
			ci.draw_rect(Rect2(2, 2, s.x - 4, s.y - 4), Color(pal["hud_bg"], 1.0))
			ci.draw_rect(Rect2(2, 2, s.x - 4, (s.y - 4) * 0.66), c)
			ci.draw_rect(Rect2(2, 2, s.x - 4, s.y - 4), acc if on else line, false, 2.0 if on else 1.0)
			ci.draw_string(ci.get_theme_font("font", "Label"), Vector2(2, s.y - 3.5), str(no + 1), HORIZONTAL_ALIGNMENT_CENTER, s.x - 4, 8, txt)
		"shapes":
			var q := Rect2(3, 3, s.x - 6, s.y - 6)
			match no % 4:
				0: ci.draw_circle(m, r - 3, c, true, -1.0, true)
				1: ci.draw_rect(q, c)
				2: ci.draw_colored_polygon([Vector2(m.x, 2), Vector2(s.x - 2, s.y - 3), Vector2(2, s.y - 3)], c)
				3:
					var p := PackedVector2Array([Vector2(3, s.y - 3)])
					for i in 13:
						p.append(Vector2(3, s.y - 3) + Vector2.from_angle(-PI * 0.5 * i / 12.0) * (s.x - 6))
					ci.draw_colored_polygon(p, c)
			if on:
				ci.draw_rect(Rect2(0, 0, s.x, s.y), line, false, 2.0)
		"planet":
			ci.draw_circle(m, r * 0.72, c, true, -1.0, true)
			for i in 4:
				ci.draw_line(m + Vector2(r * (0.05 + i * 0.13), r * (0.52 - i * 0.08)), m + Vector2(r * (0.48 + i * 0.02), r * (0.02 + i * 0.10) - r * 0.15), Color(0, 0, 0, 0.35), 0.9, true)
			ci.draw_arc(m, r * 0.72, 0, TAU, 30, line, 1.5, true)
			if on or no % 2 == 1:
				ci.draw_set_transform(m, -0.4, Vector2(1, 0.30))
				ci.draw_arc(Vector2.ZERO, r * 1.06, 0.12, PI - 0.12, 20, line, 2.0 if on else 1.4, true)
				ci.draw_set_transform(Vector2.ZERO)
			if on:
				ci.draw_circle(m + Vector2(r * 0.86, -r * 0.72), 2.6, acc, true, -1.0, true)
				ci.draw_arc(m + Vector2(r * 0.86, -r * 0.72), 2.6, 0, TAU, 12, line, 1.0, true)
			checked = true
		"light":
			var p := PackedVector2Array([Vector2(1, 3), Vector2(s.x - 9, 3), Vector2(s.x - 1, m.y), Vector2(s.x - 9, s.y - 3), Vector2(1, s.y - 3), Vector2(8, m.y)])
			_poly(ci, p, c, Color(1, 1, 1, 0.9) if on else Color(txt, 0.35), 2.0 if on else 1.0)
			ci.draw_line(Vector2(4, 5.5), Vector2(s.x - 10, 5.5), Color(1, 1, 1, 0.45), 1.5)
			checked = true
		"lamp":
			for x in 3:
				for y in 3:
					var q := m + Vector2(x - 1, y - 1) * r * 0.62
					ci.draw_circle(q, r * 0.26, c, true, -1.0, true)
					ci.draw_arc(q, r * 0.26, 0, TAU, 14, Color(txt, 0.25), 0.8, true)
			if on:
				ci.draw_arc(m, r + 2.0, 0, TAU, 30, acc, 1.8, true)
			checked = true
		"key":
			var d := 3.0 if on else 0.0
			_box(ci, Rect2(1, 3, s.x - 2, s.y - 3), Color("14110e"), 4)
			_box(ci, Rect2(2, 2 + d, s.x - 4, s.y - 8), Color(pal["btn_bg"], 1.0).lightened(0.08), 3, Color(0, 0, 0, 0.35), 1)
			_box(ci, Rect2(5, 5 + d, s.x - 10, s.y - 15), c, 2, Color(1, 1, 1, 0.45 if c.get_luminance() < 0.15 else 0.0), 1)
			ci.draw_rect(Rect2(6, 6 + d, s.x - 12, 1.5), Color(1, 1, 1, 0.4))
			if on:
				ci.draw_circle(Vector2(s.x - 5, 4), 2.2, Color("ff4a2a"), true, -1.0, true)
			checked = true
		"tube":
			var p := PackedVector2Array([Vector2(7, 3), Vector2(s.x - 1, 3), Vector2(s.x - 7, s.y - 3), Vector2(1, s.y - 3)])
			var cl := p.duplicate()
			cl.append(p[0])
			cl.append(p[1])
			ci.draw_polyline(cl, Color(c.lightened(0.15), 0.28), 7.0, true)
			_poly(ci, p, Color(c, 0.9 if on else 0.42), c.lightened(0.3), 2.0)
			if on:
				ci.draw_polyline(cl, Color(1, 1, 1, 0.85), 1.0, true)
			checked = true
		"pixel":
			ci.draw_rect(Rect2(0, 0, s.x, s.y), line)
			ci.draw_rect(Rect2(u, u, s.x - u * 2, s.y - u * 2), Color.WHITE if on else c.darkened(0.25))
			ci.draw_rect(Rect2(u * 2, u * 2, s.x - u * 4, s.y - u * 4), c)
			ci.draw_rect(Rect2(u * 2, u * 2, s.x - u * 4, u), c.lightened(0.45))
			ci.draw_rect(Rect2(u * 2, s.y - u * 3, s.x - u * 4, u), c.darkened(0.3))
		"shades":
			# Built from the dots the page is built from
			ci.draw_rect(Rect2(0, 0, s.x, s.y), line)
			var cells := 6
			var q := (minf(s.x, s.y) - u * 4) / cells
			for x in cells:
				for y in cells:
					ci.draw_rect(Rect2(u * 2 + x * q, u * 2 + y * q, q + 0.4, q + 0.4), seen.call(x, y))
			if on:
				ci.draw_rect(Rect2(-u, -u, s.x + u * 2, s.y + u * 2), acc, false, u * 2)
			checked = true
		"button":
			ci.draw_circle(m + Vector2(0, 2), r - 1, Color(0, 0, 0, 0.45), true, -1.0, true)
			ci.draw_circle(m, r - 1, Color("e4e2ea") if light else Color("8a86a0"), true, -1.0, true)
			ci.draw_circle(m + Vector2(0, 1.5 if on else -0.5), r - 4, c, true, -1.0, true)
			ci.draw_arc(m + Vector2(0, 1.5 if on else -0.5), r - 6.5, -2.6, -0.9, 10, Color(1, 1, 1, 0.55), 2.0, true)
			if on:
				ci.draw_arc(m, r + 1.5, 0, TAU, 32, acc, 2.0, true)
			checked = true
		"ore":
			var g := Color("8f8f8f") if light else Color("5a5a62")
			var q := s.x / 8.0
			for x in 8:
				for y in 8:
					var v := sin(x * 12.9 + y * 78.2) * 43758.5
					ci.draw_rect(Rect2(x * q, y * q, q + 0.4, q + 0.4), g.darkened(0.12 * (v - floorf(v))))
			for o: Vector2i in [Vector2i(1, 1), Vector2i(2, 1), Vector2i(2, 2), Vector2i(5, 1), Vector2i(6, 2), Vector2i(5, 2), Vector2i(3, 4), Vector2i(4, 4), Vector2i(4, 5), Vector2i(1, 5), Vector2i(1, 6), Vector2i(2, 6), Vector2i(6, 5), Vector2i(6, 6), Vector2i(5, 6), Vector2i(3, 3)]:
				ci.draw_rect(Rect2(o.x * q, o.y * q, q + 0.4, q + 0.4), c if (o.x + o.y) % 3 != 0 else c.lightened(0.35))
			ci.draw_rect(Rect2(0, 0, s.x, s.y), Color.WHITE if on else Color("101010"), false, u * (2.0 if on else 1.0))
			checked = true
		"cup":
			var b := Rect2(3, 8, s.x - 11, s.y - 11)
			ci.draw_rect(b.grow(u), line)
			ci.draw_rect(Rect2(b.end.x + u, b.position.y + 3, u * 3, b.size.y - 8), line)
			ci.draw_rect(Rect2(b.end.x + u, b.position.y + 3 + u, u * 1.6, b.size.y - 8 - u * 2), Color(pal["hud_bg"], 1.0))
			ci.draw_rect(b, c)
			ci.draw_rect(Rect2(b.position, Vector2(b.size.x, u * 1.5)), c.lightened(0.4))
			if on:
				for i in 3:
					ci.draw_rect(Rect2(b.position.x + 2 + i * 5, 1 + (i % 2) * u, u, u * 3), txt)
				ci.draw_rect(Rect2(1, s.y - u, s.x - 6, u * 1.6), acc)
			checked = true
		"signal":
			ci.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), Color(0, 0, 0, 0.5 if not light else 0.08))
			ci.draw_rect(Rect2(4, 4, s.x - 8, s.y - 8), c)
			ci.draw_rect(Rect2(4.5, 4.5, s.x - 9, s.y - 9), Color(txt, 0.4), false, 1.0)
			for i in 4:
				var q := Vector2(s.x if i in [1, 2] else 0.0, s.y if i > 1 else 0.0)
				var d := Vector2(-1.0 if i in [1, 2] else 1.0, -1.0 if i > 1 else 1.0)
				ci.draw_rect(Rect2(q, Vector2(d.x * 7, d.y * 1.6)).abs(), acc if on else Color(line, 0.7))
				ci.draw_rect(Rect2(q, Vector2(d.x * 1.6, d.y * 7)).abs(), acc if on else Color(line, 0.7))
			checked = true
		"cell":
			ci.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), c if on else Color(c, 0.75))
			ci.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), txt, false, 2.0 if on else 1.0)
			ci.draw_string(Stage.font("DepartureMono.otf"), Vector2(0, m.y + 5), ">" if on else str(no), HORIZONTAL_ALIGNMENT_CENTER, s.x, 11, ink)
			checked = true
		"mushroom":
			var q := s.x / 11.0
			var rows := ["...ooooo...", "..occwcco..", ".occwwccco.", "ocwccccwwco", "owwcccccwco", "occcccccoco", ".ooootoooo.", "...ottto...", "...ottto...", "...ottto...", "....ooo...."]
			for y in 11:
				for x in 11:
					var ch: String = str(rows[y])[x]
					if ch != ".":
						ci.draw_rect(Rect2(x * q, y * q, q + 0.4, q + 0.4), {"o": line, "c": c, "w": Color("fff6e4"), "t": Color("f0dcb8")}.get(ch, line))
			if on:
				ci.draw_rect(Rect2(0, s.y - 1, s.x, u * 1.5), acc)
			checked = true
		"eq":
			for i in 3:
				var bh := (r * 0.75) * (0.55 + 0.45 * absf(sin(i * 1.8 + no)))
				ci.draw_rect(Rect2(m.x - 8 + i * 6, s.y - 4 - bh, 4, bh), c)
			if on:
				ci.draw_rect(Rect2(2, s.y - 2, s.x - 4, 2), acc)
			checked = true
		"hanko":
			_box(ci, Rect2(2, 2, s.x - 4, s.y - 4), c, 3, Color("f2e8d4") if on else c.darkened(0.3), 2.0 if on else 1.0)
		"vesica":
			ci.draw_circle(m + Vector2(-2.5, 0), r * 0.68, Color(c, 0.85), true, -1.0, true)
			ci.draw_circle(m + Vector2(2.5, 0), r * 0.68, Color(c.lightened(0.25), 0.72), true, -1.0, true)
	if on and not checked:
		var t := maxf(2.0, r * 0.17)
		var p := PackedVector2Array([m + Vector2(-0.38, 0.02) * r, m + Vector2(-0.08, 0.32) * r, m + Vector2(0.42, -0.34) * r])
		ci.draw_polyline(p, Color(Color.BLACK if ink == Color.WHITE else Color.WHITE, 0.35), t + 2.0, true)
		ci.draw_polyline(p, ink, t, true)


