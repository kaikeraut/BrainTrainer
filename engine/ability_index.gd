class_name AbilityIndex
extends RefCounted
## Self-referenced ability index (design/04 section 5), fixed-block scores (4.2)
## and the skill profile. Pure functions over assessment rows; no storage here.


static func signed_score(row: Dictionary) -> float:
	return float(row["raw_score"]) if str(row["direction"]) == "higher_better" else -float(row["raw_score"])


static func history(spec: TaskSpec, rows: Array) -> Array:
	## rows: this task's assessment rows in time order, one per completed 3-part
	## series; a row flagged "provisional" is a series still in progress. The
	## baseline mu is the first row's score: since 13 Dec three pooled parts replace
	## the old average of two assessments (design/04 section 5).
	var out: Array = []
	if rows.is_empty():
		return out
	var sigma := float(spec.data["assessment"]["sigma_ref"])
	var mu := signed_score(rows[0])
	for i in rows.size():
		var z := clampf((signed_score(rows[i]) - mu) / sigma, -3.0, 3.0)
		out.append({
			"task_id": spec.id, "assessment_id": rows[i].get("id", ""), "ts": rows[i]["ts"],
			"z": z, "self_index": 100.0 + 15.0 * z, "provisional": bool(rows[i].get("provisional", false)), "mu": mu,
			"raw_score": rows[i]["raw_score"], "n": i + 1,
		})
	return out


static func task_index(spec: TaskSpec, rows: Array) -> Dictionary:
	var h := history(spec, rows)
	return h[h.size() - 1] if not h.is_empty() else {}


static func slope_per_week(points: Array) -> float:
	## points: [{ts_unix: float, value: float}], least squares, index points per week.
	if points.size() < 3:
		return 0.0
	var n := float(points.size())
	var sx := 0.0
	var sy := 0.0
	var sxx := 0.0
	var sxy := 0.0
	for p in points:
		var x := float(p["ts_unix"]) / 604800.0
		var y := float(p["value"])
		sx += x
		sy += y
		sxx += x * x
		sxy += x * y
	var den := n * sxx - sx * sx
	if absf(den) < 1e-9:
		return 0.0
	return (n * sxy - sx * sy) / den


static func skill_profile(specs: Array, assessment_rows: Array) -> Dictionary:
	## skill_id -> {index, provisional, trend_per_week, n_assessments, tasks: [task ids]}
	var by_task := {}
	for r in assessment_rows:
		var t := str(r["task_id"])
		if not by_task.has(t):
			by_task[t] = []
		by_task[t].append(r)
	var acc := {}  # skill -> {wsum, isum, prov, points, tasks, n}
	for spec in specs:
		var rows: Array = by_task.get(spec.id, [])
		if rows.is_empty():
			continue
		rows.sort_custom(func(a, b): return str(a["ts"]) < str(b["ts"]))
		var h := history(spec, rows)
		var latest: Dictionary = h[h.size() - 1]
		var targets: Dictionary = spec.data["targets"]
		var weighted := []
		for sk in targets.get("primary", []):
			weighted.append([str(sk), 1.0])
		for sk in targets.get("secondary", []):
			weighted.append([str(sk), 0.5])
		for pair in weighted:
			var sk: String = pair[0]
			var w: float = pair[1]
			if not acc.has(sk):
				acc[sk] = {"wsum": 0.0, "isum": 0.0, "prov": false, "points": [], "tasks": [], "n": 0}
			var a: Dictionary = acc[sk]
			a["wsum"] += w
			a["isum"] += w * float(latest["self_index"])
			a["prov"] = a["prov"] or bool(latest["provisional"])
			a["tasks"].append(spec.id)
			a["n"] += rows.size()
			for e in h:
				a["points"].append({"ts_unix": Time.get_unix_time_from_datetime_string(str(e["ts"])), "value": float(e["self_index"])})
	var out := {}
	for sk in acc:
		var a: Dictionary = acc[sk]
		var pts: Array = a["points"]
		pts.sort_custom(func(x, y): return float(x["ts_unix"]) < float(y["ts_unix"]))
		if pts.size() > 5:
			pts = pts.slice(pts.size() - 5)
		out[sk] = {
			"index": a["isum"] / a["wsum"], "provisional": a["prov"],
			"trend_per_week": slope_per_week(pts), "n_assessments": a["n"], "tasks": a["tasks"],
		}
	return out


# ---- fixed-block scores (design/04 section 4.2) ----

static func median(values: Array) -> float:
	if values.is_empty():
		return -1.0
	var v := values.duplicate()
	v.sort()
	var n := v.size()
	return float(v[n / 2]) if n % 2 == 1 else (float(v[n / 2 - 1]) + float(v[n / 2])) / 2.0


static func catch_score(caught: int, false_taps: int, targets: int) -> float:
	## Round 8 (15 Dec, mockup 10), for Dual N-Back, Dual Task and Vigilance Stream:
	## what you caught, take away your wrong taps, out of everything you should have
	## tapped. Doing nothing scores 0 and tapping all the time scores low too. With
	## nothing to tap, no wrong tap scores 1 and any wrong tap 0.
	if targets <= 0:
		return 1.0 if false_taps == 0 else 0.0
	return maxf(0.0, float(caught - false_taps)) / float(targets)


static func fixed_block_score(score_type: String, trials: Array) -> Dictionary:
	## trials: measurement rows (non-practice). Returns {raw_score, details}.
	var n := trials.size()
	var correct := 0
	var rts: Array = []
	var hits := 0
	var signals := 0
	var fas := 0
	var noise := 0
	var targets := 0   # round 8: rows of the games that count only what you should tap
	var caught := 0
	var false_taps := 0
	var counted := false
	for m in trials:
		if m.has("targets"):
			counted = true
			targets += int(m["targets"])
			caught += int(m["caught"])
			false_taps += int(m["false_taps"])
		var ok: bool = m["correct"]
		if ok:
			correct += 1
			if int(m["rt_ms"]) >= 0:
				rts.append(int(m["rt_ms"]))
		var is_signal: bool = m.get("signal", true)
		if is_signal:
			signals += 1
			if ok:
				hits += 1
		else:
			noise += 1
			if not ok:
				fas += 1
	var accuracy := float(correct) / n if n > 0 else 0.0
	var rt_med := median(rts)
	var hr := (hits + 0.5) / (signals + 1.0)
	var far := (fas + 0.5) / (noise + 1.0)
	var dprime := z_from_p(hr) - z_from_p(far)
	var details := {"trials": n, "accuracy": accuracy, "rt_median_ms": rt_med, "hits": hits, "signals": signals, "false_alarms": fas, "noise": noise, "dprime": dprime}
	if counted:
		details["targets"] = targets
		details["caught"] = caught
		details["false_taps"] = false_taps
	var raw := 0.0
	match score_type:
		"accuracy":
			raw = accuracy
		"catch":
			raw = catch_score(caught, false_taps, targets)
		"rt_median":
			raw = rt_med
		"ies":
			raw = rt_med / accuracy if accuracy > 0.0 and rt_med >= 0.0 else 99999.0
		"dprime":
			raw = dprime
	return {"raw_score": raw, "details": details}


static func z_from_p(p: float) -> float:
	## Inverse standard normal CDF (Acklam's approximation, abs error < 4.5e-4).
	p = clampf(p, 1e-9, 1.0 - 1e-9)
	var a := [-3.969683028665376e+01, 2.209460984245205e+02, -2.759285104469687e+02, 1.383577518672690e+02, -3.066479806614716e+01, 2.506628277459239e+00]
	var b := [-5.447609879822406e+01, 1.615858368580409e+02, -1.556989798598866e+02, 6.680131188771972e+01, -1.328068155288572e+01]
	var c := [-7.784894002430293e-03, -3.223964580411365e-01, -2.400758277161838e+00, -2.549732539343734e+00, 4.374664141464968e+00, 2.938163982698783e+00]
	var dd := [7.784695709041462e-03, 3.224671290700398e-01, 2.445134137142996e+00, 3.754408661907416e+00]
	var plow := 0.02425
	var phigh := 1.0 - plow
	var q: float
	if p < plow:
		q = sqrt(-2.0 * log(p))
		return (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / ((((dd[0] * q + dd[1]) * q + dd[2]) * q + dd[3]) * q + 1.0)
	if p <= phigh:
		q = p - 0.5
		var r := q * q
		return (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) * q / (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1.0)
	q = sqrt(-2.0 * log(1.0 - p))
	return -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) / ((((dd[0] * q + dd[1]) * q + dd[2]) * q + dd[3]) * q + 1.0)
