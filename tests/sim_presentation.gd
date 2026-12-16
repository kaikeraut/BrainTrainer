class_name SimPresentation
extends PresentationBase
## Headless presentation driven by a simulated player with a fixed span capacity.
## Succeeds with p_hit when span <= capacity, else with p_miss; errors are order swaps.

var capacity := 5
var p_hit := 0.92
var p_miss := 0.12
var rt_us := 600000
var rng := RandomNumberGenerator.new()
var _expected: Array = []
var _onset := 0
var instructions_shown := 0
var completions := 0
var replay_more := 0    # replay pages answered "Another round" before "Done"
var replay_pages := 0


func _init() -> void:
	rng.seed = 12345


func show_instructions(_text: String, _first_time: bool) -> void:
	instructions_shown += 1


func ask_confidence() -> int:
	return 3 if _expected.size() <= capacity else 1


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	_expected = stimulus["sequence"].duplicate()
	_onset = Time.get_ticks_usec()
	return _onset


func open_input(_window: Dictionary) -> Dictionary:
	var p := p_hit if _expected.size() <= capacity else p_miss
	var items: Array = _expected.duplicate()
	if rng.randf() > p and items.size() >= 2:
		var i := rng.randi_range(0, items.size() - 2)
		var tmp = items[i]
		items[i] = items[i + 1]
		items[i + 1] = tmp
		if items[i] == items[i + 1]:
			items[i] = (int(items[i]) + 1) % 9
	return {"items": items, "timed_out": false, "first_input_us": _onset + rt_us, "opened_us": _onset + rt_us / 2, "complete_us": _onset + rt_us * items.size()}


func show_completion(_summary: Dictionary) -> void:
	completions += 1


func show_part_done(_info: Dictionary) -> bool:
	return false


func show_replay_round(_info: Dictionary) -> bool:
	replay_pages += 1
	if replay_more > 0:
		replay_more -= 1
		return true
	return false


var looks: Array = []


func show_new_look(_stimulus: Dictionary, look: Dictionary) -> void:
	looks.append(look)   # round 8: no 1.5 s wait in a headless sim
