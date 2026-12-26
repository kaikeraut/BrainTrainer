extends RefCounted
static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	return RoutePlanner.puzzle(int(d.stage), rng.randi()).merged({"expected": "solved", "item_count": 1})
