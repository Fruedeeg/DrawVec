class_name WebDavSync
extends Node

signal sync_started()
signal sync_progress(message: String)
signal sync_finished(result: Dictionary)
signal test_connection_finished(ok: bool, message: String)

const DEFAULT_CONFIG_PATH := "user://.webdav_sync_config.json"
const DEFAULT_STATE_PATH := "user://.webdav_sync_state.json"
const DEFAULT_REMOTE_FOLDER := "DrawVec"
const PROPFIND_BODY := "<?xml version=\"1.0\" encoding=\"utf-8\"?><d:propfind xmlns:d=\"DAV:\"><d:prop><d:getetag/><d:getcontentlength/><d:resourcetype/></d:prop></d:propfind>"
const STREAM_CHUNK_SIZE := 65536
const MAX_REDIRECTS := 4
const CONNECT_TIMEOUT_MS := 15000
const IO_TIMEOUT_MS := 45000

var notebooks_root: String = "user://notebooks"
var config_path: String = DEFAULT_CONFIG_PATH
var state_path: String = DEFAULT_STATE_PATH

var _config: Dictionary = {}
var _is_syncing: bool = false
var _is_testing: bool = false
var _thread: Thread = null
var _test_thread: Thread = null
var _last_sync_finish_msec: int = -1000000
var _last_error: String = ""
var _last_sync_ts: float = 0.0
var _sync_queued: bool = false
var _queued_force_full: bool = false


func _ready() -> void:
	load_config()


func _exit_tree() -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	if _test_thread != null:
		_test_thread.wait_to_finish()
		_test_thread = null


static func default_config() -> Dictionary:
	return {
		"enabled": false,
		"url": "",
		"remote_folder": DEFAULT_REMOTE_FOLDER,
		"local_folder": "",
		"username": "",
		"password": "",
		"interval_sec": 120,
		"device_id": ""
	}


static func clean_local_folder(raw: String) -> String:
	var s := raw.strip_edges().replace("\\", "/")
	var segs: PackedStringArray = PackedStringArray()
	for part in s.split("/", false):
		var t := part.strip_edges()
		if t.is_empty() or t == "." or t == "..":
			continue
		segs.append(t)
	return "/".join(segs)


func load_config() -> Dictionary:
	var cfg := default_config()
	if FileAccess.file_exists(config_path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(config_path))
		if parsed is Dictionary:
			for k in cfg.keys():
				if parsed.has(k):
					cfg[k] = parsed[k]
	var dev_id := str(cfg.get("device_id", "")).strip_edges()
	if dev_id.is_empty():
		var host_tag := OS.get_name().to_lower()
		var rand_hex := "%06x" % (randi() & 0xffffff)
		cfg["device_id"] = "%s-%s" % [host_tag, rand_hex]
		_config = cfg
		save_config(cfg)
	else:
		_config = cfg
	return _config.duplicate(true)


func get_config() -> Dictionary:
	if _config.is_empty():
		return load_config()
	return _config.duplicate(true)


func save_config(new_cfg: Dictionary) -> void:
	var cfg := default_config()
	for k in cfg.keys():
		if new_cfg.has(k):
			cfg[k] = new_cfg[k]
	if str(cfg.get("device_id", "")).strip_edges().is_empty():
		cfg["device_id"] = "%s-%06x" % [OS.get_name().to_lower(), randi() & 0xffffff]
	cfg["remote_folder"] = _clean_remote_folder(str(cfg.get("remote_folder", DEFAULT_REMOTE_FOLDER)))
	cfg["local_folder"] = clean_local_folder(str(cfg.get("local_folder", "")))
	cfg["url"] = str(cfg.get("url", "")).strip_edges()
	cfg["username"] = str(cfg.get("username", "")).strip_edges()
	cfg["interval_sec"] = maxi(0, int(cfg.get("interval_sec", 120)))
	_config = cfg
	NotesManager.atomic_write_text(config_path, JSON.stringify(_config))


func is_configured() -> bool:
	var c := get_config()
	return not str(c.get("url", "")).strip_edges().is_empty() and not str(c.get("username", "")).strip_edges().is_empty() and not str(c.get("password", "")).is_empty()


func is_enabled() -> bool:
	return bool(get_config().get("enabled", false)) and is_configured()


func is_syncing() -> bool:
	return _is_syncing


func get_last_sync_ts() -> float:
	if _last_sync_ts <= 0.0:
		var st := _load_state()
		_last_sync_ts = float(st.get("last_sync_ts", 0.0))
	return _last_sync_ts


func get_last_error() -> String:
	return _last_error


func get_ms_since_last_sync() -> int:
	return Time.get_ticks_msec() - _last_sync_finish_msec


func clear_state() -> void:
	if FileAccess.file_exists(state_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(state_path))
	_last_sync_ts = 0.0


func start_sync(force_full: bool = false) -> bool:
	if _is_syncing:
		_sync_queued = true
		if force_full:
			_queued_force_full = true
		return false
	if not is_configured():
		var res := _empty_result()
		res["ok"] = false
		res["error"] = "WebDAV sync is not configured."
		sync_finished.emit(res)
		return false
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null

	_is_syncing = true
	_sync_queued = false
	_queued_force_full = false
	sync_started.emit()

	var cfg := get_config()
	var nb_root := notebooks_root
	var st_path := state_path
	_thread = Thread.new()
	var err := _thread.start(Callable(self, "_run_sync_worker").bind(cfg, nb_root, st_path, force_full))
	if err != OK:
		_thread = null
		_is_syncing = false
		var res := _empty_result()
		res["ok"] = false
		res["error"] = "Failed to start sync thread (%d)." % err
		_last_error = str(res["error"])
		sync_finished.emit(res)
		return false
	return true


func test_connection_async(override_cfg: Dictionary = {}) -> void:
	if _is_testing:
		return
	if _test_thread != null:
		_test_thread.wait_to_finish()
		_test_thread = null
	var cfg := override_cfg.duplicate(true) if not override_cfg.is_empty() else get_config()
	_is_testing = true
	_test_thread = Thread.new()
	var err := _test_thread.start(Callable(self, "_run_test_worker").bind(cfg))
	if err != OK:
		_test_thread = null
		_is_testing = false
		test_connection_finished.emit(false, "Failed to start test thread (%d)." % err)


func _on_sync_worker_done(res: Dictionary) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_is_syncing = false
	_last_sync_finish_msec = Time.get_ticks_msec()
	if bool(res.get("ok", false)):
		_last_error = ""
		_last_sync_ts = float(res.get("sync_ts", Time.get_unix_time_from_system()))
	else:
		_last_error = str(res.get("error", "Sync failed."))
	sync_finished.emit(res)
	if bool(res.get("again", false)) and is_inside_tree():
		get_tree().create_timer(4.0).timeout.connect(func(): start_sync(false))
	if _sync_queued and is_inside_tree():
		var ff := _queued_force_full
		_sync_queued = false
		_queued_force_full = false
		call_deferred("start_sync", ff)


func _on_test_worker_done(ok: bool, msg: String) -> void:
	if _test_thread != null:
		_test_thread.wait_to_finish()
		_test_thread = null
	_is_testing = false
	test_connection_finished.emit(ok, msg)


func _emit_progress_deferred(msg: String) -> void:
	call_deferred("emit_signal", "sync_progress", msg)


static func _empty_result() -> Dictionary:
	return {
		"ok": true,
		"error": "",
		"uploaded": 0,
		"downloaded": 0,
		"deleted_local": 0,
		"deleted_remote": 0,
		"conflicts": 0,
		"downloaded_notes": [],
		"meta_updated": false,
		"skipped_fast": false,
		"sync_ts": 0.0
	}


static func _clean_remote_folder(raw: String) -> String:
	var s := raw.strip_edges().replace("\\", "/")
	while s.begins_with("/"):
		s = s.substr(1)
	while s.ends_with("/"):
		s = s.substr(0, s.length() - 1)
	if s.is_empty():
		return DEFAULT_REMOTE_FOLDER
	return s


static func normalize_base_url(raw_url: String, username: String) -> String:
	var u := raw_url.strip_edges()
	if u.is_empty():
		return ""
	if not u.begins_with("http://") and not u.begins_with("https://"):
		u = "https://" + u
	var parts := _split_url(u)
	if not bool(parts.get("ok", false)):
		return ""
	var scheme: String = parts["scheme"]
	var host: String = parts["host"]
	var port: int = int(parts["port"])
	var path: String = parts["path"]
	var default_port := 443 if scheme == "https" else 80
	var host_disp := host
	if host_disp.find(":") != -1 and not host_disp.begins_with("["):
		host_disp = "[%s]" % host_disp
	var origin := "%s://%s" % [scheme, host_disp]
	if port != default_port:
		origin += ":%d" % port

	if path.find("/dav") == -1 and not username.strip_edges().is_empty():
		var p_trim := path
		while p_trim.ends_with("/"):
			p_trim = p_trim.substr(0, p_trim.length() - 1)
		if p_trim == "/" or p_trim.is_empty():
			path = "/remote.php/dav/files/%s/" % _encode_segment(username.strip_edges())
		else:
			path = p_trim + "/remote.php/dav/files/%s/" % _encode_segment(username.strip_edges())
	if not path.ends_with("/"):
		path += "/"
	return origin + path


static func build_sync_root_url(raw_url: String, username: String, remote_folder: String) -> String:
	var base := normalize_base_url(raw_url, username)
	if base.is_empty():
		return ""
	var folder := _clean_remote_folder(remote_folder)
	var enc_segs: PackedStringArray = PackedStringArray()
	for seg in folder.split("/", false):
		enc_segs.append(_encode_segment(seg))
	return base + "/".join(enc_segs) + "/"


static func _split_url(url: String) -> Dictionary:
	var u := url.strip_edges()
	var scheme := ""
	var rest := ""
	if u.begins_with("https://"):
		scheme = "https"
		rest = u.substr(8)
	elif u.begins_with("http://"):
		scheme = "http"
		rest = u.substr(7)
	else:
		return {"ok": false, "error": "URL must start with http:// or https://"}
	var slash_idx := rest.find("/")
	var authority := rest if slash_idx == -1 else rest.substr(0, slash_idx)
	var path := "/" if slash_idx == -1 else rest.substr(slash_idx)
	var q_idx := path.find("?")
	if q_idx != -1:
		path = path.substr(0, q_idx)
	var h_idx := path.find("#")
	if h_idx != -1:
		path = path.substr(0, h_idx)
	if authority.is_empty():
		return {"ok": false, "error": "Missing host in URL"}
	var host := ""
	var port := 443 if scheme == "https" else 80
	if authority.begins_with("["):
		var rb := authority.find("]")
		if rb == -1:
			return {"ok": false, "error": "Invalid IPv6 host"}
		host = authority.substr(1, rb - 1)
		if rb + 1 < authority.length() and authority[rb + 1] == ":":
			var p_str := authority.substr(rb + 2)
			if p_str.is_valid_int():
				port = int(p_str)
	else:
		var colon := authority.rfind(":")
		if colon != -1:
			var p_str := authority.substr(colon + 1)
			if p_str.is_valid_int():
				host = authority.substr(0, colon)
				port = int(p_str)
			else:
				host = authority
		else:
			host = authority
	if host.is_empty():
		return {"ok": false, "error": "Missing host in URL"}
	if not path.begins_with("/"):
		path = "/" + path
	return {"ok": true, "scheme": scheme, "host": host, "port": port, "path": path}


static func _encode_segment(seg: String) -> String:
	var bytes := seg.to_utf8_buffer()
	var out := ""
	const HEX := "0123456789ABCDEF"
	for b in bytes:
		var is_unreserved := (
			(b >= 65 and b <= 90)
			or (b >= 97 and b <= 122)
			or (b >= 48 and b <= 57)
			or b == 45 or b == 46 or b == 95 or b == 126
		)
		if is_unreserved:
			out += char(b)
		else:
			out += "%" + HEX[(b >> 4) & 0xF] + HEX[b & 0xF]
	return out


static func _encode_rel_path(rel: String, trailing_slash: bool = false) -> String:
	var parts := PackedStringArray()
	for seg in rel.split("/", false):
		parts.append(_encode_segment(seg))
	var joined := "/".join(parts)
	if trailing_slash and not joined.is_empty():
		joined += "/"
	return joined


static func _hex_val(code: int) -> int:
	if code >= 48 and code <= 57:
		return code - 48
	if code >= 65 and code <= 70:
		return code - 55
	if code >= 97 and code <= 102:
		return code - 87
	return -1


static func _decode_uri_path(raw_href: String) -> String:
	var p := raw_href.strip_edges()
	if p.begins_with("http://") or p.begins_with("https://"):
		var sp := _split_url(p)
		if bool(sp.get("ok", false)):
			p = str(sp["path"])
	var q_idx := p.find("?")
	if q_idx != -1:
		p = p.substr(0, q_idx)
	var out_bytes := PackedByteArray()
	var n := p.length()
	var i := 0
	while i < n:
		var ch := p.unicode_at(i)
		if ch == 37 and i + 2 < n:
			var hi := _hex_val(p.unicode_at(i + 1))
			var lo := _hex_val(p.unicode_at(i + 2))
			if hi >= 0 and lo >= 0:
				out_bytes.append((hi << 4) | lo)
				i += 3
				continue
		if ch < 128:
			out_bytes.append(ch)
		else:
			out_bytes.append_array(p.substr(i, 1).to_utf8_buffer())
		i += 1
	return out_bytes.get_string_from_utf8()


static func _local_tag(xml_name: String) -> String:
	var col := xml_name.rfind(":")
	if col != -1:
		return xml_name.substr(col + 1).to_lower()
	return xml_name.to_lower()


static func _clean_etag(raw: String) -> String:
	var s := raw.strip_edges()
	if s.begins_with("W/") or s.begins_with("w/"):
		s = s.substr(2).strip_edges()
	if s.begins_with("\"") and s.ends_with("\"") and s.length() >= 2:
		s = s.substr(1, s.length() - 2)
	return s


static func _parse_propfind_xml(xml_bytes: PackedByteArray, dir_decoded_path: String) -> Array:
	var out: Array = []
	if xml_bytes.is_empty():
		return out
	var parser := XMLParser.new()
	if parser.open_buffer(xml_bytes) != OK:
		return out

	var base_dir := dir_decoded_path
	if not base_dir.ends_with("/"):
		base_dir += "/"

	var in_response := false
	var in_href := false
	var in_propstat := false
	var in_status := false
	var in_prop := false
	var in_resourcetype := false
	var cur_leaf := ""

	var resp_href := ""
	var ps_status := ""
	var ps_etag := ""
	var ps_len := -1
	var ps_is_col := false

	var fin_etag := ""
	var fin_len := -1
	var fin_is_col := false

	while parser.read() == OK:
		var nt := parser.get_node_type()
		if nt == XMLParser.NODE_ELEMENT:
			var tag := _local_tag(parser.get_node_name())
			var empty := parser.is_empty()
			if tag == "response":
				in_response = true
				resp_href = ""
				fin_etag = ""
				fin_len = -1
				fin_is_col = false
			elif in_response:
				if tag == "href" and not in_propstat:
					in_href = not empty
				elif tag == "propstat":
					in_propstat = not empty
					ps_status = ""
					ps_etag = ""
					ps_len = -1
					ps_is_col = false
				elif in_propstat:
					if tag == "status":
						in_status = not empty
					elif tag == "prop":
						in_prop = not empty
					elif in_prop:
						if tag == "resourcetype":
							in_resourcetype = not empty
						elif in_resourcetype and tag == "collection":
							ps_is_col = true
						elif tag == "getetag" or tag == "getcontentlength":
							cur_leaf = "" if empty else tag
		elif nt == XMLParser.NODE_TEXT:
			var txt := parser.get_node_data()
			if in_href:
				resp_href += txt
			elif in_status:
				ps_status += txt
			elif cur_leaf == "getetag":
				ps_etag += txt
			elif cur_leaf == "getcontentlength":
				var lt := txt.strip_edges()
				if lt.is_valid_int():
					ps_len = int(lt)
		elif nt == XMLParser.NODE_ELEMENT_END:
			var tag := _local_tag(parser.get_node_name())
			if tag == "href":
				in_href = false
			elif tag == "status":
				in_status = false
			elif tag == "getetag" or tag == "getcontentlength":
				cur_leaf = ""
			elif tag == "resourcetype":
				in_resourcetype = false
			elif tag == "prop":
				in_prop = false
			elif tag == "propstat":
				in_propstat = false
				if ps_status.find(" 200 ") != -1 or ps_status.strip_edges().ends_with(" 200"):
					if not ps_etag.is_empty():
						fin_etag = _clean_etag(ps_etag)
					if ps_len >= 0:
						fin_len = ps_len
					if ps_is_col:
						fin_is_col = true
			elif tag == "response" and in_response:
				in_response = false
				var dec := _decode_uri_path(resp_href)
				var dec_cmp := dec if dec.ends_with("/") else (dec + "/")
				var is_self := (dec_cmp == base_dir)
				var name := ""
				if not is_self:
					var trimmed := dec.substr(base_dir.length()) if dec.begins_with(base_dir) else dec
					while trimmed.ends_with("/"):
						trimmed = trimmed.substr(0, trimmed.length() - 1)
					name = trimmed
				out.append({
					"href": dec,
					"name": name,
					"is_self": is_self,
					"is_dir": fin_is_col or is_self,
					"etag": fin_etag,
					"size": fin_len
				})
	return out


func _run_test_worker(cfg: Dictionary) -> void:
	var raw_url := str(cfg.get("url", "")).strip_edges()
	var user := str(cfg.get("username", "")).strip_edges()
	var pass_str := str(cfg.get("password", ""))
	var folder := _clean_remote_folder(str(cfg.get("remote_folder", DEFAULT_REMOTE_FOLDER)))
	if raw_url.is_empty() or user.is_empty() or pass_str.is_empty():
		call_deferred("_on_test_worker_done", false, "Please enter URL, username, and app password.")
		return

	var base_url := normalize_base_url(raw_url, user)
	if base_url.is_empty():
		call_deferred("_on_test_worker_done", false, "Invalid WebDAV URL.")
		return

	var http := _WebDavHttp.new(user, pass_str)
	var base_res := http.request("PROPFIND", base_url, {"Depth": "0", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
	if not bool(base_res.get("ok", false)):
		http.close()
		call_deferred("_on_test_worker_done", false, "Connection failed: %s" % str(base_res.get("error", "network error")))
		return
	var code := int(base_res.get("code", 0))
	if code == 401 or code == 403:
		http.close()
		call_deferred("_on_test_worker_done", false, "Authentication failed (HTTP %d). Check username & app password." % code)
		return
	if code != 207 and code != 200:
		http.close()
		call_deferred("_on_test_worker_done", false, "Server returned HTTP %d for WebDAV URL." % code)
		return

	var root_url := build_sync_root_url(raw_url, user, folder)
	var ensure_err := _ensure_remote_dir_chain(http, base_url, folder)
	if not ensure_err.is_empty():
		http.close()
		call_deferred("_on_test_worker_done", false, "Connected, but failed to access folder '%s': %s" % [folder, ensure_err])
		return
	var r_res := http.request("PROPFIND", root_url, {"Depth": "0", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
	http.close()
	var r_code := int(r_res.get("code", 0))
	if not bool(r_res.get("ok", false)) or (r_code != 207 and r_code != 200):
		call_deferred("_on_test_worker_done", false, "Folder check failed (HTTP %d)." % r_code)
		return
	call_deferred("_on_test_worker_done", true, "Connected! Ready to sync with '%s'." % folder)


func _ensure_remote_dir_chain(http: _WebDavHttp, base_url: String, rel_dir: String, created_cache: Dictionary = {}) -> String:
	var clean := rel_dir.strip_edges()
	while clean.begins_with("/"):
		clean = clean.substr(1)
	while clean.ends_with("/"):
		clean = clean.substr(0, clean.length() - 1)
	if clean.is_empty():
		return ""
	var acc := ""
	for seg in clean.split("/", false):
		acc = seg if acc.is_empty() else (acc + "/" + seg)
		if created_cache.has(acc):
			continue
		var dir_url := base_url + _encode_rel_path(acc, true)
		var res := http.request("MKCOL", dir_url)
		if not bool(res.get("ok", false)):
			return str(res.get("error", "network error"))
		var code := int(res.get("code", 0))
		# 201 Created, 405 Method Not Allowed / 409 Conflict (Wait: 405 means already exists in WebDAV!)
		if code == 201 or code == 405 or code == 200 or code == 204:
			created_cache[acc] = true
			continue
		if code == 409:
			return "Parent directory missing (HTTP 409)"
		if code == 401 or code == 403:
			return "Permission denied (HTTP %d)" % code
		return "HTTP %d creating '%s'" % [code, acc]
	return ""


func _load_state() -> Dictionary:
	var def := {
		"scope_sig": "",
		"root_etag": "",
		"last_sync_ts": 0.0,
		"dir_etags": {},
		"files": {},
		"folders": [],
		"meta_remote_etag": "",
		"meta_local_mtime": -1,
		"meta_local_size": -1,
		"meta_scoped_hash": "",
		"meta_notes_base": {}
	}
	if not FileAccess.file_exists(state_path):
		return def
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(state_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return def
	for k in def.keys():
		if parsed.has(k):
			def[k] = parsed[k]
	return def


func _save_state(st: Dictionary) -> void:
	NotesManager.atomic_write_text(state_path, JSON.stringify(st))


static func _should_skip_local_name(name: String) -> bool:
	if name.is_empty() or name.begins_with("."):
		return true
	if name.ends_with(".tmp") or name.ends_with(".sync.tmp"):
		return true
	if name == ".trash" or name == ".note_backups" or name == ".note_cache" or name == ".note_previews":
		return true
	return false


func _scan_local_tree(root_dir: String) -> Dictionary:
	var files: Dictionary = {}
	var folders: Dictionary = {}
	if not DirAccess.dir_exists_absolute(root_dir):
		return {"files": files, "folders": folders}
	var stack: Array[String] = [""]
	while not stack.is_empty():
		var rel_dir: String = stack.pop_back()
		var abs_dir := root_dir if rel_dir.is_empty() else (root_dir + "/" + rel_dir)
		var da := DirAccess.open(abs_dir)
		if da == null:
			continue
		da.list_dir_begin()
		var entry := da.get_next()
		while entry != "":
			if not _should_skip_local_name(entry):
				var rel := entry if rel_dir.is_empty() else (rel_dir + "/" + entry)
				var abs_p := abs_dir + "/" + entry
				if da.current_is_dir():
					folders[rel] = true
					stack.append(rel)
				else:
					var fsize := NotesManager._get_file_length(abs_p)
					if fsize >= 0:
						files[rel] = {
							"abs": abs_p,
							"size": fsize,
							"mtime": int(FileAccess.get_modified_time(abs_p))
						}
			entry = da.get_next()
		da.list_dir_end()
	return {"files": files, "folders": folders}


var _trash_stamp := 0                    # one for a whole sync, so that a note and its pictures are found together


# What was deleted on another device goes where the notes browser keeps deleted things, see _read_bucket() in
# notes_manager.gd: a folder "<time>_<name>" with the thing itself and where it came from.
func _move_local_to_trash(nb_root: String, abs_path: String, rel_path: String) -> void:
	if not FileAccess.file_exists(abs_path):
		return
	var home := rel_path.get_base_dir()
	var origin := home if home.ends_with("_assets") else rel_path
	var base := "%s/.trash/%d_%s" % [nb_root, _trash_stamp, origin.get_file().trim_suffix(".json").validate_filename()]
	var bucket := base
	var n := 1
	while DirAccess.dir_exists_absolute(bucket) and FileAccess.get_file_as_string(bucket + "/origin.txt") != origin:
		n += 1
		bucket = "%s_%d" % [base, n]
	var inside := bucket + "/" + origin.get_file() if origin != rel_path else bucket
	DirAccess.make_dir_recursive_absolute(inside)
	var of := FileAccess.open(bucket + "/origin.txt", FileAccess.WRITE)
	if of != null:
		of.store_string(origin)
		of.close()
	var dest := inside + "/" + rel_path.get_file()
	if DirAccess.rename_absolute(abs_path, dest) != OK and NotesManager._copy_file_chunked(abs_path, dest):
		DirAccess.remove_absolute(abs_path)


func _build_conflict_rel_path(rel_path: String, device_id: String) -> String:
	var dt := Time.get_datetime_dict_from_system()
	var stamp := "%04d-%02d-%02d_%02d%02d" % [int(dt["year"]), int(dt["month"]), int(dt["day"]), int(dt["hour"]), int(dt["minute"])]
	var base_dir := rel_path.get_base_dir()
	var fname := rel_path.get_file()
	var ext := fname.get_extension()
	var stem := fname.get_basename()
	var dev_tag := device_id.strip_edges()
	var label := "Conflict %s" % stamp if dev_tag.is_empty() else ("Conflict %s %s" % [dev_tag, stamp])
	var new_name := ("%s (%s).%s" % [stem, label, ext]) if not ext.is_empty() else ("%s (%s)" % [stem, label])
	return new_name if (base_dir.is_empty() or base_dir == ".") else (base_dir + "/" + new_name)


func _load_local_meta(nb_root: String) -> Dictionary:
	var p := nb_root + "/.browser_meta.json"
	if not FileAccess.file_exists(p):
		return {"sort_mode": "created", "collapsed_folders": {}, "last_folder": "", "notes": {}}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"sort_mode": "created", "collapsed_folders": {}, "last_folder": "", "notes": {}}
	var d: Dictionary = (parsed as Dictionary).duplicate(true)
	if not d.has("notes") or typeof(d["notes"]) != TYPE_DICTIONARY:
		d["notes"] = {}
	return d


func _merge_notes_meta(local_notes: Dictionary, remote_notes: Dictionary, base_notes: Dictionary) -> Dictionary:
	var keys: Dictionary = {}
	for k in local_notes.keys():
		keys[k] = true
	for k in remote_notes.keys():
		keys[k] = true

	var merged: Dictionary = {}
	var local_changed := false
	var remote_changed := false

	for k_var in keys.keys():
		var k := str(k_var)
		var l_entry: Dictionary = (local_notes[k] as Dictionary) if (local_notes.has(k) and typeof(local_notes[k]) == TYPE_DICTIONARY) else {}
		var r_entry: Dictionary = (remote_notes[k] as Dictionary) if (remote_notes.has(k) and typeof(remote_notes[k]) == TYPE_DICTIONARY) else {}
		var b_entry: Dictionary = (base_notes[k] as Dictionary) if (base_notes.has(k) and typeof(base_notes[k]) == TYPE_DICTIONARY) else {}

		if l_entry.is_empty():
			merged[k] = r_entry.duplicate(true)
			local_changed = true
			continue
		if r_entry.is_empty():
			merged[k] = l_entry.duplicate(true)
			remote_changed = true
			continue

		var l_created := float(l_entry.get("created_at", 0.0))
		var r_created := float(r_entry.get("created_at", 0.0))
		var m_created := l_created
		if l_created <= 0.0:
			m_created = r_created
		elif r_created > 0.0:
			m_created = minf(l_created, r_created)

		var l_opened := float(l_entry.get("last_opened_at", 0.0))
		var r_opened := float(r_entry.get("last_opened_at", 0.0))
		var m_opened := maxf(l_opened, r_opened)

		var l_pin := bool(l_entry.get("pinned", false))
		var r_pin := bool(r_entry.get("pinned", false))
		var m_pin := l_pin
		if l_pin != r_pin:
			if not b_entry.is_empty():
				var b_pin := bool(b_entry.get("pinned", false))
				if l_pin != b_pin and r_pin == b_pin:
					m_pin = l_pin
				elif r_pin != b_pin and l_pin == b_pin:
					m_pin = r_pin
				else:
					m_pin = true
			else:
				m_pin = true

		var out_e := {
			"created_at": m_created,
			"last_opened_at": m_opened,
			"pinned": m_pin
		}
		merged[k] = out_e
		if not is_equal_approx(m_created, l_created) or not is_equal_approx(m_opened, l_opened) or m_pin != l_pin:
			local_changed = true
		if not is_equal_approx(m_created, r_created) or not is_equal_approx(m_opened, r_opened) or m_pin != r_pin:
			remote_changed = true

	if local_notes.size() != merged.size():
		local_changed = true
	if remote_notes.size() != merged.size():
		remote_changed = true
	return {
		"merged": merged,
		"local_changed": local_changed,
		"remote_changed": remote_changed
	}


# Folder colors: {folder path: {"c": color or "", "t": time of the change}}; the newer change wins.
static func _merge_folder_colors(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate(true)
	for k in b:
		if b[k] is Dictionary and (not out.has(k) or float(b[k].get("t", 0.0)) > float((out[k] as Dictionary).get("t", 0.0))):
			out[k] = (b[k] as Dictionary).duplicate()
	return out


static func _meta_hash(notes: Dictionary, colors: Dictionary) -> String:
	return (JSON.stringify(notes) + ("" if colors.is_empty() else JSON.stringify(colors, "", true))).md5_text()


static func _extract_scoped_notes_meta(all_notes: Dictionary, local_folder: String) -> Dictionary:
	if local_folder.is_empty():
		return all_notes.duplicate(true)
	var prefix := local_folder + "/"
	var out: Dictionary = {}
	for k_var in all_notes.keys():
		var k := str(k_var)
		if k.begins_with(prefix):
			var rel_k := k.substr(prefix.length())
			if typeof(all_notes[k_var]) == TYPE_DICTIONARY:
				out[rel_k] = (all_notes[k_var] as Dictionary).duplicate(true)
	return out


static func _apply_scoped_notes_meta(all_notes: Dictionary, scoped_merged: Dictionary, local_folder: String) -> Dictionary:
	if local_folder.is_empty():
		return scoped_merged.duplicate(true)
	var prefix := local_folder + "/"
	var out: Dictionary = {}
	for k_var in all_notes.keys():
		var k := str(k_var)
		if not k.begins_with(prefix):
			if typeof(all_notes[k_var]) == TYPE_DICTIONARY:
				out[k] = (all_notes[k_var] as Dictionary).duplicate(true)
			else:
				out[k] = all_notes[k_var]
	for rel_k_var in scoped_merged.keys():
		var rel_k := str(rel_k_var)
		if typeof(scoped_merged[rel_k_var]) == TYPE_DICTIONARY:
			out[prefix + rel_k] = (scoped_merged[rel_k_var] as Dictionary).duplicate(true)
	return out


func _run_sync_worker(cfg: Dictionary, nb_root: String, st_path: String, force_full: bool) -> void:
	var result := _empty_result()
	_trash_stamp = int(Time.get_unix_time_from_system())
	var raw_url := str(cfg.get("url", "")).strip_edges()
	var user := str(cfg.get("username", "")).strip_edges()
	var pass_str := str(cfg.get("password", ""))
	var folder := _clean_remote_folder(str(cfg.get("remote_folder", DEFAULT_REMOTE_FOLDER)))
	var local_folder := clean_local_folder(str(cfg.get("local_folder", "")))
	var device_id := str(cfg.get("device_id", "")).strip_edges()

	var base_url := normalize_base_url(raw_url, user)
	var root_url := build_sync_root_url(raw_url, user, folder)
	if base_url.is_empty() or root_url.is_empty():
		result["ok"] = false
		result["error"] = "Invalid WebDAV URL."
		call_deferred("_on_sync_worker_done", result)
		return

	var scope_sig := "%s|%s|%s" % [base_url, folder, local_folder]
	var local_sync_root := nb_root if local_folder.is_empty() else (nb_root + "/" + local_folder)
	if not local_folder.is_empty() and not DirAccess.dir_exists_absolute(local_sync_root):
		DirAccess.make_dir_recursive_absolute(local_sync_root)

	var http := _WebDavHttp.new(user, pass_str)
	var st := _load_state()
	if scope_sig != str(st.get("scope_sig", "")):
		st["scope_sig"] = scope_sig
		st["root_etag"] = ""
		st["dir_etags"] = {}
		st["files"] = {}
		st["folders"] = []
		st["meta_remote_etag"] = ""
		st["meta_scoped_hash"] = ""
		st["meta_notes_base"] = {}
	var prev_files: Dictionary = (st.get("files", {}) as Dictionary).duplicate(true)
	var prev_dir_etags: Dictionary = (st.get("dir_etags", {}) as Dictionary).duplicate(true)
	var prev_folders: Dictionary = {}
	for pf in st.get("folders", []):
		prev_folders[str(pf)] = true

	# 1. Check remote sync root ETag (Depth: 0)
	_emit_progress_deferred("Checking Nextcloud...")
	var root_parts := _split_url(root_url)
	var root_decoded_path := _decode_uri_path(str(root_parts["path"]))
	var root_res := http.request("PROPFIND", root_url, {"Depth": "0", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
	if not bool(root_res.get("ok", false)):
		http.close()
		result["ok"] = false
		result["error"] = "Connection failed: %s" % str(root_res.get("error", "network error"))
		call_deferred("_on_sync_worker_done", result)
		return
	var root_code := int(root_res.get("code", 0))
	if root_code == 401 or root_code == 403:
		http.close()
		result["ok"] = false
		result["error"] = "Authentication failed (HTTP %d)." % root_code
		call_deferred("_on_sync_worker_done", result)
		return
	var created_dirs_cache: Dictionary = {}
	if root_code == 404:
		var mk_err := _ensure_remote_dir_chain(http, base_url, folder, created_dirs_cache)
		if not mk_err.is_empty():
			http.close()
			result["ok"] = false
			result["error"] = "Could not create remote folder '%s': %s" % [folder, mk_err]
			call_deferred("_on_sync_worker_done", result)
			return
		root_res = http.request("PROPFIND", root_url, {"Depth": "0", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
		root_code = int(root_res.get("code", 0))
		# The folder on the server was gone. That does not mean that every note here was deleted elsewhere: start over.
		prev_files.clear()
		prev_folders.clear()
		prev_dir_etags.clear()
		st["meta_notes_base"] = {}
		st["meta_remote_etag"] = ""
	if root_code != 207 and root_code != 200:
		http.close()
		result["ok"] = false
		result["error"] = "Server returned HTTP %d." % root_code
		call_deferred("_on_sync_worker_done", result)
		return

	var root_final_parts := _split_url(str(root_res.get("final_url", root_url)))
	if bool(root_final_parts.get("ok", false)):
		root_decoded_path = _decode_uri_path(str(root_final_parts["path"]))
	var root_etag := ""
	var root_entries := _parse_propfind_xml(root_res["body"], root_decoded_path)
	for ent in root_entries:
		if bool(ent["is_self"]):
			root_etag = str(ent["etag"])
			break

	# 2. Scan local notebooks tree (scoped to local_folder if set)
	var local_scan := _scan_local_tree(local_sync_root)
	var local_files: Dictionary = local_scan["files"]
	var local_folders: Dictionary = local_scan["folders"]

	var meta_abs := nb_root + "/.browser_meta.json"
	var meta_exists_local := FileAccess.file_exists(meta_abs)
	var meta_local_size := NotesManager._get_file_length(meta_abs) if meta_exists_local else -1
	var meta_local_mtime := int(FileAccess.get_modified_time(meta_abs)) if meta_exists_local else -1
	var local_meta := _load_local_meta(nb_root)
	var local_all_notes_meta: Dictionary = local_meta.get("notes", {})
	var local_scoped_notes_meta := _extract_scoped_notes_meta(local_all_notes_meta, local_folder)
	var local_all_colors: Dictionary = local_meta.get("folder_colors", {})
	var local_scoped_colors := _extract_scoped_notes_meta(local_all_colors, local_folder)
	var scoped_meta_hash := _meta_hash(local_scoped_notes_meta, local_scoped_colors)

	var any_local_diff := (local_files.size() != prev_files.size())
	if not any_local_diff:
		for rel in local_files.keys():
			if not prev_files.has(rel):
				any_local_diff = true
				break
			var lf: Dictionary = local_files[rel]
			var bf: Dictionary = prev_files[rel]
			if int(lf["size"]) != int(bf.get("local_size", -1)) or int(lf["mtime"]) != int(bf.get("local_mtime", -1)):
				any_local_diff = true
				break
	if not any_local_diff and scoped_meta_hash != str(st.get("meta_scoped_hash", "")):
		any_local_diff = true

	# 3. Fast-path: 1 tiny PROPFIND when neither remote root ETag nor local files changed
	if not force_full and not root_etag.is_empty() and root_etag == str(st.get("root_etag", "")) and not any_local_diff:
		http.close()
		result["skipped_fast"] = true
		result["sync_ts"] = Time.get_unix_time_from_system()
		st["last_sync_ts"] = result["sync_ts"]
		_save_state(st)
		call_deferred("_on_sync_worker_done", result)
		return

	# 4. Remote BFS scan (PROPFIND Depth: 1) with _assets ETag reuse
	_emit_progress_deferred("Scanning remote folders...")
	var remote_files: Dictionary = {}
	var remote_dirs: Dictionary = {}
	var new_dir_etags: Dictionary = {}
	var remote_meta_etag := ""
	var has_remote_meta := false
	var dir_queue: Array[String] = [""]

	while not dir_queue.is_empty():
		var rel_dir: String = dir_queue.pop_back()
		var d_url := root_url if rel_dir.is_empty() else (root_url + _encode_rel_path(rel_dir, true))
		var d_parts := _split_url(d_url)
		var d_decoded := _decode_uri_path(str(d_parts["path"]))
		var d_res := http.request("PROPFIND", d_url, {"Depth": "1", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
		if not bool(d_res.get("ok", false)):
			http.close()
			result["ok"] = false
			result["error"] = "Failed listing '%s': %s" % [rel_dir, str(d_res.get("error", "network error"))]
			call_deferred("_on_sync_worker_done", result)
			return
		var d_code := int(d_res.get("code", 0))
		if d_code != 207 and d_code != 200:
			if d_code == 404:
				continue
			http.close()
			result["ok"] = false
			result["error"] = "HTTP %d listing '%s'" % [d_code, rel_dir]
			call_deferred("_on_sync_worker_done", result)
			return
		var d_final_parts := _split_url(str(d_res.get("final_url", d_url)))
		if bool(d_final_parts.get("ok", false)):
			d_decoded = _decode_uri_path(str(d_final_parts["path"]))
		var entries := _parse_propfind_xml(d_res["body"], d_decoded)
		if entries.is_empty():
			# A folder always lists at least itself. Taking this for an empty one would delete what is here.
			http.close()
			result["ok"] = false
			result["error"] = "Unreadable listing of '%s'" % rel_dir
			call_deferred("_on_sync_worker_done", result)
			return
		for ent in entries:
			if bool(ent["is_self"]):
				if not rel_dir.is_empty():
					new_dir_etags[rel_dir] = str(ent["etag"])
				continue
			var name := str(ent["name"])
			if name.is_empty() or name.ends_with(".tmp") or name.ends_with(".sync.tmp"):
				continue
			var child_rel := name if rel_dir.is_empty() else (rel_dir + "/" + name)
			if bool(ent["is_dir"]):
				if _should_skip_local_name(name):
					continue
				remote_dirs[child_rel] = true
				var ch_etag := str(ent["etag"])
				new_dir_etags[child_rel] = ch_etag
				# ETag fast-skip for unchanged *_assets folders
				if not force_full and name.ends_with("_assets") and not ch_etag.is_empty() and ch_etag == str(prev_dir_etags.get(child_rel, "")):
					var prefix := child_rel + "/"
					var cached_count := 0
					for pk in prev_files.keys():
						if str(pk).begins_with(prefix):
							var pf_e: Dictionary = prev_files[pk]
							remote_files[pk] = {
								"etag": str(pf_e.get("remote_etag", "")),
								"size": int(pf_e.get("remote_size", -1)),
								"from_cache": true
							}
							cached_count += 1
					if cached_count > 0:
						continue
				dir_queue.append(child_rel)
			else:
				if child_rel == ".browser_meta.json":
					has_remote_meta = true
					remote_meta_etag = str(ent["etag"])
					continue
				if _should_skip_local_name(name):
					continue
				remote_files[child_rel] = {
					"etag": str(ent["etag"]),
					"size": int(ent["size"]),
					"from_cache": false
				}

	if remote_files.is_empty() and prev_files.size() >= 3 and not local_files.is_empty():
		# All of it gone at once: rather a server that was set up anew than somebody who deleted every note.
		prev_files.clear()
		prev_folders.clear()

	# 5. 3-way sync per relative file path
	var all_keys: Dictionary = {}
	for k in local_files.keys():
		all_keys[k] = true
	for k in remote_files.keys():
		all_keys[k] = true
	for k in prev_files.keys():
		all_keys[k] = true

	var new_files_state: Dictionary = {}
	var sorted_keys: Array = all_keys.keys()
	# Pictures and PDFs first: wherever a note arrives, what it shows is there already.
	sorted_keys.sort_custom(func(a: String, b: String) -> bool:
		var an := a.ends_with(".json")
		var bn := b.ends_with(".json")
		return a < b if an == bn else bn
	)
	var total_files := sorted_keys.size()
	var done_idx := 0
	var downloaded_notes: Array = []
	var downloaded_sums := {}
	var errors: Array[String] = []

	for k_var in sorted_keys:
		done_idx += 1
		var rel := str(k_var)
		var has_l := local_files.has(rel)
		var has_r := remote_files.has(rel)
		var base: Dictionary = prev_files[rel] if prev_files.has(rel) else {}
		var has_b := not base.is_empty()

		if not has_l and not has_r:
			continue

		var local_changed := false
		var local_md5 := ""
		var l_size := -1
		var l_mtime := -1
		var l_abs := local_sync_root + "/" + rel
		var full_rel := rel if local_folder.is_empty() else (local_folder + "/" + rel)
		if has_l:
			var lf: Dictionary = local_files[rel]
			l_size = int(lf["size"])
			l_mtime = int(lf["mtime"])
			if not has_b:
				local_changed = true
			elif l_size != int(base.get("local_size", -1)) or l_mtime != int(base.get("local_mtime", -1)):
				local_md5 = FileAccess.get_md5(l_abs)
				if local_md5 != str(base.get("local_md5", "")):
					local_changed = true

		var remote_changed := false
		var r_etag := ""
		var r_size := -1
		if has_r:
			var rf: Dictionary = remote_files[rel]
			r_etag = str(rf["etag"])
			r_size = int(rf["size"])
			if not has_b:
				remote_changed = true
			elif not bool(rf.get("from_cache", false)):
				if not r_etag.is_empty() and not str(base.get("remote_etag", "")).is_empty():
					remote_changed = (r_etag != str(base.get("remote_etag", "")))
				elif r_size >= 0:
					remote_changed = (r_size != int(base.get("remote_size", -1)))

		# Decide action
		if has_l and has_r:
			if not local_changed and not remote_changed:
				new_files_state[rel] = {
					"local_mtime": l_mtime,
					"local_size": l_size,
					"local_md5": str(base.get("local_md5", "")),
					"remote_etag": r_etag,
					"remote_size": r_size
				}
			elif local_changed and not remote_changed:
				_emit_progress_deferred("Uploading %s (%d/%d)..." % [rel.get_file(), done_idx, total_files])
				# Before sending it: if it is written to meanwhile, the next sync must see that.
				if local_md5.is_empty():
					local_md5 = FileAccess.get_md5(l_abs)
				var up := _upload_file(http, base_url, root_url, folder, rel, l_abs, created_dirs_cache)
				if bool(up["ok"]):
					result["uploaded"] = int(result["uploaded"]) + 1
					new_files_state[rel] = {
						"local_mtime": l_mtime,
						"local_size": l_size,
						"local_md5": local_md5,
						"remote_etag": str(up["etag"]),
						"remote_size": l_size
					}
				else:
					errors.append("Upload '%s': %s" % [rel, str(up["error"])])
					if has_b:
						new_files_state[rel] = base
			elif not local_changed and remote_changed:
				_emit_progress_deferred("Downloading %s (%d/%d)..." % [rel.get_file(), done_idx, total_files])
				var dl := _download_file(http, root_url, rel, l_abs, rel.ends_with(".json"), l_size, l_mtime, r_etag, r_size)
				if bool(dl.get("newer", false)):
					# Written to here since the sync began. The next one finds both changed and keeps both.
					if has_b:
						new_files_state[rel] = base
					result["again"] = true
				elif bool(dl["ok"]):
					result["downloaded"] = int(result["downloaded"]) + 1
					if rel.ends_with(".json"):
						downloaded_notes.append(full_rel)
						NotesManager.Versions.keep(l_abs, "sync")     # the note may be open, and saved again right away
						downloaded_sums[full_rel] = FileAccess.get_md5(l_abs)
					var new_sz := NotesManager._get_file_length(l_abs)
					var new_mt := int(FileAccess.get_modified_time(l_abs))
					var new_md5 := FileAccess.get_md5(l_abs)
					new_files_state[rel] = {
						"local_mtime": new_mt,
						"local_size": new_sz,
						"local_md5": new_md5,
						"remote_etag": str(dl["etag"]) if not str(dl["etag"]).is_empty() else r_etag,
						"remote_size": new_sz
					}
				else:
					errors.append("Download '%s': %s" % [rel, str(dl["error"])])
					if has_b:
						new_files_state[rel] = base
			else:
				# Both changed: conflict check
				if rel.ends_with(".json"):
					_emit_progress_deferred("Resolving conflict: %s..." % rel.get_file())
					var tmp_p := l_abs + ".conflict.tmp"
					var dl_c := _download_file_to_raw(http, root_url, rel, tmp_p, r_etag, r_size)
					if bool(dl_c["ok"]):
						if local_md5.is_empty():
							local_md5 = FileAccess.get_md5(l_abs)
						var rem_md5 := FileAccess.get_md5(tmp_p)
						if local_md5 == rem_md5:
							DirAccess.remove_absolute(tmp_p)
							new_files_state[rel] = {
								"local_mtime": l_mtime,
								"local_size": l_size,
								"local_md5": local_md5,
								"remote_etag": str(dl_c["etag"]) if not str(dl_c["etag"]).is_empty() else r_etag,
								"remote_size": l_size
							}
						else:
							var conflict_rel := _build_conflict_rel_path(rel, device_id)
							var conflict_abs := local_sync_root + "/" + conflict_rel
							var c_dir := conflict_abs.get_base_dir()
							if not DirAccess.dir_exists_absolute(c_dir):
								DirAccess.make_dir_recursive_absolute(c_dir)
							if DirAccess.rename_absolute(tmp_p, conflict_abs) == OK:
								result["conflicts"] = int(result["conflicts"]) + 1
								downloaded_notes.append(conflict_rel if local_folder.is_empty() else (local_folder + "/" + conflict_rel))
								# Upload local version to canonical path and conflict copy so neither is ever lost
								var up_loc := _upload_file(http, base_url, root_url, folder, rel, l_abs, created_dirs_cache)
								if bool(up_loc["ok"]):
									result["uploaded"] = int(result["uploaded"]) + 1
									new_files_state[rel] = {
										"local_mtime": l_mtime,
										"local_size": l_size,
										"local_md5": local_md5,
										"remote_etag": str(up_loc["etag"]),
										"remote_size": l_size
									}
								else:
									errors.append("Upload '%s': %s" % [rel, str(up_loc["error"])])
									new_files_state[rel] = {
										"local_mtime": -1,
										"local_size": -1,
										"local_md5": str(base.get("local_md5", "")),
										"remote_etag": str(dl_c["etag"]) if not str(dl_c["etag"]).is_empty() else r_etag,
										"remote_size": r_size
									}
								var up_cf := _upload_file(http, base_url, root_url, folder, conflict_rel, conflict_abs, created_dirs_cache)
								if bool(up_cf["ok"]):
									new_files_state[conflict_rel] = {
										"local_mtime": int(FileAccess.get_modified_time(conflict_abs)),
										"local_size": NotesManager._get_file_length(conflict_abs),
										"local_md5": rem_md5,
										"remote_etag": str(up_cf["etag"]),
										"remote_size": NotesManager._get_file_length(conflict_abs)
									}
								else:
									errors.append("Upload '%s': %s" % [conflict_rel, str(up_cf["error"])])
							else:
								DirAccess.remove_absolute(tmp_p)
								errors.append("Could not save conflict copy for '%s'" % rel)
								if has_b:
									new_files_state[rel] = base
					else:
						errors.append("Conflict fetch '%s': %s" % [rel, str(dl_c["error"])])
						if has_b:
							new_files_state[rel] = base
				else:
					# Binary asset: if sizes match keep safely, else keep local
					if l_size == r_size:
						if local_md5.is_empty():
							local_md5 = FileAccess.get_md5(l_abs)
						new_files_state[rel] = {
							"local_mtime": l_mtime,
							"local_size": l_size,
							"local_md5": local_md5,
							"remote_etag": r_etag,
							"remote_size": r_size
						}
					elif has_b:
						new_files_state[rel] = base
		elif has_l and not has_r:
			if has_b and not local_changed and not _is_as_seen(l_abs, l_size, l_mtime):
				result["again"] = true        # written to since the sync began: it stays, and goes up next time
			elif has_b and not local_changed:
				# Deleted remotely while unchanged locally -> move safely to local .trash/
				_move_local_to_trash(nb_root, l_abs, full_rel)
				result["deleted_local"] = int(result["deleted_local"]) + 1
			else:
				_emit_progress_deferred("Uploading %s (%d/%d)..." % [rel.get_file(), done_idx, total_files])
				# Before sending it: if it is written to meanwhile, the next sync must see that.
				if local_md5.is_empty():
					local_md5 = FileAccess.get_md5(l_abs)
				var up := _upload_file(http, base_url, root_url, folder, rel, l_abs, created_dirs_cache)
				if bool(up["ok"]):
					result["uploaded"] = int(result["uploaded"]) + 1
					new_files_state[rel] = {
						"local_mtime": l_mtime,
						"local_size": l_size,
						"local_md5": local_md5,
						"remote_etag": str(up["etag"]),
						"remote_size": l_size
					}
				else:
					errors.append("Upload '%s': %s" % [rel, str(up["error"])])
		elif not has_l and has_r:
			if has_b and not remote_changed:
				# Deleted locally while unchanged remotely -> delete remotely
				var del_url := root_url + _encode_rel_path(rel, false)
				var del_res := http.request("DELETE", del_url)
				var dcode := int(del_res.get("code", 0))
				if bool(del_res.get("ok", false)) and (dcode == 204 or dcode == 200 or dcode == 404):
					result["deleted_remote"] = int(result["deleted_remote"]) + 1
				else:
					errors.append("Remote delete '%s': HTTP %d" % [rel, dcode])
					new_files_state[rel] = base
			else:
				_emit_progress_deferred("Downloading %s (%d/%d)..." % [rel.get_file(), done_idx, total_files])
				var dl := _download_file(http, root_url, rel, l_abs, rel.ends_with(".json"), l_size, l_mtime, r_etag, r_size)
				if bool(dl.get("newer", false)):
					# Written to here since the sync began. The next one finds both changed and keeps both.
					if has_b:
						new_files_state[rel] = base
					result["again"] = true
				elif bool(dl["ok"]):
					result["downloaded"] = int(result["downloaded"]) + 1
					if rel.ends_with(".json"):
						downloaded_notes.append(full_rel)
						NotesManager.Versions.keep(l_abs, "sync")     # the note may be open, and saved again right away
						downloaded_sums[full_rel] = FileAccess.get_md5(l_abs)
					var new_sz := NotesManager._get_file_length(l_abs)
					var new_mt := int(FileAccess.get_modified_time(l_abs))
					var new_md5 := FileAccess.get_md5(l_abs)
					new_files_state[rel] = {
						"local_mtime": new_mt,
						"local_size": new_sz,
						"local_md5": new_md5,
						"remote_etag": str(dl["etag"]) if not str(dl["etag"]).is_empty() else r_etag,
						"remote_size": new_sz
					}
				else:
					errors.append("Download '%s': %s" % [rel, str(dl["error"])])

	# 6. Mirror empty notebook folders
	var new_folders_list: Array = []
	var folder_set: Dictionary = {}
	var rd_sorted: Array = remote_dirs.keys()
	rd_sorted.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for rd in rd_sorted:
		var rds := str(rd)
		if rds.ends_with("_assets"):
			continue
		if not local_folders.has(rds) and not prev_folders.has(rds):
			var abs_d := local_sync_root + "/" + rds
			if not DirAccess.dir_exists_absolute(abs_d):
				DirAccess.make_dir_recursive_absolute(abs_d)
			folder_set[rds] = true
		elif not local_folders.has(rds) and prev_folders.has(rds):
			var abs_d := local_sync_root + "/" + rds
			if DirAccess.dir_exists_absolute(abs_d):
				folder_set[rds] = true
			else:
				var pfx := rds + "/"
				var has_remote_child := false
				for rf_k in remote_files.keys():
					if str(rf_k).begins_with(pfx):
						has_remote_child = true
						break
				if not has_remote_child:
					for rd_k in remote_dirs.keys():
						if str(rd_k).begins_with(pfx):
							has_remote_child = true
							break
				var del_d_url := root_url + _encode_rel_path(rds, true)
				if not has_remote_child:
					# Deleting takes everything inside along: look again, and only take what is really empty.
					var look := http.request("PROPFIND", del_d_url, {"Depth": "1", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
					var look_parts := _split_url(str(look.get("final_url", del_d_url)))
					var inside: Array = []
					if bool(look.get("ok", false)) and int(look.get("code", 0)) in [200, 207] and bool(look_parts.get("ok", false)):
						inside = _parse_propfind_xml(look["body"], _decode_uri_path(str(look_parts["path"])))
					has_remote_child = inside.size() != 1 or not bool(inside[0]["is_self"])
				if has_remote_child:
					folder_set[rds] = true
				else:
					var del_d_res := http.request("DELETE", del_d_url)
					var d_code := int(del_d_res.get("code", 0))
					if bool(del_d_res.get("ok", false)) and (d_code == 204 or d_code == 200 or d_code == 404):
						remote_dirs.erase(rds)
						result["deleted_remote"] = int(result["deleted_remote"]) + 1
					else:
						errors.append("Remote delete folder '%s': HTTP %d" % [rds, d_code])
						folder_set[rds] = true
		elif local_folders.has(rds):
			folder_set[rds] = true
	var ld_sorted: Array = local_folders.keys()
	ld_sorted.sort_custom(func(a: String, b: String) -> bool: return a.length() > b.length())
	for ld in ld_sorted:
		var lds := str(ld)
		if lds.ends_with("_assets"):
			continue
		if not remote_dirs.has(lds) and not prev_folders.has(lds):
			var mk := _ensure_remote_dir_chain(http, base_url, folder + "/" + lds, created_dirs_cache)
			if mk.is_empty():
				folder_set[lds] = true
		elif not remote_dirs.has(lds) and prev_folders.has(lds):
			var abs_d := local_sync_root + "/" + lds
			if DirAccess.dir_exists_absolute(abs_d) and DirAccess.get_files_at(abs_d).is_empty() and DirAccess.get_directories_at(abs_d).is_empty():
				if DirAccess.remove_absolute(abs_d) != OK:
					folder_set[lds] = true
				else:
					result["deleted_local"] = int(result["deleted_local"]) + 1
			else:
				folder_set[lds] = true
		else:
			folder_set[lds] = true
	for fk in folder_set.keys():
		new_folders_list.append(str(fk))
	new_folders_list.sort()

	# 7. Smart .browser_meta.json merge (scoped to local_folder when set)
	var prev_meta_notes: Dictionary = (st.get("meta_notes_base", {}) as Dictionary).duplicate(true)
	var new_meta_notes_base: Dictionary = prev_meta_notes.duplicate(true)
	var new_meta_remote_etag := str(st.get("meta_remote_etag", ""))
	var need_meta_fetch := has_remote_meta and (force_full or remote_meta_etag != new_meta_remote_etag)
	var local_meta_changed := (scoped_meta_hash != str(st.get("meta_scoped_hash", "")))
	var meta_updated := false
	var final_scoped_meta_hash := scoped_meta_hash

	if need_meta_fetch or (local_meta_changed and (not local_scoped_notes_meta.is_empty() or not local_scoped_colors.is_empty() or has_remote_meta)):
		var remote_notes_meta: Dictionary = {}
		var remote_colors: Dictionary = {}
		var meta_unread := false
		if has_remote_meta:
			var m_res := http.request("GET", root_url + _encode_segment(".browser_meta.json"))
			meta_unread = not bool(m_res.get("ok", false)) or int(m_res.get("code", 0)) != 200
			if meta_unread:
				errors.append("Could not read .browser_meta.json")
			else:
				var m_parsed: Variant = JSON.parse_string((m_res["body"] as PackedByteArray).get_string_from_utf8())
				if m_parsed is Dictionary and m_parsed.has("notes") and typeof(m_parsed["notes"]) == TYPE_DICTIONARY:
					remote_notes_meta = m_parsed["notes"]
				if m_parsed is Dictionary and m_parsed.get("folder_colors") is Dictionary:
					remote_colors = m_parsed["folder_colors"]
				if not str(m_res.get("etag", "")).is_empty():
					remote_meta_etag = str(m_res["etag"])
		var m_out := _merge_notes_meta(local_scoped_notes_meta, remote_notes_meta, prev_meta_notes)
		var merged_scoped_notes: Dictionary = m_out["merged"]
		var merged_colors := _merge_folder_colors(local_scoped_colors, remote_colors)
		var colors_new_here := _meta_hash({}, merged_colors) != _meta_hash({}, local_scoped_colors)
		var colors_new_there := _meta_hash({}, merged_colors) != _meta_hash({}, remote_colors)
		var meta_put_ok := true
		if bool(m_out["local_changed"]) or colors_new_here:
			var fresh_meta := _load_local_meta(nb_root)
			fresh_meta["folder_colors"] = _apply_scoped_notes_meta(fresh_meta.get("folder_colors", {}), merged_colors, local_folder)
			fresh_meta["notes"] = _apply_scoped_notes_meta(fresh_meta.get("notes", {}), merged_scoped_notes, local_folder)
			if not DirAccess.dir_exists_absolute(nb_root):
				DirAccess.make_dir_recursive_absolute(nb_root)
			NotesManager.atomic_write_text(meta_abs, JSON.stringify(fresh_meta))
			meta_updated = true
		if meta_unread:
			pass                          # writing now would drop what only the server has
		elif bool(m_out["remote_changed"]) or colors_new_there or (not has_remote_meta and (not merged_scoped_notes.is_empty() or not merged_colors.is_empty())):
			var up_body := JSON.stringify({"notes": merged_scoped_notes, "folder_colors": merged_colors}).to_utf8_buffer()
			var up_m := http.request("PUT", root_url + _encode_segment(".browser_meta.json"), {"Content-Type": "application/json; charset=utf-8"}, up_body)
			var up_code := int(up_m.get("code", 0))
			if bool(up_m.get("ok", false)) and (up_code == 200 or up_code == 201 or up_code == 204):
				new_meta_remote_etag = str(up_m.get("etag", ""))
			else:
				meta_put_ok = false
				final_scoped_meta_hash = str(st.get("meta_scoped_hash", ""))
				errors.append("Upload '.browser_meta.json': %s" % (str(up_m.get("error", "network error")) if not bool(up_m.get("ok", false)) else ("HTTP %d" % up_code)))
		else:
			new_meta_remote_etag = remote_meta_etag
		if not meta_unread and meta_put_ok:
			new_meta_notes_base = merged_scoped_notes.duplicate(true)
			final_scoped_meta_hash = _meta_hash(merged_scoped_notes, merged_colors)
	# 8. Refresh final root ETag & save state
	var final_root_etag := root_etag
	if int(result["uploaded"]) > 0 or int(result["deleted_remote"]) > 0 or meta_updated or errors.is_empty():
		var f_res := http.request("PROPFIND", root_url, {"Depth": "0", "Content-Type": "application/xml; charset=utf-8"}, PROPFIND_BODY.to_utf8_buffer())
		if bool(f_res.get("ok", false)) and (int(f_res.get("code", 0)) == 207 or int(f_res.get("code", 0)) == 200):
			var f_ents := _parse_propfind_xml(f_res["body"], root_decoded_path)
			for ent in f_ents:
				if bool(ent["is_self"]):
					final_root_etag = str(ent["etag"])
					break
	http.close()

	var final_meta_size := NotesManager._get_file_length(meta_abs) if FileAccess.file_exists(meta_abs) else -1
	var final_meta_mtime := int(FileAccess.get_modified_time(meta_abs)) if FileAccess.file_exists(meta_abs) else -1
	var now_ts := Time.get_unix_time_from_system()
	st["scope_sig"] = scope_sig
	st["root_etag"] = final_root_etag if errors.is_empty() else ""
	st["last_sync_ts"] = now_ts
	st["dir_etags"] = new_dir_etags
	st["files"] = new_files_state
	st["folders"] = new_folders_list
	st["meta_remote_etag"] = new_meta_remote_etag
	st["meta_local_size"] = final_meta_size
	st["meta_local_mtime"] = final_meta_mtime
	st["meta_scoped_hash"] = final_scoped_meta_hash
	st["meta_notes_base"] = new_meta_notes_base
	_save_state(st)

	result["downloaded_notes"] = downloaded_notes
	result["downloaded_sums"] = downloaded_sums
	result["meta_updated"] = meta_updated
	result["sync_ts"] = now_ts
	if not errors.is_empty():
		result["ok"] = false
		result["error"] = "; ".join(errors)
	call_deferred("_on_sync_worker_done", result)


func _upload_file(http: _WebDavHttp, base_url: String, root_url: String, sync_folder: String, rel: String, abs_path: String, created_cache: Dictionary) -> Dictionary:
	var rel_dir := rel.get_base_dir()
	if not rel_dir.is_empty() and rel_dir != ".":
		var mk_err := _ensure_remote_dir_chain(http, base_url, sync_folder + "/" + rel_dir, created_cache)
		if not mk_err.is_empty():
			return {"ok": false, "error": mk_err}
	var ctype := "application/json; charset=utf-8" if rel.ends_with(".json") else ("application/pdf" if rel.ends_with(".pdf") else "application/octet-stream")
	var put_url := root_url + _encode_rel_path(rel, false)
	var res := http.put_file(put_url, abs_path, {"Content-Type": ctype})
	if not bool(res.get("ok", false)):
		return {"ok": false, "error": str(res.get("error", "network error"))}
	var code := int(res.get("code", 0))
	if code == 200 or code == 201 or code == 204:
		var etag := str(res.get("etag", ""))
		if etag.is_empty():
			var hres := http.request("HEAD", put_url)
			if bool(hres.get("ok", false)):
				etag = str(hres.get("etag", ""))
		return {"ok": true, "etag": etag}
	return {"ok": false, "error": "HTTP %d" % code}


# Whether a file still is what the sync saw when it began. size -1: there was none
static func _is_as_seen(abs_path: String, size: int, mtime: int) -> bool:
	if not FileAccess.file_exists(abs_path):
		return size < 0
	return NotesManager._get_file_length(abs_path) == size and int(FileAccess.get_modified_time(abs_path)) == mtime


func _download_file(http: _WebDavHttp, root_url: String, rel: String, abs_path: String, backup_existing: bool, seen_size: int, seen_mtime: int, expected_etag: String = "", expected_size: int = -1) -> Dictionary:
	var base_dir := abs_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(base_dir):
		DirAccess.make_dir_recursive_absolute(base_dir)
	var tmp_p := abs_path + ".sync.tmp"
	var res := _download_file_to_raw(http, root_url, rel, tmp_p, expected_etag, expected_size)
	if not bool(res["ok"]):
		return res
	if not _is_as_seen(abs_path, seen_size, seen_mtime):
		DirAccess.remove_absolute(tmp_p)
		return {"ok": true, "newer": true}
	if backup_existing and FileAccess.file_exists(abs_path) and NotesManager._get_file_length(abs_path) > 0:
		NotesManager.Versions.keep(abs_path, "sync")
		var bak_p := NotesManager.get_note_backup_path(abs_path)
		var bak_dir := bak_p.get_base_dir()
		if not DirAccess.dir_exists_absolute(bak_dir):
			DirAccess.make_dir_recursive_absolute(bak_dir)
		var existing := FileAccess.get_file_as_bytes(abs_path)
		var bf := FileAccess.open(bak_p, FileAccess.WRITE)
		if bf != null:
			bf.store_buffer(existing)
			bf.close()
	if DirAccess.rename_absolute(tmp_p, abs_path) != OK:
		if FileAccess.file_exists(abs_path):
			DirAccess.remove_absolute(abs_path)
		if DirAccess.rename_absolute(tmp_p, abs_path) != OK:
			DirAccess.remove_absolute(tmp_p)
			return {"ok": false, "error": "Failed to move temp download into place"}
	return res


func _download_file_to_raw(http: _WebDavHttp, root_url: String, rel: String, out_path: String, expected_etag: String = "", expected_size: int = -1) -> Dictionary:
	var get_url := root_url + _encode_rel_path(rel, false)
	var res := http.get_to_file(get_url, out_path)
	if not bool(res.get("ok", false)):
		if FileAccess.file_exists(out_path):
			DirAccess.remove_absolute(out_path)
		return {"ok": false, "error": str(res.get("error", "network error"))}
	var code := int(res.get("code", 0))
	if code == 200:
		var dl_etag := str(res.get("etag", ""))
		if bool(res.get("unframed_eof", false)) and expected_size >= 0 and (dl_etag.is_empty() or expected_etag.is_empty() or dl_etag == expected_etag) and NotesManager._get_file_length(out_path) != expected_size:
			if FileAccess.file_exists(out_path):
				DirAccess.remove_absolute(out_path)
			return {"ok": false, "error": "Incomplete response body"}
		return {"ok": true, "etag": dl_etag}
	if FileAccess.file_exists(out_path):
		DirAccess.remove_absolute(out_path)
	return {"ok": false, "error": "HTTP %d" % code}


# ---------------------------------------------------------------- Pure-GDScript HTTP/1.1 + TLS Client

class _WebDavHttp extends RefCounted:
	var _auth_header: String = ""
	var _tcp: StreamPeerTCP = null
	var _tls: StreamPeerTLS = null
	var _conn_scheme: String = ""
	var _conn_host: String = ""
	var _conn_port: int = 0
	var _rbuf: PackedByteArray = PackedByteArray()
	var _rbuf_pos: int = 0
	var _body_buf: PackedByteArray = PackedByteArray()

	func _init(user: String, password: String) -> void:
		var token := Marshalls.utf8_to_base64("%s:%s" % [user, password])
		_auth_header = "Basic " + token

	func close() -> void:
		if _tls != null:
			_tls.disconnect_from_stream()
			_tls = null
		if _tcp != null:
			_tcp.disconnect_from_host()
			_tcp = null
		_conn_scheme = ""
		_conn_host = ""
		_conn_port = 0
		_rbuf.clear()
		_rbuf_pos = 0

	func _ensure_connected(scheme: String, host: String, port: int) -> String:
		if _conn_scheme == scheme and _conn_host == host and _conn_port == port and _tcp != null:
			_tcp.poll()
			if _tls != null:
				_tls.poll()
				if _tls.get_status() == StreamPeerTLS.STATUS_CONNECTED:
					return ""
			elif _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED:
				return ""
		close()
		_tcp = StreamPeerTCP.new()
		var err := _tcp.connect_to_host(host, port)
		if err != OK:
			close()
			return "connect error (%d)" % err
		var deadline := Time.get_ticks_msec() + CONNECT_TIMEOUT_MS
		while Time.get_ticks_msec() < deadline:
			_tcp.poll()
			var st := _tcp.get_status()
			if st == StreamPeerTCP.STATUS_CONNECTED:
				break
			if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
				close()
				return "could not reach %s:%d" % [host, port]
			OS.delay_msec(4)
		if _tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			close()
			return "connection timed out"
		if scheme == "https":
			_tls = StreamPeerTLS.new()
			var t_err := _tls.connect_to_stream(_tcp, host, TLSOptions.client())
			if t_err != OK:
				close()
				return "TLS init error (%d)" % t_err
			while Time.get_ticks_msec() < deadline:
				_tls.poll()
				var tst := _tls.get_status()
				if tst == StreamPeerTLS.STATUS_CONNECTED:
					break
				if tst != StreamPeerTLS.STATUS_HANDSHAKING:
					close()
					return "TLS handshake failed (%d)" % tst
				OS.delay_msec(4)
			if _tls.get_status() != StreamPeerTLS.STATUS_CONNECTED:
				close()
				return "TLS handshake timed out"
		_conn_scheme = scheme
		_conn_host = host
		_conn_port = port
		return ""

	func _active_peer() -> StreamPeer:
		return _tls if _tls != null else _tcp

	func _poll_peer() -> bool:
		if _tcp == null:
			return false
		_tcp.poll()
		if _tls != null:
			_tls.poll()
			return _tls.get_status() == StreamPeerTLS.STATUS_CONNECTED
		return _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED

	func _write_all(bytes: PackedByteArray) -> bool:
		var peer := _active_peer()
		if peer == null:
			return false
		var off := 0
		var total := bytes.size()
		var deadline := Time.get_ticks_msec() + IO_TIMEOUT_MS
		while off < total:
			if not _poll_peer():
				return false
			var slice := bytes.slice(off, mini(total, off + STREAM_CHUNK_SIZE))
			var wr: Array = peer.put_partial_data(slice)
			if int(wr[0]) != OK:
				return false
			var sent := int(wr[1])
			if sent > 0:
				off += sent
				deadline = Time.get_ticks_msec() + IO_TIMEOUT_MS
			else:
				if Time.get_ticks_msec() >= deadline:
					return false
				OS.delay_msec(2)
		return true

	func _read_more(timeout_ms: int = IO_TIMEOUT_MS) -> int:
		var peer := _active_peer()
		if peer == null:
			return -1
		var deadline := Time.get_ticks_msec() + timeout_ms
		while Time.get_ticks_msec() < deadline:
			var connected := _poll_peer()
			if not connected:
				return 0
			var avail := peer.get_available_bytes()
			if avail > 0:
				var rd: Array = peer.get_partial_data(mini(avail, STREAM_CHUNK_SIZE))
				if int(rd[0]) == OK:
					var chunk: PackedByteArray = rd[1]
					if not chunk.is_empty():
						if _rbuf_pos >= _rbuf.size():
							_rbuf = chunk
							_rbuf_pos = 0
						else:
							if _rbuf_pos > 32768:
								_rbuf = _rbuf.slice(_rbuf_pos)
								_rbuf_pos = 0
							_rbuf.append_array(chunk)
						return chunk.size()
			if not connected:
				return 0
			OS.delay_msec(2)
		return -1

	func _read_line() -> Variant:
		while true:
			var n := _rbuf.size()
			for i in range(_rbuf_pos, n):
				if _rbuf[i] == 10:
					var end_i := i - 1 if (i > _rbuf_pos and _rbuf[i - 1] == 13) else i
					var line := _rbuf.slice(_rbuf_pos, end_i).get_string_from_utf8()
					_rbuf_pos = i + 1
					return line
			var got := _read_more()
			if got <= 0:
				if _rbuf_pos < _rbuf.size():
					var tail := _rbuf.slice(_rbuf_pos).get_string_from_utf8()
					_rbuf_pos = _rbuf.size()
					return tail
				return null
		return null

	func _read_exact_to(n_bytes: int, sink_file: FileAccess) -> bool:
		var remain := n_bytes
		while remain > 0:
			var avail_buf := _rbuf.size() - _rbuf_pos
			if avail_buf > 0:
				var take := mini(remain, avail_buf)
				var part := _rbuf.slice(_rbuf_pos, _rbuf_pos + take)
				_rbuf_pos += take
				remain -= take
				if sink_file != null:
					if not sink_file.store_buffer(part):
						return false
				else:
					_body_buf.append_array(part)
			else:
				var got := _read_more()
				if got <= 0:
					return false
		return true

	func _read_chunked_to(sink_file: FileAccess) -> bool:
		while true:
			var sz_line_v: Variant = _read_line()
			if sz_line_v == null:
				return false
			var sz_line := str(sz_line_v).strip_edges()
			var semi := sz_line.find(";")
			if semi != -1:
				sz_line = sz_line.substr(0, semi).strip_edges()
			if sz_line.is_empty():
				continue
			if not sz_line.is_valid_hex_number(false):
				return false
			var chunk_len := sz_line.hex_to_int()
			if chunk_len < 0:
				return false
			if chunk_len == 0:
				while true:
					var tr_v: Variant = _read_line()
					if tr_v == null or str(tr_v).is_empty():
						break
				return true
			if not _read_exact_to(chunk_len, sink_file):
				return false
			# Trailing CRLF after chunk data
			if _read_line() == null:
				return false
		return false

	func _read_eof_to(sink_file: FileAccess) -> bool:
		while true:
			var avail_buf := _rbuf.size() - _rbuf_pos
			if avail_buf > 0:
				var part := _rbuf.slice(_rbuf_pos)
				_rbuf_pos = _rbuf.size()
				if sink_file != null:
					if not sink_file.store_buffer(part):
						return false
				else:
					_body_buf.append_array(part)
			else:
				var got := _read_more()
				if got < 0:
					return false
				if got == 0:
					return true
		return true

	func request(method: String, url: String, headers: Dictionary = {}, body: PackedByteArray = PackedByteArray()) -> Dictionary:
		return _do_request(method, url, headers, body, "", "", 0)

	func get_to_file(url: String, out_path: String) -> Dictionary:
		return _do_request("GET", url, {}, PackedByteArray(), "", out_path, 0)

	func put_file(url: String, in_path: String, headers: Dictionary = {}) -> Dictionary:
		return _do_request("PUT", url, headers, PackedByteArray(), in_path, "", 0)

	func _resolve_redirect(cur_url: String, loc: String) -> String:
		if loc.begins_with("http://") or loc.begins_with("https://"):
			return loc
		var sp := WebDavSync._split_url(cur_url)
		if not bool(sp.get("ok", false)):
			return loc
		var scheme: String = sp["scheme"]
		var host: String = sp["host"]
		var port: int = int(sp["port"])
		var def_p := 443 if scheme == "https" else 80
		var host_disp := host if (host.find(":") == -1 or host.begins_with("[")) else ("[%s]" % host)
		var origin := "%s://%s" % [scheme, host_disp]
		if port != def_p:
			origin += ":%d" % port
		if loc.begins_with("/"):
			return origin + loc
		var cur_p: String = sp["path"]
		var slash := cur_p.rfind("/")
		var base_p := cur_p.substr(0, slash + 1) if slash != -1 else "/"
		return origin + base_p + loc

	func _do_request(method: String, url: String, headers: Dictionary, body: PackedByteArray, in_path: String, out_path: String, redirects: int) -> Dictionary:
		var sp := WebDavSync._split_url(url)
		if not bool(sp.get("ok", false)):
			return {"ok": false, "error": str(sp.get("error", "bad url"))}
		var scheme: String = sp["scheme"]
		var host: String = sp["host"]
		var port: int = int(sp["port"])
		var path: String = sp["path"]
		var def_port := 443 if scheme == "https" else 80
		var host_hdr := host if (host.find(":") == -1 or host.begins_with("[")) else ("[%s]" % host)
		if port != def_port:
			host_hdr += ":%d" % port

		# The file stays open: what is saved meanwhile is another one, so length and content belong together.
		var upload_len := body.size()
		var rf: FileAccess = null
		if not in_path.is_empty():
			rf = FileAccess.open(in_path, FileAccess.READ)
			if rf == null:
				return {"ok": false, "error": "Local file missing"}
			upload_len = rf.get_length()

		for attempt in range(2):
			var conn_err := _ensure_connected(scheme, host, port)
			if not conn_err.is_empty():
				return {"ok": false, "error": conn_err}

			var req_lines := "%s %s HTTP/1.1\r\n" % [method, path]
			req_lines += "Host: %s\r\n" % host_hdr
			req_lines += "Authorization: %s\r\n" % _auth_header
			req_lines += "User-Agent: DrawVec-WebDAV/1.0\r\n"
			req_lines += "Connection: keep-alive\r\n"
			var has_cl := false
			for hk in headers.keys():
				var hks := str(hk)
				if hks.to_lower() == "content-length":
					has_cl = true
				req_lines += "%s: %s\r\n" % [hks, str(headers[hk])]
			if not has_cl and (upload_len > 0 or method == "PUT" or method == "PROPFIND" or method == "POST"):
				req_lines += "Content-Length: %d\r\n" % upload_len
			req_lines += "\r\n"

			var write_ok := _write_all(req_lines.to_utf8_buffer())
			if write_ok:
				if not in_path.is_empty() and upload_len > 0:
					rf.seek(0)
					while rf.get_position() < upload_len:
						var chunk := rf.get_buffer(mini(STREAM_CHUNK_SIZE, upload_len - rf.get_position()))
						if chunk.is_empty() or not _write_all(chunk):
							write_ok = false
							break
				elif not body.is_empty():
					write_ok = _write_all(body)

			if not write_ok:
				close()
				if attempt == 0:
					continue
				return {"ok": false, "error": "Write failed"}

			var status_v: Variant = _read_line()
			if status_v == null:
				close()
				if attempt == 0:
					continue
				return {"ok": false, "error": "Connection closed before response"}

			var status_line := str(status_v)
			var status_parts := status_line.split(" ", false)
			var code := int(status_parts[1]) if status_parts.size() >= 2 and status_parts[1].is_valid_int() else 0

			var resp_headers: Dictionary = {}
			while true:
				var hl_v: Variant = _read_line()
				if hl_v == null:
					close()
					return {"ok": false, "error": "Truncated response headers"}
				var hl := str(hl_v)
				if hl.is_empty():
					break
				var colon := hl.find(":")
				if colon != -1:
					resp_headers[hl.substr(0, colon).strip_edges().to_lower()] = hl.substr(colon + 1).strip_edges()

			var is_chunked := str(resp_headers.get("transfer-encoding", "")).to_lower().find("chunked") != -1
			var cl_str := str(resp_headers.get("content-length", ""))
			var content_len := int(cl_str) if cl_str.is_valid_int() else -1
			var conn_close := str(resp_headers.get("connection", "")).to_lower().find("close") != -1
			var etag := WebDavSync._clean_etag(str(resp_headers.get("etag", "")))
			var no_body := (method == "HEAD" or code == 204 or code == 304 or (code >= 100 and code < 200))

			var sink_file: FileAccess = null
			_body_buf = PackedByteArray()
			var want_file := (not out_path.is_empty() and code == 200 and not no_body)
			if want_file:
				sink_file = FileAccess.open(out_path, FileAccess.WRITE)
				if sink_file == null:
					close()
					return {"ok": false, "error": "Cannot create local temp file"}

			var body_ok := true
			if not no_body:
				if is_chunked:
					body_ok = _read_chunked_to(sink_file)
				elif content_len >= 0:
					body_ok = _read_exact_to(content_len, sink_file)
				else:
					body_ok = _read_eof_to(sink_file)
					conn_close = true
			if sink_file != null:
				# On a full disk the file can be cut off without a word until it is closed.
				var length := sink_file.get_position()
				sink_file.close()
				if NotesManager._get_file_length(out_path) != length:
					body_ok = false
			if conn_close or not body_ok:
				close()
			if not body_ok:
				return {"ok": false, "error": "Incomplete response body"}

			if code in [301, 302, 307, 308] and resp_headers.has("location") and redirects < MAX_REDIRECTS:
				var next_url := _resolve_redirect(url, str(resp_headers["location"]))
				var to := WebDavSync._split_url(next_url)
				if str(to.get("host", "")).to_lower() != host.to_lower() or scheme == "https" and str(to.get("scheme", "")) != "https":
					return {"ok": false, "error": "The server points to another address (%s). Enter that one if it is yours." % str(to.get("host", "?"))}
				return _do_request(method, next_url, headers, body, in_path, out_path, redirects + 1)

			var final_body := _body_buf
			_body_buf = PackedByteArray()
			return {
				"ok": true,
				"code": code,
				"final_url": url,
				"etag": etag,
				"unframed_eof": (not no_body and not is_chunked and content_len < 0),
				"headers": resp_headers,
				"body": final_body
			}
		return {"ok": false, "error": "Request failed"}
