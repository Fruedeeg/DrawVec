extends RefCounted
## The outline of the brush below the pen. It has the shape the brush leaves on the page and turns the
## way the brush turns: with the pencil, with the direction of the line, or not at all.

const Brush := preload("res://ink_brush.gd")
const Paint := preload("res://paint.gd")
const Tuning := preload("res://tuning.gd")
const MOST_PIECES := 14

static var _shapes := {}                 # what -> [outline, ...], one unit wide


## at: where, px: how wide the brush is on the screen. st: mode, strength, nib_deg, least, mix of the pen.
## pose: dir, tilt, roll, has_roll, pressure, speed. Returns [[closed or open line, how clear, closed], ...].
static func outlines(look: Dictionary, st: Dictionary, pose: Dictionary, px: float) -> Array:
	var out := []
	var body := int(Brush.value(look, "body"))
	var dir: float = pose["dir"]
	var sense := _senses(pose)
	match body:
		Brush.Body.STAMPS, Brush.Body.TIP:
			var x := Vector2.from_angle(_turn(look, sense, dir, pose)) * (px * maxf(0.05, _now(look, "size", sense)))
			var at := Transform2D(x, x.orthogonal() * -_now(look, "squash", sense), Vector2.ZERO)
			for line: PackedVector2Array in _tip_of(look) if body == Brush.Body.TIP else _shape_of(look):
				var p := at * line
				# Crumbs would only blur the picture.
				if line.size() > 3 and px < 90.0 and Rect2(p[0], Vector2.ZERO).expand(p[p.size() / 3]).expand(p[p.size() * 2 / 3]).size.length() < 3.0:
					continue
				out.append([p, 1.0, true])
			var far := _now(look, "scatter", sense)
			if far > 0.25:
				out.append([_round(px * (0.5 + far)), 0.35, true])
		Brush.Body.BRISTLES:
			# A row of hairs across the line.
			var side := Vector2.from_angle(dir).orthogonal() * (px * 0.5 * Brush.value(look, "spread"))
			var n := clampi(int(Brush.value(look, "count")), 2, 11)
			var r := maxf(1.0, px * Brush.value(look, "thick") * 0.25)
			for i in n:
				out.append([Transform2D(0.0, side * (i * 2.0 / (n - 1) - 1.0)) * _ring(r, 10), 1.0, true])
		Brush.Body.PATTERN:
			var a := Transform2D(dir, Vector2.ZERO)
			var h := px * 0.5 * maxf(0.2, Brush.value(look, "tile_h"))
			var l := minf(px * 0.5 * maxf(0.3, Brush.value(look, "tile_len")), h * 2.5)
			out.append([a * _box(l, h, minf(l, h) * 0.3), 1.0, true])
		Brush.Body.RIBBON:
			out.append([Transform2D(dir + PI * 0.5, Vector2.ZERO) * _capsule(px * 0.5, maxf(1.5, px * 0.08)), 1.0, true])
		Brush.Body.OUTLINE:
			out.append([_round(px), 1.0, true])
			if px > 12.0:
				out.append([_round(px * (1.0 - clampf(Brush.value(look, "line") * 2.0, 0.08, 0.8))), 0.55, true])
		Brush.Body.SKETCH:
			out.append([_round(maxf(px * Brush.value(look, "line"), 3.0)), 1.0, true])
			_dashed(out, px * (0.5 + Brush.value(look, "web")))
		Brush.Body.HATCHING:
			out.append([_round(px), 0.6, true])
			var h := Vector2.from_angle(deg_to_rad(Brush.value(look, "hatch_turn"))) * px * 0.5
			for k in [-0.5, 0.0, 0.5]:
				out.append([PackedVector2Array([-h * (1.0 - absf(k) * 0.4) + h.orthogonal() * k, h * (1.0 - absf(k) * 0.4) + h.orthogonal() * k]), 0.8, false])
		Brush.Body.BRANCH:
			out.append([_round(maxf(px * Brush.value(look, "line"), 3.0)), 1.0, true])
			_dashed(out, px * (0.5 + Brush.value(look, "grow")))
		Brush.Body.THREADS:
			out.append([_round(px * maxf(0.2, Brush.value(look, "spread"))), 1.0, true])
		_:
			if Brush.value(look, "nib") > 0.5:
				var thin := clampf(Brush.value(look, "nib_thin"), 0.02, 1.0)
				var own := -deg_to_rad(_now(look, "nib_turn", sense))
				match int(Brush.value(look, "steer")):
					Brush.Steer.LINE: own = dir + PI * 0.5
					Brush.Steer.TILT: own += float(pose.get("aim", Brush.USUAL_LEAN)) - Brush.USUAL_LEAN
					Brush.Steer.ROLL: own += float(pose.get("barrel", 0.0))
				out.append([Transform2D(own, Vector2.ZERO) * _box(px * 0.5 + px * 0.5 * thin * 0.5, maxf(1.0, px * 0.5 * thin), 0.0), 1.0, true])
			else:
				var nib := _nib_of(st, pose)
				if nib.is_empty() and _is_flat(look, float(st.get("width", px))):
					# A flat brush: broad across the line, thin along it.
					var thin := px * clampf(0.09 + 0.12 * Brush.value(look, "relief") + 0.05 * Brush.value(look, "streak"), 0.09, 0.2)
					out.append([Transform2D(dir + PI * 0.5, Vector2.ZERO) * _box(px * 0.5, maxf(1.5, thin), thin * 0.6), 1.0, true])
				elif nib.is_empty():
					out.append([_round(px), 1.0, true])
				else:
					out.append([Transform2D(nib[0], Vector2.ZERO) * _capsule(px * 0.5 * nib[1], maxf(1.0, px * 0.5 * nib[2])), 1.0, true])
			# Where a soft brush is at its strongest.
			var soft := Brush.value(look, "soft")
			if soft > 0.45 and px > 26.0:
				out.append([_round(px * (1.0 - 0.62 * soft)), 0.35, true])
	# A pencil laid down shades with its side.
	var lies := clampf(sense["tilt"], 0.0, 1.0)
	if lies > 0.12:
		for l: Dictionary in Brush.layers(look):
			var wide := Brush.value(l, "wide")
			if wide > 1.3 and _by_tilt(l):
				var way: Vector2 = (pose["tilt"] as Vector2).normalized()
				out.append([Transform2D(0.0, way * (px * wide * 0.5 * Brush.value(l, "side") * 0.5 * lies)) * _round(px * lerpf(1.0, wide, lies)), 0.2 + 0.7 * lies, true])
	return out


## Draws them. ink: the color of the pen. busy: while a line is being drawn the outline steps back.
static func draw(ci: CanvasItem, at: Vector2, lines: Array, ink: Color, px: float, dark: bool, busy: bool) -> void:
	var over := Color(1, 1, 1) if dark else Color(0.08, 0.09, 0.12)
	var under := Color(0, 0, 0) if dark else Color(1, 1, 1)
	var much := 0.5 if busy else 0.9
	ci.draw_set_transform(at)
	for e: Array in lines:
		var p: PackedVector2Array = e[0]
		if p.size() < 2:
			continue
		if e[2]:
			p = p.duplicate()
			p.append(p[0])
		# A light line below a dark one shows on every color.
		ci.draw_polyline(p, Color(under, 0.55 * e[1] * much), 3.0, true)
	for e: Array in lines:
		var p: PackedVector2Array = e[0]
		if p.size() < 2:
			continue
		if e[2]:
			p = p.duplicate()
			p.append(p[0])
		ci.draw_polyline(p, Color(over, e[1] * much), 1.25, true)
	if not busy and px > 9.0:
		ci.draw_circle(Vector2.ZERO, 2.6, Color(under, 0.7), true, -1.0, true)
		ci.draw_circle(Vector2.ZERO, 1.9, Color(ink, 1.0), true, -1.0, true)
	ci.draw_set_transform(Vector2.ZERO)


## Whether the outline says more than a dot does, however thin the pen is.
static func has_shape(look: Dictionary, st: Dictionary) -> bool:
	var body := int(Brush.value(look, "body"))
	if body in [Brush.Body.LINE, Brush.Body.WASH]:
		return Brush.value(look, "nib") > 0.5 or _is_flat(look, float(st.get("width", 0.0))) or not _nib_of(st, {"dir": 0.0, "tilt": Vector2.ZERO, "roll": 0.0, "has_roll": false}).is_empty()
	return true


## Whether the brush works with its side now, because the pen is laid down.
static func lies_down(look: Dictionary, pose: Dictionary) -> bool:
	return (pose["tilt"] as Vector2).length() * Tuning.tilt_gain > 0.12 and Brush.layers(look).any(func(l: Dictionary) -> bool: return Brush.value(l, "wide") > 1.3 and _by_tilt(l))


# ---------------------------------------------------------------- How it turns

static func _senses(pose: Dictionary) -> Dictionary:
	var tilt: Vector2 = pose["tilt"]
	return {"pressure": pose.get("pressure", 0.6), "speed": pose.get("speed", 0.3), "tilt": PenDynamics.pen_tilt(tilt.length()),
		"lean": fposmod(tilt.angle() / TAU, 1.0) if tilt.length() > 0.02 else 0.0, "roll": fposmod(float(pose["roll"]) / TAU, 1.0), "angle": fposmod(float(pose["dir"]) / TAU, 1.0),
		"bend": 0.0, "time": 0.0, "fade": 0.0, "width": 1.0}


# A setting with everything the pen changes about it, as in ink_brush.gd.
static func _now(look: Dictionary, k: String, sense: Dictionary) -> float:
	var v := Brush.value(look, k)
	for e: Array in (look.get("by", {}) as Dictionary).get(k, []):
		if not sense.has(e[0]):
			continue
		var x: float = sense[e[0]]
		if e.size() > 3:
			x = Brush._on_curve(Brush.Curves.table(e[3]) if e[3][0] is Array else e[3], x)
		elif float(e[2]) != 0.0:
			x = pow(x, pow(4.0, -float(e[2])))
		var a := float(e[1])
		if k == "turn":
			v += 360.0 * a * x
		else:
			v *= 1.0 - absf(a) + absf(a) * (x if a > 0.0 else 1.0 - x)
	return v


static func _turn(look: Dictionary, sense: Dictionary, dir: float, pose: Dictionary) -> float:
	var own := deg_to_rad(_now(look, "turn", sense))
	match int(Brush.value(look, "steer")):
		Brush.Steer.TILT: return own + float(pose.get("aim", Brush.USUAL_LEAN))
		Brush.Steer.ROLL: return own + float(pose.get("barrel", 0.0))
	return own + (dir if Brush.value(look, "follow") > 0.5 else 0.0)


static func _by_tilt(l: Dictionary) -> bool:
	return ((l.get("by", {}) as Dictionary).get("opacity", []) as Array).any(func(e: Array) -> bool: return e[0] == "tilt" and float(e[1]) > 0.0)


# Whether a line begins and ends straight across, as with bristles and flat tips. See _start_paint() in
# ink_brush.gd and the shader in paint.gd.
static func _is_flat(look: Dictionary, width: float) -> bool:
	if int(Brush.value(look, "cap")) == 1:
		return true
	if int(Brush.value(look, "body")) != Brush.Body.WASH or width < 6.95:
		return false
	var hairs := Brush.value(look, "streak") + Brush.value(look, "parch") + Brush.value(look, "load") + Brush.value(look, "knife")
	if hairs <= 0.0 or Brush.value(look, "across") > 0.0 or Brush.value(look, "side") > 0.0 or Brush.value(look, "build") <= 0.0:
		return false
	return Brush.value(look, "tooth") <= 0.5 or Brush.value(look, "opacity") >= 0.97


# Pens that are thick in one direction and thin in the other: [angle, how long, how thin], or nothing.
static func _nib_of(st: Dictionary, pose: Dictionary) -> Array:
	var s := clampf(float(st.get("strength", 0.0)), 0.0, 1.0)
	if s < 0.08:
		return []
	var nib := deg_to_rad(float(st.get("nib_deg", 45.0)))
	var least := float(st.get("least", 0.3))
	var tilt: Vector2 = (pose["tilt"] as Vector2) * Tuning.tilt_gain
	var lies := tilt.length() > 0.08
	var roll: float = pose["roll"] if pose["has_roll"] else 0.0
	var got := []
	match int(st.get("mode", 0)):
		5: got = [nib, 1.65, maxf(0.18, least * 0.6)]                       # Calligraphy
		7: got = [nib + (tilt.angle() - PI * 0.25 if lies else 0.0), 1.65 * lerpf(1.0, 1.4, clampf(tilt.length(), 0.0, 1.0)), maxf(0.18, least * 0.6)]      # turns with the tilt
		8: got = [nib + (roll if pose["has_roll"] else (tilt.angle() if lies else 0.0)), 1.75, maxf(0.16, least * 0.55)]                 # turns with the barrel
		13: got = [PI * 0.5, 1.65, maxf(0.22, least * 0.65)]                # Architect
		15:
			var lean := lerpf(0.85, 2.1, clampf(tilt.length(), 0.0, 1.0))
			got = [nib + (tilt.angle() if lies else 0.0), 1.45 * lean, maxf(0.28, least * 0.75) * lean]
		29:
			var mix: Dictionary = st.get("mix", {})
			var f := float(mix.get("nib", 0.0))
			if absf(f) > 0.1:
				got = [nib + roll + (PI * 0.5 if f < 0.0 else 0.0), lerpf(1.0, 1.7, absf(f)), lerpf(1.0, 0.12, absf(f))]
	if got.is_empty():
		return []
	got[1] = lerpf(1.0, got[1], s)
	got[2] = lerpf(1.0, got[2], s)
	return got


# ---------------------------------------------------------------- Shapes

static func _ring(r: float, n: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(Vector2.from_angle(TAU * i / n) * r)
	return p


static func _round(px: float) -> PackedVector2Array:
	return _ring(maxf(0.5, px * 0.5), clampi(int(px * 0.7), 14, 72))


static func _dashed(out: Array, r: float) -> void:
	if r > 130.0:
		# Farther than one looks at while drawing.
		return
	var n := clampi(int(r * 0.35), 8, 28)
	for i in n:
		var p := PackedVector2Array()
		for k in 4:
			p.append(Vector2.from_angle(TAU * (i + k * 0.16) / n) * r)
		out.append([p, 0.4, false])


static func _box(l: float, h: float, r: float) -> PackedVector2Array:
	if r < 0.5:
		return PackedVector2Array([Vector2(-l, -h), Vector2(l, -h), Vector2(l, h), Vector2(-l, h)])
	var p := PackedVector2Array()
	for c: Array in [[Vector2(l - r, -h + r), -PI * 0.5], [Vector2(l - r, h - r), 0.0], [Vector2(-l + r, h - r), PI * 0.5], [Vector2(-l + r, -h + r), PI]]:
		for i in 5:
			p.append(c[0] + Vector2.from_angle(c[1] + PI * 0.5 * i / 4.0) * r)
	return p


static func _capsule(l: float, h: float) -> PackedVector2Array:
	if l < h:
		var p := PackedVector2Array()
		for q in _capsule(h, l):
			p.append(Vector2(-q.y, q.x))
		return p
	var p := PackedVector2Array()
	for side in [0.0, PI]:
		for i in 11:
			p.append(Vector2.from_angle(side).rotated(0.0) * (l - h) + Vector2.from_angle(side - PI * 0.5 + PI * i / 10.0) * h)
	return p


# The rim of a shape for the brush of shapes, which is made of triangles.
static func _shape_of(look: Dictionary) -> Array:
	var no := int(Brush.value(look, "shape"))
	var key: Variant = str(look.get("art", "")) if no == 20 else no
	if _shapes.has(key):
		return _shapes[key]
	if Brush._shapes.is_empty():
		Brush._make_shapes()
	var tris: PackedVector2Array = Brush._unpack_art(str(look.get("art", ""))) if no == 20 else Brush._shapes[no]
	var got := []
	var all := []
	if tris.size() > 600:
		got = [Geometry2D.convex_hull(tris)]
	else:
		for i in range(0, tris.size() - 2, 3):
			var t := PackedVector2Array([tris[i], tris[i + 1], tris[i + 2]])
			if absf((t[1] - t[0]).cross(t[2] - t[0])) < 0.00001:
				continue
			# A touch larger, so that neighbors become one.
			var grown := Geometry2D.offset_polygon(t if not Geometry2D.is_polygon_clockwise(t) else PackedVector2Array([t[0], t[2], t[1]]), 0.006)
			var cur: PackedVector2Array = grown[0] if not grown.is_empty() else t
			var rest := []
			for p: PackedVector2Array in got:
				var outer := Geometry2D.merge_polygons(p, cur).filter(func(q: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(q))
				if outer.size() == 1:
					cur = outer[0]
				else:
					rest.append(p)
			rest.append(cur)
			got = rest
			all.append(grown[0] if not grown.is_empty() else t)
		# What no triangle covers is a hole.
		var holes := got.duplicate()
		for t: PackedVector2Array in all:
			var left := []
			for h: PackedVector2Array in holes:
				left.append_array(Geometry2D.clip_polygons(h, t))
			holes = left
		got.append_array(holes)
	got = _largest(got)
	_keep(key, got)
	return got


# The rim of a real tip, from its picture.
static func _tip_of(look: Dictionary) -> Array:
	var key := "tip " + str(look.get("print_own", int(Brush.value(look, "print"))))
	if _shapes.has(key):
		return _shapes[key]
	var img: Image = Brush.Own.picture(look["print_own"]) if look.has("print_own") else null
	if img == null:
		img = Paint.tip_picture(int(Brush.value(look, "print")))
	var got := []
	if img != null:
		const N := 40
		img = img.duplicate()
		img.convert(Image.FORMAT_L8)
		# Small first, so that a sponge has one rim and not a hundred.
		img.resize(N / 2, N / 2, Image.INTERPOLATE_TRILINEAR)
		img.resize(N, N, Image.INTERPOLATE_CUBIC)
		var d := img.get_data()
		var most := 0
		for v in d:
			most = maxi(most, v)
		var bits := BitMap.new()
		bits.create(Vector2i(N, N))
		for i in d.size():
			if d[i] > most * 0.22:
				bits.set_bit(i % N, i / N, true)
		for p in bits.opaque_to_polygons(Rect2i(0, 0, N, N), 0.7):
			var q := PackedVector2Array()
			for v in p:
				q.append(v / N - Vector2(0.5, 0.5))
			got.append(_smooth(q))
	if got.is_empty():
		got = [_ring(0.5, 32)]
	got = _largest(got)
	_keep(key, got)
	return got


# Rounds the stairs of a small picture.
static func _smooth(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		out.append(a.lerp(b, 0.25))
		out.append(a.lerp(b, 0.75))
	return out


static func _largest(all: Array) -> Array:
	var sized := all.map(func(p: PackedVector2Array) -> Array:
		var a := 0.0
		for i in p.size():
			a += p[i].cross(p[(i + 1) % p.size()])
		return [absf(a), p])
	sized.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return sized.slice(0, MOST_PIECES).filter(func(e: Array) -> bool: return e[0] > 0.004).map(func(e: Array) -> PackedVector2Array: return e[1])


static func _keep(key: Variant, got: Array) -> void:
	if _shapes.size() > 120:
		_shapes.clear()
	_shapes[key] = got
