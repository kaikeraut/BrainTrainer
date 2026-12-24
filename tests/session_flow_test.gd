extends Node
## Headless end-to-end flow through the real session scene, in eight phases:
##   A  new player's 5-minute session: baseline part 1 of spatial_span first, "Later",
##      then training -> summary (plan, rows, achievements, progression)
##   E  Assessments: parts 2 and 3 back to back ("Next part now") -> baseline final
##   B  one answer, then End session pressed while a trial waits for input -> summary at once, partial results
##   C  30-second session -> each game's own clock runs out in its first round: the
##      game stops, its end page comes, then the next game; every planned game is played
##   D  task played 3 times -> one-line reminder with a "Go" button (first plays show "Start");
##      ending there leaves the new check-up at 0 parts
##   F  free play from Games (13 Dec): Stroop, "Another round" once, then "Done" -> summary;
##      XP and difficulty saved, no session count, same-day streak unchanged, summary's Done opens Games
##   G  round 8 (15 Dec): a training session ended before its first answer -> straight back
##      Home; nothing stored or counted (no session or game row, session count, streak)
##   H  round 8: Choose games with two picked games and a 1-minute session -> each picked
##      game plays to its own part of the minute (18 Dec)
## 18 Dec: each game of a Start session has its own clock; clock_rate runs it faster here
## (A at 5x, H at 2x).
## v2 item 2 (17 Dec): every Start session opens with Word Recall's words and asks for them
## after its games. A picks all 3 (4 next time), B ends early (nothing saved), C picks
## none of its 4 (3 next time), G ends on the words (straight back Home), H picks 2 of 3.
## Assessment parts run 4 trials here (runner.trials_override) to keep the test short.
## The driver lives under the root so it survives scene changes; it answers through the
## runner's trial_stimulus hook and the presentation's sim_respond.
## Run: godot --headless --path . res://tests/session_flow_test.tscn


func _ready() -> void:
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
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
	var b_answered := 0
	var _last_debug_s := -1
	var before := {}
	var titles := {}
	var clock_seen := false
	var hud := {}   # 14 Dec, mockup 7: every HUD title seen and how the difficulty bar behaved
	var recall_seen := {}   # v2 item 2: Word Recall's words shown and its result line
	var game_clocks: Array = []   # 18 Dec: each training game's clock on its rules page
	const CLOCK_RATES := {"A": 5.0, "H": 2.0}

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append(msg)
			printerr("FAIL: " + msg)
		else:
			print("ok   " + msg)

	func _ready() -> void:
		Store.set_base_dir("user://test_flow_%d" % int(Time.get_unix_time_from_system()))
		Profile.reset_for_test()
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
		b_answered = 0
		hud = {"titles": {}, "diff_in_assessment": false, "diff_seen": false, "diff_checked": 0, "diff_mismatch": 0, "arrow_seen": false, "pill_in_recall": false, "pill_in_game": false, "pill_off_game": false}
		recall_seen = {}
		game_clocks = []
		sessions_before = Store.read_all("sessions").size()
		runs_before = Store.read_all("task_runs").size()
		match p:
			"A": Profile.pending_session = {"duration_s": 300, "alertness": 3, "mood": 2}
			"E": Profile.pending_session = {"mode": "assessment", "task_id": "spatial_span"}
			"B":
				# every baseline done and no series waiting, so B and C are pure training
				# (A's perfect play reaches Level 3, which opens two more tasks)
				for spec in Tasks.all():
					if not Profile.assessment_meta.has(spec.id):
						Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": Profile.sessions_count}
				Profile.assessment_series = {}
				Profile.save_state()
				Profile.pending_session = {"duration_s": 1200, "alertness": 2, "mood": 2}
			"C": Profile.pending_session = {"duration_s": 30, "alertness": 2, "mood": 2}
			"D":
				Profile.run_counts["spatial_span"] = 3
				Profile.save_state()
				Profile.pending_session = {"mode": "assessment", "task_id": "spatial_span"}
			"F":
				before = {"sessions": Profile.sessions_count, "streak": int(Profile.progression.get("streak_days", 0)),
					"xp": int(Profile.progression.get("xp", 0)), "runs": Profile.run_count("stroop_gonogo"),
					"updated": str(Profile.difficulty_state.get("stroop_gonogo", {}).get("updated_at", ""))}
				titles = {}
				clock_seen = false
				Profile.pending_session = {"mode": "free_play", "task_id": "stroop_gonogo"}
			"G":
				# Simulate a last play yesterday to check that leaving before play does not count.
				Profile.progression["last_session_day"] = Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system()) - 86400)
				Profile.save_state()
				before = {"sessions": Profile.sessions_count, "streak": int(Profile.progression.get("streak_days", 0)),
					"day": str(Profile.progression["last_session_day"]), "xp": int(Profile.progression.get("xp", 0))}
				Profile.pending_session = {"duration_s": 300, "alertness": 2, "mood": 2}
			"H":
				# pure training, as in B: every baseline done, D's check-up (at 0 parts) dropped
				for spec in Tasks.all():
					if not Profile.assessment_meta.has(spec.id):
						Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": Profile.sessions_count}
				Profile.assessment_series = {}
				Profile.save_state()
				Profile.set_game_picks(["spatial_span", "stroop_gonogo"])
				Profile.pending_session = {"duration_s": 60, "alertness": 2, "mood": 2}
		started_at = Time.get_unix_time_from_system()
		print("--- phase " + p)
		get_tree().change_scene_to_file("res://ui/session.tscn")
		set_process(true)

	func _process(_dt: float) -> void:
		var cs := get_tree().current_scene
		if cs and (cs.name == "Summary" or cs.name == "ProfileScreen" or cs.name == "Assessments" or cs.name == "Games" or cs.name == "Main"):
			set_process(false)
			_phase_done(cs.name)
			return
		if phase == "F" and cs and cs.name == "Session":
			titles[cs.title_label.text] = true
			clock_seen = clock_seen or cs.time_pill.visible
		if cs and cs.name == "Session":
			_watch_hud(cs)
		var elapsed := Time.get_unix_time_from_system() - started_at
		if int(elapsed) % 10 == 0 and int(elapsed) != _last_debug_s and elapsed > 9.0:
			_last_debug_s = int(elapsed)
			print("    [%s %ds] scene=%s pres_valid=%s end_pressed=%s busy=%s" % [phase, int(elapsed), cs.name if cs else "null", str(is_instance_valid(pres)), str(end_pressed), str(busy)])
		if elapsed > 400.0:
			set_process(false)
			check(false, "flow %s: timed out waiting for the end of the session" % phase)
			_phase_done("")
			return
		if cs and cs.name == "Session" and is_instance_valid(cs.recall_panel):
			hud["pill_in_recall"] = hud["pill_in_recall"] or cs.time_pill.visible
			if not busy:
				_recall_step(cs)
			return
		var r := get_tree().get_first_node_in_group("task_runner")
		if r != runner and r != null:
			runner = r
			pres = r.presentation
			tasks_seen[r.spec.id] = true
			have_expected = false
			if r.mode == "assessment":
				r.trials_override = 4
			elif cs and cs.name == "Session":
				cs.clock_rate = float(CLOCK_RATES.get(phase, 1.0))
				if cs.game_seconds > 0.0:
					game_clocks.append(cs.time_left_s)   # on the rules page: the game's whole time
			r.trial_stimulus.connect(func(_id, _i, stim): pending_expected = stim["expected"]; have_expected = true)
		if pres == null or not is_instance_valid(pres) or busy:
			return
		if pres.conf_panel and pres.conf_panel.visible:
			busy = true
			_press(pres.conf_buttons[2])
		elif pres.overlay and pres.overlay.visible:
			busy = true
			overlay_texts.append(pres.overlay_button.text)
			if pres.overlay_alt_button.visible and phase == "A":
				_press(pres.overlay_alt_button)   # "Later" after part 1
			elif pres.overlay_alt_button.visible and phase == "F" and overlay_texts.count("Another round") >= 2:
				_press(pres.overlay_alt_button)   # "Done" after the second round
			elif phase == "D" or phase == "G":
				_end_session()
			else:
				_press(pres.overlay_button)
		elif have_expected and pres.has_method("is_accepting") and pres.is_accepting():
			busy = true
			have_expected = false
			if phase == "B" and not end_pressed and b_answered > 0:
				_end_session()   # round 8: after one answer, so the session counts
			else:
				if phase == "B":
					b_answered += 1
				_answer()

	func _watch_hud(cs: Node) -> void:
		## The HUD (mockup 7): "Game 2 of 3" titles; the difficulty bar only in
		## training, always showing the game's difficulty now, with an arrow on a change.
		if cs.title_label.text != "":
			hud["titles"][cs.title_label.text] = true
		if cs.time_pill.visible:
			hud["pill_in_game"] = true
		if cs.time_pill.visible and cs.current_mode != "training":
			hud["pill_off_game"] = true
		if cs.current_mode == "assessment":
			hud["diff_in_assessment"] = hud["diff_in_assessment"] or cs.diff_row.visible
			return
		var r = cs.current
		if r == null or not is_instance_valid(r) or r.engine == null or r.aborted or not cs.diff_row.visible:
			return
		hud["diff_seen"] = true
		hud["arrow_seen"] = hud["arrow_seen"] or cs.diff_arrow.visible
		hud["diff_checked"] += 1
		if absf(float(cs.diff_now) - r.spec.composite(r.engine.d)) > 1e-6 or cs.diff_value.text != "%d%%" % int(round(r.spec.composite(r.engine.d) * 100.0)):
			hud["diff_mismatch"] += 1

	func _hud_checks(plan_size: int, assessed: bool) -> void:
		var ts: Array = hud["titles"].keys()
		check(not ts.any(func(t): return str(t).contains("Task") or str(t).contains("Baseline") or str(t).contains("Check-up") or str(t).contains("Round 1 of 1")), "flow %s: no Task, Baseline or Round 1 of 1 in the HUD (%s)" % [phase, str(ts)])
		if plan_size > 0:
			check(ts.has("Game 1 of %d" % plan_size), "flow %s: the HUD says Game 1 of %d" % [phase, plan_size])
		if assessed:
			check(ts.has("Assessment · part 1 of 3") or ts.has("Assessment · part 2 of 3"), "flow %s: the HUD says Assessment · part N of 3" % phase)
		check(not hud["diff_in_assessment"], "flow %s: no difficulty bar during an assessment" % phase)
		check(not hud["pill_off_game"], "flow %s: no clock during an assessment part" % phase)
		check(not ts.any(func(t): return str(t).contains("Round") and str(t).get_slice("Round", 1).contains(" of ")), "flow %s: a game on its own clock says Round N, not Round N of M (%s)" % [phase, str(ts)])

	func _recall_step(cs: Node) -> void:
		## v2 item 2: Word Recall's screens. Words: Got them (G ends there). Pick: A picks the
		## words shown, C none of them, H one wrong; then Done. Result: See your scores.
		var p = cs.recall_panel
		match str(p.state):
			"words":
				busy = true
				recall_seen["words"] = p.targets.size()
				recall_seen["choices"] = 0
				if phase == "G":
					_end_session()
				else:
					_press(p.main_button)
			"pick":
				busy = true
				recall_seen["choices"] = p.choices.size()
				var wrong: Array = []
				for w in p.choices:
					if not p.targets.has(w):
						wrong.append(w)
				var want: Array = []
				if phase == "C":
					want.append_array(wrong.slice(0, p.targets.size()))
				else:
					want.append_array(p.targets)
					if phase == "H":
						want[want.size() - 1] = wrong[0]
				_pick(p, want)
			"result":
				busy = true
				recall_seen["result"] = p._title.text
				recall_seen["sub"] = p._sub.text
				_press(p.main_button)

	func _pick(p: Node, words: Array) -> void:
		var my_phase := phase
		for w in words:
			await get_tree().create_timer(0.05).timeout
			if phase != my_phase:
				return
			if not is_instance_valid(p):
				busy = false
				return
			p.chips[w].pressed.emit()
		recall_seen["done_on"] = not p.main_button.disabled
		_press(p.main_button)

	# The helpers below wait before acting. Each one stops if a new phase started in
	# the meantime: a late End from phase D once ended phase F's session.
	func _end_session() -> void:
		var my_phase := phase
		await get_tree().create_timer(0.2).timeout
		if phase != my_phase:
			return
		var cs := get_tree().current_scene
		if cs and cs.name == "Session" and not end_pressed:
			end_pressed = true
			end_pressed_at = Time.get_unix_time_from_system()
			cs.end_button.pressed.emit()
		busy = false

	func _press(b: Button) -> void:
		var my_phase := phase
		await get_tree().create_timer(0.15).timeout
		if phase != my_phase:
			return
		if is_instance_valid(b) and b.is_visible_in_tree():
			b.pressed.emit()
		await get_tree().create_timer(0.15).timeout
		if phase == my_phase:
			busy = false

	func _answer() -> void:
		var my_phase := phase
		await get_tree().create_timer(0.3).timeout
		if phase != my_phase:
			return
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
		if phase == my_phase:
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
					check(int(s["summary"]["trials"]) > 0 and not s["aborted"], "flow A: session completed with %d trials" % int(s["summary"]["trials"]))
					_clock_checks(s, 300, new_runs)
					check(float(s["summary"]["accuracy"]) >= 0.9, "flow A: driver accuracy %.2f" % float(s["summary"]["accuracy"]))
					check(s["summary"].has("new_achievements") and s["summary"]["new_achievements"].has("first_session"), "flow A: first_session achievement awarded")
					check(new_runs.size() == s["plan"].size() + 2, "flow A: one task_run row per planned slot plus the baseline part and Word Recall (%d)" % new_runs.size())
					var wr := new_runs.filter(func(x): return str(x["task_id"]) == "word_recall")
					check(wr.size() == 1 and str(wr[0]["slot"]) == "recall" and wr[0]["kept"] and not wr[0]["aborted"] and int(wr[0]["play_score"]) >= 0, "flow A: one Word Recall row, kept, with a score")
					if wr.size() == 1:
						var tr := Store.read_all("trials").filter(func(x): return str(x["task_run_id"]) == str(wr[0]["id"]))
						check(tr.size() == 3 and tr.all(func(x): return x["correct"] and int(x["options_n"]) == 3), "flow A: Word Recall stored 3 right picks (%d)" % tr.size())
						check(str(wr[0]["started_at"]) <= str(new_runs[0]["started_at"]), "flow A: the words came before the first game, the baseline part too")
						check(str(new_runs[new_runs.size() - 1]["task_id"]) == "word_recall", "flow A: Word Recall saved after the last game")
					check(int(recall_seen.get("words", 0)) == 3 and int(recall_seen.get("choices", 0)) == 9 and recall_seen.get("done_on", false), "flow A: 3 words, picked out of 9, Done once 3 are picked")
					check(str(recall_seen.get("result", "")) == "3 of 3 right" and str(recall_seen.get("sub", "")) == "Next time: 4 words.", "flow A: the result says 3 of 3 right, next time 4 words (%s / %s)" % [recall_seen.get("result", ""), recall_seen.get("sub", "")])
					check(int(Profile.difficulty_state.get("word_recall", {}).get("state", {}).get("words", 0)) == 4, "flow A: all right: 4 words next time")
					check(s["summary"].has("recall") and int(s["summary"]["recall"]["right"]) == 3 and int(s["summary"]["runs"]) == s["plan"].size(), "flow A: the summary has Word Recall apart from the games")
					check(hud["titles"].has("Before your games") and hud["titles"].has("After your games") and not hud["pill_in_recall"], "flow A: Word Recall's top line, no clock")
					check(not new_runs.is_empty() and new_runs[0]["mode"] == "assessment" and new_runs[0]["task_id"] == "spatial_span", "flow A: the session opened with the spatial_span baseline part")
					var notes: Array = s["summary"].get("assessment_parts", [])
					check(notes.size() == 1 and int(notes[0]["parts_done"]) == 1 and not notes[0]["complete"], "flow A: summary notes part 1 of 3 done")
					check(s["plan"].all(func(sl): return ["spatial_span", "stroop_gonogo", "number_sprint"].has(sl["task_id"])), "flow A: level 1 plan uses only the three starting tasks")
				check(int(Profile.series("spatial_span").get("parts_done", 0)) == 1, "flow A: series saved at part 1 of 3")
				check(overlay_texts.has("Next part now"), "flow A: part-done page offered Next part now / Later")
				check(tasks_seen.size() >= 2, "flow A: session used %d different tasks" % tasks_seen.size())
				check(int(Profile.progression["xp"]) > 0 and int(Profile.progression["streak_days"]) == 1, "flow A: points and streak written to progression only")
				check(not overlay_texts.is_empty() and overlay_texts[0] == "Start", "flow A: first play shows full instructions with Start (%s)" % str(overlay_texts))
				check(overlay_texts.has("Next game") and not overlay_texts.has("Next task"), "flow A: a finished game offers Next game (%s)" % str(overlay_texts))
				_hud_checks(new_sessions[0]["plan"].size() if new_sessions.size() == 1 else 0, true)
				check(hud["diff_seen"] and hud["diff_checked"] > 10 and hud["diff_mismatch"] == 0, "flow A: the difficulty bar shows each game's difficulty now (%d frames, %d off)" % [hud["diff_checked"], hud["diff_mismatch"]])
				check(hud["arrow_seen"], "flow A: an arrow shows when the difficulty changes")
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("E")
			"E":
				check(scene_name == "Assessments", "flow E: assessment session returns to Assessments")
				check(new_sessions.is_empty() and new_runs.size() == 2, "flow E: parts 2 and 3 ran, no training session row (%d runs)" % new_runs.size())
				check(overlay_texts.count("Next part now") == 1 and overlay_texts.has("Continue"), "flow E: Next part now after part 2, Continue after part 3 (%s)" % str(overlay_texts))
				var rows := Store.read_all("assessments").filter(func(r): return r["task_id"] == "spatial_span")
				check(rows.size() == 1 and rows[0]["is_baseline"] and int(rows[0]["details"]["parts"]) == 3, "flow E: baseline row written after part 3")
				_hud_checks(0, true)
				check(not hud["diff_seen"], "flow E: an assessment-only session never shows the difficulty bar")
				check(Profile.series("spatial_span").is_empty() and Profile.assessment_status("spatial_span") == "ok", "flow E: series closed, status up to date")
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("B")
			"B":
				var took := Time.get_unix_time_from_system() - end_pressed_at
				check(end_pressed, "flow B: End session was pressed while a trial waited for input, after one answer")
				check(scene_name == "Summary" and took < 5.0, "flow B: summary shown %.1f s after End session" % took)
				check(new_sessions.size() == 1 and new_sessions[0]["aborted"] and new_sessions[0]["summary"]["stopped_early"], "flow B: session row marked aborted / stopped early")
				check(new_runs.size() >= 1 and new_runs[new_runs.size() - 1]["aborted"], "flow B: abandoned task_run row marked aborted")
				check(int(recall_seen.get("words", 0)) == 4 and not new_runs.any(func(x): return str(x["task_id"]) == "word_recall") and not recall_seen.has("result"), "flow B: the words showed (4 after A), ending early skips the asking and saves nothing of it")
				check(not new_runs.is_empty() and int(new_runs[new_runs.size() - 1]["summary"]["trials"]) <= 1, "flow B: at most one trial completed in the abandoned run")
				if new_sessions.size() == 1:
					var tt: String = load("res://ui/summary.gd").time_text(new_sessions[0]["summary"])
					check(tt.ends_with(" seconds") or tt.ends_with(" second"), "flow B: the end screen counts the time spent answering: %s well spent" % tt)
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("C")
			"C":
				check(scene_name == "Summary", "flow C: ends on the summary scene")
				var games := new_runs.filter(func(x): return str(x["task_id"]) != "word_recall")
				if new_sessions.size() == 1:
					var n: int = new_sessions[0]["plan"].size()
					check(n >= 2 and overlay_texts.count("Next game") == n - 1 and overlay_texts.count("See summary") == 1, "flow C: every planned game came, each to its end page (%d planned: %s)" % [n, str(overlay_texts)])
					_clock_checks(new_sessions[0], 30, new_runs)
					check(games.all(func(x): return int(x["summary"]["trials"]) < int(Tasks.get_spec(str(x["task_id"])).training()["trials_per_round"])), "flow C: each game stopped in its first round (%s answers)" % str(games.map(func(x): return int(x["summary"]["trials"]))))
				check(new_runs.size() == games.size() + 1 and int(recall_seen.get("words", 0)) == 4 and int(recall_seen.get("choices", 0)) == 12, "flow C: after the time ran out, 4 words asked for out of 12")
				check(str(recall_seen.get("result", "")) == "0 of 4 right" and str(recall_seen.get("sub", "")).begins_with("The words were ") and int(Profile.difficulty_state.get("word_recall", {}).get("state", {}).get("words", 0)) == 3, "flow C: none right: the words shown, 3 words next time (%s)" % recall_seen.get("sub", ""))
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("D")
			"D":
				check(scene_name == "Assessments", "flow D: ended assessment returns to Assessments")
				check(int(Profile.series("spatial_span").get("parts_done", -1)) == 0, "flow D: an interrupted part leaves the check-up at 0 parts")
				check(overlay_texts.size() >= 1 and overlay_texts[0] == "Go", "flow D: fourth play shows the reminder with Go (%s)" % str(overlay_texts))
				check(new_runs.is_empty(), "flow D: End during instructions stores no game row (round 8: nothing answered, nothing counts)")
				if OS.get_environment("MG_FLOW_ONLY") != "": _finish()
				else: _start("F")
			"F":
				var tpr := int(Tasks.get_spec("stroop_gonogo").training()["trials_per_round"])
				check(scene_name == "Summary", "flow F: a replay ends on the summary")
				check(new_sessions.size() == 1 and new_sessions[0]["kind"] == "free_play" and not new_sessions[0]["aborted"] and not new_sessions[0].has("alertness"), "flow F: one free_play row, no check-in stored")
				check(new_runs.size() == 1 and new_runs[0]["task_id"] == "stroop_gonogo" and new_runs[0]["slot"] == "free_play" and new_runs[0]["mode"] == "training" and not new_runs[0]["aborted"], "flow F: one training run of the chosen game")
				check(not new_runs.is_empty() and int(new_runs[0]["summary"]["trials"]) == 2 * tpr, "flow F: Another round once, then Done: two rounds (%d trials)" % (int(new_runs[0]["summary"]["trials"]) if not new_runs.is_empty() else -1))
				check(overlay_texts.count("Another round") == 2, "flow F: every round ends on Another round / Done (%s)" % str(overlay_texts))
				check(Profile.sessions_count == int(before["sessions"]) and int(Profile.progression.get("streak_days", 0)) == int(before["streak"]), "flow F: not a session: session count and streak unchanged")
				check(int(Profile.progression.get("xp", 0)) > int(before["xp"]), "flow F: XP earned (%d -> %d)" % [int(before["xp"]), int(Profile.progression.get("xp", 0))])
				check(Profile.run_count("stroop_gonogo") == int(before["runs"]) + 1 and str(Profile.difficulty_state.get("stroop_gonogo", {}).get("updated_at", "")) != str(before["updated"]), "flow F: difficulty carried on and saved")
				check(titles.has("Stroop Go/No-Go · Round 2") and not clock_seen, "flow F: header shows the game and round, no clock (%s)" % str(titles.keys()))
				check(hud["diff_seen"] and hud["diff_mismatch"] == 0, "flow F: free play shows the difficulty bar too (%d frames, %d off)" % [hud["diff_checked"], hud["diff_mismatch"]])
				check(str(Profile.last_session_summary.get("mode", "")) == "free_play", "flow F: summary marked free play")
				var done := _find_button(get_tree().current_scene, "Done")
				if done:
					done.pressed.emit()
				await get_tree().create_timer(0.5).timeout
				var cs2 := get_tree().current_scene
				check(cs2 != null and cs2.name == "Games", "flow F: the summary's Done goes back to Games")
				_start("G")
			"G":
				check(scene_name == "Main", "flow G: End before the first answer goes straight back Home, no end screen")
				check(int(recall_seen.get("words", 0)) == 3 and overlay_texts.is_empty(), "flow G: ended on Word Recall's words (3 after C), before any game")
				check(new_sessions.is_empty() and new_runs.is_empty(), "flow G: no session row and no game row (%d, %d)" % [new_sessions.size(), new_runs.size()])
				check(Profile.sessions_count == int(before["sessions"]) and int(Profile.progression.get("streak_days", 0)) == int(before["streak"]) and str(Profile.progression.get("last_session_day", "")) == str(before["day"]), "flow G: session count and streak unchanged")
				check(Profile.last_session_summary.is_empty() and int(Profile.progression.get("xp", 0)) == int(before["xp"]), "flow G: no summary and no XP")
				_start("H")
			"H":
				var wr := new_runs.filter(func(x): return str(x["task_id"]) == "word_recall")
				new_runs = new_runs.filter(func(x): return str(x["task_id"]) != "word_recall")
				check(wr.size() == 1 and str(recall_seen.get("result", "")) == "2 of 3 right" and int(Profile.difficulty_state.get("word_recall", {}).get("state", {}).get("words", 0)) == 3, "flow H: 2 of 3 right: still 3 words next time")
				var ids: Array = new_runs.map(func(r): return str(r["task_id"]))
				check(scene_name == "Summary", "flow H: a Choose games session ends on the summary")
				check(new_sessions.size() == 1 and new_sessions[0]["plan"].size() == 2 and new_sessions[0]["plan"].all(func(s): return s.get("picked", false)), "flow H: the plan is the 2 picked games")
				check(ids.size() == 2 and ids.has("spatial_span") and ids.has("stroop_gonogo"), "flow H: both picked games played (%s)" % str(ids))
				if new_sessions.size() == 1:
					_clock_checks(new_sessions[0], 60, new_runs)
				check(overlay_texts.count("Next game") == 1 and overlay_texts.count("See summary") == 1, "flow H: the first game's end says Next game, the last one's See summary (%s)" % str(overlay_texts))
				_hud_checks(2, false)
				Profile.set_games_mode("auto")
				_finish()
			_:
				_finish()

	func _clock_checks(s: Dictionary, duration: int, runs: Array) -> void:
		## 18 Dec: each game's own part of the session's minutes, counted on its own clock.
		var secs: Array = s["plan"].map(func(sl): return int(sl.get("seconds", 0)))
		check(secs.reduce(func(a, b): return a + b, 0) == duration and secs.all(func(x): return x > 0), "flow %s: each game has its own part of the %d s (%s)" % [phase, duration, str(secs)])
		check(game_clocks == secs.map(func(x): return float(x)), "flow %s: each game's clock starts at its own part (%s)" % [phase, str(game_clocks)])
		var games := runs.filter(func(x): return x["mode"] == "training" and str(x["task_id"]) != "word_recall")
		check(games.size() == secs.size() and games.all(func(x): return x["summary"]["out_of_time"] and not x["aborted"]), "flow %s: every game played until its own time was up (%s)" % [phase, str(games.map(func(x): return x["summary"]["out_of_time"]))])
		check(hud["pill_in_game"] and not hud["pill_in_recall"], "flow %s: the clock shows in the games, not in Word Recall" % phase)

	func _find_button(n: Node, text: String) -> Button:
		if n is Button and (n as Button).text == text:
			return n
		for c in n.get_children():
			var b := _find_button(c, text)
			if b != null:
				return b
		return null

	func _finish() -> void:
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)
