extends Control
## First launch (frame 02): what the app does, as three promises. Shown on a new
## phone; Get started opens About you (13 Dec, step 2 of 2: name, age and an
## optional passcode for the first person, the owner).


func _ready() -> void:
	var col := UI.screen(self, "", 44)
	col.add_child(UI.label("Welcome to " + Brand.NAME, "Eyebrow"))
	col.add_child(UI.label("Ten minutes a day, measured honestly", "Title", true))
	col.add_child(UI.spacer(4))
	_promise(col, "clock", "Short sessions", "Pick 5, 10 or 20 minutes. A session mixes memory, attention, speed and reasoning games, and gets harder or easier as you play.")
	_promise(col, "target", "Your own starting point", "A short assessment in each game sets your starting point. Later assessments compare you with it, never with other people.")
	_promise(col, "shield", "Private by design", "No account. Everything stays on this phone. You can erase it any time in Settings.")
	col.add_child(UI.spacer(8))
	col.add_child(UI.primary("Get started", _done))


func _promise(col: VBoxContainer, kind: String, title: String, text: String) -> void:
	var v := UI.card(col, "Card", 6)
	var row := UI.hbox(14)
	v.add_child(row)
	var badge := PanelContainer.new()
	badge.theme_type_variation = "ChipPanel"
	badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var ic := UI.icon(kind, UIStyle.ACCENT, 22)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_child(ic)
	row.add_child(badge)
	var tv := UI.vbox(4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.label(title, "Subheading", true))
	tv.add_child(UI.label(text, "Muted", true))
	row.add_child(tv)


func _done() -> void:
	People.form = {"mode": "first", "back": PeopleFlow.WELCOME}
	UI.go_to(PeopleFlow.PERSON)


func go_back() -> void:
	BackNav.quit_app()
