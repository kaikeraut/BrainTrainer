extends Node
func _ready() -> void:
	run.call_deferred()
func run() -> void:
	var root = get_tree().root
	var profile = root.get_node("Profile")
	root.get_node("Store").set_base_dir("user://clock_check")
	profile.reset_for_test()
	HowToCards.auto = false
	profile.progression.level = 10
	profile.set_game_picks(["shown_picture"])
	for spec in Tasks.all():
		profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": profile.sessions_count}
	for mode in ["free_play", "training"]:
		profile.pending_session = {"mode": mode, "task_id": "shown_picture",
			"duration_s": 60, "alertness": 2, "mood": 2}
		var session = load("res://ui/session.tscn").instantiate()
		root.add_child(session)
		var start := Time.get_ticks_msec()
		var clock_start := 0
		while Time.get_ticks_msec() - start < 70000:
			await get_tree().process_frame
			if session.recall_phase == "words" and is_instance_valid(session.recall_panel):
				session.recall_panel.main_button.pressed.emit()
			if session.clock_started and clock_start == 0:
				clock_start = Time.get_ticks_msec()
			var p = session.current.presentation if session.current != null else null
			if session.time_up:
				var elapsed := (Time.get_ticks_msec()-clock_start)/1000.0
				print("shown_picture ", mode, " clock ended after ", elapsed, " seconds")
				if elapsed < 59.0 or elapsed > 62.0:
					get_tree().quit(1)
					return
				break
			if p and p.overlay and p.overlay.visible:
				p.overlay_button.pressed.emit()
		if not session.time_up:
			printerr("FAIL clock")
			get_tree().quit(1)
			return
		session.queue_free()
		await get_tree().process_frame
	print("CLOCKS PASSED")
	get_tree().quit()
