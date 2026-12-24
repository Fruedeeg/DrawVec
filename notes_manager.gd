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
signal local_files_changed()
signal sync_requested()
signal backup_requested()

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
var _manager_opened_once := false

# Metadata & caches
var _meta_loaded := false
var _meta_loaded_root := ""
var _meta: Dictionary = {
	"sort_mode": SORT_CREATED,
	"collapsed_folders": {},
	"last_folder": "",
	"notes": {}
}
var _clipboard_note: Dictionary = {}   # {"folder": String, "title": String} (legacy single-note mirror)
var _clipboard_items: Array[Dictionary] = [] # [{"type": "note", "folder", "title"} | {"type": "folder", "path"}]
var _preview_cache: Dictionary = {}    # note_path -> {"mtime": int, "tex": ImageTexture, "stale": bool}

# Background write & async preview pipeline
var _write_mutex: Mutex = Mutex.new()
var _active_write_entries: Array[Dictionary] = [] # {"path": String, "tid": int, "done": bool}
var _preview_gen: int = 0
var _preview_mutex: Mutex = Mutex.new()
var _preview_job_queue: Array[Dictionary] = []
var _preview_results: Array[Dictionary] = []
var _preview_inflight: Dictionary = {}      # note_path -> true
var _preview_task_ids: Array[int] = []
var _preview_active_workers: int = 0
const MAX_PREVIEW_WORKERS := 4
const INITIAL_CARD_BATCH := 16
const FRAME_CARD_BATCH := 10
var _preview_card_map: Dictionary = {}      # note_path -> _NoteCard
var _preview_placeholder_tex: ImageTexture = null
var _preview_queued_set: Dictionary = {}
var _previews_dir_ready: bool = false
var _pending_card_infos: Array[Dictionary] = []
var _rendered_folder: String = ""
var _rendered_titles := PackedStringArray()
var _rendered_sort_mode: String = ""
var can_close_to_canvas: bool = true
var _btn_close_manager: Button
var _btn_sync_manager: Button
var sync_badge_enabled: bool = false
var synced_folder_path: String = ""

# Multi-select & bulk actions state
var _multi_select_mode: bool = false
var _selected_notes: Dictionary = {}        # title -> true
var _selected_folders: Dictionary = {}      # full_folder_path -> true
var _displayed_subfolders: Array[String] = []
var _displayed_note_titles: Array[String] = []
var _last_selected_note_title: String = ""
var _card_by_title: Dictionary = {}         # title -> _NoteCard
var _folder_card_by_path: Dictionary = {}   # folder_path -> _FolderCard
var _folder_row_by_path: Dictionary = {}    # folder_path -> _FolderRow

# UI Node References
var modal_backdrop: ColorRect
var modal_card: PanelContainer
var lbl_breadcrumb: Label
var sort_option: OptionButton
var btn_paste_note: Button
var btn_select_mode: Button
var btn_backup_all: Button
var bulk_action_bar: PanelContainer
var lbl_bulk_count: Label
var btn_bulk_all: Button
var btn_bulk_copy: Button
var btn_bulk_duplicate: Button
var btn_bulk_move: Button
var btn_bulk_delete: Button
var bulk_move_menu: PopupMenu
var _lbl_browser_status: Label
var _status_timer: Timer
var folder_tree_box: VBoxContainer
var root_drop_zone: Control
var notes_scroll: ScrollContainer
var notes_grid: GridContainer
var lbl_notes_section_title: Label
var lbl_empty_state: Label
var _modal_card_style: StyleBoxFlat
var _left_panel_style: StyleBoxFlat
var _right_panel_style: StyleBoxFlat
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _header_title_lbl: Label
var _theme_accent_bar: TextureRect
var _theme_charm_box: HBoxContainer
var _forest_moss_bg: TextureRect
var _hint_lbl: Label
var _btn_toggle_folders: Button
var _is_compact_layout := false
var _portrait_folders_open := false
var _current_card_w: float = 210.0

# Prompt popup
var lbl_prompt_title: Label
var prompt_popup: PanelContainer
var prompt_line_edit: LineEdit
var prompt_action_callable: Callable

# Context menus
var note_context_menu: PopupMenu
var folder_context_menu: PopupMenu
var grid_context_menu: PopupMenu
var _ctx_folder: String = ""
var _ctx_title: String = ""
var _ctx_target_folder: String = ""

# Unified Mouse/Touch Drag-and-Drop State
var _folder_rows: Array = []
var _folder_cards: Array = []
var _rendered_subfolders := PackedStringArray()
var _drag_candidate: Dictionary = {}
var _drag_active := false
var _drag_hold_ready := false
var _drag_scrolling := false
var _drag_scroll_start_val: int = 0
var _drag_hold_timer: Timer
var _drag_ghost: PanelContainer
var _drag_ghost_icon: TextureRect
var _drag_ghost_thumb: TextureRect
var _drag_ghost_label: Label
var _drag_hover_target: Control = null
const DRAG_THRESHOLD_PX := 10.0
const NOTE_DRAG_HOLD_SEC := 0.28
var _ui_built: bool = false
var _cached_theme_pal: Dictionary = {}
var _cached_theme_deco: bool = true
var _theme_dirty: bool = false


func _ensure_ui_built() -> void:
	if _ui_built:
		if _theme_dirty and not _cached_theme_pal.is_empty():
			_theme_dirty = false
			apply_ui_theme(_cached_theme_pal, _cached_theme_deco, true)
			UiIcons.refresh_tree_icons(self)
		return
	_ui_built = true
	_build_ui()
	if not _cached_theme_pal.is_empty():
		_theme_dirty = false
		apply_ui_theme(_cached_theme_pal, _cached_theme_deco, true)


func _ready() -> void:
	ensure_notebooks_structure()
	_load_meta()
	visible = false
	set_process(false)


func _exit_tree() -> void:
	_bump_preview_gen()
	wait_pending_writes()
	InkCanvas.wait_all_detached_tasks()
	for tid in _preview_task_ids:
		WorkerThreadPool.wait_for_task_completion(tid)
	_preview_task_ids.clear()
	_preview_mutex.lock()
	_preview_results.clear()
	_preview_mutex.unlock()
	_preview_job_queue.clear()
	_preview_inflight.clear()
	_preview_card_map.clear()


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
				_hide_prompt_popup()
				get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE:
			if _multi_select_mode or not _selected_notes.is_empty() or not _selected_folders.is_empty():
				_clear_multi_selection(true)
			else:
				close_manager()
			get_viewport().set_input_as_handled()
		elif (event.ctrl_pressed or event.meta_pressed) and event.keycode == KEY_C:
			if not _selected_folders.is_empty() or not _selected_notes.is_empty():
				_on_bulk_copy_pressed()
				get_viewport().set_input_as_handled()
		elif (event.ctrl_pressed or event.meta_pressed) and event.keycode == KEY_V:
			if has_clipboard_items():
				paste_clipboard(selected_manager_notebook)
				get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- Public API

func _set_selected_folder(folder_path: String, persist: bool = true) -> void:
	var clean := sanitize_folder_path(folder_path)
	if clean == "":
		clean = DEFAULT_FOLDER
	selected_manager_notebook = clean
	if str(_meta.get("last_folder", "")) != clean:
		_meta["last_folder"] = clean
		if persist:
			_save_meta()


func open_manager() -> void:
	_ensure_ui_built()
	_load_meta()
	ensure_notebooks_structure()
	var chosen := ""
	var cur_sel := sanitize_folder_path(selected_manager_notebook)
	if cur_sel != "" and (_manager_opened_once or cur_sel != DEFAULT_FOLDER) and DirAccess.dir_exists_absolute(get_folder_dir(cur_sel)):
		chosen = cur_sel
	else:
		var last_f := sanitize_folder_path(str(_meta.get("last_folder", "")))
		if last_f != "" and DirAccess.dir_exists_absolute(get_folder_dir(last_f)):
			chosen = last_f
		else:
			var clean_curr := sanitize_folder_path(current_notebook)
			if clean_curr != "" and DirAccess.dir_exists_absolute(get_folder_dir(clean_curr)):
				chosen = clean_curr
			else:
				var all_f := get_all_folders()
				chosen = all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER
	_manager_opened_once = true
	_set_selected_folder(chosen, true)
	_clear_multi_selection(true)
	if _btn_close_manager != null:
		_btn_close_manager.visible = can_close_to_canvas
	visible = true
	_update_responsive_layout()
	refresh_dialog(true)
	_update_preview_process_state()


func close_manager(force: bool = false) -> void:
	if not force and not can_close_to_canvas:
		return
	_clear_browser_drag()
	_clear_multi_selection(true)
	_bump_preview_gen()
	_preview_job_queue.clear()
	_preview_queued_set.clear()
	if not _pending_card_infos.is_empty():
		_pending_card_infos.clear()
		_rendered_folder = ""
	_preview_card_map.clear()
	visible = false
	_hide_prompt_popup()
	if note_context_menu != null:
		note_context_menu.hide()
	if grid_context_menu != null:
		grid_context_menu.hide()
	if folder_context_menu != null:
		folder_context_menu.hide()
	if bulk_move_menu != null:
		bulk_move_menu.hide()
	_update_preview_process_state()


func set_current_active(nb_name: String, note_title: String) -> void:
	current_notebook = sanitize_folder_path(nb_name)
	current_note = sanitize_name(note_title)
	if visible:
		for t in _card_by_title.keys():
			var c = _card_by_title[t]
			if is_instance_valid(c):
				c.set_active(current_notebook == selected_manager_notebook and str(t) == current_note)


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


func _note_cache_dir() -> String:
	return notebooks_root + "/.note_cache"


func get_note_cache_path(note_path: String) -> String:
	return "%s/%s.dvbin" % [_note_cache_dir(), note_path.md5_text()]


static func _get_file_length(path: String) -> int:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return -1
	var len_b := int(f.get_length())
	f.close()
	return len_b


func set_note_view(folder: String, title: String, view_origin: Vector2, view_zoom: float, view_size: Vector2 = Vector2(1280.0, 800.0)) -> void:
	_load_meta()
	ensure_note_created(folder, title)
	var key := _note_key(folder, title)
	var entry: Dictionary = _meta["notes"][key]
	entry["view"] = {
		"x": view_origin.x,
		"y": view_origin.y,
		"z": view_zoom,
		"w": view_size.x,
		"h": view_size.y,
		"ts": Time.get_unix_time_from_system()
	}
	_meta["notes"][key] = entry
	_save_meta()
	mark_preview_stale(folder, title)


func _get_note_view_for_path(note_path: String) -> Dictionary:
	_load_meta()
	var pref := notebooks_root if notebooks_root.ends_with("/") else (notebooks_root + "/")
	if not note_path.begins_with(pref) or not note_path.ends_with(".json"):
		return {}
	var key := note_path.substr(pref.length(), note_path.length() - pref.length() - 5)
	var notes_dict: Dictionary = _meta.get("notes", {})
	if not notes_dict.has(key):
		return {}
	var v = (notes_dict[key] as Dictionary).get("view", null)
	return (v as Dictionary).duplicate() if typeof(v) == TYPE_DICTIONARY else {}


func get_note_view(folder: String, title: String) -> Dictionary:
	_load_meta()
	var key := _note_key(folder, title)
	var notes_dict: Dictionary = _meta["notes"]
	if not notes_dict.has(key):
		return {}
	var v = (notes_dict[key] as Dictionary).get("view", null)
	return v if typeof(v) == TYPE_DICTIONARY else {}


func clear_note_view(folder: String, title: String) -> void:
	_load_meta()
	var key := _note_key(folder, title)
	var notes_dict: Dictionary = _meta["notes"]
	if not notes_dict.has(key):
		return
	var entry: Dictionary = notes_dict[key]
	if entry.has("view"):
		entry.erase("view")
		notes_dict[key] = entry
		_save_meta()


func _load_meta() -> void:
	if _meta_loaded and _meta_loaded_root == notebooks_root:
		return
	_meta_loaded = true
	_meta_loaded_root = notebooks_root
	_meta = {
		"sort_mode": SORT_CREATED,
		"collapsed_folders": {},
		"last_folder": "",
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
	if parsed.has("last_folder"):
		_meta["last_folder"] = sanitize_folder_path(str(parsed.get("last_folder", "")))
	if parsed.has("notes") and typeof(parsed["notes"]) == TYPE_DICTIONARY:
		_meta["notes"] = (parsed["notes"] as Dictionary).duplicate(true)


var _meta_write_mutex := Mutex.new()
var _meta_write_tasks: Array[int] = []


func _save_meta(sync_now: bool = false) -> void:
	ensure_notebooks_structure()
	var mpath := _meta_path()
	var mjson := JSON.stringify(_meta)
	if sync_now:
		_meta_write_mutex.lock()
		NotesManager.atomic_write_text(mpath, mjson)
		_meta_write_mutex.unlock()
		return
	var mtx := _meta_write_mutex
	var tid := WorkerThreadPool.add_task(func():
		mtx.lock()
		NotesManager.atomic_write_text(mpath, mjson)
		mtx.unlock()
	)
	_meta_write_tasks.append(tid)
	if _meta_write_tasks.size() > 16:
		var kept: Array[int] = []
		for t in _meta_write_tasks:
			if not WorkerThreadPool.is_task_completed(t):
				kept.append(t)
		_meta_write_tasks = kept


func reload_meta_from_disk() -> void:
	_meta_loaded = false
	_load_meta()


func set_sync_button_state(show_btn: bool, syncing: bool, tip: String) -> void:
	if _btn_sync_manager == null:
		return
	_btn_sync_manager.visible = show_btn
	_btn_sync_manager.disabled = syncing
	_btn_sync_manager.tooltip_text = tip
	_btn_sync_manager.modulate = Color(0.55, 0.85, 1.0, 0.85) if syncing else Color.WHITE


func set_sync_folder_badge(enabled_flag: bool, local_folder: String) -> void:
	var clean_f := local_folder.strip_edges()
	if sync_badge_enabled == enabled_flag and synced_folder_path == clean_f:
		return
	sync_badge_enabled = enabled_flag
	synced_folder_path = clean_f
	if visible:
		_rebuild_folder_tree()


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
		refresh_dialog(false)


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
	_rendered_folder = ""
	refresh_dialog(false)
	return next_pinned


func set_note_pin(folder: String, title: String, pinned: bool) -> void:
	_load_meta()
	ensure_note_created(folder, title)
	var key := _note_key(folder, title)
	var entry: Dictionary = _meta["notes"][key]
	entry["pinned"] = pinned
	_meta["notes"][key] = entry
	_save_meta()
	_rendered_folder = ""
	refresh_dialog(false)


func get_sort_mode() -> String:
	_load_meta()
	return str(_meta.get("sort_mode", SORT_CREATED))


func set_sort_mode(mode: String) -> void:
	_load_meta()
	_meta["sort_mode"] = mode if (mode == SORT_CREATED or mode == SORT_LAST_OPENED) else SORT_CREATED
	_save_meta()
	if sort_option != null:
		sort_option.select(1 if _meta["sort_mode"] == SORT_LAST_OPENED else 0)
	refresh_dialog(false)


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
	_rebuild_folder_tree()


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


func _copy_folder_tree(src_dir: String, dst_dir: String) -> bool:
	if not DirAccess.dir_exists_absolute(src_dir):
		return false
	if not DirAccess.dir_exists_absolute(dst_dir):
		if DirAccess.make_dir_recursive_absolute(dst_dir) != OK:
			return false
	var dir := DirAccess.open(src_dir)
	if dir == null:
		return false
	for f in dir.get_files():
		if f.ends_with(".tmp") or f.ends_with(".bak"):
			continue
		if DirAccess.copy_absolute(src_dir + "/" + f, dst_dir + "/" + f) != OK:
			return false
	for d in dir.get_directories():
		if d.begins_with("."):
			continue
		if not _copy_folder_tree(src_dir + "/" + d, dst_dir + "/" + d):
			return false
	return true


func show_status_message(msg: String, is_error: bool = false) -> void:
	if _lbl_browser_status == null:
		return
	_lbl_browser_status.text = msg
	_lbl_browser_status.modulate = Color(1.0, 0.58, 0.52, 0.98) if is_error else Color(0.75, 0.90, 1.0, 0.95)
	_lbl_browser_status.visible = true
	if _status_timer != null:
		_status_timer.start(5.0)


func _collect_backup_files(abs_dir: String, rel_prefix: String, out: Array[Dictionary]) -> void:
	var dir := DirAccess.open(abs_dir)
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with(".") or f.ends_with(".tmp") or f.ends_with(".bak"):
			continue
		var rel := f if rel_prefix == "" else (rel_prefix + "/" + f)
		out.append({"abs": abs_dir + "/" + f, "rel": rel})
	for d in dir.get_directories():
		if d.begins_with("."):
			continue
		var next_rel := d if rel_prefix == "" else (rel_prefix + "/" + d)
		_collect_backup_files(abs_dir + "/" + d, next_rel, out)


static func _copy_file_chunked(src_path: String, dst_path: String) -> bool:
	var rf := FileAccess.open(src_path, FileAccess.READ)
	if rf == null:
		return false
	var expected_len := int(rf.get_length())
	var wf := FileAccess.open(dst_path, FileAccess.WRITE)
	if wf == null:
		rf.close()
		return false
	var written := 0
	const CHUNK := 262144
	while rf.get_position() < rf.get_length():
		var buf := rf.get_buffer(CHUNK)
		if buf.is_empty():
			break
		wf.store_buffer(buf)
		written += buf.size()
	wf.flush()
	wf.close()
	rf.close()
	return written == expected_len


func backup_all_notes_to_zip(dest_zip_path: String) -> Dictionary:
	wait_pending_writes()
	ensure_notebooks_structure()
	var root_abs := ProjectSettings.globalize_path(notebooks_root)
	var entries: Array[Dictionary] = []
	var meta_abs := root_abs + "/.browser_meta.json"
	if FileAccess.file_exists(meta_abs):
		entries.append({"abs": meta_abs, "rel": ".browser_meta.json"})
	_collect_backup_files(root_abs, "", entries)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return str(a["rel"]) < str(b["rel"])
	)

	var tmp_zip := ProjectSettings.globalize_path("user://.backup_tmp.zip")
	if FileAccess.file_exists(tmp_zip):
		DirAccess.remove_absolute(tmp_zip)

	var packer := ZIPPacker.new()
	if packer.open(tmp_zip, ZIPPacker.APPEND_CREATE) != OK:
		return {"ok": false, "files": 0, "bytes": 0, "path": dest_zip_path, "error": "Could not create zip archive"}

	var packed_count := 0
	for entry in entries:
		var abs_f := str(entry["abs"])
		var rel_f := str(entry["rel"])
		var bytes := FileAccess.get_file_as_bytes(abs_f)
		if FileAccess.get_open_error() != OK:
			packer.close()
			if FileAccess.file_exists(tmp_zip):
				DirAccess.remove_absolute(tmp_zip)
			return {"ok": false, "files": packed_count, "bytes": 0, "path": dest_zip_path, "error": "Could not read file: %s" % rel_f}
		if packer.start_file(rel_f) != OK:
			packer.close()
			if FileAccess.file_exists(tmp_zip):
				DirAccess.remove_absolute(tmp_zip)
			return {"ok": false, "files": packed_count, "bytes": 0, "path": dest_zip_path, "error": "Failed to add file to zip: %s" % rel_f}
		packer.write_file(bytes)
		packer.close_file()
		packed_count += 1

	var close_err := packer.close()
	if close_err != OK:
		if FileAccess.file_exists(tmp_zip):
			DirAccess.remove_absolute(tmp_zip)
		return {"ok": false, "files": packed_count, "bytes": 0, "path": dest_zip_path, "error": "Failed to finalize zip archive"}

	var zip_size := _get_file_length(tmp_zip)
	if dest_zip_path.begins_with("content://"):
		var ok_copy := _copy_file_chunked(tmp_zip, dest_zip_path)
		if FileAccess.file_exists(tmp_zip):
			DirAccess.remove_absolute(tmp_zip)
		if not ok_copy:
			return {"ok": false, "files": packed_count, "bytes": zip_size, "path": dest_zip_path, "error": "Could not write backup to selected destination"}
	else:
		var dest_abs := ProjectSettings.globalize_path(dest_zip_path)
		var dest_dir := dest_abs.get_base_dir()
		if dest_dir != "" and not DirAccess.dir_exists_absolute(dest_dir):
			DirAccess.make_dir_recursive_absolute(dest_dir)
		if FileAccess.file_exists(dest_abs):
			DirAccess.remove_absolute(dest_abs)
		if DirAccess.rename_absolute(tmp_zip, dest_abs) != OK:
			var ok_fallback := _copy_file_chunked(tmp_zip, dest_abs)
			if FileAccess.file_exists(tmp_zip):
				DirAccess.remove_absolute(tmp_zip)
			if not ok_fallback:
				return {"ok": false, "files": packed_count, "bytes": zip_size, "path": dest_zip_path, "error": "Could not move backup zip to destination"}

	return {"ok": true, "files": packed_count, "bytes": zip_size, "path": dest_zip_path, "error": ""}


static func get_note_backup_path(note_path: String) -> String:
	var gp := ProjectSettings.globalize_path(note_path)
	return "user://.note_backups/%s.bak.json" % gp.md5_text()


static func atomic_write_text(path: String, content: String, backup_path: String = "") -> bool:
	var dir_p := path.get_base_dir()
	if not dir_p.is_empty() and not DirAccess.dir_exists_absolute(dir_p):
		DirAccess.make_dir_recursive_absolute(dir_p)
	var bytes := content.to_utf8_buffer()
	var tmp_p := "%s.%d.%d.tmp" % [path, OS.get_thread_caller_id(), Time.get_ticks_usec()]
	var f := FileAccess.open(tmp_p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.flush()
	f.close()
	if _get_file_length(tmp_p) != bytes.size():
		DirAccess.remove_absolute(tmp_p)
		return false
	if backup_path != "" and FileAccess.file_exists(path) and _get_file_length(path) > 0:
		var bak_dir := backup_path.get_base_dir()
		if not DirAccess.dir_exists_absolute(bak_dir):
			DirAccess.make_dir_recursive_absolute(bak_dir)
		var bak_tmp := "%s.%d.tmp" % [backup_path, OS.get_thread_caller_id()]
		if DirAccess.copy_absolute(path, bak_tmp) == OK:
			if DirAccess.rename_absolute(bak_tmp, backup_path) != OK:
				if FileAccess.file_exists(backup_path):
					DirAccess.remove_absolute(backup_path)
				if DirAccess.rename_absolute(bak_tmp, backup_path) != OK:
					DirAccess.remove_absolute(bak_tmp)
		elif FileAccess.file_exists(bak_tmp):
			DirAccess.remove_absolute(bak_tmp)
	if DirAccess.rename_absolute(tmp_p, path) == OK:
		return true
	var prev_p := "%s.%d.prev" % [path, OS.get_thread_caller_id()]
	var had_prev := false
	if FileAccess.file_exists(path):
		if DirAccess.rename_absolute(path, prev_p) == OK:
			had_prev = true
		else:
			DirAccess.remove_absolute(tmp_p)
			return false
	if DirAccess.rename_absolute(tmp_p, path) == OK:
		if had_prev:
			DirAccess.remove_absolute(prev_p)
		return true
	if had_prev:
		DirAccess.rename_absolute(prev_p, path)
	DirAccess.remove_absolute(tmp_p)
	return false


func _trash_root() -> String:
	return notebooks_root + "/.trash"


func _prune_trash(max_entries: int = 30) -> void:
	var tr := _trash_root()
	if not DirAccess.dir_exists_absolute(tr):
		return
	var d := DirAccess.open(tr)
	if d == null:
		return
	var entries := Array(d.get_directories())
	if entries.size() <= max_entries:
		return
	entries.sort()
	var remove_cnt := entries.size() - max_entries
	for i in range(remove_cnt):
		_remove_dir_recursive(tr + "/" + str(entries[i]))


func _move_to_trash(abs_path: String, label: String, is_dir: bool) -> bool:
	if is_dir:
		if not DirAccess.dir_exists_absolute(abs_path):
			return true
	else:
		if not FileAccess.file_exists(abs_path):
			return true
	var tr := _trash_root()
	if not DirAccess.dir_exists_absolute(tr):
		DirAccess.make_dir_recursive_absolute(tr)
	var clean_lbl := sanitize_name(label).validate_filename()
	var bucket := "%s/%d_%s" % [tr, int(Time.get_unix_time_from_system()), clean_lbl]
	var suffix := 1
	while DirAccess.dir_exists_absolute(bucket):
		suffix += 1
		bucket = "%s/%d_%s_%d" % [tr, int(Time.get_unix_time_from_system()), clean_lbl, suffix]
	DirAccess.make_dir_recursive_absolute(bucket)
	var dst := bucket + "/" + abs_path.get_file()
	var ok := false
	if is_dir:
		ok = _move_dir(abs_path, dst)
	else:
		if DirAccess.rename_absolute(abs_path, dst) == OK:
			ok = true
		elif DirAccess.copy_absolute(abs_path, dst) == OK and _get_file_length(dst) == _get_file_length(abs_path):
			DirAccess.remove_absolute(abs_path)
			ok = true
	if ok:
		_prune_trash(30)
	return ok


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


func _unique_paste_folder_name(dst_parent: String, base_leaf: String) -> String:
	var clean_base := sanitize_name(base_leaf)
	var p := "" if dst_parent.strip_edges() == "" else sanitize_folder_path(dst_parent)
	var make_path := func(leaf: String) -> String:
		return leaf if p == "" else (p + "/" + leaf)
	var cand0: String = make_path.call(clean_base)
	if not DirAccess.dir_exists_absolute(get_folder_dir(cand0)):
		return cand0
	var cand1: String = make_path.call("%s (Copy)" % clean_base)
	if not DirAccess.dir_exists_absolute(get_folder_dir(cand1)):
		return cand1
	var n := 2
	while true:
		var cand: String = make_path.call("%s (Copy %d)" % [clean_base, n])
		if not DirAccess.dir_exists_absolute(get_folder_dir(cand)):
			return cand
		n += 1
	return cand1


func _dedupe_nested_folders(folder_paths: Array) -> Array[String]:
	var cleaned: Array[String] = []
	for raw in folder_paths:
		var c := sanitize_folder_path(str(raw))
		if c != "" and not cleaned.has(c):
			cleaned.append(c)
	cleaned.sort_custom(func(a: String, b: String) -> bool:
		return a.length() < b.length()
	)
	var out: Array[String] = []
	for f in cleaned:
		var covered := false
		for anc in out:
			if f.begins_with(anc + "/"):
				covered = true
				break
		if not covered:
			out.append(f)
	return out


func _update_clipboard_for_folder_move(old_clean: String, new_clean: String) -> void:
	if _clipboard_note.has("folder"):
		var cf := str(_clipboard_note["folder"])
		if cf == old_clean:
			_clipboard_note["folder"] = new_clean
		elif cf.begins_with(old_clean + "/"):
			_clipboard_note["folder"] = new_clean + cf.substr(old_clean.length())
	for item in _clipboard_items:
		var t := str(item.get("type", ""))
		if t == "folder":
			var p := str(item.get("path", ""))
			if p == old_clean:
				item["path"] = new_clean
			elif p.begins_with(old_clean + "/"):
				item["path"] = new_clean + p.substr(old_clean.length())
		elif t == "note":
			var nf := str(item.get("folder", ""))
			if nf == old_clean:
				item["folder"] = new_clean
			elif nf.begins_with(old_clean + "/"):
				item["folder"] = new_clean + nf.substr(old_clean.length())
	var moved_sel: Dictionary = {}
	for k in _selected_folders.keys():
		var ks := str(k)
		if ks == old_clean:
			moved_sel[new_clean] = true
		elif ks.begins_with(old_clean + "/"):
			moved_sel[new_clean + ks.substr(old_clean.length())] = true
		else:
			moved_sel[ks] = true
	_selected_folders = moved_sel


func _erase_clipboard_under_folder(clean_prefix: String) -> void:
	var slash := clean_prefix + "/"
	if _clipboard_note.has("folder"):
		var cf := str(_clipboard_note["folder"])
		if cf == clean_prefix or cf.begins_with(slash):
			_clipboard_note.clear()
	var kept: Array[Dictionary] = []
	for item in _clipboard_items:
		var t := str(item.get("type", ""))
		if t == "folder":
			var p := str(item.get("path", ""))
			if p == clean_prefix or p.begins_with(slash):
				continue
		elif t == "note":
			var nf := str(item.get("folder", ""))
			if nf == clean_prefix or nf.begins_with(slash):
				continue
		kept.append(item)
	_clipboard_items = kept
	for k in _selected_folders.keys():
		var ks := str(k)
		if ks == clean_prefix or ks.begins_with(slash):
			_selected_folders.erase(k)


func _update_clipboard_for_note_move(old_f: String, old_t: String, new_f: String, new_t: String) -> void:
	if _clipboard_note.get("folder", "") == old_f and _clipboard_note.get("title", "") == old_t:
		_clipboard_note["folder"] = new_f
		_clipboard_note["title"] = new_t
	for item in _clipboard_items:
		if str(item.get("type", "")) == "note" and str(item.get("folder", "")) == old_f and str(item.get("title", "")) == old_t:
			item["folder"] = new_f
			item["title"] = new_t


func _erase_clipboard_note(folder: String, title: String) -> void:
	if _clipboard_note.get("folder", "") == folder and _clipboard_note.get("title", "") == title:
		_clipboard_note.clear()
	var kept: Array[Dictionary] = []
	for item in _clipboard_items:
		if str(item.get("type", "")) == "note" and str(item.get("folder", "")) == folder and str(item.get("title", "")) == title:
			continue
		kept.append(item)
	_clipboard_items = kept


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

	NotesManager.atomic_write_text(json_path, JSON.stringify(d), NotesManager.get_note_backup_path(json_path))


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
			var old_note_p := "%s/%s.json" % [notebooks_root, ks]
			var new_note_p := "%s/%s/%s.json" % [notebooks_root, new_prefix, rest]
			_relocate_preview(old_note_p, new_note_p)
	for nk in moved_notes.keys():
		notes_dict[nk] = moved_notes[nk]

	var old_abs_slash := get_folder_dir(old_prefix) + "/"
	var new_abs_slash := get_folder_dir(new_prefix) + "/"
	for pk in _preview_cache.keys():
		var pks := str(pk)
		if pks.begins_with(old_abs_slash):
			var rest_p := pks.substr(old_abs_slash.length())
			_relocate_preview(pks, new_abs_slash + rest_p)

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

	_save_meta()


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
	_set_selected_folder(clean_path, true)
	refresh_dialog(true)
	local_files_changed.emit()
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

	wait_pending_writes(old_abs)
	_close_open_pdfs_under(old_abs)
	if not _move_dir(old_abs, new_abs):
		return ""
	_migrate_folder_meta_and_previews(old_clean, new_clean)

	if selected_manager_notebook == old_clean:
		_set_selected_folder(new_clean, true)
	elif selected_manager_notebook.begins_with(old_clean + "/"):
		_set_selected_folder(new_clean + selected_manager_notebook.substr(old_clean.length()), true)
	if current_notebook == old_clean:
		current_notebook = new_clean
	elif current_notebook.begins_with(old_clean + "/"):
		current_notebook = new_clean + current_notebook.substr(old_clean.length())

	_update_clipboard_for_folder_move(old_clean, new_clean)

	folder_moved.emit(old_clean, new_clean)
	local_files_changed.emit()
	refresh_dialog(true)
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

	wait_pending_writes(src_abs)
	_close_open_pdfs_under(src_abs)
	if not _move_dir(src_abs, new_abs):
		return ""
	_migrate_folder_meta_and_previews(src_clean, new_clean)

	if dst_parent != "":
		set_folder_collapsed(dst_parent, false)

	if selected_manager_notebook == src_clean:
		_set_selected_folder(new_clean, true)
	elif selected_manager_notebook.begins_with(src_clean + "/"):
		_set_selected_folder(new_clean + selected_manager_notebook.substr(src_clean.length()), true)
	if current_notebook == src_clean:
		current_notebook = new_clean
	elif current_notebook.begins_with(src_clean + "/"):
		current_notebook = new_clean + current_notebook.substr(src_clean.length())

	_update_clipboard_for_folder_move(src_clean, new_clean)

	folder_moved.emit(src_clean, new_clean)
	local_files_changed.emit()
	refresh_dialog(true)
	return new_clean


func delete_notebook(nb_name: String) -> void:
	delete_folder(nb_name)


func delete_folder(folder_path: String) -> bool:
	_load_meta()
	var clean := sanitize_folder_path(folder_path)
	var abs_dir := get_folder_dir(clean)
	if not DirAccess.dir_exists_absolute(abs_dir):
		return false

	wait_pending_writes(abs_dir)
	_close_open_pdfs_under(abs_dir)
	if not _move_to_trash(abs_dir, clean.get_file(), true):
		return false

	# Remove metadata & preview cache entries under clean
	var notes_dict: Dictionary = _meta["notes"]
	var prefix := clean + "/"
	var pdir := _previews_dir()
	var ncdir := _note_cache_dir()
	for k in notes_dict.keys():
		var ks := str(k)
		if ks.begins_with(prefix):
			var note_p := "%s/%s.json" % [notebooks_root, ks]
			_preview_cache.erase(note_p)
			var disk_c := "%s/%s.png" % [pdir, note_p.md5_text()]
			if FileAccess.file_exists(disk_c):
				DirAccess.remove_absolute(disk_c)
			var bin_c := "%s/%s.dvbin" % [ncdir, note_p.md5_text()]
			if FileAccess.file_exists(bin_c):
				DirAccess.remove_absolute(bin_c)
			notes_dict.erase(k)
	var abs_slash := abs_dir + "/"
	for pk in _preview_cache.keys():
		if str(pk).begins_with(abs_slash):
			_preview_cache.erase(pk)
	var cf: Dictionary = _meta["collapsed_folders"]
	for k in cf.keys():
		var ks := str(k)
		if ks == clean or ks.begins_with(prefix):
			cf.erase(k)
	_erase_clipboard_under_folder(clean)
	_save_meta()

	ensure_notebooks_structure()
	var all_f := get_all_folders()
	if selected_manager_notebook == clean or selected_manager_notebook.begins_with(prefix):
		_set_selected_folder(all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER, true)
	folder_deleted.emit(clean)
	local_files_changed.emit()

	if current_notebook == clean or current_notebook.begins_with(prefix):
		current_notebook = selected_manager_notebook
		var notes := get_notes_in_notebook(current_notebook)
		if not notes.is_empty():
			current_note = str(notes[0]["title"])
			note_opened.emit(current_notebook, current_note)
		else:
			current_note = "Quick Note"
			new_note_created.emit(current_notebook, current_note)
			local_files_changed.emit()

	refresh_dialog(true)
	return true


func move_note(src_folder: String, note_title: String, dst_folder: String) -> String:
	var moved := move_notes_bulk(src_folder, [note_title], dst_folder)
	if moved.is_empty():
		return ""
	return str(moved[0]["new_title"])


func move_notes_bulk(src_folder: String, note_titles: Array, dst_folder: String) -> Array[Dictionary]:
	_load_meta()
	var src_clean := sanitize_folder_path(src_folder)
	var dst_clean := sanitize_folder_path(dst_folder)
	if src_clean == dst_clean or note_titles.is_empty():
		return []

	ensure_notebooks_structure()
	var src_dir := get_folder_dir(src_clean)
	var dst_dir := get_folder_dir(dst_clean)
	if not DirAccess.dir_exists_absolute(dst_dir):
		DirAccess.make_dir_recursive_absolute(dst_dir)

	wait_pending_writes(src_dir)
	var notes_dict: Dictionary = _meta["notes"]
	var moved_list: Array[Dictionary] = []

	for raw_t in note_titles:
		var title_clean := sanitize_name(str(raw_t))
		var src_p := get_note_path(src_clean, title_clean)
		if not FileAccess.file_exists(src_p):
			continue

		var final_title := _unique_note_title(dst_clean, title_clean)
		var dst_p := get_note_path(dst_clean, final_title)
		var old_assets := get_note_assets_dir(src_clean, title_clean)
		var new_assets := get_note_assets_dir(dst_clean, final_title)

		_close_open_pdfs_under(old_assets)
		if DirAccess.rename_absolute(src_p, dst_p) != OK:
			if DirAccess.copy_absolute(src_p, dst_p) == OK and _get_file_length(dst_p) == _get_file_length(src_p):
				DirAccess.remove_absolute(src_p)
			else:
				if FileAccess.file_exists(dst_p):
					DirAccess.remove_absolute(dst_p)
				continue

		var has_assets := DirAccess.dir_exists_absolute(old_assets)
		var rewrote_json := false
		if has_assets:
			_move_dir(old_assets, new_assets)
			var old_rel := title_clean.validate_filename() + "_assets"
			var new_rel := final_title.validate_filename() + "_assets"
			if old_rel != new_rel:
				_rewrite_note_json_metadata(dst_p, dst_clean, title_clean, final_title)
				rewrote_json = true

		var old_key := _note_key(src_clean, title_clean)
		var new_key := _note_key(dst_clean, final_title)
		if notes_dict.has(old_key):
			notes_dict[new_key] = notes_dict[old_key]
			notes_dict.erase(old_key)
		else:
			var ts := float(FileAccess.get_modified_time(dst_p))
			if ts <= 0.0:
				ts = Time.get_unix_time_from_system()
			notes_dict[new_key] = {
				"created_at": ts,
				"last_opened_at": ts,
				"pinned": false
			}

		_relocate_preview(src_p, dst_p)
		if rewrote_json:
			_invalidate_note_cache(dst_p)

		if current_notebook == src_clean and current_note == title_clean:
			current_notebook = dst_clean
			current_note = final_title
		_update_clipboard_for_note_move(src_clean, title_clean, dst_clean, final_title)

		moved_list.append({
			"old_title": title_clean,
			"new_title": final_title
		})

	if moved_list.is_empty():
		return moved_list

	_save_meta()
	for entry in moved_list:
		note_moved.emit(src_clean, str(entry["old_title"]), dst_clean, str(entry["new_title"]))
		local_files_changed.emit()
	_clear_multi_selection(true)
	refresh_dialog(false)
	return moved_list


func delete_notes_bulk(nb_name: String, note_titles: Array) -> int:
	_load_meta()
	var clean_folder := sanitize_folder_path(nb_name)
	if note_titles.is_empty():
		return 0
	wait_pending_writes(get_folder_dir(clean_folder))
	var notes_dict: Dictionary = _meta["notes"]
	var deleted_titles: Array[String] = []
	var deleted_active := false

	for raw_t in note_titles:
		var clean_title := sanitize_name(str(raw_t))
		var p := get_note_path(clean_folder, clean_title)
		var assets := get_note_assets_dir(clean_folder, clean_title)
		var had_any := FileAccess.file_exists(p) or DirAccess.dir_exists_absolute(assets)
		_close_open_pdfs_under(assets)
		if FileAccess.file_exists(p):
			_move_to_trash(p, clean_title, false)
		if DirAccess.dir_exists_absolute(assets):
			_move_to_trash(assets, clean_title + "_assets", true)
		var k := _note_key(clean_folder, clean_title)
		if notes_dict.has(k):
			notes_dict.erase(k)
		invalidate_preview(clean_folder, clean_title)
		_erase_clipboard_note(clean_folder, clean_title)
		if current_notebook == clean_folder and current_note == clean_title:
			deleted_active = true
		if had_any:
			deleted_titles.append(clean_title)

	if deleted_titles.is_empty():
		return 0

	_save_meta()
	for dt in deleted_titles:
		note_deleted.emit(clean_folder, dt)
		local_files_changed.emit()

	if deleted_active:
		var notes := get_notes_in_notebook(clean_folder)
		if not notes.is_empty():
			current_note = str(notes[0]["title"])
			note_opened.emit(current_notebook, current_note)
		else:
			current_note = "Quick Note"
			new_note_created.emit(current_notebook, current_note)
			local_files_changed.emit()

	_clear_multi_selection(true)
	refresh_dialog(false)
	return deleted_titles.size()


func _postprocess_duplicated_folder(src_root: String, dst_root: String, cur_dst_abs: String, rel_sub: String) -> void:
	var dir := DirAccess.open(cur_dst_abs)
	if dir == null:
		return
	var now := Time.get_unix_time_from_system()
	var old_folder := src_root if rel_sub == "" else (src_root + "/" + rel_sub)
	var new_folder := dst_root if rel_sub == "" else (dst_root + "/" + rel_sub)
	var notes_dict: Dictionary = _meta["notes"]
	for f in dir.get_files():
		if f.ends_with(".json") and not f.begins_with("."):
			var title := f.substr(0, f.length() - 5)
			var dst_json := cur_dst_abs + "/" + f
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(dst_json))
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Dictionary = parsed
				if str(d.get("notebook", "")) != new_folder:
					d["notebook"] = new_folder
					NotesManager.atomic_write_text(dst_json, JSON.stringify(d))
			var old_key := _note_key(old_folder, title)
			var new_key := _note_key(new_folder, title)
			var entry := {
				"created_at": now,
				"last_opened_at": now,
				"pinned": false
			}
			if notes_dict.has(old_key) and typeof(notes_dict[old_key]) == TYPE_DICTIONARY:
				var old_entry: Dictionary = notes_dict[old_key]
				if old_entry.has("view"):
					entry["view"] = old_entry["view"].duplicate(true)
			notes_dict[new_key] = entry
			_copy_preview(get_note_path(old_folder, title), get_note_path(new_folder, title))
	for d in dir.get_directories():
		if d.begins_with(".") or d.ends_with("_assets"):
			continue
		var next_rel := d if rel_sub == "" else (rel_sub + "/" + d)
		_postprocess_duplicated_folder(src_root, dst_root, cur_dst_abs + "/" + d, next_rel)


func duplicate_folder_to(src_folder_path: String, dst_parent_path: String, do_refresh: bool = true) -> String:
	_load_meta()
	var src_clean := sanitize_folder_path(src_folder_path)
	if src_clean == "":
		return ""
	var dst_parent := "" if dst_parent_path.strip_edges() == "" else sanitize_folder_path(dst_parent_path)
	if dst_parent == src_clean or dst_parent.begins_with(src_clean + "/"):
		return ""
	var src_abs := get_folder_dir(src_clean)
	if not DirAccess.dir_exists_absolute(src_abs):
		return ""
	wait_pending_writes(src_abs)
	var new_clean := _unique_paste_folder_name(dst_parent, src_clean.get_file())
	var dst_abs := get_folder_dir(new_clean)
	if not _copy_folder_tree(src_abs, dst_abs):
		return ""
	_postprocess_duplicated_folder(src_clean, new_clean, dst_abs, "")
	_save_meta()
	if dst_parent != "":
		set_folder_collapsed(dst_parent, false)
	if do_refresh:
		local_files_changed.emit()
		refresh_dialog(true)
	return new_clean


func duplicate_folder(src_folder_path: String) -> String:
	var src_clean := sanitize_folder_path(src_folder_path)
	if src_clean == "":
		return ""
	var slash := src_clean.rfind("/")
	var parent_path := "" if slash == -1 else src_clean.substr(0, slash)
	return duplicate_folder_to(src_clean, parent_path, true)


func copy_note(folder: String, note_title: String) -> void:
	var clean_f := sanitize_folder_path(folder)
	var clean_t := sanitize_name(note_title)
	if not FileAccess.file_exists(get_note_path(clean_f, clean_t)):
		return
	_clipboard_note = {"folder": clean_f, "title": clean_t}
	_clipboard_items = [{"type": "note", "folder": clean_f, "title": clean_t}]
	_sync_paste_button()
	show_status_message("Copied note \"%s\"" % clean_t)


func copy_folder(folder_path: String) -> void:
	var clean := sanitize_folder_path(folder_path)
	if clean == "" or not DirAccess.dir_exists_absolute(get_folder_dir(clean)):
		return
	_clipboard_note.clear()
	_clipboard_items = [{"type": "folder", "path": clean}]
	_sync_paste_button()
	show_status_message("Copied folder \"%s\"" % clean.get_file())


func copy_selection(folders: Array, note_folder: String, note_titles: Array) -> void:
	var items: Array[Dictionary] = []
	var dedup_f := _dedupe_nested_folders(folders)
	for f in dedup_f:
		if DirAccess.dir_exists_absolute(get_folder_dir(f)):
			items.append({"type": "folder", "path": f})
	var clean_nf := sanitize_folder_path(note_folder)
	var note_count := 0
	var single_note: Dictionary = {}
	for raw_t in note_titles:
		var clean_t := sanitize_name(str(raw_t))
		if clean_nf != "" and FileAccess.file_exists(get_note_path(clean_nf, clean_t)):
			var item := {"type": "note", "folder": clean_nf, "title": clean_t}
			items.append(item)
			single_note = {"folder": clean_nf, "title": clean_t}
			note_count += 1
	if items.is_empty():
		return
	_clipboard_items = items
	if note_count == 1 and dedup_f.is_empty():
		_clipboard_note = single_note
	else:
		_clipboard_note.clear()
	_sync_paste_button()
	var fc := items.size() - note_count
	if fc > 0 and note_count > 0:
		show_status_message("Copied %d folder(s) & %d note(s)" % [fc, note_count])
	elif fc > 0:
		show_status_message("Copied %d folder(s)" % fc)
	else:
		show_status_message("Copied %d note(s)" % note_count)


func has_copied_note() -> bool:
	for item in _clipboard_items:
		if str(item.get("type", "")) == "note":
			var f := str(item.get("folder", ""))
			var t := str(item.get("title", ""))
			if f != "" and t != "" and FileAccess.file_exists(get_note_path(f, t)):
				return true
	if _clipboard_note.is_empty():
		return false
	var f0 := str(_clipboard_note.get("folder", ""))
	var t0 := str(_clipboard_note.get("title", ""))
	return f0 != "" and t0 != "" and FileAccess.file_exists(get_note_path(f0, t0))


func has_copied_folder() -> bool:
	for item in _clipboard_items:
		if str(item.get("type", "")) == "folder":
			var p := str(item.get("path", ""))
			if p != "" and DirAccess.dir_exists_absolute(get_folder_dir(p)):
				return true
	return false


func has_clipboard_items() -> bool:
	return has_copied_note() or has_copied_folder()


func paste_clipboard(dst_folder: String) -> Dictionary:
	var dst_clean := "" if dst_folder.strip_edges() == "" else sanitize_folder_path(dst_folder)
	var snapshot: Array[Dictionary] = []
	for item in _clipboard_items:
		snapshot.append(item.duplicate())
	if snapshot.is_empty() and not _clipboard_note.is_empty():
		snapshot.append({"type": "note", "folder": str(_clipboard_note.get("folder", "")), "title": str(_clipboard_note.get("title", ""))})

	var pasted_folders: Array[String] = []
	var pasted_notes: Array[String] = []
	var skipped: Array[String] = []

	for item in snapshot:
		var t := str(item.get("type", ""))
		if t == "folder":
			var src_p := str(item.get("path", ""))
			if src_p == "" or not DirAccess.dir_exists_absolute(get_folder_dir(src_p)):
				continue
			var res_f := duplicate_folder_to(src_p, dst_clean, false)
			if res_f == "":
				skipped.append(src_p)
			else:
				pasted_folders.append(res_f)
		elif t == "note":
			if dst_clean == "":
				continue
			var src_f := str(item.get("folder", ""))
			var src_t := str(item.get("title", ""))
			if src_f == "" or src_t == "" or not FileAccess.file_exists(get_note_path(src_f, src_t)):
				continue
			var res_n := duplicate_note_to(src_f, src_t, dst_clean, false)
			if res_n != "":
				pasted_notes.append(res_n)

	if not pasted_folders.is_empty() or not pasted_notes.is_empty():
		local_files_changed.emit()
		refresh_dialog(not pasted_folders.is_empty())
		var parts: Array[String] = []
		if not pasted_folders.is_empty():
			parts.append("%d folder(s)" % pasted_folders.size())
		if not pasted_notes.is_empty():
			parts.append("%d note(s)" % pasted_notes.size())
		var target_lbl := "Top Level" if dst_clean == "" else dst_clean.replace("/", " / ")
		var msg := "Pasted %s into %s" % [" & ".join(parts), target_lbl]
		if not skipped.is_empty():
			msg += " (%d skipped: cannot paste into itself)" % skipped.size()
		show_status_message(msg)
	elif not skipped.is_empty():
		show_status_message("Cannot paste a folder inside itself.", true)

	return {"folders": pasted_folders, "notes": pasted_notes, "skipped": skipped}


func paste_note(dst_folder: String) -> String:
	var res := paste_clipboard(dst_folder)
	var pnotes: Array = res.get("notes", [])
	if not pnotes.is_empty():
		return str(pnotes[0])
	var pfolders: Array = res.get("folders", [])
	if not pfolders.is_empty():
		return str(pfolders[0])
	return ""


func duplicate_note(folder: String, note_title: String) -> String:
	return duplicate_note_to(folder, note_title, folder)


func duplicate_note_to(src_folder: String, note_title: String, dst_folder: String, do_refresh: bool = true) -> String:
	_load_meta()
	var src_clean := sanitize_folder_path(src_folder)
	var dst_clean := sanitize_folder_path(dst_folder)
	var title_clean := sanitize_name(note_title)
	var src_p := get_note_path(src_clean, title_clean)
	wait_pending_writes(src_p)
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
		var old_rel := title_clean.validate_filename() + "_assets"
		var new_rel := final_title.validate_filename() + "_assets"
		if old_rel != new_rel:
			_rewrite_note_json_metadata(dst_p, dst_clean, title_clean, final_title)

	var now := Time.get_unix_time_from_system()
	_meta["notes"][_note_key(dst_clean, final_title)] = {
		"created_at": now,
		"last_opened_at": now,
		"pinned": false
	}
	_save_meta()
	_copy_preview(src_p, dst_p)
	if do_refresh:
		local_files_changed.emit()
		refresh_dialog(false)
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
	wait_pending_writes(old_p)
	if FileAccess.file_exists(old_p) and not FileAccess.file_exists(new_p):
		var old_assets := get_note_assets_dir(clean_folder, old_clean)
		var new_assets := get_note_assets_dir(clean_folder, new_clean)
		_close_open_pdfs_under(old_assets)
		if DirAccess.rename_absolute(old_p, new_p) != OK:
			return ""
		var rewrote_json := false
		if old_assets != new_assets and DirAccess.dir_exists_absolute(old_assets) and not DirAccess.dir_exists_absolute(new_assets):
			if _move_dir(old_assets, new_assets):
				_rewrite_note_json_metadata(new_p, clean_folder, old_clean, new_clean)
				rewrote_json = true

		var notes_dict: Dictionary = _meta["notes"]
		var old_key := _note_key(clean_folder, old_clean)
		var new_key := _note_key(clean_folder, new_clean)
		if notes_dict.has(old_key):
			notes_dict[new_key] = notes_dict[old_key]
			notes_dict.erase(old_key)
			_save_meta()

		_relocate_preview(old_p, new_p)
		if rewrote_json:
			_invalidate_note_cache(new_p)

		if current_notebook == clean_folder and current_note == old_clean:
			current_note = new_clean
		_update_clipboard_for_note_move(clean_folder, old_clean, clean_folder, new_clean)
		note_renamed.emit(clean_folder, old_clean, new_clean)
		local_files_changed.emit()
		refresh_dialog(false)
		return new_clean
	refresh_dialog(false)
	return ""


func delete_note(nb_name: String, note_title: String) -> void:
	delete_notes_bulk(nb_name, [note_title])


func _close_open_pdfs_under(dir_path: String) -> void:
	PDFImporter.close_docs_under(ProjectSettings.globalize_path(dir_path))


# ---------------------------------------------------------------- Background Note Writes & Async Previews

func _has_pending_write(note_path: String) -> bool:
	_write_mutex.lock()
	var has := false
	for st in _active_write_entries:
		if str(st.get("path", "")) == note_path and not bool(st.get("done", false)):
			has = true
			break
	_write_mutex.unlock()
	return has


func _reap_completed_write_tasks() -> void:
	var to_reap: Array[int] = []
	_write_mutex.lock()
	for i in range(_active_write_entries.size() - 1, -1, -1):
		var st: Dictionary = _active_write_entries[i]
		var tid := int(st.get("tid", -1))
		if tid != -1 and (bool(st.get("done", false)) or WorkerThreadPool.is_task_completed(tid)):
			to_reap.append(tid)
			_active_write_entries.remove_at(i)
	_write_mutex.unlock()
	for tid in to_reap:
		WorkerThreadPool.wait_for_task_completion(tid)


func _reap_completed_preview_tasks() -> void:
	for i in range(_preview_task_ids.size() - 1, -1, -1):
		var tid := _preview_task_ids[i]
		if WorkerThreadPool.is_task_completed(tid):
			_preview_task_ids.remove_at(i)
			WorkerThreadPool.wait_for_task_completion(tid)


func schedule_note_write(note_path: String, payload: Dictionary, folder: String, title: String) -> void:
	wait_pending_writes(note_path)
	_reap_completed_write_tasks()
	mark_preview_stale(folder, title)
	var state := {"path": note_path, "tid": -1, "done": false}
	_write_mutex.lock()
	_active_write_entries.append(state)
	_write_mutex.unlock()
	var tid := WorkerThreadPool.add_task(func():
		var json_str := JSON.stringify(payload)
		NotesManager.atomic_write_text(note_path, json_str, NotesManager.get_note_backup_path(note_path))
		_write_mutex.lock()
		state["done"] = true
		_write_mutex.unlock()
		call_deferred("_on_async_note_write_done", note_path, folder, title)
	)
	_write_mutex.lock()
	state["tid"] = tid
	_write_mutex.unlock()


static func build_json_dict_from_fast_snapshot(snap: Dictionary) -> Dictionary:
	var items_in: Array = snap.get("items", [])
	var n_items := items_in.size()
	var items_out := []
	items_out.resize(n_items)
	if n_items >= 1024:
		var chunk := 512
		var nchunks := (n_items + chunk - 1) / chunk
		var gid := WorkerThreadPool.add_group_task(func(ci: int):
			var a := ci * chunk
			var b := mini(n_items, a + chunk)
			for i in range(a, b):
				var entry: Dictionary = items_in[i]
				var t: String = str(entry.get("t", ""))
				if t == "s":
					items_out[i] = {"t": "s", "d": Stroke.fast_dict_to_json_dict(entry["d"])}
				else:
					items_out[i] = {"t": t, "d": entry["d"]}
		, nchunks, -1, true)
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for i in range(n_items):
			var entry: Dictionary = items_in[i]
			var t: String = str(entry.get("t", ""))
			if t == "s":
				items_out[i] = {"t": "s", "d": Stroke.fast_dict_to_json_dict(entry["d"])}
			else:
				items_out[i] = {"t": t, "d": entry["d"]}
	var v_origin: Vector2 = snap.get("view_origin", Vector2.ZERO)
	var v_size: Vector2 = snap.get("view_size", Vector2(1280.0, 800.0))
	var gcol: Color = snap.get("grid_color", Color(0.62, 0.62, 0.66, 0.45))
	var pcol: Color = snap.get("paper_color", Color(0.985, 0.985, 0.975, 1.0))
	return {
		"version": 4,
		"notebook": str(snap.get("notebook", DEFAULT_FOLDER)),
		"title": str(snap.get("title", "Quick Note")),
		"view": {
			"origin_x": v_origin.x,
			"origin_y": v_origin.y,
			"zoom": float(snap.get("view_zoom", 1.0)),
			"w": v_size.x,
			"h": v_size.y
		},
		"items": items_out,
		"grid_type": int(snap.get("grid_type", 0)),
		"grid_spacing": float(snap.get("grid_spacing", 32.0)),
		"grid_opacity": gcol.a,
		"grid_color": gcol.to_html(true),
		"grid_line_scale": float(snap.get("grid_line_scale", 1.0)),
		"paper_color": pcol.to_html(false),
		"pdf_dual_page": bool(snap.get("pdf_dual_page", false)),
		"pdf_cover_alone": bool(snap.get("pdf_cover_alone", true)),
		"pdf_locked": bool(snap.get("pdf_locked", false)),
		"images_locked": bool(snap.get("images_locked", false)),
		"pen_preset_size": float(snap.get("pen_preset_size", -1.0)),
		"custom_outline": snap.get("custom_outline", [])
	}


static func pack_fast_snapshot_v2(snap: Dictionary, json_mtime: int, json_size: int) -> Dictionary:
	var items_in: Array = snap.get("items", [])
	var n_items := items_in.size()
	var n_strokes := 0
	var total_pts := 0
	for it in items_in:
		if str(it.get("t", "")) == "s":
			n_strokes += 1
			total_pts += (it["d"].get("p", PackedVector2Array()) as PackedVector2Array).size()

	var s_pts := PackedVector2Array()
	var s_ws := PackedFloat32Array()
	var s_offs := PackedInt32Array()
	var s_cnts := PackedInt32Array()
	var s_cols := PackedColorArray()
	var s_bnds := PackedFloat32Array()
	var s_flags := PackedInt32Array()
	var s_ops := PackedFloat32Array()
	s_offs.resize(n_strokes)
	s_cnts.resize(n_strokes)
	s_cols.resize(n_strokes)
	s_bnds.resize(n_strokes * 4)
	s_flags.resize(n_strokes)
	s_ops.resize(n_strokes)

	var s_extras := {}
	var imgs: Array = []
	var txts: Array = []
	var order_t := PackedByteArray()
	order_t.resize(n_items)

	var si := 0
	var pt_cursor := 0
	for i in range(n_items):
		var it: Dictionary = items_in[i]
		var t: String = str(it.get("t", ""))
		if t == "s":
			order_t[i] = 0
			var fd: Dictionary = it["d"]
			var p_arr: PackedVector2Array = fd.get("p", PackedVector2Array())
			var w_arr: PackedFloat32Array = fd.get("w", PackedFloat32Array())
			var cnt := p_arr.size()
			s_offs[si] = pt_cursor
			s_cnts[si] = cnt
			if cnt > 0:
				s_pts.append_array(p_arr)
				if w_arr.size() == cnt:
					s_ws.append_array(w_arr)
				else:
					for pi in range(cnt):
						s_ws.append(w_arr[pi] if pi < w_arr.size() else 2.5)
			pt_cursor += cnt
			s_cols[si] = fd.get("c", Color.BLACK)
			var b: Rect2 = fd.get("b", Rect2())
			var bi := si * 4
			s_bnds[bi] = b.position.x
			s_bnds[bi + 1] = b.position.y
			s_bnds[bi + 2] = b.size.x
			s_bnds[bi + 3] = b.size.y

			var hll := clampi(int(fd.get("hll", 0)), -1, 1) + 1
			var st := str(fd.get("st", ""))
			var is_da := bool(fd.get("da", false))
			var fa := float(fd.get("fa", 0.0))
			var has_ex := (st != "") or is_da or (fa > 0.001)
			var flg := (1 if bool(fd.get("hl", false)) else 0) \
				| (2 if bool(fd.get("hu", false)) else 0) \
				| (4 if is_da else 0) \
				| (8 if has_ex else 0) \
				| ((hll & 3) << 4)
			s_flags[si] = flg
			s_ops[si] = float(fd.get("op", 0.48))
			if has_ex:
				var ex := {}
				if is_da:
					if fd.has("ds"):
						ex["ds"] = fd["ds"]
					if fd.has("gs"):
						ex["gs"] = fd["gs"]
				if fa > 0.001:
					ex["fa"] = fa
				if st != "":
					ex["st"] = st
					ex["sc"] = fd.get("sc", Vector2.ZERO)
					ex["sh"] = fd.get("sh", Vector2.ZERO)
					if fd.has("sr"):
						ex["sr"] = fd["sr"]
					if fd.has("scr"):
						ex["scr"] = fd["scr"]
					if fd.has("ahs"):
						ex["ahs"] = fd["ahs"]
					if fd.has("ahy"):
						ex["ahy"] = fd["ahy"]
					if fd.has("scp"):
						ex["scp"] = fd["scp"]
					if str(fd.get("st", "")) == "coords":
						ex["cam"] = fd.get("cam", 0)
						ex["car"] = fd.get("car", 1)
						ex["ctk"] = fd.get("ctk", true)
						ex["cgr"] = fd.get("cgr", false)
						ex["cts"] = fd.get("cts", 32.0)
						ex["cof"] = fd.get("cof", Vector2.ZERO)
				s_extras[si] = ex
			si += 1
		elif t == "i":
			order_t[i] = 1
			imgs.append(it["d"])
		elif t == "t":
			order_t[i] = 2
			txts.append(it["d"])

	return {
		"magic": "DVBIN2",
		"json_mtime": json_mtime,
		"json_size": json_size,
		"view_origin": snap.get("view_origin", Vector2.ZERO),
		"view_zoom": float(snap.get("view_zoom", 1.0)),
		"view_size": snap.get("view_size", Vector2(1280.0, 800.0)),
		"grid_type": int(snap.get("grid_type", 0)),
		"grid_spacing": float(snap.get("grid_spacing", 32.0)),
		"grid_color": snap.get("grid_color", Color(0.62, 0.62, 0.66, 0.45)),
		"grid_line_scale": float(snap.get("grid_line_scale", 1.0)),
		"paper_color": snap.get("paper_color", Color(0.985, 0.985, 0.975, 1.0)),
		"pdf_dual_page": bool(snap.get("pdf_dual_page", false)),
		"pdf_cover_alone": bool(snap.get("pdf_cover_alone", true)),
		"pdf_locked": bool(snap.get("pdf_locked", false)),
		"images_locked": bool(snap.get("images_locked", false)),
		"pen_preset_size": float(snap.get("pen_preset_size", -1.0)),
		"custom_outline": snap.get("custom_outline", []),
		"s_pts": s_pts,
		"s_ws": s_ws,
		"s_offs": s_offs,
		"s_cnts": s_cnts,
		"s_cols": s_cols,
		"s_bnds": s_bnds,
		"s_flags": s_flags,
		"s_ops": s_ops,
		"s_extras": s_extras,
		"imgs": imgs,
		"txts": txts,
		"order_t": order_t
	}


static func write_note_files_from_snapshot(note_path: String, cache_path: String, snap: Dictionary) -> void:
	var jdict := build_json_dict_from_fast_snapshot(snap)
	var json_str := JSON.stringify(jdict)
	if not atomic_write_text(note_path, json_str, get_note_backup_path(note_path)):
		push_error("Failed to atomically write note: %s" % note_path)
		return
	var mtime := int(FileAccess.get_modified_time(note_path))
	var flen := _get_file_length(note_path)
	if cache_path != "" and flen >= 0:
		var bin_snap := pack_fast_snapshot_v2(snap, mtime, flen)
		var tmp_p := "%s.%d.tmp" % [cache_path, OS.get_thread_caller_id()]
		var cf := FileAccess.open(tmp_p, FileAccess.WRITE)
		if cf != null:
			cf.store_var(bin_snap, false)
			cf.close()
			if FileAccess.file_exists(cache_path):
				DirAccess.remove_absolute(cache_path)
			DirAccess.rename_absolute(tmp_p, cache_path)


func schedule_note_write_from_snapshot(note_path: String, snap: Dictionary, folder: String, title: String) -> void:
	wait_pending_writes(note_path)
	_reap_completed_write_tasks()
	var ncdir := _note_cache_dir()
	if not DirAccess.dir_exists_absolute(ncdir):
		DirAccess.make_dir_recursive_absolute(ncdir)
	var cache_path := get_note_cache_path(note_path)
	mark_preview_stale(folder, title)
	var state := {"path": note_path, "tid": -1, "done": false}
	_write_mutex.lock()
	_active_write_entries.append(state)
	_write_mutex.unlock()
	var tid := WorkerThreadPool.add_task(func():
		NotesManager.write_note_files_from_snapshot(note_path, cache_path, snap)
		_write_mutex.lock()
		state["done"] = true
		_write_mutex.unlock()
		call_deferred("_on_async_note_write_done", note_path, folder, title)
	)
	_write_mutex.lock()
	state["tid"] = tid
	_write_mutex.unlock()


func schedule_note_cache_write(note_path: String, snap: Dictionary) -> void:
	if _has_pending_write(note_path) or not FileAccess.file_exists(note_path):
		return
	_reap_completed_write_tasks()
	var ncdir := _note_cache_dir()
	if not DirAccess.dir_exists_absolute(ncdir):
		DirAccess.make_dir_recursive_absolute(ncdir)
	var cache_path := get_note_cache_path(note_path)
	var mtime := int(FileAccess.get_modified_time(note_path))
	var flen := _get_file_length(note_path)
	if flen < 0:
		return
	var state := {"path": note_path, "tid": -1, "done": false}
	_write_mutex.lock()
	_active_write_entries.append(state)
	_write_mutex.unlock()
	var tid := WorkerThreadPool.add_task(func():
		var bin_snap := pack_fast_snapshot_v2(snap, mtime, flen)
		var tmp_p := "%s.%d.tmp" % [cache_path, OS.get_thread_caller_id()]
		var cf := FileAccess.open(tmp_p, FileAccess.WRITE)
		if cf != null:
			cf.store_var(bin_snap, false)
			cf.close()
			if FileAccess.file_exists(cache_path):
				DirAccess.remove_absolute(cache_path)
			DirAccess.rename_absolute(tmp_p, cache_path)
		_write_mutex.lock()
		state["done"] = true
		_write_mutex.unlock()
	)
	_write_mutex.lock()
	state["tid"] = tid
	_write_mutex.unlock()


func wait_pending_writes(path_prefix: String = "") -> void:
	if path_prefix.is_empty():
		for mtid in _meta_write_tasks:
			WorkerThreadPool.wait_for_task_completion(mtid)
		_meta_write_tasks.clear()
	var to_wait: Array[int] = []
	var pref_norm := path_prefix.simplify_path() if path_prefix != "" else ""
	var pref_slash := (pref_norm + "/") if pref_norm != "" else ""
	_write_mutex.lock()
	for i in range(_active_write_entries.size() - 1, -1, -1):
		var st: Dictionary = _active_write_entries[i]
		var ks := str(st.get("path", ""))
		var ks_norm := ks.simplify_path()
		var matches := (path_prefix == "") or (ks == path_prefix) or (ks_norm == pref_norm) or (pref_slash != "" and ks_norm.begins_with(pref_slash))
		if matches or bool(st.get("done", false)):
			var tid := int(st.get("tid", -1))
			if tid != -1:
				to_wait.append(tid)
				_active_write_entries.remove_at(i)
	_write_mutex.unlock()
	for tid in to_wait:
		WorkerThreadPool.wait_for_task_completion(tid)


func _on_async_note_write_done(note_path: String, _folder: String, _title: String) -> void:
	_reap_completed_write_tasks()
	local_files_changed.emit()
	if not visible:
		return
	if _preview_card_map.has(note_path) and is_instance_valid(_preview_card_map[note_path]):
		_enqueue_preview_job(note_path, true)


func _bump_preview_gen() -> int:
	_preview_mutex.lock()
	_preview_gen += 1
	var g := _preview_gen
	_preview_mutex.unlock()
	return g


func _get_preview_placeholder() -> ImageTexture:
	if _preview_placeholder_tex == null:
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.985, 0.985, 0.975, 1.0))
		_preview_placeholder_tex = ImageTexture.create_from_image(img)
	return _preview_placeholder_tex


func _update_preview_process_state() -> void:
	_preview_mutex.lock()
	var busy := (not _preview_results.is_empty()) or (_preview_active_workers > 0)
	_preview_mutex.unlock()
	var prompt_vis := (prompt_popup != null and prompt_popup.visible)
	set_process(visible and (busy or not _preview_job_queue.is_empty() or not _pending_card_infos.is_empty() or prompt_vis))


func _enqueue_preview_job(note_p: String, force_rerender: bool = false, defer_process_update: bool = false) -> void:
	if note_p.is_empty():
		return
	if not _previews_dir_ready:
		var pdir := _previews_dir()
		if not DirAccess.dir_exists_absolute(pdir):
			DirAccess.make_dir_recursive_absolute(pdir)
		_previews_dir_ready = true
	if _preview_queued_set.has(note_p):
		if force_rerender:
			for existing in _preview_job_queue:
				if str(existing["note_path"]) == note_p:
					existing["force"] = true
					break
		return
	_preview_queued_set[note_p] = true
	_preview_job_queue.append({
		"note_path": note_p,
		"gen": _preview_gen,
		"force": force_rerender
	})
	if not defer_process_update:
		_update_preview_process_state()


func _process(_delta: float) -> void:
	if not visible and _pending_card_infos.is_empty() and _preview_job_queue.is_empty() and _preview_task_ids.is_empty() and _active_write_entries.is_empty() and _preview_active_workers == 0 and _preview_results.is_empty():
		return
	if visible and prompt_popup != null and prompt_popup.visible:
		_update_prompt_popup_position()
	_reap_completed_preview_tasks()
	_reap_completed_write_tasks()

	# Append deferred _NoteCard batches so huge folders open instantly
	if visible and not _pending_card_infos.is_empty() and notes_grid != null:
		var batch_n := mini(FRAME_CARD_BATCH, _pending_card_infos.size())
		for _bi in range(batch_n):
			var info: Dictionary = _pending_card_infos.pop_front()
			var t := str(info["title"])
			var card := _NoteCard.new(self, selected_manager_notebook, info, true)
			card.apply_card_width(_current_card_w)
			_card_by_title[t] = card
			if _selected_notes.has(t):
				card.set_selected(true)
			notes_grid.add_child(card)

	var completed: Array[Dictionary] = []
	_preview_mutex.lock()
	var take := mini(6, _preview_results.size())
	for _i in range(take):
		completed.append(_preview_results.pop_front())
	var active_w := _preview_active_workers
	var cur_gen := _preview_gen
	_preview_mutex.unlock()

	for res in completed:
		var note_p := str(res["note_path"])
		_preview_inflight.erase(note_p)
		var res_img = res.get("img", null)
		if res_img is Image and not (res_img as Image).is_empty():
			var tex := ImageTexture.create_from_image(res_img as Image)
			_preview_cache[note_p] = {
				"mtime": int(res.get("mtime", 0)),
				"tex": tex,
				"stale": false,
				"last_used": Time.get_ticks_msec()
			}
			_evict_preview_cache_if_needed()
			if int(res.get("gen", -1)) == cur_gen and _preview_card_map.has(note_p):
				var card = _preview_card_map[note_p]
				if is_instance_valid(card):
					card.set_preview_texture(tex)

	var pdir := _previews_dir()
	var dispatched := 0
	while visible and active_w < MAX_PREVIEW_WORKERS and not _preview_job_queue.is_empty() and dispatched < MAX_PREVIEW_WORKERS:
		var pick_idx := -1
		for ji in range(_preview_job_queue.size()):
			var jp := str(_preview_job_queue[ji]["note_path"])
			if _preview_inflight.has(jp) or _has_pending_write(jp):
				continue
			pick_idx = ji
			break
		if pick_idx == -1:
			break
		var job: Dictionary = _preview_job_queue[pick_idx]
		_preview_job_queue.remove_at(pick_idx)
		var jpath := str(job["note_path"])
		_preview_queued_set.erase(jpath)
		var gen_id := int(job["gen"])
		if gen_id != cur_gen:
			continue
		_preview_inflight[jpath] = true
		_preview_mutex.lock()
		_preview_active_workers += 1
		active_w = _preview_active_workers
		_preview_mutex.unlock()
		dispatched += 1
		var cache_p := "%s/%s.png" % [pdir, jpath.md5_text()]
		var cache_gp := ProjectSettings.globalize_path(cache_p)
		var force_r := bool(job.get("force", false))
		var view_ov := _get_note_view_for_path(jpath)
		var view_ts := int(view_ov.get("ts", 0))
		var ptid := WorkerThreadPool.add_task(func():
			var out_img: Image = null
			var note_mtime := int(FileAccess.get_modified_time(jpath)) if FileAccess.file_exists(jpath) else 0
			var eff_mtime := maxi(note_mtime, view_ts)
			_preview_mutex.lock()
			var live_gen := _preview_gen
			_preview_mutex.unlock()
			if gen_id == live_gen:
				if not force_r and eff_mtime > 0 and FileAccess.file_exists(cache_p):
					var cmtime := int(FileAccess.get_modified_time(cache_p))
					if cmtime >= eff_mtime:
						var li := Image.load_from_file(cache_gp)
						if li != null and not li.is_empty() and li.get_width() == PREVIEW_W and li.get_height() == PREVIEW_H:
							out_img = li
				if out_img == null:
					out_img = _render_note_preview_image(jpath, PREVIEW_W, PREVIEW_H, view_ov)
					if out_img != null and not out_img.is_empty():
						out_img.save_png(cache_gp)
			_preview_mutex.lock()
			_preview_results.append({
				"note_path": jpath,
				"mtime": note_mtime,
				"img": out_img,
				"gen": gen_id
			})
			_preview_active_workers = maxi(0, _preview_active_workers - 1)
			_preview_mutex.unlock()
		)
		_preview_task_ids.append(ptid)

	_update_preview_process_state()


func mark_preview_stale(folder: String, title: String) -> void:
	var note_p := get_note_path(folder, title)
	if _preview_cache.has(note_p):
		var cached: Dictionary = _preview_cache[note_p]
		cached["stale"] = true
		_preview_cache[note_p] = cached


func _invalidate_note_cache(note_p: String) -> void:
	var bin_c := get_note_cache_path(note_p)
	if FileAccess.file_exists(bin_c):
		DirAccess.remove_absolute(bin_c)


func _relocate_note_cache(old_note_p: String, new_note_p: String) -> void:
	if old_note_p == new_note_p:
		return
	var old_bin := get_note_cache_path(old_note_p)
	var new_bin := get_note_cache_path(new_note_p)
	if FileAccess.file_exists(old_bin):
		if FileAccess.file_exists(new_bin):
			DirAccess.remove_absolute(new_bin)
		if DirAccess.rename_absolute(old_bin, new_bin) != OK:
			if DirAccess.copy_absolute(old_bin, new_bin) == OK:
				DirAccess.remove_absolute(old_bin)


func _relocate_preview(old_note_p: String, new_note_p: String) -> void:
	if old_note_p == new_note_p:
		return
	_relocate_note_cache(old_note_p, new_note_p)
	if _preview_cache.has(old_note_p):
		var cached: Dictionary = (_preview_cache[old_note_p] as Dictionary).duplicate()
		_preview_cache.erase(old_note_p)
		if FileAccess.file_exists(new_note_p):
			cached["mtime"] = int(FileAccess.get_modified_time(new_note_p))
		_preview_cache[new_note_p] = cached
	var pdir := _previews_dir()
	var old_disk := "%s/%s.png" % [pdir, old_note_p.md5_text()]
	var new_disk := "%s/%s.png" % [pdir, new_note_p.md5_text()]
	if FileAccess.file_exists(old_disk):
		if FileAccess.file_exists(new_disk):
			DirAccess.remove_absolute(new_disk)
		if DirAccess.rename_absolute(old_disk, new_disk) != OK:
			if DirAccess.copy_absolute(old_disk, new_disk) == OK:
				DirAccess.remove_absolute(old_disk)


func _copy_preview(src_note_p: String, dst_note_p: String) -> void:
	var dst_mtime := int(FileAccess.get_modified_time(dst_note_p)) if FileAccess.file_exists(dst_note_p) else 0
	if _preview_cache.has(src_note_p):
		var cached: Dictionary = (_preview_cache[src_note_p] as Dictionary).duplicate()
		cached["mtime"] = dst_mtime
		_preview_cache[dst_note_p] = cached
	var pdir := _previews_dir()
	var src_disk := "%s/%s.png" % [pdir, src_note_p.md5_text()]
	var dst_disk := "%s/%s.png" % [pdir, dst_note_p.md5_text()]
	if FileAccess.file_exists(src_disk):
		if not DirAccess.dir_exists_absolute(pdir):
			DirAccess.make_dir_recursive_absolute(pdir)
		DirAccess.copy_absolute(src_disk, dst_disk)


func request_card_preview(folder: String, title: String, card: _NoteCard, defer_process_update: bool = false) -> Texture2D:
	var note_p := get_note_path(folder, title)
	_preview_card_map[note_p] = card
	var pending_w := _has_pending_write(note_p)

	if _preview_cache.has(note_p):
		var cached: Dictionary = _preview_cache[note_p]
		cached["last_used"] = Time.get_ticks_msec()
		var stale := bool(cached.get("stale", false))
		var tex: Texture2D = cached.get("tex", null)
		if tex != null:
			var mtime := int(FileAccess.get_modified_time(note_p)) if FileAccess.file_exists(note_p) else 0
			if not stale and not pending_w and int(cached.get("mtime", -1)) == mtime:
				return tex
			if not pending_w:
				_enqueue_preview_job(note_p, stale, defer_process_update)
			return tex

	_enqueue_preview_job(note_p, false, defer_process_update)
	return _get_preview_placeholder()


func invalidate_preview(folder: String, title: String) -> void:
	var note_p := get_note_path(folder, title)
	_preview_cache.erase(note_p)
	var disk_cache := "%s/%s.png" % [_previews_dir(), note_p.md5_text()]
	if FileAccess.file_exists(disk_cache):
		DirAccess.remove_absolute(disk_cache)
	_invalidate_note_cache(note_p)


func get_note_preview_texture(folder: String, title: String) -> ImageTexture:
	var note_p := get_note_path(folder, title)
	wait_pending_writes(note_p)
	var mtime := int(FileAccess.get_modified_time(note_p)) if FileAccess.file_exists(note_p) else 0

	var view_ov := _get_note_view_for_path(note_p)
	var eff_mtime := maxi(mtime, int(view_ov.get("ts", 0)))

	if _preview_cache.has(note_p):
		var cached: Dictionary = _preview_cache[note_p]
		cached["last_used"] = Time.get_ticks_msec()
		if not bool(cached.get("stale", false)) and int(cached["mtime"]) == eff_mtime:
			return cached["tex"]

	var pdir := _previews_dir()
	var disk_cache := "%s/%s.png" % [pdir, note_p.md5_text()]
	if FileAccess.file_exists(disk_cache) and eff_mtime > 0:
		var cache_mtime := int(FileAccess.get_modified_time(disk_cache))
		if cache_mtime >= eff_mtime:
			var loaded := Image.load_from_file(ProjectSettings.globalize_path(disk_cache))
			if loaded != null and not loaded.is_empty() and loaded.get_width() == PREVIEW_W and loaded.get_height() == PREVIEW_H:
				var ctex := ImageTexture.create_from_image(loaded)
				_preview_cache[note_p] = {"mtime": eff_mtime, "tex": ctex, "stale": false, "last_used": Time.get_ticks_msec()}
				_evict_preview_cache_if_needed()
				return ctex

	var img := _render_note_preview_image(note_p, PREVIEW_W, PREVIEW_H, view_ov)
	if not DirAccess.dir_exists_absolute(pdir):
		DirAccess.make_dir_recursive_absolute(pdir)
	img.save_png(ProjectSettings.globalize_path(disk_cache))

	var tex := ImageTexture.create_from_image(img)
	_preview_cache[note_p] = {"mtime": eff_mtime, "tex": tex, "stale": false, "last_used": Time.get_ticks_msec()}
	_evict_preview_cache_if_needed()
	return tex


func _evict_preview_cache_if_needed() -> void:
	var max_entries := 32 if (OS.get_name() in ["Android", "iOS"]) else 96
	if _preview_cache.size() <= max_entries:
		return
	var candidates: Array[Dictionary] = []
	for k_var in _preview_cache.keys():
		var k := str(k_var)
		if _preview_card_map.has(k) and is_instance_valid(_preview_card_map[k]):
			continue
		var entry: Dictionary = _preview_cache[k]
		candidates.append({"key": k, "last_used": int(entry.get("last_used", 0))})
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["last_used"]) < int(b["last_used"])
	)
	var ci := 0
	while _preview_cache.size() > max_entries and ci < candidates.size():
		_preview_cache.erase(str(candidates[ci]["key"]))
		ci += 1


func _render_note_preview_image(note_path: String, w: int, h: int, view_override: Dictionary = {}) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var paper := Color(0.985, 0.985, 0.975, 1.0)
	if not FileAccess.file_exists(note_path):
		img.fill(paper)
		return img

	var json_mtime := int(FileAccess.get_modified_time(note_path))
	var json_size := _get_file_length(note_path)
	var bin_path := get_note_cache_path(note_path)
	var bin_d: Dictionary = {}
	var has_bin := false
	if FileAccess.file_exists(bin_path):
		var cf := FileAccess.open(bin_path, FileAccess.READ)
		if cf != null:
			var raw_v = cf.get_var(false)
			cf.close()
			if typeof(raw_v) == TYPE_DICTIONARY and str((raw_v as Dictionary).get("magic", "")) == "DVBIN2":
				var bd: Dictionary = raw_v
				if int(bd.get("json_mtime", -1)) == json_mtime and int(bd.get("json_size", -1)) == json_size:
					bin_d = bd
					has_bin = true

	var d: Dictionary = {}
	if not has_bin:
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(note_path))
		if typeof(parsed) != TYPE_DICTIONARY:
			img.fill(paper)
			return img
		d = parsed

	if has_bin:
		var pc = bin_d.get("paper_color", paper)
		paper = pc if pc is Color else Color.html(str(pc))
		paper.a = 1.0
	elif d.has("paper_color"):
		paper = Color.html(str(d.get("paper_color")))
		paper.a = 1.0
	img.fill(paper)

	# Draw subtle background pattern
	var grid_type := int(bin_d.get("grid_type", 0)) if has_bin else int(d.get("grid_type", 0))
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

	var has_bounds := false
	var bbox := Rect2()

	if has_bin:
		for idata in bin_d.get("imgs", []):
			if typeof(idata) == TYPE_DICTIONARY:
				img_dicts.append(idata)
				var r := Rect2(
					float(idata.get("x", 0.0)), float(idata.get("y", 0.0)),
					maxf(1.0, float(idata.get("w", 100.0))), maxf(1.0, float(idata.get("h", 100.0)))
				)
				bbox = r if not has_bounds else bbox.merge(r)
				has_bounds = true
		for tdata in bin_d.get("txts", []):
			if typeof(tdata) == TYPE_DICTIONARY:
				txt_dicts.append(tdata)
		var b_bnds: PackedFloat32Array = bin_d.get("s_bnds", PackedFloat32Array())
		var n_bs := int(b_bnds.size() / 4)
		for si in range(n_bs):
			var bi := si * 4
			var sb := Rect2(b_bnds[bi], b_bnds[bi + 1], b_bnds[bi + 2], b_bnds[bi + 3])
			bbox = sb if not has_bounds else bbox.merge(sb)
			has_bounds = true
	else:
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

	# Determine framing:
	# 1) Notes with PDFs imported -> frame the first page of the PDF
	# 2) Other notes -> frame the last view of the note (falling back to content bbox if no view saved)
	var first_pdf: Dictionary = {}
	var best_pdf_page := 1 << 30
	for idata in img_dicts:
		if bool(idata.get("is_pdf", idata.get("is_pdf_page", false))):
			var p_idx := int(idata.get("page", idata.get("pdf_page", 0)))
			if first_pdf.is_empty() or p_idx < best_pdf_page:
				first_pdf = idata
				best_pdf_page = p_idx

	var scale := 1.0
	var off_x := 0.0
	var off_y := 0.0
	var clip_rect := Rect2()
	var has_clip := false

	if not first_pdf.is_empty():
		var pdf_r := Rect2(
			float(first_pdf.get("x", 0.0)), float(first_pdf.get("y", 0.0)),
			maxf(1.0, float(first_pdf.get("w", 100.0))), maxf(1.0, float(first_pdf.get("h", 100.0)))
		)
		var margin := 4.0
		var avail_w := float(w) - margin * 2.0
		var avail_h := float(h) - margin * 2.0
		scale = minf(avail_w / maxf(1.0, pdf_r.size.x), avail_h / maxf(1.0, pdf_r.size.y))
		off_x = (float(w) - pdf_r.size.x * scale) * 0.5 - pdf_r.position.x * scale
		off_y = (float(h) - pdf_r.size.y * scale) * 0.5 - pdf_r.position.y * scale
		clip_rect = pdf_r.grow(16.0)
		has_clip = true
	else:
		var has_view := false
		var v_origin := Vector2.ZERO
		var v_zoom := 1.0
		var v_size := Vector2(1280.0, 800.0)
		if not view_override.is_empty():
			v_origin = Vector2(float(view_override.get("x", 0.0)), float(view_override.get("y", 0.0)))
			v_zoom = float(view_override.get("z", 1.0))
			v_size = Vector2(float(view_override.get("w", 1280.0)), float(view_override.get("h", 800.0)))
			has_view = true
		elif has_bin and bin_d.has("view_origin"):
			v_origin = bin_d.get("view_origin", Vector2.ZERO)
			v_zoom = float(bin_d.get("view_zoom", 1.0))
			v_size = bin_d.get("view_size", Vector2(1280.0, 800.0))
			has_view = true
		elif d.has("view") and typeof(d["view"]) == TYPE_DICTIONARY:
			var vd: Dictionary = d["view"]
			v_origin = Vector2(float(vd.get("origin_x", 0.0)), float(vd.get("origin_y", 0.0)))
			v_zoom = float(vd.get("zoom", 1.0))
			v_size = Vector2(float(vd.get("w", 1280.0)), float(vd.get("h", 800.0)))
			has_view = true

		if not has_bounds and not has_view:
			return img

		if has_view:
			var vz := maxf(0.05, v_zoom)
			var vw := maxf(100.0, v_size.x) / vz
			var vh := maxf(100.0, v_size.y) / vz
			var view_r := Rect2(v_origin, Vector2(vw, vh))
			scale = minf(float(w) / view_r.size.x, float(h) / view_r.size.y)
			var vc := view_r.get_center()
			off_x = float(w) * 0.5 - vc.x * scale
			off_y = float(h) * 0.5 - vc.y * scale
			var vis_w := float(w) / maxf(0.0001, scale)
			var vis_h := float(h) / maxf(0.0001, scale)
			clip_rect = Rect2(vc - Vector2(vis_w, vis_h) * 0.5, Vector2(vis_w, vis_h)).grow(16.0)
			has_clip = true
		else:
			if bbox.size.x < 16.0:
				bbox = bbox.grow_individual(8.0, 0.0, 8.0, 0.0)
			if bbox.size.y < 16.0:
				bbox = bbox.grow_individual(0.0, 8.0, 0.0, 8.0)
			var margin := 10.0
			var avail_w := float(w) - margin * 2.0
			var avail_h := float(h) - margin * 2.0
			scale = minf(avail_w / maxf(1.0, bbox.size.x), avail_h / maxf(1.0, bbox.size.y))
			off_x = (float(w) - bbox.size.x * scale) * 0.5 - bbox.position.x * scale
			off_y = (float(h) - bbox.size.y * scale) * 0.5 - bbox.position.y * scale

	# 1. Draw images / PDF pages
	var drawn_imgs := 0
	for idata in img_dicts:
		var ir := Rect2(
			float(idata.get("x", 0.0)), float(idata.get("y", 0.0)),
			maxf(1.0, float(idata.get("w", 100.0))), maxf(1.0, float(idata.get("h", 100.0)))
		)
		if has_clip and not ir.intersects(clip_rect):
			continue
		if drawn_imgs >= 8:
			break
		drawn_imgs += 1
		var dst_x := roundi(ir.position.x * scale + off_x)
		var dst_y := roundi(ir.position.y * scale + off_y)
		var dst_w := maxi(2, roundi(ir.size.x * scale))
		var dst_h := maxi(2, roundi(ir.size.y * scale))
		var rel_p := str(idata.get("rel_path", ""))
		var loaded_img: Image = null
		if rel_p != "":
			var gp := ProjectSettings.globalize_path(base_dir + "/" + rel_p)
			if bool(idata.get("is_pdf", idata.get("is_pdf_page", false))):
				if PDFImporter.is_pdfium_available() and FileAccess.file_exists(gp):
					loaded_img = PDFImporter.load_or_render_thumb_image(gp, int(idata.get("page", idata.get("pdf_page", 0))))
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

	# 2. Draw highlighters (uniform per-color masks, no self-overlap, filled hulls) & solid ink strokes (with Xournal++ fill)
	var hl_masks_mid := {}
	var hl_masks_top := {}
	if has_bin:
		var s_pts: PackedVector2Array = bin_d.get("s_pts", PackedVector2Array())
		var s_ws: PackedFloat32Array = bin_d.get("s_ws", PackedFloat32Array())
		var s_offs: PackedInt32Array = bin_d.get("s_offs", PackedInt32Array())
		var s_cnts: PackedInt32Array = bin_d.get("s_cnts", PackedInt32Array())
		var s_cols: PackedColorArray = bin_d.get("s_cols", PackedColorArray())
		var s_flags: PackedInt32Array = bin_d.get("s_flags", PackedInt32Array())
		var s_ops: PackedFloat32Array = bin_d.get("s_ops", PackedFloat32Array())
		var s_extras: Dictionary = bin_d.get("s_extras", {})
		for si in range(s_offs.size()):
			var flg := s_flags[si]
			if (flg & 1) == 0:
				continue
			var is_hull := (flg & 2) != 0
			var hl_lyr := ((flg >> 4) & 3) - 1
			var target_masks := hl_masks_top if hl_lyr > 0 else hl_masks_mid
			_preview_raster_packed_hl(target_masks, w, h, s_pts, s_ws, s_offs[si], s_cnts[si], s_cols[si], s_ops[si], is_hull, scale, off_x, off_y)
		_preview_composite_hl_masks(img, hl_masks_mid)
		for si in range(s_offs.size()):
			var flg := s_flags[si]
			if (flg & 1) != 0:
				continue
			var fa := 0.0
			if (flg & 8) != 0:
				var ex: Dictionary = s_extras.get(si, {})
				fa = 0.0 if str(ex.get("st", "")) == "coords" else float(ex.get("fa", 0.0))
			_preview_draw_packed_stroke(img, s_pts, s_ws, s_offs[si], s_cnts[si], s_cols[si], fa, scale, off_x, off_y)
		_preview_composite_hl_masks(img, hl_masks_top)
	else:
		for sdata in hl_dicts:
			var hl_lyr := int(sdata.get("hl_layer", 0))
			var target_masks := hl_masks_top if hl_lyr > 0 else hl_masks_mid
			_preview_raster_dict_hl(target_masks, w, h, sdata, scale, off_x, off_y)
		_preview_composite_hl_masks(img, hl_masks_mid)
		for sdata in ink_dicts:
			_preview_draw_stroke(img, sdata, scale, off_x, off_y)
		_preview_composite_hl_masks(img, hl_masks_top)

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


func _preview_get_hl_mask(hl_masks: Dictionary, w: int, h: int, col: Color) -> PackedByteArray:
	var key := col.to_html(false)
	if not hl_masks.has(key):
		var m := PackedByteArray()
		m.resize(w * h)
		m.fill(0)
		hl_masks[key] = {"color": col, "mask": m}
	return hl_masks[key]["mask"]


func _preview_composite_hl_masks(img: Image, hl_masks: Dictionary) -> void:
	if hl_masks.is_empty():
		return
	var w := img.get_width()
	var h := img.get_height()
	for entry_var in hl_masks.values():
		var entry: Dictionary = entry_var
		var col: Color = entry["color"]
		var mask: PackedByteArray = entry["mask"]
		for py in range(h):
			var row_off := py * w
			for px in range(w):
				var mv := mask[row_off + px]
				if mv == 0:
					continue
				var a := float(mv) / 255.0
				var bg := img.get_pixel(px, py)
				var target := Color(bg.r * col.r, bg.g * col.g, bg.b * col.b, 1.0)
				img.set_pixel(px, py, bg.lerp(target, a))


func _preview_mask_disc(mask: PackedByteArray, w: int, h: int, cx: int, cy: int, r: int, op_byte: int) -> void:
	if r <= 0:
		if cx >= 0 and cx < w and cy >= 0 and cy < h:
			var idx := cy * w + cx
			if op_byte > mask[idx]:
				mask[idx] = op_byte
		return
	var r2 := r * r
	var y0 := maxi(0, cy - r)
	var y1 := mini(h - 1, cy + r)
	for py in range(y0, y1 + 1):
		var dy := py - cy
		var row_off := py * w
		var x0 := maxi(0, cx - r)
		var x1 := mini(w - 1, cx + r)
		for px in range(x0, x1 + 1):
			var dx := px - cx
			if dx * dx + dy * dy <= r2:
				var idx := row_off + px
				if op_byte > mask[idx]:
					mask[idx] = op_byte


func _preview_mask_segment(mask: PackedByteArray, w: int, h: int, p0: Vector2i, p1: Vector2i, r: int, op_byte: int) -> void:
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
		_preview_mask_disc(mask, w, h, x, y, r, op_byte)
		if x == p1.x and y == p1.y:
			break
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			x += sx
		if e2 < dx:
			err += dx
			y += sy


func _preview_fill_polygon_mask(mask: PackedByteArray, w: int, h: int, poly: PackedVector2Array, op_byte: int) -> void:
	var n := poly.size()
	if n < 3:
		return
	var min_y := poly[0].y
	var max_y := poly[0].y
	for p in poly:
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var y0 := clampi(floori(min_y), 0, h - 1)
	var y1 := clampi(ceili(max_y), 0, h - 1)
	var xs: Array[float] = []
	for py in range(y0, y1 + 1):
		var scan_y := float(py) + 0.5
		xs.clear()
		var j := n - 1
		for i in range(n):
			var pi := poly[i]
			var pj := poly[j]
			if (pi.y > scan_y) != (pj.y > scan_y):
				var ix := pi.x + (scan_y - pi.y) * (pj.x - pi.x) / (pj.y - pi.y)
				xs.append(ix)
			j = i
		if xs.size() < 2:
			continue
		xs.sort()
		var row_off := py * w
		var k := 0
		while k + 1 < xs.size():
			var x_start := clampi(ceili(xs[k] - 0.5), 0, w - 1)
			var x_end := clampi(floori(xs[k + 1] - 0.5), 0, w - 1)
			if x_start <= x_end:
				for px in range(x_start, x_end + 1):
					var idx := row_off + px
					if op_byte > mask[idx]:
						mask[idx] = op_byte
			k += 2


func _preview_fill_polygon_alpha(img: Image, poly: PackedVector2Array, col: Color, alpha: float) -> void:
	var n := poly.size()
	if n < 3 or alpha <= 0.001:
		return
	var w := img.get_width()
	var h := img.get_height()
	var min_y := poly[0].y
	var max_y := poly[0].y
	for p in poly:
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var y0 := clampi(floori(min_y), 0, h - 1)
	var y1 := clampi(ceili(max_y), 0, h - 1)
	var xs: Array[float] = []
	var fill_c := Color(col.r, col.g, col.b, 1.0)
	for py in range(y0, y1 + 1):
		var scan_y := float(py) + 0.5
		xs.clear()
		var j := n - 1
		for i in range(n):
			var pi := poly[i]
			var pj := poly[j]
			if (pi.y > scan_y) != (pj.y > scan_y):
				var ix := pi.x + (scan_y - pi.y) * (pj.x - pi.x) / (pj.y - pi.y)
				xs.append(ix)
			j = i
		if xs.size() < 2:
			continue
		xs.sort()
		var k := 0
		while k + 1 < xs.size():
			var x_start := clampi(ceili(xs[k] - 0.5), 0, w - 1)
			var x_end := clampi(floori(xs[k + 1] - 0.5), 0, w - 1)
			if x_start <= x_end:
				for px in range(x_start, x_end + 1):
					var bg := img.get_pixel(px, py)
					img.set_pixel(px, py, bg.lerp(fill_c, alpha))
			k += 2


func _preview_raster_packed_hl(hl_masks: Dictionary, w: int, h: int, pts: PackedVector2Array, ws: PackedFloat32Array, off: int, cnt: int, base_col: Color, op: float, is_hull: bool, scale: float, off_x: float, off_y: float) -> void:
	if cnt <= 0 or off + cnt > pts.size():
		return
	var mask := _preview_get_hl_mask(hl_masks, w, h, base_col)
	var op_byte := clampi(roundi(clampf(op, 0.08, 0.92) * 255.0), 1, 255)
	if is_hull and cnt >= 3:
		var poly := PackedVector2Array()
		var step := maxi(1, cnt / 96)
		var idx := 0
		while idx < cnt:
			var p := pts[off + idx]
			poly.append(Vector2(p.x * scale + off_x, p.y * scale + off_y))
			if idx == cnt - 1:
				break
			idx = mini(cnt - 1, idx + step)
		_preview_fill_polygon_mask(mask, w, h, poly, op_byte)
		return
	var step := maxi(1, cnt / 64)
	var prev_set := false
	var prev_pt := Vector2i.ZERO
	var idx := 0
	while idx < cnt:
		var p := pts[off + idx]
		var w_val := ws[off + idx] if (off + idx < ws.size()) else 12.0
		var sp := Vector2i(roundi(p.x * scale + off_x), roundi(p.y * scale + off_y))
		var radius := maxi(1, roundi(w_val * scale * 0.45))
		if prev_set:
			_preview_mask_segment(mask, w, h, prev_pt, sp, radius, op_byte)
		else:
			_preview_mask_disc(mask, w, h, sp.x, sp.y, radius, op_byte)
			prev_set = true
		prev_pt = sp
		if idx == cnt - 1:
			break
		idx = mini(cnt - 1, idx + step)


func _preview_raster_dict_hl(hl_masks: Dictionary, w: int, h: int, sdata: Dictionary, scale: float, off_x: float, off_y: float) -> void:
	var pts: Array = sdata.get("pts", [])
	if pts.is_empty():
		return
	var col := Color.html(str(sdata.get("color", sdata.get("col", "#facc15"))))
	var op := float(sdata.get("op", 0.48))
	var is_hull := bool(sdata.get("hull", false))
	var mask := _preview_get_hl_mask(hl_masks, w, h, col)
	var op_byte := clampi(roundi(clampf(op, 0.08, 0.92) * 255.0), 1, 255)
	if is_hull:
		var poly := PackedVector2Array()
		if pts[0] is Array:
			var n := pts.size()
			var step := maxi(1, n / 96)
			var idx := 0
			while idx < n:
				var p = pts[idx]
				if p is Array and p.size() >= 2:
					poly.append(Vector2(float(p[0]) * scale + off_x, float(p[1]) * scale + off_y))
				if idx == n - 1:
					break
				idx = mini(n - 1, idx + step)
		else:
			var pt_count := int(pts.size() / 3)
			var step := maxi(1, pt_count / 96)
			var idx := 0
			while idx < pt_count:
				var base := idx * 3
				poly.append(Vector2(float(pts[base]) * scale + off_x, float(pts[base + 1]) * scale + off_y))
				if idx == pt_count - 1:
					break
				idx = mini(pt_count - 1, idx + step)
		_preview_fill_polygon_mask(mask, w, h, poly, op_byte)
		return
	var max_samples := 64
	var prev_set := false
	var prev_pt := Vector2i.ZERO
	if pts[0] is Array:
		var base_w := float(sdata.get("base_w", 12.0))
		var radius := maxi(1, roundi(base_w * scale * 0.45))
		var n := pts.size()
		var step := maxi(1, n / max_samples)
		var idx := 0
		while idx < n:
			var p = pts[idx]
			if p is Array and p.size() >= 2:
				var sp := Vector2i(roundi(float(p[0]) * scale + off_x), roundi(float(p[1]) * scale + off_y))
				if prev_set:
					_preview_mask_segment(mask, w, h, prev_pt, sp, radius, op_byte)
				else:
					_preview_mask_disc(mask, w, h, sp.x, sp.y, radius, op_byte)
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
			var sp := Vector2i(roundi(float(pts[base]) * scale + off_x), roundi(float(pts[base + 1]) * scale + off_y))
			var radius := maxi(1, roundi(float(pts[base + 2]) * scale * 0.45))
			if prev_set:
				_preview_mask_segment(mask, w, h, prev_pt, sp, radius, op_byte)
			else:
				_preview_mask_disc(mask, w, h, sp.x, sp.y, radius, op_byte)
				prev_set = true
			prev_pt = sp
			if idx == pt_count - 1:
				break
			idx = mini(pt_count - 1, idx + step)


func _preview_draw_packed_stroke(img: Image, pts: PackedVector2Array, ws: PackedFloat32Array, off: int, cnt: int, base_col: Color, fill_alpha: float, scale: float, off_x: float, off_y: float) -> void:
	if cnt <= 0 or off + cnt > pts.size():
		return
	var col := Color(base_col.r, base_col.g, base_col.b, 1.0)
	if fill_alpha > 0.001 and cnt >= 3:
		var poly := PackedVector2Array()
		var fstep := maxi(1, cnt / 96)
		var fidx := 0
		while fidx < cnt:
			var fp := pts[off + fidx]
			poly.append(Vector2(fp.x * scale + off_x, fp.y * scale + off_y))
			if fidx == cnt - 1:
				break
			fidx = mini(cnt - 1, fidx + fstep)
		_preview_fill_polygon_alpha(img, poly, col, clampf(fill_alpha, 0.0, 1.0))
	var step := maxi(1, cnt / 64)
	var prev_set := false
	var prev_pt := Vector2i.ZERO
	var idx := 0
	while idx < cnt:
		var p := pts[off + idx]
		var w_val := ws[off + idx] if (off + idx < ws.size()) else 3.0
		var sp := Vector2i(roundi(p.x * scale + off_x), roundi(p.y * scale + off_y))
		var radius := maxi(0, roundi(w_val * scale * 0.45))
		if prev_set:
			_preview_draw_segment(img, prev_pt, sp, col, radius, false)
		else:
			_preview_draw_disc(img, sp.x, sp.y, radius, col, false)
			prev_set = true
		prev_pt = sp
		if idx == cnt - 1:
			break
		idx = mini(cnt - 1, idx + step)


func _preview_draw_stroke(img: Image, sdata: Dictionary, scale: float, off_x: float, off_y: float) -> void:
	var pts: Array = sdata.get("pts", [])
	if pts.is_empty():
		return
	var col := Color.html(str(sdata.get("color", sdata.get("col", "#111111"))))
	col.a = 1.0
	var fill_alpha := 0.0 if str(sdata.get("shape", "")) == "coords" else clampf(float(sdata.get("fa", 0.0)), 0.0, 1.0)

	var max_samples := 64
	var prev_set := false
	var prev_pt := Vector2i.ZERO
	if pts[0] is Array:
		if fill_alpha > 0.001 and pts.size() >= 3:
			var poly := PackedVector2Array()
			var fn := pts.size()
			var fstep := maxi(1, fn / 96)
			var fidx := 0
			while fidx < fn:
				var fp = pts[fidx]
				if fp is Array and fp.size() >= 2:
					poly.append(Vector2(float(fp[0]) * scale + off_x, float(fp[1]) * scale + off_y))
				if fidx == fn - 1:
					break
				fidx = mini(fn - 1, fidx + fstep)
			_preview_fill_polygon_alpha(img, poly, col, fill_alpha)
		var base_w := float(sdata.get("base_w", 3.0))
		var radius := maxi(0, roundi(base_w * scale * 0.45))
		var step := maxi(1, pts.size() / max_samples)
		var n := pts.size()
		var idx := 0
		while idx < n:
			var p = pts[idx]
			if p is Array and p.size() >= 2:
				var sp := Vector2i(roundi(float(p[0]) * scale + off_x), roundi(float(p[1]) * scale + off_y))
				if prev_set:
					_preview_draw_segment(img, prev_pt, sp, col, radius, false)
				else:
					_preview_draw_disc(img, sp.x, sp.y, radius, col, false)
					prev_set = true
				prev_pt = sp
			if idx == n - 1:
				break
			idx = mini(n - 1, idx + step)
	else:
		var pt_count := int(pts.size() / 3)
		if fill_alpha > 0.001 and pt_count >= 3:
			var poly := PackedVector2Array()
			var fstep := maxi(1, pt_count / 96)
			var fidx := 0
			while fidx < pt_count:
				var fb := fidx * 3
				poly.append(Vector2(float(pts[fb]) * scale + off_x, float(pts[fb + 1]) * scale + off_y))
				if fidx == pt_count - 1:
					break
				fidx = mini(pt_count - 1, fidx + fstep)
			_preview_fill_polygon_alpha(img, poly, col, fill_alpha)
		var step := maxi(1, pt_count / max_samples)
		var idx := 0
		while idx < pt_count:
			var base := idx * 3
			var sp := Vector2i(
				roundi(float(pts[base]) * scale + off_x),
				roundi(float(pts[base + 1]) * scale + off_y)
			)
			var radius := maxi(0, roundi(float(pts[base + 2]) * scale * 0.45))
			if prev_set:
				_preview_draw_segment(img, prev_pt, sp, col, radius, false)
			else:
				_preview_draw_disc(img, sp.x, sp.y, radius, col, false)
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
	_modal_card_style = c_style
	modal_card.add_theme_stylebox_override("panel", c_style)
	add_child(modal_card)

	_forest_moss_bg = TextureRect.new()
	_forest_moss_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_forest_moss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forest_moss_bg.stretch_mode = TextureRect.STRETCH_TILE
	_forest_moss_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_forest_moss_bg.texture = UiIcons.make_pixel_moss_texture()
	_forest_moss_bg.visible = false
	modal_card.add_child(_forest_moss_bg)
	resized.connect(_update_responsive_layout)

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 10)
	modal_card.add_child(vbox)

	# --- Top Header Bar (Title Row + Wrapping Action Row for Portrait/Narrow Screens) ---
	var header_top := HBoxContainer.new()
	header_top.add_theme_constant_override("separation", 8)
	vbox.add_child(header_top)

	_btn_toggle_folders = Button.new()
	UiIcons.apply_button_icon(_btn_toggle_folders, "folder", 16.0, "Folders")
	_btn_toggle_folders.focus_mode = Control.FOCUS_NONE
	_btn_toggle_folders.visible = false
	_btn_toggle_folders.pressed.connect(func():
		_portrait_folders_open = not _portrait_folders_open
		_update_responsive_layout()
	)
	header_top.add_child(_btn_toggle_folders)

	header_top.add_child(UiIcons.make_icon_rect("library", 20.0))

	_header_title_lbl = Label.new()
	_header_title_lbl.text = "Notes Browser"
	_header_title_lbl.add_theme_font_size_override("font_size", 18)
	header_top.add_child(_header_title_lbl)

	_theme_charm_box = HBoxContainer.new()
	_theme_charm_box.add_theme_constant_override("separation", 4)
	_theme_charm_box.visible = false
	header_top.add_child(_theme_charm_box)

	lbl_breadcrumb = Label.new()
	lbl_breadcrumb.text = ""
	lbl_breadcrumb.modulate = Color(1.0, 1.0, 1.0, 0.72)
	lbl_breadcrumb.add_theme_font_size_override("font_size", 13)
	lbl_breadcrumb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_breadcrumb.clip_text = true
	lbl_breadcrumb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header_top.add_child(lbl_breadcrumb)

	var b_sync := Button.new()
	UiIcons.apply_button_icon(b_sync, "cloud_sync", 18.0)
	b_sync.focus_mode = Control.FOCUS_NONE
	b_sync.tooltip_text = "Sync with Nextcloud / WebDAV"
	b_sync.custom_minimum_size = Vector2(36, 32)
	b_sync.visible = false
	b_sync.pressed.connect(func(): sync_requested.emit())
	header_top.add_child(b_sync)
	_btn_sync_manager = b_sync

	var b_close := Button.new()
	UiIcons.apply_button_icon(b_close, "close", 18.0)
	b_close.focus_mode = Control.FOCUS_NONE
	b_close.tooltip_text = "Close Notes Browser (Esc)"
	b_close.custom_minimum_size = Vector2(36, 32)
	b_close.pressed.connect(close_manager)
	header_top.add_child(b_close)
	_btn_close_manager = b_close

	_theme_accent_bar = TextureRect.new()
	_theme_accent_bar.custom_minimum_size = Vector2(0, 5)
	_theme_accent_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
	_theme_accent_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_theme_accent_bar.visible = false
	vbox.add_child(_theme_accent_bar)

	var header_actions := HFlowContainer.new()
	header_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_actions.add_theme_constant_override("h_separation", 8)
	header_actions.add_theme_constant_override("v_separation", 6)
	vbox.add_child(header_actions)

	sort_option = OptionButton.new()
	sort_option.focus_mode = Control.FOCUS_NONE
	sort_option.add_item("Sort: Created", 0)
	sort_option.add_item("Sort: Last Opened", 1)
	sort_option.select(1 if get_sort_mode() == SORT_LAST_OPENED else 0)
	sort_option.item_selected.connect(func(idx: int):
		set_sort_mode(SORT_LAST_OPENED if idx == 1 else SORT_CREATED)
	)
	header_actions.add_child(sort_option)

	btn_paste_note = Button.new()
	UiIcons.apply_button_icon(btn_paste_note, "paste", 16.0, "Paste")
	btn_paste_note.focus_mode = Control.FOCUS_NONE
	btn_paste_note.tooltip_text = "Paste copied note or folder into current folder (Ctrl+V)"
	btn_paste_note.pressed.connect(func():
		paste_clipboard(selected_manager_notebook)
	)
	header_actions.add_child(btn_paste_note)

	var b_import_pdf := Button.new()
	UiIcons.apply_button_icon(b_import_pdf, "import_pdf", 16.0, "PDF / .np")
	b_import_pdf.focus_mode = Control.FOCUS_NONE
	b_import_pdf.tooltip_text = "Import a PDF or .np file as a new note"
	b_import_pdf.pressed.connect(_on_import_pdf_as_note_pressed)
	header_actions.add_child(b_import_pdf)

	var b_new_note := Button.new()
	UiIcons.apply_button_icon(b_new_note, "plus", 16.0, "New Note")
	b_new_note.focus_mode = Control.FOCUS_NONE
	b_new_note.pressed.connect(func():
		prompt_user("New Note Name:", "Untitled Note", func(nname: String):
			var clean := sanitize_name(nname)
			var dst_nb := selected_manager_notebook
			ensure_note_created(dst_nb, clean)
			close_manager(true)
			new_note_created.emit(dst_nb, clean)
			local_files_changed.emit()
		)
	)
	header_actions.add_child(b_new_note)

	btn_select_mode = Button.new()
	btn_select_mode.text = "Select"
	btn_select_mode.toggle_mode = true
	btn_select_mode.focus_mode = Control.FOCUS_NONE
	btn_select_mode.tooltip_text = "Select multiple folders or notes for copy, duplicate, move, or delete (or Ctrl+Click)"
	btn_select_mode.toggled.connect(func(pressed: bool):
		if pressed != _multi_select_mode:
			_toggle_multi_select_mode(pressed)
	)
	header_actions.add_child(btn_select_mode)

	btn_backup_all = Button.new()
	UiIcons.apply_button_icon(btn_backup_all, "backup", 16.0, "Backup All")
	btn_backup_all.focus_mode = Control.FOCUS_NONE
	btn_backup_all.tooltip_text = "Export all notebooks and notes as a single .zip backup"
	btn_backup_all.pressed.connect(func():
		backup_requested.emit()
	)
	header_actions.add_child(btn_backup_all)

	vbox.add_child(HSeparator.new())

	_lbl_browser_status = Label.new()
	_lbl_browser_status.visible = false
	_lbl_browser_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_browser_status.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_lbl_browser_status)

	_status_timer = Timer.new()
	_status_timer.one_shot = true
	_status_timer.timeout.connect(func():
		if _lbl_browser_status != null:
			_lbl_browser_status.visible = false
	)
	add_child(_status_timer)

	# Contextual Bulk Action Bar (works for folders and notes across both panes)
	bulk_action_bar = PanelContainer.new()
	bulk_action_bar.visible = false
	var ba_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	ba_style.bg_color = Color(0.16, 0.21, 0.30, 0.96)
	ba_style.border_color = Color(0.35, 0.56, 0.88, 0.85)
	ba_style.border_width_left = 1
	ba_style.border_width_right = 1
	ba_style.border_width_top = 1
	ba_style.border_width_bottom = 1
	ba_style.corner_radius_top_left = 7
	ba_style.corner_radius_top_right = 7
	ba_style.corner_radius_bottom_left = 7
	ba_style.corner_radius_bottom_right = 7
	ba_style.content_margin_left = 10
	ba_style.content_margin_right = 10
	ba_style.content_margin_top = 6
	ba_style.content_margin_bottom = 6
	bulk_action_bar.add_theme_stylebox_override("panel", ba_style)
	vbox.add_child(bulk_action_bar)

	var ba_row := HFlowContainer.new()
	ba_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ba_row.add_theme_constant_override("h_separation", 8)
	ba_row.add_theme_constant_override("v_separation", 6)
	bulk_action_bar.add_child(ba_row)

	lbl_bulk_count = Label.new()
	lbl_bulk_count.text = "Tap folders or notes to select"
	lbl_bulk_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ba_row.add_child(lbl_bulk_count)

	btn_bulk_all = Button.new()
	btn_bulk_all.text = "Select All"
	btn_bulk_all.focus_mode = Control.FOCUS_NONE
	btn_bulk_all.pressed.connect(_on_bulk_select_all_pressed)
	ba_row.add_child(btn_bulk_all)

	btn_bulk_copy = Button.new()
	UiIcons.apply_button_icon(btn_bulk_copy, "copy", 14.0, "Copy")
	btn_bulk_copy.focus_mode = Control.FOCUS_NONE
	btn_bulk_copy.pressed.connect(_on_bulk_copy_pressed)
	ba_row.add_child(btn_bulk_copy)

	btn_bulk_duplicate = Button.new()
	UiIcons.apply_button_icon(btn_bulk_duplicate, "drag_duplicate", 14.0, "Duplicate")
	btn_bulk_duplicate.focus_mode = Control.FOCUS_NONE
	btn_bulk_duplicate.pressed.connect(_on_bulk_duplicate_pressed)
	ba_row.add_child(btn_bulk_duplicate)

	btn_bulk_move = Button.new()
	UiIcons.apply_button_icon(btn_bulk_move, "folder", 14.0, "Move to...")
	btn_bulk_move.focus_mode = Control.FOCUS_NONE
	btn_bulk_move.pressed.connect(_open_bulk_move_menu)
	ba_row.add_child(btn_bulk_move)

	btn_bulk_delete = Button.new()
	UiIcons.apply_button_icon(btn_bulk_delete, "trash", 14.0, "Delete")
	btn_bulk_delete.focus_mode = Control.FOCUS_NONE
	btn_bulk_delete.pressed.connect(_on_bulk_delete_pressed)
	ba_row.add_child(btn_bulk_delete)

	var b_bulk_done := Button.new()
	b_bulk_done.text = "Done"
	b_bulk_done.focus_mode = Control.FOCUS_NONE
	b_bulk_done.pressed.connect(func():
		_clear_multi_selection(true)
	)
	ba_row.add_child(b_bulk_done)

	bulk_move_menu = PopupMenu.new()
	bulk_move_menu.id_pressed.connect(_on_bulk_move_folder_id)
	add_child(bulk_move_menu)

	# --- Main Split Pane (Left Folder Tree + Right Note Grid) ---
	var split := HSplitContainer.new()
	split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.split_offset = 270
	vbox.add_child(split)

	# Left Sidepane: Collapsible Folder Tree
	var left_panel := PanelContainer.new()
	_left_panel = left_panel
	left_panel.custom_minimum_size = Vector2(210, 0)
	var lp_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_left_panel_style = lp_style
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
	_right_panel = right_panel
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rp_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_right_panel_style = rp_style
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
	notes_header.add_theme_constant_override("separation", 8)
	right_col.add_child(notes_header)

	lbl_notes_section_title = Label.new()
	lbl_notes_section_title.text = "Notes in General"
	lbl_notes_section_title.add_theme_font_size_override("font_size", 16)
	lbl_notes_section_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_notes_section_title.clip_text = true
	lbl_notes_section_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	notes_header.add_child(lbl_notes_section_title)

	var hint_lbl := Label.new()
	_hint_lbl = hint_lbl
	hint_lbl.text = "Hold & drag items onto folders to organize"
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
	_drag_hold_timer = Timer.new()
	_drag_hold_timer.one_shot = true
	_drag_hold_timer.wait_time = NOTE_DRAG_HOLD_SEC
	_drag_hold_timer.timeout.connect(_on_drag_hold_timeout)
	add_child(_drag_hold_timer)


func _build_drag_ghost() -> void:
	_drag_ghost = PanelContainer.new()
	_drag_ghost.z_index = 120
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.visible = false

	var gs := UiIcons.smooth_stylebox(StyleBoxFlat.new())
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
	if _drag_hold_timer != null:
		_drag_hold_timer.stop()
	_drag_candidate.clear()
	_drag_active = false
	_drag_hold_ready = false
	_drag_scrolling = false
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
	_drag_candidate["cur_pos"] = global_pos
	_drag_candidate["touch_idx"] = touch_idx
	var dtype := str(_drag_candidate.get("type", ""))
	var needs_hold := (dtype == "note") or bool(_drag_candidate.get("from_grid", false))
	_drag_candidate["needs_hold"] = needs_hold
	_drag_hold_ready = not needs_hold
	_drag_scrolling = false
	_drag_scroll_start_val = notes_scroll.scroll_vertical if notes_scroll != null else 0
	if needs_hold and _drag_hold_timer != null:
		_drag_hold_timer.start(NOTE_DRAG_HOLD_SEC)


func _activate_browser_drag(global_pos: Vector2) -> void:
	if _drag_active or _drag_candidate.is_empty():
		return
	if str(_drag_candidate.get("type", "")) == "folder" and str(_drag_candidate.get("path", "")) == DEFAULT_FOLDER:
		return
	_drag_active = true
	var dtype := str(_drag_candidate.get("type", ""))
	if dtype == "note":
		var dragged_t := str(_drag_candidate.get("title", ""))
		if _selected_notes.has(dragged_t) and (_selected_notes.size() + _selected_folders.size()) > 1:
			if _selected_folders.is_empty():
				dtype = "notes_bulk"
				_drag_candidate["type"] = "notes_bulk"
				_drag_candidate["titles"] = _selected_notes.keys()
			else:
				dtype = "mixed_bulk"
				_drag_candidate["type"] = "mixed_bulk"
				_drag_candidate["folders"] = _selected_folders.keys()
				_drag_candidate["notes"] = _selected_notes.keys()
				_drag_candidate["note_folder"] = str(_drag_candidate.get("folder", selected_manager_notebook))
	elif dtype == "folder":
		var dragged_p := str(_drag_candidate.get("path", ""))
		if _selected_folders.has(dragged_p) and (_selected_notes.size() + _selected_folders.size()) > 1:
			dtype = "mixed_bulk"
			_drag_candidate["type"] = "mixed_bulk"
			_drag_candidate["folders"] = _selected_folders.keys()
			_drag_candidate["notes"] = _selected_notes.keys()
			_drag_candidate["note_folder"] = selected_manager_notebook
	if _drag_ghost != null:
		if dtype == "mixed_bulk":
			var tot := (_drag_candidate.get("folders", []) as Array).size() + (_drag_candidate.get("notes", []) as Array).size()
			_drag_ghost_thumb.visible = false
			_drag_ghost_icon.texture = UiIcons.get_icon("folder", 16.0)
			_drag_ghost_label.text = "Move %d items" % tot
		elif dtype == "notes_bulk":
			var thumb_t: Variant = _drag_candidate.get("thumb", null)
			_drag_ghost_thumb.texture = thumb_t if thumb_t is Texture2D else null
			_drag_ghost_thumb.visible = (_drag_ghost_thumb.texture != null)
			_drag_ghost_icon.texture = UiIcons.get_icon("file_text", 16.0)
			_drag_ghost_label.text = "Move %d notes" % (_drag_candidate.get("titles", []) as Array).size()
		elif dtype == "note":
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
		_drag_ghost.position = global_pos + Vector2(14, 14)
		_drag_ghost.visible = true


func _on_drag_hold_timeout() -> void:
	if _drag_candidate.is_empty() or _drag_scrolling or _drag_active:
		return
	var cur_pos: Vector2 = _drag_candidate.get("cur_pos", _drag_candidate.get("start_pos", Vector2.ZERO))
	var start_pos: Vector2 = _drag_candidate.get("start_pos", cur_pos)
	if cur_pos.distance_to(start_pos) > DRAG_THRESHOLD_PX:
		return
	_drag_hold_ready = true
	_activate_browser_drag(cur_pos)


func _can_accept_browser_drop(target: Control, payload: Dictionary) -> bool:
	if target == null or not is_instance_valid(target) or payload.is_empty():
		return false
	var dtype := str(payload.get("type", ""))
	if target == root_drop_zone:
		if dtype == "folder":
			return str(payload.get("path", "")).contains("/")
		elif dtype == "mixed_bulk":
			var ns: Array = payload.get("notes", [])
			if not ns.is_empty():
				return false
			for fp in payload.get("folders", []):
				if str(fp).contains("/"):
					return true
		return false
	if target is _FolderRow or target is _FolderCard:
		var dst_path: String = target.folder_path
		if dtype == "note" or dtype == "notes_bulk":
			return str(payload.get("folder", "")) != dst_path
		elif dtype == "mixed_bulk":
			for fp in payload.get("folders", []):
				var sp := str(fp)
				if sp != "" and (sp == dst_path or dst_path.begins_with(sp + "/")):
					return false
			return true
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
	for fc in _folder_cards:
		if is_instance_valid(fc) and (fc as Control).get_global_rect().has_point(global_pos):
			if _can_accept_browser_drop(fc, payload):
				return fc
	return null


func _update_browser_drag(global_pos: Vector2) -> void:
	_drag_candidate["cur_pos"] = global_pos
	var start_pos: Vector2 = _drag_candidate.get("start_pos", global_pos)
	if not _drag_active:
		if bool(_drag_candidate.get("needs_hold", false)) and not _drag_hold_ready:
			if not _drag_scrolling and global_pos.distance_to(start_pos) >= DRAG_THRESHOLD_PX:
				if _drag_hold_timer != null:
					_drag_hold_timer.stop()
				_drag_scrolling = true
			if _drag_scrolling and notes_scroll != null:
				notes_scroll.scroll_vertical = maxi(0, _drag_scroll_start_val - roundi(global_pos.y - start_pos.y))
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
			return
		if global_pos.distance_to(start_pos) < DRAG_THRESHOLD_PX:
			return
		_activate_browser_drag(global_pos)
		if not _drag_active:
			return

	if _drag_ghost != null:
		_drag_ghost.position = global_pos + Vector2(14, 14)

	var target := _find_browser_drop_target(global_pos, _drag_candidate)
	_set_drag_hover_target(target)
	if get_viewport() != null:
		get_viewport().set_input_as_handled()


func _finish_browser_drag(global_pos: Vector2) -> void:
	var payload := _drag_candidate.duplicate()
	var was_active := _drag_active
	var was_scrolling := _drag_scrolling
	_clear_browser_drag()
	if payload.is_empty():
		return
	if was_scrolling:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		return

	var dtype := str(payload.get("type", ""))
	if was_active:
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
		var target := _find_browser_drop_target(global_pos, payload)
		if target == root_drop_zone and (dtype == "folder" or dtype == "mixed_bulk"):
			if dtype == "folder":
				move_folder(str(payload.get("path", "")), "")
			else:
				_move_mixed_selection_to("", payload.get("folders", []), str(payload.get("note_folder", "")), payload.get("notes", []))
		elif target is _FolderRow or target is _FolderCard:
			var dst_path: String = target.folder_path
			if dtype == "mixed_bulk":
				_move_mixed_selection_to(dst_path, payload.get("folders", []), str(payload.get("note_folder", "")), payload.get("notes", []))
			elif dtype == "notes_bulk":
				move_notes_bulk(str(payload.get("folder", "")), payload.get("titles", []), dst_path)
			elif dtype == "note":
				move_note(str(payload.get("folder", "")), str(payload.get("title", "")), dst_path)
			elif dtype == "folder":
				move_folder(str(payload.get("path", "")), dst_path)
	else:
		if dtype == "note":
			var f := str(payload.get("folder", ""))
			var t := str(payload.get("title", ""))
			var mod_ctrl := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
			var mod_shift := Input.is_key_pressed(KEY_SHIFT)
			if _multi_select_mode or mod_ctrl or mod_shift:
				_handle_note_multi_select_click(t, mod_shift)
				return
			if not _selected_notes.is_empty() or not _selected_folders.is_empty():
				_clear_multi_selection(true)
			close_manager(true)
			mark_note_opened(f, t)
			note_opened.emit(f, t)
		elif dtype == "folder":
			var next_folder := str(payload.get("path", DEFAULT_FOLDER))
			var mod_ctrl_f := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
			if _multi_select_mode or mod_ctrl_f:
				_handle_folder_multi_select_click(next_folder)
				return
			if next_folder != selected_manager_notebook:
				_clear_multi_selection(true)
				_set_selected_folder(next_folder, true)
				refresh_dialog(false)
			if _is_compact_layout and _portrait_folders_open:
				_portrait_folders_open = false
				_update_responsive_layout()


func _build_context_menus() -> void:
	note_context_menu = PopupMenu.new()
	note_context_menu.add_icon_item(UiIcons.get_icon("book_open", 16.0), "Open", 0)
	note_context_menu.add_icon_item(UiIcons.get_icon("pin", 16.0), "Pin", 1)
	note_context_menu.add_separator()
	note_context_menu.add_icon_item(UiIcons.get_icon("pen", 16.0), "Rename", 2)
	note_context_menu.add_icon_item(UiIcons.get_icon("copy", 16.0), "Copy", 3)
	note_context_menu.add_icon_item(UiIcons.get_icon("drag_duplicate", 16.0), "Duplicate", 4)
	note_context_menu.add_separator()
	note_context_menu.add_icon_item(UiIcons.get_icon("trash", 16.0), "Delete", 5)
	note_context_menu.id_pressed.connect(_on_note_context_id)
	add_child(note_context_menu)

	folder_context_menu = PopupMenu.new()
	folder_context_menu.add_icon_item(UiIcons.get_icon("folder_open", 16.0), "Open", 0)
	folder_context_menu.add_icon_item(UiIcons.get_icon("plus", 16.0), "New Subfolder", 1)
	folder_context_menu.add_icon_item(UiIcons.get_icon("check", 16.0), "Select", 2)
	folder_context_menu.add_separator()
	folder_context_menu.add_icon_item(UiIcons.get_icon("pen", 16.0), "Rename", 3)
	folder_context_menu.add_icon_item(UiIcons.get_icon("copy", 16.0), "Copy", 4)
	folder_context_menu.add_icon_item(UiIcons.get_icon("drag_duplicate", 16.0), "Duplicate", 5)
	folder_context_menu.add_icon_item(UiIcons.get_icon("paste", 16.0), "Paste Here", 6)
	folder_context_menu.add_separator()
	folder_context_menu.add_icon_item(UiIcons.get_icon("trash", 16.0), "Delete", 7)
	folder_context_menu.id_pressed.connect(_on_folder_context_id)
	add_child(folder_context_menu)

	grid_context_menu = PopupMenu.new()
	grid_context_menu.add_icon_item(UiIcons.get_icon("plus", 16.0), "New Note", 0)
	grid_context_menu.add_icon_item(UiIcons.get_icon("paste", 16.0), "Paste", 1)
	grid_context_menu.add_icon_item(UiIcons.get_icon("import_pdf", 16.0), "Import PDF / .np", 2)
	grid_context_menu.id_pressed.connect(_on_grid_context_id)
	add_child(grid_context_menu)


func refresh_context_menu_icons() -> void:
	if not _ui_built:
		return
	if note_context_menu != null:
		var note_icons := {0: "book_open", 1: "pin", 2: "pen", 3: "copy", 4: "drag_duplicate", 5: "trash"}
		for id_k in note_icons.keys():
			var idx := note_context_menu.get_item_index(int(id_k))
			if idx != -1:
				note_context_menu.set_item_icon(idx, UiIcons.get_icon(str(note_icons[id_k]), 16.0))
	if folder_context_menu != null:
		var folder_icons := {0: "folder_open", 1: "plus", 2: "check", 3: "pen", 4: "copy", 5: "drag_duplicate", 6: "paste", 7: "trash"}
		for id_k in folder_icons.keys():
			var idx := folder_context_menu.get_item_index(int(id_k))
			if idx != -1:
				folder_context_menu.set_item_icon(idx, UiIcons.get_icon(str(folder_icons[id_k]), 16.0))
	if grid_context_menu != null:
		var grid_icons := {0: "plus", 1: "paste", 2: "import_pdf"}
		for id_k in grid_icons.keys():
			var idx := grid_context_menu.get_item_index(int(id_k))
			if idx != -1:
				grid_context_menu.set_item_icon(idx, UiIcons.get_icon(str(grid_icons[id_k]), 16.0))


func apply_ui_theme(pal: Dictionary, show_decorations: bool = true, force_apply: bool = false) -> void:
	_cached_theme_pal = pal
	_cached_theme_deco = show_decorations
	if not _ui_built or (not visible and not force_apply):
		_theme_dirty = true
		return
	_theme_dirty = false
	if _modal_card_style != null and pal.has("browser_bg"):
		_modal_card_style.bg_color = pal["browser_bg"]
	if _left_panel_style != null and pal.has("sidebar_bg"):
		_left_panel_style.bg_color = pal["sidebar_bg"]
		_left_panel_style.set_corner_radius_all(int(pal.get("hud_radius", 8)))
	if _right_panel_style != null and pal.has("panel_bg"):
		_right_panel_style.bg_color = pal["panel_bg"]
		_right_panel_style.set_corner_radius_all(int(pal.get("hud_radius", 8)))
	var card_bg: Color = pal.get("card_bg", Color(0.15, 0.165, 0.20, 0.95))
	var card_active_bg: Color = pal.get("tab_active_bg", Color(0.18, 0.22, 0.29, 0.96))
	var border_col: Color = pal.get("border", Color(0.24, 0.27, 0.33, 0.85))
	var accent_col: Color = pal.get("accent", Color(0.45, 0.68, 1.0, 0.9))
	var rad: int = int(pal.get("hud_radius", 10))
	var bw: int = int(pal.get("border_w", 1))
	var sh_sz: int = int(pal.get("shadow_size", 0))
	var sh_off: Vector2 = pal.get("shadow_offset", Vector2.ZERO)
	var sh_col: Color = pal.get("shadow_color", Color(0, 0, 0, 0))
	_NoteCard._ensure_shared_styles()
	for sb in [_NoteCard._sb_normal, _NoteCard._sb_active, _NoteCard._sb_selected, _NoteCard._sb_pinned, _NoteCard._sb_active_pinned]:
		if sb != null:
			sb.set_corner_radius_all(rad)
			sb.shadow_size = sh_sz
			sb.shadow_offset = sh_off
			sb.shadow_color = sh_col
	if _NoteCard._sb_normal != null:
		_NoteCard._sb_normal.bg_color = card_bg
		_NoteCard._sb_normal.border_color = border_col
		_NoteCard._sb_normal.set_border_width_all(bw)
	if _NoteCard._sb_active != null:
		_NoteCard._sb_active.bg_color = card_active_bg
		_NoteCard._sb_active.border_color = accent_col
		_NoteCard._sb_active.set_border_width_all(maxi(2, bw))
	if _NoteCard._sb_active_pinned != null:
		_NoteCard._sb_active_pinned.bg_color = card_active_bg
	if _NoteCard._sb_selected != null:
		_NoteCard._sb_selected.bg_color = card_active_bg
		_NoteCard._sb_selected.border_color = accent_col
	if _NoteCard._sb_pinned != null:
		_NoteCard._sb_pinned.bg_color = card_bg
	if _NoteCard._sb_preview_frame != null:
		_NoteCard._sb_preview_frame.set_corner_radius_all(maxi(0, rad - 4) if rad > 0 else 0)
	_FolderCard._ensure_shared_styles()
	if _FolderCard._sb_normal != null:
		_FolderCard._sb_normal.bg_color = card_bg
		_FolderCard._sb_normal.border_color = border_col
		_FolderCard._sb_normal.set_border_width_all(bw)
		_FolderCard._sb_normal.set_corner_radius_all(rad)
		_FolderCard._sb_normal.shadow_size = sh_sz
		_FolderCard._sb_normal.shadow_offset = sh_off
		_FolderCard._sb_normal.shadow_color = sh_col
	if _FolderCard._sb_selected != null:
		_FolderCard._sb_selected.bg_color = card_active_bg
		_FolderCard._sb_selected.border_color = accent_col
		_FolderCard._sb_selected.set_border_width_all(maxi(2, bw))
		_FolderCard._sb_selected.set_corner_radius_all(rad)
		_FolderCard._sb_selected.shadow_size = sh_sz
		_FolderCard._sb_selected.shadow_offset = sh_off
		_FolderCard._sb_selected.shadow_color = sh_col
	if _FolderCard._sb_drop != null:
		_FolderCard._sb_drop.bg_color = card_active_bg
		_FolderCard._sb_drop.border_color = accent_col
		_FolderCard._sb_drop.set_corner_radius_all(rad)
	if _FolderCard._sb_icon_frame != null:
		_FolderCard._sb_icon_frame.bg_color = pal.get("tab_inactive_bg", Color(0.19, 0.22, 0.28, 0.95))
		_FolderCard._sb_icon_frame.set_corner_radius_all(maxi(0, rad - 3) if rad > 0 else 0)
	var btn_rad: int = int(pal.get("btn_radius", 6))
	var row_bg: Color = pal.get("btn_bg", Color(0.15, 0.165, 0.20, 0.55))
	var row_hover: Color = pal.get("btn_hover", Color(0.26, 0.42, 0.62, 0.95))
	var row_sel: Color = pal.get("tab_active_bg", Color(0.22, 0.29, 0.42, 0.95))
	_RootDropZone._ensure_shared_styles()
	if _RootDropZone._sb_normal != null:
		_RootDropZone._sb_normal.bg_color = row_bg
		_RootDropZone._sb_normal.border_color = border_col
		_RootDropZone._sb_normal.set_border_width_all(bw if (bw > 1 or btn_rad == 0) else 0)
		_RootDropZone._sb_normal.set_corner_radius_all(btn_rad)
	if _RootDropZone._sb_hover != null:
		_RootDropZone._sb_hover.bg_color = row_hover
		_RootDropZone._sb_hover.border_color = accent_col
		_RootDropZone._sb_hover.set_border_width_all(maxi(1, bw))
		_RootDropZone._sb_hover.set_corner_radius_all(btn_rad)
	_FolderRow._ensure_shared_styles()
	if _FolderRow._sb_normal != null:
		_FolderRow._sb_normal.bg_color = row_bg
		_FolderRow._sb_normal.border_color = border_col
		_FolderRow._sb_normal.set_border_width_all(bw if (bw > 1 or btn_rad == 0) else 0)
		_FolderRow._sb_normal.set_corner_radius_all(btn_rad)
	if _FolderRow._sb_selected != null:
		_FolderRow._sb_selected.bg_color = row_sel
		_FolderRow._sb_selected.border_color = accent_col
		_FolderRow._sb_selected.set_border_width_all(maxi(2, bw))
		_FolderRow._sb_selected.set_corner_radius_all(btn_rad)
	if _FolderRow._sb_multi_selected != null:
		_FolderRow._sb_multi_selected.bg_color = row_sel
		_FolderRow._sb_multi_selected.border_color = accent_col
		_FolderRow._sb_multi_selected.set_border_width_all(maxi(2, bw))
		_FolderRow._sb_multi_selected.set_corner_radius_all(btn_rad)
	if _FolderRow._sb_hover != null:
		_FolderRow._sb_hover.bg_color = row_hover
		_FolderRow._sb_hover.border_color = accent_col
		_FolderRow._sb_hover.set_border_width_all(maxi(1, bw))
		_FolderRow._sb_hover.set_corner_radius_all(btn_rad)
	if prompt_popup != null:
		var psb: StyleBox = prompt_popup.get_theme_stylebox("panel")
		if psb is StyleBoxFlat:
			var pf := psb as StyleBoxFlat
			pf.bg_color = pal.get("hud_bg", card_bg)
			pf.border_color = border_col
			pf.set_border_width_all(bw)
			pf.set_corner_radius_all(rad)
			pf.shadow_size = sh_sz
			pf.shadow_offset = sh_off
			pf.shadow_color = sh_col
	if _drag_ghost != null:
		var gsb: StyleBox = _drag_ghost.get_theme_stylebox("panel")
		if gsb is StyleBoxFlat:
			var gf := gsb as StyleBoxFlat
			gf.bg_color = pal.get("hud_bg", card_active_bg)
			gf.border_color = accent_col
			gf.set_border_width_all(maxi(2, bw))
			gf.set_corner_radius_all(rad)
			gf.shadow_size = sh_sz
			gf.shadow_offset = sh_off
			gf.shadow_color = sh_col
	if bulk_action_bar != null:
		var bsb: StyleBox = bulk_action_bar.get_theme_stylebox("panel")
		if bsb is StyleBoxFlat:
			var bf := bsb as StyleBoxFlat
			bf.bg_color = card_active_bg
			bf.border_color = accent_col
			bf.set_border_width_all(bw)
			bf.set_corner_radius_all(btn_rad)
	apply_decorations_only(pal, show_decorations)
	refresh_context_menu_icons()


func apply_decorations_only(pal: Dictionary, show_decorations: bool = true) -> void:
	var whimsy := str(pal.get("whimsy", "")) if show_decorations else ""
	if _forest_moss_bg != null:
		_forest_moss_bg.visible = (whimsy == "pixel_forest")
	if _theme_accent_bar != null:
		if whimsy == "cassette":
			_theme_accent_bar.custom_minimum_size = Vector2(0, 5)
			_theme_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_theme_accent_bar.texture = UiIcons.make_pixel_charm_icon("cassette_rainbow", 120.0)
			_theme_accent_bar.visible = true
		elif whimsy == "retro_8bitdo":
			_theme_accent_bar.custom_minimum_size = Vector2(0, 6)
			_theme_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_theme_accent_bar.texture = UiIcons.make_pixel_charm_icon("nes_stripe", 120.0)
			_theme_accent_bar.visible = true
		elif whimsy == "pixel_forest":
			_theme_accent_bar.custom_minimum_size = Vector2(0, 26)
			_theme_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_theme_accent_bar.stretch_mode = TextureRect.STRETCH_TILE
			_theme_accent_bar.texture = UiIcons.make_pixel_charm_icon("forest_panorama", 240.0)
			_theme_accent_bar.visible = true
		elif whimsy == "cyberpunk":
			_theme_accent_bar.custom_minimum_size = Vector2(0, 4)
			_theme_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_theme_accent_bar.texture = UiIcons.make_pixel_charm_icon("neon_bar", 120.0)
			_theme_accent_bar.visible = true
		elif whimsy == "nord":
			_theme_accent_bar.custom_minimum_size = Vector2(0, 4)
			_theme_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
			_theme_accent_bar.texture = UiIcons.make_pixel_charm_icon("aurora_bar", 120.0)
			_theme_accent_bar.visible = true
		else:
			_theme_accent_bar.visible = false
	if _theme_charm_box != null:
		for ch in _theme_charm_box.get_children():
			_theme_charm_box.remove_child(ch)
			ch.queue_free()
		if whimsy == "pixel_forest":
			for k in ["acorn", "mushroom", "duck", "duckling", "tree"]:
				var tr := TextureRect.new()
				tr.texture = UiIcons.make_pixel_charm_icon(k, 18.0)
				tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				tr.custom_minimum_size = Vector2(18, 18)
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "retro_8bitdo":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("nes_controller", 40.0)
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tr.custom_minimum_size = Vector2(40, 20)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "cassette":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("cassette_tape", 32.0)
			tr.custom_minimum_size = Vector2(32, 20)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "matcha":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("matcha_cup", 20.0)
			tr.custom_minimum_size = Vector2(20, 20)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "brutalist":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("bauhaus_stamp", 28.0)
			tr.custom_minimum_size = Vector2(28, 16)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "nord":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("snowflake", 18.0)
			tr.custom_minimum_size = Vector2(18, 18)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "terminal":
			var tl := Label.new()
			tl.text = "> _"
			tl.add_theme_font_size_override("font_size", 14)
			_theme_charm_box.add_child(tl)
			_theme_charm_box.visible = true
		elif whimsy == "midnight":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("moon_stars", 22.0)
			tr.custom_minimum_size = Vector2(22, 18)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		elif whimsy == "light":
			var tr := TextureRect.new()
			tr.texture = UiIcons.make_pixel_charm_icon("sun_cloud", 24.0)
			tr.custom_minimum_size = Vector2(24, 18)
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_theme_charm_box.add_child(tr)
			_theme_charm_box.visible = true
		else:
			_theme_charm_box.visible = false


func _open_note_context_menu(folder: String, title: String, global_pos: Vector2) -> void:
	_ctx_folder = folder
	_ctx_title = title
	var pin_idx := note_context_menu.get_item_index(1)
	if pin_idx != -1:
		note_context_menu.set_item_text(pin_idx, "Unpin" if is_note_pinned(folder, title) else "Pin")
	note_context_menu.position = Vector2i(global_pos)
	note_context_menu.reset_size()
	note_context_menu.popup()


func _open_folder_context_menu(folder_path: String, global_pos: Vector2) -> void:
	var clean := sanitize_folder_path(folder_path)
	if clean == "" or folder_context_menu == null:
		return
	_ctx_target_folder = clean
	var is_default := (clean == DEFAULT_FOLDER)
	var sel_idx := folder_context_menu.get_item_index(2)
	if sel_idx != -1:
		folder_context_menu.set_item_text(sel_idx, "Deselect" if _selected_folders.has(clean) else "Select")
	var ren_idx := folder_context_menu.get_item_index(3)
	if ren_idx != -1:
		folder_context_menu.set_item_disabled(ren_idx, is_default)
	var paste_idx := folder_context_menu.get_item_index(6)
	if paste_idx != -1:
		folder_context_menu.set_item_disabled(paste_idx, not has_clipboard_items())
	var del_idx := folder_context_menu.get_item_index(7)
	if del_idx != -1:
		folder_context_menu.set_item_disabled(del_idx, is_default)
	folder_context_menu.position = Vector2i(global_pos)
	folder_context_menu.reset_size()
	folder_context_menu.popup()


func _on_folder_context_id(id: int) -> void:
	var fp := _ctx_target_folder
	if fp == "":
		return
	match id:
		0:
			_clear_multi_selection(true)
			_set_selected_folder(fp, true)
			refresh_dialog(false)
			if _is_compact_layout and _portrait_folders_open:
				_portrait_folders_open = false
				_update_responsive_layout()
		1:
			prompt_user("New Subfolder in \"%s\":" % fp, "Subfolder", func(nname: String):
				create_folder(fp, nname)
			)
		2:
			if not _multi_select_mode:
				_toggle_multi_select_mode(true)
			_handle_folder_multi_select_click(fp)
		3:
			if fp != DEFAULT_FOLDER:
				prompt_user("Rename Folder:", fp.get_file(), func(new_name: String):
					rename_folder(fp, new_name)
				)
		4:
			copy_folder(fp)
		5:
			var dup := duplicate_folder(fp)
			if dup != "":
				show_status_message("Duplicated folder as \"%s\"" % dup.get_file())
		6:
			paste_clipboard(fp)
		7:
			if fp != DEFAULT_FOLDER:
				delete_folder(fp)


func _open_grid_context_menu() -> void:
	var paste_idx := grid_context_menu.get_item_index(1)
	if paste_idx != -1:
		grid_context_menu.set_item_disabled(paste_idx, not has_clipboard_items())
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
			close_manager(true)
			mark_note_opened(f, t)
			note_opened.emit(f, t)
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
				var dst_nb := selected_manager_notebook
				ensure_note_created(dst_nb, clean)
				close_manager(true)
				new_note_created.emit(dst_nb, clean)
				local_files_changed.emit()
			)
		1:
			paste_clipboard(selected_manager_notebook)
		2:
			_on_import_pdf_as_note_pressed()


func _update_responsive_layout() -> void:
	if _left_panel == null or _right_panel == null:
		return
	var sz := size
	if sz.x <= 1.0 or sz.y <= 1.0:
		sz = get_viewport_rect().size
	var compact := (sz.x < 700.0) or (sz.y > sz.x * 1.05 and sz.x < 850.0)
	_is_compact_layout = compact
	if not compact:
		_portrait_folders_open = false

	if _btn_toggle_folders != null:
		_btn_toggle_folders.visible = compact
		UiIcons.apply_button_icon(_btn_toggle_folders, "arrow_left" if _portrait_folders_open else "folder", 15.0, "Notes" if _portrait_folders_open else "Folders")

	if _modal_card_style != null:
		var top_pad := 8.0 if compact else 14.0
		if OS.get_name() in ["iOS", "Android"]:
			var win := get_window()
			var sf := win.content_scale_factor if win != null else 1.0
			var safe := DisplayServer.get_display_safe_area()
			var inset := float(safe.position.y) / maxf(1.0, sf)
			if inset > 0.0:
				top_pad += inset
		var h_pad := 8.0 if compact else 18.0
		_modal_card_style.content_margin_left = h_pad
		_modal_card_style.content_margin_right = h_pad
		_modal_card_style.content_margin_top = top_pad
		_modal_card_style.content_margin_bottom = 8.0 if compact else 14.0

	if _right_panel_style != null:
		var rp_h := 8.0 if compact else 14.0
		var rp_v := 8.0 if compact else 12.0
		_right_panel_style.content_margin_left = rp_h
		_right_panel_style.content_margin_right = rp_h
		_right_panel_style.content_margin_top = rp_v
		_right_panel_style.content_margin_bottom = rp_v

	if compact:
		_left_panel.custom_minimum_size.x = 0.0
		_left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_left_panel.visible = _portrait_folders_open
		_right_panel.visible = not _portrait_folders_open
		if _hint_lbl != null:
			_hint_lbl.visible = false
		if _header_title_lbl != null:
			_header_title_lbl.text = "Notes"
	else:
		_left_panel.custom_minimum_size.x = 210.0
		_left_panel.size_flags_horizontal = Control.SIZE_FILL
		_left_panel.visible = true
		_right_panel.visible = true
		if _hint_lbl != null:
			_hint_lbl.visible = true
		if _header_title_lbl != null:
			_header_title_lbl.text = "Notes Browser"

	_update_grid_columns()


func _update_grid_columns() -> void:
	if notes_scroll == null or notes_grid == null:
		return
	var avail := notes_scroll.size.x
	if avail <= 10.0:
		avail = (size.x - 32.0) if (size.x > 10.0 and _is_compact_layout) else 900.0
	var cols := 2
	var card_w := 210.0
	if avail < 480.0:
		cols = 2
		notes_grid.add_theme_constant_override("h_separation", 8)
		notes_grid.add_theme_constant_override("v_separation", 8)
		card_w = clampf(floor((avail - 20.0) / 2.0), 120.0, 210.0)
	else:
		notes_grid.add_theme_constant_override("h_separation", 14)
		notes_grid.add_theme_constant_override("v_separation", 14)
		cols = maxi(2, int(floor((avail - 16.0) / 224.0)))
		card_w = 210.0
	notes_grid.columns = cols
	if not is_equal_approx(_current_card_w, card_w):
		_current_card_w = card_w
		for fc in _folder_cards:
			if is_instance_valid(fc):
				(fc as _FolderCard).apply_card_width(card_w)
		for nc in _card_by_title.values():
			if is_instance_valid(nc):
				(nc as _NoteCard).apply_card_width(card_w)


func _sync_paste_button() -> void:
	var can_paste := has_clipboard_items()
	if root_drop_zone != null and root_drop_zone.has_method("set_paste_available"):
		root_drop_zone.set_paste_available(has_copied_folder())
	if btn_paste_note == null:
		return
	btn_paste_note.disabled = not can_paste
	if can_paste:
		var fc := 0
		var nc := 0
		var single_name := ""
		for item in _clipboard_items:
			var t := str(item.get("type", ""))
			if t == "folder":
				var p := str(item.get("path", ""))
				if p != "" and DirAccess.dir_exists_absolute(get_folder_dir(p)):
					fc += 1
					single_name = p.get_file()
			elif t == "note":
				var nf := str(item.get("folder", ""))
				var nt := str(item.get("title", ""))
				if nf != "" and nt != "" and FileAccess.file_exists(get_note_path(nf, nt)):
					nc += 1
					single_name = nt
		if fc == 0 and nc == 0 and not _clipboard_note.is_empty():
			nc = 1
			single_name = str(_clipboard_note.get("title", ""))
		if fc + nc == 1:
			var kind := "folder" if fc == 1 else "note"
			btn_paste_note.tooltip_text = "Paste %s \"%s\" into %s (Ctrl+V)" % [kind, single_name, selected_manager_notebook]
		elif fc > 0 and nc > 0:
			btn_paste_note.tooltip_text = "Paste %d folder(s) & %d note(s) into %s (Ctrl+V)" % [fc, nc, selected_manager_notebook]
		elif fc > 0:
			btn_paste_note.tooltip_text = "Paste %d folder(s) into %s (Ctrl+V)" % [fc, selected_manager_notebook]
		else:
			btn_paste_note.tooltip_text = "Paste %d note(s) into %s (Ctrl+V)" % [nc, selected_manager_notebook]
	else:
		btn_paste_note.tooltip_text = "Copy a note or folder first to paste it"


func _build_prompt_popup() -> void:
	prompt_popup = PanelContainer.new()
	prompt_popup.custom_minimum_size = Vector2(340, 120)
	prompt_popup.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prompt_popup.visible = false

	var p_style := UiIcons.smooth_stylebox(StyleBoxFlat.new())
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
		_hide_prompt_popup()
		if val != "" and prompt_action_callable.is_valid():
			prompt_action_callable.call(val)
	)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	pv.add_child(btns)

	var b_cancel := Button.new()
	b_cancel.text = "Cancel"
	b_cancel.pressed.connect(func(): _hide_prompt_popup())
	btns.add_child(b_cancel)

	var b_ok := Button.new()
	b_ok.text = "OK"
	b_ok.pressed.connect(func():
		var val := prompt_line_edit.text.strip_edges()
		_hide_prompt_popup()
		if val != "" and prompt_action_callable.is_valid():
			prompt_action_callable.call(val)
	)
	btns.add_child(b_ok)


func _hide_prompt_popup() -> void:
	if prompt_popup != null:
		prompt_popup.visible = false
	if prompt_line_edit != null and prompt_line_edit.has_focus():
		prompt_line_edit.release_focus()
	_update_preview_process_state()


func _update_prompt_popup_position() -> void:
	if prompt_popup == null or not prompt_popup.visible:
		return
	var area := size
	if area.x <= 1.0 or area.y <= 1.0:
		area = get_viewport_rect().size
	prompt_popup.custom_minimum_size.x = minf(340.0, maxf(240.0, area.x - 24.0))
	var pop_sz := prompt_popup.size.max(prompt_popup.get_combined_minimum_size())
	var win := get_window()
	var sf := win.content_scale_factor if win != null else 1.0
	var safe := DisplayServer.get_display_safe_area()
	var top_pad := maxf(20.0, float(safe.position.y) / maxf(1.0, sf) + 12.0)
	var kb_h := 0.0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		var raw_kb := float(DisplayServer.virtual_keyboard_get_height())
		if raw_kb > 0.0:
			kb_h = raw_kb / maxf(1.0, sf)
	var target_y := 0.0
	if kb_h > 0.0:
		var max_y := maxf(top_pad, area.y - kb_h - pop_sz.y - 16.0)
		var avail := maxf(0.0, max_y - top_pad)
		target_y = top_pad + avail * 0.5
	elif OS.get_name() in ["Android", "iOS"]:
		target_y = clampf(area.y * 0.22 - pop_sz.y * 0.5, top_pad, maxf(top_pad, area.y - pop_sz.y - 16.0))
	else:
		target_y = clampf((area.y - pop_sz.y) * 0.5, top_pad, maxf(top_pad, area.y - pop_sz.y - 16.0))
	var target_x := clampf((area.x - pop_sz.x) * 0.5, 12.0, maxf(12.0, area.x - pop_sz.x - 12.0))
	prompt_popup.position = Vector2(target_x, target_y)


func prompt_user(dialog_title: String, default_text: String, on_confirm: Callable) -> void:
	_ensure_ui_built()
	if lbl_prompt_title != null:
		lbl_prompt_title.text = dialog_title
	if prompt_line_edit != null:
		prompt_line_edit.text = default_text
	prompt_action_callable = on_confirm
	prompt_popup.visible = true
	prompt_popup.reset_size()
	_update_prompt_popup_position()
	call_deferred("_update_prompt_popup_position")
	_update_preview_process_state()
	prompt_line_edit.grab_focus()
	prompt_line_edit.select_all()


# ---------------------------------------------------------------- Multi-Select Helpers

func _toggle_multi_select_mode(enabled: bool) -> void:
	_multi_select_mode = enabled
	if btn_select_mode != null and btn_select_mode.button_pressed != enabled:
		btn_select_mode.set_pressed_no_signal(enabled)
	if not enabled:
		_clear_multi_selection(false)
	_update_bulk_action_bar()


func _clear_multi_selection(exit_mode: bool = false) -> void:
	if exit_mode:
		_multi_select_mode = false
		if btn_select_mode != null and btn_select_mode.button_pressed:
			btn_select_mode.set_pressed_no_signal(false)
	_last_selected_note_title = ""
	if not _selected_notes.is_empty():
		var prev_keys := _selected_notes.keys()
		_selected_notes.clear()
		for t in prev_keys:
			var c = _card_by_title.get(t, null)
			if is_instance_valid(c):
				c.set_selected(false)
	if not _selected_folders.is_empty():
		var prev_f := _selected_folders.keys()
		_selected_folders.clear()
		for fp in prev_f:
			var fc = _folder_card_by_path.get(fp, null)
			if is_instance_valid(fc):
				fc.set_selected(false)
			var fr = _folder_row_by_path.get(fp, null)
			if is_instance_valid(fr):
				fr.set_multi_selected(false)
	_update_bulk_action_bar()


func _handle_note_multi_select_click(title: String, shift_range: bool) -> void:
	if shift_range and _last_selected_note_title != "" and _displayed_note_titles.has(_last_selected_note_title) and _displayed_note_titles.has(title):
		var i0 := _displayed_note_titles.find(_last_selected_note_title)
		var i1 := _displayed_note_titles.find(title)
		var a := mini(i0, i1)
		var b := maxi(i0, i1)
		for idx in range(a, b + 1):
			var rt := _displayed_note_titles[idx]
			_selected_notes[rt] = true
			var c = _card_by_title.get(rt, null)
			if is_instance_valid(c):
				c.set_selected(true)
	else:
		if _selected_notes.has(title):
			_selected_notes.erase(title)
			var c = _card_by_title.get(title, null)
			if is_instance_valid(c):
				c.set_selected(false)
		else:
			_selected_notes[title] = true
			var c = _card_by_title.get(title, null)
			if is_instance_valid(c):
				c.set_selected(true)
		_last_selected_note_title = title
	_update_bulk_action_bar()


func _handle_folder_multi_select_click(folder_path: String) -> void:
	var clean := sanitize_folder_path(folder_path)
	if clean == "":
		return
	if _selected_folders.has(clean):
		_selected_folders.erase(clean)
		var fc = _folder_card_by_path.get(clean, null)
		if is_instance_valid(fc):
			fc.set_selected(false)
		var fr = _folder_row_by_path.get(clean, null)
		if is_instance_valid(fr):
			fr.set_multi_selected(false)
	else:
		_selected_folders[clean] = true
		var fc = _folder_card_by_path.get(clean, null)
		if is_instance_valid(fc):
			fc.set_selected(true)
		var fr = _folder_row_by_path.get(clean, null)
		if is_instance_valid(fr):
			fr.set_multi_selected(true)
	_update_bulk_action_bar()


func _on_bulk_select_all_pressed() -> void:
	if _displayed_note_titles.is_empty() and _displayed_subfolders.is_empty():
		return
	var all_notes := true
	for t in _displayed_note_titles:
		if not _selected_notes.has(t):
			all_notes = false
			break
	var all_folders := true
	for fp in _displayed_subfolders:
		if not _selected_folders.has(fp):
			all_folders = false
			break
	if all_notes and all_folders:
		_clear_multi_selection(false)
		return
	for fp in _displayed_subfolders:
		_selected_folders[fp] = true
		var fc = _folder_card_by_path.get(fp, null)
		if is_instance_valid(fc):
			fc.set_selected(true)
		var fr = _folder_row_by_path.get(fp, null)
		if is_instance_valid(fr):
			fr.set_multi_selected(true)
	for t in _displayed_note_titles:
		_selected_notes[t] = true
		var c = _card_by_title.get(t, null)
		if is_instance_valid(c):
			c.set_selected(true)
	_update_bulk_action_bar()


func _update_bulk_action_bar() -> void:
	if bulk_action_bar == null:
		return
	var f_cnt := _selected_folders.size()
	var n_cnt := _selected_notes.size()
	var total := f_cnt + n_cnt
	var show_bar := _multi_select_mode or total > 0
	bulk_action_bar.visible = show_bar
	if not show_bar:
		return
	if total == 0:
		lbl_bulk_count.text = "Tap folders or notes to select"
	elif f_cnt > 0 and n_cnt > 0:
		lbl_bulk_count.text = "%d folder(s), %d note(s) selected" % [f_cnt, n_cnt]
	elif f_cnt > 0:
		lbl_bulk_count.text = "%d folder(s) selected" % f_cnt
	else:
		lbl_bulk_count.text = "%d note(s) selected" % n_cnt
	var deletable_f := 0
	for fp in _selected_folders.keys():
		if str(fp) != DEFAULT_FOLDER:
			deletable_f += 1
	if btn_bulk_all != null:
		var has_items := (not _displayed_note_titles.is_empty() or not _displayed_subfolders.is_empty())
		var all_sel := has_items
		for t in _displayed_note_titles:
			if not _selected_notes.has(t):
				all_sel = false
				break
		if all_sel:
			for fp in _displayed_subfolders:
				if not _selected_folders.has(fp):
					all_sel = false
					break
		btn_bulk_all.text = "Clear" if all_sel else "Select All"
	if btn_bulk_copy != null:
		btn_bulk_copy.disabled = (total == 0)
	if btn_bulk_duplicate != null:
		btn_bulk_duplicate.disabled = (total == 0)
	if btn_bulk_move != null:
		btn_bulk_move.disabled = (n_cnt == 0 and deletable_f == 0)
	if btn_bulk_delete != null:
		btn_bulk_delete.disabled = (n_cnt == 0 and deletable_f == 0)


func _on_bulk_copy_pressed() -> void:
	if _selected_folders.is_empty() and _selected_notes.is_empty():
		return
	copy_selection(_selected_folders.keys(), selected_manager_notebook, _selected_notes.keys())


func _on_bulk_duplicate_pressed() -> void:
	if _selected_folders.is_empty() and _selected_notes.is_empty():
		return
	var dedup_f := _dedupe_nested_folders(_selected_folders.keys())
	var dup_folders: Array[String] = []
	for fp in dedup_f:
		var slash := fp.rfind("/")
		var parent_p := "" if slash == -1 else fp.substr(0, slash)
		var res_f := duplicate_folder_to(fp, parent_p, false)
		if res_f != "":
			dup_folders.append(res_f)
	var dup_notes: Array[String] = []
	for t in _selected_notes.keys():
		var res_n := duplicate_note_to(selected_manager_notebook, str(t), selected_manager_notebook, false)
		if res_n != "":
			dup_notes.append(res_n)
	if not dup_folders.is_empty() or not dup_notes.is_empty():
		local_files_changed.emit()
		_clear_multi_selection(true)
		refresh_dialog(not dup_folders.is_empty())
		var parts: Array[String] = []
		if not dup_folders.is_empty():
			parts.append("%d folder(s)" % dup_folders.size())
		if not dup_notes.is_empty():
			parts.append("%d note(s)" % dup_notes.size())
		show_status_message("Duplicated %s" % " & ".join(parts))


func _move_mixed_selection_to(dst_folder: String, folders: Array, note_folder: String, note_titles: Array) -> void:
	var dst_clean := "" if dst_folder.strip_edges() == "" else sanitize_folder_path(dst_folder)
	var moved_notes := 0
	if dst_clean != "" and note_folder != "" and note_folder != dst_clean and not note_titles.is_empty():
		moved_notes = move_notes_bulk(note_folder, note_titles, dst_clean).size()
	var dedup_f := _dedupe_nested_folders(folders)
	var moved_folders := 0
	for fp in dedup_f:
		if fp == DEFAULT_FOLDER:
			continue
		if dst_clean == fp or dst_clean.begins_with(fp + "/"):
			continue
		var res := move_folder(fp, dst_clean)
		if res != "":
			moved_folders += 1
	_clear_multi_selection(true)
	refresh_dialog(moved_folders > 0)
	if moved_folders > 0 or moved_notes > 0:
		var parts: Array[String] = []
		if moved_folders > 0:
			parts.append("%d folder(s)" % moved_folders)
		if moved_notes > 0:
			parts.append("%d note(s)" % moved_notes)
		var target_lbl := "Top Level" if dst_clean == "" else dst_clean.replace("/", " / ")
		show_status_message("Moved %s to %s" % [" & ".join(parts), target_lbl])


func _on_bulk_delete_pressed() -> void:
	if not _selected_notes.is_empty():
		delete_notes_bulk(selected_manager_notebook, _selected_notes.keys())
	var dedup_f := _dedupe_nested_folders(_selected_folders.keys())
	var deleted_f := 0
	for fp in dedup_f:
		if fp == DEFAULT_FOLDER:
			continue
		if delete_folder(fp):
			deleted_f += 1
	_clear_multi_selection(true)
	if deleted_f > 0:
		show_status_message("Moved %d folder(s) to Trash" % deleted_f)


func _open_bulk_move_menu() -> void:
	if bulk_move_menu == null or (_selected_notes.is_empty() and _selected_folders.is_empty()):
		return
	bulk_move_menu.clear()
	var sel_folders := _dedupe_nested_folders(_selected_folders.keys())
	var has_nested_sel := false
	for sf in sel_folders:
		if sf != DEFAULT_FOLDER and sf.contains("/"):
			has_nested_sel = true
			break
	var idx := 0
	if _selected_notes.is_empty() and has_nested_sel:
		bulk_move_menu.add_item("Top Level", idx)
		bulk_move_menu.set_item_metadata(bulk_move_menu.get_item_count() - 1, "")
		idx += 1
	var folders := get_all_folders()
	for f in folders:
		if sel_folders.is_empty() and f == selected_manager_notebook:
			continue
		var blocked := false
		for sf in sel_folders:
			if f == sf or f.begins_with(sf + "/"):
				blocked = true
				break
		if blocked:
			continue
		bulk_move_menu.add_item(f.replace("/", " / "), idx)
		bulk_move_menu.set_item_metadata(bulk_move_menu.get_item_count() - 1, f)
		idx += 1
	if bulk_move_menu.get_item_count() == 0:
		bulk_move_menu.add_item("(No valid destination)", -1)
		bulk_move_menu.set_item_disabled(0, true)
	if btn_bulk_move != null:
		bulk_move_menu.position = Vector2i(btn_bulk_move.get_screen_position() + Vector2(0, btn_bulk_move.size.y))
	else:
		bulk_move_menu.position = Vector2i(get_global_mouse_position())
	bulk_move_menu.reset_size()
	bulk_move_menu.popup()


func _on_bulk_move_folder_id(id: int) -> void:
	if bulk_move_menu == null or id < 0:
		return
	var item_idx := bulk_move_menu.get_item_index(id)
	if item_idx == -1:
		return
	var dst_folder := str(bulk_move_menu.get_item_metadata(item_idx))
	if _selected_folders.is_empty():
		if dst_folder == "" or dst_folder == selected_manager_notebook or _selected_notes.is_empty():
			return
		move_notes_bulk(selected_manager_notebook, _selected_notes.keys(), dst_folder)
	else:
		_move_mixed_selection_to(dst_folder, _selected_folders.keys(), selected_manager_notebook, _selected_notes.keys())


# ---------------------------------------------------------------- Refresh UI

func refresh_dialog(rebuild_tree: bool = true) -> void:
	if folder_tree_box == null or notes_grid == null:
		return

	_clear_browser_drag()
	_load_meta()
	ensure_notebooks_structure()

	if not DirAccess.dir_exists_absolute(get_folder_dir(selected_manager_notebook)):
		var all_f := get_all_folders()
		_set_selected_folder(all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER, true)

	if lbl_breadcrumb != null:
		lbl_breadcrumb.text = " / " + selected_manager_notebook.replace("/", " / ")
	if sort_option != null:
		sort_option.select(1 if get_sort_mode() == SORT_LAST_OPENED else 0)
	_sync_paste_button()

	# 1. Folder tree: rebuild only on structural changes; otherwise update highlight in place
	if rebuild_tree or _folder_rows.is_empty():
		_rebuild_folder_tree()
	else:
		_update_folder_tree_selection()

	# 2. Rebuild note cards grid with async preview loading
	_rebuild_notes_grid()


func _rebuild_folder_tree() -> void:
	if folder_tree_box == null:
		return
	_folder_rows.clear()
	_folder_row_by_path.clear()
	for c in folder_tree_box.get_children():
		folder_tree_box.remove_child(c)
		c.queue_free()

	var top_folders := get_direct_subfolders("")
	for tf in top_folders:
		_add_folder_tree_rows(tf, 0)


func _update_folder_tree_selection() -> void:
	for row in _folder_rows:
		if is_instance_valid(row):
			row.set_selected(row.folder_path == selected_manager_notebook)
			row.set_multi_selected(_selected_folders.has(row.folder_path))


func _rebuild_notes_grid() -> void:
	if notes_grid == null:
		return
	var subfolders := get_direct_subfolders(selected_manager_notebook)
	var cur_subs := PackedStringArray(subfolders)
	var notes := get_notes_in_notebook(selected_manager_notebook)
	var sort_mode := get_sort_mode()
	var folder_lbl := selected_manager_notebook.replace("/", " / ")
	lbl_notes_section_title.text = "%s (%d)" % [folder_lbl, notes.size()] if subfolders.is_empty() else "%s (%d folders, %d)" % [folder_lbl, subfolders.size(), notes.size()]
	_update_grid_columns()

	var cur_titles := PackedStringArray()
	cur_titles.resize(notes.size())
	var valid_sel: Dictionary = {}
	for i in range(notes.size()):
		var t := str(notes[i]["title"])
		cur_titles[i] = t
		if _selected_notes.has(t):
			valid_sel[t] = true

	# Prune only non-existent selected folders so sidebar selections stay intact across grid refreshes
	for fp in _selected_folders.keys():
		if not DirAccess.dir_exists_absolute(get_folder_dir(str(fp))):
			_selected_folders.erase(fp)

	# Fast path: reuse existing _NoteCard children when folder, sort mode, subfolders, and note list are unchanged
	if (
		(not notes.is_empty() or not subfolders.is_empty())
		and _pending_card_infos.is_empty()
		and _rendered_folder == selected_manager_notebook
		and _rendered_sort_mode == sort_mode
		and _rendered_subfolders == cur_subs
		and _rendered_titles == cur_titles
		and _card_by_title.size() == notes.size()
	):
		lbl_empty_state.visible = false
		_selected_notes = valid_sel
		for sf in cur_subs:
			var fc = _folder_card_by_path.get(sf, null)
			if is_instance_valid(fc):
				fc.set_selected(_selected_folders.has(sf))
		for t in cur_titles:
			var card: _NoteCard = _card_by_title[t]
			if is_instance_valid(card):
				card.set_active(card.folder_path == current_notebook and card.note_title == current_note)
				card.set_selected(valid_sel.has(t))
				var tex := request_card_preview(selected_manager_notebook, t, card, true)
				card.set_preview_texture(tex)
		_update_bulk_action_bar()
		_update_preview_process_state()
		return

	_bump_preview_gen()
	_preview_job_queue.clear()
	_preview_queued_set.clear()
	_pending_card_infos.clear()
	_preview_card_map.clear()
	_folder_cards.clear()
	_folder_card_by_path.clear()
	_displayed_subfolders.clear()
	_card_by_title.clear()
	_displayed_note_titles.clear()
	_rendered_folder = selected_manager_notebook
	_rendered_subfolders = cur_subs
	_rendered_titles = cur_titles
	_rendered_sort_mode = sort_mode

	for c in notes_grid.get_children():
		notes_grid.remove_child(c)
		c.queue_free()

	if notes.is_empty() and subfolders.is_empty():
		lbl_empty_state.visible = true
		_selected_notes.clear()
		_update_bulk_action_bar()
		_update_preview_process_state()
		return
	lbl_empty_state.visible = false

	for sf in subfolders:
		_displayed_subfolders.append(sf)
		var fc := _FolderCard.new(self, sf)
		fc.apply_card_width(_current_card_w)
		fc.set_selected(_selected_folders.has(sf))
		_folder_cards.append(fc)
		_folder_card_by_path[sf] = fc
		notes_grid.add_child(fc)

	for n in notes:
		_displayed_note_titles.append(str(n["title"]))
	_selected_notes = valid_sel

	var init_cnt := mini(INITIAL_CARD_BATCH, notes.size())
	for i in range(init_cnt):
		var n: Dictionary = notes[i]
		var t := str(n["title"])
		var card := _NoteCard.new(self, selected_manager_notebook, n, true)
		card.apply_card_width(_current_card_w)
		_card_by_title[t] = card
		if valid_sel.has(t):
			card.set_selected(true)
		notes_grid.add_child(card)
	for i in range(init_cnt, notes.size()):
		_pending_card_infos.append(notes[i])

	_update_bulk_action_bar()
	_update_preview_process_state()


func _add_folder_tree_rows(folder_path: String, depth: int) -> void:
	var children := get_direct_subfolders(folder_path)
	var has_children := not children.is_empty()
	var collapsed := is_folder_collapsed(folder_path)
	var row := _FolderRow.new(self, folder_path, depth, has_children, collapsed)
	row.set_multi_selected(_selected_folders.has(folder_path))
	folder_tree_box.add_child(row)
	_folder_rows.append(row)
	_folder_row_by_path[folder_path] = row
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


static func _query_android_content_display_name(uri_str: String) -> String:
	if OS.get_name() != "Android" or not uri_str.begins_with("content://"):
		return ""
	if not Engine.has_singleton("AndroidRuntime"):
		return ""
	var android_rt = Engine.get_singleton("AndroidRuntime")
	if android_rt == null:
		return ""
	var activity = android_rt.getActivity()
	if activity == null:
		return ""
	var resolver = activity.getContentResolver()
	if resolver == null:
		return ""
	var uri_cls = JavaClassWrapper.wrap("android.net.Uri")
	if uri_cls == null:
		return ""
	var uri = uri_cls.parse(uri_str)
	if uri == null:
		return ""
	var cursor = resolver.query(uri, PackedStringArray(["_display_name"]), null, null, null, null)
	if cursor == null:
		cursor = resolver.query(uri, null, null, null, null, null)
	if cursor == null:
		return ""
	var disp := ""
	if cursor.moveToFirst():
		var col_idx := int(cursor.getColumnIndex("_display_name"))
		if col_idx >= 0:
			var val = cursor.getString(col_idx)
			if val != null:
				disp = str(val).strip_edges()
	cursor.close()
	return disp


static func _is_opaque_android_id(name_str: String) -> bool:
	var s := name_str.strip_edges().to_lower()
	if s.is_empty():
		return true
	if s.is_valid_int():
		return true
	var rx := RegEx.new()
	rx.compile("^(msf|document|image|video|audio|downloads|raw):\\d+$")
	return rx.search(s) != null


static func _peek_opaque_import_filename(path: String) -> String:
	var gp := ProjectSettings.globalize_path(path)
	var open_p := path if FileAccess.file_exists(path) else (gp if FileAccess.file_exists(gp) else "")
	if not open_p.is_empty():
		var f := FileAccess.open(open_p, FileAccess.READ)
		if f != null:
			var head := f.get_buffer(5).get_string_from_ascii()
			f.close()
			if head.begins_with("%PDF-"):
				var pt := PDFImporter.peek_pdf_title(open_p)
				if not pt.is_empty():
					return pt + ".pdf"
				return "Imported PDF.pdf"
			elif head.begins_with("PK"):
				var nt := NPImporter.peek_note_title(open_p)
				if not nt.is_empty():
					return nt + ".np"
				return "Imported Note.np"
	return "Imported PDF.pdf"


static func resolve_import_filename(path: String) -> String:
	if path.is_empty():
		return ""
	if OS.get_name() == "Android" and path.begins_with("content://"):
		var disp := _query_android_content_display_name(path)
		if not disp.is_empty():
			return disp.replace("\\", "/").get_file().strip_edges()

	var cleaned := path.strip_edges()
	if cleaned.begins_with("content://") or cleaned.begins_with("file://"):
		var q_pos := cleaned.find("?")
		if q_pos != -1:
			cleaned = cleaned.substr(0, q_pos)
		var h_pos := cleaned.find("#")
		if h_pos != -1:
			cleaned = cleaned.substr(0, h_pos)

	var decoded := cleaned
	for _i in range(2):
		var next_d := decoded.uri_decode()
		if next_d == decoded:
			break
		decoded = next_d

	var seg := decoded.replace("\\", "/").get_file().strip_edges()
	var colon_pos := seg.rfind(":")
	if colon_pos != -1:
		if _is_opaque_android_id(seg):
			return _peek_opaque_import_filename(path)
		seg = seg.substr(colon_pos + 1).strip_edges()
	if _is_opaque_android_id(seg):
		return _peek_opaque_import_filename(path)
	return seg


static func resolve_import_note_title(path: String) -> String:
	var fname := resolve_import_filename(path)
	var ext_l := fname.get_extension().to_lower()
	var base := fname.get_basename() if (ext_l in ["pdf", "np"]) else fname
	if path.find("drawvec_inbox") != -1:
		var rx_uid := RegEx.new()
		rx_uid.compile("_[0-9A-Fa-f]{8}$")
		var m := rx_uid.search(base)
		if m != null and m.get_start() > 0:
			base = base.substr(0, m.get_start())
	return base.strip_edges()


func _on_pdf_file_selected(path: String) -> void:
	var resolved_file := resolve_import_filename(path)
	var is_np := (resolved_file.get_extension().to_lower() == "np" or path.get_extension().to_lower() == "np")
	var raw_name := resolve_import_note_title(path)
	if is_np:
		if NPImporter.is_bulk_np(path):
			pdf_note_imported.emit(selected_manager_notebook, sanitize_name(raw_name), path)
			local_files_changed.emit()
			return
		var peeked := NPImporter.peek_note_title(path)
		if peeked != "":
			raw_name = peeked
	var note_title := sanitize_name(raw_name)
	var dst_nb := selected_manager_notebook
	ensure_note_created(dst_nb, note_title)
	close_manager(true)
	pdf_note_imported.emit(dst_nb, note_title, path)
	local_files_changed.emit()


# ---------------------------------------------------------------- Tree Row, Root Drop Zone & Note Card Inner Classes

class _RootDropZone:
	extends PanelContainer
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_hover: StyleBoxFlat
	var manager: NotesManager
	var _lbl: Label
	var _btn_paste_root: Button

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true
		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.bg_color = Color(0.16, 0.175, 0.215, 0.7)
		_sb_normal.set_corner_radius_all(5)
		_sb_normal.content_margin_left = 8
		_sb_normal.content_margin_right = 8
		_sb_normal.content_margin_top = 4
		_sb_normal.content_margin_bottom = 4

		_sb_hover = _sb_normal.duplicate()
		_sb_hover.bg_color = Color(0.24, 0.38, 0.56, 0.9)
		_sb_hover.border_color = Color(0.45, 0.72, 1.0, 1.0)
		_sb_hover.set_border_width_all(1)

	func _init(p_mgr: NotesManager) -> void:
		_ensure_shared_styles()
		manager = p_mgr
		add_theme_stylebox_override("panel", _sb_normal)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		add_child(row)
		var ico := UiIcons.make_icon_rect("arrow_up", 13.0, Color(1, 1, 1, 0.65))
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(ico)
		_lbl = Label.new()
		_lbl.text = "Top Level (Drop here)"
		_lbl.modulate = Color(1, 1, 1, 0.65)
		_lbl.add_theme_font_size_override("font_size", 11)
		_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lbl.clip_text = true
		_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_lbl)

		_btn_paste_root = Button.new()
		UiIcons.apply_button_icon(_btn_paste_root, "paste", 12.0, "Paste")
		_btn_paste_root.focus_mode = Control.FOCUS_NONE
		_btn_paste_root.tooltip_text = "Paste copied folder at top level"
		_btn_paste_root.visible = false
		_btn_paste_root.custom_minimum_size = Vector2(0, 20)
		_btn_paste_root.pressed.connect(func():
			manager.paste_clipboard("")
		)
		row.add_child(_btn_paste_root)

	func set_paste_available(can_paste: bool) -> void:
		if _btn_paste_root != null:
			_btn_paste_root.visible = can_paste

	func set_drop_highlight(active: bool) -> void:
		add_theme_stylebox_override("panel", _sb_hover if active else _sb_normal)


class _FolderRow:
	extends PanelContainer
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_selected: StyleBoxFlat
	static var _sb_multi_selected: StyleBoxFlat
	static var _sb_hover: StyleBoxFlat
	var manager: NotesManager
	var folder_path: String
	var _is_selected: bool = false
	var _is_multi_selected: bool = false
	var _folder_icon: TextureRect
	var _check_badge: Label

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true
		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.bg_color = Color(0.15, 0.165, 0.20, 0.55)
		_sb_normal.set_corner_radius_all(6)
		_sb_normal.content_margin_left = 4
		_sb_normal.content_margin_right = 4
		_sb_normal.content_margin_top = 3
		_sb_normal.content_margin_bottom = 3

		_sb_selected = _sb_normal.duplicate()
		_sb_selected.bg_color = Color(0.22, 0.29, 0.42, 0.95)

		_sb_multi_selected = _sb_normal.duplicate()
		_sb_multi_selected.bg_color = Color(0.20, 0.30, 0.44, 0.98)
		_sb_multi_selected.border_color = Color(0.35, 0.72, 1.0, 1.0)
		_sb_multi_selected.set_border_width_all(2)

		_sb_hover = _sb_normal.duplicate()
		_sb_hover.bg_color = Color(0.26, 0.42, 0.62, 0.95)
		_sb_hover.border_color = Color(0.5, 0.78, 1.0, 1.0)
		_sb_hover.set_border_width_all(1)

	func _init(p_mgr: NotesManager, p_path: String, depth: int, has_children: bool, collapsed: bool) -> void:
		_ensure_shared_styles()
		manager = p_mgr
		folder_path = p_path
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

		_is_selected = (folder_path == manager.selected_manager_notebook)
		_apply_row_style()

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

		_check_badge = Label.new()
		_check_badge.text = "✓"
		_check_badge.add_theme_font_size_override("font_size", 12)
		_check_badge.visible = false
		_check_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_check_badge)

		var leaf := folder_path.get_file()
		_folder_icon = UiIcons.make_icon_rect("folder_open" if _is_selected else "folder", 15.0, Color.WHITE)
		row.add_child(_folder_icon)
		var lbl := Label.new()
		lbl.text = leaf
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl.tooltip_text = folder_path
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(lbl)

		if manager.sync_badge_enabled and (folder_path == manager.synced_folder_path or (manager.synced_folder_path == "" and depth == 0)):
			var sync_ico := UiIcons.make_icon_rect("cloud_sync", 13.0, Color(0.55, 0.85, 1.0, 0.9))
			sync_ico.tooltip_text = "Synced with Nextcloud"
			sync_ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sync_ico)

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

		var b_menu := Button.new()
		UiIcons.apply_button_icon(b_menu, "more_horizontal", 13.0)
		b_menu.flat = true
		b_menu.focus_mode = Control.FOCUS_NONE
		b_menu.custom_minimum_size = Vector2(24, 24)
		b_menu.tooltip_text = "Folder actions (Select, Copy, Duplicate, Rename, Delete...)"
		b_menu.pressed.connect(func():
			manager._open_folder_context_menu(folder_path, b_menu.get_screen_position() + Vector2(0, b_menu.size.y))
		)
		row.add_child(b_menu)

	func _apply_row_style() -> void:
		if _is_multi_selected:
			add_theme_stylebox_override("panel", _sb_multi_selected)
		elif _is_selected:
			add_theme_stylebox_override("panel", _sb_selected)
		else:
			add_theme_stylebox_override("panel", _sb_normal)

	func set_selected(sel: bool) -> void:
		if _is_selected == sel:
			return
		_is_selected = sel
		_apply_row_style()
		if _folder_icon != null:
			_folder_icon.texture = UiIcons.get_icon("folder_open" if sel else "folder", 15.0)
			_folder_icon.modulate = Color.WHITE

	func set_multi_selected(sel: bool) -> void:
		if _is_multi_selected == sel:
			return
		_is_multi_selected = sel
		if _check_badge != null:
			_check_badge.visible = sel
		_apply_row_style()

	func set_drop_highlight(active: bool) -> void:
		if active:
			add_theme_stylebox_override("panel", _sb_hover)
		else:
			_apply_row_style()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				manager._begin_drag_candidate({"type": "folder", "path": folder_path}, get_global_transform() * event.position, -1)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				manager._open_folder_context_menu(folder_path, get_global_mouse_position())
		elif event is InputEventScreenTouch and event.pressed:
			manager._begin_drag_candidate({"type": "folder", "path": folder_path}, get_global_transform() * event.position, event.index)


class _FolderCard:
	extends PanelContainer
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_selected: StyleBoxFlat
	static var _sb_drop: StyleBoxFlat
	static var _sb_icon_frame: StyleBoxFlat
	static var _sb_check_badge: StyleBoxFlat

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true

		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.bg_color = Color(0.15, 0.165, 0.20, 0.95)
		_sb_normal.border_color = Color(0.24, 0.27, 0.33, 0.85)
		_sb_normal.set_border_width_all(1)
		_sb_normal.set_corner_radius_all(10)
		_sb_normal.set_content_margin_all(8)

		_sb_selected = _sb_normal.duplicate()
		_sb_selected.bg_color = Color(0.20, 0.27, 0.38, 0.98)
		_sb_selected.border_color = Color(0.35, 0.72, 1.0, 1.0)
		_sb_selected.set_border_width_all(2)

		_sb_drop = _sb_normal.duplicate()
		_sb_drop.bg_color = Color(0.22, 0.29, 0.42, 0.98)
		_sb_drop.border_color = Color(0.45, 0.72, 1.0, 0.95)
		_sb_drop.set_border_width_all(2)

		_sb_icon_frame = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_icon_frame.bg_color = Color(0.19, 0.22, 0.28, 0.95)
		_sb_icon_frame.set_corner_radius_all(6)

		_sb_check_badge = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_check_badge.bg_color = Color(0.22, 0.56, 0.98, 0.95)
		_sb_check_badge.set_corner_radius_all(10)
		_sb_check_badge.set_content_margin_all(4)

	var manager: NotesManager
	var folder_path: String
	var _icon_frame: PanelContainer
	var _check_badge: PanelContainer
	var _is_selected: bool = false

	func _init(p_mgr: NotesManager, p_folder_path: String) -> void:
		_ensure_shared_styles()
		manager = p_mgr
		folder_path = p_folder_path

		custom_minimum_size = Vector2(210, 212)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = folder_path.replace("/", " / ")
		_apply_card_style()

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vbox)

		_icon_frame = PanelContainer.new()
		_icon_frame.custom_minimum_size = Vector2(180, 240)
		_icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon_frame.add_theme_stylebox_override("panel", _sb_icon_frame)
		vbox.add_child(_icon_frame)

		var center := CenterContainer.new()
		center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon_frame.add_child(center)

		var f_icon := UiIcons.make_icon_rect("folder", 64.0, Color(0.75, 0.85, 1.0))
		center.add_child(f_icon)

		var overlay_bar := HBoxContainer.new()
		overlay_bar.alignment = BoxContainer.ALIGNMENT_END
		overlay_bar.add_theme_constant_override("separation", 3)
		overlay_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_icon_frame.add_child(overlay_bar)

		_check_badge = PanelContainer.new()
		_check_badge.visible = false
		_check_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_check_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_check_badge.add_theme_stylebox_override("panel", _sb_check_badge)
		var cb_lbl := Label.new()
		cb_lbl.text = "✓"
		cb_lbl.add_theme_font_size_override("font_size", 12)
		cb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_check_badge.add_child(cb_lbl)
		overlay_bar.add_child(_check_badge)

		var ov_spacer := Control.new()
		ov_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ov_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay_bar.add_child(ov_spacer)

		var b_menu := Button.new()
		UiIcons.apply_button_icon(b_menu, "more_horizontal", 15.0)
		b_menu.focus_mode = Control.FOCUS_NONE
		b_menu.custom_minimum_size = Vector2(26, 26)
		b_menu.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b_menu.tooltip_text = "Folder actions (Select, Copy, Duplicate, Rename, Delete...)"
		b_menu.pressed.connect(func():
			manager._open_folder_context_menu(folder_path, b_menu.get_screen_position() + Vector2(0, b_menu.size.y))
		)
		overlay_bar.add_child(b_menu)

		var lbl_name := Label.new()
		lbl_name.text = folder_path.get_file()
		lbl_name.add_theme_font_size_override("font_size", 14)
		lbl_name.clip_text = true
		lbl_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		lbl_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(lbl_name)

		var lbl_sub := Label.new()
		lbl_sub.text = "Folder"
		lbl_sub.add_theme_font_size_override("font_size", 11)
		lbl_sub.modulate = Color(0.7, 0.74, 0.82, 0.85)
		lbl_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(lbl_sub)

	func _apply_card_style() -> void:
		add_theme_stylebox_override("panel", _sb_selected if _is_selected else _sb_normal)

	func set_selected(sel: bool) -> void:
		if _is_selected == sel:
			return
		_is_selected = sel
		if _check_badge != null:
			_check_badge.visible = sel
		_apply_card_style()

	func apply_card_width(card_w: float) -> void:
		var cw := maxf(120.0, card_w)
		var fw := maxf(96.0, cw - 20.0)
		var fh := roundf(fw * 1.25)
		custom_minimum_size = Vector2(cw, fh + 52.0)
		if _icon_frame != null:
			_icon_frame.custom_minimum_size = Vector2(fw, fh)

	func set_drop_highlight(active: bool) -> void:
		add_theme_stylebox_override("panel", _sb_drop if active else (_sb_selected if _is_selected else _sb_normal))

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				manager._begin_drag_candidate({"type": "folder", "path": folder_path, "from_grid": true}, get_global_transform() * event.position, -1)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				manager._open_folder_context_menu(folder_path, get_global_mouse_position())
		elif event is InputEventScreenTouch and event.pressed:
			manager._begin_drag_candidate({"type": "folder", "path": folder_path, "from_grid": true}, get_global_transform() * event.position, event.index)


class _NoteCard:
	extends PanelContainer
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_pinned: StyleBoxFlat
	static var _sb_active: StyleBoxFlat
	static var _sb_active_pinned: StyleBoxFlat
	static var _sb_selected: StyleBoxFlat
	static var _sb_preview_frame: StyleBoxFlat
	static var _sb_check_badge: StyleBoxFlat

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true

		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.bg_color = Color(0.15, 0.165, 0.20, 0.95)
		_sb_normal.border_color = Color(0.24, 0.27, 0.33, 0.85)
		_sb_normal.set_border_width_all(1)
		_sb_normal.set_corner_radius_all(10)
		_sb_normal.set_content_margin_all(8)

		_sb_pinned = _sb_normal.duplicate()
		_sb_pinned.border_color = Color(0.95, 0.78, 0.25, 0.95)
		_sb_pinned.set_border_width_all(2)

		_sb_active = _sb_normal.duplicate()
		_sb_active.bg_color = Color(0.18, 0.22, 0.29, 0.96)
		_sb_active.border_color = Color(0.45, 0.68, 1.0, 0.9)
		_sb_active.set_border_width_all(2)

		_sb_active_pinned = _sb_active.duplicate()
		_sb_active_pinned.border_color = Color(0.95, 0.78, 0.25, 0.95)

		_sb_selected = _sb_normal.duplicate()
		_sb_selected.bg_color = Color(0.20, 0.27, 0.38, 0.98)
		_sb_selected.border_color = Color(0.35, 0.72, 1.0, 1.0)
		_sb_selected.set_border_width_all(2)

		_sb_preview_frame = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_preview_frame.bg_color = Color(0.96, 0.96, 0.95, 1.0)
		_sb_preview_frame.set_corner_radius_all(6)

		_sb_check_badge = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_check_badge.bg_color = Color(0.22, 0.56, 0.98, 0.95)
		_sb_check_badge.set_corner_radius_all(10)
		_sb_check_badge.set_content_margin_all(4)

	var manager: NotesManager
	var folder_path: String
	var note_title: String
	var _thumb_tex: Texture2D
	var _thumb_rect: TextureRect
	var _preview_frame: PanelContainer
	var _check_badge: PanelContainer
	var _lbl_sub: Label
	var _mod_str: String = ""
	var _pinned: bool = false
	var _is_active: bool = false
	var _is_selected: bool = false

	func _init(p_mgr: NotesManager, p_folder: String, info: Dictionary, defer_preview_process: bool = false) -> void:
		_ensure_shared_styles()
		manager = p_mgr
		folder_path = p_folder
		note_title = str(info.get("title", ""))
		_pinned = bool(info.get("pinned", false))
		_mod_str = str(info.get("modified", ""))
		_is_active = (manager.current_notebook == folder_path and manager.current_note == note_title)

		custom_minimum_size = Vector2(210, 212)
		mouse_filter = Control.MOUSE_FILTER_STOP
		tooltip_text = "%s\n%s" % [note_title, _mod_str]

		_apply_card_style()

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 6)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(vbox)

		# Preview area with overlaid check badge, pin & menu buttons
		_preview_frame = PanelContainer.new()
		_preview_frame.custom_minimum_size = Vector2(180, 240)
		_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_preview_frame.add_theme_stylebox_override("panel", _sb_preview_frame)
		vbox.add_child(_preview_frame)

		_thumb_rect = TextureRect.new()
		_thumb_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_thumb_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_thumb_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_thumb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_thumb_tex = manager.request_card_preview(folder_path, note_title, self, defer_preview_process)
		_thumb_rect.texture = _thumb_tex
		_preview_frame.add_child(_thumb_rect)

		var overlay_bar := HBoxContainer.new()
		overlay_bar.alignment = BoxContainer.ALIGNMENT_END
		overlay_bar.add_theme_constant_override("separation", 3)
		overlay_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_preview_frame.add_child(overlay_bar)

		_check_badge = PanelContainer.new()
		_check_badge.visible = false
		_check_badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		_check_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_check_badge.add_theme_stylebox_override("panel", _sb_check_badge)
		var cb_lbl := Label.new()
		cb_lbl.text = "✓"
		cb_lbl.add_theme_font_size_override("font_size", 12)
		cb_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_check_badge.add_child(cb_lbl)
		overlay_bar.add_child(_check_badge)

		var ov_spacer := Control.new()
		ov_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ov_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay_bar.add_child(ov_spacer)

		var b_pin := Button.new()
		UiIcons.apply_button_icon(b_pin, "pin", 15.0)
		b_pin.focus_mode = Control.FOCUS_NONE
		b_pin.custom_minimum_size = Vector2(26, 26)
		b_pin.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		b_pin.tooltip_text = "Unpin note" if _pinned else "Pin note to top of folder"
		b_pin.modulate = Color(1.0, 0.85, 0.25, 1.0) if _pinned else Color(0.5, 0.5, 0.55, 0.55)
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
		if _pinned:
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

		_lbl_sub = Label.new()
		_lbl_sub.text = ("Open - " + _mod_str) if _is_active else _mod_str
		_lbl_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl_sub.modulate = Color(0.55, 0.80, 1.0, 0.95) if _is_active else Color(1, 1, 1, 0.5)
		_lbl_sub.add_theme_font_size_override("font_size", 11)
		_lbl_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(_lbl_sub)

	func _apply_card_style() -> void:
		if _is_selected:
			add_theme_stylebox_override("panel", _sb_selected)
		elif _is_active and _pinned:
			add_theme_stylebox_override("panel", _sb_active_pinned)
		elif _pinned:
			add_theme_stylebox_override("panel", _sb_pinned)
		elif _is_active:
			add_theme_stylebox_override("panel", _sb_active)
		else:
			add_theme_stylebox_override("panel", _sb_normal)

	func apply_card_width(card_w: float) -> void:
		var cw := maxf(120.0, card_w)
		var fw := maxf(96.0, cw - 20.0)
		var fh := roundf(fw * 1.25)
		custom_minimum_size = Vector2(cw, fh + 52.0)
		if _preview_frame != null:
			_preview_frame.custom_minimum_size = Vector2(fw, fh)

	func set_preview_texture(tex: Texture2D) -> void:
		_thumb_tex = tex
		if _thumb_rect != null:
			_thumb_rect.texture = tex

	func set_selected(sel: bool) -> void:
		if _is_selected == sel:
			return
		_is_selected = sel
		if _check_badge != null:
			_check_badge.visible = sel
		_apply_card_style()

	func set_active(active: bool) -> void:
		if _is_active == active:
			return
		_is_active = active
		_apply_card_style()
		if _lbl_sub != null:
			_lbl_sub.text = ("Open - " + _mod_str) if active else _mod_str
			_lbl_sub.modulate = Color(0.55, 0.80, 1.0, 0.95) if active else Color(1, 1, 1, 0.5)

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
