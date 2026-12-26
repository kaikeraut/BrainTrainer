extends RefCounted
## Generated implications. Reverse implications never imply membership.
static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var names := ["amber", "blue", "green", "violet", "silver", "copper"]
	names = VisualMemoryShown._shuffle(names, rng)
	var links := int(d.stage)
	var rules := []
	for i in links:
		rules.append("Every %s token is also %s." % [names[i], names[i + 1]])
	var kind := rng.randi_range(0, 2)
	var answer := ""
	var explanation := ""
	if kind == 0:
		rules.append("This token is %s." % names[0])
		answer = "Must be true"
		explanation = "Follow every rule forward from %s to %s." % [names[0], names[links]]
	elif kind == 1:
		rules.append("No %s token is striped." % names[links])
		rules.append("This token is striped.")
		answer = "Must be false"
		explanation = "A striped token cannot be %s." % names[links]
	else:
		rules.append("Every %s token is also %s." % [names[links], names[links + 1]])
		rules.append("This token is %s." % names[links + 1])
		answer = "Cannot tell"
		explanation = "A rule works forward. Being %s does not establish that this token is %s." % [names[links + 1], names[links]]
	return {"kind": "word", "prompt": "\n".join(rules) + "\n\nClaim: This token is %s." % names[links],
		"label": "Judge the claim", "expected": answer,
		"options": ["Must be true", "Must be false", "Cannot tell"],
		"rule": explanation, "item_count": 1, "timeout_ms": 20000}
