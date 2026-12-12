class_name GoNogoScorer
extends RefCounted
## response.type == "go_nogo": same contract as ChoiceScorer with expected "go" or "none".


static func score(stimulus: Dictionary, raw: Dictionary, spec: TaskSpec) -> Dictionary:
	return ChoiceScorer.score(stimulus, raw, spec)
