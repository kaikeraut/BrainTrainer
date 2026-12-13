extends Node
## Autoload "Store". Local-only storage (design/06). Phase 2 backend: one JSON Lines
## file per table under base_dir, plus state.json. The SQLite backend (design/05)
## replaces this class behind the same four calls.

var base_dir := "user://data"


func _ready() -> void:
	_ensure_dir()


func set_base_dir(p: String) -> void:
	base_dir = p
	_ensure_dir()


func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))


func abs_path() -> String:
	return ProjectSettings.globalize_path(base_dir)


func append(table: String, row: Dictionary) -> void:
	var p := "%s/%s.jsonl" % [base_dir, table]
	var f: FileAccess
	if FileAccess.file_exists(p):
		f = FileAccess.open(p, FileAccess.READ_WRITE)
		f.seek_end()
	else:
		f = FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		push_error("Store: cannot write %s" % p)
		return
	f.store_line(JSON.stringify(row))
	f.close()


func read_all(table: String) -> Array:
	var p := "%s/%s.jsonl" % [base_dir, table]
	var out: Array = []
	if not FileAccess.file_exists(p):
		return out
	var f := FileAccess.open(p, FileAccess.READ)
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "":
			continue
		var v = JSON.parse_string(line)
		if typeof(v) == TYPE_DICTIONARY:
			out.append(v)
	return out


func erase_all() -> void:
	## Settings > Erase all data: deletes every table and state file in base_dir.
	var d := DirAccess.open(base_dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".jsonl") or f.ends_with(".json"):
			d.remove(f)


func save_json(name: String, value: Dictionary) -> void:
	var f := FileAccess.open("%s/%s.json" % [base_dir, name], FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(value, "  "))


func load_json(name: String) -> Dictionary:
	var p := "%s/%s.json" % [base_dir, name]
	if not FileAccess.file_exists(p):
		return {}
	var v = JSON.parse_string(FileAccess.get_file_as_string(p))
	return v if typeof(v) == TYPE_DICTIONARY else {}


static func now() -> String:
	return Time.get_datetime_string_from_system(true, true)


static func uuid() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hex := ""
	for i in 16:
		hex += "%02x" % rng.randi_range(0, 255)
	return hex
