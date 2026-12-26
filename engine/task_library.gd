extends Node
## Autoload "Tasks". Loads every TaskSpec listed in tasks/manifest.json.
## A listed task whose file does not exist yet is skipped with a warning.
## 13 Dec: a task with age_bands (Number Sprint) is served as the copy for the age
## of the person playing (set_age, from People). Age -1 (nobody, tests) or an age
## outside every band gets the default band, which is the spec as written.
## v2 item 2 (17 Dec): the manifest's "session_only" games (Word Recall) are played only
## inside Start sessions, by the session itself. They load like the others (get_spec) and
## show where scores show (scored(): Profile, Reports, Home's week, their own page), but
## all() leaves them out, so no list of games to play has them: Games, Choose games,
## planning, assessments, tips, achievements.
## v2 item 3 (18 Dec): the manifest's "daily" games (Pair Review) are played once a day, by
## the session itself. They are on the Games list (games()) and show where scores show
## (scored()), but all() leaves them out too: Choose games, planning, assessments, tips.

var specs: Dictionary = {}     # id -> TaskSpec
var order: Array[String] = []  # manifest order
var session_only: Array[String] = []   # v2 item 2: games played only inside Start sessions
## Standalone activities appear on Games and Reports, outside timed training plans.
var standalone: Array[String] = []
var daily: Array[String] = []   # v2 item 3: games played once a day (Pair Review)
var age := -1
var _banded: Dictionary = {}   # id -> TaskSpec for the current age band
var _band: Dictionary = {}     # id -> current band id (tasks with age_bands only)


func _ready() -> void:
	reload()


func reload() -> void:
	specs.clear()
	order.clear()
	session_only.clear()
	daily.clear()
	standalone.clear()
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
	for id in manifest.get("session_only", []):
		var s := TaskSpec.load_from("res://tasks/%s.json" % id)
		if s:
			specs[s.id] = s
			session_only.append(s.id)
	for id in manifest.get("daily", []):
		var s := TaskSpec.load_from("res://tasks/%s.json" % id)
		if s:
			specs[s.id] = s
			daily.append(s.id)
	for id in manifest.get("standalone", []):
		var spec := TaskSpec.load_from("res://tasks/%s.json" % id)
		if spec:
			specs[spec.id] = spec
			standalone.append(spec.id)
	if not missing.is_empty():
		print("Tasks: %d loaded; not yet available: %s" % [specs.size(), ", ".join(missing)])
	_apply_age()


func all() -> Array:
	var out: Array = []
	for id in order:
		out.append(_banded.get(id, specs[id]))
	return out


func games() -> Array:
	## The games on the Games list (v2 item 3): all() and then the daily games.
	var out := all()
	for id in daily + standalone:
		out.append(specs[id])
	return out


func scored() -> Array:
	## The games whose scores show (v2 item 2): games() and then the session_only games.
	var out := games()
	for id in session_only:
		out.append(specs[id])
	return out


func is_session_only(id: String) -> bool:
	return session_only.has(id)


func is_daily(id: String) -> bool:
	return daily.has(id)


func get_spec(id: String) -> TaskSpec:
	return _banded.get(id, specs.get(id))


func base_spec(id: String) -> TaskSpec:
	## The spec as written, whatever the age.
	return specs.get(id)


func set_age(a: int) -> void:
	age = a
	_apply_age()


func _apply_age() -> void:
	_banded.clear()
	_band.clear()
	for id in order:
		var s: TaskSpec = specs[id]
		if (s.data.get("age_bands", []) as Array).is_empty():
			continue
		var b := band_for(s, age)
		_band[id] = str(b.get("id", ""))
		if not bool(b.get("default", false)):
			_banded[id] = s.with_band(b)


static func band_for(s: TaskSpec, a: int) -> Dictionary:
	## The band whose ages include a, else the default band.
	var fallback := {}
	for b in s.data.get("age_bands", []):
		if bool(b.get("default", false)):
			fallback = b
		if a >= int(b["min_age"]) and a <= int(b["max_age"]):
			return b
	return fallback


func band_of(id: String) -> String:
	## The current band of a task: its age band (age_bands, 13 Dec), or its
	## assessment edition (14 Dec: Mental Rotation's harder levels set a new
	## starting point, so rows from the first edition stop counting); "" for
	## every other task. Rows are stamped with it and only its rows count.
	if _band.has(id):
		return str(_band[id])
	var s: TaskSpec = specs.get(id)
	return str(s.data.get("assessment", {}).get("edition", "")) if s else ""


func default_band(id: String) -> String:
	var s: TaskSpec = specs.get(id)
	if s == null:
		return ""
	for b in s.data.get("age_bands", []):
		if bool(b.get("default", false)):
			return str(b["id"])
	return ""


func rows_in_band(rows: Array) -> Array:
	## Assessment rows that count now. For a task with age bands only the current
	## band's rows count (13 Dec: a new band starts a new baseline); rows from before
	## 13 Dec carry no band and belong to the default band.
	return rows.filter(func(r):
		var tid := str(r.get("task_id", ""))
		var cur := band_of(tid)
		return cur == "" or str(r.get("band", default_band(tid))) == cur)


func rows_outside_band(rows: Array) -> Array:
	## The rows that no longer count (another age band, an earlier edition):
	## Reports keeps them on the chart, greyed.
	return rows.filter(func(r):
		var tid := str(r.get("task_id", ""))
		var cur := band_of(tid)
		return cur != "" and str(r.get("band", default_band(tid))) != cur)


func skill_name(skill_id: String) -> String:
	## The name players see: the approved one from the skill texts (14 Dec:
	## "Pattern Recognition & Reasoning"), else the design document's.
	var t := skill_text(skill_id)
	if not t.is_empty():
		return str(t["name"])
	if _skills.is_empty():
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://data/skills.json"))
		if typeof(v) == TYPE_DICTIONARY:
			for s in v.get("skills", []):
				_skills[str(s["id"])] = str(s["name"])
	return _skills.get(skill_id, skill_id)

var _skills: Dictionary = {}
var _texts: Dictionary = {}


func _load_texts() -> void:
	if _texts.is_empty():
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://data/skill_texts.json"))
		_texts = v if typeof(v) == TYPE_DICTIONARY else {"skills": {}, "groups": []}


func skill_text(skill_id: String) -> Dictionary:
	## The approved texts of a skill a game measures directly (14 Dec, mockup 8):
	## {name, one_line, what, why, where [5], in_avadhan}; {} for other skills.
	_load_texts()
	return _texts["skills"].get(skill_id, {})


func skill_groups() -> Array:
	## [{name, skills: [id]}] in the approved order: Memory, Attention, ...
	_load_texts()
	return _texts.get("groups", [])


func primary_skills() -> Array[String]:
	## Every primary target across loaded tasks, in manifest order, no duplicates.
	var out: Array[String] = []
	for s in all():
		for sk in s.data["targets"]["primary"]:
			if not out.has(str(sk)):
				out.append(str(sk))
	return out
