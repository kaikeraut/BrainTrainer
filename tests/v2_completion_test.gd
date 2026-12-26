extends Node
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var path := "user://test_v2_completion_" + Store.uuid()
	Store.set_base_dir(path)
	check(Store.sqlite != null, "SQLite extension loaded")
	Store.append("history", {"id": "a", "value": 1})
	Store.append("history", {"id": "b", "value": 2})
	Store.save_json("state", {"profile": "first", "nested": {"value": 3}})
	var rows := Store.read_all("history")
	check(rows.size() == 2 and rows[0].id == "a" and rows[1].id == "b", "SQL history preserves order")
	Store.set_base_dir(path)
	check(Store.read_all("history") == rows and Store.load_json("state").nested.value == 3, "migration and reload preserve rows and state")
	Store.set_base_dir(path + "_other")
	check(Store.read_all("history").is_empty() and Store.load_json("state").is_empty(), "profiles are isolated")
	Store.erase_all()
	Store.set_base_dir(path)
	var db := Store.sqlite
	Store.sqlite = null
	db.close()
	check(Store.read_all("history") == rows, "JSON recovery mirror preserves SQL data")
	Store.set_base_dir(path)
	check(Store.sqlite != null and Store.read_all("history") == rows, "database reopens from mirror")
	DirAccess.remove_absolute(path + "/history.jsonl")
	Store.set_base_dir(path)
	check(Store.read_all("history") == rows and FileAccess.file_exists(path + "/history.jsonl"), "missing history mirror restored from SQLite")
	Store.sqlite.close()
	Store.sqlite = null
	var corrupt := FileAccess.open(path + "/avadhan.db", FileAccess.WRITE)
	corrupt.store_string("corrupt database")
	corrupt.close()
	Store.set_base_dir(path)
	check(Store.sqlite != null and Store.read_all("history") == rows, "corrupt database is preserved and rebuilt from mirrors")
	check(Store.load_json("state").get("profile") == "first", "state imported after database recovery")
	var broken_state := FileAccess.open(path + "/state.json", FileAccess.WRITE)
	broken_state.store_string("{broken")
	broken_state.close()
	check(Store.load_json("state").get("profile") == "first", "state recovered from SQLite after mirror corruption")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5781
	var generator = load("res://engine/generators/prospective_memory.gd")
	for stage in 3:
		var ctx := {}
		var delay := (stage + 1) * 2
		var first: Dictionary = generator.generate({"stage": stage + 1}, {}, rng, ctx)
		check(not first.prospective_cue and first.prompt.contains(str(ctx.action)), "intention is encoded")
		var target: String = ctx.action
		for i in delay - 1:
			var middle: Dictionary = generator.generate({"stage": stage + 1}, {}, rng, ctx)
			check(not middle.prospective_cue and not middle.prompt.contains(target), "distractor does not repeat intention")
		var cue: Dictionary = generator.generate({"stage": stage + 1}, {}, rng, ctx)
		check(cue.prospective_cue and cue.expected == target and cue.prompt == "BLUE TOKEN", "cue retrieves intended action")
	var d := {"grid": 3, "cells": 3, "exposure_ms": 1000}
	var learned := SpacedGrids.generate(d, rng, {})
	check(learned.spaced_learning and learned.cells.size() == 3, "new grid is shown")
	SpacedGrids.record(learned, true)
	var state := Store.load_json("spaced_grids")
	check(state.grids.size() == 1 and state.grids[0].due > SpacedGrids.today(), "learned grid returns tomorrow")
	for interval in [3, 7]:
		state.grids[0].due = "2000-01-01"
		state.grids[0].reviewed = "2000-01-01"
		Store.save_json("spaced_grids", state)
		var review := SpacedGrids.generate(d, rng, {})
		check(not review.spaced_learning and review.cells.is_empty() and review.expected == learned.expected, "review hides remembered cells")
		SpacedGrids.record(review, true)
		state = Store.load_json("spaced_grids")
		check(state.grids[0].due == Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(SpacedGrids.today()) + interval * 86400), "correct review expands interval")
	state.grids[0].due = "2000-01-01"
	state.grids[0].reviewed = "2000-01-01"
	Store.save_json("spaced_grids", state)
	var failed := SpacedGrids.generate(d, rng, {})
	SpacedGrids.record(failed, false)
	state = Store.load_json("spaced_grids")
	check(state.grids[0].step == 0 and not state.grids[0].done, "miss resets spaced interval")
	for i in 2:
		var new_grid := SpacedGrids.generate(d, rng, {})
		SpacedGrids.record(new_grid, true)
	check(not SpacedGrids.generate(d, rng, {}).spaced_schedule, "extra practice does not change review schedule")
	var tower = load("res://engine/generators/tower_planning.gd")
	for n in [3, 4, 5]:
		var table: Dictionary = tower.table(n)
		check(table.size() == int(pow(3, n)), "all tower states covered")
		for encoded in table:
			if table[encoded] == 0:
				continue
			var state_array: Array = JSON.parse_string(encoded)
			check(tower.moves(state_array).any(func(move): return table[tower.key(move.state)] == table[encoded] - 1), "every tower state has an optimal successor")
	Store.erase_all()
	check(Store.read_all("history").is_empty(), "erasure removes both storage copies")
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(int(failures > 0))
