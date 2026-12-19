class_name NavBar
extends PanelContainer
## Bottom tab bar (decided 12 Dec): Home, Profile, Reports, Breathe, Settings. Each tab is
## its own scene; the session is a modal flow and never shows this bar.

const TABS := [
	["home", "Home", "res://ui/main.tscn"],
	["profile", "Profile", "res://ui/profile.tscn"],
	["reports", "Reports", "res://ui/reports.tscn"],
	["breathe", "Breathe", "res://ui/breathe.tscn"],
	["settings", "Settings", "res://ui/settings.tscn"],
]

var buttons: Dictionary = {}


func _init(active: String = "home") -> void:
	theme_type_variation = "NavPanel"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	for t in TABS:
		var on: bool = t[0] == active
		var col := UIStyle.ACCENT if on else UIStyle.MUTED
		var b := Button.new()
		b.theme_type_variation = "NavButton"
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, UIStyle.px(62))
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", UIStyle.px(3))
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := UIIcon.new(str(t[0]), col, UIStyle.px(24))
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		var l := Label.new()
		l.text = str(t[1])
		l.theme_type_variation = "Tiny"
		l.add_theme_color_override("font_color", col)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l)
		b.add_child(v)
		var path: String = t[2]
		if not on:
			b.pressed.connect(func(): UI.go_to(path))
		row.add_child(b)
		buttons[t[0]] = b
