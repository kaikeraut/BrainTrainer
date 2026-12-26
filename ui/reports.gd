extends Control
## Reports (round 7, 14 Dec; round 9, 16 Dec): Your skills on top (one bar per game played:
## its score, the average of its last 3 plays, with the difficulty reached beside it and an
## arrow for the change since 2 weeks ago; tap a game for its page), Practise next, minutes
## on screen by day or week, how you felt at Home's check-in (sketch A: two charts), and
## whether feeling sure went with being right. Compared only with yourself. The per-game
## cards moved to each game's page as two graphs (round 9, "Move them").

var range_all := false


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var col := UI.screen(self, "reports", 30)
	var b := SkillView.bias()
	col.add_child(UI.label("Reports", "Title"))
	col.add_child(UI.label("Your games, your time and how you felt, compared only with yourself.", "Muted", true))

	var runs := Store.read_all("task_runs")
	var trials := Store.read_all("trials")
	var by_run := Reports.trials_by_run(trials)
	_weekly(col, runs, trials, b)
	_skills(col, runs, by_run)
	_reassessments(col, runs, by_run, b)
	_minutes(col, runs, trials, b)
	_felt(col, b)

	var mode_of := {}
	for r in runs:
		mode_of[str(r.get("id", ""))] = r
	var training: Array = []
	for t in trials:
		var run: Dictionary = mode_of.get(str(t.get("task_run_id", "")), {})
		if not run.is_empty() and str(run.get("mode", "training")) == "training":
			t["_task_id"] = str(run["task_id"])
			training.append(t)
	_sure(col, training)


# ---- Your skills and Practise next (round 9, 16 Dec) ----

func _reassessments(col: VBoxContainer, runs: Array, by_run: Dictionary, bias: int) -> void:
	var tests := Store.read_all("assessments")
	var current := Tasks.rows_in_band(tests)
	var card: VBoxContainer
	for spec in SkillView.unlock_order(Tasks.all()):
		var latest := ScoreHistory.latest_reassessment(spec, current, tests, runs, by_run, bias)
		if latest == "":
			continue
		if card == null:
			card = UI.card(col, "Card", 8)
			card.add_child(UI.label("Latest reassessments", "Subheading"))
			card.add_child(UI.label("These results are separate from your recent play averages.", "Small", true))
		else:
			card.add_child(UI.divider())
		var row := UI.vbox(3)
		row.add_child(UI.label(spec.display_name, "Body", true))
		row.add_child(UI.label(latest, "Small", true))
		card.add_child(UI.tap_area(row, _open_game.bind(SkillView.first_skill(spec), spec.id), 48))


func _skills(col: VBoxContainer, runs: Array, by_run: Dictionary) -> void:
	var card := UI.card(col, "Card", 8)
	card.add_child(UI.label("Your skills", "Subheading"))
	var reach_of := {}
	for spec in Tasks.all():
		if Profile.difficulty_state.has(spec.id):
			reach_of[spec.id] = spec.composite(Profile.start_difficulty(spec, 0))
	var rows := ScoreHistory.skills(SkillView.unlock_order(Tasks.scored()), runs, by_run, reach_of, int(Time.get_unix_time_from_system()))
	if rows.is_empty():
		card.add_child(UI.label("Play a game to see your score here.", "Small", true))
		return
	card.add_child(UI.label("Score out of 1000: the average of your last 3 plays. Difficulty reached beside it. Arrows: since 2 weeks ago. Tap a game to see more.", "Small", true))
	for r in rows:
		card.add_child(_skill_row(r))
	var playable := rows.filter(func(r): return not Tasks.is_session_only((r["spec"] as TaskSpec).id) and not Tasks.is_daily((r["spec"] as TaskSpec).id))   # v2 item 2: Word Recall is played only in Start sessions; v2 item 3: Pair Review once a day
	if playable.size() >= 2:
		var low: TaskSpec = playable[-1]["spec"]
		var pc := UI.card(col, "Card", 4)
		pc.add_child(UI.label("Practise next", "Small"))
		pc.add_child(UI.label(low.display_name, "Subheading", true))
		pc.add_child(UI.label("Your lowest score right now.", "Small", true))


## The arrow beside a bar: [icon, colour] for each trend.
const TREND_ICON := {"up": ["trend_up", UIStyle.SUCCESS], "down": ["trend_down", UIStyle.PROGRESS], "same": ["trend_same", UIStyle.MUTED]}


func _skill_row(r: Dictionary) -> Button:
	var spec: TaskSpec = r["spec"]
	var v := UI.vbox(4)
	var top := UI.hbox(8)
	var name_l := UI.label(spec.display_name, "Body")
	name_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name_l)
	if str(r["tag"]) != "":
		var well := str(r["tag"]) == "well"
		top.add_child(_tag("Going well" if well else "Practise more", UIStyle.ACCENT if well else UIStyle.PROGRESS, UIStyle.ACCENT_DIM if well else UIStyle.PROGRESS_DIM))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	var chev := UI.icon("chevron", UIStyle.FAINT, 16)
	chev.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(chev)
	v.add_child(top)
	var line := UI.hbox(8)
	var bar := UI.bar(clampf(float(r["score"]) / float(PlayScore.MAX_SCORE), 0.0, 1.0), UIStyle.ACCENT, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(bar)
	var sc := UI.label(str(int(round(float(r["score"])))), "Body", false, HORIZONTAL_ALIGNMENT_RIGHT)
	sc.add_theme_font_override("font", UIStyle.bold_font())
	sc.custom_minimum_size.x = UIStyle.px(36)
	line.add_child(sc)
	var pc := UI.label("%d%%" % int(round(float(r["reach"]) * 100.0)), "Small", false, HORIZONTAL_ALIGNMENT_RIGHT)
	pc.custom_minimum_size.x = UIStyle.px(38)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(pc)
	var t := str(r["trend"])
	if TREND_ICON.has(t):
		var ic := UI.icon(str(TREND_ICON[t][0]), TREND_ICON[t][1], 16)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(ic)
	else:
		var none := Control.new()
		none.custom_minimum_size = Vector2(UIStyle.px(16), 0)
		line.add_child(none)
	v.add_child(line)
	var sk := SkillView.first_skill(spec)
	return UI.tap_area(v, func(): _open_game(sk, spec.id), 52)


static func _tag(text: String, color: Color, bg: Color) -> PanelContainer:
	## "Going well" / "Practise more" beside a game's name.
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(bg, 6, Color(0, 0, 0, 0), 0, 6, 1))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UI.label(text, "Tiny")
	l.add_theme_color_override("font_color", color)
	p.add_child(l)
	return p


func _open_game(sk: String, game_id: String) -> void:
	BackNav.skill_game_id = game_id
	BackNav.skill_id = sk
	BackNav.skill_from = "res://ui/reports.tscn"
	UI.go_to("res://ui/skill.tscn")


# ---- Minutes trained (mockup 3) ----

var minutes_body: VBoxContainer
var minutes_days: Dictionary
var minutes_bias: int


func _minutes(col: VBoxContainer, runs: Array, trials: Array, b: int) -> void:
	var card := UI.card(col, "Card", 8)
	var head := UI.hbox(8)
	var t := UI.label("Minutes trained", "Subheading")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(t)
	var seg := UI.segmented(["7 days", "All"], 1 if range_all else 0, _on_range, 36)
	seg.custom_minimum_size.x = UIStyle.px(150)
	head.add_child(seg)
	card.add_child(head)
	minutes_body = UI.vbox(8)
	card.add_child(minutes_body)
	minutes_days = Reports.seconds_by_day(runs, trials, b)
	minutes_bias = b
	_fill_minutes(minutes_body, minutes_days, b)


func _fill_minutes(card: VBoxContainer, by_day: Dictionary, b: int) -> void:
	for child in card.get_children():
		card.remove_child(child)
		child.queue_free()
	card.add_child(UI.label("Time spent in games and assessments each %s, not counting pauses." % ("week" if range_all else "day"), "Small", true))
	var chart := UICharts.DayBars.new()
	var tr := 0.0
	var asm := 0.0
	var foot_left := ""
	if range_all:
		var weeks := Reports.by_week(by_day)
		var this_monday := ""
		var today_u := Time.get_unix_time_from_datetime_string(SkillView.today(b))
		var wd := int(Time.get_date_dict_from_unix_time(today_u)["weekday"])
		this_monday = Time.get_date_string_from_unix_time(today_u - ((wd + 6) % 7) * SkillView.DAY)
		for w in weeks:
			var lab := SkillView.week_label(str(w["monday"]))
			var top := lab
			var bottom := ""
			var parts := lab.split(" ")
			if parts.size() == 2:
				top = parts[0]
				bottom = parts[1]
			elif parts.size() == 3:
				top = parts[0] + " " + parts[1].split("–")[0] + "–"
				bottom = parts[1].split("–")[1] + " " + parts[2]
			chart.bars.append({"value": (float(w["training"]) + float(w["assessment"])) / 60.0, "top": top, "bottom": bottom, "today": str(w["monday"]) == this_monday})
			tr += float(w["training"])
			asm += float(w["assessment"])
		foot_left = "All time, %d week%s" % [weeks.size(), "" if weeks.size() == 1 else "s"]
	else:
		var days := Reports.last_days(by_day, SkillView.today(b), 7)
		for i in days.size():
			var e: Dictionary = days[i]
			var u := Time.get_unix_time_from_datetime_string(str(e["date"]))
			var dd := Time.get_date_dict_from_unix_time(u)
			var last := i == days.size() - 1
			chart.bars.append({"value": (float(e["training"]) + float(e["assessment"])) / 60.0, "top": "Today" if last else SkillView.WEEKDAYS[int(dd["weekday"])], "bottom": str(int(dd["day"])), "today": last})
			tr += float(e["training"])
			asm += float(e["assessment"])
		foot_left = "Last 7 days"
	card.add_child(chart)
	var foot := UI.hbox(8)
	var fl := UI.label(foot_left, "Small")
	fl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(fl)
	foot.add_child(UI.label("%d min" % int(round((tr + asm) / 60.0)), "Subheading"))
	card.add_child(foot)
	var line := "Training %d min · Assessments %d min" % [int(round(tr / 60.0)), int(round(asm / 60.0))]
	if not range_all and not by_day.is_empty():
		var keys := by_day.keys()
		keys.sort()
		var total := 0.0
		for k in keys:
			total += float(by_day[k]["training"]) + float(by_day[k]["assessment"])
		line += " · Total since %s: %d min" % [SkillView.day_of(Time.get_unix_time_from_datetime_string(str(keys[0]))), int(round(total / 60.0))]
	card.add_child(UI.label(line, "Small", true))


func _on_range(i: int) -> void:
	range_all = i == 1
	_fill_minutes(minutes_body, minutes_days, minutes_bias)


# ---- How you felt (16 Dec, sketch A) ----

## [title, the session row's key, its answers best first]: Home's check-in words.
const FELT := [
	["Alert", "alertness", ["Sharp", "OK", "Tired"]],
	["Mood", "mood", ["Good", "Neutral", "Low"]],
]


func _felt(col: VBoxContainer, b: int) -> void:
	var card := UI.card(col, "Card", 8)
	card.add_child(UI.label("How you felt", "Subheading"))
	card.add_child(UI.label("What you picked in Home's quick check-in, one dot for each session.", "Small", true))
	var days := Reports.checkins_by_day(Store.read_all("sessions"), SkillView.today(b), b)
	if days.all(func(d): return (d["checkins"] as Array).is_empty()):
		card.add_child(UI.spacer(2))
		card.add_child(UI.label("No check-ins in the last 7 days. Home asks how alert you are and your mood each time you start a session.", "Body", true))
		return
	var axis_w := 0.0
	for f in FELT:
		for l in f[2]:
			axis_w = maxf(axis_w, UICharts.text_width(str(l), 11))
	for f in FELT:
		var t := UI.label(str(f[0]), "Body")
		t.add_theme_font_override("font", UIStyle.bold_font())
		card.add_child(t)
		var chart := UICharts.FeltChart.new()
		chart.levels = f[2]
		chart.color = UIStyle.ACCENT if f[1] == "alertness" else UIStyle.PROGRESS
		chart.axis_w = axis_w + UIStyle.px(12)
		for i in days.size():
			var e: Dictionary = days[i]
			var dd := Time.get_date_dict_from_unix_time(Time.get_unix_time_from_datetime_string(str(e["date"])))
			var last := i == days.size() - 1
			chart.days.append({"top": "Today" if last else SkillView.WEEKDAYS[int(dd["weekday"])], "bottom": str(int(dd["day"])), "today": last,
				"values": (e["checkins"] as Array).map(func(c): return int(c[f[1]]))})
		card.add_child(chart)
	card.add_child(UI.label("Last 7 days", "Small"))


# ---- When you felt sure, were you right? (mockup 5) ----

func _sure(col: VBoxContainer, trials: Array) -> void:
	var card := UI.card(col, "Card", 8)
	card.add_child(UI.label("When you felt sure, were you right?", "Subheading", true))
	card.add_child(UI.label("After some answers, a game asks how sure you were. This compares how sure you felt with how often you were right.", "Small", true))
	var sc := SkillView.sure_card(Reports.calibration(trials))
	if int(sc["ready_count"]) == 0:
		card.add_child(UI.spacer(2))
		card.add_child(UI.label("Not enough answers yet. Each level shows once you've chosen it %d times." % SkillView.SURE_MIN, "Body", true))
	for l in sc["levels"]:
		var row := UI.hbox(12)
		var nl := UI.label(str(l["name"]), "Body")
		nl.add_theme_font_override("font", UIStyle.bold_font())
		nl.custom_minimum_size.x = UIStyle.px(96)
		nl.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(nl)
		var v := UI.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ready := bool(l["ready"])
		var frac := float(l["right"]) / float(l["n"]) if ready else minf(1.0, float(l["n"]) / float(SkillView.SURE_MIN))
		var bar := UI.bar(frac, UIStyle.ACCENT if ready else UIStyle.FAINT, 8)
		v.add_child(UI.spacer(4))
		v.add_child(bar)
		v.add_child(UI.label(str(l["text"]), "Small", true))
		row.add_child(v)
		card.add_child(row)
	if str(sc["closing"]) != "":
		card.add_child(UI.divider())
		var cl := UI.label(str(sc["closing"]), "Small", true)
		cl.add_theme_color_override("font_color", UIStyle.ACCENT)
		card.add_child(cl)
	else:
		card.add_child(UI.label("Games ask this once a round, so it fills in over your next few sessions.", "Small", true))


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")

func _weekly(col: VBoxContainer, runs: Array, trials: Array, bias: int) -> void:
	var dates := Reports.last_days(Reports.seconds_by_day(runs, trials, bias), Time.get_date_string_from_system(), 14)
	var current := 0.0
	var previous := 0.0
	var active := 0
	for i in dates.size():
		var seconds := float(dates[i].training) + float(dates[i].assessment)
		if i >= 7:
			current += seconds
			active += int(seconds > 0)
		else:
			previous += seconds
	var card := UI.card(col)
	card.add_child(UI.label("Your last 7 days", "Subheading"))
	card.add_child(UI.label("%d active days · %.1f minutes" % [active, current / 60.0], "Body", true))
	var change := (current - previous) / 60.0
	card.add_child(UI.label("%.1f minutes %s than the previous 7 days" % [absf(change), "more" if change >= 0 else "less"], "Small", true))
	card.add_child(UI.label("Includes games and assessments. Time measures participation.", "Small", true))
