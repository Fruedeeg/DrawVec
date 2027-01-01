extends RefCounted
## Turns painted strokes into pictures, for files that know nothing of our shaders, such as PDFs.
##
## Strokes that lie on each other come in one picture, because their colors mix. Many pictures share one
## large sheet, so a page full of pencil writing takes a few frames.

const Paint := preload("res://paint.gd")

const SHEET := 2048
const BIG := 4096                 # for drawings that fill a page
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


## Sorts painted strokes into groups that lie on each other, so their colors can mix in one picture.
## Something else between two of them that they touch keeps them apart, or the order would change.
static func groups(items: Array, painted: Callable) -> Array:
	const CELL := 8.0
	var out := []            # [strokes, rect, number of the first item]
	var where := {}          # cell -> the group that has ink there
	var others := []         # [number, rect] of everything that isn't painted
	var order := {}
	for no in items.size():
		var it = items[no]
		order[it] = no
		if not (it is Stroke and painted.call(it)):
			others.append([no, it.bounds if it is Stroke else it.get_bounds()])
			continue
		var s: Stroke = it
		var cells := {}
		var r := maxf(1.0, s.full_width() * 0.5)
		var was := s.points[0] if not s.points.is_empty() else s.bounds.position
		for p in s.points:
			var steps := maxi(1, ceili(p.distance_to(was) / CELL))
			for k in steps:
				var q := p.lerp(was, float(k) / steps)
				for y in range(floori((q.y - r) / CELL), floori((q.y + r) / CELL) + 1):
					for x in range(floori((q.x - r) / CELL), floori((q.x + r) / CELL) + 1):
						cells[Vector2i(x, y)] = true
			was = p
		var mine := [[s], s.bounds, no]
		var met := {}
		for c: Vector2i in cells:
			if where.has(c):
				met[_top(out, where[c])] = true
		var joined := met.keys()
		joined.sort()
		var at := out.size()
		for g: int in joined:
			var rect: Rect2 = out[g][1].merge(mine[1])
			var first: int = mini(out[g][2], mine[2])
			if others.any(func(o: Array) -> bool: return o[0] > first and rect.intersects(o[1])):
				continue
			mine = [out[g][0] + mine[0], rect, first]
			out[g] = at
		out.append(mine)
		for c: Vector2i in cells:
			where[c] = at
	return out.filter(func(g) -> bool: return g is Array).map(func(g: Array) -> Array:
		g[0].sort_custom(func(a: Stroke, b: Stroke) -> bool: return order[a] < order[b])
		return g[0])


# Groups that went into another one point to it.
static func _top(out: Array, at: int) -> int:
	while out[at] is int:
		at = out[at]
	return at


## Calls got(strokes, area, pixels, alpha) for every group: pixels is RGB8, alpha L8. For groups of
## nothing but glazes alpha is null and the picture has to be multiplied with what is below.
## sharp: pixels per unit of the page.
static func take(canvas: Node, sets: Array, sharp: float, got: Callable) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for glaze: bool in [false, true]:
		var left := []
		for g: Array in sets:
			if g.all(func(s: Stroke) -> bool: return s.is_glaze()) == glaze:
				var r := Rect2()
				for s: Stroke in g:
					s.ensure_mesh()
					var one := _area(s)
					r = one if r.size == Vector2.ZERO else r.merge(one)
				if r.size.x > 0.01 and r.size.y > 0.01:
					var most := BIG if maxf(r.size.x, r.size.y) * sharp > SHEET - 2 * GAP else SHEET
					left.append([g, r, minf(sharp, (most - 2.0 * GAP) / maxf(r.size.x, r.size.y))])
		# Similar heights next to each other waste the least room.
		left.sort_custom(func(a: Array, b: Array) -> bool: return a[1].size.y * a[2] > b[1].size.y * b[2])
		while not left.is_empty():
			var side := SHEET
			for x: Array in left:
				if maxf(x[1].size.x, x[1].size.y) * x[2] > SHEET - 2 * GAP:
					side = BIG
			var sheet := []
			var rest := []
			var at := Vector2i(GAP, GAP)
			var row := 0
			var wide := 0
			for x: Array in left:
				var px := Vector2i((x[1].size * x[2]).ceil())
				if at.x + px.x + GAP > side:
					at = Vector2i(GAP, at.y + row + GAP)
					row = 0
				if at.y + px.y + GAP > side and not (sheet.is_empty() and at.y == GAP):
					rest.append(x)
					continue
				sheet.append(x + [Rect2i(at, px)])
				at.x += px.x + GAP
				row = maxi(row, px.y)
				wide = maxi(wide, at.x)
			left = rest
			await _take_sheet(canvas, sheet, Vector2i(mini(side, wide), mini(side, at.y + row + GAP)), glaze, got)


static func _picture(size: Vector2i) -> SubViewport:
	var vp := SubViewport.new()
	vp.size = size
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	return vp


# The same way a page is put together, see SS_RESOLVE_BODY_GLSL in ink_canvas.gd.
static func _take_sheet(canvas: Node, sheet: Array, size: Vector2i, glaze: bool, got: Callable) -> void:
	var ink := _picture(size)
	ink.transparent_bg = true
	ink.msaa_2d = Viewport.MSAA_4X
	var clear := _picture(size)
	clear.msaa_2d = Viewport.MSAA_4X
	if size.x * size.y > 6_000_000 and OS.get_name() in ["iOS", "Android"]:
		# Four times as smooth would take close to a gigabyte at this size.
		ink.msaa_2d = Viewport.MSAA_2X
		clear.msaa_2d = Viewport.MSAA_2X
	clear.transparent_bg = true
	clear.use_hdr_2d = true
	# Ink and glazes take turns: [on the sheet, stroke] for each turn, the even ones are ink.
	var turns := []
	for x: Array in sheet:
		var turn := 0
		for s: Stroke in x[0]:
			if s.is_glaze() != (turn % 2 == 1):
				turn += 1
			while turns.size() <= turn:
				turns.append([])
			turns[turn].append([x, s])
	for i in turns.size():
		for on: SubViewport in ([clear] if i % 2 == 1 else ([ink, clear] if i > 0 else [ink])):
			var n := Node2D.new()
			n.material = Paint.stored_material(i % 2 == 1) if on == ink or i % 2 == 1 else Paint.cover_material()
			n.draw.connect(func() -> void:
				for t: Array in turns[i]:
					var x: Array = t[0]
					var s: Stroke = t[1]
					n.draw_set_transform_matrix(Transform2D(Vector2(x[2], 0.0), Vector2(0.0, x[2]), Vector2(x[3].position) - x[1].position * x[2]))
					if s.mesh != null and s.has_geometry():
						n.draw_mesh(s.mesh, null, Transform2D.IDENTITY, s.color)
					canvas._draw_stroke_extra_colors(n, s, Transform2D.IDENTITY, false, true)
			)
			on.add_child(n)
	var code := Shader.new()
	code.code = "shader_type canvas_item;\nuniform sampler2D ink : filter_nearest;\nuniform sampler2D glazes : filter_nearest;\nuniform int part = 0;\n" + Paint.Pigment.CODE + """
void fragment() {
	ivec2 at = ivec2(UV * vec2(textureSize(ink, 0)));
	vec4 k = texelFetch(ink, at, 0);
	vec3 seen = clear_seen(texelFetch(glazes, at, 0));
	if (part == 2) {
		COLOR = vec4(seen, 1.0);
	} else {
		float least = min(seen.r, min(seen.g, seen.b));
		float a = (1.0 - least) * (1.0 - k.a);
		k.rgb *= pigment_clear(seen);
		if (least < 0.999) k += vec4(pigment((seen - least) / (1.0 - least)) * a, a);
		COLOR = vec4(part == 1 ? vec3(k.a) : (k.a > 0.0 ? pigment_color(k.rgb / k.a) : vec3(0.0)), 1.0);
	}
}
"""
	var tops: Array[SubViewport] = []
	for part: int in ([2] if glaze else [0, 1]):
		var top := _picture(size)
		if part != 1:
			top.add_child(ink)
			top.add_child(clear)
		var all := ColorRect.new()
		all.size = size
		var m := ShaderMaterial.new()
		m.shader = code
		m.set_shader_parameter("part", part)
		m.set_shader_parameter("ink", ink.get_texture())
		m.set_shader_parameter("glazes", clear.get_texture())
		all.material = m
		top.add_child(all)
		canvas.add_child(top)
		tops.append(top)
	await RenderingServer.frame_post_draw
	var imgs: Array[Image] = []
	for top in tops:
		imgs.append(top.get_texture().get_image() if is_instance_valid(top) else null)
	for i in range(tops.size() - 1, -1, -1):
		if is_instance_valid(tops[i]):
			tops[i].queue_free()
	if imgs.has(null):
		return
	for x: Array in sheet:
		var spot: Rect2i = x[3]
		var rgb := imgs[0].get_region(spot)
		rgb.convert(Image.FORMAT_RGB8)
		var alpha: Image = null
		if not glaze:
			alpha = imgs[1].get_region(spot)
			alpha.convert(Image.FORMAT_L8)
		got.call(x[0], Rect2(x[1].position, Vector2(spot.size) / x[2]), rgb, alpha)
