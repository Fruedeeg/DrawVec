class_name StemTools
extends RefCounted

const USER_STAMPS_PATH := "user://vector_stamps.json"
const STAMP_IMAGES_DIR := "user://stamp_images"


static func load_user_stamps() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not FileAccess.file_exists(USER_STAMPS_PATH):
		return out
	var txt := FileAccess.get_file_as_string(USER_STAMPS_PATH)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Array:
		for item in parsed:
			if item is Dictionary and (item.has("paths") or item.has("img_path")):
				out.append(item)
	return out


static func save_user_stamps(stamps: Array[Dictionary]) -> void:
	var f := FileAccess.open(USER_STAMPS_PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(stamps))
	f.close()


static func delete_user_stamp(stamp_id: String) -> void:
	var list := load_user_stamps()
	var kept: Array[Dictionary] = []
	for st in list:
		if str(st.get("id", "")) == stamp_id:
			var ip := str(st.get("img_path", ""))
			if not ip.is_empty() and FileAccess.file_exists(ip):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(ip))
		else:
			kept.append(st)
	save_user_stamps(kept)


static func create_stamp_from_strokes(stamp_name: String, src_strokes: Array[Stroke]) -> Dictionary:
	if src_strokes.is_empty():
		return {}
	var has_b := false
	var bounds := Rect2()
	var w_sum := 0.0
	var w_cnt := 0
	for s in src_strokes:
		if s == null or s.points.is_empty():
			continue
		if not has_b:
			bounds = s.bounds
			has_b = true
		else:
			bounds = bounds.merge(s.bounds)
		for w in s.widths:
			w_sum += w
			w_cnt += 1
	if not has_b:
		return {}
	var span := maxf(10.0, maxf(bounds.size.x, bounds.size.y))
	var center := bounds.get_center()
	var avg_w := (w_sum / float(w_cnt)) if w_cnt > 0 else 2.5
	var paths: Array = []
	for s in src_strokes:
		if s == null or s.points.is_empty():
			continue
		var pts: Array = []
		var step := maxi(1, s.points.size() / 64)
		for i in range(0, s.points.size(), step):
			var np := (s.points[i] - center) / span
			pts.append([snappedf(np.x, 0.001), snappedf(np.y, 0.001)])
		if (s.points.size() - 1) % step != 0:
			var lp := (s.points[s.points.size() - 1] - center) / span
			pts.append([snappedf(lp.x, 0.001), snappedf(lp.y, 0.001)])
		var sw := (s.widths[0] / maxf(0.5, avg_w)) if not s.widths.is_empty() else 1.0
		paths.append({
			"pts": pts,
			"w": clampf(sw, 0.35, 3.0),
			"col": s.color.to_html(false),
			"hl": s.is_highlighter,
			"op": s.opacity
		})
	if paths.is_empty():
		return {}
	return {
		"id": "usr_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000],
		"kind": "vector",
		"name": stamp_name.strip_edges() if not stamp_name.strip_edges().is_empty() else "Stamp",
		"paths": paths
	}


static func create_stamp_from_image(stamp_name: String, img: Image) -> Dictionary:
	if img == null or img.is_empty():
		return {}
	var abs_dir := ProjectSettings.globalize_path(STAMP_IMAGES_DIR)
	if not DirAccess.dir_exists_absolute(abs_dir):
		DirAccess.make_dir_recursive_absolute(abs_dir)
	var sid := "img_%d_%d" % [Time.get_unix_time_from_system(), randi() % 10000]
	var rel := "%s/%s.png" % [STAMP_IMAGES_DIR, sid]
	var abs_p := ProjectSettings.globalize_path(rel)
	var save_img := img.duplicate() as Image
	var max_side := 1024
	if save_img.get_width() > max_side or save_img.get_height() > max_side:
		var sc := float(max_side) / float(maxi(save_img.get_width(), save_img.get_height()))
		save_img.resize(maxi(1, roundi(save_img.get_width() * sc)), maxi(1, roundi(save_img.get_height() * sc)), Image.INTERPOLATE_LANCZOS)
	if save_img.save_png(abs_p) != OK:
		return {}
	return {
		"id": sid,
		"kind": "image",
		"name": stamp_name.strip_edges() if not stamp_name.strip_edges().is_empty() else "Image Stamp",
		"img_path": rel
	}


static func load_stamp_image(stamp: Dictionary) -> Image:
	var p := str(stamp.get("img_path", ""))
	if p.is_empty():
		return null
	var gp := ProjectSettings.globalize_path(p)
	if not FileAccess.file_exists(gp):
		return null
	var img := Image.load_from_file(gp)
	return img if (img != null and not img.is_empty()) else null


static func instantiate_stamp_strokes(stamp: Dictionary, center_world: Vector2, scale_world: float, fallback_color: Color, base_width: float = 2.4) -> Array[Stroke]:
	var out: Array[Stroke] = []
	var paths: Array = stamp.get("paths", [])
	var sc := maxf(12.0, scale_world)
	for pd in paths:
		if not (pd is Dictionary):
			continue
		var raw_pts: Array = pd.get("pts", [])
		if raw_pts.is_empty():
			continue
		var s := Stroke.new()
		var col_hex := str(pd.get("col", ""))
		s.color = Color.html(col_hex) if not col_hex.is_empty() else fallback_color
		s.is_highlighter = bool(pd.get("hl", false))
		if s.is_highlighter:
			s.opacity = clampf(float(pd.get("op", 0.48)), 0.05, 1.0)
		var w := maxf(0.6, base_width * float(pd.get("w", 1.0)))
		for pt in raw_pts:
			if pt is Array and pt.size() >= 2:
				s.add_point(center_world + Vector2(float(pt[0]), float(pt[1])) * sc, w)
		if s.points.size() == 1:
			s.add_point(s.points[0] + Vector2(0.1, 0.0), w)
		s.finalize()
		out.append(s)
	return out


static func make_vector_stamp_preview_control(stamp: Dictionary, dark_ui: bool = true) -> Control:
	var ctrl := Control.new()
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctrl.custom_minimum_size = Vector2(64, 64)
	ctrl.set_meta("stamp_data", stamp)
	ctrl.set_meta("dark_ui", dark_ui)
	ctrl.draw.connect(func():
		var st: Dictionary = ctrl.get_meta("stamp_data", {})
		var is_dark: bool = bool(ctrl.get_meta("dark_ui", true))
		var sz := ctrl.size
		var c := sz * 0.5
		var sc := minf(sz.x, sz.y) * 0.78
		var paths: Array = st.get("paths", [])
		for pd in paths:
			if not (pd is Dictionary):
				continue
			var raw_pts: Array = pd.get("pts", [])
			if raw_pts.is_empty():
				continue
			var col_hex := str(pd.get("col", ""))
			var col := Color.html(col_hex) if not col_hex.is_empty() else (Color(0.92, 0.94, 0.98) if is_dark else Color(0.12, 0.14, 0.18))
			if is_dark and col.get_luminance() < 0.25:
				col = Color(0.92, 0.94, 0.98)
			elif not is_dark and col.get_luminance() > 0.8:
				col = Color(0.12, 0.14, 0.18)
			if bool(pd.get("hl", false)):
				col.a = 0.55
			var lw := clampf(float(pd.get("w", 1.0)) * 2.0, 1.2, 4.5)
			if raw_pts.size() == 1:
				var p0 := c + Vector2(float(raw_pts[0][0]), float(raw_pts[0][1])) * sc
				ctrl.draw_circle(p0, lw * 0.6, col)
			else:
				var poly := PackedVector2Array()
				for pt in raw_pts:
					if pt is Array and pt.size() >= 2:
						poly.append(c + Vector2(float(pt[0]), float(pt[1])) * sc)
				if poly.size() >= 2:
					ctrl.draw_polyline(poly, col, lw, true)
	)
	return ctrl
