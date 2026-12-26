extends Node
## Round 7 headless test, stage 3 (14 Dec): the game screens and the wording of
## mockups 6 and 7, with the numbers from your games on 14 Dec. The round page,
## the end of a game, the difficulty card going up, down and steady, the
## assessment pages, the confidence sheet, and the new words on Home, Assessments,
## the end of a session, Welcome and Games. No page may still say task, trial,
## baseline, check-up, index or calibration. Round 8 (15 Dec): Home's "Which games?"
## and the Choose games page, with the words of mockups 4 and 5. Round 10 (16 Dec):
## "Which games?" is its own step after Start session.
## Run: godot --headless --path . res://tests/wording_test.tscn

var failures: Array[String] = []
const OLD_WORDS := "\\b(tasks?|trials?|baselines?|check-ups?|checkups?|index|calibration|reach)\\b"
var old_re := RegEx.new()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
	old_re.compile("(?i)" + OLD_WORDS)
	_run.call_deferred()


func _run() -> void:
	Store.set_base_dir("user://test_wording_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	await _test_round_page()
	await _test_game_complete()
	_test_card_directions()
	await _test_assessment_pages()
	await _test_home()
	_test_tips()
	await _test_assessments_page()
	await _test_summary()
	await _test_other_pages()
	await _test_choose_games()
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


# ---- helpers ----

static func _plain(s: String) -> String:
	return s.replace(" ", " ")


func _texts(n: Node, out: Array = []) -> Array:
	## Every word a player can read under n, with non-breaking spaces as spaces.
	if n is Label:
		out.append(_plain((n as Label).text))
	elif n is Button:
		out.append(_plain((n as Button).text))
	elif n is RichTextLabel:
		out.append(_plain((n as RichTextLabel).get_parsed_text()))
	for c in n.get_children():
		_texts(c, out)
	return out


func _expect(where: String, texts: Array, wants: Array) -> void:
	for w in wants:
		check(texts.has(w), "%s: '%s'" % [where, w])


func _no_old_words(where: String, texts: Array) -> void:
	## A game's own name is left as it is ("Dual Task": a question for the checkpoint).
	var names := {}
	for spec in Tasks.all():
		names[spec.display_name] = true
		names[spec.display_name + " · Level %d" % SessionPlanner.unlock_level(spec)] = true
	for sid in Tasks.primary_skills():
		names[Tasks.skill_name(sid)] = true
	var bad: Array = []
	for t in texts:
		if old_re.search(str(t)) != null and not names.has(str(t)):
			bad.append(t)
	check(bad.is_empty(), "%s: no task, trial, baseline, check-up, index, calibration or reach (%s)" % [where, str(bad)])


func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text == text:
		return n
	for c in n.get_children():
		var b := _find_button(c, text)
		if b != null:
			return b
	return null


func _page(scene: String) -> Node:
	var n: Node = load(scene).instantiate()
	add_child(n)
	await get_tree().process_frame
	return n


func _strip(n: int, slow: Array) -> Array:
	var out: Array = []
	for i in n:
		out.append("slow" if slow.has(i) else "correct")
	return out


func _card_texts(ch: Dictionary) -> Array:
	var out: Array = []
	for p in PresentationBase.difficulty_card_parts(ch):
		_texts(p, out)
		(p as Node).free()
	return out


static func _days_ago(d: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system() - d * 86400.0), true)


# ---- the game screens (mockup 7) ----

func _test_round_page() -> void:
	## Phone 2: Choice Reaction in free play after round 1 (09:47).
	var cr := Tasks.get_spec("choice_reaction")
	var pres := PresentationBase.new()
	add_child(pres)
	pres.setup(cr, {})
	pres.context["points_round"] = 473
	var info := {"round_index": 0, "rounds": 0, "accuracy": 26.0 / 30.0, "rt_median_ms": 632, "outcomes": _strip(30, [6, 7, 20, 21]),
		"changes": TaskRunner.describe_changes(cr, {"alternatives": 2, "foreperiod_max_ms": 750, "response_window_ms": 1050}, {"alternatives": 2, "foreperiod_max_ms": 1250, "response_window_ms": 750})}
	pres.show_replay_round(info)   # waits for Another round or Done
	await get_tree().process_frame
	var t := _texts(pres.overlay)
	_expect("round page", t, ["Round 1 done", "Nice and steady", "87%", "right", "0.63 s", "typical answer", "+473", "points",
		"Difficulty up: 14% → 43%", "Start 14%", "Now 43%", "Time to answer: 0.75 s, was 1.05 s",
		"Longest pause before the circle: 1.25 s, was 0.75 s", "Unchanged: colours to choose from, 2",
		"This round", "wrong", "too slow", "Another round", "Done"])
	check(t.find("Time to answer: 0.75 s, was 1.05 s") < t.find("Longest pause before the circle: 1.25 s, was 0.75 s"), "round page: time to answer comes before the pause, as in mockup 7")
	check(not t.any(func(x): return str(x).contains("Reach") or str(x).contains("accuracy") or str(x).contains("ms median") or str(x) == "correct"), "round page: no reach, accuracy, ms median or 'correct' (%s)" % str(t))
	_no_old_words("round page", t)
	pres.overlay_alt_button.pressed.emit()   # Done
	await get_tree().process_frame
	pres.queue_free()


func _test_game_complete() -> void:
	## Phone 3: Stroop Go/No-Go in your 09:01 session. 18 Dec: grey words are no longer a
	## setting (one in every round), so the grey-word share saved then is left out.
	var st := Tasks.get_spec("stroop_gonogo")
	var pres := PresentationBase.new()
	add_child(pres)
	pres.setup(st, {})
	pres.context["points_run"] = 356
	pres.context["next_label"] = "Next game"
	var summary := {"mode": "training", "accuracy": 21.0 / 24.0, "rt_median_ms": 932,
		"start_difficulty": {"incongruent_ratio": 0.4, "nogo_ratio": 0.2, "response_window_ms": 1200},
		"end_difficulty": {"incongruent_ratio": 0.6, "nogo_ratio": 0.3, "response_window_ms": 1200},
		"last_round": {"outcomes": _strip(24, [5, 13, 20])}}
	pres.show_completion(summary)
	await get_tree().process_frame
	var t := _texts(pres.overlay)
	_expect("game complete", t, ["Game complete", "Nice and steady", "88%", "right", "0.93 s", "typical answer", "+356", "points",
		"Difficulty up: 30% → 41%", "Start 30%", "Now 41%",
		"Words that don't match their ink: 6 in 10, was 4 in 10",
		"Unchanged: time to answer, 1.2 s", "Last round"])
	check(not t.any(func(x): return str(x).contains("Grey words")), "game complete: the grey-word share saved before 18 Dec is left out")
	check(pres.overlay_button.text == "Next game", "game complete: the button says Next game")
	_no_old_words("game complete", t)
	pres.overlay_button.pressed.emit()
	await get_tree().process_frame
	pres.queue_free()


func _test_card_directions() -> void:
	## The side examples of mockup 7, and settings that moved both ways.
	var ss := Tasks.get_spec("spatial_span")
	var d := {"span": 3, "isi_ms": 800, "grid": 3}
	var steady := TaskRunner.describe_changes(ss, d, d)
	var t := _card_texts(steady)
	_expect("steady card (your 09:19 warm-up)", t, ["Difficulty steady at 13%", "Start and now 13%",
		"Same settings as at the start: squares to remember, 3; time per square, 0.8 s; grid size, 3×3"])
	var cr := Tasks.get_spec("choice_reaction")
	var down := TaskRunner.describe_changes(cr, {"alternatives": 2, "foreperiod_max_ms": 1250, "response_window_ms": 750}, {"alternatives": 2, "foreperiod_max_ms": 1000, "response_window_ms": 750})
	t = _card_texts(down)
	_expect("down card", t, ["Difficulty down: 43% → 38%", "Now 38%", "Start 43%", "Longest pause before the circle: 1 s, was 1.25 s",
		"Unchanged: time to answer, 0.75 s; colours to choose from, 2"])
	check(t.find("Now 38%") < t.find("Start 43%"), "down card: the key reads Now, then Start, as in mockup 7")
	var hatched := false
	for p in PresentationBase.difficulty_card_parts(down):
		for sw in (p as Node).find_children("*", "", true, false):
			if sw is UICharts.Swatch and (sw as UICharts.Swatch).hatched:
				hatched = true
		(p as Node).free()
	check(hatched, "down card: the part given back is striped amber")
	var mr := Tasks.get_spec("mental_rotation")
	var mixed := TaskRunner.describe_changes(mr, {"angle_max": 90, "cells": 4, "response_window_ms": 7000}, {"angle_max": 60, "cells": 5, "response_window_ms": 7000})
	t = _card_texts(mixed)
	_expect("Mental Rotation card (your 09:52 free play)", t, ["Difficulty down: 18% → 13%", "Largest turn: 60°, was 90°", "Blocks per figure: 5, was 4", "Unchanged: time to answer, 7 s"])
	# 18 Dec: Stroop's grey words are no longer a setting, so Flanker Search: a step harder
	# on one setting and a step easier on another leave it at 30%
	var fl := Tasks.get_spec("flanker_search")
	var both := TaskRunner.describe_changes(fl, {"flankers": 2, "incongruent_ratio": 0.5, "response_window_ms": 1100}, {"flankers": 2, "incongruent_ratio": 0.6, "response_window_ms": 1200})
	t = _card_texts(both)
	_expect("settings that moved both ways", t, ["Difficulty steady at 30%", "Side arrows pointing the other way: 6 in 10, was 5 in 10", "Time to answer: 1.2 s, was 1.1 s", "Unchanged: arrows in the row, 3"])


func _test_assessment_pages() -> void:
	## Instructions (Main game, answers, practise), an assessment part, the page
	## after part 1, the end of an assessment, and the confidence sheet.
	var st := Tasks.get_spec("stroop_gonogo")
	var pres := PresentationBase.new()
	add_child(pres)
	pres.setup(st, {})
	pres.context = {"slot": "core", "mode": "training", "trials": 24, "typical_trial_s": 2.5, "practice": 8, "rounds": 1}
	pres.show_instructions(TaskRunner.instructions_text(st, true), true)
	await get_tree().process_frame
	var t := _texts(pres.overlay)
	_expect("instructions", t, ["Main game · Inhibitory Control", "24 answers · about 1 minute · 8 to practise first"])
	_no_old_words("instructions", t)
	pres.overlay_button.pressed.emit()
	await get_tree().process_frame
	pres.ask_confidence()
	await get_tree().process_frame
	t = _texts(pres.conf_panel)
	_expect("how sure were you", t, ["How sure were you?", "We ask this once a round. It doesn't change your score."])
	pres.conf_buttons[2].pressed.emit()
	await get_tree().process_frame
	pres.queue_free()

	var ss := Tasks.get_spec("spatial_span")
	var p2 := PresentationBase.new()
	add_child(p2)
	p2.setup(ss, {})
	p2.context = {"slot": "assessment", "mode": "assessment", "part": 1, "parts": 3, "series_kind": "baseline", "trials": 8, "typical_trial_s": 8.0, "practice": 0, "rounds": 1}
	p2.show_instructions(TaskRunner.instructions_text(ss, true), true)
	await get_tree().process_frame
	t = _texts(p2.overlay)
	_expect("assessment instructions", t, ["Assessment · part 1 of 3 · Spatial Memory", "8 answers · about 1 minute"])
	p2.overlay_button.pressed.emit()
	await get_tree().process_frame
	p2.show_part_done({"kind": "baseline", "parts_done": 1, "parts": 3})
	await get_tree().process_frame
	t = _texts(p2.overlay)
	_expect("after part 1", t, ["Assessment", "Part 1 of 3 done", "Spatial Span",
		"2 parts left, about a minute each. Do the next one now, or later: it then comes first in your next session.", "Next part now", "Later"])
	_no_old_words("after part 1", t)
	p2.overlay_alt_button.pressed.emit()
	await get_tree().process_frame

	var first := {"id": "a1", "task_id": "spatial_span", "raw_score": 2.3333, "direction": "higher_better", "ts": "2026-12-14 03:35:00"}
	var later := {"id": "a2", "task_id": "spatial_span", "raw_score": 3.3, "direction": "higher_better", "ts": "2026-12-28 03:35:00"}
	var first_text := SkillView.assessment_result_text(ss, [first], first)
	check(first_text == "Your starting point is about 4 squares. You'll find it on Profile.", "result: the first assessment sets the starting point (%s)" % first_text)
	var later_text := SkillView.assessment_result_text(ss, [first, later], later)
	check(later_text == "Better than your start: about 5 squares now, 4 at the start.", "result: a later one compares with it (%s)" % later_text)
	var sr := {"id": "s1", "task_id": "stroop_gonogo", "raw_score": 1043.8, "direction": "lower_better", "ts": "2026-12-14 03:38:16"}
	check(SkillView.assessment_result_text(st, [sr], sr) == "Your starting point is 1.04 s per correct answer. You'll find it on Profile.", "result: a time game names its unit")
	# round 9 (16 Dec): a test saved with its score shows the score
	var first9 := first.merged({"play_score": 365}, true)
	var later9 := later.merged({"play_score": 412}, true)
	var t9 := SkillView.assessment_result_text(ss, [first9], first9)
	check(t9 == "Your score is 365. That's your starting point: you'll see it on the game's page in Reports.", "result: the first test's score is the starting point (%s)" % t9)
	t9 = SkillView.assessment_result_text(ss, [first9, later9], later9)
	check(t9 == "Your score is 412. Your first assessment scored 365.", "result: a later test names the first one's score (%s)" % t9)
	p2.show_completion({"mode": "assessment", "result_text": first_text})
	await get_tree().process_frame
	t = _texts(p2.overlay)
	_expect("assessment complete", t, ["Assessment complete", "Spatial Span", first_text, "Continue"])
	_no_old_words("assessment complete", t)
	p2.overlay_button.pressed.emit()
	await get_tree().process_frame
	p2.queue_free()


# ---- the four pages of mockup 6, and Games ----

func _test_home() -> void:
	## Round 10 (16 Dec): the line about the assessment part that opens the session
	## is on the "Which games?" step now, after Start session.
	Profile.reset_for_test()
	Profile.pending_session = {}
	var home := await _page("res://ui/main.tscn")
	var t := _texts(home)
	var n := Profile.unlocked_ids().size()
	_expect("home, new player", t, ["%d games don't have a starting point yet." % n, "Play any unlocked game, one round at a time.", "20 min unlocks once you have 5 games."])
	check(_find_button(home, "Start") != null and _find_button(home, "Do it") == null, "home: the banner's button says Start")
	check(not t.any(func(x): return str(x).begins_with("First: ")), "home: the assessment line is on the next step")
	_no_old_words("home", t)
	var tip := DailyTip.today(SessionPlanner.unlocked(Tasks.all(), Profile.level()))
	check(not tip.is_empty() and t.has("Today's tip:") and t.has(str(tip.get("name", ""))) and t.has(str(tip.get("text", ""))), "home: today's tip shows (%s)" % str(tip.get("name", "none")))
	home.queue_free()
	var wg := await _page("res://ui/which_games.tscn")
	_expect("which games, new player", _texts(wg), ["First: Spatial Span assessment, part 1 of 3 (about 1 min). It sets your starting point."])
	wg.queue_free()
	for id in Profile.unlocked_ids():
		Profile.assessment_meta[id] = {"count": 1, "ts": _days_ago(20.0), "sessions_count": 0}
	var home2 := await _page("res://ui/main.tscn")
	t = _texts(home2)
	_expect("home, assessments due", t, ["%d assessments are due." % n])
	_no_old_words("home, due", t)
	home2.queue_free()
	wg = await _page("res://ui/which_games.tscn")
	check(not _texts(wg).any(func(x): return str(x).begins_with("First: ")), "which games: no assessment part opens the session once every game has a starting point")
	wg.queue_free()
	Profile.assessment_meta.erase(Profile.unlocked_ids()[0])
	Profile.start_series(Profile.unlocked_ids()[0])
	Profile.assessment_series[Profile.unlocked_ids()[0]]["kind"] = "checkup"
	wg = await _page("res://ui/which_games.tscn")
	t = _texts(wg)
	_expect("which games, a later assessment", t, ["First: %s assessment, part 1 of 3 (about 1 min)." % Tasks.get_spec(Profile.unlocked_ids()[0]).display_name])
	wg.queue_free()
	Profile.pending_session = {}


func _test_tips() -> void:
	## v2 item 1 (17 Dec): one tip per game, in plain words. The open games take
	## turns, a game a day, in the Games list's order; with no game open, no tip.
	var tips := DailyTip.tips()
	var specs := Tasks.all()
	check(tips.size() == specs.size() and specs.all(func(s): return str(tips.get(s.id, "")).strip_edges() != ""), "tips: one for each of the %d games" % specs.size())
	_no_old_words("tips", tips.values())
	var order := DailyTip.list_order(specs)
	var turns := order.size() == specs.size()
	for d in specs.size():
		turns = turns and str(DailyTip.pick(specs, 20000 + d).get("id", "")) == order[(20000 + d) % order.size()].id
	check(turns, "tips: the games take turns, a game a day, in the Games list's order")
	check(str(DailyTip.pick([Tasks.get_spec("grid_recall")], 20001).get("name", "")) == "Grid Recall", "tips: one open game shows every day")
	check(DailyTip.pick([], 20000).is_empty(), "tips: no tip when no game is open")


func _test_assessments_page() -> void:
	## One game in each state, with your Spatial Span and Stroop results.
	Profile.reset_for_test()
	Profile.progression["level"] = 5
	Profile.sessions_count = 10
	var ids := Profile.unlocked_ids()
	check(ids.has("spatial_span") and ids.has("stroop_gonogo") and ids.has("number_sprint") and ids.has("choice_reaction"), "assessments: Level 5 has these games unlocked (%s)" % str(ids))
	Profile.assessment_meta["spatial_span"] = {"count": 2, "ts": _days_ago(20.0), "sessions_count": 0}
	Store.append("assessments", {"id": "p1", "task_id": "spatial_span", "raw_score": 2.3333, "direction": "higher_better", "ts": _days_ago(40.0)})
	Store.append("assessments", {"id": "p2", "task_id": "spatial_span", "raw_score": 3.3, "direction": "higher_better", "ts": _days_ago(20.0)})
	Profile.assessment_meta["stroop_gonogo"] = {"count": 1, "ts": _days_ago(1.0), "sessions_count": 8}
	Profile.assessment_series["number_sprint"] = {"id": "ns", "kind": "baseline", "parts_done": 1, "run_ids": [], "climb": {}, "climbs": []}
	Profile.assessment_meta["flanker_search"] = {"count": 1, "ts": _days_ago(2.0), "sessions_count": 9}
	Profile.assessment_series["flanker_search"] = {"id": "fs", "kind": "checkup", "parts_done": 2, "run_ids": [], "climb": {}, "climbs": []}
	var page := await _page("res://ui/assess.tscn")
	var t := _texts(page)
	var by := str(SkillView.due("stroop_gonogo", SkillView.bias())["text"])
	_expect("assessments", t, [
		"Each assessment is 3 short parts of about a minute. Your first one in each game sets your starting point. After that, an assessment comes every 10 sessions or 14 days, whichever comes first. Assessments only measure: the difficulty stays the same and there are no points.",
		"Assessment due · last time about 5 squares", "Done · %s, or after 8 more sessions" % ("next " + by),
		"Starting point: part 2 of 3 next", "Assessment: part 3 of 3 next", "No starting point yet · 3 parts of about 1 min",
		"Continue", "Start", "Redo", "Unlocks at Level 6"])
	check(by.begins_with("by "), "assessments: the next one has a date (%s)" % by)
	check(_find_button(page, "Check-up") == null, "assessments: no Check-up button")
	var missing := 0
	for id in ids:
		var s := Profile.task_state(id)
		if s == "baseline" or (s == "in_progress" and str(Profile.series(id).get("kind", "")) == "baseline"):
			missing += 1
	_expect("assessments banner", t, ["%d starting points to measure. Each session starts with the next part until they're done." % missing])
	_no_old_words("assessments", t)
	page.queue_free()


func _test_summary() -> void:
	Profile.reset_for_test()
	Store.append("assessments", {"id": "cr1", "task_id": "choice_reaction", "raw_score": 646.0, "direction": "lower_better", "ts": _days_ago(20.0), "details": {"accuracy": 0.96, "rt_median_ms": 646.0}})
	var base := {"trials": 48, "accuracy": 0.9, "points": 410, "started_at": Store.now(), "ended_at": Store.now(), "runs": 1, "runs_planned": 1,
		"run_summaries": [{"task_id": "stroop_gonogo", "slot": "core", "accuracy": 0.75, "reach": 0.23}],
		"new_unlocks": ["grid_recall"], "new_achievements": ["five_tasks", "baselines_done"],
		"assessment_parts": [
			{"task_id": "spatial_span", "kind": "baseline", "parts_done": 1, "complete": false},
			{"task_id": "choice_reaction", "kind": "baseline", "parts_done": 3, "complete": true, "assessment_id": "cr1"}]}
	Profile.last_session_summary = base.merged({"mode": "free_play", "stopped_early": true}, true)
	var page := await _page("res://ui/summary.tscn")
	var t := _texts(page)
	_expect("end of a replay stopped early", t, ["Game stopped early", "Every answer you finished is saved.", "48", "answers", "+410",
		"Games played", "Stroop Go/No-Go", "Main game", "75% right", "Difficulty reached 23%",
		"Unlocked: Grid Recall, for Visual Memory. It joins your next session.",
		"Spatial Span assessment: part 1 of 3 done. Part 2 comes first in your next session.",
		"Choice Reaction assessment done. Your starting point is 0.65 s per answer. You'll find it on Profile.",
		"Play 5 different games", "Set every starting point",
		"Points and levels show how much you play. Your score in each game shows how well."])
	_no_old_words("end of session", t)
	page.queue_free()
	Store.append("assessments", {"id": "cr2", "task_id": "choice_reaction", "raw_score": 560.0, "direction": "lower_better", "ts": Store.now(), "details": {"accuracy": 0.97, "rt_median_ms": 560.0}})
	var notes: Array = base["assessment_parts"].duplicate(true)
	notes[1]["assessment_id"] = "cr2"
	Profile.last_session_summary = base.merged({"mode": "free_play", "stopped_early": false, "assessment_parts": notes}, true)
	page = await _page("res://ui/summary.tscn")
	t = _texts(page)
	_expect("end of a replay", t, ["Game finished", "Choice Reaction assessment done. Better than your start: 0.56 s now, 0.65 s at the start."])
	page.queue_free()
	# round 8 (15 Dec): the title counts the time spent answering, in seconds under a minute
	for c in [[40.2, "40 seconds well spent"], [0.6, "1 second well spent"], [59.4, "59 seconds well spent"], [59.6, "1 minute well spent"], [150.0, "3 minutes well spent"]]:
		Profile.last_session_summary = base.merged({"mode": "training", "active_s": c[0]}, true)
		page = await _page("res://ui/summary.tscn")
		_expect("end of a session after %.1f s of answers" % c[0], _texts(page), [c[1]])
		page.queue_free()


func _test_other_pages() -> void:
	var w := await _page("res://ui/welcome.tscn")
	var t := _texts(w)
	_expect("welcome", t, ["Pick 5, 10 or 20 minutes. A session mixes memory, attention, speed and reasoning games, and gets harder or easier as you play.",
		"Your own starting point", "A short assessment in each game sets your starting point. Later assessments compare you with it, never with other people."])
	_no_old_words("welcome", t)
	w.queue_free()
	var g := await _page("res://ui/games.tscn")
	t = _texts(g)
	_expect("games", t, ["Play any unlocked game at your saved difficulty. You earn XP and keep your daily streak. Your training session count stays the same."])
	_no_old_words("games", t)
	g.queue_free()
	for scene in ["res://ui/profile.tscn", "res://ui/reports.tscn", "res://ui/about.tscn", "res://ui/settings.tscn"]:
		var p := await _page(scene)
		_no_old_words(scene.get_file(), _texts(p))
		p.queue_free()


# ---- round 8, 15 Dec: "Which games?" and Choose games (mockups 4 and 5); round 10,
# 16 Dec: "Which games?" is its own step after Start session on Home ----

func _test_choose_games() -> void:
	Profile.reset_for_test()
	Profile.progression["level"] = 5
	Profile.player["last_length_min"] = 5
	Profile.pending_session = {}
	Profile.set_game_picks(["number_sprint", "spatial_span", "stroop_gonogo"])
	var wg := await _page("res://ui/which_games.tscn")
	var t := _texts(wg)
	_expect("which games, picks that fit", t, ["Which games?", "For your 5 min session.", "Auto", "Choose games", "Change", "Start",
		"Spatial Span, Stroop Go/No-Go and Number Sprint: about 4 of 5 min. More rounds fill the rest."])
	check(not wg.start_button.disabled, "which games, picks that fit: Start can be tapped")
	check(not wg.auto_list.visible and wg.picks_label.visible and not wg.warn_label.visible, "which games, picks that fit: the picks line, not Auto's games")
	check(wg.picks_tiles.get_child_count() == 3, "which games, picks that fit: one picture for each picked game")
	_no_old_words("which games, choose games", t)
	wg.queue_free()

	Profile.set_game_picks(["spatial_span", "stroop_gonogo", "number_sprint", "flanker_search", "choice_reaction"])
	wg = await _page("res://ui/which_games.tscn")
	t = _texts(wg)
	_expect("which games, picks that don't fit", t, ["Your 5 games need about 7 min. Go back and pick 10 min, or change your games."])
	check(wg.warn_label.visible and not wg.picks_label.visible, "which games, picks that don't fit: the orange line shows")
	check(wg.warn_label.get_theme_color("font_color") == UIStyle.PROGRESS, "which games, picks that don't fit: the line is orange")
	check(wg.start_button.disabled and wg.start_button.modulate.a < 0.5, "which games, picks that don't fit: Start is dimmed")
	check(wg.picks_tiles.get_child_count() == 5, "which games, picks that don't fit: no game is dropped")
	_no_old_words("which games, picks that don't fit", t)
	wg.queue_free()
	Profile.pending_session = {"duration_s": 600, "alertness": 2, "mood": 2}   # 10 min picked on Home
	wg = await _page("res://ui/which_games.tscn")
	check(wg.picks_label.visible and not wg.warn_label.visible and not wg.start_button.disabled and is_equal_approx(wg.start_button.modulate.a, 1.0), "which games, the same games in a 10 min session: they fit, Start can be tapped")
	_expect("which games, the same games in a 10 min session", _texts(wg), ["For your 10 min session.", "Spatial Span, Stroop Go/No-Go, Number Sprint, Flanker Search and Choice Reaction: about 7 of 10 min. More rounds fill the rest."])
	wg.queue_free()

	Profile.set_games_mode("auto")
	Profile.pending_session = {}
	wg = await _page("res://ui/which_games.tscn")
	t = _texts(wg)
	check(wg.auto_list.visible and not wg.picks_box.visible and not wg.start_button.disabled, "which games, Auto: the games it picked, Start ready")
	_expect("which games, Auto", t, ["Warm-up", "Main game", "Cool-down"])
	_no_old_words("which games, Auto", t)
	var plan: Array = SessionPlanner.plan(300, Tasks.all(), Profile.planner_state())
	var names: Array = plan.map(func(sl): return Tasks.get_spec(str(sl["task_id"])).display_name)
	check(names.all(func(nm): return t.has(nm)) and wg.auto_list.get_child_count() == plan.size(), "which games, Auto: the games the session plays %s" % [names])
	wg.queue_free()

	var home := await _page("res://ui/main.tscn")
	t = _texts(home)
	check(not t.has("Which games?") and not t.has("Change"), "home: Which games? is the next step now")
	_expect("home, round 10", t, ["Scout · Level 5", "This week", "Each bar: the average score of the games you played that day.", "Start session"])
	_no_old_words("home, round 10", t)
	home.queue_free()

	Profile.set_game_picks(["spatial_span", "stroop_gonogo", "number_sprint"])
	var page := await _page("res://ui/choose_games.tscn")
	t = _texts(page)
	_expect("choose games", t, ["Choose games",
		"Pick the games for your 5 min session. More rounds fill any time left over. The app sets the order, and the first game starts a little easier.",
		"Memory", "Attention", "Processing Speed", "Executive Function", "Visuospatial Ability", "Numerical Ability",
		"Spatial Span", "Pair Association", "Choice Reaction", "about 1 min", "about 2 min", "about 2 min, more than the 1 min left", "4 of 5 min used", "Done"])
	check(not t.has("Reasoning"), "choose games: groups with no unlocked game are left out")
	check(not page.hint_label.visible and not page.done_button.disabled, "choose games, some picked: Done can be tapped")
	_no_old_words("choose games", t)
	page.queue_free()

	Profile.player["game_picks"] = []
	Profile.set_games_mode("auto")
	page = await _page("res://ui/choose_games.tscn")
	t = _texts(page)
	_expect("choose games, nothing picked", t, ["0 of 5 min used", "Pick at least 1 game"])
	check(page.hint_label.visible and page.done_button.disabled, "choose games, nothing picked: Done waits")
	_no_old_words("choose games, nothing picked", t)
	page.queue_free()
