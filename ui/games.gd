extends Control
## Games (13 Dec): every game. An open game plays from here, a round at a time until
## Done (session mode "free_play"): difficulty carries on and XP counts as in
## training, but it is not a session, so check-ups do not move.
## Locked games say when they open. Reached from Home.
## Round 8 (15 Dec, mockup 2): in Profile's 7 groups, in Profile's order. Each game
## shows once, in the group of its first main skill (targets.primary[0]), with its
## picture; inside a group, games come in unlock order. A group stays even when all
## its games are locked. A locked game fades, picture and all. Play is 84 px wide,
## so a game's name still fits on one line next to its picture.
## v2 item 3 (18 Dec): Pair Review is here too, once a day: its line says where it stands
## today ("Long-term Memory · 6 pairs due"); played today, "Done for today · back tomorrow"
## and a grey "Done" in place of Play.

const FADE := Color(1, 1, 1, 0.55)


func _ready() -> void:
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("Games", null, go_back))
	col.add_child(UI.label("Play any unlocked game at your saved difficulty. You earn XP and keep your daily streak. Your training session count stays the same.", "Muted", true))
	var left := SkillView.unlock_order(Tasks.games())
	for g in Tasks.skill_groups():
		var skills: Array = g["skills"]
		var games := left.filter(func(s): return skills.has(SkillView.first_skill(s)))
		if games.is_empty():
			continue
		for s in games:
			left.erase(s)
		col.add_child(UI.label(str(g["name"]), "Eyebrow"))
		_card(col, games)
	if not left.is_empty():
		_card(col, left)   # a game whose first skill is in no group (none today)


func _card(col: VBoxContainer, games: Array) -> void:
	var card := UI.card(col, "Card", 14)
	for spec in games:
		if card.get_child_count() > 0:
			card.add_child(UI.divider())
		card.add_child(_row(spec))


func _row(spec: TaskSpec) -> Control:
	var open := Profile.is_unlocked(spec.id)
	var text := Tasks.skill_name(SkillView.first_skill(spec))
	var c := UIStyle.MUTED
	var trailing: Control
	if open and Tasks.is_daily(spec.id) and not PairReview.playable():
		text = PairReview.today_line()
		trailing = PairReviewPanel.done_mark()
	elif open:
		if spec.id == "route_planner":
			text += " · Untimed planning"
		if spec.id == "spaced_grid_recall":
			text += " · %d grids due" % SpacedGrids.due_count()
		if Tasks.is_daily(spec.id):
			text += " · " + PairReview.today_line()
		var id := spec.id
		var b := UI.button("Play", "PrimaryButton", 44, func():
			Profile.pending_session = {"mode": "free_play", "task_id": id}
			UI.go_to("res://ui/session.tscn"))
		b.custom_minimum_size.x = UIStyle.px(84)
		trailing = b
	else:
		text = "Unlocks at Level %d" % SessionPlanner.unlock_level(spec)
		c = UIStyle.FAINT
		trailing = UI.icon("lock", UIStyle.FAINT, 20)
	var row := UI.list_row(spec.display_name, "", trailing)
	var words := row.get_child(0) as VBoxContainer
	var sub := UI.label(text, "Small", true)
	sub.add_theme_color_override("font_color", c)
	words.add_child(sub)
	var tile := GameTile.make(spec.id, 40, not open)
	row.add_child(tile)
	row.move_child(tile, 0)
	if not open:
		# the tile fades itself, as one piece: a faded row would fade it twice
		words.modulate = FADE
		trailing.modulate = FADE
	return row


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")
