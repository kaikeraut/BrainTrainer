extends Control
## kind "symbol_code": a legend row at the top mapping stim.legend[i] (symbol)
## to the digit i+1, and one large probe symbol (stim.probe) in the middle.
## Optional stim.prompt. The legend is rebuilt only when stim.legend changes.
## Round 8: stim.preview shows the key alone (no probe), and stim.ring (digits as
## text) puts a blue-green ring round those pairs: a new symbol before the next item.

const LEGEND_BG := Color(0.2, 0.23, 0.3)

var vbox: VBoxContainer
var prompt: Label
var legend_row: HBoxContainer
var probe: Label
var current_legend: Array = []
var cell_styles: Array[StyleBoxFlat] = []


func _ready() -> void:
	if vbox:
		return
	vbox = VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	vbox.add_theme_constant_override("separation", 12)
	add_child(vbox)
	prompt = Label.new()
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_theme_font_size_override("font_size", 26)
	vbox.add_child(prompt)
	var center := CenterContainer.new()
	vbox.add_child(center)
	legend_row = HBoxContainer.new()
	legend_row.add_theme_constant_override("separation", 10)
	center.add_child(legend_row)
	probe = Label.new()
	probe.size_flags_vertical = Control.SIZE_EXPAND_FILL
	probe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	probe.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	probe.add_theme_font_size_override("font_size", 150)
	vbox.add_child(probe)


func set_stimulus(stim: Dictionary) -> void:
	if vbox == null:
		_ready()
	var legend: Array = stim.get("legend", [])
	if legend != current_legend:
		_build_legend(legend)
	var preview := bool(stim.get("preview", false))
	var ring: Array = stim.get("ring", [])
	for i in cell_styles.size():
		var ringed := ring.has(str(i + 1))
		cell_styles[i].border_color = UIStyle.ACCENT
		cell_styles[i].set_border_width_all(3 if ringed else 0)
	probe.text = "" if preview else str(stim.get("probe", ""))
	prompt.text = "" if preview else str(stim.get("prompt", ""))


func _build_legend(legend: Array) -> void:
	for c in legend_row.get_children():
		c.queue_free()
	current_legend = legend.duplicate()
	cell_styles.clear()
	var n := legend.size()
	var cell_w := 96.0 if n <= 6 else 76.0
	for i in n:
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = LEGEND_BG
		sb.set_corner_radius_all(10)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		panel.add_theme_stylebox_override("panel", sb)
		cell_styles.append(sb)
		panel.custom_minimum_size = Vector2(cell_w, 0)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		var sym := Label.new()
		sym.text = str(legend[i])
		sym.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sym.add_theme_font_size_override("font_size", 44)
		col.add_child(sym)
		var digit := Label.new()
		digit.text = str(i + 1)
		digit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		digit.add_theme_font_size_override("font_size", 28)
		digit.add_theme_color_override("font_color", Color(0.96, 0.80, 0.22))
		col.add_child(digit)
		panel.add_child(col)
		legend_row.add_child(panel)
