extends Control
## Passcode (13 Dec, people on one phone): four digits on our own pad.
## People.pass_request says why it is asked:
##   choose  the person picked on Who's playing; the right code lets them play
##   open    a person's page in Settings > People: their code, or the owner's
## Five wrong tries in a row lock that person for 30 s. Forgot passcode? says what
## can be done: the owner clears anyone else's; the owner's own cannot be
## recovered, so the only way back in is deleting the owner and their progress.

var req: Dictionary = {}
var who_id := ""          # whose passcode is asked
var pad: PasscodePad
var msg: Label
var forgot_link: Button
var forgot_box: VBoxContainer
var forgot_open := false
var tick: Timer


func _ready() -> void:
	req = People.pass_request
	who_id = str(req.get("id", ""))
	var nm := People.name_of(who_id)
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("", null, go_back))
	col.add_child(UI.avatar(nm, People.color_of(who_id), 84))
	col.add_child(UI.label(nm, "Title", false, HORIZONTAL_ALIGNMENT_CENTER))
	msg = UI.label("", "Body", true, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(msg)
	col.add_child(UI.spacer(10))
	pad = PasscodePad.new()
	pad.entered.connect(_on_code)
	col.add_child(pad)
	col.add_child(UI.spacer(8))
	forgot_link = UI.button("Forgot passcode?", "TextLink", 44, _forgot)
	forgot_link.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(forgot_link)
	forgot_box = UI.vbox(12)
	col.add_child(forgot_box)
	tick = Timer.new()
	tick.wait_time = 1.0
	tick.timeout.connect(_refresh_lock)
	add_child(tick)
	_say_idle()
	_refresh_lock()


func _say(text: String, error: bool) -> void:
	msg.text = text
	msg.add_theme_color_override("font_color", UIStyle.ERROR if error else UIStyle.MUTED)


func _say_idle() -> void:
	var target := str(req.get("target", who_id))
	if str(req.get("purpose", "choose")) == "choose":
		_say("Enter your passcode", false)
	elif who_id == People.current_id:
		_say("Enter your passcode to open %s." % ("your page" if target == who_id else People.name_of(target) + "'s page"), false)
	else:
		_say("Enter %s's passcode." % People.name_of(who_id), false)


func _refresh_lock() -> void:
	var left := People.locked_for(who_id)
	if left > 0:
		pad.set_locked(true)
		_say("Too many tries. Try again in %d s." % left, true)
		if tick.is_stopped():
			tick.start()
	elif pad.locked:
		pad.set_locked(false)
		tick.stop()
		_say_idle()


func _on_code(code: String) -> void:
	var res := People.check_passcode(who_id, code)
	pad.clear()
	match res:
		"ok":
			if str(req.get("purpose", "choose")) == "choose":
				PeopleFlow.play(who_id)
			else:
				PeopleFlow.edit(str(req.get("target", who_id)), People.current_id)
		"locked":
			_refresh_lock()
		_:
			var n := People.tries_left(who_id)
			_say("Wrong passcode. %d %s left." % [n, "try" if n == 1 else "tries"], true)


func _forgot() -> void:
	forgot_open = true
	forgot_link.visible = false
	_clear_forgot()
	var nm := People.name_of(who_id)
	var c := UI.card(forgot_box, "Card", 12)
	if not People.is_owner(who_id):
		c.add_child(UI.label("A passcode can't be shown again: only a scrambled copy is kept. %s, the owner, can clear it: in Settings > People they open %s and tap Clear %s's passcode." % [People.owner_name(), nm, nm], "Body", true))
		return
	c.add_child(UI.label("A passcode can't be recovered: only a scrambled copy is kept, and nothing leaves this phone. The only way back in is to delete %s and all their progress, then add %s again." % [nm, nm], "Body", true))
	var del := UI.button("Delete %s and their progress" % nm, "DangerButton", 52, _delete_ask)
	del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(del)


func _delete_ask() -> void:
	_clear_forgot()
	var nm := People.name_of(who_id)
	var c := UI.card(forgot_box, "Card", 12)
	var next := ""
	for p in People.list:
		if str(p["id"]) != who_id:
			next = str(p["name"])
			break
	var text := "Delete %s and all their progress on this phone? This cannot be undone." % nm
	if next != "":
		text += " %s becomes the owner." % next
	c.add_child(UI.label(text, "Body", true))
	var row := UI.hbox(10)
	row.add_child(UI.secondary("Keep %s" % nm, func(): _forgot.call_deferred(), 52))
	var go := UI.button("Delete", "DangerButton", 52, _delete_now)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	c.add_child(row)


func _delete_now() -> void:
	People.remove(who_id)
	PeopleFlow.after_delete(false)


func _clear_forgot() -> void:
	for ch in forgot_box.get_children():
		forgot_box.remove_child(ch)
		ch.queue_free()


func go_back() -> void:
	## Back first closes the Forgot passcode note, then returns where it was asked from.
	if forgot_open:
		forgot_open = false
		_clear_forgot()
		forgot_link.visible = true
		return
	UI.go_to(str(req.get("back", PeopleFlow.WHO)))
