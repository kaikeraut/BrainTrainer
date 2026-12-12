class_name SequenceGridGenerator
extends RefCounted
## generator.type == "sequence_grid". Deterministic from (difficulty, seed).


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var grid := int(d["grid"])
	var span := int(d["span"])
	var cells := grid * grid
	var no_repeat: bool = params.get("no_immediate_repeat", true)
	var seq: Array[int] = []
	while seq.size() < span:
		var c := rng.randi_range(0, cells - 1)
		if no_repeat and not seq.is_empty() and seq[seq.size() - 1] == c:
			continue
		seq.append(c)
	return {
		"grid": grid,
		"sequence": seq,
		"expected": seq.duplicate(),
		"item_count": span,
		"exposure_ms": int(d["isi_ms"]),
	}
