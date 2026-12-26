class_name PresentationBase
extends Control
## Contract from design/02_task_anatomy.md section 6, plus the shared pages every
## presentation inherits (Avadhan design, frames 04, 06 and 07; wording from
## mockup 7, 14 Dec): instructions, between rounds (always waits for a tap, decided
## 12 Dec), game complete, the assessment pages and the confidence sheet. A
## presentation renders and collects input; it never scores, adapts, or sees the
## expected answer before show_feedback.

signal _overlay_pressed
signal _confidence_chosen(level: int)

const SLOT_NAMES := {"warm_up": "Warm-up", "core": "Main game", "challenge": "Challenge", "cool_down": "Cool-down", "assessment": "Assessment", "free_play": "Free play"}

var _overlay: PanelContainer
var _overlay_body: VBoxContainer
var _overlay_button: Button
var _overlay_alt: Button
var _howto_button: Button   # round 8 (mockup 6): "How to play" above Start on the rules page
var _alt_chosen := false
var _conf_panel: PanelContainer
var _conf_buttons: Array[Button] = []
var spec_ref: TaskSpec
var _trial_gen := 0   # bumped by cancel_trial(): steps of a dropped trial stop at their next pause
## Filled by TaskRunner (slot, mode, rounds, trials, practice, typical_trial_s) and
## by the session (points_round, points_run, next_label). Never holds answers.
var context: Dictionary = {}

var overlay: PanelContainer:
	get: return _overlay
var howto_button: Button:
	get: return _howto_button
## The how-to-play cards while they are on screen, else null (round 8).
var howto: HowToCards = null
var overlay_button: Button:
	get: return _overlay_button
var overlay_alt_button: Button:
	get: return _overlay_alt
var conf_panel: PanelContainer:
	get: return _conf_panel
var conf_buttons: Array[Button]:
	get: return _conf_buttons


func _ensure_ui() -> void:
	if _overlay:
		move_child(_overlay, get_child_count() - 1)
		move_child(_conf_panel, get_child_count() - 1)
		return
	_overlay = PanelContainer.new()
	_overlay.theme_type_variation = "Screen"
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", UIStyle.px(20))
	m.add_theme_constant_override("margin_right", UIStyle.px(20))
	m.add_theme_constant_override("margin_top", UIStyle.px(14))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(24))
	_overlay.add_child(m)
	var col := UI.vbox(12)
	m.add_child(col)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_overlay_body = UI.vbox(14)
	_overlay_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_overlay_body)
	_howto_button = UI.button("How to play", "GhostButton", 52, func(): show_howto(false))
	_howto_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_howto_button.visible = false
	col.add_child(_howto_button)
	_overlay_button = UI.primary("Start")
	_overlay_button.pressed.connect(func():
		_alt_chosen = false
		_overlay_pressed.emit())
	col.add_child(_overlay_button)
	_overlay_alt = UI.button("Later", "GhostButton", 52)
	_overlay_alt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_overlay_alt.pressed.connect(func():
		_alt_chosen = true
		_overlay_pressed.emit())
	_overlay_alt.visible = false
	col.add_child(_overlay_alt)
	add_child(_overlay)
	_overlay.visible = false

	_conf_panel = PanelContainer.new()
	_conf_panel.theme_type_variation = "Sheet"
	_conf_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_conf_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var cbox := UI.vbox(12)
	_conf_panel.add_child(cbox)
	var handle := ColorRect.new()
	handle.color = UIStyle.BORDER
	handle.custom_minimum_size = Vector2(UIStyle.px(40), UIStyle.px(4))
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cbox.add_child(handle)
	cbox.add_child(UI.label("How sure were you?", "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER))
	var row := UI.hbox(10)
	cbox.add_child(row)
	var level := 1
	for t in ["Unsure", "Fairly sure", "Sure"]:
		var b := UI.secondary(t, Callable(), 56)
		var lv := level
		b.pressed.connect(func(): _confidence_chosen.emit(lv))
		row.add_child(b)
		_conf_buttons.append(b)
		level += 1
	cbox.add_child(UI.label("We ask this once a round. It doesn't change your score.", "Small", true, HORIZONTAL_ALIGNMENT_CENTER))
	add_child(_conf_panel)
	_conf_panel.visible = false


func _clear_body() -> void:
	for c in _overlay_body.get_children():
		_overlay_body.remove_child(c)
		c.queue_free()


func _add(c: Control) -> void:
	_overlay_body.add_child(c)


func _await_button(text: String) -> void:
	_overlay_button.text = text
	_overlay_alt.visible = false
	_overlay.visible = true
	await _overlay_pressed
	_overlay.visible = false


func _await_choice(primary_text: String, alt_text: String) -> bool:
	## Two buttons; true when the primary one is pressed.
	_overlay_button.text = primary_text
	_overlay_alt.text = alt_text
	_overlay_alt.visible = true
	_overlay.visible = true
	await _overlay_pressed
	_overlay.visible = false
	_overlay_alt.visible = false
	return not _alt_chosen


func show_overlay(text: String, button_text: String) -> void:
	_ensure_ui()
	_clear_body()
	_add(UI.spacer(16))
	_add(UI.label(text, "Body", true))
	await _await_button(button_text)


func ask_confidence() -> int:
	_ensure_ui()
	_conf_panel.visible = true
	var lv: int = await _confidence_chosen
	_conf_panel.visible = false
	return lv


# ---- contract (override in presentations) ----

func setup(spec: TaskSpec, _params: Dictionary) -> void:
	spec_ref = spec
	add_to_group("presentation")


## Returns when the player confirms. `text` holds one rule per line (or plain
## sentences); full = first plays (rules, trial count, Start), otherwise the
## one-line reminder with Go.
func show_instructions(text: String, full: bool) -> void:
	_ensure_ui()
	# Round 8 (15 Dec, mockup 6): the first time each person meets a game (assessments
	# too), its 4 how-to-play cards come before the rules. Seen once they reach Got it.
	var id := spec_ref.id if spec_ref else ""
	if HowToCards.auto and HowToCards.has_cards(id) and not Profile.howto_seen(id):
		await show_howto(true)
		Profile.mark_howto_seen(id)
	_clear_body()
	var eyebrow := _eyebrow()
	if eyebrow != "":
		_add(UI.label(eyebrow, "Eyebrow"))
	_add(_title_with_picture())
	var card := UI.card(_overlay_body, "Card", 14)
	for r in split_rules(text):
		var row := UI.hbox(12)
		var dot := UIIcon.new("dot", UIStyle.ACCENT, UIStyle.px(10))
		dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		dot.custom_minimum_size.y = UIStyle.px(22)
		row.add_child(dot)
		row.add_child(UI.label(r, "Body", true))
		card.add_child(row)
	var extra := instruction_extra()
	if extra != null:
		_add(extra)
	if full:
		var meta := _meta_line()
		if meta != "":
			_add(UI.label(meta, "Muted", true))
	_howto_button.visible = HowToCards.has_cards(id)   # shows the cards again, every time
	await _await_button("Start" if full else "Go")
	_howto_button.visible = false


func show_howto(first_time: bool) -> void:
	## The game's how-to-play cards over this screen until Got it (or Skip, when
	## shown again from the rules page). Dual N-Back's words use your number of steps.
	if howto != null or spec_ref == null:
		return
	var hctx := {"steps": int(context["steps"])} if context.has("steps") else {}
	howto = HowToCards.new(spec_ref.id, hctx, first_time)
	add_child(howto)
	await howto.finished
	if is_instance_valid(howto):
		howto.queue_free()
	howto = null


## Back during play (13 Dec): the trial on screen is dropped. A pending answer or
## confidence question ends at once (the runner discards it); present() and
## feedback steps stop at their next pause. Subclasses also clear their stimulus.
func cancel_trial() -> void:
	_trial_gen += 1
	hide_chip()
	stop_trial_bar()
	if _conf_panel and _conf_panel.visible:
		_conf_panel.visible = false
		_confidence_chosen.emit(0)


## Optional example under the rules on both instructions pages (null = none).
func instruction_extra() -> Control:
	return null


## Renders the stimulus; returns the onset timestamp (Time.get_ticks_usec) of the
## first visible frame.
func present(_stimulus: Dictionary, _difficulty: Dictionary) -> int:
	return Time.get_ticks_usec()


## Collects one response. Returns {items: Array, timed_out: bool,
## first_input_us: int (0 if none), opened_us: int, complete_us: int}.
func open_input(_window: Dictionary) -> Dictionary:
	return {"items": [], "timed_out": true, "first_input_us": 0, "opened_us": Time.get_ticks_usec(), "complete_us": Time.get_ticks_usec()}


func show_feedback(_result: Dictionary, _mode: String) -> void:
	pass


const NEW_LOOK_S := 1.5   # round 8 (15 Dec, mockup 8): about 1.5 s, no tap, the clock keeps running


## Round 8 (15 Dec, mockups 8 and 9): a change you can see (look.text, such as "New
## colour: BLUE") shows on its own before the next item. Subclasses also show the new
## buttons, key, row or grid; the default shows the words only.
func show_new_look(_stimulus: Dictionary, look: Dictionary) -> void:
	var tg := _trial_gen
	show_look_chip(str(look.get("text", "")))
	await wait(NEW_LOOK_S)
	if tg == _trial_gen:
		hide_chip()


## Between rounds (frame 07, mockup 7): three tiles, the difficulty card, the
## answer strip, and Next round. Nothing starts until the player taps.
func show_round_break(info: Dictionary) -> void:
	var n := int(info.get("round_index", 0)) + 1
	var of := int(info.get("rounds", 1))
	_round_page(info, "Round %d of %d done" % [n, of] if of > 0 else "Round %d done" % n)   # 18 Dec: a game on its own clock has no last round
	await _await_button("Next round")


## After each round of a replay from Games (13 Dec): the same round page with
## Another round or Done. Returns true for another round.
func show_replay_round(info: Dictionary) -> bool:
	_round_page(info, "Round %d done" % (int(info.get("round_index", 0)) + 1))
	return await _await_choice("Another round", "Done")


static func note_chip(note: Dictionary) -> Control:
	## 18 Dec: a change the player must not miss (Dual N-Back's steps back), on a line of
	## its own under the title: an arrow and "Next round: 2 steps back", teal going up,
	## amber going down.
	var up := bool(note.get("up", true))
	var col := UIStyle.ACCENT if up else UIStyle.PROGRESS
	var chip := PanelContainer.new()
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	chip.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.ACCENT_DIM if up else UIStyle.PROGRESS_DIM, 999, Color(0, 0, 0, 0), 0, 16, 10))
	var row := UI.hbox(8)
	row.add_child(UI.icon("arrow_up" if up else "arrow_down", col, 22))
	var l := UI.label(str(note.get("text", "")), "Subheading")
	l.add_theme_color_override("font_color", col)
	row.add_child(l)
	chip.add_child(row)
	return chip


func _round_page(info: Dictionary, eyebrow: String) -> void:
	_ensure_ui()
	_clear_body()
	_add(_game_line())
	_add(UI.label(eyebrow, "Eyebrow"))
	_add(UI.label(_phrase(float(info.get("accuracy", 0.0))), "Title", true))
	if info.has("note"):   # 18 Dec: "Next round: 2 steps back"
		_add(note_chip(info["note"]))
	var c: Dictionary = info.get("catch", {})
	if not c.is_empty():   # round 8 (mockup 10): what you caught and your wrong taps
		_add(_catch_tiles(c, int(context.get("points_round", 0))))
	else:
		_add(_tiles(float(info.get("accuracy", 0.0)), int(info.get("rt_median_ms", 0)), int(context.get("points_round", 0))))
	_add_difficulty_card(info.get("changes", {}))   # this round: its start to now
	_add_strip_card("This round", info.get("outcomes", []), not c.is_empty())


func _add_review() -> void:
	pass


func show_stage_results(summary: Dictionary) -> void:
	_ensure_ui()
	_clear_body()
	_add(_game_line())
	if int(summary.get("trials", 0)) == 0:
		_add(UI.label("Time is up", "Title"))
		_add(UI.label("No questions finished. Your score stays the same.", "Body", true))
	else:
		_add(UI.label("Game complete", "Eyebrow"))
		_add(UI.label("Score %d / 1,000" % int(summary.play_score), "Title", true))
		if summary.has("personal_best"):
			_add(UI.label(str(summary.personal_best), "Subheading", true))
		var stats := UI.hbox(10)
		stats.add_child(UI.stat_tile("%d%%" % roundi(summary.accuracy * 100), "accuracy"))
		stats.add_child(UI.stat_tile(str(summary.highest_stage), "highest stage"))
		stats.add_child(UI.stat_tile("+%d" % int(context.get("points_run", 0)), "points", UIStyle.PROGRESS))
		_add(stats)
		var answers := UI.card(_overlay_body, "Card", 8)
		answers.add_child(UI.label("Questions", "Subheading"))
		answers.add_child(UI.label("%d correct · %d wrong" % [summary.correct_questions, summary.wrong_questions], "Body", true))
		answers.add_child(UI.label("Timed out (included in wrong): %d" % summary.timeouts, "Muted", true))
		_add_difficulty_card(TaskRunner.describe_changes(spec_ref, summary.start_difficulty, summary.end_difficulty))
	await _await_button(str(context.get("next_label", "See summary")))


func show_completion(summary: Dictionary) -> void:
	_ensure_ui()
	_clear_body()
	if str(summary.get("mode", "")) == "assessment":
		_add(UI.label("Assessment complete", "Eyebrow"))
		_add(_title_with_picture())
		if str(context.get("series_kind", "")) != "":
			_add(_parts_strip(int(context.get("parts", 3)), int(context.get("parts", 3))))
		# "Your starting point is about 4 squares. You'll find it on Profile." (mockup 7)
		_add(UI.label(str(summary.get("result_text", "You'll find it on Profile.")), "Muted", true))
		await _await_button("Continue")
		return
	_add(_game_line())   # round 8 (mockup 3): so "Nice and steady" isn't read as a game's name
	if bool(summary.get("out_of_time", false)) and int(summary.get("trials", 0)) == 0:
		# 18 Dec: the game's own time ran out before its first counted answer
		_add(UI.label("Time is up", "Eyebrow"))
		var practised := int(summary.get("answered", 0)) > 0
		_add(UI.label("Only practice this time" if practised else "No answers this time", "Title", true))
		if practised:
			_add(UI.label("Practice doesn't count. Next time this game starts with practice again.", "Muted", true))
		await _await_button(str(context.get("next_label", "Next game")))
		return
	_add(UI.label("Game complete", "Eyebrow"))
	_add(UI.label(_phrase(float(summary.get("accuracy", 0.0))), "Title", true))
	if summary.has("personal_best"):
		_add(UI.label(str(summary.personal_best), "Subheading", true))
	if summary.has("note"):   # 18 Dec: changed after the last round played, "Now at 2 steps back"
		_add(note_chip(summary["note"]))
	var c: Dictionary = summary.get("catch", {})
	if not c.is_empty():   # round 8 (mockup 10): the whole game's catches and wrong taps
		_add(_catch_tiles(c, int(context.get("points_run", 0))))
	elif summary.has("longest_listen_s") or summary.has("longest_read_sentences"):
		var count := int(summary.get("longest_read_sentences", 0))
		var longest := str(count) if count > 0 else UI.clock_text(float(summary["longest_listen_s"]))
		var label := "most sentences" if count > 0 else "longest"
		_add(_message_tiles(int(summary["right"]), int(summary["trials"]), longest, label, int(context.get("points_run", 0))))
	else:
		_add(_tiles(float(summary.get("accuracy", 0.0)), int(summary.get("rt_median_ms", 0)), int(context.get("points_run", 0))))
	_add_review()
	if spec_ref:   # the whole game: its start to its end
		_add_difficulty_card(TaskRunner.describe_changes(spec_ref, summary.get("start_difficulty", {}), summary.get("end_difficulty", {})))
	var info: Dictionary = summary.get("last_round", {})
	_add_strip_card("Last round", info.get("outcomes", []), not c.is_empty())
	await _await_button(str(context.get("next_label", "Next game")))


## After part 1 or 2 of a 3-part series (13 Dec): the player does the next part
## now or later; later parts open the next sessions. Returns true for "now".
func show_part_done(info: Dictionary) -> bool:
	_ensure_ui()
	_clear_body()
	var done := int(info.get("parts_done", 1))
	var parts := int(info.get("parts", 3))
	var left := parts - done
	_add(_game_line())
	_add(UI.label("Assessment", "Eyebrow"))
	_add(UI.label("Part %d of %d done" % [done, parts], "Title", true))
	_add(_parts_strip(done, parts))
	_add(UI.label("%d part%s left, about a minute each. Do the next one now, or later: it then comes first in your next session." % [left, "s" if left != 1 else ""], "Muted", true))
	return await _await_choice("Next part now", "Later")


func _title_with_picture() -> Control:
	## Round 8 (15 Dec, mockups 3 and 6): the game's picture, 48 px, next to its name.
	var name_label := UI.label(spec_ref.display_name if spec_ref else "", "Title", true)
	if spec_ref == null:
		return name_label
	var row := UI.hbox(12)
	row.add_child(GameTile.make(spec_ref.id, 48))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	return row


func _game_line() -> Control:
	## Round 8 (15 Dec, mockup 3): after a game, between rounds and between parts, a
	## top line with the game's 40 px picture and its name.
	var row := UI.hbox(12)
	if spec_ref == null:
		return row
	row.add_child(GameTile.make(spec_ref.id, 40))
	var name_label := UI.label(spec_ref.display_name, "Subheading", true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name_label)
	return row


static func _parts_strip(done: int, parts: int) -> Control:
	var strip := UIBar.new(0.0, UIStyle.ACCENT, 8)
	var cols: Array = []
	for i in parts:
		cols.append(UIStyle.ACCENT if i < done else UIStyle.BORDER)
	strip.segment_colors = cols
	return strip


func teardown() -> void:
	pass


# ---- shared page pieces ----

func _eyebrow() -> String:
	var parts: Array = []
	var slot := str(context.get("slot", ""))
	if context.has("part"):
		parts.append("Assessment · part %d of %d" % [int(context["part"]), int(context.get("parts", 3))])
	elif SLOT_NAMES.has(slot):
		parts.append(SLOT_NAMES[slot])
	if spec_ref:
		var prim: Array = spec_ref.data.get("targets", {}).get("primary", [])
		if not prim.is_empty():
			parts.append(Tasks.skill_name(str(prim[0])))
	return " · ".join(PackedStringArray(parts))


func _meta_line() -> String:
	var practice := int(context.get("practice", 0))
	var play_s := float(context.get("play_s", 0.0))
	if play_s > 0.0:   # 18 Dec: a Start session game plays until its own clock ends, practice included
		var line := "%s to play" % UI.clock_text(play_s)
		return line + (" · the first %d are practice" % practice if practice > 0 else "")
	var trials := int(context.get("trials", 0))
	if trials <= 0:
		return ""
	var minutes := maxi(1, int(round(trials * float(context.get("typical_trial_s", 2.0)) / 60.0)))
	var parts: Array = ["%d answer%s" % [trials, "s" if trials != 1 else ""], "about %d minute%s" % [minutes, "s" if minutes != 1 else ""]]
	if practice > 0:
		parts.append("%d to practise first" % practice)
	return " · ".join(PackedStringArray(parts))


static func split_rules(text: String) -> Array:
	var out: Array = []
	var by_line := text.contains("\n")
	var parts := text.split("\n", false) if by_line else text.split(". ", false)
	for i in parts.size():
		var s := parts[i].strip_edges()
		if s == "":
			continue
		if not by_line and i < parts.size() - 1 and not s.ends_with("."):
			s += "."
		out.append(s)
	return out


static func _phrase(acc: float) -> String:
	if acc >= 0.9:
		return "Sharp and focused"
	if acc >= 0.75:
		return "Nice and steady"
	if acc >= 0.5:
		return "Good effort"
	return "Stretching your limits"


static func _tiles(acc: float, rt_ms: int, points: int) -> HBoxContainer:
	## "87% right", "0.63 s typical answer" (the median), "+473 points" (mockup 7).
	var row := UI.hbox(10)
	row.add_child(UI.stat_tile("%d%%" % int(round(acc * 100.0)), "right"))
	row.add_child(UI.stat_tile(PlainUnits.seconds(rt_ms / 1000.0) + " s" if rt_ms > 0 else "-", "typical answer"))
	row.add_child(UI.stat_tile("+%d" % points, "points", UIStyle.PROGRESS))
	return row


static func _message_tiles(right: int, n: int, longest: String, label: String, points: int) -> HBoxContainer:
	## v2 item 4 (18 Dec, mockup screen 5): "7 of 8" right, "0:16" longest (the longest
	## message heard), "+240" points.
	var row := UI.hbox(10)
	row.add_child(UI.stat_tile("%d of %d" % [right, n], "right"))
	row.add_child(UI.stat_tile(longest, label))
	row.add_child(UI.stat_tile("+%d" % points, "points", UIStyle.PROGRESS))
	return row


static func _catch_tiles(c: Dictionary, points: int) -> HBoxContainer:
	## Round 8 (mockup 10), the games that count only what you should tap: "9" "of 12
	## matches caught", "2" "wrong taps" ("1" "wrong tap"), "+109" "points".
	var row := UI.hbox(10)
	var wrong := int(c.get("false_taps", 0))
	var tiles := [
		UI.stat_tile(str(int(c.get("caught", 0))), "of %d %s" % [int(c.get("targets", 0)), str(c.get("label", "caught"))]),
		UI.stat_tile(str(wrong), "wrong tap" if wrong == 1 else "wrong taps"),
		UI.stat_tile("+%d" % points, "points", UIStyle.PROGRESS),
	]
	for t in tiles:
		var cap := (t.get_child(0) as Control).get_child(1) as Label   # the caption may take two lines
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap.custom_minimum_size.x = UIStyle.px(60)
		row.add_child(t)
	return row


## The difficulty card (mockup 7): "Difficulty up: 14% → 43%", a bar from the start
## to now, and every setting in plain words: the ones that changed ("Time to
## answer: 0.75 s, was 1.05 s"), then the ones that did not. ch comes from
## TaskRunner.describe_changes.
func _add_difficulty_card(ch: Dictionary) -> void:
	if ch.is_empty():
		return
	var card := UI.card(_overlay_body, "Card", 8)
	for c in difficulty_card_parts(ch):
		card.add_child(c)


static func difficulty_card_parts(ch: Dictionary) -> Array:
	var a := float(ch.get("from", 0.0))
	var b := float(ch.get("to", 0.0))
	var pa := int(round(a * 100.0))
	var pb := int(round(b * 100.0))
	var dir := str(ch.get("direction", "steady"))
	if pa == pb:
		dir = "steady"   # settings moved both ways and the percent stayed the same
	var head := UI.hbox(10)
	var kind := "minus"
	var col := UIStyle.MUTED
	var title := "Difficulty steady at %d%%" % pb
	if dir == "up":
		kind = "arrow_up"
		col = UIStyle.ACCENT
		title = "Difficulty up: %d%% → %d%%" % [pa, pb]
	elif dir == "down":
		kind = "arrow_down"
		col = UIStyle.PROGRESS
		title = "Difficulty down: %d%% → %d%%" % [pa, pb]
	head.add_child(UI.icon(kind, col, 22))
	var t := UI.label(title, "Subheading", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var out: Array = [head, UICharts.ChangeBar.new(a, b, dir)]
	var legend := UI.hbox(16)
	match dir:
		"up":
			legend.add_child(UICharts.legend_item(UIStyle.ACCENT_MID, false, "Start %d%%" % pa))
			legend.add_child(UICharts.legend_item(UIStyle.ACCENT, false, "Now %d%%" % pb))
		"down":
			legend.add_child(UICharts.legend_item(UIStyle.ACCENT_MID, false, "Now %d%%" % pb))
			legend.add_child(UICharts.legend_item(UIStyle.PROGRESS, true, "Start %d%%" % pa))
		_:
			legend.add_child(UICharts.legend_item(UIStyle.ACCENT_MID, false, "Start and now %d%%" % pb))
	out.append(legend)
	for line in change_lines(ch):
		var l := UI.label(str(line["text"]), "Small" if line["muted"] else "Body", true)
		if not line["muted"]:
			l.add_theme_font_size_override("font_size", UIStyle.px(14))
		out.append(l)
	return out


static func change_lines(ch: Dictionary) -> Array:
	## The card's sentences: [{text, muted}]. "Time to answer: 0.75 s, was 1.05 s"
	## for each changed setting, then one muted line, "Unchanged: colours to choose
	## from, 2", or "Same settings as at the start: …" when none changed. Several
	## settings in that line are kept apart with semicolons.
	var out: Array = []
	var changed: Array = ch.get("changed", [])
	for c in changed:
		out.append({"text": "%s: %s, was %s" % [str(c["label"]), str(c["text"]), str(c["was"])], "muted": false})
	var items: Array = []
	for u in ch.get("unchanged", []):
		var lab := str(u["label"])
		items.append("%s, %s" % [lab.substr(0, 1).to_lower() + lab.substr(1), str(u["text"])])
	if not items.is_empty():
		var lead := "Unchanged: " if not changed.is_empty() else "Same settings as at the start: "
		out.append({"text": lead + "; ".join(PackedStringArray(items)), "muted": true})
	return out


func _add_strip_card(title: String, outcomes: Array, catch := false) -> void:
	## catch (round 8, mockup 10): a game that counts only what you should tap says
	## "missed" in place of "too slow"; its turns with nothing to tap have no dot.
	outcomes = outcomes.filter(func(o): return str(o) != "none")
	if outcomes.is_empty():
		return
	var card := UI.card(_overlay_body, "Card", 10)
	card.add_child(UI.label(title, "Small"))
	var strip := UIBar.new(0.0, UIStyle.ACCENT, 8)
	var cols: Array = []
	for o in outcomes:
		cols.append(UIStyle.ACCENT if o == "correct" else (UIStyle.PROGRESS if o == "slow" else UIStyle.ERROR))
	strip.segment_colors = cols
	card.add_child(strip)
	var legend := UI.hbox(16)
	for pair in [["right", UIStyle.ACCENT], ["wrong", UIStyle.ERROR], ["missed" if catch else "too slow", UIStyle.PROGRESS]]:
		var h := UI.hbox(6)
		var dot := UIIcon.new("dot", pair[1], UIStyle.px(12))
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(UI.label(str(pair[0]), "Small"))
		legend.add_child(h)
	card.add_child(legend)


# ---- helpers for presentations ----

## Round 8 (15 Dec, point 9): an answer button answers the moment a finger touches
## it, with any finger. Godot's buttons answer when the finger lifts, and only the
## first finger reaches them (as a mouse), so a touch in time with a late lift was
## lost as "too slow" and a second finger did nothing. The touch itself now answers;
## the button's own press (first finger, mouse, tests) still does too, so every
## answer handler ignores a second call for the same tap.
static func answer_on_touch(b: BaseButton, cb: Callable) -> void:
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	b.pressed.connect(cb)
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed:
			cb.call())


var fb_chip: PanelContainer
var _fb_icon: UIIcon
var _fb_label: Label
var trial_bar: UIBar
var _trial_tween: Tween


var _hint_label: Label


func make_hint() -> Label:
	## The one-line reminder above the stimulus (frame 05: "Tap the ink colour").
	var l := UI.label(TaskRunner.fill_text(str(spec_ref.data.get("reminder", "")), spec_ref) if spec_ref else "", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size = Vector2(0, UIStyle.px(22))
	_hint_label = l
	return l


func refresh_hint(d: Dictionary) -> void:
	## Before each item: the reminder line reads the difficulty now ("2 steps back").
	if _hint_label and is_instance_valid(_hint_label) and spec_ref:
		_hint_label.text = TaskRunner.fill_text(str(spec_ref.data.get("reminder", "")), spec_ref, d)


func make_feedback_chip() -> PanelContainer:
	fb_chip = PanelContainer.new()
	fb_chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fb_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var row := UI.hbox(8)
	fb_chip.add_child(row)
	_fb_icon = UIIcon.new("check", UIStyle.SUCCESS, UIStyle.px(16))
	_fb_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_fb_icon)
	_fb_label = UI.label("", "Subheading")
	row.add_child(_fb_label)
	fb_chip.visible = false
	return fb_chip


func show_chip(outcome: String, text: String) -> void:
	## outcome: correct / wrong / slow. Colours from the design (frame 06).
	if fb_chip == null:
		return
	var fg := UIStyle.SUCCESS
	var bg := Color("#0F2E26")
	var kind := "check"
	if outcome == "wrong":
		fg = UIStyle.ERROR
		bg = UIStyle.ERROR_DIM
		kind = "close"
	elif outcome == "slow":
		fg = UIStyle.PROGRESS
		bg = UIStyle.PROGRESS_DIM
		kind = "clock"
	fb_chip.add_theme_stylebox_override("panel", UIStyle.box(bg, 999, Color(0, 0, 0, 0), 0, 14, 8))
	_fb_icon.visible = true   # the new-look chip may have hidden it or made it a dot
	_fb_icon.custom_minimum_size = Vector2.ONE * UIStyle.px(16)
	_fb_icon.kind = kind
	_fb_icon.set_color(fg)
	_fb_label.add_theme_color_override("font_color", fg)
	_fb_label.text = text
	fb_chip.visible = true


func show_look_chip(text: String, dot: Variant = null) -> void:
	## The words at the top during the new-look pause (mockup 8): blue-green on dark
	## blue-green, with a dot in the new colour when there is one.
	if fb_chip == null:
		return
	fb_chip.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.ACCENT_DIM, 999, Color(0, 0, 0, 0), 0, 14, 8))
	_fb_icon.visible = dot != null
	if dot != null:
		_fb_icon.kind = "dot"
		_fb_icon.custom_minimum_size = Vector2.ONE * UIStyle.px(20)
		_fb_icon.set_color(dot)
	_fb_label.add_theme_color_override("font_color", UIStyle.ACCENT)
	_fb_label.text = text
	fb_chip.visible = true


func hide_chip() -> void:
	if fb_chip:
		fb_chip.visible = false


static func feedback_text(result: Dictionary) -> Array:
	## [outcome, text] for the chip: "Correct · 480 ms", "Not quite", "Too slow".
	var ok: bool = result.get("correct", false)
	var rt := int(result.get("rt_ms", -1))
	if ok:
		return ["correct", "Correct · %d ms" % rt if rt > 0 else "Correct"]
	if str(result.get("error_type", "")) == "anticipation":
		return ["wrong", "Too early"]
	var resp: Array = result.get("response", [])
	if resp.is_empty() and str(result.get("expected", "")) != "none":
		return ["slow", "Too slow"]
	return ["wrong", "Not quite"]


func make_trial_bar() -> UIBar:
	## Time left for this trial: 200 x 4, amber on dark, drains while input is open.
	trial_bar = UIBar.new(1.0, UIStyle.PROGRESS, 4)
	trial_bar.track = UIStyle.SURFACE_HI
	trial_bar.custom_minimum_size.x = UIStyle.px(200)
	trial_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trial_bar.modulate.a = 0.0
	return trial_bar


func start_trial_bar(timeout_ms: float) -> void:
	if trial_bar == null or timeout_ms <= 0.0:
		return
	if _trial_tween:
		_trial_tween.kill()
	trial_bar.set_value(1.0)
	trial_bar.modulate.a = 1.0
	_trial_tween = create_tween()
	_trial_tween.tween_method(trial_bar.set_value, 1.0, 0.0, timeout_ms / 1000.0)


func stop_trial_bar() -> void:
	if _trial_tween:
		_trial_tween.kill()
		_trial_tween = null
	if trial_bar:
		trial_bar.modulate.a = 0.0


static func tile_style(bg: Color, radius: float = 18.0) -> StyleBoxFlat:
	## Option tile (84 px, radius 18) with the inset bottom shade from the mockup.
	var sb := UIStyle.box(bg, radius)
	sb.border_color = bg.darkened(0.28)
	sb.border_width_bottom = UIStyle.px(3)
	return sb


static func text_on(bg: Color) -> Color:
	return Color("#1A1700") if bg.get_luminance() > 0.6 else Color.WHITE


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func first_frame_us() -> int:
	await get_tree().process_frame
	return Time.get_ticks_usec()
