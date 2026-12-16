extends Node
## Round 8, 15 Dec: the how-to-play card pictures (ui/howto/pics) of Stroop
## Go/No-Go, Rule Switch, Mental Rotation, Number Sprint and Matrix Completion.
## Builds all 20 on a card as wide as the real one (318 of a phone's 390 px) and
## checks each: a Control, 220 px tall and no taller, as wide as the card, the
## game's renderers in it shown, takes no taps, no errors.
##   godot --headless --path . res://tests/howto_pics_c3.tscn
## Run with a window, it also saves each card (picture, the card words, and what
## mockup 9 says the picture shows) as a PNG at the real size to
## user://howto_pics_c3/<game>_<card>.png:
##   godot --path . --resolution 450x800 res://tests/howto_pics_c3.tscn

const ErrorLog := preload("res://tests/error_log.gd")
const OUT := "user://howto_pics_c3/"
const W := 720   # the game's width; a phone is 390 px of it
## Mockup 9, for the PNGs: what each picture shows, then the card words.
const NOTES := {
	"stroop_gonogo": [
		["The word RED written in blue ink.", "A colour word shows up, written in a colour."],
		["RED in blue ink, with the BLUE button lit.", "Tap the colour of the ink, not the word. Here: BLUE."],
		["The word BLUE in grey ink, all buttons dim.", "Grey ink? Don't tap anything. Just wait."],
		["GREEN in green ink, with the GREEN button lit.", "Sometimes the word and the ink match. Still tap the ink. Be quick: each word stays only a short time."],
	],
	"rule_switch": [
		["SHAPE? above a red square.", "A question shows up, then a coloured shape under it."],
		["SHAPE? and a red square, with Square lit.", "SHAPE? means tap its shape. Here: Square."],
		["COLOUR? and a red square, with Red lit.", "COLOUR? means tap its colour. Here: Red."],
		["SHAPE?, COLOUR?, COLOUR?, SHAPE? in a row.", "The question can change at any time, so read it every time."],
	],
	"mental_rotation": [
		["Two block shapes side by side.", "Two block shapes show up side by side."],
		["A shape and the same shape turned, with Same shape lit.", "Is the right one the left one, just turned? Tap Same shape."],
		["A shape and its mirror copy turned, with Mirror image lit.", "Is it a mirror copy? Tap Mirror image. No turn can make a mirror copy match."],
		["Two shapes with more blocks, turned further.", "Turn it in your head before you answer. Later the shapes have more blocks and turn further."],
	],
	"number_sprint": [
		["7 + 5, with the buttons 11, 12, 13 and 22.", "A sum shows up with four answers. Tap the right one."],
		["7 + 5, with the 12 button lit, and the time bar.", "7 + 5 = 12, so tap 12. Answer before the time bar runs out."],
		["Two buttons, 47 and 52, with 52 lit.", "Sometimes two numbers show up instead. Tap the larger one."],
		["14 − 6 and 6 × 7.", "As you get better, the numbers get bigger, and take-away and times sums join in."],
	],
	"matrix_completion": [
		["A 3 by 3 grid of shapes, the last one a \"?\".", "A grid of 9 shapes shows up, with the last one missing."],
		["Each row has 1, 2, then 3 dots.", "Each row follows a pattern. Here the number of dots goes 1, 2, 3."],
		["Four choices, A to D, with C (3 dots) lit.", "Pick the shape, A to D, that fits the pattern."],
		["A grid where the shape and the colour both change.", "Later two or three patterns work at once. Look along the rows and down the columns."],
	],
}

var failures := 0
var errlog := ErrorLog.new()


func _ready() -> void:
	BackNav.pause_on_leave = false   # a window losing focus must not pause anything
	OS.add_logger(errlog)
	_run.call_deferred()


func check(cond: bool, what: String) -> void:
	if cond:
		print("ok   ", what)
	else:
		failures += 1
		print("FAIL: ", what)


func _run() -> void:
	errlog.take()
	await _check_all()
	if DisplayServer.get_name() != "headless":
		await _save_all()
	var errs := errlog.take()
	check(errs.is_empty(), "no errors at the end" + ("" if errs.is_empty() else ": " + "; ".join(errs)))
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _page(parent: Node) -> VBoxContainer:
	## A phone-wide page (the theme set, as the app's root has it) with the
	## overlay's 20 px sides; cards go in the returned column.
	var page := Control.new()
	page.theme = UIStyle.theme()
	page.size = Vector2(W, 1280)
	parent.add_child(page)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.offset_right = 0
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, UIStyle.px(20))
	page.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", UIStyle.px(10))
	margin.add_child(col)
	return col


func _card(col: VBoxContainer, pic: Control, words: String) -> PanelContainer:
	## The card as mockups 6 and 7 draw it: picture, then the words (17 px).
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	col.add_child(card)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", UIStyle.px(12))
	card.add_child(inner)
	inner.add_child(pic)
	if words != "":
		var l := UI.label(words, "Body", true)
		l.add_theme_font_size_override("font_size", UIStyle.px(17))
		inner.add_child(l)
	return card


func _check_all() -> void:
	var col := _page(self)
	for id in NOTES:
		var script: Script = load("res://ui/howto/pics/%s.gd" % id)
		check(script != null, "%s: script loads" % id)
		if script == null:
			continue
		for i in 4:
			var what := "%s card %d" % [id, i + 1]
			var pic = script.make(i, {})
			check(pic is Control, what + ": make() gives a Control")
			if not pic is Control:
				continue
			check((pic as Control).custom_minimum_size.y == UIStyle.px(220), what + ": minimum height 220 px")
			var card := _card(col, pic, "")
			await get_tree().process_frame
			await get_tree().process_frame
			var room: float = card.size.x - card.get_theme_stylebox("panel").get_minimum_size().x
			check(absf(pic.size.x - room) < 1.0, what + ": as wide as the card (%d of %d px)" % [pic.size.x, room])
			check(absf(pic.size.y - UIStyle.px(220)) < 1.0, what + ": 220 px tall (%d)" % pic.size.y)
			var unseen := _unseen(pic)
			check(unseen.is_empty(), what + ": the game's renderer shows" + ("" if unseen.is_empty() else " (hidden or no size: " + ", ".join(unseen) + ")"))
			var busy := _not_ignoring(pic)
			check(busy.is_empty(), what + ": takes no taps" + ("" if busy.is_empty() else " (" + ", ".join(busy) + ")"))
			var errs := errlog.take()
			check(errs.is_empty(), what + ": builds without errors" + ("" if errs.is_empty() else ": " + "; ".join(errs)))
			card.queue_free()
	col.get_parent().get_parent().queue_free()
	await get_tree().process_frame


func _unseen(n: Node) -> Array:
	## The game's renderers (whatever has set_stimulus) under a picture that are
	## hidden or have no size after layout.
	var out: Array = []
	if n is Control and n.has_method("set_stimulus"):
		var c := n as Control
		if not c.is_visible_in_tree() or c.size.x < 1.0 or c.size.y < 1.0:
			out.append(str(c.get_script().resource_path.get_file()))
	for k in n.get_children():
		out.append_array(_unseen(k))
	return out


func _not_ignoring(n: Node) -> Array:
	## Controls under a picture that would catch a tap or a drag.
	var out: Array = []
	if n is Control and (n as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
		out.append(str(n.get_class()))
	for c in n.get_children():
		out.append_array(_not_ignoring(c))
	return out


func _save_all() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for id in NOTES:
		var script: Script = load("res://ui/howto/pics/%s.gd" % id)
		for i in 4:
			var vp := SubViewport.new()
			vp.size = Vector2i(W, 1100)
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			add_child(vp)
			var ground := ColorRect.new()
			ground.color = UIStyle.GROUND
			ground.size = Vector2(W, 1100)
			vp.add_child(ground)
			var col := _page(vp)
			var note: Array = NOTES[id][i]
			col.add_child(UI.label("%s, card %d of 4" % [id, i + 1], "Eyebrow"))
			_card(col, script.make(i, {}), str(note[1]))
			col.add_child(UI.label("Picture: " + str(note[0]), "Small", true))
			await get_tree().process_frame
			await get_tree().process_frame
			await get_tree().create_timer(0.3).timeout
			var h := mini(1100, int(col.get_parent().size.y) + 2)
			var img := vp.get_texture().get_image().get_region(Rect2i(0, 0, W, h))
			var path := OUT + "%s_%d.png" % [id, i + 1]
			img.save_png(path)
			print("saved ", ProjectSettings.globalize_path(path))
			vp.queue_free()
			await get_tree().process_frame
