extends Control
## Settings screen: accessibility (F11.4, F12.2), handedness, sound, data reset.


func _ready() -> void:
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
	title.text = "Settings"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	box.add_child(title)

	box.add_child(_label("Text size"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var scales := [0.85, 1.0, 1.15, 1.3]
	var names := ["Small", "Normal", "Large", "Larger"]
	var sbtns: Array[Button] = []
	for i in scales.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 48)
		b.button_pressed = is_equal_approx(float(Settings.get_value("font_scale")), scales[i])
		var v: float = scales[i]
		b.pressed.connect(func():
			Settings.set_value("font_scale", v)
			for j in sbtns.size():
				sbtns[j].button_pressed = is_equal_approx(scales[j], v))
		row.add_child(b)
		sbtns.append(b)
	box.add_child(row)

	box.add_child(_check("Colour-blind friendly colours", "colorblind"))
	box.add_child(_check("Reduce motion and flashing", "reduced_motion"))
	box.add_child(_check("Feedback sounds", "sound"))

	var hand := CheckButton.new()
	hand.text = "Left-handed layout"
	hand.add_theme_font_size_override("font_size", 20)
	hand.button_pressed = Settings.left_handed()
	hand.toggled.connect(func(on): Settings.set_value("handedness", "left" if on else "right"))
	box.add_child(hand)

	box.add_child(_label("Data"))
	var where := Label.new()
	where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	where.add_theme_font_size_override("font_size", 14)
	where.text = "Everything stays on this device in:\n" + Store.abs_path() + "\nNo account, no upload. Delete the folder to erase all data."
	box.add_child(where)

	var back := Button.new()
	back.text = "Back"
	back.custom_minimum_size = Vector2(0, 56)
	back.pressed.connect(func(): get_tree().change_scene_to_file("res://ui/main.tscn"))
	box.add_child(back)
	box.add_child(_pad())


func _check(text: String, key: String) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.add_theme_font_size_override("font_size", 20)
	c.button_pressed = bool(Settings.get_value(key))
	c.toggled.connect(func(on): Settings.set_value(key, on))
	return c


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 24)
	return l


func _pad() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 24)
	return c
