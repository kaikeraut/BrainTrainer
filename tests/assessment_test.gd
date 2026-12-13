extends Node
## Phase 3 headless test: ladder and fixed-block assessments, ability index math,
## skill profile, reassessment status, and (13 Dec) the three 1-minute parts.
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
	await _test_parts()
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
	check(h.size() == 3 and absf(float(h[2]["mu"]) - 4.33) < 1e-6, "index: baseline mu is the first completed series")
	check(int(round(float(h[2]["self_index"]))) == 125 and not h[2]["provisional"], "index: worked example gives 125")
	var one := AbilityIndex.history(span, [rows[0]])
	check(not one[0]["provisional"] and absf(float(one[0]["self_index"]) - 100.0) < 1e-6, "index: a finished baseline alone is 100, not provisional")
	var part := AbilityIndex.history(span, [{"id": "p", "raw_score": 4.0, "direction": "higher_better", "ts": "2026-12-01 10:00:00", "provisional": true}])
	check(part[0]["provisional"], "index: a series in progress is provisional")
	var stroop := Tasks.get_spec("stroop_gonogo")
	var lrows := [
		{"id": "d", "task_id": "stroop_gonogo", "raw_score": 600.0, "direction": "lower_better", "ts": "2026-12-01 10:00:00"},
		{"id": "e", "task_id": "stroop_gonogo", "raw_score": 580.0, "direction": "lower_better", "ts": "2026-12-02 10:00:00"},
		{"id": "f", "task_id": "stroop_gonogo", "raw_score": 520.0, "direction": "lower_better", "ts": "2026-12-09 10:00:00"},
	]
	var lh := AbilityIndex.history(stroop, lrows)
	check(absf(float(lh[2]["self_index"]) - 120.0) < 0.01, "index: lower-better direction flips sign (120)")
	var prof := AbilityIndex.skill_profile([span, stroop], rows + lrows)
	check(prof.has("1.1.4.2") and int(round(float(prof["1.1.4.2"]["index"]))) == 125, "profile: primary skill carries task index")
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
		check(float(s["raw_score"]) >= 2.0 and float(s["raw_score"]) <= 5.5, "ladder %d: capacity-5 player scores between levels 2 and 5.5" % (i + 1))
		check(fb["n"] == 0, "ladder %d: no per-trial feedback in assessment" % (i + 1))
		check(s["details"]["highest_passed"] >= 2, "ladder %d: highest passed level >= 2" % (i + 1))
	var arows := Store.read_all("assessments").filter(func(r): return r["task_id"] == "spatial_span")
	check(arows.size() == 2 and arows[0]["is_baseline"] and not arows[1]["is_baseline"], "ladder: the first row is the baseline, the second a check-up")
	var ability := Store.read_all("ability")
	check(ability.size() == 2 and not ability[0]["provisional"] and not ability[1]["provisional"], "ladder: ability rows of finished assessments are final")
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


func _run_part(spec: TaskSpec, series: Dictionary, pres: PresentationBase) -> Dictionary:
	add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.mode = "assessment"
	runner.assessment_series = series
	add_child(runner)
	var s: Dictionary = await runner.run()
	pres.queue_free()
	runner.queue_free()
	return s


func _test_parts() -> void:
	## 13 Dec: a baseline or check-up is three parts of about a minute. A ladder's
	## climb carries over between parts; a finished climb ends its part and the
	## next part climbs again; the score is the mean of the climbs.
	Store.set_base_dir("user://test_assess_parts_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	var span := Tasks.get_spec("spatial_span")
	var per_part := TaskRunner.part_trials(span)
	check(per_part == 8, "parts: a spatial_span part is %d trials, about a minute at 8 s" % per_part)
	var series := Profile.start_series("spatial_span")
	check(str(series["kind"]) == "baseline" and Profile.next_auto_part() == "spatial_span", "parts: a new player's first baseline is spatial_span")
	var counts: Array = []
	var last := {}
	for part in Profile.PARTS:
		var pres := SimPresentation.new()
		pres.capacity = 99
		pres.p_hit = 1.0
		last = await _run_part(span, series, pres)
		counts.append(int(last["trials"]))
		if part == 0:
			check(int(Profile.series("spatial_span").get("parts_done", 0)) == 1 and Store.read_all("assessments").is_empty(), "parts: after part 1 the series is saved and nothing is final")
			var partial := Profile.assessment_rows_with_partial()
			check(partial.size() == 1 and partial[0]["provisional"], "parts: part 1 already gives a provisional index")
			check(Profile.task_state("spatial_span") == "in_progress" and Profile.next_auto_part() == "spatial_span", "parts: the series in progress opens the next session")
			check(not last.get("series_complete", true) and int(last["series_parts_done"]) == 1, "parts: summary says part 1 of 3")
	var fam := Store.read_all("trials").filter(func(r): return r["practice"])
	check(fam.size() == int(span.data["assessment"]["familiarization_trials"]), "parts: familiarization only before part 1 (%d)" % fam.size())
	check(counts == [per_part, per_part, per_part], "parts: each part ran %d trials (%s)" % [per_part, str(counts)])
	check(last.get("series_complete", false) and Profile.series("spatial_span").is_empty(), "parts: series complete after part 3")
	var rows := Store.read_all("assessments")
	check(rows.size() == 1 and rows[0]["is_baseline"] and int(rows[0]["details"]["parts"]) == 3, "parts: one baseline row from three parts")
	if rows.size() == 1:
		var d: Dictionary = rows[0]["details"]
		check(absf(float(rows[0]["raw_score"]) - 8.0) < 1e-6 and (d["climbs"] as Array).size() == 1 and not d["open_counted"], "parts: the climb ran on across parts to the top; the cut-short third climb is not counted (%.2f)" % float(rows[0]["raw_score"]))
	check(Profile.assessment_status("spatial_span") == "ok" and not Profile.ability_cache["spatial_span"]["provisional"], "parts: index final after part 3")
	check(Profile.next_auto_part() == "stroop_gonogo", "parts: the next baseline follows the agreed order")

	# a check-up with a player who always recalls 4 and never 5: every climb ends at
	# level 3 (span 5) after 6 trials, which ends its part; three climbs, mean 2.0
	var check_series := Profile.start_series("spatial_span")
	check(str(check_series["kind"]) == "checkup", "parts: a second series is a check-up")
	var cc: Array = []
	for part in Profile.PARTS:
		var pres := SimPresentation.new()
		pres.capacity = 4
		pres.p_hit = 1.0
		pres.p_miss = 0.0
		last = await _run_part(span, check_series, pres)
		cc.append(int(last["trials"]))
	check(cc == [6, 6, 6], "parts: a finished climb ends its part early (%s trials)" % str(cc))
	rows = Store.read_all("assessments")
	check(rows.size() == 2 and not rows[1]["is_baseline"], "parts: the check-up row is not a baseline")
	if rows.size() == 2:
		var climbs: Array = rows[1]["details"]["climbs"]
		check(climbs == [2.0, 2.0, 2.0] and absf(float(rows[1]["raw_score"]) - 2.0) < 1e-6, "parts: three climbs averaged (%s -> %.2f)" % [str(climbs), float(rows[1]["raw_score"])])

	# fixed block: the score pools every part's trials
	var stroop := Tasks.get_spec("stroop_gonogo")
	var sseries := Profile.start_series("stroop_gonogo")
	var n := 0
	for part in Profile.PARTS:
		last = await _run_part(stroop, sseries, SimChoicePresentation.new())
		n += int(last["trials"])
	check(n == 3 * TaskRunner.part_trials(stroop), "parts: stroop ran 3 x %d trials" % TaskRunner.part_trials(stroop))
	check(last.has("details") and int(last["details"]["trials"]) == n, "parts: fixed-block score pooled over all three parts")
	check(float(last.get("raw_score", 0.0)) > 450.0 and float(last.get("raw_score", 0.0)) < 700.0, "parts: pooled ies near 500/0.9 (got %.0f)" % float(last.get("raw_score", 0.0)))
