extends Node
## Drives every presentation of every task through a few real trials in real time.
## The driver learns the expected answer from the runner's trial_stimulus test hook
## and injects it through the presentation's sim_respond once it accepts input.
## Run: godot --headless --path . res://tests/presentation_conformance_test.tscn

const TRIALS := 3
var failures: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
	_run.call_deferred()


func _run() -> void:
	Store.set_base_dir("user://test_pres_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	var specs := Tasks.all()
	var only := OS.get_environment("MG_TASKS")
	if only != "":
		var ids := only.split(",")
		specs = specs.filter(func(s): return ids.has(s.id))
	for spec in specs:
		for p in spec.data["presentations"]:
			await _drive(spec, p)
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _drive(spec: TaskSpec, pdef: Dictionary) -> void:
	var label := "%s/%s" % [spec.id, pdef["id"]]
	var scene = load(str(pdef["scene"]))
	if scene == null:
		check(false, "%s: scene loads" % label)
		return
	var pres: Node = scene.instantiate()
	add_child(pres)
	check(pres.has_method("sim_respond") and pres.has_method("is_accepting"), "%s: presentation exposes sim hooks" % label)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.presentation_id = str(pdef["id"])
	runner.rounds_override = 1
	runner.trials_override = TRIALS
	runner.practice_allowed = false
	add_child(runner)
	var state := {"expected": null, "scored": 0, "correct": 0, "alive": true}
	runner.trial_stimulus.connect(func(_r, _t, stim): state["expected"] = stim["expected"]; _respond_when_ready.call_deferred(pres, state))
	runner.trial_scored.connect(func(_r, _t, m):
		state["scored"] += 1
		if m["correct"]: state["correct"] += 1)
	_overlay_pump(pres, state)
	var timer := get_tree().create_timer(90.0)
	var done := {"v": false}
	runner.task_run_ended.connect(func(_r, summary, _a):
		if spec.id == "reading":
			check(summary.get("right", -1) == TRIALS and summary.get("longest_read_sentences", 0) == 2, "Reading summary counts the questions and longest passage")
		if spec.id == "listening":
			check(summary.get("right", -1) == TRIALS and summary.get("longest_listen_s", 0.0) > 0.0, "Listening summary includes correct answers and speech duration")
		done["v"] = true)
	runner.run()
	while not done["v"] and timer.time_left > 0.0:
		await get_tree().process_frame
	state["alive"] = false
	check(done["v"], "%s: run finished within 90 s" % label)
	check(state["scored"] == TRIALS, "%s: %d trials scored" % [label, TRIALS])
	check(state["correct"] == TRIALS, "%s: injected answers all scored correct (%d/%d)" % [label, state["correct"], TRIALS])
	pres.queue_free()
	runner.queue_free()
	await get_tree().process_frame


func _respond_when_ready(pres: Node, state: Dictionary) -> void:
	var t := 0.0
	while state["alive"] and not pres.is_accepting() and t < 30.0:
		if pres.spec_ref.id in TaskSpec.PICTURE_GAMES and is_instance_valid(pres.ready_button) and pres.ready_button.visible:
			pres.ready_button.pressed.emit()
		await get_tree().process_frame
		t += get_process_delta_time()
	if not state["alive"] or not pres.is_accepting():
		return
	await get_tree().create_timer(0.3).timeout
	var e = state["expected"]
	var items: Array = []
	if typeof(e) == TYPE_ARRAY:
		items = e
	elif str(e) == "none":
		items = []
	elif str(e) == "go":
		items = ["go"]
	else:
		items = [e]
	pres.sim_respond(items)


func _overlay_pump(pres: Node, state: Dictionary) -> void:
	while state["alive"] and is_instance_valid(pres):
		if pres.conf_panel and pres.conf_panel.visible:
			pres.conf_buttons[1].pressed.emit()
			await get_tree().create_timer(0.1).timeout
		elif pres.get("face_next") and pres.face_next.visible:
			pres.face_next.pressed.emit()
		elif pres.overlay and pres.overlay.visible:
			await get_tree().create_timer(0.1).timeout
			if is_instance_valid(pres) and pres.overlay.visible:
				pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.1).timeout
		await get_tree().process_frame
