extends RefCounted
## generator.type == "dual_task". A letter (top) and a digit (bottom) appear at
## the same time. expected = subset of ["top", "bottom"]: "top" when the letter is
## a vowel, "bottom" when the digit is even. Vowel and even are drawn
## independently, each with probability d.target_rate. Deterministic from (d, rng).

const DEFAULT_VOWELS := ["A", "E", "I", "O", "U"]
const DEFAULT_CONSONANTS := ["B", "C", "D", "F", "G", "H", "J", "K", "L", "M", "N", "P", "R", "S", "T", "V", "W", "X", "Y", "Z"]
const EVENS := [2, 4, 6, 8]
const ODDS := [1, 3, 5, 7, 9]


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary = {}) -> Dictionary:
	var vowels: Array = params.get("vowels", DEFAULT_VOWELS)
	var consonants: Array = params.get("consonants", DEFAULT_CONSONANTS)
	var rate := float(d["target_rate"])
	var is_vowel := rng.randf() < rate
	var is_even := rng.randf() < rate
	var letter := str(vowels[rng.randi_range(0, vowels.size() - 1)]) if is_vowel else str(consonants[rng.randi_range(0, consonants.size() - 1)])
	var digit: int = EVENS[rng.randi_range(0, EVENS.size() - 1)] if is_even else ODDS[rng.randi_range(0, ODDS.size() - 1)]
	var expected: Array = []
	if is_vowel:
		expected.append("top")
	if is_even:
		expected.append("bottom")
	ctx["count"] = int(ctx.get("count", 0)) + 1
	return {
		"kind": "dual",
		"letter": letter,
		"digit": digit,
		"expected": expected,
		"is_target": not expected.is_empty(),
		"item_count": 1,
		"options": ["top", "bottom"],
		"exposure_ms": int(d.get("exposure_ms", 800)),
		"prompt": "LETTER if vowel   |   NUMBER if even",
	}
