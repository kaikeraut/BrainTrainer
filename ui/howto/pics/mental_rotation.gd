extends RefCounted
## How-to-play pictures for Mental Rotation (round 8, 15 Dec; mockup 9 has the
## words and what each picture shows). The two shapes are drawn by the game's own
## renderer (presentations/stimuli/shape_pair.gd: dark panel, blue blocks, the
## right one turned) and the two buttons as choice_card.gd builds them.
##   0  two block shapes side by side
##   1  a shape and the same shape turned, Same shape lit
##   2  a shape and its mirror copy turned, Mirror image lit
##   3  two shapes with more blocks, turned further
## A lit button turns green, as in mockups 6 and 7.

const ID := "mental_rotation"
const PairView := preload("res://presentations/stimuli/shape_pair.gd")
const OPTIONS := ["same", "mirror"]   # the game's buttons, in its order
## Four blocks, an L (the game's first shapes have four), and its mirror copy.
const L4 := [[0, 0], [0, 1], [0, 2], [1, 2]]
const L4_MIRROR := [[1, 0], [1, 1], [1, 2], [0, 2]]
## Seven blocks, for "more blocks, turned further" (no turn makes its mirror copy
## match it, as with every shape the game picks).
const S7 := [[0, 0], [1, 0], [2, 0], [2, 1], [2, 2], [3, 2], [2, 3]]


static func make(index: int, _ctx: Dictionary) -> Control:
	match index:
		0:
			return _picture([_pair(L4, L4, 90)], null)
		1:
			return _picture([_pair(L4, L4, 90)], _keys(OPTIONS, "same", false, 2, 48))
		2:
			return _picture([_pair(L4, L4_MIRROR, -90)], _keys(OPTIONS, "mirror", false, 2, 48))
		_:
			return _picture([_pair(S7, S7, 150)], null)


static func _pair(left: Array, right: Array, angle: int) -> Control:
	## The game's renderer with one fixed pair; the right shape turned by `angle`.
	var v := PairView.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.set_stimulus({"kind": "shape_pair", "left": left, "right": right, "angle": angle})
	return v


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
