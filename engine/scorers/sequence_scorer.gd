class_name SequenceScorer
extends RefCounted
## response.type == "sequence", scoring == "exact_order", partial credit = correct prefix / n.


static func score(stimulus: Dictionary, raw: Dictionary, _spec: TaskSpec) -> Dictionary:
	var expected: Array = stimulus["expected"]
	var response: Array = raw.get("items", [])
	var timed_out: bool = raw.get("timed_out", false)
	var n := expected.size()
	if response.is_empty():
		return {"correct": false, "credit": 0.0, "error_type": "omission", "responded": false}
	var prefix := 0
	for i in mini(n, response.size()):
		if int(response[i]) == int(expected[i]):
			prefix += 1
		else:
			break
	var correct := prefix == n and response.size() == n
	var credit := float(prefix) / float(n)
	var et := ""
	if not correct:
		var intrusion := false
		for r in response:
			if not expected.has(int(r)):
				intrusion = true
		if response.size() < n and timed_out:
			et = "timeout_partial"
		elif intrusion:
			et = "intrusion"
		else:
			et = "order"
	return {"correct": correct, "credit": credit, "error_type": et, "responded": true}
