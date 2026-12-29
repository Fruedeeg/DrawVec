extends Node2D
## The margins around the pages of a PDF: how wide they are, their paper and its pattern, and the
## room they take between the pages. Lies below the pages, so a margin never covers one.

const Papers := preload("res://papers.gd")

const MOST := 5.0
const LIKE_PAGE := -1                    # the pattern of the paper around the pages
const USUAL_COLOR := Color(0.99, 0.99, 0.985)
const USUAL_LINES := Color(0.62, 0.62, 0.66, 0.45)

## All of them as parts of the width or height of the page
var left := 0.0
var right := 0.0
var top := 0.0
var bottom := 0.0
var color := USUAL_COLOR
var pattern := 0
var lines := USUAL_LINES
var spacing := 32.0
var thick := 1.0
## Pages keep far enough apart for their margins
var room := true
## The margins there is room for right now: left, right, top, bottom
var laid := Vector4.ZERO

## What new notes get, and notes from before margins were saved with them
static var usual := {}

var _c: Control                          # the canvas
var _mat: ShaderMaterial
static var _shader: Shader


func setup(canvas: Control) -> void:
	_c = canvas
	if _shader == null:
		_shader = Shader.new()
		# UV is the place on the page, counted from its corner. COLOR.r is 1 for the paper and 0 for its edge.
		_shader.code = """
shader_type canvas_item;
uniform vec4 paper_col;
uniform vec4 grid_col;
uniform vec4 edge_col;
uniform int kind = 0;
uniform float step_world = 32.0;
uniform float line_scale = 1.0;
uniform float view_zoom = 1.0;
""" + Papers.SHADER_ALL + """
void fragment() {
	float a = grid_col.a * paper_lines(kind, UV, step_world, view_zoom, line_scale);
	COLOR = vec4(mix(edge_col.rgb, mix(paper_col.rgb, grid_col.rgb, a), step(0.5, COLOR.r)), 1.0);
}
"""
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	material = _mat
	draw.connect(_paint)


static func forget() -> void:
	_shader = null


func any() -> bool:
	return left > 0.001 or right > 0.001 or top > 0.001 or bottom > 0.001


func around(page: Rect2) -> Rect2:
	return page.grow_individual(page.size.x * left, page.size.y * top, page.size.x * right, page.size.y * bottom)


## The parts of the margin next to a page, a little below its edge so that no gap shows
func parts(page: Rect2, under := 0.0) -> Array[Rect2]:
	var o := around(page)
	var p := page.grow(-under)
	var out: Array[Rect2] = []
	if top > 0.001:
		out.append(Rect2(o.position, Vector2(o.size.x, p.position.y - o.position.y)))
	if bottom > 0.001:
		out.append(Rect2(o.position.x, p.end.y, o.size.x, o.end.y - p.end.y))
	if left > 0.001:
		out.append(Rect2(o.position.x, page.position.y, p.position.x - o.position.x, page.size.y))
	if right > 0.001:
		out.append(Rect2(p.end.x, page.position.y, o.end.x - p.end.x, page.size.y))
	return out


func kind() -> int:
	return int(_c.grid_type) if pattern == LIKE_PAGE else pattern


func gap_lines() -> float:
	return maxf(4.0, _c.grid_spacing if pattern == LIKE_PAGE else spacing)


func line_scale() -> float:
	return _c.grid_line_scale if pattern == LIKE_PAGE else thick


func line_color() -> Color:
	return _c.grid_color if pattern == LIKE_PAGE else lines


## Paper, lines and the edge to the page. dark: as they look on dark pages
func colors(dark: bool) -> Array[Color]:
	var p := color
	var l := line_color()
	if dark:
		if p.get_luminance() > 0.45:
			p = _c.dark_adapt_color(p)
		if l.get_luminance() < 0.45:
			l = Color(_c.dark_adapt_color(l), clampf(l.a, 0.18, 0.75))
	var edge := p.lerp(Color(0.45, 0.52, 0.62) if p.get_luminance() > 0.4 else Color(0.75, 0.8, 0.88), 0.32)
	return [p, l, edge]


func _paint() -> void:
	if any():
		_c._draw_margins(self)


## z: pixels for one unit of the page, at: from the page to the screen
func paint_page(on: CanvasItem, page: Rect2, view: Rect2, at: Callable, z: float) -> void:
	for r in parts(page, 2.0 / z):
		var s := r.intersection(view)
		if s.size.x > 0.0 and s.size.y > 0.0:
			_quad(on, s, page.position, at, Color.WHITE)
	# The edge of the page
	var w := maxf(1.0, 1.2 / z)
	var o := around(page)
	for e: Array in [[left, Rect2(page.position.x - w, page.position.y, w, page.size.y)], [right, Rect2(page.end.x, page.position.y, w, page.size.y)],
			[top, Rect2(o.position.x, page.position.y - w, o.size.x, w)], [bottom, Rect2(o.position.x, page.end.y, o.size.x, w)]]:
		var s := (e[1] as Rect2).intersection(view.grow(w))
		if e[0] > 0.001 and s.size.x > 0.0 and s.size.y > 0.0:
			_quad(on, s, page.position, at, Color.BLACK)


func _quad(on: CanvasItem, r: Rect2, corner: Vector2, at: Callable, c: Color) -> void:
	var pts: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	for q: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		pts.append(at.call(q))
		uvs.append(q - corner)
	on.draw_primitive(pts, PackedColorArray([c, c, c, c]), uvs)


func update_look(z: float, dark: bool, mat: ShaderMaterial = null) -> void:
	var m := _mat if mat == null else mat
	var c := colors(dark)
	m.set_shader_parameter("paper_col", c[0])
	m.set_shader_parameter("grid_col", c[1])
	m.set_shader_parameter("edge_col", c[2])
	m.set_shader_parameter("kind", kind())
	m.set_shader_parameter("step_world", gap_lines())
	m.set_shader_parameter("line_scale", line_scale())
	m.set_shader_parameter("view_zoom", z)


func own_material() -> ShaderMaterial:
	return _mat.duplicate()


# ---------------------------------------------------------------- Saving

func now_laid() -> Vector4:
	return Vector4(left, right, top, bottom) if room else Vector4.ZERO


## What is saved with a note beside the older left, right and bottom
func to_dict() -> Dictionary:
	return {"top": snappedf(top, 0.0001), "color": color.to_html(false), "pattern": pattern, "lines": lines.to_html(true), "spacing": spacing, "thick": thick,
		"room": room, "laid": [laid.x, laid.y, laid.z, laid.w]}


func from_dict(d: Dictionary) -> void:
	top = clampf(float(d.get("top", 0.0)), 0.0, MOST)
	color = Color.html(str(d["color"])) if Color.html_is_valid(str(d.get("color", ""))) else USUAL_COLOR
	pattern = clampi(int(d.get("pattern", 0)), LIKE_PAGE, Papers.NAMES.size() - 1)
	lines = Color.html(str(d["lines"])) if Color.html_is_valid(str(d.get("lines", ""))) else USUAL_LINES
	spacing = clampf(float(d.get("spacing", 32.0)), 4.0, 200.0)
	thick = clampf(float(d.get("thick", 1.0)), 0.4, 4.0)
	room = bool(d.get("room", true))
	var l: Variant = d.get("laid")
	laid = Vector4(l[0], l[1], l[2], l[3]) if l is Array and l.size() == 4 else Vector4.ZERO


## From a saved note
func read(d: Dictionary) -> void:
	var from := d if d.get("pdf_look") is Dictionary and not (d["pdf_look"] as Dictionary).is_empty() else usual
	for side: String in ["left", "right", "bottom"]:
		set(side, clampf(float(from.get("pdf_margin_" + side, 0.0)), 0.0, MOST))
	from_dict(from["pdf_look"] if from.get("pdf_look") is Dictionary else {})


## The margins from the settings
static func set_usual(s: Dictionary) -> void:
	usual = {}
	for k: String in ["pdf_margin_left", "pdf_margin_right", "pdf_margin_bottom", "pdf_look"]:
		if s.has(k):
			usual[k] = s[k]


func key() -> Array:
	return [left, right, top, bottom, color, pattern, lines, spacing, thick, room, laid]
