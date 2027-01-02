extends RefCounted
## Reads handwriting, so that it can be searched and turned into text. The iPad does the reading (Vision); what it read is
## kept with the note, so search finds it on other devices too. Ink is read in blocks, about a paragraph each, and a block
## is only read again when something in it changed.
##
## What is kept for a block: {"k": what the ink looked like, "x", "y": its place, "text": the words with spaces between,
## "at": x, y, width, height of each word from there}

const Jobs := preload("res://jobs.gd")
const FOLDER := "user://.ink_words"
const TALL := 26.0                       # how high small letters are in the picture that is read, in pixels
const MOST_PX := 3200.0

static var off := false                  # this device said it can't
static var wanted := true                # the setting: is handwriting read and searched at all?
static var test_reader := Callable()     # stands in for the iPad in tests: (file, w, h) -> lines


static func can() -> bool:
	return not off and (test_reader.is_valid() or OS.get_name() == "iOS" and IOSBridge.is_available())


# ---------------------------------------------------------------- Blocks

## The ink that can be handwriting: [place, points, width, stroke]. Lines of shapes, marks and tape are not.
static func ink_of(strokes: Array) -> Array:
	var out: Array = []
	for s: Stroke in strokes:
		if s.is_highlighter or s.hidden or s.shape_type != "" or s.points.is_empty() or s.look.has("tape"):
			continue
		out.append([s.bounds, s.points, s.widths[0] if not s.widths.is_empty() else 2.0, s])
	return out


## Sorts ink into blocks that belong together. Returns [{"k", "x", "y", "size", "tall", "ink"}]. Works from any thread.
static func blocks(ink: Array) -> Array:
	if ink.is_empty():
		return []
	# How high the letters are: most strokes are letters or short words.
	var highs := PackedFloat32Array()
	for e: Array in ink:
		var h := (e[0] as Rect2).size.y
		if h > 0.5:
			highs.append(h)
	if highs.is_empty():
		return []
	highs.sort()
	var m := maxf(1.0, highs[highs.size() / 2])
	var cell := m * 1.5
	var from := PackedInt32Array()
	from.resize(ink.size())
	var cells := {}
	for i in ink.size():
		from[i] = i
		var r := (ink[i][0] as Rect2)
		if r.size.y > m * 9.0 or r.size.x > m * 60.0:
			from[i] = -1                     # a drawing, a frame, a long line
			continue
		r = r.grow_individual(m * 0.9, m * 0.35, m * 0.9, m * 0.35)
		for y in range(floori(r.position.y / cell), floori(r.end.y / cell) + 1):
			for x in range(floori(r.position.x / cell), floori(r.end.x / cell) + 1):
				var at := Vector2i(x, y)
				if cells.has(at):
					_join(from, i, cells[at])
				else:
					cells[at] = i
	var by := {}
	for i in ink.size():
		if from[i] >= 0:
			var root := _root(from, i)
			if not by.has(root):
				by[root] = []
			by[root].append(ink[i])
	var out: Array = []
	for list: Array in by.values():
		_add_block(out, list, m)
	return out


static func _root(from: PackedInt32Array, i: int) -> int:
	while from[i] != i:
		i = from[i]
	return i


static func _join(from: PackedInt32Array, a: int, b: int) -> void:
	var x := _root(from, a)
	var y := _root(from, b)
	if x != y:
		from[maxi(x, y)] = mini(x, y)
	from[a] = mini(x, y)
	from[b] = mini(x, y)


static func _add_block(out: Array, list: Array, m: float) -> void:
	var box: Rect2 = list[0][0]
	for e: Array in list:
		box = box.merge(e[0])
	if list.size() == 1 and box.size.x < m * 2.0 or maxf(box.size.x, box.size.y) < 1.0:
		return
	# The letters of this block may be larger or smaller than usual.
	var highs := PackedFloat32Array()
	for e: Array in list:
		highs.append((e[0] as Rect2).size.y)
	highs.sort()
	var tall := clampf(highs[highs.size() / 2], m * 0.4, m * 3.0)
	if box.size.y * TALL / tall > MOST_PX and list.size() > 1:
		# A whole page full: cut where there is the most room between two lines.
		list.sort_custom(func(a: Array, b: Array) -> bool: return a[0].get_center().y < b[0].get_center().y)
		var cut := -1
		var room := -INF
		var low := -INF
		for i in range(0, list.size() - 1):
			low = maxf(low, (list[i][0] as Rect2).end.y)
			var place := (low - box.position.y) / box.size.y
			if place > 0.25 and place < 0.75:
				var gap: float = (list[i + 1][0] as Rect2).position.y - low
				if gap > room:
					room = gap
					cut = i + 1
		if cut > 0:
			_add_block(out, list.slice(0, cut), m)
			_add_block(out, list.slice(cut), m)
			return
	var keys := PackedInt32Array()
	for e: Array in list:
		var r: Rect2 = e[0]
		keys.append(hash([roundi((r.position.x - box.position.x) * 2.0), roundi((r.position.y - box.position.y) * 2.0), roundi(r.size.x * 2.0), roundi(r.size.y * 2.0), e[1].size()]))
	keys.sort()
	out.append({"k": hash(keys), "x": box.position.x, "y": box.position.y, "size": box.size, "tall": tall, "ink": list})


# ---------------------------------------------------------------- Reading

## Reads one block. Null if it did not work, otherwise a list of lines, each a list of [word, place in the block].
static func read(b: Dictionary) -> Variant:
	var pad := 20.0
	var size: Vector2 = b["size"]
	var k: float = minf(TALL / float(b["tall"]), (MOST_PX - pad * 2.0) / maxf(size.x, size.y))
	var px := Vector2i((size * k).ceil()) + Vector2i.ONE * int(pad * 2.0)
	var from := Vector2(b["x"], b["y"])
	var parts := PackedStringArray()
	for e: Array in b["ink"]:
		var nums := PackedStringArray([String.num(clampf(float(e[2]) * k, 2.0, 5.0), 1)])
		var last := Vector2.INF
		var pts: PackedVector2Array = e[1]
		for i in pts.size():
			var p := (pts[i] - from) * k + Vector2(pad, pad)
			if i == pts.size() - 1 or p.distance_squared_to(last) >= 1.0:
				nums.append(String.num(p.x, 1))
				nums.append(String.num(p.y, 1))
				last = p
		parts.append("[" + ",".join(nums) + "]")
	DirAccess.make_dir_recursive_absolute(FOLDER)
	var file := "%s/read_%d.json" % [FOLDER, Time.get_ticks_usec()]
	var f := FileAccess.open(file, FileAccess.WRITE)
	if f == null:
		return null
	f.store_string("[" + ",".join(parts) + "]")
	f.close()
	var got: Variant = test_reader.call(ProjectSettings.globalize_path(file), px.x, px.y) if test_reader.is_valid() else IOSBridge.read_ink(file, px.x, px.y)
	DirAccess.remove_absolute(file)
	if not got is Array:
		return null
	var lines: Array = []
	for l: Variant in got:
		var line: Array = []
		if l is Array:
			for w: Variant in l:
				if w is Array and w.size() == 5 and str(w[0]).strip_edges() != "":
					var r := Rect2(float(w[1]) * px.x, float(w[2]) * px.y, float(w[3]) * px.x, float(w[4]) * px.y)
					line.append([str(w[0]).strip_edges(), Rect2((r.position - Vector2(pad, pad)) / k, r.size / k)])
		if not line.is_empty():
			lines.append(line)
	return _in_order(lines)


# From top to bottom; what stands beside each other becomes one line.
static func _in_order(lines: Array) -> Array:
	var with_box: Array = []
	for l: Array in lines:
		var r: Rect2 = l[0][1]
		for w: Array in l:
			r = r.merge(w[1])
		with_box.append([r, l])
	with_box.sort_custom(func(a: Array, b: Array) -> bool: return a[0].get_center().y < b[0].get_center().y)
	var out: Array = []
	for e: Array in with_box:
		var r: Rect2 = e[0]
		if not out.is_empty():
			var q: Rect2 = out[-1][0]
			var over := minf(q.end.y, r.end.y) - maxf(q.position.y, r.position.y)
			if over > 0.5 * minf(q.size.y, r.size.y) and (r.position.x >= q.end.x - q.size.y * 0.3 or r.end.x <= q.position.x + q.size.y * 0.3):
				out[-1][0] = q.merge(r)
				out[-1][1] = (out[-1][1] as Array) + e[1]
				continue
		out.append([r, e[1]])
	var done: Array = []
	for e: Array in out:
		var line: Array = e[1]
		line.sort_custom(func(a: Array, b: Array) -> bool: return a[1].position.x < b[1].position.x)
		done.append(line)
	return done


## Brings what is known about the ink of a note up to date. Works from any thread. go_on: () -> bool, asked between blocks.
## Returns the new list, or null if nothing is different.
static func update(ink: Array, known: Array, go_on: Callable) -> Variant:
	var by := {}
	for b: Dictionary in known:
		by[int(b["k"])] = b
	var out: Array = []
	var news := false
	var used := {}
	var left: Array = []
	for b: Dictionary in blocks(ink):
		var old: Variant = by.get(b["k"])
		if old == null:
			left.append(b)
			continue
		used[b["k"]] = true
		if absf(float(old["x"]) - b["x"]) > 0.5 or absf(float(old["y"]) - b["y"]) > 0.5:
			old = (old as Dictionary).duplicate()
			old["x"] = snappedf(b["x"], 0.1)
			old["y"] = snappedf(b["y"], 0.1)
			news = true
		out.append(old)
	var able := can()
	var all := true
	if able:
		for b: Dictionary in left:
			if not go_on.call():
				all = false
				break
			var lines: Variant = read(b)
			if lines == null:
				all = false
				continue
			out.append(_pack(b, lines))
			news = true
	for b: Dictionary in known:
		if used.has(int(b["k"])):
			continue
		if able and all:
			news = true                      # replaced by what was read now
		elif _still_ink(b, ink):
			out.append(b)                    # changed, and nobody here can read it: the old words are better than none
		else:
			news = true
	return out if news else null


static func _pack(b: Dictionary, lines: Array) -> Dictionary:
	var words := PackedStringArray()
	var at: Array = []
	for l: Array in lines:
		for w: Array in l:
			var r: Rect2 = w[1]
			for part: String in (w[0] as String).split(" ", false):
				words.append(part)
				at.append_array([snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)])
	return {"k": b["k"], "x": snappedf(b["x"], 0.1), "y": snappedf(b["y"], 0.1), "text": " ".join(words), "at": at}


static func _still_ink(b: Dictionary, ink: Array) -> bool:
	var r := box_of(b)
	for e: Array in ink:
		if r.has_point((e[0] as Rect2).get_center()):
			return true
	return false


static func box_of(b: Dictionary) -> Rect2:
	var out := Rect2()
	var at: Array = b["at"]
	for i in range(0, at.size() - 3, 4):
		var r := Rect2(float(at[i]), float(at[i + 1]), float(at[i + 2]), float(at[i + 3]))
		out = r if i == 0 else out.merge(r)
	out.position += Vector2(float(b["x"]), float(b["y"]))
	return out


## The words whose ink is still there, for the export: a list of lines in reading order, each a list of [word, place in the note].
## ink: from ink_of(), all of it; seen: (stroke) -> bool, whether it shows.
static func lines_now(ink: Array, known: Array, seen: Callable) -> Array:
	var out: Array = []
	if known.is_empty():
		return out
	const CELL := 128.0
	var cells := {}                          # which ink that shows is where
	for e: Array in ink:
		if not seen.call(e[3]):
			continue
		var r: Rect2 = e[0]
		for y in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
			for x in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
				if not cells.has(Vector2i(x, y)):
					cells[Vector2i(x, y)] = []
				cells[Vector2i(x, y)].append(e)
	# A block that did not change may have been moved or copied since it was read.
	var by := {}
	for b: Dictionary in known:
		by[int(b["k"])] = b
	var now: Array = []
	var used := {}
	for b: Dictionary in blocks(ink):
		var old: Variant = by.get(b["k"])
		if old != null:
			used[b["k"]] = true
			var moved: Dictionary = (old as Dictionary).duplicate()
			moved["x"] = b["x"]
			moved["y"] = b["y"]
			now.append(moved)
	for b: Dictionary in known:
		if not used.has(int(b["k"])):
			now.append(b)
	now.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var p := box_of(a).position
		var q := box_of(b).position
		return p.y < q.y or p.y == q.y and p.x < q.x
	)
	for b: Dictionary in now:
		var words := (b["text"] as String).split(" ", false)
		var at: Array = b["at"]
		var line: Array = []
		var last := Rect2()
		for i in mini(words.size(), at.size() / 4):
			var r := Rect2(float(b["x"]) + float(at[i * 4]), float(b["y"]) + float(at[i * 4 + 1]), float(at[i * 4 + 2]), float(at[i * 4 + 3]))
			if r.size.x <= 0.0 or r.size.y <= 0.0 or not _ink_in(cells, r.grow(1.0), CELL):
				continue
			if not line.is_empty() and (absf(r.get_center().y - last.get_center().y) > 0.5 * maxf(r.size.y, last.size.y) or r.position.x < last.position.x):
				out.append(line)
				line = []
			line.append([words[i], r])
			last = r
		if not line.is_empty():
			out.append(line)
	return out


# Whether a point of some ink lies in this place.
static func _ink_in(cells: Dictionary, area: Rect2, cell: float) -> bool:
	for y in range(floori(area.position.y / cell), floori(area.end.y / cell) + 1):
		for x in range(floori(area.position.x / cell), floori(area.end.x / cell) + 1):
			for e: Array in cells.get(Vector2i(x, y), []):
				if area.intersects(e[0], true):
					for p: Vector2 in (e[1] as PackedVector2Array):
						if area.has_point(p):
							return true
	return false


## From a file: only what has the right form.
static func tidy(list: Variant) -> Array:
	var out: Array = []
	if list is Array:
		for b: Variant in list:
			if b is Dictionary and b.get("text") is String and b.get("at") is Array and (b["at"] as Array).size() == (b["text"] as String).split(" ", false).size() * 4:
				if (b["at"] as Array).all(func(v: Variant) -> bool: return v is float or v is int):
					out.append({"k": int(b.get("k", 0)), "x": float(b.get("x", 0.0)), "y": float(b.get("y", 0.0)), "text": b["text"], "at": b["at"]})
	return out


## Where something stands in the handwriting: a list of places for each time it was found.
static func find(known: Array, what: String) -> Array:
	var q := what.strip_edges().to_lower()
	var out: Array = []
	if q == "" or not wanted:
		return out
	for b: Dictionary in known:
		var text: String = (b["text"] as String).to_lower()
		var p := text.find(q)
		while p >= 0:
			var first := text.count(" ", 0, p) if p > 0 else 0
			var last := first + q.count(" ")
			var rects: Array[Rect2] = []
			for i in range(first, last + 1):
				var at: Array = b["at"]
				if i * 4 + 3 < at.size():
					var r := Rect2(float(b["x"]) + float(at[i * 4]), float(b["y"]) + float(at[i * 4 + 1]), float(at[i * 4 + 2]), float(at[i * 4 + 3]))
					if not rects.is_empty() and absf(rects[-1].get_center().y - r.get_center().y) < r.size.y * 0.5:
						rects[-1] = rects[-1].merge(r)
					else:
						rects.append(r)
			if not rects.is_empty():
				out.append(rects)
			p = text.find(q, p + q.length())
	return out


## What is written inside a part of the page, as one line
static func words_in(known: Array, area: Rect2) -> String:
	var out := PackedStringArray()
	for b: Dictionary in known:
		var words := (b["text"] as String).split(" ", false)
		var at: Array = b["at"]
		for i in mini(words.size(), at.size() / 4):
			var r := Rect2(float(b["x"]) + float(at[i * 4]), float(b["y"]) + float(at[i * 4 + 1]), float(at[i * 4 + 2]), float(at[i * 4 + 3]))
			if area.has_point(r.get_center()):
				out.append(words[i])
	return " ".join(out)


# ---------------------------------------------------------------- Notes nobody opens

const DONE := FOLDER + "/done.json"
static var _done := {}                   # note path -> file time it was looked at
static var _done_read := false
static var _busy := false


static func busy() -> bool:
	return _busy


## Reads one note that was not read yet, in the background. notes: [[path, file time]]. Returns whether there was one.
static func read_another(notes: Array, go_on: Callable, when_done: Callable) -> bool:
	if _busy or not can():
		return false
	_ensure_done_loaded()
	for n: Array in notes:
		if int(_done.get(n[0], -1)) == int(n[1]):
			continue
		_busy = true
		Jobs.run(func() -> void:
			var got: Variant = _read_file(n[0], go_on)
			_finish_file.call_deferred(n[0], n[1], got, when_done)
		)
		return true
	return false


static func _finish_file(path: String, time: int, got: Variant, when_done: Callable) -> void:
	_busy = false
	if got == null:
		return                               # interrupted, or it can't be read: another time
	_done[path] = time
	DirAccess.make_dir_recursive_absolute(FOLDER)
	NotesManager.atomic_write_text(DONE, JSON.stringify(_done))
	if got is Array and not (got as Array).is_empty() and int(FileAccess.get_modified_time(path)) == time:
		put_aside(path, got)
		if when_done.is_valid():
			when_done.call(path)


# What is written in a note. Empty if there is nothing to add, null if it did not work out this time.
static func _read_file(path: String, go_on: Callable) -> Variant:
	var d: Variant = NotesManager.read_json(FileAccess.get_file_as_bytes(path))
	if not d is Dictionary or not d.get("items") is Array or not tidy(d.get("ink_words")).is_empty() or set_aside(path) is Array:
		return []
	var ink: Array = []
	for it: Variant in d["items"]:
		if it is Dictionary and str(it.get("t", "")) == "s" and it.get("d") is Dictionary:
			var s := Stroke.from_dict(it["d"])
			if s != null:
				ink.append_array(ink_of([s]))
	var out: Array = []
	for b: Dictionary in blocks(ink):
		if not go_on.call():
			return null
		var lines: Variant = read(b)
		if lines == null:
			return null
		out.append(_pack(b, lines))
	return out


# ---------------------------------------------------------------- Beside the note, until it is saved anyway

static func _side(path: String) -> String:
	return "%s/%s.json" % [FOLDER, path.md5_text()]


static func put_aside(path: String, known: Array) -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	NotesManager.atomic_write_text(_side(path), JSON.stringify({"m": FileAccess.get_modified_time(path), "w": known}))


## What was read since the note was saved last. Null if there is nothing.
static func set_aside(path: String) -> Variant:
	var file := _side(path)
	if not FileAccess.file_exists(file):
		return null
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if d is Dictionary and int(d.get("m", 0)) == int(FileAccess.get_modified_time(path)):
		return tidy(d.get("w"))
	return null


static func _ensure_done_loaded() -> void:
	if not _done_read:
		_done_read = true
		var d: Variant = NotesManager.read_json(FileAccess.get_file_as_bytes(DONE)) if FileAccess.file_exists(DONE) else null
		if d is Dictionary:
			_done = d


static func _save_done() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	NotesManager.atomic_write_text(DONE, JSON.stringify(_done))


static func moved(from: String, to: String, save := true) -> void:
	if from == to:
		return
	var src_side := _side(from)
	if FileAccess.file_exists(src_side):
		var dst_side := _side(to)
		if FileAccess.file_exists(dst_side):
			DirAccess.remove_absolute(dst_side)
		if DirAccess.rename_absolute(src_side, dst_side) != OK:
			if DirAccess.copy_absolute(src_side, dst_side) == OK:
				DirAccess.remove_absolute(src_side)
	_ensure_done_loaded()
	var changed := false
	if _done.has(from):
		_done[to] = _done[from]
		_done.erase(from)
		changed = true
	elif not from.ends_with(".json"):
		var pref := from + "/"
		for k in _done.keys():
			var ks := str(k)
			if ks.begins_with(pref):
				_done[to + "/" + ks.substr(pref.length())] = _done[k]
				_done.erase(k)
				changed = true
	if changed and save:
		_save_done()


static func forget(path: String) -> void:
	if path.ends_with(".json"):
		var side := _side(path)
		if FileAccess.file_exists(side):
			DirAccess.remove_absolute(side)
	_ensure_done_loaded()
	var changed := false
	if _done.has(path):
		_done.erase(path)
		changed = true
	elif not path.ends_with(".json"):
		var pref := path + "/"
		for k in _done.keys():
			if str(k).begins_with(pref):
				_done.erase(k)
				changed = true
	if changed:
		_save_done()
