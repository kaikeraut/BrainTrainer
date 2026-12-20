extends Node
## People on one phone (13 Dec decision): up to 4 people, each with their own data
## folder, an optional 4-digit passcode, a name and an age; the age sets Number
## Sprint's band. Checks the People data layer, moving a single-person install into
## person 1, the age bands, and the new pages through the real scenes (Welcome ->
## About you, Who's playing, the passcode page, Settings > People, a person's page).
## Every folder is a test folder under user://; the phone's real data is never used.
## Run: godot --headless --path . res://tests/people_test.tscn


func _ready() -> void:
	var driver := PeopleDriver.new()
	driver.name = "PeopleDriver"
	get_tree().root.add_child.call_deferred(driver)


const ErrorLog = preload("res://tests/error_log.gd")
const NumberSprintGen = preload("res://engine/generators/number_sprint.gd")


class PeopleDriver extends Node:
	var failures: Array[String] = []
	var errlog := ErrorLog.new()
	var stamp := int(Time.get_unix_time_from_system())

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append(msg)
			printerr("FAIL: " + msg)
		else:
			print("ok   " + msg)

	func _ready() -> void:
		BackNav.test_mode = true
		OS.add_logger(errlog)
		_run.call_deferred()

	func _root(tag: String) -> String:
		return "user://test_people_%s_%d" % [tag, stamp]

	func _fresh(tag: String) -> void:
		People.deactivate()
		People.set_root(_root(tag))

	# ---------------- helpers ----------------

	func _frames(n: int = 4) -> void:
		for i in n:
			await get_tree().process_frame

	func _go(path: String) -> Node:
		get_tree().change_scene_to_file(path)
		await _frames()
		return get_tree().current_scene

	func _launch() -> void:
		await _go("res://ui/launch.tscn")
		await get_tree().create_timer(1.4).timeout
		await _frames()

	func _scene() -> String:
		var cs := get_tree().current_scene
		return cs.name if cs else ""

	func _cs() -> Node:
		return get_tree().current_scene

	func _press(text: String) -> bool:
		var b := _find_button(_cs(), text)
		if b == null:
			printerr("   no button '%s' on %s" % [text, _scene()])
			return false
		b.pressed.emit()
		await _frames()
		return true

	func _press_row(title: String) -> bool:
		## A row button (nav_row) carries its title in a label inside it.
		var l := _find(_cs(), func(x): return _shown(x) and x is Label and (x as Label).text == title)
		var n: Node = l
		while n != null and not (n is Button):
			n = n.get_parent()
		if n == null:
			printerr("   no row '%s' on %s" % [title, _scene()])
			return false
		(n as Button).pressed.emit()
		await _frames()
		return true

	func _tap(node_name: String) -> bool:
		var b := _cs().find_child(node_name, true, false) as Button
		if b == null:
			printerr("   no '%s' on %s" % [node_name, _scene()])
			return false
		b.pressed.emit()
		await _frames()
		return true

	func _back() -> void:
		BackNav.go_back()
		await _frames()

	func _find(n: Node, pred: Callable) -> Node:
		if pred.call(n):
			return n
		for c in n.get_children():
			var f := _find(c, pred)
			if f != null:
				return f
		return null

	func _find_all(n: Node, pred: Callable, out: Array = []) -> Array:
		if pred.call(n):
			out.append(n)
		for c in n.get_children():
			_find_all(c, pred, out)
		return out

	func _shown(x: Node) -> bool:
		return x is CanvasItem and (x as CanvasItem).is_visible_in_tree() and not x.is_queued_for_deletion()

	func _has_text(n: Node, text: String) -> bool:
		return _find(n, func(x): return _shown(x) and ((x is Label and (x as Label).text == text) or (x is Button and (x as Button).text == text))) != null

	func _has_part(n: Node, part: String) -> bool:
		return _find(n, func(x): return _shown(x) and x is Label and (x as Label).text.contains(part)) != null

	func _find_button(n: Node, text: String) -> Button:
		return _find(n, func(x): return _shown(x) and x is Button and (x as Button).text == text) as Button

	func _edits() -> Array:
		return _find_all(_cs(), func(x): return x is LineEdit and _shown(x), [])

	func _type(e: LineEdit, text: String) -> void:
		e.text = text
		e.text_changed.emit(text)

	func _pad() -> PasscodePad:
		var pads := _find_all(_cs(), func(x): return x is PasscodePad and _shown(x), [])
		return pads[pads.size() - 1] if not pads.is_empty() else null

	func _code(code: String) -> void:
		var pad := _pad()
		if pad == null:
			printerr("   no passcode pad on " + _scene())
			return
		for ch in code:
			pad.press(ch)
		await _frames()

	func _switch() -> UISwitch:
		return _find(_cs(), func(x): return x is UISwitch and _shown(x)) as UISwitch

	func _file(path: String, text: String) -> void:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(text)
		f.close()

	func _id_of(nm: String) -> String:
		for p in People.list:
			if str(p["name"]) == nm:
				return str(p["id"])
		return ""

	func _ns() -> TaskSpec:
		return Tasks.get_spec("number_sprint")

	func _photo_checks(id: String) -> void:
		await _tap("ProfilePicture")
		check(_scene() == "ProfileScreen" and _has_text(_cs(), "Add photo"), "home avatar opens Profile with Add photo")
		await _press_row("Add photo")
		check(_scene() == "Photo" and _has_text(_cs(), "Choose from gallery"), "photo editor opens on Add photo")
		if _scene() != "Photo":
			return
		var path := People.root + "/portrait.png"
		var source := Image.create_empty(32, 32, false, Image.FORMAT_RGB8)
		source.fill(Color.ORANGE)
		source.save_png(path)
		_cs().call("_selected", path)
		await _press("Save")
		check(_scene() == "ProfileScreen" and _has_text(_cs(), "Change photo") and ProfilePhoto.for_person(id) != null, "photo Save returns to Profile and keeps the picture")
		await _tap("ProfilePicture")
		await _press("Remove photo")
		await _back()
		check(_scene() == "ProfileScreen" and ProfilePhoto.for_person(id) != null, "Android Back discards a pending removal")
		await _press_row("Change photo")
		await _press("Remove photo")
		await _press("Save")
		check(_scene() == "ProfileScreen" and _has_text(_cs(), "Add photo") and ProfilePhoto.for_person(id) == null, "saving removal returns to the initial")

	# ---------------- run ----------------

	func _run() -> void:
		errlog.take()
		_data_checks()
		_band_checks()
		_band_change_checks()
		_migration_checks()
		await _update_page_checks()
		await _flow_checks()
		await _go("res://tests/people_test.tscn")
		var errs := errlog.take()
		check(errs.is_empty(), "no engine errors along the way %s" % [errs])
		People.deactivate()
		People.set_root("user://data")
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)

	# ---------------- data ----------------

	func _data_checks() -> void:
		_fresh("data")
		People.start()
		check(People.count() == 0 and People.current_id == "" and PeopleFlow.start_path() == PeopleFlow.WELCOME, "a new phone: nobody here, Welcome comes first")
		check(Store.base_dir == "" and Store.read_all("sessions").is_empty() and Profile.level() == 1, "nobody chosen: nothing is read or written")
		check(People.name_problem("") == "Enter a name." and People.name_problem("Seventeen letters") == "Use up to 16 letters.", "name: required, up to 16 letters")
		check(People.age_problem("5") != "" and People.age_problem("6") == "" and People.age_problem("99") == "" and People.age_problem("100") != "" and People.age_problem("") != "" and People.age_problem("x9") != "", "age: 6 to 99, whole years only")
		var a := People.add("Vineet", 38, "")
		var b := People.add("Asha", 8, "4321")
		check(People.is_owner(a) and not People.is_owner(b), "the first person is the owner")
		check(People.name_problem("asha ") == "asha is already on this phone." and People.name_problem("Asha", b) == "", "names: no two the same (case ignored), except the person's own")
		var c := People.add("Kabir", 12, "")
		var d := People.add("Meera", 10, "")
		check(People.count() == 4 and not People.can_add() and People.add("Fifth", 30, "") == "", "four at most")
		var cols := {}
		for p in People.list:
			cols[int(p["color"])] = true
		check(cols.size() == 4, "each person gets their own colour")
		var raw := FileAccess.get_file_as_string(People.root + "/people.json")
		check(People.has_passcode(b) and not raw.contains("4321") and str(People.find(b)["pass_hash"]).length() == 64, "the passcode is kept as a salted hash, never the digits")
		check(People.check_passcode(b, "0000") == "wrong" and People.tries_left(b) == 4, "a wrong passcode: 4 tries left")
		for i in 3:
			People.check_passcode(b, "1111")
		check(People.check_passcode(b, "2222") == "locked" and People.locked_for(b) > 25, "five wrong tries lock that person for 30 s")
		check(People.check_passcode(b, "4321") == "locked", "the right passcode waits too while locked")
		People.find(b)["locked_until"] = int(Time.get_unix_time_from_system()) - 1
		check(People.check_passcode(b, "4321") == "ok" and People.tries_left(b) == 5, "after the wait the right passcode works and the count starts again")
		People.find(c)["locked_until"] = int(Time.get_unix_time_from_system()) + 99999
		check(People.locked_for(c) <= People.LOCK_S, "a clock that moved never locks for more than 30 s")
		People.find(c)["locked_until"] = 0
		# age counts up by itself
		var today := Time.get_date_dict_from_system()
		People.find(d)["age"] = 8
		People.find(d)["age_set_on"] = "%04d-%02d-%02d" % [int(today["year"]) - 2, int(today["month"]), int(today["day"])]
		check(People.age_of(d) == 10, "an age entered two years ago has gone up by two")
		var soon := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + 86400 * 2)
		People.find(d)["age_set_on"] = "%04d-%02d-%02d" % [int(soon["year"]) - 1, int(soon["month"]), int(soon["day"])]
		check(People.age_of(d) == 8, "not yet a full year: unchanged")
		var set_on := str(People.find(d)["age_set_on"])
		People.update(d, "Meera", 8)
		check(People.age_of(d) == 8 and str(People.find(d)["age_set_on"]) == set_on, "the same age saved again keeps counting from when it was entered")
		# each person's own folder, profile and settings
		People.activate(a)
		check(Store.base_dir == People.dir_of(a) and str(Profile.player["id"]) == a and str(Profile.player["display_name"]) == "Vineet", "choosing a person opens their own folder; rows carry their id")
		Settings.set_value("reduced_motion", true)
		Profile.add_points(600)
		Store.append("sessions", {"id": "s1", "player_id": a})
		People.activate(b)
		check(not Settings.reduced_motion() and Profile.level() == 1 and Store.read_all("sessions").is_empty(), "the next person has their own settings, level and history")
		check(People.level_of(a) == 2, "Who's playing reads the others' level from their own folder")
		People.activate(a)
		check(Settings.reduced_motion() and Profile.level() == 2 and Store.read_all("sessions").size() == 1, "back to the first person: everything as they left it")
		# removing people
		People.activate(b)
		People.remove(a)
		check(People.is_owner(b) and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(People.dir_of(a))) and People.current_id == b, "deleting the owner: their folder goes and the next person becomes the owner")
		People.remove(b)
		check(People.current_id == "" and Store.base_dir == "", "deleting the person playing: nobody is chosen")
		People.erase_all()
		check(People.count() == 0 and not FileAccess.file_exists(People.root + "/people.json") and DirAccess.get_directories_at(People.root + "/people").is_empty(), "erase all: every person, folder and the list")
		# a test's own folder is left alone
		Store.set_base_dir(_root("own"))
		People.set_root(_root("data2"))
		_file(_root("data2") + "/state.json", "{\"player\": {\"id\": \"x\", \"welcomed\": true}}")
		People.start()
		check(People.count() == 0 and FileAccess.file_exists(_root("data2") + "/state.json"), "while a test owns Store, People never moves or chooses anyone")
		Store.set_base_dir("")

	# ---------------- age bands ----------------

	func _band_checks() -> void:
		Tasks.set_age(-1)
		var base := Tasks.base_spec("number_sprint")
		check(_ns() == base and Tasks.band_of("number_sprint") == "13+", "nobody chosen: Number Sprint as written (the 13+ band)")
		check(Tasks.band_of("spatial_span") == "" and Tasks.get_spec("spatial_span") == Tasks.base_spec("spatial_span"), "other tasks have no bands")
		Tasks.set_age(7)
		var s := _ns()
		var dm := s.dims()
		check(s.band == "6-7" and int(dm["operand_max"]["max"]) == 20 and int(dm["operand_max"]["start"]) == 10 and int(dm["operations"]["max"]) == 2, "age 7: numbers up to 20, + then -")
		check(int(dm["response_window_ms"]["start"]) == 10000 and int(dm["response_window_ms"]["max"]) == 5000, "age 7: 10 s per answer, down to 5 s")
		var ad: Dictionary = s.data["assessment"]["difficulty"]
		check(int(ad["operand_max"]) == 15 and int(ad["operations"]) == 2 and int(ad["response_window_ms"]) == 8000, "age 7: check-up up to 15, + and -, 8 s")
		check(float(s.data["assessment"]["sigma_ref"]) == 600.0 and float(s.data["metadata"]["typical_trial_s"]) == 6.0, "age 7: day-to-day swing and trial time scaled to the slower pace")
		check(int(base.dims()["operand_max"]["max"]) == 99 and int(base.data["assessment"]["difficulty"]["response_window_ms"]) == 4000, "the spec as written is untouched")
		Tasks.set_age(9)
		dm = _ns().dims()
		check(_ns().band == "8-9" and int(dm["operand_max"]["max"]) == 50 and int(dm["operations"]["max"]) == 2 and int(dm["response_window_ms"]["start"]) == 8000 and int(dm["response_window_ms"]["max"]) == 4000, "age 9: up to 50, + and -, 8 s down to 4 s")
		check(int(_ns().data["assessment"]["difficulty"]["operand_max"]) == 30 and int(_ns().data["assessment"]["difficulty"]["response_window_ms"]) == 6000, "age 9: check-up up to 30, 6 s")
		Tasks.set_age(11)
		dm = _ns().dims()
		check(_ns().band == "10-12" and int(dm["operations"]["max"]) == 3 and int(_ns().generator_params()["multiply_max"]) == 10 and int(dm["response_window_ms"]["start"]) == 6000 and int(dm["response_window_ms"]["max"]) == 3000, "age 11: +, -, x with tables to 10, 6 s down to 3 s")
		Tasks.set_age(13)
		check(_ns() == base and Tasks.band_of("number_sprint") == "13+", "age 13: as written")
		Tasks.set_age(120)
		check(_ns() == base, "any adult age: as written")
		# the sums a 7-year-old and an 11-year-old see
		Tasks.set_age(7)
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var ok7 := true
		var hard7 := {"operand_max": 20, "operations": 2, "response_window_ms": 5000}
		for i in 400:
			var st: Dictionary = NumberSprintGen.generate(hard7, _ns().generator_params(), rng)
			var t := str(st["text"])
			if t.contains(" x "):
				ok7 = false
			for part in t.replace("Larger?", " ").replace("or", " ").replace("+", " ").replace("-", " ").split(" ", false):
				if part.is_valid_int() and int(part) > 20:
					ok7 = false
			if int(st["expected"]) < 0:
				ok7 = false
		check(ok7, "age 7 at its hardest: no x, no number over 20, no answer below 0 (400 items)")
		Tasks.set_age(11)
		var ok11 := true
		var saw_x := false
		for i in 400:
			var st: Dictionary = NumberSprintGen.generate({"operand_max": 99, "operations": 3, "response_window_ms": 3000}, _ns().generator_params(), rng)
			var t := str(st["text"])
			if t.contains(" x "):
				saw_x = true
				var f := t.split(" x ")
				if int(f[0]) > 10 or int(f[1]) > 10:
					ok11 = false
		check(ok11 and saw_x, "age 11 at its hardest: tables up to 10 x 10")
		Tasks.set_age(-1)

	func _band_change_checks() -> void:
		_fresh("bands")
		var k := People.add("Kid", 12, "")
		People.activate(k)
		check(Tasks.band_of("number_sprint") == "10-12", "a 12-year-old plays the 10-12 band")
		Store.append("assessments", {"id": "a1", "task_id": "number_sprint", "band": "10-12", "raw_score": 2500.0, "direction": "lower_better", "ts": "2026-12-01T10:00:00"})
		Store.append("assessments", {"id": "a0", "task_id": "number_sprint", "raw_score": 1800.0, "direction": "lower_better", "ts": "2026-11-01T10:00:00"})
		Store.append("assessments", {"id": "a2", "task_id": "spatial_span", "raw_score": 5.0, "direction": "higher_better", "ts": "2026-12-01T10:00:00"})
		Profile.record_assessment("number_sprint", {"self_index": 100.0})
		Profile.store_difficulty(_ns(), {"operand_max": 99, "operations": 3, "response_window_ms": 3000})
		var counted := Tasks.rows_in_band(Store.read_all("assessments"))
		check(Profile.assessment_status("number_sprint") == "ok" and counted.size() == 2 and not counted.any(func(r): return r["id"] == "a0"), "only rows of the current band count (a row from before bands is 13+)")
		People.update(k, "Kid", 13)
		check(Tasks.band_of("number_sprint") == "13+" and Profile.assessment_status("number_sprint") == "baseline", "a birthday into the next band: Number Sprint needs a new baseline")
		counted = Tasks.rows_in_band(Store.read_all("assessments"))
		check(counted.size() == 2 and counted.any(func(r): return r["id"] == "a0") and counted.any(func(r): return r["id"] == "a2"), "the old band's rows stay stored but no longer count; other tasks keep theirs")
		check(str(Profile.task_bands.get("number_sprint", "")) == "13+" and Store.load_json("state")["task_bands"]["number_sprint"] == "13+", "the band of the baseline is remembered")
		People.update(k, "Kid", 7)
		var d: Dictionary = Profile.difficulty_state["number_sprint"]["state"]
		check(int(d["operand_max"]) == 20 and int(d["operations"]) == 2 and int(d["response_window_ms"]) == 5000, "an age set lower keeps training inside the new band (20, + and -, 5 s)")
		var st := Profile.start_difficulty(_ns(), 0)
		check(int(st["operand_max"]) <= 20 and int(st["operations"]) <= 2 and int(st["response_window_ms"]) >= 5000, "the next run starts inside the band")
		Profile.record_assessment("number_sprint", {"self_index": 100.0})
		People.update(k, "Kid", 7)
		check(Profile.assessment_status("number_sprint") == "ok", "the same band again changes nothing")

	# ---------------- moving a single-person install ----------------

	func _migration_checks() -> void:
		var r := _root("move")
		People.deactivate()
		var state := "{\"player\": {\"id\": \"abc123\", \"display_name\": \"Vin\", \"welcomed\": true, \"created_at\": \"2026-12-12T10:00:00\"}, \"progression\": {\"xp\": 2483, \"level\": 5}, \"run_counts\": {\"number_sprint\": 4}}"
		_file(r + "/state.json", state)
		_file(r + "/settings.json", "{\"reduced_motion\": true, \"handedness\": \"left\", \"sound\": true}")
		_file(r + "/sessions.jsonl", "{\"id\": \"s1\"}\n{\"id\": \"s2\"}\n")
		_file(r + "/trials.jsonl", "{\"id\": \"t1\"}\n")
		_file(r + "/assessments.jsonl", "{\"id\": \"a1\", \"task_id\": \"number_sprint\", \"raw_score\": 1500.0, \"direction\": \"lower_better\", \"ts\": \"2026-12-12T10:00:00\"}\n")
		People.set_root(r)
		People.start()
		var p := People.find("abc123")
		check(People.count() == 1 and People.is_owner("abc123") and str(p.get("name", "")) == "Vin" and int(p.get("age", 0)) == -1, "a single-person install becomes person 1, the owner, with their id and name")
		var left := Array(DirAccess.get_files_at(r))
		check(not left.any(func(f): return f.ends_with(".jsonl") or f == "state.json" or f == "settings.json"), "nothing is left in the old place %s" % [left])
		check(FileAccess.get_file_as_string(People.dir_of("abc123") + "/sessions.jsonl") == "{\"id\": \"s1\"}\n{\"id\": \"s2\"}\n", "every file moved over unchanged")
		check(People.current_id == "abc123" and Profile.level() == 5 and Profile.run_count("number_sprint") == 4 and Settings.left_handed() and Store.read_all("trials").size() == 1, "they open straight away with their level, runs, settings and history")
		check(People.needs_setup("abc123") and PeopleFlow.start_path() == PeopleFlow.PERSON and str(People.form.get("mode", "")) == "update", "their age is asked once")
		check(Tasks.rows_in_band(Store.read_all("assessments")).size() == 1, "an adult's assessments from before bands still count")
		# a move cut short finishes on the next start, overwriting nothing
		People.deactivate()
		var r2 := _root("move2")
		_file(r2 + "/people.json", "{\"version\": 1, \"people\": [{\"id\": \"o1\", \"name\": \"Ola\", \"age\": 40, \"age_set_on\": \"2026-12-13\", \"color\": 0, \"owner\": true}]}")
		_file(r2 + "/people/o1/state.json", "{\"player\": {\"id\": \"o1\", \"welcomed\": true}, \"progression\": {\"xp\": 900, \"level\": 2}}")
		_file(r2 + "/state.json", "{\"player\": {\"id\": \"o1\", \"welcomed\": true}, \"progression\": {\"xp\": 0, \"level\": 1}}")
		_file(r2 + "/sessions.jsonl", "{\"id\": \"s9\"}\n")
		People.set_root(r2)
		People.start()
		check(FileAccess.file_exists(r2 + "/people/o1/sessions.jsonl") and not FileAccess.file_exists(r2 + "/sessions.jsonl") and Profile.level() == 2, "a move cut short finishes next time and never overwrites a moved file")
		# an install that never got past Welcome has nothing to keep
		People.deactivate()
		var r3 := _root("move3")
		_file(r3 + "/state.json", "{\"player\": {\"id\": \"zz\", \"welcomed\": false}}")
		People.set_root(r3)
		People.start()
		check(People.count() == 0 and not FileAccess.file_exists(r3 + "/state.json") and PeopleFlow.start_path() == PeopleFlow.WELCOME, "an unfinished first start: Welcome again, nothing kept")

	func _update_page_checks() -> void:
		People.deactivate()
		People.set_root(_root("move"))
		People.start()
		var pg := await _go(PeopleFlow.start_path())
		check(_scene() == "Person" and _has_text(pg, "Up to 4 people can now share this phone") and _has_text(pg, "How old are you, Vin?") and _edits().size() == 1, "after the update: the owner's age is asked (their name is kept)")
		await _press("Continue")
		check(_scene() == "Person" and _has_text(_cs(), "Enter an age in years."), "Continue needs an age")
		_type(_edits()[0], "4x5")
		check((_edits()[0] as LineEdit).text == "45", "the age box keeps digits only")
		_type(_edits()[0], "38")
		await _press("Continue")
		check(_scene() == "Main" and People.age_of("abc123") == 38 and not People.needs_setup("abc123") and Profile.level() == 5, "Continue: Home, as before, with the age saved")
		People.deactivate()
		await _launch()
		check(_scene() == "Main" and People.current_id == "abc123", "next start: one person without a passcode opens straight to Home")

	# ---------------- pages ----------------

	func _flow_checks() -> void:
		_fresh("flow")
		await _launch()
		check(_scene() == "Welcome", "a new phone: Welcome")
		await _press("Get started")
		check(_scene() == "Person" and _has_text(_cs(), "About you"), "Get started: About you, step 2")
		await _back()
		check(_scene() == "Welcome", "About you: back goes to Welcome")
		await _press("Get started")
		await _press("Start")
		check(_scene() == "Person" and _has_text(_cs(), "Enter a name.") and _has_text(_cs(), "Enter an age in years."), "Start needs a name and an age")
		var ed := _edits()
		_type(ed[0], "Vineet")
		_type(ed[1], "5")
		await _press("Start")
		check(_has_text(_cs(), "Age must be 6 to 99."), "an age under 6 is refused")
		_type(ed[1], "38")
		_switch().button_pressed = true
		await _frames()
		var chooser := _cs().find_child("ChoosePasscode", true, false) as Control
		check(chooser != null and _has_text(_cs(), "Choose a 4-digit passcode") and chooser.get_global_rect().size.is_equal_approx(get_viewport().get_visible_rect().size), "the passcode switch opens the pad over the whole screen")
		await _code("1234")
		check(_has_text(_cs(), "Enter it again"), "the passcode is entered twice")
		await _code("9999")
		check(_has_text(_cs(), "The two didn't match. Choose again."), "two different entries start again")
		await _back()
		check(_cs().find_child("ChoosePasscode", true, false) == null and not _switch().button_pressed, "back closes the pad and the switch goes off")
		_switch().button_pressed = true
		await _frames()
		await _code("1234")
		await _code("1234")
		check(_cs().find_child("ChoosePasscode", true, false) == null and _switch().button_pressed, "the same code twice: passcode on")
		await _press("Start")
		var owner := People.owner_id()
		check(_scene() == "Main" and People.count() == 1 and People.current_id == owner and People.has_passcode(owner) and str(Profile.player["display_name"]) == "Vineet" and People.age_of(owner) == 38, "Start: Vineet is the owner, with a passcode, and plays")
		check(Store.base_dir == People.dir_of(owner) and str(Store.load_json("state")["player"]["id"]) == owner, "their data goes into their own folder")

		# next start: the only person has a passcode, so Who's playing
		People.deactivate()
		await _launch()
		check(_scene() == "WhosPlaying" and _cs().find_child("Person_Vineet", true, false) != null and _cs().find_child("AddPerson", true, false) != null, "next start with a passcode: Who's playing, with Add person")
		var q := BackNav.quit_requests
		await _back()
		check(BackNav.quit_requests == q + 1 and _scene() == "WhosPlaying", "Who's playing at start: back closes the app")
		await _tap("AddPerson")
		check(_scene() == "Person" and _has_text(_cs(), "Add person"), "Add person opens the form")
		await _back()
		check(_scene() == "WhosPlaying", "Add person: back returns to Who's playing")
		await _tap("AddPerson")
		ed = _edits()
		_type(ed[0], "vineet")
		check(_has_text(_cs(), "Add vineet") and _has_part(_cs(), "If vineet forgets it, Vineet (the owner) can clear it."), "the button and the passcode note use the name being typed")
		_type(ed[1], "8")
		await _press("Add vineet")
		check(_has_text(_cs(), "vineet is already on this phone."), "a name already here is refused")
		_type(ed[0], "Asha")
		await _press("Add Asha")
		var asha := _id_of("Asha")
		check(_scene() == "Main" and People.current_id == asha and Tasks.band_of("number_sprint") == "8-9", "added from Who's playing: Asha plays, at the 8-9 band")
		await _photo_checks(asha)
		var st := await _go("res://ui/settings.tscn")
		check(_find_button(st, "Erase all data") == null and _has_part(st, "Only Vineet, the owner, can erase everyone's data."), "Settings: only the owner can erase everyone's data")
		var prof := await _go("res://ui/profile.tscn")
		check(_has_text(prof, "Asha") and _has_text(prof, "Level 1") and _find_button(prof, "Assessments") != null, "Profile: Asha's name and level head the page")
		await _press("Switch person")
		check(_scene() == "WhosPlaying", "Switch person opens Who's playing")
		await _back()
		check(_scene() == "ProfileScreen" and People.current_id == asha, "back from Switch person: Profile, still Asha")
		await _press("Switch person")
		await _tap("Person_Vineet")
		check(_scene() == "Passcode" and _has_text(_cs(), "Enter your passcode"), "a tile with a lock asks the passcode")
		await _code("0000")
		check(_has_text(_cs(), "Wrong passcode. 4 tries left."), "a wrong passcode says how many tries are left")
		await _code("1234")
		check(_scene() == "Main" and People.current_id == owner, "the right passcode: Vineet plays")

		# Settings > People, as the owner
		await _go("res://ui/settings.tscn")
		await _press_row("People")
		check(_scene() == "PeopleScreen" and _cs().find_child("Row_Vineet", true, false) != null and _cs().find_child("Row_Asha", true, false) != null and _has_text(_cs(), "2 of 4 people"), "Settings > People lists everyone")
		await _tap("Row_Asha")
		check(_scene() == "Passcode" and _has_text(_cs(), "Enter your passcode to open Asha's page."), "the owner opens someone's page with their own passcode")
		await _code("1234")
		check(_scene() == "Person" and _has_text(_cs(), "Opened by Vineet, the owner") and _find_button(_cs(), "Clear Asha's passcode") == null, "Asha's page, opened by the owner (no passcode to clear yet)")
		_switch().button_pressed = true
		await _frames()
		await _code("5678")
		await _code("5678")
		check(People.has_passcode(asha) and People.check_passcode(asha, "5678") == "ok" and _has_text(_cs(), "Passcode set."), "a passcode set on a person's page applies at once")
		check(_find_button(_cs(), "Clear Asha's passcode") != null, "the owner sees Clear Asha's passcode")
		await _press("Clear Asha's passcode")
		check(not People.has_passcode(asha) and not _switch().button_pressed and _has_text(_cs(), "Asha's passcode is cleared."), "Clear: the passcode is gone")
		ed = _edits()
		_type(ed[0], "Asha K")
		_type(ed[1], "10")
		await _press("Save")
		check(_scene() == "PeopleScreen" and People.name_of(asha) == "Asha K" and People.age_of(asha) == 10, "Save: name and age changed, back to the list")
		await _press("Add person")
		ed = _edits()
		_type(ed[0], "Meera")
		_type(ed[1], "10")
		_switch().button_pressed = true
		await _frames()
		await _code("1111")
		await _code("1111")
		await _press("Add Meera")
		var meera := _id_of("Meera")
		check(_scene() == "PeopleScreen" and People.count() == 3 and People.has_passcode(meera) and People.current_id == owner, "added from People: Meera, with a passcode; Vineet still plays")
		await _press("Add person")
		ed = _edits()
		_type(ed[0], "Kabir")
		_type(ed[1], "12")
		await _press("Add Kabir")
		check(People.count() == 4 and _find_button(_cs(), "Add person") == null and _has_text(_cs(), "4 of 4 people"), "four people: no more Add person")
		await _go(PeopleFlow.WHO)
		check(_cs().find_child("AddPerson", true, false) == null, "Who's playing: no Add tile with four people")
		await _go(PeopleFlow.PEOPLE)
		await _tap("Row_Meera")
		await _code("1234")
		await _press("Delete Meera and their progress")
		check(_has_part(_cs(), "Delete Meera and all their progress on this phone?") and _find_button(_cs(), "Keep Meera") != null, "Delete asks first")
		await _back()
		check(_scene() == "Person" and _find_button(_cs(), "Delete Meera and their progress") != null, "back cancels the Delete question first")
		await _press("Delete Meera and their progress")
		await _press("Delete")
		check(_scene() == "PeopleScreen" and People.count() == 3 and People.find(meera).is_empty() and not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(People.dir_of(meera))), "Delete: Meera and her folder are gone")
		await _back()
		check(_scene() == "SettingsScreen", "People: back goes to Settings")

		# forgot passcode, and the lock
		var kabir := _id_of("Kabir")
		People.set_passcode(kabir, "2222")
		People.deactivate()
		await _go(PeopleFlow.WHO)
		await _tap("Person_Kabir")
		await _press("Forgot passcode?")
		check(_has_part(_cs(), "Vineet, the owner, can clear it") and _find_button(_cs(), "Delete Kabir and their progress") == null, "Forgot passcode (not the owner): the owner can clear it")
		await _back()
		check(_scene() == "Passcode" and _find_button(_cs(), "Forgot passcode?") != null, "back closes the note first")
		for i in 5:
			await _code("9999")
		check(_has_part(_cs(), "Too many tries. Try again in") and _pad().locked, "five wrong tries: the pad waits 30 s")
		await _back()
		check(_scene() == "WhosPlaying", "passcode page: back returns to Who's playing")
		await _tap("Person_Vineet")
		await _press("Forgot passcode?")
		check(_find_button(_cs(), "Delete Vineet and their progress") != null, "Forgot passcode (the owner): only deleting is left")
		await _back()
		await _back()

		# the owner erases everything
		await _tap("Person_Vineet")
		await _code("1234")
		await _go("res://ui/settings.tscn")
		await _press("Erase all data")
		await _press("Erase")
		await get_tree().create_timer(1.4).timeout
		await _frames()
		check(_scene() == "Welcome" and People.count() == 0 and not FileAccess.file_exists(People.root + "/people.json"), "the owner's Erase all data: everyone gone, Welcome again")
