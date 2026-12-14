class_name PlainUnits
extends RefCounted
## Assessment results in each game's own unit (round 7, 14 Dec, items 17 and 20):
## "about 4 squares in a row", "1.04 s per correct answer". Every game file names
## its unit under assessment.unit and the validator checks it. A later result is
## compared with the starting point through the index: within half a typical
## day-to-day swing (z 0.5, about 8 index points) either way is "about the same".

const SAME_Z := 0.5
const VERDICT_WORDS := {"better": "Better than your start", "same": "About the same as your start", "worse": "Not as good as your start"}


static func unit(spec: TaskSpec) -> Dictionary:
	return spec.data.get("assessment", {}).get("unit", {})


static func kind(spec: TaskSpec) -> String:
	return str(unit(spec).get("kind", "points"))


static func describe(spec: TaskSpec) -> String:
	## One plain line for the chart: what the number is, and which way is better.
	var line := str(unit(spec).get("describe", ""))
	if kind(spec) == "seconds":
		return line + " Faster is better, so faster times sit higher."
	return line + " Higher is better."


static func higher_is_better(spec: TaskSpec) -> bool:
	var a: Dictionary = spec.data["assessment"]
	return str(a.get("type", "")) == "ladder" or str(a.get("direction", "higher_better")) == "higher_better"


static func max_level(spec: TaskSpec) -> int:
	return (spec.data["assessment"].get("levels", []) as Array).size()


static func value(spec: TaskSpec, raw: float, index: float = 100.0) -> float:
	## The result in its unit: squares, pairs or steps back (ladder_dim), the level,
	## seconds, percent right, or points on the game's own scale (the index).
	match kind(spec):
		"ladder_dim":
			return _ladder_dim(spec, raw)
		"ladder_level":
			return raw
		"seconds":
			return raw / 1000.0
		"percent_right":
			return raw * 100.0
	return index


static func _ladder_dim(spec: TaskSpec, raw: float) -> float:
	## A ladder score is the highest level passed plus part credit for the next
	## one; it reads as that level's value, in between for the part credit.
	var levels: Array = spec.data["assessment"]["levels"]
	var dim := str(unit(spec)["dimension"])
	var vals: Array = []
	for l in levels:
		vals.append(float(l[dim]))
	var below := maxf(0.0, float(vals[0]) - (float(vals[1]) - float(vals[0])))   # nothing passed
	if raw <= 0.0:
		return below
	if raw < 1.0:
		return lerpf(below, float(vals[0]), raw)
	var i := int(floor(raw))
	if i >= vals.size():
		return float(vals[vals.size() - 1])
	return lerpf(float(vals[i - 1]), float(vals[i]), raw - float(i))


static func text(spec: TaskSpec, raw: float, precise: bool = false, index: float = 100.0, top_level: int = -1) -> String:
	## The full result: "about 4 squares in a row", "4.3 squares in a row" (precise),
	## "the top level, 6 of 6", "1.04 s per correct answer", "82% right".
	## top_level: the number of levels when the row was measured (an old edition).
	var u := unit(spec)
	match kind(spec):
		"ladder_dim":
			if raw < 1.0:
				var first: Variant = (spec.data["assessment"]["levels"] as Array)[0][str(u["dimension"])]
				return "fewer than %s %s" % [_num1(float(first)), str(u["name"])]
			return "%s %s" % [_about(value(spec, raw), precise), str(u["phrase"])]
		"ladder_level":
			var top := top_level if top_level > 0 else max_level(spec)
			if raw >= float(top) - 1e-6:
				return "the top level, %d of %d" % [top, top]
			if raw < 1.0:
				return "below level 1 of %d" % top
			return "%s of %d" % [_level(raw, precise), top]
		"seconds":
			return ("%s s %s" % [seconds(raw / 1000.0), str(u["phrase"])]).strip_edges()
		"percent_right":
			return "%d%% right" % int(round(raw * 100.0))
	return ("%d %s" % [int(round(index)), str(u.get("phrase", ""))]).strip_edges()


static func short_text(spec: TaskSpec, raw: float, index: float = 100.0) -> String:
	## The result inside a sentence (mockup 6): "about 4 squares" where Profile says
	## "about 4 squares in a row". Other units read as on Profile: "level 3 of 8",
	## "1.04 s per correct answer", "82% right".
	if kind(spec) == "ladder_dim" and raw >= 1.0:
		return "%s %s" % [_about(value(spec, raw), false), str(unit(spec)["name"])]
	return text(spec, raw, false, index)


static func verdict(z: float) -> String:
	if z >= SAME_Z:
		return "better"
	if z <= -SAME_Z:
		return "worse"
	return "same"


static func compare_text(spec: TaskSpec, start_raw: float, now_raw: float, z: float, now_index: float, precise: bool = false) -> String:
	## Profile (mockup 1): "Better than your start: about 5 squares now, 4 at the
	## start", or "About the same as your start: about 4 squares" when both read
	## the same. Rounded numbers that would contradict the words (equal but better,
	## or apart but about the same) are shown with one decimal instead.
	var v := verdict(z)
	var a := _now_part(spec, now_raw, now_index, precise)
	var b := _start_part(spec, start_raw, precise)
	var reads_same := _start_part(spec, now_raw, precise) == b
	if v == "same" and reads_same:
		return "%s: %s" % [VERDICT_WORDS[v], a]
	if not precise and reads_same != (v == "same"):
		a = _now_part(spec, now_raw, now_index, true)
		b = _start_part(spec, start_raw, true)
	return "%s: %s now, %s at the start" % [VERDICT_WORDS[v], a, b]


static func _now_part(spec: TaskSpec, raw: float, index: float, precise: bool) -> String:
	match kind(spec):
		"ladder_dim":
			return "%s %s" % [_about(value(spec, raw), precise), str(unit(spec)["name"])]
		"ladder_level":
			return _level(raw, precise)
		"seconds":
			return seconds(raw / 1000.0) + " s"
		"percent_right":
			return "%d%% right" % int(round(raw * 100.0))
	return str(int(round(index)))


static func _start_part(spec: TaskSpec, raw: float, precise: bool) -> String:
	match kind(spec):
		"ladder_dim":
			return _num1(value(spec, raw)) if precise else str(int(round(value(spec, raw))))
		"ladder_level":
			return _level(raw, precise).trim_prefix("about ")
		"seconds":
			return seconds(raw / 1000.0) + " s"
		"percent_right":
			return "%d%%" % int(round(raw * 100.0))
	return "100"


static func _about(v: float, precise: bool) -> String:
	if precise:
		return _num1(v)
	if absf(v - round(v)) < 0.05:
		return str(int(round(v)))
	return "about %d" % int(round(v))


static func _level(raw: float, precise: bool) -> String:
	if precise:
		return "level " + _num1(raw)
	if absf(raw - round(raw)) < 0.05:
		return "level %d" % int(round(raw))
	return "about level %d" % int(round(raw))


static func _num1(v: float) -> String:
	var s := "%.1f" % v
	return s.trim_suffix(".0")


static func seconds(s: float) -> String:
	## Two decimals under 2 s (1.04), one up to 20 s (3.6), whole seconds above.
	## Halves round up from whole milliseconds: 845 ms is 0.85 s, as in the mockups.
	var ms := roundf(s * 10000.0) / 10.0
	var t := ""
	if ms < 2000.0:
		var c := int(floor(ms / 10.0 + 0.5))
		t = "%d.%02d" % [c / 100, c % 100]
	elif ms < 20000.0:
		var d := int(floor(ms / 100.0 + 0.5))
		t = "%d.%d" % [d / 10, d % 10]
	else:
		return str(int(floor(ms / 1000.0 + 0.5)))
	return t.rstrip("0").trim_suffix(".")
