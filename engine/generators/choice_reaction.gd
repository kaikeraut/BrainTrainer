extends RefCounted
## generator.type == "choice_reaction". One coloured blob after a blank
## foreperiod of random length (stimulus.pre_delay_ms, honoured by choice_card).
## d.alternatives truncates the colour list; the answer is the blob colour.


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var colors: Array = params.get("colors", ["red", "green", "blue", "yellow"])
	var k := clampi(int(d["alternatives"]), 1, colors.size())
	var options: Array = colors.slice(0, k)
	var color := str(options[rng.randi_range(0, k - 1)])
	var fp_min := int(params.get("foreperiod_min_ms", 200))
	var fp_max := maxi(fp_min, int(d["foreperiod_max_ms"]))
	var foreperiod := rng.randi_range(fp_min, fp_max)
	var x_frac := 0.5
	if bool(params.get("random_position", true)):
		x_frac = rng.randf_range(0.15, 0.85)
	return {
		"kind": "blob", "color": color, "x_frac": x_frac, "pre_delay_ms": foreperiod,
		"prompt": "Tap the colour",
		"expected": color, "is_target": true,
		"options": options, "item_count": 1,
		"exposure_ms": int(d["response_window_ms"]),
	}
