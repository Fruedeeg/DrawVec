class_name NotesManager
extends Control

signal note_opened(notebook: String, note_title: String)
signal new_note_created(notebook: String, note_title: String)
signal note_deleted(notebook: String, note_title: String)
signal note_renamed(notebook: String, old_title: String, new_title: String)
signal pdf_note_imported(notebook: String, note_title: String, pdf_path: String)
signal note_moved(old_folder: String, old_title: String, new_folder: String, new_title: String)
signal folder_moved(old_folder_path: String, new_folder_path: String)
signal folder_deleted(folder_path: String)

const PREVIEW_W := 360
const PREVIEW_H := 480
const DEFAULT_FOLDER := "General"
const SORT_CREATED := "created"
const SORT_LAST_OPENED := "last_opened"

@export var notebooks_root: String = "user://notebooks"

var pdf_file_dialog: FileDialog
var current_notebook: String = DEFAULT_FOLDER
var current_note: String = "Quick Note"
var selected_manager_notebook: String = DEFAULT_FOLDER

# Metadata & caches
var _meta_loaded := false
var _meta_loaded_root := ""
var _meta: Dictionary = {
	"sort_mode": SORT_CREATED,
	"collapsed_folders": {},
	"notes": {}
}
var _clipboard_note: Dictionary = {}   # {"folder": String, "title": String}
var _preview_cache: Dictionary = {}    # note_path -> {"mtime": int, "tex": ImageTexture}

# UI Node References
var modal_backdrop: ColorRect
var modal_card: PanelContainer
var lbl_breadcrumb: Label
var sort_option: OptionButton
var btn_paste_note: Button
var folder_tree_box: VBoxContainer
var root_drop_zone: Control
var notes_scroll: ScrollContainer
var notes_grid: GridContainer
var lbl_notes_section_title: Label
var lbl_empty_state: Label

# Prompt popup
var lbl_prompt_title: Label
var prompt_popup: PanelContainer
var prompt_line_edit: LineEdit
var prompt_action_callable: Callable

# Context menus
var note_context_menu: PopupMenu
var grid_context_menu: PopupMenu
var _ctx_folder: String = ""
var _ctx_title: String = ""

# Unified Mouse/Touch Drag-and-Drop State
var _folder_rows: Array = []
var _drag_candidate: Dictionary = {}
var _drag_active := false
var _drag_ghost: PanelContainer
var _drag_ghost_icon: TextureRect
var _drag_ghost_thumb: TextureRect
var _drag_ghost_label: Label
var _drag_hover_target: Control = null
const DRAG_THRESHOLD_PX := 10.0


func _ready() -> void:
	_build_ui()
	ensure_notebooks_structure()
	_load_meta()
	visible = false


func _input(event: InputEvent) -> void:
	if not visible or _drag_candidate.is_empty():
		return
	if prompt_popup != null and prompt_popup.visible:
		_clear_browser_drag()
		return

	var touch_idx := int(_drag_candidate.get("touch_idx", -1))
	if touch_idx == -1:
		if event is InputEventMouseMotion:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			_update_browser_drag(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			_finish_browser_drag(event.position)
	else:
		if event is InputEventScreenDrag and event.index == touch_idx:
			_update_browser_drag(event.position)
		elif event is InputEventScreenTouch and event.index == touch_idx and not event.pressed:
			_finish_browser_drag(event.position)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if prompt_popup != null and prompt_popup.visible:
			if event.keycode == KEY_ESCAPE:
				prompt_popup.visible = false
				get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			close_manager()
			get_viewport().set_input_as_handled()
		elif event.ctrl_pressed and event.keycode == KEY_V:
			if has_copied_note():
				paste_note(selected_manager_notebook)
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Public API

func open_manager() -> void:
	_load_meta()
	ensure_notebooks_structure()
	var clean_curr := sanitize_folder_path(current_notebook)
	if DirAccess.dir_exists_absolute(get_folder_dir(clean_curr)):
		selected_manager_notebook = clean_curr
	else:
		var all_f := get_all_folders()
		selected_manager_notebook = all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER
	refresh_dialog()
	visible = true


func close_manager() -> void:
	_clear_browser_drag()
	visible = false
	if prompt_popup != null:
		prompt_popup.visible = false
	if note_context_menu != null:
		note_context_menu.hide()
	if grid_context_menu != null:
		grid_context_menu.hide()


func set_current_active(nb_name: String, note_title: String) -> void:
	current_notebook = sanitize_folder_path(nb_name)
	current_note = sanitize_name(note_title)
	if visible:
		refresh_dialog()


func sanitize_name(raw_name: String) -> String:
	var invalid := ["/", "\\", ":", "*", "?", "\"", "<", ">", "|"]
	var res := raw_name.strip_edges()
	for c in invalid:
		res = res.replace(c, "_")
	while res.begins_with("."):
		res = res.substr(1).strip_edges()
	return res if res != "" else "Untitled"


func sanitize_folder_path(raw_path: String) -> String:
	var norm := raw_path.replace("\\", "/")
	var parts := norm.split("/", false)
	var clean_parts: Array[String] = []
	for p in parts:
		var t := p.strip_edges()
		if t.is_empty() or t == "." or t == ".." or t.begins_with(".") or t.ends_with("_assets"):
			continue
		var seg := sanitize_name(t)
		if seg != "":
			clean_parts.append(seg)
	if clean_parts.is_empty():
		return DEFAULT_FOLDER
	return "/".join(clean_parts)


func get_folder_dir(folder_path: String) -> String:
	if folder_path.strip_edges() == "":
		return notebooks_root
	return "%s/%s" % [notebooks_root, sanitize_folder_path(folder_path)]


func get_note_path(nb_name: String, note_title: String) -> String:
	return "%s/%s/%s.json" % [notebooks_root, sanitize_folder_path(nb_name), sanitize_name(note_title)]


func get_note_assets_dir(nb_name: String, note_title: String) -> String:
	return "%s/%s/%s_assets" % [notebooks_root, sanitize_folder_path(nb_name), sanitize_name(note_title).validate_filename()]


func ensure_notebooks_structure() -> void:
	if not DirAccess.dir_exists_absolute(notebooks_root):
		DirAccess.make_dir_recursive_absolute(notebooks_root)
	var default_nb := "%s/%s" % [notebooks_root, DEFAULT_FOLDER]
	if not DirAccess.dir_exists_absolute(default_nb):
		DirAccess.make_dir_recursive_absolute(default_nb)


# ---------------------------------------------------------------- Metadata & Sorting

func _meta_path() -> String:
	return notebooks_root + "/.browser_meta.json"


func _previews_dir() -> String:
	return notebooks_root + "/.previews"


func _load_meta() -> void:
	if _meta_loaded and _meta_loaded_root == notebooks_root:
		return
	_meta_loaded = true
	_meta_loaded_root = notebooks_root
	_meta = {
		"sort_mode": SORT_CREATED,
		"collapsed_folders": {},
		"notes": {}
	}
	var p := _meta_path()
	if not FileAccess.file_exists(p):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var sm := str(parsed.get("sort_mode", SORT_CREATED))
	_meta["sort_mode"] = sm if (sm == SORT_CREATED or sm == SORT_LAST_OPENED) else SORT_CREATED
	if parsed.has("collapsed_folders") and typeof(parsed["collapsed_folders"]) == TYPE_DICTIONARY:
		_meta["collapsed_folders"] = (parsed["collapsed_folders"] as Dictionary).duplicate()
	if parsed.has("notes") and typeof(parsed["notes"]) == TYPE_DICTIONARY:
		_meta["notes"] = (parsed["notes"] as Dictionary).duplicate(true)


func _save_meta() -> void:
	ensure_notebooks_structure()
	var f := FileAccess.open(_meta_path(), FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_meta))


func _note_key(folder: String, title: String) -> String:
	return "%s/%s" % [sanitize_folder_path(folder), sanitize_name(title)]


func ensure_note_created(folder: String, title: String) -> void:
	_load_meta()
	var key := _note_key(folder, title)
	var notes_dict: Dictionary = _meta["notes"]
	if notes_dict.has(key):
		return
	var path := get_note_path(folder, title)
	var ts := Time.get_unix_time_from_system()
	if FileAccess.file_exists(path):
		var mtime := float(FileAccess.get_modified_time(path))
		if mtime > 0.0:
			ts = mtime
	notes_dict[key] = {
		"created_at": ts,
		"last_opened_at": ts,
		"pinned": false
	}
	_save_meta()


func set_note_created_at(folder: String, title: String, ts: float) -> void:
	if ts <= 0.0:
		return
	_load_meta()
	ensure_note_created(folder, title)
	var key := _note_key(folder, title)
	var entry: Dictionary = _meta["notes"][key]
	entry["created_at"] = ts
	_meta["notes"][key] = entry
	_save_meta()


func mark_note_opened(folder: String, title: String) -> void:
	_load_meta()
	ensure_note_created(folder, title)
	var key := _note_key(folder, title)
	var entry: Dictionary = _meta["notes"][key]
	entry["last_opened_at"] = Time.get_unix_time_from_system()
	_meta["notes"][key] = entry
	_save_meta()
	if visible:
		refresh_dialog()


func is_note_pinned(folder: String, title: String) -> bool:
	_load_meta()
	var key := _note_key(folder, title)
	var notes_dict: Dictionary = _meta["notes"]
	if not notes_dict.has(key):
		return false
	return bool((notes_dict[key] as Dictionary).get("pinned", false))


func toggle_note_pin(folder: String, title: String) -> bool:
	_load_meta()
	ensure_note_created(folder, title)
	var key := _note_key(folder, title)
	var entry: Dictionary = _meta["notes"][key]
	var next_pinned := not bool(entry.get("pinned", false))
	entry["pinned"] = next_pinned
	_meta["notes"][key] = entry
	_save_meta()
	refresh_dialog()
	return next_pinned


func set_note_pin(folder: String, title: String, pinned: bool) -> void:
	_load_meta()
	ensure_note_created(folder, title)
	var key := _note_key(folder, title)
	var entry: Dictionary = _meta["notes"][key]
	entry["pinned"] = pinned
	_meta["notes"][key] = entry
	_save_meta()
	refresh_dialog()


func get_sort_mode() -> String:
	_load_meta()
	return str(_meta.get("sort_mode", SORT_CREATED))


func set_sort_mode(mode: String) -> void:
	_load_meta()
	_meta["sort_mode"] = mode if (mode == SORT_CREATED or mode == SORT_LAST_OPENED) else SORT_CREATED
	_save_meta()
	if sort_option != null:
		sort_option.select(1 if _meta["sort_mode"] == SORT_LAST_OPENED else 0)
	refresh_dialog()


func is_folder_collapsed(folder_path: String) -> bool:
	_load_meta()
	var cf: Dictionary = _meta["collapsed_folders"]
	return bool(cf.get(sanitize_folder_path(folder_path), false))


func toggle_folder_collapsed(folder_path: String) -> void:
	_load_meta()
	var clean := sanitize_folder_path(folder_path)
	var cf: Dictionary = _meta["collapsed_folders"]
	if bool(cf.get(clean, false)):
		cf.erase(clean)
	else:
		cf[clean] = true
	_save_meta()
	refresh_dialog()


func set_folder_collapsed(folder_path: String, collapsed: bool) -> void:
	_load_meta()
	var clean := sanitize_folder_path(folder_path)
	var cf: Dictionary = _meta["collapsed_folders"]
	if collapsed:
		cf[clean] = true
	else:
		cf.erase(clean)
	_save_meta()


# ---------------------------------------------------------------- Folder & Note Listing

func get_all_folders() -> Array[String]:
	ensure_notebooks_structure()
	var out: Array[String] = []
	_scan_folders_recursive(notebooks_root, "", out)
	out.sort_custom(func(a: String, b: String) -> bool:
		var a_top := a.split("/")[0]
		var b_top := b.split("/")[0]
		if a_top == DEFAULT_FOLDER and b_top != DEFAULT_FOLDER:
			return true
		if b_top == DEFAULT_FOLDER and a_top != DEFAULT_FOLDER:
			return false
		return a.naturalnocasecmp_to(b) < 0
	)
	return out


func _scan_folders_recursive(abs_dir: String, rel_prefix: String, out: Array[String]) -> void:
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	var subdirs := dir.get_directories()
	for d in subdirs:
		if d.begins_with(".") or d.ends_with("_assets"):
			continue
		var rel := d if rel_prefix == "" else (rel_prefix + "/" + d)
		out.append(rel)
		_scan_folders_recursive(abs_dir + "/" + d, rel, out)


func get_direct_subfolders(parent_path: String) -> Array[String]:
	ensure_notebooks_structure()
	var prefix := sanitize_folder_path(parent_path) if parent_path.strip_edges() != "" else ""
	var abs_dir := notebooks_root if prefix == "" else get_folder_dir(prefix)
	var out: Array[String] = []
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return out
	var dirs := dir.get_directories()
	for d in dirs:
		if d.begins_with(".") or d.ends_with("_assets"):
			continue
		out.append(d if prefix == "" else (prefix + "/" + d))
	out.sort_custom(func(a: String, b: String) -> bool:
		var a_leaf := a.get_file()
		var b_leaf := b.get_file()
		if prefix == "":
			if a_leaf == DEFAULT_FOLDER and b_leaf != DEFAULT_FOLDER:
				return true
			if b_leaf == DEFAULT_FOLDER and a_leaf != DEFAULT_FOLDER:
				return false
		return a_leaf.naturalnocasecmp_to(b_leaf) < 0
	)
	return out


func get_notebooks_list() -> PackedStringArray:
	return PackedStringArray(get_all_folders())


func get_notebooks() -> Array[String]:
	return get_all_folders()


func get_notes(folder_path: String) -> Array[String]:
	var entries := get_notes_in_notebook(folder_path)
	var out: Array[String] = []
	for e in entries:
		out.append(str(e["title"]))
	return out


func get_notes_in_notebook(nb_name: String) -> Array[Dictionary]:
	_load_meta()
	var res: Array[Dictionary] = []
	var clean_folder := sanitize_folder_path(nb_name)
	var path := get_folder_dir(clean_folder)
	if not DirAccess.dir_exists_absolute(path):
		return res

	var dir := DirAccess.open(path)
	if dir == null:
		return res

	var meta_dirty := false
	var notes_dict: Dictionary = _meta["notes"]

	for f in dir.get_files():
		if f.begins_with(".") or not f.ends_with(".json"):
			continue
		var full_file := "%s/%s" % [path, f]
		var title := f.trim_suffix(".json")
		var key := _note_key(clean_folder, title)
		if not notes_dict.has(key):
			var mtime := float(FileAccess.get_modified_time(full_file))
			if mtime <= 0.0:
				mtime = Time.get_unix_time_from_system()
			notes_dict[key] = {
				"created_at": mtime,
				"last_opened_at": mtime,
				"pinned": false
			}
			meta_dirty = true
		var entry: Dictionary = notes_dict[key]
		var created_at := float(entry.get("created_at", 0.0))
		var last_opened_at := float(entry.get("last_opened_at", created_at))
		var pinned := bool(entry.get("pinned", false))
		var disp_ts := int(last_opened_at) if get_sort_mode() == SORT_LAST_OPENED else int(created_at)
		var dt := Time.get_datetime_dict_from_unix_time(maxi(0, disp_ts))
		var time_str := "%04d-%02d-%02d %02d:%02d" % [
			int(dt.get("year", 1970)), int(dt.get("month", 1)), int(dt.get("day", 1)),
			int(dt.get("hour", 0)), int(dt.get("minute", 0))
		]
		res.append({
			"title": title,
			"filename": f,
			"path": full_file,
			"modified": time_str,
			"created_at": created_at,
			"last_opened_at": last_opened_at,
			"pinned": pinned
		})

	if meta_dirty:
		_save_meta()

	var sm := get_sort_mode()
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var pa := bool(a["pinned"])
		var pb := bool(b["pinned"])
		if pa != pb:
			return pa
		if sm == SORT_LAST_OPENED:
			var la := float(a["last_opened_at"])
			var lb := float(b["last_opened_at"])
			if not is_equal_approx(la, lb):
				return la > lb
		var ca := float(a["created_at"])
		var cb := float(b["created_at"])
		if not is_equal_approx(ca, cb):
			return ca > cb
		return str(a["title"]).naturalnocasecmp_to(str(b["title"])) < 0
	)
	return res


# ---------------------------------------------------------------- File Operations (Notes & Folders)

func _copy_dir_recursive(src_dir: String, dst_dir: String) -> bool:
	if not DirAccess.dir_exists_absolute(src_dir):
		return false
	if not DirAccess.dir_exists_absolute(dst_dir):
		if DirAccess.make_dir_recursive_absolute(dst_dir) != OK:
			return false
	var dir := DirAccess.open(src_dir)
	if dir == null:
		return false
	for f in dir.get_files():
		if DirAccess.copy_absolute(src_dir + "/" + f, dst_dir + "/" + f) != OK:
			return false
	for d in dir.get_directories():
		if not _copy_dir_recursive(src_dir + "/" + d, dst_dir + "/" + d):
			return false
	return true


func _remove_dir_recursive(dir_path: String) -> bool:
	if not DirAccess.dir_exists_absolute(dir_path):
		return true
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return false
	for f in dir.get_files():
		DirAccess.remove_absolute(dir_path + "/" + f)
	for d in dir.get_directories():
		_remove_dir_recursive(dir_path + "/" + d)
	return DirAccess.remove_absolute(dir_path) == OK


func _move_dir(src_dir: String, dst_dir: String) -> bool:
	if not DirAccess.dir_exists_absolute(src_dir):
		return false
	if DirAccess.dir_exists_absolute(dst_dir):
		return false
	var parent := dst_dir.get_base_dir()
	if not DirAccess.dir_exists_absolute(parent):
		DirAccess.make_dir_recursive_absolute(parent)
	if DirAccess.rename_absolute(src_dir, dst_dir) == OK:
		return true
	if _copy_dir_recursive(src_dir, dst_dir):
		_remove_dir_recursive(src_dir)
		return true
	return false


func _unique_note_title(folder: String, base_title: String) -> String:
	var clean_folder := sanitize_folder_path(folder)
	var clean_base := sanitize_name(base_title)
	if not FileAccess.file_exists(get_note_path(clean_folder, clean_base)):
		return clean_base
	var n := 2
	while true:
		var cand := "%s (%d)" % [clean_base, n]
		if not FileAccess.file_exists(get_note_path(clean_folder, cand)):
			return cand
		n += 1
	return clean_base


func _unique_paste_title(folder: String, base_title: String) -> String:
	var clean_folder := sanitize_folder_path(folder)
	var clean_base := sanitize_name(base_title)
	if not FileAccess.file_exists(get_note_path(clean_folder, clean_base)):
		return clean_base
	var cand1 := "%s (Copy)" % clean_base
	if not FileAccess.file_exists(get_note_path(clean_folder, cand1)):
		return cand1
	var n := 2
	while true:
		var cand := "%s (Copy %d)" % [clean_base, n]
		if not FileAccess.file_exists(get_note_path(clean_folder, cand)):
			return cand
		n += 1
	return cand1


func _rewrite_note_json_metadata(json_path: String, new_folder: String, old_title: String, new_title: String) -> void:
	if not FileAccess.file_exists(json_path):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	d["notebook"] = new_folder
	d["title"] = new_title

	var old_assets_rel := sanitize_name(old_title).validate_filename() + "_assets"
	var new_assets_rel := sanitize_name(new_title).validate_filename() + "_assets"
	if old_assets_rel != new_assets_rel:
		if d.has("items") and typeof(d["items"]) == TYPE_ARRAY:
			for it in d["items"]:
				if typeof(it) == TYPE_DICTIONARY and it.get("t", "") == "i" and typeof(it.get("d")) == TYPE_DICTIONARY:
					var idict: Dictionary = it["d"]
					var rp := str(idict.get("rel_path", ""))
					if rp.begins_with(old_assets_rel + "/"):
						idict["rel_path"] = new_assets_rel + "/" + rp.substr(old_assets_rel.length() + 1)
					var doc_id := str(idict.get("pdf_doc_id", ""))
					if doc_id.begins_with(old_assets_rel + "/"):
						idict["pdf_doc_id"] = new_assets_rel + "/" + doc_id.substr(old_assets_rel.length() + 1)
		if d.has("images") and typeof(d["images"]) == TYPE_ARRAY:
			for idict in d["images"]:
				if typeof(idict) == TYPE_DICTIONARY:
					var rp := str(idict.get("rel_path", ""))
					if rp.begins_with(old_assets_rel + "/"):
						idict["rel_path"] = new_assets_rel + "/" + rp.substr(old_assets_rel.length() + 1)
					var doc_id := str(idict.get("pdf_doc_id", ""))
					if doc_id.begins_with(old_assets_rel + "/"):
						idict["pdf_doc_id"] = new_assets_rel + "/" + doc_id.substr(old_assets_rel.length() + 1)

	var fa := FileAccess.open(json_path, FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(d))


func _migrate_folder_meta_and_previews(old_prefix: String, new_prefix: String) -> void:
	_load_meta()
	var notes_dict: Dictionary = _meta["notes"]
	var old_slash := old_prefix + "/"
	var moved_notes: Dictionary = {}
	for k in notes_dict.keys():
		var ks := str(k)
		if ks.begins_with(old_slash):
			var rest := ks.substr(old_slash.length())
			moved_notes[new_prefix + "/" + rest] = notes_dict[k]
			notes_dict.erase(k)
	for nk in moved_notes.keys():
		notes_dict[nk] = moved_notes[nk]

	var cf: Dictionary = _meta["collapsed_folders"]
	var moved_cf: Dictionary = {}
	for k in cf.keys():
		var ks := str(k)
		if ks == old_prefix:
			moved_cf[new_prefix] = cf[k]
			cf.erase(k)
		elif ks.begins_with(old_slash):
			moved_cf[new_prefix + "/" + ks.substr(old_slash.length())] = cf[k]
			cf.erase(k)
	for nk in moved_cf.keys():
		cf[nk] = moved_cf[nk]

	_preview_cache.clear()
	_save_meta()


func _update_folder_descendant_json_notebooks(abs_dir: String, folder_rel: String) -> void:
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".json") and not f.begins_with("."):
			var t := f.trim_suffix(".json")
			_rewrite_note_json_metadata(abs_dir + "/" + f, folder_rel, t, t)
	for d in dir.get_directories():
		if d.begins_with(".") or d.ends_with("_assets"):
			continue
		_update_folder_descendant_json_notebooks(abs_dir + "/" + d, folder_rel + "/" + d)


func create_notebook(nb_name: String) -> void:
	create_folder("", nb_name)


func create_folder(parent_folder: String, raw_name: String) -> String:
	_load_meta()
	var clean_leaf := sanitize_name(raw_name)
	var clean_path := clean_leaf
	var p_clean := ""
	if parent_folder.strip_edges() != "":
		p_clean = sanitize_folder_path(parent_folder)
		clean_path = p_clean + "/" + clean_leaf
	var abs_dir := get_folder_dir(clean_path)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
	if p_clean != "":
		set_folder_collapsed(p_clean, false)
	selected_manager_notebook = clean_path
	refresh_dialog()
	return clean_path


func rename_folder(old_folder_path: String, new_leaf_name: String) -> String:
	_load_meta()
	var old_clean := sanitize_folder_path(old_folder_path)
	var new_leaf := sanitize_name(new_leaf_name)
	if old_clean == "" or new_leaf == "":
		return ""
	var slash_pos := old_clean.rfind("/")
	var new_clean := new_leaf if slash_pos == -1 else (old_clean.substr(0, slash_pos) + "/" + new_leaf)
	if new_clean == old_clean:
		return old_clean
	var old_abs := get_folder_dir(old_clean)
	var new_abs := get_folder_dir(new_clean)
	if not DirAccess.dir_exists_absolute(old_abs) or DirAccess.dir_exists_absolute(new_abs):
		return ""

	_close_open_pdfs_under(old_abs)
	if not _move_dir(old_abs, new_abs):
		return ""
	_update_folder_descendant_json_notebooks(new_abs, new_clean)
	_migrate_folder_meta_and_previews(old_clean, new_clean)

	if selected_manager_notebook == old_clean:
		selected_manager_notebook = new_clean
	elif selected_manager_notebook.begins_with(old_clean + "/"):
		selected_manager_notebook = new_clean + selected_manager_notebook.substr(old_clean.length())
	if current_notebook == old_clean:
		current_notebook = new_clean
	elif current_notebook.begins_with(old_clean + "/"):
		current_notebook = new_clean + current_notebook.substr(old_clean.length())

	if _clipboard_note.has("folder"):
		var cf := str(_clipboard_note["folder"])
		if cf == old_clean:
			_clipboard_note["folder"] = new_clean
		elif cf.begins_with(old_clean + "/"):
			_clipboard_note["folder"] = new_clean + cf.substr(old_clean.length())

	folder_moved.emit(old_clean, new_clean)
	refresh_dialog()
	return new_clean


func move_folder(src_folder_path: String, dst_parent_path: String) -> String:
	_load_meta()
	var src_clean := sanitize_folder_path(src_folder_path)
	var src_leaf := src_clean.get_file()
	var dst_parent := ""
	if dst_parent_path.strip_edges() != "":
		dst_parent = sanitize_folder_path(dst_parent_path)

	if dst_parent == src_clean or dst_parent.begins_with(src_clean + "/"):
		return ""
	var new_clean := src_leaf if dst_parent == "" else (dst_parent + "/" + src_leaf)
	if new_clean == src_clean:
		return ""

	var src_abs := get_folder_dir(src_clean)
	var new_abs := get_folder_dir(new_clean)
	if not DirAccess.dir_exists_absolute(src_abs) or DirAccess.dir_exists_absolute(new_abs):
		return ""

	_close_open_pdfs_under(src_abs)
	if not _move_dir(src_abs, new_abs):
		return ""
	_update_folder_descendant_json_notebooks(new_abs, new_clean)
	_migrate_folder_meta_and_previews(src_clean, new_clean)

	if dst_parent != "":
		set_folder_collapsed(dst_parent, false)

	if selected_manager_notebook == src_clean:
		selected_manager_notebook = new_clean
	elif selected_manager_notebook.begins_with(src_clean + "/"):
		selected_manager_notebook = new_clean + selected_manager_notebook.substr(src_clean.length())
	if current_notebook == src_clean:
		current_notebook = new_clean
	elif current_notebook.begins_with(src_clean + "/"):
		current_notebook = new_clean + current_notebook.substr(src_clean.length())

	if _clipboard_note.has("folder"):
		var cf := str(_clipboard_note["folder"])
		if cf == src_clean:
			_clipboard_note["folder"] = new_clean
		elif cf.begins_with(src_clean + "/"):
			_clipboard_note["folder"] = new_clean + cf.substr(src_clean.length())

	folder_moved.emit(src_clean, new_clean)
	refresh_dialog()
	return new_clean


func delete_notebook(nb_name: String) -> void:
	delete_folder(nb_name)


func delete_folder(folder_path: String) -> bool:
	_load_meta()
	var clean := sanitize_folder_path(folder_path)
	var abs_dir := get_folder_dir(clean)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return false

	_close_open_pdfs_under(abs_dir)
	if not _remove_dir_recursive(abs_dir):
		return false

	# Remove metadata entries under clean
	var notes_dict: Dictionary = _meta["notes"]
	var prefix := clean + "/"
	for k in notes_dict.keys():
		if str(k).begins_with(prefix):
			notes_dict.erase(k)
	var cf: Dictionary = _meta["collapsed_folders"]
	for k in cf.keys():
		var ks := str(k)
		if ks == clean or ks.begins_with(prefix):
			cf.erase(k)
	_preview_cache.clear()
	_save_meta()

	ensure_notebooks_structure()
	var all_f := get_all_folders()
	if selected_manager_notebook == clean or selected_manager_notebook.begins_with(prefix):
		selected_manager_notebook = all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER
	folder_deleted.emit(clean)

	if current_notebook == clean or current_notebook.begins_with(prefix):
		current_notebook = selected_manager_notebook
		var notes := get_notes_in_notebook(current_notebook)
		if not notes.is_empty():
			current_note = str(notes[0]["title"])
			note_opened.emit(current_notebook, current_note)
		else:
			current_note = "Quick Note"
			new_note_created.emit(current_notebook, current_note)

	refresh_dialog()
	return true


func move_note(src_folder: String, note_title: String, dst_folder: String) -> String:
	_load_meta()
	var src_clean := sanitize_folder_path(src_folder)
	var dst_clean := sanitize_folder_path(dst_folder)
	var title_clean := sanitize_name(note_title)
	if src_clean == dst_clean:
		return ""
	var src_p := get_note_path(src_clean, title_clean)
	if not FileAccess.file_exists(src_p):
		return ""

	ensure_notebooks_structure()
	var dst_dir := get_folder_dir(dst_clean)
	if not DirAccess.dir_exists_absolute(dst_dir):
		DirAccess.make_dir_recursive_absolute(dst_dir)

	var final_title := _unique_note_title(dst_clean, title_clean)
	var dst_p := get_note_path(dst_clean, final_title)
	var old_assets := get_note_assets_dir(src_clean, title_clean)
	var new_assets := get_note_assets_dir(dst_clean, final_title)

	_close_open_pdfs_under(old_assets)
	if DirAccess.rename_absolute(src_p, dst_p) != OK:
		if DirAccess.copy_absolute(src_p, dst_p) == OK:
			DirAccess.remove_absolute(src_p)
		else:
			return ""

	if DirAccess.dir_exists_absolute(old_assets):
		_move_dir(old_assets, new_assets)

	_rewrite_note_json_metadata(dst_p, dst_clean, title_clean, final_title)

	var notes_dict: Dictionary = _meta["notes"]
	var old_key := _note_key(src_clean, title_clean)
	var new_key := _note_key(dst_clean, final_title)
	if notes_dict.has(old_key):
		notes_dict[new_key] = notes_dict[old_key]
		notes_dict.erase(old_key)
	else:
		ensure_note_created(dst_clean, final_title)
	_save_meta()

	invalidate_preview(src_clean, title_clean)
	invalidate_preview(dst_clean, final_title)

	if current_notebook == src_clean and current_note == title_clean:
		current_notebook = dst_clean
		current_note = final_title
	if _clipboard_note.get("folder", "") == src_clean and _clipboard_note.get("title", "") == title_clean:
		_clipboard_note["folder"] = dst_clean
		_clipboard_note["title"] = final_title

	note_moved.emit(src_clean, title_clean, dst_clean, final_title)
	refresh_dialog()
	return final_title


func copy_note(folder: String, note_title: String) -> void:
	var clean_f := sanitize_folder_path(folder)
	var clean_t := sanitize_name(note_title)
	if not FileAccess.file_exists(get_note_path(clean_f, clean_t)):
		return
	_clipboard_note = {"folder": clean_f, "title": clean_t}
	_sync_paste_button()


func has_copied_note() -> bool:
	if _clipboard_note.is_empty():
		return false
	var f := str(_clipboard_note.get("folder", ""))
	var t := str(_clipboard_note.get("title", ""))
	if f == "" or t == "":
		return false
	return FileAccess.file_exists(get_note_path(f, t))


func paste_note(dst_folder: String) -> String:
	if not has_copied_note():
		return ""
	var src_f := str(_clipboard_note["folder"])
	var src_t := str(_clipboard_note["title"])
	return duplicate_note_to(src_f, src_t, dst_folder)


func duplicate_note(folder: String, note_title: String) -> String:
	return duplicate_note_to(folder, note_title, folder)


func duplicate_note_to(src_folder: String, note_title: String, dst_folder: String) -> String:
	_load_meta()
	var src_clean := sanitize_folder_path(src_folder)
	var dst_clean := sanitize_folder_path(dst_folder)
	var title_clean := sanitize_name(note_title)
	var src_p := get_note_path(src_clean, title_clean)
	if not FileAccess.file_exists(src_p):
		return ""

	var dst_dir := get_folder_dir(dst_clean)
	if not DirAccess.dir_exists_absolute(dst_dir):
		DirAccess.make_dir_recursive_absolute(dst_dir)

	var final_title := _unique_paste_title(dst_clean, title_clean)
	var dst_p := get_note_path(dst_clean, final_title)
	if DirAccess.copy_absolute(src_p, dst_p) != OK:
		return ""

	var src_assets := get_note_assets_dir(src_clean, title_clean)
	var dst_assets := get_note_assets_dir(dst_clean, final_title)
	if DirAccess.dir_exists_absolute(src_assets):
		_copy_dir_recursive(src_assets, dst_assets)

	_rewrite_note_json_metadata(dst_p, dst_clean, title_clean, final_title)

	var now := Time.get_unix_time_from_system()
	_meta["notes"][_note_key(dst_clean, final_title)] = {
		"created_at": now,
		"last_opened_at": now,
		"pinned": false
	}
	_save_meta()
	invalidate_preview(dst_clean, final_title)
	refresh_dialog()
	return final_title


func rename_note(nb_name: String, old_title: String, new_title: String) -> String:
	_load_meta()
	var clean_folder := sanitize_folder_path(nb_name)
	var old_clean := sanitize_name(old_title)
	var new_clean := sanitize_name(new_title)
	if old_clean == new_clean:
		return ""
	var old_p := get_note_path(clean_folder, old_clean)
	var new_p := get_note_path(clean_folder, new_clean)
	if FileAccess.file_exists(old_p) and not FileAccess.file_exists(new_p):
		var old_assets := get_note_assets_dir(clean_folder, old_clean)
		var new_assets := get_note_assets_dir(clean_folder, new_clean)
		_close_open_pdfs_under(old_assets)
		DirAccess.rename_absolute(old_p, new_p)
		if old_assets != new_assets and DirAccess.dir_exists_absolute(old_assets) and not DirAccess.dir_exists_absolute(new_assets):
			DirAccess.rename_absolute(old_assets, new_assets)
		_rewrite_note_json_metadata(new_p, clean_folder, old_clean, new_clean)

		var notes_dict: Dictionary = _meta["notes"]
		var old_key := _note_key(clean_folder, old_clean)
		var new_key := _note_key(clean_folder, new_clean)
		if notes_dict.has(old_key):
			notes_dict[new_key] = notes_dict[old_key]
			notes_dict.erase(old_key)
			_save_meta()

		invalidate_preview(clean_folder, old_clean)
		invalidate_preview(clean_folder, new_clean)

		if current_notebook == clean_folder and current_note == old_clean:
			current_note = new_clean
		if _clipboard_note.get("folder", "") == clean_folder and _clipboard_note.get("title", "") == old_clean:
			_clipboard_note["title"] = new_clean
		note_renamed.emit(clean_folder, old_clean, new_clean)
		refresh_dialog()
		return new_clean
	refresh_dialog()
	return ""


func delete_note(nb_name: String, note_title: String) -> void:
	_load_meta()
	var clean_folder := sanitize_folder_path(nb_name)
	var clean_title := sanitize_name(note_title)
	var p := get_note_path(clean_folder, clean_title)
	var assets := get_note_assets_dir(clean_folder, clean_title)
	_close_open_pdfs_under(assets)
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(p)
	if DirAccess.dir_exists_absolute(assets):
		_remove_dir_recursive(assets)

	var notes_dict: Dictionary = _meta["notes"]
	var k := _note_key(clean_folder, clean_title)
	if notes_dict.has(k):
		notes_dict.erase(k)
		_save_meta()

	invalidate_preview(clean_folder, clean_title)
	if _clipboard_note.get("folder", "") == clean_folder and _clipboard_note.get("title", "") == clean_title:
		_clipboard_note.clear()

	note_deleted.emit(clean_folder, clean_title)

	if current_notebook == clean_folder and current_note == clean_title:
		var notes := get_notes_in_notebook(clean_folder)
		if not notes.is_empty():
			current_note = str(notes[0]["title"])
			note_opened.emit(current_notebook, current_note)
		else:
			current_note = "Quick Note"
			new_note_created.emit(current_notebook, current_note)

	refresh_dialog()


func _close_open_pdfs_under(dir_path: String) -> void:
	if not DirAccess.dir_exists_absolute(dir_path):
		return
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.to_lower().ends_with(".pdf"):
			PDFImporter.close_doc(ProjectSettings.globalize_path(dir_path + "/" + f))
	for d in dir.get_directories():
		_close_open_pdfs_under(dir_path + "/" + d)


# ---------------------------------------------------------------- Preview Thumbnail Rendering

func invalidate_preview(folder: String, title: String) -> void:
	var note_p := get_note_path(folder, title)
	_preview_cache.erase(note_p)
	var disk_cache := "%s/%s.png" % [_previews_dir(), note_p.md5_text()]
	if FileAccess.file_exists(disk_cache):
		DirAccess.remove_absolute(disk_cache)


func get_note_preview_texture(folder: String, title: String) -> ImageTexture:
	var note_p := get_note_path(folder, title)
	var mtime := int(FileAccess.get_modified_time(note_p)) if FileAccess.file_exists(note_p) else 0

	if _preview_cache.has(note_p):
		var cached: Dictionary = _preview_cache[note_p]
		if int(cached["mtime"]) == mtime:
			return cached["tex"]

	var pdir := _previews_dir()
	var disk_cache := "%s/%s.png" % [pdir, note_p.md5_text()]
	if FileAccess.file_exists(disk_cache) and mtime > 0:
		var cache_mtime := int(FileAccess.get_modified_time(disk_cache))
		if cache_mtime >= mtime:
			var loaded := Image.load_from_file(ProjectSettings.globalize_path(disk_cache))
			if loaded != null and not loaded.is_empty() and loaded.get_width() == PREVIEW_W and loaded.get_height() == PREVIEW_H:
				var ctex := ImageTexture.create_from_image(loaded)
				_preview_cache[note_p] = {"mtime": mtime, "tex": ctex}
				return ctex

	var img := _render_note_preview_image(note_p, PREVIEW_W, PREVIEW_H)
	if not DirAccess.dir_exists_absolute(pdir):
		DirAccess.make_dir_recursive_absolute(pdir)
	img.save_png(ProjectSettings.globalize_path(disk_cache))

	var tex := ImageTexture.create_from_image(img)
	_preview_cache[note_p] = {"mtime": mtime, "tex": tex}
	return tex


func _render_note_preview_image(note_path: String, w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var paper := Color(0.985, 0.985, 0.975, 1.0)
	if not FileAccess.file_exists(note_path):
		img.fill(paper)
		return img

	var parsed = JSON.parse_string(FileAccess.get_file_as_string(note_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		img.fill(paper)
		return img

	var d: Dictionary = parsed
	if d.has("paper_color"):
		paper = Color.html(str(d.get("paper_color")))
		paper.a = 1.0
	img.fill(paper)

	# Draw subtle background pattern
	var grid_type := int(d.get("grid_type", 0))
	if grid_type != 0:
		var lum := paper.r * 0.299 + paper.g * 0.587 + paper.b * 0.114
		var gcol := Color(0.65, 0.68, 0.72, 1.0) if lum > 0.5 else Color(0.32, 0.35, 0.42, 1.0)
		var g_step := 14
		if grid_type == 1: # DOTS
			for gy in range(g_step, h, g_step):
				for gx in range(g_step, w, g_step):
					img.set_pixel(gx, gy, gcol)
		elif grid_type == 2: # LINED
			for gy in range(g_step, h, g_step):
				for gx in range(0, w):
					img.set_pixel(gx, gy, paper.lerp(gcol, 0.45))
		elif grid_type == 3: # GRID
			for gy in range(0, h):
				var is_y := (gy % g_step) == 0 and gy > 0
				for gx in range(0, w):
					if is_y or ((gx % g_step) == 0 and gx > 0):
						img.set_pixel(gx, gy, paper.lerp(gcol, 0.4))

	var base_dir := note_path.get_base_dir()
	var img_dicts: Array[Dictionary] = []
	var hl_dicts: Array[Dictionary] = []
	var ink_dicts: Array[Dictionary] = []
	var txt_dicts: Array[Dictionary] = []

	if d.has("items") and typeof(d["items"]) == TYPE_ARRAY:
		for it in d["items"]:
			if typeof(it) != TYPE_DICTIONARY:
				continue
			var t := str(it.get("t", ""))
			var idata = it.get("d", null)
			if typeof(idata) != TYPE_DICTIONARY:
				continue
			if t == "i":
				img_dicts.append(idata)
			elif t == "s":
				if bool(idata.get("hl", idata.get("is_highlighter", false))):
					hl_dicts.append(idata)
				else:
					ink_dicts.append(idata)
			elif t == "t":
				txt_dicts.append(idata)
	else:
		if d.has("images") and typeof(d["images"]) == TYPE_ARRAY:
			for idata in d["images"]:
				if typeof(idata) == TYPE_DICTIONARY:
					img_dicts.append(idata)
		if d.has("strokes") and typeof(d["strokes"]) == TYPE_ARRAY:
			for sdata in d["strokes"]:
				if typeof(sdata) == TYPE_DICTIONARY:
					if bool(sdata.get("hl", sdata.get("is_highlighter", false))):
						hl_dicts.append(sdata)
					else:
						ink_dicts.append(sdata)
		if d.has("texts") and typeof(d["texts"]) == TYPE_ARRAY:
			for tdata in d["texts"]:
				if typeof(tdata) == TYPE_DICTIONARY:
					txt_dicts.append(tdata)

	# Compute combined world bounding box
	var has_bounds := false
	var bbox := Rect2()

	for idata in img_dicts:
		var r := Rect2(
			float(idata.get("x", 0.0)), float(idata.get("y", 0.0)),
			maxf(1.0, float(idata.get("w", 100.0))), maxf(1.0, float(idata.get("h", 100.0)))
		)
		bbox = r if not has_bounds else bbox.merge(r)
		has_bounds = true

	for s_arr in [hl_dicts, ink_dicts]:
		for sdata in s_arr:
			var pts: Array = sdata.get("pts", [])
			if pts.is_empty():
				continue
			var min_p := Vector2(INF, INF)
			var max_p := Vector2(-INF, -INF)
			var max_w := 3.0
			if pts[0] is Array:
				var step := maxi(1, pts.size() / 48)
				for i in range(0, pts.size(), step):
					var p = pts[i]
					if p is Array and p.size() >= 2:
						var vx := float(p[0])
						var vy := float(p[1])
						min_p.x = minf(min_p.x, vx)
						min_p.y = minf(min_p.y, vy)
						max_p.x = maxf(max_p.x, vx)
						max_p.y = maxf(max_p.y, vy)
			else:
				var pt_count := int(pts.size() / 3)
				var step := maxi(1, pt_count / 48)
				var idx := 0
				while idx < pt_count:
					var base := idx * 3
					var vx := float(pts[base])
					var vy := float(pts[base + 1])
					max_w = maxf(max_w, float(pts[base + 2]))
					min_p.x = minf(min_p.x, vx)
					min_p.y = minf(min_p.y, vy)
					max_p.x = maxf(max_p.x, vx)
					max_p.y = maxf(max_p.y, vy)
					if idx == pt_count - 1:
						break
					idx = mini(pt_count - 1, idx + step)
			if min_p.x < INF:
				var pad := maxf(2.0, max_w * 0.5)
				var sb := Rect2(min_p - Vector2(pad, pad), (max_p - min_p) + Vector2(pad * 2.0, pad * 2.0))
				bbox = sb if not has_bounds else bbox.merge(sb)
				has_bounds = true

	for tdata in txt_dicts:
		var txt_s := str(tdata.get("text", ""))
		if txt_s.is_empty():
			continue
		var px := float(tdata.get("x", 0.0))
		var py := float(tdata.get("y", 0.0))
		var fsz := maxf(10.0, float(tdata.get("size", tdata.get("font_size", 22.0))))
		var lines := txt_s.split("\n")
		var max_len := 1
		for ln in lines:
			max_len = maxi(max_len, ln.length())
		var est_w := maxf(40.0, float(max_len) * fsz * 0.58)
		var est_h := maxf(fsz * 1.2, float(lines.size()) * fsz * 1.35)
		var tb := Rect2(px, py, est_w, est_h)
		bbox = tb if not has_bounds else bbox.merge(tb)
		has_bounds = true

	if not has_bounds:
		return img

	if bbox.size.x < 16.0:
		bbox = bbox.grow_individual(8.0, 0.0, 8.0, 0.0)
	if bbox.size.y < 16.0:
		bbox = bbox.grow_individual(0.0, 8.0, 0.0, 8.0)

	var margin := 10.0
	var avail_w := float(w) - margin * 2.0
	var avail_h := float(h) - margin * 2.0
	var scale := minf(avail_w / maxf(1.0, bbox.size.x), avail_h / maxf(1.0, bbox.size.y))
	var off_x := (float(w) - bbox.size.x * scale) * 0.5 - bbox.position.x * scale
	var off_y := (float(h) - bbox.size.y * scale) * 0.5 - bbox.position.y * scale

	# 1. Draw images / PDF pages
	var max_imgs := mini(8, img_dicts.size())
	for ii in range(max_imgs):
		var idata := img_dicts[ii]
		var dst_x := roundi(float(idata.get("x", 0.0)) * scale + off_x)
		var dst_y := roundi(float(idata.get("y", 0.0)) * scale + off_y)
		var dst_w := maxi(2, roundi(float(idata.get("w", 100.0)) * scale))
		var dst_h := maxi(2, roundi(float(idata.get("h", 100.0)) * scale))
		var rel_p := str(idata.get("rel_path", ""))
		var loaded_img: Image = null
		if rel_p != "":
			var gp := ProjectSettings.globalize_path(base_dir + "/" + rel_p)
			if bool(idata.get("is_pdf", idata.get("is_pdf_page", false))):
				if PDFImporter.is_pdfium_available() and FileAccess.file_exists(gp):
					loaded_img = PDFImporter.render_page(gp, int(idata.get("page", idata.get("pdf_page", 0))), 0.5)
			elif FileAccess.file_exists(gp):
				loaded_img = Image.load_from_file(gp)
		if loaded_img != null and not loaded_img.is_empty():
			var scaled := loaded_img.duplicate() as Image
			if scaled.is_compressed():
				scaled.decompress()
			scaled.resize(dst_w, dst_h, Image.INTERPOLATE_BILINEAR)
			if scaled.get_format() != Image.FORMAT_RGBA8:
				scaled.convert(Image.FORMAT_RGBA8)
			img.blend_rect(scaled, Rect2i(0, 0, dst_w, dst_h), Vector2i(dst_x, dst_y))
		else:
			# Fallback crisp page placeholder rectangle
			var page_fill := Color(0.95, 0.96, 0.98, 1.0)
			var page_border := Color(0.75, 0.78, 0.84, 1.0)
			var x0 := clampi(dst_x, 0, w - 1)
			var y0 := clampi(dst_y, 0, h - 1)
			var x1 := clampi(dst_x + dst_w, 0, w)
			var y1 := clampi(dst_y + dst_h, 0, h)
			for py in range(y0, y1):
				for px in range(x0, x1):
					var is_b := (px == x0 or px == x1 - 1 or py == y0 or py == y1 - 1)
					img.set_pixel(px, py, page_border if is_b else page_fill)

	# 2. Draw highlighters
	for sdata in hl_dicts:
		_preview_draw_stroke(img, sdata, scale, off_x, off_y, true)

	# 3. Draw solid ink strokes
	for sdata in ink_dicts:
		_preview_draw_stroke(img, sdata, scale, off_x, off_y, false)

	# 4. Draw text representations
	for tdata in txt_dicts:
		var txt_s := str(tdata.get("text", ""))
		if txt_s.is_empty():
			continue
		var tcol := Color.html(str(tdata.get("color", "#1a1a1a")))
		tcol.a = 0.9
		var px := float(tdata.get("x", 0.0))
		var py := float(tdata.get("y", 0.0))
		var fsz := maxf(10.0, float(tdata.get("size", tdata.get("font_size", 22.0))))
		var lines := txt_s.split("\n")
		var line_h_world := fsz * 1.25
		var thick := maxi(0, mini(2, roundi(fsz * scale * 0.28)))
		for li in range(mini(12, lines.size())):
			var ln := lines[li].strip_edges()
			if ln.is_empty():
				continue
			var lx0 := roundi(px * scale + off_x)
			var ly0 := roundi((py + float(li) * line_h_world + fsz * 0.5) * scale + off_y)
			var lw := maxi(3, roundi(float(mini(48, ln.length())) * fsz * 0.55 * scale))
			_preview_draw_segment(img, Vector2i(lx0, ly0), Vector2i(lx0 + lw, ly0), tcol, thick, false)

	return img


func _preview_draw_stroke(img: Image, sdata: Dictionary, scale: float, off_x: float, off_y: float, is_hl: bool) -> void:
	var pts: Array = sdata.get("pts", [])
	if pts.is_empty():
		return
	var col := Color.html(str(sdata.get("color", sdata.get("col", "#111111"))))
	var op := float(sdata.get("op", 0.35 if is_hl else 1.0))
	col.a = clampf(op, 0.15, 0.65) if is_hl else 1.0

	var max_samples := 64
	var prev_set := false
	var prev_pt := Vector2i.ZERO
	if pts[0] is Array:
		var base_w := float(sdata.get("base_w", 3.0))
		var radius := maxi(0, roundi(base_w * scale * 0.45))
		if is_hl:
			radius = maxi(1, radius)
		var step := maxi(1, pts.size() / max_samples)
		var n := pts.size()
		var idx := 0
		while idx < n:
			var p = pts[idx]
			if p is Array and p.size() >= 2:
				var sp := Vector2i(roundi(float(p[0]) * scale + off_x), roundi(float(p[1]) * scale + off_y))
				if prev_set:
					_preview_draw_segment(img, prev_pt, sp, col, radius, is_hl)
				else:
					_preview_draw_disc(img, sp.x, sp.y, radius, col, is_hl)
					prev_set = true
				prev_pt = sp
			if idx == n - 1:
				break
			idx = mini(n - 1, idx + step)
	else:
		var pt_count := int(pts.size() / 3)
		var step := maxi(1, pt_count / max_samples)
		var idx := 0
		while idx < pt_count:
			var base := idx * 3
			var sp := Vector2i(
				roundi(float(pts[base]) * scale + off_x),
				roundi(float(pts[base + 1]) * scale + off_y)
			)
			var radius := maxi(0, roundi(float(pts[base + 2]) * scale * 0.45))
			if is_hl:
				radius = maxi(1, radius)
			if prev_set:
				_preview_draw_segment(img, prev_pt, sp, col, radius, is_hl)
			else:
				_preview_draw_disc(img, sp.x, sp.y, radius, col, is_hl)
				prev_set = true
			prev_pt = sp
			if idx == pt_count - 1:
				break
			idx = mini(pt_count - 1, idx + step)


func _preview_draw_disc(img: Image, cx: int, cy: int, r: int, col: Color, multiply: bool) -> void:
	var w := img.get_width()
	var h := img.get_height()
	if r <= 0:
		if cx >= 0 and cx < w and cy >= 0 and cy < h:
			_preview_blend_pixel(img, cx, cy, col, multiply)
		return
	var r2 := r * r
	for dy in range(-r, r + 1):
		var py := cy + dy
		if py < 0 or py >= h:
			continue
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r2:
				var px := cx + dx
				if px >= 0 and px < w:
					_preview_blend_pixel(img, px, py, col, multiply)


func _preview_draw_segment(img: Image, p0: Vector2i, p1: Vector2i, col: Color, r: int, multiply: bool) -> void:
	var dx := absi(p1.x - p0.x)
	var dy := absi(p1.y - p0.y)
	var sx := 1 if p0.x < p1.x else -1
	var sy := 1 if p0.y < p1.y else -1
	var err := dx - dy
	var x := p0.x
	var y := p0.y
	var guard := 0
	while guard < 1024:
		guard += 1
		_preview_draw_disc(img, x, y, r, col, multiply)
		if x == p1.x and y == p1.y:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy


func _preview_blend_pixel(img: Image, x: int, y: int, col: Color, multiply: bool) -> void:
	if not multiply:
		img.set_pixel(x, y, col)
		return
	var bg := img.get_pixel(x, y)
	var target := Color(bg.r * col.r, bg.g * col.g, bg.b * col.b, 1.0)
	img.set_pixel(x, y, bg.lerp(target, col.a))


# ---------------------------------------------------------------- UI Construction

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40

	# Fullscreen Backdrop
	modal_backdrop = ColorRect.new()
	modal_backdrop.color = Color(0.06, 0.07, 0.09, 0.96)
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal_backdrop)

	# Fullscreen Panel Card
	modal_card = PanelContainer.new()
	modal_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var c_style := StyleBoxFlat.new()
	c_style.bg_color = Color(0.095, 0.105, 0.13, 1.0)
	c_style.content_margin_left = 18
	c_style.content_margin_right = 18
	c_style.content_margin_top = 14
	c_style.content_margin_bottom = 14
	modal_card.add_theme_stylebox_override("panel", c_style)
	add_child(modal_card)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 12)
	modal_card.add_child(vbox)

	# --- Top Header Bar ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	vbox.add_child(header)

	header.add_child(UiIcons.make_icon_rect("library", 22.0))

	var title := Label.new()
	title.text = "Notes Browser"
	title.add_theme_font_size_override("font_size", 20)
	header.add_child(title)

	lbl_breadcrumb = Label.new()
	lbl_breadcrumb.text = ""
	lbl_breadcrumb.modulate = Color(0.75, 0.82, 0.95, 0.85)
	lbl_breadcrumb.add_theme_font_size_override("font_size", 14)
	header.add_child(lbl_breadcrumb)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	sort_option = OptionButton.new()
	sort_option.focus_mode = Control.FOCUS_NONE
	sort_option.add_item("Sort: Creation Date", 0)
	sort_option.add_item("Sort: Last Opened", 1)
	sort_option.select(1 if get_sort_mode() == SORT_LAST_OPENED else 0)
	sort_option.item_selected.connect(func(idx: int):
		set_sort_mode(SORT_LAST_OPENED if idx == 1 else SORT_CREATED)
	)
	header.add_child(sort_option)

	btn_paste_note = Button.new()
	UiIcons.apply_button_icon(btn_paste_note, "paste", 16.0, "Paste Note")
	btn_paste_note.focus_mode = Control.FOCUS_NONE
	btn_paste_note.tooltip_text = "Paste copied note into current folder (Ctrl+V)"
	btn_paste_note.pressed.connect(func():
		paste_note(selected_manager_notebook)
	)
	header.add_child(btn_paste_note)

	var b_import_pdf := Button.new()
	UiIcons.apply_button_icon(b_import_pdf, "import_pdf", 16.0, "PDF / .np")
	b_import_pdf.focus_mode = Control.FOCUS_NONE
	b_import_pdf.tooltip_text = "Import a PDF or .np file as a new note"
	b_import_pdf.pressed.connect(_on_import_pdf_as_note_pressed)
	header.add_child(b_import_pdf)

	var b_new_note := Button.new()
	UiIcons.apply_button_icon(b_new_note, "plus", 16.0, "New Note")
	b_new_note.focus_mode = Control.FOCUS_NONE
	b_new_note.pressed.connect(func():
		prompt_user("New Note Name:", "Untitled Note", func(nname: String):
			var clean := sanitize_name(nname)
			ensure_note_created(selected_manager_notebook, clean)
			new_note_created.emit(selected_manager_notebook, clean)
			close_manager()
		)
	)
	header.add_child(b_new_note)

	var b_close := Button.new()
	UiIcons.apply_button_icon(b_close, "close", 18.0)
	b_close.focus_mode = Control.FOCUS_NONE
	b_close.tooltip_text = "Close Notes Browser (Esc)"
	b_close.custom_minimum_size = Vector2(36, 32)
	b_close.pressed.connect(close_manager)
	header.add_child(b_close)

	vbox.add_child(HSeparator.new())

	# --- Main Split Pane (Left Folder Tree + Right Note Grid) ---
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.split_offset = 270
	vbox.add_child(split)

	# Left Sidepane: Collapsible Folder Tree
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(210, 0)
	var lp_style := StyleBoxFlat.new()
	lp_style.bg_color = Color(0.125, 0.135, 0.165, 1.0)
	lp_style.corner_radius_top_left = 8
	lp_style.corner_radius_top_right = 8
	lp_style.corner_radius_bottom_left = 8
	lp_style.corner_radius_bottom_right = 8
	lp_style.content_margin_left = 10
	lp_style.content_margin_right = 10
	lp_style.content_margin_top = 10
	lp_style.content_margin_bottom = 10
	left_panel.add_theme_stylebox_override("panel", lp_style)
	split.add_child(left_panel)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_col)

	var nb_header := HBoxContainer.new()
	nb_header.add_theme_constant_override("separation", 4)
	left_col.add_child(nb_header)

	var lbl_nb := Label.new()
	lbl_nb.text = "Folders"
	lbl_nb.add_theme_font_size_override("font_size", 15)
	lbl_nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nb_header.add_child(lbl_nb)

	var b_new_nb := Button.new()
	b_new_nb.text = "+ Folder"
	b_new_nb.focus_mode = Control.FOCUS_NONE
	b_new_nb.tooltip_text = "Create top-level folder"
	b_new_nb.pressed.connect(func():
		prompt_user("New Top-Level Folder:", "School", func(nname: String):
			create_folder("", nname)
		)
	)
	nb_header.add_child(b_new_nb)

	var b_new_sub := Button.new()
	b_new_sub.text = "+ Sub"
	b_new_sub.focus_mode = Control.FOCUS_NONE
	b_new_sub.tooltip_text = "Create subfolder inside selected folder"
	b_new_sub.pressed.connect(func():
		prompt_user("New Subfolder in \"%s\":" % selected_manager_notebook, "Topic", func(nname: String):
			create_folder(selected_manager_notebook, nname)
		)
	)
	nb_header.add_child(b_new_sub)

	root_drop_zone = _RootDropZone.new(self)
	left_col.add_child(root_drop_zone)

	var nb_scroll := ScrollContainer.new()
	nb_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nb_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(nb_scroll)

	folder_tree_box = VBoxContainer.new()
	folder_tree_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder_tree_box.add_theme_constant_override("separation", 3)
	nb_scroll.add_child(folder_tree_box)

	# Right Sidepane: Notes Grid
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(0.11, 0.12, 0.145, 1.0)
	rp_style.corner_radius_top_left = 8
	rp_style.corner_radius_top_right = 8
	rp_style.corner_radius_bottom_left = 8
	rp_style.corner_radius_bottom_right = 8
	rp_style.content_margin_left = 14
	rp_style.content_margin_right = 14
	rp_style.content_margin_top = 12
	rp_style.content_margin_bottom = 12
	right_panel.add_theme_stylebox_override("panel", rp_style)
	split.add_child(right_panel)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	right_panel.add_child(right_col)

	var notes_header := HBoxContainer.new()
	right_col.add_child(notes_header)

	lbl_notes_section_title = Label.new()
	lbl_notes_section_title.text = "Notes in General"
	lbl_notes_section_title.add_theme_font_size_override("font_size", 16)
	lbl_notes_section_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_header.add_child(lbl_notes_section_title)

	var hint_lbl := Label.new()
	hint_lbl.text = "Drag notes or folders onto folders to organize"
	hint_lbl.modulate = Color(1, 1, 1, 0.45)
	hint_lbl.add_theme_font_size_override("font_size", 12)
	notes_header.add_child(hint_lbl)

	notes_scroll = ScrollContainer.new()
	notes_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	notes_scroll.resized.connect(_update_grid_columns)
	notes_scroll.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed:
			_open_grid_context_menu()
	)
	right_col.add_child(notes_scroll)

	var grid_vbox := VBoxContainer.new()
	grid_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_vbox.add_theme_constant_override("separation", 10)
	notes_scroll.add_child(grid_vbox)

	lbl_empty_state = Label.new()
	lbl_empty_state.text = "No notes in this folder yet.\nClick \"➕ New Note\" or paste a copied note."
	lbl_empty_state.modulate = Color(1, 1, 1, 0.55)
	lbl_empty_state.visible = false
	grid_vbox.add_child(lbl_empty_state)

	notes_grid = GridContainer.new()
	notes_grid.columns = 4
	notes_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	notes_grid.add_theme_constant_override("h_separation", 14)
	notes_grid.add_theme_constant_override("v_separation", 14)
	grid_vbox.add_child(notes_grid)

	_build_context_menus()
	_build_prompt_popup()
	_build_drag_ghost()


func _build_drag_ghost() -> void:
	_drag_ghost = PanelContainer.new()
	_drag_ghost.z_index = 120
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.visible = false

	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(0.18, 0.24, 0.34, 0.94)
	gs.border_color = Color(0.5, 0.78, 1.0, 0.95)
	gs.border_width_left = 1
	gs.border_width_right = 1
	gs.border_width_top = 1
	gs.border_width_bottom = 1
	gs.corner_radius_top_left = 8
	gs.corner_radius_top_right = 8
	gs.corner_radius_bottom_left = 8
	gs.corner_radius_bottom_right = 8
	gs.content_margin_left = 8
	gs.content_margin_right = 10
	gs.content_margin_top = 6
	gs.content_margin_bottom = 6
	_drag_ghost.add_theme_stylebox_override("panel", gs)

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.add_child(h)

	_drag_ghost_thumb = TextureRect.new()
	_drag_ghost_thumb.custom_minimum_size = Vector2(27, 36)
	_drag_ghost_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag_ghost_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drag_ghost_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_drag_ghost_thumb)

	_drag_ghost_icon = UiIcons.make_icon_rect("file_text", 16.0)
	h.add_child(_drag_ghost_icon)

	_drag_ghost_label = Label.new()
	_drag_ghost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_drag_ghost_label)
	add_child(_drag_ghost)


func _clear_browser_drag() -> void:
	_drag_candidate.clear()
	_drag_active = false
	if _drag_ghost != null:
		_drag_ghost.visible = false
	_set_drag_hover_target(null)


func _set_drag_hover_target(target: Control) -> void:
	if _drag_hover_target == target:
		return
	if _drag_hover_target != null and is_instance_valid(_drag_hover_target):
		if _drag_hover_target.has_method("set_drop_highlight"):
			_drag_hover_target.set_drop_highlight(false)
	_drag_hover_target = target
	if _drag_hover_target != null and is_instance_valid(_drag_hover_target):
		if _drag_hover_target.has_method("set_drop_highlight"):
			_drag_hover_target.set_drop_highlight(true)


func _begin_drag_candidate(payload: Dictionary, global_pos: Vector2, touch_idx: int) -> void:
	_clear_browser_drag()
	_drag_candidate = payload.duplicate()
	_drag_candidate["start_pos"] = global_pos
	_drag_candidate["touch_idx"] = touch_idx


func _can_accept_browser_drop(target: Control, payload: Dictionary) -> bool:
	if target == null or not is_instance_valid(target) or payload.is_empty():
		return false
	var dtype := str(payload.get("type", ""))
	if target == root_drop_zone:
		if dtype == "folder":
			return str(payload.get("path", "")).contains("/")
		return false
	if target is _FolderRow:
		var dst_path := (target as _FolderRow).folder_path
		if dtype == "note":
			return str(payload.get("folder", "")) != dst_path
		elif dtype == "folder":
			var src_p := str(payload.get("path", ""))
			if src_p == "" or src_p == dst_path or dst_path.begins_with(src_p + "/"):
				return false
			var sp_idx := src_p.rfind("/")
			var cur_parent := "" if sp_idx == -1 else src_p.substr(0, sp_idx)
			return cur_parent != dst_path
	return false


func _find_browser_drop_target(global_pos: Vector2, payload: Dictionary) -> Control:
	if root_drop_zone != null and root_drop_zone.get_global_rect().has_point(global_pos):
		if _can_accept_browser_drop(root_drop_zone, payload):
			return root_drop_zone
	for row in _folder_rows:
		if is_instance_valid(row) and (row as Control).get_global_rect().has_point(global_pos):
			if _can_accept_browser_drop(row, payload):
				return row
	return null


func _update_browser_drag(global_pos: Vector2) -> void:
	var start_pos: Vector2 = _drag_candidate.get("start_pos", global_pos)
	if not _drag_active:
		if global_pos.distance_to(start_pos) < DRAG_THRESHOLD_PX:
			return
		if str(_drag_candidate.get("type", "")) == "folder" and str(_drag_candidate.get("path", "")) == DEFAULT_FOLDER:
			return
		_drag_active = true
		if _drag_ghost != null:
			var dtype := str(_drag_candidate.get("type", ""))
			if dtype == "note":
				var thumb_t: Variant = _drag_candidate.get("thumb", null)
				_drag_ghost_thumb.texture = thumb_t if thumb_t is Texture2D else null
				_drag_ghost_thumb.visible = (_drag_ghost_thumb.texture != null)
				_drag_ghost_icon.texture = UiIcons.get_icon("file_text", 16.0)
				_drag_ghost_label.text = str(_drag_candidate.get("title", ""))
			else:
				_drag_ghost_thumb.visible = false
				_drag_ghost_icon.texture = UiIcons.get_icon("folder", 16.0)
				_drag_ghost_label.text = str(_drag_candidate.get("path", "")).get_file()
			_drag_ghost.reset_size()
			_drag_ghost.visible = true

	if _drag_ghost != null:
		_drag_ghost.position = global_pos + Vector2(14, 14)

	var target := _find_browser_drop_target(global_pos, _drag_candidate)
	_set_drag_hover_target(target)
	if get_viewport() != null:
		get_viewport().set_input_as_handled()


func _finish_browser_drag(global_pos: Vector2) -> void:
	var payload := _drag_candidate.duplicate()
	var was_active := _drag_active
	_clear_browser_drag()
	if payload.is_empty():
		return

	var dtype := str(payload.get("type", ""))
	if was_active:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		var target := _find_browser_drop_target(global_pos, payload)
		if target == root_drop_zone and dtype == "folder":
			move_folder(str(payload.get("path", "")), "")
		elif target is _FolderRow:
			var dst_path := (target as _FolderRow).folder_path
			if dtype == "note":
				move_note(str(payload.get("folder", "")), str(payload.get("title", "")), dst_path)
			elif dtype == "folder":
				move_folder(str(payload.get("path", "")), dst_path)
	else:
		if dtype == "note":
			var f := str(payload.get("folder", ""))
			var t := str(payload.get("title", ""))
			mark_note_opened(f, t)
			note_opened.emit(f, t)
			close_manager()
		elif dtype == "folder":
			selected_manager_notebook = str(payload.get("path", DEFAULT_FOLDER))
			refresh_dialog()


func _build_context_menus() -> void:
	note_context_menu = PopupMenu.new()
	note_context_menu.add_item("Open Note", 0)
	note_context_menu.add_item("Pin to Top", 1)
	note_context_menu.add_separator()
	note_context_menu.add_item("Rename...", 2)
	note_context_menu.add_item("Copy Note", 3)
	note_context_menu.add_item("Duplicate Here", 4)
	note_context_menu.add_separator()
	note_context_menu.add_item("Delete Note", 5)
	note_context_menu.id_pressed.connect(_on_note_context_id)
	add_child(note_context_menu)

	grid_context_menu = PopupMenu.new()
	grid_context_menu.add_item("New Note...", 0)
	grid_context_menu.add_item("Paste Note", 1)
	grid_context_menu.add_item("Import PDF / .np as Note...", 2)
	grid_context_menu.id_pressed.connect(_on_grid_context_id)
	add_child(grid_context_menu)


func _open_note_context_menu(folder: String, title: String, global_pos: Vector2) -> void:
	_ctx_folder = folder
	_ctx_title = title
	var pin_idx := note_context_menu.get_item_index(1)
	if pin_idx != -1:
		note_context_menu.set_item_text(pin_idx, "Unpin" if is_note_pinned(folder, title) else "Pin to Top")
	note_context_menu.position = Vector2i(global_pos)
	note_context_menu.reset_size()
	note_context_menu.popup()


func _open_grid_context_menu() -> void:
	var paste_idx := grid_context_menu.get_item_index(1)
	if paste_idx != -1:
		grid_context_menu.set_item_disabled(paste_idx, not has_copied_note())
	grid_context_menu.position = Vector2i(get_global_mouse_position())
	grid_context_menu.reset_size()
	grid_context_menu.popup()


func _on_note_context_id(id: int) -> void:
	var f := _ctx_folder
	var t := _ctx_title
	if f == "" or t == "":
		return
	match id:
		0:
			mark_note_opened(f, t)
			note_opened.emit(f, t)
			close_manager()
		1:
			toggle_note_pin(f, t)
		2:
			prompt_user("Rename Note:", t, func(new_name: String):
				rename_note(f, t, new_name)
			)
		3:
			copy_note(f, t)
		4:
			duplicate_note(f, t)
		5:
			delete_note(f, t)


func _on_grid_context_id(id: int) -> void:
	match id:
		0:
			prompt_user("New Note Name:", "Untitled Note", func(nname: String):
				var clean := sanitize_name(nname)
				ensure_note_created(selected_manager_notebook, clean)
				new_note_created.emit(selected_manager_notebook, clean)
				close_manager()
			)
		1:
			paste_note(selected_manager_notebook)
		2:
			_on_import_pdf_as_note_pressed()


func _update_grid_columns() -> void:
	if notes_scroll == null or notes_grid == null:
		return
	var avail := notes_scroll.size.x
	if avail <= 10.0:
		avail = 900.0
	notes_grid.columns = maxi(1, int(floor((avail - 16.0) / 224.0)))


func _sync_paste_button() -> void:
	if btn_paste_note == null:
		return
	var can_paste := has_copied_note()
	btn_paste_note.disabled = not can_paste
	if can_paste:
		btn_paste_note.tooltip_text = "Paste \"%s\" into %s (Ctrl+V)" % [str(_clipboard_note["title"]), selected_manager_notebook]
	else:
		btn_paste_note.tooltip_text = "Copy a note first to paste it"


func _build_prompt_popup() -> void:
	prompt_popup = PanelContainer.new()
	prompt_popup.custom_minimum_size = Vector2(340, 120)
	prompt_popup.set_anchors_preset(Control.PRESET_CENTER)
	prompt_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_popup.grow_vertical = Control.GROW_DIRECTION_BOTH
	prompt_popup.visible = false

	var p_style := StyleBoxFlat.new()
	p_style.bg_color = Color(0.18, 0.20, 0.25, 0.99)
	p_style.border_color = Color(0.35, 0.45, 0.65, 0.9)
	p_style.border_width_left = 1
	p_style.border_width_right = 1
	p_style.border_width_top = 1
	p_style.border_width_bottom = 1
	p_style.corner_radius_top_left = 10
	p_style.corner_radius_top_right = 10
	p_style.corner_radius_bottom_left = 10
	p_style.corner_radius_bottom_right = 10
	p_style.content_margin_left = 14
	p_style.content_margin_right = 14
	p_style.content_margin_top = 12
	p_style.content_margin_bottom = 12
	prompt_popup.add_theme_stylebox_override("panel", p_style)
	add_child(prompt_popup)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 8)
	prompt_popup.add_child(pv)

	lbl_prompt_title = Label.new()
	lbl_prompt_title.text = "Enter Name:"
	pv.add_child(lbl_prompt_title)

	prompt_line_edit = LineEdit.new()
	pv.add_child(prompt_line_edit)

	prompt_line_edit.text_submitted.connect(func(text: String):
		var val := text.strip_edges()
		prompt_popup.visible = false
		if val != "" and prompt_action_callable.is_valid():
			prompt_action_callable.call(val)
	)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	pv.add_child(btns)

	var b_cancel := Button.new()
	b_cancel.text = "Cancel"
	b_cancel.pressed.connect(func(): prompt_popup.visible = false)
	btns.add_child(b_cancel)

	var b_ok := Button.new()
	b_ok.text = "OK"
	b_ok.pressed.connect(func():
		var val := prompt_line_edit.text.strip_edges()
		prompt_popup.visible = false
		if val != "" and prompt_action_callable.is_valid():
			prompt_action_callable.call(val)
	)
	btns.add_child(b_ok)


func prompt_user(dialog_title: String, default_text: String, on_confirm: Callable) -> void:
	if lbl_prompt_title != null:
		lbl_prompt_title.text = dialog_title
	if prompt_line_edit != null:
		prompt_line_edit.text = default_text
	prompt_action_callable = on_confirm
	prompt_popup.visible = true
	prompt_line_edit.grab_focus()
	prompt_line_edit.select_all()


# ---------------------------------------------------------------- Refresh UI

func refresh_dialog() -> void:
	if folder_tree_box == null or notes_grid == null:
		return

	_clear_browser_drag()
	_load_meta()
	ensure_notebooks_structure()

	if not DirAccess.dir_exists_absolute(get_folder_dir(selected_manager_notebook)):
		var all_f := get_all_folders()
		selected_manager_notebook = all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER

	if lbl_breadcrumb != null:
		lbl_breadcrumb.text = " / " + selected_manager_notebook.replace("/", " / ")
	if sort_option != null:
		sort_option.select(1 if get_sort_mode() == SORT_LAST_OPENED else 0)
	_sync_paste_button()

	# 1. Rebuild collapsible folder tree
	_folder_rows.clear()
	for c in folder_tree_box.get_children():
		folder_tree_box.remove_child(c)
		c.queue_free()

	var top_folders := get_direct_subfolders("")
	for tf in top_folders:
		_add_folder_tree_rows(tf, 0)

	# 2. Rebuild note cards grid
	for c in notes_grid.get_children():
		notes_grid.remove_child(c)
		c.queue_free()

	var notes := get_notes_in_notebook(selected_manager_notebook)
	lbl_notes_section_title.text = "%s (%d)" % [selected_manager_notebook.replace("/", " / "), notes.size()]
	_update_grid_columns()

	if notes.is_empty():
		lbl_empty_state.visible = true
		return
	lbl_empty_state.visible = false

	for n in notes:
		var card := _NoteCard.new(self, selected_manager_notebook, n)
		notes_grid.add_child(card)


func _add_folder_tree_rows(folder_path: String, depth: int) -> void:
	var children := get_direct_subfolders(folder_path)
	var has_children := not children.is_empty()
	var collapsed := is_folder_collapsed(folder_path)
	var row := _FolderRow.new(self, folder_path, depth, has_children, collapsed)
	folder_tree_box.add_child(row)
	_folder_rows.append(row)
	if has_children and not collapsed:
		for ch in children:
			_add_folder_tree_rows(ch, depth + 1)


func _on_import_pdf_as_note_pressed() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_file_picker(["pdf", "np", "public.data"], "import_pdf_note")
		return
	if pdf_file_dialog == null:
		pdf_file_dialog = FileDialog.new()
		pdf_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
		pdf_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		pdf_file_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		pdf_file_dialog.filters = PackedStringArray([
			"*.pdf, *.np ; PDF Documents & Notein Notes (*.pdf, *.np)",
			"*.pdf ; PDF Document",
			"*.np ; Notein Note Archive (*.np)"
		])
		pdf_file_dialog.file_selected.connect(_on_pdf_file_selected)
		add_child(pdf_file_dialog)
	pdf_file_dialog.popup_file_dialog()


func import_picked_pdf_as_note(path: String) -> void:
	_on_pdf_file_selected(path)


func _on_pdf_file_selected(path: String) -> void:
	var raw_name := path.get_file().get_basename()
	if path.get_extension().to_lower() == "np":
		if NPImporter.is_bulk_np(path):
			pdf_note_imported.emit(selected_manager_notebook, sanitize_name(raw_name), path)
			return
		var peeked := NPImporter.peek_note_title(path)
		if peeked != "":
			raw_name = peeked
	var note_title := sanitize_name(raw_name)
	ensure_note_created(selected_manager_notebook, note_title)
	pdf_note_imported.emit(selected_manager_notebook, note_title, path)
	close_manager()


# ---------------------------------------------------------------- Tree Row, Root Drop Zone & Note Card Inner Classes

class _RootDropZone:
	extends PanelContainer
	var manager: NotesManager
	var _lbl: Label
	var _style_normal: StyleBoxFlat
	var _style_hover: StyleBoxFlat

	func _init(p_mgr: NotesManager) -> void:
		manager = p_mgr
		_style_normal = StyleBoxFlat.new()
		_style_normal.bg_color = Color(0.16, 0.175, 0.215, 0.7)
		_style_normal.corner_radius_top_left = 5
		_style_normal.corner_radius_top_right = 5
		_style_normal.corner_radius_bottom_left = 5
		_style_normal.corner_radius_bottom_right = 5
		_style_normal.content_margin_left = 8
		_style_normal.content_margin_right = 8
		_style_normal.content_margin_top = 4
		_style_normal.content_margin_bottom = 4

		_style_hover = _style_normal.duplicate()
		_style_hover.bg_color = Color(0.24, 0.38, 0.56, 0.9)
		_style_hover.border_color = Color(0.45, 0.72, 1.0, 1.0)
		_style_hover.border_width_left = 1
		_style_hover.border_width_right = 1
		_style_hover.border_width_top = 1
		_style_hover.border_width_bottom = 1

		add_theme_stylebox_override("panel", _style_normal)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		row.add_child(UiIcons.make_icon_rect("arrow_up", 13.0, Color(1, 1, 1, 0.55)))
		_lbl = Label.new()
		_lbl.text = "Top Level (Drop subfolder here)"
		_lbl.modulate = Color(1, 1, 1, 0.55)
		_lbl.add_theme_font_size_override("font_size", 11)
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_lbl)

	func set_drop_highlight(active: bool) -> void:
		add_theme_stylebox_override("panel", _style_hover if active else _style_normal)


class _FolderRow:
	extends PanelContainer
	var manager: NotesManager
	var folder_path: String
	var _style_base: StyleBoxFlat
	var _style_hover: StyleBoxFlat

	func _init(p_mgr: NotesManager, p_path: String, depth: int, has_children: bool, collapsed: bool) -> void:
		manager = p_mgr
		folder_path = p_path
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var is_sel := (folder_path == manager.selected_manager_notebook)
		_style_base = StyleBoxFlat.new()
		_style_base.bg_color = Color(0.22, 0.29, 0.42, 0.95) if is_sel else Color(0.15, 0.165, 0.20, 0.55)
		_style_base.corner_radius_top_left = 6
		_style_base.corner_radius_top_right = 6
		_style_base.corner_radius_bottom_left = 6
		_style_base.corner_radius_bottom_right = 6
		_style_base.content_margin_left = 4
		_style_base.content_margin_right = 4
		_style_base.content_margin_top = 3
		_style_base.content_margin_bottom = 3

		_style_hover = _style_base.duplicate()
		_style_hover.bg_color = Color(0.26, 0.42, 0.62, 0.95)
		_style_hover.border_color = Color(0.5, 0.78, 1.0, 1.0)
		_style_hover.border_width_left = 1
		_style_hover.border_width_right = 1
		_style_hover.border_width_top = 1
		_style_hover.border_width_bottom = 1

		add_theme_stylebox_override("panel", _style_base)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		add_child(row)

		if depth > 0:
			var indent := Control.new()
			indent.custom_minimum_size = Vector2(depth * 16, 0)
			indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(indent)

		if has_children:
			var b_exp := Button.new()
			UiIcons.apply_button_icon(b_exp, "chevron_right" if collapsed else "chevron_down", 13.0)
			b_exp.flat = true
			b_exp.focus_mode = Control.FOCUS_NONE
			b_exp.custom_minimum_size = Vector2(22, 24)
			b_exp.tooltip_text = "Expand / Collapse subfolders"
			b_exp.pressed.connect(func():
				manager.toggle_folder_collapsed(folder_path)
			)
			row.add_child(b_exp)
		else:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(22, 24)
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sp)

		var leaf := folder_path.get_file()
		row.add_child(UiIcons.make_icon_rect("folder_open" if is_sel else "folder", 15.0, Color(0.75, 0.88, 1.0) if is_sel else Color(0.85, 0.87, 0.92)))
		var lbl := Label.new()
		lbl.text = leaf
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.tooltip_text = folder_path
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

		var b_sub := Button.new()
		UiIcons.apply_button_icon(b_sub, "plus", 13.0)
		b_sub.flat = true
		b_sub.focus_mode = Control.FOCUS_NONE
		b_sub.custom_minimum_size = Vector2(22, 24)
		b_sub.tooltip_text = "Create subfolder"
		b_sub.pressed.connect(func():
			manager.prompt_user("New Subfolder in \"%s\":" % folder_path, "Subfolder", func(nname: String):
				manager.create_folder(folder_path, nname)
			)
		)
		row.add_child(b_sub)

		if folder_path != DEFAULT_FOLDER:
			var b_ren := Button.new()
			UiIcons.apply_button_icon(b_ren, "pen", 13.0)
			b_ren.flat = true
			b_ren.focus_mode = Control.FOCUS_NONE
			b_ren.custom_minimum_size = Vector2(22, 24)
			b_ren.tooltip_text = "Rename Folder"
			b_ren.pressed.connect(func():
				manager.prompt_user("Rename Folder:", folder_path.get_file(), func(new_name: String):
					manager.rename_folder(folder_path, new_name)
				)
			)
			row.add_child(b_ren)

			var b_del := Button.new()
			UiIcons.apply_button_icon(b_del, "trash", 13.0)
			b_del.flat = true
			b_del.focus_mode = Control.FOCUS_NONE
			b_del.custom_minimum_size = Vector2(24, 24)
			b_del.tooltip_text = "Delete Folder"
			b_del.pressed.connect(func():
				manager.delete_folder(folder_path)
			)
			row.add_child(b_del)

	func set_drop_highlight(active: bool) -> void:
		add_theme_stylebox_override("panel", _style_hover if active else _style_base)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			manager._begin_drag_candidate({"type": "folder", "path": folder_path}, get_global_transform() * event.position, -1)
		elif event is InputEventScreenTouch and event.pressed:
			manager._begin_drag_candidate({"type": "folder", "path": folder_path}, get_global_transform() * event.position, event.index)


class _NoteCard:
	extends PanelContainer
	var manager: NotesManager
	var folder_path: String
	var note_title: String
	var _thumb_tex: Texture2D

	func _init(p_mgr: NotesManager, p_folder: String, info: Dictionary) -> void:
		manager = p_mgr
		folder_path = p_folder
		note_title = str(info.get("title", ""))
		var pinned := bool(info.get("pinned", false))
		var mod_str := str(info.get("modified", ""))
		var is_active := (manager.current_notebook == folder_path and manager.current_note == note_title)

		custom_minimum_size = Vector2(210, 212)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "%s\n%s" % [note_title, mod_str]

		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.18, 0.22, 0.29, 0.96) if is_active else Color(0.15, 0.165, 0.20, 0.95)
		style.border_color = Color(0.95, 0.78, 0.25, 0.95) if pinned else (Color(0.45, 0.68, 1.0, 0.9) if is_active else Color(0.24, 0.27, 0.33, 0.85))
		style.border_width_left = 2 if (pinned or is_active) else 1
		style.border_width_right = 2 if (pinned or is_active) else 1
		style.border_width_top = 2 if (pinned or is_active) else 1
		style.border_width_bottom = 2 if (pinned or is_active) else 1
		style.corner_radius_top_left = 10
		style.corner_radius_top_right = 10
		style.corner_radius_bottom_left = 10
		style.corner_radius_bottom_right = 10
		style.content_margin_left = 8
		style.content_margin_right = 8
		style.content_margin_top = 8
		style.content_margin_bottom = 8
		add_theme_stylebox_override("panel", style)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vbox)

		# Preview area with overlaid pin & menu buttons
		var preview_frame := PanelContainer.new()
		preview_frame.custom_minimum_size = Vector2(180, 240)
		preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pf_style := StyleBoxFlat.new()
		pf_style.bg_color = Color(0.96, 0.96, 0.95, 1.0)
		pf_style.corner_radius_top_left = 6
		pf_style.corner_radius_top_right = 6
		pf_style.corner_radius_bottom_left = 6
		pf_style.corner_radius_bottom_right = 6
		preview_frame.add_theme_stylebox_override("panel", pf_style)
		vbox.add_child(preview_frame)

		var thumb := TextureRect.new()
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_thumb_tex = manager.get_note_preview_texture(folder_path, note_title)
		thumb.texture = _thumb_tex
		preview_frame.add_child(thumb)

		var overlay_bar := HBoxContainer.new()
		overlay_bar.alignment = BoxContainer.ALIGNMENT_END
		overlay_bar.add_theme_constant_override("separation", 3)
		overlay_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		preview_frame.add_child(overlay_bar)

		var b_pin := Button.new()
		UiIcons.apply_button_icon(b_pin, "pin", 15.0)
		b_pin.focus_mode = Control.FOCUS_NONE
		b_pin.custom_minimum_size = Vector2(26, 26)
		b_pin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b_pin.tooltip_text = "Unpin note" if pinned else "Pin note to top of folder"
		b_pin.modulate = Color(1.0, 0.85, 0.25, 1.0) if pinned else Color(0.5, 0.5, 0.55, 0.55)
		b_pin.pressed.connect(func():
			manager.toggle_note_pin(folder_path, note_title)
		)
		overlay_bar.add_child(b_pin)

		var b_menu := Button.new()
		UiIcons.apply_button_icon(b_menu, "more_horizontal", 15.0)
		b_menu.focus_mode = Control.FOCUS_NONE
		b_menu.custom_minimum_size = Vector2(26, 26)
		b_menu.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b_menu.tooltip_text = "Note actions (Rename, Copy, Delete...)"
		b_menu.pressed.connect(func():
			manager._open_note_context_menu(folder_path, note_title, b_menu.get_screen_position() + Vector2(0, b_menu.size.y))
		)
		overlay_bar.add_child(b_menu)

		# Title underneath preview
		var lbl_title := Label.new()
		lbl_title.text = note_title
		lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_title.clip_text = true
		lbl_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl_title.add_theme_font_size_override("font_size", 14)
		lbl_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if pinned:
			var title_row := HBoxContainer.new()
			title_row.alignment = BoxContainer.ALIGNMENT_CENTER
			title_row.add_theme_constant_override("separation", 4)
			title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_row.add_child(UiIcons.make_icon_rect("pin", 12.0, Color(1.0, 0.85, 0.25)))
			lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			title_row.add_child(lbl_title)
			var bal := Control.new()
			bal.custom_minimum_size = Vector2(12, 0)
			bal.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_row.add_child(bal)
			vbox.add_child(title_row)
		else:
			vbox.add_child(lbl_title)

		var lbl_sub := Label.new()
		lbl_sub.text = ("Open - " + mod_str) if is_active else mod_str
		lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl_sub.modulate = Color(0.55, 0.80, 1.0, 0.95) if is_active else Color(1, 1, 1, 0.5)
		lbl_sub.add_theme_font_size_override("font_size", 11)
		lbl_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(lbl_sub)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				manager._begin_drag_candidate({
					"type": "note",
					"folder": folder_path,
					"title": note_title,
					"thumb": _thumb_tex
				}, get_global_transform() * event.position, -1)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				manager._open_note_context_menu(folder_path, note_title, get_global_mouse_position())
		elif event is InputEventScreenTouch and event.pressed:
			manager._begin_drag_candidate({
				"type": "note",
				"folder": folder_path,
				"title": note_title,
				"thumb": _thumb_tex
			}, get_global_transform() * event.position, event.index)
