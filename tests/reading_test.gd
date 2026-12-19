extends Node
## Compare Reading and Listening using the same seed, then drive the real passage UI.

const Generator = preload("res://engine/generators/listening.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if ok:
		print("ok   ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	Store.set_base_dir("user://test_reading_%d" % Time.get_ticks_usec())
	Profile.reset_for_test()
	var spec := Tasks.get_spec("reading")
	var params := spec.generator_params()
	var rng := RandomNumberGenerator.new()
	rng.seed = 943
	var ctx := {"practice": true}
	var d := spec.start_difficulty()
	var practice := Generator.generate(d, params, rng, ctx)
	var second := Generator.generate(d, params, rng, ctx)
	check(practice.passage.size() == 1 and not practice.set_end and second.set_end and not second.has("passage"), "practice shows one sentence once for two questions")
	ctx.practice = false
	var spoken := RandomNumberGenerator.new()
	spoken.state = rng.state
	var audio_ctx := {}
	var same := true
	var complete := true
	var written_time := false
	var longest := {}
	for n in range(1, 31):
		d.sentences = n
		var text := ""
		for i in 3:
			var item := Generator.generate(d, params, rng, ctx)
			var audio := Generator.generate(d, {}, spoken, audio_ctx)
			if i == 0:
				text = " ".join(item.passage).to_lower()
				complete = complete and item.passage.size() == n and not text.contains("{")
				if text.contains(":") and not " ".join(audio.listen).contains(":"):
					written_time = true
				longest = item.duplicate(true)
			complete = complete and item.has("passage") == (i == 0) and not item.has("listen") and item.set_end == (i == 2)
			complete = complete and text.contains(str(item.expected).to_lower()) and item.options.count(item.expected) == 1
			item.erase("passage")
			audio.erase("listen")
			same = same and item == audio
	check(complete, "all 30 lengths show the message once and contain the answers")
	check(same and written_time, "same questions, choices and answers as Listening, with written times")
	Generator.generate(d, params, rng, ctx)
	ctx["void"] = true
	check(Generator.generate(d, params, rng, ctx).has("passage"), "a dropped question starts a new message")
	await _test_reader(spec, longest, practice)
	await _test_expiry(spec)
	await _test_pages()
	if failures == 0:
		print("ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _test_reader(spec: TaskSpec, longest: Dictionary, short: Dictionary) -> void:
	var holder := Control.new()
	holder.size = Vector2(720, 1080)
	holder.theme = UIStyle.theme()
	add_child(holder)
	var def := spec.default_presentation()
	var pres = load(def.scene).instantiate()
	holder.add_child(pres)
	pres.setup(spec, def.params)
	var state := {"onset": -1}
	var show := func(item): state.onset = await pres.present(item, {})
	show.call(longest)
	for i in 4:
		await get_tree().process_frame
	var scroll := pres._overlay_body.get_parent() as ScrollContainer
	check(state.onset == -1 and pres.overlay.visible and pres.overlay_button.text == "Done" and not pres.is_accepting(), "no answers or question clock until Done")
	check(scroll.get_v_scroll_bar().max_value > scroll.size.y and pres.overlay_button.get_global_rect().end.y <= holder.size.y, "a long passage scrolls with Done always in view")
	scroll.scroll_vertical = 900
	pres.cancel_trial()
	check(state.onset == 0 and not pres.overlay.visible, "back or session expiry dismisses the passage without opening input")
	state.onset = -1
	show.call(short)
	await get_tree().process_frame
	check(scroll.scroll_vertical == 0 and state.onset == -1, "the next passage starts at the top")
	pres.overlay_button.pressed.emit()
	for i in 4:
		await get_tree().process_frame
	check(not pres.overlay.visible and pres._overlay_body.get_child_count() == 0 and state.onset > 0, "Done removes the text before the first question")
	holder.queue_free()
	await get_tree().process_frame


func _test_expiry(spec: TaskSpec) -> void:
	HowToCards.auto = false
	var pres = load(spec.default_presentation().scene).instantiate()
	add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.time_limit_s = 60.0
	add_child(runner)
	var result := {}
	runner.task_run_ended.connect(func(_id, summary, _aborted): result.merge(summary))
	runner.run()
	await get_tree().process_frame
	pres.overlay_button.pressed.emit()
	await get_tree().process_frame
	check(pres._reading, "timed session opens with a practice passage")
	runner.time_up()
	await get_tree().process_frame
	check(not pres._reading and pres.overlay.visible and not pres.is_accepting(), "expiry during reading goes straight to the end page")
	pres.overlay_button.pressed.emit()
	await get_tree().process_frame
	check(result.get("out_of_time", false) and result.trials == 0 and not Profile.difficulty_state.has(spec.id), "no score or saved difficulty for an unread practice message")
	runner.queue_free()
	pres.queue_free()
	await get_tree().process_frame


func _test_pages() -> void:
	Profile.progression["level"] = 15
	BackNav.skill_id = "1.1.4.3"
	for id in ["reading", "listening"]:
		BackNav.skill_game_id = id
		var page = load("res://ui/skill.tscn").instantiate()
		add_child(page)
		await get_tree().process_frame
		var tiles: Array = page.find_children("*", "GameTile", true, false)
		var buttons: Array = page.find_children("*", "Button", true, false)
		var play := "Play " + Tasks.get_spec(id).display_name
		check(tiles.size() == 1 and tiles[0].game == id and buttons.any(func(b): return b.text == play), "Verbal Memory opens the correct page for " + id)
		page.queue_free()
		await get_tree().process_frame
