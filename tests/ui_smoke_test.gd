extends Node
## Headless smoke test of the real grid_classic presentation driven as a black box:
## the driver watches which cells light up and taps them back through the buttons.
## Run: godot --headless --path . res://tests/ui_smoke_test.tscn

var failures: Array[String] = []
var pres: Control
var runner: TaskRunner
var seen: Array[int] = []
var watching := false
var lit_now := {}
var tapped_trials := 0
var scored := {"n": 0, "correct": 0, "rt_ok": 0}
var running := true


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	Store.set_base_dir("user://test_ui_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	_run.call_deferred()


func _process(_dt: float) -> void:
	if pres == null or not watching:
		return
	for i in pres.styles.size():
		var lit: bool = pres.styles[i].bg_color == pres.LIT
		if lit and not lit_now.get(i, false):
			seen.append(i)
		lit_now[i] = lit


func _run() -> void:
	var spec := TaskSpec.load_from("res://tasks/spatial_span.json")
	pres = load("res://presentations/spatial_span/grid_classic.tscn").instantiate()
	add_child(pres)
	runner = TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.rounds_override = 1
	runner.practice_allowed = false
	runner.trial_started.connect(func(_r, _i, _d, _s): seen.clear(); lit_now.clear(); watching = true)
	runner.stimulus_shown.connect(func(_r, _i, onset): _drive_response.call_deferred(onset))
	runner.trial_scored.connect(func(_r, _i, m):
		scored["n"] += 1
		if m["correct"]: scored["correct"] += 1
		if int(m["latency_ms"]) >= 250 and int(m["latency_ms"]) <= 2000 and int(m["rt_ms"]) > int(m["latency_ms"]): scored["rt_ok"] += 1)
	add_child(runner)
	_press_overlay_when_visible.call_deferred()
	var summary: Dictionary = await runner.run()
	var tpr := int(spec.training()["trials_per_round"])
	check(int(summary["trials"]) == tpr, "ui: one round of %d trials completed through the real presentation" % tpr)
	check(scored["correct"] == tpr, "ui: every trial scored correct when the driver taps the lit cells back (%d/%d)" % [scored["correct"], tpr])
	check(scored["rt_ok"] == tpr, "ui: first-tap latency plausible and rt-from-onset exceeds it")
	check(pres.grid_n == int(summary["end_difficulty"]["grid"]), "ui: grid rebuilt to the current grid dimension")
	check(int(summary["end_difficulty"]["span"]) > 3, "ui: difficulty rose with correct play (span %d)" % int(summary["end_difficulty"]["span"]))
	running = false
	# every screen instantiates and builds its tree without error
	for scene in ["res://ui/main.tscn", "res://ui/profile.tscn", "res://ui/summary.tscn", "res://ui/reports.tscn", "res://ui/settings.tscn"]:
		var n: Node = load(scene).instantiate()
		add_child(n)
		await get_tree().process_frame
		check(n.get_child_count() > 0, "ui: %s builds its tree" % scene.get_file())
		n.queue_free()
	Settings.set_value("colorblind", true)
	check(Settings.color_for("red") == Settings.OKABE_ITO["red"], "settings: colour-blind palette applies")
	Settings.set_value("font_scale", 1.3)
	check(is_equal_approx(get_tree().root.content_scale_factor, 1.3), "settings: font scale applied to the root")
	Settings.set_value("font_scale", 1.0)
	Settings.set_value("colorblind", false)
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _press_overlay_when_visible() -> void:
	## Presses the overlay button whenever it is shown (instructions, completion).
	while running and is_instance_valid(pres):
		if pres.conf_panel and pres.conf_panel.visible:
			pres.conf_buttons[2].pressed.emit()
			await get_tree().create_timer(0.1).timeout
		if pres.overlay and pres.overlay.visible:
			await get_tree().create_timer(0.2).timeout
			pres.overlay_button.pressed.emit()
			await get_tree().create_timer(0.2).timeout
		await get_tree().process_frame


func _drive_response(_onset: int) -> void:
	## Wait until the presentation accepts input, then tap the lit cells in order.
	while not pres.accepting:
		await get_tree().process_frame
	watching = false
	await get_tree().create_timer(0.3).timeout
	for c in seen:
		pres.buttons[c].pressed.emit()
		await get_tree().create_timer(0.12).timeout
	tapped_trials += 1
