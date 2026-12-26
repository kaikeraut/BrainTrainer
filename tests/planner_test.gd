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
	check(in_order and order.size() + 21 == specs.size(), "unlock: one task per level from level 2 to 12, in the agreed order")
	check(not SessionPlanner.is_unlocked(by_id["dual_nback"], 10) and SessionPlanner.is_unlocked(by_id["dual_nback"], 11), "unlock: dual_nback opens at level 11")
	check(not SessionPlanner.is_unlocked(by_id["listening"], 13) and SessionPlanner.is_unlocked(by_id["listening"], 14), "unlock: Listening opens at level 14")
	check(not SessionPlanner.is_unlocked(by_id["reading"], 14) and SessionPlanner.is_unlocked(by_id["reading"], 15), "unlock: Reading opens at level 15")
	var levels := {"group_it": 11, "number_patterns": 12, "number_estimation": 13, "vocabulary": 14, "analogical_reasoning": 15, "deductive_reasoning": 16, "quantitative_reasoning": 17, "logical_reasoning": 18, "tower_planning": 19}
	for id in levels:
		check(not SessionPlanner.is_unlocked(by_id[id], levels[id] - 1) and SessionPlanner.is_unlocked(by_id[id], levels[id]), "%s opens at level %d" % [id, levels[id]])
	check(SessionPlanner.unlock_level(by_id["missing_picture"]) == 10, "Find the Missing Picture opens at level 10")
	check(SessionPlanner.unlock_level(by_id["shown_picture"]) == 10, "unlock: Find a Shown Picture opens at level 10")
	check(not SessionPlanner.is_unlocked(by_id["names_faces"], 15) and SessionPlanner.unlock_level(by_id["names_faces"]) == 16 and SessionPlanner.unlock_level(by_id["flip_match"]) == 17, "unlock: Names and Faces and Flip and Match open at levels 16 and 17")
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
	var harder := DifficultyEngine.new(span, {"span": 5, "isi_ms": 700, "grid": 3})
	harder.start_ease(-1)
	check(harder.d["span"] == 6, "challenge: negative easing starts one step harder")
	var capped := DifficultyEngine.new(span, {"span": 12, "isi_ms": 700, "grid": 3})
	capped.start_ease(-1)
	check(capped.d["span"] == 12 and capped.d["isi_ms"] == 600, "challenge: at the most squares, the next setting in turn gets harder (round 9)")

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

	_test_picks(specs, by_id)
	_test_seconds(specs, by_id)

	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_seconds(specs: Array, by_id: Dictionary) -> void:
	## 18 Dec: each game's own clock, its part of the session's minutes.
	var all_ids: Array = specs.filter(func(s): return not Tasks.is_session_only(s.id)).map(func(s): return s.id)
	var st := {"difficulty_state": {}, "run_counts": {}, "level": 20}
	for dur in [300, 600, 1200]:
		var auto := SessionPlanner.plan(dur, specs, st)
		var picks := SessionPlanner.plan(dur, specs, st.merged({"picks": all_ids}))
		for p in [auto, picks]:
			var sum := 0
			for s in p:
				sum += int(s["seconds"])
			check(sum == dur and p.all(func(s): return int(s["seconds"]) > 0), "seconds %ds: the games' clocks add up to the session (%d s, %d games)" % [dur, sum, p.size()])
		# Auto: the warm-up and cool-down are short, the main games longer
		var w: int = auto[0]["seconds"]
		var core: Array = auto.filter(func(s): return s["slot"] == "core")
		check(auto[0]["slot"] == "warm_up" and core.all(func(s): return int(s["seconds"]) >= w - 1) and int(auto[-1]["seconds"]) <= core.map(func(s): return int(s["seconds"])).max(), "seconds %ds: Auto keeps a short warm-up and cool-down (%s)" % [dur, str(auto.map(func(s): return int(s["seconds"])))])
	# picked games share by the length of one round: about the same rounds each, whatever extra rounds the plan gave
	var picks := SessionPlanner.plan(1200, specs, st.merged({"picks": all_ids}))
	# The planner rounds cumulative boundaries to whole seconds. Each slot
	# can differ from its proportional share by less than one second.
	var lengths := picks.map(func(s): return SessionPlanner.estimate_s(by_id[s["task_id"]], 1) - SessionPlanner.INSTRUCTIONS_S)
	var total_length: float = lengths.reduce(func(a, b): return a + b, 0.0)
	for i in picks.size():
		var ideal := 1200.0 * float(lengths[i]) / total_length
		check(absf(float(picks[i].seconds) - ideal) < 1.0, "seconds: %s gets its proportional share within one second" % picks[i].task_id)
	var three := SessionPlanner.plan(1200, specs, st.merged({"picks": ["spatial_span", "stroop_gonogo", "number_sprint"]}))
	check(three.all(func(s): return float(s["seconds"]) > 3.0 * (SessionPlanner.estimate_s(by_id[s["task_id"]], 1) - SessionPlanner.INSTRUCTIONS_S)), "seconds: 3 picked games in 20 min get more than 3 rounds' time each (%s)" % str(three.map(func(s): return int(s["seconds"]))))


func _test_picks(specs: Array, by_id: Dictionary) -> void:
	## Round 8, 15 Dec (change 8): the games picked on Home's Choose games.
	Store.set_base_dir("user://test_planner_picks_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	var specs_of := func(ids: Array) -> Array: return ids.map(func(id): return by_id[id])
	# one round's minutes, as mockup 5 shows them at Level 5
	var mins := {}
	for id in ["spatial_span", "pair_association", "flanker_search", "choice_reaction", "stroop_gonogo", "mental_rotation", "number_sprint"]:
		mins[id] = SessionPlanner.round_minutes(by_id[id])
	check(mins.values() == [1, 1, 1, 2, 1, 1, 2], "picks: one round takes about 1, 1, 1, 2, 1, 1 and 2 min, as on mockup 5 (%s)" % str(mins))
	var three := ["spatial_span", "stroop_gonogo", "number_sprint"]
	check(SessionPlanner.picks_minutes(specs_of.call(three)) == 4, "picks: Spatial Span, Stroop Go/No-Go and Number Sprint use about 4 min (mockup 4)")

	# only the picked games, once each, and more rounds fill the time
	var st := {"difficulty_state": {"stroop_gonogo": {"reach": 0.7}}, "run_counts": {"spatial_span": 2, "stroop_gonogo": 4, "number_sprint": 1}, "level": 5}
	for dur in [300, 600, 1200]:
		var plan := SessionPlanner.plan(dur, specs, st.merged({"picks": three}))
		var ids: Array = plan.map(func(s): return s["task_id"])
		check(ids.size() == 3 and three.all(func(id): return ids.has(id)), "picks %ds: only the picked games, once each (%s)" % [dur, str(ids)])
		var total := SessionPlanner.total_estimate_s(plan, by_id)
		var full := true
		for s in plan:
			var spec: TaskSpec = by_id[s["task_id"]]
			if total + SessionPlanner.estimate_s(spec, int(s["rounds"]) + 1) - SessionPlanner.estimate_s(spec, int(s["rounds"])) <= dur:
				full = false
		var rounds: Array = plan.map(func(s): return int(s["rounds"]))
		check(total <= dur and full, "picks %ds: more rounds fill the time until no other round fits (rounds %s, about %.0f s)" % [dur, str(rounds), total])
		if dur > 300:
			check(rounds.all(func(r): return r >= 2), "picks %ds: every game gets more rounds (%s)" % [dur, str(rounds)])
		for s in plan:
			check(by_id[s["task_id"]].data["presentations"].any(func(p): return p["id"] == s["presentation_id"]), "picks %ds: presentation id valid for %s" % [dur, s["task_id"]])

	# the app sets the order: the quickest game first, then the one that needs it most
	var a := SessionPlanner.plan(600, specs, st.merged({"picks": three}))
	var b := SessionPlanner.plan(600, specs, st.merged({"picks": ["number_sprint", "stroop_gonogo", "spatial_span"]}))
	check(a == b, "picks: the app sets the order, not the order they were picked in")
	check(a.map(func(s): return s["task_id"]) == ["spatial_span", "number_sprint", "stroop_gonogo"], "picks: quickest first, then lowest difficulty first (%s)" % str(a.map(func(s): return s["task_id"])))
	# the first game starts easier, like today's warm-up; the others as main games
	check(a[0]["slot"] == "warm_up" and int(a[0]["ease_steps"]) == 2, "picks: the first game starts two steps easier, like the warm-up")
	check(a.slice(1).all(func(s): return s["slot"] == "core" and int(s["ease_steps"]) == 1), "picks: the other games start like main games, no challenge or cool-down added")
	check(a.all(func(s): return s.get("picked", false)) and not SessionPlanner.plan(600, specs, st).any(func(s): return s.has("picked")), "picks: each slot of a picked plan says so, Auto's don't")
	var span: TaskSpec = by_id["spatial_span"]
	Profile.difficulty_state["spatial_span"] = {"state": {"span": 6, "isi_ms": 600, "grid": 4}, "reach": 0.5, "updated_at": ""}
	check(span.composite(Profile.start_difficulty(span, int(a[0]["ease_steps"]))) < span.composite(Profile.start_difficulty(span, 0)), "picks: the first game's start difficulty is eased")
	Profile.difficulty_state.erase("spatial_span")
	# the first game gets its extra rounds last
	var two := SessionPlanner.plan(480, specs, st.merged({"picks": three}))
	check(two.map(func(s): return int(s["rounds"])) == [1, 2, 2], "picks: extra rounds go to the main games before the first one (%s)" % str(two.map(func(s): return int(s["rounds"]))))

	# picks that don't fit: no game is dropped, one round each, and Home learns how long they need
	var five := ["spatial_span", "stroop_gonogo", "number_sprint", "flanker_search", "choice_reaction"]
	var pf := SessionPlanner.plan(300, specs, st.merged({"picks": five}))
	check(pf.size() == 5 and pf.all(func(s): return int(s["rounds"]) == 1), "picks that don't fit: all 5 games stay, one round each")
	check(SessionPlanner.picks_minutes(specs_of.call(five)) == 7, "picks that don't fit: they need about 7 min (mockup 4: 'Your 5 games need about 7 min.')")
	# locked picks are left out; with no open game picked the plan is Auto's
	var pl := SessionPlanner.plan(300, specs, {"level": 1, "picks": ["dual_task", "stroop_gonogo"]})
	check(pl.size() == 1 and pl[0]["task_id"] == "stroop_gonogo" and int(pl[0]["rounds"]) == 3, "picks: a locked game is left out; one game fills 5 min with 3 rounds")
	check(SessionPlanner.plan(300, specs, {"level": 1, "picks": ["dual_task"]}) == SessionPlanner.plan(300, specs, {"level": 1}), "picks: with no open game picked the plan is Auto's")

	# minutes follow the player's real speed: seconds per answer from their stored runs
	var runs := [
		{"task_id": "stroop_gonogo", "mode": "assessment", "aborted": false, "active_s": 30.0, "summary": {"trials": 12}},
		{"task_id": "stroop_gonogo", "mode": "training", "aborted": false, "active_s": 96.0, "summary": {"trials": 24}},
		{"task_id": "stroop_gonogo", "mode": "training", "aborted": true, "active_s": 50.0, "summary": {"trials": 2}},
		{"task_id": "spatial_span", "mode": "training", "aborted": false, "active_s": 99.0, "summary": {"trials": 8}},
		{"task_id": "number_sprint", "mode": "training", "aborted": false, "active_s": 240.0, "summary": {"trials": 20}},
		{"task_id": "number_sprint", "mode": "training", "aborted": false, "active_s": 60.0, "summary": {"trials": 20}},
		{"task_id": "number_sprint", "mode": "training", "aborted": false, "active_s": 80.0, "summary": {"trials": 20}},
		{"task_id": "number_sprint", "mode": "training", "aborted": false, "active_s": 100.0, "summary": {"trials": 20}},
		{"task_id": "choice_reaction", "mode": "training", "aborted": false, "active_s": 1000.0, "summary": {"trials": 30}},
		{"task_id": "flanker_search", "mode": "training", "aborted": false, "summary": {"trials": 24}},
	]
	var pace := SessionPlanner.paces(runs, specs)
	check(is_equal_approx(float(pace.get("stroop_gonogo", 0.0)), 4.0), "pace: Stroop 96 s over 24 answers is 4 s each; assessments and stopped games don't count (%s)" % str(pace.get("stroop_gonogo")))
	check(is_equal_approx(float(pace.get("spatial_span", 0.0)), 9.0), "pace: a first game's practice answers count too (99 s over 8 + 3 answers)")
	check(is_equal_approx(float(pace.get("number_sprint", 0.0)), 4.0), "pace: only the last 3 games count (240 s over 60 answers)")
	check(is_equal_approx(float(pace.get("choice_reaction", 0.0)), 3.0 * SessionPlanner.usual_pace_s(by_id["choice_reaction"])), "pace: one very slow game counts as 3 times the usual pace at most")
	check(not pace.has("flanker_search") and not pace.has("mental_rotation"), "pace: games without timed play keep the usual minutes")
	check(SessionPlanner.round_minutes(by_id["stroop_gonogo"], float(pace["stroop_gonogo"])) == 2 and SessionPlanner.round_minutes(by_id["stroop_gonogo"]) == 1, "pace: at 4 s an answer Stroop shows about 2 min instead of 1")
	var slow := SessionPlanner.plan(300, specs, {"level": 1, "picks": ["stroop_gonogo"], "pace": {"stroop_gonogo": 5.0}})
	check(int(slow[0]["rounds"]) == 2 and int(pl[0]["rounds"]) == 3, "pace: the rounds that fill the time follow the real pace too")

	# Profile: the choice is kept per person, and the session's plan follows it
	check(Profile.games_mode() == "auto" and not Profile.planner_state().has("picks"), "choice: a new person starts on Auto")
	Profile.set_game_picks(["number_sprint", "stroop_gonogo"])
	Profile.reset_for_test()   # read back from the person's own file
	check(Profile.games_mode() == "choose" and Profile.game_picks() == ["number_sprint", "stroop_gonogo"], "choice: Choose games and the picks are saved")
	var ps := Profile.planner_state()
	check(ps.get("picks", []) == ["number_sprint", "stroop_gonogo"] and ps.has("pace"), "choice: the session's planner state carries the picks and the pace")
	var sp := SessionPlanner.plan(300, specs, ps)
	check(sp.size() == 2 and sp.all(func(s): return ["number_sprint", "stroop_gonogo"].has(s["task_id"])), "choice: the session plays only the picked games")
	# a waiting assessment part still comes first: the session runs it before the plan, off the clock
	check(Profile.next_auto_part() == "spatial_span" and not sp.any(func(s): return s["task_id"] == "spatial_span"), "choice: the waiting Spatial Span assessment part still opens the session, outside the picked games")
	check(SessionPlanner.total_estimate_s(sp, by_id) <= 300.0, "choice: the picked games alone fill the session time, the assessment part is not counted")
	for i in 4:   # the player's own pace, worked out after each finished run
		Store.append("task_runs", {"task_id": "stroop_gonogo", "mode": "assessment" if i == 0 else "training", "aborted": false, "active_s": 30.0 if i == 0 else 120.0, "summary": {"trials": 12 if i == 0 else 24}})
		Profile.bump_run("stroop_gonogo")
	check(is_equal_approx(float(Profile.paces().get("stroop_gonogo", 0.0)), 5.0), "choice: Profile works out the pace from this person's runs (%s)" % str(Profile.paces()))
	Profile.set_games_mode("auto")
	check(Profile.games_mode() == "auto" and Profile.game_picks() == ["number_sprint", "stroop_gonogo"] and not Profile.planner_state().has("picks"), "choice: Auto keeps the picks for next time")
	Profile.set_games_mode("choose")
	var mine := Store.base_dir
	Store.set_base_dir(mine + "_other")
	Profile.reload()
	check(Profile.games_mode() == "auto" and Profile.game_picks().is_empty() and Profile.paces().is_empty(), "choice: another person has their own choice and pace")
	Store.set_base_dir(mine)
	Profile.reload()
	check(Profile.games_mode() == "choose" and Profile.game_picks() == ["number_sprint", "stroop_gonogo"], "choice: back to the first person, their games are still picked")
	Profile.player["game_picks"] = ["dual_task"]
	check(Profile.games_mode() == "auto" and Profile.game_picks().is_empty(), "choice: picks that are all locked mean Auto")
