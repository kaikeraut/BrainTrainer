extends RefCounted

const Listening = preload("res://ui/howto/pics/listening.gd")


static func make(index: int, ctx: Dictionary) -> Control:
	if index >= 2:
		return Listening.make(index, ctx)   # same example, choices and difficulty rule
	var pic := HowToPictures.root()
	var col := HowToPictures.column(pic, 12)
	if index == 0:
		var tile := GameTile.make("reading", 48)
		tile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(tile)
		col.add_child(UI.label(Listening.MESSAGE, "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		col.add_child(UI.label("Ready for the questions?", "Body", true, HORIZONTAL_ALIGNMENT_CENTER))
		var done := HowToPictures.key("Done", true, 48)
		done.custom_minimum_size.x = UIStyle.px(180)
		done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		col.add_child(done)
	return pic
