extends Control
## Skill profile (frame 09; F3.5, F7): one card per skill group, each skill with
## its self-index (100 = your own baseline), a trend in words and its training
## reach. Assessments live one tap away. Never compares with other people.
## 13 Dec (people on one phone): the person playing heads the page, with Switch
## person next to Assessments.


func _ready() -> void:
	var col := UI.screen(self, "profile", 30)
	var go := func():
		BackNav.assess_from = "res://ui/profile.tscn"
		UI.go_to("res://ui/assess.tscn")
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
	var ab := UI.button("Assessments", "Chip", 40, go)
	ab.custom_minimum_size.x = UIStyle.px(124)
	chips.add_child(ab)
	col.add_child(chips)
	col.add_child(UI.label("100 is your own baseline. 15 points is one typical day-to-day swing. Nothing here compares you with other people.", "Muted", true))

	var profile := AbilityIndex.skill_profile(Tasks.all(), Profile.assessment_rows_with_partial())
	var groups := {}
	var order: Array = []
	for sk in Tasks.primary_skills():
		var parts := str(sk).split(".")
		var g := "%s.%s" % [parts[0], parts[1]] if parts.size() >= 2 else str(sk)
		if not groups.has(g):
			groups[g] = []
			order.append(g)
		groups[g].append(sk)
	order.sort_custom(func(a, b): return _key(a) < _key(b))
	for g in order:
		col.add_child(UI.label(Tasks.skill_name(g), "Eyebrow"))
		var card := UI.card(col, "Card", 16)
		var first := true
		for sk in groups[g]:
			if not first:
				card.add_child(UI.divider())
			first = false
			card.add_child(_skill_row(sk, profile))


func _skill_row(sk: String, profile: Dictionary) -> Control:
	var lock_level := 999
	for spec in Tasks.all():
		if spec.data["targets"]["primary"].has(sk):
			lock_level = mini(lock_level, SessionPlanner.unlock_level(spec))
	var locked := Profile.level() < lock_level
	var reach := 0.0
	for spec in Tasks.all():
		if spec.data["targets"]["primary"].has(sk) and Profile.difficulty_state.has(spec.id):
			reach = maxf(reach, float(Profile.difficulty_state[spec.id]["reach"]))
	var index := "—"
	var trend := "baseline needed"
	var tcol := UIStyle.PROGRESS
	if profile.has(sk):
		var p: Dictionary = profile[sk]
		index = str(int(round(float(p["index"]))))
		trend = "provisional"
		tcol = UIStyle.MUTED
		if int(p.get("n_assessments", 0)) >= 3:
			var tr := float(p["trend_per_week"])
			if absf(tr) < 0.5:
				trend = "steady"
			else:
				trend = "%s%d / week" % ["+" if tr > 0 else "-", int(round(absf(tr)))]
				tcol = UIStyle.ACCENT if tr > 0 else UIStyle.MUTED
		elif not p.get("provisional", true):
			trend = "steady"
	elif locked:
		trend = "unlocks at Level %d" % lock_level
		tcol = UIStyle.FAINT
	var row := UI.hbox(14)
	var big := UI.vbox(0)
	big.custom_minimum_size.x = UIStyle.px(64)
	big.add_child(UI.label(index, "StatValue", false, HORIZONTAL_ALIGNMENT_CENTER))
	big.add_child(UI.label("index", "Tiny", false, HORIZONTAL_ALIGNMENT_CENTER))
	row.add_child(big)
	var v := UI.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UI.hbox(8)
	top.add_child(UI.label(Tasks.skill_name(sk), "Subheading", true))
	var tl := UI.label(trend, "Small")
	tl.add_theme_color_override("font_color", tcol)
	top.add_child(tl)
	v.add_child(top)
	var br := UI.hbox(10)
	var b := UI.bar(reach, UIStyle.ACCENT, 6)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.add_child(b)
	br.add_child(UI.label("reach %d%%" % int(round(reach * 100.0)), "Small"))
	v.add_child(br)
	row.add_child(v)
	if locked and not profile.has(sk):
		row.modulate = Color(1, 1, 1, 0.55)
	return row


static func _key(id: String) -> String:
	var out := ""
	for p in id.split("."):
		out += p.pad_zeros(3) + "."
	return out


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")
