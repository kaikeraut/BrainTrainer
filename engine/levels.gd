class_name Levels
extends RefCounted
## Lifetime XP is authoritative. Previously opened games are retained by ID.

const MILESTONES := [1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60]
const TITLES := ["Starter", "Scout", "Explorer", "Pathfinder", "Ranger", "Navigator",
		"Pioneer", "Captain", "Champion", "Hero", "Master", "Legend"]
const CURVE_VERSION := 2


static func cost(level: int) -> int:
	if level < 5:
		return 500
	if level < 10:
		return 750
	if level < 20:
		return 1000
	if level < 35:
		return 1500
	if level < 50:
		return 2000
	return 2500


static func rank_at(level: int) -> int:
	return MILESTONES.bsearch(maxi(level, 1), false) - 1


static func title(level: int) -> String:
	return TITLES[rank_at(level)]


static func caption(level: int) -> String:
	return "%s · Level %d" % [title(level), level]


static func next_level(level: int) -> int:
	var i := rank_at(level) + 1
	return MILESTONES[i] if i < MILESTONES.size() else 0


static func threshold(level: int) -> int:
	var total := 0
	for lv in range(1, mini(level, 50)):
		total += cost(lv)
	return total + maxi(0, level - 50) * cost(50)


static func migrate(progress: Dictionary, games: Array = []) -> bool:
	if int(progress.get("curve_version", 0)) >= CURVE_VERSION:
		return false
	var xp := int(progress.get("xp", 0))
	var old := int(progress.get("level", 1 + xp / 500))
	var lv := 1
	var remaining := xp
	while lv < 50 and remaining >= cost(lv):
		remaining -= cost(lv)
		lv += 1
	if lv == 50:
		lv += remaining / cost(50)
		remaining %= cost(50)
	var kept: Array = progress.get("unlocks", [])
	for game in games:
		var gate := SessionPlanner.unlock_level(game)
		if gate > lv and gate <= old and not kept.has(game.id):
			kept.append(game.id)
	progress["unlocks"] = kept
	progress["level"] = lv
	progress["level_xp"] = remaining
	progress["curve_version"] = CURVE_VERSION
	return true


static func award(progress: Dictionary, points: int) -> void:
	migrate(progress)
	var level := int(progress["level"])
	var earned := float(progress["level_xp"]) + points
	while earned >= cost(level):
		earned -= cost(level)
		level += 1
	progress["xp"] = int(progress.get("xp", 0)) + points
	progress["level"] = level
	progress["level_xp"] = earned
