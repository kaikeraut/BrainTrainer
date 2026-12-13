extends Node
## Phase 5 headless test: multi-task planner, unlock gating, variety, challenge slot,
## duration fit, achievements, challenge hardening.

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
	Store.set_base_dir("user://test_plan_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	var specs := Tasks.all()
	var by_id := {}
	for s in specs:
		by_id[s.id] = s
	# 13 Dec: three tasks at level 1, then one task per player level in the agreed order
	var start: Array = SessionPlanner.unlocked(specs, 1).map(func(s): return s.id)
	start.sort()
	check(start == ["number_sprint", "spatial_span", "stroop_gonogo"], "unlock: a new player has spatial_span, stroop_gonogo and number_sprint (%s)" % str(start))
	var order := ["flanker_search", "pair_association", "choice_reaction", "mental_rotation", "grid_recall", "symbol_coding", "vigilance_stream", "matrix_completion", "rule_switch", "dual_nback", "dual_task"]
	var in_order := true
	for i in order.size():
		if SessionPlanner.unlock_level(by_id[order[i]]) != i + 2:
			in_order = false
	check(in_order and order.size() + 3 == specs.size(), "unlock: one task per level from level 2 to 12, in the agreed order")
	check(not SessionPlanner.is_unlocked(by_id["dual_nback"], 10) and SessionPlanner.is_unlocked(by_id["dual_nback"], 11), "unlock: dual_nback opens at level 11")
	check(SessionPlanner.unlocked(specs, 12).size() == specs.size(), "unlock: every task open at level 12")
	for dur in [300, 600]:
		var p1 := SessionPlanner.plan(dur, specs, {"level": 1})
		check(p1.all(func(s): return start.has(s["task_id"])), "plan %ds at level 1: only the three starting tasks" % dur)

	for dur in [300, 600, 1200]:
		var plan := SessionPlanner.plan(dur, specs, {"run_counts": {"spatial_span": 3, "stroop_gonogo": 1}, "difficulty_state": {"spatial_span": {"reach": 0.6}}, "level": 12})
		var total := SessionPlanner.total_estimate_s(plan, by_id)
		check(total <= dur and total >= dur * 0.5, "plan %ds: estimate %.0fs fits and fills" % [dur, total])
		check(plan[0]["slot"] == "warm_up" and plan[plan.size() - 1]["slot"] == "cool_down", "plan %ds: warm-up first, cool-down last" % dur)
		var repeat := false
		for i in range(1, plan.size()):
			if plan[i]["task_id"] == plan[i - 1]["task_id"] and plan[i]["slot"] != "cool_down":
				repeat = true
		check(not repeat, "plan %ds: no task twice in a row" % dur)
		var ids := {}
		for s in plan:
			ids[s["task_id"]] = true
			check(SessionPlanner.is_unlocked(by_id[s["task_id"]], 12), "plan %ds: %s is unlocked" % [dur, s["task_id"]])
		if dur >= 1200:
			check(ids.size() >= 3, "plan %ds: covers %d tasks" % [dur, ids.size()])
			check(plan.filter(func(s): return s["slot"] == "challenge").size() == 1, "plan %ds: one challenge slot" % dur)
		for s in plan:
			check(s.has("presentation_id") and by_id[s["task_id"]].data["presentations"].any(func(p): return p["id"] == s["presentation_id"]), "plan %ds: presentation id valid for %s" % [dur, s["task_id"]])

	# presentation rotation: run count parity picks the second presentation
	var p0 := SessionPlanner.plan(300, [by_id["spatial_span"]], {"run_counts": {}})
	var p1 := SessionPlanner.plan(300, [by_id["spatial_span"]], {"run_counts": {"spatial_span": 1}})
	check(p0[0]["presentation_id"] != p1[0]["presentation_id"], "plan: presentations rotate with run count")

	# challenge hardening
	var span: TaskSpec = by_id["spatial_span"]
	var harder := DifficultyEngine.eased(span, {"span": 5, "isi_ms": 700, "grid": 3}, -1)
	check(harder["span"] == 6, "challenge: negative easing starts one step harder")
	var capped := DifficultyEngine.eased(span, {"span": 12, "isi_ms": 700, "grid": 3}, -1)
	check(capped["span"] == 12, "challenge: hardening clamps at max")

	# achievements
	Profile.sessions_count = 1
	Profile.progression["streak_days"] = 3
	Profile.difficulty_state = {"spatial_span": {"reach": 0.55, "state": {}, "updated_at": ""}}
	Profile.run_counts = {"spatial_span": 1}
	var got := Achievements.evaluate(Profile, Tasks)
	check(got.has("first_session") and got.has("streak_3") and got.has("reach_50") and not got.has("reach_80"), "achievements: first_session, streak_3, reach_50 earned (%s)" % str(got))
	var again := Achievements.evaluate(Profile, Tasks)
	check(again.is_empty(), "achievements: not awarded twice")
	check(Profile.progression["achievements"].size() == got.size(), "achievements: stored in progression only")

	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)
