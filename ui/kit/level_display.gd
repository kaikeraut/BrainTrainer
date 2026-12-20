class_name LevelDisplay
extends RefCounted
## Shared progress readout for Home, Profile and the session summary.


static func caption() -> Label:
	var label := UI.label(Levels.caption(Profile.level()), "Subheading", true)
	label.add_theme_color_override("font_color", UIStyle.ACCENT)
	return label


static func progress() -> VBoxContainer:
	var lv := Profile.level()
	var cost := Levels.cost(lv)
	var into := float(Profile.progression.get("level_xp", 0))
	var col := UI.vbox(6)
	var bar := UI.bar(into / cost, UIStyle.ACCENT, 8)
	bar.track = UIStyle.SURFACE_HI
	col.add_child(bar)
	var row := UI.hbox(6)
	var earned := UI.label("%s / %s XP" % [_number(int(into)), _number(cost)], "Small")
	earned.add_theme_color_override("font_color", UIStyle.TEXT)
	earned.add_theme_font_override("font", UIStyle.bold_font())
	row.add_child(earned)
	row.add_child(UI.label("%s XP to level %d" % [_number(cost - int(into)), lv + 1], "Small", true, HORIZONTAL_ALIGNMENT_RIGHT))
	col.add_child(row)
	return col


static func _number(value: int) -> String:
	var s := str(value)
	return s.insert(s.length() - 3, ",") if s.length() > 3 else s


static func next_reward(parent: Control, photo: ProfilePhoto) -> void:
	var next := Levels.next_level(Profile.level())
	if next == 0:
		parent.add_child(UI.label("Legend is the final look. You can keep gaining levels.", "Small", true))
		return
	var row := UI.hbox(8)
	row.add_child(RewardAvatar.new(People.current_id, next, 54, photo))
	var label := UI.label("Next: %s at level %d" % [Levels.title(next), next], "Body", true)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	parent.add_child(row)


static func celebrate(parent: Control) -> void:
	var lv := Profile.level()
	var color := Color("#e59a63") if lv < 20 else (Color("#b9d1ea") if lv < 35 else Color("#ffbf42"))
	var card := UI.card(parent, "Card", 5)
	card.get_parent().add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE.lerp(color, 0.06), 18, color, 2, 12, 14))
	var row := UI.hbox(14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var avatar := RewardAvatar.current(116)
	row.add_child(UI.icon("sparkle", color, 21))
	row.add_child(avatar)
	row.add_child(UI.icon("sparkle", color, 21))
	card.add_child(row)
	var title := UI.label("New look: " + Levels.title(lv), "Heading", true, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_color", color)
	card.add_child(title)
	card.add_child(UI.label("Level %d · Your new ring is on." % lv, "Small", true, HORIZONTAL_ALIGNMENT_CENTER))
	if not Settings.reduced_motion():
		avatar.pivot_offset = avatar.custom_minimum_size * 0.5
		avatar.scale = Vector2.ONE * 0.65
		avatar.modulate.a = 0.0
		var reveal := avatar.create_tween().set_parallel()
		reveal.tween_property(avatar, "modulate:a", 1.0, 0.32)
		reveal.tween_property(avatar, "scale", Vector2.ONE, 0.72).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
