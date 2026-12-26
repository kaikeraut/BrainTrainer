extends Node
const ErrorLog = preload("res://tests/error_log.gd")
var failures := 0
func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + label)

func _ready() -> void:
	run.call_deferred()

func page() -> Control:
	var result: Control = load("res://ui/route_planner.tscn").instantiate()
	add_child(result)
	for i in 4:
		await get_tree().process_frame
	return result

func run() -> void:
	var logger := ErrorLog.new()
	OS.add_logger(logger)
	get_tree().root.theme = UIStyle.theme()
	for stage in 3:
		var example: Dictionary = RoutePlanner.EXAMPLES[stage].duplicate(true)
		var solution := RoutePlanner.solve(example)
		check(solution.size() - 1 == [10, 16, 14][stage], "approved puzzle shortest distance")
		example.stage = stage + 1
		example.optimal = solution.size() - 1
		example.budget = int(example.optimal) + 4 if stage == 2 else 0
		check(RoutePlanner.score(example, solution) == 1000, "shortest route earns 1000")
		var longer: Array = [solution[0], solution[1], solution[0]] + solution.slice(1)
		check(RoutePlanner.score(example, longer) >= 600 and RoutePlanner.score(example, longer) < 1000, "extra moves reduce efficiency score")
		check(RoutePlanner.check_route(example, [example.start]) != "", "unfinished route rejected")
		if stage == 2:
			var over := [solution[0]]
			for i in 3:
				over.append_array([solution[1], solution[0]])
			over.append_array(solution.slice(1))
			check(RoutePlanner.check_route(example, over).contains("exceeds"), "advanced move budget")
		for seed in 40:
			var p := RoutePlanner.puzzle(stage + 1, seed)
			check(RoutePlanner.validate(p), "generated puzzle solvable")
			var answer := RoutePlanner.solve(p)
			check(RoutePlanner.check_route(p, answer) == "" and answer.size() - 1 == p.optimal, "generated solution satisfies every condition")
			check(RoutePlanner.puzzle(stage + 1, seed) == p, "seed is reproducible")
	var advanced: Dictionary = RoutePlanner.EXAMPLES[2]
	check(RoutePlanner.step(advanced, {"cell": 15, "stop": 1, "key": false}, 16).has("error"), "gate requires key")
	check(RoutePlanner.step(advanced, {"cell": 4, "stop": 0, "key": false}, 10).has("error"), "B cannot precede A")
	check(RoutePlanner.step(advanced, {"cell": 31, "stop": 0, "key": false}, 25).has("error"), "obstacle cannot be entered")
	People.set_root("user://test_route_" + Store.uuid())
	var person := People.add("Route Test", 32)
	People.activate(person)
	Profile.progression.level = 22
	var locked := await page()
	check(locked.draft.is_empty(), "locked at level 22")
	locked.queue_free()
	await get_tree().process_frame
	Profile.progression.level = 23
	Profile.progression.xp = Levels.threshold(23)
	Profile.save_state()
	check(Profile.is_unlocked("route_planner"), "unlocked at level 23")
	check(Tasks.games().has(Tasks.get_spec("route_planner")) and Tasks.scored().has(Tasks.get_spec("route_planner")), "Games and Reports registration")
	check(not Tasks.all().has(Tasks.get_spec("route_planner")), "untimed puzzle stays outside timed planner")
	UI._go_frame = Engine.get_process_frames()
	Profile.pending_session = {"mode": "free_play", "task_id": "route_planner"}
	var entry: Node = load("res://ui/session.tscn").instantiate()
	add_child(entry)
	check(entry.get_child_count() == 0, "session entry redirects before creating a timed HUD")
	entry.queue_free()
	await get_tree().process_frame
	UI._go_frame = -1
	var screen := await page()
	var answer := RoutePlanner.solve(screen.draft.puzzle)
	var id: String = screen.draft.run_id
	screen.board.get_node("Cell%d" % int(answer[1])).pressed.emit()
	screen._move(int(answer[2]))
	screen._undo()
	check(screen.draft.route.size() == 2, "Undo restores route state")
	screen.queue_free()
	await get_tree().process_frame
	screen = await page()
	check(screen.draft.run_id == id and screen.draft.route.size() == 2, "unfinished route resumes")
	for cell in answer.slice(2):
		screen.board.get_node("Cell%d" % int(cell)).pressed.emit()
	check(RoutePlanner.check_route(screen.draft.puzzle, screen.draft.route) == "", "tap route reaches all conditions")
	screen._process(12)
	var elapsed: float = screen.draft.elapsed
	screen._notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	screen._process(5)
	check(screen.draft.elapsed == elapsed, "planning time pauses when the app loses focus")
	screen._notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	var xp := int(Profile.progression.xp)
	var sessions := Profile.sessions_count
	screen.find_children("*", "Button", true, false).filter(func(b): return b.text == "Submit route").front().pressed.emit()
	check(screen.draft.result and int(Profile.progression.xp) == xp + 10, "completion records points")
	check(Profile.sessions_count == sessions and int(Profile.progression.streak_days) >= 1, "free play preserves session count and updates streak")
	var runs := Store.read_all("task_runs").filter(func(r): return r.task_id == "route_planner")
	check(runs.size() == 1 and int(runs[0].play_score) == 1000, "result is saved once")
	check(ScoreHistory.run_score(Tasks.get_spec("route_planner"), runs[0], {}) == 1000, "Reports uses route efficiency score")
	check(PlayScore.of_rows(Tasks.get_spec("route_planner"), Store.read_all("trials")) == 1000, "score reconstruction matches saved result")
	var imperfect := Achievements.history([{"task_id": "route_planner", "summary": {"trials": 1, "accuracy": 1.0, "route_invalid": 2}}], {})
	check(imperfect.perfect == 0, "invalid attempts exclude perfect-accuracy awards")
	BackNav.skill_id = "1.5.3"
	BackNav.skill_game_id = "route_planner"
	for name in ["profile", "reports", "skill"]:
		var view: Node = load("res://ui/%s.tscn" % name).instantiate()
		add_child(view)
		for frame in 4:
			await get_tree().process_frame
		view.queue_free()
		await get_tree().process_frame
	var tile := GameTile.make("route_planner", 40)
	add_child(tile)
	for frame in 3:
		await get_tree().process_frame
	tile.queue_free()
	RoutePlanner.record_result(screen.draft)
	check(int(Profile.progression.xp) == xp + 10 and Profile.run_count("route_planner") == 1, "repeated save cannot duplicate XP or play count")
	screen.show_solution = true
	screen._render()
	await get_tree().process_frame
	check(screen.board.size.x <= screen.size.x and screen.board.get_child(0).size.x >= UIStyle.px(44), "phone board fits with touch targets")
	screen.draft.practice = true
	screen.draft.result = false
	screen._submit()
	check(int(Profile.progression.xp) == xp + 10 and Store.read_all("task_runs").filter(func(r): return r.task_id == "route_planner").size() == 1, "completed puzzle edits are unscored practice")
	screen._select(3)
	await get_tree().process_frame
	check(screen.board.columns == 6 and screen.board.size.x <= screen.size.x, "advanced phone board")
	var advanced_id: String = screen.draft.run_id
	screen._select(1)
	check(screen.draft.run_id == id, "stage drafts remain independent")
	var own_draft: Dictionary = screen.draft.duplicate(true)
	own_draft.practice = false
	screen.queue_free()
	await get_tree().process_frame
	var other := People.add("Other", 24)
	People.activate(other)
	check(Store.load_json("route_planner").is_empty(), "other profile cannot inherit route data")
	check(RoutePlanner.record_result(own_draft).is_empty() and int(Profile.progression.xp) == 0, "cross-profile result cannot award points")
	People.activate(person)
	screen = await page()
	screen._select(3)
	check(screen.draft.run_id == advanced_id, "profile switch restores own draft")
	screen.state.wins = {"1": 2}
	screen._select(1)
	screen._next_puzzle()
	check(screen.stage == 2 and screen.tabs.get_child(1).button_pressed, "two successes advance the next suggested stage")
	screen._select(3)
	for i in 3:
		screen._submit()
	screen._easier()
	check(screen.stage == 2, "repeated unsuccessful submissions offer an easier puzzle")
	screen.queue_free()
	await get_tree().process_frame
	People.erase_all()
	var errors := logger.take()
	OS.remove_logger(logger)
	check(errors.is_empty(), "no engine or script errors " + str(errors))
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(int(failures > 0))
