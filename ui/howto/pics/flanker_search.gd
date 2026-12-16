extends RefCounted
## How-to-play pictures for Flanker Search (round 8, change 1, 15 Dec; words and
## pictures in mockup 9). The arrows come from the game's own renderer
## (presentations/stimuli/arrows.gd), the buttons have choice_card's look and the
## game's labels, and the right one is lit green as in mockups 6 and 7.

const ArrowRow := preload("res://presentations/stimuli/arrows.gd")
const LIT_BG := Color("#0F2E26")   # a right answer's key (keyset_stream), as in mockups 6 and 7
const LEFT := "<  LEFT"            # the game's labels (tasks/flanker_search.json)
const RIGHT := "RIGHT  >"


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
		0:   # a row of 3 arrows, all pointing right; the middle one circled
			col.add_child(_row(1, "right", "right", true))
		1:   # the same row, with the RIGHT > button lit
			col.add_child(_row(1, "right", "right"))
			col.add_child(_buttons("right"))
		2:   # → ← →, with the < LEFT button lit
			col.add_child(_row(1, "left", "right"))
			col.add_child(_buttons("left"))
		_:   # a row of 5 arrows, the middle one pointing right (the others the other way)
			col.add_child(_row(2, "right", "left"))
	return pic


static func _row(per_side: int, middle: String, sides: String, ring := false) -> Control:
	## The game's arrow row, filling the height the buttons leave.
	var row: ArrowRow = RingedRow.new() if ring else ArrowRow.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_stimulus({"direction": middle, "flanker_direction": sides, "left_flankers": per_side, "right_flankers": per_side})
	return row


static func _buttons(lit: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UIStyle.px(12))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_button(LEFT, lit == "left"))
	row.add_child(_button(RIGHT, lit == "right"))
	return row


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


class RingedRow extends "res://presentations/stimuli/arrows.gd":
	## The game's arrow row with a blue-green ring round the middle arrow (card 1).
	func _draw() -> void:
		super()
		var n := left_n + 1 + right_n
		var cell := minf(size.x * 0.92 / float(n), minf(size.y * 0.5, 150.0))   # as arrows.gd lays out the row
		var c := Vector2((size.x - cell * n) / 2.0 + cell * (left_n + 0.5), size.y / 2.0)
		draw_arc(c, cell * 0.5, 0.0, TAU, 72, UIStyle.ACCENT, UIStyle.px(2.5), true)
