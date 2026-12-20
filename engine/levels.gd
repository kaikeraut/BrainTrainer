class_name Levels
extends RefCounted
## Lifetime XP is a record of points earned. Level progress is independent so
## a change in pace never takes an existing player's games or level away.

const MILESTONES := [1, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 60]
const TITLES := ["Starter", "Scout", "Explorer", "Pathfinder", "Ranger", "Navigator",
		"Pioneer", "Captain", "Champion", "Hero", "Master", "Legend"]
const OLD_COST := 500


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


static func migrate(progress: Dictionary) -> bool:
	if progress.has("level_xp"):
		return false
	var xp := int(progress.get("xp", 0))
	var level := maxi(1, int(progress.get("level", 1 + xp / OLD_COST)))
	progress["level"] = level
	# Old saves at levels 5–9 can have a half point after conversion.
	progress["level_xp"] = float(posmod(xp, OLD_COST) * cost(level)) / OLD_COST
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
