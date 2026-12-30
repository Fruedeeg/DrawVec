extends RefCounted
## Where a dark page shows something in its own colors: photos, heat maps, pictures.
##
## Ink on a dark page is turned light. On a photo that would be wrong, because the photo is the same as on a light page:
## what was written on it is best seen in the color it was written in. So there is a small picture of the view, white
## where such a thing is, and the shaders of the ink look into it.

const PdfLook := preload("res://pdf_look.gd")
const PictureLook := preload("res://picture_look.gd")
const PdfTwins := preload("res://pdf_twins.gd")
const SMALLER := 4.0

const CODE := """
		COLOR = vec4(1.0, 1.0, 1.0, much * (1.0 - _paper_like(photo) * smoothstep(0.02, 0.3, grid.g)));
	} else {
		vec4 s = textureGrad(TEXTURE, UV, dx, dy);
		float on = 0.0;
		if (_v_mod.a < 0.75 && _v_mod.r < 1.5) {
			on = _v_mod.a > 0.2 && _v_mod.a < 0.3 ? 1.0 - _paper_like(s.rgb * _v_mod.rgb * 8.0) : 0.0;
		} else if (_v_mod.r < 1.5) {
			on = s.a;                      // a picture that stays as it is
		} else if (_v_mod.r < 2.5 || (_v_mod.r > 4.5 && _v_mod.r < 5.5)) {
			on = 1.0;
		} else if (_v_mod.r < 4.5) {
			on = 1.0 - _paper_like(s.rgb);
		}
		COLOR = vec4(vec3(on), 1.0);
	}
}
"""

static var _shader: Shader

var on := false                  # is there anything like that in view?
var _c: InkCanvas
var _view: SubViewport
var _node: Node2D
var _told := false


func _init(c: InkCanvas) -> void:
	_c = c


func texture() -> Texture2D:
	return _view.get_texture() if _view != null else null


## The page is about to be painted again.
func soon() -> void:
	if not _c.dark_mode or not _c.is_inside_tree():
		_tell(false)
		return
	var any := false
	var view := _c._visible_world_rect()
	for img in _seen(view):
		if _has(img):
			any = true
			break
	if any:
		if _view == null:
			_make()
		var s := Vector2i((_c.view_px / SMALLER).ceil()).max(Vector2i.ONE * 2)
		if _view.size != s:
			_view.size = s
		_view.size_2d_override = Vector2i(_c.view_px.round()).max(Vector2i.ONE)
		_node.queue_redraw()
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	_tell(any)


func _tell(now: bool) -> void:
	if on == now and _told:
		return
	on = now
	_told = true
	for m: ShaderMaterial in [_c._ink_dark_mat, _c._sel_dark_mat, _c._hl_dark_mat]:
		if m != null:
			dress(m)
	if _c._stack != null:
		_c._stack.soon()


func dress(m: ShaderMaterial) -> void:
	m.set_shader_parameter("kept_on", 1.0 if on else 0.0)
	if on:
		m.set_shader_parameter("kept_mask", _view.get_texture())


## How light it is at a place that keeps its colors, less than 0 for any other place
func light_at(at: Vector2) -> float:
	var spot := Rect2(at, Vector2.ZERO).grow(0.01)
	var all := _seen(spot)
	all.reverse()
	for img in all:
		var q := (at - img.rect.get_center()).rotated(-img.rotation) / img.rect.size + Vector2(0.5, 0.5)
		if not Rect2(0, 0, 1, 1).has_point(q) or not _has(img):
			continue
		if not img.is_pdf_page:
			return PictureLook.light_at(img.texture, q)
		if img.dark_look != NoteImage.Look.KEEP:
			var l := PdfTwins.light_at(img.pdf_global_path, img.pdf_page_index, _c._dark_stamp, q)
			if not is_nan(l):
				return l if l >= 0.0 else -1.0
		var v := PdfLook.light_at(img.pdf_global_path, img.pdf_page_index, q)
		if v >= 0.0 or img.dark_look == NoteImage.Look.KEEP:
			return absf(v) if absf(v) > 0.001 else 0.95
	return -1.0


func _make() -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type canvas_item;\n" + PdfLook.SAMPLE + """
float _paper_like(vec3 c) {
	return smoothstep(0.55, 0.90, min(c.r, min(c.g, c.b))) * (1.0 - smoothstep(0.08, 0.20, _spread(c)));
}

void fragment() {
""" + PdfLook._layer_code() + CODE
	_view = SubViewport.new()
	_view.disable_3d = true
	_view.gui_disable_input = true
	_view.size_2d_override_stretch = true
	_view.transparent_bg = true
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_node = Node2D.new()
	_node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var m := ShaderMaterial.new()
	m.shader = _shader
	_node.material = m
	_node.draw.connect(_draw)
	_view.add_child(_node)
	_c.add_child(_view)


func _seen(view: Rect2) -> Array[NoteImage]:
	var out: Array[NoteImage] = []
	_c._ensure_render_batches()
	var rows := _c._find_pdf_page_range(view.position.y, view.end.y)
	for i in range(rows.x, rows.y):
		if view.intersects(_c._cached_pdf_pages[i].get_bounds()):
			out.append(_c._cached_pdf_pages[i])
	for img in _c._cached_non_pdf_images:
		if view.intersects(img.get_bounds()):
			out.append(img)
	return out


func _has(img: NoteImage) -> bool:
	if img.texture == null:
		return false
	if not img.is_pdf_page:
		return _c.picture_list(img).is_empty() and PictureLook.is_solid(img.texture)
	if img.dark_look == NoteImage.Look.KEEP:
		return true
	var s := PdfTwins.shade(img.pdf_global_path, img.pdf_page_index, _c._dark_stamp)
	if s != null:
		return s.any
	if not _c.pdf_look["photos"]:
		return false
	if img.texture.has_meta("photos"):
		return true
	var list: Variant = PdfLook.kept(img.pdf_global_path, img.pdf_page_index)
	return list is Array and list.any(func(k: Array) -> bool: return (k[1] as Color).r > 1.5 and (k[1] as Color).r < 5.5 or k[1] == PdfLook.LIT and k[4] < 0.3 and k[4] > 0.2)


func _has_shade(img: NoteImage) -> bool:
	return PdfTwins.shade(img.pdf_global_path, img.pdf_page_index, _c._dark_stamp) != null


func _draw() -> void:
	var to := Transform2D(Vector2(_c.zoom, 0), Vector2(0, _c.zoom), -_c._render_origin() * _c.zoom)
	for img in _seen(_c._visible_world_rect()):
		if not _has(img):
			continue
		_node.draw_set_transform_matrix(to * Transform2D(img.rotation, img.rect.get_center()))
		var r := Rect2(-img.rect.size * 0.5, img.rect.size)
		if img.is_pdf_page and img.dark_look == NoteImage.Look.KEEP:
			_node.draw_texture_rect(img.texture, r, false, PdfLook.KEEP)
		elif img.is_pdf_page and _has_shade(img):
			_node.draw_texture_rect(PdfTwins.shade(img.pdf_global_path, img.pdf_page_index, _c._dark_stamp).mask, r, false)
		elif img.is_pdf_page:
			_c._draw_pdf_photos(_node, img, img.texture, r)
		else:
			_node.draw_texture_rect(img.texture, r, false)
