extends Control
## Session summary (F4.7, F8.5): per-run results, points, unlocks and achievements.
## Wording stays motivation-safe (F8.9): no negative judgements.


func _ready() -> void:
	var s: Dictionary = Profile.last_session_summary
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 14)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 28)
	scroll.add_child(margin)
	margin.add_child(box)
	box.add_child(_pad())
	var title := Label.new()
	title.text = "Session complete" if not s.get("stopped_early", false) else "Session ended early"
	if s.get("time_up", false) and int(s.get("runs", 0)) < int(s.get("runs_planned", 0)):
		title.text = "Time is up"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)

	var head := Label.new()
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_font_size_override("font_size", 20)
	head.text = "Trials %d   Accuracy %d%%   Points +%d\nXP %d   Level %d   Streak %d day%s" % [
		int(s.get("trials", 0)), int(round(float(s.get("accuracy", 0.0)) * 100)), int(s.get("points", 0)),
		int(Profile.progression.get("xp", 0)), int(Profile.progression.get("level", 1)),
		int(Profile.progression.get("streak_days", 0)), "s" if int(Profile.progression.get("streak_days", 0)) != 1 else ""]
	box.add_child(head)

	box.add_child(_header("Runs"))
	for r in s.get("run_summaries", []):
		var spec := Tasks.get_spec(str(r["task_id"]))
		var l := Label.new()
		l.add_theme_font_size_override("font_size", 18)
		l.text = "%s  (%s)\n    accuracy %d%%   reach %d%%" % [spec.display_name if spec else r["task_id"], str(r["slot"]).capitalize(),
			int(round(float(r["accuracy"]) * 100)), int(round(float(r["reach"]) * 100))]
		box.add_child(l)

	if not s.get("new_unlocks", []).is_empty():
		box.add_child(_header("Unlocked"))
		for id in s["new_unlocks"]:
			var spec := Tasks.get_spec(str(id))
			box.add_child(_line("New task: %s" % (spec.display_name if spec else id)))
	if not s.get("new_achievements", []).is_empty():
		box.add_child(_header("Achievements"))
		for id in s["new_achievements"]:
			box.add_child(_line(str(Achievements.RULES.get(id, id))))

	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 16)
	hint.text = "Points and levels are game progress. Your cognitive profile only changes through assessments."
	box.add_child(hint)

	var again := Button.new()
	again.text = "Another session"
	again.custom_minimum_size = Vector2(0, 56)
	again.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/main.tscn"))
	box.add_child(again)
	var prof := Button.new()
	prof.text = "Profile"
	prof.custom_minimum_size = Vector2(0, 48)
	prof.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/profile.tscn"))
	box.add_child(prof)
	box.add_child(_pad())


func _header(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 24)
	return l


func _line(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	return l


func _pad() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 24)
	return c
