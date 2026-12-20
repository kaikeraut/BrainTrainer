extends RefCounted

static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var col := HowToPictures.column(pic, 8)
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in [["back", "back"], ["1", "1"], ["0", "0"], ["0", "6"]][index]:
		var card := TextureRect.new()
		card.texture = load("res://ui/flip/%s.svg" % id)
		card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		card.custom_minimum_size = Vector2.ONE * UIStyle.px(80)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(card)
	col.add_child(row)
	col.add_child(UI.label(["One turn", "Pair found!", "3 pairs in 3 turns", "Look closely"][index], "Heading", true, HORIZONTAL_ALIGNMENT_CENTER))
	return pic
