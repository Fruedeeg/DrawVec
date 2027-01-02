extends RefCounted
## Dark PDF pages that are ready to be shown.
##
## Turning a page dark takes a lot of arithmetic for every point. While a page moves over the screen, the result stays
## the same, so it gets kept: each page (or the sharp part of it when zoomed in) is painted once into a view of its own,
## and from then on that is just a picture. Until it is ready, and wherever this doesn't fit, pages are painted the long
## way. Both look the same.

const PdfLook := preload("res://pdf_look.gd")
const Tuning := preload("res://tuning.gd")
const MOST := 40_000_000       # how many points all of them may have together

class Page:
	var view: SubViewport
	var node: Node2D
	var tex: WeakRef             # the picture of the page this was made of
	var stamp := -1
	var img: NoteImage
	var part: Rect2
	var points := 0
	var used := 0                # the last frame that showed it
	var ready := false

var _c: InkCanvas
var _pages: Array[Page] = []
var _wanted: Array = []          # [texture, image, part of the page]
var _stamp := 0
var _busy: Page = null


func _init(c: InkCanvas) -> void:
	_c = c


## Another look: everything has to be painted again.
func forget() -> void:
	_stamp += 1


## Gives the memory back, when pages are light again or nobody looks at them.
func clear() -> void:
	for p in _pages:
		p.view.queue_free()
	_pages.clear()
	_wanted.clear()
	_busy = null


## The finished picture for a page, or null. wide: how many points of the screen it covers from left to right
func of(img: NoteImage, tex: Texture2D, part: Rect2, wide: float) -> Texture2D:
	var s := tex.get_size()
	if s.x > wide * 2.2 or s.x * s.y > MOST * 0.5 or s.x < 300.0 or not tex is ImageTexture or not img.is_pdf_page or Tuning.ready_pages < 0.5:
		return null    # far away it needs smaller copies of itself, which this one doesn't have
	var now := Engine.get_process_frames()
	for p in _pages:
		if p.stamp == _stamp and p.tex != null and p.tex.get_ref() == tex:
			p.used = now
			return p.view.get_texture() if p.ready else null
	if PdfLook.kept(img.pdf_global_path, img.pdf_page_index) != null and not _wanted.any(func(k: Array) -> bool: return k[0] == tex):
		_wanted.append([tex, img, part])
		_next.call_deferred()
	return null


func _next() -> void:
	if _busy != null or _wanted.is_empty() or not _c.is_inside_tree() or not _c.dark_mode:
		if not _c.dark_mode:
			_wanted.clear()
		return
	var k: Array = _wanted.pop_front()
	var tex: Texture2D = k[0]
	var need := int(tex.get_width()) * int(tex.get_height())
	var now := Engine.get_process_frames()
	# Pages that are gone or have not been seen for the longest time make room.
	var total := need
	var free: Page = null
	_pages.sort_custom(func(a: Page, b: Page) -> bool: return a.used < b.used)
	for p in _pages:
		total += p.points
	for p: Page in _pages.duplicate():
		var gone := p.stamp != _stamp or p.tex.get_ref() == null
		if gone and free == null and p.points == need:
			free = p
			total -= p.points
		elif gone or total > (MOST / 3 if _c.low_ram_mode else MOST) and p.used < now - 2:
			total -= p.points
			_pages.erase(p)
			p.view.queue_free()
	if total > MOST:
		if not _wanted.is_empty():
			_c.get_tree().create_timer(0.3).timeout.connect(_next)      # the others may be smaller, or there is room by then
		return
	if free == null:
		free = Page.new()
		free.view = SubViewport.new()
		free.view.disable_3d = true
		free.view.gui_disable_input = true
		free.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		free.node = Node2D.new()
		free.node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		free.node.draw.connect(_paint.bind(free))
		free.view.add_child(free.node)
		_c.add_child(free.view)
		_pages.append(free)
	free.tex = weakref(tex)
	free.img = k[1]
	free.part = k[2]
	free.stamp = _stamp
	free.points = need
	free.used = now
	free.ready = false
	free.view.size = Vector2i(tex.get_size())
	free.node.material = _c._pdf_dark_mat
	free.node.queue_redraw()
	free.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_busy = free
	RenderingServer.frame_post_draw.connect(_done.bind(free), CONNECT_ONE_SHOT)


func _paint(p: Page) -> void:
	var tex: Texture2D = p.tex.get_ref() if p.tex != null else null
	if tex == null:
		return
	var all := Rect2(Vector2.ZERO, tex.get_size())
	p.node.draw_texture_rect(tex, all, false, PdfLook.page(all.size.x / p.part.size.x))
	_c._draw_pdf_photos(p.node, p.img, tex, all, p.part)


func _done(p: Page) -> void:
	p.ready = true
	p.img = null
	if _busy == p:
		_busy = null
	if not _wanted.is_empty():
		_next.call_deferred()
