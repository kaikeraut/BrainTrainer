extends Control
## A skill's page (round 7, 14 Dec, mockup 2): Your numbers first (the starting
## point in the game's own unit, the next assessment, and Difficulty reached worked
## out from the game's own settings), then the approved texts: what it is, why it
## matters, where you use it, and which game checks and challenges it. No tab bar;
## back returns to Profile. A locked skill shows its texts and when it unlocks.


func _ready() -> void:
	var sk := BackNav.skill_id
	var spec := SkillView.game_of(sk)
	var t := Tasks.skill_text(sk)
	var b := SkillView.bias()
	var col := UI.screen(self, "", 24)

	var head := UI.hbox(12)
	var back := UI.button("", "IconButton", 44, go_back)
	back.custom_minimum_size = Vector2(UIStyle.px(44), UIStyle.px(44))
	back.add_child(UI.centered_icon("back", UIStyle.TEXT, 20))
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(back)
	var hv := UI.vbox(0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(UI.label(SkillView.group_name(sk), "Eyebrow"))
	hv.add_child(UI.label(Tasks.skill_name(sk), "Title", true))
	head.add_child(hv)
	col.add_child(head)
	if not t.is_empty():
		col.add_child(UI.label(str(t["one_line"]), "Muted", true))
	if spec == null:
		return
	col.add_child(_game_line(spec))

	_numbers(col, spec, b)
	if not t.is_empty():
		_text_card(col, "What it is", str(t["what"]))
		_text_card(col, "Why it matters", str(t["why"]))
		var wc := UI.card(col, "Card", 8)
		wc.add_child(UI.label("Where you use it", "Subheading"))
		for w in t["where"]:
			var r := UI.hbox(10)
			var dot := UI.label("•", "Body")
			dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			r.add_child(dot)
			r.add_child(UI.label(str(w), "Body", true))
			wc.add_child(r)
		var ac := UI.card(col, "Card", 8)
		ac.add_child(UI.label("In Avadhan", "Subheading"))
		ac.add_child(_rich(str(t["in_avadhan"]), spec.display_name))
	if Profile.is_unlocked(spec.id):
		var id := spec.id
		col.add_child(UI.primary("Play %s" % spec.display_name, func():
			Profile.pending_session = {"mode": "free_play", "task_id": id}
			UI.go_to("res://ui/session.tscn")))


static func _game_line(spec: TaskSpec) -> HBoxContainer:
	## Round 8 (15 Dec, mockup 3): a line of its own under the skill's name, with the
	## game's picture and name (next to the big title there isn't room).
	var row := UI.hbox(12)
	row.add_child(GameTile.make(spec.id, 40))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.label(spec.display_name, "Subheading", true))
	v.add_child(UI.label("The game for this skill", "Small", true))
	row.add_child(v)
	return row


func _numbers(col: VBoxContainer, spec: TaskSpec, b: int) -> void:
	var card := UI.card(col, "Card", 8)
	card.add_child(UI.label("Your numbers", "Subheading"))
	if not Profile.is_unlocked(spec.id):
		card.add_child(_pair("Unlocks at", "Level %d, with %s" % [SessionPlanner.unlock_level(spec), spec.display_name]))
		card.add_child(UI.label("You are at Level %d." % Profile.level(), "Small", true))
		return
	var rows := SkillView.own_rows(spec, Tasks.rows_in_band(Store.read_all("assessments")))
	var olds := Reports.old_starts(spec, Store.read_all("assessments"))
	if rows.is_empty():
		var parts := int(Profile.series(spec.id).get("parts_done", 0))
		if parts > 0:
			card.add_child(_pair("Starting point", "%d of %d parts done" % [parts, Profile.PARTS], UIStyle.PROGRESS))
			card.add_child(UI.label("Part %d comes first in your next session." % (parts + 1), "Small", true))
		else:
			card.add_child(_pair("Starting point", "not measured yet", UIStyle.PROGRESS))
			var how := "It has 3 short parts of about a minute, and each session starts with the next part."
			var first := "Your first assessment starts in your next session." if Profile.next_auto_part() == spec.id else "Your first assessment starts once the one before it is done."
			if not olds.is_empty():
				var change := SkillView.edition_change(spec)
				first = (change.substr(0, 1).to_upper() + change.substr(1) if str(spec.data["assessment"].get("edition", "")) != "" else "The game now uses the settings for your age") + ", so it needs a new starting point."
				if Profile.next_auto_part() == spec.id:
					first += " It starts in your next session."
			card.add_child(UI.label(first + " " + how, "Small", true))
	else:
		var start: Dictionary = rows[0]
		if rows.size() == 1:
			card.add_child(_pair("Starting point", PlainUnits.text(spec, float(start["raw_score"]))))
			card.add_child(UI.label(SkillView.start_detail(spec, start, b), "Small", true))
		else:
			var latest: Dictionary = rows[-1]
			var z := SkillView.z_change(spec, start, latest)
			var v := PlainUnits.verdict(z)
			card.add_child(_pair("Latest assessment", PlainUnits.VERDICT_WORDS[v], UIStyle.ACCENT if v == "better" else UIStyle.TEXT))
			card.add_child(UI.label(SkillView.latest_detail(spec, start, latest, b), "Small", true))
		var due := SkillView.due(spec.id, b)
		if due["has"]:
			card.add_child(UI.spacer(4))
			card.add_child(_pair("Next assessment", str(due["text"])))
			if rows.size() == 1:
				card.add_child(UI.label("It will say whether you are better than your start, about the same, or not as good.", "Small", true))

	card.add_child(UI.spacer(4))
	card.add_child(UI.divider())
	if not Profile.difficulty_state.has(spec.id):
		card.add_child(_pair("Difficulty reached", "not trained yet", UIStyle.MUTED, true))
		return
	var d: Dictionary = Profile.start_difficulty(spec, 0)
	card.add_child(_pair("Difficulty reached", "%d%%" % int(round(spec.composite(d) * 100.0)), UIStyle.TEXT, true))
	card.add_child(UI.bar(spec.composite(d), UIStyle.ACCENT, 6))
	card.add_child(UI.label("How far %s has moved from its easiest settings (0%%) to its hardest (100%%). It moves up when you get answers right, and back when you miss." % spec.display_name, "Small", true))
	card.add_child(UI.spacer(2))
	var th := UI.hbox(8)
	th.add_child(_cell("SETTING", "Tiny", true))
	th.add_child(_cell("YOURS", "Tiny", false, 70))
	th.add_child(_cell("SHARE", "Tiny", false, 56))
	card.add_child(th)
	for r in SkillView.settings_rows(spec, d):
		var row := UI.hbox(8)
		var lv := UI.vbox(0)
		lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lv.add_child(UI.label(str(r["label"]), "Body", true))
		var sub := str(r["range"]) + (" · " + str(r["weight_words"]) if str(r["weight_words"]) != "" else "")
		lv.add_child(UI.label(sub, "Tiny", true))
		row.add_child(lv)
		var y := _cell(str(r["yours"]), "Body", false, 70)
		row.add_child(y)
		var s := _cell("%d%%" % int(round(float(r["share"]) * 100.0)), "Body", false, 56)
		s.add_theme_color_override("font_color", UIStyle.ACCENT)
		s.add_theme_font_override("font", UIStyle.bold_font())
		row.add_child(s)
		card.add_child(row)
	card.add_child(UI.divider())
	card.add_child(UI.label(SkillView.formula(spec, d), "Small", true))
	var start_row: Dictionary = rows[0] if not rows.is_empty() else {}
	card.add_child(UI.label(SkillView.training_note(spec, d, start_row), "Small", true))


static func _pair(left: String, right: String, color: Color = UIStyle.TEXT, strong: bool = false) -> HBoxContainer:
	var row := UI.hbox(10)
	var l := UI.label(left, "Subheading" if strong else "Muted")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var r := UI.label(right, "Subheading", false, HORIZONTAL_ALIGNMENT_RIGHT)
	r.add_theme_color_override("font_color", color)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(r)
	return row


static func _cell(text: String, variation: String, expand: bool, width: float = 0.0) -> Label:
	var l := UI.label(text, variation, false, HORIZONTAL_ALIGNMENT_LEFT if expand else HORIZONTAL_ALIGNMENT_RIGHT)
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		l.custom_minimum_size.x = UIStyle.px(width)
	l.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return l


static func _text_card(col: VBoxContainer, title: String, text: String) -> void:
	var c := UI.card(col, "Card", 8)
	c.add_child(UI.label(title, "Subheading"))
	c.add_child(UI.label(text, "Body", true))


static func _rich(text: String, bold: String) -> RichTextLabel:
	## Body text with the game's name in bold ("Spatial Span checks and challenges ...").
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", UIStyle.regular_font())
	r.add_theme_font_override("bold_font", UIStyle.bold_font())
	r.add_theme_font_size_override("normal_font_size", UIStyle.px(15))
	r.add_theme_font_size_override("bold_font_size", UIStyle.px(15))
	r.add_theme_color_override("default_color", UIStyle.TEXT)
	var safe := text.replace("[", "[lb]")
	r.text = safe.replace(bold, "[b]%s[/b]" % bold) if bold != "" else safe
	return r


func go_back() -> void:
	UI.go_to("res://ui/profile.tscn")
