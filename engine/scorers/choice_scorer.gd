class_name ChoiceScorer
extends RefCounted
## response.type == "choice" (and "go_nogo"). stimulus.expected is an option id,
## or "none" when the correct response is to withhold.


static func score(stimulus: Dictionary, raw: Dictionary, _spec: TaskSpec) -> Dictionary:
	var expected := str(stimulus["expected"])
	var items: Array = raw.get("items", [])
	var responded := not items.is_empty()
	if expected == "none":
		if responded:
			return {"correct": false, "credit": 0.0, "error_type": "commission", "responded": true}
		return {"correct": true, "credit": 1.0, "error_type": "", "responded": false}
	if not responded:
		return {"correct": false, "credit": 0.0, "error_type": "omission", "responded": false}
	if str(items[0]) == expected:
		return {"correct": true, "credit": 1.0, "error_type": "", "responded": true}
	return {"correct": false, "credit": 0.0, "error_type": "wrong_choice", "responded": true}
