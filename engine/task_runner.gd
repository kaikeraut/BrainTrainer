class_name TaskRunner
extends Node
## Owns the eight-stage task life cycle (design/02_task_anatomy.md) in both modes.
## Training: adaptive staircase. Assessment: ladder or fixed block (design/04 section 4).
## Knows nothing about rendering: everything visual goes through `presentation`.
## Generators and scorers are found by convention:
##   res://engine/generators/<generator.type>.gd      static generate(d, params, rng, ctx)
##   ctx is a per-run Dictionary the generator may use for stream history.
##   res://engine/scorers/<response.type>_scorer.gd   static score(stimulus, raw, spec)

signal task_run_started(run_id: String, task_id: String, mode: String, presentation_id: String, difficulty: Dictionary)
signal round_started(run_id: String, round_index: int, difficulty: Dictionary)
signal trial_started(run_id: String, trial_index: int, difficulty: Dictionary, seed: int)
signal trial_stimulus(run_id: String, trial_index: int, stimulus: Dictionary)  # test hook: carries the expected answer
signal stimulus_shown(run_id: String, trial_index: int, onset_us: int)
signal response_received(run_id: String, trial_index: int, response: Array, rt_ms: int)
signal trial_scored(run_id: String, trial_index: int, measurement: Dictionary)
signal feedback_shown(run_id: String, trial_index: int, kind: String)
signal difficulty_changed(run_id: String, trial_index: int, dimension: String, old: Variant, new: Variant, reason: String)
signal round_ended(run_id: String, round_index: int, summary: Dictionary)
signal difficulty_now(run_id: String, value: float, change: int)   # the HUD's difficulty bar (14 Dec): value 0..1, change +1 up, -1 down, 0 at the start
signal task_run_ended(run_id: String, summary: Dictionary, aborted: bool)
signal practice_turn(run_id: String, n: int, total: int)   # round 8: the top line says "Practice 3 of 6"
signal new_look_shown(run_id: String, trial_index: int, look: Dictionary)   # round 8: a change you can see shows on its own first

var spec: TaskSpec
var presentation: Node
var mode := "training"
var slot := "core"
var session_id := ""
var rounds_override := 0
var trials_override := 0           # 0 = spec trials_per_round (training) / spec counts (assessment)
var start_difficulty: Dictionary = {}
var start_memory: Dictionary = {}   # round 9 (16 Dec): the steps earlier plays made harder (Profile.start_point)
var practice_allowed := true
var presentation_id := ""
var pause_between_rounds := false   # set by the session: the next round waits for a tap
var open_ended := false   # set by the session for a replay from Games (13 Dec): a round at a time until Done
const OPEN_ENDED_MAX_ROUNDS := 99
var highest_stage := 1
var _sort_outcomes: Array[bool] = []
var time_limit_s := 0.0   # 18 Dec: a Start session game's own time; the session counts it and calls time_up(). Rounds go on until then.
var out_of_time := false   # time_up() came: the game stops at once and goes to its end page
var _on_round_page := false
var assessment_series: Dictionary = {}   # set by the session: run one part of this series (Profile.assessment_series)
const PART_SECONDS := 60.0

var run_id := ""
var engine: DifficultyEngine
var rng := RandomNumberGenerator.new()
var conf_rng := RandomNumberGenerator.new()   # picks the confidence trial; kept off the stimulus stream
var aborted := false
var kept_difficulty: Dictionary = {}   # what Profile kept from this run, saved on its task_run row (14 Dec)
var active_ms := 0   # time on screen answering (14 Dec): instructions, round pages and pauses not counted
var answered := 0    # items answered and stored, practice included (round 8: a game left before its first answer counts nothing)
var rows: Array[Dictionary] = []
var started_at := ""
var assessment_result: Dictionary = {}
var _generator: GDScript
var _scorer: GDScript
var _gen_ctx: Dictionary = {}
var _set_misses := 0   # v2 item 4: misses in the Listening message being asked
var _block: Dictionary = {}       # the stretch being played (18 Dec): practice, a round, a level, the test
var _block_first := -1            # the index of its first item
var _last_round_info: Dictionary = {}
var _end_note: Dictionary = {}    # 18 Dec: a change after the last round played, for the end page ("Now at 2 steps back")
var _look_d: Dictionary = {}      # the difficulty the screen last showed an item at (round 8)
var _look_stim: Dictionary = {}   # and that item
var _labels: Dictionary = {}      # answer button labels from the presentation's params
var series_complete := false
var part_done := 0


signal _step_done
signal _released
var _step_gen := 0
var held := false          # back during play (13 Dec): no new trial starts until release() or abort()
var interrupted := false   # the trial on screen when back came is dropped if its answer is not stored yet
var _in_trial := false
const FULL_INSTRUCTIONS_PLAYS := 3   # full text for the first plays, then a one-line reminder


func abort() -> void:
	## Takes effect at once: whatever presentation call is pending is abandoned and
	## run() unwinds, writes the task_run row as aborted and emits task_run_ended.
	if aborted:
		return
	aborted = true
	_step_done.emit()
	_released.emit()


func hold() -> void:
	## Back during play (13 Dec decision): the session asks "End session?". The
	## trial on screen is dropped unless its answer is already stored, and nothing
	## new starts until release() (Keep playing) or abort() (End session). A page
	## between trials (instructions, round page) simply keeps waiting under the sheet.
	if aborted or held:
		return
	held = true
	if spec != null and spec.id in TaskSpec.MINUTE_GAMES:
		presentation.set_trial_paused(true)
		return
	if _in_trial:
		interrupted = true
		presentation.cancel_trial()


func release() -> void:
	if not held:
		return
	held = false
	if spec != null and spec.id in TaskSpec.MINUTE_GAMES:
		presentation.set_trial_paused(false)
	_released.emit()


func time_up() -> void:
	## 18 Dec: the game's own clock in a Start session reached 0. The game stops at once:
	## the item on screen is dropped unless its answer is already stored (as with End
	## session), a round page closes, and run() goes on to the end page. A round cut short
	## counts its answers in the game but changes no level.
	if aborted or out_of_time:
		return
	out_of_time = true
	if _in_trial:
		interrupted = true
		presentation.cancel_trial()
	elif _on_round_page:
		_step_done.emit()   # the page's own tap comes too late: _step ignores it


func _step(coro: Callable) -> Variant:
	## Awaits a presentation coroutine but returns early (null) when abort() is called.
	_step_gen += 1
	var gen := _step_gen
	var box := {"done": false, "value": null}
	var runner := func():
		var v = await coro.call()
		if gen == _step_gen and not aborted and not box["done"]:
			box["done"] = true
			box["value"] = v
			_step_done.emit()
	runner.call()
	if not box["done"] and not aborted and not (out_of_time and _on_round_page):   # time_up() may come as the page opens
		await _step_done
	return box["value"]


static func reminder_of(description: String) -> String:
	var i := description.find(". ")
	return description.substr(0, i + 1) if i > 0 else description


static func instructions_text(s: TaskSpec, full: bool, d: Dictionary = {}) -> String:
	## Player-facing rules from the spec ("instructions", one per line) for the first
	## plays, then its one-line "reminder". Older specs fall back to the description.
	## d is the difficulty the game starts at, for placeholders like {steps}.
	var rules: Array = s.data.get("instructions", [])
	if rules.is_empty():
		var description := str(s.data.get("description", ""))
		return description if full else reminder_of(description)
	if full:
		return fill_text("\n".join(PackedStringArray(rules)), s, d)
	return fill_text(str(s.data.get("reminder", rules[0])), s, d)


static func fill_text(text: String, s: TaskSpec, d: Dictionary = {}) -> String:
	## Fills the placeholders of player text from the current difficulty (14 Dec):
	## {steps} is Dual N-Back's real N, "1 step" or "2 steps".
	if not text.contains("{"):
		return text
	var dd := d if not d.is_empty() else s.start_difficulty()
	if text.contains("{steps}") and dd.has("n"):
		var n := int(dd["n"])
		text = text.replace("{steps}", "%d step%s" % [n, "" if n == 1 else "s"])
	return text


static func change_note(s: TaskSpec, before: Dictionary, after: Dictionary, way: String) -> Dictionary:
	## 18 Dec: {text, up} for the first setting with a change_note that moved ("Next round:
	## 2 steps back"); {} when none did. way is "round" or "end".
	for k in s.dims():
		var dim: Dictionary = s.dims()[k]
		var cn: Dictionary = dim.get("change_note", {})
		if cn.is_empty() or not before.has(k) or not after.has(k) or float(before[k]) == float(after[k]):
			continue
		var up := (float(after[k]) - float(before[k])) * (float(dim["max"]) - float(dim["min"])) > 0.0
		return {"text": fill_text(str(cn[way]), s, after), "up": up}
	return {}


static func assessment_trials(s: TaskSpec) -> int:
	## Upper bound of scored trials in one assessment (a ladder may stop early).
	var a: Dictionary = s.data.get("assessment", {})
	if str(a.get("type", "")) == "ladder":
		return int(a.get("trials_per_level", 0)) * (a.get("levels", []) as Array).size()
	return int(a.get("trials", 0))


static func part_trials(s: TaskSpec) -> int:
	## Scored trials in one assessment part: about PART_SECONDS of play (13 Dec).
	return maxi(4, int(round(PART_SECONDS / float(s.data.get("metadata", {}).get("typical_trial_s", 2.0)))))


static func climb_score(c: Dictionary, max_level: int, tpl: int) -> float:
	## Ladder score of one climb (design/04 4.1): highest passed level plus the
	## share of successes at the first failed level; an unfinished climb counts the
	## successes so far at its current level.
	var highest := int(c.get("highest", 0))
	var ffp := float(c.get("first_failed_partial", -1.0))
	var partial := 0.0
	if ffp > 0.0:
		partial = ffp
	elif int(c.get("t", 0)) > 0 and c.has("targets"):   # round 8: a catch game's score so far, as a floor
		partial = tally_score(c) * float(c["t"]) / float(tpl)
	elif int(c.get("t", 0)) > 0:
		partial = float(c.get("ok", 0)) / float(tpl)
	return float(highest) + (partial if highest < max_level else 0.0)


static func catch_game(s: TaskSpec) -> bool:
	## Round 8 (15 Dec, mockup 10): Dual N-Back, Dual Task and Vigilance Stream count
	## only what you should tap (measures.catch in the game file).
	return s != null and s.data.get("measures", {}).has("catch")


static func catch_label(s: TaskSpec) -> String:
	## What the round page counts: "matches caught", "right taps", "X's caught".
	return str(s.data.get("measures", {}).get("catch", {}).get("label", "caught"))


static func catch_counts(stim: Dictionary, items: Array, anticipated: bool) -> Dictionary:
	## One turn of a catch game: {targets, caught, false_taps}. targets are the keys
	## to tap (a set) or 1 for "go"; a tap on one of them is caught, any other tap is
	## a wrong tap. A tap that came too early (anticipation) counts as wrong.
	var exp = stim.get("expected", [])
	var want: Array = []
	if exp is Array:
		for e in exp:
			want.append(str(e))
	elif str(exp) != "none" and str(exp) != "":
		want.append(str(exp))
	var caught := 0
	var wrong := 0
	for it in items:
		if want.has(str(it)) and not anticipated:
			caught += 1
		else:
			wrong += 1
	return {"targets": want.size(), "caught": caught, "false_taps": wrong}


static func _add_counts(tally: Dictionary, m: Dictionary) -> void:
	for k in ["targets", "caught", "false_taps"]:
		tally[k] = int(tally.get(k, 0)) + int(m.get(k, 0))


static func tally_score(tally: Dictionary) -> float:
	return AbilityIndex.catch_score(int(tally.get("caught", 0)), int(tally.get("false_taps", 0)), int(tally.get("targets", 0)))


static func assessment_minutes(s: TaskSpec) -> int:
	var secs := assessment_trials(s) * float(s.data.get("metadata", {}).get("typical_trial_s", 2.0))
	return maxi(1, int(ceil(secs / 60.0)))


static func outcome_of(m: Dictionary) -> String:
	## correct / slow / wrong, for the trial strip between rounds. In a catch game
	## (round 8, mockup 10) "slow" is a miss (nothing tapped when something should
	## be) and "none" a turn with nothing to tap, left alone: it gets no dot.
	if m.has("targets"):
		var tg := int(m["targets"])
		var c := int(m["caught"])
		var f := int(m["false_taps"])
		if f == 0 and c == tg:
			return "none" if tg == 0 else "correct"
		if f == 0 and c == 0:
			return "slow"
		return "wrong"   # a wrong tap, or only part of what to tap (mockup 7: "Not quite")
	if m.get("success", false):
		return "correct"
	if m.get("correct", false):
		return "slow"   # right, but after the time limit
	var resp = m.get("response", [])
	if resp is Array and not (resp as Array).is_empty():
		return "wrong"   # round 8 (point 9): an answer only part right is wrong, not too slow
	var et := str(m.get("error_type", ""))
	if et == "timeout" or et == "omission":
		return "slow"
	return "wrong"


static func describe_changes(s: TaskSpec, before: Dictionary, after: Dictionary) -> Dictionary:
	## Every setting that moved, then the ones that did not (14 Dec, mockup 7 C):
	## {direction "up" | "down" | "steady", from, to (difficulty 0..1),
	##  changed [{dimension, label, text, was, harder}], unchanged [{dimension, label, text}]}.
	## The direction follows the difficulty value, so settings that moved both
	## ways read as the overall change. Settings come in the order the game makes
	## them harder (its adaptation order), as in mockup 7: Choice Reaction lists
	## time to answer before the pause.
	var dims := s.dims()
	var changed: Array = []
	var unchanged: Array = []
	for k in display_order(s):
		if not after.has(k):
			continue
		var dim: Dictionary = dims[k]
		if before.has(k) and float(before[k]) != float(after[k]):
			var harder := (float(after[k]) - float(before[k])) * (float(dim["max"]) - float(dim["min"])) > 0.0
			changed.append({"dimension": k, "label": s.dim_label(k), "text": s.format_dim(k, after[k]), "was": s.format_dim(k, before[k]), "harder": harder})
		else:
			unchanged.append({"dimension": k, "label": s.dim_label(k), "text": s.format_dim(k, after[k])})
	var from := s.composite(before) if _complete(s, before) else s.composite(after)
	var to := s.composite(after) if _complete(s, after) else from
	var direction := "steady"
	if not changed.is_empty():
		direction = "up" if to > from + 1e-9 else ("down" if to < from - 1e-9 else ("up" if changed[0]["harder"] else "down"))
	return {"direction": direction, "from": from, "to": to, "changed": changed, "unchanged": unchanged}


static func new_look(s: TaskSpec, labels: Dictionary, before: Dictionary, after: Dictionary, prev_stim: Dictionary, stim: Dictionary) -> Dictionary:
	## Round 8 (15 Dec, mockups 8 and 9): has a setting with new_look changed since the
	## last item on screen? Then {dimension, old, new, up, text, added}: added are the new
	## answer buttons (only when the game has a fixed set of buttons), text the words at the top.
	if before.is_empty():
		return {}
	for k in s.dims():
		var dim: Dictionary = s.dims()[k]
		if not dim.has("new_look") or not before.has(k) or not after.has(k) or float(before[k]) == float(after[k]):
			continue
		var up := (float(after[k]) - float(before[k])) * signf(float(dim["step"])) > 0.0
		var added: Array = []
		if (s.data["input"] as Dictionary).has("options"):
			var old_opts: Array = prev_stim.get("options", [])
			for o in stim.get("options", []):
				if not old_opts.has(o):
					added.append(str(o))
		var names: Array = []
		var symbols: Array = []
		var legend: Array = stim.get("legend", [])
		for id in added:
			names.append(str(labels.get(id, id)))
			var i := int(id) - 1 if str(id).is_valid_int() else -1
			if i >= 0 and i < legend.size():
				symbols.append(str(legend[i]))
		var w = (dim["new_look"] as Dictionary).get("up" if up else "down", "")
		if w is Array:
			var i := int(round((float(after[k]) - float(dim["min"])) / float(dim["step"])))
			w = w[clampi(i, 0, w.size() - 1)] if not w.is_empty() else ""
		var text := str(w).replace("{n}", str(s.shown_number(k, after[k]))).replace("{added}", ", ".join(names)).replace("{symbol}", ", ".join(symbols))
		return {"dimension": k, "old": before[k], "new": after[k], "up": up, "text": text, "added": added}
	return {}


static func display_order(s: TaskSpec) -> Array:
	## Each setting once, in the order the game makes them harder, then any the
	## order leaves out.
	var out: Array = []
	for k in s.order():
		if s.dims().has(str(k)) and not out.has(str(k)):
			out.append(str(k))
	for k in s.dims():
		if not out.has(k):
			out.append(k)
	return out


static func _complete(s: TaskSpec, d: Dictionary) -> bool:
	for k in s.dims():
		if not d.has(k):
			return false
	return true


static func describe_change(s: TaskSpec, before: Dictionary, after: Dictionary) -> Dictionary:
	## The first dimension that moved, in plain terms: label, old, new, unit and
	## whether it got harder (moved from the spec's min towards its max).
	var dims := s.dims()
	for k in dims:
		if not before.has(k) or not after.has(k) or before[k] == after[k]:
			continue
		var dim: Dictionary = dims[k]
		var harder := (float(after[k]) - float(before[k])) * (float(dim["max"]) - float(dim["min"])) > 0.0
		return {"dimension": k, "label": str(dim.get("label", k)), "old": before[k], "new": after[k], "unit": str(dim.get("unit", "")), "harder": harder}
	return {}


func _fill_context(first_run: bool) -> void:
	## Facts the presentation shows on its instructions page; never answers.
	var ctx = presentation.get("context")
	if not (ctx is Dictionary):
		return
	var trn := spec.training()
	var rounds := rounds_override if rounds_override > 0 else int(trn.get("rounds", 1))
	if open_ended:
		rounds = 1   # the page describes one round; the player then picks Another round or Done
	var tpr := trials_override if trials_override > 0 else int(trn.get("trials_per_round", 0))
	if spec.id == "names_faces" and trials_override == 0:
		tpr = NamesFaces.trials(int(engine.d.stage))
	var trials := rounds * tpr
	var practice := int(trn.get("practice_trials", 0)) if (first_run or bool(trn.get("practice_every_play", false))) and practice_allowed else 0
	if mode == "assessment":
		trials = assessment_trials(spec) if assessment_series.is_empty() else part_trials(spec)
		practice = int(spec.data["assessment"].get("familiarization_trials", 0)) if first_run else 0
		if not assessment_series.is_empty():
			ctx["part"] = int(assessment_series.get("parts_done", 0)) + 1
			ctx["parts"] = Profile.PARTS
			ctx["series_kind"] = str(assessment_series.get("kind", "baseline"))
	ctx["slot"] = slot
	ctx["mode"] = mode
	ctx["rounds"] = rounds
	ctx["trials"] = trials
	ctx["practice"] = practice
	ctx["typical_trial_s"] = float(spec.data.get("metadata", {}).get("typical_trial_s", 2.0))
	if time_limit_s > 0.0 and mode == "training":   # 18 Dec: "1:30 to play", not a count of answers
		ctx["play_s"] = time_limit_s
	var rd := _rules_difficulty()
	if rd.has("stage"):
		ctx["stage"] = int(rd.stage)
	if rd.has("n"):
		ctx["steps"] = int(rd["n"])   # round 8: the how-to-play cards use your number of steps, like the rules


func run() -> Dictionary:
	add_to_group("task_runner")
	run_id = Store.uuid()
	started_at = Store.now()
	rng.randomize()
	conf_rng.randomize()
	var run_seed := rng.seed
	_generator = load("res://engine/generators/%s.gd" % spec.generator_type())
	_scorer = load("res://engine/scorers/%s_scorer.gd" % str(spec.data["response"]["type"]))
	if _generator == null or _scorer == null:
		push_error("TaskRunner: missing generator or scorer for %s" % spec.id)
	var pres: Dictionary = spec.default_presentation()
	if presentation_id != "":
		for p in spec.data["presentations"]:
			if str(p["id"]) == presentation_id:
				pres = p
	if start_difficulty.is_empty():
		start_difficulty = spec.start_difficulty()
	engine = DifficultyEngine.new(spec, start_difficulty, start_memory)
	task_run_started.emit(run_id, spec.id, mode, str(pres["id"]), engine.d.duplicate())
	if mode == "training":
		difficulty_now.emit(run_id, spec.composite(engine.d), 0)

	# START + INSTRUCTIONS (full text for the first plays, then a one-line reminder)
	presentation.setup(spec, pres.get("params", {}))
	_labels = (pres.get("params", {}) as Dictionary).get("option_labels", {})
	if spec.generator_type() == "word_choices":
		_gen_ctx.decks = Profile.question_decks.get(spec.id, {}).duplicate(true)
	var plays := Profile.run_count(spec.id)
	var first_run := plays == 0
	if mode == "training":
		# Round 8 (15 Dec): the first game played to its end starts with practice,
		# even when an assessment came first (it leaves no training difficulty).
		first_run = not Profile.difficulty_state.has(spec.id)
	var full := plays < FULL_INSTRUCTIONS_PLAYS
	_fill_context(first_run)
	await _step(presentation.show_instructions.bind(instructions_text(spec, full, _rules_difficulty()), full))

	if not aborted:
		if mode == "assessment":
			if assessment_series.is_empty():
				await _run_assessment(first_run)
			else:
				await _run_assessment_part(first_run)
		else:
			await _run_training(first_run)

	# COMPLETION
	var summary := _summary()
	summary["out_of_time"] = out_of_time
	if mode == "training" and not aborted and int(summary.get("trials", 0)) > 0:
		var history := Store.read_all("task_runs")
		var answers := Reports.trials_by_run(Store.read_all("trials")) if ScoreHistory.needs_answers(history, []) else {}
		var best := -1
		for play in ScoreHistory.plays(spec, history, answers):
			best = maxi(best, int(play.score))
		var score := int(summary.get("play_score", -1))
		if score >= 0:
			var label := "First score" if best < 0 else ("New personal best" if score > best else ("Personal best matched" if score == best else "Personal best"))
			summary["personal_best"] = "%s · %d / 1,000" % [label, maxi(score, best)]
	# Keep the unused questions even when the player ends a session early.
	if _gen_ctx.has("decks") and not rows.is_empty():
		Profile.question_decks[spec.id] = _gen_ctx.decks.duplicate(true)
		if aborted:
			Profile.save_state()
	# 18 Dec: a game whose time ran out before its first scored answer (in practice) keeps
	# the level and play count it had
	if not aborted and not (out_of_time and rows.is_empty()):
		if mode == "training":
			Profile.store_difficulty(spec, engine.d, engine.memory())
			kept_difficulty = engine.d.duplicate()
		Profile.bump_run(spec.id)
	# Round 8 (15 Dec): a game left before its first answer counts nothing: no row,
	# so no time in Reports and no card there. 18 Dec: the same when its time ran out first.
	if not ((aborted or out_of_time) and answered == 0):
		Store.append("task_runs", {
			"id": run_id, "session_id": session_id, "player_id": Profile.player.get("id", ""),
			"task_id": spec.id, "spec_version": spec.version, "mode": mode, "slot": slot,
			"presentation_id": str(pres["id"]), "started_at": started_at, "ended_at": Store.now(),
			"start_difficulty": start_difficulty, "end_difficulty": engine.d.duplicate(),
			"rng_seed": run_seed, "summary": summary, "aborted": aborted, "active_s": summary["active_s"],
			"kept": not kept_difficulty.is_empty(), "kept_reach": spec.composite(kept_difficulty) if not kept_difficulty.is_empty() else -1.0,
			"play_score": summary["play_score"],
		})
	if mode == "assessment" and not aborted and not assessment_result.is_empty():
		_record_assessment(summary)
	var in_series := not assessment_series.is_empty()
	if in_series:
		summary["series_kind"] = str(assessment_series.get("kind", "baseline"))
		summary["series_parts_done"] = part_done
		summary["series_complete"] = series_complete
		if not aborted:
			if series_complete:
				Profile.end_series(spec.id)
			else:
				Profile.save_state()
	if not aborted:
		var shown := summary.duplicate()
		shown["last_round"] = _last_round_info
		if not _end_note.is_empty():   # 18 Dec: changed after the last round played
			shown["note"] = _end_note
		if summary.has("assessment"):   # "Your starting point is about 4 squares." (mockup 7)
			var own := SkillView.own_rows(spec, Tasks.rows_in_band(Store.read_all("assessments")))
			shown["result_text"] = SkillView.assessment_result_text(spec, own, summary["assessment"])
		if in_series and not series_complete:
			var go_on = await _step(presentation.show_part_done.bind({"kind": summary["series_kind"], "parts_done": part_done, "parts": Profile.PARTS}))
			summary["next_part_now"] = go_on == true
		elif not open_ended:   # a replay ends on its round page (Done)
			await _step(presentation.show_completion.bind(shown))
	task_run_ended.emit(run_id, summary, aborted)
	return summary


func _rules_difficulty() -> Dictionary:
	## The difficulty the rules page describes (round 8: "1 step back" at the first
	## level of Dual N-Back's assessment, not the training start).
	if mode != "assessment":
		return engine.d
	var a: Dictionary = spec.data["assessment"]
	if str(a.get("type", "")) == "ladder":
		var levels: Array = a["levels"]
		var li := int((assessment_series.get("climb", {}) as Dictionary).get("li", 0))
		return _typed_vector(levels[clampi(li, 0, levels.size() - 1)])
	return _typed_vector(a.get("difficulty", {}))


func _begin_block(length: int) -> void:
	## A new stretch of items (18 Dec). Generators that plan per stretch see it in their
	## context as block {id, at, length, mode}: Stroop's one grey word in each round.
	_block = {"id": int(_block.get("id", 0)) + 1, "length": length, "mode": mode}
	_block_first = -1


func _practice(count: int) -> void:
	_begin_block(count)
	_gen_ctx["practice"] = true   # v2 item 4: Listening's practice message is a short one
	for i in count:
		if aborted or out_of_time:
			break
		practice_turn.emit(run_id, i + 1, count)
		await _play_trial(i, 0, true)
	_gen_ctx["practice"] = false


# ---------------- training ----------------

func _run_training(first_run: bool) -> void:
	var tr := spec.training()
	if (first_run or bool(tr.get("practice_every_play", false))) and practice_allowed:   # v2 item 4: Listening practises every play
		await _practice(int(tr.get("practice_trials", 0)))
	var rounds := rounds_override if rounds_override > 0 else int(tr["rounds"])
	if open_ended or time_limit_s > 0.0:
		rounds = OPEN_ENDED_MAX_ROUNDS   # 18 Dec: a Start session game plays rounds until its time is up
	var tpr := trials_override if trials_override > 0 else int(tr["trials_per_round"])
	var idx := 0
	for r in rounds:
		if aborted or out_of_time:
			break
		var d_before := engine.d.duplicate()
		if spec.id == "names_faces" and trials_override == 0:
			tpr = NamesFaces.trials(int(engine.d.stage))
		round_started.emit(run_id, r, engine.d.duplicate())
		var ok := 0
		var outcomes: Array = []
		var rts: Array = []
		var cg := catch_game(spec)
		var tally := {"targets": 0, "caught": 0, "false_taps": 0}
		var ask_at := conf_rng.randi_range(0, tpr - 1) if bool(spec.training().get("confidence_overlay", false)) else -1
		_begin_block(tpr)
		var played := 0
		for t in tpr:
			if aborted or out_of_time:
				break
			var m := await _play_trial(idx, r, false, t == ask_at)
			idx += 1
			if m.is_empty():
				continue
			played += 1
			_end_note = {}   # the new steps back have been played
			if m.get("success", false):
				ok += 1
			var oc := outcome_of(m)
			if oc == "none":
				if t == ask_at:
					ask_at += 1   # a turn that does not count asks nothing: the next one asks
			else:
				outcomes.append(oc)
			if cg:
				_add_counts(tally, m)
			if m.get("correct", false) and int(m.get("rt_ms", -1)) >= 0:
				rts.append(int(m["rt_ms"]))
		if out_of_time and played < tpr:
			# 18 Dec: the game's time ran out in this round. Its answers count in the game and
			# show as the last round on the end page, but the round changes no level.
			if played > 0:
				_last_round_info = {
					"round_index": r, "rounds": 0, "accuracy": tally_score(tally) if cg else float(ok) / float(played),
					"rt_median_ms": AbilityIndex.median(rts), "outcomes": outcomes, "partial": true,
					"change": describe_change(spec, d_before, engine.d), "reach": spec.composite(engine.d),
					"changes": describe_changes(spec, d_before, engine.d),
				}
				if cg:
					tally["label"] = catch_label(spec)
					_last_round_info["catch"] = tally
			break
		var acc := tally_score(tally) if cg else float(ok) / float(tpr)
		if spec.id == "flip_match":
			if played == 0:
				break
			acc = FlipMatch.efficiency(rows.slice(-played))
		var before_round := spec.composite(engine.d)
		var ch := {} if spec.id == "names_faces" and played != tpr else engine.on_round(acc)
		if not ch.is_empty():
			difficulty_changed.emit(run_id, idx - 1, ch["dimension"], ch["old"], ch["new"], ch["reason"])
			_emit_now(before_round)
		round_ended.emit(run_id, r, {"accuracy": acc, "difficulty": engine.d.duplicate()})
		_last_round_info = {
			"round_index": r, "rounds": 0 if open_ended or time_limit_s > 0.0 else rounds, "accuracy": acc, "rt_median_ms": AbilityIndex.median(rts),
			"outcomes": outcomes, "change": describe_change(spec, d_before, engine.d), "reach": spec.composite(engine.d),
			"changes": describe_changes(spec, d_before, engine.d),
		}
		var note := change_note(spec, d_before, engine.d, "round")
		if not note.is_empty():   # 18 Dec: "Next round: 2 steps back" on a line of its own
			_last_round_info["note"] = note
			_end_note = change_note(spec, d_before, engine.d, "end")
		if cg:   # round 8 (mockup 10): "9 of 12 matches caught", "2 wrong taps"
			tally["label"] = catch_label(spec)
			_last_round_info["catch"] = tally
		if open_ended:
			if aborted:
				break
			Profile.store_difficulty(spec, engine.d, engine.memory())   # finished rounds keep their difficulty even if X ends the replay later
			kept_difficulty = engine.d.duplicate()
			var again = await _step(presentation.show_replay_round.bind(_last_round_info))
			if again != true:
				break
		elif pause_between_rounds and r < rounds - 1 and not aborted and not out_of_time:
			_on_round_page = true   # 18 Dec: the game's clock keeps running here; time_up() closes the page
			await _step(presentation.show_round_break.bind(_last_round_info))
			_on_round_page = false


# ---------------- assessment ----------------

func _typed_vector(v: Dictionary) -> Dictionary:
	var out := {}
	for k in spec.dims():
		out[k] = spec.typed(k, v.get(k, spec.dims()[k]["start"]))
	return out


func _run_assessment(first_run: bool) -> void:
	var a: Dictionary = spec.data["assessment"]
	var fam := int(a.get("familiarization_trials", 0))
	if first_run and fam > 0:
		if str(a["type"]) == "ladder":
			engine.d = _typed_vector(a["levels"][0])
		else:
			engine.d = _typed_vector(a["difficulty"])
		await _practice(fam)
	if str(a["type"]) == "ladder":
		await _run_ladder(a)
	else:
		await _run_fixed_block(a)


func _run_ladder(a: Dictionary) -> void:
	var levels: Array = a["levels"]
	var tpl := trials_override if trials_override > 0 else int(a["trials_per_level"])
	var stop_after := int(a["stop_after_failed_levels"])
	var highest := 0
	var first_failed_partial := -1.0
	var failed_streak := 0
	var idx := 0
	var level_results: Array = []
	for li in levels.size():
		if aborted:
			break
		engine.d = _typed_vector(levels[li])
		round_started.emit(run_id, li, engine.d.duplicate())
		var ok := 0
		var tally := {"targets": 0, "caught": 0, "false_taps": 0}
		_begin_block(tpl)
		for t in tpl:
			if aborted:
				break
			var m := await _play_trial(idx, li, false)
			idx += 1
			if m.get("success", false):
				ok += 1
			_add_counts(tally, m)
		var frac := tally_score(tally) if catch_game(spec) else float(ok) / tpl   # round 8: a catch game's own score
		var passed: bool
		if a.has("pass_count"):
			passed = ok >= int(a["pass_count"])
		else:
			passed = frac >= float(a["pass_accuracy"])
		var lr := {"level": li + 1, "successes": ok, "passed": passed}
		if catch_game(spec):
			lr["score"] = frac
		level_results.append(lr)
		round_ended.emit(run_id, li, {"accuracy": frac, "difficulty": engine.d.duplicate(), "passed": passed})
		if passed:
			highest = li + 1
			failed_streak = 0
		else:
			failed_streak += 1
			if first_failed_partial < 0.0:
				first_failed_partial = frac
			if failed_streak >= stop_after:
				break
	var raw := float(highest) + (first_failed_partial if first_failed_partial > 0.0 and highest < levels.size() else 0.0)
	assessment_result = {
		"score_type": "ladder_level", "raw_score": raw, "direction": "higher_better",
		"details": {"highest_passed": highest, "levels": level_results, "max_level": levels.size()},
	}


func _run_fixed_block(a: Dictionary) -> void:
	engine.d = _typed_vector(a["difficulty"])
	round_started.emit(run_id, 0, engine.d.duplicate())
	var n := trials_override if trials_override > 0 else int(a["trials"])
	_begin_block(n)
	for i in n:
		if aborted:
			break
		await _play_trial(i, 0, false)
	var sc := AbilityIndex.fixed_block_score(str(a["score"]), rows)
	round_ended.emit(run_id, 0, {"accuracy": sc["details"]["accuracy"], "difficulty": engine.d.duplicate()})
	assessment_result = {
		"score_type": str(a["score"]), "raw_score": sc["raw_score"],
		"direction": str(a["direction"]), "details": sc["details"],
	}


func _run_assessment_part(first_run: bool) -> void:
	## One part of a 3-part series (13 Dec): about a minute of trials. Ladders carry
	## their climb across parts; a climb that ends closes the part and the next part
	## starts a fresh climb (series score = mean of the climbs). Fixed blocks pool
	## the trials of all parts. An interrupted part leaves the series unchanged.
	var a: Dictionary = spec.data["assessment"]
	var ladder := str(a["type"]) == "ladder"
	var fam := int(a.get("familiarization_trials", 0))
	if first_run and fam > 0:
		engine.d = _typed_vector(a["levels"][0] if ladder else a["difficulty"])
		await _practice(fam)
	var work: Dictionary = assessment_series.duplicate(true)
	var n := trials_override if trials_override > 0 else part_trials(spec)
	if ladder:
		await _ladder_part(a, n, work)
	else:
		await _fixed_part(a, n)
	if aborted:
		return
	work["parts_done"] = int(work.get("parts_done", 0)) + 1
	(work["run_ids"] as Array).append(run_id)
	var res := _series_result(a, work, ladder)
	if int(work["parts_done"]) >= Profile.PARTS:
		assessment_result = res
		assessment_result["details"]["parts"] = Profile.PARTS
		assessment_result["details"]["series_id"] = str(work.get("id", ""))
		assessment_result["details"]["kind"] = str(work.get("kind", "baseline"))
		series_complete = true
	else:
		work["provisional_raw"] = res["raw_score"]
	for k in work:
		assessment_series[k] = work[k]
	part_done = int(work["parts_done"])


func _fixed_part(a: Dictionary, n: int) -> void:
	engine.d = _typed_vector(a["difficulty"])
	round_started.emit(run_id, 0, engine.d.duplicate())
	_begin_block(n)
	for i in n:
		if aborted:
			break
		await _play_trial(i, 0, false)
	var sc := AbilityIndex.fixed_block_score(str(a["score"]), rows)
	round_ended.emit(run_id, 0, {"accuracy": sc["details"]["accuracy"], "difficulty": engine.d.duplicate()})


func _ladder_part(a: Dictionary, n: int, work: Dictionary) -> void:
	var levels: Array = a["levels"]
	var tpl := int(a["trials_per_level"])
	var stop_after := int(a["stop_after_failed_levels"])
	var climb: Dictionary = work.get("climb", {})
	if climb.is_empty():
		climb = {"li": 0, "ok": 0, "t": 0, "highest": 0, "first_failed_partial": -1.0, "failed_streak": 0, "levels": []}
	var cg := catch_game(spec)
	if cg and not climb.has("targets"):   # round 8: the climb also counts what was caught
		climb.merge({"targets": 0, "caught": 0, "false_taps": 0})
	var done := 0
	var idx := 0
	while done < n and not aborted:
		var li := int(climb["li"])
		engine.d = _typed_vector(levels[li])
		if int(climb["t"]) == 0:
			round_started.emit(run_id, li, engine.d.duplicate())
		if int(climb["t"]) == 0 or _block.is_empty():
			_begin_block(tpl)
		var m := await _play_trial(idx, li, false)
		idx += 1
		done += 1
		if aborted:
			break
		if m.get("success", false):
			climb["ok"] = int(climb["ok"]) + 1
		if cg:
			_add_counts(climb, m)
		climb["t"] = int(climb["t"]) + 1
		if int(climb["t"]) < tpl:
			continue
		var ok := int(climb["ok"])
		var frac := tally_score(climb) if cg else float(ok) / tpl
		var passed: bool
		if a.has("pass_count"):
			passed = ok >= int(a["pass_count"])
		else:
			passed = frac >= float(a["pass_accuracy"])
		var lr := {"level": li + 1, "successes": ok, "passed": passed}
		if cg:
			lr["score"] = frac
		(climb["levels"] as Array).append(lr)
		round_ended.emit(run_id, li, {"accuracy": frac, "difficulty": engine.d.duplicate(), "passed": passed})
		var ended := false
		if passed:
			climb["highest"] = li + 1
			climb["failed_streak"] = 0
		else:
			climb["failed_streak"] = int(climb["failed_streak"]) + 1
			if float(climb["first_failed_partial"]) < 0.0:
				climb["first_failed_partial"] = frac
			if int(climb["failed_streak"]) >= stop_after:
				ended = true
		climb["li"] = li + 1
		climb["ok"] = 0
		climb["t"] = 0
		if cg:
			climb.merge({"targets": 0, "caught": 0, "false_taps": 0}, true)
		if int(climb["li"]) >= levels.size():
			ended = true
		if ended:
			(work["climbs"] as Array).append(climb_score(climb, levels.size(), tpl))
			climb = {}
			break   # the next part starts a fresh climb (13 Dec, E)
	work["climb"] = climb


func _series_result(a: Dictionary, work: Dictionary, ladder: bool) -> Dictionary:
	if ladder:
		## Mean of the finished climbs. A climb still open when the parts run out was
		## cut short, so its score is only a floor: it counts when that floor already
		## reaches the mean (it can only rise), or when no climb has finished.
		var levels: Array = a["levels"]
		var finished: Array = (work["climbs"] as Array).duplicate()
		var scores: Array = finished.duplicate()
		var open_score = null
		if not (work["climb"] as Dictionary).is_empty():
			open_score = climb_score(work["climb"], levels.size(), int(a["trials_per_level"]))
			if finished.is_empty() or float(open_score) >= _mean(finished):
				scores.append(open_score)
		return {"score_type": "ladder_level", "raw_score": _mean(scores), "direction": "higher_better",
			"details": {"climbs": finished, "open_climb": open_score, "open_counted": scores.size() > finished.size(), "max_level": levels.size()}}
	var ids: Array = work["run_ids"]
	var pooled := Store.read_all("trials").filter(func(r): return ids.has(str(r.get("task_run_id", ""))) and not r.get("practice", false))
	var sc := AbilityIndex.fixed_block_score(str(a["score"]), pooled)
	return {"score_type": str(a["score"]), "raw_score": sc["raw_score"], "direction": str(a["direction"]), "details": sc["details"]}


static func _mean(xs: Array) -> float:
	if xs.is_empty():
		return 0.0
	var s := 0.0
	for x in xs:
		s += float(x)
	return s / xs.size()


func _record_assessment(summary: Dictionary) -> void:
	var prior := Tasks.rows_in_band(Store.read_all("assessments")).filter(func(r): return str(r["task_id"]) == spec.id)
	var row := {
		"id": Store.uuid(), "player_id": Profile.player.get("id", ""), "task_id": spec.id,
		"task_run_id": run_id, "spec_version": spec.version,
		"score_type": assessment_result["score_type"], "raw_score": assessment_result["raw_score"],
		"direction": assessment_result["direction"], "is_baseline": prior.size() < 1,
		"details": assessment_result["details"], "ts": Store.now(),
		"play_score": _series_play_score(),
	}
	if Tasks.band_of(spec.id) != "":
		row["band"] = Tasks.band_of(spec.id)   # 13 Dec: the age band it was measured in
	Store.append("assessments", row)
	prior.append(row)
	prior.sort_custom(func(x, y): return str(x["ts"]) < str(y["ts"]))
	var idx := AbilityIndex.task_index(spec, prior)
	if not idx.is_empty():
		var ab := {
			"player_id": Profile.player.get("id", ""), "task_id": spec.id, "assessment_id": row["id"],
			"z": idx["z"], "self_index": idx["self_index"], "provisional": idx["provisional"],
			"skills": spec.data["targets"], "ts": row["ts"],
		}
		Store.append("ability", ab)
		Profile.record_assessment(spec.id, idx)
	summary["assessment"] = row


func _series_play_score() -> int:
	## Round 9 (16 Dec): the assessment's score uses the same formula as a play (PlayScore),
	## over the answers of all its parts.
	var ids: Array = assessment_series.get("run_ids", [])
	if ids.is_empty():
		return PlayScore.of_rows(spec, rows)
	return PlayScore.of_rows(spec, Store.read_all("trials").filter(func(r): return ids.has(str(r.get("task_run_id", "")))))


# ---------------- trial ----------------

func _success(sc: Dictionary, rt_ms: int, d: Dictionary) -> bool:
	var rule: Dictionary = spec.data["measures"]["success"]
	match str(rule["rule"]):
		"correct":
			return sc["correct"]
		"correct_within_limit":
			if not sc["correct"]:
				return false
			if not sc.get("responded", true):
				return true  # correct withholding has no RT
			return rt_ms >= 0 and rt_ms <= int(d[rule["rt_dimension"]])
		"accuracy_at_least":
			return float(sc["credit"]) >= float(rule["value"])
	return sc["correct"]


func _feedback_kind(sc: Dictionary) -> String:
	if mode == "assessment":
		return "none"
	var fb: Dictionary = spec.training().get("feedback", {})
	if not fb.get("immediate", false):
		return "none"
	if not sc["correct"] and fb.get("show_correct_answer", false):
		return "correct_answer"
	return "correctness"


func _play_trial(index: int, round_index: int, practice: bool, ask_conf: bool = false) -> Dictionary:
	## One trial that counts. A trial dropped by back (13 Dec) is not stored; once
	## the player picks Keep playing, a new item takes its place. {} when aborted, or when
	## the game's time ran out (18 Dec) before this answer was stored.
	while not aborted and not out_of_time:
		if held:
			await _released
			continue
		interrupted = false
		_in_trial = true
		var t0 := Time.get_ticks_msec()
		var m := await _trial(index, round_index, practice, ask_conf)
		active_ms += Time.get_ticks_msec() - t0   # a trial dropped by back counts up to the moment back came
		_in_trial = false
		if not m.get("void", false):
			return m
		_gen_ctx["void"] = true   # v2 item 4: a Listening message cut short makes way for a new one
		_set_misses = 0
	return {}


func _trial(index: int, round_index: int, practice: bool, ask_conf: bool = false) -> Dictionary:
	var d := engine.d.duplicate()
	var seed := rng.randi()
	var trng := RandomNumberGenerator.new()
	trng.seed = seed
	if not _block.is_empty():   # 18 Dec: where this item sits in its stretch; an item shown again keeps its place
		if _block_first < 0:
			_block_first = index
		_block["at"] = index - _block_first
		_gen_ctx["block"] = _block.duplicate()
	var stim: Dictionary = _generator.generate(d, spec.generator_params(), trng, _gen_ctx)
	trial_started.emit(run_id, index, d, seed)
	trial_stimulus.emit(run_id, index, stim)

	# STIMULUS
	presentation.refresh_hint(d)   # the reminder line follows the difficulty ({steps}, 14 Dec)
	var look := new_look(spec, _labels, _look_d, d, _look_stim, stim)
	if not look.is_empty():
		# round 8 (15 Dec): the new look comes first, on its own, for about 1.5 s; no tap
		new_look_shown.emit(run_id, index, look)
		await _step(presentation.show_new_look.bind(stim, look))
		if aborted:
			return {}
		if interrupted:
			return {"void": true}
	_look_d = d
	_look_stim = stim
	var onset_v = await _step(presentation.present.bind(stim, d))
	if aborted:
		return {}
	if interrupted:
		return {"void": true}
	if spec != null and spec.id in TaskSpec.MINUTE_GAMES:
		highest_stage = maxi(highest_stage, int(d.stage))
	var onset_us: int = int(onset_v)
	stimulus_shown.emit(run_id, index, onset_us)

	# INTERACTION + RESPONSE
	var inp: Dictionary = spec.data["input"]
	var window := {
		"timeout_ms": spec.resolve_ms(inp["timeout_ms"], d, int(stim.get("item_count", 1))),
		"open_after_ms": int(inp.get("open_after_ms", 0)),
		"item_count": int(stim.get("item_count", 1)),
		"options": stim.get("options", inp.get("options", [])),
	}
	if stim.has("timeout_ms") and spec.id in TaskSpec.MINUTE_GAMES:
		window.timeout_ms = stim.timeout_ms
	var raw_v = await _step(presentation.open_input.bind(window))
	if aborted:
		return {}
	if interrupted:
		return {"void": true}
	var raw: Dictionary = raw_v
	var first_us := int(raw.get("first_input_us", 0))
	var rt_ms := int((first_us - onset_us) / 1000) if first_us > 0 else -1
	var opened_us := int(raw.get("opened_us", onset_us))
	var latency_ms := int((first_us - opened_us) / 1000) if first_us > 0 else -1

	# MEASUREMENT
	var sc: Dictionary = _scorer.score(stim, raw, spec)
	var anticipation_ms := int(spec.data["measures"].get("anticipation_ms", 150))
	if rt_ms >= 0 and rt_ms < anticipation_ms:
		sc = {"correct": false, "credit": 0.0, "error_type": "anticipation", "responded": true}
	var success := _success(sc, rt_ms, d)
	var kind := _feedback_kind(sc)
	var cc := {}
	if catch_game(spec):   # round 8 (mockup 10): what to tap, what was caught, wrong taps
		cc = catch_counts(stim, raw.get("items", []), str(sc.get("error_type", "")) == "anticipation")
	var none_turn := not cc.is_empty() and int(cc["targets"]) == 0 and int(cc["false_taps"]) == 0
	var confidence: Variant = null
	if ask_conf and not practice and mode == "training" and not none_turn:   # one random trial per round (13 Dec); never on a turn that does not count
		confidence = await _step(presentation.ask_confidence)
		if aborted:
			return {}
	if interrupted:
		return {"void": true}   # dropped before its answer was stored
	var m := {
		"task_run_id": run_id, "trial_index": index, "round_index": round_index, "practice": practice,
		"mode": mode, "difficulty": d, "difficulty_index": spec.composite(d), "seed": seed,
		"expected": stim["expected"], "response": raw.get("items", []),
		"correct": sc["correct"], "credit": sc["credit"], "success": success,
		"signal": stim.get("is_target", true), "responded": sc.get("responded", true),
		"rt_ms": rt_ms, "latency_ms": latency_ms, "error_type": sc["error_type"], "confidence": confidence,
		"stimulus_kind": stim.get("kind", spec.generator_type()), "congruent": stim.get("congruent", null),
		"feedback_kind": kind, "ts": Store.now(),
		"accepted_n": 1 if stim.expected is Array else maxi(1, (stim.get("accepted", []) as Array).size()),
		"options_n": (window["options"] as Array).size() if window["options"] is Array else 0,   # round 9: the luck of a random tap (PlayScore)
	}
	m.merge(cc)
	if spec.id == "flip_match":
		var total := int(stim.item_count)
		m.pairs = total if sc.correct else 0
		m.turns = maxi(total, int(raw.get("turns", total)))
		m.credit = float(m.pairs) / m.turns
		sc.credit = m.credit
	if stim.has("listen_s"):   # v2 item 4: how long the message took to hear
		m["listen_s"] = stim["listen_s"]
	if stim.has("passage"):
		m["read_sentences"] = stim["passage"].size()
	response_received.emit(run_id, index, m["response"], rt_ms)
	trial_scored.emit(run_id, index, m)
	if stim.has("prospective_cue"):
		m["prospective_cue"] = stim.prospective_cue
	Store.append("trials", m)
	if not practice and stim.has("spaced_entry"):
		SpacedGrids.record(stim, bool(sc.correct))
	answered += 1
	if not practice:
		rows.append(m)

	# FEEDBACK
	await _step(presentation.show_feedback.bind({"correct": sc["correct"], "credit": sc["credit"], "expected": stim["expected"], "response": m["response"], "kind": kind, "stimulus": stim, "rt_ms": rt_ms, "error_type": sc["error_type"]}, mode))
	if aborted:
		return m
	feedback_shown.emit(run_id, index, kind)

	# ADAPT
	if not practice and mode == "training":
		var before_trial := spec.composite(engine.d)
		var ch := {}
		if spec.id == "group_it":
			_sort_outcomes.append(success)
			if stim.kind == "recall":
				for outcome in _sort_outcomes:
					var change := engine.on_trial(outcome)
					if not change.is_empty():
						ch = change
				_sort_outcomes.clear()
		else:
			ch = engine.on_trial(success)
		if stim.has("set_end"):   # v2 item 4 (18 Dec): Listening changes after each message's questions
			if not success:
				_set_misses += 1
			if bool(stim["set_end"]):
				ch = engine.on_set(_set_misses)
				_set_misses = 0
		if not ch.is_empty():
			difficulty_changed.emit(run_id, index, ch["dimension"], ch["old"], ch["new"], ch["reason"])
			_emit_now(before_trial)
	return m


func _emit_now(before: float) -> void:
	var now := spec.composite(engine.d)
	difficulty_now.emit(run_id, now, 1 if now > before + 1e-9 else (-1 if now < before - 1e-9 else 0))


func _summary() -> Dictionary:
	var n := rows.size()
	var correct := 0
	var succ := 0
	var rts: Array = []
	var errors := {}
	var conf_n := 0
	var conf_correct_sure := 0
	for m in rows:
		if m["correct"]:
			correct += 1
			if int(m["rt_ms"]) >= 0:
				rts.append(int(m["rt_ms"]))
		if m["success"]:
			succ += 1
		var et := str(m["error_type"])
		if et != "":
			errors[et] = int(errors.get(et, 0)) + 1
		if m["confidence"] != null:
			conf_n += 1
			if (int(m["confidence"]) == 3) == bool(m["correct"]):
				conf_correct_sure += 1
	var s := {
		"task_id": spec.id, "mode": mode, "slot": slot, "trials": n,
		"accuracy": float(correct) / n if n > 0 else 0.0,
		"success_rate": float(succ) / n if n > 0 else 0.0,
		"rt_median_ms": AbilityIndex.median(rts), "errors": errors,
		"calibration": float(conf_correct_sure) / conf_n if conf_n > 0 else -1.0,
		"start_difficulty": start_difficulty, "end_difficulty": engine.d.duplicate(),
		"reach": spec.composite(engine.d), "aborted": aborted,
		"active_s": snappedf(active_ms / 1000.0, 0.1), "answered": answered,
		"play_score": PlayScore.of_rows(spec, rows),   # round 9 (16 Dec): 0 to 1000, -1 with no answers
	}
	if spec != null and spec.id in TaskSpec.MINUTE_GAMES:
		s["correct_questions"] = correct
		s["wrong_questions"] = n - correct
		s["timeouts"] = int(errors.get("omission", 0))
		s["highest_stage"] = highest_stage
	var longest := -1.0
	if spec.id == "flip_match":
		s.accuracy = FlipMatch.efficiency(rows)
		s.pairs = 0
		s.turns = 0
		for row in rows:
			s.pairs += int(row.pairs)
			s.turns += int(row.turns)
	var longest_read := 0
	for m in rows:
		if m.has("read_sentences"):
			longest_read = maxi(longest_read, int(m["read_sentences"]))
		if m.has("listen_s"):
			longest = maxf(longest, float(m["listen_s"]))
	if longest_read > 0:
		s["longest_read_sentences"] = longest_read
		s["right"] = correct
	if longest >= 0.0:   # v2 item 4 (18 Dec): "7 of 8 right", "0:16 longest" on the end page
		s["longest_listen_s"] = longest
		s["right"] = correct
	if catch_game(spec):   # round 8 (mockup 10): the whole game's catches and wrong taps
		var tally := {"targets": 0, "caught": 0, "false_taps": 0}
		for m in rows:
			_add_counts(tally, m)
		tally["label"] = catch_label(spec)
		s["catch"] = tally
		s["accuracy"] = tally_score(tally) if n > 0 else 0.0
	if not assessment_result.is_empty():
		s["raw_score"] = assessment_result["raw_score"]
		s["score_type"] = assessment_result["score_type"]
		s["details"] = assessment_result["details"]
	if spec.id == "prospective_memory":
		var cues := rows.filter(func(r): return r.get("prospective_cue", false))
		s["prospective_cues"] = cues.size()
		s["prospective_right"] = cues.filter(func(r): return r.correct).size()
	return s
