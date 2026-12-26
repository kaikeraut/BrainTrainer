extends RefCounted
static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var count := int(d.stage) + 2
	var order := VisualMemoryShown._shuffle(["Amber", "Blue", "Green", "Silver", "Violet"].slice(0, count), rng)
	var clues := []
	for i in count - 1:
		var reverse := rng.randi_range(0, 1) == 1
		clues.append("%s is after %s." % [order[i + 1], order[i]] if reverse else "%s is before %s." % [order[i], order[i + 1]])
	clues = VisualMemoryShown._shuffle(clues, rng)
	var position := rng.randi_range(0, count - 1)
	return {"kind": "word", "label": "Solve the ordering",
		"prompt": "Items are arranged from left to right.\n" + "\n".join(clues) + "\n\nWhich item is at position %d from the left?" % (position + 1),
		"expected": order[position], "options": VisualMemoryShown._shuffle(order, rng),
		"rule": "The only order is " + " → ".join(order) + ".",
		"item_count": 1, "timeout_ms": 20000}
