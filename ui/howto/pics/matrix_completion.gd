extends RefCounted
## How-to-play pictures for Matrix Completion (round 8, 15 Dec; mockup 9 has the
## words and what each picture shows). Grid and choices are drawn by the game's
## own renderer (presentations/stimuli/matrix.gd) and the A to D buttons as
## choice_card.gd builds them.
##   0  a 3 by 3 grid of shapes, the last one a "?"
##   1  the same grid, each row marked 1, 2, 3 dots
##   2  the grid with the four choices A to D under it, the C button lit
##   3  a grid where the shape changes along the rows and the colour down the
##      columns
## A lit button turns green, as in mockups 6 and 7.

const ID := "matrix_completion"
const GridView := preload("res://presentations/stimuli/matrix.gd")
const OPTIONS := ["A", "B", "C", "D"]
## The choices in picture 2: C (3 dots) fits; 2 dots, 3 squares and 1 dot don't.
const CHOICES := [{"shape": "circle", "count": 2}, {"shape": "square", "count": 3},
		{"shape": "circle", "count": 3}, {"shape": "circle", "count": 1}]


static func make(index: int, _ctx: Dictionary) -> Control:
	match index:
		0:
			return _picture([_grid(_dots(), [])], null)
		1:
			return _picture([_grid(_dots(), ["1, 2, 3", "1, 2, 3", "1, 2, ?"])], null)
		2:
			return _picture([_with_choices(_dots())], _keys(OPTIONS, "C", false, 4))
		_:
			return _picture([_grid(_shape_and_colour(), [])], null)


static func _dots() -> Array:
	## Every row 1, 2, then 3 blue dots; the last cell is the "?".
	var cells: Array = []
	for i in 8:
		cells.append({"shape": "circle", "count": i % 3 + 1, "fill": "filled", "color": 0})
	cells.append({})
	return cells


static func _shape_and_colour() -> Array:
	## Circle, square, triangle along each row; one colour per row.
	var cells: Array = []
	for i in 8:
		cells.append({"shape": ["circle", "square", "triangle"][i % 3], "count": 1, "fill": "filled", "color": floori(i / 3.0)})
	cells.append({})
	return cells


static func _grid(cells: Array, row_notes: Array) -> Control:
	## The game's renderer drawing only its grid, as big as the room allows; with
	## row_notes, a short note to the right of each row. The renderer puts its
	## grid in the top 64 % of its height, so it gets the height that makes the
	## grid fill the room (it draws nothing below the grid).
	var m := GridView.new()
	m.set_stimulus({"kind": "matrix", "cells": cells, "candidates": [], "labels": []})
	var note_w := UIStyle.px(48) if not row_notes.is_empty() else 0
	var box := _hold(m, func(room: Vector2) -> Rect2:
		var side := minf(room.y, room.x - note_w)
		return Rect2(0, (room.y - side) / 2.0, room.x - note_w, side / 0.64))
	if not row_notes.is_empty():
		box.draw.connect(func(): _draw_notes(box, m, row_notes))
	return box


static func _draw_notes(box: Control, m: Control, notes: Array) -> void:
	## Notes beside the rows: the theme's font, small and muted.
	var cell := m.size.y * 0.64 / 3.0
	var x := m.position.x + (m.size.x + 3.0 * cell) / 2.0 + UIStyle.px(8)
	var font := box.get_theme_default_font()
	var fs := UIStyle.px(13)
	for r in notes.size():
		var y := m.position.y + (r + 0.5) * cell + fs * 0.35
		box.draw_string(font, Vector2(x, y), str(notes[r]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIStyle.MUTED)


static func _with_choices(cells: Array) -> Control:
	## The game's renderer as in the game: grid on top, choices A to D under it.
	var cands: Array = []
	for c in CHOICES:
		cands.append({"shape": c["shape"], "count": c["count"], "fill": "filled", "color": 0})
	var m := GridView.new()
	m.set_stimulus({"kind": "matrix", "cells": cells, "candidates": cands, "labels": OPTIONS})
	return _hold(m, func(room: Vector2) -> Rect2: return Rect2(Vector2.ZERO, room))


static func _hold(m: Control, place: Callable) -> Control:
	## A box that takes the picture's room and puts the renderer where
	## place(room) says. The renderer stays hidden until it has a size: at size 0
	## its "?" would get no font size.
	var box := Control.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.visible = false
	box.add_child(m)
	box.resized.connect(func():
		var r: Rect2 = place.call(box.size)
		m.position = r.position
		m.size = r.size
		m.visible = r.size.x >= 1.0 and r.size.y >= 1.0)
	return box


# ---- the picture and its answer buttons (the same block in each picture script) ----

const DIM := 0.35                    # choice_card.gd dims the other buttons this much
const LIT_FILL := Color("#0F2E26")   # a lit plain button (mockups 6 and 7)


static func _picture(parts: Array, keys: Control) -> VBoxContainer:
	## The game's view on top (the parts that expand share the room), its buttons
	## below. 220 px tall and as wide as the card; takes no taps.
	var pic := VBoxContainer.new()
	pic.custom_minimum_size.y = UIStyle.px(220)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.add_theme_constant_override("separation", UIStyle.px(10))
	for p in parts:
		pic.add_child(p)
	if keys != null:
		pic.add_child(keys)
	_quiet(pic)
	return pic


static func _quiet(n: Node) -> void:
	## A picture takes no tap and no drag, so the page under it still scrolls.
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		(n as Control).focus_mode = Control.FOCUS_NONE
	for c in n.get_children():
		_quiet(c)


static func _keys(ids: Array, lit: String, dim_others: bool, columns: int, tall := 40) -> GridContainer:
	## The game's answer buttons, labels and colours from its task file. `lit` is
	## the right one ("" for none); dim_others dims the rest (all of them if none
	## is lit).
	var spec: TaskSpec = Tasks.get_spec(ID)
	var params: Dictionary = spec.default_presentation().get("params", {}) if spec != null else {}
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", UIStyle.px(8))
	grid.add_theme_constant_override("v_separation", UIStyle.px(8))
	for id in ids:
		var k := _key(str(id), params, str(id) == lit, tall)
		if dim_others and str(id) != lit:
			k.modulate.a = DIM
		grid.add_child(k)
	return grid


static func _key(id: String, params: Dictionary, lit: bool, tall: int) -> Button:
	## One button as choice_card.gd builds it, smaller. Lit: a plain button turns
	## green as in mockups 6 and 7; a colour button keeps its colour, green ring.
	var col = params.get("option_colors", {}).get(id, null)
	var bg: Color = Settings.color_for(str(col), UIStyle.SURFACE_HI) if col != null else UIStyle.SURFACE_HI
	var sb := PresentationBase.tile_style(bg, 14)
	if col == null:
		sb.border_color = UIStyle.BORDER
		sb.set_border_width_all(2)
		sb.border_width_bottom = UIStyle.px(3)
	if lit and col == null:
		sb.bg_color = LIT_FILL
		sb.border_color = UIStyle.SUCCESS
		sb.set_border_width_all(UIStyle.px(2))
		sb.border_width_bottom = UIStyle.px(3)
	elif lit:
		sb.border_color = UIStyle.SUCCESS
		sb.set_border_width_all(UIStyle.px(3))
	var b := Button.new()
	b.text = str(params.get("option_labels", {}).get(id, id))
	b.clip_text = true
	b.custom_minimum_size.y = UIStyle.px(tall)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font", UIStyle.bold_font())
	b.add_theme_font_size_override("font_size", UIStyle.px(15 if tall < 48 else 16))
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	var fg := PresentationBase.text_on(sb.bg_color)
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(st, fg)
	return b
