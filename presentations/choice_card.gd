extends PresentationBase
## Generic presentation for response types choice / go_nogo / value-by-buttons:
## a StimulusView in the middle and option tiles below (frame 05). Options come
## from the trial window (stimulus.options or input.options). Optional per-trial
## study phase (stimulus.study = [[a, b], ...], stimulus.study_ms) for pair learning.
## params: option_labels {id: label}, option_colors {id: colour id or hex}, columns (int),
## fast_feedback (bool), commission_text (chip text after a response on a no-go trial),
## example {text, color, caption} (a sample stimulus shown under the instructions),
## listen (bool, v2 item 4, 18 Dec: the Listening game. The first question of a message
## brings stimulus.listen, the sentences the phone's voice reads once (engine/voice.gd)
## while sound rings, "Listen carefully" and a time bar show; no words on screen. The
## rules page shows the headphones card. Questions have no time limit.)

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
const Face = preload("res://presentations/stimuli/face.gd")
var face_trial := {}
var face_review := []
var face_next: Button
var _hide_gen := 0

const GAP_S := 0.45   # v2 item 4: the pause between two sentences of a message
var _reading := false   # waiting for Done on a written message
var _listen := false
var _listen_box: VBoxContainer
var _rings: ListenRings
var _listen_bar: UIBar
var _listen_now: Label
var _listen_all: Label
var _options_margin: MarginContainer
var _listening := false   # the voice is reading: _process moves the time bar
var _listen_t0 := 0
var _listen_total := 0.0
var _listen_frac := 0.0


class ListenRings extends Control:
	## v2 item 4 (mockup screen 2): a speaker in a teal circle, rings growing out of it
	## while the voice reads.
	var t := 0.0
	var on := false

	func _process(delta: float) -> void:
		if on and is_visible_in_tree():
			t += delta
			queue_redraw()

	func _draw() -> void:
		var c := size / 2.0
		var r := minf(size.x, size.y) * 0.24
		var w := float(UIStyle.px(2))
		for k in 3:
			var p := fmod(t / 2.4 + k / 3.0, 1.0)   # each ring grows out and fades
			draw_arc(c, r * (1.12 + p * 0.95), 0.0, TAU, 72, Color(UIStyle.ACCENT, 0.5 * (1.0 - p)), w, true)
		draw_circle(c, r, UIStyle.ACCENT_DIM)
		draw_arc(c, r, 0.0, TAU, 72, UIStyle.ACCENT_MID, w, true)
		var s := r * 0.5
		var o := c + Vector2(-0.1, 0.0) * s
		draw_colored_polygon(PackedVector2Array([o + Vector2(-0.8, -0.32) * s, o + Vector2(-0.3, -0.32) * s,
			o + Vector2(0.25, -0.8) * s, o + Vector2(0.25, 0.8) * s, o + Vector2(-0.3, 0.32) * s,
			o + Vector2(-0.8, 0.32) * s]), UIStyle.ACCENT)
		draw_arc(o + Vector2(0.3, 0.0) * s, 0.42 * s, -0.85, 0.85, 16, UIStyle.ACCENT, w * 1.2, true)
		draw_arc(o + Vector2(0.3, 0.0) * s, 0.8 * s, -0.85, 0.85, 16, UIStyle.ACCENT, w * 1.2, true)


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
	_listen = bool(params.get("listen", false))
	if _listen:
		_build_listen(vbox)
	vbox.add_child(make_trial_bar())
	options_box = GridContainer.new()
	options_box.layout_direction = Control.LAYOUT_DIRECTION_RTL if Settings.left_handed() else Control.LAYOUT_DIRECTION_LTR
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
	_options_margin = margin
	if params.get("faces", false):
		hint.visible = false
		view.custom_minimum_size.y = UIStyle.px(206)
		face_next = UI.primary("Next face", func(): _overlay_pressed.emit())
		face_next.visible = false
		var footer := MarginContainer.new()
		for side in ["left", "right", "bottom"]:
			footer.add_theme_constant_override("margin_" + side, UIStyle.px(16))
		footer.add_child(face_next)
		vbox.add_child(footer)


func _build_listen(parent: VBoxContainer) -> void:
	## v2 item 4 (18 Dec, mockup screen 2): what shows while the voice reads a message.
	_listen_box = UI.vbox(14)
	_listen_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_listen_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_listen_box.visible = false
	_rings = ListenRings.new()
	_rings.custom_minimum_size = Vector2(0, UIStyle.px(190))
	_listen_box.add_child(_rings)
	_listen_box.add_child(UI.label("Listen carefully", "Title", false, HORIZONTAL_ALIGNMENT_CENTER))
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", UIStyle.px(48))
	m.add_theme_constant_override("margin_right", UIStyle.px(48))
	var bv := UI.vbox(6)
	_listen_bar = UIBar.new(0.0, UIStyle.ACCENT, 6)
	_listen_bar.track = UIStyle.SURFACE_HI
	bv.add_child(_listen_bar)
	var times := UI.hbox(0)
	_listen_now = UI.label("0:00", "Small")
	_listen_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	times.add_child(_listen_now)
	_listen_all = UI.label("0:00", "Small", false, HORIZONTAL_ALIGNMENT_RIGHT)
	times.add_child(_listen_all)
	bv.add_child(times)
	m.add_child(bv)
	_listen_box.add_child(m)
	_listen_box.add_child(UI.label("Can't hear it? Turn your sound up.", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
	parent.add_child(_listen_box)


static func listen_note() -> PanelContainer:
	## v2 item 4 (18 Dec, mockup screen 1): on the rules page before each play, in amber.
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.PROGRESS_DIM, 16, UIStyle.PROGRESS, 1, 16, 12))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := UI.hbox(14)
	var ic := UI.icon("headphones", UIStyle.PROGRESS, 28)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := UI.label("Use headphones or find a quiet place. Turn your sound up.", "Body", true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	p.add_child(row)
	return p


func instruction_extra() -> Control:
	## params.example: one sample stimulus with what to do (13 Dec: Stroop shows a
	## grey word marked "Grey: don't tap"). Listening: the headphones card.
	if _listen:
		Voice.warm_up()   # wakes the phone's voice while the rules are read
		return listen_note()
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
		if params_.get("faces", false):
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.y = UIStyle.px(65)
			b.add_theme_font_size_override("font_size", UIStyle.px(16))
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
	if face_next and face_next.visible:
		_overlay_pressed.emit()
	if _reading:
		_overlay_pressed.emit()   # unwind the wait without revealing a question
	if _listen and _listen_box.visible:
		if _overlay.visible:
			_overlay_pressed.emit()
		Voice.stop()   # back, or the game's time is up: the voice stops at once
		_show_listen(false)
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
	if stimulus.get("kind") == "face":
		face_trial = stimulus
		if stimulus.has("meet"):
			face_review.clear()
			await _meet(stimulus.meet, tg)
			if tg != _trial_gen:
				return 0
	if stimulus.has("passage"):
		await _read_message(stimulus["passage"])
		if tg != _trial_gen:
			return 0
	if stimulus.has("listen"):
		if not await _listen_to(stimulus, tg):
			return 0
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
	if float(window["timeout_ms"]) > 0.0:   # v2 item 4: Listening's questions have no time limit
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
		_mark(str(id), (UIStyle.ACCENT if face_next else UIStyle.TEXT) if ok else UIStyle.ERROR)
	if (kind == "correct_answer" or face_next != null) and not ok:
		_mark(str(result.get("expected", "")), UIStyle.SUCCESS)
	if not face_trial.is_empty():
		var who: Dictionary = face_trial.person
		face_review.append({"person": who, "key": face_trial.key, "ok": ok})
		view.modulate.a = 1.0
		show_chip("correct" if ok else "wrong", ("Right! " if ok else "Correct answer: ") + str(who[face_trial.key]))
		face_next.text = face_trial.next
		face_next.visible = true
		await _overlay_pressed
		face_next.visible = false
	else:
		await wait(0.45 if params_.get("fast_feedback", true) else 0.9)
	if tg != _trial_gen:
		return   # cancel_trial() already reset the card
	_reset_marks()
	view.clear()
	view.modulate.a = 1.0
	hide_chip()


func _meet(group: Array, token: int) -> void:
	_ensure_ui()
	for i in group.size():
		var person: Dictionary = group[i]
		_clear_body()
		_add(_game_line())
		_add(UI.label("Meet the group · %d of %d" % [i + 1, group.size()], "Eyebrow"))
		_add(UI.bar(float(i + 1) / group.size()))
		_add(Face.picture(person.face, 220))
		_add(UI.label(person.name, "Title", true, HORIZONTAL_ALIGNMENT_CENTER))
		_add(UI.label(person.fact, "Heading", true, HORIZONTAL_ALIGNMENT_CENTER))
		_add(UI.label("Remember each name and fact." if face_trial.get("facts", false) else "Remember each name. The faces will return in a different order.", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
		_reading = true
		await _await_button("Next person" if i + 1 < group.size() else "Start recall")
		_reading = false
		_clear_body()
		if token != _trial_gen:
			return


func _round_page(info: Dictionary, eyebrow: String) -> void:
	super._round_page(info, eyebrow)
	_add_review()


func _add_review() -> void:
	if face_review.is_empty():
		return
	var card := UI.card(_overlay_body)
	var results := {}
	var totals := {"name": 0, "fact": 0}
	var right := {"name": 0, "fact": 0}
	for entry in face_review:
		var person: Dictionary = entry.person
		if not results.has(person.face):
			results[person.face] = {"person": person, "missed": []}
		totals[entry.key] += 1
		if entry.ok:
			right[entry.key] += 1
		else:
			results[person.face].missed.append(entry.key)
	var line := "Names %d/%d" % [right.name, totals.name]
	if totals.fact:
		line += " · Facts %d/%d" % [right.fact, totals.fact]
	card.add_child(UI.label(line, "Subheading", true))
	for entry in results.values():
		var row := UI.hbox()
		row.add_child(Face.picture(entry.person.face, 48))
		var text := UI.vbox(2)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_child(UI.label(entry.person.name, "Body", true))
		text.add_child(UI.label(entry.person.fact, "Small", true))
		row.add_child(text)
		var mark := UI.label("Right" if entry.missed.is_empty() else "Review " + " & ".join(entry.missed), "Small", true)
		mark.add_theme_color_override("font_color", UIStyle.ACCENT if entry.missed.is_empty() else UIStyle.PROGRESS)
		row.add_child(mark)
		card.add_child(row)


func _read_message(lines: Array) -> void:
	# Reuse the rules page's scrolling body and fixed bottom button. The trial's
	# answer clock only starts once the message has been taken off screen.
	_ensure_ui()
	_clear_body()
	_add(UI.label("1 sentence" if lines.size() == 1 else "%d sentences" % lines.size(), "Eyebrow"))
	_add(UI.label("Read at your own pace", "Title", true))
	_add(UI.label("Tap Done to hide the message and see the questions.", "Muted", true))
	var card := UI.card(_overlay_body, "Card", 14)
	for line in lines:
		var sentence := UI.label(str(line), "Body", true)
		sentence.add_theme_font_size_override("font_size", UIStyle.px(19))
		sentence.add_theme_constant_override("line_spacing", UIStyle.px(4))
		card.add_child(sentence)
	(_overlay_body.get_parent() as ScrollContainer).scroll_vertical = 0
	_reading = true
	await _await_button("Done")
	_reading = false
	_clear_body()


# ---- v2 item 4 (18 Dec): Listening ----

func _listen_to(stimulus: Dictionary, tg: int) -> bool:
	## The phone's voice reads the message once, a sentence at a time, with no words on
	## screen; then the first question shows. Writes the seconds it took to
	## stimulus.listen_s. false when back or the game's time cut it short.
	var lines: Array = stimulus["listen"]
	status.text = ""
	view.clear()
	_show_listen(true)
	_listen_total = Voice.estimate(lines, GAP_S)
	_listen_frac = 0.0
	_listen_bar.set_value(0.0)
	_set_times(0.0, _listen_total)
	await wait(0.8)   # a moment to get ready
	if tg != _trial_gen:
		return false
	_listen_t0 = Time.get_ticks_msec()
	_listening = true
	_rings.on = true
	for i in lines.size():
		if i > 0:
			await wait(GAP_S)
			if tg != _trial_gen:
				return false
		while true:
			var ok: bool = await Voice.say(str(lines[i]), get_tree())
			if tg != _trial_gen:
				return false
			if ok:
				break
			_listening = false
			_rings.on = false
			var paused_at := Time.get_ticks_msec()
			await show_overlay("The phone could not finish speaking. Check text-to-speech in phone settings, then try again.", "Try again")
			if tg != _trial_gen:
				return false
			_listen_t0 += Time.get_ticks_msec() - paused_at
			_listening = true
			_rings.on = true
		# what is left, at the speed the voice has read so far
		var rest := lines.slice(i + 1)
		var done_s := (Time.get_ticks_msec() - _listen_t0) / 1000.0
		_listen_total = done_s + ((Voice.estimate(rest, GAP_S) + GAP_S) if not rest.is_empty() else 0.0)
	var secs := (Time.get_ticks_msec() - _listen_t0) / 1000.0
	_listening = false
	_rings.on = false
	stimulus["listen_s"] = snappedf(secs, 0.1)
	_listen_frac = 1.0
	_listen_bar.set_value(1.0)
	_set_times(secs, secs)
	await wait(0.5)
	if tg != _trial_gen:
		return false
	_show_listen(false)
	return true


func _show_listen(on: bool) -> void:
	_listen_box.visible = on
	view.visible = not on
	_options_margin.visible = not on
	if not on:
		_listening = false
		_rings.on = false


func _set_times(now_s: float, total_s: float) -> void:
	## "0:04" heard so far, "0:16" in all.
	_listen_now.text = "%d:%02d" % [int(now_s) / 60, int(now_s) % 60]
	_listen_all.text = UI.clock_text(total_s)


func _process(_delta: float) -> void:
	if not _listening:
		return
	var now_s := (Time.get_ticks_msec() - _listen_t0) / 1000.0
	var total := maxf(_listen_total, now_s)
	if total > 0.0:
		_listen_frac = maxf(_listen_frac, clampf(now_s / total, 0.0, 1.0))   # the bar never goes back
	_listen_bar.set_value(_listen_frac)
	_set_times(now_s, total)


func _exit_tree() -> void:
	if _listening:
		Voice.stop()


func _meta_line() -> String:
	## Reading and Listening rules page: "1:22 to play · the first message is practice", or in a
	## game of its own "A practice message, then 6 messages".
	if not _listen and not params_.get("read", false):
		return super._meta_line()
	var practice := int(context.get("practice", 0)) > 0
	var play_s := float(context.get("play_s", 0.0))
	if play_s > 0.0:
		return "%s to play" % UI.clock_text(play_s) + (" · the first message is practice" if practice else "")
	var messages := int(context.get("trials", 0)) / 3
	if messages <= 0:
		return ""
	var line := "%d message%s" % [messages, "s" if messages != 1 else ""]
	return ("A practice message, then " + line) if practice else line
