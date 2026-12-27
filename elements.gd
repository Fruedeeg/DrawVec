extends Control
## The periodic table. Tap an element to see its numbers.

signal chosen(i: int)

## Symbol, name, mass, electronegativity (Pauling). Masses in square brackets belong to the longest
## living isotope.
const DATA := "H Hydrogen 1.008 2.20|He Helium 4.0026 -|Li Lithium 6.94 0.98|Be Beryllium 9.0122 1.57|B Boron 10.81 2.04|C Carbon 12.011 2.55|N Nitrogen 14.007 3.04|O Oxygen 15.999 3.44|F Fluorine 18.998 3.98|Ne Neon 20.180 -|Na Sodium 22.990 0.93|Mg Magnesium 24.305 1.31|Al Aluminum 26.982 1.61|Si Silicon 28.085 1.90|P Phosphorus 30.974 2.19|S Sulfur 32.06 2.58|Cl Chlorine 35.45 3.16|Ar Argon 39.95 -|K Potassium 39.098 0.82|Ca Calcium 40.078 1.00|Sc Scandium 44.956 1.36|Ti Titanium 47.867 1.54|V Vanadium 50.942 1.63|Cr Chromium 51.996 1.66|Mn Manganese 54.938 1.55|Fe Iron 55.845 1.83|Co Cobalt 58.933 1.88|Ni Nickel 58.693 1.91|Cu Copper 63.546 1.90|Zn Zinc 65.38 1.65|Ga Gallium 69.723 1.81|Ge Germanium 72.630 2.01|As Arsenic 74.922 2.18|Se Selenium 78.971 2.55|Br Bromine 79.904 2.96|Kr Krypton 83.798 3.00|Rb Rubidium 85.468 0.82|Sr Strontium 87.62 0.95|Y Yttrium 88.906 1.22|Zr Zirconium 91.224 1.33|Nb Niobium 92.906 1.6|Mo Molybdenum 95.95 2.16|Tc Technetium [97] 1.9|Ru Ruthenium 101.07 2.2|Rh Rhodium 102.91 2.28|Pd Palladium 106.42 2.20|Ag Silver 107.87 1.93|Cd Cadmium 112.41 1.69|In Indium 114.82 1.78|Sn Tin 118.71 1.96|Sb Antimony 121.76 2.05|Te Tellurium 127.60 2.1|I Iodine 126.90 2.66|Xe Xenon 131.29 2.60|Cs Cesium 132.91 0.79|Ba Barium 137.33 0.89|La Lanthanum 138.91 1.10|Ce Cerium 140.12 1.12|Pr Praseodymium 140.91 1.13|Nd Neodymium 144.24 1.14|Pm Promethium [145] -|Sm Samarium 150.36 1.17|Eu Europium 151.96 -|Gd Gadolinium 157.25 1.20|Tb Terbium 158.93 -|Dy Dysprosium 162.50 1.22|Ho Holmium 164.93 1.23|Er Erbium 167.26 1.24|Tm Thulium 168.93 1.25|Yb Ytterbium 173.05 -|Lu Lutetium 174.97 1.27|Hf Hafnium 178.49 1.3|Ta Tantalum 180.95 1.5|W Tungsten 183.84 2.36|Re Rhenium 186.21 1.9|Os Osmium 190.23 2.2|Ir Iridium 192.22 2.20|Pt Platinum 195.08 2.28|Au Gold 196.97 2.54|Hg Mercury 200.59 2.00|Tl Thallium 204.38 1.62|Pb Lead 207.2 2.33|Bi Bismuth 208.98 2.02|Po Polonium [209] 2.0|At Astatine [210] 2.2|Rn Radon [222] -|Fr Francium [223] -|Ra Radium [226] 0.9|Ac Actinium [227] 1.1|Th Thorium 232.04 1.3|Pa Protactinium 231.04 1.5|U Uranium 238.03 1.38|Np Neptunium [237] 1.36|Pu Plutonium [244] 1.28|Am Americium [243] -|Cm Curium [247] -|Bk Berkelium [247] -|Cf Californium [251] -|Es Einsteinium [252] -|Fm Fermium [257] -|Md Mendelevium [258] -|No Nobelium [259] -|Lr Lawrencium [262] -|Rf Rutherfordium [267] -|Db Dubnium [268] -|Sg Seaborgium [269] -|Bh Bohrium [270] -|Hs Hassium [269] -|Mt Meitnerium [278] -|Ds Darmstadtium [281] -|Rg Roentgenium [282] -|Cn Copernicium [285] -|Nh Nihonium [286] -|Fl Flerovium [289] -|Mc Moscovium [290] -|Lv Livermorium [293] -|Ts Tennessine [294] -|Og Oganesson [294] -"
const KINDS := ["Alkali metal", "Alkaline earth metal", "Transition metal", "Post-transition metal", "Metalloid", "Nonmetal", "Halogen", "Noble gas", "Lanthanide", "Actinide"]
const COLORS := ["f87171", "fb923c", "fbbf24", "a3e635", "34d399", "22d3ee", "60a5fa", "a78bfa", "f472b6", "e879f9"]

var ink := Color.WHITE
var at := 5
var side := 30.0
var _all: Array = []


func _ready() -> void:
	for e in DATA.split("|"):
		_all.append(e.split(" "))
	mouse_filter = Control.MOUSE_FILTER_STOP
	fit(side)


func fit(s: float) -> void:
	side = s
	custom_minimum_size = Vector2(side * 18.0, side * 9.4)
	queue_redraw()


## Column and row, from 0. The two long rows stand below.
static func place(i: int) -> Vector2i:
	var z := i + 1
	if z == 1:
		return Vector2i(0, 0)
	if z == 2:
		return Vector2i(17, 0)
	for e: Array in [[3, 1], [11, 2]]:
		if z < e[0] + 8:
			var k := z - int(e[0])
			return Vector2i(k if k < 2 else k + 10, e[1])
	for e: Array in [[19, 3], [37, 4]]:
		if z < e[0] + 18:
			return Vector2i(z - int(e[0]), e[1])
	for e: Array in [[55, 5], [87, 6]]:
		if z < e[0] + 32:
			var k := z - int(e[0])
			if k < 2:
				return Vector2i(k, e[1])
			return Vector2i(k, e[1] + 2) if k < 17 else Vector2i(k - 14, e[1])
	return Vector2i.ZERO


static func kind(i: int) -> int:
	var z := i + 1
	if z in [3, 11, 19, 37, 55, 87]: return 0
	if z in [4, 12, 20, 38, 56, 88]: return 1
	if z in [5, 14, 32, 33, 51, 52]: return 4
	if z in [1, 6, 7, 8, 15, 16, 34]: return 5
	if z in [9, 17, 35, 53, 85, 117]: return 6
	if z in [2, 10, 18, 36, 54, 86, 118]: return 7
	if z >= 57 and z <= 71: return 8
	if z >= 89 and z <= 103: return 9
	if z in [13, 31, 49, 50, 81, 82, 83, 84, 113, 114, 115, 116]: return 3
	return 2


func element(i: int) -> PackedStringArray:
	return _all[i]


func group_text(i: int) -> String:
	var p := place(i)
	var row := p.y + 1 if p.y < 7 else p.y - 1
	return "Period %d" % row if p.y >= 7 else "Group %d, Period %d" % [p.x + 1, row]


func _box(i: int) -> Rect2:
	var p := place(i)
	return Rect2(p.x * side, p.y * side + (side * 0.4 if p.y >= 7 else 0.0), side, side).grow(-1.0)


func _draw() -> void:
	var f := get_theme_default_font()
	if f == null:
		f = ThemeDB.fallback_font
	var fs := int(side * 0.42)
	for i in _all.size():
		var r := _box(i)
		var col := Color.html(COLORS[kind(i)])
		draw_rect(r, Color(col, 0.95 if i == at else 0.34))
		var t: String = _all[i][0]
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, r.position + Vector2((r.size.x - w) * 0.5, side * 0.76), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.BLACK if i == at else ink)
		if side >= 26.0:
			draw_string(f, r.position + Vector2(2.0, side * 0.31), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, int(side * 0.27), Color.BLACK if i == at else Color(ink, 0.7))
	# The chosen one stands large in the gap above the metals.
	var e: PackedStringArray = _all[at]
	var o := Vector2(side * 2.5, side * 0.1)
	draw_string(f, o + Vector2(0, side * 1.45), e[0], HORIZONTAL_ALIGNMENT_LEFT, -1, int(side * 1.5), Color.html(COLORS[kind(at)]) if ink.get_luminance() > 0.5 else ink)
	var x := o.x + side * 2.6
	draw_string(f, Vector2(x, o.y + side * 0.6), "%s, %d" % [e[1], at + 1], HORIZONTAL_ALIGNMENT_LEFT, side * 6.8, int(side * 0.55), ink)
	draw_string(f, Vector2(x, o.y + side * 1.15), e[2] + " u" + ("" if e[3] == "-" else "     EN " + e[3]), HORIZONTAL_ALIGNMENT_LEFT, side * 6.8, int(side * 0.45), Color(ink, 0.9))
	draw_string(f, Vector2(x, o.y + side * 1.65), KINDS[kind(at)], HORIZONTAL_ALIGNMENT_LEFT, side * 6.8, int(side * 0.42), Color(ink, 0.75))
	draw_string(f, Vector2(x, o.y + side * 2.1), group_text(at), HORIZONTAL_ALIGNMENT_LEFT, side * 6.8, int(side * 0.42), Color(ink, 0.75))


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		for i in _all.size():
			if _box(i).grow(1.0).has_point(ev.position):
				at = i
				queue_redraw()
				chosen.emit(i)
				accept_event()
				return
