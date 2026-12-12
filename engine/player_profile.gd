extends Node
## Autoload "Profile". Player id, difficulty state per task, run counts and the
## game-layer progression. Ability data is NOT here (design/05 rules).

var player: Dictionary = {}
var difficulty_state: Dictionary = {}   # task_id -> {state, reach, updated_at}
var run_counts: Dictionary = {}         # task_id -> int
var progression: Dictionary = {}
var pending_session: Dictionary = {}    # handed from main menu to session scene
var last_session_summary: Dictionary = {}
var ability_cache: Dictionary = {}      # task_id -> latest task index (AbilityIndex.task_index)
var assessment_meta: Dictionary = {}    # task_id -> {ts, sessions_count, count}
var sessions_count := 0

const REASSESS_SESSIONS := 10
const REASSESS_DAYS := 14


func _ready() -> void:
	load_state()


func load_state() -> void:
	var s := Store.load_json("state")
	if s.is_empty():
		player = {"id": Store.uuid(), "created_at": Store.now(), "display_name": "", "settings": {}}
		difficulty_state = {}
		run_counts = {}
		progression = {"xp": 0, "level": 1, "streak_days": 0, "last_session_day": "", "unlocks": [], "achievements": []}
		save_state()
	else:
		player = s.get("player", {})
		difficulty_state = s.get("difficulty_state", {})
		run_counts = s.get("run_counts", {})
		progression = s.get("progression", {})
		ability_cache = s.get("ability_cache", {})
		assessment_meta = s.get("assessment_meta", {})
		sessions_count = int(s.get("sessions_count", 0))


func save_state() -> void:
	Store.save_json("state", {
		"player": player, "difficulty_state": difficulty_state,
		"run_counts": run_counts, "progression": progression,
		"ability_cache": ability_cache, "assessment_meta": assessment_meta,
		"sessions_count": sessions_count,
	})


func reset_for_test() -> void:
	ability_cache = {}
	assessment_meta = {}
	sessions_count = 0
	load_state()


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
	if int(meta.get("count", 0)) < 2:
		return "baseline"
	if sessions_count - int(meta.get("sessions_count", 0)) >= REASSESS_SESSIONS:
		return "due"
	var then := Time.get_unix_time_from_datetime_string(str(meta.get("ts", "")))
	if Time.get_unix_time_from_system() - then >= REASSESS_DAYS * 86400:
		return "due"
	return "ok"


func run_count(task_id: String) -> int:
	return int(run_counts.get(task_id, 0))


func bump_run(task_id: String) -> void:
	run_counts[task_id] = run_count(task_id) + 1
	save_state()


func start_difficulty(spec: TaskSpec, ease_steps: int) -> Dictionary:
	## Stored state eased on the lead dimension, or the spec start on a first run.
	if difficulty_state.has(spec.id):
		var st: Dictionary = difficulty_state[spec.id]["state"]
		var typed := {}
		for k in spec.dims():
			typed[k] = spec.typed(k, st.get(k, spec.dims()[k]["start"]))
		return DifficultyEngine.eased(spec, typed, ease_steps)
	return spec.start_difficulty()


func planner_state() -> Dictionary:
	return {"difficulty_state": difficulty_state, "run_counts": run_counts}


func unlocked_ids() -> Array:
	var out: Array = []
	for s in SessionPlanner.unlocked(Tasks.all(), run_counts):
		out.append(s.id)
	return out


func store_difficulty(spec: TaskSpec, d: Dictionary) -> void:
	difficulty_state[spec.id] = {"state": d.duplicate(), "reach": spec.composite(d), "updated_at": Store.now()}
	save_state()


func add_points(p: int) -> void:
	progression["xp"] = int(progression.get("xp", 0)) + p
	progression["level"] = 1 + int(progression["xp"]) / 500
	save_state()


func touch_streak() -> void:
	var today := Store.now().substr(0, 10)
	var last := str(progression.get("last_session_day", ""))
	if last == today:
		return
	var yesterday := Time.get_datetime_string_from_unix_time(int(Time.get_unix_time_from_system()) - 86400).substr(0, 10)
	progression["streak_days"] = int(progression.get("streak_days", 0)) + 1 if last == yesterday else 1
	progression["last_session_day"] = today
	save_state()
