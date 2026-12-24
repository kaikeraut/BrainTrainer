extends Control
## Profile (round 7, 14 Dec, mockup 1): the person playing, At a glance, then each
## unlocked skill with its assessment result in the game's own unit and how far
## the game's difficulty has gone. Locked skills fold into one line. Tapping a
## skill opens its page (ui/skill.tscn). Never compares with other people.
## Round 8 (15 Dec, mockup 3): each skill row shows its game's picture (Stroop's 3
## skills all show Stroop's). At a glance and the locked skills get none.
## Round 10 (16 Dec, user decisions): one row per game, titled with its main skill
## (targets.primary[0]) and "Also trains ..." for its other skills, so a game no longer
## shows the same numbers under several names. The row gives scores out of 1000, the
## same numbers as Reports: the score now (the average of the last 3 plays) and the
## starting point's score (the first assessment), instead of the game's own units.

var locked_open := false


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var col := UI.screen(self, "profile", 30)
	var b := SkillView.bias()
	var me := People.current_id
	var nm := People.name_of(me) if me != "" else str(Profile.player.get("display_name", "")).strip_edges()
	var head := UI.hbox(8)
	var avatar := RewardAvatar.current(108)
	head.add_child(avatar.tappable(_edit_photo) if me != "" else avatar)
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.label(nm if nm != "" else "Your profile", "Title", true))
	tv.add_child(LevelDisplay.caption())
	if me != "":
		var edit := UI.button("Change photo" if avatar.photo else "Add photo", "GhostButton", 44, _edit_photo)
		edit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		UI._with_icon(edit, "camera", UIStyle.MUTED)
		edit.custom_minimum_size.x = UIStyle.px(168)
		tv.add_child(edit)
	head.add_child(tv)
	col.add_child(head)
	var progress := UI.card(col)
	var level_row := UI.hbox()
	level_row.add_child(UI.label("Level %d" % Profile.level(), "Subheading", true))
	if People.is_owner(me):
		level_row.add_child(UI.label("Owner", "Small"))
	progress.add_child(level_row)
	progress.add_child(LevelDisplay.progress())
	progress.add_child(UI.divider())
	LevelDisplay.next_reward(progress, avatar.photo)
	Rewards.profile_card(self, col)
	var chips := UI.hbox(10)
	var sw := UI.button("Switch person", "Chip", 40, func(): UI.go_to(PeopleFlow.WHO))
	sw.custom_minimum_size.x = UIStyle.px(140)
	chips.add_child(sw)
	var ab := UI.button("Assessments", "Chip", 40, func():
		BackNav.assess_from = "res://ui/profile.tscn"
		UI.go_to("res://ui/assess.tscn"))
	ab.custom_minimum_size.x = UIStyle.px(124)
	chips.add_child(ab)
	col.add_child(chips)
	_breathing(col)
	col.add_child(UI.label("Each row is one game, named after the main skill it trains. Scores are out of 1000. Score now: the average of your last 3 plays. Starting point: the score of your first assessment. You're only compared with yourself, never with other people.", "Muted", true))

	var specs := Tasks.all()
	var scored := Tasks.scored()   # v2 item 2: with Word Recall, which has a score and a row but no assessment
	var tests := Store.read_all("assessments")
	var rows := Tasks.rows_in_band(tests)
	var runs := Store.read_all("task_runs")
	var by_run := Reports.trials_by_run(Store.read_all("trials")) if ScoreHistory.needs_answers(runs, tests) else {}
	_glance(col, specs, rows, runs, by_run, b)

	# unlocked games by group (the group of the main skill), inside a group in unlock order
	var ordered := SkillView.unlock_order(scored)
	for g in Tasks.skill_groups():
		var open: Array = ordered.filter(func(spec): return Profile.is_unlocked(spec.id) and (g["skills"] as Array).has(SkillView.first_skill(spec)))
		if open.is_empty():
			continue
		col.add_child(UI.label(str(g["name"]), "Eyebrow"))
		var card := UI.card(col, "Card", 14)
		for i in open.size():
			if i > 0:
				card.add_child(UI.divider())
			var spec: TaskSpec = open[i]
			var now := ScoreHistory.average_last(ScoreHistory.plays(spec, runs, by_run))
			var latest := ScoreHistory.latest_reassessment(spec, rows, tests, runs, by_run, b)
			card.add_child(_game_row(spec, rows, now, ScoreHistory.start_score(spec, tests, runs, by_run), b, latest))
	var locked: Array = ordered.filter(func(spec): return not Profile.is_unlocked(spec.id))
	if not locked.is_empty():
		_locked_line(col, locked)


func _edit_photo() -> void:
	UI.go_to("res://ui/photo.tscn")


func _breathing(col: VBoxContainer) -> void:
	var breaks := Breathing.this_week()
	var card := UI.card(col, "CardTight", 6)
	var heading := "Breathe this week"
	var value := Breathing.duration(Breathing.total(breaks))
	var row := UI.hbox(8)
	row.add_child(UI.icon("breathe", UIStyle.ACCENT, 20))
	row.add_child(UI.label(heading, "Body", true))
	row.add_child(UI.label(value, "Subheading"))
	if breaks.is_empty():
		card.add_child(row)
		return
	var history := UI.vbox(10)
	history.visible = false
	var arrow := UI.icon("chevron", UIStyle.MUTED, 18)
	row.add_child(arrow)
	card.add_child(UI.tap_area(row, func():
		history.visible = not history.visible
		arrow.kind = "chevron_down" if history.visible else "chevron"
		arrow.queue_redraw()
		if history.get_child_count() == 0:
			for entry in breaks:
				var date := SkillView.day_of(Time.get_unix_time_from_datetime_string(entry.day))
				history.add_child(_name_value("%s · %s" % [date, entry.pattern], Breathing.duration(entry.seconds))), 44))
	card.add_child(history)


func _glance(col: VBoxContainer, specs: Array, rows: Array, runs: Array, by_run: Dictionary, b: int) -> void:
	var card := UI.card(col, "Card", 6)
	card.add_child(UI.label("At a glance", "Subheading"))
	card.add_child(UI.label("From your score in each game: the average of your last 3 plays.", "Small", true))
	var g := SkillView.glance(ScoreHistory.skills(SkillView.unlock_order(Tasks.scored()), runs, by_run, {}, int(Time.get_unix_time_from_system())))
	if g["strongest"].is_empty():
		card.add_child(UI.spacer(4))
		card.add_child(UI.label("Shows once you've trained 2 games.", "Small", true))
	else:
		_glance_list(card, "Strongest here", UIStyle.ACCENT, g["strongest"])
		_glance_list(card, "Most room to grow", UIStyle.PROGRESS, g["room"])
	card.add_child(UI.spacer(6))
	var mi := _small_head("Most improved", UIStyle.MUTED)
	card.add_child(mi)
	var items := SkillView.most_improved(specs, rows)
	if not items.is_empty():
		for e in items:
			card.add_child(_name_value(_skill_title(e["skill"], e["task_id"]), str(e["text"])))
	else:
		var when := SkillView.next_due_all(specs, b)
		var text := "None has gone up yet." if SkillView.any_with_three(specs, rows) else "Shows once a skill has 3 assessments."
		if when == "now":
			text += " Some assessments are due now."
		elif when != "":
			text += " Your next assessments come %s." % when
		card.add_child(UI.label(text, "Small", true))


func _glance_list(card: VBoxContainer, title: String, color: Color, list: Array) -> void:
	card.add_child(UI.spacer(6))
	card.add_child(_small_head(title, color))
	for e in list:
		card.add_child(_name_value(_skill_title(e["skill"], e["task_id"]), str(int(e["score"]))))


static func _small_head(text: String, color: Color) -> Label:
	var l := UI.label(text, "Small")
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", UIStyle.bold_font())
	return l


static func _name_value(name: String, value: String) -> HBoxContainer:
	var row := UI.hbox(8)
	var a := UI.label(name, "Body", true)
	row.add_child(a)
	var v := UI.label(value, "Muted")
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(v)
	return row


static func _skill_title(sk: String, game_id: String) -> String:
	var title := Tasks.skill_name(sk)
	if game_id in ["listening", "reading", "names_faces", "flip_match", "shown_picture", "missing_picture"]:
		title += " · " + Tasks.get_spec(game_id).display_name
	return title


func _game_row(spec: TaskSpec, rows: Array, now: float, start: int, b: int, latest: String) -> Control:
	## [picture][main skill, its one line, "Also trains ...", the scores, difficulty reached][>]
	var sk := SkillView.first_skill(spec)
	var t := Tasks.skill_text(sk)
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.label(_skill_title(sk, spec.id), "Subheading", true))
	if not t.is_empty():
		v.add_child(UI.label(str(t["one_line"]), "Small", true))
	var also := also_trains(spec)
	if also != "":
		v.add_child(UI.label(also, "Small", true))
	var parts := int(Profile.series(spec.id).get("parts_done", 0))
	for st in SkillView.score_status(spec, rows, parts, now, start, b):
		var sl := UI.label(str(st["text"]), "Small", true)
		sl.add_theme_color_override("font_color", _status_color(str(st["kind"])))
		v.add_child(sl)
	if latest != "":
		v.add_child(UI.label("Latest reassessment · " + latest, "Small", true))
	if Profile.difficulty_state.has(spec.id):
		var reach := float(Profile.difficulty_state[spec.id]["reach"])
		var br := UI.hbox(12)
		var bar := UI.bar(reach, UIStyle.ACCENT, 6)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_stretch_ratio = 1.1
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		br.add_child(bar)
		var rl := UI.label("Difficulty reached %d%%" % int(round(reach * 100.0)), "Small", false, HORIZONTAL_ALIGNMENT_RIGHT)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(rl)
		v.add_child(br)
	else:
		v.add_child(UI.label("Difficulty reached: not trained yet", "Small", true))
	var row := UI.hbox(10)
	# round 8 (15 Dec, mockup 3): the game's picture on the left, at the top
	var pic := MarginContainer.new()
	pic.add_theme_constant_override("margin_top", UIStyle.px(1))
	pic.add_theme_constant_override("margin_right", UIStyle.px(2))
	pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	pic.add_child(GameTile.make(spec.id, 40))
	row.add_child(pic)
	row.add_child(v)
	var chev := UI.icon("chevron", UIStyle.MUTED, 18)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chev)
	return UI.tap_area(row, func(): _open_skill(sk, spec.id), 64)


static func also_trains(spec: TaskSpec) -> String:
	## "Also trains Numerical Comparison" for a game's other skills; "" when it has one.
	var names: Array = []
	for sk in (spec.data["targets"]["primary"] as Array).slice(1):
		names.append(Tasks.skill_name(str(sk)))
	return "Also trains %s" % SkillView.join_and(names) if not names.is_empty() else ""


static func _status_color(kind: String) -> Color:
	match kind:
		"none", "parts":
			return UIStyle.PROGRESS
	return UIStyle.TEXT


func _locked_line(col: VBoxContainer, locked: Array) -> void:
	var lo := 999
	var hi := 0
	for spec in locked:
		var lv := SessionPlanner.unlock_level(spec)
		lo = mini(lo, lv)
		hi = maxi(hi, lv)
	var n := locked.size()
	var text := "%d more skill%s unlock%s " % [n, "" if n == 1 else "s", "s" if n == 1 else ""]
	text += ("at Level %d" % lo) if lo == hi else "between Levels %d and %d" % [lo, hi]
	var card := UI.card(col, "Card", 10)
	var row := UI.hbox(10)
	row.add_child(UI.label(text, "Body", true))
	var chev := UI.icon("chevron_down" if locked_open else "chevron", UIStyle.MUTED, 18)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chev)
	var details := UI.vbox(10)
	details.visible = locked_open
	card.add_child(UI.tap_area(row, func():
		locked_open = not locked_open
		details.visible = locked_open
		chev.kind = "chevron_down" if locked_open else "chevron"
		chev.queue_redraw(), 44))
	card.add_child(details)
	for spec in locked:
		details.add_child(UI.divider())
		var r := UI.hbox(10)
		var sk := SkillView.first_skill(spec)
		var nl := UI.label(Tasks.skill_name(sk), "Body", true)
		r.add_child(nl)
		var gl := UI.label("%s · Level %d" % [spec.display_name, SessionPlanner.unlock_level(spec)], "Small")
		gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(gl)
		details.add_child(UI.tap_area(r, func(): _open_skill(sk, spec.id), 44))


func _open_skill(sk: String, game_id: String) -> void:
	BackNav.skill_game_id = game_id
	BackNav.skill_id = sk
	BackNav.skill_from = "res://ui/profile.tscn"
	UI.go_to("res://ui/skill.tscn")


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")
