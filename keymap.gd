extends RefCounted
## Keyboard shortcuts and what the user made of them.

## [id, name, keys]. The first group is handled by the page itself, which knows it by its usual keys;
## everything in "more" is sent on to the workspace.
const TOOLS := [["pen", "Pen", "B"], ["highlighter", "Highlighter", "H"], ["hull_highlighter", "Area Highlighter", "G"], ["eraser", "Eraser / Pen", "E"], ["lasso_eraser", "Area Eraser", "F"],
	["select", "Lasso", "S"], ["shape", "Line and Shapes", "L"], ["text", "Text", "T"], ["screenshot", "Snapshot", "K"], ["vspace", "Add Space", "V"], ["thinner", "Thinner", "["], ["thicker", "Thicker", "]"], ["quick", "Quick Menu", "Q"]]
const EDIT := [["undo", "Undo", "Ctrl+Z"], ["redo", "Redo", "Ctrl+Y"], ["copy", "Copy", "Ctrl+C"], ["cut", "Cut", "Ctrl+X"], ["paste", "Paste", "Ctrl+V"], ["paste_image", "Paste Image", "Ctrl+Shift+V"], ["duplicate", "Duplicate", "Ctrl+D"],
	["rotate", "Rotate 90°", "Ctrl+R"], ["all", "Select All", "Ctrl+A"], ["delete", "Delete Selection", "Delete"], ["save", "Save Now", "Ctrl+S"]]
const VIEW := [["zoom_in", "Zoom In", "Ctrl+="], ["zoom_out", "Zoom Out", "Ctrl+-"], ["zoom_100", "Zoom to 100%", "Ctrl+0"], ["zoom_fit", "Fit Everything", "Ctrl+9"], ["home", "Back to the Start", "Home"],
	["new", "New Note", "Ctrl+N"], ["open", "All Notes", "Ctrl+O"], ["close", "Close Tab", "Ctrl+W"], ["next_tab", "Next Tab", "Ctrl+Tab"], ["help", "Shortcuts", "F1"]]
const MORE := [["aids", "Drawing Aids", "A"], ["ruler", "Ruler", "R"], ["sym", "Symmetry", "M"], ["pick", "Pick a Color", "I"], ["tip_left", "Turn Tip Left", ","], ["tip_right", "Turn Tip Right", "."], ["laser", "Laser Pointer", "N"], ["tape", "Tape", "J"], ["graph", "Graph", "U"], ["calc", "Calculator", "C"],
	["find", "Find in Note", "Ctrl+F"], ["words", "Select Text", ""], ["practice", "Practice", ""], ["timer", "Timer", ""], ["toolbox", "All Tools", ""], ["triangle", "Set Square", ""], ["protractor", "Protractor", ""], ["compass", "Compass", ""], ["curve", "Curve Ruler", ""], ["guide", "Drawing Guides", ""], ["gauge", "Measure", ""], ["convert", "Unit Converter", ""],
	["elements", "Periodic Table", ""], ["dice", "Random", ""], ["spot", "Spotlight", ""], ["reference", "Reference Picture", ""], ["brushes", "Brushes", ""], ["dark", "Dark Page", "D"], ["sticker", "Stickers", ""], ["image", "Insert Image", ""], ["outline", "Outline", "O"], ["layers", "Layers", "Shift+L"], ["layer_new", "New Layer", "Ctrl+Shift+N"], ["layer_up", "Layer Above", "Alt+]"], ["layer_down", "Layer Below", "Alt+["], ["layer_solo", "Show Only This Layer", ""], ["layer_pick", "Find Layer by Tapping", ""], ["zoom_lock", "Lock Zoom", ""], ["finger", "Draw with Finger", ""], ["last_tool", "Previous Tool", "X"]]
const GROUPS := [["Tools", TOOLS], ["Art and Study", MORE], ["Edit", EDIT], ["View and Notes", VIEW]]

static var own := {}                     # id -> keys, "" for none


static func take(d: Variant) -> void:
	own = {}
	if d is Dictionary:
		for k in d:
			own[str(k)] = str(d[k])


static func usual(id: String) -> String:
	for g: Array in GROUPS:
		for a: Array in g[1]:
			if a[0] == id:
				return a[2]
	return ""


static func keys_of(id: String) -> String:
	return own.get(id, usual(id))


static func name_of(id: String) -> String:
	for g: Array in GROUPS:
		for a: Array in g[1]:
			if a[0] == id:
				return a[1]
	return id


static func allows_action(id: String, mode: String) -> bool:
	if mode == "all":
		return true
	if mode == "notes":
		return not (id in ["brushes", "reference", "sym", "guide", "pick", "tip_left", "tip_right"])
	if mode == "art":
		return not (id in ["highlighter", "hull_highlighter", "vspace", "outline", "calc", "convert", "graph", "elements", "find", "words", "practice", "timer", "dice", "laser", "spot", "tape"])
	return true


## A key press as text, such as "Ctrl+Shift+V". "" for a modifier on its own.
static func text(k: InputEventKey) -> String:
	if k.keycode in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META, KEY_NONE]:
		return ""
	var key := OS.get_keycode_string(k.keycode)
	key = {"BracketLeft": "[", "BracketRight": "]", "Equal": "=", "Minus": "-", "Plus": "=", "Kp Add": "=", "Kp Subtract": "-", "Comma": ",", "Period": ".", "Slash": "/", "Semicolon": ";"}.get(key, key.trim_prefix("Kp "))
	return ("Ctrl+" if k.is_command_or_control_pressed() else "") + ("Alt+" if k.alt_pressed else "") + ("Shift+" if k.shift_pressed else "") + key


static func event_for(t: String) -> InputEventKey:
	var k := InputEventKey.new()
	k.pressed = true
	var parts := t.split("+", false)
	var key: String = parts[-1]
	k.keycode = OS.find_keycode_from_string({"[": "BracketLeft", "]": "BracketRight", "=": "Equal", "-": "Minus"}.get(key, key))
	if parts.has("Ctrl"):
		if OS.has_feature("macos") or OS.has_feature("ios"):
			k.meta_pressed = true
		else:
			k.ctrl_pressed = true
	k.shift_pressed = parts.has("Shift")
	k.alt_pressed = parts.has("Alt")
	return k


## What a key press stands for: [action for the workspace, key press for the page]. Both empty: nothing.
static func read(k: InputEventKey) -> Array:
	var t := text(k)
	if t == "":
		return ["", k]
	for id: String in own:
		if own[id] == t:
			return _means(id, k)
	for g: Array in GROUPS:
		for a: Array in g[1]:
			if a[2] == t:
				# Moved to other keys, so these no longer do anything.
				return ["", null] if own.has(a[0]) else _means(a[0], k)
	return ["", k]


static func _means(id: String, k: InputEventKey) -> Array:
	if usual(id) == "" or MORE.any(func(a: Array) -> bool: return a[0] == id):
		return [id, null]
	var e := event_for(usual(id))
	e.echo = k.echo
	return ["", e]


## Gives an action other keys and takes them away from whoever had them. Returns the one that lost them.
static func put(id: String, t: String) -> String:
	var lost := ""
	if t != "":
		for g: Array in GROUPS:
			for a: Array in g[1]:
				if a[0] != id and keys_of(a[0]) == t:
					lost = a[0]
		for o: String in own:
			if o != id and own[o] == t:
				lost = o
		if lost != "":
			own[lost] = ""
	own[id] = t
	if t == usual(id) and usual(id) != "":
		own.erase(id)
	if t == "" and usual(id) == "":
		own.erase(id)
	return lost
