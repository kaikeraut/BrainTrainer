extends PresentationBase

signal finished(result: Dictionary)

var board: VBoxContainer
var grid: Control
var cards: Array[Button] = []
var deck: Array = []
var pairs: Label
var moves: Label
var title: Label
var detail: Label
var reset: Button
var first := -1
var found := 0
var turns := 0
var accepting := false
var locked := false
var opened := 0
var mismatch: Timer

func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	_trial_gen += 1
	if is_instance_valid(board):
		board.queue_free()
	deck = stimulus.deck.duplicate()
	board = UI.vbox(10)
	mismatch = Timer.new()
	mismatch.one_shot = true
	board.add_child(mismatch)
	add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var stats := UI.hbox(4)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 16, Color.TRANSPARENT, 0, 0, 10))
	panel.add_child(stats)
	board.add_child(panel)
	pairs = _stat(stats, "Pairs")
	pairs.add_theme_color_override("font_color", UIStyle.ACCENT)
	moves = _stat(stats, "Turns")
	_stat(stats, "Fewest possible").text = str(deck.size() >> 1)
	title = UI.label("", "Heading", false, HORIZONTAL_ALIGNMENT_CENTER)
	detail = UI.label("", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER)
	board.add_child(title)
	board.add_child(detail)
	grid = Control.new()
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_child(grid)
	cards.clear()
	for i in deck.size():
		var b := Button.new()
		b.pressed.connect(_tap.bind(i))
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var tick := UI.label("✓", "Body")
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.add_theme_color_override("font_color", UIStyle.ON_ACCENT)
		b.add_child(tick)
		tick.position.x = UIStyle.px(4)
		grid.add_child(b)
		cards.append(b)
	grid.resized.connect(_layout)
	reset = UI.button("New board", "GhostButton", 48, _reset)
	board.add_child(reset)
	_reset()
	return await first_frame_us()

func _layout() -> void:
	var cols := 3 if deck.size() <= 12 else 4
	var rows := ceili(float(deck.size()) / cols)
	var gap := UIStyle.px(7)
	var side := floorf(minf((grid.size.x - UIStyle.px(24) + gap) / cols, (grid.size.y + gap) / rows))
	var start := (grid.size - Vector2(cols, rows) * side + Vector2.ONE * gap) / 2
	for i in cards.size():
		var b := cards[i]
		b.size = Vector2.ONE * (side - gap)
		b.pivot_offset = b.size / 2
		b.position = start + Vector2(i % cols, floori(float(i) / cols)) * side

func _stat(row: Control, caption: String) -> Label:
	var col := UI.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var value := UI.label("", "Heading", false, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(value)
	col.add_child(UI.label(caption, "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
	return value

func _message(head: String, body: String) -> void:
	pairs.text = "%d / %d" % [found, deck.size() >> 1]
	moves.text = str(turns)
	title.text = head
	detail.text = body

func _reset() -> void:
	if accepting:
		if locked:
			return
		deck.shuffle()
	first = -1
	found = 0
	turns = 0
	locked = false
	reset.disabled = false
	for i in cards.size():
		_paint(i, false)
	_message("Find all the pairs", "Look closely. Some pictures are very similar." if deck.size() >= 16 else "Turn over two cards at a time.")

func _paint(i: int, up: bool, matched := false) -> void:
	var b := cards[i]
	b.disabled = up
	b.get_child(0).texture = load("res://ui/flip/%s.svg" % (str(deck[i]) if up else "back"))
	b.get_child(1).visible = matched
	var picture: TextureRect = b.get_child(0)
	var inset := 0.115 if up else 0.26
	picture.anchor_left = inset
	picture.anchor_top = inset
	picture.anchor_right = 1.0 - inset
	picture.anchor_bottom = 1.0 - inset
	var bg := Color("#b4f4e6") if matched else (Color("#fff8e7") if up else Color("#243757"))
	var box := UIStyle.box(bg, 12, UIStyle.ACCENT if matched else Color("#496389"), 2)
	for key in ["normal", "disabled", "hover", "pressed"]:
		b.add_theme_stylebox_override(key, box)

func _flip(i: int, up: bool) -> void:
	var b := cards[i]
	if Settings.reduced_motion():
		_paint(i, up)
		return
	var tween := b.create_tween()
	tween.tween_property(b, "scale:x", 0.0, 0.16)
	tween.tween_callback(_paint.bind(i, up))
	tween.tween_property(b, "scale:x", 1.0, 0.16)
	await tween.finished

func _tap(i: int) -> void:
	if not accepting or locked or cards[i].disabled or i == first:
		return
	var gen := _trial_gen
	locked = true
	reset.disabled = true
	await _flip(i, true)
	if gen != _trial_gen:
		return
	if first < 0:
		first = i
		_message("Find its match", "Turn over one more card.")
	else:
		turns += 1
		if deck[i] == deck[first]:
			found += 1
			_paint(first, true, true)
			_paint(i, true, true)
			_message("Pair found!", "Pick another card.")
			if found * 2 == deck.size():
				accepting = false
				reset.hide()
				var extra := turns - found
				_message("All pairs found!", "Perfect round" if extra == 0 else ("1 extra turn" if extra == 1 else "%d extra turns" % extra))
				finished.emit({"items": ["complete"], "turns": turns, "opened_us": opened, "first_input_us": Time.get_ticks_usec()})
				return
		else:
			_message("Try again", "Remember where these two pictures are.")
			mismatch.start(1.15)
			await mismatch.timeout
			if gen != _trial_gen:
				return
			_flip(first, false)
			await _flip(i, false)
			if gen != _trial_gen:
				return
			_message("Find all the pairs", "Turn over two cards at a time.")
		first = -1
	locked = false
	reset.disabled = false

func open_input(_window: Dictionary) -> Dictionary:
	opened = Time.get_ticks_usec()
	accepting = true
	return await finished

func cancel_trial() -> void:
	super.cancel_trial()
	if is_instance_valid(mismatch) and not mismatch.is_stopped():
		mismatch.stop()
		mismatch.timeout.emit()
	if accepting:
		accepting = false
		finished.emit({})

func is_accepting() -> bool:
	return accepting and not locked

func sim_respond(items: Array) -> void:
	if accepting:
		accepting = false
		finished.emit({"items": items, "turns": deck.size() >> 1, "first_input_us": Time.get_ticks_usec()})

func show_feedback(result: Dictionary, _mode: String) -> void:
	detail.text = "Score %d / 1,000 · %s" % [roundi(1000 * float(result.credit)), detail.text]

func _round_page(_info: Dictionary, _eyebrow_text: String) -> void:
	_ensure_ui()
	_clear_body()
	board.custom_minimum_size.y = maxf(UIStyle.px(390), size.y - UIStyle.px(175))
	board.reparent(_overlay_body, false)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func show_completion(summary: Dictionary) -> void:
	_ensure_ui()
	_clear_body()
	_add(_game_line())
	if int(summary.trials) == 0:
		_add(UI.label("Time is up", "Title"))
		_add(UI.label("No board finished. Your score stays the same.", "Body", true))
	else:
		_add(UI.label("Score %d / 1,000" % int(summary.play_score), "Title"))
		_add(UI.label("%d pairs in %d turns" % [summary.pairs, summary.turns], "Body"))
		_add(UI.label("Fewest possible turns: %d" % summary.pairs, "Muted"))
		_add_difficulty_card(TaskRunner.describe_changes(spec_ref, summary.start_difficulty, summary.end_difficulty))
	await _await_button(str(context.get("next_label", "Next game")))
