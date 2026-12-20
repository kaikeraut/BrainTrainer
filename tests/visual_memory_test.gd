extends Node

var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	else:
		print("ok   ", message)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	Store.set_base_dir("user://test_visual_memory_" + Store.uuid())
	Profile.reset_for_test()
	HowToCards.auto = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 4801
	for stage in range(1, 10):
		var s := VisualMemoryShown.generate({"stage": stage}, {}, rng, {})
		check(Array(s.tiles).all(func(id): return s.tiles.count(id) == 1), "shown stage %d uses distinct artwork" % stage)
		check(s.shown.size() == [2,3,4,5,6,7,8,9,10][stage - 1] and s.tiles.size() == [4,9,9,9,16,16,16,24,24][stage - 1], "shown stage %d layout" % stage)
	await play("shown_picture", {"stage": 1}, true)
	await play("shown_picture", {"stage": 2}, false)
	for stage in range(1, 7):
		var sample := VisualMemoryMissing.generate({"stage": stage}, {}, rng, {})
		check(sample.shown.size() == stage + 1 and sample.tiles.size() == [4,9,12,15,18,24][stage - 1]
			and sample.shown.all(func(id): return sample.tiles.has(id))
			and sample.expected.size() == [1, 1, 2, 3, 4, 5][stage - 1]
			and sample.tiles.filter(func(id): return not sample.shown.has(id)).size() == sample.expected.size()
			and sample.expected.all(func(id): return sample.expected.count(id) == 1 and not sample.shown.has(id) and sample.tiles.count(id) == 1),
			"missing stage %d has the required distinct new pictures" % stage)
	await play("missing_picture", {"stage": 3}, true)
	await play("missing_picture", {"stage": 6}, false)
	for game in TaskSpec.PICTURE_GAMES:
		await picture_clock(false, game)
		await picture_clock(true, game)
	check(Tasks.get_spec("shown_picture").data.input.timeout_ms == 15000, "15 second response timeout")
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(0 if failures == 0 else 1)

func play(id: String, start: Dictionary, correct: bool) -> void:
	var spec: TaskSpec = Tasks.get_spec(id)
	var pres = load(spec.default_presentation().scene).instantiate()
	get_tree().root.add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.rounds_override = 1
	runner.trials_override = 3
	runner.start_difficulty = start
	add_child(runner)
	var result := {}
	runner.trial_stimulus.connect(func(_r, trial, stim):
		_answer.call_deferred(pres, stim, correct, trial))
	runner.task_run_ended.connect(func(_id, summary, _aborted): result.merge(summary))
	runner.run()
	var until := Time.get_ticks_msec() + 15000
	while result.is_empty() and Time.get_ticks_msec() < until:
		if pres.overlay and pres.overlay.visible:
			pres.overlay_button.pressed.emit()
		await get_tree().process_frame
	check(result.get("trials", 0) == 3, "%s ran three answers" % id)
	if correct:
		check(int(result.get("end_difficulty", {}).get("stage", 0)) == int(start.stage) + 1, "%s advances after three correct" % id)
	else:
		check(int(result.get("end_difficulty", {}).get("stage", 0)) == maxi(1, int(start.stage) - 1), "%s reduces after three wrong" % id)
	runner.queue_free()
	pres.queue_free()
	await get_tree().process_frame

func _answer(pres: Node, stim: Dictionary, correct: bool, trial: int) -> void:
	if pres.has_method("advance_clock"):
		await get_tree().process_frame
		pres.ready_button.pressed.emit()
	var until := Time.get_ticks_msec() + 5000
	while not pres.is_accepting() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if not pres.is_accepting():
		return
	var answers: Array = stim.expected.duplicate()
	answers.reverse()
	if correct or pres.spec_ref.id == "missing_picture":
		var first = pres.board.get_child(stim.tiles.find(answers.pop_front()))
		first.pressed.emit()
		first.pressed.emit()
		check(pres.is_accepting() and pres.detail.text.contains("1/%d selected" % stim.expected.size()),
			"repeated tap leaves one selection and keeps the question open")
	if correct:
		for id in answers:
			pres.board.get_child(stim.tiles.find(id)).pressed.emit()
	elif pres.spec_ref.id == "missing_picture" and trial == 2:
		pres.advance_clock(15.0)
		check(pres.picture_feedback == "Answer timed out", "partial selection times out")
		return
	else:
		for i in stim.tiles.size():
			if not stim.expected.has(stim.tiles[i]) and (pres.spec_ref.id == "shown_picture" or stim.tiles.count(stim.tiles[i]) > 1):
				pres.board.get_child(i).pressed.emit()
				break
	var marks: Array = pres.board.get_children().map(func(tile): return tile.get_node("Mark").text)
	check(marks.count("\u2713") == stim.expected.size() and marks.count("\u00d7") == int(not correct),
		"feedback marks every target and only the tapped wrong tile")


func picture_clock(training: bool, game: String) -> void:
	var top := 6 if game == "missing_picture" else 9
	var entry := "Start session" if training else "Games"
	Profile.reset_for_test()
	Profile.progression.level = 10
	Profile.set_game_picks([game])
	for spec in Tasks.all():
		Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": Profile.sessions_count}
	Profile.store_difficulty(Tasks.get_spec(game), {"stage": top}, {})
	Profile.pending_session = {"mode": "training", "duration_s": 60, "alertness": 2, "mood": 2} if training else {
		"mode": "free_play", "task_id": game,
	}
	var session = load("res://ui/session.tscn").instantiate()
	add_child(session)
	session.set_process(false)
	for frame in 30:
		await get_tree().process_frame
		if session.current != null:
			break
		if session.recall_phase == "words" and session.recall_panel != null:
			session.recall_panel.main_button.pressed.emit()
	if session.current == null or session.current.spec.id != game:
		check(false, "%s launches picture game" % entry)
		session.queue_free()
		return
	var pres = session.current_pres
	check(not session.clock_started and session.game_seconds == 60.0 and session.time_pill.visible,
		"%s shows a one-minute clock before play" % entry)
	pres.overlay_button.pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	check(session.clock_started and pres.clock.visible and pres.heading.text.contains("0:15"),
		"%s shows both live timers" % entry)
	session.current.hold()
	check(not pres.panel.visible, "%s pause hides the memorized images" % entry)
	session.current.release()
	check(pres.panel.visible and pres.board.get_child_count() == top + 1, "%s resumes the same study set" % entry)
	pres.ready_button.pressed.emit()
	session._process(0.5)
	pres.sim_respond(pres.targets)
	check(session.points_run == 20 and session.points == 20, "%s awards one correct question at maximum difficulty" % game)
	session._process(1.0)
	await get_tree().process_frame
	await get_tree().process_frame
	session._process(15.0)
	session._process(0.5)
	check(pres.practice and pres.board.columns == 4 and pres.board.get_child_count() == 24,
		"%s final stage practice reveals a six-row answer board" % entry)
	if game == "missing_picture":
		pres.sim_respond(pres.targets.slice(0, 2))
		check(pres.is_accepting() and pres.detail.text.contains("2/5 selected"), "stage 6 needs five distinct selections")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var name := "session" if training else "games"
		image.save_png("res://build/%s-stage-%d-%s.png" % [game, top, name])
	check(not pres.ready_button.visible and session.current.rows.size() == 2,
		"%s records the study timeout exactly once before practice" % entry)
	if training:
		pres.sim_respond(pres.tiles.filter(func(id): return not pres.shown.has(id)) if game == "missing_picture" else pres.shown)
		check(pres.picture_feedback.contains("Practice complete") and session.current.rows.size() == 2,
			"selecting every target in practice keeps the original wrong result")
	session._process(43.0)
	check(session.time_up and session.current.rows.size() == 2 and session.current.rows[1].error_type == "omission",
		"%s overall expiry keeps the study timeout without scoring practice" % entry)
	check(pres.overlay.visible, "%s shows picture game results" % entry)
	check(pres.overlay_button.text == "See summary" and session.points == 20,
		"%s keeps earned points and offers the overall summary" % entry)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/%s-results.png" % game)
	# Finish the session, including the separate Word Recall step. Suppress only
	# the final scene change so the test can run the next session.
	if not training:
		UI._go_frame = Engine.get_process_frames() + 1
	pres.overlay_button.pressed.emit()
	await get_tree().process_frame
	if training:
		var recall = session.recall_panel
		for word in recall.targets:
			recall.chips[word].pressed.emit()
		recall.main_button.pressed.emit()
		UI._go_frame = Engine.get_process_frames() + 1
		recall.main_button.pressed.emit()
		await get_tree().process_frame
	check(Profile.last_session_summary.get("session_id", "") == session.session_id, "overall summary saved")
	session.queue_free()
	await get_tree().process_frame
