class_name PairReview
extends RefCounted
## v2 item 3 (18 Dec, "Pair Review"): a symbol and a word make a pair. A play asks the
## pairs due today first (the symbol shows, the player picks its word from 4, no timer),
## then teaches today's new pairs, one card each; the first play only teaches. A pair is
## asked 1 day after it is learned, then 3 days later, then 7 days later: right all 3
## times and it is kept, and leaves the game. A miss shows the pair again and starts it
## over: tomorrow, then 3 and 7 days. A day missed leaves its pairs due, and the next play
## asks them all. All right: one more new pair next time, up to 5; two or more misses:
## one fewer, down to 2 (tasks/pair_review.json). One play a day.
## The session plays it (ui/pair_review_panel.gd shows it), not TaskRunner, and saves it
## like Word Recall: one trials row per answer, a task_runs row with its score (a play
## that only teaches has neither), and the pairs in Profile.difficulty_state. Only a play
## that reaches its end page is saved: ending early leaves the pairs due, to play again.

const ID := "pair_review"
const SLOT := "review"

## The pairs, taught in this order. New pairs go at the end only: a player's pairs are
## kept by their place in the list. Symbols: Greek and Cyrillic letters and signs the
## phone draws as text (no emoji), none of Pair Association's (⌂ ∆ ◊ ⊕ ⌘ ♪ ⊗ ≈ ∞ ∑ ¶ §)
## or the How to play cards' (ψ Ж ʘ λ ξ). Words: things a 10-year-old can picture, none
## of Pair Association's or Word Recall's, none of the cards'.
const PAIRS := [
	["Φ", "lighthouse"], ["Б", "octopus"], ["⋈", "compass"], ["Ω", "pineapple"],
	["Ч", "kangaroo"], ["∴", "trumpet"], ["Ξ", "windmill"], ["Я", "crown"],
	["¤", "squirrel"], ["Γ", "popcorn"], ["Ш", "parachute"], ["ℵ", "wizard"],
	["Θ", "barrel"], ["Д", "flamingo"], ["√", "waterfall"], ["β", "sponge"],
	["Ю", "dragon"], ["⊞", "coconut"], ["ϑ", "telescope"], ["И", "hedgehog"],
	["±", "pyramid"], ["δ", "harp"], ["Ц", "tornado"], ["✦", "suitcase"],
	["Π", "peacock"], ["Э", "mushroom"], ["∮", "skateboard"], ["σ", "ghost"],
	["Ы", "fountain"], ["◐", "necklace"], ["α", "crocodile"], ["Љ", "comet"],
	["⊥", "apron"], ["ζ", "pretzel"], ["Ћ", "statue"], ["※", "zipper"],
	["γ", "giraffe"], ["⌀", "hammock"], ["μ", "pirate"], ["∠", "acorn"],
	["ϖ", "rake"], ["Þ", "fox"], ["≬", "chimney"], ["÷", "battery"],
	["✿", "eagle"], ["∀", "broccoli"], ["℘", "scarecrow"], ["◧", "astronaut"],
	["⊸", "dice"], ["†", "crab"], ["⬡", "planet"], ["⊏", "padlock"],
	["ʕ", "garage"], ["❖", "vase"], ["⊻", "butterfly"], ["↯", "funnel"],
	["⋕", "seesaw"], ["≗", "bubble"], ["⇌", "chain"], ["⊹", "calendar"],
]

static var day_override := -1   # tests: the day it is

var spec: TaskSpec
var day := 0               # today's number (today())
var new_count := 2         # new pairs each day: today's
var first_day := false     # the first play: it only teaches
var due: Array = []        # the pairs asked today, the longest waiting first
var teach: Array = []      # the pairs taught today, in list order
var options: Dictionary = {}   # pair -> its words to pick from, shuffled
var seed := 0
var run_id := ""
var started_at := ""
var active_ms := 0         # time on its screens, set by the session
var result: Dictionary = {}   # after save(): the play's summary


static func symbol(i: int) -> String:
	return str(PAIRS[i][0])


static func word(i: int) -> String:
	return str(PAIRS[i][1])


static func today() -> int:
	## Today's number on the phone's clock: whole days since 1 Jan 1970.
	if day_override >= 0:
		return day_override
	return floori((Time.get_unix_time_from_system() + SkillView.bias() * 60.0) / 86400.0)


static func _row() -> Dictionary:
	return Profile.difficulty_state.get(ID, {})


static func pairs() -> Dictionary:
	## The player's pairs: their place in PAIRS (as text) -> {step, due, seen} while
	## learning (step: rights so far, due and seen: day numbers), {kept: day} once kept.
	return _row().get("pairs", {})


static func taught() -> int:
	## Pairs learned so far: the next one to teach.
	return int(_row().get("next", 0))


static func started() -> bool:
	return taught() > 0


static func done_today(d: int = -1) -> bool:
	return int(_row().get("last_day", -1)) == (today() if d < 0 else d)


static func due_on(d: int) -> Array:
	## The pairs to ask on day d: every pair still learning whose day has come, the
	## longest waiting first.
	var ps := pairs()
	var out: Array = []
	for k in ps:
		var p: Dictionary = ps[k]
		if not p.has("kept") and int(p.get("due", 0)) <= d:
			out.append(int(k))
	out.sort_custom(func(a, b):
		var da := int(ps[str(a)]["due"])
		var db := int(ps[str(b)]["due"])
		return da < db or (da == db and a < b))
	return out


static func counts() -> Dictionary:
	## {kept, learning, left}: pairs kept, still learning, not learned yet.
	var kept := 0
	var ps := pairs()
	for k in ps:
		if (ps[k] as Dictionary).has("kept"):
			kept += 1
	return {"kept": kept, "learning": ps.size() - kept, "left": PAIRS.size() - taught()}


static func next_due(d: int) -> int:
	## The first day after d with a pair due; -1 with none.
	var best := -1
	var ps := pairs()
	for k in ps:
		var p: Dictionary = ps[k]
		if not p.has("kept") and int(p["due"]) > d and (best < 0 or int(p["due"]) < best):
			best = int(p["due"])
	return best


static func playable(d: int = -1) -> bool:
	## Something to do today: not played yet, and pairs due or new pairs left.
	var dn := today() if d < 0 else d
	return not done_today(dn) and (not due_on(dn).is_empty() or taught() < PAIRS.size())


static func in_session() -> bool:
	## Auto's Start session plays it first (v2 item 3): open, not played today, and pairs
	## due, or not started yet (its first play only teaches; without it nothing comes due).
	if not Profile.is_unlocked(ID):
		return false
	var d := today()
	return not done_today(d) and (not due_on(d).is_empty() or not started())


static func today_line(d: int = -1) -> String:
	## Where the game stands today, for the Games list and the game page.
	var dn := today() if d < 0 else d
	if done_today(dn):
		return "Done for today · back tomorrow"
	var n := due_on(dn).size()
	if n > 0:
		return "%d %s due" % [n, "pair" if n == 1 else "pairs"]
	var c := counts()
	if int(c["left"]) > 0:
		var s := Tasks.get_spec(ID)
		var k := mini(count_now(s), int(c["left"])) if s else 2
		return "%d new %s to learn" % [k, "pair" if k == 1 else "pairs"]
	var nd := next_due(dn)
	if nd > 0:
		return "Next pairs " + in_days(nd - dn)
	return "All %d pairs kept" % PAIRS.size()


static func in_days(n: int) -> String:
	## "tomorrow", "in 3 days".
	return "tomorrow" if n == 1 else "in %d days" % n


static func count_now(s: TaskSpec) -> int:
	## New pairs to learn today: what the last play left, else the start (2).
	var dim: Dictionary = s.dims()["new_pairs"]
	var n := int((_row().get("state", {}) as Dictionary).get("new_pairs", dim["start"]))
	return clampi(n, int(dim["min"]), int(dim["max"]))


static func next_count(s: TaskSpec, n: int, asked: int, right: int) -> int:
	## All right: one more new pair next time (up to the max). Two or more wrong: one
	## fewer (down to the min). One wrong, or nothing asked: the same.
	if asked <= 0:
		return n
	var dim: Dictionary = s.dims()["new_pairs"]
	var ad: Dictionary = s.training().get("adaptation", {})
	var misses := asked - right
	if misses <= int(ad.get("harder_max_misses", 0)):
		return mini(n + 1, int(dim["max"]))
	if misses >= int(ad.get("easier_min_misses", 2)):
		return maxi(n - 1, int(dim["min"]))
	return n


static func option_count(s: TaskSpec) -> int:
	return clampi(int(s.generator_params().get("options", 4)), 2, 6)


static func gap_days(s: TaskSpec) -> Array:
	## Days to the next ask: after learning, after the first right, after the second.
	var g: Array = s.generator_params().get("gap_days", [])
	return g if not g.is_empty() else [1, 3, 7]


static func begin(d: int = -1) -> PairReview:
	## Today's play: the pairs due and the new ones to teach. Null when the game is not loaded.
	var s := Tasks.get_spec(ID)
	if s == null:
		return null
	var p := PairReview.new()
	p.spec = s
	p.day = today() if d < 0 else d
	p.new_count = count_now(s)
	p.seed = randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = p.seed
	p.due = due_on(p.day)
	p.first_day = not started()
	var first := taught()
	for i in range(first, mini(first + p.new_count, PAIRS.size())):
		p.teach.append(i)
	for i in p.due:
		p.options[i] = options_for(i, option_count(s), rng, p.teach)
	p.run_id = Store.uuid()
	p.started_at = Store.now()
	return p


static func options_for(i: int, n: int, rng: RandomNumberGenerator, avoid: Array = []) -> Array:
	## Pair i's word and n - 1 others, shuffled: words of the player's other pairs, topped
	## up from the end of the list (pairs a long way from being learned), never a pair
	## learned today.
	var others: Array = []
	for k in pairs():
		if int(k) != i:
			others.append(word(int(k)))
	others.sort()   # the same seed picks the same words, whatever order the save kept
	_shuffle(others, rng)
	var out: Array = [word(i)]
	for w in others:
		if out.size() >= n:
			break
		out.append(w)
	var j := PAIRS.size() - 1
	while out.size() < n and j >= 0:
		if j != i and not avoid.has(j) and not out.has(word(j)):
			out.append(word(j))
		j -= 1
	_shuffle(out, rng)
	return out


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


func rows_for(answers: Array) -> Array:
	## One trials row per pair asked ({pair, picked, rt_ms}), in the order asked. Same
	## fields as TaskRunner's rows, so scores and Reports read them alike; also the pair,
	## its step (0: the first ask after learning it, 1: 3 days on, 2: 7 days on) and the
	## days since it was last seen.
	var d := {"new_pairs": new_count}
	var di := spec.composite(d)
	var ps := pairs()
	var out: Array = []
	for k in answers.size():
		var a: Dictionary = answers[k]
		var i := int(a["pair"])
		var w := str(a["picked"])
		var ok := w == word(i)
		var rt := int(a.get("rt_ms", -1))
		var p: Dictionary = ps.get(str(i), {})
		out.append({
			"task_run_id": run_id, "trial_index": k, "round_index": 0, "practice": false,
			"mode": "training", "difficulty": d.duplicate(), "difficulty_index": di, "seed": seed,
			"expected": [word(i)], "response": [w], "correct": ok, "credit": 1.0 if ok else 0.0,
			"success": ok, "signal": true, "responded": true, "rt_ms": rt, "latency_ms": rt,
			"error_type": "" if ok else "wrong_choice", "confidence": null,
			"stimulus_kind": ID, "congruent": null,
			"feedback_kind": "correctness" if ok else "correct_answer", "ts": Store.now(),
			"options_n": (options.get(i, []) as Array).size(),   # a random pick is right 1 time in 4 (PlayScore's luck)
			"pair": i, "step": int(p.get("step", 0)), "days_since": day - int(p.get("seen", day)),
		})
	return out


func save(session_id: String, rows: Array) -> Dictionary:
	## Stores the play: each pair asked moves on (right: its next gap, or kept after the
	## third; wrong: tomorrow, from the start), today's new pairs are asked tomorrow, next
	## time's count, and that today is played. Its rows and run when it asked anything.
	## Returns the play's summary.
	var gaps := gap_days(spec)
	var ps: Dictionary = pairs().duplicate(true)
	var next_i := taught() + teach.size()
	var right := 0
	var rts: Array = []
	var asked: Array = []   # [{pair, right, step (rights so far, 3 = kept), in_days (-1 kept)}]
	var kept_now := 0
	for r in rows:
		var i := int(r["pair"])
		var ok := bool(r["correct"])
		var st := int((ps.get(str(i), {}) as Dictionary).get("step", 0)) + 1 if ok else 0
		if ok:
			right += 1
			if int(r["rt_ms"]) >= 0:
				rts.append(int(r["rt_ms"]))
		if st >= gaps.size():
			ps[str(i)] = {"kept": day}
			kept_now += 1
			asked.append({"pair": i, "right": true, "step": gaps.size(), "in_days": -1})
		else:
			ps[str(i)] = {"step": st, "due": day + int(gaps[st]), "seen": day}
			asked.append({"pair": i, "right": ok, "step": st, "in_days": int(gaps[st])})
	for i in teach:
		ps[str(i)] = {"step": 0, "due": day + int(gaps[0]), "seen": day}
	var n := rows.size()
	var nxt := next_count(spec, new_count, n, right)
	var start_d := {"new_pairs": new_count}
	var end_d := {"new_pairs": nxt}
	var score := PlayScore.of_rows(spec, rows) if n > 0 else -1
	var kept_all := 0
	for k in ps:
		if (ps[k] as Dictionary).has("kept"):
			kept_all += 1
	var s := {
		"task_id": ID, "mode": "training", "slot": SLOT, "trials": n,
		"accuracy": float(right) / n if n > 0 else 0.0,
		"success_rate": float(right) / n if n > 0 else 0.0,
		"rt_median_ms": AbilityIndex.median(rts),
		"errors": {"wrong_choice": n - right} if right < n else {},
		"calibration": -1.0, "start_difficulty": start_d, "end_difficulty": end_d,
		"reach": spec.composite(end_d), "aborted": false,
		"active_s": snappedf(active_ms / 1000.0, 0.1), "answered": n,
		"play_score": score,
		"asked": asked, "right": right, "kept_today": kept_now, "taught": teach.duplicate(),
		"next_new": nxt, "kept": kept_all, "learning": ps.size() - kept_all, "day": day,
	}
	if n > 0:
		for r in rows:
			Store.append("trials", r)
		Store.append("task_runs", {
			"id": run_id, "session_id": session_id, "player_id": Profile.player.get("id", ""),
			"task_id": ID, "spec_version": spec.version, "mode": "training", "slot": SLOT,
			"presentation_id": str(spec.default_presentation().get("id", "pair_cards")),
			"started_at": started_at, "ended_at": Store.now(),
			"start_difficulty": start_d, "end_difficulty": end_d, "rng_seed": seed,
			"summary": s, "aborted": false, "active_s": s["active_s"],
			"kept": true, "kept_reach": spec.composite(end_d), "play_score": score,
		})
	Profile.store_difficulty(spec, end_d)
	var row: Dictionary = Profile.difficulty_state[ID]
	row["pairs"] = ps
	row["next"] = next_i
	row["last_day"] = day
	Profile.bump_run(ID)   # saves the profile
	result = s
	return s
