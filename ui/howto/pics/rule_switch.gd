extends RefCounted
## How-to-play pictures for Rule Switch (round 8, 15 Dec; mockup 9 has the words
## and what each picture shows). The question and the shape are drawn by the
## game's own renderer (presentations/stimuli/color_shape.gd) and the buttons as
## choice_card.gd builds them, card-sized.
##   0  SHAPE? above a red square
##   1  the same, the Square button lit
##   2  COLOUR? above a red square, the Red button lit
##   3  four small screens in a row: SHAPE?, COLOUR?, COLOUR?, SHAPE?, each with
##      the name of the button to tap under it
## A lit plain button turns green as in mockups 6 and 7; a lit colour button
## keeps its colour and gets the game's green ring. The other buttons dim, as
## they do after an answer.

const ID := "rule_switch"
const ShapeView := preload("res://presentations/stimuli/color_shape.gd")
const OPTIONS := ["circle", "square", "red", "blue"]   # the game's buttons, in its order
## Picture 3: question, shape, colour, and the button to tap, for each small screen.
const ROW := [["SHAPE?", "square", "red", "square"], ["COLOUR?", "square", "blue", "blue"],
		["COLOUR?", "circle", "red", "red"], ["SHAPE?", "circle", "blue", "circle"]]


static func make(index: int, _ctx: Dictionary) -> Control:
	match index:
		0:
			return _picture([_screen("SHAPE?", "square", "red")], null)
		1:
			return _picture([_screen("SHAPE?", "square", "red")], _keys(OPTIONS, "square", true, 2))
		2:
			return _picture([_screen("COLOUR?", "square", "red")], _keys(OPTIONS, "red", true, 2))
		_:
			return _picture([_row()], null)


static func _screen(cue: String, shape: String, colour: String) -> Control:
	## The game's renderer with one fixed question and shape, shown at once.
	var v := ShapeView.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.set_stimulus({"kind": "color_shape", "cue": cue, "shape": shape, "color": colour, "pre_cue_ms": 0})
	return v


static func _row() -> Control:
	## Four small screens in a row, the question changing from one to the next,
	## and under each the name of the button to tap.
	var row := Control.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.draw.connect(func(): _draw_row(row))
	return row


static func _draw_row(c: Control) -> void:
	## The renderer's layout, colours and font, scaled into phone-shaped frames.
	## Every question gets the size that fits "COLOUR?"; labels as the theme's
	## small muted text.
	if c.size.x < 1.0 or c.size.y < 1.0:
		return
	var spec: TaskSpec = Tasks.get_spec(ID)
	var labels: Dictionary = spec.default_presentation().get("params", {}).get("option_labels", {}) if spec != null else {}
	var font := c.get_theme_default_font()
	var gap := UIStyle.px(8)
	var slot := (c.size.x - gap * (ROW.size() - 1)) / ROW.size()
	var lab_fs := UIStyle.px(13)
	var lab_h := lab_fs * 1.5
	var fh := minf(slot / 0.5, c.size.y - lab_h)
	var fw := minf(slot, fh * 0.5)
	var top := (c.size.y - fh - lab_h) / 2.0
	var cue_fs := 44
	var widest := font.get_string_size("COLOUR?", HORIZONTAL_ALIGNMENT_LEFT, -1, cue_fs).x
	if widest > fw * 0.84:
		cue_fs = maxi(1, int(cue_fs * fw * 0.84 / widest))
	for i in ROW.size():
		var s: Array = ROW[i]
		var x := i * (slot + gap)
		var r := Rect2(x + (slot - fw) / 2.0, top, fw, fh)
		c.draw_style_box(UIStyle.box(UIStyle.GROUND, 12, UIStyle.BORDER, 2), r)
		c.draw_string(font, Vector2(r.position.x, r.position.y + fh * 0.18 + cue_fs * 0.35), str(s[0]), HORIZONTAL_ALIGNMENT_CENTER, fw, cue_fs, ShapeView.CUE_COLOR)
		var col: Color = Settings.color_for(str(s[2]), ShapeView.COLORS.get(str(s[2]), Color.WHITE))
		var half := fw * 0.2
		var mid := Vector2(r.position.x + fw / 2.0, r.position.y + fh * 0.6)
		if str(s[1]) == "square":
			c.draw_rect(Rect2(mid - Vector2(half, half), Vector2(2.0 * half, 2.0 * half)), col, true)
		else:
			c.draw_circle(mid, half, col, true, -1.0, true)
		var lab := str(labels.get(s[3], str(s[3]).capitalize()))
		c.draw_string(font, Vector2(x, r.end.y + lab_fs * 1.25), lab, HORIZONTAL_ALIGNMENT_CENTER, slot, lab_fs, UIStyle.MUTED)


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
