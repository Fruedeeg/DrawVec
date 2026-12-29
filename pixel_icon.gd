extends Texture2D
## An icon made of square pixels. It is drawn as rectangles, and each of its pixels covers a whole
## number of screen pixels, so it stays sharp at every interface size. A scaled picture blurs.
## Next to the drawing with 24 pixels there can be a finer one with 32, for where there is room.

## White check with a dark edge, for the chosen color: "#" is white, "+" is black.
const CHECK := "......++++/.....++##+/....++###+/+++++###++/+##+###++./+#####++../++###++.../.+++++...."

var _side := 16.0
var _col := Color.WHITE
var _arts: Array[Dictionary] = []        # {"w", "h", "runs", "edge"}, the finer one second


## The icons come as in icon_sets/pixel.gd: one hex digit for four pixels.
static func make(big: String, fine: String, size_px: float, col: Color) -> Texture2D:
	var t := new()
	t._side = size_px
	t._col = col
	t._arts.append(_read(big, 24))
	if fine != "":
		t._arts.append(_read(fine, 32))
	return t


static func swatch_check(size_px: float) -> Texture2D:
	var t := new()
	t._side = size_px
	var rows := CHECK.split("/")
	var a := {"w": rows[0].length(), "h": rows.size(), "runs": [], "edge": []}
	for y in rows.size():
		_runs(rows[y], "#", y, a["runs"])
		_runs(rows[y], "+", y, a["edge"])
	t._arts.append(a)
	return t


static func _read(hex: String, side: int) -> Dictionary:
	var a := {"w": side, "h": side, "runs": [], "edge": []}
	var step := side / 4
	for y in side:
		_runs(String.num_int64(hex.substr(y * step, step).hex_to_int(), 2).lpad(side, "0"), "1", y, a["runs"])
	return a


static func _runs(row: String, what: String, y: int, into: Array) -> void:
	var x := 0
	while x < row.length():
		var from := x
		while x < row.length() and row[x] == what:
			x += 1
		if x > from:
			into.append(Rect2(from, y, x - from, 1))
		else:
			x += 1


# Which drawing, and the size of one of its pixels. It may come out a little larger than asked for.
func _pick() -> Array:
	var on := _density()
	var room := _side * on
	var a := _arts[1] if _arts.size() > 1 and room >= 19.0 else _arts[0]
	if not (a["edge"] as Array).is_empty():
		return [a, maxf(1.0, floorf(room * 1.1 / float(a["w"]))) / on]
	# Most of them leave a little space at the edge.
	return [a, maxf(1.0, roundf(room / (float(a["w"]) * 0.92))) / on]


# Small icons can come out a little bigger than asked for. Text next to them has to know.
func _get_width() -> int:
	var p := _pick()
	return maxi(roundi(_side), ceili(float(p[0]["w"]) * float(p[1])))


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
	var p := _pick()
	var a: Dictionary = p[0]
	var px: float = p[1]
	var at := rect.position + (rect.size - Vector2(a["w"], a["h"]) * px) * 0.5
	# On whole screen pixels, and a hair beside them so that rounding always goes the same way.
	at = (at * on).floor() / on + Vector2(0.02, 0.02)
	for r: Rect2 in a["edge"]:
		RenderingServer.canvas_item_add_rect(ci, Rect2(at + r.position * px, r.size * px), Color(0, 0, 0, modulate.a))
	for r: Rect2 in a["runs"]:
		RenderingServer.canvas_item_add_rect(ci, Rect2(at + r.position * px, r.size * px), _col * modulate)
