extends RefCounted
## Turns painted strokes into pictures, for files that know nothing of our shaders, such as PDFs.
##
## Many strokes share one large sheet, so a page full of pencil writing takes a few frames.

const Paint := preload("res://paint.gd")

const SHEET := 2048
const GAP := 3


static func is_painted(s: Stroke) -> bool:
	for e: Dictionary in s.cached_extra_color_tris:
		if e.has("cust"):
			return true
	return false


static func _area(s: Stroke) -> Rect2:
	var out := Rect2()
	for list: PackedVector2Array in [s.cached_tris] + s.cached_extra_color_tris.map(func(e: Dictionary) -> PackedVector2Array: return e["tris"]):
		if list.is_empty():
			continue
		var a := list[0]
		var b := a
		for p in list:
			a = a.min(p)
			b = b.max(p)
		out = Rect2(a, b - a) if out.size == Vector2.ZERO else out.merge(Rect2(a, b - a))
	return out


## Calls got(stroke, area, pixels, alpha) for every stroke: pixels is RGB8, alpha L8. For glazes alpha is
## null and the picture has to be multiplied with what is below. sharp: pixels per unit of the page.
static func take(canvas: Node, strokes: Array, sharp: float, got: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for glaze: bool in [false, true]:
		var left := []
		for s: Stroke in strokes:
			if s.is_glaze() == glaze:
				s.ensure_mesh()
				var r := _area(s)
				if r.size.x > 0.01 and r.size.y > 0.01:
					left.append([s, r, minf(sharp, (SHEET - 2.0 * GAP) / maxf(r.size.x, r.size.y))])
		# Similar heights next to each other waste the least room.
		left.sort_custom(func(a: Array, b: Array) -> bool: return a[1].size.y * a[2] > b[1].size.y * b[2])
		while not left.is_empty():
			var sheet := []
			var rest := []
			var at := Vector2i(GAP, GAP)
			var row := 0
			for x: Array in left:
				var px := Vector2i((x[1].size * x[2]).ceil())
				if at.x + px.x + GAP > SHEET:
					at = Vector2i(GAP, at.y + row + GAP)
					row = 0
				if at.y + px.y + GAP > SHEET and not (sheet.is_empty() and at.y == GAP):
					rest.append(x)
					continue
				sheet.append(x + [Rect2i(at, px)])
				at.x += px.x + GAP
				row = maxi(row, px.y)
			left = rest
			await _take_sheet(canvas, sheet, mini(SHEET, at.y + row + GAP), glaze, got)


static func _take_sheet(canvas: Node, sheet: Array, height: int, glaze: bool, got: Callable) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(SHEET, height)
	vp.transparent_bg = not glaze
	vp.disable_3d = true
	vp.msaa_2d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if glaze:
		var white := ColorRect.new()
		white.size = vp.size
		vp.add_child(white)
	var n := Node2D.new()
	n.material = Paint.glaze_material() if glaze else Paint.material()
	n.draw.connect(func() -> void:
		for x: Array in sheet:
			var s: Stroke = x[0]
			n.draw_set_transform_matrix(Transform2D(Vector2(x[2], 0.0), Vector2(0.0, x[2]), Vector2(x[3].position) - x[1].position * x[2]))
			if s.mesh != null and s.has_geometry():
				n.draw_mesh(s.mesh, null, Transform2D.IDENTITY, s.color)
			canvas._draw_stroke_extra_colors(n, s, Transform2D.IDENTITY, false, true)
	)
	vp.add_child(n)
	var top := vp
	if not glaze:
		# Color and coverage next to each other, both without transparency.
		top = SubViewport.new()
		top.size = Vector2i(SHEET * 2, height)
		top.disable_3d = true
		top.render_target_update_mode = SubViewport.UPDATE_ONCE
		top.add_child(vp)
		var both := ColorRect.new()
		both.size = top.size
		var split := ShaderMaterial.new()
		split.shader = Shader.new()
		split.shader.code = "shader_type canvas_item;\nuniform sampler2D from : filter_nearest;\nvoid fragment() {\n\tvec4 t = texelFetch(from, ivec2(int(UV.x * %d.0) %% %d, int(UV.y * %d.0)), 0);\n\tCOLOR = vec4(UV.x < 0.5 ? (t.a > 0.0 ? clamp(t.rgb / t.a, 0.0, 1.0) : vec3(0.0)) : vec3(t.a), 1.0);\n}\n" % [SHEET * 2, SHEET, height]
		split.set_shader_parameter("from", vp.get_texture())
		both.material = split
		top.add_child(both)
	canvas.add_child(top)
	await RenderingServer.frame_post_draw
	if is_instance_valid(top):
		var img := top.get_texture().get_image()
		top.queue_free()
		if img != null:
			for x: Array in sheet:
				var spot: Rect2i = x[3]
				var rgb := img.get_region(spot)
				rgb.convert(Image.FORMAT_RGB8)
				var alpha: Image = null
				if not glaze:
					alpha = img.get_region(Rect2i(spot.position + Vector2i(SHEET, 0), spot.size))
					alpha.convert(Image.FORMAT_L8)
				got.call(x[0], Rect2(x[1].position, Vector2(spot.size) / x[2]), rgb, alpha)
