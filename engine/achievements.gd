class_name Achievements
extends RefCounted
## Permanent awards. Derive progress from the same local activity as Reports.
const DAYS := [3, 7, 14, 21, 30, 45, 60, 90, 100, 180, 270, 365, 500, 730, 1000]
const MEDALS := ["First Spark", "One Week Strong", "Building Momentum", "Dedicated",
	"Unstoppable", "Committed", "Relentless", "Iron Will", "Century Club",
	"Half-Year Hero", "Extraordinary", "Year of Dedication", "Elite", "Two-Year Legend", "Immortal"]
const GROUPS := ["Sessions", "Games explored", "Training time", "Perfect accuracy",
	"Difficulty", "Assessments", "Active days", "Breathing"]
const ICONS := ["check", "play", "clock", "target", "trend_up", "shield", "flame", "breathe"]


static func history(runs: Array, days: Dictionary) -> Dictionary:
	var dates := days.keys()
	dates.sort()
	var chain := 0
	var previous := -1
	var best := 0
	var seconds := 0.0
	var first := {}
	for date in dates:
		var stamp := Time.get_unix_time_from_datetime_string(date)
		chain = chain + 1 if stamp - previous == 86400 else 1
		previous = stamp
		best = maxi(best, chain)
		if chain in DAYS and not first.has(chain):
			first[chain] = date
		seconds += days[date].training + days[date].assessment
	var perfect := 0
	var peak := 0.0
	var played := {}
	for run in runs:
		var s: Dictionary = run.get("summary", {})
		peak = maxf(peak, float(s.get("reach", 0)))
		if int(s.get("trials", 0)) > 0:
			played[run.task_id] = true
			if run.get("mode") != "assessment" and not run.get("aborted", false) and float(s.get("accuracy", 0)) == 1.0 and int(s.get("route_invalid", 0)) == 0:
				perfect += 1
	return {"days": days, "best": best, "first": first, "hours": seconds / 3600.0,
		"perfect": perfect, "peak": peak, "played": played}


static func _series(prefix: String, targets: Array, value: float, description: String) -> Array:
	var rows := []
	for n in targets:
		var id := "%s_%d" % [prefix, n]
		if id == "sessions_1":
			id = "first_session"
		elif id == "games_5":
			id = "five_tasks"
		var title := description.replace("#", str(n))
		if n == 1:
			title = title.replace("sessions", "session").replace("hours", "hour").replace("games", "game")
		rows.append({"id": id, "title": title, "value": value, "goal": n})
	return rows


static func groups(profile: Node, tasks: Node) -> Array:
	var h: Dictionary = profile.reward_history
	var played := 0
	var assessed := 0
	var eligible := 0
	var repeat := 0
	var opened := 0
	var games: Array = tasks.games()
	for game in games:
		if int(profile.run_counts.get(game.id, 0)) > 0 or h.played.has(game.id):
			played += 1
		if profile.level() >= SessionPlanner.unlock_level(game) or game.id in profile.progression.get("unlocks", []):
			opened += 1
	for spec in tasks.all():
		if spec.has_assessment():
			eligible += 1
			if spec.id in profile.assessment_meta:
				assessed += 1
				if int(profile.assessment_meta[spec.id].get("count", 1)) > 1:
					repeat = 1
	var peak := float(h.peak)
	for row in profile.difficulty_state.values():
		peak = maxf(peak, float(row.get("reach", 0)))
	var breaths := Store.read_all("breathing_breaks").filter(func(b): return b.get("completed", false)).size()
	var explore := _series("games", [5, 10, 15, 20, games.size()], played, "Play # different games")
	explore.append({"id": "all_unlocked", "title": "Unlock every game", "value": opened, "goal": games.size()})
	return [
		_series("sessions", [1, 10, 30, 50, 100, 250, 500, 1000], profile.sessions_count, "Complete # training sessions"),
		explore,
		_series("hours", [1, 5, 10, 25, 50, 100], h.hours, "Train for # hours"),
		_series("perfect", [1, 10, 50, 100], h.perfect, "Finish # games with 100% accuracy"),
		_series("reach", [50, 80, 100], peak * 100, "Reach #% difficulty"),
		[{"id": "first_assessment", "title": "Complete a first assessment", "value": assessed, "goal": 1},
		{"id": "baselines_done", "title": "Set every starting point", "value": assessed, "goal": eligible},
		{"id": "first_reassessment", "title": "Complete a reassessment", "value": repeat, "goal": 1}],
		_series("days", [10, 30, 50, 100, 365], h.days.size(), "Play on # different days"),
		_series("breaths", [10, 50, 100], breaths, "Finish # breathing sessions")
	]


static func earned(profile: Node) -> Dictionary:
	var out := {}
	for record in profile.progression.get("achievements", []):
		out[str(record.id)] = str(record.get("ts", ""))
	return out


static func evaluate(profile: Node, tasks: Node, backfill := false) -> Array[String]:
	var have := earned(profile)
	var records: Array = profile.progression.get("achievements", [])
	var ids: Array[String] = []
	var h: Dictionary = profile.reward_history
	var stamp := "" if backfill else Store.now()
	var best := maxi(h.best, int(profile.progression.get("streak_days", 0)))
	for n in DAYS:
		var id := "streak_%d" % n
		if n <= best and not have.has(id):
			records.append({"id": id, "ts": h.first.get(n, stamp)})
			ids.append(id)
	for group in groups(profile, tasks):
		for row in group:
			if row.goal > 0 and row.value >= row.goal and not have.has(row.id):
				records.append({"id": row.id, "ts": stamp})
				ids.append(row.id)
	profile.progression["achievements"] = records
	return ids
