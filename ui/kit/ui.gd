class_name UI
extends RefCounted
## Builders for the components listed in the design review (section 3): buttons,
## chips, cards, stat tiles, bars, banners, list rows, switches, segmented
## controls and the screen scaffold with the bottom tab bar. Every size is in
## mockup pixels; UIStyle.px() converts to the 720 px viewport.


static var _go_frame := -1
static var came_from := ""   # round 8 (15 Dec): the page the last change left, so a session left before its first answer goes back there


static func go_to(path: String) -> void:
	## Every page change goes through here (13 Dec). On Android the end of a tap
	## reaches Godot after the button has already reacted to it, so changing the page
	## at once left that last touch for a page already gone, and Godot logged an error
	## on every page change. The change now waits until the tap has been handled (end
	## of this frame). One change per frame: a second request in the same frame is dropped.
	var frame := Engine.get_process_frames()
	if frame == _go_frame:
		return
	_go_frame = frame
	var cs := (Engine.get_main_loop() as SceneTree).current_scene
	came_from = cs.scene_file_path if cs != null else ""
	(Engine.get_main_loop() as SceneTree).change_scene_to_file.call_deferred(path)


static func clock_text(seconds: float) -> String:
	## A clock's time, "1:30" (whole seconds rounded up, so it reads 0:00 only at the end).
	var t := maxi(0, int(ceil(seconds)))
	return "%d:%02d" % [t / 60, t % 60]


static func label(text: String, variation: String = "Body", wrap: bool = false, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	l.horizontal_alignment = align
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = UIStyle.px(40)
	return l


static func vbox(sep: float = 12.0) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", UIStyle.px(sep))
	return b


static func hbox(sep: float = 10.0) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", UIStyle.px(sep))
	return b


static func spacer(h: float = 8.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, UIStyle.px(h))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func expander() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func centered_icon(kind: String, color: Color, size: float) -> CenterContainer:
	## An icon at its own size, centred in whatever it fills (icon buttons).
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(UIIcon.new(kind, color, UIStyle.px(size)))
	return c


static func icon(kind: String, color: Color = UIStyle.TEXT, size: float = 24.0) -> UIIcon:
	var i := UIIcon.new(kind, color, UIStyle.px(size))
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


static func button(text: String, variation: String = "", height: float = 48.0, cb: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	if variation != "":
		b.theme_type_variation = variation
	b.custom_minimum_size = Vector2(0, UIStyle.px(height))
	b.focus_mode = Control.FOCUS_NONE
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func primary(text: String, cb: Callable = Callable(), icon_kind: String = "") -> Button:
	var b := button(text, "PrimaryButton", 56, cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", UIStyle.px(17))
	if icon_kind != "":
		_with_icon(b, icon_kind, UIStyle.ON_ACCENT)
	return b


static func secondary(text: String, cb: Callable = Callable(), height: float = 52.0) -> Button:
	var b := button(text, "", height, cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


static func _with_icon(b: Button, kind: String, color: Color) -> void:
	## Icon left of the label, the pair centred in the button.
	var text := b.text
	b.text = ""
	var row := hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := icon(kind, color, 18)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(ic)
	var l := label(text, "Subheading")
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(l)
	b.add_child(row)
	b.set_meta("label", l)


static func chip(text: String, height: float = 44.0) -> Button:
	var b := button(text, "Chip", height)
	b.toggle_mode = true
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


static func segmented(labels: Array, selected: int, cb: Callable, height: float = 44.0, disabled: Array = []) -> HBoxContainer:
	## Exclusive chips; cb(index) on change. Indexes in `disabled` cannot be picked.
	var row := hbox(8)
	var group := ButtonGroup.new()
	for i in labels.size():
		var b := chip(str(labels[i]), height)
		b.button_group = group
		b.button_pressed = i == selected
		b.disabled = disabled.has(i)
		var idx := i
		b.pressed.connect(func(): cb.call(idx))
		row.add_child(b)
	return row


static func card(parent: Control, variation: String = "Card", sep: float = 10.0) -> VBoxContainer:
	## Adds a card to parent and returns its content column.
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := vbox(sep)
	p.add_child(v)
	return v


static func stat_tile(value: String, caption: String, color: Color = UIStyle.TEXT) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Tile"
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := vbox(2)
	p.add_child(v)
	var a := label(value, "StatValue", false, HORIZONTAL_ALIGNMENT_CENTER)
	a.add_theme_color_override("font_color", color)
	v.add_child(a)
	v.add_child(label(caption, "Small", false, HORIZONTAL_ALIGNMENT_CENTER))
	return p


static func bar(value: float, color: Color = UIStyle.ACCENT, height: float = 8.0) -> UIBar:
	return UIBar.new(value, color, height)


static func banner(parent: Control, icon_kind: String, text: String, action_text: String = "", cb: Callable = Callable(), warm: bool = true) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "BannerWarm" if warm else "BannerCool"
	parent.add_child(p)
	var row := hbox(12)
	p.add_child(row)
	row.add_child(icon(icon_kind, UIStyle.PROGRESS if warm else UIStyle.ACCENT, 22))
	var l := label(text, "Body", true)
	row.add_child(l)
	if action_text != "":
		var b := button(action_text, "Chip", 40, cb)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size.x = UIStyle.px(76)
		row.add_child(b)
	return p


static func list_row(title: String, subtitle: String, trailing: Control = null) -> HBoxContainer:
	var row := hbox(12)
	var col := vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(label(title, "Subheading", true))
	if subtitle != "":
		col.add_child(label(subtitle, "Muted", true))
	row.add_child(col)
	if trailing:
		trailing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(trailing)
	return row


static func switch_row(text: String, on: bool, cb: Callable, subtitle: String = "") -> HBoxContainer:
	var sw := UISwitch.new()
	sw.button_pressed = on
	sw.toggled.connect(cb)
	return list_row(text, subtitle, sw)


static func nav_row(title: String, subtitle: String, cb: Callable) -> Button:
	## A tappable list row with a chevron (Settings > About).
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, UIStyle.px(52))
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	var row := list_row(title, subtitle, icon("chevron", UIStyle.MUTED, 18))
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in row.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	# 16 Dec: a Button doesn't grow with what's inside it, so a line that wraps ran
	# over the card's edge (Home's Games card); the row's height now sets the button's
	var fit := func():
		b.custom_minimum_size.y = maxf(UIStyle.px(52), row.get_combined_minimum_size().y)
	row.minimum_size_changed.connect(fit)
	b.resized.connect(fit)
	b.pressed.connect(cb)
	return b


static func avatar(name: String, color: Color, size: float = 56.0) -> PanelContainer:
	## A person's initial on their colour (13 Dec, people on one phone).
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(UIStyle.px(size) / 2.0))
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(UIStyle.px(size), UIStyle.px(size))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n := name.strip_edges()
	var l := label(n.substr(0, 1).to_upper() if n != "" else "?", "Title", false, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", UIStyle.GROUND)
	l.add_theme_font_size_override("font_size", UIStyle.px(size * 0.46))
	p.add_child(l)
	return p


static func tap_area(content: Control, cb: Callable, min_h: float = 52.0) -> Button:
	## A tappable area that grows with what it holds (people rows and tiles). Like
	## nav_row it has no look of its own, so nothing stays lit after a tap.
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, UIStyle.px(min_h))
	for st in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in content.find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(content)
	var floor_h := UIStyle.px(min_h)
	content.minimum_size_changed.connect(func(): b.custom_minimum_size.y = maxf(floor_h, content.get_combined_minimum_size().y))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b


static func error_label() -> Label:
	## A red line under a field; hidden while empty.
	var l := label("", "Small", true)
	l.add_theme_color_override("font_color", UIStyle.ERROR)
	l.visible = false
	return l


static func set_error(l: Label, text: String) -> void:
	l.text = text
	l.visible = text != ""


static func divider() -> Control:
	var c := ColorRect.new()
	c.color = UIStyle.BORDER
	c.custom_minimum_size = Vector2(0, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# Remember list positions for this app run, separately for each player and game.
static var _positions := {}


static func _remember_position(scroll: ScrollContainer, key: String) -> void:
	_positions[key] = scroll.scroll_vertical


static func _restore_position(scroll: ScrollContainer, offset: int) -> void:
	# Wait for wrapped labels and the scroll range to finish layout.
	var tree := scroll.get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(scroll) and scroll.is_inside_tree() and scroll.scroll_vertical == 0:
		scroll.scroll_vertical = offset


static func screen(root: Control, tab: String = "", top_pad: float = 24.0) -> VBoxContainer:
	## Full-screen scaffold: dark ground, a scrolling column with 20 px side padding
	## and, for the main screens, the bottom tab bar. Returns the column.
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := PanelContainer.new()
	bg.theme_type_variation = "Screen"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var outer := vbox(0)
	bg.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var page := root.scene_file_path.get_file().get_basename()
	if page in ["games", "reports", "profile", "skill", "assess", "settings", "choose_games", "which_games", "main"]:
		var key := str(Profile.player.get("id", "")) + "/" + page
		if page == "skill":
			key += "/" + BackNav.skill_game_id + "/" + BackNav.skill_id
		scroll.tree_exiting.connect(_remember_position.bind(scroll, key), CONNECT_ONE_SHOT)
		if _positions.get(key, 0) > 0:
			_restore_position(scroll, int(_positions[key]))
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", UIStyle.px(20))
	m.add_theme_constant_override("margin_right", UIStyle.px(20))
	m.add_theme_constant_override("margin_top", UIStyle.px(top_pad))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(24))
	scroll.add_child(m)
	var col := vbox(14)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(col)
	if tab != "":
		outer.add_child(NavBar.new(tab))
	return col


static func header_row(title_text: String, trailing: Control = null, back_cb: Callable = Callable()) -> HBoxContainer:
	var row := hbox(12)
	if back_cb.is_valid():
		var b := button("", "IconButton", 44, back_cb)
		b.custom_minimum_size = Vector2(UIStyle.px(44), UIStyle.px(44))
		b.add_child(centered_icon("back", UIStyle.TEXT, 20))
		row.add_child(b)
	var t := label(title_text, "Title", true)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(t)
	if trailing:
		trailing.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(trailing)
	return row
