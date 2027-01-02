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
const PictureJudge := preload("res://picture_judge.gd")
const PdfColors := preload("res://pdf_colors.gd")
const Policy := preload("res://dark_policy.gd")
const Space := PdfColors.Space
const Fn := PdfColors.Fn

const TEXT := 0
const LINE := 1
const AREA := 2
const STOP := 3               # of a gradient, also a point of a picture

const MOST := 4 << 20         # this much to read for one page, and it won't be done
const ROUGH := 9000           # after this many commands, what lies behind things is only looked at roughly
const TONES := 900            # after this many different colors, the others are looked up in a table
const LONGEST := 12000         # a page that takes this many milliseconds won't be done, however busy the machine is
const LARGEST := 12_000_000   # points of a picture. Larger ones get smaller
const MAP := 420              # how many cells the longer side of a page has on the map
const FILES := 6
const VERSION := Policy.WRITER     # raise it there when twins turn out in another way
const ROOM := 300 << 20       # this much of them is kept for the next time

const PDF_FIRST := "%PDF-1.7\n%\u00e2\u00e3\u00cf\u00d3\n"

static var _lock := Mutex.new()
static var _docs := {}        # path and look: Doc
static var _count := 0
static var _used := {}        # files that are open right now
static var _quiet := 0        # nothing new gets started before this time
static var _busy := 0         # calls of of() that are at work

static var _graves: Array[Doc] = []   # dropped, their files still to be closed

const AGAIN := 30000          # milliseconds until a page that could not be written is tried once more


## What is known about a file
class Doc:
	var lock := Mutex.new()
	var path := ""
	var key := ""
	var look := {}
	var file: FileAccess = null # the original, or a copy of it that was put in order
	var ctx := {}               # as in pdf_importer.gd: "xref" says where its objects are
	var order: Array[int] = []  # the objects that are its pages
	var top := {}               # its catalog
	var bodies := {}            # object: its bytes
	var data := {}              # object: where its data begins in the file
	var packs := {}             # packs of objects that were opened
	var secret := PackedByteArray()  # the key for a file that is locked but opens without a password
	var cipher := ""            # "RC4", "AES" or "AES3"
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
	var later := {}             # page: when to try again. For failures of the disk, not of the page
	var disk := false           # something could not be written since the current page was begun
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
	var n := 1                    # how many numbers a color has where no space is named: 1 until rg or k
	var handed := false           # taken over from outside, for signs of a font that get their color with the text


## Something that is painted in one color, or with one pattern
class Hit:
	var kind := AREA
	var ink: Ink
	var line := false             # with the color for lines
	var round := false            # an area with curves in its outline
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
	var rim := false              # goes around letters that come after it
	var texts := 0                # how many texts it stands for
	var rims := 0                 # and how many of them are rims
	var letters: Hit                        # the ones it is the rim of
	var mate: Hit                           # an outline: the area painted by the same command
	var how := "Normal"                     # how it mixes in the dark
	var row: Line = null
	var like: Hit = null          # an area of the same color it goes around
	var over_text := false        # a marker, painted after the text
	var got := Color.BLACK        # the color it got
	var corners := PackedVector2Array()     # of a flat shape with a few straight sides, in points
	var face := false             # one side of a solid, `got` is its color already


## A piece of text that was painted letter by letter, or word by word. All of it lies on the same thing.
class Line:
	var ink: Ink
	var size := 0.0
	var end := Vector2.ZERO
	var along := Vector2.RIGHT
	var count := {}
	var hits: Array[Hit] = []


## How wide the letters of a font are, in thousandths
class Widths:
	var two := false              # two bytes for each
	var first := 0
	var list := PackedFloat64Array()
	var some := {}
	var other := 500.0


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
	var through := 1.0                      # of the drawing it is in, see _form
	var veiled := false                     # the drawing it is in fades out somewhere
	var mask := false
	var mode := "Normal"
	var size := 1.0
	var font: Widths = null
	var gap := 0.0                          # more room between letters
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
		n.through = through
		n.veiled = veiled
		n.mask = mask
		n.mode = mode
		n.size = size
		n.font = font
		n.gap = gap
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
	return Policy.version()


## The dark twin of a page: {"file": path, "page": number in it, "rest": Rect2s (0 to 1) that still have to be turned}.
## null: it can't be done. For worker threads
## _lock only guards the lists and is never held while something is read, written or drawn, so nobody has to wait for it.
## The lock of a Doc belongs to whoever works on it.
static func of(path: String, page: int, look: Dictionary) -> Variant:
	var key := _key(path, look)
	for i in 3:
		var old: Array[Doc] = []
		_lock.lock()
		if Time.get_ticks_msec() < _quiet:
			_lock.unlock()
			return null           # the app is closing
		var doc: Doc = _docs.get(key)
		if doc == null:
			while _docs.size() >= FILES:
				old.append(_forget(_docs.keys()[0]))
			doc = Doc.new()
			doc.path = path
			doc.key = key
			doc.look = look.duplicate()
		else:
			_docs.erase(key)
		_docs[key] = doc              # the one used last goes last
		if doc.later.has(page) and Time.get_ticks_msec() >= int(doc.later[page]):
			for of_page: Dictionary in [doc.later, doc.pages, doc.why]:
				of_page.erase(page)
		var got: Variant = doc.pages.get(page)
		if got == null:
			_busy += 1            # tidy() waits for this when the app closes
		_lock.unlock()
		for d in old:
			_bury(d)
		if got == null:
			doc.lock.lock()
			got = _work(doc, page)
			doc.lock.unlock()
			var dropped := doc.gone
			if dropped:
				_bury(doc)        # somebody dropped it while this was at work
			_lock.lock()
			_busy -= 1
			_lock.unlock()
			if dropped and not got is Dictionary:
				continue          # that says nothing about the page
		return got if got is Dictionary else null
	return null


# Only with the lock of the doc
static func _work(doc: Doc, page: int) -> Variant:
	if doc.gone:
		return null
	if not doc.asked:
		doc.asked = true
		_recall(doc)
	_lock.lock()
	var got: Variant = doc.pages.get(page)     # maybe somebody else did it in the meantime
	_lock.unlock()
	if got != null:
		return got
	if doc.opened and doc.file == null:
		doc.opened = false    # it could not be opened: once more
	doc.disk = false
	var job: RefCounted = load("res://pdf_dark.gd").new()
	got = job.call("_make", doc, page)
	if doc.gone:
		return got
	_lock.lock()
	doc.pages[page] = got
	if not got is Dictionary and (doc.disk or doc.why.get(page, "") == "file"):
		doc.later[page] = Time.get_ticks_msec() + AGAIN
	_lock.unlock()
	_remember(doc)
	return got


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
	var old: Array[Doc] = []
	_lock.lock()
	for k: String in _docs.keys():
		if (_docs[k] as Doc).path == path:
			old.append(_forget(k))
	_graves.append_array(old)
	_lock.unlock()
	# Closing may have to wait for a page that is being drawn: not on the main thread. The task gets nothing to hold on
	# to: what a task that nobody waits for holds is freed after the scripts are gone, and that crashes.
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		WorkerThreadPool.add_task(_dig)
	else:
		_dig()


static func _dig() -> void:
	_lock.lock()
	var old := _graves.duplicate()
	_graves.clear()
	_busy += 1
	_lock.unlock()
	for d: Doc in old:
		_bury(d)
	old.clear()
	_lock.lock()
	_busy -= 1
	_lock.unlock()


## Twins stay for the next time, so that a page is there at once. This removes the oldest when they get too many, and what
## was left behind. mine: also what this app has open, when it closes
static func tidy(mine := false) -> void:
	var dir := _dir()
	if not DirAccess.dir_exists_absolute(dir):
		return
	var old: Array[Doc] = []
	_lock.lock()
	if mine:
		_quiet = Time.get_ticks_msec() + 3000
		for k: String in _docs.keys():
			old.append(_forget(k))
		old.append_array(_graves)
		_graves.clear()
		# Whoever is at work notices that soon. Waiting for them: what they hold must not outlive the scripts.
		var until := Time.get_ticks_msec() + 180
		while _busy > 0 and Time.get_ticks_msec() < until:
			_lock.unlock()
			OS.delay_msec(2)
			_lock.lock()
		_lock.unlock()
		for d in old:
			_bury(d)
		_lock.lock()
	var used := _used.duplicate()
	_lock.unlock()
	if mine:
		# Only what is no use any more, and quickly
		for f in DirAccess.get_files_at(dir):
			if f.begins_with(str(OS.get_process_id()) + "_"):
				DirAccess.remove_absolute(dir.path_join(f))
		return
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
		elif not used.has(path) and (Time.get_unix_time_from_system() - FileAccess.get_modified_time(path) > 3600.0):
			DirAccess.remove_absolute(path)
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var sum := 0
	for f: Array in all:
		sum += int(f[2])
		if sum > ROOM and not used.has(f[1]):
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
		elif doc.why.get(p, "") != "too slow" and not doc.later.has(p):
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
	for w: String in ["areas", "shine"]:
		if look.has(w):                       # only there if it is not as usual
			k += "|%s%s" % [w, look[w]]
	return k


# Only with _lock held. Whoever is at work on it stops soon. What is returned has to be given to _bury() afterwards.
static func _forget(key: String) -> Doc:
	var doc: Doc = _docs[key]
	_docs.erase(key)
	doc.gone = true
	return doc


# Closes the file of a doc nobody needs any more. If somebody is still at work on it, they do that themselves. Not with _lock
static func _bury(doc: Doc) -> void:
	if not doc.lock.try_lock():
		return
	var file := doc.copy
	doc.copy = ""
	doc.lock.unlock()
	if file == "":
		return
	PDFImporter.close_doc(file)
	_lock.lock()
	_used.erase(file)
	_lock.unlock()


# ---------------------------------------------------------------- One page

var _doc: Doc
var _why := ""
var _add: Array = []                 # [number, text or bytes]
var _until := 0
var _count_all := 0                  # commands that were read
var _tones := 0                      # colors that were worked out
var _rough := false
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
var _every: Array[Hit] = []           # the same with what is in drawings, see _part()
static var keep_all := false          # for tests that want to look at a page afterwards
var _lines := {}                     # the colors of lines
var _map: Canvas = null
var _line: Line = null               # the text that may go on
var _shown := {}                     # place: the last text there
var _spots := PackedVector2Array()   # where text is
var _area: Hit = null                # the last area, and where it was
var _area_box := Rect2()
var _hit_of := {}                    # fill: its hit
var _blind := false                  # there is something nobody knows the color of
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
	if not keep_all:
		_part()
	if got == null or doc.gone:
		_lock.lock()
		doc.why[page] = _why
		_lock.unlock()
		return false
	return got


# What is painted knows the line, the shape and the others it belongs to, and these know it. Nobody would ever free such
# a circle, and with it goes the map of the page: megabytes for every page.
func _part() -> void:
	for h in _every:
		if h.row != null:
			h.row.hits.clear()
		if h.group != null:
			h.group.hits.clear()
		h.row = null
		h.group = null
		h.letters = null
		h.mate = null
		h.like = null
		h.look = null
		h.map = null
	_every.clear()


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
	if _doc.file == null:
		_no("file")
		return null
	if _doc.made.size() > 30000 or _doc.texts.size() > 20000:
		_doc.made.clear()
		_doc.texts.clear()
	var order := _doc.order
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
	var real := _real_size(page)
	var ours := (_box.size if turn % 180 == 0 else Vector2(_box.size.y, _box.size.x)) * float(d.get("UserUnit", "1"))
	if real.x > 0.0 and real.distance_to(ours) > 1.0 and real.distance_to(ours / float(d.get("UserUnit", "1"))) > 1.0:
		_no("another page")
		return null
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
	var text := _latin(raw) if raw.size() < 3000000 else ""
	_written = text.count("Tj") + text.count("TJ") > 25
	_layers()
	# Reading: what is painted where
	var first := st.copy()
	_grounds.append(first.at)
	if not _look_at_pictures(page, w.res) or not _walk(w):
		return null
	var notes: Array = []
	if d.has("Annots"):
		notes = _annots(d["Annots"], map, first)
		for a: Array in notes:
			if a[1] != null:
				_all.append(a[1])
	_end_line()
	for h in _order:
		h.rim = h.rims > 0 and h.rims >= h.texts
		if h.rim and h.letters != null:
			h.under = h.letters.under
		if h.kind == TEXT and not h.rim and h.a > 0.02 and not h.ink.handed:
			# A dark box with light text on it stays dark.
			var c := h.look.c if h.look != null and not h.look.bare else h.ink.c
			if PdfLook.oklab(c).x > PdfLook.oklab(_from[h.under]).x + 0.25:
				_light_on[h.under] = 1
	for h in _order:
		if h.fill > 0 and h.kind == AREA and _light_on[h.fill] == 1 and h.look == null and Policy.shared(h.ink.c):
			_panels[[h.ink.c.to_rgba32(), h.a]] = true
	_find_groups(map)
	_find_meshes()
	_find_solids(map)
	_find_marks(map)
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
	if OS.get_name() == "iOS":
		out["Resources"] = _res_text(w.res)
		out["Contents"] = "%d 0 R" % _stream({}, body)
	else:
		# PDFium draws letters for the stripes of a screen, with colored edges, but only onto opaque ground. So all of it,
		# paper included, is one drawing that is painted on its own first.
		var sheet := _stream({"Type": "/XObject", "Subtype": "/Form", "BBox": "[%.5f %.5f %.5f %.5f]" % [_box.position.x - 2.0, _box.position.y - 2.0, _box.end.x + 2.0, _box.end.y + 2.0], "Group": "<</S/Transparency/I true/K false/CS/DeviceRGB>>", "Resources": _res_text(w.res)}, body)
		out["Resources"] = "<</XObject<</X0 %d 0 R>>>>" % sheet
		out["Contents"] = "%d 0 R" % _stream({}, "/X0 Do".to_ascii_buffer())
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
	var pages := PDFImporter.page_count(_doc.path)
	if pages <= 0:
		return false
	var fine := false
	for how in 3:
		_why = ""
		if how < 2:
			_doc.file = FileAccess.open(_doc.path, FileAccess.READ)
		else:
			_doc.file = _in_order(pages)
		if _doc.file == null:
			continue
		_doc.texts.clear()
		_doc.bodies.clear()
		_doc.data.clear()
		_doc.packs.clear()
		_doc.made.clear()
		_doc.secret.clear()
		_doc.cipher = ""
		# Either both of us find the same pages, or one has it wrong.
		if _index(how == 1) and _doc.order.size() == pages:
			fine = true
			break
	if not fine:
		_doc.file = null
		return false
	if _doc.copy == "":
		var most := 0
		for k: int in _doc.ctx["xref"]:
			most = maxi(most, k)
		_doc.first = most + 1
		_doc.next = most + 1
		_doc.tree = _new()
	_doc.pics = PdfLook.recall_pictures(_doc.path)
	return true


# A copy that the PDF library made. It can read files that are broken or locked in ways we don't know.
func _in_order(pages: int) -> FileAccess:
	if not ClassDB.class_exists("PDFDocument") or FileAccess.get_size(_doc.path) > 40 << 20 or pages > 1500:
		return null
	var place := _dir().path_join("%d_%d.src.pdf" % [OS.get_process_id(), get_instance_id()])
	DirAccess.make_dir_recursive_absolute(_dir())
	var bytes: PackedByteArray = PDFImporter._locked(func() -> PackedByteArray:
		var doc: Object = PDFImporter._get_doc_unlocked(_doc.path)
		if doc == null:
			return PackedByteArray()
		var all: Object = doc.call("extract_pages", PackedInt32Array(range(pages)))
		return all.call("save_to_buffer") if all != null else PackedByteArray()
	)
	if bytes.is_empty():
		return null
	var f := FileAccess.open(place, FileAccess.WRITE)
	if f == null:
		return null
	f.store_buffer(bytes)
	f.close()
	f = FileAccess.open(place, FileAccess.READ)
	DirAccess.remove_absolute(place)       # stays readable as long as it is open, else it goes with the next tidy()
	return f


# Finds out where the objects of the file are, and which of them are pages. scan: don't believe its table
func _index(scan: bool) -> bool:
	var f := _doc.file
	var size := f.get_length()
	if size < 64:
		return false
	_doc.ctx = {"file": f, "file_len": size, "xref": {}, "obj_cache": {}, "objstm_loaded": {}, "root_id": -1, "dest_y": {}}
	_doc.order.clear()
	var xref: Dictionary = _doc.ctx["xref"]
	var trailer := ""
	if scan:
		if size > 16 << 20:
			return false
		f.seek(0)
		var all := _latin(f.get_buffer(size))
		for m in PDFImporter._get_rx("(?<!\\d)(\\d{1,8})\\s+\\d+\\s+obj\\b").search_all(all):
			xref[int(m.get_string(1))] = [1, m.get_start(1), 0]
		for m in PDFImporter._get_rx("(?s)trailer\\s*(<<.{0,3000})").search_all(all):
			if m.get_string(1).contains("/Root") or trailer == "":
				trailer = m.get_string(1)
		var root := 0
		var packs: Array[int] = []
		for m in PDFImporter._get_rx("/Type\\s*/(Catalog|ObjStm|XRef)\\b").search_all(all):
			# Which object is it in?
			var from := all.rfind(" obj", m.get_start())
			var head := PDFImporter._get_rx("(\\d+)\\s+\\d+\\s*$").search(all.substr(maxi(0, from - 24), mini(24, from)))
			if from == -1 or head == null:
				continue
			var id := int(head.get_string(1))
			match m.get_string(1):
				"Catalog": root = id
				"ObjStm": packs.append(id)
				"XRef":
					if trailer == "":
						trailer = all.substr(from + 4, 3000).get_slice("stream", 0)
		_unlock(trailer)
		for id in packs:
			for n: int in _open_pack(id):
				if not xref.has(n):
					xref[n] = [2, id, 0]
					if PdfColors.dict(get_text(n)).get("Type", "") == "/Catalog":
						root = n
		var said := PdfColors.dict(trailer).get("Root", "") as String
		if PdfColors.is_ref(said) and PdfColors.dict(get_text(said)).has("Pages"):
			root = PdfColors.ref(said)
		_doc.ctx["root_id"] = root
	else:
		f.seek(maxi(0, size - 4096))
		var m := PDFImporter._get_rx("startxref\\s+(\\d+)").search_all(_latin(f.get_buffer(4096)))
		if m.is_empty():
			return false
		var at := int(m[-1].get_string(1))
		PDFImporter._load_xref_chain(_doc.ctx, at, {})
		# What it says about itself may stand in any of its tables.
		for i in 12:
			if at <= 0 or at >= size:
				break
			f.seek(at)
			var t := _latin(f.get_buffer(mini(4 << 20, size - at)))
			if t.strip_edges().begins_with("xref"):
				t = t.substr(maxi(0, t.find("trailer")), 4000)
			else:
				t = t.left(4000).get_slice("stream", 0)
			if t.contains("/Encrypt"):
				trailer = t
				break
			at = int(PdfColors.dict(t).get("Prev", "0"))
		if trailer != "":
			_unlock(trailer)
	if _why != "" or int(_doc.ctx["root_id"]) <= 0:
		return false
	_doc.top = PdfColors.dict(get_text(int(_doc.ctx["root_id"])))
	var seen := {}
	_find_pages(PdfColors.ref(_doc.top.get("Pages", "0 0 R")), seen, 0)
	return not _doc.order.is_empty()


# How large the page is for whoever shows it. Zero: not known here
func _real_size(page: int) -> Vector2:
	if not ClassDB.class_exists("PDFDocument"):
		return Vector2.ZERO
	return PDFImporter._locked(func() -> Vector2:
		var doc: Object = PDFImporter._get_doc_unlocked(_doc.path)
		var p: Object = doc.call("get_page", page) if doc != null else null
		return p.call("get_page_size") if p != null else Vector2.ZERO
	)


func _find_pages(id: int, seen: Dictionary, deep: int) -> void:
	if seen.has(id) or deep > 60 or id <= 0:
		return
	seen[id] = true
	var d := PdfColors.dict(get_text(id))
	if d.has("Kids"):
		for k in PdfColors.split(get_text(d["Kids"])):
			if PdfColors.is_ref(k):
				_find_pages(PdfColors.ref(k), seen, deep + 1)
	elif not d.is_empty() and get_text(d.get("Type", "/Page")).strip_edges() != "/Pages":
		_doc.order.append(id)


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
		var got := _read_object(id).strip_edges()
		while got.begins_with("%"):
			got = got.substr(maxi(got.find("\n"), got.find("\r")) if got.find("\n") == -1 or got.find("\r") == -1 else mini(got.find("\n"), got.find("\r"))).strip_edges() if got.contains("\n") or got.contains("\r") else ""
		_doc.texts[id] = got
		if not PdfColors.is_ref(got):
			return got
		id = PdfColors.ref(got)
	return ""


# An object up to its data
func _read_object(id: int) -> String:
	var entry: Array = (_doc.ctx["xref"] as Dictionary).get(id, [])
	if entry.size() < 2:
		return ""
	if int(entry[0]) == 2:
		if not _open_pack(int(entry[1])).has(id):
			return ""
		return _latin(_doc.bodies[id])
	var f := _doc.file
	var at := int(entry[1])
	if at <= 0 or at >= f.get_length():
		return ""
	var much := 1024
	var rx := PDFImporter._get_rx("\\A\\s*+(\\d++)\\s++(\\d++)\\s*+obj")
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
			if stop != null and stop.get_string() == "stream":
				_doc.data[id] = at + stop.get_end()
			var out := t.substr(head.get_end(), to - head.get_end())
			_doc.bodies[id] = b.slice(head.get_end(), to)
			if _doc.cipher != "" and (out.contains("(") or out.contains("<")):
				out = _open_strings(out, id, int(head.get_string(2)))
				_doc.bodies[id] = _to_bytes(out)
			return out
		much *= 8
	return ""


# Reads a pack of objects. Returns which ones are in it.
func _open_pack(id: int) -> Dictionary:
	if _doc.packs.has(id):
		return _doc.packs[id]
	var got := {}
	_doc.packs[id] = got
	var d := PdfColors.dict(get_text(id))
	var data := unpacked(id)
	var first := int(get_text(d.get("First", "0")))
	if data.is_empty() or first <= 0 or first > data.size():
		return got
	var n := PdfColors.numbers(_latin(data.slice(0, first), " "))
	var xref: Dictionary = _doc.ctx["xref"]
	for i in range(0, n.size() - 1, 2):
		var from := first + int(n[i + 1])
		var to := first + int(n[i + 3]) if i + 3 < n.size() else data.size()
		if from < first or to <= from or to > data.size():
			continue
		got[int(n[i])] = true
		# Another pack may have a newer one.
		var entry: Array = xref.get(int(n[i]), [])
		if entry.is_empty() or int(entry[0]) == 2 and int(entry[1]) == id:
			_doc.bodies[int(n[i])] = data.slice(from, to)
	return got


# The bytes of an object up to its data
func _body(id: int) -> PackedByteArray:
	var t := get_text(id)
	if not _doc.bodies.has(id) and t != "":
		_read_object(id)
	return _doc.bodies.get(id, PackedByteArray())


# What follows an object, just as it is in the file. null: there is nothing, or it is broken
func _raw(id: int) -> Variant:
	var t := get_text(id)
	if not t.begins_with("<<") or not _doc.data.has(id):
		return null
	var d := PdfColors.dict(t)
	var size := int(get_text(d.get("Length", "-1")))
	var f := _doc.file
	var at: int = _doc.data[id]
	f.seek(at)
	var start := f.get_buffer(2)
	at += 2 if start.size() == 2 and start[0] == 13 and start[1] == 10 else 1
	var out: Variant = null
	if size >= 0 and at + size <= f.get_length():
		f.seek(at + size)
		if _latin(f.get_buffer(20)).strip_edges().begins_with("endstream"):
			f.seek(at)
			out = f.get_buffer(size)
	if out == null:
		# The length is wrong: up to where it ends
		f.seek(at)
		var all := f.get_buffer(mini(8 << 20, f.get_length() - at))
		var end := all.find(101)
		while end != -1:
			if all.slice(end, end + 9).get_string_from_ascii() == "endstream" or all.slice(end, end + 6).get_string_from_ascii() == "endobj":
				if end > 0 and all[end - 1] == 10:
					end -= 1
				if end > 0 and all[end - 1] == 13:
					end -= 1
				out = all.slice(0, end)
				break
			end = all.find(101, end + 1)
	if out != null and _doc.cipher != "" and d.get("Type", "") != "/XRef" and not get_text(d.get("Filter", "")).contains("/Crypt"):
		var entry: Array = _doc.ctx["xref"][id]
		return _open_bytes(out, id, int(entry[2]) if entry.size() > 2 else 0)
	return out


# ---------------------------------------------------------------- Files that are locked, but not with a password

# Many files may be read by everybody, but are written in a cipher all the same.
func _unlock(trailer: String) -> void:
	var t := PdfColors.dict(trailer)
	if not t.has("Encrypt"):
		return
	var d := PdfColors.dict(get_text(t["Encrypt"]))
	_doc.texts.clear()
	_doc.bodies.clear()
	if get_text(d.get("Filter", "")) != "/Standard":
		_no("locked")
		return
	var v := int(get_text(d.get("V", "0")))
	var r := int(get_text(d.get("R", "0")))
	var o := PdfColors.bytes(get_text(d.get("O", "()")))
	var u := PdfColors.bytes(get_text(d.get("U", "()")))
	var how := "RC4"
	if v >= 4:
		var filters := PdfColors.dict(get_text(d.get("CF", "")))
		var one := PdfColors.dict(get_text(filters.get(str(d.get("StmF", "/Identity")).substr(1), "")))
		how = {"/V2": "RC4", "/AESV2": "AES", "/AESV3": "AES3"}.get(get_text(one.get("CFM", "")), "")
	if how == "" or v < 1 or v == 3:
		_no("locked")
		return
	if v >= 5:
		if r != 5 or u.size() < 48:
			_no("locked")       # the newest way takes hashes that are not at hand here
			return
		var h := HashingContext.new()
		h.start(HashingContext.HASH_SHA256)
		h.update(u.slice(40, 48))
		var aes := AESContext.new()
		var ue := PdfColors.bytes(get_text(d.get("UE", "()")))
		var check := HashingContext.new()
		check.start(HashingContext.HASH_SHA256)
		check.update(u.slice(32, 40))
		if ue.size() < 32 or check.finish() != u.slice(0, 32):
			_no("password")
			return
		aes.start(AESContext.MODE_CBC_DECRYPT, h.finish(), _zeros(16))
		_doc.secret = aes.update(ue.slice(0, 32))
		_doc.cipher = how
		return
	var pad := "28bf4e5e4e758a4164004e56fffa01082e2e00b6d0683e802f0ca9fe6453697a".hex_decode()
	var id_ := PackedByteArray()
	var ids := PdfColors.split(get_text(t.get("ID", "[]")))
	if not ids.is_empty():
		id_ = PdfColors.bytes(get_text(ids[0]))
	var many := 5 if v == 1 else clampi(int(get_text(d.get("Length", "40" if v < 4 else "128"))) / 8, 5, 16)
	if v == 4:
		many = 16
	var p := int(get_text(d.get("P", "0")))
	var all := pad.duplicate()
	all.append_array(o.slice(0, 32))
	all.append_array([p & 255, p >> 8 & 255, p >> 16 & 255, p >> 24 & 255])
	all.append_array(id_)
	if r >= 4 and get_text(d.get("EncryptMetadata", "true")) == "false":
		all.append_array([255, 255, 255, 255])
	var key := _md5(all)
	if r >= 3:
		for i in 50:
			key = _md5(key.slice(0, many))
	key = key.slice(0, many)
	# Does it open without a password?
	var test: PackedByteArray
	if r < 3:
		test = _rc4(key, pad)
	else:
		var x := pad.duplicate()
		x.append_array(id_)
		test = _md5(x)
		for i in 20:
			var k := key.duplicate()
			for j in k.size():
				k[j] ^= i
			test = _rc4(k, test)
	if test.slice(0, 16) != u.slice(0, 16):
		_no("password")
		return
	_doc.secret = key
	_doc.cipher = how


static func _zeros(n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(n)
	return b


static func _md5(b: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return h.finish()


static func _rc4(key: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	var s := PackedByteArray()
	s.resize(256)
	for i in 256:
		s[i] = i
	var j := 0
	for i in 256:
		j = j + s[i] + key[i % key.size()] & 255
		var x := s[i]
		s[i] = s[j]
		s[j] = x
	var out := b.duplicate()
	var a := 0
	j = 0
	for i in out.size():
		a = a + 1 & 255
		var x := s[a]
		j = j + x & 255
		var y := s[j]
		s[a] = y
		s[j] = x
		out[i] ^= s[x + y & 255]
	return out


func _open_bytes(b: PackedByteArray, id: int, generation: int) -> PackedByteArray:
	var key := _doc.secret
	if _doc.cipher != "AES3":
		key = key.duplicate()
		key.append_array([id & 255, id >> 8 & 255, id >> 16 & 255, generation & 255, generation >> 8 & 255])
		if _doc.cipher == "AES":
			key.append_array([0x73, 0x41, 0x6c, 0x54])
		key = _md5(key).slice(0, mini(16, _doc.secret.size() + 5))
	if _doc.cipher == "RC4":
		return _rc4(key, b)
	if b.size() < 32:
		return PackedByteArray()
	var aes := AESContext.new()
	if aes.start(AESContext.MODE_CBC_DECRYPT, key, b.slice(0, 16)) != OK:
		return PackedByteArray()
	var out := aes.update(b.slice(16, b.size() - b.size() % 16))
	var fill := out[-1] if not out.is_empty() else 0
	return out.slice(0, out.size() - fill) if fill >= 1 and fill <= 16 else out


# The strings in an object are locked one by one.
func _open_strings(t: String, id: int, generation: int) -> String:
	var out := PackedStringArray()
	var from := 0
	for m in PDFImporter._get_rx("(?s)%[^\\r\\n]*+|(\\((?:[^()\\\\]++|\\\\.|(?1))*+\\))|<<|(<[0-9A-Fa-f\\s]*+>)").search_all(t):
		if m.get_string(1) == "" and m.get_string(2) == "":
			continue
		out.append(t.substr(from, m.get_start() - from))
		out.append("<" + _open_bytes(PdfColors.bytes(m.get_string()), id, generation).hex_encode() + ">")
		from = m.get_end()
	out.append(t.substr(from))
	return "".join(out)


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
	var top := PdfColors.dict(get_text(_doc.top.get("OCProperties", "")))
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


# Draws a page that is only needed for a moment, in a file of its own. text: what is in its dictionary besides its type
func _draw_once(text: String, scale: float, twice: float) -> Image:
	var was: Array = [_doc.copy, _doc.size, _doc.last, _doc.kids, _doc.there, _doc.spots, _doc.fresh, _add]
	var ours: Array = []
	# What was made for it is at the end of the list, and maybe something for the page before it.
	ours.assign(_once)
	_once = []
	_doc.copy = _dir().path_join("%d_%d_%d.pdf" % [OS.get_process_id(), get_instance_id(), _new()])
	DirAccess.make_dir_recursive_absolute(_dir())
	var kids: Array[int] = [_new()]
	_doc.kids = kids
	_doc.there = {}
	_doc.spots = {}
	_doc.last = 0
	_doc.fresh = 0
	_add = ours
	_put(kids[0], "<</Type/Page/Parent %d 0 R%s>>" % [_doc.tree, text])
	var img: Image = null
	var f := FileAccess.open(_doc.copy, FileAccess.WRITE)
	if f != null:
		f.store_buffer(_to_bytes(PDF_FIRST))
		_doc.size = f.get_length()
		f.close()
		if _write():
			img = PDFImporter.render_page(_doc.copy, 0, scale, twice)
	else:
		_doc.disk = true
	PDFImporter.close_doc(_doc.copy)
	DirAccess.remove_absolute(_doc.copy)
	_doc.copy = was[0]
	_doc.size = was[1]
	_doc.last = was[2]
	_doc.kids = was[3]
	_doc.there = was[4]
	_doc.spots = was[5]
	_doc.fresh = was[6]
	_add = was[7]
	return img if img != null and not img.is_empty() else null


var _once: Array = []                # objects for _draw_once: [number, bytes]

func _put_once(d: Dictionary, raw: PackedByteArray) -> int:
	var id := _new()
	d["Length"] = str(raw.size())
	var out := _to_bytes(PdfColors.text(d) + "stream\n")
	out.append_array(raw)
	out.append_array("\nendstream".to_ascii_buffer())
	_once.append([id, out])
	return id


# Adds the new objects to the copy, together with what they need from the original.
func _write() -> bool:
	if _doc.copy == "":
		var dir := _dir()
		DirAccess.make_dir_recursive_absolute(dir)
		_lock.lock()
		var first := _count == 0
		_count += 1
		_lock.unlock()
		if first:
			tidy()
		_lock.lock()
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
			_doc.disk = true
			return false
		n.store_buffer(_to_bytes(PDF_FIRST))
		n.close()
		_doc.size = _to_bytes(PDF_FIRST).size()
		if FileAccess.get_size(_doc.copy) != _doc.size:
			DirAccess.remove_absolute(_doc.copy)
			_lock.lock()
			_used.erase(_doc.copy)
			_lock.unlock()
			_doc.copy = ""
			_doc.disk = true
			return false
	var top := {"Type": "/Catalog", "Pages": "%d 0 R" % _doc.tree}
	var was := _doc.top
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
		var body := _body(id)
		var t := get_text(id)
		if body.is_empty() or t == "" or PDFImporter._get_rx("/Type\\s*/(Page|Pages|Catalog|StructElem|StructTreeRoot)(?![A-Za-z])").search(t.left(20000)) != null:
			continue    # not there: that means nothing at all
		spots[id] = _doc.size + out.size()
		out.append_array(("%d 0 obj\n" % id).to_ascii_buffer())
		var raw: Variant = _raw(id) if t.begins_with("<<") and (t.contains("/Length") or _doc.data.has(id)) else null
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
	var every: Dictionary = _doc.spots.duplicate()     # nothing counts before it is on the disk
	every.merge(spots, true)
	# Now and then a table with everything in it, so that opening the file stays quick
	_doc.fresh += 1
	var all_of_it := _doc.last == 0 or _doc.fresh > 30
	if all_of_it:
		_doc.fresh = 0
		spots = every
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
		_doc.disk = true
		return false      # somebody else writes there, too
	f.seek(_doc.size)
	f.store_buffer(out)
	var fine := f.get_error() == OK
	f.close()
	if not fine or FileAccess.get_size(_doc.copy) != _doc.size + out.size():
		# A full disk has taken a part of it: back to what was whole, or nothing could ever be added again.
		f = FileAccess.open(_doc.copy, FileAccess.READ_WRITE)
		if f != null:
			f.resize(_doc.size)
			f.close()
		_doc.disk = true
		return false
	_doc.there = had
	_doc.spots = every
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
const COMMANDS := "(?s)%[^\\r\\n]*+|((?:(?<![^\\s\\[\\]()<>])[-+.\\d]++\\s++(?:[-+.\\d]++\\s++)*+)?+)(?:(?<![^\\s\\[\\]()<>])(?:(m|re)(?=[\\s\\d.-])((?:\\s*+(?:[-+.\\d]++\\s++)*+(?:re|[mlcvyh])(?=[\\s\\d.-]|$))*+)(?:\\s*+(W\\*?+)(?=\\s|$))?+(?:\\s*+(f\\*?+|F|S|s|B\\*?+|b\\*?+|n)(?=[\\s/\\[(<%]|$))?+|(BI)(?=[\\s/])((?:(?!\\sID\\s).)*+)\\sID\\s.*?EI(?=\\s++(?:Q|q|EMC|BT|BI|/|[-+.\\d\\[])|\\s*+$)|(q|Q|cm|Tm|Td|TD|T\\*|g|rg|G|RG|k|K|scn?|SCN?|w|BT|ET|TL|Tc|Tz|Tr|EMC|BDC|BMC|W\\*?+|f\\*?+|F|S|s|B\\*?+|b\\*?+|n|BI|h|d1)(?=[\\s/\\[()<%]|$))|/([^\\s/<>\\[\\](){}%]*+)\\s*+(?:(?:[-+.\\d]++\\s++|/([^\\s/<>\\[\\](){}%]*+)\\s*+)?+(Do|gs|sh|cs|CS|scn|SCN|Tf|BDC)(?=[\\s/\\[()<%]|$))?+|(\\((?:[^()\\\\]++|\\\\.|(?12))*+\\)|<[0-9A-Fa-f\\s]*+>)\\s*+(Tj|'|\")?+|\\[((?:[^\\[\\]()<>]++|(?12))*+)\\]\\s*+(TJ)?+)"


# Reads a list of commands and notes down what has to be changed in it.
func _walk(w: Walk) -> bool:
	if w.deep > 14:
		return _no("too deep")
	_read += w.raw.size()
	if _read > MOST:
		return _no("too much")
	w.text = _latin(w.raw, " ")
	if w.text.contains("%"):
		# Remarks could stand between any two words. Spaces of the same length are easier.
		var parts := PackedStringArray()
		var from := 0
		for m in PDFImporter._get_rx("(?s)(%[^\\r\\n]*+)|(\\((?:[^()\\\\]++|\\\\.|(?2))*+\\))|<[0-9A-Fa-f\\s]*+>|(?<=\\s)BI(?=[\\s/]).*?\\sID\\s.*?EI(?=\\s)").search_all(w.text):
			if m.get_string(1) != "":
				parts.append(w.text.substr(from, m.get_start() - from))
				parts.append(" ".repeat(m.get_end() - m.get_start()))
				from = m.get_end()
		if from > 0:
			parts.append(w.text.substr(from))
			w.text = "".join(parts)
	var st := w.st
	var back: Array[State] = []
	var tm := Transform2D.IDENTITY
	var line := Transform2D.IDENTITY
	var path_from := -1
	var path := ""
	var clip_with := ""
	var letters := false          # a clip made of letters is being collected
	var count := 0
	var rx := PDFImporter._get_rx(COMMANDS)
	var pos := 0                  # so far it was read
	var much := 200000
	var some: Array[RegExMatch] = []
	var next := 0
	while true:
		if next >= some.size():
			# In pieces, so that it can be stopped. Each one ends where nothing goes on: after q, Q or ET.
			if pos >= w.text.length():
				break
			if _late():
				return false
			var to := mini(w.text.length(), pos + much)
			some = rx.search_all(w.text, pos, to)
			next = 0
			if to < w.text.length():
				var k := some.size() - 1
				while k > 0 and (some[k].get_end() > to - 3000 or not some[k].get_string(8) in ["q", "Q", "ET"]):
					k -= 1
				if k <= 0:
					much *= 4
					some.clear()
					continue
				pos = some[k].get_end()
				some.resize(k + 1)
			else:
				pos = to
			if some.is_empty():
				continue
		var m := some[next]
		next += 1
		count += 1
		if count & 127 == 0:
			_count_all += 128
			_rough = _count_all > ROUGH
			if _late():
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
			elif op == "Tc":
				st.gap = float(m.get_string(1))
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
			i.n = 3
			i.c = Color(n[0], n[1], n[2]).clamp() if n.size() > 2 else Color.BLACK
			return i
		"k", "K":
			i.n = 4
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
		# sc without a space: the one of g, rg or k is still set. Numbers that are too many don't count, too few: go by them.
		i.n = was.n
		match mini(n.size(), was.n):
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


## Colors with a profile of their own: some of them are drawn, to see what they look like. That is much simpler than reading
## the profile, and just what the page shows.
func measure(s: Space, profile: String) -> void:
	if not PdfColors.is_ref(profile):
		return
	if s.n == 3:
		var text := _latin(unpacked(profile).slice(0, 4096), "")
		if text == "" or text.contains("sRGB") or text.contains("IEC61966"):
			return
	var key := "M" + profile
	if not _doc.made.has(key):
		_doc.made[key] = PackedColorArray()
		var steps: int = {1: 65, 3: 9, 4: 7}[s.n]
		var all := int(pow(steps, s.n))
		var raw := PackedByteArray()
		var wide := steps if s.n < 4 else steps * steps
		for i in all:
			var k := i
			for j in s.n:
				raw.append(roundi(k % steps * 255.0 / (steps - 1)))
				k /= steps
		var img := _drawn({"Type": "/XObject", "Subtype": "/Image", "Width": str(wide), "Height": str(all / wide), "BitsPerComponent": "8", "ColorSpace": "[/ICCBased %s]" % profile}, raw)
		if img != null:
			var got := PackedColorArray()
			for i in all:
				got.append(Color(img.get_pixel(i % wide, i / wide), 1.0))
			_doc.made[key] = got
	if not (_doc.made[key] as PackedColorArray).is_empty():
		s.seen = _doc.made[key]
		s.steps = {1: 65, 3: 9, 4: 7}[s.n]


# A set of settings
func _state(w: Walk, name_: String) -> void:
	var d := PdfColors.dict(get_text(_names(w.res, "ExtGState").get(name_, "")))
	var st := w.st
	var again := false
	if d.has("ca") or d.has("CA"):
		if d.has("ca"):
			st.a = clampf(float(get_text(d["ca"])), 0.0, 1.0) * st.through
		if d.has("CA"):
			st.sa = clampf(float(get_text(d["CA"])), 0.0, 1.0) * st.through
		w.todo.append([ALPHA, 0, 0, [st.a / maxf(st.through, 0.001) if d.has("ca") else -1.0, st.sa / maxf(st.through, 0.001) if d.has("CA") else -1.0]])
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
		again = true
	for k: String in ["TR", "TR2", "HT", "BG", "BG2", "UCR", "UCR2"]:
		again = d.erase(k) or again         # made for the colors there were, and for printers
	if again:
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
	if s.square or r.size.x < 3.0 or r.size.y < 3.0 or _rough and r.get_area() < 2000.0:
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
	var most := 7 if not _rough else 3
	var nx := clampi(ceili(r.size.x), 1, most)
	var ny := clampi(ceili(r.size.y), 1, most)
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
	var most := _winner(count)
	if w.st.s.pat == "" and w.st.sa > 0.9 and s.polys.size() < 40 and _near(_from[most], w.st.s.c) > 0.02:
		# A line in the color of what is on one side of it belongs to that: white beside a box on white paper.
		var side := maxf(w.st.wide * _scale(w.st.at) * 0.5, 0.5) + 1.0
		for way: float in [-side, side]:
			var by := {}
			var all := 0
			for p in s.polys:
				for k in range(0, p.size() - 1, maxi(1, (p.size() - 1) / 12)):
					var off := (p[k + 1] - p[k]).orthogonal().normalized() * way
					var n := clampi(int(p[k].distance_to(p[k + 1]) / 3.0), 1, 10)
					for j in n:
						var q := p[k].lerp(p[k + 1], (j + 0.5) / n) + off
						if w.st.clip.grow(2.0).has_point(q):
							var id := w.map.at(q)
							all += 1
							if id >= 0 and _near(_from[id], w.st.s.c) < 0.012:
								by[id] = by.get(id, 0) + 1
			if all > 2:
				var sum := 0
				for id: int in by:
					sum += by[id]
				if sum * 10 >= all * 8:
					var got := _winner(by)
					_sure = true
					return got
	return most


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
		if s.square or _rough and px.get_area() < 200:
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
	if not w.sign and not s.square and r.size.x > 2.0 and r.size.y > 2.0:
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

# Dark words on a dark photo: nobody would write that. Where it fades out somewhere, it has faded out here, and the words
# lie on what is behind.
func _behind(id: int, ink: Ink) -> int:
	while id > 0 and _faded.has(id) and ink.pat == "" and absf(PdfLook.oklab(ink.c).x - PdfLook.oklab(_from[id]).x) < 0.35:
		id = _faded[id]
	return id


# Notes down that something is painted right before `at`. big: how much of the map it covers, for areas
func _hit(w: Walk, at: int, kind: int, line: bool, under: int, box: Rect2, size := -1.0, big := 0.0) -> Hit:
	var st := w.st
	if kind == TEXT or box.get_area() < w.map.size.x * w.map.size.y * 0.02:      # small areas are often letters too
		under = _behind(under, st.s if line else st.f)
	if kind != AREA and not w.todo.is_empty() and w.todo[-1][0] == HIT:
		# Often it goes on with the same color, on the same ground. Then there is nothing to change.
		var was: Hit = w.todo[-1][3]
		if was.line == line and was.ink == (st.s if line else st.f) and was.under == maxi(under, 0) and was.kind == kind and is_equal_approx(was.size, size) and was.fill <= 0 and was.a == (st.sa if line else st.a) and was.mask == st.mask and was.one == _sure and was.map == w.map:
			return was
	var h := Hit.new()
	_every.append(h)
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
		_blind = _blind or h.look == null
		if h.look != null and not h.look.bare:
			c = h.look.c
	w.todo.append([HIT, at, at, h])
	h.map = w.map
	var part := box.intersection(st.clip)
	h.box = Rect2(part.position * w.map.unit, part.size * w.map.unit)
	_order.append(h)
	if kind == LINE:
		_lines[c.to_rgba32()] = true
	if kind == AREA:
		var b := _from[h.under]
		var bands := 1
		if h.look != null and h.look.shading != null and h.look.shading.type in [2, 3]:
			bands = 12
		for i in bands:
			var one := c if bands == 1 else h.look.shading.from[i * (h.look.shading.from.size() - 1) / (bands - 1)]
			var id := _new_fill(b.lerp(_blend(h.mode, b, one), h.a * (0.5 if st.mask else 1.0)), Color.BLACK, _as_is[h.under] if h.a < 0.6 or st.mask else 0)
			if id > 0 and _as_is[id] == 1 and _faded.has(h.under):
				_faded[id] = _faded[h.under]
			if i == 0 and id > 0:
				h.fill = id
				_hit_of[id] = h
		if _is_marker(w, h, c, box):
			h.over_text = true
		if h.fill > 0 and w.map == _map and (big > w.map.size.x * w.map.size.y * 0.3 or size > 3.0 and (part.size.x > w.map.size.x * 0.9 or part.size.y > w.map.size.y * 0.9)):
			_light_on[h.fill] = 1
		if h.look == null and size > 0.0 and size > _big.get(c.to_rgba32(), 0.0):
			_big[c.to_rgba32()] = size
	return h


# A light color one can look through, painted over a text that is there already
func _is_marker(w: Walk, h: Hit, c: Color, box: Rect2) -> bool:
	if h.a > 0.95 or h.a < 0.05 or h.mask or h.mode != "Normal" or h.look != null or w.map != _map or c.get_luminance() < 0.45 or _from[h.under].get_luminance() < 0.6:
		return false
	for p in _spots:
		if box.has_point(p):
			return true
	return false


func _paint(w: Walk, from: int, path: String, op: String, clip_with: String) -> bool:
	var st := w.st
	var fills := op in ["f", "F", "f*", "B", "B*", "b", "b*"]
	var lines := op in ["S", "s", "B", "B*", "b", "b*"]
	var holes := op.ends_with("*")
	var s: Shape = null
	var wide := st.wide * _scale(st.at)      # how thick the line is, in cells
	var rough := _rough and lines and not fills and clip_with == "" and wide < 2.0
	if rough:
		pass
	elif fills or clip_with != "" or not w.map.plain or wide >= 2.0:
		s = _shape(path, st.at)
		if op == "s" or op.begins_with("b"):
			s.closed = true
	var fill: Hit = null
	var draw: Hit = null
	if fills and not s.polys.is_empty():
		var id := _under(w, s, holes)
		var m := _measure(s)
		var r := s.box.intersection(st.clip)
		# Is what is under it only a frame around it? Then it lies on what the frame lies on.
		for i in 3:
			var p: Hit = _hit_of.get(id)
			var mine := r.get_area() * w.map.unit * w.map.unit
			if p == null or p.map != w.map or p.box.get_area() > w.map.size.x * w.map.size.y * w.map.unit * w.map.unit * 0.5 or mine < p.box.get_area() * 0.6 or mine > p.box.get_area() * 1.02:
				break
			id = p.under
		fill = _hit(w, from, TEXT if st.by_text else AREA, false, id, s.box, m.x * 2.0 / m.y * w.map.unit, minf(m.x, r.get_area() if r.has_area() else 0.0))
		# As compact as a disk or an oval, not only drawn with curves like a sign or a letter
		fill.round = path.contains("c") and 4.0 * PI * m.x > 0.8 * m.y * m.y
		if not fill.round and s.polys.size() == 1 and s.polys[0].size() <= 9:
			fill.corners = Transform2D.IDENTITY.scaled(Vector2.ONE * w.map.unit) * s.polys[0]
	if lines:
		var under := w.map.ground
		if s != null and not s.polys.is_empty():
			under = _along(w, s)
		elif rough and not w.map.plain:
			# Only where it starts
			var n := _split(path.left(60).get_slice("m", 0))
			under = maxi(0, w.map.at(st.at * Vector2(n[0], n[1]))) if n.size() >= 2 else under
			_sure = true
		draw = _hit(w, from, TEXT if st.by_text else LINE, true, under, s.box.grow(wide * 0.5) if s != null else Rect2(), wide * w.map.unit)
	if fill != null and draw != null and draw != fill:
		draw.mate = fill
	if draw != null and draw.fill <= 0 and _area != null or fill != null and draw != null:
		# An outline in the color of the area it goes around is a part of it.
		var a := fill if fill != null else _area
		if a.map == w.map and a.look == null and draw.look == null and a.ink.c == draw.ink.c and a.a == draw.a and s != null and (fill != null or (s.box.position - _area_box.position).abs().max(Vector2.ONE * 1.5) == Vector2.ONE * 1.5 and (s.box.end - _area_box.end).abs().max(Vector2.ONE * 1.5) == Vector2.ONE * 1.5):
			draw.like = a
	if fill != null and fill.fill > 0:
		_area = fill
		_area_box = s.box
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
	_join_scales()


# Several maps on a page that use one scale of colors get turned as one. Each for itself, a map with only the pale end of
# the scale would get other colors than its neighbor, and nobody could compare them any more.
func _join_scales() -> void:
	var all: Array[Group] = []
	var sets: Array[Dictionary] = []
	for h in _order:
		if h.group != null and h.nth == 0 and h.kind == AREA:
			all.append(h.group)
			var some := {}
			for x: Hit in h.group.hits:
				if x.kind == AREA:
					some[Vector3i(roundi(x.ink.c.r * 24.0), roundi(x.ink.c.g * 24.0), roundi(x.ink.c.b * 24.0))] = true
			sets.append(some)
	if all.size() < 2 or all.size() > 200:
		return
	var order := range(all.size())
	order.sort_custom(func(a: int, b: int) -> bool: return sets[a].size() > sets[b].size())
	for i: int in order.size():
		var big: int = order[i]
		if all[big] == null:
			continue
		for k in range(i + 1, order.size()):
			var small: int = order[k]
			if all[small] == null or _near(_from[all[small].hits[0].under], _from[all[big].hits[0].under]) > 0.01:
				continue
			var same := 0
			for c: Vector3i in sets[small]:
				var found := false
				for x in range(-1, 2):
					for y in range(-1, 2):
						for z in range(-1, 2):
							found = found or sets[big].has(c + Vector3i(x, y, z))
				same += 1 if found else 0
			if same * 10 < sets[small].size() * 8:
				continue
			for h: Hit in all[small].hits:
				h.group = all[big]
				h.nth = all[big].hits.size()
				all[big].hits.append(h)
			sets[big].merge(sets[small])
			all[small] = null


# Blocks and plates drawn as flat sides: shapes of one hue in different lightness that share edges, not all of them
# upright rectangles. Each alone would turn the pale side darkest, so they go together and keep their order.
func _find_solids(map: Canvas) -> void:
	var sides: Array[Hit] = []
	var labs := PackedVector3Array()
	for h in _order:
		if h.kind != AREA or h.corners.size() < 3 or h.fill <= 0 or h.group != null or h.look != null or h.ink.handed or h.a < 0.995 or h.mode != "Normal" or h.mask or h.map != map or _as_is[h.under] != 0:
			continue
		var v := Policy.lab(h.ink.c)
		if Vector2(v.y, v.z).length() > 0.02 and v.x < 0.97 and _sizable(h.corners):
			sides.append(h)
			labs.append(v)
	var n := sides.size()
	if n < 3 or n > 600:
		return
	var root := PackedInt32Array(range(n))
	for i in n:
		for j in range(i + 1, n):
			if not _touching(sides[i].box, sides[j].box) or absf(angle_difference(atan2(labs[i].z, labs[i].y), atan2(labs[j].z, labs[j].y))) > 0.45:
				continue
			if _on_outline(sides[i].corners, sides[j].corners) >= 2 or _on_outline(sides[j].corners, sides[i].corners) >= 2:
				var a := i
				while root[a] != a:
					a = root[a]
				var b := j
				while root[b] != b:
					b = root[b]
				root[b] = a
	var solids := {}
	for i in n:
		var a := i
		while root[a] != a:
			a = root[a]
		solids.get_or_add(a, []).append(i)
	for l: Array in solids.values():
		if l.size() < 3 or l.size() > 40:
			continue
		var tones := {}
		var lo := 1.0
		var hi := 0.0
		var slanted := false
		var colors := PackedColorArray()
		for i: int in l:
			tones[sides[i].ink.c.to_rgba32()] = true
			colors.append(sides[i].ink.c)
			lo = minf(lo, labs[i].x)
			hi = maxf(hi, labs[i].x)
			var p := sides[i].corners
			for k in p.size():
				var d := (p[(k + 1) % p.size()] - p[k]).abs()
				slanted = slanted or minf(d.x, d.y) > 2.0 and minf(d.x, d.y) > 0.15 * maxf(d.x, d.y)
		if not slanted or tones.size() < 3 or hi - lo < 0.15:
			continue
		var to := Policy.faces(colors, _doc.look)
		for k in l.size():
			sides[l[k]].face = true
			sides[l[k]].got = to[k]


# A side of a solid and no arrowhead or shaft: large enough and not thin
static func _sizable(p: PackedVector2Array) -> bool:
	var twice := 0.0
	var around := 0.0
	for k in p.size():
		var q := p[(k + 1) % p.size()]
		twice += p[k].cross(q)
		around += p[k].distance_to(q)
	return absf(twice) > 180.0 and absf(twice) / maxf(around, 1.0) > 2.5


static func _touching(a: Rect2, b: Rect2) -> bool:
	return a.grow(1.0).intersects(b)


# How many corners of one shape lie on the outline of another
static func _on_outline(a: PackedVector2Array, b: PackedVector2Array) -> int:
	var found: Array[Vector2] = []
	for p in a:
		if found.any(func(q: Vector2) -> bool: return q.distance_to(p) < 3.0):
			continue
		for k in b.size():
			if Geometry2D.get_closest_point_to_segment(p, b[k], b[(k + 1) % b.size()]).distance_to(p) < 1.0:
				found.append(p)
				break
	return found.size()


# Strokes and small fills of one strong dark color that touch are one mark, like an arrow with its head. Where its
# parts lie on different grounds, each alone could end up light here and dark there: all of it gets one light color.
func _find_marks(map: Canvas) -> void:
	var by := {}
	for h in _order:
		if h.kind == TEXT or h.kind > AREA or h.look != null or h.ink.handed or h.a < 0.995 or h.mode != "Normal" or h.mask or h.map != map or h.face or h.group != null:
			continue
		if h.kind == AREA and (maxf(h.box.size.x, h.box.size.y) > 60.0 or h.box.get_area() > 150.0 or _sizable(h.corners)):
			continue
		var v := Policy.lab(h.ink.c)
		if v.x < 0.65 and Vector2(v.y, v.z).length() > 0.08:
			by.get_or_add(h.ink.c.to_rgba32(), []).append(h)
	for l: Array in by.values():
		if l.size() < 2 or l.size() > 400:
			continue
		var left: Array = l.duplicate()
		while not left.is_empty():
			var one: Array[Hit] = [left.pop_back()]
			var i := 0
			while i < one.size():
				var near := one[i].box.grow(4.0)
				for k in range(left.size() - 1, -1, -1):
					var o: Hit = left[k]
					if near.intersects(o.box):
						one.append(o)
						left.remove_at(k)
				i += 1
			# The palest ground on the page is the darkest one in the dark: what reads there is the color for all of it.
			var base: Hit = null
			for h in one:
				var y := _from[h.under].get_luminance()
				if base == null or y > _from[base.under].get_luminance() + 0.02 or y > _from[base.under].get_luminance() - 0.02 and h.kind == LINE:
					base = h
			if one.size() < 4 and not one.any(func(h: Hit) -> bool: return h.kind == LINE):
				continue          # no shaft, drawn or dashed: a few small parts of a body are not a mark
			var ground := _from[base.under]
			var others: Array[Hit] = []
			for h in one:
				# On a ground that was dark and turned light a dark mark stays dark.
				if _near(_from[h.under], ground) > 0.02 and Policy.lab(_from[h.under]).x > 0.5 and maxf(h.box.size.x, h.box.size.y) <= 60.0:
					others.append(h)
			if others.is_empty():
				continue
			var dark := _paper() if ground.get_luminance() > 0.985 else _paint_color(ground, AREA, Color.WHITE, _paper(), 1000.0)
			var to := _paint_color(base.ink.c, base.kind, ground, dark, base.size)
			if Policy.lab(to).x > 0.6:
				for h in others:
					h.face = true
					h.got = to


# The edges of a mesh are drawn with its faces, all in one color. Deciding for each against its own surroundings would
# make some light and some dark: they all go by a face of middle lightness.
func _find_meshes() -> void:
	var by := {}
	for h in _order:
		if h.kind == LINE and h.mate != null and h.mate.fill > 0 and h.look == null and h.like == null:
			by.get_or_add([h.ink.c.to_rgba32(), snappedf(h.size, 0.1)], []).append(h)
	for l: Array in by.values():
		var faces := {}
		for h: Hit in l:
			faces[_from[h.mate.fill].to_rgba32()] = h.mate.fill
		if l.size() < 30 or faces.size() < 8:
			continue
		var order := faces.values()
		order.sort_custom(func(a: int, b: int) -> bool: return _from[a].get_luminance() < _from[b].get_luminance())
		for h: Hit in l:
			h.under = order[order.size() / 2]


# ---------------------------------------------------------------- Text

func _show(w: Walk, from: int, tm: Transform2D, show: String, list: bool) -> void:
	var st := w.st
	var id := w.map.ground
	_sure = true
	var t := st.at * tm
	var count := {}
	var long := 0.0
	var em := absf(st.size) * t.y.length()
	if not w.map.plain:
		long = maxf(_wide(st, show, list), absf(st.size) * 0.2 * st.stretch)
		var n := clampi(int(long * t.x.length() / 2.0), 2, 14)
		for i in n:
			for up: float in [0.12, 0.45]:
				var k := _behind(w.map.at(t * Vector2(long * (i + 0.5) / n, st.size * up)), st.s if st.draw in [1, 5] else st.f)
				count[k] = count.get(k, 0) + 1
		id = _winner(count)
	var hits: Array[Hit] = []
	if st.draw in [0, 2, 4, 6]:
		hits.append(_hit(w, from, TEXT, false, id, Rect2()))
	if st.draw in [1, 2, 5, 6]:
		hits.append(_hit(w, from, TEXT, true, id, Rect2()))
	if w.sign or hits.is_empty() or _rough:
		return
	if hits.size() == 2 and _is_rim(hits[1].ink.c, hits[0].ink.c, hits[0].under):
		hits[1].rims += 1
	for h in hits:
		h.texts += 1
	if em > 0.0 and _shown.size() < 20000:
		# The same letters in another color at the same place: the first ones are a rim.
		var place := Vector2i((t.origin / (em * 0.25)).round())
		var there: Array = _shown.get(place, [null])
		var was: Hit = there[0]
		if was != null and was.map == w.map and was != hits[0] and t.origin.distance_to(there[1]) < em * 0.1 and absf(em - float(there[2])) < em * 0.2 and _is_rim(was.ink.c, hits[0].ink.c, hits[0].under) and _same_letters(there[3], show):
			was.rims += 1
			was.letters = hits[0]
		_shown[place] = [hits[0], t.origin, em, show]
	if w.map == _map and _spots.size() < 4000:
		_spots.append(t * Vector2(long * 0.5, st.size * 0.3) if long > 0.0 else t * Vector2(st.size * 0.3, st.size * 0.3))
	if w.map.plain:
		_line = null
		return
	# Does it go on with the text before it?
	var along := t.x.normalized()
	if _line != null:
		var gap := t.origin - _line.end
		if _line.ink == hits[0].ink and absf(_line.size - em) < em * 0.05 and _line.along.dot(along) > 0.99 and absf(gap.cross(along)) < em * 0.15 and gap.dot(along) > -em * 0.6 and gap.dot(along) < em * 1.6 and (count.size() > 1 or _line.count.size() > 1 or _line.count.has(id)):
			for k: int in count:
				_line.count[k] = _line.count.get(k, 0) + count[k]
		else:
			_end_line()
	if _line == null:
		_line = Line.new()
		_line.ink = hits[0].ink
		_line.size = em
		_line.along = along
		_line.count = count
	_line.end = t * Vector2(long, 0)
	for h in hits:
		if h.row == null:
			h.row = _line
			_line.hits.append(h)
		elif h.row != _line:
			h.row.hits.erase(h)       # stands for texts at several places, on the same ground


var _marked := {}          # fills with only a part of a text on them

func _end_line() -> void:
	if _line != null and _line.count.size() > 1:
		var id := _winner(_line.count)
		if _line.ink.c.get_luminance() < 0.4 and _line.ink.pat == "":
			# One text on several grounds: in the dark they all have to be dark, or a part of it is lost.
			var all := 0
			for k: int in _line.count:
				all += _line.count[k]
			for k: int in _line.count:
				if k > 0 and _line.count[k] * 100 >= all * 12 and _line.count[k] < all and _from[k].get_luminance() > 0.45:
					_marked[k] = true
		for h in _line.hits:
			h.under = id
			h.one = _sure
	_line = null


# Whether two texts say the same, however their letters are spaced. Without this a green number in a line is taken for the
# rim of the black words after it, and vanishes: before anything is painted nobody follows how far a line has come.
static func _same_letters(a: String, b: String) -> bool:
	if a == b:
		return true
	var said := PackedStringArray()
	for t: String in [a, b]:
		var all := ""
		for m in PDFImporter._get_rx("(?s)\\(((?:[^()\\\\]++|\\\\.|(\\((?1)*+\\)))*+)\\)|<([0-9A-Fa-f\\s]*+)>").search_all(t):
			all += m.get_string(1) + m.get_string(3)
		said.append(all)
	return said[0] != "" and said[0] == said[1]


# Is it the letters one reads and not their rim? They are further from the ground, or on the other side of it.
func _is_rim(rim: Color, letters: Color, under: int) -> bool:
	var g := _from[under].get_luminance()
	var a := rim.get_luminance() - g
	var b := letters.get_luminance() - g
	return absf(a) < absf(b) - 0.2 or a * b < 0.0 and absf(b) > 0.2 and absf(a) > 0.02


# How wide a text is
func _wide(st: State, show: String, list: bool) -> float:
	var sum := Vector2.ZERO           # width in thousandths, letters
	var back := 0.0
	if list:
		for m in PDFImporter._get_rx("(?s)(\\((?:[^()\\\\]++|\\\\.|(?1))*+\\)|<[0-9A-Fa-f\\s]*+>)|[-+.\\d]+").search_all(show):
			if m.get_string(1) != "":
				sum += _letters(st.font, m.get_string(1))
			else:
				back += m.get_string().to_float()
	else:
		sum = _letters(st.font, show)
	return ((sum.x - back) / 1000.0 * st.size + sum.y * st.gap) * st.stretch


func _letters(f: Widths, t: String) -> Vector2:
	if f == null or t.length() > 400:
		var n := (t.length() - 2) * (0.25 if t.begins_with("<") else 1.0)
		return Vector2(n * 500.0, n)
	var b := PdfColors.bytes(t)
	var sum := 0.0
	if f.two:
		for i in range(0, b.size() - 1, 2):
			sum += f.some.get(b[i] << 8 | b[i + 1], f.other)
		return Vector2(sum, b.size() / 2)
	for c in b:
		sum += f.list[c - f.first] if c >= f.first and c - f.first < f.list.size() else f.other
	return Vector2(sum, b.size())


func _widths(t: String) -> Widths:
	var key := "W" + t
	if _doc.made.has(key):
		return _doc.made[key]
	var f := Widths.new()
	_doc.made[key] = f
	var d := PdfColors.dict(get_text(t))
	match d.get("Subtype", ""):
		"/Type0":
			f.two = true
			f.other = 1000.0
			var below := PdfColors.split(get_text(d.get("DescendantFonts", "[]")))
			var c := PdfColors.dict(get_text(below[0])) if not below.is_empty() else {}
			f.other = float(get_text(c.get("DW", "1000")))
			var l := PdfColors.split(get_text(c.get("W", "[]")))
			var i := 0
			while i + 1 < l.size() and f.some.size() < 20000:
				var a := int(l[i])
				var next := get_text(l[i + 1]).strip_edges()
				if next.begins_with("["):
					for v in PdfColors.numbers(next):
						f.some[a] = v
						a += 1
					i += 2
				elif i + 2 < l.size():
					var v := float(l[i + 2])
					for k in range(a, mini(int(next), a + 5000) + 1):
						f.some[k] = v
					i += 3
				else:
					break
		"/Type3":
			var by := PdfColors.matrix(PdfColors.numbers(get_text(d.get("FontMatrix", "[0.001 0 0 0.001 0 0]")))).x.x * 1000.0
			f.first = int(get_text(d.get("FirstChar", "0")))
			for v in PdfColors.numbers(get_text(d.get("Widths", "[]"))):
				f.list.append(v * by)
		_:
			f.first = int(get_text(d.get("FirstChar", "0")))
			f.list = PdfColors.numbers(get_text(d.get("Widths", "[]")))
	return f


# Fonts whose letters are drawings with colors of their own
func _font(w: Walk, m: RegExMatch, name_: String) -> bool:
	var t: String = _names(w.res, "Font").get(name_, "")
	if t == "" or w.sign:
		return true
	w.st.font = _widths(t)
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
	# A drawing one can see through: with a few things in it, each of them gets see-through instead. Then it's clear what lies
	# behind the text on it.
	var through := 1.0
	if own and st.a < 0.98 and st.mode == "Normal" and not st.mask:
		var text: Variant = _unpack(id)
		if text != null and text.size() < 4000 and not d.get("Resources", "").contains("/XObject"):
			through = maxf(st.a, 0.001)
	var key := [id, through, st.f.c, st.s.c, st.f.pat, st.s.pat, 1.0 if own else st.a, 1.0 if own else st.sa, "" if own else st.mode, st.mask, under, roundi(_scale(at) * 50.0), st.by_text]
	var one := _sure or minf(clip.size.x, clip.size.y) < 4.0
	# Without a group each thing in it mixes for itself. PDFium would mix all of it once more, and a marker would be gone.
	var ready := [st.mode if own else "Normal", st.a if through == 1.0 else 1.0, st.sa if through == 1.0 else 1.0, under]
	w.todo.append([READY, m.get_start(), m.get_start(), ready])
	if one and _forms.has(key):
		var was: Walk = _forms[key]
		if not was.painted or maxf(clip.size.x, clip.size.y) < 6.0:
			w.todo.append([SWAP, m.get_start(), m.get_end(), ["form", was]])
			return true
	var raw: Variant = _unpack(id)
	if raw == null:
		return _no("drawing packed") if _doc.data.has(id) else true      # without data there is nothing to see
	g = st.copy()
	g.at = at
	g.clip = clip
	if own:
		g.through = through
		g.a = through
		g.sa = through
		g.mode = "Normal"
		g.mask = false
		g.veiled = st.veiled or st.mask
	var o := Walk.new()
	o.raw = raw
	o.form = d
	o.deep = w.deep + 1
	o.map = w.map
	o.st = g
	o.sign = w.sign
	o.a0 = g.a if not own else 1.0
	o.sa0 = g.sa if not own else 1.0
	o.mode0 = "Normal"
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
		if not _judge(some, {id: d}, {id: true} if s.box.intersection(st.clip).get_area() > w.map.size.x * w.map.size.y * 0.55 else {}):
			_no("pictures")
			return
	var known: Dictionary = _doc.pics[id]
	if _tiles.has(id):
		known = _tiles[id]       # one of the pieces of a picture
	if known["photo"] and not _doc.look.get("photos", true):
		known = known.duplicate()
		known["photo"] = false
		known["whole"] = true
	if known.has("light") and s.box.get_area() > w.map.size.x * w.map.size.y * 0.1:
		_no("paper under uneven light")      # the shader knows how to do that
	if not known.get("whole", false) and (d.has("Mask") or d.has("SMask") and _own_mask(d) == null):
		# It has a mask that can't be joined with another one: all or nothing
		known = known.duplicate()
		known["photo"] = float(known.get("turn", 0.0)) <= 0.5
		known["whole"] = true
	var photo: bool = known["photo"]
	var how := ""
	if not photo or not known["whole"]:
		how = _turnable(d)
	if not _tiles.has(id) and known.get("smooth", false) and not known.has("shade") and how == "" and not PdfColors.is_ref(d.get("Mask", "")) and (_seen(d).is_empty() or _seen(d).count(1) > SEEN * SEEN / 2):
		# Many programs turn gradients into pictures. A light one behind everything has to get dark. The others are balls and
		# buttons and stay.
		var mean := _mean(known)
		# So does one that is all white, however small: a card with soft edges.
		photo = not (mean.get_luminance() > 0.6 and (s.box.intersection(st.clip).get_area() > w.map.size.x * w.map.size.y * 0.2 or _paper_part(known) > 0.9))
		known = known.duplicate()
		known["photo"] = photo
		known["whole"] = true
		known["how"] = 0 if photo else 4
	if photo and how != "":
		known = known.duplicate()
		known["whole"] = true      # can't be divided
		how = ""
	if known.has("gain") and _from[under].get_luminance() < 0.96:
		# On a gray page, gray paper doesn't get white.
		known = known.duplicate()
		known.erase("gain")
	var ground := _from[under]
	if not photo and not known.has("gain") and _paper_part(known) > 0.3 and ground.get_luminance() > 0.8 and ground.get_luminance() < 0.995 and _spread(ground) < 0.12:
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
	# A picture that is dimmed lets a little of what is under it through: words that were covered would come out.
	var hides := -1
	if photo and st.a > 0.995 and st.mode == "Normal" and not st.mask and not d.has("SMask") and not d.has("Mask"):
		for p in _spots:
			if s.box.has_point(p):
				hides = under
				break
	w.todo.append([SWAP, from, m.get_end(), ["picture", id, d, name_, photo, known, st.a, hides]])


static func _mean(known: Dictionary) -> Color:
	var small: PackedByteArray = known.get("small", PackedByteArray())
	var sum := Vector3.ZERO
	for i in range(0, small.size(), 3):
		sum += Vector3(small[i], small[i + 1], small[i + 2])
	sum /= maxf(1.0, small.size() / 3.0) * 255.0
	return Color(sum.x, sum.y, sum.z)


# How much of a picture is white paper. 0 to 1
static func _paper_part(known: Dictionary) -> float:
	var small: PackedByteArray = known.get("small", PackedByteArray())
	var n := 0
	for i in range(0, small.size(), 3):
		var least := mini(small[i], mini(small[i + 1], small[i + 2]))
		if least > 238 and maxi(small[i], maxi(small[i + 1], small[i + 2])) - least < 10:
			n += 1
	return n * 3.0 / maxi(1, small.size())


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
		if mw > 0 and mh > 0 and bits > 0 and bits <= 8 and data.size() >= row * mh:
			var other := d.has("SMask") == PdfColors.clean(get_text(md.get("Decode", ""))).replace(" ", "").begins_with("[1")
			for y in SEEN:
				for x in SEEN:
					var v := _bits(data, (row * int((y + 0.5) * mh / SEEN)) * 8 + int((x + 0.5) * mw / SEEN) * bits, bits) * 2 >= (1 << bits) - 1
					seen.append(1 if v != other else 0)
		_doc.made["see" + with] = seen
	return _doc.made["see" + with]


# Puts a picture on the map, with its colors in rough steps.
func _fill_picture(w: Walk, s: Shape, d: Dictionary, known: Dictionary, photo: bool) -> void:
	var how: int = known.get("how", 0)
	var small: PackedByteArray = known.get("small", PackedByteArray())
	var veil: PackedByteArray = known.get("veil", PackedByteArray())
	var seen := _seen(d) if veil.is_empty() else PackedByteArray()
	if _hidden > 0:
		return
	if small.is_empty() and not seen.is_empty():
		_blind = true
		return
	if small.is_empty():
		_fill(w, s, false, _new_fill(Color.GRAY, _dimmed(Color.GRAY, known.get("dim", 1.0))) if photo else _new_fill(Color.WHITE, _paper()))
		return
	var cols: int = known["cols"]
	var rows: int = known["rows"]
	var gain: Color = known.get("gain", Color.WHITE)
	var marks: PackedByteArray = known.get("marks", PackedByteArray())
	var mixed: bool = photo and not known.get("whole", false) and not marks.is_empty()
	var n := clampi(int(maxf(s.box.size.x, s.box.size.y) / 4.0), 1, SEEN)
	var ids := {}
	var at := w.st.at
	var there := {}
	var fades := w.st.mask or w.st.veiled
	if (not veil.is_empty() or w.st.a < 0.99 or fades) and not w.map.plain:
		# What shines through, before anything of it is painted
		for y in n:
			for x in n:
				there[y * n + x] = maxi(0, w.map.at(at * Vector2((x + 0.5) / n, (n - y - 0.5) / n)))
	for y in n:
		var from := 0
		var was := -1
		for x in n + 1:
			var id := -1
			if x < n and (seen.is_empty() or seen[int((y + 0.5) * SEEN / n) * SEEN + int((x + 0.5) * SEEN / n)] == 1):
				var i := int((y + 0.5) * rows / n) * cols + int((x + 0.5) * cols / n)
				var stays := photo
				if mixed:
					var mw: int = known["w"]
					var mh: int = known["h"]
					stays = marks[int((y + 0.5) * mh / n) * mw + int((x + 0.5) * mw / n)] == PictureJudge.PHOTO
				var c := Color8(small[i * 3], small[i * 3 + 1], small[i * 3 + 2])
				var own := 1.0 if veil.is_empty() else veil[i] / 255.0
				if own < 0.08:
					own = 0.0
				elif own < 0.99:
					c = Color((c.r - 1.0 + own) / own, (c.g - 1.0 + own) / own, (c.b - 1.0 + own) / own).clamp()
				own = snappedf(own * w.st.a, 0.05)
				if not stays:
					c = Color(c.r * gain.r, c.g * gain.g, c.b * gain.b).clamp()
				c = Color(snappedf(c.r, 0.1), snappedf(c.g, 0.1), snappedf(c.b, 0.1))
				var behind: int = there.get(y * n + x, w.map.ground) if own < 0.99 or fades and stays else -1
				var key := [c, stays, own, behind]
				if own > 0.0 and not ids.has(key):
					var to := _dimmed(c, known.get("dim", 1.0)) if stays else (_paper() if c == Color.WHITE else _look_up(_table(how), c))
					if own < 0.99:
						var nid := _new_fill(_from[behind].lerp(c, own), to, 1 if stays and own > 0.7 else 0)
						ids[key] = nid
						if nid > 0:
							_mixed[nid] = [behind, to, own]
							if _faded.has(behind):
								_faded[nid] = _faded[behind]
					else:
						var nid := _new_fill(c, to, 1 if stays else 0)
						ids[key] = nid
						if nid > 0 and behind >= 0:
							_faded[nid] = behind
				id = ids.get(key, -1)
			if id != was:
				if was > 0:
					var part := Shape.new()
					var a := Vector2(from, n - y - 1) / n
					var b := Vector2(x, n - y) / n
					part.polys.append(PackedVector2Array([at * a, at * Vector2(b.x, a.y), at * b, at * Vector2(a.x, b.y)]))
					_fill(w, _boxed(part), false, was)
				was = id
				from = x


func _dimmed(c: Color, more := 1.0) -> Color:
	var k := float(_doc.look.get("photo_light", 0.9)) * more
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
	if space == null or space.kind == PdfColors.PATTERN:
		return true
	_fill(w, s, false, _new_fill(Color.WHITE, _paper()))
	if _has_list(all, space):
		w.todo.append([SWAP, m.get_start(7), m.get_end(7), ["inside", d, all, space]])
		return true
	# It becomes a picture of its own.
	var filters := {"/AHx": "/ASCIIHexDecode", "/A85": "/ASCII85Decode", "/LZW": "/LZWDecode", "/Fl": "/FlateDecode", "/RL": "/RunLengthDecode", "/CCF": "/CCITTFaxDecode", "/DCT": "/DCTDecode"}
	var f := str(all["Filter"])
	var names_ := PackedStringArray()
	for k in PdfColors.split(f) if f.begins_with("[") else PackedStringArray([f]):
		names_.append(filters.get(k, k))
	all["Filter"] = "[%s]" % " ".join(names_)
	all["Width"] = d.get("W", d.get("Width", "1"))
	all["Height"] = d.get("H", d.get("Height", "1"))
	all["Type"] = "/XObject"
	all["Subtype"] = "/Image"
	if _names(w.res, "ColorSpace").has(t.substr(1)):
		all["ColorSpace"] = _names(w.res, "ColorSpace")[t.substr(1)]
	if d.has("DP") or d.has("DecodeParms"):
		all["DecodeParms"] = d.get("DP", d.get("DecodeParms", ""))
	if f == "":
		all.erase("Filter")
	w.todo.append([SWAP, m.get_start(), m.get_end(), ["inside too", all, w.raw.slice(m.get_end(7) + 4, m.get_end() - 2)]])
	return true


# Why the colors of a picture can't be changed. Empty when they can
func _turnable(d: Dictionary, space: Space = null) -> String:
	if get_text(d.get("Filter", "")).contains("JPX"):
		return ""
	if space == null:
		space = _space(d.get("ColorSpace", ""), Res.new())
	if space == null or space.kind == PdfColors.PATTERN:
		return "space"
	return ""


# Is it enough to change the list of its colors? Otherwise every point has to be changed.
func _has_list(d: Dictionary, space: Space) -> bool:
	var f := get_text(d.get("Filter", ""))
	return space != null and space.n == 1 and space.kind != PdfColors.LAB and not f.contains("DCT") and not f.contains("JPX") and int(get_text(d.get("BitsPerComponent", "8"))) <= 8 and not (space.kind == PdfColors.INDEXED and space.table.is_empty())


# A picture that is nothing but one color: [color, whether it is a soft shadow, whether it is made of letters or lines]. Empty: it isn't
func _one_color(id: int, d: Dictionary) -> Array:
	var key := "1c%d" % id
	if _doc.made.has(key):
		return _doc.made[key]
	_doc.made[key] = []
	var f := get_text(d.get("Filter", ""))
	var many := int(get_text(d.get("Width", "1"))) * int(get_text(d.get("Height", "1")))
	var bits := int(get_text(d.get("BitsPerComponent", "8")))
	if f.contains("DCT") or f.contains("JPX") or f.contains("CCITT") or f.contains("JBIG2") or many > 3_000_000 or many < 1 or bits != 8 and many > 400:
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
		var w := int(get_text(d.get("Width", "1")))
		var row := (w * space.n * bits + 7) / 8 * 8
		if bits > 16 or row / 8 * (many / w) > data.size():
			return []
		for i in many:
			for k in space.n:
				var x := _bits(data, i / w * row + (i % w * space.n + k) * bits, bits)
				if i == 0:
					v.append(float(x) if space.kind == PdfColors.INDEXED else x / float((1 << bits) - 1))
				elif not is_equal_approx(v[k], float(x) if space.kind == PdfColors.INDEXED else x / float((1 << bits) - 1)):
					return []
	var dec := PdfColors.numbers(get_text(d.get("Decode", "")))
	if dec.size() == space.n * 2 and space.kind != PdfColors.INDEXED:
		for k in space.n:
			v[k] = lerpf(dec[k * 2], dec[k * 2 + 1], v[k])
	var c := PdfColors.rgb(space, v)
	var soft := false
	var signs := false
	if PdfColors.is_ref(d.get("SMask", d.get("Mask", ""))):
		# Mostly half clear: a shadow. With sharp edges: letters or a drawing
		var from: String = d.get("SMask", d.get("Mask", ""))
		var md := PdfColors.dict(get_text(from))
		var f2 := get_text(md.get("Filter", ""))
		var mask := unpacked(from) if not f2.contains("DCT") and not f2.contains("JPX") and not f2.contains("CCITT") and not f2.contains("JBIG2") else PackedByteArray()
		if not mask.is_empty():
			var none := mask.count(0)
			if get_text(md.get("ImageMask", "")) == "true" or get_text(md.get("BitsPerComponent", "8")) != "8":
				signs = mini(none, mask.size() - mask.count(255)) > mask.size() * 0.2
			else:
				signs = none > mask.size() * 0.3 and _has_edges(mask, int(get_text(md.get("Width", "1"))))
				soft = c.get_luminance() < 0.4 and _spread(c) < 0.15 and mask.count(255) < (mask.size() - none) * 0.45 and not signs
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
		if got == null or not got.has("turn"):
			if _one_color(id, ids[id]).is_empty():
				fresh.append(id)
	var laid := _lay_out(page)
	if fresh.is_empty():
		_find_tiles()
		return true
	var wide := {}
	for p: Array in laid:
		if ((p[1] as Transform2D) * Rect2(0, 0, 1, 1)).intersection(p[2]).get_area() > 0.55:
			wide[p[0]] = true
		var side: Vector2 = (p[1] as Transform2D).x
		if absf(side.y) > absf(side.x) * 4.0:
			_lying[p[0]] = side.y > 0.0
	var many := 0
	while not fresh.is_empty():
		if _late():
			return false
		# With that many of them, a quick look has to be enough for the rest.
		many += fresh.slice(0, 10).filter(func(id: int) -> bool: return not _coarse.has(id)).size()
		if not _judge(fresh.slice(0, 10), ids, wide, many > 40):
			return _no("pictures")
		fresh = fresh.slice(10)
	var all := PdfLook.recall_pictures(_doc.path)
	all.merge(_doc.pics, true)
	PdfLook.remember_pictures(_doc.path, all)
	_find_tiles()
	return true


var _tiles := {}                     # picture that is a piece of a larger one: what to do with it, like in _doc.pics


var _laid := {}                      # the pictures of the page: "ids", "at": where, "how", "root": the same for those that belong together
var _covers := {}                    # those that fill the page
var _coarse := {}                    # those that needn't be looked at closely


# Where the pictures of the page are, and which ones are laid edge to edge
func _lay_out(page: int) -> Array:
	var there := PdfLook.placed({"ctx": _doc.ctx, "pages": _doc.order}, page) if _doc.cipher == "" and _doc.file.get_path() == _doc.path else _placed()
	var ids: Array[int] = []
	var at: Array[Rect2] = []
	var how: Array[Transform2D] = []
	for p: Array in there.get("pics", []):
		var t: Transform2D = p[1]
		if absf(t.x.y) + absf(t.y.x) < 0.001 * (absf(t.x.x) + absf(t.y.y)) and ids.size() < 400:
			ids.append(int(p[0]))
			at.append(t * Rect2(0, 0, 1, 1))
			how.append(t)
	var root := range(ids.size())
	for i in ids.size():
		for k in i:
			var a := at[i]
			var b := at[k]
			var near := maxf(minf(a.size.x, a.size.y) * 0.02, 0.0012)
			var beside := absf(a.position.y - b.position.y) < near and absf(a.size.y - b.size.y) < near and (_joins(a.end.x - b.position.x, near) or _joins(b.end.x - a.position.x, near))
			var above := absf(a.position.x - b.position.x) < near and absf(a.size.x - b.size.x) < near and (_joins(a.end.y - b.position.y, near) or _joins(b.end.y - a.position.y, near))
			if not beside and not above and ids.size() > 40 and absf(a.size.x - b.size.x) < near and absf(a.size.y - b.size.y) < near:
				# Many small ones of the same size in rows: one figure
				var way := (a.position - b.position).abs()
				beside = way.y < near and way.x < a.size.x * 1.25 or way.x < near and way.y < a.size.y * 1.25
			if beside or above:
				var from: int = root[i]
				var to: int = root[k]
				for j in ids.size():
					if root[j] == from:
						root[j] = to
	_laid = {"ids": ids, "at": at, "how": how, "root": root, "size": there.get("size", Vector2.ONE)}
	var big := {}
	var alone := {}
	for i in ids.size():
		if at[i].get_area() > 0.002:
			big[ids[i]] = true
		if at[i].get_area() > 0.8:
			_covers[ids[i]] = true
		if root.count(root[i]) == 1:
			alone[ids[i]] = true
	for id in ids:
		if not big.has(id) and ids.size() > 12 or not alone.has(id):
			_coarse[id] = true
	return there.get("pics", [])


# Strips may overlap a little, but there is no gap between them.
static func _joins(over: float, near: float) -> bool:
	return over > -minf(near, 0.004) and over < near * 3.0


# The same for files that are locked: only what the page itself draws
func _placed() -> Dictionary:
	var walk: Walk = _all[0]
	var names := _names(walk.res, "XObject")
	var t: Transform2D = walk.st.at
	var back: Array[Transform2D] = []
	var out := []
	var sheet := Rect2(0, 0, 1, 1)
	for m in PDFImporter._get_rx("(?<![^\\s])(?:(q)|(Q)|((?:[-+.\\d]+\\s+){6})cm|/([^\\s/\\[\\]<>()]+)\\s+Do)(?![^\\s])").search_all(_latin(walk.raw)):
		if m.get_start(1) >= 0:
			back.append(t)
		elif m.get_start(2) >= 0:
			t = back.pop_back() if not back.is_empty() else t
		elif m.get_start(3) >= 0:
			t = t * PdfColors.matrix(PdfColors.numbers(m.get_string(3)))
		else:
			var ref: String = names.get(m.get_string(4), "")
			if PdfColors.is_ref(ref) and get_text(PdfColors.dict(get_text(PdfColors.ref(ref))).get("Subtype", "")).ends_with("Image"):
				var on: Transform2D = _to_page * t
				if (on * sheet).intersects(sheet):
					out.append([PdfColors.ref(ref), on, sheet])
	return {"pics": out, "size": _box.size if absf(_to_page.x.x) > absf(_to_page.x.y) else Vector2(_box.size.y, _box.size.x)}


# Pictures that are laid edge to edge are one picture in pieces: a map, a scan in strips. All of it is looked at as one.
func _find_tiles() -> void:
	if not _doc.look.get("photos", true) or _laid.is_empty():
		return
	var ids: Array[int] = _laid["ids"]
	var at: Array[Rect2] = _laid["at"]
	var how: Array[Transform2D] = _laid["how"]
	var root: Array = _laid["root"]
	var size: Vector2 = _laid["size"]
	_find_layers(ids, at, how, size)
	var groups := {}
	for i in ids.size():
		groups.get_or_add(root[i], []).append(i)
	for g: Array in groups.values():
		if g.size() < 2:
			continue
		var all := at[g[0]]
		var key := []
		for i: int in g:
			all = all.merge(at[i])
			key.append([ids[i], at[i]])
		var name_ := "tiles%d" % hash(key)
		if not _doc.pics.has(name_):
			_doc.pics[name_] = _judge_tiles(g, ids, how, all, size)
		var plan: Dictionary = _doc.pics[name_]
		if plan.is_empty() or g.any(func(i: int) -> bool: return _stacked.has(ids[i])):
			continue
		for i: int in g:
			var known: Dictionary = _doc.pics.get(ids[i], {})
			if known.get("small", PackedByteArray()).is_empty():
				continue
			known = {"turn": plan["turn"], "photo": plan["photo"], "whole": plan["whole"], "small": known["small"], "cols": known["cols"], "rows": known["rows"], "dim": plan.get("dim", 1.0)}
			if not plan["whole"]:
				var part := Rect2((at[i].position - all.position) / all.size, at[i].size / all.size)
				_cut_marks(plan, part, known)
				if _tiles.has(ids[i]) and _tiles[ids[i]].get("marks") != known.get("marks"):
					# The same one is used in several places.
					known["photo"] = plan["turn"] <= 0.5
					known["whole"] = true
					known.erase("marks")
			_tiles[ids[i]] = known
	# A piece laid on a drawing that is turned goes with it, unless it's clearly a photo.
	for i in ids.size():
		var below: Dictionary = _tiles.get(ids[i], _doc.pics.get(ids[i], {}))
		if below.get("photo", true) or not below.has("turn") or at[i].get_area() < 0.02:
			continue
		for k in range(i + 1, ids.size()):
			var known: Dictionary = _tiles.get(ids[k], _doc.pics.get(ids[k], {}))
			if known.get("photo", false) and float(known.get("turn", 0.0)) > 0.2 and at[i].intersection(at[k]).get_area() > at[k].get_area() * 0.8:
				known = known.duplicate()
				known["photo"] = false
				known["whole"] = true
				known.erase("marks")
				_tiles[ids[k]] = known
	if not _stacked.is_empty():
		# The other way of showing the page has to know it too.
		var all := PdfLook.recall_pictures(_doc.path)
		for id: int in _stacked:
			all[id] = _tiles[id]
		PdfLook.remember_pictures(_doc.path, all)


var _stacked := {}                   # picture that lies right on another one: true


# Scanners take a page apart: the paper with its photos, and letters with a mask on top. That is one picture: what is
# done with one layer is done with all of them.
func _find_layers(ids: Array[int], at: Array[Rect2], how: Array[Transform2D], page: Vector2) -> void:
	for i in ids.size():
		if at[i].get_area() < 0.02:
			continue
		var l: Array[int] = [ids[i]]
		var g := [i]
		for k in range(i + 1, ids.size()):
			if ids[k] != ids[i] and at[i].intersection(at[k]).get_area() > at[i].merge(at[k]).get_area() * 0.9:
				l.append(ids[k])
				g.append(k)
		if l.size() < 2 or _stacked.has(ids[i]):
			continue
		var name_ := "layers%d" % hash(l)
		if not _doc.pics.has(name_):
			_doc.pics[name_] = _judge_tiles(g, ids, how, at[i], page, true)
		var plan: Dictionary = _doc.pics[name_]
		if plan.is_empty():
			continue
		var stays: bool = plan["photo"] and not (plan.has("marks") and float(plan["turn"]) > 0.5)
		for id in l:
			var known: Dictionary = _doc.pics.get(id, {})
			if known.is_empty():
				continue
			known = known.duplicate()
			known["photo"] = stays
			known["whole"] = true
			known["dim"] = plan.get("dim", 1.0)
			known.erase("marks")
			if id == ids[i] and plan.has("marks") and float(plan["turn"]) > 0.5:
				# The dark table around the page: it's in the lowest layer.
				known["marks"] = plan["marks"]
				known["w"] = plan["w"]
				known["h"] = plan["h"]
				known["whole"] = false
				known["photo"] = true
			_tiles[id] = known
			_stacked[id] = true


func _judge_tiles(g: Array, ids: Array[int], how: Array[Transform2D], all: Rect2, page: Vector2, solid := false) -> Dictionary:
	var k := 160.0 / maxf(all.size.x * page.x, all.size.y * page.y)
	var size := (all.size * page * k).max(Vector2.ONE)
	var scale := Vector2(size.x / all.size.x, size.y / all.size.y)
	var draw := ""
	var names := ""
	for i: int in g:
		var t := how[i]
		names += "/P%d %d 0 R" % [i, ids[i]]
		draw += "q %.5f 0 0 %.5f %.5f %.5f cm /P%d Do Q\n" % [t.x.x * scale.x, -t.y.y * scale.y, (t.origin.x - all.position.x) * scale.x, size.y - (t.origin.y - all.position.y) * scale.y, i]
	var img := _draw_once("/MediaBox[0 0 %.4f %.4f]/Resources<</XObject<<%s>>>>/Contents %d 0 R" % [size.x, size.y, names, _put_once({}, draw.to_ascii_buffer())], 3.0, 4800.0)
	if img == null or img.get_width() < 6 or img.get_height() < 6:
		return {}
	img.convert(Image.FORMAT_RGB8)
	var plan := PictureJudge.plan(img, solid)
	if all.get_area() > 0.55:
		_is_sheet(plan, img, _written)
		if all.get_area() > 0.8:
			_is_cover(plan)
	_dim(plan, img)
	return plan


# Light pictures that stay, though it was no clear case: maps, colored drawings. Less light, so that they don't glare.
static func _dim(known: Dictionary, img: Image) -> void:
	if not known["photo"] or not known["whole"]:
		return
	var small := img.get_region(Rect2i(Vector2i.ZERO, img.get_size()))
	small.convert(Image.FORMAT_L8)
	small.resize(16, 16, Image.INTERPOLATE_TRILINEAR)
	var light := 0
	for v in small.get_data():
		light += v
	light /= 256
	if light > 205 or light > 150 and float(known["turn"]) > 0.15:
		known["dim"] = 0.8


# Whether things in a picture can't be told apart any more once it is dark: letters of a logo on a color of their own
func _loses(img: Image) -> bool:
	const N := 56
	var w := img.get_width()
	var h := img.get_height()
	var was := PackedColorArray()
	var now := PackedColorArray()
	var t := _table(0)
	for y in N:
		for x in N:
			var c := img.get_pixel((x * 2 + 1) * w / (N * 2), (y * 2 + 1) * h / (N * 2))
			was.append(c)
			now.append(_look_up(t, c))
	var strong := 0
	var lost := 0
	for y in N - 1:
		for x in N - 1:
			var i := y * N + x
			for k: int in [i + 1, i + N]:
				var a := absf(was[i].get_luminance() - was[k].get_luminance())
				if a < 0.25:
					continue
				strong += 1
				if absf(sqrt(now[i].get_luminance()) - sqrt(now[k].get_luminance())) < 0.13:
					lost += 1
	return strong > 20 and lost * 3 > strong


var _written := false                # is there a lot of text on the page?


# A picture that fills the page and is nearly all light is paper, even with nothing on it: it has to be a clear case to stay.
static func _is_sheet(plan: Dictionary, img: Image, written: bool) -> void:
	if float(plan["turn"]) > 0.5 or float(plan["turn"]) < 0.02:
		return
	var d := img.get_data()
	var light := 0
	var all := 0
	for i in range(0, d.size() - 2, 3 * maxi(1, d.size() / 12000)):
		all += 1
		if mini(d[i], mini(d[i + 1], d[i + 2])) > 128 and (d[i] * 54 + d[i + 1] * 183 + d[i + 2] * 19) >> 8 > 185:
			light += 1
	if light > all * (0.55 if written or float(plan["turn"]) > 0.3 else 0.8):
		plan["turn"] = 0.51
		plan["photo"] = false
		plan["whole"] = true
		plan.erase("marks")


# The cover of a magazine is one picture, with the words on it.
static func _is_cover(plan: Dictionary) -> void:
	if plan["photo"] and not plan["whole"] and float(plan["turn"]) <= 0.5 and plan.get("words", false):
		plan["whole"] = true
		plan.erase("marks")


# A part of what was found out about a picture
static func _cut_marks(plan: Dictionary, part: Rect2, known: Dictionary) -> void:
	var w: int = plan["w"]
	var h: int = plan["h"]
	var from := Vector2i((part.position * Vector2(w, h) + Vector2(0.5, 0.5)).floor()).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
	var to := Vector2i((part.end * Vector2(w, h) + Vector2(0.5, 0.5)).floor()).clamp(from + Vector2i.ONE, Vector2i(w, h))
	var out := PackedByteArray()
	for y in range(from.y, to.y):
		out.append_array((plan["marks"] as PackedByteArray).slice(y * w + from.x, y * w + to.x))
	known["photo"] = out.has(PictureJudge.PHOTO) or out.has(PictureJudge.RIM) or out.has(PictureJudge.SHADE)
	known["whole"] = out.count(PictureJudge.PHOTO) == out.size() or not known["photo"]
	if not known["whole"]:
		known["marks"] = out
		known["w"] = to.x - from.x
		known["h"] = to.y - from.y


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
func _judge(ids: Array[int], dicts: Dictionary, wide: Dictionary, quick := false) -> bool:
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
			names += "/B%d %d 0 R" % [i, _put_once(black, PackedByteArray([0, 0, 0]))]
			draw += "q %.4f 0 0 %.4f %.4f %.4f cm /B%d Do Q\n" % [pt.x, pt.y, CELL, i * CELL, i]
	var img := _draw_once("/MediaBox[0 0 %.4f %.4f]/Resources<</XObject<<%s>>>>/Contents %d 0 R" % [CELL * 2.0, CELL * ids.size(), names, _put_once({}, draw.to_ascii_buffer())], 3.0, 4800.0)
	if img == null:
		return false
	var s := Vector2(img.get_size()) / Vector2(CELL * 2.0, CELL * ids.size())
	for i in ids.size():
		var pt: Vector2 = spots[ids[i]][0]
		var y := (ids.size() - i) * CELL - pt.y
		var r := Rect2i(Vector2i((Vector2(0, y) * s).ceil()), Vector2i((pt * s).floor())).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if r.size.x < 6 or r.size.y < 6 or spots[ids[i]][2]:
			_doc.pics[ids[i]] = {"turn": 1.0, "photo": false, "whole": true, "small": PackedByteArray()}
			continue
		var black: Image = null
		if spots[ids[i]][1]:
			black = img.get_region(Rect2i(r.position + Vector2i(roundi(CELL * s.x), 0), r.size))
		var small := img.get_region(r)
		small.convert(Image.FORMAT_RGB8)
		# The net has seen them with a dark or a white page behind them, as they are laid there.
		var known := {}
		if quick or _coarse.has(ids[i]):
			# Small pictures by the hundred: photos or signs. Or pieces of a larger one, which is looked at later.
			var few := small.get_region(Rect2i(Vector2i.ZERO, small.get_size()))
			few.resize(16, 16, Image.INTERPOLATE_TRILINEAR)
			var stays := _paper_part({"small": few.get_data()}) < 0.4
			known = {"turn": 0.3 if stays else 0.7, "photo": stays, "whole": true}
		else:
			known = PictureJudge.plan(small) if not _lying.has(ids[i]) else _plan_lying(small, _lying[ids[i]])
			if known["whole"] and not known["photo"] and _loses(small):
				known = PictureJudge.plan(small, false, true)
		if wide.has(ids[i]):
			_is_sheet(known, small, _written)
			if _covers.has(ids[i]):
				_is_cover(known)
		if not quick and not _coarse.has(ids[i]):
			_dim(known, small)
		known["smooth"] = _is_smooth(small)
		if not known["photo"] and not quick:
			# Gray or yellow paper, or paper under uneven light
			var paper := PdfLook.judge(img.get_region(r), black, wide.has(ids[i]))
			for k: String in ["gain", "light"]:
				if paper.has(k):
					known[k] = paper[k]
		# How it looks from far away, to know what is behind a text on it
		var cols := 16 if known["whole"] else 32
		var rows := cols
		small.convert(Image.FORMAT_RGB8)
		small.resize(cols * 4, rows * 4, Image.INTERPOLATE_BILINEAR)
		small.resize(cols, rows, Image.INTERPOLATE_TRILINEAR)
		known["small"] = small.get_data()
		known["cols"] = cols
		known["rows"] = rows
		if black != null:
			var veil := _veil(black, cols, rows)
			if not veil.is_empty():
				known["veil"] = veil
		_doc.pics[ids[i]] = known
	return true


# Pictures that are laid on the page turned by 90 degrees are looked at like that too.
var _lying := {}                     # which ones: true when turned clockwise


static func _plan_lying(img: Image, clockwise: bool) -> Dictionary:
	var up: Image = img.duplicate()
	up.rotate_90(CLOCKWISE if clockwise else COUNTERCLOCKWISE)
	var plan := PictureJudge.plan(up)
	if plan["whole"]:
		return plan
	var from: PackedByteArray = plan["marks"]
	var w: int = plan["h"]
	var h: int = plan["w"]
	var out := PackedByteArray()
	out.resize(w * h)
	for y in h:
		for x in w:
			out[y * w + x] = from[x * h + h - 1 - y] if clockwise else from[(w - 1 - x) * h + y]
	plan["marks"] = out
	plan["w"] = w
	plan["h"] = h
	return plan


# How strong a picture is that one can see through, cell by cell. Empty: it only has holes.
static func _veil(black: Image, cols: int, rows: int) -> PackedByteArray:
	var img := black.duplicate() as Image
	img.convert(Image.FORMAT_L8)
	var some := 0
	var half := 0
	var data := img.get_data()
	for i in range(0, data.size(), maxi(1, data.size() / 4000)):
		if data[i] < 235:
			some += 1
			if data[i] > 25:
				half += 1
	if half * 2 < some or some == 0:
		return PackedByteArray()
	img.resize(cols * 4, rows * 4, Image.INTERPOLATE_BILINEAR)
	img.resize(cols, rows, Image.INTERPOLATE_TRILINEAR)
	data = img.get_data()
	for i in data.size():
		data[i] = 255 - data[i]
	return data


# The color of a point of a drawing or a scan. how: 0: all of it is page, 1: a photo with white around it that belongs to
# the page, 2: the same with a soft shadow
func _point(c: Color, how: int, text: bool) -> Color:
	var white := Color.WHITE
	var paper := _paper()
	var page := _paint_color(c, TEXT if text else LINE, white, paper)
	# The light parts are areas: the ground of a picture has to match a box of the same color around it.
	page = page.lerp(_paint_color(c, AREA, white, paper, 1000.0), smoothstep(0.45, 0.8, c.get_luminance()) if how != 4 else 1.0)
	if how == 0 or how == 4:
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
const FINE := 64
const HALF := Color(0.0019, 0.0019, 0.0019, 0.0)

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
		if there is PackedColorArray and there.size() == (33 if how == -1 else KNOTS.size() ** 3):
			out = there
	var tones := _tones
	_tones = -100000        # the table itself has to be right
	if not out.is_empty():
		pass
	elif how == -1:
		for i in 33:
			var x := i / 32.0
			out.append(_point(Color(x, x, x), 0, true))
	else:
		for b in KNOTS:
			for g in KNOTS:
				for r in KNOTS:
					out.append(_point(Color(r, g, b), how, false))
	_tones = tones
	if not FileAccess.file_exists(place) and DirAccess.dir_exists_absolute(_dir()):
		var tmp := "%s/%d_%d.tab.tmp" % [_dir(), OS.get_process_id(), OS.get_thread_caller_id()]
		var f := FileAccess.open(tmp, FileAccess.WRITE)
		if f != null:
			f.store_var(out)
			var length := f.get_position()
			f.close()
			if FileAccess.get_size(tmp) != length or DirAccess.rename_absolute(tmp, place) != OK:
				DirAccess.remove_absolute(tmp)    # half a table would stay for good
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


# The table for all colors with even steps: 64 for red, green and blue. Each one as a point of a picture (RGBA8)
func _full_table(how: int, gain: Color) -> PackedInt32Array:
	var key := ["full", how, gain]
	if _doc.made.has(key):
		return _doc.made[key]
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
	for i in t.size():
		t[i] += HALF               # what follows cuts off instead of rounding
	var img := Image.create_from_data(FINE * FINE, FINE, false, Image.FORMAT_RGBAF, t.to_byte_array())
	img.convert(Image.FORMAT_RGBA8)
	var done := img.get_data().to_int32_array()
	_doc.made[key] = done
	return done


# Turns the points of a picture dark. Returns how many of them differ from the one before.
func _turn_points(img: Image, how: int, gain: Color) -> float:
	var table := _full_table(how, gain)
	img.convert(Image.FORMAT_RGBA8)
	var src := img.get_data().to_int32_array()
	var parts := clampi(mini(OS.get_processor_count() - 1, src.size() / 500000), 1, 4)
	var each := ceili(float(src.size()) / parts)
	var pieces: Array[PackedInt32Array] = []
	var counts := PackedInt32Array()
	counts.resize(parts)
	for i in parts:
		pieces.append(src.slice(i * each, mini((i + 1) * each, src.size())))
	var helpers: Array[Thread] = []
	for i in range(1, parts):
		var h := Thread.new()
		if h.start(_turn_some.bind(pieces, counts, i, table)) == OK:
			helpers.append(h)
		else:
			_turn_some(pieces, counts, i, table)
	_turn_some(pieces, counts, 0, table)
	for h in helpers:
		h.wait_to_finish()
	src.clear()
	var sum := 0
	for i in parts:
		src.append_array(pieces[i])
		sum += counts[i]
	img.set_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, src.to_byte_array())
	img.convert(Image.FORMAT_RGB8)
	return float(sum) / maxi(1, src.size())


func _turn_some(pieces: Array[PackedInt32Array], counts: PackedInt32Array, which: int, table: PackedInt32Array) -> void:
	var p := pieces[which]
	pieces[which] = PackedInt32Array()       # or it would be copied
	var last := 0
	var c := table[0]
	var n := 0
	var from := 0
	while from < p.size() and not _doc.gone:
		for i in range(from, mini(from + 65536, p.size())):
			var v := p[i]
			if v != last:
				last = v
				c = table[v >> 2 & 63 | v >> 4 & 4032 | v >> 6 & 258048]
				n += 1
			p[i] = c
		from += 65536
	pieces[which] = p
	counts[which] = n


# Does it say that it is made of light and color, like nearly all of them? Some hold their red, green and blue as they are.
static func _is_plain_jpg(b: PackedByteArray) -> bool:
	var i := 2
	while i + 16 < b.size() and b[i] == 0xff:
		var size := b[i + 2] << 8 | b[i + 3]
		if b[i + 1] == 0xe0:
			return true
		if b[i + 1] == 0xee and size >= 14:
			return b[i + 15] == 1
		if b[i + 1] == 0xda:
			return false
		i += size + 2
	return false


# The points of a picture as they look on a white page. Its masks are left out, if masked isn't set. null: it can't be drawn
func _points(d: Dictionary, raw: PackedByteArray, masked := false) -> Image:
	var w := int(get_text(d.get("Width", "1")))
	var h := int(get_text(d.get("Height", "1")))
	var f := PdfColors.clean(get_text(d.get("Filter", ""))).replace("[", "").replace("]", "").strip_edges()
	var space := _space(d.get("ColorSpace", ""), Res.new())
	var simple := not masked and space != null and space.kind == PdfColors.RGB and not d.has("Decode") and not str(d.get("Mask", "")).begins_with("[") and get_text(d.get("BitsPerComponent", "8")) == "8" and w * h <= LARGEST
	if simple and f == "/DCTDecode":
		var img := Image.new()
		if raw.size() > 20 and _is_plain_jpg(raw) and img.load_jpg_from_buffer(raw) == OK and img.get_size() == Vector2i(w, h) and img.get_format() == Image.FORMAT_RGB8:
			return img
	elif simple and f in ["/FlateDecode", ""] and not d.has("DecodeParms"):
		var data := PDFImporter.unpack(raw) if f != "" else raw
		if data.size() >= w * h * 3:
			data.resize(w * h * 3)
			return Image.create_from_data(w, h, false, Image.FORMAT_RGB8, data)
	if masked:
		return _drawn(d, raw)
	var alone := d.duplicate()
	alone.erase("SMask")
	if not str(alone.get("Mask", "")).begins_with("["):
		alone.erase("Mask")
	return _drawn(alone, raw)


# A mask for a picture with a color that is clear: drawn on white and on black, those points differ. 0: there is none
func _clear_points(d: Dictionary, raw: PackedByteArray) -> int:
	var a := _drawn(d, raw)
	var b := _drawn(d, raw, Color.BLACK)
	if a == null or b == null or a.get_width() * a.get_height() > 4_000_000:
		return 0
	a.convert(Image.FORMAT_L8)
	b.convert(Image.FORMAT_L8)
	var x := a.get_data()
	var y := b.get_data()
	for i in x.size():
		x[i] = 255 - maxi(0, x[i] - y[i])
	return _stream({"Type": "/XObject", "Subtype": "/Image", "Width": str(a.get_width()), "Height": str(a.get_height()), "ColorSpace": "/DeviceGray", "BitsPerComponent": "8"}, x)


# How many points in a picture differ from the one before. 0 to 1
static func _roughness(img: Image) -> float:
	var w := img.get_width()
	var h := img.get_height()
	var n := 0
	var all := 0
	for y in range(h / 60, h, maxi(1, h / 30)):
		var was := img.get_pixel(0, y)
		for x in range(1, mini(w, 2000)):
			var c := img.get_pixel(x, y)
			if _near(c, was) > 0.02:
				n += 1
			was = c
			all += 1
	return float(n) / maxi(1, all)


# Is there no edge at all in it? Many programs turn gradients into pictures.
static func _is_smooth(img: Image) -> bool:
	var w := img.get_width()
	var h := img.get_height()
	for y in range(h / 30, h, maxi(1, h / 14)):
		for x in range(2, w - 2, 2):
			if _near(img.get_pixel(x, y), img.get_pixel(x - 2, y)) > 0.07:
				return false
	return w > 8 and h > 8


# Packs a picture again. Everybody can read these two ways. d: gets changed to fit. noisy: more than drawings are
func _pack_points(d: Dictionary, img: Image, noisy: bool) -> PackedByteArray:
	for k: String in ["Decode", "DecodeParms", "Metadata", "StructParent", "Alternates", "OPI", "Intent", "SMaskInData", "DL"]:
		d.erase(k)
	if str(d.get("Mask", "")).begins_with("["):
		d.erase("Mask")
	d["Type"] = "/XObject"
	d["Subtype"] = "/Image"
	d["Width"] = str(img.get_width())
	d["Height"] = str(img.get_height())
	d["ColorSpace"] = "/DeviceRGB"
	d["BitsPerComponent"] = "8"
	if noisy and img.get_width() * img.get_height() > 300000:
		d["Filter"] = "/DCTDecode"
		return img.save_jpg_to_buffer(0.94)
	d["Filter"] = "/FlateDecode"
	return img.get_data().compress(FileAccess.COMPRESSION_DEFLATE)


# A color space that looks like another one turned dark. Returns how it is written.
# Only for spaces with one number for a color and up to 8 bits for it
func _dark_space(d: Dictionary, space: Space, how: int, gain: Color) -> String:
	var bits := int(get_text(d.get("BitsPerComponent", "8")))
	var f := get_text(d.get("Filter", ""))
	if f.contains("CCITT") or f.contains("JBIG2"):
		bits = 1
	gain = Color(snappedf(gain.r, 0.02), snappedf(gain.g, 0.02), snappedf(gain.b, 0.02))
	var key := ["DS", space if space.kind != PdfColors.GRAY else null, bits, how, gain, d.get("Decode", "")]
	if _doc.made.has(key):
		return _doc.made[key]
	var gray := _table(-1) if space.kind != PdfColors.INDEXED else PackedColorArray()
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
		c = Color(c.r * gain.r, c.g * gain.g, c.b * gain.b).clamp()
		if how > 0 or gray.is_empty() or _spread(c) > 0.02:
			c = _look_up(_table(how), c)
		else:
			var x := c.g * (gray.size() - 1.0)
			var k := mini(int(x), gray.size() - 2)
			c = gray[k].lerp(gray[k + 1], x - k)
		hex.append_array([c.r8, c.g8, c.b8])
	var out := "[/Indexed /DeviceRGB %d <%s>]" % [many - 1, hex.hex_encode()]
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
		elif kind == "/Highlight" and d.has("QuadPoints") and PdfColors.numbers(get_text(d["QuadPoints"])).size() >= 8:
			# A marker without a drawing of its own: whoever shows it would make it as for white paper.
			var c := PdfColors.numbers(get_text(d.get("C", "[1 1 0]")))
			var q := PdfColors.numbers(get_text(d["QuadPoints"]))
			# Where it is, is said twice, and not always the same way.
			var there := Rect2(q[0], q[1], 0, 0)
			for i in range(0, q.size() - 1, 2):
				there = there.expand(Vector2(q[i], q[i + 1]))
			box = PackedFloat64Array([there.position.x, there.position.y, there.end.x, there.end.y])
			d["Rect"] = "[%f %f %f %f]" % [box[0], box[1], box[2], box[3]]
			var draw: String = " ".join(Array(c).map(func(x: float) -> String: return "%.4f" % x)) + {1: " g", 3: " rg", 4: " k"}.get(c.size(), " 1 1 0 rg") + "\n"
			for i in range(0, q.size() - 7, 8):
				draw += "%f %f m %f %f l %f %f l %f %f l h f\n" % [q[i], q[i + 1], q[i + 2], q[i + 3], q[i + 6], q[i + 7], q[i + 4], q[i + 5]]
			w.raw = draw.to_ascii_buffer()
			w.st.mode = "Multiply"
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


func _paint_color(c: Color, kind: int, b: Color, bd: Color, size := -1.0, panel := 0.0, opaque := true) -> Color:
	# Sizes in steps, so that what is known can be used again more often.
	if size > 0.0:
		size = 1000.0 if size >= 100.0 else exp(snappedf(log(maxf(size, 0.5)), 0.12))
	var key := [Color(c, 1.0).to_rgba32(), kind, b.to_rgba32(), bd.to_rgba32(), size, panel, opaque]
	var got: Variant = _doc.made.get(key)
	if got == null and _tones > TONES and kind != TEXT and b == Color.WHITE and panel == 0.0:
		return _look_up(_table(0), c)         # nearly the same
	if got == null:
		_tones += 1
		got = Color(Policy.paint(Color(c, 1.0), kind, b, bd, _doc.look, size, panel, opaque), 1.0)
		_doc.made[key] = got
	return got


# A white disk laid over a disk of a color, well inside it and with nothing written on it, cuts a hole out of it: that
# has to become what is behind both.
func _is_hole(h: Hit) -> bool:
	var c := h.ink.c
	if h.kind != AREA or not h.round or h.fill <= 0 or h.a < 0.995 or h.look != null or minf(c.r, minf(c.g, c.b)) < 0.985:
		return false
	var p: Hit = _hit_of.get(h.under)
	if p == null or not p.round or p.map != h.map or _from[p.under].get_luminance() < 0.985:
		return false
	if _from[h.under].get_luminance() > 0.9 and _spread(_from[h.under]) < 0.1:
		return false
	var part := h.box.get_area() / maxf(p.box.get_area(), 0.001)
	if part < 0.15 or part > 0.8 or not p.box.grow(1.0).encloses(h.box) or ((h.box.get_center() - p.box.get_center()) / p.box.size).length() > 0.2:
		return false
	for o in _order:
		if o.under == h.fill and o.kind == TEXT or o.mate == h and _near(o.ink.c, c) > 0.02:
			return false
	return true


# What to paint with instead: [how it is written, how it mixes, how solid it is]
func _settle(w: Walk, h: Hit) -> Array:
	var b := _from[h.under]
	var bd := _dark(h.under)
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
	if _as_is[h.under] == 2 or _as_is[h.under] == 1 and (h.kind != AREA or solid < 0.9):
		# On a photo nothing changes, or it couldn't be read any more.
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
		elif _is_hole(h):
			new = _dark((_hit_of[h.under] as Hit).under)
			_set_to(h, new)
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
		elif h.rim or h.mode == "Normal" and not h.mask and h.group == null and (h.kind != TEXT or h.one and not _blind) and _near(b.lerp(c, h.a), b) < 0.012:
			new = bd                  # a rim is there to look like the ground, and what couldn't be seen still can't
			_set_to(h, bd)
		elif h.like != null and h.like.fill > 0 and h.mode == "Normal":
			new = h.like.got
			_set_to(h, bd.lerp(new, solid))
		elif h.over_text:
			# A marker over a text: letters under it stay light.
			var seen := b.lerp(c, h.a)
			new = Policy.through(Color(seen.r / maxf(b.r, 0.01), seen.g / maxf(b.g, 0.01), seen.b / maxf(b.b, 0.01)).clamp(), b, bd, _doc.look)
			got[1] = "Screen"
			got[2] = 1.0
			_set_to(h, _blend("Screen", bd, new))
		elif h.face:
			new = h.got
			_set_to(h, new)
		else:
			if h.kind != AREA and h.a < 0.995 and h.a > 0.02 and h.one and not h.mask and h.mode == "Normal":
				full = Policy.flat(c, h.a, b)
				got[2] = 1.0
				solid = 1.0
			if h.group != null:
				if h.group.to.is_empty():
					var l := PackedColorArray()
					for x in h.group.hits:
						l.append(x.ink.c)
					h.group.to = Policy.paint_ramp(l, _from[h.group.hits[0].under], _dark(h.group.hits[0].under), _doc.look, 2)
				new = h.group.to[h.nth]
			else:
				var kind := h.kind
				var on: Hit = _hit_of.get(h.under)
				if kind != TEXT and h.size > 0.0 and h.size < 4.0 and minf(full.r, minf(full.g, full.b)) > 0.93 and on != null and on.look != null and on.look.shading != null and bd.get_luminance() < 0.35:
					kind = TEXT       # thin white strokes on a gradient are a sign, not a gap. Its middle color says little about their place
				new = _paint_color(full, kind, b, bd, size if kind != TEXT else -1.0, panel, h.a >= 0.995 and not h.mask)
				if h.fill > 0 and h.size > 4.0 and _marked.has(h.fill) and PdfLook.oklab(bd).x < 0.5 and PdfLook.oklab(bd.lerp(new, solid)).x > 0.55:
					# As a marker on white paper gets
					var seen := b.lerp(full, solid)
					new = _blend("Screen", bd, Policy.through(Color(seen.r / maxf(b.r, 0.01), seen.g / maxf(b.g, 0.01), seen.b / maxf(b.b, 0.01)).clamp(), b, bd, _doc.look))
					got[2] = 1.0
					solid = 1.0
			_set_to(h, bd.lerp(new, solid))
	if h.mate != null and h.mate.how == "Screen" and got[1] == "Normal" and h.kind == LINE:
		# Drawn by the same command as its area, so it has to mix in the same way.
		got[1] = "Screen"
		new = Color(1.0 - (1.0 - new.r) / maxf(1.0 - bd.r, 0.01), 1.0 - (1.0 - new.g) / maxf(1.0 - bd.g, 0.01), 1.0 - (1.0 - new.b) / maxf(1.0 - bd.b, 0.01)).clamp()
	h.how = got[1]
	h.got = new
	if h.look != null and h.look.bare:
		_name(w.res, "ColorSpace", "DkInk", "[/Pattern /DeviceRGB]")
		got[0] = "/DkInk %s " + _nums(new) + " /" + h.ink.pat + " %s "
	else:
		got[0] = _nums(new)
	return got


var _faded := {}         # fill -> what is behind: pictures that fade out somewhere, nobody knows where
var _mixed := {}         # fill -> [what is behind, own dark color, strength]: half-clear pictures

# What a fill looks like in the dark. What shines through is known only when its turn has come.
func _dark(id: int) -> Color:
	if _mixed.has(id):
		var m: Array = _mixed[id]
		_mixed.erase(id)
		_to[id] = _dark(m[0]).lerp(m[1], m[2])
	return _to[id]


func _set_to(h: Hit, c: Color) -> void:
	if h.fill > 0:
		_to[h.fill] = Color(c, 1.0)


func _settle_pattern(w: Walk, h: Hit) -> Array:
	var b := _from[h.under]
	var bd := _dark(h.under)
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
		# What it became, from far away
		var sum := PackedColorArray()
		var kept := 0
		for y in 6:
			for x in 6:
				var k := maxi(0, p.tile.map.at(Vector2(p.tile.map.size) * Vector2((x + 0.5) / 6.0, (y + 0.5) / 6.0)))
				sum.append(_dark(k))
				kept += 1 if _as_is[k] == 1 else 0
		_set_to(h, bd.lerp(_middle(sum), solid))
		if kept > 18 and h.fill > 0 and solid > 0.6:
			_as_is[h.fill] = 1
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
	if mode == "HardLight":
		_no("blend")       # made for what lies under it, which changes: the old way shows it better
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
			var bd := _dark(h.under)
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
				c = _paint_color(c, TEXT, b, _dark(h.under)) if h.kind == TEXT else _paint_color(c, AREA, b, _dark(h.under), 1000.0, float(_light_on[h.fill]))
			_set_to(h, _dark(h.under).lerp(c, h.a))
			var id := _stream(d, PackedByteArray([c.r8, c.g8, c.b8]))
			_name(w.res, "XObject", "DkX%d" % id, "%d 0 R" % id)
			return "/DkX%d Do" % id
		"picture":
			return _picture_text(w, what)
		"inside too":
			var d: Dictionary = what[1]
			var img := _points(d, what[2])
			if img == null:
				_no("picture data")
				return ""
			var noise := _turn_points(img, 0, Color.WHITE)
			var data := _pack_points(d, img, noise > 0.2)
			var id := _stream_like(d, data)
			_name(w.res, "XObject", "DkX%d" % id, "%d 0 R" % id)
			return "/DkX%d Do" % id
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
		return "/%s Do" % _picture_name(w, id, d, int(known.get("how", 0)), known.get("gain", Color.WHITE))
	var light := float(_doc.look.get("photo_light", 0.9)) * float(what[6]) * float(known.get("dim", 1.0))
	var dim := _set_alpha(w, "ca", light) if light < 0.995 else ""
	if known.get("whole", false):
		var ground := "%s rg 0 0 1 1 re f " % _nums(_dark(what[7])) if what.size() > 7 and int(what[7]) >= 0 and dim != "" else ""
		return "q %s%s/%s Do Q" % [ground, dim, what[3]]
	# Only parts of it are a photo: all of it is drawn as paper, and the photo on top with soft edges.
	var marks: PackedByteArray = known["marks"]
	var there := {}
	for v in marks:
		there[v] = true
	var out := ""
	for kind: int in [PdfLook.M_PAGE, PdfLook.M_CUT, PdfLook.M_SHADOW, PdfLook.M_PHOTO]:
		if not there.has(kind):
			continue
		var mask := 0 if out == "" else _soft_mask(marks, known["w"], known["h"], kind, _own_mask(d))
		match kind:
			PdfLook.M_PAGE:
				out += "/%s Do " % _picture_name(w, id, d, 0, Color.WHITE)
			PdfLook.M_PHOTO:
				if mask > 0 and dim != "":
					# The turned one mustn't shine through.
					var c := _paper()
					var dot := _stream({"Type": "/XObject", "Subtype": "/Image", "Width": "1", "Height": "1", "ColorSpace": "/DeviceRGB", "BitsPerComponent": "8", "SMask": "%d 0 R" % mask}, PackedByteArray([c.r8, c.g8, c.b8]))
					_name(w.res, "XObject", "DkX%d" % dot, "%d 0 R" % dot)
					out += "/DkX%d Do " % dot
				out += "q %s/%s Do Q " % [dim, _picture_name(w, id, d, -1, Color.WHITE, mask) if mask > 0 else what[3]]
			_:
				out += "/%s Do " % _picture_name(w, id, d, 1 if kind == PdfLook.M_CUT else 2, Color.WHITE, mask)
	return out


# Where a picture is of one kind, as a mask that fades out softly. own: the mask it has already
func _soft_mask(marks: PackedByteArray, w: int, h: int, kind: int, own: Image = null) -> int:
	var b := PackedByteArray()
	b.resize(w * h)
	for i in w * h:
		b[i] = 255 if marks[i] == kind else 0
	var img := Image.create_from_data(w, h, false, Image.FORMAT_L8, b)
	var more := clampi(1200 / maxi(w, h), 2, 8)
	var size := Vector2i(w, h) * more
	img.resize(size.x, size.y, Image.INTERPOLATE_CUBIC)
	b = img.get_data()
	if own != null:
		var o := own.duplicate() as Image
		if o.get_width() > size.x * 2 or o.get_height() > size.y * 2:
			o.resize(size.x * 2, size.y * 2, Image.INTERPOLATE_BILINEAR)
		o.resize(size.x, size.y, Image.INTERPOLATE_BILINEAR)
		var c := o.get_data()
		for i in b.size():
			if c[i] < 255:
				b[i] = b[i] * c[i] / 255
	return _stream({"Type": "/XObject", "Subtype": "/Image", "Width": str(size.x), "Height": str(size.y), "ColorSpace": "/DeviceGray", "BitsPerComponent": "8", "Interpolate": "true"}, b)


# The soft mask of a picture as a gray picture. null: there is none, or it can't be read
func _own_mask(d: Dictionary) -> Image:
	var with: String = d.get("SMask", "")
	if not PdfColors.is_ref(with):
		return null
	var key := "own" + with
	if not _doc.made.has(key):
		var img: Image = null
		var md := PdfColors.dict(get_text(with))
		if not md.has("Matte"):
			var mraw: Variant = _raw(PdfColors.ref(with))
			if mraw != null:
				img = _drawn(md, mraw)
				if img != null:
					img.convert(Image.FORMAT_L8)
		_doc.made[key] = img
	return _doc.made[key]


# The name of a picture with other colors
# how: see _point. -1: its own colors. only: a mask for what can be seen of it, 0: all
func _picture_name(w: Walk, id: int, d: Dictionary, how: int, gain: Color, only := 0) -> String:
	var key := "I%d|%d|%s|%d" % [id, how, gain, only]
	if not _doc.made.has(key):
		var out := d.duplicate()
		var raw: Variant = _raw(id)
		if raw == null:
			_no("picture data")
			return ""
		var space := _space(d.get("ColorSpace", ""), Res.new())
		var mixed := false
		if PdfColors.is_ref(d.get("SMask", "")):
			var mask := PdfColors.dict(get_text(d["SMask"]))
			if mask.has("Matte"):
				var mraw: Variant = _raw(PdfColors.ref(d["SMask"]))
				if mraw != null:
					# Its soft edges are mixed with a color already. They get mixed with white instead: that turns into paper.
					mixed = true
					mask.erase("Matte")
					out["SMask"] = "%d 0 R" % _stream_like(mask, mraw)
		if how == -1:
			pass
		elif _has_list(d, space) and not mixed:
			out["ColorSpace"] = _dark_space(out, space, how, gain)
			if space.kind != PdfColors.INDEXED:
				out.erase("Decode")
		else:
			var img := _points(d, raw, mixed)
			if img == null:
				_no("picture data")
				return ""
			if str(d.get("Mask", "")).begins_with("["):
				# One of its colors is clear. The new ones say so with a mask.
				var clear := _clear_points(d, raw)
				if clear > 0:
					out["SMask"] = "%d 0 R" % clear
			var noise := _turn_points(img, how, Color(snappedf(gain.r, 0.02), snappedf(gain.g, 0.02), snappedf(gain.b, 0.02)))
			if _late():
				return ""
			raw = _pack_points(out, img, noise > 0.2)
		if only > 0:
			out["SMask"] = "%d 0 R" % only
			out.erase("Mask")
		_doc.made[key] = _stream_like(out, raw)
	_name(w.res, "XObject", "DkX%d" % _doc.made[key], "%d 0 R" % _doc.made[key])
	return "DkX%d" % _doc.made[key]


# Has a picture drawn once, point by point.
func _drawn(d: Dictionary, raw: PackedByteArray, ground := Color.WHITE) -> Image:
	if _late():
		return null
	var w := int(get_text(d.get("Width", "1")))
	var h := int(get_text(d.get("Height", "1")))
	if w < 1 or h < 1:
		return null
	if w * h > LARGEST or w > 8000 or h > 8000:
		var less := minf(sqrt(float(LARGEST) / (float(w) * h)), 8000.0 / maxi(w, h))
		w = maxi(1, int(w * less))
		h = maxi(1, int(h * less))
	var id := _put_once(d.duplicate(), raw)
	var back := "" if ground == Color.WHITE else "%s rg 0 0 %d %d re f " % [_nums(ground), w, h]
	var img := _draw_once("/MediaBox[0 0 %d %d]/Resources<</XObject<</P %d 0 R>>>>/Contents %d 0 R" % [w, h, id, _put_once({}, ("%sq %d 0 0 %d 0 0 cm /P Do Q" % [back, w, h]).to_ascii_buffer())], 1.0, 1.0)
	if img == null:
		return null
	if img.get_size() != Vector2i(w, h):
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	return img
