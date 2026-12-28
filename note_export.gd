extends Node
## Turns notes and whole folders into files: an editable ZIP, PDFs or images. Works through
## them one by one, a frame at a time, so the progress card keeps moving and can be cancelled.

const Busy := preload("res://busy_view.gd")

var notes: NotesManager
var busy: Busy
var setup_canvas := Callable()       # gives a hidden canvas the user's display settings

var _host: SubViewport
var _canvas: InkCanvas


# ---------------------------------------------------------------- What to export

## Every note in these folders and below, plus the single notes: [[folder, title]].
func collect(folders: Array, note_keys: Array) -> Array:
	var out: Array = []
	var seen := {}
	for fp in notes._dedupe_nested_folders(folders):
		for f: String in notes.get_all_folders():
			if f == fp or f.begins_with(fp + "/"):
				for t in notes.get_notes(f):
					if not seen.has(f + "/" + t):
						seen[f + "/" + t] = true
						out.append([f, t])
	for k: String in note_keys:
		if not seen.has(k):
			seen[k] = true
			out.append([k.get_base_dir(), k.get_file()])
	return out


# The folder all of them share is not repeated inside the export.
static func _common_folder(list: Array) -> String:
	if list.is_empty():
		return ""
	var a: PackedStringArray = str(list[0][0]).split("/", false)
	for e: Array in list:
		var b: PackedStringArray = str(e[0]).split("/", false)
		var n := 0
		while n < a.size() and n < b.size() and a[n] == b[n]:
			n += 1
		a = a.slice(0, n)
	return "/".join(a)


static func _inside(folder: String, common: String) -> String:
	return folder.trim_prefix(common).trim_prefix("/")


# ---------------------------------------------------------------- Making the files

## Writes everything below `dir`. Returns {"ok", "error", "files": [{"abs", "rel"}], "failed": [titles]}.
func make_files(list: Array, opts: Dictionary, dir: String, keep_folder := "") -> Dictionary:
	var out := {"ok": false, "error": "", "files": [], "failed": []}
	notes.wait_pending_writes()
	var common := _common_folder(list) if keep_folder == "" else keep_folder.get_base_dir()
	if opts["format"] == "zip":
		for e: Array in list:
			var rel := _inside(e[0], common)
			var base := rel + "/" if rel != "" else ""
			var json := ProjectSettings.globalize_path(notes.get_note_path(e[0], e[1]))
			if not FileAccess.file_exists(json):
				out["failed"].append(e[1])
				continue
			out["files"].append({"abs": json, "rel": base + json.get_file()})
			var assets := ProjectSettings.globalize_path(notes.get_note_assets_dir(e[0], e[1]))
			if DirAccess.dir_exists_absolute(assets):
				var found: Array[Dictionary] = []
				notes._collect_backup_files(assets, base + assets.get_file(), found)
				out["files"].append_array(found)
		out["ok"] = not out["files"].is_empty()
		return out

	var taken := {}
	_open_host()
	for i in list.size():
		var e: Array = list[i]
		var name_part := "%s (%d of %d)" % [e[1], i + 1, list.size()] if list.size() > 1 else str(e[1])
		if not await busy.tick(float(i) / list.size(), name_part):
			out["error"] = "cancelled"
			break
		if not _load_note(e[0], e[1]):
			out["failed"].append(e[1])
			continue
		var rel := _inside(e[0], common)
		var stem: String = str(e[1]).validate_filename().strip_edges()
		var key := (rel + "/" + stem).to_lower()
		if taken.has(key):
			stem += " (%d)" % (i + 1)
		taken[(rel + "/" + stem).to_lower()] = true
		var at := dir.path_join(rel)
		DirAccess.make_dir_recursive_absolute(at)
		var tick := func(done: float) -> bool: return await busy.tick((i + done) / list.size(), name_part)
		var po := {"mode": opts.get("mode", "auto"), "include_background": opts.get("background", true), "margin": 28.0, "force_light_mode": opts.get("light", true), "tick": tick}
		if opts["format"] == "pdf":
			var p := at.path_join(stem + ".pdf")
			var r: Dictionary = await load("res://pdf_exporter.gd").export_canvas_to_pdf(_canvas, p, po)
			if bool(r["ok"]):
				out["files"].append({"abs": p, "rel": (rel + "/" if rel != "" else "") + stem + ".pdf"})
			elif busy.cancelled:
				out["error"] = "cancelled"
				break
			else:
				out["failed"].append(e[1])
		else:
			var made: Array = await _render_pages(at, stem, po, float(opts.get("scale", 2.0)), tick)
			if busy.cancelled:
				out["error"] = "cancelled"
				break
			if made.is_empty():
				out["failed"].append(e[1])
			for f: String in made:
				out["files"].append({"abs": at.path_join(f), "rel": (rel + "/" if rel != "" else "") + f})
	_close_host()
	if out["error"] == "":
		out["ok"] = not out["files"].is_empty()
		if not out["ok"]:
			out["error"] = "Nothing could be exported"
	return out


## Packs files in the background: [{"abs", "rel"}].
func pack(files: Array, dest: String) -> Dictionary:
	var state := {"done": 0, "stop": false, "error": "", "over": false}
	var tid := WorkerThreadPool.add_task(func():
		var z := ZIPPacker.new()
		if z.open(dest, ZIPPacker.APPEND_CREATE) != OK:
			state["error"] = "Could not create the ZIP file"
		else:
			for f: Dictionary in files:
				if state["stop"]:
					break
				var r := FileAccess.open(f["abs"], FileAccess.READ)
				if r == null:
					state["error"] = "Could not read %s" % f["rel"]
					break
				if z.start_file(f["rel"]) != OK:
					state["error"] = "Could not write the ZIP file"
					break
				# In pieces: a scanned book would otherwise sit in memory as a whole.
				while r.get_position() < r.get_length() and not state["stop"]:
					if z.write_file(r.get_buffer(1 << 20)) != OK:
						state["error"] = "Could not write the ZIP file"
						break
				z.close_file()
				if state["error"] != "":
					break
				state["done"] += 1
			if z.close() != OK and state["error"] == "":
				state["error"] = "Could not finish the ZIP file"
		state["over"] = true
	)
	while not state["over"]:
		if not await busy.tick(float(state["done"]) / maxi(1, files.size()), "File %d of %d" % [state["done"] + 1, files.size()] if files.size() > 1 else ""):
			state["stop"] = true
	WorkerThreadPool.wait_for_task_completion(tid)
	if busy.cancelled:
		state["error"] = "cancelled"
	if state["error"] != "" and FileAccess.file_exists(dest):
		DirAccess.remove_absolute(dest)
	return {"ok": state["error"] == "", "error": state["error"], "files": state["done"], "bytes": NotesManager._get_file_length(dest)}


# ---------------------------------------------------------------- The hidden canvas

func _open_host() -> void:
	_host = SubViewport.new()
	_host.disable_3d = true
	_host.gui_disable_input = true
	_host.size = Vector2i(64, 64)
	_host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_host)
	_canvas = InkCanvas.new()
	_canvas.notes_manager = notes
	_canvas._skip_ready_load = true
	_canvas._suppress_exit_save = true     # it only ever reads
	_canvas.set_show_internal_toolbar(false)
	_host.add_child(_canvas)
	if setup_canvas.is_valid():
		setup_canvas.call(_canvas)
	_canvas.auto_select_inserted = false
	_canvas.page_guide_mode = 0
	_canvas.finger_draw_mode = false


func _close_host() -> void:
	if _canvas != null:
		_canvas._suppress_exit_save = true
		_canvas.set_process_input(false)
	if _host != null:
		_host.queue_free()
	_host = null
	_canvas = null


func _load_note(folder: String, title: String) -> bool:
	if not FileAccess.file_exists(notes.get_note_path(folder, title)):
		return false
	_canvas._clear_canvas_for_new_note()
	_canvas.current_notebook = folder
	_canvas.current_note = title
	_canvas._note_initialized = false
	_canvas.load_notes()
	# Off-screen pictures normally load when they scroll into view; here all are needed.
	for e: Dictionary in _canvas._img_load_queue:
		var im := Image.load_from_file(str(e["path"]))
		if im != null and not im.is_empty():
			(e["item"] as NoteImage).texture = NoteImage.make_mipmapped_texture(im)
	_canvas._img_load_queue.clear()
	return _canvas._note_initialized


# One PNG per page, drawn by the same code that draws the page on screen.
func _render_pages(dir: String, stem: String, po: Dictionary, k: float, tick: Callable) -> Array:
	var ex: GDScript = load("res://pdf_exporter.gd")
	var made: Array = []
	if bool(po["force_light_mode"]):
		_canvas.set_dark_mode(false)
	var pages: Array = ex._build_page_specs(_canvas, ex._compute_content_bounds(_canvas), str(po["mode"]), 24.0, po)
	if _canvas.overlay != null:
		_canvas.overlay.visible = false
	for i in pages.size():
		if not await tick.call(float(i) / pages.size()):
			return []
		var r: Rect2 = pages[i]["world_rect"]
		var pad: float = float(pages[i]["off_x"]) / maxf(0.01, float(pages[i]["scale"]))
		r = r.grow(pad)
		var z := minf(k, 4096.0 / maxf(r.size.x, r.size.y))
		var px := Vector2i((r.size * z).ceil()).max(Vector2i(8, 8))
		_host.size = px
		_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_canvas.position = Vector2.ZERO
		_canvas.size = px
		_canvas.zoom = z
		_canvas.origin = r.position
		for im in _canvas.images:
			if im.is_pdf_page and im.pdf_global_path != "" and r.intersects(im.get_bounds()) and PDFImporter.is_pdfium_available():
				var pimg := PDFImporter.render_page(im.pdf_global_path, im.pdf_page_index, clampf(im.rect.size.x * z / maxf(1.0, im.pdf_base_size.x), 0.5, 4.0))
				if pimg != null and not pimg.is_empty():
					im.texture = NoteImage.make_mipmapped_texture(pimg)
		_canvas._chunk_force_sync = true
		_host.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_canvas._commit_viewport_resize()
		# Highlights and ink are drawn into layers of their own first; give them time to arrive.
		for n in 4:
			_canvas._refresh()
			busy.queue_redraw()
			await RenderingServer.frame_post_draw
		_canvas._chunk_force_sync = false
		var img := _host.get_texture().get_image()
		_host.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if img == null or img.is_empty():
			return []
		img.convert(Image.FORMAT_RGB8)
		var fname := stem + (".png" if pages.size() == 1 else " - %0*d.png" % [str(pages.size()).length(), i + 1])
		if img.save_png(dir.path_join(fname)) != OK:
			return []
		made.append(fname)
	return made


# ---------------------------------------------------------------- Bringing an export back

## Looks like one of our own ZIPs: notes as .json files.
static func is_notes_zip(path: String) -> bool:
	var z := ZIPReader.new()
	if z.open(ProjectSettings.globalize_path(path)) != OK:
		return false
	var found := false
	for f in z.get_files():
		if f.get_extension().to_lower() == "json" and not f.get_file().begins_with(".") and not f.contains("_assets/") and _is_note(z.read_file(f)):
			found = true
			break
	z.close()
	return found


static func _is_note(data: PackedByteArray) -> bool:
	# Usually the beginning is enough. A long outline with its pictures comes before everything else though.
	for part: PackedByteArray in [data.slice(0, 4096), data]:
		var text := part.get_string_from_utf8() if part.size() == data.size() else part.get_string_from_ascii()
		if not text.strip_edges(true, false).begins_with("{"):
			return false
		if text.contains("\"items\":") or text.contains("\"version\":") or text.contains("\"strokes\":"):
			return true
	return false


## Unpacks into a new folder, so nothing that exists can be overwritten. Returns its path or "".
func import_zip(path: String, parent: String, title: String) -> String:
	var z := ZIPReader.new()
	if z.open(ProjectSettings.globalize_path(path)) != OK:
		return ""
	var name0 := notes.sanitize_name(title)
	var folder := name0 if parent == "" else parent + "/" + name0
	var n := 2
	while DirAccess.dir_exists_absolute(notes.get_folder_dir(folder)):
		folder = (name0 if parent == "" else parent + "/" + name0) + " (%d)" % n
		n += 1
	var root := ProjectSettings.globalize_path(notes.get_folder_dir(folder))
	var files := z.get_files()
	# A single folder at the top of the ZIP becomes the new folder itself.
	var top := files[0].get_slice("/", 0) + "/" if not files.is_empty() and files[0].contains("/") else ""
	for f in files:
		if top != "" and not f.begins_with(top):
			top = ""
	if top.ends_with("_assets/"):
		top = ""
	var ok := false
	for i in files.size():
		var f := files[i].replace("\\", "/")
		if f.ends_with("/") or f.begins_with("/") or f.contains("..") or f.contains(":") or f.get_file().begins_with("."):
			continue
		if f.get_extension().to_lower() != "json" and not f.contains("_assets/"):
			continue
		if i % 8 == 0 and not await busy.tick(float(i) / files.size(), f.get_file()):
			break
		var to := root.path_join(f.trim_prefix(top))
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var w := FileAccess.open(to, FileAccess.WRITE)
		if w == null:
			continue
		w.store_buffer(z.read_file(files[i]))
		w.close()
		ok = ok or f.get_extension().to_lower() == "json"
	z.close()
	return folder if ok else ""
