extends RefCounted
## generator.type == "number_sprint". Arithmetic ("17 + 26") with four numeric options
## (answer + three near misses), or, on params.comparison_rate of trials, a comparison
## "Larger?  47  or  52" whose options are the two numbers.
## d.operations: 1 = addition, 2 = + and -, 3 = + - x (x operands <= params.multiply_max).


static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var operand_max := maxi(2, int(d["operand_max"]))
	var ops := clampi(int(d["operations"]), 1, 3)
	var window := int(d["response_window_ms"])
	var font_size := int(params.get("font_size", 96))
	var multiply_max := int(params.get("multiply_max", 12))

	if rng.randf() < float(params.get("comparison_rate", 0.25)):
		var a := rng.randi_range(1, operand_max)
		var delta := rng.randi_range(1, maxi(2, operand_max / 5))
		var b := a + delta if rng.randf() < 0.5 else a - delta
		if b < 1 or b > operand_max:
			b = a - delta if b > operand_max else a + delta
		b = clampi(b, 1, operand_max)
		if b == a:
			b = a + 1 if a < operand_max else a - 1
		return {
			"kind": "text", "text": "Larger?  %d  or  %d" % [a, b], "font_size": int(font_size * 0.8),
			"prompt": "Tap the larger number", "status": "Compare",
			"expected": str(maxi(a, b)), "is_target": true, "item_count": 1,
			"options": [str(a), str(b)], "exposure_ms": window,
		}

	var op := rng.randi_range(0, ops - 1)
	var a := 0
	var b := 0
	var answer := 0
	var sym := "+"
	var wrong_op := 0
	match op:
		0:
			a = rng.randi_range(1, operand_max)
			b = rng.randi_range(1, operand_max)
			answer = a + b
			wrong_op = absi(a - b)
		1:
			a = rng.randi_range(1, operand_max)
			b = rng.randi_range(1, operand_max)
			if b > a:
				var t := a
				a = b
				b = t
			answer = a - b
			sym = "-"
			wrong_op = a + b
		_:
			var m := maxi(2, mini(operand_max, multiply_max))
			a = rng.randi_range(2, m)
			b = rng.randi_range(2, m)
			answer = a * b
			sym = "x"
			wrong_op = a + b
	var candidates: Array = [answer + 1, answer - 1, answer + 2, answer - 2, answer + 10, answer - 10, wrong_op]
	_shuffle(candidates, rng)
	var distractors: Array = []
	for c in candidates:
		if int(c) != answer and int(c) >= 0 and not distractors.has(int(c)):
			distractors.append(int(c))
		if distractors.size() == 3:
			break
	var extra := 3
	while distractors.size() < 3:
		if not distractors.has(answer + extra):
			distractors.append(answer + extra)
		extra += 1
	var options: Array = [str(answer)]
	for x in distractors:
		options.append(str(x))
	_shuffle(options, rng)
	return {
		"kind": "text", "text": "%d %s %d" % [a, sym, b], "font_size": font_size,
		"prompt": "Tap the answer", "status": "",
		"expected": str(answer), "is_target": true, "item_count": 1,
		"options": options, "exposure_ms": window,
	}
