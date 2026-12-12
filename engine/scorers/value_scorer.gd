class_name ValueScorer
extends RefCounted
## response.type == "value", scoring == "numeric_tolerance".


static func score(stimulus: Dictionary, raw: Dictionary, spec: TaskSpec) -> Dictionary:
	var items: Array = raw.get("items", [])
	if items.is_empty():
		return {"correct": false, "credit": 0.0, "error_type": "omission", "responded": false}
	var tol := float(spec.data["response"].get("tolerance", 0.0)) if spec else 0.0
	var diff := absf(float(items[0]) - float(stimulus["expected"]))
	if diff <= tol + 1e-9:
		return {"correct": true, "credit": 1.0, "error_type": "", "responded": true}
	return {"correct": false, "credit": 0.0, "error_type": "wrong_choice", "responded": true}
