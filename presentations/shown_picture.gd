extends PresentationBase

signal answered_picture(response: Dictionary)
signal feedback_done

enum Phase { IDLE, STUDY, SHUFFLE, ANSWER, FEEDBACK }

const LIMIT := 15.0
const CREAM := Color("#fcf1da")
const NAMES := ["Strawberry","Lemon","Cherries","Blueberry","Orange","Watermelon","Banana","Green apple","Pear","Purple grapes","Pineapple","Peach","Coconut","Kiwi","Mango","Dragon fruit","Pomegranate","Avocado","Fig","Papaya","Starfruit","Raspberry","Red currants","Cantaloupe"]

var phase := Phase.IDLE
var remaining := 0.0
var paused := false
var practice := false
var shown: Array
var tiles: Array
var targets: Array
var picks: Array
var wrong_index := -1
var find_new := false
var opened_us := 0
var stage := 1
var panel: VBoxContainer
var heading: Label
var detail: Label
var clock: UIBar
var board: GridContainer
var ready_button: Button
var area: CenterContainer
var picture_feedback := ""


func instruction_extra() -> Control:
	if spec_ref.id != "missing_picture":
		return null
	var example := UI.vbox(6)
	for step in [["Remember these", [0, 3]], ["The watermelon is new", [0, 3, 5, 0]]]:
		example.add_child(UI.label(step[0], "Muted"))
		var row := UI.hbox(6)
		example.add_child(row)
		for id in step[1]:
			var card := PanelContainer.new()
			var fill := Color("#b4f4e6") if id == 5 else CREAM
			card.add_theme_stylebox_override("panel", UIStyle.box(fill, 10))
			var image := TextureRect.new()
			image.texture = load("res://ui/shown_picture/%d.svg" % id)
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.custom_minimum_size = Vector2.ONE * UIStyle.px(54)
			card.add_child(image)
			row.add_child(card)
	return example


func present(stimulus: Dictionary, difficulty: Dictionary) -> int:
	if is_instance_valid(panel):
		remove_child(panel)
		panel.queue_free()
	stage = int(difficulty.get("stage", 1))
	shown = stimulus.shown
	tiles = stimulus.tiles
	targets = stimulus.accepted
	picks = []
	wrong_index = -1
	find_new = spec_ref.id == "missing_picture"
	practice = false
	panel = UI.vbox(8)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var status := UI.card(panel, "Card", 9)
	var status_content := UI.vbox(4)
	status.add_child(status_content)
	heading = UI.label("", "Heading", true)
	heading.add_theme_font_size_override("font_size", UIStyle.px(18))
	heading.add_theme_font_override("font", UIStyle.bold_font())
	detail = UI.label("", "Muted")
	detail.add_theme_font_size_override("font_size", UIStyle.px(14))
	clock = make_trial_bar()
	clock.modulate.a = 1.0
	clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for control in [heading, detail, clock]:
		status_content.add_child(control)
	area = CenterContainer.new()
	area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board = GridContainer.new()
	board.add_theme_constant_override("h_separation", UIStyle.px(5))
	board.add_theme_constant_override("v_separation", UIStyle.px(5))
	area.add_child(board)
	area.resized.connect(_size_tiles)
	ready_button = Button.new()
	ready_button.text = "Ready"
	ready_button.custom_minimum_size.y = UIStyle.px(44)
	ready_button.pressed.connect(_begin_shuffle)
	for control in [area, ready_button]:
		panel.add_child(control)
	phase = Phase.STUDY
	remaining = LIMIT
	_render()
	return await first_frame_us()


func open_input(_window: Dictionary) -> Dictionary:
	return await answered_picture


func _process(delta: float) -> void:
	if not context.get("session_clock", false):
		advance_clock(delta)


func advance_clock(delta: float) -> void:
	if paused or phase == Phase.IDLE:
		return
	remaining -= delta
	_update_time()
	if remaining > 0.0:
		return
	match phase:
		Phase.STUDY:
			practice = true
			phase = Phase.IDLE
			answered_picture.emit({"items": [], "timed_out": true})
		Phase.SHUFFLE:
			phase = Phase.ANSWER
			remaining = LIMIT
			opened_us = Time.get_ticks_usec()
			_render()
		Phase.ANSWER:
			_finish_answer([])
		Phase.FEEDBACK:
			phase = Phase.IDLE
			feedback_done.emit()


func _begin_shuffle() -> void:
	if paused or (phase != Phase.STUDY and not practice):
		return
	phase = Phase.SHUFFLE
	remaining = 0.45
	_render()


func _choose(index: int) -> void:
	if index < 0:
		return
	var id := int(tiles[index])
	if phase != Phase.ANSWER or paused or picks.has(id):
		return
	if not targets.has(id):
		wrong_index = index
		_finish_answer([id])
		return
	picks.append(id)
	if picks.size() == targets.size():
		_finish_answer(picks)
	else:
		_update_time()
		_mark_tiles()


func _finish_answer(items: Array) -> void:
	phase = Phase.IDLE
	answered_picture.emit({
		"items": items, "timed_out": items.is_empty(),
		"first_input_us": Time.get_ticks_usec() if not items.is_empty() else 0,
		"opened_us": opened_us,
	})


func show_feedback(result: Dictionary, _mode: String) -> void:
	if practice:
		_begin_shuffle()
		await answered_picture
		if not practice:
			return
		picture_feedback = "Practice complete · timeout already counted"
	elif result.correct:
		picture_feedback = "Correct"
	elif wrong_index >= 0:
		picture_feedback = "Wrong picture"
	else:
		picture_feedback = "Answer timed out"
	phase = Phase.FEEDBACK
	remaining = 1.0
	_render()
	await feedback_done


func set_trial_paused(value: bool) -> void:
	paused = value
	if is_instance_valid(panel):
		panel.visible = not paused


func cancel_trial() -> void:
	super.cancel_trial()
	phase = Phase.IDLE
	practice = false
	if is_instance_valid(panel):
		panel.hide()
	answered_picture.emit({})
	feedback_done.emit()


func is_accepting() -> bool:
	return phase == Phase.ANSWER and not paused


func sim_respond(items: Array) -> void:
	for id in items:
		if not is_accepting():
			break
		_choose(tiles.find(int(id)))


func _render() -> void:
	for child in board.get_children():
		board.remove_child(child)
		child.queue_free()
	ready_button.visible = phase == Phase.STUDY
	clock.visible = phase in [Phase.STUDY, Phase.ANSWER]
	var pictures := shown if phase == Phase.STUDY else tiles
	board.columns = 2 if pictures.size() == 4 else (3 if pictures.size() <= 9 else 4)
	if find_new:
		board.columns = [2, 3, 4, 3, 3, 4][stage - 1]
	if phase == Phase.STUDY:
		board.columns = mini(shown.size(), 3) if shown.size() <= 6 else 4
	if phase in [Phase.STUDY, Phase.ANSWER, Phase.FEEDBACK]:
		for id in pictures:
			var tile := Button.new()
			tile.set_meta("picture", id)
			tile.tooltip_text = NAMES[id]
			tile.disabled = phase != Phase.ANSWER
			tile.pressed.connect(_choose.bind(board.get_child_count()))
			var image := TextureRect.new()
			image.texture = load("res://ui/shown_picture/%d.svg" % id)
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(image)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
			board.add_child(tile)
	_mark_tiles()
	_update_time()
	_size_tiles.call_deferred()


func _mark_tiles() -> void:
	for tile in board.get_children():
		var id := int(tile.get_meta("picture"))
		var mark := picks.has(id) or (phase == Phase.FEEDBACK and targets.has(id))
		var wrong := phase == Phase.FEEDBACK and wrong_index == tile.get_index()
		var fill := Color("#ffc3c9") if wrong else (Color("#b4f4e6") if mark else CREAM)
		var border := Color("#ed5565") if wrong else (Color("#5eead4") if mark else Color("#ffda93"))
		for state in ["normal", "hover", "pressed", "disabled"]:
			tile.add_theme_stylebox_override(state, UIStyle.box(fill, 10, border, 2))
		var badge: Label = tile.get_node_or_null("Mark")
		if badge == null:
			badge = Label.new()
			badge.name = "Mark"
			badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge.add_theme_color_override("font_color", Color("#163a35"))
			tile.add_child(badge)
			badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			badge.position.x -= UIStyle.px(16)
		badge.text = "×" if wrong else ("✓" if mark else "")


func _size_tiles() -> void:
	var count := board.get_child_count()
	if count == 0:
		return
	var rows := ceili(float(count) / board.columns)
	var gap := UIStyle.px(5)
	var width := (area.size.x - gap * (board.columns - 1)) / board.columns
	var height := (area.size.y - gap * (rows - 1)) / rows
	var side := maxf(24, minf(minf(width, height * 1.18), UIStyle.px(90)))
	for tile in board.get_children():
		tile.custom_minimum_size = Vector2(floorf(side), floorf(side / 1.18))


func _update_time() -> void:
	var label := ""
	match phase:
		Phase.STUDY: label = "Memorize"
		Phase.ANSWER: label = "Answer · Practice only" if practice else "Answer"
		Phase.SHUFFLE: label = "Shuffling…"
		Phase.FEEDBACK: label = picture_feedback
	if phase in [Phase.STUDY, Phase.ANSWER]:
		label += "  " + UI.clock_text(maxf(remaining, 0.0))
		clock.set_value(clampf(remaining / LIMIT, 0.0, 1.0))
	heading.text = label
	detail.text = "Stage %d / %d" % [stage, 6 if find_new else 9]
	if phase == Phase.ANSWER:
		var progress := "%d/%d selected" % [picks.size(), targets.size()]
		if find_new:
			progress = "New pictures: " + progress
		detail.text += "   \u00b7   " + progress


func show_completion(summary: Dictionary) -> void:
	if is_instance_valid(panel):
		panel.hide()
	_ensure_ui()
	_clear_body()
	_add(_game_line())
	_add(UI.label("Time’s up" if summary.get("out_of_time", false) else "Game complete", "Title"))
	_add(UI.label("Correct: %d" % int(summary.get("correct_questions", 0))))
	_add(UI.label("Wrong: %d" % int(summary.get("wrong_questions", 0))))
	_add(UI.label("Of which timed out: %d" % int(summary.get("timeouts", 0))))
	_add(UI.label("Highest stage reached: %d" % int(summary.get("highest_stage", 1))))
	await _await_button(str(context.get("next_label", "See summary")))
