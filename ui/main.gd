extends Control
## Main menu: duration, check-in, start.

var duration_s := 300
var alertness := 2
var mood := 2
var dur_buttons: Array[Button] = []
var alert_buttons: Array[Button] = []
var mood_buttons: Array[Button] = []
var info: Label


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.custom_minimum_size = Vector2(600, 0)
	center.add_child(box)

	var title := Label.new()
	title.text = "MemoryGame"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)

	box.add_child(_label("Session length"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for d in [5, 10, 20]:
		var b := _toggle("%d min" % d, row)
		b.pressed.connect(func(): duration_s = d * 60; _refresh())
		dur_buttons.append(b)
	box.add_child(row)

	box.add_child(_label("How alert do you feel?"))
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	var i := 1
	for t in ["Tired", "OK", "Sharp"]:
		var b := _toggle(t, row2)
		var v := i
		b.pressed.connect(func(): alertness = v; _refresh())
		alert_buttons.append(b)
		i += 1
	box.add_child(row2)

	box.add_child(_label("Mood right now?"))
	var row3 := HBoxContainer.new()
	row3.add_theme_constant_override("separation", 10)
	i = 1
	for t in ["Low", "Neutral", "Good"]:
		var b := _toggle(t, row3)
		var v := i
		b.pressed.connect(func(): mood = v; _refresh())
		mood_buttons.append(b)
		i += 1
	box.add_child(row3)

	var start := Button.new()
	start.text = "Start session"
	start.custom_minimum_size = Vector2(0, 64)
	start.add_theme_font_size_override("font_size", 22)
	start.pressed.connect(_start)
	box.add_child(start)

	var prof := Button.new()
	prof.text = "Profile and assessments"
	prof.custom_minimum_size = Vector2(0, 52)
	prof.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/profile.tscn"))
	box.add_child(prof)

	var row4 := HBoxContainer.new()
	row4.add_theme_constant_override("separation", 10)
	var rep := Button.new()
	rep.text = "Reports"
	rep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep.custom_minimum_size = Vector2(0, 48)
	rep.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/reports.tscn"))
	row4.add_child(rep)
	var sett := Button.new()
	sett.text = "Settings"
	sett.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sett.custom_minimum_size = Vector2(0, 48)
	sett.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/settings.tscn"))
	row4.add_child(sett)
	box.add_child(row4)

	info = Label.new()
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info.add_theme_font_size_override("font_size", 14)
	box.add_child(info)
	_refresh()


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	return l


func _toggle(t: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = t
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(150, 44)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b


func _refresh() -> void:
	var durs := [300, 600, 1200]
	for i in dur_buttons.size():
		dur_buttons[i].button_pressed = durs[i] == duration_s
	for i in alert_buttons.size():
		alert_buttons[i].button_pressed = i + 1 == alertness
	for i in mood_buttons.size():
		mood_buttons[i].button_pressed = i + 1 == mood
	var p: Dictionary = Profile.progression
	var due := 0
	var baseline := 0
	for spec in Tasks.all():
		match Profile.assessment_status(spec.id):
			"baseline": baseline += 1
			"due": due += 1
	var hint := ""
	if baseline > 0:
		hint = "%d task%s need a baseline assessment (see Profile)." % [baseline, "s" if baseline > 1 else ""]
	elif due > 0:
		hint = "%d reassessment%s due (see Profile)." % [due, "s" if due > 1 else ""]
	info.text = "XP %d   Level %d   Streak %d days\n%s" % [int(p.get("xp", 0)), int(p.get("level", 1)), int(p.get("streak_days", 0)), hint]


func _start() -> void:
	Profile.pending_session = {"duration_s": duration_s, "alertness": alertness, "mood": mood}
	get_tree().change_scene_to_file("res://ui/session.tscn")
