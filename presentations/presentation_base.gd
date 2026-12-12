class_name PresentationBase
extends Control
## Contract from design/02_task_anatomy.md section 6, plus shared UI every
## presentation inherits: the instructions/completion overlay and the confidence
## prompt. A presentation renders and collects input; it never scores, adapts,
## or sees the expected answer before show_feedback.

signal _overlay_pressed
signal _confidence_chosen(level: int)

var _overlay: PanelContainer
var _overlay_label: Label
var _overlay_button: Button
var _conf_panel: PanelContainer
var _conf_buttons: Array[Button] = []
var spec_ref: TaskSpec

var overlay: PanelContainer:
	get: return _overlay
var overlay_button: Button:
	get: return _overlay_button
var conf_panel: PanelContainer:
	get: return _conf_panel
var conf_buttons: Array[Button]:
	get: return _conf_buttons


func _ensure_ui() -> void:
	if _overlay:
		move_child(_overlay, get_child_count() - 1)
		move_child(_conf_panel, get_child_count() - 1)
		return
	_overlay = PanelContainer.new()
	_overlay.set_anchors_preset(Control.PRESET_CENTER)
	_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_overlay.custom_minimum_size = Vector2(600, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	_overlay.add_child(box)
	_overlay_label = Label.new()
	_overlay_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_overlay_label.custom_minimum_size = Vector2(560, 0)
	_overlay_label.add_theme_font_size_override("font_size", 24)
	box.add_child(_overlay_label)
	_overlay_button = Button.new()
	_overlay_button.custom_minimum_size = Vector2(0, 64)
	_overlay_button.add_theme_font_size_override("font_size", 24)
	_overlay_button.pressed.connect(func(): _overlay_pressed.emit())
	box.add_child(_overlay_button)
	add_child(_overlay)
	_overlay.visible = false

	_conf_panel = PanelContainer.new()
	_conf_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_conf_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_conf_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_conf_panel.offset_bottom = -40
	var cbox := VBoxContainer.new()
	cbox.add_theme_constant_override("separation", 10)
	_conf_panel.add_child(cbox)
	var cl := Label.new()
	cl.text = "How sure were you?"
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", 20)
	cbox.add_child(cl)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	cbox.add_child(row)
	var level := 1
	for t in ["Unsure", "Fairly sure", "Sure"]:
		var b := Button.new()
		b.text = t
		b.custom_minimum_size = Vector2(180, 60)
		b.add_theme_font_size_override("font_size", 20)
		var lv := level
		b.pressed.connect(func(): _confidence_chosen.emit(lv))
		row.add_child(b)
		_conf_buttons.append(b)
		level += 1
	add_child(_conf_panel)
	_conf_panel.visible = false


func show_overlay(text: String, button_text: String) -> void:
	_ensure_ui()
	_overlay_label.text = text
	_overlay_button.text = button_text
	_overlay.visible = true
	await _overlay_pressed
	_overlay.visible = false


func ask_confidence() -> int:
	_ensure_ui()
	_conf_panel.visible = true
	var lv: int = await _confidence_chosen
	_conf_panel.visible = false
	return lv


# ---- contract (override in presentations) ----

func setup(spec: TaskSpec, _params: Dictionary) -> void:
	spec_ref = spec
	add_to_group("presentation")


## Returns when the player confirms.
func show_instructions(text: String, full: bool) -> void:
	## full = first plays (long text, Start button); otherwise a one-line reminder.
	var name_line := spec_ref.display_name if spec_ref else ""
	await show_overlay(name_line + "\n\n" + text, "Start" if full else "Go")


## Renders the stimulus; returns the onset timestamp (Time.get_ticks_usec) of the
## first visible frame.
func present(_stimulus: Dictionary, _difficulty: Dictionary) -> int:
	return Time.get_ticks_usec()


## Collects one response. Returns {items: Array, timed_out: bool,
## first_input_us: int (0 if none), opened_us: int, complete_us: int}.
func open_input(_window: Dictionary) -> Dictionary:
	return {"items": [], "timed_out": true, "first_input_us": 0, "opened_us": Time.get_ticks_usec(), "complete_us": Time.get_ticks_usec()}


func show_feedback(_result: Dictionary, _mode: String) -> void:
	pass


func show_completion(summary: Dictionary) -> void:
	var text := "Run complete.\nTrials: %d   Accuracy: %d%%" % [int(summary.get("trials", 0)), int(round(float(summary.get("accuracy", 0.0)) * 100))]
	if summary.get("mode", "") == "assessment":
		text = "Assessment complete.\nThe result goes to your profile."
	await show_overlay(text, "Continue")


func teardown() -> void:
	pass


# ---- helpers for presentations ----

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func first_frame_us() -> int:
	await get_tree().process_frame
	return Time.get_ticks_usec()
