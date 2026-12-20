extends RefCounted

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary) -> Dictionary:
	var stage := int(d.stage)
	var a := rng.randi_range(1, 6 if stage == 9 else 9)
	var step := rng.randi_range(2, 9)
	var factor := rng.randi_range(2, 4)
	var power := rng.randi_range(2, 3)
	var series := [a]
	var rule := ""
	match stage:
		1, 2:
			for i in range(1, 5):
				series.append(a + i * step)
			if stage == 2:
				series.reverse()
			rule = ("Add %d each time." if stage == 1 else "Subtract %d each time.") % step
		3, 4:
			for i in 4:
				series.append(series.back() * factor)
			if stage == 4:
				series.reverse()
			rule = ("Multiply by %d." if stage == 3 else "Divide by %d.") % factor
		5:
			for i in 5:
				series.append(series.back() + step + i)
			rule = "Add %d, then %d, then %d. Increase the step by one." % [step, step+1, step+2]
		6:
			for i in 3:
				series.append(series.back() + step)
				series.append(series.back() * factor)
			rule = "Alternate adding %d and multiplying by %d." % [step, factor]
		7:
			series.clear()
			for i in 5:
				series.append(int(pow(a+i, power)))
			rule = "Take the %s of %d through %d." % ["squares" if power == 2 else "cubes", a, a+4]
		8:
			series.append(a + step)
			for i in 5:
				series.append(series[-1] + series[-2])
			rule = "Add the previous two numbers."
		9:
			for i in 5:
				series.append(series.back() * factor + step)
			rule = "Multiply by %d, then add %d." % [factor, step]
	var hole := series.size() - 1
	if stage >= 4 and rng.randi_range(0, 1) == 1:
		hole = rng.randi_range(1, series.size() - 2)
	var key: int = series[hole]
	var options := [key]
	var gap := maxi(1, roundi(key * 0.08))
	var k := 1
	while options.size() < 4:
		for offset in VisualMemoryShown._shuffle([k,-k,k*gap,-k*gap,k*step,-k*step], rng):
			var candidate := key + int(offset)
			if candidate >= 0 and candidate <= 10000 and not series.has(candidate) and not options.has(candidate):
				options.append(candidate)
				if options.size() == 4:
					break
		k += 1
	series[hole] = "?"
	return {"kind":"pattern", "label":"Find the number", "prompt":"   ".join(series),
		"expected":key, "options":VisualMemoryShown._shuffle(options, rng), "rule":rule,
		"item_count":1, "timeout_ms":15000}
