extends Node
## Exercise progression, the old save format, individual portraits and the actual screens.

const ErrorLog = preload("res://tests/error_log.gd")
var failures := 0


func check(ok: bool, message: String) -> void:
	if ok:
		print("ok   " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var log := ErrorLog.new()
	OS.add_logger(log)
	_test_levels()
	People.set_root("user://test_levels_" + Store.uuid())
	var mira := People.add("Mira", 32)
	var arun := People.add("Arun", 27)
	People.activate(mira)
	_test_migration(mira, arun)
	await _test_photos(mira, arun)
	await _test_screens()
	var folder := People.dir_of(mira)
	People.remove(mira)
	check(not DirAccess.dir_exists_absolute(folder), "deleting a person removes their photo with the folder")
	People.erase_all()
	var errors := log.take()
	OS.remove_logger(log)
	check(errors.is_empty(), "no script or engine errors " + str(errors))
	print("ALL PASSED" if failures == 0 else "%d FAILURES" % failures)
	get_tree().quit(0 if failures == 0 else 1)


func _test_levels() -> void:
	var p := {"xp": 0, "level": 1, "level_xp": 0}
	var totals := {5: 2000, 10: 5750, 15: 10750, 20: 15750, 35: 38250, 50: 68250, 60: 93250, 61: 95750}
	for lv in totals:
		Levels.award(p, totals[lv] - p.xp - 1)
		check(p.level == lv - 1 and p.level_xp == Levels.cost(lv - 1) - 1, "one point short of level %d" % lv)
		Levels.award(p, 1)
		check(p.level == lv and p.level_xp == 0 and p.xp == totals[lv], "exact threshold for level %d" % lv)
	check(Levels.title(55) == "Master" and Levels.next_level(55) == 60 and Levels.next_level(100) == 0 and Levels.title(100) == "Legend", "Master until 60, Legend thereafter")
	check(Achievements.RULES.size() == 10, "ten original achievements")
	var old := {"xp": 2499, "level": 5}
	Levels.migrate(old)
	check(old.level_xp == 748.5, "old 499/500 progress retains its half point")
	Levels.award(old, 2)
	check(old.level == 6 and old.level_xp == 0.5, "fraction carries across a threshold")
	for i in Levels.MILESTONES.size():
		var avatar := RewardAvatar.new("", Levels.MILESTONES[i], 88, null)
		check((avatar.frame == null) if i == 0 else avatar.frame.resource_path.ends_with("/%s.svg" % Levels.TITLES[i].to_lower()), "frame for " + Levels.TITLES[i])
		avatar.free()


func _test_migration(mira: String, arun: String) -> void:
	Profile.progression = {"xp": 7300, "level": 15, "streak_days": 7, "achievements": [{"id": "first_session"}]}
	Profile.save_state()
	People.activate(arun)
	check(Profile.level() == 1 and Profile.progression.level_xp == 0, "fresh profile starts empty")
	People.activate(mira)
	var p := Profile.progression
	check(Profile.level() == 15 and p.xp == 7300 and p.level_xp == 600 and Profile.is_unlocked("reading"), "old level, lifetime points, percent and Reading survive")
	check(p.streak_days == 7 and p.achievements[0].id == "first_session", "streak and achievements survive")
	Profile.add_points(450)
	Profile.reload()
	check(Profile.level() == 16 and Profile.progression.xp == 7750 and Profile.progression.level_xp == 50, "awards and reload do not recalculate a migrated level")
	check(People.level_of(arun) == 1, "other person's progress untouched")


func _test_photos(mira: String, arun: String) -> void:
	var image := Image.create_empty(720, 600, false, Image.FORMAT_RGB8)
	image.fill(Color.DARK_BLUE)
	image.fill_rect(Rect2i(0, 0, 60, 600), Color.ORANGE)
	var path := People.root + "/picker-result"
	image.save_png(path)
	var editor = await _page("photo")
	editor._selected(path)
	var photo: ProfilePhoto = editor.preview.photo
	check(photo != null and photo.pixels.get_size() == Vector2i(512, 512) and photo.pixels.get_pixel(0, 0).b > 0.3, "extensionless selection is centre-cropped and downscaled")
	editor.zoom.value = 1.75
	editor._rotate()
	check(ProfilePhoto.for_person(mira) == null, "editing is a draft")
	check(ProfilePhoto.save(mira, photo) and ProfilePhoto.for_person(mira).zoom == 1.75, "save and reload zoom")
	editor.zoom.value = 2.0
	check(ProfilePhoto.save(mira, photo) and ProfilePhoto.for_person(mira).zoom == 2.0, "replacing a photo overwrites the previous copy")
	editor._set_photo(null)
	check(ProfilePhoto.for_person(mira) != null and not editor.remove_button.visible, "removal can be cancelled")
	check(not ProfilePhoto.save(arun, photo) and ProfilePhoto.for_person(arun) == null, "a photo cannot cross profiles")
	check(ProfilePhoto.save(mira, null) and ProfilePhoto.for_person(mira) == null, "remove restores the initial")
	image.save_jpg(path)
	editor._selected(path)
	check(editor.preview.photo != null, "JPEG selection")
	image.save_webp(path)
	editor._set_photo(null)
	editor._selected(path)
	check(editor.preview.photo != null and ProfilePhoto.save(mira, editor.preview.photo), "WebP selection")
	editor._selected(People.root + "/people.json")
	check(editor.error.visible and editor.preview.photo != null, "invalid selection leaves prior draft intact")
	editor.queue_free()


func _page(scene: String) -> Node:
	var page: Node = load("res://ui/%s.tscn" % scene).instantiate()
	add_child(page)
	for i in 4:
		await get_tree().process_frame
	return page


func _contains(page: Node, text: String) -> bool:
	for label in page.find_children("*", "Label", true, false):
		if label.text == text:
			return true
	return false


func _test_screens() -> void:
	Profile.progression = {"level": 14, "xp": 6900, "level_xp": 800}
	Profile.add_points(300)
	Profile.last_session_summary = {"prior_level": 14, "points": 300, "new_unlocks": ["reading"]}
	for scene in ["main", "profile", "who", "summary"]:
		var page := await _page(scene)
		var avatars := page.find_children("*", "RewardAvatar", true, false)
		check(_contains(page, "Pathfinder · Level 15") and not avatars.is_empty() and avatars[0].photo != null, scene + " shows the new title and photo")
		if scene != "who":
			check(_contains(page, "900 XP to level 16") and _contains(page, "100 / 1,000 XP"), scene + " uses the same XP bar")
		if scene == "profile":
			check(_contains(page, "Next: Ranger at level 20"), "next reward on Profile")
		if scene == "summary":
			check(_contains(page, "New look: Pathfinder"), "crossing a milestone celebrates the new look")
		page.queue_free()
	Profile.last_session_summary = {"prior_level": 15}
	var again := await _page("summary")
	check(not _contains(again, "New look: Pathfinder") and _contains(again, "Next: Ranger at level 20"), "next target without a repeated celebration")
	again.queue_free()
	Profile.add_points(900)
	var ordinary := await _page("summary")
	check(_contains(ordinary, "Level 16 reached") and not _contains(ordinary, "New look: Pathfinder"), "ordinary level-up keeps the current frame")
	ordinary.queue_free()
	Profile.progression = {"level": 61, "xp": 95750, "level_xp": 0}
	var legend := await _page("profile")
	check(_contains(legend, "Legend · Level 61") and _contains(legend, "2,500 XP to level 62") and _contains(legend, "Legend is the final look. You can keep gaining levels."), "Legend continues without another frame")
	legend.queue_free()
