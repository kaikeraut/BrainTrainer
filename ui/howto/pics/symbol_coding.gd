extends RefCounted
## How-to-play pictures for Symbol Coding (round 8, change 1, 15 Dec; words and
## pictures in mockup 9): the key as presentations/stimuli/symbol_code.gd draws it
## (its colours, corners and type sizes), the big symbol, and choice_card's number
## buttons in its 3 columns, the right one lit green as in mockups 6 and 7.

const SymbolCode := preload("res://presentations/stimuli/symbol_code.gd")
const LIT_BG := Color("#0F2E26")   # a right answer's key (keyset_stream), as in mockups 6 and 7
const KEY := ["⌂", "∆", "◊", "⊕", "⌘"]
const NEW_SYMBOL := "♪"


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := Control.new()
	pic.custom_minimum_size.y = UIStyle.px(220)
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", UIStyle.px(6))
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(col)
	match index:
		0, 2:   # the key: ⌂ 1, ∆ 2, ◊ 3, ⊕ 4, ⌘ 5 (card 3: the same key again)
			col.add_child(_key(KEY))
		1:   # a big ◊ in the middle, with the 3 button lit
			col.add_child(_key(KEY))
			var probe := Glyph.new()
			probe.text = KEY[2]
			probe.max_size = UIStyle.px(64)
			probe.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(probe)
			var grid := GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", UIStyle.px(10))
			grid.add_theme_constant_override("v_separation", UIStyle.px(8))
			grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for i in KEY.size():
				grid.add_child(_button(str(i + 1), i == 2))
			col.add_child(grid)
		_:   # the key with a 6th pair, ♪ 6, ringed; the old pairs in the same places
			var k := _key(KEY + [NEW_SYMBOL])
			k.ringed = KEY.size()
			col.add_child(k)
	return pic


static func _key(symbols: Array) -> Legend:
	var k := Legend.new()
	k.symbols = symbols
	k.cell = SymbolCode.LEGEND_BG
	return k


static func _button(text: String, lit: bool) -> Button:
	## choice_card's option tile at the cards' size (16 px text, as in mockup 6).
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, UIStyle.px(40))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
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


class Legend extends Control:
	## symbol_code.gd's key: one cell per pair, the symbol with its number under it
	## in yellow. The game's sizes (96 px cells 10 px apart, 10 px corners, 8 / 6 px
	## padding, 44 px symbols, 28 px numbers) are scaled so that 6 pairs fit the width;
	## 5 pairs use the same cells, so the old pairs keep their size when a 6th joins.
	## ringed: index of a pair drawn with a blue-green ring (-1 = none).
	const DIGIT := Color(0.96, 0.80, 0.22)   # as symbol_code.gd's numbers
	var symbols: Array = []
	var ringed := -1
	var cell := Color(0.2, 0.23, 0.3)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _scale() -> float:
		return minf(1.0, (size.x - 5 * 10.0) / (6 * 96.0)) if size.x > 0.0 else 1.0

	func _lines(k: float) -> Array:
		var font := get_theme_default_font()
		var out: Array = []
		for i in symbols.size():
			var s := TextLine.new()
			s.add_string(str(symbols[i]), font, int(44 * k))
			var d := TextLine.new()
			d.add_string(str(i + 1), font, int(28 * k))
			out.append([s, d])
		return out

	func _rows(lines: Array) -> Vector2:
		## The height of the symbol row and of the number row: the tallest of each,
		## so every number sits on the same line.
		var out := Vector2.ZERO
		for pair in lines:
			out = Vector2(maxf(out.x, pair[0].get_size().y), maxf(out.y, pair[1].get_size().y))
		return out

	func _get_minimum_size() -> Vector2:
		var rows := _rows(_lines(1.0))
		return Vector2(0, ceilf(rows.x + rows.y + 6 + 2 + 6))

	func _draw() -> void:
		var k := _scale()
		var lines := _lines(k)
		var rows := _rows(lines)
		var w := 96.0 * k
		var gap := 10.0 * k
		var h := rows.x + rows.y + (6 + 2 + 6) * k
		var x := (size.x - w * symbols.size() - gap * (symbols.size() - 1)) / 2.0
		var y := (size.y - h) / 2.0
		var sb := StyleBoxFlat.new()
		sb.bg_color = cell
		sb.set_corner_radius_all(maxi(2, int(round(10 * k))))
		sb.anti_aliasing = true
		for i in symbols.size():
			var r := Rect2(x + i * (w + gap), y, w, h)
			draw_style_box(sb, r)
			if i == ringed:
				var ring := sb.duplicate() as StyleBoxFlat
				ring.draw_center = false
				ring.border_color = UIStyle.ACCENT
				ring.set_border_width_all(UIStyle.px(3))
				draw_style_box(ring, r)
			var s: TextLine = lines[i][0]
			var d: TextLine = lines[i][1]
			var sy := y + 6 * k + (rows.x - s.get_size().y) / 2.0
			var dy := y + 6 * k + rows.x + 2 * k + (rows.y - d.get_size().y) / 2.0
			s.draw(get_canvas_item(), Vector2(r.position.x + (w - s.get_size().x) / 2.0, sy).round(), UIStyle.TEXT)
			d.draw(get_canvas_item(), Vector2(r.position.x + (w - d.get_size().x) / 2.0, dy).round(), DIGIT)


class Glyph extends Control:
	## The big symbol in the middle (symbol_code.gd's probe), centred, as large as
	## the space allows (up to max_size): the font size is at most the space's height,
	## as a symbol's ink is about 3/4 of it.
	var text := ""
	var max_size := 96

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var line := TextLine.new()
		line.add_string(text, get_theme_default_font(), int(minf(max_size, size.y)))
		line.draw(get_canvas_item(), ((size - line.get_size()) / 2.0).round(), UIStyle.TEXT)
