extends Control
## A skill's page (round 7, 14 Dec, mockup 2; round 9, 16 Dec): Difficulty reached first,
## with one plain line for each way the game gets harder ("Use plain lines"), then the
## game's score and difficulty by day, week or month (one switch for both graphs; the score
## graph's dashed line is the starting point, the first assessment's score), then the
## approved texts: what it is, why it matters, where you use it, and which game checks and
## challenges it. No tab bar; back returns to Profile, or to Reports when Your skills opened
## it. A locked skill shows its texts and when it unlocks.
## v2 item 3 (18 Dec): Pair Review's page also shows "Your pairs" (kept, still learning, the
## pairs kept), and once today's play is done, "Done for today · back tomorrow" in place of Play.

const VIEWS := ["day", "week", "month"]

var view := 0          # the graphs' period: 0 day, 1 week, 2 month
var _plays: Array = []
var _start := -1       # the starting point's score, -1 before the first assessment
var _start_label := "Test: %d"   # v2 item 2: Word Recall's starting point is its first play
var _b := 0
var _cap: Label
var _score_chart       # UICharts.TrendChart
var _reach_chart       # UICharts.TrendChart


func _ready() -> void:
	var sk := BackNav.skill_id
	var spec := SkillView.game_of(sk, BackNav.skill_game_id)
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
	if Tasks.is_daily(spec.id) and Profile.is_unlocked(spec.id):
		PairReviewPanel.pairs_card(col)

	_numbers(col, spec)
	if Profile.is_unlocked(spec.id):
		_progress(col, spec, b)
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
	if Tasks.is_session_only(spec.id):   # v2 item 2: Word Recall has no game of its own to start
		col.add_child(UI.label("You play it in every Start session.", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
	elif Tasks.is_daily(spec.id) and Profile.is_unlocked(spec.id) and not PairReview.playable():
		var done := UI.hbox(6)   # v2 item 3: once a day
		done.alignment = BoxContainer.ALIGNMENT_CENTER
		var ic := UI.icon("check", UIStyle.FAINT, 16)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		done.add_child(ic)
		done.add_child(UI.label(PairReview.today_line(), "Muted", true))
		col.add_child(done)
	elif Profile.is_unlocked(spec.id):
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


func _numbers(col: VBoxContainer, spec: TaskSpec) -> void:
	var card := UI.card(col, "Card", 8)
	if not Profile.is_unlocked(spec.id):
		card.add_child(UI.label("Your numbers", "Subheading"))
		card.add_child(_pair("Unlocks at", "Level %d, with %s" % [SessionPlanner.unlock_level(spec), spec.display_name]))
		card.add_child(UI.label("You are at Level %d." % Profile.level(), "Small", true))
		return
	if not Profile.difficulty_state.has(spec.id):
		card.add_child(_pair("Difficulty reached", "not trained yet", UIStyle.MUTED, true))
		return
	var d: Dictionary = Profile.start_difficulty(spec, 0)
	card.add_child(_pair("Difficulty reached", "%d%%" % int(round(spec.composite(d) * 100.0)), UIStyle.TEXT, true))
	card.add_child(UI.bar(spec.composite(d), UIStyle.ACCENT, 6))
	card.add_child(UI.label("How far %s has moved from its easiest settings (0%%) to its hardest (100%%). It moves up when you get answers right, and back when you miss." % spec.display_name, "Small", true))
	for line in SkillView.harder_lines(spec, d):
		var v := UI.vbox(0)
		v.add_child(UI.label(str(line["title"]), "Body", true))
		v.add_child(UI.label(str(line["now"]), "Small", true))
		card.add_child(v)


# ---- Score and difficulty by day, week or month (round 9, 16 Dec) ----

func _progress(col: VBoxContainer, spec: TaskSpec, b: int) -> void:
	var runs := Store.read_all("task_runs").filter(func(r): return str(r.get("task_id", "")) == spec.id)
	var tests := Store.read_all("assessments")
	var by_run := {}
	if ScoreHistory.needs_answers(runs, tests.filter(func(a): return str(a.get("task_id", "")) == spec.id)):
		by_run = Reports.trials_by_run(Store.read_all("trials"))
	_plays = ScoreHistory.plays(spec, runs, by_run)
	_start = ScoreHistory.start_score(spec, tests, runs, by_run)
	_start_label = "First play: %d" if not spec.data.has("assessment") else "Test: %d"   # Word Recall, Pair Review
	_b = b
	var card := UI.card(col, "Card", 8)
	if _plays.is_empty():
		card.add_child(UI.label("Score", "Subheading"))
		card.add_child(UI.label("Your score and difficulty show here once you play %s." % spec.display_name, "Small", true))
		return
	card.add_child(UI.segmented(["Day", "Week", "Month"], view, _on_view, 36))
	_cap = UI.label("", "Small", true)
	card.add_child(_cap)
	card.add_child(_chart_title("Score"))
	_score_chart = UICharts.TrendChart.new()
	card.add_child(_score_chart)
	card.add_child(_chart_title("Difficulty reached"))
	_reach_chart = UICharts.TrendChart.new()
	card.add_child(_reach_chart)
	_fill()


func _on_view(i: int) -> void:
	view = i
	_fill()


func _fill() -> void:
	## Both graphs for the chosen period: one dot per day, week or month, the average of its plays.
	var kind: String = VIEWS[view]
	var dots := ScoreHistory.buckets(_plays, kind, _b)
	_cap.text = "Each dot is the average of that %s's plays." % kind
	var labels: Array = dots.map(func(e): return str(e["label"]))
	var scores: Array = dots.map(func(e): return float(e["score"]))
	var reaches: Array = dots.map(func(e): return float(e["reach"]) * 100.0)
	var axis_vals := scores.duplicate()
	if _start >= 0:
		axis_vals.append(float(_start))
	_set_chart(_score_chart, scores, labels, ScoreHistory.axis(axis_vals, 100.0, float(PlayScore.MAX_SCORE)), "", float(_start), (_start_label % _start) if _start >= 0 else "")
	_set_chart(_reach_chart, reaches, labels, ScoreHistory.axis(reaches, 10.0, 100.0), "%", -1.0, "")


static func _set_chart(c, vals: Array, labels: Array, ticks: Array, unit: String, ref: float, ref_label: String) -> void:
	var pts: Array = []
	for i in vals.size():
		pts.append({"v": float(vals[i]), "label": str(labels[i])})
	c.points = pts
	c.ticks = ticks.map(func(t): return {"v": float(t), "label": str(int(round(float(t)))) + unit})
	c.ref_v = ref
	c.ref_label = ref_label
	c.queue_redraw()


static func _chart_title(text: String) -> Label:
	var l := UI.label(text, "Body")
	l.add_theme_font_override("font", UIStyle.bold_font())
	return l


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
	UI.go_to(BackNav.skill_from)   # Profile, or Reports when opened from Your skills (round 9)
