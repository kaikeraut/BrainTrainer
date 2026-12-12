extends Node
## Autoload "Tasks". Loads every TaskSpec listed in tasks/manifest.json.
## A listed task whose file does not exist yet is skipped with a warning.

var specs: Dictionary = {}     # id -> TaskSpec
var order: Array[String] = []  # manifest order


func _ready() -> void:
	reload()


func reload() -> void:
	specs.clear()
	order.clear()
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/manifest.json"))
	if typeof(manifest) != TYPE_DICTIONARY:
		push_error("Tasks: manifest.json unreadable")
		return
	var missing: Array[String] = []
	for id in manifest.get("tasks", []):
		var path := "res://tasks/%s.json" % id
		if not FileAccess.file_exists(path):
			missing.append(str(id))
			continue
		var s := TaskSpec.load_from(path)
		if s:
			specs[s.id] = s
			order.append(s.id)
	if not missing.is_empty():
		print("Tasks: %d loaded; not yet available: %s" % [specs.size(), ", ".join(missing)])


func all() -> Array:
	var out: Array = []
	for id in order:
		out.append(specs[id])
	return out


func get_spec(id: String) -> TaskSpec:
	return specs.get(id)


func skill_name(skill_id: String) -> String:
	if _skills.is_empty():
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))
		if typeof(v) == TYPE_DICTIONARY:
			for s in v.get("skills", []):
				_skills[str(s["id"])] = str(s["name"])
	return _skills.get(skill_id, skill_id)

var _skills: Dictionary = {}


func primary_skills() -> Array[String]:
	## Every primary target across loaded tasks, in manifest order, no duplicates.
	var out: Array[String] = []
	for s in all():
		for sk in s.data["targets"]["primary"]:
			if not out.has(str(sk)):
				out.append(str(sk))
	return out
