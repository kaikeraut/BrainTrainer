extends PresentationBase
## Generic presentation for response types set / go_nogo in continuous streams
## (n-back, vigilance, dual task): the stimulus appears, the input window stays
## open for the whole window, and the player may press any subset of the keys.
## params: option_labels {id: label}

signal _input_done

const NEUTRAL := UIStyle.SURFACE_HI
const PRESSED := Color("#2B4C7E")
const RIGHT_BG := Color("#0F2E26")

var params_: Dictionary = {}
var view: StimulusView
var status: Label
var hint: Label
var keys_box: HBoxContainer
var buttons: Dictionary = {}
var styles: Dictionary = {}
var accepting := false
var pressed_keys: Array = []
var first_us := 0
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
	keys_box = HBoxContainer.new()
	keys_box.layout_direction = Control.LAYOUT_DIRECTION_RTL if Settings.left_handed() else Control.LAYOUT_DIRECTION_LTR
	keys_box.add_theme_constant_override("separation", UIStyle.px(12))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", UIStyle.px(16))
	margin.add_theme_constant_override("margin_right", UIStyle.px(16))
	margin.add_theme_constant_override("margin_top", UIStyle.px(8))
	margin.add_theme_constant_override("margin_bottom", UIStyle.px(16))
	margin.add_child(keys_box)
	vbox.add_child(margin)


func _set_key(id: String, bg: Color, border: Color) -> void:
	var sb: StyleBoxFlat = styles[id]
	sb.bg_color = bg
	sb.border_color = border


func _build_keys(options: Array) -> void:
	if options == current_options and not buttons.is_empty():
		return
	for id in buttons:
		buttons[id].queue_free()
	buttons.clear()
	styles.clear()
	current_options = options.duplicate()
	for o in options:
		var id := str(o)
		var b := Button.new()
		b.text = str(params_.get("option_labels", {}).get(id, id.capitalize()))
		b.custom_minimum_size = Vector2(0, UIStyle.px(96))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", UIStyle.bold_font())
		b.add_theme_font_size_override("font_size", UIStyle.px(20))
		var sb := tile_style(NEUTRAL)
		sb.border_color = UIStyle.BORDER
		sb.set_border_width_all(2)
		sb.border_width_bottom = UIStyle.px(3)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
			b.add_theme_color_override(st, UIStyle.TEXT)
		answer_on_touch(b, _on_key.bind(id))   # at touch-down, any finger (round 8)
		keys_box.add_child(b)
		buttons[id] = b
		styles[id] = sb


func cancel_trial() -> void:
	super.cancel_trial()
	_hide_gen += 1
	view.clear()
	status.text = ""
	for id in styles:
		_set_key(id, NEUTRAL, UIStyle.BORDER)
	if accepting:
		accepting = false
		_input_done.emit()


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	_hide_gen += 1
	var hg := _hide_gen
	hide_chip()
	status.text = str(stimulus.get("status", ""))
	var shown := stimulus.duplicate()
	for k in params_.get("stimulus_overrides", {}):
		shown[k] = params_["stimulus_overrides"][k]
	view.show_stimulus(shown)
	var onset := await first_frame_us()
	var exposure := int(stimulus.get("exposure_ms", 0))
	if exposure > 0:
		get_tree().create_timer(exposure / 1000.0).timeout.connect(func(): if hg == _hide_gen: view.clear())
	return onset


func open_input(window: Dictionary) -> Dictionary:
	_build_keys(window.get("options", []))
	for id in styles:
		_set_key(id, NEUTRAL, UIStyle.BORDER)
	pressed_keys.clear()
	first_us = 0
	generation += 1
	var g := generation
	accepting = true
	var opened := Time.get_ticks_usec()
	get_tree().create_timer(float(window["timeout_ms"]) / 1000.0).timeout.connect(func():
		if g == generation and accepting:
			accepting = false
			_input_done.emit())
	await _input_done
	accepting = false
	return {"items": pressed_keys.duplicate(), "timed_out": true, "first_input_us": first_us, "opened_us": opened, "complete_us": Time.get_ticks_usec()}


func _on_key(id: String) -> void:
	if not accepting or pressed_keys.has(id):
		return
	if first_us == 0:
		first_us = Time.get_ticks_usec()
	pressed_keys.append(id)
	_set_key(id, PRESSED, UIStyle.ACCENT)
	if bool(params_.get("single_press_ends", false)) or pressed_keys.size() >= current_options.size():
		accepting = false
		_input_done.emit()


static func expected_keys(expected: Variant) -> Array:
	## The keys that were right: a set (Dual N-Back, Dual Task) or "go" (Vigilance
	## Stream); "none" when nothing was to be tapped.
	var out: Array = []
	if expected is Array:
		for e in expected:
			out.append(str(e))
	elif str(expected) != "none" and str(expected) != "":
		out.append(str(expected))
	return out


func is_accepting() -> bool:
	return accepting


func sim_respond(items: Array) -> void:
	for it in items:
		_on_key(str(it))
	if items.is_empty() and accepting:
		accepting = false
		_input_done.emit()


func show_feedback(result: Dictionary, _mode: String) -> void:
	view.clear()
	var kind := str(result.get("kind", "none"))
	if kind == "none":
		await wait(0.1)
		return
	var ok: bool = result["correct"]
	var tg := _trial_gen
	var resp: Array = result.get("response", [])
	if ok:
		for id in resp:
			if styles.has(str(id)):
				_set_key(str(id), RIGHT_BG, UIStyle.SUCCESS)
	else:
		# Round 8 (15 Dec, mockups 6 and 7): after a mistake every button that was
		# right lights up green, a tapped one too; a wrong tap shows red.
		var want := expected_keys(result.get("expected", []))
		for id in styles:
			if want.has(id):
				_set_key(id, RIGHT_BG, UIStyle.SUCCESS)
			elif resp.has(id):
				_set_key(id, UIStyle.ERROR_DIM, UIStyle.ERROR)
		show_chip("slow" if resp.is_empty() else "wrong", "Missed" if resp.is_empty() else "Not quite")
	await wait(0.25)
	if tg != _trial_gen:
		return   # cancel_trial() already reset the keys
	hide_chip()
	for id in styles:
		_set_key(id, NEUTRAL, UIStyle.BORDER)
