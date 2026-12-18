class_name WordRecall
extends RefCounted
## v2 item 2 (17 Dec, "Remember it at the end"): a Start session opens with a few words to
## remember; after the session's games, before the scores, the player picks them out of
## three times as many (ui/word_recall_panel.gd shows both screens). All right: one more
## word next time, up to 7. Two or more wrong: one fewer, down to 3 (tasks/word_recall.json).
## The session plays it, not TaskRunner, but it is saved like a game: one trials row per
## pick, a task_runs row with its score (PlayScore) and its words in Profile.difficulty_state.
## Only a session that reaches its scores saves it: ending early, or leaving before the
## first answer, saves nothing.

const ID := "word_recall"
const SLOT := "recall"

## Everyday things a 10-year-old can picture, one word each. None of Pair Association's
## words (apple, dog, candle...), and no two that mean nearly the same (boat but no ship,
## mountain but no hill, shoe but no boot).
const WORDS := [
	"cat", "horse", "cow", "sheep", "goat", "pig", "duck", "frog", "tiger", "lion",
	"zebra", "monkey", "rabbit", "mouse", "snake", "turtle", "whale", "shark", "bee", "spider",
	"owl", "parrot", "camel", "penguin", "snail", "dinosaur",
	"carrot", "cheese", "bread", "butter", "honey", "lemon", "banana", "grape", "cherry", "mango",
	"tomato", "potato", "onion", "rice", "egg", "cake", "cookie", "pizza", "soup", "milk",
	"sugar", "pear", "melon", "peach", "pumpkin", "sandwich",
	"spoon", "fork", "plate", "cup", "bowl", "bottle", "clock", "chair", "bed", "door",
	"window", "key", "sofa", "towel", "soap", "brush", "comb", "broom", "bucket", "blanket",
	"oven", "shelf", "box", "envelope", "scissors", "pencil", "ruler", "book", "glue", "button",
	"carpet", "phone", "camera", "radio", "wallet", "magnet",
	"shoe", "sock", "glove", "scarf", "shirt", "belt", "hat", "ring", "umbrella", "mask",
	"train", "boat", "car", "bus", "plane", "bike", "truck", "tractor", "ticket",
	"cloud", "rain", "snow", "star", "moon", "sun", "tree", "flower", "leaf", "rock",
	"shell", "sand", "lake", "cave", "volcano", "rainbow", "beach", "ice", "grass", "nest",
	"mountain", "cactus",
	"kite", "ball", "drum", "doll", "puzzle", "balloon", "robot", "whistle", "piano", "flute",
	"bell", "coin", "map", "flag", "tent", "rope", "wheel", "gate", "fence", "roof", "bench",
]

var spec: TaskSpec
var count := 3             # words to remember this time
var targets: Array = []    # the words shown before the games
var choices: Array = []    # every word on the pick screen, the targets among them, shuffled
var seed := 0
var run_id := ""
var shown_at := ""         # when the words showed: the play's started_at
var study_ms := 0          # time on the words screen
var pick_ms := 0           # time on the pick screen
var result: Dictionary = {}   # after save(): the play's summary


static func begin() -> WordRecall:
	## This session's words (new ones each time), or null when the game is not loaded.
	var s := Tasks.get_spec(ID)
	if s == null:
		return null
	var w := WordRecall.new()
	w.spec = s
	w.count = count_now(s)
	w.seed = randi()
	var rng := RandomNumberGenerator.new()
	rng.seed = w.seed
	var row: Dictionary = Profile.difficulty_state.get(ID, {})
	var p := pick(w.count, per_word(s), rng, row.get("last_words", []))
	w.targets = p["targets"]
	w.choices = p["choices"]
	w.run_id = Store.uuid()
	w.shown_at = Store.now()
	return w


static func count_now(s: TaskSpec) -> int:
	## Words to remember this time: what the last play left, else the start (3).
	var dim: Dictionary = s.dims()["words"]
	var row: Dictionary = Profile.difficulty_state.get(ID, {})
	var n := int((row.get("state", {}) as Dictionary).get("words", dim["start"]))
	return clampi(n, int(dim["min"]), int(dim["max"]))


static func per_word(s: TaskSpec) -> int:
	## Words on the pick screen for each word to remember (3: 3 words, 9 to pick from).
	return maxi(2, int(s.generator_params().get("choices_per_word", 3)))


static func pick(n: int, per: int, rng: RandomNumberGenerator, avoid: Array = []) -> Dictionary:
	## n words to remember and the n x per words to pick them from, shuffled. The last
	## play's words are left out while enough others remain.
	var pool: Array = WORDS.filter(func(w): return not avoid.has(w))
	if pool.size() < n * per:
		pool = WORDS.duplicate()
	_shuffle(pool, rng)
	var shown := pool.slice(0, n * per)
	var t := shown.slice(0, n)
	_shuffle(shown, rng)
	return {"targets": t, "choices": shown}


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


static func next_count(s: TaskSpec, n: int, right: int) -> int:
	## All right: one more word next time (up to the max). Two or more wrong: one fewer
	## (down to the min). One wrong: the same.
	var dim: Dictionary = s.dims()["words"]
	var ad: Dictionary = s.training().get("adaptation", {})
	var misses := n - right
	if misses <= int(ad.get("harder_max_misses", 0)):
		return mini(n + 1, int(dim["max"]))
	if misses >= int(ad.get("easier_min_misses", 2)):
		return maxi(n - 1, int(dim["min"]))
	return n


func rows_for(picks: Array, pick_ms_of: Dictionary = {}) -> Array:
	## One trials row per word picked, in the order picked: right when it was shown.
	## Same fields as TaskRunner's rows, so scores and Reports read them alike.
	var d := {"words": count}
	var di := spec.composite(d)
	var out: Array = []
	for i in picks.size():
		var w := str(picks[i])
		var ok := targets.has(w)
		var rt := int(pick_ms_of.get(w, -1))
		out.append({
			"task_run_id": run_id, "trial_index": i, "round_index": 0, "practice": false,
			"mode": "training", "difficulty": d.duplicate(), "difficulty_index": di, "seed": seed,
			"expected": targets.duplicate(), "response": [w], "correct": ok, "credit": 1.0 if ok else 0.0,
			"success": ok, "signal": true, "responded": true, "rt_ms": rt, "latency_ms": rt,
			"error_type": "" if ok else "wrong_choice", "confidence": null,
			"stimulus_kind": ID, "congruent": null, "feedback_kind": "none", "ts": Store.now(),
			"options_n": per_word(spec),   # a random pick is right 1 time in 3 (PlayScore's luck)
		})
	return out


func save(session_id: String, rows: Array) -> Dictionary:
	## Stores the play: its rows, its run (score, words now and next time), and next
	## time's count and words to leave out. Returns the play's summary.
	var right := 0
	var rts: Array = []
	var picks: Array = []
	for r in rows:
		picks.append(str((r["response"] as Array)[0]))
		if bool(r["correct"]):
			right += 1
			if int(r["rt_ms"]) >= 0:
				rts.append(int(r["rt_ms"]))
	var n := rows.size()
	var nxt := next_count(spec, count, right)
	var start_d := {"words": count}
	var end_d := {"words": nxt}
	var score := PlayScore.of_rows(spec, rows)
	var s := {
		"task_id": ID, "mode": "training", "slot": SLOT, "trials": n,
		"accuracy": float(right) / n if n > 0 else 0.0,
		"success_rate": float(right) / n if n > 0 else 0.0,
		"rt_median_ms": AbilityIndex.median(rts),
		"errors": {"wrong_choice": n - right} if right < n else {},
		"calibration": -1.0, "start_difficulty": start_d, "end_difficulty": end_d,
		"reach": spec.composite(end_d), "aborted": false,
		"active_s": snappedf((study_ms + pick_ms) / 1000.0, 0.1), "answered": n,
		"play_score": score,
		"words": targets.duplicate(), "choices": choices.duplicate(), "picked": picks,
		"right": right, "next_words": nxt,
	}
	for r in rows:
		Store.append("trials", r)
	Store.append("task_runs", {
		"id": run_id, "session_id": session_id, "player_id": Profile.player.get("id", ""),
		"task_id": ID, "spec_version": spec.version, "mode": "training", "slot": SLOT,
		"presentation_id": str(spec.default_presentation().get("id", "word_list")),
		"started_at": shown_at, "ended_at": Store.now(),
		"start_difficulty": start_d, "end_difficulty": end_d, "rng_seed": seed,
		"summary": s, "aborted": false, "active_s": s["active_s"],
		"kept": true, "kept_reach": spec.composite(end_d), "play_score": score,
	})
	Profile.store_difficulty(spec, end_d)
	(Profile.difficulty_state[ID] as Dictionary)["last_words"] = choices.duplicate()   # left out next time
	Profile.bump_run(ID)   # saves the profile
	result = s
	return s
