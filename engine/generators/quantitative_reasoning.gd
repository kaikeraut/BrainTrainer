extends RefCounted

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var a := rng.randi_range(2, 9)
	var b := rng.randi_range(2, 9)
	var c := rng.randi_range(2, 6)
	var key := 0
	var prompt := ""
	var rule := ""
	match int(d.stage):
		1:
			key = a * b
			prompt = "%d boxes each hold %d pencils. How many pencils altogether?" % [a, b]
			rule = "%d boxes × %d pencils = %d pencils." % [a, b, key]
		2:
			key = b * c
			prompt = "%d identical tickets cost %d coins. How many coins do %d tickets cost?" % [a, a * b, c]
			rule = "One ticket costs %d ÷ %d = %d coins. Then %d × %d = %d." % [a*b, a, b, c, b, key]
		3:
			key = b * c
			prompt = "A machine makes %d parts in %d minutes at a constant rate. How many parts in %d minutes?" % [a*b, a, c]
			rule = "The rate is %d ÷ %d = %d parts per minute. Multiply by %d to get %d." % [a*b, a, b, c, key]
		4:
			key = b * c
			prompt = "Red and blue beads are in the ratio %d:%d. There are %d red beads. How many blue beads?" % [a, b, a*c]
			rule = "One ratio unit is %d ÷ %d = %d. Blue beads: %d × %d = %d." % [a*c, a, c, b, c, key]
		5:
			var base := a * 100
			var percent := b * 5
			key = base - a * percent
			prompt = "An item costs %d coins. Its price is reduced by %d%%. What is the new price?" % [base, percent]
			rule = "The reduction is %d × %d ÷ 100 = %d coins. Subtract it from %d to get %d." % [base, percent, a*percent, base, key]
	var options := [key]
	for offset in [1, -1, b, -b, a, c]:
		var candidate := key + int(offset)
		if candidate >= 0 and not options.has(candidate):
			options.append(candidate)
		if options.size() == 4:
			break
	return {"kind": "word", "prompt": prompt, "label": "Solve the problem", "expected": key,
		"options": VisualMemoryShown._shuffle(options, rng), "rule": rule,
		"item_count": 1, "timeout_ms": 20000}
