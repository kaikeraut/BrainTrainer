class_name DifficultyEngine
extends RefCounted
## Per-dimension staircase from design/04_difficulty_and_assessment.md section 3.
## Training only. Returns a change record ({} when nothing changed).
## Round 9 (16 Dec): the steps made harder (undo) and the turn pointer are kept between
## plays (memory(), saved with the difficulty), so any setting made harder can come back
## down in a later play, not only the lead one.

var spec: TaskSpec
var d: Dictionary
var consecutive_ok := 0
var consecutive_fail := 0
var undo: Array[String] = []   # the settings made harder, last one on top
var strong_rounds := 0
var pointer := 0               # the place in the order where the next harder step looks first
var trials_seen := 0

var scope := "trial"
var harder_after := 2
var easier_after := 1
var min_trials := 0
var round_harder := 0.85
var round_easier := 0.6
var set_harder_max := 0   # scope "set" (v2 item 4): misses in a set that make the next one harder
var set_easier_min := 2   # and easier

const SETTLE_ANSWERS := 3   # round 8 (15 Dec): after a change you can see, the next 3 answers can't change the level
var hold := 0               # answers left before the level can change again


func _init(p_spec: TaskSpec, start: Dictionary, p_memory: Dictionary = {}) -> void:
	spec = p_spec
	strong_rounds = int(p_memory.get("strong_rounds", 0))
	d = start.duplicate()
	for k in p_memory.get("undo", []):
		if spec.dims().has(str(k)):
			undo.append(str(k))
	var n := spec.order().size()
	pointer = posmod(int(p_memory.get("pointer", 0)), n) if n > 0 else 0
	var ad: Dictionary = spec.training()["adaptation"]
	scope = str(ad["scope"])
	harder_after = int(ad.get("harder_after", 2))
	easier_after = int(ad.get("easier_after", 1))
	min_trials = int(ad.get("min_trials_before_change", 0))
	round_harder = float(ad.get("round_harder_accuracy", 0.85))
	round_easier = float(ad.get("round_easier_accuracy", 0.6))
	set_harder_max = int(ad.get("harder_max_misses", 0))
	set_easier_min = int(ad.get("easier_min_misses", 2))


func on_trial(success: bool) -> Dictionary:
	trials_seen += 1
	if hold > 0:
		# settling in after a new look (round 8): this answer counts toward no streak
		hold -= 1
		consecutive_ok = 0
		consecutive_fail = 0
		return {}
	if success:
		consecutive_ok += 1
		consecutive_fail = 0
	else:
		consecutive_fail += 1
		consecutive_ok = 0
	if scope != "trial" or trials_seen < min_trials:
		return {}
	if consecutive_ok >= harder_after:
		consecutive_ok = 0
		return harder("streak")
	if consecutive_fail >= easier_after:
		consecutive_fail = 0
		return easier("fail")
	return {}


func on_set(misses: int) -> Dictionary:
	## v2 item 4 (18 Dec), scope "set": after each set of questions (a Listening message).
	## None missed: the next set is one step harder; 2 or more missed: one step easier.
	if scope != "set":
		return {}
	if misses <= set_harder_max:
		return harder("set")
	if misses >= set_easier_min:
		return easier("set")
	return {}


func on_round(accuracy: float) -> Dictionary:
	if scope != "round":
		return {}
	if spec.id == "names_faces":
		strong_rounds = strong_rounds + 1 if accuracy >= round_harder else 0
		if strong_rounds == 1:
			return {}
		strong_rounds = 0
	if accuracy >= round_harder:
		return harder("round_accuracy")
	if accuracy < round_easier:   # round 8 (15 Dec): down under the threshold, not at it
		return easier("round_accuracy")
	return {}


func _step(k: String) -> float:
	return float(spec.dims()[k]["step"])


func at_max(k: String) -> bool:
	var dim: Dictionary = spec.dims()[k]
	return (float(dim["max"]) - float(d[k])) * signf(_step(k)) <= 1e-9


func at_min(k: String) -> bool:
	var dim: Dictionary = spec.dims()[k]
	return (float(d[k]) - float(dim["min"])) * signf(_step(k)) <= 1e-9


func _clamp(k: String, v: float) -> float:
	var dim: Dictionary = spec.dims()[k]
	var lo := minf(float(dim["min"]), float(dim["max"]))
	var hi := maxf(float(dim["min"]), float(dim["max"]))
	return clampf(v, lo, hi)


func harder(reason: String, quiet: bool = false) -> Dictionary:
	## quiet (the start of a play, round 9): a setting you can see waits for play.
	var ord := spec.order()
	var n := ord.size()
	for i in n:
		var k: String = str(ord[(pointer + i) % n])
		if not at_max(k) and not (quiet and _has_look(k)):
			pointer = (pointer + i + 1) % n
			var old = d[k]
			d[k] = spec.typed(k, _clamp(k, float(d[k]) + _step(k)))
			undo.append(k)
			_settle(k)
			return {"dimension": k, "old": old, "new": d[k], "reason": reason}
	return {}


func easier(reason: String) -> Dictionary:
	var k: String = undo.pop_back() if not undo.is_empty() else str(spec.order()[0])
	if at_min(k):
		return {}
	var old = d[k]
	d[k] = spec.typed(k, _clamp(k, float(d[k]) - _step(k)))
	_settle(k)
	return {"dimension": k, "old": old, "new": d[k], "reason": reason}


func _settle(k: String) -> void:
	## Round 8 (15 Dec): a setting with new_look changes what's on screen, so the
	## player gets the next SETTLE_ANSWERS answers to settle in (design/04 section 3).
	if _has_look(k):
		hold = SETTLE_ANSWERS


func _has_look(k: String) -> bool:
	return (spec.dims()[k] as Dictionary).has("new_look")


func memory() -> Dictionary:
	## Round 9 (16 Dec): what the next play needs to take steps back; saved with the difficulty.
	var saved := {"undo": undo.duplicate(), "pointer": pointer}
	if spec.id == "names_faces":
		saved["strong_rounds"] = strong_rounds
	return saved


func start_ease(steps: int) -> void:
	## Start-of-play easing (design/02 section 5). Each step takes back the last step made
	## harder, or eases the lead setting once none is left; a negative ease (challenge slot)
	## makes the next setting in turn harder. Round 9 (16 Dec): before, the ease moved only
	## the lead setting and a play forgot the steps of earlier plays, so the other settings
	## could only climb. A setting you can see (new_look: more colours, a bigger grid,
	## take-away sums) is left as it is here: it changes during play, where the new look
	## shows on its own first (design/04 section 3.1a).
	for i in absi(steps):
		if steps > 0:
			_ease_quiet()
		else:
			harder("start", true)
	hold = 0
	consecutive_ok = 0
	consecutive_fail = 0


func _ease_quiet() -> void:
	## Takes back the last step made harder on a setting you can't see, or eases the lead
	## setting once none is left (no game's lead setting has a new look).
	for j in range(undo.size() - 1, -1, -1):
		var k := undo[j]
		if not _has_look(k):
			undo.remove_at(j)
			if not at_min(k):
				d[k] = spec.typed(k, _clamp(k, float(d[k]) - _step(k)))
			return
	var lead := str(spec.order()[0])
	if not _has_look(lead) and not at_min(lead):
		d[lead] = spec.typed(lead, _clamp(lead, float(d[lead]) - _step(lead)))


static func rebuilt_memory(p_spec: TaskSpec, state: Dictionary) -> Dictionary:
	## Round 9 (16 Dec): a save from before kept no steps. Rebuild them from its settings:
	## one step for each step a setting stands above its start, laid down in the game's order.
	var ord := p_spec.order()
	var left := {}
	var total := 0
	for k in p_spec.dims():
		var dim: Dictionary = p_spec.dims()[k]
		var step := float(dim["step"])
		if step == 0.0 or not state.has(k) or not ord.has(k):
			continue
		var n := roundi((float(state[k]) - float(dim["start"])) / step)
		if n > 0:
			left[k] = n
			total += n
	var out: Array[String] = []
	var i := 0
	while total > 0:
		var k := str(ord[i % ord.size()])
		if int(left.get(k, 0)) > 0:
			out.append(k)
			left[k] = int(left[k]) - 1
			total -= 1
		i += 1
	return {"undo": out, "pointer": i % ord.size() if not ord.is_empty() else 0}
