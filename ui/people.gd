extends Control
## Settings > People (13 Dec, people on one phone): everyone on this phone with
## their age, level and passcode, Add person while fewer than 4 are here. A row
## opens that person's page after their passcode, or the owner's (PeopleFlow).


func _ready() -> void:
	var col := UI.screen(self, "", 30)
	col.add_child(UI.header_row("People", null, go_back))
	col.add_child(UI.label("Up to %d people can use %s on this phone. Each has their own progress, settings and an optional passcode." % [People.MAX_PEOPLE, Brand.NAME], "Muted", true))
	if People.count() > 0:
		var c := UI.card(col, "Card", 0)
		var first := true
		for p in People.list:
			if not first:
				c.add_child(UI.divider())
			first = false
			c.add_child(_row(str(p["id"])))
	if People.can_add():
		var add := UI.secondary("Add person", func(): PeopleFlow.add(PeopleFlow.PEOPLE))
		col.add_child(add)
	col.add_child(UI.label("%d of %d people" % [People.count(), People.MAX_PEOPLE], "Small", false, HORIZONTAL_ALIGNMENT_CENTER))


func _row(id: String) -> Button:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", UIStyle.px(10))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(10))
	var r := UI.hbox(14)
	m.add_child(r)
	var nm := People.name_of(id)
	r.add_child(UI.avatar(nm, People.color_of(id), 44))
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(UI.label(nm if nm != "" else "No name yet", "Subheading", true))
	var bits: Array = []
	if People.is_owner(id):
		bits.append("Owner")
	var age := People.age_of(id)
	bits.append("%d years" % age if age >= 0 else "age not set")
	bits.append("Level %d" % People.level_of(id))
	if People.has_passcode(id):
		bits.append("Passcode on")
	v.add_child(UI.label(" · ".join(bits), "Small", true))
	r.add_child(v)
	r.add_child(UI.icon("chevron", UIStyle.MUTED, 18))
	var b := UI.tap_area(m, func(): PeopleFlow.open_page(id), 64)
	b.name = "Row_" + nm
	return b


func go_back() -> void:
	UI.go_to("res://ui/settings.tscn")
