extends Node
## Autoload "BackNav" (13 Dec decision): Android back (gesture or button) and Esc
## on the desktop go one step back instead of closing the app. The current scene
## decides through its go_back(); a scene without one closes the app.
## project.godot sets application/config/quit_on_go_back = false.
## Leaving the app during a game (Home, app switch, screen off, a call, the shade)
## pauses it the same way: see Session._notification (pause_on_leave).

var assess_from := "res://ui/profile.tscn"   # where Assessments was opened from: Home or Profile
var skill_game_id := ""   # disambiguate games with the same primary skill
var skill_id := ""   # the skill page to show (14 Dec): set by Profile before it opens ui/skill.tscn
var skill_from := "res://ui/profile.tscn"   # where the skill page was opened from: Profile, or Reports' Your skills (round 9)
var home_checkin := {}   # round 10: the check-in answers, kept by Which games? for the way back to Home
var test_mode := false   # tests: count close requests instead of quitting
var pause_on_leave := true   # the screenshot tool turns it off: its window may lose focus
var quit_requests := 0
var _last_frame := -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back.call_deferred()   # not while the notification is still going through the tree: a scene change then fails


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		go_back.call_deferred()


func go_back() -> void:
	var frame := Engine.get_process_frames()
	if frame == _last_frame:
		return   # one gesture, one step
	_last_frame = frame
	var layers := get_tree().get_nodes_in_group("reward_overlay")
	if not layers.is_empty():
		layers.back().queue_free()
		return
	var cs := get_tree().current_scene
	if cs != null and cs.has_method("go_back"):
		cs.go_back()
	else:
		quit_app()


func quit_app() -> void:
	## Home, Welcome and the launch screen: back closes the app, as on most Android apps.
	if test_mode:
		quit_requests += 1
		return
	get_tree().quit()
