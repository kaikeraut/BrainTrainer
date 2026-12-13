class_name SessionPlanner
extends RefCounted
## Fills a user-selected duration with warm-up, core, challenge and cool-down slots
## across the unlocked tasks (F4, F9.3). Pure function of (duration, specs, profile state).
## Slot: {task_id, slot, rounds, ease_steps, presentation_id}

const FEEDBACK_OVERHEAD_S := 1.5
const INSTRUCTIONS_S := 8.0
const MIN_CORE_ROUNDS := 1


static func estimate_s(spec: TaskSpec, rounds: int) -> float:
	var tr := spec.training()
	var per_trial := float(spec.data["metadata"]["typical_trial_s"]) + FEEDBACK_OVERHEAD_S
	return rounds * int(tr["trials_per_round"]) * per_trial + INSTRUCTIONS_S


static func unlock_level(spec: TaskSpec) -> int:
	## Player level that opens the task (metadata.unlock.level; 13 Dec decision:
	## three tasks at level 1, then one task per level in a fixed order).
	return int(spec.data["metadata"].get("unlock", {}).get("level", 1))


static func is_unlocked(spec: TaskSpec, level: int) -> bool:
	return level >= unlock_level(spec)


static func unlocked(specs: Array, level: int) -> Array:
	return specs.filter(func(s): return is_unlocked(s, level))


static func _priority(spec: TaskSpec, state: Dictionary, recent: Array) -> float:
	## Lower reach and longer since last play rank first; never the task just played.
	var reach := 0.0
	var ds: Dictionary = state.get("difficulty_state", {})
	if ds.has(spec.id):
		reach = float(ds[spec.id]["reach"])
	var runs := int(state.get("run_counts", {}).get(spec.id, 0))
	var p := (1.0 - reach) + (0.5 if runs == 0 else 0.0) + 0.02 * maxf(0.0, 10.0 - runs)
	var idx := recent.find(spec.id)
	if idx >= 0:
		p -= 1.0 / (idx + 1)
	return p


static func _presentation_for(spec: TaskSpec, state: Dictionary) -> String:
	## Rotate presentations by run count so both get played (F10.5 variants).
	var pres: Array = spec.data["presentations"]
	if pres.size() <= 1:
		return str(pres[0]["id"])
	var runs := int(state.get("run_counts", {}).get(spec.id, 0))
	return str(pres[runs % pres.size()]["id"])


static func plan(duration_s: int, specs: Array, state: Dictionary = {}) -> Array:
	var slots: Array = []
	var avail := unlocked(specs, int(state.get("level", 1)))
	if avail.is_empty():
		return slots
	var recent: Array = []
	var budget := float(duration_s)

	# warm-up: the quickest task, one round, eased two steps
	avail.sort_custom(func(a, b): return estimate_s(a, 1) < estimate_s(b, 1))
	var warm: TaskSpec = avail[0]
	slots.append({"task_id": warm.id, "slot": "warm_up", "rounds": 1, "ease_steps": 2, "presentation_id": _presentation_for(warm, state)})
	budget -= estimate_s(warm, 1)
	recent.push_front(warm.id)

	# reserve cool-down (one round of the warm-up task's twin or itself)
	var cool_reserve := estimate_s(warm, 1)
	budget -= cool_reserve

	# core: highest priority task that fits, repeat until budget is used
	var guard := 0
	while guard < 20:
		guard += 1
		var ranked := avail.duplicate()
		ranked.sort_custom(func(a, b): return _priority(a, state, recent) > _priority(b, state, recent))
		var placed := false
		# first pass: never the task just played; second pass: allow it if nothing else fits
		for allow_repeat in [false, true]:
			for spec in ranked:
				if not allow_repeat and not recent.is_empty() and spec.id == recent[0]:
					continue
				var full := int(spec.training()["rounds"])
				var rounds := full
				while rounds >= MIN_CORE_ROUNDS and estimate_s(spec, rounds) > budget:
					rounds -= 1
				if rounds < MIN_CORE_ROUNDS:
					continue
				slots.append({"task_id": spec.id, "slot": "core", "rounds": rounds, "ease_steps": 1, "presentation_id": _presentation_for(spec, state)})
				budget -= estimate_s(spec, rounds)
				recent.push_front(spec.id)
				placed = true
				break
			if placed:
				break
		if not placed:
			break

	# challenge: turn the last core slot of the highest-reach task into a push (starts one step harder)
	var best_i := -1
	var best_reach := -1.0
	var ds: Dictionary = state.get("difficulty_state", {})
	for i in slots.size():
		if slots[i]["slot"] != "core":
			continue
		var r := float(ds.get(slots[i]["task_id"], {}).get("reach", 0.0))
		if r > best_reach:
			best_reach = r
			best_i = i
	if best_i >= 0 and slots.filter(func(s): return s["slot"] == "core").size() >= 2:
		slots[best_i]["slot"] = "challenge"
		slots[best_i]["ease_steps"] = -1

	# cool-down: lowest-reach task that is not the last one, one round, eased one step, feedback on
	var cool: TaskSpec = warm
	var ranked2 := avail.duplicate()
	ranked2.sort_custom(func(a, b): return _priority(a, state, recent) > _priority(b, state, recent))
	budget += cool_reserve
	for spec in ranked2:
		if (recent.is_empty() or spec.id != recent[0]) and estimate_s(spec, 1) <= budget:
			cool = spec
			break
	slots.append({"task_id": cool.id, "slot": "cool_down", "rounds": 1, "ease_steps": 1, "presentation_id": _presentation_for(cool, state)})
	return slots


static func total_estimate_s(plan: Array, specs_by_id: Dictionary) -> float:
	var t := 0.0
	for s in plan:
		t += estimate_s(specs_by_id[s["task_id"]], int(s["rounds"]))
	return t
