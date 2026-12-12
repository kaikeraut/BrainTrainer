extends Control
## Reports screen (F7): per task index trend, learning curve, error analysis;
## overall calibration and weekly minutes. Simple drawn charts, no dependencies.


func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 28)
	scroll.add_child(margin)
	margin.add_child(box)
	box.add_child(_pad())
	var title := Label.new()
	title.text = "Reports"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)

	var sessions := Store.read_all("sessions")
	var runs := Store.read_all("task_runs")
	var assessments := Store.read_all("assessments")
	var trials := Store.read_all("trials")
	var run_task := {}
	for r in runs:
		run_task[r["id"]] = r["task_id"]
	for t in trials:
		t["_task_id"] = run_task.get(t["task_run_id"], "")

	box.add_child(_header("Training time"))
	var weeks := Reports.weekly_minutes(sessions)
	if weeks.is_empty():
		box.add_child(_line("No sessions yet."))
	else:
		var vals: Array = []
		for w in weeks:
			vals.append(float(w["minutes"]))
		box.add_child(_chart(vals, "minutes per week", true))

	box.add_child(_header("Confidence calibration"))
	var cal := Reports.calibration(trials)
	var any := false
	for lv in [1, 2, 3]:
		if cal[lv]["n"] > 0:
			any = true
			box.add_child(_line("%s: %d%% correct over %d trials" % [["Unsure", "Fairly sure", "Sure"][lv - 1], int(round(100.0 * cal[lv]["correct"] / cal[lv]["n"])), cal[lv]["n"]]))
	if not any:
		box.add_child(_line("Answer the confidence prompts during training to see this."))
	else:
		box.add_child(_line("Well calibrated means accuracy rises with confidence."))

	for spec in Tasks.all():
		var curve := Reports.learning_curve(spec.id, runs)
		var series := Reports.assessment_series(spec, assessments)
		if curve.is_empty() and series.is_empty():
			continue
		box.add_child(_header(spec.display_name))
		if series.size() >= 1:
			var idx: Array = []
			for p in series:
				idx.append(float(p["index"]))
			box.add_child(_line("Index over %d assessment%s (100 = your baseline)" % [series.size(), "s" if series.size() != 1 else ""]))
			box.add_child(_chart(idx, "index", false, 70.0, 130.0))
		if curve.size() >= 1:
			var rv: Array = []
			for p in curve:
				rv.append(float(p["reach"]) * 100.0)
			box.add_child(_line("Reach per run (%d runs)" % curve.size()))
			box.add_child(_chart(rv, "reach %", false, 0.0, 100.0))
		var ea := Reports.error_analysis(spec.id, trials)
		if ea["trials"] > 0:
			var txt := "Trials %d, accuracy %d%%, median RT %d ms" % [ea["trials"], int(round(100.0 * ea["correct"] / ea["trials"])), int(ea["rt_median_ms"])]
			var parts: Array = []
			for k in ["omission", "commission", "anticipation", "timeout", "wrong"]:
				if ea[k] > 0:
					parts.append("%s %d" % [k, ea[k]])
			if not parts.is_empty():
				txt += "\nErrors: " + ", ".join(parts)
			if ea["incongruent"]["n"] > 0 and ea["congruent"]["n"] > 0:
				var cost: float = ea["incongruent"]["rt_sum"] / ea["incongruent"]["n"] - ea["congruent"]["rt_sum"] / ea["congruent"]["n"]
				txt += "\nInterference cost: %d ms (incongruent minus congruent)" % int(round(cost))
			box.add_child(_line(txt))

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 56)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/main.tscn"))
	box.add_child(back)
	box.add_child(_pad())


func _chart(values: Array, unit: String, bars: bool, lo: float = NAN, hi: float = NAN) -> Control:
	var c := MiniChart.new()
	c.values = values
	c.unit = unit
	c.bars = bars
	c.lo = lo
	c.hi = hi
	c.custom_minimum_size = Vector2(0, 160)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _header(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 26)
	return l


func _line(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", 17)
	return l


func _pad() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 24)
	return c


class MiniChart extends Control:
	var values: Array = []
	var unit := ""
	var bars := false
	var lo := NAN
	var hi := NAN

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pad := 28.0
		draw_rect(Rect2(0, 0, w, h), Color(0.12, 0.13, 0.17))
		if values.is_empty():
			return
		var vmin: float = lo if not is_nan(lo) else float(values.min())
		var vmax: float = hi if not is_nan(hi) else float(values.max())
		if vmax - vmin < 1e-6:
			vmax = vmin + 1.0
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(4, 16), "%s  %.0f .. %.0f" % [unit, vmin, vmax], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.7, 0.72, 0.8))
		var n := values.size()
		var accent := Settings.color_for("blue")
		var prev := Vector2.ZERO
		for i in n:
			var x := pad + (w - 2 * pad) * (float(i) + 0.5) / n
			var y: float = h - pad - (h - 2 * pad) * (float(values[i]) - vmin) / (vmax - vmin)
			if bars:
				var bw := (w - 2 * pad) / n * 0.6
				draw_rect(Rect2(x - bw / 2, y, bw, h - pad - y), accent)
			else:
				draw_circle(Vector2(x, y), 4, accent)
				if i > 0:
					draw_line(prev, Vector2(x, y), accent, 2.0)
			prev = Vector2(x, y)
		if not is_nan(lo) and not is_nan(hi) and lo < 100.0 and hi > 100.0:
			var y100: float = h - pad - (h - 2 * pad) * (100.0 - vmin) / (vmax - vmin)
			draw_dashed_line(Vector2(pad, y100), Vector2(w - pad, y100), Color(0.6, 0.6, 0.65), 1.0, 6.0)
