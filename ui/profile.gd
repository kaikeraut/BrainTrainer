extends Control
## Cognitive profile screen (F3.5, F7): per-skill self-index, trend and reach,
## plus one assessment button per task with its baseline/due status.


func _ready() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 12)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 28)
	scroll.add_child(margin)
	margin.add_child(box)
	box.add_child(_pad())

	var title := Label.new()
	title.text = "Your profile"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	box.add_child(title)
	var note := Label.new()
	note.text = "Index 100 = your own baseline. Each 15 points is one typical session-to-session spread.\nReach = how far into a task's difficulty range you train."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 16)
	box.add_child(note)

	var rows := Store.read_all("assessments")
	var profile := AbilityIndex.skill_profile(Tasks.all(), rows)
	box.add_child(_header("Skills"))
	for sk in Tasks.primary_skills():
		var line := Label.new()
		line.add_theme_font_size_override("font_size", 20)
		var reach := 0.0
		for spec in Tasks.all():
			if spec.data["targets"]["primary"].has(sk) and Profile.difficulty_state.has(spec.id):
				reach = maxf(reach, float(Profile.difficulty_state[spec.id]["reach"]))
		var text := "%s\n    " % Tasks.skill_name(sk)
		if profile.has(sk):
			var p: Dictionary = profile[sk]
			text += "Index %d%s" % [int(round(float(p["index"]))), " (provisional)" if p["provisional"] else ""]
			if p["n_assessments"] >= 3:
				var tr := float(p["trend_per_week"])
				text += "   Trend %s%.1f / week" % ["+" if tr >= 0 else "", tr]
		else:
			text += "Not yet assessed"
		text += "   Reach %d%%" % int(round(reach * 100))
		line.text = text
		box.add_child(line)

	box.add_child(_header("Assessments"))
	for spec in Tasks.all():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 18)
		var st := Profile.assessment_status(spec.id)
		var last := ""
		if Profile.ability_cache.has(spec.id):
			var c: Dictionary = Profile.ability_cache[spec.id]
			last = "  last index %d" % int(round(float(c["self_index"])))
		lbl.text = "%s\n    %s%s" % [spec.display_name, {"baseline": "Baseline needed", "due": "Reassessment due", "ok": "Up to date"}[st], last]
		row.add_child(lbl)
		var b := Button.new()
		b.text = "Assess"
		b.custom_minimum_size = Vector2(140, 56)
		b.pressed.connect(func():
			Profile.pending_session = {"mode": "assessment", "task_id": spec.id}
			get_tree().change_scene_to_file("res://ui/session.tscn"))
		row.add_child(b)
		box.add_child(row)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 56)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/main.tscn"))
	box.add_child(back)
	box.add_child(_pad())


func _header(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 26)
	return l


func _pad() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 24)
	return c
