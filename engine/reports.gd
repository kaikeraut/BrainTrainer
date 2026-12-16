class_name Reports
extends RefCounted
## Pure analysis over stored rows for the reports screen (F7.4, F7.5, F8.6, F3.4).
## Nothing here writes. All inputs are Arrays of JSONL rows from Store.


static func assessment_series(spec: TaskSpec, assessments: Array) -> Array:
	## [{ts, index, raw}] oldest first, for one task. Every point is measured
	## against this task's own starting point (its first series). Fixed 14 Dec:
	## the rows of other tasks were passed in too, so Spatial Span's first
	## point showed 145 against another game's start.
	var own: Array = assessments.filter(func(r): return str(r.get("task_id", "")) == spec.id)
	var pts: Array = []
	for e in AbilityIndex.history(spec, own):
		pts.append({"ts": str(e["ts"]), "index": float(e["self_index"]), "raw": float(e["raw_score"])})
	return pts


static func old_starts(spec: TaskSpec, all_rows: Array) -> Array:
	## The starting points that no longer count (an earlier edition or age band),
	## oldest first: [{ts, raw, max_level, band}]. Reports shows them greyed.
	var seen := {}
	var out: Array = []
	for r in Tasks.rows_outside_band(all_rows):
		if str(r.get("task_id", "")) != spec.id or bool(r.get("provisional", false)):
			continue
		var b := str(r.get("band", Tasks.default_band(spec.id)))
		if seen.has(b):
			continue
		seen[b] = true
		out.append({"ts": str(r.get("ts", "")), "raw": float(r["raw_score"]), "max_level": int(r.get("details", {}).get("max_level", -1)), "band": b})
	return out


static func counts_for_difficulty(spec: TaskSpec, run: Dictionary) -> bool:
	## True when Profile kept this run's difficulty, so Reports and Profile agree
	## (14 Dec): a training run that ended normally, or a free-play replay with at
	## least one finished round (each finished round keeps its difficulty). A game
	## stopped before its first round ends counts nowhere for difficulty; its
	## minutes still count. Rows since 14 Dec say it themselves ("kept").
	if str(run.get("mode", "training")) != "training":
		return false
	if run.has("kept"):
		return bool(run["kept"])
	if not bool(run.get("aborted", false)):
		return true
	if str(run.get("slot", "")) != "free_play":
		return false
	var tpr := int(spec.training().get("trials_per_round", 0)) if spec else 0
	return tpr > 0 and int(run.get("summary", {}).get("trials", 0)) >= tpr


static func learning_curve(spec: TaskSpec, task_runs: Array) -> Array:
	## [{ts, reach, start_reach, accuracy, slot}] per run whose difficulty was
	## kept, oldest first. reach is the difficulty Profile kept (0..1).
	var out: Array = []
	for r in task_runs:
		if str(r.get("task_id", "")) != spec.id or not counts_for_difficulty(spec, r):
			continue
		var sm: Dictionary = r.get("summary", {})
		var reach := float(r["kept_reach"]) if float(r.get("kept_reach", -1.0)) >= 0.0 else float(sm.get("reach", 0.0))
		var start := spec.composite(r["start_difficulty"]) if r.get("start_difficulty") is Dictionary and not (r["start_difficulty"] as Dictionary).is_empty() else -1.0
		out.append({"ts": str(r.get("ended_at", "")), "started": str(r.get("started_at", r.get("ended_at", ""))), "reach": reach, "start_reach": start, "accuracy": float(sm.get("accuracy", 0.0)), "slot": str(r.get("slot", ""))})
	return out


static func error_analysis(task_id: String, trials: Array) -> Dictionary:
	## Counts by error type, plus congruent/incongruent split when the task has it.
	var out := {"trials": 0, "correct": 0, "omission": 0, "commission": 0, "anticipation": 0, "wrong": 0, "timeout": 0,
		"congruent": {"n": 0, "correct": 0, "rt_sum": 0.0}, "incongruent": {"n": 0, "correct": 0, "rt_sum": 0.0},
		"rt_median_ms": 0.0}
	var rts: Array = []
	for t in trials:
		if t["task_run_id"] == null or t.get("practice", false):
			continue
		if str(t.get("task_id", "")) != task_id and str(t.get("_task_id", "")) != task_id:
			continue
		out["trials"] += 1
		if t["correct"]:
			out["correct"] += 1
		var et := str(t.get("error_type", "none"))
		if out.has(et):
			out[et] += 1
		if t.get("rt_ms") != null and t["responded"]:
			rts.append(float(t["rt_ms"]))
		if t.has("congruent") and t["congruent"] != null:
			var k := "congruent" if t["congruent"] else "incongruent"
			out[k]["n"] += 1
			if t["correct"]:
				out[k]["correct"] += 1
			if t.get("rt_ms") != null:
				out[k]["rt_sum"] += float(t["rt_ms"])
	out["rt_median_ms"] = AbilityIndex.median(rts) if not rts.is_empty() else 0.0
	return out


static func calibration(trials: Array) -> Dictionary:
	## Accuracy at each confidence level 1..3 (all tasks), for the metacognition view.
	var out := {1: {"n": 0, "correct": 0}, 2: {"n": 0, "correct": 0}, 3: {"n": 0, "correct": 0}}
	for t in trials:
		if t.get("confidence") == null or t.get("practice", false):
			continue
		var c := int(t["confidence"])
		if not out.has(c):
			continue
		out[c]["n"] += 1
		if t["correct"]:
			out[c]["correct"] += 1
	return out


static func trials_by_run(trials: Array) -> Dictionary:
	## task_run_id -> its trial rows, practice included.
	var out := {}
	for t in trials:
		var rid := str(t.get("task_run_id", ""))
		if rid == "" or rid == "<null>":
			continue
		if not out.has(rid):
			out[rid] = []
		out[rid].append(t)
	return out


static func run_seconds(run: Dictionary, by_run: Dictionary) -> float:
	## Time on screen in one game (14 Dec): the time spent answering, without the
	## instructions, round pages or pauses. Rows from before 14 Dec don't have it:
	## they count from the first answer to the last, so a game left open before
	## its first answer adds nothing.
	if run.has("active_s"):
		return maxf(0.0, float(run["active_s"]))
	var ts: Array = by_run.get(str(run.get("id", "")), [])
	if ts.size() < 2:
		return 0.0
	var t0 := INF
	var t1 := -INF
	for t in ts:
		var u := float(Time.get_unix_time_from_datetime_string(str(t.get("ts", ""))))
		t0 = minf(t0, u)
		t1 = maxf(t1, u)
	return maxf(0.0, t1 - t0)


static func local_day(ts: String, bias_min: int) -> String:
	## "YYYY-MM-DD" on the phone's clock for a stored UTC time (Store.now()).
	return Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(ts) + bias_min * 60)


static func seconds_by_day(task_runs: Array, trials: Array, bias_min: int) -> Dictionary:
	## Local date -> {training, assessment} seconds on screen. Every game counts,
	## stopped ones too, and assessments started on their own (14 Dec).
	var by_run := trials_by_run(trials)
	var out := {}
	for r in task_runs:
		var s := run_seconds(r, by_run)
		if s <= 0.0:
			continue
		var day := local_day(str(r.get("ended_at", r.get("started_at", ""))), bias_min)
		if not out.has(day):
			out[day] = {"training": 0.0, "assessment": 0.0}
		var k := "assessment" if str(r.get("mode", "training")) == "assessment" else "training"
		out[day][k] += s
	return out


static func last_days(by_day: Dictionary, today: String, n: int = 7) -> Array:
	## [{date, training, assessment}] for the n days ending today, oldest first,
	## days with nothing included as zeros.
	var u := Time.get_unix_time_from_datetime_string(today)
	var out: Array = []
	for i in range(n - 1, -1, -1):
		var d := Time.get_date_string_from_unix_time(u - i * 86400)
		var e: Dictionary = by_day.get(d, {"training": 0.0, "assessment": 0.0})
		out.append({"date": d, "training": float(e["training"]), "assessment": float(e["assessment"])})
	return out


static func checkins_by_day(sessions: Array, today: String, bias_min: int, n: int = 7) -> Array:
	## How you felt (16 Dec): Home's check-in of each session in the n days
	## ending today, oldest day first: [{date, checkins: [{alertness, mood}]}],
	## each day's sessions in the order they started, days with none included.
	## Only sessions started from Home have one: free play and assessments don't ask.
	var u := Time.get_unix_time_from_datetime_string(today)
	var out: Array = []
	var at := {}
	for i in range(n - 1, -1, -1):
		var d := Time.get_date_string_from_unix_time(u - i * 86400)
		at[d] = out.size()
		out.append({"date": d, "checkins": []})
	var rows := sessions.filter(func(s): return s.get("alertness") != null and s.get("mood") != null and str(s.get("started_at", "")) != "")
	rows.sort_custom(func(a, z): return str(a["started_at"]) < str(z["started_at"]))
	for s in rows:
		var d := local_day(str(s["started_at"]), bias_min)
		if at.has(d):
			out[at[d]]["checkins"].append({"alertness": clampi(int(s["alertness"]), 1, 3), "mood": clampi(int(s["mood"]), 1, 3)})
	return out


static func by_week(by_day: Dictionary) -> Array:
	## [{monday, training, assessment}] per week, Monday to Sunday, oldest first;
	## only weeks with time on screen.
	var weeks := {}
	for d in by_day:
		var u := Time.get_unix_time_from_datetime_string(str(d))
		var wd := int(Time.get_date_dict_from_unix_time(u)["weekday"])   # 0 = Sunday
		var monday := Time.get_date_string_from_unix_time(u - ((wd + 6) % 7) * 86400)
		if not weeks.has(monday):
			weeks[monday] = {"training": 0.0, "assessment": 0.0}
		weeks[monday]["training"] += float(by_day[d]["training"])
		weeks[monday]["assessment"] += float(by_day[d]["assessment"])
	var keys := weeks.keys()
	keys.sort()
	var out: Array = []
	for k in keys:
		out.append({"monday": k, "training": float(weeks[k]["training"]), "assessment": float(weeks[k]["assessment"])})
	return out


static func weekly_minutes(sessions: Array, max_weeks: int = 8) -> Array:
	## Minutes trained per week (unix week number), the last max_weeks weeks that
	## have sessions (0 = all), oldest first: [{week, minutes}].
	var by_week := {}
	for s in sessions:
		var ts := str(s.get("ended_at", s.get("started_at", "")))
		var dt := Time.get_datetime_dict_from_datetime_string(ts, false)
		var unix := Time.get_unix_time_from_datetime_dict(dt)
		var week := int(floor(unix / 604800.0))
		var mins := float(s.get("planned_duration_s", 0)) / 60.0
		if s.has("started_at") and s.has("ended_at"):
			var t0 := Time.get_unix_time_from_datetime_string(str(s["started_at"]))
			var t1 := Time.get_unix_time_from_datetime_string(str(s["ended_at"]))
			if t1 > t0:
				mins = (t1 - t0) / 60.0
		by_week[week] = by_week.get(week, 0.0) + mins
	var weeks := by_week.keys()
	weeks.sort()
	var out: Array = []
	for w in weeks.slice(maxi(0, weeks.size() - max_weeks) if max_weeks > 0 else 0):
		out.append({"week": w, "minutes": by_week[w]})
	return out
