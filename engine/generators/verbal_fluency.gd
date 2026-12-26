extends RefCounted
const GROUPS = preload("res://engine/generators/group_it.gd").WORDS
static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var step := int(ctx.get("fluency_step", 0))
	var fresh := step % 6 == 0
	if fresh:
		var categories := GROUPS.keys()
		ctx["fluency_category"] = categories[rng.randi_range(0, categories.size() - 1)]
		ctx["fluency_words"] = VisualMemoryShown._shuffle(GROUPS[ctx.fluency_category].split(" "), rng)
	var words: Array = ctx.fluency_words
	var first: String = words[step % 6]
	ctx["fluency_step"] = step + 1
	return {"kind": "word", "label": "Recall a category word", "prompt": str(ctx.fluency_category),
		"expected": first, "accepted": words, "options": words,
		"rule": "Practice vocabulary: " + ", ".join(words),
		"reset_words": fresh, "item_count": 1, "timeout_ms": [20000, 15000, 10000][int(d.stage) - 1]}
