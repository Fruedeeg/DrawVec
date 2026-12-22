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
static var pencil_last_msec: int = -100000

static var hover_active: bool = false
static var hover_norm_pos: Vector2 = Vector2.ZERO
static var hover_last_msec: int = -100000

static var _event_queue: Array[Dictionary] = []
static var _seen_event_ids: Dictionary = {}
static var _poll_accum: float = 0.0
static var _force_poll_tcp: bool = false
static var _tmp_seq: int = 0
static var _tmp_mutex: Mutex = Mutex.new()
static var _reconnect_mutex: Mutex = Mutex.new()
static var _last_reconnect_msec: int = -100000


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
	if _udp != null:
		_udp.close()
		_udp = null
	_udp_port = 0
	pencil_active = false
	pencil_pressure = 0.0
	pencil_norm_pos = Vector2.ZERO
	pencil_last_msec = -100000
	hover_active = false
	hover_norm_pos = Vector2.ZERO
	hover_last_msec = -100000
	_event_queue.clear()
	_seen_event_ids.clear()
	_poll_accum = 0.0
	_force_poll_tcp = false


static func poll_udp_now() -> void:
	if not is_available() or _udp == null:
		return
	var guard := 0
	while _udp.get_available_packet_count() > 0 and guard < 128:
		guard += 1
		var pkt := _udp.get_packet()
		if _udp.get_packet_error() != OK or pkt.is_empty():
			continue
		var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
		if parsed is Dictionary:
			_ingest_event(parsed)


static func _ingest_event(d: Dictionary) -> void:
	var ev_name := str(d.get("event", ""))
	if ev_name == "pencil_state":
		pencil_active = bool(d.get("active", false))
		pencil_pressure = clampf(float(d.get("pressure", 0.0)), 0.0, 1.0)
		pencil_norm_pos = Vector2(float(d.get("nx", 0.0)), float(d.get("ny", 0.0)))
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


static func drain_events(delta: float = 0.016) -> Array[Dictionary]:
	if not is_available():
		return []
	poll_udp_now()
	var should_poll := _force_poll_tcp
	if _force_poll_tcp:
		_force_poll_tcp = false
		_poll_accum = 0.0
	elif not pencil_active:
		_poll_accum += delta
		var tcp_interval := 1.0 if (_udp != null and _udp_port > 0) else 0.45
		if _poll_accum >= tcp_interval:
			_poll_accum = 0.0
			should_poll = true
	if should_poll:
		var res := _rpc_call({"cmd": "poll_events"}, 400)
		if bool(res.get("ok", false)):
			var evs: Variant = res.get("events", [])
			if evs is Array:
				for item in evs:
					if item is Dictionary:
						_ingest_event(item)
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
	var flat: Array = res.get("sizes", [])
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


static func pdf_render_page(global_path: String, page_index: int, scale: float) -> Image:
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
	var res := _rpc_call({
		"cmd": "pdf_render_page",
		"path": gp,
		"page": page_index,
		"scale": scale,
		"out": out_path,
		"raw": true
	}, 15000)
	var img: Image = null
	if bool(res.get("ok", false)) and FileAccess.file_exists(out_path):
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
	return img


static func pdf_close(global_path: String) -> void:
	if not is_available() or global_path.is_empty():
		return
	_rpc_call({"cmd": "pdf_close", "path": ProjectSettings.globalize_path(global_path)}, 1500)


static func open_photo_picker(tag: String = "insert_image") -> bool:
	if not is_available():
		return false
	var res := _rpc_call({"cmd": "pick_photo", "tag": tag}, 2000)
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


static func set_status_bar_hidden(hidden: bool, light_content: bool = true) -> bool:
	if not is_available():
		return false
	var res := _rpc_call({"cmd": "set_status_bar_hidden", "hidden": hidden, "light_content": light_content}, 3000)
	return bool(res.get("ok", false))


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
			var prev_port := _rpc_port
			_rpc_port = cand_port
			var ping_res := _rpc_call_once({"cmd": "ping"}, 1000)
			if bool(ping_res.get("ok", false)):
				found_port = cand_port
				ok_ping = true
				break
			_rpc_port = prev_port
		if attempt < 5:
			OS.delay_msec(25)

	if not ok_ping or found_port <= 0:
		_reconnect_mutex.unlock()
		return false

	_rpc_port = found_port
	if _udp == null:
		_udp = PacketPeerUDP.new()
	else:
		_udp.close()
	if _udp.bind(0, "127.0.0.1") == OK:
		_udp_port = _udp.get_local_port()
		_rpc_call_once({"cmd": "register_udp", "port": _udp_port}, 1000)
	else:
		_udp_port = 0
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
	var need_reconn := (_rpc_port <= 0)
	var port_path := OS.get_user_data_dir().path_join(".ios_bridge/rpc_port.txt")
	if not need_reconn and FileAccess.file_exists(port_path):
		var txt := FileAccess.get_file_as_string(port_path).strip_edges()
		if txt.is_valid_int() and int(txt) > 0 and int(txt) != _rpc_port:
			need_reconn = true
	if not need_reconn:
		var ping_res := _rpc_call_once({"cmd": "ping"}, 600)
		if not bool(ping_res.get("ok", false)):
			need_reconn = true
	if need_reconn:
		reconnect(true)


static func _rpc_call(req: Dictionary, timeout_ms: int = 3000) -> Dictionary:
	var res := _rpc_call_once(req, timeout_ms)
	if res.is_empty() and OS.get_name() == "iOS" and str(req.get("cmd", "")) != "ping":
		if reconnect(false):
			return _rpc_call_once(req, timeout_ms)
	return res


static func _rpc_call_once(req: Dictionary, timeout_ms: int = 3000) -> Dictionary:
	if _rpc_port <= 0:
		return {}
	var tcp := StreamPeerTCP.new()
	if tcp.connect_to_host("127.0.0.1", _rpc_port) != OK:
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
		var avail := tcp.get_available_bytes()
		if avail > 0:
			var chunk: Array = tcp.get_partial_data(avail)
			if chunk.size() >= 2 and int(chunk[0]) == OK:
				var bytes: PackedByteArray = chunk[1]
				resp_bytes.append_array(bytes)
				for b in bytes:
					if b == 10:
						got_newline = true
						break
				if got_newline:
					break
		elif tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			break
		OS.delay_msec(1)
	tcp.disconnect_from_host()

	if resp_bytes.is_empty():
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
