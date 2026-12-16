extends Control
## Choose games (round 8, 15 Dec, mockup 5): the games the next sessions play,
## opened from the "Which games?" switch or its Change button. Only open games,
## in Profile's groups, each with the minutes one round takes this person
## (SessionPlanner.round_minutes at their own pace once they have played it). A
## game that doesn't fit the time left turns grey and says why. The panel at the
## bottom shows the minutes used and Done, which waits for at least 1 game. Back
## keeps the games as they were; with none ever picked, Home goes back to Auto.
## Round 10 (16 Dec): opened from the Which games? step after Start session. Done
## keeps the games and starts the session; back goes to Which games?.

const LENGTHS := [5, 10, 20]
const NOFIT_ALPHA := 0.45

var minutes := 5             # the session length picked on Home
var picked: Array = []       # task ids, in the page's order
var rows: Dictionary = {}    # task_id -> {button, line, text, check, sub, mins, faded}
var pace: Dictionary = {}
var used_label: Label
var hint_label: Label
var used_bar: UIBar
var done_button: Button


static func groups() -> Array:
	## The open games in Profile's groups, [{name, ids}]: each game in the group of
	## its first main skill (targets.primary[0]), inside a group in unlock order as
	## on Profile. Groups with no open game are left out.
	var ordered := SkillView.unlock_order(Tasks.all())
	var out: Array = []
	for g in Tasks.skill_groups():
		var ids: Array = []
		for spec in ordered:
			if Profile.is_unlocked(spec.id) and (g["skills"] as Array).has(SkillView.first_skill(spec)):
				ids.append(spec.id)
		if not ids.is_empty():
			out.append({"name": str(g["name"]), "ids": ids})
	return out


static func page_order(ids: Array) -> Array:
	## The given open games in the order this page lists them (Home shows the picks so).
	var out: Array = []
	for g in groups():
		for id in g["ids"]:
			if ids.has(id):
				out.append(id)
	return out


func _ready() -> void:
	minutes = int(Profile.player.get("last_length_min", 5))   # Home keeps it before opening this page
	if not LENGTHS.has(minutes):
		minutes = 5
	pace = Profile.paces()
	picked = page_order(Profile.game_picks())
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("Choose games", null, go_back))
	col.add_child(UI.label("Pick the games for your %d min session. More rounds fill any time left over. The app sets the order, and the first game starts a little easier." % minutes, "Muted", true))
	for g in groups():
		col.add_child(UI.label(str(g["name"]), "Eyebrow"))
		var card := UI.card(col, "Card", 0)
		(card.get_parent() as PanelContainer).add_theme_stylebox_override("panel", UIStyle.box(UIStyle.SURFACE, 16, UIStyle.BORDER, 2, 16, 2))
		var ids: Array = g["ids"]
		for i in ids.size():
			if i > 0:
				card.add_child(UI.divider())
			card.add_child(_row(str(ids[i])))
	_bottom(col)
	_refresh()


func _row(id: String) -> Button:
	## [picture 40][name over "about N min"][28 px box, ticked when picked]
	var spec := Tasks.get_spec(id)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", UIStyle.px(13))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(13))
	var line := UI.hbox(12)
	m.add_child(line)
	line.add_child(GameTile.make(id, 40))
	var tv := UI.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.label(spec.display_name, "Subheading", true))
	var sub := UI.label("", "Small", true)
	tv.add_child(sub)
	line.add_child(tv)
	var ck := PanelContainer.new()
	ck.custom_minimum_size = Vector2(UIStyle.px(28), UIStyle.px(28))
	ck.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ck.add_child(UI.centered_icon("check", UIStyle.ON_ACCENT, 20))
	line.add_child(ck)
	var b := UI.tap_area(m, _toggle.bind(id), 66)
	b.name = "Row_" + id
	rows[id] = {"button": b, "line": line, "text": tv, "check": ck, "sub": sub, "faded": false,
		"mins": SessionPlanner.round_minutes(spec, float(pace.get(id, 0.0)))}
	return b


func _bottom(col: Control) -> void:
	## The panel under the scrolling list (mockup 5: #121927, a line on top).
	var outer: Node = col
	while outer != null and not (outer is ScrollContainer):
		outer = outer.get_parent()
	var panel := PanelContainer.new()
	panel.name = "Bottom"
	var sb := UIStyle.box(Color("#121927"), 0, UIStyle.BORDER, 0, 20, 12)
	sb.border_width_top = 2
	sb.border_color = UIStyle.BORDER
	sb.content_margin_bottom = UIStyle.px(20)
	panel.add_theme_stylebox_override("panel", sb)
	outer.get_parent().add_child(panel)
	var v := UI.vbox(10)
	panel.add_child(v)
	var mrow := UI.hbox(10)
	used_label = UI.label("", "Subheading")
	used_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	used_label.size_flags_vertical = Control.SIZE_SHRINK_END
	mrow.add_child(used_label)
	hint_label = UI.label("Pick at least 1 game", "Small")
	hint_label.size_flags_vertical = Control.SIZE_SHRINK_END
	mrow.add_child(hint_label)
	v.add_child(mrow)
	used_bar = UI.bar(0.0, UIStyle.ACCENT, 8)
	used_bar.track = UIStyle.SURFACE_HI
	v.add_child(used_bar)
	done_button = UI.primary("Done", _done)
	# dimmed, not darkened: the same button at 40 % (mockup 5)
	done_button.add_theme_stylebox_override("disabled", UIStyle.box(UIStyle.ACCENT, 16, UIStyle.ACCENT, 2, 16, 10))
	done_button.add_theme_color_override("font_disabled_color", UIStyle.ON_ACCENT)
	v.add_child(done_button)


func used_minutes() -> int:
	return SessionPlanner.picks_minutes(picked.map(func(id): return Tasks.get_spec(id)), pace)


func _toggle(id: String) -> void:
	if picked.has(id):
		picked.erase(id)
	elif int(rows[id]["mins"]) <= minutes - used_minutes():
		picked = page_order(picked + [id])
	else:
		return
	_refresh()


func _refresh() -> void:
	var used := used_minutes()
	var left := minutes - used
	for id in rows:
		var r: Dictionary = rows[id]
		var on := picked.has(id)
		var mins := int(r["mins"])
		var nofit := not on and mins > left
		var ck: PanelContainer = r["check"]
		ck.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.ACCENT if on else Color(0, 0, 0, 0), 8, UIStyle.ACCENT if on else UIStyle.BORDER, UIStyle.px(2)))
		ck.get_child(0).visible = on
		if not nofit:
			r["sub"].text = "about %d min" % mins
		elif left > 0:
			r["sub"].text = "about %d min, more than the %d min left" % [mins, left]
		else:
			r["sub"].text = "about %d min, no time left" % mins
		(r["button"] as Button).disabled = nofit
		(r["text"] as Control).modulate.a = NOFIT_ALPHA if nofit else 1.0
		ck.modulate.a = NOFIT_ALPHA if nofit else 1.0
		if nofit != bool(r["faded"]):
			_set_tile(id, nofit)
	used_label.text = "%d of %d min used" % [used, minutes]
	hint_label.visible = picked.is_empty()
	used_bar.set_value(float(used) / minutes)
	done_button.disabled = picked.is_empty()
	done_button.modulate.a = 0.4 if picked.is_empty() else 1.0


func _set_tile(id: String, faded: bool) -> void:
	## A grey row fades its picture as one piece (GameTile's faded look).
	var r: Dictionary = rows[id]
	var line: HBoxContainer = r["line"]
	var old := line.get_child(0)
	line.remove_child(old)
	old.queue_free()
	var t := GameTile.make(id, 40, faded)
	line.add_child(t)
	line.move_child(t, 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE   # the row takes the tap, as UI.tap_area set it up
	for c in t.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	r["faded"] = faded


func _done() -> void:
	if picked.is_empty():
		return
	Profile.set_game_picks(picked)
	UI.go_to("res://ui/session.tscn")   # round 10: the session starts


func go_back() -> void:
	## Back keeps the games as they were; with none ever picked, Which games? goes back to Auto.
	Profile.set_games_mode("choose" if not Profile.game_picks().is_empty() else "auto")
	UI.go_to("res://ui/which_games.tscn")
