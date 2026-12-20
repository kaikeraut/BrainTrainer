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
## "recall" (v2 item 2, 17 Dec): Word Recall's three screens in a Start session, then
## Profile, its page, Reports, Home and the end screen on a copy of the phone's data in
## user://shots_wr, before and after one play saved on the copy.
## "read" captures the same flow for Reading, with the passage before the question.
## "listen" (v2 item 4, 18 Dec): Listening from Games with the voice silent (Voice.stand_in):
## the rules page, a message being read, a question, a wrong answer, the round page, and
## the end page as Game 2 of 3 with the mockup's numbers.

func _ready() -> void:
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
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
		if n == "breathe":
			await _breathe_shots()
			continue
		if n == "levels":
			await _level_shots()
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
		if n == "real":
			await _real_shots()
			continue
		if n == "round10":
			await _round10_shots()
			continue
		if n == "game_real":
			await _game_real_shots()
			continue
		if n == "assess_end":
			await _assess_end_shots()
			continue
		if n == "recall":
			await _recall_shots()
			continue
		if n in ["listen", "read"]:
			await _message_shots(n)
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


func _level_shots() -> void:
	# Synthetic profiles only. Keep the currently active folder and people intact.
	var old_root := People.root
	var old_id := People.current_id
	var old_dir := Store.base_dir
	People.set_root("user://test_reward_shots_" + Store.uuid())
	for group in 3:
		var ids: Array[String] = []
		for i in 4:
			var id := People.add(["Mira", "Arun", "Isha", "Dev"][i], 30)
			ids.append(id)
			People.activate(id)
			Profile.progression["level"] = Levels.MILESTONES[group * 4 + i]
			Profile.save_state()
		var who := preload("res://ui/who.tscn").instantiate()
		get_tree().root.add_child(who)
		await _settle()
		_save("levels_%d" % group)
		who.queue_free()
		if group == 1:
			People.activate(ids[0])
			Profile.progression = {"level": 25, "level_xp": 900, "xp": 12300, "streak_days": 7}
			Profile.last_session_summary = {"prior_level": 24, "points": 300, "trials": 25, "accuracy": 0.84, "active_s": 600}
			ProfilePhoto.save(ids[0], ProfilePhoto.new(preload("res://ui/brand/logo_icon.svg").get_image()))
			for scene in ["main", "profile", "photo", "summary"]:
				var page: Node = load("res://ui/%s.tscn" % scene).instantiate()
				get_tree().root.add_child(page)
				await _settle()
				await get_tree().create_timer(0.55).timeout
				_save("levels_" + scene)
				page.queue_free()
		People.erase_all()
	People.set_root(old_root)
	if old_id != "":
		People.activate(old_id)
	else:
		Store.set_base_dir(old_dir)
		Profile.reload()
		Settings.load_state()


func _breathe_shots() -> void:
	var before := Store.base_dir
	Store.set_base_dir("user://test_breathe_shots_" + Store.uuid())
	var page = load("res://ui/breathe.tscn").instantiate()
	get_tree().root.add_child(page)
	await _settle()
	_save("breathe_setup")
	page._start()
	page.set_process(false)
	for mark in [3.0, 6.0, 61.0]:
		page._process(mark - page.model.elapsed)
		await _settle()
		_save("breathe_box_%d" % int(mark))
	page._process(3.0)
	await _settle()
	_save("breathe_end")
	page.model.change("pattern", "Sigh")
	page._setup()
	await _settle()
	_save("breathe_sigh_setup")
	page._start()
	page.set_process(false)
	page._process(33.5)
	await _settle()
	_save("breathe_sigh")
	page._stop()
	page.queue_free()
	await get_tree().process_frame
	Store.erase_all()
	Store.set_base_dir(before)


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
		if is_instance_valid(scene.recall_panel) and scene.recall_panel.state == "words":
			await _once(got, "flow_words", 0.3)   # v2 item 2: Word Recall's words open the session
			scene.recall_panel.main_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
			continue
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
		if runner.mode != "assessment" and scene.diff_arrow.visible and not got.has("flow_arrow"):
			await _once(got, "flow_arrow", 0.02)   # 14 Dec: the difficulty just changed (mockup 7, phone 1)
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


func _message_shots(prefix: String) -> void:
	## v2 item 4: listen_start (the rules page with the headphones card), listen_hear (a
	## message being read, after the practice one), listen_question (its first question),
	## listen_wrong (a wrong answer: red, the right one green, Not quite), listen_round
	## (Another round / Done; not pressed), then listen_end (Game 2 of 3's end page:
	## 7 of 8 right, 0:16 longest, +240 points, Sentences in a message 3, was 2).
	var reading := prefix == "read"
	var game := "reading" if reading else "listening"
	var spec := Tasks.get_spec(game)
	Voice.stand_in = not reading
	var base_before := Store.base_dir
	Store.set_base_dir("user://shots_tmp")
	Store.erase_all()
	Profile.reset_for_test()
	Profile.progression["level"] = SessionPlanner.unlock_level(spec)
	Profile.save_state()
	Profile.pending_session = {"mode": "free_play", "task_id": game}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	get_tree().root.add_child(scene)   # under the window, so the root theme applies
	var got := {}
	var runner: Node = null
	var box := {"expected": null, "options": [], "has": false}
	var answered := 0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 240000 and not got.has(prefix + "_round"):
		await get_tree().process_frame
		var r := get_tree().get_first_node_in_group("task_runner")
		if r != runner and r != null:
			runner = r
			r.trial_stimulus.connect(func(_id, _i, stim): box["expected"] = stim["expected"]; box["options"] = stim["options"]; box["has"] = true)
		if runner == null or not is_instance_valid(runner):
			continue
		var pres = runner.presentation
		if not is_instance_valid(pres):
			continue
		if pres.overlay and pres.overlay.visible:
			if pres.overlay_alt_button.visible:
				await _once(got, prefix + "_round", 0.3)
				break
			if pres._reading:
				if answered >= 2:
					await _once(got, "read_passage", 0.3)
			else:
				await _once(got, prefix + "_start", 0.3)
			pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif pres._listening and answered >= 2 and not got.has("listen_hear"):
			await _once(got, "listen_hear", 1.6)
		elif box["has"] and pres.is_accepting():
			box["has"] = false
			answered += 1
			if answered == 3:
				await _once(got, prefix + "_question", 0.3)
			var pick = box["expected"]
			if answered == 4:   # pick a wrong answer once
				for o in box["options"]:
					if str(o) != str(box["expected"]):
						pick = o
						break
			await get_tree().create_timer(0.2).timeout
			if pres.is_accepting():
				pres.sim_respond([pick])
			if answered == 4:
				await _once(got, prefix + "_wrong", 0.15)
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame
	var outs := ["correct", "correct", "wrong", "correct", "correct", "correct", "correct", "correct"]
	await _session_page(prefix + "_end", game, func(sc, pres):
		sc.round_index = 0
		sc.round_count = 0
		sc.round_trials = outs.size()
		sc.round_outcomes = outs
		sc._on_difficulty_now("", spec.composite({"sentences": 3}), 0)
		sc.session_mode = "training"
		sc.current_mode = "training"
		sc.slot_index = 2
		sc.slot_count = 3
		sc.timed = true
		sc.game_seconds = 90.0
		sc.time_left_s = 0.0
		sc.time_up = true
		pres.howto_button.visible = false
		pres.context["points_run"] = 240
		pres.context["next_label"] = "Next game"
		pres.show_completion({"mode": "training", "accuracy": 7.0 / 8.0, "trials": 8, "right": 7,
			("longest_read_sentences" if reading else "longest_listen_s"): 3 if reading else 15.4,
			"start_difficulty": {"sentences": 2}, "end_difficulty": {"sentences": 3}, "last_round": {"outcomes": outs}})
		sc._hud())
	Voice.stand_in = false
	Store.set_base_dir(base_before)
	Profile.reset_for_test()


func _recall_shots() -> void:
	## v2 item 2: a 1-second Start session in a scratch folder, every starting point done:
	## recall_words, one game, recall_pick (a right and a wrong word picked), recall_pick_full,
	## recall_result (one wrong: green, red and dashed). Not past See your scores: the end
	## screen would replace this tool. Then the copy of the phone's data (wr_*).
	Store.set_base_dir("user://shots_tmp")
	Store.erase_all()
	Profile.reset_for_test()
	for spec in Tasks.all():
		Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": 0}
	Profile.save_state()
	Profile.pending_session = {"duration_s": 1, "alertness": 2, "mood": 2}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	get_tree().root.add_child(scene)   # under the window, so the root theme applies
	var got := {}
	var runner: Node = null
	var box := {"expected": null, "has": false}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 240000 and not got.has("recall_result"):
		await get_tree().process_frame
		var p = scene.recall_panel
		if is_instance_valid(p):
			if p.state == "words":
				await _once(got, "recall_words", 0.3)
				p.main_button.pressed.emit()
				await get_tree().create_timer(0.2).timeout
			elif p.state == "pick":
				var wrong: Array = p.choices.filter(func(w): return not p.targets.has(w))
				p.chips[p.targets[0]].pressed.emit()
				p.chips[wrong[0]].pressed.emit()
				await _once(got, "recall_pick", 0.3)
				p.chips[p.targets[1]].pressed.emit()
				await _once(got, "recall_pick_full", 0.3)
				p.main_button.pressed.emit()
				await get_tree().create_timer(0.2).timeout
			elif p.state == "result":
				await _once(got, "recall_result", 0.4)
			continue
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
			if pres.overlay_button.text == "See summary":
				await _once(got, "recall_last_game_end", 0.3)   # the button before Word Recall's pick
			pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif box["has"] and pres.has_method("is_accepting") and pres.is_accepting():
			box["has"] = false
			await get_tree().create_timer(0.2).timeout
			var e = box["expected"]
			var items: Array = e if typeof(e) == TYPE_ARRAY else ([] if str(e) == "none" else [e])
			if pres.is_accepting():
				pres.sim_respond(items)
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame
	# the copy of the phone's data: before and after one Word Recall play (on the copy)
	var root_before := People.root
	var base_before := Store.base_dir
	People.deactivate()
	People.set_root("user://shots_wr")
	if People.list.is_empty():
		print("recall: no copy in user://shots_wr")
		People.set_root(root_before)
		Store.set_base_dir(base_before)
		return
	People.activate(str(People.list[0]["id"]))
	BackNav.skill_id = "1.1.1.3.1"
	await _long_shot("wr_profile", "res://ui/profile.tscn")
	await _long_shot("wr_skill", "res://ui/skill.tscn")
	var w := WordRecall.begin()
	var s := w.save("shots", w.rows_for(w.targets, {w.targets[0]: 2400, w.targets[1]: 3100, w.targets[2]: 4200}))
	print("recall: one play on the copy, score %d, next time %d words" % [int(s["play_score"]), int(s["next_words"])])
	await _long_shot("wr_profile_after", "res://ui/profile.tscn")
	await _long_shot("wr_skill_after", "res://ui/skill.tscn")
	await _long_shot("wr_reports_after", "res://ui/reports.tscn")
	await _long_shot("wr_home_after", "res://ui/main.tscn")
	var sessions := Store.read_all("sessions").filter(func(x): return str(x.get("kind", "")) == "training")
	if not sessions.is_empty():
		var sm: Dictionary = (sessions[sessions.size() - 1]["summary"] as Dictionary).duplicate(true)
		sm["recall"] = s
		Profile.last_session_summary = sm
		await _long_shot("wr_summary_after", "res://ui/summary.tscn")
	People.deactivate()
	People.set_root(root_before)
	Store.set_base_dir(base_before)
	Profile.reset_for_test()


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


func _real_shots() -> void:
	## Round 7 (14 Dec): Profile, skill pages and Reports from a copy of a phone's
	## data placed in user://shots_real (people.json and people/), whole pages.
	## Opening the person runs what 0.3.0 runs on the phone (Mental Rotation's new
	## edition), on the copy only.
	var root_before := People.root
	var base_before := Store.base_dir
	People.deactivate()
	People.set_root("user://shots_real")
	if People.list.is_empty():
		print("real: no copy in user://shots_real")
		return
	People.activate(str(People.list[0]["id"]))
	await _long_shot("real_profile", "res://ui/profile.tscn")
	await _long_shot("real_profile_locked", "res://ui/profile.tscn", func(sc): sc.locked_open = true)
	for e in [["1.1.4.2", "spatial"], ["1.5.1", "inhibitory"], ["1.3.2.1", "reaction"], ["1.1.3.1", "associative"], ["1.8.3", "rotation"], ["1.9.3", "arithmetic"], ["1.1.4.1", "visual_locked"]]:
		BackNav.skill_id = str(e[0])
		await _long_shot("real_skill_" + str(e[1]), "res://ui/skill.tscn")
	await _long_shot("real_reports", "res://ui/reports.tscn")
	await _long_shot("real_reports_all", "res://ui/reports.tscn", func(sc): sc.range_all = true)
	# stage 3 (mockup 6): Home, Assessments, Games and this morning's first session summary
	await _long_shot("real_home", "res://ui/main.tscn")
	await _long_shot("real_assess", "res://ui/assess.tscn")
	await _long_shot("real_games", "res://ui/games.tscn")
	var sessions := Store.read_all("sessions")
	if not sessions.is_empty():
		var sm: Dictionary = (sessions[0]["summary"] as Dictionary).duplicate(true)
		for note in sm.get("assessment_parts", []):   # notes from before 0.3.0 carry no id
			if str(note.get("assessment_id", "")) == "":
				for r in Store.read_all("assessments"):
					if str(r["task_id"]) == str(note["task_id"]):
						note["assessment_id"] = str(r["id"])
						break
		Profile.last_session_summary = sm
		await _long_shot("real_summary", "res://ui/summary.tscn")
	await _long_shot("real_welcome", "res://ui/welcome.tscn")
	People.deactivate()
	People.set_root(root_before)
	Store.set_base_dir(base_before)
	Profile.reset_for_test()


func _round10_shots() -> void:
	## Round 10 (16 Dec): Home, Which games? and Profile from the copy of a phone's
	## data in user://shots_real; then Profile and Games with every game open, in
	## memory only (nothing is saved), to see one row per game and every picture.
	var root_before := People.root
	var base_before := Store.base_dir
	People.deactivate()
	People.set_root("user://shots_real")
	if People.list.is_empty():
		print("round10: no copy in user://shots_real")
		return
	People.activate(str(People.list[0]["id"]))
	Profile.pending_session = {}
	await _long_shot("r10_home", "res://ui/main.tscn")
	await _long_shot("r10_which_games", "res://ui/which_games.tscn")
	await _long_shot("r10_profile", "res://ui/profile.tscn")
	var lv := Profile.level()
	var top := 1
	for spec in Tasks.all():
		top = maxi(top, SessionPlanner.unlock_level(spec))
	Profile.progression["level"] = top
	await _long_shot("r10_profile_all", "res://ui/profile.tscn")
	await _long_shot("r10_games_all", "res://ui/games.tscn")
	Profile.progression["level"] = lv
	Profile.pending_session = {}
	People.deactivate()
	People.set_root(root_before)
	Store.set_base_dir(base_before)
	Profile.reset_for_test()


func _game_real_shots() -> void:
	## Stage 3 (14 Dec), mockup 7 with this morning's numbers from the copy in
	## user://shots_real, drawn by the real session HUD and pages at 720 x 1560 (a
	## phone's shape): Choice Reaction after round 1 in free play, Stroop's end as
	## Game 2 of 3, and the steady second Spatial Span warm-up. The session itself
	## runs in a scratch folder; the copy is only read.
	var root_before := People.root
	var base_before := Store.base_dir
	People.deactivate()
	People.set_root("user://shots_real")
	if People.list.is_empty():
		print("game_real: no copy in user://shots_real")
		return
	People.activate(str(People.list[0]["id"]))
	var runs := Store.read_all("task_runs").filter(func(r): return str(r["mode"]) == "training")
	var trials := Store.read_all("trials")
	var pts := _run_points(runs, trials)
	var pick := func(task_id: String, nth: int) -> Dictionary:
		var k := 0
		for r in runs:
			if str(r["task_id"]) == task_id:
				if k == nth:
					return r
				k += 1
		return {}
	var shots := [
		{"name": "game_round_real", "run": pick.call("choice_reaction", 0), "slot": 0},
		{"name": "game_end_real", "run": pick.call("stroop_gonogo", 0), "slot": 2},
		{"name": "game_steady_real", "run": pick.call("spatial_span", 1), "slot": 1},
	]
	for sh in shots:
		var r: Dictionary = sh["run"]
		sh["outcomes"] = trials.filter(func(m): return str(m.get("task_run_id", "")) == str(r.get("id", "")) and not m.get("practice", false)).map(func(m): return TaskRunner.outcome_of(m))
		sh["points"] = int(pts.get(str(r.get("id", "")), 0))
	People.deactivate()
	People.set_root(root_before)
	Store.set_base_dir("user://shots_tmp")
	Store.erase_all()
	Profile.reset_for_test()
	Profile.progression["level"] = 5
	for sh in shots:
		var r: Dictionary = sh["run"]
		if r.is_empty():
			continue
		var spec := Tasks.get_spec(str(r["task_id"]))
		var sm: Dictionary = r["summary"]
		var outs: Array = sh["outcomes"]
		var info := {"round_index": 0, "rounds": 0, "accuracy": float(sm["accuracy"]), "rt_median_ms": int(sm["rt_median_ms"]), "outcomes": outs,
			"changes": TaskRunner.describe_changes(spec, r["start_difficulty"], r["end_difficulty"])}
		await _session_page(str(sh["name"]), spec.id, func(sc, pres):
			sc.round_index = 0
			sc.round_count = 1 if int(sh["slot"]) == 0 else 0   # 18 Dec: a session game has its own clock and no last round
			sc.round_trials = outs.size()
			sc.round_outcomes = outs
			sc._on_difficulty_now("", spec.composite(r["end_difficulty"]), 0)
			if int(sh["slot"]) == 0:   # free play: the round page with Another round / Done
				pres.context["points_round"] = int(sh["points"])
				pres.show_replay_round(info)
			else:   # a session game: Game N of 3, its own clock at 0:00 on the end page (18 Dec)
				sc.session_mode = "training"
				sc.current_mode = "training"
				sc.slot_index = int(sh["slot"])
				sc.slot_count = 3
				sc.timed = true
				sc.game_seconds = 90.0
				sc.time_left_s = 0.0
				sc.time_up = true
				pres.context["points_run"] = int(sh["points"])
				pres.context["next_label"] = "Next game"
				pres.show_completion({"mode": "training", "accuracy": float(sm["accuracy"]), "rt_median_ms": int(sm["rt_median_ms"]),
					"start_difficulty": r["start_difficulty"], "end_difficulty": r["end_difficulty"], "last_round": {"outcomes": outs}})
			sc._hud())
	Store.set_base_dir(base_before)
	Profile.reset_for_test()


func _run_points(runs: Array, trials: Array) -> Dictionary:
	## Points per training run as the session counted them: the streak runs on
	## across the games of a session; assessment answers earn nothing.
	var pts := {}
	var session_of := {}
	for r in runs:
		pts[str(r["id"])] = 0
		session_of[str(r["id"])] = str(r.get("session_id", ""))
	var streak := 0
	var last_session := ""
	for m in trials:
		var rid := str(m.get("task_run_id", ""))
		if not pts.has(rid) or m.get("practice", false):
			continue
		if session_of[rid] != last_session:
			streak = 0
			last_session = session_of[rid]
		streak = streak + 1 if m["correct"] else 0
		var mult := minf(1.0 + 0.1 * (streak - 1), 2.0) if streak > 0 else 1.0
		pts[rid] += int(round(10.0 * (1.0 + float(m["difficulty_index"])) * float(m["credit"]) * mult))
	return pts


func _session_page(name: String, task_id: String, prep: Callable) -> void:
	## A free play of task_id in an off-screen 720 x 1560 view; once its first page
	## is up, prep(session, presentation) puts the page to capture in place.
	Profile.pending_session = {"mode": "free_play", "task_id": task_id}
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 1560)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var scene: Control = load("res://ui/session.tscn").instantiate()
	scene.theme = UIStyle.theme()
	vp.add_child(scene)
	var pres: Node = null
	var t := 0.0
	while t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		pres = scene.current_pres
		if pres != null and pres.overlay and pres.overlay.visible:
			break
	if pres == null or not pres.overlay:
		print("no page for ", task_id)
	else:
		prep.call(scene, pres)
		await _settle()
		var img := vp.get_texture().get_image()
		img.save_png("user://shots/%s.png" % name)
		print("saved ", ProjectSettings.globalize_path("user://shots/%s.png" % name), " ", img.get_size())
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	vp.queue_free()
	await get_tree().process_frame


func _assess_end_shots() -> void:
	## Stage 3: a new player's first Spatial Span assessment, all three parts in a
	## row (3 answers each): assess_part_done after part 1, then assess_complete
	## with the result (not pressed: Continue would leave this tool's scene).
	Store.set_base_dir("user://shots_tmp")
	Store.erase_all()
	Profile.reset_for_test()
	Profile.pending_session = {"mode": "assessment", "task_id": "spatial_span"}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	get_tree().root.add_child(scene)   # under the window, so the root theme applies
	var got := {}
	var runner: Node = null
	var box := {"expected": null, "has": false}
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 180000 and not got.has("assess_complete"):
		await get_tree().process_frame
		var r := get_tree().get_first_node_in_group("task_runner")
		if r != runner and r != null:
			runner = r
			r.trials_override = 3
			r.trial_stimulus.connect(func(_id, _i, stim): box["expected"] = stim["expected"]; box["has"] = true)
		if runner == null or not is_instance_valid(runner):
			continue
		var pres = runner.presentation
		if not is_instance_valid(pres):
			continue
		if pres.overlay and pres.overlay.visible:
			var txt: String = pres.overlay_button.text
			if txt == "Continue":
				await _once(got, "assess_complete", 0.3)
				break
			if txt == "Next part now":
				await _once(got, "assess_part_done", 0.3)
			pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif box["has"] and pres.has_method("is_accepting") and pres.is_accepting():
			box["has"] = false
			await get_tree().create_timer(0.25).timeout
			var e = box["expected"]
			var items: Array = e if typeof(e) == TYPE_ARRAY else ([] if str(e) == "none" else [e])
			if pres.is_accepting():
				pres.sim_respond(items)
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame


func _long_shot(name: String, path: String, prep: Callable = Callable()) -> void:
	## The whole page, not just the first screen: drawn 720 px wide (the design
	## width) in a tall view off screen, then cut to the page's own height.
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 8000)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var scene: Control = load(path).instantiate()
	scene.theme = UIStyle.theme()
	if prep.is_valid():
		prep.call(scene)
	vp.add_child(scene)
	await _settle()
	var scrolls := scene.find_children("*", "ScrollContainer", true, false)
	if not scrolls.is_empty():
		var sc: ScrollContainer = scrolls[0]
		var content: Control = sc.get_child(0)
		var h := int(content.get_combined_minimum_size().y) + int(scene.size.y - sc.size.y)
		vp.size = Vector2i(720, maxi(h, 1280))
		await _settle()
	var img := vp.get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://shots/%s.png" % name), " ", img.get_size())
	vp.queue_free()
	await get_tree().process_frame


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
