class_name SQLiteStore
extends RefCounted
## JSON mirrors remain available for recovery and export. SQL rows preserve order.
var db
var synced := {}
var folder := ""

func open(path: String) -> bool:
	folder = path
	if not ClassDB.class_exists("SQLite"):
		return false
	var file := path + "/avadhan.db"
	if FileAccess.file_exists(file):
		var input := FileAccess.open(file, FileAccess.READ)
		var header := input.get_buffer(16).get_string_from_ascii() if input != null else ""
		if input != null:
			input.close()
		if not header.begins_with("SQLite format 3"):
			var preserved := file + ".corrupt-" + str(Time.get_ticks_usec())
			if DirAccess.rename_absolute(file, preserved) != OK:
				return false
	db = ClassDB.instantiate("SQLite")
	db.path = path + "/avadhan.db"
	db.verbosity_level = 0
	if not db.open_db():
		db = null
		return false
	if not db.query("PRAGMA integrity_check;") or db.query_result.is_empty() or str(db.query_result[0].values()[0]) != "ok":
		db.close_db()
		db = null
		return false
	return db.query("CREATE TABLE IF NOT EXISTS records (name TEXT NOT NULL, ordinal INTEGER NOT NULL, payload TEXT NOT NULL, PRIMARY KEY(name, ordinal));")

func close() -> void:
	if db != null:
		db.close_db()
	db = null
	synced.clear()

func sync(name: String, rows: Array) -> bool:
	if db == null:
		return false
	if synced.has(name):
		return true
	if not db.query("BEGIN IMMEDIATE;"):
		return false
	var ok: bool = db.query_with_bindings("DELETE FROM records WHERE name = ?;", [name])
	for i in rows.size():
		if not ok:
			break
		ok = db.query_with_bindings("INSERT INTO records VALUES (?, ?, ?);", [name, i, JSON.stringify(rows[i])])
	if ok:
		ok = db.query_with_bindings("SELECT payload FROM records WHERE name = ? ORDER BY ordinal;", [name])
		if ok:
			var saved: Array = db.query_result
			ok = saved.size() == rows.size()
			for i in saved.size():
				if not ok:
					break
				ok = JSON.parse_string(saved[i].payload) == JSON.parse_string(JSON.stringify(rows[i]))
	if not ok:
		db.query("ROLLBACK;")
		return false
	if not db.query("COMMIT;"):
		return false
	synced[name] = rows.size()
	return true

func append(name: String, row: Dictionary) -> bool:
	if db == null or not synced.has(name):
		return false
	var ok: bool = db.query_with_bindings("INSERT INTO records VALUES (?, ?, ?);", [name, synced[name], JSON.stringify(row)])
	if ok:
		synced[name] = int(synced[name]) + 1
	return ok

func rows(name: String) -> Array:
	if db == null or not synced.has(name) or not db.query_with_bindings("SELECT payload FROM records WHERE name = ? ORDER BY ordinal;", [name]):
		return []
	var out := []
	for record in db.query_result:
		out.append(JSON.parse_string(record.payload))
	return out


func existing(name: String) -> Array:
	if db == null or not db.query_with_bindings("SELECT payload FROM records WHERE name = ? ORDER BY ordinal;", [name]):
		return []
	var out := []
	for record in db.query_result:
		out.append(JSON.parse_string(record.payload))
	return out
