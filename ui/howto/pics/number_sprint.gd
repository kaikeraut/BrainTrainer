extends RefCounted
## How-to-play pictures for Number Sprint (round 8, 15 Dec; mockup 9 has the
## words and what each picture shows). Sums are drawn by the game's own text
## renderer (presentations/stimuli/text.gd) and written as the game writes them
## ("14 - 6", "6 x 7"); buttons and time bar as choice_card.gd builds them.
##   0  7 + 5 with the buttons 11, 12, 13 and 22
##   1  the same, the 12 button lit, and the time bar
##   2  "Larger?  47  or  52" with the buttons 47 and 52, 52 lit
##   3  a take-away sum and a times sum, side by side
## A lit button turns green, as in mockups 6 and 7.

const ID := "number_sprint"
const TextView := preload("res://presentations/stimuli/text.gd")


static func make(index: int, _ctx: Dictionary) -> Control:
	var size := _game_size()
	match index:
		0:
			return _picture([_sum("7 + 5", size)], _keys(["11", "12", "13", "22"], "", false, 2))
		1:
			return _picture([_sum("7 + 5", size), _time_bar(0.6)], _keys(["11", "12", "13", "22"], "12", false, 2))
		2:
			# The game draws "Larger?" questions at 0.8 of its sum size.
			return _picture([_sum("Larger?  47  or  52", int(size * 0.8))], _keys(["47", "52"], "52", false, 2, 48))
		_:
			return _picture([_two_sums(size)], null)


static func _game_size() -> int:
	## The game's sum size, from its task file (generator params, font_size).
	var spec: TaskSpec = Tasks.get_spec(ID)
	return int(spec.generator_params().get("font_size", 96)) if spec != null else 96


static func _sum(text: String, font_px: int) -> TextView:
	## The game's renderer with one fixed sum, without its prompt line, at the
	## game's size unless it would not fit the width. Its labels only exist once
	## it is in the tree.
	var v := TextView.new()
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.ready.connect(func():
		v.set_stimulus({"kind": "text", "text": text, "font_size": font_px})
		v.prompt.visible = false
		_fit(v, font_px))
	v.resized.connect(func(): _fit(v, font_px))
	return v


static func _fit(v: TextView, font_px: int) -> void:
	## The game's size, made smaller only when the words would not fit the width.
	if v.label == null or v.size.x <= 0.0:
		return
	var w := v.label.get_theme_font("font").get_string_size(v.label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	var room := v.size.x * 0.92
	v.label.add_theme_font_size_override("font_size", font_px if w <= room else maxi(1, int(font_px * room / w)))


static func _time_bar(left: float) -> UIBar:
	## The game's time bar (presentation_base.gd make_trial_bar), part run out.
	var bar := UIBar.new(left, UIStyle.PROGRESS, 4)
	bar.track = UIStyle.SURFACE_HI
	bar.custom_minimum_size.x = UIStyle.px(170)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return bar


static func _two_sums(size: int) -> Control:
	## Two small game screens side by side, each with a name under it.
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", UIStyle.px(12))
	for s in [["14 - 6", "Take-away"], ["6 x 7", "Times"]]:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", UIStyle.px(6))
		var screen := PanelContainer.new()
		screen.custom_minimum_size.y = UIStyle.px(150)
		screen.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.GROUND, 12, UIStyle.BORDER, 2, 12, 0))
		screen.add_child(_sum(str(s[0]), size))
		col.add_child(screen)
		col.add_child(UI.label(str(s[1]), "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
		row.add_child(col)
	return row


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
