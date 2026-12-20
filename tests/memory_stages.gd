extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var rng := RandomNumberGenerator.new()
	var errors := 0
	for id in ["shown_picture"]:
		var spec = root.get_node("Tasks").get_spec(id)
		for stage in range(1, 10 if id == "shown_picture" else 7):
			var gen = load("res://engine/generators/%s.gd" % spec.generator_type())
			var stim: Dictionary = gen.generate({"stage":stage}, {}, rng, {})
			if id == "missing_picture":
				if stim.tiles.filter(func(x): return not stim.shown.has(x)).size() != 1:
					errors += 1
			var p = load(spec.default_presentation().scene).instantiate()
			root.add_child(p)
			p.theme = UIStyle.theme()
			p.setup(spec,{})
			await p.present(stim, {"stage":stage})
			await process_frame
			await process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://build/%s-%d-study.png" % [id,stage])
			if id == "shown_picture":
				p.ready_button.pressed.emit()
				p.advance_clock(0.5)
			else:
				p._show_grid()
			await process_frame
			if id == "shown_picture":
				if p.ready_button.visible or p.board.get_child_count() != stim.tiles.size():
					errors += 1
			elif p.memory_row.visible or p.cards.size() != stim.tiles.size():
				errors += 1
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://build/%s-%d-answer.png" % [id,stage])
			p.queue_free()
			await process_frame
	print("STAGES PASSED" if errors == 0 else "FAIL stages")
	quit(errors)
