extends Control
## A picture to look at while drawing. Moved with a finger, made larger with two or the wheel. A tap
## takes the color.

signal color_tapped(c: Color)

const GRAY := "shader_type canvas_item;
uniform int steps = 0;
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	if (steps > 1) g = floor(g * float(steps) * 0.999) / float(steps - 1);
	COLOR = vec4(vec3(g), c.a);
}"

var img: Image
var tex: ImageTexture
var zoom := 1.0
var off := Vector2.ZERO
var flip := false
var look := 0                            # 0 as it is, 1 gray, 2 only a few tones
var grid := false
var _pic: Control
var _over: Control
var _down := Vector2.INF
var _moved := false
var _fingers := {}


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_pic = Control.new()
	_pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pic.draw.connect(_paint)
	add_child(_pic)
	_over = Control.new()
	_over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_paint_grid)
	add_child(_over)
	resized.connect(func(): renew())


func take(i: Image) -> void:
	img = i
	if maxi(i.get_width(), i.get_height()) > 2400:
		var k := 2400.0 / maxi(i.get_width(), i.get_height())
		i.resize(maxi(1, int(i.get_width() * k)), maxi(1, int(i.get_height() * k)))
	i.convert(Image.FORMAT_RGBA8)
	i.generate_mipmaps()
	tex = ImageTexture.create_from_image(i)
	fit()


func fit() -> void:
	zoom = 1.0
	off = Vector2.ZERO
	renew()


func set_look(l: int) -> void:
	look = l
	if l == 0:
		_pic.material = null
	else:
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = GRAY
		m.set_shader_parameter("steps", 0 if l == 1 else 4)
		_pic.material = m
	renew()


func renew() -> void:
	_pic.queue_redraw()
	_over.queue_redraw()


func _spot() -> Rect2:
	var s := Vector2(tex.get_size())
	var k := minf(size.x / s.x, size.y / s.y) * zoom
	return Rect2(size * 0.5 + off - s * k * 0.5, s * k)


func _paint() -> void:
	if tex == null:
		return
	var r := _spot()
	if flip:
		_pic.draw_set_transform(Vector2(size.x, 0), 0.0, Vector2(-1, 1))
	_pic.draw_texture_rect(tex, r, false)


func _paint_grid() -> void:
	if tex == null or not grid:
		return
	var r := _spot()
	if flip:
		r.position.x = size.x - r.end.x
	var lines := PackedVector2Array()
	for i in range(1, 4):
		lines.append_array([r.position + Vector2(r.size.x * i / 4.0, 0), r.position + Vector2(r.size.x * i / 4.0, r.size.y), r.position + Vector2(0, r.size.y * i / 4.0), r.position + Vector2(r.size.x, r.size.y * i / 4.0)])
	_over.draw_multiline(lines, Color(0, 0, 0, 0.6), 2.5)
	_over.draw_multiline(lines, Color(1, 1, 1, 0.9), 1.0)


func _zoom_at(p: Vector2, k: float) -> void:
	k = clampf(zoom * k, 0.5, 30.0) / zoom
	var q := p - size * 0.5
	if flip:
		q.x = -q.x
	off = q - (q - off) * k
	zoom *= k
	renew()


func _shift(by: Vector2) -> void:
	off += Vector2(-by.x, by.y) if flip else by
	renew()


func _gui_input(ev: InputEvent) -> void:
	if tex == null:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			_fingers[ev.index] = ev.position
		else:
			_fingers.erase(ev.index)
	elif ev is InputEventScreenDrag:
		if _fingers.size() == 2 and _fingers.has(ev.index):
			var ids: Array = _fingers.keys()
			var a: Vector2 = _fingers[ids[0]]
			var b: Vector2 = _fingers[ids[1]]
			_fingers[ev.index] = ev.position
			var a2: Vector2 = _fingers[ids[0]]
			var b2: Vector2 = _fingers[ids[1]]
			_moved = true
			_zoom_at((a2 + b2) * 0.5, a2.distance_to(b2) / maxf(a.distance_to(b), 1.0))
			_shift((a2 + b2 - a - b) * 0.5)
	elif ev is InputEventMagnifyGesture:
		_zoom_at(ev.position, ev.factor)
	elif ev is InputEventMouseButton:
		if ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and ev.pressed:
			_zoom_at(ev.position, 1.15 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15)
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_down = ev.position
				_moved = false
			else:
				if not _moved and _down != Vector2.INF:
					_take_color(ev.position)
				_down = Vector2.INF
	elif ev is InputEventMouseMotion and _down != Vector2.INF and _fingers.size() < 2:
		if not _moved and ev.position.distance_to(_down) < 8.0:
			return
		if not _moved:
			_moved = true
			_shift(ev.position - _down)
		else:
			_shift(ev.relative)
	else:
		return
	accept_event()


func _take_color(p: Vector2) -> void:
	var r := _spot()
	if flip:
		p.x = size.x - p.x
	var q := (p - r.position) / r.size * Vector2(img.get_size())
	if q.x >= 0.0 and q.y >= 0.0 and q.x < img.get_width() and q.y < img.get_height():
		color_tapped.emit(Color(img.get_pixelv(Vector2i(q)), 1.0))
