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
	BackNav.skill_id = "1.1.4.2"   # Spatial Memory's page (14 Dec)
	for scene in ["res://ui/launch.tscn", "res://ui/welcome.tscn", "res://ui/main.tscn", "res://ui/profile.tscn", "res://ui/skill.tscn", "res://ui/assess.tscn", "res://ui/summary.tscn", "res://ui/reports.tscn", "res://ui/settings.tscn", "res://ui/about.tscn", "res://ui/games.tscn", "res://ui/who.tscn", "res://ui/passcode.tscn", "res://ui/people.tscn", "res://ui/person.tscn"]:
		var n: Node = load(scene).instantiate()
		add_child(n)
		await get_tree().process_frame
		check(n.get_child_count() > 0, "ui: %s builds its tree" % scene.get_file())
		n.queue_free()
	# 13 Dec: no text size, no colour-blind palette; buttons use the stimulus colours
	check(not Settings.values.has("font_scale") and not Settings.values.has("colorblind"), "settings: text size and colour-blind options removed")
	check(is_equal_approx(get_tree().root.content_scale_factor, 1.0), "settings: the screen is never rescaled")
	var same := true
	for t in ["choice_reaction", "stroop_gonogo", "rule_switch"]:
		var oc: Dictionary = Tasks.get_spec(t).default_presentation()["params"]["option_colors"]
		for id in oc:
			if Settings.color_for(str(oc[id])) != Settings.color_for(str(id)):
				same = false
	check(same, "colours: answer buttons use the same colour as the stimulus")
	# Home at level 1: 20 min locked; Assessments: locked tasks say when they open
	Profile.reset_for_test()
	var home: Node = load("res://ui/main.tscn").instantiate()
	add_child(home)
	await get_tree().process_frame
	var long_btn := _find_button(home, "20 min")
	check(long_btn != null and long_btn.disabled and _has_text(home, "20 min unlocks once you have 5 games."), "home: 20 min locked with fewer than 5 games (mockup 6)")
	check(_has_text(home, "First: Spatial Span assessment, part 1 of 3 (about 1 min). It sets your starting point."), "home: says the session opens with an assessment part (mockup 6)")
	check(_has_text(home, "Games"), "home: has the Games row")
	home.queue_free()
	var games: Node = load("res://ui/games.tscn").instantiate()
	add_child(games)
	await get_tree().process_frame
	check(_count_buttons(games, "Play") == 3 and _has_text(games, "Unlocks at Level 2") and _has_text(games, "Unlocks at Level 12"), "games: the 3 open games have Play, locked ones show their level")
	games.queue_free()
	# 13 Dec: Stroop says what grey means on the card, after a tap on grey, and with a sample word
	var sspec := Tasks.get_spec("stroop_gonogo")
	var sp: Node = load(str(sspec.default_presentation()["scene"])).instantiate()
	add_child(sp)
	sp.setup(sspec, sspec.default_presentation()["params"])
	sp.show_instructions(TaskRunner.instructions_text(sspec, true), true)   # waits for Start
	await get_tree().process_frame
	var sample := _find_label(sp, "BLUE")
	check(sample != null and sample.get_theme_color("font_color") == Settings.color_for("grey") and _has_text(sp, "Grey: don't tap"), "stroop: instructions show a grey sample word marked don't tap")
	sp.overlay_button.pressed.emit()
	sp.view.show_stimulus({"kind": "stroop", "word": "red", "ink": "grey"})
	check(_has_text(sp, "Tap the ink colour. Grey: don't tap."), "stroop: the card line names the grey rule")
	sp.show_feedback({"correct": false, "credit": 0.0, "expected": "none", "response": ["red"], "kind": "correctness", "rt_ms": 500, "error_type": "commission"}, "training")
	check(sp.fb_chip.visible and sp._fb_label.text == "Grey: don't tap", "stroop: a tap on grey says why")
	await get_tree().create_timer(0.7).timeout
	sp.queue_free()
	var asm: Node = load("res://ui/assess.tscn").instantiate()
	add_child(asm)
	await get_tree().process_frame
	check(_has_text(asm, "Unlocks at Level 2") and _has_text(asm, "Unlocks at Level 12"), "assessments: locked tasks show their unlock level")
	asm.queue_free()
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


func _has_text(n: Node, text: String) -> bool:
	if (n is Label and (n as Label).text == text) or (n is Button and (n as Button).text == text):
		return true
	for c in n.get_children():
		if _has_text(c, text):
			return true
	return false


func _find_label(n: Node, text: String) -> Label:
	if n is Label and (n as Label).text == text:
		return n
	for c in n.get_children():
		var l := _find_label(c, text)
		if l != null:
			return l
	return null


func _count_buttons(n: Node, text: String) -> int:
	var k := 1 if (n is Button and (n as Button).text == text) else 0
	for c in n.get_children():
		k += _count_buttons(c, text)
	return k


func _find_button(n: Node, text: String) -> Button:
	if n is Button and (n as Button).text == text:
		return n
	for c in n.get_children():
		var b := _find_button(c, text)
		if b != null:
			return b
	return null
