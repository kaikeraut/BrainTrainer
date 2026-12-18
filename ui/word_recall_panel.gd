class_name WordRecallPanel
extends Control
## v2 item 2 (17 Dec): Word Recall's screens in a Start session, under the session's top
## line ("Before your games" / "After your games"). Approved mockup, 17 Dec:
##   show_words   "Remember these 3 words", one card per word, Got them.
##   show_pick    "Which words did you see at the start?", the 3 x N words in 3 columns.
##                A tap picks a word (up to N), a tap again takes it back; Done once N are picked.
##   show_result  "2 of 3 right", then "Next time: 4 words." (all right) or "The words were
##                kite, train and carrot.", the words coloured: green a right pick, red a
##                wrong one, dashed green a word missed. See your scores.
## Each returns when its button is pressed (show_pick: the words picked), or null after
## cancel() (the session ended). The session saves the play (WordRecall) at Done.

signal step_done(value: Variant)

const RIGHT_BG := Color("#173A2A")
const WRONG_BG := Color("#3A1F26")

var state := ""           # words, pick or result
var targets: Array = []
var choices: Array = []
var picked: Array = []
var pick_ms_of := {}      # word -> ms from the pick screen opening to its pick
var chips := {}           # word -> its button on the pick screen
var main_button: Button
var _title: Label
var _sub: Label
var _body: VBoxContainer
var _opened_ms := 0
var _done := false        # cancelled or finished: no step waits any more


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # in the tree by now: offsets too, or it keeps its 0 x 0 size
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", UIStyle.px(20))
	m.add_theme_constant_override("margin_right", UIStyle.px(20))
	m.add_theme_constant_override("margin_top", UIStyle.px(18))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(24))
	add_child(m)
	var col := UI.vbox(0)
	m.add_child(col)
	_title = UI.label("", "Heading", true)
	_title.add_theme_font_size_override("font_size", UIStyle.px(23))
	col.add_child(_title)
	col.add_child(UI.spacer(6))
	_sub = UI.label("", "Small", true)
	col.add_child(_sub)
	col.add_child(UI.spacer(22))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_body = UI.vbox(12)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	col.add_child(UI.spacer(12))
	main_button = UI.primary("", _on_main)
	main_button.focus_mode = Control.FOCUS_NONE
	main_button.add_theme_stylebox_override("disabled", UIStyle.box(UIStyle.SURFACE_HI, 16, UIStyle.SURFACE_HI, 2, 16, 10))
	main_button.add_theme_color_override("font_disabled_color", UIStyle.FAINT)
	col.add_child(main_button)


func show_words(words: Array, per_word: int) -> Variant:
	state = "words"
	targets = words.duplicate()
	_title.text = "Remember these %d words" % targets.size()
	_sub.text = "After your games, you'll pick them out of %d." % (targets.size() * per_word)
	_clear_body()
	var roomy := targets.size() <= 5   # 6 or 7 cards sit closer, so they fit without scrolling
	_body.add_theme_constant_override("separation", UIStyle.px(12 if roomy else 9))
	for w in targets:
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 14, UIStyle.BORDER, 2, 18, 18 if roomy else 12))
		var l := UI.label(str(w), "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
		l.add_theme_font_override("font", UIStyle.bold_font())
		l.add_theme_font_size_override("font_size", UIStyle.px(22))
		card.add_child(l)
		_body.add_child(card)
	_set_main("Got them", true)
	return await _wait()


func show_pick(words: Array, all_words: Array) -> Variant:
	state = "pick"
	targets = words.duplicate()
	choices = all_words.duplicate()
	picked = []
	pick_ms_of = {}
	_title.text = "Which words did you see at the start?"
	_title.add_theme_font_size_override("font_size", UIStyle.px(21))
	_sub.text = "Pick %d. Tap a word again to take it back." % targets.size()
	_clear_body()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", UIStyle.px(10))
	grid.add_theme_constant_override("v_separation", UIStyle.px(10))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(grid)
	chips = {}
	for w in choices:
		var b := Button.new()
		b.text = str(w)
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", UIStyle.px(14))
		b.pressed.connect(_on_chip.bind(str(w)))
		b.draw.connect(_draw_dashes.bind(b))
		grid.add_child(b)
		chips[str(w)] = b
		_style_chip(b, "")
	_opened_ms = Time.get_ticks_msec()
	_set_main("Done", false)
	return await _wait()


func show_result(next_words: int) -> Variant:
	state = "result"
	var right := picked.filter(func(w): return targets.has(w)).size()
	_title.text = "%d of %d right" % [right, targets.size()]
	_sub.text = ("Next time: %d words." % next_words) if right == targets.size() else "The words were %s." % _and_list(targets)
	for w in chips:
		var kind := ""
		if picked.has(w):
			kind = "ok" if targets.has(w) else "bad"
		elif targets.has(w):
			kind = "miss"
		_style_chip(chips[w], kind)
	_set_main("See your scores", true)
	return await _wait()


func cancel() -> void:
	## The session ended: the step waiting returns null.
	if not _done:
		_done = true
		step_done.emit(null)


func finish() -> void:
	## The result's way on (See your scores), also for the session's X and back.
	if state == "result" and not _done:
		_done = true
		step_done.emit(true)


func _wait() -> Variant:
	if _done:
		return null
	var v: Variant = await step_done
	return v


func _on_main() -> void:
	match state:
		"words":
			state = ""   # one tap only
			step_done.emit(true)
		"pick":
			if picked.size() == targets.size():
				state = ""
				step_done.emit(picked.duplicate())
		"result":
			finish()


func _on_chip(w: String) -> void:
	if state != "pick":
		return
	var i := picked.find(w)
	if i >= 0:
		picked.remove_at(i)
		pick_ms_of.erase(w)
	elif picked.size() < targets.size():
		picked.append(w)
		pick_ms_of[w] = Time.get_ticks_msec() - _opened_ms
	else:
		return   # picking stops at N
	_style_chip(chips[w], "on" if picked.has(w) else "")
	_set_main("Done", picked.size() == targets.size())


func _set_main(text: String, on: bool) -> void:
	main_button.text = text
	main_button.disabled = not on


func _clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func _style_chip(b: Button, kind: String) -> void:
	## "" a word, "on" picked, "ok" a right pick, "bad" a wrong pick, "miss" a word missed.
	var bg := UIStyle.SURFACE
	var line := UIStyle.BORDER
	var fg := UIStyle.TEXT
	var bold := false
	match kind:
		"on":
			bg = UIStyle.ACCENT_DIM
			line = UIStyle.ACCENT
			fg = UIStyle.ACCENT
			bold = true
		"ok":
			bg = RIGHT_BG
			line = UIStyle.SUCCESS
			fg = UIStyle.SUCCESS
			bold = true
		"bad":
			bg = WRONG_BG
			line = UIStyle.ERROR
			fg = UIStyle.ERROR
		"miss":
			fg = UIStyle.SUCCESS   # its border is drawn dashed (_draw_dashes)
	var sb := UIStyle.box(bg, 12, line, 0 if kind == "miss" else 2, 4, 13)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, fg)
	b.add_theme_font_override("font", UIStyle.bold_font() if bold else UIStyle.regular_font())
	b.set_meta("dashed", kind == "miss")
	b.queue_redraw()


func _draw_dashes(b: Button) -> void:
	## A dashed green border for a word missed (a StyleBox has no dashes).
	if not bool(b.get_meta("dashed", false)):
		return
	var w := 2.0
	var r := float(UIStyle.px(12))
	var c := UIStyle.SUCCESS
	var dash := float(UIStyle.px(4))
	var x0 := w / 2.0
	var y0 := w / 2.0
	var x1 := b.size.x - w / 2.0
	var y1 := b.size.y - w / 2.0
	b.draw_dashed_line(Vector2(x0 + r, y0), Vector2(x1 - r, y0), c, w, dash)
	b.draw_dashed_line(Vector2(x0 + r, y1), Vector2(x1 - r, y1), c, w, dash)
	b.draw_dashed_line(Vector2(x0, y0 + r), Vector2(x0, y1 - r), c, w, dash)
	b.draw_dashed_line(Vector2(x1, y0 + r), Vector2(x1, y1 - r), c, w, dash)
	b.draw_arc(Vector2(x0 + r, y0 + r), r, PI, PI * 1.5, 8, c, w, true)
	b.draw_arc(Vector2(x1 - r, y0 + r), r, PI * 1.5, TAU, 8, c, w, true)
	b.draw_arc(Vector2(x1 - r, y1 - r), r, 0.0, PI * 0.5, 8, c, w, true)
	b.draw_arc(Vector2(x0 + r, y1 - r), r, PI * 0.5, PI, 8, c, w, true)


static func _and_list(words: Array) -> String:
	## "kite, train and carrot"
	if words.size() <= 1:
		return "" if words.is_empty() else str(words[0])
	var head: Array = words.slice(0, words.size() - 1).map(func(x): return str(x))
	return "%s and %s" % [", ".join(head), str(words[-1])]
