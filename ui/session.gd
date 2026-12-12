extends Control
## Hosts one session: plans slots, runs each TaskRun with its presentation,
## keeps the HUD and the game-layer points (kept apart from ability data).

var hud: Label
var end_button: Button
var host: Control
var session_id := ""
var started_at := ""
var points := 0
var streak := 0
var trials_total := 0
var correct_total := 0
var run_summaries: Array = []
var current: TaskRunner
var stop_requested := false
var time_left_s := 0.0
var time_up := false
var timed := false
var slot_index := 0
var slot_count := 0
var status_line := ""


func _ready() -> void:
	host = Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.offset_top = 52   # keep presentations clear of the HUD line
	add_child(host)
	hud = Label.new()
	hud.position = Vector2(16, 8)
	hud.add_theme_font_size_override("font_size", 16)
	add_child(hud)
	end_button = Button.new()
	end_button.text = "End session"
	end_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	end_button.position = Vector2(-150, 12)
	end_button.custom_minimum_size = Vector2(134, 36)
	end_button.pressed.connect(_on_end)
	add_child(end_button)
	_run_session.call_deferred()


func _on_end() -> void:
	## Ends at once: the current run is abandoned, completed trials are kept,
	## and the summary shows partial results (session marked stopped early).
	if stop_requested:
		return
	stop_requested = true
	end_button.disabled = true
	if current:
		current.abort()


func _process(dt: float) -> void:
	if not timed or time_up or stop_requested:
		return
	time_left_s -= dt
	if time_left_s <= 0.0:
		time_left_s = 0.0
		time_up = true   # the current run finishes, then the session ends
	_hud("")


func _run_session() -> void:
	var cfg: Dictionary = Profile.pending_session
	if cfg.is_empty():
		cfg = {"duration_s": 300, "alertness": 2, "mood": 2}
	var specs: Array = Tasks.all()
	var mode := str(cfg.get("mode", "training"))
	var plan: Array
	if mode == "assessment":
		plan = [{"task_id": cfg["task_id"], "slot": "assessment", "rounds": 0, "ease_steps": 0}]
	else:
		plan = SessionPlanner.plan(int(cfg["duration_s"]), specs, Profile.planner_state())
		Profile.touch_streak()
		Profile.bump_session()
		time_left_s = float(cfg["duration_s"])
		timed = true
	slot_count = plan.size()
	var unlocked_before := Profile.unlocked_ids()
	session_id = Store.uuid()
	started_at = Store.now()

	for i in plan.size():
		if stop_requested or time_up:
			break
		slot_index = i + 1
		var slot: Dictionary = plan[i]
		var spec: TaskSpec = Tasks.get_spec(str(slot["task_id"]))
		var pres_def: Dictionary = spec.default_presentation()
		if slot.has("presentation_id"):
			for pd in spec.data["presentations"]:
				if str(pd["id"]) == str(slot["presentation_id"]):
					pres_def = pd
		var pres: Node = load(str(pres_def["scene"])).instantiate()
		host.add_child(pres)
		var runner := TaskRunner.new()
		runner.spec = spec
		runner.presentation = pres
		runner.presentation_id = str(pres_def["id"])
		runner.mode = mode
		runner.slot = str(slot["slot"])
		runner.session_id = session_id
		runner.rounds_override = int(slot["rounds"])
		if mode == "training":
			runner.start_difficulty = Profile.start_difficulty(spec, int(slot["ease_steps"]))
		runner.trial_scored.connect(_on_trial_scored)
		runner.round_ended.connect(func(_r, ri, rs): _hud("Round %d: %d%%" % [ri + 1, int(round(float(rs["accuracy"]) * 100))]))
		runner.difficulty_changed.connect(func(_r, _t, dim, old, new, _why): _hud("%s %s -> %s" % [dim, str(old), str(new)]))
		add_child(runner)
		current = runner
		_hud("")
		var summary: Dictionary = await runner.run()
		run_summaries.append(summary)
		current = null
		runner.queue_free()
		pres.queue_free()
		await get_tree().process_frame

	if mode == "assessment":
		Profile.last_session_summary = {"mode": "assessment", "runs": run_summaries}
		get_tree().change_scene_to_file("res://ui/profile.tscn")
		return
	Profile.add_points(points)
	var new_unlocks: Array = Profile.unlocked_ids().filter(func(id): return not unlocked_before.has(id))
	var new_achievements := Achievements.evaluate(Profile, Tasks)
	Profile.save_state()
	var summary := {
		"session_id": session_id, "duration_planned_s": int(cfg["duration_s"]),
		"started_at": started_at, "ended_at": Store.now(),
		"runs": run_summaries.size(), "trials": trials_total,
		"accuracy": float(correct_total) / trials_total if trials_total > 0 else 0.0,
		"points": points, "stopped_early": stop_requested, "time_up": time_up,
		"runs_planned": plan.size(),
		"new_unlocks": new_unlocks, "new_achievements": new_achievements,
		"run_summaries": run_summaries,
	}
	Store.append("sessions", {
		"id": session_id, "player_id": Profile.player.get("id", ""), "started_at": started_at,
		"ended_at": summary["ended_at"], "planned_duration_s": int(cfg["duration_s"]), "kind": "training",
		"alertness": int(cfg["alertness"]), "mood": int(cfg["mood"]), "plan": plan,
		"summary": summary, "aborted": stop_requested,
	})
	Profile.last_session_summary = summary
	get_tree().change_scene_to_file("res://ui/summary.tscn")


func _on_trial_scored(_run_id: String, _index: int, m: Dictionary) -> void:
	if m.get("practice", false) or m.get("mode", "training") == "assessment":
		return
	trials_total += 1
	if m["correct"]:
		correct_total += 1
		streak += 1
	else:
		streak = 0
	var mult := minf(1.0 + 0.1 * (streak - 1), 2.0) if streak > 0 else 1.0
	points += int(round(10.0 * (1.0 + float(m["difficulty_index"])) * float(m["credit"]) * mult))
	_hud("")


func _hud(extra: String) -> void:
	if extra != "":
		status_line = extra
	var line1 := ""
	if timed:
		var m := int(time_left_s) / 60
		var s := int(time_left_s) % 60
		line1 = "Task %d of %d   %d:%02d left" % [slot_index, slot_count, m, s]
		if time_up:
			line1 = "Task %d of %d   last task, time is up" % [slot_index, slot_count]
	else:
		line1 = "Assessment"
	var line2 := "Points %d   Trials %d" % [points, trials_total]
	if status_line != "":
		line2 += "   " + status_line
	hud.text = line1 + "\n" + line2
