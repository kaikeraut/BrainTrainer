extends Control
## First launch (frame 02): what the app does, as three promises, and an optional
## name. Shown once; Get started goes Home.

var name_edit: LineEdit


func _ready() -> void:
	var col := UI.screen(self, "", 44)
	col.add_child(UI.label("Welcome to " + Brand.NAME, "Eyebrow"))
	col.add_child(UI.label("Ten minutes a day, measured honestly", "Title", true))
	col.add_child(UI.spacer(4))
	_promise(col, "clock", "Short sessions", "Pick 5, 10 or 20 minutes. A session mixes memory, attention, speed and reasoning tasks and adapts to you.")
	_promise(col, "target", "Your own baseline", "Short assessments set a baseline per skill. Progress is measured against you, never against other people.")
	_promise(col, "shield", "Private by design", "No account. Everything stays on this phone. You can erase it any time in Settings.")
	col.add_child(UI.spacer(6))
	col.add_child(UI.label("What should we call you? (optional)", "Muted"))
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "Your first name"
	name_edit.text = str(Profile.player.get("display_name", ""))
	name_edit.max_length = 24
	name_edit.custom_minimum_size = Vector2(0, UIStyle.px(54))
	col.add_child(name_edit)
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
	Profile.player["display_name"] = name_edit.text.strip_edges()
	Profile.player["welcomed"] = true
	Profile.save_state()
	UI.go_to("res://ui/main.tscn")


func go_back() -> void:
	BackNav.quit_app()
