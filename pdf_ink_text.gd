extends RefCounted
## Handwriting in a PDF: the words that were read are written unseen (3 Tr) exactly over their ink, so that a PDF reader
## can find and copy them. As OCR programs do, this uses a font without any shapes: every letter is half as wide as the
## text is high and gets stretched to the width of its word, and a table (ToUnicode) tells what letter each code is, so
## every script works. Used by pdf_exporter.gd.

const Handwriting := preload("res://handwriting.gd")

const WIDE := 0.5                        # width of every letter, in text sizes
const ASCENT := 0.8                      # how much of the text size is above the line; the rest is below
# A TrueType font of two empty letters, 592 bytes.
const FONT := "AAEAAAAKAIAAAwAgT1MvMkTfQ5AAAAEoAAAAYGNtYXAADABGAAABkAAAACxnbHlmAAAAAAAAAcQAAAABaGVhZC3QihgAAACsAAAANmhoZWEDIgEuAAAA5AAAACRobXR4AfQAAAAAAYgAAAAGbG9jYQAAAAAAAAG8AAAABm1heHAAAwACAAABCAAAACBuYW1lqYikHwAAAcgAAABmcG9zdAADAAAAAAIwAAAAIAABAAAAAQAAYte2yF8PPPUAAwPoAAAAAOddJJwAAAAA510knAAAAAAAAAAAAAAAAwACAAAAAAAAAAEAAAMg/zgAAAH0AAAAAAAAAAEAAAAAAAAAAAAAAAAAAAABAAEAAAACAAAAAAAAAAAAAgAAAAAAAAAAAAAAAAAAAAAAAwH0AZAABQAEAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAPz8/PwAAAAAAAAMg/zgAAAMgAMgAAAAAAAAAAAAAAAAAAAAgAAAB9AAAAAAAAAAAAAIAAAADAAAAFAADAAEAAAAUAAQAGAAAAAIAAgAAAAD//wAA//8AAQAAAAAAAAAAAAAAAAAAAAAABAA2AAEAAAAAAAEACQAAAAEAAAAAAAIABwAJAAMAAQQJAAEAEgAQAAMAAQQJAAIADgAiR2x5cGhsZXNzUmVndWxhcgBHAGwAeQBwAGgAbABlAHMAcwBSAGUAZwB1AGwAYQByAAAAAwAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=="

var font_id := 0                         # the object the exporter keeps for the font, once a page has words
var _lines: Array = []                   # see Handwriting.lines_now()
var _codes := {}                         # letter -> its code in the font, from 1 up
var _letters := PackedInt32Array()


func _init(canvas: InkCanvas) -> void:
	_lines = Handwriting.lines_now(Handwriting.ink_of(canvas.strokes), canvas.ink_words, canvas.is_item_visible)


## Writes the words that lie in this part of the note, in note coordinates. Returns whether there were any.
func emit(parts: PackedStringArray, view: Rect2) -> bool:
	var out := PackedStringArray()
	for line: Array in _lines:
		var here: Array = line.filter(func(w: Array) -> bool: return view.has_point((w[1] as Rect2).get_center()))
		for i in here.size():
			var r: Rect2 = here[i][1]
			var codes := _hex(here[i][0])
			if codes == "":
				continue
			var size := r.size.y
			var wide := size * WIDE
			out.append("1 0 0 -1 %.3f %.3f Tm /F5 %.3f Tf %.3f Tz <%s> Tj" % [r.position.x, r.position.y + size * ASCENT, size, 100.0 * r.size.x / (wide * (codes.length() / 4)), codes])
			# A space fills the room up to the next word, so that copying gives separate words.
			if i + 1 < here.size():
				var gap: float = (here[i + 1][1] as Rect2).position.x - r.end.x
				out.append(" %.3f Tz <%s> Tj" % [maxf(1.0, 100.0 * gap / wide), _hex(" ")])
			out.append("\n")
	if out.is_empty():
		return false
	parts.append("q BT 3 Tr\n" + "".join(out) + "ET Q\n")
	return true


func _hex(text: String) -> String:
	var out := PackedStringArray()
	for i in text.length():
		var cp := text.unicode_at(i)
		if cp < 0x20 or cp >= 0xD800 and cp < 0xE000:
			continue
		if not _codes.has(cp):
			if _letters.size() >= 0xFFFF:
				continue
			_letters.append(cp)
			_codes[cp] = _letters.size()
		out.append("%04X" % _codes[cp])
	return "".join(out)


# The two bytes of UTF-16, or four for letters beyond them.
static func _utf16(cp: int) -> String:
	if cp < 0x10000:
		return "%04X" % cp
	return "%04X%04X" % [0xD800 + ((cp - 0x10000) >> 10), 0xDC00 + ((cp - 0x10000) & 0x3FF)]


func add_font(writer: RefCounted) -> void:
	var cmap := PackedStringArray(["/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n/CMapName /Adobe-Identity-UCS def\n/CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n"])
	for from in range(0, _letters.size(), 100):
		var n := mini(100, _letters.size() - from)
		cmap.append("%d beginbfchar\n" % n)
		for i in range(from, from + n):
			cmap.append("<%04X> <%s>\n" % [i + 1, _utf16(_letters[i])])
		cmap.append("endbfchar\n")
	cmap.append("endcmap\nCMapName currentdict /CMap defineresource pop\nend\nend\n")
	var to_unicode := _stream(writer, "".join(cmap).to_ascii_buffer())
	var file := Marshalls.base64_to_raw(FONT)
	var font_file := _stream(writer, file, " /Length1 %d" % file.size())
	# Every code shows the same empty letter.
	var map := PackedByteArray()
	map.resize((_letters.size() + 1) * 2)
	map.fill(0)
	for i in range(1, _letters.size() + 1):
		map[i * 2 + 1] = 1
	var to_glyph := _stream(writer, map)
	var about: int = writer.add_dict_obj("<< /Type /FontDescriptor /FontName /GlyphlessFont /Flags 5 /FontBBox [0 -200 500 800] /ItalicAngle 0 /Ascent 800 /Descent -200 /CapHeight 800 /StemV 80 /FontFile2 %d 0 R >>" % font_file)
	var cid: int = writer.add_dict_obj("<< /Type /Font /Subtype /CIDFontType2 /BaseFont /GlyphlessFont /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> /FontDescriptor %d 0 R /DW %d /CIDToGIDMap %d 0 R >>" % [about, int(WIDE * 1000.0), to_glyph])
	writer.set_obj_dict(font_id, "<< /Type /Font /Subtype /Type0 /BaseFont /GlyphlessFont /Encoding /Identity-H /DescendantFonts [%d 0 R] /ToUnicode %d 0 R >>" % [cid, to_unicode])


static func _stream(writer: RefCounted, data: PackedByteArray, more := "") -> int:
	var packed := data.compress(FileAccess.COMPRESSION_DEFLATE)
	return writer.add_stream_obj("<< /Filter /FlateDecode /Length %d%s >>" % [packed.size(), more], packed)
