class_name Stroke
extends RefCounted

const MIN_SEG := 0.0001
## Points closer than this (world units) are merged before meshing.
const MIN_PT_DIST := 0.001
const MIN_PT_DIST_SQ := MIN_PT_DIST * MIN_PT_DIST
## Max distance (world units) the polygonal round parts may deviate from a true circle.
const EDGE_TOLERANCE := 0.01
const MIN_CIRCLE_SEGS := 12
const MAX_CIRCLE_SEGS := 96

static var mesh_detail_level: int = 2  # 0 = Low, 1 = Medium, 2 = High
static var edge_tolerance: float = EDGE_TOLERANCE
static var min_circle_segs: int = MIN_CIRCLE_SEGS
static var max_circle_segs: int = MAX_CIRCLE_SEGS


static func set_mesh_detail_level(level: int) -> void:
	var cl := clampi(level, 0, 2)
	mesh_detail_level = cl
	if cl == 0:
		edge_tolerance = 0.06
		min_circle_segs = 8
		max_circle_segs = 20
	elif cl == 1:
		edge_tolerance = 0.04
		min_circle_segs = 8
		max_circle_segs = 32
	else:
		edge_tolerance = EDGE_TOLERANCE
		min_circle_segs = MIN_CIRCLE_SEGS
		max_circle_segs = MAX_CIRCLE_SEGS

# Near is_highlighter / is_hull:
#var is_highlighter := false
#var is_hull := false
var opacity := 0.48

var points := PackedVector2Array()
var widths := PackedFloat32Array()
var color := Color.BLACK
var bounds := Rect2()
var mesh: ArrayMesh = null
var preview_mesh: ArrayMesh = null
var cached_tris := PackedVector2Array()
var cached_fill_tris := PackedVector2Array()
var fill_mesh: ArrayMesh = null
var _mesh_dirty := false

var _dirty := false

# State that only the stroke being drawn needs. Kept in its own object so the thousands of
# finished strokes in a note don't each carry it around.
class LiveState extends RefCounted:
	var pv := PackedVector2Array()
	var pw := PackedFloat32Array()
	var tris := PackedVector2Array()
	var frozen: Array[ArrayMesh] = []   # finished stretches, never uploaded again
	var frozen_bands := PackedInt32Array()
	var band := 0
	var count := 0
	var mesh_count := -1
	var has_start := false
	var has_seg := false
	var last_p := Vector2.ZERO
	var last_r := 0.0
	var prev_dir := Vector2.ZERO
	var prev_ln := Vector2.ZERO
	var prev_rn := Vector2.ZERO
	var prev_lb := Vector2.ZERO
	var prev_rrb := Vector2.ZERO
	var brush: RefCounted = null         # strokes with a look
	var looks := []                      # what to draw for it: [mesh, color], from the bottom up
	var chunks := {}                     # layer and color -> finished meshes
	var open := {}                       # layer and color -> [mesh, corners in it]
	var ends := {}                       # layer and color -> mesh of the open end

const LIVE_FREEZE_VERTS := 3000
var _lv: LiveState = null

var _stale := false
# Near the other vars at the top of stroke.gd:
var is_highlighter := false
var is_hull := false
var is_dashed := false
var dash_scale: float = 1.0
var gap_scale: float = 1.0
var fill_alpha: float = 0.0
#var opacity := 0.48
var hl_layer := 0  # -1 = behind images, 0 = middle (Mixbox), 1 = above ink

# Editable vector shape metadata ("" = freehand, "line", "arrow", "rect", "circle", "triangle", "curve", "coords")
var shape_type: String = ""
var shape_center := Vector2.ZERO
var shape_half_size := Vector2.ZERO
var shape_rotation := 0.0
var shape_corner_radius := 0.0
var arrow_head_scale := 1.0
var arrow_head_style := 0   # 0=open connected, 1=open detached, 2=line triangle, 3=filled triangle; +4 a head at both ends
var shape_control_points := PackedVector2Array()
var curve_closed: bool = false
var curve_corner_flags := PackedByteArray()  # 0=smooth spline point, 1=straight corner
var coord_axes_mode: int = 0   # 0=4-Quad Cross, 1=1st-Quad L, 2=Right-Half ⊢, 3=3D XYZ
var coord_arrows: int = 1      # 0=None, 1=+Ends, 2=±Ends
var coord_ticks: bool = true
var coord_grid: bool = false
var coord_tick_step: float = 32.0
var coord_origin_frac := Vector2.ZERO
var grid_rows: int = 4
var grid_cols: int = 4
var grid_row_fracs := PackedFloat32Array()
var grid_col_fracs := PackedFloat32Array()
# Ink that changes along the stroke: one tone per point, 0 = color, 255 = color2 (or once
# around the color wheel). Empty for ordinary strokes.
const TONE_BLEND := 1
const TONE_HUE := 2
const TONE_BANDS := 56
var tone_kind: int = 0
var color2 := Color.WHITE
var tones := PackedByteArray()

const Brush := preload("res://ink_brush.gd")
const PaperGrain := preload("res://paper_grain.gd")
## What the pen leaves behind, see ink_brush.gd. Empty for an ordinary line. Shared between strokes
## and never changed in place.
var look := {}
var look_seed := 0
var look_from := 0.0                    # where in its pattern the stroke begins
var look_full := 0.0                    # usual width while drawing; 0 afterwards, then look_k says it
var sense := {}                         # what the pen did, for looks that follow it: input -> a byte per point
var on_dark := false                     # drawn on a dark page right now; only while it is being drawn
var look_m := Transform2D.IDENTITY       # for mirrored copies: from how it was drawn to how it lies here
var look_k := 1.0                       # usual width / average width
var grid_line_styles: Dictionary = {}   # "r:<idx>" or "c:<idx>" -> {"w": float, "c": String}
var cached_extra_color_tris: Array = [] # [{"color": Color, "tris": PackedVector2Array}]
var extra_color_meshes: Array = []      # [{"color": Color, "mesh": ArrayMesh}]
var group_id: String = ""
var layer_id: String = ""
# Last known positions in the canvas' draw_order / strokes arrays (hints, verified on use).
var ord_hint := -1
var st_hint := -1
# True while the geometry has never been built (freshly loaded) or was evicted to save
# memory, i.e. nothing is on screen for it and it may be built in the background.
var _cold := false

static func grid_line_key(axis: String, idx: int) -> String:
	return ("r:%d" % idx) if axis == "row" else ("c:%d" % idx)

func get_grid_line_width(axis: String, idx: int) -> float:
	var base_w := widths[0] if not widths.is_empty() else 2.0
	var k := grid_line_key(axis, idx)
	if grid_line_styles.has(k) and grid_line_styles[k] is Dictionary:
		var wv: float = float((grid_line_styles[k] as Dictionary).get("w", -1.0))
		if wv > 0.01:
			return wv
	return base_w

func get_grid_line_color(axis: String, idx: int) -> Color:
	var k := grid_line_key(axis, idx)
	if grid_line_styles.has(k) and grid_line_styles[k] is Dictionary:
		var ch := str((grid_line_styles[k] as Dictionary).get("c", ""))
		if not ch.is_empty():
			return Color.html(ch)
	return color

func set_grid_line_width(axis: String, idx: int, new_w: float) -> void:
	var k := grid_line_key(axis, idx)
	var st: Dictionary = (grid_line_styles[k] as Dictionary).duplicate() if (grid_line_styles.has(k) and grid_line_styles[k] is Dictionary) else {}
	st["w"] = maxf(0.2, new_w)
	grid_line_styles[k] = st

func set_grid_line_color(axis: String, idx: int, new_col: Color) -> void:
	var k := grid_line_key(axis, idx)
	var st: Dictionary = (grid_line_styles[k] as Dictionary).duplicate() if (grid_line_styles.has(k) and grid_line_styles[k] is Dictionary) else {}
	st["c"] = new_col.to_html(false)
	grid_line_styles[k] = st

func remove_grid_line_style_and_shift(axis: String, removed_idx: int) -> void:
	if grid_line_styles.is_empty():
		return
	var pfx := "r:" if axis == "row" else "c:"
	var rebuilt: Dictionary = {}
	for k_var in grid_line_styles.keys():
		var k := str(k_var)
		if k.begins_with(pfx):
			var idx_s := k.substr(2)
			if idx_s.is_valid_int():
				var i := int(idx_s)
				if i == removed_idx:
					continue
				elif i > removed_idx:
					rebuilt[pfx + str(i - 1)] = (grid_line_styles[k] as Dictionary).duplicate()
					continue
		rebuilt[k] = (grid_line_styles[k] as Dictionary).duplicate() if grid_line_styles[k] is Dictionary else grid_line_styles[k]
	grid_line_styles = rebuilt

func clear_grid_line_styles_for_axis(axis: String) -> void:
	if grid_line_styles.is_empty():
		return
	var pfx := "r:" if axis == "row" else "c:"
	for k_var in grid_line_styles.keys():
		if str(k_var).begins_with(pfx):
			grid_line_styles.erase(k_var)

func duplicate_grid_line_styles() -> Dictionary:
	var out: Dictionary = {}
	for k_var in grid_line_styles.keys():
		var v: Variant = grid_line_styles[k_var]
		out[str(k_var)] = (v as Dictionary).duplicate() if v is Dictionary else v
	return out

func get_grid_row_fracs() -> PackedFloat32Array:
	if not grid_row_fracs.is_empty():
		return grid_row_fracs
	var rows := clampi(grid_rows, 1, 24)
	var out := PackedFloat32Array()
	if rows <= 1:
		return out
	out.resize(rows - 1)
	for r in range(1, rows):
		out[r - 1] = float(r) / float(rows)
	return out

func get_grid_col_fracs() -> PackedFloat32Array:
	if not grid_col_fracs.is_empty():
		return grid_col_fracs
	var cols := clampi(grid_cols, 1, 24)
	var out := PackedFloat32Array()
	if cols <= 1:
		return out
	out.resize(cols - 1)
	for c in range(1, cols):
		out[c - 1] = float(c) / float(cols)
	return out

func ensure_explicit_grid_fracs() -> void:
	if grid_row_fracs.is_empty() and grid_rows > 1:
		grid_row_fracs = get_grid_row_fracs()
	if grid_col_fracs.is_empty() and grid_cols > 1:
		grid_col_fracs = get_grid_col_fracs()

func has_tones() -> bool:
	return tone_kind != 0 and shape_type == "" and not is_highlighter and not tones.is_empty()


func copy_tones_from(s: Stroke) -> void:
	tone_kind = s.tone_kind
	color2 = s.color2
	tones = s.tones.duplicate()


func has_look() -> bool:
	return not look.is_empty() and not is_hull and not (shape_type in ["arrow", "coords", "grid"])


func copy_look_from(s: Stroke) -> void:
	look = s.look
	look_seed = s.look_seed
	look_from = s.look_from
	look_full = s.look_full
	look_k = s.look_k
	look_m = s.look_m
	color2 = s.color2
	sense = {}
	for k: String in s.sense:
		sense[k] = (s.sense[k] as PackedByteArray).duplicate()


## The usual width of the line, which pressure and the like make thinner or wider.
func full_width() -> float:
	return look_full if look_full > 0.0 else maxf(0.02, _mean_width() * look_k)


# How far along the stroke a place is, in widths, as its brush counts them.
func _way_to(at: Vector2) -> float:
	var near := INF
	var u := look_from
	var best := u
	var full := full_width()
	var b := _brush_run(full)
	for i in points.size():
		if i > 0:
			u += points[i - 1].distance_to(points[i]) / b._unit(widths[i - 1], widths[i])
		var d := points[i].distance_squared_to(at)
		if d < near:
			near = d
			best = u
	return best


func _mean_width_of(ws: PackedFloat32Array) -> float:
	var sum := 0.0
	for w in ws:
		sum += w
	return sum / maxf(1.0, ws.size())


func _mean_width() -> float:
	return _mean_width_of(widths)


## Whether the tooth of the paper shows in it.
const PAINT_KEY := 2500                   # among the parts of a brush: above its main ink, below its center line


## Whether it lets what is below shine through like a filter, and has to be drawn that way.
func is_glaze() -> bool:
	if look.is_empty() or is_highlighter or not look.has("glaze"):
		return false
	return not (_hides() and not look.has("stay") and not look.has("pick")) and Brush.layers(look).all(func(l: Dictionary) -> bool: return l.has("glaze"))


# A note has thousands of strokes, and lists of their own are most of what one costs to make.
const NONE: Array = []
var _area_n := 0
var _area_now := 0.0


## How much of the page it covers, roughly. Only worked out again when points were added.
func ink_area() -> float:
	if _area_n != points.size():
		var sum := 0.0
		for i in range(1, points.size()):
			sum += points[i].distance_to(points[i - 1]) * widths[i]
		_area_n = points.size()
		_area_now = sum
	return _area_now


func has_grit() -> bool:
	return not is_highlighter and not look.is_empty() and ([look] + Brush.layers(look)).any(func(l: Dictionary) -> bool: return Brush.value(l, "tooth") > 0.0 or Brush.value(l, "settle") > 0.0 or Brush.is_rich(l))


## The stroke is finished: from now on the usual width follows from its widths, so it stays right
## when they are changed.
func seal_look() -> void:
	on_dark = false
	if look_full > 0.0:
		look_k = look_full / maxf(0.0001, _mean_width())
		look_full = 0.0


# Black and nearly black ink is so dense that nothing laid on it can be seen, and it stays black.
func _hides() -> bool:
	return maxf(color.r, maxf(color.g, color.b)) < 0.26


# The look with the changes that come from the color.
func _look_now() -> Dictionary:
	if is_glaze() or not (look.has("glaze") or (look.get("more", []) as Array).any(func(m: Dictionary) -> bool: return m.has("glaze"))):
		return look
	var l := look.duplicate()
	l.erase("glaze")
	if l.has("more"):
		l["more"] = (l["more"] as Array).map(func(m: Dictionary) -> Dictionary:
			m = m.duplicate()
			m.erase("glaze")
			return m)
	return l


func _brush_run(full: float) -> RefCounted:
	var b := Brush.new()
	b.setup(_look_now(), full, look_seed, look_from, Vector2(3.2 * dash_scale, 2.4 * gap_scale) if is_dashed else Vector2.ZERO,
		[] if is_highlighter else [color, color2, tone_kind == TONE_HUE and has_tones(), on_dark])
	return b


## Whether every corner has a color of its own. Those colors are in "cols" of cached_extra_color_tris.
func is_rich() -> bool:
	return has_look() and not is_highlighter and (Brush.is_rich(look) or look.has("more"))


# Everything a brush and its layers left behind: number for the order -> [triangles, colors or null, color].
func _parts(b: RefCounted) -> Dictionary:
	var out := {}
	for k: int in b.out:
		out[k] = [b.out[k], b.cols.get(k), Color.WHITE if b.rich else _look_color(k), b._lift, b.grit]
	if b.paint != null and not b.paint.is_empty():
		out[PAINT_KEY] = [b.paint.verts, b.paint.cols, Color.WHITE, b._lift, Vector2.ZERO, b.paint]
	for e: Array in b.subs:
		for k: int in e[1].out:
			out[int(e[0]) + k] = [e[1].out[k], e[1].cols.get(k), Color.WHITE, e[1]._lift, e[1].grit]
		if e[1].paint != null and not e[1].paint.is_empty():
			out[int(e[0]) + PAINT_KEY] = [e[1].paint.verts, e[1].paint.cols, Color.WHITE, e[1]._lift, Vector2.ZERO, e[1].paint]
	return out


func _bands(from := 0) -> PackedInt32Array:
	var out := PackedInt32Array()
	if has_tones():
		out.resize(points.size())
		for i in range(from, out.size()):
			out[i] = _band_at(i)
	return out


func _look_color(key: int) -> Color:
	if is_highlighter:
		return Color(color, 0.0) if key / Brush.LAYER != Brush.MAIN else color
	match key / Brush.LAYER:
		Brush.SHADOW:
			return color.lerp(Color(0.62, 0.62, 0.64) if color.get_luminance() < 0.6 else Color(0.36, 0.36, 0.4), 0.72)
		Brush.HALO, Brush.CORE:
			return color2
	var band := key % Brush.LAYER
	return band_color(band) if has_tones() else color.lerp(color2, float(band) / (TONE_BANDS - 1))


# The stroke as its brush draws it. Fills cached_extra_color_tris like strokes with tones do.
func _look_tris(pts: PackedVector2Array, ws: PackedFloat32Array) -> PackedVector2Array:
	var b := _brush_run(full_width())
	b.feed(pts if look_m == Transform2D.IDENTITY else look_m.affine_inverse() * pts, ws, _bands(), 0, sense)
	b.end()
	var parts := _parts(b)
	var keys: Array = parts.keys()
	keys.sort()
	cached_extra_color_tris = []
	var base := PackedVector2Array()
	for k: int in keys:
		var tris: PackedVector2Array = parts[k][0]
		if parts[k].size() > 5:
			var a: Array = parts[k][5].arrays()
			cached_extra_color_tris.append({"color": Color.WHITE, "tris": a[0] if look_m == Transform2D.IDENTITY else look_m * (a[0] as PackedVector2Array), "cols": a[1], "uvs": a[2], "cust": a[3], "idx": a[4], "runs": a[6] if a.size() > 6 else PackedByteArray(), "lift": parts[k][3], "grit": Vector2.ZERO})
			if look_m != Transform2D.IDENTITY:
				cached_extra_color_tris[-1]["own"] = a[0]
			continue
		if tris.is_empty():
			continue
		if look_m != Transform2D.IDENTITY:
			tris = look_m * tris
		if is_highlighter:
			# One even color: everything goes into one layer.
			if posmod(k, 10000) / Brush.LAYER == Brush.MAIN:
				base.append_array(tris)
		elif parts[k][1] == null and k == Brush.MAIN * Brush.LAYER and cached_extra_color_tris.is_empty() and not (has_tones() and tone_kind == TONE_HUE):
			base = tris
		elif parts[k][1] == null:
			cached_extra_color_tris.append({"color": parts[k][2], "tris": tris})
		else:
			cached_extra_color_tris.append({"color": Color.WHITE, "tris": tris, "cols": parts[k][1], "lift": parts[k][3], "grit": parts[k][4]})
	if base.is_empty():
		# Drawing code takes a stroke without main triangles for an empty one.
		for i in 3:
			base.append(pts[0])
	return base


## The colors of a part for a dark page. turned: for a picture that gets turned into its dark version
## as a whole afterwards, which has to come out the same.
static func dark_inks(e: Dictionary, turned: bool) -> PackedColorArray:
	var lift: bool = e.get("lift", false)
	var inks: PackedColorArray = e["cols"]
	if turned and not lift:
		return inks
	inks = inks.duplicate()
	var known := {}
	for i in inks.size():
		var c := inks[i]
		var k := c.to_rgba32() >> 8
		if not known.has(k):
			var d := Brush.for_dark(Color(c, 1.0), lift)
			known[k] = InkCanvas.dark_unadapt_color(d) if turned else d
		inks[i] = Color(known[k], c.a)
	return inks


## Whether it brings colors of its own, which are handled differently on a dark page.
func has_own_colors() -> bool:
	if look.is_empty() or is_highlighter:
		return false
	if Brush.has_own_colors(look):
		return true
	for l: Dictionary in Brush.layers(look):
		if Brush.has_own_colors(l):
			return true
	return false


## A mesh with colors of its own, made for a dark page. turned: see dark_inks().
static func dark_mesh(em: Dictionary, turned := false) -> ArrayMesh:
	var slot := "turned" if turned else "dark"
	if not em.has(slot):
		var e: Dictionary = em["from"]
		var inks := dark_inks(e, turned)
		if e.has("cust"):
			em[slot] = Brush.Paint.make_mesh([e["tris"], inks, e["uvs"], e["cust"], e["idx"], e.get("own")])
			return em[slot]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = e["tris"]
		arr[Mesh.ARRAY_COLOR] = inks
		if e.get("grit", Vector2.ZERO) != Vector2.ZERO:
			arr[Mesh.ARRAY_TEX_UV] = PaperGrain.spread(e["grit"], inks.size())
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		em[slot] = m
	return em[slot]


## The color of a stroke too far away to show any detail.
func far_color(turned := false) -> Color:
	if not is_rich():
		return color
	var c := Brush.mean_ink(look, color, color2)
	if look.has("print_own"):
		c.a = clampf(c.a * Brush.Own.mean(look["print_own"]) * 1.2, 0.004, 1.0)
	elif look.has("print"):
		c.a = clampf(c.a * Brush.PRINT_COVER[clampi(int(look["print"]), 0, Brush.PRINT_COVER.size() - 1)], 0.004, 1.0)
	if look.has("pick") and _has_mix("mix_"):
		# What it carried along on its way, or for a blender, all there is.
		var got := [0.0, 0.0, 0.0, 0.0]
		for k in 4:
			var row: PackedByteArray = sense["mix_" + "rgba"[k]]
			var sum := 0
			var by := maxi(1, row.size() / 24)
			for i in range(0, row.size(), by):
				sum += row[i]
			got[k] = sum / 255.0 / maxf(1.0, ceilf(row.size() / float(by)))
		c = Color(got[0], got[1], got[2], c.a * got[3])
	if Brush.value(look, "glaze") > 0.5:
		# The light a thin coat lets through.
		return Brush.Paint.through(c, c.a)
	return Color(InkCanvas.dark_unadapt_color(Brush.for_dark(c, true)), c.a) if turned and Brush.has_own_colors(look) else c


## The ink at a place on the page, without any if the stroke doesn't cover it.
func ink_at(p: Vector2) -> Color:
	var best := INF
	var at := -1
	var n := points.size()
	# Looks only at the parts of the stroke that come near.
	if _runs_of != n:
		_find_runs()
	for k in _runs.size():
		if _runs[k].has_point(p):
			for i in range(k * RUN, mini(k * RUN + RUN + 1, n)):
				var d := p.distance_squared_to(points[i])
				if d < best:
					best = d
					at = i
	if at < 0:
		if fill_alpha > 0.0 and n > 2 and Geometry2D.is_point_in_polygon(p, points):
			return Color(color, fill_alpha)
		return Color(0, 0, 0, 0)
	var r := widths[at] * 0.5
	if best > r * r:
		# Points can be far apart on straight parts.
		var near := INF
		for j: int in [at - 1, at]:
			if j >= 0 and j + 1 < points.size():
				near = minf(near, p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, points[j], points[j + 1])))
		if near > r * r:
			if fill_alpha > 0.0 and points.size() > 2 and Geometry2D.is_point_in_polygon(p, points):
				return Color(color, fill_alpha)
			return Color(0, 0, 0, 0)
	if _has_mix("mix_"):
		var c := _mix_of("mix_", at)
		if n > 1 and _has_mix("mix2_"):
			# Each side of the stroke has its own color.
			var out := (points[mini(at + 1, n - 1)] - points[maxi(at - 1, 0)]).orthogonal().normalized()
			var side := clampf((p - points[at]).dot(out) / maxf(r, 0.01) * 0.5 + 0.5, 0.0, 1.0)
			c = _mix_of("mix2_", at).lerp(c, side)
		c.a *= Brush.value(look, "opacity") * (1.0 - 0.5 * Brush.value(look, "thin"))
		return c
	if is_rich():
		if _far_of.is_empty() or _far_of[0] != look or _far_of[1] != color:
			_far_of = [look, color, far_color()]
		var c: Color = _far_of[2]
		if not is_glaze():
			return c
		# Clear ink: as much color on as little paper as gives the same light.
		var least := minf(c.r, minf(c.g, c.b))
		return Color((c.r - least) / (1.0 - least), (c.g - least) / (1.0 - least), (c.b - least) / (1.0 - least), 1.0 - least) if least < 0.99 else Color(0, 0, 0, 0)
	return band_color(_band_at(at)) if has_tones() else color


# Whether it is known which color was on the brush. Dots in older notes don't have that.
func _has_mix(side: String) -> bool:
	for k in 4:
		if (sense.get(side + "rgba"[k], PackedByteArray()) as PackedByteArray).is_empty():
			return false
	return true


func _mix_of(side: String, at: int) -> Color:
	var c := Color()
	for k in 4:
		var row: PackedByteArray = sense[side + "rgba"[k]]
		c[k] = row[mini(at, row.size() - 1)] / 255.0
	return c


const RUN := 16
var _runs: Array = NONE                  # boxes around every so many points, for ink_at()
var _runs_of := -1
var _far_of: Array = NONE


func _find_runs() -> void:
	_runs_of = points.size()
	_runs = []
	var k := 0
	while k < _runs_of:
		var box := Rect2(points[k], Vector2.ZERO)
		var most := widths[k]
		for i in range(k + 1, mini(k + RUN + 1, _runs_of)):
			box = box.expand(points[i])
			most = maxf(most, widths[i])
		_runs.append(box.grow(most * 0.5 + 0.01))
		k += RUN


func clear_tones() -> void:
	tone_kind = 0
	tones = PackedByteArray()
	if shape_type != "grid" and shape_type != "coords":
		cached_extra_color_tris = []


func _band_at(i: int) -> int:
	return int(tones[mini(i, tones.size() - 1)]) * TONE_BANDS / 256


func band_color(b: int) -> Color:
	if b <= 0 and tone_kind != TONE_HUE:
		return color
	if tone_kind == TONE_HUE:
		return Color.from_hsv(fposmod(color.h + float(b) / TONE_BANDS, 1.0), maxf(color.s, 0.72), clampf(color.v, 0.62, 0.92))
	return color.lerp(color2, float(b) / (TONE_BANDS - 1))


## One color for places too small to show the change.
func mean_color() -> Color:
	return band_color(_band_at(tones.size() >> 1)) if has_tones() else color


## Keeps one tone per point after the points were redistributed.
func fit_tones() -> void:
	if tone_kind != 0:
		tones = _fitted(tones)
	for k: String in sense:
		sense[k] = _fitted(sense[k])


func _fitted(row: PackedByteArray) -> PackedByteArray:
	var n := points.size()
	var m := row.size()
	if m == n or m < 2:
		return row
	var out := PackedByteArray()
	out.resize(n)
	for i in n:
		out[i] = row[roundi(float(i) * (m - 1) / maxf(1.0, n - 1))]
	return out


## For points that no longer say anything about how the pen moved: one average for all of them.
func flatten_sense() -> void:
	for k: String in sense:
		var row: PackedByteArray = sense[k]
		if row.size() > 1:
			var sum := 0
			for v in row:
				sum += v
			sense[k] = PackedByteArray([sum / row.size()])


## Everything to draw for the stroke being written: [mesh, color].
func live_draw_list() -> Array:
	var out := []
	if _lv != null and _lv.brush != null:
		return _lv.looks
	var toned := has_tones()
	if _lv != null:
		for i in _lv.frozen.size():
			out.append([_lv.frozen[i], band_color(_lv.frozen_bands[i]) if toned else color])
	var cur := band_color(_lv.band) if toned and _lv != null else color
	if mesh != null and mesh.get_surface_count() > 0:
		out.append([mesh, cur])
	if (toned and _lv == null) or has_look():
		for em in extra_color_meshes:
			out.append([em["mesh"], em["color"]])
	if preview_mesh != null and preview_mesh.get_surface_count() > 0:
		out.append([preview_mesh, cur])
	return out


func _freeze_live_tris() -> void:
	var fm := ArrayMesh.new()
	var farr := []
	farr.resize(Mesh.ARRAY_MAX)
	farr[Mesh.ARRAY_VERTEX] = _lv.tris
	fm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, farr)
	_lv.frozen.append(fm)
	_lv.frozen_bands.append(_lv.band)
	_lv.tris = PackedVector2Array()


func ensure_tris() -> PackedVector2Array:
	if _stale or _dirty:
		_cold = false
		_dirty = false
		_stale = false
		_reset_incremental_bake()
		cached_tris = _generate_continuous_mesh(points, widths)
		cached_fill_tris = _generate_fill_tris(points) if (fill_alpha > 0.001 and not is_hull) else PackedVector2Array()
		_recalculate_bounds()
		_mesh_dirty = true
	return cached_tris


func ensure_fill_tris() -> PackedVector2Array:
	if fill_alpha <= 0.001 or is_hull:
		return PackedVector2Array()
	if _stale or _dirty:
		ensure_tris()
	elif cached_fill_tris.is_empty() and ((shape_type == "coords" and coord_grid) or (points.size() >= 3 and shape_type != "line" and shape_type != "coords")):
		cached_fill_tris = _generate_fill_tris(points)
	return cached_fill_tris


func ensure_mesh() -> void:
	if _stale or _dirty:
		_rebuild_mesh()
	elif _mesh_dirty or (mesh == null and not cached_tris.is_empty()) or (fill_alpha > 0.001 and not is_hull and fill_mesh == null and not cached_fill_tris.is_empty()):
		_build(cached_tris)
		_build_fill(cached_fill_tris)


func has_fill_geometry() -> bool:
	return fill_alpha > 0.001 and not is_hull and fill_mesh != null and fill_mesh.get_surface_count() > 0


func release_standalone_meshes(drop_cpu_tris: bool = false) -> void:
	mesh = null
	fill_mesh = null
	preview_mesh = null
	extra_color_meshes.clear()
	_mesh_dirty = true
	if drop_cpu_tris:
		cached_tris = PackedVector2Array()
		cached_fill_tris = PackedVector2Array()
		cached_extra_color_tris.clear()
		_stale = true
		_reset_incremental_bake()


# Drops all derived geometry. It is rebuilt from the points when needed again.
func evict_geometry() -> void:
	release_standalone_meshes(true)
	_cold = true


# Independent copy with just what triangulation needs, safe to hand to a worker thread.
func render_clone() -> Stroke:
	var c := Stroke.new()
	c.layer_id = layer_id
	c.points = points.duplicate()
	c.widths = widths.duplicate()
	c.color = color
	c.opacity = opacity
	c.is_highlighter = is_highlighter
	c.is_hull = is_hull
	c.is_dashed = is_dashed
	c.dash_scale = dash_scale
	c.gap_scale = gap_scale
	c.fill_alpha = fill_alpha
	c.bounds = bounds
	c.copy_tones_from(self)
	c.copy_look_from(self)
	if shape_type != "":
		c.shape_type = shape_type
		c.shape_center = shape_center
		c.shape_half_size = shape_half_size
		c.shape_rotation = shape_rotation
		c.shape_corner_radius = shape_corner_radius
		c.arrow_head_scale = arrow_head_scale
		c.arrow_head_style = arrow_head_style
		c.shape_control_points = shape_control_points.duplicate()
		c.curve_closed = curve_closed
		c.curve_corner_flags = curve_corner_flags.duplicate()
		c.coord_axes_mode = coord_axes_mode
		c.coord_arrows = coord_arrows
		c.coord_ticks = coord_ticks
		c.coord_grid = coord_grid
		c.coord_tick_step = coord_tick_step
		c.coord_origin_frac = coord_origin_frac
		c.grid_rows = grid_rows
		c.grid_cols = grid_cols
		c.grid_row_fracs = grid_row_fracs.duplicate()
		c.grid_col_fracs = grid_col_fracs.duplicate()
		c.grid_line_styles = duplicate_grid_line_styles()
	c._stale = true
	c.hidden = hidden
	return c


# Takes over geometry a worker built from render_clone().
func adopt_geometry(c: Stroke) -> void:
	cached_tris = c.cached_tris
	cached_fill_tris = c.cached_fill_tris
	cached_extra_color_tris = c.cached_extra_color_tris
	bounds = c.bounds
	_stale = false
	_dirty = false
	_cold = false
	_mesh_dirty = true
	_reset_incremental_bake()


# Simplified triangles for zoomed-out views: one plain quad per segment, skipping points
# closer than min_step. Returns false when the stroke needs its full geometry instead.
func append_lod_tris(out: PackedVector2Array, min_step: float, max_width: float) -> bool:
	var n := points.size()
	if n == 0:
		return true
	if is_hull or is_dashed or fill_alpha > 0.001 or shape_type != "" or sense.has("gap") or widths[0] > max_width or widths[n >> 1] > max_width:
		return false
	var fat := 0.25
	if not look.is_empty():
		if Brush.reach(look) > 1.2 and full_width() * Brush.reach(look) > max_width:
			return false
		fat *= Brush.cover(look)
	var wpos := out.size()
	if n == 1:
		var r := widths[0] * 0.5
		var c := points[0]
		out.resize(wpos + 6)
		out[wpos] = c + Vector2(-r, -r)
		out[wpos + 1] = c + Vector2(r, -r)
		out[wpos + 2] = c + Vector2(r, r)
		out[wpos + 3] = c + Vector2(-r, -r)
		out[wpos + 4] = c + Vector2(r, r)
		out[wpos + 5] = c + Vector2(-r, r)
		return true
	var step_sq := min_step * min_step
	out.resize(wpos + (n - 1) * 6)
	var a := points[0]
	var wa := widths[0]
	var last := n - 1
	for i in range(1, n):
		var b := points[i]
		var d := b - a
		var len_sq := d.length_squared()
		if len_sq < step_sq and i != last:
			continue
		var wb := widths[i]
		var hw := (wa + wb) * fat
		# Overlap the ends by half the width; stands in for round joins and caps.
		var t := d * (hw / sqrt(len_sq)) if len_sq > 1e-10 else Vector2(hw, 0.0)
		var nrm := Vector2(-t.y, t.x)
		var p0 := a - t
		var p1 := b + t
		var v0 := p0 + nrm
		var v2 := p1 - nrm
		out[wpos] = v0
		out[wpos + 1] = p1 + nrm
		out[wpos + 2] = v2
		out[wpos + 3] = v0
		out[wpos + 4] = v2
		out[wpos + 5] = p0 - nrm
		wpos += 6
		a = b
		wa = wb
	out.resize(wpos)
	return true


func _gap_between(a: int, b: int) -> bool:
	var at := (sense["gap"] as PackedByteArray).find(1, maxi(a + 1, 1))
	return at >= 0 and at <= b


## Only the way and the color, for the moment until the real triangles are there. Skips most points.
func append_rough(out: PackedVector2Array, cols: PackedColorArray, as_opacity: bool, dark := false) -> void:
	var from := out.size()
	var n := points.size()
	if n == 0:
		return
	if is_hull or fill_alpha > 0.001:
		var tris := ensure_tris() if is_hull else ensure_fill_tris()
		out.append_array(tris)
		var fc := Color(opacity, opacity, opacity, 1.0) if as_opacity else (color if is_hull else Color(color, fill_alpha))
		for i in tris.size():
			cols.append(fc)
		if is_hull:
			return
		from = out.size()
	var col := Color(opacity, opacity, opacity, 1.0) if as_opacity else far_color(dark)
	var fat := 0.5 if look.is_empty() else 0.5 * Brush.cover(look)
	var by := maxi(1, n / 48) if shape_type == "" else 1
	var a := points[0]
	var wa := widths[0]
	var i := 0
	while i < n - 1 or (n == 1 and i == 0):
		i = mini(i + by, n - 1)
		if sense.has("gap") and i > 0 and _gap_between(i - by, i):
			a = points[i]
			wa = widths[i]
			continue
		var b := points[i]
		var wb := widths[i]
		var d := b - a
		var hw := (wa + wb) * 0.5 * fat
		var t := d.normalized() * hw * 0.8 if d.length_squared() > 1e-8 else Vector2(hw, 0.0)
		var nrm := t.orthogonal() / 0.8
		var p0 := a - t
		var p1 := b + t
		out.append_array(PackedVector2Array([p0 + nrm, p1 + nrm, p1 - nrm, p0 + nrm, p1 - nrm, p0 - nrm]))
		a = b
		wa = wb
		if n == 1:
			break
	for k in out.size() - from:
		cols.append(col)


func last_point() -> Vector2:
	return points[points.size() - 1]


func last_width() -> float:
	return widths[widths.size() - 1]


func has_geometry() -> bool:
	return (_lv != null and not _lv.frozen.is_empty()) or (mesh != null and mesh.get_surface_count() > 0) or (preview_mesh != null and preview_mesh.get_surface_count() > 0)


func set_preview(pts: PackedVector2Array, ws: PackedFloat32Array) -> void:
	if _lv == null:
		_lv = LiveState.new()
	_lv.pv = pts.duplicate()
	_lv.pw = ws.duplicate()
	_dirty = true


func preview_points() -> PackedVector2Array:
	return _lv.pv if _lv != null else PackedVector2Array()


## How far ink can lie from the way of the pen.
func edge_reach() -> float:
	var wmax := full_width()
	if not widths.is_empty():
		wmax = maxf(wmax, maxf(widths[0], widths[-1]))
	return maxf(wmax * 0.5, wmax * Brush.reach(look) if has_look() else 0.0)


func clear_preview() -> void:
	if _lv != null:
		_lv.pv.clear()
		_lv.pw.clear()
	if preview_mesh != null:
		preview_mesh.clear_surfaces()
	_dirty = true


# Meshes of the stretches already finished while the stroke is still being drawn.
func get_frozen_meshes() -> Array[ArrayMesh]:
	if _lv == null:
		return [] as Array[ArrayMesh]
	return _lv.frozen


func add_point(p: Vector2, w: float) -> void:
	if not points.is_empty() and p.distance_squared_to(points[points.size() - 1]) < MIN_SEG * MIN_SEG:
		return
	points.append(p)
	widths.append(w)
	_dirty = true


func translate(delta: Vector2) -> void:
	_runs_of = -1
	if is_rich():
		look_m = Transform2D(0.0, delta) * look_m
	var by := Transform2D(0.0, delta)
	points = by * points
	for i in range(shape_control_points.size()):
		shape_control_points[i] += delta
	if shape_type != "":
		shape_center += delta
	bounds.position += delta
	if not _stale and not cached_tris.is_empty():
		cached_tris = by * cached_tris
		cached_fill_tris = by * cached_fill_tris
		for extra_e in cached_extra_color_tris:
			if extra_e.has("cust") and not extra_e.has("own"):
				extra_e["own"] = extra_e["tris"]
			extra_e["tris"] = Transform2D(0.0, delta) * (extra_e["tris"] as PackedVector2Array)
		if mesh != null:
			_build(cached_tris)
			if fill_alpha > 0.001 and not is_hull:
				_build_fill(cached_fill_tris)
		else:
			_mesh_dirty = true
	else:
		_stale = true
		_reset_incremental_bake()


func scale_around(pivot: Vector2, factor: Vector2) -> void:
	_runs_of = -1
	if look.has("near"):
		var m := look_m.affine_inverse() * Transform2D(Vector2(factor.x, 0.0), Vector2(0.0, factor.y), pivot - pivot * factor) * look_m
		look = look.duplicate()
		look["near"] = Brush.pack_near(m * Brush.unpack_near(look["near"]))
	var avg_factor := (absf(factor.x) + absf(factor.y)) * 0.5
	points = Transform2D(Vector2(factor.x, 0.0), Vector2(0.0, factor.y), pivot) * (Transform2D(0.0, -pivot) * points)
	for i in range(widths.size()):
		widths[i] = maxf(0.2, widths[i] * avg_factor)
	if shape_type == "rect" or shape_type == "circle":
		if not is_zero_approx(shape_rotation) and not is_equal_approx(absf(factor.x), absf(factor.y)):
			shape_type = ""
		else:
			shape_center = pivot + (shape_center - pivot) * factor
			shape_half_size = Vector2(
				maxf(2.0, shape_half_size.x * absf(factor.x)),
				maxf(2.0, shape_half_size.y * absf(factor.y))
			)
	elif shape_type == "coords" or shape_type == "grid":
		shape_center = pivot + (shape_center - pivot) * factor
		shape_half_size = Vector2(
			maxf(8.0, shape_half_size.x * absf(factor.x)),
			maxf(8.0, shape_half_size.y * absf(factor.y))
		)
	elif shape_type == "triangle" or shape_type == "curve" or shape_type == "arrow":
		var sum_c := Vector2.ZERO
		for i in range(shape_control_points.size()):
			shape_control_points[i] = pivot + (shape_control_points[i] - pivot) * factor
			sum_c += shape_control_points[i]
		if not shape_control_points.is_empty():
			shape_center = sum_c / float(shape_control_points.size())
	if shape_type == "" and factor.x > 0.0 and factor.x == factor.y and bounds.has_area() and not has_look():
		var inner := bounds.grow(-2.0)
		bounds = Rect2(pivot + (inner.position - pivot) * factor.x, inner.size * factor.x).grow(2.0)
	else:
		_recalculate_bounds()
	_stale = true
	_reset_incremental_bake()


func rotate_around(pivot: Vector2, angle: float) -> void:
	var cs := cos(angle)
	var sn := sin(angle)
	if is_rich():
		look_m = Transform2D(angle, pivot) * Transform2D(0.0, -pivot) * look_m
	for i in range(points.size()):
		var rel := points[i] - pivot
		points[i] = Vector2(pivot.x + rel.x * cs - rel.y * sn, pivot.y + rel.x * sn + rel.y * cs)
	for i in range(shape_control_points.size()):
		var rel := shape_control_points[i] - pivot
		shape_control_points[i] = Vector2(pivot.x + rel.x * cs - rel.y * sn, pivot.y + rel.x * sn + rel.y * cs)
	if shape_type != "":
		shape_center = pivot + (shape_center - pivot).rotated(angle)
		shape_rotation = wrapf(shape_rotation + angle, -PI, PI)
	_recalculate_bounds()
	_stale = true
	_reset_incremental_bake()


func flip_around(pivot: Vector2, horizontal: bool) -> void:
	var sx := -1.0 if horizontal else 1.0
	var sy := 1.0 if horizontal else -1.0
	for i in range(points.size()):
		var rel := points[i] - pivot
		points[i] = Vector2(pivot.x + rel.x * sx, pivot.y + rel.y * sy)
	for i in range(shape_control_points.size()):
		var rel := shape_control_points[i] - pivot
		shape_control_points[i] = Vector2(pivot.x + rel.x * sx, pivot.y + rel.y * sy)
	if shape_type != "":
		var crel := shape_center - pivot
		shape_center = Vector2(pivot.x + crel.x * sx, pivot.y + crel.y * sy)
		shape_rotation = wrapf(-shape_rotation, -PI, PI)
		if shape_type == "coords":
			if horizontal:
				coord_origin_frac.x = 1.0 - coord_origin_frac.x
			else:
				coord_origin_frac.y = 1.0 - coord_origin_frac.y
	_recalculate_bounds()
	_stale = true
	_reset_incremental_bake()


static func eval_quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return u * u * p0 + (2.0 * u * t) * p1 + (t * t) * p2


static func eval_catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	# Centripetal Catmull-Rom (alpha = 0.5) prevents cusps, loops, and overshoot
	# on unevenly spaced control points.
	var t0 := 0.0
	var t1 := maxf(1e-4, sqrt(p0.distance_to(p1)))
	var t2 := t1 + maxf(1e-4, sqrt(p1.distance_to(p2)))
	var t3 := t2 + maxf(1e-4, sqrt(p2.distance_to(p3)))
	var u := lerpf(t1, t2, clampf(t, 0.0, 1.0))

	var a1 := p0 * ((t1 - u) / (t1 - t0)) + p1 * ((u - t0) / (t1 - t0))
	var a2 := p1 * ((t2 - u) / (t2 - t1)) + p2 * ((u - t1) / (t2 - t1))
	var a3 := p2 * ((t3 - u) / (t3 - t2)) + p3 * ((u - t2) / (t3 - t2))

	var b1 := a1 * ((t2 - u) / (t2 - t0)) + a2 * ((u - t0) / (t2 - t0))
	var b2 := a2 * ((t3 - u) / (t3 - t1)) + a3 * ((u - t1) / (t3 - t1))

	return b1 * ((t2 - u) / (t2 - t1)) + b2 * ((u - t1) / (t2 - t1))


static func solve_natural_spline(cps: PackedVector2Array) -> Dictionary:
	# C2 Natural Cubic Spline with centripetal parameterization (smooth continuous curvature,
	# zero straight-leg endpoint distortion, and no overshoot on uneven handle spacing).
	var n := cps.size()
	var h := PackedFloat32Array()
	var m := PackedVector2Array()
	m.resize(n)
	m.fill(Vector2.ZERO)
	if n < 3:
		return {"h": h, "m": m}
	h.resize(n - 1)
	for i in range(n - 1):
		h[i] = maxf(1e-3, sqrt(cps[i].distance_to(cps[i + 1])))
	var interior := n - 2
	var c_prime := PackedFloat32Array()
	var d_prime := PackedVector2Array()
	c_prime.resize(interior)
	d_prime.resize(interior)
	for k in range(interior):
		var i := k + 1
		var a_k := h[i - 1]
		var b_k := 2.0 * (h[i - 1] + h[i])
		var c_k := h[i]
		var rhs := 6.0 * ((cps[i + 1] - cps[i]) / h[i] - (cps[i] - cps[i - 1]) / h[i - 1])
		if k == 0:
			c_prime[0] = c_k / b_k
			d_prime[0] = rhs / b_k
		else:
			var denom := b_k - a_k * c_prime[k - 1]
			c_prime[k] = (c_k / denom) if (k < interior - 1) else 0.0
			d_prime[k] = (rhs - a_k * d_prime[k - 1]) / denom
	m[n - 2] = d_prime[interior - 1]
	for k in range(interior - 2, -1, -1):
		m[k + 1] = d_prime[k] - c_prime[k] * m[k + 2]
	return {"h": h, "m": m}


static func eval_natural_spline_span(cps: PackedVector2Array, sp: Dictionary, s_i: int, t: float) -> Vector2:
	var h_arr: PackedFloat32Array = sp["h"]
	var m_arr: PackedVector2Array = sp["m"]
	var hi := h_arr[s_i]
	var u := 1.0 - t
	var coeff := (hi * hi) / 6.0
	return u * cps[s_i] + t * cps[s_i + 1] + coeff * ((u * u * u - u) * m_arr[s_i] + (t * t * t - t) * m_arr[s_i + 1])


func is_curve_corner(idx: int) -> bool:
	return idx >= 0 and idx < curve_corner_flags.size() and curve_corner_flags[idx] != 0

func has_any_curve_corner() -> bool:
	for b in curve_corner_flags:
		if b != 0:
			return true
	return false

func ensure_curve_corner_flags() -> void:
	var n := shape_control_points.size()
	if curve_corner_flags.size() < n:
		var old_n := curve_corner_flags.size()
		curve_corner_flags.resize(n)
		for i in range(old_n, n):
			curve_corner_flags[i] = 0
	elif curve_corner_flags.size() > n:
		curve_corner_flags.resize(n)

func toggle_curve_corner(idx: int) -> void:
	ensure_curve_corner_flags()
	if idx < 0 or idx >= curve_corner_flags.size():
		return
	curve_corner_flags[idx] = 0 if curve_corner_flags[idx] != 0 else 1

static func _is_cf_corner(corner_flags: PackedByteArray, idx: int) -> bool:
	return idx >= 0 and idx < corner_flags.size() and corner_flags[idx] != 0

static func _has_any_cf_corner(corner_flags: PackedByteArray) -> bool:
	for b in corner_flags:
		if b != 0:
			return true
	return false

static func _curve_hermite_tangents(cps: PackedVector2Array, closed: bool, corner_flags: PackedByteArray, seg_idx: int) -> Array[Vector2]:
	var n := cps.size()
	var i := seg_idx % n
	var j := (seg_idx + 1) % n if closed else mini(n - 1, seg_idx + 1)
	var pa := cps[i]
	var pb := cps[j]
	var chord := pb - pa
	var ta: Vector2
	if _is_cf_corner(corner_flags, i):
		ta = chord
	else:
		var prev_p: Vector2
		if closed:
			prev_p = cps[(i + n - 1) % n]
		elif i > 0:
			prev_p = cps[i - 1]
		else:
			prev_p = pa * 2.0 - pb
		ta = 0.5 * (pb - prev_p)
	var tb: Vector2
	if _is_cf_corner(corner_flags, j):
		tb = chord
	else:
		var next_p: Vector2
		if closed:
			next_p = cps[(j + 1) % n]
		elif j < n - 1:
			next_p = cps[j + 1]
		else:
			next_p = pb * 2.0 - pa
		tb = 0.5 * (next_p - pa)
	return [ta, tb]

static func _eval_hermite(pa: Vector2, pb: Vector2, ta: Vector2, tb: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	var h00 := 2.0 * t3 - 3.0 * t2 + 1.0
	var h10 := t3 - 2.0 * t2 + t
	var h01 := -2.0 * t3 + 3.0 * t2
	var h11 := t3 - t2
	return h00 * pa + h10 * ta + h01 * pb + h11 * tb

static func eval_curve_midpoint(cps: PackedVector2Array, closed: bool, corner_flags: PackedByteArray, seg_idx: int) -> Vector2:
	var n := cps.size()
	if n < 2:
		return cps[0] if n == 1 else Vector2.ZERO
	if not closed and not _has_any_cf_corner(corner_flags):
		if n == 3:
			return eval_quad_bezier(cps[0], cps[1], cps[2], 0.25 if seg_idx == 0 else 0.75)
		var sp := solve_natural_spline(cps)
		return eval_natural_spline_span(cps, sp, clampi(seg_idx, 0, n - 2), 0.5)
	var i := seg_idx % n
	var j := (seg_idx + 1) % n if closed else mini(n - 1, seg_idx + 1)
	if _is_cf_corner(corner_flags, i) and _is_cf_corner(corner_flags, j):
		return cps[i].lerp(cps[j], 0.5)
	var tangs := _curve_hermite_tangents(cps, closed, corner_flags, seg_idx)
	return _eval_hermite(cps[i], cps[j], tangs[0], tangs[1], 0.5)

static func sample_curve_control_points(cps: PackedVector2Array, closed: bool = false, corner_flags: PackedByteArray = PackedByteArray()) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := cps.size()
	if n < 2:
		return cps.duplicate()
	if n == 2:
		return PackedVector2Array([cps[0], cps[1]])
	var any_corner := _has_any_cf_corner(corner_flags)
	if not closed and not any_corner:
		if n == 3:
			var segs := 64
			out.resize(segs + 1)
			for i in range(segs + 1):
				out[i] = eval_quad_bezier(cps[0], cps[1], cps[2], float(i) / float(segs))
			return out
		var sp := solve_natural_spline(cps)
		out.append(cps[0])
		for s_i in range(n - 1):
			var span_segs := clampi(roundi(cps[s_i].distance_to(cps[s_i + 1]) * 0.45), 24, 48)
			for k in range(1, span_segs + 1):
				out.append(eval_natural_spline_span(cps, sp, s_i, float(k) / float(span_segs)))
		return out
	# Closed splines and/or mixed straight + smooth corners
	var seg_count := n if closed else (n - 1)
	out.append(cps[0])
	for s_i in range(seg_count):
		var i := s_i % n
		var j := (s_i + 1) % n if closed else (s_i + 1)
		var pa := cps[i]
		var pb := cps[j]
		if _is_cf_corner(corner_flags, i) and _is_cf_corner(corner_flags, j):
			out.append(pb)
		else:
			var tangs := _curve_hermite_tangents(cps, closed, corner_flags, s_i)
			var span_segs := clampi(int(ceil(pa.distance_to(pb) / 2.8)), 16, 48)
			for k in range(1, span_segs + 1):
				out.append(_eval_hermite(pa, pb, tangs[0], tangs[1], float(k) / float(span_segs)))
	return out


static func default_coord_origin_frac(axes_mode: int) -> Vector2:
	if axes_mode == 1:
		return Vector2(-1.0, 1.0)
	elif axes_mode == 2:
		return Vector2(-1.0, 0.0)
	return Vector2.ZERO


func _coords_local_to_world(lp: Vector2) -> Vector2:
	return shape_center + lp.rotated(shape_rotation)


func get_coord_origin_world() -> Vector2:
	var hw := maxf(8.0, shape_half_size.x)
	var hh := maxf(8.0, shape_half_size.y)
	if coord_axes_mode == 3:
		return _coords_local_to_world(Vector2.ZERO)
	var ox := clampf(coord_origin_frac.x, -1.0, 1.0) * hw
	var oy := clampf(coord_origin_frac.y, -1.0, 1.0) * hh
	return _coords_local_to_world(Vector2(ox, oy))


func rebuild_shape_geometry(width_override: float = -1.0, rebuild_mesh_now: bool = true) -> void:
	if shape_type == "":
		return
	var w := width_override if width_override > 0.0 else (widths[0] if not widths.is_empty() else 2.5)
	if shape_type == "line":
		if points.size() >= 2:
			points = PackedVector2Array([points[0], points[points.size() - 1]])
			widths = PackedFloat32Array([w, w])
	elif shape_type == "arrow":
		var p0 := shape_control_points[0] if shape_control_points.size() >= 2 else (points[0] if points.size() >= 2 else Vector2.ZERO)
		var p1 := shape_control_points[1] if shape_control_points.size() >= 2 else (points[1] if points.size() >= 2 else Vector2.ZERO)
		# A third point, where the arrow passes through halfway, bends it.
		var mid := shape_control_points[2] if shape_control_points.size() >= 3 else Vector2.INF
		if mid != Vector2.INF and mid.distance_to((p0 + p1) * 0.5) < maxf(0.75, p0.distance_to(p1) * 0.012):
			mid = Vector2.INF
		shape_control_points = PackedVector2Array([p0, p1]) if mid == Vector2.INF else PackedVector2Array([p0, p1, mid])
		var shaft := arrow_line()
		var d := p1 - p0
		var len_d := d.length()
		var base_head := maxf(6.0, w * 5.2)
		if len_d > 0.001:
			base_head = minf(base_head, maxf(10.0, len_d * 0.38))
		var head_len := base_head * clampf(arrow_head_scale, 0.35, 3.5)
		if len_d > 0.001:
			head_len = minf(head_len, len_d * (0.85 if arrow_head_style < 4 else 0.45))
		points = shaft.duplicate()
		points.append_array(_arrow_wings(shaft, head_len))
		if arrow_head_style >= 4:
			shaft.reverse()
			points.append_array(_arrow_wings(shaft, head_len))
		widths.resize(points.size())
		widths.fill(w)
		shape_center = (p0 + p1) * 0.5
		shape_rotation = d.angle()
	elif shape_type == "rect":
		var hw := maxf(2.0, shape_half_size.x)
		var hh := maxf(2.0, shape_half_size.y)
		var cr := minf(maxf(0.0, shape_corner_radius), minf(hw, hh))
		if cr > 0.25:
			var arc_len_r := (PI * 0.5) * cr
			var arc_steps := clampi(int(ceil(arc_len_r / 2.5)), 12, 40)
			var pts_out := PackedVector2Array()
			var centers := [
				Vector2(hw - cr, -hh + cr),
				Vector2(hw - cr, hh - cr),
				Vector2(-hw + cr, hh - cr),
				Vector2(-hw + cr, -hh + cr)
			]
			var start_angs := [-PI * 0.5, 0.0, PI * 0.5, PI]
			for ci in range(4):
				var cc: Vector2 = centers[ci]
				var a0: float = start_angs[ci]
				for k in range(arc_steps + 1):
					var a := a0 + (PI * 0.5) * float(k) / float(arc_steps)
					var lp := cc + Vector2(cos(a) * cr, sin(a) * cr)
					pts_out.append(shape_center + lp.rotated(shape_rotation))
			pts_out.append(pts_out[0])
			points = pts_out
			widths.resize(points.size())
			widths.fill(w)
		else:
			var corners := [
				Vector2(-hw, -hh),
				Vector2(hw, -hh),
				Vector2(hw, hh),
				Vector2(-hw, hh),
				Vector2(-hw, -hh)
			]
			points.resize(5)
			widths.resize(5)
			for i in range(5):
				points[i] = shape_center + corners[i].rotated(shape_rotation)
				widths[i] = w
	elif shape_type == "circle":
		var rx := maxf(2.0, shape_half_size.x)
		var ry := maxf(2.0, shape_half_size.y)
		var approx_perim := TAU * sqrt(0.5 * (rx * rx + ry * ry))
		var segs := clampi(int(ceil(approx_perim / 4.0)), 96, 192)
		points.resize(segs + 1)
		widths.resize(segs + 1)
		var cs := cos(shape_rotation)
		var sn := sin(shape_rotation)
		for i in range(segs + 1):
			var a := TAU * float(i) / float(segs)
			var lx := cos(a) * rx
			var ly := sin(a) * ry
			points[i] = shape_center + Vector2(lx * cs - ly * sn, lx * sn + ly * cs)
			widths[i] = w
	elif shape_type == "triangle":
		if shape_control_points.size() >= 3:
			var v0 := shape_control_points[0]
			var v1 := shape_control_points[1]
			var v2 := shape_control_points[2]
			shape_center = (v0 + v1 + v2) / 3.0
			var l01 := v0.distance_to(v1)
			var l12 := v1.distance_to(v2)
			var l20 := v2.distance_to(v0)
			var perim := l01 + l12 + l20
			var area2 := absf((v1 - v0).cross(v2 - v0))
			var cr := 0.0
			if shape_corner_radius > 0.25 and l01 > 0.5 and l12 > 0.5 and l20 > 0.5 and area2 > 1.0:
				var inradius := area2 / perim
				cr = minf(maxf(0.0, shape_corner_radius), inradius * 0.96)
			if cr > 0.25:
				var verts := [v0, v1, v2]
				var pts_out := PackedVector2Array()
				for i in range(3):
					var prev_v: Vector2 = verts[(i + 2) % 3]
					var cur_v: Vector2 = verts[i]
					var next_v: Vector2 = verts[(i + 1) % 3]
					var u1 := (prev_v - cur_v).normalized()
					var u2 := (next_v - cur_v).normalized()
					var half_a := acos(clampf(u1.dot(u2), -0.9999, 0.9999)) * 0.5
					var t_dist := cr / maxf(0.001, tan(half_a))
					var p_in := cur_v + u1 * t_dist
					var p_out := cur_v + u2 * t_dist
					var bis := (u1 + u2).normalized()
					var arc_c := cur_v + bis * (cr / maxf(0.001, sin(half_a)))
					var a_in := (p_in - arc_c).angle()
					var da := wrapf((p_out - arc_c).angle() - a_in, -PI, PI)
					var arc_steps := clampi(int(ceil(absf(da) * cr / 2.5)), 12, 48)
					for k in range(arc_steps + 1):
						var a := a_in + da * (float(k) / float(arc_steps))
						pts_out.append(arc_c + Vector2(cos(a), sin(a)) * cr)
				pts_out.append(pts_out[0])
				points = pts_out
				widths.resize(points.size())
				widths.fill(w)
			else:
				points = PackedVector2Array([v0, v1, v2, v0])
				widths = PackedFloat32Array([w, w, w, w])
	elif shape_type == "curve":
		if shape_control_points.size() >= 3:
			points = sample_curve_control_points(shape_control_points, curve_closed, curve_corner_flags)
			widths.resize(points.size())
			widths.fill(w)
			var sum_c := Vector2.ZERO
			for p in shape_control_points:
				sum_c += p
			shape_center = sum_c / float(shape_control_points.size())
	elif shape_type == "coords":
		var hw := maxf(8.0, shape_half_size.x)
		var hh := maxf(8.0, shape_half_size.y)
		shape_half_size = Vector2(hw, hh)
		if coord_grid:
			if fill_alpha <= 0.001:
				fill_alpha = 0.22
		else:
			fill_alpha = 0.0
		var trace := PackedVector2Array()
		if coord_axes_mode == 3:
			var org := _coords_local_to_world(Vector2.ZERO)
			var x_end := _coords_local_to_world(Vector2(hw, 0.0))
			var y_end := _coords_local_to_world(Vector2(0.0, -hh))
			var z_len := minf(hw, hh) * 0.92
			var z_end := _coords_local_to_world(Vector2(-0.70710678, 0.70710678) * z_len)
			trace = PackedVector2Array([org, x_end, org, y_end, org, z_end])
		else:
			var ox := clampf(coord_origin_frac.x, -1.0, 1.0) * hw
			var oy := clampf(coord_origin_frac.y, -1.0, 1.0) * hh
			var org := _coords_local_to_world(Vector2(ox, oy))
			var x_min := _coords_local_to_world(Vector2(-hw, oy))
			var x_max := _coords_local_to_world(Vector2(hw, oy))
			var y_bot := _coords_local_to_world(Vector2(ox, hh))
			var y_top := _coords_local_to_world(Vector2(ox, -hh))
			var raw_t: Array[Vector2] = [x_min, org, x_max, org, y_bot, org, y_top]
			for pt in raw_t:
				if trace.is_empty() or trace[trace.size() - 1].distance_squared_to(pt) > 0.25:
					trace.append(pt)
			if trace.size() < 2:
				trace = PackedVector2Array([org, x_max, org, y_top])
		points = trace
		widths.resize(points.size())
		widths.fill(w)
	elif shape_type == "grid":
		var hw := maxf(8.0, shape_half_size.x)
		var hh := maxf(8.0, shape_half_size.y)
		shape_half_size = Vector2(hw, hh)
		var c0 := _coords_local_to_world(Vector2(-hw, -hh))
		var c1 := _coords_local_to_world(Vector2(hw, -hh))
		var c2 := _coords_local_to_world(Vector2(hw, hh))
		var c3 := _coords_local_to_world(Vector2(-hw, hh))
		points = PackedVector2Array([c0, c1, c2, c3, c0])
		widths = PackedFloat32Array([w, w, w, w, w])
	if rebuild_mesh_now:
		finalize()
	else:
		_recalculate_bounds()
		_stale = true
		_reset_incremental_bake()


func get_max_corner_radius() -> float:
	if shape_type == "rect":
		return maxf(1.0, minf(shape_half_size.x, shape_half_size.y))
	elif shape_type == "triangle" and shape_control_points.size() >= 3:
		var v0 := shape_control_points[0]
		var v1 := shape_control_points[1]
		var v2 := shape_control_points[2]
		var perim := v0.distance_to(v1) + v1.distance_to(v2) + v2.distance_to(v0)
		var area2 := absf((v1 - v0).cross(v2 - v0))
		if perim > 0.5 and area2 > 1.0:
			return maxf(1.0, (area2 / perim) * 0.96)
		return 1.0
	return 0.0


func _reset_incremental_bake() -> void:
	if _lv != null:
		var keep_pv := _lv.pv
		var keep_pw := _lv.pw
		_lv = null
		if not keep_pv.is_empty():
			_lv = LiveState.new()
			_lv.pv = keep_pv
			_lv.pw = keep_pw
	if preview_mesh != null:
		preview_mesh.clear_surfaces()


func _append_segment_and_join(a: Vector2, b: Vector2, ra: float, rb: float, tris: PackedVector2Array, state: Dictionary) -> void:
	var d := b - a
	var l := d.length()
	var inv_l := 1.0 / l
	var dir := d * inv_l
	var nrm := Vector2(-dir.y, dir.x)
	var s := clampf((ra - rb) * inv_l, -0.98, 0.98)
	var c := sqrt(1.0 - s * s)
	var ln := nrm * c + dir * s
	var rn := -nrm * c + dir * s

	var la := a + ln * ra
	var rra := a + rn * ra
	var lb := b + ln * rb
	var rrb := b + rn * rb

	var has_seg: bool = state["has_seg"]
	var is_hairpin := false
	if has_seg:
		var prev_dir: Vector2 = state["prev_dir"]
		var prev_ln: Vector2 = state["prev_ln"]
		var prev_rn: Vector2 = state["prev_rn"]
		var prev_lb: Vector2 = state["prev_lb"]
		var prev_rrb: Vector2 = state["prev_rrb"]
		is_hairpin = (prev_dir.dot(dir) < -0.99)
		if not is_hairpin:
			if prev_ln.distance_squared_to(ln) < 1e-10:
				la = prev_lb
			if prev_rn.distance_squared_to(rn) < 1e-10:
				rra = prev_rrb

		if is_hairpin:
			_append_disc(a, ra, tris)
		else:
			var p_rn: Vector2 = state["prev_rn"]
			var p_ln: Vector2 = state["prev_ln"]
			if p_rn.distance_squared_to(rn) >= 1e-10 and p_rn.cross(rn) > 0.0:
				_append_fan_exact(a, ra, p_rn, rn, state["prev_rrb"], rra, tris)
			if p_ln.distance_squared_to(ln) >= 1e-10 and ln.cross(p_ln) > 0.0:
				_append_fan_exact(a, ra, ln, p_ln, la, state["prev_lb"], tris)

	var base := tris.size()
	tris.resize(base + 12)
	tris[base] = a
	tris[base + 1] = la
	tris[base + 2] = lb
	tris[base + 3] = a
	tris[base + 4] = lb
	tris[base + 5] = b
	tris[base + 6] = a
	tris[base + 7] = b
	tris[base + 8] = rrb
	tris[base + 9] = a
	tris[base + 10] = rrb
	tris[base + 11] = rra

	state["has_seg"] = true
	state["prev_dir"] = dir
	state["prev_ln"] = ln
	state["prev_rn"] = rn
	state["prev_lb"] = lb
	state["prev_rrb"] = rrb


func update_mesh() -> void:
	if not _dirty:
		return
	_dirty = false

	if has_look() and shape_type == "":
		if look_full > 0.0:
			_update_look()
		else:
			_rebuild_mesh()
		return
	if not is_dashed and not is_hull and shape_type == "" and (_lv == null or points.size() >= _lv.count):
		if _lv == null:
			_lv = LiveState.new()
		var bake_state := {
			"has_seg": _lv.has_seg,
			"prev_dir": _lv.prev_dir,
			"prev_ln": _lv.prev_ln,
			"prev_rn": _lv.prev_rn,
			"prev_lb": _lv.prev_lb,
			"prev_rrb": _lv.prev_rrb
		}
		var n_pts := points.size()
		while _lv.count < n_pts:
			var p := points[_lv.count]
			var r := maxf(widths[_lv.count], 0.01) * 0.5
			if has_tones():
				var nb := _band_at(_lv.count)
				if nb != _lv.band:
					if not _lv.tris.is_empty():
						_freeze_live_tris()
					_lv.band = nb
			_lv.count += 1
			if _lv.has_start and p.distance_squared_to(_lv.last_p) < MIN_PT_DIST_SQ:
				continue
			if not _lv.has_start:
				_append_disc(p, r, _lv.tris)
				_lv.last_p = p
				_lv.last_r = r
				_lv.has_start = true
			else:
				_append_segment_and_join(_lv.last_p, p, _lv.last_r, r, _lv.tris, bake_state)
				_lv.last_p = p
				_lv.last_r = r

		_lv.has_seg = bake_state["has_seg"]
		_lv.prev_dir = bake_state["prev_dir"]
		_lv.prev_ln = bake_state["prev_ln"]
		_lv.prev_rn = bake_state["prev_rn"]
		_lv.prev_lb = bake_state["prev_lb"]
		_lv.prev_rrb = bake_state["prev_rrb"]

		if not _lv.has_start and _lv.pv.is_empty():
			_build(PackedVector2Array())
			_build_preview(PackedVector2Array())
			_lv.mesh_count = _lv.count
			return

		if _lv.count != _lv.mesh_count:
			if _lv.tris.size() > LIVE_FREEZE_VERTS:
				# Set this stretch aside; otherwise a long stroke would upload all of
				# itself again for every new point.
				_freeze_live_tris()
			_build(_lv.tris)
			_lv.mesh_count = _lv.count

		var pv_tris := PackedVector2Array()
		var cur_p := _lv.last_p
		var cur_r := _lv.last_r
		var has_start := _lv.has_start
		for j in range(_lv.pv.size()):
			var p := _lv.pv[j]
			var r := maxf(_lv.pw[j], 0.01) * 0.5
			if has_start and p.distance_squared_to(cur_p) < MIN_PT_DIST_SQ:
				continue
			if not has_start:
				_append_disc(p, r, pv_tris)
				cur_p = p
				cur_r = r
				has_start = true
			else:
				_append_segment_and_join(cur_p, p, cur_r, r, pv_tris, bake_state)
				cur_p = p
				cur_r = r
		if has_start:
			_append_disc(cur_p, cur_r, pv_tris)
		_build_preview(pv_tris)
		if fill_alpha > 0.001 and not is_hull:
			var fpts := points.duplicate()
			if not _lv.pv.is_empty():
				fpts.append_array(_lv.pv)
			_build_fill(_generate_fill_tris(fpts))
		elif fill_mesh != null:
			fill_mesh.clear_surfaces()
		return

	var pts := points.duplicate()
	var ws := widths.duplicate()
	if _lv != null:
		for i in _lv.pv.size():
			pts.append(_lv.pv[i])
			ws.append(_lv.pw[i])
		# Everything is drawn from here on; stretches set aside while it was still a freehand
		# stroke would stay on screen behind the shape.
		_lv.brush = null
		_lv.frozen.clear()
		_lv.frozen_bands.clear()
		_lv.tris.clear()
		_lv.count = 0
		_lv.mesh_count = -1
		_lv.has_start = false
		_lv.has_seg = false

	_build_preview(PackedVector2Array())
	_build(_generate_continuous_mesh(pts, ws))
	if fill_alpha > 0.001 and not is_hull:
		_build_fill(_generate_fill_tris(pts))
	elif fill_mesh != null:
		fill_mesh.clear_surfaces()


# The next points of a stroke with a look. Only what is new gets worked out and uploaded.
func _update_look() -> void:
	if _lv == null:
		_lv = LiveState.new()
	if _lv.brush == null or points.size() < _lv.count:
		if wash != null:
			_lv.brush = wash.copy()
			_lv.brush.flow_on(wash_ink)
		else:
			_lv.brush = _brush_run(full_width())
		_lv.count = 0
		_lv.chunks.clear()
		_lv.open.clear()
	var b: RefCounted = _lv.brush
	if points.size() > _lv.count:
		b.feed(points, widths, _bands(_lv.count), _lv.count, sense)
		_lv.count = points.size()
	var done := _parts(b)
	for k: int in done:
		var tris: PackedVector2Array = done[k][0]
		if done[k].size() > 5 and done[k][5].field:
			continue
		var o: Array = _lv.open.get(k, [null, 0])
		if tris.size() != int(o[1]):
			o = [_mesh_of(tris, o[0], done[k][1], done[k][4], done[k][5] if done[k].size() > 5 else null), tris.size()]
			if tris.size() > LIVE_FREEZE_VERTS:
				if not _lv.chunks.has(k):
					_lv.chunks[k] = []
				_lv.chunks[k].append(o[0])
				o = [null, 0]
				# Finished: the brush starts over with an empty list.
				tris.clear()
				if done[k][1] != null:
					var inks: PackedColorArray = done[k][1]
					inks.clear()
				if done[k].size() > 5:
					done[k][5].uvs.clear()
					done[k][5].cust.clear()
			_lv.open[k] = o
	var e: RefCounted = b.copy()
	var pb := PackedInt32Array()
	if has_tones():
		pb.resize(_lv.pv.size())
		pb.fill(_band_at(points.size()))
	var now := {}
	for k: String in sense:
		var row: PackedByteArray = sense[k]
		if not row.is_empty():
			now[k] = PackedByteArray([row[row.size() - 1]])
	e.feed(_lv.pv, _lv.pw, pb, 0, now)
	e.end()
	var ends := _parts(e)
	var keys := {}
	for part: Dictionary in [_lv.chunks, _lv.open, ends]:
		for k: int in part:
			keys[k] = true
	var order: Array = keys.keys()
	order.sort()
	_lv.looks = []
	for k: int in order:
		# Colors of a rich brush are part of its mesh and already made for the page.
		var rich: bool = (done.has(k) and done[k][1] != null) or (ends.has(k) and ends[k][1] != null)
		var col := Color.WHITE if rich else _look_color(k)
		var field: RefCounted = done[k][5] if done.has(k) and done[k].size() > 5 and done[k][5].field else null
		var tail: RefCounted = ends[k][5] if ends.has(k) and ends[k].size() > 5 and ends[k][5].field else null
		if field != null or tail != null:
			# Tiles the open end touches are drawn as it leaves them.
			if field != null:
				for at: Vector2i in field.tiles:
					if tail == null or not tail.tiles.has(at):
						_lv.looks.append([field.tiles[at].to_mesh(), col, true])
			if tail != null:
				for at: Vector2i in tail.tiles:
					_lv.looks.append([tail.tiles[at].to_mesh(), col, true])
			if wash != null:
				# What the new stroke has not reached yet.
				var old: Dictionary = wash.paint.tiles
				for at: Vector2i in old:
					if not (field != null and field.tiles.has(at)) and not (tail != null and tail.tiles.has(at)):
						_lv.looks.append([old[at].to_mesh(), col, true])
			continue
		for m in _lv.chunks.get(k, []):
			_lv.looks.append([m, col, rich])
		if _lv.open.has(k) and int(_lv.open[k][1]) > 0:
			_lv.looks.append([_lv.open[k][0], col, rich])
		if ends.has(k) and not (ends[k][0] as PackedVector2Array).is_empty():
			_lv.ends[k] = _mesh_of(ends[k][0], _lv.ends.get(k), ends[k][1], ends[k][4], ends[k][5] if ends[k].size() > 5 else null)
			_lv.looks.append([_lv.ends[k], col, rich])
	Brush.Paint.turn_page()
	# Others ask these whether there is anything to see.
	mesh = _lv.looks[0][0] if not _lv.looks.is_empty() else null
	if fill_alpha > 0.001:
		var all := points.duplicate()
		all.append_array(_lv.pv)
		_build_fill(_generate_fill_tris(all))


func _mesh_of(tris: PackedVector2Array, into: Variant, inks: Variant = null, grit := Vector2.ZERO, paint: RefCounted = null) -> ArrayMesh:
	if paint != null:
		return Brush.Paint.make_mesh([paint.verts, paint.cols, paint.uvs, paint.cust, null], into if into is ArrayMesh else null)
	var m: ArrayMesh = into if into is ArrayMesh else ArrayMesh.new()
	m.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = tris
	if inks != null:
		arrays[Mesh.ARRAY_COLOR] = inks
		if grit != Vector2.ZERO:
			arrays[Mesh.ARRAY_TEX_UV] = PaperGrain.spread(grit, tris.size())
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


func finalize() -> void:
	clear_preview()
	_rebuild_mesh()


# Watercolor that is still wet. New strokes that touch it run into it and become one with it.
var wet_until := 0
var wet_brush: RefCounted = null         # its brush as the pen left it, to go on from
var wash: RefCounted = null              # while drawing: the brush of the wash this one runs into
var wash_ink := 1.0                      # and how strong its color may be
var hidden := false                      # while it is part of the stroke being drawn


## The brush after all of the stroke, ready to go on. May take a while, for any thread.
func brush_so_far() -> RefCounted:
	var b := _brush_run(full_width())
	b.feed(points, widths, _bands(), 0, sense)
	return b


## Whether watercolor of this look can flow together with other watercolor.
func can_flow() -> bool:
	return not look.is_empty() and not is_highlighter and Brush.value(look, "stay") > 0.0 and is_glaze() and tone_kind == 0 and shape_type == "" and fill_alpha <= 0.001 and not is_dashed \
		and look_m == Transform2D.IDENTITY and not ["grad", "tint", "twin", "across", "more", "by_none", "offset"].any(func(k: String) -> bool: return look.has(k))


## Whether a place is on the stroke or next to it.
func comes_near(p: Vector2, r: float) -> bool:
	if not bounds.grow(r).has_point(p):
		return false
	if _runs_of != points.size():
		_find_runs()
	for k in _runs.size():
		if _runs[k].grow(r).has_point(p):
			for i in range(k * RUN, mini(k * RUN + RUN, points.size())):
				var a := points[i]
				var b := points[mini(i + 1, points.size() - 1)]
				var far := widths[i] * 0.5 + r
				if p.distance_squared_to(Geometry2D.get_closest_point_to_segment(p, a, b)) <= far * far:
					return true
	return false


const MIX := ["mix_r", "mix_g", "mix_b", "mix_a", "mix2_r", "mix2_g", "mix2_b", "mix2_a"]


## This wash with another stroke that ran into it, as a new stroke.
func with_wash(s: Stroke) -> Stroke:
	var m := render_clone()
	var n := points.size()
	var full := maxf(full_width(), 0.01)
	var mine := Brush.value(look, "opacity") / maxf(s.wash_ink, 0.01)
	m.look = s.look.duplicate(true)
	m.points.append_array(s.points)
	m.widths.append_array(s.widths)
	if n > 0 and m.points[n].distance_to(m.points[n - 1]) < MIN_SEG * 1.5:
		m.points[n] += Vector2(MIN_SEG * 1.5, 0.0)
	var gaps: PackedByteArray = sense.get("gap", PackedByteArray()).duplicate()
	gaps.resize(m.points.size())
	gaps[n] = 255
	var all := {}
	for k: String in sense.keys() + s.sense.keys():
		if k == "gap":
			var more: PackedByteArray = s.sense.get("gap", PackedByteArray())
			for i in more.size():
				if more[i] > 0:
					gaps[n + i] = 255
			continue
		var row := PackedByteArray()
		var was: PackedByteArray = sense.get(k, PackedByteArray())
		if not was.is_empty():
			row = was.duplicate()
			var last := row[row.size() - 1]
			while row.size() < n:
				row.append(last)
			if k.ends_with("_a") and mine < 0.999:
				for i in n:
					row[i] = roundi(row[i] * mine)
		else:
			row.resize(n)
			var at := MIX.find(k)
			row.fill(clampi(roundi((color[at % 4] if at % 4 < 3 else minf(mine, 1.0)) * 255.0), 0, 255) if at >= 0 else int({"aim": 32, "barrel": 0}.get(k, 150)))
		var more: PackedByteArray = s.sense.get(k, PackedByteArray())
		var fill := more[more.size() - 1] if not more.is_empty() else 150
		for i in s.points.size():
			row.append(more[i] if i < more.size() else fill)
		all[k] = row
	all["gap"] = gaps
	m.sense = all
	m.look_full = 0.0
	m.look_k = full / maxf(0.0001, m._mean_width())
	m._recalculate_bounds()
	return m


var later: Array = NONE                  # what the pen drew, until the finished stroke has been worked out


## Like finalize(), for strokes that take long: they are worked out in the background with the part
## of the page they are in. Until then "later" shows them.
func finalize_later() -> void:
	later = live_draw_list().duplicate()
	mesh = null
	preview_mesh = null
	extra_color_meshes = []
	_lv = null
	release_standalone_meshes(true)
	_dirty = false
	_cold = true
	_recalculate_bounds()


func _rebuild_mesh() -> void:
	if _lv != null and _lv.brush != null:
		_lv = null
		mesh = null
	_dirty = false
	_stale = false
	_reset_incremental_bake()
	_build(_generate_continuous_mesh(points, widths))
	if fill_alpha > 0.001 and not is_hull:
		_build_fill(_generate_fill_tris(points))
	else:
		cached_fill_tris = PackedVector2Array()
		if fill_mesh != null:
			fill_mesh.clear_surfaces()
	_recalculate_bounds()


func _recalculate_bounds() -> void:
	_runs_of = -1
	if points.is_empty():
		bounds = Rect2()
		return
	var mn := points[0]
	var mx := points[0]
	var wmax := 0.0
	for i in points.size():
		mn = mn.min(points[i])
		mx = mx.max(points[i])
		wmax = maxf(wmax, widths[i])
	if shape_type == "coords":
		var hw := maxf(8.0, shape_half_size.x)
		var hh := maxf(8.0, shape_half_size.y)
		var corners := [
			Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh)
		]
		for c in corners:
			var wc := _coords_local_to_world(c)
			mn = mn.min(wc)
			mx = mx.max(wc)
		bounds = Rect2(mn, mx - mn).grow(maxf(wmax * 4.0, 14.0))
	else:
		var side := wmax * 0.5
		if has_look():
			side = maxf(side, maxf(wmax, full_width()) * Brush.reach(look))
		bounds = Rect2(mn, mx - mn).grow(side + 2.0)
	if not bounds.is_finite() and _heal():
		_recalculate_bounds()


# Tapered strokes of older versions could end in a width that was not a number, which broke the
# selection box around them. The neighbor's value is the right one.
func _heal() -> bool:
	var ok_w := 1.0
	var ok_p := Vector2.ZERO
	for i in points.size():
		if is_finite(widths[i]) and points[i].is_finite():
			ok_w = widths[i]
			ok_p = points[i]
			break
	var fixed := false
	for i in points.size():
		if is_finite(widths[i]):
			ok_w = widths[i]
		else:
			widths[i] = ok_w
			fixed = true
		if points[i].is_finite():
			ok_p = points[i]
		else:
			points[i] = ok_p
			fixed = true
	if fixed:
		_stale = true
	return fixed


# ---------------------------------------------------------------- Mesh generation

static func _arc_step(r: float) -> float:
	var rr := maxf(r, edge_tolerance * 2.0)
	var step := 2.0 * acos(clampf(1.0 - edge_tolerance / rr, -1.0, 1.0))
	return clampf(step, TAU / float(max_circle_segs), TAU / float(min_circle_segs))


func _append_coord_segment(p0: Vector2, p1: Vector2, w: float, dashed: bool, tris: PackedVector2Array) -> void:
	var seg_len := p0.distance_to(p1)
	if seg_len < 0.05:
		return
	if dashed:
		var dash_len := maxf(4.0, w * 3.2 * clampf(dash_scale, 0.25, 5.0))
		var gap_len := maxf(3.0, w * 2.4 * clampf(gap_scale, 0.25, 5.0))
		var pos := 0.0
		var in_dash := true
		while pos < seg_len - 0.0001:
			var take := minf(dash_len if in_dash else gap_len, seg_len - pos)
			if in_dash:
				var pa := p0.lerp(p1, pos / seg_len)
				var pb := p0.lerp(p1, (pos + take) / seg_len)
				_append_polyline_mesh(PackedVector2Array([pa, pb]), PackedFloat32Array([w, w]), tris)
			pos += take
			in_dash = not in_dash
	else:
		_append_polyline_mesh(PackedVector2Array([p0, p1]), PackedFloat32Array([w, w]), tris)


func _append_flat_quad(p0: Vector2, p1: Vector2, w: float, tris: PackedVector2Array) -> void:
	var d := p1 - p0
	var seg_len := d.length()
	if seg_len < 0.05:
		return
	var nrm := Vector2(-d.y, d.x) / seg_len * (w * 0.5)
	var a0 := p0 + nrm
	var a1 := p0 - nrm
	var b0 := p1 + nrm
	var b1 := p1 - nrm
	tris.append(a0)
	tris.append(b0)
	tris.append(b1)
	tris.append(a0)
	tris.append(b1)
	tris.append(a1)


func _append_flat_segment(p0: Vector2, p1: Vector2, w: float, dashed: bool, tris: PackedVector2Array) -> void:
	var seg_len := p0.distance_to(p1)
	if seg_len < 0.05:
		return
	if dashed:
		var dash_len := maxf(4.0, w * 3.2 * clampf(dash_scale, 0.25, 5.0))
		var gap_len := maxf(3.0, w * 2.4 * clampf(gap_scale, 0.25, 5.0))
		var pos := 0.0
		var in_dash := true
		while pos < seg_len - 0.0001:
			var take := minf(dash_len if in_dash else gap_len, seg_len - pos)
			if in_dash:
				_append_flat_quad(p0.lerp(p1, pos / seg_len), p0.lerp(p1, (pos + take) / seg_len), w, tris)
			pos += take
			in_dash = not in_dash
	else:
		_append_flat_quad(p0, p1, w, tris)


## The line of an arrow without its heads, from the first end to the second
func arrow_line() -> PackedVector2Array:
	var p := shape_control_points
	if p.size() < 2:
		return PackedVector2Array([points[0], points[1]]) if points.size() >= 2 else PackedVector2Array([Vector2.ZERO, Vector2.ZERO])
	if p.size() < 3:
		return PackedVector2Array([p[0], p[1]])
	var ctl := 2.0 * p[2] - (p[0] + p[1]) * 0.5
	var out := PackedVector2Array()
	for i in 29:
		var t := i / 28.0
		out.append(p[0].lerp(ctl, t).lerp(ctl.lerp(p[1], t), t))
	return out


# The head at the end of a line: one wing, the tip, the other wing
static func _arrow_wings(line: PackedVector2Array, size: float) -> PackedVector2Array:
	var tip := line[-1]
	# The direction over the length of the head, so that it sits well on a bent line too.
	var from := line[0]
	for i in range(line.size() - 2, -1, -1):
		from = line[i]
		if from.distance_to(tip) >= size * 0.7:
			break
	var dir := (tip - from).normalized() if tip.distance_to(from) > 0.001 else Vector2.RIGHT
	var side := Vector2(-dir.y, dir.x) * size * 0.48
	return PackedVector2Array([tip - dir * size + side, tip, tip - dir * size - side])


# How many points belong to the line itself
func _arrow_shaft_n(n: int) -> int:
	return maxi(2, n - (6 if arrow_head_style >= 4 else 3))


# Takes a length off the end of a line.
static func _cut_end(line: PackedVector2Array, by: float) -> PackedVector2Array:
	var out := line.duplicate()
	while out.size() > 2 and out[-2].distance_to(out[-1]) <= by:
		by -= out[-2].distance_to(out[-1])
		out.remove_at(out.size() - 1)
	var last := out[-2].distance_to(out[-1])
	if last > 0.0001:
		out[-1] = out[-1].lerp(out[-2], clampf(by / last, 0.0, 0.98))
	return out


func _append_coord_arrow_head(tip: Vector2, dir: Vector2, w: float, tris: PackedVector2Array) -> void:
	var d := dir.normalized()
	var perp := Vector2(-d.y, d.x)
	var head_len := clampf(maxf(6.0, w * 4.5) * clampf(arrow_head_scale, 0.35, 3.0), 5.0, 48.0)
	var head_half_w := head_len * 0.45
	var lw := tip - d * head_len + perp * head_half_w
	var rw := tip - d * head_len - perp * head_half_w
	if arrow_head_style & 3 >= 2:
		_append_polyline_mesh(PackedVector2Array([lw, tip, rw, lw]), PackedFloat32Array([w, w, w, w]), tris)
		if arrow_head_style & 3 == 3:
			tris.append(lw)
			tris.append(tip)
			tris.append(rw)
	else:
		_append_polyline_mesh(PackedVector2Array([lw, tip, rw]), PackedFloat32Array([w, w, w]), tris)


func _append_coord_ticks_along(org: Vector2, axis_dir: Vector2, arm_len: float, has_arrow: bool, head_len: float, step: float, tick_half: float, tick_w: float, tris: PackedVector2Array) -> void:
	var max_d := arm_len - (head_len * 1.15 if has_arrow else tick_w)
	if max_d < step * 0.99:
		return
	var perp := Vector2(-axis_dir.y, axis_dir.x)
	var max_count := mini(120, int(floor(max_d / step)))
	for k in range(1, max_count + 1):
		var c := org + axis_dir * (float(k) * step)
		_append_polyline_mesh(PackedVector2Array([c - perp * tick_half, c + perp * tick_half]), PackedFloat32Array([tick_w, tick_w]), tris)


func _generate_fill_tris(pts_in: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	if shape_type == "coords":
		if not coord_grid:
			return out
		var w := widths[0] if not widths.is_empty() else 2.0
		var gw := maxf(0.6, w * 0.45)
		var hw := maxf(8.0, shape_half_size.x)
		var hh := maxf(8.0, shape_half_size.y)
		var step := maxf(8.0, coord_tick_step)
		if coord_axes_mode == 3:
			var z_len := minf(hw, hh) * 0.92
			var x_dir := Vector2.RIGHT.rotated(shape_rotation)
			var z_dir := Vector2(-0.70710678, 0.70710678).rotated(shape_rotation)
			var org := _coords_local_to_world(Vector2.ZERO)
			var nx := mini(60, int(floor(hw / step)))
			var nz := mini(60, int(floor(z_len / step)))
			for kx in range(1, nx + 1):
				var p0 := org + x_dir * (float(kx) * step)
				var p1 := p0 + z_dir * z_len
				_append_polyline_mesh(PackedVector2Array([p0, p1]), PackedFloat32Array([gw, gw]), out)
			for kz in range(1, nz + 1):
				var p0 := org + z_dir * (float(kz) * step)
				var p1 := p0 + x_dir * hw
				_append_polyline_mesh(PackedVector2Array([p0, p1]), PackedFloat32Array([gw, gw]), out)
		else:
			var ox := clampf(coord_origin_frac.x, -1.0, 1.0) * hw
			var oy := clampf(coord_origin_frac.y, -1.0, 1.0) * hh
			var k_pos_x := mini(120, int(floor((hw - ox) / step)))
			for kx in range(1, k_pos_x + 1):
				var x := ox + float(kx) * step
				_append_polyline_mesh(PackedVector2Array([_coords_local_to_world(Vector2(x, -hh)), _coords_local_to_world(Vector2(x, hh))]), PackedFloat32Array([gw, gw]), out)
			var k_neg_x := mini(120, int(floor((ox + hw) / step)))
			for kx in range(1, k_neg_x + 1):
				var x := ox - float(kx) * step
				_append_polyline_mesh(PackedVector2Array([_coords_local_to_world(Vector2(x, -hh)), _coords_local_to_world(Vector2(x, hh))]), PackedFloat32Array([gw, gw]), out)
			var k_pos_y := mini(120, int(floor((hh - oy) / step)))
			for ky in range(1, k_pos_y + 1):
				var y := oy + float(ky) * step
				_append_polyline_mesh(PackedVector2Array([_coords_local_to_world(Vector2(-hw, y)), _coords_local_to_world(Vector2(hw, y))]), PackedFloat32Array([gw, gw]), out)
			var k_neg_y := mini(120, int(floor((oy + hh) / step)))
			for ky in range(1, k_neg_y + 1):
				var y := oy - float(ky) * step
				_append_polyline_mesh(PackedVector2Array([_coords_local_to_world(Vector2(-hw, y)), _coords_local_to_world(Vector2(hw, y))]), PackedFloat32Array([gw, gw]), out)
		return out
	if pts_in.size() < 3 or shape_type == "line":
		return out
	if shape_type == "arrow" and pts_in.size() >= 5:
		if arrow_head_style & 3 != 3:
			for i in range(_arrow_shaft_n(pts_in.size()), pts_in.size() - 2, 3):
				out.append_array(pts_in.slice(i, i + 3))
		return out
	var poly := PackedVector2Array()
	poly.resize(pts_in.size())
	var n := 0
	for i in range(pts_in.size()):
		var p := pts_in[i]
		if n > 0 and p.distance_squared_to(poly[n - 1]) < 0.25:
			continue
		poly[n] = p
		n += 1
	while n > 1 and poly[n - 1].distance_squared_to(poly[0]) < 0.25:
		n -= 1
	if n < 3:
		return out
	poly.resize(n)
	var idx := Geometry2D.triangulate_polygon(poly)
	if not idx.is_empty():
		out.resize(idx.size())
		for i in range(idx.size()):
			out[i] = poly[idx[i]]
		return out
	# Self-intersecting freehand polygon fallback (Xournal++ style clean fill via Clipper2)
	var simple_polys := Geometry2D.merge_polygons(poly, PackedVector2Array())
	if simple_polys.is_empty():
		simple_polys = Geometry2D.offset_polygon(poly, 0.05)
	for sp in simple_polys:
		if sp.size() < 3:
			continue
		var sidx := Geometry2D.triangulate_polygon(sp)
		if sidx.is_empty():
			continue
		var base := out.size()
		out.resize(base + sidx.size())
		for i in range(sidx.size()):
			out[base + i] = sp[sidx[i]]
	return out


func _append_even(line: PackedVector2Array, w: float, tris: PackedVector2Array) -> void:
	if line.size() < 2:
		return
	var ws := PackedFloat32Array()
	ws.resize(line.size())
	ws.fill(w)
	_append_polyline_mesh(line, ws, tris)


func _generate_continuous_mesh(pts_in: PackedVector2Array, ws_in: PackedFloat32Array) -> PackedVector2Array:
	if is_hull:
		return _generate_fill_tris(pts_in)

	var tris := PackedVector2Array()
	if pts_in.is_empty():
		return tris

	if shape_type == "coords":
		var w := ws_in[0] if not ws_in.is_empty() else 2.0
		var hw := maxf(8.0, shape_half_size.x)
		var hh := maxf(8.0, shape_half_size.y)
		var head_len := clampf(maxf(6.0, w * 4.5) * clampf(arrow_head_scale, 0.35, 3.0), 5.0, 48.0)
		var step := maxf(8.0, coord_tick_step)
		var tick_half := maxf(3.5, w * 2.2)
		var tick_w := maxf(0.8, w * 0.75)
		if coord_axes_mode == 3:
			var org := _coords_local_to_world(Vector2.ZERO)
			var x_dir := Vector2.RIGHT.rotated(shape_rotation)
			var y_dir := Vector2.UP.rotated(shape_rotation)
			var z_dir := Vector2(-0.70710678, 0.70710678).rotated(shape_rotation)
			var z_len := minf(hw, hh) * 0.92
			var x_end := org + x_dir * hw
			var y_end := org + y_dir * hh
			var z_end := org + z_dir * z_len
			if coord_arrows == 2:
				var nx_end := org - x_dir * hw
				var ny_end := org - y_dir * hh
				var nz_len := z_len * 0.65
				var nz_end := org - z_dir * nz_len
				_append_coord_segment(nx_end, x_end, w, is_dashed, tris)
				_append_coord_segment(ny_end, y_end, w, is_dashed, tris)
				_append_coord_segment(nz_end, z_end, w, is_dashed, tris)
				if hw > head_len * 1.35:
					_append_coord_arrow_head(x_end, x_dir, w, tris)
					_append_coord_arrow_head(nx_end, -x_dir, w, tris)
				if hh > head_len * 1.35:
					_append_coord_arrow_head(y_end, y_dir, w, tris)
					_append_coord_arrow_head(ny_end, -y_dir, w, tris)
				if z_len > head_len * 1.35:
					_append_coord_arrow_head(z_end, z_dir, w, tris)
				if nz_len > head_len * 1.35:
					_append_coord_arrow_head(nz_end, -z_dir, w, tris)
				if coord_ticks:
					_append_coord_ticks_along(org, -x_dir, hw, hw > head_len * 1.35, head_len, step, tick_half, tick_w, tris)
					_append_coord_ticks_along(org, -y_dir, hh, hh > head_len * 1.35, head_len, step, tick_half, tick_w, tris)
					_append_coord_ticks_along(org, -z_dir, nz_len, nz_len > head_len * 1.35, head_len, step, tick_half, tick_w, tris)
			else:
				_append_coord_segment(org, x_end, w, is_dashed, tris)
				_append_coord_segment(org, y_end, w, is_dashed, tris)
				_append_coord_segment(org, z_end, w, is_dashed, tris)
				if coord_arrows >= 1:
					if hw > head_len * 1.35:
						_append_coord_arrow_head(x_end, x_dir, w, tris)
					if hh > head_len * 1.35:
						_append_coord_arrow_head(y_end, y_dir, w, tris)
					if z_len > head_len * 1.35:
						_append_coord_arrow_head(z_end, z_dir, w, tris)
			if coord_ticks:
				_append_coord_ticks_along(org, x_dir, hw, coord_arrows >= 1, head_len, step, tick_half, tick_w, tris)
				_append_coord_ticks_along(org, y_dir, hh, coord_arrows >= 1, head_len, step, tick_half, tick_w, tris)
				_append_coord_ticks_along(org, z_dir, z_len, coord_arrows >= 1, head_len, step, tick_half, tick_w, tris)
		else:
			var ox := clampf(coord_origin_frac.x, -1.0, 1.0) * hw
			var oy := clampf(coord_origin_frac.y, -1.0, 1.0) * hh
			var org := _coords_local_to_world(Vector2(ox, oy))
			var x_min := _coords_local_to_world(Vector2(-hw, oy))
			var x_max := _coords_local_to_world(Vector2(hw, oy))
			var y_top := _coords_local_to_world(Vector2(ox, -hh))
			var y_bot := _coords_local_to_world(Vector2(ox, hh))
			var x_dir := Vector2.RIGHT.rotated(shape_rotation)
			var y_up_dir := Vector2.UP.rotated(shape_rotation)
			_append_coord_segment(x_min, x_max, w, is_dashed, tris)
			_append_coord_segment(y_bot, y_top, w, is_dashed, tris)
			var len_px := hw - ox
			var len_nx := ox + hw
			var len_py := oy + hh
			var len_ny := hh - oy
			var arr_px := coord_arrows >= 1 and len_px > head_len * 1.35
			var arr_py := coord_arrows >= 1 and len_py > head_len * 1.35
			var arr_nx := coord_arrows == 2 and len_nx > head_len * 1.35
			var arr_ny := coord_arrows == 2 and len_ny > head_len * 1.35
			if arr_px:
				_append_coord_arrow_head(x_max, x_dir, w, tris)
			if arr_py:
				_append_coord_arrow_head(y_top, y_up_dir, w, tris)
			if arr_nx:
				_append_coord_arrow_head(x_min, -x_dir, w, tris)
			if arr_ny:
				_append_coord_arrow_head(y_bot, -y_up_dir, w, tris)
			if coord_ticks:
				_append_coord_ticks_along(org, x_dir, len_px, arr_px, head_len, step, tick_half, tick_w, tris)
				_append_coord_ticks_along(org, -x_dir, len_nx, arr_nx, head_len, step, tick_half, tick_w, tris)
				_append_coord_ticks_along(org, y_up_dir, len_py, arr_py, head_len, step, tick_half, tick_w, tris)
				_append_coord_ticks_along(org, -y_up_dir, len_ny, arr_ny, head_len, step, tick_half, tick_w, tris)
		return tris

	if shape_type == "grid":
		cached_extra_color_tris.clear()
		var w := ws_in[0] if not ws_in.is_empty() else 2.0
		var hw := maxf(8.0, shape_half_size.x)
		var hh := maxf(8.0, shape_half_size.y)
		# Outer rectangle border
		_append_coord_segment(_coords_local_to_world(Vector2(-hw, -hh)), _coords_local_to_world(Vector2(hw, -hh)), w, is_dashed, tris)
		_append_coord_segment(_coords_local_to_world(Vector2(-hw, hh)), _coords_local_to_world(Vector2(hw, hh)), w, is_dashed, tris)
		_append_coord_segment(_coords_local_to_world(Vector2(-hw, -hh)), _coords_local_to_world(Vector2(-hw, hh)), w, is_dashed, tris)
		_append_coord_segment(_coords_local_to_world(Vector2(hw, -hh)), _coords_local_to_world(Vector2(hw, hh)), w, is_dashed, tris)
		# Interior horizontal & vertical lines (supports individually moved/removed/styled lines)
		var extra_buckets: Dictionary = {}
		var rfs := get_grid_row_fracs()
		for ri in range(rfs.size()):
			var y := lerpf(-hh, hh, clampf(rfs[ri], 0.01, 0.99))
			var st_r: Variant = grid_line_styles.get("r:%d" % ri, null)
			var lw_r := float((st_r as Dictionary).get("w", w)) if st_r is Dictionary else w
			if lw_r <= 0.01:
				lw_r = w
			var lc_r := str((st_r as Dictionary).get("c", "")) if st_r is Dictionary else ""
			var pa := _coords_local_to_world(Vector2(-hw, y))
			var pb := _coords_local_to_world(Vector2(hw, y))
			if lc_r.is_empty():
				_append_flat_segment(pa, pb, lw_r, is_dashed, tris)
			else:
				if not extra_buckets.has(lc_r):
					extra_buckets[lc_r] = PackedVector2Array()
				var b_arr: PackedVector2Array = extra_buckets[lc_r]
				_append_flat_segment(pa, pb, lw_r, is_dashed, b_arr)
				extra_buckets[lc_r] = b_arr
		var cfs := get_grid_col_fracs()
		for ci in range(cfs.size()):
			var x := lerpf(-hw, hw, clampf(cfs[ci], 0.01, 0.99))
			var st_c: Variant = grid_line_styles.get("c:%d" % ci, null)
			var lw_c := float((st_c as Dictionary).get("w", w)) if st_c is Dictionary else w
			if lw_c <= 0.01:
				lw_c = w
			var lc_c := str((st_c as Dictionary).get("c", "")) if st_c is Dictionary else ""
			var pa := _coords_local_to_world(Vector2(x, -hh))
			var pb := _coords_local_to_world(Vector2(x, hh))
			if lc_c.is_empty():
				_append_flat_segment(pa, pb, lw_c, is_dashed, tris)
			else:
				if not extra_buckets.has(lc_c):
					extra_buckets[lc_c] = PackedVector2Array()
				var b_arr: PackedVector2Array = extra_buckets[lc_c]
				_append_flat_segment(pa, pb, lw_c, is_dashed, b_arr)
				extra_buckets[lc_c] = b_arr
		for hex_k in extra_buckets.keys():
			var b_tris: PackedVector2Array = extra_buckets[hex_k]
			if not b_tris.is_empty():
				cached_extra_color_tris.append({"color": Color.html(str(hex_k)), "tris": b_tris})
		return tris

	if shape_type == "arrow" and pts_in.size() >= 5:
		var n := _arrow_shaft_n(pts_in.size())
		var line := pts_in.slice(0, n)
		var kind := arrow_head_style & 3
		var w := ws_in[0]
		var back := false
		for i in range(n, pts_in.size() - 2, 3):
			var lw := pts_in[i]
			var tip := pts_in[i + 1]
			var rw := pts_in[i + 2]
			var head := ((lw + rw) * 0.5).distance_to(tip)
			if kind > 0:
				if back:
					line.reverse()
				line = _cut_end(line, head * (0.72 if kind == 1 else 1.0))
				if back:
					line.reverse()
			back = true
			_append_polyline_mesh(PackedVector2Array([lw, tip, rw, lw] if kind >= 2 else [lw, tip, rw]), PackedFloat32Array([w, w, w, w] if kind >= 2 else [w, w, w]), tris)
			if kind == 3:
				tris.append_array(PackedVector2Array([lw, tip, rw]))
		if is_dashed:
			var on_len := maxf(4.0, w * 3.2 * clampf(dash_scale, 0.25, 5.0))
			var off_len := maxf(3.0, w * 2.4 * clampf(gap_scale, 0.25, 5.0))
			var in_dash := true
			var left := on_len
			var dash := PackedVector2Array([line[0]])
			for i in line.size() - 1:
				var a := line[i]
				var b := line[i + 1]
				var seg := a.distance_to(b)
				var at := 0.0
				while seg - at > left:
					at += left
					var q := a.lerp(b, at / seg)
					if in_dash:
						dash.append(q)
						_append_even(dash, w, tris)
					in_dash = not in_dash
					dash = PackedVector2Array([q])
					left = on_len if in_dash else off_len
				left -= seg - at
				if in_dash:
					dash.append(b)
			if in_dash:
				_append_even(dash, w, tris)
		else:
			_append_even(line, w, tris)
		return tris

	if has_look():
		return _look_tris(pts_in, ws_in)

	var toned := has_tones()
	var bands := {}
	if toned:
		cached_extra_color_tris = []

	if is_dashed and pts_in.size() >= 2:
		var dash_i := 0
		var w_sum := 0.0
		for w in ws_in:
			w_sum += w
		var avg_w := w_sum / float(maxi(1, ws_in.size()))
		var dash_len := maxf(4.0, avg_w * 3.2 * clampf(dash_scale, 0.25, 5.0))
		var gap_len := maxf(3.0, avg_w * 2.4 * clampf(gap_scale, 0.25, 5.0))
		var in_dash := true
		var rem := dash_len
		var sub_pts := PackedVector2Array([pts_in[0]])
		var sub_ws := PackedFloat32Array([ws_in[0]])

		for i in range(pts_in.size() - 1):
			var p0 := pts_in[i]
			var p1 := pts_in[i + 1]
			var w0 := ws_in[i]
			var w1 := ws_in[i + 1]
			var seg_len := p0.distance_to(p1)
			if seg_len < 0.0001:
				continue
			var pos := 0.0
			while pos < seg_len - 0.0001:
				var take := minf(rem, seg_len - pos)
				var t_end := (pos + take) / seg_len
				var p_end := p0.lerp(p1, t_end)
				var w_end := lerpf(w0, w1, t_end)
				if in_dash:
					sub_pts.append(p_end)
					sub_ws.append(w_end)
				pos += take
				rem -= take
				if rem <= 0.0001:
					if in_dash:
						_append_polyline_mesh(sub_pts, sub_ws, _band_tris(dash_i, tris, bands) if toned else tris)
						sub_pts.clear()
						sub_ws.clear()
						in_dash = false
						rem = gap_len
					else:
						in_dash = true
						dash_i = i
						rem = dash_len
						sub_pts = PackedVector2Array([p_end])
						sub_ws = PackedFloat32Array([w_end])
		if in_dash and not sub_pts.is_empty():
			_append_polyline_mesh(sub_pts, sub_ws, _band_tris(dash_i, tris, bands) if toned else tris)
		return _store_bands(bands, tris, pts_in[0]) if toned else tris

	if toned:
		# Each stretch of one tone is a line of its own; their round ends hide the seams.
		var from := 0
		var n_p := pts_in.size()
		for i in range(1, n_p + 1):
			if i == n_p or _band_at(i) != _band_at(from):
				var to := mini(i, n_p - 1)
				_append_polyline_mesh(pts_in.slice(from, to + 1), ws_in.slice(from, to + 1), _band_tris(from, tris, bands))
				from = i
		return _store_bands(bands, tris, pts_in[0])

	_append_polyline_mesh(pts_in, ws_in, tris)
	return tris


func _band_tris(i: int, base: PackedVector2Array, bands: Dictionary) -> PackedVector2Array:
	var b := _band_at(i)
	if b == 0 and tone_kind == TONE_BLEND:
		return base
	if not bands.has(b):
		bands[b] = PackedVector2Array()
	return bands[b]


func _store_bands(bands: Dictionary, base: PackedVector2Array, at: Vector2) -> PackedVector2Array:
	for b: int in bands:
		cached_extra_color_tris.append({"color": band_color(b), "tris": bands[b]})
	if base.is_empty():
		# Drawing code takes a stroke without main triangles for an empty one.
		for k in 3:
			base.append(at)
	return base


## The colors to go with append_lod_tris().
func append_lod_cols(out: PackedColorArray, min_step: float) -> void:
	var step_sq := min_step * min_step
	var a := points[0]
	var last := points.size() - 1
	if last == 0:
		for k in 6:
			out.append(band_color(_band_at(0)))
		return
	for i in range(1, points.size()):
		if (points[i] - a).length_squared() < step_sq and i != last:
			continue
		var c := band_color(_band_at(i))
		for k in 6:
			out.append(c)
		a = points[i]


func _append_polyline_mesh(pts_in: PackedVector2Array, ws_in: PackedFloat32Array, tris: PackedVector2Array) -> void:
	var n_in := pts_in.size()
	if n_in == 0:
		return

	# 0. Merge near-duplicate points using squared distance (no sqrt)
	var pts := PackedVector2Array()
	var rad := PackedFloat32Array()
	pts.resize(n_in)
	rad.resize(n_in)
	var n := 0
	var last_p := Vector2.ZERO
	for i in n_in:
		var p := pts_in[i]
		if n > 0 and p.distance_squared_to(last_p) < MIN_PT_DIST_SQ:
			continue
		pts[n] = p
		rad[n] = maxf(ws_in[i], 0.01) * 0.5
		last_p = p
		n += 1

	if n == 0:
		return
	if n == 1:
		var w1 := _append_disc_at(pts[0], rad[0], tris, tris.size())
		tris.resize(w1)
		return

	# Pre-allocate buffer geometrically to avoid O(N^2) realloc+memcpy churn on long strokes.
	var wpos := tris.size()
	tris.resize(wpos + n * 18 + 96)

	# Start cap
	wpos = _append_disc_at(pts[0], rad[0], tris, wpos)

	var prev_dir := Vector2.ZERO
	var prev_ln := Vector2.ZERO
	var prev_rn := Vector2.ZERO
	var prev_lb := Vector2.ZERO
	var prev_rrb := Vector2.ZERO

	# Single pass: watertight segment triangulation + exact outer round joins
	for i in range(n - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var ra := rad[i]
		var rb := rad[i + 1]

		var d := b - a
		var l := d.length()
		var inv_l := 1.0 / l
		var dir := d * inv_l
		var nrm := Vector2(-dir.y, dir.x)
		var s := clampf((ra - rb) * inv_l, -0.98, 0.98)
		var c := sqrt(1.0 - s * s)
		var ln := nrm * c + dir * s
		var rn := -nrm * c + dir * s

		var la := a + ln * ra
		var rra := a + rn * ra
		var lb := b + ln * rb
		var rrb := b + rn * rb

		var is_hairpin := (i > 0 and prev_dir.dot(dir) < -0.99)
		if i > 0 and not is_hairpin:
			if prev_ln.distance_squared_to(ln) < 1e-10:
				la = prev_lb
			if prev_rn.distance_squared_to(rn) < 1e-10:
				rra = prev_rrb

		# Round join at vertex a (check both outer wedges independently for tapered widths)
		if i > 0:
			if is_hairpin:
				wpos = _append_disc_at(a, ra, tris, wpos)
			else:
				if prev_rn.distance_squared_to(rn) >= 1e-10 and prev_rn.cross(rn) > 0.0:
					wpos = _append_fan_exact_at(a, ra, prev_rn, rn, prev_rrb, rra, tris, wpos)
				if prev_ln.distance_squared_to(ln) >= 1e-10 and ln.cross(prev_ln) > 0.0:
					wpos = _append_fan_exact_at(a, ra, ln, prev_ln, la, prev_lb, tris, wpos)

		# Triangulate through centerline vertices `a` and `b` so there are no T-junctions
		if wpos + 12 > tris.size():
			tris.resize(maxi(tris.size() * 2, wpos + 12))
		tris[wpos] = a
		tris[wpos + 1] = la
		tris[wpos + 2] = lb
		tris[wpos + 3] = a
		tris[wpos + 4] = lb
		tris[wpos + 5] = b
		tris[wpos + 6] = a
		tris[wpos + 7] = b
		tris[wpos + 8] = rrb
		tris[wpos + 9] = a
		tris[wpos + 10] = rrb
		tris[wpos + 11] = rra
		wpos += 12

		prev_dir = dir
		prev_ln = ln
		prev_rn = rn
		prev_lb = lb
		prev_rrb = rrb

	# End cap
	wpos = _append_disc_at(pts[n - 1], rad[n - 1], tris, wpos)
	tris.resize(wpos)


## Full disc of radius r around c using incremental 2D rotation (1 cos/sin total), writing at `wpos`.
func _append_disc_at(c: Vector2, r: float, v: PackedVector2Array, wpos: int) -> int:
	var seg := ceili(TAU / _arc_step(r))
	var need := seg * 3
	if wpos + need > v.size():
		v.resize(maxi(v.size() * 2, wpos + need))
	var step_ang := TAU / float(seg)
	var cs := cos(step_ang)
	var sn := sin(step_ang)
	var vx := r
	var vy := 0.0
	var first := Vector2(c.x + r, c.y)
	var prev := first
	var idx := wpos
	for i in range(1, seg):
		var nx := vx * cs - vy * sn
		vy = vx * sn + vy * cs
		vx = nx
		var q := Vector2(c.x + vx, c.y + vy)
		v[idx] = c
		v[idx + 1] = prev
		v[idx + 2] = q
		idx += 3
		prev = q
	v[idx] = c
	v[idx + 1] = prev
	v[idx + 2] = first
	return wpos + need


## Full disc of radius r around c using incremental 2D rotation (1 cos/sin total).
func _append_disc(c: Vector2, r: float, v: PackedVector2Array) -> void:
	var wpos := _append_disc_at(c, r, v, v.size())
	v.resize(wpos)


## Circular wedge around c from unit direction `from_n` to `to_n`, sharing exact endpoints `from_pt` and `to_pt`, writing at `wpos`.
func _append_fan_exact_at(c: Vector2, r: float, from_n: Vector2, to_n: Vector2, from_pt: Vector2, to_pt: Vector2, v: PackedVector2Array, wpos: int) -> int:
	if from_pt == to_pt:
		return wpos
	var dot_n := clampf(from_n.dot(to_n), -1.0, 1.0)

	# Fast path: single triangle is already within edge_tolerance (zero trig)
	if dot_n > 0.0 and r * (1.0 - dot_n) * 0.25 <= edge_tolerance:
		if wpos + 3 > v.size():
			v.resize(maxi(v.size() * 2, wpos + 3))
		v[wpos] = c
		v[wpos + 1] = from_pt
		v[wpos + 2] = to_pt
		return wpos + 3

	var angle := from_n.angle_to(to_n)
	var steps := maxi(1, ceili(absf(angle) / _arc_step(r)))
	if steps == 1:
		if wpos + 3 > v.size():
			v.resize(maxi(v.size() * 2, wpos + 3))
		v[wpos] = c
		v[wpos + 1] = from_pt
		v[wpos + 2] = to_pt
		return wpos + 3

	# Incremental 2D rotation (1 cos/sin total)
	var need := steps * 3
	if wpos + need > v.size():
		v.resize(maxi(v.size() * 2, wpos + need))
	var step_ang := angle / float(steps)
	var cs := cos(step_ang)
	var sn := sin(step_ang)
	var vx := from_n.x * r
	var vy := from_n.y * r
	var prev := from_pt
	var idx := wpos
	for k in range(1, steps):
		var nx := vx * cs - vy * sn
		vy = vx * sn + vy * cs
		vx = nx
		var q := Vector2(c.x + vx, c.y + vy)
		v[idx] = c
		v[idx + 1] = prev
		v[idx + 2] = q
		idx += 3
		prev = q
	v[idx] = c
	v[idx + 1] = prev
	v[idx + 2] = to_pt
	return wpos + need


## Circular wedge around c from unit direction `from_n` to `to_n`, sharing exact endpoints `from_pt` and `to_pt`.
func _append_fan_exact(c: Vector2, r: float, from_n: Vector2, to_n: Vector2, from_pt: Vector2, to_pt: Vector2, v: PackedVector2Array) -> void:
	var wpos := _append_fan_exact_at(c, r, from_n, to_n, from_pt, to_pt, v, v.size())
	v.resize(wpos)


func _build(v: PackedVector2Array) -> void:
	cached_tris = v
	_mesh_dirty = false
	if v.is_empty():
		if mesh != null:
			mesh.clear_surfaces()
		return
	if mesh == null:
		mesh = ArrayMesh.new()
	else:
		mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	extra_color_meshes.clear()
	for entry in cached_extra_color_tris:
		var ev: PackedVector2Array = entry["tris"]
		if ev.is_empty():
			continue
		var em := ArrayMesh.new()
		var earr := []
		earr.resize(Mesh.ARRAY_MAX)
		earr[Mesh.ARRAY_VERTEX] = ev
		if entry.has("cust"):
			extra_color_meshes.append({"color": Color.WHITE, "mesh": Brush.Paint.make_mesh([ev, entry["cols"], entry["uvs"], entry["cust"], entry["idx"], entry.get("own")]), "from": entry})
			continue
		if entry.has("cols"):
			earr[Mesh.ARRAY_COLOR] = entry["cols"]
			if entry["grit"] != Vector2.ZERO:
				earr[Mesh.ARRAY_TEX_UV] = PaperGrain.spread(entry["grit"], ev.size())
		em.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, earr)
		extra_color_meshes.append({"color": entry["color"], "mesh": em})
		if entry.has("cols"):
			extra_color_meshes[-1]["from"] = entry


func _build_preview(v: PackedVector2Array) -> void:
	if v.is_empty():
		if preview_mesh != null:
			preview_mesh.clear_surfaces()
		return
	if preview_mesh == null:
		preview_mesh = ArrayMesh.new()
	else:
		preview_mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	preview_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


func _build_fill(v: PackedVector2Array) -> void:
	cached_fill_tris = v
	if v.is_empty():
		if fill_mesh != null:
			fill_mesh.clear_surfaces()
		return
	if fill_mesh == null:
		fill_mesh = ArrayMesh.new()
	else:
		fill_mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	fill_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


# ---------------------------------------------------------------- Hit testing
func touches_polygon(poly: PackedVector2Array, poly_bounds: Rect2 = Rect2()) -> bool:
	if poly.size() < 3 or points.is_empty():
		return false
	if poly_bounds.size != Vector2.ZERO and not bounds.intersects(poly_bounds):
		return false

	var has_pb := poly_bounds.size != Vector2.ZERO
	var pb_min_x := poly_bounds.position.x
	var pb_min_y := poly_bounds.position.y
	var pb_max_x := pb_min_x + poly_bounds.size.x
	var pb_max_y := pb_min_y + poly_bounds.size.y

	# 1. Check endpoints + strided vertices first for rapid inside hit, then remaining vertices
	var p_count := points.size()
	if p_count >= 1:
		var p_first := points[0]
		if (not has_pb or (p_first.x >= pb_min_x and p_first.x <= pb_max_x and p_first.y >= pb_min_y and p_first.y <= pb_max_y)) and Geometry2D.is_point_in_polygon(p_first, poly):
			return true
		if p_count > 1:
			var p_last := points[p_count - 1]
			if (not has_pb or (p_last.x >= pb_min_x and p_last.x <= pb_max_x and p_last.y >= pb_min_y and p_last.y <= pb_max_y)) and Geometry2D.is_point_in_polygon(p_last, poly):
				return true
		var vi := 4
		while vi < p_count - 1:
			var p := points[vi]
			if (not has_pb or (p.x >= pb_min_x and p.x <= pb_max_x and p.y >= pb_min_y and p.y <= pb_max_y)) and Geometry2D.is_point_in_polygon(p, poly):
				return true
			vi += 4
		for i in range(1, p_count - 1):
			if (i & 3) == 0:
				continue
			var p := points[i]
			if (not has_pb or (p.x >= pb_min_x and p.x <= pb_max_x and p.y >= pb_min_y and p.y <= pb_max_y)) and Geometry2D.is_point_in_polygon(p, poly):
				return true

	# 2. Check if any segment (including closing border edge for hulls) crosses the lasso.
	#    Precompute polygon edge AABBs once with raw floats (zero Rect2 allocations).
	var seg_count := p_count if is_hull else (p_count - 1)
	if seg_count <= 0:
		return false
	var poly_count := poly.size()
	var qmin_x := PackedFloat32Array()
	var qmax_x := PackedFloat32Array()
	var qmin_y := PackedFloat32Array()
	var qmax_y := PackedFloat32Array()
	qmin_x.resize(poly_count)
	qmax_x.resize(poly_count)
	qmin_y.resize(poly_count)
	qmax_y.resize(poly_count)
	for j in range(poly_count):
		var q1 := poly[j]
		var q2 := poly[(j + 1) % poly_count]
		qmin_x[j] = minf(q1.x, q2.x)
		qmax_x[j] = maxf(q1.x, q2.x)
		qmin_y[j] = minf(q1.y, q2.y)
		qmax_y[j] = maxf(q1.y, q2.y)

	for i in range(seg_count):
		var p1 := points[i]
		var p2 := points[(i + 1) % p_count]
		var sx0 := minf(p1.x, p2.x)
		var sx1 := maxf(p1.x, p2.x)
		var sy0 := minf(p1.y, p2.y)
		var sy1 := maxf(p1.y, p2.y)

		if has_pb and (sx1 < pb_min_x or sx0 > pb_max_x or sy1 < pb_min_y or sy0 > pb_max_y):
			continue

		for j in range(poly_count):
			if sx1 < qmin_x[j] or sx0 > qmax_x[j] or sy1 < qmin_y[j] or sy0 > qmax_y[j]:
				continue
			if Geometry2D.segment_intersects_segment(p1, p2, poly[j], poly[(j + 1) % poly_count]) != null:
				return true
	return false


## Used by the standard eraser: highlights only hit when the eraser crosses their border.
func hit(p: Vector2, r: float) -> bool:
	if not bounds.grow(r).has_point(p):
		return false
	if is_hull:
		var n := points.size()
		if n < 3:
			return false
		for i in range(n):
			var c := Geometry2D.get_closest_point_to_segment(p, points[i], points[(i + 1) % n])
			if c.distance_to(p) <= r:
				return true
		return false
	if points.size() == 1:
		var hw := widths[0] * 0.5
		var d := points[0].distance_to(p)
		return absf(d - hw) <= r if is_highlighter else d <= r + hw
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var hw := maxf(widths[i], widths[i + 1]) * 0.5
		var rad := r + hw
		if maxf(a.x, b.x) < p.x - rad or minf(a.x, b.x) > p.x + rad or maxf(a.y, b.y) < p.y - rad or minf(a.y, b.y) > p.y + rad:
			continue
		var c := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := c.distance_to(p)
		if is_highlighter:
			if absf(d - hw) <= r:
				return true
		else:
			if d <= rad:
				return true
	return false


func hits_segment(seg_a: Vector2, seg_b: Vector2, r: float, seg_bounds: Rect2) -> bool:
	if not bounds.intersects(seg_bounds):
		return false
	if seg_a.distance_squared_to(seg_b) < 1e-4:
		return hit(seg_a, r)
	var n := points.size()
	if n == 0:
		return false
	var r_sq := r * r
	if is_hull:
		if n < 3:
			return false
		var smin_x := minf(seg_a.x, seg_b.x) - r
		var smax_x := maxf(seg_a.x, seg_b.x) + r
		var smin_y := minf(seg_a.y, seg_b.y) - r
		var smax_y := maxf(seg_a.y, seg_b.y) + r
		for i in range(n):
			var p0 := points[i]
			var p1 := points[(i + 1) % n]
			if maxf(p0.x, p1.x) < smin_x or minf(p0.x, p1.x) > smax_x or maxf(p0.y, p1.y) < smin_y or minf(p0.y, p1.y) > smax_y:
				continue
			if Geometry2D.segment_intersects_segment(seg_a, seg_b, p0, p1) != null:
				return true
			var pair := Geometry2D.get_closest_points_between_segments(seg_a, seg_b, p0, p1)
			if pair[0].distance_squared_to(pair[1]) <= r_sq:
				return true
		return false
	if n == 1:
		var hw := widths[0] * 0.5
		var c := Geometry2D.get_closest_point_to_segment(points[0], seg_a, seg_b)
		var d := c.distance_to(points[0])
		return absf(d - hw) <= r if is_highlighter else d <= r + hw
	var sb_min_x := minf(seg_a.x, seg_b.x)
	var sb_max_x := maxf(seg_a.x, seg_b.x)
	var sb_min_y := minf(seg_a.y, seg_b.y)
	var sb_max_y := maxf(seg_a.y, seg_b.y)
	for i in range(n - 1):
		var p0 := points[i]
		var p1 := points[i + 1]
		var hw := maxf(widths[i], widths[i + 1]) * 0.5
		var rad := r + hw
		if maxf(p0.x, p1.x) < sb_min_x - rad or minf(p0.x, p1.x) > sb_max_x + rad or maxf(p0.y, p1.y) < sb_min_y - rad or minf(p0.y, p1.y) > sb_max_y + rad:
			continue
		if Geometry2D.segment_intersects_segment(seg_a, seg_b, p0, p1) != null:
			return true
		var pair := Geometry2D.get_closest_points_between_segments(seg_a, seg_b, p0, p1)
		var d_sq := pair[0].distance_squared_to(pair[1])
		if is_highlighter:
			if absf(sqrt(d_sq) - hw) <= r:
				return true
		elif d_sq <= rad * rad:
			return true
	return false


## Used for single-clicking to select an item (matches image click-to-select behavior).
func hit_select_click(p: Vector2, r: float) -> bool:
	if not bounds.grow(r).has_point(p):
		return false
	if is_hull:
		return points.size() >= 3 and Geometry2D.is_point_in_polygon(p, points)
	if fill_alpha > 0.001 and shape_type != "line" and shape_type != "coords" and points.size() >= 3 and Geometry2D.is_point_in_polygon(p, points):
		return true
	if points.size() == 1:
		return points[0].distance_to(p) <= r + widths[0] * 0.5
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var rad := r + maxf(widths[i], widths[i + 1]) * 0.5
		if maxf(a.x, b.x) < p.x - rad or minf(a.x, b.x) > p.x + rad or maxf(a.y, b.y) < p.y - rad or minf(a.y, b.y) > p.y + rad:
			continue
		var c := Geometry2D.get_closest_point_to_segment(p, a, b)
		if c.distance_to(p) <= rad:
			return true
	return false

# ---------------------------------------------------------------- Partial Erasing

func _make_piece(pts_p: PackedVector2Array, ws_p: PackedFloat32Array, hull_flag: bool) -> Stroke:
	var p := Stroke.new()
	p.color = color
	p.is_highlighter = is_highlighter
	p.opacity = opacity
	p.hl_layer = hl_layer
	p.is_dashed = is_dashed
	p.dash_scale = dash_scale
	p.gap_scale = gap_scale
	p.is_hull = hull_flag
	p.layer_id = layer_id
	if not look.is_empty() and not hull_flag:
		p.copy_look_from(self)
		p.look_k = full_width() / maxf(0.0001, p._mean_width_of(ws_p))
		p.look_from = _way_to(pts_p[0])
	p.shape_type = ""
	p.points = pts_p
	p.widths = ws_p
	var toned := has_tones()
	if (toned or not sense.is_empty()) and not hull_flag:
		# Points of a piece are points of this stroke, except for the new cut ends.
		if toned:
			p.tone_kind = tone_kind
			p.color2 = color2
			p.tones.resize(pts_p.size())
		for k: String in sense:
			if (sense[k] as PackedByteArray).size() > 1:
				p.sense[k].resize(pts_p.size())
		var j := maxi(0, points.find(pts_p[mini(1, pts_p.size() - 1)]) - 1)
		var was := -1
		for i in pts_p.size():
			while j < points.size() - 1 and pts_p[i].distance_squared_to(points[j + 1]) < pts_p[i].distance_squared_to(points[j]):
				j += 1
			if toned:
				p.tones[i] = tones[mini(j, tones.size() - 1)]
			for k: String in sense:
				var row: PackedByteArray = sense[k]
				if row.size() > 1:
					p.sense[k][i] = row[mini(j, row.size() - 1)] if k != "gap" or j != was else 0
			was = j
	p._recalculate_bounds()
	p._stale = true
	return p


## Splits this stroke against an eraser circle, returning {"changed": bool, "pieces": Array[Stroke]}.
func erase_circle(center: Vector2, radius: float) -> Dictionary:
	return _still_one(_without_circle(center, radius))


func erase_polygon(poly: PackedVector2Array, poly_bounds: Rect2 = Rect2()) -> Dictionary:
	return _still_one(_without_polygon(poly, poly_bounds))


# What is left of a wash stays one wash, or its strokes would lie on each other like dry ones.
func _still_one(got: Dictionary) -> Dictionary:
	var parts: Array = got["pieces"]
	if not got["changed"] or parts.size() < 2 or not sense.has("gap"):
		return got
	var full := full_width()
	var m: Stroke = parts[0]
	var rows := {}
	for k: String in sense:
		rows[k] = PackedByteArray()
	for s: Stroke in parts:
		for k: String in rows:
			var row: PackedByteArray = s.sense.get(k, PackedByteArray()).duplicate()
			var fill := row[row.size() - 1] if not row.is_empty() else 0
			while row.size() < s.points.size():
				row.append(0 if k == "gap" else fill)
			if k == "gap":
				row[0] = 255
			rows[k].append_array(row)
	for i in range(1, parts.size()):
		m.points.append_array(parts[i].points)
		m.widths.append_array(parts[i].widths)
	m.sense = rows
	m.look_full = 0.0
	m.look_k = full / maxf(0.0001, m._mean_width())
	m._stale = true
	m._mesh_dirty = true
	m._recalculate_bounds()
	var out: Array[Stroke] = [m]
	return {"changed": true, "pieces": out}


func _without_circle(center: Vector2, radius: float) -> Dictionary:
	if not bounds.grow(radius + 2.0).has_point(center):
		return {"changed": false, "pieces": [self]}

	if is_hull:
		if points.size() < 3:
			return {"changed": false, "pieces": [self]}
		var touched := Geometry2D.is_point_in_polygon(center, points)
		if not touched:
			for i in range(points.size()):
				var cp := Geometry2D.get_closest_point_to_segment(center, points[i], points[(i + 1) % points.size()])
				if cp.distance_to(center) <= radius:
					touched = true
					break
		if not touched:
			return {"changed": false, "pieces": [self]}
		var c_poly := PackedVector2Array()
		c_poly.resize(24)
		for k in range(24):
			var a := TAU * float(k) / 24.0
			c_poly[k] = center + Vector2(cos(a), sin(a)) * radius
		var orig_cw := Geometry2D.is_polygon_clockwise(points)
		var clipped := Geometry2D.clip_polygons(points, c_poly)
		var out_pieces: Array[Stroke] = []
		for poly in clipped:
			if poly.size() >= 3 and Geometry2D.is_polygon_clockwise(poly) == orig_cw:
				var ws := PackedFloat32Array()
				ws.resize(poly.size())
				ws.fill(1.0)
				out_pieces.append(_make_piece(poly, ws, true))
		return {"changed": true, "pieces": out_pieces}

	if points.is_empty():
		return {"changed": false, "pieces": [self]}

	if points.size() == 1:
		var hw := widths[0] * 0.5
		if points[0].distance_to(center) <= radius + (0.0 if is_highlighter else hw):
			return {"changed": true, "pieces": []}
		return {"changed": false, "pieces": [self]}

	# Zero-allocation early out + segment AABB rejection before splitting
	var first_hit_i := -1
	var seg_count := points.size() - 1
	var cx := center.x
	var cy := center.y
	for i in range(seg_count):
		var A := points[i]
		var B := points[i + 1]
		var wA := widths[i]
		var wB := widths[i + 1]
		var clip_r := radius + (0.0 if is_highlighter else (wA + wB) * 0.25)
		if maxf(A.x, B.x) < cx - clip_r or minf(A.x, B.x) > cx + clip_r or maxf(A.y, B.y) < cy - clip_r or minf(A.y, B.y) > cy + clip_r:
			continue
		var r_sq := clip_r * clip_r
		var d := B - A
		var f := A - center
		var a_coef := d.dot(d)
		if f.length_squared() <= r_sq or (B - center).length_squared() <= r_sq:
			first_hit_i = i
			break
		if a_coef < 1e-9:
			continue
		var b_coef := 2.0 * f.dot(d)
		var c_coef := f.length_squared() - r_sq
		var disc := b_coef * b_coef - 4.0 * a_coef * c_coef
		if disc <= 0.0:
			continue
		var sq_disc := sqrt(disc)
		var t1 := (-b_coef - sq_disc) / (2.0 * a_coef)
		var t2 := (-b_coef + sq_disc) / (2.0 * a_coef)
		if t2 > 0.0 and t1 < 1.0:
			first_hit_i = i
			break

	if first_hit_i == -1:
		return {"changed": false, "pieces": [self]}

	var changed := false
	var piece_list: Array[Stroke] = []
	var cur_pts := points.slice(0, first_hit_i + 1) if first_hit_i > 0 else PackedVector2Array()
	var cur_ws := widths.slice(0, first_hit_i + 1) if first_hit_i > 0 else PackedFloat32Array()

	for i in range(first_hit_i, seg_count):
		var A := points[i]
		var B := points[i + 1]
		var wA := widths[i]
		var wB := widths[i + 1]
		var clip_r := radius + (0.0 if is_highlighter else (wA + wB) * 0.25)
		if maxf(A.x, B.x) < cx - clip_r or minf(A.x, B.x) > cx + clip_r or maxf(A.y, B.y) < cy - clip_r or minf(A.y, B.y) > cy + clip_r:
			if cur_pts.is_empty():
				cur_pts.append(A)
				cur_ws.append(wA)
			cur_pts.append(B)
			cur_ws.append(wB)
			continue
		var r_sq := clip_r * clip_r

		var d := B - A
		var f := A - center
		var a_coef := d.dot(d)
		var dA_in := f.length_squared() <= r_sq
		var dB_in := (B - center).length_squared() <= r_sq

		if a_coef < 1e-9:
			if dA_in:
				changed = true
				if cur_pts.size() >= 2:
					piece_list.append(_make_piece(cur_pts, cur_ws, false))
				cur_pts = PackedVector2Array()
				cur_ws = PackedFloat32Array()
			continue

		if dA_in and dB_in:
			changed = true
			if cur_pts.size() >= 2:
				piece_list.append(_make_piece(cur_pts, cur_ws, false))
			cur_pts = PackedVector2Array()
			cur_ws = PackedFloat32Array()
			continue

		var b_coef := 2.0 * f.dot(d)
		var c_coef := f.length_squared() - r_sq
		var disc := b_coef * b_coef - 4.0 * a_coef * c_coef

		if disc <= 0.0:
			# Segment lies completely outside the circle
			if cur_pts.is_empty():
				cur_pts.append(A)
				cur_ws.append(wA)
			cur_pts.append(B)
			cur_ws.append(wB)
			continue

		var sq_disc := sqrt(disc)
		var t1 := (-b_coef - sq_disc) / (2.0 * a_coef)
		var t2 := (-b_coef + sq_disc) / (2.0 * a_coef)

		if t2 <= 0.0 or t1 >= 1.0:
			# Line intersects circle outside segment [0, 1]
			if cur_pts.is_empty():
				cur_pts.append(A)
				cur_ws.append(wA)
			cur_pts.append(B)
			cur_ws.append(wB)
			continue

		changed = true
		if not dA_in and dB_in:
			var t_enter := clampf(t1, 0.0, 1.0)
			if cur_pts.is_empty():
				cur_pts.append(A)
				cur_ws.append(wA)
			cur_pts.append(A.lerp(B, t_enter))
			cur_ws.append(lerpf(wA, wB, t_enter))
			if cur_pts.size() >= 2:
				piece_list.append(_make_piece(cur_pts, cur_ws, false))
			cur_pts = PackedVector2Array()
			cur_ws = PackedFloat32Array()
		elif dA_in and not dB_in:
			if cur_pts.size() >= 2:
				piece_list.append(_make_piece(cur_pts, cur_ws, false))
			cur_pts = PackedVector2Array()
			cur_ws = PackedFloat32Array()
			var t_exit := clampf(t2, 0.0, 1.0)
			if t_exit < 0.999:
				cur_pts.append(A.lerp(B, t_exit))
				cur_ws.append(lerpf(wA, wB, t_exit))
				cur_pts.append(B)
				cur_ws.append(wB)
		else:
			# Outside -> through circle -> outside
			var t_enter := clampf(t1, 0.0, 1.0)
			var t_exit := clampf(t2, 0.0, 1.0)
			if t_enter > 0.001:
				if cur_pts.is_empty():
					cur_pts.append(A)
					cur_ws.append(wA)
				cur_pts.append(A.lerp(B, t_enter))
				cur_ws.append(lerpf(wA, wB, t_enter))
			if cur_pts.size() >= 2:
				piece_list.append(_make_piece(cur_pts, cur_ws, false))
			cur_pts = PackedVector2Array()
			cur_ws = PackedFloat32Array()
			if t_exit < 0.999:
				cur_pts.append(A.lerp(B, t_exit))
				cur_ws.append(lerpf(wA, wB, t_exit))
				cur_pts.append(B)
				cur_ws.append(wB)

	if not changed:
		return {"changed": false, "pieces": [self]}

	if cur_pts.size() >= 2:
		piece_list.append(_make_piece(cur_pts, cur_ws, false))
	return {"changed": true, "pieces": piece_list}


## Splits or clips this stroke against an arbitrary polygon, returning {"changed": bool, "pieces": Array[Stroke]}.
func _without_polygon(poly: PackedVector2Array, poly_bounds: Rect2 = Rect2()) -> Dictionary:
	var pn := poly.size()
	if pn < 3 or points.is_empty():
		return {"changed": false, "pieces": [self]}
	var pb := poly_bounds
	if pb.size == Vector2.ZERO:
		var mn := poly[0]
		var mx := poly[0]
		for p in poly:
			mn = mn.min(p)
			mx = mx.max(p)
		pb = Rect2(mn, mx - mn)
	if not bounds.intersects(pb):
		return {"changed": false, "pieces": [self]}

	if is_hull:
		if points.size() < 3:
			return {"changed": false, "pieces": [self]}
		var overlaps := touches_polygon(poly, pb) or Geometry2D.is_point_in_polygon(poly[0], points)
		if not overlaps:
			return {"changed": false, "pieces": [self]}
		var orig_cw := Geometry2D.is_polygon_clockwise(points)
		var clipped := Geometry2D.clip_polygons(points, poly)
		var out_pieces: Array[Stroke] = []
		for cpoly in clipped:
			if cpoly.size() >= 3 and Geometry2D.is_polygon_clockwise(cpoly) == orig_cw:
				var ws := PackedFloat32Array()
				ws.resize(cpoly.size())
				ws.fill(1.0)
				out_pieces.append(_make_piece(cpoly, ws, true))
		return {"changed": true, "pieces": out_pieces}

	if points.size() == 1:
		if Geometry2D.is_point_in_polygon(points[0], poly):
			return {"changed": true, "pieces": []}
		return {"changed": false, "pieces": [self]}

	var qmin_x := PackedFloat32Array()
	var qmax_x := PackedFloat32Array()
	var qmin_y := PackedFloat32Array()
	var qmax_y := PackedFloat32Array()
	qmin_x.resize(pn)
	qmax_x.resize(pn)
	qmin_y.resize(pn)
	qmax_y.resize(pn)
	for j in range(pn):
		var q1 := poly[j]
		var q2 := poly[(j + 1) % pn]
		qmin_x[j] = minf(q1.x, q2.x)
		qmax_x[j] = maxf(q1.x, q2.x)
		qmin_y[j] = minf(q1.y, q2.y)
		qmax_y[j] = maxf(q1.y, q2.y)

	var pb_min_x := pb.position.x
	var pb_min_y := pb.position.y
	var pb_max_x := pb.end.x
	var pb_max_y := pb.end.y

	var changed := false
	var piece_list: Array[Stroke] = []
	var cur_pts := PackedVector2Array()
	var cur_ws := PackedFloat32Array()
	var seg_count := points.size() - 1

	for i in range(seg_count):
		var A := points[i]
		var B := points[i + 1]
		var wA := widths[i]
		var wB := widths[i + 1]
		var smin_x := minf(A.x, B.x)
		var smax_x := maxf(A.x, B.x)
		var smin_y := minf(A.y, B.y)
		var smax_y := maxf(A.y, B.y)
		if smax_x < pb_min_x or smin_x > pb_max_x or smax_y < pb_min_y or smin_y > pb_max_y:
			if cur_pts.is_empty():
				cur_pts.append(A)
				cur_ws.append(wA)
			cur_pts.append(B)
			cur_ws.append(wB)
			continue

		var ab := B - A
		var ab_len_sq := ab.length_squared()
		var raw_ts: Array[float] = [0.0, 1.0]
		if ab_len_sq > 1e-9:
			for j in range(pn):
				if smax_x < qmin_x[j] or smin_x > qmax_x[j] or smax_y < qmin_y[j] or smin_y > qmax_y[j]:
					continue
				var Q1 := poly[j]
				var Q2 := poly[(j + 1) % pn]
				var hit: Variant = Geometry2D.segment_intersects_segment(A, B, Q1, Q2)
				if hit != null:
					var hp: Vector2 = hit
					var t := clampf((hp - A).dot(ab) / ab_len_sq, 0.0, 1.0)
					if t > 1e-4 and t < 1.0 - 1e-4:
						raw_ts.append(t)
		raw_ts.sort()
		var ts: Array[float] = [raw_ts[0]]
		for k in range(1, raw_ts.size()):
			if raw_ts[k] - ts[ts.size() - 1] > 1e-4:
				ts.append(raw_ts[k])

		for k in range(ts.size() - 1):
			var ta := ts[k]
			var tb := ts[k + 1]
			var mid := A.lerp(B, 0.5 * (ta + tb))
			if Geometry2D.is_point_in_polygon(mid, poly):
				changed = true
				if cur_pts.size() >= 2:
					piece_list.append(_make_piece(cur_pts, cur_ws, false))
				cur_pts = PackedVector2Array()
				cur_ws = PackedFloat32Array()
			else:
				var pa := A.lerp(B, ta)
				var pb_pt := A.lerp(B, tb)
				if cur_pts.is_empty() or cur_pts[cur_pts.size() - 1].distance_squared_to(pa) > 1e-6:
					cur_pts.append(pa)
					cur_ws.append(lerpf(wA, wB, ta))
				cur_pts.append(pb_pt)
				cur_ws.append(lerpf(wA, wB, tb))

	if not changed:
		return {"changed": false, "pieces": [self]}
	if cur_pts.size() >= 2:
		piece_list.append(_make_piece(cur_pts, cur_ws, false))
	return {"changed": true, "pieces": piece_list}


# ---------------------------------------------------------------- Serialization
func to_dict() -> Dictionary:
	if not bounds.is_finite():
		_recalculate_bounds()
	var n := points.size()
	var flat := []
	flat.resize(n * 3)
	for i in range(n):
		var p := points[i]
		var bi := i * 3
		flat[bi] = snappedf(p.x, 0.01)
		flat[bi + 1] = snappedf(p.y, 0.01)
		flat[bi + 2] = snappedf(widths[i], 0.01)
	var d := {"color": color.to_html(false), "pts": flat}
	if is_highlighter:
		d["hl"] = true
		d["op"] = snappedf(opacity, 0.01)
	if hl_layer != 0:
		d["hl_layer"] = hl_layer
	if is_hull:
		d["hull"] = true
	if is_dashed:
		d["dashed"] = true
	if not is_equal_approx(dash_scale, 1.0):
		d["ds"] = snappedf(dash_scale, 0.01)
	if not is_equal_approx(gap_scale, 1.0):
		d["gs"] = snappedf(gap_scale, 0.01)
	if fill_alpha > 0.001:
		d["fa"] = snappedf(fill_alpha, 0.01)
	if shape_type != "":
		d["shape"] = shape_type
		d["sc"] = [snappedf(shape_center.x, 0.01), snappedf(shape_center.y, 0.01)]
		d["sh"] = [snappedf(shape_half_size.x, 0.01), snappedf(shape_half_size.y, 0.01)]
		if not is_zero_approx(shape_rotation):
			d["sr"] = snappedf(shape_rotation, 0.0001)
		if shape_corner_radius > 0.01:
			d["scr"] = snappedf(shape_corner_radius, 0.01)
		if not is_equal_approx(arrow_head_scale, 1.0):
			d["ahs"] = snappedf(arrow_head_scale, 0.01)
		if arrow_head_style != 0:
			d["ahy"] = arrow_head_style
		if not shape_control_points.is_empty():
			var cp_n := shape_control_points.size()
			var scp := []
			scp.resize(cp_n * 2)
			for i in range(cp_n):
				var cp := shape_control_points[i]
				scp[i * 2] = snappedf(cp.x, 0.01)
				scp[i * 2 + 1] = snappedf(cp.y, 0.01)
			d["scp"] = scp
		if shape_type == "curve":
			if curve_closed:
				d["cc"] = true
			if has_any_curve_corner():
				var cfa := []
				for b in curve_corner_flags:
					cfa.append(1 if b != 0 else 0)
				d["ccf"] = cfa
		if shape_type == "coords":
			d["cam"] = coord_axes_mode
			d["car"] = coord_arrows
			d["ctk"] = coord_ticks
			d["cgr"] = coord_grid
			d["cts"] = snappedf(coord_tick_step, 0.1)
			d["cof"] = [snappedf(coord_origin_frac.x, 0.001), snappedf(coord_origin_frac.y, 0.001)]
		elif shape_type == "grid":
			d["gr"] = grid_rows
			d["gc"] = grid_cols
			if not grid_row_fracs.is_empty():
				var rfa := []
				for rf in grid_row_fracs:
					rfa.append(snappedf(rf, 0.0005))
				d["grf"] = rfa
			if not grid_col_fracs.is_empty():
				var cfa := []
				for cf in grid_col_fracs:
					cfa.append(snappedf(cf, 0.0005))
				d["gcf"] = cfa
			if not grid_line_styles.is_empty():
				d["gls"] = duplicate_grid_line_styles()
	if not group_id.is_empty():
		d["gid"] = group_id
	if not layer_id.is_empty():
		d["ly"] = layer_id
	if has_tones():
		d["tk"] = tone_kind
		d["c2"] = color2.to_html(false)
		d["tn"] = Marshalls.raw_to_base64(tones)
	if not look.is_empty():
		d["lk"] = look
		d["lp"] = [look_seed, snappedf(look_from, 0.001), snappedf(look_k, 0.0001)]
		if not sense.is_empty():
			var ls := {}
			for k: String in sense:
				ls[k] = Marshalls.raw_to_base64(sense[k])
			d["ls"] = ls
		if look_m != Transform2D.IDENTITY:
			d["lx"] = _look_m_list()
		d["c2"] = color2.to_html(false)
	return d


func _look_m_list() -> Array:
	return [snappedf(look_m.x.x, 0.000001), snappedf(look_m.x.y, 0.000001), snappedf(look_m.y.x, 0.000001), snappedf(look_m.y.y, 0.000001), snappedf(look_m.origin.x, 0.001), snappedf(look_m.origin.y, 0.001)]


func to_fast_dict() -> Dictionary:
	if not bounds.is_finite():
		_recalculate_bounds()
	# duplicate() is copy-on-write and cheap. Without it the snapshot would alias the live
	# arrays, and edits made while a background save runs would end up half in the file.
	var fd := {
		"c": color,
		"p": points.duplicate(),
		"w": widths.duplicate(),
		"b": bounds
	}
	if is_highlighter:
		fd["hl"] = true
		fd["op"] = opacity
	if hl_layer != 0:
		fd["hll"] = hl_layer
	if is_hull:
		fd["hu"] = true
	if is_dashed:
		fd["da"] = true
	if not is_equal_approx(dash_scale, 1.0):
		fd["ds"] = dash_scale
	if not is_equal_approx(gap_scale, 1.0):
		fd["gs"] = gap_scale
	if fill_alpha > 0.001:
		fd["fa"] = fill_alpha
	if shape_type != "":
		fd["st"] = shape_type
		fd["sc"] = shape_center
		fd["sh"] = shape_half_size
		if not is_zero_approx(shape_rotation):
			fd["sr"] = shape_rotation
		if shape_corner_radius > 0.01:
			fd["scr"] = shape_corner_radius
		if not is_equal_approx(arrow_head_scale, 1.0):
			fd["ahs"] = arrow_head_scale
		if arrow_head_style != 0:
			fd["ahy"] = arrow_head_style
		if not shape_control_points.is_empty():
			fd["scp"] = shape_control_points.duplicate()
		if shape_type == "curve":
			if curve_closed:
				fd["cc"] = true
			if has_any_curve_corner():
				fd["ccf"] = curve_corner_flags.duplicate()
		if shape_type == "coords":
			fd["cam"] = coord_axes_mode
			fd["car"] = coord_arrows
			fd["ctk"] = coord_ticks
			fd["cgr"] = coord_grid
			fd["cts"] = coord_tick_step
			fd["cof"] = coord_origin_frac
		elif shape_type == "grid":
			fd["gr"] = grid_rows
			fd["gc"] = grid_cols
			if not grid_row_fracs.is_empty():
				fd["grf"] = grid_row_fracs.duplicate()
			if not grid_col_fracs.is_empty():
				fd["gcf"] = grid_col_fracs.duplicate()
			if not grid_line_styles.is_empty():
				fd["gls"] = duplicate_grid_line_styles()
	if not group_id.is_empty():
		fd["gid"] = group_id
	if not layer_id.is_empty():
		fd["ly"] = layer_id
	if has_tones():
		fd["tk"] = tone_kind
		fd["c2"] = color2
		fd["tn"] = tones.duplicate()
	if not look.is_empty():
		fd["lk"] = look
		fd["lp"] = [look_seed, snappedf(look_from, 0.001), snappedf(look_k, 0.0001)]
		if not sense.is_empty():
			fd["ls"] = sense.duplicate(true)
		if look_m != Transform2D.IDENTITY:
			fd["lx"] = _look_m_list()
		fd["c2"] = color2
	return fd


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if (v is float or v is int) else fallback


static func _flag(v: Variant, fallback: bool = false) -> bool:
	return bool(v) if (v is bool or v is int or v is float) else fallback


func read_look(d: Dictionary) -> void:
	if not d.get("lk") is Dictionary:
		return
	look = Brush.tidy(d["lk"])
	var lp: Variant = d.get("lp")
	if lp is Array and lp.size() >= 3:
		look_seed = int(_num(lp[0], 0.0))
		look_from = _num(lp[1], 0.0)
		look_k = clampf(_num(lp[2], 1.0), 0.05, 50.0)
	sense = {}
	var lx: Variant = d.get("lx")
	if lx is Array and lx.size() == 6 and not (lx as Array).any(func(v: Variant) -> bool: return not (v is float or v is int)):
		look_m = Transform2D(Vector2(float(lx[0]), float(lx[1])), Vector2(float(lx[2]), float(lx[3])), Vector2(float(lx[4]), float(lx[5])))
	var ls: Variant = d.get("ls")
	if ls is Dictionary:
		for k: String in ls:
			if Brush.INPUTS.has(k) or k in ["gap", "aim", "barrel"] or (k.begins_with("mix") and k.length() < 7):
				sense[k] = (ls[k] as PackedByteArray).duplicate() if ls[k] is PackedByteArray else Marshalls.base64_to_raw(str(ls[k]))
	var c2: Variant = d.get("c2", color)
	if c2 is Color:
		color2 = c2
	else:
		var c2s := str(c2)
		color2 = Color.html(c2s) if Color.html_is_valid(c2s) else color


func read_tones(d: Dictionary) -> void:
	read_look(d)
	if not d.has("tn"):
		return
	var tn: Variant = d["tn"]
	tones = (tn as PackedByteArray).duplicate() if tn is PackedByteArray else Marshalls.base64_to_raw(str(tn))
	tone_kind = clampi(int(d.get("tk", TONE_BLEND)), TONE_BLEND, TONE_HUE)
	var c2: Variant = d.get("c2", color)
	color2 = c2 if c2 is Color else Color.html(str(c2))
	if tones.is_empty():
		tone_kind = 0


static func from_fast_dict(fd: Dictionary) -> Stroke:
	var s := Stroke.new()
	s.color = fd.get("c", Color.BLACK)
	s.points = fd.get("p", PackedVector2Array())
	s.widths = fd.get("w", PackedFloat32Array())
	if s.points.is_empty():
		return null
	if s.widths.size() != s.points.size():
		s.widths.resize(s.points.size())
	s.is_highlighter = bool(fd.get("hl", false))
	s.opacity = float(fd.get("op", 0.48))
	s.hl_layer = int(fd.get("hll", 0))
	s.is_hull = bool(fd.get("hu", false))
	s.is_dashed = bool(fd.get("da", false))
	s.dash_scale = float(fd.get("ds", 1.0))
	s.gap_scale = float(fd.get("gs", 1.0))
	s.fill_alpha = clampf(float(fd.get("fa", 0.0)), 0.0, 1.0)
	s.shape_type = str(fd.get("st", ""))
	if s.shape_type != "":
		s.shape_center = fd.get("sc", Vector2.ZERO)
		s.shape_half_size = fd.get("sh", Vector2.ZERO)
		s.shape_rotation = float(fd.get("sr", 0.0))
		s.shape_corner_radius = float(fd.get("scr", 0.0))
		s.arrow_head_scale = clampf(float(fd.get("ahs", 1.0)), 0.35, 3.5)
		s.arrow_head_style = clampi(int(fd.get("ahy", 0)), 0, 7)
		s.shape_control_points = fd.get("scp", PackedVector2Array())
		if s.shape_type == "curve":
			s.curve_closed = bool(fd.get("cc", false))
			var ccf_v: Variant = fd.get("ccf", null)
			if ccf_v is PackedByteArray:
				s.curve_corner_flags = (ccf_v as PackedByteArray).duplicate()
		if s.shape_type == "coords":
			s.coord_axes_mode = clampi(int(fd.get("cam", 0)), 0, 3)
			s.coord_arrows = clampi(int(fd.get("car", 1)), 0, 2)
			s.coord_ticks = bool(fd.get("ctk", true))
			s.coord_grid = bool(fd.get("cgr", false))
			s.coord_tick_step = clampf(float(fd.get("cts", 32.0)), 8.0, 200.0)
			var cof_v: Variant = fd.get("cof", Vector2.ZERO)
			if cof_v is Vector2:
				s.coord_origin_frac = cof_v
		elif s.shape_type == "grid":
			s.grid_rows = clampi(int(fd.get("gr", 4)), 1, 24)
			s.grid_cols = clampi(int(fd.get("gc", 4)), 1, 24)
			var grf_v: Variant = fd.get("grf", null)
			if grf_v is PackedFloat32Array:
				s.grid_row_fracs = (grf_v as PackedFloat32Array).duplicate()
			var gcf_v: Variant = fd.get("gcf", null)
			if gcf_v is PackedFloat32Array:
				s.grid_col_fracs = (gcf_v as PackedFloat32Array).duplicate()
			var gls_v: Variant = fd.get("gls", null)
			if gls_v is Dictionary:
				for k_var in (gls_v as Dictionary).keys():
					var sv: Variant = (gls_v as Dictionary)[k_var]
					s.grid_line_styles[str(k_var)] = (sv as Dictionary).duplicate() if sv is Dictionary else sv
	s.group_id = str(fd.get("gid", ""))
	s.layer_id = str(fd.get("ly", ""))
	s.read_tones(fd)
	if fd.has("b") and fd["b"] is Rect2 and (fd["b"] as Rect2).size != Vector2.ZERO and (fd["b"] as Rect2).is_finite():
		s.bounds = fd["b"]
	else:
		s._recalculate_bounds()
	s._stale = true
	return s


static func fast_dict_to_json_dict(fd: Dictionary) -> Dictionary:
	var pts: PackedVector2Array = fd.get("p", PackedVector2Array())
	var ws: PackedFloat32Array = fd.get("w", PackedFloat32Array())
	var n := pts.size()
	var flat := []
	flat.resize(n * 3)
	for i in range(n):
		var p := pts[i]
		var bi := i * 3
		flat[bi] = snappedf(p.x, 0.01)
		flat[bi + 1] = snappedf(p.y, 0.01)
		flat[bi + 2] = snappedf(ws[i], 0.01)
	var col: Color = fd.get("c", Color.BLACK)
	var d := {"color": col.to_html(false), "pts": flat}
	if bool(fd.get("hl", false)):
		d["hl"] = true
		d["op"] = snappedf(float(fd.get("op", 0.48)), 0.01)
	var hll := int(fd.get("hll", 0))
	if hll != 0:
		d["hl_layer"] = hll
	if bool(fd.get("hu", false)):
		d["hull"] = true
	if bool(fd.get("da", false)):
		d["dashed"] = true
	var ds := float(fd.get("ds", 1.0))
	if not is_equal_approx(ds, 1.0):
		d["ds"] = snappedf(ds, 0.01)
	var gs := float(fd.get("gs", 1.0))
	if not is_equal_approx(gs, 1.0):
		d["gs"] = snappedf(gs, 0.01)
	var fa := float(fd.get("fa", 0.0))
	if fa > 0.001:
		d["fa"] = snappedf(fa, 0.01)
	var st := str(fd.get("st", ""))
	if st != "":
		d["shape"] = st
		var sc: Vector2 = fd.get("sc", Vector2.ZERO)
		var sh: Vector2 = fd.get("sh", Vector2.ZERO)
		d["sc"] = [snappedf(sc.x, 0.01), snappedf(sc.y, 0.01)]
		d["sh"] = [snappedf(sh.x, 0.01), snappedf(sh.y, 0.01)]
		var sr := float(fd.get("sr", 0.0))
		if not is_zero_approx(sr):
			d["sr"] = snappedf(sr, 0.0001)
		var scr := float(fd.get("scr", 0.0))
		if scr > 0.01:
			d["scr"] = snappedf(scr, 0.01)
		var ahs := float(fd.get("ahs", 1.0))
		if not is_equal_approx(ahs, 1.0):
			d["ahs"] = snappedf(ahs, 0.01)
		var ahy := int(fd.get("ahy", 0))
		if ahy != 0:
			d["ahy"] = ahy
		var scps: PackedVector2Array = fd.get("scp", PackedVector2Array())
		if not scps.is_empty():
			var cp_n := scps.size()
			var scp := []
			scp.resize(cp_n * 2)
			for i in range(cp_n):
				var cp := scps[i]
				scp[i * 2] = snappedf(cp.x, 0.01)
				scp[i * 2 + 1] = snappedf(cp.y, 0.01)
			d["scp"] = scp
		if st == "curve":
			if bool(fd.get("cc", false)):
				d["cc"] = true
			var ccf_fd: Variant = fd.get("ccf", null)
			if ccf_fd is PackedByteArray and _has_any_cf_corner(ccf_fd as PackedByteArray):
				var cfa := []
				for b in (ccf_fd as PackedByteArray):
					cfa.append(1 if b != 0 else 0)
				d["ccf"] = cfa
		if st == "coords":
			d["cam"] = clampi(int(fd.get("cam", 0)), 0, 3)
			d["car"] = clampi(int(fd.get("car", 1)), 0, 2)
			d["ctk"] = bool(fd.get("ctk", true))
			d["cgr"] = bool(fd.get("cgr", false))
			d["cts"] = snappedf(float(fd.get("cts", 32.0)), 0.1)
			var cof_fd: Vector2 = fd.get("cof", Vector2.ZERO)
			d["cof"] = [snappedf(cof_fd.x, 0.001), snappedf(cof_fd.y, 0.001)]
		elif st == "grid":
			d["gr"] = clampi(int(fd.get("gr", 4)), 1, 24)
			d["gc"] = clampi(int(fd.get("gc", 4)), 1, 24)
			var grf_fd: Variant = fd.get("grf", null)
			if grf_fd is PackedFloat32Array and not (grf_fd as PackedFloat32Array).is_empty():
				var rfa := []
				for rf in (grf_fd as PackedFloat32Array):
					rfa.append(snappedf(rf, 0.0005))
				d["grf"] = rfa
			var gcf_fd: Variant = fd.get("gcf", null)
			if gcf_fd is PackedFloat32Array and not (gcf_fd as PackedFloat32Array).is_empty():
				var cfa := []
				for cf in (gcf_fd as PackedFloat32Array):
					cfa.append(snappedf(cf, 0.0005))
				d["gcf"] = cfa
			var gls_fd: Variant = fd.get("gls", null)
			if gls_fd is Dictionary and not (gls_fd as Dictionary).is_empty():
				d["gls"] = (gls_fd as Dictionary).duplicate(true)
	var gid_fd := str(fd.get("gid", ""))
	if not gid_fd.is_empty():
		d["gid"] = gid_fd
	var ly_fd := str(fd.get("ly", ""))
	if not ly_fd.is_empty():
		d["ly"] = ly_fd
	if fd.has("lk"):
		d["lk"] = fd["lk"]
		d["lp"] = fd["lp"]
		if fd.has("ls"):
			var ls := {}
			for k: String in fd["ls"]:
				var row: Variant = fd["ls"][k]
				ls[k] = Marshalls.raw_to_base64(row) if row is PackedByteArray else row
			d["ls"] = ls
		if fd.has("lx"):
			d["lx"] = fd["lx"]
		d["c2"] = (fd["c2"] as Color).to_html(false)
	if fd.has("tn"):
		d["tk"] = fd["tk"]
		d["c2"] = (fd["c2"] as Color).to_html(false)
		d["tn"] = Marshalls.raw_to_base64(fd["tn"])
	return d


static func from_dict(d: Dictionary) -> Stroke:
	var s := Stroke.new()
	var col_s := str(d.get("color", "000000"))
	s.color = Color.html(col_s) if Color.html_is_valid(col_s) else Color.BLACK
	s.is_highlighter = _flag(d.get("hl", false))
	s.is_hull = _flag(d.get("hull", false))
	s.is_dashed = _flag(d.get("dashed", false))
	s.dash_scale = _num(d.get("ds"), 1.0)
	s.gap_scale = _num(d.get("gs"), 1.0)
	s.fill_alpha = clampf(_num(d.get("fa"), 0.0), 0.0, 1.0)
	s.hl_layer = int(_num(d.get("hl_layer"), 0.0))
	s.opacity = _num(d.get("op"), 0.48)
	s.shape_type = str(d.get("shape", ""))
	if s.shape_type != "":
		var sc = d.get("sc", [0.0, 0.0])
		if typeof(sc) == TYPE_ARRAY and sc.size() >= 2:
			s.shape_center = Vector2(_num(sc[0], 0.0), _num(sc[1], 0.0))
		var sh = d.get("sh", [0.0, 0.0])
		if typeof(sh) == TYPE_ARRAY and sh.size() >= 2:
			s.shape_half_size = Vector2(_num(sh[0], 0.0), _num(sh[1], 0.0))
		s.shape_rotation = _num(d.get("sr"), 0.0)
		s.shape_corner_radius = _num(d.get("scr"), 0.0)
		s.arrow_head_scale = clampf(_num(d.get("ahs"), 1.0), 0.35, 3.5)
		s.arrow_head_style = clampi(int(_num(d.get("ahy"), 0.0)), 0, 7)
		var scp = d.get("scp", [])
		if typeof(scp) == TYPE_ARRAY and scp.size() >= 2:
			var cp_cnt := int(scp.size() / 2.0)
			s.shape_control_points.resize(cp_cnt)
			for i in cp_cnt:
				s.shape_control_points[i] = Vector2(_num(scp[i * 2], 0.0), _num(scp[i * 2 + 1], 0.0))
		if s.shape_type == "curve":
			s.curve_closed = _flag(d.get("cc", false))
			var ccf = d.get("ccf", null)
			if typeof(ccf) == TYPE_ARRAY:
				for b in ccf:
					s.curve_corner_flags.append(1 if int(_num(b, 0.0)) != 0 else 0)
		if s.shape_type == "coords":
			s.coord_axes_mode = clampi(int(_num(d.get("cam"), 0.0)), 0, 3)
			s.coord_arrows = clampi(int(_num(d.get("car"), 1.0)), 0, 2)
			s.coord_ticks = _flag(d.get("ctk", true), true)
			s.coord_grid = _flag(d.get("cgr", false))
			s.coord_tick_step = clampf(_num(d.get("cts"), 32.0), 8.0, 200.0)
			var cof = d.get("cof", [0.0, 0.0])
			if typeof(cof) == TYPE_ARRAY and cof.size() >= 2:
				s.coord_origin_frac = Vector2(_num(cof[0], 0.0), _num(cof[1], 0.0))
		elif s.shape_type == "grid":
			s.grid_rows = clampi(int(_num(d.get("gr"), 4.0)), 1, 24)
			s.grid_cols = clampi(int(_num(d.get("gc"), 4.0)), 1, 24)
			var grf = d.get("grf", null)
			if typeof(grf) == TYPE_ARRAY:
				for v in grf:
					s.grid_row_fracs.append(clampf(_num(v, 0.5), 0.01, 0.99))
			var gcf = d.get("gcf", null)
			if typeof(gcf) == TYPE_ARRAY:
				for v in gcf:
					s.grid_col_fracs.append(clampf(_num(v, 0.5), 0.01, 0.99))
			var gls = d.get("gls", null)
			if typeof(gls) == TYPE_DICTIONARY:
				for k_var in (gls as Dictionary).keys():
					var sv: Variant = (gls as Dictionary)[k_var]
					if sv is Dictionary:
						s.grid_line_styles[str(k_var)] = (sv as Dictionary).duplicate()
	s.group_id = str(d.get("gid", ""))
	s.layer_id = str(d.get("ly", ""))
	s.read_tones(d)
	var flat_v: Variant = d.get("pts")
	if not (flat_v is Array):
		return null
	if (flat_v as Array).has(null):
		# An invalid number, written by an older version. Read as one, it is repaired below.
		flat_v = (flat_v as Array).map(func(v: Variant) -> float: return _num(v, NAN))
	var flat := PackedFloat64Array(flat_v as Array)     # anything that is no number becomes 0
	var n := int(flat.size() / 3.0)
	if n == 0:
		return null
	s.points.resize(n)
	s.widths.resize(n)
	for i in n:
		s.points[i] = Vector2(flat[i * 3], flat[i * 3 + 1])
		s.widths[i] = flat[i * 3 + 2]
	s._recalculate_bounds()
	s._stale = true
	return s
