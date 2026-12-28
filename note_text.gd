class_name NoteText
extends RefCounted

const MEASURE_FONT_SIZE := 64
const RASTER_STEPS := [8, 12, 16, 20, 24, 32, 40, 48, 64, 80, 96, 128, 160, 192, 256]
const FONT_PRESETS: Array[Dictionary] = [
	{"id": "", "name": "Default Sans", "preview": "Aa Bb 123", "path": ""},
	{"id": "space_grotesk", "name": "Space Grotesk", "preview": "Aa Bb 123", "path": "res://fonts/SpaceGrotesk.ttf"},
	{"id": "nunito", "name": "Nunito", "preview": "Aa Bb 123", "path": "res://fonts/Nunito.ttf"},
	{"id": "lora", "name": "Lora Serif", "preview": "Aa Bb 123", "path": "res://fonts/Lora.ttf"},
	{"id": "ibm_plex_mono", "name": "IBM Plex Mono", "preview": "Aa Bb 123", "path": "res://fonts/IBMPlexMono.ttf"},
	{"id": "sys_serif", "name": "Classic Serif", "preview": "Aa Bb 123", "sys": ["Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "serif"]},
	{"id": "sys_cursive", "name": "Handwriting", "preview": "Aa Bb 123", "sys": ["Noteworthy", "Bradley Hand", "Segoe Print", "Comic Sans MS", "Purisa", "URW Chancery L", "cursive"]}
]

var text: String = ""
var position: Vector2 = Vector2.ZERO   # Top-left in world coordinates
var font_size: float = 20.0            # Base font height in world units
var color: Color = Color.BLACK         # Base color
var font_id: String = ""               # Base font preset ID ("" = Default Sans)
var rotation: float = 0.0              # Angle in radians
var max_width: float = 0.0
var group_id: String = ""             # 0.0 = auto width; > 0.0 = wrap width in world units
var layer_id: String = ""
var size: Vector2 = Vector2(20.0, 24.0)

## Normalized rich-text runs:
## {"text": String, "bold": bool, "italic": bool, "underline": bool, "strike": bool, "size": float, "color": Color, "font": String}
var runs: Array[Dictionary] = []

## Computed visual lines in local world coords (0..size):
## {"y": float, "height": float, "ascent": float, "descent": float, "width": float, "char_start": int, "char_end": int, "segments": Array[Dictionary]}
var layout_lines: Array[Dictionary] = []

static var _font_cache: Dictionary = {}
static var _bundled_font_files: Dictionary = {}
static var _cached_base_font: Font = null
static var _italic_needs_shear: Dictionary = {}


static func clear_static_caches() -> void:
	_font_cache.clear()
	_bundled_font_files.clear()
	_cached_base_font = null
	_italic_needs_shear.clear()


static func _find_font_preset(f_id: String) -> Dictionary:
	for p in FONT_PRESETS:
		if str(p.get("id", "")) == f_id:
			return p
	return FONT_PRESETS[0]


static func get_font_preset_name(f_id: String) -> String:
	return str(_find_font_preset(f_id).get("name", "Default Sans"))


static func get_available_font_presets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in FONT_PRESETS:
		if p.has("sys"):
			var sf := SystemFont.new()
			sf.font_names = PackedStringArray(p["sys"])
			if sf.get_rids().is_empty():
				continue
		out.append(p)
	return out


static func needs_italic_shear(is_bold: bool, is_italic: bool, f_id: String = "") -> bool:
	var key := "%s|%d|%d" % [f_id, int(is_bold), int(is_italic)]
	return bool(_italic_needs_shear.get(key, false))


static func get_styled_font(is_bold: bool, is_italic: bool, f_id: String = "") -> Font:
	var base := ThemeDB.fallback_font
	if _cached_base_font != base:
		_font_cache.clear()
		_italic_needs_shear.clear()
		_cached_base_font = base

	var key := "%s|%d|%d" % [f_id, int(is_bold), int(is_italic)]
	if _font_cache.has(key):
		return _font_cache[key]

	var preset := _find_font_preset(f_id)
	var path := str(preset.get("path", ""))
	var src_font: Font = null
	var need_embolden := false
	var need_shear := false

	if not path.is_empty():
		var loaded: FontFile = _bundled_font_files.get(path, null)
		if loaded == null and ResourceLoader.exists(path):
			loaded = ResourceLoader.load(path) as FontFile
			if loaded != null:
				_bundled_font_files[path] = loaded
		src_font = loaded if loaded != null else base
		if src_font == null:
			return null
		need_embolden = is_bold
		need_shear = is_italic
	else:
		var sf := SystemFont.new()
		if preset.has("sys"):
			sf.font_names = PackedStringArray(preset["sys"])
		else:
			sf.font_names = PackedStringArray([
				"Helvetica Neue", "Arial", "Avenir Next", "Roboto", "Noto Sans",
				"DejaVu Sans", "Liberation Sans", "Segoe UI", "sans-serif"
			])
		sf.font_weight = 700 if is_bold else 400
		sf.font_italic = is_italic
		sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO

		var rids := sf.get_rids()
		var has_sys := not rids.is_empty()
		var has_real_bold := false
		var has_real_italic := false
		if has_sys:
			var ts := TextServerManager.get_primary_interface()
			if ts != null:
				var rid := rids[0]
				var actual_style := ts.font_get_style(rid)
				var actual_weight := ts.font_get_weight(rid)
				has_real_bold = ((actual_style & TextServer.FONT_BOLD) != 0) or (actual_weight >= 600)
				has_real_italic = (actual_style & TextServer.FONT_ITALIC) != 0

		src_font = sf if has_sys else base
		if src_font == null:
			return null
		need_embolden = is_bold and not has_real_bold
		need_shear = is_italic and not has_real_italic

	_italic_needs_shear[key] = need_shear

	if need_embolden:
		var fv := FontVariation.new()
		fv.base_font = src_font
		fv.variation_embolden = 0.65
		_font_cache[key] = fv
		return fv

	_font_cache[key] = src_font
	return src_font


static func make_style(f_size: float, col: Color, b: bool = false, it: bool = false, u: bool = false, st: bool = false, f_id: String = "") -> Dictionary:
	return {
		"bold": b,
		"italic": it,
		"underline": u,
		"strike": st,
		"size": clampf(f_size, 4.0, 400.0),
		"color": col,
		"font": f_id
	}


static func styles_equal(a: Dictionary, b: Dictionary) -> bool:
	return (
		bool(a.get("bold", false)) == bool(b.get("bold", false))
		and bool(a.get("italic", false)) == bool(b.get("italic", false))
		and bool(a.get("underline", false)) == bool(b.get("underline", false))
		and bool(a.get("strike", false)) == bool(b.get("strike", false))
		and is_equal_approx(float(a.get("size", 20.0)), float(b.get("size", 20.0)))
		and (a.get("color", Color.BLACK) as Color).is_equal_approx(b.get("color", Color.BLACK) as Color)
		and str(a.get("font", "")) == str(b.get("font", ""))
	)


static func _copy_run_with_text(r: Dictionary, t: String) -> Dictionary:
	return {
		"text": t,
		"bold": bool(r.get("bold", false)),
		"italic": bool(r.get("italic", false)),
		"underline": bool(r.get("underline", false)),
		"strike": bool(r.get("strike", false)),
		"size": clampf(float(r.get("size", 20.0)), 4.0, 400.0),
		"color": r.get("color", Color.BLACK),
		"font": str(r.get("font", ""))
	}


static func create(world_pos: Vector2, initial_text: String, f_size: float, col: Color, wrap_w: float = 0.0) -> NoteText:
	var item := NoteText.new()
	item.position = world_pos
	item.font_size = clampf(f_size, 4.0, 400.0)
	item.color = col
	item.max_width = maxf(0.0, wrap_w)
	item.rotation = 0.0
	if not initial_text.is_empty():
		var r := make_style(item.font_size, col)
		r["text"] = initial_text
		item.runs = [r]
	item.normalize_runs()
	item.recalculate_size()
	return item


func clone_runs() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in runs:
		out.append(_copy_run_with_text(r, str(r.get("text", ""))))
	return out


func set_runs(new_runs: Array) -> void:
	runs.clear()
	for r in new_runs:
		var t := str(r.get("text", ""))
		if not t.is_empty():
			runs.append(_copy_run_with_text(r, t))
	normalize_runs()
	recalculate_size()


func normalize_runs() -> void:
	var merged: Array[Dictionary] = []
	var combined_text := ""
	for r in runs:
		var t := str(r.get("text", ""))
		if t.is_empty():
			continue
		combined_text += t
		if not merged.is_empty() and styles_equal(merged[-1], r):
			merged[-1]["text"] = str(merged[-1]["text"]) + t
		else:
			merged.append(_copy_run_with_text(r, t))
	runs = merged
	text = combined_text
	if runs.is_empty() and not text.is_empty():
		var fallback := make_style(font_size, color, false, false, false, false, font_id)
		fallback["text"] = text
		runs = [fallback]


func _ensure_runs_synced() -> void:
	if runs.is_empty() and not text.is_empty():
		var r := make_style(font_size, color, false, false, false, false, font_id)
		r["text"] = text
		runs = [r]


func get_style_at(char_idx: int) -> Dictionary:
	_ensure_runs_synced()
	if runs.is_empty():
		return make_style(font_size, color, false, false, false, false, font_id)
	var target := clampi(char_idx, 0, maxi(0, text.length() - 1))
	var pos := 0
	for r in runs:
		var t: String = r["text"]
		var next_pos := pos + t.length()
		if target < next_pos:
			return make_style(float(r["size"]), r["color"], bool(r["bold"]), bool(r["italic"]), bool(r["underline"]), bool(r["strike"]), str(r.get("font", "")))
		pos = next_pos
	var last := runs[-1]
	return make_style(float(last["size"]), last["color"], bool(last["bold"]), bool(last["italic"]), bool(last["underline"]), bool(last["strike"]), str(last.get("font", "")))


func get_range_format_state(start_idx: int, end_idx: int) -> Dictionary:
	_ensure_runs_synced()
	var s_idx := clampi(mini(start_idx, end_idx), 0, text.length())
	var e_idx := clampi(maxi(start_idx, end_idx), 0, text.length())
	if runs.is_empty() or s_idx >= e_idx:
		return get_style_at(maxi(0, s_idx - 1))

	var all_bold := true
	var all_italic := true
	var all_underline := true
	var all_strike := true
	var first_size := -1.0
	var first_col := Color.BLACK
	var first_font := font_id
	var has_any := false

	var pos := 0
	for r in runs:
		var t: String = r["text"]
		var r_end := pos + t.length()
		if r_end > s_idx and pos < e_idx:
			if not has_any:
				has_any = true
				first_size = float(r["size"])
				first_col = r["color"]
				first_font = str(r.get("font", ""))
			if not bool(r["bold"]):
				all_bold = false
			if not bool(r["italic"]):
				all_italic = false
			if not bool(r["underline"]):
				all_underline = false
			if not bool(r["strike"]):
				all_strike = false
		pos = r_end

	if not has_any:
		return make_style(font_size, color, false, false, false, false, font_id)
	return make_style(first_size, first_col, all_bold, all_italic, all_underline, all_strike, first_font)


func apply_format_to_range(start_idx: int, end_idx: int, patch: Dictionary) -> void:
	_ensure_runs_synced()
	var s_idx := clampi(mini(start_idx, end_idx), 0, text.length())
	var e_idx := clampi(maxi(start_idx, end_idx), 0, text.length())
	if s_idx >= e_idx:
		if patch.has("size"):
			font_size = clampf(float(patch["size"]), 4.0, 400.0)
		if patch.has("color"):
			color = patch["color"]
		if patch.has("font"):
			font_id = str(patch["font"])
		recalculate_size()
		return

	if s_idx == 0 and e_idx >= text.length():
		if patch.has("size"):
			font_size = clampf(float(patch["size"]), 4.0, 400.0)
		if patch.has("color"):
			color = patch["color"]
		if patch.has("font"):
			font_id = str(patch["font"])

	var out: Array[Dictionary] = []
	var pos := 0
	for r in runs:
		var t: String = r["text"]
		var len_t := t.length()
		var r_end := pos + len_t
		if r_end <= s_idx or pos >= e_idx:
			out.append(_copy_run_with_text(r, t))
		else:
			var a := maxi(s_idx - pos, 0)
			var b := mini(e_idx - pos, len_t)
			if a > 0:
				out.append(_copy_run_with_text(r, t.substr(0, a)))
			var mid := _copy_run_with_text(r, t.substr(a, b - a))
			for k in patch:
				mid[k] = patch[k]
			mid["size"] = clampf(float(mid["size"]), 4.0, 400.0)
			out.append(mid)
			if b < len_t:
				out.append(_copy_run_with_text(r, t.substr(b)))
		pos = r_end

	runs = out
	normalize_runs()
	recalculate_size()


func replace_text_range(start_idx: int, end_idx: int, insert_str: String, insert_style: Dictionary) -> void:
	_ensure_runs_synced()
	var s_idx := clampi(mini(start_idx, end_idx), 0, text.length())
	var e_idx := clampi(maxi(start_idx, end_idx), 0, text.length())

	var out: Array[Dictionary] = []
	var inserted := false
	var pos := 0
	for r in runs:
		var t: String = r["text"]
		var len_t := t.length()
		var r_end := pos + len_t
		if r_end <= s_idx:
			out.append(_copy_run_with_text(r, t))
		elif pos >= e_idx:
			if not inserted and not insert_str.is_empty():
				var ins := _copy_run_with_text(insert_style, insert_str)
				out.append(ins)
				inserted = true
			out.append(_copy_run_with_text(r, t))
		else:
			var a := maxi(s_idx - pos, 0)
			var b := mini(e_idx - pos, len_t)
			if a > 0:
				out.append(_copy_run_with_text(r, t.substr(0, a)))
			if not inserted and not insert_str.is_empty():
				var ins := _copy_run_with_text(insert_style, insert_str)
				out.append(ins)
				inserted = true
			if b < len_t:
				out.append(_copy_run_with_text(r, t.substr(b)))
		pos = r_end

	if not inserted and not insert_str.is_empty():
		out.append(_copy_run_with_text(insert_style, insert_str))

	runs = out
	normalize_runs()
	recalculate_size()


func get_break_flags() -> int:
	if max_width > 0.0:
		return TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	return TextServer.BREAK_MANDATORY


func _measure_piece(piece: String, f: Font, f_size: float) -> Vector2:
	if f == null:
		return Vector2(piece.length() * f_size * 0.55, f_size * 1.25)
	var m := f.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE)
	var s := f_size / float(MEASURE_FONT_SIZE)
	return Vector2(m.x * s, f.get_height(MEASURE_FONT_SIZE) * s)


func _finalize_visual_line(segs: Array[Dictionary], y_pos: float, char_start: int, char_end: int, base_font: Font) -> Dictionary:
	var max_asc := 0.0
	var max_desc := 0.0
	var total_w := 0.0
	for seg in segs:
		seg["x"] = total_w
		total_w += float(seg["width"])
		max_asc = maxf(max_asc, float(seg["ascent"]))
		max_desc = maxf(max_desc, float(seg["descent"]))

	if segs.is_empty():
		var f := base_font if base_font != null else ThemeDB.fallback_font
		var s := font_size / float(MEASURE_FONT_SIZE)
		if f != null:
			max_asc = f.get_ascent(MEASURE_FONT_SIZE) * s
			max_desc = f.get_descent(MEASURE_FONT_SIZE) * s
		else:
			max_asc = font_size * 0.9
			max_desc = font_size * 0.3

	var h := maxf(max_asc + max_desc, font_size * 0.8)
	return {
		"y": y_pos,
		"height": h,
		"ascent": max_asc,
		"descent": max_desc,
		"width": total_w,
		"char_start": char_start,
		"char_end": char_end,
		"segments": segs
	}


func recalculate_size(font: Font = null) -> void:
	_ensure_runs_synced()
	layout_lines.clear()
	var base_font := font if font != null else ThemeDB.fallback_font
	if base_font == null:
		var empty_line := _finalize_visual_line([], 0.0, 0, text.length(), null)
		layout_lines.append(empty_line)
		size = Vector2(maxf(font_size * 0.5, max_width), empty_line["height"])
		return

	# Split runs into logical lines separated by '\n', preserving exact character offsets
	var logical_lines: Array[Array] = [[]]
	var logical_starts: Array[int] = [0]
	var logical_ends: Array[int] = [0]
	var cursor := 0
	for r in runs:
		var t: String = r["text"]
		var idx := 0
		while idx < t.length():
			var nl := t.find("\n", idx)
			if nl == -1:
				var part := t.substr(idx)
				var p_len := part.length()
				if p_len > 0:
					var piece_run := _copy_run_with_text(r, part)
					piece_run["char_start"] = cursor
					piece_run["char_end"] = cursor + p_len
					logical_lines[-1].append(piece_run)
					cursor += p_len
					logical_ends[-1] = cursor
				break
			else:
				var part := t.substr(idx, nl - idx)
				var p_len := part.length()
				if p_len > 0:
					var piece_run := _copy_run_with_text(r, part)
					piece_run["char_start"] = cursor
					piece_run["char_end"] = cursor + p_len
					logical_lines[-1].append(piece_run)
					cursor += p_len
				logical_ends[-1] = cursor
				cursor += 1  # consume '\n'
				logical_lines.append([])
				logical_starts.append(cursor)
				logical_ends.append(cursor)
				idx = nl + 1

	var y_cursor := 0.0
	var max_line_w := 0.0

	for li in range(logical_lines.size()):
		var line_runs: Array = logical_lines[li]
		var l_start: int = logical_starts[li]
		var l_end: int = logical_ends[li]

		if line_runs.is_empty():
			var vline := _finalize_visual_line([], y_cursor, l_start, l_end, base_font)
			layout_lines.append(vline)
			y_cursor += float(vline["height"])
			continue

		# Tokenize into word+space chunks when wrapping is enabled; otherwise whole run pieces
		var tokens: Array[Dictionary] = []
		for lr in line_runs:
			var lr_txt: String = lr["text"]
			var lr_start: int = lr["char_start"]
			var lr_font: String = str(lr.get("font", ""))
			var f := get_styled_font(bool(lr["bold"]), bool(lr["italic"]), lr_font)
			var f_sz := float(lr["size"])
			var s_scale := f_sz / float(MEASURE_FONT_SIZE)
			var asc := f.get_ascent(MEASURE_FONT_SIZE) * s_scale
			var desc := f.get_descent(MEASURE_FONT_SIZE) * s_scale

			if max_width <= 0.0:
				var w := f.get_string_size(lr_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * s_scale
				tokens.append({
					"text": lr_txt,
					"width": w,
					"ascent": asc,
					"descent": desc,
					"size": f_sz,
					"color": lr["color"],
					"bold": lr["bold"],
					"italic": lr["italic"],
					"underline": lr["underline"],
					"strike": lr["strike"],
					"font": lr_font,
					"char_start": lr_start,
					"char_end": lr_start + lr_txt.length()
				})
			else:
				var pos := 0
				while pos < lr_txt.length():
					var tok_start := pos
					# Gather non-space characters, then any trailing spaces/tabs
					while pos < lr_txt.length() and lr_txt[pos] != " " and lr_txt[pos] != "\t":
						pos += 1
					while pos < lr_txt.length() and (lr_txt[pos] == " " or lr_txt[pos] == "\t"):
						pos += 1
					var tok_str := lr_txt.substr(tok_start, pos - tok_start)
					var w := f.get_string_size(tok_str, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * s_scale
					# If a single word exceeds max_width, break by character
					if w > max_width and tok_str.length() > 1:
						var sub_start := 0
						var cur_sub := ""
						for ci in range(tok_str.length()):
							var cand := cur_sub + tok_str[ci]
							var cw := f.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * s_scale
							if cw > max_width and not cur_sub.is_empty():
								var sub_w := f.get_string_size(cur_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * s_scale
								tokens.append({
									"text": cur_sub,
									"width": sub_w,
									"ascent": asc,
									"descent": desc,
									"size": f_sz,
									"color": lr["color"],
									"bold": lr["bold"],
									"italic": lr["italic"],
									"underline": lr["underline"],
									"strike": lr["strike"],
									"font": lr_font,
									"char_start": lr_start + tok_start + sub_start,
									"char_end": lr_start + tok_start + ci
								})
								sub_start = ci
								cur_sub = tok_str[ci]
							else:
								cur_sub = cand
						if not cur_sub.is_empty():
							var rem_w := f.get_string_size(cur_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * s_scale
							tokens.append({
								"text": cur_sub,
								"width": rem_w,
								"ascent": asc,
								"descent": desc,
								"size": f_sz,
								"color": lr["color"],
								"bold": lr["bold"],
								"italic": lr["italic"],
								"underline": lr["underline"],
								"strike": lr["strike"],
								"font": lr_font,
								"char_start": lr_start + tok_start + sub_start,
								"char_end": lr_start + tok_start + tok_str.length()
							})
					else:
						tokens.append({
							"text": tok_str,
							"width": w,
							"ascent": asc,
							"descent": desc,
							"size": f_sz,
							"color": lr["color"],
							"bold": lr["bold"],
							"italic": lr["italic"],
							"underline": lr["underline"],
							"strike": lr["strike"],
							"font": lr_font,
							"char_start": lr_start + tok_start,
							"char_end": lr_start + pos
						})

		# Pack tokens into visual lines
		var cur_segs: Array[Dictionary] = []
		var cur_w := 0.0
		var v_start := l_start
		for tok in tokens:
			var tw: float = tok["width"]
			if max_width > 0.0 and not cur_segs.is_empty() and cur_w + tw > max_width:
				var v_end: int = cur_segs[-1]["char_end"]
				var vline := _finalize_visual_line(cur_segs, y_cursor, v_start, v_end, base_font)
				layout_lines.append(vline)
				max_line_w = maxf(max_line_w, float(vline["width"]))
				y_cursor += float(vline["height"])
				cur_segs = []
				cur_w = 0.0
				v_start = int(tok["char_start"])
			# Merge adjacent segments on same visual line if style matches
			if not cur_segs.is_empty() and styles_equal(cur_segs[-1], tok) and int(cur_segs[-1]["char_end"]) == int(tok["char_start"]):
				var prev_seg := cur_segs[-1]
				prev_seg["text"] = str(prev_seg["text"]) + str(tok["text"])
				prev_seg["char_end"] = tok["char_end"]
				var mf := get_styled_font(bool(prev_seg["bold"]), bool(prev_seg["italic"]), str(prev_seg.get("font", "")))
				var ms := float(prev_seg["size"]) / float(MEASURE_FONT_SIZE)
				var new_w := mf.get_string_size(prev_seg["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * ms
				cur_w = cur_w - float(prev_seg["width"]) + new_w
				prev_seg["width"] = new_w
			else:
				cur_segs.append(tok)
				cur_w += tw

		var last_vline := _finalize_visual_line(cur_segs, y_cursor, v_start, l_end, base_font)
		layout_lines.append(last_vline)
		max_line_w = maxf(max_line_w, float(last_vline["width"]))
		y_cursor += float(last_vline["height"])

	var final_w := max_width if max_width > 0.0 else maxf(max_line_w, font_size * 0.5)
	var final_h := maxf(y_cursor, font_size * 1.1)
	size = Vector2(final_w, final_h)


func draw_rich(canvas_item: CanvasItem, base_xform: Transform2D, world_origin_offset: Vector2, eff_scale: float, restore_xform: Transform2D, dark_mode: bool = false) -> void:
	if layout_lines.is_empty():
		recalculate_size()
	if text.is_empty():
		return

	var safe_scale := maxf(0.05, eff_scale)
	for vline in layout_lines:
		var baseline_y := world_origin_offset.y + float(vline["y"]) + float(vline["ascent"])
		for seg in vline["segments"]:
			var seg_txt: String = seg["text"]
			if seg_txt.is_empty():
				continue
			var seg_size: float = float(seg["size"])
			var seg_col: Color = seg["color"]
			if dark_mode:
				seg_col = InkCanvas.dark_adapt_color(seg_col)
			var seg_font_id := str(seg.get("font", ""))
			var seg_font := get_styled_font(bool(seg["bold"]), bool(seg["italic"]), seg_font_id)
			if seg_font == null:
				continue

			var desired_px := seg_size * safe_scale
			var raster_px := 256
			for rs in RASTER_STEPS:
				if float(rs) >= desired_px:
					raster_px = int(rs)
					break
			var world_to_raster := float(raster_px) / maxf(0.01, seg_size)
			var inv_s := 1.0 / world_to_raster

			var seg_pos := Vector2(world_origin_offset.x + float(seg["x"]), baseline_y)
			var seg_xform := base_xform * Transform2D.IDENTITY.translated(seg_pos)
			if bool(seg["italic"]) and needs_italic_shear(bool(seg["bold"]), true, seg_font_id):
				seg_xform = seg_xform * Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
			canvas_item.draw_set_transform_matrix(seg_xform * Transform2D.IDENTITY.scaled(Vector2(inv_s, inv_s)))
			canvas_item.draw_string(
				seg_font,
				Vector2.ZERO,
				seg_txt,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				raster_px,
				seg_col
			)

			var seg_w: float = float(seg["width"])
			if bool(seg["underline"]) or bool(seg["strike"]):
				canvas_item.draw_set_transform_matrix(base_xform)
				var line_th := maxf(1.0 / safe_scale, seg_size * 0.065)
				if bool(seg["underline"]):
					var uy := baseline_y + seg_size * 0.14
					canvas_item.draw_rect(
						Rect2(seg_pos.x, uy - line_th * 0.5, seg_w, line_th),
						seg_col,
						true
					)
				if bool(seg["strike"]):
					var sy := baseline_y - float(seg["ascent"]) * 0.34
					canvas_item.draw_rect(
						Rect2(seg_pos.x, sy - line_th * 0.5, seg_w, line_th),
						seg_col,
						true
					)

	canvas_item.draw_set_transform_matrix(restore_xform)


func get_char_x_in_line(vline: Dictionary, char_idx: int) -> float:
	var target := clampi(char_idx, int(vline["char_start"]), int(vline["char_end"]))
	var segs: Array = vline["segments"]
	for seg in segs:
		var s0: int = seg["char_start"]
		var s1: int = seg["char_end"]
		var sx: float = float(seg["x"])
		if target <= s0:
			return sx
		if target <= s1:
			if target == s1:
				return sx + float(seg["width"])
			var sub: String = str(seg["text"]).substr(0, target - s0)
			var f := get_styled_font(bool(seg["bold"]), bool(seg["italic"]), str(seg.get("font", "")))
			if f == null:
				return sx
			var sc := float(seg["size"]) / float(MEASURE_FONT_SIZE)
			return sx + f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * sc
	return float(vline["width"])


func get_line_index_for_char(char_idx: int) -> int:
	if layout_lines.is_empty():
		recalculate_size()
	var c := clampi(char_idx, 0, text.length())
	for i in range(layout_lines.size()):
		var vline := layout_lines[i]
		var s0: int = vline["char_start"]
		var s1: int = vline["char_end"]
		if c >= s0 and c <= s1:
			if i + 1 < layout_lines.size() and c == int(layout_lines[i + 1]["char_start"]) and c > s0:
				continue
			return i
	return maxi(0, layout_lines.size() - 1)


func get_char_index_at_local_point(local_pt: Vector2) -> int:
	if layout_lines.is_empty():
		recalculate_size()
	if layout_lines.is_empty() or text.is_empty():
		return 0

	var target_line := layout_lines[-1]
	if local_pt.y <= 0.0:
		target_line = layout_lines[0]
	else:
		for vline in layout_lines:
			var ly: float = float(vline["y"])
			var lh: float = float(vline["height"])
			if local_pt.y >= ly and local_pt.y <= ly + lh:
				target_line = vline
				break

	var segs: Array = target_line["segments"]
	if segs.is_empty():
		return int(target_line["char_start"])

	var x := local_pt.x
	for seg in segs:
		var sx: float = float(seg["x"])
		var sw: float = float(seg["width"])
		var s0: int = seg["char_start"]
		var s1: int = seg["char_end"]
		if x <= sx + sw or seg == segs[-1]:
			var seg_txt: String = seg["text"]
			var f := get_styled_font(bool(seg["bold"]), bool(seg["italic"]), str(seg.get("font", "")))
			if f == null or seg_txt.is_empty():
				return s0
			var sc := float(seg["size"]) / float(MEASURE_FONT_SIZE)
			var prev_x := sx
			for ci in range(seg_txt.length()):
				var next_w := f.get_string_size(seg_txt.substr(0, ci + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * sc
				var next_x := sx + next_w
				if x <= (prev_x + next_x) * 0.5:
					return s0 + ci
				prev_x = next_x
			return s1
	return int(target_line["char_end"])


func get_rect() -> Rect2:
	return Rect2(position, size)


func get_center() -> Vector2:
	return position + size * 0.5


func translate(delta: Vector2) -> void:
	position += delta


func rotate_around(pivot: Vector2, angle: float) -> void:
	var c := get_center()
	var new_c := pivot + (c - pivot).rotated(angle)
	position = new_c - size * 0.5
	rotation = wrapf(rotation + angle, -PI, PI)


func reflow_to_height(target_h: float) -> void:
	_ensure_runs_synced()
	var min_w := maxf(24.0, font_size)
	max_width = 0.0
	recalculate_size()
	var unwrapped_w := size.x
	var min_h := size.y
	if target_h <= min_h + 1.0 or unwrapped_w <= min_w:
		return

	var lo := min_w
	var hi := unwrapped_w
	var best_w := unwrapped_w
	var best_err := absf(min_h - target_h)
	for _it in range(12):
		var mid := (lo + hi) * 0.5
		max_width = mid
		recalculate_size()
		var err := absf(size.y - target_h)
		if err < best_err - 0.5 or (absf(err - best_err) <= 0.5 and mid > best_w):
			best_err = err
			best_w = mid
		if size.y > target_h:
			lo = mid
		else:
			hi = mid
	max_width = best_w
	recalculate_size()


func scale_around(pivot: Vector2, factor: Vector2) -> void:
	_ensure_runs_synced()
	var fx := absf(factor.x)
	var fy := absf(factor.y)
	if is_equal_approx(fx, fy):
		var old_c := get_center()
		font_size = clampf(font_size * fx, 4.0, 400.0)
		for r in runs:
			r["size"] = clampf(float(r["size"]) * fx, 4.0, 400.0)
		if max_width > 0.0:
			max_width = maxf(24.0, max_width * fx)
		recalculate_size()
		var new_c := pivot + (old_c - pivot) * factor
		position = new_c - size * 0.5
	elif is_equal_approx(fy, 1.0):
		# Horizontal edge drag adjusts text wrap width
		var old_r := get_rect()
		var p_min := pivot + (old_r.position - pivot) * factor
		var p_max := pivot + (old_r.position + old_r.size - pivot) * factor
		var new_r := Rect2(p_min.min(p_max), (p_max - p_min).abs())
		max_width = maxf(24.0, new_r.size.x)
		recalculate_size()
		position = Vector2(new_r.position.x, old_r.position.y)
	else:
		# Vertical edge drag scales font size proportionally
		var old_c := get_center()
		font_size = clampf(font_size * fy, 4.0, 400.0)
		for r in runs:
			r["size"] = clampf(float(r["size"]) * fy, 4.0, 400.0)
		if max_width > 0.0:
			max_width = maxf(24.0, max_width * fy)
		recalculate_size()
		var new_c := pivot + (old_c - pivot) * factor
		position = new_c - size * 0.5


func has_point(p: Vector2, padding: float = 0.0) -> bool:
	var r := Rect2(position, size).grow(padding)
	if is_zero_approx(rotation):
		return r.has_point(p)
	var local_p := (p - get_center()).rotated(-rotation)
	var half := size * 0.5 + Vector2(padding, padding)
	return Rect2(-half, half * 2.0).has_point(local_p)


func get_corners() -> Array[Vector2]:
	var c := get_center()
	var hs := size * 0.5
	var unrotated := [
		Vector2(-hs.x, -hs.y),
		Vector2(hs.x, -hs.y),
		Vector2(hs.x, hs.y),
		Vector2(-hs.x, hs.y)
	]
	var res: Array[Vector2] = []
	for pt in unrotated:
		res.append(c + pt.rotated(rotation))
	return res


func get_bounds() -> Rect2:
	if is_zero_approx(rotation):
		return get_rect()
	var corners := get_corners()
	var mn := corners[0]
	var mx := corners[0]
	for pt in corners:
		mn = mn.min(pt)
		mx = mx.max(pt)
	return Rect2(mn, mx - mn)


func is_fully_inside_polygon(poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	for c in get_corners():
		if not Geometry2D.is_point_in_polygon(c, poly):
			return false
	return true


func is_touched_by_polygon(poly: PackedVector2Array) -> bool:
	if poly.size() < 3:
		return false
	if is_fully_inside_polygon(poly):
		return true
	if Geometry2D.is_point_in_polygon(get_center(), poly):
		return true

	var corners := get_corners()
	for c in corners:
		if Geometry2D.is_point_in_polygon(c, poly):
			return true
	for i in range(4):
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		for j in range(poly.size()):
			var p1: Vector2 = poly[j]
			var p2: Vector2 = poly[(j + 1) % poly.size()]
			if Geometry2D.segment_intersects_segment(a, b, p1, p2) != null:
				return true
	return false


func to_dict() -> Dictionary:
	_ensure_runs_synced()
	var runs_out := []
	for r in runs:
		var rd := {
			"t": str(r["text"]),
			"sz": snappedf(float(r["size"]), 0.01),
			"c": (r["color"] as Color).to_html(false)
		}
		if bool(r["bold"]):
			rd["b"] = true
		if bool(r["italic"]):
			rd["i"] = true
		if bool(r["underline"]):
			rd["u"] = true
		if bool(r["strike"]):
			rd["s"] = true
		var rf := str(r.get("font", ""))
		if not rf.is_empty():
			rd["f"] = rf
		runs_out.append(rd)

	var d := {
		"x": snappedf(position.x, 0.01),
		"y": snappedf(position.y, 0.01),
		"text": text,
		"size": snappedf(font_size, 0.01),
		"color": color.to_html(false),
		"runs": runs_out
	}
	if not font_id.is_empty():
		d["font"] = font_id
	if not is_zero_approx(rotation):
		d["rot"] = snappedf(rotation, 0.0001)
	if max_width > 0.0:
		d["max_w"] = snappedf(max_width, 0.01)
	if not group_id.is_empty():
		d["gid"] = group_id
	if not layer_id.is_empty():
		d["ly"] = layer_id
	return d


static func from_dict(d: Dictionary) -> NoteText:
	var txt_str := str(d.get("text", ""))
	var raw_runs = d.get("runs", [])
	if txt_str.is_empty() and (typeof(raw_runs) != TYPE_ARRAY or raw_runs.is_empty()):
		return null
	var item := NoteText.new()
	item.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	item.font_size = clampf(float(d.get("size", 20.0)), 4.0, 400.0)
	item.color = Color.html(str(d.get("color", "000000")))
	item.font_id = str(d.get("font", ""))
	item.rotation = float(d.get("rot", 0.0))
	item.max_width = maxf(0.0, float(d.get("max_w", 0.0)))
	item.group_id = str(d.get("gid", ""))
	item.layer_id = str(d.get("ly", ""))

	if typeof(raw_runs) == TYPE_ARRAY and not raw_runs.is_empty():
		var loaded_runs: Array[Dictionary] = []
		for rd in raw_runs:
			if typeof(rd) != TYPE_DICTIONARY:
				continue
			var rt := str(rd.get("t", ""))
			if rt.is_empty():
				continue
			var r_dict := make_style(
				float(rd.get("sz", item.font_size)),
				Color.html(str(rd.get("c", item.color.to_html(false)))),
				bool(rd.get("b", false)),
				bool(rd.get("i", false)),
				bool(rd.get("u", false)),
				bool(rd.get("s", false)),
				str(rd.get("f", item.font_id))
			)
			r_dict["text"] = rt
			loaded_runs.append(r_dict)
		item.set_runs(loaded_runs)
		if item.text.is_empty():
			return null
	else:
		if txt_str.is_empty():
			return null
		var single := make_style(item.font_size, item.color, false, false, false, false, item.font_id)
		single["text"] = txt_str
		item.set_runs([single])

	return item
