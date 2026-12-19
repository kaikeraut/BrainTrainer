extends Node
## v2 item 2 (17 Dec): Word Recall's rules, apart from the session (session_flow_test plays
## it in Start sessions). Its words, the pick screen's words, next time's count, its rows and
## score, where it shows and where it doesn't, and its screens' words.
## Run: godot --headless --path . res://tests/word_recall_test.tscn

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
	Store.set_base_dir("user://test_word_recall_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	_test_words()
	_test_pick()
	_test_next_count()
	_test_save()
	_test_lists()
	await _test_panel()
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_words() -> void:
	var seen := {}
	var dupes: Array = []
	for w in WordRecall.WORDS:
		if seen.has(w):
			dupes.append(w)
		seen[w] = true
	check(dupes.is_empty() and WordRecall.WORDS.size() >= 7 * 3 * 2, "words: %d words, none twice %s" % [WordRecall.WORDS.size(), dupes])
	var pa: Array = load("res://engine/generators/pair_association.gd").WORDS
	var both: Array = WordRecall.WORDS.filter(func(w): return pa.has(w))
	check(both.is_empty(), "words: none of Pair Association's words %s" % [both])
	check(WordRecall.WORDS.all(func(w): return str(w) == str(w).to_lower() and not str(w).contains(" ")), "words: one lower-case word each")


func _test_pick() -> void:
	var rng := RandomNumberGenerator.new()
	var ok := true
	for n in range(3, 8):
		for k in 20:
			rng.seed = n * 100 + k
			var p := WordRecall.pick(n, 3, rng)
			var t: Array = p["targets"]
			var c: Array = p["choices"]
			var u := {}
			for w in c:
				u[w] = true
			if t.size() != n or c.size() != n * 3 or u.size() != c.size() or not t.all(func(w): return c.has(w)):
				ok = false
	check(ok, "pick: 3 to 7 words, 3 times as many to pick from, none twice, the words among them")
	rng.seed = 7
	var a := WordRecall.pick(7, 3, rng)
	rng.seed = 7
	var b := WordRecall.pick(7, 3, rng)
	check(a == b, "pick: the same seed gives the same words")
	var last: Array = a["choices"]
	var fresh := true
	for k in 20:
		rng.seed = 500 + k
		var p := WordRecall.pick(7, 3, rng, last)
		if (p["choices"] as Array).any(func(w): return last.has(w)):
			fresh = false
	check(fresh, "pick: last time's words are left out")
	var most: Array = WordRecall.WORDS.slice(0, WordRecall.WORDS.size() - 10)
	rng.seed = 9
	var p2 := WordRecall.pick(7, 3, rng, most)
	check((p2["choices"] as Array).size() == 21, "pick: with too few words left, any word can come back")


func _test_next_count() -> void:
	var s := Tasks.get_spec(WordRecall.ID)
	check(s != null and WordRecall.per_word(s) == 3, "spec: loaded, 3 words to pick from for each")
	if s == null:
		return
	check(WordRecall.next_count(s, 3, 3) == 4 and WordRecall.next_count(s, 6, 6) == 7 and WordRecall.next_count(s, 7, 7) == 7, "next time: all right, one more word, up to 7")
	check(WordRecall.next_count(s, 5, 4) == 5 and WordRecall.next_count(s, 3, 2) == 3, "next time: one wrong, the same")
	check(WordRecall.next_count(s, 5, 3) == 4 and WordRecall.next_count(s, 5, 0) == 4 and WordRecall.next_count(s, 3, 0) == 3, "next time: two or more wrong, one fewer, down to 3")
	check(WordRecall.count_now(s) == 3, "a new player starts with 3 words")


func _test_save() -> void:
	var w := WordRecall.begin()
	check(w != null and w.targets.size() == 3 and w.choices.size() == 9, "begin: 3 words, 9 to pick from")
	if w == null:
		return
	var wrong: Array = w.choices.filter(func(x): return not w.targets.has(x))
	var picks: Array = [w.targets[0], w.targets[1], wrong[0]]
	var rows := w.rows_for(picks, {w.targets[0]: 2100, w.targets[1]: 3400, wrong[0]: 5000})
	check(rows.size() == 3 and rows[0]["correct"] and rows[1]["correct"] and not rows[2]["correct"] and str(rows[2]["error_type"]) == "wrong_choice", "rows: one per pick, right when it was shown")
	check(rows.all(func(r): return int(r["options_n"]) == 3 and str(r["task_run_id"]) == w.run_id and str(r["mode"]) == "training"), "rows: like a game's, with 3 choices for the luck")
	var runs_before := Store.read_all("task_runs").size()
	var s := w.save("test-session", rows)
	var runs := Store.read_all("task_runs").slice(runs_before)
	check(runs.size() == 1 and str(runs[0]["task_id"]) == WordRecall.ID and str(runs[0]["slot"]) == WordRecall.SLOT and runs[0]["kept"], "save: one kept run")
	check(int(s["right"]) == 2 and int(s["next_words"]) == 3 and int(s["play_score"]) == int(runs[0]["play_score"]) and int(s["play_score"]) == 0, "save: 2 of 3 right, still 3 words, score 0 at the easiest (%d)" % int(s["play_score"]))
	check(int(s["play_score"]) == PlayScore.of_rows(w.spec, rows), "save: the score is PlayScore's")
	check(int(s["rt_median_ms"]) == 2750, "save: the median time of the right picks (%d ms)" % int(s["rt_median_ms"]))
	check(Profile.run_count(WordRecall.ID) == 1 and int(Profile.difficulty_state[WordRecall.ID]["state"]["words"]) == 3, "save: the play counted, 3 words next time")
	check((Profile.difficulty_state[WordRecall.ID]["last_words"] as Array) == w.choices, "save: its 9 words left out next time")
	var all_right := WordRecall.begin()
	var s2 := all_right.save("test-session", all_right.rows_for(all_right.targets))
	check(int(s2["next_words"]) == 4 and WordRecall.count_now(all_right.spec) == 4 and int(s2["play_score"]) > 0, "save: all right, 4 words next time, score %d" % int(s2["play_score"]))
	check(not (all_right.choices as Array).any(func(x): return w.choices.has(x)), "begin: new words, none from last time")
	var none_right := WordRecall.begin()
	var nw: Array = none_right.choices.filter(func(x): return not none_right.targets.has(x)).slice(0, 4)
	var s3 := none_right.save("test-session", none_right.rows_for(nw))
	check(none_right.count == 4 and int(s3["right"]) == 0 and int(s3["play_score"]) == 0 and int(s3["next_words"]) == 3, "save: none of 4 right, score 0, 3 words next time")


func _test_lists() -> void:
	var ids: Array = Tasks.all().map(func(s): return s.id)
	var sids: Array = Tasks.scored().map(func(s): return s.id)
	check(ids.size() == 15 and not ids.has(WordRecall.ID), "lists: 15 games to play (Listening added, v2 item 4), Word Recall not among them")
	check(sids.size() == 17 and sids.has(WordRecall.ID) and Tasks.is_session_only(WordRecall.ID) and not Tasks.is_session_only("spatial_span"), "lists: 17 games with a score, Word Recall among them (and Pair Review and Listening, v2 items 3 and 4)")
	var s := Tasks.get_spec(WordRecall.ID)
	check(SkillView.game_of("1.1.1.3.1") == s and str(Tasks.skill_text("1.1.1.3.1").get("name", "")) == "Episodic Memory", "skill: Episodic Memory is Word Recall's")
	check(not s.data.has("assessment"), "spec: no assessment of its own")


func _test_panel() -> void:
	var host := Control.new()   # like the session's play area: a plain Control with a size
	host.size = Vector2(450, 700)
	add_child(host)
	var p := WordRecallPanel.new()
	host.add_child(p)
	await get_tree().process_frame
	var targets: Array = ["kite", "train", "carrot"]
	var choices: Array = ["cup", "kite", "lion", "train", "rain", "carrot", "bell", "map", "ice"]
	var got := {"v": "unset"}
	var shown := func(): got["v"] = await p.show_words(targets, 3)
	shown.call()
	await get_tree().process_frame
	check(p._title.text == "Remember these 3 words" and p._sub.text == "After your games, you'll pick them out of 9." and p.main_button.text == "Got them", "words screen: %s / %s" % [p._title.text, p._sub.text])
	await get_tree().process_frame
	var cards: Array = p._body.get_children()
	check(p.size == host.size and p._body.size.y > 100.0, "words screen: fills the play area (%s of %s), the words below the title" % [p.size, host.size])
	check(cards.size() == 3 and cards.all(func(c): return (c as Control).size.x > 300.0 and (c as Control).size.y > 40.0), "words screen: one wide card per word (%s)" % [cards.map(func(c): return (c as Control).size)])
	check(p.main_button.size.x > 300.0 and p.main_button.global_position.y > (cards[2] as Control).global_position.y if cards.size() == 3 else false, "words screen: Got them is wide, below the words")
	p.main_button.pressed.emit()
	await get_tree().process_frame
	check(got["v"] == true, "words screen: Got them goes on")
	var pick := func(): got["v"] = await p.show_pick(targets, choices)
	pick.call()
	await get_tree().process_frame
	check(p._title.text == "Which words did you see at the start?" and p._sub.text == "Pick 3. Tap a word again to take it back." and p.main_button.disabled, "pick screen: its words, Done waits for 3")
	await get_tree().process_frame
	var cs: Array = choices.map(func(w): return p.chips[w] as Button)
	var rows := {}
	for b in cs:
		rows[int(b.global_position.y)] = true
	check(cs.all(func(b): return b.size.x > 100.0 and b.size.y >= 40.0) and rows.size() == 3, "pick screen: 9 word buttons, 3 to a row, each big enough to tap (%s)" % [(cs[0] as Button).size])
	p.chips["kite"].pressed.emit()
	p.chips["lion"].pressed.emit()
	p.chips["lion"].pressed.emit()   # taken back
	p.chips["train"].pressed.emit()
	p.chips["rain"].pressed.emit()
	p.chips["cup"].pressed.emit()    # a 4th: not taken
	check(p.picked == ["kite", "train", "rain"] and not p.main_button.disabled, "pick screen: a second tap takes a word back, no more than 3")
	p.main_button.pressed.emit()
	await get_tree().process_frame
	check(got["v"] == ["kite", "train", "rain"], "pick screen: Done gives the picks")
	var res := func(): got["v"] = await p.show_result(3)
	res.call()
	await get_tree().process_frame
	check(p._title.text == "2 of 3 right" and p._sub.text == "The words were kite, train and carrot." and p.main_button.text == "See your scores", "result: %s / %s" % [p._title.text, p._sub.text])
	p.main_button.pressed.emit()
	await get_tree().process_frame
	check(got["v"] == true, "result: See your scores goes on")
	p.queue_free()
