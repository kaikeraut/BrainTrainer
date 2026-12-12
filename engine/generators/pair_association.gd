extends RefCounted
## generator.type == "pair_association". Paired-associate learning: a list of
## symbol-word pairs is studied once, then every pair is probed in a separate
## trial (symbol shown, pick the word from `choices` options).
## ctx carries the current list across trials: {"pairs": [[sym, word], ...],
## "queue": [pair index, ...], "set_pair_count": int}. When the queue is empty a
## fresh list is built from d (pair_count, study_ms); the first probe of that
## list carries stim.study / stim.study_ms so the presentation runs the study
## phase. d is read only when a list is built.

const GLYPHS := ["⌂", "∆", "◊", "⊕", "⌘", "♪", "⊗", "≈", "∞", "∑", "¶", "§"]
const WORDS := [
	"apple", "bridge", "candle", "dog", "engine", "forest", "garden", "hammer", "island", "jacket",
	"kettle", "ladder", "mirror", "needle", "orange", "pillow", "queen", "river", "saddle", "table",
	"anchor", "basket", "castle", "desert", "feather", "guitar", "helmet", "lantern", "rocket", "violin",
]


static func _shuffled(a: Array, rng: RandomNumberGenerator) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var n_choices := maxi(2, int(params.get("choices", 4)))
	var glyphs: Array = params.get("symbols", GLYPHS)
	var words: Array = params.get("words", WORDS)
	var study: Array = []
	var study_ms := 0
	if not ctx.has("queue") or (ctx["queue"] as Array).is_empty():
		var pair_count := clampi(int(d["pair_count"]), 1, mini(glyphs.size(), words.size()))
		var syms: Array = _shuffled(glyphs, rng).slice(0, pair_count)
		var wds: Array = _shuffled(words, rng).slice(0, pair_count)
		var pairs: Array = []
		for i in pair_count:
			pairs.append([str(syms[i]), str(wds[i])])
		ctx["pairs"] = pairs
		ctx["queue"] = _shuffled(range(pair_count), rng)
		ctx["set_pair_count"] = pair_count
		ctx["set_study_ms"] = int(d["study_ms"])
		study = pairs
		study_ms = int(d["study_ms"])
	var pairs: Array = ctx["pairs"]
	var queue: Array = ctx["queue"]
	var idx: int = queue.pop_front()
	var symbol := str(pairs[idx][0])
	var word := str(pairs[idx][1])

	# Options: the answer plus foils from the same list, topped up from the word list.
	var foils: Array = []
	for i in pairs.size():
		if i != idx:
			foils.append(str(pairs[i][1]))
	foils = _shuffled(foils, rng).slice(0, n_choices - 1)
	if foils.size() < n_choices - 1:
		var used := {}
		for p in pairs:
			used[str(p[1])] = true
		var extra: Array = _shuffled(words.filter(func(w): return not used.has(str(w))), rng)
		while foils.size() < n_choices - 1 and not extra.is_empty():
			foils.append(str(extra.pop_front()))
	var options: Array = _shuffled([word] + foils, rng)

	var stim := {
		"kind": "text",
		"text": symbol,
		"font_size": 150,
		"prompt": "Which word went with this symbol?",
		"expected": word,
		"is_target": true,
		"item_count": 1,
		"options": options,
		"exposure_ms": int(d["response_window_ms"]),
		"status": "%d of %d" % [int(ctx["set_pair_count"]) - queue.size(), int(ctx["set_pair_count"])],
	}
	if not study.is_empty():
		stim["study"] = study
		stim["study_ms"] = study_ms
	return stim
