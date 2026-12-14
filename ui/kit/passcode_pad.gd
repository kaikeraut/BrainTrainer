class_name PasscodePad
extends VBoxContainer
## Four dots and a number pad (13 Dec, people on one phone). Emits entered(code)
## once four digits are in; the page decides what they mean and calls clear().
## Our own pad, not the phone keyboard: big keys, no suggestions, nothing kept.
## On the desktop the number keys and Backspace work too.

signal entered(code: String)

const LENGTH := 4

var code := ""
var dots: Array[Panel] = []
var keys: Array[Button] = []
var locked := false


func _init() -> void:
	add_theme_constant_override("separation", UIStyle.px(26))
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", UIStyle.px(20))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in LENGTH:
		var d := Panel.new()
		d.custom_minimum_size = Vector2(UIStyle.px(18), UIStyle.px(18))
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.append(d)
		row.add_child(d)
	add_child(row)
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", UIStyle.px(16))
	g.add_theme_constant_override("v_separation", UIStyle.px(12))
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for k in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "del"]:
		if k == "":
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(UIStyle.px(86), UIStyle.px(62))
			gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.add_child(gap)
			continue
		var b := UI.button("Delete" if k == "del" else k, "", 62)
		b.custom_minimum_size = Vector2(UIStyle.px(86), UIStyle.px(62))
		b.add_theme_font_size_override("font_size", UIStyle.px(16 if k == "del" else 26))
		var key: String = k
		b.pressed.connect(func(): press(key))
		keys.append(b)
		g.add_child(b)
	add_child(g)
	_paint()


func _ready() -> void:
	# a key looks pressed only while it is held: on a phone the pointer stays where
	# the finger lifted, so a hover look would keep the last key lit
	for b in keys:
		b.add_theme_stylebox_override("hover", b.get_theme_stylebox("normal"))
		b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("pressed"))


func press(k: String) -> void:
	if locked:
		return
	if k == "del":
		code = code.substr(0, maxi(0, code.length() - 1))
	elif code.length() < LENGTH and k.length() == 1 and k.is_valid_int():
		code += k
	_paint()
	if code.length() == LENGTH:
		entered.emit(code)


func clear() -> void:
	code = ""
	_paint()


func set_locked(on: bool) -> void:
	locked = on
	for b in keys:
		b.disabled = on
	if on:
		clear()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var kc := (event as InputEventKey).keycode
	if kc >= KEY_0 and kc <= KEY_9:
		press(str(kc - KEY_0))
		get_viewport().set_input_as_handled()
	elif kc >= KEY_KP_0 and kc <= KEY_KP_9:
		press(str(kc - KEY_KP_0))
		get_viewport().set_input_as_handled()
	elif kc == KEY_BACKSPACE:
		press("del")
		get_viewport().set_input_as_handled()


func _paint() -> void:
	for i in dots.size():
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(UIStyle.px(9))
		sb.anti_aliasing = true
		if i < code.length():
			sb.bg_color = UIStyle.ACCENT
		else:
			sb.bg_color = Color(0, 0, 0, 0)
			sb.set_border_width_all(UIStyle.px(2))
			sb.border_color = UIStyle.MUTED
		dots[i].add_theme_stylebox_override("panel", sb)
