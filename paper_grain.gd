extends RefCounted
## The tooth of the paper. All ink that asks for it is drawn with one shader that looks up how high
## the paper is at that place of the page. So strokes share the same paper, the grain costs no
## geometry at all and stays sharp however far one zooms in.
##
## What a stroke wants from the paper is packed into the UV of its corners (see pack()). Ink without
## UVs, text and pictures have small ones and are left alone.

const Own := preload("res://brush_textures.gd")
const NAMES := ["Drawing Paper", "Rough Paper", "Canvas", "Washi", "Laid Paper", "Granules", "Newsprint", "Fibers"]
const SIDE := 512                        # of the picture of the paper, in pixels
const SPAN := 256.0                      # how much of a page it covers at size 1

const CODE_VERTEX := """
uniform sampler2D paper : repeat_enable, filter_linear_mipmap;
uniform sampler2D paper_b : repeat_enable, filter_linear_mipmap;
uniform sampler2DArray own_papers : repeat_enable, filter_linear_mipmap;
varying flat vec2 grit;
varying highp vec2 on_paper;
void vertex() {
	grit = UV;
	on_paper = UV.x > 7.5 ? VERTEX / (256.0 * 0.25 * exp2(floor(UV.y / 8.0) / 8.0)) : vec2(0.0);
}
"""
const CODE_FRAGMENT := """
	if (grit.x > 7.5) {
		float kind = floor(grit.x / 8.0) - 1.0;
		float tooth = (grit.x - 8.0 * (kind + 1.0)) / 7.0;
		float settle = (grit.y - 8.0 * floor(grit.y / 8.0)) / 7.0;
		vec4 all;
		if (kind > 7.5) {
			all = vec4(texture(own_papers, vec3(on_paper, kind - 8.0)).r);
			kind = 0.0;
		} else if (kind > 3.5) {
			kind -= 4.0;
			all = texture(paper_b, on_paper);
		} else {
			all = texture(paper, on_paper);
		}
		float high = kind < 0.5 ? all.r : (kind < 1.5 ? all.g : (kind < 2.5 ? all.b : all.a));
		// Seen from far away the grain turns into an even tone.
		float far = max(length(dFdx(on_paper)), length(dFdy(on_paper))) * 512.0;
		float soft = 0.08 + clamp(log2(max(far, 1.0)) * 0.22, 0.0, 0.42);
		float ink = COLOR.a;
		float line = 1.0 - ink * (1.0 - 0.3 * tooth);
		float covered = smoothstep(line - soft, line + soft, high) * smoothstep(0.0, 0.05, ink);
		ink = mix(ink, covered * (0.5 + 0.5 * ink), tooth);
		ink *= 1.0 + settle * (0.5 - high) * 1.6;
		COLOR.a = clamp(ink, 0.0, 1.0);
	}
"""

static var _mat: ShaderMaterial
static var _tex: ImageTexture
static var _tex2: ImageTexture


## Each picture holds four papers, one per channel.
static func picture(second := false) -> Image:
	return load("res://paper_grain2.res" if second else "res://paper_grain.res") as Image


static func texture() -> ImageTexture:
	if _tex == null:
		_tex = _textured(picture())
	return _tex


static func texture2() -> ImageTexture:
	if _tex2 == null:
		_tex2 = _textured(picture(true))
	return _tex2


static func _textured(img: Image) -> ImageTexture:
	if img != null and not img.has_mipmaps():
		img = img.duplicate()
		img.generate_mipmaps()
	return ImageTexture.create_from_image(img) if img != null else ImageTexture.new()


## For everything that draws ink.
static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = Shader.new()
		_mat.shader.code = "shader_type canvas_item;\n" + CODE_VERTEX + "void fragment() {\n" + CODE_FRAGMENT + "}\n"
		_mat.set_shader_parameter("paper", texture())
		_mat.set_shader_parameter("paper_b", texture2())
		_mat.set_shader_parameter("own_papers", Own.array("paper"))
	Own.refresh()
	return _mat


## tooth: how much of the paper shows through, settle: how much pigment gathers in its pits.
static func pack(kind: int, tooth: float, settle: float, size: float) -> Vector2:
	if tooth <= 0.0 and settle <= 0.0:
		return Vector2.ZERO
	return Vector2(8.0 * (clampi(kind, 0, NAMES.size() - 1 + Own.MOST) + 1) + 7.0 * clampf(tooth, 0.0, 1.0), 8.0 * clampi(roundi(8.0 * log(clampf(size, 0.25, 8.0) * 4.0) / log(2.0)), 0, 40) + 7.0 * clampf(settle, 0.0, 1.0))


## Back from pack(): [kind, tooth, settle, size]
static func unpack(v: Vector2) -> Array:
	var kind := floori(v.x / 8.0) - 1
	var step := floorf(v.y / 8.0)
	return [kind, (v.x - 8.0 * (kind + 1)) / 7.0, (v.y - 8.0 * step) / 7.0, 0.25 * pow(2.0, step / 8.0)]


## As many UVs as there are corners.
static func spread(v: Vector2, count: int) -> PackedVector2Array:
	var a := PackedVector2Array()
	a.resize(count)
	a.fill(v)
	return a
