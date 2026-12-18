class_name PDFImporter
extends RefCounted

static var _docs := {}  # global_path -> PDFDocument
static var _pdf_mutex: Mutex = Mutex.new()
const MAX_TEX_SIDE := 4096


static func _get_doc_unlocked(global_path: String):
	if _docs.has(global_path):
		return _docs[global_path]
	if not is_pdfium_available():
		return null
	var doc = ClassDB.instantiate("PDFDocument")
	if doc.load_from_file(global_path) != OK:
		return null
	_docs[global_path] = doc
	return doc


static func _get_doc(global_path: String):
	_pdf_mutex.lock()
	var doc = _get_doc_unlocked(global_path)
	_pdf_mutex.unlock()
	return doc


static func close_doc(global_path: String) -> void:
	_pdf_mutex.lock()
	_docs.erase(global_path)
	_pdf_mutex.unlock()
	if not ClassDB.class_exists("PDFDocument") and IOSBridge.is_available():
		IOSBridge.pdf_close(global_path)


static func close_docs_under(global_dir_prefix: String) -> void:
	var pref := global_dir_prefix.simplify_path()
	if pref.is_empty():
		return
	var pref_slash := pref if pref.ends_with("/") else (pref + "/")
	var matched: Array[String] = []
	_pdf_mutex.lock()
	for k in _docs.keys():
		var ks := str(k).simplify_path()
		if ks == pref or ks.begins_with(pref_slash):
			matched.append(str(k))
	for k in matched:
		_docs.erase(k)
	_pdf_mutex.unlock()
	if not ClassDB.class_exists("PDFDocument") and IOSBridge.is_available():
		for k in matched:
			IOSBridge.pdf_close(k)


static func page_count(global_path: String) -> int:
	if ClassDB.class_exists("PDFDocument"):
		_pdf_mutex.lock()
		var doc = _get_doc_unlocked(global_path)
		var cnt: int = doc.get_page_count() if doc else 0
		_pdf_mutex.unlock()
		return cnt
	if IOSBridge.is_available():
		return IOSBridge.pdf_page_count(global_path)
	return 0

## scale is relative to the page's natural size (1.0 = 1px per PDF point)
static func render_page(global_path: String, page_index: int, scale: float) -> Image:
	if ClassDB.class_exists("PDFDocument"):
		_pdf_mutex.lock()
		var doc = _get_doc_unlocked(global_path)
		var img: Image = null
		if doc != null and page_index >= 0 and page_index < doc.get_page_count():
			var page = doc.get_page(page_index)
			img = page.render_to_image(scale)
		_pdf_mutex.unlock()
		return img
	if IOSBridge.is_available():
		return IOSBridge.pdf_render_page(global_path, page_index, scale)
	return null

## Returns {"thumb": ImageTexture, "size": Vector2 (page size in points)}
static func render_thumb(global_path: String, page_index: int) -> Dictionary:
	const THUMB_SCALE := 0.3
	var img := render_page(global_path, page_index, THUMB_SCALE)
	if img == null or img.is_empty():
		return {}
	return {
		"thumb": NoteImage.make_mipmapped_texture(img),
		"size": Vector2(img.get_width(), img.get_height()) / THUMB_SCALE,
	}
	
## Checks if the native PDFium GDExtension or iOS CoreGraphics PDF renderer is active
static func is_pdfium_available() -> bool:
	return ClassDB.class_exists("PDFDocument") or IOSBridge.is_available()

static func render_pdf_to_images(pdf_global_path: String) -> Array[Image]:
	return fallback_render_pdf_to_images(pdf_global_path)

## Loads a single PDF page texture directly using PDFium
#static func load_pdf_page_texture(pdf_path: String, page_index: int, render_scale: float = 1.5) -> ImageTexture:
	#var global_path := ProjectSettings.globalize_path(pdf_path)
	#if not FileAccess.file_exists(global_path):
		#return null
#
	#if is_pdfium_available():
		#var doc = ClassDB.instantiate("PDFDocument")
		#if doc.load_from_file(global_path) == OK:
			#if page_index >= 0 and page_index < doc.get_page_count():
				#var page = doc.get_page(page_index)
				#var img: Image = page.render_to_image(render_scale)
				#if img != null and not img.is_empty():
					#return ImageTexture.create_from_image(img)
#
	## Fallback: check if pre-rendered webp page exists
	#var fallback_webp := pdf_path.get_basename() + "_pages/page_%04d.webp" % (page_index + 1)
	#if FileAccess.file_exists(fallback_webp):
		#var img := Image.load_from_file(fallback_webp)
		#if img != null:
			#return ImageTexture.create_from_image(img)
#
	#return null


## Retrieves page count (takes milliseconds)
static func get_pdf_page_count(pdf_global_path: String) -> int:
	return page_count(pdf_global_path)

#static func get_pdf_page_info(pdf_global_path: String) -> Array[Vector2]:
	#var page_sizes: Array[Vector2] = []
	#if is_pdfium_available():
		#var doc = ClassDB.instantiate("PDFDocument")
		#if doc.load_from_file(pdf_global_path) == OK:
			#for i in range(doc.get_page_count()):
				#var p = doc.get_page(i)
				#var img: Image = p.render_to_image(1.0)
				#if img != null:
					#page_sizes.append(Vector2(img.get_width(), img.get_height()))
	#return page_sizes

## Fallback rendering engine for systems without PDFium installed
static func fallback_render_pdf_to_images(pdf_global_path: String) -> Array[Image]:
	var result_images: Array[Image] = []
	var os_name := OS.get_name()
	if os_name in ["Android", "iOS", "Web"]:
		return result_images
	var temp_dir := OS.get_user_data_dir() + "/temp_pdf_render"
	if not DirAccess.dir_exists_absolute(temp_dir):
		DirAccess.make_dir_recursive_absolute(temp_dir)

	var success := false
	if os_name == "Windows":
		success = _render_windows_native(pdf_global_path, temp_dir)
	if not success:
		success = _render_pdftoppm(pdf_global_path, temp_dir)

	if DirAccess.dir_exists_absolute(temp_dir):
		var dir := DirAccess.open(temp_dir)
		if dir != null:
			var files: Array[String] = []
			for f in dir.get_files():
				if f.ends_with(".png"):
					files.append(f)
			files.sort()
			for f in files:
				var p := temp_dir + "/" + f
				var img := Image.load_from_file(p)
				if img != null:
					result_images.append(img)
				DirAccess.remove_absolute(p)
	return result_images


static func _render_windows_native(pdf_path: String, out_dir: String) -> bool:
	var script := """
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTaskGeneric = [System.WindowsRuntimeSystemExtensions].GetMethods() | ? { $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' }[0]
function Await($t, $r) { $asTask = $asTaskGeneric.MakeGenericMethod($r); $net = $asTask.Invoke($null, @($t)); $net.Wait(-1) | Out-Null; $net.Result }
[Windows.Storage.StorageFile, Windows.Storage, ContentType=WindowsRuntime] | Out-Null
[Windows.Data.Pdf.PdfDocument, Windows.Data.Pdf, ContentType=WindowsRuntime] | Out-Null
$f = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync('%s')) ([Windows.Storage.StorageFile])
$d = Await ([Windows.Data.Pdf.PdfDocument]::LoadFromFileAsync($f)) ([Windows.Data.Pdf.PdfDocument])
for ($i=0; $i -lt $d.PageCount; $i++) {
    $p = $d.GetPage($i)
    $s = [Windows.Storage.Streams.InMemoryRandomAccessStream]::new()
    $opt = [Windows.Data.Pdf.PdfPageRenderOptions]::new()
    $opt.DestinationWidth = [uint32]($p.Size.Width * 1.5)
    Await ($p.RenderToStreamAsync($s, $opt)) ([System.Object]) | Out-Null
	$out = Join-Path '%s' ('page_{0:D4}.png' -f ($i+1))
    $fs = [System.IO.File]::Create($out); $s.AsStream().CopyTo($fs); $fs.Close(); $s.Dispose(); $p.Dispose()
}
""" % [pdf_path.replace("\\", "\\\\"), out_dir.replace("\\", "\\\\")]

	var ps_file := out_dir + "/render.ps1"
	var f := FileAccess.open(ps_file, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(script)
	f.close()

	var out: Array = []
	var code := OS.execute("powershell.exe", ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ps_file], out, true)
	DirAccess.remove_absolute(ps_file)
	return code == 0


static func _render_pdftoppm(pdf_path: String, out_dir: String) -> bool:
	var out: Array = []
	return OS.execute("pdftoppm", ["-png", "-r", "120", pdf_path, out_dir + "/page"], out, true) == 0
