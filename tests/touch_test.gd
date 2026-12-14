extends Node
## Touch on a phone (13 Dec decision), sent the way Android sends it: screen touch and
## screen drag events through Input, which adds the emulated mouse events (the mouse
## one reaches the page first). Checks: nothing on a scrolling page keeps a drag from
## it; a drag that starts anywhere on a long page moves it; a drag that starts on a
## button moves the page and does not press it; a tap still presses, also with a
## small wobble; a tap that changes page logs no engine error; the instructions page
## before a game lets a drag through as well.
## The driver lives under the root so it survives page changes.
## Run: godot --headless --path . res://tests/touch_test.tscn


func _ready() -> void:
	var driver := TouchDriver.new()
	driver.name = "TouchDriver"
	get_tree().root.add_child.call_deferred(driver)


const ErrorLog = preload("res://tests/error_log.gd")


class TouchDriver extends Node:
	var failures: Array[String] = []
	var errlog := ErrorLog.new()

	func check(cond: bool, msg: String) -> void:
		if not cond:
			failures.append(msg)
			printerr("FAIL: " + msg)
		else:
			print("ok   " + msg)

	func _ready() -> void:
		Store.set_base_dir("user://test_touch_%d" % int(Time.get_unix_time_from_system()))
		Profile.reset_for_test()
		Profile.player["welcomed"] = true
		Profile.save_state()
		OS.add_logger(errlog)
		_run.call_deferred()

	func _frames(n: int = 3) -> void:
		for i in n:
			await get_tree().process_frame

	func _go(path: String) -> Node:
		get_tree().change_scene_to_file(path)
		await _frames(4)
		return get_tree().current_scene

	func _scene() -> String:
		var cs := get_tree().current_scene
		return cs.name if cs else ""

	func _scale() -> float:
		var root := get_tree().root
		return float(root.size.x) / root.get_visible_rect().size.x

	func _send(ev: InputEvent) -> void:
		Input.parse_input_event(ev)
		await get_tree().process_frame

	func _down(p: Vector2) -> void:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = true
		t.position = p * _scale()
		await _send(t)

	func _move(p: Vector2, rel: Vector2) -> void:
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = p * _scale()
		d.relative = rel * _scale()
		d.screen_relative = d.relative
		await _send(d)

	func _up(p: Vector2) -> void:
		var t := InputEventScreenTouch.new()
		t.index = 0
		t.pressed = false
		t.position = p * _scale()
		await _send(t)

	func _drag(p: Vector2, total: float, step: float) -> void:
		## Finger down at p, up the screen by `total` in steps, then lifted.
		await _down(p)
		var pos := p
		var moved := 0.0
		while moved < total:
			pos += Vector2(0, -step)
			moved += step
			await _move(pos, Vector2(0, -step))
		await _up(pos)

	func _settle(s: ScrollContainer) -> void:
		var last := -1
		for i in 120:
			await get_tree().process_frame
			if s.scroll_vertical == last:
				return
			last = s.scroll_vertical

	func _to_top(s: ScrollContainer) -> void:
		s.scroll_vertical = 0
		await _settle(s)
		s.scroll_vertical = 0
		await _frames(2)

	func _scroll(n: Node) -> ScrollContainer:
		var all := n.find_children("*", "ScrollContainer", true, false)
		return all[0] if not all.is_empty() else null

	func _blockers(s: ScrollContainer) -> Array:
		## Visible controls inside a scrolling page that would keep a drag from it.
		var out := []
		for c in s.find_children("*", "Control", true, false):
			var ctl := c as Control
			if ctl is ScrollBar or ctl.get_parent() is ScrollBar:
				continue
			if ctl.is_visible_in_tree() and ctl.mouse_filter == Control.MOUSE_FILTER_STOP:
				out.append(ctl.get_class())
		return out

	func _find_text_button(n: Node, text: String) -> Button:
		for b in n.find_children("*", "Button", true, false):
			var btn := b as Button
			if not btn.is_visible_in_tree():
				continue
			if btn.text == text:
				return btn
			for l in btn.find_children("*", "Label", true, false):
				if (l as Label).text == text:
					return btn
		return null

	func _find_icon_button(n: Node) -> Button:
		for b in n.find_children("*", "Button", true, false):
			if (b as Button).theme_type_variation == "IconButton":
				return b
		return null

	func _run() -> void:
		errlog.take()

		# every page: nothing keeps a drag from the page; a small wobble stays a tap
		for page in ["main", "games", "assess", "profile", "reports", "settings", "about", "welcome", "who", "passcode", "people", "person"]:
			var root := await _go("res://ui/%s.tscn" % page)
			var s := _scroll(root)
			var blockers := _blockers(s)
			check(s.scroll_deadzone == UIStyle.px(8) and blockers.is_empty(), "%s: nothing on the page keeps a drag from it, and a wobble under %d px stays a tap %s" % [page, s.scroll_deadzone, blockers])
		var bar := _scroll(get_tree().current_scene).get_v_scroll_bar()
		check(bar.mouse_filter == Control.MOUSE_FILTER_STOP, "the scroll bar keeps its own drags")

		# a drag from anywhere on a long page moves it
		for page in ["games", "assess"]:
			var root := await _go("res://ui/%s.tscn" % page)
			var nm := String(root.name)
			var s := _scroll(root)
			var room := int(s.get_v_scroll_bar().max_value - s.size.y)
			var r := s.get_global_rect()
			var total := 0
			var ok := 0
			var y := r.position.y + 40.0
			while y < r.end.y - 20.0 and _scene() == nm:
				for fx in [0.1, 0.5, 0.9]:
					if _scene() != nm:
						break
					await _to_top(s)
					await _drag(Vector2(r.position.x + r.size.x * fx, y), 250.0, 25.0)
					total += 1
					if _scene() == nm and s.scroll_vertical > 0:
						ok += 1
				y += 120.0
			check(room > 0 and total > 0 and ok == total and _scene() == nm, "%s: a drag from any of %d spots moves the page (%d did; %d px to scroll)" % [page, total, ok, room])

		# a drag that starts on a button moves the page and does not press it
		var gm := await _go("res://ui/games.tscn")
		var s3 := _scroll(gm)
		var play := _find_text_button(gm, "Play")
		var presses := {"n": 0}
		play.pressed.connect(func(): presses["n"] += 1)
		await _to_top(s3)
		await _drag(play.get_global_rect().get_center(), 40.0, 10.0)
		await _frames(4)
		check(presses["n"] == 0 and _scene() == "Games" and s3.scroll_vertical > 0, "a short drag that starts on Play moves the page and does not start the game")

		# taps still press: the back arrow, then the Games row with a 6 px wobble
		errlog.take()
		var gm4 := await _go("res://ui/games.tscn")
		var ac := _find_icon_button(gm4).get_global_rect().get_center()
		await _down(ac)
		await _up(ac)
		await _frames(4)
		check(_scene() == "Main", "a tap on the back arrow goes Home")
		var home := get_tree().current_scene
		var row := _find_text_button(home, "Games")
		var hs := _scroll(home)
		hs.ensure_control_visible(row)   # on the test's square screen the row can sit below the fold
		await _settle(hs)
		var rect := row.get_global_rect().intersection(hs.get_global_rect())
		var rc := rect.get_center()
		await _down(rc)
		await _move(rc + Vector2(0, -6), Vector2(0, -6))
		await _up(rc + Vector2(0, -6))
		await _frames(4)
		check(_scene() == "Games", "a tap whose finger wobbles 6 px still opens Games")
		var errs := errlog.take()
		check(errs.is_empty(), "page-changing taps log no engine error %s" % [errs])

		# the instructions page before a game lets a drag through as well
		var open := ""
		for spec in Tasks.all():
			if Profile.is_unlocked(spec.id):
				open = spec.id
				break
		Profile.pending_session = {"mode": "free_play", "task_id": open}
		var ses := await _go("res://ui/session.tscn")
		var pres = null
		var t := 0.0
		while t < 10.0:
			var runner = get_tree().get_first_node_in_group("task_runner")
			if runner and runner.presentation.overlay and runner.presentation.overlay.visible:
				pres = runner.presentation
				break
			await get_tree().process_frame
			t += get_process_delta_time()
		var ov: ScrollContainer = _scroll(pres.overlay) if pres else null
		check(ov != null and ov.scroll_deadzone == UIStyle.px(8) and _blockers(ov).is_empty(), "the instructions page before a game lets a drag through too")
		ses.go_back()
		await _frames()
		_find_text_button(ses.back_sheet, "End session").pressed.emit()
		t = 0.0
		while _scene() != "Summary" and t < 5.0:
			await get_tree().process_frame
			t += get_process_delta_time()

		OS.remove_logger(errlog)
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)
