extends PresentationBase
## Spatial Span presentation. Builds an n x n button grid in code.
## params.theme: "classic" (default) or "constellation" (scattered round cells).

const IDLE := Color(0.20, 0.23, 0.30)
const LIT := Color(0.96, 0.80, 0.22)
const TAP := Color(0.40, 0.62, 0.95)
const GOOD := Color(0.30, 0.78, 0.42)
const BAD := Color(0.86, 0.32, 0.32)
const GAP_S := 0.15

signal _input_done

var theme_name := "classic"
var grid_n := 0
var grid: Control
var styles: Array[StyleBoxFlat] = []
var buttons: Array[Button] = []
var status: Label

var accepting := false
var taps: Array[int] = []
var want := 0
var first_tap_us := 0
var timed_out := false
var generation := 0


func setup(spec: TaskSpec, params: Dictionary) -> void:
	super.setup(spec, params)
	theme_name = str(params.get("theme", "classic"))
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	if theme_name == "constellation":
		grid = Control.new()
		grid.custom_minimum_size = Vector2(640, 640)
	else:
		grid = GridContainer.new()
		grid.add_theme_constant_override("h_separation", 12)
		grid.add_theme_constant_override("v_separation", 12)
	center.add_child(grid)
	status = Label.new()
	status.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	status.position.y = 90
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 28)
	add_child(status)


func _build_grid(n: int) -> void:
	for b in buttons:
		b.queue_free()
	buttons.clear()
	styles.clear()
	grid_n = n
	var size := clampi(int(640 / n) - 12, 80, 180)
	if grid is GridContainer:
		grid.columns = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + n
	for i in n * n:
		var b := Button.new()
		b.custom_minimum_size = Vector2(size, size)
		b.focus_mode = Control.FOCUS_NONE
		var sb := StyleBoxFlat.new()
		sb.bg_color = IDLE
		sb.set_corner_radius_all(size / 2 if theme_name == "constellation" else 14)
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(state, sb)
		b.pressed.connect(_on_cell.bind(i))
		if theme_name == "constellation":
			var cell := 640.0 / n
			var jitter := (cell - size) * 0.5
			b.position = Vector2((i % n) * cell + jitter + rng.randf_range(-jitter, jitter), (i / n) * cell + jitter + rng.randf_range(-jitter, jitter))
		grid.add_child(b)
		buttons.append(b)
		styles.append(sb)


func _set_color(i: int, c: Color) -> void:
	if i >= 0 and i < styles.size():
		styles[i].bg_color = c


func _all(c: Color) -> void:
	for i in styles.size():
		styles[i].bg_color = c


func show_instructions(text: String, full: bool) -> void:
	var name_line := spec_ref.display_name if spec_ref else "Spatial Span"
	await show_overlay(name_line + "\n\n" + text + ("\n\nWatch the cells light up, then tap them in the same order." if full else ""), "Start" if full else "Go")


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	if int(stimulus["grid"]) != grid_n:
		_build_grid(int(stimulus["grid"]))
	_all(IDLE)
	accepting = false
	status.text = "Watch"
	await wait(0.5)
	var onset := 0
	var exposure := float(stimulus["exposure_ms"]) / 1000.0
	if stimulus.has("cells"):
		# simultaneous pattern (Grid Recall): light every cell at once
		for c in stimulus["cells"]:
			_set_color(int(c), LIT)
		onset = await first_frame_us()
		await wait(exposure)
		_all(IDLE)
		return onset
	for c in stimulus["sequence"]:
		_set_color(int(c), LIT)
		if onset == 0:
			onset = await first_frame_us()
		await wait(exposure)
		_set_color(int(c), IDLE)
		await wait(GAP_S)
	return onset


func open_input(window: Dictionary) -> Dictionary:
	taps.clear()
	first_tap_us = 0
	timed_out = false
	want = int(window["item_count"])
	generation += 1
	var g := generation
	if int(window.get("open_after_ms", 0)) > 0:
		await wait(float(window["open_after_ms"]) / 1000.0)
	status.text = "Your turn"
	accepting = true
	var opened_us := Time.get_ticks_usec()
	get_tree().create_timer(float(window["timeout_ms"]) / 1000.0).timeout.connect(func():
		if g == generation and accepting:
			timed_out = true
			accepting = false
			_input_done.emit())
	await _input_done
	accepting = false
	status.text = ""
	return {"items": taps.duplicate(), "timed_out": timed_out, "first_input_us": first_tap_us, "opened_us": opened_us, "complete_us": Time.get_ticks_usec()}


func _on_cell(i: int) -> void:
	if not accepting:
		return
	if first_tap_us == 0:
		first_tap_us = Time.get_ticks_usec()
	taps.append(i)
	_set_color(i, TAP)
	get_tree().create_timer(0.18).timeout.connect(func(): if styles.size() > i and styles[i].bg_color == TAP: _set_color(i, IDLE))
	if taps.size() >= want:
		accepting = false
		_input_done.emit()


func is_accepting() -> bool:
	return accepting


func sim_respond(items: Array) -> void:
	for it in items:
		if accepting:
			_on_cell(int(it))
	if accepting and items.size() < want:
		accepting = false
		timed_out = true
		_input_done.emit()


func show_feedback(result: Dictionary, _mode: String) -> void:
	var kind := str(result.get("kind", "none"))
	if kind == "none":
		await wait(0.3)
		_all(IDLE)
		return
	var ok: bool = result["correct"]
	status.text = "Correct" if ok else "Not quite"
	for t in result.get("response", []):
		_set_color(int(t), GOOD if ok else BAD)
	await wait(0.5)
	if kind == "correct_answer":
		_all(IDLE)
		for c in result.get("expected", []):
			_set_color(int(c), LIT)
			await wait(0.25)
			_set_color(int(c), IDLE)
			await wait(0.08)
	await wait(0.3)
	_all(IDLE)
	status.text = ""


func show_completion(summary: Dictionary) -> void:
	if summary.get("mode", "") == "assessment":
		await super.show_completion(summary)
		return
	var d: Dictionary = summary.get("end_difficulty", {})
	await show_overlay("Run complete.\nTrials: %d   Accuracy: %d%%\nSpan reached: %s   Reach: %d%%" % [
		int(summary.get("trials", 0)), int(round(float(summary.get("accuracy", 0.0)) * 100)),
		str(d.get("span", "-")), int(round(float(summary.get("reach", 0.0)) * 100))], "Continue")
