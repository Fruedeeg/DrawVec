extends Node
## Turns notes and whole folders into files: an editable ZIP, PDFs or images. Works through
## them one by one, a frame at a time, so the progress card keeps moving and can be cancelled.

const PdfTwins := preload("res://pdf_twins.gd")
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
			var made: Array = await _write_svgs(at, stem, po) if opts["format"] == "svg" else await _render_pages(at, stem, po, float(opts.get("scale", 2.0)), tick)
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
			(e["item"] as NoteImage).texture = NoteImage.make_mipmapped_texture((e["item"] as NoteImage).cropped(im))
	_canvas._img_load_queue.clear()
	return _canvas._note_initialized


# One picture per page, drawn by the same code that draws the page on screen.
func _render_pages(dir: String, stem: String, po: Dictionary, k: float, tick: Callable) -> Array:
	var ex: GDScript = load("res://pdf_exporter.gd")
	var made: Array = []
	var clear := not bool(po.get("include_background", true))
	if bool(po["force_light_mode"]) or clear:
		_canvas.set_dark_mode(false)
	var areas: Array = po.get("areas", [])
	if areas.is_empty():
		for spec: Dictionary in ex._build_page_specs(_canvas, ex._compute_content_bounds(_canvas), str(po["mode"]), 24.0, po):
			areas.append((spec["world_rect"] as Rect2).grow(float(spec["off_x"]) / maxf(0.01, float(spec["scale"]))))
	if _canvas.overlay != null:
		_canvas.overlay.visible = false
	if clear:
		_canvas.margins.left = 0.0
		_canvas.margins.right = 0.0
		_canvas.margins.top = 0.0
		_canvas.margins.bottom = 0.0
		_canvas.grid_type = InkCanvas.GridType.NONE
	for i in areas.size():
		if not await tick.call(float(i) / areas.size()):
			return []
		var img: Image
		if clear:
			# Once on white and once on black: what differs is see-through.
			_canvas.paper_color = Color.WHITE
			var white := await _take(areas[i], k)
			_canvas.paper_color = Color.BLACK
			var black := await _take(areas[i], k)
			img = await _cut_out(white, black)
		else:
			img = await _take(areas[i], k)
			if img != null and not img.is_empty():
				img.convert(Image.FORMAT_RGB8)
		if img == null or img.is_empty():
			return []
		var fname := stem + (".png" if areas.size() == 1 else " - %0*d.png" % [str(areas.size()).length(), i + 1])
		if img.save_png(dir.path_join(fname)) != OK:
			return []
		made.append(fname)
	return made


var quick := false                       # for a few things only, see picture_of


func _take(r: Rect2, k: float) -> Image:
	var z := minf(k, 4096.0 / maxf(r.size.x, r.size.y))
	var px := Vector2i((r.size * z).ceil()).max(Vector2i(8, 8))
	_host.size = px
	_canvas.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_canvas.position = Vector2.ZERO
	_canvas.size = px
	_canvas.zoom = z
	_canvas.origin = r.position
	for im in _canvas.images:
		if _canvas.has_night(im) and r.intersects(im.get_bounds()):
			im.take_night(_canvas._get_note_base_dir())
		if im.is_pdf_page and im.pdf_global_path != "" and _canvas.dark_mode and im.dark_look != NoteImage.Look.KEEP and r.intersects(im.get_bounds()):
			var want := clampf(im.rect.size.x * z / maxf(1.0, im.pdf_base_size.x), 0.5, 4.0)
			if quick and im.dark_stamp == _canvas._dark_stamp and im.dark_scale >= 0.9 * want or await _dark_page(im, want):
				continue
		if im.is_pdf_page and quick and im.pdf_tex_scale >= 0.9 * minf(4.0, im.rect.size.x * z / maxf(1.0, im.pdf_base_size.x)):
			continue
		if im.is_pdf_page and im.pdf_global_path != "" and r.intersects(im.get_bounds()) and PDFImporter.is_pdfium_available():
			var pimg := PDFImporter.render_page(im.pdf_global_path, im.pdf_page_index, clampf(im.rect.size.x * z / maxf(1.0, im.pdf_base_size.x), 0.5, 4.0))
			if pimg != null and not pimg.is_empty():
				im.texture = NoteImage.make_mipmapped_texture(pimg)
	_canvas._chunk_force_sync = true
	_host.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_canvas._commit_viewport_resize()
	# Highlights and ink are drawn into layers of their own first; give them time to arrive.
	for n in 2 if quick else 4:
		_canvas._refresh()
		busy.queue_redraw()
		await RenderingServer.frame_post_draw
	_canvas._chunk_force_sync = false
	var img := _host.get_texture().get_image()
	_host.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return img


# The dark twin of a page, if it has one. It is made on a worker thread.
func _dark_page(im: NoteImage, scale: float) -> bool:
	var path := im.pdf_global_path
	var page := im.pdf_page_index
	var look := _canvas._dark_look
	var stamp := _canvas._dark_stamp
	var got: Array = []
	var task := WorkerThreadPool.add_task(func(): got.append(PdfTwins.texture(PdfTwins.whole(path, page, scale, look, stamp), true)))
	while not WorkerThreadPool.is_task_completed(task):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)
	if got.is_empty() or got[0] == null:
		return false
	im.clear_dark()
	im.dark_stamp = stamp
	im.dark_tex = got[0]
	im.dark_scale = scale
	return true


func _cut_out(white: Image, black: Image) -> Image:
	if white == null or black == null or white.is_empty() or black.is_empty():
		return null
	var vp := SubViewport.new()
	vp.size = white.get_size()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D on_black : filter_nearest;
void fragment() {
	vec3 w = texture(TEXTURE, UV).rgb;
	vec3 b = texture(on_black, UV).rgb;
	vec3 d = w - b;
	float a = clamp(1.0 - min(d.r, min(d.g, d.b)), 0.0, 1.0);
	a = a < 0.006 ? 0.0 : a;
	// What it looks like on white is what counts: highlights are darker there than on black.
	COLOR = vec4(a > 0.0 ? clamp((w - vec3(1.0 - a)) / a, 0.0, 1.0) : vec3(0.0), a);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("on_black", ImageTexture.create_from_image(black))
	var t := TextureRect.new()
	t.texture = ImageTexture.create_from_image(white)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.material = m
	vp.add_child(t)
	add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var out := vp.get_texture().get_image()
	vp.queue_free()
	if out != null and out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	return out


func _write_svgs(dir: String, stem: String, po: Dictionary) -> Array:
	var into := {}
	var o := po.duplicate()
	o["into"] = into
	o["margin"] = 24.0
	var r: Dictionary = await load("res://pdf_exporter.gd").export_canvas_to_pdf(_canvas, dir.path_join("page.svg"), o)
	var made: Array = []
	if not bool(r["ok"]):
		return made
	var pages: Array = into["pages"]
	for i in pages.size():
		var fname := stem + (".svg" if pages.size() == 1 else " - %0*d.svg" % [str(pages.size()).length(), i + 1])
		var f := FileAccess.open(dir.path_join(fname), FileAccess.WRITE)
		if f == null:
			return []
		f.store_string(load("res://svg_writer.gd").make(into["objs"], pages[i]))
		f.close()
		made.append(fname)
	return made


## A picture of some things of the open note, or of everything in a place. Only these are drawn again, so
## the size of the note doesn't matter.
func picture_of(from: InkCanvas, only_selected: bool, area: Rect2, opts: Dictionary) -> Image:
	_open_host()
	quick = true
	_canvas.current_notebook = from.current_notebook
	_canvas.current_note = from.current_note
	for k: String in ["paper_color", "grid_type", "grid_spacing", "grid_color", "grid_line_scale"]:
		_canvas.set(k, from.get(k))
	_canvas._load_layers(from._serialize_layers(), from.active_layer_id)
	_canvas.margins.from_dict(from.margins.to_dict())
	for k: String in ["left", "right", "top", "bottom"]:
		_canvas.margins.set(k, from.margins.get(k))
	var clear := not bool(opts["background"])
	_canvas.set_dark_mode(from.dark_mode and not clear and not bool(opts["light"]))
	var r := area
	for it: Object in from.draw_order:
		var b: Rect2 = it.bounds if it is Stroke else it.get_bounds()
		if it is Stroke:
			if from.selected_strokes_map.has(it) if only_selected else (b.intersects(area) and not it.hidden):
				var st: Stroke = from._clone_stroke(it)
				_canvas.strokes.append(st)
				_canvas.draw_order.append(st)
				b = st.bounds
			else:
				continue
		elif it is NoteImage:
			if from.selected_images_map.has(it) if only_selected else b.intersects(area):
				var im := from._clone_image(it)
				_canvas.images.append(im)
				_canvas.draw_order.append(im)
			else:
				continue
		elif from.selected_texts_map.has(it) if only_selected else b.intersects(area):
			var t := from._clone_text(it)
			_canvas.texts.append(t)
			_canvas.draw_order.append(t)
		else:
			continue
		if only_selected:
			r = r.merge(b) if r.has_area() else b
	if only_selected:
		r = r.grow(6.0)
	_canvas._invalidate_render_batches()
	if _canvas.overlay != null:
		_canvas.overlay.visible = false
	var out: Image = null
	if clear:
		for k: String in ["left", "right", "top", "bottom"]:
			_canvas.margins.set(k, 0.0)
		_canvas.grid_type = InkCanvas.GridType.NONE
		_canvas.paper_color = Color.WHITE
		var white := await _take(r, float(opts["scale"]))
		_canvas.paper_color = Color.BLACK
		var black := await _take(r, float(opts["scale"]))
		out = await _cut_out(white, black)
	else:
		out = await _take(r, float(opts["scale"]))
	quick = false
	_close_host()
	return out


## A part of the open note as pictures. part: "selection", "page", "view" or "all"
func make_pictures(from: InkCanvas, part: String, opts: Dictionary, dir: String) -> Dictionary:
	var out := {"ok": false, "error": "", "files": [], "failed": []}
	notes.wait_pending_writes()
	var ex: GDScript = load("res://pdf_exporter.gd")
	var po := {"mode": opts.get("mode", "auto"), "include_background": opts.get("background", true), "force_light_mode": opts.get("light", true)}
	_open_host()
	if not _load_note(from.current_notebook, from.current_note):
		_close_host()
		out["error"] = "Nothing to export"
		return out
	if part == "selection":
		var r: Rect2 = from.selection_rect
		for list: Array in [_canvas.strokes, _canvas.images, _canvas.texts, _canvas.draw_order]:
			list.clear()
		for it: Object in from.draw_order:
			if it is Stroke and from.selected_strokes.has(it):
				var s: Stroke = from._clone_stroke(it)
				_canvas.strokes.append(s)
				_canvas.draw_order.append(s)
			elif it is NoteImage and from.selected_images.has(it):
				var im := from._clone_image(it)
				_canvas.images.append(im)
				_canvas.draw_order.append(im)
			elif it is NoteText and from.selected_texts.has(it):
				var t := from._clone_text(it)
				_canvas.texts.append(t)
				_canvas.draw_order.append(t)
		for it: Object in _canvas.draw_order:
			r = r.merge(it.bounds if it is Stroke else it.get_bounds())
		_canvas._invalidate_render_batches()
		po["areas"] = [r.grow(6.0)]
	elif part == "area":
		po["areas"] = [opts["area"]]
	elif part == "view":
		po["areas"] = [Rect2(from.origin, from.size / from.zoom)]
	elif part == "page":
		var mid := from.origin + from.size * 0.5 / from.zoom
		var best := Rect2()
		var least := INF
		for spec: Dictionary in ex._build_page_specs(_canvas, ex._compute_content_bounds(_canvas), str(po["mode"]), 24.0, po):
			var r: Rect2 = spec["world_rect"]
			var d := r.get_center().distance_to(mid) if not r.has_point(mid) else 0.0
			if d < least:
				least = d
				best = r
		po["areas"] = [best]
	var stem := from.current_note.validate_filename()
	var tick := func(done: float) -> bool: return await busy.tick(done, "")
	po["tick"] = tick
	var made: Array = await _write_svgs(dir, stem, po) if opts["format"] == "svg" else await _render_pages(dir, stem, po, float(opts.get("scale", 2.0)), tick)
	_close_host()
	for f: String in made:
		out["files"].append({"abs": dir.path_join(f), "rel": f})
	out["ok"] = not made.is_empty()
	if busy.cancelled:
		out["error"] = "cancelled"
	elif made.is_empty():
		out["error"] = "Nothing to export"
	return out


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
		if f.ends_with("/") or f.begins_with("/") or ".." in f.split("/") or f.contains(":") or f.get_file().begins_with("."):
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
