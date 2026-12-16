extends RefCounted
## How-to-play pictures for Vigilance Stream (round 8, change 1, 15 Dec; words and
## pictures in mockup 9): the letters in white as the game shows them, and
## keyset_stream's TAP key, lit green for an X and dim for any other letter.

const LIT_BG := Color("#0F2E26")   # a right answer's key (keyset_stream), as in mockups 6 and 7
const TAP := "TAP"                 # the game's label (tasks/vigilance_stream.json)
const LINE := ["A", "M", "X", "R"]
const LONG_LINE := ["D", "M", "B", "R", "T", "A", "L", "N", "X", "S", "H"]


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := Control.new()
	pic.custom_minimum_size.y = UIStyle.px(220)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", UIStyle.px(12))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(col)
	match index:
		0:   # letters in a line: A, M, X, R
			col.add_child(_letters(LINE, 56))
		1:   # a big X, with the TAP button lit
			col.add_child(_letters(["X"], 72))
			col.add_child(_tap_key("lit"))
		2:   # a big K, the TAP button dim
			col.add_child(_letters(["K"], 72))
			col.add_child(_tap_key("dim"))
		_:   # a long line of letters with one X
			col.add_child(_letters(LONG_LINE, 56))
	return pic


static func _letters(letters: Array, max_px: float) -> Letters:
	var l := Letters.new()
	l.letters = letters
	l.max_size = UIStyle.px(max_px)
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return l


static func _tap_key(look: String) -> Button:
	## keyset_stream's key at the cards' size (mockup 6: 48 px high, 16 px text):
	## "lit" green, "dim" faded as choice_card fades the buttons not to tap.
	var b := Button.new()
	b.text = TAP
	b.custom_minimum_size = Vector2(0, UIStyle.px(48))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_font_override("font", UIStyle.bold_font())
	b.add_theme_font_size_override("font_size", UIStyle.px(16))
	var sb := PresentationBase.tile_style(UIStyle.SURFACE_HI)
	sb.border_color = UIStyle.BORDER
	sb.set_border_width_all(2)
	if look == "lit":
		sb.bg_color = LIT_BG
		sb.border_color = UIStyle.SUCCESS
		sb.set_border_width_all(UIStyle.px(2))
	sb.border_width_bottom = UIStyle.px(3)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(st, UIStyle.TEXT)
	if look == "dim":
		b.modulate.a = 0.35
	return b


class Letters extends Control:
	## Letters in white (the game's text renderer), spread evenly along the width,
	## as large as the space allows (up to max_size).
	var letters: Array = []
	var max_size := 96

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var n := maxi(1, letters.size())
		var slot := size.x / n
		var fs := int(minf(max_size, minf(slot * 0.8, size.y / 1.4)))
		for i in letters.size():
			var line := TextLine.new()
			line.add_string(str(letters[i]), get_theme_default_font(), fs)
			var at := Vector2(slot * (i + 0.5) - line.get_size().x / 2.0, (size.y - line.get_size().y) / 2.0)
			line.draw(get_canvas_item(), at.round(), Color.WHITE)
