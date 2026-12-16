extends PresentationBase
## Spatial Span presentation. Builds an n x n button grid in code.
## params.theme: "classic" (default) or "constellation" (scattered round cells).

const IDLE := UIStyle.SURFACE_HI
const LIT := UIStyle.PROGRESS
const TAP := UIStyle.ACCENT
const GOOD := UIStyle.SUCCESS
const BAD := UIStyle.ERROR
const GAP_S := 0.15

signal _input_done

var theme_name := "classic"
var grid_n := 0
var grid: Control
var styles: Array[StyleBoxFlat] = []
var buttons: Array[Button] = []
var status: Label

var accepting := false
var pattern := false   # Grid Recall: squares lit together, so a square counts once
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
	var hint := make_hint()
	hint.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hint.offset_top = UIStyle.px(4)
	add_child(hint)
	status = UI.label("", "Heading", false, HORIZONTAL_ALIGNMENT_CENTER)
	status.set_anchors_preset(Control.PRESET_TOP_WIDE)
	status.offset_top = UIStyle.px(44)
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
		sb.anti_aliasing = true
		sb.corner_detail = 10
		sb.set_corner_radius_all(size / 2 if theme_name == "constellation" else UIStyle.px(14))
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(state, sb)
		answer_on_touch(b, _on_cell.bind(i))   # at touch-down, any finger (round 8)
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


func cancel_trial() -> void:
	super.cancel_trial()
	_all(IDLE)
	status.text = ""
	if accepting:
		accepting = false
		timed_out = true
		_input_done.emit()


func show_new_look(stimulus: Dictionary, look: Dictionary) -> void:
	## Round 8 (15 Dec, mockup 9): a bigger or smaller grid shows on its own first,
	## with "Bigger grid: 4 by 4" or "Back to 3 by 3" at the top.
	var tg := _trial_gen
	accepting = false
	if int(stimulus.get("grid", grid_n)) != grid_n:
		_build_grid(int(stimulus["grid"]))
	_all(IDLE)
	status.text = str(look.get("text", ""))
	await wait(NEW_LOOK_S)
	if tg == _trial_gen:
		status.text = ""


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	if int(stimulus["grid"]) != grid_n:
		_build_grid(int(stimulus["grid"]))
	_all(IDLE)
	accepting = false
	status.text = "Watch"
	var tg := _trial_gen
	await wait(0.5)
	if tg != _trial_gen:
		return 0
	var onset := 0
	var exposure := float(stimulus["exposure_ms"]) / 1000.0
	pattern = stimulus.has("cells")
	if pattern:
		# simultaneous pattern (Grid Recall): light every cell at once
		for c in stimulus["cells"]:
			_set_color(int(c), LIT)
		onset = await first_frame_us()
		await wait(exposure)
		if tg != _trial_gen:
			return 0
		_all(IDLE)
		return onset
	var seq: Array = stimulus["sequence"]
	for k in seq.size():
		var c := int(seq[k])
		_set_color(c, LIT)
		if onset == 0:
			onset = await first_frame_us()
		await wait(exposure)
		if tg != _trial_gen:
			return 0
		_set_color(c, IDLE)
		if k == seq.size() - 1:
			break   # round 8: the grid takes taps as soon as the last light goes off
		await wait(GAP_S)
		if tg != _trial_gen:
			return 0
	return onset


func open_input(window: Dictionary) -> Dictionary:
	taps.clear()
	first_tap_us = 0
	timed_out = false
	want = int(window["item_count"])
	generation += 1
	var g := generation
	var tg := _trial_gen
	if int(window.get("open_after_ms", 0)) > 0:
		await wait(float(window["open_after_ms"]) / 1000.0)
		if tg != _trial_gen:
			return {"items": [], "timed_out": true, "first_input_us": 0, "opened_us": Time.get_ticks_usec(), "complete_us": Time.get_ticks_usec()}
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
	## Round 8 (15 Dec, point 9): a repeat tap on the same square is ignored. In Grid
	## Recall every lit square counts once; in Spatial Span a square never lights twice
	## in a row, so a second tap straight after the first is a double tap.
	if not accepting:
		return
	if (pattern and taps.has(i)) or (not pattern and not taps.is_empty() and taps[taps.size() - 1] == i):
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
	var tg := _trial_gen
	status.text = "Correct" if ok else "Not quite"
	for t in result.get("response", []):
		_set_color(int(t), GOOD if ok else BAD)
	await wait(0.5)
	if tg != _trial_gen:
		return   # cancel_trial() already cleared the grid
	if kind == "correct_answer":
		_all(IDLE)
		for c in result.get("expected", []):
			_set_color(int(c), LIT)
			await wait(0.25)
			if tg != _trial_gen:
				return
			_set_color(int(c), IDLE)
			await wait(0.08)
			if tg != _trial_gen:
				return
	await wait(0.3)
	if tg != _trial_gen:
		return
	_all(IDLE)
	status.text = ""
