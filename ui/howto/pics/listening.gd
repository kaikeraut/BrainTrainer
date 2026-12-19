extends RefCounted
## How-to-play pictures for Listening (v2 item 4, 18 Dec; approved mockup): the voice and
## a message, the listening screen (heard once, no words), a question with the right
## answer lit, and the next message one sentence longer or shorter.

const MESSAGE := "Meet Ravi at the park at 7:15. Bring the blue folder."
const CHOICES := ["Bank", "Park", "Station", "Cafe"]


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var col := HowToPictures.column(pic, 12)
	match index:
		0:   # the voice reads a message
			col.add_child(_speaker(72))
			var bubble := PanelContainer.new()
			bubble.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE_HI, 14, UIStyle.BORDER, 1, 14, 10))
			bubble.custom_minimum_size.x = UIStyle.px(250)
			bubble.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var l := UI.label("\"%s\"" % MESSAGE, "Body", true, HORIZONTAL_ALIGNMENT_CENTER)
			bubble.add_child(l)
			col.add_child(bubble)
		1:   # once only: Listen carefully, the time bar
			col.add_child(_speaker(80))
			var t := UI.label("Listen carefully", "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER)
			col.add_child(t)
			var bv := UI.vbox(4)
			bv.custom_minimum_size.x = UIStyle.px(220)
			bv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var bar := UIBar.new(0.3, UIStyle.ACCENT, 6)
			bar.track = UIStyle.SURFACE_HI
			bv.add_child(bar)
			var times := UI.hbox(0)
			var now := _small("0:04")
			now.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			times.add_child(now)
			times.add_child(_small("0:13"))
			bv.add_child(times)
			col.add_child(bv)
		2:   # a question, Park lit
			var q := UI.label("Where do you meet Ravi?", "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER)
			col.add_child(q)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", UIStyle.px(10))
			grid.add_theme_constant_override("v_separation", UIStyle.px(8))
			grid.custom_minimum_size.x = UIStyle.px(240)
			grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			for w in CHOICES:
				grid.add_child(HowToPictures.key(w, w == "Park", 44))
			col.add_child(grid)
		_:   # all right: a sentence longer; 2 or more wrong: a sentence shorter
			col.add_child(_change("All 3 right", "1 sentence longer", true))
			col.add_child(_change("2 or more wrong", "1 sentence shorter", false))
	return pic


static func _speaker(px: float) -> Control:
	## The listening screen's teal circle with its speaker and rings, standing still.
	var c := CenterContainer.new()
	var circle := PanelContainer.new()
	circle.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.ACCENT_DIM, px / 2.0, UIStyle.ACCENT_MID, 2, 0, 0))
	circle.custom_minimum_size = Vector2(UIStyle.px(px), UIStyle.px(px))
	var ic := UI.centered_icon("volume", UIStyle.ACCENT, px * 0.5)
	circle.add_child(ic)
	c.add_child(circle)
	return c


static func _change(what: String, next: String, up: bool) -> HBoxContainer:
	## "All 3 right" then an arrow and "1 sentence longer" in a teal (up) or amber pill.
	var row := UI.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var w := UI.label(what, "Body")
	w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(w)
	var colr := UIStyle.ACCENT if up else UIStyle.PROGRESS
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.ACCENT_DIM if up else UIStyle.PROGRESS_DIM, 999, Color(0, 0, 0, 0), 0, 12, 6))
	var cr := UI.hbox(6)
	var ic := UI.icon("arrow_up" if up else "arrow_down", colr, 16)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(ic)
	var l := UI.label(next, "Small")
	l.add_theme_color_override("font_color", colr)
	cr.add_child(l)
	chip.add_child(cr)
	row.add_child(chip)
	return row


static func _small(text: String) -> Label:
	var l := UI.label(text, "Tiny", false, HORIZONTAL_ALIGNMENT_RIGHT)
	l.add_theme_color_override("font_color", UIStyle.MUTED)
	return l
