extends RefCounted
## Water on watercolor: every wash the brush passes over gets wet again there. Its color is loosened,
## thinned and pushed about, and what is on the brush runs into it. Where there is no watercolor the
## brush paints what it picked up from other ink, and nothing at all on bare paper.

const Brush := preload("res://ink_brush.gd")
const MOST := 6                          # washes in one stroke
const MOST_POINTS := 9000


## One wash and the water that went over it. Without a wash: what lies beside all of them.
class Pool:
	extends RefCounted
	var old: Stroke
	var brush: RefCounted
	var ranges: Array = []               # [from, to], points of the stroke being drawn. to is -1 while it goes on
	var s: Stroke
	var took := 0                        # how many points of it are in s
	var part := 1.0                      # how much of the color on the brush goes in
	var look := {}
	var asked := false
	var way := 0.0                       # how far the brush came next to it without going in
	var cache := []
	var drawn := false

	func open() -> bool:
		return not ranges.is_empty() and int(ranges[-1][1]) < 0


var c: InkCanvas
var on := false
var pools: Array[Pool] = []
var _found: Array[Stroke] = []
var _base: Pool
var _strength := 0.0
var _at := Vector2.INF
var _jobs := {}


func _init(canvas: InkCanvas) -> void:
	c = canvas


## A stroke begins. Does nothing for brushes without water.
func start(below: Array[Stroke]) -> void:
	cancel()
	_strength = Brush.value(c.live.look, "rewet") if not c.live.is_highlighter else 0.0
	on = _strength > 0.0 and Brush.value(c.live.look, "paint") <= 0.0 and Brush.value(c.live.look, "pick") > 0.0 and c.live.is_glaze() \
		and c.aids.special == "" and c.aids.matrices().is_empty() and not c._batches_dirty
	if not on:
		return
	_found = below.filter(func(s: Stroke) -> bool: return s.can_flow() and s.points.size() < MOST_POINTS and s.full_width() > 5.0)
	_base = Pool.new()
	_base.ranges = [[0, -1]]
	_at = Vector2.INF


## The brush is at p now, and the stroke has n points so far.
func step(p: Vector2, r: float, n: int) -> void:
	if not on:
		return
	_take_ready()
	var moved := 0.0 if _at == Vector2.INF else p.distance_to(_at)
	var first := _at == Vector2.INF
	_at = p
	var near: Array[Stroke] = []
	for s in _found:
		if s.bounds.grow(r * 5.0 + 40.0 / c.zoom).has_point(p):
			var q := _ask(s, false)
			if q != null and s.comes_near(p, r):
				q.way += moved
				# It goes in once the brush is well inside, so where it starts can not be seen next to it.
				if first or s.comes_near(p, 0.0 if q.open() else -minf(r, s.full_width() * 0.25)) or q.way > r * 2.6:
					near.append(s)
			elif q != null:
				q.way = 0.0
	if near.is_empty():
		# What it pulls out onto the paper belongs to the wash it left last.
		var kept := false
		for q in pools:
			if q.open():
				if kept:
					q.ranges[-1][1] = n
				kept = true
		return
	if _base.open():
		_base.ranges[-1][1] = n
	for q in pools:
		if q.open() and not near.has(q.old):
			q.ranges[-1][1] = n
	for s in near:
		var q := _ask(s, true)
		if q != null and not q.open():
			# One point back, so nothing is left out where it goes in.
			var from := maxi(n - 1, int(q.ranges[-1][1]) if not q.ranges.is_empty() else 0)
			q.ranges.append([from, -1])
			q.drawn = false


func _pool_of(s: Stroke) -> Pool:
	for q in pools:
		if q.old == s:
			return q
	return null


# Has the brush of a wash made ready in the background, before the water gets there.
func _ask(s: Stroke, now: bool) -> Pool:
	var q := _pool_of(s)
	if q == null:
		if pools.size() >= MOST:
			return null
		q = Pool.new()
		q.old = s
		q.look = s.look.duplicate(true)
		q.look.erase("paint")
		if not q.look.has("pick"):
			q.look["pick"] = 0.05
		# A small brush in a wide wash needs a finer grid.
		var fine := clampi(ceili(s.full_width() / maxf(c.live.full_width(), 0.01) / 2.2), 1, 4)
		if fine > int(Brush.value(s.look, "finer")):
			q.look["finer"] = fine
		pools.append(q)
	if not q.asked and (now or _jobs.size() < 2):
		q.asked = true
		if s.wet_brush != null and s.wet_brush.fed == s.points.size() and not (q.look.has("finer") and not s.look.has("finer")):
			_got(q, s.wet_brush)
		else:
			var w := s.render_clone()
			if q.look.has("finer"):
				w.look = s.look.duplicate(true)
				w.look["finer"] = q.look["finer"]
			w._stale = false
			var out := []
			var n := s.points.size()
			var tid := WorkerThreadPool.add_task(func() -> void:
				var b := w.brush_so_far()
				b.fed = n
				out.append(b)
				(func() -> void: _take_ready()).call_deferred()
			, true, "rewet")
			_jobs[tid] = [q, out]
	return q


func _take_ready(all := false) -> void:
	for tid: int in _jobs.keys():
		var job: Array = _jobs[tid]
		if all or not job[1].is_empty():
			WorkerThreadPool.wait_for_task_completion(tid)
			_jobs.erase(tid)
			if on and pools.has(job[0]) and not job[1].is_empty():
				_got(job[0], job[1][0])
				if c.live != null:
					c.live._dirty = true


func _got(q: Pool, b: RefCounted) -> void:
	if b.paint == null or not b.paint.field:
		_found.erase(q.old)
		pools.erase(q)
		return
	q.brush = b


## What is to be seen of the stroke being drawn: [mesh, color] and so on, wash by wash.
func looks() -> Array:
	var out := []
	for q: Pool in [_base] + pools:
		if q.ranges.is_empty() or (q.old != null and q.brush == null):
			continue
		if q.s == null:
			_begin(q)
		elif q.drawn:
			# Nothing new since the brush left it.
			out.append_array(q.cache)
			continue
		_feed(q)
		if q == _base and not _shows(q.s):
			continue
		var pv := PackedVector2Array()
		var pw := PackedFloat32Array()
		if q.open() and c.live._lv != null:
			pv = c.live._lv.pv
			pw = c.live._lv.pw
		q.s.set_preview(pv, pw)
		if q.s.points.is_empty() and pv.is_empty() and q.old == null:
			continue
		q.s.update_mesh()
		q.cache = q.s.live_draw_list()
		q.drawn = not q.open() and c.live.points.size() >= int(q.ranges[-1][1])
		out.append_array(q.cache)
	return out


func _begin(q: Pool) -> void:
	var live := c.live
	q.s = Stroke.new()
	q.s.layer_id = live.layer_id
	q.took = 0
	q.s.color = live.color
	if q.old == null:
		q.s.look = live.look
		q.s.look_seed = live.look_seed
		q.s.look_full = live.full_width()
	else:
		var ink := Brush.value(q.look, "opacity")
		var mine := Brush.value(live.look, "opacity")
		# The more it loosens, the clearer the water.
		q.part = minf(1.0, lerpf(1.0, 0.1, _strength) * lerpf(1.0, mine / 0.45, 0.35))
		q.s.look = q.look.duplicate(true)
		q.s.look_seed = q.old.look_seed
		q.s.look_full = q.old.full_width()
		q.s.color = q.old.color
		q.s.wash = q.brush
		q.s.wash_ink = ink
	for k: String in live.sense:
		q.s.sense[k] = PackedByteArray()
	if q.old != null:
		for k: String in Stroke.MIX:
			q.s.sense[k] = PackedByteArray()
	q.s.sense["gap"] = PackedByteArray()


# Hands on the points that came since the last time.
func _feed(q: Pool) -> void:
	var live := c.live
	var n := live.points.size()
	for g: Array in q.ranges:
		var from := maxi(q.took, int(g[0]))
		var to := n if int(g[1]) < 0 else mini(n, int(g[1]))
		if from >= to:
			continue
		var had := q.s.points.size()
		var mixed := _mixed(q, from, to) if q.old != null else {}
		q.s.points.append_array(live.points.slice(from, to))
		q.s.widths.append_array(live.widths.slice(from, to))
		for k: String in q.s.sense:
			if k == "gap":
				var gaps: PackedByteArray = q.s.sense[k]
				gaps.resize(q.s.points.size())
				if had > 0 and from == int(g[0]):
					gaps[had] = 255
					if q.s.points[had].distance_to(q.s.points[had - 1]) < Stroke.MIN_SEG * 1.5:
						q.s.points[had] += Vector2(Stroke.MIN_SEG * 1.5, 0.0)
				q.s.sense[k] = gaps
				continue
			var row: PackedByteArray = live.sense.get(k, PackedByteArray())
			q.s.sense[k].append_array(mixed[k] if mixed.has(k) else row.slice(from, to))
		q.took = to
	q.s._dirty = true


# The color on the brush for a wash. It takes some of it up at the very first touch, or there would be a
# white spot where the water goes in.
func _mixed(q: Pool, from: int, to: int) -> Dictionary:
	var out := {}
	for side: String in ["mix", "mix2"]:
		var rows: Array[PackedByteArray] = []
		for part: String in ["_r", "_g", "_b", "_a"]:
			# Thin brushes have one color, not one for each side.
			var row: PackedByteArray = c.live.sense.get(side + part, PackedByteArray())
			rows.append((row if not row.is_empty() else c.live.sense.get("mix" + part, PackedByteArray()) as PackedByteArray).slice(from, to))
		if rows[3].size() < to - from:
			continue
		for i in to - from:
			var a := rows[3][i] / 255.0
			if a < 0.6:
				var there := q.old.ink_at(c.live.points[from + i])
				if there.a > 0.02:
					# What it lacks comes from right below.
					var own := a / 0.6
					var mix := Brush.mix_paint(Color(rows[0][i] / 255.0, rows[1][i] / 255.0, rows[2][i] / 255.0), Color(there, 1.0), 1.0 - own)
					rows[0][i] = roundi(mix.r * 255.0)
					rows[1][i] = roundi(mix.g * 255.0)
					rows[2][i] = roundi(mix.b * 255.0)
					a = lerpf(minf(there.a / 0.45, 1.0) * 0.6, a, own)
			rows[3][i] = clampi(roundi(a * q.part * 255.0), 0, 255)
		for n in 4:
			out[side + ["_r", "_g", "_b", "_a"][n]] = rows[n]
	return out


static func _shows(s: Stroke) -> bool:
	for v: int in s.sense.get("mix_a", PackedByteArray()):
		if v > 5:
			return true
	return false


## Washes that are part of the stroke now and must not be drawn on their own.
func to_hide() -> Array[Stroke]:
	var out: Array[Stroke] = []
	for q in pools:
		if q.brush != null and not q.ranges.is_empty() and not q.old.hidden:
			out.append(q.old)
	return out


func bounds() -> Rect2:
	var out := Rect2()
	for q in pools:
		if q.brush != null and not q.ranges.is_empty():
			out = out.merge(q.old.bounds) if out.has_area() else q.old.bounds
	return out


## The finished strokes: [old wash or null, new stroke].
func finish(s: Stroke) -> Array:
	_take_ready(true)
	var out := []
	c.live = s
	for q: Pool in [_base] + pools:
		if q.ranges.is_empty() or (q.old != null and q.brush == null):
			continue
		var seen := q.s.live_draw_list().duplicate() if q.s != null else []
		# Once more from the start, now that the ends are known.
		_begin(q)
		_feed(q)
		if q.s.points.is_empty():
			continue
		if q.old == null:
			if _shows(q.s):
				q.s.sense.erase("gap")
				q.s.finalize()
				out.append([null, q.s])
			continue
		var was := q.old
		if q.look.has("finer") and was.look.get("finer", 1) != q.look["finer"]:
			was = q.old.render_clone()
			was.look = q.look
		var all := was.with_wash(q.s)
		all.later = seen
		all.hidden = false
		out.append([q.old, all])
	c.live = null
	on = false
	pools = []
	_found = []
	return out


## Everything is as before.
func cancel() -> void:
	if not on:
		return
	on = false
	_take_ready(true)
	var back := false
	for q in pools:
		if q.old.hidden:
			c._set_hidden(q.old, false)
			back = true
	pools = []
	_found = []
	if back:
		c._redraw_ink_picture()
