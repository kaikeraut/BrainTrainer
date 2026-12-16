extends RefCounted
## generator.type == "symbol_coding". A legend maps key_size symbols to the
## digits 1..key_size; one probe symbol is shown and its digit is the answer.
## The mapping lives in ctx.mapping for the whole run, so the legend can be learned.
## Round 8 (15 Dec): when key_size changes the old pairs keep their places: a new
## symbol joins at the end, and going back takes the last one away.


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var pool: Array = params.get("symbols", ["⌂", "∆", "◊", "⊕", "⌘", "♪", "⊗", "≈", "∞", "∑"])
	var k := clampi(int(d["key_size"]), 1, pool.size())
	if not ctx.has("mapping"):
		var shuffled := pool.duplicate()
		for i in range(shuffled.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = shuffled[i]
			shuffled[i] = shuffled[j]
			shuffled[j] = tmp
		ctx["mapping"] = shuffled.slice(0, k)
		ctx["key_size"] = k
		ctx["probe_run"] = 0
		ctx["last_probe"] = -1
	elif int(ctx.get("key_size", -1)) != k:
		var kept: Array = (ctx["mapping"] as Array).slice(0, mini(k, (ctx["mapping"] as Array).size()))
		var unused := pool.filter(func(s): return not kept.has(s))
		while kept.size() < k and not unused.is_empty():
			kept.append(unused.pop_at(rng.randi_range(0, unused.size() - 1)))
		ctx["mapping"] = kept
		ctx["key_size"] = k
		if int(ctx.get("last_probe", -1)) >= k:
			ctx["probe_run"] = 0
			ctx["last_probe"] = -1
	var mapping: Array = ctx["mapping"]
	var max_run := int(params.get("max_same_probe_run", 2))
	var idx := rng.randi_range(0, k - 1)
	if k > 1 and idx == int(ctx.get("last_probe", -1)) and int(ctx.get("probe_run", 0)) >= max_run:
		idx = (idx + 1 + rng.randi_range(0, k - 2)) % k
	ctx["probe_run"] = int(ctx.get("probe_run", 0)) + 1 if idx == int(ctx.get("last_probe", -1)) else 1
	ctx["last_probe"] = idx
	var options: Array = []
	for i in k:
		options.append(str(i + 1))
	return {
		"kind": "symbol_code", "legend": mapping.duplicate(), "probe": str(mapping[idx]),
		"prompt": "Which digit goes with this symbol?",
		"expected": str(idx + 1), "is_target": true,
		"options": options, "item_count": 1,
		"exposure_ms": int(d["response_window_ms"]),
	}
