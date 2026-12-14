extends Node
## Dev tool, not a test: renders screens and saves PNGs to user://shots/.
## Run WITHOUT --headless:  godot --path . --resolution 450x800 res://tests/screenshot_tool.tscn
## MG_SHOTS: comma list of ui screen names (launch, welcome, main, profile, assess,
## reports, settings, about, games, summary), "summary_free" (the summary after a
## replay), "flow" (a real training session in a scratch
## data folder: the opening baseline part and its part-done page, then instructions,
## stimulus, feedback, confidence, round break, task complete), "replay" (Stroop
## played from Games: instructions with the grey sample, a grey word, a tap on grey,
## the round page with Another round / Done, and the End session? sheet that back
## opens during a game), "people" (13 Dec: Who's playing, the passcode page, People,
## Add person, a person's page opened by the owner, the one-time questions after
## the update and About you, for three sample people in a scratch folder)
## and/or task:<task_id> entries, which start an assessment of that task and capture
## the instructions overlay and the first stimulus with its options. Default: all.

func _ready() -> void:
	BackNav.pause_on_leave = false   # the window losing focus must not pause a game being captured
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	var which := OS.get_environment("MG_SHOTS")
	var names: Array = ["flow", "replay", "people", "launch", "welcome", "main", "profile", "assess", "reports", "settings", "about", "games", "summary", "summary_free"] if which == "" else Array(which.split(","))
	for n in names:
		if str(n).begins_with("task:"):
			await _task_shots(str(n).substr(5))
			continue
		if n == "flow":
			await _flow_shots()
			continue
		if n == "replay":
			await _replay_shots()
			continue
		if n == "people":
			await _people_shots()
			continue
		if n == "summary" and Profile.last_session_summary.is_empty():
			Profile.last_session_summary = _sample_summary()
		if n == "summary_free":
			Profile.last_session_summary = _sample_free_summary()
		var scene: Node = load("res://ui/%s.tscn" % ("summary" if n == "summary_free" else n)).instantiate()
		get_tree().root.add_child(scene)   # under the window, so the root theme applies
		await _settle()
		_save(str(n))
		scene.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)


func _task_shots(task_id: String) -> void:
	Store.set_base_dir("user://shots_tmp")
	Profile.reset_for_test()
	Profile.pending_session = {"mode": "assessment", "task_id": task_id}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	get_tree().root.add_child(scene)   # under the window, so the root theme applies
	var pres: Node = null
	var t := 0.0
	while pres == null and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		pres = get_tree().get_first_node_in_group("presentation")
	if pres == null:
		print("no presentation for ", task_id)
		scene.queue_free()
		return
	t = 0.0
	while not (pres.overlay and pres.overlay.visible) and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _settle()
	_save(task_id + "_overlay")
	if pres.overlay and pres.overlay.visible:
		pres.overlay_button.pressed.emit()
	t = 0.0
	while not (pres.has_method("is_accepting") and pres.is_accepting()) and t < 15.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await get_tree().create_timer(0.15).timeout
	_save(task_id + "_stimulus")
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame
	await get_tree().process_frame


func _flow_shots() -> void:
	## Plays the first tasks of a 5-minute training session with correct answers
	## and saves each page once. A new player's session opens with a baseline part
	## (3 trials here): flow_part_start, flow_part_stimulus, flow_part_next_part_now
	## (then "Later"); then flow_start, flow_stimulus, flow_feedback,
	## flow_confidence, flow_next_round, flow_next_task.
	Store.set_base_dir("user://shots_tmp")
	Store.erase_all()
	Profile.reset_for_test()
	# 10 minutes, so a core task has a round break even with only the 3 starting tasks
	Profile.pending_session = {"duration_s": 600, "alertness": 2, "mood": 2}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	get_tree().root.add_child(scene)   # under the window, so the root theme applies
	var got := {}
	var runner: Node = null
	var box := {"expected": null, "has": false}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 240000 and not got.has("flow_next_round"):
		await get_tree().process_frame
		var r := get_tree().get_first_node_in_group("task_runner")
		if r != runner and r != null:
			runner = r
			if r.mode == "assessment":
				r.trials_override = 3
			r.trial_stimulus.connect(func(_id, _i, stim): box["expected"] = stim["expected"]; box["has"] = true)
		if runner == null or not is_instance_valid(runner):
			continue
		var pres = runner.presentation
		if not is_instance_valid(pres):
			continue
		var pre := "flow_part_" if runner.mode == "assessment" else "flow_"
		if pres.conf_panel and pres.conf_panel.visible:
			await _once(got, "flow_confidence", 0.25)
			pres.conf_buttons[2].pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif pres.overlay and pres.overlay.visible:
			await _once(got, pre + pres.overlay_button.text.to_lower().replace(" ", "_"), 0.3)
			if pres.overlay_button.text == "See summary":
				break   # pressing it would change the scene and free this tool
			if pres.overlay_alt_button.visible:
				pres.overlay_alt_button.pressed.emit()   # "Later": go on to training
			else:
				pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif box["has"] and pres.has_method("is_accepting") and pres.is_accepting():
			box["has"] = false
			await _once(got, pre + "stimulus", 0.05)
			await get_tree().create_timer(0.25).timeout   # a person needs at least 150 ms
			var e = box["expected"]
			var items: Array = e if typeof(e) == TYPE_ARRAY else ([] if str(e) == "none" else [e])
			if pres.is_accepting():
				pres.sim_respond(items)
			if not items.is_empty() and runner.mode != "assessment":   # parts give no feedback
				await _once(got, "flow_feedback", 0.12)
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame


func _replay_shots() -> void:
	## Stroop Go/No-Go played from Games (13 Dec) by a new player: replay_start,
	## replay_grey (a grey word), replay_grey_tap (a colour tapped on grey) and
	## replay_round (Another round / Done; not pressed, Done would free this tool).
	Store.set_base_dir("user://shots_tmp")
	Store.erase_all()
	Profile.reset_for_test()
	Profile.pending_session = {"mode": "free_play", "task_id": "stroop_gonogo"}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	get_tree().root.add_child(scene)   # under the window, so the root theme applies
	var got := {}
	var runner: Node = null
	var box := {"expected": null, "has": false}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000 and not got.has("replay_round"):
		await get_tree().process_frame
		var r := get_tree().get_first_node_in_group("task_runner")
		if r != runner and r != null:
			runner = r
			r.trial_stimulus.connect(func(_id, _i, stim): box["expected"] = stim["expected"]; box["has"] = true)
		if runner == null or not is_instance_valid(runner):
			continue
		var pres = runner.presentation
		if not is_instance_valid(pres):
			continue
		if pres.conf_panel and pres.conf_panel.visible:
			pres.conf_buttons[2].pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif pres.overlay and pres.overlay.visible:
			if pres.overlay_alt_button.visible:
				await _once(got, "replay_round", 0.3)
				break
			await _once(got, "replay_start", 0.3)
			pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif box["has"] and pres.has_method("is_accepting") and pres.is_accepting():
			box["has"] = false
			var e = box["expected"]
			if str(e) == "none" and not got.has("replay_grey"):
				await _once(got, "replay_grey", 0.1)
				await get_tree().create_timer(0.2).timeout
				if pres.is_accepting():
					pres.sim_respond(["red"])
				await _once(got, "replay_grey_tap", 0.12)
				continue
			if got.has("replay_grey_tap") and not got.has("replay_back_sheet"):
				scene.go_back()   # Android back: the End session? sheet (the tool is the current scene, so call it directly)
				await _once(got, "replay_back_sheet", 0.3)
				scene.go_back()   # back again: Keep playing
				await get_tree().create_timer(0.3).timeout
				continue
			await get_tree().create_timer(0.25).timeout
			var items: Array = [] if str(e) == "none" else [e]
			if pres.is_accepting():
				pres.sim_respond(items)
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame


func _once(got: Dictionary, name: String, delay: float) -> void:
	if got.has(name):
		return
	got[name] = true
	await get_tree().create_timer(delay).timeout
	_save(name)


func _people_shots() -> void:
	## Three sample people in a scratch people root; the real people are left alone.
	var root_before := People.root
	var base_before := Store.base_dir
	People.deactivate()
	People.set_root("user://shots_people")
	People.erase_all()
	var v := People.add("Vineet", 38, "1234")
	var a := People.add("Asha", 8, "")
	var k := People.add("Kabir", 12, "2222")
	People.activate(a)
	Profile.add_points(500)
	People.activate(v)
	Profile.add_points(2100)
	People.deactivate()
	await _people_shot("people_who", "res://ui/who.tscn")
	People.pass_request = {"id": v, "purpose": "choose", "back": "res://ui/who.tscn"}
	await _people_shot("people_passcode", "res://ui/passcode.tscn")
	People.activate(v)
	await _people_shot("people_list", "res://ui/people.tscn")
	People.form = {"mode": "add", "back": "res://ui/people.tscn"}
	await _people_shot("people_add", "res://ui/person.tscn")
	People.form = {"mode": "edit", "id": k, "back": "res://ui/people.tscn", "opened_by": v}
	await _people_shot("people_edit", "res://ui/person.tscn")
	await _people_shot("people_profile", "res://ui/profile.tscn")
	People.find(v)["age"] = -1
	People.form = {"mode": "update", "id": v}
	await _people_shot("people_after_update", "res://ui/person.tscn")
	People.find(v)["age"] = 38
	People.deactivate()
	People.form = {"mode": "first", "back": "res://ui/welcome.tscn"}
	await _people_shot("people_about_you", "res://ui/person.tscn")
	People.erase_all()
	People.set_root(root_before)
	Store.set_base_dir(base_before)
	Profile.reset_for_test()


func _people_shot(name: String, path: String) -> void:
	var scene: Node = load(path).instantiate()
	get_tree().root.add_child(scene)
	await _settle()
	_save(name)
	scene.queue_free()
	await get_tree().process_frame


func _sample_summary() -> Dictionary:
	var runs: Array = []
	var picks := [["stroop_gonogo", "warm_up", 0.92, 0.45], ["spatial_span", "core", 0.81, 0.6], ["flanker_search", "challenge", 0.78, 0.7], ["number_sprint", "cool_down", 0.88, 0.35]]
	for p in picks:
		runs.append({"task_id": p[0], "slot": p[1], "accuracy": p[2], "reach": p[3]})
	return {"trials": 96, "accuracy": 0.84, "points": 620, "runs": 4, "runs_planned": 4, "duration_planned_s": 600,
		"started_at": "2026-12-12T19:30:00", "ended_at": "2026-12-12T19:40:00", "run_summaries": runs,
		"new_unlocks": ["dual_nback"], "new_achievements": []}


func _sample_free_summary() -> Dictionary:
	return {"mode": "free_play", "trials": 48, "accuracy": 0.9, "points": 410, "runs": 1, "runs_planned": 1, "duration_planned_s": 0,
		"started_at": "2026-12-13T19:30:00", "ended_at": "2026-12-13T19:32:00",
		"run_summaries": [{"task_id": "stroop_gonogo", "slot": "free_play", "accuracy": 0.9, "reach": 0.3}],
		"new_unlocks": [], "new_achievements": []}


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout


func _save(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://shots/%s.png" % name))
