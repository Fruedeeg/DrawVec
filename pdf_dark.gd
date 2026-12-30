extends RefCounted
## Writes dark twins of PDF pages.
##
## A PDF page is a list of commands: take this color, draw this line, fill this shape, put this letter there. Here such a
## list is read once and written again with other colors, each one chosen for what it paints (dark_policy.gd says how)
## and for what lies behind it. Nothing else changes, so the twin has the same shapes at any zoom, and what had the same
## color before has the same color again. Whatever can draw a PDF draws the twin as well.
##
## The twins of a file are collected in a file of their own, which grows at its end. It holds only what these pages need:
## their own new objects, and fonts and photos just as they are in the original, under the same numbers.
##
## To know what lies behind something, the areas painted so far are kept as a small map of the page (Canvas).

const PdfLook := preload("res://pdf_look.gd")
const PdfColors := preload("res://pdf_colors.gd")
const Policy := preload("res://dark_policy.gd")
const Space := PdfColors.Space
const Fn := PdfColors.Fn

const TEXT := 0
const LINE := 1
const AREA := 2
const STOP := 3               # of a gradient, also a point of a picture

const MOST := 3 << 20         # this much to read for one page, and it won't be done
const LONGEST := 3000         # nor when it takes this many milliseconds
const MAP := 420              # how many cells the longer side of a page has on the map
const FILES := 6
const VERSION := 2            # counts up when twins turn out in another way. See version()
const ROOM := 300 << 20       # this much of them is kept for the next time

const PDF_FIRST := "%PDF-1.7\n%\u00e2\u00e3\u00cf\u00d3\n"

static var _lock := Mutex.new()
static var _docs := {}        # path and look: Doc
static var _count := 0
static var _used := {}        # files that are open right now


## What is known about a file
class Doc:
	var lock := Mutex.new()
	var path := ""
	var key := ""
	var look := {}
	var b := {}                 # what open_basics in pdf_importer.gd returns
	var opened := false
	var copy := ""              # the file with the twins
	var size := 0
	var last := 0
	var next := 0               # the next free object number
	var first := 0              # numbers from here on are ours
	var tree := 0
	var kids: Array[int] = []
	var pages := {}             # page: false or what of() returns. Guarded by the lock for all
	var why := {}               # page: why it couldn't be done
	var texts := {}             # object: its text
	var there := {}             # objects of the original that are in the copy
	var spots := {}             # object: where it starts in the copy
	var fresh := 0              # how many tables came after the last whole one
	var made := {}              # what was already turned dark
	var pics := {}              # picture: what judge() in pdf_look.gd said
	var gone := false
	var asked := false          # whether there is something from last time


## What a page draws on, as a map: which fill is where. The number of a fill is in red and green.
class Canvas:
	var img: Image
	var size := Vector2i.ONE
	var unit := 1.0                         # how many points of the page a cell has
	var ground := 0                         # what is there before anything gets painted
	var plain := true                       # nothing on it yet

	func _init(s: Vector2i, u: float, id: int) -> void:
		size = s.max(Vector2i.ONE)
		unit = u
		ground = id
		img = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		img.fill(mark(id))

	func mark(id: int) -> Color:
		return Color8(id & 255, id >> 8, 0)

	func at(p: Vector2) -> int:
		var x := int(p.x)
		var y := int(p.y)
		if x < 0 or y < 0 or x >= size.x or y >= size.y:
			return -1
		var c := img.get_pixel(x, y)
		return c.r8 | c.g8 << 8


## A color as the page sets it
class Ink:
	var space: Space = null
	var c := Color.BLACK
	var pat := ""                 # the name of a pattern
	var handed := false           # taken over from outside, for signs of a font that get their color with the text


## Something that is painted in one color, or with one pattern
class Hit:
	var kind := AREA
	var ink: Ink
	var line := false             # with the color for lines
	var size := -1.0              # how thick it is, in points
	var under := 0                # the fill it lies on
	var fill := -1                # the fill it became itself
	var a := 1.0
	var mode := "Normal"
	var mask := false
	var one := true               # there is only one color behind it
	var look: Pattern = null
	var group: Group = null       # it is one of many pieces of a shape
	var nth := 0
	var box := Rect2()            # in points
	var map: Canvas = null


## A shape made of many flat fills, like a gradient in strips
class Group:
	var hits: Array[Hit] = []
	var to := PackedColorArray()


## A gradient as it stands in the file
class Shading:
	var type := 0
	var dict := {}
	var id := -1                  # its object, when it has data
	var n := PackedFloat64Array()
	var from := PackedColorArray()
	var before := false
	var after := false
	var domain := PackedFloat64Array([0, 1])
	var corners := PackedInt32Array()       # where the colors of a net are in its data
	var box := Rect2()            # as far as it goes, when that is known


## A pattern. Has either a gradient or commands of its own
class Pattern:
	var dict := {}
	var shading: Shading = null
	var tile: Walk = null
	var bare := false             # a tile that takes the color it is given
	var c := Color.GRAY           # what it looks like from far away


class State:
	var at := Transform2D.IDENTITY          # from the page to the map
	var f: Ink
	var s: Ink
	var wide := 1.0
	var clip := Rect2()
	var hole: Image = null                  # what a clip leaves open, when it is no rectangle
	var hole_at := Vector2i.ZERO
	var by_text := false                    # clipped by letters
	var a := 1.0
	var sa := 1.0
	var mask := false
	var mode := "Normal"
	var size := 1.0
	var lead := 0.0
	var draw := 0
	var stretch := 1.0

	func copy() -> State:
		var n := State.new()
		n.at = at
		n.f = f
		n.s = s
		n.wide = wide
		n.clip = clip
		n.hole = hole
		n.hole_at = hole_at
		n.by_text = by_text
		n.a = a
		n.sa = sa
		n.mask = mask
		n.mode = mode
		n.size = size
		n.lead = lead
		n.draw = draw
		n.stretch = stretch
		return n


## The named things of a page or a drawing. more: what the twin has in addition
class Res:
	var all := {}
	var parts := {}
	var more := {}


# What has to be changed in a list of commands
enum {CUT, HIT, SAVE, BACK, ALPHA, READY, SWAP}

## One list of commands
class Walk:
	var text := ""
	var raw := PackedByteArray()
	var todo: Array = []          # [one of the above, from, to, more]
	var res: Res
	var map: Canvas
	var st: State
	var deep := 0
	var sign := false             # a letter of a font
	var bare := false             # gets all of its color from outside
	var painted := false          # has areas in it
	var a0 := 1.0                 # what is set when it begins
	var sa0 := 1.0
	var mode0 := "Normal"
	var form := {}                # its dictionary, when it is a drawing
	var made := ""                # what it became


class Shape:
	var polys: Array[PackedVector2Array] = []
	var box := Rect2()
	var square := false           # is nothing but this box
	var closed := false
	var spans := PackedInt32Array()
	var spread := false           # spans are there


# ---------------------------------------------------------------- For everyone

## Changes whenever dark pages may look different than before, for those who keep pictures of them.
static func version() -> int:
	return VERSION * 1000 + int((Policy as GDScript).get_script_constant_map().get("VERSION", 0))


## The dark twin of a page: {"file": path, "page": number in it, "rest": Rect2s (0 to 1) that still have to be turned}.
## null: it can't be done. For worker threads
static func of(path: String, page: int, look: Dictionary) -> Variant:
	var key := _key(path, look)
	_lock.lock()
	var doc: Doc = _docs.get(key)
	if doc == null:
		while _docs.size() >= FILES:
			_forget(_docs.keys()[0])
		doc = Doc.new()
		doc.path = path
		doc.key = key
		doc.look = look.duplicate()
	else:
		_docs.erase(key)
	_docs[key] = doc              # the one used last goes last
	var got: Variant = doc.pages.get(page)
	_lock.unlock()
	if got == null:
		doc.lock.lock()
		_lock.lock()
		got = doc.pages.get(page)     # maybe somebody else did it in the meantime
		_lock.unlock()
		if got == null and not doc.gone and not doc.asked:
			doc.asked = true
			_recall(doc)
			_lock.lock()
			got = doc.pages.get(page)
			_lock.unlock()
		if got == null and not doc.gone:
			var job: RefCounted = load("res://pdf_dark.gd").new()
			got = job.call("_make", doc, page)
			_lock.lock()
			doc.pages[page] = got
			_lock.unlock()
			_remember(doc)
		_lock.lock()
		if doc.gone:
			_remove(doc)          # somebody dropped it while this was at work
		doc.lock.unlock()
		_lock.unlock()
	return got if got is Dictionary else null


## The same without any work: null: not made yet, false: can't be done
static func known(path: String, page: int, look: Dictionary) -> Variant:
	_lock.lock()
	var doc: Doc = _docs.get(_key(path, look))
	var got: Variant = doc.pages.get(page) if doc != null else null
	_lock.unlock()
	return got


## Why a page couldn't be done, for tests
static func reason(path: String, page: int, look: Dictionary) -> String:
	_lock.lock()
	var doc: Doc = _docs.get(_key(path, look))
	var got: String = doc.why.get(page, "") if doc != null else ""
	_lock.unlock()
	return got


## Forgets a file. Its twins stay for the next time, see tidy().
static func drop(path: String) -> void:
	_lock.lock()
	for k: String in _docs.keys():
		if (_docs[k] as Doc).path == path:
			_forget(k)
	_lock.unlock()


## Twins stay for the next time, so that a page is there at once. This removes the oldest when they get too many, and what
## was left behind. mine: also what this app has open, when it closes
static func tidy(mine := false) -> void:
	var dir := _dir()
	if not DirAccess.dir_exists_absolute(dir):
		return
	if mine:
		_lock.lock()
		for k: String in _docs.keys():
			_forget(k)
		_lock.unlock()
	var all: Array = []
	for f in DirAccess.get_files_at(dir):
		var path := dir.path_join(f)
		var size := FileAccess.get_size(path)
		if f.ends_with(".tab"):
			if Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > 90.0 * 86400.0:
				DirAccess.remove_absolute(path)
		elif f.ends_with(".idx"):
			if not FileAccess.file_exists(path.get_basename() + ".pdf"):
				DirAccess.remove_absolute(path)
		elif FileAccess.file_exists(path.get_basename() + ".idx"):
			all.append([FileAccess.get_modified_time(path.get_basename() + ".idx"), path, size])
		elif not _used.has(path) and (mine or Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > 3600.0):
			DirAccess.remove_absolute(path)
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var sum := 0
	for f: Array in all:
		sum += int(f[2])
		if sum > ROOM and not _used.has(f[1]):
			DirAccess.remove_absolute(f[1])
			DirAccess.remove_absolute(str(f[1]).get_basename() + ".idx")


# Where the twins of a file belong. Another date, size or look: another place
static func _home(doc: Doc) -> String:
	return _dir().path_join(("%s|%d|%d|%d" % [doc.key, FileAccess.get_modified_time(doc.path), FileAccess.get_size(doc.path), version()]).md5_text() + ".pdf")


static func _recall(doc: Doc) -> void:
	var place := _home(doc)
	var list := place.get_basename() + ".idx"
	if not FileAccess.file_exists(list):
		return
	_lock.lock()
	var free := not _used.has(place)
	if free:
		_used[place] = true
	_lock.unlock()
	if not free:
		return
	var f := FileAccess.open(list, FileAccess.READ)
	var got: Variant = f.get_var() if f != null and f.get_length() > 8 else null
	f = null
	if not got is Array or got.size() != 9 or not got[0] is int or FileAccess.get_size(place) != got[0]:
		DirAccess.remove_absolute(list)
		_lock.lock()
		_used.erase(place)
		_lock.unlock()
		return
	doc.copy = place
	doc.size = got[0]
	doc.last = got[1]
	doc.next = got[2]
	doc.first = got[3]
	doc.tree = got[4]
	for k: int in got[5]:
		doc.kids.append(k)
	var ids: PackedInt32Array = got[6]
	for i in ids.size():
		doc.spots[ids[i]] = got[7][i]
		if ids[i] < doc.first:
			doc.there[ids[i]] = true
	for p: int in got[8]:
		if got[8][p] is Dictionary:
			got[8][p]["file"] = place
	_lock.lock()
	doc.pages = got[8]
	_lock.unlock()


static func _remember(doc: Doc) -> void:
	if doc.copy == "" or doc.copy != _home(doc):
		return
	var pages := {}
	_lock.lock()
	for p: int in doc.pages:
		if doc.pages[p] is Dictionary:
			pages[p] = (doc.pages[p] as Dictionary).duplicate()
			pages[p]["file"] = ""
		elif doc.why.get(p, "") != "too slow":
			pages[p] = false
	_lock.unlock()
	var f := FileAccess.open(doc.copy.get_basename() + ".idx", FileAccess.WRITE)
	if f != null:
		f.store_var([doc.size, doc.last, doc.next, doc.first, doc.tree, PackedInt32Array(doc.kids), PackedInt32Array(doc.spots.keys()), PackedInt32Array(doc.spots.values()), pages])


static func _dir() -> String:
	return OS.get_user_data_dir().path_join(".pdf_dark")


static func _key(path: String, look: Dictionary) -> String:
	var k := path
	for w: String in ["paper", "text", "contrast", "colors", "photo_light", "photos", "tint"]:
		k += "|" + str(look.get(w, ""))
	return k


# Only with _lock held. Somebody may still be at work on it: then the file goes when that is over.
static func _forget(key: String) -> void:
	var doc: Doc = _docs[key]
	_docs.erase(key)
	doc.gone = true
	if doc.lock.try_lock():
		_remove(doc)
		doc.lock.unlock()


static func _remove(doc: Doc) -> void:
	if doc.copy != "":
		PDFImporter.close_doc(doc.copy)
		_used.erase(doc.copy)
		doc.copy = ""


# ---------------------------------------------------------------- One page

var _doc: Doc
var _why := ""
var _add: Array = []                 # [number, text or bytes]
var _until := 0
var _read := 0
var _rest: Array = []
var _box := Rect2()
var _to_page := Transform2D.IDENTITY    # from the map to 0..1 across the page
var _from := PackedColorArray()      # fill: its color
var _to := PackedColorArray()        # and the one it gets
var _as_is := PackedByteArray()      # 1: stays as it is, 2: gets turned dark later. What lies on it keeps its color
var _light_on := PackedByteArray()   # carries light text, or most of the page
var _big := {}                       # color: how thick the thickest fill of it is
var _alone := 0                      # fills before this one are outside of a drawing that is made on its own
var _order: Array[Hit] = []           # everything that is painted on the page itself
var _lines := {}                     # the colors of lines
var _map: Canvas = null
var _panels := {}                    # colors of areas that stay dark
var _hidden := 0
var _marks: Array[bool] = []         # open marked parts, and whether they are hidden
var _off := {}                       # layers that are not shown
var _all: Array = []                 # the page itself, for tests
var _forms := {}                     # drawings that were read, and those being read right now


func _make(doc: Doc, page: int) -> Variant:
	_doc = doc
	_until = Time.get_ticks_msec() + LONGEST
	var got: Variant = _page(page)
	if got == null or doc.gone:
		_lock.lock()
		doc.why[page] = _why
		_lock.unlock()
		if doc.gone:
			_lock.lock()
			_remove(doc)
			_lock.unlock()
		return false
	return got


# Did it take too long, or does nobody want it any more?
func _late() -> bool:
	if Time.get_ticks_msec() > _until or _doc.gone:
		_no("too slow")
		return true
	return false


func _no(why: String) -> bool:
	if _why == "":
		_why = why
	return false


func _page(page: int) -> Variant:
	if not _doc.opened and not _open():
		_no("file")
		return null
	if _doc.b.is_empty():
		_no("file")
		return null
	if _doc.made.size() > 30000 or _doc.texts.size() > 20000:
		_doc.made.clear()
		_doc.texts.clear()
	var order: Array = _doc.b["pages"]
	if page < 0 or page >= order.size():
		_no("no such page")
		return null
	var id: int = order[page]
	var d := PdfColors.dict(get_text(id))
	if d.is_empty():
		_no("page object")
		return null
	_box = _page_box(id)
	if not _box.has_area():
		_no("page size")
		return null
	var turn := posmod(int(_inherited(id, "Rotate")), 360)
	# What it draws
	var raw := PackedByteArray()
	var list := get_text(d.get("Contents", "")).strip_edges()
	var refs := PackedStringArray([d.get("Contents", "")]) if not list.begins_with("[") else PdfColors.split(list)
	for r in refs:
		if not PdfColors.is_ref(r):
			continue
		var some: Variant = _unpack(PdfColors.ref(r))
		if some == null:
			_no("content packed")
			return null
		raw.append_array(some)
		raw.append(10)
	# The map: its cells have the same size both ways
	var cell := maxf(_box.size.x, _box.size.y) / MAP
	var paper := _paper()
	var map := Canvas.new(Vector2i((_box.size / cell).ceil()), cell * maxf(0.01, float(d.get("UserUnit", "1"))), _new_fill(Color.WHITE, paper))
	var st := State.new()
	st.at = Transform2D(Vector2(1.0 / cell, 0), Vector2(0, -1.0 / cell), Vector2(-_box.position.x / cell, _box.end.y / cell))
	_to_page = Transform2D(Vector2(cell / _box.size.x, 0), Vector2(0, cell / _box.size.y), Vector2.ZERO)
	match turn:
		90: _to_page = Transform2D(Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0)) * _to_page
		180: _to_page = Transform2D(Vector2(-1, 0), Vector2(0, -1), Vector2(1, 1)) * _to_page
		270: _to_page = Transform2D(Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)) * _to_page
	st.clip = Rect2(Vector2.ZERO, map.size)
	st.f = Ink.new()
	st.s = Ink.new()
	var w := Walk.new()
	w.res = Res.new()
	w.res.all = PdfColors.dict(_inherited(id, "Resources"))
	w.map = map
	_map = map
	w.st = st
	w.raw = raw
	_all.append(w)
	_layers()
	# Reading: what is painted where
	var first := st.copy()
	_grounds.append(first.at)
	if not _look_at_pictures(page, w.res) or not _walk(w):
		return null
	var notes: Array = []
	if d.has("Annots"):
		notes = _annots(d["Annots"], map, first)
	for h in _order:
		if h.fill > 0 and h.kind == AREA and _light_on[h.fill] == 1 and h.look == null and Policy.shared(h.ink.c):
			_panels[[h.ink.c.to_rgba32(), h.a]] = true
	_find_groups(map)
	for r: Rect2 in _rest:
		if r.get_area() > 0.7:
			_no("one large picture")     # nothing won, and the old way knows more about pictures
	if _why != "":
		return null
	# Writing: now it is known what everything lies on and what lies on it
	var out := {"Type": "/Page", "Parent": "%d 0 R" % _doc.tree, "MediaBox": "[%.5f %.5f %.5f %.5f]" % [_box.position.x, _box.position.y, _box.end.x, _box.end.y], "Rotate": str(turn)}
	for k: String in ["UserUnit", "Group"]:
		if d.has(k):
			out[k] = d[k]
	var body := ("q %s rg %.3f %.3f %.3f %.3f re f Q\n" % [_nums(paper), _box.position.x - 2.0, _box.position.y - 2.0, _box.size.x + 4.0, _box.size.y + 4.0]).to_ascii_buffer()
	body.append_array(_rewrite(w))
	var kept := PackedStringArray()
	for a: Array in notes:
		kept.append(_note_text(a))
		if _late():
			break
	if _why != "":
		_doc.made.clear()
		return null
	if not kept.is_empty():
		out["Annots"] = "[%s]" % " ".join(kept)
	out["Resources"] = _res_text(w.res)
	out["Contents"] = "%d 0 R" % _stream({}, body)
	var n := _new()
	_put(n, PdfColors.text(out))
	_doc.kids.append(n)
	if not _write():
		_doc.kids.pop_back()
		_doc.made.clear()
		_no("writing")
		return null
	return {"file": _doc.copy, "page": _doc.kids.size() - 1, "rest": _rest}


static func _nums(c: Color) -> String:
	return "%.4f %.4f %.4f" % [c.r, c.g, c.b]


func _paper() -> Color:
	return Policy.paper(_doc.look)


# ---------------------------------------------------------------- Reading the original

func _open() -> bool:
	_doc.opened = true
	var b := PDFImporter.open_basics(_doc.path)
	if b.is_empty() or (b["pages"] as Array).is_empty():
		return false
	var f: FileAccess = b["ctx"]["file"]
	f.seek(maxi(0, f.get_length() - 4096))
	if _latin(f.get_buffer(4096)).contains("/Encrypt"):
		return false
	if (b["ctx"]["xref"] as Dictionary).is_empty() and f.get_length() < 4 << 20:
		# Without a table that works: look for the objects themselves.
		f.seek(0)
		for m in PDFImporter._get_rx("(?<!\\d)(\\d+)\\s+\\d+\\s+obj\\b").search_all(_latin(f.get_buffer(f.get_length()))):
			b["ctx"]["xref"][int(m.get_string(1))] = [1, m.get_start(1), 0]
		b["ctx"]["obj_cache"].clear()
	var most := 0
	for k: int in b["ctx"]["xref"]:
		most = maxi(most, k)
	# Tables without the word trailer near the end: look into it.
	for k: int in b["ctx"]["obj_cache"]:
		most = maxi(most, k)
	if b["pages"].size() != PDFImporter.page_count(_doc.path):
		return false    # one of us has it wrong
	_doc.b = b
	if _doc.copy == "":
		_doc.first = most + 1
		_doc.next = most + 1
		_doc.tree = _new()
	_doc.pics = PdfLook.recall_pictures(_doc.path)
	return not _encrypted()


func _encrypted() -> bool:
	var ctx: Dictionary = _doc.b["ctx"]
	var f: FileAccess = ctx["file"]
	f.seek(maxi(0, f.get_length() - 4096))
	var m := PDFImporter._get_rx("startxref\\s+(\\d+)").search_all(_latin(f.get_buffer(4096)))
	if m.is_empty():
		return false
	f.seek(clampi(int(m[-1].get_string(1)), 0, f.get_length()))
	var t := _latin(f.get_buffer(mini(1 << 20, f.get_length() - f.get_position())))
	var at := t.find("trailer") if t.strip_edges().begins_with("xref") else 0
	return at != -1 and t.substr(at, 3000).get_slice("stream", 0).contains("/Encrypt")


# Every byte becomes one letter of the same number, only 0 becomes 256: a text can't have a 0 in it.
static func _latin(b: PackedByteArray, zero := "\u0100") -> String:
	if b.find(0) == -1:
		return b.get_string_from_ascii()
	var out := PackedStringArray()
	var from := 0
	while true:
		var to := b.find(0, from)
		out.append(b.slice(from, to if to != -1 else b.size()).get_string_from_ascii())
		if to == -1:
			break
		from = to + 1
	return zero.join(out)


## The text of an object. t: its number, a reference to it, or already the text itself
func get_text(t: Variant) -> String:
	if t is String and not PdfColors.is_ref(t):
		return t
	var id: int = t if t is int else PdfColors.ref(t)
	for i in 6:
		if _doc.texts.has(id):
			return _doc.texts[id]
		var got := ""
		var ctx: Dictionary = _doc.b["ctx"]
		var entry: Array = (ctx["xref"] as Dictionary).get(id, [])
		var cache: Dictionary = ctx["obj_cache"]
		if cache.has(id) and entry.size() > 1 and (int(entry[0]) == 1 or not ctx["objstm_loaded"].has(int(entry[1]))):
			cache.erase(id)       # may come from a pack of objects that is out of date
		if entry.size() > 1 and int(entry[0]) == 1:
			got = _read_object(id, int(entry[1])).strip_edges()
		else:
			got = _latin(PDFImporter._pdf_get_obj_bytes(ctx, id)).strip_edges()
		_doc.texts[id] = got
		if not PdfColors.is_ref(got):
			return got
		id = PdfColors.ref(got)
	return ""


# An object that stands on its own in the file, up to its data. Keeps its bytes where pdf_importer.gd looks for them.
func _read_object(id: int, at: int) -> String:
	var ctx: Dictionary = _doc.b["ctx"]
	var f: FileAccess = ctx["file"]
	if at <= 0 or at >= f.get_length():
		return ""
	var much := 1024
	var rx := PDFImporter._get_rx("\\A\\s*+(\\d++)\\s++\\d++\\s++obj")
	var end := PDFImporter._get_rx("(?<![/\\w])(?:endobj|stream(?=[\\r\\n]))")
	while true:
		f.seek(at)
		var b := f.get_buffer(mini(much, f.get_length() - at))
		var t := _latin(b)
		var head := rx.search(t)
		if head == null or int(head.get_string(1)) != id:
			return ""       # the table is wrong
		var stop := end.search(t, head.get_end())
		if stop != null or b.size() < much or much > 8 << 20:
			var to := stop.get_start() if stop != null else t.length()
			ctx["obj_cache"][id] = b.slice(head.get_end(), to)
			return t.substr(head.get_end(), to - head.get_end())
		much *= 8
	return ""


# What follows an object, just as it is in the file. null: there is nothing, or it is broken
func _raw(id: int) -> Variant:
	var ctx: Dictionary = _doc.b["ctx"]
	var entry: Array = (ctx["xref"] as Dictionary).get(id, [])
	if entry.is_empty() or int(entry[0]) != 1:
		return null
	var body := PDFImporter._pdf_get_obj_bytes(ctx, id)
	var t := get_text(id)
	if not t.begins_with("<<"):
		return null
	var size := int(get_text(PdfColors.dict(t).get("Length", "-1")))
	var f: FileAccess = ctx["file"]
	f.seek(int(entry[1]))
	var from := _latin(f.get_buffer(64)).find("obj")
	if from == -1:
		return null
	var at := int(entry[1]) + from + 3 + body.size()
	f.seek(at)
	var start := f.get_buffer(8)
	if start.slice(0, 6).get_string_from_ascii() != "stream":
		return null
	at += 8 if start[6] == 13 and start[7] == 10 else (7 if start[6] == 10 or start[6] == 13 else 6)
	if size >= 0 and at + size <= f.get_length():
		f.seek(at + size)
		if _latin(f.get_buffer(20)).strip_edges().begins_with("endstream"):
			f.seek(at)
			return f.get_buffer(size)
	# The length is wrong: up to where it ends
	f.seek(at)
	var all := f.get_buffer(mini(8 << 20, f.get_length() - at))
	var end := all.find(101)
	while end != -1:
		if all.slice(end, end + 9).get_string_from_ascii() == "endstream":
			return all.slice(0, end)
		end = all.find(101, end + 1)
	return null


## The same unpacked. Empty when that doesn't work
func unpacked(t: Variant) -> PackedByteArray:
	var got: Variant = _unpack(t if t is int else PdfColors.ref(t))
	return got if got != null else PackedByteArray()


func _unpack(id: int) -> Variant:
	var raw: Variant = _raw(id)
	if raw == null:
		return null
	var d := PdfColors.dict(get_text(id))
	var filter := get_text(d.get("Filter", "")).strip_edges()
	var names := PdfColors.split(filter) if filter.begins_with("[") else (PackedStringArray([filter]) if filter != "" else PackedStringArray())
	var more := get_text(d.get("DecodeParms", "")).strip_edges()
	var parms := PdfColors.split(more) if more.begins_with("[") else PackedStringArray([more])
	var out: PackedByteArray = raw
	for i in names.size():
		var had := out.size()
		match get_text(names[i]).strip_edges():
			"/FlateDecode", "/Fl": out = PDFImporter.unpack(out)
			"/LZWDecode", "/LZW": out = _unpack_lzw(out, get_text(parms[i]).contains("/EarlyChange 0") if i < parms.size() else false)
			"/ASCII85Decode", "/A85": out = _unpack_85(out)
			"/ASCIIHexDecode", "/AHx":
				var h := PdfColors.clean(_latin(out)).replace(" ", "").get_slice(">", 0)
				out = (h + "0" if h.length() % 2 == 1 else h).hex_decode()
			"/RunLengthDecode", "/RL": out = _unpack_runs(out)
			"/Crypt": pass
			_: return null
		if had > 16 and out.is_empty():
			return null
		if i < parms.size():
			var p := PdfColors.dict(get_text(parms[i]))
			var how := int(get_text(p.get("Predictor", "1")))
			if how >= 10:
				var cols := (int(get_text(p.get("Columns", "1"))) * int(get_text(p.get("Colors", "1"))) * int(get_text(p.get("BitsPerComponent", "8"))) + 7) / 8
				if int(p.get("Colors", "1")) * int(p.get("BitsPerComponent", "8")) > 8 or out.size() > 1 << 20:
					return null
				out = PDFImporter._decode_png_predictor(out, cols)
			elif how == 2:
				return null
	return out


static func _unpack_85(b: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	var v := 0
	var n := 0
	for c in b:
		if c == 126:
			break
		if c == 122 and n == 0:
			out.append_array([0, 0, 0, 0])
		elif c >= 33 and c <= 117:
			v = v * 85 + c - 33
			n += 1
			if n == 5:
				out.append_array([v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255])
				v = 0
				n = 0
	if n > 1:
		for i in 5 - n:
			v = v * 85 + 84
		for i in n - 1:
			out.append(v >> (24 - i * 8) & 255)
	return out


static func _unpack_runs(b: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	var i := 0
	while i < b.size():
		var n := b[i]
		if n == 128:
			break
		if n < 128:
			out.append_array(b.slice(i + 1, i + 2 + n))
			i += n + 2
		else:
			for k in 257 - n if i + 1 < b.size() else 0:
				out.append(b[i + 1])
			i += 2
	return out


static func _unpack_lzw(b: PackedByteArray, late: bool) -> PackedByteArray:
	var out := PackedByteArray()
	var words: Array[PackedByteArray] = []
	for i in 258:
		words.append(PackedByteArray([i & 255]))
	var early := 0 if late else 1
	var bits := 9
	var v := 0
	var have := 0
	var was := PackedByteArray()
	for c in b:
		v = (v << 8 | c) & 0xffffff
		have += 8
		if have < bits:
			continue
		have -= bits
		var k := v >> have & ((1 << bits) - 1)
		if k == 257:
			break
		if k == 256:
			words.resize(258)
			bits = 9
			was = PackedByteArray()
			continue
		var now := PackedByteArray()
		if k < words.size():
			now = words[k]
		elif not was.is_empty():
			now = was.duplicate()
			now.append(was[0])
		else:
			break
		out.append_array(now)
		if not was.is_empty():
			var w := was.duplicate()
			w.append(now[0])
			words.append(w)
		was = now
		var many := words.size() + early
		bits = 9 if many < 512 else (10 if many < 1024 else (11 if many < 2048 else 12))
		if out.size() > 16 << 20:
			break
	return out


func _inherited(id: int, key: String) -> String:
	for i in 16:
		var d := PdfColors.dict(get_text(id))
		if d.has(key):
			return get_text(d[key])
		if not d.has("Parent"):
			break
		id = PdfColors.ref(d["Parent"])
	return ""


func _page_box(id: int) -> Rect2:
	var out := Rect2(0, 0, 612, 792)
	var media := PdfColors.numbers(_inherited(id, "MediaBox"))
	if media.size() >= 4:
		var r := Rect2(media[0], media[1], media[2] - media[0], media[3] - media[1]).abs()
		if r.has_area():
			out = r
	var crop := PdfColors.numbers(_inherited(id, "CropBox"))
	if crop.size() >= 4:
		var r := Rect2(crop[0], crop[1], crop[2] - crop[0], crop[3] - crop[1]).abs()
		if r.intersection(out).has_area():
			out = r.intersection(out)
	return out


# Which layers are switched off
func _layers() -> void:
	var top := PdfColors.dict(get_text(PdfColors.dict(str(_doc.b["catalog"])).get("OCProperties", "")))
	if top.is_empty():
		return
	var d := PdfColors.dict(get_text(top.get("D", "")))
	if d.get("BaseState", "") == "/OFF":
		for r in PdfColors.split(get_text(top.get("OCGs", "[]"))):
			_off[PdfColors.ref(r)] = true
		for r in PdfColors.split(get_text(d.get("ON", "[]"))):
			_off.erase(PdfColors.ref(r))
	for r in PdfColors.split(get_text(d.get("OFF", "[]"))):
		_off[PdfColors.ref(r)] = true


func _is_off(t: String) -> bool:
	if _off.is_empty() or t == "":
		return false
	if PdfColors.is_ref(t) and _off.has(PdfColors.ref(t)):
		return true
	var d := PdfColors.dict(get_text(t))
	if not d.has("OCGs"):
		return false
	var list := get_text(d["OCGs"]).strip_edges()
	if not list.begins_with("["):
		return PdfColors.is_ref(d["OCGs"]) and _off.has(PdfColors.ref(d["OCGs"]))
	for r in PdfColors.split(list):
		if not _off.has(PdfColors.ref(r)):
			return false
	return true


# ---------------------------------------------------------------- Writing

func _new() -> int:
	_doc.next += 1
	return _doc.next - 1


func _put(id: int, what: Variant) -> void:
	_add.append([id, what])


static func _to_bytes(t: String) -> PackedByteArray:
	var out := t.to_utf8_buffer()
	if out.size() != t.length():
		out.resize(t.length())
		for i in t.length():
			out[i] = t.unicode_at(i) & 255
	return out


# A new object with something packed in it. Returns its number.
func _stream(d: Dictionary, data: PackedByteArray) -> int:
	var key := [PdfColors.text(d), hash(data), data.size()]
	if _doc.made.has(key):
		return _doc.made[key]
	var id := _new()
	_doc.made[key] = id
	d["Filter"] = "/FlateDecode"
	d.erase("DecodeParms")
	var small := data.compress(FileAccess.COMPRESSION_DEFLATE) if not data.is_empty() else PackedByteArray()
	if data.is_empty():
		d.erase("Filter")
	d["Length"] = str(small.size())
	var out := _to_bytes(PdfColors.text(d) + "stream\n")
	out.append_array(small)
	out.append_array("\nendstream".to_ascii_buffer())
	_put(id, out)
	return id


# The same with the packed data of another object
func _stream_like(d: Dictionary, raw: PackedByteArray) -> int:
	var id := _new()
	d["Length"] = str(raw.size())
	var out := _to_bytes(PdfColors.text(d) + "stream\n")
	out.append_array(raw)
	out.append_array("\nendstream".to_ascii_buffer())
	_put(id, out)
	return id


# Adds the new objects to the copy, together with what they need from the original.
func _write() -> bool:
	if _doc.copy == "":
		var dir := _dir()
		DirAccess.make_dir_recursive_absolute(dir)
		if _count == 0:
			tidy()
		_lock.lock()
		_count += 1
		_doc.copy = _home(_doc)
		if _used.has(_doc.copy):
			_doc.copy = dir.path_join("%d_%d.pdf" % [OS.get_process_id(), _count])
		_used[_doc.copy] = true
		_lock.unlock()
		var n := FileAccess.open(_doc.copy, FileAccess.WRITE)
		if n == null:
			_lock.lock()
			_used.erase(_doc.copy)
			_lock.unlock()
			_doc.copy = ""
			return false
		n.store_buffer(_to_bytes(PDF_FIRST))
		_doc.size = n.get_length()
		n.close()
	var top := {"Type": "/Catalog", "Pages": "%d 0 R" % _doc.tree}
	var was := PdfColors.dict(str(_doc.b["catalog"]))
	if was.has("OCProperties"):
		top["OCProperties"] = was["OCProperties"]
	var root := _new()
	_put(root, PdfColors.text(top))
	var list := PackedStringArray()
	for k in _doc.kids:
		list.append("%d 0 R" % k)
	_put(_doc.tree, "<</Type/Pages/Count %d/Kids[%s]>>" % [_doc.kids.size(), " ".join(list)])
	var out := PackedByteArray([10])
	var spots := {}
	var rx := PDFImporter._get_rx("(?<![\\d.])(\\d++)\\s++\\d++\\s++R(?![A-Za-z0-9])")
	var had: Dictionary = _doc.there.duplicate()
	var need: Array[int] = []
	for o: Array in _add:
		spots[o[0]] = _doc.size + out.size()
		out.append_array(("%d 0 obj\n" % o[0]).to_ascii_buffer())
		var t := ""
		if o[1] is PackedByteArray:
			var all: PackedByteArray = o[1]
			out.append_array(all)
			t = _latin(all.slice(0, 1 << 16))
			t = t.left(maxi(0, t.find("stream\n")))
			if t == "":
				t = _latin(all)
				t = t.left(t.find("stream\n"))
		else:
			out.append_array(_to_bytes(o[1]))
			t = o[1]
		out.append_array("\nendobj\n".to_ascii_buffer())
		for m in rx.search_all(t):
			var id := int(m.get_string(1))
			if id < _doc.first and not had.has(id):
				had[id] = true
				need.append(id)
	while not need.is_empty():
		var id: int = need.pop_back()
		var body := PDFImporter._pdf_get_obj_bytes(_doc.b["ctx"], id)
		var t := get_text(id)
		if body.is_empty() or t == "" or PDFImporter._get_rx("/Type\\s*/(Page|Pages|Catalog|StructElem|StructTreeRoot)(?![A-Za-z])").search(t.left(20000)) != null:
			continue    # not there: that means nothing at all
		spots[id] = _doc.size + out.size()
		out.append_array(("%d 0 obj\n" % id).to_ascii_buffer())
		var raw: Variant = _raw(id) if t.begins_with("<<") and t.contains("/Length") else null
		if raw != null and PdfColors.is_ref(PdfColors.dict(t).get("Length", "")) or raw != null and int(PdfColors.dict(t).get("Length", "-1")) != raw.size():
			var d := PdfColors.dict(t)
			d["Length"] = str(raw.size())
			t = PdfColors.text(d)
			out.append_array(_to_bytes(t))
		else:
			out.append_array(body)
		if raw != null:
			out.append_array("stream\n".to_ascii_buffer())
			out.append_array(raw)
			out.append_array("\nendstream".to_ascii_buffer())
		out.append_array("\nendobj\n".to_ascii_buffer())
		if out.size() > 200 << 20:
			return _no("too large")
		for m in rx.search_all(t):
			var other := int(m.get_string(1))
			if other < _doc.first and not had.has(other):
				had[other] = true
				need.append(other)
	_doc.there = had
	_doc.spots.merge(spots, true)
	# Now and then a table with everything in it, so that opening the file stays quick
	_doc.fresh += 1
	var all_of_it := _doc.last == 0 or _doc.fresh > 30
	if all_of_it:
		_doc.fresh = 0
		spots = _doc.spots
	var ids := spots.keys()
	ids.sort()
	var here := _doc.size + out.size()
	var table := PackedStringArray(["xref\n"])
	if all_of_it:
		table.append("0 1\n0000000000 65535 f \n")
	var i := 0
	while i < ids.size():
		var k := i
		while k < ids.size() and ids[k] == ids[i] + k - i:
			k += 1
		table.append("%d %d\n" % [ids[i], k - i])
		for j in range(i, k):
			table.append("%010d 00000 n \n" % spots[ids[j]])
		i = k
	table.append("trailer\n<</Size %d/Root %d 0 R%s>>\nstartxref\n%d\n%%%%EOF\n" % [_doc.next, root, "" if all_of_it else "/Prev %d" % _doc.last, here])
	out.append_array("".join(table).to_ascii_buffer())
	var f := FileAccess.open(_doc.copy, FileAccess.READ_WRITE)
	if f == null or f.get_length() != _doc.size:
		return false      # somebody else writes there, too
	f.seek(_doc.size)
	f.store_buffer(out)
	var fine := f.get_error() == OK
	f.close()
	if not fine:
		return false
	_doc.size += out.size()
	_doc.last = here
	_add.clear()
	PDFImporter.close_doc(_doc.copy)
	return PDFImporter.page_count(_doc.copy) == _doc.kids.size()


func _names(r: Res, what: String) -> Dictionary:
	if not r.parts.has(what):
		r.parts[what] = PdfColors.dict(get_text(r.all.get(what, "")))
	return r.parts[what]


func _name(r: Res, what: String, name_: String, text: String) -> void:
	if not r.more.has(what):
		r.more[what] = {}
	r.more[what][name_] = text


func _res_text(r: Res) -> String:
	var out := r.all.duplicate()
	for k: String in r.more:
		var d := _names(r, k).duplicate()
		d.merge(r.more[k], true)
		out[k] = PdfColors.text(d)
	return PdfColors.text(out)


# ---------------------------------------------------------------- Following the commands

# Finds everything that sets a color, moves something or paints, and jumps over the rest. 1: numbers before it, 2, 3: lines
# and curves, 4: they become a clip, 5: how they are painted, 6, 7: a picture in the middle of it all, 8: other commands,
# 9, 10, 11: a name, a second one, the command after them, 12, 13: a string and its command, 14, 15: the same for a list
const COMMANDS := "(?s)%[^\\r\\n]*+|((?:(?<![^\\s\\[\\]()<>])[-+.\\d]++\\s++(?:[-+.\\d]++\\s++)*+)?+)(?:(?<![^\\s\\[\\]()<>])(?:(m|re)(?=[\\s\\d.-])((?:\\s*+(?:[-+.\\d]++\\s++)*+(?:re|[mlcvyh])(?=[\\s\\d.-]|$))*+)(?:\\s*+(W\\*?+)(?=\\s|$))?+(?:\\s*+(f\\*?+|F|S|s|B\\*?+|b\\*?+|n)(?=[\\s/\\[(<%]|$))?+|(BI)(?=[\\s/])((?:(?!\\sID\\s).)*+)\\sID\\s.*?EI(?=\\s++(?:Q|q|EMC|BT|BI|/|[-+.\\d\\[])|\\s*+$)|(q|Q|cm|Tm|Td|TD|T\\*|g|rg|G|RG|k|K|scn?|SCN?|w|BT|ET|TL|Tz|Tr|EMC|BDC|BMC|W\\*?+|f\\*?+|F|S|s|B\\*?+|b\\*?+|n|BI|h|d1)(?=[\\s/\\[()<%]|$))|/([^\\s/<>\\[\\](){}%]*+)\\s*+(?:(?:[-+.\\d]++\\s++|/([^\\s/<>\\[\\](){}%]*+)\\s*+)?+(Do|gs|sh|cs|CS|scn|SCN|Tf|BDC)(?=[\\s/\\[()<%]|$))?+|(\\((?:[^()\\\\]++|\\\\.|(?12))*+\\)|<[0-9A-Fa-f\\s]*+>)\\s*+(Tj|'|\")?+|\\[((?:[^\\[\\]()<>]++|(?12))*+)\\]\\s*+(TJ)?+)"


# Reads a list of commands and notes down what has to be changed in it.
func _walk(w: Walk) -> bool:
	if w.deep > 14:
		return _no("too deep")
	_read += w.raw.size()
	if _read > MOST:
		return _no("too much")
	w.text = _latin(w.raw, " ")
	var st := w.st
	var back: Array[State] = []
	var tm := Transform2D.IDENTITY
	var line := Transform2D.IDENTITY
	var path_from := -1
	var path := ""
	var clip_with := ""
	var letters := false          # a clip made of letters is being collected
	var count := 0
	for m in PDFImporter._get_rx(COMMANDS).search_all(w.text):
		count += 1
		if count & 127 == 0 and _late():
			return false
		var op := m.get_string(8)
		if op != "":
			if path_from != -1 and op in ["f", "F", "f*", "S", "s", "B", "B*", "b", "b*", "n", "W", "W*", "h"]:
				if op == "h":
					path += " h"
				elif op.begins_with("W"):
					clip_with = op
				else:
					if not _paint(w, path_from, path, op, clip_with):
						return false
					path_from = -1
					clip_with = ""
				continue
			if op == "q":
				back.append(st.copy())
				w.todo.append([SAVE, 0, 0, null])
			elif op == "Q":
				if not back.is_empty():
					st = back.pop_back()
					w.st = st
					w.todo.append([BACK, 0, 0, null])
			elif op == "cm":
				st.at = st.at * _matrix(m.get_string(1))
			elif op == "Tm":
				tm = _matrix(m.get_string(1))
				line = tm
			elif op == "Td" or op == "TD":
				var n := _split(m.get_string(1))
				if n.size() >= 2:
					line = line * Transform2D(0.0, Vector2(n[0], n[1]))
					tm = line
					if op == "TD":
						st.lead = -n[1]
			elif op == "T*":
				line = line * Transform2D(0.0, Vector2(0, -st.lead))
				tm = line
			elif op in ["g", "rg", "k", "sc", "scn"]:
				st.f = _ink(op, st.f, m.get_string(1), "")
				w.todo.append([CUT, m.get_start(), m.get_end(), null])
			elif op in ["G", "RG", "K", "SC", "SCN"]:
				st.s = _ink(op, st.s, m.get_string(1), "")
				w.todo.append([CUT, m.get_start(), m.get_end(), null])
			elif op == "w":
				st.wide = float(m.get_string(1))
			elif op == "BT":
				tm = Transform2D.IDENTITY
				line = tm
				letters = false
			elif op == "ET":
				st.by_text = st.by_text or letters
			elif op == "EMC":
				if not _marks.is_empty() and _marks.pop_back():
					_hidden -= 1
			elif op == "BDC" or op == "BMC":
				_marks.append(false)
			elif op == "TL":
				st.lead = float(m.get_string(1))
			elif op == "Tz":
				st.stretch = float(m.get_string(1)) / 100.0
			elif op == "Tr":
				st.draw = int(m.get_string(1))
			elif op == "BI":
				return _no("picture inside")
			elif op == "d1" and w.sign:
				w.todo.clear()
				w.bare = true
				return true         # gets its color from outside
			continue
		op = m.get_string(2)
		if op != "":
			# Lines and curves. What follows without being painted goes on with them.
			if path_from == -1:
				path_from = m.get_start()
				path = ""
			path += " " + m.get_string(1) + op + m.get_string(3)
			if m.get_string(4) != "":
				clip_with = m.get_string(4)
			op = m.get_string(5)
			if op != "":
				if not _paint(w, path_from, path, op, clip_with):
					return false
				path_from = -1
				clip_with = ""
			continue
		var show := m.get_string(12)
		var list := false
		if show != "":
			op = m.get_string(13)
			if op == "":
				continue
		elif m.get_string(15) != "":
			op = "TJ"
			list = true
			show = m.get_string(14)
		if op != "":
			if op != "Tj" and op != "TJ":
				line = line * Transform2D(0.0, Vector2(0, -st.lead))
				tm = line
			if st.draw != 3 and st.draw != 7:
				_show(w, m.get_start(), tm, show, list)
			if st.draw > 3:
				letters = true
			if not w.map.plain:
				tm = tm * Transform2D(0.0, Vector2(_wide(st, show, list), 0))
			continue
		op = m.get_string(11)
		if op == "":
			if m.get_string(6) != "" and not _picture_inside(w, m):
				return false
			continue
		var name_ := m.get_string(9)
		match op:
			"Tf":
				st.size = PdfColors.clean(w.text.substr(m.get_end(9), m.get_end() - m.get_end(9) - 2)).to_float()
				if not _font(w, m, name_):
					return false
			"gs":
				_state(w, name_)
			"cs":
				st.f = _ink_in(w, name_)
				w.todo.append([CUT, m.get_start(), m.get_end(), null])
			"CS":
				st.s = _ink_in(w, name_)
				w.todo.append([CUT, m.get_start(), m.get_end(), null])
			"scn":
				st.f = _ink(op, st.f, m.get_string(1), name_)
				w.todo.append([CUT, m.get_start(), m.get_end(), null])
			"SCN":
				st.s = _ink(op, st.s, m.get_string(1), name_)
				w.todo.append([CUT, m.get_start(), m.get_end(), null])
			"BDC":
				var hide := false
				if name_ == "OC" and not _off.is_empty():
					hide = _is_off(_names(w.res, "Properties").get(m.get_string(10), ""))
				_marks.append(hide)
				if hide:
					_hidden += 1
			"Do":
				if not _thing(w, m, name_):
					return false
			"sh":
				_wash(w, m, name_)
	return _why == ""


func _split(t: String) -> PackedFloat64Array:
	return PdfColors.clean(t).split_floats(" ", false)


func _matrix(t: String) -> Transform2D:
	return PdfColors.matrix(_split(t))


func _ink(op: String, was: Ink, nums: String, pat: String) -> Ink:
	var n := _split(nums)
	var i := Ink.new()
	match op:
		"g", "G":
			i.c = Color(n[0], n[0], n[0]).clamp() if n.size() > 0 else Color.BLACK
			return i
		"rg", "RG":
			i.c = Color(n[0], n[1], n[2]).clamp() if n.size() > 2 else Color.BLACK
			return i
		"k", "K":
			i.c = PdfColors.from_cmyk(n[0], n[1], n[2], n[3]) if n.size() > 3 else Color.BLACK
			return i
	i.space = was.space
	i.pat = pat
	var s := was.space
	if s != null and s.kind == PdfColors.PATTERN:
		s = s.base
	if s != null:
		i.c = PdfColors.rgb(s, n)
	elif pat == "":
		# sc without a space: go by how many numbers there are
		match n.size():
			1: i.c = Color(n[0], n[0], n[0]).clamp()
			3: i.c = Color(n[0], n[1], n[2]).clamp()
			4: i.c = PdfColors.from_cmyk(n[0], n[1], n[2], n[3])
	return i


func _ink_in(w: Walk, name_: String) -> Ink:
	var i := Ink.new()
	i.space = _space("/" + name_, w.res)
	if i.space != null and i.space.kind != PdfColors.PATTERN:
		i.c = PdfColors.rgb(i.space, i.space.first())
	return i


func _space(t: String, r: Res) -> Space:
	var names := _names(r, "ColorSpace")
	var from: String = names.get(t.substr(1), "") if t.begins_with("/") else ""
	var key := "CS" + (from if from != "" else t)
	if not _doc.made.has(key):
		_doc.made[key] = PdfColors.space(t, names, self)
	return _doc.made[key]


# A set of settings
func _state(w: Walk, name_: String) -> void:
	var d := PdfColors.dict(get_text(_names(w.res, "ExtGState").get(name_, "")))
	var st := w.st
	if d.has("ca") or d.has("CA"):
		if d.has("ca"):
			st.a = clampf(float(get_text(d["ca"])), 0.0, 1.0)
		if d.has("CA"):
			st.sa = clampf(float(get_text(d["CA"])), 0.0, 1.0)
		w.todo.append([ALPHA, 0, 0, [st.a if d.has("ca") else -1.0, st.sa if d.has("CA") else -1.0]])
	if d.has("LW"):
		st.wide = float(get_text(d["LW"]))
	if d.has("SMask"):
		st.mask = get_text(d["SMask"]).strip_edges() != "/None"
	if d.has("Font"):
		var f := PdfColors.split(get_text(d["Font"]))
		if f.size() == 2:
			st.size = float(f[1])
	if d.has("BM"):
		var b := get_text(d["BM"]).strip_edges()
		if b.begins_with("["):
			var l := PdfColors.split(b)
			b = l[0] if not l.is_empty() else "/Normal"
		st.mode = b.substr(1)
		if st.mode == "Compatible":
			st.mode = "Normal"
		# How it mixes gets set right before something is painted.
		d.erase("BM")
		_name(w.res, "ExtGState", name_, PdfColors.text(d))


# ---------------------------------------------------------------- Shapes

func _shape(t: String, at: Transform2D) -> Shape:
	var s := Shape.new()
	var n := PackedFloat64Array()
	var poly := PackedVector2Array()
	var here := Vector2.ZERO
	if PDFImporter._get_rx("[a-z][-+.\\d]").search(t) != null:
		t = PDFImporter._get_rx("([a-z])(?=[-+.\\d])").sub(t, "$1 ", true)
	for k in PdfColors.clean(t).split(" ", false):
		if k.unicode_at(0) < 58:
			n.append(k.to_float())
			continue
		var c := n.size()
		match k:
			"m":
				if poly.size() > 1:
					s.polys.append(poly)
				if c >= 2:
					here = at * Vector2(n[c - 2], n[c - 1])
				poly = PackedVector2Array([here])
			"l":
				if c >= 2:
					here = at * Vector2(n[c - 2], n[c - 1])
					poly.append(here)
			"c", "v", "y":
				if c >= (6 if k == "c" else 4):
					var e := at * Vector2(n[c - 2], n[c - 1])
					var p1 := here
					var p2 := e
					if k == "c":
						p1 = at * Vector2(n[c - 6], n[c - 5])
						p2 = at * Vector2(n[c - 4], n[c - 3])
					elif k == "v":
						p2 = at * Vector2(n[c - 4], n[c - 3])
					else:
						p1 = at * Vector2(n[c - 4], n[c - 3])
					if (e - here).length_squared() + (p1 - here).length_squared() > 60.0:
						for q: float in [0.2, 0.4, 0.6, 0.8]:
							poly.append(here.bezier_interpolate(p1, p2, e, q))
					else:
						poly.append(here.bezier_interpolate(p1, p2, e, 0.33))
						poly.append(here.bezier_interpolate(p1, p2, e, 0.67))
					here = e
					poly.append(e)
			"h":
				s.closed = true
				if poly.size() > 0:
					here = poly[0]
					if poly[-1] != here:
						poly.append(here)
			"re":
				if poly.size() > 1:
					s.polys.append(poly)
				if c >= 4:
					var p := Vector2(n[c - 4], n[c - 3])
					var x := Vector2(n[c - 2], 0)
					var y := Vector2(0, n[c - 1])
					here = at * p
					s.polys.append(PackedVector2Array([here, at * (p + x), at * (p + x + y), at * (p + y), here]))
					s.closed = true
				poly = PackedVector2Array([here])
		n.clear()
	if poly.size() > 1:
		s.polys.append(poly)
	return _boxed(s)


func _boxed(s: Shape) -> Shape:
	if s.polys.is_empty():
		return s
	var a := Vector2(INF, INF)
	var b := -a
	for p in s.polys:
		for q in p:
			a = a.min(q)
			b = b.max(q)
	s.box = Rect2(a, b - a)
	if s.polys.size() == 1:
		var p := s.polys[0]
		if p.size() == 4 or p.size() == 5 and p[4].distance_to(p[0]) < 0.3:
			s.square = true
			for i in 4:
				var d := (p[(i + 1) % 4] - p[i]).abs()
				if minf(d.x, d.y) > 0.3:
					s.square = false
			if s.square and (p[2] - p[0]).abs().distance_to(s.box.size) > 0.7:
				s.square = false
	return s


# How large the shape is and how long its edge
static func _measure(s: Shape) -> Vector2:
	var full := 0.0
	var around := 0.0
	for p in s.polys:
		for i in p.size():
			var q := p[(i + 1) % p.size()]
			full += (p[i] - s.box.position).cross(q - s.box.position)
			around += p[i].distance_to(q)
	return Vector2(absf(full) * 0.5, maxf(around, 1e-6))


# The rows of cells a shape covers: y, from, to, y, from, to...
func _spans(s: Shape, holes: bool, clip: Rect2) -> void:
	if s.spread:
		return
	s.spread = true
	var y0 := maxi(0, int(clip.position.y))
	var y1 := int(ceilf(clip.end.y)) - 1
	var x0 := clip.position.x
	var x1 := clip.end.x
	var rows := {}
	var points := 0
	for p in s.polys:
		points += p.size()
	var step := maxi(1, points / 4000)
	for p in s.polys:
		var from := p[0]
		var i := step
		var end := p.size()
		while i < end + step:
			var to := p[i] if i < end else p[0]
			i += step
			if from.y != to.y:
				var way := 1 if to.y > from.y else 0
				var top := from if way == 1 else to
				var low := to if way == 1 else from
				var dx := (low.x - top.x) / (low.y - top.y)
				for y in range(maxi(y0, ceili(top.y - 0.5)), mini(y1, ceili(low.y - 0.5) - 1) + 1):
					var x := int(clampf(top.x + (y + 0.5 - top.y) * dx, x0, x1) * 64.0) * 2 + way
					if rows.has(y):
						(rows[y] as Array).append(x)
					else:
						rows[y] = [x]
			from = to
	for y: int in rows:
		var r: Array = rows[y]
		r.sort()
		var depth := 0
		var start := 0
		for x: int in r:
			var was := depth
			if holes:
				depth = 1 - depth
			else:
				depth += 1 if x & 1 else -1
			if was == 0:
				start = x >> 1
			elif depth == 0:
				var a := (start + 31) / 64
				var b := ((x >> 1) + 32) / 64
				if b > a:
					s.spans.append_array([y, a, b])


# The color a shape lies on, the one that is there most
func _under(w: Walk, s: Shape, holes: bool) -> int:
	_sure = true
	if w.map.plain:
		return w.map.ground
	var r := s.box.intersection(w.st.clip)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return maxi(0, w.map.at(s.box.get_center()))
	if s.square or r.size.x < 3.0 or r.size.y < 3.0:
		return _most_in(w.map, r)
	_spans(s, holes, w.st.clip)
	var many := s.spans.size() / 3
	if many == 0:
		return _most_in(w.map, r)
	var count := {}
	for i in 12:
		var k := (i * many / 12) * 3
		for f: float in [0.1, 0.35, 0.65, 0.9]:
			var id := w.map.at(Vector2(lerpf(s.spans[k + 1], s.spans[k + 2] - 0.01, f), s.spans[k]))
			count[id] = count.get(id, 0) + 1
	return _winner(count)


func _most_in(map: Canvas, r: Rect2) -> int:
	_sure = true
	if map.plain:
		return map.ground
	var nx := clampi(ceili(r.size.x), 1, 7)
	var ny := clampi(ceili(r.size.y), 1, 7)
	var count := {}
	for y in ny:
		for x in nx:
			var id := map.at(r.position + r.size * Vector2((x + 0.5) / nx, (y + 0.5) / ny))
			count[id] = count.get(id, 0) + 1
	return _winner(count)


var _sure := true        # whether the last one asked for was the only one

func _winner(count: Dictionary) -> int:
	count.erase(-1)
	if count.is_empty():
		return 0
	if count.size() == 1:
		return count.keys()[0]
	# Several fills of the same color count together.
	var by := {}
	for id: int in count:
		var c := _from[id].to_rgba32()
		by[c] = by.get(c, 0) + count[id]
	_sure = by.size() == 1
	var best := -1
	for id: int in count:
		if best == -1:
			best = id
			continue
		var a: int = by[_from[id].to_rgba32()]
		var b: int = by[_from[best].to_rgba32()]
		if a > b or a == b and (count[id] > count[best] or count[id] == count[best] and id > best):
			best = id
	return best


# The color lines lie on. Around a box: the one outside of it
func _along(w: Walk, s: Shape) -> int:
	_sure = true
	if w.map.plain:
		return w.map.ground
	var count := {}
	var mid := s.box.get_center()
	var out := 0.0
	if s.closed or (s.polys.size() == 1 and s.polys[0][0].distance_to(s.polys[0][-1]) < 0.5):
		out = 1.0 + w.st.wide * _scale(w.st.at) * 0.5
	var every := maxi(1, s.polys.size() / 12)
	for i in range(0, s.polys.size(), every):
		var p := s.polys[i]
		if out > 0.0 and s.polys.size() > 1:
			mid = (p[0] + p[p.size() / 2]) * 0.5
		var steps := maxi(1, (p.size() - 1) / 12)
		for k in range(0, p.size() - 1, steps):
			var a := p[k]
			var b := p[k + 1]
			var n := clampi(int(a.distance_to(b) / 3.0), 1, 10)
			for j in n:
				var q := a.lerp(b, (j + 0.5) / n)
				if out > 0.0:
					q += (q - mid).normalized() * out
				if w.st.clip.has_point(q):
					var id := w.map.at(q)
					count[id] = count.get(id, 0) + 1
	return _winner(count)


static func _scale(t: Transform2D) -> float:
	return sqrt(absf(t.determinant()))


func _new_fill(c: Color, to := Color.BLACK, keep := 0) -> int:
	if _from.size() > 65000:
		return 0
	_from.append(Color(c, 1.0))
	_to.append(to)
	_as_is.append(keep)
	_light_on.append(0)
	return _from.size() - 1


# Keeps in mind that a shape is there now. bands: how many fills after id belong to it, one for each part of a gradient
func _fill(w: Walk, s: Shape, holes: bool, id: int, shading: Shading = null, back := Transform2D.IDENTITY, bands := 1) -> void:
	var st := w.st
	w.painted = true
	if _hidden > 0 or st.by_text or w.sign or id <= 0:
		return
	var map := w.map
	var r := s.box.intersection(st.clip)
	if r.size.x < 0.4 or r.size.y < 0.4:
		return
	if map.plain and bands == 1 and _as_is[id] == 0 and _near(_from[id], _from[map.ground]) < 0.002:
		return              # white on white
	map.plain = false
	var px := Rect2i(Vector2i(r.position.round()), Vector2i.ZERO)
	px.end = Vector2i(r.end.round())
	px.size = px.size.max(Vector2i.ONE)
	px = px.intersection(Rect2i(Vector2i.ZERO, map.size))
	if not px.has_area():
		return
	var c := map.mark(id)
	if st.hole == null and bands == 1:
		if s.square:
			map.img.fill_rect(px, c)
			return
		_spans(s, holes, st.clip)
		_draw(map.img, s.spans, Vector2i.ZERO, c)
		return
	# With a gradient or a clip: on a sheet of its own first
	var part := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
	if s.square:
		part.fill(c)
	else:
		_spans(s, holes, st.clip)
		_draw(part, s.spans, px.position, c)
	if st.hole != null:
		var cut := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
		cut.blit_rect_mask(part, _hole_part(st, px), Rect2i(Vector2i.ZERO, px.size), Vector2i.ZERO)
		part = cut
	if bands > 1:
		var sheet := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
		var step := maxi(1, maxi(px.size.x, px.size.y) / 32)
		for y in range(0, px.size.y, step):
			for x in range(0, px.size.x, step):
				var t := _place(shading, back * (Vector2(px.position) + Vector2(x + step * 0.5, y + step * 0.5)))
				if t >= 0.0:
					sheet.fill_rect(Rect2i(x, y, step, step), map.mark(id + mini(int(t * bands), bands - 1)))
		var cut := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
		cut.blit_rect_mask(sheet, part, Rect2i(Vector2i.ZERO, px.size), Vector2i.ZERO)
		part = cut
	map.img.blend_rect(part, Rect2i(Vector2i.ZERO, px.size), px.position)


# How far along a gradient a point is, 0 to 1. -1: it isn't painted there
static func _place(s: Shading, p: Vector2) -> float:
	var n := s.n
	var t := 0.0
	var a := Vector2(n[0], n[1])
	if s.type == 2:
		var d := Vector2(n[2], n[3]) - a
		t = (p - a).dot(d) / maxf(d.length_squared(), 1e-9)
	else:
		# Good enough for a map: circles that don't move much
		var b := Vector2(n[3], n[4])
		t = (p.distance_to(a) - n[2]) / (n[5] - n[2]) if absf(n[5] - n[2]) > 1e-6 else 0.5
		if a != b:
			t = clampf(t, 0.0, 1.0)
			t = (p.distance_to(a.lerp(b, t)) - n[2]) / (n[5] - n[2]) if absf(n[5] - n[2]) > 1e-6 else 0.5
	if (t < 0.0 and not s.before) or (t > 1.0 and not s.after):
		return -1.0
	return clampf(t, 0.0, 1.0)


func _hole_part(st: State, px: Rect2i) -> Image:
	var out := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
	out.blit_rect(st.hole, Rect2i(px.position - st.hole_at, px.size), Vector2i.ZERO)
	return out


static func _draw(img: Image, spans: PackedInt32Array, off: Vector2i, c: Color) -> void:
	for i in range(0, spans.size(), 3):
		img.fill_rect(Rect2i(spans[i + 1] - off.x, spans[i] - off.y, spans[i + 2] - spans[i + 1], 1), c)


func _clip(w: Walk, s: Shape, holes: bool) -> void:
	var st := w.st
	if s.polys.is_empty():
		st.clip = Rect2(st.clip.position, Vector2.ZERO)
		return
	var r := st.clip.intersection(s.box)
	if not s.square and r.size.x > 2.0 and r.size.y > 2.0:
		_spans(s, holes, st.clip)
		var px := Rect2i(Vector2i(r.position.floor()), Vector2i.ZERO)
		px.end = Vector2i(r.end.ceil())
		var part := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
		_draw(part, s.spans, px.position, Color.WHITE)
		if st.hole != null:
			var cut := Image.create_empty(px.size.x, px.size.y, false, Image.FORMAT_RGBA8)
			cut.blit_rect_mask(part, _hole_part(st, px), Rect2i(Vector2i.ZERO, px.size), Vector2i.ZERO)
			part = cut
		st.hole = part
		st.hole_at = px.position
	st.clip = r


# ---------------------------------------------------------------- What is painted

# Notes down that something is painted right before `at`. big: how much of the map it covers, for areas
func _hit(w: Walk, at: int, kind: int, line: bool, under: int, box: Rect2, size := -1.0, big := 0.0) -> Hit:
	var st := w.st
	var h := Hit.new()
	h.kind = kind
	h.ink = st.s if line else st.f
	h.line = line
	h.size = size
	h.under = maxi(under, 0)
	h.one = _sure
	h.a = st.sa if line else st.a
	h.mode = st.mode if h.under >= _alone else "Normal"
	h.mask = st.mask
	var c := h.ink.c
	if h.ink.pat != "":
		h.look = _pattern(w, h.ink.pat, h.under)
		if h.look != null and not h.look.bare:
			c = h.look.c
	w.todo.append([HIT, at, at, h])
	h.map = w.map
	var part := box.intersection(st.clip)
	h.box = Rect2(part.position * w.map.unit, part.size * w.map.unit)
	_order.append(h)
	if kind == LINE:
		_lines[c.to_rgba32()] = true
	if kind == TEXT and not h.ink.handed:
		# A dark box with light text on it stays dark.
		if PdfLook.oklab(c).x > PdfLook.oklab(_from[h.under]).x + 0.25:
			_light_on[h.under] = 1
	if kind == AREA:
		var b := _from[h.under]
		var bands := 1
		if h.look != null and h.look.shading != null and h.look.shading.type in [2, 3]:
			bands = 12
		for i in bands:
			var one := c if bands == 1 else h.look.shading.from[i * (h.look.shading.from.size() - 1) / (bands - 1)]
			var id := _new_fill(b.lerp(_blend(h.mode, b, one), h.a * (0.5 if st.mask else 1.0)), Color.BLACK, _as_is[h.under] if h.a < 0.6 or st.mask else 0)
			if i == 0:
				h.fill = id
		if w.map == _map and (big > w.map.size.x * w.map.size.y * 0.3 or size > 3.0 and (part.size.x > w.map.size.x * 0.9 or part.size.y > w.map.size.y * 0.9)):
			_light_on[h.fill] = 1
		if h.look == null and size > 0.0 and size > _big.get(c.to_rgba32(), 0.0):
			_big[c.to_rgba32()] = size
	return h


func _paint(w: Walk, from: int, path: String, op: String, clip_with: String) -> bool:
	var st := w.st
	var fills := op in ["f", "F", "f*", "B", "B*", "b", "b*"]
	var lines := op in ["S", "s", "B", "B*", "b", "b*"]
	var holes := op.ends_with("*")
	var s: Shape = null
	var wide := st.wide * _scale(st.at)      # how thick the line is, in cells
	if fills or clip_with != "" or not w.map.plain or wide >= 2.0:
		s = _shape(path, st.at)
		if op == "s" or op.begins_with("b"):
			s.closed = true
	var fill: Hit = null
	var draw: Hit = null
	if fills and not s.polys.is_empty():
		var id := _under(w, s, holes)
		var m := _measure(s)
		var r := s.box.intersection(st.clip)
		fill = _hit(w, from, TEXT if st.by_text else AREA, false, id, s.box, m.x * 2.0 / m.y * w.map.unit, minf(m.x, r.get_area() if r.has_area() else 0.0))
	if lines:
		draw = _hit(w, from, TEXT if st.by_text else LINE, true, _along(w, s) if s != null and not s.polys.is_empty() else w.map.ground, s.box.grow(wide * 0.5) if s != null else Rect2(), wide * w.map.unit)
	if fill != null and fill.fill > 0:
		_fill_hit(w, s, holes, fill)
	if draw != null and wide >= 2.0 and s.polys.size() < 200:
		draw.fill = _new_fill(_from[draw.under].lerp(draw.ink.c, draw.a))
		_fill(w, _thick(s, wide * 0.5), false, draw.fill)
	if clip_with != "":
		_clip(w, s, clip_with.ends_with("*"))
	return true


func _fill_hit(w: Walk, s: Shape, holes: bool, h: Hit) -> void:
	if h.mask:
		# A soft shadow doesn't count: what is on it still lies on what is under it.
		var c := h.look.c if h.look != null else h.ink.c
		if c.get_luminance() < 0.4 and _spread(c) < 0.12:
			return
	if h.look != null and h.look.shading != null and h.look.shading.type in [2, 3]:
		# A pattern stays where it is, however the page was moved since the beginning.
		var to := _ground(w) * PdfColors.matrix(PdfColors.numbers(get_text(h.look.dict.get("Matrix", ""))))
		_fill(w, s, holes, h.fill, h.look.shading, to.affine_inverse(), 12)
	else:
		_fill(w, s, holes, h.fill)


var _grounds: Array[Transform2D] = []       # where patterns begin, for the page and each drawing in it

func _ground(_w: Walk) -> Transform2D:
	return _grounds[-1] if not _grounds.is_empty() else Transform2D.IDENTITY


# Thick lines as an area
func _thick(s: Shape, half: float) -> Shape:
	var out := Shape.new()
	for p in s.polys:
		for i in mini(p.size() - 1, 300):
			var side := (p[i + 1] - p[i]).orthogonal().normalized() * half
			# All the same way around, or they would cancel each other out
			out.polys.append(PackedVector2Array([p[i] + side, p[i + 1] + side, p[i + 1] - side, p[i] - side]))
	return _boxed(out)


# Many fills in a row can be one shape: strips of a gradient, a colored surface.
func _find_groups(map: Canvas) -> void:
	var kinds := PackedInt32Array()
	var colors := PackedColorArray()
	var boxes: Array[Rect2] = []
	var areas := 0
	if _order.size() > 20000:
		return
	for h in _order:
		var plain := h.look == null and not h.ink.handed and h.a > 0.995 and h.mode == "Normal" and not h.mask and h.map == map and _as_is[h.under] == 0
		kinds.append(h.kind if plain else 9)
		colors.append(h.ink.c)
		boxes.append(h.box)
		areas += 1 if h.kind == AREA else 0
	if areas < 6:
		return
	for l in Policy.groups(kinds, colors, boxes):
		var g := Group.new()
		for i in l:
			_order[i].group = g
			_order[i].nth = g.hits.size()
			g.hits.append(_order[i])


# ---------------------------------------------------------------- Text

func _show(w: Walk, from: int, tm: Transform2D, show: String, list: bool) -> void:
	var st := w.st
	var id := w.map.ground
	_sure = true
	if not w.map.plain:
		var t := st.at * tm
		var long := maxf(_wide(st, show, list), absf(st.size) * 0.3 * st.stretch)
		var count := {}
		var n := clampi(int(long * t.x.length() / 2.0), 2, 14)
		for i in n:
			for up: float in [0.12, 0.45]:
				var k := w.map.at(t * Vector2(long * (i + 0.5) / n, st.size * up))
				count[k] = count.get(k, 0) + 1
		id = _winner(count)
	if st.draw in [0, 2, 4, 6]:
		_hit(w, from, TEXT, false, id, Rect2())
	if st.draw in [1, 2, 5, 6]:
		_hit(w, from, TEXT, true, id, Rect2())


# About how wide a text is. Not exact, but good enough to see what it lies on
func _wide(st: State, show: String, list: bool) -> float:
	var n := 0.0
	var back := 0.0
	if list:
		for m in PDFImporter._get_rx("(?s)(\\((?:[^()\\\\]++|\\\\.|(?1))*+\\))|<([0-9A-Fa-f\\s]*+)>|[-+.\\d]+").search_all(show):
			if m.get_string(1) != "":
				n += _signs(m.get_string(1))
			elif m.get_start(2) != -1:
				n += (m.get_end(2) - m.get_start(2)) * 0.25
			else:
				back += m.get_string().to_float()
	elif show.begins_with("<"):
		n = (show.length() - 2) * 0.25
	else:
		n = _signs(show)
	return (n * 0.5 - back / 1000.0) * st.size * st.stretch


func _signs(t: String) -> float:
	var n := t.length() - 2.0 - t.count("\\") * 0.8
	# Two bytes for each letter: many of them are 0 or strange.
	return n * 0.5 if t.length() > 3 and t.unicode_at(1) in [32, 0x100] and t.unicode_at(3) in [32, 0x100] else n


# Fonts whose letters are drawings with colors of their own
func _font(w: Walk, m: RegExMatch, name_: String) -> bool:
	var t: String = _names(w.res, "Font").get(name_, "")
	if t == "" or w.sign:
		return true
	var key := "F" + t
	if not _forms.has(key):
		_forms[key] = {}
		var d := PdfColors.dict(get_text(t))
		if d.get("Subtype", "") == "/Type3":
			var procs := PdfColors.dict(get_text(d.get("CharProcs", "")))
			var signs := {}
			var r := Res.new()          # one set of names for all letters of a font
			r.all = PdfColors.dict(get_text(d["Resources"])) if d.has("Resources") else w.res.all.duplicate()
			for k: String in procs:
				var raw: Variant = _unpack(PdfColors.ref(procs[k]))
				if raw == null or raw.size() > 200000 or PDFImporter._get_rx("\\sd0\\s").search(_latin(raw.slice(0, 200), " ")) == null:
					continue
				var g := Walk.new()
				g.sign = true
				g.deep = w.deep + 1
				g.raw = raw
				g.map = Canvas.new(Vector2i(32, 32), 0.3, w.map.ground)
				g.st = State.new()
				g.st.at = Transform2D.IDENTITY.scaled(Vector2(32, 32)) * PdfColors.matrix(PdfColors.numbers(get_text(d.get("FontMatrix", "[0.001 0 0 0.001 0 0]"))))
				g.st.clip = Rect2(-1e5, -1e5, 2e5, 2e5)
				g.st.f = Ink.new()
				g.st.f.handed = true
				g.st.s = g.st.f
				g.res = r
				if not _walk(g):
					return false
				var own := false
				for e: Array in g.todo:
					own = own or e[0] in [SWAP, READY] or e[0] == HIT and not (e[3] as Hit).ink.handed
				if own:
					signs[k] = g
			if not signs.is_empty():
				_forms[key] = {"font": d, "procs": procs, "signs": signs, "res": r, "ref": t}
	if not (_forms[key] as Dictionary).is_empty():
		w.todo.append([SWAP, m.get_start(9) - 1, m.get_end(9), ["font", _forms[key]]])
	return true


# ---------------------------------------------------------------- Patterns and gradients

func _pattern(w: Walk, name_: String, under: int) -> Pattern:
	var t: String = _names(w.res, "Pattern").get(name_, "")
	var key := "P%s|%d" % [t, under]
	if t == "":
		return null
	if _forms.has(key):
		return _forms[key]
	_forms[key] = null
	var d := PdfColors.dict(get_text(t))
	var p := Pattern.new()
	p.dict = d
	if d.get("PatternType", "") == "2":
		p.shading = _shading(d.get("Shading", ""), w.res)
		if p.shading == null:
			return null
		p.c = _middle(p.shading.from)
	elif PdfColors.is_ref(t):
		var raw: Variant = _unpack(PdfColors.ref(t))
		if raw == null:
			return null
		p.bare = d.get("PaintType", "1") == "2"
		var g := Walk.new()
		g.raw = raw
		g.deep = w.deep + 1
		g.form = d
		g.res = Res.new()
		g.res.all = PdfColors.dict(get_text(d["Resources"])) if d.has("Resources") else w.res.all.duplicate()
		p.tile = g
		if not p.bare:
			var n := PdfColors.numbers(get_text(d.get("BBox", "[0 0 1 1]")))
			if n.size() < 4:
				return null
			var r := Rect2(n[0], n[1], n[2] - n[0], n[3] - n[1]).abs()
			if not r.has_area():
				return null
			var big := _scale(_grounds[0] * PdfColors.matrix(PdfColors.numbers(get_text(d.get("Matrix", "")))))
			var cell := maxf(r.size.x, r.size.y) / clampf(maxf(r.size.x, r.size.y) * big * 2.0, 12.0, 200.0)
			g.map = Canvas.new(Vector2i((r.size / cell).ceil()), cell * big * w.map.unit, under)
			g.st = State.new()
			g.st.at = Transform2D(Vector2(1.0 / cell, 0), Vector2(0, -1.0 / cell), Vector2(-r.position.x / cell, r.end.y / cell))
			g.st.clip = Rect2(Vector2.ZERO, g.map.size)
			g.st.f = Ink.new()
			g.st.s = Ink.new()
			_grounds.append(g.st.at)
			var fine := _walk(g)
			_grounds.pop_back()
			if not fine:
				return null
			var sum := PackedColorArray()
			for y in 6:
				for x in 6:
					sum.append(_from[maxi(0, g.map.at(Vector2(g.map.size) * Vector2((x + 0.5) / 6.0, (y + 0.5) / 6.0)))])
			p.c = _middle(sum)
	else:
		return null
	_forms[key] = p
	return p


static func _middle(l: PackedColorArray) -> Color:
	var sum := Color(0, 0, 0, 1)
	for c in l:
		sum += c
	return Color(sum.r / maxi(1, l.size()), sum.g / maxi(1, l.size()), sum.b / maxi(1, l.size()))


func _shading(t: String, r: Res) -> Shading:
	var key := "S" + t
	if not _doc.made.has(key):
		_doc.made[key] = _read_shading(t, r)
	return _doc.made[key]


func _read_shading(t: String, r: Res) -> Shading:
	var d := PdfColors.dict(get_text(t))
	var s := Shading.new()
	s.dict = d
	s.type = int(get_text(d.get("ShadingType", "0")))
	var space := _space(d.get("ColorSpace", ""), r)
	if space == null or space.kind == PdfColors.PATTERN:
		return null
	var fns := PdfColors.functions(d["Function"], self) if d.has("Function") else ([] as Array[Fn])
	if d.has("Function") and fns.is_empty():
		return null
	var frame := PdfColors.numbers(get_text(d.get("BBox", "")))
	if frame.size() >= 4:
		s.box = Rect2(frame[0], frame[1], frame[2] - frame[0], frame[3] - frame[1]).abs()
	match s.type:
		1:
			var b := PdfColors.numbers(get_text(d.get("Domain", "[0 1 0 1]")))
			if fns.is_empty() or b.size() < 4:
				return null
			s.domain = b
			if not s.box.has_area():
				s.box = PdfColors.matrix(PdfColors.numbers(get_text(d.get("Matrix", "")))) * Rect2(b[0], b[2], b[1] - b[0], b[3] - b[2]).abs()
			for y in 17:
				for x in 17:
					s.from.append(_eval(fns, space, PackedFloat64Array([lerpf(b[0], b[1], x / 16.0), lerpf(b[2], b[3], y / 16.0)])))
		2, 3:
			s.n = PdfColors.numbers(get_text(d.get("Coords", "")))
			var b := PdfColors.numbers(get_text(d.get("Domain", "[0 1]")))
			if fns.is_empty() or s.n.size() < (4 if s.type == 2 else 6) or b.size() < 2:
				return null
			s.domain = b
			var e := get_text(d.get("Extend", ""))
			var both := e.replace("[", " ").replace("]", " ").split(" ", false)
			s.before = both.size() > 0 and both[0] == "true"
			s.after = both.size() > 1 and both[1] == "true"
			var many := 32
			for f in fns:
				if f.type == 3 or f.type == 0 and f.size[0] > 40 or f.type == 4:
					many = 64
			for i in many:
				s.from.append(_eval(fns, space, PackedFloat64Array([lerpf(b[0], b[1], i / (many - 1.0))])))
			for i in many - 1:
				if many == 64 and _near(s.from[i], s.from[i + 1]) > 0.2:
					# It has a hard edge somewhere: a closer look
					s.from.clear()
					for k in 512:
						s.from.append(_eval(fns, space, PackedFloat64Array([lerpf(b[0], b[1], k / 511.0)])))
					break
		4, 5, 6, 7:
			if not PdfColors.is_ref(t):
				return null
			s.id = PdfColors.ref(t)
			var range_ := PdfColors.numbers(get_text(d.get("Decode", "")))
			if range_.size() >= 4 and not s.box.has_area():
				s.box = _net_box(s, range_)
			if not fns.is_empty():
				if range_.size() < 6:
					return null
				s.domain = range_.slice(4, 6)
				for i in 32:
					s.from.append(_eval(fns, space, PackedFloat64Array([lerpf(range_[4], range_[5], i / 31.0)])))
			elif not _read_net(s, space, range_):
				return null
		_:
			return null
	return s


func _eval(fns: Array[Fn], space: Space, v: PackedFloat64Array) -> Color:
	var got := PackedFloat64Array()
	for f in fns:
		got.append_array(f.at(v))
	return PdfColors.rgb(space, got)


static func _bits(b: PackedByteArray, at: int, n: int) -> int:
	var v := 0
	var first := at >> 3
	var last := (at + n - 1) >> 3
	for i in range(first, last + 1):
		v = v << 8 | b[i]
		if i - first == 7:
			break
	return v >> maxi(0, (last + 1) * 8 - at - n) & ((1 << n) - 1)


# The colors in the data of a net. from: one after the other, corners: where each one is, in bits, and how large a set is
func _read_net(s: Shading, space: Space, range_: PackedFloat64Array) -> bool:
	var data := unpacked(s.id)
	var xy := int(get_text(s.dict.get("BitsPerCoordinate", "0")))
	var bits := int(get_text(s.dict.get("BitsPerComponent", "0")))
	var flag := int(get_text(s.dict.get("BitsPerFlag", "0"))) if s.type != 5 else 0
	if data.is_empty() or xy < 1 or bits < 1 or xy > 32 or bits > 16 or range_.size() < 4 + space.n * 2 or space.n < 1:
		return false
	var at := 0
	var all := data.size() * 8
	var top := float((1 << bits) - 1)
	while at < all:
		var start := at
		var points := 1
		var colors := 1
		if s.type > 5:
			if at + flag > all:
				break
			var more := _bits(data, at, flag) & 3 != 0
			points = (16 if s.type == 7 else 12) - (4 if more else 0)
			colors = 2 if more else 4
		at += flag + points * xy * 2
		if at + colors * space.n * bits > all:
			break
		s.corners.append_array([start, at - start, colors])
		for c in colors:
			var v := PackedFloat64Array()
			for k in space.n:
				v.append(lerpf(range_[4 + k * 2], range_[5 + k * 2], _bits(data, at, bits) / top))
				at += bits
			s.from.append(PdfColors.rgb(space, v))
		at = (at + 7) >> 3 << 3
		if s.from.size() > 6000:
			return false
	return not s.from.is_empty()


# About how far a net goes: some of its points
func _net_box(s: Shading, range_: PackedFloat64Array) -> Rect2:
	var data := unpacked(s.id)
	var xy := int(get_text(s.dict.get("BitsPerCoordinate", "0")))
	var bits := int(get_text(s.dict.get("BitsPerComponent", "0")))
	var flag := int(get_text(s.dict.get("BitsPerFlag", "0"))) if s.type != 5 else 0
	if xy < 1 or xy > 32 or bits < 1:
		return Rect2()
	var each := 1 if s.dict.has("Function") else (range_.size() - 4) / 2
	var out := Rect2()
	var at := 0
	var all := data.size() * 8
	var top := float((1 << xy) - 1)
	var n := 0
	while at < all and n < 4000:
		var points := 1
		var colors := 1
		if s.type > 5:
			if at + flag > all:
				break
			var more := _bits(data, at, flag) & 3 != 0
			points = (16 if s.type == 7 else 12) - (4 if more else 0)
			colors = 2 if more else 4
		at += flag
		if at + points * xy * 2 > all:
			break
		for i in points:
			var p := Vector2(lerpf(range_[0], range_[1], _bits(data, at, xy) / top), lerpf(range_[2], range_[3], _bits(data, at + xy, xy) / top))
			at += xy * 2
			out = Rect2(p, Vector2(0.01, 0.01)) if n == 0 else out.expand(p)
			n += 1
		at = (at + colors * each * bits + 7) >> 3 << 3
	return out


# The gradient with other colors: where to find it
func _shading_text(s: Shading, to: PackedColorArray, b: Color, bd: Color) -> String:
	var d := s.dict.duplicate()
	d["ColorSpace"] = "/DeviceRGB"
	if d.has("Background"):
		d.erase("Background")
	if not d.has("Function"):
		# The same data, with the new colors in it
		var data := unpacked(s.id)
		var out := PackedByteArray()
		var k := 0
		for i in range(0, s.corners.size(), 3):
			var at := s.corners[i]
			var n := s.corners[i + 1]
			out.append_array(data.slice(at >> 3, (at + n) >> 3))
			var left := n & 7
			var v := _bits(data, at + n - left, left) if left > 0 else 0
			for c in s.corners[i + 2]:
				for x: float in [to[k].r, to[k].g, to[k].b]:
					v = v << 8 | clampi(roundi(x * 255.0), 0, 255)
					out.append(v >> left & 255)
					v &= (1 << left) - 1
				k += 1
			if left > 0:
				out.append(v << (8 - left) & 255)
		d["BitsPerComponent"] = "8"
		var r := PdfColors.numbers(get_text(d["Decode"]))
		d["Decode"] = "[%s %s %s %s 0 1 0 1 0 1]" % [str(r[0]), str(r[1]), str(r[2]), str(r[3])]
		return "%d 0 R" % _stream(d, out)
	var table := PackedByteArray()
	for c in to:
		table.append_array([c.r8, c.g8, c.b8])
	var f := {"FunctionType": "0", "Range": "[0 1 0 1 0 1]", "BitsPerSample": "8"}
	if s.type == 1:
		f["Domain"] = "[%f %f %f %f]" % [s.domain[0], s.domain[1], s.domain[2], s.domain[3]]
		f["Size"] = "[65 65]"
		table.clear()
		for y in 65:
			for x in 65:
				var i := mini(x / 4, 15)
				var k := mini(y / 4, 15) * 17 + i
				var c := to[k].lerp(to[k + 1], x / 4.0 - i).lerp(to[k + 17].lerp(to[k + 18], x / 4.0 - i), y / 4.0 - k / 17)
				table.append_array([c.r8, c.g8, c.b8])
	else:
		f["Domain"] = "[%f %f]" % [s.domain[0], s.domain[1]]
		f["Size"] = "[%d]" % to.size()
	d["Function"] = "%d 0 R" % _stream(f, table)
	if s.id != -1:
		return "%d 0 R" % _stream(d, unpacked(s.id))
	return PdfColors.text(d)


# The new colors of a gradient
func _ramp(from: PackedColorArray, s: Shading, b: Color, bd: Color) -> PackedColorArray:
	var key := [from, b, bd, "ramp"]
	if _doc.made.has(key):
		return _doc.made[key]
	var shape := 0
	var turned := false
	if s != null:
		shape = 0 if s.type == 2 else (1 if s.type == 3 else 2)
		turned = s.type == 3 and s.n[5] < s.n[2]
	# The same color several times in a row counts once.
	var l := PackedColorArray()
	var runs := PackedInt32Array()
	for c in from:
		if l.is_empty() or _near(l[-1], c) > 0.001:
			l.append(c)
		runs.append(l.size() - 1)
	if turned:
		l.reverse()
	var some := Policy.paint_ramp(l, b, bd, _doc.look, shape)
	if turned:
		some.reverse()
	var out := PackedColorArray()
	for i in runs:
		out.append(some[i])
	_doc.made[key] = out
	return out


# The command "sh": a gradient over everything that isn't cut off
func _wash(w: Walk, m: RegExMatch, name_: String) -> void:
	var t: String = _names(w.res, "Shading").get(name_, "")
	if t == "":
		return
	var s := _shading(t, w.res)
	var area := Shape.new()
	var c := w.st.clip
	if s != null and s.box.has_area():
		c = c.intersection(w.st.at * s.box)
	area.polys.append(PackedVector2Array([c.position, Vector2(c.end.x, c.position.y), c.end, Vector2(c.position.x, c.end.y)]))
	_boxed(area)
	var p := Pattern.new()
	p.shading = s
	p.c = _middle(s.from) if s != null else Color.GRAY
	var was := w.st.f
	w.st.f = Ink.new()
	w.st.f.c = p.c
	var h := _hit(w, m.get_start(), AREA, false, _under(w, area, false), area.box, 1000.0, c.get_area())
	w.st.f = was
	w.todo.pop_back()
	h.look = p
	if s != null and s.type in [2, 3]:
		# One fill for each part of it
		var b := _from[h.under]
		for i in 12:
			var id := _new_fill(b.lerp(s.from[i * (s.from.size() - 1) / 11], h.a * (0.5 if h.mask else 1.0)))
			if i == 0:
				h.fill = id
		_fill(w, area, false, h.fill, s, w.st.at.affine_inverse(), 12)
	elif h.fill > 0 and s != null and (s.type < 4 or s.box.has_area()):
		_fill(w, area, false, h.fill)
	w.todo.append([SWAP, m.get_start(), m.get_end(), ["sh", h, name_]])


# ---------------------------------------------------------------- Pictures and drawings

func _thing(w: Walk, m: RegExMatch, name_: String) -> bool:
	var t: String = _names(w.res, "XObject").get(name_, "")
	if t == "":
		return true
	var id := PdfColors.ref(t)
	var d := PdfColors.dict(get_text(id))
	var hide := d.has("OC") and _is_off(d["OC"])
	if hide:
		_hidden += 1
	var fine := true
	var kind := get_text(d.get("Subtype", "")).strip_edges()
	if kind == "/Image":
		_picture(w, m, id, d, name_)
	elif kind == "/Form" or d.has("BBox"):
		fine = _form(w, m, id, d)
	if hide:
		_hidden -= 1
	return fine


func _form(w: Walk, m: RegExMatch, id: int, d: Dictionary) -> bool:
	if _forms.has(-id):
		return true             # draws itself
	var st := w.st
	var n := PdfColors.numbers(get_text(d.get("BBox", "")))
	var at := st.at * PdfColors.matrix(PdfColors.numbers(get_text(d.get("Matrix", ""))))
	var clip := st.clip
	var s: Shape = null
	if n.size() >= 4:
		s = _shape("%f %f %f %f re" % [n[0], n[1], n[2] - n[0], n[3] - n[1]], at)
		clip = clip.intersection(s.box)
	var own := d.has("Group")          # it is painted on its own first, and then put on the page
	var g := State.new()
	var under := _most_in(w.map, clip if clip.has_area() else Rect2(st.clip.position, Vector2.ONE))
	var key := [id, st.f.c, st.s.c, st.f.pat, st.s.pat, 1.0 if own else st.a, 1.0 if own else st.sa, "" if own else st.mode, st.mask, under, roundi(_scale(at) * 50.0), st.by_text]
	var one := _sure or minf(clip.size.x, clip.size.y) < 4.0
	var ready := [st.mode, st.a, st.sa, under]
	w.todo.append([READY, m.get_start(), m.get_start(), ready])
	if one and _forms.has(key):
		var was: Walk = _forms[key]
		if not was.painted or maxf(clip.size.x, clip.size.y) < 6.0:
			w.todo.append([SWAP, m.get_start(), m.get_end(), ["form", was]])
			return true
	var raw: Variant = _unpack(id)
	if raw == null:
		return _no("drawing packed")
	g = st.copy()
	g.at = at
	g.clip = clip
	if own:
		g.a = 1.0
		g.sa = 1.0
		g.mode = "Normal"
		g.mask = false
	var o := Walk.new()
	o.raw = raw
	o.form = d
	o.deep = w.deep + 1
	o.map = w.map
	o.st = g
	o.sign = w.sign
	o.a0 = g.a
	o.sa0 = g.sa
	o.mode0 = "Normal" if own else st.mode
	o.res = Res.new()
	o.res.all = PdfColors.dict(get_text(d["Resources"])) if d.has("Resources") else w.res.all.duplicate()
	_forms[-id] = true
	_grounds.append(at)
	var was_alone := _alone
	if own and PdfColors.dict(get_text(d["Group"])).get("I", "") == "true":
		_alone = _from.size()
	var fine := _walk(o)
	_alone = was_alone
	_grounds.pop_back()
	_forms.erase(-id)
	if not fine:
		return false
	w.painted = w.painted or o.painted
	if one:
		_forms[key] = o
	w.todo.append([SWAP, m.get_start(), m.get_end(), ["form", o]])
	return true


# Where a picture ends up, as a shape
func _frame(st: State) -> Shape:
	var s := Shape.new()
	s.polys.append(PackedVector2Array([st.at * Vector2.ZERO, st.at * Vector2(1, 0), st.at * Vector2.ONE, st.at * Vector2(0, 1)]))
	s.closed = true
	return _boxed(s)


func _picture(w: Walk, m: RegExMatch, id: int, d: Dictionary, name_: String) -> void:
	var st := w.st
	var s := _frame(st)
	var under := _under(w, s, false)
	var from := m.get_start()
	if get_text(d.get("ImageMask", "")) == "true":
		# A stencil for the color that is set
		var dot := int(get_text(d.get("Width", "1"))) * int(get_text(d.get("Height", "1"))) == 1
		var h := _hit(w, from, AREA if dot else TEXT, false, under, s.box, 1000.0, s.box.get_area() if dot else 0.0)
		if dot:
			_fill_hit(w, s, false, h)
		return
	var end := Hit.new()
	end.kind = 9
	end.ink = st.f
	_order.append(end)
	if not d.has("Width") or w.sign:
		return
	var one := _one_color(id, d)
	if not one.is_empty():
		w.todo.append([READY, from, from, [st.mode, st.a, st.sa, under, one[1]]])
		if one[1]:
			return        # a shadow
		var c: Color = one[0]
		var was := st.f
		st.f = Ink.new()
		st.f.c = c
		var h := _hit(w, from, TEXT if one[2] else AREA, false, under, s.box, 1000.0, s.box.get_area())
		st.f = was
		w.todo.pop_back()
		if not d.has("SMask") and not d.has("Mask"):
			_fill(w, s, false, h.fill)
		w.todo.append([SWAP, from, m.get_end(), ["dot", h, d]])
		return
	if not _doc.pics.has(id):
		# In a note on the page, or somewhere else nobody looked
		var some: Array[int] = [id]
		if not _judge(some, {id: d}, {}):
			_no("pictures")
			return
	var known: Dictionary = _doc.pics[id]
	var photo: bool = known["photo"] and _doc.look.get("photos", true)
	if known.has("light") and s.box.get_area() > w.map.size.x * w.map.size.y * 0.1:
		_no("paper under uneven light")      # the shader knows how to do that
	var how := ""
	if not photo or not known.get("whole", false):
		how = _turnable(d)
	if not photo and _doc.look.get("photos", true) and _stays(known, d):
		photo = true
		known = {"photo": true, "whole": true, "small": known["small"], "cols": known["cols"], "rows": known["rows"]}
	if photo and how == "" and not known.get("whole", false):
		var marks: PackedByteArray = known["marks"]
		if known.get("torn", 0.0) > 0.1 or marks.count(PdfLook.M_PHOTO) < marks.size() / 50:
			photo = false         # more a drawing than a photo
		elif d.has("SMask") or d.has("Mask"):
			# It has a mask already: all or nothing
			photo = marks.count(PdfLook.M_PHOTO) > marks.size() / 3
			known = {"photo": photo, "whole": true, "small": known["small"], "cols": known["cols"], "rows": known["rows"]}
	if known.has("gain") and _from[under].get_luminance() < 0.96:
		# On a gray page, gray paper doesn't get white.
		known = known.duplicate()
		known.erase("gain")
	var ground := _from[under]
	if not photo and not known.has("gain") and ground.get_luminance() > 0.8 and ground.get_luminance() < 0.995 and _spread(ground) < 0.12:
		# White paper on a card that is nearly white: hardly to be seen, but in the dark it would be a black box.
		known = known.duplicate()
		known["gain"] = ground
	w.todo.append([READY, from, from, [st.mode, st.a, st.sa, under, false, photo]])
	if photo or how == "":
		_fill_picture(w, s, d, known, photo)
	else:
		# Can't be done in here. The one who shows the page has to turn it.
		_doc.why["rest %d" % id] = how
		var r := (_to_page * s.box.intersection(st.clip)).intersection(Rect2(0, 0, 1, 1))
		if r.has_area() and _hidden == 0:
			_rest.append(r)
		_fill(w, s, false, _new_fill(Color.WHITE, Color.WHITE, 2))
		return
	w.todo.append([SWAP, from, m.get_end(), ["picture", id, d, name_, photo, known if how == "" else {"photo": photo, "whole": true}, st.a]])


# Something dark already, or a colorful thing without paper around it, like a logo. That is no drawing on white.
func _stays(known: Dictionary, d: Dictionary) -> bool:
	var small: PackedByteArray = known.get("small", PackedByteArray())
	if small.is_empty():
		return false
	var seen := _seen(d)
	var cols: int = known["cols"]
	var rows: int = known["rows"]
	var many := 0
	var light := 0.0
	var strong := 0.0
	var paper := 0
	for y in rows:
		for x in cols:
			if not seen.is_empty() and seen[int((y + 0.5) * SEEN / rows) * SEEN + int((x + 0.5) * SEEN / cols)] == 0:
				continue
			var i := (y * cols + x) * 3
			var c := Color8(small[i], small[i + 1], small[i + 2])
			many += 1
			light += c.get_luminance()
			strong += _spread(c)
			if c.get_luminance() > 0.85 and _spread(c) < 0.1:
				paper += 1
	if many < cols * rows * 0.15:
		return false         # letters or lines
	if paper < many * 0.12 and light / many < 0.3 and seen.is_empty():
		return true
	return not seen.is_empty() and seen.count(0) > seen.size() * 0.05 and strong / many > 0.3 and paper < many * 0.12


# Which parts of a picture can be seen: 24 by 24 cells with a 1 or 0. Empty: all of them, or nobody knows
const SEEN := 24

func _seen(d: Dictionary) -> PackedByteArray:
	var with: String = d.get("SMask", d.get("Mask", ""))
	if not PdfColors.is_ref(with):
		return PackedByteArray()
	if not _doc.made.has("see" + with):
		var seen := PackedByteArray()
		var md := PdfColors.dict(get_text(with))
		var f := get_text(md.get("Filter", ""))
		var mw := int(get_text(md.get("Width", "1")))
		var mh := int(get_text(md.get("Height", "1")))
		var bits := 1 if get_text(md.get("ImageMask", "")) == "true" else int(get_text(md.get("BitsPerComponent", "8")))
		var data := unpacked(with) if not f.contains("DCT") and not f.contains("JPX") and not f.contains("CCITT") and not f.contains("JBIG2") and mw * mh < 20_000_000 else PackedByteArray()
		var row := (mw * bits + 7) / 8
		if data.size() >= row * mh and bits <= 8:
			var other := d.has("SMask") == PdfColors.clean(get_text(md.get("Decode", ""))).replace(" ", "").begins_with("[1")
			for y in SEEN:
				for x in SEEN:
					var v := _bits(data, (row * int((y + 0.5) * mh / SEEN)) * 8 + int((x + 0.5) * mw / SEEN) * bits, bits) * 2 >= (1 << bits) - 1
					seen.append(1 if v != other else 0)
		_doc.made["see" + with] = seen
	return _doc.made["see" + with]


# Puts a picture on the map, with its colors in rough steps.
func _fill_picture(w: Walk, s: Shape, d: Dictionary, known: Dictionary, photo: bool) -> void:
	var small: PackedByteArray = known.get("small", PackedByteArray())
	var seen := _seen(d)
	if _hidden > 0 or small.is_empty() and not seen.is_empty():
		return
	if small.is_empty():
		_fill(w, s, false, _new_fill(Color.GRAY, _dimmed(Color.GRAY)) if photo else _new_fill(Color.WHITE, _paper()))
		return
	var cols: int = known["cols"]
	var rows: int = known["rows"]
	var gain: Color = known.get("gain", Color.WHITE)
	var marks: PackedByteArray = known.get("marks", PackedByteArray())
	var mixed: bool = photo and not known.get("whole", false) and not marks.is_empty()
	var n := clampi(int(maxf(s.box.size.x, s.box.size.y) / 4.0), 1, SEEN)
	var ids := {}
	var at := w.st.at
	for y in n:
		var from := 0
		var was := -1
		for x in n + 1:
			var id := -1
			if x < n and (seen.is_empty() or seen[int((y + 0.5) * SEEN / n) * SEEN + int((x + 0.5) * SEEN / n)] == 1):
				var i := int((y + 0.5) * rows / n) * cols + int((x + 0.5) * cols / n)
				var stays: bool = photo and (not mixed or marks[i] == PdfLook.M_PHOTO)
				var c := Color8(small[i * 3], small[i * 3 + 1], small[i * 3 + 2])
				if not stays:
					c = Color(c.r * gain.r, c.g * gain.g, c.b * gain.b).clamp()
				c = Color(snappedf(c.r, 0.1), snappedf(c.g, 0.1), snappedf(c.b, 0.1))
				var key := [c, stays]
				if not ids.has(key):
					ids[key] = _new_fill(c, _dimmed(c) if stays else (_paper() if c == Color.WHITE else _look_up(_table(0), c)))
				id = ids[key]
			if id != was:
				if was > 0:
					var part := Shape.new()
					var a := Vector2(from, n - y - 1) / n
					var b := Vector2(x, n - y) / n
					part.polys.append(PackedVector2Array([at * a, at * Vector2(b.x, a.y), at * b, at * Vector2(a.x, b.y)]))
					_fill(w, _boxed(part), false, was)
				was = id
				from = x


func _dimmed(c: Color) -> Color:
	var k := float(_doc.look.get("photo_light", 0.9))
	return Color(c.r * k, c.g * k, c.b * k)


func _picture_inside(w: Walk, m: RegExMatch) -> bool:
	var d := PdfColors.dict("<<" + m.get_string(7) + ">>")
	var st := w.st
	var s := _frame(st)
	var under := _under(w, s, false)
	var stencil: String = d.get("IM", d.get("ImageMask", "false"))
	if stencil == "true":
		var dot := int(d.get("W", d.get("Width", "1"))) * int(d.get("H", d.get("Height", "1"))) == 1
		var h := _hit(w, m.get_start(), AREA if dot else TEXT, false, under, s.box, 1000.0, s.box.get_area() if dot else 0.0)
		if dot:
			_fill_hit(w, s, false, h)
		return true
	if w.sign:
		return true
	var t: String = d.get("CS", d.get("ColorSpace", ""))
	var long := {"G": "/DeviceGray", "RGB": "/DeviceRGB", "CMYK": "/DeviceCMYK", "I": "/Indexed"}
	if long.has(t.substr(1)):
		t = long[t.substr(1)]
	elif t.begins_with("["):
		t = t.replace("/I ", "/Indexed ").replace("/RGB ", "/DeviceRGB ").replace("/G ", "/DeviceGray ")
	var all := {"ColorSpace": t, "BitsPerComponent": d.get("BPC", d.get("BitsPerComponent", "8")), "Filter": d.get("F", d.get("Filter", "")), "Width": "1", "Height": "1"}
	if d.has("D") or d.has("Decode"):
		all["Decode"] = d.get("D", d.get("Decode", ""))
	w.todo.append([READY, m.get_start(), m.get_start(), [st.mode, st.a, st.sa, under, false, false]])
	var space := _space(t, w.res)
	if space == null or _turnable(all, space) != "":
		return true
	_fill(w, s, false, _new_fill(Color.WHITE, _paper()))
	w.todo.append([SWAP, m.get_start(7), m.get_end(7), ["inside", d, all, space]])
	return true


# Why the colors of a picture can't be changed. Empty when they can
func _turnable(d: Dictionary, space: Space = null) -> String:
	var f := get_text(d.get("Filter", ""))
	if f.contains("JPX"):
		return "JPX"
	if space == null:
		space = _space(d.get("ColorSpace", ""), Res.new())
	if space == null or space.kind == PdfColors.LAB or space.n > 4 or space.n < 1 or space.n == 2:
		return "space"
	if space.kind == PdfColors.INDEXED and space.table.is_empty():
		return "space"
	if space.n < 3:
		return ""
	var way := _which_way()
	if way == 0:
		return "nothing works"
	if int(get_text(d.get("Width", "1"))) * int(get_text(d.get("Height", "1"))) > (12_000_000 if way == 1 and space.n == 3 else 3_000_000):
		return "too large"
	return ""


# A picture that is nothing but one color: [color, whether it is a soft shadow, whether it is made of letters or lines]. Empty: it isn't
func _one_color(id: int, d: Dictionary) -> Array:
	var key := "1c%d" % id
	if _doc.made.has(key):
		return _doc.made[key]
	_doc.made[key] = []
	var f := get_text(d.get("Filter", ""))
	var many := int(get_text(d.get("Width", "1"))) * int(get_text(d.get("Height", "1")))
	var bits := int(get_text(d.get("BitsPerComponent", "8")))
	if f.contains("DCT") or f.contains("JPX") or f.contains("CCITT") or f.contains("JBIG2") or many > 3_000_000 or many < 1 or bits != 8 and many > 1:
		return []
	var raw: Variant = _raw(id)
	if raw == null or raw.size() > 20000 + many / 100:
		return []         # one color packs well
	var data := unpacked(id)
	var space := _space(d.get("ColorSpace", ""), Res.new())
	if data.is_empty() or space == null or space.n < 1 or space.kind == PdfColors.LAB:
		return []
	var v := PackedFloat64Array()
	if bits == 8:
		var n := space.n
		if data.size() < n:
			return []
		var gray := true
		for k in n:
			gray = gray and data[k] == data[0]
			v.append(data[k] if space.kind == PdfColors.INDEXED else data[k] / 255.0)
		if gray:
			if data.count(data[0]) < data.size():
				return []
		elif data.size() > 200000 or data != _again(data.slice(0, n), data.size()):
			return []
	else:
		for k in space.n:
			var x := _bits(data, k * bits, bits) if (k + 1) * bits <= data.size() * 8 and bits <= 16 else 0
			v.append(float(x) if space.kind == PdfColors.INDEXED else x / float((1 << bits) - 1))
	var dec := PdfColors.numbers(get_text(d.get("Decode", "")))
	if dec.size() == space.n * 2 and space.kind != PdfColors.INDEXED:
		for k in space.n:
			v[k] = lerpf(dec[k * 2], dec[k * 2 + 1], v[k])
	var c := PdfColors.rgb(space, v)
	var soft := false
	var signs := false
	if PdfColors.is_ref(d.get("SMask", "")) and c.get_luminance() < 0.4 and _spread(c) < 0.15:
		# Mostly half clear: a shadow. Mostly solid: letters or a drawing
		var md := PdfColors.dict(get_text(d["SMask"]))
		var mask := unpacked(d["SMask"])
		if get_text(md.get("BitsPerComponent", "8")) == "8" and not mask.is_empty():
			var none := mask.count(0)
			signs = none > mask.size() * 0.3 and _has_edges(mask, int(get_text(md.get("Width", "1"))))
			soft = mask.count(255) < (mask.size() - none) * 0.45 and not signs
	_doc.made[key] = [c, soft, signs]
	return _doc.made[key]


# Does a mask go from clear to solid within a point or two? Letters do, shadows don't.
static func _has_edges(b: PackedByteArray, w: int) -> bool:
	if w < 8:
		return false
	var rows := b.size() / w
	var hits := 0
	for i in mini(rows, 24):
		var at := (rows * i / mini(rows, 24)) * w
		for x in range(at + 2, mini(at + w, at + 1500)):
			if absi(b[x] - b[x - 2]) > 110:
				hits += 1
		if hits > 4:
			return true
	return false


static func _again(b: PackedByteArray, size: int) -> PackedByteArray:
	var out := b.duplicate()
	while out.size() < size:
		out.append_array(out)
	return out.slice(0, size)


# Looks at the pictures of a page nobody has looked at yet: photo or drawing?
func _look_at_pictures(page: int, r: Res) -> bool:
	var ids := {}
	_find_pictures(r, ids, {})
	var fresh: Array[int] = []
	for id: int in ids:
		var got: Variant = _doc.pics.get(id)
		if got == null or not got.has("small"):
			if _one_color(id, ids[id]).is_empty():
				fresh.append(id)
	if fresh.is_empty():
		return true
	var wide := {}
	for p: Array in PdfLook.placed(_doc.b, page).get("pics", []):
		if ((p[1] as Transform2D) * Rect2(0, 0, 1, 1)).intersection(p[2]).get_area() > 0.55:
			wide[p[0]] = true
	while not fresh.is_empty():
		if _late():
			return false
		if not _judge(fresh.slice(0, 10), ids, wide):
			return _no("pictures")
		fresh = fresh.slice(10)
	var all := PdfLook.recall_pictures(_doc.path)
	all.merge(_doc.pics, true)
	PdfLook.remember_pictures(_doc.path, all)
	return true


func _find_pictures(r: Res, ids: Dictionary, seen: Dictionary) -> void:
	for t: String in _names(r, "XObject").values() + _names(r, "Pattern").values():
		if not PdfColors.is_ref(t) or seen.has(t) or seen.size() > 3000:
			continue
		seen[t] = true
		var d := PdfColors.dict(get_text(t))
		if d.get("Subtype", "") == "/Image":
			if get_text(d.get("ImageMask", "")) != "true":
				ids[PdfColors.ref(t)] = d
		elif d.has("Resources"):
			var o := Res.new()
			o.all = PdfColors.dict(get_text(d["Resources"]))
			_find_pictures(o, ids, seen)


# Lays pictures out on a page of their own, each one twice: as it is, and black to see where it is clear.
func _judge(ids: Array[int], dicts: Dictionary, wide: Dictionary) -> bool:
	const SIDE := 480.0
	const CELL := SIDE / 3.0 + 4.0
	var spots := {}
	var draw := ""
	var names := ""
	for i in ids.size():
		var d: Dictionary = dicts[ids[i]]
		var px := Vector2(maxi(1, int(get_text(d.get("Width", "1")))), maxi(1, int(get_text(d.get("Height", "1")))))
		var long := clampf(maxf(px.x, px.y), 24.0, SIDE)
		var pt := (px * long / maxf(px.x, px.y) / 3.0).max(Vector2.ONE)
		var black := {}
		for k: String in ["SMask", "Mask"]:
			if PdfColors.is_ref(d.get(k, "")):
				black[k] = d[k]
		spots[ids[i]] = [pt, not black.is_empty(), str(d.get("Mask", "")).begins_with("[")]
		names += "/P%d %d 0 R" % [i, ids[i]]
		draw += "q %.4f 0 0 %.4f 0 %.4f cm /P%d Do Q\n" % [pt.x, pt.y, i * CELL, i]
		if not black.is_empty():
			black.merge({"Type": "/XObject", "Subtype": "/Image", "Width": "1", "Height": "1", "ColorSpace": "/DeviceRGB", "BitsPerComponent": "8"})
			names += "/B%d %d 0 R" % [i, _stream(black, PackedByteArray([0, 0, 0]))]
			draw += "q %.4f 0 0 %.4f %.4f %.4f cm /B%d Do Q\n" % [pt.x, pt.y, CELL, i * CELL, i]
	var p := _new()
	_put(p, "<</Type/Page/Parent %d 0 R/MediaBox[0 0 %.4f %.4f]/Resources<</XObject<<%s>>>>/Contents %d 0 R>>" % [_doc.tree, CELL * 2.0, CELL * ids.size(), names, _stream({}, draw.to_ascii_buffer())])
	_doc.kids.append(p)
	if not _write():
		_doc.kids.pop_back()
		_doc.made.clear()
		return false
	var img := PDFImporter.render_page(_doc.copy, _doc.kids.size() - 1, 3.0, 4800.0)
	if img == null or img.is_empty():
		return false
	var s := Vector2(img.get_size()) / Vector2(CELL * 2.0, CELL * ids.size())
	for i in ids.size():
		var pt: Vector2 = spots[ids[i]][0]
		var y := (ids.size() - i) * CELL - pt.y
		var r := Rect2i(Vector2i((Vector2(0, y) * s).ceil()), Vector2i((pt * s).floor())).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x < 6 or r.size.y < 6 or spots[ids[i]][2]:
			_doc.pics[ids[i]] = {"photo": false, "small": PackedByteArray()}
			continue
		var black: Image = null
		if spots[ids[i]][1]:
			black = img.get_region(Rect2i(r.position + Vector2i(roundi(CELL * s.x), 0), r.size))
		var small := img.get_region(r)
		var known := PdfLook.judge(img.get_region(r), black, wide.has(ids[i]))
		# How it looks from far away, to know what is behind a text on it
		var cols := int(known.get("w", 16)) if known.has("marks") else 16
		var rows := int(known.get("h", 16)) if known.has("marks") else 16
		small.convert(Image.FORMAT_RGB8)
		small.resize(cols * 4, rows * 4, Image.INTERPOLATE_BILINEAR)
		small.resize(cols, rows, Image.INTERPOLATE_TRILINEAR)
		known["small"] = small.get_data()
		known["cols"] = cols
		known["rows"] = rows
		if known.has("marks"):
			known["torn"] = _torn(known["marks"], known["small"], cols, rows)
		_doc.pics[ids[i]] = known
	return true


# Would one see where a photo in a picture ends and its paper begins? That's where it is light and gray. 0 to 1
static func _torn(marks: PackedByteArray, small: PackedByteArray, w: int, h: int) -> float:
	var all := 0
	var light := 0
	for y in h:
		for x in w:
			var i := y * w + x
			if marks[i] != PdfLook.M_PHOTO:
				continue
			if x > 0 and marks[i - 1] != PdfLook.M_PHOTO or x < w - 1 and marks[i + 1] != PdfLook.M_PHOTO or y > 0 and marks[i - w] != PdfLook.M_PHOTO or y < h - 1 and marks[i + w] != PdfLook.M_PHOTO:
				all += 1
				var least := mini(small[i * 3], mini(small[i * 3 + 1], small[i * 3 + 2]))
				var most := maxi(small[i * 3], maxi(small[i * 3 + 1], small[i * 3 + 2]))
				if least > 130 and most - least < 32:
					light += 1
	return float(light) / maxi(all, 1)


# The color of a point of a drawing or a scan. how: 0: all of it is page, 1: a photo with white around it that belongs to
# the page, 2: the same with a soft shadow
func _point(c: Color, how: int, text: bool) -> Color:
	var white := Color.WHITE
	var paper := _paper()
	var page := _paint_color(c, TEXT if text else LINE, white, paper)
	# The light parts are areas: the ground of a picture has to match a box of the same color around it.
	page = page.lerp(_paint_color(c, AREA, white, paper, 1000.0), smoothstep(0.45, 0.8, c.get_luminance()))
	if how == 0:
		return page
	var out := _dimmed(c)
	var least := minf(c.r, minf(c.g, c.b))
	var many := _spread(c)
	if how == 2:
		# The gray of a shadow goes on into the dark, it doesn't get light.
		page = page.lerp(_paint_color(c.lerp(white, 0.94), LINE, white, paper), 1.0 - smoothstep(0.05, 0.14, many))
	out = out.lerp(page, smoothstep(0.55, 0.90, least) * (1.0 - smoothstep(0.08, 0.20, many)))
	if how == 2:
		var gray := smoothstep(0.20, 0.60, least) * (1.0 - smoothstep(0.05, 0.14, many))
		out = out.lerp(_paint_color(c.lerp(white, 0.94), LINE, white, paper), gray)
	return out


# Where colors are looked up for the tables of pictures. Closer together near white: that's where paper is.
const KNOTS: Array[float] = [0.0, 0.15, 0.3, 0.45, 0.6, 0.72, 0.82, 0.9, 0.96, 1.0]
const FINE := 33

static var _tables := {}      # look and kind: what KNOTS became, for gray and for all colors


# how: see _point, -1: gray, for text
func _table(how: int) -> PackedColorArray:
	var key := _key("", _doc.look) + str(how)
	_lock.lock()
	var got: Variant = _tables.get(key)
	_lock.unlock()
	if got != null:
		return got
	var out := PackedColorArray()
	# Working it out takes a tenth of a second.
	var place := _dir().path_join((key + "|%d" % version()).md5_text() + ".tab")
	if FileAccess.file_exists(place):
		var f := FileAccess.open(place, FileAccess.READ)
		var there: Variant = f.get_var() if f != null and f.get_length() > 8 else null
		if there is PackedColorArray and there.size() == (FINE if how == -1 else KNOTS.size() ** 3):
			out = there
	if not out.is_empty():
		pass
	elif how == -1:
		for i in FINE:
			var x := i / (FINE - 1.0)
			out.append(_point(Color(x, x, x), 0, true))
	else:
		for b in KNOTS:
			for g in KNOTS:
				for r in KNOTS:
					out.append(_point(Color(r, g, b), how, false))
	if not FileAccess.file_exists(place) and DirAccess.dir_exists_absolute(_dir()):
		var f := FileAccess.open(place, FileAccess.WRITE)
		if f != null:
			f.store_var(out)
	_lock.lock()
	if _tables.size() > 24:
		_tables.clear()
	_tables[key] = out
	_lock.unlock()
	return out


static func _knot(x: float) -> Vector2:
	x = clampf(x, 0.0, 1.0)
	var i := 0
	while i < KNOTS.size() - 2 and x > KNOTS[i + 1]:
		i += 1
	return Vector2(i, (x - KNOTS[i]) / (KNOTS[i + 1] - KNOTS[i]))


# What a color of a picture becomes
static func _look_up(t: PackedColorArray, c: Color) -> Color:
	var n := KNOTS.size()
	var r := _knot(c.r)
	var g := _knot(c.g)
	var b := _knot(c.b)
	var i := (int(b.x) * n + int(g.x)) * n + int(r.x)
	var low := t[i].lerp(t[i + 1], r.y).lerp(t[i + n].lerp(t[i + n + 1], r.y), g.y)
	i += n * n
	return low.lerp(t[i].lerp(t[i + 1], r.y).lerp(t[i + n].lerp(t[i + n + 1], r.y), g.y), b.y)


# The table for all colors with even steps, as bytes. PDFium needs many: it is sloppy in between.
func _full_table(how: int, gain: Color) -> PackedByteArray:
	var t := _table(how)
	var n := KNOTS.size()
	var size := Vector3i(n, n, n)
	# One direction after the other
	for way in 3:
		var at: Array[Vector2] = []
		for i in FINE:
			at.append(_knot(i / (FINE - 1.0) * [gain.r, gain.g, gain.b][way]))
		var step: int = [1, FINE, FINE * FINE][way]
		var rest := size.x * size.y * size.z / step / n
		var out := PackedColorArray()
		out.resize(step * FINE * rest)
		var to := 0
		for k in rest:
			for p in at:
				var from := (k * n + int(p.x)) * step
				for j in step:
					out[to] = t[from + j].lerp(t[from + j + step], p.y)
					to += 1
		t = out
		size[way] = FINE
	var bytes := PackedByteArray()
	bytes.resize(t.size() * 3)
	var i := 0
	for c in t:
		bytes[i] = c.r8
		bytes[i + 1] = c.g8
		bytes[i + 2] = c.b8
		i += 3
	return bytes


# The same table as a color profile (ICC). Whoever shows PDFs is quick with those.
static func _profile(t: PackedColorArray, gain: Color) -> PackedByteArray:
	var n := KNOTS.size()
	var lut := StreamPeerBuffer.new()
	lut.big_endian = true
	lut.put_data("mft2".to_ascii_buffer())
	lut.put_u32(0)
	lut.put_data(PackedByteArray([3, 3, n, 0]))
	for i in 9:
		lut.put_u32(0x10000 if i % 4 == 0 else 0)
	lut.put_u16(256)
	lut.put_u16(2)
	# Where in the table a red, a green, a blue belongs
	for g: float in [gain.r, gain.g, gain.b]:
		for i in 256:
			var k := _knot(i / 255.0 * g)
			lut.put_u16(clampi(roundi((k.x + minf(k.y, 1.0)) / (n - 1.0) * 65535.0), 0, 65535))
	# Its colors, as Lab. Red comes first, blue goes on fastest.
	for r in n:
		for g in n:
			for b in n:
				var c := t[(b * n + g) * n + r].srgb_to_linear()
				# Little CMS takes a very dark gray for black and moves everything a bit. Here it gets moved the other way.
				var x := _bend(lerpf(0.0034731, 1.0, (0.4360747 * c.r + 0.3850649 * c.g + 0.1430804 * c.b) / 0.9642))
				var y := _bend(lerpf(0.0034731, 1.0, 0.2225045 * c.r + 0.7168786 * c.g + 0.0606169 * c.b))
				var z := _bend(lerpf(0.0034731, 1.0, (0.0139322 * c.r + 0.0971045 * c.g + 0.7141733 * c.b) / 0.8249))
				lut.put_u16(clampi(roundi((116.0 * y - 16.0) * 652.8), 0, 65535))
				lut.put_u16(clampi(roundi((500.0 * (x - y) + 128.0) * 256.0), 0, 65535))
				lut.put_u16(clampi(roundi((200.0 * (y - z) + 128.0) * 256.0), 0, 65535))
	for i in 3:
		lut.put_u16(0)
		lut.put_u16(65535)
	var name_ := StreamPeerBuffer.new()
	name_.big_endian = true
	name_.put_data("desc".to_ascii_buffer())
	name_.put_u32(0)
	name_.put_u32(5)
	name_.put_data("Dark".to_ascii_buffer())
	for i in 80:
		name_.put_u8(0)
	var right := "text".to_ascii_buffer()
	right.append_array([0, 0, 0, 0, 45, 0, 0, 0])
	var white := StreamPeerBuffer.new()
	white.big_endian = true
	white.put_data("XYZ ".to_ascii_buffer())
	for v: int in [0, 0xF6D6, 0x10000, 0xD32D]:
		white.put_u32(v)
	var parts: Array = [["desc", name_.data_array], ["cprt", right], ["wtpt", white.data_array], ["A2B0", lut.data_array]]
	var list := StreamPeerBuffer.new()
	list.big_endian = true
	var body := PackedByteArray()
	list.put_u32(parts.size())
	for p: Array in parts:
		var data: PackedByteArray = p[1]
		while data.size() % 4 != 0:
			data.append(0)
		list.put_data(str(p[0]).to_ascii_buffer())
		list.put_u32(128 + 4 + parts.size() * 12 + body.size())
		list.put_u32(data.size())
		body.append_array(data)
	var head := StreamPeerBuffer.new()
	head.big_endian = true
	head.put_u32(128 + list.data_array.size() + body.size())
	head.put_u32(0)
	head.put_u32(0x04200000)
	head.put_data("scnr3CLRLab ".to_ascii_buffer())    # not RGB, or white would have to stay white
	for v: int in [2026, 1, 1, 0, 0, 0]:
		head.put_u16(v)
	head.put_data("acsp".to_ascii_buffer())
	while head.get_position() < 68:
		head.put_u8(0)
	for v: int in [0xF6D6, 0x10000, 0xD32D]:
		head.put_u32(v)
	while head.get_position() < 128:
		head.put_u8(0)
	var out := head.data_array
	out.append_array(list.data_array)
	out.append_array(body)
	return out


static func _bend(x: float) -> float:
	return pow(x, 1.0 / 3.0) if x > 0.008856 else 7.787 * x + 16.0 / 116.0


static var _way := -1        # how pictures get other colors: 1: with a profile, 2: with inks, 0: not at all, -1: not tried yet


# Tries once on some colors what works here.
func _which_way() -> int:
	if _way != -1:
		return _way
	var from := PackedColorArray([Color.WHITE, Color.BLACK, Color(0.5, 0.5, 0.5), Color(1, 0, 0), Color(0, 0.4, 0.9), Color(0.93, 0.93, 0.93), Color(1, 0.95, 0.5), Color(0.2, 0.6, 0.3)])
	var data := PackedByteArray()
	for c in from:
		for i in 32:
			data.append_array([c.r8, c.g8, c.b8])
	data = data.compress(FileAccess.COMPRESSION_DEFLATE)
	for way: int in [1, 2]:
		var d := {"Type": "/XObject", "Subtype": "/Image", "Width": "8", "Height": "32", "BitsPerComponent": "8", "Filter": "/FlateDecode", "ColorSpace": "/DeviceRGB"}
		d["ColorSpace"] = _dark_space(d, _space("/DeviceRGB", Res.new()), 0, Color.WHITE, way == 1)
		var img := _drawn(d, data)
		if _why != "":
			return 0
		var fine := img != null
		if fine:
			for i in from.size():
				fine = fine and _near(img.get_pixel(4, i * 4 + 2), _look_up(_table(0), from[i])) < (0.015 if i == 0 else 0.05)     # paper has to be just like the one around it
		if fine:
			_way = way
			return way
	_way = 0
	return 0


# A color space that looks like another one turned dark. Returns how it is written.
func _dark_space(d: Dictionary, space: Space, how: int, gain: Color, profile := false) -> String:
	var bits := int(get_text(d.get("BitsPerComponent", "8")))
	var f := get_text(d.get("Filter", ""))
	if f.contains("CCITT") or f.contains("JBIG2"):
		bits = 1
	gain = Color(snappedf(gain.r, 0.02), snappedf(gain.g, 0.02), snappedf(gain.b, 0.02))
	var key := ["DS", space if space.kind != PdfColors.GRAY and space.kind != PdfColors.RGB else null, space.n, bits, f.contains("DCT"), how, gain, d.get("Decode", "") if space.n == 1 else "", profile]
	if _doc.made.has(key):
		return _doc.made[key]
	var out := ""
	var gray := _table(-1) if space.n == 1 and space.kind != PdfColors.INDEXED else PackedColorArray()
	var turn := func(c: Color) -> Color:
		c = Color(c.r * gain.r, c.g * gain.g, c.b * gain.b).clamp()
		if how > 0 or gray.is_empty() or _spread(c) > 0.02:
			return _look_up(_table(how), c)
		var x := c.g * (FINE - 1.0)
		var i := mini(int(x), FINE - 2)
		return gray[i].lerp(gray[i + 1], x - i)
	if space.kind == PdfColors.INDEXED or space.n == 1 and bits <= 8 and not f.contains("DCT"):
		var many := space.table.size() if space.kind == PdfColors.INDEXED else 1 << bits
		var dec := PdfColors.numbers(get_text(d.get("Decode", ""))) if space.kind != PdfColors.INDEXED else PackedFloat64Array()
		var hex := PackedByteArray()
		for i in many:
			var c := Color()
			if space.kind == PdfColors.INDEXED:
				c = space.table[i]
			else:
				var v := i / float(many - 1)
				if dec.size() >= 2:
					v = lerpf(dec[0], dec[1], v)
				c = PdfColors.rgb(space, PackedFloat64Array([v]))
			c = turn.call(c)
			hex.append_array([c.r8, c.g8, c.b8])
		out = "[/Indexed /DeviceRGB %d <%s>]" % [many - 1, hex.hex_encode()]
	elif space.n == 1:
		# An imaginary ink: how much of it there is leads to a color by a table.
		var table := PackedByteArray()
		for i in 65:
			var c: Color = turn.call(PdfColors.rgb(space, PackedFloat64Array([i / 64.0])))
			table.append_array([c.r8, c.g8, c.b8])
		out = "[/Separation /Dk0 /DeviceRGB %d 0 R]" % _stream({"FunctionType": "0", "Domain": "[0 1]", "Range": "[0 1 0 1 0 1]", "Size": "[65]", "BitsPerSample": "8"}, table)
	elif profile:
		out = "[/ICCBased %d 0 R]" % _stream({"N": "3", "Alternate": "/DeviceRGB"}, _profile(_table(how), gain))
	else:
		out = "[/DeviceN [/Dk0 /Dk1 /Dk2] /DeviceRGB %d 0 R]" % _stream({"FunctionType": "0", "Domain": "[0 1 0 1 0 1]", "Range": "[0 1 0 1 0 1]", "Size": "[%d %d %d]" % [FINE, FINE, FINE], "BitsPerSample": "8"}, _full_table(how, gain))
	_doc.made[key] = out
	return out


# ---------------------------------------------------------------- Notes on the page

# Reads the notes: [[dictionary, what it draws or null], ...]
func _annots(t: String, map: Canvas, first: State) -> Array:
	var out: Array = []
	for r in PdfColors.split(get_text(t)):
		if _late():
			return []
		var note := get_text(r)
		if note.length() > 600:
			note = PDFImporter._get_rx("/(InkList|Vertices|RC|Contents)\\s*(\\[(?:[^\\[\\]()]++|\\[[^\\[\\]()]*+\\])*+\\]|\\((?:[^()\\\\]++|\\\\.)*+\\))").sub(note, "", true) if note.contains("/AP") else note
		var d := PdfColors.dict(note)
		var kind: String = d.get("Subtype", "")
		if d.is_empty() or kind == "/Popup" or kind == "/Link" and not d.has("AP"):
			continue
		if int(get_text(d.get("F", "0"))) & 2 != 0:
			continue
		for k: String in ["P", "Parent", "Popup", "A", "AA", "Dest", "IRT", "StructParent", "Kids", "RC", "PA"]:
			d.erase(k)
		var box := PdfColors.numbers(get_text(d.get("Rect", "")))
		var ap := PdfColors.dict(get_text(d.get("AP", ""))).get("N", "") as String
		if ap != "" and not PdfColors.dict(get_text(ap)).has("BBox"):
			# One for each state
			ap = PdfColors.dict(get_text(ap)).get(str(d.get("AS", "")).trim_prefix("/"), "")
		var w := Walk.new()
		w.map = map
		w.st = first.copy()
		w.st.f = Ink.new()
		w.st.s = Ink.new()
		w.res = Res.new()
		if ap != "" and box.size() >= 4:
			for k: String in d.keys():
				if not k in ["Type", "Subtype", "Rect", "F", "FT", "OC", "BM", "CA", "ca"]:
					d.erase(k)
			if kind != "/Widget":
				d["Subtype"] = "/Stamp"       # needs nothing but its drawing
			w.form = PdfColors.dict(get_text(ap))
			var raw: Variant = _unpack(PdfColors.ref(ap))
			var n := PdfColors.numbers(get_text(w.form.get("BBox", "")))
			if raw == null or n.size() < 4:
				out.append([d, null])
				continue
			w.raw = raw
			var turn := PdfColors.matrix(PdfColors.numbers(get_text(w.form.get("Matrix", ""))))
			var there := turn * Rect2(n[0], n[1], n[2] - n[0], n[3] - n[1]).abs()
			var want := Rect2(box[0], box[1], box[2] - box[0], box[3] - box[1]).abs()
			if there.has_area():
				var k := want.size / there.size
				w.st.at = w.st.at * Transform2D(Vector2(k.x, 0), Vector2(0, k.y), want.position - there.position * k) * turn
			w.st.clip = w.st.clip.intersection(w.st.at * Rect2(n[0], n[1], n[2] - n[0], n[3] - n[1]).abs())
			w.res.all = PdfColors.dict(get_text(w.form.get("Resources", "")))
		elif kind == "/Highlight" and d.has("QuadPoints") and box.size() >= 4:
			# A marker without a drawing of its own: whoever shows it would make it as for white paper.
			var c := PdfColors.numbers(get_text(d.get("C", "[1 1 0]")))
			var q := PdfColors.numbers(get_text(d["QuadPoints"]))
			var draw: String = " ".join(Array(c).map(func(x: float) -> String: return "%.4f" % x)) + {1: " g", 3: " rg", 4: " k"}.get(c.size(), " 1 1 0 rg") + "\n"
			for i in range(0, q.size() - 7, 8):
				draw += "%f %f m %f %f l %f %f l %f %f l h f\n" % [q[i], q[i + 1], q[i + 2], q[i + 3], q[i + 6], q[i + 7], q[i + 4], q[i + 5]]
			w.raw = draw.to_ascii_buffer()
			w.st.mode = "Multiply"
			w.mode0 = "Multiply"
			w.form = {"Type": "/XObject", "Subtype": "/Form", "BBox": "[%f %f %f %f]" % [box[0], box[1], box[2], box[3]]}
		else:
			out.append([d, null])
			continue
		_grounds.append(w.st.at)
		var fine := _walk(w)
		_grounds.pop_back()
		if not fine:
			return []
		out.append([d, w])
	return out


func _note_text(a: Array) -> String:
	var d: Dictionary = a[0]
	if a[1] != null:
		d["AP"] = "<</N %s>>" % _form_text(a[1])
		d.erase("AS")
	else:
		# Whoever shows it makes a drawing from these.
		for k: String in ["C", "IC"]:
			var n := PdfColors.numbers(get_text(d.get(k, "")))
			if n.size() in [1, 3, 4]:
				var c := Color(n[0], n[0], n[0]) if n.size() == 1 else (Color(n[0], n[1], n[2]) if n.size() == 3 else PdfColors.from_cmyk(n[0], n[1], n[2], n[3]))
				d[k] = "[%s]" % _nums(_paint_color(c, LINE if k == "C" else AREA, Color.WHITE, _paper()))
	var id := _new()
	_put(id, PdfColors.text(d))
	return "%d 0 R" % id


# ---------------------------------------------------------------- Colors

static func _mix(how: String, b: float, s: float) -> float:
	match how:
		"Multiply": return b * s
		"Screen": return b + s - b * s
		"Overlay": return 2.0 * b * s if b <= 0.5 else 1.0 - 2.0 * (1.0 - b) * (1.0 - s)
		"Darken": return minf(b, s)
		"Lighten": return maxf(b, s)
		"ColorDodge": return 0.0 if b <= 0.0 else (minf(1.0, b / (1.0 - s)) if s < 1.0 else 1.0)
		"ColorBurn": return 1.0 if b >= 1.0 else (1.0 - minf(1.0, (1.0 - b) / s) if s > 0.0 else 0.0)
		"HardLight": return 2.0 * b * s if s <= 0.5 else 1.0 - 2.0 * (1.0 - b) * (1.0 - s)
		"SoftLight":
			if s <= 0.5:
				return b - (1.0 - 2.0 * s) * b * (1.0 - b)
			var d := ((16.0 * b - 12.0) * b + 4.0) * b if b <= 0.25 else sqrt(b)
			return b + (2.0 * s - 1.0) * (d - b)
		"Difference": return absf(b - s)
		"Exclusion": return b + s - 2.0 * b * s
	return s


static func _blend(how: String, b: Color, s: Color) -> Color:
	match how:
		"Normal": return s
		"Luminosity", "Color", "Hue", "Saturation":
			var by := s.r * 0.3 + s.g * 0.59 + s.b * 0.11 - b.r * 0.3 - b.g * 0.59 - b.b * 0.11
			if how == "Luminosity":
				return Color(b.r + by, b.g + by, b.b + by).clamp()
			return Color(s.r - by, s.g - by, s.b - by).clamp() if how == "Color" else b
	return Color(_mix(how, b.r, s.r), _mix(how, b.g, s.g), _mix(how, b.b, s.b))


static func _near(a: Color, b: Color) -> float:
	return maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))


static func _spread(c: Color) -> float:
	return maxf(c.r, maxf(c.g, c.b)) - minf(c.r, minf(c.g, c.b))


func _paint_color(c: Color, kind: int, b: Color, bd: Color, size := -1.0, panel := 0.0) -> Color:
	# Sizes in steps, so that what is known can be used again more often.
	if size > 0.0:
		size = 1000.0 if size >= 100.0 else exp(snappedf(log(maxf(size, 0.5)), 0.12))
	var key := [Color(c, 1.0).to_rgba32(), kind, b.to_rgba32(), bd.to_rgba32(), size, panel]
	var got: Variant = _doc.made.get(key)
	if got == null:
		got = Color(Policy.paint(Color(c, 1.0), kind, b, bd, _doc.look, size, panel), 1.0)
		_doc.made[key] = got
	return got


# What to paint with instead: [how it is written, how it mixes, how solid it is]
func _settle(w: Walk, h: Hit) -> Array:
	var b := _from[h.under]
	var bd := _to[h.under]
	var c := h.ink.c
	var solid := h.a * (0.5 if h.mask else 1.0)
	if h.ink.handed:
		return ["", h.mode, h.a]
	if h.ink.pat != "" and h.look == null:
		# Nothing we know: as it was
		_name(w.res, "ColorSpace", "DkAny", "/Pattern")
		_set_to(h, b)
		return ["/DkAny %s /" + h.ink.pat + " %s ", h.mode, h.a]
	if h.look != null and not h.look.bare:
		return _settle_pattern(w, h)
	var got := ["", "Normal", h.a]
	var new := c
	if _as_is[h.under] != 0:
		_set_to(h, b.lerp(_blend(h.mode, b, c), solid))
		got[1] = h.mode
	else:
		var gray := h.kind == AREA and (h.a < 0.995 or h.mask) and c.get_luminance() < 0.4 and _spread(c) < 0.12
		var panel := 1.0 if h.fill > 0 and _light_on[h.fill] == 1 else 0.0
		var size := h.size
		if h.kind == AREA and Policy.shared(c):
			if size >= 3.0 or not _lines.has(c.to_rgba32()):
				size = maxf(size, _big.get(c.to_rgba32(), 0.0))
			if h.size > 3.0 and _panels.has([c.to_rgba32(), h.a]):
				panel = 1.0
		var full := _blend(h.mode, b, c)
		if gray and (h.mode == "Multiply" or h.mask):
			got[1] = h.mode           # a shadow stays one
			_set_to(h, bd.lerp(_blend(h.mode, bd, c), solid))
		elif h.mode != "Normal" and _near(b.lerp(full, h.a), b) < 0.015 and b.get_luminance() > 0.5:
			new = Color.WHITE         # can't be seen, and that's how it stays
			got[1] = "Multiply"
			_set_to(h, bd)
		elif h.mode in ["Multiply", "Darken", "ColorBurn"] and b.get_luminance() > 0.3:
			# On light paper it lets everything through that is under it. On dark paper that takes the opposite.
			new = Policy.through(c, b, bd, _doc.look)
			got[1] = "Screen"
			_set_to(h, bd.lerp(_blend("Screen", bd, new), solid))
		elif h.mode != "Normal" and b.get_luminance() < 0.3 and bd.get_luminance() < 0.3:
			got[1] = h.mode           # on something dark that stayed dark
			_set_to(h, bd.lerp(_blend(h.mode, bd, c), solid))
		else:
			if h.kind != AREA and h.a < 0.995 and h.one and not h.mask and h.mode == "Normal":
				full = Policy.flat(c, h.a, b)
				got[2] = 1.0
				solid = 1.0
			if h.group != null:
				if h.group.to.is_empty():
					var l := PackedColorArray()
					for x in h.group.hits:
						l.append(x.ink.c)
					h.group.to = Policy.paint_ramp(l, _from[h.group.hits[0].under], _to[h.group.hits[0].under], _doc.look, 2)
				new = h.group.to[h.nth]
			else:
				new = _paint_color(full, h.kind, b, bd, size if h.kind != TEXT else -1.0, panel)
			_set_to(h, bd.lerp(new, solid))
	if h.look != null and h.look.bare:
		_name(w.res, "ColorSpace", "DkInk", "[/Pattern /DeviceRGB]")
		got[0] = "/DkInk %s " + _nums(new) + " /" + h.ink.pat + " %s "
	else:
		got[0] = _nums(new)
	return got


func _set_to(h: Hit, c: Color) -> void:
	if h.fill > 0:
		_to[h.fill] = Color(c, 1.0)


func _settle_pattern(w: Walk, h: Hit) -> Array:
	var b := _from[h.under]
	var bd := _to[h.under]
	var p := h.look
	var d := p.dict.duplicate()
	var solid := h.a * (0.5 if h.mask else 1.0)
	var mode := "Lighten" if h.mode in ["Multiply", "Darken"] else h.mode
	if _as_is[h.under] != 0:
		_set_to(h, b.lerp(p.c, solid))
		_name(w.res, "ColorSpace", "DkAny", "/Pattern")
		return ["/DkAny %s /" + h.ink.pat + " %s ", h.mode, h.a]
	var id := 0
	if p.shading != null:
		var to := PackedColorArray()
		if h.kind == AREA:
			to = _ramp(p.shading.from, p.shading, b, bd)
		else:
			# Letters and lines have to be read, whatever color they have at a place.
			for c in p.shading.from:
				to.append(_paint_color(c, h.kind, b, bd, h.size if h.kind == LINE else -1.0))
		_set_bands(h, to, bd, solid)
		d["Shading"] = _shading_text(p.shading, to, b, bd)
		var t := PdfColors.text(d)
		if not _doc.made.has(t):
			_doc.made[t] = _new()
			_put(_doc.made[t], t)
		id = _doc.made[t]
	else:
		if p.tile.made == "":
			var body := _rewrite(p.tile)
			d["Resources"] = _res_text(p.tile.res)
			p.tile.made = str(_stream(d, body))
		id = int(p.tile.made)
		_set_to(h, bd.lerp(_paint_color(p.c, AREA, b, bd), solid))
	_name(w.res, "Pattern", "DkP%d" % id, "%d 0 R" % id)
	return ["/Pattern %s /DkP" + str(id) + " %s ", mode, h.a]


func _set_bands(h: Hit, to: PackedColorArray, bd: Color, solid: float) -> void:
	if h.fill <= 0:
		return
	if h.look.shading.type in [2, 3]:
		for i in 12:
			if h.fill + i < _to.size():
				_to[h.fill + i] = Color(bd.lerp(to[i * (to.size() - 1) / 11], solid), 1.0)
	else:
		_to[h.fill] = Color(bd.lerp(_middle(to), solid), 1.0)


# ---------------------------------------------------------------- Writing the new commands

func _rewrite(w: Walk) -> PackedByteArray:
	if w.bare:
		return w.raw
	var out := PackedByteArray()
	var done := 0
	# What is set in the twin at each moment
	var fill := ""
	var line := ""
	var mode := w.mode0
	var a := w.a0
	var sa := w.sa0
	var back: Array = []
	var count := 0
	for e: Array in w.todo:
		count += 1
		if count & 127 == 0 and _late():
			return out
		var at: int = e[1]
		var put := ""
		match e[0]:
			SAVE:
				back.append([fill, line, mode, a, sa])
				continue
			BACK:
				var was: Array = back.pop_back()
				fill = was[0]
				line = was[1]
				mode = was[2]
				a = was[3]
				sa = was[4]
				continue
			ALPHA:
				a = e[3][0] if e[3][0] >= 0.0 else a
				sa = e[3][1] if e[3][1] >= 0.0 else sa
				continue
			CUT:
				put = " "
			HIT:
				var h: Hit = e[3]
				var got := _settle(w, h)
				if _why != "":
					return out
				if got[1] != mode:
					mode = got[1]
					put += _set_mode(w, mode)
				if h.line:
					if not is_equal_approx(got[2], sa):
						sa = got[2]
						put += _set_alpha(w, "CA", sa)
					if got[0] != line:
						line = got[0]
						put += line % ["CS", "SCN"] if line.contains("%") else (line + " RG " if line != "" else "")
				else:
					if not is_equal_approx(got[2], a):
						a = got[2]
						put += _set_alpha(w, "ca", a)
					if got[0] != fill:
						fill = got[0]
						put += fill % ["cs", "scn"] if fill.contains("%") else (fill + " rg " if fill != "" else "")
			READY:
				var r: Array = e[3]
				var want: String = r[0]
				if want in ["Multiply", "Darken"] and _as_is[r[3]] == 0 and not (r.size() > 4 and r[4]):
					want = "Normal" if r.size() > 5 and r[5] else "Lighten"
				if want != mode:
					mode = want
					put += _set_mode(w, mode)
				if not is_equal_approx(r[1], a):
					a = r[1]
					put += _set_alpha(w, "ca", a)
				if not is_equal_approx(r[2], sa):
					sa = r[2]
					put += _set_alpha(w, "CA", sa)
			SWAP:
				put = _swap(w, e[3])
				if _why != "":
					return out
				if put == "":
					continue
				if e[3][0] == "sh":
					var h: Hit = e[3][1]
					var before := ""
					var want := "Lighten" if h.mode in ["Multiply", "Darken"] and _as_is[h.under] == 0 else h.mode
					if want != mode:
						mode = want
						before += _set_mode(w, mode)
					if not is_equal_approx(h.a, a):
						a = h.a
						before += _set_alpha(w, "ca", a)
					put = before + put
		if at > done:
			out.append_array(w.raw.slice(done, at))
			done = at
		if put != "":
			if not out.is_empty() and out[-1] > 32:
				out.append(32)
			out.append_array(put.to_ascii_buffer())
		done = maxi(done, e[2])
	out.append_array(w.raw.slice(done))
	return out


func _set_mode(w: Walk, mode: String) -> String:
	_name(w.res, "ExtGState", "DkM" + mode, "<</Type/ExtGState/BM/%s>>" % mode)
	return "/DkM%s gs " % mode


func _set_alpha(w: Walk, what: String, a: float) -> String:
	var n := "Dk%s%d" % [what, roundi(a * 1000.0)]
	_name(w.res, "ExtGState", n, "<</Type/ExtGState/%s %.3f>>" % [what, a])
	return "/%s gs " % n


# A drawing turned dark: where to find it
func _form_text(w: Walk) -> String:
	if w.made == "":
		var body := _rewrite(w)
		var d := w.form.duplicate()
		d["Resources"] = _res_text(w.res)
		w.made = "%d 0 R" % _stream(d, body)
	return w.made


# What stands in the place of a command
func _swap(w: Walk, what: Array) -> String:
	match what[0]:
		"form":
			var id := PdfColors.ref(_form_text(what[1]))
			_name(w.res, "XObject", "DkX%d" % id, "%d 0 R" % id)
			return "/DkX%d Do" % id
		"font":
			var f: Dictionary = what[1]
			if not f.has("made"):
				var procs: Dictionary = f["procs"]
				for k: String in f["signs"]:
					procs[k] = "%d 0 R" % _stream({}, _rewrite(f["signs"][k]))
				var d: Dictionary = f["font"]
				d["CharProcs"] = PdfColors.text(procs)
				d["Resources"] = _res_text(f["res"])
				f["made"] = _new()
				_put(f["made"], PdfColors.text(d))
			_name(w.res, "Font", "DkF%d" % f["made"], "%d 0 R" % f["made"])
			return "/DkF%d" % f["made"]
		"sh":
			var h: Hit = what[1]
			var b := _from[h.under]
			var bd := _to[h.under]
			var s := h.look.shading
			if s == null or _as_is[h.under] != 0:
				_set_to(h, b)
				return "/%s sh" % what[2]
			var to := _ramp(s.from, s, b, bd)
			_set_bands(h, to, bd, h.a * (0.5 if h.mask else 1.0))
			var t := _shading_text(s, to, b, bd)
			var n := "DkS%x" % (hash(t) & 0xffffffff)
			_name(w.res, "Shading", n, t)
			return "/%s sh" % n
		"dot":
			var h: Hit = what[1]
			var d := {"Type": "/XObject", "Subtype": "/Image", "Width": "1", "Height": "1", "ColorSpace": "/DeviceRGB", "BitsPerComponent": "8"}
			for k: String in ["SMask", "Mask"]:
				if PdfColors.is_ref((what[2] as Dictionary).get(k, "")):
					d[k] = what[2][k]
			var b := _from[h.under]
			var c := h.ink.c
			if _as_is[h.under] == 0:
				c = _paint_color(c, TEXT, b, _to[h.under]) if h.kind == TEXT else _paint_color(c, AREA, b, _to[h.under], 1000.0, float(_light_on[h.fill]))
			_set_to(h, _to[h.under].lerp(c, h.a))
			var id := _stream(d, PackedByteArray([c.r8, c.g8, c.b8]))
			_name(w.res, "XObject", "DkX%d" % id, "%d 0 R" % id)
			return "/DkX%d Do" % id
		"picture":
			return _picture_text(w, what)
		"inside":
			var d: Dictionary = (what[1] as Dictionary).duplicate()
			var t := _dark_space(what[2], what[3], 0, Color.WHITE)
			var n := "DkC%x" % (hash(t) & 0xffffffff)
			_name(w.res, "ColorSpace", n, t)
			for k: String in ["CS", "ColorSpace"]:
				d.erase(k)
			if t.begins_with("[/Indexed"):
				if (what[3] as Space).kind != PdfColors.INDEXED:
					d.erase("D")
					d.erase("Decode")
			d["CS"] = "/" + n
			var l := PackedStringArray()
			for k: String in d:
				l.append("/%s %s" % [k, d[k]])
			return " " + " ".join(l)
	return ""


func _picture_text(w: Walk, what: Array) -> String:
	var id: int = what[1]
	var d: Dictionary = what[2]
	var photo: bool = what[4]
	var known: Dictionary = what[5]
	if not photo:
		return "/%s Do" % _picture_name(w, id, d, 0, known.get("gain", Color.WHITE))
	var light := float(_doc.look.get("photo_light", 0.9)) * float(what[6])
	var dim := _set_alpha(w, "ca", light) if light < 0.995 else ""
	if known.get("whole", false):
		return "q %s/%s Do Q" % [dim, what[3]]
	# Only parts of it are a photo: all of it is drawn as paper, and the photo on top with soft edges.
	var marks: PackedByteArray = known["marks"]
	var there := {}
	for v in marks:
		there[v] = true
	var out := ""
	for kind: int in [PdfLook.M_PAGE, PdfLook.M_CUT, PdfLook.M_SHADOW, PdfLook.M_PHOTO]:
		if not there.has(kind):
			continue
		var mask := 0 if out == "" else _soft_mask(marks, known["w"], known["h"], kind)
		match kind:
			PdfLook.M_PAGE:
				out += "/%s Do " % _picture_name(w, id, d, 0, Color.WHITE)
			PdfLook.M_PHOTO:
				out += "q %s/%s Do Q " % [dim, _picture_name(w, id, d, -1, Color.WHITE, mask) if mask > 0 else what[3]]
			_:
				out += "/%s Do " % _picture_name(w, id, d, 1 if kind == PdfLook.M_CUT else 2, Color.WHITE, mask)
	return out


# Where a picture is of one kind, as a mask that fades out softly
func _soft_mask(marks: PackedByteArray, w: int, h: int, kind: int) -> int:
	var b := PackedByteArray()
	b.resize(w * h)
	for i in w * h:
		b[i] = 255 if marks[i] == kind else 0
	var img := Image.create_from_data(w, h, false, Image.FORMAT_L8, b)
	img.resize(w * 8, h * 8, Image.INTERPOLATE_CUBIC)
	return _stream({"Type": "/XObject", "Subtype": "/Image", "Width": str(w * 8), "Height": str(h * 8), "ColorSpace": "/DeviceGray", "BitsPerComponent": "8", "Interpolate": "true"}, img.get_data())


# The name of a picture with other colors
# how: see _point. -1: its own colors. only: a mask for what can be seen of it, 0: all
func _picture_name(w: Walk, id: int, d: Dictionary, how: int, gain: Color, only := 0) -> String:
	var key := "I%d|%d|%s|%d" % [id, how, gain, only]
	if not _doc.made.has(key):
		var space := _space(d["ColorSpace"], Res.new())
		var out := d.duplicate()
		var raw: Variant = _raw(id)
		if raw == null:
			_no("picture data")
			return ""
		if PdfColors.is_ref(d.get("SMask", "")):
			var mask := PdfColors.dict(get_text(d["SMask"]))
			if mask.has("Matte"):
				# Its soft edges are mixed with a color already. They get mixed with white instead: that turns into paper.
				raw = _bake(out, raw)
				if raw == null:
					_no("picture data")
					return ""
				mask.erase("Matte")
				out["SMask"] = "%d 0 R" % _stream_like(mask, _raw(PdfColors.ref(d["SMask"])))
				space = _space("/DeviceRGB", Res.new())
		if only > 0:
			out["SMask"] = "%d 0 R" % only
		if how == -1:
			_doc.made[key] = _stream_like(out, raw)
			_name(w.res, "XObject", "DkX%d" % _doc.made[key], "%d 0 R" % _doc.made[key])
			return "DkX%d" % _doc.made[key]
		if space.n == 4 or space.n == 3 and space.kind == PdfColors.INK:
			# Many inks: as they look on the screen first
			var rest := {}
			for k: String in ["SMask", "Mask"]:
				if out.has(k):
					rest[k] = out[k]
					out.erase(k)
			raw = _bake(out, raw)
			if raw == null:
				_no("picture data")
				return ""
			out.merge(rest)
			space = _space("/DeviceRGB", Res.new())
		var plain := space.kind == PdfColors.RGB or space.kind == PdfColors.CALRGB
		out["ColorSpace"] = _dark_space(out, space, how, gain, plain and _which_way() == 1)
		if str(out["ColorSpace"]).begins_with("[/Indexed") and space.kind != PdfColors.INDEXED:
			out.erase("Decode")
		for k: String in ["Metadata", "StructParent", "Alternates", "OPI", "Intent"]:
			out.erase(k)
		# Imaginary inks take PDFium long. So it does that once.
		if space.n >= 3 and int(get_text(out.get("Width", "1"))) * int(get_text(out.get("Height", "1"))) > 40000 and not str(out["ColorSpace"]).begins_with("[/ICC") and not str(d.get("Mask", "")).begins_with("["):
			var alone := out.duplicate()
			alone.erase("SMask")
			alone.erase("Mask")
			var got: Variant = _bake(alone, raw)
			if got != null:
				raw = got
				for k: String in ["SMask", "Mask"]:
					if out.has(k):
						alone[k] = out[k]
				out = alone
			if _why != "":
				return ""
		_doc.made[key] = _stream_like(out, raw)
	_name(w.res, "XObject", "DkX%d" % _doc.made[key], "%d 0 R" % _doc.made[key])
	return "DkX%d" % _doc.made[key]


# Has a picture drawn once, point by point.
func _drawn(d: Dictionary, raw: PackedByteArray) -> Image:
	if _late():
		return null
	var w := int(get_text(d.get("Width", "1")))
	var h := int(get_text(d.get("Height", "1")))
	if w > 8000 or h > 8000 or w * h > 12_000_000:
		return null
	var id := _stream_like(d.duplicate(), raw)
	var p := _new()
	_put(p, "<</Type/Page/Parent %d 0 R/MediaBox[0 0 %d %d]/Resources<</XObject<</P %d 0 R>>>>/Contents %d 0 R>>" % [_doc.tree, w, h, id, _stream({}, ("q %d 0 0 %d 0 0 cm /P Do Q" % [w, h]).to_ascii_buffer())])
	_doc.kids.append(p)
	if not _write():
		_no("writing")
		return null
	var img := PDFImporter.render_page(_doc.copy, _doc.kids.size() - 1, 1.0, 1.0)
	if img == null or img.is_empty():
		return null
	if img.get_size() != Vector2i(w, h):
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	return img


# The same, packed to be used in its place. d: gets changed to fit. null: it doesn't work
func _bake(d: Dictionary, raw: PackedByteArray) -> Variant:
	var img := _drawn(d, raw)
	if img == null:
		return null
	for k: String in ["Decode", "DecodeParms", "SMask", "Mask"]:
		d.erase(k)
	d["ColorSpace"] = "/DeviceRGB"
	d["BitsPerComponent"] = "8"
	d["Filter"] = "/FlateDecode"
	return img.get_data().compress(FileAccess.COMPRESSION_DEFLATE)
