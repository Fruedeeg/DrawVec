extends RefCounted
## Links in PDFs: where they are and where they lead. Read from the file itself, so it works everywhere.

const Tuning := preload("res://tuning.gd")
const Jobs := preload("res://jobs.gd")

static var _lock := Mutex.new()
static var _files := {}                  # path: what is needed to find the links of a page
static var _pages := {}                  # "path|page": what page_links in pdf_importer.gd returns
static var _others := {}                 # "path|page" of pages with other notes than links
static var _asked := {}                  # "path|page" that are being read


## The links on a page. Works from any thread.
static func of(path: String, page: int) -> Array:
	var key := "%s|%d" % [path, page]
	_lock.lock()
	if not _pages.has(key):
		if not _files.has(path):
			if _files.size() > 6:
				_files.clear()
			_files[path] = PDFImporter.open_basics(path)
		if _pages.size() > 2000:
			_pages.clear()
		var more := {}
		_pages[key] = PDFImporter.page_links(_files[path], page, more) if not (_files[path] as Dictionary).is_empty() else []
		if more.has("others"):
			_others[key] = true
	var got: Array = _pages[key]
	_lock.unlock()
	return got


## The same without waiting: null while the page is still being read, and `then` is called afterwards.
static func soon(path: String, page: int, then: Callable) -> Variant:
	var key := "%s|%d" % [path, page]
	var got: Variant = null
	if _lock.try_lock():
		got = _pages.get(key)
		_lock.unlock()
	if got == null and not _asked.has(key):
		_asked[key] = true
		Jobs.run(func():
			of(path, page)
			(func():
				_asked.erase(key)
				if then.is_valid():
					then.call()
			).call_deferred()
		)
	return got


## Whether a page has links and no other notes. Works from any thread.
static func only_links(path: String, page: int) -> bool:
	var any := not of(path, page).is_empty()
	_lock.lock()
	any = any and not _others.has("%s|%d" % [path, page])
	_lock.unlock()
	return any


## Hands what is known about the inside of a file to `what`. Works from any thread.
static func with_file(path: String, what: Callable) -> Variant:
	_lock.lock()
	if not _files.has(path):
		if _files.size() > 6:
			_files.clear()
		_files[path] = PDFImporter.open_basics(path)
	var b: Dictionary = _files[path]
	var got: Variant = what.call(b) if not b.is_empty() else null
	_lock.unlock()
	return got


static func forget() -> void:
	_lock.lock()
	_files.clear()
	_pages.clear()
	_lock.unlock()


## The link at a place on the note: [address or page, how far down, rectangle on the note, the page it is on], or nothing
static func at(c: Control, w: Vector2) -> Array:
	if Tuning.pdf_links < 0.5:
		return []
	for img: NoteImage in c._cached_pdf_pages:
		if not img.rect.has_point(w) or not img.is_pdf_page or img.pdf_global_path == "" or not is_zero_approx(img.rotation):
			continue
		var near := 4.0 / maxf(c.zoom, 0.01)
		for l: Array in of(img.pdf_global_path, img.pdf_page_index):
			var u: Rect2 = l[0]
			var r := Rect2(img.rect.position + u.position * img.rect.size, u.size * img.rect.size)
			if l[1] != null and r.grow(near).has_point(w):
				return [l[1], l[2], r, img]
		return []
	return []


## Follows a link. False: there is none here.
static func tap(c: Control, screen_p: Vector2) -> bool:
	var l := at(c, c.to_world(screen_p))
	if l.is_empty():
		return false
	if l[0] is int:
		var here: NoteImage = l[3]
		for img: NoteImage in c._cached_pdf_pages:
			if img.pdf_page_index == l[0] and img.pdf_file() == here.pdf_file():
				# How far down is only known for a page that lies the same way.
				var y: float = img.rect.position.y + img.rect.size.y * (clampf(l[1], 0.0, 1.0) if img.pdf_turn == here.pdf_turn else 0.0) - minf(120.0, c.view_px.y * 0.2) / c.zoom
				var was: Vector2 = c.origin
				var z: float = c.zoom
				c.animate_view_to(Vector2(c.origin.x + img.rect.position.x - here.rect.position.x, maxf(img.rect.position.y - 80.0 / c.zoom, y)), c.zoom)
				c.link_followed.emit(was, z)
				return true
		return false
	var url := str(l[0])
	var name_ := url.trim_prefix("https://").trim_prefix("http://").trim_prefix("mailto:").trim_prefix("www.").trim_suffix("/")
	var s := preload("res://popup_sheet.gd").open(c, Rect2(c.global_position + screen_p, Vector2.ZERO), c._cached_ui_theme_pal, [["open", "link", "Open"], ["copy", "copy", "Copy Address"]], [], "", name_.left(46) + ("..." if name_.length() > 46 else ""))
	s.chosen.connect(func(id: String):
		if id == "copy":
			DisplayServer.clipboard_set(url)
		elif url.begins_with("http://") or url.begins_with("https://") or url.begins_with("mailto:"):
			OS.shell_open(url)
		else:
			OS.shell_open("https://" + url)
	)
	return true
