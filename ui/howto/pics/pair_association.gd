extends RefCounted
## How-to-play pictures for Pair Association (round 8, change 1, 15 Dec; words and
## pictures in mockup 9): the pairs in white, as the game shows them while you
## study ("∞   -   dog"), then a symbol alone with choice_card's four word buttons,
## the right one lit green as in mockups 6 and 7.

const LIT_BG := Color("#0F2E26")   # a right answer's key (keyset_stream), as in mockups 6 and 7
const FIRST_LIST := [["∞", "dog"], ["♪", "river"], ["⌂", "apple"]]
const NEW_LIST := [["◊", "garden"], ["≈", "rocket"], ["⊕", "candle"], ["∆", "basket"]]
const CHOICES := ["river", "dog", "apple", "castle"]


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := Control.new()
	pic.custom_minimum_size.y = UIStyle.px(220)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", UIStyle.px(12))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(col)
	match index:
		0:   # the symbol ∞ next to the word dog
			col.add_child(_pairs([FIRST_LIST[0]], 36))
		1:   # three pairs: ∞ dog, ♪ river, ⌂ apple
			col.add_child(_pairs(FIRST_LIST, 26))
		2:   # ∞ alone, with the buttons river, dog, apple and castle; dog lit
			var probe := Glyph.new()
			probe.text = FIRST_LIST[0][0]
			probe.max_size = UIStyle.px(72)
			probe.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(probe)
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", UIStyle.px(12))
			grid.add_theme_constant_override("v_separation", UIStyle.px(10))
			grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for w in CHOICES:
				grid.add_child(_button(w, w == FIRST_LIST[0][1]))
			col.add_child(grid)
		_:   # a new list of pairs (one pair longer)
			col.add_child(_pairs(NEW_LIST, 26))
	return pic


static func _pairs(pairs: Array, font_px: float) -> GridContainer:
	## The study screen's "symbol   -   word" in white, one pair a line, the dashes
	## lined up.
	var fs := UIStyle.px(font_px)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", int(fs * 0.75))   # the three spaces either side
	grid.add_theme_constant_override("v_separation", UIStyle.px(4))
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in pairs:
		for part in [[p[0], HORIZONTAL_ALIGNMENT_RIGHT], ["-", HORIZONTAL_ALIGNMENT_CENTER], [p[1], HORIZONTAL_ALIGNMENT_LEFT]]:
			var l := Label.new()
			l.text = str(part[0])
			l.horizontal_alignment = part[1]
			l.size_flags_horizontal = Control.SIZE_FILL
			l.add_theme_font_size_override("font_size", fs)
			l.add_theme_color_override("font_color", Color.WHITE)
			grid.add_child(l)
	return grid


static func _button(text: String, lit: bool) -> Button:
	## choice_card's option tile at the cards' size (mockup 6: 48 px high, 16 px text).
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, UIStyle.px(48))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.clip_text = true
	b.add_theme_font_override("font", UIStyle.bold_font())
	b.add_theme_font_size_override("font_size", UIStyle.px(16))
	var sb := PresentationBase.tile_style(UIStyle.SURFACE_HI)
	sb.border_color = UIStyle.BORDER
	sb.set_border_width_all(2)
	if lit:
		sb.bg_color = LIT_BG
		sb.border_color = UIStyle.SUCCESS
		sb.set_border_width_all(UIStyle.px(2))
	sb.border_width_bottom = UIStyle.px(3)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	var fg := PresentationBase.text_on(UIStyle.SURFACE_HI)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(st, fg)
	return b


class Glyph extends Control:
	## One big symbol in white, centred, as large as the space allows (up to max_size):
	## the font size is at most the space's height, as a symbol's ink is about 3/4 of it.
	var text := ""
	var max_size := 96

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var line := TextLine.new()
		line.add_string(text, get_theme_default_font(), int(minf(max_size, size.y)))
		line.draw(get_canvas_item(), ((size - line.get_size()) / 2.0).round(), Color.WHITE)
