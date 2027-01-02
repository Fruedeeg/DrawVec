extends RefCounted
## Helpers that lie over a page: symmetry, rulers, guides to draw along, and lengths and angles.
## Also the laser pointer, the spotlight, tape and picking a color from the page. One per page; what is
## switched on is the same for all of them.

const PageEffects := preload("res://page_effects.gd")
const Brush := preload("res://ink_brush.gd")
const Instruments := preload("res://instruments.gd")

const DEFAULTS := {
	"sym": 0, "sym_n": 6, "sym_mirror": true,
	"ruler": false, "ruler_len": 640.0,
	"triangle": false, "tri_kind": 0, "tri_size": 460.0, "protractor": false, "prot_full": false, "prot_size": 440.0,
	"compass": false, "curve": false, "curve_kind": 0, "french_size": 420.0,
	"guide": 0, "guide_snap": true, "guide_alpha": 0.35, "guide_step": 48.0, "guide_slant": 55.0,
	"measure": false, "unit": 0, "unit_size": 1.0,
	"laser_color": "ff2d2d", "laser_size": 5.0, "laser_secs": 1.5,
	"tape_color": "f6b26b", "tape_size": 28.0,
	"spot_kind": 0, "spot_size": 150.0, "spot_dark": 0.72,
}
const SYM_NAMES := ["Off", "Left and Right", "Up and Down", "Both", "Circle"]
const GUIDE_NAMES := ["Off", "Parallel", "Isometric", "1 Point", "2 Points", "3 Points", "Circles", "Thirds", "Golden Spiral", "Writing Lines"]
const UNITS := ["Squares", "cm", "mm", "in", "pt"]

static var cfg := DEFAULTS.duplicate()

var c: InkCanvas
var tools: Instruments
var special := ""                        # "laser", "tape", "pick", "gauge" or "spot"
var tool_before := -1
var sym_at := Vector2.INF
var sym_deg := 90.0
var guide_deg := 0.0
var spots: Array[Vector2] = []           # vanishing points, or the middle of the circles
var lasers: Array = []                   # strokes that are fading
var _laser_end := 0
var _laser_run := false
var _lock := {}                          # what the pen follows: {from, dir} or {mid, r}
var _begin := Vector2.INF
var _held := ""                          # the handle that is being moved
var _held_off := Vector2.ZERO
var _touch := -1
var _touches := {}
var _pick_img: Image = null
var _pick_at := Vector2.INF


static func value(k: String) -> Variant:
	return cfg.get(k, DEFAULTS[k])


## Takes over saved settings, leaving out what does not fit.
static func load_cfg(d: Variant) -> void:
	cfg = DEFAULTS.duplicate()
	if d is Dictionary:
		for k: String in DEFAULTS:
			var v: Variant = d.get(k)
			if typeof(v) == typeof(DEFAULTS[k]):
				cfg[k] = v
			elif v is float and DEFAULTS[k] is int or v is int and DEFAULTS[k] is float:
				cfg[k] = type_convert(v, typeof(DEFAULTS[k]))


func _init(canvas: InkCanvas) -> void:
	c = canvas
	tools = Instruments.new(self)


func shown() -> bool:
	return int(value("sym")) != 0 or int(value("guide")) != 0 or tools.any()


## Changes a setting from the page itself. The workspace saves it with the next change of tools.
func set_value(k: String, v: Variant) -> void:
	cfg[k] = v
	c.gesture_requested.emit("aids_changed", Vector2.ZERO)


## Puts everything that has no place yet into the middle of what one sees.
func place(again := false) -> void:
	var mid := c.to_world(c.view_px * 0.5)
	if again or sym_at == Vector2.INF:
		sym_at = mid
		sym_deg = 90.0
		guide_deg = 0.0
		spots = []
	tools.place(again)
	var w := c.view_px.x / c.zoom
	if spots.is_empty() or _spots_for != int(value("guide")):
		_spots_for = int(value("guide"))
		match _spots_for:
			4: spots = [mid + Vector2(-w * 0.42, -w * 0.08), mid + Vector2(w * 0.42, -w * 0.08)]
			5: spots = [mid + Vector2(-w * 0.42, -w * 0.16), mid + Vector2(w * 0.42, -w * 0.16), mid + Vector2(0, w * 0.27)]
			7, 8: spots = [mid + Vector2(-w * 0.3, -w * 0.2), mid + Vector2(w * 0.3, w * 0.2)]
			_: spots = [mid]


var _spots_for := -1


# ---------------------------------------------------------------- Symmetry

## How the copies of a stroke are placed: [mirrored, angle], each around sym_at.
func copies() -> Array:
	var mode := int(value("sym"))
	if mode == 0 or special != "" or sym_at == Vector2.INF:
		return []
	var a := deg_to_rad(sym_deg)
	match mode:
		1: return [[true, 2.0 * a]]
		2: return [[true, 2.0 * a + PI]]
		3: return [[true, 2.0 * a], [true, 2.0 * a + PI], [false, PI]]
	var n := clampi(int(value("sym_n")), 2, 24)
	var out := []
	for k in n:
		if k > 0:
			out.append([false, TAU * k / n])
		if value("sym_mirror"):
			out.append([true, 2.0 * a + TAU * k / n])
	return out


func matrix(e: Array) -> Transform2D:
	var t := Transform2D(float(e[1]), Vector2.ZERO)
	if e[0]:
		t = t * Transform2D(Vector2(1, 0), Vector2(0, -1), Vector2.ZERO)
	t.origin = sym_at - t * sym_at
	return t


func matrices() -> Array:
	return copies().map(matrix)


## The copies of a finished stroke.
func mirrored(s: Stroke) -> Array:
	if s.shape_type in ["coords", "grid"]:
		return []
	var out := []
	for e: Array in copies():
		var n := c._clone_stroke(s)
		if e[0]:
			n.flip_around(sym_at, false)
		n.rotate_around(sym_at, float(e[1]))
		if n.has_look():
			n.look_m = matrix(e) * s.look_m
		out.append(n)
	return out


# ---------------------------------------------------------------- Drawing along something

## A stroke begins here. Returns where it really begins.
func start(p: Vector2) -> Vector2:
	_lock = {}
	_begin = Vector2.INF
	if special in ["laser", "pick"]:
		return p
	if tools.any() and not c._is_standard_erasing():
		place()
		_lock = tools.edge_at(p)
		if not _lock.is_empty():
			_len_n = 0
			_len = 0.0
			return along(p)
	if int(value("guide")) in [1, 2, 3, 4, 5, 6, 9] and value("guide_snap"):
		_begin = p
	return p


## The place on what the pen follows, for a place on the screen.
func along(p: Vector2) -> Vector2:
	if _begin != Vector2.INF and _lock.is_empty():
		if p.distance_to(_begin) < 9.0:
			return _begin
		_choose(p)
	if _lock.has("dir"):
		var from := c.to_screen(_lock["from"])
		var d: Vector2 = _lock["dir"]
		return from + d * (p - from).dot(d)
	if _lock.has("mid"):
		var mid := c.to_screen(_lock["mid"])
		var v := p - mid
		return mid + v.normalized() * float(_lock["r"]) * c.zoom if v.length() > 0.5 else p
	if _lock.has("way"):
		return c.to_screen(Instruments.along_way(_lock, c.to_world(p)))
	return p


func following() -> bool:
	return not _lock.is_empty() or _begin != Vector2.INF


func done() -> void:
	_lock = {}
	_begin = Vector2.INF


func _choose(p: Vector2) -> void:
	var dirs: Array[Vector2] = []
	var from := c.to_world(_begin)
	match int(value("guide")):
		1: dirs = [Vector2.from_angle(deg_to_rad(guide_deg)), Vector2.from_angle(deg_to_rad(guide_deg + 90.0))]
		2: dirs = [Vector2(0, 1), Vector2.from_angle(PI / 6.0), Vector2.from_angle(-PI / 6.0)]
		3, 4, 5:
			for s in spots:
				if s.distance_to(from) > 1.0:
					dirs.append((s - from).normalized())
			if spots.size() < 3:
				dirs.append(Vector2(0, 1))
			if spots.size() < 2:
				dirs.append(Vector2(1, 0))
		9: dirs = [Vector2(1, 0), Vector2.from_angle(-deg_to_rad(float(value("guide_slant"))))]
		6:
			var r := (from - spots[0])
			var go := (p - _begin).normalized()
			if absf(go.dot(r.normalized())) < 0.7:
				_lock = {"mid": spots[0], "r": r.length()}
				return
			dirs = [r.normalized()]
	var way := (p - _begin).normalized()
	var best := -1.0
	for d in dirs:
		if absf(way.dot(d)) > best:
			best = absf(way.dot(d))
			_lock = {"from": from, "dir": d}


# ---------------------------------------------------------------- Lengths

func scale_of_unit() -> Array:
	match int(value("unit")):
		1: return [72.0 / 2.54, "cm"]
		2: return [72.0 / 25.4, "mm"]
		3: return [72.0, "in"]
		4: return [1.0, "pt"]
	return [maxf(1.0, c.grid_spacing), ""]


func length_text(world: float) -> String:
	var u := scale_of_unit()
	var v := world / float(u[0]) * float(value("unit_size"))
	return ("%.2f" % v if v < 100.0 else "%.1f" % v).trim_suffix("0") + (" " + str(u[1]) if u[1] != "" else "")


func _angle_text(v: Vector2) -> String:
	return "%.1f°" % fposmod(rad_to_deg(-v.angle()), 360.0)


func _measure(o: CanvasItem, f: Font) -> void:
	var s: Stroke = c.live
	if s == null:
		return
	var text := ""
	var at := c.cursor_pos
	if c.line_active:
		var v := c.line_end - c.line_start
		match c.line_shape_mode if special != "tape" else "line":
			"line", "arrow": text = "%s   %s" % [length_text(v.length()), _angle_text(v)]
			"circle": text = "%s × %s" % [length_text(absf(v.x)), length_text(absf(v.y))]
			_: text = "%s × %s" % [length_text(absf(v.x)), length_text(absf(v.y))]
	elif s.points.size() > 1:
		if _lock.has("dir"):
			var v := s.last_point() - s.points[0]
			text = "%s   %s" % [length_text(v.length()), _angle_text(v)]
		else:
			if _len_n > s.points.size():
				_len_n = 0
				_len = 0.0
			for i in range(maxi(1, _len_n), s.points.size()):
				_len += s.points[i].distance_to(s.points[i - 1])
			_len_n = s.points.size()
			text = length_text(_len)
			if _lock.has("mid"):
				# How much of the circle it is.
				text += "   %d°" % roundi(rad_to_deg(_len / maxf(float(_lock["r"]), 0.01)))
	if text != "":
		_tag(o, f, at + Vector2(18, -26), text)


var _len := 0.0
var _len_n := 0


func _tag(o: CanvasItem, f: Font, at: Vector2, text: String) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0
	at = at.clamp(Vector2(4, 4), (c.view_px - Vector2(w + 4, 28)).max(Vector2(4, 4)))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.12, 0.16, 0.85)
	sb.set_corner_radius_all(UiIcons.soft(6))
	o.draw_style_box(sb, Rect2(at, Vector2(w, 24)))
	o.draw_string(f, at + Vector2(8, 17), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


# ---------------------------------------------------------------- Drawing

func draw(o: CanvasItem) -> void:
	var f := c.get_theme_default_font()
	if f == null:
		f = ThemeDB.fallback_font
	if shown():
		place()
	if int(value("guide")) != 0:
		_draw_guides(o)
	if int(value("sym")) != 0:
		_draw_symmetry(o)
	if tools.any():
		tools.draw(o, f)
	if special == "gauge":
		_draw_gauge(o, f)
	if (value("measure") or _lock.has("tool")) and c.live != null and special != "laser":
		_measure(o, f)
	_draw_lasers(o)
	if special == "pick" and _pick_at != Vector2.INF:
		_draw_pick(o)
	if special == "spot":
		_draw_spot(o)


func _grip(o: CanvasItem, at: Vector2, col: Color) -> void:
	o.draw_circle(at, 9.0, Color(1, 1, 1, 0.95), true, -1.0, true)
	o.draw_circle(at, 9.0, col, false, 2.5, true)


func _draw_symmetry(o: CanvasItem) -> void:
	var acc := c._get_sel_accent(0.75)
	var m := c.to_screen(sym_at)
	var far := c.view_px.length() * 1.5
	var a := deg_to_rad(sym_deg)
	var rays: Array[float] = []
	match int(value("sym")):
		1: rays = [a, a + PI]
		2: rays = [a + PI * 0.5, a - PI * 0.5]
		3: rays = [a, a + PI, a + PI * 0.5, a - PI * 0.5]
		4:
			var n := int(value("sym_n"))
			for k in n:
				rays.append(a + TAU * k / n)
	for r in rays:
		var d := Vector2.from_angle(r)
		var end := _clip_ray(m, d, far)
		if end[1] > end[0]:
			o.draw_dashed_line(m + d * end[0], m + d * end[1], Color(acc, 0.5), 1.4, 9.0, true, true)
	_grip(o, m, acc)
	_grip(o, m + Vector2.from_angle(a) * -90.0, Color(acc, 0.6))


# The part of a ray that is on the screen: from and to.
func _clip_ray(m: Vector2, d: Vector2, far: float) -> Array:
	var t0 := 0.0
	var t1 := far + m.length()
	for e: Array in [[-d.x, m.x + 20.0], [d.x, c.view_px.x + 20.0 - m.x], [-d.y, m.y + 20.0], [d.y, c.view_px.y + 20.0 - m.y]]:
		if absf(e[0]) < 0.00001:
			if e[1] < 0.0:
				return [0.0, -1.0]
		elif e[0] < 0.0:
			t0 = maxf(t0, e[1] / e[0])
		else:
			t1 = minf(t1, e[1] / e[0])
	return [t0, t1]


func _draw_guides(o: CanvasItem) -> void:
	var al := float(value("guide_alpha"))
	var g := int(value("guide"))
	var base := Color(0.35, 0.6, 0.95, al) if not c.dark_mode else Color(0.5, 0.72, 1.0, al)
	var step := float(value("guide_step")) * c.zoom
	while step < 22.0:
		step *= 2.0
	var hues := [Color(0.92, 0.3, 0.3, al), Color(0.25, 0.5, 0.95, al), Color(0.2, 0.68, 0.38, al)]
	match g:
		1, 2:
			var turns := [deg_to_rad(guide_deg), deg_to_rad(guide_deg + 90.0)] if g == 1 else [PI * 0.5, PI / 6.0, -PI / 6.0]
			var zero := c.to_screen(Vector2.ZERO)
			for k in turns.size():
				var lines := PackedVector2Array()
				var d := Vector2.from_angle(turns[k])
				var n := d.orthogonal()
				var gap := step if g == 1 else step * 0.8660254
				var mid := c.view_px * 0.5
				var half := c.view_px.length() * 0.5
				var at := fposmod((zero - mid).dot(n), gap) - ceilf(half / gap) * gap
				while at < half:
					lines.append(mid + n * at - d * half)
					lines.append(mid + n * at + d * half)
					at += gap
				o.draw_multiline(lines, base if g == 2 or k == 0 else Color(base, al * 0.45), 1.0, true)
			if g == 1:
				_grip(o, c.view_px * 0.5 + Vector2.from_angle(turns[0]) * 120.0, Color(base, 0.9))
		3, 4, 5:
			for k in spots.size():
				var m := c.to_screen(spots[k])
				var lines := PackedVector2Array()
				for i in 48:
					var d := Vector2.from_angle(TAU * i / 48.0)
					var e := _clip_ray(m, d, c.view_px.length() * 2.0)
					if e[1] > e[0]:
						lines.append(m + d * e[0])
						lines.append(m + d * e[1])
				if not lines.is_empty():
					o.draw_multiline(lines, Color(hues[k], al * 0.7), 1.0, true)
			var h := c.to_screen(spots[0])
			var h2 := c.to_screen(spots[1]) if spots.size() > 1 else h + Vector2(100, 0)
			var dir := (h2 - h).normalized()
			o.draw_line(h - dir * 9999.0, h + dir * 9999.0, Color(0.5, 0.52, 0.56, minf(1.0, al * 1.6)), 1.6, true)
			for k in spots.size():
				_grip(o, _reach(c.to_screen(spots[k])), Color(hues[k], 0.95))
		6:
			var m := c.to_screen(spots[0])
			var r := step
			var most := c.view_px.length() + maxf(0.0, m.distance_to(c.view_px * 0.5))
			var n := 0
			while r < most and n < 90:
				o.draw_arc(m, r, 0.0, TAU, clampi(int(r * 0.4), 24, 180), base, 1.0, true)
				r += step
				n += 1
			var lines := PackedVector2Array()
			for i in 12:
				lines.append(m)
				lines.append(m + Vector2.from_angle(TAU * i / 12.0) * most)
			o.draw_multiline(lines, Color(base, al * 0.5), 1.0, true)
			_grip(o, _reach(m), Color(base, 0.95))
		7, 8:
			var from := c.to_screen(spots[0])
			var to := c.to_screen(spots[1])
			var r := Rect2(from, to - from).abs()
			var strong := Color(base, minf(1.0, al * 1.8))
			o.draw_rect(r, strong, false, 1.4, true)
			var lines := PackedVector2Array()
			if g == 7:
				for f: float in [1.0 / 3.0, 2.0 / 3.0]:
					lines.append_array([r.position + Vector2(r.size.x * f, 0), r.position + Vector2(r.size.x * f, r.size.y), r.position + Vector2(0, r.size.y * f), r.position + Vector2(r.size.x, r.size.y * f)])
				o.draw_multiline(lines, strong, 1.2, true)
				o.draw_multiline(PackedVector2Array([r.position, r.end, r.position + Vector2(r.size.x, 0), r.position + Vector2(0, r.size.y)]), Color(base, al * 0.5), 1.0, true)
			else:
				_draw_spiral(o, r, to.x < from.x, to.y < from.y, strong, Color(base, al * 0.7))
			for k in 2:
				_grip(o, _reach(c.to_screen(spots[k])), Color(base, 0.95))
		9:
			# Lines for practice: base line, height of small letters, of tall ones and below.
			var gap := float(value("guide_step")) * c.zoom
			while gap < 9.0:
				gap *= 2.0
			var zero := c.to_screen(spots[0])
			var y := fposmod(zero.y, gap * 4.0) - gap * 4.0
			var thin := PackedVector2Array()
			var bold := PackedVector2Array()
			while y < c.view_px.y:
				bold.append_array([Vector2(0, y), Vector2(c.view_px.x, y)])
				for up: float in [1.0, 2.0, -1.0]:
					thin.append_array([Vector2(0, y - gap * up), Vector2(c.view_px.x, y - gap * up)])
				y += gap * 4.0
			o.draw_multiline(thin, Color(base, al * 0.55), 1.0, true)
			o.draw_multiline(bold, Color(base, minf(1.0, al * 1.6)), 1.4, true)
			var d := Vector2.from_angle(-deg_to_rad(float(value("guide_slant"))))
			var every := gap * 1.5 / maxf(absf(d.y), 0.2)
			var x := fposmod(zero.x - zero.y * d.x / d.y, every) - every * ceilf(c.view_px.y * absf(d.x / d.y) / every + 1.0)
			var slants := PackedVector2Array()
			while x < c.view_px.x + c.view_px.y:
				slants.append_array([Vector2(x, 0), Vector2(x + c.view_px.y * d.x / d.y, c.view_px.y)])
				x += every
			o.draw_multiline(slants, Color(base, al * 0.4), 1.0, true)
			_grip(o, _reach(zero), Color(base, 0.95))
	if _lock.has("dir") and c.live != null:
		var p := c.to_screen(_lock["from"])
		var d: Vector2 = _lock["dir"]
		o.draw_line(p - d * 9999.0, p + d * 9999.0, Color(base, 0.55), 1.2, true)


# The golden spiral in a frame, from its big end on.
func _draw_spiral(o: CanvasItem, r: Rect2, flip_x: bool, flip_y: bool, strong: Color, weak: Color) -> void:
	const PHI := 1.6180339887
	var box := Rect2(0, 0, PHI, 1.0)
	var line := PackedVector2Array()
	var cuts := PackedVector2Array()
	for i in 9:
		var s := minf(box.size.x, box.size.y)
		var mid := Vector2.ZERO
		var a0 := 0.0
		match i % 4:
			0:
				mid = box.position + Vector2(s, s)
				a0 = PI
				box = Rect2(box.position + Vector2(s, 0), box.size - Vector2(s, 0))
				cuts.append_array([box.position, box.position + Vector2(0, box.size.y)])
			1:
				mid = box.position + Vector2(0, s)
				a0 = -PI * 0.5
				box = Rect2(box.position + Vector2(0, s), box.size - Vector2(0, s))
				cuts.append_array([box.position, box.position + Vector2(box.size.x, 0)])
			2:
				mid = box.position + Vector2(box.size.x - s, 0)
				a0 = 0.0
				box = Rect2(box.position, box.size - Vector2(s, 0))
				cuts.append_array([box.position + Vector2(box.size.x, 0), box.end])
			3:
				mid = box.position + Vector2(s, box.size.y - s)
				a0 = PI * 0.5
				box = Rect2(box.position, box.size - Vector2(0, s))
				cuts.append_array([box.position + Vector2(0, box.size.y), box.end])
		for k in 17:
			line.append(mid + Vector2.from_angle(a0 + PI * 0.5 * k / 16.0) * s)
	var fit := func(p: Vector2) -> Vector2:
		var q := Vector2(p.x / PHI, p.y)
		return r.position + Vector2(1.0 - q.x if flip_x else q.x, 1.0 - q.y if flip_y else q.y) * r.size
	o.draw_polyline(PackedVector2Array(Array(line).map(fit)), strong, 1.8, true)
	o.draw_multiline(PackedVector2Array(Array(cuts).map(fit)), weak, 1.0, true)


# A handle that is off the screen waits at its edge.
func _reach(p: Vector2) -> Vector2:
	return p.clamp(Vector2(16, 16), c.view_px - Vector2(16, 16))


# ---------------------------------------------------------------- Handles

func _handles() -> Array:
	var out := []
	if tools.any():
		out.append_array(tools.handles())
	if special == "gauge":
		for k in gauges.size():
			out.append(["gauge%d_0" % k, c.to_screen(gauges[k][0])])
			out.append(["gauge%d_1" % k, c.to_screen(gauges[k][1])])
	if int(value("sym")) != 0:
		out.append(["sym", c.to_screen(sym_at)])
		out.append(["sym_turn", c.to_screen(sym_at) - Vector2.from_angle(deg_to_rad(sym_deg)) * 90.0])
	match int(value("guide")):
		1: out.append(["guide_turn", c.view_px * 0.5 + Vector2.from_angle(deg_to_rad(guide_deg)) * 120.0])
		3, 4, 5, 6, 7, 8, 9:
			for k in spots.size():
				out.append(["spot%d" % k, _reach(c.to_screen(spots[k]))])
	return out


func _grab(p: Vector2, near: float, body: bool) -> bool:
	if not (shown() or special == "gauge") or c.live != null or c.line_active or c.lasso_active:
		return false
	place()
	_press_at = p
	_moved = false
	# The closest one counts, buttons need to be hit well.
	var best := near
	for h: Array in _handles():
		var d := p.distance_to(h[1])
		if d < minf(best, 20.0 if _is_button(h[0]) else near):
			best = d
			_held = h[0]
			_held_off = h[1] - p
	if best < near:
		return true
	if body:
		var k := tools.body_at(p)
		if k != "":
			_held = k
			_held_off = c.to_screen(tools.at[k]) - p
			return true
	return false


static func _is_button(what: String) -> bool:
	return what.ends_with("_off") or what.ends_with("_more") or what.ends_with("_draw")


# The finger or pen was lifted without having moved.
func _tap() -> void:
	var k := _held.get_slice("_", 0)
	match _held.get_slice("_", 1) if "_" in _held else "":
		"off": c.gesture_requested.emit("tool:" + k, _press_at)
		"more": c.gesture_requested.emit("set:" + k, _press_at)
		"draw": draw_whole(k)
		"": if tools.tapped(_press_at): c.overlay.queue_redraw()


func _let_go() -> void:
	var was := _held
	if not _moved and _held != "":
		_tap()
	_held = ""
	if was.begins_with("gauge"):
		_gauge_end()


## Draws the whole circle, ellipse or curve with the pen.
func draw_whole(k: String) -> void:
	var pts := tools.whole(k)
	if pts.size() < 2 or c._is_highlighter_tool():
		return
	var s := Stroke.new()
	s.color = c._safe_color(c.color_index)
	s.points = pts
	s.widths.resize(pts.size())
	s.widths.fill(c.brush_size)
	if not c.pen_look.is_empty() and Brush.value(c.pen_look, "pick") <= 0.0:
		s.look = Brush.for_stroke(c.pen_look, func(_what: String) -> float: return 0.5).duplicate(true)
		s.look_seed = randi() & 1023
		s.look_full = c.brush_size
	s.finalize()
	var list: Array[Stroke] = [s]
	c.add_items(list, [])


var _press_at := Vector2.ZERO
var _moved := false


func _move(p: Vector2) -> void:
	if not _moved and p.distance_to(_press_at) < 7.0:
		return
	_moved = true
	if _is_button(_held):
		return
	p += _held_off
	match _held:
		"sym": sym_at = c.to_world(p)
		"sym_turn": sym_deg = _snap_deg(rad_to_deg((c.to_screen(sym_at) - p).angle()))
		"guide_turn": guide_deg = _snap_deg(rad_to_deg((p - c.view_px * 0.5).angle()))
		_:
			if _held.begins_with("spot"):
				spots[int(_held.trim_prefix("spot"))] = c.to_world(p)
			elif _held.begins_with("gauge"):
				gauges[int(_held.get_slice("_", 0).trim_prefix("gauge"))][int(_held.get_slice("_", 1))] = c.to_world(p)
			else:
				tools.move(_held, p)
	c.overlay.queue_redraw()


# Every 15 degrees it holds on for a moment.
static func _snap_deg(d: float) -> float:
	var near := snappedf(d, 15.0)
	return near if absf(d - near) < 2.0 else snappedf(d, 0.1)


func _is_pen(p: Vector2) -> bool:
	if IOSBridge.is_available():
		return IOSBridge.is_pencil_touch_near(c.glass_global(p), c.get_viewport_rect().size)
	return Time.get_ticks_msec() - c._android_stylus_hover_msec < 350 and p.distance_to(c._android_stylus_hover_pos) < 72.0


## True if the event was meant for something here.
func input(ev: InputEvent) -> bool:
	if special == "pick" and _pick_input(ev):
		return true
	if special == "spot" and _spot_input(ev):
		return true
	if not shown() and special != "gauge" and _held == "":
		return false
	if ev is InputEventScreenTouch:
		if ev.pressed and not ev.is_canceled():
			if _held != "" and _touch != -1:
				if not _is_pen(ev.position) and tools.at.has(_held.get_slice("_", 0)) and not _is_button(_held):
					# A second finger turns it.
					_touches[ev.index] = ev.position
					_moved = true
					return true
				return false
			if c.active_touches.is_empty() and _grab(ev.position, 26.0, not _is_pen(ev.position)):
				_touch = ev.index
				_touches = {ev.index: ev.position}
				return true
			return special == "gauge" and _gauge_touch(ev)
		if not _touches.has(ev.index):
			return false
		_touches.erase(ev.index)
		if _touches.is_empty() or ev.index == _touch:
			_let_go()
			_touch = -1
			_touches = {}
		elif tools.at.has(_held):
			_held_off = c.to_screen(tools.at[_held]) - (_touches.values()[0] as Vector2)
		return true
	if ev is InputEventScreenDrag:
		if not _touches.has(ev.index):
			return false
		if _touches.size() >= 2:
			var ids: Array = _touches.keys()
			var a: Vector2 = _touches[ids[0]]
			var b: Vector2 = _touches[ids[1]]
			_touches[ev.index] = ev.position
			var a2: Vector2 = _touches[ids[0]]
			var b2: Vector2 = _touches[ids[1]]
			var mid := (a + b) * 0.5
			var turn := (b2 - a2).angle() - (b - a).angle()
			var k := _held.get_slice("_", 0)
			_held = k
			tools.deg[k] = fposmod(float(tools.deg[k]) + rad_to_deg(turn), 360.0)
			var was: Vector2 = tools.at[k]
			tools.at[k] = c.to_world((a2 + b2) * 0.5 + (c.to_screen(was) - mid).rotated(turn))
			for i in tools.bend.size() if k == "curve" else 0:
				tools.bend[i] = tools.at[k] + (tools.bend[i] - was).rotated(turn)
			_held_off = c.to_screen(tools.at[k]) - ev.position
			c.overlay.queue_redraw()
		else:
			_touches[ev.index] = ev.position
			_move(ev.position)
		return true
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			return not c.space_down and (_grab(ev.position, 15.0, Time.get_ticks_msec() - c.last_pen_time_msec > 400) or (special == "gauge" and _gauge_begin(ev.position)))
		if _held != "" and _touch == -1:
			_let_go()
			return true
	if ev is InputEventMouseMotion and _held != "":
		if _touch == -1:
			_move(ev.position)
		return true
	return false


# ---------------------------------------------------------------- Laser, tape, color picker

func use(what: String) -> void:
	if special == what:
		what = ""
	var was := special
	special = ""
	if was == "":
		tool_before = c.current_tool
	match what:
		"laser": c._set_tool(InkCanvas.Tool.PEN)
		"tape": c._set_tool(InkCanvas.Tool.LINE)
		"gauge", "spot":
			c._cancel_live_drawing()
			c._clear_selection()
			gauges = []
			_spot_at = c.view_px * 0.5
		"pick":
			c._cancel_live_drawing()
			c._clear_selection()
		"":
			if tool_before >= 0:
				c._set_tool(tool_before as InkCanvas.Tool)
	special = what
	PageEffects.pause(what == "pick")
	_pick_at = Vector2.INF
	_pick_img = null
	c.overlay.queue_redraw()
	c.tool_changed.emit()


func dress_laser(s: Stroke) -> void:
	s.color = Color.html(value("laser_color"))
	s.color2 = Color.WHITE
	s.fill_alpha = 0.0
	s.is_dashed = false
	s.clear_tones()
	s.sense = {}
	s.look = {"core": 0.4}
	s.look_full = float(value("laser_size")) / c.zoom


func keep_laser(s: Stroke) -> void:
	lasers.append(s)
	_laser_end = Time.get_ticks_msec() + int(float(value("laser_secs")) * 1000.0)
	if not _laser_run:
		_laser_run = true
		_fade()


func _fade() -> void:
	while not lasers.is_empty() and is_instance_valid(c) and c.is_inside_tree():
		if special == "laser" and c.live != null:
			_laser_end = Time.get_ticks_msec() + int(float(value("laser_secs")) * 1000.0)
		var left := _laser_end - Time.get_ticks_msec()
		if left < -350:
			lasers.clear()
		if left < 60:
			c.overlay.queue_redraw()
			await c.get_tree().process_frame
		else:
			await c.get_tree().create_timer(left / 1000.0).timeout
	_laser_run = false


func _draw_lasers(o: CanvasItem) -> void:
	if lasers.is_empty():
		return
	var a := clampf(1.0 + (_laser_end - Time.get_ticks_msec()) / 350.0, 0.0, 1.0)
	o.draw_set_transform(-c.origin * c.zoom, 0.0, Vector2(c.zoom, c.zoom))
	for s: Stroke in lasers:
		s.ensure_mesh()
		if s.mesh != null and s.mesh.get_surface_count() > 0:
			o.draw_mesh(s.mesh, null, Transform2D.IDENTITY, Color(s.color, a))
		for em in s.extra_color_meshes:
			o.draw_mesh(em["mesh"], null, Transform2D.IDENTITY, Color(em["color"], a))
	o.draw_set_transform(Vector2.ZERO)


func dress_tape(s: Stroke) -> void:
	s.color = Color.html(value("tape_color"))
	s.color2 = s.color
	s.fill_alpha = 0.0
	s.is_dashed = false
	s.look = Brush.TAPE_ON
	s.look_seed = 7
	s.look_k = 1.0


static func is_tape(s: Stroke) -> bool:
	return s.look.has("tape")


## The look of tape that is turned over. Keeps how well the answer below is known, see practice.gd.
static func turned(s: Stroke, covers: bool, box := -1, due := -1) -> Dictionary:
	var l: Dictionary = (Brush.TAPE_ON if covers else Brush.TAPE_OFF).duplicate()
	var b := box if box >= 0 else int(s.look.get("box", 0))
	var d := due if due >= 0 else int(s.look.get("due", 0))
	if b > 0:
		l["box"] = b
	if d > 0:
		l["due"] = d
	return l


func tape_at(p: Vector2) -> Stroke:
	for i in range(c.strokes.size() - 1, -1, -1):
		var s: Stroke = c.strokes[i]
		if is_tape(s) and s.points.size() > 1 and s.bounds.grow(4.0).has_point(p):
			if Geometry2D.get_closest_point_to_segment(p, s.points[0], s.points[s.points.size() - 1]).distance_to(p) <= s.widths[0] * 0.5 + 3.0 / c.zoom:
				return s
	return null


## A tap on tape. Returns whether there was one.
func flip_tape(p: Vector2) -> bool:
	var s := tape_at(p)
	if s != null:
		set_tapes([s], null)
	return s != null


func tapes() -> Array:
	return c.strokes.filter(is_tape)


## Covers or uncovers tapes. on: true, false, or null for the other way round.
func set_tapes(list: Array, on: Variant) -> void:
	var change := []
	for s: Stroke in list:
		var covers := int(s.look["tape"]) == 1
		var want: bool = not covers if on == null else on
		if want != covers:
			change.append([s, s.look, turned(s, want)])
	c.change_looks(change)


# ---- Picking a color: hold and move until the right color shows, then let go.

func _pick_input(ev: InputEvent) -> bool:
	var p := Vector2.INF
	if ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		if _pick_img != null:
			_pick_at = ev.position
			c.overlay.queue_redraw()
		return ev is InputEventScreenDrag or _pick_img != null or not c.panning
	if ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		p = ev.position
		if ev.pressed:
			_pick_img = c.get_viewport().get_texture().get_image()
			_pick_at = p
			c.overlay.queue_redraw()
		elif _pick_img != null:
			_pick_at = p
			var col := picked()
			_pick_img = null
			c.color_picked.emit(col)
			use("")
		return true
	return false


func picked() -> Color:
	# Ink has its own color, which in dark mode is not the one on the screen.
	var s := c.stroke_at(c.to_world(_pick_at))
	if s != null:
		return Color(s.color, 1.0)
	if _pick_img == null:
		return Color.BLACK
	var k := Vector2(_pick_img.get_size()) / c.get_viewport_rect().size
	var q := Vector2i((c.glass_global(_pick_at) * k).clamp(Vector2.ZERO, Vector2(_pick_img.get_size()) - Vector2.ONE))
	var col := Color(_pick_img.get_pixelv(q), 1.0)
	return InkCanvas.dark_unadapt_color(col) if c.dark_mode else col


func _draw_pick(o: CanvasItem) -> void:
	var m := _pick_at + Vector2(0, -74)
	if m.y < 50.0:
		m.y = _pick_at.y + 74.0
	o.draw_circle(m, 38.0, Color(0, 0, 0, 0.25), true, -1.0, true)
	o.draw_circle(m, 35.0, Color.WHITE, true, -1.0, true)
	o.draw_circle(m, 31.0, picked(), true, -1.0, true)
	o.draw_circle(_pick_at, 6.0, Color.WHITE, false, 3.0, true)
	o.draw_circle(_pick_at, 6.0, Color.BLACK, false, 1.2, true)


# ---------------------------------------------------------------- Measuring

var gauges: Array = []                   # [from, to] on the page
var gauge_text := ""                     # what was found out about a tapped line


func _gauge_begin(p: Vector2) -> bool:
	gauge_text = ""
	var w := c.to_world(p)
	gauges.append([w, w])
	if gauges.size() > 6:
		gauges.remove_at(0)
	_held = "gauge%d_1" % (gauges.size() - 1)
	_held_off = Vector2.ZERO
	_press_at = p
	_moved = false
	c.overlay.queue_redraw()
	return true


# Fingers move the page as always, unless they are what one draws with.
func _gauge_touch(ev: InputEventScreenTouch) -> bool:
	if not c.active_touches.is_empty() or not (c.finger_draw_mode or _is_pen(ev.position)):
		return false
	_touch = ev.index
	_touches = {ev.index: ev.position}
	return _gauge_begin(ev.position)


# A tap asks for the length of what lies there.
func _gauge_end() -> void:
	if gauges.is_empty() or c.to_screen(gauges[-1][0]).distance_to(c.to_screen(gauges[-1][1])) >= 6.0:
		c.gesture_requested.emit("gauged", Vector2.ZERO)
		return
	var p: Vector2 = gauges.pop_back()[0]
	var s := c.stroke_at(p)
	if s != null and s.points.size() > 1:
		var way := 0.0
		for i in range(1, s.points.size()):
			way += s.points[i].distance_to(s.points[i - 1])
		gauge_text = "Length  " + length_text(way)
		if s.points[0].distance_to(s.points[-1]) < maxf(way * 0.08, 6.0):
			var sum := 0.0
			for i in s.points.size():
				sum += s.points[i].cross(s.points[(i + 1) % s.points.size()])
			gauge_text += "\nArea  " + area_text(absf(sum) * 0.5)
		gauge_text += "\n%s × %s" % [length_text(s.bounds.size.x), length_text(s.bounds.size.y)]
		_gauge_text_at = p
	c.gesture_requested.emit("gauged", Vector2.ZERO)
	c.overlay.queue_redraw()


var _gauge_text_at := Vector2.ZERO


func area_text(world: float) -> String:
	var u := scale_of_unit()
	var v := world / pow(float(u[0]), 2.0) * pow(float(value("unit_size")), 2.0)
	return ("%.2f" % v if v < 100.0 else "%.1f" % v) + (" " + str(u[1]) + "²" if u[1] != "" else "")


## Length, angle, across and down of the last measurement, and the angle to the one before if they meet.
func gauge_lines() -> Array:
	if gauges.is_empty():
		return []
	var v: Vector2 = gauges[-1][1] - gauges[-1][0]
	var out := [["Length", length_text(v.length())], ["Angle", _angle_text(v)], ["Across", length_text(absf(v.x))], ["Down", length_text(absf(v.y))]]
	var sum := 0.0
	for g: Array in gauges:
		sum += (g[0] as Vector2).distance_to(g[1])
	if gauges.size() > 1:
		out.append(["All %d Together" % gauges.size(), length_text(sum)])
	return out


## Makes one unit as big as it has to be for the last measurement to be this long.
func set_scale(length: float) -> void:
	if gauges.is_empty() or length <= 0.0:
		return
	var way := (gauges[-1][0] as Vector2).distance_to(gauges[-1][1])
	if way > 0.01:
		set_value("unit_size", length / (way / float(scale_of_unit()[0])))
		c.overlay.queue_redraw()


## Puts the measurements on the page as lines with their length.
func gauges_to_page() -> void:
	var list: Array[Stroke] = []
	var words: Array[NoteText] = []
	var col := c._safe_color(c.color_index)
	for g: Array in gauges:
		var a: Vector2 = g[0]
		var b: Vector2 = g[1]
		var n := (b - a).normalized().orthogonal() * 7.0 / c.zoom
		var w := 1.6 / c.zoom
		for e: Array in [[a, b], [a - n, a + n], [b - n, b + n]]:
			var s := Stroke.new()
			s.color = col
			s.points = PackedVector2Array(e)
			s.widths = PackedFloat32Array([w, w])
			s.finalize()
			list.append(s)
		var t := NoteText.create(Vector2.ZERO, length_text(a.distance_to(b)), 14.0 / c.zoom, col)
		t.position = (a + b) * 0.5 - n.normalized() * (12.0 / c.zoom) * (1.0 if n.y > 0.0 or (n.y == 0.0 and n.x > 0.0) else -1.0) - t.size * 0.5
		t.recalculate_size()
		words.append(t)
	if not list.is_empty():
		c.add_items(list, words)
		gauges = []
		c.overlay.queue_redraw()


func _draw_gauge(o: CanvasItem, f: Font) -> void:
	var acc := c._get_sel_accent(0.95)
	for k in gauges.size():
		var a := c.to_screen(gauges[k][0])
		var b := c.to_screen(gauges[k][1])
		var v := b - a
		var last := k == gauges.size() - 1
		if last and absf(v.x) > 24.0 and absf(v.y) > 24.0:
			o.draw_dashed_line(a, Vector2(b.x, a.y), Color(acc, 0.45), 1.2, 6.0, true, true)
			o.draw_dashed_line(Vector2(b.x, a.y), b, Color(acc, 0.45), 1.2, 6.0, true, true)
		o.draw_line(a, b, acc, 2.0, true)
		var n := v.normalized().orthogonal() * 8.0
		for e: Vector2 in [a, b]:
			o.draw_line(e - n, e + n, acc, 2.0, true)
		if last:
			_grip(o, a, acc)
			_grip(o, b, acc)
		_tag(o, f, (a + b) * 0.5 + Vector2(12, -34), length_text((gauges[k][1] - gauges[k][0]).length()) + ("   " + _angle_text(v) if last else ""))
	if gauge_text != "":
		var at := c.to_screen(_gauge_text_at) + Vector2(14, -30)
		for t in gauge_text.split("\n"):
			_tag(o, f, at, t)
			at.y += 26.0


# ---------------------------------------------------------------- Spotlight

var _spot_at := Vector2.ZERO
var _spot_touch := -1


func _spot_input(ev: InputEvent) -> bool:
	if ev is InputEventMouseMotion:
		if c.panning:
			return false
		_spot_at = ev.position
		c.overlay.queue_redraw()
		return true
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not c.space_down:
		_spot_at = ev.position
		c.overlay.queue_redraw()
		return true
	if ev is InputEventScreenTouch:
		if ev.pressed:
			# From inside, a finger moves the light. From outside, it moves the page.
			var near: bool = ev.position.distance_to(_spot_at) < float(value("spot_size")) if int(value("spot_kind")) == 0 else absf(ev.position.y - _spot_at.y) < float(value("spot_size")) * 0.5
			if c.active_touches.is_empty() and _spot_touch == -1 and (near or c.finger_draw_mode or _is_pen(ev.position)):
				_spot_touch = ev.index
				_spot_from = _spot_at - ev.position if near and not _is_pen(ev.position) else Vector2.ZERO
				_spot_at = ev.position + _spot_from
				c.overlay.queue_redraw()
				return true
			return false
		if ev.index == _spot_touch:
			_spot_touch = -1
			return true
		return false
	if ev is InputEventScreenDrag and ev.index == _spot_touch:
		_spot_at = ev.position + _spot_from
		c.overlay.queue_redraw()
		return true
	return false


var _spot_from := Vector2.ZERO


func _draw_spot(o: CanvasItem) -> void:
	var dark := Color(0, 0, 0, float(value("spot_dark")))
	var r := float(value("spot_size"))
	if int(value("spot_kind")) == 1:
		o.draw_rect(Rect2(0, 0, c.view_px.x, maxf(0.0, _spot_at.y - r * 0.5)), dark)
		o.draw_rect(Rect2(0, _spot_at.y + r * 0.5, c.view_px.x, maxf(0.0, c.view_px.y - _spot_at.y - r * 0.5)), dark)
		return
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var far := c.view_px.length() + r
	const N := 72
	for i in N:
		var d := Vector2.from_angle(TAU * i / N)
		pts.append_array([_spot_at + d * (r - 5.0), _spot_at + d * (r + 5.0), _spot_at + d * far * 1.1])
		cols.append_array([Color(dark, 0.0), dark, dark])
		var j := (i + 1) % N
		for k in 2:
			idx.append_array([i * 3 + k, i * 3 + k + 1, j * 3 + k, j * 3 + k, i * 3 + k + 1, j * 3 + k + 1])
	RenderingServer.canvas_item_add_triangle_array(o.get_canvas_item(), idx, pts, cols)
