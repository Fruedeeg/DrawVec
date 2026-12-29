extends RefCounted
## What the floating toolbar is made of and how the colors on it look. A shape gets room around the
## buttons (PAD) and may draw a little beyond it; the buttons themselves stay where fingers expect them.

const More := preload("res://more_themes.gd")
const Stage := preload("res://theme_stage.gd")
const Skins := preload("res://control_skins.gd")

## Room at the ends of the bar, above and below it, for a bar that lies flat
const PAD := {"glass": [16, 8, 8], "ice": [18, 8, 8], "tray": [26, 8, 8], "slab": [10, 20, 8], "torn": [14, 10, 12], "rules": [10, 10, 10], "dimension": [10, 8, 8], "balloon": [12, 9, 9], "bauhaus": [38, 8, 8], "skiff": [44, 9, 15], "cloud": [22, 12, 12],
	"cookie": [16, 12, 12], "film": [12, 15, 15], "wing": [34, 9, 10], "lamps": [30, 8, 8], "tape": [52, 9, 11], "neon": [24, 8, 8], "toolwin": [8, 21, 8], "cartridge": [16, 15, 10], "desk": [50, 9, 12], "hotbar": [8, 8, 8], "platter": [22, 9, 11],
	"bracket": [16, 10, 10], "ascii": [16, 16, 13], "pad": [62, 10, 10], "sign": [18, 11, 11],
	"scroll": [22, 9, 9], "sub": [20, 9, 9], "chrome": [22, 8, 8], "arch": [22, 10, 9], "tactical": [16, 10, 10], "lacquer": [18, 8, 8], "gel": [20, 9, 9], "brass": [22, 9, 9], "orrery": [20, 9, 9], "cutout": [14, 10, 10],
	"klimt_bar": [22, 9, 9], "impasto_bar": [18, 9, 9], "destijl": [14, 8, 8], "polka_bar": [20, 10, 10], "sacred_bar": [22, 9, 9], "diner_bar": [18, 9, 9]}


## How far a shape reaches above and below the bar
const OVER := {"skiff": [24, 20], "desk": [20, 8], "cloud": [12, 6], "hotbar": [20, 4], "pad": [16, 0], "cookie": [6, 6], "balloon": [2, 20], "dimension": [0, 18], "ice": [4, 6], "slab": [0, 8], "bauhaus": [0, 7], "torn": [6, 4], "wing": [2, 12], "sign": [8, 4], "cartridge": [4, 4]}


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


# An outline with waves all around, for clouds and cookies.
static func _wavy(r: Rect2, step: float, deep: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	var i := r.grow(-deep)
	for side in 4:
		var a: Vector2 = [i.position, Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y)][side]
		var b: Vector2 = [Vector2(i.end.x, i.position.y), i.end, Vector2(i.position.x, i.end.y), i.position][side]
		var n := maxi(1, roundi(a.distance_to(b) / step))
		var out := (b - a).normalized().orthogonal()
		for k in n:
			for j in 8:
				var t := (k + j / 8.0) / n
				p.append(a.lerp(b, t) + out * deep * sqrt(1.0 - pow(2.0 * j / 8.0 - 1.0, 2.0)))
	return p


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
			for i in 5:
				_box(ci, r.grow(6 - i), Color(acc, 0.035), rad + 6)
			_box(ci, r, Color(bg, 0.80), rad, Color(1, 1, 1, 0.55 if light else 0.34), 1.5, 12, Color(acc, 0.20))
			_box(ci, Rect2(a + Vector2(rad * 0.7, 3), Vector2(w - rad * 1.4, minf(h * 0.32, 18))), Color(1, 1, 1, 0.30 if light else 0.09), 9)
			ci.draw_rect(Rect2(a.x + rad, e.y - 2.5, w - rad * 2, 1.5), Color(acc, 0.85))
			for i in 3:
				ci.draw_circle(Vector2(a.x + rad + (w - rad * 2) * (0.18 + i * 0.31), e.y - 1.8), 2.6, [acc, Color("8f7cff"), Color("ff6ac0")][i], true, -1.0, true)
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
			ci.draw_rect(Rect2(a + Vector2(7, 7), r.size), acc)
			ci.draw_rect(r, line)
			ci.draw_rect(Rect2(a + Vector2(3, 17), r.size - Vector2(6, 20)), bg)
			var f := Stage.font("SpaceGrotesk.ttf")
			ci.draw_string(f, Vector2(8, 13), "TOOLS", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, bg)
			if w > 150:
				ci.draw_string(f, Vector2(0, 13), "N°%02d" % int(Stage.info["at"]), HORIZONTAL_ALIGNMENT_RIGHT, w - 8, 12, acc)
		"torn":
			var top := PackedVector2Array()
			var bot := PackedVector2Array()
			var n := maxi(4, int(w / 7.0))
			for i in n + 1:
				var x := w * i / n
				top.append(Vector2(x, 2.0 + 1.0 * sin(i * 2.7)))
				bot.append(Vector2(w - x, h - 3.0 + 2.6 * sin(i * 1.9) * absf(sin(i * 0.7))))
			var p := top + bot
			_poly(ci, _moved(p, Vector2(2, 5)), Color(0, 0, 0, 0.17))
			_poly(ci, p, bg)
			ci.draw_polyline(bot, Color(line, 0.55), 1.2, true)
			ci.draw_polyline(_moved(bot, Vector2(0, -2.5)), Color(line, 0.12), 1.0, true)
			for i in floori((h - 14.0) / 11.0):
				ci.draw_rect(Rect2(4, 14 + i * 11.0, w - 8, 1), Color(Color("5a8ac0"), 0.16))
			for i in 2:
				ci.draw_set_transform(Vector2(10 + i * (w - 20), 3), -0.5 + i * 1.0)
				ci.draw_rect(Rect2(-21, -7, 42, 14), Color(Color("f0c95a") if i == 0 else Color("e58a94"), 0.80 if light else 0.62))
				for k in 7:
					ci.draw_rect(Rect2(-19 + k * 6, -7, 2, 14), Color(1, 1, 1, 0.18))
			ci.draw_set_transform(Vector2.ZERO)
		"rules":
			ci.draw_rect(r, bg)
			for y: Array in [[0.0, 3.0], [5.0, 1.0], [h - 6.0, 1.0], [h - 3.0, 3.0]]:
				ci.draw_rect(Rect2(0, y[0], w, y[1]), line)
			for x: float in [0.0, w]:
				for i in 4:
					ci.draw_circle(Vector2(x, h * 0.5), 5.0 - i, line if i % 2 == 0 else bg, true, -1.0, true)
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
		"balloon":
			for k in 2:
				var o := Vector2(4, 4) if k == 0 else Vector2.ZERO
				var c := Color(pal.get("shadow_color", Color.BLACK), 1.0) if k == 0 else bg
				var ink := c if k == 0 else line
				if flat:
					var x := 44.0
					ci.draw_colored_polygon([Vector2(x - 3, h - 6) + o, Vector2(x + 33, h - 6) + o, Vector2(x - 14, h + 22) + o], ink)
				_box(ci, Rect2(a + o, r.size), c, minf(20, h * 0.4), ink, 3)
				if k == 1 and flat:
					ci.draw_colored_polygon([Vector2(44, h - 5), Vector2(71, h - 5), Vector2(36, h + 15)], bg)
			for i in floori(w / 7.0):
				for j in 3:
					var s := 2.4 - j * 0.7
					if i * 7.0 > 12 and i * 7.0 < w - 12:
						ci.draw_circle(Vector2(i * 7.0 + (3.5 if j % 2 == 1 else 0.0), h - 7 - j * 5.0), s, Color(1, 1, 1, 0.5) if light else Color(acc, 0.35), true, -1.0, true)
		"bauhaus":
			var red := Color("e2432a") if light else Color("ff6a4d")
			var blue := Color("2b55d4") if light else Color("4f7bff")
			var yel := Color("f2c230")
			ci.draw_rect(Rect2(a + Vector2(6, 6), r.size), Color(line, 1.0) if light else blue)
			ci.draw_rect(r, bg)
			var s := 32.0
			if flat:
				ci.draw_rect(Rect2(0, 0, s, h), blue)
				ci.draw_circle(Vector2(s * 0.5, h * 0.5), minf(s, h) * 0.40, yel, true, -1.0, true)
				ci.draw_rect(Rect2(w - s, 0, s, h), red)
				ci.draw_colored_polygon([Vector2(w - s, h), Vector2(w, h), Vector2(w, 0)], Color("15161a") if light else Color("f7f1e3"))
			else:
				ci.draw_rect(Rect2(0, 0, w, s), blue)
				ci.draw_circle(Vector2(w * 0.5, s * 0.5), minf(s, w) * 0.40, yel, true, -1.0, true)
				ci.draw_rect(Rect2(0, h - s, w, s), red)
			ci.draw_rect(r, line, false, 2.0)
		"skiff":
			_skiff(ci, r, bg, line, acc, light, flat)
		"cloud":
			var p := _wavy(r.grow(2), 30.0, 9.0)
			_poly(ci, _moved(p, Vector2(0, 6)), Color(0, 0, 0, 0.13))
			_poly(ci, p, bg, Color(line, 0.28 if light else 0.5), 1.6)
			for i in maxi(2, int(w / 120.0)):
				ci.draw_arc(Vector2(40 + i * 118.0, h - 7), 8, 0.3, PI * 0.8, 12, Color(line, 0.2), 1.6, true)
			if flat:
				# A sun, or at night the moon, looks out behind it
				var c := Vector2(w - 14, 0)
				ci.draw_circle(c, 11, Color("ffd56b") if light else Color("e9e4f7"), true, -1.0, true)
				_poly(ci, PackedVector2Array([Vector2(w - 34, 12), Vector2(w - 22, 3), Vector2(w - 8, 6), Vector2(w - 2, 16), Vector2(w - 10, 26), Vector2(w - 34, 24)]), bg)
		"cookie":
			var dough := Color("e6b272") if light else Color("7a4a34")
			var p := _wavy(r.grow(3), 17.0, 6.0)
			_poly(ci, _moved(p, Vector2(0, 5)), Color(0, 0, 0, 0.17))
			_poly(ci, p, dough)
			_box(ci, r.grow(-5), bg, minf(20, h * 0.35), Color(1, 1, 1, 0.5 if light else 0.12), 2)
			for i in floori(w / 34.0):
				for y: float in [0.5, h - 0.5]:
					ci.draw_circle(Vector2(17 + i * 34.0, y), 1.7, dough.darkened(0.35), true, -1.0, true)
			for i in 9:
				ci.draw_set_transform(Vector2(12 + fmod(i * 97.0, maxf(1, w - 24)), 9 if i % 2 == 0 else h - 9), i * 1.3)
				_box(ci, Rect2(-4, -1.4, 8, 2.8), [Color("7fe0c8"), Color("ffd166"), Color("8ec5ff"), acc][i % 4], 1.4)
			ci.draw_set_transform(Vector2.ZERO)
		"film":
			_box(ci, r, Color("111213"), 3, Color(0, 0, 0, 0.8), 1, 6)
			var hole := Color("e9e6dd") if light else Color("4a4d50")
			if flat:
				for i in floori((w - 8) / 15.0):
					for y: float in [4.0, h - 11.0]:
						_box(ci, Rect2(6 + i * 15.0, y, 9, 7), hole, 2)
				ci.draw_rect(Rect2(3, 14, w - 6, h - 28), bg)
			else:
				for i in floori((h - 8) / 15.0):
					for x: float in [4.0, w - 11.0]:
						_box(ci, Rect2(x, 6 + i * 15.0, 7, 9), hole, 2)
				ci.draw_rect(Rect2(14, 3, w - 28, h - 6), bg)
		"wing":
			_wing(ci, r, bg, acc, light, flat)
		"lamps":
			var rad := minf(w, h) * 0.5 if minf(w, h) < 60 else 30.0
			_box(ci, r, bg, rad, line, 1, 5)
			for s in 2:
				for i in 3:
					for k in (floori((h if flat else w) / 8.0) - 2):
						var q := Vector2(9 + i * 7.0, 8 + k * 8.0) if flat else Vector2(8 + k * 8.0, 9 + i * 7.0)
						if s == 1:
							q = r.end - q
						if Rect2(a, r.size).grow(-5).has_point(q) and (q - Vector2(rad if s == 0 else w - rad, clampf(q.y, rad, h - rad))).length() < rad + 60:
							var lit := (k + i * 2 + int(spin / 60.0)) % 7 == 0
							ci.draw_circle(q, 1.9, acc if lit else Color(txt, 0.20), true, -1.0, true)
		"tape":
			_tape(ci, r, pal, bg, light, flat, spin)
		"neon":
			var c := 18.0
			var p := PackedVector2Array([Vector2(c, 0), Vector2(w, 0), Vector2(w, h - c), Vector2(w - c, h), Vector2(0, h), Vector2(0, c)]) if flat else PackedVector2Array([Vector2(c, 0), Vector2(w, 0), Vector2(w, h - c), Vector2(w - c, h), Vector2(0, h), Vector2(0, c)])
			var closed := p.duplicate()
			closed.append(p[0])
			closed.append(p[1])
			for i in 3:
				ci.draw_polyline(closed, Color(acc, 0.09), 14.0 - i * 4.0, true)
			_poly(ci, p, Color(bg, 0.94), acc, 2.0)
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
		"scroll":
			_box(ci, r, bg, 8, Color("c99846"), 2, 6)
			for i in 2:
				var sx := 6.0 if i == 0 else w - 6.0
				_box(ci, Rect2(sx - 5, -3, 10, h + 6), Color("c99846"), 5, Color("4a2e16"), 1.5)
		"sub":
			var hull := Color("183846") if not light else Color("567d8c")
			_box(ci, r, hull, h * 0.45, Color("c79a4b"), 2.5, 8)
			ci.draw_rect(Rect2(14, 3, maxf(0, w - 28), 2), Color(acc, 0.65))
			for i in 2:
				ci.draw_circle(Vector2(12 if i == 0 else w - 12, h * 0.5), 3.0, Color("c79a4b"), true, -1.0, true)
		"chrome":
			var p := PackedVector2Array([Vector2(12, 0), Vector2(w, 0), Vector2(w - 12, h), Vector2(0, h)])
			_poly(ci, p, Color(bg, 0.94), Color("ff2e9c"), 2.0)
			ci.draw_line(Vector2(16, 2), Vector2(w - 4, 2), Color("2be8ff"), 2.0)
		"arch":
			var gold := Color("c8a052") if light else Color("e8c474")
			_box(ci, r, bg, minf(22, h * 0.45), gold, 2.0, 5)
			ci.draw_arc(Vector2(10, h * 0.5), 6, PI * 0.5, PI * 1.5, 12, gold, 1.8, true)
			ci.draw_arc(Vector2(w - 10, h * 0.5), 6, -PI * 0.5, PI * 0.5, 12, gold, 1.8, true)
		"tactical":
			_box(ci, r, Color(bg, 0.96), 3, acc, 1.5)
			for i in 4:
				var c := Vector2(w if i in [1, 2] else 0.0, h if i > 1 else 0.0)
				var d := Vector2(-1.0 if i in [1, 2] else 1.0, -1.0 if i > 1 else 1.0)
				ci.draw_rect(Rect2(c, Vector2(d.x * 12, d.y * 2.5)).abs(), acc)
				ci.draw_rect(Rect2(c, Vector2(d.x * 2.5, d.y * 12)).abs(), acc)
		"lacquer":
			_box(ci, r, bg, 3, Color(txt, 0.55), 1.4, 5)
			ci.draw_rect(Rect2(r.position + Vector2(0, 0), Vector2(4.0, r.size.y)), Color("b43c2f"))
			ci.draw_polyline([Vector2(w * 0.25, h - 2), Vector2(w * 0.27, h - 6), Vector2(w * 0.30, h - 3)], Color("c8a042", 0.55), 1.1, true)
		"gel":
			var rad := minf(h if flat else w, 72.0) * 0.5
			_box(ci, r, Color(bg, 0.84), rad, Color(1, 1, 1, 0.85 if light else 0.48), 2.0, 10, Color(acc, 0.25))
			_box(ci, Rect2(rad * 0.5, 3, maxf(0, w - rad), minf(h * 0.34, 18)), Color(1, 1, 1, 0.42), 9)
		"brass":
			_box(ci, r, bg, 6, Color("c89442"), 2.0, 6)
			for q: Vector2 in [Vector2(9, 9), Vector2(w - 9, 9), Vector2(9, h - 9), Vector2(w - 9, h - 9)]:
				Stage._screw(ci, q, Color("c89442"), 2.6)
		"orrery":
			_box(ci, r, Color(bg, 0.92), minf(20, h * 0.45), Color(acc, 0.8), 1.5, 8)
			ci.draw_arc(Vector2(w * 0.5, h * 0.5), minf(w, h) * 0.48, 0, TAU, 24, Color(acc, 0.22), 1.2, true)
		"cutout":
			ci.draw_rect(Rect2(a + Vector2(5, 5), r.size), acc)
			ci.draw_rect(r, bg)
			ci.draw_rect(r, txt, false, 2.5)
		"klimt_bar":
			_box(ci, r, bg, 5, Color("cfae5e", 0.82), 1.5, 6)
			ci.draw_rect(Rect2(r.position + Vector2(12, 1.5), Vector2(maxf(0, w - 24), 1.0)), Color("cfae5e", 0.42))
			ci.draw_rect(Rect2(r.position + Vector2(12, h - 2.5), Vector2(maxf(0, w - 24), 1.0)), Color("2e6e56", 0.48))
		"impasto_bar":
			_box(ci, r, bg, minf(20, h * 0.42), Color("e6c462", 0.72), 1.5, 5)
			for i in 3:
				ci.draw_arc(Vector2(18 + i * (w - 36) * 0.5, h * 0.5), 14, 0, PI, 14, Color("6c86b0", 0.26), 1.6, true)
		"destijl":
			ci.draw_rect(r, bg)
			ci.draw_rect(Rect2(0, 0, 5, h), Color("c82c24"))
			ci.draw_rect(Rect2(w - 5, 0, 5, h), Color("244ea8"))
			ci.draw_rect(Rect2(5, 0, w - 10, 2.5), Color("e8c230"))
			ci.draw_rect(r, Color(txt, 0.85), false, 1.8)
		"polka_bar":
			_box(ci, r, bg, minf(22, h * 0.46), Color(txt, 0.35), 1.4, 5)
			for i in floori(w / 28.0):
				var dr_p := 2.0 + (i % 3) * 0.6
				ci.draw_circle(Vector2(14 + i * 28.0, 5 if i % 2 == 0 else h - 5), dr_p, Color(acc, 0.48), true, -1.0, true)
		"sacred_bar":
			_box(ci, r, bg, minf(22, h * 0.46), Color("4c78a8", 0.62), 1.4, 5)
			ci.draw_arc(Vector2(18, h * 0.5), 9, 0, TAU, 20, Color("d89878", 0.42), 1.3, true)
			ci.draw_arc(Vector2(w - 18, h * 0.5), 9, 0, TAU, 20, Color("e8cf82", 0.52), 1.3, true)
		"diner_bar":
			_box(ci, r, bg, 3, Color("56726e", 0.72), 1.4, 5)
			ci.draw_rect(Rect2(6, 1.5, maxf(0, w - 12), 1.5), Color("e2b668", 0.68))
			ci.draw_rect(Rect2(6, h - 3, maxf(0, w - 12), 1.5), Color("964a32", 0.55))


static func _skiff(ci: Control, r: Rect2, bg: Color, line: Color, acc: Color, light: bool, flat: bool) -> void:
	var w := r.size.x
	var h := r.size.y
	if not flat:
		_rocket(ci, r, bg, line, acc, Color("6fc0b4") if light else Color("58b8b0"))
		return
	var teal := Color("6fc0b4") if light else Color("58b8b0")
	# Fin and pennant. They stand before the page, which stays pale when the bar is dark.
	var edge := line if light else bg
	var fin := PackedVector2Array([Vector2(w - 46, 3), Vector2(w - 18, -20), Vector2(w - 6, -20), Vector2(w - 14, 8)])
	_poly(ci, fin, teal, edge, 1.6)
	ci.draw_line(Vector2(22, 8), Vector2(22, -24), edge, 1.6, true)
	var sway := 2.0 * sin(float(Stage.live.get("ink", 0.0)) * 0.02)
	_poly(ci, PackedVector2Array([Vector2(22, -24), Vector2(46, -19 + sway), Vector2(36, -15 + sway), Vector2(48, -10 - sway), Vector2(22, -9)]), acc, edge, 1.4)
	var p := PackedVector2Array([Vector2(-14, 12)])
	for i in 7:
		p.append(Vector2(-14, 12).bezier_interpolate(Vector2(4, 0), Vector2(20, 0), Vector2(40, 0), (i + 1) / 7.0))
	p.append(Vector2(w - 34, 0))
	for i in 7:
		p.append(Vector2(w - 34, 0).bezier_interpolate(Vector2(w - 10, 0), Vector2(w + 4, 6), Vector2(w + 12, 16), (i + 1) / 7.0))
	for i in 9:
		p.append(Vector2(w + 12, 16).bezier_interpolate(Vector2(w - 6, h * 0.7), Vector2(w - 26, h), Vector2(w - 70, h), (i + 1) / 9.0))
	p.append(Vector2(72, h))
	for i in 9:
		p.append(Vector2(72, h).bezier_interpolate(Vector2(30, h), Vector2(4, h * 0.62), Vector2(-14, 12), (i + 1) / 9.0) if i < 8 else Vector2(-12.5, 14))
	_poly(ci, _moved(p, Vector2(0, 9)), Color(line, 0.14))
	_poly(ci, p, bg, line, 2.0)
	ci.draw_line(Vector2(2, 20), Vector2(26, 9), Color(line, 0.55), 1.0, true)
	ci.draw_polyline([Vector2(24, h - 14), Vector2(66, h - 5), Vector2(w - 66, h - 5), Vector2(w - 18, h - 16)], Color(line, 0.7), 1.1, true)
	for i in floori((w - 160) / 7.0):
		var x := 80 + i * 7.0
		if i % 9 < 5:
			ci.draw_line(Vector2(x, h - 4.5), Vector2(x - 4, h - 1), Color(line, 0.6), 0.9, true)
	# Portholes and a stone that lets it float
	for i in 2:
		var c := Vector2(20 if i == 0 else w - 20, 22)
		ci.draw_circle(c, 6, teal, true, -1.0, true)
		ci.draw_arc(c, 6, 0, TAU, 24, line, 1.5, true)
		ci.draw_arc(c, 3.6, 3.4, 4.8, 8, Color(1, 1, 1, 0.8), 1.3, true)
	_poly(ci, PackedVector2Array([Vector2(w * 0.5 - 15, h + 7), Vector2(w * 0.5 + 12, h + 6), Vector2(w * 0.5 + 18, h + 11), Vector2(w * 0.5 + 4, h + 18), Vector2(w * 0.5 - 12, h + 14)]), teal, edge, 1.3)


static func _wing(ci: Control, r: Rect2, bg: Color, acc: Color, light: bool, flat: bool) -> void:
	var w := r.size.x
	var h := r.size.y
	var c := 20.0
	var p := PackedVector2Array([Vector2(-6, 6), Vector2(16, 0), Vector2(w - 16, 0), Vector2(w + 6, 6), Vector2(w - 14, h - 5), Vector2(w - 34, h), Vector2(34, h), Vector2(14, h - 5)]) if flat else PackedVector2Array([Vector2(c, 0), Vector2(w, 0), Vector2(w, h - c), Vector2(w - c, h), Vector2(0, h), Vector2(0, c)])
	_poly(ci, _moved(p, Vector2(0, 7)), Color(0, 0, 0, 0.22))
	# Glow of the engines
	if flat:
		for i in 5:
			ci.draw_rect(Rect2(w * 0.5 - 90 + i * 9, h - 1 + i * 2.2, 180 - i * 18, 3), Color(acc, 0.22 - i * 0.04))
	_poly(ci, p, bg, bg.darkened(0.45), 1.5)
	var shine := PackedVector2Array([p[0].lerp(p[1], 0.3) + Vector2(0, 1), p[1] + Vector2(0, 1), p[2] + Vector2(0, 1), p[3].lerp(p[2], 0.3) + Vector2(0, 1), Vector2(w - 22, h * 0.30), Vector2(22, h * 0.30)]) if flat else PackedVector2Array([Vector2(c, 2), Vector2(w - 2, 2), Vector2(w - 2, 30), Vector2(4, 30), Vector2(4, c)])
	ci.draw_colored_polygon(shine, Color(1, 1, 1, 0.6 if light else 0.10))
	if flat:
		ci.draw_polyline([Vector2(-2, 9), Vector2(17, 4), Vector2(w - 17, 4), Vector2(w + 2, 9)], acc, 2.0, true)
		for i in 5:
			for s in 2:
				var x := 8.0 + i * 5.0 if s == 0 else w - 8.0 - i * 5.0
				ci.draw_line(Vector2(x + (3 if s == 0 else -3), h * 0.42 + i), Vector2(x, h * 0.42 + 9 + i), Color(acc, 0.95 - i * 0.17), 2.2, true)


static func _tape(ci: Control, r: Rect2, pal: Dictionary, bg: Color, light: bool, flat: bool, spin: float) -> void:
	var w := r.size.x
	var h := r.size.y
	var shell := Color("d9cfb9") if light else Color("2b2721")
	_box(ci, r, shell, 9, shell.darkened(0.55), 2, 6)
	_box(ci, r.grow(-4), shell.lightened(0.07), 6)
	var inner := r.grow_individual(-46, -6, -46, -8) if flat else r.grow_individual(-6, -46, -8, -46)
	_box(ci, inner, bg, 5, shell.darkened(0.45), 1)
	for i in 2:
		var c := Vector2(25 + i * (w - 50), h * 0.5) if flat else Vector2(w * 0.5, 25 + i * (h - 50))
		var full := clampf(float(Stage.live.get("at", 0.0)), 0.0, 1.0)
		ci.draw_circle(c, 17.5, Color("171411"), true, -1.0, true)
		ci.draw_circle(c, lerpf(10.0, 16.0, 1.0 - full if i == 0 else full), Color("5a3b28"), true, -1.0, true)
		ci.draw_circle(c, 8.5, Color("efe6d2"), true, -1.0, true)
		for k in 6:
			var d := Vector2.from_angle(k * TAU / 6.0 + spin * 0.03)
			ci.draw_line(c + d * 4.5, c + d * 8.5, Color("171411"), 2.6, true)
		ci.draw_circle(c, 3.2, Color("171411"), true, -1.0, true)
	if flat:
		for i in 4:
			ci.draw_rect(Rect2(48, h - 6.5 + i * 1.4, w - 96, 1.4), [Color("d9542b"), Color("e8963a"), Color("e6c65a"), Color("3f8f86")][i])
	for q: Vector2 in [Vector2(7, 7), Vector2(w - 7, 7), Vector2(7, h - 7), Vector2(w - 7, h - 7)]:
		Stage._screw(ci, q, shell, 2.6)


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
	# The cable
	var pts := PackedVector2Array()
	var up := ci.position.y + 6.0
	for i in 17:
		pts.append(Vector2(w * 0.5 + 26.0 * sin(i * 0.5) * i / 16.0, -i * up / 16.0))
	if up < 220.0:
		ci.draw_polyline(pts, Color("1b1b20"), 3.0, true)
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
		"scribble":
			var p := PackedVector2Array()
			for i in 12:
				p.append(Vector2(3.0 + (s.x - 6.0) * i / 11.0, m.y + (r - 4) * (0.92 if i % 2 == 0 else -0.92) * (0.8 + 0.2 * sin(i * 1.7 + no))))
			ci.draw_polyline(p, c, 3.4, true)
			ci.draw_polyline(_moved(p, Vector2(1.4, 1.0)), Color(c, 0.55), 2.0, true)
			if on:
				ci.draw_arc(m, r - 0.5, 0.3, TAU + 0.6, 30, txt, 1.6, true)
				ci.draw_arc(m + Vector2(0.8, -0.5), r + 1.0, 0.9, TAU + 0.2, 30, Color(txt, 0.6), 1.0, true)
			checked = true
		"drop":
			var p := PackedVector2Array([m + Vector2(0, -r + 1)])
			for i in 17:
				var t := -0.55 + (PI + 1.1) * i / 16.0
				p.append(m + Vector2(cos(t), sin(t)) * r * 0.62 + Vector2(0, r * 0.28))
			_poly(ci, p, c)
			ci.draw_arc(m + Vector2(0, r * 0.28), r * 0.40, 2.0, 3.2, 8, Color(1, 1, 1, 0.75), 1.6, true)
			if on:
				ci.draw_rect(Rect2(2, s.y - 1.5, s.x - 4, 2), acc)
			checked = true
		"chip":
			ci.draw_rect(Rect2(2, 2, s.x - 4, s.y - 4), Color(pal["hud_bg"], 1.0))
			ci.draw_rect(Rect2(2, 2, s.x - 4, (s.y - 4) * 0.66), c)
			ci.draw_rect(Rect2(2, 2, s.x - 4, s.y - 4), acc if on else line, false, 2.0 if on else 1.0)
			ci.draw_string(ci.get_theme_font("font", "Label"), Vector2(2, s.y - 3.5), str(no + 1), HORIZONTAL_ALIGNMENT_CENTER, s.x - 4, 8, txt)
		"burst":
			Skins._star(ci, m + Vector2(1.5, 1.5), r, r * 0.70, 10, line, 0.1 * no)
			Skins._star(ci, m, r, r * 0.70, 10, line, 0.1 * no)
			Skins._star(ci, m, r - 2.6, r * 0.70 - 2.0, 10, c, 0.1 * no)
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
		"crayon":
			var up := 0.0 if on else 5.0
			ci.draw_colored_polygon([Vector2(m.x - 2.4, up + 1), Vector2(m.x + 2.4, up + 1), Vector2(m.x + 6, up + 9), Vector2(m.x - 6, up + 9)], c)
			_box(ci, Rect2(m.x - 7.5, up + 8, 15, s.y - up - 8), c, 2)
			ci.draw_rect(Rect2(m.x - 7.5, up + 11, 15, 2), Color(0, 0, 0, 0.28))
			ci.draw_rect(Rect2(m.x - 5, up + 14, 2.4, s.y - up - 17), Color(1, 1, 1, 0.35))
			checked = true
		"sweet":
			for d in [-1, 1]:
				ci.draw_colored_polygon([m + Vector2(d * r * 0.45, 0), m + Vector2(d * (r + 1), -r * 0.55), m + Vector2(d * r * 0.80, 0), m + Vector2(d * (r + 1), r * 0.55)], c.lightened(0.25))
			ci.draw_circle(m, r * 0.66, c, true, -1.0, true)
			for i in 3:
				ci.draw_arc(m, r * (0.50 - i * 0.15), i * 1.2, i * 1.2 + 2.4, 12, Color(1, 1, 1, 0.65), 1.7, true)
			if on:
				ci.draw_arc(m, r * 0.86, 0, TAU, 30, txt, 1.8, true)
			checked = true
		"label":
			_box(ci, Rect2(1, 5, s.x - 2, s.y - 10), c, 3, Color(1, 1, 1, 0.75) if on else c.lightened(0.3), 2 if on else 1)
			for i in 6:
				var a := absf(sin(i * 1.9 + no)) * (s.y - 18)
				ci.draw_rect(Rect2(5 + i * (s.x - 10) / 6.0, m.y - a * 0.5, 1.5, maxf(1.5, a)), Color(ink, 0.6))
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
		"wax":
			Skins._star(ci, m, r - 1, r * 0.82, 9, c.darkened(0.25), 0.2)
			ci.draw_circle(m, r * 0.68, c, true, -1.0, true)
			ci.draw_arc(m, r * 0.52, 0, TAU, 20, Color(1, 1, 1, 0.35), 1.2, true)
		"pearl":
			ci.draw_circle(m, r - 2.5, c, true, -1.0, true)
			ci.draw_circle(m - Vector2(r, r) * 0.28, r * 0.26, Color(1, 1, 1, 0.72), true, -1.0, true)
			ci.draw_arc(m, r - 2.5, 0, TAU, 24, Color("c79a4b") if on else Color(1, 1, 1, 0.4), 2.0 if on else 1.0, true)
		"eq":
			for i in 3:
				var bh := (r * 0.75) * (0.55 + 0.45 * absf(sin(i * 1.8 + no)))
				ci.draw_rect(Rect2(m.x - 8 + i * 6, s.y - 4 - bh, 4, bh), c)
			if on:
				ci.draw_rect(Rect2(2, s.y - 2, s.x - 4, 2), acc)
			checked = true
		"lotus":
			_poly(ci, PackedVector2Array([m + Vector2(0, -r + 2), m + Vector2(r * 0.6, 0), m + Vector2(0, r - 2), m + Vector2(-r * 0.6, 0)]), c, Color("c8a052"), 1.6 if on else 1.0)
		"reticle":
			ci.draw_circle(m, r - 4, c, true, -1.0, true)
			ci.draw_arc(m, r - 1.5, 0, TAU, 20, acc if on else line, 1.5, true)
			ci.draw_line(m + Vector2(-r, 0), m + Vector2(r, 0), Color(acc, 0.6), 1.0)
			ci.draw_line(m + Vector2(0, -r), m + Vector2(0, r), Color(acc, 0.6), 1.0)
		"hanko":
			_box(ci, Rect2(2, 2, s.x - 4, s.y - 4), c, 3, Color("f2e8d4") if on else c.darkened(0.3), 2.0 if on else 1.0)
		"orb":
			ci.draw_circle(m, r - 2, c, true, -1.0, true)
			ci.draw_circle(m + Vector2(0, -r * 0.32), r * 0.46, Color(1, 1, 1, 0.48), true, -1.0, true)
			ci.draw_arc(m, r - 2, 0, TAU, 28, Color(1, 1, 1, 0.78), 1.5, true)
		"dial":
			ci.draw_circle(m, r - 2, Color("c89442"), true, -1.0, true)
			ci.draw_circle(m, r - 4.5, c, true, -1.0, true)
			ci.draw_line(m, m + Vector2.from_angle(no * 0.9) * (r - 5), Color.WHITE, 1.4, true)
		"moon":
			ci.draw_circle(m, r - 2.5, c, true, -1.0, true)
			if not on:
				ci.draw_circle(m + Vector2(r * 0.32, -r * 0.15), r * 0.56, Color(pal["hud_bg"], 0.75), true, -1.0, true)
		"splat":
			Skins._star(ci, m, r, r * 0.62, 7, c, float(no) * 0.5)
			if on:
				ci.draw_arc(m, r - 1, 0, TAU, 16, txt, 1.8, true)
		"klimt_tile":
			ci.draw_rect(Rect2(2, 2, s.x - 4, s.y - 4), Color("f0c44d"))
			ci.draw_rect(Rect2(4.5, 4.5, s.x - 9, s.y - 9), c)
			if on:
				ci.draw_arc(m, 3.5, 0, TAU, 14, Color("fff4c4"), 1.4, true)
		"swirl_dab":
			ci.draw_circle(m, r - 2.5, c, true, -1.0, true)
			ci.draw_arc(m, r - 4.0, 0.2, PI * 1.4, 14, Color("f6d052"), 1.6, true)
		"primary_cell":
			ci.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), c)
			ci.draw_rect(Rect2(1, 1, s.x - 2, s.y - 2), Color("111111"), false, 2.5 if on else 1.5)
		"polka_orb":
			ci.draw_circle(m, r - 1.5, c, true, -1.0, true)
			ci.draw_circle(m + Vector2(-2.5, -2.5), 2.5, Color("141414") if light else Color("fff6d0"), true, -1.0, true)
			ci.draw_circle(m + Vector2(3, 2), 1.8, Color("141414") if light else Color("fff6d0"), true, -1.0, true)
		"vesica":
			ci.draw_circle(m + Vector2(-2.5, 0), r * 0.68, Color(c, 0.85), true, -1.0, true)
			ci.draw_circle(m + Vector2(2.5, 0), r * 0.68, Color(c.lightened(0.25), 0.72), true, -1.0, true)
		"coffee_ring":
			ci.draw_circle(m, r - 3, c, true, -1.0, true)
			ci.draw_arc(m, r - 2, 0, TAU, 24, Color("f0b85c") if on else Color("9c422c"), 2.0, true)
	if on and not checked:
		var t := maxf(2.0, r * 0.17)
		var p := PackedVector2Array([m + Vector2(-0.38, 0.02) * r, m + Vector2(-0.08, 0.32) * r, m + Vector2(0.42, -0.34) * r])
		ci.draw_polyline(p, Color(Color.BLACK if ink == Color.WHITE else Color.WHITE, 0.35), t + 2.0, true)
		ci.draw_polyline(p, ink, t, true)


# The bar on its side: the ship stands on its fins.
static func _rocket(ci: Control, r: Rect2, bg: Color, line: Color, acc: Color, teal: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	var m := w * 0.5
	var burn := 3.0 * sin(float(Stage.live.get("ink", 0.0)) * 0.05)
	_poly(ci, PackedVector2Array([Vector2(m - 13, h - 10), Vector2(m + 13, h - 10), Vector2(m + 7, h + 6), Vector2(m, h + 16 + burn), Vector2(m - 7, h + 6)]), acc, line, 1.4)
	for s: float in [-1.0, 1.0]:
		_poly(ci, PackedVector2Array([Vector2(m + s * (m - 6), h - 54), Vector2(m + s * (m + 7), h - 26), Vector2(m + s * (m + 7), h + 5), Vector2(m + s * (m - 16), h - 14)]), teal, line, 1.6)
	var p := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		p.append(Vector2(m, -14).bezier_interpolate(Vector2(m + 10, -2), Vector2(w, 14), Vector2(w, 50), t))
	for i in 7:
		p.append(Vector2(w, h - 50).bezier_interpolate(Vector2(w, h - 24), Vector2(w - 8, h - 12), Vector2(w - 18, h - 6), i / 6.0))
	for i in range(p.size() - 1, 0, -1):
		p.append(Vector2(w - p[i].x, p[i].y))
	_poly(ci, _moved(p, Vector2(4, 6)), Color(line, 0.14))
	_poly(ci, p, bg, line, 2.0)
	var c := Vector2(m, 26)
	ci.draw_circle(c, 9, teal, true, -1.0, true)
	ci.draw_arc(c, 9, 0, TAU, 28, line, 1.6, true)
	ci.draw_arc(c, 5.6, 3.4, 4.8, 8, Color(1, 1, 1, 0.8), 1.4, true)
	for i in 14:
		var y := 58.0 + i * 5.0
		ci.draw_line(Vector2(w - 3, y), Vector2(w - 8 + i * 0.4, y + 5), Color(line, 0.45), 0.9, true)
	ci.draw_line(Vector2(12, h - 22), Vector2(w - 12, h - 22), Color(line, 0.6), 1.1, true)
