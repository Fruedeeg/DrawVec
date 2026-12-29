extends Texture2D
## An icon made of square pixels. It is drawn as rectangles, and each of its pixels covers a whole
## number of screen pixels, so it stays sharp at every interface size. A scaled picture blurs.
## All icons of a set have the same grid and, at ordinary sizes, the same size of pixel, whatever
## size was asked for: pixels of different sizes next to each other are what makes pixel art look wrong.

## White check with a dark edge, for the chosen color: "#" is white, "+" is black.
const CHECK := "......++++/.....++##+/....++###+/+++++###++/+##+###++./+#####++../++###++.../.+++++...."
const USUAL := 19.0                      # how large ordinary icons should come out

var _side := 16.0
var _cells := Vector2i(12, 12)
var _runs: Array = []                    # [Rect2 in cells, Color]
var _free := false                       # any size of pixel will do


## Three hex digits a row, as in icon_sets/pixel.gd.
static func make(hex: String, size_px: float, col: Color) -> Texture2D:
	var t := new()
	t._side = size_px
	for y in 12:
		t._add(String.num_int64(hex.substr(y * 3, 3).hex_to_int(), 2).lpad(12, "0"), y, {"1": col})
	return t


## One digit a pixel, see COLORED in icon_sets/pixel.gd.
static func make_colored(digits: String, base: Color, shade: Color, size_px: float, on_light: bool) -> Texture2D:
	var t := new()
	t._side = size_px
	# The edge is dark and has the color of what it surrounds. Bare lines have to stand out themselves.
	var look := {"1": Color(shade.darkened(0.5), 1.0), "2": base, "3": shade, "4": shade.darkened(0.55 if shade.s < 0.35 else 0.2) if on_light else base}
	for y in 12:
		t._add(digits.substr(y * 12, 12), y, look)
	return t


static func from_image(img: Image, size_px: float) -> Texture2D:
	var t := new()
	t._side = size_px
	t._cells = img.get_size()
	for y in img.get_height():
		var x := 0
		while x < img.get_width():
			var c := img.get_pixel(x, y)
			var from := x
			while x < img.get_width() and img.get_pixel(x, y) == c:
				x += 1
			if c.a > 0.02:
				t._runs.append([Rect2(from, y, x - from, 1), c])
	return t


static func swatch_check(size_px: float) -> Texture2D:
	var t := new()
	t._side = size_px
	t._free = true
	var rows := CHECK.split("/")
	t._cells = Vector2i(rows[0].length(), rows.size())
	for y in rows.size():
		t._add(rows[y], y, {"#": Color.WHITE, "+": Color.BLACK})
	return t


func _add(row: String, y: int, look: Dictionary) -> void:
	var x := 0
	while x < row.length():
		var ch := row[x]
		var from := x
		while x < row.length() and row[x] == ch:
			x += 1
		if look.has(ch):
			_runs.append([Rect2(from, y, x - from, 1), look[ch]])


# The size of one pixel of the icon.
func _pixel() -> float:
	var on := _density()
	if _free:
		return maxf(1.0, floorf(_side * on * 1.1 / _cells.x)) / on
	var usual := maxf(1.0, roundf(USUAL * on / _cells.x))
	if _side > 27.0:
		return maxf(usual, roundf(_side * on * 0.95 / _cells.x)) / on
	# Only in tight places one step smaller
	return (usual - 1.0 if _side < 13.5 and usual > 1.0 else usual) / on


# Icons can come out a little bigger than asked for. Text next to them has to know.
func _get_width() -> int:
	return maxi(roundi(_side), ceili(_cells.x * _pixel()))


func _get_height() -> int:
	return roundi(_side)


func _has_alpha() -> bool:
	return true


func _draw(ci: RID, pos: Vector2, modulate: Color, _transpose: bool) -> void:
	_paint(ci, Rect2(pos, Vector2(_get_width(), _side)), modulate)


func _draw_rect(ci: RID, rect: Rect2, _tile: bool, modulate: Color, _transpose: bool) -> void:
	_paint(ci, rect, modulate)


func _draw_rect_region(ci: RID, rect: Rect2, _src: Rect2, modulate: Color, _transpose: bool, _clip_uv: bool) -> void:
	_paint(ci, rect, modulate)


# Screen pixels per unit.
static func _density() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	return maxf(0.1, tree.root.get_final_transform().get_scale().x) if tree != null else 1.0


func _paint(ci: RID, rect: Rect2, modulate: Color) -> void:
	var on := _density()
	var px := _pixel()
	var at := rect.position + (rect.size - Vector2(_cells) * px) * 0.5
	# On whole screen pixels, and a hair beside them so that rounding always goes the same way.
	at = (at * on).floor() / on + Vector2(0.02, 0.02)
	for r: Array in _runs:
		RenderingServer.canvas_item_add_rect(ci, Rect2(at + (r[0] as Rect2).position * px, (r[0] as Rect2).size * px), (r[1] as Color) * modulate)
