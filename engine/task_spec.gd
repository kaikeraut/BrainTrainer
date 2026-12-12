class_name TaskSpec
extends RefCounted
## Wraps one TaskSpec JSON (schema/taskspec.schema.json). Read-only accessors
## plus the value-reference resolution described in design/03_taskspec_schema.md.

var data: Dictionary = {}
var path: String = ""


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


func dims() -> Dictionary:
	return data["difficulty"]["dimensions"]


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
