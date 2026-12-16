extends Control
## Profile (round 7, 14 Dec, mockup 1): the person playing, At a glance, then each
## unlocked skill with its assessment result in the game's own unit and how far
## the game's difficulty has gone. Locked skills fold into one line. Tapping a
## skill opens its page (ui/skill.tscn). Never compares with other people.
## Round 8 (15 Dec, mockup 3): each skill row shows its game's picture (Stroop's 3
## skills all show Stroop's). At a glance and the locked skills get none.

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
	var head := UI.hbox(14)
	head.add_child(UI.avatar(nm, People.color_of(me), 56))
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.label(nm if nm != "" else "Your profile", "Title", true))
	tv.add_child(UI.label(("Owner · " if People.is_owner(me) else "") + "Level %d" % Profile.level(), "Small"))
	head.add_child(tv)
	col.add_child(head)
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
	col.add_child(UI.label("A game checks and challenges each skill. Your starting point is your first assessment result in that game. Later assessments are compared with it, never with other people.", "Muted", true))

	var specs := Tasks.all()
	var rows := Tasks.rows_in_band(Store.read_all("assessments"))
	_glance(col, specs, rows, b)

	# unlocked skills by group; inside a group in unlock order, then the game's own order
	var ordered := SkillView.unlock_order(specs)
	var locked: Array = []
	for g in Tasks.skill_groups():
		var open: Array = []
		for spec in ordered:
			for sk in spec.data["targets"]["primary"]:
				if not (g["skills"] as Array).has(sk):
					continue
				if Profile.is_unlocked(spec.id):
					open.append([str(sk), spec])
		if open.is_empty():
			continue
		col.add_child(UI.label(str(g["name"]), "Eyebrow"))
		var card := UI.card(col, "Card", 14)
		for i in open.size():
			if i > 0:
				card.add_child(UI.divider())
			card.add_child(_skill_row(open[i][0], open[i][1], rows, b))
	for spec in ordered:
		if not Profile.is_unlocked(spec.id):
			for sk in spec.data["targets"]["primary"]:
				locked.append([str(sk), spec])
	if not locked.is_empty():
		_locked_line(col, locked)


func _glance(col: VBoxContainer, specs: Array, rows: Array, b: int) -> void:
	var card := UI.card(col, "Card", 6)
	card.add_child(UI.label("At a glance", "Subheading"))
	card.add_child(UI.label("From your score in each game: the average of your last 3 plays.", "Small", true))
	var runs := Store.read_all("task_runs")
	var by_run := Reports.trials_by_run(Store.read_all("trials")) if ScoreHistory.needs_answers(runs, []) else {}
	var g := SkillView.glance(ScoreHistory.skills(SkillView.unlock_order(specs), runs, by_run, {}, int(Time.get_unix_time_from_system())))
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
			card.add_child(_name_value(Tasks.skill_name(e["skill"]), str(e["text"])))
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
		card.add_child(_name_value(Tasks.skill_name(e["skill"]), str(int(e["score"]))))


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


func _skill_row(sk: String, spec: TaskSpec, rows: Array, b: int) -> Control:
	var t := Tasks.skill_text(sk)
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.label(Tasks.skill_name(sk), "Subheading", true))
	if not t.is_empty():
		v.add_child(UI.label(str(t["one_line"]), "Small", true))
	var parts := int(Profile.series(spec.id).get("parts_done", 0))
	var st := SkillView.row_status(spec, rows, parts, b)
	var sl := UI.label(str(st["text"]), "Small", true)
	sl.add_theme_color_override("font_color", _status_color(str(st["kind"])))
	v.add_child(sl)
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
	return UI.tap_area(row, func(): _open_skill(sk), 64)


static func _status_color(kind: String) -> Color:
	match kind:
		"none", "parts":
			return UIStyle.PROGRESS
		"start":
			return UIStyle.TEXT
		"better":
			return UIStyle.ACCENT
	return UIStyle.MUTED


func _locked_line(col: VBoxContainer, locked: Array) -> void:
	var lo := 999
	var hi := 0
	for e in locked:
		var lv := SessionPlanner.unlock_level(e[1])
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
	card.add_child(UI.tap_area(row, func():
		locked_open = not locked_open
		_build.call_deferred(), 44))
	if not locked_open:
		return
	for e in locked:
		card.add_child(UI.divider())
		var r := UI.hbox(10)
		var nl := UI.label(Tasks.skill_name(e[0]), "Body", true)
		r.add_child(nl)
		var gl := UI.label("%s · Level %d" % [e[1].display_name, SessionPlanner.unlock_level(e[1])], "Small")
		gl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(gl)
		var sk := str(e[0])
		card.add_child(UI.tap_area(r, func(): _open_skill(sk), 44))


func _open_skill(sk: String) -> void:
	BackNav.skill_id = sk
	BackNav.skill_from = "res://ui/profile.tscn"
	UI.go_to("res://ui/skill.tscn")


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")
