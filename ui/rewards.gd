class_name Rewards
extends Control
## Stacked pages preserve the originating screen and scroll position.
var body: VBoxContainer
var have: Dictionary
var groups: Array
var photo: ProfilePhoto


static func profile_card(parent: Control, col: VBoxContainer) -> void:
	var have_now := Achievements.earned(Profile)
	var completed := Achievements.DAYS.filter(func(n): return have_now.has("streak_%d" % n))
	var current := int(Profile.progression.get("streak_days", 0))
	var best := maxi(current, Profile.reward_history.best)
	if not completed.is_empty():
		best = maxi(best, completed.back())
	var card := UI.card(col)
	card.add_child(UI.nav_row("%d-day streak" % current, "Best streak · %d days" % best, func(): Rewards.open(parent, 1)))
	card.add_child(UI.divider())
	card.add_child(UI.label("Rewards", "Subheading"))
	card.add_child(UI.label("%d level reward%s · %d streak medal%s" % [Levels.rank_at(Profile.level()) + 1, "" if Profile.level() < 5 else "s", completed.size(), "" if completed.size() == 1 else "s"], "Body", true))
	var count := 0
	var total := 0
	for group in Achievements.groups(Profile, Tasks):
		total += group.size()
		for row in group:
			if have_now.has(row.id):
				count += 1
	card.add_child(UI.label("%d of %d achievements earned" % [count, total], "Small", true))
	card.add_child(UI.bar(float(count) / total))
	card.add_child(UI.primary("View all rewards", func(): Rewards.open(parent)))


static func _page(parent: Control) -> Rewards:
	var page := Rewards.new()
	parent.add_child(page)
	page.add_to_group("reward_overlay")
	page.body = UI.screen(page, "", 24)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.have = Achievements.earned(Profile)
	page.groups = Achievements.groups(Profile, Tasks)
	page.photo = ProfilePhoto.for_person(People.current_id)
	return page


static func open(parent: Control, tab := 0) -> Rewards:
	var page := _page(parent)
	page.body.add_child(UI.header_row("Rewards", null, page.queue_free))
	var tabs := UI.segmented(["Level rewards", "Streaks", "Achievements"], tab, page.show_tab)
	tabs.add_theme_constant_override("separation", UIStyle.px(3))
	for b in tabs.get_children():
		b.add_theme_font_size_override("font_size", UIStyle.px(13))
		b.size_flags_stretch_ratio = 0.68 if b.get_index() == 1 else 1.1
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var on: bool = state in ["pressed", "hover_pressed"]
			b.add_theme_stylebox_override(state, UIStyle.box(UIStyle.ACCENT if on else UIStyle.SURFACE, 12, Color.TRANSPARENT, 0, 2, 4))
			b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", UIStyle.ON_ACCENT if on else UIStyle.MUTED)
	page.body.add_child(tabs)
	var content := UI.vbox(12)
	page.body.add_child(content)
	page.body = content
	page.show_tab(tab)
	return page


func show_tab(tab: int) -> void:
	for old in body.get_children():
		body.remove_child(old)
		old.queue_free()
	match tab:
		0: _levels()
		1: _streaks()
		2: _achievements()


func _center(text: String, style := "Body", color := UIStyle.TEXT) -> Label:
	var label := UI.label(text, style, true, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_color", color)
	return label


func _avatar(level: int, diameter: int) -> RewardAvatar:
	return RewardAvatar.new(People.current_id, level, diameter, photo)


func _medal(id: String, diameter: int) -> TextureRect:
	var art := TextureRect.new()
	art.texture = load("res://ui/medals/" + id + ".svg")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2.ONE * UIStyle.px(diameter)
	art.size_flags_horizontal = SIZE_SHRINK_CENTER
	return art


func _feature() -> VBoxContainer:
	var box := UI.card(body)
	box.get_parent().add_theme_stylebox_override("panel", UIStyle.box(Color("#153039"), 18, UIStyle.ACCENT_MID, 1, 14, 14))
	return box


func _levels() -> void:
	var hero := _feature()
	var row := UI.hbox()
	row.add_child(_avatar(Profile.level(), 84))
	var text := UI.vbox(4)
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	text.size_flags_vertical = SIZE_SHRINK_CENTER
	text.add_child(LevelDisplay.caption())
	var next := Levels.next_level(Profile.level())
	if next:
		var start := Levels.threshold(Levels.MILESTONES[Levels.rank_at(Profile.level())])
		var into := int(Profile.progression.get("xp", 0)) - start
		text.add_child(UI.bar(float(into) / (Levels.threshold(next) - start)))
		text.add_child(UI.label(_level_goal(next) + " · Level %d" % next, "Small", true))
	else:
		text.add_child(UI.label("Final ring earned", "Small", true))
	row.add_child(text)
	hero.add_child(row)
	if not next:
		hero.add_child(LevelDisplay.progress())
	body.add_child(UI.label("All level rewards", "Subheading"))
	var grid := _grid()
	for lv in Levels.MILESTONES:
		var status := "Current" if Levels.rank_at(lv) == Levels.rank_at(Profile.level()) else ("Next" if lv == next else "")
		_tile(grid, _avatar(lv, 78), Levels.title(lv), "Level %d" % lv, lv <= Profile.level(), status, _preview.bind(lv, false))


func _level_goal(lv: int) -> String:
	return "%s XP to %s" % [LevelDisplay._number(Levels.threshold(lv) - int(Profile.progression.get("xp", 0))), Levels.title(lv)]


func _streaks() -> void:
	var h := Profile.reward_history
	var count := int(Profile.progression.get("streak_days", 0))
	var best := maxi(count, h.best)
	var next := 0
	for n in Achievements.DAYS:
		if have.has("streak_%d" % n):
			best = maxi(best, n)
		elif next == 0:
			next = n
	var hero := UI.card(body)
	var current := UI.hbox()
	var highest := 0
	for n in Achievements.DAYS:
		if count >= n:
			highest = n
	current.add_child(_medal("streak_%d" % highest, 76) if highest else UI.icon("flame", UIStyle.PROGRESS, 50))
	var stats := UI.vbox(3)
	stats.size_flags_horizontal = SIZE_EXPAND_FILL
	stats.add_child(UI.label("Current streak", "Eyebrow"))
	stats.add_child(UI.label("%d day%s" % [count, "" if count == 1 else "s"], "Title"))
	stats.add_child(UI.label("Best %d days · %d active days" % [best, h.days.size()], "Small", true))
	current.add_child(stats)
	hero.add_child(current)
	var week := UI.hbox(3)
	var today := Time.get_date_dict_from_system()
	var monday := Time.get_unix_time_from_datetime_string(Time.get_date_string_from_system()) - (int(today.weekday) + 6) % 7 * 86400
	for i in 7:
		var day := Time.get_date_string_from_unix_time(monday + i * 86400)
		var active: bool = h.days.has(day)
		var cell := UI.vbox(4)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.add_child(_center("MTWTFSS"[i], "Small", UIStyle.MUTED))
		cell.add_child(UI.centered_icon("check" if active else "dot", UIStyle.ACCENT if active else UIStyle.FAINT, 18))
		week.add_child(cell)
	hero.add_child(week)
	hero.add_child(_center("%s – %s" % [Time.get_date_string_from_unix_time(monday), Time.get_date_string_from_unix_time(monday + 6 * 86400)], "Small", UIStyle.MUTED))
	if next:
		_next_medal(next, count)
	var earned := Achievements.DAYS.filter(func(d): return have.has("streak_%d" % d)).size()
	body.add_child(UI.label("Streak medals · %d of %d" % [earned, Achievements.DAYS.size()], "Subheading", true))
	body.add_child(UI.label("Play a game or take an assessment each day. A missed day resets your streak. Earned medals stay yours.", "Muted", true))
	var grid := _grid()
	for i in Achievements.DAYS.size():
		var n: int = Achievements.DAYS[i]
		var id := "streak_%d" % n
		_tile(grid, _medal(id, 68), Achievements.MEDALS[i], "%d days" % n, have.has(id), "Next" if next == n else "", _preview.bind(n, true))


func _next_medal(next: int, count: int) -> void:
	var row := UI.hbox()
	var info := UI.vbox(5)
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_child(UI.label("Next medal", "Eyebrow"))
	info.add_child(UI.label(Achievements.MEDALS[Achievements.DAYS.find(next)], "Subheading", true))
	info.add_child(UI.bar(float(count) / next))
	info.add_child(UI.label("%d of %d days · %d to go" % [count, next, next - count], "Small", true))
	row.add_child(info)
	row.add_child(_medal("streak_%d" % next, 60))
	_feature().add_child(row)


func _grid() -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = 3
	for key in ["h_separation", "v_separation"]:
		grid.add_theme_constant_override(key, UIStyle.px(7))
	body.add_child(grid)
	return grid


func _tile(grid: GridContainer, art: Control, title: String, goal: String, owned: bool, status: String, cb: Callable) -> void:
	var panel := PanelContainer.new()
	var color := UIStyle.ACCENT if owned else UIStyle.PROGRESS
	panel.add_theme_stylebox_override("panel", UIStyle.box(UIStyle.ACCENT_DIM if status == "Current" else UIStyle.SURFACE, 15, color if status else UIStyle.SURFACE_HI, 1, 4, 8))
	var col := UI.vbox(3)
	panel.add_child(col)
	if not owned:
		art.modulate.a = 0.65
	col.add_child(art)
	var name_label := _center(title, "Small")
	name_label.add_theme_font_size_override("font_size", UIStyle.px(13))
	name_label.add_theme_font_override("font", UIStyle.bold_font())
	col.add_child(name_label)
	col.add_child(_center(goal, "Small", UIStyle.MUTED))
	col.add_child(_center(status if status else ("Earned" if owned else "Locked"), "Small", color if status or owned else UIStyle.FAINT))
	var tile := UI.tap_area(panel, cb, 162)
	tile.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_child(tile)


func _level_date(lv: int) -> String:
	if lv == 1:
		return str(Profile.player.get("created_at", ""))
	# Work back from the known XP total. Never assign a date before recorded sessions.
	var target := Levels.threshold(lv)
	var xp := int(Profile.progression.get("xp", 0))
	var sessions := Store.read_all("sessions")
	sessions.reverse()
	for session in sessions:
		xp -= int(session.get("summary", {}).get("points", 0))
		if xp < target:
			return str(session.get("ended_at", ""))
	return ""


func _preview(n: int, streak: bool) -> void:
	var page := _page(self)
	page.body.add_child(UI.header_row("Reward details", null, page.queue_free))
	var card := UI.card(page.body, "Card", 16)
	if streak:
		var id := "streak_%d" % n
		card.add_child(_medal(id, 174))
		card.add_child(_center(Achievements.MEDALS[Achievements.DAYS.find(n)], "Heading"))
		card.add_child(_center("Play for %d consecutive days" % n))
		var count := int(Profile.progression.get("streak_days", 0))
		card.add_child(_center(_earned_text(id) if have.has(id) else "%d more consecutive days" % maxi(0, n - count), "Body", UIStyle.ACCENT))
	else:
		card.add_child(_avatar(n, 200))
		card.add_child(_center(Levels.caption(n), "Heading"))
		var caption := _level_goal(n)
		if n <= Profile.level():
			caption = _stamp_text(_level_date(n))
			if Levels.rank_at(n) == Levels.rank_at(Profile.level()):
				caption += " · Current"
		card.add_child(_center(caption, "Body", UIStyle.ACCENT))
	page.body.add_child(UI.primary("Back to rewards", page.queue_free))


func _earned_text(id: String) -> String:
	return _stamp_text(str(have.get(id, "")))


func _stamp_text(stamp: String) -> String:
	if stamp.length() >= 19:
		stamp = Reports.local_day(stamp, SkillView.bias())
	return "Earned" if stamp == "" else "Earned · " + stamp


func _achievements() -> void:
	body.add_child(UI.secondary("Achievement history", _history))
	var total := 0
	var earned := 0
	var hero := _feature()
	for i in groups.size():
		var rows: Array = groups[i]
		var count := rows.filter(func(r): return have.has(r.id)).size()
		total += rows.size()
		earned += count
		var card := UI.card(body, "Card", 6)
		var row := UI.hbox(10)
		row.add_child(UI.icon(Achievements.ICONS[i], UIStyle.ACCENT))
		var details := UI.vbox(10)
		var arrow := UI.icon("chevron", UIStyle.MUTED, 18)
		row.add_child(UI.label(Achievements.GROUPS[i], "Subheading", true))
		row.add_child(UI.label("%d / %d" % [count, rows.size()], "Small"))
		row.add_child(arrow)
		card.add_child(UI.tap_area(row, func():
			details.visible = not details.visible
			arrow.pivot_offset = arrow.size / 2
			arrow.rotation = PI / 2 if details.visible else 0.0
		, 42))
		card.add_child(UI.bar(float(count) / rows.size(), UIStyle.ACCENT, 4))
		card.add_child(details)
		details.visible = false
		for award in rows:
			details.add_child(UI.divider())
			var line := UI.hbox()
			var owned := have.has(award.id)
			line.add_child(UI.icon("check" if owned else "lock", UIStyle.ACCENT if owned else UIStyle.MUTED, 18))
			var info := UI.vbox(3)
			info.size_flags_horizontal = SIZE_EXPAND_FILL
			info.add_child(UI.label(award.title, "Body", true))
			info.add_child(UI.label(_earned_text(award.id) if owned else "%s / %d" % [str(snappedf(floorf(award.value * 10) / 10, 0.1)), award.goal], "Small", true))
			line.add_child(info)
			details.add_child(line)
	hero.add_child(_center("%d of %d earned" % [earned, total], "Heading"))
	hero.add_child(UI.bar(float(earned) / total))
	hero.add_child(_center("Tap a category to see every milestone", "Small", UIStyle.ACCENT))


static func celebrate(parent: Control, ids: Array) -> void:
	if ids.is_empty():
		return
	var page := _page(parent)
	page._party(ids)


func _party(ids: Array) -> void:
	var streak := str(ids[0]).begins_with("streak_")
	var titles := {}
	var icon := "star"
	for i in groups.size():
		for award in groups[i]:
			titles[award.id] = award.title
			if award.id == ids[0]:
				icon = Achievements.ICONS[i]
	for i in Achievements.DAYS.size():
		titles["streak_%d" % Achievements.DAYS[i]] = Achievements.MEDALS[i]
	body.add_child(UI.spacer(36))
	body.add_child(_center("Achievement unlocked" if ids.size() == 1 else "%d achievements unlocked" % ids.size(), "Heading", UIStyle.PROGRESS))
	var card := _feature()
	var art: Control
	if streak:
		art = _medal(ids[0], 172)
	else:
		art = UI.icon(icon, UIStyle.PROGRESS, 108)
		art.size_flags_horizontal = SIZE_SHRINK_CENTER
	card.add_child(art)
	card.add_child(_center(titles.get(ids[0], "New reward"), "Title"))
	if streak:
		card.add_child(_center("%s consecutive days" % str(ids[0]).trim_prefix("streak_"), "Body", UIStyle.ACCENT))
	for id in ids.slice(1):
		card.add_child(UI.divider())
		card.add_child(_center(titles.get(id, "New reward"), "Body", UIStyle.ACCENT))
	card.add_child(_center(_earned_text(ids[0]), "Small", UIStyle.MUTED))
	if streak:
		var count := int(Profile.progression.get("streak_days", 0))
		for n in Achievements.DAYS:
			if n > count and not have.has("streak_%d" % n):
				_next_medal(n, count)
				break
	body.add_child(UI.primary("View rewards", func():
		Rewards.open(get_parent(), 1 if streak else 2)
		queue_free()))
	body.add_child(UI.secondary("Continue", queue_free))
	if not Settings.reduced_motion():
		art.pivot_offset = art.custom_minimum_size / 2
		art.scale = Vector2.ONE * 0.45
		create_tween().tween_property(art, "scale", Vector2.ONE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_confetti()


func _confetti() -> void:
	var rng := RandomNumberGenerator.new()
	for i in 38:
		var piece := ColorRect.new()
		piece.mouse_filter = MOUSE_FILTER_IGNORE
		piece.color = [UIStyle.ACCENT, UIStyle.PROGRESS, Color("#b595ff"), Color("#ff8769")][i % 4]
		piece.size = Vector2(UIStyle.px(5), UIStyle.px(10))
		piece.position = Vector2(rng.randf() * get_viewport_rect().size.x, -UIStyle.px(16))
		add_child(piece)
		var tween := piece.create_tween()
		tween.tween_interval(rng.randf_range(0, 0.45))
		var duration := rng.randf_range(1.1, 1.65)
		tween.tween_property(piece, "position:y", get_viewport_rect().size.y, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.parallel().tween_property(piece, "rotation", rng.randf_range(-12, 12), duration)
		tween.tween_callback(piece.queue_free)

func _history() -> void:
	var page := _page(self)
	page.body.add_child(UI.header_row("Achievement history", null, page.queue_free))
	var titles := {}
	for group in groups:
		for award in group:
			titles[award.id] = award.title
	for i in Achievements.DAYS.size():
		titles["streak_%d" % Achievements.DAYS[i]] = Achievements.MEDALS[i]
	var records: Array = Profile.progression.get("achievements", []).duplicate()
	records.sort_custom(func(a, b): return str(a.get("ts", "")) > str(b.get("ts", "")))
	if records.is_empty():
		page.body.add_child(UI.label("Your earned achievements will appear here.", "Body", true))
	for record in records:
		var card := UI.card(page.body)
		card.add_child(UI.label(str(titles.get(record.id, record.id)), "Subheading", true))
		card.add_child(UI.label(_earned_text(record.id), "Small", true))
