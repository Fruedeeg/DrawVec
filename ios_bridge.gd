class_name IOSBridge
extends RefCounted

static var _initialized: bool = false
static var _init_attempted: bool = false
static var _rpc_port: int = 0
static var _udp: PacketPeerUDP = null
static var _udp_port: int = 0

static var pencil_active: bool = false
static var pencil_pressure: float = 0.0
static var pencil_norm_pos: Vector2 = Vector2.ZERO
static var pencil_tilt: Vector2 = Vector2.ZERO
static var pencil_altitude: float = PI * 0.5
static var pencil_azimuth: float = 0.0
static var pencil_roll: float = 0.0
static var pencil_has_roll: bool = false
static var pencil_last_msec: int = -100000

static var hover_active: bool = false
static var hover_tilt := Vector2.ZERO
static var hover_roll := 0.0
static var hover_has_roll := false
static var hover_norm_pos: Vector2 = Vector2.ZERO
static var hover_last_msec: int = -100000

static var _event_queue: Array[Dictionary] = []
static var _seen_event_ids: Dictionary = {}
static var _poll_accum: float = 0.0
static var _force_poll_tcp: bool = false
static var _tmp_seq: int = 0
static var _tmp_mutex: Mutex = Mutex.new()
static var _reconnect_mutex: Mutex = Mutex.new()
static var _udp_mutex: Mutex = Mutex.new()
static var _ev_mutex: Mutex = Mutex.new()
static var _last_reconnect_msec: int = -100000
static var _bg_poll_inflight: bool = false
static var _bg_resume_inflight: bool = false
static var _bg_raw_events: Array[Dictionary] = []
static var _bg_task_ids: Array[int] = []


static func initialize(override_port: int = 0) -> bool:
	if _initialized and override_port <= 0:
		return true
	if override_port <= 0 and OS.get_name() != "iOS":
		return false

	_init_attempted = true
	var port := override_port
	if port <= 0:
		var port_path := OS.get_user_data_dir().path_join(".ios_bridge/rpc_port.txt")
		for _attempt in range(15):
			if FileAccess.file_exists(port_path):
				var txt := FileAccess.get_file_as_string(port_path).strip_edges()
				if txt.is_valid_int():
					port = int(txt)
					break
			OS.delay_msec(20)
	if port <= 0:
		return false

	_rpc_port = port
	var ping_res := _rpc_call({"cmd": "ping"}, 1500)
	if not bool(ping_res.get("ok", false)):
		_rpc_port = 0
		return false

	if _udp == null:
		_udp = PacketPeerUDP.new()
	else:
		_udp.close()
	if _udp.bind(0, "127.0.0.1") == OK:
		_udp_port = _udp.get_local_port()
		_rpc_call({"cmd": "register_udp", "port": _udp_port}, 1500)
	else:
		_udp_port = 0

	_initialized = true
	return true


static func is_available() -> bool:
	if _initialized and _rpc_port > 0:
		return true
	if OS.get_name() == "iOS" and not _init_attempted:
		return initialize()
	return false


static func reset_for_test() -> void:
	_initialized = false
	_init_attempted = false
	_rpc_port = 0
	_udp_mutex.lock()
	if _udp != null:
		_udp.close()
		_udp = null
	_udp_port = 0
	_udp_mutex.unlock()
	pencil_active = false
	pencil_pressure = 0.0
	pencil_norm_pos = Vector2.ZERO
	pencil_tilt = Vector2.ZERO
	pencil_altitude = PI * 0.5
	pencil_azimuth = 0.0
	pencil_roll = 0.0
	pencil_has_roll = false
	pencil_last_msec = -100000
	hover_active = false
	hover_norm_pos = Vector2.ZERO
	hover_last_msec = -100000
	_event_queue.clear()
	_seen_event_ids.clear()
	_poll_accum = 0.0
	_force_poll_tcp = false


static func poll_udp_now() -> void:
	if not is_available():
		return
	_udp_mutex.lock()
	if _udp == null:
		_udp_mutex.unlock()
		return
	var guard := 0
	var pkts: Array[PackedByteArray] = []
	while _udp.get_available_packet_count() > 0 and guard < 128:
		guard += 1
		var pkt := _udp.get_packet()
		if _udp.get_packet_error() == OK and not pkt.is_empty():
			pkts.append(pkt)
	_udp_mutex.unlock()
	for pkt in pkts:
		var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if parsed is Dictionary:
			_ingest_event(parsed)


static func _ingest_event(d: Dictionary) -> void:
	var ev_name := str(d.get("event", ""))
	if ev_name == "pencil_state":
		pencil_active = bool(d.get("active", false))
		pencil_pressure = clampf(float(d.get("pressure", 0.0)), 0.0, 1.0)
		pencil_norm_pos = Vector2(float(d.get("nx", 0.0)), float(d.get("ny", 0.0)))
		pencil_tilt = Vector2(float(d.get("tx", 0.0)), float(d.get("ty", 0.0)))
		pencil_altitude = float(d.get("altitude", PI * 0.5))
		pencil_azimuth = float(d.get("azimuth", 0.0))
		pencil_roll = float(d.get("roll", 0.0))
		pencil_has_roll = bool(d.get("has_roll", false))
		pencil_last_msec = Time.get_ticks_msec()
		if pencil_active:
			hover_active = false
		return
	if ev_name == "pencil_hover":
		if pencil_active and (Time.get_ticks_msec() - pencil_last_msec) < 150:
			hover_active = false
			return
		hover_active = bool(d.get("active", false))
		hover_norm_pos = Vector2(float(d.get("nx", 0.0)), float(d.get("ny", 0.0)))
		hover_last_msec = Time.get_ticks_msec()
		# Older versions of the native part only send the place.
		hover_tilt = Vector2(float(d.get("tx", 0.0)), float(d.get("ty", 0.0)))
		hover_roll = float(d.get("roll", 0.0))
		hover_has_roll = bool(d.get("has_roll", false))
		return
	if ev_name == "wake_poll":
		_force_poll_tcp = true
		return
	if ev_name.is_empty():
		return
	var ev_id := int(d.get("id", 0))
	if ev_id > 0:
		if _seen_event_ids.has(ev_id):
			return
		_seen_event_ids[ev_id] = true
		if _seen_event_ids.size() > 256:
			var oldest := _seen_event_ids.keys()
			for i in range(128):
				_seen_event_ids.erase(oldest[i])
	_event_queue.append(d)


static func _reap_bg_tasks_unlocked() -> void:
	for i in range(_bg_task_ids.size() - 1, -1, -1):
		var tid := _bg_task_ids[i]
		if WorkerThreadPool.is_task_completed(tid):
			_bg_task_ids.remove_at(i)
			WorkerThreadPool.wait_for_task_completion(tid)


static func shutdown() -> void:
	_ev_mutex.lock()
	var tids := _bg_task_ids.duplicate()
	_bg_task_ids.clear()
	_bg_poll_inflight = false
	_bg_resume_inflight = false
	_bg_raw_events.clear()
	_ev_mutex.unlock()
	for tid in tids:
		WorkerThreadPool.wait_for_task_completion(tid)
	_udp_mutex.lock()
	if _udp != null:
		_udp.close()
		_udp = null
	_udp_port = 0
	_udp_mutex.unlock()
	_event_queue.clear()
	_seen_event_ids.clear()


static func _start_bg_tcp_poll() -> void:
	_ev_mutex.lock()
	if _bg_poll_inflight:
		_ev_mutex.unlock()
		return
	_bg_poll_inflight = true
	var tid := WorkerThreadPool.add_task(func():
		var res := _rpc_call({"cmd": "poll_events"}, 350)
		var incoming: Array[Dictionary] = []
		if bool(res.get("ok", false)):
			var evs: Variant = res.get("events", [])
			if evs is Array:
				for item in evs:
					if item is Dictionary:
						incoming.append(item)
		_ev_mutex.lock()
		for item in incoming:
			_bg_raw_events.append(item)
		_bg_poll_inflight = false
		_ev_mutex.unlock()
	)
	_bg_task_ids.append(tid)
	_ev_mutex.unlock()


static func drain_events(delta: float = 0.016) -> Array[Dictionary]:
	if not is_available():
		return []
	poll_udp_now()
	_ev_mutex.lock()
	_reap_bg_tasks_unlocked()
	var bg_evs: Array[Dictionary] = _bg_raw_events.duplicate()
	_bg_raw_events.clear()
	_ev_mutex.unlock()
	for item in bg_evs:
		_ingest_event(item)
	var should_poll := _force_poll_tcp
	if _force_poll_tcp:
		_force_poll_tcp = false
		_poll_accum = 0.0
	elif not pencil_active:
		_poll_accum += delta
		var tcp_interval := 6.0 if (_udp != null and _udp_port > 0) else 2.5
		if _poll_accum >= tcp_interval:
			_poll_accum = 0.0
			should_poll = true
	if should_poll:
		_start_bg_tcp_poll()
	if _event_queue.is_empty():
		return []
	var out: Array[Dictionary] = _event_queue.duplicate()
	_event_queue.clear()
	return out


static func is_pencil_touch_near(global_pos: Vector2, viewport_size: Vector2, tolerance_px: float = 72.0) -> bool:
	if not is_available():
		return false
	poll_udp_now()
	var fresh := pencil_active or (Time.get_ticks_msec() - pencil_last_msec <= 60)
	if not fresh or viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return false
	var pencil_px := Vector2(pencil_norm_pos.x * viewport_size.x, pencil_norm_pos.y * viewport_size.y)
	return global_pos.distance_to(pencil_px) <= tolerance_px


static func pdf_page_count(global_path: String) -> int:
	if not is_available() or global_path.is_empty():
		return 0
	var gp := ProjectSettings.globalize_path(global_path)
	var res := _rpc_call({"cmd": "pdf_page_count", "path": gp}, 5000)
	return int(res.get("count", 0)) if bool(res.get("ok", false)) else 0


static func pdf_page_sizes(global_path: String) -> PackedVector2Array:
	var out := PackedVector2Array()
	if not is_available() or global_path.is_empty():
		return out
	var gp := ProjectSettings.globalize_path(global_path)
	var res := _rpc_call({"cmd": "pdf_page_sizes", "path": gp}, 10000)
	if not bool(res.get("ok", false)):
		return out
	var flat: Array = res["sizes"] if res.get("sizes") is Array else []
	var cnt := flat.size() / 2
	out.resize(cnt)
	for i in range(cnt):
		var bi := i * 2
		out[i] = Vector2(float(flat[bi]), float(flat[bi + 1]))
	return out


static func pdf_outline(global_path: String) -> Array:
	if not is_available() or global_path.is_empty():
		return []
	var gp := ProjectSettings.globalize_path(global_path)
	var res := _rpc_call({"cmd": "pdf_outline", "path": gp}, 6000)
	if not bool(res.get("ok", false)):
		return []
	var items: Variant = res.get("items", [])
	return items if items is Array else []


## Only a part of a page, in pixels of the whole page at this size. Null in older builds, which can't do it.
static func pdf_render_part(global_path: String, page_index: int, whole: Vector2i, part: Rect2i) -> Image:
	return pdf_render_page(global_path, page_index, 1.0, {"full_w": whole.x, "full_h": whole.y, "x": part.position.x, "y": part.position.y, "w": part.size.x, "h": part.size.y})


# A file that grows (pdf_dark.gd) gets closed after that. If somebody was just opening it, the old state of it may have
# been kept after all: then it is closed once more.
static var _closed := {}         # path: how often it was closed
static var no_parts := false     # the native part is too old to draw parts of pages


static var _late: Array[String] = []    # pictures of pages that were not done in time


static func _times_closed(path: String) -> int:
	_tmp_mutex.lock()
	var n: int = _closed.get(path, 0)
	_tmp_mutex.unlock()
	return n


static func pdf_render_page(global_path: String, page_index: int, scale: float, part := {}) -> Image:
	if not is_available() or global_path.is_empty():
		return null
	var gp := ProjectSettings.globalize_path(global_path)
	var tmp_dir := OS.get_user_data_dir().path_join(".ios_bridge/pdf_tmp")
	_tmp_mutex.lock()
	if not DirAccess.dir_exists_absolute(tmp_dir):
		DirAccess.make_dir_recursive_absolute(tmp_dir)
	_tmp_seq += 1
	var seq := _tmp_seq
	_tmp_mutex.unlock()
	var out_path := tmp_dir.path_join("page_%d_%d.rgba" % [Time.get_ticks_usec(), seq])
	var ask := {
		"cmd": "pdf_render_page",
		"path": gp,
		"page": page_index,
		"scale": scale,
		"out": out_path,
		"raw": true
	}
	if not part.is_empty():
		ask["part"] = part
	var before := _times_closed(gp)
	var res := _rpc_call(ask, 15000)
	if _times_closed(gp) != before:
		_rpc_call({"cmd": "pdf_close", "path": gp}, 1500)
	if not part.is_empty() and bool(res.get("ok", false)) and not bool(res.get("part", false)):
		no_parts = true
	var img: Image = null
	if bool(res.get("ok", false)) and (part.is_empty() or bool(res.get("part", false))) and FileAccess.file_exists(out_path):
		if bool(res.get("raw", false)):
			var rw := int(res.get("w", 0))
			var rh := int(res.get("h", 0))
			var raw := FileAccess.get_file_as_bytes(out_path)
			if rw > 0 and rh > 0 and raw.size() == rw * rh * 4:
				img = Image.create_from_data(rw, rh, false, Image.FORMAT_RGBA8, raw)
		else:
			img = Image.load_from_file(out_path)
	if FileAccess.file_exists(out_path):
		DirAccess.remove_absolute(out_path)
	if res.is_empty():
		# No answer in time, but the picture may still get written. Nobody else would remove it.
		_tmp_mutex.lock()
		_late.append(out_path)
		_tmp_mutex.unlock()
	elif not _late.is_empty():
		_tmp_mutex.lock()
		for i in range(_late.size() - 1, -1, -1):
			if FileAccess.file_exists(_late[i]):
				DirAccess.remove_absolute(_late[i])
				_late.remove_at(i)
		_tmp_mutex.unlock()
	return img


## Older builds of the native part don't know this and answer with an error: then there is no text.
static func pdf_page_words(global_path: String, page_index: int) -> Array:
	var out: Array = []
	if not is_available() or global_path.is_empty():
		return out
	var res := _rpc_call({"cmd": "pdf_text", "path": ProjectSettings.globalize_path(global_path), "page": page_index}, 8000)
	if not bool(res.get("ok", false)) or not res.get("words") is Array:
		return out
	for w: Variant in res["words"]:
		if w is Array and w.size() == 5:
			out.append([str(w[0]), Rect2(float(w[1]), float(w[2]), float(w[3]), float(w[4]))])
	return out


## Reads handwriting. file: the ink as a list of strokes, each [half width, x, y, x, y, ...] in pixels of a picture of this
## size. Returns lines, each a list of [word, x, y, width, height] in parts of the picture, or null.
static func read_ink(file: String, w: int, h: int) -> Variant:
	if not is_available():
		return null
	var res := _rpc_call({"cmd": "read_ink", "path": ProjectSettings.globalize_path(file), "w": w, "h": h}, 20000)
	return res.get("lines") if bool(res.get("ok", false)) else null


static func pdf_close(global_path: String) -> void:
	if not is_available() or global_path.is_empty():
		return
	var gp := ProjectSettings.globalize_path(global_path)
	_tmp_mutex.lock()
	_closed[gp] = int(_closed.get(gp, 0)) + 1
	_tmp_mutex.unlock()
	_rpc_call({"cmd": "pdf_close", "path": gp}, 1500)


static func open_photo_picker(tag: String = "insert_image") -> bool:
	if not is_available():
		return false
	var res := _rpc_call({"cmd": "pick_photo", "tag": tag}, 2000)
	return bool(res.get("ok", false))


static var test_scan := Callable()   # stands in for the scanner in tests: (tag) -> event, or null to answer later
static var _can_scan := -1


## Whether the iPad's document scanner can be used. Asked once; older builds of the native part don't know it.
static func can_scan() -> bool:
	if test_scan.is_valid():
		return true
	if _can_scan < 0:
		if not is_available():
			return false
		var res := _rpc_call({"cmd": "can_scan"}, 1500)
		if bool(res.get("ok", false)):
			_can_scan = 1 if bool(res.get("can", false)) else 0
		elif str(res.get("error", "")) == "unknown_command":
			_can_scan = 0
	return _can_scan == 1


## The answer comes later as a "scan_done" event with the same tag.
static func open_scanner(tag: String) -> bool:
	if not is_available():
		return false
	var res := _rpc_call({"cmd": "scan_pages", "tag": tag}, 2000)
	return bool(res.get("ok", false))


static func open_file_picker(types: Array, tag: String = "insert_file") -> bool:
	if not is_available():
		return false
	var res := _rpc_call({"cmd": "pick_file", "types": types, "tag": tag}, 2000)
	return bool(res.get("ok", false))


static func share_file(global_path: String) -> bool:
	if not is_available() or global_path.is_empty():
		return false
	var res := _rpc_call({"cmd": "share_file", "path": ProjectSettings.globalize_path(global_path)}, 2000)
	return bool(res.get("ok", false))


static func set_status_bar_hidden(hidden: bool, light_content: bool = true, style := "") -> bool:
	if not is_available():
		return false
	var res := _rpc_call({"cmd": "set_status_bar_hidden", "hidden": hidden, "light_content": light_content, "style": style}, 3000)
	return bool(res.get("ok", false))


## What the iPad really did with the status bar, see statusBarReport in the Swift part. Empty when unknown.
static func status_bar_report() -> Dictionary:
	if not is_available():
		return {}
	return _rpc_call({"cmd": "get_status_bar_hidden"}, 1500)


static func reconnect(force: bool = false) -> bool:
	_reconnect_mutex.lock()
	var now_ms := Time.get_ticks_msec()
	if not force and (now_ms - _last_reconnect_msec) < 600:
		var ok_cur := _initialized and _rpc_port > 0
		_reconnect_mutex.unlock()
		return ok_cur
	_last_reconnect_msec = now_ms
	if OS.get_name() != "iOS" and _rpc_port <= 0:
		_reconnect_mutex.unlock()
		return false

	var port_path := OS.get_user_data_dir().path_join(".ios_bridge/rpc_port.txt")
	var found_port := 0
	var ok_ping := false
	for attempt in range(6):
		var cand_port := 0
		if FileAccess.file_exists(port_path):
			var txt := FileAccess.get_file_as_string(port_path).strip_edges()
			if txt.is_valid_int():
				cand_port = int(txt)
		if cand_port <= 0:
			cand_port = _rpc_port
		if cand_port > 0:
			var ping_res := _rpc_call_once({"cmd": "ping"}, 500, cand_port)
			if bool(ping_res.get("ok", false)):
				found_port = cand_port
				ok_ping = true
				break
		if attempt < 5:
			OS.delay_msec(25)

	if not ok_ping or found_port <= 0:
		_reconnect_mutex.unlock()
		return false

	_rpc_port = found_port
	var next_udp := PacketPeerUDP.new()
	var next_udp_port := 0
	if next_udp.bind(0, "127.0.0.1") == OK:
		next_udp_port = next_udp.get_local_port()
		_rpc_call_once({"cmd": "register_udp", "port": next_udp_port}, 600)
	else:
		next_udp.close()
		next_udp = null
	_udp_mutex.lock()
	if _udp != null:
		_udp.close()
	_udp = next_udp
	_udp_port = next_udp_port
	_udp_mutex.unlock()
	_initialized = true
	_reconnect_mutex.unlock()
	return true


static func on_app_resumed() -> void:
	pencil_active = false
	hover_active = false
	pencil_last_msec = -100000
	hover_last_msec = -100000
	if OS.get_name() != "iOS":
		return
	_ev_mutex.lock()
	if _bg_resume_inflight:
		_ev_mutex.unlock()
		return
	_bg_resume_inflight = true
	var rtid := WorkerThreadPool.add_task(func():
		# Give DrawVecIOSBridge.onAppWillEnterForeground/didBecomeActive a moment
		# to recreate TCP/UDP sockets, then always rebind Godot's UDP socket & re-register
		# (iOS revokes bound UDP sockets during background suspension even when TCP survives).
		OS.delay_msec(120)
		reconnect(true)
		_ev_mutex.lock()
		_bg_resume_inflight = false
		_ev_mutex.unlock()
	)
	_bg_task_ids.append(rtid)
	_ev_mutex.unlock()


static func _rpc_call(req: Dictionary, timeout_ms: int = 3000) -> Dictionary:
	var res := _rpc_call_once(req, timeout_ms)
	if res.is_empty() and OS.get_name() == "iOS" and str(req.get("cmd", "")) != "ping":
		if reconnect(false):
			return _rpc_call_once(req, timeout_ms)
	return res


static func _rpc_call_once(req: Dictionary, timeout_ms: int = 3000, port_override: int = 0) -> Dictionary:
	var target_port := port_override if port_override > 0 else _rpc_port
	if target_port <= 0:
		return {}
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host("127.0.0.1", target_port) != OK:
		return {}
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		tcp.poll()
		var st := tcp.get_status()
		if st == StreamPeerTCP.STATUS_CONNECTED:
			break
		if st == StreamPeerTCP.STATUS_ERROR or st == StreamPeerTCP.STATUS_NONE:
			tcp.disconnect_from_host()
			return {}
		OS.delay_msec(1)
	if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		tcp.disconnect_from_host()
		return {}

	var payload := (JSON.stringify(req) + "\n").to_utf8_buffer()
	if tcp.put_data(payload) != OK:
		tcp.disconnect_from_host()
		return {}

	var resp_bytes := PackedByteArray()
	var got_newline := false
	while Time.get_ticks_msec() < deadline:
		tcp.poll()
		var avail := tcp.get_available_bytes() if tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED else 0
		if avail > 0:
			var chunk: Array = tcp.get_partial_data(avail)
			if chunk.size() >= 2 and int(chunk[0]) == OK:
				var bytes: PackedByteArray = chunk[1]
				resp_bytes.append_array(bytes)
				if bytes.has(10):
					got_newline = true
					break
		elif tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		OS.delay_msec(1)
	tcp.disconnect_from_host()

	if resp_bytes.is_empty() or not got_newline:
		return {}
	var txt := resp_bytes.get_string_from_utf8().strip_edges()
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}


static func begin_background_task() -> void:
	if not is_available():
		return
	_rpc_call({"cmd": "begin_bg_task"}, 500)


static func end_background_task() -> void:
	if not is_available():
		return
	_rpc_call({"cmd": "end_bg_task"}, 500)
