class_name SpacedGrids
extends RefCounted
const INTERVALS := [1, 3, 7]
static func today() -> String:
	return Time.get_date_string_from_system()

static func generate(d: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var state := Store.load_json("spaced_grids")
	var entries: Array = state.get("grids", [])
	var selected := {}
	var learning := false
	var schedule := true
	for entry in entries:
		if not entry.get("done", false) and str(entry.due) <= today() and str(entry.get("reviewed", "")) != today():
			selected = entry
			break
	if selected.is_empty():
		var added := entries.filter(func(e): return str(e.created) == today()).size()
		if added < 2:
			var pattern := GridPatternGenerator.generate(d, {}, rng, {})
			selected = {"id": Store.uuid(), "name": "Grid %d" % (entries.size() + 1),
				"grid": pattern.grid, "cells": pattern.cells, "created": today(), "due": today(), "step": 0, "done": false}
			learning = true
		elif not entries.is_empty():
			selected = entries[rng.randi_range(0, entries.size() - 1)]
			learning = true
			schedule = false
	var cells: Array = selected.cells.map(func(cell): return int(cell))
	return {"grid": int(selected.grid), "cells": cells if learning else [],
		"expected": cells.duplicate(), "item_count": cells.size(), "options": [],
		"exposure_ms": int(d.exposure_ms) if learning else 700,
		"cue": ("Learn " if learning and schedule else ("Practice " if learning else "Recall ")) + str(selected.name),
		"spaced_entry": selected, "spaced_learning": learning, "spaced_schedule": schedule}

static func record(stimulus: Dictionary, correct: bool) -> void:
	if not stimulus.get("spaced_schedule", false):
		return
	var state := Store.load_json("spaced_grids")
	var entries: Array = state.get("grids", [])
	var entry: Dictionary = stimulus.spaced_entry.duplicate(true)
	for known in entries:
		if known.id == entry.id and str(known.get("reviewed", "")) == today():
			return
	var step := int(entry.get("step", 0))
	var interval := 1
	if not stimulus.spaced_learning:
		if correct:
			step += 1
			entry.done = step >= INTERVALS.size()
			interval = INTERVALS[mini(step, INTERVALS.size() - 1)]
		else:
			step = 0
	entry.step = step
	entry.reviewed = today()
	entry.due = Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(today()) + interval * 86400)
	var index := entries.find_custom(func(e): return e.id == entry.id)
	if index < 0:
		entries.append(entry)
	else:
		entries[index] = entry
	state.grids = entries
	Store.save_json("spaced_grids", state)


static func due_count() -> int:
	var entries: Array = Store.load_json("spaced_grids").get("grids", [])
	return entries.filter(func(e): return not e.get("done", false) and str(e.due) <= today() and str(e.get("reviewed", "")) != today()).size()
