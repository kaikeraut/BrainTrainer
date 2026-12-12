class_name StroopStreamGenerator
extends RefCounted
## generator.type == "stroop_stream". One color word in an ink color per trial.
## Grey ink = no-go (expected "none").


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var colors: Array = params.get("colors", ["red", "green", "blue", "yellow"])
	var nogo_ink := str(params.get("nogo_ink", "grey"))
	var word := str(colors[rng.randi_range(0, colors.size() - 1)])
	var is_nogo := rng.randf() < float(d["nogo_ratio"])
	var ink := nogo_ink
	var congruent := false
	if not is_nogo:
		if rng.randf() < float(d["incongruent_ratio"]):
			var others := colors.filter(func(c): return c != word)
			ink = str(others[rng.randi_range(0, others.size() - 1)])
		else:
			ink = word
			congruent = true
	return {
		"kind": "stroop", "word": word, "ink": ink, "congruent": congruent,
		"expected": "none" if is_nogo else ink, "is_target": not is_nogo,
		"options": colors, "item_count": 1,
		"exposure_ms": int(d["response_window_ms"]),
	}
