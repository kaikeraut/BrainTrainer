extends Node
## Every task in the manifest must pass this: assets exist, a training round and an
## assessment both complete with the oracle player, rows are well formed, and the
## staircase moves. Run: godot --headless --path . res://tests/task_conformance_test.tscn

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
	Store.set_base_dir("user://test_conf_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	var specs := Tasks.all()
	var only := OS.get_environment("MG_TASKS")
	if only != "":
		var ids := only.split(",")
		specs = specs.filter(func(s): return ids.has(s.id))
	check(specs.size() >= 1, "library: %d tasks under test" % specs.size())
	for spec in specs:
		await _test_task(spec)
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_task(spec: TaskSpec) -> void:
	var id := spec.id
	print("--- " + id)
	check(FileAccess.file_exists("res://engine/generators/%s.gd" % spec.generator_type()), "%s: generator exists" % id)
	check(FileAccess.file_exists("res://engine/scorers/%s_scorer.gd" % str(spec.data["response"]["type"])), "%s: scorer exists" % id)
	for p in spec.data["presentations"]:
		check(FileAccess.file_exists(str(p["scene"])), "%s: presentation scene %s exists" % [id, p["id"]])
	for sk in spec.data["targets"]["primary"]:
		check(Tasks.skill_name(str(sk)) != str(sk), "%s: primary skill %s is named in skills.json" % [id, sk])

	# training: 2 rounds with a strong player, difficulty must rise
	var pres := GenericSimPresentation.new()
	pres.p_correct = 0.95
	add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.rounds_override = 2
	runner.practice_allowed = false
	add_child(runner)
	var counts := {"changes": 0, "stim_ok": true}
	runner.difficulty_changed.connect(func(_r, _t, _d, _o, _n, _w): counts["changes"] += 1)
	runner.trial_stimulus.connect(func(_r, _t, stim):
		if not stim.has("expected") or not stim.has("item_count"):
			counts["stim_ok"] = false)
	var s: Dictionary = await runner.run()
	var tpr := int(spec.training()["trials_per_round"])
	check(int(s["trials"]) == 2 * tpr, "%s: training ran %d trials" % [id, 2 * tpr])
	check(counts["stim_ok"], "%s: every stimulus carries expected and item_count" % id)
	check(counts["changes"] > 0 and float(s["reach"]) > spec.composite(spec.start_difficulty()) - 1e-9, "%s: difficulty rose with a 95%% player (%d changes, reach %.2f)" % [id, counts["changes"], float(s["reach"])])
	check(float(s["accuracy"]) > 0.6, "%s: oracle accuracy sane (%.2f)" % [id, float(s["accuracy"])])
	var rows := Store.read_all("trials").filter(func(r): return r["task_run_id"] == runner.run_id)
	var ok_rows := true
	for r in rows:
		var D := float(r["difficulty_index"])
		if D < -1e-9 or D > 1.0 + 1e-9 or not r.has("error_type") or not r.has("signal"):
			ok_rows = false
	check(ok_rows and rows.size() == 2 * tpr, "%s: trial rows well formed" % id)
	pres.queue_free()
	runner.queue_free()

	# weak player: difficulty must not run away upward
	var pres_w := GenericSimPresentation.new()
	pres_w.p_correct = 0.3
	add_child(pres_w)
	var rw := TaskRunner.new()
	rw.spec = spec
	rw.presentation = pres_w
	rw.rounds_override = 2
	rw.practice_allowed = false
	add_child(rw)
	var sw: Dictionary = await rw.run()
	check(float(sw["reach"]) <= spec.composite(spec.start_difficulty()) + 1e-9, "%s: difficulty did not rise for a 30%% player (reach %.2f)" % [id, float(sw["reach"])])
	pres_w.queue_free()
	rw.queue_free()

	# assessment
	var pres_a := GenericSimPresentation.new()
	pres_a.p_correct = 0.85
	add_child(pres_a)
	var ra := TaskRunner.new()
	ra.spec = spec
	ra.presentation = pres_a
	ra.mode = "assessment"
	add_child(ra)
	var sa: Dictionary = await ra.run()
	check(sa.has("raw_score") and is_finite(float(sa["raw_score"])), "%s: assessment produced a finite raw score (%s = %.2f)" % [id, str(sa.get("score_type", "")), float(sa.get("raw_score", 0))])
	var arow := Store.read_all("assessments").filter(func(r): return r["task_id"] == id)
	check(arow.size() == 1 and arow[0]["is_baseline"], "%s: assessment row stored as baseline" % id)
	if str(spec.data["assessment"]["type"]) == "ladder":
		check(int(sa["details"]["highest_passed"]) >= 1, "%s: 85%% player passes at least level 1" % id)
	pres_a.queue_free()
	ra.queue_free()
