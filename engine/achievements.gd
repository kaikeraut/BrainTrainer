class_name Achievements
extends RefCounted
## Game-layer achievements (F9.5). Evaluated at session end from progression and
## profile state only; never from ability data. Returns newly earned ids.

const RULES := {
	"first_session": "Completed your first session",
	"sessions_10": "Ten sessions completed",
	"sessions_30": "Thirty sessions completed",
	"streak_3": "Three days in a row",
	"streak_7": "Seven days in a row",
	"reach_50": "Reached half way up a task's difficulty range",
	"reach_80": "Reached 80% of a task's difficulty range",
	"all_unlocked": "Unlocked every task",
	"baselines_done": "Baseline assessment on every task",
	"five_tasks": "Played five different tasks",
}


static func evaluate(profile: Node, tasks: Node) -> Array[String]:
	var earned: Array = profile.progression.get("achievements", [])
	var have := {}
	for a in earned:
		have[str(a["id"])] = true
	var new_ids: Array[String] = []
	var sc := int(profile.sessions_count)
	var streak := int(profile.progression.get("streak_days", 0))
	var max_reach := 0.0
	for t in profile.difficulty_state:
		max_reach = maxf(max_reach, float(profile.difficulty_state[t]["reach"]))
	var specs: Array = tasks.all()
	var unlocked_n := SessionPlanner.unlocked(specs, int(profile.progression.get("level", 1))).size()
	var assessed := 0
	for s in specs:
		if profile.assessment_meta.has(s.id):
			assessed += 1
	var played: int = profile.run_counts.keys().filter(func(k): return int(profile.run_counts[k]) > 0).size()
	var conds := {
		"first_session": sc >= 1, "sessions_10": sc >= 10, "sessions_30": sc >= 30,
		"streak_3": streak >= 3, "streak_7": streak >= 7,
		"reach_50": max_reach >= 0.5, "reach_80": max_reach >= 0.8,
		"all_unlocked": specs.size() > 0 and unlocked_n == specs.size(),
		"baselines_done": specs.size() > 0 and assessed == specs.size(),
		"five_tasks": played >= 5,
	}
	for id in RULES:
		if conds.get(id, false) and not have.has(id):
			earned.append({"id": id, "ts": Store.now()})
			new_ids.append(id)
	profile.progression["achievements"] = earned
	return new_ids
