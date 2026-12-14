extends Control
## A person's page (13 Dec, people on one phone). People.form.mode:
##   first   a new phone, after Welcome: About you; this first person is the owner
##   add     Add person, from Who's playing (they then play) or Settings > People
##   edit    a person's page from Settings > People: name, age, passcode, delete
##   update  once, for a person moved over from a single-person install: their
##           age (and a name, if they never gave one) and an optional passcode
## Name: required, up to 16 letters, not already on this phone. Age: 6 to 99 in
## years; it goes up by one each year by itself and sets Number Sprint's level.
## Passcode: optional, 4 digits chosen twice on the pad. On a person's page
## passcode changes apply at once; name and age apply on Save.

var mode := "add"
var pid := ""            # the person (edit, update)
var back_path := ""
var opened_by := ""      # who was playing when the page was opened (edit)
var name_edit: LineEdit
var age_edit: LineEdit
var name_err: Label
var age_err: Label
var pass_switch: UISwitch
var pass_sub: Label
var pass_note: Label
var status: Label
var clear_btn: Button
var clear_note: Label
var primary: Button
var draft_code := ""     # first, add, update: the passcode chosen, saved with the person
var overlay: Control
var set_first := ""
var set_pad: PasscodePad
var set_msg: Label
var del_box: VBoxContainer
var del_asking := false


func _ready() -> void:
	var f: Dictionary = People.form
	mode = str(f.get("mode", "add"))
	pid = str(f.get("id", ""))
	back_path = str(f.get("back", ""))
	opened_by = str(f.get("opened_by", ""))
	var col := UI.screen(self, "", 70 if mode == "update" else 30)
	match mode:
		"first":
			_build_first(col)
		"update":
			_build_update(col)
		"edit":
			_build_edit(col)
		_:
			_build_add(col)
	_refresh_names()


# ---------------- the four pages ----------------

func _build_first(col: VBoxContainer) -> void:
	col.add_child(UI.header_row("About you", null, go_back))
	col.add_child(UI.label("Step 2 of 2. You'll be the owner of %s on this phone; up to %d more people can be added later in Settings > People." % [Brand.NAME, People.MAX_PEOPLE - 1], "Muted", true))
	_details_card(col, "Your name", "Your first name", "Your age", "Sets the level of Number Sprint, the maths game.", true)
	_pass_card(col, false, "Optional: 4 digits, asked when choosing you")
	col.add_child(UI.spacer(4))
	primary = UI.primary("Start", _submit)
	col.add_child(primary)


func _build_add(col: VBoxContainer) -> void:
	col.add_child(UI.header_row("Add person", null, go_back))
	col.add_child(UI.label("Person %d of %d on this phone. Their progress is kept apart from everyone else's." % [mini(People.count() + 1, People.MAX_PEOPLE), People.MAX_PEOPLE], "Muted", true))
	_details_card(col, "Name", "First name", "Age", "Sets the level of Number Sprint, the maths game. It goes up by one each year by itself.", true)
	var c := _pass_card(col, false, "")
	pass_note = UI.label("", "Small", true)
	c.add_child(pass_note)
	col.add_child(UI.spacer(4))
	primary = UI.primary("Add person", _submit)
	col.add_child(primary)


func _build_edit(col: VBoxContainer) -> void:
	var nm := People.name_of(pid)
	col.add_child(UI.header_row(nm, null, go_back))
	var top := UI.hbox(14)
	top.add_child(UI.avatar(nm, People.color_of(pid), 56))
	var tv := UI.vbox(2)
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.label("Level %d" % People.level_of(pid), "Subheading"))
	var who := ""
	if _owner_viewing_other():
		who = "Opened by %s, the owner" % People.name_of(opened_by)
	elif People.is_owner(pid):
		who = "Owner"
	if who != "":
		tv.add_child(UI.label(who, "Small"))
	top.add_child(tv)
	col.add_child(top)
	_details_card(col, "Name", "First name", "Age", "Sets the level of Number Sprint, the maths game. It goes up by one each year by itself.", true)
	name_edit.text = nm
	var age := People.age_of(pid)
	age_edit.text = str(age) if age >= 0 else ""
	var c := _pass_card(col, People.has_passcode(pid), "Asked when choosing %s" % nm)
	if _owner_viewing_other():
		clear_btn = UI.secondary("Clear %s's passcode" % nm, _clear_pass, 48)
		c.add_child(clear_btn)
		clear_note = UI.label("Only the owner sees this button: for a forgotten passcode.", "Small", true)
		c.add_child(clear_note)
	status = UI.label("", "Small", true)
	status.add_theme_color_override("font_color", UIStyle.ACCENT)
	status.visible = false
	c.add_child(status)
	_refresh_clear()
	primary = UI.primary("Save", _submit)
	col.add_child(primary)
	del_box = UI.vbox(10)
	col.add_child(del_box)
	_del_idle()


func _build_update(col: VBoxContainer) -> void:
	var nm := People.name_of(pid)
	col.add_child(UI.label("New in " + Brand.NAME, "Eyebrow"))
	col.add_child(UI.label("Up to %d people can now share this phone" % People.MAX_PEOPLE, "Title", true))
	col.add_child(UI.label("Each person gets their own progress. Yours stays as it is, and you are the owner: you add people, can clear a forgotten passcode and erase data.", "Muted", true))
	var ask_name := nm.strip_edges() == ""
	_details_card(col, "Your name", "Your first name", "How old are you, %s?" % nm if not ask_name else "How old are you?", "Sets the level of Number Sprint, the maths game. It goes up by one each year by itself.", ask_name)
	var age := People.age_of(pid)
	if age >= 0:
		age_edit.text = str(age)
	_pass_card(col, People.has_passcode(pid), "Optional: 4 digits, asked when choosing you")
	col.add_child(UI.spacer(4))
	primary = UI.primary("Continue", _submit)
	col.add_child(primary)


# ---------------- parts ----------------

func _details_card(col: VBoxContainer, name_title: String, name_hint: String, age_title: String, age_note: String, ask_name: bool) -> void:
	var c := UI.card(col, "Card", 10)
	if ask_name:
		c.add_child(UI.label(name_title, "Subheading"))
		name_edit = LineEdit.new()
		name_edit.placeholder_text = name_hint
		name_edit.max_length = People.NAME_MAX
		name_edit.custom_minimum_size = Vector2(0, UIStyle.px(54))
		name_edit.text_changed.connect(func(_t): _refresh_names())
		c.add_child(name_edit)
		name_err = UI.error_label()
		c.add_child(name_err)
		c.add_child(UI.spacer(2))
	c.add_child(UI.label(age_title, "Subheading"))
	var r := UI.hbox(12)
	age_edit = LineEdit.new()
	age_edit.placeholder_text = "Age"
	age_edit.max_length = 2
	age_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	age_edit.custom_minimum_size = Vector2(UIStyle.px(96), UIStyle.px(54))
	age_edit.text_changed.connect(_digits_only)
	r.add_child(age_edit)
	var y := UI.label("years", "Muted")
	y.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(y)
	c.add_child(r)
	age_err = UI.error_label()
	c.add_child(age_err)
	c.add_child(UI.label(age_note, "Small", true))


func _pass_card(col: VBoxContainer, on: bool, subtitle: String) -> VBoxContainer:
	var c := UI.card(col, "Card", 8)
	pass_switch = UISwitch.new()
	pass_switch.button_pressed = on
	pass_switch.toggled.connect(_on_pass_toggled)
	var row := UI.list_row("Passcode", subtitle if subtitle != "" else " ", pass_switch)
	pass_sub = row.get_child(0).get_child(1)
	c.add_child(row)
	return c


func _digits_only(t: String) -> void:
	var clean := ""
	for ch in t:
		if ch >= "0" and ch <= "9":
			clean += ch
	if clean != t:
		var caret := age_edit.caret_column
		age_edit.text = clean
		age_edit.caret_column = mini(caret, clean.length())


func _shown_name() -> String:
	if name_edit != null and name_edit.text.strip_edges() != "":
		return name_edit.text.strip_edges()
	return People.name_of(pid)


func _owner_viewing_other() -> bool:
	return opened_by != "" and opened_by != pid and People.is_owner(opened_by)


func _refresh_names() -> void:
	## Add person names the person as their name is typed.
	if mode != "add":
		return
	var nm := _shown_name()
	primary.text = "Add " + nm if nm != "" else "Add person"
	pass_sub.text = "4 digits, asked when choosing %s" % (nm if nm != "" else "them")
	pass_note.text = ("If %s forgets it" % nm if nm != "" else "If they forget it") + ", %s (the owner) can clear it." % People.owner_name()


func _refresh_clear() -> void:
	if clear_btn != null:
		clear_btn.visible = People.has_passcode(pid)
		clear_note.visible = clear_btn.visible


func _status(text: String) -> void:
	if status != null:
		status.text = text
		status.visible = text != ""


func _set_switch(on: bool) -> void:
	pass_switch.set_pressed_no_signal(on)
	pass_switch.queue_redraw()


# ---------------- passcode ----------------

func _on_pass_toggled(on: bool) -> void:
	if on:
		_open_setter()
		return
	if mode == "edit":
		People.set_passcode(pid, "")
		_status("Passcode off.")
		_refresh_clear()
	else:
		draft_code = ""


func _clear_pass() -> void:
	People.set_passcode(pid, "")
	_set_switch(false)
	_status("%s's passcode is cleared." % People.name_of(pid))
	_refresh_clear()


func _open_setter() -> void:
	## Choosing a passcode: on its own page over this one, entered twice.
	get_viewport().gui_release_focus()   # closes the phone's keyboard, which would cover the pad
	set_first = ""
	overlay = Control.new()
	overlay.name = "ChoosePasscode"
	var col := UI.screen(overlay, "", 30)   # anchored before it joins the page, so it fills the screen
	col.add_child(UI.header_row("", null, _cancel_setter))
	var nm := _shown_name()
	col.add_child(UI.avatar(nm, People.color_of(pid) if pid != "" else People.next_color(), 84))
	col.add_child(UI.label(nm if nm != "" else "New person", "Title", false, HORIZONTAL_ALIGNMENT_CENTER))
	set_msg = UI.label("", "Body", true, HORIZONTAL_ALIGNMENT_CENTER)
	col.add_child(set_msg)
	col.add_child(UI.spacer(10))
	set_pad = PasscodePad.new()
	set_pad.entered.connect(_on_set_code)
	col.add_child(set_pad)
	_set_say("Choose a 4-digit passcode", false)
	add_child(overlay)


func _set_say(text: String, error: bool) -> void:
	set_msg.text = text
	set_msg.add_theme_color_override("font_color", UIStyle.ERROR if error else UIStyle.MUTED)


func _on_set_code(code: String) -> void:
	set_pad.clear()
	if set_first == "":
		set_first = code
		_set_say("Enter it again", false)
	elif code == set_first:
		_close_setter()
		if mode == "edit":
			People.set_passcode(pid, code)
			_status("Passcode set.")
			_refresh_clear()
		else:
			draft_code = code
	else:
		set_first = ""
		_set_say("The two didn't match. Choose again.", true)


func _cancel_setter() -> void:
	_close_setter()
	_set_switch(false)


func _close_setter() -> void:
	if overlay != null:
		remove_child(overlay)
		overlay.queue_free()
		overlay = null


# ---------------- save, add, delete ----------------

func _submit() -> void:
	get_viewport().gui_release_focus()   # the keyboard closes, so a message under a field shows
	var nm := name_edit.text.strip_edges() if name_edit != null else People.name_of(pid)
	var ne := People.name_problem(nm, pid) if name_edit != null else ""
	var ae := People.age_problem(age_edit.text)
	if name_err != null:
		UI.set_error(name_err, ne)
	UI.set_error(age_err, ae)
	if ne != "" or ae != "":
		return
	var age := int(age_edit.text)
	match mode:
		"first":
			var id := People.add(nm, age, draft_code)
			People.activate(id)
			UI.go_to(PeopleFlow.HOME)
		"add":
			if not People.can_add():
				UI.set_error(name_err, "%d people are already on this phone." % People.MAX_PEOPLE)
				return
			var id := People.add(nm, age, draft_code)
			if back_path == PeopleFlow.WHO:
				PeopleFlow.play(id)
			else:
				UI.go_to(PeopleFlow.PEOPLE)
		"edit":
			People.update(pid, nm, age)
			UI.go_to(back_path if back_path != "" else PeopleFlow.PEOPLE)
		"update":
			People.update(pid, nm, age)
			if draft_code != "":
				People.set_passcode(pid, draft_code)
			elif not pass_switch.button_pressed and People.has_passcode(pid):
				People.set_passcode(pid, "")
			UI.go_to(PeopleFlow.HOME)


func _clear_del() -> void:
	for ch in del_box.get_children():
		del_box.remove_child(ch)
		ch.queue_free()


func _del_idle() -> void:
	del_asking = false
	_clear_del()
	var b := UI.button("Delete %s and their progress" % People.name_of(pid), "DangerButton", 52, _del_ask)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	del_box.add_child(b)


func _del_ask() -> void:
	del_asking = true
	_clear_del()
	var nm := People.name_of(pid)
	var text := "Delete %s and all their progress on this phone? This cannot be undone." % nm
	if People.is_owner(pid):
		for p in People.list:
			if str(p["id"]) != pid:
				text += " %s becomes the owner." % str(p["name"])
				break
	del_box.add_child(UI.label(text, "Body", true))
	var row := UI.hbox(10)
	row.add_child(UI.secondary("Keep %s" % nm, func(): _del_idle.call_deferred(), 52))
	var go := UI.button("Delete", "DangerButton", 52, _del_now)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	del_box.add_child(row)


func _del_now() -> void:
	People.remove(pid)
	PeopleFlow.after_delete(true)


func go_back() -> void:
	## Back closes the passcode pad or the Delete question first.
	if overlay != null:
		_cancel_setter()
		return
	if del_asking:
		_del_idle()
		return
	match mode:
		"first":
			UI.go_to(PeopleFlow.WELCOME)
		"update":
			BackNav.quit_app()
		_:
			UI.go_to(back_path if back_path != "" else PeopleFlow.PEOPLE)
