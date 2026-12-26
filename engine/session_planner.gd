class_name SessionPlanner
extends RefCounted
## Fills a user-selected duration with warm-up, core, challenge and cool-down slots
## across the unlocked tasks (F4, F9.3). Pure function of (duration, specs, profile state).
## Slot: {task_id, slot, rounds, ease_steps, presentation_id}
## Round 8, 15 Dec (change 8): with state.picks (the games the player chose on
## Home) the session plays only those games (plan_picks); state.pace holds the
## player's real seconds per answer in the games they have played (paces).

const FEEDBACK_OVERHEAD_S := 1.5
const INSTRUCTIONS_S := 8.0
const MIN_CORE_ROUNDS := 1
const PACE_RUNS := 3          # a game's pace comes from the player's last 3 finished runs of it
const PACE_MIN_FACTOR := 0.5  # and stays within half and three times the game's usual pace
const PACE_MAX_FACTOR := 3.0


static func estimate_s(spec: TaskSpec, rounds: int, pace_s: float = 0.0) -> float:
	## pace_s > 0: the player's own seconds per answer, feedback included (round 8).
	var tr := spec.training()
	var per_trial := pace_s if pace_s > 0.0 else usual_pace_s(spec)
	return rounds * int(tr["trials_per_round"]) * per_trial + INSTRUCTIONS_S


static func usual_pace_s(spec: TaskSpec) -> float:
	return float(spec.data["metadata"]["typical_trial_s"]) + FEEDBACK_OVERHEAD_S


static func round_minutes(spec: TaskSpec, pace_s: float = 0.0) -> int:
	## One round of a game in whole minutes, at least 1, as Home and Choose games
	## show it (round 8, 15 Dec: "about 2 min"). Extra rounds are not counted.
	return maxi(1, roundi(estimate_s(spec, 1, pace_s) / 60.0))


static func picks_minutes(specs: Array, pace: Dictionary = {}) -> int:
	## The minutes the picked games use: one round each, each rounded on its own
	## (mockups 4 and 5: 1 + 1 + 2 = "about 4 of 5 min").
	var m := 0
	for spec in specs:
		m += round_minutes(spec, float(pace.get(spec.id, 0.0)))
	return m


static func unlock_level(spec: TaskSpec) -> int:
	## Player level that opens the task (metadata.unlock.level; 13 Dec decision:
	## three tasks at level 1, then one task per level in a fixed order).
	return int(spec.data["metadata"].get("unlock", {}).get("level", 1))


static func is_unlocked(spec: TaskSpec, level: int, retained: Array = []) -> bool:
	# Godot editor runs expose every game for design and device testing. The
	# environment switch also makes the same override available to headless runs.
	return (OS.has_feature("editor") and DisplayServer.get_name() != "headless") or OS.get_environment("AVADHAN_UNLOCK_ALL") == "1" or level >= unlock_level(spec) or retained.has(spec.id)


static func unlocked(specs: Array, level: int, retained: Array = []) -> Array:
	return specs.filter(func(s): return is_unlocked(s, level, retained))


static func _priority(spec: TaskSpec, state: Dictionary, recent: Array) -> float:
	## Lower reach and longer since last play rank first; never the task just played.
	var reach := 0.0
	var ds: Dictionary = state.get("difficulty_state", {})
	if ds.has(spec.id):
		reach = float(ds[spec.id]["reach"])
	var runs := int(state.get("run_counts", {}).get(spec.id, 0))
	var p := (1.0 - reach) + (0.5 if runs == 0 else 0.0) + 0.02 * maxf(0.0, 10.0 - runs)
	if state.get("due_games", []).has(spec.id):
		p += 2.0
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
	if not (state.get("picks", []) as Array).is_empty():
		var picked := plan_picks(duration_s, specs, state)
		if not picked.is_empty():
			return share_seconds(picked, duration_s, specs, state)
	var slots: Array = []
	var avail := unlocked(specs, int(state.get("level", 1)), state.get("unlocks", []))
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
	return share_seconds(slots, duration_s, specs, state)


static func share_seconds(slots: Array, duration_s: int, specs: Array, state: Dictionary = {}) -> Array:
	## 18 Dec: each game's own part of the session's minutes, "seconds" in its slot (its
	## clock in the session). Auto splits the way its planned rounds would take (a short
	## warm-up and cool-down); picked games share by the length of one round, so each gets
	## about the same number of rounds (the extra rounds plan_picks hands out in turn would
	## give some games twice the time of others). The rules page is left out (a game's
	## clock starts at its first question), and the parts add up to the session's length
	## exactly. A game then plays rounds until its time is up.
	var by_id := {}
	for s in specs:
		by_id[(s as TaskSpec).id] = s
	var pace: Dictionary = state.get("pace", {})
	var weights: Array = []
	var total := 0.0
	for sl in slots:
		var w := 1.0
		if by_id.has(str(sl["task_id"])):
			var spec: TaskSpec = by_id[str(sl["task_id"])]
			var rounds := 1 if sl.get("picked", false) else int(sl["rounds"])
			w = maxf(1.0, estimate_s(spec, rounds, float(pace.get(spec.id, 0.0))) - INSTRUCTIONS_S)
		weights.append(w)
		total += w
	var upto := 0.0
	var given := 0
	for i in slots.size():
		upto += float(weights[i])
		var end := int(round(float(duration_s) * upto / total))
		slots[i]["seconds"] = end - given
		given = end
	return slots


static func plan_picks(duration_s: int, specs: Array, state: Dictionary) -> Array:
	## Round 8, 15 Dec (change 8): only the games the player picked, one slot each.
	## The app sets the order: the quickest game first, eased two steps like
	## today's warm-up, then the others by need (_priority), ties in manifest
	## order. Every game gets a round even when they don't all fit (Home then asks
	## for a longer session; no game is dropped). More rounds fill the time left:
	## one more for each game in turn while it fits, the first game last.
	## Each slot says "picked": true. [] when no picked game is open.
	var picks: Array = state.get("picks", [])
	var pace: Dictionary = state.get("pace", {})
	var level := int(state.get("level", 1))
	var pos := {}
	var chosen: Array = []
	for i in specs.size():
		var spec: TaskSpec = specs[i]
		pos[spec.id] = i
		if picks.has(spec.id) and is_unlocked(spec, level, state.get("unlocks", [])):
			chosen.append(spec)
	if chosen.is_empty():
		return []
	var est := func(spec: TaskSpec, rounds: int) -> float:
		return estimate_s(spec, rounds, float(pace.get(spec.id, 0.0)))
	chosen.sort_custom(func(a, b):
		var ea: float = est.call(a, 1)
		var eb: float = est.call(b, 1)
		return ea < eb or (ea == eb and pos[a.id] < pos[b.id]))
	var order: Array = [chosen.pop_front()]
	chosen.sort_custom(func(a, b):
		var pa := _priority(a, state, [])
		var pb := _priority(b, state, [])
		return pa > pb or (pa == pb and pos[a.id] < pos[b.id]))
	order.append_array(chosen)
	var slots: Array = []
	var total := 0.0
	for i in order.size():
		var spec: TaskSpec = order[i]
		slots.append({"task_id": spec.id, "slot": "warm_up" if i == 0 else "core", "rounds": 1,
			"ease_steps": 2 if i == 0 else 1, "presentation_id": _presentation_for(spec, state), "picked": true})
		total += est.call(spec, 1)
	var turn: Array = range(1, order.size())
	turn.append(0)
	var added := true
	var guard := 0
	while added and guard < 200:
		guard += 1
		added = false
		for i in turn:
			var r := int(slots[i]["rounds"])
			var more: float = est.call(order[i], r + 1) - est.call(order[i], r)
			if more > 0.0 and total + more <= float(duration_s):
				slots[i]["rounds"] = r + 1
				total += more
				added = true
	return slots


static func paces(runs: Array, specs: Array) -> Dictionary:
	## Round 8, 15 Dec: the player's real seconds per answer in each game they have
	## played, from their stored task runs (oldest first): the time spent on the
	## answers (active_s, feedback included) over the answers given, in their last
	## PACE_RUNS finished training runs (sessions and free play). A game's first
	## finished run also had its practice answers. Kept between PACE_MIN_FACTOR and
	## PACE_MAX_FACTOR times the game's usual pace, so one odd run can't make a game
	## look tiny or huge. task_id -> seconds.
	var by_id := {}
	for spec in specs:
		by_id[spec.id] = spec
	var seen := {}   # task_id -> an earlier finished run (the first one had the practice)
	var used := {}   # task_id -> [[active_s, answers], ...], oldest first
	for r in runs:
		var tid := str(r.get("task_id", ""))
		if not by_id.has(tid) or bool(r.get("aborted", false)):
			continue
		var first := not seen.has(tid)
		seen[tid] = true
		if str(r.get("mode", "")) != "training" or not (r.get("summary") is Dictionary):
			continue
		var sm: Dictionary = r["summary"]
		var answers := int(sm.get("trials", 0))
		if first:
			answers += int((by_id[tid] as TaskSpec).training().get("practice_trials", 0))
		var active := float(r.get("active_s", sm.get("active_s", 0.0)))
		if answers > 0 and active > 0.0:
			if not used.has(tid):
				used[tid] = []
			(used[tid] as Array).append([active, answers])
	var out := {}
	for tid in used:
		var s := 0.0
		var n := 0
		for e in (used[tid] as Array).slice(-PACE_RUNS):
			s += float(e[0])
			n += int(e[1])
		var usual := usual_pace_s(by_id[tid])
		out[tid] = clampf(s / n, PACE_MIN_FACTOR * usual, PACE_MAX_FACTOR * usual)
	return out


static func total_estimate_s(plan: Array, specs_by_id: Dictionary) -> float:
	var t := 0.0
	for s in plan:
		t += estimate_s(specs_by_id[s["task_id"]], int(s["rounds"]))
	return t
