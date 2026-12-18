class_name PairReviewPanel
extends Control
## v2 item 3 (18 Dec): Pair Review's screens, under the session's top line ("Pair Review ·
## 3 of 6"). Approved mockups, 18 Dec:
##   show_rules  The first time, the 4 How to play cards (no Skip). Then the rules page:
##               the game's picture and name, its 3 rules, "Today: 6 pairs to remember,
##               then 2 new pairs.", How to play (the cards again, with Skip) and Start.
##   show_asks   Today's pairs, one at a time: "Today's pairs", the symbol, "Which word goes
##               with this symbol?", 4 words, "No timer. Take your time." Right: the word
##               turns green, "Right · back in 3 days", and the next symbol comes by
##               itself. Wrong: the word tapped turns red and the right one green, "Ж goes
##               with igloo / It comes back tomorrow and starts over.", Next.
##   show_teach  Each new pair: "New pair 1 of 2", "Remember this pair", the symbol, "goes
##               with", the word, "Picture the two together. We'll ask you tomorrow.", Got it.
##   show_end    The end page, once the play is saved: how many remembered, kept today, new
##               pairs and points, each pair asked and when it comes back, the new pairs.
##               With nothing asked (the first day): the new pairs and when they come back.
## Each returns when its step is done (show_asks: the answers), or null after cancel()
## (the session ended). The session saves the play (PairReview) before show_end.

signal step_done(value: Variant)
signal hud_changed

const RIGHT_BG := Color("#173A2A")
const WRONG_BG := Color("#3A1F26")
const NEXT_DELAY_S := 0.9   # a right answer stays this long, then the next symbol comes
const PICTURES := preload("res://ui/howto/pics/pair_review.gd")   # its kept tiles, also on the game page

var state := ""              # cards, rules, ask, wrong, teach or end
var hud_text := "Pair Review"   # the session's top line
var main_button: Button
var howto_button: Button
var howto: HowToCards = null
var option_buttons := {}     # word -> its button on the ask screen
var pair := -1               # the pair asked or taught on screen
var _body: VBoxContainer
var _note: VBoxContainer     # under the words: "No timer", then right or wrong
var _opened_ms := 0
var _accepting := false
var _done := false           # cancelled or finished: no step waits any more


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # in the tree by now: offsets too, or it keeps its 0 x 0 size
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", UIStyle.px(20))
	m.add_theme_constant_override("margin_right", UIStyle.px(20))
	m.add_theme_constant_override("margin_top", UIStyle.px(14))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(24))
	add_child(m)
	var col := UI.vbox(12)
	m.add_child(col)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_body = UI.vbox(14)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_body)
	howto_button = UI.button("How to play", "GhostButton", 52, func(): _open_howto(false))
	howto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	howto_button.focus_mode = Control.FOCUS_NONE
	howto_button.visible = false
	col.add_child(howto_button)
	main_button = UI.primary("", _on_main)
	main_button.focus_mode = Control.FOCUS_NONE
	main_button.visible = false
	col.add_child(main_button)


# ---- the steps ----

func show_rules(p: PairReview) -> Variant:
	## The first time, the How to play cards; then the rules page until Start.
	if HowToCards.auto and HowToCards.has_cards(PairReview.ID) and not Profile.howto_seen(PairReview.ID):
		state = "cards"
		_set_hud("Pair Review")
		_open_howto(true)
		var seen: Variant = await _wait()
		if seen == null:
			return null
		Profile.mark_howto_seen(PairReview.ID)
	state = "rules"
	_set_hud("Pair Review")
	_clear_body()
	_body.add_child(UI.label(Tasks.skill_name(SkillView.first_skill(p.spec)), "Eyebrow"))
	_body.add_child(_title_with_picture(p.spec))
	var card := UI.card(_body, "Card", 14)
	for r in p.spec.data.get("instructions", []):
		var row := UI.hbox(12)
		var dot := UIIcon.new("dot", UIStyle.ACCENT, UIStyle.px(10))
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dot.custom_minimum_size.y = UIStyle.px(22)
		row.add_child(dot)
		row.add_child(UI.label(str(r), "Body", true))
		card.add_child(row)
	_body.add_child(UI.label(today_text(p), "Muted", true))
	howto_button.visible = HowToCards.has_cards(PairReview.ID)
	_set_main("Start")
	var v: Variant = await _wait()
	howto_button.visible = false
	return v


static func today_text(p: PairReview) -> String:
	## "Today: 6 pairs to remember, then 2 new pairs." The first day: "Today: 2 new pairs.
	## Nothing to remember yet."
	var parts: Array = []
	if not p.due.is_empty():
		parts.append(_pairs_text(p.due.size()) + " to remember")
	if not p.teach.is_empty():
		parts.append(("then %d new %s" if not parts.is_empty() else "%d new %s") % [p.teach.size(), "pair" if p.teach.size() == 1 else "pairs"])
	var line := "Today: " + ", ".join(PackedStringArray(parts)) + "."
	if p.due.is_empty() and not PairReview.started():
		line += " Nothing to remember yet."
	return line


func show_asks(p: PairReview) -> Variant:
	## Each pair due, its symbol and words; returns [{pair, picked, rt_ms}] once the last
	## is answered.
	var answers: Array = []
	var ps := PairReview.pairs()
	var gaps := PairReview.gap_days(p.spec)
	for k in p.due.size():
		var i := int(p.due[k])
		pair = i
		_set_hud("Pair Review · %d of %d" % [k + 1, p.due.size()])
		state = "ask"
		_build_ask(i, p.options.get(i, []))
		_opened_ms = Time.get_ticks_msec()
		_accepting = true
		var picked: Variant = await _wait()
		_accepting = false
		if picked == null:
			return null
		answers.append({"pair": i, "picked": str(picked), "rt_ms": Time.get_ticks_msec() - _opened_ms})
		for w in option_buttons:
			_style_option(option_buttons[w], "dim")
		if str(picked) == PairReview.word(i):
			_style_option(option_buttons[str(picked)], "ok")
			var st := int((ps.get(str(i), {}) as Dictionary).get("step", 0)) + 1
			_note_line("Right · " + ("yours to keep" if st >= gaps.size() else "back " + PairReview.in_days(int(gaps[st]))), UIStyle.SUCCESS, RIGHT_BG)
			await get_tree().create_timer(NEXT_DELAY_S).timeout
			if _done:
				return null
		else:
			_style_option(option_buttons[str(picked)], "bad")
			if option_buttons.has(PairReview.word(i)):
				_style_option(option_buttons[PairReview.word(i)], "ok")
			_wrong_card(i)
			state = "wrong"
			_set_main("Next")
			var nv: Variant = await _wait()
			if nv == null:
				return null
			main_button.visible = false
	return answers


func show_teach(p: PairReview) -> Variant:
	## Each new pair on its own card, until Got it.
	for k in p.teach.size():
		var i := int(p.teach[k])
		pair = i
		_set_hud("Pair Review · New %d of %d" % [k + 1, p.teach.size()])
		state = "teach"
		_clear_body()
		_body.add_child(UI.label("New pair %d of %d" % [k + 1, p.teach.size()], "Eyebrow"))
		var title := UI.label("Remember this pair", "Heading", true)
		title.add_theme_font_size_override("font_size", UIStyle.px(23))
		_body.add_child(title)
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 18, UIStyle.BORDER, 2, 18, 18))
		var v := UI.vbox(4)
		v.add_child(_symbol(PairReview.symbol(i), 96))
		var gw := UI.label("goes with", "Muted", false, HORIZONTAL_ALIGNMENT_CENTER)
		v.add_child(gw)
		var w := UI.label(PairReview.word(i), "Heading", false, HORIZONTAL_ALIGNMENT_CENTER)
		w.add_theme_font_size_override("font_size", UIStyle.px(30))
		v.add_child(w)
		card.add_child(v)
		_body.add_child(card)
		_body.add_child(UI.label("Picture the two together. We'll ask you tomorrow.", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
		_set_main("Got it")
		var gv: Variant = await _wait()
		if gv == null:
			return null
	return true


func show_end(p: PairReview, s: Dictionary, points: int, next_label: String) -> Variant:
	## The day's end page (the play is saved by now), until its button.
	state = "end"
	_set_hud("Pair Review")
	_clear_body()
	_body.add_child(_game_line(p.spec))
	var asked: Array = s.get("asked", [])
	var taught: Array = s.get("taught", [])
	if asked.is_empty():   # the first day, or a day with nothing due: only new pairs
		_body.add_child(UI.label("Day 1 done" if p.first_day else "Done for today", "Eyebrow"))
		_body.add_child(UI.label("%d new %s" % [taught.size(), "pair" if taught.size() == 1 else "pairs"], "Title", true))
		if not taught.is_empty():
			var card := UI.card(_body, "Card", 10)
			for i in taught:
				card.add_child(_pair_row(int(i), "tomorrow", UIStyle.MUTED))
			_body.add_child(UI.label("Come back tomorrow and pick their words.", "Muted", true))
	else:
		var right := int(s.get("right", 0))
		_body.add_child(UI.label("Done for today", "Eyebrow"))
		_body.add_child(UI.label("%d of %d remembered" % [right, asked.size()], "Title", true))
		var tiles := UI.hbox(10)
		tiles.add_child(UI.stat_tile(str(int(s.get("kept_today", 0))), "kept today"))
		tiles.add_child(UI.stat_tile(str(taught.size()), "new pair" if taught.size() == 1 else "new pairs"))
		tiles.add_child(UI.stat_tile("+%d" % points, "points", UIStyle.PROGRESS))
		_body.add_child(tiles)
		var card := UI.card(_body, "Card", 10)
		var head := UI.hbox(8)
		var hl := UI.label("Today's pairs", "Small")
		hl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(hl)
		head.add_child(UI.label("next time", "Small"))
		card.add_child(head)
		for a in asked:
			card.add_child(_asked_row(a))
		if not taught.is_empty():
			var names: Array = taught.map(func(i): return "%s %s" % [PairReview.symbol(int(i)), PairReview.word(int(i))])
			_body.add_child(UI.label("New today: %s. First asked tomorrow." % ", ".join(PackedStringArray(names)), "Muted", true))
	var kept := int(s.get("kept", 0))
	if kept >= PairReview.PAIRS.size():
		_body.add_child(UI.label("You've kept all %d pairs." % kept, "Body", true))
	elif kept > 0 or not asked.is_empty():
		_body.add_child(UI.label("Pairs kept: %d · still learning: %d" % [kept, int(s.get("learning", 0))], "Small", true))
	_set_main(next_label)
	return await _wait()


func cancel() -> void:
	## The session ended: the step waiting returns null.
	if _done:
		return
	_done = true
	if howto != null:
		howto.queue_free()
		howto = null
	step_done.emit(null)


func finish() -> void:
	## The end page's way on, also for the session's X and back.
	if state == "end" and not _done:
		_done = true
		step_done.emit(true)


# ---- parts ----

func _wait() -> Variant:
	if _done:
		return null
	var v: Variant = await step_done
	return v


func _on_main() -> void:
	match state:
		"rules", "wrong", "teach":
			state = ""   # one tap only
			step_done.emit(true)
		"end":
			finish()


func _on_option(w: String) -> void:
	if not _accepting or state != "ask":
		return
	_accepting = false
	state = ""
	step_done.emit(w)


func _open_howto(first_time: bool) -> void:
	## The How to play cards over this screen until Got it (or Skip, shown again).
	if howto != null:
		return
	howto = HowToCards.new(PairReview.ID, {}, first_time)
	add_child(howto)
	howto.finished.connect(_close_howto)


func _close_howto() -> void:
	if howto == null:
		return
	howto.queue_free()
	howto = null
	if state == "cards":
		state = ""
		step_done.emit(true)


func _set_hud(t: String) -> void:
	hud_text = t
	hud_changed.emit()


func _set_main(text: String) -> void:
	main_button.text = text
	main_button.visible = true


func _clear_body() -> void:
	main_button.visible = false
	option_buttons = {}
	_note = null
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


func _build_ask(i: int, words: Array) -> void:
	_clear_body()
	_body.add_child(UI.label("Today's pairs", "Eyebrow"))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 18, UIStyle.BORDER, 2, 18, 14))
	card.custom_minimum_size.y = UIStyle.px(150)
	var sym := _symbol(PairReview.symbol(i), 96)
	sym.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	card.add_child(sym)
	_body.add_child(card)
	_body.add_child(UI.label("Which word goes with this symbol?", "Body", true, HORIZONTAL_ALIGNMENT_CENTER))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", UIStyle.px(12))
	grid.add_theme_constant_override("v_separation", UIStyle.px(12))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w in words:
		var b := Button.new()
		b.text = str(w)
		b.custom_minimum_size = Vector2(0, UIStyle.px(72))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.clip_text = true
		b.add_theme_font_override("font", UIStyle.bold_font())
		b.add_theme_font_size_override("font_size", UIStyle.px(19))
		b.pressed.connect(_on_option.bind(str(w)))
		_style_option(b, "")
		grid.add_child(b)
		option_buttons[str(w)] = b
	_body.add_child(grid)
	_note = UI.vbox(10)
	_note.add_child(UI.label("No timer. Take your time.", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER))
	_body.add_child(_note)


func _style_option(b: Button, kind: String) -> void:
	## "" a word, "ok" the right word (green), "bad" a wrong pick (red), "dim" the rest
	## once answered.
	var bg := UIStyle.SURFACE_HI
	var line := UIStyle.BORDER
	var fg := UIStyle.TEXT
	match kind:
		"ok":
			bg = RIGHT_BG
			line = UIStyle.SUCCESS
			fg = UIStyle.SUCCESS
		"bad":
			bg = WRONG_BG
			line = UIStyle.ERROR
			fg = UIStyle.ERROR
		"dim":
			fg = UIStyle.FAINT
	var sb := PresentationBase.tile_style(bg)
	sb.border_color = line
	sb.set_border_width_all(UIStyle.px(2))
	sb.border_width_bottom = UIStyle.px(3)
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(c, fg)


func _note_line(text: String, fg: Color, bg: Color) -> void:
	## A right answer's line in place of "No timer": "Right · back in 3 days".
	if _note == null:
		return
	for c in _note.get_children():
		c.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(bg, 12, fg, 0, 14, 8))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := UI.hbox(6)
	var ic := UI.icon("check", fg, 14)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := UI.label(text, "Body")
	l.add_theme_color_override("font_color", fg)
	l.add_theme_font_override("font", UIStyle.bold_font())
	row.add_child(l)
	p.add_child(row)
	_note.add_child(p)


func _wrong_card(i: int) -> void:
	## A wrong answer: the pair again, and that it starts over.
	if _note == null:
		return
	for c in _note.get_children():
		c.queue_free()
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.box(WRONG_BG, 14, UIStyle.ERROR, 0, 16, 12))
	var v := UI.vbox(4)
	var t := UI.label("%s goes with %s" % [PairReview.symbol(i), PairReview.word(i)], "Body", true)
	t.add_theme_font_override("font", UIStyle.bold_font())
	t.add_theme_font_size_override("font_size", UIStyle.px(20))
	v.add_child(t)
	v.add_child(UI.label("It comes back tomorrow and starts over.", "Small", true))
	p.add_child(v)
	_note.add_child(p)


func _asked_row(a: Dictionary) -> Control:
	## A pair asked today: symbol, word, 3 dots (its rights so far), when it comes back.
	var i := int(a["pair"])
	var st := int(a.get("step", 0))
	var days := int(a.get("in_days", -1))
	var row := UI.hbox(10)
	row.add_child(_symbol_cell(i))
	var w := UI.label(PairReview.word(i), "Body")
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(w)
	var dots := UI.hbox(4)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for k in 3:
		dots.add_child(UIIcon.new("dot", (UIStyle.PROGRESS if days < 0 else UIStyle.SUCCESS) if k < st else UIStyle.BORDER, UIStyle.px(8)))
	row.add_child(dots)
	var when := "Kept" if days < 0 else PairReview.in_days(days)
	var c := UIStyle.PROGRESS if days < 0 else (UIStyle.MUTED if bool(a.get("right", false)) else UIStyle.ERROR)
	var wl := UI.label(when, "Small", false, HORIZONTAL_ALIGNMENT_RIGHT)
	wl.custom_minimum_size.x = UIStyle.px(72)
	wl.add_theme_color_override("font_color", c)
	row.add_child(wl)
	return row


func _pair_row(i: int, when: String, c: Color) -> Control:
	## A new pair on the first day's end page: symbol, word, when it is first asked.
	var row := UI.hbox(10)
	row.add_child(_symbol_cell(i))
	var w := UI.label(PairReview.word(i), "Body")
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(w)
	var wl := UI.label(when, "Small", false, HORIZONTAL_ALIGNMENT_RIGHT)
	wl.add_theme_color_override("font_color", c)
	row.add_child(wl)
	return row


func _symbol_cell(i: int) -> Label:
	var s := _symbol(PairReview.symbol(i), 22)
	s.custom_minimum_size.x = UIStyle.px(32)
	return s


static func _symbol(sym: String, px: float) -> Label:
	var l := UI.label(sym, "Body", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_font_size_override("font_size", UIStyle.px(px))
	l.add_theme_color_override("font_color", UIStyle.TEXT)
	return l


static func done_mark() -> Control:
	## In place of Play once today's play is done (the Games list, the game page): a grey
	## tick and "Done".
	var row := UI.hbox(4)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.custom_minimum_size.x = UIStyle.px(84)
	var ic := UI.icon("check", UIStyle.FAINT, 14)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(ic)
	var l := UI.label("Done", "Small")
	l.add_theme_color_override("font_color", UIStyle.FAINT)
	row.add_child(l)
	return row


static func pairs_card(col: VBoxContainer) -> void:
	## The game page's "Your pairs": how many kept, how many still learning, when the next
	## come, and each pair kept (those kept last outlined).
	var card := UI.card(col, "Card", 8)
	card.add_child(UI.label("Your pairs", "Subheading"))
	if not PairReview.started():
		card.add_child(UI.label("You learn your first 2 pairs in your first play.", "Small", true))
		return
	var c := PairReview.counts()
	var big := UI.hbox(8)
	var n := UI.label(str(int(c["kept"])), "Title")
	n.add_theme_font_size_override("font_size", UIStyle.px(34))
	big.add_child(n)
	var kl := UI.label("pair kept" if int(c["kept"]) == 1 else "pairs kept", "Body")
	kl.size_flags_vertical = Control.SIZE_SHRINK_END
	big.add_child(kl)
	card.add_child(big)
	var line := "Still learning: %d" % int(c["learning"])
	var d := PairReview.today()
	if not PairReview.done_today(d) and not PairReview.due_on(d).is_empty():
		line += " · Today: " + _pairs_text(PairReview.due_on(d).size())
	else:
		var nd := PairReview.next_due(d)
		if nd == d + 1:
			line += " · Tomorrow: " + _pairs_text(PairReview.due_on(nd).size())
		elif nd > d:
			line += " · Next pairs " + PairReview.in_days(nd - d)
	card.add_child(UI.label(line, "Muted", true))
	var kept: Array = []   # [kept day, pair]
	var ps := PairReview.pairs()
	for k in ps:
		var p: Dictionary = ps[k]
		if p.has("kept"):
			kept.append([int(p["kept"]), int(k)])
	if kept.is_empty():
		return
	kept.sort()
	var last := int(kept[kept.size() - 1][0])
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", UIStyle.px(6))
	grid.add_theme_constant_override("v_separation", UIStyle.px(6))
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in kept:
		var t := PICTURES.kept_tile(PairReview.symbol(int(e[1])), PairReview.word(int(e[1])), int(e[0]) == last)
		grid.add_child(t)
	card.add_child(grid)


static func _pairs_text(n: int) -> String:
	return "%d %s" % [n, "pair" if n == 1 else "pairs"]


static func _title_with_picture(spec: TaskSpec) -> Control:
	## The rules page's top, as in the other games: the picture, 48 px, next to the name.
	var row := UI.hbox(12)
	row.add_child(GameTile.make(spec.id, 48))
	var name_label := UI.label(spec.display_name, "Title", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	return row


static func _game_line(spec: TaskSpec) -> Control:
	## The end page's top line, as in the other games: the 40 px picture and the name.
	var row := UI.hbox(12)
	row.add_child(GameTile.make(spec.id, 40))
	var name_label := UI.label(spec.display_name, "Subheading", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	return row
