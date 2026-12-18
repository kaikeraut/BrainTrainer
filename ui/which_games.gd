extends Control
## Which games? (round 10, 16 Dec, user decision): the step after Start session on
## Home, which keeps the session length and the check-in. It opens on the last choice.
## Auto: the games the app picked for this session, each with its picture, its place
## (warm-up, main game, cool-down) and its name; the same plan the session plays
## (SessionPlanner has no chance in it). Choose games: the picked games' pictures,
## names and minutes with a Change button (round 8's mockup 4, moved here from Home).
## Tapping Choose games opens the Choose games page, whose Done starts the session.
## When the picked games need a longer session an orange line says so and Start
## waits. The line about an assessment part that opens the session is here too.
## Back goes Home with the check-in answers kept.
## v2 item 3 (18 Dec): on days Pair Review plays, Auto's list opens with it: "Extra · once a
## day", as its time is on top of the session's minutes.

const LENGTHS := [5, 10, 20]
const TASKS_FOR_LONG := 5   # as on Home: 20 min opens with 5 games
const SLOTS := {"warm_up": "Warm-up", "core": "Main game", "challenge": "Main game", "cool_down": "Cool-down"}

var duration_s := 300
var long_ok := false
var auto_list: VBoxContainer
var picks_box: VBoxContainer
var picks_tiles: HFlowContainer
var picks_label: Label
var warn_label: Label
var part_label: Label
var start_button: Button


func _ready() -> void:
	if not Profile.pending_session.has("duration_s"):   # opened on its own: the last length, the usual answers
		Profile.pending_session = {"duration_s": int(Profile.player.get("last_length_min", 5)) * 60, "alertness": 2, "mood": 2}
	duration_s = int(Profile.pending_session["duration_s"])
	long_ok = SessionPlanner.unlocked(Tasks.all(), Profile.level()).size() >= TASKS_FOR_LONG
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("Which games?", null, go_back))
	col.add_child(UI.label("For your %d min session." % (duration_s / 60), "Muted", true))
	col.add_child(UI.segmented(["Auto", "Choose games"], 1 if Profile.games_mode() == "choose" else 0, _on_mode))
	var card := UI.card(col, "Card", 12)
	part_label = UI.label("", "Small", true)
	part_label.add_theme_color_override("font_color", UIStyle.ACCENT)
	card.add_child(part_label)
	auto_list = UI.vbox(12)
	card.add_child(auto_list)
	picks_box = UI.vbox(10)
	var row := UI.hbox(8)
	picks_tiles = HFlowContainer.new()
	picks_tiles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picks_tiles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	picks_tiles.add_theme_constant_override("h_separation", UIStyle.px(8))
	picks_tiles.add_theme_constant_override("v_separation", UIStyle.px(8))
	picks_tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picks_tiles)
	var change := UI.button("Change", "GhostButton", 40, _open_choose)
	change.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(change)
	picks_box.add_child(row)
	picks_label = UI.label("", "Muted", true)
	picks_box.add_child(picks_label)
	warn_label = UI.label("", "Muted", true)
	warn_label.add_theme_color_override("font_color", UIStyle.PROGRESS)
	picks_box.add_child(warn_label)
	card.add_child(picks_box)
	col.add_child(UI.spacer(2))
	start_button = UI.primary("Start", _start, "play")
	# when the picked games don't fit it waits dimmed, not darkened (mockup 4)
	start_button.add_theme_stylebox_override("disabled", UIStyle.box(UIStyle.ACCENT, 16, UIStyle.ACCENT, 2, 16, 10))
	col.add_child(start_button)
	_refresh()


func _refresh() -> void:
	var choose := Profile.games_mode() == "choose"
	var fits := _show_picks() if choose else true
	if not choose:
		_show_auto()
	auto_list.visible = not choose
	picks_box.visible = choose
	picks_label.visible = choose and fits
	warn_label.visible = choose and not fits
	start_button.disabled = not fits
	start_button.modulate.a = 1.0 if fits else 0.4
	var tid := Profile.next_auto_part()
	part_label.visible = tid != ""
	if tid != "":
		var s := Profile.series(tid)
		# "First: Spatial Span assessment, part 1 of 3 (about 1 min). It sets your
		# starting point." (mockup 6; the last sentence only for the first assessment)
		part_label.text = "First: %s assessment, part %d of %d (about 1 min)." % [Tasks.get_spec(tid).display_name, int(s.get("parts_done", 0)) + 1, Profile.PARTS]
		if str(s.get("kind", "baseline")) != "checkup":
			part_label.text += " It sets your starting point."


func _show_auto() -> void:
	## The games Auto picked, in the order they come: picture, place, name.
	for c in auto_list.get_children():
		auto_list.remove_child(c)
		c.queue_free()
	var lines: Array = []   # [game, place]
	if PairReview.in_session():
		lines.append([PairReview.ID, "Extra · once a day"])
	for s in SessionPlanner.plan(duration_s, Tasks.all(), Profile.planner_state()):
		lines.append([str(s["task_id"]), str(SLOTS.get(str(s["slot"]), "Game"))])
	for e in lines:
		var id := str(e[0])
		var line := UI.hbox(12)
		line.add_child(GameTile.make(id, 40))
		var tv := UI.vbox(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tv.add_child(UI.label(str(e[1]), "Small"))
		tv.add_child(UI.label(Tasks.get_spec(id).display_name, "Body", true))
		line.add_child(tv)
		auto_list.add_child(line)


func _show_picks() -> bool:
	## The picked games' pictures, then their names and the minutes one round of each
	## takes, or in orange how long they need when that is more than the session. False
	## when they don't fit: Start waits, no game is dropped.
	var picks := Profile.game_picks()
	var specs: Array = SkillView.unlock_order(Tasks.all()).filter(func(s): return picks.has(s.id))
	var ids: Array = specs.map(func(s): return s.id)
	var used := SessionPlanner.picks_minutes(specs, Profile.paces())
	var m := duration_s / 60
	for c in picks_tiles.get_children():
		picks_tiles.remove_child(c)
		c.queue_free()
	for id in ids:
		var t := GameTile.make(id, 36)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picks_tiles.add_child(t)
	if used <= m:
		picks_label.text = "%s: about %d of %d min." % [SkillView.join_and(specs.map(func(s): return s.display_name)), used, m]
		if used < m:
			picks_label.text += " More rounds fill the rest."
		return true
	var longer := 0
	for l in LENGTHS:
		if l >= used and (l < 20 or long_ok):
			longer = l
			break
	warn_label.text = ("Your game needs about %d min." % used) if ids.size() == 1 else ("Your %d games need about %d min." % [ids.size(), used])
	warn_label.text += (" Go back and pick %d min, or change your games." % longer) if longer > 0 else " Change your games."
	return false


func _on_mode(i: int) -> void:
	if i == 0:
		Profile.set_games_mode("auto")   # the picks are kept for next time
		_refresh()
	else:
		_open_choose()


func _open_choose() -> void:
	UI.go_to("res://ui/choose_games.tscn")


func _start() -> void:
	if start_button.disabled:
		return   # the picked games need a longer session
	UI.go_to("res://ui/session.tscn")


func go_back() -> void:
	## Home, with the check-in answers kept (Home keeps the length itself).
	var cfg: Dictionary = Profile.pending_session
	BackNav.home_checkin = {"alertness": int(cfg.get("alertness", 2)), "mood": int(cfg.get("mood", 2))}
	UI.go_to("res://ui/main.tscn")
