class_name PlayScore
extends RefCounted
## Round 9 (16 Dec, user decision): one score per play, from 0 to 1000, the same for training
## plays and the assessment: the difficulty at which the player would get 3 in 4 right.
## At one difficulty D:
##   score = 1000 x D + 83 x ln((R - g x N + 1/2) / (3 x (W + 1/2)))
## R right, W wrong (no answer is wrong), N all answers, g the luck of a random tap, 83 = 1000 / 12.
## When the difficulty changes during a play the same rule is solved answer by answer: the
## level L at which the expected right answers,
##   P(D) = g + (1 - g) / (1 + e^(-12 (L - D) - ln 3)),
## add up to the right answers, with the two 1/2s added at the play's hardest difficulty;
## score = 1000 x L, kept inside 0 to 1000.
## D is each answer's difficulty index (0 easiest settings, 1 hardest). Speed: in a timed game,
## when 19 of 20 right answers came faster than the time limit, D counts that faster time
## (never past the hardest setting). Catch games (Dual N-Back, Dual Task, Vigilance): each
## target is one question, right = caught - wrong taps (not below 0), no luck term. Taps under
## 150 ms are already wrong (TaskRunner); practice answers do not count.

const SLOPE := 12.0              # how fast right answers fall as the difficulty rises (simulated players, 16 Dec)
const TARGET_LOGIT := 1.0986123  # ln 3: 3 right answers for every wrong one
const SPEED_SHARE := 0.95        # 19 of 20 right answers
const MAX_SCORE := 1000


static func of_rows(spec: TaskSpec, rows: Array) -> int:
	## The score of these answers (trial rows), or -1 when none count.
	if spec.id == "route_planner":
		var routes := rows.filter(func(r): return not r.get("practice", false) and r.has("route_score"))
		if routes.is_empty():
			return -1
		var total := 0.0
		for route in routes:
			total += float(route.route_score)
		return clampi(roundi(total / routes.size()), 0, MAX_SCORE)
	var items := answers(spec, rows)
	if items.is_empty():
		return -1
	if spec.id == "flip_match":
		return roundi(MAX_SCORE * FlipMatch.efficiency(rows))
	return clampi(roundi(1000.0 * level(items)), 0, MAX_SCORE)


static func answers(spec: TaskSpec, rows: Array) -> Array:
	## [{d, right, count, g}]: one per answer, or one per difficulty in a catch game.
	var counted := rows.filter(func(r): return not bool(r.get("practice", false)))
	var out := []
	if counted.is_empty():
		return out
	var ds := difficulties(spec, counted)
	if TaskRunner.catch_game(spec):
		var by_d := {}
		for i in counted.size():
			var r: Dictionary = counted[i]
			var key := snappedf(float(ds[i]), 0.000001)
			var a: Array = by_d.get(key, [0, 0, 0])
			a[0] = int(a[0]) + int(r.get("targets", 0))
			a[1] = int(a[1]) + int(r.get("caught", 0))
			a[2] = int(a[2]) + int(r.get("false_taps", 0))
			by_d[key] = a
		for key in by_d:
			var a: Array = by_d[key]
			if int(a[0]) > 0:
				out.append({"d": float(key), "right": float(maxi(0, int(a[1]) - int(a[2]))), "count": float(a[0]), "g": 0.0})
		return out
	for i in counted.size():
		var r: Dictionary = counted[i]
		out.append({"d": float(ds[i]), "right": 1.0 if bool(r.get("success", false)) else 0.0, "count": 1.0, "g": luck(spec, r)})
	return out


static func difficulties(spec: TaskSpec, rows: Array) -> Array:
	## Each answer's difficulty index, with the speed rule in a game with a time limit.
	var ds := []
	for r in rows:
		ds.append(float(r.get("difficulty_index", 0.0)))
	var rule: Dictionary = spec.data["measures"]["success"]
	var k := str(rule.get("rt_dimension", ""))
	if str(rule.get("rule", "")) != "correct_within_limit" or not spec.dims().has(k):
		return ds
	var dim: Dictionary = spec.dims()[k]
	var span := float(dim["max"]) - float(dim["min"])
	if float(dim["step"]) >= 0.0 or span == 0.0:
		return ds   # only a time limit that gets shorter as the game gets harder
	var rts := []
	for r in rows:
		if bool(r.get("success", false)) and int(r.get("rt_ms", -1)) >= 0:
			rts.append(float(r["rt_ms"]))
	if rts.is_empty():
		return ds
	var fast := quantile(rts, SPEED_SHARE)
	var wsum := 0.0
	for kk in spec.dims():
		wsum += float(spec.weights().get(kk, 1.0))
	var share := float(spec.weights().get(k, 1.0)) / wsum if wsum > 0.0 else 0.0
	for i in rows.size():
		var dv: Dictionary = rows[i].get("difficulty", {})
		if not dv.has(k):
			continue
		var limit := float(dv[k])
		var t := maxf(float(dim["max"]), minf(limit, fast))
		ds[i] = float(ds[i]) + share * (t - limit) / span
	return ds


static func quantile(xs: Array, q: float) -> float:
	## The value below which a share q of xs lies (linear between neighbours).
	var v := xs.duplicate()
	v.sort()
	var pos := q * float(v.size() - 1)
	var lo := floori(pos)
	var hi := mini(lo + 1, v.size() - 1)
	return lerpf(float(v[lo]), float(v[hi]), pos - float(lo))


static func luck(spec: TaskSpec, r: Dictionary) -> float:
	if spec.generator_type() == "verbal_fluency":
		return 0.0
	## The chance a random tap is right: 1 / the choices that fit.
	match str(spec.data["input"].get("type", "")):
		"tap_sequence", "keyset", "go_nogo":
			return 0.0   # a whole order or set to get right; catch games count wrong taps instead
	if not bool(r.get("signal", true)):
		return 0.5   # a turn to hold back (Stroop's grey ink): tap or not, a coin toss
	if spec.id == "rule_switch":
		return 0.5   # the cue says which 2 of the 4 buttons can be right
	var n := int(r.get("options_n", 0))
	if n <= 0:   # an answer from before round 9 kept no count of its choices
		var dv: Dictionary = r.get("difficulty", {})
		n = int(dv.get("alternatives", dv.get("key_size", 0)))   # Choice Reaction, Symbol Coding
		if n <= 0:
			var opts = spec.data["input"].get("options", [])
			n = (opts as Array).size() if opts is Array else 0
		if n <= 0:
			n = 4   # Number Sprint's sums and Pair Association's words
	return clampf(float(r.get("accepted_n", 1)) / float(n), 0.0, 1.0) if n > 1 else 0.0


static func level(items: Array) -> float:
	## The level L (on the 0 to 1 difficulty scale) where expected and actual right answers meet.
	var n := 0.0
	var gsum := 0.0
	var dsum := 0.0
	var dmin := INF
	var dmax := -INF
	for it in items:
		n += float(it["count"])
		gsum += float(it["g"]) * float(it["count"])
		dsum += float(it["d"]) * float(it["count"])
		dmin = minf(dmin, float(it["d"]))
		dmax = maxf(dmax, float(it["d"]))
	if n <= 0.0:
		return 0.0
	var g0 := gsum / n
	var extra := 1.0 / (1.0 - g0)   # adds 1/2 right beyond luck and 1/2 wrong (the formula's 1/2s)
	var extra_right := extra - 0.5
	var lo := dmin - 3.0
	var hi := dmax + 3.0
	if _gap(items, lo, dmax, g0, extra, extra_right) <= 0.0:
		return lo   # no more right than luck gives
	if _gap(items, hi, dmax, g0, extra, extra_right) >= 0.0:
		return hi
	var lv := clampf(dsum / n, lo, hi)
	for i in 100:
		var f := _gap(items, lv, dmax, g0, extra, extra_right)
		if f > 0.0:
			lo = lv
		else:
			hi = lv
		var fp := _gap_slope(items, lv, dmax, g0, extra)
		var nxt := lv - f / fp if fp < -1e-12 else 0.5 * (lo + hi)
		if not (nxt > lo and nxt < hi):
			nxt = 0.5 * (lo + hi)
		if absf(nxt - lv) < 1e-10 or hi - lo < 1e-10:
			return nxt
		lv = nxt
	return lv


static func _sig(x: float) -> float:
	return 1.0 / (1.0 + exp(-x))


static func _gap(items: Array, lv: float, dmax: float, g0: float, extra: float, extra_right: float) -> float:
	## Right answers minus the right answers expected at level lv.
	var f := extra_right - extra * (g0 + (1.0 - g0) * _sig(SLOPE * (lv - dmax) + TARGET_LOGIT))
	for it in items:
		var g := float(it["g"])
		f += float(it["right"]) - float(it["count"]) * (g + (1.0 - g) * _sig(SLOPE * (lv - float(it["d"])) + TARGET_LOGIT))
	return f


static func _gap_slope(items: Array, lv: float, dmax: float, g0: float, extra: float) -> float:
	var s0 := _sig(SLOPE * (lv - dmax) + TARGET_LOGIT)
	var fp := -extra * (1.0 - g0) * SLOPE * s0 * (1.0 - s0)
	for it in items:
		var s := _sig(SLOPE * (lv - float(it["d"])) + TARGET_LOGIT)
		fp -= float(it["count"]) * (1.0 - float(it["g"])) * SLOPE * s * (1.0 - s)
	return fp
