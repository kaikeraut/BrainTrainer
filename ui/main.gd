extends Control
## Home (frame 03): greeting, streak, session length with what fits, the two
## check-in questions, Start, and at most one banner. Bottom tab bar.
## 13 Dec: 20 min stays locked until TASKS_FOR_LONG tasks are open (the planner
## needs that many to fill it), and the plan says when a session starts with an
## assessment part. A Games row opens the list for replaying one game (13 Dec).

const LENGTHS := [5, 10, 20]
const TASKS_FOR_LONG := 5

var duration_s := 300
var alertness := 2
var mood := 2
var plan_label: Label
var part_label: Label
var long_ok := false


func _ready() -> void:
	long_ok = SessionPlanner.unlocked(Tasks.all(), Profile.level()).size() >= TASKS_FOR_LONG
	var last := int(Profile.player.get("last_length_min", 5))
	if not LENGTHS.has(last):
		last = 5
	if last == 20 and not long_ok:
		last = 10
	duration_s = last * 60
	var col := UI.screen(self, "home", 30)

	var top := UI.hbox(12)
	var g := UI.vbox(2)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_child(UI.label(_greeting(), "Title", true))
	g.add_child(UI.label("Ready to train?", "Muted"))
	top.add_child(g)
	top.add_child(_streak_pill())
	col.add_child(top)

	var c1 := UI.card(col)
	c1.add_child(UI.label("Session length", "Subheading"))
	c1.add_child(UI.segmented(["5 min", "10 min", "20 min"], LENGTHS.find(duration_s / 60), func(i): duration_s = LENGTHS[i] * 60; _refresh_plan(), 44, [] if long_ok else [2]))
	if not long_ok:
		var lk := UI.hbox(8)
		lk.add_child(UI.icon("lock", UIStyle.FAINT, 16))
		lk.add_child(UI.label("20 min unlocks once you have %d games." % TASKS_FOR_LONG, "Small", true))
		c1.add_child(lk)
	plan_label = UI.label("", "Muted", true)
	c1.add_child(plan_label)
	part_label = UI.label("", "Small", true)
	part_label.add_theme_color_override("font_color", UIStyle.ACCENT)
	c1.add_child(part_label)

	var c2 := UI.card(col)
	c2.add_child(UI.label("Quick check-in", "Subheading"))
	c2.add_child(UI.label("How alert are you?", "Muted"))
	c2.add_child(UI.segmented(["Tired", "OK", "Sharp"], alertness - 1, func(i): alertness = i + 1))
	c2.add_child(UI.label("Mood right now?", "Muted"))
	c2.add_child(UI.segmented(["Low", "Neutral", "Good"], mood - 1, func(i): mood = i + 1))

	col.add_child(UI.spacer(2))
	col.add_child(UI.primary("Start session", _start, "play"))
	var gc := UI.card(col, "Card", 0)
	gc.add_child(UI.nav_row("Games", "Play any unlocked game, one round at a time.", func(): UI.go_to("res://ui/games.tscn")))
	_banner(col)
	var p: Dictionary = Profile.progression
	col.add_child(UI.label("Level %d · %s XP" % [int(p.get("level", 1)), _thousands(int(p.get("xp", 0)))], "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	_refresh_plan()


func _greeting() -> String:
	var h := int(Time.get_datetime_dict_from_system()["hour"])
	var part := "Good morning" if h < 12 else ("Good afternoon" if h < 17 else "Good evening")
	var n := str(Profile.player.get("display_name", "")).strip_edges()
	return part + (", " + n if n != "" else "")


func _streak_pill() -> Control:
	var pill := PanelContainer.new()
	pill.theme_type_variation = "Pill"
	pill.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var row := UI.hbox(6)
	pill.add_child(row)
	var days := int(Profile.progression.get("streak_days", 0))
	row.add_child(UI.icon("flame", UIStyle.PROGRESS if days > 0 else UIStyle.FAINT, 18))
	row.add_child(UI.label("%d day streak" % days if days > 0 else "No streak yet", "Small"))
	return pill


func _refresh_plan() -> void:
	var plan: Array = SessionPlanner.plan(duration_s, Tasks.all(), Profile.planner_state())
	var counts := {}
	for s in plan:
		counts[str(s["slot"])] = int(counts.get(str(s["slot"]), 0)) + 1
	var parts: Array = []
	if counts.has("warm_up"):
		parts.append("a warm-up")
	var core := int(counts.get("core", 0)) + int(counts.get("challenge", 0))
	if core > 0:
		parts.append("%d main game%s" % [core, "s" if core != 1 else ""])
	if counts.has("cool_down"):
		parts.append("a cool-down")
	var text := ""
	for i in parts.size():
		text += parts[i] + (", " if i < parts.size() - 2 else (" and " if i == parts.size() - 2 else ""))
	plan_label.text = "Fits %s." % text if text != "" else ""
	var tid := Profile.next_auto_part()
	part_label.visible = tid != ""
	if tid != "":
		var s := Profile.series(tid)
		# "First: Spatial Span assessment, part 1 of 3 (about 1 min). It sets your
		# starting point." (mockup 6; the last sentence only for the first assessment)
		part_label.text = "First: %s assessment, part %d of %d (about 1 min)." % [Tasks.get_spec(tid).display_name, int(s.get("parts_done", 0)) + 1, Profile.PARTS]
		if str(s.get("kind", "baseline")) != "checkup":
			part_label.text += " It sets your starting point."


func _banner(col: VBoxContainer) -> void:
	var baseline := 0
	var due := 0
	for spec in SessionPlanner.unlocked(Tasks.all(), Profile.level()):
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


static func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out


func go_back() -> void:
	BackNav.quit_app()


func _start() -> void:
	Profile.player["last_length_min"] = duration_s / 60
	Profile.save_state()
	Profile.pending_session = {"duration_s": duration_s, "alertness": alertness, "mood": mood}
	UI.go_to("res://ui/session.tscn")
