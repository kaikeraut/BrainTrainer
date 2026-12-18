class_name StroopStreamGenerator
extends RefCounted
## generator.type == "stroop_stream". One color word in an ink color per trial.
## Grey ink = no-go (expected "none").
## 18 Dec: grey words come on a schedule, not by chance, and are no longer a difficulty
## step: exactly one in each stretch of nogo_every words (24 = one per round), at a
## random place in it; nogo_every_assessment in the test (20 = 3 in its 60 words). A
## practice shorter than a stretch still shows one, so the rule is met before it counts.


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var colors: Array = params.get("colors", ["red", "green", "blue", "yellow"])
	var nogo_ink := str(params.get("nogo_ink", "grey"))
	var is_nogo := grey_turn(params, rng, ctx)
	var word := str(colors[rng.randi_range(0, colors.size() - 1)])
	var ink := nogo_ink
	var congruent := false
	if not is_nogo:
		if rng.randf() < float(d["incongruent_ratio"]):
			var others := colors.filter(func(c): return c != word)
			ink = str(others[rng.randi_range(0, others.size() - 1)])
		else:
			ink = word
			congruent = true
	return {
		"kind": "stroop", "word": word, "ink": ink, "congruent": congruent,
		"expected": "none" if is_nogo else ink, "is_target": not is_nogo,
		"options": colors, "item_count": 1,
		"exposure_ms": int(d["response_window_ms"]),
	}


static func grey_turn(params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> bool:
	## Whether this word is the grey one of its stretch. ctx.block comes from the runner
	## ({id, at, length, mode}: practice, a round, the test); a word shown again after
	## Back keeps its place, so a dropped grey word comes back. Without a block (a direct
	## call) the words are counted here.
	var block: Dictionary = ctx.get("block", {})
	var test := str(block.get("mode", "training")) == "assessment"
	var every := maxi(1, int(params.get("nogo_every_assessment" if test else "nogo_every", 24)))
	var key: Variant = block.get("id", "")
	if not ctx.has("grey_at") or ctx.get("grey_block") != key:
		ctx["grey_block"] = key
		ctx["grey_at"] = {}
		ctx["grey_n"] = 0
	var at := int(block["at"]) if block.has("at") else int(ctx["grey_n"])
	ctx["grey_n"] = at + 1
	var stretch := at / every
	var places: Dictionary = ctx["grey_at"]
	if not places.has(stretch):
		var length := int(block.get("length", 0))
		var span := every if length <= 0 else clampi(length - stretch * every, 1, every)
		places[stretch] = stretch * every + rng.randi_range(0, span - 1)
	return at == int(places[stretch])
