extends PresentationBase
## Generic presentation for response types set / go_nogo in continuous streams
## (n-back, vigilance, dual task): the stimulus appears, the input window stays
## open for the whole window, and the player may press any subset of the keys.
## params: option_labels {id: label}

signal _input_done

const NEUTRAL := Color(0.22, 0.25, 0.33)
const PRESSED := Color(0.40, 0.62, 0.95)
const GOOD := Color(0.30, 0.78, 0.42)
const BAD := Color(0.86, 0.32, 0.32)

var params_: Dictionary = {}
var view: StimulusView
var status: Label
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
	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)
	status = Label.new()
	status.custom_minimum_size = Vector2(0, 70)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 24)
	vbox.add_child(status)
	view = StimulusView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.custom_minimum_size = Vector2(0, 520)
	vbox.add_child(view)
	keys_box = HBoxContainer.new()
	keys_box.add_theme_constant_override("separation", 16)
	keys_box.custom_minimum_size = Vector2(0, 150)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 24)
	margin.add_child(keys_box)
	vbox.add_child(margin)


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
		b.custom_minimum_size = Vector2(0, 130)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 30)
		var sb := StyleBoxFlat.new()
		sb.bg_color = NEUTRAL
		sb.set_corner_radius_all(18)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(_on_key.bind(id))
		keys_box.add_child(b)
		buttons[id] = b
		styles[id] = sb


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	_hide_gen += 1
	var hg := _hide_gen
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
		styles[id].bg_color = NEUTRAL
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
	styles[id].bg_color = PRESSED
	if bool(params_.get("single_press_ends", false)) or pressed_keys.size() >= current_options.size():
		accepting = false
		_input_done.emit()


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
	for id in result.get("response", []):
		if styles.has(str(id)):
			styles[str(id)].bg_color = GOOD if ok else BAD
	if not ok and result.get("response", []).is_empty():
		status.text = "Missed"
	await wait(0.2)
	status.text = ""
	for id in styles:
		styles[id].bg_color = NEUTRAL
