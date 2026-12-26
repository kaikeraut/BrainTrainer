extends RefCounted
## All legal states are represented by a peg index for each disk, smallest first.
static var distances := {}

static func moves(state: Array) -> Array:
	var tops := [-1, -1, -1]
	for disk in state.size():
		if tops[int(state[disk])] < 0:
			tops[int(state[disk])] = disk
	var out := []
	for src in 3:
		if tops[src] < 0:
			continue
		for dst in 3:
			if src == dst or (tops[dst] >= 0 and tops[src] > tops[dst]):
				continue
			var next := state.duplicate()
			next[tops[src]] = dst
			out.append({"state": next, "label": "%s to %s" % ["ABC"[src], "ABC"[dst]]})
	return out

static func key(state: Array) -> String:
	return JSON.stringify(state.map(func(peg): return int(peg)))

static func table(count: int) -> Dictionary:
	if distances.has(count):
		return distances[count]
	var goal := []
	goal.resize(count)
	goal.fill(2)
	var found := {key(goal): 0}
	var queue := [goal]
	var cursor := 0
	while cursor < queue.size():
		var state: Array = queue[cursor]
		cursor += 1
		for move in moves(state):
			var k := key(move.state)
			if not found.has(k):
				found[k] = int(found[key(state)]) + 1
				queue.append(move.state)
	distances[count] = found
	return found

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var count := int(d.stage) + 2
	var found := table(count)
	var states := found.keys().filter(func(k): return int(found[k]) >= 2)
	var state: Array = JSON.parse_string(states[rng.randi_range(0, states.size() - 1)])
	var length := int(found[key(state)])
	var options := []
	var accepted := []
	for move in moves(state):
		options.append(move.label)
		if int(found[key(move.state)]) == length - 1:
			accepted.append(move.label)
	var lines := ["Goal: put all disks on peg C.", "Stacks are listed top to bottom. Disk 1 is smallest."]
	for peg in 3:
		var stack := []
		for disk in count:
			if int(state[disk]) == peg:
				stack.append(str(disk + 1))
		lines.append("Peg %s: %s" % ["ABC"[peg], "empty" if stack.is_empty() else ", ".join(stack)])
	return {"kind": "word", "label": "Plan the first move", "prompt": "\n".join(lines),
		"expected": accepted[0], "accepted": accepted, "tower_state": state,
		"options": VisualMemoryShown._shuffle(options, rng),
		"rule": "A shortest solution needs %d moves. Start with %s." % [length, " or ".join(accepted)],
		"item_count": 1, "timeout_ms": 20000}
