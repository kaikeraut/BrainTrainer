class_name HowToPictures
extends RefCounted
## The pictures on the how-to-play cards (round 8, 15 Dec, mockups 6, 7 and 9).
## Each game draws its own in res://ui/howto/pics/<game id>.gd, which has
## static func make(index: int, ctx: Dictionary) -> Control for its cards 0 to 3.
##
## What every picture is (C1, C2 and C3 all follow it): a Control that fills the
## card's width, with custom_minimum_size.y = UIStyle.px(HEIGHT), drawn relative
## to its real size, on a transparent background (it sits on the card). A picture
## asks for more height only where its mockup draws it taller (Dual Task cards 2
## to 4: 260); make() never gives one less than HEIGHT. Pictures don't take taps:
## make() turns every part of them to MOUSE_FILTER_IGNORE.
## ctx: {"steps": int} for Dual N-Back; it may carry more later.
##
## The helpers below draw the parts most pictures share, in the look of the games:
## the small accent line over a picture, and answer buttons with the right one lit
## green (mockup 9: "the right button lit green, like mockups 6 and 7").

const HEIGHT := 220.0   # design px
const PICS_DIR := "res://ui/howto/pics/"
const LIT_BG := Color("#0F2E26")   # a right answer's button in the games (keyset_stream)


static func make(task_id: String, index: int, ctx: Dictionary = {}) -> Control:
	var pic: Control = null
	var path := PICS_DIR + task_id + ".gd"
	if ResourceLoader.exists(path):
		var pics = load(path)
		if pics is Script and _has_make(pics):
			var made = pics.call("make", index, ctx)
			if made is Control:
				pic = made
			else:
				push_error("HowToPictures: %s made no picture for card %d" % [path, index])
	if pic == null:
		pic = placeholder(task_id)
	pic.custom_minimum_size.y = maxf(pic.custom_minimum_size.y, UIStyle.px(HEIGHT))
	pic.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quiet(pic)
	return pic


static func has_picture(task_id: String) -> bool:
	return ResourceLoader.exists(PICS_DIR + task_id + ".gd")


static func placeholder(task_id: String) -> Control:
	## A game without its pictures yet: its tile, large, in the middle.
	var c := root()
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.add_child(GameTile.make(task_id, 112))
	c.add_child(center)
	return c


# ---- helpers for the picture scripts ----

static func root() -> Control:
	## An empty picture: fills the card's width, HEIGHT tall, transparent.
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, UIStyle.px(HEIGHT))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func column(pic: Control, sep: float = 12.0) -> VBoxContainer:
	## A column that fills the picture, its parts centred top to bottom.
	var v := UI.vbox(sep)
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(v)
	return v


static func match_label(text: String) -> Label:
	## The small accent line over a picture: "Same place as 2 back" (13 px bold).
	var l := UI.label(text, "Small", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_override("font", UIStyle.bold_font())
	l.add_theme_color_override("font_color", UIStyle.ACCENT)
	return l


static func key(text: String, lit: bool = false, height: float = 48.0) -> PanelContainer:
	## An answer button as the games draw it (#1F2840, 2 px border, deeper at the
	## bottom, radius 18); lit = the right one, green. Not a Button: it takes no taps.
	var sb := PresentationBase.tile_style(LIT_BG if lit else UIStyle.SURFACE_HI)
	sb.border_color = UIStyle.SUCCESS if lit else UIStyle.BORDER
	sb.set_border_width_all(UIStyle.px(2))
	sb.border_width_bottom = UIStyle.px(3)
	return _tile(text, sb, UIStyle.TEXT, height)


static func colour_key(text: String, bg: Color, ring: Color = Color(0, 0, 0, 0), height: float = 48.0) -> PanelContainer:
	## A coloured answer button (Choice Reaction, Stroop): the game's tile in bg; ring
	## draws the 4 px mark the games put round a button (SUCCESS: the right one).
	var sb := PresentationBase.tile_style(bg)
	if ring.a > 0.0:
		sb.border_color = ring
		sb.set_border_width_all(UIStyle.px(4))
	return _tile(text, sb, PresentationBase.text_on(bg), height)


static func keys(labels: Array, lit: Array = [], height: float = 48.0) -> HBoxContainer:
	## A row of answer buttons, equal widths, 12 px apart; lit lists the right ones.
	var row := UI.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for t in labels:
		row.add_child(key(str(t), lit.has(t), height))
	return row


static func _tile(text: String, sb: StyleBoxFlat, fg: Color, height: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(0, UIStyle.px(height))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := UI.label(text, "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UIStyle.bold_font())
	l.add_theme_font_size_override("font_size", UIStyle.px(16))
	l.add_theme_color_override("font_color", fg)
	l.clip_text = true
	p.add_child(l)
	return p


static func _has_make(pics: Script) -> bool:
	for m in pics.get_script_method_list():
		if str(m.get("name", "")) == "make":
			return true
	push_error("HowToPictures: %s has no static func make(index, ctx)" % pics.resource_path)
	return false


static func _quiet(n: Node) -> void:
	if n is Control:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_quiet(c)
