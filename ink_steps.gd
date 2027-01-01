extends Node
## Draws a page that is full of ink in pieces, a few milliseconds in each frame, while the picture
## that is there moves along with the page. So how much lies on the screen decides how long it takes
## until everything is sharp again, but not how smoothly the page moves.
##
## Each piece is drawn into a small picture of its own ("tile") and put on a "sheet". When the sheet
## is complete, the canvas takes it over as its ink picture. There are two of each: ink, and glazes.
## "far" is a coarse picture of a much larger part of the page, for what comes into view meanwhile.

const CELLS := 20                  # the page is looked at in that many squares to see where most ink is
const FAR := 1.1                   # how much of the page around the screen the coarse picture has, in screens
const PIECE := 1536                # no piece is larger than this, in pixels

var c: Control                     # the canvas
var job := {}
var far_on := false
var far_old := true
var far_area := Rect2()
var _tile: Array[SubViewport] = []
var _parts: Array = [[], []]       # the layers in both tiles
var _sheet: Array[SubViewport] = []
var _far: Array[SubViewport] = []
var _put: Array[Node2D] = []       # puts the tile on the sheet
var _take: Array[Node2D] = []      # puts the picture there was on the sheet
var _front: Array[Node2D] = []     # puts the sheet into the picture on screen
var _at: Array[Rect2i] = [Rect2i(), Rect2i()]
var _now: Array = []               # what is in this piece: for each layer its entries
var _now_view := Rect2()
var _frame := -1
var _last_usec := 0
var _drew := 0
var _skip := 0
var _empty_ms := 0.0
var _did := 0.0                    # how much paint was in the last piece
var _asked := false
var _rest: Timer


func _init(canvas: Control) -> void:
	c = canvas
	set_process(false)


func _ready() -> void:
	_rest = Timer.new()
	_rest.one_shot = true
	_rest.timeout.connect(_on_rest)
	add_child(_rest)


## Whether the picture on screen is being replaced right now.
func busy() -> bool:
	return not job.is_empty() and job["kind"] != "far"


## Whether what is on its way is the final, sharp picture of just what is on screen.
func gets_exact() -> bool:
	return busy() and job["exact"] and (job["area"] as Rect2).is_equal_approx(c._visible_world_rect())


func stop() -> void:
	if not job.is_empty() and job["was_rough"]:
		# The picture that was to replace it never came.
		c._ink_rough = true
	job = {}
	_last_usec = 0
	set_process(false)


# ---- What to draw

## The page moves. Sees to it that a better picture is on its way when the one there is gets too old.
func follow() -> void:
	var view: Rect2 = c._visible_world_rect()
	if busy() and not job["fix"]:
		var k: float = job["zoom"] / c.zoom
		if k > 0.45 and k < 2.2 and (job["area"] as Rect2).intersection(view).get_area() > view.get_area() * 0.6:
			return
	var old: float = c._ink_drawn_zoom / c.zoom
	var soon := view.merge(Rect2(view.position + (c._view_move * 120.0).clamp(-view.size * 0.5, view.size * 0.5), view.size))
	if old > 0.87 and old < 1.15 and not c._ink_outdated and not c._ink_vp_was_empty and c._ink_area.encloses(soon):
		return
	var area: Rect2 = c._pick_ink_area()
	# As sharp as it can be within a few frames.
	var px := Vector2(c._get_physical_canvas_size(c.view_px.max(Vector2.ONE))) * area.size / view.size
	var ss := clampf(sqrt(_budget() * 7.0 * 1e6 / maxf(c._paint_layers * px.x * px.y, 1.0)), 0.5, minf(1.0, float(c.supersample)))
	ss = minf(ss, 3072.0 / maxf(px.x, px.y))
	start("page", area, Vector2i((px * ss).round()), false)


## The page rests: a sharp picture of what is on screen.
func settle() -> void:
	if not gets_exact():
		start("page", c._visible_world_rect(), c._ink_size(), true)


## Something changed in this part of the page. Returns false where the canvas has to draw everything.
func edit(area: Rect2) -> bool:
	far_old = true
	_rest.start(0.6)
	if c._ink_full or c._batches_dirty or (not busy() and c._ink_drawn_frame == Engine.get_process_frames()):
		return false
	if not busy():
		if not area.has_area() or c._ink_vp_was_empty or c._ink_drawn_zoom <= 0.0:
			return false
		var fix := area.grow(3.0 / c.zoom)
		if c._ink_add_frame >= Engine.get_process_frames():
			for s in c._ink_add:
				fix = fix.merge(s.bounds)
		fix = fix.intersection(c._ink_area)
		if not fix.has_area():
			return true
		start("page", c._ink_area, c.ink_viewport.size, not c._carried, fix)
		return true
	# Drawn already, but not true anymore.
	var again: Array = []
	var a: Rect2i = _pixels(area.grow(3.0 / c.zoom))
	for r: Rect2i in job["done"]:
		if not area.has_area() or r.intersects(a):
			again.append(r)
	for r: Rect2i in again:
		(job["done"] as Array).erase(r)
	if job["fix"]:
		var fix: Rect2 = job["part"]
		if not area.has_area():
			return false
		job["part"] = fix.merge(area.grow(3.0 / c.zoom)).intersection(job["area"])
		job["left"] = null
	elif job["left"] != null:
		(job["left"] as Array).append_array(again)
	_plan()
	_soon()
	return true


func start(kind: String, area: Rect2, px: Vector2i, exact: bool, fix := Rect2()) -> void:
	stop()
	if _tile.is_empty():
		_build()
	var least: Vector2i = c._get_physical_canvas_size(c.view_px.max(Vector2.ONE))
	var fixes := fix.has_area()
	var gpx := Vector2i(mini(px.x, least.x), mini(px.y, least.y)) if kind == "page" else px
	if fixes and c._ink_glazed:
		gpx = c._glaze_viewport.size
	job = {"kind": kind, "area": area, "px": px, "gpx": gpx, "exact": exact, "fix": fixes, "part": fix if fixes else area, "base": fixes,
		"zoom": c._ink_drawn_zoom if fixes else (c.zoom if kind == "page" else c.zoom * c._visible_world_rect().size.x / area.size.x), "from": area.position,
		"left": null, "done": [], "has": [], "wait": 0, "rough": false, "copy": false, "was_rough": false}
	if kind == "page" and not fixes:
		# From here on it is about the new picture.
		job["was_rough"] = c._ink_rough
		c._ink_rough = false
	if kind == "page":
		c.Paint.set_corner(area.position)
	job["level"] = c._lod_for(px.x / area.size.x / maxf(1.0, c._ink_size().x / float(least.x))) if kind == "far" else c._lod_level()
	_plan()
	set_process(true)
	_soon()


func _plan() -> void:
	job["plan"] = c._start_plan(job["part"])
	job["ready"] = false
	job["has"] = c._held.duplicate()


func _soon() -> void:
	if not _asked:
		_asked = true
		_step.call_deferred()


# Millions of pixels of paint that fit into one frame next to everything else.
func _budget() -> float:
	return maxf(0.12, c._paint_speed * _frame_ms() * (0.25 if c.live != null or (not job.is_empty() and job["kind"] == "far") else 0.45))


static func _frame_ms() -> float:
	var hz := DisplayServer.screen_get_refresh_rate()
	return maxf(1000.0 / (hz if hz > 20.0 else 60.0), 1000.0 / Engine.max_fps if Engine.max_fps > 0 else 0.0)


func _process(_delta: float) -> void:
	if job.is_empty():
		set_process(false)        # entering the tree switches it on
		return
	# How the last pieces went decides how large the next ones are.
	var now := Time.get_ticks_usec()
	if _drew > 0 and _last_usec > 0:
		var ms := (now - _last_usec) / 1000.0
		if ms > maxf(_frame_ms() * 1.6 + 2.0, _empty_ms + _frame_ms()):
			var real := _did / maxf(ms - _empty_ms, 1.0)
			c._paint_speed = clampf(minf(c._paint_speed * 0.9, lerpf(c._paint_speed, real, 0.6)), 0.005, 20.0)
		elif ms < maxf(_frame_ms() * 1.25 + 1.0, _empty_ms + _frame_ms() * 0.5):
			c._paint_speed = minf(c._paint_speed * 1.03, 20.0)
		_drew -= 1
		# Where even small pieces hold up the page, some frames are left to the moving alone.
		if ms > _frame_ms() * 2.0 and ms > _empty_ms * 1.3:
			_skip = clampi(ceili((ms - _empty_ms) / maxf(_empty_ms, _frame_ms())), 1, 3)
	elif _last_usec > 0:
		# A frame without any of this, for comparison.
		_empty_ms = lerpf(_empty_ms, minf((now - _last_usec) / 1000.0, 100.0), 0.3)
	_last_usec = now
	_step()


func _step() -> void:
	_asked = false
	var frame := Engine.get_process_frames()
	if job.is_empty() or frame == _frame or not c.is_inside_tree():
		return
	if c._tab_hibernated or c._batches_dirty:
		stop()
		return
	var is_far: bool = job["kind"] == "far"
	if is_far and (c.live != null or Time.get_ticks_msec() - c._last_nav_msec < 250):
		stop()
		_rest.start(0.8)
		return
	if job["copy"]:
		_frame = frame
		_show_far()
		return
	if not job["ready"]:
		if not c._go_on_plan(job["plan"], 1000000 if job["fix"] else 1500):
			return
		_ready_to_draw()
	if _skip > 0:
		_skip -= 1
		if Time.get_ticks_msec() - c._last_nav_msec < 150:
			return
	var left: Array = job["left"]
	if not left.is_empty():
		c._begin_chunk_draw()
		var found := false
		for i in mini(3, left.size()):
			var r: Rect2i = left.pop_front()
			if _gather(r):
				_frame = frame
				_draw_piece(r)
				(job["done"] as Array).append(r)
				found = true
				break
			left.append(r)
		if not found:
			# What is missing is being built in the background.
			var t := Time.get_ticks_msec()
			if job["wait"] == 0:
				job["wait"] = t
			if t - int(job["wait"]) > (900 if job["exact"] else 200):
				job["rough"] = true
			return
	if left.is_empty():
		if is_far:
			job["copy"] = true
		else:
			var done := job
			done["was_rough"] = false
			stop()
			c._show_sheet(done, _front)
			if done["rough"]:
				c._ink_rough = true
			if far_old or not far_area.encloses(c._visible_world_rect()):
				_rest.start(0.6)


# ---- Pieces

func _pixels(part: Rect2) -> Rect2i:
	var area: Rect2 = job["area"]
	var s := Vector2(job["px"]) / area.size
	var a := Vector2i(((part.position - area.position) * s * 0.5).floor()) * 2
	var b := Vector2i(((part.end - area.position) * s * 0.5).ceil()) * 2
	return Rect2i(a, b - a).intersection(Rect2i(Vector2i.ZERO, job["px"]))


func _ready_to_draw() -> void:
	job["ready"] = true
	var plan: Dictionary = job["plan"]
	job["glazed"] = plan["glazed"] or (job["fix"] and c._ink_glazed)
	_dress(plan)
	if job["left"] != null:
		return
	var px: Vector2i = job["px"]
	var part: Rect2 = job["part"]
	var all := _pixels(part)
	# How many layers there are in which square: the corners of every entry, added up afterwards.
	var sums := PackedFloat32Array()
	sums.resize((CELLS + 1) * (CELLS + 1))
	# And how many corners. A mesh is always worked through as a whole, however little of it is seen,
	# though what is outside costs much less.
	var corners := sums.duplicate()
	var to_px := Vector2(px) / (job["area"] as Rect2).size
	var step := part.size / CELLS
	for p: Array in plan["parts"]:
		var bounds: Array = p[3]
		var layers: Array = p[5]
		for i in bounds.size():
			var b: Rect2 = bounds[i]
			var x0 := clampi(int((b.position.x - part.position.x) / step.x), 0, CELLS - 1)
			var y0 := clampi(int((b.position.y - part.position.y) / step.y), 0, CELLS - 1)
			var x1 := clampi(int((b.end.x - part.position.x) / step.x), x0, CELLS - 1) + 1
			var y1 := clampi(int((b.end.y - part.position.y) / step.y), y0, CELLS - 1) + 1
			var n: int = p[1][i].get("vert_count", 300)
			var d: float = (layers[i] * step.x * step.y * to_px.x * to_px.y * minf(1.0, b.get_area() / ((x1 - x0) * (y1 - y0) * step.x * step.y)) + n * 1.5 / ((x1 - x0) * (y1 - y0))) / 1e6
			_spread(sums, x0, y0, x1, y1, d)
			_spread(corners, x0, y0, x1, y1, (n * 0.3 + 400.0) / 1e6)
	_add_up(sums)
	_add_up(corners)
	var most := _budget() * (2.5 if job["fix"] else 1.0)
	var out: Array = []
	_split(all, all, sums, corners, most, out)
	var mid := Vector2(all.get_center())
	if out.size() > 1:
		out.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return mid.distance_squared_to(a.get_center()) < mid.distance_squared_to(b.get_center()))
	job["left"] = out
	job["all"] = all
	job["sums"] = sums


static func _spread(to: PackedFloat32Array, x0: int, y0: int, x1: int, y1: int, d: float) -> void:
	to[y0 * (CELLS + 1) + x0] += d
	to[y0 * (CELLS + 1) + x1] -= d
	to[y1 * (CELLS + 1) + x0] -= d
	to[y1 * (CELLS + 1) + x1] += d


static func _add_up(sums: PackedFloat32Array) -> void:
	for y in CELLS:
		for x in range(1, CELLS):
			sums[y * (CELLS + 1) + x] += sums[y * (CELLS + 1) + x - 1]
	for y in range(1, CELLS):
		for x in CELLS:
			sums[y * (CELLS + 1) + x] += sums[(y - 1) * (CELLS + 1) + x]


static func _work_in(r: Rect2i, all: Rect2i, sums: PackedFloat32Array) -> float:
	var cell := Vector2(all.size) / CELLS
	var a := Vector2(r.position - all.position) / cell
	var b := Vector2(r.end - all.position) / cell
	var out := 0.0
	for y in range(int(a.y), mini(ceili(b.y - 0.001), CELLS)):
		var h := minf(b.y, y + 1.0) - maxf(a.y, y)
		for x in range(int(a.x), mini(ceili(b.x - 0.001), CELLS)):
			out += sums[y * (CELLS + 1) + x] * h * (minf(b.x, x + 1.0) - maxf(a.x, x))
	return out


# About as many corners as the fullest square has, and those that begin in the others.
static func _corners_in(r: Rect2i, all: Rect2i, corners: PackedFloat32Array) -> float:
	var cell := Vector2(all.size) / CELLS
	var most := 0.0
	for y in range(int((r.position.y - all.position.y) / cell.y), mini(ceili((r.end.y - all.position.y) / cell.y - 0.001), CELLS)):
		for x in range(int((r.position.x - all.position.x) / cell.x), mini(ceili((r.end.x - all.position.x) / cell.x - 0.001), CELLS)):
			most = maxf(most, corners[y * (CELLS + 1) + x])
	return most


static func _split(r: Rect2i, all: Rect2i, sums: PackedFloat32Array, corners: PackedFloat32Array, most: float, out: Array) -> void:
	if not r.has_area():
		return
	var side := maxi(r.size.x, r.size.y)
	if side <= 64 or (side <= PIECE and (out.size() > 90 or _work_in(r, all, sums) <= maxf(most, _corners_in(r, all, corners)))):
		out.append(r)
		return
	var a := r
	var b := r
	var half := side / 4 * 2
	if r.size.x >= r.size.y:
		a.size.x = half
		b = Rect2i(r.position + Vector2i(half, 0), r.size - Vector2i(half, 0))
	else:
		a.size.y = half
		b = Rect2i(r.position + Vector2i(0, half), r.size - Vector2i(0, half))
	_split(a, all, sums, corners, most, out)
	_split(b, all, sums, corners, most, out)


# Collects what lies in a piece. False when some of it has to be built first.
func _gather(r: Rect2i) -> bool:
	var area: Rect2 = job["area"]
	var s := area.size / Vector2(job["px"])
	var view := Rect2(area.position + Vector2(r.position) * s, Vector2(r.size) * s).grow(2.0 * maxf(s.x, s.y))
	var level: int = job["level"]
	var ok := true
	_now = []
	for p: Array in job["plan"]["parts"]:
		var here: Array = []
		var entries: Array = p[1]
		var bounds: Array = p[3]
		for i in entries.size():
			if view.intersects(bounds[i]):
				here.append(entries[i])
				if not job["rough"] and entries[i]["kind"] == "mesh" and not c._chunk_ready(entries[i], level, job["kind"] == "far"):
					ok = false
		_now.append(here)
	_now_view = view
	return ok


func _draw_piece(r: Rect2i) -> void:
	var area: Rect2 = job["area"]
	var z: float = job["zoom"]
	var glazed: bool = job["glazed"]
	for k in 2:
		_put[k].visible = k == 0 or glazed
		_take[k].visible = job["base"] and (k == 0 or glazed)
		if k == 1 and not glazed:
			continue
		var full: Vector2i = job["px"] if k == 0 else job["gpx"]
		var f := Vector2(full) / area.size
		var at := r
		if k == 1:
			var g := Vector2(full) / Vector2(job["px"])
			at.position = Vector2i((Vector2(r.position) * g).floor())
			at.end = Vector2i((Vector2(r.end) * g).ceil()).min(full)
		_at[k] = at
		var vp := _tile[k]
		var need := Vector2i(ceili(at.size.x / 64.0) * 64, ceili(at.size.y / 64.0) * 64)
		if vp.size.x < need.x or vp.size.y < need.y or vp.size.x * vp.size.y > need.x * need.y * 6 + 400000:
			vp.size = need
		vp.oversampling_override = f.x / z
		vp.canvas_transform = Transform2D(Vector2(f.x / z, 0.0), Vector2(0.0, f.y / z), -Vector2(at.position))
		var spot := Rect2(Vector2(at.position) * z / f, Vector2(at.size) * z / f)
		for n: Node2D in _parts[k]:
			if n.visible:
				RenderingServer.canvas_item_set_custom_rect(n.get_canvas_item(), true, spot)
				RenderingServer.canvas_item_set_clip(n.get_canvas_item(), true)
				n.queue_redraw()
		if _sheet[k].size != full:
			_sheet[k].size = full
		_put[k].queue_redraw()
		_take[k].queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		_sheet[k].render_target_update_mode = SubViewport.UPDATE_ONCE
	job["base"] = false
	_did = _work_in(r, job["all"], job["sums"])
	_last = job
	_drew = 2


func _draw_layer(on: Node2D, i: int) -> void:
	if i < _now.size() and not _last.is_empty():
		NoteText.moving = not _last["exact"]
		c._draw_plan_part(on, _now[i], i == _now.size() - 1, _now_view, _last["zoom"], _last["from"], _last["level"])
		NoteText.moving = false


var _last := {}


# ---- Pictures

func _build() -> void:
	c._build_keep_mat()
	for k in 2:
		var sheet := SubViewport.new()
		var tile := SubViewport.new()
		for vp: SubViewport in [sheet, tile]:
			vp.transparent_bg = true
			vp.disable_3d = true
			vp.use_hdr_2d = k == 1
			vp.size = Vector2i(2, 2)
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		sheet.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER
		# Inside the picture itself, because what is inside is always drawn first.
		var front: SubViewport = c.ink_viewport if k == 0 else c._glaze_viewport
		front.add_child(sheet)
		sheet.add_child(tile)
		var take: Node2D = c._put_node(front)
		sheet.add_child(take)
		var put := Node2D.new()
		put.material = c._keep_mat
		put.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		put.draw.connect(func() -> void: put.draw_texture_rect_region(tile.get_texture(), Rect2(_at[k]), Rect2(Vector2.ZERO, _at[k].size)))
		sheet.add_child(put)
		var show_it: Node2D = c._put_node(sheet)
		show_it.visible = false
		front.add_child(show_it)
		_sheet.append(sheet)
		_tile.append(tile)
		_take.append(take)
		_put.append(put)
		_front.append(show_it)


func _dress(plan: Dictionary) -> void:
	var parts: Array = plan["parts"]
	for k in 2:
		var nodes: Array = _parts[k]
		while nodes.size() < parts.size():
			var n := Node2D.new()
			n.draw.connect(_draw_layer.bind(n, nodes.size()))
			_tile[k].add_child(n)
			nodes.append(n)
	var covered: bool = c._dress_plan(plan, _parts[0], _parts[1])
	if not c._ink_glazed and not plan["glazed"]:
		for n: Node2D in _parts[1]:
			n.visible = false
	_tile[0].msaa_2d = c.ink_viewport.msaa_2d if job["kind"] == "page" else Viewport.MSAA_4X
	_tile[1].msaa_2d = mini(c.ink_viewport.msaa_2d, Viewport.MSAA_2X) as Viewport.MSAA if covered else Viewport.MSAA_DISABLED


# ---- The coarse picture around the screen

## Nothing moves anymore, and the picture on screen is sharp.
func rests() -> void:
	if far_old and _rest.is_stopped() and c._carries_ink():
		_rest.start(0.4)


func _on_rest() -> void:
	if not c.is_inside_tree() or c._tab_hibernated:
		return
	if not job.is_empty() or c.live != null or Time.get_ticks_msec() - c._last_nav_msec < 400:
		_rest.start(0.6)
		return
	var view: Rect2 = c._visible_world_rect()
	if (far_old or not far_on or not far_area.encloses(view.grow_individual(view.size.x * 0.4, view.size.y * 0.4, view.size.x * 0.4, view.size.y * 0.4))) \
			and not c._batches_dirty and c._carries_ink():
		var px := Vector2(c._get_physical_canvas_size(c.view_px.max(Vector2.ONE)))
		start("far", view.grow_individual(view.size.x * FAR, view.size.y * FAR, view.size.x * FAR, view.size.y * FAR), Vector2i((px * minf(0.5 if c.low_ram_mode else 0.75, 2048.0 / maxf(px.x, px.y))).round()), false)
		_rest.start(4.0)
	else:
		# Not needed for a while: the memory is worth more.
		for vp: SubViewport in _sheet + _tile:
			vp.size = Vector2i(2, 2)
		if far_on and not c._carries_ink():
			forget_far()


func _show_far() -> void:
	if _far.is_empty():
		for k in 2:
			var vp := SubViewport.new()
			vp.transparent_bg = true
			vp.disable_3d = true
			vp.use_hdr_2d = k == 1
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			add_child(vp)
			vp.add_child(c._put_node(_sheet[k]))
			_far.append(vp)
	for k in 2:
		_far[k].size = job["px"] if k == 0 or job["glazed"] else Vector2i(2, 2)
		(_far[k].get_child(0) as Node2D).visible = k == 0 or job["glazed"]
		(_far[k].get_child(0) as Node2D).queue_redraw()
		_far[k].render_target_update_mode = SubViewport.UPDATE_ONCE
	far_on = true
	far_old = false
	far_area = job["area"]
	stop()
	c._show_far_ink(_far)


## What it shows is no longer on the page at all.
func forget_far() -> void:
	far_old = true
	if far_on:
		far_on = false
		c._show_far_ink([])
		for vp in _far:
			vp.size = Vector2i(2, 2)
