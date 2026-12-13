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
	var eased := DifficultyEngine.eased(spec, {"span": 6, "isi_ms": 700, "grid": 3}, 2)
	check(eased["span"] == 4 and eased["isi_ms"] == 700, "engine: start-of-run easing on lead dimension")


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
	runner2.start_difficulty = Profile.start_difficulty(spec, 1)
	add_child(runner2)
	var s2: Dictionary = await runner2.run()
	check(int(s2["start_difficulty"]["span"]) == end_span - 1, "runner: second run starts one step below stored span")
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
	runner3.start_difficulty = Profile.start_difficulty(spec, 1)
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
	runner4.start_difficulty = Profile.start_difficulty(spec, 1)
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
