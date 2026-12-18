extends Node
## Headless phase 2 test. Run:
##   godot --headless --path . res://tests/sim_test.tscn
## Exit code 0 on success, 1 on failure.

var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var test_dir := "user://test_%d" % int(Time.get_unix_time_from_system())
	Store.set_base_dir(test_dir)
	Profile.reset_for_test()
	print("test dir: " + Store.abs_path())

	var spec := TaskSpec.load_from("res://tasks/spatial_span.json")
	check(spec != null, "spec loads")
	_test_scorer()
	_test_engine_worked_example(spec)
	await _test_runner(spec)
	_test_planner(spec)
	await _test_catch_games()
	await _test_new_look()
	await _test_grey_words()
	await _test_game_clock()

	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_scorer() -> void:
	var S := func(items, timed_out): return SequenceScorer.score({"expected": [1, 2, 3]}, {"items": items, "timed_out": timed_out}, null)
	var r: Dictionary = S.call([1, 2, 3], false)
	check(r["correct"] and r["credit"] == 1.0, "scorer: exact match")
	r = S.call([1, 3, 2], false)
	check(not r["correct"] and r["error_type"] == "order" and is_equal_approx(r["credit"], 1.0 / 3.0), "scorer: order error with partial credit")
	r = S.call([1, 7, 3], false)
	check(r["error_type"] == "intrusion", "scorer: intrusion")
	r = S.call([], true)
	check(r["error_type"] == "omission", "scorer: omission")
	r = S.call([1, 2], true)
	check(r["error_type"] == "timeout_partial", "scorer: timeout partial")
	r = ChoiceScorer.score({"expected": "none"}, {"items": ["red"]}, null)
	check(r["error_type"] == "commission" and r["responded"], "scorer: choice commission on no-go")
	r = ChoiceScorer.score({"expected": "none"}, {"items": []}, null)
	check(r["correct"] and not r["responded"], "scorer: choice correct withhold")
	r = SetScorer.score({"expected": ["a", "b"]}, {"items": ["a"]}, null)
	check(not r["correct"] and r["error_type"] == "omission" and is_equal_approx(r["credit"], 0.5), "scorer: set partial credit")
	r = SetScorer.score({"expected": []}, {"items": []}, null)
	check(r["correct"] and r["credit"] == 1.0, "scorer: empty set match")


func _test_engine_worked_example(spec: TaskSpec) -> void:
	## Mirrors design/04 section 8.
	var e := DifficultyEngine.new(spec, spec.start_difficulty())
	check(e.d["span"] == 3 and e.d["isi_ms"] == 800 and e.d["grid"] == 3, "engine: start (3, 800, 3)")
	check(is_equal_approx(spec.composite(e.d), (2.0 * 0.1 + 1.0 / 3.0 + 0.0) / 4.0), "engine: composite D uses weights")
	e.on_trial(true)
	var ch := e.on_trial(true)
	check(ch.get("dimension") == "span" and e.d["span"] == 4, "engine: two successes -> span 4")
	e.on_trial(true)
	e.on_trial(true)
	check(e.d["span"] == 5, "engine: span 5")
	ch = e.on_trial(false)
	check(ch.get("dimension") == "span" and e.d["span"] == 4, "engine: one failure undoes -> span 4")
	e.on_trial(true)
	ch = e.on_trial(true)
	check(ch.get("dimension") == "isi_ms" and e.d["isi_ms"] == 700, "engine: pointer moved on -> isi 700")
	check(e.d["span"] == 4 and e.d["grid"] == 3, "engine: other dimensions untouched")
	# bounds
	var hard := DifficultyEngine.new(spec, {"span": 12, "isi_ms": 400, "grid": 5})
	check(hard.harder("x").is_empty(), "engine: no change when everything is at max")
	var easy := DifficultyEngine.new(spec, spec.start_difficulty())
	for i in 10:
		easy.easier("x")
	check(easy.d["span"] == 2, "engine: easier clamps at min")
	var eased := DifficultyEngine.new(spec, {"span": 6, "isi_ms": 700, "grid": 3})
	eased.start_ease(2)
	check(eased.d["span"] == 4 and eased.d["isi_ms"] == 700, "engine: start-of-run easing on the lead setting when no steps are remembered")


func _test_runner(spec: TaskSpec) -> void:
	var pres := SimPresentation.new()
	pres.capacity = 5
	add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.mode = "training"
	runner.slot = "core"
	runner.session_id = "test-session"
	var counts := {"changes": 0, "trials": 0}   # Dictionary: lambdas capture locals by value
	runner.difficulty_changed.connect(func(_r, _t, _d, _o, _n, _w): counts["changes"] += 1)
	runner.trial_scored.connect(func(_r, _t, _m): counts["trials"] += 1)
	add_child(runner)
	var summary: Dictionary = await runner.run()

	var practice := int(spec.training()["practice_trials"])
	var expected_trials := int(spec.training()["rounds"]) * int(spec.training()["trials_per_round"])
	check(summary["trials"] == expected_trials, "runner: %d scored trials" % expected_trials)
	check(counts["trials"] == expected_trials + practice, "runner: practice trials ran on first run (%d)" % practice)
	check(pres.instructions_shown == 1 and pres.completions == 1, "runner: instructions and completion shown once")
	check(counts["changes"] >= 3, "runner: difficulty adapted (%d changes)" % counts["changes"])
	var end_span := int(summary["end_difficulty"]["span"])
	check(end_span >= 4 and end_span <= 7, "runner: span converged near capacity 5 (got %d)" % end_span)
	check(float(summary["accuracy"]) > 0.4 and float(summary["accuracy"]) < 0.95, "runner: accuracy in staircase range (%.2f)" % summary["accuracy"])

	var rows := Store.read_all("trials")
	check(rows.size() == expected_trials + practice, "storage: every trial on disk incl. practice (%d rows)" % rows.size())
	var practice_rows := rows.filter(func(r): return r.get("practice", false))
	check(practice_rows.size() == practice, "storage: practice rows flagged")
	var keys := ["task_run_id", "trial_index", "round_index", "difficulty", "difficulty_index", "seed", "expected", "response", "correct", "credit", "success", "rt_ms", "error_type", "feedback_kind", "ts"]
	var all_keys := true
	for r in rows:
		for k in keys:
			if not r.has(k):
				all_keys = false
		var D := float(r["difficulty_index"])
		if D < 0.0 or D > 1.0:
			all_keys = false
	check(all_keys, "storage: trial rows carry every schema column and D in [0,1]")
	check(rows[rows.size() - 1]["rt_ms"] == 600 and rows[rows.size() - 1]["latency_ms"] == 300, "storage: rt from onset (600 ms) and latency from input open (300 ms)")
	var with_conf := rows.filter(func(r): return r["confidence"] != null)
	check(with_conf.size() == int(spec.training()["rounds"]), "storage: one confidence rating per round (%d)" % with_conf.size())
	var runs := Store.read_all("task_runs")
	check(runs.size() == 1 and runs[0]["task_id"] == "spatial_span" and not runs[0]["aborted"], "storage: task_run row written")
	check(Profile.difficulty_state.has("spatial_span") and Profile.run_count("spatial_span") == 1, "profile: difficulty state and run count persisted")

	# second run starts eased from stored state, no practice
	var pres2 := SimPresentation.new()
	add_child(pres2)
	var runner2 := TaskRunner.new()
	runner2.spec = spec
	runner2.presentation = pres2
	runner2.rounds_override = 1
	var saved_undo: Array = Profile.difficulty_state["spatial_span"].get("undo", [])
	var back_k := "span"   # the lead setting when no step on a setting you can't see is kept
	for j in range(saved_undo.size() - 1, -1, -1):
		if not (spec.dims()[str(saved_undo[j])] as Dictionary).has("new_look"):
			back_k = str(saved_undo[j])
			break
	var start2 := Profile.start_point(spec, 1)
	runner2.start_difficulty = start2["state"]
	runner2.start_memory = start2["memory"]
	add_child(runner2)
	var s2: Dictionary = await runner2.run()
	check(not saved_undo.is_empty(), "runner: the steps made harder are saved with the difficulty (%d)" % saved_undo.size())
	check(is_equal_approx(float(s2["start_difficulty"][back_k]), float(summary["end_difficulty"][back_k]) - float(spec.dims()[back_k]["step"])), "runner: second run starts with the last step made harder taken back (%s)" % back_k)
	check(int(s2["trials"]) == int(spec.training()["trials_per_round"]), "runner: rounds_override respected")
	check(Store.read_all("trials").size() == expected_trials + practice + int(s2["trials"]), "runner: no practice on second run")

	# replay from Games (13 Dec): a round at a time until Done, no task-complete page
	var tpr := int(spec.training()["trials_per_round"])
	var pres3 := SimPresentation.new()
	pres3.replay_more = 2
	add_child(pres3)
	var runner3 := TaskRunner.new()
	runner3.spec = spec
	runner3.presentation = pres3
	runner3.slot = "free_play"
	runner3.open_ended = true
	var start3 := Profile.start_point(spec, 1)
	runner3.start_difficulty = start3["state"]
	runner3.start_memory = start3["memory"]
	add_child(runner3)
	var plays_before := Profile.run_count("spatial_span")
	var s3: Dictionary = await runner3.run()
	check(pres3.replay_pages == 3 and int(s3["trials"]) == 3 * tpr, "replay: Another round twice, then Done, plays 3 rounds (%d trials)" % int(s3["trials"]))
	check(pres3.completions == 0, "replay: ends on its round page, no task-complete page")
	check(Profile.run_count("spatial_span") == plays_before + 1 and Profile.difficulty_state["spatial_span"]["state"] == s3["end_difficulty"], "replay: one run counted and its difficulty stored")
	var conf3 := Store.read_all("trials").filter(func(r): return r["task_run_id"] == runner3.run_id and r["confidence"] != null)
	check(conf3.size() == 3, "replay: one confidence rating per round (%d)" % conf3.size())
	# X during round 2 keeps the difficulty reached in round 1
	var pres4 := SimPresentation.new()
	pres4.replay_more = 5
	add_child(pres4)
	var runner4 := TaskRunner.new()
	runner4.spec = spec
	runner4.presentation = pres4
	runner4.slot = "free_play"
	runner4.open_ended = true
	var start4 := Profile.start_point(spec, 1)
	runner4.start_difficulty = start4["state"]
	runner4.start_memory = start4["memory"]
	var ends4: Array = []
	runner4.round_ended.connect(func(_r, _i, s): ends4.append(s["difficulty"]))
	runner4.round_started.connect(func(_r, i, _d):
		if i == 1: runner4.abort())
	add_child(runner4)
	var s4: Dictionary = await runner4.run()
	check(s4["aborted"] and not ends4.is_empty() and Profile.difficulty_state["spatial_span"]["state"] == ends4[0], "replay: ended in round 2, round 1's difficulty is kept")

	# back during play (13 Dec): hold() drops the trial on screen, release() goes on with a new item
	var pres5 := SimPresentation.new()
	add_child(pres5)
	var runner5 := TaskRunner.new()
	runner5.spec = spec
	runner5.presentation = pres5
	runner5.rounds_override = 1
	runner5.practice_allowed = false
	var seen := {"seed": 0, "void_seed": -1, "kept_seed": -1, "holds": 0}
	runner5.trial_started.connect(func(_r, _i, _d, s): seen["seed"] = s)
	runner5.trial_stimulus.connect(func(_r, i, _st):
		if i == 2 and seen["holds"] == 0:
			seen["holds"] = 1
			seen["void_seed"] = seen["seed"]
			runner5.hold()
			runner5.release.call_deferred())
	runner5.trial_scored.connect(func(_r, i, _m):
		if i == 4 and seen["holds"] == 1:
			seen["holds"] = 2
			seen["kept_seed"] = seen["seed"]
			runner5.hold()
			runner5.release.call_deferred())
	add_child(runner5)
	var s5: Dictionary = await runner5.run()
	var rows5 := Store.read_all("trials").filter(func(r): return r["task_run_id"] == runner5.run_id)
	var idx5: Array = rows5.map(func(r): return int(r["trial_index"]))
	check(seen["holds"] == 2 and int(s5["trials"]) == tpr and idx5 == range(tpr), "back: the dropped trial is replaced, %d trials stored with no gap" % rows5.size())
	check(not rows5.any(func(r): return int(r["seed"]) == int(seen["void_seed"])), "back: the trial on screen when back came is not stored")
	check(rows5.any(func(r): return int(r["seed"]) == int(seen["kept_seed"])), "back: a trial already answered when back came still counts")
	check(not runner5.held and not s5["aborted"], "back: Keep playing runs on to the end")


func _test_planner(spec: TaskSpec) -> void:
	var plan := SessionPlanner.plan(300, [spec])
	check(plan.size() >= 3 and plan[0]["slot"] == "warm_up" and plan[plan.size() - 1]["slot"] == "cool_down", "planner: warm-up first, cool-down last")
	var total := 0.0
	for s in plan:
		total += SessionPlanner.estimate_s(spec, int(s["rounds"]))
	check(total <= 300.0 and total >= 180.0, "planner: 5 min plan estimates %.0f s" % total)
	var plan20 := SessionPlanner.plan(1200, [spec])
	var cores := plan20.filter(func(s): return s["slot"] == "core").size()
	check(cores >= 3, "planner: 20 min plan has %d core runs" % cores)


class NoTapSim extends GenericSimPresentation:
	## Round 8: a player who never taps, and remembers the rules page.
	var rules := ""

	func show_instructions(t: String, _f: bool) -> void:
		rules = t

	func open_input(_w: Dictionary) -> Dictionary:
		return {"items": [], "timed_out": true, "first_input_us": 0, "opened_us": _onset, "complete_us": _onset}


func _test_grey_words() -> void:
	## 18 Dec: Stroop shows exactly one grey word in each round of 24 (practice too), and
	## 1 in 20 in the test; grey words are no longer a difficulty step.
	var st := TaskSpec.load_from("res://tasks/stroop_gonogo.json")
	check(not st.dims().has("nogo_ratio") and not st.order().has("nogo_ratio"), "grey: no longer a difficulty step")
	var gen: GDScript = load("res://engine/generators/stroop_stream.gd")
	var d := st.start_difficulty()
	var g := RandomNumberGenerator.new()
	for s in 30:
		g.seed = 100 + s
		var ctx := {}
		var counts := {}
		for kind in [["practice", 8, "training"], ["round", 24, "training"], ["test", 60, "assessment"]]:
			ctx["block"] = {"id": "%s%d" % [kind[0], s], "length": kind[1], "mode": kind[2]}
			var greys: Array = []
			for at in kind[1]:
				ctx["block"]["at"] = at
				if str(gen.generate(d, st.generator_params(), g, ctx)["expected"]) == "none":
					greys.append(at)
			counts[kind[0]] = greys
		if (counts["practice"] as Array).size() != 1 or (counts["round"] as Array).size() != 1:
			check(false, "grey: one in practice and one in a round (seed %d: %s)" % [s, str(counts)])
			return
		var tg: Array = counts["test"]
		if tg.size() != 3 or int(tg[0]) >= 20 or int(tg[1]) < 20 or int(tg[1]) >= 40 or int(tg[2]) < 40:
			check(false, "grey: the test has one in each 20 (seed %d: %s)" % [s, str(tg)])
			return
	check(true, "grey: exactly one in practice (8) and in a round (24), one in each 20 of the test, 30 seeds")
	# a word shown again after Back keeps its place: the grey one comes back grey
	var ctx2 := {"block": {"id": 1, "length": 24, "mode": "training", "at": 0}}
	var first_grey := -1
	for at in 24:
		ctx2["block"]["at"] = at
		if str(gen.generate(d, st.generator_params(), g, ctx2)["expected"]) == "none":
			first_grey = at
			break
	ctx2["block"]["at"] = first_grey
	check(first_grey >= 0 and str(gen.generate(d, st.generator_params(), g, ctx2)["expected"]) == "none", "grey: a grey word shown again is still grey")
	# a whole game through the runner: practice 8, then 3 rounds of 24
	var r := TaskRunner.new()
	r.spec = st
	var pres := GenericSimPresentation.new()
	pres.p_correct = 1.0
	r.presentation = pres
	r.mode = "training"
	var stims: Array = []
	r.trial_stimulus.connect(func(_id, _i, s): stims.append(s))
	add_child(pres)
	add_child(r)
	await r.run()
	var per: Array = []
	for b in [[0, 8], [8, 32], [32, 56], [56, 80]]:
		per.append(stims.slice(b[0], b[1]).filter(func(s): return str(s["expected"]) == "none").size())
	check(stims.size() == 80 and per == [1, 1, 1, 1], "grey: a game has one grey word in practice and in each round (%d words, %s)" % [stims.size(), str(per)])
	r.queue_free()
	pres.queue_free()


func _clock_run(stop_at: int, wait_on_page: bool) -> Dictionary:
	## 18 Dec: a Start session game on its own clock. The session calls time_up() when
	## the clock reaches 0; here it comes at the stop_at-th item (practice counted), or on
	## the first round page when stop_at is -1. Returns the run, its summary and its items.
	var st := TaskSpec.load_from("res://tasks/stroop_gonogo.json")
	Profile.difficulty_state.erase(st.id)   # a first play: practice 8, then rounds of 24
	var r := TaskRunner.new()
	r.spec = st
	var pres := GenericSimPresentation.new()
	pres.p_correct = 1.0
	pres.wait_on_round_break = wait_on_page
	r.presentation = pres
	r.mode = "training"
	r.time_limit_s = 90.0
	r.pause_between_rounds = true
	var out := {"started": 0, "plays": Profile.run_count(st.id), "pages": 0}
	r.trial_started.connect(func(_id, _i, _d, _s):
		out["started"] += 1
		if int(out["started"]) == stop_at:
			r.time_up())
	pres.round_break_shown.connect(func(_info):
		out["pages"] += 1
		if stop_at < 0:
			r.time_up())
	add_child(pres)
	add_child(r)
	out["summary"] = await r.run()
	out["runner"] = r
	out["pres"] = pres
	out["row"] = Store.read_all("task_runs").filter(func(x): return str(x["id"]) == r.run_id)
	out["stored"] = Store.read_all("trials").filter(func(x): return str(x["task_run_id"]) == r.run_id).size()
	r.queue_free()
	pres.queue_free()
	return out


func _test_game_clock() -> void:
	## 18 Dec: each game of a Start session has its own clock. Rounds go on until the
	## time is up; then the game stops at once: the item on screen is dropped unless
	## its answer is stored, a round page closes, and the end page comes.
	var a := await _clock_run(8 + 4 * 24 + 6, false)   # the 6th item of round 5
	var s: Dictionary = a["summary"]
	check(int(s["trials"]) == 4 * 24 + 5 and s["out_of_time"] and not s["aborted"], "clock: rounds go on past the planned 3; at 0 the item on screen is dropped (%d answers counted)" % int(s["trials"]))
	check(int(a["stored"]) == 8 + 4 * 24 + 5 and int(s["answered"]) == 8 + 4 * 24 + 5, "clock: the dropped item is not stored (%d stored)" % int(a["stored"]))
	var last: Dictionary = a["pres"].completion.get("last_round", {})
	check(last.get("partial", false) and (last.get("outcomes", []) as Array).size() == 5 and int(last.get("rounds", -1)) == 0 and int(last.get("round_index", -1)) == 4, "clock: the end page's last round is the 5 answers of round 5 (%d)" % (last.get("outcomes", []) as Array).size())
	check(int(a["pres"].completion.get("trials", -1)) == int(s["trials"]) and int(a["pages"]) == 4, "clock: the end page came, after 4 round pages")
	check(Profile.run_count("stroop_gonogo") == int(a["plays"]) + 1 and Profile.difficulty_state.has("stroop_gonogo"), "clock: the game counts and keeps its level")
	check(str(a["pres"].context.get("next_label", "")) == "" and a["pres"]._meta_line() == "1:30 to play · the first 8 are practice", "clock: the rules page says the game's time (%s)" % a["pres"]._meta_line())
	var b := await _clock_run(-1, true)   # on the first round page, which waits for a tap
	s = b["summary"]
	var last_b: Dictionary = b["pres"].completion.get("last_round", {})
	check(int(s["trials"]) == 24 and s["out_of_time"] and int(b["pages"]) == 1 and int(b["pres"].completion.get("trials", -1)) == 24, "clock: at 0 on a round page the page closes and the end page comes (%d answers)" % int(s["trials"]))
	check(not last_b.get("partial", false) and int(last_b.get("round_index", -1)) == 0 and (last_b.get("outcomes", []) as Array).size() == 24, "clock: the last round is the full round 1")
	var c := await _clock_run(3, false)   # the 3rd practice item
	s = c["summary"]
	check(int(s["trials"]) == 0 and int(s["answered"]) == 2 and s["out_of_time"], "clock: at 0 in practice nothing is counted (%d practice answers)" % int(s["answered"]))
	check(Profile.run_count("stroop_gonogo") == int(c["plays"]) and not Profile.difficulty_state.has("stroop_gonogo"), "clock: at 0 in practice the game keeps its play count and has no level yet: practice again next time")
	check((c["row"] as Array).size() == 1, "clock: the time spent practising still shows in Reports (one game row)")
	var d := await _clock_run(1, false)   # before the first answer
	check(int(d["summary"]["answered"]) == 0 and (d["row"] as Array).is_empty(), "clock: at 0 before the first answer, no game row (as when left before it)")


func _catch_run(id: String, pres: GenericSimPresentation, mode: String, practice: bool, seen: Dictionary) -> TaskRunner:
	var r := TaskRunner.new()
	r.spec = TaskSpec.load_from("res://tasks/%s.json" % id)
	r.presentation = pres
	r.mode = mode
	r.rounds_override = 1
	r.practice_allowed = practice
	r.practice_turn.connect(func(_r, n, total): seen["practice"] = int(seen.get("practice", 0)) + 1; seen["total"] = total; seen["last"] = n)
	add_child(pres)
	add_child(r)
	return r


func _test_catch_games() -> void:
	## Round 8 (15 Dec, mockup 10): Dual N-Back, Dual Task and Vigilance Stream count
	## only what you should tap.
	var cc := TaskRunner.catch_counts({"expected": ["position_match"]}, ["position_match", "color_match"], false)
	check(cc == {"targets": 1, "caught": 1, "false_taps": 1}, "catch: a catch and a wrong tap %s" % cc)
	cc = TaskRunner.catch_counts({"expected": "none"}, [], false)
	check(cc == {"targets": 0, "caught": 0, "false_taps": 0}, "catch: nothing to tap, left alone")
	cc = TaskRunner.catch_counts({"expected": "go"}, ["go"], true)
	check(cc == {"targets": 1, "caught": 0, "false_taps": 1}, "catch: a tap too early is a wrong tap")
	check(TaskRunner.outcome_of({"targets": 0, "caught": 0, "false_taps": 0}) == "none", "catch: a turn with nothing to tap, left alone, gets no dot")
	check(TaskRunner.outcome_of({"targets": 2, "caught": 2, "false_taps": 0}) == "correct", "catch: all caught is right")
	check(TaskRunner.outcome_of({"targets": 1, "caught": 0, "false_taps": 0}) == "slow", "catch: nothing tapped is missed")
	check(TaskRunner.outcome_of({"targets": 2, "caught": 1, "false_taps": 0}) == "wrong", "catch: part right is wrong (Not quite)")
	check(TaskRunner.outcome_of({"targets": 0, "caught": 0, "false_taps": 1}) == "wrong", "catch: a wrong tap on a turn with nothing to tap is wrong")
	check(is_equal_approx(AbilityIndex.catch_score(9, 2, 12), 7.0 / 12.0) and AbilityIndex.catch_score(0, 0, 11) == 0.0 and AbilityIndex.catch_score(2, 5, 4) == 0.0, "catch: caught take away wrong taps, out of what to tap, never below 0")
	var nb := TaskSpec.load_from("res://tasks/dual_nback.json")
	check(DifficultyEngine.new(nb, nb.start_difficulty()).on_round(0.5).is_empty(), "catch: 50% keeps the level")
	check(not DifficultyEngine.new(nb, nb.start_difficulty()).on_round(0.49).is_empty(), "catch: under 50% goes down")
	check(not DifficultyEngine.new(nb, nb.start_difficulty()).on_round(0.8).is_empty(), "catch: 80% goes up")

	# an assessment first: its rules say 1 step back (its first level), a step with no taps fails
	var seen := {}
	var pa := NoTapSim.new()
	var ra := _catch_run("dual_nback", pa, "assessment", true, seen)
	var sa: Dictionary = await ra.run()
	check(pa.rules.contains("1 step back"), "catch: the assessment's rules say 1 step back")
	check(int(seen.get("practice", 0)) == 6 and int(seen.get("total", 0)) == 6, "catch: practice turns are counted for the top line (%s)" % seen)
	var lv: Array = sa.get("details", {}).get("levels", [])
	check(float(sa.get("raw_score", -1.0)) == 0.0 and lv.size() == 1 and float(lv[0].get("score", -1.0)) == 0.0, "catch: no taps fails the first assessment step %s" % [lv])
	var arows := Store.read_all("assessments").filter(func(r): return str(r["task_id"]) == "dual_nback")
	check(not arows.is_empty() and str(arows[-1].get("band", "")) == "catch-score", "catch: the assessment row is stamped with the new edition")

	# the first training game still starts with practice; no taps scores 0 and goes down
	for id in ["dual_nback", "dual_task", "vigilance_stream"]:
		seen = {}
		var r := _catch_run(id, NoTapSim.new(), "training", id == "dual_nback", seen)
		var s: Dictionary = await r.run()
		var c: Dictionary = s.get("catch", {})
		var info: Dictionary = r._last_round_info
		var outs: Array = info.get("outcomes", [])
		var with_targets := Store.read_all("trials").filter(func(m): return str(m["task_run_id"]) == r.run_id and not m.get("practice", false) and int(m.get("targets", 0)) > 0).size()
		if id == "dual_nback":
			check(int(seen.get("practice", 0)) == 6, "catch: the first training game starts with practice, even after an assessment")
		check(float(s["accuracy"]) == 0.0 and int(c.get("caught", -1)) == 0 and int(c.get("false_taps", -1)) == 0 and int(c.get("targets", 0)) > 0, "%s: no taps scores 0%% %s" % [id, c])
		check(outs.size() == with_targets and outs.all(func(o): return o == "slow") and outs.size() < int(s["trials"]), "%s: only turns with something to tap get a dot, each missed (%d of %d)" % [id, outs.size(), int(s["trials"])])
		check(r.spec.composite(s["end_difficulty"]) < r.spec.composite(s["start_difficulty"]), "%s: no taps goes down a level" % id)
		check(str(info.get("catch", {}).get("label", "")) == TaskRunner.catch_label(r.spec), "%s: the round page names what was caught" % id)

	# a perfect game: everything caught, no wrong taps, up a level
	var perfect := GenericSimPresentation.new()
	perfect.p_correct = 1.0
	var rp := _catch_run("dual_nback", perfect, "training", false, {})
	var sp: Dictionary = await rp.run()
	var cp: Dictionary = sp.get("catch", {})
	check(float(sp["accuracy"]) == 1.0 and int(cp["caught"]) == int(cp["targets"]) and int(cp["false_taps"]) == 0, "dual_nback: a perfect game scores 100%% %s" % cp)
	check(rp.spec.composite(sp["end_difficulty"]) > rp.spec.composite(sp["start_difficulty"]), "dual_nback: a perfect game goes up a level")
	# 18 Dec: the steps back went up after the last round, so the end page says so
	var n_end := int(sp["end_difficulty"]["n"])
	var note: Dictionary = perfect.completion.get("note", {})
	check(int(sp["start_difficulty"]["n"]) != n_end and note.get("text", "") == "Now at %d steps back" % n_end and bool(note.get("up", false)), "dual_nback: the end page says the new steps back (%s)" % str(note))
	check(str(rp._last_round_info.get("note", {}).get("text", "")) == "Next round: %d steps back" % n_end, "dual_nback: the round page says the next round's steps back")
	var nb2 := TaskSpec.load_from("res://tasks/dual_nback.json")
	var down := TaskRunner.change_note(nb2, {"n": 2, "isi_ms": 2500, "modalities_count": 2}, {"n": 1, "isi_ms": 2500, "modalities_count": 2}, "round")
	check(down.get("text", "") == "Next round: 1 step back" and not bool(down.get("up", true)), "dual_nback: going down says 1 step back (%s)" % str(down))
	check(TaskRunner.change_note(nb2, {"n": 2, "isi_ms": 2500}, {"n": 2, "isi_ms": 2250}, "round").is_empty(), "dual_nback: no note when only the time changes")


func _test_new_look() -> void:
	## Round 8 (15 Dec, mockups 8 and 9): a change you can see shows on its own before the
	## next item, and the next 3 answers can't change the level.
	var fl := TaskSpec.load_from("res://tasks/flanker_search.json")
	check(fl.format_dim("flankers", 4) == "5" and fl.shown_number("flankers", 2) == 3, "look: Flanker counts the whole row")
	check(fl.on_grid("flankers", 3) == 2 and fl.on_grid("flankers", 5) == 4 and fl.on_grid("flankers", 6) == 6, "look: a saved row of 4 or 6 moves down to 3 or 5")
	var gen: GDScript = load("res://engine/generators/flanker_search.gd")
	var g := RandomNumberGenerator.new()
	g.seed = 5
	for n in [2, 3, 4, 6]:
		var st: Dictionary = gen.generate({"flankers": n, "incongruent_ratio": 0.5, "response_window_ms": 1000}, fl.generator_params(), g, {})
		check(int(st["left_flankers"]) == int(st["right_flankers"]), "look: a row of arrows has a real middle (%d side arrows)" % n)
	# Symbol Coding: the old pairs keep their places when a symbol joins or leaves
	var sc := TaskSpec.load_from("res://tasks/symbol_coding.json")
	var sgen: GDScript = load("res://engine/generators/symbol_coding.gd")
	var ctx := {}
	var s5: Dictionary = sgen.generate({"key_size": 5, "response_window_ms": 2400}, sc.generator_params(), g, ctx)
	var s6: Dictionary = sgen.generate({"key_size": 6, "response_window_ms": 2400}, sc.generator_params(), g, ctx)
	var s5b: Dictionary = sgen.generate({"key_size": 5, "response_window_ms": 2400}, sc.generator_params(), g, ctx)
	check((s6["legend"] as Array).slice(0, 5) == s5["legend"] and (s6["legend"] as Array).size() == 6, "look: a new symbol joins the key at the end")
	check(s5b["legend"] == s5["legend"], "look: going back takes the last symbol away")
	# the words at the top
	var cr := TaskSpec.load_from("res://tasks/choice_reaction.json")
	var labels: Dictionary = cr.default_presentation().get("params", {}).get("option_labels", {})
	var d2 := cr.start_difficulty()
	var d3 := d2.duplicate()
	d3["alternatives"] = 3
	var lk := TaskRunner.new_look(cr, labels, d2, d3, {"options": ["red", "green"]}, {"options": ["red", "green", "blue"]})
	check(lk.get("text", "") == "New colour: BLUE" and lk.get("added", []) == ["blue"] and lk.get("up", false), "look: Choice Reaction says New colour: BLUE (%s)" % lk)
	lk = TaskRunner.new_look(cr, labels, d3, d2, {"options": ["red", "green", "blue"]}, {"options": ["red", "green"]})
	check(lk.get("text", "") == "Back to 2 colours" and (lk.get("added", []) as Array).is_empty(), "look: Back to 2 colours (%s)" % lk)
	var dw := d2.duplicate()
	dw["response_window_ms"] = 900
	check(TaskRunner.new_look(cr, labels, d2, dw, {}, {}).is_empty(), "look: less time to answer doesn't pause")
	check(TaskRunner.new_look(cr, labels, {}, d3, {}, {}).is_empty(), "look: the first item of a game doesn't pause")
	var k5 := sc.start_difficulty()
	var k6 := k5.duplicate()
	k6["key_size"] = 6
	lk = TaskRunner.new_look(sc, {}, k5, k6, {"options": ["1", "2", "3", "4", "5"]}, {"options": ["1", "2", "3", "4", "5", "6"], "legend": s6["legend"]})
	check(lk.get("text", "") == "New symbol: %s = 6" % str(s6["legend"][5]), "look: Symbol Coding names the new pair (%s)" % lk)
	lk = TaskRunner.new_look(sc, {}, k6, k5, {}, {})
	check(lk.get("text", "") == "Back to 5 symbols", "look: Back to 5 symbols (%s)" % lk)
	var f2 := fl.start_difficulty()
	var f4 := f2.duplicate()
	f4["flankers"] = 4
	check(TaskRunner.new_look(fl, {}, f2, f4, {}, {}).get("text", "") == "Longer rows: 5 arrows", "look: Longer rows: 5 arrows")
	check(TaskRunner.new_look(fl, {}, f4, f2, {}, {}).get("text", "") == "Back to 3 arrows", "look: Back to 3 arrows")
	var ns := TaskSpec.load_from("res://tasks/number_sprint.json")
	var o1 := ns.start_difficulty()
	var o2 := o1.duplicate()
	o2["operations"] = 2
	var o3 := o1.duplicate()
	o3["operations"] = 3
	check(TaskRunner.new_look(ns, {}, o1, o2, {"options": ["1", "2"]}, {"options": ["3", "4"]}).get("text", "") == "New: take-away sums", "look: New: take-away sums")
	check(TaskRunner.new_look(ns, {}, o2, o3, {}, {}).get("text", "") == "New: times sums", "look: New: times sums")
	check(TaskRunner.new_look(ns, {}, o3, o2, {}, {}).get("text", "") == "Back to plus and take-away sums", "look: Back to plus and take-away sums")
	check(TaskRunner.new_look(ns, {}, o2, o1, {}, {}).get("text", "") == "Back to plus sums only", "look: Back to plus sums only")
	check((TaskRunner.new_look(ns, {}, o1, o2, {"options": ["1", "2"]}, {"options": ["3", "4"]}).get("added", []) as Array).is_empty(), "look: Number Sprint rings no button")
	for id in ["spatial_span", "grid_recall"]:
		var gs := TaskSpec.load_from("res://tasks/%s.json" % id)
		var a3 := gs.start_difficulty()
		var a4 := a3.duplicate()
		a4["grid"] = 4
		check(TaskRunner.new_look(gs, {}, a3, a4, {}, {}).get("text", "") == "Bigger grid: 4 by 4" and TaskRunner.new_look(gs, {}, a4, a3, {}, {}).get("text", "") == "Back to 3 by 3", "look: %s says Bigger grid: 4 by 4 and Back to 3 by 3" % id)
	# the hold: after a change you can see, 3 answers, even wrong ones, can't change the level
	var eng := DifficultyEngine.new(cr, d2)
	var ch := {}
	var guard := 0
	while guard < 40:
		guard += 1
		ch = eng.on_trial(true)
		if str(ch.get("dimension", "")) == "alternatives":
			break
	check(str(ch.get("dimension", "")) == "alternatives" and eng.hold == 3, "look: a new colour holds the level for 3 answers (%s, hold %d)" % [ch, eng.hold])
	var held_changes := 0
	for i in 3:
		if not eng.on_trial(false).is_empty():
			held_changes += 1
	check(held_changes == 0, "look: 3 wrong answers while settling in change nothing")
	var after := eng.on_trial(false)
	check(str(after.get("dimension", "")) == "alternatives" and eng.hold == 3, "look: then a miss takes the colour away, with its own pause (%s)" % after)
	var eng2 := DifficultyEngine.new(cr, d2)
	var first := eng2.on_trial(true)
	first = eng2.on_trial(true)
	first = eng2.on_trial(true)
	check(str(first.get("dimension", "")) == "response_window_ms" and eng2.hold == 0, "look: less time to answer doesn't hold the level (%s)" % first)
	# a whole game: the pause comes before the item after the change, with its words
	var pres := GenericSimPresentation.new()
	pres.p_correct = 1.0
	var r := TaskRunner.new()
	r.spec = cr
	r.presentation = pres
	r.mode = "training"
	r.rounds_override = 1
	r.trials_override = 30
	r.practice_allowed = false
	var events := []
	r.new_look_shown.connect(func(_id, i, look): events.append([i, look]))
	var changes := []
	r.difficulty_changed.connect(func(_id, i, dim, _o, _n, _why): changes.append([i, dim]))
	add_child(pres)
	add_child(r)
	await r.run()
	var colour_changes := changes.filter(func(c): return c[1] == "alternatives")
	check(not colour_changes.is_empty() and not events.is_empty(), "look: a perfect game adds a colour and pauses (%s / %s)" % [changes, events])
	if not colour_changes.is_empty() and not events.is_empty():
		check(int(events[0][0]) == int(colour_changes[0][0]) + 1 and str(events[0][1].get("text", "")).begins_with("New colour: "), "look: the pause comes right before the next item (%s)" % [events[0]])
		check(pres.looks.size() == events.size(), "look: the game showed each pause")
	r.queue_free()
	pres.queue_free()
	# a saved Flanker row of 4 starts as a row of 3
	var keep: Dictionary = Profile.difficulty_state.duplicate(true)
	var fd := fl.start_difficulty()
	fd["flankers"] = 3
	Profile.difficulty_state["flanker_search"] = {"state": fd, "reach": fl.composite(fd), "updated_at": Store.now()}
	check(int(Profile.start_difficulty(fl, 0)["flankers"]) == 2, "look: a saved row of 4 starts as a row of 3")
	fd = fd.duplicate()
	fd["flankers"] = 5
	Profile.difficulty_state["flanker_search"] = {"state": fd, "reach": fl.composite(fd), "updated_at": Store.now()}
	Profile.check_age_bands()
	check(int(Profile.difficulty_state["flanker_search"]["state"]["flankers"]) == 4, "look: a saved row of 6 is stored as a row of 5")
	Profile.difficulty_state = keep
