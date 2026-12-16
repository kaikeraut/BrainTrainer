extends PresentationBase
## Generic presentation for response types choice / go_nogo / value-by-buttons:
## a StimulusView in the middle and option tiles below (frame 05). Options come
## from the trial window (stimulus.options or input.options). Optional per-trial
## study phase (stimulus.study = [[a, b], ...], stimulus.study_ms) for pair learning.
## params: option_labels {id: label}, option_colors {id: colour id or hex}, columns (int),
## fast_feedback (bool), commission_text (chip text after a response on a no-go trial),
## example {text, color, caption} (a sample stimulus shown under the instructions)

signal _input_done

const NEUTRAL := UIStyle.SURFACE_HI
const PREVIEW_KINDS := ["symbol_code", "arrows"]   # renderers that show the new key or row before the item (round 8)

var params_: Dictionary = {}
var view: StimulusView
var status: Label
var hint: Label
var options_box: GridContainer
var buttons: Dictionary = {}       # option id -> Button
var styles: Dictionary = {}        # option id -> StyleBoxFlat
var base_border: Dictionary = {}   # option id -> [colour, left, top, right, bottom]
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
	var vbox := UI.vbox(10)
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(vbox)
	hint = make_hint()
	vbox.add_child(hint)
	var top := Control.new()
	top.custom_minimum_size = Vector2(0, UIStyle.px(44))
	vbox.add_child(top)
	status = UI.label("", "Heading", false, HORIZONTAL_ALIGNMENT_CENTER)
	status.set_anchors_preset(Control.PRESET_FULL_RECT)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(status)
	var chip_center := CenterContainer.new()
	chip_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	chip_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_center.add_child(make_feedback_chip())
	top.add_child(chip_center)
	view = StimulusView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(0, 460)
	vbox.add_child(view)
	vbox.add_child(make_trial_bar())
	options_box = GridContainer.new()
	options_box.columns = int(params.get("columns", 2))
	options_box.add_theme_constant_override("h_separation", UIStyle.px(12))
	options_box.add_theme_constant_override("v_separation", UIStyle.px(12))
	options_box.custom_minimum_size = Vector2(0, 160)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", UIStyle.px(16))
	margin.add_theme_constant_override("margin_right", UIStyle.px(16))
	margin.add_theme_constant_override("margin_top", UIStyle.px(8))
	margin.add_theme_constant_override("margin_bottom", UIStyle.px(16))
	margin.add_child(options_box)
	vbox.add_child(margin)


func instruction_extra() -> Control:
	## params.example: one sample stimulus with what to do (13 Dec: Stroop shows a
	## grey word marked "Grey: don't tap").
	var ex: Dictionary = params_.get("example", {})
	if ex.is_empty():
		return null
	var p := PanelContainer.new()
	p.theme_type_variation = "Card"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UI.hbox(18)
	p.add_child(row)
	var w := UI.label(str(ex.get("text", "")), "Title")
	w.add_theme_font_override("font", UIStyle.bold_font())
	w.add_theme_font_size_override("font_size", UIStyle.px(30))
	w.add_theme_color_override("font_color", Settings.color_for(str(ex.get("color", "")), UIStyle.TEXT))
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(w)
	var c := UI.label(str(ex.get("caption", "")), "Subheading", true)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(c)
	return p


func _label_for(id: String, labels: Dictionary) -> String:
	return str(labels.get(id, params_.get("option_labels", {}).get(id, id)))


func _build_options(options: Array, labels: Dictionary, colors: Dictionary) -> void:
	if options == current_options and not buttons.is_empty():
		for id in buttons:
			buttons[id].text = _label_for(id, labels)
		return
	for id in buttons:
		buttons[id].queue_free()
	buttons.clear()
	styles.clear()
	base_border.clear()
	current_options = options.duplicate()
	var n := options.size()
	options_box.columns = clampi(int(params_.get("columns", 2 if n <= 4 else 3)), 1, maxi(1, n))
	options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for o in options:
		var id := str(o)
		var b := Button.new()
		b.text = _label_for(id, labels)
		b.custom_minimum_size = Vector2(0, UIStyle.px(84 if n <= 6 else 64))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.add_theme_font_override("font", UIStyle.bold_font())
		b.add_theme_font_size_override("font_size", UIStyle.px(20 if n <= 6 else 18))
		var col = colors.get(id, params_.get("option_colors", {}).get(id, null))
		var bg: Color = Settings.color_for(str(col), NEUTRAL) if col != null else NEUTRAL
		var sb := tile_style(bg)
		if col == null:
			sb.border_color = UIStyle.BORDER
			sb.set_border_width_all(2)
			sb.border_width_bottom = UIStyle.px(3)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		var fg := text_on(bg)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			b.add_theme_color_override(st, fg)
		answer_on_touch(b, _on_option.bind(id))   # at touch-down, any finger (round 8)
		options_box.add_child(b)
		buttons[id] = b
		styles[id] = sb
		base_border[id] = [sb.border_color, sb.border_width_left, sb.border_width_top, sb.border_width_right, sb.border_width_bottom]


func cancel_trial() -> void:
	super.cancel_trial()
	_hide_gen += 1
	view.clear()
	view.modulate.a = 1.0
	status.text = ""
	_reset_marks()
	if accepting:
		accepting = false
		timed_out = true
		_input_done.emit()


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	accepting = false
	_hide_gen += 1
	var hg := _hide_gen
	var tg := _trial_gen
	hide_chip()
	view.modulate.a = 1.0
	status.text = str(stimulus.get("status", ""))
	if stimulus.has("study"):
		status.text = "Remember these pairs"
		var study_ms := float(stimulus.get("study_ms", 1500))
		for pair in stimulus["study"]:
			view.show_stimulus({"kind": "text", "text": "%s   -   %s" % [str(pair[0]), str(pair[1])], "font_size": 72})
			await wait(study_ms / 1000.0)
			if tg != _trial_gen:
				return 0
			view.clear()
			await wait(0.2)
			if tg != _trial_gen:
				return 0
		status.text = ""
		await wait(0.4)
		if tg != _trial_gen:
			return 0
	var shown := stimulus.duplicate()
	for k in params_.get("stimulus_overrides", {}):
		shown[k] = params_["stimulus_overrides"][k]
	if int(shown.get("pre_delay_ms", 0)) > 0:
		view.clear()
		await wait(float(shown["pre_delay_ms"]) / 1000.0)
		if tg != _trial_gen:
			return 0
	view.show_stimulus(shown)
	var onset := await first_frame_us()
	var exposure := int(stimulus.get("exposure_ms", 0))
	if exposure > 0:
		get_tree().create_timer(exposure / 1000.0).timeout.connect(func(): if hg == _hide_gen: view.clear())
	return onset


func show_new_look(stimulus: Dictionary, look: Dictionary) -> void:
	## Round 8 (15 Dec, mockups 8 and 9): the buttons move to their new places now, not
	## together with the item, and a new button has a ring. Symbol Coding shows the new
	## key, Flanker grey dots where the arrows will go; otherwise the middle stays empty.
	var tg := _trial_gen
	accepting = false
	_hide_gen += 1
	stop_trial_bar()
	status.text = ""
	view.modulate.a = 1.0
	var opts: Array = stimulus.get("options", [])
	var added: Array = look.get("added", [])
	if (spec_ref.data["input"] as Dictionary).has("options") and not opts.is_empty() and opts != current_options:
		_build_options(opts, {}, {})
	for id in added:
		_mark(str(id), UIStyle.ACCENT)
	if str(stimulus.get("kind", "")) in PREVIEW_KINDS:
		var pv := stimulus.duplicate()
		pv["preview"] = true
		pv["ring"] = added
		view.show_stimulus(pv)
	else:
		view.clear()
	var dot: Variant = null
	if added.size() == 1 and params_.get("option_colors", {}).has(str(added[0])):
		dot = Settings.color_for(str(params_["option_colors"][str(added[0])]), UIStyle.ACCENT)
	show_look_chip(str(look.get("text", "")), dot)
	await wait(NEW_LOOK_S)
	if tg != _trial_gen:
		return   # cancel_trial() already reset the card
	_reset_marks()
	hide_chip()
	view.clear()


func open_input(window: Dictionary) -> Dictionary:
	_build_options(window.get("options", []), window.get("option_labels", {}), window.get("option_colors", {}))
	chosen.clear()
	first_us = 0
	timed_out = false
	generation += 1
	var g := generation
	var tg := _trial_gen
	if int(window.get("open_after_ms", 0)) > 0:
		await wait(float(window["open_after_ms"]) / 1000.0)
		if tg != _trial_gen:
			return {"items": [], "timed_out": true, "first_input_us": 0, "opened_us": Time.get_ticks_usec(), "complete_us": Time.get_ticks_usec()}
	accepting = true
	var opened := Time.get_ticks_usec()
	start_trial_bar(float(window["timeout_ms"]))
	get_tree().create_timer(float(window["timeout_ms"]) / 1000.0).timeout.connect(func():
		if g == generation and accepting:
			timed_out = true
			accepting = false
			_input_done.emit())
	await _input_done
	accepting = false
	stop_trial_bar()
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


func _mark(id: String, c: Color) -> void:
	if styles.has(id):
		styles[id].border_color = c
		styles[id].set_border_width_all(UIStyle.px(4))
		buttons[id].modulate.a = 1.0


func _reset_marks() -> void:
	for id in styles:
		var sb: StyleBoxFlat = styles[id]
		var bb: Array = base_border[id]
		sb.border_color = bb[0]
		sb.border_width_left = bb[1]
		sb.border_width_top = bb[2]
		sb.border_width_right = bb[3]
		sb.border_width_bottom = bb[4]
		buttons[id].modulate.a = 1.0


func show_feedback(result: Dictionary, _mode: String) -> void:
	var kind := str(result.get("kind", "none"))
	if kind == "none":
		view.clear()
		await wait(0.25)
		return
	var tg := _trial_gen
	view.modulate.a = 0.5
	var ok: bool = result["correct"]
	var fb := feedback_text(result)
	if str(result.get("error_type", "")) == "commission" and params_.has("commission_text"):
		fb = ["wrong", str(params_["commission_text"])]   # 13 Dec: say why, e.g. "Grey: don't tap"
	status.text = ""
	show_chip(fb[0], fb[1])
	for id in buttons:
		buttons[id].modulate.a = 0.35
	for id in result.get("response", []):
		_mark(str(id), UIStyle.TEXT if ok else UIStyle.ERROR)
	if kind == "correct_answer" and not ok:
		_mark(str(result.get("expected", "")), UIStyle.SUCCESS)
	await wait(0.45 if params_.get("fast_feedback", true) else 0.9)
	if tg != _trial_gen:
		return   # cancel_trial() already reset the card
	_reset_marks()
	view.clear()
	view.modulate.a = 1.0
	hide_chip()
