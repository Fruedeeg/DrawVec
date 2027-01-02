class_name NotesManager
extends Control

signal note_opened(notebook: String, note_title: String)
signal new_note_created(notebook: String, note_title: String)
signal note_deleted(notebook: String, note_title: String)
signal note_renamed(notebook: String, old_title: String, new_title: String)
signal pdf_note_imported(notebook: String, note_title: String, pdf_path: String)
signal note_moved(old_folder: String, old_title: String, new_folder: String, new_title: String)
signal folder_moved(old_folder_path: String, new_folder_path: String)
signal folder_colors_changed
signal folder_deleted(folder_path: String)
signal local_files_changed()
signal note_write_failed(note_path: String)
signal sync_requested()
signal backup_requested()
signal beside_requested(folder: String, title: String)
const Sure := preload("res://sure.gd")

signal versions_requested(folder: String, title: String)
const Versions := preload("res://note_versions.gd")
signal export_requested(folders: Array, note_keys: Array)
signal zip_import_requested(path: String, parent_folder: String, title: String)

const Tuning := preload("res://tuning.gd")
const FileBox := preload("res://file_box.gd")
const UiThemes := preload("res://ui_themes.gd")
const PreviewInk := preload("res://preview_ink.gd")
const PictureLook := preload("res://picture_look.gd")
static var PageTurn: GDScript:              # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://page_turn.gd")
const PdfLook := preload("res://pdf_look.gd")
const PdfTwins := preload("res://pdf_twins.gd")
const PREVIEW_VER := "2"               # part of the folder name: older pictures are made again
const PREVIEW_W := 360
const PREVIEW_H := 480
const DEFAULT_FOLDER := "General"
const SORT_CREATED := "created"
const SORT_LAST_OPENED := "last_opened"
const SORT_MODIFIED := "modified"
const SORT_NAME := "name"
const SORT_MODES := [SORT_CREATED, SORT_LAST_OPENED, SORT_MODIFIED, SORT_NAME]
const Motion := preload("res://motion.gd")
const TouchScroll := preload("res://touch_scroll.gd")
const WorkspaceAssist := preload("res://workspace_assist.gd")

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
var _rendered_sig := PackedStringArray()
var can_close_to_canvas: bool = true
var _btn_close_manager: Button
var _btn_sync_manager: Button
var sync_badge_enabled: bool = false
var synced_folder_path: String = ""

# Multi-select & bulk actions state
var _multi_select_mode: bool = false
var _selected_notes: Dictionary = {}        # note key ("folder/title") -> true
var _selected_folders: Dictionary = {}      # full_folder_path -> true
var _displayed_subfolders: Array[String] = []
var _displayed_note_keys: Array[String] = []
var _last_selected_note_key: String = ""
var _card_by_key: Dictionary = {}           # note key -> _NoteCard
var _folder_card_by_path: Dictionary = {}   # folder_path -> _FolderCard
var _folder_row_by_path: Dictionary = {}    # folder_path -> _FolderRow

# UI Node References
var modal_backdrop: ColorRect
var modal_card: PanelContainer
var btn_select_mode: Button
var bulk_action_bar: PanelContainer
var lbl_bulk_count: Label
var btn_bulk_all: Button
var btn_bulk_copy: Button
var btn_bulk_duplicate: Button
var btn_bulk_export: Button
var btn_bulk_move: Button
var btn_bulk_delete: Button
var bulk_move_menu: PopupMenu
var folder_tree_box: VBoxContainer
var root_drop_zone: Control
var notes_scroll: ScrollContainer
var notes_grid: GridContainer
var _modal_card_style: StyleBoxFlat
var _left_panel_style: StyleBoxFlat
var _right_panel_style: StyleBoxFlat
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _header_title_lbl: Label
var _theme_accent_bar: TextureRect
var _theme_charm_box: HBoxContainer
var _forest_moss_bg: TextureRect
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
const PopupSheet := preload("res://popup_sheet.gd")
var open_sheet: PanelContainer

# Unified Mouse/Touch Drag-and-Drop State
var _folder_rows: Array = []
var _folder_cards: Array = []
var _drag_candidate: Dictionary = {}
var _drag_active := false
var _drag_hold_ready := false
var _drag_scrolling := false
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
var _np_importer_script = null


func _get_np_importer_script():
	if _np_importer_script == null:
		_np_importer_script = load("res://np_importer.gd")
	return _np_importer_script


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
		var cmd: bool = event.ctrl_pressed or event.meta_pressed
		if cmd and event.keycode == KEY_F:
			_search_edit.grab_focus()
			_search_edit.select_all()
			get_viewport().set_input_as_handled()
		elif cmd and event.keycode == KEY_N:
			_create_note_now()
			get_viewport().set_input_as_handled()
		elif cmd and event.keycode == KEY_A:
			_toggle_multi_select_mode(true)
			_on_bulk_select_all_pressed()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_DELETE, KEY_BACKSPACE] and not (_selected_notes.is_empty() and _selected_folders.is_empty()):
			_on_bulk_delete_pressed()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and _search != "":
			_reset_search_field()
			refresh_dialog(false, false)
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE and on_escape.is_valid() and on_escape.call():
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_ESCAPE:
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
	var start := roundi(Tuning.nb_start)
	var here := sanitize_folder_path(current_notebook)
	if start == 1 and here != "" and DirAccess.dir_exists_absolute(get_folder_dir(here)):
		chosen = here
	_view = {1: "", 2: VIEW_ALL, 3: VIEW_RECENT}.get(start, _view)
	_smart_box.visible = Tuning.nb_side > 0.5
	_manager_opened_once = true
	_set_selected_folder(chosen, true)
	_clear_multi_selection(true)
	if _btn_close_manager != null:
		_btn_close_manager.visible = can_close_to_canvas
	visible = true
	if _search != "":
		_reset_search_field()
	_update_responsive_layout()
	refresh_dialog(true)
	Motion.fade_in(self, Motion.NORMAL)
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
	if _search_edit != null:
		_search_edit.release_focus()
	for m in _all_menus:
		m.hide()
	_update_preview_process_state()


func set_current_active(nb_name: String, note_title: String) -> void:
	current_notebook = sanitize_folder_path(nb_name)
	current_note = sanitize_name(note_title)
	if visible:
		for c in _card_by_key.values():
			if is_instance_valid(c):
				c.set_active(c.folder_path == current_notebook and c.note_title == current_note)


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
	return notebooks_root + "/.previews" + PREVIEW_VER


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


## A stored number, or the default where the file has something else, such as the null that
## JSON makes out of an invalid number.
static func num(v: Variant, def: float) -> float:
	return float(v) if (v is float or v is int) and is_finite(v) else def


# A view with a hole in it is as good as none.
static func _whole_view(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	for k in ["x", "y", "z"]:
		if v.has(k) and is_nan(num(v[k], NAN)):
			return {}
	return v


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
	return _whole_view(v).duplicate()


func get_note_view(folder: String, title: String) -> Dictionary:
	_load_meta()
	var key := _note_key(folder, title)
	var notes_dict: Dictionary = _meta["notes"]
	if not notes_dict.has(key):
		return {}
	var v = (notes_dict[key] as Dictionary).get("view", null)
	return _whole_view(v)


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
	var parsed := read_kept(p)
	if parsed.is_empty():
		return
	var sm := str(parsed.get("sort_mode", SORT_CREATED))
	_meta["sort_mode"] = sm if sm in SORT_MODES else SORT_CREATED
	if parsed.has("collapsed_folders") and typeof(parsed["collapsed_folders"]) == TYPE_DICTIONARY:
		_meta["collapsed_folders"] = (parsed["collapsed_folders"] as Dictionary).duplicate()
	if parsed.get("folder_colors") is Dictionary:
		_meta["folder_colors"] = (parsed["folder_colors"] as Dictionary).duplicate(true)
	for k in ["layout", "sidebar_hidden", "sort_reverse"]:
		if parsed.has(k):
			_meta[k] = parsed[k]
	if parsed.get("moved") is Dictionary:
		_meta["moved"] = (parsed["moved"] as Dictionary).duplicate()
	if parsed.has("last_folder"):
		_meta["last_folder"] = sanitize_folder_path(str(parsed.get("last_folder", "")))
	if parsed.has("notes") and typeof(parsed["notes"]) == TYPE_DICTIONARY:
		_meta["notes"] = (parsed["notes"] as Dictionary).duplicate(true)


var _meta_write_mutex := Mutex.new()
var _meta_write_tasks: Array[int] = []
var _meta_write_no: Array[int] = [0]     # counts the writes, shared with the ones still on their way


func _save_meta(sync_now: bool = false) -> void:
	ensure_notebooks_structure()
	var mpath := _meta_path()
	var mjson := JSON.stringify(_meta)
	_meta_write_no[0] += 1
	if sync_now:
		_meta_write_mutex.lock()
		NotesManager.atomic_write_text(mpath, mjson)
		_meta_write_mutex.unlock()
		return
	var no: int = _meta_write_no[0]
	var newest := _meta_write_no
	var mtx := _meta_write_mutex
	# Finished ones have to be collected, or they stay in memory and bring the app down when it quits.
	for i in range(_meta_write_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_meta_write_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_meta_write_tasks[i])
			_meta_write_tasks.remove_at(i)
	_meta_write_tasks.append(WorkerThreadPool.add_task(func():
		mtx.lock()
		if newest[0] == no:               # otherwise something newer was or will be written
			NotesManager.atomic_write_text(mpath, mjson)
		mtx.unlock()
	))


func _wait_meta_writes() -> void:
	for tid in _meta_write_tasks:
		WorkerThreadPool.wait_for_task_completion(tid)
	_meta_write_tasks.clear()


func reload_meta_from_disk() -> void:
	_wait_meta_writes()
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
	if _all_notes_valid:
		for n in _all_notes_cache:
			if n["folder"] == folder and n["title"] == title:
				n["last_opened_at"] = entry["last_opened_at"]
				if get_sort_mode() == SORT_LAST_OPENED:
					n["shown_at"] = entry["last_opened_at"]
				break
	if visible:
		refresh_dialog(false, false)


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
	if _all_notes_valid:
		for n in _all_notes_cache:
			if n["folder"] == folder and n["title"] == title:
				n["pinned"] = next_pinned
				break
	refresh_dialog(false, false)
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
	if _all_notes_valid:
		for n in _all_notes_cache:
			if n["folder"] == folder and n["title"] == title:
				n["pinned"] = pinned
				break
	refresh_dialog(false, false)


func get_sort_mode() -> String:
	_load_meta()
	return str(_meta.get("sort_mode", SORT_CREATED))


func set_sort_mode(mode: String) -> void:
	_load_meta()
	_meta["sort_mode"] = mode if mode in SORT_MODES else SORT_CREATED
	_save_meta()
	refresh_dialog(false, false)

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


# ---------------------------------------------------------------- Folder colors

const FOLDER_COLORS := ["", "#ef4444", "#f97316", "#f59e0b", "#84cc16", "#22c55e", "#14b8a6",
	"#38bdf8", "#3b82f6", "#6366f1", "#a855f7", "#ec4899", "#a16207", "#94a3b8"]


func _folder_colors() -> Dictionary:
	_load_meta()
	if not _meta.has("folder_colors"):
		_meta["folder_colors"] = {}
	return _meta["folder_colors"]


## The color given to exactly this folder, or "".
func get_own_folder_color(path: String) -> String:
	var e: Variant = _folder_colors().get(path, null)
	return str(e.get("c", "")) if e is Dictionary else ""


## The color a folder is shown in: its own, or that of the nearest folder around it.
func get_folder_color(path: String) -> String:
	var fc := _folder_colors()
	if fc.is_empty():
		return ""
	var p := path
	while p != "":
		var c := get_own_folder_color(p)
		if c != "":
			return c
		p = p.get_base_dir()
	return ""


func set_folder_colors(paths: Array, hex: String) -> void:
	var fc := _folder_colors()
	for p: String in paths:
		# "No color" is remembered too, so that syncing does not bring the old color back.
		fc[p] = {"c": hex, "t": Time.get_unix_time_from_system()}
	_save_meta()
	for r in _folder_rows:
		if is_instance_valid(r):
			r.refresh_color()
	for c in _folder_cards:
		if is_instance_valid(c):
			c.refresh_color()
	for c in _card_by_key.values():
		if is_instance_valid(c):
			c.refresh_color()
	_title_glyph.set_color(get_folder_color(selected_manager_notebook))
	folder_colors_changed.emit()
	local_files_changed.emit()


func _move_folder_colors(old_prefix: String, new_prefix: String, copy := false) -> void:
	var fc := _folder_colors()
	for k: String in fc.keys():
		if k == old_prefix or k.begins_with(old_prefix + "/"):
			fc[new_prefix + k.substr(old_prefix.length())] = {"c": fc[k].get("c", ""), "t": Time.get_unix_time_from_system()}
			if not copy:
				fc[k] = {"c": "", "t": Time.get_unix_time_from_system()}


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


func get_notes_in_notebook(nb_name: String, save_if_dirty: bool = true) -> Array[Dictionary]:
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
	var sort_mode := get_sort_mode()

	for f in dir.get_files():
		if f.begins_with(".") or not f.ends_with(".json"):
			continue
		var full_file := "%s/%s" % [path, f]
		var title := f.trim_suffix(".json")
		var key := "%s/%s" % [clean_folder, sanitize_name(title)]
		var modified_at := float(FileAccess.get_modified_time(full_file))
		if not notes_dict.has(key):
			var ts := modified_at if modified_at > 0.0 else Time.get_unix_time_from_system()
			notes_dict[key] = {
				"created_at": ts,
				"last_opened_at": ts,
				"pinned": false
			}
			meta_dirty = true
		var entry: Dictionary = notes_dict[key]
		var created_at := float(entry.get("created_at", 0.0))
		var last_opened_at := float(entry.get("last_opened_at", created_at))
		var pinned := bool(entry.get("pinned", false))
		res.append({
			"title": title,
			"folder": clean_folder,
			"filename": f,
			"path": full_file,
			"shown_at": last_opened_at if sort_mode == SORT_LAST_OPENED else (created_at if sort_mode == SORT_CREATED else modified_at),
			"created_at": created_at,
			"last_opened_at": last_opened_at,
			"modified_at": modified_at,
			"pinned": pinned
		})

	if meta_dirty and save_if_dirty:
		_save_meta()

	_sort_notes(res, sort_mode, true)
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
		if not wf.store_buffer(buf):
			break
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
		if packer.write_file(bytes) != OK or packer.close_file() != OK:
			packer.close()
			DirAccess.remove_absolute(tmp_zip)
			return {"ok": false, "files": packed_count, "bytes": 0, "path": dest_zip_path, "error": "Failed to add file to zip: %s" % rel_f}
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


## What a text holds, without the engine complaining when it is damaged. Null then.
static func read_json(data: PackedByteArray) -> Variant:
	var j := JSON.new()
	return j.data if not data.is_empty() and j.parse(data.get_string_from_utf8()) == OK else null


## A file with settings. The last state that could be read is kept, and comes back should the file ever be damaged.
static func read_kept(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var kept := "user://.note_backups/%s.kept.json" % ProjectSettings.globalize_path(path).md5_text()
	var d: Variant = read_json(FileAccess.get_file_as_bytes(path))
	if d is Dictionary:
		if not FileAccess.file_exists(kept) or FileAccess.get_md5(kept) != FileAccess.get_md5(path):
			atomic_write_bytes(kept, FileAccess.get_file_as_bytes(path))
		return d
	set_aside(path)
	d = read_json(FileAccess.get_file_as_bytes(kept)) if FileAccess.file_exists(kept) else null
	push_warning("Damaged: %s. %s" % [path, "Its last good state is used." if d is Dictionary else "There is no earlier state."])
	return d if d is Dictionary else {}


static func is_note(d: Variant) -> bool:
	return d is Dictionary and (d.get("items") is Array or not (d as Dictionary).has("items") and (d as Dictionary).has("title"))


## Settings of a note that are not what they should be go, so that the usual ones apply.
static func fit_header(note: Dictionary) -> void:
	_fit(note, _json_header_plain({}))
	if note.has("pdf_look"):
		if not (note["pdf_look"] is Dictionary):
			note.erase("pdf_look")
		else:
			_fit(note["pdf_look"], {"top": 0.0, "color": "", "pattern": 0, "lines": "", "spacing": 0.0, "thick": 0.0, "room": true, "laid": []})
			var laid_raw: Variant = note["pdf_look"].get("laid", [])
			if not (laid_raw is Array) or (laid_raw as Array).any(func(v: Variant) -> bool: return not (v is float or v is int)):
				note["pdf_look"].erase("laid")
	if note.has("layers"):
		if not (note["layers"] is Array):
			note.erase("layers")
		else:
			note["layers"] = (note["layers"] as Array).filter(func(l: Variant) -> bool: return l is Dictionary and l.get("id") is String)
			for l: Dictionary in note["layers"]:
				_fit(l, {"name": "", "visible": true, "locked": false, "opacity": 1.0, "blend_mode": 0, "clip_below": false})


static func _fit(note: Dictionary, usual: Dictionary) -> void:
	for k: String in usual:
		if not note.has(k):
			continue
		var v: Variant = note[k]
		var u: Variant = usual[k]
		var fits := typeof(v) == typeof(u) or v is float and u is int or v is int and u is float
		if fits and k.ends_with("_color"):
			fits = Color.html_is_valid(v)
		if not fits:
			note.erase(k)


## Items that lack what every item has. Returns how many there were.
static func drop_broken_items(note: Dictionary) -> int:
	var all_v: Variant = note.get("items", [])
	var all: Array = all_v if all_v is Array else []
	var good := all.filter(func(it: Variant) -> bool:
		if not (it is Dictionary and it.get("d") is Dictionary):
			return false
		var d: Dictionary = it["d"]
		for k: String in d.keys():
			if d[k] == null:
				d.erase(k)                # an invalid number: the usual value takes its place
		match it.get("t"):
			"s":
				var pts_v: Variant = d.get("pts")
				return pts_v is Array and d.get("color") is String and Color.html_is_valid(d["color"])
			"i":
				for k: String in ["x", "y", "w", "h"]:
					var v: Variant = d.get(k)
					if not (v is float or v is int):
						return false
				return d.get("rel_path", "") is String and (not d.has("png") or d["png"] is String)
			"t":
				return true
		return false
	)
	if good.size() < all.size():
		note["items"] = good
	return all.size() - good.size()


## Keeps a copy of a file that can't be read, in case somebody wants to have a look at it.
static func set_aside(note_path: String) -> void:
	var dir := "user://.damaged"
	DirAccess.make_dir_recursive_absolute(dir)
	DirAccess.copy_absolute(note_path, "%s/%s_%d.json" % [dir, note_path.get_file().get_basename().left(60), int(Time.get_unix_time_from_system())])


## The newest state of a damaged note that can still be read, also written back to its file:
## {"note", "when"}. Empty if there is none.
static func rescue(note_path: String) -> Dictionary:
	set_aside(note_path)
	var tries: Array = []
	var bak := get_note_backup_path(note_path)
	if FileAccess.file_exists(bak):
		tries.append({"file": bak, "time": int(FileAccess.get_modified_time(bak))})
	for v: Dictionary in Versions.of(note_path):
		tries.append(v)
	tries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] > b["time"])
	for t: Dictionary in tries:
		var file: String = t["file"]
		var data := FileAccess.get_file_as_bytes(file) if file == bak else Versions.fitting(file, note_path)
		var note: Variant = read_json(data)
		if is_note(note):
			push_warning("Recovered note '%s' from %s" % [note_path, file])
			atomic_write_bytes(note_path, data)
			var ago := maxi(0, int(Time.get_unix_time_from_system()) - int(t["time"]))
			return {"note": note, "when": "a moment ago" if ago < 90 else ("%d minutes ago" % (ago / 60) if ago < 5400 else ("%d hours ago" % (ago / 3600) if ago < 129600 else "%d days ago" % roundi(ago / 86400.0)))}
	return {}


## Whether there is anything on the page a file holds. Notes are written with their items at the end,
## so for an empty one a look at the last bytes is enough. True if in doubt.
static func has_items(note_path: String) -> bool:
	var f := FileAccess.open(note_path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	if n == 0:
		return false
	f.seek(maxi(0, n - 32))
	if f.get_buffer(32).get_string_from_ascii().strip_edges().ends_with("\"items\":[]}"):
		return false
	f.seek(0)
	var d: Variant = JSON.parse_string(f.get_as_text())
	return not (d is Dictionary and d.get("items", []) is Array and (d.get("items", []) as Array).is_empty())


static func get_note_backup_path(note_path: String) -> String:
	var gp := ProjectSettings.globalize_path(note_path)
	return "user://.note_backups/%s.bak.json" % gp.md5_text()


static func _remove_note_backups(note_p: String) -> void:
	var bak := get_note_backup_path(note_p)
	if FileAccess.file_exists(bak):
		DirAccess.remove_absolute(bak)
	var kept := "user://.note_backups/%s.kept.json" % ProjectSettings.globalize_path(note_p).md5_text()
	if FileAccess.file_exists(kept):
		DirAccess.remove_absolute(kept)


static func atomic_write_text(path: String, content: String, backup_path: String = "") -> bool:
	return atomic_write_bytes(path, content.to_utf8_buffer(), backup_path)


static func atomic_write_bytes(path: String, bytes: PackedByteArray, backup_path: String = "") -> bool:
	var dir_p := path.get_base_dir()
	if not dir_p.is_empty() and not DirAccess.dir_exists_absolute(dir_p):
		DirAccess.make_dir_recursive_absolute(dir_p)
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
		Versions.keep(path)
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
		_purge_trash_bucket(tr + "/" + str(entries[i]))


# Along with what was kept about them elsewhere, unless there is a new note of that name by now.
func _purge_trash_bucket(bucket_dir: String) -> void:
	var origin := FileAccess.get_file_as_string(bucket_dir + "/origin.txt").strip_edges() if FileAccess.file_exists(bucket_dir + "/origin.txt") else ""
	if origin != "":
		var was := "%s/%s" % [notebooks_root, origin]
		if origin.ends_with(".json"):
			_forget_note(was)
		else:
			_forget_notes_in(bucket_dir + "/" + origin.get_file(), was)
	_remove_dir_recursive(bucket_dir)


func _forget_note(was: String) -> void:
	if FileAccess.file_exists(was):
		return
	Versions.forget(was)
	Handwriting.forget(was)
	_remove_note_backups(was)


func _forget_notes_in(dir: String, was: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".json"):
			_forget_note(was + "/" + f)
	for sub in d.get_directories():
		_forget_notes_in(dir + "/" + sub, was + "/" + sub)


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
	var of := FileAccess.open(bucket + "/origin.txt", FileAccess.WRITE)
	if of != null:
		of.store_string(abs_path.trim_prefix(notebooks_root + "/"))
		of.close()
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
		_prune_trash(int(Tuning.trash_keep))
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
					var doc_id := str(idict.get("pdf_doc", ""))
					if doc_id.begins_with(old_assets_rel + "/"):
						idict["pdf_doc"] = new_assets_rel + "/" + doc_id.substr(old_assets_rel.length() + 1)
		if d.has("images") and typeof(d["images"]) == TYPE_ARRAY:
			for idict in d["images"]:
				if typeof(idict) == TYPE_DICTIONARY:
					var rp := str(idict.get("rel_path", ""))
					if rp.begins_with(old_assets_rel + "/"):
						idict["rel_path"] = new_assets_rel + "/" + rp.substr(old_assets_rel.length() + 1)
					var doc_id := str(idict.get("pdf_doc", ""))
					if doc_id.begins_with(old_assets_rel + "/"):
						idict["pdf_doc"] = new_assets_rel + "/" + doc_id.substr(old_assets_rel.length() + 1)

	NotesManager.atomic_write_text(json_path, JSON.stringify(d), NotesManager.get_note_backup_path(json_path))


func _migrate_folder_meta_and_previews(old_prefix: String, new_prefix: String) -> void:
	_load_meta()
	preload("res://study_log.gd").moved(old_prefix, new_prefix)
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
			_relocate_preview(old_note_p, new_note_p, false)
	for nk in moved_notes.keys():
		notes_dict[nk] = moved_notes[nk]

	var old_abs_slash := get_folder_dir(old_prefix) + "/"
	var new_abs_slash := get_folder_dir(new_prefix) + "/"
	for pk in _preview_cache.keys():
		var pks := str(pk)
		if pks.begins_with(old_abs_slash):
			var rest_p := pks.substr(old_abs_slash.length())
			_relocate_preview(pks, new_abs_slash + rest_p, false)
	for d in [_text_index, _text_index_times, _practice, _practice_times, _links, _hits]:
		for pk in d.keys():
			var pks := str(pk)
			if pks.begins_with(old_abs_slash):
				d[new_abs_slash + pks.substr(old_abs_slash.length())] = d[pk]
				d.erase(pk)
	Handwriting._save_done()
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

	_move_folder_colors(old_prefix, new_prefix)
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
		if get_own_folder_color(clean_path) != "":
			# Left over from a deleted folder of the same name.
			_folder_colors()[clean_path] = {"c": "", "t": Time.get_unix_time_from_system()}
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
			_forget_dark_preview(note_p)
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
			# A folder of that name may have been left behind by a sync: then the files go into it.
			if not _move_dir(old_assets, new_assets) and _copy_dir_recursive(old_assets, new_assets):
				_remove_dir_recursive(old_assets)
			var old_rel := title_clean.validate_filename() + "_assets"
			var new_rel := final_title.validate_filename() + "_assets"
			if old_rel != new_rel:
				_rewrite_note_json_metadata(dst_p, dst_clean, title_clean, final_title)
				rewrote_json = true

		var old_key := _note_key(src_clean, title_clean)
		var new_key := _note_key(dst_clean, final_title)
		_remember_move(old_key, new_key, false)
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
	_move_folder_colors(src_clean, new_clean, true)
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
		show_status_message("Can't paste into itself", true)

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


# ---- Links between notes

const NoteLinks := preload("res://note_links.gd")


# Links keep the name a note had. Where it went is remembered, so that they still lead there.
func _remember_move(old_key: String, new_key: String, save: bool = true) -> void:
	if not _meta.get("moved") is Dictionary:
		_meta["moved"] = {}
	var moved: Dictionary = _meta["moved"]
	moved.erase(new_key)
	moved[old_key] = new_key
	while moved.size() > 2000:
		moved.erase(moved.keys()[0])
	if save:
		_save_meta()


## Where the note of a link is now: [folder, title], or empty if it can't be found.
func find_linked(folder: String, title: String) -> Array:
	_load_meta()
	var key := _note_key(folder, title)
	var moved: Dictionary = _meta["moved"] if _meta.get("moved") is Dictionary else {}
	for _i in 50:
		if FileAccess.file_exists(get_note_path(key.get_base_dir(), key.get_file())):
			return [key.get_base_dir(), key.get_file()]
		if not moved.has(key):
			break
		key = str(moved[key])
	# Renamed on another device, or its folder was: the only one with this name will be it.
	var same := get_all_notes().filter(func(n: Dictionary) -> bool: return str(n["title"]) == key.get_file() or str(n["title"]) == title)
	return [same[0]["folder"], same[0]["title"]] if same.size() == 1 else []


var _links: Dictionary = {}              # note path -> the notes it links to, as folder/title


## The notes with a link to this one, as folder/title. As far as they were looked at, see _find_practice.
func linked_from(folder: String, title: String) -> Array:
	var me := _note_key(folder, title)
	var out: Array = []
	for n in get_all_notes():
		for k: String in _links.get(n["path"], []):
			var to := find_linked(k.get_base_dir(), k.get_file()) if k != me else [folder, title]
			if to == [folder, title] and _note_key(n["folder"], n["title"]) != me:
				out.append(_note_key(n["folder"], n["title"]))
				break
	return out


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

		_remember_move(old_key, new_key, false)
		_save_meta()
		_relocate_preview(old_p, new_p)
		if rewrote_json:
			_invalidate_note_cache(new_p)

		if current_notebook == clean_folder and current_note == old_clean:
			current_note = new_clean
		_update_clipboard_for_note_move(clean_folder, old_clean, clean_folder, new_clean)
		if _all_notes_valid:
			var updated_cache := false
			for n in _all_notes_cache:
				if n["folder"] == clean_folder and n["title"] == old_clean:
					n["title"] = new_clean
					n["filename"] = new_clean + ".json"
					n["path"] = new_p
					if rewrote_json:
						n["modified_at"] = float(FileAccess.get_modified_time(new_p))
					updated_cache = true
					break
			if not updated_cache:
				_all_notes_valid = false
		note_renamed.emit(clean_folder, old_clean, new_clean)
		local_files_changed.emit()
		refresh_dialog(false, false)
		return new_clean
	refresh_dialog(false, false)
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


func _track_preview_task(tid: int) -> void:
	_reap_completed_preview_tasks()
	_preview_task_ids.append(tid)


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


const Jobs := preload("res://jobs.gd")


# Runs job(0..n-1) on the calling thread while idle pool threads help out. Unlike waiting
# on a group task this can never deadlock when called from a pool thread itself: the
# caller only ever waits for chunks another thread is already working on.
static func _run_chunks_with_helpers(n: int, job: Callable) -> void:
	var st := {"next": 0, "done": 0}
	var mtx := Mutex.new()
	var sem := Semaphore.new()
	var work := func():
		while true:
			mtx.lock()
			var i: int = st["next"]
			st["next"] = i + 1
			mtx.unlock()
			if i >= n:
				return
			job.call(i)
			mtx.lock()
			st["done"] = int(st["done"]) + 1
			var fin: bool = st["done"] == n
			mtx.unlock()
			if fin:
				sem.post()
	if n <= 0:
		return
	var cores := OS.get_processor_count()
	var helpers := mini(clampi(cores - 2, 1 if cores >= 2 else 0, 3), n - 1) if n >= 3 else 0
	for _h in helpers:
		Jobs.run(work)
	work.call()
	sem.wait()


# DVBIN2 caches lacked groups, closed curves and grid dimensions, so they are ignored
# and the note is read from its JSON instead.
const NOTE_CACHE_MAGIC := "DVBIN4"
const JSON_ITEMS_PER_CHUNK := 256


# Serializes a snapshot to the note's JSON. Items are converted and stringified in
# chunks across worker threads, so big notes neither take one long single-threaded
# pass nor hold the whole note as temporary dictionaries at once.
static func snapshot_to_json_bytes(snap: Dictionary) -> PackedByteArray:
	var items_in: Array = snap.get("items", [])
	var n_items := items_in.size()
	var nchunks := ceili(float(n_items) / float(JSON_ITEMS_PER_CHUNK))
	var parts: Array = []
	parts.resize(nchunks)
	var job := func(ci: int):
		var strs := PackedStringArray()
		for i in range(ci * JSON_ITEMS_PER_CHUNK, mini(n_items, (ci + 1) * JSON_ITEMS_PER_CHUNK)):
			var entry: Dictionary = items_in[i]
			var t: String = entry.get("t", "")
			strs.append(JSON.stringify({"t": t, "d": Stroke.fast_dict_to_json_dict(entry["d"]) if t == "s" else entry["d"]}))
		parts[ci] = ",".join(strs).to_utf8_buffer()
	_run_chunks_with_helpers(nchunks, job)
	var head := JSON.stringify(_json_header_from_fast_snapshot(snap))
	var out := (head.substr(0, head.length() - 1) + ",\"items\":[").to_utf8_buffer()
	var comma := ",".to_utf8_buffer()
	for ci in nchunks:
		if ci > 0:
			out.append_array(comma)
		out.append_array(parts[ci])
		parts[ci] = null
	out.append_array("]}".to_utf8_buffer())
	return out


static func _json_header_from_fast_snapshot(snap: Dictionary) -> Dictionary:
	var head := _json_header_plain(snap)
	if not (snap.get("textures", {}) as Dictionary).is_empty():
		head["textures"] = snap["textures"]
	if snap.has("ink_words"):
		head["ink_words"] = snap["ink_words"]
	if snap.has("links"):
		head["_links"] = snap["links"]
	if snap.has("practice"):
		head["_practice"] = snap["practice"]   # the keys are sorted, so this one is at the very start
	return head


static func _json_header_plain(snap: Dictionary) -> Dictionary:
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
		"grid_type": int(snap.get("grid_type", 0)),
		"grid_spacing": float(snap.get("grid_spacing", 32.0)),
		"grid_opacity": gcol.a,
		"grid_color": gcol.to_html(true),
		"grid_line_scale": float(snap.get("grid_line_scale", 1.0)),
		"paper_color": pcol.to_html(false),
		"pdf_dual_page": bool(snap.get("pdf_dual_page", false)),
		"pdf_cover_alone": bool(snap.get("pdf_cover_alone", true)),
		"pdf_margin_left": float(snap.get("pdf_margin_left", 0.0)),
		"pdf_margin_right": float(snap.get("pdf_margin_right", 0.0)),
		"pdf_margin_bottom": float(snap.get("pdf_margin_bottom", 0.0)),
		"pdf_look": snap.get("pdf_look", {}),
		"pdf_locked": bool(snap.get("pdf_locked", false)),
		"images_locked": bool(snap.get("images_locked", false)),
		"pen_preset_size": float(snap.get("pen_preset_size", -1.0)),
		"custom_outline": snap.get("custom_outline", []),
		"layers": snap.get("layers", []),
		"active_layer_id": str(snap.get("active_layer_id", ""))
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
			var gid_s := str(fd.get("gid", ""))
			var ly_s := str(fd.get("ly", ""))
			var has_ex := (st != "") or is_da or (fa > 0.001) or (gid_s != "") or (ly_s != "") or fd.has("tn") or fd.has("lk")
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
				if gid_s != "":
					ex["gid"] = gid_s
				if ly_s != "":
					ex["ly"] = ly_s
				if fd.has("lk"):
					ex["lk"] = fd["lk"]
					ex["lp"] = fd["lp"]
					for lk in ["ls", "lx"]:
						if fd.has(lk):
							ex[lk] = fd[lk]
					ex["c2"] = fd["c2"]
				if fd.has("tn"):
					ex["tn"] = fd["tn"]
					ex["tk"] = fd["tk"]
					ex["c2"] = fd["c2"]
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
					for k in ["cc", "ccf", "gr", "gc", "grf", "gcf", "gls"]:
						if fd.has(k):
							ex[k] = fd[k]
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
		"magic": NOTE_CACHE_MAGIC,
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
		"pdf_margin_left": float(snap.get("pdf_margin_left", 0.0)),
		"pdf_margin_right": float(snap.get("pdf_margin_right", 0.0)),
		"pdf_margin_bottom": float(snap.get("pdf_margin_bottom", 0.0)),
		"pdf_look": snap.get("pdf_look", {}),
		"pdf_locked": bool(snap.get("pdf_locked", false)),
		"images_locked": bool(snap.get("images_locked", false)),
		"pen_preset_size": float(snap.get("pen_preset_size", -1.0)),
		"custom_outline": snap.get("custom_outline", []),
		"layers": snap.get("layers", []),
		"active_layer_id": str(snap.get("active_layer_id", "")),
		"ink_words": snap.get("ink_words", []),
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


static func write_note_files_from_snapshot(note_path: String, cache_path: String, snap: Dictionary) -> bool:
	if not atomic_write_bytes(note_path, snapshot_to_json_bytes(snap), get_note_backup_path(note_path)):
		push_error("Failed to atomically write note: %s" % note_path)
		return false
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
	return true


# Duration of the most recent background note write; autosave paces itself by it.
var last_note_write_msec := 0


func schedule_note_write_from_snapshot(note_path: String, snap: Dictionary, folder: String, title: String, quiet: bool = false) -> void:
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
		var t0 := Time.get_ticks_msec()
		var ok := NotesManager.write_note_files_from_snapshot(note_path, cache_path, snap)
		_write_mutex.lock()
		last_note_write_msec = Time.get_ticks_msec() - t0
		state["done"] = true
		_write_mutex.unlock()
		if not ok:
			call_deferred("emit_signal", "note_write_failed", note_path)
		call_deferred("_on_async_note_write_done", note_path, folder, title, quiet)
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
		_wait_meta_writes()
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


func _on_async_note_write_done(note_path: String, _folder: String, _title: String, quiet: bool = false) -> void:
	_reap_completed_write_tasks()
	if not quiet:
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
	set_process(visible and (busy or not _preview_job_queue.is_empty() or _needs_more_cards() or prompt_vis))


func _enqueue_preview_job(note_p: String, force_rerender: bool = false, defer_process_update: bool = false) -> void:
	if note_p.is_empty():
		return
	if not _previews_dir_ready:
		var pdir := _previews_dir()
		if not DirAccess.dir_exists_absolute(pdir):
			DirAccess.make_dir_recursive_absolute(pdir)
			var old := notebooks_root + "/.previews"
			if DirAccess.dir_exists_absolute(old):
				for f in DirAccess.get_files_at(old):
					DirAccess.remove_absolute(old.path_join(f))
				DirAccess.remove_absolute(old)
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

	# Long lists grow while they are scrolled, so a folder of any size opens at once.
	if visible and _needs_more_cards():
		for _bi in mini(FRAME_CARD_BATCH, _pending_card_infos.size()):
			_add_note_card(_pending_card_infos.pop_front())
		_on_grid_scrolled()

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
			var tex := _mipmapped(res_img as Image)
			if res["look"] is Array:
				tex.set_meta("dark", res["look"])
				tex.remove_meta("small")
			var was: Dictionary = _preview_cache.get(note_p, {})
			var entry := {
				"mtime": int(res.get("mtime", 0)),
				"tex": tex,
				"stale": false,
				"last_used": Time.get_ticks_msec()
			}
			var dark_got: Dictionary = res["dark"]
			if not dark_got.is_empty():
				var dark_img: Image = dark_got["img"]
				entry["dark"] = ImageTexture.create_from_image(dark_img) if dark_img != null else null
				entry["dark_stamp"] = dark_got["stamp"] if dark_got["at"] == entry["mtime"] else 0
			elif was.get("dark") != null:
				entry["dark"] = was["dark"]
			_preview_cache[note_p] = entry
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
		var dark_on := dark_pages
		var dark_p := _dark_preview_place(jpath)
		var look_p := _look_place(jpath)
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
			# The dark one comes along, so that nothing glares first.
			var dark_got := {}
			var dark_list: Variant = null
			if dark_on and out_img != null and not out_img.is_empty():
				dark_got = _read_dark_preview(dark_p)
				if dark_got.get("img") == null:
					dark_list = _look_of_preview(out_img, look_p)
			_preview_mutex.lock()
			_preview_results.append({
				"note_path": jpath,
				"mtime": note_mtime,
				"img": out_img,
				"dark": dark_got,
				"look": dark_list,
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


func _relocate_preview(old_note_p: String, new_note_p: String, relocate_study_log: bool = true) -> void:
	if old_note_p == new_note_p:
		return
	Versions.moved(old_note_p, new_note_p)
	if relocate_study_log:
		var StudyLog := preload("res://study_log.gd")
		StudyLog.moved(old_note_p.trim_prefix(notebooks_root + "/").get_basename(), new_note_p.trim_prefix(notebooks_root + "/").get_basename())
	_relocate_note_cache(old_note_p, new_note_p)
	Handwriting.moved(old_note_p, new_note_p, relocate_study_log)
	var old_bak := get_note_backup_path(old_note_p)
	var new_bak := get_note_backup_path(new_note_p)
	if FileAccess.file_exists(old_bak):
		if FileAccess.file_exists(new_bak):
			DirAccess.remove_absolute(new_bak)
		if DirAccess.rename_absolute(old_bak, new_bak) != OK:
			if DirAccess.copy_absolute(old_bak, new_bak) == OK:
				DirAccess.remove_absolute(old_bak)
	for d in [_text_index, _text_index_times, _practice, _practice_times, _links, _hits]:
		if d.has(old_note_p):
			d[new_note_p] = d[old_note_p]
			d.erase(old_note_p)
	if _preview_cache.has(old_note_p):
		var cached: Dictionary = (_preview_cache[old_note_p] as Dictionary).duplicate()
		_preview_cache.erase(old_note_p)
		if FileAccess.file_exists(new_note_p):
			cached["mtime"] = int(FileAccess.get_modified_time(new_note_p))
		_preview_cache[new_note_p] = cached
	var pdir := _previews_dir()
	_move_dark_preview(old_note_p, new_note_p)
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
	_forget_dark_preview(note_p)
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
				var ctex := _mipmapped(loaded)
				_preview_cache[note_p] = {"mtime": eff_mtime, "tex": ctex, "stale": false, "last_used": Time.get_ticks_msec()}
				_evict_preview_cache_if_needed()
				return ctex

	var img := _render_note_preview_image(note_p, PREVIEW_W, PREVIEW_H, view_ov)
	if not DirAccess.dir_exists_absolute(pdir):
		DirAccess.make_dir_recursive_absolute(pdir)
	img.save_png(ProjectSettings.globalize_path(disk_cache))

	var tex := _mipmapped(img)
	_preview_cache[note_p] = {"mtime": eff_mtime, "tex": tex, "stale": false, "last_used": Time.get_ticks_msec()}
	_evict_preview_cache_if_needed()
	return tex


# Cards are mostly smaller than the picture; without mipmaps thin lines would flicker and break.
func _mipmapped(img: Image) -> ImageTexture:
	return NoteImage.make_mipmapped_texture(img)


## Pictures of notes that no card shows right now.
func drop_hidden_previews() -> void:
	for k: String in _preview_cache.keys():
		if not (_preview_card_map.has(k) and is_instance_valid(_preview_card_map[k])):
			_preview_cache.erase(k)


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


# dark: how the pages of the note look in dark mode {"look", "stamp"}. Null: one of them has no dark twin.
func _render_note_preview_image(note_path: String, w: int, h: int, view_override: Dictionary = {}, files_at := "", dark := {}) -> Image:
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
			if typeof(raw_v) == TYPE_DICTIONARY and str((raw_v as Dictionary).get("magic", "")) == NOTE_CACHE_MAGIC:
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
	if not dark.is_empty() and paper.get_luminance() > 0.45:
		paper = InkCanvas.dark_adapt_color(paper)
	if not dark.is_empty() and dark["look"].get("tint") is String:
		# As in InkCanvas._page_tint()
		var lab := PdfLook.oklab(paper)
		var own: Dictionary = dark["look"].duplicate()
		own["tint"] = Color(maxf(0.01, lab.x), lab.y, lab.z)
		dark = {"look": own, "stamp": PdfTwins.stamp_of(own)}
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
					img.fill_rect(Rect2i(gx, gy, 1, 1), gcol)
		elif grid_type == 2: # LINED
			var lcol := paper.lerp(gcol, 0.45)
			for gy in range(g_step, h, g_step):
				img.fill_rect(Rect2i(0, gy, w, 1), lcol)
		elif grid_type == 3: # GRID
			var gline := paper.lerp(gcol, 0.4)
			for gy in range(0, h, g_step):
				if gy > 0:
					img.fill_rect(Rect2i(0, gy, w, 1), gline)
			for gx in range(0, w, g_step):
				if gx > 0:
					img.fill_rect(Rect2i(gx, 0, 1, h), gline)
		else:
			var soft := paper.lerp(gcol, 0.4)
			for e: Array in InkCanvas.Papers.lines(grid_type, Rect2(0, 0, w, h), float(g_step)):
				var g: PackedVector2Array = e[0]
				for i in range(0, g.size() - 1, 2):
					var n := maxi(1, ceili(maxf(absf(g[i + 1].x - g[i].x), absf(g[i + 1].y - g[i].y))))
					for k in n + 1:
						var q := Vector2i(g[i].lerp(g[i + 1], float(k) / n))
						if q.x >= 0 and q.y >= 0 and q.x < w and q.y < h:
							img.set_pixelv(q, soft)

	var base_dir := note_path.get_base_dir() if files_at == "" else files_at
	var img_dicts: Array[Dictionary] = []
	var hl_dicts: Array[Dictionary] = []
	var ink_dicts: Array[Dictionary] = []
	var txt_dicts: Array[Dictionary] = []

	var has_bounds := false
	var bbox := Rect2()
	var legacy_hl_bounds: Array[Rect2] = []
	var legacy_ink_bounds: Array[Rect2] = []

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

		for arr_i in range(2):
			var s_arr: Array = hl_dicts if arr_i == 0 else ink_dicts
			var bounds_out: Array[Rect2] = legacy_hl_bounds if arr_i == 0 else legacy_ink_bounds
			for sdata in s_arr:
				var pts: Array = sdata.get("pts", [])
				if pts.is_empty():
					bounds_out.append(Rect2())
					continue
				if pts.has(null):
					pts = pts.map(func(x: Variant) -> Variant: return 2.0 if x == null else x)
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
					bounds_out.append(sb)
				else:
					bounds_out.append(Rect2())

	for tdata in txt_dicts:
		var txt_s := str(tdata.get("text", ""))
		if txt_s.is_empty():
			continue
		var px := float(tdata.get("x", 0.0))
		var py := float(tdata.get("y", 0.0))
		var fsz := maxf(10.0, float(tdata.get("size", tdata.get("font_size", 22.0))))
		var lines := _wrapped(txt_s, tdata, fsz)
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
			v_origin = Vector2(num(vd.get("origin_x"), 0.0), num(vd.get("origin_y"), 0.0))
			v_zoom = num(vd.get("zoom"), 1.0)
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
			# Move in on what is written there and start near the top, instead of showing a wide
			# strip in the middle of an empty page.
			var seen := view_r.intersection(bbox) if has_bounds else Rect2()
			var vc := view_r.get_center()
			if seen.size.x > 1.0 and seen.size.y > 1.0:
				var pad := 0.05 * float(w)
				scale = clampf(minf((float(w) - pad * 2.0) / seen.size.x, (float(h) - pad * 2.0) / minf(seen.size.y, seen.size.x * 1.2)), scale, scale * 2.6)
				vc = Vector2(seen.get_center().x, seen.position.y + (float(h) * 0.5 - pad) / scale)
				if seen.size.x * scale > float(w) - pad:
					vc.x = seen.position.x + (float(w) * 0.5 - pad) / scale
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
		var p_dst_x := ir.position.x * scale + off_x
		var p_dst_y := ir.position.y * scale + off_y
		var p_dst_w := ir.size.x * scale
		var p_dst_h := ir.size.y * scale
		if p_dst_x + p_dst_w < 0.0 or p_dst_y + p_dst_h < 0.0 or p_dst_x > float(w) or p_dst_y > float(h):
			continue
		if drawn_imgs >= 8:
			break
		drawn_imgs += 1
		var dst_x := roundi(p_dst_x)
		var dst_y := roundi(p_dst_y)
		var dst_w := maxi(2, roundi(p_dst_w))
		var dst_h := maxi(2, roundi(p_dst_h))
		var rel_p := str(idata.get("rel_path", ""))
		var loaded_img: Image = null
		if rel_p != "":
			var gp := ProjectSettings.globalize_path(base_dir + "/" + rel_p)
			if bool(idata.get("is_pdf", idata.get("is_pdf_page", false))):
				var turned: String = PageTurn.file(gp, int(idata.get("turn", 0)))
				gp = turned if turned != "" else gp
				if not dark.is_empty() and int(idata.get("look", 0)) != NoteImage.Look.KEEP:
					var pic := PdfTwins.preview(gp, int(idata.get("page", idata.get("pdf_page", 0))), dark["look"], dark["stamp"]) if FileAccess.file_exists(gp) else {}
					if pic.is_empty() or not pic["rest"].is_empty():
						return null
					loaded_img = pic["img"]
				elif PDFImporter.is_pdfium_available() and FileAccess.file_exists(gp):
					loaded_img = PDFImporter.load_or_render_thumb_image(gp, int(idata.get("page", idata.get("pdf_page", 0))))
			elif FileAccess.file_exists(gp):
				loaded_img = NoteImage.load_file(gp)
				var part := NoteImage.new()
				part.crop = NoteImage.read_crop(idata)
				loaded_img = part.cropped(loaded_img)
		if loaded_img != null and not loaded_img.is_empty():
			var scaled := loaded_img.duplicate() as Image
			if scaled.is_compressed():
				scaled.decompress()
			scaled.clear_mipmaps()
			var to := Rect2i(dst_x, dst_y, dst_w, dst_h)
			# Zoomed far in, the whole picture would be hundreds of megabytes: only the part that is seen is scaled.
			if dst_w * dst_h > w * h * 4:
				to = to.intersection(Rect2i(0, 0, w, h))
				if not to.has_area():
					continue
				var per := Vector2(scaled.get_size()) / Vector2(dst_w, dst_h)
				var from := Rect2i(Vector2i((Vector2(to.position - Vector2i(dst_x, dst_y)) * per).floor()), Vector2i((Vector2(to.size) * per).ceil()))
				scaled = scaled.get_region(from.intersection(Rect2i(Vector2i.ZERO, scaled.get_size())))
			while scaled.get_width() >= to.size.x * 2 and scaled.get_height() >= to.size.y * 2:
				scaled.shrink_x2()
			scaled.resize(to.size.x, to.size.y, Image.INTERPOLATE_BILINEAR)
			if scaled.get_format() != Image.FORMAT_RGBA8:
				scaled.convert(Image.FORMAT_RGBA8)
			img.blend_rect(scaled, Rect2i(Vector2i.ZERO, to.size), to.position)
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

	# 2. Highlighters, then ink, then highlighters on top. One color is mixed in once, so nothing
	# gets darker where a stroke crosses itself.
	var ink := PreviewInk.new()
	ink.begin(img)
	var off := Vector2(off_x, off_y)
	var frame := Rect2(0, 0, w, h)
	var n_ink := (bin_d.get("s_offs", PackedInt32Array()) as PackedInt32Array).size() if has_bin else 0
	var s_pts: PackedVector2Array = bin_d.get("s_pts", PackedVector2Array())
	var s_ws: PackedFloat32Array = bin_d.get("s_ws", PackedFloat32Array())
	var s_offs: PackedInt32Array = bin_d.get("s_offs", PackedInt32Array())
	var s_cnts: PackedInt32Array = bin_d.get("s_cnts", PackedInt32Array())
	var s_cols: PackedColorArray = bin_d.get("s_cols", PackedColorArray())
	var s_flags: PackedInt32Array = bin_d.get("s_flags", PackedInt32Array())
	var s_ops: PackedFloat32Array = bin_d.get("s_ops", PackedFloat32Array())
	var s_extras: Dictionary = bin_d.get("s_extras", {})
	var s_bnds: PackedFloat32Array = bin_d.get("s_bnds", PackedFloat32Array())
	var hidden_layers := {}
	var raw_layers: Variant = bin_d.get("layers", d.get("layers", [])) if has_bin else d.get("layers", [])
	if raw_layers is Array and not (raw_layers as Array).is_empty():
		var first_lid := str(((raw_layers as Array)[0] as Dictionary).get("id", "")) if (raw_layers as Array)[0] is Dictionary else ""
		if (raw_layers as Array).any(func(l: Variant) -> bool: return l is Dictionary and str(l.get("id", "")) == "layer_1"):
			first_lid = "layer_1"
		for ly_v in raw_layers:
			if ly_v is Dictionary and not bool((ly_v as Dictionary).get("visible", true)):
				hidden_layers[str((ly_v as Dictionary).get("id", ""))] = true
		if hidden_layers.size() > 0 and not first_lid.is_empty():
			hidden_layers["_default"] = first_lid
	for pass_i in 3:
		if has_bin:
			var todo: Array = []
			for si in n_ink:
				var flg := s_flags[si]
				var hl := (flg & 1) != 0
				if hl != (pass_i != 1) or (hl and ((((flg >> 4) & 3) - 1 > 0) != (pass_i == 2))):
					continue
				if not hidden_layers.is_empty():
					var ex_h: Dictionary = s_extras.get(si, {}) if (flg & 8) != 0 else {}
					var sly := str(ex_h.get("ly", hidden_layers.get("_default", "")))
					if hidden_layers.has(sly):
						continue
				if s_bnds.size() >= n_ink * 4:
					var sb := Rect2(s_bnds[si * 4], s_bnds[si * 4 + 1], s_bnds[si * 4 + 2], s_bnds[si * 4 + 3])
					if has_clip and not sb.intersects(clip_rect):
						continue
					if not Rect2(sb.position * scale + off, sb.size * scale).intersects(frame):
						continue
				todo.append(si)
			if pass_i != 1:
				todo.sort_custom(func(x: int, y: int) -> bool: return s_cols[x].to_rgba32() < s_cols[y].to_rgba32())
			for si: int in todo:
				var o := s_offs[si]
				var cnt := s_cnts[si]
				if cnt <= 0 or o + cnt > s_pts.size() or o + cnt > s_ws.size():
					continue
				var pts := Transform2D(0.0, Vector2(scale, scale), 0.0, off) * s_pts.slice(o, o + cnt)
				var rad := PackedFloat32Array()
				rad.resize(cnt)
				for k in cnt:
					rad[k] = s_ws[o + k] * scale * 0.5
				var flg := s_flags[si]
				if (flg & 1) != 0:
					_preview_highlight(ink, pts, rad, s_cols[si], s_ops[si], (flg & 2) != 0, not dark.is_empty())
					continue
				var fa := 0.0
				var tcol := s_cols[si]
				if (flg & 8) != 0:
					var ex: Dictionary = s_extras.get(si, {})
					if ex.has("tn"):
						var ts := Stroke.new()
						ts.color = tcol
						ts.read_tones(ex)
						tcol = ts.mean_color()
					fa = 0.0 if str(ex.get("st", "")) == "coords" else float(ex.get("fa", 0.0))
				_preview_ink(ink, pts, rad, tcol if dark.is_empty() else InkCanvas.dark_adapt_color(tcol), fa)
		else:
			var src := ink_dicts if pass_i == 1 else hl_dicts
			var src_b := legacy_ink_bounds if pass_i == 1 else legacy_hl_bounds
			for di in src.size():
				var sdata: Dictionary = src[di]
				if has_clip and di < src_b.size() and not src_b[di].intersects(clip_rect):
					continue
				if pass_i != 1 and (int(sdata.get("hl_layer", 0)) > 0) != (pass_i == 2):
					continue
				var pr := PreviewInk.from_dict(sdata, scale, off)
				if (pr[0] as PackedVector2Array).is_empty():
					continue
				if pass_i == 1:
					var fa := 0.0 if str(sdata.get("shape", "")) == "coords" else float(sdata.get("fa", 0.0))
					var icol := Color.html(str(sdata.get("color", sdata.get("col", "#111111"))))
					_preview_ink(ink, pr[0], pr[1], icol if dark.is_empty() else InkCanvas.dark_adapt_color(icol), fa)
				else:
					_preview_highlight(ink, pr[0], pr[1], Color.html(str(sdata.get("color", sdata.get("col", "#facc15")))), float(sdata.get("op", 0.48)), bool(sdata.get("hull", false)), not dark.is_empty())
	ink.flush()

	# 3. Typed text, one soft bar per word.
	for tdata in txt_dicts:
		var txt_s := str(tdata.get("text", ""))
		if txt_s.is_empty():
			continue
		var tpos := Vector2(float(tdata.get("x", 0.0)), float(tdata.get("y", 0.0)))
		var fsz := maxf(10.0, float(tdata.get("size", tdata.get("font_size", 22.0))))
		var lines := _wrapped(txt_s, tdata, fsz)
		var line_h := fsz * 1.35
		var tr := Rect2(tpos, Vector2(80.0 * fsz, lines.size() * line_h))
		if has_clip and not tr.intersects(clip_rect):
			continue
		var wcol := Color.html(str(tdata.get("color", "#1a1a1a")))
		ink.set_ink(Color(wcol if dark.is_empty() else InkCanvas.dark_adapt_color(wcol), 1.0), 0.62)
		var thick := maxf(0.6, fsz * scale * 0.17)
		for li in mini(40, lines.size()):
			var x := tpos.x
			var y := (tpos.y + li * line_h + fsz * 0.68) * scale + off_y
			for word in lines[li].substr(0, 90).split(" "):
				var ww := word.length() * fsz * 0.5
				if ww > 0.0:
					var x0 := x * scale + off_x + thick
					ink.line(PackedVector2Array([Vector2(x0, y), Vector2(maxf(x0, (x + ww) * scale + off_x - thick), y)]), PackedFloat32Array([thick, thick]))
				x += ww + fsz * 0.3
	ink.finish(img)
	return img


func _preview_ink(ink: PreviewInk, pts: PackedVector2Array, rad: PackedFloat32Array, col: Color, fill: float) -> void:
	if fill > 0.001 and pts.size() >= 3:
		ink.set_ink(Color(col, 1.0), clampf(fill, 0.0, 1.0))
		ink.polygon(pts)
	ink.set_ink(Color(col, 1.0))
	ink.line(pts, rad)


func _preview_highlight(ink: PreviewInk, pts: PackedVector2Array, rad: PackedFloat32Array, col: Color, op: float, hull: bool, dark := false) -> void:
	ink.set_ink(Color(col, 1.0), clampf(op, 0.08, 0.95) * (0.6 if dark else 1.0), not dark)
	if hull:
		ink.polygon(pts)
	else:
		ink.line(pts, rad)


# ---------------------------------------------------------------- Previews of dark pages

# Notes with PDF pages get a second preview, with the dark twins of the pages (pdf_twins.gd). Until it is there, and for
# all other notes, a shader turns the light one dark.
var _dark_look := {}
var _dark_stamp := 0
var _dark_jobs: Array[String] = []
var _dark_busy := ""


## by_note: the pages take the color of the paper of their note. That of the open note must not count for all others.
func set_dark_look(look: Dictionary, stamp: int, by_note := false) -> void:
	if by_note:
		look = look.duplicate()
		look["tint"] = "note"
		stamp = PdfTwins.stamp_of(look)
	if stamp == _dark_stamp:
		return
	_dark_look = look
	_dark_stamp = stamp
	if dark_pages and is_inside_tree():
		get_tree().call_group("note_previews", "queue_redraw")


## The dark preview of a note, or null as long as there is none. One that is out of date stays until the new one is done.
func dark_preview(note_p: String) -> Texture2D:
	var entry: Dictionary = _preview_cache.get(note_p, {})
	if entry.is_empty():
		return null
	if _dark_stamp == 0:
		return entry.get("dark")
	if entry.get("dark_stamp", 0) == _dark_stamp:
		return entry["dark"]
	if note_p != _dark_busy and not _dark_jobs.has(note_p):
		_dark_jobs.append(note_p)
		_next_dark.call_deferred()
	return entry.get("dark")


# One at a time, and only when the light ones are done.
func _next_dark() -> void:
	if _dark_busy != "" or _dark_jobs.is_empty():
		return
	if not visible or not dark_pages:
		_dark_jobs.clear()
		return
	if not _preview_job_queue.is_empty() or not _preview_inflight.is_empty():
		get_tree().create_timer(0.2).timeout.connect(_next_dark, CONNECT_ONE_SHOT)
		return
	var note_p: String = _dark_jobs.pop_front()
	if not _preview_cache.has(note_p):
		_next_dark.call_deferred()
		return
	_dark_busy = note_p
	var look := _dark_look
	var stamp := _dark_stamp
	var entry: Dictionary = _preview_cache[note_p]
	var place := _dark_preview_place(note_p)
	_track_preview_task(WorkerThreadPool.add_task(func():
		# Such a note shows its first page, wherever it was left.
		var at := int(FileAccess.get_modified_time(note_p))
		var img: Image = null
		var got := _read_dark_preview(place)
		if not got.is_empty() and got["stamp"] == stamp and got["at"] == at:
			img = got["img"]
		else:
			var pages := _has_pdf(note_p)
			img = _render_note_preview_image(note_p, PREVIEW_W, PREVIEW_H, {}, "", {"look": look, "stamp": stamp}) if pages else null
			if img != null or not pages:       # a page that could not be read this time gets another chance
				_store_beside(place, [stamp, at, img.save_webp_to_buffer() if img != null else PackedByteArray()])
			if img != null:
				img.generate_mipmaps()
		var tex: ImageTexture = ImageTexture.create_from_image(img) if img != null else null
		(func():
			_dark_busy = ""
			# The light one may have been made again meanwhile, from a newer note. Then this one only shows until it is looked at once more.
			var now: Dictionary = _preview_cache.get(note_p, entry)
			now["dark"] = tex
			now["dark_stamp"] = stamp if is_same(now, entry) else 0
			if is_inside_tree():
				get_tree().call_group("note_previews", "queue_redraw")
				_next_dark()
		).call_deferred()
	))


# What is kept of a dark preview: {"stamp": its look, "at": file time of the note, "img": null if there is none for this note}
static func _read_dark_preview(place: String) -> Dictionary:
	var f := FileAccess.open(place, FileAccess.READ)
	var got: Variant = f.get_var() if f != null and f.get_length() > 8 else null
	if not (got is Array and got.size() == 3 and got[0] is int and got[1] is int and got[2] is PackedByteArray):
		return {}
	var img: Image = null
	if not got[2].is_empty():
		img = Image.new()
		if img.load_webp_from_buffer(got[2]) != OK or img.is_empty():
			return {}
		img.generate_mipmaps()
	return {"stamp": got[0], "at": got[1], "img": img}


# How the light preview turns dark, see picture_look.gd. Finding out takes a while, so it is kept as well.
static func _look_of_preview(img: Image, place: String) -> Variant:
	var id := hash([PictureLook.VERSION, img.get_data()])
	var f := FileAccess.open(place, FileAccess.READ)
	var got: Variant = f.get_var() if f != null and f.get_length() > 8 else null
	if got is Array and got.size() == 2 and got[0] is int and got[0] == id and got[1] is Array:
		return got[1]
	f = null
	var before := PictureLook.stops
	var list := PictureLook.look_at(img)
	if PictureLook.stops != before:
		return null                          # the app closes, it was not finished
	_store_beside(place, [id, list])
	return list


# All or nothing, as the app can be closed at any time.
static func _store_beside(place: String, what: Variant) -> void:
	var f := FileAccess.open(place + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	var ok := f.store_var(what)
	f.close()
	if not ok or DirAccess.rename_absolute(place + ".tmp", place) != OK:
		DirAccess.remove_absolute(place + ".tmp")


# Whether a note has PDF pages at all. Without any there is nothing to do.
static func _has_pdf(note_p: String) -> bool:
	return DirAccess.dir_exists_absolute(note_p.get_base_dir()) and FileAccess.get_file_as_string(note_p).contains("\"is_pdf\":true")


func _dark_preview_place(note_p: String) -> String:
	return "%s/%s.dark" % [_previews_dir(), note_p.md5_text()]


# How its light preview turns dark
func _look_place(note_p: String) -> String:
	return "%s/%s.look" % [_previews_dir(), note_p.md5_text()]


func _forget_dark_preview(note_p: String) -> void:
	for place: String in [_dark_preview_place(note_p), _look_place(note_p)]:
		if FileAccess.file_exists(place):
			DirAccess.remove_absolute(place)


func _move_dark_preview(old_note_p: String, new_note_p: String) -> void:
	_forget_dark_preview(new_note_p)
	for p: Array in [[_dark_preview_place(old_note_p), _dark_preview_place(new_note_p)], [_look_place(old_note_p), _look_place(new_note_p)]]:
		if FileAccess.file_exists(p[0]) and DirAccess.rename_absolute(p[0], p[1]) != OK:
			DirAccess.remove_absolute(p[0])


# ---------------------------------------------------------------- UI Construction

# ================================================================ Browser UI
#
# Left: library (all / recent / pinned / deleted) and the folder tree.
# Right: subfolders as tiles, notes as cards or as a list. One search field for everything.

const VIEW_ALL := "view:all"
const VIEW_RECENT := "view:recent"
const VIEW_PINNED := "view:pinned"
const VIEW_PRACTICE := "view:practice"   # notes with answers below tape that were practised, see practice.gd
const VIEW_TRASH := "view:trash"
const TOUCH := 40.0                 # smallest comfortable target for a finger
const LAYOUTS := ["large", "small", "list"]
const SORTS := [[SORT_MODIFIED, "Last edited"], [SORT_LAST_OPENED, "Last opened"], [SORT_CREATED, "Date created"], [SORT_NAME, "Name"]]

var _view := ""                     # one of VIEW_*, or "" for the selected folder
var _search := ""
var _all_notes_cache: Array[Dictionary] = []
var _all_notes_valid := false
var _pal: Dictionary = {}
var _assist: WorkspaceAssist
var _search_edit: LineEdit
var _search_box: PanelContainer
var _search_style: StyleBoxFlat
var _header_row: HBoxContainer
var _header_second: HBoxContainer
var _lbl_title: Label
var _title_glyph: _FolderGlyph
var _lbl_count: Label
var _crumbs: HBoxContainer
var _btn_sort: Button
var _btn_more: Button
var _btn_new: Button
var _choice_style: StyleBoxFlat
var _btn_layout: Array[Button] = []
var _btn_empty_trash: Button
var _smart_box: VBoxContainer
var _smart_rows: Array = []
var _folders_grid: GridContainer
var _trash_box: VBoxContainer
var _empty_box: VBoxContainer
var _empty_icon: TextureRect
var _empty_title: Label
var _empty_text: Label
var _empty_btn: Button
var _primary_style: StyleBoxFlat
var _primary_hover: StyleBoxFlat
var _grid_scroller: Node
var _tree_scroller: Node
var _tree_scroll: ScrollContainer
var _split: HSplitContainer
var _prompt_dim: ColorRect
var _prompt_text: Label
var _prompt_ok: Button
var _search_timer: Timer
var _preview_scroll := -1
var _thumb_mat: ShaderMaterial
var _dark_thumb_mat: ShaderMaterial
var _thumb_part := 1.0             # how much of a preview shows, from its top
## Previews look like the pages: dark when those are
var dark_pages := false:
	set(on):
		if dark_pages != on:
			dark_pages = on
			if is_inside_tree():
				get_tree().call_group("note_previews", "queue_redraw")
var _all_menus: Array[PopupMenu] = []


func _flat_btn(icon: String, tip: String, cb: Callable, icon_px := 19.0, text := "") -> Button:
	var b := Button.new()
	UiIcons.apply_button_icon(b, icon, icon_px, text)
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(TOUCH if text == "" else 40.0 + 9.0 * text.length(), TOUCH)
	b.pressed.connect(cb)
	return b


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40

	modal_backdrop = ColorRect.new()
	modal_backdrop.color = Color(0.06, 0.07, 0.09, 1.0)
	modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(modal_backdrop)

	modal_card = PanelContainer.new()
	modal_card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_card_style = StyleBoxFlat.new()
	_modal_card_style.bg_color = Color(0.095, 0.105, 0.13, 1.0)
	modal_card.add_theme_stylebox_override("panel", _modal_card_style)
	add_child(modal_card)

	_forest_moss_bg = TextureRect.new()
	_forest_moss_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_forest_moss_bg.stretch_mode = TextureRect.STRETCH_TILE
	_forest_moss_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_forest_moss_bg.texture = UiIcons.make_pixel_moss_texture()
	_forest_moss_bg.visible = false
	add_child(_forest_moss_bg)
	move_child(_forest_moss_bg, modal_card.get_index())
	_forest_moss_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_update_responsive_layout)

	_thumb_mat = ShaderMaterial.new()
	var sh := Shader.new()
	# Rounded corners without a clipping layer per card.
	sh.code = "shader_type canvas_item;\nuniform vec2 sz = vec2(180.0, 240.0);\nuniform float rad = 8.0;\nuniform float part = 1.0;\nvarying vec4 tone;\nvoid vertex() {\n\ttone = COLOR;\n}\nvoid fragment() {\n\tvec2 q = abs(UV * sz - sz * 0.5) - sz * 0.5 + rad;\n\tfloat d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rad;\n\tCOLOR = texture(TEXTURE, UV * vec2(1.0, part)) * tone;\n\tCOLOR.a *= 1.0 - smoothstep(-0.8, 0.4, d);\n}\n"
	_thumb_mat.shader = sh
	# The same corners for previews of dark pages
	_dark_thumb_mat = ShaderMaterial.new()
	var dark := Shader.new()
	dark.code = PictureLook.card_code()
	_dark_thumb_mat.shader = dark

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	modal_card.add_child(vbox)
	_build_header(vbox)

	_theme_accent_bar = TextureRect.new()
	_theme_accent_bar.custom_minimum_size = Vector2(0, 5)
	_theme_accent_bar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
	_theme_accent_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_theme_accent_bar.visible = false
	vbox.add_child(_theme_accent_bar)

	_build_bulk_bar(vbox)

	_split = HSplitContainer.new()
	_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_split.split_offset = 250
	vbox.add_child(_split)
	_build_sidebar(_split)
	_build_content(_split)

	_build_drag_ghost()
	_drag_hold_timer = Timer.new()
	_drag_hold_timer.one_shot = true
	_drag_hold_timer.wait_time = NOTE_DRAG_HOLD_SEC
	_drag_hold_timer.timeout.connect(_on_drag_hold_timeout)
	add_child(_drag_hold_timer)

	_assist = WorkspaceAssist.new()
	_assist.panel_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_assist.z_index = 60
	add_child(_assist)
	_build_prompt_popup()


func _build_header(vbox: VBoxContainer) -> void:
	_header_row = HBoxContainer.new()
	_header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_header_row)

	_btn_toggle_folders = _flat_btn("panel_left", "Show or hide the sidebar", func():
		if _is_compact_layout:
			_portrait_folders_open = not _portrait_folders_open
		else:
			_meta["sidebar_hidden"] = not bool(_meta.get("sidebar_hidden", false))
			_save_meta()
		_update_responsive_layout()
	)
	_header_row.add_child(_btn_toggle_folders)

	_header_title_lbl = Label.new()
	_header_title_lbl.text = "Notes"
	_header_title_lbl.add_theme_font_size_override("font_size", 22)
	_header_row.add_child(_header_title_lbl)

	_theme_charm_box = HBoxContainer.new()
	_theme_charm_box.add_theme_constant_override("separation", 4)
	_theme_charm_box.visible = false
	_header_row.add_child(_theme_charm_box)

	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_header_row.add_child(gap)

	_search_box = PanelContainer.new()
	_search_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_search_style.set_corner_radius_all(UiIcons.soft(10))
	_search_style.content_margin_left = 12
	_search_style.content_margin_right = 4
	_search_box.add_theme_stylebox_override("panel", _search_style)
	_search_box.custom_minimum_size = Vector2(320, TOUCH)
	_header_row.add_child(_search_box)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 6)
	_search_box.add_child(sr)
	sr.add_child(UiIcons.make_icon_rect("search", 16.0, Color(1, 1, 1, 0.65)))
	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search all notes"
	_search_edit.clear_button_enabled = true
	_search_edit.flat = true
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for st in ["normal", "focus", "read_only"]:
		_search_edit.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_search_edit.focus_entered.connect(_index_missing_note_texts)
	sr.add_child(_search_edit)
	_search_timer = Timer.new()
	_search_timer.one_shot = true
	_search_timer.wait_time = 0.12
	_search_timer.timeout.connect(func(): _set_search(_search_edit.text))
	add_child(_search_timer)
	_search_edit.text_changed.connect(func(t: String):
		if t.strip_edges() == "":
			_search_timer.stop()
			_set_search("")
		else:
			_search_timer.start()
	)
	_search_edit.text_submitted.connect(func(t: String):
		_search_timer.stop()
		_set_search(t)
		_search_edit.release_focus()
	)

	_btn_sync_manager = _flat_btn("cloud_sync", "Sync with Nextcloud / WebDAV", func(): sync_requested.emit())
	_btn_sync_manager.visible = false
	_header_row.add_child(_btn_sync_manager)
	btn_select_mode = _flat_btn("check", "Select several notes or folders", func(): pass, 19.0, "Select")
	btn_select_mode.toggle_mode = true
	btn_select_mode.toggled.connect(func(on: bool):
		if on != _multi_select_mode:
			_toggle_multi_select_mode(on)
	)
	_header_row.add_child(btn_select_mode)
	_btn_more = _flat_btn("more_horizontal", "Import, paste, back up...", _open_more_menu)
	_header_row.add_child(_btn_more)
	_btn_new = _flat_btn("plus", "Create a note in this folder (Ctrl+N)", _create_note_now, 18.0, "New Note")
	_header_row.add_child(_btn_new)
	_btn_close_manager = _flat_btn("close", "Back to the open note (Esc)", close_manager)
	_header_row.add_child(_btn_close_manager)

	_header_second = HBoxContainer.new()
	_header_second.visible = false
	vbox.add_child(_header_second)


func _build_bulk_bar(vbox: VBoxContainer) -> void:
	bulk_action_bar = PanelContainer.new()
	bulk_action_bar.visible = false
	var st := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	st.set_corner_radius_all(UiIcons.soft(10))
	st.content_margin_left = 14
	st.content_margin_right = 6
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	bulk_action_bar.add_theme_stylebox_override("panel", st)
	vbox.add_child(bulk_action_bar)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	bulk_action_bar.add_child(row)
	lbl_bulk_count = Label.new()
	lbl_bulk_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_bulk_count.custom_minimum_size = Vector2(150, TOUCH)
	lbl_bulk_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(lbl_bulk_count)
	btn_bulk_all = Button.new()
	btn_bulk_all.text = "Select All"
	btn_bulk_all.focus_mode = Control.FOCUS_NONE
	btn_bulk_all.custom_minimum_size = Vector2(0, TOUCH)
	btn_bulk_all.pressed.connect(_on_bulk_select_all_pressed)
	row.add_child(btn_bulk_all)
	btn_bulk_move = _flat_btn("folder", "Move to another folder", _open_bulk_move_menu, 16.0, "Move")
	row.add_child(btn_bulk_move)
	btn_bulk_copy = _flat_btn("copy", "Copy", _on_bulk_copy_pressed, 16.0, "Copy")
	row.add_child(btn_bulk_copy)
	btn_bulk_duplicate = _flat_btn("drag_duplicate", "Duplicate", _on_bulk_duplicate_pressed, 16.0, "Duplicate")
	row.add_child(btn_bulk_duplicate)
	btn_bulk_export = _flat_btn("export_pdf", "Export as ZIP, PDF or images", func(): export_requested.emit(_selected_folders.keys(), _selected_notes.keys()), 16.0, "Export")
	row.add_child(btn_bulk_export)
	btn_bulk_delete = _flat_btn("trash", "Move to Recently Deleted", func(): pass, 16.0, "Delete")
	Sure.guard(btn_bulk_delete, _on_bulk_delete_pressed, true)
	row.add_child(btn_bulk_delete)
	var done := Button.new()
	done.text = "Done"
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(64, TOUCH)
	done.pressed.connect(func(): _clear_multi_selection(true))
	row.add_child(done)
	bulk_move_menu = _make_menu(_on_bulk_move_folder_id)


func _build_sidebar(parent: Control) -> void:
	_left_panel = PanelContainer.new()
	_left_panel.custom_minimum_size = Vector2(220, 0)
	_left_panel_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_left_panel_style.set_content_margin_all(8)
	_left_panel_style.set_corner_radius_all(UiIcons.soft(12))
	_left_panel.add_theme_stylebox_override("panel", _left_panel_style)
	parent.add_child(_left_panel)
	_tree_scroll = ScrollContainer.new()
	_tree_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_panel.add_child(_tree_scroll)
	_tree_scroller = TouchScroll.attach(_tree_scroll, true)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 2)
	_tree_scroll.add_child(col)

	_smart_box = VBoxContainer.new()
	_smart_box.add_theme_constant_override("separation", 2)
	col.add_child(_smart_box)
	for d in [[VIEW_ALL, "library", "All Notes"], [VIEW_RECENT, "clock", "Recent"], [VIEW_PINNED, "pin", "Pinned"], [VIEW_PRACTICE, "cards", "Practice"], [VIEW_TRASH, "trash", "Recently Deleted"]]:
		var r := _SmartRow.new(self, d[0], d[1], d[2])
		_smart_rows.append(r)
		_smart_box.add_child(r)

	var head := HBoxContainer.new()
	head.custom_minimum_size = Vector2(0, 44)
	col.add_child(head)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(6, 0)
	head.add_child(pad)
	var l := Label.new()
	l.text = "Folders"
	l.modulate.a = 0.62
	l.add_theme_font_size_override("font_size", 13)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(l)
	var add := _flat_btn("plus", "New folder", func(): _prompt_new_folder(""), 17.0)
	add.flat = true
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(add)

	root_drop_zone = _RootDropZone.new(self)
	root_drop_zone.visible = false
	col.add_child(root_drop_zone)
	folder_tree_box = VBoxContainer.new()
	folder_tree_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder_tree_box.add_theme_constant_override("separation", 2)
	col.add_child(folder_tree_box)


func _build_content(parent: Control) -> void:
	_right_panel = PanelContainer.new()
	_right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_right_panel_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_right_panel_style.set_corner_radius_all(UiIcons.soft(12))
	_right_panel.add_theme_stylebox_override("panel", _right_panel_style)
	parent.add_child(_right_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	_right_panel.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 0)
	head.add_child(tcol)
	_crumbs = HBoxContainer.new()
	_crumbs.add_theme_constant_override("separation", 0)
	_crumbs.visible = false
	tcol.add_child(_crumbs)
	_lbl_title = Label.new()
	_lbl_title.add_theme_font_size_override("font_size", 20)
	_lbl_title.clip_text = true
	_lbl_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 10)
	tcol.add_child(trow)
	_title_glyph = _FolderGlyph.new(24.0)
	trow.add_child(_title_glyph)
	_lbl_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	trow.add_child(_lbl_title)
	_lbl_count = Label.new()
	_lbl_count.add_theme_font_size_override("font_size", 13)
	_lbl_count.modulate.a = 0.6
	_lbl_count.clip_text = true
	tcol.add_child(_lbl_count)

	_btn_empty_trash = _flat_btn("trash", "Delete everything here for good", _confirm_empty_trash, 16.0, "Empty")
	Sure.red(_btn_empty_trash)
	_btn_empty_trash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_btn_empty_trash)
	_btn_sort = _flat_btn("chevron_down", "Sort by", _open_sort_menu, 14.0, "Last edited")
	_btn_sort.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_btn_sort.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_btn_sort)
	var grp := ButtonGroup.new()
	var tips := ["Large previews", "Small previews", "List"]
	var icons := ["grid_large", "layout_grid", "list"]
	for i in 3:
		var b := _flat_btn(icons[i], tips[i], _set_layout.bind(LAYOUTS[i]), 17.0)
		b.toggle_mode = true
		b.button_group = grp
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(b)
		_btn_layout.append(b)

	notes_scroll = ScrollContainer.new()
	notes_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Not DISABLED: that would keep the area as wide as its cards, and the sidebar could only be
	# pulled wider a few pixels at a time.
	notes_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	notes_scroll.resized.connect(_update_grid_columns)
	notes_scroll.gui_input.connect(_on_grid_background_input)
	col.add_child(notes_scroll)
	_grid_scroller = TouchScroll.attach(notes_scroll, true)
	notes_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float): _on_grid_scrolled())

	var g := VBoxContainer.new()
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("separation", 14)
	g.mouse_filter = Control.MOUSE_FILTER_PASS
	notes_scroll.add_child(g)
	_folders_grid = GridContainer.new()
	_folders_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(_folders_grid)
	notes_grid = GridContainer.new()
	notes_grid.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(notes_grid)
	_parts_box = VBoxContainer.new()
	_parts_box.add_theme_constant_override("separation", 10)
	_parts_box.mouse_filter = Control.MOUSE_FILTER_PASS
	g.add_child(_parts_box)
	_trash_box = VBoxContainer.new()
	_trash_box.add_theme_constant_override("separation", 6)
	_trash_box.visible = false
	g.add_child(_trash_box)

	_empty_box = VBoxContainer.new()
	_empty_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_empty_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_empty_box.add_theme_constant_override("separation", 10)
	_empty_box.visible = false
	_empty_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(_empty_box)
	_empty_icon = UiIcons.make_icon_rect("file_text", 52.0, Color(1, 1, 1, 0.35))
	_empty_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_empty_box.add_child(_empty_icon)
	_empty_title = Label.new()
	_empty_title.add_theme_font_size_override("font_size", 18)
	_empty_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_box.add_child(_empty_title)
	_empty_text = Label.new()
	_empty_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_text.modulate.a = 0.6
	_empty_text.add_theme_font_size_override("font_size", 14)
	_empty_box.add_child(_empty_text)
	_empty_btn = _flat_btn("plus", "", _on_empty_button, 17.0, "New Note")
	_empty_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_empty_box.add_child(_empty_btn)


func _on_grid_background_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.pressed:
		if ev.button_index == MOUSE_BUTTON_RIGHT:
			_open_grid_context_menu()
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			_begin_drag_candidate({"type": "background", "from_grid": true}, notes_scroll.get_global_transform() * ev.position, -1)
	elif ev is InputEventScreenTouch and ev.pressed:
		_begin_drag_candidate({"type": "background", "from_grid": true}, notes_scroll.get_global_transform() * ev.position, ev.index)


# ---------------------------------------------------------------- Views, search, sorting

func _view_id() -> String:
	if _search != "":
		return "search:" + _search
	return _view if _view != "" else selected_manager_notebook


func _is_folder_view() -> bool:
	return _view == "" and _search == ""


func _set_view(v: String) -> void:
	if _view == v and _search == "":
		return
	_view = v
	_reset_search_field()
	_clear_multi_selection(true)
	_close_portrait_sidebar()
	refresh_dialog(false, false)
	_animate_content()


func _reset_search_field() -> void:
	_search = ""
	_search_timer.stop()
	if _search_edit.text != "":
		_search_edit.text = ""
	_search_edit.release_focus()


func _set_search(q: String) -> void:
	var clean := q.strip_edges().to_lower()
	if clean == _search:
		return
	_search = clean
	_clear_multi_selection(true)
	_close_portrait_sidebar()
	if _rendered_folder != "":
		if not _all_notes_valid:
			get_all_notes()
		_update_tree_highlights()
		if clean == "" or _text_index.is_empty():
			_show_found()
		else:
			_look_in_texts(clean)
	else:
		refresh_dialog(false)


var _hits := {}                         # note path -> where each word stands in its text, -1 if not
var _hits_for := ""
var _hits_turn := [0]


# Looks through the texts of all notes on another thread. What is on the screen stays until that is done.
func _look_in_texts(what: String) -> void:
	_hits_turn[0] += 1
	var turn: int = _hits_turn[0]
	var turns := _hits_turn
	var texts := _text_index
	# Who types on only makes it fewer.
	var words := what.split(" ", false)
	var among: Array = texts.keys()
	if _hits_for != "" and what.begins_with(_hits_for) and not _hits.is_empty() and words.size() == _hits_for.split(" ", false).size():
		var last := words.size() - 1
		among = []
		for p: String in _hits:
			if last < _hits[p].size() and _hits[p][last] >= 0:
				among.append(p)
	var all := texts.keys()
	texts = texts.duplicate()
	_track_preview_task(WorkerThreadPool.add_task(func() -> void:
		var out := {}
		for p: String in all:
			out[p] = PackedInt32Array()
			for k in words.size():
				out[p].append(-1)
		for p: String in among:
			if turns[0] != turn:
				return
			var body: String = texts[p]
			for k in words.size():
				out[p][k] = body.find(words[k])
		(func() -> void:
			if turns[0] == turn and _search == what:
				_hits = out
				_hits_for = what
				_show_found()
		).call_deferred()
	))


func _show_found() -> void:
	_keep_cards = true
	_rebuild_notes_grid()
	_keep_cards = false


# While searching, the cards of notes that are found again are used again. Making them is what takes time.
var _keep_cards := false
var _spare_cards: Dictionary = {}


func _free_spare_cards() -> void:
	for c: Variant in _spare_cards.values():
		if is_instance_valid(c):
			(c as Node).queue_free()
	_spare_cards.clear()


func _open_folder(path: String) -> void:
	if path == selected_manager_notebook and _is_folder_view():
		return
	_view = ""
	_reset_search_field()
	_clear_multi_selection(true)
	_set_selected_folder(path, true)
	refresh_dialog(false, false)
	_animate_content()


func _close_portrait_sidebar() -> void:
	if _is_compact_layout and _portrait_folders_open:
		_portrait_folders_open = false
		_update_responsive_layout()


func _animate_content() -> void:
	notes_scroll.scroll_vertical = 0
	Motion.fade_in(notes_scroll, Motion.NORMAL, 0.25)


func get_all_notes() -> Array[Dictionary]:
	if not _all_notes_valid:
		_load_meta()
		var before_sz: int = (_meta["notes"] as Dictionary).size()
		_all_notes_cache.clear()
		for f in get_all_folders():
			_all_notes_cache.append_array(get_notes_in_notebook(f, false))
		if (_meta["notes"] as Dictionary).size() != before_sz:
			_save_meta()
		_all_notes_valid = true
	return _all_notes_cache


func _sort_notes(list: Array[Dictionary], mode: String, pins_first: bool) -> void:
	var rev := is_sort_reversed() and _view != VIEW_RECENT
	var key := "created_at"
	if mode == SORT_LAST_OPENED:
		key = "last_opened_at"
	elif mode == SORT_MODIFIED:
		key = "modified_at"
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if pins_first and a["pinned"] != b["pinned"]:
			return a["pinned"]
		if mode != SORT_NAME:
			var va: float = a[key]
			var vb: float = b[key]
			if va != vb:
				return (va > vb) != rev
		var cmp := str(a["title"]).naturalnocasecmp_to(str(b["title"]))
		return cmp > 0 if rev and mode == SORT_NAME else cmp < 0
	)


func _current_notes() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _search != "":
		var words := _search.split(" ", false)
		for n in get_all_notes():
			var title := str(n["title"]).to_lower()
			var folder := str(n["folder"]).to_lower()
			var body: String = _text_index.get(n["path"], "")
			var rank := 0
			var ok := true
			var where := -1
			var hits: Variant = _hits.get(n["path"]) if _hits_for == _search else null
			for k in words.size():
				var w := words[k]
				if title.contains(w):
					rank += 4 if title.begins_with(w) else 3
				elif folder.contains(w):
					rank += 1
				else:
					var at: int = hits[k] if hits != null else body.find(w)
					if at == -1:
						ok = false
						break
					where = at
			if not ok:
				continue
			var e := n.duplicate()
			e["rank"] = rank
			if where != -1:
				e["snippet"] = _snippet(body, where)
			out.append(e)
		_sort_notes(out, get_sort_mode(), false)
		var ranked: Array[Dictionary] = []
		for r in range(4 * words.size(), -1, -1):
			for e in out:
				if e["rank"] == r:
					ranked.append(e)
		return ranked
	match _view:
		VIEW_ALL:
			out = get_all_notes().duplicate()
			_sort_notes(out, get_sort_mode(), Tuning.nb_pins > 0.5)
		VIEW_RECENT:
			out = get_all_notes().duplicate()
			_sort_notes(out, SORT_LAST_OPENED, false)
			if out.size() > int(Tuning.nb_recent):
				out.resize(int(Tuning.nb_recent))
		VIEW_PINNED:
			for n in get_all_notes():
				if n["pinned"]:
					out.append(n)
			_sort_notes(out, get_sort_mode(), false)
		VIEW_PRACTICE:
			for n in get_all_notes():
				if _practice.has(n["path"]):
					var e := n.duplicate()
					e["due"] = Practice.count_due(_practice[n["path"]])
					e["snippet"] = _practice_text(_practice[n["path"]])
					out.append(e)
			_sort_notes(out, get_sort_mode(), false)
			var due := out.filter(func(e: Dictionary) -> bool: return e["due"] > 0)
			due.append_array(out.filter(func(e: Dictionary) -> bool: return e["due"] == 0))
			out.assign(due)
		VIEW_TRASH:
			pass
		_:
			if Tuning.nb_inside > 0.5:
				for n in get_all_notes():
					if n["folder"] == selected_manager_notebook or str(n["folder"]).begins_with(selected_manager_notebook + "/"):
						out.append(n)
				_sort_notes(out, get_sort_mode(), Tuning.nb_pins > 0.5)
			else:
				out = get_notes_in_notebook(selected_manager_notebook)
	return out


static func _snippet(body: String, at: int) -> String:
	var a := maxi(0, at - 18)
	return ("..." if a > 0 else "") + body.substr(a, 60).replace("\n", " ").strip_edges()


# "Today 14:05", "Yesterday 9:30", "Mon 14:05", "12 Dec", "12 Dec 2025" - in local time.
static func format_when(ts: float) -> String:
	if ts <= 0.0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var local := int(ts) + bias
	var now := int(Time.get_unix_time_from_system()) + bias
	var d := Time.get_datetime_dict_from_unix_time(local)
	var clock := "%d:%02d" % [d["hour"], d["minute"]]
	var days := floori(now / 86400.0) - floori(local / 86400.0)
	if now - local < 60 and now >= local:
		return "Just now"
	if days <= 0:
		return "Today " + clock
	if days == 1:
		return "Yesterday " + clock
	if days < 7:
		return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d["weekday"]] + " " + clock
	var mon: String = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][d["month"] - 1]
	var this_year: int = Time.get_datetime_dict_from_unix_time(now)["year"]
	return "%d %s" % [d["day"], mon] if d["year"] == this_year else "%d %s %d" % [d["day"], mon, d["year"]]


func _open_sort_menu() -> void:
	var items: Array = []
	for i in SORTS.size():
		items.append([str(i), "check" if SORTS[i][0] == get_sort_mode() else "blank", SORTS[i][1]])
	var by_name := get_sort_mode() == SORT_NAME
	var rev := is_sort_reversed()
	items.append_array([[], ["rev", "arrow_up" if rev else "arrow_down", ("Z to A" if rev else "A to Z") if by_name else ("Oldest first" if rev else "Newest first")]])
	_sheet(_btn_sort.get_global_rect(), items, func(id: String):
		if id == "rev":
			_meta["sort_reverse"] = not is_sort_reversed()
			_save_meta()
			refresh_dialog(false, false)
		else:
			set_sort_mode(SORTS[int(id)][0])
	)


func is_sort_reversed() -> bool:
	_load_meta()
	return bool(_meta.get("sort_reverse", false))


func _get_layout() -> String:
	var l := str(_meta.get("layout", "large"))
	return l if l in LAYOUTS else "large"


func _set_layout(l: String) -> void:
	if _get_layout() == l:
		return
	_meta["layout"] = l
	_save_meta()
	_rendered_folder = ""
	_rebuild_notes_grid()
	_animate_content()


# ---------------------------------------------------------------- Typed text of notes, for search

const PDFText := preload("res://pdf_text.gd")
## What was searched for when a note was opened, so that it can be shown there
var opened_with := ""
var opened_to_practice := false
const Handwriting := preload("res://handwriting.gd")


## The words of this note have to be looked at again when somebody searches.
func forget_text_of(path: String) -> void:
	_text_index_times.erase(path)


func forget_all_texts() -> void:
	_hits_for = ""
	_text_index_times.clear()
	_text_index.clear()
	_text_index_loaded = true


const Practice := preload("res://practice.gd")
var _practice: Dictionary = {}          # note path -> the day each of its answers is due
const TEXT_INDEX_PATH := "user://.note_text_index_2.json"
var _text_index: Dictionary = {}        # note path -> lower-case typed text
var _text_index_times: Dictionary = {}  # note path -> file time the text was read at
var _text_index_loaded := false
var _text_index_busy := false


# Runs on a worker thread: with many notes this is a large file.
static func _read_text_index(with_ink: bool) -> Array:
	var times := {}
	var texts := {}
	if FileAccess.file_exists(TEXT_INDEX_PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEXT_INDEX_PATH))
		if d is Dictionary and bool(d.get("_ink", true)) == with_ink:
			for k in d:
				if d[k] is Array and d[k].size() >= 2:
					times[k] = int(d[k][0])
					texts[k] = str(d[k][1])
	return [times, texts]


var _index_wanted := false              # somebody searches: notes that are not in it have to be read


func _read_index(search: bool) -> void:
	_index_wanted = _index_wanted or search
	if _text_index_loaded or _text_index_busy:
		return
	_text_index_busy = true
	var with_ink := Handwriting.wanted
	_track_preview_task(WorkerThreadPool.add_task(func() -> void:
		_on_index_read.call_deferred(_read_text_index(with_ink))
	))


func _on_index_read(got: Array) -> void:
	_text_index_busy = false
	if not _text_index_loaded:
		_text_index_loaded = true
		_text_index_times = got[0]
		_text_index = got[1]
		if visible and _search != "":
			_rebuild_notes_grid()
	if _index_wanted:
		_index_missing_note_texts()


# Reads the typed text of notes that changed since the last time, away from the main thread.
# Roughly where the lines of a text box with a fixed width break
static func _wrapped(t: String, d: Dictionary, size: float) -> PackedStringArray:
	var wide := float(d.get("max_w", 0.0))
	if wide <= 0.0:
		return t.split("\n")
	var n := maxi(4, int(wide / (size * 0.5)))
	var out := PackedStringArray()
	for l in t.split("\n"):
		while l.length() > n and out.size() < 200:
			var cut := l.rfind(" ", n)
			if cut <= 0:
				cut = n
			out.append(l.left(cut))
			l = l.substr(cut).strip_edges(true, false)
		out.append(l)
	return out


func _index_missing_note_texts() -> void:
	_index_wanted = true
	if not _text_index_loaded:
		_read_index(true)
	if _text_index_busy or not _text_index_loaded:
		return
	var todo: Array = []
	var seen := {}
	for n in get_all_notes():
		seen[n["path"]] = true
		if int(_text_index_times.get(n["path"], -1)) != int(n["modified_at"]):
			todo.append([n["path"], int(n["modified_at"])])
	for k in _text_index_times.keys():
		if not seen.has(k):
			_text_index_times.erase(k)
			_text_index.erase(k)
	if todo.is_empty():
		return
	_text_index_busy = true
	var times := _text_index_times.duplicate()
	var texts := _text_index.duplicate()
	var with_ink := Handwriting.wanted
	_track_preview_task(WorkerThreadPool.add_task(func():
		var ink_rx := RegEx.create_from_string("\"ink_words\":\\s*\\[(?:\\s*\\{(?:\"(?:[^\"\\\\]|\\\\.)*+\"|[^{}\"])*+\\},?)*+\\s*\\]")
		var rx := RegEx.create_from_string("\"text\":(\"(?:[^\"\\\\]|\\\\.)*\")")
		var pdf_rx := RegEx.create_from_string("\"rel_path\":(\"(?:[^\"\\\\]|\\\\.)*\\.pdf\")")
		var found := {}
		for e in todo:
			var parts := PackedStringArray()
			var raw := FileAccess.get_file_as_string(e[0])
			if not with_ink:
				raw = ink_rx.sub(raw, "")
			for m in rx.search_all(raw):
				var t: Variant = JSON.parse_string(m.get_string(1))
				if t is String:
					parts.append(t)
			# Handwriting that was read after the note was saved
			var aside: Variant = Handwriting.set_aside(e[0])
			if aside is Array and with_ink:
				for b: Dictionary in aside:
					parts.append(b["text"])
			var body := " ".join(parts).to_lower().left(100000)
			# The text of its PDFs
			var pdfs := {}
			for m in pdf_rx.search_all(raw):
				var rel: Variant = JSON.parse_string(m.get_string(1))
				if rel is String:
					pdfs[rel] = true
			for rel: String in pdfs:
				body += "\n" + PDFText.whole(str(e[0]).get_base_dir().path_join(rel))
			found[e[0]] = [e[1], body.left(260000)]
			times[e[0]] = e[1]
			texts[e[0]] = found[e[0]][1]
		var out := {"_ink": with_ink}
		for k in times:
			out[k] = [times[k], texts.get(k, "")]
		atomic_write_text(TEXT_INDEX_PATH, JSON.stringify(out))
		_on_texts_indexed.call_deferred(found, with_ink)
	))


func _on_texts_indexed(found: Dictionary, with_ink: bool) -> void:
	_text_index_busy = false
	if with_ink != Handwriting.wanted:
		_index_missing_note_texts()
		return
	_hits_for = ""
	for k in found:
		_text_index_times[k] = found[k][0]
		_text_index[k] = found[k][1]
	if visible and _search != "":
		if _text_index.is_empty():
			_rebuild_notes_grid()
		else:
			_look_in_texts(_search)


var _practice_times: Dictionary = {}    # note path -> file time it was read at
var _practice_busy := false


# Looks into notes that changed for what is to be practised, away from the main thread.
func _find_practice() -> void:
	if _practice_busy:
		return
	var todo: Array = []
	var seen := {}
	for n in get_all_notes():
		seen[n["path"]] = true
		if int(_practice_times.get(n["path"], -1)) != int(n["modified_at"]):
			todo.append([n["path"], int(n["modified_at"])])
	for k in _practice_times.keys():
		if not seen.has(k):
			_practice_times.erase(k)
			_practice.erase(k)
			_links.erase(k)
	if todo.is_empty():
		return
	_practice_busy = true
	_track_preview_task(WorkerThreadPool.add_task(func():
		var found := {}
		for e: Array in todo:
			found[e[0]] = [e[1]] + _head_of(e[0])
		_on_practice_found.call_deferred(found)
	))


## Another note than this one with something to practice today, the one with the most: [folder, title, how many]
func most_to_practice(folder: String, title: String) -> Array:
	var best: Array = []
	for n in get_all_notes():
		if _practice.has(n["path"]) and not (n["folder"] == folder and n["title"] == title):
			var due := Practice.count_due(_practice[n["path"]])
			if due > 0 and (best.is_empty() or due > int(best[2])):
				best = [n["folder"], n["title"], due]
	return best


func _on_practice_found(found: Dictionary) -> void:
	_practice_busy = false
	var changed := false
	for k: String in found:
		_practice_times[k] = found[k][0]
		_links[k] = (found[k][2] as Array).map(func(u: Variant) -> String: return "/".join(NoteLinks.parts(str(u)).slice(0, 2)))
		if found[k][1] != _practice.get(k, []):
			changed = true
			if found[k][1].is_empty():
				_practice.erase(k)
			else:
				_practice[k] = found[k][1]
	if changed and visible and folder_tree_box != null:
		_update_folder_tree_selection()
		if _view == VIEW_PRACTICE:
			_rebuild_notes_grid()


# What a note says about practising and where its links lead: [days, addresses]. Both are the first thing in its file,
# so the rest need not be read.
static func _head_of(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return [[], []]
	var start := f.get_buffer(32).get_string_from_ascii()
	if not "\"_practice\":[" in start and not "\"_links\":[" in start:
		return [[], []]
	f.seek(0)
	var t := f.get_buffer(300000).get_string_from_ascii()
	return [_list_in(t, "_practice"), _list_in(t, "_links")]


static func _list_in(t: String, key: String) -> Array:
	var sign := "\"%s\":[" % key
	var at := t.find(sign)
	var end := t.find("]", at) if at >= 0 else -1
	var d: Variant = JSON.parse_string(t.substr(at + sign.length() - 1, end - at - sign.length() + 2)) if end > 0 else null
	return d if d is Array else []


static func _practice_text(days: Array) -> String:
	var n := Practice.count_due(days)
	if n > 0:
		return "%d to practice" % n
	return "Next %s" % Practice.in_days(int(days.min()) - Practice.today())


# ---------------------------------------------------------------- Creating things

signal many_requested(paths: PackedStringArray, parent: String)
signal settings_requested
var on_escape := Callable()              # true: something above the browser was closed
const NoteGroups := preload("res://note_groups.gd")


## Something in the settings of the browser changed.
func look_changed() -> void:
	if notes_grid == null:
		return
	_rendered_folder = ""
	_current_card_w = 0.0
	_smart_box.visible = Tuning.nb_side > 0.5
	if visible:
		refresh_dialog(false, false)


# ---- Notes that belong together

func groups_in(folder: String) -> Dictionary:
	return NoteGroups.find(get_notes_in_notebook(folder).filter(func(n: Dictionary) -> bool: return n["folder"] == folder).map(func(n: Dictionary) -> String: return n["title"]))


## After an import: notes named in rows can go into folders of their own.
func offer_folders(folder: String) -> void:
	if Tuning.nb_group < 0.5 or _assist == null:
		return
	var g := groups_in(folder)
	if not g.is_empty():
		_assist.notify_user("Some names look like groups: %s" % _groups_text(g, 3), "Sort Into Folders", func(): sort_into_folders(folder), false, 14.0)


static func _groups_text(g: Dictionary, most: int) -> String:
	var t := PackedStringArray()
	for k: String in g:
		if t.size() == most:
			t.append("...")
			break
		t.append("%s (%d)" % [k, g[k].size()])
	return ", ".join(t)


func ask_to_sort(folder: String) -> void:
	var g := groups_in(folder)
	confirm_user("Sort Into Folders", _groups_text(g, 12), "Sort", func(): sort_into_folders(folder))


func sort_into_folders(folder: String) -> void:
	var g := groups_in(folder)
	var back: Array = []                 # [folder, [title there]], and whether the folder is new
	for k: String in g:
		var to := sanitize_folder_path((folder + "/" if folder != "" else "") + sanitize_name(k))
		var is_new := not DirAccess.dir_exists_absolute(get_folder_dir(to))
		var moved := move_notes_bulk(folder, g[k], to)
		back.append([to, moved.map(func(e: Dictionary) -> String: return e["new_title"]), is_new])
	if back.is_empty():
		return
	set_folder_collapsed(folder, false)
	refresh_dialog(true)
	_assist.notify_user("Sorted into %d folder%s" % [back.size(), "" if back.size() == 1 else "s"], "Undo", func():
		for e: Array in back:
			move_notes_bulk(e[0], e[1], folder)
			var dir := get_folder_dir(e[0])
			if e[2] and DirAccess.get_files_at(dir).is_empty() and DirAccess.get_directories_at(dir).is_empty():
				DirAccess.remove_absolute(dir)
		refresh_dialog(true)
	, false, 10.0)


func _create_note_now() -> void:
	var dst := selected_manager_notebook
	var by_day: String = load("res://note_workspace.gd").name_for_new_note()
	var title := _unique_note_title(dst, by_day if by_day != "" else "New Note")
	ensure_note_created(dst, title)
	close_manager(true)
	new_note_created.emit(dst, title)
	local_files_changed.emit()


func _prompt_new_folder(parent: String) -> void:
	prompt_user("New Folder" if parent == "" else "New Folder in \"%s\"" % parent.get_file(), "", func(nname: String):
		_view = ""
		create_folder(parent, nname)
	, "Create", "Folder name")


func _on_empty_button() -> void:
	if _search != "":
		_reset_search_field()
		refresh_dialog(false, false)
	else:
		_create_note_now()


# ---------------------------------------------------------------- Menus

func _make_menu(cb: Callable) -> PopupMenu:
	var m := PopupMenu.new()
	m.add_theme_constant_override("v_separation", 14)
	m.add_theme_constant_override("item_start_padding", 12)
	m.add_theme_constant_override("item_end_padding", 16)
	m.id_pressed.connect(cb)
	add_child(m)
	_all_menus.append(m)
	return m


func _popup_menu_at(m: PopupMenu, screen_pos: Vector2) -> void:
	m.reset_size()
	var win := get_window()
	var limit := Vector2(win.size) if win != null else Vector2(4096, 4096)
	var origin := Vector2(win.position) if win != null and not win.gui_embed_subwindows else Vector2.ZERO
	var sz := Vector2(m.get_contents_minimum_size())
	if win != null and win.gui_embed_subwindows:
		limit = get_viewport_rect().size
	var p := screen_pos.clamp(origin + Vector2(8, 8), (origin + limit - sz - Vector2(8, 8)).max(origin + Vector2(8, 8)))
	m.position = Vector2i(p)
	m.popup()


func _popup_menu_below(m: PopupMenu, b: Control) -> void:
	m.reset_size()
	var x := b.size.x - float(m.get_contents_minimum_size().x)
	_popup_menu_at(m, b.get_screen_position() + Vector2(minf(0.0, x), b.size.y + 4.0))


func _open_more_menu() -> void:
	var items: Array = [["name", "file_text", "New Note"], ["folder", "folder", "New Folder"], [], ["pdf", "import_pdf", "Import"]]
	if has_clipboard_items():
		items.append(["paste", "paste", "Paste"])
	if not OS.has_feature("mobile"):
		items.append(["dir", "folder_open", "Import a Folder"])
	if _is_folder_view() and not groups_in(selected_manager_notebook).is_empty():
		items.append_array([[], ["sort", "folder", "Sort Into Folders"]])
	items.append_array([[], ["zip", "backup", "Back Up All Notes"], ["set", "settings", "Browser Settings"]])
	_sheet(_btn_more.get_global_rect(), items, func(id: String):
		match id:
			"name": _prompt_named_note()
			"folder": _prompt_new_folder(selected_manager_notebook if _is_folder_view() else "")
			"pdf": _on_import_pdf_as_note_pressed()
			"paste": paste_clipboard(selected_manager_notebook)
			"zip": backup_requested.emit()
			"dir": _pick_folder()
			"sort": ask_to_sort(selected_manager_notebook)
			"set": settings_requested.emit()
	)


func _sheet(anchor: Rect2, items: Array, cb: Callable, title := "", colors: Array = [], current := "") -> PanelContainer:
	if is_instance_valid(open_sheet):
		open_sheet.close()
	open_sheet = PopupSheet.open(self, anchor, _cached_theme_pal, items, colors, current, title)
	open_sheet.asks = true
	open_sheet.chosen.connect(cb)
	return open_sheet


func _prompt_named_note() -> void:
	prompt_user("New Note", "", func(nname: String):
		var dst := selected_manager_notebook
		var clean := _unique_note_title(dst, nname)
		ensure_note_created(dst, clean)
		close_manager(true)
		new_note_created.emit(dst, clean)
		local_files_changed.emit()
	, "Create", "Note name")


func _open_note_context_menu(folder: String, title: String, anchor: Rect2) -> void:
	var items := [["open", "book_open", "Open"], ["beside", "split_v", "Open Beside"], ["pin", "pin", "Unpin" if is_note_pinned(folder, title) else "Pin"], [],
		["rename", "pen", "Rename"], ["move", "folder", "Move"], ["copy", "copy", "Copy"], ["dup", "drag_duplicate", "Duplicate"],
		["export", "export_pdf", "Export"], ["versions", "history", "Older Versions"], ["link", "link", "Copy Link"], ["select", "check", "Select"], [], ["!del", "trash", "Delete"]]
	var from := linked_from(folder, title)
	if not from.is_empty():
		items.insert(items.size() - 3, ["from", "arrow_left", "Linked From %d Note%s" % [from.size(), "" if from.size() == 1 else "s"]])
	_sheet(anchor, items, _on_note_action.bind(folder, title), title)


func _open_folder_context_menu(folder_path: String, anchor: Rect2) -> void:
	var fp := sanitize_folder_path(folder_path)
	if fp == "":
		return
	var fixed := fp == DEFAULT_FOLDER
	var items: Array = [["open", "folder_open", "Open"], ["new", "plus", "New Folder"], []]
	if not fixed:
		items.append(["rename", "pen", "Rename"])
	items.append_array([["copy", "copy", "Copy"], ["dup", "drag_duplicate", "Duplicate"]])
	if has_clipboard_items():
		items.append(["paste", "paste", "Paste Here"])
	items.append(["export", "export_pdf", "Export"])
	items.append(["select", "check", "Deselect" if _selected_folders.has(fp) else "Select"])
	if not fixed:
		items.append_array([[], ["!del", "trash", "Delete"]])
	var s := _sheet(anchor, items, _on_folder_action.bind(fp), fp.get_file(), FOLDER_COLORS, get_own_folder_color(fp))
	s.color_chosen.connect(func(hex: String):
		# With several folders selected they all get the color.
		set_folder_colors(_selected_folders.keys() if _selected_folders.has(fp) else [fp], hex)
	)


func _on_folder_action(id: String, fp: String) -> void:
	match id:
		"export":
			export_requested.emit([fp], [])
		"open":
			_open_folder(fp)
			_close_portrait_sidebar()
		"new":
			_prompt_new_folder(fp)
		"select":
			if not _multi_select_mode:
				_toggle_multi_select_mode(true)
			_handle_folder_multi_select_click(fp)
		"rename":
			prompt_user("Rename Folder", fp.get_file(), func(new_name: String): rename_folder(fp, new_name), "Rename")
		"copy":
			copy_folder(fp)
		"dup":
			var dup := duplicate_folder(fp)
			if dup != "":
				show_status_message("Duplicated as \"%s\"" % dup.get_file())
		"paste":
			paste_clipboard(fp)
		"del":
			_delete_with_undo([fp], [])


func _open_grid_context_menu(at: Variant = null) -> void:
	if _view == VIEW_TRASH:
		return
	var items: Array = [["note", "plus", "New Note"], ["folder", "folder", "New Folder"]]
	if has_clipboard_items():
		items.append(["paste", "paste", "Paste"])
	items.append(["pdf", "import_pdf", "Import"])
	_sheet(Rect2(at if at is Vector2 else get_global_mouse_position(), Vector2.ZERO), items, func(id: String):
		match id:
			"note": _create_note_now()
			"folder": _prompt_new_folder(selected_manager_notebook if _is_folder_view() else "")
			"paste": paste_clipboard(selected_manager_notebook)
			"pdf": _on_import_pdf_as_note_pressed()
	)


func _open_note(folder: String, title: String) -> void:
	opened_with = _search if _search != "" and not title.to_lower().contains(_search) else ""
	var path := get_note_path(folder, title)
	opened_to_practice = _view == VIEW_PRACTICE and _search == "" and _practice.has(path) and Practice.count_due(_practice[path]) > 0
	close_manager(true)
	mark_note_opened(folder, title)
	note_opened.emit(folder, title)


func _on_note_action(id: String, f: String, t: String) -> void:
	match id:
		"export":
			export_requested.emit([], [_note_key(f, t)])
		"beside":
			beside_requested.emit(f, t)
		"link":
			InkCanvas.selection_clipboard.clear()
			DisplayServer.clipboard_set(NoteLinks.as_text(f, t))
		"from":
			var items: Array = []
			for k: String in linked_from(f, t):
				items.append([k, "file_text", k.get_file()])
			_sheet(Rect2(get_global_mouse_position(), Vector2.ZERO), items, func(k: String) -> void: _open_note(k.get_base_dir(), k.get_file()), "Linked From")
		"versions":
			versions_requested.emit(f, t)
		"open":
			_open_note(f, t)
		"pin":
			toggle_note_pin(f, t)
		"rename":
			prompt_user("Rename Note", t, func(new_name: String):
				if new_name != t and rename_note(f, t, new_name) == "":
					show_status_message("Name already used", true)
			, "Rename")
		"copy":
			copy_note(f, t)
		"dup":
			duplicate_note(f, t)
		"del":
			_delete_with_undo([], [_note_key(f, t)])
		"move", "select":
			if not _multi_select_mode:
				_clear_multi_selection(false)
				if id == "select":
					_toggle_multi_select_mode(true)
			if not _selected_notes.has(_note_key(f, t)):
				_handle_note_multi_select_click(_note_key(f, t), false)
			if id == "move":
				_open_bulk_move_menu()


# ---------------------------------------------------------------- Theme

func apply_ui_theme(pal: Dictionary, show_decorations: bool = true, force_apply: bool = false) -> void:
	_cached_theme_pal = pal
	_cached_theme_deco = show_decorations
	if not _ui_built or (not visible and not force_apply):
		_theme_dirty = true
		return
	_theme_dirty = false
	_pal = pal
	var bg: Color = pal.get("browser_bg", Color(0.095, 0.105, 0.13))
	var card_bg: Color = pal.get("card_bg", Color(0.15, 0.165, 0.20, 0.95))
	var sel_bg: Color = pal.get("tab_active_bg", Color(0.18, 0.22, 0.29, 0.96))
	var border: Color = pal.get("border", Color(0.24, 0.27, 0.33, 0.85))
	var accent: Color = pal.get("accent", Color(0.45, 0.68, 1.0, 0.9))
	var hover: Color = pal.get("btn_hover", Color(0.26, 0.42, 0.62, 0.95))
	var btn_bg: Color = pal.get("btn_bg", Color(0.15, 0.165, 0.20, 0.55))
	var text: Color = pal.get("text", Color(0.95, 0.96, 0.98))
	var rad := int(pal.get("hud_radius", 10))
	var btn_rad := int(pal.get("btn_radius", 6))
	var bw := int(pal.get("border_w", 1))
	var is_light := bool(pal.get("is_light", false))
	modal_backdrop.color = Color(bg, 1.0)
	_modal_card_style.bg_color = Color(bg, 0.0)      # the backdrop is this color, and its pattern shows through
	_left_panel_style.bg_color = pal.get("sidebar_bg", bg)
	_right_panel_style.bg_color = pal.get("panel_bg", bg)
	var built := str(pal.get("btn_style", ""))
	for s in [_left_panel_style, _right_panel_style]:
		s.set_corner_radius_all(0 if built == "gallery" else rad)
		s.border_color = Color(accent, 0.5) if built == "gilded" else border
		s.set_border_width_all(bw if bw > 1 or built in ["outline", "sketch_ink", "riveted"] else 0)
		if built == "gilded":
			s.border_width_top = 1
			s.border_width_bottom = 1
			s.border_color = Color(accent, 0.45)
		elif built == "gallery":
			s.border_width_right = 1 if s == _left_panel_style else 0
			s.border_color = Color(border, 0.42)
		elif built == "arch":
			s.border_width_top = 1
			s.border_width_bottom = 1
			s.border_color = Color(border, 0.36)
	_search_style.bg_color = btn_bg
	_search_style.border_color = Color(accent, 0.45) if built == "gilded" else border
	_search_style.set_border_width_all(0 if built == "gallery" else maxi(1, bw))
	if built == "gallery":
		_search_style.border_width_bottom = 1
		_search_style.border_color = Color(border, 0.65)
	_search_style.set_corner_radius_all(0 if built == "gallery" else btn_rad)

	# The one button that matters most is filled with the theme's accent color.
	_primary_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	_primary_style.bg_color = Color(accent, 1.0)
	_primary_style.set_corner_radius_all(int(pal.get("pill_radius", 40)) if built in ["pill", "glass_orb"] else (0 if built == "gallery" else btn_rad))
	_primary_style.border_color = border
	_primary_style.set_border_width_all(bw if bw > 1 else 0)
	_primary_style.content_margin_left = 14
	_primary_style.content_margin_right = 16
	if built in ["pop", "chunky", "raised", "gilded", "arch", "sketch_ink", "riveted", "glass_orb"]:
		UiThemes.shape_button(_primary_style, "normal", pal, bw, btn_rad)
		_primary_style.bg_color = Color(accent, 1.0)
	_primary_hover = _primary_style.duplicate()
	_primary_hover.bg_color = Color(accent.lightened(0.12), 1.0)
	var on_accent := Color(0.07, 0.09, 0.12) if accent.get_luminance() > 0.5 else Color.WHITE
	for b: Button in [_btn_new, _empty_btn, _prompt_ok]:
		b.add_theme_stylebox_override("normal", _primary_style)
		b.add_theme_stylebox_override("hover", _primary_hover)
		b.add_theme_stylebox_override("pressed", _primary_hover)
		for cn in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(cn, on_accent)
		for cn in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			# Icons are drawn white on dark themes and dark on light ones; tint to match the text.
			b.add_theme_color_override(cn, on_accent if not is_light else (Color.WHITE if on_accent != Color.WHITE else Color(1, 1, 1) / clampf(Color.html(str(pal.get("icon_hex", "#333333"))).get_luminance(), 0.05, 1.0)))

	for cls in [_NoteCard, _FolderCard]:
		cls._ensure_shared_styles()
	var frame := func(sb: StyleBoxFlat, bgc: Color, bc: Color, w: int, r: int):
		sb.bg_color = bgc
		sb.border_color = bc
		sb.set_border_width_all(w)
		sb.set_corner_radius_all(r)
	frame.call(_NoteCard._sb_normal, Color(card_bg, 0.0), border, 0, rad)
	frame.call(_NoteCard._sb_active, Color(accent, 0.14), accent, 0, rad)
	frame.call(_NoteCard._sb_selected, Color(accent, 0.24), accent, 2, rad)
	frame.call(_NoteCard._sb_check, Color(accent, 1.0), Color.WHITE, 2, 13)
	frame.call(_NoteCard._sb_uncheck, Color(0, 0, 0, 0.28), Color(1, 1, 1, 0.9), 2, 13)
	_NoteCard._sb_shadow.border_color = Color(accent, 0.0)
	_NoteCard._sb_shadow.set_corner_radius_all(mini(rad, maxi(10, int(pal.get("card_radius", 10)))))
	# Outlined themes draw their outline around the pages too, with the same hard shadow.
	var hard := bw > 1 and int(pal.get("shadow_size", 0)) > 0
	var edge := bw if bw > 1 or built == "outline" else 0
	_NoteCard._sb_shadow.set_border_width_all(edge)
	_NoteCard._sb_shadow.set_expand_margin_all(edge)
	_NoteCard._sb_shadow.border_color = Color(border, 1.0 if edge > 0 else 0.0)
	_NoteCard._sb_shadow.set_corner_radius_all(mini(rad, maxi(10, int(pal.get("card_radius", 10)))) + edge if rad > 0 else 0)
	_NoteCard._sb_shadow.shadow_color = pal["shadow_color"] if hard else Color(0, 0, 0, (0.16 if is_light else 0.34) if rad > 0 or edge == 0 else 0.0)
	_NoteCard._sb_shadow.shadow_size = int(pal["shadow_size"]) if hard else 7
	_NoteCard._sb_shadow.shadow_offset = pal["shadow_offset"] if hard else Vector2(0, 3)
	_NoteCard._sb_open_ring.border_color = accent
	_NoteCard._sb_open_ring.set_corner_radius_all(mini(rad, maxi(10, int(pal.get("card_radius", 10)))) + 2)
	for m: ShaderMaterial in [_thumb_mat, _dark_thumb_mat]:
		m.set_shader_parameter("rad", float(mini(rad, maxi(10, int(pal.get("card_radius", 10))))))
	frame.call(_FolderCard._sb_normal, card_bg, border, bw, rad)
	frame.call(_FolderCard._sb_selected, sel_bg, accent, maxi(2, bw), rad)
	frame.call(_FolderCard._sb_drop, hover, accent, 2, rad)
	_FolderRow._ensure_shared_styles()
	frame.call(_FolderRow._sb_normal, Color(btn_bg, 0.0), border, 0, btn_rad)
	UiThemes.shape_bare_choice(_FolderRow._sb_selected, pal, false)
	if _choice_style == null:
		_choice_style = UiIcons.smooth_stylebox(StyleBoxFlat.new())
	UiThemes.shape_choice(_choice_style, pal)
	for b in _btn_layout + [btn_select_mode]:
		b.add_theme_stylebox_override("pressed", _choice_style)
		b.add_theme_stylebox_override("hover_pressed", _choice_style)
	if edge > 1 or built != "":
		# The panels have edges of their own; the bar between them is just space.
		_split.add_theme_stylebox_override("split_bar_background", StyleBoxEmpty.new())
	else:
		_split.remove_theme_stylebox_override("split_bar_background")
	frame.call(_FolderRow._sb_multi_selected, sel_bg, accent, 2, btn_rad)
	frame.call(_FolderRow._sb_hover, hover, accent, 2, btn_rad)
	for st in [prompt_popup.get_theme_stylebox("panel"), _drag_ghost.get_theme_stylebox("panel"), _assist.panel_style]:
		frame.call(st, pal.get("hud_bg", card_bg), border, maxi(1, bw), rad)
		(st as StyleBoxFlat).shadow_size = int(pal["shadow_size"]) if hard else 12
		(st as StyleBoxFlat).shadow_offset = pal["shadow_offset"] if hard else Vector2(0, 4)
		(st as StyleBoxFlat).shadow_color = pal["shadow_color"] if hard else Color(0, 0, 0, 0.18 if is_light else 0.4)
	(_drag_ghost.get_theme_stylebox("panel") as StyleBoxFlat).border_color = accent
	_assist.panel_style.content_margin_left = 16
	_assist.panel_style.content_margin_right = 10
	_assist.panel_style.content_margin_top = 8
	_assist.panel_style.content_margin_bottom = 8
	frame.call(bulk_action_bar.get_theme_stylebox("panel"), sel_bg, accent, bw, btn_rad)
	_search_edit.add_theme_color_override("font_color", text)
	apply_decorations_only(pal, show_decorations)


func apply_decorations_only(pal: Dictionary, show_decorations: bool = true) -> void:
	var whimsy := str(pal.get("whimsy", "")) if show_decorations else ""
	if _forest_moss_bg != null:
		var pat := UiThemes.pattern(pal) if show_decorations else null
		_forest_moss_bg.visible = whimsy == "pixel_forest" or pat != null
		_forest_moss_bg.texture = pat if pat != null else UiIcons.make_pixel_moss_texture()
		_forest_moss_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if pat != null and not pal.get("pixel", false) else CanvasItem.TEXTURE_FILTER_NEAREST
		_forest_moss_bg.stretch_mode = TextureRect.STRETCH_SCALE if UiThemes.pattern_fills(pal) else TextureRect.STRETCH_TILE
		_forest_moss_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if _theme_accent_bar != null:
		if whimsy == "retro_8bitdo":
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
		elif show_decorations and str(pal.get("surface", "")) in ["secession", "mucha_vine", "destijl_rule", "bokashi", "sunbeam", "sacred_arc", "aqua_sheen", "clock_plate", "reed_pen", "infinity_net"]:
			var surf := str(pal.get("surface", ""))
			var acc_hx := "#" + Color(pal.get("accent", Color.GOLD), 1.0).to_html(false)
			var brd_hx := "#" + Color(pal.get("border", Color.GRAY), 1.0).to_html(false)
			var svg_bar := ""
			var bar_h := 3
			match surf:
				"secession":
					bar_h = 4
					svg_bar = "<rect width=\"400\" height=\"4\" fill=\"%s\" fill-opacity=\".22\"/><rect x=\"0\" y=\"1\" width=\"400\" height=\"1.5\" fill=\"%s\" fill-opacity=\".75\"/><rect x=\"12\" y=\"0\" width=\"4\" height=\"4\" fill=\"%s\"/><rect x=\"384\" y=\"0\" width=\"4\" height=\"4\" fill=\"%s\"/>" % [brd_hx, acc_hx, acc_hx, acc_hx]
				"mucha_vine":
					bar_h = 3
					svg_bar = "<line x1=\"0\" y1=\"1.5\" x2=\"400\" y2=\"1.5\" stroke=\"%s\" stroke-opacity=\".55\" stroke-width=\"1\"/><circle cx=\"200\" cy=\"1.5\" r=\"1.5\" fill=\"%s\" fill-opacity=\".85\"/>" % [acc_hx, acc_hx]
				"destijl_rule":
					bar_h = 3
					svg_bar = "<rect width=\"400\" height=\"3\" fill=\"%s\"/><rect x=\"0\" width=\"72\" height=\"3\" fill=\"#d42020\"/><rect x=\"210\" width=\"24\" height=\"3\" fill=\"#f5cf1e\"/><rect x=\"340\" width=\"60\" height=\"3\" fill=\"#1c48b8\"/>" % brd_hx
				"bokashi":
					bar_h = 3
					svg_bar = "<rect width=\"400\" height=\"3\" fill=\"%s\" fill-opacity=\".45\"/><rect x=\"0\" width=\"12\" height=\"3\" fill=\"#b83226\"/>" % acc_hx
				"sunbeam":
					bar_h = 3
					svg_bar = "<rect width=\"400\" height=\"2\" fill=\"%s\" fill-opacity=\".28\"/><rect x=\"140\" width=\"120\" height=\"2\" fill=\"#e8b858\" fill-opacity=\".85\"/>" % brd_hx
				"sacred_arc":
					bar_h = 3
					svg_bar = "<rect width=\"400\" height=\"2\" fill=\"#3e76b8\" fill-opacity=\".42\"/><rect x=\"133\" width=\"134\" height=\"2\" fill=\"#e8926a\" fill-opacity=\".52\"/><rect x=\"267\" width=\"133\" height=\"2\" fill=\"#f2d878\" fill-opacity=\".55\"/>"
				"aqua_sheen":
					bar_h = 3
					svg_bar = "<rect width=\"400\" height=\"3\" fill=\"%s\" fill-opacity=\".35\"/><rect width=\"400\" height=\"1\" fill=\"#ffffff\" fill-opacity=\".5\"/>" % acc_hx
				"clock_plate":
					bar_h = 4
					svg_bar = "<rect width=\"400\" height=\"1\" fill=\"%s\" fill-opacity=\".65\"/><rect y=\"3\" width=\"400\" height=\"1\" fill=\"%s\" fill-opacity=\".45\"/>" % [acc_hx, brd_hx]
				"reed_pen":
					bar_h = 3
					svg_bar = "<path d=\"M0 2 Q50 0.5 100 2 T200 2 T300 2 T400 2\" fill=\"none\" stroke=\"%s\" stroke-opacity=\".55\" stroke-width=\"1.4\"/>" % acc_hx
				"infinity_net":
					bar_h = 3
					svg_bar = "<circle cx=\"20\" cy=\"1.5\" r=\"1.2\" fill=\"%s\"/><circle cx=\"60\" cy=\"1.5\" r=\"1.5\" fill=\"%s\"/><circle cx=\"110\" cy=\"1.5\" r=\"1\" fill=\"%s\"/><circle cx=\"170\" cy=\"1.5\" r=\"1.4\" fill=\"%s\"/><circle cx=\"240\" cy=\"1.5\" r=\"1.2\" fill=\"%s\"/><circle cx=\"310\" cy=\"1.5\" r=\"1.5\" fill=\"%s\"/><circle cx=\"370\" cy=\"1.5\" r=\"1\" fill=\"%s\"/>" % [acc_hx, acc_hx, acc_hx, acc_hx, acc_hx, acc_hx, acc_hx]
			var bar_img := Image.new()
			if bar_img.load_svg_from_string("<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"400\" height=\"%d\" viewBox=\"0 0 400 %d\">%s</svg>" % [bar_h, bar_h, svg_bar], 1.0) == OK:
				_theme_accent_bar.custom_minimum_size = Vector2(0, bar_h)
				_theme_accent_bar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				_theme_accent_bar.stretch_mode = TextureRect.STRETCH_SCALE
				_theme_accent_bar.texture = ImageTexture.create_from_image(bar_img)
				_theme_accent_bar.visible = true
			else:
				_theme_accent_bar.visible = false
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


# ---------------------------------------------------------------- Drag & drop, taps, scrolling

func _build_drag_ghost() -> void:
	_drag_ghost = PanelContainer.new()
	_drag_ghost.z_index = 120
	_drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.visible = false
	var gs := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	gs.content_margin_left = 10
	gs.content_margin_right = 14
	gs.content_margin_top = 8
	gs.content_margin_bottom = 8
	_drag_ghost.add_theme_stylebox_override("panel", gs)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_ghost.add_child(h)
	_drag_ghost_thumb = TextureRect.new()
	_drag_ghost_thumb.custom_minimum_size = Vector2(42, 56)
	_drag_ghost_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_drag_ghost_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_drag_ghost_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_drag_ghost_thumb)
	_drag_ghost_icon = UiIcons.make_icon_rect("file_text", 18.0)
	h.add_child(_drag_ghost_icon)
	_drag_ghost_label = Label.new()
	_drag_ghost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(_drag_ghost_label)
	add_child(_drag_ghost)


func _press_visual(down: bool) -> void:
	var c: Variant = _drag_candidate.get("node", null)
	if c is Control and is_instance_valid(c) and (c is _NoteCard or c is _FolderCard):
		Motion.press(c, down)


func _clear_browser_drag() -> void:
	if _drag_hold_timer != null:
		_drag_hold_timer.stop()
	_press_visual(false)
	_drag_candidate.clear()
	_drag_active = false
	_drag_hold_ready = false
	_drag_scrolling = false
	if _drag_ghost != null:
		_drag_ghost.visible = false
	if root_drop_zone != null:
		root_drop_zone.visible = false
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


# A touch on a card or row can still become a tap, a scroll, a drag (after a short hold)
# or, when held and released in place, its context menu.
func _begin_drag_candidate(payload: Dictionary, global_pos: Vector2, touch_idx: int) -> void:
	if not _drag_candidate.is_empty() and touch_idx != -1 and int(_drag_candidate.get("touch_idx", -1)) != touch_idx:
		return
	_clear_browser_drag()
	_drag_candidate = payload.duplicate()
	_drag_candidate["start_pos"] = global_pos
	_drag_candidate["cur_pos"] = global_pos
	_drag_candidate["touch_idx"] = touch_idx
	var in_tree: bool = payload.get("type", "") == "smart" or (payload.get("type", "") == "folder" and not payload.get("from_grid", false))
	var sc: Node = _tree_scroller if in_tree else _grid_scroller
	_drag_candidate["scroller"] = sc
	_drag_candidate["stops_fling"] = sc.is_flinging()
	sc.track_begin(global_pos)
	# With a mouse a row can be dragged at once; a finger needs to be able to scroll first.
	var needs_hold: bool = touch_idx != -1 or not in_tree
	_drag_candidate["needs_hold"] = needs_hold
	_drag_hold_ready = not needs_hold
	if not _drag_candidate["stops_fling"]:
		_press_visual(true)
	if needs_hold and payload.get("type", "") != "smart":
		_drag_hold_timer.start(NOTE_DRAG_HOLD_SEC)


func _activate_browser_drag(global_pos: Vector2) -> void:
	if _drag_active or _drag_candidate.is_empty():
		return
	var dtype := str(_drag_candidate.get("type", ""))
	if dtype in ["background", "smart"] or (dtype == "folder" and str(_drag_candidate.get("path", "")) == DEFAULT_FOLDER):
		return
	_drag_active = true
	var total := _selected_notes.size() + _selected_folders.size()
	var grabbed_selected := false
	if dtype == "note":
		grabbed_selected = _selected_notes.has(_note_key(_drag_candidate["folder"], _drag_candidate["title"]))
	else:
		grabbed_selected = _selected_folders.has(_drag_candidate["path"])
	if grabbed_selected and total > 1:
		dtype = "bulk"
		_drag_candidate["type"] = "bulk"
		_drag_candidate["folders"] = _selected_folders.keys()
		_drag_candidate["notes"] = _selected_notes.keys()
	var thumb: Variant = _drag_candidate.get("thumb", null)
	_drag_ghost_thumb.texture = thumb if thumb is Texture2D else null
	_drag_ghost_thumb.visible = _drag_ghost_thumb.texture != null
	_drag_ghost_icon.visible = not _drag_ghost_thumb.visible
	_drag_ghost_icon.texture = UiIcons.get_icon("file_text" if dtype == "note" else "folder", 18.0)
	match dtype:
		"bulk":
			_drag_ghost_label.text = "%d items" % total
		"note":
			_drag_ghost_label.text = str(_drag_candidate.get("title", ""))
		_:
			_drag_ghost_label.text = str(_drag_candidate.get("path", "")).get_file()
	_press_visual(false)
	_drag_ghost.reset_size()
	_drag_ghost.position = global_pos + Vector2(14, -30)
	_drag_ghost.visible = true
	Motion.pop_in(_drag_ghost)
	if _is_compact_layout and not _portrait_folders_open:
		_portrait_folders_open = true
		_update_responsive_layout()
	root_drop_zone.visible = _can_accept_browser_drop(root_drop_zone, _drag_candidate)


func _on_drag_hold_timeout() -> void:
	if _drag_candidate.is_empty() or _drag_scrolling or _drag_active:
		return
	var cur_pos: Vector2 = _drag_candidate.get("cur_pos", Vector2.ZERO)
	var start_pos: Vector2 = _drag_candidate.get("start_pos", cur_pos)
	if cur_pos.distance_to(start_pos) > DRAG_THRESHOLD_PX:
		return
	_drag_hold_ready = true
	Motion.buzz(12)


func _can_accept_browser_drop(target: Control, payload: Dictionary) -> bool:
	if target == null or not is_instance_valid(target) or payload.is_empty():
		return false
	var dtype := str(payload.get("type", ""))
	var folders: Array = [payload["path"]] if dtype == "folder" else payload.get("folders", [])
	var notes: Array = [_note_key(payload["folder"], payload["title"])] if dtype == "note" else payload.get("notes", [])
	if target == root_drop_zone:
		return notes.is_empty() and folders.any(func(f): return str(f).contains("/"))
	if not (target is _FolderRow or target is _FolderCard):
		return false
	var dst: String = target.folder_path
	for f in folders:
		if dst == f or dst.begins_with(str(f) + "/"):
			return false
	if dtype == "folder":
		return str(payload["path"]).get_base_dir() != dst
	return not folders.is_empty() or notes.any(func(k): return str(k).get_base_dir() != dst)


func _find_browser_drop_target(global_pos: Vector2, payload: Dictionary) -> Control:
	var cands: Array = [root_drop_zone] if root_drop_zone.visible else []
	if _left_panel.visible:
		cands.append_array(_folder_rows)
	cands.append_array(_folder_cards)
	for c in cands:
		if is_instance_valid(c) and (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().has_point(global_pos):
			if _can_accept_browser_drop(c, payload):
				return c
	return null


func _update_browser_drag(global_pos: Vector2) -> void:
	_drag_candidate["cur_pos"] = global_pos
	var start_pos: Vector2 = _drag_candidate.get("start_pos", global_pos)
	if not _drag_active:
		if not _drag_hold_ready:
			if not _drag_scrolling and global_pos.distance_to(start_pos) >= DRAG_THRESHOLD_PX:
				_drag_hold_timer.stop()
				_drag_scrolling = true
				_press_visual(false)
			if _drag_scrolling:
				_drag_candidate["scroller"].track(global_pos)
				get_viewport().set_input_as_handled()
			return
		if global_pos.distance_to(start_pos) < DRAG_THRESHOLD_PX:
			return
		_activate_browser_drag(global_pos)
		if not _drag_active:
			return
	_drag_ghost.position = global_pos + Vector2(14, -30)
	_set_drag_hover_target(_find_browser_drop_target(global_pos, _drag_candidate))
	# Near the top or bottom edge the list under the finger scrolls along.
	for sc: ScrollContainer in [_tree_scroll, notes_scroll]:
		var r := sc.get_global_rect()
		if sc.is_visible_in_tree() and r.has_point(global_pos):
			if global_pos.y < r.position.y + 44.0:
				sc.scroll_vertical -= 9
			elif global_pos.y > r.end.y - 44.0:
				sc.scroll_vertical += 9
	get_viewport().set_input_as_handled()


func _finish_browser_drag(global_pos: Vector2) -> void:
	var payload := _drag_candidate.duplicate()
	var was_active := _drag_active
	var was_scrolling := _drag_scrolling
	var was_held := _drag_hold_ready and bool(payload.get("needs_hold", false))
	var target := _find_browser_drop_target(global_pos, payload) if was_active else null
	_clear_browser_drag()
	if payload.is_empty():
		return
	if was_scrolling:
		payload["scroller"].release()
		get_viewport().set_input_as_handled()
		return
	if bool(payload.get("stops_fling", false)) and not was_active:
		return
	var dtype := str(payload.get("type", ""))
	if was_active:
		get_viewport().set_input_as_handled()
		_close_portrait_sidebar()
		if target == null:
			return
		var dst: String = "" if target == root_drop_zone else target.folder_path
		if dtype == "folder":
			move_folder(str(payload["path"]), dst)
		elif dtype == "note":
			_move_mixed_selection_to(dst, [], [_note_key(payload["folder"], payload["title"])])
		else:
			_move_mixed_selection_to(dst, payload["folders"], payload["notes"])
		return
	if was_held:
		match dtype:
			"note":
				_open_note_context_menu(payload["folder"], payload["title"], Rect2(global_pos, Vector2.ZERO))
			"folder":
				_open_folder_context_menu(payload["path"], Rect2(global_pos, Vector2.ZERO))
			"background":
				_open_grid_context_menu(global_pos)
		return

	var ctrl := Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META)
	var shift := Input.is_key_pressed(KEY_SHIFT)
	match dtype:
		"note":
			if _multi_select_mode or ctrl or shift:
				_handle_note_multi_select_click(_note_key(payload["folder"], payload["title"]), shift)
			else:
				_clear_multi_selection(true)
				_open_note(payload["folder"], payload["title"])
		"folder":
			if _multi_select_mode or ctrl:
				_handle_folder_multi_select_click(payload["path"])
			else:
				_open_folder(payload["path"])
				_close_portrait_sidebar()
		"smart":
			_set_view(payload["view"])
			_close_portrait_sidebar()
		"background":
			if _search_edit.has_focus():
				_search_edit.release_focus()


func _to_screen(p: Vector2) -> Vector2:
	var w := get_window()
	return p if w == null or w.gui_embed_subwindows else get_viewport().get_screen_transform() * p


# ---------------------------------------------------------------- Layout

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

	var top_pad := 8.0 if compact else 14.0
	if OS.get_name() in ["iOS", "Android"]:
		var win := get_window()
		var sf := win.content_scale_factor if win != null else 1.0
		top_pad += maxf(0.0, float(DisplayServer.get_display_safe_area().position.y) / maxf(1.0, sf))
	var h_pad := 8.0 if compact else 16.0
	_modal_card_style.content_margin_left = h_pad
	_modal_card_style.content_margin_right = h_pad
	_modal_card_style.content_margin_top = top_pad
	_modal_card_style.content_margin_bottom = h_pad
	var rp := 10.0 if compact else 16.0
	_right_panel_style.set_content_margin_all(rp)

	# Narrow windows and split screen: search gets its own row, buttons keep only the icon.
	var narrow := sz.x < 900.0
	var want_parent := _header_second if narrow else _header_row
	if _search_box.get_parent() != want_parent:
		_search_box.get_parent().remove_child(_search_box)
		want_parent.add_child(_search_box)
		if want_parent == _header_row:
			_header_row.move_child(_search_box, _btn_sync_manager.get_index())
	_header_second.visible = narrow
	_search_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	_search_box.custom_minimum_size.x = 0.0 if narrow else clampf(sz.x * 0.27, 240.0, 420.0)
	btn_select_mode.text = "" if narrow else "Select"
	btn_select_mode.custom_minimum_size.x = TOUCH if narrow else 94.0
	_btn_new.text = "" if sz.x < 560.0 else "New Note"
	_btn_new.custom_minimum_size.x = TOUCH if sz.x < 560.0 else 124.0

	if compact:
		_left_panel.custom_minimum_size.x = 0.0
		_left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_left_panel.visible = _portrait_folders_open
		_right_panel.visible = not _portrait_folders_open
	else:
		_left_panel.custom_minimum_size.x = 220.0
		_left_panel.size_flags_horizontal = Control.SIZE_FILL
		_left_panel.visible = not bool(_meta.get("sidebar_hidden", false))
		_right_panel.visible = true
	_update_grid_columns()


func _update_grid_columns() -> void:
	if notes_scroll == null or notes_grid == null:
		return
	var avail := notes_scroll.size.x
	if avail <= 10.0:
		avail = maxf(300.0, size.x - (32.0 if _is_compact_layout else 320.0))
	avail -= 14.0       # scroll bar
	var layout := _get_layout()
	var gap := 10.0 if avail < 480.0 else 18.0
	var want := (214.0 if layout == "large" else 146.0) * Tuning.nb_size
	var cols := maxi(1 if Tuning.nb_size > 1.25 else (2 if layout == "large" else 3), int(floor((avail + gap) / (want + gap))))
	if layout == "list":
		cols = 1
		gap = 4.0
	# Cards share the whole width, so there is never a ragged gap on the right.
	var card_w := floorf((avail - gap * float(cols - 1)) / float(cols))
	if layout != "list":
		card_w = minf(card_w, want * 1.35)
	notes_grid.columns = cols
	notes_grid.add_theme_constant_override("h_separation", int(gap))
	notes_grid.add_theme_constant_override("v_separation", int(gap))
	for pg: GridContainer in _part_grids:
		pg.columns = cols
		pg.add_theme_constant_override("h_separation", int(gap))
		pg.add_theme_constant_override("v_separation", int(gap))
	var fcols := maxi(2, int(floor((avail + 10.0) / 232.0)))
	_folders_grid.columns = fcols
	_folders_grid.add_theme_constant_override("h_separation", 10)
	_folders_grid.add_theme_constant_override("v_separation", 10)
	var fw := floorf((avail - 10.0 * float(fcols - 1)) / float(fcols))
	for fc in _folder_cards:
		if is_instance_valid(fc):
			fc.custom_minimum_size.x = minf(fw, 320.0)
	if not is_equal_approx(_current_card_w, card_w):
		_current_card_w = card_w
		for nc in _card_by_key.values():
			if is_instance_valid(nc):
				nc.apply_card_width(card_w)
	var ts := _NoteCard.thumb_size(card_w, layout)
	_thumb_mat.set_shader_parameter("sz", ts)
	_dark_thumb_mat.set_shader_parameter("card", ts)
	_thumb_part = clampf(ts.y / ts.x * float(PREVIEW_W) / float(PREVIEW_H), 0.1, 1.0)
	if is_inside_tree():
		get_tree().call_group("note_previews", "queue_redraw")
	# Lower ones show only the top of the page.
	_thumb_mat.set_shader_parameter("part", clampf(ts.y / ts.x * float(PREVIEW_W) / float(PREVIEW_H), 0.1, 1.0))
	_on_grid_scrolled()


# Only cards near the visible part hold a preview; the rest give theirs back. Memory use then
# depends on the size of the screen and not on the number of notes.
func _on_grid_scrolled() -> void:
	if not visible or notes_grid == null:
		return
	if _preview_scroll == -1:
		_preview_scroll = 1
		_update_visible_previews.call_deferred()


func _update_visible_previews() -> void:
	_preview_scroll = -1
	if not visible:
		return
	var h := maxf(200.0, notes_scroll.size.y)
	var top := float(notes_scroll.scroll_vertical) - (0.0 if _parts_on else notes_grid.position.y)
	for card: _NoteCard in _card_by_key.values():
		if not is_instance_valid(card):
			continue
		var y := card.position.y
		if _parts_on:
			y += (card.get_parent() as Control).position.y + _parts_box.position.y
		var near := y + card.size.y > top - h * 0.6 and y < top + h * 1.6
		if near and not card.wants_preview:
			card.wants_preview = true
			card.set_preview_texture(request_card_preview(card.folder_path, card.note_title, card, true))
		elif card.wants_preview and (y + card.size.y < top - h * 2.0 or y > top + h * 3.0):
			card.wants_preview = false
			card.set_preview_texture(_get_preview_placeholder())
			_preview_card_map.erase(get_note_path(card.folder_path, card.note_title))
	_update_preview_process_state()


func _needs_more_cards() -> bool:
	if _pending_card_infos.is_empty():
		return false
	var box: Control = _parts_box if _parts_on else notes_grid
	return box.position.y + box.size.y < float(notes_scroll.scroll_vertical) + notes_scroll.size.y * 3.0


func _sync_paste_button() -> void:
	pass   # The menus look at the clipboard when they open.


# ---------------------------------------------------------------- Dialog

func _build_prompt_popup() -> void:
	_prompt_dim = ColorRect.new()
	_prompt_dim.color = Color(0, 0, 0, 0.38)
	_prompt_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_prompt_dim.visible = false
	_prompt_dim.z_index = 70
	_prompt_dim.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			_hide_prompt_popup()
	)
	add_child(_prompt_dim)
	prompt_popup = PanelContainer.new()
	prompt_popup.custom_minimum_size = Vector2(380, 0)
	prompt_popup.visible = false
	prompt_popup.z_index = 71
	var st := UiIcons.smooth_stylebox(StyleBoxFlat.new())
	st.set_content_margin_all(18)
	prompt_popup.add_theme_stylebox_override("panel", st)
	add_child(prompt_popup)
	Motion.attach_popup(prompt_popup)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	prompt_popup.add_child(pv)
	lbl_prompt_title = Label.new()
	lbl_prompt_title.add_theme_font_size_override("font_size", 18)
	pv.add_child(lbl_prompt_title)
	_prompt_text = Label.new()
	_prompt_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_text.modulate.a = 0.75
	_prompt_text.add_theme_font_size_override("font_size", 14)
	pv.add_child(_prompt_text)
	prompt_line_edit = LineEdit.new()
	prompt_line_edit.custom_minimum_size = Vector2(0, 44)
	prompt_line_edit.clear_button_enabled = true
	prompt_line_edit.text_submitted.connect(func(_t: String): _confirm_prompt())
	prompt_line_edit.text_changed.connect(func(t: String): _prompt_ok.disabled = t.strip_edges() == "")
	pv.add_child(prompt_line_edit)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_END
	btns.add_theme_constant_override("separation", 8)
	pv.add_child(btns)
	var b_cancel := Button.new()
	b_cancel.text = "Cancel"
	b_cancel.custom_minimum_size = Vector2(92, 44)
	b_cancel.focus_mode = Control.FOCUS_NONE
	b_cancel.pressed.connect(_hide_prompt_popup)
	btns.add_child(b_cancel)
	_prompt_ok = Button.new()
	_prompt_ok.custom_minimum_size = Vector2(108, 44)
	_prompt_ok.focus_mode = Control.FOCUS_NONE
	_prompt_ok.pressed.connect(_confirm_prompt)
	btns.add_child(_prompt_ok)


func _confirm_prompt() -> void:
	var val := prompt_line_edit.text.strip_edges()
	if prompt_line_edit.visible and val == "":
		return
	var cb := prompt_action_callable
	_hide_prompt_popup()
	if cb.is_valid():
		cb.call(val)


func _hide_prompt_popup() -> void:
	if prompt_popup != null:
		prompt_popup.visible = false
		_prompt_dim.visible = false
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


func prompt_user(dialog_title: String, default_text: String, on_confirm: Callable, ok_text := "OK", placeholder := "") -> void:
	_ensure_ui_built()
	lbl_prompt_title.text = dialog_title.trim_suffix(":")
	_prompt_text.visible = false
	prompt_line_edit.visible = true
	prompt_line_edit.text = default_text
	prompt_line_edit.placeholder_text = placeholder
	_prompt_ok.text = ok_text
	_prompt_ok.disabled = default_text.strip_edges() == ""
	prompt_action_callable = on_confirm
	_show_prompt()
	prompt_line_edit.grab_focus()
	prompt_line_edit.select_all()


func confirm_user(dialog_title: String, text: String, ok_text: String, on_confirm: Callable) -> void:
	_ensure_ui_built()
	lbl_prompt_title.text = dialog_title
	_prompt_text.text = text
	_prompt_text.visible = true
	prompt_line_edit.visible = false
	_prompt_ok.text = ok_text
	_prompt_ok.disabled = false
	prompt_action_callable = func(_v: String): on_confirm.call()
	_show_prompt()


func _show_prompt() -> void:
	_prompt_dim.visible = true
	Motion.fade_in(_prompt_dim, Motion.QUICK)
	prompt_popup.visible = true
	prompt_popup.reset_size()
	_update_prompt_popup_position()
	call_deferred("_update_prompt_popup_position")
	_update_preview_process_state()


# ---------------------------------------------------------------- Selecting several items
# Selected notes are stored by key ("folder/title"), so a selection also works in views
# that show notes from several folders.

func _key_folder(key: String) -> String:
	return key.get_base_dir()


func _notes_by_folder(keys: Array) -> Dictionary:
	var out := {}
	for k in keys:
		var f := _key_folder(str(k))
		if not out.has(f):
			out[f] = []
		out[f].append(str(k).get_file())
	return out


func _toggle_multi_select_mode(enabled: bool) -> void:
	_multi_select_mode = enabled
	if btn_select_mode != null:
		btn_select_mode.set_pressed_no_signal(enabled)
	if not enabled:
		_clear_multi_selection(false)
	_sync_select_marks()
	_update_bulk_action_bar()


func _sync_select_marks() -> void:
	for k in _card_by_key:
		if is_instance_valid(_card_by_key[k]):
			_card_by_key[k].set_select_state(_multi_select_mode, _selected_notes.has(k))
	for f in _folder_card_by_path:
		if is_instance_valid(_folder_card_by_path[f]):
			_folder_card_by_path[f].set_select_state(_multi_select_mode, _selected_folders.has(f))
	for f in _folder_row_by_path:
		if is_instance_valid(_folder_row_by_path[f]):
			_folder_row_by_path[f].set_multi_selected(_selected_folders.has(f))


func _clear_multi_selection(exit_mode: bool = false) -> void:
	if exit_mode:
		_multi_select_mode = false
		if btn_select_mode != null:
			btn_select_mode.set_pressed_no_signal(false)
	_last_selected_note_key = ""
	_selected_notes.clear()
	_selected_folders.clear()
	_sync_select_marks()
	_update_bulk_action_bar()


func _handle_note_multi_select_click(key: String, shift_range: bool) -> void:
	_multi_select_mode = true
	btn_select_mode.set_pressed_no_signal(true)
	var i0 := _displayed_note_keys.find(_last_selected_note_key)
	var i1 := _displayed_note_keys.find(key)
	if shift_range and i0 != -1 and i1 != -1:
		for idx in range(mini(i0, i1), maxi(i0, i1) + 1):
			_selected_notes[_displayed_note_keys[idx]] = true
	elif _selected_notes.has(key):
		_selected_notes.erase(key)
	else:
		_selected_notes[key] = true
	_last_selected_note_key = key
	_sync_select_marks()
	_update_bulk_action_bar()


func _handle_folder_multi_select_click(folder_path: String) -> void:
	var clean := sanitize_folder_path(folder_path)
	if clean == "":
		return
	_multi_select_mode = true
	btn_select_mode.set_pressed_no_signal(true)
	if _selected_folders.has(clean):
		_selected_folders.erase(clean)
	else:
		_selected_folders[clean] = true
	_sync_select_marks()
	_update_bulk_action_bar()


func _all_selected() -> bool:
	if _displayed_note_keys.is_empty() and _displayed_subfolders.is_empty():
		return false
	return _displayed_note_keys.all(func(k): return _selected_notes.has(k)) and _displayed_subfolders.all(func(f): return _selected_folders.has(f))


func _on_bulk_select_all_pressed() -> void:
	if _all_selected():
		_clear_multi_selection(false)
		return
	for fp in _displayed_subfolders:
		_selected_folders[fp] = true
	for k in _displayed_note_keys:
		_selected_notes[k] = true
	_sync_select_marks()
	_update_bulk_action_bar()


static func _count_text(folders: int, notes: int) -> String:
	var parts := PackedStringArray()
	if folders > 0:
		parts.append("%d folder%s" % [folders, "" if folders == 1 else "s"])
	if notes > 0:
		parts.append("%d note%s" % [notes, "" if notes == 1 else "s"])
	return " and ".join(parts)


func _update_bulk_action_bar() -> void:
	if bulk_action_bar == null:
		return
	var n := _selected_notes.size()
	var f := _selected_folders.size()
	var was := bulk_action_bar.visible
	bulk_action_bar.visible = _multi_select_mode or n + f > 0
	if not bulk_action_bar.visible:
		return
	if not was:
		Motion.fade_in(bulk_action_bar, Motion.QUICK)
	lbl_bulk_count.text = "Tap what you want to select" if n + f == 0 else _count_text(f, n) + " selected"
	btn_bulk_all.text = "Select None" if _all_selected() else "Select All"
	var movable: bool = n > 0 or _selected_folders.keys().any(func(p): return p != DEFAULT_FOLDER)
	btn_bulk_copy.disabled = n + f == 0
	btn_bulk_duplicate.disabled = n + f == 0
	btn_bulk_export.disabled = n + f == 0
	btn_bulk_move.disabled = not movable
	btn_bulk_delete.disabled = not movable


func _on_bulk_copy_pressed() -> void:
	if _selected_folders.is_empty() and _selected_notes.is_empty():
		return
	var items: Array[Dictionary] = []
	for f in _dedupe_nested_folders(_selected_folders.keys()):
		items.append({"type": "folder", "path": f})
	for k in _selected_notes:
		items.append({"type": "note", "folder": _key_folder(k), "title": str(k).get_file()})
	_clipboard_items = items
	_clipboard_note.clear()
	show_status_message("Copied " + _count_text(items.size() - _selected_notes.size(), _selected_notes.size()))


func _on_bulk_duplicate_pressed() -> void:
	var nf := 0
	var nn := 0
	for fp in _dedupe_nested_folders(_selected_folders.keys()):
		if duplicate_folder_to(fp, fp.get_base_dir(), false) != "":
			nf += 1
	for k in _selected_notes.keys():
		if duplicate_note_to(_key_folder(k), str(k).get_file(), _key_folder(k), false) != "":
			nn += 1
	if nf + nn == 0:
		return
	local_files_changed.emit()
	_clear_multi_selection(true)
	refresh_dialog(true)
	show_status_message("Duplicated " + _count_text(nf, nn))


func _move_mixed_selection_to(dst_folder: String, folders: Array, note_keys: Array) -> void:
	var dst := "" if dst_folder.strip_edges() == "" else sanitize_folder_path(dst_folder)
	var moved: Array = []        # for "Undo": [from folder, new title]
	if dst != "":
		var groups := _notes_by_folder(note_keys)
		for f in groups:
			if f != dst:
				for m in move_notes_bulk(f, groups[f], dst):
					moved.append([f, m["new_title"]])
	var moved_folders := 0
	for fp in _dedupe_nested_folders(folders):
		if fp != DEFAULT_FOLDER and dst != fp and not dst.begins_with(fp + "/") and move_folder(fp, dst) != "":
			moved_folders += 1
	_clear_multi_selection(true)
	refresh_dialog(true)
	if moved_folders + moved.size() == 0:
		return
	var msg := "Moved"
	if moved_folders == 0:
		_assist.notify_user(msg, "Undo", func():
			for m in moved:
				move_note(dst, m[1], m[0])
			refresh_dialog(true)
		)


func _on_bulk_delete_pressed() -> void:
	_delete_with_undo(_selected_folders.keys(), _selected_notes.keys())


func _open_bulk_move_menu() -> void:
	if _selected_notes.is_empty() and _selected_folders.is_empty():
		return
	bulk_move_menu.clear()
	var sel_folders := _dedupe_nested_folders(_selected_folders.keys())
	if _selected_notes.is_empty() and sel_folders.any(func(f): return f.contains("/")):
		bulk_move_menu.add_item("Top level", 0)
		bulk_move_menu.set_item_metadata(0, "")
	var from := _notes_by_folder(_selected_notes.keys())
	for f in get_all_folders():
		if sel_folders.any(func(s): return f == s or f.begins_with(s + "/")):
			continue
		if sel_folders.is_empty() and from.size() == 1 and from.has(f):
			continue
		var i := bulk_move_menu.item_count
		bulk_move_menu.add_icon_item(UiIcons.get_icon("folder", 16.0), f.get_file(), i)
		bulk_move_menu.set_item_indent(i, f.count("/"))
		bulk_move_menu.set_item_metadata(i, f)
	if bulk_move_menu.item_count == 0:
		bulk_move_menu.add_item("There is no other folder yet", 0)
		bulk_move_menu.set_item_disabled(0, true)
	bulk_move_menu.max_size = Vector2i(420, int(get_viewport_rect().size.y * 0.7))
	_popup_menu_below(bulk_move_menu, btn_bulk_move)


func _on_bulk_move_folder_id(id: int) -> void:
	var idx := bulk_move_menu.get_item_index(id)
	if idx != -1:
		_move_mixed_selection_to(str(bulk_move_menu.get_item_metadata(idx)), _selected_folders.keys(), _selected_notes.keys())


# ---------------------------------------------------------------- Deleting, and getting it back

func show_status_message(msg: String, is_error: bool = false) -> void:
	# What worked can be seen in the list.
	if is_error and _assist != null and visible:
		_assist.notify_user(msg)


func _delete_with_undo(folders: Array, note_keys: Array) -> void:
	var before := _trash_buckets()
	var nn := 0
	var groups := _notes_by_folder(note_keys)
	for f in groups:
		nn += delete_notes_bulk(f, groups[f])
	var nf := 0
	for fp in _dedupe_nested_folders(folders):
		if fp != DEFAULT_FOLDER and delete_folder(fp):
			nf += 1
	_clear_multi_selection(true)
	refresh_dialog(true)
	if nn + nf == 0:
		return
	var added: Array = []
	for b in _trash_buckets():
		if not before.has(b):
			added.append(b)
	_assist.notify_user("Deleted", "Undo", func():
		for b in added:
			_restore_bucket(b)
		_after_restore()
	)


func _trash_buckets() -> Array:
	var d := DirAccess.open(_trash_root())
	return Array(d.get_directories()) if d != null else []


# Every deleted thing sits in its own folder "<time>_<name>" together with a note of where
# it came from.
func _read_bucket(bucket: String) -> Dictionary:
	var dir := _trash_root() + "/" + bucket
	var d := DirAccess.open(dir)
	if d == null:
		return {}
	var item := ""
	var is_dir := false
	for f in d.get_files():
		if f != "origin.txt" and not f.begins_with("."):
			item = f
	for s in d.get_directories():
		item = s
		is_dir = true
	if item == "":
		return {}
	var origin := FileAccess.get_file_as_string(dir + "/origin.txt").strip_edges() if FileAccess.file_exists(dir + "/origin.txt") else ""
	return {"bucket": bucket, "item": item, "is_dir": is_dir, "origin": origin, "time": float(bucket.get_slice("_", 0))}


func _restore_bucket(bucket: String) -> String:
	var b := _read_bucket(bucket)
	if b.is_empty():
		return ""
	var item: String = b["item"]
	var parent: String = str(b["origin"]).get_base_dir() if b["origin"] != "" else ("" if b["is_dir"] and not item.ends_with("_assets") else DEFAULT_FOLDER)
	var dst_dir := notebooks_root if parent == "" else get_folder_dir(parent)
	DirAccess.make_dir_recursive_absolute(dst_dir)
	var src := _trash_root() + "/" + bucket + "/" + item
	var dst := dst_dir + "/" + item
	if not b["is_dir"]:
		var title := item.trim_suffix(".json")
		var final := _unique_note_title(parent, title)
		# Attachments were deleted a moment later into their own bucket; bring them along.
		for other in _trash_buckets():
			var o := _read_bucket(other)
			if not o.is_empty() and o["item"] == title.validate_filename() + "_assets" and str(o["origin"]).get_base_dir() == str(b["origin"]).get_base_dir() and absf(o["time"] - b["time"]) <= 5.0:
				var from: String = _trash_root() + "/" + other + "/" + o["item"]
				var to := get_note_assets_dir(parent, final)
				# After a sync the folder may still be there: then the files go into it.
				if _move_dir(from, to) or _copy_dir_recursive(from, to):
					_remove_dir_recursive(_trash_root() + "/" + other)
				break
		dst = get_note_path(parent, final)
		if DirAccess.rename_absolute(src, dst) != OK:
			return ""
		if final != title:
			_rewrite_note_json_metadata(dst, parent, title, final)
		invalidate_preview(parent, final)
		ensure_note_created(parent, final)
		_remove_dir_recursive(_trash_root() + "/" + bucket)
		return final
	if DirAccess.dir_exists_absolute(dst):
		if item.ends_with("_assets"):
			return ""
		dst = dst_dir + "/" + _unique_paste_folder_name(parent, item).get_file()
	if not _move_dir(src, dst):
		return ""
	_remove_dir_recursive(_trash_root() + "/" + bucket)
	return dst.get_file()


func _after_restore() -> void:
	_all_notes_valid = false
	refresh_dialog(true)
	local_files_changed.emit()


func _trash_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b in _trash_buckets():
		var e := _read_bucket(b)
		if not e.is_empty() and not (e["is_dir"] and str(e["item"]).ends_with("_assets")):
			out.append(e)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["time"] > b["time"])
	return out


func _confirm_empty_trash() -> void:
	confirm_user("Empty Recently Deleted?", "Everything in it is deleted for good. This cannot be undone.", "Delete All", func():
		for b in _trash_buckets():
			_purge_trash_bucket(_trash_root() + "/" + b)
		refresh_dialog(false)
	)


func _rebuild_trash_list() -> void:
	for c in _trash_box.get_children():
		_trash_box.remove_child(c)
		c.queue_free()
	for e in _trash_entries():
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _FolderCard._sb_normal)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		row.add_child(h)
		h.add_child(_FolderGlyph.new(22.0) if e["is_dir"] else UiIcons.make_icon_rect("file_text", 20.0))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(v)
		var t := Label.new()
		t.text = str(e["item"]).trim_suffix(".json")
		t.clip_text = true
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(t)
		var s := Label.new()
		var from: String = str(e["origin"]).get_base_dir()
		s.text = "Deleted " + format_when(e["time"]) + ("" if from == "" else "  ·  from " + from.replace("/", " / "))
		s.modulate.a = 0.6
		s.add_theme_font_size_override("font_size", 12)
		v.add_child(s)
		var b := _flat_btn("undo", "Put it back where it was", func():
			var res := _restore_bucket(e["bucket"])
			_after_restore()
			show_status_message("Restored \"%s\"" % res if res != "" else "Can't restore", res == "")
		, 16.0, "Restore")
		h.add_child(b)
		_trash_box.add_child(row)


# ---------------------------------------------------------------- Refresh

func refresh_dialog(rebuild_tree: bool = true, rescan: bool = true) -> void:
	if folder_tree_box == null or notes_grid == null:
		return
	_clear_browser_drag()
	_load_meta()
	ensure_notebooks_structure()
	_read_index(false)
	if rescan:
		_all_notes_valid = false
	_find_practice()
	if not DirAccess.dir_exists_absolute(get_folder_dir(selected_manager_notebook)):
		var all_f := get_all_folders()
		_set_selected_folder(all_f[0] if not all_f.is_empty() else DEFAULT_FOLDER, true)
	if rebuild_tree or _folder_rows.is_empty():
		_rebuild_folder_tree()
	else:
		_update_folder_tree_selection()
	_rebuild_notes_grid()


func _rebuild_folder_tree() -> void:
	if folder_tree_box == null:
		return
	_folder_rows.clear()
	_folder_row_by_path.clear()
	for c in folder_tree_box.get_children():
		folder_tree_box.remove_child(c)
		c.queue_free()
	for tf in get_direct_subfolders(""):
		_add_folder_tree_rows(tf, 0)
	_update_folder_tree_selection()


func _add_folder_tree_rows(folder_path: String, depth: int) -> void:
	var children := get_direct_subfolders(folder_path)
	var collapsed := is_folder_collapsed(folder_path)
	var row := _FolderRow.new(self, folder_path, depth, not children.is_empty(), collapsed)
	folder_tree_box.add_child(row)
	_folder_rows.append(row)
	_folder_row_by_path[folder_path] = row
	if not collapsed:
		for ch in children:
			_add_folder_tree_rows(ch, depth + 1)


func _update_tree_highlights() -> void:
	for row in _folder_rows:
		if is_instance_valid(row):
			row.set_selected(_is_folder_view() and row.folder_path == selected_manager_notebook)
			row.set_multi_selected(_selected_folders.has(row.folder_path))
	for r in _smart_rows:
		r.set_selected(_search == "" and _view == r.view)


func _update_folder_tree_selection() -> void:
	var counts := {}
	var pinned := 0
	var ask := 0
	var any := false
	var all_notes := get_all_notes()
	for n in all_notes:
		counts[n["folder"]] = int(counts.get(n["folder"], 0)) + 1
		if n["pinned"]:
			pinned += 1
		if _practice.has(n["path"]):
			any = true
			ask += Practice.count_due(_practice[n["path"]])
	for row in _folder_rows:
		if is_instance_valid(row):
			row.set_selected(_is_folder_view() and row.folder_path == selected_manager_notebook)
			row.set_multi_selected(_selected_folders.has(row.folder_path))
			row.set_count(int(counts.get(row.folder_path, 0)))
	for r in _smart_rows:
		if r.view == VIEW_PRACTICE:
			r.visible = any or _view == VIEW_PRACTICE
	var smart := {VIEW_PRACTICE: ask, VIEW_ALL: all_notes.size(), VIEW_RECENT: 0, VIEW_PINNED: pinned, VIEW_TRASH: _trash_entries().size()}
	for r in _smart_rows:
		r.set_selected(_search == "" and _view == r.view)
		r.set_count(smart[r.view])

func _update_header(notes: int, subs: int) -> void:
	for c in _crumbs.get_children():
		_crumbs.remove_child(c)
		c.queue_free()
	var title := selected_manager_notebook.get_file()
	if _search != "":
		title = "Results for \"%s\"" % _search_edit.text.strip_edges()
	elif _view != "":
		title = {VIEW_ALL: "All Notes", VIEW_RECENT: "Recent", VIEW_PINNED: "Pinned", VIEW_PRACTICE: "Practice", VIEW_TRASH: "Recently Deleted"}[_view]
	_lbl_title.text = title
	_title_glyph.visible = _is_folder_view()
	_title_glyph.set_color(get_folder_color(selected_manager_notebook))
	var nested := _is_folder_view() and selected_manager_notebook.contains("/")
	_crumbs.visible = nested
	if nested:
		var path := ""
		var parts := selected_manager_notebook.split("/")
		for i in parts.size() - 1:
			path = parts[i] if path == "" else path + "/" + parts[i]
			var b := Button.new()
			b.flat = true
			b.text = parts[i]
			b.focus_mode = Control.FOCUS_NONE
			b.add_theme_font_size_override("font_size", 14)
			b.modulate.a = 0.75
			b.custom_minimum_size = Vector2(0, 32)
			b.pressed.connect(_open_folder.bind(path))
			_crumbs.add_child(b)
			_crumbs.add_child(UiIcons.make_icon_rect("chevron_right", 12.0, Color(1, 1, 1, 0.5)))
	var trash := _view == VIEW_TRASH and _search == ""
	if trash:
		var t := _trash_box.get_child_count()
		_lbl_count.text = "%d item%s. The oldest are removed once there are more than %d." % [t, "" if t == 1 else "s", int(Tuning.trash_keep)]
	else:
		var cnt := _count_text(subs, notes)
		_lbl_count.text = cnt if cnt != "" else "Empty"
	_btn_empty_trash.visible = trash and _trash_box.get_child_count() > 0
	_btn_sort.visible = not trash and _view != VIEW_RECENT
	for s in SORTS:
		if s[0] == get_sort_mode():
			_btn_sort.text = s[1]
	for i in 3:
		_btn_layout[i].visible = not trash
		_btn_layout[i].set_pressed_no_signal(LAYOUTS[i] == _get_layout())


func _show_empty_state(show: bool) -> void:
	_empty_box.visible = show
	if not show:
		return
	var icon := "file_text"
	var btn := "New Note"
	if _search != "":
		icon = "search"
		_empty_title.text = "Nothing found"
		_empty_text.text = "Search looks at names, folders, typed text, PDFs and handwriting your iPad has read."
		btn = "Clear Search"
	elif _view == VIEW_PINNED:
		icon = "pin"
		_empty_title.text = "No pinned notes"
		_empty_text.text = "Hold a note and choose Pin to keep it here."
		btn = ""
	elif _view == VIEW_PRACTICE:
		icon = "cards"
		_empty_title.text = "Nothing to practice"
		_empty_text.text = "Cover answers with tape and start Practice in All Tools."
		btn = ""
	elif _view == VIEW_TRASH:
		icon = "trash"
		_empty_title.text = "Nothing deleted"
		_empty_text.text = "Deleted notes and folders wait here in case you need them back."
		btn = ""
	else:
		_empty_title.text = "No notes here yet"
		_empty_text.text = "Start one, or import a PDF from the menu at the top."
	_empty_icon.set_meta("_ui_icon_name", icon)
	_empty_icon.texture = UiIcons.get_icon(icon, 52.0)
	_empty_btn.visible = btn != ""
	_empty_btn.text = btn


func _rebuild_notes_grid() -> void:
	if notes_grid == null:
		return
	var trash := _view == VIEW_TRASH and _search == ""
	var subs := get_direct_subfolders(selected_manager_notebook) if _is_folder_view() and Tuning.nb_folders > 0.5 else ([] as Array[String])
	var notes := _current_notes()
	_trash_box.visible = trash
	if trash:
		_rebuild_trash_list()
	_update_header(notes.size(), subs.size())

	# Anything that changes how a card looks is part of the signature.
	var sig := PackedStringArray([_view_id(), _get_layout(), get_sort_mode(), str(is_sort_reversed())])
	var keys: Array[String] = []
	var valid := {}
	for n in notes:
		var k := _note_key(n["folder"], n["title"])
		keys.append(k)
		if _selected_notes.has(k):
			valid[k] = true
		sig.append(k + ("*" if n["pinned"] else "") + str(n.get("snippet", "")))
	sig.append_array(PackedStringArray(subs))
	_selected_notes = valid
	for fp in _selected_folders.keys():
		if not DirAccess.dir_exists_absolute(get_folder_dir(str(fp))):
			_selected_folders.erase(fp)
	_show_empty_state(notes.is_empty() and subs.is_empty() and not (trash and _trash_box.get_child_count() > 0))

	if sig == _rendered_sig and _rendered_folder != "":
		_update_grid_columns()
		for i in notes.size():
			var card: _NoteCard = _card_by_key.get(keys[i], null)
			if is_instance_valid(card):
				card.update_info(notes[i])
				if card.wants_preview:
					card.set_preview_texture(request_card_preview(card.folder_path, card.note_title, card, true))
		_sync_select_marks()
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
	_free_spare_cards()
	if _keep_cards:
		_spare_cards = _card_by_key.duplicate()
	_card_by_key.clear()
	_displayed_subfolders = subs
	_displayed_note_keys = keys
	_rendered_folder = _view_id()
	_rendered_sig = sig
	_parts_on = Tuning.nb_months > 0.5 and _search == "" and not trash and _view != VIEW_PRACTICE and (get_sort_mode() != SORT_NAME or _view == VIEW_RECENT)
	_part_now = ""
	_grid_now = null
	_part_grids.clear()
	for g: Container in [notes_grid, _folders_grid, _parts_box]:
		for c in g.get_children():
			g.remove_child(c)
			if not (c is _NoteCard and _spare_cards.has(_note_key(c.folder_path, c.note_title))):
				if c == _grid_now or g == _parts_box:
					for d in c.get_children():
						if d is _NoteCard and _spare_cards.has(_note_key(d.folder_path, d.note_title)):
							c.remove_child(d)
				c.queue_free()
	_folders_grid.visible = not subs.is_empty()
	notes_grid.visible = not notes.is_empty() and not _parts_on
	_parts_box.visible = _parts_on and not notes.is_empty()
	if _parts_on and not notes.is_empty():
		var same := _part_of(notes[0])
		if notes.all(func(n: Dictionary) -> bool: return _part_of(n) == same):
			_parts_on = false
			notes_grid.visible = true
			_parts_box.visible = false

	var counts := {}
	if not subs.is_empty():
		for n in get_all_notes():
			var f: String = n["folder"]
			for s in subs:
				if f == s or f.begins_with(s + "/"):
					counts[s] = int(counts.get(s, 0)) + 1
	for sf in subs:
		var fc := _FolderCard.new(self, sf, int(counts.get(sf, 0)))
		_folder_cards.append(fc)
		_folder_card_by_path[sf] = fc
		_folders_grid.add_child(fc)
	_current_card_w = 0.0
	_update_grid_columns()
	var fresh := 0
	var n_now := 0
	while n_now < mini(INITIAL_CARD_BATCH, notes.size()) and fresh < (4 if _keep_cards else INITIAL_CARD_BATCH):
		if not _spare_cards.has(keys[n_now]):
			fresh += 1
		_add_note_card(notes[n_now])
		n_now += 1
	for i in range(n_now, notes.size()):
		_pending_card_infos.append(notes[i])
	_sync_select_marks()
	_update_bulk_action_bar()
	_on_grid_scrolled()
	# Once more when the container has placed the cards.
	if not get_tree().process_frame.is_connected(_on_grid_scrolled):
		get_tree().process_frame.connect(_on_grid_scrolled, CONNECT_ONE_SHOT)


# ---- Headings by date

# "" when there are none, else the part a note belongs to.
func _part_of(n: Dictionary) -> String:
	if not _parts_on:
		return ""
	if Tuning.nb_pins > 0.5 and _view != VIEW_RECENT and n["pinned"] and _search == "":
		return "Pinned"
	var ts := float(n["last_opened_at"] if _view == VIEW_RECENT or get_sort_mode() == SORT_LAST_OPENED else (n["modified_at"] if get_sort_mode() == SORT_MODIFIED else n["created_at"]))
	if ts <= 0.0:
		return "Earlier"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var today := floori((Time.get_unix_time_from_system() + bias) / 86400.0)
	var day := floori((ts + bias) / 86400.0)
	if day >= today:
		return "Today"
	if day == today - 1:
		return "Yesterday"
	if today - day < 7:
		return "Last 7 Days"
	if today - day < 30:
		return "Last 30 Days"
	var d := Time.get_date_dict_from_unix_time(int(ts + bias))
	return "%s %d" % [["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"][d["month"] - 1], d["year"]]


var _parts_on := false
var _parts_box: VBoxContainer
var _part_now := ""
var _grid_now: GridContainer             # where the next card goes
var _part_grids: Array = []


func _next_part(name: String) -> void:
	_part_now = name
	var l := Label.new()
	l.text = name
	l.add_theme_font_size_override("font_size", 13)
	l.modulate.a = 0.62
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parts_box.add_child(l)
	_grid_now = GridContainer.new()
	_grid_now.mouse_filter = Control.MOUSE_FILTER_PASS
	_grid_now.columns = notes_grid.columns
	for k: String in ["h_separation", "v_separation"]:
		_grid_now.add_theme_constant_override(k, notes_grid.get_theme_constant(k))
	_parts_box.add_child(_grid_now)
	_part_grids.append(_grid_now)


func _add_note_card(info: Dictionary) -> void:
	var k := _note_key(info["folder"], info["title"])
	var card: _NoteCard = null
	var spare: Variant = _spare_cards.get(k)
	_spare_cards.erase(k)
	if is_instance_valid(spare) and (spare as _NoteCard)._layout == _get_layout():
		card = spare
		card.update_info(info)
		if card.wants_preview:
			card.set_preview_texture(request_card_preview(card.folder_path, card.note_title, card, true))
	else:
		card = _NoteCard.new(self, info, _get_layout())
	card.apply_card_width(_current_card_w)
	_card_by_key[k] = card
	card.set_select_state(_multi_select_mode, _selected_notes.has(k))
	if _parts_on:
		var part := _part_of(info)
		if part != _part_now or _grid_now == null:
			_next_part(part)
		_grid_now.add_child(card)
	else:
		notes_grid.add_child(card)


func _on_import_pdf_as_note_pressed() -> void:
	if IOSBridge.is_available():
		IOSBridge.open_file_picker(["pdf", "np", "public.data"], "import_pdf_note")
		return
	if pdf_file_dialog == null:
		pdf_file_dialog = FileDialog.new()
		pdf_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILES
		pdf_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		pdf_file_dialog.use_native_dialog = (OS.get_name() in ["Android", "iOS"])
		pdf_file_dialog.filters = PackedStringArray([
			"*.pdf, *.np, *.zip ; PDF, Notein Notes and Exported Notes (*.pdf, *.np, *.zip)",
			"*.pdf ; PDF Document",
			"*.np ; Notein Note Archive (*.np)",
			"*.zip ; Exported Notes (*.zip)"
		])
		pdf_file_dialog.file_selected.connect(_on_pdf_file_selected)
		pdf_file_dialog.files_selected.connect(func(all: PackedStringArray):
			if all.size() == 1:
				_on_pdf_file_selected(all[0])
			elif all.size() > 1:
				many_requested.emit(all, selected_manager_notebook)
		)
		add_child(pdf_file_dialog)
	FileBox.open(pdf_file_dialog, _cached_theme_pal)


var _dir_dialog: FileDialog


func _pick_folder() -> void:
	if _dir_dialog == null:
		_dir_dialog = FileDialog.new()
		_dir_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
		_dir_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_dir_dialog.title = "Import all notes and PDFs of a folder"
		_dir_dialog.dir_selected.connect(func(d: String): many_requested.emit(PackedStringArray([d]), selected_manager_notebook))
		add_child(_dir_dialog)
	FileBox.open(_dir_dialog, _cached_theme_pal)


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
				var np_imp_static = load("res://np_importer.gd")
				var nt: String = str(np_imp_static.peek_note_title(open_p))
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
	if resolved_file.get_extension().to_lower() == "zip" or path.get_extension().to_lower() == "zip":
		zip_import_requested.emit(path, selected_manager_notebook, sanitize_name(raw_name))
		return
	if is_np:
		var np_imp = _get_np_importer_script()
		if bool(np_imp.is_bulk_np(path)):
			pdf_note_imported.emit(selected_manager_notebook, sanitize_name(raw_name), path)
			local_files_changed.emit()
			return
		var peeked: String = str(np_imp.peek_note_title(path))
		if peeked != "":
			raw_name = peeked
	var note_title := sanitize_name(raw_name)
	var dst_nb := selected_manager_notebook
	ensure_note_created(dst_nb, note_title)
	close_manager(true)
	pdf_note_imported.emit(dst_nb, note_title, path)
	local_files_changed.emit()


# ---------------------------------------------------------------- Rows, tiles and cards

class _BrowserItem:
	extends PanelContainer
	var manager: NotesManager

	func _payload() -> Dictionary:
		return {}

	func _context(_at: Vector2) -> void:
		pass

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				return
			if event.button_index == MOUSE_BUTTON_LEFT:
				manager._begin_drag_candidate(_payload(), get_global_transform() * event.position, -1)
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_context(get_global_mouse_position())
		elif event is InputEventScreenTouch and event.pressed:
			manager._begin_drag_candidate(_payload(), get_global_transform() * event.position, event.index)

	func _small_button(icon: String, px: float, tip: String, cb: Callable) -> Button:
		var b := Button.new()
		UiIcons.apply_button_icon(b, icon, px)
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = tip
		b.pressed.connect(cb)
		return b


## A folder drawn in any color; without one it takes the color of the text, dimmed.
class _FolderGlyph:
	extends Control
	var hex := ""
	var open := false

	func _init(w: float) -> void:
		custom_minimum_size = Vector2(w, roundf(w * 0.8))
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_color(p_hex: String) -> void:
		if p_hex != hex:
			hex = p_hex
			queue_redraw()

	func set_open(on: bool) -> void:
		if on != open:
			open = on
			queue_redraw()

	func _draw() -> void:
		var dark := UiIcons.light_ui_mode
		var c := Color.html(hex) if hex != "" else (Color(0.46, 0.53, 0.64) if dark else Color(0.58, 0.65, 0.76))
		var w := size.x
		var h := size.y
		var r := maxf(1.5, w * 0.1)
		var back := c.darkened(0.26)
		if UiIcons.pixels():
			_blocks(c, back)
			return
		_round(Rect2(0, 0, w * 0.46, h * 0.5), r, back)
		_round(Rect2(0, h * 0.13, w, h * 0.87), r, back)
		if w > 30.0:
			_round(Rect2(w * 0.09, h * 0.2, w * 0.82, h * 0.5), r * 0.5, Color(1, 1, 1, 0.85))
		_round(Rect2(0, h * (0.44 if open else 0.29), w, h * (0.56 if open else 0.71)), r, c)

	# The folder of the pixel icons, filled
	func _blocks(c: Color, edge: Color) -> void:
		var on := maxf(0.1, get_viewport().get_final_transform().get_scale().x)
		var px := maxf(1.0, roundf(minf(size.x * on / 10.0, size.y * on * 1.15 / 7.0))) / on
		var g := get_global_transform().origin
		var at := ((g + (size - Vector2(10, 7) * px) * 0.5) * on).round() / on - g
		for b: Array in [[1, 0, 3, 1, 1], [0, 1, 1, 5, 1], [4, 1, 5, 1, 1], [9, 2, 1, 4, 1], [1, 6, 8, 1, 1], [1, 1, 3, 1, 0], [1, 2, 8, 4, 0]]:
			draw_rect(Rect2(at + Vector2(b[0], b[1]) * px, Vector2(b[2], b[3]) * px), edge if b[4] == 1 else c)
		if open:
			draw_rect(Rect2(at + Vector2(1, 3) * px, Vector2(8, 1) * px), edge)

	func _round(rc: Rect2, r: float, c: Color) -> void:
		var sb := UiIcons.smooth_stylebox(StyleBoxFlat.new(), 5, 0.7)
		sb.bg_color = c
		sb.set_corner_radius_all(roundi(r))
		draw_style_box(sb, rc)


class _RootDropZone:
	extends PanelContainer
	var manager: NotesManager

	func _init(p_mgr: NotesManager) -> void:
		manager = p_mgr
		_FolderRow._ensure_shared_styles()
		add_theme_stylebox_override("panel", _FolderRow._sb_selected)
		var l := Label.new()
		l.text = "Move to the top level"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 13)
		l.custom_minimum_size = Vector2(0, 36)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)

	func set_drop_highlight(active: bool) -> void:
		add_theme_stylebox_override("panel", _FolderRow._sb_hover if active else _FolderRow._sb_selected)


class _FolderRow:
	extends _BrowserItem
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_selected: StyleBoxFlat
	static var _sb_multi_selected: StyleBoxFlat
	static var _sb_hover: StyleBoxFlat
	var folder_path: String
	var _is_selected := false
	var _is_multi := false
	var _icon: TextureRect
	var _glyph: _FolderGlyph
	var _count: Label

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true
		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.bg_color = Color(0, 0, 0, 0)
		_sb_normal.set_corner_radius_all(UiIcons.soft(8))
		_sb_normal.content_margin_left = 6
		_sb_normal.content_margin_right = 2
		_sb_selected = _sb_normal.duplicate()
		_sb_multi_selected = _sb_normal.duplicate()
		_sb_hover = _sb_normal.duplicate()

	func _init(p_mgr: NotesManager, p_path: String, depth: int, has_children: bool, collapsed: bool) -> void:
		_ensure_shared_styles()
		manager = p_mgr
		folder_path = p_path
		tooltip_text = p_path.replace("/", " / ")
		var row := _build_row(depth)
		if has_children:
			var b := _small_button("chevron_right" if collapsed else "chevron_down", 14.0, "Show or hide the folders inside", func():
				manager.toggle_folder_collapsed(folder_path)
			)
			b.custom_minimum_size = Vector2(26, 40)
			row.add_child(b)
		else:
			var sp := Control.new()
			sp.custom_minimum_size = Vector2(26, 40)
			sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(sp)
		_glyph = _FolderGlyph.new(19.0)
		row.add_child(_glyph)
		refresh_color()
		_fill_row(row, "", folder_path.get_file())
		if manager.sync_badge_enabled and (folder_path == manager.synced_folder_path or (manager.synced_folder_path == "" and depth == 0)):
			row.add_child(UiIcons.make_icon_rect("cloud_sync", 13.0, Color(0.55, 0.85, 1.0, 0.9)))
		_add_count(row)
		var m := _small_button("more_horizontal", 15.0, "Folder actions", func(): pass)
		m.custom_minimum_size = Vector2(34, 40)
		m.modulate.a = 0.7
		m.pressed.connect(func(): manager._open_folder_context_menu(folder_path, m.get_global_rect()))
		row.add_child(m)
		_apply()

	func _build_row(depth: int) -> HBoxContainer:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		if depth > 0:
			var ind := Control.new()
			ind.custom_minimum_size = Vector2(depth * 14 - 6, 0)
			ind.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ind)
		return row

	func _fill_row(row: HBoxContainer, icon: String, text: String) -> void:
		if icon != "":
			_icon = UiIcons.make_icon_rect(icon, 17.0)
			row.add_child(_icon)
		var l := Label.new()
		l.text = text
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", 15)
		row.add_child(l)

	func _add_count(row: HBoxContainer) -> void:
		_count = Label.new()
		_count.modulate.a = 0.5
		_count.add_theme_font_size_override("font_size", 13)
		_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_count)

	func refresh_color() -> void:
		if _glyph != null:
			_glyph.set_color(manager.get_folder_color(folder_path))

	func set_count(n: int) -> void:
		_count.text = str(n) if n > 0 else ""

	func _apply() -> void:
		add_theme_stylebox_override("panel", _sb_multi_selected if _is_multi else (_sb_selected if _is_selected else _sb_normal))

	func set_selected(sel: bool) -> void:
		if _is_selected == sel:
			return
		_is_selected = sel
		if _glyph != null:
			_glyph.set_open(sel)
		_apply()

	func set_multi_selected(sel: bool) -> void:
		if _is_multi != sel:
			_is_multi = sel
			_apply()

	func set_drop_highlight(active: bool) -> void:
		if active:
			add_theme_stylebox_override("panel", _sb_hover)
		else:
			_apply()

	func _payload() -> Dictionary:
		return {"type": "folder", "path": folder_path, "node": self}

	func _context(at: Vector2) -> void:
		manager._open_folder_context_menu(folder_path, Rect2(at, Vector2.ZERO))


class _SmartRow:
	extends _FolderRow
	var view: String

	func _init(p_mgr: NotesManager, p_view: String, icon: String, text: String) -> void:
		_FolderRow._ensure_shared_styles()
		manager = p_mgr
		view = p_view
		custom_minimum_size = Vector2(0, 40)
		var row := _build_row(0)
		row.add_theme_constant_override("separation", 10)
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 0)
		row.add_child(sp)
		_fill_row(row, icon, text)
		_add_count(row)
		var e := Control.new()
		e.custom_minimum_size = Vector2(2, 0)
		row.add_child(e)
		_apply()

	func _payload() -> Dictionary:
		return {"type": "smart", "view": view, "node": self}

	func _context(_at: Vector2) -> void:
		pass


class _FolderCard:
	extends _BrowserItem
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_selected: StyleBoxFlat
	static var _sb_drop: StyleBoxFlat
	var folder_path: String
	var _check: PanelContainer
	var _is_selected := false
	var _glyph: _FolderGlyph

	func refresh_color() -> void:
		_glyph.set_color(manager.get_folder_color(folder_path))

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true
		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.content_margin_left = 14
		_sb_normal.content_margin_right = 4
		_sb_normal.content_margin_top = 6
		_sb_normal.content_margin_bottom = 6
		_sb_selected = _sb_normal.duplicate()
		_sb_drop = _sb_normal.duplicate()

	func _init(p_mgr: NotesManager, p_path: String, notes: int) -> void:
		_ensure_shared_styles()
		_NoteCard._ensure_shared_styles()
		manager = p_mgr
		folder_path = p_path
		custom_minimum_size = Vector2(200, 60)
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_stylebox_override("panel", _sb_normal)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
		_glyph = _FolderGlyph.new(38.0)
		row.add_child(_glyph)
		refresh_color()
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -2)
		v.set_meta("lines", -2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(v)
		for t in [[p_path.get_file(), 15, 1.0], ["%d note%s" % [notes, "" if notes == 1 else "s"], 12, 0.6]]:
			var l := Label.new()
			l.text = t[0]
			l.add_theme_font_size_override("font_size", t[1])
			l.modulate.a = t[2]
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		_check = _NoteCard.make_check()
		row.add_child(_check)
		var m := _small_button("more_horizontal", 17.0, "Folder actions", func(): pass)
		m.custom_minimum_size = Vector2(40, 44)
		m.modulate.a = 0.75
		m.pressed.connect(func(): manager._open_folder_context_menu(folder_path, m.get_global_rect()))
		row.add_child(m)

	func set_select_state(mode: bool, sel: bool) -> void:
		_is_selected = sel
		_check.visible = mode or sel
		_NoteCard.style_check(_check, sel)
		set_drop_highlight(false)

	func set_drop_highlight(active: bool) -> void:
		add_theme_stylebox_override("panel", _sb_drop if active else (_sb_selected if _is_selected else _sb_normal))

	func _payload() -> Dictionary:
		return {"type": "folder", "path": folder_path, "from_grid": true, "node": self}

	func _context(at: Vector2) -> void:
		manager._open_folder_context_menu(folder_path, Rect2(at, Vector2.ZERO))


class _NoteCard:
	extends _BrowserItem
	static var _shared_ready := false
	static var _sb_normal: StyleBoxFlat
	static var _sb_active: StyleBoxFlat
	static var _sb_selected: StyleBoxFlat
	static var _sb_shadow: StyleBoxFlat
	static var _sb_open_ring: StyleBoxFlat
	static var _sb_check: StyleBoxFlat
	static var _sb_uncheck: StyleBoxFlat
	static var _sb_badge: StyleBoxFlat

	static func _ensure_shared_styles() -> void:
		if _shared_ready:
			return
		_shared_ready = true
		_sb_normal = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_normal.set_content_margin_all(8)
		_sb_active = _sb_normal.duplicate()
		_sb_selected = _sb_normal.duplicate()
		_sb_shadow = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_shadow.bg_color = Color(0.985, 0.985, 0.975)
		_sb_shadow.shadow_size = 7
		_sb_shadow.shadow_offset = Vector2(0, 3)
		_sb_open_ring = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_open_ring.draw_center = false
		_sb_open_ring.set_border_width_all(3)
		_sb_open_ring.set_expand_margin_all(3)
		_sb_check = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_uncheck = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_badge = UiIcons.smooth_stylebox(StyleBoxFlat.new())
		_sb_badge.bg_color = Color(0.96, 0.70, 0.16)
		_sb_badge.set_corner_radius_all(UiIcons.soft(13))

	static func make_check() -> PanelContainer:
		var p := PanelContainer.new()
		p.custom_minimum_size = Vector2(26, 26)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.visible = false
		var l := Label.new()
		l.text = "✓"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color.WHITE)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(l)
		return p

	static func style_check(p: PanelContainer, on: bool) -> void:
		p.add_theme_stylebox_override("panel", _sb_check if on else _sb_uncheck)
		(p.get_child(0) as Label).modulate.a = 1.0 if on else 0.0

	static func thumb_size(card_w: float, layout: String) -> Vector2:
		if layout == "list":
			return (Vector2(42, 56) * Tuning.nb_size).round()
		var w := maxf(80.0, card_w - 16.0)
		return Vector2(w, roundf(w * [float(PREVIEW_H) / float(PREVIEW_W), 1.0, 0.62][clampi(roundi(Tuning.nb_shape), 0, 2)]))

	var folder_path: String
	var note_title: String
	var wants_preview := false
	var _layout := "large"
	var _thumb: TextureRect
	var _dark: Control
	var _holder: Panel
	var _check: PanelContainer
	var _pin: PanelContainer
	var _ring: Panel
	var _sub: Label
	var _glyph: _FolderGlyph
	var _is_selected := false
	var _is_active := false

	func refresh_color() -> void:
		var hex := "" if manager._is_folder_view() else manager.get_folder_color(folder_path)
		_glyph.visible = hex != ""
		_glyph.set_color(hex)

	func _init(p_mgr: NotesManager, info: Dictionary, layout: String) -> void:
		_ensure_shared_styles()
		manager = p_mgr
		folder_path = info["folder"]
		note_title = info["title"]
		_layout = layout
		mouse_filter = Control.MOUSE_FILTER_STOP
		add_theme_stylebox_override("panel", _sb_normal)

		var box: BoxContainer = HBoxContainer.new() if layout == "list" else VBoxContainer.new()
		box.add_theme_constant_override("separation", 14 if layout == "list" else 8)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)

		_holder = Panel.new()
		_holder.add_theme_stylebox_override("panel", _sb_shadow)
		_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		box.add_child(_holder)
		_thumb = TextureRect.new()
		_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_thumb.stretch_mode = TextureRect.STRETCH_SCALE
		_thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_thumb.material = manager._thumb_mat
		_thumb.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_thumb.texture = manager._get_preview_placeholder()
		_holder.add_child(_thumb)
		_dark = Control.new()
		_dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dark.material = manager._dark_thumb_mat
		_dark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_dark.draw.connect(_draw_dark)
		_dark.add_to_group("note_previews")
		_thumb.add_child(_dark)
		_ring = Panel.new()
		_ring.add_theme_stylebox_override("panel", _sb_open_ring)
		_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ring.visible = false
		_holder.add_child(_ring)
		_check = make_check()

		_pin = PanelContainer.new()
		_pin.custom_minimum_size = Vector2(26, 26)
		_pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pin.add_theme_stylebox_override("panel", _sb_badge)
		var pc := CenterContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(UiIcons.make_icon_rect("pin", 14.0, Color(0.15, 0.1, 0.0) if not UiIcons.light_ui_mode else Color.WHITE))
		_pin.add_child(pc)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", -1)
		v.set_meta("lines", -1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(v)
		var t := Label.new()
		t.text = note_title
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if Tuning.nb_lines > 1.5:
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.max_lines_visible = int(Tuning.nb_lines)
		else:
			t.clip_text = true
		t.add_theme_font_size_override("font_size", 13 if layout == "small" else 15)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(t)
		_sub = Label.new()
		_sub.clip_text = true
		_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_sub.modulate.a = 0.6
		_sub.add_theme_font_size_override("font_size", 11 if layout == "small" else 12)
		_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sr := HBoxContainer.new()
		sr.add_theme_constant_override("separation", 5)
		sr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(sr)
		_glyph = _FolderGlyph.new(13.0)
		sr.add_child(_glyph)
		sr.add_child(_sub)
		if layout == "list":
			row.add_child(_pin)
			_pin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(_check)
		else:
			_holder.add_child(_pin)
			_pin.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			_pin.position = Vector2(-32, 6)
			_holder.add_child(_check)
			_check.position = Vector2(6, 6)
		var m := _small_button("more_horizontal", 17.0, "Rename, pin, move, delete...", func(): pass)
		m.custom_minimum_size = Vector2(32 if layout == "small" else 40, 40)
		m.modulate.a = 0.75
		m.pressed.connect(func(): manager._open_note_context_menu(folder_path, note_title, m.get_global_rect()))
		row.add_child(m)
		update_info(info)

	func update_info(info: Dictionary) -> void:
		_pin.visible = info["pinned"]
		refresh_color()
		set_active(manager.current_notebook == folder_path and manager.current_note == note_title)
		var when := NotesManager.format_when(info["shown_at"])
		if info.has("snippet"):
			_sub.text = info["snippet"]
		elif Tuning.nb_info < 0.5:
			_sub.text = ""
		elif Tuning.nb_info < 1.5 or info["folder"] == manager.selected_manager_notebook and manager._is_folder_view():
			_sub.text = when
		else:
			_sub.text = (when + "  ·  " + folder_path.get_file()) if _layout != "small" else when
		_sub.get_parent().visible = _sub.text != ""
		tooltip_text = "%s\n%s  ·  %s" % [note_title, folder_path.replace("/", " / "), when]

	func apply_card_width(card_w: float) -> void:
		var ts := thumb_size(card_w, _layout)
		custom_minimum_size = Vector2(card_w, 0)
		_holder.custom_minimum_size = ts

	func _draw_dark() -> void:
		var tex := _thumb.texture
		var list: Variant = null
		var dark: Texture2D = manager.dark_preview(manager.get_note_path(folder_path, note_title)) if manager.dark_pages and tex != null and tex != manager._get_preview_placeholder() else null
		if dark != null:
			tex = dark
			list = [[PictureLook.ALL, PdfLook.READY]]
		elif manager.dark_pages and tex != null and tex != manager._get_preview_placeholder():
			list = PictureLook.of(tex, _dark.queue_redraw)
		var on: bool = list is Array and not list.is_empty()
		_thumb.self_modulate.a = 0.0 if on else 1.0
		if on:
			PictureLook.draw_card(_dark, tex, list, manager._thumb_part)

	func set_preview_texture(tex: Texture2D) -> void:
		var was := _thumb.texture
		_thumb.texture = tex
		_dark.queue_redraw()
		if was == manager._get_preview_placeholder() and tex != was:
			manager.Motion.fade_in(_thumb, manager.Motion.NORMAL, 0.0)

	func set_select_state(mode: bool, sel: bool) -> void:
		_is_selected = sel
		_check.visible = mode or sel
		style_check(_check, sel)
		add_theme_stylebox_override("panel", _sb_selected if sel else _sb_normal)

	func set_active(active: bool) -> void:
		_is_active = active
		_ring.visible = active

	func _payload() -> Dictionary:
		return {"type": "note", "folder": folder_path, "title": note_title, "thumb": _thumb.texture, "from_grid": true, "node": self}

	func _context(at: Vector2) -> void:
		manager._open_note_context_menu(folder_path, note_title, Rect2(at, Vector2.ZERO))
