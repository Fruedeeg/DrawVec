class_name NPImporter
extends RefCounted

## Imports Notein / Touchnotes (.np) archive packages into an InkCanvas.

const PAGE_FOOTER_MAGIC := 0x1234
const TAG_PEN := 0x0134647c
const TAG_IMAGE := 0x0133f0e9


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

	# 1. Import embedded PDF if present so docIndex pages align with rendered PDF pages
	var pdf_pages_by_doc_idx := {}
	var pdf_rects_by_doc_idx := {}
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
				canvas.import_pdf_file(dest_pdf)
				for i in range(before_count, canvas.images.size()):
					var item: NoteImage = canvas.images[i]
					pdf_pages_by_doc_idx[item.pdf_page_index] = item
					pdf_rects_by_doc_idx[item.pdf_page_index] = item.rect
					res["pdf_pages"] = int(res["pdf_pages"]) + 1

	# 2. Gather ordered .p page entries scoped strictly to this note & decode in parallel
	var page_entries := _collect_ordered_page_entries(note_entries, res_prefix, ncc_info.get("pageList", []))
	var applied_paper_style := false
	var standalone_y_cursor := 0.0
	var standalone_pages_seen := 0
	var content_bounds := Rect2()
	var has_bounds := false

	for pdf_item in pdf_pages_by_doc_idx.values():
		var pb: Rect2 = pdf_item.get_bounds()
		content_bounds = pb if not has_bounds else content_bounds.merge(pb)
		has_bounds = true

	var num_pages := page_entries.size()
	var raw_pages: Array[PackedByteArray] = []
	raw_pages.resize(num_pages)
	var page_ids := PackedStringArray()
	page_ids.resize(num_pages)
	for pi in range(num_pages):
		var pe: String = page_entries[pi]
		raw_pages[pi] = zip.read_file(pe)
		page_ids[pi] = pe.get_file().get_basename()

	var decoded_pages: Array = []
	decoded_pages.resize(num_pages)
	if num_pages >= 2:
		var gid := WorkerThreadPool.add_group_task(func(pi: int):
			decoded_pages[pi] = _decode_np_page_worker(raw_pages[pi], page_ids[pi], pdf_rects_by_doc_idx)
		, num_pages, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid)
	elif num_pages == 1:
		decoded_pages[0] = _decode_np_page_worker(raw_pages[0], page_ids[0], pdf_rects_by_doc_idx)

	var img_counter := 0
	for pi in range(num_pages):
		var dp_var = decoded_pages[pi]
		if not (dp_var is Dictionary) or (dp_var as Dictionary).is_empty():
			continue
		var dp: Dictionary = dp_var
		res["pages"] = int(res["pages"]) + 1

		var meta: Dictionary = dp["meta"]
		if not applied_paper_style:
			_apply_page_background(canvas, meta)
			applied_paper_style = true

		var matched_pdf := bool(dp["matched_pdf"])
		var tx_offset: Vector2 = dp["tx_offset"]
		var sx: float = float(dp["sx"])
		var sy: float = float(dp["sy"])
		var pw: float = float(dp["pw"])
		var ph: float = float(dp["ph"])
		var page_max_y: float = float(dp["local_max_y"])

		if not matched_pdf:
			if standalone_pages_seen > 0:
				standalone_y_cursor += ph + 80.0
			tx_offset = Vector2(0.0, standalone_y_cursor)
			standalone_pages_seen += 1
			page_max_y = tx_offset.y + ph

		var page_strokes: Array = dp["strokes"]
		var image_jobs: Array = dp["image_jobs"]
		var order: PackedByteArray = dp["order"]
		var page_id := page_ids[pi]

		if not matched_pdf and not is_zero_approx(tx_offset.y):
			var delta := Vector2(0.0, tx_offset.y)
			for st_var in page_strokes:
				var st_obj: Stroke = st_var
				st_obj.translate(delta)

		var si_cur := 0
		var ii_cur := 0
		for ot in order:
			if ot == 0:
				var st_obj: Stroke = page_strokes[si_cur]
				si_cur += 1
				canvas.strokes.append(st_obj)
				canvas.draw_order.append(st_obj)
				res["strokes"] = int(res["strokes"]) + 1
				content_bounds = st_obj.bounds if not has_bounds else content_bounds.merge(st_obj.bounds)
				has_bounds = true
				page_max_y = maxf(page_max_y, st_obj.bounds.position.y + st_obj.bounds.size.y)
			elif ot == 1:
				var job: Dictionary = image_jobs[ii_cur]
				ii_cur += 1
				img_counter += 1
				var img_item := _decode_image_chunk(
					job["chunk"], zip, note_entries, entry_set, res_prefix, page_id,
					assets_dir, assets_rel, "%s_%d" % [file_stamp, img_counter],
					tx_offset, sx, sy
				)
				if img_item != null:
					canvas.images.append(img_item)
					canvas.draw_order.append(img_item)
					res["images"] = int(res["images"]) + 1
					var ib := img_item.get_bounds()
					content_bounds = ib if not has_bounds else content_bounds.merge(ib)
					has_bounds = true
					page_max_y = maxf(page_max_y, ib.position.y + ib.size.y)

		if not matched_pdf and num_pages > 1:
			standalone_y_cursor = page_max_y

	res["content_bounds"] = content_bounds
	res["ok"] = (int(res["pages"]) > 0 or int(res["pdf_pages"]) > 0)
	if int(res["strokes"]) > 0 or int(res["images"]) > 0 or int(res["pdf_pages"]) > 0 or int(res["pages"]) > 0:
		canvas.mark_content_dirty()
	return res


## Imports a bulk .np archive (multiple notes and optional nested subfolders / .np files) into NotesManager.
static func import_bulk_np(notes_manager: NotesManager, np_path: String, parent_folder: String = "", _use_archive_subfolder: bool = true, tick := Callable()) -> Dictionary:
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
	var archive_folder := notes_manager.sanitize_name(np_path.get_file().get_basename())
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
		elif lower.ends_with(".np") and not e.ends_with("/"):
			nested_nps.append(e)
	nccs.sort()
	nested_nps.sort()

	var folders_seen := {}
	folders_seen[bulk_root] = true

	var tmp_canvas := InkCanvas.new()
	tmp_canvas.notes_manager = notes_manager

	var ncc_no := 0
	for ncc_entry in nccs:
		if tick.is_valid() and not await tick.call(float(ncc_no) / nccs.size(), "Note %d of %d" % [ncc_no + 1, nccs.size()]):
			break
		ncc_no += 1
		var rel_dir := ncc_entry.get_base_dir()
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

		var cb: Rect2 = note_res.get("content_bounds", Rect2())
		tmp_canvas.zoom = 0.8
		tmp_canvas.origin = (cb.position - Vector2(40.0, 40.0)) if cb.has_area() else Vector2.ZERO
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
		for nested_entry in nested_nps:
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

			if is_bulk_np(tmp_np):
				var sub_res: Dictionary = await import_bulk_np(notes_manager, tmp_np, target_parent, true, tick)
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
					var scb: Rect2 = sub_note.get("content_bounds", Rect2())
					tmp_canvas.zoom = 0.8
					tmp_canvas.origin = (scb.position - Vector2(40.0, 40.0)) if scb.has_area() else Vector2.ZERO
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


static func _collect_ordered_page_entries(entries: PackedStringArray, res_prefix: String, page_list_var: Variant) -> PackedStringArray:
	var ordered := PackedStringArray()
	var seen := {}
	var p_by_id := {}
	var fallback_list: Array[String] = []
	for e in entries:
		if e.ends_with(".p"):
			var pid := e.get_file().get_basename()
			p_by_id[pid] = e
			fallback_list.append(e)

	if page_list_var is Array:
		for raw_pid in (page_list_var as Array):
			var pid := str(raw_pid)
			var exact := res_prefix + pid + ".p"
			var match_entry := ""
			if exact in entries:
				match_entry = exact
			elif p_by_id.has(pid):
				match_entry = str(p_by_id[pid])
			if match_entry != "" and not seen.has(match_entry):
				seen[match_entry] = true
				ordered.append(match_entry)

	fallback_list.sort()
	for e in fallback_list:
		if not seen.has(e):
			seen[e] = true
			ordered.append(e)
	return ordered


static func _extract_ncc_info(ncc_bytes: PackedByteArray) -> Dictionary:
	var out := {}
	var text := ncc_bytes.get_string_from_utf8()
	var n := text.length()
	var i := 0
	while i < n:
		var start := text.find("{", i)
		if start == -1:
			break
		var end_idx := _find_matching_brace(text, start)
		if end_idx == -1:
			i = start + 1
			continue
		var candidate := text.substr(start, end_idx - start + 1)
		var parsed = JSON.parse_string(candidate)
		if parsed is Dictionary:
			var d: Dictionary = parsed
			if d.has("name") and not out.has("name"):
				out["name"] = d["name"]
			if d.has("pdf") and not out.has("pdf"):
				out["pdf"] = d["pdf"]
			if d.has("pageList") and not out.has("pageList"):
				out["pageList"] = d["pageList"]
			if d.has("date") and not out.has("date"):
				out["date"] = d["date"]
		i = end_idx + 1
	return out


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


static func _parse_page_file(data: PackedByteArray) -> Dictionary:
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

	var idx_var = _read_len_json(sp, idx_off, data.size())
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


static func _apply_page_background(canvas: InkCanvas, meta: Dictionary) -> void:
	if meta.has("backgroundColor"):
		var bg := _argb_int_to_color(int(meta["backgroundColor"]))
		if bg.a > 0.05:
			canvas.paper_color = Color(bg.r, bg.g, bg.b, 1.0)
	if meta.has("backgroundGridColor"):
		var gc := _argb_int_to_color(int(meta["backgroundGridColor"]))
		if gc.a <= 0.01:
			gc.a = 0.42
		canvas.grid_color = gc
	var mode := int(meta.get("backgroundMode", 0))
	match mode:
		1:
			canvas.grid_type = InkCanvas.GridType.LINES
		2:
			canvas.grid_type = InkCanvas.GridType.GRID
		3:
			canvas.grid_type = InkCanvas.GridType.DOTS
		_:
			canvas.grid_type = InkCanvas.GridType.NONE
	var interval := float(meta.get("backgroundGridInterval", 32.0))
	if interval >= 8.0:
		canvas.grid_spacing = clampf(interval, 12.0, 200.0)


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


static func _decode_np_page_worker(p_bytes: PackedByteArray, page_id: String, pdf_rects_by_doc_idx: Dictionary) -> Dictionary:
	var parsed := _parse_page_file(p_bytes)
	if parsed.is_empty():
		return {}
	var meta: Dictionary = parsed["meta"]
	var idx_dict: Dictionary = parsed["idx"]
	var pw := maxf(1.0, float(meta.get("width", 1000.0)))
	var ph := maxf(1.0, float(meta.get("height", 1000.0)))

	var tx_offset := Vector2.ZERO
	var sx := 1.0
	var sy := 1.0
	var matched_pdf := false
	var doc_idx_val = meta.get("docIndex", null)
	if doc_idx_val != null and pdf_rects_by_doc_idx.has(int(doc_idx_val)):
		var pdf_rect: Rect2 = pdf_rects_by_doc_idx[int(doc_idx_val)]
		tx_offset = pdf_rect.position
		sx = pdf_rect.size.x / pw
		sy = pdf_rect.size.y / ph
		matched_pdf = true

	var w_scale := (sx + sy) * 0.5
	var hidden_indices := _build_hidden_index_set(meta.get("layerInfos", []))

	var sp := StreamPeerBuffer.new()
	sp.big_endian = true
	sp.data_array = p_bytes
	var pj_cache := {}

	var page_strokes: Array = []
	var image_jobs: Array = []
	var order := PackedByteArray()
	var local_max_y := tx_offset.y + ph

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
				local_max_y = maxf(local_max_y, st.bounds.position.y + st.bounds.size.y)
		elif kind == "FunPen":
			var st := _decode_funpen_chunk_sp(sp, chunk_start, chunk_len, tx_offset, sx, sy, w_scale)
			if st != null:
				page_strokes.append(st)
				order.append(0)
				local_max_y = maxf(local_max_y, st.bounds.position.y + st.bounds.size.y)
		elif kind == "Image":
			image_jobs.append({"chunk": p_bytes.slice(chunk_start, chunk_start + chunk_len), "page_id": page_id})
			order.append(1)

	return {
		"meta": meta,
		"pw": pw,
		"ph": ph,
		"matched_pdf": matched_pdf,
		"tx_offset": tx_offset,
		"sx": sx,
		"sy": sy,
		"local_max_y": local_max_y,
		"strokes": page_strokes,
		"image_jobs": image_jobs,
		"order": order,
	}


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
		st.hl_layer = -1 if bottom else 0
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
