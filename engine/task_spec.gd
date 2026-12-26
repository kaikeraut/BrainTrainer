class_name TaskSpec
extends RefCounted
## Wraps one TaskSpec JSON (schema/taskspec.schema.json). Read-only accessors
## plus the value-reference resolution described in design/03_taskspec_schema.md.

const PICTURE_GAMES := ["shown_picture", "missing_picture"]
const MINUTE_GAMES := ["shown_picture", "missing_picture", "group_it", "number_patterns", "number_estimation", "vocabulary", "analogical_reasoning", "deductive_reasoning", "quantitative_reasoning", "logical_reasoning", "tower_planning", "verbal_fluency", "prospective_memory"]

var data: Dictionary = {}
var path: String = ""
var band: String = ""   # the age band this copy was made for (with_band); "" for the spec as written


static func load_from(p: String) -> TaskSpec:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		push_error("TaskSpec: cannot open %s" % p)
		return null
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("TaskSpec: invalid JSON in %s" % p)
		return null
	var s := TaskSpec.new()
	s.data = parsed
	s.path = p
	return s


var id: String:
	get: return str(data.get("id", ""))

var version: int:
	get: return int(data.get("version", 1))

var display_name: String:
	get: return str(data.get("name", id))


func with_band(b: Dictionary) -> TaskSpec:
	## A copy of this spec for one age band (age_bands, design/03, 13 Dec): the
	## band's dimension limits, generator params, trial time and assessment settings
	## replace the spec's own. The id stays the same: progress is kept per task.
	var s := TaskSpec.new()
	s.data = data.duplicate(true)
	s.path = path
	s.band = str(b.get("id", ""))
	var dm: Dictionary = s.data["difficulty"]["dimensions"]
	var bd: Dictionary = b.get("dimensions", {})
	for k in bd:
		for f in bd[k]:
			dm[k][f] = bd[k][f]
	var gp: Dictionary = b.get("generator_params", {})
	for k in gp:
		s.data["generator"]["params"][k] = gp[k]
	if b.has("typical_trial_s"):
		s.data["metadata"]["typical_trial_s"] = b["typical_trial_s"]
	var ba: Dictionary = b.get("assessment", {})
	for k in ba:
		s.data["assessment"][k] = ba[k]
	return s


func dims() -> Dictionary:
	return data["difficulty"]["dimensions"]


func has_assessment() -> bool:
	## v2 item 4 (18 Dec): Listening has none (no_assessment), nor have Word Recall and
	## Pair Review: their first play is their starting point.
	return data.has("assessment")


func dim_label(k: String) -> String:
	return str(dims().get(k, {}).get("label", k))


func format_dim(k: String, v: Variant) -> String:
	## A setting's value as players read it (14 Dec, item 24): "0.75 s", "60°",
	## "6 in 10", "none", "3×3", or the setting's own word ("+ and −").
	var dim: Dictionary = dims().get(k, {})
	var x := float(v)
	var words: Array = dim.get("values", [])
	if not words.is_empty():
		var i := clampi(int(round((x - float(dim["min"])) / float(dim["step"]))), 0, words.size() - 1)
		return str(words[i])
	match str(dim.get("format", "")):
		"share10":
			return "none" if x <= 1e-9 else "%d\u00a0in\u00a010" % int(round(x * 10.0))   # kept on one line (mockup 7)
		"share20":
			return "none" if x <= 1e-9 else "%d\u00a0in\u00a020" % int(round(x * 20.0))
		"grid":
			return "%d×%d" % [int(x), int(x)]
		"row":
			return str(shown_number(k, v))   # round 8: the whole row, "Arrows in the row: 5, was 3"
	match str(dim.get("unit", "")):
		"ms":
			return PlainUnits.seconds(x / 1000.0) + "\u00a0s"
		"deg":
			return "%d°" % int(round(x))
	return str(int(round(x))) if absf(x - round(x)) < 1e-9 else str(snappedf(x, 0.01))


func shown_number(k: String, v: Variant) -> int:
	## A setting's value as one number for the player (round 8): format "row" counts the
	## side arrows plus the middle one, so 4 side arrows read as a row of 5.
	var n := int(round(float(v)))
	return n + 1 if str(dims().get(k, {}).get("format", "")) == "row" else n


func on_grid(k: String, v: Variant) -> Variant:
	## Round 8: a whole number of steps from min. A saved value between two steps (Flanker
	## rows of 4 or 6 before side arrows came in pairs) moves down to the easier step.
	var dim: Dictionary = dims()[k]
	if dim["type"] != "int":
		return v
	var lo := int(dim["min"])
	var st := int(dim["step"])
	if absi(st) <= 1:
		return v
	var k_steps := floori(float(int(v) - lo) / float(st) + 1e-9)
	return lo + maxi(0, k_steps) * st


func order() -> Array:
	return data["difficulty"]["order"]


func weights() -> Dictionary:
	return data["difficulty"].get("weights", {})


func training() -> Dictionary:
	return data["training"]


func generator_type() -> String:
	return str(data["generator"]["type"])


func generator_params() -> Dictionary:
	return data["generator"].get("params", {})


func default_presentation() -> Dictionary:
	for p in data["presentations"]:
		if p.get("default", false):
			return p
	return data["presentations"][0]


func typed(dim_name: String, v: Variant) -> Variant:
	## Coerce a value to the dimension's declared type (JSON gives floats).
	if dims()[dim_name]["type"] == "int":
		return int(round(float(v)))
	return snappedf(float(v), 0.000001)


func start_difficulty() -> Dictionary:
	var d := {}
	for k in dims():
		d[k] = typed(k, dims()[k]["start"])
	return d


func composite(d: Dictionary) -> float:
	## Composite difficulty index D in [0, 1] (design/04 section 1).
	var tot := 0.0
	var wsum := 0.0
	for k in dims():
		var dim: Dictionary = dims()[k]
		var w := float(weights().get(k, 1.0))
		wsum += w
		tot += w * (float(d[k]) - float(dim["min"])) / (float(dim["max"]) - float(dim["min"]))
	return tot / wsum if wsum > 0.0 else 0.0


func resolve_ms(value: Variant, d: Dictionary, item_count: int = 1) -> int:
	## int, "difficulty:<dim>" or "per_item:<ms>".
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return int(value)
	var s := str(value)
	if s.begins_with("difficulty:"):
		return int(d[s.substr(11)])
	if s.begins_with("per_item:"):
		return int(s.substr(9)) * item_count
	push_warning("TaskSpec: unresolvable ms value %s" % s)
	return 0
