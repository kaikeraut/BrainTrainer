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
signal task_run_ended(run_id: String, summary: Dictionary, aborted: bool)

var spec: TaskSpec
var presentation: Node
var mode := "training"
var slot := "core"
var session_id := ""
var rounds_override := 0
var trials_override := 0           # 0 = spec trials_per_round (training) / spec counts (assessment)
var start_difficulty: Dictionary = {}
var practice_allowed := true
var presentation_id := ""

var run_id := ""
var engine: DifficultyEngine
var rng := RandomNumberGenerator.new()
var aborted := false
var rows: Array[Dictionary] = []
var started_at := ""
var assessment_result: Dictionary = {}
var _generator: GDScript
var _scorer: GDScript
var _gen_ctx: Dictionary = {}


signal _step_done
var _step_gen := 0
const FULL_INSTRUCTIONS_PLAYS := 3   # full text for the first plays, then a one-line reminder


func abort() -> void:
	## Takes effect at once: whatever presentation call is pending is abandoned and
	## run() unwinds, writes the task_run row as aborted and emits task_run_ended.
	if aborted:
		return
	aborted = true
	_step_done.emit()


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
	if not box["done"] and not aborted:
		await _step_done
	return box["value"]


static func reminder_of(description: String) -> String:
	var i := description.find(". ")
	return description.substr(0, i + 1) if i > 0 else description


func run() -> Dictionary:
	add_to_group("task_runner")
	run_id = Store.uuid()
	started_at = Store.now()
	rng.randomize()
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
	engine = DifficultyEngine.new(spec, start_difficulty)
	task_run_started.emit(run_id, spec.id, mode, str(pres["id"]), engine.d.duplicate())

	# START + INSTRUCTIONS (full text for the first plays, then a one-line reminder)
	presentation.setup(spec, pres.get("params", {}))
	var plays := Profile.run_count(spec.id)
	var first_run := plays == 0
	var full := plays < FULL_INSTRUCTIONS_PLAYS
	var description := str(spec.data.get("description", ""))
	await _step(presentation.show_instructions.bind(description if full else reminder_of(description), full))

	if not aborted:
		if mode == "assessment":
			await _run_assessment(first_run)
		else:
			await _run_training(first_run)

	# COMPLETION
	var summary := _summary()
	if not aborted:
		if mode == "training":
			Profile.store_difficulty(spec, engine.d)
		Profile.bump_run(spec.id)
	Store.append("task_runs", {
		"id": run_id, "session_id": session_id, "player_id": Profile.player.get("id", ""),
		"task_id": spec.id, "spec_version": spec.version, "mode": mode, "slot": slot,
		"presentation_id": str(pres["id"]), "started_at": started_at, "ended_at": Store.now(),
		"start_difficulty": start_difficulty, "end_difficulty": engine.d.duplicate(),
		"rng_seed": run_seed, "summary": summary, "aborted": aborted,
	})
	if mode == "assessment" and not aborted and not assessment_result.is_empty():
		_record_assessment(summary)
	if not aborted:
		await _step(presentation.show_completion.bind(summary))
	task_run_ended.emit(run_id, summary, aborted)
	return summary


# ---------------- training ----------------

func _run_training(first_run: bool) -> void:
	var tr := spec.training()
	if first_run and practice_allowed:
		for i in int(tr.get("practice_trials", 0)):
			if aborted:
				break
			await _trial(i, 0, true)
	var rounds := rounds_override if rounds_override > 0 else int(tr["rounds"])
	var tpr := trials_override if trials_override > 0 else int(tr["trials_per_round"])
	var idx := 0
	for r in rounds:
		if aborted:
			break
		round_started.emit(run_id, r, engine.d.duplicate())
		var ok := 0
		for t in tpr:
			if aborted:
				break
			var m := await _trial(idx, r, false)
			idx += 1
			if m.get("success", false):
				ok += 1
		var acc := float(ok) / float(tpr)
		var ch := engine.on_round(acc)
		if not ch.is_empty():
			difficulty_changed.emit(run_id, idx - 1, ch["dimension"], ch["old"], ch["new"], ch["reason"])
		round_ended.emit(run_id, r, {"accuracy": acc, "difficulty": engine.d.duplicate()})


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
		for i in fam:
			if aborted:
				break
			await _trial(i, 0, true)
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
		for t in tpl:
			if aborted:
				break
			var m := await _trial(idx, li, false)
			idx += 1
			if m.get("success", false):
				ok += 1
		var passed: bool
		if a.has("pass_count"):
			passed = ok >= int(a["pass_count"])
		else:
			passed = float(ok) / tpl >= float(a["pass_accuracy"])
		level_results.append({"level": li + 1, "successes": ok, "passed": passed})
		round_ended.emit(run_id, li, {"accuracy": float(ok) / tpl, "difficulty": engine.d.duplicate(), "passed": passed})
		if passed:
			highest = li + 1
			failed_streak = 0
		else:
			failed_streak += 1
			if first_failed_partial < 0.0:
				first_failed_partial = float(ok) / tpl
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
	for i in n:
		if aborted:
			break
		await _trial(i, 0, false)
	var sc := AbilityIndex.fixed_block_score(str(a["score"]), rows)
	round_ended.emit(run_id, 0, {"accuracy": sc["details"]["accuracy"], "difficulty": engine.d.duplicate()})
	assessment_result = {
		"score_type": str(a["score"]), "raw_score": sc["raw_score"],
		"direction": str(a["direction"]), "details": sc["details"],
	}


func _record_assessment(summary: Dictionary) -> void:
	var prior := Store.read_all("assessments").filter(func(r): return str(r["task_id"]) == spec.id)
	var row := {
		"id": Store.uuid(), "player_id": Profile.player.get("id", ""), "task_id": spec.id,
		"task_run_id": run_id, "spec_version": spec.version,
		"score_type": assessment_result["score_type"], "raw_score": assessment_result["raw_score"],
		"direction": assessment_result["direction"], "is_baseline": prior.size() < 2,
		"details": assessment_result["details"], "ts": Store.now(),
	}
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


func _trial(index: int, round_index: int, practice: bool) -> Dictionary:
	var d := engine.d.duplicate()
	var seed := rng.randi()
	var trng := RandomNumberGenerator.new()
	trng.seed = seed
	var stim: Dictionary = _generator.generate(d, spec.generator_params(), trng, _gen_ctx)
	trial_started.emit(run_id, index, d, seed)
	trial_stimulus.emit(run_id, index, stim)

	# STIMULUS
	var onset_v = await _step(presentation.present.bind(stim, d))
	if aborted:
		return {}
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
	var raw_v = await _step(presentation.open_input.bind(window))
	if aborted:
		return {}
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
	var confidence: Variant = null
	if bool(spec.training().get("confidence_overlay", false)) and not practice:
		confidence = await _step(presentation.ask_confidence)
		if aborted:
			return {}
	var m := {
		"task_run_id": run_id, "trial_index": index, "round_index": round_index, "practice": practice,
		"mode": mode, "difficulty": d, "difficulty_index": spec.composite(d), "seed": seed,
		"expected": stim["expected"], "response": raw.get("items", []),
		"correct": sc["correct"], "credit": sc["credit"], "success": success,
		"signal": stim.get("is_target", true), "responded": sc.get("responded", true),
		"rt_ms": rt_ms, "latency_ms": latency_ms, "error_type": sc["error_type"], "confidence": confidence,
		"stimulus_kind": stim.get("kind", spec.generator_type()), "congruent": stim.get("congruent", null),
		"feedback_kind": kind, "ts": Store.now(),
	}
	response_received.emit(run_id, index, m["response"], rt_ms)
	trial_scored.emit(run_id, index, m)
	Store.append("trials", m)
	if not practice:
		rows.append(m)

	# FEEDBACK
	await _step(presentation.show_feedback.bind({"correct": sc["correct"], "credit": sc["credit"], "expected": stim["expected"], "response": m["response"], "kind": kind, "stimulus": stim}, mode))
	if aborted:
		return m
	feedback_shown.emit(run_id, index, kind)

	# ADAPT
	if not practice and mode == "training":
		var ch := engine.on_trial(success)
		if not ch.is_empty():
			difficulty_changed.emit(run_id, index, ch["dimension"], ch["old"], ch["new"], ch["reason"])
	return m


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
	}
	if not assessment_result.is_empty():
		s["raw_score"] = assessment_result["raw_score"]
		s["score_type"] = assessment_result["score_type"]
		s["details"] = assessment_result["details"]
	return s
