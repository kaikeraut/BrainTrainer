extends Node
## Round 7 headless test (14 Dec): the plain-language Profile and Reports engine.
## Each game measured against its own starting point, stopped games, results in
## each game's own unit, minutes from time on screen, plain setting names, every
## changed setting, Mental Rotation's harder levels and the skill texts; and
## (16 Dec) How you felt: Home's check-in per session over the last 7 days.
## Run: godot --headless --path . res://tests/reports_test.tscn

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
	Store.set_base_dir("user://test_reports_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	_test_own_starting_point()
	_test_stopped_games()
	_test_units()
	_test_minutes()
	var days := Reports.seconds_by_day([
		{"ended_at":"2026-12-20 20:00:00", "mode":"assessment", "active_s":30},
		{"ended_at":"2026-12-22 02:00:00", "mode":"training", "active_s":40},
		{"ended_at":"2026-12-23 02:00:00", "mode":"training", "active_s":20},
		{"ended_at":"2026-12-24 02:00:00", "mode":"training", "active_s":0}
	], [], 330)
	check(Profile.streak_for_days(days, "2026-12-24").streak_days == 3, "yesterday keeps a three-day streak")
	days["2026-12-24"] = true
	check(Profile.streak_for_days(days, "2026-12-24").streak_days == 4, "today extends the streak")
	check(Profile.streak_for_days(days, "2026-12-26").streak_days == 0, "missing a full day breaks the streak")
	_test_setting_words()
	_test_every_change()
	_test_mental_rotation_edition()
	_test_skill_texts()
	_test_view_sentences()
	_test_how_you_felt()
	await _test_how_you_felt_page()
	_test_score_history()
	_test_plain_lines()
	await _test_score_pages()
	await _test_games_scroll()
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_own_starting_point() -> void:
	## Item 15: Spatial Span showed 145 because another game's first row set its start.
	var span := Tasks.get_spec("spatial_span")
	var rows := [
		{"id": "s1", "task_id": "stroop_gonogo", "raw_score": 1044.0, "direction": "lower_better", "ts": "2026-12-14 03:31:00"},
		{"id": "p1", "task_id": "spatial_span", "raw_score": 2.33, "direction": "higher_better", "ts": "2026-12-14 03:35:00"},
		{"id": "p2", "task_id": "spatial_span", "raw_score": 2.67, "direction": "higher_better", "ts": "2026-12-28 03:35:00"},
	]
	var pts := Reports.assessment_series(span, rows)
	check(pts.size() == 2, "own start: only Spatial Span's own rows become points")
	check(pts.size() == 2 and absf(float(pts[0]["index"]) - 100.0) < 1e-6, "own start: Spatial Span's first point is 100, not 145")
	check(pts.size() == 2 and float(pts[1]["index"]) > 100.0, "own start: a better later result sits above 100")


func _test_stopped_games() -> void:
	## Item 16: a game stopped before its first round ends counts nowhere for
	## difficulty (Reports as Profile). Old rows are judged by the rule, new rows
	## carry "kept" themselves.
	var cr := Tasks.get_spec("choice_reaction")
	var tpr := int(cr.training().get("trials_per_round", 0))
	var d0 := cr.start_difficulty()
	var base := {"task_id": "choice_reaction", "mode": "training", "start_difficulty": d0, "end_difficulty": d0}
	var finished := base.merged({"id": "r1", "slot": "core", "aborted": false, "ended_at": "2026-12-14 03:40:00", "summary": {"trials": tpr, "reach": 0.30, "accuracy": 0.9}}, true)
	var stopped_first := base.merged({"id": "r2", "slot": "core", "aborted": true, "ended_at": "2026-12-14 03:41:00", "summary": {"trials": 3, "reach": 0.20, "accuracy": 1.0}}, true)
	var stopped_later := base.merged({"id": "r3", "slot": "core", "aborted": true, "ended_at": "2026-12-14 03:42:00", "summary": {"trials": tpr + 2, "reach": 0.25, "accuracy": 0.8}}, true)
	var free_round := base.merged({"id": "r4", "slot": "free_play", "aborted": true, "ended_at": "2026-12-14 03:43:00", "summary": {"trials": tpr + 4, "reach": 0.40, "accuracy": 0.8}}, true)
	var free_none := base.merged({"id": "r5", "slot": "free_play", "aborted": true, "ended_at": "2026-12-14 03:44:00", "summary": {"trials": 2, "reach": 0.10, "accuracy": 1.0}}, true)
	var new_kept := base.merged({"id": "r6", "slot": "free_play", "aborted": true, "kept": true, "kept_reach": 0.35, "ended_at": "2026-12-14 03:45:00", "summary": {"trials": tpr + 4, "reach": 0.41, "accuracy": 0.8}}, true)
	var new_not := base.merged({"id": "r7", "slot": "core", "aborted": true, "kept": false, "kept_reach": -1.0, "ended_at": "2026-12-14 03:46:00", "summary": {"trials": 1, "reach": 0.15, "accuracy": 1.0}}, true)
	var assess := base.merged({"id": "r8", "mode": "assessment", "slot": "assessment", "aborted": false, "ended_at": "2026-12-14 03:47:00", "summary": {"trials": 20, "reach": 0.5}}, true)
	check(Reports.counts_for_difficulty(cr, finished), "stopped: a finished game counts")
	check(not Reports.counts_for_difficulty(cr, stopped_first), "stopped: a game stopped before its first round ends does not count")
	check(not Reports.counts_for_difficulty(cr, stopped_later), "stopped: a session game ended early does not count, as on Profile")
	check(Reports.counts_for_difficulty(cr, free_round), "stopped: free play with a finished round counts, as on Profile")
	check(not Reports.counts_for_difficulty(cr, free_none), "stopped: free play stopped in its first round does not count")
	check(Reports.counts_for_difficulty(cr, new_kept) and not Reports.counts_for_difficulty(cr, new_not), "stopped: rows since 14 Dec say themselves whether they count")
	check(not Reports.counts_for_difficulty(cr, assess), "stopped: an assessment never counts for difficulty")
	var curve := Reports.learning_curve(cr, [finished, stopped_first, stopped_later, free_round, free_none, new_kept, new_not, assess])
	check(curve.size() == 3, "stopped: the chart gets the 3 games Profile kept, not all 8 rows")
	check(curve.size() == 3 and absf(float(curve[2]["reach"]) - 0.35) < 1e-6, "stopped: the chart shows the difficulty Profile kept, not where the game was stopped")


func _test_units() -> void:
	## Items 17 and 20: results in each game's own unit, with your phone's numbers.
	var span := Tasks.get_spec("spatial_span")
	check(absf(PlainUnits.value(span, 2.33) - 4.33) < 0.01, "units: Spatial Span 2.33 reads as 4.33 squares (tries 5, 5 and 3)")
	check(PlainUnits.text(span, 2.33) == "about 4 squares in a row", "units: Profile says 'about 4 squares in a row'")
	check(PlainUnits.text(span, 2.33, true) == "4.3 squares in a row", "units: Reports says '4.3 squares in a row'")
	check(PlainUnits.text(span, 3.0) == "5 squares in a row", "units: a whole number drops 'about'")
	check(PlainUnits.text(span, 0.0) == "fewer than 3 squares", "units: nothing passed reads 'fewer than 3 squares'")
	check(PlainUnits.text(Tasks.get_spec("pair_association"), 3.17) == "about 4 pairs", "units: Pair Association 3.17 is 'about 4 pairs'")
	check(PlainUnits.text(Tasks.get_spec("stroop_gonogo"), 1044.0) == "1.04 s per correct answer", "units: Stroop 1044 ms is '1.04 s per correct answer'")
	check(PlainUnits.text(Tasks.get_spec("number_sprint"), 3620.0) == "3.6 s per correct answer", "units: Number Sprint 3620 ms is '3.6 s per correct answer'")
	check(PlainUnits.text(Tasks.get_spec("flanker_search"), 564.0) == "0.56 s per correct answer", "units: Flanker Search 564 ms is '0.56 s per correct answer'")
	check(PlainUnits.text(Tasks.get_spec("choice_reaction"), 646.0) == "0.65 s per answer", "units: Choice Reaction 646 ms is '0.65 s per answer'")
	var mr := Tasks.get_spec("mental_rotation")
	var top := PlainUnits.max_level(mr)
	check(PlainUnits.text(mr, float(top)) == "the top level, %d of %d" % [top, top], "units: Mental Rotation at the top reads 'the top level'")
	check(PlainUnits.text(mr, 3.0) == "level 3 of %d" % top and PlainUnits.text(mr, 3.5, true) == "level 3.5 of %d" % top, "units: a lower level reads 'level 3 of N'")
	check(PlainUnits.text(Tasks.get_spec("dual_task"), 0.82) == "82% right", "units: Dual Task accuracy reads '82% right'")
	check(PlainUnits.text(Tasks.get_spec("vigilance_stream"), 2.1, false, 108.0) == "108 on this game's own scale", "units: Vigilance keeps its 100-point scale")
	check(not PlainUnits.higher_is_better(Tasks.get_spec("stroop_gonogo")) and PlainUnits.higher_is_better(span), "units: time games are lower-is-better, ladders higher")
	check(PlainUnits.describe(Tasks.get_spec("stroop_gonogo")).ends_with("Faster is better, so faster times sit higher."), "units: time charts say faster sits higher")
	# comparisons with the starting point
	check(PlainUnits.verdict(0.5) == "better" and PlainUnits.verdict(0.49) == "same" and PlainUnits.verdict(-0.5) == "worse", "compare: half a day-to-day swing either way is the line")
	var z := (3.0 - 2.33) / 0.8
	check(PlainUnits.compare_text(span, 2.33, 3.0, z, 100.0 + 15.0 * z) == "Better than your start: 5 squares now, 4 at the start", "compare: the approved example, about 5 squares now, 4 at the start")
	var z2 := (2.6 - 2.33) / 0.8
	check(PlainUnits.compare_text(span, 2.33, 2.6, z2, 100.0 + 15.0 * z2) == "About the same as your start: 4.6 squares now, 4.3 at the start", "compare: rounding that would contradict 'about the same' shows one decimal")
	var z3 := (-1200.0 - -1044.0) / 60.0
	check(PlainUnits.compare_text(Tasks.get_spec("stroop_gonogo"), 1044.0, 1200.0, z3, 100.0 + 15.0 * clampf(z3, -3.0, 3.0)) == "Not as good as your start: 1.2 s now, 1.04 s at the start", "compare: slower than the start is 'not as good'")
	var z4 := (2.4 - 2.33) / 0.8
	check(PlainUnits.compare_text(span, 2.33, 2.4, z4, 100.0 + 15.0 * z4) == "About the same as your start: about 4 squares", "compare: the approved single-value form, about the same as your start: about 4 squares")
	check(PlainUnits.seconds(0.646) == "0.65" and PlainUnits.seconds(3.62) == "3.6" and PlainUnits.seconds(1.0) == "1" and PlainUnits.seconds(25.4) == "25", "units: seconds keep two, one or no decimals")


func _test_minutes() -> void:
	## Items 9 and 18: minutes are time on screen; assessments and stopped games
	## count; rows from before 14 Dec count from the first answer to the last.
	var runs := [
		{"id": "a", "task_id": "stroop_gonogo", "mode": "training", "aborted": false, "active_s": 60.0, "ended_at": "2026-12-14 03:34:00"},
		{"id": "b", "task_id": "spatial_span", "mode": "assessment", "aborted": false, "active_s": 120.0, "ended_at": "2026-12-14 03:31:00"},
		{"id": "c", "task_id": "number_sprint", "mode": "training", "aborted": true, "active_s": 30.0, "ended_at": "2026-12-14 03:36:00"},
		{"id": "d", "task_id": "pair_association", "mode": "assessment", "aborted": false, "ended_at": "2026-12-14 04:14:00"},
		{"id": "e", "task_id": "choice_reaction", "mode": "training", "aborted": false, "ended_at": "2026-12-13 19:00:00"},
	]
	var trials := [
		{"task_run_id": "d", "ts": "2026-12-14 04:13:00"}, {"task_run_id": "d", "ts": "2026-12-14 04:13:30"}, {"task_run_id": "d", "ts": "2026-12-14 04:14:00"},
		{"task_run_id": "e", "ts": "2026-12-13 18:59:00"}, {"task_run_id": "e", "ts": "2026-12-13 18:59:40"},
	]
	var by_run := Reports.trials_by_run(trials)
	check(Reports.run_seconds(runs[2], by_run) == 30.0, "minutes: a stopped game still counts its time")
	check(Reports.run_seconds(runs[3], by_run) == 60.0, "minutes: an old game counts first answer to last (the 17-minute wait before it adds nothing)")
	check(Reports.run_seconds({"id": "z"}, by_run) == 0.0, "minutes: a game with no answers adds nothing")
	var by_day := Reports.seconds_by_day(runs, trials, 330)
	var d14: Dictionary = by_day.get("2026-12-14", {})
	check(not d14.is_empty() and d14["training"] == 130.0 and d14["assessment"] == 180.0, "minutes: 14 Dec splits training and assessments (130 s and 180 s)")
	check(by_day.has("2026-12-14") and not by_day.has("2026-12-13"), "minutes: 19:00 UTC on 13 Dec is 00:30 on 14 Dec on an India clock")
	var week := Reports.last_days(by_day, "2026-12-14")
	check(week.size() == 7 and str(week[0]["date"]) == "2026-12-08" and str(week[6]["date"]) == "2026-12-14", "minutes: the last 7 days run Tue 8 to today, Mon 14")
	check(week.size() == 7 and float(week[0]["training"]) == 0.0, "minutes: days with nothing are zeros, not left out")
	var weeks := Reports.by_week({"2026-12-13": {"training": 60.0, "assessment": 0.0}, "2026-12-14": {"training": 120.0, "assessment": 60.0}})
	check(weeks.size() == 2 and str(weeks[0]["monday"]) == "2026-12-07" and str(weeks[1]["monday"]) == "2026-12-14", "minutes: weeks run Monday to Sunday")


func _test_setting_words() -> void:
	## Item 24: plain names and values for the settings, and the real N in Dual N-Back.
	var cr := Tasks.get_spec("choice_reaction")
	check(cr.dim_label("foreperiod_max_ms") == "Longest pause before the circle", "settings: plain name for Choice Reaction's wait")
	check(cr.format_dim("response_window_ms", 750) == "0.75\u00a0s" and cr.format_dim("foreperiod_max_ms", 1250) == "1.25\u00a0s", "settings: times read in seconds (0.75 s, 1.25 s)")
	var st := Tasks.get_spec("stroop_gonogo")
	check(st.format_dim("incongruent_ratio", 0.6) == "6\u00a0in\u00a010" and Tasks.get_spec("flanker_search").format_dim("incongruent_ratio", 0.3) == "3\u00a0in\u00a010", "settings: shares read 'N in 10'")
	check(Tasks.get_spec("vigilance_stream").format_dim("target_rate", 0.15) == "3\u00a0in\u00a020", "settings: Vigilance's X reads 'N in 20'")
	check(Tasks.get_spec("vigilance_stream").format_dim("lure_rate", 0.0) == "none", "settings: a share of 0 reads 'none'")
	check(Tasks.get_spec("spatial_span").format_dim("grid", 4) == "4×4", "settings: grids read '4×4'")
	check(Tasks.get_spec("mental_rotation").format_dim("angle_max", 180) == "180°", "settings: turns read in degrees")
	check(Tasks.get_spec("number_sprint").format_dim("operations", 2) == "+ and −", "settings: Kinds of sum uses its words")
	check(Tasks.get_spec("matrix_completion").format_dim("distractor_similarity", 3) == "very", "settings: How alike the wrong choices look uses its words")
	check(Tasks.get_spec("dual_nback").format_dim("modalities_count", 1) == "place", "settings: Things to match reads 'place'")
	var nb := Tasks.get_spec("dual_nback")
	var t2 := TaskRunner.instructions_text(nb, true, {"n": 2, "isi_ms": 2500, "modalities_count": 2})
	check(t2.contains("the square 2 steps back") and not t2.contains("{"), "instructions: Dual N-Back names the real N (2 steps back)")
	check(TaskRunner.instructions_text(nb, false, {"n": 1, "isi_ms": 2500, "modalities_count": 2}).contains("matches 1 step back"), "instructions: 1 step, not 1 steps")
	var sp := TaskRunner.instructions_text(Tasks.get_spec("spatial_span"), true)
	check(sp.contains("Squares on the grid") and not sp.contains("cell"), "instructions: Spatial Span says squares, not cells")
	check(not TaskRunner.instructions_text(Tasks.get_spec("grid_recall"), true).contains("cell"), "instructions: Grid Recall says squares, not cells")


func _test_every_change() -> void:
	## Mockup 7, call C: every changed setting, then the unchanged ones, with the
	## numbers from your Stroop and Choice Reaction games on 14 Dec. 18 Dec: Stroop's grey
	## words are no longer a setting, so the grey-word share saved then is left out.
	var st := Tasks.get_spec("stroop_gonogo")
	var c := TaskRunner.describe_changes(st, {"incongruent_ratio": 0.4, "nogo_ratio": 0.2, "response_window_ms": 1200}, {"incongruent_ratio": 0.6, "nogo_ratio": 0.3, "response_window_ms": 1200})
	check(c["direction"] == "up" and int(round(c["from"] * 100)) == 30 and int(round(c["to"] * 100)) == 41, "changes: Stroop reads 'Difficulty up: 30%% → 41%%' (got %d → %d)" % [int(round(c["from"] * 100)), int(round(c["to"] * 100))])
	check(c["changed"].size() == 1 and c["changed"][0]["text"] == "6\u00a0in\u00a010" and c["changed"][0]["was"] == "4\u00a0in\u00a010", "changes: Words that don't match their ink: 6 in 10, was 4 in 10")
	check((c["changed"] + c["unchanged"]).all(func(x): return x["dimension"] != "nogo_ratio"), "changes: the grey-word share saved before 18 Dec is left out")
	check(c["unchanged"].size() == 1 and c["unchanged"][0]["text"] == "1.2\u00a0s", "changes: Unchanged: time to answer, 1.2 s")
	var cr := Tasks.get_spec("choice_reaction")
	var c2 := TaskRunner.describe_changes(cr, {"alternatives": 2, "foreperiod_max_ms": 750, "response_window_ms": 1050}, {"alternatives": 2, "foreperiod_max_ms": 1250, "response_window_ms": 750})
	check(c2["direction"] == "up" and int(round(c2["from"] * 100)) == 14 and int(round(c2["to"] * 100)) == 43, "changes: Choice Reaction reads 'Difficulty up: 14%% → 43%%' (got %d → %d)" % [int(round(c2["from"] * 100)), int(round(c2["to"] * 100))])
	check(c2["changed"].size() == 2 and c2["unchanged"].size() == 1 and c2["unchanged"][0]["text"] == "2", "changes: Unchanged: colours to choose from, 2")
	var same := TaskRunner.describe_changes(cr, {"alternatives": 2, "foreperiod_max_ms": 750, "response_window_ms": 1050}, {"alternatives": 2, "foreperiod_max_ms": 750, "response_window_ms": 1050})
	check(same["direction"] == "steady" and same["changed"].is_empty() and same["unchanged"].size() == 3, "changes: nothing moved reads 'Difficulty steady'")
	var down := TaskRunner.describe_changes(cr, {"alternatives": 2, "foreperiod_max_ms": 1250, "response_window_ms": 750}, {"alternatives": 2, "foreperiod_max_ms": 1250, "response_window_ms": 900})
	check(down["direction"] == "down" and not down["changed"][0]["harder"], "changes: more time to answer reads 'Difficulty down'")


func _test_mental_rotation_edition() -> void:
	## Item 21: your first Mental Rotation assessment reached the top level (6 of 6),
	## so levels 7 and 8 were added and the next session sets a new starting point.
	var mr := Tasks.get_spec("mental_rotation")
	var levels: Array = mr.data["assessment"]["levels"]
	check(levels.size() == 8, "rotation: the assessment has 8 levels")
	check(levels.size() == 8 and int(levels[6]["response_window_ms"]) == 4000 and int(levels[7]["response_window_ms"]) == 3000 and int(levels[7]["cells"]) == 7 and int(levels[7]["angle_max"]) == 180, "rotation: levels 7 and 8 are 180°, 7 blocks, 4 s and 3 s")
	var tr: Dictionary = mr.dims()["response_window_ms"]
	check(int(levels[7]["response_window_ms"]) >= int(tr["max"]), "rotation: level 8 stays within the hardest training settings")
	check(Tasks.band_of("mental_rotation") == "8-levels" and Tasks.band_of("spatial_span") == "", "rotation: Mental Rotation is in its 8-level edition; other games have none")
	var old_mr := {"id": "m1", "task_id": "mental_rotation", "raw_score": 6.0, "direction": "higher_better", "ts": "2026-12-14 04:26:44", "details": {"max_level": 6}}
	var span_row := {"id": "s1", "task_id": "spatial_span", "raw_score": 2.33, "direction": "higher_better", "ts": "2026-12-14 03:31:33"}
	var new_mr := {"id": "m2", "task_id": "mental_rotation", "band": "8-levels", "raw_score": 7.5, "direction": "higher_better", "ts": "2026-12-15 04:00:00", "details": {"max_level": 8}}
	var counted := Tasks.rows_in_band([old_mr, span_row, new_mr])
	check(counted.size() == 2 and not counted.has(old_mr), "rotation: the first edition's row no longer counts; other games' rows do")
	var olds := Reports.old_starts(mr, [old_mr, span_row, new_mr])
	check(olds.size() == 1 and float(olds[0]["raw"]) == 6.0, "rotation: the old start stays for the chart")
	check(olds.size() == 1 and PlainUnits.text(mr, 6.0, false, 100.0, int(olds[0]["max_level"])) == "the top level, 6 of 6", "rotation: the old start reads 'the top level, 6 of 6'")
	check(PlainUnits.text(mr, 7.5, true) == "level 7.5 of 8", "rotation: a new start reads 'level 7.5 of 8'")
	# Profile: the new edition needs a new starting point; training difficulty stays
	var dir := "user://test_reports_mr_%d" % int(Time.get_unix_time_from_system())
	Store.set_base_dir(dir)
	Profile.reset_for_test()
	Profile.progression = {"level": 7}   # Mental Rotation unlocks at Level 5
	Profile.assessment_meta = {}
	for id in Profile.unlocked_ids():   # like your phone: every open game has its starting point
		Profile.assessment_meta[id] = {"count": 1, "ts": Store.now(), "sessions_count": 0}
	var d := {"angle_max": 150, "cells": 6, "response_window_ms": 5000}
	Profile.difficulty_state = {"mental_rotation": {"state": d, "reach": mr.composite(d), "updated_at": Store.now()}}
	Profile.task_bands = {}
	Profile.check_age_bands()
	check(Profile.assessment_status("mental_rotation") == "baseline" and Profile.assessment_status("spatial_span") == "ok", "rotation: Mental Rotation needs a new starting point; Spatial Span keeps its own")
	check(Profile.difficulty_state["mental_rotation"]["state"] == d, "rotation: the training difficulty stays where it was")
	check(Profile.next_auto_part() == "mental_rotation", "rotation: the next session starts with Mental Rotation's part 1 (got '%s')" % Profile.next_auto_part())
	Profile.check_age_bands()
	check(Profile.assessment_status("mental_rotation") == "baseline", "rotation: checking again changes nothing more")


func _test_skill_texts() -> void:
	## The 21 approved skill texts (mockup 8) as data, Episodic Memory for Word Recall (v2 item 2)
	## and Long-term Memory for Pair Review (v2 item 3).
	var n := 0
	for g in Tasks.skill_groups():
		n += (g["skills"] as Array).size()
	check(n == 35 and Tasks.skill_groups().size() == 8, "skill texts: 35 skills in 8 groups including Language")
	for sid in Tasks.primary_skills():
		var t := Tasks.skill_text(sid)
		if t.is_empty() or (t["where"] as Array).size() != 5:
			check(false, "skill texts: %s has all its texts" % sid)
	check(Tasks.skill_text("1.1.4.2")["one_line"] == "Remembering where things are", "skill texts: Spatial Memory's one line")
	check(Tasks.skill_name("1.4.7") == "Pattern Recognition & Reasoning", "skill texts: the shorter name shows")
	check(Tasks.skill_text("1.1.1.2")["in_avadhan"].begins_with("Dual N-Back checks and challenges this skill."), "skill texts: a game checks and challenges a skill")
	var all_text := JSON.stringify(Tasks._texts)
	check(not all_text.containsn("improve") and not all_text.containsn("boost"), "skill texts: no claims that playing improves daily life")


func _test_view_sentences() -> void:
	## Mockups 1 to 5, sentence by sentence, with this morning's numbers (14 Dec,
	## India time, 5 h 30 ahead of the stored UTC times).
	var b := 330
	var span := Tasks.get_spec("spatial_span")
	var stroop := Tasks.get_spec("stroop_gonogo")
	var ss := {"id": "ss", "task_id": "spatial_span", "raw_score": 2.33333333333333, "direction": "higher_better", "ts": "2026-12-14 03:31:33", "details": {"climbs": [3.0, 3.0, 1.0], "max_level": 8, "open_climb": null, "open_counted": false}}
	var st := {"id": "st", "task_id": "stroop_gonogo", "raw_score": 1043.82352941176, "direction": "lower_better", "ts": "2026-12-14 03:38:16", "details": {"accuracy": 0.80952380952381, "rt_median_ms": 845.0, "trials": 105}}
	var cr := {"id": "cr", "task_id": "choice_reaction", "raw_score": 646.0, "direction": "lower_better", "ts": "2026-12-14 03:55:55", "details": {"accuracy": 0.964912280701754, "rt_median_ms": 646.0}}
	var pa := {"id": "pa", "task_id": "pair_association", "raw_score": 3.16666666666667, "direction": "higher_better", "ts": "2026-12-14 04:15:32", "details": {"climbs": [2.33333333333333, 4.0], "max_level": 7}}
	var ns := {"id": "ns", "task_id": "number_sprint", "band": "13+", "raw_score": 3619.5, "direction": "lower_better", "ts": "2026-12-14 03:40:53", "details": {"accuracy": 0.666666666666667, "rt_median_ms": 2413.0}}
	# Profile rows (round 10, 16 Dec): scores out of 1000 instead of the game's own units
	var texts := func(lines: Array) -> Array: return lines.map(func(e): return str(e["text"]))
	check(texts.call(SkillView.score_status(span, [ss, st], 0, -1.0, 365, b)) == ["Starting point (14 Dec): 365"], "profile: a starting point and no play yet reads 'Starting point (14 Dec): 365'")
	check(texts.call(SkillView.score_status(stroop, [ss, st], 0, 411.6, 365, b)) == ["Score now 412 · Starting point 365"], "profile: both scores on one line, the score now rounded")
	check(texts.call(SkillView.score_status(Tasks.get_spec("number_sprint"), [ns], 0, 500.0, -1, b)) == ["Score now 500", "Starting point measured on 14 Dec"], "profile: a test from before scores without its answers gives just its day")
	check(texts.call(SkillView.score_status(span, [], 1, 400.0, -1, b)) == ["Score now 400", "Starting point: 1 of 3 parts done"], "profile: plays, with the assessment part done")
	check(texts.call(SkillView.score_status(span, [], 0, -1.0, -1, b)) == ["Starting point not measured yet"], "profile: nothing yet reads 'not measured yet'")
	check(SkillView.score_status(span, [], 0, 400.0, -1, b).map(func(e): return str(e["kind"])) == ["score", "none"], "profile: the line asking for an assessment is its own line")
	var later := ss.merged({"id": "ss2", "raw_score": 3.0, "ts": "2026-12-28 03:31:33"}, true)
	# Skill page (mockup 2)
	check(SkillView.start_detail(span, ss, b) == "From your first assessment on 14 Dec: you repeated 5 squares in a row twice, and 3 once.", "skill page: the three tries in words (%s)" % SkillView.start_detail(span, ss, b))
	var d := {"span": 3, "isi_ms": 800, "grid": 3}
	var rows := SkillView.settings_rows(span, d)
	check(rows.size() == 3 and rows[0]["label"] == "Squares to remember" and rows[0]["yours"] == "3" and rows[0]["range"] == "2 → 12" and rows[0]["weight_words"] == "counts twice", "skill page: Squares to remember, 3, 2 → 12, counts twice")
	check(rows.size() == 3 and rows[1]["yours"] == "0.8\u00a0s" and rows[1]["range"] == "1.0\u00a0s → 0.4\u00a0s" and int(round(rows[1]["share"] * 100)) == 33, "skill page: Time per square, 0.8 s, 1.0 s → 0.4 s, 33%% (%s)" % rows[1]["range"])
	check(rows.size() == 3 and rows[2]["yours"] == "3×3" and rows[2]["range"] == "3×3 → 5×5", "skill page: Grid size, 3×3, 3×3 → 5×5")
	check(SkillView.formula(span, d) == "(10% + 10% + 33% + 0%) ÷ 4 = 13%", "skill page: the formula of mockup 2 (%s)" % SkillView.formula(span, d))
	check(SkillView.training_note(span, d, ss) == "Training stays a little below your best on purpose, so you get about 3 in 4 right. That is why it is at 3 squares while your assessment reached about 4.", "skill page: why training sits below the assessment")
	check(SkillView.latest_detail(span, ss, later, b) == "5 squares on 28 Dec, about 4 at the start on 14 Dec.", "skill page: latest assessment (%s)" % SkillView.latest_detail(span, ss, later, b))
	# Reports (mockup 4)
	check(SkillView.reports_start_text(span, ss, b) == "Starting point: 4.3 squares, the average of your three tries (5, 5 and 3) on 14 Dec.", "reports: Spatial Span's starting point (%s)" % SkillView.reports_start_text(span, ss, b))
	check(SkillView.reports_start_text(stroop, st, b) == "Starting point: 1.04 s per correct answer on 14 Dec (0.85 s per answer, 81% right).", "reports: Stroop's starting point (%s)" % SkillView.reports_start_text(stroop, st, b))
	var third := ss.merged({"id": "ss3", "raw_score": 3.33333333333333, "ts": "2027-01-11 03:31:33"}, true)
	var mid := ss.merged({"id": "ss2", "raw_score": 2.66666666666667, "ts": "2026-12-28 03:31:33"}, true)
	check(SkillView.reports_compare_text(span, ss, third, b) == "Better than your start: 5.3 squares on 11 Jan, 4.3 at the start.", "reports: state 2 of mockup 4 (%s)" % SkillView.reports_compare_text(span, ss, third, b))
	check(SkillView.trend(span, [ss, mid, third])["text"] == "up about 1 square a month", "reports: the trend of mockup 4 (%s)" % SkillView.trend(span, [ss, mid, third])["text"])
	var mr := Tasks.get_spec("mental_rotation")
	var old := {"raw": 6.0, "max_level": 6, "ts": "2026-12-14 04:26:44"}
	check(SkillView.old_start_text(mr, old, [{"ts": "2026-12-28 04:00:00"}], b) == "Your first assessment reached the top level, so on 28 Dec the assessment got harder levels and set a new starting point. The old one stays on the chart, greyed out. Later assessments compare with the new one.", "reports: state 3 of mockup 4")
	check(SkillView.old_start_text(mr, old, [], b) == "Your first assessment reached the top level, so the assessment got harder levels and needs a new starting point. The old one stays on the chart, greyed out.", "reports: Mental Rotation before its new start")
	var runs := [
		{"id": "w1", "task_id": "spatial_span", "mode": "training", "slot": "warm_up", "aborted": false, "started_at": "2026-12-14 03:31:35", "ended_at": "2026-12-14 03:32:41", "summary": {"reach": 0.2333, "trials": 8}},
		{"id": "w2", "task_id": "spatial_span", "mode": "training", "slot": "warm_up", "aborted": false, "started_at": "2026-12-14 03:49:52", "ended_at": "2026-12-14 03:50:49", "summary": {"reach": 0.1333, "trials": 8}},
	]
	var pts := SkillView.reach_points(span, runs, b)
	check(pts.size() == 2 and pts[0]["label"] == "14 Dec, 9:01" and pts[1]["label"] == "9:19", "reports: difficulty points read '14 Dec, 9:01' and '9:19'")
	check(SkillView.warmup_note(pts) == "Your second game was a warm-up. Warm-ups start two steps easier.", "reports: the warm-up note of mockup 4")
	check(SkillView.mistakes_text("spatial_span", {"answers": 16, "right": 12, "types": {"order": 3, "intrusion": 1}}) == "In training: 16 answers, 12 right. You tapped 3 squares out of order, and 1 square that hadn't lit up.", "reports: Spatial Span's mistakes, as in mockup 4")
	check(SkillView.mistakes_text("stroop_gonogo", {"answers": 24, "right": 21, "types": {"omission": 3}}) == "In training: 24 answers, 21 right. 3 times you didn't answer before time ran out.", "reports: Stroop's mistakes, as in mockup 4")
	check(SkillView.mistakes_text("number_sprint", {"answers": 40, "right": 34, "types": {"omission": 2, "wrong_choice": 4}}) == "In training: 40 answers, 34 right. 4 times you tapped a wrong answer. Twice you didn't answer before time ran out.", "reports: Number Sprint's mistakes")
	# When you felt sure (mockup 5)
	var cal := {3: {"n": 6, "correct": 5}, 2: {"n": 1, "correct": 1}, 1: {"n": 1, "correct": 0}}
	var sc := SkillView.sure_card(cal)
	check(sc["ready_count"] == 0 and sc["levels"][0]["text"] == "6 answers so far, 4 more to go" and sc["levels"][1]["text"] == "1 answer so far, 9 more to go", "sure: your answers so far, as in mockup 5")
	var full := SkillView.sure_card({3: {"n": 20, "correct": 18}, 2: {"n": 12, "correct": 9}, 1: {"n": 11, "correct": 6}})
	check(full["levels"][0]["text"] == "Right 18 times out of 20" and full["closing"] == "The surer you felt, the more often you were right.", "sure: enough answers at every level")
	var odd := SkillView.sure_card({3: {"n": 20, "correct": 14}, 2: {"n": 12, "correct": 10}, 1: {"n": 4, "correct": 3}})
	check(odd["closing"] == "When you felt sure, you were right less often than when you felt fairly sure." and odd["levels"][2]["text"] == "4 answers so far, 6 more to go", "sure: feeling sure doesn't match yet")
	check(PlainUnits.seconds(0.845) == "0.85" and PlainUnits.seconds(1.04382) == "1.04", "units: 845 ms reads 0.85 s, as in the mockups")


func _test_how_you_felt() -> void:
	## 16 Dec, sketch A: Home's check-in of each session, grouped by the phone's day.
	var sessions := [
		{"kind": "training", "started_at": "2026-12-14 09:00:00", "alertness": 1, "mood": 3},
		{"kind": "training", "started_at": "2026-12-14 03:00:00", "alertness": 3, "mood": 2},   # stored later, started earlier
		{"kind": "free_play", "started_at": "2026-12-14 05:00:00"},
		{"kind": "assessment", "started_at": "2026-12-14 06:00:00"},
		{"kind": "training", "started_at": "2026-12-13 19:00:00", "alertness": 2, "mood": 1},
		{"kind": "training", "started_at": "2026-12-10 10:00:00", "alertness": 2, "mood": 2},
		{"kind": "training", "started_at": "2026-12-07 10:00:00", "alertness": 3, "mood": 3},
	]
	var days := Reports.checkins_by_day(sessions, "2026-12-14", 330)
	check(days.size() == 7 and str(days[0]["date"]) == "2026-12-08" and str(days[6]["date"]) == "2026-12-14", "felt: the last 7 days run Tue 8 to today, Mon 14")
	var today: Array = days[6]["checkins"]
	check(today.size() == 3, "felt: 3 sessions on 14 Dec; free play and assessments have no check-in")
	check(today.map(func(c): return int(c["alertness"])) == [2, 3, 1], "felt: a day's dots go in the order the sessions started (00:30, 08:30, 14:30)")
	check(today.size() == 3 and int(today[0]["mood"]) == 1, "felt: 19:00 UTC on 13 Dec is 00:30 on 14 Dec on an India clock")
	check((days[2]["checkins"] as Array).size() == 1 and (days[1]["checkins"] as Array).is_empty(), "felt: 10 Dec has its one session, 9 Dec stays empty")
	check(days.all(func(d): return str(d["date"]) != "2026-12-07"), "felt: sessions older than 7 days are left out")


func _test_how_you_felt_page() -> void:
	## The Reports card: a line instead of empty charts, then Alert and Mood with today's dot.
	var page: Node = load("res://ui/reports.tscn").instantiate()
	add_child(page)
	await get_tree().process_frame
	check(_felt_charts(page).is_empty() and _texts(page).any(func(s): return str(s).begins_with("No check-ins in the last 7 days")), "felt page: with no check-ins it says so instead of drawing empty charts")
	page.queue_free()
	Store.append("sessions", {"id": "felt1", "kind": "training", "started_at": Store.now(), "alertness": 3, "mood": 1})
	Store.append("sessions", {"id": "felt2", "kind": "free_play", "started_at": Store.now()})
	page = load("res://ui/reports.tscn").instantiate()
	add_child(page)
	await get_tree().process_frame
	var charts := _felt_charts(page)
	check(_texts(page).has("How you felt") and charts.size() == 2, "felt page: the How you felt card has two charts")
	if charts.size() == 2:
		check(charts[0].levels == ["Sharp", "OK", "Tired"] and charts[1].levels == ["Good", "Neutral", "Low"], "felt page: Alert reads Sharp, OK, Tired and Mood reads Good, Neutral, Low, best at the top")
		check(charts[0].days.size() == 7 and str(charts[0].days[6]["top"]) == "Today" and charts[0].days[6]["values"] == [3] and charts[1].days[6]["values"] == [1], "felt page: today's dots are Sharp and Low; free play adds none")
		check(charts[0].color == UIStyle.ACCENT and charts[1].color == UIStyle.PROGRESS and charts[0].axis_w == charts[1].axis_w, "felt page: teal and amber lines, days lined up")
	page.queue_free()


# ---- round 9, 16 Dec: a score for every play; Your skills; the game page's graphs ----

static func _play(id: String, task: String, ts: String, score: Variant, reach: float, kept: bool = true) -> Dictionary:
	var r := {"id": id, "task_id": task, "mode": "training", "slot": "main", "aborted": not kept, "kept": kept,
		"kept_reach": reach if kept else -1.0, "started_at": ts, "ended_at": ts, "summary": {"reach": reach}}
	if score != null:
		r["play_score"] = score
	return r


static func _plays_for_tests() -> Array:
	return [
		_play("a", "spatial_span", "2026-12-01 03:00:00", 400, 0.30),
		_play("b", "spatial_span", "2026-12-08 03:00:00", 460, 0.35),
		_play("c", "spatial_span", "2026-12-14 03:00:00", 520, 0.40),
		_play("d", "spatial_span", "2026-12-15 03:00:00", 580, 0.42),
		_play("x", "spatial_span", "2026-12-15 04:00:00", 900, 0.50, false),   # stopped before its first round ended
		_play("z", "spatial_span", "2026-12-15 06:00:00", null, 0.50),         # an old row whose answers are gone
		_play("s1", "stroop_gonogo", "2026-12-15 05:00:00", 700, 0.46),
		_play("c1", "choice_reaction", "2026-11-20 03:00:00", 600, 0.40),
		_play("c2", "choice_reaction", "2026-12-15 03:00:00", 590, 0.41),
		_play("n1", "number_sprint", "2026-11-25 03:00:00", 500, 0.30),
		_play("n2", "number_sprint", "2026-12-15 03:00:00", 300, 0.28),
	]


func _test_score_history() -> void:
	var ss := Tasks.get_spec("spatial_span")
	var runs := _plays_for_tests()
	var ps := ScoreHistory.plays(ss, runs, {})
	check(ps.map(func(p): return int(p["score"])) == [400, 460, 520, 580], "score: a game's plays, oldest first; stopped games, other games and plays with no answers left out (%s)" % [ps])
	check(ps.map(func(p): return int(round(float(p["reach"]) * 100.0))) == [30, 35, 40, 42], "score: each play keeps the difficulty it reached")
	check(is_equal_approx(ScoreHistory.average_last(ps), 520.0), "score: Your skills uses the average of the last 3 plays (520)")
	check(is_equal_approx(ScoreHistory.average_last(ps, "2026-12-10 00:00:00"), 430.0), "score: and 2 weeks ago, only the plays before then (430)")
	check(is_equal_approx(ScoreHistory.average_last([]), -1.0), "score: no plays, no score")
	var now := Time.get_unix_time_from_datetime_string("2026-12-16 12:00:00")
	var specs := SkillView.unlock_order(Tasks.all())
	var sk := ScoreHistory.skills(specs, runs, {}, {"spatial_span": 0.45}, now)
	check(sk.map(func(r): return (r["spec"] as TaskSpec).id) == ["stroop_gonogo", "choice_reaction", "spatial_span", "number_sprint"], "your skills: highest score first (%s)" % [sk.map(func(r): return (r["spec"] as TaskSpec).id)])
	check(sk.map(func(r): return int(round(float(r["score"])))) == [700, 595, 520, 400], "your skills: 700, 595, 520, 400")
	check(sk.map(func(r): return str(r["trend"])) == ["", "same", "up", "down"], "your skills: arrows since 2 weeks ago: none with no play then, about the same within %d, up, down (%s)" % [ScoreHistory.ARROW_MIN, sk.map(func(r): return r["trend"])])
	check(sk.map(func(r): return str(r["tag"])) == ["well", "well", "more", "more"], "your skills: the top 2 go well, the bottom 2 need practice")
	check(is_equal_approx(float(sk[2]["reach"]), 0.45) and is_equal_approx(float(sk[0]["reach"]), 0.46), "your skills: the difficulty reached now, else the last play's")
	var three := ScoreHistory.skills(specs, runs.filter(func(r): return str(r["task_id"]) != "number_sprint"), {}, {}, now)
	check(three.map(func(r): return str(r["tag"])) == ["well", "", "more"], "your skills: with 3 games, one of each")
	check(ScoreHistory.skills(specs, [runs[0]], {}, {}, now).map(func(r): return str(r["tag"])) == [""], "your skills: one game gets no tag")
	# At a glance on Profile: the same score
	var g := SkillView.glance(sk)
	var names := func(list): return list.map(func(e): return Tasks.skill_name(e["skill"]))
	check(names.call(g["strongest"]) == ["Inhibitory Control", "Reaction Time"] and g["strongest"].map(func(e): return e["score"]) == [700, 595], "glance: strongest here by score (%s)" % [names.call(g["strongest"])])
	check(names.call(g["room"]) == ["Mental Arithmetic", "Spatial Memory"] and g["room"].map(func(e): return e["score"]) == [400, 520], "glance: most room to grow, lowest first (%s)" % [names.call(g["room"])])
	check(SkillView.glance(ScoreHistory.skills(specs, [runs[0]], {}, {}, now))["strongest"].is_empty(), "glance: one game with a score makes no lists")
	# the graphs' dots (an India clock, 5:30 ahead; 14 Dec 2026 is a Monday)
	var day := ScoreHistory.buckets(ps, "day", 330)
	check(day.map(func(e): return e["label"]) == ["1 Dec", "8 Dec", "14 Dec", "15 Dec"], "graph: one dot a day (%s)" % [day.map(func(e): return e["label"])])
	var week := ScoreHistory.buckets(ps, "week", 330)
	check(week.map(func(e): return e["label"]) == ["30 Nov", "7 Dec", "14 Dec"] and week.map(func(e): return int(e["score"])) == [400, 460, 550], "graph: one dot a week, named by its Monday, the average of its plays (%s)" % [week])
	var month := ScoreHistory.buckets(ps + [{"ts": "2025-12-20 03:00:00", "score": 300, "reach": 0.2}, {"ts": "2026-01-05 03:00:00", "score": 340, "reach": 0.25}], "month", 330)
	check(month.map(func(e): return e["label"]) == ["Dec 2025", "Jan", "Dec"] and is_equal_approx(float(month[2]["score"]), 490.0), "graph: one dot a month; another year says so (%s)" % [month.map(func(e): return e["label"])])
	var many: Array = []
	for i in 20:
		many.append({"ts": Time.get_datetime_string_from_unix_time(Time.get_unix_time_from_datetime_string("2026-11-01 03:00:00") + i * SkillView.DAY, true), "score": 400 + i, "reach": 0.3})
	var last := ScoreHistory.buckets(many, "day", 330)
	check(last.size() == ScoreHistory.SHOWN["day"] and str(last[-1]["label"]) == "20 Nov", "graph: the latest 14 days at most")
	# Home's This week (round 10): Monday to Sunday; a day is the average of the games played
	# that day, each game once with its own average for the day
	var wk := ScoreHistory.week(specs, runs + [_play("d2", "spatial_span", "2026-12-15 07:00:00", 620, 0.43)], {}, 330, now)
	check(wk.map(func(e): return str(e["day"])) == ["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-17", "2026-12-18", "2026-12-19", "2026-12-20"], "this week: Monday 14 Dec to Sunday 20 Dec (%s)" % [wk.map(func(e): return e["day"])])
	check(is_equal_approx(float(wk[0]["score"]), 520.0), "this week: Monday, one game played: its score (%s)" % [wk[0]["score"]])
	check(is_equal_approx(float(wk[1]["score"]), 547.5), "this week: Tuesday, 4 games: Spatial Span's 2 plays count as one game (580 and 620 make 600), then (600 + 700 + 590 + 300) / 4 (%s)" % [wk[1]["score"]])
	check(float(wk[2]["score"]) < 0.0 and bool(wk[2]["today"]) and not bool(wk[2]["future"]), "this week: today, not played yet")
	check(wk.slice(3).all(func(e): return float(e["score"]) < 0.0 and bool(e["future"]) and not bool(e["today"])), "this week: Thursday to Sunday are still to come")
	check(ScoreHistory.week(specs, [], {}, 330, now).all(func(e): return float(e["score"]) < 0.0), "this week: no plays, no bars")
	var sunday := ScoreHistory.week(specs, runs, {}, 330, Time.get_unix_time_from_datetime_string("2026-12-20 12:00:00"))
	check(str(sunday[0]["day"]) == "2026-12-14" and bool(sunday[6]["today"]), "this week: on Sunday the week still starts on Monday")
	check(ScoreHistory.axis([402.0, 478.0, 365.0], 100.0, 1000.0) == [300.0, 400.0, 500.0], "graph: score lines 300, 400, 500 (%s)" % [ScoreHistory.axis([402.0, 478.0, 365.0], 100.0, 1000.0)])
	check(ScoreHistory.axis([40.0, 46.0], 10.0, 100.0) == [40.0, 50.0], "graph: difficulty lines 40% and 50%")
	check(ScoreHistory.axis([0.0, 1000.0], 100.0, 1000.0) == [0.0, 250.0, 500.0, 750.0, 1000.0], "graph: the whole range in 4 steps")
	check(ScoreHistory.axis([1000.0], 100.0, 1000.0) == [900.0, 1000.0] and ScoreHistory.axis([500.0], 100.0, 1000.0) == [500.0, 600.0], "graph: one value still gets 2 lines")
	# a test's score: saved since round 9; an old row with no answers to read has none
	var t1 := {"id": "t1", "task_id": "spatial_span", "ts": "2026-12-01 02:00:00", "raw_score": 3.0, "play_score": 365}
	check(ScoreHistory.test_score(ss, t1, [t1], [], {}) == 365, "test score: the saved one")
	var t0 := {"id": "t0", "task_id": "spatial_span", "ts": "2026-11-01 02:00:00", "raw_score": 3.0}
	check(ScoreHistory.test_score(ss, t0, [t0, t1], [], {}) == -1, "test score: an old row with no answers left has none")
	check(ScoreHistory.start_score(ss, [t1], [], {}) == 365, "test score: the starting point is the first test")


func _test_plain_lines() -> void:
	## "Use plain lines" (16 Dec): one line for each way the game gets harder, as in the mockup.
	var st := Tasks.get_spec("stroop_gonogo")
	var lines := SkillView.harder_lines(st, {"incongruent_ratio": 0.6, "response_window_ms": 1050})
	var want := [   # 18 Dec: the grey-word line left with the setting
		["More words that don't match their ink", "6\u00a0in\u00a010 now · the most is 8\u00a0in\u00a010"],
		["Less time to answer", "1.05\u00a0s now · the least is 0.45\u00a0s"]]
	check(lines.map(func(l): return [l["title"], l["now"]]) == want, "plain lines: Stroop, as in the mockup (%s)" % [lines])
	var top := SkillView.harder_lines(st, {"incongruent_ratio": 0.8, "response_window_ms": 450})
	check(str(top[0]["now"]) == "8\u00a0in\u00a010 now · that's the most" and str(top[1]["now"]) == "0.45\u00a0s now · that's the least", "plain lines: at the hardest value it says so")
	var fl := Tasks.get_spec("flanker_search")
	check(str(SkillView.harder_lines(fl, {"flankers": 2})[0]["now"]) == "3 now · the most is 7", "plain lines: Flanker counts the whole row (3, the most is 7)")
	var mx := Tasks.get_spec("matrix_completion")
	var low: Variant = mx.dims()["distractor_similarity"]["min"]
	check(str(SkillView.harder_lines(mx, {"distractor_similarity": low})[2]["now"]) == "a little alike now · the most is very alike", "plain lines: Matrix's wrong choices read 'a little alike'")
	var gr := Tasks.get_spec("grid_recall")
	check(str(SkillView.harder_lines(gr, {"grid": 3})[2]["title"]) == "Bigger grid" and str(SkillView.harder_lines(gr, {"grid": 3})[2]["now"]) == "3×3 now · the biggest is 6×6", "plain lines: Grid Recall's grid, 3×3, the biggest is 6×6")
	for spec in Tasks.all():
		var ls := SkillView.harder_lines(spec, {})
		check(ls.size() == spec.dims().size() and ls.all(func(l): return str(l["title"]) != "" and str(l["now"]).contains(" now · ")), "plain lines: every setting of %s has a line" % spec.display_name)


func _test_games_scroll() -> void:
	var games: Node = load("res://ui/games.tscn").instantiate()
	add_child(games)
	for frame in 4:
		await get_tree().process_frame
	var scroll := games.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	scroll.scroll_vertical = 320
	var offset := scroll.scroll_vertical
	games.queue_free()
	await get_tree().process_frame
	games = load("res://ui/games.tscn").instantiate()
	add_child(games)
	for frame in 4:
		await get_tree().process_frame
	scroll = games.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	check(offset > 0 and scroll.scroll_vertical == offset, "returning to Games keeps the scroll position")
	games.queue_free()
	await get_tree().process_frame


func _test_score_pages() -> void:
	## Reports' Your skills and Practise next, and the game page's two graphs, with saved plays.
	Store.set_base_dir("user://test_reports_scores_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	Profile.progression["level"] = 9
	for r in _plays_for_tests():
		Store.append("task_runs", r)
	var ss := Tasks.get_spec("spatial_span")
	Store.append("assessments", {"id": "t1", "task_id": "spatial_span", "ts": "2026-11-30 02:00:00", "raw_score": 3.0, "direction": "higher_better", "play_score": 365})
	Profile.difficulty_state["spatial_span"] = {"state": {"span": 4, "isi_ms": 800, "grid": 3}, "reach": ss.composite({"span": 4, "isi_ms": 800, "grid": 3})}
	Store.append("assessments", {"id":"t2", "task_id":"spatial_span", "ts":"2026-12-21 08:00:00", "is_baseline":false, "raw_score":4.0, "direction":"higher_better", "play_score":610})
	var latest := SkillView.day_text("2026-12-21 08:00:00", SkillView.bias()) + " · 610 / 1000"
	var profile_page: Node = load("res://ui/profile.tscn").instantiate()
	add_child(profile_page)
	await get_tree().process_frame
	check(_texts(profile_page).has("Latest reassessment · " + latest), "profile shows the latest reassessment")
	profile_page.queue_free()
	var page: Node = load("res://ui/reports.tscn").instantiate()
	add_child(page)
	await get_tree().process_frame
	var t := _texts(page)
	check(t.has("Latest reassessments") and t.has(latest), "reports show the reassessment separately")
	check(t.has("Your skills") and t.has("Score out of 1000: the average of your last 3 plays. Difficulty reached beside it. Arrows: since 2 weeks ago. Tap a game to see more."), "reports: Your skills comes first, with its line from the mockup")
	check(t.find("Your skills") < t.find("Minutes trained") if t.has("Minutes trained") else t.find("Your skills") >= 0, "reports: Your skills sits above the minutes")
	check(t.has("520") and t.has("Going well") and t.has("Practise more"), "reports: Spatial Span's score is 520, and the tags show")
	var scroll := page.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer
	for frame in 3:
		await get_tree().process_frame
	scroll.scroll_vertical = 160
	var offset := scroll.scroll_vertical
	for index in [1, 0]:
		page._on_range(index)
		for frame in 3:
			await get_tree().process_frame
		check(offset > 0 and is_instance_valid(scroll) and scroll.scroll_vertical == offset, "minutes range keeps scroll position")
	var pn := t.find("Practise next")
	check(pn >= 0 and pn + 2 < t.size() and t[pn + 1] == "Number Sprint" and t[pn + 2] == "Your lowest score right now.", "reports: Practise next names the lowest score (Number Sprint)")
	check(not t.any(func(s): return str(s).begins_with("Starting point:") or str(s).begins_with("In training:")), "reports: the per-game cards moved out")
	page.queue_free()
	BackNav.skill_id = SkillView.first_skill(ss)
	var sp: Node = load("res://ui/skill.tscn").instantiate()
	add_child(sp)
	await get_tree().process_frame
	t = _texts(sp)
	var charts := sp.find_children("*", "", true, false).filter(func(c): return c is UICharts.TrendChart)
	check(charts.size() == 2, "game page: a score graph and a difficulty graph")
	check(t.has("More squares to remember") and t.has("4 now · the most is 12") and not t.has("SETTING"), "game page: plain lines instead of the table")
	check(t.has("Each dot is the average of that day's plays."), "game page: Day first, with its line")
	if charts.size() == 2:
		check(charts[0].points.size() == 4 and is_equal_approx(charts[0].ref_v, 365.0) and charts[0].ref_label == "Test: 365", "game page: 4 days of plays and the dashed test line at 365 (%s)" % charts[0].ref_label)
		check(charts[1].points.map(func(p): return int(round(float(p["v"])))) == [30, 35, 40, 42] and charts[1].ref_v < 0.0, "game page: the difficulty graph, no test line")
		sp._on_view(1)
		check(charts[0].points.size() == 3 and _texts(sp).has("Each dot is the average of that week's plays."), "game page: Week puts the plays into 3 weeks")
		sp._on_view(2)
		check(charts[0].points.size() == 1 and _texts(sp).has("Each dot is the average of that month's plays."), "game page: Month, 1 dot")
	sp.queue_free()
	BackNav.skill_id = SkillView.first_skill(Tasks.get_spec("mental_rotation"))
	Profile.progression["level"] = 20
	sp = load("res://ui/skill.tscn").instantiate()
	add_child(sp)
	await get_tree().process_frame
	t = _texts(sp)
	check(sp.find_children("*", "", true, false).filter(func(c): return c is UICharts.TrendChart).is_empty() and t.has("Your score and difficulty show here once you play Mental Rotation."), "game page: before any play, a line instead of graphs")
	sp.queue_free()
	await get_tree().process_frame


func _felt_charts(n: Node) -> Array:
	return n.find_children("*", "", true, false).filter(func(c): return c is UICharts.FeltChart)


func _texts(n: Node) -> Array:
	return n.find_children("*", "Label", true, false).map(func(l): return (l as Label).text)
