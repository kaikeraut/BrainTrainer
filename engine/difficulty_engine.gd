class_name DifficultyEngine
extends RefCounted
## Per-dimension staircase from design/04_difficulty_and_assessment.md section 3.
## Training only. Returns a change record ({} when nothing changed).

var spec: TaskSpec
var d: Dictionary
var consecutive_ok := 0
var consecutive_fail := 0
var undo: Array[String] = []
var pointer := 0
var trials_seen := 0

var scope := "trial"
var harder_after := 2
var easier_after := 1
var min_trials := 0
var round_harder := 0.85
var round_easier := 0.6

const SETTLE_ANSWERS := 3   # round 8 (15 Dec): after a change you can see, the next 3 answers can't change the level
var hold := 0               # answers left before the level can change again


func _init(p_spec: TaskSpec, start: Dictionary) -> void:
	spec = p_spec
	d = start.duplicate()
	var ad: Dictionary = spec.training()["adaptation"]
	scope = str(ad["scope"])
	harder_after = int(ad.get("harder_after", 2))
	easier_after = int(ad.get("easier_after", 1))
	min_trials = int(ad.get("min_trials_before_change", 0))
	round_harder = float(ad.get("round_harder_accuracy", 0.85))
	round_easier = float(ad.get("round_easier_accuracy", 0.6))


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


func on_round(accuracy: float) -> Dictionary:
	if scope != "round":
		return {}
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


func harder(reason: String) -> Dictionary:
	var ord := spec.order()
	var n := ord.size()
	for i in n:
		var k: String = str(ord[(pointer + i) % n])
		if not at_max(k):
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
	if (spec.dims()[k] as Dictionary).has("new_look"):
		hold = SETTLE_ANSWERS


static func eased(p_spec: TaskSpec, state: Dictionary, steps: int) -> Dictionary:
	## Start-of-run easing on the lead dimension (design/02 section 5).
	## Negative steps harden instead (challenge slot), clamped at max.
	var out := state.duplicate()
	var k := str(p_spec.order()[0])
	var dim: Dictionary = p_spec.dims()[k]
	var step := float(dim["step"])
	for i in absi(steps):
		var nxt := float(out[k]) - step if steps > 0 else float(out[k]) + step
		if steps > 0 and (nxt - float(dim["min"])) * signf(step) < 0.0:
			break
		if steps < 0 and (float(dim["max"]) - nxt) * signf(step) < 0.0:
			nxt = float(dim["max"])
		out[k] = p_spec.typed(k, nxt)
	return out
