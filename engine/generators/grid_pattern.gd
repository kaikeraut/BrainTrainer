class_name GridPatternGenerator
extends RefCounted
## generator.type == "grid_pattern". k cells lit simultaneously on an n x n grid.
## expected = the cell indices (order irrelevant; response type "set").


static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, _ctx: Dictionary = {}) -> Dictionary:
	var grid := int(d["grid"])
	var k := mini(int(d["cells"]), grid * grid)
	var all: Array = []
	for i in grid * grid:
		all.append(i)
	var cells: Array = []
	for i in k:
		cells.append(all.pop_at(rng.randi_range(0, all.size() - 1)))
	cells.sort()
	return {
		"grid": grid, "cells": cells, "expected": cells.duplicate(), "item_count": k,
		"exposure_ms": int(d["exposure_ms"]), "options": [],
	}
