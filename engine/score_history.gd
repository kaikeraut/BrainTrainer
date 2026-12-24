class_name ScoreHistory
extends RefCounted
## Round 9 (16 Dec, user decisions): every play's score (PlayScore, 0 to 1000) and the
## difficulty it reached, for Reports' "Your skills" and the two graphs on each game's page.
## The plays that count are the ones whose difficulty Profile kept
## (Reports.counts_for_difficulty), so the score graph and the difficulty graph show the
## same plays. Rows saved before round 9 have no "play_score": it is worked out from their
## saved answers. Compared only with the player's own plays.

const LAST_N := 3          # a Your skills bar: the average score of the last 3 plays
const ARROW_DAYS := 14     # the arrow compares with 2 weeks ago
const ARROW_MIN := 30      # points: a smaller change reads as "about the same"
const SHOWN := {"day": 14, "week": 12, "month": 12}   # the most dots a graph shows


static func plays(spec: TaskSpec, runs: Array, by_run: Dictionary) -> Array:
	## [{ts, score, reach}] oldest first: each play whose difficulty was kept and that has
	## a score. ts is when the play started; reach the difficulty kept after it (0..1).
	var out: Array = []
	for r in runs:
		if str(r.get("task_id", "")) != spec.id or not Reports.counts_for_difficulty(spec, r):
			continue
		var sc := run_score(spec, r, by_run)
		if sc < 0:
			continue
		var sm = r.get("summary", {})
		var kept := float(r.get("kept_reach", -1.0)) if r.get("kept_reach") != null else -1.0
		var reach := kept if kept >= 0.0 else (float(sm.get("reach", 0.0)) if sm is Dictionary else 0.0)
		out.append({"ts": str(r.get("started_at", r.get("ended_at", ""))), "score": sc, "reach": reach})
	out.sort_custom(func(a, b): return str(a["ts"]) < str(b["ts"]))
	return out


static func needs_answers(runs: Array, tests: Array) -> bool:
	## True when some row has no saved score, so the answers must be read to work it out.
	for r in runs:
		if r.get("play_score") == null:
			return true
	for a in tests:
		if a.get("play_score") == null:
			return true
	return false


static func run_score(spec: TaskSpec, run: Dictionary, by_run: Dictionary) -> int:
	## The play's saved score, or one worked out from its answers (rows before round 9).
	if run.get("play_score") != null:
		return int(run["play_score"])
	return PlayScore.of_rows(spec, by_run.get(str(run.get("id", "")), []))


static func test_score(spec: TaskSpec, row: Dictionary, tests: Array, runs: Array, by_run: Dictionary) -> int:
	## An assessment's score: saved since round 9. Before that it is worked out from the
	## answers of its parts: the game's assessment runs that ended after the assessment
	## before it and by the time this one was saved.
	if row.get("play_score") != null:
		return int(row["play_score"])
	var ts := str(row.get("ts", ""))
	var since := ""
	for a in tests:
		var t := str(a.get("ts", ""))
		if str(a.get("task_id", "")) == spec.id and t < ts and t > since:
			since = t
	var rows: Array = []
	for r in runs:
		if str(r.get("task_id", "")) != spec.id or str(r.get("mode", "")) != "assessment" or bool(r.get("aborted", false)):
			continue
		var end := str(r.get("ended_at", ""))
		if end > since and end <= ts:
			rows.append_array(by_run.get(str(r.get("id", "")), []))
	return PlayScore.of_rows(spec, rows)


static func latest_reassessment(spec: TaskSpec, current: Array, tests: Array, runs: Array, by_run: Dictionary, bias: int) -> String:
	var own := SkillView.own_rows(spec, current)
	if own.is_empty() or bool(own.back().get("is_baseline", own.size() == 1)):
		return ""
	var latest: Dictionary = own.back()
	var score := test_score(spec, latest, tests, runs, by_run)
	var day := SkillView.day_text(str(latest.ts), bias)
	return "%s · %d / 1000" % [day, score] if score >= 0 else day


static func start_score(spec: TaskSpec, tests: Array, runs: Array, by_run: Dictionary) -> int:
	## The score of the game's first assessment that counts now (its starting point), or -1.
	## A game with no assessment (v2 item 2, Word Recall): its first play's score.
	if not spec.data.has("assessment"):
		var ps := plays(spec, runs, by_run)
		return int(ps[0]["score"]) if not ps.is_empty() else -1
	var own := SkillView.own_rows(spec, Tasks.rows_in_band(tests))
	if own.is_empty():
		return -1
	return test_score(spec, own[0], tests, runs, by_run)


static func average_last(ps: Array, before_ts: String = "") -> float:
	## The average score of the last LAST_N plays (only plays before before_ts when it is
	## given), or -1 with none.
	var xs: Array = []
	for i in range(ps.size() - 1, -1, -1):
		if before_ts != "" and str(ps[i]["ts"]) >= before_ts:
			continue
		xs.append(float(ps[i]["score"]))
		if xs.size() == LAST_N:
			break
	if xs.is_empty():
		return -1.0
	var s := 0.0
	for x in xs:
		s += float(x)
	return s / xs.size()


static func skills(specs: Array, runs: Array, by_run: Dictionary, reach_of: Dictionary, now_unix: int) -> Array:
	## Your skills (Reports): [{spec, score, before, trend, reach, tag}] for each game with a
	## scored play, highest score first (ties in the order of specs). score: the average of
	## the last 3 plays; before: the same 2 weeks ago (-1 with no play then); trend "up",
	## "down", "same", or "" with nothing to compare; reach: the difficulty reached now
	## (reach_of, else the last play's); tag "well" for the top 2 and "more" for the bottom 2
	## (1 each with 2 or 3 games, none with 1).
	var cut := Time.get_datetime_string_from_unix_time(now_unix - ARROW_DAYS * SkillView.DAY, true)
	var out: Array = []
	for i in specs.size():
		var spec: TaskSpec = specs[i]
		var ps := plays(spec, runs, by_run)
		if ps.is_empty():
			continue
		var score := average_last(ps)
		var before := average_last(ps, cut)
		var trend := ""
		if before >= 0.0:
			var dv := roundf(score) - roundf(before)
			trend = "up" if dv >= ARROW_MIN else ("down" if dv <= -ARROW_MIN else "same")
		var reach := float(reach_of[spec.id]) if reach_of.has(spec.id) else float(ps[-1]["reach"])
		out.append({"spec": spec, "score": score, "before": before, "trend": trend, "reach": reach, "tag": "", "i": i})
	out.sort_custom(func(a, b): return roundf(a["score"]) > roundf(b["score"]) or (roundf(a["score"]) == roundf(b["score"]) and a["i"] < b["i"]))
	var k := mini(2, out.size() / 2)
	for j in out.size():
		if j < k:
			out[j]["tag"] = "well"
		elif j >= out.size() - k:
			out[j]["tag"] = "more"
	return out


static func buckets(ps: Array, kind: String, b: int) -> Array:
	## The graphs' dots: [{key, label, score, reach, n}] oldest first, one per day, week
	## (Monday to Sunday) or month with plays, each the average of its plays; at most
	## SHOWN[kind] of the latest. Dates are on the phone's clock.
	var groups := {}
	for p in ps:
		var day := Reports.local_day(str(p["ts"]), b)
		var key := day
		if kind == "week":
			var u := Time.get_unix_time_from_datetime_string(day)
			var wd := int(Time.get_date_dict_from_unix_time(u)["weekday"])   # 0 = Sunday
			key = Time.get_date_string_from_unix_time(u - ((wd + 6) % 7) * SkillView.DAY)
		elif kind == "month":
			key = day.substr(0, 7)
		if not groups.has(key):
			groups[key] = {"score": 0.0, "reach": 0.0, "n": 0}
		groups[key]["score"] += float(p["score"])
		groups[key]["reach"] += float(p["reach"])
		groups[key]["n"] += 1
	var keys := groups.keys()
	keys.sort()
	keys = keys.slice(maxi(0, keys.size() - int(SHOWN.get(kind, 14))))
	var out: Array = []
	var last_year := str(keys[-1]).substr(0, 4) if not keys.is_empty() else ""
	for key in keys:
		var g: Dictionary = groups[key]
		var n := int(g["n"])
		out.append({"key": str(key), "label": _label(str(key), kind, last_year), "score": float(g["score"]) / n, "reach": float(g["reach"]) / n, "n": n})
	return out


static func week(specs: Array, runs: Array, by_run: Dictionary, b: int, now_unix: int) -> Array:
	## Home's This week (round 10, 16 Dec, user decision): [{day, score, today, future}]
	## Monday to Sunday of this week on the phone's clock. A day's score is the average of
	## the games played that day, each game counted once with its average for the day (that
	## day's dot on the game's page); -1 for a day without a scored play.
	var today := Time.get_date_string_from_unix_time(now_unix + b * 60)
	var u := Time.get_unix_time_from_datetime_string(today)
	var wd := int(Time.get_date_dict_from_unix_time(u)["weekday"])   # 0 = Sunday
	var monday := u - ((wd + 6) % 7) * SkillView.DAY
	var days: Array = []
	for i in 7:
		days.append(Time.get_date_string_from_unix_time(monday + i * SkillView.DAY))
	var games := {}   # day -> [average of each game played that day]
	for spec in specs:
		var per_day := {}   # day -> [sum, n] for this game
		for p in plays(spec, runs, by_run):
			var day := Reports.local_day(str(p["ts"]), b)
			if not days.has(day):
				continue
			if not per_day.has(day):
				per_day[day] = [0.0, 0]
			per_day[day][0] += float(p["score"])
			per_day[day][1] += 1
		for day in per_day:
			if not games.has(day):
				games[day] = []
			games[day].append(float(per_day[day][0]) / int(per_day[day][1]))
	var out: Array = []
	for day in days:
		var score := -1.0
		if games.has(day):
			var s := 0.0
			for v in games[day]:
				s += float(v)
			score = s / (games[day] as Array).size()
		out.append({"day": day, "score": score, "today": day == today, "future": day > today})
	return out


static func _label(key: String, kind: String, last_year: String) -> String:
	## "14 Dec" for a day or the Monday of a week, "Dec" for a month ("Dec 2026" when the
	## latest dot is in another year).
	if kind == "month":
		var m := str(SkillView.MONTHS[int(key.substr(5, 2)) - 1])
		return m if key.substr(0, 4) == last_year else "%s %s" % [m, key.substr(0, 4)]
	return SkillView.day_of(Time.get_unix_time_from_datetime_string(key))


static func axis(vals: Array, step0: float, top: float) -> Array:
	## Tick values for a graph from 0 to top (top = 10 steps of step0): the first of steps
	## 1, 2, 2.5, 5 and 10 times step0 that covers the values in 4 steps or fewer, from
	## below the lowest value to above the highest. At least 2 ticks.
	if vals.is_empty():
		return [0.0, top]
	var lo_v := clampf(float(vals.min()), 0.0, top)
	var hi_v := clampf(float(vals.max()), 0.0, top)
	var step := top
	var lo := 0.0
	var hi := top
	for m in [1.0, 2.0, 2.5, 5.0, 10.0]:
		step = step0 * m
		lo = floorf(lo_v / step + 1e-9) * step
		hi = ceilf(hi_v / step - 1e-9) * step
		if hi - lo < step - 1e-9:
			if hi + step <= top + 1e-9:
				hi += step
			else:
				lo -= step
		if (hi - lo) / step <= 4.0 + 1e-9:
			break
	var out: Array = []
	var n := int(round((hi - lo) / step))
	for i in n + 1:
		out.append(lo + step * i)
	return out
