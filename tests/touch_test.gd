extends Node
## Touch on a phone (13 Dec decision), sent the way Android sends it: screen touch and
## screen drag events through Input, which adds the emulated mouse events (the mouse
## one reaches the page first). Checks: nothing on a scrolling page keeps a drag from
## it; a drag that starts anywhere on a long page moves it; a drag that starts on a
## button moves the page and does not press it; a tap still presses, also with a
## small wobble; a tap that changes page logs no engine error; the instructions page
## before a game lets a drag through as well. Round 8 (15 Dec): Choose games scrolls by a
## drag from anywhere, like Games, a drag never ticks a game, and a tap on a row does.
## The driver lives under the root so it survives page changes.
## Run: godot --headless --path . res://tests/touch_test.tscn


func _ready() -> void:
	HowToCards.auto = false   # round 8: this test presses through the rules page itself; howto_test checks the cards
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

	func _finger(p: Vector2, idx: int, down: bool) -> void:
		var t := InputEventScreenTouch.new()
		t.index = idx
		t.pressed = down
		t.position = p * _scale()
		await _send(t)

	func _answer_taps() -> void:
		## Round 8 (15 Dec, point 9): an answer counts when the finger touches, with any
		## finger, and only once; the grid ignores a second tap on the same square.
		await _go("res://ui/about.tscn")
		var host := Control.new()
		host.set_anchors_preset(Control.PRESET_FULL_RECT)
		get_tree().current_scene.add_child(host)
		# a choice answers at touch-down, before the finger lifts
		var cc: Node = load("res://presentations/choice_card.tscn").instantiate()
		host.add_child(cc)
		cc.setup(Tasks.get_spec("choice_reaction"), {})
		var box := {}
		var ask := func(p: Node, w: Dictionary) -> void: box["r"] = await p.open_input(w)
		ask.call(cc, {"timeout_ms": 4000, "options": ["red", "blue"]})
		await _frames(3)
		var rc: Vector2 = cc.buttons["red"].get_global_rect().get_center()
		await _finger(rc, 0, true)
		await _frames(1)
		check(box.has("r") and box["r"]["items"] == ["red"] and not box["r"]["timed_out"], "a choice answers when the finger touches, before it lifts %s" % [box.get("r", {})])
		await _finger(rc, 0, false)
		cc.queue_free()
		# a second finger counts too (Dual N-Back: one finger on Place, one on Colour)
		var ks: Node = load("res://presentations/keyset_stream.tscn").instantiate()
		host.add_child(ks)
		ks.setup(Tasks.get_spec("dual_nback"), {})
		box.clear()
		ask.call(ks, {"timeout_ms": 4000, "options": ["position_match", "color_match"]})
		await _frames(3)
		var p1: Vector2 = ks.buttons["position_match"].get_global_rect().get_center()
		var p2: Vector2 = ks.buttons["color_match"].get_global_rect().get_center()
		await _finger(p1, 0, true)
		await _finger(p2, 1, true)
		await _frames(1)
		var items: Array = box.get("r", {}).get("items", [])
		check(items.size() == 2 and items.has("position_match") and items.has("color_match"), "a second finger on another key counts as well %s" % [items])
		await _finger(p2, 1, false)
		await _finger(p1, 0, false)
		# round 8 (mockups 6 and 7): after a mistake the right button lights up green and
		# a wrong tap shows red; the 9 squares stay when the coloured square goes
		ks.view.show_stimulus({"kind": "nback", "position": 4, "color_index": 1})
		ks.show_feedback({"correct": false, "expected": ["position_match"], "response": ["color_match"], "kind": "correctness"}, "training")
		var sb_pos: StyleBoxFlat = ks.styles["position_match"]
		var sb_col: StyleBoxFlat = ks.styles["color_match"]
		check(sb_pos.border_color == UIStyle.SUCCESS and sb_col.border_color == UIStyle.ERROR and ks._fb_label.text == "Not quite", "a wrong tap: the right button lights up green, the tapped one red, chip Not quite")
		var rend: Control = ks.view._renderer
		check(rend.visible and int(rend.pos) == -1, "the 9 squares stay on screen when the coloured square goes")
		await _frames(30)
		ks.show_feedback({"correct": false, "expected": ["position_match", "color_match"], "response": ["position_match"], "kind": "correctness"}, "training")
		check(sb_pos.border_color == UIStyle.SUCCESS and sb_col.border_color == UIStyle.SUCCESS and ks._fb_label.text == "Not quite", "part right: both right buttons light up green, chip Not quite")
		await _frames(30)
		ks.show_feedback({"correct": false, "expected": ["color_match"], "response": [], "kind": "correctness"}, "training")
		check(sb_col.border_color == UIStyle.SUCCESS and sb_pos.border_color == UIStyle.BORDER and ks._fb_label.text == "Missed", "a miss: the button to tap lights up, chip Missed")
		await _frames(30)
		ks.queue_free()
		# the grid: a repeat tap on a square is ignored
		for pat in [true, false]:
			var gr: Node = load("res://presentations/spatial_span/grid_classic.tscn").instantiate()
			host.add_child(gr)
			gr.setup(Tasks.get_spec("grid_recall" if pat else "spatial_span"), {})
			gr._build_grid(3)
			gr.pattern = pat
			box.clear()
			ask.call(gr, {"timeout_ms": 3000, "item_count": 3, "open_after_ms": 0})
			await _frames(3)
			for cell in ([4, 4, 1, 4, 7] if pat else [4, 4, 1, 4]):
				var c: Vector2 = gr.buttons[cell].get_global_rect().get_center()
				await _finger(c, 0, true)
				await _finger(c, 0, false)
			await _frames(1)
			var want := [4, 1, 7] if pat else [4, 1, 4]
			var got: Array = box.get("r", {}).get("items", [])
			var game := "Grid Recall" if pat else "Spatial Span"
			check(got == want, "%s: a second tap on the same square is ignored (got %s)" % [game, got])
			# round 8 (16 Dec): pressed squares stay lit; Spatial Span adds one small circle per press
			var lit_ok := true
			for i in 9:
				lit_ok = lit_ok and gr.styles[i].bg_color == (gr.TAP if want.has(i) else gr.IDLE)
			var counts: Array = gr.dots.map(func(d): return d.count)
			check(lit_ok, "%s: every pressed square stays lit until the answer is done" % game)
			if pat:
				check(counts.all(func(n): return n == 0), "Grid Recall: no circles on pressed squares (%s)" % [counts])
			else:
				check(counts[4] == 2 and counts[1] == 1 and counts.reduce(func(a, n): return a + n, 0) == 3, "Spatial Span: one circle per press, 2 on the square pressed twice (%s)" % [counts])
			# a wrong answer: all the right squares light up at once; Spatial Span numbers them
			var right := [4, 1, 8] if pat else [4, 2, 4]
			gr.show_feedback({"correct": false, "expected": right, "response": want, "kind": "correct_answer"}, "training")
			await get_tree().create_timer(0.8).timeout
			var shown := true
			for i in 9:
				shown = shown and gr.styles[i].bg_color == (gr.LIT if right.has(i) else gr.IDLE)
			var texts: Array = gr.buttons.map(func(b): return b.text)
			check(shown, "%s: after a wrong answer all the right squares light up together" % game)
			if pat:
				check(texts.all(func(t): return t == ""), "Grid Recall: the right squares have no numbers (%s)" % [texts])
			else:
				check(texts[4] == "1, 3" and texts[2] == "2" and texts.count("") == 7, "Spatial Span: each right square shows its place, 1, 3 on the one that came twice (%s)" % [texts])
			check(gr.dots.all(func(d): return d.count == 0), "%s: the circles go when the right answer shows" % game)
			await get_tree().create_timer(1.6).timeout
			var cleared: bool = gr.styles.all(func(sb): return sb.bg_color == gr.IDLE) and gr.buttons.all(func(b): return b.text == "")
			check(cleared, "%s: then the grid is clear again" % game)
			gr.queue_free()
		await _new_look_screens(host)
		host.queue_free()
		await _frames(2)

	func _card(host: Control, id: String) -> Node:
		var c: Node = load("res://presentations/choice_card.tscn").instantiate()
		host.add_child(c)
		var s: TaskSpec = Tasks.get_spec(id)
		c.setup(s, s.default_presentation().get("params", {}))
		return c

	func _new_look_screens(host: Control) -> void:
		## Round 8 (15 Dec, mockups 8 and 9): a change you can see shows on its own for
		## about 1.5 s before the next item; all five pauses run side by side here.
		var crs: TaskSpec = Tasks.get_spec("choice_reaction")
		var cr := _card(host, "choice_reaction")
		cr._build_options(["red", "green"], {}, {})
		var stc := {"kind": "blob", "options": ["red", "green", "blue"]}
		cr.show_new_look(stc, TaskRunner.new_look(crs, crs.default_presentation()["params"]["option_labels"], {"alternatives": 2}, {"alternatives": 3}, {"options": ["red", "green"]}, stc))
		var sys: TaskSpec = Tasks.get_spec("symbol_coding")
		var sy := _card(host, "symbol_coding")
		sy._build_options(["1", "2", "3", "4", "5"], {}, {})
		var st6 := {"kind": "symbol_code", "legend": ["⌂", "∆", "◊", "⊕", "⌘", "♪"], "probe": "◊", "prompt": "Which digit?", "options": ["1", "2", "3", "4", "5", "6"]}
		sy.show_new_look(st6, TaskRunner.new_look(sys, {}, {"key_size": 5}, {"key_size": 6}, {"options": ["1", "2", "3", "4", "5"]}, st6))
		var fas: TaskSpec = Tasks.get_spec("flanker_search")
		var fa := _card(host, "flanker_search")
		var stf := {"kind": "arrows", "direction": "left", "flanker_direction": "right", "left_flankers": 2, "right_flankers": 2, "options": ["left", "right"], "prompt": "Which way?"}
		fa.show_new_look(stf, TaskRunner.new_look(fas, {}, {"flankers": 2}, {"flankers": 4}, {"options": ["left", "right"]}, stf))
		var nss: TaskSpec = Tasks.get_spec("number_sprint")
		var ns := _card(host, "number_sprint")
		ns._build_options(["11", "12", "13", "22"], {}, {})
		var stn := {"kind": "text", "text": "14 - 6", "options": ["8", "9", "7", "18"]}
		ns.show_new_look(stn, TaskRunner.new_look(nss, {}, {"operations": 1}, {"operations": 2}, {"options": ["11", "12", "13", "22"]}, stn))
		var gl: Node = load("res://presentations/spatial_span/grid_classic.tscn").instantiate()
		host.add_child(gl)
		var gls: TaskSpec = Tasks.get_spec("spatial_span")
		gl.setup(gls, {})
		gl._build_grid(3)
		gl.show_new_look({"grid": 4}, TaskRunner.new_look(gls, {}, {"grid": 3}, {"grid": 4}, {}, {}))
		await _frames(3)
		check(cr.buttons.size() == 3 and (cr.styles["blue"] as StyleBoxFlat).border_color == UIStyle.ACCENT and cr.fb_chip.visible and cr._fb_label.text == "New colour: BLUE" and cr._fb_icon.visible and cr._fb_icon.kind == "dot", "Choice Reaction: the new colour comes first, ringed, with New colour: BLUE and a blue dot")
		var key: Control = sy.view._renderer
		check(sy.buttons.size() == 6 and (sy.styles["6"] as StyleBoxFlat).border_color == UIStyle.ACCENT and key.probe.text == "" and key.cell_styles.size() == 6 and key.cell_styles[5].border_width_left == 3 and key.cell_styles[0].border_width_left == 0 and sy._fb_label.text == "New symbol: ♪ = 6" and not sy._fb_icon.visible, "Symbol Coding: the new pair and its button come first, ringed, with New symbol: ♪ = 6")
		var row: Control = fa.view._renderer
		check(row.visible and row.preview and row.left_n + 1 + row.right_n == 5 and row.prompt.text == "" and fa._fb_label.text == "Longer rows: 5 arrows", "Flanker: 5 grey dots where the arrows will go, with Longer rows: 5 arrows")
		check(ns.current_options == ["11", "12", "13", "22"] and ns._fb_label.text == "New: take-away sums", "Number Sprint: the words only; the next answers don't show early")
		check(gl.grid_n == 4 and gl.buttons.size() == 16 and gl.status.text == "Bigger grid: 4 by 4", "Spatial Span: the bigger grid comes first, with Bigger grid: 4 by 4")
		await get_tree().create_timer(PresentationBase.NEW_LOOK_S + 0.25).timeout
		check(not cr.fb_chip.visible and (cr.styles["blue"] as StyleBoxFlat).border_color != UIStyle.ACCENT and not sy.fb_chip.visible and gl.status.text == "", "after about 1.5 s the words and rings go by themselves")
		sy.view.show_stimulus(st6)
		check(key.probe.text == "◊" and key.cell_styles[5].border_width_left == 0, "Symbol Coding: then the symbol comes, without the ring")
		for n in [cr, sy, fa, ns, gl]:
			n.queue_free()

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
		for page in ["main", "games", "assess", "profile", "reports", "settings", "about", "welcome", "who", "passcode", "people", "person", "choose_games", "which_games"]:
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

		# round 8, 15 Dec: Choose games, with every game open so the list is long
		var lv := int(Profile.progression["level"])
		Profile.progression["level"] = 12
		var cg := await _go("res://ui/choose_games.tscn")
		var cs := _scroll(cg)
		var croom := int(cs.get_v_scroll_bar().max_value - cs.size.y)
		var cr := cs.get_global_rect()
		var ctotal := 0
		var cok := 0
		var cy := cr.position.y + 40.0
		while cy < cr.end.y - 20.0 and _scene() == "ChooseGames":
			for fx in [0.1, 0.5, 0.9]:
				await _to_top(cs)
				await _drag(Vector2(cr.position.x + cr.size.x * fx, cy), 250.0, 25.0)
				ctotal += 1
				if _scene() == "ChooseGames" and cs.scroll_vertical > 0:
					cok += 1
			cy += 120.0
		check(croom > 0 and ctotal > 0 and cok == ctotal and _scene() == "ChooseGames", "choose games: a drag from any of %d spots moves the page (%d did; %d px to scroll)" % [ctotal, cok, croom])
		check(cg.picked.is_empty(), "choose games: a drag over the rows ticks no game (%s)" % [cg.picked])
		for id in ["spatial_span", "number_sprint"]:
			var crow: Button = cg.find_child("Row_" + id, true, false)
			cs.ensure_control_visible(crow)
			await _settle(cs)
			var cc := crow.get_global_rect().intersection(cs.get_global_rect()).get_center()
			await _down(cc)
			await _move(cc + Vector2(0, -6), Vector2(0, -6))
			await _up(cc + Vector2(0, -6))
			await _frames(2)
		check(cg.picked == ["spatial_span", "number_sprint"] and cg.used_label.text == "3 of 5 min used", "choose games: a tap on a row ticks the game, also with a 6 px wobble (%s)" % [cg.picked])
		cg._toggle("stroop_gonogo")
		var grey: Button = cg.find_child("Row_choice_reaction", true, false)
		cs.ensure_control_visible(grey)
		await _settle(cs)
		var gc := grey.get_global_rect().intersection(cs.get_global_rect()).get_center()
		await _down(gc)
		await _up(gc)
		await _frames(2)
		check(grey.disabled and not cg.picked.has("choice_reaction"), "choose games: a tap on a grey row ticks nothing")
		var srow: Button = cg.find_child("Row_spatial_span", true, false)
		cs.ensure_control_visible(srow)
		await _settle(cs)
		var sc := srow.get_global_rect().intersection(cs.get_global_rect()).get_center()
		await _down(sc)
		await _up(sc)
		await _frames(2)
		check(not cg.picked.has("spatial_span") and not grey.disabled, "choose games: a second tap unticks it, and the grey row can be picked again")
		Profile.progression["level"] = lv
		Profile.player["game_picks"] = []
		Profile.player["games_mode"] = "auto"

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

		await _answer_taps()

		OS.remove_logger(errlog)
		print("")
		if failures.is_empty():
			print("ALL PASSED")
			get_tree().quit(0)
		else:
			printerr("%d FAILURES" % failures.size())
			get_tree().quit(1)
