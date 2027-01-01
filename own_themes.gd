extends RefCounted
## Themes put together by the user: a built-in theme to start from, plus everything under Interface,
## the accent color, font and icons. The workspace always holds the look in use, so a theme that
## is missing on another device does no harm.

const Tuning := preload("res://tuning.gd")
static var SettingsPages: GDScript:          # read when it is needed, see LATER in note_workspace.gd
	get: return load("res://settings_pages.gd")
const PATH := "user://own_themes.json"
## What belongs to a theme besides the values under Interface: key -> usual value.
const EXTRAS := {"icon_set": "lucide", "ui_font": "default", "thin_outlines": true, "theme_decorations": true, "theme_picture": true, "theme_tabs": true,
	"theme_parts": {}, "theme_alive": true, "theme_seen": true, "pen_look_size": 1.0, "pen_look_writing": 1.0, "pointer_size": 1.0, "trail_much": 0.7, "theme_frame": 1.0, "page_effect": "theme", "page_effect_much": 1.0}

var ws: Control
var _all: Array = []                     # [{"id", "name", "look"}]
var _read := false


func _init(workspace: Control) -> void:
	ws = workspace


func list() -> Array:
	if not _read:
		_read = true
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		for e: Variant in (d if d is Array else []):
			if e is Dictionary and e.get("look") is Dictionary and str(e.get("id", "")) != "":
				_all.append({"id": str(e["id"]), "name": str(e.get("name", "Theme")).left(40), "look": clean(e["look"])})
	return _all


func one(id: String) -> Dictionary:
	for e: Dictionary in list():
		if e["id"] == id:
			return e
	return {}


## The own theme in use, or {}.
func active() -> Dictionary:
	var id := str(ws.workspace_settings.get("own_theme", ""))
	return one(id) if id != "" else {}


## Only what this version knows, and only of the right kind.
func clean(look: Dictionary) -> Dictionary:
	var base := str(look.get("base", ""))
	base = ws.GONE_THEMES.get(base, base)
	var acc := str(look.get("accent", ""))
	var out := {"base": base if base in ws.UI_THEME_IDS else "midnight", "accent": acc if Color.html_is_valid(acc) else "", "tuning": {}, "full": bool(look.get("full", false))}
	var t: Variant = Tuning.upgrade(look.get("tuning"))
	for k: String in SettingsPages.look_keys():
		if t is Dictionary and t.has(k) and typeof(t[k]) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(t[k])):
			var v := clampf(float(t[k]), Tuning.ALL[k][1], Tuning.ALL[k][2])
			if not is_equal_approx(v, Tuning.usual(k)):
				out["tuning"][k] = snappedf(v, 0.001)
	for k: String in EXTRAS:
		var v: Variant = look.get(k, EXTRAS[k])
		out[k] = v if typeof(v) == typeof(EXTRAS[k]) else EXTRAS[k]
	out["theme_parts"] = ws.Parts.clean(out["theme_parts"])
	out["ui_font"] = ws.GONE_FONTS.get(out["ui_font"], out["ui_font"])
	return out


## The look as it is right now.
func now() -> Dictionary:
	var st: Dictionary = ws.workspace_settings
	var look := {"base": str(st.get("ui_theme", "midnight")), "accent": accent(), "tuning": st.get("tuning", {}), "full": true}
	for k: String in EXTRAS:
		look[k] = st.get(k, EXTRAS[k])
	return clean(look)


static func same(a: Dictionary, b: Dictionary) -> bool:
	for k: String in ["base", "accent"] + EXTRAS.keys():
		if a.get(k) != b.get(k):
			return false
	var x: Dictionary = (a["tuning"] as Dictionary).duplicate()
	var y: Dictionary = (b["tuning"] as Dictionary).duplicate()
	if not (bool(a.get("full", false)) and bool(b.get("full", false))):
		for k: String in SettingsPages.FIELD_KEYS:
			x.erase(k)
			y.erase(k)
	return x.size() == y.size() and x.keys().all(func(k: String) -> bool: return y.has(k) and is_equal_approx(float(x[k]), float(y[k])))


## Whether the theme in use was changed since it was saved.
func changed() -> bool:
	var a := active()
	return not a.is_empty() and not same(now(), a["look"])


# ---------------------------------------------------------------- Accent color

func accent() -> String:
	var st: Dictionary = ws.workspace_settings
	if str(st.get("own_theme", "")) != "":
		return str(st.get("own_accent", ""))
	var all: Variant = st.get("theme_accents", {})
	return str((all as Dictionary).get(str(st.get("ui_theme", "midnight")), "")) if all is Dictionary else ""


func set_accent(hex: String) -> void:
	var st: Dictionary = ws.workspace_settings
	if str(st.get("own_theme", "")) != "":
		st["own_accent"] = hex
		return
	var all: Dictionary = (st.get("theme_accents", {}) as Dictionary).duplicate()
	if hex == "":
		all.erase(str(st.get("ui_theme", "midnight")))
	else:
		all[str(st.get("ui_theme", "midnight"))] = hex
	st["theme_accents"] = all


# ---------------------------------------------------------------- Using and saving

func use(id: String) -> void:
	var e := one(id)
	if e.is_empty():
		return
	_offer_to_save()
	if str(ws.workspace_settings.get("own_theme", "")) == "":
		# Comes back with the next built-in theme.
		ws.workspace_settings["own_before"] = now()
	ws.workspace_settings["own_theme"] = id
	_wear(e["look"])


## Before a built-in theme gets chosen: what was set for those comes back.
func leave() -> void:
	var st: Dictionary = ws.workspace_settings
	if str(st.get("own_theme", "")) == "":
		return
	_offer_to_save()
	var b: Variant = st.get("own_before")
	st["own_theme"] = ""
	st["own_accent"] = ""
	st["own_before"] = {}
	_put(clean(b if b is Dictionary else {}))


func save(name: String) -> void:
	var st: Dictionary = ws.workspace_settings
	var look := now()
	var id := "own_%x_%x" % [int(Time.get_unix_time_from_system()), randi() & 0xffff]
	list().append({"id": id, "name": _free_name(name), "look": look})
	_write()
	if str(st.get("own_theme", "")) == "":
		# What was set under Interface now belongs to this theme, and the built-in ones look as they came.
		var plain := look.duplicate(true)
		plain["tuning"] = {}
		st["own_before"] = plain
	st["own_theme"] = id
	st["own_accent"] = look["accent"]
	_done("Saved to Your Themes")


func save_changes() -> void:
	var a := active()
	if a.is_empty():
		return
	var before: Dictionary = a["look"]
	a["look"] = now()
	_write()
	_done("Saved", "Undo", func():
		a["look"] = before
		_write()
		ws._settings_pages.sync())


func undo_changes() -> void:
	var a := active()
	if not a.is_empty():
		_wear(a["look"])


func rename(id: String, name: String) -> void:
	var e := one(id)
	if e.is_empty() or name == e["name"]:
		return
	e["name"] = _free_name(name)
	_write()
	ws._settings_pages.sync()


func delete(id: String) -> void:
	var e := one(id)
	if e.is_empty():
		return
	var at := list().find(e)
	var st: Dictionary = ws.workspace_settings
	var was_on: bool = str(st.get("own_theme", "")) == id
	var look := now()
	var before: Variant = st.get("own_before", {})
	list().erase(e)
	_write()
	if was_on:
		ws._choose_theme(e["look"]["base"])
	_done("Deleted", "Undo", func():
		list().insert(mini(at, list().size()), e)
		_write()
		if was_on:
			st = ws.workspace_settings
			st["own_theme"] = id
			st["own_before"] = before
			_wear(look)
		ws._settings_pages.sync())


func export_one(id: String) -> void:
	var e := one(id)
	if e.is_empty():
		return
	var tmp := OS.get_user_data_dir().path_join("theme_export.json")
	NotesManager.atomic_write_text(tmp, JSON.stringify({"inknotes_theme": 1, "name": e["name"], "look": e["look"]}, "\t"))
	var fname: String = str(e["name"]).validate_filename()
	await ws._deliver_file(tmp, (fname if fname != "" else "Theme") + ".json", "Exported")


## Adds the theme of a file and puts it on.
func take_file(d: Dictionary) -> void:
	var id := "own_%x_%x" % [int(Time.get_unix_time_from_system()), randi() & 0xffff]
	var name := str(d.get("name", "")).strip_edges().left(40)
	list().append({"id": id, "name": _free_name(name if name != "" else "Theme"), "look": clean(d["look"])})
	_write()
	use(id)
	_done("Theme Imported")


func suggestion() -> String:
	return _free_name("My Theme")


func _free_name(name: String) -> String:
	var taken := list().map(func(e: Dictionary) -> String: return e["name"])
	var out := name
	var n := 2
	while out in taken:
		out = "%s %d" % [name.left(36), n]
		n += 1
	return out


func _write() -> void:
	NotesManager.atomic_write_text(PATH, JSON.stringify(_all))


func _done(text: String, action := "", cb := Callable()) -> void:
	ws._settings_pages.sync()
	ws._save_workspace()
	ws._assist.notify_user(text, action, cb)


# Choosing another theme drops changes that weren't saved, so there is a way to keep them.
func _offer_to_save() -> void:
	if not changed():
		return
	var a := active()
	var look := now()
	ws._assist.notify_user("Changes to \"%s\" weren't saved" % a["name"], "Save", func():
		a["look"] = look
		_write()
		ws._settings_pages.sync())


func _put(look: Dictionary) -> void:
	var st: Dictionary = ws.workspace_settings
	var stored: Dictionary = (st.get("tuning", {}) as Dictionary).duplicate()
	for k: String in SettingsPages.look_keys():
		if k in SettingsPages.FIELD_KEYS and not bool(look.get("full", false)):
			# Themes saved before these belonged to them leave them alone.
			continue
		stored.erase(k)
		if (look["tuning"] as Dictionary).has(k):
			stored[k] = look["tuning"][k]
		Tuning.put(k, float(stored.get(k, Tuning.usual(k))))
	st["tuning"] = stored
	for k: String in EXTRAS:
		st[k] = look[k]


func _wear(look: Dictionary) -> void:
	_put(look)
	ws.workspace_settings["ui_theme"] = look["base"]
	ws.workspace_settings["own_accent"] = look["accent"]
	ws.show_look()


# ---------------------------------------------------------------- Pictures of a theme

## Draws something the way it looks with these values, without touching the look in use.
static func with_look(tuning: Dictionary, draw: Callable) -> void:
	var gd := load("res://tuning.gd") as GDScript
	var was := {}
	for k: String in SettingsPages.look_keys():
		was[k] = gd.get(k)
		gd.set(k, float(tuning.get(k, Tuning.usual(k))))
	var round_was := UiIcons.round_all
	UiIcons.round_all = Tuning.ui_round * Tuning.ui_round_win
	draw.call()
	UiIcons.round_all = round_was
	for k: String in was:
		gd.set(k, was[k])
