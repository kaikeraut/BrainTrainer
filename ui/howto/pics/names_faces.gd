extends RefCounted

const Face = preload("res://presentations/stimuli/face.gd")

static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var col := HowToPictures.column(pic, 6)
	if index == 3:
		var row := UI.hbox(4)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		for i in 4:
			row.add_child(Face.picture(i, 65))
		col.add_child(row)
		col.add_child(UI.label("4 people → 6 people → 8 people", "Body", true, HORIZONTAL_ALIGNMENT_CENTER))
	else:
		col.add_child(Face.picture(0, 115))
		if index == 0:
			col.add_child(UI.label("Meera", "Heading", true, HORIZONTAL_ALIGNMENT_CENTER))
			col.add_child(UI.label("Plays the violin", "Body", true, HORIZONTAL_ALIGNMENT_CENTER))
		else:
			col.add_child(HowToPictures.key("Meera" if index == 1 else "Plays the violin", true, 48))
	return pic
