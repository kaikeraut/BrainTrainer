class_name DailyTip
extends RefCounted
## v2 item 1, Memory tips on Home (17 Dec, user decision: "Build it" on the drawn
## Home and its 14 tips). One tip per game in data/tips.json; each says what to
## try and promises nothing. Home shows one a day: the open games take turns, a
## game a day, in the order of the Games list (Profile's groups, unlock order
## inside a group). The tip changes at midnight, local time. Nothing is saved.

const PATH := "res://data/tips.json"


static func tips() -> Dictionary:
	## game id -> its tip
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return d.get("tips", {}) if typeof(d) == TYPE_DICTIONARY else {}


static func list_order(specs: Array) -> Array:
	## The order of the Games list (ui/games.gd): Profile's skill groups in turn,
	## each group's games in unlock order; a game in no group comes last.
	var left := SkillView.unlock_order(specs)
	var out: Array = []
	for g in Tasks.skill_groups():
		var skills: Array = g["skills"]
		for s in left.filter(func(x): return skills.has(SkillView.first_skill(x))):
			out.append(s)
			left.erase(s)
	out.append_array(left)
	return out


static func day_number(date: Dictionary) -> int:
	## Days since 1 Jan 1970 for a calendar date ({year, month, day}).
	return int(Time.get_unix_time_from_datetime_dict({"year": int(date["year"]), "month": int(date["month"]), "day": int(date["day"])}) / 86400)


static func pick(open_specs: Array, day: int) -> Dictionary:
	## The tip for a day among the open games: {id, name, text}, or {} when none has one.
	var all_tips := tips()
	var have := list_order(open_specs).filter(func(s): return all_tips.has(s.id))
	if have.is_empty():
		return {}
	var s: TaskSpec = have[posmod(day, have.size())]
	return {"id": s.id, "name": s.display_name, "text": str(all_tips[s.id])}


static func today(open_specs: Array) -> Dictionary:
	return pick(open_specs, day_number(Time.get_date_dict_from_system()))
