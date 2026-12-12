class_name VigilanceStreamGenerator
extends RefCounted
## generator.type == "vigilance_stream". A letter per trial; the target letter
## requires a tap (expected "go"), everything else must be ignored ("none").
## Lures are visually similar letters shown with lure_rate.


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var target := str(params.get("target", "X"))
	var lures: Array = params.get("lures", ["K", "Y"])
	var pool: Array = params.get("pool", ["A", "B", "C", "D", "E", "F", "G", "H", "J", "L", "M", "N", "P", "R", "S", "T", "U", "V", "W", "Z"])
	var is_target := rng.randf() < float(d["target_rate"])
	var letter := target
	if not is_target:
		if rng.randf() < float(d.get("lure_rate", 0.0)):
			letter = str(lures[rng.randi_range(0, lures.size() - 1)])
		else:
			letter = str(pool[rng.randi_range(0, pool.size() - 1)])
	if not ctx.has("count"):
		ctx["count"] = 0
	ctx["count"] = int(ctx["count"]) + 1
	return {
		"kind": "text", "text": letter, "font_size": 160, "prompt": "Tap only on  %s" % target,
		"expected": "go" if is_target else "none", "is_target": is_target,
		"options": ["go"], "item_count": 1,
		"exposure_ms": int(d.get("exposure_ms", 600)),
	}
