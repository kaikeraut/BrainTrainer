extends Control
## Assessments (frame 10). Since 13 Dec an assessment is three parts of about a
## minute, done now or one per session; the first in a game sets its starting
## point. Games unlock by player level and locked ones say when. Wording from
## mockup 6 (14 Dec). Assessments only measure: no adaptation, no points.
## Round 8 (15 Dec, mockup 3): each game shows its picture on the left; the
## buttons stay 104 px wide ("Continue" needs it).

const DUE_BLUE := Color("#8AB4F8")
const RANK := {"in_progress": 0, "baseline": 1, "due": 2, "ok": 3, "locked": 4}


func _ready() -> void:
	var col := UI.screen(self, "", 30)
	var awards: Array = Profile.last_session_summary.get("pending_awards", [])
	Profile.last_session_summary.erase("pending_awards")
	Rewards.celebrate(self, awards)
	col.add_child(UI.header_row("Assessments", null, go_back))
	col.add_child(UI.label("Each assessment is %d short parts of about a minute. Your first one in each game sets your starting point. After that, an assessment comes every %d sessions or %d days, whichever comes first. Assessments only measure: the difficulty stays the same and there are no points." % [Profile.PARTS, Profile.REASSESS_SESSIONS, Profile.REASSESS_DAYS], "Muted", true))
	var items: Array = []
	var missing := 0
	var play_tracked := []
	for spec in Tasks.scored():
		if not spec.has_assessment():
			play_tracked.append(spec)
			continue
		var st := Profile.task_state(spec.id)
		if st == "baseline" or (st == "in_progress" and str(Profile.series(spec.id).get("kind", "")) == "baseline"):
			missing += 1
		items.append({"spec": spec, "state": st})
	items.sort_custom(func(a, b):
		var ra: int = RANK[a["state"]]
		var rb: int = RANK[b["state"]]
		if ra != rb:
			return ra < rb
		if a["state"] == "locked":
			return SessionPlanner.unlock_level(a["spec"]) < SessionPlanner.unlock_level(b["spec"])
		return a["spec"].display_name < b["spec"].display_name)
	if missing > 0:
		var t := "1 starting point to measure. Each session starts with the next part until it's done." if missing == 1 else "%d starting points to measure. Each session starts with the next part until they're done." % missing
		UI.banner(col, "target", t)
	var card := UI.card(col, "Card", 14)
	var first := true
	for it in items:
		if not first:
			card.add_child(UI.divider())
		first = false
		card.add_child(_row(it["spec"], it["state"]))

	if not play_tracked.is_empty():
		col.add_child(UI.label("Progress tracked through play", "Subheading", true))
		col.add_child(UI.label("These games have no separate assessment. Their scores and difficulty are recorded as you play. They are listed here so you can see how every game is measured.", "Muted", true))
		play_tracked.sort_custom(func(a, b): return SessionPlanner.unlock_level(a) < SessionPlanner.unlock_level(b) if SessionPlanner.unlock_level(a) != SessionPlanner.unlock_level(b) else a.display_name < b.display_name)
		var tracked := UI.card(col, "Card", 12)
		for i in play_tracked.size():
			if i > 0:
				tracked.add_child(UI.divider())
			tracked.add_child(_play_row(play_tracked[i]))


func _play_row(spec: TaskSpec) -> Control:
	var open := Profile.is_unlocked(spec.id)
	var detail := "No separate assessment · Progress recorded through play"
	var trailing: Control
	if not open:
		detail = "Unlocks at Level %d · Progress recorded through play" % SessionPlanner.unlock_level(spec)
		trailing = UI.icon("lock", UIStyle.FAINT, 20)
	elif Tasks.is_session_only(spec.id):
		detail = "No separate assessment · Played inside training sessions"
		trailing = UI.label("In session", "Small", true)
	elif Tasks.is_daily(spec.id) and not PairReview.playable():
		detail = "No separate assessment · " + PairReview.today_line()
		trailing = PairReviewPanel.done_mark()
	else:
		trailing = UI.button("Play", "PrimaryButton", 44, func():
			Profile.pending_session = {"mode": "free_play", "task_id": spec.id}
			UI.go_to("res://ui/session.tscn"))
		trailing.custom_minimum_size.x = UIStyle.px(104)
	var row := UI.list_row(spec.display_name, detail, trailing)
	row.name = "PlayTracked_" + spec.id
	var picture := GameTile.make(spec.id, 40, not open)
	row.add_child(picture)
	row.move_child(picture, 0)
	return row



func _row(spec: TaskSpec, st: String) -> Control:
	var text := ""
	var c := UIStyle.MUTED
	var btn := "Redo"
	var variation := "PrimaryButton"
	match st:
		"in_progress":
			var s := Profile.series(spec.id)
			var kind := "Assessment" if str(s.get("kind", "")) == "checkup" else "Starting point"
			text = "%s: part %d of %d next" % [kind, int(s.get("parts_done", 0)) + 1, Profile.PARTS]
			c = UIStyle.ACCENT
			btn = "Continue"
		"baseline":
			text = "No starting point yet · %d parts of about 1 min" % Profile.PARTS
			c = UIStyle.PROGRESS
			btn = "Start"
		"due":
			text = "Assessment due"
			var last := SkillView.last_result_text(spec, SkillView.own_rows(spec, Tasks.rows_in_band(Store.read_all("assessments"))))
			if last != "":
				text += " · last time " + last
			c = DUE_BLUE
			btn = "Start"
		"locked":
			text = "Unlocks at Level %d" % SessionPlanner.unlock_level(spec)
			c = UIStyle.FAINT
		_:
			var meta: Dictionary = Profile.assessment_meta.get(spec.id, {})
			var left := maxi(1, Profile.REASSESS_SESSIONS - (Profile.sessions_count - int(meta.get("sessions_count", 0))))
			var by := str(SkillView.due(spec.id, SkillView.bias()).get("text", ""))
			text = "Done · next %s, or after %d more session%s" % [by, left, "s" if left != 1 else ""] if by.begins_with("by ") else "Done · next after %d more session%s" % [left, "s" if left != 1 else ""]
			variation = "GhostButton"
	var trailing: Control
	if st == "locked":
		trailing = UI.icon("lock", UIStyle.FAINT, 20)
	else:
		var b := UI.button(btn, variation, 44, func():
			Profile.pending_session = {"mode": "assessment", "task_id": spec.id}
			UI.go_to("res://ui/session.tscn"))
		b.custom_minimum_size.x = UIStyle.px(104)
		trailing = b
	var row := UI.list_row(spec.display_name, "", trailing)
	row.name = "Assessment_" + spec.id
	var words := row.get_child(0) as VBoxContainer
	var sub := UI.label(text, "Small", true)
	sub.add_theme_color_override("font_color", c)
	words.add_child(sub)
	var tile := GameTile.make(spec.id, 40, st == "locked")
	row.add_child(tile)
	row.move_child(tile, 0)
	if st == "locked":
		# the tile fades itself, as one piece: a faded row would fade it twice
		words.modulate = Color(1, 1, 1, 0.55)
		trailing.modulate = Color(1, 1, 1, 0.55)
	return row


func go_back() -> void:
	## Back and the arrow return to where Assessments was opened from (13 Dec).
	UI.go_to(BackNav.assess_from)
