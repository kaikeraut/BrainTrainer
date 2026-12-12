extends RefCounted
## generator.type == "rule_switch". One shape (circle / square) in one colour (red / blue)
## under a rule cue: "SHAPE?" asks for the shape id, "COLOUR?" for the colour id.
## ctx.prev_rule remembers the last trial's rule; the rule flips with probability
## d.switch_rate and stim.switch marks such trials (for switch_cost_ms).
## stim.pre_cue_ms = d.cue_lead_ms: the renderer shows the cue alone for that long.


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var shapes: Array = params.get("shapes", ["circle", "square"])
	var colors: Array = params.get("colors", ["red", "blue"])
	var prev := str(ctx.get("prev_rule", ""))
	var rule := ""
	if prev == "":
		rule = "shape" if rng.randf() < 0.5 else "colour"
	elif rng.randf() < float(d["switch_rate"]):
		rule = "colour" if prev == "shape" else "shape"
	else:
		rule = prev
	var is_switch := prev != "" and rule != prev
	ctx["prev_rule"] = rule
	var shape := str(shapes[rng.randi_range(0, shapes.size() - 1)])
	var color := str(colors[rng.randi_range(0, colors.size() - 1)])
	var options: Array = []
	for s in shapes:
		options.append(str(s))
	for c in colors:
		options.append(str(c))
	return {
		"kind": "color_shape", "shape": shape, "color": color, "rule": rule,
		"cue": "SHAPE?" if rule == "shape" else "COLOUR?",
		"pre_cue_ms": int(d["cue_lead_ms"]),
		"switch": is_switch,
		"expected": shape if rule == "shape" else color,
		"is_target": true, "item_count": 1,
		"options": options,
		"exposure_ms": int(d["response_window_ms"]),
		"prompt": "Answer the question",
	}
