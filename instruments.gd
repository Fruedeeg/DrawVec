extends RefCounted
## Ruler, set square, protractor, compass and curve ruler. They lie on the page, are moved and turned
## with the fingers, and the pen follows their edges. One set per page.

const Tuning := preload("res://tuning.gd")
const LYING := ["ruler", "triangle", "protractor", "compass", "curve"]
const TRI_NAMES := ["45°", "30° / 60°"]
const CURVE_NAMES := ["Bendable", "Ellipse", "French Curve"]
const SIZES := {"ruler": [260.0, 1600.0], "triangle": [240.0, 1100.0], "protractor": [240.0, 1000.0]}
## A French curve, 0 to 1 wide.
const FRENCH := [Vector2(-0.5, 0.06), Vector2(-0.44, -0.1), Vector2(-0.3, -0.17), Vector2(-0.12, -0.17), Vector2(0.08, -0.1), Vector2(0.24, -0.05), Vector2(0.38, -0.1), Vector2(0.48, -0.06), Vector2(0.49, 0.05), Vector2(0.4, 0.12),
	Vector2(0.27, 0.1), Vector2(0.12, 0.06), Vector2(-0.02, 0.08), Vector2(-0.14, 0.17), Vector2(-0.28, 0.24), Vector2(-0.43, 0.2)]

var a: RefCounted:                       # the aids of the page, which hold this
	get: return _of.get_ref()
var _of: WeakRef
var c: InkCanvas
var at := {}                             # name -> middle, on the page
var deg := {}
var arm := 60.0                          # the angle that is marked on the protractor
var radius := 90.0                       # of the compass, on the page
var ell := Vector2(150, 90)              # half axes of the ellipse, on the page
var bend := PackedVector2Array()         # points of the bendable ruler, on the page
var _way := PackedVector2Array()         # and the curve through them
var _way_of := 0


func _init(aids: RefCounted) -> void:
	_of = weakref(aids)
	c = aids.c


func on(k: String) -> bool:
	return bool(a.value(k))


func any() -> bool:
	return LYING.any(on)


## Puts what has no place yet, or can't be seen, into view.
func place(again := false, also := "") -> void:
	var n := 0
	for k: String in LYING:
		if not on(k) and k != also:
			continue
		if again or not at.has(k):
			at[k] = c.to_world(c.view_px * Vector2(0.5, 0.62 if k == "ruler" else 0.52) + Vector2(18, 18) * n)
			deg[k] = 0.0
			match k:
				"compass": radius = minf(c.view_px.x, c.view_px.y) * 0.17 / c.zoom
				"curve":
					ell = Vector2(0.17, 0.1) * minf(c.view_px.x, c.view_px.y) / c.zoom
					var w := minf(c.view_px.x * 0.6, 520.0) / c.zoom
					bend = PackedVector2Array()
					for i in 5:
						bend.append(at[k] + Vector2(w * (i / 4.0 - 0.5), w * [0.0, -0.1, 0.0, 0.1, 0.0][i]))
		n += 1


## Brings one that was just taken out to where it can be seen.
func bring(k: String) -> void:
	if at.has(k) and not Rect2(Vector2.ZERO, c.view_px).grow(-40.0).has_point(c.to_screen(at[k])):
		at.erase(k)


func _rot(k: String) -> float:
	return deg_to_rad(float(deg.get(k, 0.0)))


func _mid(k: String) -> Vector2:
	return c.to_screen(at[k])


func _size(k: String) -> float:
	return float(a.value({"ruler": "ruler_len", "triangle": "tri_size", "protractor": "prot_size"}[k]))


# The corners of the set square, around its middle.
func _corners() -> PackedVector2Array:
	var s := _size("triangle")
	if int(a.value("tri_kind")) == 0:
		return PackedVector2Array([Vector2(-s * 0.5, s * 0.2), Vector2(s * 0.5, s * 0.2), Vector2(0, -s * 0.3)])
	var h := s * 0.57735
	return PackedVector2Array([Vector2(-s * 0.36, h * 0.36), Vector2(s * 0.64, h * 0.36), Vector2(-s * 0.36, -h * 0.64)])


# The curve ruler on the page.
func _curve() -> PackedVector2Array:
	var kind := int(a.value("curve_kind"))
	var key := hash([kind, at.get("curve"), deg.get("curve"), ell, bend, a.value("french_size")])
	if key == _way_of and not _way.is_empty():
		return _way
	_way_of = key
	_way = PackedVector2Array()
	var t := Transform2D(_rot("curve"), at["curve"])
	if kind == 1:
		for i in 181:
			var f := TAU * i / 180.0
			_way.append(t * Vector2(cos(f) * ell.x, sin(f) * ell.y))
		return _way
	var pts: PackedVector2Array = bend
	if kind == 2:
		pts = PackedVector2Array()
		for p: Vector2 in FRENCH:
			pts.append(t * (p * float(a.value("french_size"))))
	var n := pts.size()
	var cv := Curve2D.new()
	cv.bake_interval = maxf(1.0, pts[0].distance_to(pts[1]) / 40.0)
	for i in (n + 1 if kind == 2 else n):
		var b := pts[i % n]
		var before := pts[posmod(i - 1, n)] if kind == 2 else pts[maxi(i - 1, 0)]
		var after := pts[(i + 1) % n] if kind == 2 else pts[mini(i + 1, n - 1)]
		var d := (after - before) / 6.0
		cv.add_point(b, -d, d)
	_way = cv.get_baked_points()
	return _way


# ---------------------------------------------------------------- Drawing along them

## What the pen follows when it starts at p: a line {from, dir}, a circle {mid, r} or a way {way}.
## Everything on the page.
func edge_at(p: Vector2) -> Dictionary:
	var half := c.brush_size * c.zoom * 0.5
	var best := Tuning.ruler_near
	var out := {}
	for k: String in LYING:
		if not on(k):
			continue
		var m := _mid(k)
		var q := (p - m).rotated(-_rot(k))
		var lines := []                  # [from, to, way out]
		match k:
			"ruler":
				var l := float(_size(k)) * 0.5
				if absf(q.x) < l + 16.0 and absf(q.y) < Tuning.ruler_h * 0.5 + Tuning.ruler_near:
					var side := 1.0 if q.y >= 0.0 else -1.0
					lines = [[Vector2(-l, side * Tuning.ruler_h * 0.5), Vector2(l, side * Tuning.ruler_h * 0.5), Vector2(0, side)]]
			"triangle":
				var v := _corners()
				for i in 3:
					var d := (v[(i + 1) % 3] - v[i]).normalized()
					lines.append([v[i], v[(i + 1) % 3], Vector2(-d.y, d.x)])
			"protractor":
				var r := _size(k) * 0.5
				var ray := Vector2.from_angle(-deg_to_rad(arm))
				if q.dot(ray) > 0.0 and q.dot(ray) < r + 40.0 and absf(q.cross(ray)) < 14.0:
					# Right on the marked angle.
					return {"from": at[k], "dir": ray.rotated(_rot(k)), "tool": k}
				if absf(q.length() - r) < best and (q.y < 8.0 or a.value("prot_full")):
					best = absf(q.length() - r)
					out = {"mid": at[k], "r": (r + half) / c.zoom, "tool": k}
				if not a.value("prot_full"):
					lines = [[Vector2(-r, 0), Vector2(r, 0), Vector2(0, 0)]]
			"compass":
				var r := radius * c.zoom
				if absf(q.length() - r) < best:
					best = absf(q.length() - r)
					out = {"mid": at[k], "r": radius, "tool": k}
			"curve":
				var way := _curve()
				var i := _closest(way, c.to_world(p), 0, way.size())
				var d := c.to_screen(way[i]).distance_to(p)
				if d < best:
					best = d
					out = {"way": way.duplicate(), "i": i, "round": int(a.value("curve_kind")) > 0, "tool": k}
		var inside := _inside(k, q)
		for e: Array in lines:
			var on_it := Geometry2D.get_closest_point_to_segment(q, e[0], e[1])
			var d := q.distance_to(on_it)
			# From inside, it slides to the edge.
			if d < best or (inside and d < 46.0 and (out.is_empty() or d < best)):
				best = d
				out = {"from": c.to_world(m + ((e[0] as Vector2) + (e[2] as Vector2) * half).rotated(_rot(k))), "dir": ((e[1] as Vector2) - e[0]).normalized().rotated(_rot(k)), "tool": k}
	return out


static func _closest(way: PackedVector2Array, p: Vector2, from: int, to: int) -> int:
	var best := INF
	var at_i := from
	for i in range(from, to):
		var d := way[i].distance_squared_to(p)
		if d < best:
			best = d
			at_i = i
	return at_i


## The place on a way next to p, both on the page. It goes on from where the pen was.
static func along_way(lock: Dictionary, p: Vector2) -> Vector2:
	var way: PackedVector2Array = lock["way"]
	var n := way.size()
	var i := int(lock["i"])
	var span := maxi(24, n / 5)
	if lock["round"]:
		var best := INF
		var got := i
		for k in range(i - span, i + span + 1):
			var d := way[posmod(k, n - 1)].distance_squared_to(p)
			if d < best:
				best = d
				got = posmod(k, n - 1)
		i = got
	else:
		i = _closest(way, p, maxi(0, i - span), mini(n, i + span + 1))
	lock["i"] = i
	# Between two of its points, so it moves smoothly.
	var one := Geometry2D.get_closest_point_to_segment(p, way[i], way[(i + 1) % n if lock["round"] else mini(i + 1, n - 1)])
	var two := Geometry2D.get_closest_point_to_segment(p, way[i], way[posmod(i - 1, n - 1) if lock["round"] else maxi(i - 1, 0)])
	return one if one.distance_squared_to(p) < two.distance_squared_to(p) else two


func _inside(k: String, q: Vector2) -> bool:
	match k:
		"ruler": return absf(q.x) < _size(k) * 0.5 and absf(q.y) < Tuning.ruler_h * 0.5
		"triangle": return Geometry2D.is_point_in_polygon(q, _corners())
		"protractor": return q.length() < _size(k) * 0.5 and (q.y < 0.0 or a.value("prot_full"))
	return false


# ---------------------------------------------------------------- Handles

## [what, place on the screen]. "off" and "more" are buttons.
func handles() -> Array:
	var out := []
	for k: String in LYING:
		if not on(k) or not at.has(k):
			continue
		var t := Transform2D(_rot(k), _mid(k))
		match k:
			"ruler":
				var l := _size(k) * 0.5
				out.append_array([["ruler_turn", t * Vector2(l - 22.0, 0)], ["ruler_size", t * Vector2(-l + 22.0, 0)], ["ruler_more", t * Vector2(64, 7)], ["ruler_off", t * Vector2(102, 7)]])
			"triangle":
				var v := _corners()
				var m := (v[0] + v[1] + v[2]) / 3.0
				out.append_array([["triangle_turn", t * v[1].lerp(m, 0.3)], ["triangle_size", t * v[0].lerp(m, 0.3)], ["triangle_more", t * (m + Vector2(-19, 8))], ["triangle_off", t * (m + Vector2(19, 8))]])
			"protractor":
				var r := _size(k) * 0.5
				out.append_array([["protractor_arm", t * (Vector2.from_angle(-deg_to_rad(arm)) * (r + 22.0))], ["protractor_turn", t * Vector2(r - 24.0, -20 if not a.value("prot_full") else 0)], ["protractor_size", t * Vector2(-r + 24.0, -20 if not a.value("prot_full") else 0)],
					["protractor_more", t * Vector2(-19, -r * 0.3)], ["protractor_off", t * Vector2(19, -r * 0.3)]])
			"compass":
				var m := _mid(k)
				var r := radius * c.zoom
				out.append_array([["compass_size", m + Vector2.from_angle(_rot(k)) * r], ["compass_move", m], ["compass_draw", m + Vector2(-38, 40)], ["compass_more", m + Vector2(0, 40)], ["compass_off", m + Vector2(38, 40)]])
			"curve":
				var m := _mid(k)
				match int(a.value("curve_kind")):
					0:
						for i in bend.size():
							out.append(["curve_p%d" % i, c.to_screen(bend[i])])
						m = c.to_screen((bend[0] + bend[-1]) * 0.5) + Vector2(0, 62)
					1:
						out.append_array([["curve_x", c.to_screen(at[k] + Vector2(ell.x, 0).rotated(_rot(k)))], ["curve_y", c.to_screen(at[k] + Vector2(0, -ell.y).rotated(_rot(k)))]])
					2:
						out.append_array([["curve_turn", c.to_screen(at[k] + Vector2(float(a.value("french_size")) * 0.5 + 26.0 / c.zoom, 0).rotated(_rot(k)))]])
				out.append_array([["curve_move", m], ["curve_more", m + Vector2(38, 0)], ["curve_off", m + Vector2(76, 0)]])
	return out


## Which one a finger at p would move, "" for none.
func body_at(p: Vector2) -> String:
	for i in range(LYING.size() - 1, -1, -1):
		var k: String = LYING[i]
		if on(k) and at.has(k):
			if _inside(k, (p - _mid(k)).rotated(-_rot(k))):
				return k
			if k == "curve" and int(a.value("curve_kind")) == 2 and Geometry2D.is_point_in_polygon(c.to_world(p), _curve()):
				return k
	return ""


func move(what: String, p: Vector2) -> void:
	var k := what.get_slice("_", 0)
	var part := what.get_slice("_", 1) if "_" in what else ""
	var m := _mid(k)
	match part:
		"turn": deg[k] = a._snap_deg(rad_to_deg((p - m).angle()) + (0.0 if k != "triangle" else _lean(k)))
		"arm": arm = clampf(a._snap_deg(fposmod(rad_to_deg(-(p - m).angle()) + float(deg[k]), 360.0)), 0.0, 360.0) if a.value("prot_full") else _half(fposmod(rad_to_deg(-(p - m).angle()) + float(deg[k]), 360.0))
		"size":
			if k == "compass":
				radius = maxf(8.0 / c.zoom, _to_mark(p.distance_to(m) / c.zoom))
				deg[k] = rad_to_deg((p - m).angle())
			else:
				var far := (p - m).rotated(-_rot(k)).length()
				var v := far * 2.0 + 44.0
				if k == "triangle":
					v = far / maxf((_grip_way() / _size(k)), 0.1)
				a.set_value({"ruler": "ruler_len", "triangle": "tri_size", "protractor": "prot_size"}[k], clampf(roundf(v), SIZES[k][0], SIZES[k][1]))
		"x": 
			ell.x = maxf(10.0 / c.zoom, p.distance_to(m) / c.zoom)
			deg[k] = a._snap_deg(rad_to_deg((p - m).angle()))
		"y": ell.y = maxf(10.0 / c.zoom, absf((p - m).rotated(-_rot(k)).y) / c.zoom)
		"move":
			if k == "curve" and int(a.value("curve_kind")) == 0:
				_shift(c.to_world(p - Vector2(0, 62)) - (bend[0] + bend[-1]) * 0.5)
			else:
				at[k] = c.to_world(p)
		"": at[k] = c.to_world(p)
		_:
			if part.begins_with("p"):
				bend[int(part.substr(1))] = c.to_world(p)


func _shift(by: Vector2) -> void:
	for i in bend.size():
		bend[i] += by
	at["curve"] += by


# The set square is held at a corner that is not straight to its right.
func _lean(k: String) -> float:
	var v := _corners()
	return -rad_to_deg(v[1].lerp((v[0] + v[1] + v[2]) / 3.0, 0.3).angle())


func _grip_way() -> float:
	var v := _corners()
	return v[0].lerp((v[0] + v[1] + v[2]) / 3.0, 0.3).length()


func _half(d: float) -> float:
	d = a._snap_deg(d)
	return d if d <= 180.0 else (0.0 if d > 270.0 else 180.0)


# Holds on to full marks for a moment.
func _to_mark(world: float) -> float:
	var u: Array = a.scale_of_unit()
	var one := float(u[0]) / float(a.value("unit_size"))
	var near := snappedf(world, one * (0.5 if one * c.zoom > 24.0 else 1.0))
	return near if near > 0.0 and absf(near - world) * c.zoom < 5.0 else world


## A tap on the number turns it on by 45 degrees.
func tapped(p: Vector2) -> bool:
	for k: String in ["ruler", "triangle"]:
		if on(k) and at.has(k):
			var q := (p - _mid(k)).rotated(-_rot(k)) - _label_at(k)
			if absf(q.x) < 40.0 and absf(q.y) < 18.0:
				deg[k] = fposmod(snappedf(float(deg[k]), 45.0) - 45.0, 360.0)
				return true
	return false


func _label_at(k: String) -> Vector2:
	return Vector2.ZERO if k == "ruler" else Vector2(0, -_size(k) * 0.13) if int(a.value("tri_kind")) == 0 else Vector2(-_size(k) * 0.1, -_size(k) * 0.02)


## The whole circle, ellipse or curve at once.
func whole(k: String) -> PackedVector2Array:
	if not at.has(k):
		place(false, k)                  # its window is open, but it does not lie on this page
	if k == "compass":
		var out := PackedVector2Array()
		var n := clampi(int(radius * c.zoom * 0.6), 48, 240)
		for i in n + 1:
			out.append(at[k] + Vector2.from_angle(TAU * i / n) * radius)
		return out
	return _curve()


# ---------------------------------------------------------------- Drawing

func draw(o: CanvasItem, f: Font) -> void:
	for k: String in LYING:
		if on(k) and at.has(k):
			call("_draw_" + k, o, f)
	for h: Array in handles():
		var part: String = (h[0] as String).get_slice("_", 1)
		if part in ["off", "more", "draw"]:
			_button(o, h[1], {"off": "close", "more": "settings", "draw": "shape_circle"}[part])
		else:
			a._grip(o, h[1], c._get_sel_accent(0.95))


func _button(o: CanvasItem, p: Vector2, icon: String) -> void:
	var dark := c.dark_mode
	o.draw_circle(p, 15.0, Color(0.13, 0.15, 0.19, 0.95) if dark else Color(1, 1, 1, 0.95), true, -1.0, true)
	o.draw_circle(p, 15.0, Color(0.5, 0.52, 0.56, 0.7), false, 1.0, true)
	var t := UiIcons.get_icon(icon, 15.0)
	if t != null:
		o.draw_texture_rect(t, Rect2(p - Vector2(7.5, 7.5), Vector2(15, 15)), false, Color.WHITE if dark != UiIcons.light_ui_mode else (Color(0, 0, 0, 0.75) if not dark else Color.WHITE))


func _glass() -> Color:
	return Color(0.2, 0.23, 0.28, 0.8) if c.dark_mode else Color(0.95, 0.95, 0.92, 0.8)


func _ink() -> Color:
	return Color(1, 1, 1, 0.85) if c.dark_mode else Color(0.15, 0.17, 0.2, 0.85)


# How far apart the big marks are on the screen, what each counts, and into how many parts it is cut.
func _marks() -> Array:
	var unit: Array = a.scale_of_unit()
	var one := float(unit[0]) * c.zoom / float(a.value("unit_size"))
	var each := 1.0
	# Fewer marks where they would touch.
	for i in 30:
		each = [1.0, 2.0, 5.0][i % 3] * pow(10.0, i / 3 - 3)
		if one * each >= 34.0:
			break
	return [one * each, each, 10 if one * each >= 60.0 else 5, unit[1]]


func _number(v: float) -> String:
	return str(roundi(v)) if absf(v - roundf(v)) < 0.0001 else str(snappedf(v, 0.001))


# Marks along the line from p on. up: the way they point. from_mid: they count both ways from the middle.
func _scale(o: CanvasItem, f: Font, p: Vector2, along: Vector2, up: Vector2, length: float, from_mid := false) -> void:
	var m := _marks()
	var gap: float = m[0] / m[2]
	var lines := PackedVector2Array()
	var ink := _ink()
	var n := int(length * (0.5 if from_mid else 1.0) / gap)
	for i in range(-n if from_mid else 0, n + 1):
		var at_p := p + along * (i * gap)
		var big: bool = posmod(i, m[2]) == 0
		lines.append(at_p)
		lines.append(at_p + up * (13.0 if big else (9.0 if m[2] == 10 and posmod(i, 5) == 0 else 5.0)))
		if big:
			var t := _number(absf(float(i) / m[2] * m[1]))
			var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var q := at_p + up * 21.0
			o.draw_string(f, q + Vector2(-w * 0.5, 4.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
	if lines.size() > 1:
		o.draw_multiline(lines, ink, 1.0, true)


func _angle_label(o: CanvasItem, f: Font, p: Vector2, k: String, more := "") -> void:
	var d := fposmod(-float(deg[k]), 180.0)
	var t := ("%d°" % roundi(d) if absf(d - roundf(d)) < 0.05 else "%.1f°" % d) + more
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	o.draw_string(f, p + Vector2(-w * 0.5, 5.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, _ink())


func _draw_ruler(o: CanvasItem, f: Font) -> void:
	var half := Vector2(_size("ruler") * 0.5, Tuning.ruler_h * 0.5)
	o.draw_set_transform(_mid("ruler"), _rot("ruler"), Vector2.ONE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = _glass()
	sb.border_color = Color(0.5, 0.52, 0.56, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(UiIcons.soft(5))
	o.draw_style_box(sb, Rect2(-half, half * 2.0))
	_scale(o, f, Vector2(-half.x + 12.0, -half.y), Vector2.RIGHT, Vector2.DOWN, half.x * 2.0 - 24.0)
	var m := _marks()
	var lines := PackedVector2Array()
	for i in int((half.x * 2.0 - 24.0) / (m[0] / m[2])) + 1:
		var x: float = -half.x + 12.0 + i * m[0] / m[2]
		lines.append(Vector2(x, half.y))
		lines.append(Vector2(x, half.y - (11.0 if i % int(m[2]) == 0 else 5.0)))
	o.draw_multiline(lines, _ink(), 1.0, true)
	_angle_label(o, f, _label_at("ruler"), "ruler", "" if m[3] == "" else "  " + str(m[3]))
	o.draw_set_transform(Vector2.ZERO)


func _draw_triangle(o: CanvasItem, f: Font) -> void:
	var v := _corners()
	o.draw_set_transform(_mid("triangle"), _rot("triangle"), Vector2.ONE)
	o.draw_colored_polygon(v, _glass())
	o.draw_polyline(PackedVector2Array([v[0], v[1], v[2], v[0]]), Color(0.5, 0.52, 0.56, 0.95), 1.2, true)
	var s := _size("triangle")
	var ink := _ink()
	if int(a.value("tri_kind")) == 0:
		var zero := Vector2(0, s * 0.2)
		_scale(o, f, zero, Vector2.RIGHT, Vector2.UP, s - 60.0, true)
		# Angles from the middle of the long side, as on the ones for school.
		var r := s * 0.27
		var lines := PackedVector2Array()
		for i in range(10, 171, 5):
			var d := Vector2.from_angle(-deg_to_rad(i))
			lines.append(zero + d * r)
			lines.append(zero + d * (r - (9.0 if i % 10 == 0 else 5.0)))
			if i % 30 == 0:
				var t := str(i)
				var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
				o.draw_string(f, zero + d * (r + 9.0) + Vector2(-w * 0.5, 4), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(ink, 0.7))
		lines.append_array([zero + Vector2(0, -34), zero + Vector2(0, -r + 12)])
		o.draw_multiline(lines, Color(ink, 0.6), 1.0, true)
	else:
		_scale(o, f, v[0] + Vector2(14, 0), Vector2.RIGHT, Vector2.UP, s - 74.0)
		_scale(o, f, v[0] + Vector2(0, -14), Vector2.UP, Vector2.RIGHT, s * 0.57735 - 56.0)
	_angle_label(o, f, _label_at("triangle"), "triangle")
	o.draw_set_transform(Vector2.ZERO)


func _draw_protractor(o: CanvasItem, f: Font) -> void:
	var r := _size("protractor") * 0.5
	var full: bool = a.value("prot_full")
	var most := 360 if full else 180
	var ink := _ink()
	var acc: Color = c._get_sel_accent(0.95)
	o.draw_set_transform(_mid("protractor"), _rot("protractor"), Vector2.ONE)
	var disk := PackedVector2Array()
	for i in (121 if full else 61):
		disk.append(Vector2.from_angle(-deg_to_rad(most) * i / (120.0 if full else 60.0)) * r)
	if full:
		disk.remove_at(120)
	o.draw_colored_polygon(disk, _glass())
	disk.append(disk[0])
	o.draw_polyline(disk, Color(0.5, 0.52, 0.56, 0.95), 1.2, true)
	var fine := PackedVector2Array()
	var step := 1 if r > 170.0 else 2
	for i in range(0, most + (0 if full else 1), step):
		var d := Vector2.from_angle(-deg_to_rad(i))
		fine.append(d * r)
		fine.append(d * (r - (15.0 if i % 10 == 0 else (10.0 if i % 5 == 0 else 6.0))))
		if i % (10 if r > 170.0 else 30) == 0:
			for e: Array in [[str(i), 25.0, 0.95]] + ([[str(180 - i), 41.0, 0.55]] if not full and r > 150.0 else []):
				var w := f.get_string_size(e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
				o.draw_string(f, d * (r - e[1]) + Vector2(-w * 0.5, 4 if i % 180 != 0 or full else -3), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(ink, e[2]))
	o.draw_multiline(fine, Color(ink, 0.8), 1.0, true)
	o.draw_line(Vector2(-12, 0), Vector2(12, 0), ink, 1.4, true)
	o.draw_line(Vector2(0, -12), Vector2(0, 12 if full else 0), ink, 1.4, true)
	var ray := Vector2.from_angle(-deg_to_rad(arm))
	o.draw_line(ray * 6.0, ray * (r + 14.0), acc, 2.0, true)
	o.draw_arc(Vector2.ZERO, 34.0, -deg_to_rad(arm), 0.0, 40, acc, 2.0, true)
	var t := "%d°" % roundi(arm) if absf(arm - roundf(arm)) < 0.05 else "%.1f°" % arm
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	o.draw_string(f, Vector2(-tw * 0.5, -r * 0.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)
	o.draw_set_transform(Vector2.ZERO)


func _draw_compass(o: CanvasItem, f: Font) -> void:
	var m := _mid("compass")
	var r := radius * c.zoom
	var acc: Color = c._get_sel_accent(0.9)
	var rim := m + Vector2.from_angle(_rot("compass")) * r
	var n := clampi(int(r / 7.0), 16, 120)
	for i in n:
		o.draw_arc(m, r, TAU * i / n, TAU * (i + 0.6) / n, maxi(3, int(r / n)), Color(acc, 0.8), 1.6, true)
	o.draw_line(m, rim, Color(acc, 0.5), 1.4, true)
	a._tag(o, f, rim + Vector2(16, -34), "r = " + a.length_text(radius))


func _draw_curve(o: CanvasItem, _f: Font) -> void:
	var pts := PackedVector2Array()
	for p in _curve():
		pts.append(c.to_screen(p))
	if pts.size() < 2:
		return
	if int(a.value("curve_kind")) == 2:
		var body := pts.slice(0, -1)
		if not Geometry2D.triangulate_polygon(body).is_empty():
			o.draw_colored_polygon(body, _glass())
		o.draw_polyline(pts, Color(0.5, 0.52, 0.56, 0.95), 1.6, true)
	else:
		o.draw_polyline(pts, Color(_glass(), 0.7), 13.0, true)
		o.draw_polyline(pts, c._get_sel_accent(0.9), 1.8, true)
