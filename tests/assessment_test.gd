extends Node
## Phase 3 headless test: ladder and fixed-block assessments, ability index math,
## skill profile, reassessment status.
## Run: godot --headless --path . res://tests/assessment_test.tscn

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
	Store.set_base_dir("user://test_assess_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	_test_math()
	await _test_ladder()
	await _test_fixed_block()
	_test_profile()
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_math() -> void:
	check(absf(AbilityIndex.z_from_p(0.975) - 1.96) < 0.01, "math: inverse normal z(0.975) = 1.96")
	check(absf(AbilityIndex.z_from_p(0.5)) < 1e-6, "math: z(0.5) = 0")
	check(AbilityIndex.median([5, 1, 3]) == 3.0 and AbilityIndex.median([4, 1, 3, 2]) == 2.5, "math: median odd and even")
	var span := Tasks.get_spec("spatial_span")
	var rows := [
		{"id": "a", "task_id": "spatial_span", "raw_score": 4.33, "direction": "higher_better", "ts": "2026-12-01 10:00:00"},
		{"id": "b", "task_id": "spatial_span", "raw_score": 4.67, "direction": "higher_better", "ts": "2026-12-03 10:00:00"},
		{"id": "c", "task_id": "spatial_span", "raw_score": 5.67, "direction": "higher_better", "ts": "2026-12-15 10:00:00"},
	]
	var h := AbilityIndex.history(span, rows)
	check(h.size() == 3 and absf(float(h[2]["mu"]) - 4.5) < 1e-6, "index: baseline mu is mean of first two")
	check(int(round(float(h[2]["self_index"]))) == 122 and not h[2]["provisional"], "index: worked example gives 122")
	var one := AbilityIndex.history(span, [rows[0]])
	check(one[0]["provisional"] and absf(float(one[0]["self_index"]) - 100.0) < 1e-6, "index: single assessment is provisional at 100")
	var stroop := Tasks.get_spec("stroop_gonogo")
	var lrows := [
		{"id": "d", "task_id": "stroop_gonogo", "raw_score": 600.0, "direction": "lower_better", "ts": "2026-12-01 10:00:00"},
		{"id": "e", "task_id": "stroop_gonogo", "raw_score": 580.0, "direction": "lower_better", "ts": "2026-12-02 10:00:00"},
		{"id": "f", "task_id": "stroop_gonogo", "raw_score": 520.0, "direction": "lower_better", "ts": "2026-12-09 10:00:00"},
	]
	var lh := AbilityIndex.history(stroop, lrows)
	check(absf(float(lh[2]["self_index"]) - 117.5) < 0.01, "index: lower-better direction flips sign (117.5)")
	var prof := AbilityIndex.skill_profile([span, stroop], rows + lrows)
	check(prof.has("1.1.4.2") and int(round(float(prof["1.1.4.2"]["index"]))) == 122, "profile: primary skill carries task index")
	check(prof.has("1.1.1.1") and prof["1.1.1.1"]["tasks"] == ["spatial_span"], "profile: secondary skill listed")
	check(prof.has("1.5.1.1") and float(prof["1.5.1.1"]["trend_per_week"]) > 0.0, "profile: trend positive for improving stroop")
	var fb := AbilityIndex.fixed_block_score("ies", [
		{"correct": true, "rt_ms": 500, "signal": true}, {"correct": true, "rt_ms": 700, "signal": true},
		{"correct": false, "rt_ms": 400, "signal": true}, {"correct": true, "rt_ms": -1, "signal": false},
		{"correct": false, "rt_ms": 300, "signal": false},
	])
	check(absf(float(fb["raw_score"]) - 600.0 / 0.6) < 0.01, "score: ies = median rt / accuracy")
	check(fb["details"]["hits"] == 2 and fb["details"]["false_alarms"] == 1 and float(fb["details"]["dprime"]) > 0.0, "score: d-prime from hits and false alarms")


func _test_ladder() -> void:
	var spec := Tasks.get_spec("spatial_span")
	for i in 2:
		var pres := SimPresentation.new()
		pres.capacity = 5
		pres.rng.seed = 100 + i
		add_child(pres)
		var runner := TaskRunner.new()
		runner.spec = spec
		runner.presentation = pres
		runner.mode = "assessment"
		add_child(runner)
		var fb := {"n": 0}
		runner.feedback_shown.connect(func(_r, _t, kind): if kind != "none": fb["n"] += 1)
		var s: Dictionary = await runner.run()
		check(s["mode"] == "assessment" and s.has("raw_score"), "ladder %d: assessment summary carries raw score (%.2f)" % [i + 1, float(s["raw_score"])])
		check(float(s["raw_score"]) >= 2.0 and float(s["raw_score"]) <= 4.5, "ladder %d: capacity-5 player scores between levels 2 and 4.5" % (i + 1))
		check(fb["n"] == 0, "ladder %d: no per-trial feedback in assessment" % (i + 1))
		check(s["details"]["highest_passed"] >= 2, "ladder %d: highest passed level >= 2" % (i + 1))
	var arows := Store.read_all("assessments").filter(func(r): return r["task_id"] == "spatial_span")
	check(arows.size() == 2 and arows[0]["is_baseline"] and arows[1]["is_baseline"], "ladder: two baseline assessment rows stored")
	var ability := Store.read_all("ability")
	check(ability.size() == 2 and not ability[1]["provisional"] and ability[0]["provisional"], "ladder: ability rows, second no longer provisional")
	check(Profile.ability_cache.has("spatial_span") and Profile.assessment_status("spatial_span") == "ok", "ladder: profile cache and status up to date")
	var trials := Store.read_all("trials").filter(func(r): return r["mode"] == "assessment")
	var fam := trials.filter(func(r): return r["practice"])
	check(fam.size() == int(spec.data["assessment"]["familiarization_trials"]), "ladder: familiarization trials only on first run (%d)" % fam.size())
	check(Profile.difficulty_state.is_empty(), "ladder: assessment never writes training difficulty state")


func _test_fixed_block() -> void:
	var spec := Tasks.get_spec("stroop_gonogo")
	check(spec != null, "stroop spec loads")
	var pres := SimChoicePresentation.new()
	add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.mode = "assessment"
	add_child(runner)
	var s: Dictionary = await runner.run()
	check(s["score_type"] == "ies", "fixed block: score type ies")
	check(int(s["trials"]) == int(spec.data["assessment"]["trials"]), "fixed block: %d trials" % int(s["trials"]))
	check(float(s["raw_score"]) > 450.0 and float(s["raw_score"]) < 700.0, "fixed block: ies near 500/0.9 (got %.0f)" % float(s["raw_score"]))
	check(float(s["details"]["dprime"]) > 1.0, "fixed block: d-prime > 1 (got %.2f)" % float(s["details"]["dprime"]))
	var row: Dictionary = Store.read_all("assessments").filter(func(r): return r["task_id"] == "stroop_gonogo")[0]
	check(row["direction"] == "lower_better" and row["is_baseline"], "fixed block: assessment row direction and baseline flag")
	# training run with the choice sim: success rule correct_within_limit and adaptation
	var pres2 := SimChoicePresentation.new()
	add_child(pres2)
	var r2 := TaskRunner.new()
	r2.spec = spec
	r2.presentation = pres2
	r2.rounds_override = 2
	add_child(r2)
	var s2: Dictionary = await r2.run()
	check(float(s2["reach"]) > float(spec.composite(spec.start_difficulty())), "training: stroop difficulty rose with a 90%% player (reach %.2f)" % float(s2["reach"]))
	var tr := Store.read_all("trials").filter(func(r): return r["task_run_id"] == r2.run_id and not r["practice"])
	var withheld_ok := tr.filter(func(r): return not r["signal"] and r["correct"] and r["success"])
	check(withheld_ok.size() > 0, "training: correct withholding counts as success")


func _test_profile() -> void:
	Profile.assessment_meta["spatial_span"]["sessions_count"] = -20
	check(Profile.assessment_status("spatial_span") == "due", "status: due after 10 sessions")
	Profile.assessment_meta["spatial_span"]["sessions_count"] = Profile.sessions_count
	Profile.assessment_meta["spatial_span"]["ts"] = "2026-01-01 00:00:00"
	check(Profile.assessment_status("spatial_span") == "due", "status: due after 14 days")
	check(Profile.assessment_status("dual_nback") == "baseline", "status: unassessed task needs baseline")
