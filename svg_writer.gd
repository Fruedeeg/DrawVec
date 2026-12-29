extends RefCounted
## Makes an SVG of a page the PDF export has drawn. It reads the few commands our own PDFs consist of
## and writes the same shapes, so both always look alike.

var _objs: Array                         # what the PDF writer has collected
var _defs := PackedStringArray()
var _made := {}                          # pictures, patterns and masks that are there already
var _n := 0
var _top: Transform2D                    # from the page of the PDF to the picture


## objs: from the PDF export, page: the number of the page's object
static func make(objs: Array, page: int) -> String:
	var w := new()
	w._objs = objs
	var d := w._dict(page)
	var box := _numbers(d, "MediaBox")
	var body := PackedStringArray()
	body.append("<g transform=\"matrix(1 0 0 -1 0 %s)\">" % _f(box[3]))
	w._top = Transform2D(Vector2(1, 0), Vector2(0, -1), Vector2(0, box[3]))
	w._run(w._text(_ref(d, "Contents")), d, body, w._top, {})
	body.append("</g>")
	return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg xmlns=\"http://www.w3.org/2000/svg\" xmlns:xlink=\"http://www.w3.org/1999/xlink\" width=\"%s\" height=\"%s\" viewBox=\"0 0 %s %s\">\n<defs>%s</defs>\n%s\n</svg>\n" % [
		_f(box[2]), _f(box[3]), _f(box[2]), _f(box[3]), "\n".join(w._defs), "\n".join(body)]


static func _f(v: float) -> String:
	return String.num(v, 3)


func _dict(id: int) -> String:
	return str(_objs[id - 1]["dict"])


func _bytes(id: int) -> PackedByteArray:
	var o: Dictionary = _objs[id - 1]
	var b: PackedByteArray = o["stream"]
	if "/FlateDecode" in str(o["dict"]) and not b.is_empty():
		return b.decompress_dynamic(-1, FileAccess.COMPRESSION_DEFLATE)
	return b


func _text(id: int) -> String:
	return _bytes(id).get_string_from_ascii()


static func _ref(d: String, key: String) -> int:
	var p := d.find("/%s " % key)
	if p < 0:
		return -1
	var t := d.substr(p + key.length() + 2, 16).get_slice(" ", 0)
	return int(t) if t.is_valid_int() else -1


static func _numbers(d: String, key: String) -> PackedFloat64Array:
	var p := d.find("/%s [" % key)
	return d.substr(p + key.length() + 3, d.find("]", p) - p - key.length() - 3).split_floats(" ", false) if p >= 0 else PackedFloat64Array()


static func _value(d: String, key: String, or_else := "") -> String:
	var p := d.find("/%s " % key)
	if p < 0:
		return or_else
	var t := d.substr(p + key.length() + 2)
	var e := 0
	while e < t.length() and not t[e] in " >]":
		e += 1
	return t.left(e)


# What a name such as /Im3 stands for in the page's or a form's list
func _find(res: String, name: String) -> int:
	return _ref(res, name.substr(1))


static func _col(a: PackedStringArray, i: int) -> String:
	return "#%02x%02x%02x" % [clampi(roundi(float(a[i]) * 255.0), 0, 255), clampi(roundi(float(a[i + 1]) * 255.0), 0, 255), clampi(roundi(float(a[i + 2]) * 255.0), 0, 255)]


func _run(code: String, res: String, out: PackedStringArray, at: Transform2D, state: Dictionary) -> void:
	var s := {"fill": "#000000", "line": "#000000", "w": 1.0, "ca": 1.0, "bm": "", "cap": "", "mask": ""}
	s.merge(state, true)
	s["open"] = 0
	s["at"] = at
	var stack: Array = []
	var path := PackedStringArray()
	var clip := false
	for line in code.split("\n", false):
		if line.begins_with("BT "):
			_letters(line, out, s)
			continue
		var a := line.split(" ", false)
		var i := 0
		while i < a.size():
			var t := a[i]
			var ch := t.unicode_at(0)
			if ch >= 48 and ch <= 57 or ch == 45 or ch == 46 or ch == 47:
				i += 1
				continue
			match t:
				"m": path.append("M%s %s" % [a[i - 2], a[i - 1]])
				"l": path.append("L%s %s" % [a[i - 2], a[i - 1]])
				"c": path.append("C%s" % " ".join(a.slice(i - 6, i)))
				"h": path.append("Z")
				"re": path.append("M%s %sh%sv%sh%sZ" % [a[i - 4], a[i - 3], a[i - 2], a[i - 1], _f(-float(a[i - 2]))])
				"rg": s["fill"] = _col(a, i - 3)
				"RG": s["line"] = _col(a, i - 3)
				"w": s["w"] = float(a[i - 1])
				"J", "j":
					if t == "J":
						s["cap"] = " stroke-linecap=\"round\" stroke-linejoin=\"round\"" if a[i - 1] == "1" else ""
				"scn": s["fill"] = "url(#%s)" % _pattern(_find(res, a[i - 1]), _col(a, i - 4), s["at"])
				"f":
					if not path.is_empty():
						out.append("<path d=\"%s\" fill=\"%s\"%s/>" % ["".join(path), s["fill"], _look(s)])
						path.clear()
				"S":
					if not path.is_empty():
						out.append("<path d=\"%s\" fill=\"none\" stroke=\"%s\" stroke-width=\"%s\"%s%s/>" % ["".join(path), s["line"], _f(s["w"]), s["cap"], _look(s)])
						path.clear()
				"W": clip = true
				"n":
					if clip:
						_n += 1
						_defs.append("<clipPath id=\"c%d\"><path d=\"%s\"/></clipPath>" % [_n, "".join(path)])
						out.append("<g clip-path=\"url(#c%d)\">" % _n)
						s["open"] += 1
						clip = false
					path.clear()
				"q":
					stack.append(s.duplicate())
					s["open"] = 0
				"Q":
					for _k in int(s["open"]):
						out.append("</g>")
					if not stack.is_empty():
						s = stack.pop_back()
				"cm":
					var m := Transform2D(Vector2(float(a[i - 6]), float(a[i - 5])), Vector2(float(a[i - 4]), float(a[i - 3])), Vector2(float(a[i - 2]), float(a[i - 1])))
					out.append("<g transform=\"matrix(%s)\">" % " ".join(a.slice(i - 6, i)))
					s["at"] = (s["at"] as Transform2D) * m
					s["open"] += 1
				"gs":
					var g := _dict(_find(res, a[i - 1]))
					if "/SMask" in g:
						s["mask"] = " mask=\"url(#%s)\"" % _mask(_ref(g, "G"), s["at"])
					else:
						s["ca"] = float(_value(g, "ca", "1"))
						var bm := _value(g, "BM").trim_prefix("/")
						s["bm"] = "" if bm in ["", "Normal"] else _blend(bm)
				"Do": _picture_or_form(_find(res, a[i - 1]), out, s)
			i += 1
	for _k in int(s["open"]):
		out.append("</g>")


static func _blend(b: String) -> String:
	var t := ""
	for i in b.length():
		t += ("-" if i > 0 and b[i] == b[i].to_upper() else "") + b[i].to_lower()
	return t


static func _look(s: Dictionary) -> String:
	return ("" if float(s["ca"]) > 0.995 else " opacity=\"%s\"" % _f(s["ca"])) + ("" if s["bm"] == "" else " style=\"mix-blend-mode:%s\"" % s["bm"]) + str(s["mask"])


func _picture_or_form(id: int, out: PackedStringArray, s: Dictionary) -> void:
	if id < 1:
		return
	var d := _dict(id)
	if "/Subtype /Form" in d:
		var r := _ref(d, "Resources")
		out.append("<g%s>" % _look(s))
		_run(_text(id), _dict(r) if r > 0 else "", out, s["at"], {})
		out.append("</g>")
		return
	var href := _picture(id)
	if href != "":
		out.append("<image width=\"1\" height=\"1\" preserveAspectRatio=\"none\" transform=\"matrix(1 0 0 -1 0 1)\"%s xlink:href=\"%s\"/>" % [_look(s), href])


func _picture(id: int) -> String:
	if _made.has(id):
		return _made[id]
	var d := _dict(id)
	var mask := _ref(d, "SMask")
	var b := _bytes(id)
	var out := ""
	if "/DCTDecode" in d and mask < 0:
		out = "data:image/jpeg;base64," + Marshalls.raw_to_base64(b)
	else:
		var im: Image
		if "/DCTDecode" in d:
			im = Image.new()
			im.load_jpg_from_buffer(b)
		else:
			im = Image.create_from_data(int(_value(d, "Width")), int(_value(d, "Height")), false, Image.FORMAT_L8 if "/DeviceGray" in d else Image.FORMAT_RGB8, b)
		if mask > 0 and im != null:
			im.convert(Image.FORMAT_RGBA8)
			var px := im.get_data()
			var al := _bytes(mask)
			for i in mini(al.size(), px.size() / 4):
				px[i * 4 + 3] = al[i]
			im = Image.create_from_data(im.get_width(), im.get_height(), false, Image.FORMAT_RGBA8, px)
		if im != null and not im.is_empty():
			out = "data:image/png;base64," + Marshalls.raw_to_base64(im.save_png_to_buffer())
	_made[id] = out
	return out


# Paper grain: a stencil in one color, repeated
func _pattern(id: int, color: String, at: Transform2D) -> String:
	var key := "%d%s%s" % [id, color, at]
	if _made.has(key):
		return _made[key]
	var d := _dict(id)
	var pic := _ref(d, "G")
	var pd := _dict(pic)
	var w := int(_value(pd, "Width"))
	var h := int(_value(pd, "Height"))
	var bits := _bytes(pic)
	var c := Color.html(color)
	var px := PackedByteArray()
	px.resize(w * h * 4)
	for i in w * h:
		px[i * 4] = c.r8
		px[i * 4 + 1] = c.g8
		px[i * 4 + 2] = c.b8
		px[i * 4 + 3] = 0 if (bits[i >> 3] >> (7 - (i & 7))) & 1 else 255
	var m := _numbers(d, "Matrix")
	# The pattern lies on the page, not on what is being drawn.
	var root: Transform2D = at.affine_inverse() * _top * Transform2D(Vector2(m[0], m[1]), Vector2(m[2], m[3]), Vector2(m[4], m[5]))
	_n += 1
	_defs.append("<pattern id=\"p%d\" patternUnits=\"userSpaceOnUse\" width=\"1\" height=\"1\" patternTransform=\"matrix(%s %s %s %s %s %s)\"><image width=\"1\" height=\"1\" preserveAspectRatio=\"none\" xlink:href=\"data:image/png;base64,%s\"/></pattern>" % [
		_n, root.x.x, root.x.y, root.y.x, root.y.y, root.origin.x, root.origin.y, Marshalls.raw_to_base64(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, px).save_png_to_buffer())])
	_made[key] = "p%d" % _n
	return _made[key]


func _mask(form: int, at: Transform2D) -> String:
	var key := "m%d" % form
	if not _made.has(key):
		var inner := PackedStringArray()
		var r := _ref(_dict(form), "Resources")
		_run(_text(form), _dict(r) if r > 0 else "", inner, at, {})
		_defs.append("<mask id=\"%s\" style=\"mask-type:alpha\" maskUnits=\"userSpaceOnUse\" x=\"-100000\" y=\"-100000\" width=\"200000\" height=\"200000\">%s</mask>" % [key, "".join(inner)])
		_made[key] = key
	return key


# Text in Helvetica. Letters that were drawn as shapes come a second time as unseen text; that is skipped.
func _letters(line: String, out: PackedStringArray, s: Dictionary) -> void:
	if " 3 Tr " in line:
		return
	var a := line.left(line.find(" Tm")).split(" ", false)
	var n := a.size()
	var from := line.find("(") + 1
	var t := line.substr(from, line.rfind(") Tj") - from)
	var said := ""
	var i := 0
	while i < t.length():
		if t[i] == "\\" and i + 1 < t.length():
			if t[i + 1] in "01234567":
				var code := (int(t[i + 1]) << 6) + (int(t[i + 2]) << 3) + int(t[i + 3])
				said += _letter(code)
				i += 4
			else:
				said += t[i + 1]
				i += 2
		else:
			said += t[i]
			i += 1
	var font := a[1]
	out.append("<text font-family=\"Helvetica, Arial, sans-serif\" font-size=\"%s\"%s%s fill=\"%s\" xml:space=\"preserve\" transform=\"matrix(%s) scale(1 -1)\"%s>%s</text>" % [
		a[2], " font-weight=\"bold\"" if font in ["/F2", "/F4"] else "", " font-style=\"italic\"" if font in ["/F3", "/F4"] else "", _col(a, 4), " ".join(a.slice(n - 6)), _look(s), said.xml_escape()])


static func _letter(code: int) -> String:
	var special: Dictionary = load("res://pdf_exporter.gd").WINANSI_SPECIAL
	var k: Variant = special.find_key(code)
	return String.chr(int(k) if k != null else code)
