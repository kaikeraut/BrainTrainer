extends Node
## Android back and Esc (13 Dec decision), through the real scenes: the first pages
## close the app, every other page goes one step back, and back during a game asks
## "End session?" (Keep playing / End session) while the clock stops and the item
## on screen is dropped. Leaving the app during a game (Home, app switch, screen off,
## a call, the notification shade) does the same. The driver lives under the root so
## it survives scene changes.
## Run: godot --headless --path . res://tests/back_nav_test.tscn


func _ready() -> void:
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
	var driver := BackDriver.new()
	driver.name = "BackDriver"
	get_tree().root.add_child.call_deferred(driver)


const ErrorLog = preload("res://tests/error_log.gd")


class BackDriver extends Node:
	var failures: Array[String] = []
	var errlog := ErrorLog.new()

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append(msg)
			printerr("FAIL: " + msg)
		else:
			print("ok   " + msg)

	func _ready() -> void:
		Store.set_base_dir("user://test_back_%d" % int(Time.get_unix_time_from_system()))
		Profile.reset_for_test()
		Profile.save_state()
		BackNav.test_mode = true
		OS.add_logger(errlog)
		_run.call_deferred()

	func _frames(n: int = 3) -> void:
		for i in n:
			await get_tree().process_frame

	func _go(path: String) -> Node:
		get_tree().change_scene_to_file(path)
		await _frames()
		return get_tree().current_scene

	func _back() -> Node:
		BackNav.go_back()
		await _frames()
		return get_tree().current_scene

	func _esc() -> void:
		var ev := InputEventKey.new()
		ev.keycode = KEY_ESCAPE
		ev.pressed = true
		Input.parse_input_event(ev)
		await _frames()

	func _system_back() -> void:
		get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
		await _frames()

	func _scene() -> String:
		var cs := get_tree().current_scene
		return cs.name if cs else ""

	func _run() -> void:
		check(ProjectSettings.get_setting("application/config/quit_on_go_back") == false, "project: the system back no longer closes the app by itself")

		# the first pages close the app
		var q := BackNav.quit_requests
		await _go("res://ui/launch.tscn")
		await _back()
		check(BackNav.quit_requests == q + 1, "launch: back closes the app")
		await get_tree().create_timer(1.5).timeout   # launch moves on by itself
		await _go("res://ui/welcome.tscn")
		await _back()
		check(BackNav.quit_requests == q + 2 and _scene() == "Welcome", "welcome: back closes the app")
		await _go("res://ui/main.tscn")
		await _back()
		check(BackNav.quit_requests == q + 3 and _scene() == "Main", "home: back closes the app")

		# tabs go Home; the system notification and Esc both work
		await _go("res://ui/breathe.tscn")
		await _system_back()
		check(_scene() == "Main", "Breathe: back goes Home")
		await _go("res://ui/profile.tscn")
		await _back()
		check(_scene() == "Main", "profile: back goes Home")
		BackNav.skill_id = "1.5.1"   # round 9: a game's page goes back where it was opened from
		BackNav.skill_from = "res://ui/reports.tscn"
		await _go("res://ui/skill.tscn")
		await _back()
		check(_scene() == "Reports", "game page opened from Reports: back goes to Reports")
		BackNav.skill_from = "res://ui/profile.tscn"
		await _go("res://ui/skill.tscn")
		await _back()
		check(_scene() == "ProfileScreen", "game page opened from Profile: back goes to Profile")
		await _go("res://ui/reports.tscn")
		await _system_back()
		check(_scene() == "Main", "reports: the Android back notification goes Home")
		await _go("res://ui/settings.tscn")
		await _esc()
		check(_scene() == "Main", "settings: Esc goes Home")

		# Settings: an open Erase question is cancelled first
		var st := await _go("res://ui/settings.tscn")
		_find_button(st, "Erase all data").pressed.emit()
		await _frames()
		check(_find_button(st, "Keep my data") != null, "settings: Erase all data asks first")
		await _back()
		check(_scene() == "SettingsScreen" and _find_button(st, "Erase all data") != null and _find_button(st, "Keep my data") == null, "settings: back cancels the Erase question first")
		await _back()
		check(_scene() == "Main" and Store.read_all("sessions").size() == 0, "settings: back again goes Home, nothing erased")

		# sub-pages go to their parent; their arrow does the same
		await _go("res://ui/about.tscn")
		await _back()
		check(_scene() == "SettingsScreen", "about: back goes to Settings")
		var ab := await _go("res://ui/about.tscn")
		_find_icon_button(ab).pressed.emit()
		await _frames()
		check(_scene() == "SettingsScreen", "about: the arrow goes to Settings")
		await _go("res://ui/games.tscn")
		await _back()
		check(_scene() == "Main", "games: back goes Home")

		# round 10, 16 Dec: Home's Start session opens "Which games?"; its Choose games
		# opens the Choose games page, whose back and arrow go to Which games?; the
		# back of Which games? goes Home with the check-in answers kept
		Profile.pending_session = {}
		var hm := await _go("res://ui/main.tscn")
		_find_button(hm, "Start session").pressed.emit()
		await _frames()
		check(_scene() == "WhichGames", "home: Start session opens Which games?")
		_find_button(get_tree().current_scene, "Choose games").pressed.emit()
		await _frames()
		check(_scene() == "ChooseGames", "which games: Choose games opens the Choose games page")
		await _back()
		check(_scene() == "WhichGames" and Profile.games_mode() == "auto", "choose games: Android back goes to Which games?, on Auto when no game was ever picked")
		var cg := await _go("res://ui/choose_games.tscn")
		cg._toggle("stroop_gonogo")
		_find_icon_button(cg).pressed.emit()
		await _frames()
		check(_scene() == "WhichGames" and Profile.games_mode() == "auto", "choose games: the arrow goes back too, and back doesn't keep new ticks")
		Profile.set_game_picks(["stroop_gonogo"])
		Profile.set_games_mode("auto")
		var wg := await _go("res://ui/which_games.tscn")
		_find_button(wg, "Choose games").pressed.emit()
		await _frames()
		await _system_back()
		check(_scene() == "WhichGames" and Profile.games_mode() == "choose" and Profile.game_picks() == ["stroop_gonogo"], "choose games: back keeps the earlier picks")
		Profile.pending_session = {"duration_s": 600, "alertness": 3, "mood": 1}
		await _go("res://ui/which_games.tscn")
		await _system_back()
		var hm2 := get_tree().current_scene
		check(_scene() == "Main" and int(hm2.alertness) == 3 and int(hm2.mood) == 1, "which games: back goes Home with the check-in answers kept")
		Profile.player["game_picks"] = []
		Profile.set_games_mode("auto")
		Profile.pending_session = {}

		# Assessments goes back to where it was opened from
		var home := await _go("res://ui/main.tscn")
		var do_it := _find_button(home, "Start")   # the banner's button (mockup 6: "Do it" became Start)
		check(do_it != null, "home: a new player sees the starting-point banner")
		if do_it:
			do_it.pressed.emit()
			await _frames()
		check(_scene() == "Assessments", "home: the banner opens Assessments")
		await _back()
		check(_scene() == "Main", "assessments opened from Home: back goes Home")
		var prof := await _go("res://ui/profile.tscn")
		_find_button(prof, "Assessments").pressed.emit()
		await _frames()
		await _back()
		check(_scene() == "ProfileScreen", "assessments opened from Profile: back goes to Profile")
		prof = await _go("res://ui/profile.tscn")
		_find_button(prof, "Assessments").pressed.emit()
		await _frames()
		_find_icon_button(get_tree().current_scene).pressed.emit()
		await _frames()
		check(_scene() == "ProfileScreen", "assessments: the arrow follows the same rule")

		# Summary: back is Done
		Profile.last_session_summary = {"mode": "free_play", "trials": 24, "accuracy": 0.9, "points": 200, "run_summaries": [], "started_at": Store.now(), "ended_at": Store.now()}
		await _go("res://ui/summary.tscn")
		await _back()
		check(_scene() == "Games", "summary after a replay: back goes to Games, as Done does")
		Profile.last_session_summary = {"trials": 24, "accuracy": 0.9, "points": 200, "run_summaries": [], "started_at": Store.now(), "ended_at": Store.now()}
		await _go("res://ui/summary.tscn")
		await _back()
		check(_scene() == "Main", "summary after a session: back goes Home, as Done does")

		await _game_checks()
		await _part_checks()
		await _leave_checks()

		BackNav.test_mode = false
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)

	func _game_checks() -> void:
		# a training session with no assessment part waiting
		for spec in Tasks.all():
			Profile.assessment_meta[spec.id] = {"count": 1, "ts": Store.now(), "sessions_count": Profile.sessions_count}
		Profile.assessment_series = {}
		Profile.save_state()
		Profile.pending_session = {"duration_s": 300, "alertness": 2, "mood": 2}
		var ses := await _go("res://ui/session.tscn")
		# v2 item 2: on Word Recall's words, back asks first as in a game; back again goes on
		var wt := 0.0
		while not (is_instance_valid(ses.recall_panel) and ses.recall_panel.state == "words") and wt < 5.0:
			await get_tree().process_frame
			wt += get_process_delta_time()
		await _esc()
		check(ses.sheet_open and ses.recall_phase == "words" and _has_text(ses.back_sheet, "End session?"), "words: back on Word Recall's words opens End session?")
		var m0: float = ses.recall_ms
		await get_tree().create_timer(0.6).timeout
		check(is_equal_approx(ses.recall_ms, m0), "words: while the sheet is open, Word Recall's time stops")
		await _system_back()
		check(not ses.sheet_open and is_instance_valid(ses.recall_panel) and ses.recall_panel.state == "words", "words: back again leaves the words on screen")
		await get_tree().create_timer(0.3).timeout
		check(ses.recall_ms > m0, "words: and goes on after Keep playing")
		var box := {"seed": 0, "index": -1, "expected": null}
		var r := await _until_accepting(box)
		if r == null:
			check(false, "game: a trial waited for input")
			return
		var p = r.presentation
		var void_seed := int(box["seed"])
		var void_index := int(box["index"])
		var rows_before := Store.read_all("trials").size()
		await _esc()
		check(ses.sheet_open and ses.back_sheet.visible and r.held and not p.is_accepting(), "game: back opens End session? and drops the item on screen")
		check(_has_text(ses.back_sheet, "End session?") and _find_button(ses.back_sheet, "Keep playing") != null and _find_button(ses.back_sheet, "End session") != null and _has_text(ses.back_sheet, "Your finished answers are saved."), "game: the sheet offers Keep playing and End session")
		var t0: float = ses.time_left_s
		await get_tree().create_timer(1.2).timeout
		check(ses.clock_started and is_equal_approx(ses.time_left_s, t0) and Store.read_all("trials").size() == rows_before, "game: while the sheet is open the clock stops and nothing is stored")
		await _system_back()
		check(not ses.sheet_open and not r.held, "game: back again means Keep playing")
		var r2 := await _until_accepting(box)
		check(r2 == r and int(box["seed"]) != void_seed and int(box["index"]) == void_index, "game: a new item takes the dropped one's place")
		var e = box["expected"]
		p.sim_respond(e if typeof(e) == TYPE_ARRAY else ([] if str(e) == "none" else [e]))
		await get_tree().create_timer(0.6).timeout
		var mine := Store.read_all("trials").filter(func(t): return t["task_run_id"] == r.run_id)
		check(not mine.any(func(t): return int(t["seed"]) == void_seed) and mine.any(func(t): return int(t["seed"]) == int(box["seed"]) and int(t["trial_index"]) == void_index), "game: the dropped item is not stored, its replacement is")
		await _esc()
		_find_button(ses.back_sheet, "End session").pressed.emit()
		var t := 0.0
		while _scene() != "Summary" and t < 5.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		check(_scene() == "Summary" and Profile.last_session_summary.get("stopped_early", false), "game: End session ends it like the X button")

	func _part_checks() -> void:
		Profile.pending_session = {"mode": "assessment", "task_id": "spatial_span"}
		var ses := await _go("res://ui/session.tscn")
		var p = null
		var t := 0.0
		while t < 10.0:
			var r = get_tree().get_first_node_in_group("task_runner")
			if r and r.presentation.overlay and r.presentation.overlay.visible:
				p = r.presentation
				break
			await get_tree().process_frame
			t += get_process_delta_time()
		if p == null:
			check(false, "part: instructions shown")
			return
		await _back()
		check(ses.sheet_open and _has_text(ses.back_sheet, "This part won't count. You can do it again later."), "part: back asks first and says the part won't count")
		await _back()
		check(not ses.sheet_open and p.overlay.visible, "part: Keep playing leaves the instructions page waiting")
		await _back()
		_find_button(ses.back_sheet, "End session").pressed.emit()
		t = 0.0
		while _scene() != "Assessments" and t < 5.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		check(_scene() == "Assessments", "part: End session returns to Assessments")

	func _leave_checks() -> void:
		# leaving the app during a game: Android sends these when you press Home,
		# switch apps, turn the screen off or take a call; the shade is a focus loss
		Profile.assessment_series = {}
		Profile.save_state()
		Profile.pending_session = {"duration_s": 300, "alertness": 2, "mood": 2}
		var ses := await _go("res://ui/session.tscn")
		var box := {"seed": 0, "index": -1, "expected": null}
		var r := await _until_accepting(box)
		if r == null:
			check(false, "leave: a trial waited for input")
			return
		var void_seed := int(box["seed"])
		var void_index := int(box["index"])
		errlog.take()
		get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		get_tree().notification(NOTIFICATION_APPLICATION_PAUSED)
		await _frames()
		check(ses.sheet_open and ses.back_sheet.is_visible_in_tree() and r.held and not r.presentation.is_accepting(), "leave: leaving the app opens End session? on screen and drops the item on screen")
		get_tree().notification(NOTIFICATION_APPLICATION_RESUMED)
		get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		await _frames()
		var t0: float = ses.time_left_s
		await get_tree().create_timer(0.8).timeout
		check(ses.sheet_open and r.held and is_equal_approx(ses.time_left_s, t0), "leave: coming back finds the sheet open and the clock stopped")
		_find_button(ses.back_sheet, "Keep playing").pressed.emit()
		var r2 := await _until_accepting(box)
		check(r2 == r and int(box["seed"]) != void_seed and int(box["index"]) == void_index, "leave: Keep playing goes on with a new item in the dropped one's place")
		get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		await _frames()
		check(ses.sheet_open and ses.back_sheet.is_visible_in_tree() and r.held, "leave: pulling down the notification shade pauses as well")
		get_tree().notification(NOTIFICATION_APPLICATION_PAUSED)
		await _frames()
		check(ses.sheet_open and ses.back_sheet.is_visible_in_tree(), "leave: leaving again with the sheet open keeps it open")
		_find_button(ses.back_sheet, "End session").pressed.emit()
		var t := 0.0
		while _scene() != "Main" and t < 5.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		check(_scene() == "Main" and Profile.last_session_summary.is_empty(), "leave: End session before any answer goes straight back Home (round 8)")
		await _go("res://ui/main.tscn")
		get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
		get_tree().notification(NOTIFICATION_APPLICATION_PAUSED)
		await _frames()
		check(_scene() == "Main", "leave: outside a game, leaving the app changes nothing")
		get_tree().notification(NOTIFICATION_APPLICATION_RESUMED)
		get_tree().notification(NOTIFICATION_APPLICATION_FOCUS_IN)
		var errs := errlog.take()
		check(errs.is_empty(), "leave: no engine error while pausing and resuming %s" % [errs])

	func _until_accepting(box: Dictionary) -> TaskRunner:
		## Presses Start / Go / Next and answers confidence until a trial waits for input.
		var hooked := {}
		var t := 0.0
		while t < 30.0:
			var cs := get_tree().current_scene
			if cs and cs.name == "Session" and is_instance_valid(cs.recall_panel) and cs.recall_panel.state == "words":
				cs.recall_panel.main_button.pressed.emit()   # v2 item 2: Got them on Word Recall's words
			var r = get_tree().get_first_node_in_group("task_runner")
			if r:
				if not hooked.has(r.get_instance_id()):
					hooked[r.get_instance_id()] = true
					r.trial_started.connect(func(_id, i, _d, s): box["seed"] = s; box["index"] = i)
					r.trial_stimulus.connect(func(_id, _i, stim): box["expected"] = stim["expected"])
				var p = r.presentation
				if p.conf_panel and p.conf_panel.visible:
					p.conf_buttons[2].pressed.emit()
				elif p.overlay and p.overlay.visible:
					p.overlay_button.pressed.emit()
				elif p.has_method("is_accepting") and p.is_accepting():
					return r
			await get_tree().create_timer(0.1).timeout
			t += 0.1
		return null

	func _has_text(n: Node, text: String) -> bool:
		if (n is Label and (n as Label).text == text) or (n is Button and (n as Button).text == text):
			return true
		for c in n.get_children():
			if _has_text(c, text):
				return true
		return false

	func _find_button(n: Node, text: String) -> Button:
		if n is Button and (n as Button).text == text:
			return n
		if n is Button and n.has_meta("label") and (n.get_meta("label") as Label).text == text:
			return n
		for c in n.get_children():
			var b := _find_button(c, text)
			if b != null:
				return b
		return null

	func _find_icon_button(n: Node) -> Button:
		if n is Button and (n as Button).theme_type_variation == "IconButton":
			return n
		for c in n.get_children():
			var b := _find_icon_button(c)
			if b != null:
				return b
		return null
