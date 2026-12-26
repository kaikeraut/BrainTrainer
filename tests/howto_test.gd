extends Node
## Round 8 headless test (15 Dec): the how-to-play cards. Every game in the
## manifest has 4 cards with words, {steps} is filled ("1 square back"), every
## picture builds and draws without errors at the agreed size, the cards page
## steps through Back, Next and Got it (Skip only when shown again), and each
## person's "seen" flags are saved and loaded with their other state. On a real
## game screen the cards come before the rules page the first time, and the rules
## page's "How to play" shows them again (with Skip).
## Run: godot --headless --path . res://tests/howto_test.tscn

const ErrorLog = preload("res://tests/error_log.gd")
const OLD_WORDS := "\\b(tasks?|trials?|baselines?|check-ups?|checkups?|index|calibration|reach)\\b"

var failures: Array[String] = []
var errlog := ErrorLog.new()
var old_re := RegEx.new()
var ids: Array = []
var dirs: Array[String] = []


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	old_re.compile("(?i)" + OLD_WORDS)
	OS.add_logger(errlog)
	_run.call_deferred()


func _run() -> void:
	var t := int(Time.get_unix_time_from_system())
	dirs = ["user://test_howto_%d" % t, "user://test_howto_%d_b" % t, "user://test_howto_%d_c" % t]
	Store.set_base_dir(dirs[0])
	Profile.reset_for_test()
	var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/manifest.json"))
	ids = (manifest.get("tasks", []) + manifest.get("daily", []) + manifest.get("standalone", [])) if manifest is Dictionary else []
	check(ids.size() == 34 and ids.has("names_faces") and ids.has("shown_picture") and ids.has("missing_picture"), "the manifest lists 34 games with cards including both picture games")
	errlog.take()
	_test_words()
	await _test_pictures()
	await _test_cards()
	_test_seen_flags()
	await _test_rules_page()
	var errs := errlog.take()
	check(errs.is_empty(), "no engine or script errors%s" % ("" if errs.is_empty() else ": " + "; ".join(PackedStringArray(errs.slice(0, 5)))))
	_clean_up()
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _test_words() -> void:
	var data = JSON.parse_string(FileAccess.get_file_as_string(HowToCards.WORDS_PATH))
	check(data is Dictionary and data.get("games") is Dictionary, "data/howto_cards.json reads")
	var games: Dictionary = data.get("games", {}) if data is Dictionary else {}
	check(games.size() == ids.size(), "the words file has exactly the manifest's games (%d)" % games.size())
	for id in ids:
		var raw: Array = games.get(id, [])
		check(raw.size() == 4, "%s: 4 cards in the words file" % id)
		check(HowToCards.has_cards(id), "%s: has_cards" % id)
		var w := HowToCards.words(id)
		var all_ok := w.size() == 4
		for s in w:
			all_ok = all_ok and s.strip_edges().length() > 10 and not s.contains("{") and not s.contains("}")
		check(all_ok, "%s: 4 cards, each with words, nothing left to fill" % id)
		var old := ""
		for s in w:
			var m := old_re.search(s)
			if m:
				old = m.get_string()
		check(old == "", "%s: plain words, no \"%s\"" % [id, old])
	# Dual N-Back follows the player's steps (mockup 6, note 6)
	var d2 := HowToCards.words("dual_nback")
	check(d2[1].begins_with("Look 2 squares back.") and d2[2].contains("as 2 squares back?"), "Dual N-Back starts at 2: \"Look 2 squares back\"")
	var d1 := HowToCards.words("dual_nback", {"steps": 1})
	check(d1[1].begins_with("Look 1 square back.") and d1[2].contains("as 1 square back?"), "1 step: \"Look 1 square back\", \"as 1 square back?\"")
	var d3 := HowToCards.words("dual_nback", {"steps": 3})
	check(d3[1].begins_with("Look 3 squares back.") and d3[2].contains("as 3 squares back?"), "3 steps: \"Look 3 squares back\"")
	check(HowToCards.fill("{steps} steps back", {"steps": 1}) == "1 step back" and HowToCards.fill("{steps} back", {"steps": 1}) == "1 back", "fill: only the word after {steps} loses its s")
	check(HowToCards.words("dual_task")[1] == "Is the letter a vowel: A, E, I, O or U? Tap LETTER.", "words as in mockup 7")
	check(HowToCards.words("flanker_search")[1] == "The middle arrow points right, so tap RIGHT >.", "words as in mockup 9")


func _test_pictures() -> void:
	var stage := Control.new()   # a card's inside on a 390 px phone: 316 px wide
	stage.size = Vector2(UIStyle.px(316), UIStyle.px(400))
	stage.theme = UIStyle.theme()   # this scene's root is a Node: the window's theme stops there
	add_child(stage)
	var bad_size: Array = []
	var not_quiet: Array = []
	var words_in_pics := ""
	var drawn := 0
	var made := 0
	var cases: Array = []
	for id in ids:
		for i in 4:
			cases.append([id, i, {}])
	for s in [1, 3, 4, 5]:
		for i in range(1, 4):
			cases.append(["dual_nback", i, {"steps": s}])
	for c in cases:
		var pic := HowToPictures.make(c[0], c[1], c[2])
		made += 1
		if pic == null or pic.custom_minimum_size.y < UIStyle.px(HowToPictures.HEIGHT) or pic.size_flags_horizontal != Control.SIZE_EXPAND_FILL:
			bad_size.append("%s %d" % [c[0], c[1]])
			continue
		var box := VBoxContainer.new()
		box.size = stage.size
		box.add_child(pic)
		stage.add_child(box)
		var counter := [0]
		for n in [pic] + pic.find_children("*", "Control", true, false):
			(n as Control).draw.connect(func(): counter[0] += 1)
			if (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				not_quiet.append("%s %d %s" % [c[0], c[1], n.name])
			if n is Label:
				var m := old_re.search((n as Label).text)
				if m:
					words_in_pics += " " + m.get_string()
		await get_tree().process_frame
		await get_tree().process_frame
		if counter[0] > 0:
			drawn += 1
		if int(pic.size.y) != int(pic.custom_minimum_size.y):
			bad_size.append("%s %d is %d px tall" % [c[0], c[1], int(pic.size.y)])
		for part in pic.get_children():
			if part is Control and (part as Control).get_combined_minimum_size().y > pic.size.y + 1.0:
				bad_size.append("%s %d: its parts need %d px" % [c[0], c[1], int((part as Control).get_combined_minimum_size().y)])
		box.queue_free()
	check(made == cases.size(), "%d pictures made (17 games x 4, and Dual N-Back at 1, 3, 4, 5 steps)" % made)
	check(bad_size.is_empty(), "every picture fills the width, is at least %d px tall and its parts fit%s" % [UIStyle.px(HowToPictures.HEIGHT), "" if bad_size.is_empty() else ": " + ", ".join(PackedStringArray(bad_size))])
	var dt := HowToPictures.make("dual_task", 1)
	check(int(dt.custom_minimum_size.y) == UIStyle.px(260), "Dual Task cards 2 to 4: 260 tall, as mockup 7 draws them")
	dt.free()
	check(drawn == cases.size(), "every picture drew (%d of %d)" % [drawn, cases.size()])
	check(not_quiet.is_empty(), "pictures take no taps%s" % ("" if not_quiet.is_empty() else ": " + ", ".join(PackedStringArray(not_quiet.slice(0, 5)))))
	check(words_in_pics == "", "plain words in the pictures%s" % words_in_pics)
	for id in ["dual_nback", "dual_task", "choice_reaction", "spatial_span"]:
		check(HowToPictures.has_picture(id), "%s has its own pictures" % id)
	var errs := errlog.take()
	check(errs.is_empty(), "pictures: no errors%s" % ("" if errs.is_empty() else ": " + "; ".join(PackedStringArray(errs.slice(0, 5)))))
	stage.queue_free()


func _test_cards() -> void:
	# the page area on a 720 x 1280 screen, under the session's top bar
	var area := Control.new()
	area.size = Vector2(720, 1280 - UIStyle.px(110))
	area.theme = UIStyle.theme()
	add_child(area)
	var c := HowToCards.new("dual_nback", {"steps": 2}, true)
	area.add_child(c)
	await get_tree().process_frame
	await get_tree().process_frame
	var ended := [0]
	c.finished.connect(func(): ended[0] += 1)
	check(c._skip == null, "first showing: no Skip (mockup 6, choice B)")
	check(c._eyebrow.text == "How to play · 1 of 4", "card 1: \"How to play · 1 of 4\"")
	check(c._back.modulate.a == 0.0 and c._back.disabled, "card 1: Back keeps its place, not shown")
	check(c._next.text == "Next", "card 1: Next")
	check(c._caption.text == HowToCards.words("dual_nback")[0], "card 1: its words")
	var title := ""
	for l in c.find_children("*", "Label", true, false):
		if (l as Label).theme_type_variation == "Title":
			title = (l as Label).text
	check(title == "Dual N-Back", "the game's name")
	c._next.pressed.emit()
	check(c._eyebrow.text == "How to play · 2 of 4" and c._back.modulate.a == 1.0 and not c._back.disabled, "Next: card 2, Back shown")
	check(c._caption.text.begins_with("Look 2 squares back."), "card 2: \"Look 2 squares back\"")
	c._back.pressed.emit()
	check(c.index == 0 and c._eyebrow.text == "How to play · 1 of 4", "Back: card 1 again")
	for i in 3:
		c._next.pressed.emit()
	check(c.index == 3 and c._next.text == "Got it" and c._eyebrow.text == "How to play · 4 of 4", "card 4: Got it")
	check(ended[0] == 0, "nothing ends before Got it")
	c._next.pressed.emit()
	c._next.pressed.emit()
	check(ended[0] == 1 and not c.skipped, "Got it: finished, once")
	c.queue_free()

	var again := HowToCards.new("dual_task", {}, false)
	area.add_child(again)
	await get_tree().process_frame
	var ended2 := [0]
	again.finished.connect(func(): ended2[0] += 1)
	check(again._skip != null and again._skip.text == "Skip", "shown again: Skip")
	again._skip.pressed.emit()
	check(ended2[0] == 1 and again.skipped, "Skip: finished")
	again.queue_free()

	# every game builds; how much fits on a 16:9 screen (information, not a check)
	var tall: Array = []
	for id in ids:
		var g := HowToCards.new(str(id), {}, true)
		area.add_child(g)
		for i in 4:
			await get_tree().process_frame
			await get_tree().process_frame
			var content: Control = g._scroll.get_child(0)
			var over := int(content.get_combined_minimum_size().y - g._scroll.size.y)
			if over > 0:
				tall.append("%s %d (+%d px)" % [id, i + 1, over])
			if i < 3:
				g._next.pressed.emit()
		g.queue_free()
	print("info cards that scroll on a 720 x 1280 screen: %s" % ("none" if tall.is_empty() else ", ".join(PackedStringArray(tall))))
	area.queue_free()
	var errs := errlog.take()
	check(errs.is_empty(), "cards page: no errors%s" % ("" if errs.is_empty() else ": " + "; ".join(PackedStringArray(errs.slice(0, 5)))))


func _test_seen_flags() -> void:
	check(not Profile.howto_seen("dual_nback"), "a new person has seen no cards")
	Profile.mark_howto_seen("dual_nback")
	check(Profile.howto_seen("dual_nback") and not Profile.howto_seen("dual_task"), "mark_howto_seen: that game only")
	var saved := Store.load_json("state")
	check((saved.get("howto_seen", {}) as Dictionary).has("dual_nback"), "saved in the person's state")
	var when := str(Profile.howto_seen_at["dual_nback"])
	Profile.reset_for_test()   # forget, then load the person's state again
	check(Profile.howto_seen("dual_nback") and not Profile.howto_seen("dual_task"), "loaded again with the person's state")
	Profile.mark_howto_seen("dual_nback")
	check(str(Profile.howto_seen_at["dual_nback"]) == when, "seeing them again keeps the first time")
	Store.set_base_dir(dirs[1])   # someone else on the same phone
	Profile.reload()
	check(not Profile.howto_seen("dual_nback"), "another person: not seen")
	Store.set_base_dir(dirs[0])
	Profile.reload()
	check(Profile.howto_seen("dual_nback"), "back to the first person: seen")


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _test_rules_page() -> void:
	## Round 8 (mockup 6) on Dual N-Back's real screen, for a new person: the cards
	## first (no Skip, your number of steps), then the rules with "How to play";
	## that shows the cards again with Skip; the next time goes straight to the rules.
	Store.set_base_dir(dirs[2])
	Profile.reload()
	HowToCards.auto = true
	var host := Control.new()
	host.size = Vector2(720, 1280 - UIStyle.px(110))
	host.theme = UIStyle.theme()
	add_child(host)
	var spec: TaskSpec = Tasks.get_spec("dual_nback")
	var pd: Dictionary = spec.default_presentation()
	var pres: PresentationBase = load(str(pd["scene"])).instantiate()
	host.add_child(pres)
	pres.setup(spec, pd.get("params", {}))
	pres.context["steps"] = 3
	var done := [0]
	var rules := func():
		await pres.show_instructions(TaskRunner.instructions_text(spec, true, {"n": 3}), true)
		done[0] += 1
	rules.call()
	await _frames(3)
	var hc: HowToCards = pres.howto
	check(hc != null and hc._skip == null and hc._eyebrow.text == "How to play · 1 of 4" and not pres.overlay.visible, "rules page: the first time, the cards come first, without Skip")
	check(hc != null and hc._words[1].begins_with("Look 3 squares back."), "rules page: the cards use your number of steps (3)")
	if hc == null:
		host.queue_free()
		return
	for i in 4:
		hc._next.pressed.emit()
	await _frames(2)
	check(pres.howto == null and pres.overlay.visible and pres.howto_button.visible and pres.howto_button.text == "How to play" and Profile.howto_seen("dual_nback"), "rules page: after Got it, the rules with How to play; the cards count as seen")
	check(pres.howto_button.get_index() == pres.overlay_button.get_index() - 1, "rules page: How to play sits right above Start")
	pres.howto_button.pressed.emit()
	await _frames(2)
	hc = pres.howto
	check(hc != null and hc._skip != null and hc.get_index() > pres.overlay.get_index(), "How to play: the cards again, over the rules, with Skip")
	if hc != null:
		hc._skip.pressed.emit()
	await _frames(2)
	check(pres.howto == null and pres.overlay.visible and done[0] == 0, "Skip: back on the rules page, still waiting for Start")
	pres.overlay_button.pressed.emit()
	await _frames(2)
	check(done[0] == 1 and not pres.howto_button.visible, "Start goes on to the game")
	rules.call()
	await _frames(3)
	check(pres.howto == null and pres.overlay.visible and pres.howto_button.visible, "the next time: straight to the rules page, How to play still there")
	pres.overlay_button.pressed.emit()
	await _frames(2)
	check(done[0] == 2, "...and Start goes on")
	host.queue_free()
	await _frames(1)


func _clean_up() -> void:
	## Only this test's own folders.
	for d in dirs:
		Store.set_base_dir(d)
		Store.erase_all()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(d))
	Store.set_base_dir("")
