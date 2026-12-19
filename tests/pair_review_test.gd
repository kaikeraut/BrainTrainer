extends Node
## v2 item 3 (18 Dec): Pair Review. Its pairs; the days a pair comes back (1, 3 and 7 days
## after it is learned; right all 3 times = kept; a miss starts it over tomorrow; pairs left
## waiting are all asked at the next play); next time's new pairs (2 to 5); once a day; its
## rows and score; where it shows; its screens; and in the session: from Games (its first day
## only teaches, the next day asks) and in an Auto Start session right after Word Recall's
## words (ended there: nothing of it saved, still to play today).
## Days are set with PairReview.day_override. The driver lives under the root so it survives
## the page changes of the session part.
## Run: godot --headless --path . res://tests/pair_review_test.tscn


func _ready() -> void:
	HowToCards.auto = false   # the panel part opens the cards itself
	var d := Driver.new()
	d.name = "PairReviewDriver"
	get_tree().root.add_child.call_deferred(d)


class Driver extends Node:
	const D := 20000   # a day number for the rules part
	var failures: Array[String] = []
	var spec: TaskSpec

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append(msg)
			printerr("FAIL: " + msg)
		else:
			print("ok   " + msg)

	func _ready() -> void:
		_run.call_deferred()

	func _run() -> void:
		_fresh("rules")
		spec = Tasks.get_spec(PairReview.ID)
		if spec == null:
			check(false, "spec: Pair Review is loaded")
		else:
			_test_pairs()
			_test_spec()
			_test_lists()
			_test_next_count()
			_test_days()
			await _test_panel()
			await _test_sessions()
		PairReview.day_override = -1
		HowToCards.auto = true
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)

	func _fresh(tag: String) -> void:
		## A new player at Level 13, where Pair Review opens.
		Store.set_base_dir("user://test_pair_review_%s_%d" % [tag, int(Time.get_unix_time_from_system())])
		Profile.reset_for_test()
		Profile.progression["xp"] = 12 * Profile.XP_PER_LEVEL   # Level 13 (points set the level)
		Profile.progression["level"] = 13
		Profile.save_state()

	# ---- its pairs, its game file, where it shows ----

	func _test_pairs() -> void:
		var syms := {}
		var words := {}
		var bad: Array = []
		for p in PairReview.PAIRS:
			var s := str(p[0])
			var w := str(p[1])
			if syms.has(s) or words.has(w) or s.length() != 1 or s.unicode_at(0) >= 0x1F000 or w != w.to_lower() or w.contains(" "):
				bad.append(p)
			syms[s] = true
			words[w] = true
		check(PairReview.PAIRS.size() == 60 and bad.is_empty(), "pairs: 60, each one symbol and one lower-case word, none twice %s" % [bad])
		var pa: Array = load("res://engine/generators/pair_association.gd").WORDS
		var other: Array = words.keys().filter(func(w): return pa.has(w) or WordRecall.WORDS.has(w))
		check(other.is_empty(), "pairs: none of Pair Association's or Word Recall's words %s" % [other])
		var pics: Script = load("res://ui/howto/pics/pair_review.gd")
		var demo: Array = []
		for p in pics.TEACH + pics.KEPT:
			demo.append(str(p[0]))
			demo.append(str(p[1]))
		demo.append_array(pics.CHOICES)
		var shared: Array = demo.filter(func(x): return syms.has(x) or words.has(x))
		check(shared.is_empty(), "pairs: How to play's pairs are not real ones %s" % [shared])

	func _test_spec() -> void:
		check(bool(spec.data.get("daily", false)) and not spec.data.has("assessment"), "spec: a daily game, no assessment")
		check(PairReview.option_count(spec) == 4 and PairReview.gap_days(spec).map(func(x): return int(x)) == [1, 3, 7] and PairReview.count_now(spec) == 2, "spec: 4 words to pick from, back after 1, 3 and 7 days, 2 new pairs to start")
		check(SessionPlanner.unlock_level(spec) == 13 and spec.display_name == "Pair Review", "spec: Pair Review, unlocks at Level 13")
		check(HowToCards.has_cards(PairReview.ID) and HowToPictures.has_picture(PairReview.ID) and not GameTile._build(PairReview.ID).is_empty(), "spec: its 4 How to play cards, their pictures and its game picture")

	func _test_lists() -> void:
		var ids: Array = Tasks.all().map(func(s): return s.id)
		var gids: Array = Tasks.games().map(func(s): return s.id)
		var sids: Array = Tasks.scored().map(func(s): return s.id)
		check(ids.size() == 16 and ids.has("listening") and ids.has("reading") and not ids.has(PairReview.ID), "lists: 16 games to plan and choose; Pair Review not among them")
		check(gids.size() == 17 and gids.has(PairReview.ID) and sids.size() == 18 and sids.has(PairReview.ID), "lists: on the Games list (17) and where scores show (18)")
		check(Tasks.is_daily(PairReview.ID) and not Tasks.is_daily("spatial_span") and not Tasks.is_session_only(PairReview.ID), "lists: Pair Review is the daily game")
		check(SkillView.game_of("1.1.2.2") == spec and Tasks.skill_name("1.1.2.2") == "Long-term Memory" and str(Tasks.skill_text("1.1.2.2").get("one_line", "")) == "Keeping what you learned for days and weeks", "skill: Long-term Memory is Pair Review's")
		check(SkillView.harder_lines(spec, {"new_pairs": 3}).size() == 1 and str(SkillView.harder_lines(spec, {"new_pairs": 3})[0]["title"]) == "More new pairs each day", "skill page: one plain line for how it gets harder")
		Profile.progression["level"] = 12
		check(not Profile.unlocked_game_ids().has(PairReview.ID) and not PairReview.in_session(), "unlock: not open at Level 12")
		Profile.progression["level"] = 13
		check(Profile.unlocked_game_ids().has(PairReview.ID) and not Profile.unlocked_ids().has(PairReview.ID), "unlock: open at Level 13; unlocked_ids() stays the games with assessments")

	func _test_next_count() -> void:
		var nc := func(n: int, asked: int, right: int) -> int: return PairReview.next_count(spec, n, asked, right)
		check(nc.call(2, 0, 0) == 2 and nc.call(4, 0, 0) == 4, "next time: nothing asked (a day that only teaches), the same")
		check(nc.call(2, 2, 2) == 3 and nc.call(4, 6, 6) == 5 and nc.call(5, 6, 6) == 5, "next time: all right, one more new pair, up to 5")
		check(nc.call(3, 4, 3) == 3 and nc.call(2, 1, 0) == 2, "next time: one wrong, the same")
		check(nc.call(4, 6, 4) == 3 and nc.call(3, 3, 0) == 2 and nc.call(2, 5, 1) == 2, "next time: two or more wrong, one fewer, down to 2")

	# ---- the days ----

	func _play(d: int, wrong: Array = []) -> PairReview:
		## A play on day d: each pair due answered right, but those in wrong; then saved.
		PairReview.day_override = d
		var p := PairReview.begin()
		var answers: Array = []
		for i in p.due:
			var w := PairReview.word(i)
			if wrong.has(i):
				w = str((p.options[i] as Array).filter(func(x): return x != PairReview.word(i))[0])
			answers.append({"pair": i, "picked": w, "rt_ms": 1500 + 100 * answers.size()})
		p.active_ms = 20000
		p.save("test-session", p.rows_for(answers))
		return p

	func _test_days() -> void:
		check(not PairReview.started() and PairReview.playable(D) and PairReview.in_session() and PairReview.today_line(D) == "2 new pairs to learn", "day 1: not started, to play, '2 new pairs to learn'")
		var runs0 := Store.read_all("task_runs").size()
		var p := _play(D)
		var s := p.result
		check(p.first_day and p.due.is_empty() and p.teach == [0, 1] and int(s["answered"]) == 0 and int(s["next_new"]) == 2, "day 1: only teaches, the first 2 pairs in list order; still 2 new pairs next time")
		check(Store.read_all("task_runs").size() == runs0, "day 1: no game row (nothing asked)")
		check(PairReview.started() and PairReview.taught() == 2 and PairReview.done_today(D) and not PairReview.playable(D) and not PairReview.in_session() and PairReview.today_line(D) == "Done for today · back tomorrow", "day 1: once a day: done, back tomorrow")
		check(PairReview.today_line(D + 1) == "2 pairs due" and PairReview.playable(D + 1), "day 2: '2 pairs due'")

		# day 2: pair 0 right, pair 1 wrong
		var trials0 := Store.read_all("trials").size()
		PairReview.day_override = D + 1
		var pre := PairReview.begin()
		var opts_ok := true
		for i in pre.due:
			var o: Array = pre.options[i]
			var u := {}
			for w in o:
				u[w] = true
			if o.size() != 4 or u.size() != 4 or not o.has(PairReview.word(i)) or o.has(PairReview.word(2)) or o.has(PairReview.word(3)):
				opts_ok = false
		check(pre.due == [0, 1] and pre.teach == [2, 3] and opts_ok, "day 2: asks pairs 0 and 1, then teaches 2 and 3; 4 words each, the right one among them, none of today's new words")
		p = _play(D + 1, [1])
		s = p.result
		var ps := PairReview.pairs()
		check(int(s["right"]) == 1 and int(s["next_new"]) == 2 and (s["asked"] as Array).map(func(a): return [int(a["pair"]), bool(a["right"]), int(a["in_days"])]) == [[0, true, 3], [1, false, 1]], "day 2: 1 of 2 right; pair 0 back in 3 days, pair 1 tomorrow; one wrong: still 2 new pairs")
		check(int(ps["0"]["step"]) == 1 and int(ps["0"]["due"]) == D + 4 and int(ps["1"]["step"]) == 0 and int(ps["1"]["due"]) == D + 2 and int(ps["2"]["due"]) == D + 2, "day 2: saved: the right one a step on, the wrong one starts over, the new ones tomorrow")
		var runs := Store.read_all("task_runs")
		var last: Dictionary = runs[runs.size() - 1]
		var rows := Store.read_all("trials").slice(trials0)
		check(runs.size() == runs0 + 1 and str(last["task_id"]) == PairReview.ID and str(last["slot"]) == PairReview.SLOT and last["kept"] and rows.size() == 2, "day 2: one game row and its 2 answers")
		check(rows.all(func(r): return int(r["options_n"]) == 4 and str(r["mode"]) == "training" and r.has("pair") and r.has("step")) and str(rows[1]["error_type"]) == "wrong_choice" and str(rows[1]["feedback_kind"]) == "correct_answer", "day 2: its rows are a game's, with 4 words for the luck, the pair and its step")
		check(int(last["play_score"]) == PlayScore.of_rows(spec, rows) and int(s["play_score"]) == int(last["play_score"]), "day 2: the score is PlayScore's (%d)" % int(s["play_score"]))
		check(int(s["rt_median_ms"]) == 1500 and is_equal_approx(float(s["active_s"]), 20.0), "day 2: the time of the right answer, its own active time")

		# day 3: pairs 1, 2, 3 all right: one more new pair next time
		p = _play(D + 2)
		check(p.due == [1, 2, 3] and p.teach == [4, 5] and int(p.result["next_new"]) == 3 and PairReview.count_now(spec) == 3, "day 3: all 3 right: 3 new pairs next time")
		p = _play(D + 3)
		check(p.due == [4, 5] and p.teach == [6, 7, 8] and int(p.result["next_new"]) == 4, "day 4: 3 new pairs taught; all right: 4 next time")

		# day 11, a week away: every pair left waiting is asked, the longest waiting first
		PairReview.day_override = D + 10
		check(PairReview.today_line(D + 10) == "9 pairs due", "day 11: '9 pairs due' (%s)" % PairReview.today_line(D + 10))
		p = _play(D + 10, [4, 5])
		ps = PairReview.pairs()
		check(p.due == [0, 6, 7, 8, 1, 2, 3, 4, 5], "day 11: all 9 waiting pairs asked, the longest waiting first %s" % [p.due])
		check(int(ps["0"]["step"]) == 2 and int(ps["0"]["due"]) == D + 17 and int(ps["4"]["step"]) == 0 and int(ps["4"]["due"]) == D + 11, "day 11: pair 0 next in 7 days; pair 4 missed after a right: starts over tomorrow")
		check(int(p.result["next_new"]) == 3 and p.teach.size() == 4, "day 11: 2 wrong: one fewer new pair next time (3)")

		# day 18: pair 0 right a third time: kept, and it leaves the game
		p = _play(D + 17)
		ps = PairReview.pairs()
		var a0: Array = (p.result["asked"] as Array).filter(func(a): return int(a["pair"]) == 0)
		check(ps["0"].has("kept") and a0.size() == 1 and int(a0[0]["in_days"]) == -1 and int(p.result["kept_today"]) >= 1 and int(PairReview.counts()["kept"]) >= 1, "day 18: right 3 times: pair 0 is kept")
		check(not PairReview.due_on(D + 200).has(0) and PairReview.next_due(D + 17) > D + 17, "kept: never asked again")
		var c := PairReview.counts()
		check(int(c["kept"]) + int(c["learning"]) == PairReview.taught() and int(c["left"]) == 60 - PairReview.taught(), "counts: kept and learning are the pairs taught; the rest are left (%s)" % [c])

		# what the Games list says when nothing is due today
		var row: Dictionary = Profile.difficulty_state[PairReview.ID]
		var keep: Dictionary = (row["pairs"] as Dictionary).duplicate(true)
		var keep_next := int(row["next"])
		row["next"] = 60
		row["pairs"] = {"0": {"step": 1, "due": D + 50, "seen": D + 47}}
		check(PairReview.today_line(D + 48) == "Next pairs in 2 days" and not PairReview.playable(D + 48) and PairReview.today_line(D + 49) == "Next pairs tomorrow", "nothing due, none left to learn: 'Next pairs in 2 days', nothing to play")
		var all_kept := {}
		for i in 60:
			all_kept[str(i)] = {"kept": D}
		row["pairs"] = all_kept
		check(PairReview.today_line(D + 48) == "All 60 pairs kept" and not PairReview.playable(D + 48), "all kept: 'All 60 pairs kept'")
		row["pairs"] = keep
		row["next"] = keep_next

	# ---- the screens ----

	func _texts(n: Node) -> Array:
		return n.find_children("*", "Label", true, false).filter(func(l): return (l as Label).is_visible_in_tree()).map(func(l): return (l as Label).text)

	func _test_panel() -> void:
		_fresh("panel")
		HowToCards.auto = true
		PairReview.day_override = D
		var host := Control.new()   # like the session's play area
		host.size = Vector2(450, 800)
		get_tree().root.add_child(host)
		var panel := PairReviewPanel.new()
		host.add_child(panel)
		await get_tree().process_frame
		var p := PairReview.begin()
		var got := {"v": "unset"}
		var rules := func(): got["v"] = await panel.show_rules(p)
		rules.call()
		await get_tree().process_frame
		check(panel.state == "cards" and panel.howto != null and panel.howto._skip == null, "first time: the How to play cards first, without Skip")
		panel.howto.finished.emit()
		await get_tree().process_frame
		var t := _texts(panel)
		check(panel.state == "rules" and Profile.howto_seen(PairReview.ID) and t.has("Long-term Memory") and t.has("Pair Review") and t.has("Pick the word that goes with each symbol.") and t.has("Today: 2 new pairs. Nothing to remember yet."), "rules page: its skill, name, rules and today's line %s" % [t])
		check(panel.main_button.text == "Start" and panel.howto_button.visible, "rules page: How to play and Start")
		panel.howto_button.pressed.emit()
		await get_tree().process_frame
		check(panel.howto != null and panel.howto._skip != null, "rules page: How to play opens the cards again, with Skip")
		panel.howto.finished.emit()
		await get_tree().process_frame
		check(panel.howto == null and panel.state == "rules", "rules page: back after the cards")
		panel.main_button.pressed.emit()
		await get_tree().process_frame
		check(got["v"] == true and not panel.howto_button.visible, "rules page: Start goes on")

		var teach := func(): got["v"] = await panel.show_teach(p)
		teach.call()
		await get_tree().process_frame
		t = _texts(panel)
		check(t.has("New pair 1 of 2") and t.has("Remember this pair") and t.has(PairReview.symbol(0)) and t.has("goes with") and t.has(PairReview.word(0)) and t.has("Picture the two together. We'll ask you tomorrow.") and panel.main_button.text == "Got it" and panel.hud_text == "Pair Review · New 1 of 2", "new pair: %s" % [t])
		panel.main_button.pressed.emit()
		await get_tree().process_frame
		check(panel.pair == 1 and panel.hud_text == "Pair Review · New 2 of 2", "new pair: Got it shows the next")
		panel.main_button.pressed.emit()
		await get_tree().process_frame
		check(got["v"] == true, "new pairs: Got it on the last goes on")
		var s := p.save("test-session", [])
		var end := func(): got["v"] = await panel.show_end(p, s, 0, "Done")
		end.call()
		await get_tree().process_frame
		t = _texts(panel)
		check(t.has("Day 1 done") and t.has("2 new pairs") and t.has(PairReview.word(1)) and t.has("tomorrow") and t.has("Come back tomorrow and pick their words.") and panel.main_button.text == "Done", "day 1 end page: %s" % [t])
		panel.main_button.pressed.emit()
		await get_tree().process_frame
		check(got["v"] == true, "day 1 end page: Done goes on")
		panel.queue_free()

		# the next day: 2 pairs asked, one right and one wrong
		PairReview.day_override = D + 1
		p = PairReview.begin()
		panel = PairReviewPanel.new()
		host.add_child(panel)
		await get_tree().process_frame
		rules = func(): got["v"] = await panel.show_rules(p)   # a lambda keeps the panel it was made with
		rules.call()
		await get_tree().process_frame
		check(panel.state == "rules" and _texts(panel).has("Today: 2 pairs to remember, then 2 new pairs."), "rules page, day 2: no cards again; 'Today: 2 pairs to remember, then 2 new pairs.'")
		panel.main_button.pressed.emit()
		await get_tree().process_frame
		var asks := func(): got["v"] = await panel.show_asks(p)
		asks.call()
		await get_tree().process_frame
		await get_tree().process_frame
		t = _texts(panel)
		var bs: Array = panel.option_buttons.values()
		var ys := {}
		for b in bs:
			ys[int((b as Button).global_position.y)] = true
		check(panel.pair == 0 and t.has("Today's pairs") and t.has(PairReview.symbol(0)) and t.has("Which word goes with this symbol?") and t.has("No timer. Take your time.") and panel.hud_text == "Pair Review · 1 of 2", "ask: the symbol, the question, no timer %s" % [t])
		check(bs.size() == 4 and ys.size() == 2 and bs.all(func(b): return (b as Button).size.x > 150.0 and (b as Button).size.y >= 60.0), "ask: 4 words, 2 to a row, each big enough to tap (%s)" % [(bs[0] as Button).size if not bs.is_empty() else Vector2.ZERO])
		(panel.option_buttons[PairReview.word(0)] as Button).pressed.emit()
		await get_tree().process_frame
		check(_texts(panel).has("Right · back in 3 days"), "ask: right: 'Right · back in 3 days'")
		await get_tree().create_timer(PairReviewPanel.NEXT_DELAY_S + 0.3).timeout
		check(panel.pair == 1 and panel.state == "ask" and panel.hud_text == "Pair Review · 2 of 2", "ask: the next symbol comes by itself")
		var wrong := str(panel.option_buttons.keys().filter(func(w): return w != PairReview.word(1))[0])
		(panel.option_buttons[wrong] as Button).pressed.emit()
		(panel.option_buttons[PairReview.word(1)] as Button).pressed.emit()   # a second tap does nothing
		await get_tree().process_frame
		t = _texts(panel)
		check(panel.state == "wrong" and t.has("%s goes with %s" % [PairReview.symbol(1), PairReview.word(1)]) and t.has("It comes back tomorrow and starts over.") and panel.main_button.text == "Next", "ask: wrong: the pair again, it starts over tomorrow, Next")
		panel.main_button.pressed.emit()
		await get_tree().process_frame
		var answers: Variant = got["v"]
		check(answers is Array and (answers as Array).map(func(a): return [int(a["pair"]), str(a["picked"])]) == [[0, PairReview.word(0)], [1, wrong]], "ask: gives the answers in order (%s)" % [answers])
		var cancelled := func(): got["v"] = await panel.show_teach(p)
		cancelled.call()
		await get_tree().process_frame
		panel.cancel()
		await get_tree().process_frame
		check(got["v"] == null, "cancel: the step waiting gives null (the session ended)")
		panel.queue_free()

		panel = PairReviewPanel.new()
		host.add_child(panel)
		await get_tree().process_frame
		s = p.save("test-session", p.rows_for(answers if answers is Array else []))
		end = func(): got["v"] = await panel.show_end(p, s, 30, "Next game")
		end.call()
		await get_tree().process_frame
		t = _texts(panel)
		check(t.has("Done for today") and t.has("1 of 2 remembered") and t.has("+30") and t.has("kept today") and t.has("Today's pairs") and t.has("next time") and t.has("in 3 days") and t.has("tomorrow"), "end page: remembered, kept, new pairs, points, and when each comes back %s" % [t])
		check(t.has("New today: %s %s, %s %s. First asked tomorrow." % [PairReview.symbol(2), PairReview.word(2), PairReview.symbol(3), PairReview.word(3)]) and t.has("Pairs kept: 0 · still learning: 4") and panel.main_button.text == "Next game", "end page: today's new pairs and the pairs kept")
		panel.finish()
		await get_tree().process_frame
		check(got["v"] == true, "end page: the session's X or back goes on (finish)")
		host.queue_free()
		HowToCards.auto = false

	# ---- in the session ----

	func _drive(max_s: float, wrong: Array = [], end_in: String = "") -> Dictionary:
		## Presses through Pair Review's screens in the session until the page changes
		## away from it. wrong: pairs to answer wrong. end_in: the phase in which to press
		## the session's X instead.
		var seen := {"hud": [], "end": [], "in": false, "button": ""}
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < max_s * 1000.0:
			await get_tree().process_frame
			var cs := get_tree().current_scene
			if cs == null or cs.name != "Session":
				if seen["in"] and cs != null:
					seen["page"] = cs.scene_file_path
					return seen
				continue
			seen["in"] = true
			var hud := str(cs.title_label.text)
			if not (seen["hud"] as Array).has(hud):
				(seen["hud"] as Array).append(hud)
			if is_instance_valid(cs.recall_panel) and cs.recall_phase == "words" and cs.recall_panel.main_button.visible:
				cs.recall_panel.main_button.pressed.emit()   # Word Recall's words: Got them
				continue
			var p = cs.review_panel
			if not is_instance_valid(p):
				continue
			if end_in != "" and cs.review_phase == end_in and p.state == "ask":
				seen["sheet_text"] = ""
				cs.go_back()   # "End session?"
				seen["sheet_text"] = cs.sheet_text.text
				cs._end_from_sheet()
				end_in = ""
				continue
			match str(p.state):
				"rules", "teach", "wrong":
					if p.main_button.visible:
						p.main_button.pressed.emit()
				"ask":
					var w := PairReview.word(p.pair)
					if wrong.has(p.pair):
						w = str(p.option_buttons.keys().filter(func(x): return x != PairReview.word(p.pair))[0])
					(p.option_buttons[w] as Button).pressed.emit()
				"end":
					seen["end"] = _texts(p)
					seen["button"] = p.main_button.text
					p.main_button.pressed.emit()
		seen["timeout"] = true
		return seen

	func _test_sessions() -> void:
		_fresh("session")
		HowToCards.auto = false   # the panel part checked the cards
		PairReview.day_override = D
		var runs0 := Store.read_all("task_runs").size()
		var sess0 := Store.read_all("sessions").size()

		# from Games, day 1: it only teaches, then back to Games
		Profile.pending_session = {"mode": "free_play", "task_id": PairReview.ID}
		UI.go_to("res://ui/session.tscn")
		var seen := await _drive(20.0)
		check(not seen.has("timeout") and str(seen.get("page", "")) == "res://ui/games.tscn", "from Games, day 1: back to Games after it (%s)" % [seen.get("page", "timeout")])
		check((seen["end"] as Array).has("Day 1 done") and str(seen["button"]) == "Done" and (seen["hud"] as Array).has("Pair Review · New 2 of 2"), "from Games, day 1: two new pairs, then 'Day 1 done' and Done %s" % [seen["hud"]])
		check(PairReview.taught() == 2 and PairReview.done_today() and Store.read_all("task_runs").size() == runs0 and Store.read_all("sessions").size() == sess0, "from Games, day 1: saved, no game or session row")
		await get_tree().process_frame
		var games := get_tree().current_scene
		var gt := _texts(games) if games else []
		check(gt.has("Done for today · back tomorrow") and gt.has("Done"), "Games: 'Done for today · back tomorrow' and Done in place of Play")

		# from Games, day 2: pair 1 wrong; the summary lists it
		PairReview.day_override = D + 1
		Profile.pending_session = {"mode": "free_play", "task_id": PairReview.ID}
		UI.go_to("res://ui/session.tscn")
		seen = await _drive(30.0, [1])
		check(not seen.has("timeout") and str(seen.get("page", "")) == "res://ui/summary.tscn" and str(seen["button"]) == "See summary", "from Games, day 2: See summary, then the summary (%s)" % [seen.get("page", "timeout")])
		check((seen["end"] as Array).has("1 of 2 remembered") and (seen["hud"] as Array).has("Pair Review · 2 of 2"), "from Games, day 2: 1 of 2 remembered")
		var sm: Dictionary = Profile.last_session_summary
		var runs := Store.read_all("task_runs").slice(runs0)
		var ses := Store.read_all("sessions").slice(sess0)
		check(sm.has("review") and int(sm["review"]["answered"]) == 2 and int(sm["review"]["right"]) == 1 and int(sm["trials"]) == 2 and int(sm["points"]) > 0, "from Games, day 2: the summary has Pair Review, 2 answers, points")
		check(runs.size() == 1 and str(runs[0]["task_id"]) == PairReview.ID and ses.size() == 1 and str(ses[0]["kind"]) == "free_play", "from Games, day 2: one game row and one session row")
		await get_tree().process_frame
		var st := _texts(get_tree().current_scene)
		check(st.has("Pair Review") and st.has("Games played"), "summary: Pair Review among the games played")

		# an Auto Start session on day 3: Word Recall's words, then Pair Review; ended there
		PairReview.day_override = D + 2
		check(PairReview.in_session() and Profile.games_mode() == "auto", "day 3: 3 pairs due, so Auto's session plays it")
		var wr0 := Store.read_all("task_runs").size()
		Profile.pending_session = {"duration_s": 300, "alertness": 2, "mood": 2}
		UI.go_to("res://ui/session.tscn")
		seen = await _drive(30.0, [], "asks")
		var hud: Array = seen["hud"]
		check(hud.has("Before your games") and hud.has("Pair Review") and hud.has("Pair Review · 1 of 3") and hud.find("Before your games") < hud.find("Pair Review"), "Auto session: Word Recall's words, then Pair Review %s" % [hud])
		check(str(seen.get("sheet_text", "")) == "Today's pairs won't count. You can do them again later.", "Auto session: End session? says today's pairs won't count")
		check(str(seen.get("page", "")) == "res://ui/main.tscn" and Store.read_all("task_runs").size() == wr0 and PairReview.playable() and not PairReview.done_today(), "Auto session ended in Pair Review: Home, nothing saved, still to play today")
