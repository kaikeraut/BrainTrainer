extends Control
## Hosts one session (frames 04 to 07): plans slots and runs each TaskRun with its
## presentation under the HUD (exit, task and round, time left, task strip, trial
## dots). Rounds wait for a tap between them (decided 12 Dec). Points are the game
## layer and are kept apart from ability data.
## 18 Dec: each game of a Start session has its own clock, its part of the session's
## minutes (SessionPlanner.share_seconds), shown at the top right. It runs from the
## game's first question (practice included) through its round pages, stops while "End
## session?" is open, and at 0 the game stops at once (TaskRunner.time_up) and its end
## page comes; then the next game. Rounds go on until then.
## Modes (Profile.pending_session.mode): "training" (default, planned and timed),
## "assessment" (parts of one task's series) and "free_play" (13 Dec: one game from
## the Games list, a round at a time until Done; XP and difficulty count as in
## training, but no check-in, clock, assessment part, session count).
## v2 item 2 (17 Dec): a Start session opens with Word Recall's words (before an assessment
## part too) and, when its games are done, asks for them back before the scores
## (WordRecall, WordRecallPanel). Ending early skips the asking, and nothing of it is saved.
## v2 item 3 (18 Dec): Pair Review, once a day. In Auto, a Start session plays it right after
## Word Recall's words on days it has pairs due (and its first day), outside the clock: its
## time is on top of the minutes picked. From Games it plays on its own (free play). Ending
## before its end page saves nothing of it (PairReview, PairReviewPanel).

const FREE_PLAY_EASE := 1   # a replay re-enters one step easier, like a core slot
# The top bar (18 Dec): its sides, the X on the left and the clock on the right, and the
# gaps. The game bar between them gets thinner pieces when many games would not fit.
const HUD_MARGIN := 16
const HUD_SIDE := 76
const HUD_GAP := 8
const SEGMENT_W := 28
const SEGMENT_MIN_W := 4

var end_button: Button
var host: Control
var title_label: Label
var time_label: Label
var time_icon: UIIcon
var time_pill: PanelContainer
var task_strip: HBoxContainer
var dots: UIDots
var progress: UIBar
var diff_row: HBoxContainer   # 14 Dec, mockup 7: the difficulty during play, not in assessments
var diff_bar: UIBar
var diff_value: Label
var diff_arrow: UIIcon
var diff_tween: Tween
var diff_now := -1.0   # the current game's difficulty, 0..1; -1 before it is known
var diff_gen := 0
var session_id := ""
var started_at := ""
var points := 0
var points_run := 0
var points_round := 0
var streak := 0
var trials_total := 0
var active_s := 0.0   # time on screen in this session's games (14 Dec), pauses not counted
var correct_total := 0
var run_summaries: Array = []
var current: TaskRunner
var current_pres: Node
var stop_requested := false
var time_left_s := 0.0      # 18 Dec: the current game's own time left (a Start session)
var time_up := false         # the current game's clock reached 0
var clock_started := false   # the current game's clock: from its first question (13 Dec decision), practice included
var game_seconds := 0.0      # the current game's whole time; 0 = no clock (free play, assessment parts)
var clock_rate := 1.0        # tests run the game clocks faster
var timed := false
var slot_index := 0
var slot_count := 0
var round_index := -1
var round_count := 0
var round_trials := 0
var round_outcomes: Array = []
var practice_n := 0       # round 8: "Practice 3 of 6" in the top line while practice runs
var practice_total := 0
var catch_dots := false   # round 8 (mockup 10): only the turns that count get a dot, no dots ahead
var assess_done := 0
var assess_total := 0
var session_mode := "training"
var current_mode := "training"
var part_title := "Assessment"   # "Baseline · Part 1 of 3", set before the part starts
var part_summaries: Array = []
var part_notes: Array = []
var free_name := ""   # free play: the game's name for the HUD title
var answered := 0   # round 8 (15 Dec): answers in this session, practice included; none = it counts nothing
var back_to := ""   # where a session left before its first answer goes (the page it was started from)
var back_sheet: Control   # "End session?" (13 Dec: back during a game asks first)
var sheet_text: Label
var sheet_open := false
var recall_phase := ""   # v2 item 2: "words", "pick" or "result" while Word Recall is on screen
var recall_panel: WordRecallPanel
var recall_summary: Dictionary = {}   # the Word Recall play, once saved
var recall_ms := 0.0   # Word Recall's own time: its words or pick on screen, the sheet closed (time away doesn't count)
var review_phase := ""   # v2 item 3: "rules", "asks", "teach" or "end" while Pair Review is on screen
var review_panel: PairReviewPanel
var review_summary: Dictionary = {}   # the Pair Review play, once saved
var review_ms := 0.0   # Pair Review's own time: its pairs on screen, the sheet closed


func _ready() -> void:
	if str(Profile.pending_session.get("task_id", "")) == "route_planner":
		set_process(false)
		Profile.pending_session["route_back"] = UI.came_from if UI.came_from in ["res://ui/games.tscn", "res://ui/skill.tscn"] else "res://ui/games.tscn"
		UI.go_to("res://ui/route_planner.tscn")
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := PanelContainer.new()
	bg.theme_type_variation = "Screen"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var col := UI.vbox(0)
	bg.add_child(col)
	col.add_child(_build_hud())
	host = Control.new()
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(host)
	_run_session.call_deferred()


func _build_hud() -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", UIStyle.px(HUD_MARGIN))
	m.add_theme_constant_override("margin_right", UIStyle.px(HUD_MARGIN))
	m.add_theme_constant_override("margin_top", UIStyle.px(16))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(8))
	var v := UI.vbox(8)
	m.add_child(v)
	var row := UI.hbox(HUD_GAP)
	v.add_child(row)
	var left := Control.new()
	left.custom_minimum_size = Vector2(UIStyle.px(HUD_SIDE), UIStyle.px(44))
	row.add_child(left)
	end_button = Button.new()
	end_button.focus_mode = Control.FOCUS_NONE
	end_button.tooltip_text = "End session"
	end_button.custom_minimum_size = Vector2(UIStyle.px(44), UIStyle.px(44))
	end_button.size = end_button.custom_minimum_size
	var sb := UIStyle.box(UIStyle.SURFACE, 12, UIStyle.BORDER, 2)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		end_button.add_theme_stylebox_override(st, sb)
	end_button.add_child(UI.centered_icon("close", UIStyle.MUTED, 18))
	end_button.pressed.connect(_on_end)
	left.add_child(end_button)
	var center := UI.vbox(5)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	title_label = UI.label("", "Small", false, HORIZONTAL_ALIGNMENT_CENTER)
	title_label.add_theme_font_override("font", UIStyle.bold_font())
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS   # a long title never pushes the page wider (18 Dec)
	center.add_child(title_label)
	task_strip = UI.hbox(4)
	task_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(task_strip)
	row.add_child(center)
	var right := HBoxContainer.new()
	right.alignment = BoxContainer.ALIGNMENT_END
	right.custom_minimum_size = Vector2(UIStyle.px(HUD_SIDE), 0)
	time_pill = PanelContainer.new()
	time_pill.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 999, UIStyle.BORDER, 2, 12, 7))
	time_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	time_pill.visible = false   # _hud() shows it for a game on its own clock (18 Dec)
	var tp := UI.hbox(6)
	time_icon = UIIcon.new("clock", UIStyle.MUTED, UIStyle.px(14))
	time_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tp.add_child(time_icon)
	time_label = UI.label("", "Body")
	time_label.add_theme_font_override("font", UIStyle.bold_font())
	time_label.add_theme_font_size_override("font_size", UIStyle.px(14))
	tp.add_child(time_label)
	time_pill.add_child(tp)
	right.add_child(time_pill)
	row.add_child(right)
	dots = UIDots.new()
	v.add_child(dots)
	progress = UIBar.new(0.0, UIStyle.ACCENT, 4)
	progress.visible = false
	v.add_child(progress)
	v.add_child(_build_diff_row())
	return m


func _build_diff_row() -> Control:
	## "Difficulty ▬▬▬── ↑ 42%" under the answer dots (mockup 7): it slides with
	## every change and a small arrow shows for a second.
	diff_row = UI.hbox(8)
	diff_row.custom_minimum_size = Vector2(UIStyle.px(250), 0)
	diff_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var dl := UI.label("Difficulty", "Tiny")
	dl.add_theme_color_override("font_color", UIStyle.MUTED)
	diff_row.add_child(dl)
	diff_bar = UIBar.new(0.0, UIStyle.ACCENT, 4)
	diff_bar.track = UIStyle.SURFACE_HI
	diff_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	diff_row.add_child(diff_bar)
	var vr := UI.hbox(3)
	vr.alignment = BoxContainer.ALIGNMENT_END
	vr.custom_minimum_size = Vector2(UIStyle.px(46), 0)
	diff_arrow = UIIcon.new("arrow_up", UIStyle.ACCENT, UIStyle.px(11))
	diff_arrow.weight = 2.8
	diff_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	diff_arrow.visible = false
	vr.add_child(diff_arrow)
	diff_value = UI.label("", "Tiny")
	diff_value.add_theme_color_override("font_color", UIStyle.TEXT)
	diff_value.add_theme_font_override("font", UIStyle.bold_font())
	vr.add_child(diff_value)
	diff_row.add_child(vr)
	diff_row.visible = false
	return diff_row


func _on_difficulty_now(_run_id: String, value: float, change: int) -> void:
	var first := diff_now < 0.0
	diff_now = value
	diff_value.text = "%d%%" % int(round(value * 100.0))
	if diff_tween:
		diff_tween.kill()
		diff_tween = null
	if first or change == 0:
		diff_bar.set_value(value)
	else:
		diff_tween = create_tween()
		diff_tween.tween_method(diff_bar.set_value, diff_bar.value, value, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if change != 0:
		diff_arrow.kind = "arrow_up" if change > 0 else "arrow_down"
		diff_arrow.set_color(UIStyle.ACCENT if change > 0 else UIStyle.PROGRESS)
		diff_arrow.visible = true
		diff_gen += 1
		var tw := create_tween()   # ends with this page, so it never fires after the session closes
		tw.tween_interval(1.0)
		tw.tween_callback(_hide_arrow.bind(diff_gen))
	_hud()


func _hide_arrow(g: int) -> void:
	if g == diff_gen:   # a newer change keeps its own second
		diff_arrow.visible = false


func _on_end() -> void:
	## Ends at once: the current run is abandoned, completed trials are kept,
	## and the summary shows partial results (session marked stopped early).
	if recall_phase == "result" and recall_panel:
		recall_panel.finish()   # Word Recall is saved by now: X goes on to the scores
		return
	if review_phase == "end" and review_panel:
		review_panel.finish()   # Pair Review is saved by now: X goes on
		return
	if stop_requested:
		return
	stop_requested = true
	end_button.disabled = true
	if current:
		current.abort()
	if recall_panel:
		recall_panel.cancel()   # Word Recall's words or pick: nothing of it is saved
	if review_panel:
		review_panel.cancel()   # Pair Review before its end page: nothing of it is saved


func _notification(what: int) -> void:
	## Leaving the app during a game (13 Dec decision): the Home button, switching apps,
	## the screen going off, a call or the notification shade pause it as back does.
	## "End session?" opens, the clock stops and the item on screen is dropped (its
	## answer time would include the time away). Coming back finds the sheet open.
	if (what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT) and BackNav.pause_on_leave:
		_pause_on_leave.call_deferred()   # not while the notification goes through the tree: the sheet cannot be added then


func _pause_on_leave() -> void:
	if is_inside_tree() and not sheet_open and not stop_requested and recall_phase != "result" and review_phase != "end":
		_ask_end()


func go_back() -> void:
	## Android back or Esc (13 Dec): ask before ending. The game pauses: the item on
	## screen is dropped and a new one follows Keep playing. Back again = Keep playing.
	if recall_phase == "result" and recall_panel:
		recall_panel.finish()   # the last screen before the scores: back goes on
	elif review_phase == "end" and review_panel:
		review_panel.finish()   # Pair Review's end page: saved, back goes on
	elif sheet_open:
		_keep_playing()
	elif not stop_requested:
		_ask_end()


func _ask_end() -> void:
	sheet_open = true
	if back_sheet == null:
		_build_back_sheet()
	sheet_text.text = "This part won't count. You can do it again later." if current_mode == "assessment" else "Your finished answers are saved."
	if review_phase != "":
		sheet_text.text = "Today's pairs won't count. You can do them again later."
	move_child(back_sheet, get_child_count() - 1)
	back_sheet.visible = true
	if current:
		current.hold()


func _keep_playing() -> void:
	sheet_open = false
	back_sheet.visible = false
	if current:
		current.release()


func _end_from_sheet() -> void:
	sheet_open = false
	back_sheet.visible = false
	_on_end()


func _build_back_sheet() -> void:
	back_sheet = Control.new()
	back_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	back_sheet.mouse_filter = Control.MOUSE_FILTER_STOP   # nothing under the sheet can be tapped
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	back_sheet.add_child(dim)
	var sheet := PanelContainer.new()
	sheet.theme_type_variation = "Sheet"
	sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	back_sheet.add_child(sheet)
	var box := UI.vbox(12)
	sheet.add_child(box)
	var handle := ColorRect.new()
	handle.color = UIStyle.BORDER
	handle.custom_minimum_size = Vector2(UIStyle.px(40), UIStyle.px(4))
	handle.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(handle)
	box.add_child(UI.label("End session?", "Heading", false, HORIZONTAL_ALIGNMENT_CENTER))
	sheet_text = UI.label("", "Muted", true, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(sheet_text)
	box.add_child(UI.primary("Keep playing", _keep_playing))
	var end := UI.button("End session", "GhostButton", 52, _end_from_sheet)
	end.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(end)
	add_child(back_sheet)
	back_sheet.visible = false


func _process(dt: float) -> void:
	if (recall_phase == "words" or recall_phase == "pick") and not sheet_open:
		recall_ms += dt * 1000.0
	if (review_phase == "asks" or review_phase == "teach") and not sheet_open:
		review_ms += dt * 1000.0
	# the game's own clock (18 Dec); the sheet pauses it, Word Recall, Pair Review and assessment parts are outside it
	if game_seconds <= 0.0 or current == null or time_up or not clock_started or stop_requested or sheet_open or recall_phase != "" or review_phase != "":
		return
	time_left_s = maxf(0.0, time_left_s - dt * clock_rate)
	if time_left_s <= 0.0:
		time_up = true
		current.time_up()   # the item on screen is dropped unless its answer is stored; the end page comes
	elif current.spec != null and current.spec.id in TaskSpec.MINUTE_GAMES:
		current_pres.advance_clock(dt * clock_rate)
	_hud()


func _run_session() -> void:
	var cfg: Dictionary = Profile.pending_session
	if cfg.is_empty():
		cfg = {"duration_s": 300, "alertness": 2, "mood": 2}
	var specs: Array = Tasks.all()
	session_mode = str(cfg.get("mode", "training"))
	var plan: Array = []
	back_to = _back_page(session_mode)
	if session_mode == "training":
		plan = SessionPlanner.plan(int(cfg["duration_s"]), specs, Profile.planner_state())   # each slot has its "seconds"
		timed = true
	slot_count = plan.size()
	var unlocked_before := Profile.unlocked_game_ids()
	session_id = Store.uuid()
	started_at = Store.now()

	# v2 item 2 (17 Dec): Word Recall's words open a Start session, before an assessment part too.
	var recall: WordRecall = null
	if session_mode == "training" and not plan.is_empty():
		recall = await _recall_words()

	# v2 item 3 (18 Dec): in Auto, Pair Review next, on days it has pairs due (or its first day)
	if session_mode == "training" and not plan.is_empty() and not stop_requested and Profile.games_mode() == "auto" and PairReview.in_session():
		await _run_review(true)

	# Assessment parts (13 Dec): the task picked on Assessments, or the one waiting
	# part that opens a training session. Parts sit outside the session clock.
	var part_task := ""
	if session_mode == "assessment":
		part_task = str(cfg.get("task_id", ""))
	elif session_mode == "training":
		part_task = Profile.next_auto_part()
	if part_task != "":
		await _run_parts(part_task)

	if session_mode == "free_play" and Tasks.is_daily(str(cfg.get("task_id", ""))):
		# v2 item 3: Pair Review from Games or its page, once a day
		if not Profile.is_unlocked(PairReview.ID) or not PairReview.playable():
			UI.go_to(back_to)
			return
		plan = [{"task_id": PairReview.ID, "slot": PairReview.SLOT}]
		free_name = Tasks.get_spec(PairReview.ID).display_name
		await _run_review(false)
	elif session_mode == "free_play":
		var fspec := Tasks.get_spec(str(cfg.get("task_id", "")))
		if fspec == null or Tasks.is_session_only(fspec.id) or not Profile.is_unlocked(fspec.id):
			UI.go_to("res://ui/games.tscn")   # only open games can be played
			return
		var pid := SessionPlanner._presentation_for(fspec, Profile.planner_state())
		plan = [{"task_id": fspec.id, "slot": "free_play", "ease_steps": FREE_PLAY_EASE, "presentation_id": pid}]
		free_name = fspec.display_name
		var fstart := Profile.start_point(fspec, FREE_PLAY_EASE)
		_keep_run(await _run_one(fspec, "training", "free_play", 0,
			fstart["state"], pid, {}, false, true, fstart["memory"]))

	if session_mode == "training":
		for i in plan.size():
			var slot: Dictionary = plan[i]
			if stop_requested:
				break
			slot_index = i + 1
			var spec: TaskSpec = Tasks.get_spec(str(slot["task_id"]))
			var start := Profile.start_point(spec, int(slot["ease_steps"]))
			var seconds := maxf(1.0, float(slot["seconds"])) if slot.has("seconds") else 0.0   # 18 Dec: every game plays to its own clock
			_keep_run(await _run_one(spec, "training", str(slot["slot"]), int(slot["rounds"]),
				start["state"], str(slot.get("presentation_id", "")), {}, i < plan.size() - 1, false, start["memory"], seconds))

	# v2 item 2: the words back after the last game, before the scores (not after an early end)
	if recall != null and not stop_requested and answered > 0:
		await _recall_pick(recall)

	if answered == 0:
		# Round 8 (15 Dec): left before the first answer: straight back to where it was
		# started, and nothing counts (no end screen, streak, session or Reports card).
		Profile.last_session_summary = {}
		UI.go_to(back_to)
		return
	Profile.refresh_streak()
	if session_mode == "assessment":
		var awards := Achievements.evaluate(Profile, Tasks)
		Profile.save_state()
		Profile.last_session_summary = {"mode": "assessment", "pending_awards": awards, "runs": part_summaries, "assessment_parts": part_notes}
		UI.go_to("res://ui/assess.tscn")
		return
	var prior_level := Profile.level()
	Profile.add_points(points)
	var new_unlocks: Array = Profile.unlocked_game_ids().filter(func(id): return not unlocked_before.has(id))
	var new_achievements := Achievements.evaluate(Profile, Tasks)
	Profile.save_state()
	var summary := {
		"session_id": session_id, "mode": session_mode, "duration_planned_s": int(cfg.get("duration_s", 0)),
		"started_at": started_at, "ended_at": Store.now(),
		"runs": run_summaries.size(), "trials": trials_total,
		"accuracy": float(correct_total) / trials_total if trials_total > 0 else 0.0,
		"points": points, "stopped_early": stop_requested, "prior_level": prior_level,
		"runs_planned": plan.size(), "active_s": snappedf(active_s, 0.1),
		"new_unlocks": new_unlocks, "new_achievements": new_achievements,
		"run_summaries": run_summaries, "assessment_parts": part_notes,
	}
	if not recall_summary.is_empty():
		summary["recall"] = recall_summary   # v2 item 2: Word Recall, apart from the games ("runs")
	if int(review_summary.get("answered", 0)) > 0:
		summary["review"] = review_summary   # v2 item 3: Pair Review, apart from the games; a day that only taught isn't listed
	var row := {
		"id": session_id, "player_id": Profile.player.get("id", ""), "started_at": started_at,
		"ended_at": summary["ended_at"], "planned_duration_s": int(cfg.get("duration_s", 0)), "kind": session_mode,
		"plan": plan, "summary": summary, "aborted": stop_requested, "active_s": snappedf(active_s, 0.1),
	}
	if session_mode == "training":   # free play has no check-in
		row["alertness"] = int(cfg["alertness"])
		row["mood"] = int(cfg["mood"])
	Store.append("sessions", row)
	Profile.last_session_summary = summary
	UI.go_to("res://ui/summary.tscn")


func _keep_run(summary: Dictionary) -> void:
	## A game left before its first answer is not one of the games played (round 8), nor
	## one whose own time ran out first (18 Dec).
	if not ((summary.get("aborted", false) or summary.get("out_of_time", false)) and int(summary.get("answered", 0)) == 0):
		run_summaries.append(summary)


static func _back_page(mode: String) -> String:
	## The page this session was started from (round 8): Home for a training session,
	## Games or a skill page for a replay, Assessments for an assessment.
	var pages: Array = {"free_play": ["res://ui/games.tscn", "res://ui/skill.tscn"],
		"assessment": ["res://ui/assess.tscn"]}.get(mode, ["res://ui/main.tscn"])
	return UI.came_from if pages.has(UI.came_from) else str(pages[0])


func _run_parts(task_id: String) -> void:
	## Runs parts of one series until it completes, the player picks Later, or the
	## session ends (13 Dec: "Next part now" or "Later" after each part).
	var spec := Tasks.get_spec(task_id)
	if spec == null or Tasks.is_session_only(task_id) or not Profile.is_unlocked(task_id):
		return
	while not stop_requested:
		var series := Profile.series(task_id)
		if series.is_empty():
			series = Profile.start_series(task_id)
		var s := await _run_one(spec, "assessment", "assessment", 0, {}, "", series, false)
		part_summaries.append(s)
		if s.get("aborted", false):
			break
		part_notes = part_notes.filter(func(n): return n["task_id"] != task_id)
		part_notes.append({"task_id": task_id, "kind": str(s.get("series_kind", "baseline")),
			"parts_done": int(s.get("series_parts_done", 0)), "complete": bool(s.get("series_complete", false)),
			"assessment_id": str(s.get("assessment", {}).get("id", ""))})   # the summary says the result (mockup 6)
		if s.get("series_complete", false) or not s.get("next_part_now", false):
			break


func _recall_words() -> WordRecall:
	## Word Recall's words before the first game (v2 item 2): as long as the player wants,
	## outside the clock. Null when the game is missing or the session ended here.
	var w := WordRecall.begin()
	if w == null:
		return null
	var panel := _open_recall("words")
	var m0 := recall_ms
	var v: Variant = await panel.show_words(w.targets, WordRecall.per_word(w.spec))
	w.study_ms = int(recall_ms - m0)
	await _close_recall(panel)
	return w if v != null and not stop_requested else null


func _recall_pick(w: WordRecall) -> void:
	## Word Recall's pick after the last game, saved at Done, then its result (v2 item 2).
	## Its answers count in the session's answers and points like a game's.
	var panel := _open_recall("pick")
	var m0 := recall_ms
	var picks: Variant = await panel.show_pick(w.targets, w.choices)
	w.pick_ms = int(recall_ms - m0)
	if picks == null or stop_requested:
		await _close_recall(panel)
		return
	var rows := w.rows_for(picks, panel.pick_ms_of)
	recall_summary = w.save(session_id, rows)
	active_s += float(recall_summary["active_s"])
	current_mode = "training"
	for i in rows.size():
		_on_trial_scored(w.run_id, i, rows[i])
	recall_phase = "result"
	_hud()
	await panel.show_result(int(recall_summary["next_words"]))
	await _close_recall(panel)


func _run_review(in_start: bool) -> void:
	## Pair Review (v2 item 3, 18 Dec): its rules page (the first time, its How to play cards
	## first), today's pairs, the new pairs; then the play is saved and its end page shows.
	## Outside the games' clocks. Ending before the end page saves nothing of it: it can be
	## played again today. Its answers count in the session's answers and points like a game's.
	var p := PairReview.begin()
	if p == null:
		return
	review_phase = "rules"
	var panel := PairReviewPanel.new()
	host.add_child(panel)
	review_panel = panel
	panel.hud_changed.connect(_hud)
	if sheet_open:
		move_child(back_sheet, get_child_count() - 1)   # an open sheet stays on top
	_hud()
	var m0 := review_ms
	var go: Variant = await panel.show_rules(p)
	var answers: Variant = []
	if go != null and not stop_requested and not p.due.is_empty():
		review_phase = "asks"
		answers = await panel.show_asks(p)
	if go != null and answers != null and not stop_requested and not p.teach.is_empty():
		review_phase = "teach"
		go = await panel.show_teach(p)
	if go == null or answers == null or stop_requested:
		await _close_review(panel)
		return
	p.active_ms = int(review_ms - m0)
	var rows := p.rows_for(answers)
	review_summary = p.save(session_id, rows)
	active_s += float(review_summary["active_s"])
	current_mode = "training"
	var before := points
	for i in rows.size():
		_on_trial_scored(p.run_id, i, rows[i])
	review_phase = "end"
	_hud()
	var next := "Next game" if in_start else ("See summary" if answered > 0 else "Done")
	await panel.show_end(p, review_summary, points - before, next)
	await _close_review(panel)


func _close_review(panel: PairReviewPanel) -> void:
	review_panel = null
	review_phase = ""
	panel.queue_free()
	_hud()
	await get_tree().process_frame


func _open_recall(phase: String) -> WordRecallPanel:
	recall_phase = phase
	var panel := WordRecallPanel.new()
	host.add_child(panel)
	recall_panel = panel
	if sheet_open:
		move_child(back_sheet, get_child_count() - 1)   # an open sheet stays on top
	_hud()
	return panel


func _close_recall(panel: WordRecallPanel) -> void:
	recall_panel = null
	recall_phase = ""
	panel.queue_free()
	_hud()
	await get_tree().process_frame


func _run_one(spec: TaskSpec, mode: String, slot_name: String, rounds: int, start_d: Dictionary, presentation_id: String, series: Dictionary, has_next: bool, open_ended: bool = false, start_memory: Dictionary = {}, seconds: float = 0.0) -> Dictionary:
	var pres_def: Dictionary = spec.default_presentation()
	if presentation_id != "":
		for pd in spec.data["presentations"]:
			if str(pd["id"]) == presentation_id:
				pres_def = pd
	var pres: Node = load(str(pres_def["scene"])).instantiate()
	host.add_child(pres)
	var runner := TaskRunner.new()
	runner.spec = spec
	runner.presentation = pres
	runner.presentation_id = str(pres_def["id"])
	runner.mode = mode
	runner.slot = slot_name
	runner.session_id = session_id
	runner.rounds_override = rounds
	runner.pause_between_rounds = mode == "training"
	runner.open_ended = open_ended
	runner.assessment_series = series
	runner.time_limit_s = seconds if mode == "training" else 0.0   # 18 Dec: the game's own clock
	if spec.id in TaskSpec.MINUTE_GAMES:
		runner.time_limit_s = 60.0
		runner.open_ended = false
		runner.pause_between_rounds = false
	game_seconds = runner.time_limit_s
	time_left_s = game_seconds   # the full time shows on the rules page; it counts from the first question
	time_up = false
	clock_started = false
	part_title = "Assessment"
	if mode == "assessment" and not series.is_empty():
		part_title = "Assessment · part %d of %d" % [int(series.get("parts_done", 0)) + 1, Profile.PARTS]
	if mode == "training":
		runner.start_difficulty = start_d
		runner.start_memory = start_memory   # round 9 (16 Dec): the steps earlier plays made harder
		if spec.id in TaskSpec.MINUTE_GAMES:
			pres.context["session_clock"] = true
			runner.stimulus_shown.connect(func(_r, _i, _onset): clock_started = true)
		else:
			runner.trial_started.connect(func(_r, _i, _d, _s): clock_started = true)
	var trn := spec.training()
	round_count = rounds if rounds > 0 else int(trn.get("rounds", 1))
	if game_seconds > 0.0:
		round_count = 0   # rounds go on until the time is up: "Round 2", not "Round 2 of 3"
	round_trials = int(trn.get("trials_per_round", 0))
	round_index = -1
	round_outcomes = []
	practice_n = 0
	practice_total = 0
	catch_dots = TaskRunner.catch_game(spec)
	points_run = 0
	points_round = 0
	assess_done = 0
	current_mode = mode
	diff_now = -1.0   # the bar shows this game's difficulty once the runner gives it
	if pres.get("context") is Dictionary:
		pres.context["next_label"] = "Next game" if has_next else "See summary"
		pres.context["points_round"] = 0
		pres.context["points_run"] = 0
	runner.trial_scored.connect(_on_trial_scored)
	runner.round_started.connect(_on_round_started)
	runner.practice_turn.connect(_on_practice_turn)
	runner.difficulty_now.connect(_on_difficulty_now)
	add_child(runner)
	current = runner
	current_pres = pres
	if sheet_open:
		runner.hold()   # a new task under an open sheet waits too
	_hud()
	var summary: Dictionary = await runner.run()
	active_s += float(summary.get("active_s", 0.0))
	current = null
	current_pres = null
	runner.queue_free()
	pres.queue_free()
	await get_tree().process_frame
	return summary


func _on_practice_turn(_run_id: String, n: int, total: int) -> void:
	practice_n = n
	practice_total = total
	_hud()


func _on_round_started(_run_id: String, ri: int, _d: Dictionary) -> void:
	round_index = ri
	round_outcomes = []
	practice_n = 0
	points_round = 0
	if current_pres and current_pres.get("context") is Dictionary:
		current_pres.context["points_round"] = 0
	_hud()


func _on_trial_scored(_run_id: String, _index: int, m: Dictionary) -> void:
	answered += 1
	Profile.touch_streak()   # Every mode counts once per local day, including across midnight.
	if answered == 1 and session_mode == "training":
		Profile.bump_session()
	if m.get("practice", false):
		return
	if m.get("mode", "training") == "assessment":
		assess_done += 1
		_hud()
		return
	var outcome := TaskRunner.outcome_of(m)
	if outcome == "none":
		return   # round 8 (mockup 10): nothing to tap and left alone: no dot, no points, the streak stays
	trials_total += 1
	if m["correct"]:
		correct_total += 1
		streak += 1
	else:
		streak = 0
	var mult := minf(1.0 + 0.1 * (streak - 1), 2.0) if streak > 0 else 1.0
	var credit := float(m["credit"])
	if m.has("targets"):   # round 8: points only from what you caught
		credit = float(m["caught"]) / float(m["targets"]) if int(m["targets"]) > 0 else 0.0
	var p := int(round(10.0 * (1.0 + float(m["difficulty_index"])) * credit * mult))
	points += p
	points_run += p
	points_round += p
	if current_pres and current_pres.get("context") is Dictionary:
		current_pres.context["points_round"] = points_round
		current_pres.context["points_run"] = points_run
	round_outcomes.append(outcome)
	_hud()


static func segment_width(n: int, screen_w: float) -> float:
	## One piece of the game bar (18 Dec): 28 wide, thinner when n pieces would not fit
	## between the X and the clock (with 7 or more games the bar was wider than the
	## screen and the whole page was drawn too wide). Never thinner than 4.
	var room := screen_w - 2.0 * (UIStyle.px(HUD_MARGIN) + UIStyle.px(HUD_SIDE) + UIStyle.px(HUD_GAP))
	var gap := float(UIStyle.px(4))   # the bar's own gap (UI.hbox(4))
	var w := floorf((room - gap * maxf(0.0, n - 1)) / maxf(1.0, n))
	return clampf(w, float(UIStyle.px(SEGMENT_MIN_W)), float(UIStyle.px(SEGMENT_W)))


func _hud() -> void:
	if review_phase != "" and review_panel:   # v2 item 3: Pair Review shows only the X and where it is
		title_label.text = review_panel.hud_text
		task_strip.visible = false
		diff_row.visible = false
		progress.visible = false
		dots.visible = false
		time_pill.visible = false
		return
	if recall_phase != "":   # v2 item 2: Word Recall shows only the X and where it is
		title_label.text = "Before your games" if recall_phase == "words" else "After your games"
		task_strip.visible = false
		diff_row.visible = false
		progress.visible = false
		dots.visible = false
		time_pill.visible = false
		return
	task_strip.visible = current_mode != "assessment" and session_mode != "free_play"   # a part or a replay is not one of the session's games
	diff_row.visible = current_mode != "assessment" and diff_now >= 0.0   # an assessment's difficulty never changes
	if current_mode == "assessment":
		title_label.text = part_title
		var total := 0
		if current_pres and current_pres.get("context") is Dictionary:
			total = int(current_pres.context.get("trials", 0))
		progress.visible = total > 0
		progress.set_value(float(assess_done) / float(total) if total > 0 else 0.0)
		dots.visible = false
	else:
		progress.visible = false
		dots.visible = true
		var t := ""
		if session_mode == "free_play":
			t = free_name
			if round_index >= 0:
				t += " · Round %d" % (round_index + 1)
		else:
			t = "Game %d of %d" % [slot_index, slot_count]
			if round_index >= 0 and round_count > 1:   # "Round 1 of 1" is left out (mockup 7)
				t += " · Round %d of %d" % [round_index + 1, round_count]
			elif round_index >= 1 and round_count == 0:   # 18 Dec: a game on its own clock, from its second round on
				t += " · Round %d" % (round_index + 1)
		if round_index < 0 and practice_n > 0:   # round 8 (mockups 6 and 7), where the round goes
			t += " · Practice %d of %d" % [practice_n, practice_total]
		title_label.text = t
		var cols: Array = []
		if round_index >= 0 and catch_dots:
			for o in round_outcomes:
				cols.append(UIStyle.ACCENT if o == "correct" else (UIStyle.PROGRESS if o == "slow" else UIStyle.ERROR))
		elif round_index >= 0:
			for i in round_trials:
				if i < round_outcomes.size():
					var o: String = round_outcomes[i]
					cols.append(UIStyle.ACCENT if o == "correct" else (UIStyle.PROGRESS if o == "slow" else UIStyle.ERROR))
				elif i == round_outcomes.size():
					cols.append(UIStyle.TEXT)
				else:
					cols.append(UIStyle.BORDER)
		dots.set_colors(cols)
	if task_strip.get_child_count() != slot_count:
		for c in task_strip.get_children():
			task_strip.remove_child(c)
			c.queue_free()
		var w := segment_width(slot_count, get_viewport_rect().size.x)
		for i in slot_count:
			var seg := ColorRect.new()
			seg.custom_minimum_size = Vector2(w, UIStyle.px(4))
			task_strip.add_child(seg)
	for i in task_strip.get_child_count():
		(task_strip.get_child(i) as ColorRect).color = UIStyle.ACCENT if i < slot_index else UIStyle.BORDER
	var minute_game := current != null and current.spec != null and current.spec.id in TaskSpec.MINUTE_GAMES
	if minute_game:
		dots.hide()
		diff_row.hide()
		if session_mode == "free_play":
			title_label.text = free_name
	time_pill.visible = (timed or minute_game) and game_seconds > 0.0 and current_mode == "training" and recall_phase == ""   # 18 Dec: the game's own time
	if time_pill.visible:
		time_label.text = ("Game " if minute_game else "") + UI.clock_text(time_left_s)
		var c := UIStyle.PROGRESS if time_up else UIStyle.TEXT
		time_label.add_theme_color_override("font_color", c)
