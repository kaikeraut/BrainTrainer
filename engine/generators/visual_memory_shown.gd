class_name VisualMemoryShown
extends RefCounted

const PICTURES := [2, 3, 4, 5, 6, 7, 8, 9, 10]
const TILES := [4, 9, 9, 9, 16, 16, 16, 24, 24]

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var stage := clampi(int(d.stage) - 1, 0, PICTURES.size() - 1)
	var deck := _shuffle(range(24), rng)
	var shown := deck.slice(0, PICTURES[stage])
	var pool := _shuffle(deck.slice(0, TILES[stage]), rng)
	return {"shown": shown, "tiles": pool, "accepted": shown, "expected": shown,
		"options": pool, "item_count": shown.size(), "exposure_ms": 0}

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out
