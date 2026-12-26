extends PresentationBase
## Spatial Span presentation. Builds an n x n button grid in code.
## params.theme: "classic" (default) or "constellation" (scattered round cells).

const IDLE := UIStyle.SURFACE_HI
const LIT := UIStyle.PROGRESS
const TAP := UIStyle.ACCENT
const GOOD := UIStyle.SUCCESS
const BAD := UIStyle.ERROR
const GAP_S := 0.15
const MARK := UIStyle.GROUND   # round 8 (16 Dec): the circles and numbers on a lit square
const ANSWER_S := 1.5          # how long the right squares show after a wrong answer

signal _input_done

var theme_name := "classic"
var recall_cue := ""
var grid_n := 0
var grid: Control
var styles: Array[StyleBoxFlat] = []
var buttons: Array[Button] = []
var dots: Array = []   # one PressDots per square
var status: Label

var accepting := false
var pattern := false   # Grid Recall: squares lit together, so a square counts once
var taps: Array[int] = []
var want := 0
var first_tap_us := 0
var timed_out := false
var generation := 0


class PressDots extends Control:
	## Round 8 (16 Dec): one small circle for each press of a Spatial Span square,
	## side by side in its middle, 3 to a row, so every press that counts shows.
	var count := 0:
		set(v):
			count = v
			queue_redraw()

	func _draw() -> void:
		if count <= 0:
			return
		var r := size.x * 0.06
		var step := r * 2.8
		var rows := ceili(count / 3.0)
		var top := size.y * 0.5 - (rows - 1) * step * 0.5
		for k in count:
			var row := floori(k / 3.0)
			var in_row := mini(3, count - row * 3)
			var x := size.x * 0.5 + ((k % 3) - (in_row - 1) * 0.5) * step
			draw_circle(Vector2(x, top + row * step), r, UIStyle.GROUND, true, -1.0, true)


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
	dots.clear()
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
		b.clip_text = true   # a number on the square never makes it wider
		b.add_theme_font_override("font", UIStyle.bold_font())
		for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(fc, MARK)
		var d := PressDots.new()
		d.set_anchors_preset(Control.PRESET_FULL_RECT)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(d)
		dots.append(d)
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


func _clear() -> void:
	## Every square dark again, with no circles or numbers (round 8, 16 Dec).
	_all(IDLE)
	for d in dots:
		d.count = 0
	for b in buttons:
		b.text = ""


func _number(i: int, text: String) -> void:
	## A right square's place in the order: "1", or "1, 3" for a square that came
	## twice. As big as fits on the square.
	if i < 0 or i >= buttons.size():
		return
	var b := buttons[i]
	var w := b.custom_minimum_size.x
	var fs := int(w * 0.36)
	while fs > 12 and UIStyle.bold_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w * 0.8:
		fs -= 2
	b.add_theme_font_size_override("font_size", fs)
	b.text = text


func cancel_trial() -> void:
	super.cancel_trial()
	_clear()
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
	_clear()
	status.text = str(look.get("text", ""))
	await wait(NEW_LOOK_S)
	if tg == _trial_gen:
		status.text = ""


func present(stimulus: Dictionary, _difficulty: Dictionary) -> int:
	if int(stimulus["grid"]) != grid_n:
		_build_grid(int(stimulus["grid"]))
	_clear()
	accepting = false
	recall_cue = str(stimulus.get("cue", ""))
	status.text = recall_cue if recall_cue != "" else "Watch"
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
	status.text = recall_cue + " · Your turn" if recall_cue != "" else "Your turn"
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
	## Round 8 (16 Dec): a pressed square stays lit until the answer is done, and in
	## Spatial Span each press that counts adds one small circle to it.
	if not accepting:
		return
	if (pattern and taps.has(i)) or (not pattern and not taps.is_empty() and taps[taps.size() - 1] == i):
		return
	if first_tap_us == 0:
		first_tap_us = Time.get_ticks_usec()
	taps.append(i)
	_set_color(i, TAP)
	if not pattern and i < dots.size():
		dots[i].count += 1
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
		_clear()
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
		## Round 8 (16 Dec): the right squares all light up at once. In Spatial Span each
		## shows its place in the order; in Grid Recall the order doesn't matter.
		_clear()
		var expected: Array = result.get("expected", [])
		var places := {}
		for k in expected.size():
			var c := int(expected[k])
			_set_color(c, LIT)
			if not places.has(c):
				places[c] = []
			places[c].append(str(k + 1))
		if not pattern:
			for c in places:
				_number(int(c), ", ".join(PackedStringArray(places[c])))
		# a long Spatial Span order gets a little longer to read
		await wait(ANSWER_S if pattern else maxf(ANSWER_S, 0.3 * expected.size()))
		if tg != _trial_gen:
			return
	await wait(0.3)
	if tg != _trial_gen:
		return
	_clear()
	status.text = ""
