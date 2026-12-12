class_name SetScorer
extends RefCounted
## response.type == "set" (keyset input). Correct when the set of pressed keys equals
## the expected set. Partial credit is Jaccard overlap.


static func score(stimulus: Dictionary, raw: Dictionary, _spec: TaskSpec) -> Dictionary:
	var expected: Array = stimulus.get("expected", [])
	var items: Array = raw.get("items", [])
	var exp := {}
	for e in expected:
		exp[str(e)] = true
	var got := {}
	for g in items:
		got[str(g)] = true
	var inter := 0
	for k in exp:
		if got.has(k):
			inter += 1
	var union := exp.size() + got.size() - inter
	var correct := union == inter
	var credit := 1.0 if union == 0 else float(inter) / float(union)
	var et := ""
	if not correct:
		if got.size() > inter:
			et = "commission"
		else:
			et = "omission"
	return {"correct": correct, "credit": credit, "error_type": et, "responded": not items.is_empty()}
