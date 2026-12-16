extends Node
## Round 9 headless test (16 Dec): the play score (PlayScore, 0 to 1000) and the steps a play
## made harder kept for the next play (DifficultyEngine.memory). The score's worked examples
## at one difficulty, the speed rule, the luck rule (a random tapper gets 0 in Stroop and far
## less than careful play in Flanker), catch games, practice left out; the next play's ease
## takes back the last steps made harder, so every setting can come back down, but a setting
## you can see waits for play (its new look shows there first); a decimal setting read back
## from the save keeps the steps; a save from before round 9 gets its steps rebuilt.
## Run: godot --headless --path . res://tests/score_test.tscn

const ErrorLog = preload("res://tests/error_log.gd")

var failures: Array[String] = []
var errlog := ErrorLog.new()
var base := ""


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	OS.add_logger(errlog)
	_run.call_deferred()


func _run() -> void:
	base = "user://test_score_%d" % int(Time.get_unix_time_from_system())
	Store.set_base_dir(base)
	Profile.reset_for_test()
	errlog.take()
	_test_one_difficulty()
	_test_speed()
	_test_luck()
	_test_catch()
	_test_steps_kept()
	_test_looks()
	_test_decimal_save()
	_test_old_save()
	var errs := errlog.take()
	check(errs.is_empty(), "no engine or script errors%s" % ("" if errs.is_empty() else ": " + "; ".join(PackedStringArray(errs.slice(0, 5)))))
	Store.erase_all()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(base))
	Store.set_base_dir("")
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _spec(id: String) -> TaskSpec:
	return TaskSpec.load_from("res://tasks/%s.json" % id)


func _rows(d_index: float, right: int, wrong: int, extra: Dictionary = {}, wrong_extra: Dictionary = {}) -> Array:
	## right answers, then wrong ones, all at one difficulty.
	var out := []
	for i in right + wrong:
		var r := {"difficulty_index": d_index, "success": i < right, "practice": false}
		r.merge(extra, true)
		if i >= right:
			r.merge(wrong_extra, true)
		out.append(r)
	return out


func _test_one_difficulty() -> void:
	## Spatial Span: no luck, no time limit, so score = 1000 x D + 83 x ln((R + 1/2) / (3 x (W + 1/2))).
	var span := _spec("spatial_span")
	check(PlayScore.of_rows(span, _rows(0.3, 22, 2)) == 392, "30%% hard, 22 right, 2 wrong: 392 (%d)" % PlayScore.of_rows(span, _rows(0.3, 22, 2)))
	check(PlayScore.of_rows(span, _rows(0.4, 18, 6)) == 396, "40%% hard, 18 right, 6 wrong: 396 (%d)" % PlayScore.of_rows(span, _rows(0.4, 18, 6)))
	check(PlayScore.of_rows(span, _rows(0.5, 11, 13)) == 395, "50%% hard, 11 right, 13 wrong: 395 (%d)" % PlayScore.of_rows(span, _rows(0.5, 11, 13)))
	check(PlayScore.of_rows(span, _rows(0.5, 18, 6)) == 496, "the same answers 10%% harder: 100 more (496, got %d)" % PlayScore.of_rows(span, _rows(0.5, 18, 6)))
	check(PlayScore.of_rows(span, _rows(0.4, 19, 5)) == 414, "one more right: 414 (%d)" % PlayScore.of_rows(span, _rows(0.4, 19, 5)))
	check(PlayScore.of_rows(span, _rows(0.4, 24, 0)) == 633, "all right at 40%%: 633 (%d)" % PlayScore.of_rows(span, _rows(0.4, 24, 0)))
	check(PlayScore.of_rows(span, _rows(0.1, 0, 24)) == 0, "all wrong: 0, never below")
	var mixed := _rows(0.3, 22, 2) + _rows(0.5, 11, 13)
	check(PlayScore.of_rows(span, mixed) == 398, "answers at two difficulties: 398 (%d)" % PlayScore.of_rows(span, mixed))
	check(PlayScore.of_rows(span, []) == -1, "no answers: -1")
	var practice := _rows(0.4, 18, 6) + _rows(0.1, 0, 10, {"practice": true})
	check(PlayScore.of_rows(span, practice) == 396, "practice answers left out (%d)" % PlayScore.of_rows(span, practice))
	check(PlayScore.of_rows(span, _rows(0.3, 0, 10, {"practice": true})) == -1, "only practice: -1")
	# luck at one difficulty: Matrix (4 choices, no time rule) follows the same closed form
	var matrix := _spec("matrix_completion")
	var expect := roundi(1000.0 * 0.5 + 1000.0 / 12.0 * log((80.0 - 0.25 * 100.0 + 0.5) / (3.0 * 20.5)))
	var got := PlayScore.of_rows(matrix, _rows(0.5, 80, 20, {"options_n": 4}))
	check(expect == 491 and got == expect, "4 choices, 80 right of 100 at 50%%: the luck is taken off (491, got %d)" % got)


func _test_speed() -> void:
	## Stroop: when 19 of 20 right answers beat the time limit, the faster time counts as
	## harder; wrong answers' times don't count; never past the hardest setting.
	var st := _spec("stroop_gonogo")
	var wsum := 0.0
	for k in st.dims():
		wsum += float(st.weights().get(k, 1.0))
	var share := float(st.weights().get("response_window_ms", 1.0)) / wsum
	var d := {"incongruent_ratio": 0.5, "nogo_ratio": 0.2, "response_window_ms": 1050}
	var di := st.composite(d)
	var base_extra := {"difficulty": d, "options_n": 4, "signal": true}
	var slow := PlayScore.of_rows(st, _rows(di, 40, 10, base_extra.merged({"rt_ms": 1050}), {"rt_ms": 200}))
	var fast := PlayScore.of_rows(st, _rows(di, 40, 10, base_extra.merged({"rt_ms": 750}), {"rt_ms": 200}))
	var gain := roundi(1000.0 * share * 300.0 / 1050.0)
	check(absi(fast - slow - gain) <= 1, "right answers 300 ms inside a 1050 ms limit: +%d (got %d to %d)" % [gain, slow, fast])
	var faster := PlayScore.of_rows(st, _rows(di, 40, 10, base_extra.merged({"rt_ms": 300}), {"rt_ms": 200}))
	var cap := roundi(1000.0 * share * 600.0 / 1050.0)
	check(absi(faster - slow - cap) <= 1, "faster than the hardest limit (450 ms) counts as 450 ms: +%d (got %d)" % [cap, faster - slow])
	var one_slow := _rows(di, 40, 10, base_extra.merged({"rt_ms": 750}), {"rt_ms": 200})
	one_slow[0]["rt_ms"] = 1040
	one_slow[1]["rt_ms"] = 1040
	one_slow[2]["rt_ms"] = 1040
	check(PlayScore.of_rows(st, one_slow) < fast, "3 slow right answers of 40 lower the speed share")


func _test_luck() -> void:
	## A random fast tapper against a careful player, both at the game's start settings.
	var st := _spec("stroop_gonogo")
	var d := st.start_difficulty()
	var di := st.composite(d)
	var tap := _rows(di, 20, 60, {"difficulty": d, "options_n": 4, "signal": true, "rt_ms": 450}) \
		+ _rows(di, 0, 20, {"difficulty": d, "options_n": 4, "signal": false, "rt_ms": 450})
	var careful := _rows(di, 70, 10, {"difficulty": d, "options_n": 4, "signal": true, "rt_ms": 800}) \
		+ _rows(di, 18, 2, {"difficulty": d, "options_n": 4, "signal": false, "rt_ms": -1}, {"rt_ms": 600})
	var tap_s := PlayScore.of_rows(st, tap)
	var care_s := PlayScore.of_rows(st, careful)
	check(tap_s == 0, "Stroop: tapping fast at random scores 0 (%d)" % tap_s)
	check(care_s == 537, "Stroop: a careful player at the start settings: 537 (%d)" % care_s)
	var fl := _spec("flanker_search")
	var fd := fl.start_difficulty()
	var fdi := fl.composite(fd)
	var ftap := PlayScore.of_rows(fl, _rows(fdi, 20, 20, {"difficulty": fd, "options_n": 2, "rt_ms": 300}))
	var fcare := PlayScore.of_rows(fl, _rows(fdi, 34, 6, {"difficulty": fd, "options_n": 2, "rt_ms": 650}))
	check(ftap == 149 and fcare == 450, "Flanker: random taps 149, careful play 450 (%d, %d)" % [ftap, fcare])
	check(is_equal_approx(PlayScore.luck(st, {"signal": false, "options_n": 4}), 0.5), "luck: a turn to hold back is a coin toss")
	check(is_equal_approx(PlayScore.luck(_spec("rule_switch"), {"options_n": 4}), 0.5), "luck: Rule Switch, 2 of its 4 buttons fit the cue")
	check(is_equal_approx(PlayScore.luck(_spec("choice_reaction"), {"options_n": 3}), 1.0 / 3.0), "luck: Choice Reaction, 1 of the colours shown")
	check(is_equal_approx(PlayScore.luck(_spec("symbol_coding"), {"difficulty": {"key_size": 6}}), 1.0 / 6.0), "luck: an answer from before keeps 1 in key size")
	check(PlayScore.luck(_spec("spatial_span"), {}) == 0.0 and PlayScore.luck(_spec("vigilance_stream"), {}) == 0.0, "luck: none for a tapped order or a catch game")


func _test_catch() -> void:
	## Dual N-Back: each target is a question; right = caught - wrong taps, not below 0.
	var nb := _spec("dual_nback")
	var rows := []
	for i in 5:   # 10 targets at 30%: 9 caught, 1 wrong tap = 8 right
		rows.append({"difficulty_index": 0.3, "practice": false, "targets": 2, "caught": 2 if i < 4 else 1, "false_taps": 1 if i == 0 else 0, "success": true})
	for i in 5:   # 10 targets at 45%: 6 caught, 1 wrong tap = 5 right
		rows.append({"difficulty_index": 0.45, "practice": false, "targets": 2, "caught": 2 if i < 1 else 1, "false_taps": 1 if i == 4 else 0, "success": false})
	rows.append({"difficulty_index": 0.45, "practice": false, "targets": 0, "caught": 0, "false_taps": 0, "success": true})
	var s := PlayScore.of_rows(nb, rows)
	check(s == 346, "catch game: 8 of 10 at 30%%, 5 of 10 at 45%%: 346 (%d)" % s)
	var items := PlayScore.answers(nb, rows)
	check(items.size() == 2, "catch game: one group per difficulty (%d)" % items.size())
	var over := []
	for i in 5:
		over.append({"difficulty_index": 0.3, "practice": false, "targets": 2, "caught": 2 if i < 4 else 1, "false_taps": 1 if i == 0 else 0})
	over.append({"difficulty_index": 0.45, "practice": false, "targets": 10, "caught": 1, "false_taps": 6})
	check(PlayScore.of_rows(nb, over) == 249, "catch game: more wrong taps than catches counts as 0 right, not less (%d)" % PlayScore.of_rows(nb, over))


func _test_steps_kept() -> void:
	## Spatial Span (order span, span, squares' speed, span, grid): a play makes 5 settings
	## harder; the next play starts by taking back the last one and can take back the rest.
	var span := _spec("spatial_span")
	var e := DifficultyEngine.new(span, span.start_difficulty())
	for i in 5:
		e.harder("x")
	check(e.d["span"] == 6 and e.d["isi_ms"] == 700 and e.d["grid"] == 4, "play 1 ends at 6 squares, 700 ms, a 4x4 grid")
	var mem := e.memory()
	check(mem["undo"] == ["span", "span", "isi_ms", "span", "grid"] and int(mem["pointer"]) == 0, "play 1 keeps its 5 steps in order")
	var e2 := DifficultyEngine.new(span, e.d, mem)
	e2.start_ease(1)
	check(e2.d["grid"] == 4 and e2.d["span"] == 5 and e2.d["isi_ms"] == 700, "play 2 starts with the last square step taken back; the 4x4 grid you can see stays")
	e2.easier("x")
	e2.easier("x")
	check(e2.d["span"] == 5 and e2.d["isi_ms"] == 800 and e2.d["grid"] == 3, "wrong answers in play 2 bring the grid (in play) and the speed back down too")
	var old := DifficultyEngine.new(span, e.d)
	for i in 3:
		old.easier("x")
	check(old.d["span"] == 3 and old.d["isi_ms"] == 700 and old.d["grid"] == 4, "without the kept steps, only squares came down (the old way)")
	var ch := DifficultyEngine.new(span, e.d, mem)
	ch.start_ease(-1)
	check(ch.d["span"] == 7 and ch.memory()["undo"].size() == 6, "a challenge start makes the next setting in turn harder")
	# saved and loaded with the difficulty
	Profile.store_difficulty(span, e.d, mem)
	Profile.difficulty_state = {}
	Profile.load_state()
	var saved: Dictionary = Profile.difficulty_state.get("spatial_span", {})
	check(saved.get("undo", []) == ["span", "span", "isi_ms", "span", "grid"] and int(saved.get("pointer", -1)) == 0, "the steps are saved and loaded with the difficulty")
	var sp := Profile.start_point(span, 1)
	check(sp["state"]["grid"] == 4 and sp["state"]["span"] == 5 and sp["memory"]["undo"].size() == 4, "start_point: eased by the last step you can't see, with the steps left")
	check(Profile.start_difficulty(span, 1) == sp["state"], "start_difficulty gives the same start")
	check(Profile.start_difficulty(span, 0) == e.d, "no ease: the saved settings")


func _test_looks() -> void:
	## Choice Reaction (order: time limit, colours, time limit, wait): the number of colours
	## is a look you can see, so the start of a play leaves it; play changes it, with its card.
	var cr := _spec("choice_reaction")
	check((cr.dims()["alternatives"] as Dictionary).has("new_look") and not (cr.dims()[str(cr.order()[0])] as Dictionary).has("new_look"), "Choice Reaction: the colours are a look you can see, the time limit is not")
	var step_rw := float(cr.dims()["response_window_ms"]["step"])
	var e := DifficultyEngine.new(cr, cr.start_difficulty())
	e.harder("x")   # the time limit; the colours are next in turn
	var ch := DifficultyEngine.new(cr, e.d, e.memory())
	ch.start_ease(-1)
	check(ch.d["alternatives"] == e.d["alternatives"] and is_equal_approx(float(ch.d["response_window_ms"]), float(e.d["response_window_ms"]) + step_rw), "challenge start: the colours wait for play, the next time limit step comes instead")
	check(int(ch.memory()["pointer"]) == 3, "challenge start: the turn moves past the step taken (%d)" % int(ch.memory()["pointer"]))
	var up := e.d.duplicate()
	up["alternatives"] = int(up["alternatives"]) + 1
	var ez := DifficultyEngine.new(cr, up, {"undo": ["response_window_ms", "alternatives"], "pointer": 2})
	ez.start_ease(1)
	check(ez.d["alternatives"] == up["alternatives"] and is_equal_approx(float(ez.d["response_window_ms"]), float(up["response_window_ms"]) - step_rw), "easier start: the colours stay, the time limit step is taken back")
	check(ez.memory()["undo"] == ["alternatives"] and ez.hold == 0, "easier start: the colour step is left for play")
	ez.easier("fail")
	check(ez.d["alternatives"] == e.d["alternatives"] and ez.hold == DifficultyEngine.SETTLE_ANSWERS, "in play, the colour step comes back with its settle time")


func _test_decimal_save() -> void:
	## Stroop's no-go share 0.2 is 0.19999999999999998 in the engine but 0.2 in the save
	## (15 digits). Reading it back is not a move, so the steps stay (review, 16 Dec).
	var st := _spec("stroop_gonogo")
	check(float(st.typed("nogo_ratio", 0.2)) != 0.2, "the engine's 0.2 is not exactly the saved 0.2 (the case the review found)")
	var e := DifficultyEngine.new(st, st.start_difficulty())
	for i in 3:
		e.harder("x")   # time limit, wrong-colour words, time limit; the no-go share stays 0.2
	Profile.store_difficulty(st, e.d, e.memory())
	Profile.difficulty_state = {}
	Profile.load_state()
	Profile._snap_saved_levels()
	var saved: Dictionary = Profile.difficulty_state.get("stroop_gonogo", {})
	check((saved.get("undo", []) as Array).size() == 3, "a decimal setting read back from the save keeps the steps (%d)" % (saved.get("undo", []) as Array).size())
	var sp := Profile.start_point(st, 1)
	check(sp["memory"]["undo"].size() == 2 and is_equal_approx(float(sp["state"]["nogo_ratio"]), 0.2), "and the next play takes back the last of them")


func _test_old_save() -> void:
	## A save from before round 9 has settings but no steps: they are rebuilt in the game's order.
	var span := _spec("spatial_span")
	var mem := DifficultyEngine.rebuilt_memory(span, {"span": 5, "isi_ms": 700, "grid": 3})
	check(mem["undo"] == ["span", "span", "isi_ms"] and int(mem["pointer"]) == 3, "rebuilt: 2 square steps and 1 speed step, in order (%s, %d)" % [str(mem["undo"]), int(mem["pointer"])])
	check(DifficultyEngine.rebuilt_memory(span, span.start_difficulty())["undo"].is_empty(), "rebuilt: nothing at the start settings")
	Profile.difficulty_state["spatial_span"] = {"state": {"span": 5, "isi_ms": 700, "grid": 3}, "reach": 0.0, "updated_at": ""}
	var one := Profile.start_difficulty(span, 1)
	check(one["span"] == 5 and one["isi_ms"] == 800, "an old save: the speed step comes back first (%s)" % str(one))
	var two := Profile.start_difficulty(span, 2)
	check(two["span"] == 4 and two["isi_ms"] == 800 and two["grid"] == 3, "an old save eased 2: speed and one square (%s)" % str(two))
	Profile.store_difficulty(span, {"span": 4, "isi_ms": 800, "grid": 3})
	check(not Profile.difficulty_state["spatial_span"].has("undo"), "a store without steps saves none (rebuilt next time)")
