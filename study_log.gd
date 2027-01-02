extends RefCounted
## How long each note was worked on, day by day. Stays on this device.

const PATH := "user://.time_log.json"

static var days := {}                    # "2026-12-28": {"Folder/Note": seconds}
static var _loaded := false
static var _new := 0.0


static func today(back := 0) -> String:
	var off := int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + off - back * 86400)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	if FileAccess.file_exists(PATH):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if d is Dictionary:
			for k in d:
				if d[k] is Dictionary:
					days[str(k)] = d[k]


static func add(note: String, seconds: float) -> void:
	_load()
	var d: Dictionary = days.get_or_add(today(), {})
	d[note] = snappedf(float(d.get(note, 0.0)) + seconds, 0.1)
	_new += seconds
	if _new > 60.0:
		save()


static func save() -> void:
	if _new <= 0.0:
		return
	_new = 0.0
	# A year is enough.
	var keep: Array = days.keys()
	keep.sort()
	for k in keep.slice(0, maxi(0, keep.size() - 370)):
		days.erase(k)
	NotesManager.atomic_write_text(PATH, JSON.stringify(days))


static func moved(from: String, to: String) -> void:
	if from == to:
		return
	_load()
	for d: Dictionary in days.values():
		for k: String in d.keys():
			if k == from or k.begins_with(from + "/"):
				var n := to + k.substr(from.length())
				d[n] = float(d.get(n, 0.0)) + float(d[k])
				d.erase(k)
				_new += 0.1


static func total(back: int) -> float:
	_load()
	var t := 0.0
	for v in (days.get(today(back), {}) as Dictionary).values():
		t += float(v)
	return t


## [note, seconds], the longest first
static func notes(back_days: int) -> Array:
	_load()
	var sum := {}
	for i in back_days:
		var d: Dictionary = days.get(today(i), {})
		for k: String in d:
			sum[k] = float(sum.get(k, 0.0)) + float(d[k])
	var out: Array = []
	for k: String in sum:
		out.append([k, sum[k]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	return out


static func clear() -> void:
	days = {}
	_loaded = true
	_new = 0.0
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


static func say(s: float) -> String:
	var m := roundi(s / 60.0)
	return "%d min" % m if m < 60 else ("%d h %d min" % [m / 60, m % 60] if m % 60 > 0 else "%d h" % (m / 60))
