extends RefCounted
## The words of a PDF: where they are on a page, which lines they form, and what they say.

const FOLDER := "user://.pdf_text2"

static var _pages := {}                  # "path|page": the words, each [text, Rect2 with parts of the page from 0 to 1]
static var _order: Array[String] = []
static var _lock := Mutex.new()


static func can() -> bool:
	return PDFImporter.is_pdfium_available()


## The words of this page are at hand, nothing has to be read for them.
static func known(path: String, page: int) -> bool:
	_lock.lock()
	var yes := _pages.has("%s|%d" % [path, page])
	_lock.unlock()
	return yes


## Words in reading order. Works from any thread.
static func words(path: String, page: int) -> Array:
	var key := "%s|%d" % [path, page]
	_lock.lock()
	var known: Variant = _pages.get(key)
	_lock.unlock()
	if known != null:
		return known
	var got := PDFImporter.page_words(path, page)
	_lock.lock()
	_pages[key] = got
	_order.append(key)
	while _order.size() > 120:
		_pages.erase(_order.pop_front())
	_lock.unlock()
	return got


static func forget() -> void:
	_lock.lock()
	_pages.clear()
	_order.clear()
	_lock.unlock()


static func same_line(a: Rect2, b: Rect2) -> bool:
	var over := minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
	return over > 0.45 * minf(a.size.y, b.size.y) and b.end.x > a.position.x


## The word at a place, or the closest one within reach (both in parts of the page). -1: none
static func at(list: Array, p: Vector2, reach: Vector2) -> int:
	var best := -1
	var least := INF
	for i in list.size():
		var r: Rect2 = list[i][1]
		var d := Vector2(maxf(0.0, maxf(r.position.x - p.x, p.x - r.end.x)), maxf(0.0, maxf(r.position.y - p.y, p.y - r.end.y)))
		if d.x > reach.x or d.y > reach.y:
			continue
		var far := d.x / maxf(reach.x, 0.0001) + 3.0 * d.y / maxf(reach.y, 0.0001)
		if far < least:
			least = far
			best = i
	return best


## One rectangle for every line from word a to word b
static func rects(list: Array, a: int, b: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for i in range(maxi(0, a), mini(list.size() - 1, b) + 1):
		var r: Rect2 = list[i][1]
		if not out.is_empty() and same_line(out[-1], r) and r.position.x - out[-1].end.x < 0.12:
			out[-1] = out[-1].merge(r)
		else:
			out.append(r)
	return out


## What words a to b say. Lines of a paragraph run together, a word divided at the end of a line is whole again.
static func say(list: Array, a: int, b: int) -> String:
	var out := ""
	for i in range(maxi(0, a), mini(list.size() - 1, b) + 1):
		var w: String = list[i][0]
		if out != "":
			var before: Rect2 = list[i - 1][1]
			var r: Rect2 = list[i][1]
			if same_line(before, r):
				out += " "
			elif r.position.y - before.end.y > 0.9 * minf(before.size.y, r.size.y) or r.position.y < before.position.y:
				out += "\n"
			elif out.ends_with("-") and w.left(1) == w.left(1).to_lower() and out.length() > 1:
				out = out.left(-1)
			else:
				out += " "
		out += w
	return out


## Every place where the text is found on a page: [first word, last word]
static func find(list: Array, what: String) -> Array:
	var q := what.strip_edges().to_lower()
	if q == "" or list.is_empty():
		return []
	var all := ""
	var starts: PackedInt32Array = []
	for i in list.size():
		if i > 0:
			if all.ends_with("-") and not same_line(list[i - 1][1], list[i][1]):
				all = all.left(-1)
			else:
				all += " "
		starts.append(all.length())
		all += str(list[i][0]).to_lower()
	var out: Array = []
	var p := all.find(q)
	while p >= 0:
		out.append([starts.bsearch(p, false) - 1, starts.bsearch(p + q.length() - 1, false) - 1])
		p = all.find(q, p + q.length())
	return out


## All text of a PDF in lower case, for searching through every note. Kept in a file, because reading a book takes a while.
static func whole(path: String, most := 200000) -> String:
	var gp := ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(gp):
		return ""
	var file := "%s/%s.txt" % [FOLDER, ("%s|%d" % [gp, FileAccess.get_modified_time(gp)]).md5_text()]
	if FileAccess.file_exists(file):
		return FileAccess.get_file_as_string(file)
	if not can():
		return ""
	var parts := PackedStringArray()
	var size := 0
	var pages := PDFImporter.page_count(gp)
	if pages <= 0:
		return ""    # no answer: try again next time, don't keep an empty text
	for i in pages:
		var line := PackedStringArray()
		for w: Array in PDFImporter.page_words(gp, i):
			line.append(w[0])
		parts.append(" ".join(line).to_lower())
		size += parts[-1].length()
		if size > most:
			break
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var t := "\n".join(parts).left(most)
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f != null:
		f.store_string(t)
	_tidy_folder()
	return t


static func _tidy_folder() -> void:
	if not DirAccess.dir_exists_absolute(FOLDER):
		return
	var total := 0
	var items: Array[Array] = []
	for f in DirAccess.get_files_at(FOLDER):
		if f.begins_with("."):
			continue
		var fp := FOLDER.path_join(f)
		var fa := FileAccess.open(fp, FileAccess.READ)
		var sz := fa.get_length() if fa != null else 0
		total += sz
		items.append([int(FileAccess.get_modified_time(fp)), sz, fp])
	const MAX_TEXT_BYTES := 32 * 1024 * 1024
	if total > MAX_TEXT_BYTES:
		items.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
		for e in items:
			if total <= MAX_TEXT_BYTES:
				break
			DirAccess.remove_absolute(str(e[2]))
			total -= int(e[1])
