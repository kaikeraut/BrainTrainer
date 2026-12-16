extends RefCounted
## generator.type == "flanker_search". A horizontal row of arrows; the centre
## arrow's direction is the answer. Flankers point the same way (congruent) or
## the opposite way (incongruent) with probability d.incongruent_ratio.
## d.flankers is the total number of flankers, split evenly left and right of the
## centre, so a row always has 3, 5 or 7 arrows (round 8: an odd count moves down).


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var directions: Array = params.get("directions", ["left", "right"])
	var direction := str(directions[rng.randi_range(0, directions.size() - 1)])
	var congruent := rng.randf() >= float(d["incongruent_ratio"])
	var flanker_dir := direction
	if not congruent:
		var others := directions.filter(func(x): return str(x) != direction)
		flanker_dir = str(others[rng.randi_range(0, others.size() - 1)]) if not others.is_empty() else direction
	var n := maxi(0, int(d["flankers"]))
	n -= n % 2
	var left_n := n / 2
	var right_n := n / 2
	return {
		"kind": "arrows", "direction": direction, "flanker_direction": flanker_dir,
		"left_flankers": left_n, "right_flankers": right_n, "congruent": congruent,
		"prompt": "Which way does the MIDDLE one point?",
		"expected": direction, "is_target": true,
		"options": directions.duplicate(), "item_count": 1,
		"exposure_ms": int(d["response_window_ms"]),
	}
