extends Node
## Headless smoke test of the real grid_classic presentation driven as a black box:
## the driver watches which cells light up and taps them back through the buttons.
## Run: godot --headless --path . res://tests/ui_smoke_test.tscn

const ErrorLog = preload("res://tests/error_log.gd")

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
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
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
	for scene in ["res://ui/launch.tscn", "res://ui/welcome.tscn", "res://ui/main.tscn", "res://ui/profile.tscn", "res://ui/skill.tscn", "res://ui/assess.tscn", "res://ui/summary.tscn", "res://ui/reports.tscn", "res://ui/breathe.tscn", "res://ui/settings.tscn", "res://ui/about.tscn", "res://ui/games.tscn", "res://ui/who.tscn", "res://ui/passcode.tscn", "res://ui/people.tscn", "res://ui/person.tscn", "res://ui/choose_games.tscn", "res://ui/which_games.tscn"]:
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
	check(_has_text(home, "Games"), "home: has the Games row")
	# 16 Dec: the Games card is teal; the other cards stay as they are
	var teal: Array = home.find_children("*", "PanelContainer", true, false).filter(func(p): return (p as PanelContainer).theme_type_variation == "CardTeal")
	var teal_sb := UIStyle.theme().get_stylebox("panel", "CardTeal") as StyleBoxFlat
	check(teal.size() == 1 and _has_text(teal[0], "Games") and teal_sb.bg_color == UIStyle.ACCENT_DIM and teal_sb.border_color == UIStyle.ACCENT_MID, "home: the Games card is teal, and it is the only teal card")
	var gl: Label = null
	for l in teal[0].find_children("*", "Label", true, false) if teal.size() == 1 else []:
		gl = l if (l as Label).text == "Play any unlocked game, one round at a time." else gl
	check(gl != null and gl.get_theme_color("font_color") == UIStyle.ACCENT_SOFT, "home: the Games card's line is light teal")
	# 16 Dec: a row whose line wraps grows to fit it, so the text stays inside its card
	var narrow := VBoxContainer.new()
	narrow.size = Vector2(UIStyle.px(200), 0)
	narrow.theme = UIStyle.theme()   # the app's text sizes
	add_child(narrow)
	var nr := UI.nav_row("Games", "Play any unlocked game, one round at a time.", func(): pass)
	narrow.add_child(nr)
	for i in 3:
		await get_tree().process_frame
	var inner := nr.get_child(0) as Control
	check(nr.size.y > UIStyle.px(52) + 1.0 and nr.size.y + 0.5 >= inner.get_combined_minimum_size().y, "rows: a line that wraps makes the row taller, so it stays inside its card (%d px for %d px of text)" % [int(nr.size.y), int(inner.get_combined_minimum_size().y)])
	narrow.queue_free()
	# round 10, 16 Dec: the level bar, This week, and Which games? on its own step
	check(_has_text(home, "Starter · Level 1") and _has_text(home, "500 XP to level 2") and home.find_children("*", "UIBar", true, false).size() >= 1, "home: the level bar under the greeting")
	check(_has_text(home, "This week") and home.week_chart != null and home.week_chart.days.size() == 7 and _has_text(home, "Each bar: the average score of the games you played that day."), "home: This week, one bar a day")
	check(not _has_text(home, "Which games?") and _find_button(home, "Auto") == null and not _has_text(home, "First: Spatial Span assessment, part 1 of 3 (about 1 min). It sets your starting point."), "home: Which games? and the assessment line moved to the next step")
	home.queue_free()
	var wg: Node = load("res://ui/which_games.tscn").instantiate()
	add_child(wg)
	await get_tree().process_frame
	check(_has_text(wg, "Which games?") and _find_button(wg, "Auto") != null and _find_button(wg, "Auto").button_pressed and _find_button(wg, "Choose games") != null, "which games: starts on Auto (round 8, mockup 4)")
	check(_has_text(wg, "First: Spatial Span assessment, part 1 of 3 (about 1 min). It sets your starting point."), "which games: says the session opens with an assessment part (mockup 6)")
	var places: Array = []
	for slot in ["Warm-up", "Main game", "Cool-down"]:
		places.append(_has_text(wg, slot))
	check(places == [true, true, true] and wg.auto_list.find_children("*", "GameTile", true, false).size() == wg.auto_list.get_child_count() and wg.auto_list.get_child_count() >= 3, "which games: Auto shows each game it picked, with its picture and place")
	wg.queue_free()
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
	await _round8()
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _round8() -> void:
	## Round 8 (15 Dec, mockups 1 to 3): every game's picture, Games in Profile's
	## groups, and the pictures on Profile, a game page and Assessments.
	var errlog := ErrorLog.new()
	OS.add_logger(errlog)
	# every game in tasks/manifest.json makes its tile at 40, 48 and 64, faded or not
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/manifest.json"))
	var ids: Array = manifest.get("tasks", []) if manifest is Dictionary else []
	var flow := HFlowContainer.new()
	add_child(flow)
	var drew := {}
	var made := 0
	var sized := true
	for id in ids:
		for side in [40, 48, 64]:
			for faded in [false, true]:
				var t := GameTile.make(str(id), side, faded) as GameTile
				var painter: CanvasItem = t
				if faded:
					painter = t._painter
				painter.draw.connect(func(): drew[t.get_instance_id()] = true)
				sized = sized and t.custom_minimum_size == Vector2.ONE * UIStyle.px(side) and not GameTile._shapes(str(id)).is_empty()
				flow.add_child(t)
				made += 1
	await get_tree().process_frame
	await get_tree().process_frame
	var errs := errlog.take()
	check(ids.size() == 25 and made == ids.size() * 6 and drew.size() == made and sized and errs.is_empty(), "pictures: all %d games in the manifest draw a tile at 40, 48 and 64, faded or not, with no error (%d of %d drew) %s" % [ids.size(), drew.size(), made, errs])
	flow.queue_free()

	# Games (mockup 2), at Level 9: Profile's 8 groups in Profile's order; each game
	# once, in the group of its first main skill; in unlock order inside a group
	Profile.progression["level"] = 9
	# a 390 px phone (720 x 1600) with the app's theme, which doesn't reach the
	# pages through this test's root (a Node)
	var holder := Control.new()
	holder.size = Vector2(720, 1600)
	holder.theme = UIStyle.theme()
	add_child(holder)
	var games: Node = load("res://ui/games.tscn").instantiate()
	holder.add_child(games)
	await get_tree().process_frame
	await get_tree().process_frame
	var heads: Array = []
	var seen_names: Array = []
	for n in games.find_children("*", "Label", true, false):
		var l := n as Label
		if l.theme_type_variation == "Eyebrow":
			heads.append(l.text)
		elif l.theme_type_variation == "Subheading":
			seen_names.append(l.text)
	var want_heads: Array = []
	var want_names: Array = []
	for g in Tasks.skill_groups():
		want_heads.append(str(g["name"]))
		for spec in SkillView.unlock_order(Tasks.games()):   # v2 item 3: Pair Review too
			if (g["skills"] as Array).has(SkillView.first_skill(spec)):
				want_names.append(spec.display_name)
	check(want_heads.size() == 8 and heads == want_heads, "games: the 8 group headings, in Profile's order %s" % [heads])
	var once := want_names.size() == Tasks.games().size()
	for spec in Tasks.games():
		once = once and seen_names.count(spec.display_name) == 1
	check(once and seen_names == want_names, "games: each game once, in the group of its first main skill, in unlock order %s" % [seen_names])
	var play := _find_button(games, "Play")
	check(play != null and is_equal_approx(play.size.x, UIStyle.px(84)) and _count_buttons(games, "Play") == 11, "games: 11 games open at Level 9, Play is 84 px wide (%s)" % [play.size.x if play else -1.0])
	var mc := _find_label(games, "Matrix Completion")
	var mc_w := mc.get_theme_font("font").get_string_size(mc.text, HORIZONTAL_ALIGNMENT_LEFT, -1, mc.get_theme_font_size("font_size")).x if mc else 0.0
	check(mc != null and mc.get_line_count() == 1, "games: \"Matrix Completion\" fits on one line at Level 9 (%d px of text, %d px of room)" % [int(mc_w), int(mc.size.x) if mc else 0])
	check(games.find_children("*", "GameTile", true, false).size() == Tasks.games().size() and _tiles_ok(games), "games: every game has its picture; a locked one fades as one piece and nothing fades it twice")
	games.queue_free()

	# the pictures in place (mockup 3): Profile, a game page, Assessments
	var prof: Node = load("res://ui/profile.tscn").instantiate()
	holder.add_child(prof)
	await get_tree().process_frame
	var rows := 0
	var also := 0
	for spec in Tasks.scored():   # v2 item 2: Word Recall has a Profile row too
		if Profile.is_unlocked(spec.id):
			rows += 1
			also += 1 if (spec.data["targets"]["primary"] as Array).size() > 1 else 0
	var pt := prof.find_children("*", "GameTile", true, false)
	check(rows > 0 and pt.size() == rows and _tiles_ok(prof), "profile: one row per open game, with its picture, and nothing else has one (%d of %d)" % [pt.size(), rows])
	var also_n := 0
	for l in prof.find_children("*", "Label", true, false):
		also_n += 1 if (l as Label).text.begins_with("Also trains ") else 0
	check(also > 0 and also_n == also, "profile: a game with more skills says what else it trains (%d of %d)" % [also_n, also])
	check(_has_text(prof, "Also trains Response Inhibition and Conflict Inhibition") == Profile.is_unlocked("stroop_gonogo"), "profile: Stroop's row names its 2 other skills")
	prof.queue_free()
	BackNav.skill_id = "1.5.1"   # Inhibitory Control
	var page: Node = load("res://ui/skill.tscn").instantiate()
	holder.add_child(page)
	await get_tree().process_frame
	var st := page.find_children("*", "GameTile", true, false)
	check(st.size() == 1 and (st[0] as GameTile).game == "stroop_gonogo" and _has_text(page, "Stroop Go/No-Go") and _has_text(page, "The game for this skill"), "game page: the game's picture and name on a line under the skill's name")
	page.queue_free()
	var asm: Node = load("res://ui/assess.tscn").instantiate()
	holder.add_child(asm)
	await get_tree().process_frame
	var wide := true
	for b in asm.find_children("*", "Button", true, false):
		if (b as Button).text in ["Start", "Redo", "Continue"]:
			wide = wide and is_equal_approx((b as Button).custom_minimum_size.x, UIStyle.px(104))
	check(asm.find_children("*", "GameTile", true, false).size() == Tasks.all().filter(func(s): return s.has_assessment()).size() and _tiles_ok(asm) and wide, "assessments: every game with a test has its picture (excluding Listening and Reading), locked ones faded as one piece; the buttons stay 104 px")
	var amc := _find_label(asm, "Matrix Completion")
	if amc:
		print("info Assessments at Level 9: \"Matrix Completion\" takes %d line(s) (%d px of room)" % [amc.get_line_count(), int(amc.size.x)])
	asm.queue_free()
	holder.queue_free()
	await get_tree().process_frame
	errs = errlog.take()
	OS.remove_logger(errlog)
	check(errs.is_empty(), "round 8 pages: no engine error %s" % [errs])


func _tiles_ok(page: Node) -> bool:
	## Every tile on the page: faded exactly when its game is locked, and no parent
	## between it and the page fades it a second time (mockup 2, note 3).
	for n in page.find_children("*", "GameTile", true, false):
		var t := n as GameTile
		if (t._painter != null) == Profile.is_unlocked(t.game):
			return false
		var p := t.get_parent()
		while p != null and p != page:
			if p is CanvasItem and (p as CanvasItem).modulate.a < 1.0:
				return false
			p = p.get_parent()
	return true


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
