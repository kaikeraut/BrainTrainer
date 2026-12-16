extends RefCounted
## How-to-play pictures for Stroop Go/No-Go (round 8, 15 Dec; mockup 9 has the
## words and what each picture shows). The word is drawn by the game's own
## renderer (presentations/stimuli/stroop.gd: its font, size, inks and grey) and
## the four colour buttons as choice_card.gd builds them, card-sized.
##   0  RED in blue ink
##   1  RED in blue ink, the BLUE button lit
##   2  BLUE in grey ink: don't tap, every button dim
##   3  GREEN in green ink, the GREEN button lit
## A lit colour button keeps its colour and gets the green ring the game puts on
## the right answer; the other buttons dim, as they do after an answer.

const ID := "stroop_gonogo"
const WordView := preload("res://presentations/stimuli/stroop.gd")
const COLOURS := ["red", "green", "blue", "yellow"]   # the game's buttons, in its order


static func make(index: int, _ctx: Dictionary) -> Control:
	match index:
		0:
			return _picture([_word("red", "blue")], null)
		1:
			return _picture([_word("red", "blue")], _keys(COLOURS, "blue", true, 2))
		2:
			return _picture([_word("blue", "grey")], _keys(COLOURS, "", true, 2))
		_:
			return _picture([_word("green", "green")], _keys(COLOURS, "green", true, 2))


static func _word(word: String, ink: String) -> Control:
	## The game's renderer with one fixed word, at the game's size, without its
	## prompt line. Its labels only exist once it is in the tree.
	var v := WordView.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.ready.connect(func():
		v.set_stimulus({"kind": "stroop", "word": word, "ink": ink})
		v.prompt.visible = false)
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
