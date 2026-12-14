extends Control
## Reports (frame 11; F7): minutes trained, per task the index and reach with the
## errors in plain words, and confidence calibration. Drawn charts, no assets.

const RECENT_DAYS := 56

var range_all := false


func _ready() -> void:
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var col := UI.screen(self, "reports", 30)
	var seg := UI.segmented(["8 weeks", "All"], 1 if range_all else 0, _on_range, 40)
	seg.custom_minimum_size.x = UIStyle.px(176)
	col.add_child(UI.header_row("Reports", seg))

	var sessions := Store.read_all("sessions")
	var runs := _recent(Store.read_all("task_runs"), "ended_at")
	var assessments := Tasks.rows_in_band(Store.read_all("assessments"))   # all rows of the current age band: the index needs the baseline
	var run_ids := {}
	for r in runs:
		run_ids[r["id"]] = r["task_id"]
	var trials: Array = []
	for t in Store.read_all("trials"):
		if run_ids.has(t.get("task_run_id", "")):
			t["_task_id"] = run_ids[t["task_run_id"]]
			trials.append(t)

	# minutes trained
	var mc := UI.card(col, "Card", 10)
	var weeks := Reports.weekly_minutes(sessions, 0 if range_all else 8)
	var this_week := 0.0
	var now_week := int(floor(Time.get_unix_time_from_system() / 604800.0))
	for w in weeks:
		if int(w["week"]) == now_week:
			this_week = float(w["minutes"])
	var mh := UI.hbox(8)
	var mt := UI.label("Minutes trained", "Subheading")
	mt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.add_child(mt)
	mh.add_child(UI.label("this week %d" % int(round(this_week)), "Small"))
	mc.add_child(mh)
	if weeks.is_empty():
		mc.add_child(UI.label("No sessions yet. Your first one shows here.", "Muted", true))
	else:
		var vals: Array = []
		for w in weeks:
			vals.append(float(w["minutes"]))
		mc.add_child(_chart(vals, true))

	# per task
	var any_task := false
	for spec in Tasks.all():
		var curve := Reports.learning_curve(spec.id, runs)
		var series := _recent(Reports.assessment_series(spec, assessments), "ts")
		if curve.is_empty() and series.is_empty():
			continue
		any_task = true
		var prim: Array = spec.data.get("targets", {}).get("primary", [])
		col.add_child(UI.label(Tasks.skill_name(str(prim[0])) if not prim.is_empty() else "", "Eyebrow"))
		var tc := UI.card(col, "Card", 10)
		var th := UI.hbox(8)
		var tn := UI.label(spec.display_name, "Subheading", true)
		th.add_child(tn)
		var trend := _trend(series)
		if trend != "":
			var tl := UI.label(trend, "Small")
			tl.add_theme_color_override("font_color", UIStyle.ACCENT if trend.begins_with("+") else UIStyle.MUTED)
			th.add_child(tl)
		tc.add_child(th)
		if not series.is_empty():
			var idx: Array = []
			for p in series:
				idx.append(float(p["index"]))
			tc.add_child(UI.label("Index, 100 = your baseline", "Small"))
			tc.add_child(_chart(idx, false, 70.0, 130.0, true))
		if not curve.is_empty():
			var rv: Array = []
			for p in curve:
				rv.append(float(p["reach"]) * 100.0)
			tc.add_child(UI.label("Reach per run, %d run%s" % [curve.size(), "s" if curve.size() != 1 else ""], "Small"))
			tc.add_child(_chart(rv, false, 0.0, 100.0))
		var words := _errors_in_words(Reports.error_analysis(spec.id, trials))
		if words != "":
			tc.add_child(UI.label(words, "Muted", true))
	if not any_task:
		col.add_child(UI.label("Task charts appear after your first session.", "Muted", true))

	# calibration
	var cc := UI.card(col, "Card", 10)
	cc.add_child(UI.label("How well you know when you are right", "Subheading", true))
	var cal := Reports.calibration(trials)
	var accs: Array = []
	for lv in [1, 2, 3]:
		var n := int(cal[lv]["n"])
		if n == 0:
			continue
		var a := float(cal[lv]["correct"]) / float(n)
		accs.append(a)
		var row := UI.hbox(10)
		var l := UI.label("%s · %d%%" % [["Unsure", "Fairly sure", "Sure"][lv - 1], int(round(a * 100.0))], "Body")
		l.custom_minimum_size.x = UIStyle.px(130)
		row.add_child(l)
		var b := UI.bar(a, UIStyle.ACCENT, 8)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		cc.add_child(row)
	var foot := "Answer the confidence prompts during training to see this."
	if accs.size() == 3:
		foot = "Well calibrated: accuracy rises with confidence." if accs[0] <= accs[1] and accs[1] <= accs[2] else "Still settling: accuracy does not yet rise with confidence."
	elif not accs.is_empty():
		foot = "Fills in as you answer more prompts."
	cc.add_child(UI.label(foot, "Small", true))


func _on_range(i: int) -> void:
	range_all = i == 1
	_build.call_deferred()


func _recent(rows: Array, key: String) -> Array:
	if range_all:
		return rows
	var cutoff := Time.get_unix_time_from_system() - RECENT_DAYS * 86400
	return rows.filter(func(r): return Time.get_unix_time_from_datetime_string(str(r.get(key, ""))) >= cutoff)


static func _trend(series: Array) -> String:
	if series.size() < 3:
		return ""
	var a := Time.get_unix_time_from_datetime_string(str(series[0]["ts"]))
	var b := Time.get_unix_time_from_datetime_string(str(series[-1]["ts"]))
	var weeks := maxf((b - a) / 604800.0, 1.0)
	var per := (float(series[-1]["index"]) - float(series[0]["index"])) / weeks
	if absf(per) < 0.5:
		return "steady"
	return "%s%d / week" % ["+" if per > 0 else "-", int(round(absf(per)))]


static func _errors_in_words(ea: Dictionary) -> String:
	if int(ea.get("trials", 0)) == 0:
		return ""
	var out := "%d trials, %d%% correct" % [ea["trials"], int(round(100.0 * ea["correct"] / ea["trials"]))]
	if float(ea.get("rt_median_ms", 0.0)) > 0.0:
		out += ", median %d ms" % int(ea["rt_median_ms"])
	out += "."
	if ea["incongruent"]["n"] > 0 and ea["congruent"]["n"] > 0:
		var cost: float = ea["incongruent"]["rt_sum"] / ea["incongruent"]["n"] - ea["congruent"]["rt_sum"] / ea["congruent"]["n"]
		out += " Interference cost %d ms." % int(round(cost))
	var names := {"wrong": "wrong", "timeout": "too slow", "omission": "missed", "commission": "tapped when you should wait", "anticipation": "too early"}
	var parts: Array = []
	for k in names:
		if int(ea.get(k, 0)) > 0:
			parts.append("%d %s" % [int(ea[k]), names[k]])
	if not parts.is_empty():
		out += " Errors: " + ", ".join(PackedStringArray(parts)) + "."
	return out


func _chart(values: Array, bars: bool, lo: float = NAN, hi: float = NAN, baseline: bool = false) -> Control:
	var c := MiniChart.new()
	c.values = values
	c.bars = bars
	c.lo = lo
	c.hi = hi
	c.baseline = baseline
	c.custom_minimum_size = Vector2(0, UIStyle.px(96))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


class MiniChart extends Control:
	var values: Array = []
	var bars := false
	var lo := NAN
	var hi := NAN
	var baseline := false

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pad := float(UIStyle.px(8))
		if values.is_empty():
			return
		var vmin: float = lo if not is_nan(lo) else minf(0.0, float(values.min()))
		var vmax: float = hi if not is_nan(hi) else float(values.max())
		if vmax - vmin < 1e-6:
			vmax = vmin + 1.0
		for g in 3:
			var gy := pad + (h - 2 * pad) * g / 2.0
			draw_line(Vector2(0, gy), Vector2(w, gy), UIStyle.BORDER, 1.0)
		var n := values.size()
		var prev := Vector2.ZERO
		for i in n:
			var x := pad + (w - 2 * pad) * (float(i) + 0.5) / n
			var v := clampf(float(values[i]), vmin, vmax)
			var y: float = h - pad - (h - 2 * pad) * (v - vmin) / (vmax - vmin)
			if bars:
				var bw := minf((w - 2 * pad) / n * 0.6, float(UIStyle.px(22)))
				var r := Rect2(x - bw / 2, y, bw, maxf(h - pad - y, 2.0))
				draw_rect(r, UIStyle.ACCENT if i == n - 1 else UIStyle.ACCENT.darkened(0.45))
			else:
				if i > 0:
					draw_line(prev, Vector2(x, y), UIStyle.ACCENT, 3.0, true)
				draw_circle(Vector2(x, y), UIStyle.px(3.5), UIStyle.ACCENT, true, -1.0, true)
			prev = Vector2(x, y)
		if baseline and not is_nan(lo) and not is_nan(hi) and lo < 100.0 and hi > 100.0:
			var y100: float = h - pad - (h - 2 * pad) * (100.0 - vmin) / (vmax - vmin)
			draw_dashed_line(Vector2(0, y100), Vector2(w, y100), UIStyle.FAINT, 1.5, 8.0)


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")
