class_name VisualMemoryMissing
extends RefCounted

const PICTURES := [2, 3, 4, 5, 6, 7]
const NEW_PICTURES := [1, 1, 2, 3, 4, 5]
const TILES := [4, 9, 12, 15, 18, 24]

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var stage := clampi(int(d.stage) - 1, 0, PICTURES.size() - 1)
	var deck := VisualMemoryShown._shuffle(range(24), rng)
	var shown := deck.slice(0, PICTURES[stage])
	var targets := deck.slice(shown.size(), shown.size() + NEW_PICTURES[stage])
	var pool := shown.duplicate()
	pool.append_array(targets)
	while pool.size() < TILES[stage]:
		pool.append(shown[rng.randi_range(0, shown.size() - 1)])
	pool = VisualMemoryShown._shuffle(pool, rng)
	return {"shown": shown, "tiles": pool, "accepted": targets, "expected": targets,
		"options": pool, "item_count": targets.size(), "exposure_ms": 0}
