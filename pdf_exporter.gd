class_name PDFExporter
extends RefCounted

## Pure-GDScript vector + image PDF 1.4 exporter for InkCanvas notes.
## Usage:
##   PDFExporter.export_canvas_to_pdf(canvas, "/path/to/out.pdf", {"mode": "auto", "include_background": true})

const PaintPictures := preload("res://paint_pictures.gd")
const LayerStack := preload("res://layer_stack.gd")
const Tuning := preload("res://tuning.gd")
static var InkText: GDScript:
	get: return load("res://pdf_ink_text.gd")

const A4_W_PT := 595.28
const A4_H_PT := 841.89

static var _mixbox_lut_img: Image = null
static var _mixbox_lut_checked := false

const WINANSI_SPECIAL := {
	0x20AC: 0x80, 0x201A: 0x82, 0x0192: 0x83, 0x201E: 0x84, 0x2026: 0x85,
	0x2020: 0x86, 0x2021: 0x87, 0x02C6: 0x88, 0x2030: 0x89, 0x0160: 0x8A,
	0x2039: 0x8B, 0x0152: 0x8C, 0x017D: 0x8E, 0x2018: 0x91, 0x2019: 0x92,
	0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97,
	0x02DC: 0x98, 0x2122: 0x99, 0x0161: 0x9A, 0x203A: 0x9B, 0x0153: 0x9C,
	0x017E: 0x9E, 0x0178: 0x9F
}


static func export_canvas_to_pdf(canvas: InkCanvas, output_path: String, options: Dictionary = {}) -> Dictionary:
	if canvas == null:
		return {"ok": false, "pages": 0, "bytes": 0, "error": "No canvas to export."}
	var gp := ProjectSettings.globalize_path(output_path)
	if gp.is_empty():
		return {"ok": false, "pages": 0, "bytes": 0, "error": "Empty output path."}

	var mode := str(options.get("mode", "auto"))
	var include_bg := bool(options.get("include_background", true))
	var margin_pt := clampf(float(options.get("margin", 28.0)), 0.0, 120.0)
	var force_light := bool(options.get("force_light_mode", true))

	var bounds := _compute_content_bounds(canvas)
	var pages := _build_page_specs(canvas, bounds, mode, margin_pt, options)
	if options.has("areas"):
		# Exactly these parts of the note
		pages.clear()
		for r: Rect2 in options["areas"]:
			pages.append({"world_rect": r, "page_w": r.size.x, "page_h": r.size.y, "scale": 1.0, "off_x": 0.0, "off_y": 0.0})
	var page_range_str := str(options.get("page_range", "")).strip_edges()
	if not page_range_str.is_empty():
		var wanted := _parse_page_range(page_range_str, pages.size())
		if not wanted.is_empty():
			var filtered: Array[Dictionary] = []
			for idx in wanted:
				if idx >= 0 and idx < pages.size():
					filtered.append(pages[idx])
			pages = filtered
	if pages.is_empty():
		return {"ok": false, "pages": 0, "bytes": 0, "error": "No pages generated."}

	var writer := _PDFWriter.new()
	var catalog_id := writer.reserve_obj()
	var pages_id := writer.reserve_obj()

	var f_reg_id := writer.add_dict_obj("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>")
	var f_bold_id := writer.add_dict_obj("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>")
	var f_ital_id := writer.add_dict_obj("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Oblique /Encoding /WinAnsiEncoding >>")
	var f_bi_id := writer.add_dict_obj("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-BoldOblique /Encoding /WinAnsiEncoding >>")
	var fonts_dict_str := "<< /F1 %d 0 R /F2 %d 0 R /F3 %d 0 R /F4 %d 0 R >>" % [f_reg_id, f_bold_id, f_ital_id, f_bi_id]

	# Shared caches across pages
	var grain_pics := {}                   # paper grain: see _grain_pattern()
	var image_xobj_cache: Dictionary = {}  # NoteImage -> {"name": String, "id": int}
	var img_counter := 0
	var gs_cache: Dictionary = {}          # key -> {"name": String, "id": int}
	var gs_counter := 0
	var hl_form_counter := 0
	# Handwriting that was read is written unseen over its ink, so that it can be searched and copied. Not for SVG.
	var ink_text: RefCounted = null
	if not canvas.ink_words.is_empty() and not options.has("into"):
		ink_text = InkText.new(canvas)
	var painted := {}                      # Stroke -> {"name", "id", "area", "glaze"}, or empty if it is part of another picture

	var page_ids: Array[int] = []
	# Called every now and then with how far it is (0..1); returning false stops the export.
	var tick: Callable = options.get("tick", Callable())
	var last_tick := Time.get_ticks_msec()
	const STOPPED := {"ok": false, "pages": 0, "bytes": 0, "error": "cancelled"}

	for page_no in pages.size():
		var page_spec: Dictionary = pages[page_no]
		if tick.is_valid():
			if not await tick.call(float(page_no) / pages.size()):
				return STOPPED
			last_tick = Time.get_ticks_msec()
		var world_rect: Rect2 = page_spec["world_rect"]
		var page_w: float = float(page_spec["page_w"])
		var page_h: float = float(page_spec["page_h"])
		var scale: float = float(page_spec["scale"])
		var off_x: float = float(page_spec["off_x"])
		var off_y: float = float(page_spec["off_y"])

		var page_xobjs: Array[String] = []
		var page_gs: Array[String] = []
		var seen_xobj: Dictionary = {}
		var seen_gs: Dictionary = {}
		var grain := {"writer": writer, "pics": grain_pics, "names": {}, "res": [] as Array[String]}

		var form_res := -1
		var form_xobjs: Array[String] = []
		var form_gs: Array[String] = []
		var parts := PackedStringArray()
		parts.append("q\n0 0 %.3f %.3f re W n\n" % [page_w, page_h])

		# Transform DrawVec world (Y-down) into PDF page space (Y-up)
		var m_e := off_x - world_rect.position.x * scale
		var m_f := page_h - off_y + world_rect.position.y * scale
		parts.append("%.5f 0 0 %.5f %.3f %.3f cm\n" % [scale, -scale, m_e, m_f])

		grain["at"] = [scale, m_e, m_f]

		if include_bg:
			_emit_background(parts, canvas, world_rect, scale, force_light)
			if canvas.margins.any():
				_emit_margins(parts, canvas, world_rect, scale)

		# Brushes that are worked out by the graphics card become pictures.
		var to_paint := {}
		var inks: Array = []
		for item in canvas.draw_order:
			if not canvas.is_item_visible(item):
				continue
			if item is Stroke and not item.is_highlighter and item.bounds.intersects(world_rect):
				inks.append(item)
				if not painted.has(item) and item.is_rich():
					item.ensure_tris()
					if PaintPictures.is_painted(item):
						to_paint[item] = true
			elif item is NoteText and item.get_bounds().intersects(world_rect):
				inks.append(item)
		if not to_paint.is_empty():
			var sets: Array = []
			for ly: Dictionary in canvas.layers:
				var mine := inks if canvas.layers.size() == 1 else inks.filter(func(it: Object) -> bool: return canvas.item_layer_id(it) == ly["id"])
				sets.append_array(PaintPictures.groups(mine, func(s: Stroke) -> bool: return to_paint.has(s)))
			await PaintPictures.take(canvas, sets, Tuning.pdf_paint, func(strokes: Array, area: Rect2, rgb: Image, alpha: Image) -> void:
				# The whole group is drawn where its last stroke belongs.
				for s: Stroke in strokes:
					painted[s] = {}
				painted[strokes[-1]] = {"name": "/Pt%d" % painted.size(), "id": _add_paint_picture(writer, rgb, alpha), "area": area, "glaze": alpha == null}
			)

		if canvas._uses_multi_layer_render():
			# Imported PDF pages sit below all drawing layers.
			for item in canvas.draw_order:
				if item is NoteImage and (item as NoteImage).is_pdf_document_page():
					var pdf_item: NoteImage = item
					if not pdf_item.get_bounds().intersects(world_rect):
						continue
					var pxinfo: Dictionary
					if image_xobj_cache.has(pdf_item):
						pxinfo = image_xobj_cache[pdf_item]
					else:
						img_counter += 1
						var pxid := _build_image_xobj(writer, pdf_item, canvas)
						if pxid == -1:
							continue
						pxinfo = {"name": "/Im%d" % img_counter, "id": pxid}
						image_xobj_cache[pdf_item] = pxinfo
					var pxname: String = pxinfo["name"]
					if not seen_xobj.has(pxname):
						seen_xobj[pxname] = true
						page_xobjs.append("%s %d 0 R" % [pxname, int(pxinfo["id"])])
					_emit_image_draw(parts, pdf_item, pxname)

			const PDF_BM := ["/Normal", "/Multiply", "/Screen", "/Screen", "/Overlay", "/Darken", "/Lighten",
				"/SoftLight", "/HardLight", "/ColorDodge", "/ColorBurn", "/Difference", "/Hue", "/Saturation", "/Color", "/Luminosity"]
			var by_layer := {}
			for item in canvas.draw_order:
				if not (item is NoteImage and (item as NoteImage).is_pdf_document_page()):
					var of_item := canvas.item_layer_id(item)
					if not by_layer.has(of_item):
						by_layer[of_item] = []
					by_layer[of_item].append(item)
			var page_parts := parts
			var base_form := -1
			for li in canvas.layers.size():
				var ly_d: Dictionary = canvas.layers[li]
				var lid := str(ly_d["id"])
				var clips: bool = li > 0 and bool(ly_d["clip_below"])
				if not clips:
					base_form = -1
				var lop := clampf(float(ly_d["opacity"]), 0.0, 1.0)
				if not canvas.is_layer_visible(lid) or lop <= 0.002 or (clips and base_form < 0):
					continue
				var lbm_idx := clampi(int(ly_d["blend_mode"]), 0, PDF_BM.size() - 1)
				var is_base: bool = li + 1 < canvas.layers.size() and bool(canvas.layers[li + 1]["clip_below"])
				# Anything special about a layer counts for it as a whole, so it becomes a form first.
				var whole := lop < 0.999 or lbm_idx != 0 or clips or is_base
				parts = PackedStringArray() if whole else page_parts
				var in_order: Array = []
				for p: int in [LayerStack.BG, LayerStack.PICS, LayerStack.MID, LayerStack.INK, LayerStack.TOP]:
					in_order.append_array((by_layer.get(lid, []) as Array).filter(func(it: Object) -> bool: return LayerStack.pass_of(it) == p))
				for item in in_order:
					if item is NoteImage:
						var li_img: NoteImage = item
						if not li_img.get_bounds().intersects(world_rect):
							continue
						var lxinfo: Dictionary
						if image_xobj_cache.has(li_img):
							lxinfo = image_xobj_cache[li_img]
						else:
							img_counter += 1
							var lxid := _build_image_xobj(writer, li_img, canvas)
							if lxid == -1:
								continue
							lxinfo = {"name": "/Im%d" % img_counter, "id": lxid}
							image_xobj_cache[li_img] = lxinfo
						var lxname: String = lxinfo["name"]
						if not seen_xobj.has(lxname):
							seen_xobj[lxname] = true
							page_xobjs.append("%s %d 0 R" % [lxname, int(lxinfo["id"])])
						_emit_image_draw(parts, li_img, lxname)
					elif item is Stroke:
						var ls: Stroke = item
						if not ls.bounds.intersects(world_rect):
							continue
						if ls.is_highlighter:
							hl_form_counter += 1
							var lfn := "/HL%d" % hl_form_counter
							var lfid := _build_highlighter_form_xobj(writer, ls)
							if lfid != -1:
								page_xobjs.append("%s %d 0 R" % [lfn, lfid])
								var hgs := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, ls.opacity, not whole, gs_counter)
								gs_counter = int(hgs["next_counter"])
								parts.append("q %s gs %s Do Q\n" % [hgs["name"], lfn])
						else:
							var lftris := ls.ensure_fill_tris()
							if not lftris.is_empty():
								var lfgs := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, ls.fill_alpha, false, gs_counter)
								gs_counter = int(lfgs["next_counter"])
								parts.append("q %s gs %.3f %.3f %.3f rg\n" % [lfgs["name"], ls.color.r, ls.color.g, ls.color.b])
								_emit_tris(parts, lftris)
								parts.append("Q\n")
							if painted.has(ls) and painted[ls].is_empty():
								pass
							elif painted.has(ls):
								var lpic: Dictionary = painted[ls]
								page_xobjs.append("%s %d 0 R" % [lpic["name"], lpic["id"]])
								var lpgs := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, 1.0, lpic["glaze"], gs_counter)
								gs_counter = int(lpgs["next_counter"])
								var la: Rect2 = lpic["area"]
								parts.append("q %s gs %.4f 0 0 %.4f %.3f %.3f cm %s Do Q\n" % [lpgs["name"], la.size.x, -la.size.y, la.position.x, la.end.y, lpic["name"]])
							elif ls.is_rich():
								ls.ensure_tris()
								var lalphas := {}
								for step in range(1, 49):
									var lags := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, step / 48.0, false, gs_counter)
									gs_counter = int(lags["next_counter"])
									lalphas[step] = lags["name"]
								_emit_rich_stroke(parts, ls, lalphas, grain)
							else:
								_emit_solid_stroke(parts, ls)
					elif item is NoteText:
						var ltxt: NoteText = item
						if not ltxt.text.is_empty() and ltxt.get_bounds().intersects(world_rect):
							_emit_note_text(parts, ltxt)
				if not whole:
					page_parts = parts
					continue
				var form := "".join(parts).to_ascii_buffer().compress(FileAccess.COMPRESSION_DEFLATE)
				if form_res < 0:
					form_res = writer.reserve_obj()
				var form_id := writer.add_stream_obj("<< /Type /XObject /Subtype /Form /BBox [%.2f %.2f %.2f %.2f] /Group << /Type /Group /S /Transparency /I true >> /Resources %d 0 R /Filter /FlateDecode /Length %d >>" % [
					world_rect.position.x, world_rect.position.y, world_rect.end.x, world_rect.end.y, form_res, form.size()], form)
				form_xobjs.append("/Ly%d %d 0 R" % [li, form_id])
				if clips:
					var mask_id := writer.add_dict_obj("<< /Type /ExtGState /SMask << /Type /Mask /S /Alpha /G %d 0 R >> >>" % base_form)
					form_gs.append("/Lm%d %d 0 R" % [li, mask_id])
				else:
					base_form = form_id
				var ly_gs := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, lop, false, gs_counter, PDF_BM[lbm_idx])
				gs_counter = int(ly_gs["next_counter"])
				page_parts.append("q %s%s gs /Ly%d Do Q\n" % ["/Lm%d gs " % li if clips else "", ly_gs["name"], li])
			parts = page_parts
		else:
			# 1. Background highlighters (hl_layer < 0)
			for item in canvas.draw_order:
				if item is Stroke:
					var s: Stroke = item
					if s.is_highlighter and s.hl_layer < 0 and s.bounds.intersects(world_rect):
						hl_form_counter += 1
						var form_name := "/HL%d" % hl_form_counter
						var form_id := _build_highlighter_form_xobj(writer, s)
						if form_id != -1:
							page_xobjs.append("%s %d 0 R" % [form_name, form_id])
							var gs_info := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, s.opacity, false, gs_counter)
							gs_counter = int(gs_info["next_counter"])
							parts.append("q %s gs %s Do Q\n" % [gs_info["name"], form_name])

			# 2. Images & imported PDF pages
			for item in canvas.draw_order:
				if item is NoteImage:
					var img_item: NoteImage = item
					if not img_item.get_bounds().intersects(world_rect):
						continue
					var xinfo: Dictionary
					if image_xobj_cache.has(img_item):
						xinfo = image_xobj_cache[img_item]
					else:
						img_counter += 1
						var xid := _build_image_xobj(writer, img_item, canvas)
						if xid == -1:
							continue
						xinfo = {"name": "/Im%d" % img_counter, "id": xid}
						image_xobj_cache[img_item] = xinfo
					var xname: String = xinfo["name"]
					if not seen_xobj.has(xname):
						seen_xobj[xname] = true
						page_xobjs.append("%s %d 0 R" % [xname, int(xinfo["id"])])
					_emit_image_draw(parts, img_item, xname)

			# 3. Middle highlighters (hl_layer == 0, Mixbox pigment mixing + Multiply blend)
			var hl_res := _emit_middle_highlighters_mixbox(
				writer, canvas, world_rect, parts, page_xobjs,
				gs_cache, seen_gs, page_gs, hl_form_counter, img_counter, gs_counter
			)
			hl_form_counter = int(hl_res["hl_counter"])
			img_counter = int(hl_res["img_counter"])
			gs_counter = int(hl_res["gs_counter"])

			# 4. Regular ink strokes & vector rich text (in draw_order)
			var item_no := 0
			for item in canvas.draw_order:
				item_no += 1
				if tick.is_valid() and Time.get_ticks_msec() - last_tick > 60:
					if not await tick.call((page_no + float(item_no) / canvas.draw_order.size()) / pages.size()):
						return STOPPED
					last_tick = Time.get_ticks_msec()
				if item is Stroke:
					var s: Stroke = item
					if not s.is_highlighter and s.bounds.intersects(world_rect):
						var ftris := s.ensure_fill_tris()
						if not ftris.is_empty():
							var fgs := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, s.fill_alpha, false, gs_counter)
							gs_counter = int(fgs["next_counter"])
							parts.append("q %s gs %.3f %.3f %.3f rg\n" % [fgs["name"], s.color.r, s.color.g, s.color.b])
							_emit_tris(parts, ftris)
							parts.append("Q\n")
						if painted.has(s) and painted[s].is_empty():
							pass
						elif painted.has(s):
							var pic: Dictionary = painted[s]
							page_xobjs.append("%s %d 0 R" % [pic["name"], pic["id"]])
							var pgs := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, 1.0, pic["glaze"], gs_counter)
							gs_counter = int(pgs["next_counter"])
							var a: Rect2 = pic["area"]
							parts.append("q %s gs %.4f 0 0 %.4f %.3f %.3f cm %s Do Q\n" % [pgs["name"], a.size.x, -a.size.y, a.position.x, a.end.y, pic["name"]])
						elif s.is_rich():
							s.ensure_tris()
							var alphas := {}
							for step in range(1, 49):
								alphas[step] = ""
							for step: int in alphas:
								var ags := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, step / 48.0, false, gs_counter)
								gs_counter = int(ags["next_counter"])
								alphas[step] = ags["name"]
							_emit_rich_stroke(parts, s, alphas, grain)
						else:
							_emit_solid_stroke(parts, s)
				elif item is NoteText:
					var txt: NoteText = item
					if not txt.text.is_empty() and txt.get_bounds().intersects(world_rect):
						_emit_note_text(parts, txt)

			# 5. Top highlighters (hl_layer > 0)
			for item in canvas.draw_order:
				if item is Stroke:
					var s: Stroke = item
					if s.is_highlighter and s.hl_layer > 0 and s.bounds.intersects(world_rect):
						hl_form_counter += 1
						var form_name := "/HL%d" % hl_form_counter
						var form_id := _build_highlighter_form_xobj(writer, s)
						if form_id != -1:
							page_xobjs.append("%s %d 0 R" % [form_name, form_id])
							var gs_info := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, s.opacity, false, gs_counter)
							gs_counter = int(gs_info["next_counter"])
							parts.append("q %s gs %s Do Q\n" % [gs_info["name"], form_name])

		var ink_font: bool = ink_text != null and ink_text.emit(parts, world_rect)
		if ink_font and ink_text.font_id == 0:
			ink_text.font_id = writer.reserve_obj()
		parts.append("Q\n")
		var raw_stream := "".join(parts).to_ascii_buffer()
		var comp_stream := raw_stream.compress(FileAccess.COMPRESSION_DEFLATE)
		var content_id := writer.add_stream_obj("<< /Filter /FlateDecode /Length %d >>" % comp_stream.size(), comp_stream)

		var res_parts := PackedStringArray(["<< /Font ", fonts_dict_str.replace(">>", "/F5 %d 0 R >>" % ink_text.font_id) if ink_font else fonts_dict_str])
		if form_res >= 0:
			# The same for the layers, only without the layers themselves.
			var inner := res_parts.duplicate()
			inner.append(" /XObject << " + " ".join(page_xobjs) + " >> /ExtGState << " + " ".join(page_gs) + " >>")
			if not grain["res"].is_empty():
				inner.append(" /ColorSpace << /CSp [/Pattern /DeviceRGB] >> /Pattern << " + " ".join(grain["res"]) + " >>")
			inner.append(" >>")
			writer.set_obj_dict(form_res, "".join(inner))
			page_xobjs.append_array(form_xobjs)
			page_gs.append_array(form_gs)
		if not page_xobjs.is_empty():
			res_parts.append(" /XObject << " + " ".join(page_xobjs) + " >>")
		if not page_gs.is_empty():
			res_parts.append(" /ExtGState << " + " ".join(page_gs) + " >>")
		if not grain["res"].is_empty():
			res_parts.append(" /ColorSpace << /CSp [/Pattern /DeviceRGB] >> /Pattern << " + " ".join(grain["res"]) + " >>")
		res_parts.append(" >>")

		var page_dict := "<< /Type /Page /Parent %d 0 R /MediaBox [0 0 %.3f %.3f] /Resources %s /Contents %d 0 R >>" % [
			pages_id, page_w, page_h, "".join(res_parts), content_id
		]
		page_ids.append(writer.add_dict_obj(page_dict))

	if ink_text != null and ink_text.font_id > 0:
		ink_text.add_font(writer)

	var kids_strs := PackedStringArray()
	for pid in page_ids:
		kids_strs.append("%d 0 R" % pid)
	writer.set_obj_dict(pages_id, "<< /Type /Pages /Count %d /Kids [%s] >>" % [page_ids.size(), " ".join(kids_strs)])
	writer.set_obj_dict(catalog_id, "<< /Type /Catalog /Pages %d 0 R >>" % pages_id)

	if options.has("into"):
		# The pages are wanted as they are, to make something else of them.
		options["into"]["objs"] = writer._objs
		options["into"]["pages"] = page_ids
		return {"ok": true, "pages": page_ids.size(), "bytes": 0, "error": ""}
	var pdf_bytes := writer.finalize(catalog_id)
	var fa := FileAccess.open(gp, FileAccess.WRITE)
	if fa == null:
		return {"ok": false, "pages": 0, "bytes": 0, "error": "Failed to write file: %s" % gp}
	fa.store_buffer(pdf_bytes)
	fa.close()
	return {"ok": true, "pages": page_ids.size(), "bytes": pdf_bytes.size(), "error": ""}


static func _compute_content_bounds(canvas: InkCanvas) -> Rect2:
	var has := false
	var r := Rect2()
	for item in canvas.draw_order:
		if not canvas.is_item_visible(item):
			continue
		var ib := Rect2()
		if item is Stroke:
			var s: Stroke = item
			if s.bounds.size == Vector2.ZERO and s.points.is_empty():
				continue
			ib = s.bounds
		elif item is NoteImage:
			ib = (item as NoteImage).get_bounds()
		elif item is NoteText:
			var txt: NoteText = item
			if txt.text.is_empty():
				continue
			ib = txt.get_bounds()
		else:
			continue
		if not has:
			r = ib
			has = true
		else:
			r = r.merge(ib)
	if not has:
		return Rect2(Vector2.ZERO, Vector2(A4_W_PT, A4_H_PT))
	if r.size.x < 10.0:
		r = r.grow_individual(10.0, 0.0, 10.0, 0.0)
	if r.size.y < 10.0:
		r = r.grow_individual(0.0, 10.0, 0.0, 10.0)
	return r


static func _build_page_specs(canvas: InkCanvas, content_bounds: Rect2, mode: String, margin_pt: float, options: Dictionary = {}) -> Array[Dictionary]:
	var eff_mode := mode
	if eff_mode == "auto":
		eff_mode = "pdf_pages" if canvas.has_pdf_pages() else "fit"
	var side_pad := clampf(float(options.get("expanded_side_pad", margin_pt)), 0.0, 400.0)
	var const_width := bool(options.get("expanded_constant_width", false))

	var pages: Array[Dictionary] = []
	if eff_mode == "pdf_pages" or eff_mode == "pdf_pages_expanded":
		var pdf_imgs: Array[NoteImage] = []
		for img in canvas.images:
			if img.is_pdf_document_page():
				pdf_imgs.append(img)
		if not pdf_imgs.is_empty():
			pdf_imgs.sort_custom(func(a: NoteImage, b: NoteImage):
				if absf(a.rect.position.y - b.rect.position.y) > 40.0:
					return a.rect.position.y < b.rect.position.y
				return a.rect.position.x < b.rect.position.x
			)
			var item_boxes: Array[Rect2] = []
			var annotated_only := bool(options.get("annotated_only", false))
			if eff_mode == "pdf_pages_expanded" or annotated_only:
				for item in canvas.draw_order:
					if item is Stroke:
						var s: Stroke = item
						if s.bounds.size == Vector2.ZERO and s.points.is_empty():
							continue
						item_boxes.append(s.bounds)
					elif item is NoteImage:
						var ni: NoteImage = item
						if not ni.is_pdf_document_page():
							item_boxes.append(ni.get_bounds())
					elif item is NoteText:
						var nt: NoteText = item
						if not nt.text.is_empty():
							item_boxes.append(nt.get_bounds())

			var orig_pdf_rects: Array[Rect2] = []
			for p_img in pdf_imgs:
				var pr := p_img.rect
				var w_rect: Rect2 = canvas.margins.around(pr)
				if annotated_only:
					var has_ann := false
					for ib in item_boxes:
						if ib.intersects(w_rect.grow(6.0)):
							has_ann = true
							break
					if not has_ann:
						continue
				if eff_mode == "pdf_pages_expanded":
					var left_limit := -INF
					var right_limit := INF
					var pc_x := pr.get_center().x
					for other in pdf_imgs:
						if other == p_img:
							continue
						var opr := other.rect
						var ov_y := minf(pr.end.y, opr.end.y) - maxf(pr.position.y, opr.position.y)
						if ov_y > 0.3 * minf(pr.size.y, opr.size.y):
							var oc_x := opr.get_center().x
							if oc_x < pc_x:
								left_limit = maxf(left_limit, (opr.end.x + pr.position.x) * 0.5)
							elif oc_x > pc_x:
								right_limit = minf(right_limit, (pr.end.x + opr.position.x) * 0.5)

					var min_x := pr.position.x
					var max_x := pr.end.x
					var has_left := false
					var has_right := false
					for ib in item_boxes:
						if ib.end.y <= pr.position.y or ib.position.y >= pr.end.y:
							continue
						var ic_x := ib.get_center().x
						if ic_x < left_limit or ic_x > right_limit:
							continue
						if ib.position.x < min_x:
							min_x = maxf(left_limit, ib.position.x)
							has_left = true
						if ib.end.x > max_x:
							max_x = minf(right_limit, ib.end.x)
							has_right = true
					if has_left:
						min_x = maxf(left_limit, min_x - side_pad)
					if has_right:
						max_x = minf(right_limit, max_x + side_pad)
					w_rect = Rect2(min_x, pr.position.y, maxf(pr.size.x, max_x - min_x), pr.size.y)

				var pw := maxf(72.0, w_rect.size.x)
				var ph := maxf(72.0, w_rect.size.y)
				orig_pdf_rects.append(pr)
				pages.append({
					"world_rect": w_rect,
					"page_w": pw,
					"page_h": ph,
					"scale": 1.0,
					"off_x": 0.0,
					"off_y": 0.0
				})
			if eff_mode == "pdf_pages_expanded" and const_width and pages.size() > 1:
				var max_w := 0.0
				var max_left_ext := 0.0
				for i in range(pages.size()):
					var w_r: Rect2 = pages[i]["world_rect"]
					var orig_pr := orig_pdf_rects[i]
					max_w = maxf(max_w, w_r.size.x)
					max_left_ext = maxf(max_left_ext, orig_pr.position.x - w_r.position.x)
				for i in range(pages.size()):
					var w_r: Rect2 = pages[i]["world_rect"]
					if w_r.size.x < max_w:
						var extra := max_w - w_r.size.x
						var cur_l := orig_pdf_rects[i].position.x - w_r.position.x
						var extra_l := clampf(max_left_ext - cur_l, 0.0, extra)
						w_r.position.x -= extra_l
						w_r.size.x = max_w
						pages[i]["world_rect"] = w_r
						pages[i]["page_w"] = maxf(72.0, max_w)
			return pages
		eff_mode = "fit"

	if eff_mode == "a4":
		var avail_w := maxf(100.0, A4_W_PT - margin_pt * 2.0)
		var avail_h := maxf(100.0, A4_H_PT - margin_pt * 2.0)
		var world_slice_w := clampf(content_bounds.size.x, 400.0, 1200.0)
		var scale := avail_w / world_slice_w
		var world_slice_h := avail_h / scale
		var cols := maxi(1, ceili(content_bounds.size.x / world_slice_w - 0.001))
		var rows := maxi(1, ceili(content_bounds.size.y / world_slice_h - 0.001))
		for r_i in range(rows):
			for c_i in range(cols):
				var wx := content_bounds.position.x + float(c_i) * world_slice_w
				var wy := content_bounds.position.y + float(r_i) * world_slice_h
				pages.append({
					"world_rect": Rect2(wx, wy, world_slice_w, world_slice_h),
					"page_w": A4_W_PT,
					"page_h": A4_H_PT,
					"scale": scale,
					"off_x": margin_pt,
					"off_y": margin_pt
				})
		return pages

	# "fit": single exact-size vector page around all content
	var fit_w := maxf(72.0, content_bounds.size.x + margin_pt * 2.0)
	var fit_h := maxf(72.0, content_bounds.size.y + margin_pt * 2.0)
	pages.append({
		"world_rect": content_bounds.grow(margin_pt),
		"page_w": fit_w,
		"page_h": fit_h,
		"scale": 1.0,
		"off_x": 0.0,
		"off_y": 0.0
	})
	return pages


static func _parse_page_range(range_str: String, total_pages: int) -> Array[int]:
	var out: Array[int] = []
	var seen := {}
	for part in range_str.split(",", false):
		var tok := part.strip_edges()
		if tok.is_empty():
			continue
		if tok.contains("-"):
			var ab := tok.split("-", false)
			if ab.size() == 2 and ab[0].strip_edges().is_valid_int() and ab[1].strip_edges().is_valid_int():
				var a := clampi(int(ab[0].strip_edges()), 1, total_pages)
				var b := clampi(int(ab[1].strip_edges()), 1, total_pages)
				for p in range(mini(a, b), maxi(a, b) + 1):
					var idx := p - 1
					if not seen.has(idx):
						seen[idx] = true
						out.append(idx)
		elif tok.is_valid_int():
			var p := clampi(int(tok), 1, total_pages)
			var idx := p - 1
			if not seen.has(idx):
				seen[idx] = true
				out.append(idx)
	return out


static func _emit_background(parts: PackedStringArray, canvas: InkCanvas, view: Rect2, scale: float, force_light: bool = true) -> void:
	var pc := canvas.paper_color
	if force_light and pc.get_luminance() < 0.35:
		pc = Color(0.98, 0.97, 0.94)
	parts.append("%.3f %.3f %.3f rg %.3f %.3f %.3f %.3f re f\n" % [
		pc.r, pc.g, pc.b, view.position.x, view.position.y, view.size.x, view.size.y
	])
	var gc := canvas.grid_color
	if force_light and canvas.paper_color.get_luminance() < 0.35:
		gc = Color(0.62, 0.62, 0.66, 0.45)
	_emit_pattern(parts, view, scale, int(canvas.grid_type), canvas.grid_spacing, canvas.grid_line_scale, pc, gc)


# The margins around the pages, each with a pattern that starts at the corner of its page
static func _emit_margins(parts: PackedStringArray, canvas: InkCanvas, view: Rect2, scale: float) -> void:
	var m := canvas.margins
	var look := m.colors(false)
	for img in canvas.images:
		if not img.is_pdf_document_page() or not is_zero_approx(img.rotation) or not view.intersects(m.around(img.rect)):
			continue
		for r: Rect2 in m.parts(img.rect, 0.5):
			var s := r.intersection(view)
			if s.size.x <= 0.0 or s.size.y <= 0.0:
				continue
			parts.append("q %.2f %.2f %.2f %.2f re W n %.3f %.3f %.3f rg %.2f %.2f %.2f %.2f re f\n" % [s.position.x, s.position.y, s.size.x, s.size.y, look[0].r, look[0].g, look[0].b, s.position.x, s.position.y, s.size.x, s.size.y])
			parts.append("1 0 0 1 %.3f %.3f cm\n" % [img.rect.position.x, img.rect.position.y])
			_emit_pattern(parts, Rect2(s.position - img.rect.position, s.size), scale, m.kind(), m.gap_lines(), m.line_scale(), look[0], look[1])
			parts.append("Q\n")
		var p := img.rect
		var o := m.around(p)
		parts.append("%.3f %.3f %.3f RG 1 w\n" % [look[2].r, look[2].g, look[2].b])
		for e: Array in [[m.left, Vector2(p.position.x - 0.5, p.position.y), Vector2(p.position.x - 0.5, p.end.y)], [m.right, Vector2(p.end.x + 0.5, p.position.y), Vector2(p.end.x + 0.5, p.end.y)],
				[m.top, Vector2(o.position.x, p.position.y - 0.5), Vector2(o.end.x, p.position.y - 0.5)], [m.bottom, Vector2(o.position.x, p.end.y + 0.5), Vector2(o.end.x, p.end.y + 0.5)]]:
			if e[0] > 0.001:
				parts.append("%.2f %.2f m %.2f %.2f l S\n" % [e[1].x, e[1].y, e[2].x, e[2].y])


static func _emit_pattern(parts: PackedStringArray, view: Rect2, scale: float, kind: int, spacing: float, thick: float, pc: Color, gc: Color) -> void:
	if kind == InkCanvas.GridType.NONE:
		return
	var step := maxf(8.0, spacing)
	var special := kind > InkCanvas.GridType.GRID
	while (step * scale) < 8.0 and not special:
		step *= 2.0
	var blended := Color(
		lerpf(pc.r, gc.r, gc.a),
		lerpf(pc.g, gc.g, gc.a),
		lerpf(pc.b, gc.b, gc.a)
	)
	if special:
		for e: Array in InkCanvas.Papers.lines(kind, view, step):
			var g: PackedVector2Array = e[0]
			if g.is_empty():
				continue
			var wide := maxf(0.4, thick) * float(e[1])
			parts.append("q 1 J %.3f %.3f %.3f RG %.3f w\n" % [blended.r, blended.g, blended.b, wide])
			for i in range(0, g.size() - 1, 2):
				parts.append("%.2f %.2f m %.2f %.2f l\n" % [g[i].x, g[i].y, g[i + 1].x, g[i + 1].y])
				if i % 400 == 398:
					parts.append("S\n")
			parts.append("S Q\n")
		return
	var start_x := ceilf(view.position.x / step) * step
	var start_y := ceilf(view.position.y / step) * step
	var end_x := view.position.x + view.size.x
	var end_y := view.position.y + view.size.y

	if kind == InkCanvas.GridType.DOTS:
		var dr := clampf(1.8 * maxf(0.4, thick), 0.5, step * 0.25)
		parts.append("%.3f %.3f %.3f rg\n" % [blended.r, blended.g, blended.b])
		var y := start_y
		while y <= end_y:
			var x := start_x
			while x <= end_x:
				parts.append("%.2f %.2f %.2f %.2f re f\n" % [x - dr, y - dr, dr * 2.0, dr * 2.0])
				x += step
			y += step
	else:
		var lw := maxf(0.4, thick)
		parts.append("%.3f %.3f %.3f RG %.3f w\n" % [blended.r, blended.g, blended.b, lw])
		var y := start_y
		while y <= end_y:
			parts.append("%.2f %.2f m %.2f %.2f l S\n" % [view.position.x, y, end_x, y])
			y += step
		if kind == InkCanvas.GridType.GRID:
			var x := start_x
			while x <= end_x:
				parts.append("%.2f %.2f m %.2f %.2f l S\n" % [x, view.position.y, x, end_y])
				x += step


static func _get_stroke_tris(s: Stroke) -> PackedVector2Array:
	s.update_mesh()
	s.ensure_mesh()
	if not s.cached_tris.is_empty():
		return s.cached_tris
	if s.has_geometry():
		var arr := s.mesh.surface_get_arrays(0)
		if not arr.is_empty() and arr[Mesh.ARRAY_VERTEX] is PackedVector2Array:
			return arr[Mesh.ARRAY_VERTEX]
	return PackedVector2Array()


static func _emit_tris(parts: PackedStringArray, tris: PackedVector2Array) -> void:
	# One path for the whole stroke, all triangles turning the same way: filled one by one,
	# viewers show faint seams between them.
	var n := tris.size()
	if n < 3:
		return
	var i := 0
	while i + 2 < n:
		var p0 := tris[i]
		var p1 := tris[i + 1]
		var p2 := tris[i + 2]
		if (p1 - p0).cross(p2 - p0) < 0.0:
			parts.append("%.2f %.2f m %.2f %.2f l %.2f %.2f l h\n" % [p0.x, p0.y, p2.x, p2.y, p1.x, p1.y])
		else:
			parts.append("%.2f %.2f m %.2f %.2f l %.2f %.2f l h\n" % [p0.x, p0.y, p1.x, p1.y, p2.x, p2.y])
		i += 3
	parts.append("f\n")


static func _add_paint_picture(writer: _PDFWriter, rgb: Image, alpha: Image) -> int:
	var dict := "<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /%s /BitsPerComponent 8 /Filter /%s%s /Length %d >>"
	if alpha == null and rgb.get_width() * rgb.get_height() > 250000:
		var jpg := rgb.save_jpg_to_buffer(0.96)
		return writer.add_stream_obj(dict % [rgb.get_width(), rgb.get_height(), "DeviceRGB", "DCTDecode", "", jpg.size()], jpg)
	var c := rgb.get_data().compress(FileAccess.COMPRESSION_DEFLATE)
	if alpha == null:
		return writer.add_stream_obj(dict % [rgb.get_width(), rgb.get_height(), "DeviceRGB", "FlateDecode", "", c.size()], c)
	var a := alpha.get_data().compress(FileAccess.COMPRESSION_DEFLATE)
	var mask := writer.add_stream_obj(dict % [rgb.get_width(), rgb.get_height(), "DeviceGray", "FlateDecode", "", a.size()], a)
	return writer.add_stream_obj(dict % [rgb.get_width(), rgb.get_height(), "DeviceRGB", "FlateDecode", " /SMask %d 0 R" % mask, c.size()], c)


static func _emit_solid_stroke(parts: PackedStringArray, s: Stroke) -> void:
	var tris := _get_stroke_tris(s)
	if tris.is_empty():
		return
	parts.append("%.3f %.3f %.3f rg\n" % [s.color.r, s.color.g, s.color.b])
	_emit_tris(parts, tris)
	for e: Dictionary in s.cached_extra_color_tris:
		var ec: Color = e["color"]
		parts.append("%.3f %.3f %.3f rg\n" % [ec.r, ec.g, ec.b])
		_emit_tris(parts, e["tris"])


# Ink with a color and an opacity for every corner. PDFs only have even areas, so triangles that change
# are cut into smaller ones. names: opacity in steps of 1/48 -> graphics state.
static func _emit_rich_stroke(parts: PackedStringArray, s: Stroke, names: Dictionary, grain: Dictionary) -> void:
	if PaintPictures.is_painted(s):
		# There was no way to paint it. Better a plain line than none.
		if s.points.size() > 1:
			var c := s.far_color()
			parts.append("q %.3f %.3f %.3f RG 1 J 1 j %.2f w %.2f %.2f m\n" % [c.r, c.g, c.b, s.full_width() * 0.7, s.points[0].x, s.points[0].y])
			for i in range(1, s.points.size()):
				parts.append("%.2f %.2f l\n" % [s.points[i].x, s.points[i].y])
			parts.append("S Q\n")
		return
	var tris := s.cached_tris
	parts.append("%.3f %.3f %.3f rg\n" % [s.color.r, s.color.g, s.color.b])
	_emit_tris(parts, tris)
	for e: Dictionary in s.cached_extra_color_tris:
		if not e.has("cols"):
			var ec: Color = e["color"]
			parts.append("%.3f %.3f %.3f rg\n" % [ec.r, ec.g, ec.b])
			_emit_tris(parts, e["tris"])
			continue
		var t: PackedVector2Array = e["tris"]
		var c: PackedColorArray = e["cols"]
		var groups := {}
		var n := 0
		for i in range(0, t.size() - 2, 3):
			_cut_rich(groups, t[i], t[i + 1], t[i + 2], c[i], c[i + 1], c[i + 2], 5)
			n += 1
			# Not too many at once, or later ink would end up below earlier ink.
			if n >= 400:
				_emit_groups(parts, groups, names, e.get("grit", Vector2.ZERO), grain)
				groups = {}
				n = 0
		_emit_groups(parts, groups, names, e.get("grit", Vector2.ZERO), grain)


# How different two corners look. top: the most ink around, so that faint ink is judged as closely.
static func _change(a: Color, b: Color, top: float) -> float:
	return maxf(absf(a.a - b.a) / top, absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b))


static func _cut_rich(groups: Dictionary, a: Vector2, b: Vector2, d: Vector2, ca: Color, cb: Color, cd: Color, deep: int) -> void:
	if ca.a <= 0.004 and cb.a <= 0.004 and cd.a <= 0.004:
		return
	# The side along which the ink changes most is cut in half.
	var top := maxf(0.05, maxf(ca.a, maxf(cb.a, cd.a)))
	var x := _change(ca, cb, top) if a.distance_squared_to(b) > 2.5 else 0.0
	var y := _change(cb, cd, top) if b.distance_squared_to(d) > 2.5 else 0.0
	var z := _change(cd, ca, top) if d.distance_squared_to(a) > 2.5 else 0.0
	var off := maxf(x, maxf(y, z))
	if off > 0.2 and deep > 0:
		if off == x:
			_cut_rich(groups, a, (a + b) * 0.5, d, ca, (ca + cb) * 0.5, cd, deep - 1)
			_cut_rich(groups, (a + b) * 0.5, b, d, (ca + cb) * 0.5, cb, cd, deep - 1)
		elif off == y:
			_cut_rich(groups, a, b, (b + d) * 0.5, ca, cb, (cb + cd) * 0.5, deep - 1)
			_cut_rich(groups, a, (b + d) * 0.5, d, ca, (cb + cd) * 0.5, cd, deep - 1)
		else:
			_cut_rich(groups, a, b, (d + a) * 0.5, ca, cb, (cd + ca) * 0.5, deep - 1)
			_cut_rich(groups, (d + a) * 0.5, b, d, (cd + ca) * 0.5, cb, cd, deep - 1)
		return
	var m := (ca + cb + cd) / 3.0
	var k := Vector4i(roundi(m.r * 40.0), roundi(m.g * 40.0), roundi(m.b * 40.0), roundi(m.a * 48.0))
	if ca == cb and cb == cd:
		k = Vector4i(roundi(m.r * 255.0) + 1000, roundi(m.g * 255.0), roundi(m.b * 255.0), roundi(m.a * 48.0))
	if k.w == 0:
		return
	if not groups.has(k):
		groups[k] = PackedVector2Array()
	var g: PackedVector2Array = groups[k]
	g.append(a)
	g.append(b)
	g.append(d)


static func _emit_groups(parts: PackedStringArray, groups: Dictionary, names: Dictionary, grit := Vector2.ZERO, grain := {}) -> void:
	for k: Vector4i in groups:
		if grit != Vector2.ZERO:
			_emit_grainy(parts, groups[k], k, names, Stroke.PaperGrain.unpack(grit), grain)
			continue
		var full: float = 255.0 if k.x >= 1000 else 40.0
		parts.append("q %s gs %.3f %.3f %.3f rg\n" % [names.get(k.w, _nearest(names, k.w)), (k.x - (1000 if k.x >= 1000 else 0)) / full, k.y / full, k.z / full])
		_emit_tris(parts, groups[k])
		parts.append("Q\n")


# Ink on rough paper. Like the shader does it, only in steps: areas are filled with a stencil of the
# places the ink reaches, which stays where the paper is.
static func _emit_grainy(parts: PackedStringArray, tris: PackedVector2Array, k: Vector4i, names: Dictionary, paper: Array, grain: Dictionary) -> void:
	var full := 255.0 if k.x >= 1000 else 40.0
	var rgb := "%.3f %.3f %.3f" % [(k.x - (1000 if k.x >= 1000 else 0)) / full, k.y / full, k.z / full]
	var ink := k.w / 48.0
	var tooth: float = paper[1]
	var settle: float = paper[2]
	var flat := ink * (1.0 - tooth) * (1.0 - 0.55 * settle)
	if flat > 0.02:
		parts.append("q %s gs %s rg\n" % [_nearest(names, maxi(1, roundi(flat * 48.0))), rgb])
		_emit_tris(parts, tris)
		parts.append("Q\n")
	if tooth > 0.02:
		var level := clampi(roundi((1.0 - ink * (1.0 - 0.3 * tooth)) * 20.0), 1, 19)
		parts.append("q %s gs /CSp cs %s %s scn\n" % [_nearest(names, maxi(1, roundi(tooth * (0.5 + 0.5 * ink) * 48.0))), rgb, _grain_pattern(grain, paper[0], paper[3], level, false)])
		_emit_tris(parts, tris)
		parts.append("Q\n")
	if settle > 0.02:
		for level: int in [6, 12]:
			parts.append("q %s gs /CSp cs %s %s scn\n" % [_nearest(names, maxi(1, roundi(ink * (1.0 - tooth) * settle * 0.6 * 48.0))), rgb, _grain_pattern(grain, paper[0], paper[3], level, true)])
			_emit_tris(parts, tris)
			parts.append("Q\n")


# A stencil of the paper as a fill for this page. level: how high the paper has to be, in twentieths;
# with pits: how low.
static func _grain_pattern(grain: Dictionary, kind: int, size: float, level: int, pits: bool) -> String:
	var key := "%d %.3f %d %s" % [kind, size, level, pits]
	if grain["names"].has(key):
		return grain["names"][key]
	var writer: _PDFWriter = grain["writer"]
	var pic := "%d %d %s" % [kind, level, pits]
	if not grain["pics"].has(pic):
		var side: int = Stroke.PaperGrain.SIDE
		var own: Image = Stroke.PaperGrain.Own.picture(Stroke.PaperGrain.Own.id_of("paper", kind)) if kind > 7 else null
		var data := own.get_data() if own != null else Stroke.PaperGrain.picture(kind > 3 and kind < 8).get_data()
		var every := 1 if own != null else 4
		var bits := PackedByteArray()
		bits.resize(side * side / 8)
		var line := level * 255 / 20
		var i := kind % 4 if own == null else 0
		for b in bits.size():
			var x := 0
			for n in 8:
				# A zero is painted.
				x = x << 1 | int((data[i] < line) != pits)
				i += every
			bits[b] = x
		var packed := bits.compress(FileAccess.COMPRESSION_DEFLATE)
		grain["pics"][pic] = writer.add_stream_obj("<< /Type /XObject /Subtype /Image /Width %d /Height %d /ImageMask true /BitsPerComponent 1 /Interpolate true /Filter /FlateDecode /Length %d >>" % [side, side, packed.size()], packed)
	var at: Array = grain["at"]
	var s: float = at[0] * Stroke.PaperGrain.SPAN * size
	var body := "1 0 0 -1 0 1 cm /G Do".to_ascii_buffer()
	var id := writer.add_stream_obj("<< /Type /Pattern /PatternType 1 /PaintType 2 /TilingType 1 /BBox [0 0 1 1] /XStep 1 /YStep 1 /Matrix [%.4f 0 0 %.4f %.3f %.3f] /Resources << /XObject << /G %d 0 R >> >> /Length %d >>" % [s, -s, at[1], at[2], grain["pics"][pic], body.size()], body)
	var name := "/Pg%d" % (grain["names"].size() + 1)
	grain["names"][key] = name
	grain["res"].append("%s %d 0 R" % [name, id])
	return name


static func _nearest(names: Dictionary, w: int) -> String:
	var best := ""
	var far := 99
	for k: int in names:
		if k > 0 and absi(k - w) < far:
			far = absi(k - w)
			best = names[k]
	return best


static func _emit_middle_highlighters_mixbox(
	writer: _PDFWriter,
	canvas: InkCanvas,
	world_rect: Rect2,
	parts: PackedStringArray,
	page_xobjs: Array[String],
	gs_cache: Dictionary,
	seen_gs: Dictionary,
	page_gs: Array[String],
	hl_counter: int,
	img_counter: int,
	gs_counter: int
) -> Dictionary:
	var hl_strokes: Array[Stroke] = []
	for item in canvas.draw_order:
		if item is Stroke:
			var s: Stroke = item
			if s.is_highlighter and s.hl_layer == 0 and s.bounds.intersects(world_rect):
				hl_strokes.append(s)

	if hl_strokes.is_empty():
		return {"hl_counter": hl_counter, "img_counter": img_counter, "gs_counter": gs_counter}

	var n := hl_strokes.size()
	var visited: Array[bool] = []
	visited.resize(n)
	visited.fill(false)

	var lut: Image = _get_mixbox_lut()

	for i in range(n):
		if visited[i]:
			continue
		# BFS connected component of overlapping strokes
		var comp_indices: Array[int] = []
		var queue: Array[int] = [i]
		visited[i] = true
		while not queue.is_empty():
			var cur: int = queue.pop_front()
			comp_indices.append(cur)
			var cur_b := hl_strokes[cur].bounds.grow(1.0)
			for j in range(n):
				if not visited[j] and cur_b.intersects(hl_strokes[j].bounds):
					visited[j] = true
					queue.append(j)
		comp_indices.sort()

		if comp_indices.size() == 1 or lut == null:
			# Single isolated highlighter -> crisp vector Form XObject (matches Mixbox mathematically)
			for ci in comp_indices:
				var s := hl_strokes[ci]
				hl_counter += 1
				var form_name := "/HL%d" % hl_counter
				var form_id := _build_highlighter_form_xobj(writer, s)
				if form_id != -1:
					page_xobjs.append("%s %d 0 R" % [form_name, form_id])
					var gs_info := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, s.opacity, true, gs_counter)
					gs_counter = int(gs_info["next_counter"])
					parts.append("q %s gs %s Do Q\n" % [gs_info["name"], form_name])
			continue

		# Overlapping cluster -> composite exact Kubelka-Munk Mixbox pigment mixing to lossless RGB8 Image XObject
		var cluster_strokes: Array[Stroke] = []
		for ci in comp_indices:
			cluster_strokes.append(hl_strokes[ci])
		var xobj_res := _build_mixbox_cluster_image_xobj(writer, cluster_strokes, world_rect, lut)
		var xid := int(xobj_res.get("id", -1))
		if xid == -1:
			continue
		var cb: Rect2 = xobj_res["rect"]
		img_counter += 1
		var xname := "/Im%d" % img_counter
		page_xobjs.append("%s %d 0 R" % [xname, xid])
		var gs_info := _get_or_create_gs(writer, gs_cache, seen_gs, page_gs, 1.0, true, gs_counter)
		gs_counter = int(gs_info["next_counter"])
		parts.append("q %s gs %.4f 0 0 %.4f %.3f %.3f cm %s Do Q\n" % [
			gs_info["name"], cb.size.x, -cb.size.y, cb.position.x, cb.position.y + cb.size.y, xname
		])

	return {"hl_counter": hl_counter, "img_counter": img_counter, "gs_counter": gs_counter}


static func _get_mixbox_lut() -> Image:
	if _mixbox_lut_checked:
		return _mixbox_lut_img
	_mixbox_lut_checked = true
	var gp := ProjectSettings.globalize_path("res://addons/mixbox/mixbox_lut.png")
	var img: Image = null
	if FileAccess.file_exists(gp):
		img = Image.load_from_file(gp)
	if img == null or img.is_empty():
		var tex := ResourceLoader.load("res://addons/mixbox/mixbox_lut.png")
		if tex is Texture2D:
			img = (tex as Texture2D).get_image()
	if img != null and not img.is_empty():
		if img.is_compressed():
			img.decompress()
		if img.get_format() != Image.FORMAT_RGB8 and img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGB8)
		_mixbox_lut_img = img
	return _mixbox_lut_img


static func _mixbox_eval_polynomial(c: Vector3) -> Vector3:
	var c0 := c.x
	var c1 := c.y
	var c2 := c.z
	var c3 := 1.0 - (c0 + c1 + c2)

	var c00 := c0 * c0
	var c11 := c1 * c1
	var c22 := c2 * c2
	var c01 := c0 * c1
	var c02 := c0 * c2
	var c12 := c1 * c2
	var c33 := c3 * c3

	return (
		(c0 * c00) * Vector3(+0.07717053, +0.02826978, +0.24832992) +
		(c1 * c11) * Vector3(+0.95912302, +0.80256528, +0.03561839) +
		(c2 * c22) * Vector3(+0.74683774, +0.04868586, +0.00000000) +
		(c3 * c33) * Vector3(+0.99518138, +0.99978149, +0.99704802) +
		(c00 * c1) * Vector3(+0.04819146, +0.83363781, +0.32515377) +
		(c01 * c1) * Vector3(-0.68146950, +1.46107803, +1.06980936) +
		(c00 * c2) * Vector3(+0.27058419, -0.15324870, +1.98735057) +
		(c02 * c2) * Vector3(+0.80478189, +0.67093710, +0.18424500) +
		(c00 * c3) * Vector3(-0.35031003, +1.37855826, +3.68865000) +
		(c0 * c33) * Vector3(+1.05128046, +1.97815239, +2.82989073) +
		(c11 * c2) * Vector3(+3.21607125, +0.81270228, +1.03384539) +
		(c1 * c22) * Vector3(+2.78893374, +0.41565549, -0.04487295) +
		(c11 * c3) * Vector3(+3.02162577, +2.55374103, +0.32766114) +
		(c1 * c33) * Vector3(+2.95124691, +2.81201112, +1.17578442) +
		(c22 * c3) * Vector3(+2.82677043, +0.79933038, +1.81715262) +
		(c2 * c33) * Vector3(+2.99691099, +1.22593053, +1.80653661) +
		(c01 * c2) * Vector3(+1.87394106, +2.05027182, -0.29835996) +
		(c01 * c3) * Vector3(+2.56609566, +7.03428198, +0.62575374) +
		(c02 * c3) * Vector3(+4.08329484, -1.40408358, +2.14995522) +
		(c12 * c3) * Vector3(+6.00078678, +2.55552042, +1.90739502)
	)


static func _mixbox_sample_slice(lut: Image, iz: int, x: float, y: float) -> Vector3:
	var bx := (iz % 8) * 64
	var by := int(iz / 8) * 64
	var ix := clampi(int(floor(x)), 0, 63)
	var iy := clampi(int(floor(y)), 0, 63)
	var ix1 := mini(ix + 1, 63)
	var iy1 := mini(iy + 1, 63)
	var fx := clampf(x - float(ix), 0.0, 1.0)
	var fy := clampf(y - float(iy), 0.0, 1.0)

	var p00 := lut.get_pixel(bx + ix, by + iy)
	var p10 := lut.get_pixel(bx + ix1, by + iy)
	var p01 := lut.get_pixel(bx + ix, by + iy1)
	var p11 := lut.get_pixel(bx + ix1, by + iy1)

	var v00 := Vector3(p00.r, p00.g, p00.b)
	var v10 := Vector3(p10.r, p10.g, p10.b)
	var v01 := Vector3(p01.r, p01.g, p01.b)
	var v11 := Vector3(p11.r, p11.g, p11.b)

	var r0 := v00.lerp(v10, fx)
	var r1 := v01.lerp(v11, fx)
	return r0.lerp(r1, fy)


static func _mixbox_rgb_to_latent(rgb: Vector3, lut: Image) -> Dictionary:
	var crgb := Vector3(clampf(rgb.x, 0.0, 1.0), clampf(rgb.y, 0.0, 1.0), clampf(rgb.z, 0.0, 1.0))
	var x := crgb.x * 63.0
	var y := crgb.y * 63.0
	var z := crgb.z * 63.0
	var iz := clampi(int(floor(z)), 0, 63)
	var iz1 := mini(iz + 1, 63)
	var fz := z - float(iz)

	var c0 := _mixbox_sample_slice(lut, iz, x, y)
	var c1 := _mixbox_sample_slice(lut, iz1, x, y)
	var c := c0.lerp(c1, fz)
	return {"c": c, "r": crgb - _mixbox_eval_polynomial(c), "rgb": crgb}


static func _mixbox_latent_to_rgb(c: Vector3, r: Vector3) -> Vector3:
	var v := _mixbox_eval_polynomial(c) + r
	return Vector3(clampf(v.x, 0.0, 1.0), clampf(v.y, 0.0, 1.0), clampf(v.z, 0.0, 1.0))


static func _build_mixbox_cluster_image_xobj(
	writer: _PDFWriter,
	cluster_strokes: Array[Stroke],
	world_rect: Rect2,
	lut: Image
) -> Dictionary:
	var cb := cluster_strokes[0].bounds
	for idx in range(1, cluster_strokes.size()):
		cb = cb.merge(cluster_strokes[idx].bounds)
	cb = cb.grow(2.0).intersection(world_rect)
	if cb.size.x <= 0.1 or cb.size.y <= 0.1:
		return {"id": -1}

	var max_dim := maxf(cb.size.x, cb.size.y)
	var pps := clampf(1600.0 / max_dim, 0.5, 2.5)
	var rw := maxi(2, int(ceil(cb.size.x * pps)))
	var rh := maxi(2, int(ceil(cb.size.y * pps)))
	var sx := float(rw) / cb.size.x
	var sy := float(rh) / cb.size.y

	# Group strokes by quantized RGB color matching ink_canvas Mixbox slots
	var color_groups: Array[Dictionary] = []
	var key_to_group: Dictionary = {}
	for s in cluster_strokes:
		var ck := "%d_%d_%d" % [
			clampi(roundi(s.color.r * 255.0), 0, 255),
			clampi(roundi(s.color.g * 255.0), 0, 255),
			clampi(roundi(s.color.b * 255.0), 0, 255)
		]
		var g_idx := -1
		if key_to_group.has(ck):
			g_idx = int(key_to_group[ck])
		else:
			g_idx = color_groups.size()
			key_to_group[ck] = g_idx
			var mask := PackedByteArray()
			mask.resize(rw * rh)
			mask.fill(0)
			var latent := _mixbox_rgb_to_latent(Vector3(s.color.r, s.color.g, s.color.b), lut)
			color_groups.append({
				"mask": mask,
				"c": latent["c"],
				"r": latent["r"],
				"rgb": latent["rgb"]
			})

		var tris := _get_stroke_tris(s)
		if tris.is_empty():
			continue
		var op_byte := clampi(roundi(s.opacity * 255.0), 1, 255)
		var g_mask: PackedByteArray = color_groups[g_idx]["mask"]
		_rasterize_tris_to_mask(g_mask, rw, rh, tris, cb.position, sx, sy, op_byte)
		color_groups[g_idx]["mask"] = g_mask

	var px_count := rw * rh
	var rgb_bytes := PackedByteArray()
	rgb_bytes.resize(px_count * 3)
	rgb_bytes.fill(255)

	var g_count := color_groups.size()
	var masks: Array[PackedByteArray] = []
	var cs_arr: Array[Vector3] = []
	var rs_arr: Array[Vector3] = []
	var rgbs_arr: Array[Vector3] = []
	for g in color_groups:
		masks.append(g["mask"])
		cs_arr.append(g["c"])
		rs_arr.append(g["r"])
		rgbs_arr.append(g["rgb"])

	var combo_cache: Dictionary = {}
	for pi in range(px_count):
		var active_count := 0
		var active_idx := 0
		var active_wb := 0
		var key_str := ""
		for gi in range(g_count):
			var wb := masks[gi][pi]
			if wb > 0:
				active_count += 1
				active_idx = gi
				active_wb = wb
				if active_count > 1:
					key_str += "|%d:%d" % [gi, wb]
				else:
					key_str = "%d:%d" % [gi, wb]
		if active_count == 0:
			continue

		var out_bytes: PackedByteArray
		if combo_cache.has(key_str):
			out_bytes = combo_cache[key_str]
		else:
			var mixed_rgb := Vector3.ONE
			if active_count == 1:
				var w := float(active_wb) / 255.0
				mixed_rgb = Vector3.ONE.lerp(rgbs_arr[active_idx], w)
			else:
				var c_sum := Vector3.ZERO
				var r_sum := Vector3.ZERO
				var total_w := 0.0
				var max_op := 0.0
				for gi in range(g_count):
					var wb := masks[gi][pi]
					if wb > 0:
						var w := float(wb) / 255.0
						c_sum += w * cs_arr[gi]
						r_sum += w * rs_arr[gi]
						total_w += w
						if w > max_op:
							max_op = w
				var pigment := _mixbox_latent_to_rgb(c_sum / total_w, r_sum / total_w)
				mixed_rgb = Vector3.ONE.lerp(pigment, max_op)

			out_bytes = PackedByteArray([
				clampi(roundi(mixed_rgb.x * 255.0), 0, 255),
				clampi(roundi(mixed_rgb.y * 255.0), 0, 255),
				clampi(roundi(mixed_rgb.z * 255.0), 0, 255)
			])
			combo_cache[key_str] = out_bytes

		var bo := pi * 3
		rgb_bytes[bo] = out_bytes[0]
		rgb_bytes[bo + 1] = out_bytes[1]
		rgb_bytes[bo + 2] = out_bytes[2]

	var comp := rgb_bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	var dict := "<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length %d >>" % [
		rw, rh, comp.size()
	]
	return {"id": writer.add_stream_obj(dict, comp), "rect": cb}


static func _rasterize_tris_to_mask(
	mask: PackedByteArray,
	rw: int,
	rh: int,
	tris: PackedVector2Array,
	origin_w: Vector2,
	sx: float,
	sy: float,
	op_byte: int
) -> void:
	var tn := tris.size()
	var i := 0
	while i + 2 < tn:
		var p0 := Vector2((tris[i].x - origin_w.x) * sx, (tris[i].y - origin_w.y) * sy)
		var p1 := Vector2((tris[i + 1].x - origin_w.x) * sx, (tris[i + 1].y - origin_w.y) * sy)
		var p2 := Vector2((tris[i + 2].x - origin_w.x) * sx, (tris[i + 2].y - origin_w.y) * sy)
		i += 3

		var area := (p1.x - p0.x) * (p2.y - p0.y) - (p1.y - p0.y) * (p2.x - p0.x)
		if absf(area) < 0.0001:
			continue

		var minx := clampi(int(floor(minf(p0.x, minf(p1.x, p2.x)))), 0, rw - 1)
		var maxx := clampi(int(ceil(maxf(p0.x, maxf(p1.x, p2.x)))), 0, rw - 1)
		var miny := clampi(int(floor(minf(p0.y, minf(p1.y, p2.y)))), 0, rh - 1)
		var maxy := clampi(int(ceil(maxf(p0.y, maxf(p1.y, p2.y)))), 0, rh - 1)
		if minx > maxx or miny > maxy:
			continue

		var inv_sign := 1.0 if area > 0.0 else -1.0
		var dx0 := (p0.y - p1.y) * inv_sign
		var dy0 := (p1.x - p0.x) * inv_sign
		var dx1 := (p1.y - p2.y) * inv_sign
		var dy1 := (p2.x - p1.x) * inv_sign
		var dx2 := (p2.y - p0.y) * inv_sign
		var dy2 := (p0.x - p2.x) * inv_sign

		var sx0 := float(minx) + 0.5
		var sy0 := float(miny) + 0.5
		var row_e0 := ((p1.x - p0.x) * (sy0 - p0.y) - (p1.y - p0.y) * (sx0 - p0.x)) * inv_sign
		var row_e1 := ((p2.x - p1.x) * (sy0 - p1.y) - (p2.y - p1.y) * (sx0 - p1.x)) * inv_sign
		var row_e2 := ((p0.x - p2.x) * (sy0 - p2.y) - (p0.y - p2.y) * (sx0 - p2.x)) * inv_sign

		var eps := -absf(area) * 0.002
		for y in range(miny, maxy + 1):
			var e0 := row_e0
			var e1 := row_e1
			var e2 := row_e2
			var row_off := y * rw
			for x in range(minx, maxx + 1):
				if e0 >= eps and e1 >= eps and e2 >= eps:
					mask[row_off + x] = op_byte
				e0 += dx0
				e1 += dx1
				e2 += dx2
			row_e0 += dy0
			row_e1 += dy1
			row_e2 += dy2


static func _build_highlighter_form_xobj(writer: _PDFWriter, s: Stroke) -> int:
	var tris := _get_stroke_tris(s)
	if tris.is_empty():
		return -1
	var b := s.bounds.grow(4.0)
	var parts := PackedStringArray()
	parts.append("%.3f %.3f %.3f rg\n" % [s.color.r, s.color.g, s.color.b])
	_emit_tris(parts, tris)
	var raw := "".join(parts).to_ascii_buffer()
	var comp := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var dict := "<< /Type /XObject /Subtype /Form /BBox [%.2f %.2f %.2f %.2f] /Group << /Type /Group /S /Transparency /I true >> /Filter /FlateDecode /Length %d >>" % [
		b.position.x, b.position.y, b.position.x + b.size.x, b.position.y + b.size.y, comp.size()
	]
	return writer.add_stream_obj(dict, comp)


static func _get_or_create_gs(writer: _PDFWriter, cache: Dictionary, seen_gs: Dictionary, page_gs: Array[String], op: float, multiply: bool, counter: int, bm_override: String = "") -> Dictionary:
	var qop := clampf(snappedf(op, 0.01), 0.05, 1.0)
	var bm := bm_override if not bm_override.is_empty() else ("/Multiply" if multiply else "/Normal")
	var key := bm + "_" + ("%.2f" % qop)
	var next_c := counter
	var info: Dictionary
	if cache.has(key):
		info = cache[key]
	else:
		next_c += 1
		var gname := "/GS%d" % next_c
		var gid := writer.add_dict_obj("<< /Type /ExtGState /ca %.2f /CA %.2f /BM %s /AIS false >>" % [qop, qop, bm])
		info = {"name": gname, "id": gid}
		cache[key] = info
	var name_s: String = info["name"]
	if not seen_gs.has(name_s):
		seen_gs[name_s] = true
		page_gs.append("%s %d 0 R" % [name_s, int(info["id"])])
	return {"name": name_s, "next_counter": next_c}


static func _build_image_xobj(writer: _PDFWriter, img_item: NoteImage, canvas: InkCanvas) -> int:
	var src_img: Image = null
	if img_item.is_pdf_page and not img_item.pdf_global_path.is_empty() and PDFImporter.is_pdfium_available():
		var base := img_item.pdf_base_size
		var sc := 2.0
		if base.x > 0.0 and base.y > 0.0:
			sc = minf(2.0, float(PDFImporter.MAX_TEX_SIDE) / maxf(base.x, base.y))
		src_img = PDFImporter.render_page(img_item.pdf_global_path, img_item.pdf_page_index, sc)
	if (src_img == null or src_img.is_empty()) and not img_item.is_pdf_page and img_item.texture == NoteImage.get_pdf_placeholder_texture():
		# Not on screen yet, so only the placeholder is loaded.
		var file := canvas._get_note_base_dir().path_join(img_item.rel_path)
		if img_item.rel_path != "" and FileAccess.file_exists(file):
			src_img = img_item.cropped(Image.load_from_file(file))
	if (src_img == null or src_img.is_empty()) and img_item.texture != null:
		src_img = img_item.texture.get_image()
	if src_img == null or src_img.is_empty():
		return -1

	var work := src_img.duplicate() as Image
	if work.is_compressed():
		work.decompress()
	if work.get_format() != Image.FORMAT_RGBA8:
		work.convert(Image.FORMAT_RGBA8)

	var w := work.get_width()
	var h := work.get_height()
	var raw_rgba := work.get_data()
	var pixel_count := w * h
	var has_alpha := false
	var alpha := PackedByteArray()
	# Scans and PDF pages are opaque; going through millions of pixels is only for the rest.
	if work.detect_alpha() != Image.ALPHA_NONE:
		alpha.resize(pixel_count)
		for i in range(pixel_count):
			var a := raw_rgba[i * 4 + 3]
			alpha[i] = a
			if a < 254:
				has_alpha = true

	var rgb_img := work.duplicate() as Image
	rgb_img.convert(Image.FORMAT_RGB8)
	var jpg_buf := rgb_img.save_jpg_to_buffer(0.92)
	if jpg_buf.is_empty():
		return -1

	var smask_str := ""
	if has_alpha:
		var comp_alpha := alpha.compress(FileAccess.COMPRESSION_DEFLATE)
		var smask_dict := "<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /DeviceGray /BitsPerComponent 8 /Filter /FlateDecode /Length %d >>" % [
			w, h, comp_alpha.size()
		]
		var smask_id := writer.add_stream_obj(smask_dict, comp_alpha)
		smask_str = " /SMask %d 0 R" % smask_id

	var img_dict := "<< /Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode%s /Length %d >>" % [
		w, h, smask_str, jpg_buf.size()
	]
	return writer.add_stream_obj(img_dict, jpg_buf)


static func _emit_image_draw(parts: PackedStringArray, img_item: NoteImage, xname: String) -> void:
	var rw := img_item.rect.size.x
	var rh := img_item.rect.size.y
	if rw <= 0.1 or rh <= 0.1:
		return
	var c := img_item.rect.get_center()
	var cs := cos(img_item.rotation)
	var sn := sin(img_item.rotation)
	var ma := rw * cs
	var mb := rw * sn
	var mc := rh * sn
	var md := -rh * cs
	var me := c.x - 0.5 * rw * cs - 0.5 * rh * sn
	var mf := c.y - 0.5 * rw * sn + 0.5 * rh * cs
	parts.append("q %.4f %.4f %.4f %.4f %.3f %.3f cm %s Do Q\n" % [ma, mb, mc, md, me, mf, xname])


static func _encode_pdf_winansi_escaped(s: String) -> String:
	var out := PackedStringArray()
	for i in range(s.length()):
		var cp := s.unicode_at(i)
		var b := 0x3F
		if cp >= 0x20 and cp <= 0x7E:
			if cp == 0x5C or cp == 0x28 or cp == 0x29:
				out.append("\\")
			out.append(char(cp))
			continue
		elif WINANSI_SPECIAL.has(cp):
			b = int(WINANSI_SPECIAL[cp])
		elif cp >= 0xA0 and cp <= 0xFF:
			b = cp
		out.append("\\%03o" % b)
	return "".join(out)


static var _outlines := {}                # font and letter: its outline as PDF commands, 64 units high


# Letters as shapes: for formulas, own fonts and everything Helvetica doesn't have.
# frame turns the text's own coordinates into those of the page.
static func _emit_shapes(parts: PackedStringArray, frame: Transform2D, at: Vector2, t: String, f: Font, em: float, c: Color, lean := 0.0) -> void:
	var ts := TextServerManager.get_primary_interface()
	var line := TextLine.new()
	line.add_string(t, f, 64)
	var k := em / 64.0
	parts.append("%.3f %.3f %.3f rg\n" % [c.r, c.g, c.b])
	for g: Dictionary in ts.shaped_text_get_glyphs(line.get_rid()):
		for _n in maxi(1, int(g["repeat"])):
			var font: RID = g["font_rid"]
			if font.is_valid() and int(g["index"]) > 0:
				var key := [font, int(g["index"])]
				if not _outlines.has(key):
					if _outlines.size() >= 4096:
						_outlines.clear()
					_outlines[key] = _outline(ts, font, int(g["font_size"]), int(g["index"]))
				var path: String = _outlines[key]
				if path != "":
					var m := frame * Transform2D(Vector2(k, 0.0), Vector2(-lean * k, k), at + (g["offset"] as Vector2) * k)
					parts.append("q %.5f %.5f %.5f %.5f %.3f %.3f cm %sf Q\n" % [m.x.x, m.x.y, m.y.x, m.y.y, m.origin.x, m.origin.y, path])
			at.x += float(g["advance"]) * k


static func _outline(ts: TextServer, font: RID, size: int, index: int) -> String:
	var d := ts.font_get_glyph_contours(font, size, index)
	var pts: PackedVector3Array = d.get("points", PackedVector3Array())
	var ends: PackedInt32Array = d.get("contours", PackedInt32Array())
	var out := PackedStringArray()
	var from := 0
	for e in ends:
		var n := e - from + 1
		if n >= 3:
			_contour(out, pts, from, n)
		from = e + 1
	return "".join(out)


# Points on the line have z 1, those that pull it z 0 (quadratic) or 2 (cubic).
static func _contour(out: PackedStringArray, pts: PackedVector3Array, from: int, n: int) -> void:
	var p := func(i: int) -> Vector2: return Vector2(pts[from + i % n].x, pts[from + i % n].y)
	var kind := func(i: int) -> int: return int(pts[from + i % n].z)
	var s := 0
	while s < n and kind.call(s) != 1:
		s += 1
	var cur: Vector2
	if s == n:
		s = 0
		cur = (p.call(0) as Vector2).lerp(p.call(n - 1), 0.5)
		s = n - 1
	else:
		cur = p.call(s)
	out.append("%.2f %.2f m " % [cur.x, cur.y])
	var i := s + 1
	while i <= s + n:
		var a: Vector2 = p.call(i)
		match kind.call(i):
			1:
				out.append("%.2f %.2f l " % [a.x, a.y])
				cur = a
				i += 1
			2:
				var b: Vector2 = p.call(i + 1)
				var c: Vector2 = p.call(i + 2)
				out.append("%.2f %.2f %.2f %.2f %.2f %.2f c " % [a.x, a.y, b.x, b.y, c.x, c.y])
				cur = c
				i += 3
			_:
				var c: Vector2 = p.call(i + 1)
				var step := 2
				if kind.call(i + 1) != 1:
					c = a.lerp(c, 0.5)
					step = 1
				var c1 := cur.lerp(a, 2.0 / 3.0)
				var c2 := c.lerp(a, 2.0 / 3.0)
				out.append("%.2f %.2f %.2f %.2f %.2f %.2f c " % [c1.x, c1.y, c2.x, c2.y, c.x, c.y])
				cur = c
				i += step
	out.append("h ")


static func _emit_box(parts: PackedStringArray, frame: Transform2D, r: Rect2, c: Color) -> void:
	parts.append("%.3f %.3f %.3f rg\n" % [c.r, c.g, c.b])
	for i in 4:
		var q := frame * (r.position + r.size * Vector2(float(i == 1 or i == 2), float(i > 1)))
		parts.append("%.2f %.2f %s " % [q.x, q.y, "m" if i == 0 else "l"])
	parts.append("h f\n")


static func _emit_line(parts: PackedStringArray, frame: Transform2D, pts: PackedVector2Array, w: float, c: Color) -> void:
	parts.append("%.3f %.3f %.3f RG %.3f w\n" % [c.r, c.g, c.b, w])
	for i in pts.size():
		var q := frame * pts[i]
		parts.append("%.2f %.2f %s " % [q.x, q.y, "m" if i == 0 else "l"])
	parts.append("S\n")


static func _pale(c: Color, much: float) -> Color:
	return Color.WHITE.lerp(Color(c, 1.0), much)


static func _emit_formula(parts: PackedStringArray, frame: Transform2D, at: Vector2, b: RefCounted, em: float, col: Color) -> void:
	for i: Array in b.items:
		var c: Color = col if i[-1] == null else i[-1]
		match i[0]:
			NoteText.Latex.LETTER:
				var f: Font = NoteText.Latex.font(i[4]) if i[4] >= 0 else NoteText.get_styled_font(false, false, "lora")
				_emit_shapes(parts, frame, at + Vector2(i[1], i[2]) * em, String.chr(i[5]), f, em * float(i[3]), c)
			NoteText.Latex.BAR:
				_emit_box(parts, frame, Rect2(at + Vector2(i[1], i[2]) * em, Vector2(i[3], i[4]) * em), c)
			NoteText.Latex.LINE:
				var pts := PackedVector2Array()
				for q: Vector2 in i[1]:
					pts.append(at + q * em)
				_emit_line(parts, frame, pts, float(i[2]) * em, c)


static func _emit_object(parts: PackedStringArray, frame: Transform2D, at: Vector2, seg: Dictionary) -> void:
	var em := float(seg["size"])
	var c: Color = seg["color"]
	match str(seg["obj"]):
		"math":
			_emit_formula(parts, frame, at, seg["box"], float(seg["em"]), c)
		"hr":
			_emit_box(parts, frame, Rect2(at.x, at.y - em * 0.025, float(seg["width"]), em * 0.05), _pale(c, 0.4))
		"check":
			var b := Rect2(at.x + em * 0.02, at.y - em * 0.72, em * 0.78, em * 0.78)
			if seg["src"] == "x":
				_emit_box(parts, frame, b, _pale(c, 0.14))
				_emit_line(parts, frame, PackedVector2Array([b.position + b.size * Vector2(0.2, 0.52), b.position + b.size * Vector2(0.42, 0.74), b.position + b.size * Vector2(0.82, 0.24)]), em * 0.1, c)
			_emit_line(parts, frame, PackedVector2Array([b.position, b.position + Vector2(b.size.x, 0.0), b.end, b.position + Vector2(0.0, b.size.y), b.position]), em * 0.07, _pale(c, 0.7))
		"table":
			var t: Dictionary = seg["table"]
			var o := at - Vector2(0.0, float(t["h"]))
			var th := float(t["line"])
			_emit_box(parts, frame, Rect2(o, Vector2(float(t["w"]), float(t["ys"][1]))), _pale(c, 0.07))
			for y: float in t["ys"]:
				_emit_box(parts, frame, Rect2(o.x, o.y + y - th * 0.5, float(t["w"]), th), _pale(c, 0.3))
			for x: float in t["xs"]:
				_emit_box(parts, frame, Rect2(o.x + x - th * 0.5, o.y, th, float(t["h"])), _pale(c, 0.3))
			for cell: Array in t["cells"]:
				_emit_text_lines(parts, cell[0], frame * Transform2D(0.0, o + (cell[1] as Vector2)))


static func _in_helvetica(s: String) -> bool:
	for i in s.length():
		var cp := s.unicode_at(i)
		if not (cp >= 0x20 and cp <= 0x7E or cp >= 0xA0 and cp <= 0xFF or cp == 9 or WINANSI_SPECIAL.has(cp)):
			return false
	return true


static func _emit_note_text(parts: PackedStringArray, txt: NoteText) -> void:
	if txt.layout_lines.is_empty() or txt.size.x <= 0.0:
		txt.recalculate_size()
	_emit_text_lines(parts, txt, Transform2D(txt.rotation, txt.get_center()) * Transform2D(0.0, -txt.size * 0.5))


static func _emit_text_lines(parts: PackedStringArray, txt: NoteText, frame: Transform2D) -> void:
	for d: Array in txt._decor:
		_emit_box(parts, frame, d[1], _pale(d[2], 0.35 if d[0] == "quote" else 0.08))
	for vline in txt.layout_lines:
		var base := float(vline["y"]) + float(vline["ascent"])
		var segs: Array = vline["segments"]
		for seg: Dictionary in segs:
			var s_txt := str(seg["text"])
			var at := Vector2(float(seg["x"]), base)
			if seg.has("obj"):
				_emit_object(parts, frame, at, seg)
				continue
			if s_txt.is_empty() or seg.has("tab"):
				continue
			var sw := float(seg["width"])
			var sz := float(seg["size"])
			var sc: Color = NoteText.LINK_COLOR if seg.has("link") else seg["color"]
			var is_b := bool(seg["bold"])
			var is_i := bool(seg["italic"])
			var font_ref := "/F4" if (is_b and is_i) else ("/F2" if is_b else ("/F3" if is_i else "/F1"))
			var f_id := str(seg.get("font", ""))
			# Next to formulas every letter has to be where it is on the page. The text itself is
			# there too, unseen, so that it can still be searched and copied.
			var shapes := txt.fine or f_id != "" or not _in_helvetica(s_txt)
			if shapes:
				_emit_shapes(parts, frame, at, s_txt.replace("\t", " "), NoteText.get_styled_font(is_b, is_i, f_id), sz, sc, 0.22 if is_i and NoteText.needs_italic_shear(is_b, true, f_id) else 0.0)
			var wb := frame * at
			# Inner Y axis flipped so outer -scale flip keeps glyphs upright in PDF space
			parts.append("BT %s%s %.2f Tf %.3f %.3f %.3f rg %.5f %.5f %.5f %.5f %.3f %.3f Tm (%s) Tj%s ET\n" % [
				"3 Tr " if shapes else "", font_ref, sz, sc.r, sc.g, sc.b, frame.x.x, frame.x.y, -frame.y.x, -frame.y.y, wb.x, wb.y, _encode_pdf_winansi_escaped(s_txt), " 0 Tr" if shapes else ""
			])
			if bool(seg["underline"]) or bool(seg["strike"]):
				var lw := maxf(1.0, sz * 0.075)
				if bool(seg["underline"]):
					var uy := base + maxf(1.5, sz * 0.1)
					_emit_line(parts, frame, PackedVector2Array([Vector2(at.x, uy), Vector2(at.x + sw, uy)]), lw, sc)
				if bool(seg["strike"]):
					var sy := base - sz * 0.30
					_emit_line(parts, frame, PackedVector2Array([Vector2(at.x, sy), Vector2(at.x + sw, sy)]), lw, sc)


class _PDFWriter:
	extends RefCounted
	var _objs: Array[Dictionary] = []

	func reserve_obj() -> int:
		var id := _objs.size() + 1
		_objs.append({"dict": "", "stream": PackedByteArray(), "has_stream": false})
		return id

	func set_obj_dict(id: int, dict_str: String) -> void:
		_objs[id - 1]["dict"] = dict_str

	func add_dict_obj(dict_str: String) -> int:
		var id := reserve_obj()
		set_obj_dict(id, dict_str)
		return id

	func add_stream_obj(dict_str: String, stream_bytes: PackedByteArray) -> int:
		var id := reserve_obj()
		_objs[id - 1]["dict"] = dict_str
		_objs[id - 1]["stream"] = stream_bytes
		_objs[id - 1]["has_stream"] = true
		return id

	func finalize(catalog_id: int) -> PackedByteArray:
		var out := PackedByteArray()
		out.append_array("%PDF-1.4\n".to_ascii_buffer())
		out.append_array(PackedByteArray([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]))

		var offsets: Array[int] = [0]
		for i in range(_objs.size()):
			offsets.append(out.size())
			var obj_num := i + 1
			var entry: Dictionary = _objs[i]
			out.append_array(("%d 0 obj\n%s\n" % [obj_num, str(entry["dict"])]).to_ascii_buffer())
			if bool(entry["has_stream"]):
				out.append_array("stream\n".to_ascii_buffer())
				out.append_array(entry["stream"] as PackedByteArray)
				out.append_array("\nendstream\n".to_ascii_buffer())
			out.append_array("endobj\n".to_ascii_buffer())

		var xref_pos := out.size()
		var n_objs := _objs.size() + 1
		out.append_array(("xref\n0 %d\n0000000000 65535 f \n" % n_objs).to_ascii_buffer())
		for i in range(1, n_objs):
			out.append_array(("%010d 00000 n \n" % offsets[i]).to_ascii_buffer())

		out.append_array(("trailer\n<< /Size %d /Root %d 0 R >>\nstartxref\n%d\n%%%%EOF\n" % [
			n_objs, catalog_id, xref_pos
		]).to_ascii_buffer())
		return out
