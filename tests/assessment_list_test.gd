extends Node
const ErrorLog = preload("res://tests/error_log.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + text)
func _ready() -> void:
	run.call_deferred()
func page() -> Node:
	var p: Node = load("res://ui/assess.tscn").instantiate()
	add_child(p)
	for i in 4:
		await get_tree().process_frame
	return p
func buttons(row: Node) -> Array:
	return row.find_children("*", "Button", true, false).map(func(b): return b.text)
func run() -> void:
	var log := ErrorLog.new()
	OS.add_logger(log)
	People.set_root("user://test_assessment_list_" + Store.uuid())
	var id := People.add("Assessment Test", 30)
	People.activate(id)
	var p := await page()
	for spec in Tasks.scored():
		var prefix := "Assessment_" if spec.has_assessment() else "PlayTracked_"
		check(p.find_child(prefix + spec.id, true, false) != null, "every game visible for a new profile " + spec.id)
	check(buttons(p.find_child("PlayTracked_route_planner", true, false)).is_empty(), "locked Route Planner has no Play action")
	check(buttons(p.find_child("PlayTracked_word_recall", true, false)).is_empty(), "session-only recall cannot launch alone")
	check(Profile.assessment_meta.is_empty(), "opening list creates no assessments")
	p.queue_free()
	await get_tree().process_frame
	Profile.progression.level = 23
	Profile.progression.xp = Levels.threshold(23)
	Profile.assessment_meta = {"spatial_span": {"count": 2, "ts": Store.now(), "sessions_count": Profile.sessions_count}}
	Profile.assessment_series = {"number_sprint": {"kind": "baseline", "parts_done": 1}}
	var original := Profile.assessment_meta.duplicate(true)
	p = await page()
	for game in ["vocabulary", "analogical_reasoning", "deductive_reasoning", "quantitative_reasoning", "logical_reasoning", "tower_planning", "verbal_fluency", "prospective_memory", "spaced_grid_recall", "route_planner"]:
		var row := p.find_child("PlayTracked_" + game, true, false)
		check(row != null and buttons(row).has("Play") and not buttons(row).has("Start"), "new game has a correct play-tracked action " + game)
	check(buttons(p.find_child("Assessment_spatial_span", true, false)).has("Redo"), "completed assessment retains Redo")
	check(buttons(p.find_child("Assessment_number_sprint", true, false)).has("Continue"), "partial assessment retains Continue")
	check(Profile.assessment_meta == original, "existing reassessment records preserved")
	p.queue_free()
	await get_tree().process_frame
	People.erase_all()
	var errors := log.take()
	OS.remove_logger(log)
	check(errors.is_empty(), "no script or engine errors " + str(errors))
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(int(failures > 0))
