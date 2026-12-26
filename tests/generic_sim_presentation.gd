class_name GenericSimPresentation
extends PresentationBase
## Oracle simulator for any response type. Answers from stimulus.expected with
## probability p_correct, otherwise a plausible error. Headless, no rendering.

var p_correct := 0.85
var rt_us := 450000
var rng := RandomNumberGenerator.new()
var _stim: Dictionary = {}
var _onset := 0
var response_type := "choice"


func _init() -> void:
	rng.seed = 4242


func setup(spec: TaskSpec, params: Dictionary) -> void:
	super.setup(spec, params)
	response_type = str(spec.data["response"]["type"])


func show_instructions(_t: String, _f: bool) -> void:
	pass


var completion: Dictionary = {}   # what the end page was given (18 Dec: its note)


func show_completion(s: Dictionary) -> void:
	completion = s


func ask_confidence() -> int:
	return 2


func present(stimulus: Dictionary, _d: Dictionary) -> int:
	_stim = stimulus
	_onset = Time.get_ticks_usec()
	return _onset


func open_input(window: Dictionary) -> Dictionary:
	var items: Array = []
	var ok := rng.randf() < p_correct
	var expected = _stim.get("expected")
	var options: Array = window.get("options", [])
	match response_type:
		"sequence":
			items = (expected as Array).duplicate()
			if not ok and items.size() >= 2:
				var tmp = items[0]
				items[0] = items[1]
				items[1] = tmp
				if items[0] == items[1]:
					items[0] = int(items[0]) + 1
		"set":
			items = (expected as Array).duplicate()
			if not ok:
				if items.is_empty():
					items = [options[0]] if not options.is_empty() else [0]
				else:
					items.pop_back()
		"choice", "go_nogo":
			if expected is Array:
				items = expected.duplicate() if ok else options.filter(func(o): return not expected.has(o)).slice(0, 1)
			else:
				var e := str(expected)
				if ok:
					items = [] if e == "none" else [e]
				elif e == "none":
					items = [str(options[0])] if not options.is_empty() else ["go"]
				else:
					var others := options.filter(func(o): return str(o) != e and not _stim.get("accepted", []).has(o))
					items = [str(others[rng.randi_range(0, others.size() - 1)])] if not others.is_empty() else []
		"value":
			items = [expected] if ok else [float(expected) + 1.0]
	var first := _onset + rt_us if not items.is_empty() else 0
	return {"items": items, "timed_out": items.is_empty(), "first_input_us": first, "opened_us": _onset, "complete_us": _onset + rt_us}


signal round_break_shown(info: Dictionary)
signal _never
var wait_on_round_break := false   # 18 Dec: the player doesn't tap Next round; only the game's time closes the page


func show_round_break(info: Dictionary) -> void:
	round_break_shown.emit(info)
	if wait_on_round_break:
		await _never


func show_part_done(_info: Dictionary) -> bool:
	return false


func show_replay_round(_info: Dictionary) -> bool:
	return false


var looks: Array = []


func show_new_look(_stimulus: Dictionary, look: Dictionary) -> void:
	looks.append(look)   # round 8: no 1.5 s wait in a headless sim
