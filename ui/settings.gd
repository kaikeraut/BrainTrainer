extends Control
## Settings (frame 12; F12.2): people, display, session and data groups, About,
## then the version. Erasing needs a second tap on the same screen. Text size and
## the colour-blind palette were removed on 13 Dec (user decision).
## 13 Dec (people on one phone): every setting here is the person playing's own;
## People opens the list; only the owner can erase everyone's data.

var erase_box: VBoxContainer
var erase_asking := false


func _ready() -> void:
	var col := UI.screen(self, "settings", 30)
	col.add_child(UI.label("Settings", "Title"))

	var pc := UI.card(col, "Card", 4)
	pc.add_child(UI.nav_row("People", "%d of %d people · add, edit or remove" % [People.count(), People.MAX_PEOPLE], func(): UI.go_to(PeopleFlow.PEOPLE)))

	col.add_child(UI.label("Display", "Eyebrow"))
	var d := UI.card(col, "Card", 14)
	d.add_child(UI.switch_row("Reduce motion and flashing", bool(Settings.get_value("reduced_motion")), func(on): Settings.set_value("reduced_motion", on)))
	d.add_child(UI.switch_row("Left-handed layout", Settings.left_handed(), func(on): Settings.set_value("handedness", "left" if on else "right")))

	col.add_child(UI.label("Session", "Eyebrow"))
	var s := UI.card(col, "Card", 14)
	s.add_child(UI.switch_row("Feedback sounds", bool(Settings.get_value("sound")), func(on): Settings.set_value("sound", on)))

	col.add_child(UI.label("Your data", "Eyebrow"))
	var dc := UI.card(col, "Card", 12)
	dc.add_child(UI.label("Everything is stored on this phone, each person in their own folder. Nothing is uploaded.", "Body", true))
	dc.add_child(UI.label(Store.abs_path(), "Tiny", true))
	erase_box = UI.vbox(10)
	dc.add_child(erase_box)
	_erase_idle()

	var ac := UI.card(col, "Card", 4)
	ac.add_child(UI.nav_row("About", "Avadhan, version and developer", func(): UI.go_to("res://ui/about.tscn")))

	col.add_child(UI.spacer(4))
	col.add_child(UI.label("%s %s" % [Brand.NAME, Brand.version()], "Small", false, HORIZONTAL_ALIGNMENT_CENTER))


func _clear_erase() -> void:
	for c in erase_box.get_children():
		erase_box.remove_child(c)
		c.queue_free()


func _erase_idle() -> void:
	erase_asking = false
	_clear_erase()
	if not People.is_owner():
		erase_box.add_child(UI.label("Only %s, the owner, can erase everyone's data. You can delete your own progress in People." % People.owner_name(), "Small", true))
		return
	var b := UI.button("Erase all data", "DangerButton", 52, _erase_ask)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	erase_box.add_child(b)


func _erase_ask() -> void:
	erase_asking = true
	_clear_erase()
	erase_box.add_child(UI.label("Erase every person on this phone, with all their sessions, assessments and settings? This cannot be undone.", "Body", true))
	var row := UI.hbox(10)
	var keep := UI.secondary("Keep my data", func(): _erase_idle.call_deferred(), 52)
	row.add_child(keep)
	var go := UI.button("Erase", "DangerButton", 52, _erase_now)
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(go)
	erase_box.add_child(row)


func _erase_now() -> void:
	People.erase_all()
	UI.go_to("res://ui/launch.tscn")


func go_back() -> void:
	## Back first cancels an open "Erase all data?" question, then goes Home (13 Dec).
	if erase_asking:
		_erase_idle()
	else:
		UI.go_to("res://ui/main.tscn")
