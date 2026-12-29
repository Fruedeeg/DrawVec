extends RefCounted
## How sliders and switches look in each theme. The theme names its kind in "knob" (theme_stage.gd).
## A slider is drawn from its value alone, so all of them work the same way however they look.

const More := preload("res://more_themes.gd")
const Stage := preload("res://theme_stage.gd")

# Width and height of the switch
const SIZES := {"rule": Vector2(40, 18), "crystal": Vector2(42, 20), "bamboo": Vector2(44, 20), "block": Vector2(44, 22), "pencil": Vector2(24, 22), "measure": Vector2(46, 20), "bang": Vector2(46, 24),
	"shapes": Vector2(44, 22), "planet": Vector2(46, 24), "sun": Vector2(48, 25), "candy": Vector2(46, 25), "track": Vector2(18, 18), "fader": Vector2(42, 20), "chevron": Vector2(48, 18), "dots": Vector2(38, 18),
	"laser": Vector2(44, 18), "pixels": Vector2(36, 20), "segments": Vector2(38, 18), "meter": Vector2(30, 26), "xp": Vector2(36, 22), "coffee": Vector2(28, 24), "tape": Vector2(42, 20), "text": Vector2(30, 18),
	"track95": Vector2(18, 18), "vine": Vector2(40, 22), "glow": Vector2(44, 22), "ring": Vector2(40, 22)}


static func mark(kind: String) -> Vector2:
	return SIZES.get(kind, Vector2(40, 22))


static func _box(ci: CanvasItem, r: Rect2, col: Color, rad := 0.0, rim := Color.TRANSPARENT, bw := 0.0) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	sb.corner_detail = 8
	if bw > 0.0:
		sb.border_color = rim
		sb.set_border_width_all(ceili(bw))
	ci.draw_style_box(sb, r)


static func _tri(ci: CanvasItem, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([a, b, c]), col)


static func _star(ci: CanvasItem, c: Vector2, r1: float, r2: float, n: int, col: Color, turn := 0.0) -> void:
	var p := PackedVector2Array()
	for i in n * 2:
		p.append(c + Vector2.from_angle(turn + i * PI / n) * (r1 if i % 2 == 0 else r2))
	ci.draw_colored_polygon(p, col)
	p.append(p[0])
	ci.draw_polyline(p, col, 1.0, true)


static func _cols(pal: Dictionary, a: float) -> Array:
	var light := bool(pal.get("is_light", false))
	var acc := Color(pal["accent"], a)
	var txt := Color(pal["text"], a)
	return [light, acc, txt, Color(Color(pal["border"], 1.0), a), Color(Color(pal["hud_bg"], 1.0), a), Color(Color(pal["btn_bg"], 1.0), a)]


## x0..x0+w: where the middle of the knob can be, cy: the middle line, t: the value, from: where the
## filled part begins (0 to 1).
static func slider(ci: CanvasItem, kind: String, x0: float, w: float, cy: float, t: float, from: float, pal: Dictionary, lit: bool, a := 1.0) -> void:
	var q := _cols(pal, a)
	var light: bool = q[0]
	var acc: Color = q[1]
	var txt: Color = q[2]
	var line: Color = q[3]
	var hud: Color = q[4]
	var btn: Color = q[5]
	var x := x0 + w * t
	var f := x0 + w * from
	var lo := minf(x, f)
	var hi := maxf(x, f)
	var k := 1.12 if lit else 1.0
	var u := More.px()
	match kind:
		"ring":
			_box(ci, Rect2(x0, cy - 2, w, 4), Color(txt, 0.16 * a), 2)
			_box(ci, Rect2(lo, cy - 2, hi - lo, 4), acc, 2)
			ci.draw_circle(Vector2(x, cy + 0.8), 8.5 * k, Color(0, 0, 0, 0.22 * a), true, -1.0, true)
			ci.draw_circle(Vector2(x, cy), 8.0 * k, Color(1, 1, 1, a), true, -1.0, true)
			ci.draw_circle(Vector2(x, cy), 3.6 * k, acc, true, -1.0, true)
		"rule":
			ci.draw_rect(Rect2(x0, cy - 0.5, w, 1), txt)
			ci.draw_rect(Rect2(lo, cy - 1.5, hi - lo, 3), acc)
			for i in 11:
				ci.draw_rect(Rect2(x0 + w * i / 10.0, cy + 3, 1, 4 if i % 5 == 0 else 2), Color(txt, 0.5 * a))
			_box(ci, Rect2(x - 3, cy - 9 * k, 6, 18 * k), hud, 0, txt, 1)
			ci.draw_rect(Rect2(x - 0.5, cy - 6 * k, 1, 12 * k), acc)
		"glow":
			for i in 3:
				_box(ci, Rect2(lo - i * 2.0, cy - 2 - i * 2.5, hi - lo + i * 4.0, 4 + i * 5.0), Color(acc, (0.95 if i == 0 else 0.16) * a), 9)
				if i == 0:
					_box(ci, Rect2(x0, cy - 1, w, 2), Color(txt, 0.28 * a), 1)
			for i in 5:
				ci.draw_circle(Vector2(x, cy), (13.0 - i * 2.0) * k, Color(acc, 0.09 * a), true, -1.0, true)
			ci.draw_circle(Vector2(x, cy), 6.5 * k, Color(1, 1, 1, a), true, -1.0, true)
			ci.draw_circle(Vector2(x, cy + 1.2), 4.2 * k, Color(acc, 0.55 * a), true, -1.0, true)
		"crystal":
			_box(ci, Rect2(x0, cy - 1.5, w, 3), Color(txt, 0.18 * a), 1)
			_box(ci, Rect2(lo, cy - 1.5, hi - lo, 3), acc, 1)
			var r := 9.5 * k
			var c := Vector2(x, cy)
			ci.draw_colored_polygon([c + Vector2(0, -r), c + Vector2(r * 0.72, -r * 0.2), c + Vector2(0, r), c + Vector2(-r * 0.72, -r * 0.2)], acc)
			_tri(ci, c + Vector2(0, -r), c + Vector2(r * 0.72, -r * 0.2), c + Vector2(0, -r * 0.1), Color(1, 1, 1, 0.55 * a))
			_tri(ci, c + Vector2(-r * 0.72, -r * 0.2), c + Vector2(0, -r * 0.1), c + Vector2(0, r), Color(1, 1, 1, 0.28 * a))
			ci.draw_polyline([c + Vector2(0, -r), c + Vector2(r * 0.72, -r * 0.2), c + Vector2(0, r), c + Vector2(-r * 0.72, -r * 0.2), c + Vector2(0, -r)], Color(txt, 0.75 * a), 1.0, true)
		"bamboo":
			var g := Color("7fa05c", a) if light else Color("5f8a52", a)
			_box(ci, Rect2(x0, cy - 3.5, w, 7), Color(txt, 0.14 * a), 3)
			_box(ci, Rect2(lo, cy - 3.5, hi - lo, 7), g, 3)
			ci.draw_rect(Rect2(lo + 2, cy - 2.2, maxf(0, hi - lo - 4), 1.4), Color(1, 1, 1, 0.35 * a))
			for i in ceili(w / 34.0):
				var y := x0 + 17 + i * 34.0
				if y < x0 + w:
					ci.draw_rect(Rect2(y, cy - 4.5, 2, 9), g.darkened(0.35) if y < hi and y > lo else Color(txt, 0.25 * a))
			ci.draw_set_transform(Vector2(x, cy), -0.5)
			_leaf(ci, 12.0 * k, acc)
			ci.draw_set_transform(Vector2.ZERO)
		"block":
			_box(ci, Rect2(x0 - 4, cy - 7, w + 8, 14), hud, 0, line, 2)
			ci.draw_rect(Rect2(lo - (4.0 if from <= 0.0 else 0.0) + 2, cy - 5, hi - lo + 2, 10), line)
			_box(ci, Rect2(x - 5, cy - 11, 10, 22), acc, 0, line, 2)
		"pencil":
			var pts := PackedVector2Array()
			for i in 25:
				pts.append(Vector2(x0 + w * i / 24.0, cy + 1.2 * sin(i * 1.9) + 0.7 * sin(i * 4.1)))
			ci.draw_polyline(pts, Color(txt, 0.4 * a), 1.4, true)
			if hi - lo > 2:
				for r in 3:
					var pt := PackedVector2Array()
					var n := maxi(2, int((hi - lo) / 7.0))
					for i in n + 1:
						pt.append(Vector2(lerpf(lo, hi, i / float(n)), cy + (r - 1) * 1.7 + 1.3 * sin(i * 2.3 + r * 2.0)))
					ci.draw_polyline(pt, Color(acc, (0.95 if r == 1 else 0.6) * a), 2.0, true)
			ci.draw_set_transform(Vector2(x, cy + 2), 0.55)
			_tri(ci, Vector2(0, 0), Vector2(-4, -8), Vector2(4, -8), Color("f2d3a4", a))
			_tri(ci, Vector2(0, 0), Vector2(-1.5, -3), Vector2(1.5, -3), txt)
			_box(ci, Rect2(-4, -15 * k, 8, 15 * k - 8), Color("f0b429", a), 0, Color(txt, 0.75 * a), 1)
			_box(ci, Rect2(-4, -18 * k, 8, 4), Color("e8848c", a), 2, Color(txt, 0.75 * a), 1)
			ci.draw_set_transform(Vector2.ZERO)
		"measure":
			for e: float in [x0, x0 + w]:
				ci.draw_rect(Rect2(e - 0.5, cy - 7, 1, 14), Color(txt, 0.7 * a))
			ci.draw_rect(Rect2(x0, cy - 0.5, w, 1), Color(txt, 0.55 * a))
			for i in 21:
				ci.draw_rect(Rect2(x0 + w * i / 20.0, cy, 1, 5 if i % 5 == 0 else 3), Color(txt, 0.4 * a))
			ci.draw_rect(Rect2(lo, cy - 1, hi - lo, 2), acc)
			if hi - lo > 14:
				_tri(ci, Vector2(lo, cy), Vector2(lo + 7, cy - 3), Vector2(lo + 7, cy + 3), acc)
				_tri(ci, Vector2(hi, cy), Vector2(hi - 7, cy - 3), Vector2(hi - 7, cy + 3), acc)
			ci.draw_arc(Vector2(x, cy), 7.5 * k, 0, TAU, 28, acc, 1.5, true)
			ci.draw_line(Vector2(x, cy - 11), Vector2(x, cy + 11), acc, 1.0)
		"bang":
			_box(ci, Rect2(x0 - 3, cy - 5, w + 6, 10), Color.WHITE if light else hud, 5, line, 2)
			_box(ci, Rect2(lo - 3, cy - 5, hi - lo + 3, 10), Color("ffd83d", a), 5, line, 2)
			for i in floori((hi - lo) / 6.0):
				ci.draw_circle(Vector2(lo + 3 + i * 6.0, cy + (1.5 if i % 2 == 0 else -1.5)), 1.2, Color("ff7a2f", a))
			_star(ci, Vector2(x, cy), 14.5 * k, 8.5 * k, 9, line, 0.2)
			_star(ci, Vector2(x, cy), 11.5 * k, 6.8 * k, 9, acc, 0.2)
			ci.draw_circle(Vector2(x, cy), 3, Color(1, 1, 1, a), true, -1.0, true)
		"shapes":
			_box(ci, Rect2(x0 - 7, cy - 6, w + 14, 12), Color(txt, 0.16 * a), 6)
			_box(ci, Rect2(lo - 7, cy - 6, hi - lo + 7, 12), Color("2b55d4", a) if light else Color("4f7bff", a), 6)
			_box(ci, Rect2(x0 - 7, cy - 6, 12, 12), Color("f2c230", a), 0)
			ci.draw_circle(Vector2(x, cy), 10.0 * k, Color("e2432a", a) if light else Color("ff6a4d", a), true, -1.0, true)
			ci.draw_arc(Vector2(x, cy), 10.0 * k, 0, TAU, 32, line, 2.0, true)
		"planet":
			ci.draw_line(Vector2(x0, cy + 3), Vector2(x0 + w, cy + 3), Color(txt, 0.6 * a), 1.0)
			for i in ceili(w / 11.0):
				ci.draw_line(Vector2(x0 + i * 11.0, cy + 6 + 1.2 * sin(i * 2.2)), Vector2(x0 + i * 11.0 + 6, cy + 6.5 + 1.2 * sin(i * 2.2)), Color(txt, 0.35 * a), 0.8, true)
			_box(ci, Rect2(lo, cy + 1.5, hi - lo, 3), acc, 1)
			var c := Vector2(x, cy - 1)
			ci.draw_set_transform(c, -0.35, Vector2(1, 0.32))
			ci.draw_arc(Vector2.ZERO, 14.0 * k, 0, TAU, 32, txt, 1.6, true)
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_circle(c, 8.0 * k, Color("e8a06a", a) if light else Color("f0b48a", a), true, -1.0, true)
			ci.draw_arc(c, 8.0 * k, 0, TAU, 28, txt, 1.4, true)
			for i in 4:
				ci.draw_line(c + Vector2(1.5 + i * 1.6, 2.5 - i * 0.6), c + Vector2(4.8 - i * 0.1, -2.0 + i * 1.9), Color(txt, 0.6 * a), 0.8, true)
			ci.draw_set_transform(c, -0.35, Vector2(1, 0.32))
			ci.draw_arc(Vector2.ZERO, 14.0 * k, 0.15, PI - 0.15, 24, txt, 1.8, true)
			ci.draw_set_transform(Vector2.ZERO)
		"sun":
			for i in ceili(w / 10.0):
				var px := x0 + i * 10.0
				ci.draw_circle(Vector2(px, cy + 1.5 * sin(i * 0.9)), 2.6, acc if px <= hi and px >= lo else Color(txt, 0.20 * a), true, -1.0, true)
			var c := Vector2(x, cy)
			for i in 8:
				ci.draw_line(c + Vector2.from_angle(i * TAU / 8.0) * 9.5 * k, c + Vector2.from_angle(i * TAU / 8.0) * 12.5 * k, Color("ffb84a", a), 2.6, true)
			ci.draw_circle(c, 8.2 * k, Color("ffd56b", a), true, -1.0, true)
			for d in [-1, 1]:
				ci.draw_circle(c + Vector2(d * 2.8, -1.2), 1.1, Color("5a3a2a", a), true, -1.0, true)
			ci.draw_arc(c + Vector2(0, 0.6), 3.2, 0.4, PI - 0.4, 10, Color("5a3a2a", a), 1.3, true)
		"candy":
			_box(ci, Rect2(x0 - 6, cy - 5, w + 12, 10), Color(1, 1, 1, 0.9 * a) if light else Color(1, 1, 1, 0.22 * a), 5)
			_box(ci, Rect2(lo - 6, cy - 5, hi - lo + 6, 10), acc, 5)
			var i := 0
			while lo + i * 14.0 + 10.0 < hi:
				var px := lo + i * 14.0
				ci.draw_colored_polygon([Vector2(px, cy + 5), Vector2(px + 5, cy + 5), Vector2(px + 10, cy - 5), Vector2(px + 5, cy - 5)], Color(1, 1, 1, 0.75 * a))
				i += 1
			_sweet(ci, Vector2(x, cy), 10.5 * k, acc, a)
		"track", "track95":
			var old := kind == "track95"
			_box(ci, Rect2(x0, cy - 3, w, 4), hud.darkened(0.12), 0 if old else 2, hud.darkened(0.45), 1)
			if not old:
				_box(ci, Rect2(lo, cy - 2, hi - lo, 2), acc, 1)
			for i in 11:
				ci.draw_rect(Rect2(x0 + w * i / 10.0, cy + 9, 1, 3), Color(txt, 0.45 * a))
			var h := 9.0 * k
			var body := PackedVector2Array([Vector2(x - 5.5, cy - h), Vector2(x + 5.5, cy - h), Vector2(x + 5.5, cy + 3), Vector2(x, cy + 8), Vector2(x - 5.5, cy + 3)])
			ci.draw_colored_polygon(body, btn if old else btn.lerp(acc, 0.25 if lit else 0.0))
			if old:
				ci.draw_polyline([body[4], body[0], body[1]], Color(1, 1, 1, (0.95 if light else 0.4) * a), 1.0)
				ci.draw_polyline([body[1], body[2], body[3], body[4]], Color(0, 0, 0, 0.85 * a), 1.0)
			else:
				ci.draw_rect(Rect2(x - 4.5, cy - h + 1, 9, h * 0.8), Color(1, 1, 1, (0.65 if light else 0.18) * a))
				body.append(body[0])
				ci.draw_polyline(body, hud.darkened(0.55), 1.0, true)
				ci.draw_rect(Rect2(x - 3.5, cy - h + 2, 7, 2), acc)
		"fader":
			_box(ci, Rect2(x0 - 4, cy - 3, w + 8, 6), Color(0, 0, 0, (0.55 if light else 0.75) * a), 3, Color(1, 1, 1, 0.12 * a), 1)
			ci.draw_rect(Rect2(lo, cy - 1, hi - lo, 2), acc)
			for i in 11:
				var h := 4 if i % 5 == 0 else 2
				ci.draw_rect(Rect2(x0 + w * i / 10.0, cy - 6 - h, 1, h), Color(txt, 0.45 * a))
			var r := Rect2(x - 9, cy - 9, 18, 18)
			_box(ci, Rect2(r.position + Vector2(0, 2), r.size), Color(0, 0, 0, 0.4 * a), 3)
			_box(ci, r, btn.lightened(0.10), 3, btn.darkened(0.5), 1)
			for i in 5:
				ci.draw_rect(Rect2(r.position.x + 2 + i * 3.0, r.position.y + 2, 1.5, 14), Color(0, 0, 0, 0.16 * a))
			ci.draw_rect(Rect2(x - 1, cy - 9, 2, 18), acc if lit else Color(1, 1, 1, 0.92 * a))
		"chevron":
			var n := maxi(6, int(w / 11.0))
			for i in n:
				var px := x0 + w * i / n
				var on := px >= lo - 2 and px < hi
				var c := acc.lerp(Color("ffe1a8", a), i / float(n)) if on else Color(txt, 0.17 * a)
				ci.draw_colored_polygon([Vector2(px, cy - 5), Vector2(px + 4, cy - 5), Vector2(px + 8, cy), Vector2(px + 4, cy + 5), Vector2(px, cy + 5), Vector2(px + 4, cy)], c)
			var tip := txt if light else Color(1, 1, 1, a)
			ci.draw_line(Vector2(x, cy - 10 * k), Vector2(x, cy + 10 * k), tip, 2.0)
			_tri(ci, Vector2(x, cy - 5), Vector2(x - 6, cy - 12), Vector2(x + 6, cy - 12), tip)
			ci.draw_circle(Vector2(x, cy), 9, Color(acc, 0.20 * a), true, -1.0, true)
		"dots":
			var n := maxi(8, int(w / 9.0))
			for i in n + 1:
				var px := x0 + w * i / n
				var on := px >= lo - 3 and px <= hi + 1
				ci.draw_circle(Vector2(px, cy), 2.9 if on else 1.7, txt if on else Color(txt, 0.28 * a), true, -1.0, true)
			ci.draw_circle(Vector2(x, cy), 7.5 * k, hud, true, -1.0, true)
			ci.draw_circle(Vector2(x, cy), 6.0 * k, acc, true, -1.0, true)
		"laser":
			ci.draw_rect(Rect2(x0, cy - 0.5, w, 1), Color(txt, 0.35 * a))
			for i in 3:
				ci.draw_rect(Rect2(lo, cy - 1 - i * 2, hi - lo, 2 + i * 4), Color(acc, (1.0 if i == 0 else 0.20) * a))
			var c2 := Color("21d4f5", a) if not light else Color("0a9ec0", a)
			ci.draw_colored_polygon([Vector2(x - 4, cy - 10 * k), Vector2(x + 7, cy - 10 * k), Vector2(x + 4, cy + 10 * k), Vector2(x - 7, cy + 10 * k)], hud)
			ci.draw_polyline([Vector2(x - 4, cy - 10 * k), Vector2(x + 7, cy - 10 * k), Vector2(x + 4, cy + 10 * k), Vector2(x - 7, cy + 10 * k), Vector2(x - 4, cy - 10 * k)], c2, 1.6, true)
			ci.draw_line(Vector2(x + 1.5, cy - 5), Vector2(x - 1.5, cy + 5), c2, 2.0, true)
		"pixels":
			_box(ci, Rect2(x0 - u * 2, cy - u * 3, w + u * 4, u * 6), line)
			ci.draw_rect(Rect2(x0 - u, cy - u * 2, w + u * 2, u * 4), hud.darkened(0.18))
			ci.draw_rect(Rect2(lo - u, cy - u * 2, hi - lo + u, u * 4), acc)
			ci.draw_rect(Rect2(lo - u, cy - u * 2, hi - lo + u, u), Color(1, 1, 1, 0.4 * a))
			ci.draw_rect(Rect2(x - u * 3, cy - u * 5, u * 6, u * 10), line)
			ci.draw_rect(Rect2(x - u * 2, cy - u * 4, u * 4, u * 8), btn)
			ci.draw_rect(Rect2(x - u * 2, cy - u * 4, u * 4, u), Color(1, 1, 1, 0.6 * a))
		"segments":
			var n := maxi(8, int(w / (u * 5.0)))
			var sw := (w + 8.0) / n
			ci.draw_rect(Rect2(x0 - 4 - u, cy - u * 5, w + 8 + u, u * 10), line)
			ci.draw_rect(Rect2(x0 - 4, cy - u * 4, w + 8 - u, u * 8), hud)
			for i in n:
				var on := (i + 0.5) / n < t and (i + 0.5) / n >= from or (i + 0.5) / n > t and (i + 0.5) / n <= from
				ci.draw_rect(Rect2(x0 - 4 + i * sw + u * 0.5, cy - u * 3, sw - u, u * 6), txt if on else Color(txt, 0.09 * a))
			_tri(ci, Vector2(x, cy + u * 5), Vector2(x - 6, cy + u * 9), Vector2(x + 6, cy + u * 9), txt)
		"meter":
			var n := maxi(8, int(w / (u * 4.0)))
			var sw := (w + 8.0) / n
			ci.draw_rect(Rect2(x0 - 4 - u * 2, cy - u * 5, w + 8 + u * 3, u * 10), line)
			ci.draw_rect(Rect2(x0 - 4 - u, cy - u * 4, w + 8 + u, u * 8), Color("0a0618", a))
			for i in n:
				var m := (i + 0.5) / n
				var on := m < maxf(t, from) and m >= minf(t, from)
				var c := Color("38d66b", a) if m < 0.55 else (Color("ffd23f", a) if m < 0.8 else Color("ff3b4e", a))
				var r := Rect2(x0 - 4 + i * sw, cy - u * 3, sw - u, u * 6)
				ci.draw_rect(r, c if on else Color(c, 0.17 * a))
				if on:
					ci.draw_rect(Rect2(r.position, Vector2(r.size.x, u)), Color(1, 1, 1, 0.5 * a))
			ci.draw_rect(Rect2(x - u, cy - u * 6, u * 2, u * 12), Color(1, 1, 1, a))
		"xp":
			ci.draw_rect(Rect2(x0 - 4, cy - u * 3, w + 8, u * 6), Color("101010", a))
			ci.draw_rect(Rect2(x0 - 4 + u, cy - u * 2, w + 8 - u * 2, u * 4), Color("3a3a3a", a))
			ci.draw_rect(Rect2(lo - 4 + u, cy - u * 2, hi - lo + 3, u * 4), Color("5cbf3a", a) if light else acc)
			ci.draw_rect(Rect2(lo - 4 + u, cy - u * 2, hi - lo + 3, u), Color(1, 1, 1, 0.45 * a))
			for i in range(1, 10):
				ci.draw_rect(Rect2(x0 + w * i / 10.0, cy - u * 2, u, u * 4), Color("101010", 0.75 * a))
			var c := Rect2(roundf(x - u * 4), roundf(cy - u * 6), u * 8, u * 12)
			ci.draw_rect(c, Color("101010", a))
			ci.draw_rect(c.grow(-u), Color("8f8f8f", a) if not lit else Color("a9c9f0", a))
			ci.draw_rect(Rect2(c.position + Vector2(u, u), Vector2(u * 6, u)), Color("e6e6e6", a))
			ci.draw_rect(Rect2(c.position + Vector2(u, u), Vector2(u, u * 10)), Color("d0d0d0", a))
			ci.draw_rect(Rect2(c.position + Vector2(u, u * 10), Vector2(u * 6, u)), Color("4a4a4a", a))
		"coffee":
			ci.draw_rect(Rect2(x0 - 4 - u, cy - u * 4, w + 8 + u * 2, u * 8), line)
			ci.draw_rect(Rect2(x0 - 4, cy - u * 3, w + 8, u * 6), Color("fffaf2", a) if light else Color("6a4838", a))
			ci.draw_rect(Rect2(lo - 4, cy - u * 2, hi - lo + 4, u * 5), Color("7a4526", a) if light else Color("c98a4a", a))
			ci.draw_rect(Rect2(lo - 4, cy - u * 2, hi - lo + 4, u), Color("d9a066", a) if light else Color("ffe0b0", a))
			ci.draw_rect(Rect2(x - u * 3, cy - u * 6, u * 6, u * 12), line)
			ci.draw_rect(Rect2(x - u * 2, cy - u * 5, u * 4, u * 10), acc)
			ci.draw_rect(Rect2(x - u * 2, cy - u * 5, u, u * 10), Color(1, 1, 1, 0.45 * a))
		"tape":
			_box(ci, Rect2(x0 - 5, cy - 9, w + 10, 18), Color(0, 0, 0, (0.06 if light else 0.6) * a), 0, Color(line, 0.8 * a), 1)
			var n := int(w / 6.0)
			for i in n + 1:
				var px := x0 + w * i / n
				var h := 9 if i % 5 == 0 else 5
				ci.draw_rect(Rect2(px, cy + 8 - h, 1, h), acc if px <= hi and px >= lo else Color(txt, 0.4 * a))
			ci.draw_rect(Rect2(lo, cy - 8, hi - lo, 3), acc)
			_tri(ci, Vector2(x, cy + 3), Vector2(x - 6 * k, cy - 9), Vector2(x + 6 * k, cy - 9), acc)
			ci.draw_rect(Rect2(x - 0.5, cy - 9, 1, 18), txt)
		"text":
			var ft := Stage.font("DepartureMono.otf")
			var cw := 7.0
			var n := maxi(6, int((w + 8.0) / cw) - 2)
			var at := roundi(t * n)
			var fr := roundi(from * n)
			var s := ""
			for i in n:
				s += "#" if i >= mini(at, fr) and i < maxi(at, fr) else "-"
			var y := cy + 4
			var step := (w + 8.0) / (n + 2)
			ci.draw_char(ft, Vector2(x0 - 4, y), "[", 11, txt)
			for i in n:
				ci.draw_char(ft, Vector2(x0 - 4 + (i + 1) * step, y), s[i], 11, acc if s[i] == "#" else Color(txt, 0.45 * a))
			ci.draw_char(ft, Vector2(x0 - 4 + (n + 1) * step, y), "]", 11, txt)
			ci.draw_rect(Rect2(x - 3, cy - 8, 6, 16), Color(acc, (0.95 if lit else 0.75) * a))
		"vine":
			var g := Color("5f9a4a", a) if light else Color("4f8a52", a)
			ci.draw_rect(Rect2(x0 - 3, cy - u, w + 6, u * 2), Color(txt, 0.2 * a))
			ci.draw_rect(Rect2(lo - 3, cy - u, hi - lo + 3, u * 2), g)
			for i in floori((hi - lo) / 13.0):
				var d := 1.0 if i % 2 == 0 else -1.0
				var px := roundf(lo + 5 + i * 13.0)
				ci.draw_rect(Rect2(px, cy + (u if d > 0 else -u * 3), u * 3, u * 2), g.lightened(0.18))
				ci.draw_rect(Rect2(px + u, cy + (u * 3 if d > 0 else -u * 4), u * 2, u), g)
			var tex := UiIcons.make_pixel_charm_icon("acorn", 22.0)
			if tex != null:
				ci.draw_texture_rect(tex, Rect2(roundf(x - 11), roundf(cy - 12), 22, 22), false, Color(1, 1, 1, a))


static func _leaf(ci: CanvasItem, r: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		p.append(Vector2(lerpf(-r, r, t), -sin(t * PI) * r * 0.55))
	for i in range(1, 12):
		var t := 1.0 - i / 12.0
		p.append(Vector2(lerpf(-r, r, t), sin(t * PI) * r * 0.55))
	ci.draw_colored_polygon(p, col)
	ci.draw_line(Vector2(-r * 1.25, 0), Vector2(r * 0.8, 0), col.darkened(0.3), 1.2, true)


static func _sweet(ci: CanvasItem, c: Vector2, r: float, col: Color, a: float) -> void:
	ci.draw_circle(c + Vector2(0, 1.5), r, Color(0, 0, 0, 0.18 * a), true, -1.0, true)
	ci.draw_circle(c, r, Color(1, 1, 1, a), true, -1.0, true)
	for i in 6:
		var p := PackedVector2Array([c])
		for k in 5:
			p.append(c + Vector2.from_angle(i * TAU / 6.0 + k * TAU / 48.0 + k * 0.05) * r)
		if i % 1 == 0:
			ci.draw_colored_polygon(p, col)
	ci.draw_circle(c, r * 0.28, Color(1, 1, 1, a), true, -1.0, true)
	ci.draw_arc(c, r * 0.72, -2.6, -1.4, 8, Color(1, 1, 1, 0.8 * a), 1.6, true)


## Fields in the style of Blender: the filled part of one.
static func field(ci: CanvasItem, kind: String, r: Rect2, pal: Dictionary, lit: bool, all: Rect2) -> bool:
	var acc := Color(pal["accent"], 1.0)
	var u := More.px()
	var c := Color(acc, 0.66 if lit else 0.54)
	match kind:
		"segments", "meter", "pixels", "xp":
			var sw := u * 5.0
			var i := 0
			while all.position.x + i * sw < r.end.x:
				var x := all.position.x + i * sw
				if x + sw > r.position.x + 1:
					var a := maxf(x, r.position.x)
					ci.draw_rect(Rect2(a, r.position.y, minf(x + sw - u, r.end.x) - a, r.size.y), c)
				i += 1
		"dots", "matrix":
			var i := 0
			while all.position.x + i * 6.0 < r.end.x:
				for k in floori(r.size.y / 6.0) + 1:
					var p := Vector2(all.position.x + i * 6.0 + 3.0, r.position.y + k * 6.0 + 2.0)
					if p.x > r.position.x and p.y < r.end.y - 1:
						ci.draw_circle(p, 2.0, Color(acc, 0.75), true, -1.0, true)
				i += 1
		"candy", "chevron", "bang":
			ci.draw_rect(r, Color(acc, 0.40))
			var h := r.size.y
			var i := 0
			while r.position.x + i * 14.0 + 7.0 + h * 0.5 < r.end.x:
				var x := r.position.x + i * 14.0
				ci.draw_colored_polygon([Vector2(x, r.end.y), Vector2(x + 7, r.end.y), Vector2(x + 7 + h * 0.5, r.position.y), Vector2(x + h * 0.5, r.position.y)], Color(acc, 0.38))
				i += 1
		"pencil", "planet":
			var i := 0
			while r.position.x + i * 5.0 < r.end.x:
				var x := r.position.x + i * 5.0
				ci.draw_line(Vector2(x, r.end.y - 1), Vector2(minf(x + 7.0, r.end.x), r.position.y + 1), Color(acc, 0.75), 2.0, true)
				i += 1
		"rule", "measure", "tape":
			ci.draw_rect(r, Color(acc, 0.20))
			ci.draw_rect(Rect2(r.position.x, r.end.y - 3, r.size.x, 3), acc)
		"laser", "glow":
			ci.draw_rect(r, Color(acc, 0.26))
			ci.draw_rect(Rect2(r.end.x - 2, r.position.y, 2, r.size.y), acc)
			ci.draw_rect(Rect2(r.position.x, r.end.y - 2, r.size.x, 2), acc)
		_:
			return false
	return true


## r: the place for the switch, t: 0 off, 1 on.
static func toggle(ci: CanvasItem, kind: String, r: Rect2, t: float, pal: Dictionary, lit: bool, a := 1.0) -> bool:
	var q := _cols(pal, a)
	var light: bool = q[0]
	var acc: Color = q[1]
	var txt: Color = q[2]
	var line: Color = q[3]
	var hud: Color = q[4]
	var btn: Color = q[5]
	var c := r.get_center()
	var h := r.size.y
	var u := More.px()
	var on := t > 0.5
	var x := lerpf(r.position.x + h * 0.5, r.end.x - h * 0.5, t)
	match kind:
		"rule":
			ci.draw_line(Vector2(r.position.x + 5, c.y), Vector2(r.end.x - 5, c.y), txt, 1.0)
			for i in 2:
				ci.draw_arc(Vector2(r.position.x + 5 + i * (r.size.x - 10), c.y), 3.5, 0, TAU, 18, txt, 1.0, true)
			ci.draw_line(Vector2(r.position.x + 5, c.y), Vector2(lerpf(r.position.x + 5, r.end.x - 5, t), c.y), acc, 3.0)
			var m := Vector2(lerpf(r.position.x + 5, r.end.x - 5, t), c.y)
			ci.draw_circle(m, 6.5, hud.lerp(acc, t), true, -1.0, true)
			ci.draw_arc(m, 6.5, 0, TAU, 24, txt.lerp(acc, t), 1.6, true)
		"glow":
			for i in 3:
				_box(ci, r.grow(1.0 + i * 2.0), Color(acc, 0.13 * t * a), h)
			_box(ci, r, Color(txt, 0.14 * a).lerp(Color(acc, 0.55 * a), t), h, Color(1, 1, 1, 0.45 * a), 1)
			ci.draw_circle(Vector2(x, c.y), h * 0.36, Color(1, 1, 1, a), true, -1.0, true)
		"crystal":
			_box(ci, r.grow_individual(0, -5, 0, -5), Color(txt, 0.18 * a).lerp(acc, t), 3)
			var m := Vector2(x, c.y)
			var d := h * 0.62
			ci.draw_colored_polygon([m + Vector2(0, -d), m + Vector2(d * 0.8, 0), m + Vector2(0, d), m + Vector2(-d * 0.8, 0)], Color.WHITE if t > 0.5 else Color(txt, a).lerp(hud, 0.35))
			_tri(ci, m + Vector2(0, -d), m + Vector2(d * 0.8, 0), m, Color(acc, 0.35 * a))
			ci.draw_polyline([m + Vector2(0, -d), m + Vector2(d * 0.8, 0), m + Vector2(0, d), m + Vector2(-d * 0.8, 0), m + Vector2(0, -d)], Color(txt, 0.8 * a), 1.0, true)
		"bamboo":
			_box(ci, r.grow_individual(0, -4, 0, -4), Color(txt, 0.18 * a).lerp(Color("7fa05c", a), t), 6)
			for i in 2:
				ci.draw_rect(Rect2(r.position.x + r.size.x * (0.36 + i * 0.28), r.position.y + 3, 2, h - 6), Color(txt, 0.25 * a))
			ci.draw_set_transform(Vector2(x, c.y), lerpf(-1.2, -0.5, t))
			_leaf(ci, h * 0.58, Color(txt, 0.55 * a).lerp(acc, t))
			ci.draw_set_transform(Vector2.ZERO)
		"block":
			_box(ci, r, hud.lerp(acc, t), 0, line, 2)
			_box(ci, Rect2(lerpf(r.position.x, r.get_center().x, t), r.position.y, r.size.x * 0.5, h), line, 0)
			ci.draw_rect(Rect2(lerpf(r.position.x, r.get_center().x, t) + r.size.x * 0.25 - 1, c.y - 4, 2, 8), hud)
		"pencil":
			var p := PackedVector2Array()
			for i in 6:
				p.append([Vector2(1, 2), Vector2(h - 2, 0), Vector2(h - 1, h - 2), Vector2(2, h - 1), Vector2(0, 1), Vector2(h * 0.4, 1.5)][i] + r.position)
			ci.draw_polyline(p, txt, 1.8, true)
			if t > 0.05:
				var s := r.position
				ci.draw_polyline([s + Vector2(3, h * 0.5), s + Vector2(h * 0.42, h * 0.86), s + Vector2(h * 0.42, h * 0.86).lerp(Vector2(h * 1.15, -2), t)], acc, 3.4, true)
		"measure":
			# A switch as it is drawn in a circuit
			var y := c.y + 3
			for i in 2:
				ci.draw_line(Vector2(r.position.x + i * (r.size.x - 9), y), Vector2(r.position.x + 9 + i * (r.size.x - 9), y), txt, 1.6)
				ci.draw_arc(Vector2(r.position.x + 11 + i * (r.size.x - 22), y), 2.4, 0, TAU, 14, txt, 1.4, true)
			var from := Vector2(r.position.x + 13, y)
			ci.draw_line(from, from + Vector2.from_angle(lerpf(-0.75, 0.0, t)) * (r.size.x - 26), acc if on else txt, 2.4, true)
		"bang":
			_box(ci, Rect2(r.position + Vector2(2, 2), r.size), line, 6)
			_box(ci, r, (Color.WHITE if light else hud).lerp(Color("ffd83d", a), t), 6, line, 2)
			_star(ci, Vector2(x, c.y), h * 0.62, h * 0.36, 8, line)
			_star(ci, Vector2(x, c.y), h * 0.48, h * 0.28, 8, Color("c9c9c9", a).lerp(acc, t))
		"shapes":
			_box(ci, r, Color("f2c230", a).lerp(Color("2b55d4", a) if light else Color("4f7bff", a), t), 0, line, 2)
			_box(ci, Rect2(Vector2(x, c.y) - Vector2(h, h) * 0.34, Vector2(h, h) * 0.68), Color("15161a", a).lerp(Color("e2432a", a) if light else Color("ff6a4d", a), t), h * 0.34 * t)
		"planet":
			_box(ci, r, (Color("fbe3c0", a) if light else Color("3b3168", a)).lerp(Color("6fc0b4", a), t), h, txt, 1.5)
			var m := Vector2(x, c.y)
			ci.draw_circle(m, h * 0.30, Color("fff2cf", a).lerp(Color("e8835f", a), t), true, -1.0, true)
			ci.draw_arc(m, h * 0.30, 0, TAU, 24, txt, 1.3, true)
			ci.draw_set_transform(m, -0.4, Vector2(1, 0.30))
			ci.draw_arc(Vector2.ZERO, h * 0.48 * t + 0.01, 0.0, PI, 18, txt, 1.6, true)
			ci.draw_set_transform(Vector2.ZERO)
			for i in 3:
				ci.draw_circle(Vector2(lerpf(r.end.x - 8 - i * 6.0, r.position.x + 8 + i * 6.0, t), c.y + [-4, 3, -1][i]), 0.9, Color(txt, 0.8 * a), true, -1.0, true)
		"sun":
			# Night when off, day when on
			_box(ci, r, Color("3a3f7a", a).lerp(Color("8fd3f4", a), t), h, Color(1, 1, 1, 0.7 * a), 2)
			var m := Vector2(x, c.y)
			for i in 3:
				ci.draw_circle(Vector2(r.end.x - 9 - i * 7.0, c.y + [-4, 4, -2][i]), 1.2, Color(1, 1, 1, (1.0 - t) * a), true, -1.0, true)
			for i in 3:
				ci.draw_circle(Vector2(r.position.x + 10 + i * 6.0, c.y + [3, 1, 4][i]), [3.6, 4.6, 3.2][i], Color(1, 1, 1, t * a), true, -1.0, true)
			ci.draw_circle(m, h * 0.34, Color("f3efe0", a).lerp(Color("ffd23f", a), t), true, -1.0, true)
			ci.draw_circle(m + Vector2(4, -2), h * 0.28 * (1.0 - t), Color("3a3f7a", a), true, -1.0, true)
		"candy":
			_box(ci, r, (Color(1, 1, 1, 0.85 * a) if light else Color(1, 1, 1, 0.22 * a)).lerp(acc, t), h)
			ci.draw_rect(Rect2(r.position.x + h * 0.4, r.position.y + 3, r.size.x - h * 0.8, 3), Color(1, 1, 1, 0.45 * a))
			_sweet(ci, Vector2(x, c.y), h * 0.42, (Color("b9a0b0", a)).lerp(Color("35c9b0", a), t), a)
		"track", "track95":
			var old := kind == "track95"
			var b := Rect2(r.position + Vector2(1, 1), Vector2(h - 2, h - 2))
			_box(ci, b, Color.WHITE if light else Color("111214", a), 0 if old else 2, hud.darkened(0.6) if not old else hud.darkened(0.5), 1)
			if old:
				ci.draw_rect(Rect2(b.position, Vector2(b.size.x, 2)), hud.darkened(0.55))
				ci.draw_rect(Rect2(b.position, Vector2(2, b.size.y)), hud.darkened(0.55))
			if t > 0.05:
				ci.draw_polyline([b.position + b.size * Vector2(0.20, 0.50), b.position + b.size * Vector2(0.42, 0.74), b.position + b.size * Vector2(0.42, 0.74).lerp(Vector2(0.84, 0.22), t)], (Color.BLACK if light else Color.WHITE) if old else Color("2e9e2e", a), 2.6, not old)
		"fader":
			# A rocker switch that lights up
			_box(ci, r, Color("0d0d0d", a), 4, Color(1, 1, 1, 0.14 * a), 1)
			var i := r.grow(-2)
			var half := Vector2(i.size.x * 0.5, i.size.y)
			_box(ci, Rect2(i.position, half), btn.lightened(0.18).lerp(btn.darkened(0.30), t), 2)
			_box(ci, Rect2(i.position + Vector2(half.x, 0), half), btn.darkened(0.30).lerp(acc, t), 2)
			ci.draw_arc(i.position + half * 0.5, 3.2, 0, TAU, 14, Color(txt, 0.8 * a), 1.3, true)
			ci.draw_rect(Rect2(i.position.x + half.x * 1.5 - 1, c.y - 3.5, 2, 7), Color(1, 1, 1, (0.45 + 0.5 * t) * a))
			if on:
				_box(ci, Rect2(i.position + Vector2(half.x, 0), half).grow(3), Color(acc, 0.16 * a), 4)
		"chevron":
			var n := 4
			for i in n:
				var px := r.position.x + i * (r.size.x - 10) / (n - 1)
				var k := clampf(t * n - i, 0.0, 1.0)
				ci.draw_colored_polygon([Vector2(px, r.position.y), Vector2(px + 5, r.position.y), Vector2(px + 10, c.y), Vector2(px + 5, r.end.y), Vector2(px, r.end.y), Vector2(px + 5, c.y)], Color(txt, 0.20 * a).lerp(acc.lerp(Color("ffe1a8", a), i / 5.0), k))
		"dots":
			for i in 7:
				for k in 3:
					var p := Vector2(r.position.x + 3 + i * (r.size.x - 6) / 6.0, c.y + (k - 1) * 6.0)
					var d := absf(i - lerpf(1.0, 5.0, t))
					ci.draw_circle(p, 2.7 if d < 1.5 else 1.5, (txt if not on else acc) if d < 1.5 else Color(txt, 0.25 * a), true, -1.0, true)
		"laser":
			var c2 := Color("21d4f5", a) if not light else Color("0a9ec0", a)
			var e := Color(txt, 0.5 * a).lerp(c2, t)
			for i in 2:
				var px := r.position.x if i == 0 else r.end.x
				var d := 5.0 if i == 0 else -5.0
				ci.draw_polyline([Vector2(px + d, r.position.y), Vector2(px, r.position.y), Vector2(px, r.end.y), Vector2(px + d, r.end.y)], e, 1.6)
			for i in 2:
				ci.draw_rect(Rect2(lerpf(r.position.x + 4, r.end.x - 20, t), r.position.y + 4 - i * 3, 16, h - 8 + i * 6), Color(Color(txt, a).lerp(acc, t), (0.9 if i == 0 else 0.22 * t) * a))
		"pixels", "vine":
			var b := Rect2((r.position / u).round() * u, (r.size / u).floor() * u)
			ci.draw_rect(b.grow_individual(-u, 0, -u, 0), line)
			ci.draw_rect(b.grow_individual(0, -u, 0, -u), line)
			ci.draw_rect(b.grow(-u), hud.darkened(0.2).lerp(acc, t))
			ci.draw_rect(Rect2(b.position + Vector2(u, u), Vector2(b.size.x - u * 2, u)), Color(0, 0, 0, 0.18 * a))
			if kind == "vine":
				var tex := UiIcons.make_pixel_charm_icon("mushroom" if on else "acorn", h + 2.0)
				if tex != null:
					ci.draw_texture_rect(tex, Rect2(roundf(x - h * 0.5 - 1), b.position.y - 1, h + 2, h + 2), false, Color(1, 1, 1, a))
			else:
				var k := Rect2(lerpf(b.position.x + u * 2, b.end.x - b.size.y + u * 2, t), b.position.y + u * 2, b.size.y - u * 4, b.size.y - u * 4)
				ci.draw_rect(k, Color(1, 1, 1, a))
				ci.draw_rect(Rect2(k.position + Vector2(0, k.size.y - u), Vector2(k.size.x, u)), Color(0, 0, 0, 0.25 * a))
		"segments":
			_box(ci, r, hud, 0, txt, u)
			ci.draw_rect(Rect2(lerpf(r.position.x + u * 2, c.x, t), r.position.y + u * 2, r.size.x * 0.5 - u * 2, h - u * 4), Color(txt, lerpf(0.35, 1.0, t) * a))
		"meter":
			# A button of an arcade machine
			var m := c + Vector2(0, 1)
			for i in 3:
				ci.draw_circle(m, h * 0.62 + i * 2.0, Color(acc, 0.10 * t * a), true, -1.0, true)
			ci.draw_circle(m + Vector2(0, 2), h * 0.52, Color(0, 0, 0, 0.5 * a), true, -1.0, true)
			ci.draw_circle(m, h * 0.50, Color("d8d8de", a) if light else Color("8d8aa0", a), true, -1.0, true)
			ci.draw_circle(m - Vector2(0, 2.4 * (1.0 - t)), h * 0.38, Color("5a566a", a).lerp(acc, t), true, -1.0, true)
			ci.draw_circle(m - Vector2(3, 5.4 - 2.4 * t), h * 0.10, Color(1, 1, 1, (0.3 + 0.55 * t) * a), true, -1.0, true)
		"xp":
			# A lever on a stone
			ci.draw_rect(Rect2(c.x - u * 6, r.end.y - u * 5, u * 12, u * 5), Color("2a2a2a", a))
			ci.draw_rect(Rect2(c.x - u * 5, r.end.y - u * 4, u * 10, u * 3), Color("8c8c8c", a))
			var d := lerpf(-1.0, 1.0, t)
			for i in 7:
				ci.draw_rect(Rect2(roundf(c.x + d * i * u - u), r.end.y - u * 4 - i * u * 1.3, u * 2.4, u * 2.2), Color("7a5230", a))
			ci.draw_rect(Rect2(roundf(c.x + d * 7 * u - u * 1.4), r.end.y - u * 4 - 7 * u * 1.35, u * 3, u * 3), Color("9a9a9a", a).lerp(Color("ff5a3a", a), t))
		"coffee":
			var b := Rect2(roundf(r.position.x + 2), r.position.y + 3, 17, h - 6)
			ci.draw_rect(b.grow(u), line)
			ci.draw_rect(Rect2(b.end.x + u, b.position.y + 3, u * 3, b.size.y - 7), line)
			ci.draw_rect(Rect2(b.end.x + u, b.position.y + 3 + u, u * 2, b.size.y - 7 - u * 2), hud)
			ci.draw_rect(b, Color("fffaf2", a) if light else Color("6a4838", a))
			ci.draw_rect(Rect2(b.position.x, b.end.y - b.size.y * 0.8 * t, b.size.x, b.size.y * 0.8 * t), Color("7a4526", a) if light else Color("ffb36b", a))
			if on:
				for i in 2:
					ci.draw_rect(Rect2(b.position.x + 4 + i * 6, r.position.y - 4 + (i % 2) * u, u, u * 3), Color(txt, 0.5 * a))
		"tape":
			_box(ci, r, Color(0, 0, 0, (0.05 if light else 0.5) * a), 0, Color(line, a), 1)
			var i := 0
			while i * 7.0 < r.size.x - 4:
				if t < 0.98:
					ci.draw_line(Vector2(r.position.x + i * 7.0 + 1, r.end.y - 1), Vector2(minf(r.position.x + i * 7.0 + 6, r.end.x - 1), r.position.y + 1), Color(txt, 0.16 * (1.0 - t) * a), 1.0)
				i += 1
			ci.draw_rect(Rect2(lerpf(r.position.x + 2, c.x, t), r.position.y + 2, r.size.x * 0.5 - 2, h - 4), Color(txt, 0.6 * a).lerp(acc, t))
		"text":
			var ft := Stage.font("DepartureMono.otf")
			ci.draw_string(ft, Vector2(r.position.x, c.y + 5), "[%s]" % ("X" if on else " "), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, acc if on else Color(txt, 0.75 * a))
		_:
			return false
	return true
