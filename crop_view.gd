extends Control
## Cropping a picture right on the page. The picture itself stays whole, so the rest can be brought back.

var c: Control
var img: NoteImage
var _full: Texture2D
var _all := Rect2()                      # the whole picture and the part that stays, around the middle it has now
var _keep := Rect2()
var _grab := Vector2i.ZERO
var _moving := false
var _held := false
var _last := Vector2.ZERO
var _bar: PanelContainer


static func open(canvas: Control, what: NoteImage) -> void:
	var whole: Texture2D = what.texture
	var v: Control = new()
	if what.texture is AtlasTexture:
		whole = (what.texture as AtlasTexture).atlas
	elif what.is_cropped():
		# Only the part that shows is loaded. The rest joins as soon as it is read.
		var path: String = canvas._get_note_base_dir().path_join(what.rel_path)
		if not FileAccess.file_exists(path):
			return
		whole = null
		var box: Array = v._box
		v._task = WorkerThreadPool.add_task(func():
			var im := Image.load_from_file(path)
			if im != null and not im.is_empty() and not im.is_compressed():
				im.generate_mipmaps()
			box.append(im))
	v.c = canvas
	v.img = what
	v._full = whole
	var size_all := what.rect.size / what.crop.size
	v._keep = Rect2(-what.rect.size * 0.5, what.rect.size)
	v._all = Rect2(v._keep.position - what.crop.position * size_all, size_all)
	canvas.straighten()
	canvas.add_child(v)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	grab_focus()
	# A snapshot goes back to what was selected, any other picture to all of it.
	_bar = c.make_bar([["close", "Cancel", _close], ["image", "Original Picture" if img.snap.has_area() else "Whole Picture", func():
		_keep = _all if not img.snap.has_area() else Rect2(_all.position + img.snap.position * _all.size, img.snap.size * _all.size)
		queue_redraw()
	], ["check", "Crop", _done]])
	preload("res://sure.gd").red(_bar.get_child(0).get_child(0))
	_dark = Node2D.new()
	_dark.show_behind_parent = true
	_dark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_dark.material = c._dark_img_mat
	_dark.draw.connect(_draw_dark)
	add_child(_dark)
	_bar.reparent(self, false)
	_bar.visible = true
	_place()
	resized.connect(_place)
	set_process(_task >= 0)


var _task := -1
const PictureLook := preload("res://picture_look.gd")
const PdfLook := preload("res://pdf_look.gd")
var _dark: Node2D                        # a picture that is dark on the page stays dark while it is cropped
var _box: Array = []                     # the whole picture, once it is read


func _process(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_take_whole()


func _take_whole() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not _box.is_empty() and _box[0] != null and not (_box[0] as Image).is_empty():
		_full = ImageTexture.create_from_image(_box[0])
	_box.clear()
	set_process(false)
	queue_redraw()


func _exit_tree() -> void:
	if _task >= 0:
		c._bg_save_tasks.append(_task)
		_task = -1


func _place() -> void:
	_bar.reset_size()
	var m := _bar.get_combined_minimum_size()
	var low := 0.0
	for p in _corners(_all):
		low = maxf(low, p.y)
	_bar.position = Vector2(clampf(_to_screen(Vector2.ZERO).x - m.x * 0.5, 8.0, maxf(8.0, size.x - m.x - 8.0)), clampf(low + 18.0, 60.0, maxf(60.0, size.y - m.y - 16.0))).round()


func _to_screen(p: Vector2) -> Vector2:
	return c.to_screen(img.rect.get_center() + p.rotated(img.rotation))


func _to_pic(s: Vector2) -> Vector2:
	return (c.to_world(s) - img.rect.get_center()).rotated(-img.rotation)


func _corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([_to_screen(r.position), _to_screen(Vector2(r.end.x, r.position.y)), _to_screen(r.end), _to_screen(Vector2(r.position.x, r.end.y))])


# How it looks on a dark page: [picture, list], see PictureLook. Empty: as it is
func _look() -> Array:
	var list: Array = c.picture_list(img)
	if list.is_empty():
		return []
	if list[0][1] == PdfLook.READY:
		return [img.night, []]
	if _full == null:
		return [null, list]
	if img.is_cropped() and img.dark_look != NoteImage.Look.LIKE_INK:
		# What is known is about the part that shows.
		var all: Variant = PictureLook.of(_full, queue_redraw)
		list = all if all is Array and not all.is_empty() else [[PictureLook.ALL, PictureLook.PAGE]]
	return [_full, list]


func _draw_dark() -> void:
	var look := _look()
	if look.is_empty():
		return
	_dark.draw_set_transform_matrix(Transform2D(img.rotation, Vector2(c.zoom, c.zoom), 0.0, _to_screen(Vector2.ZERO)))
	if look[0] == null:
		PictureLook.draw(_dark, img.texture, Rect2(_all.position + img.crop.position * _all.size, img.crop.size * _all.size), look[1])
	elif (look[1] as Array).is_empty():
		_dark.draw_texture_rect(look[0], _all, false)
	else:
		PictureLook.draw(_dark, look[0], _all, look[1])


func _draw() -> void:
	_dark.queue_redraw()
	var k := _corners(_keep)
	if not _look().is_empty():
		# Everything around the part that stays gets dimmer.
		var far: float = (size.x + size.y) * 2.0 / c.zoom + _all.size.x + _all.size.y
		for r: Rect2 in [Rect2(_keep.position.x - far, _keep.position.y - far, _keep.size.x + far * 2.0, far), Rect2(_keep.position.x - far, _keep.end.y, _keep.size.x + far * 2.0, far),
				Rect2(_keep.position.x - far, _keep.position.y, far, _keep.size.y), Rect2(_keep.end.x, _keep.position.y, far, _keep.size.y)]:
			draw_colored_polygon(_corners(r), Color(0, 0, 0, 0.55))
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.35))
		var whole := _corners(_all)
		if _full != null:
			var a := (_keep.position - _all.position) / _all.size
			var b := (_keep.end - _all.position) / _all.size
			draw_polygon(whole, PackedColorArray([Color(0.45, 0.45, 0.45)]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), _full)
			draw_polygon(k, PackedColorArray([Color.WHITE]), PackedVector2Array([a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]), _full)
		else:
			draw_colored_polygon(whole, Color(0.4, 0.4, 0.4))
			var had := _corners(Rect2(_all.position + img.crop.position * _all.size, img.crop.size * _all.size))
			draw_polygon(had, PackedColorArray([Color.WHITE]), PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]), img.texture)
	if _held:
		for i in [1, 2]:
			var t: float = i / 3.0
			draw_line(k[0].lerp(k[1], t), k[3].lerp(k[2], t), Color(1, 1, 1, 0.5), 1.0, true)
			draw_line(k[0].lerp(k[3], t), k[1].lerp(k[2], t), Color(1, 1, 1, 0.5), 1.0, true)
	var acc: Color = c._get_sel_accent(1.0)
	draw_polyline(PackedVector2Array([k[0], k[1], k[2], k[3], k[0]]), acc, 2.0, true)
	for h in _handles():
		draw_circle(h[1], 8.0, Color.WHITE, true, -1.0, true)
		draw_circle(h[1], 5.5, acc, true, -1.0, true)


func _handles() -> Array:
	var out: Array = []
	for y in [-1, 0, 1]:
		for x in [-1, 0, 1]:
			if x != 0 or y != 0:
				out.append([Vector2i(x, y), _to_screen(_keep.get_center() + _keep.size * 0.5 * Vector2(x, y))])
	return out


func _gui_input(ev: InputEvent) -> void:
	accept_event()
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT or ev is InputEventScreenTouch:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if ev.pressed:
			_last = _to_pic(ev.position)
			_grab = Vector2i.ZERO
			var least := 30.0
			for h in _handles():
				var d: float = ev.position.distance_to(h[1])
				if d < least:
					least = d
					_grab = h[0]
			_moving = _grab == Vector2i.ZERO and _keep.has_point(_last)
			_held = _moving or _grab != Vector2i.ZERO
		else:
			_held = false
		queue_redraw()
	elif (ev is InputEventMouseMotion or ev is InputEventScreenDrag) and _held:
		if ev.device == InputEvent.DEVICE_ID_EMULATION:
			return
		var p := _to_pic(ev.position)
		var by := p - _last
		_last = p
		var small := minf(16.0 / c.zoom, minf(_all.size.x, _all.size.y) * 0.5)
		if _moving:
			_keep.position = (_keep.position + by).clamp(_all.position, _all.end - _keep.size)
		else:
			var a := _keep.position
			var b := _keep.end
			if _grab.x < 0:
				a.x = clampf(p.x, _all.position.x, b.x - small)
			elif _grab.x > 0:
				b.x = clampf(p.x, a.x + small, _all.end.x)
			if _grab.y < 0:
				a.y = clampf(p.y, _all.position.y, b.y - small)
			elif _grab.y > 0:
				b.y = clampf(p.y, a.y + small, _all.end.y)
			_keep = Rect2(a, b - a)
		queue_redraw()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed:
		if ev.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			_done()
			get_viewport().set_input_as_handled()
		elif ev.keycode == KEY_ESCAPE:
			_close()
			get_viewport().set_input_as_handled()


func _done() -> void:
	_take_whole()
	if _full == null:
		_close()
		return
	var part := Rect2((_keep.position - _all.position) / _all.size, _keep.size / _all.size)
	var rect := Rect2(img.rect.get_center() + _keep.get_center().rotated(img.rotation) - _keep.size * 0.5, _keep.size)
	c.crop_image(img, part, rect, _full)
	_close()


func _close() -> void:
	queue_free()
