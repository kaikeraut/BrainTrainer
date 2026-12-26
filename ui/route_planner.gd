extends Control
## Untimed standalone planning. Every stage retains its own draft per profile.
var content: VBoxContainer
var state := {}
var draft := {}
var stage := 1
var person := ""
var message := ""
var show_solution := false
var paused := false
var save_clock := 0.0
var back_to := "res://ui/games.tscn"
var board: GridContainer
var tabs: HBoxContainer

func _ready() -> void:
	set_process(false)
	person = People.current_id
	back_to = str(Profile.pending_session.get("route_back", back_to))
	Profile.pending_session = {}
	var col := UI.screen(self, "", 24)
	col.add_child(UI.header_row("Route Planner", null, go_back))
	if not Profile.is_unlocked(RoutePlanner.ID):
		col.add_child(UI.label("Unlocks at Level 23", "Heading", true))
		col.add_child(UI.secondary("Back to Games", go_back))
		return
	col.add_child(UI.label("Plan carefully. There is no time limit.", "Small", true))
	state = Store.load_json(RoutePlanner.ID)
	if not state.get("puzzles", {}) is Dictionary:
		state.puzzles = {}
	state["puzzles"] = state.get("puzzles", {})
	stage = clampi(int(state.get("stage", 1)), 1, 3)
	tabs = UI.segmented(RoutePlanner.NAMES, stage - 1, func(index): _select(index + 1))
	col.add_child(tabs)
	var help := UI.vbox(6)
	help.visible = false
	for instruction in Tasks.get_spec(RoutePlanner.ID).data.instructions:
		help.add_child(UI.label(instruction, "Small", true))
	col.add_child(UI.button("How to play", "GhostButton", 44, func(): help.visible = not help.visible))
	col.add_child(help)
	content = UI.vbox(10)
	col.add_child(content)
	_load_draft()
	_render()
	set_process(true)

func _load_draft() -> void:
	var candidate = state.puzzles.get(str(stage), {})
	draft = candidate if candidate is Dictionary else {}
	var puzzle_value = draft.get("puzzle", {})
	var p: Dictionary = RoutePlanner.normalize(puzzle_value) if puzzle_value is Dictionary and puzzle_value.has("walls") and puzzle_value.has("stops") else {}
	if p.is_empty() or not RoutePlanner.validate(p) or not draft.get("route", []) is Array:
		_new()
		return
	p.stage = stage
	p.optimal = RoutePlanner.solve(p).size() - 1
	p.budget = int(p.optimal) + 4 if stage == 3 else 0
	draft.puzzle = p
	draft.route = (draft.route as Array).map(func(cell): return int(cell))
	if RoutePlanner.trace(p, draft.route).has("error"):
		_new()
		return
	if draft.get("result", false) and RoutePlanner.check_route(p, draft.route) != "":
		draft.result = false
	draft["elapsed"] = maxf(0, float(draft.get("elapsed", 0)))
	draft["errors"] = maxi(0, int(draft.get("errors", 0)))
	draft["run_id"] = str(draft.get("run_id", Store.uuid()))
	if draft.get("result", false) and not draft.get("practice", false):
		RoutePlanner.record_result(draft)

func _new() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var p := RoutePlanner.puzzle(stage, rng.randi())
	draft = {"puzzle": p, "route": [p.start], "run_id": Store.uuid(), "person_id": person,
		"elapsed": 0.0, "errors": 0, "result": false, "practice": false, "failures": 0,
		"started_at": Store.now(), "prior_level": Profile.level()}
	message = ""
	show_solution = false
	_save()

func _save() -> void:
	if person != People.current_id or state.is_empty() and draft.is_empty():
		return
	state["puzzles"] = state.get("puzzles", {})
	state.puzzles[str(stage)] = draft
	state.stage = stage
	Store.save_json(RoutePlanner.ID, state)

func _select(value: int) -> void:
	_save()
	stage = value
	if tabs != null:
		for button in tabs.get_children():
			button.button_pressed = button.get_index() == stage - 1
	message = ""
	show_solution = false
	_load_draft()
	_save()
	_render()

func _process(delta: float) -> void:
	if paused or draft.is_empty() or draft.get("result", false) or not is_visible_in_tree():
		return
	draft.elapsed = float(draft.elapsed) + delta
	save_clock += delta
	if save_clock >= 10:
		save_clock = 0
		_save()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		paused = true
		_save()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		paused = false
	elif what == NOTIFICATION_EXIT_TREE:
		_save()

func _render() -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	if draft.get("result", false):
		_results()
	else:
		_planning()

func _planning() -> void:
	var p: Dictionary = draft.puzzle
	var status := RoutePlanner.trace(p, draft.route)
	var rules := UI.card(content, "Card", 7)
	var top := UI.hbox()
	top.add_child(UI.label("Your route", "Subheading", true))
	var moves: int = draft.route.size() - 1
	top.add_child(UI.label("%d%s moves" % [moves, " / %d" % int(p.budget) if int(p.budget) > 0 else ""], "Small"))
	rules.add_child(top)
	for i in p.stops.size():
		rules.add_child(UI.label("%s Visit %s%s" % ["✓" if int(status.stop) > i else "○", char(65+i), " after " + char(64+i) if i > 0 else ""], "Body", true))
	if int(p.key) >= 0:
		rules.add_child(UI.label(("✓" if status.key else "○") + " Collect the key to open the gate", "Body", true))
	rules.add_child(UI.label("⚑ Reach Finish" + (" within %d moves" % int(p.budget) if int(p.budget) > 0 else ""), "Body", true))
	if draft.get("practice", false):
		content.add_child(UI.label("Editing a completed route is practice. Its original result and XP stay saved.", "Small", true))
	_draw_board(false)
	content.add_child(UI.label("S Start · F Finish · A/B checkpoints · K key · D gate
● Current position · × Blocked · Numbers show move order", "Small", true))
	var feedback := UI.label(message if message != "" else "Tap an adjacent square. Revisiting a square uses another move.", "Body", true)
	feedback.custom_minimum_size.y = UIStyle.px(40)
	if message != "":
		feedback.add_theme_color_override("font_color", UIStyle.ERROR)
	content.add_child(feedback)
	var actions := UI.hbox()
	var undo := UI.secondary("Undo", _undo)
	undo.disabled = draft.route.size() <= 1
	actions.add_child(undo)
	actions.add_child(UI.secondary("Reset", _reset))
	content.add_child(actions)
	content.add_child(UI.primary("Submit route", _submit))
	if int(draft.get("failures", 0)) >= 3 and stage > 1:
		content.add_child(UI.secondary("Try an easier puzzle", _easier))
	content.add_child(UI.label("Undo removes the last move. Reset clears the route. Your unfinished puzzle saves automatically.", "Small", true))

func _draw_board(solution: bool) -> void:
	var p: Dictionary = draft.puzzle
	var route: Array = RoutePlanner.solve(p) if solution else draft.route
	var status := RoutePlanner.trace(p, route)
	board = GridContainer.new()
	board.columns = int(p.n)
	for dimension in ["h_separation", "v_separation"]:
		board.add_theme_constant_override(dimension, UIStyle.px(4))
	content.add_child(board)
	for cell in int(p.n) * int(p.n):
		var mark := ""
		var color := UIStyle.TEXT
		var fill := UIStyle.SURFACE_HI
		var border := UIStyle.BORDER
		var at := (p.stops as Array).find(cell)
		if p.walls.has(cell):
			mark = "×"
			fill = UIStyle.GROUND
			color = UIStyle.FAINT
		elif cell == int(p.start):
			mark = "S"
		elif cell == int(p.finish):
			mark = "F"
			border = UIStyle.PROGRESS
			color = UIStyle.PROGRESS
		elif at >= 0:
			mark = char(65 + at)
			color = Color("#c9b8ff")
		elif cell == int(p.key):
			mark = "K"
			color = UIStyle.PROGRESS
		elif cell == int(p.gate):
			mark = "D"
			color = UIStyle.PROGRESS
		var visit := route.rfind(cell)
		if visit >= 0:
			fill = UIStyle.ACCENT_DIM
			if visit > 0:
				mark = str(visit) if mark == "" else mark + " " + str(visit)
		if cell == int(status.cell) and not solution:
			mark = mark + " ●" if mark != "" else "●"
			fill = UIStyle.ACCENT
			color = UIStyle.ON_ACCENT
			border = UIStyle.ACCENT
		elif not solution and not RoutePlanner.step(p, status, cell).has("error"):
			border = UIStyle.ACCENT_MID
		if solution and visit >= 0:
			fill = Color("#2c294a")
			border = Color("#ad99ee")
		var b := UI.button(mark, "", 46, _move.bind(cell))
		b.name = "Cell%d" % cell
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.custom_minimum_size.x = UIStyle.px(44)
		b.add_theme_font_size_override("font_size", UIStyle.px(13 if int(p.n) == 6 else 16))
		b.tooltip_text = "Row %d, column %d" % [cell / int(p.n) + 1, cell % int(p.n) + 1]
		b.focus_mode = Control.FOCUS_ALL
		for mode in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(mode, UIStyle.box(fill, 9, border, 1))
		for font in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(font, color)
		b.disabled = solution
		board.add_child(b)

func _move(cell: int) -> void:
	if draft.get("result", false):
		return
	var p: Dictionary = draft.puzzle
	if int(draft.route.back()) == cell:
		return
	var next := RoutePlanner.step(p, RoutePlanner.trace(p, draft.route), cell)
	if next.has("error"):
		draft.errors = int(draft.errors) + 1
		message = next.error
	else:
		draft.route.append(cell)
		message = ""
	_save()
	_render()

func _undo() -> void:
	if draft.route.size() > 1:
		draft.route.pop_back()
	message = ""
	_save()
	_render()

func _reset() -> void:
	draft.route = [int(draft.puzzle.start)]
	message = ""
	_save()
	_render()

func _submit() -> void:
	message = RoutePlanner.check_route(draft.puzzle, draft.route)
	if message != "":
		draft.errors = int(draft.errors) + 1
		draft.failures = int(draft.get("failures", 0)) + 1
		_save()
		_render()
		return
	draft.result = true
	_save()
	if not draft.get("practice", false):
		RoutePlanner.record_result(draft)
		if not draft.get("counted", false):
			draft.counted = true
			var wins: Dictionary = state.get("wins", {})
			wins[str(stage)] = int(wins.get(str(stage), 0)) + 1
			state.wins = wins
	_save()
	_render()

func _results() -> void:
	var p: Dictionary = draft.puzzle
	var earned := RoutePlanner.score(p, draft.route)
	var banner := UI.card(content, "Card", 8)
	banner.add_child(UI.label("All conditions met", "Eyebrow"))
	banner.add_child(UI.label("Perfect route" if draft.route.size() - 1 == int(p.optimal) else "Route complete", "Title", true))
	var stats := UI.hbox()
	stats.add_child(UI.stat_tile(str(earned), "Practice score" if draft.get("practice", false) else "Score / 1,000"))
	stats.add_child(UI.stat_tile(str(draft.route.size() - 1), "moves used"))
	banner.add_child(stats)
	banner.add_child(UI.label("Shortest valid route · %d moves
Unnecessary moves · %d
Invalid moves / failed submissions · %d
Planning time · %s" % [int(p.optimal), draft.route.size() - 1 - int(p.optimal), int(draft.errors), UI.clock_text(float(draft.elapsed))], "Body", true))
	banner.add_child(UI.label("Your score rewards completion and route efficiency. Time and invalid attempts are recorded separately.", "Small", true))
	content.add_child(UI.secondary("Hide shortest route" if show_solution else "Compare with a shortest route", func():
		show_solution = not show_solution
		_render()))
	if show_solution:
		_draw_board(true)
		var ordered := []
		for cell in RoutePlanner.solve(p):
			ordered.append("(%d,%d)" % [int(cell) / int(p.n) + 1, int(cell) % int(p.n) + 1])
		content.add_child(UI.label("Route order, shown as (row,column)
" + " → ".join(ordered), "Small", true))
	var actions := UI.hbox()
	actions.add_child(UI.secondary("Edit my route", func():
		draft.practice = true
		draft.result = false
		show_solution = false
		_save()
		_render()))
	actions.add_child(UI.secondary("New puzzle", _next_puzzle))
	content.add_child(actions)
	content.add_child(UI.primary("Done", go_back))

func go_back() -> void:
	_save()
	if not draft.is_empty() and draft.get("result", false) and not draft.get("practice", false):
		RoutePlanner.record_result(draft)
		draft.summary_seen = true
		_save()
		UI.go_to("res://ui/summary.tscn")
	else:
		UI.go_to(back_to)


func _next_puzzle() -> void:
	var wins: Dictionary = state.get("wins", {})
	if int(wins.get(str(stage), 0)) >= 2 and stage < 3:
		wins[str(stage)] = 0
		state.wins = wins
		_save()
		_select(stage + 1)
		if draft.get("result", false):
			_new()
			_render()
	else:
		_new()
		_render()


func _easier() -> void:
	_select(maxi(1, stage - 1))
	if draft.get("result", false):
		_new()
		_render()
