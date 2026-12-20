extends Node

var failures := 0
var spec: TaskSpec

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	else:
		print("ok   ", message)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	Store.set_base_dir("user://test_flip_" + Store.uuid())
	Profile.reset_for_test()
	HowToCards.auto = false
	spec = Tasks.get_spec("flip_match")
	check(not SessionPlanner.is_unlocked(spec, 16) and SessionPlanner.is_unlocked(spec, 17), "level 17")
	for stage in range(1, 5):
		Settings.values.reduced_motion = stage != 2
		await play(stage, false)
	await play(4, true)
	await play(3, true, 1)
	check(is_equal_approx(FlipMatch.efficiency([{"pairs":3,"turns":4},{"pairs":6,"turns":6}]), 0.9), "weighted score")
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	await get_tree().process_frame
	get_tree().quit(0 if failures == 0 else 1)

func play(stage: int, expire: bool, completed := 0) -> void:
	var pres = load(spec.default_presentation().scene).instantiate()
	get_tree().root.add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.rounds_override = 1
	runner.start_difficulty = {"stage": stage}
	if expire:
		runner.time_limit_s = 60
		runner.pause_between_rounds = true
	else:
		runner.open_ended = true
	add_child(runner)
	var result := {}
	runner.task_run_ended.connect(func(_id, summary, _aborted): result.merge(summary))
	runner.run()
	var deadline := Time.get_ticks_msec() + 15000
	var played := false
	var boards := 0
	while result.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if pres.overlay and pres.overlay.visible:
			if played and pres._overlay_alt.visible:
				await capture("result%d" % stage)
				if stage == 3 and boards == 1:
					pres.overlay_button.pressed.emit()
				else:
					pres._overlay_alt.pressed.emit()
			else:
				pres.overlay_button.pressed.emit()
		elif pres.is_accepting():
			played = true
			var n: int = [3,6,8,10][stage-1+boards]
			boards += 1
			check(pres.turns == 0 and pres.found == 0, "fresh board")
			check(pres.cards.size() == 2*n and pres.cards[0].size.x > 0, "board %d layout" % stage)
			pres.reset.pressed.emit()
			await capture("board%d" % stage)
			if stage == 1 or (expire and boards > completed):
				await pres._tap(0)
				await pres._tap(0)
				check(pres.turns == 0, "same card ignored")
				pres._tap(pres.deck.find((pres.deck[0]+1)%n))
				pres._tap(2)
				check(pres.locked and pres.turns == 1, "mismatch locks input")
				if expire:
					runner.time_up()
					continue
				await get_tree().create_timer(1.25).timeout
				check(not pres.cards[0].disabled, "mismatch hidden")
			for id in n:
				check(pres.deck.count(id) == 2, "two copies")
				await pres._tap(pres.deck.find(id))
				await pres._tap(pres.deck.rfind(id))
				check(pres.found == id + 1, "match stays visible")
	if expire:
		check(result.get("out_of_time", false) and result.trials == completed and runner.engine.d.stage == stage + completed, "unfinished board dropped")
		if completed == 1:
			check(result.pairs == 8 and result.turns == 8 and result.play_score == 1000, "expiry keeps the earlier board")
	else:
		if stage == 3:
			check(boards == 2 and result.pairs == 18 and result.turns == 18, "replay moves up and counts both boards")
		check(result.get("play_score") == (750 if stage == 1 else 1000), "board score %d" % stage)
		check(runner.engine.d.stage == (1 if stage == 1 else mini(4, stage+1)), "difficulty")
	runner.queue_free()
	pres.queue_free()
	await get_tree().process_frame

func capture(tag: String) -> void:
	if OS.get_environment("MG_SHOTS") == "flip":
		await get_tree().create_timer(0.25).timeout
		get_viewport().get_texture().get_image().save_png("res://build/flip-" + tag + ".png")
