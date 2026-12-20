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
	await picture_clock(false)
	await picture_clock(true)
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
	var count := 0
	runner.trial_stimulus.connect(func(_r, _t, stim):
		count += 1
		_answer.call_deferred(pres, stim, correct))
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

func _answer(pres: Node, stim: Dictionary, correct: bool) -> void:
	if pres.has_method("advance_clock"):
		await get_tree().process_frame
		pres.ready_button.pressed.emit()
	var until := Time.get_ticks_msec() + 5000
	while not pres.is_accepting() and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	if not pres.is_accepting():
		return
	if correct:
		if stim.expected is Array:
			for id in stim.expected:
				check(pres.is_accepting(), "partial selection leaves the question open")
				for tile in pres.board.get_children():
					if tile.get_meta("picture") == id:
						tile.pressed.emit()
						break
		else:
			pres.sim_respond([stim.expected])
	else:
		var wrong = stim.tiles.filter(func(x): return not stim.accepted.has(x))
		pres.sim_respond([wrong[0]])


func picture_clock(training: bool) -> void:
	var entry := "Start session" if training else "Games"
	Profile.reset_for_test()
	Profile.progression.level = 10
	Profile.set_game_picks(["shown_picture"])
	for spec in Tasks.all():
		Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": Profile.sessions_count}
	Profile.store_difficulty(Tasks.get_spec("shown_picture"), {"stage": 9}, {})
	Profile.pending_session = {"mode": "training", "duration_s": 60, "alertness": 2, "mood": 2} if training else {
		"mode": "free_play", "task_id": "shown_picture",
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
	if session.current == null or session.current.spec.id != "shown_picture":
		check(false, "%s launches Game 1" % entry)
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
	check(pres.panel.visible and pres.board.get_child_count() == 10, "%s resumes the same study set" % entry)
	session._process(15.0)
	session._process(0.5)
	check(pres.practice and pres.board.columns == 4 and pres.board.get_child_count() == 24,
		"%s stage 9 practice reveals a six-row answer board" % entry)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var name := "session" if training else "games"
		image.save_png("res://build/shown-picture-stage-9-%s.png" % name)
	check(not pres.ready_button.visible and session.current.rows.size() == 1,
		"%s records the study timeout exactly once before practice" % entry)
	if training:
		pres.sim_respond(pres.shown)
		check(pres.picture_feedback.contains("Practice complete") and session.current.rows.size() == 1,
			"selecting every target in practice keeps the original wrong result")
	session._process(44.5)
	check(session.time_up and session.current.rows.size() == 1 and session.current.rows[0].error_type == "omission",
		"%s overall expiry keeps the study timeout without scoring practice" % entry)
	check(pres.overlay.visible, "%s shows Game 1 results" % entry)
	pres.overlay_button.pressed.emit()
	session.queue_free()
	await get_tree().process_frame
