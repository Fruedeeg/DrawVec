class_name NPImporter
extends RefCounted

## Imports Notein / Touchnotes (.np) archive packages into an InkCanvas.

const PAGE_FOOTER_MAGIC := 0x1234
const TAG_PEN := 0x0134647c
const TAG_IMAGE := 0x0133f0e9          # shapes start with it as well
const A4_WIDTH := 1489.2687            # the usual page there, 2105 high
const LONG_SIDE := 2105.0
const MARK := 40.0                     # how finely pages are kept from running into each other


## Inspects a .np archive and reports whether it contains multiple notes or nested folders.
static func inspect_np_archive(np_path: String) -> Dictionary:
	var out := {
		"ok": false,
		"ncc_entries": PackedStringArray(),
		"nested_np_entries": PackedStringArray(),
		"is_bulk": false,
	}
	var global_path := ProjectSettings.globalize_path(np_path)
	if not FileAccess.file_exists(global_path):
		return out
	var zip := ZIPReader.new()
	if zip.open(global_path) != OK:
		return out
	var entries := zip.get_files()
	zip.close()

	var nccs: Array[String] = []
	var nested_nps: Array[String] = []
	for e in entries:
		if e.begins_with("__MACOSX/"):
			continue
		var lower := e.to_lower()
		if lower.ends_with(".ncc"):
			nccs.append(e)
		elif lower.ends_with(".np") and not e.ends_with("/"):
			nested_nps.append(e)
	nccs.sort()
	nested_nps.sort()

	var packed_nccs := PackedStringArray(nccs)
	var packed_nps := PackedStringArray(nested_nps)
	out["ok"] = true
	out["ncc_entries"] = packed_nccs
	out["nested_np_entries"] = packed_nps
	out["is_bulk"] = (
		packed_nccs.size() > 1
		or packed_nps.size() > 0
		or (packed_nccs.size() == 1 and packed_nccs[0].get_base_dir() != "")
	)
	return out


## Returns true if the archive holds multiple notes, subfolders, or nested .np packages.
## Whether a ZIP holds notes or PDFs to import
static func holds_files(zip_path: String) -> bool:
	var z := ZIPReader.new()
	if z.open(ProjectSettings.globalize_path(zip_path)) != OK:
		return false
	for e in z.get_files():
		if e.get_extension().to_lower() in ["np", "pdf", "ncc"] and not e.begins_with("__MACOSX/"):
			return true
	return false


## Puts files and folders into one archive, with the folders they are in. Returns how many there were.
static func pack(paths: PackedStringArray, to: String, tick := Callable()) -> int:
	var all: Array = []                  # [file, name inside]
	for p in paths:
		if DirAccess.dir_exists_absolute(p):
			var base := "" if paths.size() == 1 else p.trim_suffix("/").get_file() + "/"
			_walk(p, base, all, 0)
		elif p.get_extension().to_lower() in ["np", "pdf"]:
			all.append([p, p.get_file()])
	if all.is_empty():
		return 0
	var z := ZIPPacker.new()
	if z.open(to) != OK:
		return 0
	z.compression_level = 0
	for i in all.size():
		if tick.is_valid() and not await tick.call(float(i) / all.size(), str(all[i][1]).get_file()):
			break
		z.start_file(all[i][1])
		z.write_file(FileAccess.get_file_as_bytes(all[i][0]))
		z.close_file()
	z.close()
	return all.size()


static func _walk(dir: String, inside: String, out: Array, depth: int) -> void:
	if depth > 12 or out.size() > 5000:
		return
	for f in DirAccess.get_files_at(dir):
		if f.get_extension().to_lower() in ["np", "pdf"] and not f.begins_with("."):
			out.append([dir.path_join(f), inside + f])
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_walk(dir.path_join(d), inside + d + "/", out, depth + 1)


static func is_bulk_np(np_path: String) -> bool:
	var info := inspect_np_archive(np_path)
	return bool(info.get("is_bulk", false))


## Reads the embedded note title from a .np archive without importing its contents.
static func peek_note_title(np_path: String) -> String:
	var global_path := ProjectSettings.globalize_path(np_path)
	if not FileAccess.file_exists(global_path):
		return np_path.get_file().get_basename()
	var zip := ZIPReader.new()
	if zip.open(global_path) != OK:
		return np_path.get_file().get_basename()
	var entries := zip.get_files()
	var ncc_entry := _find_ncc_entry(entries)
	if ncc_entry != "":
		var info := _extract_ncc_info(zip.read_file(ncc_entry))
		var nm := str(info.get("name", "")).strip_edges()
		if nm != "":
			zip.close()
			return nm
		var rp := _find_res_prefix(ncc_entry, entries)
		for e in entries:
			if (rp == "" or e.begins_with(rp)) and e.ends_with(".note"):
				var base := e.get_file().get_basename().strip_edges()
				if base != "":
					zip.close()
					return base
	else:
		for e in entries:
			if e.ends_with(".note"):
				var base := e.get_file().get_basename().strip_edges()
				if base != "":
					zip.close()
					return base
	zip.close()
	return np_path.get_file().get_basename()


## Imports a single-note .np archive (pages, strokes, images, and optional embedded PDF) into canvas.
static func import_np_into_canvas(canvas: InkCanvas, np_path: String) -> Dictionary:
	var res := {
		"ok": false,
		"title": np_path.get_file().get_basename(),
		"created_at": 0.0,
		"pages": 0,
		"strokes": 0,
		"images": 0,
		"pdf_pages": 0,
		"content_bounds": Rect2(),
		"error": "",
	}
	if canvas == null:
		res["error"] = "No active canvas"
		return res
	var global_path := ProjectSettings.globalize_path(np_path)
	if not FileAccess.file_exists(global_path):
		res["error"] = "File not found: " + np_path
		return res

	var zip := ZIPReader.new()
	var open_err := zip.open(global_path)
	if open_err != OK:
		res["error"] = "Could not open ZIP archive (%d)" % open_err
		return res

	var entries := zip.get_files()
	var entry_set := {}
	for e in entries:
		entry_set[e] = true
	var ncc_entry := _find_ncc_entry(entries)
	res = import_np_note_from_zip(canvas, zip, entries, entry_set, ncc_entry)
	if str(res.get("title", "")).is_empty():
		res["title"] = np_path.get_file().get_basename()
	zip.close()
	canvas._invalidate_render_batches()
	canvas._refresh()
	return res


## Imports one note (identified by ncc_entry) from an already-open ZIPReader into canvas.
static func import_np_note_from_zip(
	canvas: InkCanvas,
	zip: ZIPReader,
	all_entries: PackedStringArray,
	entry_set: Dictionary,
	ncc_entry: String
) -> Dictionary:
	var res := {
		"ok": false,
		"title": ncc_entry.get_file().get_basename() if ncc_entry != "" else "",
		"created_at": 0.0,
		"pages": 0,
		"strokes": 0,
		"images": 0,
		"pdf_pages": 0,
		"content_bounds": Rect2(),
		"error": "",
	}
	if canvas == null or zip == null:
		res["error"] = "Invalid canvas or archive"
		return res

	var ncc_info := {}
	if ncc_entry != "" and entry_set.has(ncc_entry):
		ncc_info = _extract_ncc_info(zip.read_file(ncc_entry))

	var raw_date := float(ncc_info.get("date", 0.0))
	if raw_date > 1e11:
		raw_date *= 0.001
	if raw_date > 0.0:
		res["created_at"] = raw_date

	var res_prefix := _find_res_prefix(ncc_entry, all_entries)
	var note_entries := PackedStringArray()
	if res_prefix != "":
		for e in all_entries:
			if e.begins_with(res_prefix):
				note_entries.append(e)
	elif ncc_entry == "":
		note_entries = all_entries

	var ncc_title := str(ncc_info.get("name", "")).strip_edges()
	if ncc_title != "":
		res["title"] = ncc_title
	else:
		for e in note_entries:
			if e.ends_with(".note"):
				var b := e.get_file().get_basename().strip_edges()
				if b != "":
					res["title"] = b
					break

	var assets_dir := canvas._get_note_assets_dir()
	var assets_rel := canvas._get_note_assets_rel_dir()
	if not DirAccess.dir_exists_absolute(assets_dir):
		DirAccess.make_dir_recursive_absolute(assets_dir)

	var file_stamp := "%d_%d" % [Time.get_unix_time_from_system(), Time.get_ticks_usec() % 100000]

	# 1. The PDF. Its pages get their place later, next to the pages in between that aren't from it.
	var pdf_items := {}
	var pdf_entry := _find_pdf_entry(note_entries, res_prefix, str(ncc_info.get("pdf", "")))
	if pdf_entry != "":
		var pdf_bytes := zip.read_file(pdf_entry)
		if not pdf_bytes.is_empty():
			var pdf_name := "_np_import_%s.pdf" % file_stamp
			var dest_pdf := assets_dir.path_join(pdf_name)
			var f := FileAccess.open(ProjectSettings.globalize_path(dest_pdf), FileAccess.WRITE)
			if f != null:
				f.store_buffer(pdf_bytes)
				f.close()
				var before_count := canvas.images.size()
				var undo_count := canvas.undo_stack.size()
				canvas.import_pdf_file(dest_pdf)
				canvas.selected_images.clear()
				canvas._recalculate_selection_bounds()
				canvas.undo_stack.resize(undo_count)
				for i in range(before_count, canvas.images.size()):
					pdf_items[canvas.images[i].pdf_page_index] = canvas.images[i]
				canvas.images.resize(before_count)
				for item: NoteImage in pdf_items.values():
					canvas.draw_order.erase(item)

	# 2. The pages in the order the note has them. Those never written on have no file of their own.
	var pages := _collect_pages(zip, note_entries, entry_set, res_prefix, ncc_info.get("pageList", []), pdf_items)
	var num_pages := pages.size()
	var target_w := clampf(canvas.pdf_page_width, 300.0, 2000.0)
	var usual_w := _usual_width(pages, not pdf_items.is_empty())
	for p: Dictionary in pages:
		# PDF pages are all equally wide here. Pages turned sideways between upright ones keep their size.
		var w: float = p["w"]
		p["k"] = target_w / (w if absf(w / usual_w - 1.0) < 0.25 else usual_w)
		# Around the middle with a PDF, else from the corner, where the pattern of the paper starts.
		p["at"] = Vector2(-w * p["k"] * 0.5 if not pdf_items.is_empty() else 0.0, 0.0)
	_apply_background_of(canvas, pages)
	# The room for notes beside the pages, as parts of their width
	if not pdf_items.is_empty():
		var left := clampf(float(ncc_info.get("extendLeft", 0.0)), 0.0, 4.0)
		var right := clampf(float(ncc_info.get("extendRight", 0.0)), 0.0, 4.0)
		if left > 0.005 or right > 0.005:
			canvas.margins.left = left
			canvas.margins.right = right
			canvas.margins.color = canvas.paper_color
			canvas.margins.pattern = canvas.margins.LIKE_PAGE
			canvas.margins.laid = canvas.margins.now_laid()
			res["margins"] = Vector2(left, right)

	# 3. What is on them
	_for_each_page(num_pages, func(pi: int) -> void:
		var p: Dictionary = pages[pi]
		if p["data"] != null:
			p["got"] = _decode_np_page_worker(p["data"], p["id"], p["at"], p["k"])
			p["data"] = null
	)

	var img_counter := 0
	for p: Dictionary in pages:
		var got: Dictionary = p.get("got", {})
		for chunk: PackedByteArray in got.get("image_jobs", []):
			img_counter += 1
			var img_item := _decode_image_chunk(
				chunk, zip, note_entries, entry_set, res_prefix, p["id"],
				assets_dir, assets_rel, "%s_%d" % [file_stamp, img_counter],
				p["at"], p["k"], p["k"]
			)
			got["images"].append(img_item)

	# 4. From top to bottom. Notes can reach past the edge of their page: then there is more room, so
	# that they don't end up in what belongs to the next one.
	var gap := clampf(canvas.pdf_page_gap, 0.0, 200.0)
	var step := canvas.grid_spacing if canvas.grid_type != InkCanvas.GridType.NONE else 0.0
	var floor_at := {}
	var y := 0.0
	var first := true
	for p: Dictionary in pages:
		var rect := Rect2(p["at"], Vector2(p["w"], p["h"]) * float(p["k"]))
		p["rect"] = rect
		var edge := _edges(rect, p.get("got", {}))
		if not first:
			for col: int in edge:
				if floor_at.has(col):
					y = maxf(y, floor_at[col] - edge[col].x + 6.0)
		if step > 0.0:
			y = ceilf(y / step - 0.001) * step
		p["y"] = y
		for col: int in edge:
			floor_at[col] = maxf(floor_at.get(col, -INF), y + edge[col].y)
		y += rect.size.y + gap
		first = false
	_for_each_page(num_pages, func(pi: int) -> void:
		var p: Dictionary = pages[pi]
		var by := Vector2(0.0, p["y"])
		if by.y != 0.0:
			for st: Stroke in p.get("got", {}).get("strokes", []):
				st.translate(by)
	)

	# 5. Into the note
	var content_bounds := Rect2()
	var used := {}
	for p: Dictionary in pages:
		p["rect"].position.y += p["y"]
		var item: NoteImage = pdf_items.get(p["doc"])
		if item != null:
			if used.has(item):
				item = _same_page(item)
			used[item] = true
			item.rect = p["rect"]
			canvas.images.append(item)
			canvas.draw_order.append(item)
			res["pdf_pages"] = int(res["pdf_pages"]) + 1
			content_bounds = item.rect if not content_bounds.has_area() else content_bounds.merge(item.rect)
	for p: Dictionary in pages:
		res["pages"] = int(res["pages"]) + 1
		var got: Dictionary = p.get("got", {})
		if got.is_empty():
			continue
		var si_cur := 0
		var ii_cur := 0
		for ot: int in got["order"]:
			var ib: Rect2
			if ot == 0:
				var st_obj: Stroke = got["strokes"][si_cur]
				si_cur += 1
				canvas.strokes.append(st_obj)
				canvas.draw_order.append(st_obj)
				res["strokes"] = int(res["strokes"]) + 1
				ib = st_obj.bounds
			else:
				var img_item: NoteImage = got["images"][ii_cur]
				ii_cur += 1
				if img_item == null:
					continue
				img_item.rect.position.y += p["y"]
				canvas.images.append(img_item)
				canvas.draw_order.append(img_item)
				res["images"] = int(res["images"]) + 1
				ib = img_item.get_bounds()
			content_bounds = ib if not content_bounds.has_area() else content_bounds.merge(ib)

	res["start"] = _where_to_start(canvas, pages)
	res["content_bounds"] = content_bounds
	res["ok"] = (int(res["pages"]) > 0 or int(res["pdf_pages"]) > 0)
	if int(res["strokes"]) > 0 or int(res["images"]) > 0 or int(res["pdf_pages"]) > 0 or int(res["pages"]) > 0:
		canvas.mark_content_dirty()
	return res


static func _for_each_page(n: int, what: Callable) -> void:
	if n > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(what, n, -1, true))
	elif n == 1:
		what.call(0)


# {id, w, h, doc (page of the PDF or -1), meta, data} for each page of the note.
static func _collect_pages(zip: ZIPReader, entries: PackedStringArray, entry_set: Dictionary, res_prefix: String, page_list: Variant, pdf_items: Dictionary) -> Array[Dictionary]:
	var ids := PackedStringArray()
	var files := {}
	for e in entries:
		if e.ends_with(".p"):
			files[e.get_file().get_basename()] = e
	if page_list is Array:
		for id: Variant in page_list:
			ids.append(str(id))
	var doc_of := {}
	var usn: Variant = _read_json(zip, entry_set, res_prefix + "page_usn.json")
	if usn is Dictionary and usn.get("infos") is Array:
		for u: Variant in usn["infos"]:
			if u is Dictionary and u.get("di") != null:
				doc_of[str(u.get("id", ""))] = int(u["di"])
	var size_of := {}
	var sizes: Variant = _read_json(zip, entry_set, res_prefix + "doc")
	if sizes is Dictionary and sizes.get("pages") is Array:
		for u: Variant in sizes["pages"]:
			if u is Dictionary and float(u.get("width", -1.0)) > 0.0 and float(u.get("height", -1.0)) > 0.0:
				size_of[str(u.get("id", ""))] = Vector2(float(u["width"]), float(u["height"]))
	if ids.is_empty():
		# Without a list there is nothing to tell pages in use from deleted ones.
		var names := files.keys()
		names.sort()
		ids = PackedStringArray(names)

	var out: Array[Dictionary] = []
	var docs := {}
	for no in ids.size():
		var id := ids[no]
		var meta := {}
		var data: Variant = null
		if files.has(id):
			data = zip.read_file(files[id])
			meta = _parse_page_file(data, false).get("meta", {})
			if meta.is_empty():
				data = null
		var doc: int = doc_of.get(id, -1)
		if meta.get("docIndex") != null:
			doc = int(meta["docIndex"])
		elif not meta.is_empty():
			doc = -1
		elif not doc_of.has(id) and pdf_items.has(no):
			doc = no
		if not pdf_items.has(doc):
			doc = -1
		if doc < 0 and data == null and not files.has(id) and not doc_of.has(id):
			continue
		docs[doc] = true
		var sz := Vector2(float(meta.get("width", 0.0)), float(meta.get("height", 0.0)))
		if sz.x <= 0.0 or sz.y <= 0.0:
			sz = size_of.get(id, Vector2.ZERO)
		if (sz.x <= 0.0 or sz.y <= 0.0) and doc >= 0:
			sz = pdf_items[doc].pdf_base_size
			sz *= maxf(1.0, LONG_SIDE / maxf(1.0, maxf(sz.x, sz.y)))
		if sz.x <= 0.0 or sz.y <= 0.0:
			sz = Vector2(A4_WIDTH, LONG_SIDE)
		out.append({"id": id, "w": sz.x, "h": sz.y, "doc": doc, "meta": meta, "data": data})
	if out.is_empty() or (page_list as Array if page_list is Array else []).is_empty():
		for doc: int in pdf_items:
			if not docs.has(doc):
				var sz: Vector2 = pdf_items[doc].pdf_base_size
				sz *= maxf(1.0, LONG_SIDE / maxf(1.0, maxf(sz.x, sz.y)))
				out.append({"id": "", "w": sz.x, "h": sz.y, "doc": doc, "meta": {}, "data": null})
	return out


static func _read_json(zip: ZIPReader, entry_set: Dictionary, entry: String) -> Variant:
	return JSON.parse_string(zip.read_file(entry).get_string_from_utf8()) if entry_set.has(entry) else null


static func _usual_width(pages: Array[Dictionary], with_pdf: bool) -> float:
	var n := {}
	for p: Dictionary in pages:
		if not with_pdf or p["doc"] >= 0:
			var w := roundf(p["w"] if with_pdf else minf(p["w"], p["h"]))
			n[w] = n.get(w, 0) + 1
	var best := 0.0
	for w: float in n:
		if best == 0.0 or n[w] > n[best]:
			best = w
	return best if best > 0.0 else A4_WIDTH


# How far a page and what is on it reach up and down, in strips: {strip: Vector2(top, bottom)}
static func _edges(rect: Rect2, got: Dictionary) -> Dictionary:
	var out := {}
	_reach(out, rect)
	if not got.is_empty():
		for st: Stroke in got["strokes"]:
			if not rect.encloses(st.bounds):
				_reach(out, st.bounds)
		for img: NoteImage in got["images"]:
			if img != null:
				_reach(out, img.get_bounds())
	return out


static func _reach(out: Dictionary, b: Rect2) -> void:
	for col in range(floori(b.position.x / MARK), floori(b.end.x / MARK) + 1):
		var was: Vector2 = out.get(col, Vector2(INF, -INF))
		out[col] = Vector2(minf(was.x, b.position.y), maxf(was.y, b.end.y))


# A page of the PDF that is in the note more than once.
static func _same_page(of: NoteImage) -> NoteImage:
	var item := NoteImage.new()
	for k: String in ["is_pdf_page", "pdf_page_index", "pdf_doc_id", "rel_path", "pdf_global_path", "pdf_base_size", "texture"]:
		item.set(k, of.get(k))
	return item


# Where the note opens: at its first page, or at what is written topmost if that is somewhere else.
static func _where_to_start(canvas: InkCanvas, pages: Array[Dictionary]) -> Vector2:
	if pages.is_empty():
		return Vector2.ZERO
	var r: Rect2 = pages[0]["rect"]
	if pages[0]["doc"] < 0:
		var top := Rect2()
		for st: Stroke in canvas.strokes:
			if st.bounds.intersects(r):
				return r.position
			if not top.has_area() or st.bounds.position.y < top.position.y:
				top = st.bounds
		if top.has_area():
			return top.position
	return r.position


## Imports a bulk .np archive (multiple notes and optional nested subfolders / .np files) into NotesManager.
static func import_bulk_np(notes_manager: NotesManager, np_path: String, parent_folder: String = "", _use_archive_subfolder: bool = true, tick := Callable(), title := "") -> Dictionary:
	var out := {
		"ok": false,
		"root_folder": "",
		"notes_imported": 0,
		"folders": [],
		"strokes": 0,
		"images": 0,
		"pdf_pages": 0,
		"error": "",
	}
	if notes_manager == null:
		out["error"] = "No NotesManager"
		return out
	var global_path := ProjectSettings.globalize_path(np_path)
	if not FileAccess.file_exists(global_path):
		out["error"] = "File not found: " + np_path
		return out

	var zip := ZIPReader.new()
	var open_err := zip.open(global_path)
	if open_err != OK:
		out["error"] = "Could not open ZIP archive (%d)" % open_err
		return out

	var clean_parent := notes_manager.sanitize_folder_path(parent_folder) if parent_folder.strip_edges() != "" else NotesManager.DEFAULT_FOLDER
	var archive_folder := notes_manager.sanitize_name(title if title != "" else np_path.get_file().get_basename())
	var bulk_root := notes_manager.sanitize_folder_path(clean_parent + "/" + archive_folder) if _use_archive_subfolder else clean_parent
	var bulk_root_dir := notes_manager.get_folder_dir(bulk_root)
	if not DirAccess.dir_exists_absolute(bulk_root_dir):
		DirAccess.make_dir_recursive_absolute(bulk_root_dir)
	out["root_folder"] = bulk_root

	var entries := zip.get_files()
	var entry_set := {}
	var nccs: Array[String] = []
	var nested_nps: Array[String] = []
	for e in entries:
		entry_set[e] = true
		if e.begins_with("__MACOSX/"):
			continue
		var lower := e.to_lower()
		if lower.ends_with(".ncc"):
			nccs.append(e)
		elif (lower.ends_with(".np") or lower.ends_with(".pdf") and not lower.contains(".note") and not lower.contains("/res/")) and not e.ends_with("/"):
			nested_nps.append(e)
	nccs.sort()
	nested_nps.sort()
	if not nccs.is_empty():
		# PDFs beside the notes of an archive belong to these.
		nested_nps = nested_nps.filter(func(e: String) -> bool: return e.to_lower().ends_with(".np"))

	var folders_seen := {}
	folders_seen[bulk_root] = true

	var tmp_canvas := InkCanvas.new()
	tmp_canvas.notes_manager = notes_manager
	tmp_canvas.auto_select_inserted = false

	# A backup of the whole app has all notes side by side and says elsewhere which folders they belong to.
	var places := _backup_folders(notes_manager, zip, entries)
	for sub: String in places["folders"]:
		var made := notes_manager.sanitize_folder_path(bulk_root + "/" + sub)
		DirAccess.make_dir_recursive_absolute(notes_manager.get_folder_dir(made))
		folders_seen[made] = true

	var ncc_no := 0
	for ncc_entry in nccs:
		if tick.is_valid() and not await tick.call(float(ncc_no) / nccs.size(), "Note %d of %d" % [ncc_no + 1, nccs.size()]):
			break
		ncc_no += 1
		var rel_dir: String = places["notes"].get(ncc_entry, "" if places["known"] else ncc_entry.get_base_dir())
		var target_folder := bulk_root if rel_dir == "" else notes_manager.sanitize_folder_path(bulk_root + "/" + rel_dir)
		var folder_abs := notes_manager.get_folder_dir(target_folder)
		if not DirAccess.dir_exists_absolute(folder_abs):
			DirAccess.make_dir_recursive_absolute(folder_abs)
		folders_seen[target_folder] = true

		# Peek title inside this note's .ncc / .note before finalizing asset directory name
		var ncc_info := _extract_ncc_info(zip.read_file(ncc_entry))
		var raw_title := str(ncc_info.get("name", "")).strip_edges()
		if raw_title == "":
			var rp := _find_res_prefix(ncc_entry, entries)
			for e in entries:
				if (rp == "" or e.begins_with(rp)) and e.ends_with(".note"):
					raw_title = e.get_file().get_basename().strip_edges()
					if raw_title != "":
						break
		if raw_title == "":
			raw_title = ncc_entry.get_file().get_basename()

		var base_title := notes_manager.sanitize_name(raw_title)
		var unique_title := _unique_note_title(notes_manager, target_folder, base_title)

		_reset_canvas_for_np_import(tmp_canvas, target_folder, unique_title)
		var note_res := import_np_note_from_zip(tmp_canvas, zip, entries, entry_set, ncc_entry)
		if not bool(note_res.get("ok", false)):
			continue

		tmp_canvas.zoom = 0.8
		tmp_canvas.origin = note_res.get("start", Vector2.ZERO) - Vector2(40.0, 40.0)
		tmp_canvas.save_notes()
		notes_manager.ensure_note_created(target_folder, unique_title)
		var created_at := float(note_res.get("created_at", 0.0))
		if created_at > 0.0:
			notes_manager.set_note_created_at(target_folder, unique_title, created_at)

		out["notes_imported"] = int(out["notes_imported"]) + 1
		out["strokes"] = int(out["strokes"]) + int(note_res.get("strokes", 0))
		out["images"] = int(out["images"]) + int(note_res.get("images", 0))
		out["pdf_pages"] = int(out["pdf_pages"]) + int(note_res.get("pdf_pages", 0))

	# Support nested .np archives stored inside subfolders of a zip archive
	if not nested_nps.is_empty():
		var tmp_dir := OS.get_cache_dir()
		if tmp_dir.is_empty():
			tmp_dir = ProjectSettings.globalize_path("user://")
		var nested_no := 0
		for nested_entry in nested_nps:
			if tick.is_valid() and not await tick.call(float(nested_no) / nested_nps.size(), nested_entry.get_file().get_basename()):
				break
			nested_no += 1
			var np_bytes := zip.read_file(nested_entry)
			if np_bytes.is_empty():
				continue
			var rel_dir := nested_entry.get_base_dir()
			var target_parent := bulk_root if rel_dir == "" else notes_manager.sanitize_folder_path(bulk_root + "/" + rel_dir)
			var parent_abs := notes_manager.get_folder_dir(target_parent)
			if not DirAccess.dir_exists_absolute(parent_abs):
				DirAccess.make_dir_recursive_absolute(parent_abs)
			folders_seen[target_parent] = true

			var tmp_np := tmp_dir.path_join("_nested_%d_%s" % [Time.get_ticks_usec() % 100000, nested_entry.get_file()])
			var nf := FileAccess.open(tmp_np, FileAccess.WRITE)
			if nf == null:
				continue
			nf.store_buffer(np_bytes)
			nf.close()

			if nested_entry.to_lower().ends_with(".pdf"):
				var pdf_title := _unique_note_title(notes_manager, target_parent, notes_manager.sanitize_name(nested_entry.get_file().get_basename()))
				var named := tmp_dir.path_join(nested_entry.get_file())
				DirAccess.rename_absolute(tmp_np, named)
				_reset_canvas_for_np_import(tmp_canvas, target_parent, pdf_title)
				tmp_canvas.import_pdf_file(named)
				tmp_canvas.zoom = 0.8
				if not tmp_canvas.images.is_empty():
					tmp_canvas.save_notes()
					notes_manager.ensure_note_created(target_parent, pdf_title)
					out["notes_imported"] = int(out["notes_imported"]) + 1
					out["pdf_pages"] = int(out["pdf_pages"]) + tmp_canvas.images.size()
				DirAccess.remove_absolute(named)
				continue
			if is_bulk_np(tmp_np):
				var sub_res: Dictionary = await import_bulk_np(notes_manager, tmp_np, target_parent, true, tick, nested_entry.get_file().get_basename())
				if bool(sub_res.get("ok", false)):
					out["notes_imported"] = int(out["notes_imported"]) + int(sub_res.get("notes_imported", 0))
					out["strokes"] = int(out["strokes"]) + int(sub_res.get("strokes", 0))
					out["images"] = int(out["images"]) + int(sub_res.get("images", 0))
					out["pdf_pages"] = int(out["pdf_pages"]) + int(sub_res.get("pdf_pages", 0))
					for sf in sub_res.get("folders", []):
						folders_seen[str(sf)] = true
			else:
				var raw_sub := peek_note_title(tmp_np)
				var unique_sub := _unique_note_title(notes_manager, target_parent, notes_manager.sanitize_name(raw_sub))
				_reset_canvas_for_np_import(tmp_canvas, target_parent, unique_sub)
				var sub_note := import_np_into_canvas(tmp_canvas, tmp_np)
				if bool(sub_note.get("ok", false)):
					tmp_canvas.zoom = 0.8
					tmp_canvas.origin = sub_note.get("start", Vector2.ZERO) - Vector2(40.0, 40.0)
					tmp_canvas.save_notes()
					notes_manager.ensure_note_created(target_parent, unique_sub)
					var sub_ts := float(sub_note.get("created_at", 0.0))
					if sub_ts > 0.0:
						notes_manager.set_note_created_at(target_parent, unique_sub, sub_ts)
					out["notes_imported"] = int(out["notes_imported"]) + 1
					out["strokes"] = int(out["strokes"]) + int(sub_note.get("strokes", 0))
					out["images"] = int(out["images"]) + int(sub_note.get("images", 0))
					out["pdf_pages"] = int(out["pdf_pages"]) + int(sub_note.get("pdf_pages", 0))

			DirAccess.remove_absolute(tmp_np)

	tmp_canvas.free()
	zip.close()

	var folder_list: Array[String] = []
	for fk in folders_seen.keys():
		folder_list.append(str(fk))
	folder_list.sort()
	out["folders"] = folder_list
	out["ok"] = int(out["notes_imported"]) > 0
	return out


const DELETED := "Recently Deleted"     # where notes from the trash of a backup go


## Which folder each note of a backup was in, from its pathinfo.json: a list of all folders and notes, each with the id of
## the folder it is in. {"known": whether there is such a list, "folders": [path], "notes": {entry of the .ncc: path}}
static func _backup_folders(notes_manager: NotesManager, zip: ZIPReader, entries: PackedStringArray) -> Dictionary:
	var out := {"known": false, "folders": [], "notes": {}}
	# Two copies from the last times it was written lie beside it.
	for file: String in ["pathinfo.json", "pathinfo.json.tmp2", "pathinfo.json.tmp"]:
		for e in entries:
			if out["known"] or e != "pathinfo/" + file and not e.ends_with("/pathinfo/" + file) or e.begins_with("__MACOSX/"):
				continue
			var json := JSON.new()
			if json.parse(zip.read_file(e).get_string_from_utf8()) != OK or not json.data is Dictionary or not json.data.get("infos") is Array:
				continue
			var by_id := {}
			for x: Variant in json.data["infos"]:
				if x is Dictionary and str(x.get("id", "")) != "":
					by_id[str(x["id"])] = x
			var base := e.get_base_dir().get_base_dir()
			for x: Dictionary in by_id.values():
				var is_note := str(x.get("n", "")).to_lower().ends_with(".ncc")
				var deleted := _is_true(x.get("rcl")) or _is_true(x.get("del"))
				var path := PackedStringArray()
				# From the note or folder up to the one that holds them all, which has no folder itself
				var at: Dictionary = by_id.get(str(x.get("pid", "")), {}) if is_note else x
				var seen := {}
				while str(at.get("pid", "")) != "":
					if seen.has(at["id"]):
						path.clear()      # a damaged list that goes in circles
						break
					seen[at["id"]] = true
					deleted = deleted or _is_true(at.get("rcl")) or _is_true(at.get("del"))
					path.insert(0, notes_manager.sanitize_name(str(at.get("n", ""))))
					at = by_id.get(str(at["pid"]), {})
				var where := DELETED if deleted else "/".join(path)
				if is_note:
					out["notes"][base.path_join(str(x.get("path", "")).trim_prefix("/"))] = where
				elif where != "" and not deleted and not out["folders"].has(where):
					out["folders"].append(where)
			out["known"] = not out["notes"].is_empty()
	return out


static func _is_true(v: Variant) -> bool:
	return v is bool and v or (v is float or v is int) and v != 0


static func _unique_note_title(notes_manager: NotesManager, folder: String, base_title: String) -> String:
	var candidate := base_title if base_title != "" else "Untitled"
	if not FileAccess.file_exists(notes_manager.get_note_path(folder, candidate)):
		return candidate
	var n := 2
	while FileAccess.file_exists(notes_manager.get_note_path(folder, "%s (%d)" % [candidate, n])):
		n += 1
	return "%s (%d)" % [candidate, n]


static func _reset_canvas_for_np_import(canvas: InkCanvas, folder: String, title: String) -> void:
	canvas.strokes.clear()
	canvas.images.clear()
	canvas.texts.clear()
	canvas.draw_order.clear()
	canvas.undo_stack.clear()
	canvas.redo_stack.clear()
	canvas._reset_layers_default()
	canvas.selected_strokes.clear()
	canvas.selected_images.clear()
	canvas.selected_texts.clear()
	canvas.paper_color = Color(0.98, 0.97, 0.94)
	canvas.grid_type = InkCanvas.GridType.NONE
	canvas.grid_spacing = 32.0
	canvas.grid_color = Color(0.62, 0.62, 0.66, 0.45)
	canvas.origin = Vector2.ZERO
	canvas.zoom = 0.8
	canvas.current_notebook = folder
	canvas.current_note = title


static func _find_ncc_entry(entries: PackedStringArray) -> String:
	var best := ""
	for e in entries:
		if e.ends_with(".ncc"):
			if best == "" or e.length() < best.length():
				best = e
	return best


static func _find_res_prefix(ncc_entry: String, entries: PackedStringArray) -> String:
	if ncc_entry != "":
		var base_dir := ncc_entry.get_base_dir()
		var stem := ncc_entry.get_file().get_basename()
		var exact := (base_dir + "/" if base_dir != "" else "") + stem + "__res__/"
		for e in entries:
			if e.begins_with(exact):
				return exact
		return exact
	for e in entries:
		var idx := e.find("__res__/")
		if idx != -1:
			return e.substr(0, idx + 8)
	return ""


static func _find_pdf_entry(entries: PackedStringArray, res_prefix: String, ncc_pdf_name: String) -> String:
	if ncc_pdf_name != "":
		var candidate := res_prefix + ncc_pdf_name
		for e in entries:
			if e == candidate:
				return e
		for e in entries:
			if e.get_file() == ncc_pdf_name and e.to_lower().ends_with(".pdf"):
				return e
	for e in entries:
		if (res_prefix == "" or e.begins_with(res_prefix)) and e.to_lower().ends_with(".pdf"):
			return e
	for e in entries:
		if e.to_lower().ends_with(".pdf"):
			return e
	return ""


# The blocks in it are json, each with its length in front.
static func _extract_ncc_info(ncc_bytes: PackedByteArray) -> Dictionary:
	var out := {}
	var n := ncc_bytes.size()
	var at := 4
	while at < n:
		at = ncc_bytes.find(0x7B, at)
		if at < 0:
			break
		var size := (ncc_bytes[at - 4] << 24) | (ncc_bytes[at - 3] << 16) | (ncc_bytes[at - 2] << 8) | ncc_bytes[at - 1]
		if size > 1 and at + size <= n and ncc_bytes[at + size - 1] == 0x7D:
			var d: Variant = JSON.parse_string(ncc_bytes.slice(at, at + size).get_string_from_utf8())
			if d is Dictionary:
				_take_info(out, d)
				at += size
				continue
		at += 1
	if out.has("pageList") or out.has("name"):
		return out
	# Without lengths: from brace to brace.
	var text := ncc_bytes.get_string_from_utf8()
	var i := 0
	while i < text.length():
		var start := text.find("{", i)
		if start == -1:
			break
		var end_idx := _find_matching_brace(text, start)
		if end_idx == -1:
			i = start + 1
			continue
		var parsed: Variant = JSON.parse_string(text.substr(start, end_idx - start + 1))
		if parsed is Dictionary:
			_take_info(out, parsed)
		i = end_idx + 1
	return out


# What comes later in the file is newer.
static func _take_info(out: Dictionary, d: Dictionary) -> void:
	for k: String in ["name", "pdf", "pageList", "date", "extendLeft", "extendRight"]:
		if d.has(k):
			out[k] = d[k]


static func _find_matching_brace(text: String, open_pos: int) -> int:
	var depth := 0
	var in_str := false
	var escaped := false
	var n := text.length()
	for idx in range(open_pos, n):
		var ch := text[idx]
		if escaped:
			escaped = false
			continue
		if ch == "\\" and in_str:
			escaped = true
			continue
		if ch == "\"":
			in_str = not in_str
			continue
		if in_str:
			continue
		if ch == "{":
			depth += 1
		elif ch == "}":
			depth -= 1
			if depth == 0:
				return idx
	return -1


static func _parse_page_file(data: PackedByteArray, with_items := true) -> Dictionary:
	if data.size() < 20:
		return {}
	var sp := StreamPeerBuffer.new()
	sp.big_endian = true
	sp.data_array = data
	sp.seek(data.size() - 16)
	var _ver := sp.get_u32()
	var idx_off := sp.get_u32()
	var meta_off := sp.get_u32()
	var magic := sp.get_u32()
	if magic != PAGE_FOOTER_MAGIC:
		return {}

	var idx_var = _read_len_json(sp, idx_off, data.size()) if with_items else {}
	var meta_var = _read_len_json(sp, meta_off, data.size())
	if not (idx_var is Dictionary) or not (meta_var is Dictionary):
		return {}
	return {
		"idx": idx_var,
		"meta": meta_var,
	}


static func _read_len_json(sp: StreamPeerBuffer, offset: int, total_size: int) -> Variant:
	if offset < 0 or offset + 4 > total_size:
		return null
	sp.seek(offset)
	var jlen := sp.get_u32()
	if jlen <= 0 or offset + 4 + jlen > total_size:
		return null
	var raw := sp.get_data(jlen)
	if int(raw[0]) != OK:
		return null
	var jbytes: PackedByteArray = raw[1]
	return JSON.parse_string(jbytes.get_string_from_utf8())


static func _argb_int_to_color(val: int) -> Color:
	var a := (val >> 24) & 0xFF
	var r := (val >> 16) & 0xFF
	var g := (val >> 8) & 0xFF
	var b := val & 0xFF
	return Color.from_rgba8(r, g, b, a)


# One look for the whole note: the one most of its own pages have.
static func _apply_background_of(canvas: InkCanvas, pages: Array[Dictionary]) -> void:
	var n := {}
	var best := {}
	for p: Dictionary in pages:
		var meta: Dictionary = p["meta"]
		if meta.is_empty():
			continue
		var key := [int(meta.get("backgroundMode", 3)), int(meta.get("backgroundColor", -1))]
		# A pattern on inserted pages would also show around the pages of the PDF.
		n[key] = n.get(key, 0) + 1
		if best.is_empty() or n[key] > best["n"]:
			best = {"n": n[key], "p": p}
	if not best.is_empty():
		_apply_page_background(canvas, best["p"]["meta"], best["p"]["k"])


static func _apply_page_background(canvas: InkCanvas, meta: Dictionary, k: float) -> void:
	if meta.has("backgroundColor"):
		var bg := _argb_int_to_color(int(meta["backgroundColor"]))
		if bg.a > 0.05:
			canvas.paper_color = Color(bg.r, bg.g, bg.b, 1.0)
	if meta.has("backgroundGridColor"):
		var gc := _argb_int_to_color(int(meta["backgroundGridColor"]))
		if gc.a <= 0.01:
			gc.a = 0.42
		canvas.grid_color = gc
	match int(meta.get("backgroundMode", 3)):
		0:
			canvas.grid_type = InkCanvas.GridType.GRID
		1:
			canvas.grid_type = InkCanvas.GridType.LINES
		2:
			canvas.grid_type = InkCanvas.GridType.DOTS
		_:
			canvas.grid_type = InkCanvas.GridType.NONE
	var interval := float(meta.get("backgroundGridInterval", 35.0)) * k
	if interval >= 4.0:
		canvas.grid_spacing = clampf(interval, 8.0, 200.0)


static func _build_hidden_index_set(layer_infos_var: Variant) -> Dictionary:
	var hidden := {}
	if not (layer_infos_var is Array):
		return hidden
	for layer_var in (layer_infos_var as Array):
		if not (layer_var is Dictionary):
			continue
		var layer: Dictionary = layer_var
		if bool(layer.get("show", true)):
			continue
		var starts: Array = layer.get("starts", [])
		var ends: Array = layer.get("ends", [])
		if not starts.is_empty() and starts.size() == ends.size():
			for k in range(starts.size()):
				for idx in range(int(starts[k]), int(ends[k])):
					hidden[idx] = true
		elif layer.has("start") and layer.has("end"):
			for idx in range(int(layer["start"]), int(layer["end"])):
				hidden[idx] = true
	return hidden


static func _decode_np_page_worker(p_bytes: PackedByteArray, page_id: String, tx_offset: Vector2, k: float) -> Dictionary:
	var parsed := _parse_page_file(p_bytes)
	if parsed.is_empty():
		return {}
	var meta: Dictionary = parsed["meta"]
	var idx_dict: Dictionary = parsed["idx"]
	var sx := k
	var sy := k
	var w_scale := k
	var hidden_indices := _build_hidden_index_set(meta.get("layerInfos", []))

	var sp := StreamPeerBuffer.new()
	sp.big_endian = true
	sp.data_array = p_bytes
	var pj_cache := {}

	var page_strokes: Array = []
	var image_jobs: Array = []
	var order := PackedByteArray()

	var ms: Array = idx_dict.get("ms", [])
	for obj_i in range(ms.size()):
		if hidden_indices.has(obj_i):
			continue
		var entry: Dictionary = ms[obj_i]
		var kind := str(entry.get("n", ""))
		var chunk_start := int(entry.get("s", 0))
		var chunk_len := int(entry.get("c", 0))
		if chunk_start < 0 or chunk_len <= 0 or chunk_start + chunk_len > p_bytes.size():
			continue

		if kind == "Pen":
			var st := _decode_pen_chunk_sp(sp, chunk_start, chunk_len, tx_offset, sx, sy, w_scale, pj_cache)
			if st != null:
				page_strokes.append(st)
				order.append(0)
		elif kind == "FunPen":
			var st := _decode_funpen_chunk_sp(sp, chunk_start, chunk_len, tx_offset, sx, sy, w_scale)
			if st != null:
				page_strokes.append(st)
				order.append(0)
		elif kind == "Image":
			image_jobs.append(p_bytes.slice(chunk_start, chunk_start + chunk_len))
			order.append(1)
		elif kind in ["ShapeTool", "CircleTool"]:
			for st: Stroke in _decode_shape_chunk(p_bytes.slice(chunk_start, chunk_start + chunk_len), kind == "CircleTool", tx_offset, k):
				page_strokes.append(st)
				order.append(0)

	return {"strokes": page_strokes, "image_jobs": image_jobs, "images": [], "order": order}


# A line, arrow, polygon or circle: what it looks like as json, then its points. A circle has its
# middle and a point on it.
static func _decode_shape_chunk(chunk: PackedByteArray, is_circle: bool, at: Vector2, k: float) -> Array[Stroke]:
	var out: Array[Stroke] = []
	if chunk.size() < 144:
		return out
	var sp := StreamPeerBuffer.new()
	sp.big_endian = true
	sp.data_array = chunk
	sp.seek(136)
	var jlen := sp.get_u32()
	if sp.get_position() + jlen + 4 > chunk.size():
		return out
	var look: Variant = JSON.parse_string(chunk.slice(140, 140 + jlen).get_string_from_utf8())
	if not (look is Dictionary):
		return out
	sp.seek(52)
	var m := PackedFloat32Array()
	for i in 6:
		m.append(sp.get_float())
	var turn := Transform2D(Vector2(m[0], m[3]), Vector2(m[1], m[4]), Vector2(m[2], m[5]))
	if is_zero_approx(turn.determinant()):
		turn = Transform2D.IDENTITY
	sp.seek(140 + jlen)
	var n := sp.get_u32()
	if n < 1 or sp.get_position() + n * 8 > chunk.size():
		return out
	var pts := PackedVector2Array()
	for i in n:
		var x := sp.get_float()
		pts.append(at + (turn * Vector2(x, sp.get_float())) * k)

	var w := maxf(0.25, float(look.get("width", 2.0)) * k)
	var alpha := clampf(float(look.get("alpha", 255)) / 255.0, 0.05, 1.0)
	var line := _argb_int_to_color(int(look.get("color", -16777216)))
	var fill := _argb_int_to_color(int(look.get("fillColor", 0)))
	var closed := bool(look.get("closePath", false)) and n > 2
	var st := Stroke.new()
	st.color = Color(line, 1.0)
	st.opacity = alpha
	if is_circle and n >= 2:
		st.shape_type = "circle"
		st.shape_center = pts[0]
		st.shape_half_size = Vector2.ONE * pts[0].distance_to(pts[1])
		st.rebuild_shape_geometry(w, false)
	elif n == 2 and int(look.get("arrow", 0)) != 0:
		st.shape_type = "arrow"
		st.shape_control_points = pts
		st.rebuild_shape_geometry(w, false)
	elif closed and n == 4 and _is_upright(pts):
		st.shape_type = "rect"
		st.shape_center = (pts[0] + pts[2]) * 0.5
		st.shape_half_size = (pts[2] - pts[0]).abs() * 0.5
		st.rebuild_shape_geometry(w, false)
	else:
		if closed:
			pts.append(pts[0])
		elif n == 1:
			pts.append(pts[0])
		elif n == 2:
			st.shape_type = "line"
		st.points = pts
		st.widths.resize(pts.size())
		st.widths.fill(w)
	if fill.a > 0.01 and (closed or is_circle):
		var f := Stroke.new()
		f.is_hull = true
		f.color = Color(fill, 1.0)
		f.opacity = fill.a * alpha
		f.points = st.points.duplicate()
		f.widths.resize(f.points.size())
		f.widths.fill(1.0)
		if f.opacity < 0.98:
			f.is_highlighter = true
		out.append(_done(f))
	if line.a > 0.01:
		if alpha < 0.98:
			st.is_highlighter = true
		out.append(_done(st))
	return out


static func _is_upright(p: PackedVector2Array) -> bool:
	return absf(p[0].y - p[1].y) + absf(p[1].x - p[2].x) + absf(p[2].y - p[3].y) + absf(p[3].x - p[0].x) < 0.5


static func _done(st: Stroke) -> Stroke:
	st.bounds = _compute_stroke_bounds(st.points, st.widths)
	st._stale = true
	st._dirty = false
	st.mesh = null
	return st


static func _smooth_np_stroke(pts: PackedVector2Array, ws: PackedFloat32Array, stroke_w: float, is_variable_w: bool) -> Dictionary:
	var n := pts.size()
	if n < 3:
		return {"points": pts, "widths": ws}

	# Step A: drop tiny duplicate samples below ~8% of stroke width (preserve endpoints)
	var min_d_sq := maxf(0.0025, stroke_w * stroke_w * 0.0064)
	var d_pts := PackedVector2Array()
	var d_ws := PackedFloat32Array()
	d_pts.append(pts[0])
	d_ws.append(ws[0] if not ws.is_empty() else stroke_w)
	var last_p := pts[0]
	for i in range(1, n - 1):
		var p := pts[i]
		if p.distance_squared_to(last_p) >= min_d_sq:
			d_pts.append(p)
			d_ws.append(ws[i] if i < ws.size() else stroke_w)
			last_p = p
	d_pts.append(pts[n - 1])
	d_ws.append(ws[n - 1] if n - 1 < ws.size() else stroke_w)

	var m := d_pts.size()
	if m < 3:
		return {"points": pts, "widths": ws}

	# Step B: corner-preserving shrinkage-free Taubin smoothing (2 cycles)
	var cw := PackedFloat32Array()
	cw.resize(m)
	cw[0] = 0.0
	cw[m - 1] = 0.0
	for i in range(1, m - 1):
		var d0 := d_pts[i] - d_pts[i - 1]
		var d1 := d_pts[i + 1] - d_pts[i]
		var l0 := d0.length()
		var l1 := d1.length()
		if l0 > 1e-5 and l1 > 1e-5:
			var dot := (d0 / l0).dot(d1 / l1)
			cw[i] = clampf((dot + 0.35) / 0.85, 0.15, 1.0)
		else:
			cw[i] = 0.15

	var cur := d_pts
	var buf := cur.duplicate()
	const LAM := 0.42
	const MU := -0.44
	for _cyc in range(2):
		for i in range(1, m - 1):
			var avg := (cur[i - 1] + cur[i + 1]) * 0.5
			buf[i] = cur[i] + (avg - cur[i]) * (LAM * cw[i])
		for i in range(1, m - 1):
			var avg2 := (buf[i - 1] + buf[i + 1]) * 0.5
			cur[i] = buf[i] + (avg2 - buf[i]) * (MU * cw[i])

	if is_variable_w and d_ws.size() == m:
		var w_tmp := d_ws.duplicate()
		for i in range(1, m - 1):
			d_ws[i] = w_tmp[i - 1] * 0.25 + w_tmp[i] * 0.5 + w_tmp[i + 1] * 0.25

	# Step C: selective corner-cutting subdivision on coarse curved bends (> ~15 deg, not sharp)
	var coarse_thresh := maxf(stroke_w * 0.85, 0.85)
	var out_p := PackedVector2Array()
	var out_w := PackedFloat32Array()
	out_p.append(cur[0])
	out_w.append(d_ws[0])
	for i in range(1, m - 1):
		var v0 := cur[i - 1] - cur[i]
		var v1 := cur[i + 1] - cur[i]
		var l0 := v0.length()
		var l1 := v1.length()
		var do_sub := false
		if l0 > 1e-5 and l1 > 1e-5 and maxf(l0, l1) > coarse_thresh:
			var dir0 := -v0 / l0
			var dir1 := v1 / l1
			var dot := dir0.dot(dir1)
			if dot < 0.966 and dot > -0.25:
				do_sub = true
		if do_sub:
			out_p.append(cur[i] * 0.75 + cur[i - 1] * 0.25)
			out_p.append(cur[i] * 0.75 + cur[i + 1] * 0.25)
			if is_variable_w:
				out_w.append(d_ws[i] * 0.75 + d_ws[i - 1] * 0.25)
				out_w.append(d_ws[i] * 0.75 + d_ws[i + 1] * 0.25)
			else:
				out_w.append(stroke_w)
				out_w.append(stroke_w)
		else:
			out_p.append(cur[i])
			out_w.append(d_ws[i])
	out_p.append(cur[m - 1])
	out_w.append(d_ws[m - 1])
	return {"points": out_p, "widths": out_w}


static func _compute_stroke_bounds(pts: PackedVector2Array, ws: PackedFloat32Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var mn := pts[0]
	var mx := pts[0]
	var wmax := 0.0
	for i in range(pts.size()):
		mn = mn.min(pts[i])
		mx = mx.max(pts[i])
		if i < ws.size():
			wmax = maxf(wmax, ws[i])
	return Rect2(mn, mx - mn).grow(wmax * 0.5 + 2.0)


static func _decode_pen_chunk_sp(
	sp: StreamPeerBuffer,
	chunk_start: int,
	chunk_len: int,
	tx_offset: Vector2,
	sx: float,
	sy: float,
	w_scale: float,
	pj_cache: Dictionary
) -> Stroke:
	if chunk_len < 12:
		return null
	sp.seek(chunk_start)
	var tag := sp.get_u32()
	if tag != TAG_PEN:
		return null
	var jlen := sp.get_u32()
	if jlen <= 0 or 8 + jlen + 4 > chunk_len:
		return null
	var jraw := sp.get_data(jlen)
	if int(jraw[0]) != OK:
		return null
	var jstr := (jraw[1] as PackedByteArray).get_string_from_utf8()
	var pj: Dictionary
	if pj_cache.has(jstr):
		pj = pj_cache[jstr]
	else:
		var pj_var = JSON.parse_string(jstr)
		if not (pj_var is Dictionary):
			return null
		pj = pj_var
		pj_cache[jstr] = pj

	var npts := sp.get_u32()
	if npts <= 0 or 12 + jlen + npts * 8 > chunk_len:
		return null

	var stroke_w := maxf(0.25, float(pj.get("width", 2.0)) * w_scale)
	var out_cnt := 2 if npts == 1 else npts
	var pts := PackedVector2Array()
	var ws := PackedFloat32Array()
	pts.resize(out_cnt)
	ws.resize(out_cnt)
	ws.fill(stroke_w)

	for i in range(npts):
		var px := sp.get_float()
		var py := sp.get_float()
		pts[i] = tx_offset + Vector2(px * sx, py * sy)
	if npts == 1:
		pts[1] = pts[0]

	var sm := _smooth_np_stroke(pts, ws, stroke_w, false)
	var final_pts: PackedVector2Array = sm["points"]
	var final_ws: PackedFloat32Array = sm["widths"]

	var alpha_i := clampi(int(pj.get("alpha", 255)), 0, 255)
	var bottom := bool(pj.get("bottom", false))
	var col := _argb_int_to_color(int(pj.get("color", -16777216)))

	var st := Stroke.new()
	st.points = final_pts
	st.widths = final_ws
	st.color = Color(col.r, col.g, col.b, 1.0)
	if bottom or alpha_i < 250:
		st.is_highlighter = true
		st.opacity = clampf(float(alpha_i) / 255.0, 0.08, 0.95)
		# Below the ink, but on the page: further down the PDF would cover it.
		st.hl_layer = 0
	else:
		st.is_highlighter = false
		st.opacity = clampf(float(alpha_i) / 255.0, 0.05, 1.0)
	st.bounds = _compute_stroke_bounds(final_pts, final_ws)
	st._stale = true
	st._dirty = false
	st.mesh = null
	return st


static func _decode_funpen_chunk_sp(
	sp: StreamPeerBuffer,
	chunk_start: int,
	chunk_len: int,
	tx_offset: Vector2,
	sx: float,
	sy: float,
	w_scale: float
) -> Stroke:
	if chunk_len < 16:
		return null
	sp.seek(chunk_start)
	var alpha_i := clampi(sp.get_u32(), 0, 255)
	var base_w := maxf(0.25, sp.get_float())
	var argb := sp.get_u32()
	var npts := sp.get_u32()
	if npts <= 0 or 16 + npts * 12 > chunk_len:
		return null

	var out_cnt := 2 if npts == 1 else npts
	var pts := PackedVector2Array()
	var ws := PackedFloat32Array()
	pts.resize(out_cnt)
	ws.resize(out_cnt)
	var w_sum := 0.0
	for i in range(npts):
		var px := sp.get_float()
		var py := sp.get_float()
		var pw := sp.get_float()
		var final_w := maxf(0.2, (pw if pw > 0.0 else base_w) * w_scale)
		pts[i] = tx_offset + Vector2(px * sx, py * sy)
		ws[i] = final_w
		w_sum += final_w
	if npts == 1:
		pts[1] = pts[0]
		ws[1] = ws[0]

	var avg_w := w_sum / float(npts)
	var sm := _smooth_np_stroke(pts, ws, avg_w, true)
	var final_pts: PackedVector2Array = sm["points"]
	var final_ws: PackedFloat32Array = sm["widths"]

	var col := _argb_int_to_color(argb)
	var st := Stroke.new()
	st.points = final_pts
	st.widths = final_ws
	st.color = Color(col.r, col.g, col.b, 1.0)
	if alpha_i < 250:
		st.is_highlighter = true
		st.opacity = clampf(float(alpha_i) / 255.0, 0.08, 0.95)
	else:
		st.is_highlighter = false
		st.opacity = clampf(float(alpha_i) / 255.0, 0.05, 1.0)
	st.bounds = _compute_stroke_bounds(final_pts, final_ws)
	st._stale = true
	st._dirty = false
	st.mesh = null
	return st


static func _decode_image_chunk(
	chunk: PackedByteArray,
	zip: ZIPReader,
	entries: PackedStringArray,
	entry_set: Dictionary,
	res_prefix: String,
	page_id: String,
	assets_dir: String,
	assets_rel: String,
	name_tag: String,
	tx_offset: Vector2,
	sx: float,
	sy: float
) -> NoteImage:
	if chunk.size() < 68:
		return null
	var sp := StreamPeerBuffer.new()
	sp.big_endian = true
	sp.data_array = chunk
	var tag := sp.get_u32()
	if tag != TAG_IMAGE:
		return null
	var _v1 := sp.get_u32()
	var _v2 := sp.get_u32()
	var _v3 := sp.get_u32()
	var slen := sp.get_u32()
	if slen <= 0 or 20 + slen + 48 > chunk.size():
		return null
	var sraw := sp.get_data(slen)
	if int(sraw[0]) != OK:
		return null
	var rel_in_zip := (sraw[1] as PackedByteArray).get_string_from_utf8()

	# 12 bytes pre-transform header + 9 big-endian floats row-major 3x3 affine matrix
	var _p0 := sp.get_u32()
	var _p1 := sp.get_u32()
	var _p2 := sp.get_u32()
	var a := sp.get_float()
	var b := sp.get_float()
	var tx := sp.get_float()
	var c := sp.get_float()
	var d := sp.get_float()
	var ty := sp.get_float()

	var zip_entry := _resolve_zip_asset_entry(entries, entry_set, res_prefix, page_id, rel_in_zip)
	if zip_entry == "":
		return null
	var img_bytes := zip.read_file(zip_entry)
	var img := _load_image_from_bytes(img_bytes, rel_in_zip)
	if img == null or img.is_empty():
		return null

	var ext := rel_in_zip.get_extension().to_lower()
	if ext.is_empty():
		ext = "png"
	var out_filename := "np_%s_%s.%s" % [name_tag, rel_in_zip.get_file().get_basename().validate_filename(), ext]
	var dest_path := assets_dir.path_join(out_filename)
	var wf := FileAccess.open(ProjectSettings.globalize_path(dest_path), FileAccess.WRITE)
	if wf != null:
		wf.store_buffer(img_bytes)
		wf.close()

	var iw := float(img.get_width())
	var ih := float(img.get_height())
	var mat_sx := Vector2(a, c).length()
	var mat_sy := Vector2(b, d).length()
	var world_w := maxf(4.0, iw * mat_sx * sx)
	var world_h := maxf(4.0, ih * mat_sy * sy)
	var center_local := Vector2(a * iw * 0.5 + b * ih * 0.5 + tx, c * iw * 0.5 + d * ih * 0.5 + ty)
	var world_center := tx_offset + Vector2(center_local.x * sx, center_local.y * sy)
	var world_size := Vector2(world_w, world_h)

	var item := NoteImage.new()
	item.texture = NoteImage.make_mipmapped_texture(img)
	item.rect = Rect2(world_center - world_size * 0.5, world_size)
	item.rotation = wrapf(atan2(c * sy, a * sx), -PI, PI)
	item.rel_path = assets_rel.path_join(out_filename)
	return item


static func _resolve_zip_asset_entry(
	entries: PackedStringArray,
	entry_set: Dictionary,
	res_prefix: String,
	page_id: String,
	rel_in_zip: String
) -> String:
	var c1 := res_prefix + page_id + "/" + rel_in_zip
	if entry_set.has(c1):
		return c1
	var c2 := res_prefix + rel_in_zip
	if entry_set.has(c2):
		return c2
	if entry_set.has(rel_in_zip):
		return rel_in_zip
	var suffix := "/" + rel_in_zip
	for e in entries:
		if e.ends_with(suffix) or e == rel_in_zip:
			return e
	return ""


static func _load_image_from_bytes(bytes: PackedByteArray, path_hint: String) -> Image:
	if bytes.is_empty():
		return null
	var img := Image.new()
	var ext := path_hint.get_extension().to_lower()
	if ext in ["jpg", "jpeg"] or (bytes.size() >= 3 and bytes[0] == 0xFF and bytes[1] == 0xD8):
		if img.load_jpg_from_buffer(bytes) == OK and not img.is_empty():
			return img
	if ext == "png" or (bytes.size() >= 4 and bytes[0] == 0x89 and bytes[1] == 0x50):
		if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
			return img
	if ext == "webp" or (bytes.size() >= 12 and bytes.slice(0, 4).get_string_from_ascii() == "RIFF"):
		if img.load_webp_from_buffer(bytes) == OK and not img.is_empty():
			return img
	if img.load_png_from_buffer(bytes) == OK and not img.is_empty():
		return img
	if img.load_jpg_from_buffer(bytes) == OK and not img.is_empty():
		return img
	if img.load_webp_from_buffer(bytes) == OK and not img.is_empty():
		return img
	return null
