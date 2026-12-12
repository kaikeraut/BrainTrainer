extends RefCounted
## generator.type == "matrix_completion". A 3 x 3 matrix of small figures, each
## described by four attributes (shape, count, fill, colour). `rule_count` of the
## attributes vary across the matrix, each under one rule (constant per row,
## constant per column, or a cyclic/latin shift); the rest are constant.
## The bottom-right cell is missing; four candidates are offered and expected is
## the letter of the correct one. Distractors share `distractor_similarity`
## attributes with the answer. Deterministic from (d, rng).

const ATTRS := ["shape", "count", "fill", "color"]
const DOMAIN := {
	"shape": ["circle", "square", "triangle"],
	"count": [1, 2, 3],
	"fill": ["filled", "outline"],
	"color": [0, 1, 2],
}
const RULES := ["row", "col", "diag"]
const LETTERS := ["A", "B", "C", "D"]


static func _shuffled(a: Array, rng: RandomNumberGenerator) -> Array:
	var out := a.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = out[i]
		out[i] = out[j]
		out[j] = tmp
	return out


static func _same(a: Dictionary, b: Dictionary) -> bool:
	for k in ATTRS:
		if a[k] != b[k]:
			return false
	return true


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var rule_count := clampi(int(d["rule_count"]), 1, ATTRS.size())
	var similarity := clampi(int(d["distractor_similarity"]), 0, ATTRS.size() - 1)
	var n_cand := clampi(int(params.get("candidates", 4)), 2, LETTERS.size())

	# Which attributes vary, and under which rule.
	var varying: Array = _shuffled(ATTRS, rng).slice(0, rule_count)
	var plan := {}   # attr -> {rule, perm}
	for a in ATTRS:
		var dom: Array = DOMAIN[a]
		if varying.has(a):
			plan[a] = {"rule": RULES[rng.randi_range(0, RULES.size() - 1)], "perm": _shuffled(dom, rng)}
		else:
			plan[a] = {"rule": "const", "value": dom[rng.randi_range(0, dom.size() - 1)]}

	# Build the 9 cells (index r * 3 + c).
	var cells: Array = []
	for r in 3:
		for c in 3:
			var cell := {}
			for a in ATTRS:
				var p: Dictionary = plan[a]
				match str(p["rule"]):
					"const":
						cell[a] = p["value"]
					"row":
						cell[a] = p["perm"][r % p["perm"].size()]
					"col":
						cell[a] = p["perm"][c % p["perm"].size()]
					"diag":
						cell[a] = p["perm"][(r + c) % p["perm"].size()]
			cells.append(cell)
	var answer: Dictionary = cells[8]

	# Distractors: change (ATTRS.size() - similarity) attributes of the answer.
	var n_change := ATTRS.size() - similarity
	var candidates: Array = [answer]
	var guard := 0
	while candidates.size() < n_cand and guard < 200:
		guard += 1
		var which: Array = _shuffled(ATTRS, rng).slice(0, n_change)
		var dis := answer.duplicate()
		for a in which:
			var alts: Array = DOMAIN[a].filter(func(v): return v != answer[a])
			dis[a] = alts[rng.randi_range(0, alts.size() - 1)]
		var dup := false
		for cnd in candidates:
			if _same(cnd, dis):
				dup = true
				break
		if not dup:
			candidates.append(dis)
	# Fallback if the attribute space ran dry (cannot happen with 4 attributes and 4 candidates).
	while candidates.size() < n_cand:
		var dis := answer.duplicate()
		dis["count"] = ((int(answer["count"]) - 1 + candidates.size()) % 3) + 1
		dis["fill"] = "outline" if str(answer["fill"]) == "filled" else "filled"
		candidates.append(dis)

	var order: Array = _shuffled(range(n_cand), rng)
	var shown: Array = []
	var expected := LETTERS[0]
	for i in n_cand:
		var src: int = order[i]
		shown.append(candidates[src])
		if src == 0:
			expected = LETTERS[i]
	var shown_cells: Array = cells.slice(0, 8)
	shown_cells.append({})   # the blank "?" cell
	return {
		"kind": "matrix",
		"cells": shown_cells,
		"candidates": shown,
		"labels": LETTERS.slice(0, n_cand),
		"expected": expected,
		"is_target": true,
		"item_count": 1,
		"options": LETTERS.slice(0, n_cand),
		"exposure_ms": int(d["response_window_ms"]),
		"prompt": "Which piece completes the pattern?",
		"status": "%d rule%s" % [rule_count, "" if rule_count == 1 else "s"],
	}
