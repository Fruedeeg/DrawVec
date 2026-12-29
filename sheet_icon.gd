extends Texture2D
## An icon that is a small picture. It is scaled once to the pixels of the screen it covers, and not at
## all when it nearly fits as it is, so it stays as sharp as it can be.

const PixelIcon := preload("res://pixel_icon.gd")

var _side := 16.0
var _img: Image
var _done := {}                          # width in screen pixels -> texture


static func make(img: Image, size_px: float) -> Texture2D:
	var t := new()
	t._side = size_px
	t._img = img
	return t


func _fitting() -> ImageTexture:
	var px := roundi(_side * PixelIcon._density())
	if absf(float(px) / _img.get_width() - 1.0) < 0.16:
		px = _img.get_width()
	if not _done.has(px):
		var i := _img
		if px != _img.get_width():
			i = _img.duplicate()
			i.resize(px, px, Image.INTERPOLATE_LANCZOS if px < _img.get_width() else Image.INTERPOLATE_CUBIC)
		_done[px] = ImageTexture.create_from_image(i)
	return _done[px]


func _get_width() -> int:
	return roundi(_side)


func _get_height() -> int:
	return roundi(_side)


func _has_alpha() -> bool:
	return true


func _draw(ci: RID, pos: Vector2, modulate: Color, _transpose: bool) -> void:
	_paint(ci, Rect2(pos, Vector2(_side, _side)), modulate)


func _draw_rect(ci: RID, rect: Rect2, _tile: bool, modulate: Color, _transpose: bool) -> void:
	_paint(ci, rect, modulate)


func _draw_rect_region(ci: RID, rect: Rect2, _src: Rect2, modulate: Color, _transpose: bool, _clip_uv: bool) -> void:
	_paint(ci, rect, modulate)


func _paint(ci: RID, rect: Rect2, modulate: Color) -> void:
	var on := PixelIcon._density()
	var t := _fitting()
	var sz := Vector2(t.get_size()) / on
	var at := ((rect.position + (rect.size - sz) * 0.5) * on).round() / on
	RenderingServer.canvas_item_add_texture_rect(ci, Rect2(at, sz), t.get_rid(), false, modulate)
