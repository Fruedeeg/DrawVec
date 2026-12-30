extends Control
## Puts the layers of a page together.
##
## Layers that are simply on top of each other need no picture of their own: from the bottom up to
## the one being drawn on, they all go through the usual ink picture, in order. That is just as fast
## as a note without layers. What lies above, or has an opacity, blending or clipping, gets a
## picture of its own (a "slot"), which is only drawn anew when something in it changed.
##
## Every layer that is not in the usual picture belongs to a group: {lids, entries (like the
## canvas's _ink_batches), mid (highlighters), shown, blend, opacity, base, rev}

const BG := 1                      # which passes a layer has something in, from the bottom up
const PICS := 2
const MID := 4
const INK := 8
const TOP := 16

var c: Control
var groups: Array = []
var of := {}                       # layer -> its group, nothing for those in the usual picture
var main: Array = []               # the layers in the usual picture, from the bottom up
var has := {}                      # layer -> passes
var live_slot := -1                # which slot shows the stroke being drawn
var _slots: Array[Dictionary] = []
var _rev := 0
var _asked := false
var _drawn_at := [Vector2.ZERO, 1.0]
var _drawn_msec := 0
var _draw_usec := 0.0
var _stale := false                # the picture was only moved along
var _rest: Timer
static var _normal: Shader = null
static var _blend: Shader = null


func _init(canvas: Control) -> void:
	c = canvas
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_rest = Timer.new()
	_rest.one_shot = true
	_rest.timeout.connect(settle)
	add_child(_rest)


## Whether there is anything besides the usual picture.
func on() -> bool:
	return not groups.is_empty()


func is_main(item: Object) -> bool:
	return of.is_empty() or not of.has(c.item_layer_id(item))


func group_of(item: Object) -> Variant:
	return null if of.is_empty() else of.get(c.item_layer_id(item))


## The list of ink that an item is in.
func list_of(item: Object) -> Array:
	var g: Variant = group_of(item)
	return c._ink_batches if g == null else g["entries"]


func lists() -> Array:
	var out: Array = [c._ink_batches]
	for g: Dictionary in groups:
		out.append(g["entries"])
	return out


## Those that can be seen, for whoever looks for ink on the page. The topmost comes last.
func seen_lists() -> Array:
	var out: Array = [c._ink_batches]
	for g: Dictionary in groups:
		if g["shown"]:
			out.append(g["entries"])
	return out


func touch(lid: String) -> void:
	if of.has(lid):
		of[lid]["rev"] = _next()


func touch_all() -> void:
	for g: Dictionary in groups:
		g["rev"] = _next()


func _next() -> int:
	_rev += 1
	return _rev


static func pass_of(item: Object) -> int:
	if item is Stroke:
		return INK if not item.is_highlighter else (BG if item.hl_layer < 0 else (TOP if item.hl_layer > 0 else MID))
	return PICS if item is NoteImage else INK


# ---------------------------------------------------------------- Who goes where

# Whether what is in one layer can go on top of what is there and still be drawn in one go: paper
# highlights, pictures, highlighters and ink are always drawn in that order.
static func _fits(below: int, above: int) -> bool:
	if below == 0 or above == 0:
		return true
	var least := above & -above
	return least * 2 > below if least < INK else (below < TOP)


## Sorts the layers into groups. Returns them as [[layers], [[layers, shown], ...]].
func plan() -> Array:
	var layers: Array = c.layers
	var in_main: Array = []
	var rest: Array = []
	var open := true
	var sum := 0
	var cut := false                # nothing may join the group that is drawn on
	var last_i := -2
	for i in layers.size():
		var ly: Dictionary = layers[i]
		var lid: String = ly["id"]
		var flags: int = has.get(lid, 0)
		if not c.is_layer_visible(lid) or float(ly["opacity"]) <= 0.002:
			rest.append([[lid], false])
			continue
		var clips := bool(ly["clip_below"]) and i > 0
		var is_base := i + 1 < layers.size() and bool(layers[i + 1]["clip_below"])
		var fades: bool = c.fade_layers < 0.99 and lid != c.active_layer_id
		if open and fades:
			open = false
		var plain: bool = float(ly["opacity"]) >= 0.999 and int(ly["blend_mode"]) == 0 and not clips and not is_base
		var mine: bool = lid == c.active_layer_id
		if open and plain and not cut and _fits(sum, flags):
			in_main.append(lid)
			sum |= flags
			cut = mine
			continue
		if open and flags == 0 and not mine:
			# Nothing in it yet: it must not cost the others their place.
			rest.append([[lid], true])
			continue
		if open:
			open = false
			cut = false
			sum = 0
			last_i = -2
		var before: Array = rest[last_i] if last_i >= 0 and not (mine and c.fade_layers < 0.99) else []
		if plain and not cut and not before.is_empty() and before.size() > 2 and _fits(sum, flags):
			before[0].append(lid)
			sum |= flags
		else:
			rest.append([[lid], true, true] if plain else [[lid], true])
			last_i = rest.size() - 1 if plain else -2
			sum = flags
		cut = mine
	return [in_main, rest]


# Which passes each layer has something in, from what is there already.
func _count() -> void:
	has.clear()
	for list: Array in lists():
		for e: Dictionary in list:
			_has(_layer_of(e), INK)
	for s: Stroke in c._dynamic_ink_strokes:
		_has(c.item_layer_id(s), INK)
	for g: Dictionary in groups:
		for s: Stroke in g["mid"]:
			_has(c.item_layer_id(s), MID)
	for s: Stroke in c._mid_hl_strokes:
		_has(c.item_layer_id(s), MID)
	for s: Stroke in c._bg_hl_strokes:
		_has(c.item_layer_id(s), BG)
	for s: Stroke in c._top_hl_strokes:
		_has(c.item_layer_id(s), TOP)
	for img: NoteImage in c._ordered_images:
		if not img.is_pdf_document_page():
			_has(c.item_layer_id(img), PICS)


func _has(lid: String, k: int) -> void:
	has[lid] = int(has.get(lid, 0)) | k


## Sorts everything anew without building any ink again. Returns whether anything moved.
func regroup(count := true) -> bool:
	if count:
		_count()
	var p := plan()
	var now: Array = [main] + groups.map(func(g: Dictionary) -> Array: return [g["lids"], g["shown"]])
	if now == [p[0]] + p[1].map(func(e: Array) -> Array: return [e[0], e[1]]):
		_dress()
		return false
	var ink := {}
	var mid := {}
	for list: Array in lists():
		for e: Dictionary in list:
			var lid := _layer_of(e)
			if not ink.has(lid):
				ink[lid] = []
			ink[lid].append(e)
	for g: Dictionary in groups:
		for s: Stroke in g["mid"]:
			var lid: String = c.item_layer_id(s)
			if not mid.has(lid):
				mid[lid] = []
			mid[lid].append(s)
	for s: Stroke in c._mid_hl_strokes:
		var lid: String = c.item_layer_id(s)
		if not mid.has(lid):
			mid[lid] = []
		mid[lid].append(s)
	_spread_out(p, ink, mid)
	return true


func _spread_out(p: Array, ink: Dictionary, mid: Dictionary) -> void:
	var mid_was: Array = main.filter(func(l: String) -> bool: return int(has.get(l, 0)) & MID)
	main = p[0]
	groups.clear()
	of.clear()
	var list: Array = []
	var mids: Array[Stroke] = []
	for lid: String in main:
		list.append_array(ink.get(lid, []))
		mids.append_array(mid.get(lid, []))
	c._ink_batches = list
	c._ink_blocks_gen = -1
	for e: Array in p[1]:
		var g := {"lids": e[0], "shown": e[1], "entries": [], "mid": [], "blend": 0, "opacity": 1.0, "clips": false, "rev": _next(), "sig": []}
		for lid: String in e[0]:
			g["entries"].append_array(ink.get(lid, []))
			g["mid"].append_array(mid.get(lid, []))
			of[lid] = g
		groups.append(g)
	_dress()
	if not mids.is_empty() or not mid_was.is_empty() or not c._mid_hl_strokes.is_empty():
		c._rebuild_mid_highlights(mids)
	c._split_ordered_images()


# What can change without moving anything.
func _dress() -> void:
	for g: Dictionary in groups:
		var ly: Dictionary = c.get_layer(g["lids"][0])
		g["blend"] = int(ly.get("blend_mode", 0))
		g["opacity"] = float(ly.get("opacity", 1.0)) * (c.fade_layers if not g["lids"].has(c.active_layer_id) else 1.0)
		g["clips"] = bool(ly.get("clip_below", false)) and c.get_layer_index(g["lids"][0]) > 0


func _layer_of(e: Dictionary) -> String:
	if not e.has("ly"):
		var one: Object = e.get("stroke", e.get("text"))
		if one == null and not (e["strokes"] as Array).is_empty():
			one = e["strokes"][0]
		e["ly"] = c.item_layer_id(one)
	return e["ly"]


## Everything from the beginning: sorted holds for each layer what lies in it.
func build(sorted: Dictionary) -> void:
	has.clear()
	var ink := {}
	var mid := {}
	for ly: Dictionary in c.layers:
		var lid: String = ly["id"]
		var flags := 0
		var list: Array = []
		var run: Array = []
		var mids: Array = []
		for item: Object in sorted.get(lid, []):
			var k := pass_of(item)
			flags |= k
			if k == MID:
				mids.append(item)
			elif item is NoteText:
				_close_run(run, list)
				list.append({"kind": "text", "text": item})
			elif k == INK:
				run.append(item)
		_close_run(run, list)
		for e: Dictionary in list:
			e["ly"] = lid
		has[lid] = flags
		ink[lid] = list
		mid[lid] = mids
	groups.clear()
	of.clear()
	_spread_out(plan(), ink, mid)


func _close_run(run: Array, list: Array) -> void:
	if not run.is_empty():
		c._append_merged_stroke_chunks(run, list, false)
		run.clear()


func reset() -> void:
	groups.clear()
	of.clear()
	has.clear()
	main.clear()
	hide_all()


## A new item. Returns false where everything has to be sorted anew first.
func welcome(item: Object) -> bool:
	if c.layers.size() == 1 and groups.is_empty():
		return true
	var lid: String = c.item_layer_id(item)
	var k := pass_of(item)
	if not (int(has.get(lid, 0)) & k):
		_has(lid, k)
		# Another kind of thing in this layer can mean that it no longer fits in with the others.
		regroup(false)
	return true


# ---------------------------------------------------------------- Showing them

func _shaders() -> void:
	if _normal != null:
		return
	var parts: Array = c.layer_shader_parts()
	_normal = Shader.new()
	_normal.code = "shader_type canvas_item;\nrender_mode blend_premul_alpha;\n" + parts[0] + "void fragment() {\n" + parts[1] + "\n	COLOR = _ls * _k;\n}\n"
	_blend = Shader.new()
	_blend.code = "shader_type canvas_item;\nrender_mode blend_mix;\nuniform sampler2D screen_tex : hint_screen_texture, filter_linear;\nuniform int blend_mode = 0;\nuniform float tints = 0.0;\n" + parts[0] + """
vec3 _soft(vec3 a, vec3 b) {
	vec3 d = mix(((16.0 * a - 12.0) * a + 4.0) * a, sqrt(a), step(0.25, a));
	return mix(a - (1.0 - 2.0 * b) * a * (1.0 - a), a + (2.0 * b - 1.0) * (d - a), step(0.5, b));
}
float _lum(vec3 v) { return dot(v, vec3(0.3, 0.59, 0.11)); }
vec3 _with_lum(vec3 v, float l) {
	v += l - _lum(v);
	float lo = min(v.r, min(v.g, v.b));
	float hi = max(v.r, max(v.g, v.b));
	if (lo < 0.0) v = l + (v - l) * l / max(l - lo, 1e-4);
	if (hi > 1.0) v = l + (v - l) * (1.0 - l) / max(hi - l, 1e-4);
	return v;
}
float _sat(vec3 v) { return max(v.r, max(v.g, v.b)) - min(v.r, min(v.g, v.b)); }
vec3 _with_sat(vec3 v, float s) {
	float lo = min(v.r, min(v.g, v.b));
	float hi = max(v.r, max(v.g, v.b));
	return hi > lo ? (v - lo) * s / (hi - lo) : vec3(0.0);
}
void fragment() {
""" + parts[1] + """
	float _out_a = clamp(_ls.a * _k, 0.0, 1.0);
	if (tints > 0.5) {
		// Highlighters on their own layer let the ink below through, just like in one layer.
		vec4 _u = texture(under_tex, UV);
		vec3 _on = texture(screen_tex, SCREEN_UV).rgb * (1.0 - _u.a + _u.rgb);
		COLOR = vec4(_on * (1.0 - _ls.a) + _ls.rgb, max(_u.a, _ls.a) > 0.0005 ? 1.0 : 0.0);
	} else if (_out_a <= 0.0005) {
		COLOR = vec4(0.0);
	} else {
		vec3 _s = clamp(_ls.rgb / max(0.0005, _ls.a), 0.0, 1.0);
		vec3 _d = texture(screen_tex, SCREEN_UV).rgb;
		vec3 _r = _s;
		if (blend_mode == 1) _r = _d * _s;
		else if (blend_mode == 2) _r = 1.0 - (1.0 - _d) * (1.0 - _s);
		else if (blend_mode == 3) _r = min(_d + _s, 1.0);
		else if (blend_mode == 4) _r = mix(2.0 * _d * _s, 1.0 - 2.0 * (1.0 - _d) * (1.0 - _s), step(0.5, _d));
		else if (blend_mode == 5) _r = min(_d, _s);
		else if (blend_mode == 6) _r = max(_d, _s);
		else if (blend_mode == 7) _r = _soft(_d, _s);
		else if (blend_mode == 8) _r = mix(2.0 * _d * _s, 1.0 - 2.0 * (1.0 - _d) * (1.0 - _s), step(0.5, _s));
		else if (blend_mode == 9) _r = min(_d / max(1.0 - _s, 0.001), 1.0);
		else if (blend_mode == 10) _r = 1.0 - min((1.0 - _d) / max(_s, 0.001), 1.0);
		else if (blend_mode == 11) _r = abs(_d - _s);
		else if (blend_mode == 12) _r = _with_lum(_with_sat(_s, _sat(_d)), _lum(_d));
		else if (blend_mode == 13) _r = _with_lum(_with_sat(_d, _sat(_s)), _lum(_d));
		else if (blend_mode == 14) _r = _with_lum(_s, _lum(_d));
		else if (blend_mode == 15) _r = _with_lum(_d, _lum(_s));
		COLOR = vec4(_r, _out_a);
	}
}
"""


func _slot(i: int) -> Dictionary:
	_shaders()
	while _slots.size() <= i:
		var no := _slots.size()
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.transparent_bg = true
		vp.size_2d_override_stretch = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.size = Vector2i(2, 2)
		add_child(vp)
		var back := BackBufferCopy.new()
		back.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
		back.visible = false
		add_child(back)
		var rect := TextureRect.new()
		rect.texture = vp.get_texture()
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_SCALE
		rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rect.visible = false
		add_child(rect)
		var mats: Array[ShaderMaterial] = []
		for sh: Shader in [_normal, _blend]:
			var m := ShaderMaterial.new()
			m.shader = sh
			m.set_shader_parameter("live_ink", c.live_ink_viewport.get_texture())
			mats.append(m)
		_slots.append({"vp": vp, "gvp": null, "uvp": null, "tints": [[], []], "pics": null, "under": false, "back": back, "rect": rect, "mats": mats, "inks": [] as Array, "clears": [] as Array, "g": {}, "plan": {}, "glazed": false, "rough": false})
	return _slots[i]


func hide_all() -> void:
	visible = false
	live_slot = -1
	for i in _slots.size():
		_rest_slot(_slots[i])


func _rest_slot(sl: Dictionary) -> void:
	sl["g"] = {}
	sl["back"].visible = false
	sl["rect"].visible = false
	for vp: SubViewport in [sl["vp"], sl["gvp"], sl["uvp"]]:
		if vp != null and vp.size != Vector2i(2, 2):
			vp.size = Vector2i(2, 2)
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


## Something may have changed. Looks at it at the end of the frame, once.
func soon() -> void:
	if on() and not _asked:
		_asked = true
		_later.call_deferred()


func _later() -> void:
	_asked = false
	if c.is_inside_tree():
		refresh()


## Draws what changed. moving: the page is on its way.
func refresh(moving := false) -> void:
	if not on() or c.viewport == null:
		if visible:
			hide_all()
		return
	c._ensure_render_batches()
	if not on():
		return
	visible = true
	if moving and _carry():
		return
	var t0 := Time.get_ticks_usec()
	scale = Vector2.ONE
	position = Vector2(c.ink_shown.position.x, 0.0)
	_stale = false
	var logical := Vector2i(c.view_px.max(Vector2.ONE).round())
	var phys: Vector2i = c._get_physical_canvas_size(c.view_px.max(Vector2.ONE))
	var shown_n := 0
	for g: Dictionary in groups:
		shown_n += int(g["shown"])
	# Extra pixels for smooth edges, as long as there are only a few of them.
	var px: Vector2i = c._ink_size() if shown_n <= 2 and not c.low_ram_mode else phys
	px = px.clamp(Vector2i(2, 2), Vector2i(4096, 4096))
	var no := 0
	var base := -1
	live_slot = -1
	var drew := false
	for g: Dictionary in groups:
		if not g["clips"]:
			base = -1
		var mine: bool = g["lids"].has(c.active_layer_id)
		var busy: bool = mine and c.live != null
		if not g["shown"] or (g["clips"] and base < 0) or (g["entries"].is_empty() and _flags(g) == 0 and not busy):
			continue
		var sl := _slot(no)
		if mine:
			live_slot = no
		var blend: int = g["blend"]
		var flags := _flags(g)
		var tints: bool = blend == 0 and not c.dark_mode and not g["clips"] and g["opacity"] > 0.99 and not (flags & PICS) and (bool(flags & (MID | BG)) or (busy and c.live.is_highlighter))
		var m: ShaderMaterial = sl["mats"][1 if blend > 0 or tints else 0]
		var rect: TextureRect = sl["rect"]
		sl["back"].visible = blend > 0 or tints
		rect.visible = true
		rect.material = m
		m.set_shader_parameter("layer_opacity", g["opacity"])
		m.set_shader_parameter("dark_on", 1.0 if c.dark_mode else 0.0)
		c._kept_mask.dress(m)
		m.set_shader_parameter("clip_on", 1.0 if g["clips"] else 0.0)
		if blend > 0 or tints:
			m.set_shader_parameter("blend_mode", blend)
			m.set_shader_parameter("tints", 1.0 if tints else 0.0)
		if g["clips"]:
			m.set_shader_parameter("clip_tex", (_slots[base]["vp"] as SubViewport).get_texture())
			m.set_shader_parameter("clip_clear", (_slots[base]["gvp"] as SubViewport).get_texture() if _slots[base]["glazed"] else null)
			m.set_shader_parameter("clip_glazed", 1.0 if _slots[base]["glazed"] else 0.0)
			m.set_shader_parameter("clip_under", (_slots[base]["uvp"] as SubViewport).get_texture() if _slots[base]["under"] else null)
			m.set_shader_parameter("clip_has_under", 1.0 if _slots[base]["under"] else 0.0)
		else:
			base = no
		var hl: bool = busy and c.live.is_highlighter
		var turned: bool = c.selection_drag_mode != 0 and c.selection_transform != Transform2D.IDENTITY
		var sig := [g["rev"], px, logical, c.origin, c.zoom, c.dark_mode, c._batch_build_count, c._sel_live_active, c.editing_text if c._is_editing_text() else null,
			c._erase_dynamic_ink.size(), c._detached_selected_strokes.size(), Engine.get_process_frames() if hl or turned or not c._detached_selected_strokes.is_empty() else 0, c.msaa_level]
		if not is_same(sl["g"], g) or g["sig"] != sig:
			sl["g"] = g
			g["sig"] = sig
			_draw_slot(sl, g, px, phys, logical)
			drew = true
		m.set_shader_parameter("glazed", 1.0 if sl["glazed"] else 0.0)
		if sl["glazed"]:
			m.set_shader_parameter("glazes", (sl["gvp"] as SubViewport).get_texture())
		m.set_shader_parameter("has_under", 1.0 if sl["under"] and not tints else 0.0)
		if sl["under"]:
			m.set_shader_parameter("under_tex", (sl["uvp"] as SubViewport).get_texture())
		no += 1
	for j in range(no, _slots.size()):
		_rest_slot(_slots[j])
	_drawn_at = [c.origin, c.zoom]
	_drawn_msec = Time.get_ticks_msec()
	if drew:
		_draw_usec = lerpf(_draw_usec, Time.get_ticks_usec() - t0, 0.5)
	sync_live()


func _flags(g: Dictionary) -> int:
	var out := 0
	for lid: String in g["lids"]:
		out |= int(has.get(lid, 0))
	return out


# While the page moves, full layers move along and are drawn anew only now and then.
func _carry() -> bool:
	var k: float = c.zoom / _drawn_at[1]
	var at: Vector2 = (_drawn_at[0] - c.origin) * c.zoom
	var work := 0
	for g: Dictionary in groups:
		if g["shown"]:
			work += g["entries"].size()
	var full: bool = work > 500 or _draw_usec > 5000.0 or c._carries_ink()
	var gone: float = absf(at.x) / c.view_px.x + absf(at.y) / c.view_px.y + absf(k - 1.0)
	if not full or c.move_mode == 0 or Time.get_ticks_msec() - _drawn_msec > (110 if gone > 0.12 else 400) or k < 0.5 or k > 2.0 or gone > 0.8:
		return false
	scale = Vector2(k, k)
	position = at + Vector2(c.ink_shown.position.x, 0.0)
	_stale = true
	_rest.start(0.12)
	return true


## The page rests.
func settle() -> void:
	if on() and _stale and Time.get_ticks_msec() - c._last_nav_msec < 100:
		_rest.start(0.12)
	elif on() and (_stale or rough()):
		_again()
		refresh()


## Whether some ink is only roughly there, because it is still being built.
func rough() -> bool:
	return _slots.any(func(sl: Dictionary) -> bool: return not sl["g"].is_empty() and sl["rough"])


func _again() -> void:
	for sl in _slots:
		if not sl["g"].is_empty() and sl["rough"]:
			sl["g"]["rev"] = _next()


## Ink that was being built is ready.
func ink_ready() -> void:
	if on() and rough():
		_again()
		soon()


func _draw_slot(sl: Dictionary, g: Dictionary, px: Vector2i, phys: Vector2i, logical: Vector2i) -> void:
	var vp: SubViewport = sl["vp"]
	if vp.size != px:
		vp.size = px
	vp.size_2d_override = logical
	vp.msaa_2d = c.msaa_level as Viewport.MSAA
	var plan: Dictionary = c._start_plan(c._visible_world_rect(), g["entries"], g)
	c._go_on_plan(plan)
	sl["plan"] = plan
	sl["rough"] = false
	sl["glazed"] = plan["glazed"]
	var gvp: SubViewport = sl["gvp"]
	if plan["glazed"]:
		if gvp == null:
			gvp = SubViewport.new()
			gvp.disable_3d = true
			gvp.transparent_bg = true
			gvp.use_hdr_2d = true
			gvp.size_2d_override_stretch = true
			add_child(gvp)
			sl["gvp"] = gvp
		var least := px.min(phys)
		if gvp.size != least:
			gvp.size = least
		gvp.size_2d_override = logical
	elif gvp != null and gvp.size != Vector2i(2, 2):
		gvp.size = Vector2i(2, 2)
		gvp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var n: int = plan["parts"].size()
	for k in 2:
		var nodes: Array = sl["clears" if k == 1 else "inks"]
		while nodes.size() < n and (k == 0 or plan["glazed"]):
			var node := Node2D.new()
			node.draw.connect(_draw_ink.bind(node, _slots.find(sl), nodes.size()))
			(gvp if k == 1 else vp).add_child(node)
			nodes.append(node)
	var covered: bool = c._dress_plan(plan, sl["inks"], sl["clears"])
	for node: Node2D in sl["inks"] + sl["clears"]:
		if node.visible:
			node.queue_redraw()
	_put_under(sl, g, phys.min(px), logical)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	if plan["glazed"]:
		gvp.msaa_2d = mini(vp.msaa_2d, Viewport.MSAA_2X) as Viewport.MSAA if covered else Viewport.MSAA_DISABLED
		gvp.render_target_update_mode = SubViewport.UPDATE_ONCE


func _draw_ink(on_node: Node2D, slot: int, part: int) -> void:
	var sl := _slots[slot]
	var plan: Dictionary = sl["plan"]
	if plan.is_empty() or part >= plan["parts"].size() or sl["g"].is_empty():
		return
	if part == 0:
		c._begin_chunk_draw()
	var was: bool = c._ink_rough
	c._ink_rough = false
	c._draw_plan_part(on_node, plan["parts"][part][1], part == plan["parts"].size() - 1, c._visible_world_rect(), c.zoom, c._render_origin(), c._lod_level(), sl["g"])
	sl["rough"] = sl["rough"] or c._ink_rough
	c._ink_rough = was


# Highlighters and pictures have a picture of their own below the ink, because ink is kept as pigment.
func _put_under(sl: Dictionary, g: Dictionary, px: Vector2i, logical: Vector2i) -> void:
	var flags := _flags(g)
	var live_hl: bool = c.live != null and c.live.is_highlighter and g["lids"].has(c.active_layer_id)
	sl["under"] = bool(flags & (BG | PICS | MID)) or live_hl
	var vp: SubViewport = sl["uvp"]
	if not sl["under"]:
		if vp != null and vp.size != Vector2i(2, 2):
			vp.size = Vector2i(2, 2)
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if vp == null:
		vp = SubViewport.new()
		vp.disable_3d = true
		vp.transparent_bg = true
		vp.size_2d_override_stretch = true
		vp.msaa_2d = Viewport.MSAA_4X
		add_child(vp)
		sl["uvp"] = vp
		for k in 3:
			vp.add_child(Node2D.new())
		var pics: Node2D = vp.get_child(1)
		pics.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		pics.draw.connect(_draw_pics.bind(_slots.find(sl)))
		sl["pics"] = pics
	if vp.size != px:
		vp.size = px
	vp.size_2d_override = logical
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	sl["pics"].material = c._dark_img_mat if c.dark_mode else c._light_img_mat
	sl["pics"].queue_redraw()
	var low: Array = []
	if flags & BG:
		for lid: String in g["lids"]:
			for s: Stroke in c._bg_hl_strokes:
				if c.item_layer_id(s) == lid:
					low.append(s)
	var mid: Array = g["mid"].duplicate()
	for s: Stroke in c._detached_selected_mid_hl + c._erase_dynamic_mid_hl:
		if g["lids"].has(c.item_layer_id(s)) and not mid.has(s):
			mid.append(s)
	if live_hl:
		c.live.update_mesh()
		mid.append(c.live)
	_tint(sl["tints"][0], vp.get_child(0), low)
	_tint(sl["tints"][1], vp.get_child(2), mid)


# Highlighters of one color don't get darker where they cross.
func _tint(pool: Array, at: Node2D, strokes: Array) -> void:
	var by := {}
	for s: Stroke in strokes:
		var key := s.color.to_html(false) + str(snappedf(s.opacity, 0.01))
		if not by.has(key):
			by[key] = []
		by[key].append(s)
	var no := 0
	for key: String in by:
		if no == pool.size():
			var group := CanvasGroup.new()
			var n := Node2D.new()
			var one := {"group": group, "node": n, "strokes": []}
			n.draw.connect(func() -> void:
				for s: Stroke in one["strokes"]:
					c.draw_highlight(n, s))
			group.add_child(n)
			at.add_child(group)
			pool.append(one)
		var p: Dictionary = pool[no]
		p["strokes"] = by[key]
		p["group"].visible = true
		p["group"].self_modulate.a = by[key][0].opacity
		p["node"].queue_redraw()
		no += 1
	for i in range(no, pool.size()):
		pool[i]["strokes"] = []
		pool[i]["group"].visible = false


func _draw_pics(slot: int) -> void:
	var sl := _slots[slot]
	var g: Dictionary = sl["g"]
	if g.is_empty() or not (_flags(g) & PICS):
		return
	for lid: String in g["lids"]:
		for img: NoteImage in c._ordered_images:
			if not img.is_pdf_document_page() and c.item_layer_id(img) == lid:
				c.draw_image_item(sl["pics"], img)


## The stroke being drawn goes into the picture of its layer, so that what lies above covers it.
func sync_live() -> void:
	var drawn: bool = c.live != null and not c.live.is_highlighter and not c._has_sel_live_aa_ink()
	for i in _slots.size():
		var lm := float(maxi(c._live_mode, 1)) if i == live_slot and drawn else 0.0
		for m: ShaderMaterial in _slots[i]["mats"]:
			m.set_shader_parameter("live_mode", lm)
	var in_slot := live_slot >= 0 and drawn
	for m: ShaderMaterial in [c._ink_light_mat, c._ink_dark_mat]:
		m.set_shader_parameter("live_mode", 0.0 if in_slot else float(c._live_mode))
	# What is being drawn in the usual picture lies below the layers above it. A selection that is
	# being moved is held above everything.
	var above: bool = c.live_ink_shown.get_index() > get_index()
	if above == drawn:
		get_parent().move_child(self, c.live_ink_shown.get_index() if drawn else c.ink_shown.get_index() + 1)
