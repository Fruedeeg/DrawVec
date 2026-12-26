extends SubViewport
## All ink samples of a grid in one picture. Every sample used to be a render target of its own,
## more than a dozen for each opening of the pen window. The strokes are worked out in the
## background, so the window is there at once and its pictures follow a moment later.

const InkSample := preload("res://ink_sample.gd")
const PER_FRAME := 5                     # how many pictures are drawn per frame

var cell := Vector2(96, 40)
var cols := 4
var _k := 2.0
var _drawers: Array[Control] = []
var _cells: Array[AtlasTexture] = []
var _preps: Array[Callable] = []
var _task := -1
var _shown := 0
var _drawn_at := 0

static var _loose: Array[int] = []       # work of sheets that were closed before it was done


func _init() -> void:
	disable_3d = true
	transparent_bg = true
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	set_process(false)


## A picture for paint(canvas_item, rect). prep, if there is one, runs on another thread first and
## must not touch any nodes.
func add(paint: Callable, prep := Callable()) -> TextureRect:
	var d := Control.new()
	d.visible = false
	d.clip_contents = true
	d.material = InkSample.PaperGrain.material()
	d.draw.connect(func(): paint.call(d, Rect2(Vector2.ZERO, cell)))
	add_child(d)
	_drawers.append(d)
	if prep.is_valid():
		_preps.append(prep)
	var t := AtlasTexture.new()
	t.atlas = get_texture()
	_cells.append(t)
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.material = InkSample.unmultiply()
	r.size = cell
	return r


## After the last add(), once it is in the tree.
func start(on: Viewport) -> void:
	if _drawers.is_empty():
		return
	_k = 2.0 * clampf(on.get_stretch_transform().get_scale().x, 1.0, 2.0)
	# Whole pixels per cell and some air between them, so no sample bleeds into the next.
	var px := (cell * _k).ceil()
	var step := px + Vector2(4, 4)
	size = Vector2i(step * Vector2(mini(cols, _drawers.size()), ceili(float(_drawers.size()) / cols)))
	for i in _drawers.size():
		var at := Vector2(i % cols, i / cols) * step
		_drawers[i].position = at
		_drawers[i].size = cell
		_drawers[i].scale = Vector2(_k, _k)
		_cells[i].region = Rect2(at, px)
	for t in _loose.duplicate():
		if WorkerThreadPool.is_group_task_completed(t):
			WorkerThreadPool.wait_for_group_task_completion(t)
			_loose.erase(t)
	if not _preps.is_empty():
		var jobs := _preps
		_task = WorkerThreadPool.add_group_task(func(i: int): jobs[i].call(), jobs.size(), -1, true)
	set_process(true)


func _process(_dt: float) -> void:
	if _task >= 0:
		if not WorkerThreadPool.is_group_task_completed(_task):
			return
		WorkerThreadPool.wait_for_group_task_completion(_task)
		_task = -1
	if _shown >= _drawers.size():
		# The picture stays. What drew it would only be drawn again whenever the window opens.
		if Engine.get_frames_drawn() > _drawn_at + 2:
			for d in _drawers:
				d.queue_free()
			_drawers.clear()
			set_process(false)
		return
	for i in mini(PER_FRAME, _drawers.size() - _shown):
		_drawers[_shown].visible = true
		_shown += 1
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_drawn_at = Engine.get_frames_drawn()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		_loose.append(_task)
