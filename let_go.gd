extends RefCounted
## Lets go of pictures, shaders and meshes that scripts keep for good. When the app quits this has to
## happen before the renderer is gone, otherwise freeing them crashes it.

const WHAT := {
	"brush_textures": ["_arrays"],
	"fine_slider": ["_nothing"],
	"fine_toggle": ["_nothing", "_boxes"],
	"ink_sample": ["_mat"],
	"ink_sheet": ["_cache"],
	"num_pad": ["host"],
	"paint": ["_image", "_book", "_marks", "_thick", "_skin", "_tips", "_over", "_over_turned",
		"_mul", "_stored", "_stored_turned", "_stored_clear", "_stored_plain", "_wet", "_cover", "_cover_plain", "_drying"],
	"kept_mask": ["_shader"],
	"page_margins": ["_shader"],
	"page_effects": ["_shaders"],
	"layer_stack": ["_normal", "_blend"],
	"latex": ["_glyphs"],
	"paper_grain": ["_mat", "_tex", "_tex2"],
	"theme_stage": ["_sky", "_fonts", "_made"],
	"more_themes": ["_made", "_built"],
	"pdf_exporter": ["_outlines"],
	"sticker_panel": ["_tex", "_premult"],
	"pen_looks": ["_tex"],
	"ui_themes": ["_made"],
	"tool_presets_panel": ["_geo"],
	"tool_settings_panel": ["_plain"],
}


## Some scripts are only read when they are needed. Not for cleaning up after them.
static func was_read(file: String) -> bool:
	return ResourceLoader.has_cached("res://%s.gd" % file)


static func all() -> void:
	if was_read("settings_pages"):
		load("res://settings_pages.gd").finish()
	load("res://ink_sheet.gd").finish()
	for file: String in WHAT:
		if not was_read(file):
			continue
		var script: Script = load("res://%s.gd" % file)
		for key: String in WHAT[file]:
			var was: Variant = script.get(key)
			if was is Dictionary:
				(was as Dictionary).clear()
			else:
				script.set(key, null)


## Buttons and rows that wait outside the tree for their next use
static func waiting_nodes() -> void:
	for id in Node.get_orphan_node_ids():
		if not is_instance_id_valid(id):
			continue                      # went away with its parent just now
		var n := instance_from_id(id) as Node
		if n != null and n.get_parent() == null and not n.is_inside_tree() and not n.is_queued_for_deletion():
			n.free()
