extends Node

var errors := 0

func check(ok: bool, description: String) -> void:
	if not ok:
		errors += 1
		printerr("FAIL: ", description)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Store.set_base_dir("user://test_trio_" + Store.uuid())
	HowToCards.auto = false
	BackNav.pause_on_leave = false
	get_tree().root.theme = UIStyle.theme()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2468
	for id in ["group_it", "number_patterns", "number_estimation", "vocabulary", "analogical_reasoning", "deductive_reasoning", "quantitative_reasoning", "logical_reasoning", "tower_planning", "verbal_fluency"]:
		var spec := Tasks.get_spec(id)
		var generator = load("res://engine/generators/%s.gd" % spec.generator_type())
		var top := int(spec.dims().stage.max)
		var questions := {}
		for stage in range(1, top + 1):
			if spec.generator_type() == "word_choices":
				var count := 30 if id == "vocabulary" else 20
				var ctx := {}
				for i in count:
					if i == 7:
						ctx = JSON.parse_string(JSON.stringify(ctx))
					var q: Dictionary = generator.generate({"stage":stage}, spec.generator_params(), rng, ctx)
					var key: String = str(q.get("example", q.label)) + q.prompt
					check(not questions.has(key) and not q.rule.is_empty(), "unique question with explanation " + key)
					questions[key] = true
					check(q.options.size() == 4 and q.options.has(q.expected) and q.options.all(func(x): return q.options.count(x) == 1 and x != ""), "four distinct word choices")
					check(q.timeout_ms == spec.data.input.timeout_ms, "matches answer clock")
				check(ctx.decks[str(stage)].is_empty(), "stage deck exhausted")
				continue
			for run_index in 12:
				var ctx := {}
				var d := {"stage":stage}
				var item: Dictionary = generator.generate(d, {}, rng, ctx)
				if id == "verbal_fluency":
					check(item.accepted.size() == 12 and item.accepted.has(item.expected), "fluency vocabulary")
					check(item.timeout_ms == [20000, 15000, 10000][stage - 1], "fluency clock progression")
				elif id == "tower_planning":
					check(item.accepted.size() > 0 and item.accepted.all(func(x): return item.options.has(x)), "optimal legal tower moves")
					check(item.options.size() >= 2 and item.rule != "", "tower alternatives and explanation")
				elif id == "logical_reasoning":
					check(item.options.size() == stage + 2 and item.options.count(item.expected) == 1, "unique ordering answer")
					check(item.rule != "" and item.timeout_ms == 20000, "ordering explanation")
				elif id == "quantitative_reasoning":
					check(item.options.size() == 4 and item.options.count(item.expected) == 1, "one quantitative answer")
					check(item.options.all(func(x): return item.options.count(x) == 1 and x >= 0), "distinct nonnegative answers")
					check(item.rule != "" and item.timeout_ms == 20000, "worked explanation")
				elif id == "deductive_reasoning":
					check(item.options.size() == 3 and item.options.has(item.expected), "three valid logical conclusions")
					check(item.rule != "" and item.timeout_ms == 20000, "explanation and answer clock")
					check(item.prompt.contains("Claim:"), "explicit claim")
				elif id == "group_it":
					var seen := []
					for i in stage + 2:
						check(item.kind == "sort" and item.options.has(item.expected) and not seen.has(item.prompt), "sort word and category")
						seen.append(item.prompt)
						item = generator.generate(d, {}, rng, ctx)
					check(item.kind == "recall" and item.expected == seen and item.options.size() == [6,8,9,12,16,16,20,24][stage-1], "recall set")
					check(seen.all(func(w): return item.options.count(w) == 1), "each word appears once")
				else:
					check(item.options.size() == 4 and item.options.count(item.expected) == 1 and item.options.all(func(x): return item.options.count(x) == 1 and x >= 0 and x <= 10000), "four unique valid options")
					if id == "number_estimation":
						check(item.dots.size() == item.expected, "correct dot count")
						for i in item.dots.size():
							for j in i:
								check(item.dots[i].distance_to(item.dots[j]) >= 29.99, "separated dots")
					else:
						check(item.prompt.count("?") == 1 and (stage >= 4 or item.prompt.ends_with("?")), "gap position")
		await play(id, top, false)
		await play(id, 1, true)
		print("Checked ", id, " through stage ", top)
	print("ALL PASSED" if errors == 0 else "%d FAILURES" % errors)
	get_tree().quit(int(errors > 0))


func capture(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/%s.png" % name)


func play(id: String, stage: int, training: bool) -> void:
	Profile.reset_for_test()
	Profile.progression.level = 20
	Profile.set_game_picks([id])
	for spec in Tasks.all():
		Profile.assessment_meta[spec.id] = {"count":1, "ts":Store.now(), "sessions_count":Profile.sessions_count}
	Profile.store_difficulty(Tasks.get_spec(id), {"stage":stage}, {})
	Profile.pending_session = {"mode":"training" if training else "free_play", "task_id":id, "duration_s":60, "alertness":2, "mood":2}
	var session = load("res://ui/session.tscn").instantiate()
	add_child(session)
	session.theme = UIStyle.theme()
	session.set_process(false)
	for frame in 40:
		await get_tree().process_frame
		if session.current != null:
			break
		if session.recall_phase == "words" and session.recall_panel != null:
			session.recall_panel.main_button.pressed.emit()
	if session.current == null or session.current.spec.id != id:
		check(false, "launch " + id)
		session.queue_free()
		return
	var p = session.current_pres
	p.overlay_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(session.time_left_s == 60 and session.clock_started and session.time_pill.visible, "game clock")
	session.current.hold()
	check(not p.panel.visible, "pause hides questions")
	session.current.release()
	var turns := stage + 3 if id == "group_it" else 3
	for i in turns:
		var item: Dictionary = p.trial
		if id == "group_it":
			check(session.current.engine.d.stage == stage, "group difficulty held until recall")
		if id == "number_estimation":
			check(p.dots.visible and not p.choices.visible and not p.is_accepting(), "dots only")
			if i == 0 and not training:
				await capture(id)
				var rng := RandomNumberGenerator.new()
				rng.seed = 4801
				var field = p.dots
				field.centers = preload("res://engine/generators/number_estimation.gd").scatter(150, rng)
				field.queue_redraw()
				await capture(id+"-150")
				field.centers = item.dots
			session._process(item.exposure_ms / 1000.0)
			check(not p.dots.visible and p.choices.visible and p.remaining == 10, "hide dots before answers")
		if not training and (item.kind == "recall" or i == 0):
			await capture(id+"-"+item.kind)
		var targets: Array = item.expected if item.expected is Array else [item.expected]
		for value in targets:
			var tile = p.choices.get_child(item.options.find(value))
			if id == "verbal_fluency":
				p.sim_respond([str(value).to_lower()])
			else:
				tile.pressed.emit()
		check(session.current.rows.size() == i+1 and session.current.rows.back().correct, "one correct question")
		session._process(0.9)
		await get_tree().process_frame
		await get_tree().process_frame
	if training:
		check(session.current.engine.d.stage == 2, "three correct advances")
	if not training:
		# Answer incorrectly, let a question expire, then miss once more.
		for miss in 3:
			var question: Dictionary = p.trial
			if id == "number_estimation":
				session._process(question.exposure_ms / 1000.0)
			if miss == 1:
				session._process(question.timeout_ms / 1000.0)
				check(session.current.rows.back().error_type == "omission", "question timeout recorded")
			else:
				var bad = "notaword" if id == "verbal_fluency" else question.options.filter(func(value): return value != question.expected and not question.get("accepted", []).has(value))[0]
				p.sim_respond([bad])
				check(session.current.rows.back().error_type == "wrong_choice", "wrong choice recorded")
				if id in ["number_patterns", "vocabulary", "analogical_reasoning", "deductive_reasoning"]:
					check(p.notice.text == question.rule and p.remaining == 3, "explain the miss")
					if miss == 0:
						await capture(id+"-feedback")
				if id == "number_estimation":
					check(p.notice.text.contains("Difference"), "show difference")
			turns += 1
			session._process(3.1)
			await get_tree().process_frame
			await get_tree().process_frame
		check(session.current.engine.d.stage == (stage if id == "group_it" else stage - 1), "three misses ease after completed sets")
	if training and id == "group_it":
		# The next set is stage 2 with four words.
		for i in 4:
			p.sim_respond([p.trial.expected])
			turns += 1
			session._process(0.9)
			await get_tree().process_frame
			await get_tree().process_frame
		var seen: Array = p.trial.expected
		p.sim_respond([seen[0], seen[0]])
		check(p.selections.size() == 1 and session.current.rows.size() == turns, "repeat tap ignored")
		p.sim_respond([p.trial.options.filter(func(w): return not seen.has(w))[0]])
		turns += 1
		check(not p.is_accepting() and session.current.rows.back().credit == 0 and session.current.rows.back().error_type == "wrong_choice", "first extra word ends recall without credit")
	session._process(session.time_left_s)
	check(session.time_up and p.overlay.visible and session.points > 0 and session.current.rows.size() == turns, "expiry, results and points")
	if id in ["vocabulary", "analogical_reasoning"]:
		check(Profile.question_decks.get(id, {}).has(str(stage)), "saved question deck")
	if not training:
		await capture(id+"-summary")
	# Finish the session, including the separate Word Recall step. Suppress only
	# the final scene change so the test can run the next session.
	if not training:
		UI._go_frame = Engine.get_process_frames() + 1
	p.overlay_button.pressed.emit()
	await get_tree().process_frame
	if training:
		var recall = session.recall_panel
		for word in recall.targets:
			recall.chips[word].pressed.emit()
		recall.main_button.pressed.emit()
		UI._go_frame = Engine.get_process_frames() + 1
		recall.main_button.pressed.emit()
		await get_tree().process_frame
	if id in ["vocabulary", "analogical_reasoning"]:
		var remaining: int = Profile.question_decks[id][str(stage)].size()
		Profile.load_state()
		check(Profile.question_decks[id][str(stage)].size() == remaining, "deck survives profile reload")
		var start := Profile.start_point(Tasks.get_spec(id), 2)
		check(start.state.stage == (2 if training else stage - 1), "earned stage survives reload")
	check(Profile.last_session_summary.get("session_id", "") == session.session_id, "overall summary saved")
	session.queue_free()
	await get_tree().process_frame
