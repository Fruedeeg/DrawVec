extends RefCounted
## Helpers that lie over a page: symmetry, a ruler, guides to draw along, and lengths and angles while
## drawing. Also the laser pointer, tape and picking a color from the page. One per page; what is
## switched on is the same for all of them.

const Brush := preload("res://ink_brush.gd")

const DEFAULTS := {
	"sym": 0, "sym_n": 6, "sym_mirror": true,
	"ruler": false, "ruler_len": 640.0,
	"guide": 0, "guide_snap": true, "guide_alpha": 0.35, "guide_step": 48.0,
	"measure": false, "unit": 0, "unit_size": 1.0,
	"laser_color": "ff2d2d", "laser_size": 5.0, "laser_secs": 1.5,
	"tape_color": "f6b26b", "tape_size": 28.0,
}
const SYM_NAMES := ["Off", "Left and Right", "Up and Down", "Both", "Circle"]
const GUIDE_NAMES := ["Off", "Parallel", "Isometric", "1 Point", "2 Points", "3 Points", "Circles"]
const UNITS := ["Squares", "cm", "mm", "in", "pt"]
const RULER_H := 74.0                    # on the screen

static var cfg := DEFAULTS.duplicate()

var c: InkCanvas
var special := ""                        # "laser", "tape" or "pick"
var tool_before := -1
var sym_at := Vector2.INF
var sym_deg := 90.0
var ruler_at := Vector2.ZERO
var ruler_deg := 0.0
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


func shown() -> bool:
	return int(value("sym")) != 0 or bool(value("ruler")) or int(value("guide")) != 0


## Puts everything that has no place yet into the middle of what one sees.
func place(again := false) -> void:
	var mid := c.to_world(c.size * 0.5)
	if again or sym_at == Vector2.INF:
		sym_at = mid
		sym_deg = 90.0
		ruler_at = c.to_world(c.size * Vector2(0.5, 0.62))
		ruler_deg = 0.0
		guide_deg = 0.0
		spots = []
	var w := c.size.x / c.zoom
	if spots.is_empty() or _spots_for != int(value("guide")):
		_spots_for = int(value("guide"))
		match _spots_for:
			4: spots = [mid + Vector2(-w * 0.42, -w * 0.08), mid + Vector2(w * 0.42, -w * 0.08)]
			5: spots = [mid + Vector2(-w * 0.42, -w * 0.16), mid + Vector2(w * 0.42, -w * 0.16), mid + Vector2(0, w * 0.27)]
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
	if value("ruler") and not c._is_standard_erasing():
		var d := Vector2.from_angle(deg_to_rad(ruler_deg))
		var n := d.orthogonal()
		var q := p - c.to_screen(ruler_at)
		var across := q.dot(n)
		if absf(q.dot(d)) < float(value("ruler_len")) * 0.5 + 16.0 and absf(across) < RULER_H * 0.5 + 24.0:
			var edge := (1.0 if across >= 0.0 else -1.0) * (RULER_H * 0.5 + c.brush_size * c.zoom * 0.5)
			_lock = {"from": c.to_world(c.to_screen(ruler_at) + n * edge), "dir": d}
			return along(p)
	if int(value("guide")) != 0 and value("guide_snap"):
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
	if text != "":
		_tag(o, f, at + Vector2(18, -26), text)


var _len := 0.0
var _len_n := 0


func _tag(o: CanvasItem, f: Font, at: Vector2, text: String) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 16.0
	at = at.clamp(Vector2(4, 4), (c.size - Vector2(w + 4, 28)).max(Vector2(4, 4)))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.12, 0.16, 0.85)
	sb.set_corner_radius_all(6)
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
	if value("ruler"):
		_draw_ruler(o, f)
	if value("measure") and c.live != null and special != "laser":
		_measure(o, f)
	_draw_lasers(o)
	if special == "pick" and _pick_at != Vector2.INF:
		_draw_pick(o)


func _grip(o: CanvasItem, at: Vector2, col: Color) -> void:
	o.draw_circle(at, 9.0, Color(1, 1, 1, 0.95), true, -1.0, true)
	o.draw_circle(at, 9.0, col, false, 2.5, true)


func _draw_symmetry(o: CanvasItem) -> void:
	var acc := c._get_sel_accent(0.75)
	var m := c.to_screen(sym_at)
	var far := c.size.length() * 1.5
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
	for e: Array in [[-d.x, m.x + 20.0], [d.x, c.size.x + 20.0 - m.x], [-d.y, m.y + 20.0], [d.y, c.size.y + 20.0 - m.y]]:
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
				var mid := c.size * 0.5
				var half := c.size.length() * 0.5
				var at := fposmod((zero - mid).dot(n), gap) - ceilf(half / gap) * gap
				while at < half:
					lines.append(mid + n * at - d * half)
					lines.append(mid + n * at + d * half)
					at += gap
				o.draw_multiline(lines, base if g == 2 or k == 0 else Color(base, al * 0.45), 1.0, true)
			if g == 1:
				_grip(o, c.size * 0.5 + Vector2.from_angle(turns[0]) * 120.0, Color(base, 0.9))
		3, 4, 5:
			for k in spots.size():
				var m := c.to_screen(spots[k])
				var lines := PackedVector2Array()
				for i in 48:
					var d := Vector2.from_angle(TAU * i / 48.0)
					var e := _clip_ray(m, d, c.size.length() * 2.0)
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
			var most := c.size.length() + maxf(0.0, m.distance_to(c.size * 0.5))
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
	if _lock.has("dir") and c.live != null:
		var p := c.to_screen(_lock["from"])
		var d: Vector2 = _lock["dir"]
		o.draw_line(p - d * 9999.0, p + d * 9999.0, Color(base, 0.55), 1.2, true)


# A handle that is off the screen waits at its edge.
func _reach(p: Vector2) -> Vector2:
	return p.clamp(Vector2(16, 16), c.size - Vector2(16, 16))


func _draw_ruler(o: CanvasItem, f: Font) -> void:
	var len_px := float(value("ruler_len"))
	var m := c.to_screen(ruler_at)
	var half := Vector2(len_px * 0.5, RULER_H * 0.5)
	o.draw_set_transform(m, deg_to_rad(ruler_deg), Vector2.ONE)
	var dark := c.dark_mode
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.23, 0.28, 0.82) if dark else Color(0.95, 0.95, 0.92, 0.82)
	sb.border_color = Color(0.5, 0.52, 0.56, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	o.draw_style_box(sb, Rect2(-half, half * 2.0))
	var ink := Color(1, 1, 1, 0.85) if dark else Color(0.15, 0.17, 0.2, 0.85)
	var unit := scale_of_unit()
	var big := float(unit[0]) * c.zoom / float(value("unit_size"))
	var each := 1.0
	# Fewer marks where they would touch.
	for k: float in [1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0]:
		each = k
		if big * k >= 34.0:
			break
	big *= each
	var parts := 10 if big >= 60.0 else 5
	var marks := PackedVector2Array()
	var n := int(floorf((len_px - 24.0) / (big / parts)))
	for i in n + 1:
		var x := -half.x + 12.0 + i * big / parts
		var l := 13.0 if i % parts == 0 else (9.0 if i % parts == parts / 2 and parts == 10 else 5.0)
		marks.append_array([Vector2(x, -half.y), Vector2(x, -half.y + l), Vector2(x, half.y), Vector2(x, half.y - l)])
		if i % parts == 0:
			var t := str(roundi(i / float(parts) * each))
			o.draw_string(f, Vector2(x + 3.0, -half.y + 21.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)
	o.draw_multiline(marks, ink, 1.0, true)
	var a := fposmod(-ruler_deg, 180.0)
	var txt := "%d°" % roundi(a) if absf(a - roundf(a)) < 0.05 else "%.1f°" % a
	if unit[1] != "":
		txt += "   " + str(unit[1])
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	o.draw_string(f, Vector2(-tw * 0.5, 9.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ink)
	o.draw_set_transform(Vector2.ZERO)
	_grip(o, m + Vector2.from_angle(deg_to_rad(ruler_deg)) * (half.x - 22.0), c._get_sel_accent(0.95))


# ---------------------------------------------------------------- Handles

func _handles() -> Array:
	var out := []
	if value("ruler"):
		out.append(["ruler_turn", c.to_screen(ruler_at) + Vector2.from_angle(deg_to_rad(ruler_deg)) * (float(value("ruler_len")) * 0.5 - 22.0)])
	if int(value("sym")) != 0:
		out.append(["sym", c.to_screen(sym_at)])
		out.append(["sym_turn", c.to_screen(sym_at) - Vector2.from_angle(deg_to_rad(sym_deg)) * 90.0])
	match int(value("guide")):
		1: out.append(["guide_turn", c.size * 0.5 + Vector2.from_angle(deg_to_rad(guide_deg)) * 120.0])
		3, 4, 5, 6:
			for k in spots.size():
				out.append(["spot%d" % k, _reach(c.to_screen(spots[k]))])
	return out


func _grab(p: Vector2, near: float, body: bool) -> bool:
	if not shown() or c.live != null or c.line_active or c.lasso_active:
		return false
	place()
	for h: Array in _handles():
		if p.distance_to(h[1]) < near:
			_held = h[0]
			_held_off = h[1] - p
			return true
	if body and value("ruler"):
		var q := (p - c.to_screen(ruler_at)).rotated(-deg_to_rad(ruler_deg))
		if absf(q.x) < float(value("ruler_len")) * 0.5 and absf(q.y) < RULER_H * 0.5:
			_held = "ruler"
			_held_off = c.to_screen(ruler_at) - p
			return true
	return false


func _move(p: Vector2) -> void:
	p += _held_off
	match _held:
		"ruler": ruler_at = c.to_world(p)
		"ruler_turn": ruler_deg = _snap_deg(rad_to_deg((p - c.to_screen(ruler_at)).angle()))
		"sym": sym_at = c.to_world(p)
		"sym_turn": sym_deg = _snap_deg(rad_to_deg((c.to_screen(sym_at) - p).angle()))
		"guide_turn": guide_deg = _snap_deg(rad_to_deg((p - c.size * 0.5).angle()))
		_: spots[int(_held.trim_prefix("spot"))] = c.to_world(p)
	c.overlay.queue_redraw()


# Every 15 degrees it holds on for a moment.
static func _snap_deg(d: float) -> float:
	var near := snappedf(d, 15.0)
	return near if absf(d - near) < 2.0 else snappedf(d, 0.1)


func _is_pen(p: Vector2) -> bool:
	if IOSBridge.is_available():
		return IOSBridge.is_pencil_touch_near(c.global_position + p, c.get_viewport_rect().size)
	return Time.get_ticks_msec() - c._android_stylus_hover_msec < 350 and p.distance_to(c._android_stylus_hover_pos) < 72.0


## True if the event was meant for something here.
func input(ev: InputEvent) -> bool:
	if special == "pick" and _pick_input(ev):
		return true
	if not shown() and _held == "":
		return false
	if ev is InputEventScreenTouch:
		if ev.pressed and not ev.is_canceled():
			if _held != "" and _touch != -1 and _held.begins_with("ruler"):
				# A second finger turns the ruler.
				_touches[ev.index] = ev.position
				return true
			if c.active_touches.is_empty() and _grab(ev.position, 26.0, not _is_pen(ev.position)):
				_touch = ev.index
				_touches = {ev.index: ev.position}
				return true
			return false
		if not _touches.has(ev.index):
			return false
		_touches.erase(ev.index)
		if _touches.is_empty() or ev.index == _touch:
			_held = ""
			_touch = -1
			_touches = {}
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
			ruler_deg = fposmod(ruler_deg + rad_to_deg(turn), 360.0)
			ruler_at = c.to_world((a2 + b2) * 0.5 + (c.to_screen(ruler_at) - mid).rotated(turn))
			_held_off = c.to_screen(ruler_at) - ev.position
			c.overlay.queue_redraw()
		else:
			_touches[ev.index] = ev.position
			_move(ev.position)
		return true
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			return not c.space_down and _grab(ev.position, 15.0, Time.get_ticks_msec() - c.last_pen_time_msec > 400)
		if _held != "" and _touch == -1:
			_held = ""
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
		"pick":
			c._cancel_live_drawing()
			c._clear_selection()
		"":
			if tool_before >= 0:
				c._set_tool(tool_before as InkCanvas.Tool)
	special = what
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
			change.append([s, s.look, Brush.TAPE_ON if want else Brush.TAPE_OFF])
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
	var q := Vector2i(((c.global_position + _pick_at) * k).clamp(Vector2.ZERO, Vector2(_pick_img.get_size()) - Vector2.ONE))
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
