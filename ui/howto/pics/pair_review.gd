extends RefCounted
## How-to-play pictures for Pair Review (v2 item 3, 18 Dec; approved mockup): two new
## pairs as the game teaches them, a symbol alone with 4 words (the right one lit green),
## the steps 1, 3 and 7 days after learning with a missed pair in red, and the pairs kept.
## None of these pairs is in the game's list (PairReview.PAIRS): the cards teach no real pair.

const MISS_BG := Color("#3A1F26")    # a wrong answer, as on the game's screens
const TEACH := [["ψ", "ribbon"], ["Ж", "igloo"]]
const CHOICES := ["pebble", "ribbon", "teapot", "igloo"]
const KEPT := [["ψ", "ribbon"], ["ʘ", "medal"], ["λ", "torch"], ["ξ", "spade"]]
const STEPS := ["1 day", "3 days", "7 days"]


static func make(index: int, _ctx: Dictionary) -> Control:
	var pic := HowToPictures.root()
	var col := HowToPictures.column(pic, 14)
	match index:
		0:   # ψ goes with ribbon, Ж goes with igloo
			var row := UI.hbox(12)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			for p in TEACH:
				row.add_child(_teach_card(str(p[0]), str(p[1])))
			col.add_child(row)
		1:   # ψ alone, with pebble, ribbon, teapot and igloo; ribbon lit
			col.add_child(_symbol(TEACH[0][0], 58))
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override("h_separation", UIStyle.px(10))
			grid.add_theme_constant_override("v_separation", UIStyle.px(8))
			grid.custom_minimum_size.x = UIStyle.px(240)
			grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			for w in CHOICES:
				grid.add_child(HowToPictures.key(w, w == TEACH[0][1], 44))
			col.add_child(grid)
		2:   # ψ learn > 1 day > 3 days > 7 days, each ticked; then a pair missed
			var row := UI.hbox(4)
			row.alignment = BoxContainer.ALIGNMENT_CENTER
			var first := UI.vbox(2)
			first.add_child(_symbol(TEACH[0][0], 24))
			first.add_child(_small("learn"))
			row.add_child(first)
			for s in STEPS:
				row.add_child(_arrow())
				var step := UI.vbox(2)
				var tick := UI.centered_icon("check", UIStyle.SUCCESS, 20)
				tick.custom_minimum_size.y = UIStyle.px(32)
				step.add_child(tick)
				step.add_child(_small(s))
				row.add_child(step)
			col.add_child(row)
			col.add_child(_chip("close", "Missed: %s = %s, back tomorrow" % TEACH[0], MISS_BG, UIStyle.ERROR))
		_:   # Yours to keep: 4 pairs kept, the newest outlined; next time 3 new pairs
			var head := UI.hbox(6)
			head.alignment = BoxContainer.ALIGNMENT_CENTER
			head.add_child(UI.icon("star", UIStyle.PROGRESS, 20))
			var yl := UI.label("Yours to keep", "Body")
			yl.add_theme_font_override("font", UIStyle.bold_font())
			yl.add_theme_color_override("font_color", UIStyle.PROGRESS)
			head.add_child(yl)
			col.add_child(head)
			var tiles := UI.hbox(6)
			tiles.custom_minimum_size.x = UIStyle.px(250)
			tiles.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			for i in KEPT.size():
				tiles.add_child(kept_tile(str(KEPT[i][0]), str(KEPT[i][1]), i == 0))
			col.add_child(tiles)
			col.add_child(_chip("", "Next time: 3 new pairs", UIStyle.ACCENT_DIM, UIStyle.ACCENT))
	return pic


static func _teach_card(sym: String, word: String) -> PanelContainer:
	## A new pair as the game teaches it: the symbol, "goes with", the word.
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE_HI, 14, UIStyle.BORDER, 2, 6, 10))
	card.custom_minimum_size.x = UIStyle.px(104)
	var v := UI.vbox(2)
	v.add_child(_symbol(sym, 44))
	v.add_child(_small("goes with"))
	var w := UI.label(word, "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	w.add_theme_font_override("font", UIStyle.bold_font())
	v.add_child(w)
	card.add_child(v)
	return card


static func kept_tile(sym: String, word: String, newest: bool) -> PanelContainer:
	## A pair kept: its symbol over its word; the one kept last outlined amber. The game
	## page's "Your pairs" card draws them too.
	var t := PanelContainer.new()
	t.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE_HI, 10, UIStyle.PROGRESS if newest else UIStyle.SURFACE_HI, 1 if newest else 0, 2, 5))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(0)
	v.add_child(_symbol(sym, 20))
	var w := UI.label(word, "Tiny", false, HORIZONTAL_ALIGNMENT_CENTER)
	w.add_theme_color_override("font_color", UIStyle.PROGRESS if newest else UIStyle.MUTED)
	w.clip_text = true
	v.add_child(w)
	t.add_child(v)
	return t


static func _symbol(sym: String, px: float) -> Label:
	var l := UI.label(sym, "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_size_override("font_size", UIStyle.px(px))
	l.add_theme_color_override("font_color", UIStyle.TEXT)
	return l


static func _small(text: String) -> Label:
	var l := UI.label(text, "Tiny", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", UIStyle.MUTED)
	return l


static func _arrow() -> CenterContainer:
	var a := UI.centered_icon("chevron", UIStyle.FAINT, 12)
	a.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	a.custom_minimum_size.y = UIStyle.px(32)
	return a


static func _chip(icon_kind: String, text: String, bg: Color, fg: Color) -> PanelContainer:
	## A line in a coloured pill: a pair missed (red), next time's new pairs (teal).
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(bg, 10, bg, 0, 10, 6))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := UI.hbox(6)
	if icon_kind != "":
		var ic := UI.icon(icon_kind, fg, 12)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(ic)
	var l := UI.label(text, "Small")
	l.add_theme_color_override("font_color", fg)
	row.add_child(l)
	p.add_child(row)
	return p
