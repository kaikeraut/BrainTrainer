extends Control
## Games (13 Dec): every game in unlock order. An open game plays from here, a round
## at a time until Done (session mode "free_play"): difficulty carries on and XP
## counts as in training, but it is not a session, so check-ups and the streak do
## not move. Locked games say when they open. Reached from Home.


func _ready() -> void:
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("Games", null, go_back))
	col.add_child(UI.label("Play any unlocked game, one round at a time. Difficulty carries on from your sessions and you earn XP, but it doesn't count as a session.", "Muted", true))
	var specs: Array = Tasks.all()
	var order := {}
	for i in specs.size():
		order[specs[i].id] = i
	specs.sort_custom(func(a, b):
		var la := SessionPlanner.unlock_level(a)
		var lb := SessionPlanner.unlock_level(b)
		if la != lb:
			return la < lb
		return int(order[a.id]) < int(order[b.id]))
	var card := UI.card(col, "Card", 14)
	var first := true
	for spec in specs:
		if not first:
			card.add_child(UI.divider())
		first = false
		card.add_child(_row(spec))


func _row(spec: TaskSpec) -> Control:
	var open := Profile.is_unlocked(spec.id)
	var prim: Array = spec.data.get("targets", {}).get("primary", [])
	var text := Tasks.skill_name(str(prim[0])) if not prim.is_empty() else ""
	var c := UIStyle.MUTED
	var trailing: Control
	if open:
		var id := spec.id
		var b := UI.button("Play", "PrimaryButton", 44, func():
			Profile.pending_session = {"mode": "free_play", "task_id": id}
			UI.go_to("res://ui/session.tscn"))
		b.custom_minimum_size.x = UIStyle.px(104)
		trailing = b
	else:
		text = "Unlocks at Level %d" % SessionPlanner.unlock_level(spec)
		c = UIStyle.FAINT
		trailing = UI.icon("lock", UIStyle.FAINT, 20)
	var row := UI.list_row(spec.display_name, "", trailing)
	var sub := UI.label(text, "Small", true)
	sub.add_theme_color_override("font_color", c)
	(row.get_child(0) as VBoxContainer).add_child(sub)
	if not open:
		row.modulate = Color(1, 1, 1, 0.55)
	return row


func go_back() -> void:
	UI.go_to("res://ui/main.tscn")
