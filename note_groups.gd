extends RefCounted
## Finds notes that belong together by their names, like "Series 01", "Series 02" and "Solution 05".

const Tuning := preload("res://tuning.gd")

static var _rx: RegEx


## The part of a name that a row of notes shares, or "".
static func stem(title: String) -> String:
	if _rx == null:
		# Numbers, dates and separators at either end, and copies "(2)"
		_rx = RegEx.create_from_string("^[\\d\\s._\\-–#()\\[\\]:]+|[\\s._\\-–#()\\[\\]:]*(?:\\b(?:no|nr|vol|v|part|teil|kw)\\.?\\s*)?\\d.*$|[\\s._\\-–#()\\[\\]:]+$")
	var t := title.strip_edges()
	for i in 2:
		t = _rx.sub(t, "", true).strip_edges()
	return t if t.length() >= 2 else ""


## name of the group -> titles, only groups of at least `least` notes. Notes without a number are only
## taken along when they are called exactly like the group.
static func find(titles: Array, least := 3) -> Dictionary:
	var by := {}
	for t: String in titles:
		var s := stem(t)
		if s == "":
			continue
		var k := s.to_lower()
		if not by.has(k):
			by[k] = [s, [], 0]
		by[k][1].append(t)
		if s.length() != t.strip_edges().length():
			by[k][2] += 1
	var out := {}
	for k: String in by:
		if by[k][1].size() >= least and by[k][2] >= least - 1:
			out[by[k][0]] = by[k][1]
	# Everything in one group is no order at all.
	if out.size() == 1 and (out.values()[0] as Array).size() == titles.size():
		return {}
	return out
