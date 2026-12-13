class_name Reports
extends RefCounted
## Pure analysis over stored rows for the reports screen (F7.4, F7.5, F8.6, F3.4).
## Nothing here writes. All inputs are Arrays of JSONL rows from Store.


static func assessment_series(spec: TaskSpec, assessments: Array) -> Array:
	## [{ts, index, raw}] oldest first, for one task.
	var pts: Array = []
	var hist := AbilityIndex.history(spec, assessments)
	var n := 0
	for row in assessments:
		if row["task_id"] != spec.id:
			continue
		n += 1
		var idx := AbilityIndex.task_index(spec, assessments.slice(0, assessments.find(row) + 1))
		pts.append({"ts": str(row["ts"]), "index": float(idx.get("self_index", 100.0)), "raw": float(row["raw_score"])})
	return pts


static func learning_curve(task_id: String, task_runs: Array) -> Array:
	## [{ts, reach, accuracy}] per completed training run, oldest first.
	var out: Array = []
	for r in task_runs:
		if r["task_id"] != task_id or str(r.get("mode", "training")) != "training":
			continue
		var sm: Dictionary = r.get("summary", {})
		out.append({"ts": str(r.get("ended_at", "")), "reach": float(sm.get("reach", 0.0)), "accuracy": float(sm.get("accuracy", 0.0))})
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
