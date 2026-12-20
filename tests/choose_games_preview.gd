extends Node
## Dev tool, not a test (round 8, 15 Dec): draws Home in Auto, Home in Choose games
## (picks that fit, and picks that need 7 of 5 min) and the Choose games page (3
## games picked with one grey row, and nothing picked) for a player at Level 5,
## the cases of mockups 4 and 5. 720 x 1600 each, data in a scratch folder.
## Round 10 (16 Dec): Home with sample plays on the last 3 days for This week, and
## the cases on the "Which games?" step, which now comes after Start session.
## Run WITHOUT --headless: godot --path . --resolution 720x1600 res://tests/choose_games_preview.tscn
## PNGs go to user://shots_choose/, or to the folder in MG_SHOTS_DIR.

var out := "user://shots_choose"


func _ready() -> void:
	BackNav.pause_on_leave = false
	_run.call_deferred()


func _run() -> void:
	if OS.get_environment("MG_SHOTS_DIR") != "":
		out = OS.get_environment("MG_SHOTS_DIR")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	Store.set_base_dir("user://test_choose_preview_%d" % int(Time.get_unix_time_from_system()))
	Profile.reset_for_test()
	Profile.player["display_name"] = "Sam"
	Profile.player["last_length_min"] = 5
	Profile.progression["level"] = 5
	Profile.progression["xp"] = 2126
	Profile.progression["level_xp"] = 189
	Profile.progression["streak_days"] = 1
	Profile.progression["last_session_day"] = Store.now().substr(0, 10)
	for spec in Tasks.all():   # every open game but Mental Rotation has a starting point
		if Profile.is_unlocked(spec.id) and spec.id != "mental_rotation":
			Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": 0}
	Profile.save_state()
	# sample plays: 2 days ago, yesterday and today (a play score each)
	var now := int(Time.get_unix_time_from_system())
	var plays := [[2, "spatial_span", 430], [2, "stroop_gonogo", 520], [1, "spatial_span", 470], [1, "number_sprint", 380], [1, "choice_reaction", 610], [0, "stroop_gonogo", 560], [0, "spatial_span", 500]]
	for i in plays.size():
		var ts := Time.get_datetime_string_from_unix_time(now - int(plays[i][0]) * SkillView.DAY - 3600, true)
		Store.append("task_runs", {"id": "p%d" % i, "task_id": plays[i][1], "mode": "training", "slot": "core", "aborted": false, "kept": true,
			"kept_reach": 0.4, "started_at": ts, "ended_at": ts, "summary": {"reach": 0.4}, "play_score": plays[i][2]})
	await _shot("home_week", "res://ui/main.tscn")
	Profile.pending_session = {}
	await _shot("which_auto", "res://ui/which_games.tscn")
	Profile.set_game_picks(["spatial_span", "stroop_gonogo", "number_sprint"])
	await _shot("which_fit", "res://ui/which_games.tscn")
	await _shot("choose_some", "res://ui/choose_games.tscn")
	Profile.set_game_picks(["spatial_span", "stroop_gonogo", "number_sprint", "flanker_search", "choice_reaction"])
	await _shot("which_nofit", "res://ui/which_games.tscn")
	await _shot("choose_over", "res://ui/choose_games.tscn")
	Profile.player["game_picks"] = []
	Profile.set_games_mode("auto")
	await _shot("choose_none", "res://ui/choose_games.tscn")
	get_tree().quit(0)


func _shot(name: String, path: String) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 1600)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var scene: Control = load(path).instantiate()
	scene.theme = UIStyle.theme()
	vp.add_child(scene)
	for i in 20:
		await get_tree().process_frame
	var file := "%s/%s.png" % [out, name]
	vp.get_texture().get_image().save_png(file)
	print("saved ", ProjectSettings.globalize_path(file))
	vp.queue_free()
	await get_tree().process_frame
