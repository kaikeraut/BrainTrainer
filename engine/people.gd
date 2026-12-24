extends Node
## Autoload "People" (13 Dec decision, scope change log): up to 4 people share one
## phone. Each person has their own data folder, people/<id>/ under the data root,
## holding their tables, state.json and settings.json, so progress, settings and
## baselines never mix. people.json in the root lists them: name, age, colour,
## owner, an optional 4-digit passcode (a salted hash, never the digits) and the
## wrong tries. The first person is the owner: only they erase everyone's data and
## clear someone else's forgotten passcode. Nothing leaves the phone.
## start() runs from the launch screen. It moves a single-person install (before
## 13 Dec the files sat straight in the data root) into person 1, the owner, whose
## age is then asked once. Tests leave it alone and point Store at a folder.
## The age sets Number Sprint's band (Tasks.set_age, tasks/number_sprint.json).

const MAX_PEOPLE := 4
const MIN_AGE := 6
const MAX_AGE := 99
const NAME_MAX := 16
const MAX_TRIES := 5
const LOCK_S := 30
const HASH_ROUNDS := 1000
const COLORS := [Color("#5EEAD4"), Color("#F5B454"), Color("#8AB4F8"), Color("#C4A7FF")]

var root := "user://data"
var list: Array = []                 # people, in the order they were added
var current_id := ""                 # "" until someone is chosen (Who's playing)
var form: Dictionary = {}            # for the person page: {mode, id, back}
var pass_request: Dictionary = {}    # for the passcode page: {id, purpose, target, back}


# ---------------- start and choose ----------------

func start() -> void:
	## Launch: read the list, finish moving a single-person install, and choose the
	## only person when there is one without a passcode.
	if not managing():
		return
	_load()
	_migrate()
	if current_id != "" and find(current_id).is_empty():
		deactivate()
	if current_id == "" and list.size() == 1 and not has_passcode(str(list[0]["id"])):
		activate(str(list[0]["id"]))


func managing() -> bool:
	## False while a test or tool has pointed Store at a folder of its own: then the
	## people on this phone are left alone.
	return Store.base_dir == "" or Store.base_dir.begins_with(root + "/")


func set_root(p: String) -> void:
	## Tests: a people root of their own.
	root = p
	current_id = ""
	_load()


func activate(id: String) -> void:
	## Make this person the one playing: their folder, profile, settings and age band.
	var p := find(id)
	if p.is_empty():
		return
	current_id = id
	Store.set_base_dir(dir_of(id))
	Profile.reload()   # a new folder gets a fresh player record
	var pl: Dictionary = Profile.player
	var changed := false
	if str(pl.get("id", "")) != id:
		pl["id"] = id   # rows carry the person's id
		changed = true
	if str(pl.get("display_name", "")) != str(p.get("name", "")):
		pl["display_name"] = str(p.get("name", ""))
		changed = true
	if not bool(pl.get("welcomed", false)):
		pl["welcomed"] = true
		changed = true
	if changed:
		Profile.save_state()
	Settings.load_state()
	_apply_age()


func deactivate() -> void:
	## Nobody playing (Who's playing at start, a deleted person): nothing is written.
	current_id = ""
	Store.set_base_dir("")
	Profile.reload()
	Settings.load_state()
	Tasks.set_age(-1)


func _apply_age() -> void:
	Tasks.set_age(age_of(current_id) if current_id != "" else -1)
	Profile.check_age_bands()


# ---------------- reading ----------------

func find(id: String) -> Dictionary:
	## The person's record itself (changes to it are saved by the calls below).
	for p in list:
		if str(p.get("id", "")) == id:
			return p
	return {}


func current() -> Dictionary:
	return find(current_id)


func count() -> int:
	return list.size()


func can_add() -> bool:
	return list.size() < MAX_PEOPLE


func owner_id() -> String:
	for p in list:
		if bool(p.get("owner", false)):
			return str(p["id"])
	return ""


func owner_name() -> String:
	return str(find(owner_id()).get("name", ""))


func is_owner(id: String = current_id) -> bool:
	## Tests and older single-person code paths have nobody chosen: that one local
	## player is the owner of their phone.
	if id == "":
		return true
	return bool(find(id).get("owner", false))


func name_of(id: String) -> String:
	return str(find(id).get("name", ""))


func color_of(id: String) -> Color:
	var p := find(id)
	if p.is_empty():
		return COLORS[0]
	return COLORS[clampi(int(p.get("color", 0)), 0, COLORS.size() - 1)]


func age_of(id: String) -> int:
	## The age entered, plus one for every year since it was entered (-1: not asked yet).
	var p := find(id)
	var a := int(p.get("age", -1))
	if a < 0:
		return -1
	return a + years_since(str(p.get("age_set_on", "")))


func next_color() -> Color:
	## The colour a person added now would get.
	var used: Array = []
	for p in list:
		used.append(int(p.get("color", 0)))
	for i in COLORS.size():
		if not used.has(i):
			return COLORS[i]
	return COLORS[COLORS.size() - 1]


func needs_setup(id: String) -> bool:
	## A person moved over from a single-person install: their age (and a name, if
	## they never gave one) is asked once.
	var p := find(id)
	return not p.is_empty() and (int(p.get("age", -1)) < 0 or str(p.get("name", "")).strip_edges() == "")


func level_of(id: String) -> int:
	if id == current_id:
		return Profile.level()
	var path := "%s/state.json" % dir_of(id)
	if not FileAccess.file_exists(path):
		return 1
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(v) != TYPE_DICTIONARY:
		return 1
	var progress: Dictionary = v.get("progression", {})
	Levels.migrate(progress)
	return int(progress.level)


func dir_of(id: String) -> String:
	return "%s/people/%s" % [root, id]


static func years_since(day: String) -> int:
	## Whole years from a "YYYY-MM-DD" date to today.
	if day.length() < 10:
		return 0
	var t := Time.get_date_dict_from_system()
	var y := int(day.substr(0, 4))
	var m := int(day.substr(5, 2))
	var d := int(day.substr(8, 2))
	var n := int(t["year"]) - y
	if int(t["month"]) < m or (int(t["month"]) == m and int(t["day"]) < d):
		n -= 1
	return maxi(0, n)


static func today() -> String:
	return Time.get_date_string_from_system()


# ---------------- checks for the forms ----------------

func name_problem(name: String, except_id: String = "") -> String:
	var n := name.strip_edges()
	if n == "":
		return "Enter a name."
	if n.length() > NAME_MAX:
		return "Use up to %d letters." % NAME_MAX
	for p in list:
		if str(p.get("id", "")) != except_id and str(p.get("name", "")).strip_edges().to_lower() == n.to_lower():
			return "%s is already on this phone." % n
	return ""


static func age_problem(text: String) -> String:
	var t := text.strip_edges()
	if t == "" or not t.is_valid_int():
		return "Enter an age in years."
	var a := int(t)
	if a < MIN_AGE or a > MAX_AGE:
		return "Age must be %d to %d." % [MIN_AGE, MAX_AGE]
	return ""


# ---------------- changes ----------------

func add(name: String, age: int, code: String = "") -> String:
	## A new person; the first one is the owner. Returns their id ("" when 4 are here).
	if not can_add():
		return ""
	var used: Array = []
	for p in list:
		used.append(int(p.get("color", 0)))
	var color := 0
	while used.has(color) and color < COLORS.size() - 1:
		color += 1
	var id := Store.uuid()
	var p := {
		"id": id, "name": name.strip_edges(), "age": age, "age_set_on": today(),
		"color": color, "owner": list.is_empty(), "created_at": Store.now(),
		"pass_salt": "", "pass_hash": "", "fails": 0, "locked_until": 0,
	}
	if code != "":
		_set_hash(p, code)
	list.append(p)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_of(id)))
	_save()
	return id


func update(id: String, name: String, age: int) -> void:
	## Name and age from the person page. An unchanged age keeps counting up from
	## when it was first entered.
	var p := find(id)
	if p.is_empty():
		return
	p["name"] = name.strip_edges()
	if age != age_of(id):
		p["age"] = age
		p["age_set_on"] = today()
	_save()
	if id == current_id:
		Profile.player["display_name"] = p["name"]
		Profile.save_state()
		_apply_age()


func remove(id: String) -> void:
	## Deletes a person and their folder. The owner's role passes to the next person.
	var at := -1
	for i in list.size():
		if str(list[i].get("id", "")) == id:
			at = i
	if at < 0:
		return
	var was_owner := bool(list[at].get("owner", false))
	list.remove_at(at)
	if was_owner and not list.is_empty():
		list[0]["owner"] = true
	if id == current_id:
		deactivate()
	_delete_dir(dir_of(id))
	if list.is_empty():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path("people.json")))
	else:
		_save()


func erase_all() -> void:
	## Settings > Erase all data (the owner): every person, their folders and the list.
	if not managing():
		Store.erase_all()   # a test's own folder: only that
		Profile.reset_for_test()
		Settings.load_state()
		return
	deactivate()
	for p in list:
		_delete_dir(dir_of(str(p["id"])))
	list = []
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path("people.json")))
	for f in _old_files():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(f)))


# ---------------- passcode ----------------

func has_passcode(id: String) -> bool:
	return str(find(id).get("pass_hash", "")) != ""


func set_passcode(id: String, code: String) -> void:
	## code "" removes it. Wrong tries start again either way.
	var p := find(id)
	if p.is_empty():
		return
	if code == "":
		p["pass_salt"] = ""
		p["pass_hash"] = ""
	else:
		_set_hash(p, code)
	p["fails"] = 0
	p["locked_until"] = 0
	_save()


func check_passcode(id: String, code: String) -> String:
	## "ok", "wrong" or "locked". Five wrong tries in a row lock that person for 30 s.
	var p := find(id)
	if p.is_empty():
		return "wrong"
	if locked_for(id) > 0:
		return "locked"
	if _hash(str(p.get("pass_salt", "")), code) == str(p.get("pass_hash", "")):
		p["fails"] = 0
		p["locked_until"] = 0
		_save()
		return "ok"
	p["fails"] = int(p.get("fails", 0)) + 1
	var out := "wrong"
	if int(p["fails"]) >= MAX_TRIES:
		p["fails"] = 0
		p["locked_until"] = int(Time.get_unix_time_from_system()) + LOCK_S
		out = "locked"
	_save()
	return out


func tries_left(id: String) -> int:
	return MAX_TRIES - int(find(id).get("fails", 0))


func locked_for(id: String) -> int:
	## Seconds until this person can try again (never more than LOCK_S, even if the clock moved).
	var left := int(find(id).get("locked_until", 0)) - int(Time.get_unix_time_from_system())
	return clampi(left, 0, LOCK_S)


func _set_hash(p: Dictionary, code: String) -> void:
	var salt := Store.uuid()
	p["pass_salt"] = salt
	p["pass_hash"] = _hash(salt, code)


static func _hash(salt: String, code: String) -> String:
	var h := (salt + ":" + code).sha256_text()
	for i in HASH_ROUNDS - 1:
		h = (salt + h).sha256_text()
	return h


# ---------------- files ----------------

func _path(name: String) -> String:
	return "%s/%s" % [root, name]


func _load() -> void:
	list = []
	var path := _path("people.json")
	if not FileAccess.file_exists(path):
		return
	var v = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(v) != TYPE_DICTIONARY:
		push_error("People: people.json unreadable")
		return
	for p in v.get("people", []):
		if typeof(p) == TYPE_DICTIONARY and str(p.get("id", "")) != "":
			list.append(p)
	if not list.is_empty() and owner_id() == "":
		list[0]["owner"] = true


func _save() -> void:
	## Written to a temporary file first, then renamed over the list: a cut-off
	## write never leaves a broken list.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root))
	var tmp := _path("people.json.tmp")
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("People: cannot write %s" % tmp)
		return
	f.store_string(JSON.stringify({"version": 1, "people": list}, "  "))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(_path("people.json")))


func _old_files() -> PackedStringArray:
	## Data files of a single-person install, straight in the data root.
	var out := PackedStringArray()
	var d := DirAccess.open(root)
	if d == null:
		return out
	for f in d.get_files():
		if f.ends_with(".jsonl") or f == "state.json" or f == "settings.json":
			out.append(f)
	return out


func _migrate() -> void:
	## Before 13 Dec one person's files sat in the data root. They become person 1,
	## the owner, keeping their player id, name and every row. The list is written
	## first and files are only moved, never overwritten, so a move cut short by a
	## closed app finishes on the next start.
	var files := _old_files()
	if files.is_empty():
		return
	var oid := owner_id()
	if oid == "":
		var st = JSON.parse_string(FileAccess.get_file_as_string(_path("state.json"))) if files.has("state.json") else null
		var player: Dictionary = st.get("player", {}) if typeof(st) == TYPE_DICTIONARY else {}
		var tables := false
		for f in files:
			tables = tables or f.ends_with(".jsonl")
		if not bool(player.get("welcomed", false)) and not tables:
			for f in files:   # an install that never got past Welcome: nothing to keep
				DirAccess.remove_absolute(ProjectSettings.globalize_path(_path(f)))
			return
		oid = str(player.get("id", ""))
		if oid == "":
			oid = Store.uuid()
		list.append({
			"id": oid, "name": str(player.get("display_name", "")).strip_edges(), "age": -1, "age_set_on": "",
			"color": 0, "owner": true, "created_at": str(player.get("created_at", Store.now())),
			"pass_salt": "", "pass_hash": "", "fails": 0, "locked_until": 0, "moved_from_single": true,
		})
		_save()
	var dest := dir_of(oid)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dest))
	for f in files:
		var to := "%s/%s" % [dest, f]
		if FileAccess.file_exists(to):
			continue
		var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(_path(f)), ProjectSettings.globalize_path(to))
		if err != OK:
			push_error("People: cannot move %s (%d)" % [f, err])


static func _delete_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for sub in d.get_directories():
		_delete_dir("%s/%s" % [path, sub])
	for f in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
