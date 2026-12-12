extends PresentationBase
## Generic presentation for response types choice / go_nogo / value-by-buttons:
## a StimulusView in the middle and option buttons below. Options come from the
## trial window (stimulus.options or input.options). Optional per-trial study
## phase (stimulus.study = [[a, b], ...], stimulus.study_ms) for pair learning.
## params: option_labels {id: label}, option_colors {id: hex}, columns (int), fast_feedback (bool)

signal _input_done

const GOOD := Color(0.30, 0.78, 0.42)
const BAD := Color(0.86, 0.32, 0.32)
const NEUTRAL := Color(0.22, 0.25, 0.33)
const HILITE := Color(0.96, 0.80, 0.22)

var params_: Dictionary = {}
var view: StimulusView
var status: Label
var options_box: GridContainer
var buttons: Dictionary = {}       # option id -> Button
var styles: Dictionary = {}        # option id -> StyleBoxFlat
var accepting := false
var chosen: Array = []
var first_us := 0
var timed_out := false
var generation := 0
var current_options: Array = []
var _hide_gen := 0


func setup(spec: TaskSpec, params: Dictionary) -> void:
	super.setup(spec, params)
	params_ = params
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)
	status = Label.new()
	status.custom_minimum_size = Vector2(0, 70)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 26)
	vbox.add_child(status)
	view = StimulusView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(0, 520)
	vbox.add_child(view)
	options_box = GridContainer.new()
	options_box.columns = int(params.get("columns", 2))
	options_box.add_theme_constant_override("h_separation", 12)
	options_box.add_theme_constant_override("v_separation", 12)
	options_box.custom_minimum_size = Vector2(0, 160)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_child(options_box)
	vbox.add_child(margin)


func _build_options(options: Array, labels: Dictionary, colors: Dictionary) -> void:
	if options == current_options and not buttons.is_empty():
		for id in buttons:
			buttons[id].text = str(labels.get(id, params_.get("option_labels", {}).get(id, id)))
		return
	for id in buttons:
		buttons[id].queue_free()
	buttons.clear()
	styles.clear()
	current_options = options.duplicate()
	var n := options.size()
	options_box.columns = clampi(int(params_.get("columns", 2 if n <= 4 else 3)), 1, maxi(1, n))
	options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for o in options:
		var id := str(o)
		var b := Button.new()
		b.text = str(labels.get(id, params_.get("option_labels", {}).get(id, id)))
		b.custom_minimum_size = Vector2(0, 96 if n <= 6 else 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 28 if n <= 6 else 22)
		var sb := StyleBoxFlat.new()
		var col = colors.get(id, params_.get("option_colors", {}).get(id, null))
		sb.bg_color = Settings.color_for(str(col), NEUTRAL) if col != null else NEUTRAL
		sb.set_corner_radius_all(16)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(_on_option.bind(id))
		options_box.add_child(b)
		buttons[id] = b
		styles[id] = sb


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	accepting = false
	_hide_gen += 1
	var hg := _hide_gen
	status.text = str(stimulus.get("status", ""))
	if stimulus.has("study"):
		status.text = "Remember these pairs"
		var study_ms := float(stimulus.get("study_ms", 1500))
		for pair in stimulus["study"]:
			view.show_stimulus({"kind": "text", "text": "%s   -   %s" % [str(pair[0]), str(pair[1])], "font_size": 72})
			await wait(study_ms / 1000.0)
			view.clear()
			await wait(0.2)
		status.text = ""
		await wait(0.4)
	var shown := stimulus.duplicate()
	for k in params_.get("stimulus_overrides", {}):
		shown[k] = params_["stimulus_overrides"][k]
	if int(shown.get("pre_delay_ms", 0)) > 0:
		view.clear()
		await wait(float(shown["pre_delay_ms"]) / 1000.0)
	view.show_stimulus(shown)
	var onset := await first_frame_us()
	var exposure := int(stimulus.get("exposure_ms", 0))
	if exposure > 0:
		get_tree().create_timer(exposure / 1000.0).timeout.connect(func(): if hg == _hide_gen: view.clear())
	return onset


func open_input(window: Dictionary) -> Dictionary:
	_build_options(window.get("options", []), window.get("option_labels", {}), window.get("option_colors", {}))
	chosen.clear()
	first_us = 0
	timed_out = false
	generation += 1
	var g := generation
	if int(window.get("open_after_ms", 0)) > 0:
		await wait(float(window["open_after_ms"]) / 1000.0)
	accepting = true
	var opened := Time.get_ticks_usec()
	get_tree().create_timer(float(window["timeout_ms"]) / 1000.0).timeout.connect(func():
		if g == generation and accepting:
			timed_out = true
			accepting = false
			_input_done.emit())
	await _input_done
	accepting = false
	return {"items": chosen.duplicate(), "timed_out": timed_out, "first_input_us": first_us, "opened_us": opened, "complete_us": Time.get_ticks_usec()}


func _on_option(id: String) -> void:
	if not accepting:
		return
	first_us = Time.get_ticks_usec()
	chosen = [id]
	accepting = false
	_input_done.emit()


func is_accepting() -> bool:
	return accepting


func sim_respond(items: Array) -> void:
	if items.is_empty():
		return
	_on_option(str(items[0]))


func show_feedback(result: Dictionary, _mode: String) -> void:
	var kind := str(result.get("kind", "none"))
	view.clear()
	if kind == "none":
		await wait(0.25)
		return
	var ok: bool = result["correct"]
	status.text = "Correct" if ok else ("Too slow" if result.get("response", []).is_empty() and str(result.get("expected", "")) != "none" else "Not quite")
	for id in result.get("response", []):
		if styles.has(str(id)):
			styles[str(id)].bg_color = GOOD if ok else BAD
	if kind == "correct_answer" and styles.has(str(result.get("expected", ""))):
		styles[str(result["expected"])].bg_color = HILITE
	await wait(0.35 if params_.get("fast_feedback", true) else 0.8)
	for id in styles:
		var col = params_.get("option_colors", {}).get(id, null)
		styles[id].bg_color = Settings.color_for(str(col), NEUTRAL) if col != null else NEUTRAL
	status.text = ""
