extends RefCounted
## How pictures look on a dark page. A photo stays as it is. A drawing on white paper, a screenshot of text or black
## lines on nothing would glare or disappear there: those turn dark the way a PDF page does (pdf_look.gd).

const PdfLook := preload("res://pdf_look.gd")
const PictureJudge := preload("res://picture_judge.gd")
const ALL := Rect2(0, 0, 1, 1)
const SIDE := 960        # how large a picture gets looked at
const PAGE := Color(10, 3, 0, 1)       # drawn like a page
const INK := Color(12, 12, 12, 1)      # drawn like ink

static var _tasks: Array[int] = []     # what is still running in the background
static var _over := false              # the app closes
static var _next := 0                  # the frame in which the next one may be read back from the graphics chip


## What is known about a picture: [] for one that stays as it is, a list like the ones in pdf_look.gd for one that turns
## dark, null while somebody is still looking. done: called when that changes
static func of(tex: Texture2D, done: Callable) -> Variant:
	var got: Variant = tex.get_meta("dark", 0)
	if got is Array:
		return got
	if got is bool:
		return null
	var small: Image = tex.get_meta("small") if tex.has_meta("small") else null
	if small == null:
		# Not made by NoteImage. Reading it back takes a moment, so only one at a time.
		if tex.has_meta("parts") or Engine.get_process_frames() < _next:
			# In the next frame. Later in this one it would ask again and again without an end.
			var loop := Engine.get_main_loop() as SceneTree
			if done.is_valid() and loop != null and not loop.process_frame.is_connected(done):
				loop.process_frame.connect(done, CONNECT_ONE_SHOT)
			return null
		_next = Engine.get_process_frames() + 3
		small = tex.get_image()
		if small == null or small.is_empty():
			tex.set_meta("dark", [])
			return []
	else:
		tex.remove_meta("small")
	tex.set_meta("dark", true)
	tex.set_meta("guess", _first_guess(small))
	in_background(func() -> void:
		var list := look_at(small)
		var solid := _solid(small)
		var light := Image.new()
		light.copy_from(small)
		light.clear_mipmaps()
		light.convert(Image.FORMAT_L8)
		light.resize(24, 24, Image.INTERPOLATE_BILINEAR if light.get_width() < 200 else Image.INTERPOLATE_TRILINEAR)
		(func() -> void:
			tex.set_meta("dark", list)
			tex.set_meta("solid", solid)
			tex.set_meta("light", light)
			if done.is_valid():
				done.call()
		).call_deferred()
	)
	return null


## Until it is known: does it look like white paper with something on it? Then it must not glare in the meantime.
static func guess(tex: Texture2D) -> bool:
	return tex.get_meta("guess", false)


static func _first_guess(img: Image) -> bool:
	if img.is_compressed() or mini(img.get_width(), img.get_height()) < 8:
		return false
	var white := 0
	for y in 24:
		for x in 24:
			var c := img.get_pixel((x * 2 + 1) * img.get_width() / 48, (y * 2 + 1) * img.get_height() / 48)
			white += 1 if c.a > 0.5 and minf(c.r, minf(c.g, c.b)) > 0.9 else 0
	return white > 24 * 24 * 0.5


static func in_background(what: Callable) -> void:
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	_tasks.append(WorkerThreadPool.add_task(what))


## Before the app closes
static func finish() -> void:
	_over = true
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()
	_over = false


## Does it cover what is below it? Known as soon as of() is.
static func is_solid(tex: Texture2D) -> bool:
	return tex.get_meta("solid", false)


static func glare(tex: Texture2D) -> float:
	var light: Image = tex.get_meta("light") if tex.has_meta("light") else null
	if light == null:
		return 0.0
	if not tex.has_meta("glare"):
		var sum := 0
		for v in light.get_data():
			sum += v
		tex.set_meta("glare", smoothstep(0.4, 0.8, sum / 255.0 / 576.0))
	return tex.get_meta("glare")


static func light_at(tex: Texture2D, at: Vector2) -> float:
	var light: Image = tex.get_meta("light") if tex.has_meta("light") else null
	return light.get_pixelv(Vector2i((at * 24.0).clamp(Vector2.ZERO, Vector2(23, 23)))).r if light != null else -1.0


static func _solid(img: Image) -> bool:
	if img.detect_alpha() == Image.ALPHA_NONE:
		return true
	var n := 0
	var full := 0
	for y in range(1, img.get_height(), 7):
		for x in range(1, img.get_width(), 7):
			n += 1
			full += 1 if img.get_pixel(x, y).a > 0.5 else 0
	return full > n * 0.85


## A small copy of a picture that is about to become a texture, for of()
static func small_of(img: Image) -> Image:
	if img.is_compressed():
		return null
	var s := img.get_size()
	var level := 0
	while maxi(s.x, s.y) >> level > SIDE:
		level += 1
	if level == 0:
		return img
	if not img.has_mipmaps() or level > img.get_mipmap_count():
		return null
	var from := img.get_mipmap_offset(level)
	var size := Vector2i(maxi(1, s.x >> level), maxi(1, s.y >> level))
	var bits := img.get_data()
	var to := img.get_mipmap_offset(level + 1) if level < img.get_mipmap_count() else bits.size()
	return Image.create_from_data(size.x, size.y, false, img.get_format(), bits.slice(from, to))


## For worker threads
static func look_at(from: Image) -> Array:
	var img := Image.new()
	img.copy_from(from)
	if img.is_compressed() and img.decompress() != OK:
		return []
	img.clear_mipmaps()
	var by := float(SIDE) / maxi(img.get_width(), img.get_height())
	if by < 1.0:
		img.resize(maxi(1, int(img.get_width() * by)), maxi(1, int(img.get_height() * by)), Image.INTERPOLATE_BILINEAR)
	if mini(img.get_width(), img.get_height()) < 8:
		return []
	img.convert(Image.FORMAT_RGBA8)
	if img.detect_alpha() != Image.ALPHA_NONE:
		var how := _clear(img)
		if how < 2:
			return [] if how == 0 else [[ALL, PAGE]]
	img.convert(Image.FORMAT_RGB8)
	# The same judge as for the pictures in PDFs
	var plan := PictureJudge.plan(img)
	var parts: Variant = _parts(img, plan)
	if parts is Array:
		return parts
	if plan["photo"] and plan["whole"]:
		# A sheet of paper in the shade looks like a photo until the light on it is evened out.
		var shade := PdfLook.judge(img, null, true)
		if not shade.has("light"):
			return []
		var d := img.get_data()
		PdfLook._flatten(d, img.get_width(), img.get_height(), shade["light"])
		var flat := PictureJudge.plan(Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d))
		if flat["photo"]:
			return []
		return [[ALL, PAGE], PdfLook.lit(shade["light"], Transform2D(Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)), ALL)]
	var out: Array = [[ALL, PAGE]]
	if not plan["photo"]:
		# Gray or yellow paper
		var paper := PdfLook.judge(img, null, true)
		if paper.has("gain"):
			var c: Color = paper["gain"]
			out.append([ALL, PdfLook.LIT, 1, PackedColorArray([c, c, c, c]), 0.5, ALL, []])
		elif paper.has("light"):
			out.append(PdfLook.lit(paper["light"], Transform2D(Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)), ALL))
		else:
			# Words on a strong color and dark boxes, as on the pages of a PDF
			out.append_array(load("res://pdf_areas.gd").find(img, "", 0, null))
		return out
	return out + PdfLook.boxes(_near(plan), plan["w"], plan["h"], ALL)


# A snapshot of a page or a screenshot: words with pictures between them. The judge knows pictures, not pages, so each part
# is looked at for itself. Null if it is no such thing.
static func _parts(img: Image, plan: Dictionary, deep := 0) -> Variant:
	var s := img.get_size()
	var side := maxi(s.x, s.y)
	var fine := PictureJudge.CELLS if deep == 0 else clampi(side / 3, 100, 320)
	var w := clampi(roundi(float(s.x) * fine / side), 1, s.x)
	var h := clampi(roundi(float(s.y) * fine / side), 1, s.y)
	if w < 8 or h < 8:
		return null
	var level := PackedByteArray()
	var cells := PictureJudge._cells(img, w, h, level)
	if cells.count(PictureJudge.WHITE) * 100 < w * h * 25:
		return null
	var boxes: Array[Rect2i] = []
	if deep == 0:
		boxes = PictureJudge._pieces(cells, w, h)
	else:
		_cut(cells, w, Rect2i(0, 0, w, h), boxes)
		boxes.sort_custom(func(a: Rect2i, b: Rect2i) -> bool: return a.get_area() > b.get_area())
	if boxes.size() < 2:
		return null
	var out: Array = [[ALL, PAGE]]
	var words := 0
	var small := 0
	var n := 0
	for b in boxes:
		if _over:
			return out
		var from := Vector2i(b.position.x * s.x / w, b.position.y * s.y / h)
		var at := Rect2i(from, Vector2i(b.end.x * s.x / w, b.end.y * s.y / h) - from)
		if b.get_area() * 80 < w * h or mini(at.size.x, at.size.y) < 24 or n >= 12:
			if b.size.x > b.size.y * 5:
				words += 1
			else:
				small += 1
			continue
		n += 1
		var q := PictureJudge.turn(img, at)
		if q > 0.97:
			words += 1
			continue
		var part := img.get_region(at)
		var here := PictureJudge.plan(part)
		var r := Rect2(Vector2(at.position) / Vector2(s), Vector2(at.size) / Vector2(s))
		# Seen from closer, there may be gaps in it as well
		var finer: Variant = _parts(part, here, deep + 1) if deep < 2 and here["photo"] and not here["whole"] and b.get_area() * 10 < w * h * 9 else null
		if finer is Array:
			words += 1
			for k: Array in (finer as Array).slice(1):
				out.append([Rect2(r.position + (k[0] as Rect2).position * r.size, (k[0] as Rect2).size * r.size), k[1]])
		elif not here["photo"]:
			words += 1
		elif here["whole"]:
			out.append([r, PdfLook.KEEP])
		else:
			out.append_array(PdfLook.boxes(_near(here), here["w"], here["h"], r))
	return out if words > 0 or small > 2 or not plan["photo"] else null


# White is only cut away right beside what stays. Farther off there may be words, and those turn.
static func _near(plan: Dictionary) -> PackedByteArray:
	const FAR := 2
	var marks: PackedByteArray = plan["marks"].duplicate()
	var w: int = plan["w"]
	var h: int = plan["h"]
	# A crumb next to something large is a word as well.
	var seen := PackedByteArray()
	seen.resize(w * h)
	var groups: Array[PackedInt32Array] = []
	var most := 0
	for start in w * h:
		if seen[start] == 1 or marks[start] != PictureJudge.PHOTO:
			continue
		var group := PackedInt32Array([start])
		seen[start] = 1
		var at := 0
		while at < group.size():
			var i := group[at]
			at += 1
			for k: int in [i - 1 if i % w > 0 else -1, i + 1 if i % w < w - 1 else -1, i - w, i + w]:
				if k >= 0 and k < w * h and seen[k] == 0 and marks[k] == PictureJudge.PHOTO:
					seen[k] = 1
					group.append(k)
		groups.append(group)
		most = maxi(most, group.size())
	for group in groups:
		if group.size() * 40 < most:
			for i in group:
				marks[i] = PictureJudge.PAGE
	var cut := marks.duplicate()
	for y in h:
		for x in w:
			if marks[y * w + x] != PictureJudge.RIM:
				continue
			var by := false
			for j in range(maxi(0, y - FAR), mini(h, y + FAR + 1)):
				for i in range(maxi(0, x - FAR), mini(w, x + FAR + 1)):
					by = by or marks[j * w + i] == PictureJudge.PHOTO
			if not by:
				cut[y * w + x] = PictureJudge.PAGE
	return cut


# Divides a part along white stripes that go all the way through it, again and again
static func _cut(cells: PackedByteArray, w: int, r: Rect2i, out: Array[Rect2i], still := 0) -> void:
	const GAP := 2
	var down := still == 0 and r.size.y > r.size.x or still == 1 and r.size.y <= r.size.x
	var n := r.size.y if down else r.size.x
	var m := r.size.x if down else r.size.y
	var runs: Array[Vector2i] = []
	var from := -1
	var last := -1
	for i in n:
		var i0 := (r.position.y + i) * w + r.position.x if down else r.position.y * w + r.position.x + i
		var step := 1 if down else w
		var full := false
		for k in m:
			if cells[i0 + k * step] != PictureJudge.WHITE:
				full = true
				break
		if not full:
			continue
		if from >= 0 and i - last > GAP:
			runs.append(Vector2i(from, last + 1))
			from = -1
		if from < 0:
			from = i
		last = i
	if from >= 0:
		runs.append(Vector2i(from, last + 1))
	if runs.size() == 1 and still == 1:
		var k := runs[0]
		out.append(Rect2i(r.position.x, r.position.y + k.x, r.size.x, k.y - k.x) if down else Rect2i(r.position.x + k.x, r.position.y, k.y - k.x, r.size.y))
		return
	for k in runs:
		if out.size() < 300:
			_cut(cells, w, Rect2i(r.position.x, r.position.y + k.x, r.size.x, k.y - k.x) if down else Rect2i(r.position.x + k.x, r.position.y, k.y - k.x, r.size.y), out, 1 if runs.size() == 1 else 0)


# A picture with clear parts. 0: stays, 1: turns dark, 2: is hardly clear anywhere. Then img is on white afterwards.
static func _clear(img: Image) -> int:
	var d := img.get_data()
	var clear := 0
	var dark := 0
	var light := 0
	var tones := 0
	var n := 0
	var bins := PackedInt32Array()
	bins.resize(16)
	for i in range(0, d.size() - 3, 4 * maxi(1, d.size() / 160000)):
		n += 1
		if d[i + 3] < 128:
			clear += 1
			continue
		var hi := maxi(d[i], maxi(d[i + 1], d[i + 2]))
		var lo := mini(d[i], mini(d[i + 1], d[i + 2]))
		bins[(d[i] * 54 + d[i + 1] * 183 + d[i + 2] * 19) >> 12] += 1
		if hi < 90:
			dark += 1
		elif lo > 205:
			light += 1
	var seen := n - clear
	if seen < 8:
		return 0
	for b in bins:
		tones += 1 if b > seen * 0.03 else 0
	var paper := Image.create(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8)
	paper.fill(Color.WHITE)
	paper.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i.ZERO)
	if clear < n * 0.12:
		img.copy_from(paper)
		return 2
	# Lines that would disappear, and nothing with the tones of a photo in it
	if light > seen * 0.6:
		return 1 if dark > seen * 0.02 else 0
	return 1 if dark > seen * 0.25 and tones < 9 else 0


## The shader for the layer with the pictures on a dark page
static func code(ink_code: String) -> String:
	var c: String = PdfLook.dark_code().replace("shader_type canvas_item;\n", "shader_type canvas_item;\n" + ink_code)
	c = c.replace("\nvoid fragment() {\n", """
void fragment() {
	if (_v_mod.a > 0.75 && _v_mod.r < 1.5) {
		vec2 size = max(vec2(1.0), vec2(textureSize(TEXTURE, 0)));
		vec2 along = dFdx(UV);
		vec2 down = dFdy(UV);
		COLOR = (fast_mode > 0.5 ? texture(TEXTURE, UV) : _crisp(TEXTURE, UV, size, along, down, max(length(along * size), length(down * size)))) * _v_mod;
	} else if (_v_mod.r > 11.0) {
		COLOR = texture(TEXTURE, UV);
		COLOR.rgb = _dark_adapt_rgb(COLOR.rgb);
	} else {
""")
	return c.trim_suffix("\n") + "\n}\n"


static func draw(ci: CanvasItem, tex: Texture2D, rect: Rect2, list: Array) -> void:
	for k: Array in list:
		if k[1] == PdfLook.LIT:
			if not tex is AtlasTexture:
				PdfLook.draw_lit(ci, k, tex, rect, ALL)
			continue
		var r: Rect2 = k[0]
		var s := tex.get_size()
		ci.draw_texture_rect_region(tex, Rect2(rect.position + r.position * rect.size, r.size * rect.size), Rect2(r.position * s, r.size * s), Color((k[1] as Color).r, 0, 0, 1) if (k[1] as Color).r > 1.5 and (k[1] as Color).r < 5.5 else k[1])


## The same for the previews in the notes browser, with round corners
static func card_code() -> String:
	var c: String = PdfLook.dark_code().replace("void vertex() {", "uniform vec2 card = vec2(180.0, 240.0);\nuniform float rad = 8.0;\nvarying vec2 _at;\nvoid vertex() {\n\t_at = VERTEX;")
	return c.trim_suffix("\n").trim_suffix("}") + """
	vec2 q = abs(_at - card * 0.5) - card * 0.5 + rad;
	COLOR.a *= (_v_mod.r < 1.5 ? 1.0 : _v_mod.a) * (1.0 - smoothstep(-0.8, 0.4, length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - rad));
}
"""


## part: how much of the picture shows, from its top
static func draw_card(ci: Control, tex: Texture2D, list: Array, part: float) -> void:
	var s := tex.get_size()
	for k: Array in list:
		var r := (k[0] as Rect2).intersection(Rect2(0, 0, 1, part))
		if k[1] == PdfLook.LIT:
			PdfLook.draw_lit(ci, k, tex, Rect2(Vector2.ZERO, ci.size / Vector2(1, part)), ALL)
		elif r.has_area():
			ci.draw_texture_rect_region(tex, Rect2(r.position / Vector2(1, part) * ci.size, r.size / Vector2(1, part) * ci.size), Rect2(r.position * s, r.size * s), Color((k[1] as Color).r, 0, 0, 1) if (k[1] as Color).r > 1.5 and (k[1] as Color).r < 5.5 else k[1])
