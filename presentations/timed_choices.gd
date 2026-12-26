extends PresentationBase

signal submitted(response: Dictionary)
signal feedback_done

enum Phase { IDLE, LOOK, ANSWER, FEEDBACK }

var phase := Phase.IDLE
var paused := false
var remaining := 0.0
var limit := 0.0
var opened_us := 0
var trial: Dictionary
var selections := []
var panel: VBoxContainer
var heading: Label
var progress_label: Label
var clock: UIBar
var prompt: Label
var gap: Label
var choices: GridContainer
var notice: Label
var dots: Control
var stage_label := ""


class DotField extends Control:
	var centers: Array

	func _init(points: Array) -> void:
		centers = points
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		custom_minimum_size.y = UIStyle.px(150)
		resized.connect(queue_redraw)

	func _draw() -> void:
		var scale_factor := minf(size.x / 600.0, size.y / 500.0)
		var offset := (size - Vector2(600, 500) * scale_factor) / 2
		for point in centers:
			draw_circle(offset + point * scale_factor, 11 * scale_factor, UIStyle.ACCENT, true, -1, true)


func instruction_extra() -> Control:
	var example := UI.vbox(8)
	match spec_ref.id:
		"vocabulary":
			example.add_child(UI.label("Happy", "Title", true, HORIZONTAL_ALIGNMENT_CENTER))
			example.add_child(UI.label("✓ Glad", "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER))
		"analogical_reasoning":
			_pair_row(example, "Bird", "Nest")
			_pair_row(example, "Bee", "Hive", true)
		"group_it":
			example.add_child(UI.label("Mango", "Title", true, HORIZONTAL_ALIGNMENT_CENTER))
			example.add_child(UI.label("✓ Fruit", "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER))
		"number_patterns":
			example.add_child(UI.label("2   4   6   8   ?", "Title", true, HORIZONTAL_ALIGNMENT_CENTER))
			example.add_child(UI.label("10 · Add 2 each time", "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER))
		"number_estimation":
			var rng := RandomNumberGenerator.new()
			rng.seed = 18
			example.add_child(DotField.new(preload("res://engine/generators/number_estimation.gd").scatter(18, rng)))
			example.add_child(UI.label("Example · 18 dots", "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER))
			var level: Array = preload("res://engine/generators/number_estimation.gd").LEVELS[int(context.get("stage", 1)) - 1]
			example.add_child(UI.label("%d–%d dots · %s seconds to look" % [level[0], level[1], str(level[2] / 1000.0)], "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
	return example


func _pair_row(parent: Control, left: String, right: String, highlight := false) -> Label:
	var row := UI.hbox(6)
	parent.add_child(row)
	var word: Label
	for i in 2:
		if i == 1:
			var arrow := UI.label("→", "Subheading")
			arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			arrow.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			row.add_child(arrow)
		var marked := highlight and i == 1
		var frame := PanelContainer.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_theme_stylebox_override("panel", UIStyle.box(Color("#123734") if marked else UIStyle.SURFACE_HI, 12, UIStyle.ACCENT if marked else UIStyle.BORDER, 1, 4, 9))
		row.add_child(frame)
		word = UI.label(right if i else left, "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER)
		word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		word.add_theme_font_size_override("font_size", UIStyle.px(16))
		if marked:
			word.add_theme_color_override("font_color", UIStyle.ACCENT)
		frame.add_child(word)
	return word


func present(stimulus: Dictionary, difficulty: Dictionary) -> int:
	if is_instance_valid(panel):
		remove_child(panel)
		panel.queue_free()
	trial = stimulus
	selections = []
	stage_label = "Stage %d / %d" % [difficulty.stage, spec_ref.dims().stage.max]
	panel = UI.vbox(10)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var hud := UI.card(panel, "Card", 8)
	heading = UI.label("", "Subheading", true)
	progress_label = UI.label("", "Muted", true)
	clock = make_trial_bar()
	clock.modulate.a = 1.0
	clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud.add_child(heading)
	hud.add_child(progress_label)
	hud.add_child(clock)
	dots = DotField.new(trial.get("dots", []))
	panel.add_child(dots)
	if trial.kind == "pattern":
		_add_sequence()
	elif trial.kind == "analogy":
		var pairs := UI.vbox(10)
		pairs.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
		panel.add_child(pairs)
		_pair_row(pairs, trial.example[0], trial.example[1])
		gap = _pair_row(pairs, trial.prompt, "?", true)
	else:
		prompt = UI.label(trial.prompt, "Title", true, HORIZONTAL_ALIGNMENT_CENTER)
		prompt.add_theme_font_size_override("font_size", UIStyle.px(18 if trial.kind == "recall" else 25))
		prompt.size_flags_vertical = Control.SIZE_EXPAND_FILL
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		panel.add_child(prompt)
	choices = GridContainer.new()
	choices.columns = 2
	choices.layout_direction = Control.LAYOUT_DIRECTION_RTL if Settings.left_handed() else Control.LAYOUT_DIRECTION_LTR
	if trial.kind == "recall":
		choices.columns = 3 if trial.options.size() <= 9 else 4
	choices.add_theme_constant_override("h_separation", UIStyle.px(6))
	choices.add_theme_constant_override("v_separation", UIStyle.px(6))
	panel.add_child(choices)
	for option in trial.options:
		var tile := UI.secondary(str(option), _choose.bind(option), 45 if trial.kind == "recall" else 52)
		tile.add_theme_font_size_override("font_size", UIStyle.px(14 if trial.kind == "recall" else 18))
		if trial.kind == "recall":
			for state in ["normal", "hover", "pressed", "hover_pressed"]:
				var fill := UIStyle.SURFACE if state == "normal" else UIStyle.SURFACE_HI
				tile.add_theme_stylebox_override(state, UIStyle.box(fill, 12, UIStyle.BORDER, 2, 2, 4))
		else:
			tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tile.focus_mode = Control.FOCUS_ALL
		if trial.kind in ["word", "analogy"]:
			var font_size := 16 if str(option).length() <= 12 else 14
			tile.add_theme_font_size_override("font_size", UIStyle.px(font_size))
			for state in ["normal", "hover", "pressed", "hover_pressed"]:
				var fill := UIStyle.SURFACE if state == "normal" else UIStyle.SURFACE_HI
				tile.add_theme_stylebox_override(state, UIStyle.box(fill, 16, UIStyle.BORDER, 2, 3, 6))
		choices.add_child(tile)
	notice = UI.label("", "Body", true, HORIZONTAL_ALIGNMENT_CENTER)
	notice.custom_minimum_size.y = UIStyle.px(50)
	panel.add_child(notice)
	if trial.kind != "estimate":
		panel.add_spacer(false)
	panel.visible = not paused
	_set_view(trial.kind == "estimate")
	phase = Phase.IDLE
	return await first_frame_us()


func _add_sequence() -> void:
	var sequence := HFlowContainer.new()
	sequence.alignment = FlowContainer.ALIGNMENT_CENTER
	sequence.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	sequence.add_theme_constant_override("h_separation", UIStyle.px(7))
	for value in trial.prompt.split(" ", false):
		var token := UI.label(value, "Title", false, HORIZONTAL_ALIGNMENT_CENTER)
		token.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		token.add_theme_font_size_override("font_size", UIStyle.px(22))
		var blank: bool = value == "?"
		var border := UIStyle.ACCENT if blank else UIStyle.BORDER
		var frame := PanelContainer.new()
		frame.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 10, border, 1, 8, 8))
		if blank:
			gap = token
			token.add_theme_color_override("font_color", UIStyle.ACCENT)
		frame.add_child(token)
		sequence.add_child(frame)
	panel.add_child(sequence)


func open_input(_window: Dictionary) -> Dictionary:
	_set_view(trial.kind == "estimate")
	return await submitted


func _set_view(look: bool) -> void:
	phase = Phase.LOOK if look else Phase.ANSWER
	dots.visible = look
	choices.visible = not look
	if trial.kind not in ["pattern", "analogy"]:
		prompt.visible = not look
	limit = float(trial.exposure_ms if look else trial.timeout_ms) / 1000.0
	remaining = limit
	opened_us = Time.get_ticks_usec()
	_update_clock()


func _update_clock() -> void:
	heading.text = "Look · %.1f s" % remaining if phase == Phase.LOOK else "%s · %s" % [trial.label, UI.clock_text(remaining)]
	progress_label.text = stage_label
	if trial.kind == "recall":
		progress_label.text += " · %d/%d selected" % [selections.size(), trial.expected.size()]
	clock.set_value(remaining / limit)


func _process(delta: float) -> void:
	if not context.get("session_clock", false):
		advance_clock(delta)


func advance_clock(delta: float) -> void:
	if paused or phase == Phase.IDLE:
		return
	remaining = maxf(0, remaining - delta)
	if remaining > 0:
		if phase != Phase.FEEDBACK:
			_update_clock()
		return
	match phase:
		Phase.LOOK:
			_set_view(false)
		Phase.ANSWER:
			_submit([])
		Phase.FEEDBACK:
			phase = Phase.IDLE
			feedback_done.emit()


func _choose(option: Variant) -> void:
	if not is_accepting() or selections.has(option):
		return
	if trial.kind == "recall" and trial.expected.has(option):
		selections.append(option)
		_mark(option, true)
		_update_clock()
		if selections.size() == trial.expected.size():
			_submit(selections)
	else:
		_submit([option])


func _submit(items: Array) -> void:
	phase = Phase.IDLE
	submitted.emit({"items":items, "timed_out":items.is_empty(), "opened_us":opened_us,
		"first_input_us":0 if items.is_empty() else Time.get_ticks_usec()})


func _mark(option: Variant, correct: bool) -> void:
	var tile: Button = choices.get_child(trial.options.find(option))
	var fill := Color("#12483f") if correct else Color("#572939")
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		tile.add_theme_stylebox_override(state, UIStyle.box(fill, 12, UIStyle.ACCENT if correct else UIStyle.ERROR, 2))
	if trial.kind == "recall":
		tile.add_theme_font_size_override("font_size", UIStyle.px(12))
	tile.text = ("✓ " if correct else "× ") + str(option)


func show_feedback(result: Dictionary, _mode: String) -> void:
	phase = Phase.FEEDBACK
	remaining = 0.85 if result.correct else (3.0 if trial.kind in ["pattern", "word", "analogy"] else 2.0)
	clock.hide()
	if trial.kind in ["word", "analogy"]:
		progress_label.text = trial.label
	var missed: bool = result.response.is_empty()
	heading.text = "Time’s up" if missed else ("Correct" if result.correct else "Incorrect")
	if not missed and not result.correct:
		_mark(result.response[0], false)
	if trial.kind == "recall":
		for word in trial.expected:
			_mark(word, true)
		notice.text = "All words found" if result.correct else "The words you saw are marked ✓."
	else:
		_mark(trial.expected, true)
		match trial.kind:
			"sort":
				notice.text = "%s belongs to %s." % [trial.prompt, trial.expected]
			"word", "analogy":
				if trial.kind == "analogy":
					gap.text = trial.expected
				if not result.correct:
					notice.text = trial.rule
			"pattern":
				gap.text = str(trial.expected)
				notice.text = trial.rule
			"estimate":
				notice.text = "Actual %d" % trial.expected
				if not missed:
					var chosen := int(result.response[0])
					notice.text += " · You chose %d · Difference %d" % [chosen, absi(chosen - int(trial.expected))]
	await feedback_done


func set_trial_paused(value: bool) -> void:
	paused = value
	if is_instance_valid(panel):
		panel.visible = not paused


func cancel_trial() -> void:
	super.cancel_trial()
	phase = Phase.IDLE
	if is_instance_valid(panel):
		panel.hide()
	submitted.emit({})
	feedback_done.emit()


func is_accepting() -> bool:
	return phase == Phase.ANSWER and not paused


func sim_respond(items: Array) -> void:
	for item in items:
		_choose(item)


func show_completion(summary: Dictionary) -> void:
	if is_instance_valid(panel):
		panel.hide()
	await show_stage_results(summary)
