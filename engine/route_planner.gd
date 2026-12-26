class_name RoutePlanner
extends RefCounted
const ID := "route_planner"
const NAMES := ["Easy", "Medium", "Advanced"]
const EXAMPLES := [
	{"n": 4, "start": 12, "finish": 3, "stops": [5], "walls": [1, 6, 10], "key": -1, "gate": -1},
	{"n": 5, "start": 20, "finish": 4, "stops": [6, 18], "walls": [2, 7, 12, 16, 17], "key": -1, "gate": -1},
	{"n": 6, "start": 30, "finish": 5, "stops": [14, 10], "walls": [1, 7, 13, 19, 25, 9, 21, 27], "key": 28, "gate": 16}
]

static func adjacent(p: Dictionary, cell: int) -> Array:
	var out := []
	var n := int(p.n)
	var row := cell / n
	var col := cell % n
	if row > 0:
		out.append(cell - n)
	if col < n - 1:
		out.append(cell + 1)
	if row < n - 1:
		out.append(cell + n)
	if col > 0:
		out.append(cell - 1)
	return out

static func initial(p: Dictionary) -> Dictionary:
	return {"cell": int(p.start), "stop": 0, "key": false}

static func step(p: Dictionary, state: Dictionary, cell: int) -> Dictionary:
	if not adjacent(p, int(state.cell)).has(cell):
		return {"error": "Choose a neighboring square. Diagonal moves are not allowed."}
	if p.walls.has(cell):
		return {"error": "That square is blocked. Plan a route around it."}
	if cell == int(p.gate) and not state.key:
		return {"error": "Collect the key before crossing the gate."}
	var at := (p.stops as Array).find(cell)
	if at > int(state.stop):
		return {"error": "Visit checkpoint %s first." % char(65 + int(state.stop))}
	if cell == int(p.finish):
		if int(state.stop) < p.stops.size():
			return {"error": "Visit every checkpoint in order before Finish."}
		if int(p.key) >= 0 and not state.key:
			return {"error": "Collect the key before finishing."}
	return {"cell": cell, "stop": int(state.stop) + int(at == int(state.stop)), "key": bool(state.key) or cell == int(p.key)}

static func trace(p: Dictionary, route: Array) -> Dictionary:
	if route.is_empty() or int(route[0]) != int(p.start):
		return {"error": "The route must begin at Start."}
	var state := initial(p)
	for cell in route.slice(1):
		state = step(p, state, int(cell))
		if state.has("error"):
			return state
	return state

static func solve(p: Dictionary) -> Array:
	var queue := [initial(p).merged({"route": [int(p.start)]})]
	var seen := {}
	var cursor := 0
	while cursor < queue.size():
		var state: Dictionary = queue[cursor]
		cursor += 1
		if int(state.cell) == int(p.finish) and int(state.stop) == p.stops.size() and (int(p.key) < 0 or state.key):
			return state.route
		for cell in adjacent(p, int(state.cell)):
			var next := step(p, state, int(cell))
			if next.has("error"):
				continue
			var signature := "%d/%d/%d" % [next.cell, next.stop, int(next.key)]
			if seen.has(signature):
				continue
			seen[signature] = true
			next.route = state.route + [int(cell)]
			queue.append(next)
	return []

static func normalize(p: Dictionary) -> Dictionary:
	var result := p.duplicate(true)
	for field in ["n", "start", "finish", "key", "gate", "stage", "optimal", "budget"]:
		if result.has(field):
			result[field] = int(result[field])
	for field in ["walls", "stops"]:
		result[field] = (result.get(field, []) as Array).map(func(cell): return int(cell))
	return result

static func validate(p: Dictionary) -> bool:
	for field in ["n", "start", "finish", "walls", "stops", "key", "gate"]:
		if not p.has(field):
			return false
	var n := int(p.n)
	if n < 4 or n > 6 or p.stops.size() < 1 or p.stops.size() > 2:
		return false
	var reserved: Array = [int(p.start), int(p.finish)] + p.stops
	if int(p.key) >= 0:
		reserved.append(int(p.key))
		reserved.append(int(p.gate))
	var unique := {}
	for cell in reserved:
		if int(cell) < 0 or int(cell) >= n * n or unique.has(int(cell)) or p.walls.has(int(cell)):
			return false
		unique[int(cell)] = true
	return not solve(p).is_empty()

static func puzzle(stage: int, seed: int) -> Dictionary:
	stage = clampi(stage, 1, 3)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for attempt in 100:
		var n := stage + 3
		var available := range(n * n)
		var start := n * (n - 1)
		var finish := n - 1
		available.erase(start)
		available.erase(finish)
		available = VisualMemoryShown._shuffle(available, rng)
		var stops := [int(available.pop_back())]
		if stage > 1:
			stops.append(int(available.pop_back()))
		var key := int(available.pop_back()) if stage == 3 else -1
		var gate := int(available.pop_back()) if stage == 3 else -1
		var p := {"n": n, "start": start, "finish": finish, "stops": stops, "walls": available.slice(0, [3, 5, 8][stage - 1]), "key": key, "gate": gate}
		var solution := solve(p)
		if solution.is_empty() or solution.size() < 2 * n or (stage == 3 and not solution.has(gate)):
			continue
		p.stage = stage
		p.id = "%d-%d-%d" % [stage, seed, attempt]
		p.optimal = solution.size() - 1
		p.budget = int(p.optimal) + 4 if stage == 3 else 0
		return p
	var fallback: Dictionary = EXAMPLES[stage - 1].duplicate(true)
	fallback.stage = stage
	fallback.id = "%d-%d-example" % [stage, seed]
	fallback.optimal = solve(fallback).size() - 1
	fallback.budget = int(fallback.optimal) + 4 if stage == 3 else 0
	return fallback

static func check_route(p: Dictionary, route: Array) -> String:
	var state := trace(p, route)
	if state.has("error"):
		return state.error
	if int(state.stop) < p.stops.size():
		return "Visit every checkpoint in order before submitting."
	if int(state.cell) != int(p.finish):
		return "Your route must end at Finish."
	if int(p.key) >= 0 and not state.key:
		return "Collect the key before finishing."
	if int(p.get("budget", 0)) > 0 and route.size() - 1 > int(p.budget):
		return "The route exceeds %d moves. Undo or reset to find a shorter route." % int(p.budget)
	return ""

static func score(p: Dictionary, route: Array) -> int:
	if check_route(p, route) != "":
		return 0
	var optimal := solve(p).size() - 1
	return clampi(600 + roundi(400.0 * optimal / maxi(1, route.size() - 1)), 600, 1000)


static func record_result(draft: Dictionary) -> Dictionary:
	if str(draft.get("person_id", People.current_id)) != People.current_id:
		return {}
	var p: Dictionary = draft.puzzle
	var route: Array = draft.route
	var error := check_route(p, route)
	if error != "" or draft.get("practice", false):
		return {}
	var spec := Tasks.get_spec(ID)
	var run_id := str(draft.run_id)
	var runs := Store.read_all("task_runs")
	var exists := runs.any(func(run): return str(run.get("id", "")) == run_id)
	var points := 10
	var earned_score := score(p, route)
	var seconds := maxf(0.1, float(draft.get("elapsed", 0)))
	var stamp := Store.now()
	var stage := int(p.stage)
	var summary := {"task_id": ID, "mode": "training", "slot": "free_play", "trials": 1,
		"answered": 1, "accuracy": 1.0, "success_rate": 1.0, "play_score": earned_score,
		"active_s": seconds, "aborted": false, "reach": spec.composite({"stage": stage}),
		"start_difficulty": {"stage": stage}, "end_difficulty": {"stage": stage},
		"route_moves": route.size() - 1, "route_optimal": int(p.optimal),
		"route_invalid": int(draft.get("errors", 0)), "route_score": earned_score}
	var by_run := Reports.trials_by_run(Store.read_all("trials")) if ScoreHistory.needs_answers(runs, []) else {}
	var previous := -1
	for run in runs:
		if str(run.get("id", "")) != run_id and str(run.get("task_id", "")) == ID:
			previous = maxi(previous, ScoreHistory.run_score(spec, run, by_run))
	summary.personal_best = "%s · %d / 1,000" % ["First score" if previous < 0 else ("New personal best" if earned_score > previous else ("Personal best matched" if earned_score == previous else "Personal best")), maxi(previous, earned_score)]
	if not exists:
		var trial := {"task_run_id": run_id, "trial_index": 0, "round_index": 0, "mode": "training",
			"practice": false, "correct": true, "credit": 1.0, "success": true, "responded": true,
			"expected": "solved", "response": route, "error_type": "", "rt_ms": seconds * 1000,
			"difficulty": {"stage": stage}, "difficulty_index": summary.reach,
			"route_score": earned_score, "route_moves": summary.route_moves, "route_optimal": p.optimal,
			"route_invalid": summary.route_invalid, "ts": stamp}
		if not Store.read_all("trials").any(func(row): return str(row.get("task_run_id", "")) == run_id):
			Store.append("trials", trial)
		Store.append("task_runs", {"id": run_id, "session_id": run_id, "task_id": ID,
			"player_id": Profile.player.get("id", ""), "spec_version": spec.version,
			"mode": "training", "slot": "free_play", "started_at": draft.get("started_at", stamp),
			"ended_at": stamp, "active_s": seconds, "play_score": earned_score, "summary": summary,
			"kept": true, "kept_reach": summary.reach, "aborted": false,
			"start_difficulty": {"stage": stage}, "end_difficulty": {"stage": stage}})
	Profile.run_counts[ID] = Store.read_all("task_runs").filter(func(run): return str(run.get("task_id", "")) == ID).size()
	var awarded: Dictionary = Profile.progression.get("route_awards", {})
	var prior := int(draft.get("prior_level", Profile.level()))
	var unlocked := Profile.unlocked_game_ids()
	if not awarded.has(run_id):
		awarded[run_id] = true
		Profile.progression["route_awards"] = awarded
		Profile.add_points(points)
	Profile.store_difficulty(spec, {"stage": stage})
	Profile.touch_streak()
	Profile.refresh_streak()
	var awards: Array = draft.get("awards", [])
	for award in Achievements.evaluate(Profile, Tasks):
		if not awards.has(award):
			awards.append(award)
	draft.awards = awards
	var opened: Array = draft.get("new_unlocks", [])
	for id in Profile.unlocked_game_ids():
		if not unlocked.has(id) and not opened.has(id):
			opened.append(id)
	draft.new_unlocks = opened
	Profile.save_state()
	Profile.last_session_summary = {"session_id": run_id, "mode": "free_play",
		"trials": 1, "accuracy": 1.0, "points": points, "active_s": seconds,
		"prior_level": Profile.level() if draft.get("summary_seen", false) else prior, "started_at": draft.get("started_at", stamp), "ended_at": stamp,
		"run_summaries": [summary], "new_achievements": awards,
		"new_unlocks": opened,
		"celebrated": bool(draft.get("summary_seen", false))}
	return summary
