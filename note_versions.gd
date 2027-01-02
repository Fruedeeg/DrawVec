extends RefCounted
## Earlier states of notes. One is kept before a note is written over, though not more often than
## every few minutes. Those from the last day all stay, then one a day, then one a week.

const Tuning := preload("res://tuning.gd")
const ROOT := "user://.note_versions"

static var _lock := Mutex.new()


static func _dir(note_path: String) -> String:
	return "%s/%s" % [ROOT, ProjectSettings.globalize_path(note_path).md5_text()]


## Keeps what the file holds right now. why: "" now and then, "sync" and "restore" always
static func keep(note_path: String, why := "") -> void:
	if Tuning.version_keep < 1.0 or not FileAccess.file_exists(note_path):
		return
	_lock.lock()
	_keep(note_path, why)
	_lock.unlock()


static func _keep(note_path: String, why: String) -> void:
	var dir := _dir(note_path)
	var now := int(Time.get_unix_time_from_system())
	var have := _files(dir)
	if why == "" and not have.is_empty() and now - _time(have[-1]) < Tuning.version_min * 60.0:
		return
	var data := FileAccess.get_file_as_bytes(note_path)
	if data.is_empty():
		return
	var sum := FileAccess.get_md5(note_path).left(8)
	if not have.is_empty() and have[-1].contains("_" + sum):
		return
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	if have.is_empty():
		var p := FileAccess.open(dir + "/path.txt", FileAccess.WRITE)
		if p != null:
			p.store_string(ProjectSettings.globalize_path(note_path))
	# The time the note was last changed, not the time of writing over it
	var made := mini(now, int(FileAccess.get_modified_time(note_path)))
	if not have.is_empty():
		made = maxi(made, _time(have[-1]) + 1)
	var tmp := dir + "/new.tmp"
	var f := FileAccess.open_compressed(tmp, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_buffer(data)
	f.close()
	# Cut off on a full disk: it must not push out a good one.
	if read(tmp) != data:
		DirAccess.remove_absolute(tmp)
		return
	DirAccess.rename_absolute(tmp, "%s/%d_%s%s.ver" % [dir, made, sum, "_" + why if why != "" else ""])
	_thin(dir, now)


static func _time(file: String) -> int:
	return int(file.get_slice("_", 0))


static func _files(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir) if DirAccess.dir_exists_absolute(dir) else PackedStringArray():
		if f.ends_with(".ver"):
			out.append(f)
	out.sort()
	return out


static func _thin(dir: String, now: int) -> void:
	var all := _files(dir)
	var seen := {}
	var stay: Array = []
	for i in range(all.size() - 1, -1, -1):
		var t := _time(all[i])
		var age := now - t
		var slot := str(t) if age < 86400 else ("d%d" % (t / 86400) if age < 30 * 86400 else "w%d" % (t / 604800))
		if seen.has(slot) or stay.size() >= int(Tuning.version_keep):
			DirAccess.remove_absolute(dir + "/" + all[i])
		else:
			seen[slot] = true
			stay.append(all[i])


## Newest first: [{"file", "time", "why", "size"}]
static func of(note_path: String) -> Array:
	var dir := _dir(note_path)
	var out: Array = []
	for f in _files(dir):
		out.push_front({"file": dir + "/" + f, "time": _time(f), "why": f.get_basename().get_slice("_", 2) if f.count("_") > 1 else ""})
	return out


static func read(file: String) -> PackedByteArray:
	var f := FileAccess.open_compressed(file, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	return f.get_buffer(f.get_length()) if f != null else PackedByteArray()


## The same with the pictures where the note at this place keeps them. Notes may have been renamed since.
static func fitting(file: String, note_path: String) -> PackedByteArray:
	var t := read(file).get_string_from_utf8()
	var here := note_path.get_file().get_basename() + "_assets"
	var rx := RegEx.create_from_string("\"rel_path\":\"((?:[^\"\\\\]|\\\\.)*?_assets)/")
	var seen := {}
	for m in rx.search_all(t):
		seen[m.get_string(1)] = true
	for k: String in seen:
		var now := JSON.stringify(here).trim_prefix("\"").trim_suffix("\"")
		if k != now:
			t = t.replace("\"rel_path\":\"%s/" % k, "\"rel_path\":\"%s/" % now)
	return t.to_utf8_buffer()


## A note or a whole folder has a new place.
static func moved(from: String, to: String) -> void:
	var a := ProjectSettings.globalize_path(from)
	var b := ProjectSettings.globalize_path(to)
	if a == b or not DirAccess.dir_exists_absolute(ROOT):
		return
	_lock.lock()
	for d in DirAccess.get_directories_at(ROOT) if not a.ends_with(".json") else PackedStringArray([a.md5_text()]):
		var here := "%s/%s" % [ROOT, d]
		if not FileAccess.file_exists(here + "/path.txt"):
			continue
		var p := FileAccess.get_file_as_string(here + "/path.txt")
		if p != a and not p.begins_with(a + "/"):
			continue
		var next := b + p.substr(a.length())
		var there := "%s/%s" % [ROOT, next.md5_text()]
		if DirAccess.dir_exists_absolute(there):
			for f in DirAccess.get_files_at(there):
				DirAccess.remove_absolute(there + "/" + f)
			DirAccess.remove_absolute(there)
		if DirAccess.rename_absolute(here, there) == OK:
			var w := FileAccess.open(there + "/path.txt", FileAccess.WRITE)
			if w != null:
				w.store_string(next)
	_lock.unlock()


## Deletes kept versions when a note or folder is permanently removed.
static func forget(path: String) -> void:
	var a := ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(ROOT):
		return
	_lock.lock()
	for d in DirAccess.get_directories_at(ROOT) if not a.ends_with(".json") else PackedStringArray([a.md5_text()]):
		var here := "%s/%s" % [ROOT, d]
		if not FileAccess.file_exists(here + "/path.txt"):
			continue
		var p := FileAccess.get_file_as_string(here + "/path.txt")
		if p != a and not p.begins_with(a + "/"):
			continue
		for f in DirAccess.get_files_at(here):
			DirAccess.remove_absolute(here + "/" + f)
		DirAccess.remove_absolute(here)
	_lock.unlock()
