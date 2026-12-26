extends Control
## Session summary (frame 08; F4.7, F8.5): what was measured first (answers,
## accuracy), then the game layer (points, level, XP), the games played with the
## difficulty they reached, and anything unlocked. Wording stays motivation-safe
## (F8.9); words from mockup 6 (14 Dec).
## A replay from Games (13 Dec, mode "free_play") ends here too; Done goes back to Games.

var done_target := "res://ui/main.tscn"


func _ready() -> void:
	var s: Dictionary = Profile.last_session_summary
	var free := str(s.get("mode", "")) == "free_play"
	var col := UI.screen(self, "", 36)
	var eyebrow := "Session complete"
	if free:
		eyebrow = "Game stopped early" if s.get("stopped_early", false) else "Game finished"
	elif s.get("stopped_early", false):
		eyebrow = "Session ended early"
	col.add_child(UI.label(eyebrow, "Eyebrow"))
	col.add_child(UI.label("%s well spent" % time_text(s), "Title", true))
	if s.get("stopped_early", false):
		col.add_child(UI.label("Every answer you finished is saved.", "Muted", true))

	var tiles := UI.hbox(10)
	tiles.add_child(UI.stat_tile(str(int(s.get("trials", 0))), "answers"))
	tiles.add_child(UI.stat_tile("%d%%" % int(round(float(s.get("accuracy", 0.0)) * 100.0)), "accuracy"))
	tiles.add_child(UI.stat_tile("+%d" % int(s.get("points", 0)), "points", UIStyle.PROGRESS))
	col.add_child(tiles)

	var level := Profile.level()
	var before := int(s.get("prior_level", level))
	var new_look := Levels.rank_at(level) > Levels.rank_at(before)
	if new_look:
		LevelDisplay.celebrate(col)
	var lc := UI.card(col, "Card", 10)
	if not new_look and level > before:
		lc.add_child(UI.label("Level %d reached" % level, "Subheading", true))
	lc.add_child(LevelDisplay.caption())
	lc.add_child(LevelDisplay.progress())
	if not new_look:
		var next := Levels.next_level(level)
		if next > 0:
			lc.add_child(UI.label("Next: %s at level %d" % [Levels.title(next), next], "Small", true))

	for id in s.get("new_unlocks", []):
		var spec := Tasks.get_spec(str(id))
		if spec == null:
			continue
		var prim: Array = spec.data.get("targets", {}).get("primary", [])
		var skill := Tasks.skill_name(str(prim[0])) if not prim.is_empty() else ""
		var unlocked := "Unlocked: %s, for %s. It joins your next session." % [spec.display_name, skill] if skill != "" else "Unlocked: %s. It joins your next session." % spec.display_name
		UI.banner(col, "sparkle", unlocked, "", Callable(), false)

	var runs: Array = (s.get("run_summaries", []) as Array).duplicate()
	if s.has("review"):
		runs.insert(0, s["review"])   # v2 item 3: Pair Review first, as it was played, without a slot chip
	if s.has("recall"):
		runs.append(s["recall"])   # v2 item 2: Word Recall last, without a slot chip
	if not runs.is_empty():
		var rc := UI.card(col, "Card", 14)
		rc.add_child(UI.label("Games played", "Subheading"))
		for r in runs:
			var spec := Tasks.get_spec(str(r["task_id"]))
			var row := UI.vbox(6)
			var top := UI.hbox(8)
			var nm := UI.label(spec.display_name if spec else str(r["task_id"]), "Body", true)
			top.add_child(nm)
			if not [WordRecall.SLOT, PairReview.SLOT].has(str(r.get("slot", ""))):
				top.add_child(_slot_chip(str(r.get("slot", ""))))
			top.add_child(UI.label("%d%% right" % int(round(float(r.get("accuracy", 0.0)) * 100.0)), "Subheading"))
			row.add_child(top)
			if r.has("route_moves"):
				row.add_child(UI.label("%d moves · shortest %d · %d invalid attempts" % [r.route_moves, r.route_optimal, r.route_invalid], "Small", true))
			if r.has("prospective_cues"):
				row.add_child(UI.label("%d of %d intended actions completed" % [r.prospective_right, r.prospective_cues], "Small", true))
			if r.has("personal_best"):
				row.add_child(UI.label(str(r.personal_best), "Small", true))
			var br := UI.hbox(10)
			var b := UI.bar(float(r.get("reach", 0.0)), UIStyle.ACCENT, 6)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			br.add_child(b)
			br.add_child(UI.label("Difficulty reached %d%%" % int(round(float(r.get("reach", 0.0)) * 100.0)), "Small"))
			row.add_child(br)
			rc.add_child(row)

	for n in s.get("assessment_parts", []):
		var pspec := Tasks.get_spec(str(n.get("task_id", "")))
		if pspec == null:
			continue
		UI.banner(col, "target", part_line(pspec, n), "", Callable(), false)
	var awards: Array = s.get("new_achievements", [])
	if not awards.is_empty():
		col.add_child(UI.secondary("View earned rewards", func(): Rewards.celebrate(self, awards)))
		if not s.get("celebrated", false):
			s.celebrated = true
			Rewards.celebrate(self, awards)

	col.add_child(UI.label("Points and levels show how much you play. Your score in each game shows how well.", "Small", true, HORIZONTAL_ALIGNMENT_CENTER))
	done_target = "res://ui/games.tscn" if free else "res://ui/main.tscn"
	col.add_child(UI.primary("Done", go_back))
	var see := UI.button("See profile", "GhostButton", 52, func(): UI.go_to("res://ui/profile.tscn"))
	see.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(see)


static func part_line(spec: TaskSpec, n: Dictionary) -> String:
	## Mockup 6: "Spatial Span assessment: part 1 of 3 done. Part 2 comes first in
	## your next session." / "Spatial Span assessment done. Your starting point is
	## about 4 squares. You'll find it on Profile." / "… done. Better than your
	## start: about 5 squares now, 4 at the start."
	var done := int(n.get("parts_done", 1))
	if not n.get("complete", false):
		return "%s assessment: part %d of %d done. Part %d comes first in your next session." % [spec.display_name, done, Profile.PARTS, done + 1]
	var all := Store.read_all("assessments")
	var id := str(n.get("assessment_id", ""))
	for r in all:
		if id != "" and str(r.get("id", "")) == id:
			var own := SkillView.own_rows(spec, Tasks.rows_in_band(all))
			return "%s assessment done. %s" % [spec.display_name, SkillView.assessment_result_text(spec, own, r)]
	return "%s assessment done. You'll find it on Profile." % spec.display_name


static func time_text(s: Dictionary) -> String:
	## Round 8 (15 Dec): the time spent answering, the number Reports uses (pauses,
	## rules and round pages not counted): "40 seconds", "1 minute", "12 minutes".
	## Summaries without it (older tools) use the clock from start to end.
	var secs: float
	if s.has("active_s"):
		secs = float(s["active_s"])
	else:
		var a := Time.get_unix_time_from_datetime_string(str(s.get("started_at", "")))
		var b := Time.get_unix_time_from_datetime_string(str(s.get("ended_at", "")))
		secs = float(b - a) if a > 0 and b >= a else float(s.get("duration_planned_s", 60))
	var whole := maxi(1, int(round(secs)))
	if whole < 60:
		return "%d second%s" % [whole, "s" if whole != 1 else ""]
	var mins := maxi(1, int(round(secs / 60.0)))
	return "%d minute%s" % [mins, "s" if mins != 1 else ""]


static func _slot_chip(slot: String) -> Control:
	var p := PanelContainer.new()
	p.theme_type_variation = "ChipPanel"
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(UI.label(PresentationBase.SLOT_NAMES.get(slot, slot.capitalize()), "Tiny"))
	return p


func go_back() -> void:
	## Same as Done: Home, or Games after a replay (13 Dec).
	UI.go_to(done_target)
