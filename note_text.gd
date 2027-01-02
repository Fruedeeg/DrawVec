class_name NoteText
extends RefCounted

const Markdown := preload("res://markdown.gd")
static var Latex: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://latex.gd")

const MEASURE_FONT_SIZE := 64
const LINK_COLOR := Color(0.08, 0.36, 0.78)
const RASTER_STEPS := [8, 12, 16, 20, 24, 32, 40, 48, 64, 80, 96, 128, 160, 192, 256]
# While the page moves letters are only made in these sizes, so that zooming does not make each of them again and again.
const RASTER_MOVING := [24, 48, 96, 192, 256]
static var moving := false


## The size in which letters are made that are to be `want` pixels high.
static func raster(want: float) -> int:
	for r: int in RASTER_MOVING if moving else RASTER_STEPS:
		if r >= want:
			return r
	return 256


## How many pixels one unit has where this is drawn. Letters are made for exactly that: left to itself the engine multiplies
## their size with a factor that is another one in almost every frame while zooming.
static func density(on: CanvasItem) -> float:
	var vp := on.get_viewport()
	if vp is SubViewport:
		var s := vp as SubViewport
		var k := s.canvas_transform.x.length()
		if s.size_2d_override_stretch and s.size_2d_override.x > 0:
			k *= float(s.size.x) / s.size_2d_override.x
		return maxf(k, 0.05)
	var win := on.get_window()
	return maxf(1.0, win.content_scale_factor if win != null else 1.0)
## How the additions of Markdown are called in saved notes
const SHORT := {"obj": "ob", "src": "sr", "disp": "ds", "in": "in", "qt": "qt", "cb": "cb", "hd": "hd", "code": "cd", "link": "ln", "gap": "gp", "raw": "rw"}
const FONT_PRESETS: Array[Dictionary] = [
	{"id": "", "name": "Default Sans", "preview": "Aa Bb 123", "path": ""},
	{"id": "space_grotesk", "name": "Space Grotesk", "preview": "Aa Bb 123", "path": "res://fonts/SpaceGrotesk.ttf"},
	{"id": "nunito", "name": "Nunito", "preview": "Aa Bb 123", "path": "res://fonts/Nunito.ttf"},
	{"id": "inter", "name": "Inter", "preview": "Aa Bb 123", "path": "res://fonts/Inter.ttf"},
	{"id": "jakarta", "name": "Plus Jakarta Sans", "preview": "Aa Bb 123", "path": "res://fonts/PlusJakartaSans.ttf"},
	{"id": "outfit", "name": "Outfit", "preview": "Aa Bb 123", "path": "res://fonts/Outfit.ttf"},
	{"id": "poppins", "name": "Poppins", "preview": "Aa Bb 123", "path": "res://fonts/Poppins.ttf"},
	{"id": "sora", "name": "Sora", "preview": "Aa Bb 123", "path": "res://fonts/Sora.ttf"},
	{"id": "bricolage", "name": "Bricolage Grotesque", "preview": "Aa Bb 123", "path": "res://fonts/BricolageGrotesque.ttf"},
	{"id": "chakra_petch", "name": "Chakra Petch", "preview": "Aa Bb 123", "path": "res://fonts/ChakraPetch.ttf"},
	{"id": "atkinson", "name": "Atkinson", "preview": "Aa Bb 123", "path": "res://fonts/AtkinsonHyperlegible.ttf"},
	{"id": "lexend", "name": "Lexend", "preview": "Aa Bb 123", "path": "res://fonts/Lexend.ttf"},
	{"id": "quicksand", "name": "Quicksand", "preview": "Aa Bb 123", "path": "res://fonts/Quicksand.ttf"},
	{"id": "fredoka", "name": "Fredoka", "preview": "Aa Bb 123", "path": "res://fonts/Fredoka.ttf"},
	{"id": "lora", "name": "Lora Serif", "preview": "Aa Bb 123", "path": "res://fonts/Lora.ttf"},
	{"id": "literata", "name": "Literata", "preview": "Aa Bb 123", "path": "res://fonts/Literata.ttf"},
	{"id": "fraunces", "name": "Fraunces", "preview": "Aa Bb 123", "path": "res://fonts/Fraunces.ttf"},
	{"id": "ibm_plex_mono", "name": "IBM Plex Mono", "preview": "Aa Bb 123", "path": "res://fonts/IBMPlexMono.ttf"},
	{"id": "jetbrains_mono", "name": "JetBrains Mono", "preview": "Aa Bb 123", "path": "res://fonts/JetBrainsMono.ttf"},
	{"id": "geist_mono", "name": "Geist Mono", "preview": "Aa Bb 123", "path": "res://fonts/GeistMono.ttf"},
	{"id": "courier_prime", "name": "Courier Prime", "preview": "Aa Bb 123", "path": "res://fonts/CourierPrime.ttf"},
	{"id": "patrick_hand", "name": "Patrick Hand", "preview": "Aa Bb 123", "path": "res://fonts/PatrickHand.ttf"},
	{"id": "comic_neue", "name": "Comic Neue", "preview": "Aa Bb 123", "path": "res://fonts/ComicNeue.ttf"},
	{"id": "mali", "name": "Mali", "preview": "Aa Bb 123", "path": "res://fonts/Mali.ttf"},
	{"id": "delius", "name": "Delius", "preview": "Aa Bb 123", "path": "res://fonts/Delius.ttf"},
	{"id": "galmuri7", "name": "Galmuri 7", "preview": "Aa Bb 123", "path": "res://fonts/Galmuri7.ttf"},
	{"id": "monocraft", "name": "Monocraft", "preview": "Aa Bb 123", "path": "res://fonts/Monocraft.ttf"},
	{"id": "departure", "name": "Departure Mono", "preview": "Aa Bb 123", "path": "res://fonts/DepartureMono.otf"},
	{"id": "jersey", "name": "Jersey 10", "preview": "Aa Bb 123", "path": "res://fonts/Jersey10.ttf"},
	{"id": "galmuri11", "name": "Galmuri 11", "preview": "Aa Bb 123", "path": "res://fonts/Galmuri11.ttf"},
	{"id": "galmuri11b", "name": "Galmuri 11 Bold", "preview": "Aa Bb 123", "path": "res://fonts/Galmuri11Bold.ttf"},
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

## Laid out for Markdown and formulas. Older texts keep the line breaks they have always had.
var fine := false
var _decor: Array = []                 # what lies behind the text: [kind, Rect2, color]
# The dictionaries in runs are never changed, only replaced: the steps of Undo share them.
var _ends := PackedInt32Array()        # where each run ends, for the runs in _ends_of
var _ends_of: Array = []
var _laid: Array = []                  # what the lines were laid out for, see _laid_now()

static var _font_cache: Dictionary = {}
static var _bundled_font_files: Dictionary = {}
static var _cached_base_font: Font = null
static var _italic_needs_shear: Dictionary = {}
## How large a drawn pixel is on the screen when the page is drawn with less detail
static var coarse := 1.0


static func clear_static_caches() -> void:
	_font_cache.clear()
	_bundled_font_files.clear()
	_cached_base_font = null
	_italic_needs_shear.clear()
	_word_sizes.clear()
	_tables.clear()
	Latex.forget()


## Fonts that are no longer there, and what comes closest
const GONE := {"vt323": "departure", "geist_pixel": "geist_mono", "galmuri9": "galmuri11", "jersey15": "jersey"}


static func _find_font_preset(f_id: String) -> Dictionary:
	f_id = GONE.get(f_id, f_id)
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
		and _extras_equal(a, b)
	)


static func _extras_equal(a: Dictionary, b: Dictionary) -> bool:
	if a.has("obj") or b.has("obj"):
		return false
	for k: String in Markdown.EXTRAS:
		if a.get(k) != b.get(k):
			return false
	return true


static func _copy_run_with_text(r: Dictionary, t: String) -> Dictionary:
	var c := {
		"text": t,
		"bold": bool(r.get("bold", false)),
		"italic": bool(r.get("italic", false)),
		"underline": bool(r.get("underline", false)),
		"strike": bool(r.get("strike", false)),
		"size": clampf(float(r.get("size", 20.0)), 4.0, 400.0),
		"color": r.get("color", Color.BLACK),
		"font": str(r.get("font", ""))
	}
	if r.size() > (8 if r.has("text") else 7):
		for k: String in Markdown.EXTRAS:
			if r.has(k):
				c[k] = r[k]
		# Only the sign itself stands for the formula, never text next to it.
		if c.has("obj") and t != Markdown.OBJ:
			c.erase("obj")
			c.erase("src")
			c.erase("disp")
	return c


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
	runs = _normal(runs, false)
	_ends.clear()
	var combined := ""
	for r in runs:
		combined += r["text"]
	if runs.is_empty() and not text.is_empty() and combined == "":
		text = ""
	text = combined


# Runs without empty ones and with equal neighbors joined; lists, quotes and the like settled for whole lines.
# going_on: the first one starts in the middle of a line.
func _normal(list: Array, going_on: bool) -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	var any := false
	for r: Dictionary in list:
		var t := str(r.get("text", ""))
		if t.is_empty():
			continue
		if not merged.is_empty() and styles_equal(merged[-1], r):
			merged[-1] = _copy_run_with_text(merged[-1], str(merged[-1]["text"]) + t)
		else:
			merged.append(r if r.size() >= 8 and r.has("text") else _copy_run_with_text(r, t))
		any = any or merged[-1].size() > 8
	if not any:
		return merged
	# List, quote, code block and headline belong to a whole line: its first piece decides.
	fine = true
	var apart: Array[Dictionary] = []
	var at := {}
	var fresh := not going_on
	if going_on:
		for k: String in Markdown.OF_LINE:
			if merged[0].has(k):
				at[k] = merged[0][k]
	for r in merged:
		var t: String = r["text"]
		var i := 0
		while i < t.length():
			var nl := t.find("\n", i)
			if r.size() == 8 and (fresh or at.is_empty()):
				# Plain text, however many lines: nothing to settle.
				at.clear()
				nl = t.length() - 1 if t.ends_with("\n") else -1
			var part := t.substr(i, (nl + 1 if nl >= 0 else t.length()) - i)
			i += part.length()
			if fresh:
				at.clear()
				for k: String in Markdown.OF_LINE:
					if r.has(k):
						at[k] = r[k]
			var same := true
			for k: String in Markdown.OF_LINE:
				if at.has(k) != r.has(k) or at.get(k) != r.get(k):
					same = false
					break
			var c := r
			if not same or part.length() != (r["text"] as String).length():
				c = _copy_run_with_text(r, part)
			if not same:
				for k: String in Markdown.OF_LINE:
					if at.has(k):
						c[k] = at[k]
					else:
						c.erase(k)
			fresh = nl >= 0
			if not apart.is_empty() and styles_equal(apart[-1], c):
				apart[-1] = _copy_run_with_text(apart[-1], str(apart[-1]["text"]) + part)
			else:
				apart.append(c)
	return apart


## The style that text typed at this place gets.
func style_for_typing(at: int) -> Dictionary:
	_ensure_runs_synced()
	if text.is_empty() or not fine:
		return get_style_at(maxi(0, at - 1))
	at = clampi(at, 0, text.length())
	var from := at - 1
	if at == 0 or text[at - 1] == "\n":
		from = at if at < text.length() else at - 1
	var r := _run_at(from)
	var st := make_style(float(r["size"]), r["color"], bool(r["bold"]), bool(r["italic"]), bool(r["underline"]), bool(r["strike"]), str(r.get("font", "")))
	var next := _run_at(at) if at < text.length() else {}
	for k: String in Markdown.OF_LINE:
		if r.has(k) and (from == at or text[from] != "\n"):
			st[k] = r[k]
	if r.has("raw"):
		st["raw"] = r["raw"]
	# Code and links go on only when typing in the middle of them.
	if r.has("code"):
		if next.has("code"):
			st["code"] = true
		else:
			st["font"] = font_id
			st["size"] = float(st["size"]) / 0.92
	if r.has("link"):
		if next.get("link") == r["link"]:
			st["link"] = r["link"]
		else:
			st["underline"] = false
	if text[from] == "\n" and from != at and r.has("hd"):
		st["size"] = font_size
		st["bold"] = false
	if text[from] == "\n" and from != at and r.has("cb"):
		st["font"] = font_id
		st["size"] = font_size
	return st


func _run_at(i: int) -> Dictionary:
	if runs.is_empty():
		return {}
	return runs[_run_index(i)]


# Which run a place is in, the last one behind the end
func _run_index(i: int) -> int:
	if _ends.size() != runs.size() or not is_same(_ends_of, runs):
		_find_ends()
	return mini(_ends.bsearch(i, false), runs.size() - 1)


func _find_ends() -> void:
	_ends.resize(runs.size())
	_ends_of = runs
	var pos := 0
	for k in runs.size():
		pos += (runs[k]["text"] as String).length()
		_ends[k] = pos


## The formula that is being edited: {"at": its place, "box": how it looks with a caret in it}
var open_formula: Dictionary = {}


## The pieces between two places, for copying.
func runs_between(a: int, b: int) -> Array:
	var out: Array = []
	if runs.is_empty() or b <= a:
		return out
	var k := _run_index(maxi(a, 0))
	var pos := _ends[k - 1] if k > 0 else 0
	while k < runs.size() and pos < b:
		var r := runs[k]
		var t: String = r["text"]
		var x := maxi(a - pos, 0)
		var y := mini(b - pos, t.length())
		if y > x:
			out.append(_copy_run_with_text(r, t.substr(x, y - x)))
		pos += t.length()
		k += 1
	return out


## All runs as they are now, to come back to with go_back_to(). Costs next to nothing.
func state() -> Array[Dictionary]:
	_ensure_runs_synced()
	return runs.duplicate()


## The text becomes what it was. Only what is different is laid out again.
func go_back_to(was: Array) -> void:
	_ensure_runs_synced()
	var a := 0
	var from := 0
	while a < runs.size() and a < was.size() and is_same(runs[a], was[a]):
		from += (runs[a]["text"] as String).length()
		a += 1
	var x := runs.size()
	var y := was.size()
	var to := text.length()
	while x > a and y > a and is_same(runs[x - 1], was[y - 1]):
		x -= 1
		y -= 1
		to -= (runs[x]["text"] as String).length()
	if a == x and a == y:
		if _laid != _laid_now():
			recalculate_size()
		return
	_splice(from, to, was.slice(a, y))


# Puts pieces of text in place of a part of it. Runs, lines and their layout change only where they have to.
func _splice(a: int, b: int, pieces: Array) -> void:
	_ensure_runs_synced()
	var ins := ""
	for p: Dictionary in pieces:
		ins += p["text"]
	var n := text.length()
	var before := text
	# The lines that are touched, and one more run on both sides, which may now be the same as its neighbor
	var from := before.rfind("\n", a - 1) + 1 if a > 0 else 0
	var nl := before.find("\n", b)
	var to := nl + 1 if nl >= 0 else n
	if runs.is_empty() or n == 0:
		var all: Array[Dictionary] = []
		for p: Dictionary in pieces:
			if p["text"] != "":
				all.append(p)
		runs = all
		normalize_runs()
		recalculate_size()
		return
	var i0 := _run_index(maxi(from - 1, 0))
	var i1 := _run_index(mini(to, n - 1))
	var pos := _ends[i0 - 1] if i0 > 0 else 0
	var first_at := pos
	var mid: Array[Dictionary] = []
	for k in range(i0, i1 + 1):
		var t: String = runs[k]["text"]
		if pos + t.length() <= a:
			mid.append(runs[k])
		elif pos < a:
			mid.append(_copy_run_with_text(runs[k], t.left(a - pos)))
		pos += t.length()
	for p: Dictionary in pieces:
		if p["text"] != "":
			mid.append(p if p.size() >= 8 and not p.has("char_start") else _copy_run_with_text(p, p["text"]))
	pos = first_at
	for k in range(i0, i1 + 1):
		var t: String = runs[k]["text"]
		if pos >= b:
			mid.append(runs[k])
		elif pos + t.length() > b:
			mid.append(_copy_run_with_text(runs[k], t.substr(b - pos)))
		pos += t.length()
	var was_fine := fine
	mid = _normal(mid, i0 > 0 and before[_ends[i0 - 1] - 1] != "\n")
	var all: Array[Dictionary] = runs.slice(0, i0)
	all.append_array(mid)
	all.append_array(runs.slice(i1 + 1))
	runs = all
	text = before.left(a) + ins + before.substr(b)
	_ends.clear()
	if was_fine != fine or layout_lines.is_empty() or _laid != _laid_now() or text == "":
		recalculate_size()
	else:
		_lay_again(a, b, ins.length() - (b - a), not _has_break(ins) and not _has_break(before.substr(a, b - a)))


# A tab may belong to the sign of a list: then the whole line stands differently.
static func _has_break(t: String) -> bool:
	return "\n" in t or "\t" in t


# What the layout of all lines depends on
func _laid_now() -> Array:
	return [font_size, max_width, fine, color, font_id, ThemeDB.fallback_font]


## Lays out everything, unless that is done already.
func lay_all() -> void:
	if layout_lines.is_empty() or _laid != _laid_now():
		recalculate_size()


## The line around this place looks different now, for example because its formula is being edited.
func lay_line(at: int) -> void:
	if layout_lines.is_empty() or _laid != _laid_now():
		recalculate_size()
		return
	at = clampi(at, 0, text.length())
	_lay_again(at, mini(at + 1, text.length()), 0, text.substr(at, 1) != "\n")


# What the line after this one needs to know of it
static func _sign_of(l: Dictionary) -> int:
	return (1 if l.get("cb", false) else 0) + (2 if l.has("gap") else 0) + (4 if l.has("mid") else 0)


var _until: Array = []                 # while laying out again: [place behind the change, letters more, old lines, first, last]
var _met := -1                         # the old line from which on everything is as it was


# A new line starts here. Did one of the old ones start at the same letter?
func _same_from(start: int) -> bool:
	if _until.is_empty() or start < _until[0] or not text[start - 1] in " \t":
		return false
	var old: Array = _until[2]
	var i := _first_line_from(old, start - int(_until[1]))
	if i >= _until[3] and i < _until[4] and int(old[i]["char_start"]) == start - int(_until[1]):
		_met = i
		return true
	return false


# The letters from a to b (as the places were) have changed, and it are `more` now. Lays out what that touches.
# All that comes after only moves.
func _lay_again(a: int, b: int, more: int, one_line: bool) -> void:
	var old := layout_lines
	var base_font := ThemeDB.fallback_font
	var from := text.rfind("\n", a - 1) + 1 if a > 0 else 0
	var end := text.find("\n", b + more)
	if end < 0:
		end = text.length()
	var to := end - more                 # where that line ended before
	var i0 := _first_line_from(old, from)
	var i1 := i0
	while i1 < old.size() and int(old[i1]["char_start"]) <= to:
		i1 += 1
	if i1 == i0 or int(old[i0]["char_start"]) != from or not old[i0].has("top") or not old[i1 - 1].has("bot"):
		recalculate_size()
		return
	var y := 0.0
	_met = -1
	# In a long paragraph only the lines around the change, until one starts where it did before.
	if max_width > 0.0 and i1 - i0 > 6 and one_line:
		var word := maxi(maxi(text.rfind(" ", a - 1) if a > 0 else 0, text.rfind("\t", a - 1) if a > 0 else 0), from)
		var k0 := i0
		while k0 + 1 < i1 and int(old[k0 + 1]["char_start"]) <= word:
			k0 += 1
		k0 = maxi(k0 - 1, i0)
		while k0 > i0 and not text[int(old[k0]["char_start"]) - 1] in " \t":
			k0 -= 1                      # not in the middle of a word that is longer than a line
		var k1 := k0
		while k1 + 1 < i1 and int(old[k1 + 1]["char_start"]) <= b:
			k1 += 1
		if k0 > i0:
			var c0 := int(old[k0]["char_start"])
			var c1 := int(old[k1 + 5]["char_start"]) + more if k1 + 5 < i1 else end
			layout_lines = old.slice(0, k0)
			y = float(old[k0]["top"])
			_until = [b + more, more, old, k0 + 1, i1]
			if fine:
				y = _fine_line(_pieces(c0, c1), {}, c0, c1, y, base_font, _run_at(from))
			else:
				y = _plain_line(_pieces(c0, c1), c0, c1, y, base_font)
			_until = []
			if _met >= 0:
				_move_rest(old, _met, y - float(old[_met]["top"]), more)
				return
			if c1 == end:
				_move_rest(old, i1, y - float(old[i1 - 1]["bot"]), more)
				return
	layout_lines = old.slice(0, i0)
	y = float(old[i0]["top"])
	var at := from
	while true:
		var nl := text.find("\n", at)
		var e := nl if nl >= 0 else text.length()
		y = _lay_line(_pieces(at, e), at, e, y, base_font)
		at = e + 1
		if at <= end:
			continue
		if i1 >= old.size() or _sign_of(layout_lines[-1]) == _sign_of(old[i1 - 1]):
			break
		# The next line stands differently after this one.
		end = text.find("\n", at)
		if end < 0:
			end = text.length()
		while i1 < old.size() and int(old[i1]["char_start"]) + more <= end:
			i1 += 1
	_move_rest(old, i1, y - float(old[i1 - 1]["bot"]), more)


func _move_rest(old: Array[Dictionary], from: int, dy: float, more: int) -> void:
	if more != 0 or dy != 0.0:
		for i in range(from, old.size()):
			var l := old[i]
			if dy != 0.0:
				l["y"] += dy
				l["top"] += dy
				l["bot"] += dy
			if more != 0:
				l["char_start"] += more
				l["char_end"] += more
				for s: Dictionary in l["segments"]:
					s["char_start"] += more
					s["char_end"] += more
	layout_lines.append_array(old.slice(from))
	_measure_all()


static func _first_line_from(lines: Array, from: int) -> int:
	var a := 0
	var b := lines.size()
	while a < b:
		var m := (a + b) / 2
		if int(lines[m]["char_start"]) < from:
			a = m + 1
		else:
			b = m
	return a


# The runs of one line of the text, without its line break
func _pieces(from: int, to: int) -> Array:
	var out: Array = []
	if to <= from or runs.is_empty():
		return out
	var k := _run_index(from)
	var pos := _ends[k - 1] if k > 0 else 0
	while k < runs.size() and pos < to:
		var t: String = runs[k]["text"]
		var x := maxi(from - pos, 0)
		var y := mini(to - pos, t.length())
		if y > x:
			var p := _copy_run_with_text(runs[k], t.substr(x, y - x))
			p["char_start"] = pos + x
			p["char_end"] = pos + y
			out.append(p)
		pos += t.length()
		k += 1
	return out


# How large all lines together are
func _measure_all() -> void:
	_laid = _laid_now()
	_decor.clear()
	var wide := 0.0
	if max_width <= 0.0:
		for l in layout_lines:
			wide = maxf(wide, float(l["width"]) + (font_size * 0.4 if fine and l.has("cb") and not l["segments"].is_empty() else 0.0))
	var final_w := max_width if max_width > 0.0 else maxf(wide, font_size * 0.5)
	size = Vector2(final_w, maxf(float(layout_lines[-1]["bot"]), font_size * 1.1))
	if fine:
		_finish_fine()


## The text for searching and titles: formulas as their source instead of a single sign.
func readable(a: int, b: int) -> String:
	if not fine or not Markdown.OBJ in text:
		return text.substr(a, b - a)
	return Markdown.source(runs_between(a, b), true)


## From where to where the line around this place goes, without the line break.
func line_around(at: int) -> Vector2i:
	var a := text.rfind("\n", at - 1) + 1 if at > 0 else 0
	var b := text.find("\n", at)
	return Vector2i(a, b if b >= 0 else text.length())


## Changes a whole line: what it is (list, quote, headline ...) and the look of its text.
func set_line(at: int, change: Dictionary) -> void:
	var l := line_around(at)
	var end := mini(l.y + 1, text.length())
	var got := runs_between(l.x, end)
	for r: Dictionary in got:
		for k: String in change:
			if change[k] == null:
				r.erase(k)
			else:
				r[k] = change[k]
	replace_with_runs(l.x, end, got)


## Puts styled pieces in place of a part of the text.
func replace_with_runs(a: int, b: int, pieces: Array) -> void:
	_splice(clampi(a, 0, text.length()), clampi(b, a, text.length()), pieces)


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

	# The sizes of headlines keep their distance when the whole text gets another size.
	var grow := 0.0
	if s_idx == 0 and e_idx >= text.length():
		if fine and patch.has("size"):
			grow = clampf(float(patch["size"]), 4.0, 400.0) / maxf(font_size, 1.0)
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
				if patch[k] == null:
					if k == "hd" and mid.has("hd") or k == "code" and mid.has("code") or k == "cb" and mid.has("cb"):
						mid["size"] = font_size
					mid.erase(k)
				elif k == "size" and grow > 0.0:
					mid[k] = float(mid[k]) * grow
				elif k != "font" or patch.has("code") or not (mid.has("code") or mid.has("cb")):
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
	var a := clampi(mini(start_idx, end_idx), 0, text.length())
	var b := clampi(maxi(start_idx, end_idx), 0, text.length())
	_splice(a, b, [_copy_run_with_text(insert_style, insert_str)] if insert_str != "" else [])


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
	_decor.clear()
	var base_font := font if font != null else ThemeDB.fallback_font
	if base_font == null:
		var empty_line := _finalize_visual_line([], 0.0, 0, text.length(), null)
		layout_lines.append(empty_line)
		size = Vector2(maxf(font_size * 0.5, max_width), empty_line["height"])
		return

	_ends.clear()
	var y := 0.0
	var at := 0
	while true:
		var nl := text.find("\n", at)
		var end := nl if nl >= 0 else text.length()
		y = _lay_line(_pieces(at, end), at, end, y, base_font)
		if nl < 0:
			break
		at = nl + 1
	_measure_all()


# Lays out one line of the text, which may become several on the page. Returns where the next one starts.
func _lay_line(pieces: Array, from: int, to: int, y: float, base_font: Font) -> float:
	var k := layout_lines.size()
	var next := 0.0
	if fine:
		next = _fine_line(pieces, _run_at(to) if to < text.length() and pieces.is_empty() else {}, from, to, y, base_font)
	else:
		next = _plain_line(pieces, from, to, y, base_font)
	layout_lines[k]["top"] = y
	layout_lines[-1]["bot"] = next
	return next


func _plain_line(line_runs: Array, l_start: int, l_end: int, y_cursor: float, base_font: Font) -> float:
	if line_runs.is_empty():
		var vline := _finalize_visual_line([], y_cursor, l_start, l_end, base_font)
		layout_lines.append(vline)
		return y_cursor + float(vline["height"])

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
				var w := _wide(f, tok_str) * s_scale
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
		if max_width > 0.0 and not cur_segs.is_empty() and cur_segs[-1].has("rough") and cur_w + tw > max_width - font_size * (0.5 + 0.06 * int(cur_segs[-1]["rough"])):
			cur_w += _exactly(cur_segs[-1])
		if max_width > 0.0 and not cur_segs.is_empty() and cur_w + tw > max_width:
			for g in cur_segs:
				_exactly(g)
			var v_end: int = cur_segs[-1]["char_end"]
			var vline := _finalize_visual_line(cur_segs, y_cursor, v_start, v_end, base_font)
			vline["top"] = y_cursor
			layout_lines.append(vline)
			y_cursor += float(vline["height"])
			vline["bot"] = y_cursor
			cur_segs = []
			cur_w = 0.0
			v_start = int(tok["char_start"])
			if _same_from(v_start):
				return y_cursor
		# Merge adjacent segments on same visual line if style matches
		if not cur_segs.is_empty() and styles_equal(cur_segs[-1], tok) and int(cur_segs[-1]["char_end"]) == int(tok["char_start"]):
			var prev_seg := cur_segs[-1]
			prev_seg["text"] = str(prev_seg["text"]) + str(tok["text"])
			prev_seg["char_end"] = tok["char_end"]
			# Words measured one by one add up to nearly the same. Exactly only when the edge comes near.
			prev_seg["width"] = float(prev_seg["width"]) + tw
			prev_seg["rough"] = int(prev_seg.get("rough", 0)) + 1
			cur_w += tw
		else:
			cur_segs.append(tok)
			cur_w += tw

	for g in cur_segs:
		_exactly(g)
	var last_vline := _finalize_visual_line(cur_segs, y_cursor, v_start, l_end, base_font)
	last_vline["top"] = y_cursor
	layout_lines.append(last_vline)
	y_cursor += float(last_vline["height"])
	last_vline["bot"] = y_cursor
	return y_cursor


# The real width of a piece whose words were only added up. Returns how much that is more.
func _exactly(g: Dictionary) -> float:
	if not g.has("rough"):
		return 0.0
	g.erase("rough")
	var f := get_styled_font(bool(g["bold"]), bool(g["italic"]), str(g.get("font", "")))
	var w := f.get_string_size(g["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * float(g["size"]) / float(MEASURE_FONT_SIZE)
	var more := w - float(g["width"])
	g["width"] = w
	return more


# ---------------------------------------------------------------- Markdown and formulas

# Lays out one line of the text, which may become several on the page. Returns where the next one starts.
# going_on: the first piece of the line, when only its later part is laid out.
func _fine_line(pieces: Array, blank: Dictionary, from: int, to: int, y: float, base_font: Font, going_on := {}) -> float:
	var first: Dictionary = going_on if not going_on.is_empty() else (pieces[0] if not pieces.is_empty() else blank)
	var em := font_size
	var quote := float(int(first.get("qt", 0))) * em
	var code: bool = first.get("cb", false)
	var left := quote + float(first.get("in", 0.0)) * em + (0.6 * em if code else 0.0)
	var room := INF
	if max_width > 0.0:
		room = maxf(max_width - left - (0.4 * em if code else 0.0), em * 2.0)

	# Space around blocks
	var after: Dictionary = layout_lines[-1] if not layout_lines.is_empty() else {}
	if not going_on.is_empty():
		pass
	elif not after.is_empty():
		if code != bool(after.get("cb", false)):
			y += em * 0.45
		elif int(first.get("hd", 0)) > 0 and not after.get("gap", false):
			y += float(first["size"]) * 0.35
	elif code:
		y += em * 0.3

	if pieces.is_empty():
		var line := _finalize_visual_line([], y, from, to, base_font)
		line["x0"] = left
		if blank.has("gap"):
			line["gap"] = true
			for k: String in ["height", "ascent", "descent"]:
				line[k] = float(line[k]) * float(blank["gap"]) * (0.25 if after.has("mid") else 1.0)
		_mark(line, first, left)
		layout_lines.append(line)
		return y + float(line["height"])

	# What stays together: everything up to the next space, with formulas in between.
	var groups: Array = []
	var open := false
	var tabbed := not first.has("in") or not going_on.is_empty()
	for r: Dictionary in pieces:
		var t: String = r["text"]
		if r.has("obj"):
			var o := _object(r, room)
			if not open:
				groups.append([])
			groups[-1].append(o)
			open = true
			if r["obj"] == "check":
				open = false
			continue
		var f := get_styled_font(bool(r["bold"]), bool(r["italic"]), str(r["font"]))
		var k := float(r["size"]) / MEASURE_FONT_SIZE
		var i := 0
		while i < t.length():
			var a := i
			if t[i] == "\t" and not tabbed:
				tabbed = true
				var tab := _piece(r, "\t", int(r["char_start"]) + i, f, k)
				tab["tab"] = true
				tab["width"] = 0.0
				groups.append([tab])
				open = false
				i += 1
				continue
			if t[i] == "\t":
				# A tab ends at the next stop. How wide that is shows where it is put.
				var stop := _piece(r, "\t", int(r["char_start"]) + i, f, k)
				stop["tab"] = true
				stop["stop"] = true
				stop["width"] = 0.0
				groups.append([stop])
				open = false
				i += 1
				continue
			while i < t.length() and t[i] != " " and t[i] != "\t":
				i += 1
			while i < t.length() and t[i] == " ":
				i += 1
			if not open:
				groups.append([])
			groups[-1].append(_piece(r, t.substr(a, i - a), int(r["char_start"]) + a, f, k))
			open = not t[i - 1] in " \t"

	var segs: Array[Dictionary] = []
	var w := 0.0
	var start := from
	var x0 := left
	# The sign of a list stands in front of the text.
	var n := 0
	if first.has("in") and going_on.is_empty():
		for g in groups.size():
			if groups[g][0].has("tab"):
				var mark := 0.0
				for h in g:
					for p: Dictionary in groups[h]:
						mark += float(p["width"])
				var gap := 0.5 * em
				x0 = maxf(quote, left - gap - mark)
				var x := x0
				for h in g:
					for p: Dictionary in groups[h]:
						p["x"] = x
						x += float(p["width"])
						segs.append(p)
				var tab: Dictionary = groups[g][0]
				tab["x"] = x
				tab["width"] = maxf(left - x, 0.25 * em)
				segs.append(tab)
				w = x + float(tab["width"]) - left
				n = g + 1
				break
	var hung := segs.size()
	while n < groups.size():
		var g: Array = groups[n]
		n += 1
		if g[0].has("stop"):
			var step := TAB * em
			g[0]["width"] = (floorf(w / step + 0.01) + 1.0) * step - w
			if w + float(g[0]["width"]) > room and segs.size() > hung:
				g[0]["width"] = maxf(room - w, 0.0)
		var full := 0.0
		for p: Dictionary in g:
			full += float(p["width"])
		var ink := full - _tail(g[-1])
		if w + ink > room and segs.size() > hung:
			y = _fine_done(segs, first, x0, y, start, int(segs[-1]["char_end"]), base_font)
			segs = []
			hung = 0
			w = 0.0
			x0 = left
			start = int(g[0]["char_start"])
			if _same_from(start):
				return y
		if ink > room:
			# Longer than a whole line: break wherever it has to be.
			for p: Dictionary in g:
				if p.has("obj"):
					if w + float(p["width"]) > room and segs.size() > hung:
						y = _fine_done(segs, first, x0, y, start, int(segs[-1]["char_end"]), base_font)
						segs = []
						hung = 0
						w = 0.0
						x0 = left
						start = int(p["char_start"])
						if _same_from(start):
							return y
					_put(segs, p, left + w)
					w = _right(segs, left)
					continue
				var t: String = p["text"]
				var f := get_styled_font(bool(p["bold"]), bool(p["italic"]), str(p["font"]))
				var k := float(p["size"]) / MEASURE_FONT_SIZE
				var a := 0
				while a < t.length():
					var b := a + 1
					while b < t.length() and w + f.get_string_size(t.substr(a, b + 1 - a), HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * k <= room:
						b += 1
					var q := _piece(p, t.substr(a, b - a), int(p["char_start"]) + a, f, k)
					if w > 0.0 and w + float(q["width"]) > room and segs.size() > hung:
						y = _fine_done(segs, first, x0, y, start, int(segs[-1]["char_end"]), base_font)
						segs = []
						hung = 0
						w = 0.0
						x0 = left
						start = int(q["char_start"])
						if _same_from(start):
							return y
						continue
					_put(segs, q, left + w)
					w = _right(segs, left)
					a = b
			continue
		for p: Dictionary in g:
			_put(segs, p, left + w)
			w = _right(segs, left)
	return _fine_done(segs, first, x0, y, start, to, base_font)


const TAB := 2.0                       # how far apart the stops of tabs are, in heights of a letter
static var _word_sizes := {}             # font: {word: width}


static func _wide(f: Font, t: String) -> float:
	if t.length() > 40:
		return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x
	var known: Dictionary = _word_sizes.get_or_add(f, {})
	if known.has(t):
		return known[t]
	if known.size() > 20000:
		known.clear()
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x
	known[t] = w
	return w


func _piece(r: Dictionary, t: String, at: int, f: Font, k: float) -> Dictionary:
	var p := _copy_run_with_text(r, t)
	p["width"] = _wide(f, t) * k
	p["ascent"] = f.get_ascent(MEASURE_FONT_SIZE) * k
	p["descent"] = f.get_descent(MEASURE_FONT_SIZE) * k
	p["char_start"] = at
	p["char_end"] = at + t.length()
	return p


# How wide the spaces at the end are; they may stand over the edge.
func _tail(p: Dictionary) -> float:
	if p.has("stop"):
		return float(p["width"])
	var t: String = p["text"]
	var bare := t.rstrip(" \t")
	if bare.length() == t.length() or p.has("obj"):
		return 0.0
	var f := get_styled_font(bool(p["bold"]), bool(p["italic"]), str(p["font"]))
	return _wide(f, t.right(t.length() - bare.length())) * float(p["size"]) / MEASURE_FONT_SIZE


func _right(segs: Array[Dictionary], left: float) -> float:
	return float(segs[-1]["x"]) + float(segs[-1]["width"]) - left


func _put(segs: Array[Dictionary], p: Dictionary, x: float) -> void:
	if not segs.is_empty() and not segs[-1].has("tab") and not segs[-1].has("obj") and not p.has("obj") and not p.has("tab") and styles_equal(segs[-1], p):
		var l := segs[-1]
		l["text"] = str(l["text"]) + str(p["text"])
		l["char_end"] = p["char_end"]
		l["width"] = float(l["width"]) + float(p["width"])
		l["grown"] = true
		return
	p["x"] = x
	segs.append(p)


func _fine_done(segs: Array[Dictionary], first: Dictionary, x0: float, y: float, a: int, b: int, base_font: Font) -> float:
	var xs: Array[float] = []
	var off := 0.0
	for s in segs:
		xs.append(float(s["x"]) + off)
		if s.has("stop"):
			# It ends where it did, whatever the words before it turned out to measure.
			s["width"] = maxf(0.0, float(s["width"]) - off)
			off = 0.0
		if s.has("grown"):
			# Words measured one by one add up to nearly, but not quite the same.
			var f := get_styled_font(bool(s["bold"]), bool(s["italic"]), str(s["font"]))
			var w := f.get_string_size(s["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * float(s["size"]) / MEASURE_FONT_SIZE
			off += w - float(s["width"])
			s["width"] = w
	var line := _finalize_visual_line(segs, y, a, b, base_font)
	line["top"] = y
	var right := x0
	for i in segs.size():
		segs[i]["x"] = xs[i]
		right = maxf(right, xs[i] + float(segs[i]["width"]) - (_tail(segs[i]) if i == segs.size() - 1 else 0.0))
	line["width"] = right
	line["x0"] = x0
	if segs.size() == 1 and segs[0].get("disp", false) and segs[0].get("obj", "") == "math":
		line["mid"] = true
		var room := font_size * 0.42
		var before := 0.0 if not layout_lines.is_empty() and layout_lines[-1].has("gap") else room
		line["y"] = y + before
		y += room + before
	elif float(line["height"]) > font_size * 1.6 and not first.has("hd"):
		line["y"] = y + font_size * 0.08
		y += font_size * 0.16
	_mark(line, first, x0)
	for g in segs:
		if g.has("code") or g.has("raw") or g.get("obj", "") == "hr":
			line["dec"] = true
			break
	layout_lines.append(line)
	line["bot"] = y + float(line["height"])
	return line["bot"]


func _mark(line: Dictionary, first: Dictionary, x0: float) -> void:
	line["qt"] = int(first.get("qt", 0))
	if first.get("cb", false):
		line["cb"] = true
		line["left"] = x0 - 0.6 * font_size
	line["ink"] = first.get("color", color)


# Everything that needs to know how wide the whole text is.
func _finish_fine() -> void:
	var em := font_size
	var last: Dictionary = {}
	for l in layout_lines:
		if l["qt"] == 0 and not l.has("dec") and not l.has("cb") and not l.has("mid"):
			last = l
			continue
		var top := float(l["y"])
		var bottom := top + float(l["height"])
		var ink: Color = l["ink"]
		for s: Dictionary in l["segments"]:
			if s.get("obj", "") == "hr":
				s["width"] = maxf(size.x - float(s["x"]), em * 2.0)
			if s.has("code") or s.has("raw"):
				_decor.append(["code", Rect2(float(s["x"]) - em * 0.12, top + (float(l["ascent"]) - float(s["ascent"])) , float(s["width"]) + em * 0.24, float(s["ascent"]) + float(s["descent"])), ink])
		if l.has("mid"):
			var s: Dictionary = l["segments"][0]
			var from := float(l["x0"])
			s["x"] = from + maxf(0.0, (size.x - from - float(s["width"])) * 0.5)
		if l.has("cb"):
			var box := Rect2(float(l["left"]), top, maxf(em, size.x - float(l["left"])), bottom - top)
			if last.has("cb") and not _decor.is_empty() and _decor[-1][0] == "block":
				_decor[-1][1] = (_decor[-1][1] as Rect2).merge(box)
			else:
				_decor.append(["block", box, ink])
		for q in int(l["qt"]):
			var bar := Rect2((q + 0.22) * em, top, em * 0.14, bottom - top)
			var joined := false
			for d: Array in _decor:
				if d[0] == "quote" and is_equal_approx((d[1] as Rect2).position.x, bar.position.x) and (d[1] as Rect2).end.y > top - em * 0.9 and int(last.get("qt", 0)) > q:
					d[1] = (d[1] as Rect2).merge(bar)
					joined = true
			if not joined:
				_decor.append(["quote", bar, ink])
		last = l
	for d: Array in _decor:
		if d[0] == "block":
			d[1] = (d[1] as Rect2).grow_individual(0.0, em * 0.25, 0.0, em * 0.25)
			size.y = maxf(size.y, (d[1] as Rect2).end.y)


# A formula, table, line or check box as something that takes its place in a line.
func _object(r: Dictionary, room: float) -> Dictionary:
	var p := _copy_run_with_text(r, Markdown.OBJ)
	p["char_start"] = r["char_start"]
	p["char_end"] = int(r["char_start"]) + 1
	var em := float(r["size"])
	match str(r["obj"]):
		"math":
			var b: RefCounted = Latex.box(str(r["src"]), bool(r.get("disp", false)))
			if open_formula.get("at", -1) == int(r["char_start"]):
				b = open_formula["box"]
			var k: float = em * Latex.LARGER
			if b.w * k > room:
				k = room / b.w
			p["box"] = b
			p["em"] = k
			p["width"] = maxf(b.w * k, em * 0.1)
			p["ascent"] = maxf(b.h * k, em * 0.3)
			p["descent"] = maxf(b.d * k, 0.0)
		"table":
			var t := _table(str(r["src"]), r, room)
			p["table"] = t
			p["width"] = t["w"]
			p["ascent"] = float(t["h"]) + em * 0.2
			p["descent"] = em * 0.2
		"hr":
			p["width"] = minf(room, em * 4.0)
			p["ascent"] = em * 0.6
			p["descent"] = em * 0.6
		_:
			p["width"] = em * 0.86
			p["ascent"] = em * 0.9
			p["descent"] = em * 0.2
	return p


static var _tables := {}


## Where the parts of a table go. Its cells are texts of their own.
static func _table(src: String, st: Dictionary, room: float) -> Dictionary:
	var em := float(st["size"])
	var key := [src, em, st["color"], st["font"], snappedf(room, 0.1)]
	if _tables.has(key):
		return _tables[key]
	if _tables.size() > 200:
		_tables.clear()
	var rows: Array = []
	for l in src.split("\n"):
		rows.append(_cells(l))
	var sides: Array = rows[1] if rows.size() > 1 else []
	if rows.size() > 1:
		rows.remove_at(1)
	var cols: int = rows[0].size()
	var pad := Vector2(em * 0.5, em * 0.28)
	var notes: Array = []
	var natural: Array[float] = []
	natural.resize(cols)
	for y in rows.size():
		notes.append([])
		for x in cols:
			var style := make_style(em, st["color"], y == 0, false, false, false, str(st["font"]))
			var t := NoteText.new()
			t.font_size = em
			t.color = st["color"]
			t.fine = true
			t.set_runs(Markdown.inline(rows[y][x] if x < rows[y].size() else "", style))
			notes[y].append(t)
			natural[x] = maxf(natural[x], t.size.x if t.text != "" else em)
	# Wide columns give way first.
	var free := room - pad.x * 2.0 * cols
	var sum := 0.0
	for w in natural:
		sum += w
	if sum > free:
		var left := cols
		var rest := maxf(free, em * 2.0 * cols)
		var set_w := {}
		while left > 0:
			var share := rest / left
			var hit := false
			for x in cols:
				if not set_w.has(x) and natural[x] <= share:
					set_w[x] = true
					rest -= natural[x]
					left -= 1
					hit = true
					break
			if not hit:
				for x in cols:
					if not set_w.has(x):
						natural[x] = share
				break
	var tw := 0.0
	for w in natural:
		tw += w + pad.x * 2.0
	var out := {"cells": [], "ys": [0.0], "xs": [0.0], "w": tw, "pad": pad, "line": em * 0.045}
	for w in natural:
		out["xs"].append(float(out["xs"][-1]) + w + pad.x * 2.0)
	var top := 0.0
	for y in rows.size():
		var high := em * 1.2
		for x in cols:
			var t: NoteText = notes[y][x]
			if t.size.x > natural[x] + 0.01:
				t.max_width = natural[x]
				t.recalculate_size()
			high = maxf(high, t.size.y)
		for x in cols:
			var t: NoteText = notes[y][x]
			var side: String = str(sides[x]).strip_edges() if x < sides.size() else ""
			var spare := natural[x] - minf(natural[x], t._ink_width())
			var dx := 0.0
			if side.ends_with(":"):
				dx = spare * (0.5 if side.begins_with(":") else 1.0)
			out["cells"].append([t, Vector2(float(out["xs"][x]) + pad.x + dx, top + pad.y + (high - t.size.y) * 0.5)])
		top += high + pad.y * 2.0
		out["ys"].append(top)
	out["h"] = top
	_tables[key] = out
	return out


func _ink_width() -> float:
	var w := 0.0
	for l in layout_lines:
		w = maxf(w, float(l["width"]))
	return w


static func _cells(l: String) -> Array:
	l = l.strip_edges().trim_prefix("|")
	if l.ends_with("|") and not l.ends_with("\\|"):
		l = l.left(-1)
	var out: Array = []
	var cur := ""
	var i := 0
	var code := false
	while i < l.length():
		var ch := l[i]
		if ch == "\\" and i + 1 < l.length():
			cur += "|" if l[i + 1] == "|" else ch + l[i + 1]
			i += 2
			continue
		if ch == "`":
			code = not code
		if ch == "$" and not code:
			var e := Markdown.formula_end(l, i)
			if e > 0:
				cur += l.substr(i, e - i + 1)
				i = e + 1
				continue
		if ch == "|" and not code:
			out.append(cur.strip_edges())
			cur = ""
		else:
			cur += ch
		i += 1
	out.append(cur.strip_edges())
	return out


func _draw_decor(on: CanvasItem, xform: Transform2D, at: Vector2, dark: bool) -> void:
	on.draw_set_transform_matrix(xform)
	for d: Array in _decor:
		var c: Color = d[2]
		if dark:
			c = InkCanvas.dark_adapt_color(c)
		on.draw_rect(Rect2((d[1] as Rect2).position + at, (d[1] as Rect2).size), Color(c, c.a * (0.35 if d[0] == "quote" else 0.08)))


func _draw_object(on: CanvasItem, xform: Transform2D, at: Vector2, px: float, seg: Dictionary, col: Color, dark: bool, letters := 0.0) -> void:
	var em := float(seg["size"])
	match str(seg["obj"]):
		"math":
			Latex.draw(on, xform * Transform2D.IDENTITY.translated(at), seg["box"], float(seg["em"]), px, col, InkCanvas.dark_adapt_color if dark else Callable(), letters)
		"hr":
			on.draw_set_transform_matrix(xform)
			var th := maxf(1.1 * coarse / px, em * 0.05)
			on.draw_rect(Rect2(at.x, at.y - th * 0.5, float(seg["width"]), th), Color(col, col.a * 0.4))
		"check":
			on.draw_set_transform_matrix(xform)
			var b := Rect2(at.x + em * 0.02, at.y - em * 0.72, em * 0.78, em * 0.78)
			var th := maxf(1.1 * coarse / px, em * 0.07)
			if seg["src"] == "x":
				on.draw_rect(b, Color(col, col.a * 0.14))
				on.draw_polyline(PackedVector2Array([b.position + b.size * Vector2(0.2, 0.52), b.position + b.size * Vector2(0.42, 0.74), b.position + b.size * Vector2(0.82, 0.24)]), col, em * 0.1, true)
			on.draw_rect(b, Color(col, col.a * 0.7), false, th)
		"table":
			var t: Dictionary = seg["table"]
			var o := at - Vector2(0.0, float(t["h"]))
			on.draw_set_transform_matrix(xform)
			var th := maxf(1.1 * coarse / px, float(t["line"]))
			var ys: Array = t["ys"]
			var w := float(t["w"])
			on.draw_rect(Rect2(o, Vector2(w, float(ys[1]))), Color(col, col.a * 0.07))
			for y: float in ys:
				on.draw_rect(Rect2(o.x, o.y + y - th * 0.5, w, th), Color(col, col.a * 0.3))
			for x: float in t["xs"]:
				on.draw_rect(Rect2(o.x + x - th * 0.5, o.y, th, float(t["h"])), Color(col, col.a * 0.3))
			for c: Array in t["cells"]:
				var n: NoteText = c[0]
				n.draw_rich(on, xform, o + (c[1] as Vector2), px, xform, dark, Rect2(), letters)


## seen: the part of the text that is on the screen, measured from its upper left corner. Lines outside of it are left out.
func draw_rich(canvas_item: CanvasItem, base_xform: Transform2D, world_origin_offset: Vector2, eff_scale: float, restore_xform: Transform2D, dark_mode: bool = false, seen := Rect2(), sharp := 0.0) -> void:
	if layout_lines.is_empty():
		recalculate_size()
	if text.is_empty():
		return

	# sharp: pixels per unit of the text where it is drawn. eff_scale: on the screen, for how thin lines may get.
	var safe_scale := maxf(0.05, eff_scale)
	var letters := maxf(0.05, sharp) if sharp > 0.0 else safe_scale
	if not _decor.is_empty():
		_draw_decor(canvas_item, base_xform, world_origin_offset, dark_mode)
	var from := 0
	if seen.has_area():
		# A little more, for accents and tall formulas
		var top := seen.position.y - font_size
		var b := layout_lines.size()
		while from < b:
			var m := (from + b) / 2
			if float(layout_lines[m]["y"]) + float(layout_lines[m]["height"]) < top:
				from = m + 1
			else:
				b = m
	for n in range(from, layout_lines.size()):
		var vline := layout_lines[n]
		if seen.has_area() and float(vline["y"]) > seen.end.y + font_size:
			break
		var baseline_y := world_origin_offset.y + float(vline["y"]) + float(vline["ascent"])
		for seg in vline["segments"]:
			var seg_txt: String = seg["text"]
			if seg_txt.is_empty():
				continue
			var seg_size: float = float(seg["size"])
			var seg_col: Color = seg["color"]
			if seg.has("link"):
				seg_col = LINK_COLOR
			if dark_mode:
				seg_col = InkCanvas.dark_adapt_color(seg_col)
			if seg.has("tab"):
				continue
			if seg.has("obj"):
				_draw_object(canvas_item, base_xform, Vector2(world_origin_offset.x + float(seg["x"]), baseline_y), safe_scale, seg, seg_col, dark_mode, letters)
				continue
			var seg_font_id := str(seg.get("font", ""))
			var seg_font := get_styled_font(bool(seg["bold"]), bool(seg["italic"]), seg_font_id)
			if seg_font == null:
				continue

			var raster_px := raster(seg_size * letters)
			var world_to_raster := float(raster_px) / maxf(0.01, seg_size)
			var inv_s := 1.0 / world_to_raster

			var seg_pos := Vector2(world_origin_offset.x + float(seg["x"]), baseline_y)
			var seg_xform := base_xform * Transform2D.IDENTITY.translated(seg_pos)
			if bool(seg["italic"]) and needs_italic_shear(bool(seg["bold"]), true, seg_font_id):
				seg_xform = seg_xform * Transform2D(Vector2(1.0, 0.0), Vector2(-0.22, 1.0), Vector2.ZERO)
			canvas_item.draw_set_transform_matrix(seg_xform * Transform2D.IDENTITY.scaled(Vector2(inv_s, inv_s)))
			# The engine only remembers a few dozen finished lines, a page has more.
			var made: Array = seg.get("made", [])
			if made.is_empty() or made[0] != raster_px:
				if made.size() > 2 and made[2] == raster_px:
					made = [made[2], made[3], made[0], made[1]]
				else:
					var tl := TextLine.new()
					tl.add_string(seg_txt, seg_font, raster_px)
					made = [raster_px, tl] + made.slice(0, 2)
				seg["made"] = made
			(made[1] as TextLine).draw(canvas_item.get_canvas_item(), Vector2(0.0, -(made[1] as TextLine).get_line_ascent()), seg_col, 1.0)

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
			if seg.has("obj"):
				return sx
			var f := get_styled_font(bool(seg["bold"]), bool(seg["italic"]), str(seg.get("font", "")))
			if f == null:
				return sx
			var sc := float(seg["size"]) / float(MEASURE_FONT_SIZE)
			return sx + f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, MEASURE_FONT_SIZE).x * sc
	return float(vline.get("x0", 0.0)) if segs.is_empty() else float(vline["width"])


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
		var near := INF
		for vline in layout_lines:
			var ly: float = float(vline["y"])
			var lh: float = float(vline["height"])
			if local_pt.y >= ly and local_pt.y <= ly + lh:
				target_line = vline
				break
			# In the space between two lines
			var off := minf(absf(local_pt.y - ly), absf(local_pt.y - ly - lh))
			if fine and off < near:
				near = off
				target_line = vline

	var segs: Array = target_line["segments"]
	if segs.is_empty():
		return int(target_line["char_start"])

	var x := local_pt.x
	for si in segs.size():
		var seg: Dictionary = segs[si]
		var sx: float = float(seg["x"])
		var sw: float = float(seg["width"])
		var s0: int = seg["char_start"]
		var s1: int = seg["char_end"]
		if x <= sx + sw or si == segs.size() - 1:
			if seg.has("obj") or seg.has("tab"):
				return s0 if x <= sx + sw * 0.5 and (seg.has("stop") or not seg.has("tab")) else s1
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


## Turns formulas that are open for editing back into formulas, except the one around `keep`.
## Returns where the caret ends up.
func close_sources(keep := -1, caret := 0) -> int:
	var found := true
	while found:
		found = false
		var spot := next_source()
		while spot != Vector2i(-1, -1):
			var table := str(_run_at(spot.x)["raw"]) == "table"
			if keep <= spot.x or keep > spot.y or keep == spot.y and not table:
				var st := style_for_typing(spot.x)
				st.erase("raw")
				var kind := str(_run_at(spot.x)["raw"])
				var got := parse_source(text.substr(spot.x, spot.y - spot.x), kind, st)
				var n := 0
				for r: Dictionary in got:
					n += str(r["text"]).length()
				if caret >= spot.y:
					caret += n - (spot.y - spot.x)
				elif caret > spot.x:
					caret = spot.x + n
				if keep >= spot.y:
					keep += n - (spot.y - spot.x)
				replace_with_runs(spot.x, spot.y, got)
				found = true
				break
			spot = next_source(spot.y)
	return caret


## The next stretch of source that is open for editing: from, to
func next_source(from := 0) -> Vector2i:
	var pos := 0
	var a := -1
	for r in runs:
		var n := str(r["text"]).length()
		if pos >= from and r.has("raw"):
			if a < 0:
				a = pos
		elif a >= 0:
			return Vector2i(a, pos)
		pos += n
	return Vector2i(a, pos) if a >= 0 else Vector2i(-1, -1)


## What a piece of source stands for
static func parse_source(t: String, kind: String, st: Dictionary) -> Array:
	st = st.duplicate()
	st.erase("raw")
	st["font"] = str(st.get("font", ""))
	var s := t.strip_edges()
	if kind == "table":
		var rows := s.split("\n", false)
		if rows.size() > 1 and "|" in s:
			return [Markdown.object("table", s, st, true)]
	else:
		var two := s.begins_with("$$")
		var src := s.trim_prefix("$$").trim_suffix("$$") if two else s.trim_prefix("$").trim_suffix("$")
		src = src.strip_edges()
		if src != "" and s.begins_with("$"):
			return [Markdown.object("math", src, st, two)]
		if src == "" and s.begins_with("$"):
			return []
	var plain := st.duplicate()
	plain["text"] = t
	return [plain] if t != "" else []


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


func _scale_runs(k: float) -> void:
	var all: Array[Dictionary] = []
	for r in runs:
		var c := r.duplicate()
		c["size"] = clampf(float(r["size"]) * k, 4.0, 400.0)
		all.append(c)
	runs = all


func scale_around(pivot: Vector2, factor: Vector2) -> void:
	_ensure_runs_synced()
	var fx := absf(factor.x)
	var fy := absf(factor.y)
	if is_equal_approx(fx, fy):
		var old_c := get_center()
		font_size = clampf(font_size * fx, 4.0, 400.0)
		_scale_runs(fx)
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
		_scale_runs(fy)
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
		if r.size() > 8:
			for k: String in SHORT:
				if r.has(k):
					rd[SHORT[k]] = r[k]
		runs_out.append(rd)

	var d := {
		"x": snappedf(position.x, 0.01),
		"y": snappedf(position.y, 0.01),
		"text": readable(0, text.length()),
		"size": snappedf(font_size, 0.01),
		"color": color.to_html(false),
		"runs": runs_out
	}
	if fine:
		d["md"] = 1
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


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if (v is float or v is int) else fallback


static func from_dict(d: Dictionary) -> NoteText:
	var txt_str := str(d.get("text", ""))
	var raw_runs = d.get("runs", [])
	if txt_str.is_empty() and (typeof(raw_runs) != TYPE_ARRAY or raw_runs.is_empty()):
		return null
	var item := NoteText.new()
	item.position = Vector2(_num(d.get("x"), 0.0), _num(d.get("y"), 0.0))
	item.font_size = clampf(_num(d.get("size"), 20.0), 4.0, 400.0)
	var col_s := str(d.get("color", "000000"))
	item.color = Color.html(col_s) if Color.html_is_valid(col_s) else Color.BLACK
	item.font_id = str(d.get("font", ""))
	item.rotation = _num(d.get("rot"), 0.0)
	item.max_width = maxf(0.0, _num(d.get("max_w"), 0.0))
	item.group_id = str(d.get("gid", ""))
	item.layer_id = str(d.get("ly", ""))
	item.fine = d.has("md")

	if typeof(raw_runs) == TYPE_ARRAY and not raw_runs.is_empty():
		var loaded_runs: Array[Dictionary] = []
		for rd in raw_runs:
			if typeof(rd) != TYPE_DICTIONARY:
				continue
			var rt := str(rd.get("t", ""))
			if rt.is_empty():
				continue
			var rc_s := str(rd.get("c", item.color.to_html(false)))
			var r_dict := make_style(
				clampf(_num(rd.get("sz"), item.font_size), 4.0, 400.0),
				Color.html(rc_s) if Color.html_is_valid(rc_s) else item.color,
				bool(rd.get("b", false)),
				bool(rd.get("i", false)),
				bool(rd.get("u", false)),
				bool(rd.get("s", false)),
				str(rd.get("f", item.font_id))
			)
			r_dict["text"] = rt
			if item.fine:
				for k: String in SHORT:
					if rd.has(SHORT[k]):
						r_dict[k] = rd[SHORT[k]]
			loaded_runs.append(r_dict)
		item.set_runs(loaded_runs)
		item.close_sources()
		if item.text.is_empty():
			return null
	else:
		if txt_str.is_empty():
			return null
		var single := make_style(item.font_size, item.color, false, false, false, false, item.font_id)
		single["text"] = txt_str
		item.set_runs([single])

	return item
