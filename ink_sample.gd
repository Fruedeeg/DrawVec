extends Control
## A smooth-edged preview of what a tool draws. Panels have no antialiasing for ink, so the
## sample is drawn once at a higher resolution and shown scaled down.

const PaperGrain := preload("res://paper_grain.gd")

var _vp: SubViewport
var _pen: Control
var _paint := Callable()

static var _mat: ShaderMaterial


static func unmultiply() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		# The picture has its alpha multiplied in; undo that so fading the panel works as usual.
		_mat.shader.code = "shader_type canvas_item;\nvarying vec4 tint;\nvoid vertex() { tint = COLOR; }\nvoid fragment() { vec4 t = texture(TEXTURE, UV); COLOR = vec4(t.rgb / max(t.a, 0.001), t.a) * tint; }\n"
	return _mat


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	material = unmultiply()
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.transparent_bg = true
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	_pen = Control.new()
	_pen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pen.material = PaperGrain.material()
	_vp.add_child(_pen)
	_pen.draw.connect(func():
		if _paint.is_valid():
			_paint.call(_pen, Rect2(Vector2.ZERO, size))
	)
	resized.connect(refresh)


## paint(canvas_item, rect) draws the sample.
func show_with(paint: Callable) -> void:
	_paint = paint
	refresh()


func refresh() -> void:
	if size.x < 2.0 or size.y < 2.0 or not is_inside_tree():
		return
	var k := 2.0 * clampf(get_viewport().get_stretch_transform().get_scale().x, 1.0, 2.0)
	_vp.size = Vector2i((size * k).ceil())
	_pen.scale = Vector2(k, k)
	_pen.queue_redraw()
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()


func _ready() -> void:
	refresh()


func _draw() -> void:
	draw_texture_rect(_vp.get_texture(), Rect2(Vector2.ZERO, size), false)
