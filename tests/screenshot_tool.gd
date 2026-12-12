extends Node
## Dev tool, not a test: renders screens and saves PNGs to user://shots/.
## Run WITHOUT --headless:  godot --path . --resolution 450x800 res://tests/screenshot_tool.tscn
## MG_SHOTS: comma list of ui screen names (main, profile, reports, settings, summary)
## and/or task:<task_id> entries, which start an assessment of that task and capture
## the instructions overlay and the first stimulus with its options. Default: all screens.

func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	var which := OS.get_environment("MG_SHOTS")
	var names: Array = ["main", "profile", "reports", "settings", "summary"] if which == "" else Array(which.split(","))
	for n in names:
		if str(n).begins_with("task:"):
			await _task_shots(str(n).substr(5))
			continue
		var scene: Node = load("res://ui/%s.tscn" % n).instantiate()
		add_child(scene)
		await _settle()
		_save(str(n))
		scene.queue_free()
		await get_tree().process_frame
	get_tree().quit(0)


func _task_shots(task_id: String) -> void:
	Store.set_base_dir("user://shots_tmp")
	Profile.reset_for_test()
	Profile.pending_session = {"mode": "assessment", "task_id": task_id}
	var scene: Node = load("res://ui/session.tscn").instantiate()
	add_child(scene)
	var pres: Node = null
	var t := 0.0
	while pres == null and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		pres = get_tree().get_first_node_in_group("presentation")
	if pres == null:
		print("no presentation for ", task_id)
		scene.queue_free()
		return
	t = 0.0
	while not (pres.overlay and pres.overlay.visible) and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await _settle()
	_save(task_id + "_overlay")
	if pres.overlay and pres.overlay.visible:
		pres.overlay_button.pressed.emit()
	t = 0.0
	while not (pres.has_method("is_accepting") and pres.is_accepting()) and t < 15.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	await get_tree().create_timer(0.15).timeout
	_save(task_id + "_stimulus")
	scene.free()
	for g in ["presentation", "task_runner"]:
		for n in get_tree().get_nodes_in_group(g):
			if is_instance_valid(n):
				n.free()
	await get_tree().process_frame
	await get_tree().process_frame


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout


func _save(name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://shots/%s.png" % name))
