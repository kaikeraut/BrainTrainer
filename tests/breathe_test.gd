extends Node
## Exercise real buttons and frames, advancing the clock without sleeping for 15 minutes.

const ErrorLog = preload("res://tests/error_log.gd")
var failures := 0
var dir := "user://test_breath_" + Store.uuid()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
	else:
		print("ok   " + message)


func _ready() -> void:
	run.call_deferred()


func run() -> void:
	var log := ErrorLog.new()
	OS.add_logger(log)
	Store.set_base_dir(dir)
	Profile.reset_for_test()
	var progress := Profile.progression.duplicate(true)
	_test_clock()
	_test_week()
	Store.erase_all()
	await _test_ui()
	check(Profile.progression == progress and Profile.sessions_count == 0 and Store.read_all("sessions").is_empty() and Store.read_all("task_runs").is_empty(), "breaks never grant XP, scores, levels or a streak")
	Store.erase_all()
	var errors := log.take()
	OS.remove_logger(log)
	check(errors.is_empty(), "no runtime errors " + str(errors.slice(0, 3)))
	if failures == 0:
		print("ALL PASSED")
	get_tree().quit(1 if failures else 0)


func _test_clock() -> void:
	var b := Breathing.new()
	b.start()
	check(b.steps == [4,4,4,4] and b.finish == 64 and b.count == 4, "Box defaults and final whole breath")
	b.advance(3.5)
	check(b.phase == 0 and b.count == 1 and is_equal_approx(b.fraction, 0.875), "fractional position and countdown")
	b.advance(0.5)
	check(b.phase == 1 and b.count == 4 and b.fraction == 0, "top hold starts at 4 seconds")
	b.advance(4)
	check(b.phase == 2 and b.count == 4, "right edge is exhale")
	b.advance(4)
	check(b.phase == 3, "bottom hold starts at 12 seconds")
	b.advance(48)
	check(b.running and b.elapsed == b.target, "continue the last breath after the timer reaches zero")
	b.advance(5)
	b.stop()
	var saved := Store.read_all("breathing_breaks")
	check(not b.running and saved.size() == 1 and saved[0].seconds == 64 and saved[0].completed, "time is capped at the breath boundary and saved once")
	b.change("hold", -1)
	b.change("box_in", 0)
	b.change("box_out", 99)
	b.change("minutes", 16)
	b.start()
	check(b.steps == [1,0,10,0] and b.target == 900 and b.finish == 902, "zero hold, 1 to 10 seconds, up to 15 minutes")
	b.advance(1)
	check(b.phase == 2 and b.count == 10, "zero hold skips straight to exhale")
	b.advance(10)
	check(b.phase == 0 and b.count == 1, "zero hold skips straight to inhale")
	b.stop()
	b.change("pattern", "Sigh")
	b.change("minutes", 0)
	b.start()
	check(b.steps == [3,1,6] and b.finish == 60, "Sigh ends on an exact cycle without an extra breath")
	b.advance(3)
	check(b.phase == 1 and b.count == 1, "the second inhale lasts one second")
	b.advance(1)
	check(b.phase == 2 and b.count == 6, "six second exhale")
	b.advance(56)
	check(not b.running and b.elapsed == 60, "Sigh finishes on the last exhale")
	var reloaded := Breathing.new()
	check(reloaded.prefs == b.prefs, "independent Box and Sigh settings survive reload")
	Store.set_base_dir(dir + "_second")
	check(Breathing.new().prefs == Breathing.DEFAULTS and Breathing.this_week().is_empty(), "another person gets fresh settings and history")
	Store.set_base_dir(dir)


func _test_week() -> void:
	Store.erase_all()
	for day in ["2025-12-28", "2025-12-29", "2026-01-01", "2026-01-04", "2026-01-05"]:
		Store.append("breathing_breaks", {"day": day, "seconds": 35})
	var rows := Breathing.this_week("2026-01-04")
	check(rows.size() == 3 and rows[0].day == "2026-01-04" and Breathing.duration(Breathing.total(rows)) == "1 min 45 s", "Monday through Sunday across New Year, newest first")
	check(Breathing.total(Breathing.this_week("2026-01-05")) == 35, "a new Monday resets the weekly total")


func _button(page: Node, text: String) -> Button:
	for b in page.find_children("*", "Button", true, false):
		if b.text == text or (b.has_meta("label") and b.get_meta("label").text == text):
			return b
	return null


func _test_ui() -> void:
	var holder := Control.new()
	holder.size = Vector2(720, 1280)
	holder.theme = UIStyle.theme()
	add_child(holder)
	var page = load("res://ui/breathe.tscn").instantiate()
	holder.add_child(page)
	await get_tree().process_frame
	var bar: NavBar = page.find_children("*", "NavBar", true, false)[0]
	check(bar.buttons.keys() == ["home", "profile", "reports", "breathe", "settings"], "Breathe is between Reports and Settings")
	_button(page, "Sigh").pressed.emit()
	var buttons: Array = page.timing.find_children("*", "Button", true, false)
	check(buttons.size() == 6 and buttons[2].disabled and buttons[3].disabled, "the second inhale is fixed")
	buttons[1].pressed.emit()
	check(page.model.prefs.sigh_in == 4, "plus changes the selected pattern")
	buttons[0].pressed.emit()
	_button(page, "Box").pressed.emit()
	check(page.model.prefs.sigh_in == 3 and page.model.prefs.box_in == 4, "minus and switching back preserve the other pattern")
	var screen_on := DisplayServer.screen_is_kept_on()
	_button(page, "Start").pressed.emit()
	page.set_process(false)
	await get_tree().process_frame
	if OS.has_feature("android"):
		check(DisplayServer.screen_is_kept_on(), "Android keeps the screen on during a break")
	check(page.model.running and page.find_children("*", "NavBar", true, false).is_empty(), "Start hides navigation")
	page._process(61)
	await get_tree().process_frame
	check(page.clock.text == "0:00" and page.last.modulate.a == 1 and page.word.text == "Hold", "the last hold shows a finishing cue")
	page._process(3)
	check(page.mode == "end" and DisplayServer.screen_is_kept_on() == screen_on, "end restores the previous screen setting")
	_button(page, "Again").pressed.emit()
	page.set_process(false)
	page._process(7.6)
	page.go_back()
	check(page.mode == "end" and Breathing.total(Breathing.this_week()) == 71, "Again starts fresh and Back saves only elapsed seconds")
	_button(page, "Done").pressed.emit()
	_button(page, "Sigh").pressed.emit()
	_button(page, "Start").pressed.emit()
	page.set_process(false)
	page._process(3.1)
	await get_tree().process_frame
	check(page.word.text == "Breathe in" and page.cue.text.contains("short"), "Sigh prompts the second inhale")
	page.notification(NOTIFICATION_APPLICATION_PAUSED)
	await get_tree().process_frame
	check(page.mode == "end" and Breathing.total(Breathing.this_week()) == 74, "background stops once, with no extra seconds")
	page.queue_free()
	await get_tree().process_frame
	var profile = load("res://ui/profile.tscn").instantiate()
	holder.add_child(profile)
	await get_tree().process_frame
	var labels: Array = profile.find_children("*", "Label", true, false)
	check(labels.any(func(l): return l.text == "1 min 14 s"), "Profile shows this person's total")
	for l in labels:
		if l.text == "Breathe this week":
			l.get_parent().get_parent().pressed.emit()
			break
	await get_tree().process_frame
	var expanded: Array = profile.find_children("*", "Label", true, false)
	check(expanded.any(func(l): return l.text.ends_with("· Sigh") and l.is_visible_in_tree()), "Profile expands to show the individual breaks")
	holder.queue_free()
	await get_tree().process_frame
