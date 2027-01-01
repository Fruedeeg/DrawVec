extends SubViewport
## Lazy, cached ink sample baker. Instead of allocating a single giant render target for every
## brush in a large list (like "All"), a tiny fixed-width strip SubViewport bakes a few visible
## tiles per batch into cached ImageTextures. Off-screen tiles wait until scrolled near them.

const InkSample := preload("res://ink_sample.gd")
const BATCH := 6
const MAX_CACHE := 400
const PAD_PX := 4

static var _cache: Dictionary = {}            # cache_key -> ImageTexture
static var _cache_order: Array[String] = []
static var _loose: Array[int] = []            # background tasks orphaned on predelete

var cell := Vector2(104, 42)
var cols := 4
var paused := false

var _k := 2.0
var _pending: Array[Dictionary] = []          # {rect, paint, prep, key}
var _active: Array[Dictionary] = []           # currently baking batch (<= BATCH)
var _drawers: Array[Control] = []
var _task := -1
var _baked := false
var _drawn_at := -1
var _scroll: ScrollContainer = null
var _scroll_connected := false
var _step := Vector2i(212, 88)
var _px := Vector2i(208, 84)


static func clear_cache() -> void:
	_cache.clear()
	_cache_order.clear()


static func _cache_get(key: String) -> ImageTexture:
	if key == "" or not _cache.has(key):
		return null
	var idx := _cache_order.find(key)
	if idx >= 0 and idx != _cache_order.size() - 1:
		_cache_order.remove_at(idx)
		_cache_order.append(key)
	return _cache[key] as ImageTexture


static func _cache_put(key: String, tex: ImageTexture) -> void:
	if key == "" or tex == null:
		return
	if _cache.has(key):
		_cache[key] = tex
		var idx := _cache_order.find(key)
		if idx >= 0:
			_cache_order.remove_at(idx)
		_cache_order.append(key)
		return
	while _cache_order.size() >= MAX_CACHE:
		var old_k: String = _cache_order.pop_front()
		_cache.erase(old_k)
	_cache[key] = tex
	_cache_order.append(key)


func _init() -> void:
	disable_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)


## Queues a sample for paint(canvas_item, rect). prep, if valid, runs on a worker thread first.
## When cache_key is supplied and cached, the TextureRect is filled immediately.
func add(paint: Callable, prep := Callable(), cache_key := "") -> TextureRect:
	var r := TextureRect.new()
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = InkSample.unmultiply()
	r.size = cell
	var hit := _cache_get(cache_key)
	if hit != null:
		r.texture = hit
		return r
	_pending.append({"rect": r, "paint": paint, "prep": prep, "key": cache_key})
	return r


## Starts lazy baking once this viewport is in the scene tree.
func start(on: Viewport) -> void:
	if _pending.is_empty():
		return
	_k = 2.0 * clampf(on.get_stretch_transform().get_scale().x if on != null else 1.0, 1.0, 2.0)
	var px_f := (cell * _k).ceil()
	_px = Vector2i(maxi(4, int(px_f.x)), maxi(4, int(px_f.y)))
	_step = _px + Vector2i(PAD_PX, PAD_PX)
	size = Vector2i(BATCH * _step.x, _step.y)
	_find_scroll()
	for t in _loose.duplicate():
		if WorkerThreadPool.is_group_task_completed(t):
			WorkerThreadPool.wait_for_group_task_completion(t)
			_loose.erase(t)
	set_process(true)


## Before the app closes
static func finish() -> void:
	for t in _loose:
		WorkerThreadPool.wait_for_group_task_completion(t)
	_loose.clear()


func _find_scroll() -> void:
	var n: Node = get_parent()
	while n != null:
		if n is ScrollContainer:
			_scroll = n as ScrollContainer
			if not _scroll_connected:
				var sb: VScrollBar = _scroll.get_v_scroll_bar()
				if sb != null:
					sb.value_changed.connect(func(_v: float):
						if not _pending.is_empty() and is_inside_tree():
							set_process(true)
					)
				_scroll.resized.connect(func():
					if not _pending.is_empty() and is_inside_tree():
						set_process(true)
				)
				_scroll_connected = true
			return
		n = n.get_parent()


func _pick_next_batch() -> Array[Dictionary]:
	# Drop freed targets first.
	var alive: Array[Dictionary] = []
	for e: Dictionary in _pending:
		var r: Variant = e.get("rect")
		if r != null and is_instance_valid(r):
			alive.append(e)
	_pending = alive
	if _pending.is_empty():
		return []
	var batch: Array[Dictionary] = []
	if _scroll != null and is_instance_valid(_scroll) and _scroll.is_visible_in_tree():
		var sr := _scroll.get_global_rect()
		var win := Rect2(sr.position.x - 40.0, sr.position.y - 120.0, sr.size.x + 80.0, sr.size.y + 520.0)
		var remaining: Array[Dictionary] = []
		for e: Dictionary in _pending:
			var r: TextureRect = e["rect"]
			if batch.size() < BATCH and r.is_visible_in_tree():
				var rr := r.get_global_rect()
				if rr.size == Vector2.ZERO or win.intersects(rr):
					batch.append(e)
					continue
			remaining.append(e)
		_pending = remaining
		return batch
	# No enclosing ScrollContainer: bake sequentially in small batches.
	var n := mini(BATCH, _pending.size())
	for _i in n:
		batch.append(_pending.pop_front())
	return batch


func _clear_drawers() -> void:
	for d in _drawers:
		if is_instance_valid(d):
			d.queue_free()
	_drawers.clear()


func _process(_dt: float) -> void:
	if paused:
		return
	if _task >= 0:
		if not WorkerThreadPool.is_group_task_completed(_task):
			return
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
		if not _baked:
			_queue_batch_draw()
			return
	if _baked:
		if Engine.get_frames_drawn() <= _drawn_at:
			return
		_harvest_batch()
		return
	if not _active.is_empty():
		_queue_batch_draw()
		return
	# Start a fresh batch.
	var next := _pick_next_batch()
	if next.is_empty():
		set_process(false)
		return
	_active = next
	var jobs: Array[Callable] = []
	for e: Dictionary in _active:
		var ck := str(e.get("key", ""))
		var cached := _cache_get(ck)
		if cached != null:
			var rr: TextureRect = e["rect"]
			if is_instance_valid(rr):
				rr.texture = cached
			continue
		var p: Callable = e["prep"]
		if p.is_valid():
			jobs.append(p)
	if not jobs.is_empty():
		_task = WorkerThreadPool.add_group_task(func(i: int): jobs[i].call(), jobs.size(), -1, true)
		return
	_queue_batch_draw()


func _queue_batch_draw() -> void:
	_clear_drawers()
	var any := false
	for i in _active.size():
		var e: Dictionary = _active[i]
		var rr: TextureRect = e["rect"]
		if not is_instance_valid(rr) or rr.texture != null:
			continue
		var paint: Callable = e["paint"]
		var d := Control.new()
		d.clip_contents = true
		d.position = Vector2(i * _step.x, 0)
		d.size = cell
		d.scale = Vector2(_k, _k)
		var cell_copy := cell
		d.draw.connect(func(): paint.call(d, Rect2(Vector2.ZERO, cell_copy)))
		add_child(d)
		_drawers.append(d)
		e["slot"] = i
		any = true
	if not any:
		_active.clear()
		return
	_baked = true
	_drawn_at = Engine.get_frames_drawn()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _harvest_batch() -> void:
	var vp_tex := get_texture()
	var img: Image = vp_tex.get_image() if vp_tex != null else null
	if img != null and not img.is_empty():
		for e: Dictionary in _active:
			if not e.has("slot"):
				continue
			var slot := int(e["slot"])
			var reg := Rect2i(slot * _step.x, 0, _px.x, _px.y)
			if reg.end.x > img.get_width() or reg.end.y > img.get_height():
				continue
			var sub := img.get_region(reg)
			if sub == null or sub.is_empty():
				continue
			var tex := ImageTexture.create_from_image(sub)
			var ck := str(e.get("key", ""))
			if ck != "":
				_cache_put(ck, tex)
			var rr: TextureRect = e["rect"]
			if is_instance_valid(rr):
				rr.texture = tex
	_clear_drawers()
	_active.clear()
	_baked = false
	if _pending.is_empty():
		set_process(false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _task >= 0:
			_loose.append(_task)
			_task = -1
		_clear_drawers()
