extends Node
## Headless end-to-end flow through the real session scene, in four phases:
##   A  normal 5-minute session -> summary (plan, rows, achievements, progression)
##   B  End session pressed while a trial waits for input -> summary at once, partial results
##   C  1-second session -> time runs out, current run finishes, session ends
##   D  task played 3 times -> one-line reminder with a "Go" button (first plays show "Start")
## The driver lives under the root so it survives scene changes; it answers through the
## runner's trial_stimulus hook and the presentation's sim_respond.
## Run: godot --headless --path . res://tests/session_flow_test.tscn


func _ready() -> void:
	var driver := SessionDriver.new()
	driver.name = "SessionDriver"
	get_tree().root.add_child.call_deferred(driver)


class SessionDriver extends Node:
	var failures: Array[String] = []
	var phase := ""
	var runner: Node = null
	var pres: Node = null
	var started_at := 0.0
	var busy := false
	var pending_expected = null
	var have_expected := false
	var tasks_seen := {}
	var sessions_before := 0
	var runs_before := 0
	var overlay_texts: Array = []
	var end_pressed_at := 0.0
	var end_pressed := false
	var _last_debug_s := -1

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append(msg)
			printerr("FAIL: " + msg)
		else:
			print("ok   " + msg)

	func _ready() -> void:
		Store.set_base_dir("user://test_flow_%d" % int(Time.get_unix_time_from_system()))
		Profile.reset_for_test()
		Profile.run_counts = {"spatial_span": 1}   # unlocks dual_nback for variety
		Profile.save_state()
		var first := OS.get_environment("MG_FLOW_START")
		_start(first if first != "" else "A")

	func _start(p: String) -> void:
		phase = p
		runner = null
		pres = null
		busy = false
		have_expected = false
		tasks_seen = {}
		overlay_texts = []
		end_pressed = false
		sessions_before = Store.read_all("sessions").size()
		runs_before = Store.read_all("task_runs").size()
		match p:
			"A": Profile.pending_session = {"duration_s": 300, "alertness": 3, "mood": 2}
			"B": Profile.pending_session = {"duration_s": 1200, "alertness": 2, "mood": 2}
			"C": Profile.pending_session = {"duration_s": 1, "alertness": 2, "mood": 2}
			"D":
				Profile.run_counts["spatial_span"] = 3
				Profile.save_state()
				Profile.pending_session = {"mode": "assessment", "task_id": "spatial_span"}
		started_at = Time.get_unix_time_from_system()
		print("--- phase " + p)
		get_tree().change_scene_to_file("res://ui/session.tscn")
		set_process(true)

	func _process(_dt: float) -> void:
		var cs := get_tree().current_scene
		if cs and (cs.name == "Summary" or cs.name == "ProfileScreen"):
			set_process(false)
			_phase_done(cs.name)
			return
		var elapsed := Time.get_unix_time_from_system() - started_at
		if int(elapsed) % 10 == 0 and int(elapsed) != _last_debug_s and elapsed > 9.0:
			_last_debug_s = int(elapsed)
			print("    [%s %ds] scene=%s pres_valid=%s end_pressed=%s busy=%s" % [phase, int(elapsed), cs.name if cs else "null", str(is_instance_valid(pres)), str(end_pressed), str(busy)])
		if elapsed > 400.0:
			set_process(false)
			check(false, "flow %s: timed out waiting for the end of the session" % phase)
			_phase_done("")
			return
		var r := get_tree().get_first_node_in_group("task_runner")
		if r != runner and r != null:
			runner = r
			pres = r.presentation
			tasks_seen[r.spec.id] = true
			have_expected = false
			r.trial_stimulus.connect(func(_id, _i, stim): pending_expected = stim["expected"]; have_expected = true)
		if pres == null or not is_instance_valid(pres) or busy:
			return
		if pres.conf_panel and pres.conf_panel.visible:
			busy = true
			_press(pres.conf_buttons[2])
		elif pres.overlay and pres.overlay.visible:
			busy = true
			overlay_texts.append(pres.overlay_button.text)
			if phase == "D":
				_end_session()
			else:
				_press(pres.overlay_button)
		elif have_expected and pres.has_method("is_accepting") and pres.is_accepting():
			busy = true
			have_expected = false
			if phase == "B" and not end_pressed:
				_end_session()
			else:
				_answer()

	func _end_session() -> void:
		await get_tree().create_timer(0.2).timeout
		var cs := get_tree().current_scene
		if cs and cs.name == "Session" and not end_pressed:
			end_pressed = true
			end_pressed_at = Time.get_unix_time_from_system()
			cs.end_button.pressed.emit()
		busy = false

	func _press(b: Button) -> void:
		await get_tree().create_timer(0.15).timeout
		if is_instance_valid(b) and b.is_visible_in_tree():
			b.pressed.emit()
		await get_tree().create_timer(0.15).timeout
		busy = false

	func _answer() -> void:
		await get_tree().create_timer(0.3).timeout
		var e = pending_expected
		var items: Array = []
		if typeof(e) == TYPE_ARRAY:
			items = e
		elif str(e) == "none":
			items = []
		elif str(e) == "go":
			items = ["go"]
		else:
			items = [e]
		if is_instance_valid(pres) and pres.is_accepting():
			pres.sim_respond(items)
		await get_tree().create_timer(0.1).timeout
		busy = false

	func _phase_done(scene_name: String) -> void:
		var sessions := Store.read_all("sessions")
		var runs := Store.read_all("task_runs")
		var new_sessions := sessions.slice(sessions_before)
		var new_runs := runs.slice(runs_before)
		match phase:
			"A":
				check(scene_name == "Summary", "flow A: ends on the summary scene")
				check(new_sessions.size() == 1, "flow A: one session row written")
				if new_sessions.size() == 1:
					var s: Dictionary = new_sessions[0]
					check(int(s["alertness"]) == 3 and int(s["mood"]) == 2, "flow A: check-in stored as context")
					var slots := []
					for sl in s["plan"]:
						slots.append(sl["slot"])
					check(slots[0] == "warm_up" and slots[slots.size() - 1] == "cool_down", "flow A: plan has warm-up and cool-down (%s)" % str(slots))
					check(int(s["summary"]["trials"]) > 0 and not s["aborted"] and not s["summary"]["time_up"], "flow A: session completed with %d trials" % int(s["summary"]["trials"]))
					check(float(s["summary"]["accuracy"]) >= 0.9, "flow A: driver accuracy %.2f" % float(s["summary"]["accuracy"]))
					check(s["summary"].has("new_achievements") and s["summary"]["new_achievements"].has("first_session"), "flow A: first_session achievement awarded")
					check(new_runs.size() == s["plan"].size(), "flow A: one task_run row per planned slot (%d)" % new_runs.size())
				check(tasks_seen.size() >= 2, "flow A: session used %d different tasks" % tasks_seen.size())
				check(int(Profile.progression["xp"]) > 0 and int(Profile.progression["streak_days"]) == 1, "flow A: points and streak written to progression only")
				check(not overlay_texts.is_empty() and overlay_texts[0] == "Start", "flow A: first play shows full instructions with Start (%s)" % str(overlay_texts))
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("B")
			"B":
				var took := Time.get_unix_time_from_system() - end_pressed_at
				check(end_pressed, "flow B: End session was pressed while a trial waited for input")
				check(scene_name == "Summary" and took < 5.0, "flow B: summary shown %.1f s after End session" % took)
				check(new_sessions.size() == 1 and new_sessions[0]["aborted"] and new_sessions[0]["summary"]["stopped_early"], "flow B: session row marked aborted / stopped early")
				check(new_runs.size() >= 1 and new_runs[new_runs.size() - 1]["aborted"], "flow B: abandoned task_run row marked aborted")
				check(not new_runs.is_empty() and int(new_runs[new_runs.size() - 1]["summary"]["trials"]) <= 1, "flow B: at most one trial completed in the abandoned run")
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("C")
			"C":
				check(scene_name == "Summary", "flow C: ends on the summary scene")
				check(new_sessions.size() == 1 and new_sessions[0]["summary"]["time_up"], "flow C: time_up recorded in the summary")
				if new_sessions.size() == 1:
					check(new_sessions[0]["plan"].size() >= 2 and new_runs.size() == 1, "flow C: time ran out after the first run (%d planned, %d run)" % [new_sessions[0]["plan"].size(), new_runs.size()])
					check(not new_runs.is_empty() and not new_runs[0]["aborted"], "flow C: the current run was finished, not cut")
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("D")
			"D":
				check(scene_name == "ProfileScreen", "flow D: ended assessment returns to the profile")
				check(overlay_texts.size() >= 1 and overlay_texts[0] == "Go", "flow D: fourth play shows the reminder with Go (%s)" % str(overlay_texts))
				check(new_runs.size() == 1 and new_runs[0]["aborted"] and int(new_runs[0]["summary"]["trials"]) == 0, "flow D: End during instructions writes an aborted run with no trials")
				_finish()
			_:
				_finish()

	func _finish() -> void:
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)
