extends RefCounted
static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var actions := ["SUN", "MOON", "LEAF", "STAR"]
	var step := int(ctx.get("prospective_step", 0))
	var first := step == 0
	if first:
		ctx["action"] = actions[rng.randi_range(0, actions.size() - 1)]
		ctx["cue_after"] = int(d.stage) * 2
	if step == int(ctx.cue_after):
		ctx["prospective_step"] = 0
		return {"kind": "word", "label": "Perform the action", "prompt": "BLUE TOKEN",
			"expected": ctx.action, "options": actions, "prospective_cue": true,
			"rule": "The promised action was to choose " + str(ctx.action) + ".",
			"item_count": 1, "timeout_ms": 20000}
	var a := rng.randi_range(1, 9)
	var b := rng.randi_range(1, 9)
	var value := a + b
	var options := VisualMemoryShown._shuffle([value, value + 1, value - 1, value + 2], rng)
	ctx["prospective_step"] = step + 1
	var prefix := "Remember: when BLUE TOKEN appears, choose %s.\n\n" % ctx.action if first else ""
	return {"kind": "word", "label": "Answer while remembering", "prompt": prefix + "%d + %d = ?" % [a, b],
		"expected": value, "options": options, "prospective_cue": false,
		"rule": "%d + %d = %d." % [a, b, value], "item_count": 1, "timeout_ms": 20000}
