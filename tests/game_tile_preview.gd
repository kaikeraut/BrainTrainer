extends Node
## Dev tool, not a test (round 8, 15 Dec): the 14 game pictures and the pages that
## show them, saved as PNGs to compare with build/mockups/r8 (mockups 1 to 3).
## Run WITHOUT --headless: godot --path . res://tests/game_tile_preview.tscn
## MG_OUT: folder for the PNGs (default user://shots); MG_ONLY=tiles stops after
## the pictures. Each page is drawn 720 px wide off screen, as its first screen
## (720 x 1600) and as the whole page. A new player at Levels 1, 9 and 12 in a
## scratch folder; then Profile, a game page, Assessments and Games from a copy of
## user://shots_real (a phone's data), when it is there. The copy is made first, so
## user://shots_real is never changed.

var out_dir := "user://shots"
var stamp := 0
var made: Array[String] = []   # scratch folders, removed at the end


func _ready() -> void:
	BackNav.pause_on_leave = false
	_run.call_deferred()


func _run() -> void:
	stamp = int(Time.get_unix_time_from_system())
	if OS.get_environment("MG_OUT") != "":
		out_dir = OS.get_environment("MG_OUT")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	await _tiles()
	if OS.get_environment("MG_ONLY") == "tiles":
		get_tree().quit(0)
		return
	var scratch :="user://r8b_preview_%d" % stamp
	made.append(scratch)
	Store.set_base_dir(scratch)
	Profile.reset_for_test()
	for lv in [1, 9, 12]:
		_set_level(lv)
		await _page("games_l%d" % lv, "res://ui/games.tscn")
	_set_level(9)
	await _page("assess_l9", "res://ui/assess.tscn")
	await _page("profile_l9", "res://ui/profile.tscn")
	BackNav.skill_id = "1.5.1"
	await _page("skill_l9_inhibitory", "res://ui/skill.tscn")
	await _real()
	Store.set_base_dir("")
	for d in made:
		_remove_dir(d)
	get_tree().quit(0)


func _set_level(lv: int) -> void:
	Profile.progression["level"] = lv
	Profile.progression["xp"] = (lv - 1) * 500


func _tiles() -> void:
	## Every picture at 64, 48 and 40 (and at 40 faded) on a card, plus big ones.
	var root := PanelContainer.new()
	root.theme_type_variation = "Screen"
	root.size = Vector2(720, 100)
	var col := UI.vbox(14)
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, UIStyle.px(12))
	m.add_child(col)
	root.add_child(m)
	var ids: Array = Tasks.all().map(func(s): return s.id)
	for spec in [[64, false], [48, false], [40, false], [40, true]]:
		col.add_child(UI.label("%d px%s" % [spec[0], ", faded" if spec[1] else ""], "Eyebrow"))
		var card := UI.card(col, "Card", 8)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", UIStyle.px(8))
		flow.add_theme_constant_override("v_separation", UIStyle.px(8))
		card.add_child(flow)
		for id in ids:
			flow.add_child(GameTile.make(str(id), float(spec[0]), bool(spec[1])))
	col.add_child(UI.label("big (120 px), in manifest order", "Eyebrow"))
	var big := HFlowContainer.new()
	big.add_theme_constant_override("h_separation", UIStyle.px(8))
	big.add_theme_constant_override("v_separation", UIStyle.px(8))
	col.add_child(big)
	for id in ids:
		big.add_child(GameTile.make(str(id), 120.0))
	await _shoot("tiles", root, false)
	await _clip()


func _clip() -> void:
	## A faded tile draws through a CanvasGroup: check a scroll area still cuts it
	## off at its edge (the red must show above and below the grey box only).
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 300)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var bg := ColorRect.new()
	bg.color = Color(0.5, 0.1, 0.1)
	bg.size = Vector2(400, 300)
	vp.add_child(bg)
	var sc := ScrollContainer.new()
	sc.position = Vector2(50, 100)
	sc.size = Vector2(300, 100)
	vp.add_child(sc)
	var col := VBoxContainer.new()
	sc.add_child(col)
	for i in 8:
		var row := HBoxContainer.new()
		row.add_child(GameTile.make("spatial_span", 40, true))
		row.add_child(GameTile.make("stroop_gonogo", 40))
		col.add_child(row)
	await _settle()
	sc.scroll_vertical = 37
	await _settle()
	_save(vp, "clip")
	vp.queue_free()


func _page(name: String, path: String) -> void:
	var scene: Control = load(path).instantiate()
	await _shoot(name, scene, true)


func _shoot(name: String, scene: Control, first_screen: bool) -> void:
	## Draws scene 720 px wide off screen; saves the first screen (720 x 1600)
	## when asked, then the whole page.
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 1600)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	scene.theme = UIStyle.theme()
	vp.add_child(scene)
	await _settle()
	if first_screen:
		_save(vp, name)
	var h := int(scene.get_combined_minimum_size().y)
	var scrolls := scene.find_children("*", "ScrollContainer", true, false)
	if not scrolls.is_empty():
		var sc: ScrollContainer = scrolls[0]
		h = int(sc.get_child(0).get_combined_minimum_size().y) + int(scene.size.y - sc.size.y)
	vp.size = Vector2i(720, maxi(h, 400))
	if not first_screen:
		scene.size = Vector2(720, vp.size.y)
	await _settle()
	_save(vp, name + "_all" if first_screen else name)
	vp.queue_free()
	await get_tree().process_frame


func _real() -> void:
	if not DirAccess.dir_exists_absolute("user://shots_real"):
		print("real: no copy in user://shots_real")
		return
	var root := "user://r8b_real_%d" % stamp
	var root_before := People.root
	made.append(root)
	_copy_dir("user://shots_real", root)
	People.set_root(root)
	if People.list.is_empty():
		print("real: no people in the copy")
		People.set_root(root_before)
		return
	People.activate(str(People.list[0]["id"]))
	await _page("real_profile", "res://ui/profile.tscn")
	BackNav.skill_id = "1.5.1"
	await _page("real_skill_inhibitory", "res://ui/skill.tscn")
	BackNav.skill_id = "1.1.4.1"   # a locked skill's page (Grid Recall)
	await _page("real_skill_locked", "res://ui/skill.tscn")
	await _page("real_assess", "res://ui/assess.tscn")
	await _page("real_games", "res://ui/games.tscn")
	People.deactivate()
	People.set_root(root_before)


func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(to))
	var d := DirAccess.open(from)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.copy_absolute(from + "/" + f, to + "/" + f)
	for sub in d.get_directories():
		_copy_dir(from + "/" + sub, to + "/" + sub)


func _remove_dir(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	for f in d.get_files():
		d.remove(f)
	for sub in d.get_directories():
		_remove_dir(path + "/" + sub)
	DirAccess.remove_absolute(path)


func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout


func _save(vp: SubViewport, name: String) -> void:
	var img := vp.get_texture().get_image()
	var p := "%s/r8B_%s.png" % [out_dir, name]
	img.save_png(p)
	print("saved ", ProjectSettings.globalize_path(p), " ", img.get_size())
