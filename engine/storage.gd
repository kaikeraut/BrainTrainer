extends Node
## Autoload "Store". SQLite-backed local history with JSON recovery mirrors.
## Migration is transactional, preserves row order and validates every payload.
## State writes replace a completed temporary file atomically.
## 13 Dec: base_dir is the folder of the person playing (People.activate). It is ""
## while nobody is chosen (Who's playing): then nothing is read or written.

var base_dir := ""
var sqlite: SQLiteStore


func _ready() -> void:
	_ensure_dir()


func set_base_dir(p: String) -> void:
	if sqlite != null:
		sqlite.close()
	sqlite = null
	base_dir = p
	_ensure_dir()
	if base_dir != "":
		var candidate := SQLiteStore.new()
		if candidate.open(base_dir):
			sqlite = candidate


func _ensure_dir() -> void:
	if base_dir != "":
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base_dir))


func abs_path() -> String:
	return ProjectSettings.globalize_path(base_dir) if base_dir != "" else ""


func append(table: String, row: Dictionary) -> void:
	if base_dir == "":
		return
	if sqlite != null:
		read_all(table)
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
	if sqlite != null and not sqlite.append(table, row):
		sqlite.close()
		sqlite = null


func read_all(table: String) -> Array:
	var p := "%s/%s.jsonl" % [base_dir, table]
	var out: Array = []
	if sqlite != null and sqlite.synced.has(table):
		return sqlite.rows(table)
	if base_dir == "" or not FileAccess.file_exists(p):
		if sqlite != null:
			var recovered := sqlite.existing(table)
			if not recovered.is_empty():
				var mirror := FileAccess.open(p, FileAccess.WRITE)
				if mirror != null:
					for row in recovered:
						mirror.store_line(JSON.stringify(row))
					mirror.close()
				sqlite.synced[table] = recovered.size()
				return recovered
			sqlite.sync(table, [])
		return out
	var f := FileAccess.open(p, FileAccess.READ)
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() == "":
			continue
		var v = JSON.parse_string(line)
		if typeof(v) == TYPE_DICTIONARY:
			out.append(v)
	if sqlite != null:
		if sqlite.sync(table, out):
			return sqlite.rows(table)
		sqlite.close()
		sqlite = null
	return out


func erase_all() -> void:
	## Deletes every table and state file in base_dir (tests and tools; the app
	## erases people through People.remove and People.erase_all).
	if base_dir == "":
		return
	if sqlite != null:
		sqlite.close()
		sqlite = null
	var d := DirAccess.open(base_dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".jsonl") or f.ends_with(".json") or f.ends_with(".json.pending") or f.begins_with("avadhan.db.corrupt-") or f in ["avadhan.db", "avadhan.db-wal", "avadhan.db-shm"]:
			d.remove(f)


func save_json(name: String, value: Dictionary) -> void:
	if base_dir == "":
		return
	var path := "%s/%s.json" % [base_dir, name]
	var pending := path + ".pending"
	var f := FileAccess.open(pending, FileAccess.WRITE)
	if f == null:
		push_error("Store: cannot write " + pending)
		return
	f.store_string(JSON.stringify(value, "  "))
	f.flush()
	var error := f.get_error()
	f.close()
	if error != OK or DirAccess.rename_absolute(pending, path) != OK:
		push_error("Store: cannot finish saving " + path)
		return
	if sqlite != null:
		sqlite.synced.erase("@" + name)
		if not sqlite.sync("@" + name, [value]):
			sqlite.close()
			sqlite = null


func load_json(name: String) -> Dictionary:
	if base_dir == "":
		return {}
	var path := "%s/%s.json" % [base_dir, name]
	var v = null
	if FileAccess.file_exists(path):
		var parsed := JSON.new()
		if parsed.parse(FileAccess.get_file_as_string(path)) == OK:
			v = parsed.data
	if typeof(v) != TYPE_DICTIONARY:
		if sqlite != null:
			var recovered := sqlite.existing("@" + name)
			if recovered.size() == 1 and recovered[0] is Dictionary:
				save_json(name, recovered[0])
				return recovered[0]
		return {}
	if sqlite != null and sqlite.sync("@" + name, [v]):
		var saved := sqlite.rows("@" + name)
		if saved.size() == 1:
			return saved[0]
	return v


static func now() -> String:
	return Time.get_datetime_string_from_system(true, true)


static func uuid() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var hex := ""
	for i in 16:
		hex += "%02x" % rng.randi_range(0, 255)
	return hex
