class_name FlipMatch
extends RefCounted

const PAIRS := [3, 6, 8, 10]

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var n: int = PAIRS[int(d.stage) - 1]
	return {"deck": NamesFaces.shuffled(range(n) + range(n), rng), "item_count": n,
		"expected": "complete", "options": ["complete", "incomplete"], "exposure_ms": 0}

static func efficiency(rows: Array) -> float:
	var pairs := 0
	var turns := 0
	for row in rows:
		if not row.get("practice", false):
			pairs += int(row.pairs)
			turns += int(row.turns)
	return float(pairs) / turns if turns else 0.0
