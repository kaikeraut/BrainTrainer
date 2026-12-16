extends Control
## Reports (round 7, 14 Dec, mockups 3 to 5): minutes on screen by day or week,
## how you felt at Home's check-in (16 Dec, sketch A: two charts), one card per
## game played (assessments against your own starting point in the game's unit,
## difficulty reached after each game, mistakes in training), and whether
## feeling sure went with being right. Compared only with yourself.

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
	col.add_child(UI.label("Your time, how you felt, your assessments and your games, compared only with your own starting point.", "Muted", true))

	var runs := Store.read_all("task_runs")
	var trials := Store.read_all("trials")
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
	var all_rows := Store.read_all("assessments")
	var counted := Tasks.rows_in_band(all_rows)
	for spec in SkillView.unlock_order(Tasks.all()):
		var own := SkillView.own_rows(spec, counted)
		var olds := Reports.old_starts(spec, all_rows)
		var played := runs.any(func(r): return str(r.get("task_id", "")) == spec.id)
		if not played and own.is_empty() and olds.is_empty():
			continue
		_game_card(col, spec, own, olds, runs, training, b)
	_sure(col, training)


# ---- Minutes trained (mockup 3) ----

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
	card.add_child(UI.label("Time spent in games and assessments each %s, not counting pauses." % ("week" if range_all else "day"), "Small", true))
	var by_day := Reports.seconds_by_day(runs, trials, b)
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
	_build.call_deferred()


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


# ---- One card per game (mockup 4) ----

func _game_card(col: VBoxContainer, spec: TaskSpec, own: Array, olds: Array, runs: Array, training: Array, b: int) -> void:
	col.add_child(UI.label(Tasks.skill_name(SkillView.first_skill(spec)), "Eyebrow"))
	var card := UI.card(col, "Card", 8)
	card.add_child(UI.label(spec.display_name, "Heading", true))
	card.add_child(UI.label("Your assessments, how hard the game has got, and your mistakes.", "Small", true))
	card.add_child(UI.spacer(4))
	card.add_child(UI.label("Assessments", "Subheading"))
	var parts := int(Profile.series(spec.id).get("parts_done", 0))
	var next_part := "Part %d comes first in your next session." % (parts + 1) if Profile.next_auto_part() == spec.id else "Part %d comes once the assessment before it is done." % (parts + 1)
	if own.is_empty() and olds.is_empty():
		var head := "Starting point not measured yet." if parts == 0 else "Starting point: %d of %d parts done." % [parts, Profile.PARTS]
		var rest := ("It takes 3 short parts of about a minute. " if parts == 0 else "") + next_part
		card.add_child(_note_box(head, rest))
	else:
		card.add_child(UI.label(PlainUnits.describe(spec), "Small", true))
		card.add_child(_assess_chart(spec, own, olds, b))
		var due := SkillView.due(spec.id, b)
		if not olds.is_empty():
			var txt := SkillView.old_start_text(spec, olds[-1], own, b)
			if own.is_empty():
				txt += " " + ("It takes 3 short parts of about a minute. " if parts == 0 else "") + next_part
			card.add_child(UI.label(txt, "Small", true))
		elif own.size() == 1:
			var txt1 := SkillView.reports_start_text(spec, own[0], b)
			if due["has"]:
				txt1 += " Your next assessment is %s." % ("due now" if due["now"] else "due " + str(due["text"]))
			card.add_child(UI.label(txt1, "Small", true))
		if own.size() >= 2:
			var z := SkillView.z_change(spec, own[0], own[-1])
			var cl := UI.label(SkillView.reports_compare_text(spec, own[0], own[-1], b), "Small", true)
			if PlainUnits.verdict(z) == "better":
				cl.add_theme_color_override("font_color", UIStyle.ACCENT)
			card.add_child(cl)
			var tail := ""
			var tdict := SkillView.trend(spec, own)
			if tdict["has"]:
				tail = "Trend: %s. " % str(tdict["text"])
			if due["has"]:
				tail += "Next assessment %s." % ("due now" if due["now"] else str(due["text"]))
			if tail != "":
				card.add_child(UI.label(tail.strip_edges(), "Small", true))

	card.add_child(UI.spacer(4))
	card.add_child(UI.divider())
	card.add_child(UI.label("Difficulty reached", "Subheading"))
	var pts := SkillView.reach_points(spec, runs, b)
	if pts.is_empty():
		card.add_child(UI.label("Not played in training yet.", "Small", true))
	else:
		card.add_child(UI.label("Where the game's difficulty ended each time you played.", "Small", true))
		var rc := UICharts.ReachChart.new()
		rc.points = pts
		card.add_child(rc)
		var note := SkillView.warmup_note(pts)
		if note != "":
			card.add_child(UI.label(note, "Small", true))
	var mt := SkillView.mistakes_text(spec.id, SkillView.mistakes(spec.id, training))
	if mt != "":
		card.add_child(UI.spacer(4))
		card.add_child(UI.divider())
		card.add_child(UI.label("Mistakes", "Subheading"))
		card.add_child(UI.label(mt, "Body", true))


static func _note_box(head: String, rest: String) -> PanelContainer:
	## The dashed box of state 1 (no starting point yet).
	var p := PanelContainer.new()
	var sb := UIStyle.box(UIStyle.SURFACE, 10, UIStyle.BORDER, 2, 12, 10)
	p.add_theme_stylebox_override("panel", sb)
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", UIStyle.regular_font())
	r.add_theme_font_override("bold_font", UIStyle.bold_font())
	r.add_theme_font_size_override("normal_font_size", UIStyle.px(13))
	r.add_theme_font_size_override("bold_font_size", UIStyle.px(13))
	r.add_theme_color_override("default_color", UIStyle.MUTED)
	r.text = "[color=#%s][b]%s[/b][/color] %s" % [UIStyle.TEXT.to_html(false), head, rest]
	p.add_child(r)
	return p


func _assess_chart(spec: TaskSpec, own: Array, olds: Array, b: int) -> Control:
	var c := UICharts.AssessChart.new()
	var kind := PlainUnits.kind(spec)
	c.invert = kind == "seconds"
	c.axis_title = {"ladder_dim": str(PlainUnits.unit(spec).get("name", "")), "ladder_level": "level", "seconds": "seconds, faster at the top", "percent_right": "% right", "points": "points"}.get(kind, "")
	var vals: Array = []
	for r in own:
		var z := SkillView.z_change(spec, own[0], r)
		var v := _chart_value(spec, float(r["raw_score"]), SkillView.index_of(z))
		vals.append(v)
		c.points.append({"v": v, "x_label": SkillView.day_text(str(r["ts"]), b), "label": _short(spec, float(r["raw_score"]), SkillView.index_of(z), -1)})
	if not own.is_empty():
		c.start_label = ("New start · " if not olds.is_empty() else "Your start · ") + _short(spec, float(own[0]["raw_score"]), 100.0, -1)
	if not olds.is_empty():
		var o: Dictionary = olds[-1]
		var ov := _chart_value(spec, float(o["raw"]), 100.0)
		vals.append(ov)
		c.old = {"v": ov, "label": "Old start · " + _short(spec, float(o["raw"]), 100.0, int(o.get("max_level", -1))), "x_label": SkillView.day_text(str(o["ts"]), b)}
	var due := SkillView.due(spec.id, b)
	if due["has"]:
		c.next_label = str(due["text"])
	elif own.is_empty():
		c.next_label = "next session" if Profile.next_auto_part() == spec.id else "later"
		c.next_caption = "new start"
	c.ticks = _ticks(spec, vals)
	return c


static func _chart_value(spec: TaskSpec, raw: float, index: float) -> float:
	## The chart's value: the unit for ladders and percent, seconds for times.
	return PlainUnits.value(spec, raw, index)


static func _short(spec: TaskSpec, raw: float, index: float, top_level: int) -> String:
	## Labels on the chart: "4.3", "1.04 s", "7.5", "6 of 6", "82%", "108".
	match PlainUnits.kind(spec):
		"ladder_dim":
			return PlainUnits._num1(PlainUnits.value(spec, raw))
		"ladder_level":
			if top_level > 0:
				return "%s of %d" % [PlainUnits._num1(raw), top_level]
			return PlainUnits._num1(raw)
		"seconds":
			return PlainUnits.seconds(raw / 1000.0) + " s"
		"percent_right":
			return "%d%%" % int(round(raw * 100.0))
	return str(int(round(index)))


static func _ticks(spec: TaskSpec, vals: Array) -> Array:
	var lo := float(vals.min())
	var hi := float(vals.max())
	var out: Array = []
	match PlainUnits.kind(spec):
		"ladder_dim", "ladder_level":
			var a := maxi(0, int(floor(lo)) - 1)
			var z := maxi(int(ceil(hi + 0.5)), a + 3)
			var step := maxi(1, int(ceil((z - a) / 4.0)))
			var v := a
			while v <= z:
				out.append({"v": float(v), "label": str(v)})
				v += step
			if float(out[-1]["v"]) < hi:
				out.append({"v": float(v), "label": str(v)})
		"seconds":
			var step2 := 0.2 if hi < 2.0 else (0.5 if hi < 5.0 else (2.0 if hi < 20.0 else 5.0))
			var a2 := floorf((lo - step2 / 2.0) / step2) * step2
			var z2 := ceilf((hi + step2 / 2.0) / step2) * step2
			a2 = maxf(0.0, a2)
			var v2 := a2
			while v2 <= z2 + 1e-6:
				out.append({"v": v2, "label": (("%.1f" % v2) if step2 < 1.0 else str(int(round(v2)))) + " s"})
				v2 += step2
		"percent_right":
			var a3 := clampf(floorf((lo - 5.0) / 10.0) * 10.0, 0.0, 90.0)
			var z3 := clampf(ceilf((hi + 5.0) / 10.0) * 10.0, a3 + 10.0, 100.0)
			var v3 := a3
			while v3 <= z3 + 1e-6:
				out.append({"v": v3, "label": "%d%%" % int(v3)})
				v3 += 10.0
		_:
			var a4 := floorf((lo - 5.0) / 10.0) * 10.0
			var z4 := ceilf((hi + 5.0) / 10.0) * 10.0
			var v4 := a4
			while v4 <= z4 + 1e-6:
				out.append({"v": v4, "label": str(int(v4))})
				v4 += 10.0
	return out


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
