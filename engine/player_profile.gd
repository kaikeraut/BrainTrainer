extends Node
## Autoload "Profile". Player id, difficulty state per task, run counts and the
## game-layer progression. Ability data is NOT here (design/05 rules).
## 13 Dec: this is the person playing (People.activate loads their folder). With
## nobody chosen it holds an empty player and writes nothing.

var player: Dictionary = {}
var question_decks: Dictionary = {}   # game -> stage -> remaining word question indices
var difficulty_state: Dictionary = {}   # task_id -> {state, reach, updated_at, undo, pointer} (undo and pointer: round 9, DifficultyEngine.memory)
var run_counts: Dictionary = {}         # task_id -> int
var progression: Dictionary = {}
var reward_history := Achievements.history([], {})
var _legacy_seconds := {}
var pending_session: Dictionary = {}    # handed from main menu to session scene
var last_session_summary: Dictionary = {}
var howto_seen_at: Dictionary = {}      # task_id -> when the how-to-play cards were first seen (round 8, 15 Dec)
var ability_cache: Dictionary = {}      # task_id -> latest task index (AbilityIndex.task_index)
var assessment_meta: Dictionary = {}    # task_id -> {ts, sessions_count, count}
var sessions_count := 0
const PARTS := 3
var assessment_series: Dictionary = {}  # task_id -> series in progress (13 Dec: 3 parts of about 1 min)
var task_bands: Dictionary = {}         # task_id -> age band its baseline belongs to (13 Dec: Number Sprint)

const REASSESS_SESSIONS := 10
const REASSESS_DAYS := 14


func _ready() -> void:
	load_state()


func load_state() -> void:
	_legacy_seconds.clear()
	reward_history = Achievements.history([], {})
	var s := Store.load_json("state")
	question_decks = s.get("question_decks", {})
	if s.is_empty():
		player = {"id": Store.uuid(), "created_at": Store.now(), "display_name": "", "settings": {}}
		difficulty_state = {}
		run_counts = {}
		progression = {"curve_version": Levels.CURVE_VERSION, "xp": 0, "level": 1, "level_xp": 0, "streak_days": 0, "last_session_day": "", "unlocks": [], "achievements": []}
		if Store.base_dir != "":
			save_state()
	else:
		player = s.get("player", {})
		difficulty_state = s.get("difficulty_state", {})
		run_counts = s.get("run_counts", {})
		progression = s.get("progression", {})
		howto_seen_at = s.get("howto_seen", {})
		ability_cache = s.get("ability_cache", {})
		assessment_meta = s.get("assessment_meta", {})
		sessions_count = int(s.get("sessions_count", 0))
		assessment_series = s.get("assessment_series", {})
		task_bands = s.get("task_bands", {})
		var repaired := refresh_streak()
		var migrated := Levels.migrate(progression, Tasks.games())
		if not Tasks.games().is_empty() and not Achievements.evaluate(self, Tasks, true).is_empty():
			repaired = true
		if migrated or repaired:
			save_state()


func save_state() -> void:
	Store.save_json("state", {
		"player": player, "difficulty_state": difficulty_state, "question_decks": question_decks,
		"run_counts": run_counts, "progression": progression,
		"howto_seen": howto_seen_at,
		"ability_cache": ability_cache, "assessment_meta": assessment_meta,
		"sessions_count": sessions_count, "assessment_series": assessment_series,
		"task_bands": task_bands,
	})


func reset_for_test() -> void:
	ability_cache = {}
	howto_seen_at = {}
	assessment_meta = {}
	sessions_count = 0
	assessment_series = {}
	task_bands = {}
	load_state()


func reload() -> void:
	## Another person (People.activate) or nobody: forget everything held in memory.
	pending_session = {}
	last_session_summary = {}
	reset_for_test()


func check_age_bands() -> void:
	## 13 Dec decision: a task whose age band changed (a birthday, an edited age) is
	## a different task, so its baseline starts again. 14 Dec: the same for a new
	## assessment edition (Mental Rotation's levels 7 and 8); its training
	## difficulty stays where it was, the limits being the same. Its old assessments stay
	## stored but no longer count (Tasks.rows_in_band), a series in progress is
	## dropped, and the training difficulty is kept where the new band allows.
	if Store.base_dir == "":
		return
	var changed := false
	for spec in Tasks.all():
		var band := Tasks.band_of(spec.id)
		if band == "":
			continue
		var before := str(task_bands.get(spec.id, Tasks.default_band(spec.id)))
		if before != band:
			assessment_meta.erase(spec.id)
			ability_cache.erase(spec.id)
			assessment_series.erase(spec.id)
			if difficulty_state.has(spec.id):
				var d := start_difficulty(spec, 0)
				difficulty_state[spec.id] = {"state": d, "reach": spec.composite(d), "updated_at": Store.now()}
		if before != band or not task_bands.has(spec.id):
			task_bands[spec.id] = band
			changed = true
	if _snap_saved_levels():
		changed = true
	if changed:
		save_state()


func _snap_saved_levels() -> bool:
	## Round 8 (15 Dec): Flanker's side arrows now come in pairs (step 2). A saved row of
	## 4 or 6 arrows moves down to 3 or 5; every other saved setting is already on a step.
	var changed := false
	for spec in Tasks.all():
		if not difficulty_state.has(spec.id):
			continue
		var st: Dictionary = difficulty_state[spec.id].get("state", {})
		var moved := false
		for k in spec.dims():
			if st.has(k):
				var v = spec.on_grid(k, spec.typed(k, st[k]))
				if not is_equal_approx(float(v), float(st[k])):   # round 9: the save keeps 15 digits, so 0.2 reads back as 0.2 while typed() gives 0.19999999999999998; not a move
					st[k] = v
					moved = true
		if moved:
			changed = true
			difficulty_state[spec.id]["state"] = st
			(difficulty_state[spec.id] as Dictionary).erase("undo")   # round 9: rebuilt from the moved settings
			(difficulty_state[spec.id] as Dictionary).erase("pointer")
			if st.size() == spec.dims().size():
				difficulty_state[spec.id]["reach"] = spec.composite(st)
	return changed


func record_assessment(task_id: String, idx: Dictionary) -> void:
	ability_cache[task_id] = idx
	var meta: Dictionary = assessment_meta.get(task_id, {"count": 0})
	meta["ts"] = Store.now()
	meta["sessions_count"] = sessions_count
	meta["count"] = int(meta.get("count", 0)) + 1
	assessment_meta[task_id] = meta
	save_state()


func bump_session() -> void:
	sessions_count += 1
	save_state()


func assessment_status(task_id: String) -> String:
	## "baseline" (never assessed), "due" (reassessment due), "ok"
	if not assessment_meta.has(task_id):
		return "baseline"
	var meta: Dictionary = assessment_meta[task_id]
	if int(meta.get("count", 0)) < 1:
		return "baseline"
	if sessions_count - int(meta.get("sessions_count", 0)) >= REASSESS_SESSIONS:
		return "due"
	var then := Time.get_unix_time_from_datetime_string(str(meta.get("ts", "")))
	if Time.get_unix_time_from_system() - then >= REASSESS_DAYS * 86400:
		return "due"
	return "ok"


func series(task_id: String) -> Dictionary:
	return assessment_series.get(task_id, {})


func start_series(task_id: String) -> Dictionary:
	## A baseline (no completed series yet) or a check-up: PARTS parts of about a
	## minute; the session runs one part at a time.
	var spec := Tasks.get_spec(task_id)
	var a: Dictionary = spec.data["assessment"]
	var ladder := str(a.get("type", "")) == "ladder"
	var s := {
		"id": Store.uuid(), "kind": "baseline" if assessment_status(task_id) == "baseline" else "checkup",
		"parts_done": 0, "run_ids": [], "climb": {}, "climbs": [], "started_at": Store.now(),
		"score_type": "ladder_level" if ladder else str(a.get("score", "accuracy")),
		"direction": "higher_better" if ladder else str(a.get("direction", "higher_better")),
		"provisional_raw": null,
	}
	assessment_series[task_id] = s
	save_state()
	return s


func end_series(task_id: String) -> void:
	assessment_series.erase(task_id)
	save_state()


func is_unlocked(task_id: String) -> bool:
	var spec := Tasks.get_spec(task_id)
	return spec != null and SessionPlanner.is_unlocked(spec, level(), progression.get("unlocks", []))


func task_state(task_id: String) -> String:
	## For screens: locked, in_progress (a series with parts done), baseline, due, ok.
	if not is_unlocked(task_id):
		return "locked"
	if int(series(task_id).get("parts_done", 0)) > 0:
		return "in_progress"
	return assessment_status(task_id)


func next_auto_part() -> String:
	## The one assessment part that opens the next training session (13 Dec, F and
	## G): a series in progress first (oldest), else the first open task without a
	## baseline, in unlock order. Due check-ups are offered on Home, not started here.
	var best := ""
	var best_ts := ""
	for tid in assessment_series:
		var s: Dictionary = assessment_series[tid]
		if int(s.get("parts_done", 0)) > 0 and is_unlocked(str(tid)):
			if best == "" or str(s.get("started_at", "")) < best_ts:
				best = str(tid)
				best_ts = str(s.get("started_at", ""))
	if best != "":
		return best
	# unlock level, then manifest order (spatial_span, stroop_gonogo, number_sprint first)
	var all := Tasks.all()
	var open: Array = []
	for i in all.size():
		if is_unlocked(all[i].id) and all[i].has_assessment():   # v2 item 4: not Listening
			open.append([SessionPlanner.unlock_level(all[i]), i, all[i].id])
	open.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for e in open:
		if assessment_status(str(e[2])) == "baseline":
			return str(e[2])
	return ""


func assessment_rows_with_partial() -> Array:
	## Stored rows plus one provisional row per series in progress, so the profile
	## shows an index from part 1 on (13 Dec decision).
	var rows := Tasks.rows_in_band(Store.read_all("assessments"))
	for tid in assessment_series:
		var s: Dictionary = assessment_series[tid]
		if s.get("provisional_raw") != null and int(s.get("parts_done", 0)) > 0:
			rows.append({"id": "partial-" + str(s["id"]), "task_id": str(tid), "raw_score": float(s["provisional_raw"]),
				"direction": str(s["direction"]), "ts": Store.now(), "provisional": true})
	return rows


func run_count(task_id: String) -> int:
	return int(run_counts.get(task_id, 0))


func bump_run(task_id: String) -> void:
	run_counts[task_id] = run_count(task_id) + 1
	save_state()


func howto_seen(task_id: String) -> bool:
	## Has this person seen the game's how-to-play cards (round 8, 15 Dec)?
	return howto_seen_at.has(task_id)


func mark_howto_seen(task_id: String) -> void:
	if not howto_seen_at.has(task_id):
		howto_seen_at[task_id] = Store.now()
		save_state()


func start_point(spec: TaskSpec, ease_steps: int) -> Dictionary:
	## Where a play starts: {state, memory}. The stored state eased by taking back its last
	## steps made harder (round 9, 16 Dec: DifficultyEngine.start_ease), with the memory the
	## play goes on from; the spec start on a first run. Kept inside the spec's limits: an
	## age band can move them (13 Dec).
	if not difficulty_state.has(spec.id):
		return {"state": spec.start_difficulty(), "memory": {}}
	var saved: Dictionary = difficulty_state[spec.id]
	var st: Dictionary = saved.get("state", {})
	var typed := {}
	for k in spec.dims():
		var dim: Dictionary = spec.dims()[k]
		var lo := minf(float(dim["min"]), float(dim["max"]))
		var hi := maxf(float(dim["min"]), float(dim["max"]))
		typed[k] = spec.on_grid(k, spec.typed(k, clampf(float(st.get(k, dim["start"])), lo, hi)))   # round 8: between two steps moves down
	var mem: Dictionary = {"undo": saved["undo"], "pointer": saved.get("pointer", 0), "strong_rounds": saved.get("strong_rounds", 0)} if saved.has("undo") \
		else DifficultyEngine.rebuilt_memory(spec, typed)   # a save from before round 9
	var e := DifficultyEngine.new(spec, typed, mem)
	# Preserve a group's stage across sessions until the player earns a change.
	if spec.id not in ["names_faces", "flip_match"] and spec.id not in TaskSpec.MINUTE_GAMES:
		e.start_ease(ease_steps)
	return {"state": e.d.duplicate(), "memory": e.memory()}


func start_difficulty(spec: TaskSpec, ease_steps: int) -> Dictionary:
	return start_point(spec, ease_steps)["state"]


func planner_state() -> Dictionary:
	var st := {"difficulty_state": difficulty_state, "run_counts": run_counts, "level": level(), "unlocks": progression.get("unlocks", [])}
	if is_unlocked("spaced_grid_recall") and SpacedGrids.due_count() > 0:
		st["due_games"] = ["spaced_grid_recall"]
	if games_mode() == "choose":   # round 8: the session plays only the picked games
		st["picks"] = game_picks()
		st["pace"] = paces()
	return st


# ---- round 8, 15 Dec (change 8): Home's "Which games?", kept per person ----

var _paces: Dictionary = {}
var _paces_key := ""


func games_mode() -> String:
	## "choose" while this person plays the games they picked, else "auto".
	return "choose" if str(player.get("games_mode", "auto")) == "choose" and not game_picks().is_empty() else "auto"


func game_picks() -> Array:
	## The picked games that are still open (the app sets the order they are played in).
	var out: Array = []
	for tid in player.get("game_picks", []):
		if is_unlocked(str(tid)) and not out.has(str(tid)):
			out.append(str(tid))
	return out


func set_games_mode(mode: String) -> void:
	player["games_mode"] = mode
	save_state()


func set_game_picks(ids: Array) -> void:
	## Done on Choose games: these games, and Choose games on Home.
	player["game_picks"] = ids.duplicate()
	player["games_mode"] = "choose"
	save_state()


func paces() -> Dictionary:
	## This person's real seconds per answer in each game they have played
	## (SessionPlanner.paces), worked out again only after a new finished run.
	var n := 0
	for v in run_counts.values():
		n += int(v)
	var key := "%s|%d" % [Store.base_dir, n]
	if key != _paces_key:
		_paces = SessionPlanner.paces(Store.read_all("task_runs"), Tasks.all())
		_paces_key = key
	return _paces


func level() -> int:
	return int(progression.get("level", 1))


func unlocked_tasks() -> Array:
	return SessionPlanner.unlocked(Tasks.all(), level(), progression.get("unlocks", []))


func unlocked_ids() -> Array:
	var out: Array = []
	for s in unlocked_tasks():
		out.append(s.id)
	return out


func unlocked_game_ids() -> Array:
	## The open games on the Games list: unlocked_ids() and the daily ones (v2 item 3: Pair
	## Review). unlocked_ids() stays the games with assessments.
	var out: Array = []
	for s in SessionPlanner.unlocked(Tasks.games(), level(), progression.get("unlocks", [])):
		out.append(s.id)
	return out


func store_difficulty(spec: TaskSpec, d: Dictionary, memory: Dictionary = {}) -> void:
	var row := {"state": d.duplicate(), "reach": spec.composite(d), "updated_at": Store.now()}
	if memory.has("undo"):   # round 9 (16 Dec): the steps made harder, so later plays can take them back
		row["undo"] = (memory["undo"] as Array).duplicate()
		row["pointer"] = int(memory.get("pointer", 0))
		if memory.has("strong_rounds"):
			row["strong_rounds"] = int(memory.strong_rounds)
	difficulty_state[spec.id] = row
	save_state()


func add_points(p: int) -> void:
	Levels.award(progression, p)
	save_state()


static func streak_for_days(days: Dictionary, today: String) -> Dictionary:
	var cursor := Time.get_unix_time_from_datetime_string(today)
	if not days.has(today):
		cursor -= 86400
	var last := Time.get_date_string_from_unix_time(cursor)
	var count := 0
	while days.has(Time.get_date_string_from_unix_time(cursor)):
		count += 1
		cursor -= 86400
	return {"streak_days": count, "last_session_day": last if count else ""}


func refresh_streak() -> bool:
	# Repair older profiles using the same local activity dates as Minutes trained.
	var runs := Store.read_all("task_runs")
	# Only old runs need trial reconstruction. Keep those durations until profile switch.
	var by_run := {}
	for run in runs:
		if run.has("active_s"):
			continue
		if not _legacy_seconds.has(run.id):
			if by_run.is_empty():
				by_run = Reports.trials_by_run(Store.read_all("trials"))
			_legacy_seconds[run.id] = Reports.run_seconds(run, by_run)
		run.active_s = _legacy_seconds[run.id]
	var days := Reports.seconds_by_day(runs, [], SkillView.bias())
	reward_history = Achievements.history(runs, days)
	if days.is_empty():
		return false   # A legacy profile may only have its saved streak.
	var result := streak_for_days(days, Time.get_date_string_from_system())
	if progression.get("last_session_day", "") == result.last_session_day and int(progression.get("streak_days", 0)) == result.streak_days:
		return false
	progression.merge(result, true)
	return true


func touch_streak() -> void:
	var today := Time.get_date_string_from_system()
	var last := str(progression.get("last_session_day", ""))
	if last == today:
		return
	var yesterday := Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(today) - 86400)
	progression["streak_days"] = int(progression.get("streak_days", 0)) + 1 if last == yesterday else 1
	progression["last_session_day"] = today
	save_state()
