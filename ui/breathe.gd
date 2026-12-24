extends Control
## Breathe is a separate tab. Only the setup screen has the navigation bar.
const BreathSky = preload("res://ui/breathe_sky.gd")
const Guide = preload("res://ui/breathe_guide.gd")
const WORDS := ["Breathe in", "Hold", "Breathe out", "Hold"]
const CUES := ["Take a gentle breath in.", "Keep still for a moment.", "Let the air out slowly.", "Pause before the next breath."]

var model := Breathing.new()
var sky: BreathSky
var guide: Guide
var clock: Label
var word: Label
var cue: Label
var last: Label
var mode := "setup"
var was_kept_on := false
var timing: VBoxContainer


func _ready() -> void:
	_setup()


func _page(next: String) -> VBoxContainer:
	mode = next
	for child in get_children():
		remove_child(child)
		child.queue_free()
	sky = BreathSky.new()
	add_child(sky)
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := UI.vbox(0)
	add_child(outer)
	outer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return outer


func _padded(parent: Control, top: int, bottom: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, UIStyle.px(20))
	margin.add_theme_constant_override("margin_top", UIStyle.px(top))
	margin.add_theme_constant_override("margin_bottom", UIStyle.px(bottom))
	parent.add_child(margin)
	var col := UI.vbox(12)
	margin.add_child(col)
	return col


func _setup() -> void:
	set_process(false)
	var outer := _page("setup")
	sky.header = true
	sky.set_light(0.27)
	sky.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	sky.offset_bottom = UIStyle.px(156)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(scroll)
	var col := _padded(scroll, 34, 16)
	col.add_child(UI.label("Breathe", "Title"))
	var weekly := UI.hbox(6)
	weekly.add_child(UI.icon("breathe", UIStyle.ACCENT_SOFT, 20))
	var text := Breathing.duration(Breathing.total(Breathing.this_week())) + " this week"
	var amount := UI.label(text, "Small")
	amount.add_theme_color_override("font_color", UIStyle.ACCENT_SOFT)
	weekly.add_child(amount)
	col.add_child(weekly)
	col.add_child(UI.spacer(10))

	var tabs := UI.card(col, "CardTight", 0)
	tabs.get_parent().add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 17, UIStyle.BORDER, 1, 4, 4))
	var choices := UI.segmented([Breathing.BOX, Breathing.SIGH], int(model.prefs.pattern == Breathing.SIGH), _select)
	for i in 2:
		var b := choices.get_child(i) as Button
		var selected := UIStyle.box(UIStyle.ACCENT_DIM, 14, UIStyle.ACCENT_MID, 1)
		for state in ["pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, selected)
		for state in ["normal", "hover"]:
			b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		UI._with_icon(b, "box_breath" if i == 0 else "sigh_breath", UIStyle.TEXT)
		b.toggled.connect(func(on): b.get_child(0).modulate = UIStyle.ACCENT if on else UIStyle.MUTED)
		b.get_child(0).modulate = UIStyle.ACCENT if b.button_pressed else UIStyle.MUTED
	tabs.add_child(choices)
	timing = UI.card(col, "CardTight", 8)
	_timings()
	_stepper(UI.card(col, "CardTight"), "Duration", "minutes")
	var note := UI.hbox(8)
	note.add_child(UI.icon("info", UIStyle.MUTED, 20))
	note.add_child(UI.label("If you feel dizzy, stop and breathe normally.", "Small", true))
	col.add_child(note)
	col.add_child(UI.expander())
	col.add_child(UI.primary("Start", _start))
	outer.add_child(NavBar.new("breathe"))


func _select(index: int) -> void:
	model.change("pattern", Breathing.BOX if index == 0 else Breathing.SIGH)
	_timings()


func _timings() -> void:
	for child in timing.get_children():
		timing.remove_child(child)
		child.queue_free()
	var box: bool = model.prefs.pattern == Breathing.BOX
	_stepper(timing, "Breathe in", "box_in" if box else "sigh_in")
	timing.add_child(UI.divider())
	if box:
		_stepper(timing, "Hold", "hold", "After in and out")
	else:
		_stepper(timing, "Second inhale", "", "Always 1 second")
	timing.add_child(UI.divider())
	_stepper(timing, "Breathe out", "box_out" if box else "sigh_out")


func _stepper(parent: VBoxContainer, title: String, key: String, hint := "") -> void:
	var row := UI.hbox(4)
	parent.add_child(row)
	var labels := UI.vbox(2)
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(labels)
	labels.add_child(UI.label(title, "Body", true))
	if hint != "":
		labels.add_child(UI.label(hint, "Small", true))
	var minus := UI.button("−", "IconButton", 44)
	var plus := UI.button("+", "IconButton", 44)
	var value := UI.label("", "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER)
	value.custom_minimum_size.x = UIStyle.px(62)
	row.add_child(minus)
	row.add_child(value)
	row.add_child(plus)
	var update := func():
		var current := int(model.prefs.get(key, 1))
		value.text = "%d min" % current if key == "minutes" else "%d s" % current
		minus.disabled = key == "" or Breathing.bounded(key, current - 1) == current
		plus.disabled = key == "" or Breathing.bounded(key, current + 1) == current
	for b in [minus, plus]:
		b.custom_minimum_size.x = UIStyle.px(44)
		b.add_theme_stylebox_override("normal", UIStyle.box(UIStyle.SURFACE_HI, 13))
		b.add_theme_stylebox_override("hover", UIStyle.box(UIStyle.BORDER, 13))
		b.add_theme_stylebox_override("disabled", UIStyle.box(Color(UIStyle.SURFACE_HI, 0.5), 13))
		b.add_theme_font_size_override("font_size", UIStyle.px(21))
		b.add_theme_color_override("font_color", UIStyle.ACCENT)
		b.add_theme_color_override("font_disabled_color", UIStyle.FAINT)
		if key == "":
			continue
		var step := -1 if b == minus else 1
		b.pressed.connect(func():
			model.change(key, int(model.prefs[key]) + step)
			update.call())
	update.call()


func _start() -> void:
	model.start()
	was_kept_on = DisplayServer.screen_is_kept_on()
	DisplayServer.screen_set_keep_on(true)
	var col := _padded(_page("active"), 18, 20)
	var top := UI.hbox(0)
	col.add_child(top)
	var close := UI.button("", "IconButton", 44, _stop)
	close.custom_minimum_size.x = UIStyle.px(44)
	close.add_child(UI.centered_icon("close", UIStyle.TEXT, 20))
	top.add_child(close)
	top.add_child(UI.expander())
	top.add_child(UI.label(model.prefs.pattern, "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER))
	top.add_child(UI.expander())
	clock = UI.label("", "Body", false, HORIZONTAL_ALIGNMENT_RIGHT)
	clock.custom_minimum_size.x = UIStyle.px(44)
	top.add_child(clock)
	guide = Guide.new(model)
	guide.size_flags_vertical = Control.SIZE_EXPAND_FILL
	guide.size_flags_stretch_ratio = 1.9
	col.add_child(guide)
	word = UI.label("", "Title", false, HORIZONTAL_ALIGNMENT_CENTER)
	cue = UI.label("", "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER)
	for label in [word, cue]:
		label.add_theme_color_override("font_shadow_color", Color("#0a1536"))
		label.add_theme_constant_override("shadow_outline_size", 4)
		col.add_child(label)
	col.add_child(UI.expander())
	last = UI.label("", "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	last.add_theme_stylebox_override("normal", UIStyle.box(Color(UIStyle.GROUND, 0.76), 18, Color.TRANSPARENT, 0, 12, 5))
	last.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	last.add_theme_color_override("font_shadow_color", UIStyle.GROUND)
	last.add_theme_constant_override("shadow_outline_size", 3)
	col.add_child(last)
	_update_guide()
	set_process(true)


func _update_guide() -> void:
	sky.set_light(model.elapsed / model.finish)
	clock.text = UI.clock_text(maxf(0, model.target - model.elapsed))
	last.text = "Finishing this breath"
	last.modulate.a = 1.0 if model.elapsed >= model.target else 0.0
	var extra: bool = model.prefs.pattern == Breathing.SIGH and model.phase == 1
	word.text = "Breathe in" if extra else WORDS[model.phase]
	cue.text = "Take one more short breath in." if extra else CUES[model.phase]
	guide.queue_redraw()


func _process(delta: float) -> void:
	model.advance(delta)
	if model.running:
		_update_guide()
	else:
		_stop()


func _stop() -> void:
	if mode != "active":
		return
	set_process(false)
	model.stop()
	DisplayServer.screen_set_keep_on(was_kept_on)
	var col := _padded(_page("end"), 98, 24)
	sky.set_light(1.0)
	col.add_child(UI.label("Well done!", "Title", false, HORIZONTAL_ALIGNMENT_CENTER))
	col.add_child(UI.spacer(10))
	var totals := UI.hbox(8)
	totals.add_child(_time_tile(int(model.elapsed), "This break"))
	totals.add_child(_time_tile(Breathing.total(Breathing.this_week()), "This week"))
	col.add_child(totals)
	col.add_child(UI.expander())
	var actions := UI.hbox(12)
	actions.add_child(UI.secondary("Again", _start))
	actions.add_child(UI.primary("Done", _setup))
	col.add_child(actions)
	var awards := Achievements.evaluate(Profile, Tasks)
	if not awards.is_empty():
		Profile.save_state()
		Rewards.celebrate(self, awards)


func _time_tile(seconds: int, caption: String) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.theme_type_variation = "Tile"
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := UI.vbox(4)
	tile.add_child(col)
	var value := UI.label(Breathing.duration(seconds), "StatValue", true, HORIZONTAL_ALIGNMENT_CENTER)
	value.add_theme_font_size_override("font_size", UIStyle.px(20 if seconds >= 600 else 23))
	col.add_child(value)
	col.add_child(UI.label(caption, "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	return tile


func go_back() -> void:
	match mode:
		"active": _stop()
		"end": _setup()
		_: UI.go_to("res://ui/main.tscn")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and mode == "active" and BackNav.pause_on_leave:
		model.stop()
		_stop.call_deferred()


func _exit_tree() -> void:
	if mode == "active":
		model.stop()
		DisplayServer.screen_set_keep_on(was_kept_on)
