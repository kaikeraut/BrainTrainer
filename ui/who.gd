extends Control
## Who's playing (13 Dec, people on one phone): a tile per person with their level
## and a lock when they have a passcode, and Add person while fewer than 4 are here.
## Shown at start when two or more people are here or the only one has a passcode,
## and from Profile > Switch person. Back closes the app at start; after Switch
## person it returns to Profile, still as the person who was playing.


func _ready() -> void:
	var col := UI.screen(self, "", 70)
	col.add_child(UI.label(Brand.NAME, "Eyebrow"))
	col.add_child(UI.label("Who's playing?", "Title", true))
	col.add_child(UI.label("Each person has their own progress. A lock means a passcode.", "Muted", true))
	col.add_child(UI.spacer(6))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", UIStyle.px(14))
	g.add_theme_constant_override("v_separation", UIStyle.px(14))
	col.add_child(g)
	for p in People.list:
		g.add_child(_tile(str(p["id"])))
	if People.can_add():
		g.add_child(_add_tile())


func _card() -> PanelContainer:
	var t := PanelContainer.new()
	t.theme_type_variation = "Card"
	var v := UI.vbox(8)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	t.add_child(v)
	return t


func _tile(id: String) -> Button:
	var t := _card()
	var v: VBoxContainer = t.get_child(0)
	var nm := People.name_of(id)
	var level := People.level_of(id)
	v.add_child(RewardAvatar.new(id, level, 90, ProfilePhoto.for_person(id)))
	v.add_child(UI.label(nm, "Subheading", true, HORIZONTAL_ALIGNMENT_CENTER))
	var r := UI.hbox(6)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UI.label(Levels.caption(level), "Small", true, HORIZONTAL_ALIGNMENT_CENTER))
	if People.has_passcode(id):
		r.add_child(UI.icon("lock", UIStyle.MUTED, 14))
	v.add_child(r)
	var b := UI.tap_area(t, func(): PeopleFlow.choose(id), 178)
	b.name = "Person_" + nm
	return b


func _add_tile() -> Button:
	var t := _card()
	var v: VBoxContainer = t.get_child(0)
	var ring := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_border_width_all(UIStyle.px(2))
	sb.border_color = UIStyle.ACCENT
	sb.set_corner_radius_all(UIStyle.px(32))
	sb.anti_aliasing = true
	ring.add_theme_stylebox_override("panel", sb)
	ring.custom_minimum_size = Vector2(UIStyle.px(64), UIStyle.px(64))
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var plus := UI.label("+", "Title", false, HORIZONTAL_ALIGNMENT_CENTER)
	plus.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plus.add_theme_color_override("font_color", UIStyle.ACCENT)
	plus.add_theme_font_size_override("font_size", UIStyle.px(32))
	ring.add_child(plus)
	v.add_child(ring)
	var l := UI.label("Add person", "Subheading", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", UIStyle.ACCENT)
	v.add_child(l)
	var left := People.MAX_PEOPLE - People.count()
	v.add_child(UI.label("%d place%s left" % [left, "" if left == 1 else "s"], "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	var b := UI.tap_area(t, func(): PeopleFlow.add(PeopleFlow.WHO), 178)
	b.name = "AddPerson"
	return b


func go_back() -> void:
	if People.current_id != "":
		UI.go_to("res://ui/profile.tscn")
	else:
		BackNav.quit_app()
