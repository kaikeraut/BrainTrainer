extends Node
## Dev tool, not a test (round 8, 15 Dec): renders every how-to-play card of the
## named games to PNG, in the game screen's page area under a copy of the
## session's top bar, as a player sees them. Drawn off screen at an exact size,
## whatever the window's size.
## Run WITHOUT --headless:
##   godot --path . res://tests/howto_preview.tscn
## MG_HOWTO: comma list of game ids (default: all 14, from tasks/manifest.json).
## MG_HOWTO_STEPS: Dual N-Back's steps for the cards (default 2).
## MG_HOWTO_AGAIN=1: shown again from "How to play" (with Skip), not the first time.
## MG_HOWTO_SIZE: the screen in design pixels (default 720x1600, a 20:9 phone;
## 720x1280 is a 16:9 one).
## MG_HOWTO_OUT: folder for the PNGs (default user://shots/howto).
## Files: <out>/<game id>_<card 1-4>.png, "_s<steps>" added when MG_HOWTO_STEPS is
## set, "_again" with MG_HOWTO_AGAIN and "_<height>" when the height is not 1600.

func _ready() -> void:
	BackNav.pause_on_leave = false   # the window losing focus must not pause anything
	_run.call_deferred()


func _run() -> void:
	var out := OS.get_environment("MG_HOWTO_OUT")
	if out == "":
		out = "user://shots/howto"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out))
	var which := OS.get_environment("MG_HOWTO")
	var ids: Array = []
	if which == "":
		var manifest = JSON.parse_string(FileAccess.get_file_as_string("res://tasks/manifest.json"))
		ids = manifest.get("tasks", []) if manifest is Dictionary else []
	else:
		for s in which.split(","):
			if s.strip_edges() != "":
				ids.append(s.strip_edges())
	var steps_env := OS.get_environment("MG_HOWTO_STEPS")
	var ctx := {"steps": int(steps_env)} if steps_env != "" else {}
	var again := OS.get_environment("MG_HOWTO_AGAIN") == "1"
	var size := Vector2i(720, 1600)
	var size_env := OS.get_environment("MG_HOWTO_SIZE").split("x")
	if size_env.size() == 2 and int(size_env[0]) > 0 and int(size_env[1]) > 0:
		size = Vector2i(int(size_env[0]), int(size_env[1]))
	var suffix := ("_s" + steps_env if steps_env != "" else "") + ("_again" if again else "") + ("" if size.y == 1600 else "_%d" % size.y)

	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var page := _session_page()
	page["root"].theme = UIStyle.theme()
	vp.add_child(page["root"])
	var host: Control = page["host"]
	for id in ids:
		var cards := HowToCards.new(str(id), ctx, not again)
		host.add_child(cards)
		for i in HowToCards.CARDS:
			await _settle()
			_save(vp, "%s/%s_%d%s.png" % [out, id, i + 1, suffix])
			var over := int(cards._scroll.get_child(0).get_combined_minimum_size().y - cards._scroll.size.y)
			if over > 0:
				print("  scrolls: +%d px (page area %d px tall)" % [over, int(host.size.y)])
			if i < HowToCards.CARDS - 1:
				cards._next.pressed.emit()
		cards.queue_free()
		await get_tree().process_frame
	if page["session"]:
		page["session"].free()
	get_tree().quit(0)


func _session_page() -> Dictionary:
	## The session screen without a session: its top bar ("Game 1 of 3", 3:40,
	## Difficulty 42%) built by ui/session.gd itself, and the page area under it.
	var root := PanelContainer.new()
	root.theme_type_variation = "Screen"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var col := UI.vbox(0)
	root.add_child(col)
	var sess = load("res://ui/session.gd").new()
	if sess.has_method("_build_hud"):
		col.add_child(sess._build_hud())
		sess.title_label.text = "Game 1 of 3"
		for i in 3:
			var seg := ColorRect.new()
			seg.custom_minimum_size = Vector2(UIStyle.px(28), UIStyle.px(4))
			seg.color = UIStyle.ACCENT if i < 1 else UIStyle.BORDER
			sess.task_strip.add_child(seg)
		sess.time_label.text = "3:40"
		sess.diff_row.visible = true
		sess.diff_value.text = "42%"
		sess.diff_bar.set_value(0.42)
	else:
		col.add_child(UI.spacer(110))
		sess.free()
		sess = null
	var host := Control.new()
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(host)
	return {"root": root, "host": host, "session": sess}


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout


func _save(vp: SubViewport, path: String) -> void:
	var img := vp.get_texture().get_image()
	img.save_png(path)
	print("saved ", ProjectSettings.globalize_path(path), " ", img.get_size())
