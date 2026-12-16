extends Node
## Round 8, change 1 (15 Dec), track C2: the how-to-play pictures of Grid Recall,
## Pair Association, Vigilance Stream, Flanker Search and Symbol Coding
## (ui/howto/pics/<game>.gd). Builds all 20 on a SURFACE card at the phone's size
## (720 px wide; the card 20 design px in from each side, as UI's pages place it, so
## the picture is about 318 design px wide) and checks each one: it builds without
## an error, is 220 design px high and fills the card's width, everything in it
## stays inside it, and nothing in it takes a tap.
## With a window it also saves each card as a PNG in user://howto_pics_c2/
## (<game>_<card>.png) and one sheet per game (<game>_sheet.png): the 4 cards, each
## with what mockup 9 says its picture shows, to compare them.
## Check:     godot --headless --path . res://tests/howto_pics_c2.tscn
## Pictures:  godot --path . res://tests/howto_pics_c2.tscn

const ErrorLog = preload("res://tests/error_log.gd")
const GAMES := ["grid_recall", "pair_association", "vigilance_stream", "flanker_search", "symbol_coding"]
const OUT := "user://howto_pics_c2"
const VIEW_W := 720
const VIEW_H := 640
## Mockup 9: what each picture shows.
const SAYS := {
	"grid_recall": ["A 3 by 3 grid with 3 squares lit at once.", "The same 3 squares, then the lights go off.",
		"The dark grid, with the 3 squares tapped.", "A 4 by 4 grid with 5 squares lit."],
	"pair_association": ["The symbol ∞ next to the word dog.", "Three pairs: ∞ dog, ♪ river, ⌂ apple.",
		"∞ alone, with the buttons river, dog, apple and castle; dog lit.", "A new list of pairs."],
	"vigilance_stream": ["Letters in a line: A, M, X, R.", "A big X, with the TAP button lit.",
		"A big K, the TAP button dim.", "A long line of letters with one X."],
	"flanker_search": ["A row of 3 arrows, all pointing right; the middle one circled.", "The same row, with the RIGHT > button lit.",
		"→ ← →, with the < LEFT button lit.", "A row of 5 arrows, the middle one pointing right."],
	"symbol_coding": ["The key: ⌂ 1, ∆ 2, ◊ 3, ⊕ 4, ⌘ 5.", "A big ◊ in the middle, with the 3 button lit.",
		"The same key again.", "The key with a 6th pair, ♪ 6, ringed; the old pairs in the same places."],
}

var failures: Array[String] = []
var errlog := ErrorLog.new()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		printerr("FAIL: " + msg)
	else:
		print("ok   " + msg)


func _ready() -> void:
	OS.add_logger(errlog)
	_run.call_deferred()


func _run() -> void:
	var shots := DisplayServer.get_name() != "headless"
	if shots:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in GAMES:
		var tiles: Array[Image] = []
		for i in 4:
			tiles.append(await _card(id, i, shots))
		if shots:
			_save_sheet(id, tiles)
	OS.remove_logger(errlog)
	print("")
	if failures.is_empty():
		print("ALL PASSED")
		get_tree().quit(0)
	else:
		printerr("%d FAILURES" % failures.size())
		get_tree().quit(1)


func _card(id: String, index: int, shots: bool) -> Image:
	## One picture on its card in an off-screen phone-wide view: the checks, then
	## (with a window) the card's PNG. Returns the whole view for the sheet.
	var what := "%s card %d" % [id, index + 1]
	errlog.take()
	var script: GDScript = load("res://ui/howto/pics/%s.gd" % id)
	var has_make := false
	if script != null:
		for m in script.get_script_method_list():
			has_make = has_make or str(m["name"]) == "make"
	check(has_make, "%s: ui/howto/pics/%s.gd has make(index, ctx)" % [what, id])
	if not has_make:
		return null
	var made = script.make(index, {})
	check(made is Control, "%s: make() returns a Control" % what)
	if not made is Control:
		return null
	var pic: Control = made
	check(pic.custom_minimum_size.y == UIStyle.px(220) and (pic.size_flags_horizontal & Control.SIZE_FILL) != 0,
		"%s: 220 px high (design px) and fills the card's width" % what)

	var vp := SubViewport.new()
	vp.size = Vector2i(VIEW_W, VIEW_H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var screen := MarginContainer.new()
	screen.theme = UIStyle.theme()   # a SubViewport does not take the window's theme
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		screen.add_theme_constant_override("margin_" + side, UIStyle.px(20))
	screen.add_theme_constant_override("margin_top", UIStyle.px(14))
	vp.add_child(screen)
	var col := UI.vbox(10)
	screen.add_child(col)
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	col.add_child(card)
	card.add_child(pic)
	var says := UI.label("Card %d · %s" % [index + 1, SAYS[id][index]], "Small", true)
	col.add_child(says)
	for f in 4:
		await get_tree().process_frame

	var inner := card.size.x - card.get_theme_stylebox("panel").get_minimum_size().x   # inside the card's padding
	check(absf(pic.size.x - inner) <= 1.0 and pic.size.y == UIStyle.px(220),
		"%s: drawn %d x %d px, the card's full width" % [what, int(pic.size.x), int(pic.size.y)])
	var outside: Array = []
	var takes_taps: Array = []
	var box := pic.get_global_rect().grow(1.0)
	for c in [pic] + pic.find_children("*", "Control", true, false):
		var ctl: Control = c
		if ctl.is_visible_in_tree() and not box.encloses(ctl.get_global_rect()):
			outside.append("%s %s" % [ctl.get_class(), ctl.get_global_rect()])
		if ctl.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			takes_taps.append(ctl.get_class())
	check(outside.is_empty(), "%s: everything stays inside the picture %s" % [what, outside])
	check(takes_taps.is_empty(), "%s: nothing in it takes a tap %s" % [what, takes_taps])

	var img: Image = null
	if shots:
		await get_tree().create_timer(0.2).timeout
		img = vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		var around := Rect2i(card.get_global_rect().grow(UIStyle.px(8)))
		var path := "%s/%s_%d.png" % [OUT, id, index + 1]
		img.get_region(around).save_png(path)
		print("saved ", ProjectSettings.globalize_path(path))
	var errs := errlog.take()
	check(errs.is_empty(), "%s: no errors while building and drawing it %s" % [what, errs])
	vp.queue_free()
	await get_tree().process_frame
	return img


func _save_sheet(id: String, tiles: Array[Image]) -> void:
	## The 4 views two by two, cards 1 and 2 on top.
	var gap := 16
	var sheet := Image.create(VIEW_W * 2 + gap, VIEW_H * 2 + gap, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#05070C"))
	for i in tiles.size():
		if tiles[i] != null:
			sheet.blit_rect(tiles[i], Rect2i(0, 0, VIEW_W, VIEW_H), Vector2i((i % 2) * (VIEW_W + gap), floori(i / 2.0) * (VIEW_H + gap)))
	var path := "%s/%s_sheet.png" % [OUT, id]
	sheet.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path))
