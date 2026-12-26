extends Control
## Home (frame 03): greeting, streak, session length, the two check-in questions,
## Start, and at most one banner. Bottom tab bar.
## 13 Dec: 20 min stays locked until TASKS_FOR_LONG tasks are open (the planner
## needs that many to fill it). A Games row opens the list for replaying one game.
## Round 10, 16 Dec (user decisions): a level bar under the greeting (it replaces the
## level line at the bottom), This week (one bar per day, Monday to Sunday: the
## average score of the games played that day), and "Which games?" moved off Home:
## Start session opens it as its own step (ui/which_games.gd), with the games, the
## line about an assessment part and the line when picked games need more time.
## 16 Dec (user decision, option A of two drawn): the Games card is teal, so it
## doesn't fade into the page and the other cards; they stay as they are.
## v2 item 1, 17 Dec (user decision, "Build it" on the drawing): today's tip, in a
## card with a teal edge below the level bar (DailyTip).

const LENGTHS := [5, 10, 20]
const TASKS_FOR_LONG := 5

var duration_s := 300
var alertness := 2
var mood := 2
var week_chart: UICharts.WeekBars
var long_ok := false


func _ready() -> void:
	long_ok = Profile.unlocked_tasks().size() >= TASKS_FOR_LONG
	var last := int(Profile.player.get("last_length_min", 5))
	if not LENGTHS.has(last):
		last = 5
	if last == 20 and not long_ok:
		last = 10
	duration_s = last * 60
	if not BackNav.home_checkin.is_empty():   # back from Which games?
		alertness = int(BackNav.home_checkin.get("alertness", 2))
		mood = int(BackNav.home_checkin.get("mood", 2))
		BackNav.home_checkin = {}
	var col := UI.screen(self, "home", 30)

	var top := UI.hbox(12)
	top.add_child(RewardAvatar.current(106).tappable(func(): UI.go_to("res://ui/profile.tscn")))
	var g := UI.vbox(4)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	g.add_child(UI.label(_greeting(), "Title", true))
	g.add_child(LevelDisplay.caption())
	g.add_child(UI.tap_area(_streak_pill(), func(): Rewards.open(self, 1), 40))
	top.add_child(g)
	col.add_child(top)
	col.add_child(LevelDisplay.progress())
	var rewards := UI.card(col)
	rewards.add_child(UI.label("Coming up", "Subheading"))
	var next := Levels.next_level(Profile.level())
	if next:
		var left := Levels.threshold(next) - int(Profile.progression.get("xp", 0))
		rewards.add_child(UI.nav_row(Levels.title(next), "%d XP remaining · Level %d" % [left, next], func(): Rewards.open(self)))
	var earned := Achievements.earned(Profile)
	for n in Achievements.DAYS:
		if not earned.has("streak_%d" % n):
			rewards.add_child(UI.nav_row(Achievements.MEDALS[Achievements.DAYS.find(n)], "%d consecutive days remaining" % maxi(0, n - int(Profile.progression.get("streak_days", 0))), func(): Rewards.open(self, 1)))
			break
	if Profile.is_unlocked("spaced_grid_recall") and SpacedGrids.due_count() > 0:
		UI.banner(col, "clock", "%d grid patterns are ready to review." % SpacedGrids.due_count(), "Review", func():
			Profile.pending_session = {"mode": "free_play", "task_id": "spaced_grid_recall"}
			UI.go_to("res://ui/session.tscn"))
	_tip(col)
	_week(col)

	var c1 := UI.card(col)
	c1.add_child(UI.label("Session length", "Subheading"))
	c1.add_child(UI.segmented(["5 min", "10 min", "20 min"], LENGTHS.find(duration_s / 60), func(i): duration_s = LENGTHS[i] * 60, 44, [] if long_ok else [2]))
	if not long_ok:
		var lk := UI.hbox(8)
		lk.add_child(UI.icon("lock", UIStyle.FAINT, 16))
		lk.add_child(UI.label("20 min unlocks once you have %d games." % TASKS_FOR_LONG, "Small", true))
		c1.add_child(lk)

	var c2 := UI.card(col)
	c2.add_child(UI.label("Quick check-in", "Subheading"))
	c2.add_child(UI.label("How alert are you?", "Muted"))
	c2.add_child(UI.segmented(["Tired", "OK", "Sharp"], alertness - 1, func(i): alertness = i + 1))
	c2.add_child(UI.label("Mood right now?", "Muted"))
	c2.add_child(UI.segmented(["Low", "Neutral", "Good"], mood - 1, func(i): mood = i + 1))

	col.add_child(UI.spacer(2))
	col.add_child(UI.primary("Start session", _start, "play"))
	var gc := UI.card(col, "CardTeal", 0)
	var games := UI.nav_row("Games", "Play any unlocked game, one round at a time.", func(): UI.go_to("res://ui/games.tscn"))
	for l in games.find_children("*", "Label", true, false):
		if (l as Label).theme_type_variation == "Muted":
			l.add_theme_color_override("font_color", UIStyle.ACCENT_SOFT)
	for i in games.find_children("*", "UIIcon", true, false):
		(i as UIIcon).set_color(UIStyle.ACCENT)
	gc.add_child(games)
	_banner(col)


func _greeting() -> String:
	var n := str(Profile.player.get("display_name", "")).strip_edges()
	return "Hi, " + n if n != "" else "Ready to train?"


func _streak_pill() -> Control:
	var pill := PanelContainer.new()
	pill.theme_type_variation = "Pill"
	pill.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := UI.hbox(6)
	pill.add_child(row)
	var last := str(Profile.progression.get("last_session_day", ""))
	if last != "" and last < Time.get_date_string_from_unix_time(Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system()) - 86400):
		Profile.refresh_streak()
	var days := int(Profile.progression.get("streak_days", 0))
	row.add_child(UI.icon("flame", UIStyle.PROGRESS if days > 0 else UIStyle.FAINT, 18))
	row.add_child(UI.label("%d day streak" % days if days > 0 else "No streak yet", "Small"))
	return pill


func _tip(col: VBoxContainer) -> void:
	## "Today's tip:" and the game's name, then the tip: one open game's a day.
	var tip := DailyTip.today(Profile.unlocked_tasks())
	if tip.is_empty():
		return
	var card := UI.card(col, "CardTip", 6)
	var head := UI.hbox(6)
	head.add_child(UI.icon("sparkle", UIStyle.ACCENT, 16))
	head.add_child(UI.label("Today's tip:", "Small"))
	var n := UI.label(str(tip["name"]), "Small")
	n.add_theme_color_override("font_color", UIStyle.TEXT)
	n.add_theme_font_override("font", UIStyle.bold_font())
	head.add_child(n)
	card.add_child(head)
	card.add_child(UI.label(str(tip["text"]), "Body", true))


func _week(col: VBoxContainer) -> void:
	## This week: one bar per day, each the average score of the games played that day
	## (ScoreHistory.week), today's score in the corner once today has one.
	var now := int(Time.get_unix_time_from_system())
	var since := Time.get_datetime_string_from_unix_time(now - 8 * SkillView.DAY, true)
	var runs := Store.read_all("task_runs").filter(func(r): return str(r.get("started_at", r.get("ended_at", ""))) >= since)
	var by_run := Reports.trials_by_run(Store.read_all("trials")) if ScoreHistory.needs_answers(runs, []) else {}
	var days := ScoreHistory.week(Tasks.scored(), runs, by_run, SkillView.bias(), now)   # v2 item 2: Word Recall counts too
	var card := UI.card(col, "Card", 6)
	var head := UI.hbox(6)
	var t := UI.label("This week", "Subheading")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	for e in days:
		if bool(e["today"]) and float(e["score"]) >= 0.0:
			var tl := UI.label("Today", "Small")
			tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(tl)
			var sl := UI.label(str(int(round(float(e["score"])))), "Subheading")
			sl.add_theme_color_override("font_color", UIStyle.ACCENT)
			head.add_child(sl)
	card.add_child(head)
	week_chart = UICharts.WeekBars.new()
	week_chart.days = days
	card.add_child(week_chart)
	card.add_child(UI.label("Each bar: the average score of the games you played that day.", "Small", true))


func _banner(col: VBoxContainer) -> void:
	var baseline := 0
	var due := 0
	for spec in Profile.unlocked_tasks():
		if not spec.has_assessment():
			continue   # v2 item 4: Listening has no assessment
		match Profile.assessment_status(spec.id):
			"baseline": baseline += 1
			"due": due += 1
	var go := func():
		BackNav.assess_from = "res://ui/main.tscn"
		UI.go_to("res://ui/assess.tscn")
	if baseline > 0:
		var t := "1 game doesn't have a starting point yet." if baseline == 1 else "%d games don't have a starting point yet." % baseline
		UI.banner(col, "target", t, "Start", go)
	elif due > 0:
		UI.banner(col, "clock", "1 assessment is due." if due == 1 else "%d assessments are due." % due, "Start", go)


func go_back() -> void:
	BackNav.quit_app()


func _start() -> void:
	## The length and the check-in answers go with the session; Which games? comes next.
	Profile.player["last_length_min"] = duration_s / 60
	Profile.save_state()
	Profile.pending_session = {"duration_s": duration_s, "alertness": alertness, "mood": mood}
	UI.go_to("res://ui/which_games.tscn")
