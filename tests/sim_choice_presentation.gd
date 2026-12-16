class_name SimChoicePresentation
extends PresentationBase
## Headless player for choice / go-no-go tasks: answers the ink (expected) with
## p_correct, withholds on no-go with p_withhold, at a fixed reaction time.

var p_correct := 0.9
var p_withhold := 0.9
var rt_us := 500000
var rng := RandomNumberGenerator.new()
var _stim: Dictionary = {}
var _onset := 0


func _init() -> void:
	rng.seed = 777


func show_instructions(_t: String, _f: bool) -> void:
	pass


func present(stimulus: Dictionary, _d: Dictionary) -> int:
	_stim = stimulus
	_onset = Time.get_ticks_usec()
	return _onset


func open_input(window: Dictionary) -> Dictionary:
	var options: Array = window.get("options", [])
	var expected := str(_stim["expected"])
	var items: Array = []
	if expected == "none":
		if rng.randf() > p_withhold:
			items = [str(options[rng.randi_range(0, options.size() - 1)])]
	else:
		if rng.randf() < p_correct:
			items = [expected]
		else:
			var others := options.filter(func(o): return str(o) != expected)
			items = [str(others[rng.randi_range(0, others.size() - 1)])]
	var first := _onset + rt_us if not items.is_empty() else 0
	return {"items": items, "timed_out": items.is_empty(), "first_input_us": first, "opened_us": _onset, "complete_us": _onset + rt_us}


func show_completion(_s: Dictionary) -> void:
	pass


func ask_confidence() -> int:
	return 3


func show_part_done(_info: Dictionary) -> bool:
	return false


func show_replay_round(_info: Dictionary) -> bool:
	return false


var looks: Array = []


func show_new_look(_stimulus: Dictionary, look: Dictionary) -> void:
	looks.append(look)   # round 8: no 1.5 s wait in a headless sim
