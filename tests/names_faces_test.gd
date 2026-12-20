extends Node

var failures := 0
var spec: TaskSpec
var shots := OS.get_environment("MG_SHOTS") == "faces"

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", message)
	else:
		print("ok   ", message)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	Store.set_base_dir("user://test_faces_" + Store.uuid())
	Profile.reset_for_test()
	HowToCards.auto = false
	spec = Tasks.get_spec("names_faces")
	check(not SessionPlanner.is_unlocked(spec, 15) and SessionPlanner.is_unlocked(spec, 16) and not spec.has_assessment(), "level 16 without baseline")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7352
	for stage in range(1, 5):
		var valid := true
		for sample in 100:
			var ctx := {}
			var seen := {}
			var n := NamesFaces.count(stage)
			for i in NamesFaces.trials(stage):
				var stim := NamesFaces.generate({"stage": stage}, {}, rng, ctx)
				var key := "%d-%s" % [stim.face, stim.key]
				var group: Array = ctx.group
				valid = valid and group.size() == n and not seen.has(key) and stim.has("meet") == (i == 0)
				valid = valid and stim.options.size() == 4 and stim.options.count(stim.expected) == 1 and stim.expected == stim.person[stim.key]
				for option in stim.options:
					valid = valid and stim.options.count(option) == 1 and group.any(func(person): return person[stim.key] == option)
				seen[key] = true
			valid = valid and ctx.order.slice(0, n) != range(n)
		check(valid, "100 shuffled groups at stage %d with unique choices and full coverage" % stage)
	var d := DifficultyEngine.new(spec, {"stage": 1})
	d.on_round(0.8)
	Profile.store_difficulty(spec, d.d, d.memory())
	Profile.reload()
	var point := Profile.start_point(spec, 1)
	d = DifficultyEngine.new(spec, point.state, point.memory)
	check(d.d.stage == 1 and not d.on_round(1.0).is_empty() and d.d.stage == 2, "second strong round after reload unlocks facts")
	d.on_round(1.0)
	d.on_round(0.50)
	d.on_round(1.0)
	check(d.d.stage == 2, "half correct holds and resets streak")
	d.on_round(0.49)
	check(d.d.stage == 1, "below half drops a stage")
	await play(1, true)
	await play(2, true)
	for stage in range(1, 5):
		await play(stage, false)
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(0 if failures == 0 else 1)

func capture(tag: String) -> void:
	if shots:
		await get_tree().create_timer(0.2).timeout
		get_viewport().get_texture().get_image().save_png("res://build/nf-" + tag + ".png")

func play(stage: int, expire: bool) -> void:
	var pres = load(spec.default_presentation().scene).instantiate()
	get_tree().root.add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.rounds_override = 1
	runner.start_difficulty = {"stage": stage}
	if expire:
		runner.time_limit_s = 60
	add_child(runner)
	var result := {}
	runner.task_run_ended.connect(func(_id, summary, _aborted): result.merge(summary))
	runner.run()
	var met := 0
	var deadline := Time.get_ticks_msec() + 25000
	while result.is_empty() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if pres._reading:
			met += 1
			if expire and stage == 1:
				runner.time_up()
				continue
			if stage == 2 and met == 1:
				await capture("meet")
			pres.overlay_button.pressed.emit()
		elif pres.overlay and pres.overlay.visible:
			if stage == 2 and met > 0:
				await capture("review")
			pres.overlay_button.pressed.emit()
		elif pres.is_accepting():
			if stage == 2 and pres.face_review.size() == 4:
				await capture("question")
			await get_tree().create_timer(0.18).timeout
			var response: String = pres.face_trial.expected
			if expire:
				response = pres.face_trial.options.filter(func(x): return x != pres.face_trial.expected)[0]
			pres.sim_respond([response])
		elif pres.face_next.visible:
			if expire:
				runner.time_up()
				continue
			if stage == 2 and pres.face_review.size() == 5:
				await capture("feedback")
			pres.face_next.pressed.emit()
	if expire and stage == 2:
		check(result.get("out_of_time", false) and result.trials == 1 and result.accuracy == 0 and runner.engine.d.stage == 2, "expiry during feedback keeps the wrong answer without changing stage")
	elif expire:
		check(result.get("out_of_time", false) and result.trials == 0 and not pres._reading, "expiry during introductions scores nothing")
	else:
		check(met == NamesFaces.count(stage) and result.get("trials") == NamesFaces.trials(stage) and result.get("accuracy") == 1.0 and pres.face_review.size() == result.trials, "full stage %d introductions, recall, scoring and review" % stage)
	runner.queue_free()
	pres.queue_free()
	await get_tree().process_frame
