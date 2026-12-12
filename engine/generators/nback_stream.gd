class_name NbackStreamGenerator
extends RefCounted
## generator.type == "nback_stream". Uses ctx.history (positions and colors of
## earlier trials in this run). expected = subset of ["position_match", "color_match"].


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var n := int(d["n"])
	var positions := int(params.get("positions", 9))
	var colors := int(params.get("colors", 6))
	var target_rate := float(params.get("target_rate", 0.3))
	var lure_rate := float(params.get("lure_rate", 0.1))
	var streams := int(d.get("modalities_count", 2))
	if not ctx.has("history"):
		ctx["history"] = []
	var hist: Array = ctx["history"]
	var back: Dictionary = hist[hist.size() - n] if hist.size() >= n else {}
	var lure: Dictionary = hist[hist.size() - n - 1] if hist.size() >= n + 1 else {}
	var pos := rng.randi_range(0, positions - 1)
	var col := rng.randi_range(0, colors - 1)
	var expected: Array = []
	if not back.is_empty():
		if rng.randf() < target_rate:
			pos = int(back["position"])
		elif not lure.is_empty() and rng.randf() < lure_rate:
			pos = int(lure["position"])
			if pos == int(back["position"]):
				pos = (pos + 1) % positions
		elif pos == int(back["position"]):
			pos = (pos + 1 + rng.randi_range(0, positions - 2)) % positions
		if pos == int(back["position"]):
			expected.append("position_match")
		if streams >= 2:
			if rng.randf() < target_rate:
				col = int(back["color_index"])
			elif col == int(back["color_index"]):
				col = (col + 1 + rng.randi_range(0, colors - 2)) % colors
			if col == int(back["color_index"]):
				expected.append("color_match")
	var stim := {
		"kind": "nback", "position": pos, "color_index": col if streams >= 2 else 0,
		"expected": expected, "is_target": not expected.is_empty(),
		"options": ["position_match", "color_match"] if streams >= 2 else ["position_match"],
		"item_count": 1, "exposure_ms": 500, "status": "%d-back" % n,
	}
	hist.append({"position": pos, "color_index": stim["color_index"]})
	return stim
