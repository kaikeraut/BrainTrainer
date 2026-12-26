class_name SkillView
extends RefCounted
## Round 7 (14 Dec, mockups 1 to 5): what Profile, a skill's page and Reports say,
## in plain words and in each game's own unit. Pure functions over stored rows,
## so the tests check the sentences with real numbers. The screens only lay out
## what these return.

const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const WEEKDAYS := ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const NUMBER_WORDS := ["no", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten"]
const ORDINALS := ["", "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth"]
const DAY := 86400
const SURE_MIN := 10   # a confidence level shows once it has this many answers (mockup 5)

## Mistakes in training, per game (Reports). "tap": a part of "You tapped A, and B."
## with a counted noun; "say": its own sentence after "Once" / "Twice" / "3 times".
const OMISSION := ["say", "you didn't answer before time ran out"]
const MISTAKES := {
	"spatial_span": {"order": ["tap", "square", "out of order"], "intrusion": ["tap", "square", "that hadn't lit up"],
		"timeout_partial": ["say", "time ran out before you finished"], "omission": OMISSION},
	"grid_recall": {"commission": ["say", "you tapped a square that hadn't lit up"], "omission": ["say", "you missed a square that lit up"]},
	"dual_nback": {"commission": ["say", "you tapped when there was no match"], "omission": ["say", "you missed a match"]},
	"dual_task": {"commission": ["say", "you tapped a key you didn't need"], "omission": ["say", "you missed a vowel or an even digit"]},
	"choice_reaction": {"wrong_choice": ["tap", "wrong colour", ""], "omission": OMISSION},
	"stroop_gonogo": {"wrong_choice": ["tap", "wrong colour", ""], "commission": ["tap", "grey word", ""], "omission": OMISSION},
	"flanker_search": {"wrong_choice": ["say", "you tapped the wrong direction"], "omission": OMISSION},
	"matrix_completion": {"wrong_choice": ["say", "you picked a figure that didn't fit"], "omission": OMISSION},
	"mental_rotation": {"wrong_choice": ["say", "you mixed up same and mirror"], "omission": OMISSION},
	"number_sprint": {"wrong_choice": ["say", "you tapped a wrong answer"], "omission": OMISSION},
	"pair_association": {"wrong_choice": ["say", "you picked the wrong word"], "omission": OMISSION},
	"flip_match": {"wrong_choice": ["say", "the two pictures were different"], "omission": OMISSION},
	"group_it": {"wrong_choice": ["say", "a word or its group was incorrect"], "omission": OMISSION},
	"vocabulary": {"wrong_choice": ["say", "the word did not match the requested meaning"], "omission": OMISSION},
	"analogical_reasoning": {"wrong_choice": ["say", "the second pair did not match the first relationship"], "omission": OMISSION},
	"number_patterns": {"wrong_choice": ["say", "the number did not fit the pattern"], "omission": OMISSION},
	"number_estimation": {"wrong_choice": ["say", "the dot count was different"], "omission": OMISSION},
	"shown_picture": {"wrong_choice": ["say", "that picture was not in the shown set"], "omission": OMISSION},
	"missing_picture": {"wrong_choice": ["say", "that picture was in the shown set"], "omission": OMISSION},
	"names_faces": {"wrong_choice": ["say", "you picked the wrong match"], "omission": OMISSION},
	"reading": {"wrong_choice": ["say", "you picked the wrong answer"], "omission": OMISSION},
	"listening": {"wrong_choice": ["say", "you picked the wrong answer"], "omission": OMISSION},
	"rule_switch": {"wrong_choice": ["say", "you tapped the wrong answer"], "omission": OMISSION},
	"symbol_coding": {"wrong_choice": ["say", "you tapped the wrong digit"], "omission": OMISSION},
	"vigilance_stream": {"commission": ["say", "you tapped a letter that wasn't X"], "omission": ["say", "you missed an X"]},
}
const ANTICIPATION := ["say", "you tapped before the item appeared"]


# ---- dates and times on the phone's clock (rows are stored in UTC) ----

static func bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0))


static func local_unix(ts: String, b: int) -> int:
	return Time.get_unix_time_from_datetime_string(ts) + b * 60


static func day_of(u: int) -> String:
	## u: a unix time already on the local clock -> "14 Dec".
	var d := Time.get_date_dict_from_unix_time(u)
	return "%d %s" % [int(d["day"]), MONTHS[int(d["month"]) - 1]]


static func day_text(ts: String, b: int) -> String:
	return day_of(local_unix(ts, b))


static func time_text(ts: String, b: int) -> String:
	var t := Time.get_time_dict_from_unix_time(local_unix(ts, b))
	return "%d:%02d" % [int(t["hour"]), int(t["minute"])]


static func today(b: int) -> String:
	return Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_system()) + b * 60)


static func week_label(monday: String) -> String:
	## "14–20 Dec", or "28 Dec–3 Jan" across months.
	var u := Time.get_unix_time_from_datetime_string(monday)
	var a := Time.get_date_dict_from_unix_time(u)
	var z := Time.get_date_dict_from_unix_time(u + 6 * DAY)
	if int(a["month"]) == int(z["month"]):
		return "%d–%d %s" % [int(a["day"]), int(z["day"]), MONTHS[int(z["month"]) - 1]]
	return "%s–%s" % [day_of(u), day_of(u + 6 * DAY)]


static func count_word(n: int) -> String:
	return NUMBER_WORDS[n] if n >= 0 and n < NUMBER_WORDS.size() else str(n)


static func times_word(n: int) -> String:
	return "once" if n == 1 else ("twice" if n == 2 else "%d times" % n)


static func join_and(parts: Array) -> String:
	## "a", "a and b", "a, b and c" (mockup 4: "(5, 5 and 3)").
	if parts.size() <= 1:
		return "" if parts.is_empty() else str(parts[0])
	return ", ".join(PackedStringArray(parts.slice(0, parts.size() - 1).map(func(p): return str(p)))) + " and " + str(parts[-1])


static func plural(n: int, noun: String) -> String:
	## "1 square", "3 squares"; the last word takes the s ("wrong colours").
	if n == 1:
		return "1 " + noun
	var w := noun.split(" ")
	w[w.size() - 1] = w[w.size() - 1] + "s"
	return "%d %s" % [n, " ".join(w)]


# ---- games and skills ----

static func unlock_order(specs: Array) -> Array:
	## Unlock level, then manifest order (Profile groups and Reports cards).
	var idx: Array = []
	for i in specs.size():
		idx.append([SessionPlanner.unlock_level(specs[i]), i, specs[i]])
	idx.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	return idx.map(func(e): return e[2])


static func game_of(skill_id: String, game_id := "") -> TaskSpec:
	## Listening and Reading share Verbal Memory. Keep the selected game's history.
	if game_id != "":
		var selected := Tasks.get_spec(game_id)
		if selected and skill_id in selected.data["targets"]["primary"]:
			return selected
	for s in Tasks.scored():
		if (s.data["targets"]["primary"] as Array).has(skill_id):
			return s
	return null


static func first_skill(spec: TaskSpec) -> String:
	var p: Array = spec.data["targets"]["primary"]
	return str(p[0]) if not p.is_empty() else ""


static func group_name(skill_id: String) -> String:
	for g in Tasks.skill_groups():
		if (g["skills"] as Array).has(skill_id):
			return str(g["name"])
	return ""


# ---- assessments ----

static func own_rows(spec: TaskSpec, rows: Array) -> Array:
	## This game's stored results that count now, oldest first.
	var own := rows.filter(func(r): return str(r.get("task_id", "")) == spec.id and not bool(r.get("provisional", false)))
	own.sort_custom(func(a, b): return str(a.get("ts", "")) < str(b.get("ts", "")))
	return own


static func z_change(spec: TaskSpec, start: Dictionary, row: Dictionary) -> float:
	## The change from the start in typical day-to-day swings, + = better.
	return (AbilityIndex.signed_score(row) - AbilityIndex.signed_score(start)) / float(spec.data["assessment"]["sigma_ref"])


static func index_of(z: float) -> float:
	return 100.0 + 15.0 * clampf(z, -3.0, 3.0)


static func score_status(spec: TaskSpec, rows: Array, parts_done: int, now_score: float, start_score: int, b: int) -> Array:
	## Profile's lines under a game (round 10, 16 Dec, user decision): scores out of 1000
	## instead of the game's own units. now_score: the average of the last 3 plays, as on
	## Reports (-1 with none); start_score: the first assessment's score (-1 with none).
	## [{kind, text}], kind: "score", "start", "parts" or "none".
	## A game with no assessment (v2 item 2, Word Recall): its first play is its starting point.
	if not spec.data.has("assessment"):
		if now_score < 0.0:
			return [{"kind": "none", "text": "Starting point: your first play"}]
		return [{"kind": "score", "text": "Score now %d · Starting point %d" % [int(round(now_score)), start_score]}]
	var own := own_rows(spec, rows)
	var out: Array = []
	if now_score >= 0.0 and not own.is_empty() and start_score >= 0:
		return [{"kind": "score", "text": "Score now %d · Starting point %d" % [int(round(now_score)), start_score]}]
	if now_score >= 0.0:
		out.append({"kind": "score", "text": "Score now %d" % int(round(now_score))})
	if not own.is_empty():
		var day := day_text(str(own[0]["ts"]), b)
		# a test from before scores whose answers are gone has no score: just its day
		out.append({"kind": "start", "text": ("Starting point (%s): %d" % [day, start_score]) if start_score >= 0 else "Starting point measured on %s" % day})
	elif parts_done > 0:
		out.append({"kind": "parts", "text": "Starting point: %d of %d parts done" % [parts_done, Profile.PARTS]})
	else:
		out.append({"kind": "none", "text": "Starting point not measured yet"})
	return out


static func tries(spec: TaskSpec, row: Dictionary) -> Array:
	## A ladder result's tries in the order played, as the highest level passed
	## in each: [3, 3, 1]. The average of their scores is the result.
	var det: Dictionary = row.get("details", {})
	var scores: Array = (det.get("climbs", []) as Array).duplicate()
	if bool(det.get("open_counted", false)) and det.get("open_climb") != null:
		scores.append(det["open_climb"])
	return scores.map(func(x): return int(floor(float(x) + 1e-6)))


static func try_value(spec: TaskSpec, level: int) -> int:
	## A level passed, in the game's unit (squares, pairs); 0 when nothing passed.
	if PlainUnits.kind(spec) != "ladder_dim":
		return level
	if level < 1:
		return 0
	var levels: Array = spec.data["assessment"]["levels"]
	return int(levels[mini(level, levels.size()) - 1][str(PlainUnits.unit(spec)["dimension"])])


static func start_detail(spec: TaskSpec, row: Dictionary, b: int) -> String:
	## Under "Starting point" on the skill page (mockup 2): "From your first
	## assessment on 14 Dec: you repeated 5 squares in a row twice, and 3 once."
	var head := "From your first assessment on %s" % day_text(str(row["ts"]), b)
	var det: Dictionary = row.get("details", {})
	var u := PlainUnits.unit(spec)
	match PlainUnits.kind(spec):
		"ladder_dim", "ladder_level":
			var t := tries(spec, row)
			if t.is_empty():
				return head + "."
			var counts := {}
			for x in t:
				counts[x] = int(counts.get(x, 0)) + 1
			var vals := counts.keys()
			vals.sort()
			vals.reverse()
			var dim := PlainUnits.kind(spec) == "ladder_dim"
			var parts: Array = []
			for i in vals.size():
				var lv := int(vals[i])
				var n := int(counts[lv])
				var what := ""
				if dim:
					var v := try_value(spec, lv)
					what = ("%s %d %s" % [str(u["did"]), v, str(u["phrase"])]) if i == 0 else str(v)
					if v == 0:
						what = ("%s fewer than %d %s" % [str(u["did"]), try_value(spec, 1), str(u["name"])]) if i == 0 else "fewer than %d" % try_value(spec, 1)
				else:
					what = ("passed level %d" % lv) if i == 0 else "level %d" % lv
					if lv == 0:
						what = "didn't pass level 1" if i == 0 else "none"
				var when := times_word(n)
				if vals.size() == 1:
					when = "in each try" if n > 1 else ""
				parts.append((what + " " + when).strip_edges())
			var body: String = parts[0] if parts.size() == 1 else ", ".join(PackedStringArray(parts.slice(0, parts.size() - 1))) + ", and " + str(parts[-1])
			return "%s: you %s." % [head, body]
		"seconds":
			return "%s: %s." % [head, _speed_detail(spec, det)]
		"percent_right":
			if det.has("targets"):   # round 8: Dual Task counts only what you should tap
				return "%s: you got %d of %d right taps, and %s." % [head, int(det.get("caught", 0)), int(det.get("targets", 0)), plural(int(det.get("false_taps", 0)), "wrong tap")]
			return "%s: %d of %d answers right." % [head, int(round(float(det.get("accuracy", 0.0)) * float(det.get("trials", 0)))), int(det.get("trials", 0))]
		"points":
			return "%s: you tapped %d of %d X's, and %s." % [head, int(det.get("hits", 0)), int(det.get("signals", 0)), plural(int(det.get("false_alarms", 0)), "other letter")]
	return head + "."


static func _speed_detail(spec: TaskSpec, det: Dictionary) -> String:
	## "0.85 s per answer, 81% right"; a game scored on time alone: "92% right".
	var acc := "%d%% right" % int(round(float(det.get("accuracy", 0.0)) * 100.0))
	if str(spec.data["assessment"].get("score", "")) == "rt_median":
		return acc
	return "%s s per answer, %s" % [PlainUnits.seconds(float(det.get("rt_median_ms", 0.0)) / 1000.0), acc]


static func due(task_id: String, b: int) -> Dictionary:
	## The next assessment: {has, now, text "by 28 Dec" | "due now"}. It can come
	## sooner, after 10 sessions.
	var meta: Dictionary = Profile.assessment_meta.get(task_id, {})
	if int(meta.get("count", 0)) < 1:
		return {"has": false, "now": false, "text": ""}
	if Profile.assessment_status(task_id) == "due":
		return {"has": true, "now": true, "text": "due now"}
	var u := Time.get_unix_time_from_datetime_string(str(meta["ts"])) + Profile.REASSESS_DAYS * DAY + b * 60
	return {"has": true, "now": false, "text": "by " + day_of(u)}


static func assessment_result_text(spec: TaskSpec, own: Array, row: Dictionary) -> String:
	## After an assessment. Round 9 (16 Dec): its score, on the same scale as every play.
	## The first one in a game is the starting point: "Your score is 365. That's your
	## starting point: you'll see it on the game's page in Reports." Later ones name the
	## first one's score: "Your score is 412. Your first assessment scored 365." A row with
	## no score keeps the words of mockups 6 and 7 ("Your starting point is about 4
	## squares. You'll find it on Profile."). own: this game's rows that count now.
	var start: Dictionary = own[0] if not own.is_empty() else row
	var first := str(start.get("id", "")) == str(row.get("id", ""))
	var score := int(row["play_score"]) if row.get("play_score") != null else -1
	if score >= 0:
		if first:
			return "Your score is %d. That's your starting point: you'll see it on the game's page in Reports." % score
		var was := int(start["play_score"]) if start.get("play_score") != null else ScoreHistory.test_score(
			spec, start, Store.read_all("assessments"), Store.read_all("task_runs"), Reports.trials_by_run(Store.read_all("trials")))
		return "Your score is %d. Your first assessment scored %d." % [score, was] if was >= 0 else "Your score is %d." % score
	if first:
		return "Your starting point is %s. You'll find it on Profile." % PlainUnits.short_text(spec, float(row["raw_score"]))
	var z := z_change(spec, start, row)
	return PlainUnits.compare_text(spec, float(start["raw_score"]), float(row["raw_score"]), z, index_of(z)) + "."


static func last_result_text(spec: TaskSpec, own: Array) -> String:
	## Assessments page (mockup 6): "about 5 squares" from the latest assessment.
	if own.is_empty():
		return ""
	var latest: Dictionary = own[-1]
	return PlainUnits.short_text(spec, float(latest["raw_score"]), index_of(z_change(spec, own[0], latest)))


static func latest_detail(spec: TaskSpec, start: Dictionary, latest: Dictionary, b: int) -> String:
	## Skill page, Latest assessment (mockup 2): "About 5 squares on 28 Dec, about 4
	## at the start on 14 Dec."
	var now := _with_about(spec, float(latest["raw_score"]), true, index_of(z_change(spec, start, latest)))
	var was := _with_about(spec, float(start["raw_score"]), false)
	return "%s on %s, %s at the start on %s." % [now.substr(0, 1).to_upper() + now.substr(1), day_text(str(latest["ts"]), b), was, day_text(str(start["ts"]), b)]


static func _with_about(spec: TaskSpec, raw: float, with_unit: bool, index: float = 100.0) -> String:
	match PlainUnits.kind(spec):
		"ladder_dim":
			var v := PlainUnits.value(spec, raw)
			var n := str(int(round(v))) if absf(v - round(v)) < 0.05 else "about %d" % int(round(v))
			return (n + " " + str(PlainUnits.unit(spec)["name"])) if with_unit else n
		"ladder_level":
			return ("level %d" % int(round(raw))) if absf(raw - round(raw)) < 0.05 else "about level %d" % int(round(raw))
		"seconds":
			return PlainUnits.seconds(raw / 1000.0) + " s"
		"percent_right":
			return "%d%% right" % int(round(raw * 100.0)) if with_unit else "%d%%" % int(round(raw * 100.0))
	return "%d%s" % [int(round(index)), " on this game's own scale" if with_unit else ""]


static func trend(spec: TaskSpec, own: Array) -> Dictionary:
	## From 3 assessments on (mockup 4): the change per month in the game's unit,
	## from a straight line through all of them. {has, z_week, text}.
	if own.size() < 3:
		return {"has": false, "z_week": 0.0, "text": ""}
	var start: Dictionary = own[0]
	var t0 := float(Time.get_unix_time_from_datetime_string(str(start["ts"])))
	var vpts: Array = []
	var zpts: Array = []
	for r in own:
		var t := float(Time.get_unix_time_from_datetime_string(str(r["ts"])))
		var z := z_change(spec, start, r)
		vpts.append({"ts_unix": t, "value": PlainUnits.value(spec, float(r["raw_score"]), index_of(z))})
		zpts.append({"ts_unix": t, "value": z})
	var per_month := AbilityIndex.slope_per_week(vpts) * 30.0 / 7.0
	var z_week := AbilityIndex.slope_per_week(zpts)
	return {"has": true, "z_week": z_week, "text": trend_words(spec, per_month)}


static func trend_words(spec: TaskSpec, per_month: float) -> String:
	## "up about 1 square a month", "about 0.05 s faster a month", "steady".
	var k := PlainUnits.kind(spec)
	if k == "seconds":
		var s := absf(per_month)
		if s < 0.005:
			return "steady"
		return "about %s s %s a month" % [PlainUnits.seconds(s), "faster" if per_month < 0.0 else "slower"]
	var n := int(round(absf(per_month)))
	if n == 0:
		return "steady"
	var way := "up" if per_month > 0.0 else "down"
	match k:
		"ladder_dim":
			return "%s about %d %s a month" % [way, n, unit_noun(spec, n)]
		"ladder_level":
			return "%s about %s a month" % [way, plural(n, "level")]
		"percent_right":
			return "%s about %d%% a month" % [way, n]
	return "%s about %s a month" % [way, plural(n, "point")]


static func unit_noun(spec: TaskSpec, n: int) -> String:
	## The unit's name for n: "squares", "1 square", "1 step back".
	var name := str(PlainUnits.unit(spec).get("name", ""))
	if n != 1:
		return name
	return str({"squares": "square", "pairs": "pair", "steps back": "step back"}.get(name, name))


static func most_improved(specs: Array, rows: Array) -> Array:
	## Profile, At a glance (mockup 1): skills whose game has 3 or more assessments
	## and is going up, the steepest first (in typical swings a week), at most 3.
	var out: Array = []
	for s in specs:
		var own := own_rows(s, rows)
		var t := trend(s, own)
		if t["has"] and float(t["z_week"]) > 0.0 and t["text"] != "steady":
			out.append({"skill": first_skill(s), "task_id": s.id, "text": str(t["text"]), "z_week": float(t["z_week"])})
	out.sort_custom(func(a, b): return a["z_week"] > b["z_week"])
	return out.slice(0, 3)


static func any_with_three(specs: Array, rows: Array) -> bool:
	for s in specs:
		if own_rows(s, rows).size() >= 3:
			return true
	return false


static func next_due_all(specs: Array, b: int) -> String:
	## "by 28 Dec": the soonest next assessment among games with a starting point.
	var best := -1
	for s in specs:
		var meta: Dictionary = Profile.assessment_meta.get(s.id, {})
		if int(meta.get("count", 0)) < 1:
			continue
		if Profile.assessment_status(s.id) == "due":
			return "now"
		var u := Time.get_unix_time_from_datetime_string(str(meta["ts"])) + Profile.REASSESS_DAYS * DAY
		if best < 0 or u < best:
			best = u
	return "" if best < 0 else "by " + day_of(best + b * 60)


# ---- At a glance ----

static func glance(skills: Array) -> Dictionary:
	## Strongest here and Most room to grow (Profile, mockup 1). Round 9 (16 Dec): from the
	## same score as Reports' Your skills, the average of each game's last 3 plays. skills:
	## ScoreHistory.skills rows, highest first. Each game once, named by its first skill;
	## up to 3 in each list, and none until 2 games have a score.
	var k := mini(3, skills.size() / 2)
	var hi: Array = []
	var lo: Array = []
	for i in k:
		hi.append(_glance_item(skills[i]))
		lo.append(_glance_item(skills[skills.size() - 1 - i]))
	return {"strongest": hi, "room": lo, "trained": skills.size()}


static func _glance_item(r: Dictionary) -> Dictionary:
	var spec: TaskSpec = r["spec"]
	return {"skill": first_skill(spec), "task_id": spec.id, "score": int(round(float(r["score"])))}


# ---- Difficulty reached, setting by setting (mockup 2) ----

static func weight_words(w: float) -> String:
	if is_equal_approx(w, 1.0):
		return ""
	if is_equal_approx(w, 2.0):
		return "counts twice"
	if is_equal_approx(w, 3.0):
		return "counts three times"
	if is_equal_approx(w, 1.5):
		return "counts one and a half times"
	if is_equal_approx(w, 0.5):
		return "counts half"
	return "counts %s times" % str(w)


static func settings_rows(spec: TaskSpec, d: Dictionary) -> Array:
	## [{label, yours, share 0..1, range "2 → 12", weight, weight_words}].
	var out: Array = []
	for k in spec.dims():
		var dim: Dictionary = spec.dims()[k]
		var w := float(spec.weights().get(k, 1.0))
		var v := float(d.get(k, dim["start"]))
		var share := clampf((v - float(dim["min"])) / (float(dim["max"]) - float(dim["min"])), 0.0, 1.0)
		out.append({"label": spec.dim_label(k), "yours": spec.format_dim(k, d.get(k, dim["start"])), "share": share,
			"range": _range(spec, k, dim), "weight": w, "weight_words": weight_words(w)})
	return out


static func _range(spec: TaskSpec, k: String, dim: Dictionary) -> String:
	## "2 → 12", "3×3 → 5×5"; times keep the same decimals on both sides: "1.0 s → 0.4 s".
	var a := spec.format_dim(k, dim["min"])
	var z := spec.format_dim(k, dim["max"])
	if str(dim.get("unit", "")) == "ms":
		var na := a.split("\u00a0")[0]
		var nz := z.split("\u00a0")[0]
		var da := na.split(".")[1].length() if na.contains(".") else 0
		var dz := nz.split(".")[1].length() if nz.contains(".") else 0
		var dd := maxi(da, dz)
		if dd > 0:
			a = ("%." + str(dd) + "f") % float(na) + "\u00a0s"
			z = ("%." + str(dd) + "f") % float(nz) + "\u00a0s"
	return "%s → %s" % [a, z]


static func formula(spec: TaskSpec, d: Dictionary) -> String:
	## "(10% + 10% + 33% + 0%) ÷ 4 = 13%". A setting that counts twice appears
	## twice; one that counts 1.5 times shows as "1.5 × 0%".
	var terms: Array = []
	var wsum := 0.0
	for r in settings_rows(spec, d):
		var w := float(r["weight"])
		var p := "%d%%" % int(round(float(r["share"]) * 100.0))
		wsum += w
		if is_equal_approx(w, round(w)):
			for i in int(round(w)):
				terms.append(p)
		else:
			terms.append("%s × %s" % [str(w), p])
	var total := int(round(spec.composite(d) * 100.0))
	var div := str(int(round(wsum))) if is_equal_approx(wsum, round(wsum)) else str(wsum)
	return "(%s) ÷ %s = %d%%" % [" + ".join(PackedStringArray(terms)), div, total]


static func training_note(spec: TaskSpec, d: Dictionary, start_row: Dictionary) -> String:
	## Why training sits below the assessment (mockup 2).
	var out := "Training stays a little below your best on purpose, so you get about 3 in 4 right."
	if PlainUnits.kind(spec) != "ladder_dim" or start_row.is_empty():
		return out
	var dim := str(PlainUnits.unit(spec)["dimension"])
	if not d.has(dim):
		return out
	var train := int(d[dim])
	var best := PlainUnits.value(spec, float(start_row["raw_score"]))
	if float(train) < best - 0.25:
		var b := str(int(round(best))) if absf(best - round(best)) < 0.05 else "about %d" % int(round(best))
		out += " That is why it is at %d %s while your assessment reached %s." % [train, str(PlainUnits.unit(spec)["name"]), b]
	return out


# ---- Plain lines under Difficulty reached (round 9, 16 Dec: "Use plain lines") ----

## One line for each way a game gets harder: [what changes, the word for its hardest
## value, and words after a value when the value alone reads oddly].
const HARDER := {
	"word_recall": {"words": ["More words to remember", "most", " words"]},   # v2 item 2
	"pair_review": {"new_pairs": ["More new pairs each day", "most", " new pairs"]},   # v2 item 3
	"choice_reaction": {"alternatives": ["More colours to choose from", "most"],
		"foreperiod_max_ms": ["Longer pauses before the circle", "longest"],
		"response_window_ms": ["Less time to answer", "least"]},
	"dual_nback": {"n": ["More steps back", "most"],
		"isi_ms": ["Less time between squares", "least"],
		"modalities_count": ["More things to match", "most"]},
	"dual_task": {"isi_ms": ["Less time between turns", "least"],
		"target_rate": ["Fewer vowels and even digits", "fewest"],
		"exposure_ms": ["Less time on screen", "least"]},
	"flanker_search": {"flankers": ["More arrows in the row", "most"],
		"incongruent_ratio": ["More side arrows pointing the other way", "most"],
		"response_window_ms": ["Less time to answer", "least"]},
	"grid_recall": {"cells": ["More squares that light up", "most"],
		"exposure_ms": ["Less time to look", "least"],
		"grid": ["Bigger grid", "biggest"]},
	"matrix_completion": {"rule_count": ["More hidden rules at once", "most"],
		"response_window_ms": ["Less time to answer", "least"],
		"distractor_similarity": ["Wrong choices look more alike", "most", " alike"]},
	"mental_rotation": {"angle_max": ["Bigger turns", "biggest"],
		"cells": ["More blocks per figure", "most"],
		"response_window_ms": ["Less time to answer", "least"]},
	"number_sprint": {"operand_max": ["Bigger numbers", "biggest"],
		"operations": ["More kinds of sum", "most"],
		"response_window_ms": ["Less time to answer", "least"]},
	"flip_match": {"stage": ["Bigger boards", "most"]},
	"group_it": {"stage": ["More words and groups", "most"]},
	"vocabulary": {"stage": ["Less familiar words", "most"]},
	"analogical_reasoning": {"stage": ["More complex relationships", "most"]},
	"verbal_fluency": {"stage": ["Less time to retrieve each word", "most"]},
	"prospective_memory": {"stage": ["Longer delays before the cue", "most"]},
	"route_planner": {"stage": ["More route constraints", "most"]},
	"tower_planning": {"stage": ["More disks to plan around", "most"]},
	"deductive_reasoning": {"stage": ["Longer chains of rules", "most"]},
	"logical_reasoning": {"stage": ["More items to order", "most"]},
	"quantitative_reasoning": {"stage": ["More complex quantity relationships", "most"]},
	"number_patterns": {"stage": ["More complex patterns", "most"]},
	"number_estimation": {"stage": ["More dots in less time", "most"]},
	"shown_picture": {"stage": ["More pictures and tiles", "most"]},
	"missing_picture": {"stage": ["More distractor tiles", "most"]},
	"names_faces": {"stage": ["Harder groups of faces", "most"]},
	"reading": {"sentences": ["More sentences per message", "most"]},
	"listening": {"sentences": ["More sentences per message", "most"]},
	"pair_association": {"pair_count": ["More pairs per list", "most"],
		"study_ms": ["Less study time per pair", "least"],
		"response_window_ms": ["Less time to answer", "least"]},
	"rule_switch": {"switch_rate": ["The question changes more often", "most"],
		"response_window_ms": ["Less time to answer", "least"],
		"cue_lead_ms": ["Less time to read the question first", "least"]},
	"spatial_span": {"span": ["More squares to remember", "most"],
		"isi_ms": ["Less time per square", "least"],
		"grid": ["Bigger grid", "biggest"]},
	"stroop_gonogo": {"incongruent_ratio": ["More words that don't match their ink", "most"],
		"response_window_ms": ["Less time to answer", "least"]},
	"symbol_coding": {"key_size": ["More symbols in the key", "most"],
		"response_window_ms": ["Less time to answer", "least"]},
	"vigilance_stream": {"target_rate": ["X comes less often", "fewest"],
		"isi_ms": ["Less time between letters", "least"],
		"lure_rate": ["More letters that look like X", "most"],
		"exposure_ms": ["Letters show for less time", "least"]},
}


static func harder_lines(spec: TaskSpec, d: Dictionary) -> Array:
	## [{title, now}] in the game's order of settings: "More words that don't match their
	## ink" / "6 in 10 now · the most is 8 in 10"; at the hardest value "8 in 10 now ·
	## that's the most".
	var out: Array = []
	var words: Dictionary = HARDER.get(spec.id, {})
	for k in spec.dims():
		var dim: Dictionary = spec.dims()[k]
		var w: Array = words.get(k, [spec.dim_label(k), "hardest"])
		var tail := str(w[2]) if w.size() > 2 else ""
		var now := spec.format_dim(k, d.get(k, dim["start"])) + tail
		var most := spec.format_dim(k, dim["max"]) + tail
		var sub := "%s now · that's the %s" % [now, w[1]] if now == most else "%s now · the %s is %s" % [now, w[1], most]
		out.append({"title": str(w[0]), "now": sub})
	return out


# ---- Reports: one card per game (mockup 4) ----

static func reports_start_text(spec: TaskSpec, row: Dictionary, b: int) -> String:
	## "Starting point: 4.3 squares, the average of your three tries (5, 5 and 3)
	## on 14 Dec." / "Starting point: 1.04 s per correct answer on 14 Dec (0.85 s
	## per answer, 81% right)."
	var raw := float(row["raw_score"])
	var day := day_text(str(row["ts"]), b)
	var det: Dictionary = row.get("details", {})
	match PlainUnits.kind(spec):
		"ladder_dim", "ladder_level":
			var t := tries(spec, row)
			var what := PlainUnits.text(spec, raw, true, 100.0, int(det.get("max_level", -1)))
			if PlainUnits.kind(spec) == "ladder_dim" and raw >= 1.0:
				what = "%s %s" % [PlainUnits._num1(PlainUnits.value(spec, raw)), str(PlainUnits.unit(spec)["name"])]
			if t.size() < 2:
				return "Starting point: %s on %s." % [what, day]
			var vals := t.map(func(x): return str(try_value(spec, int(x))))
			return "Starting point: %s, the average of your %s tries (%s) on %s." % [what, count_word(t.size()), join_and(vals), day]
		"seconds":
			return "Starting point: %s on %s (%s)." % [PlainUnits.text(spec, raw), day, _speed_detail(spec, det)]
		"percent_right":
			return "Starting point: %s on %s (%d of %d answers)." % [PlainUnits.text(spec, raw), day, int(round(raw * float(det.get("trials", 0)))), int(det.get("trials", 0))]
		"points":
			return "Starting point: 100 on this game's own scale, on %s (%d of %d X's tapped, %s)." % [day, int(det.get("hits", 0)), int(det.get("signals", 0)), plural(int(det.get("false_alarms", 0)), "other letter")]
	return "Starting point on %s." % day


static func reports_compare_text(spec: TaskSpec, start: Dictionary, latest: Dictionary, b: int) -> String:
	## "Better than your start: 5.3 squares on 11 Jan, 4.3 at the start."
	var z := z_change(spec, start, latest)
	var now := _precise(spec, float(latest["raw_score"]), index_of(z), true)
	var was := _precise(spec, float(start["raw_score"]), 100.0, false)
	return "%s: %s on %s, %s at the start." % [PlainUnits.VERDICT_WORDS[PlainUnits.verdict(z)], now, day_text(str(latest["ts"]), b), was]


static func _precise(spec: TaskSpec, raw: float, index: float, with_unit: bool) -> String:
	match PlainUnits.kind(spec):
		"ladder_dim":
			var n := PlainUnits._num1(PlainUnits.value(spec, raw))
			return (n + " " + str(PlainUnits.unit(spec)["name"])) if with_unit else n
		"ladder_level":
			return "level " + PlainUnits._num1(raw) if with_unit else PlainUnits._num1(raw)
		"seconds":
			return PlainUnits.seconds(raw / 1000.0) + " s"
		"percent_right":
			return "%d%% right" % int(round(raw * 100.0)) if with_unit else "%d%%" % int(round(raw * 100.0))
	return str(int(round(index)))


static func edition_change(spec: TaskSpec) -> String:
	## What a new assessment edition changed (round 8: "the assessment started
	## counting only what you should tap"); Mental Rotation's got harder levels.
	return str(spec.data["assessment"].get("edition_change", "the assessment got harder levels"))


static func old_start_text(spec: TaskSpec, old: Dictionary, new_rows: Array, b: int) -> String:
	## Under the chart when a starting point no longer counts (mockup 4, state 3):
	## a new assessment edition (Mental Rotation) or a new age band (Number Sprint).
	var edition := str(spec.data["assessment"].get("edition", "")) != ""
	var change := edition_change(spec)
	var top := int(old.get("max_level", -1))
	var reached: bool = edition and not spec.data["assessment"].has("edition_change") and top > 0 and float(old["raw"]) >= float(top) - 1e-6
	var why := "your first assessment reached the top level, so " if reached else ""
	if not edition:
		why = "your age group changed, so "
	var s := ""
	if new_rows.is_empty():
		s = why + (change if edition else "the game uses the settings for your age") + " and needs a new starting point. The old one stays on the chart, greyed out."
	else:
		s = why + "on %s " % day_text(str(new_rows[0]["ts"]), b) + (change if edition else "the game moved to the settings for your age") + " and set a new starting point. The old one stays on the chart, greyed out. Later assessments compare with the new one."
	return s.substr(0, 1).to_upper() + s.substr(1)


static func reach_points(spec: TaskSpec, task_runs: Array, b: int) -> Array:
	## Difficulty reached after each game Profile kept, oldest first:
	## [{reach, slot, label}] with "14 Dec, 9:01" for a new day and "9:19" after.
	var pts: Array = []
	var last_day := ""
	for p in Reports.learning_curve(spec, task_runs):
		var ts := str(p["started"])   # the time the game was played (mockup 4: "14 Dec, 9:01")
		var dy := day_text(ts, b)
		var label := time_text(ts, b) if dy == last_day else "%s, %s" % [dy, time_text(ts, b)]
		last_day = dy
		pts.append({"reach": float(p["reach"]), "slot": str(p["slot"]), "label": label})
	return pts


static func warmup_note(pts: Array) -> String:
	## When the line dips because a game was a warm-up (mockup 4).
	var dips: Array = []
	for i in range(1, pts.size()):
		if str(pts[i]["slot"]) == "warm_up" and float(pts[i]["reach"]) < float(pts[i - 1]["reach"]) - 1e-6:
			dips.append(i + 1)
	if dips.is_empty():
		return ""
	if dips.size() == 1:
		var n := int(dips[0])
		if n < ORDINALS.size():
			return "Your %s game was a warm-up. Warm-ups start two steps easier." % ORDINALS[n]
		return "Game %d was a warm-up. Warm-ups start two steps easier." % n
	return "The dips are warm-ups. Warm-ups start two steps easier."


static func mistakes(task_id: String, trials: Array) -> Dictionary:
	## Training answers of one game: {answers, right, types {error_type: n}}.
	var out := {"answers": 0, "right": 0, "types": {}}
	for t in trials:
		if t.get("practice", false) or str(t.get("_task_id", t.get("task_id", ""))) != task_id:
			continue
		out["answers"] += 1
		if bool(t.get("correct", false)):
			out["right"] += 1
		else:
			var et := str(t.get("error_type", ""))
			if et != "" and et != "<null>":
				out["types"][et] = int(out["types"].get(et, 0)) + 1
	return out


static func mistakes_text(task_id: String, m: Dictionary) -> String:
	## "In training: 16 answers, 12 right. You tapped 3 squares out of order, and
	## 1 square that hadn't lit up." / "3 times you didn't answer before time ran out."
	var n := int(m["answers"])
	if n == 0:
		return ""
	var right := int(m["right"])
	var out := "In training: %s, %s." % [plural(n, "answer"), "all right" if right == n else "%d right" % right]
	var table: Dictionary = MISTAKES.get(task_id, {"omission": OMISSION})
	var taps: Array = []
	var says: Array = []
	var types: Dictionary = m["types"]
	var keys: Array = table.keys()
	keys.append("anticipation")
	for et in keys:
		var c := int(types.get(et, 0))
		if c == 0:
			continue
		var how: Array = table.get(et, ANTICIPATION)
		if how[0] == "tap":
			taps.append((plural(c, str(how[1])) + " " + str(how[2])).strip_edges())
		else:
			var lead := times_word(c)
			says.append("%s %s." % [lead.substr(0, 1).to_upper() + lead.substr(1), str(how[1])])
	if not taps.is_empty():
		out += " You tapped " + (str(taps[0]) if taps.size() == 1 else ", ".join(PackedStringArray(taps.slice(0, taps.size() - 1))) + ", and " + str(taps[-1])) + "."
	for s in says:
		out += " " + str(s)
	return out


# ---- When you felt sure, were you right? (mockup 5) ----

static func sure_card(cal: Dictionary) -> Dictionary:
	## {levels [{name, n, right, ready, text}] (Sure first), ready_count, closing}.
	var names := {3: "Sure", 2: "Fairly sure", 1: "Unsure"}
	var levels: Array = []
	var ready := 0
	for lv in [3, 2, 1]:
		var n := int(cal[lv]["n"])
		var r := int(cal[lv]["correct"])
		var ok := n >= SURE_MIN
		if ok:
			ready += 1
		var text := "Right %d times out of %d" % [r, n] if ok else "%s so far, %d more to go" % [plural(n, "answer"), SURE_MIN - n]
		levels.append({"name": names[lv], "level": lv, "n": n, "right": r, "ready": ok, "text": text})
	var closing := ""
	if ready >= 2:
		var shown := levels.filter(func(l): return l["ready"])   # surest first
		closing = "The surer you felt, the more often you were right."
		for i in range(shown.size() - 1):
			var a: Dictionary = shown[i]       # surer
			var c: Dictionary = shown[i + 1]   # less sure
			if float(a["right"]) / a["n"] < float(c["right"]) / c["n"]:
				closing = "When you felt %s, you were right less often than when you felt %s." % [str(a["name"]).to_lower(), str(c["name"]).to_lower()]
				break
	return {"levels": levels, "ready_count": ready, "closing": closing}
