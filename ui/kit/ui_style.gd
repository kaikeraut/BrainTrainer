class_name UIStyle
extends RefCounted
## Avadhan design tokens (design review, section 3) and the one Theme every screen
## uses. Sizes are written in mockup pixels (390 px wide phone) and scaled to the
## 720 px design viewport with px(). Dark theme only (decided 12 Dec).

const SCALE := 720.0 / 390.0

const GROUND := Color("#0E1320")
const SURFACE := Color("#171E2E")
const SURFACE_HI := Color("#1F2840")
const BORDER := Color("#2A3550")
const TEXT := Color("#EEF2F8")
const MUTED := Color("#9AA6BF")
const FAINT := Color("#6F7C96")
const ACCENT := Color("#5EEAD4")
const ACCENT_DIM := Color("#123B3A")
const ACCENT_MID := Color("#2E7A72")   # the start of a difficulty bar (mockup 7)
const ACCENT_SOFT := Color("#9FD9CF")   # 16 Dec: a muted line on a teal card (Home's Games card)
const ON_ACCENT := Color("#06302B")
const PROGRESS := Color("#F5B454")
const PROGRESS_DIM := Color("#3B2A12")
const ERROR := Color("#F47174")
const ERROR_DIM := Color("#3A1A20")
const SUCCESS := Color("#7ED99A")
const NIGHT := Color("#121634")

## Round 10 (16 Dec, user decision): each game's picture takes the colour of its skill
## group, wherever it shows. The colours only group the games: their names and
## pictures tell them apart. Keys are the group names in data/skill_texts.json.
const GROUP_COLOR := {
	"Memory": Color("#C26AE0"),
	"Attention": Color("#2BB0D6"),
	"Processing Speed": Color("#C9A227"),
	"Executive Function": Color("#E76624"),
	"Reasoning": Color("#5B6FF0"),
	"Language": Color("#58D8C0"),
	"Visuospatial Ability": Color("#1F9E6E"),
	"Numerical Ability": Color("#F08CB4"),
}

static var _theme: Theme
static var _bold: FontVariation
static var _regular: FontVariation


static func px(v: float) -> int:
	return int(round(v * SCALE))


static func bold_font() -> Font:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = ThemeDB.fallback_font
		_bold.variation_embolden = 0.7
	return _bold


static func regular_font() -> Font:
	if _regular == null:
		_regular = FontVariation.new()
		_regular.base_font = ThemeDB.fallback_font
		_regular.variation_embolden = -0.15
	return _regular


static func box(bg: Color, radius: float, border := Color(0, 0, 0, 0), border_w := 0, pad_h := 0.0, pad_v := 0.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(px(radius))
	if border_w > 0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	sb.content_margin_left = px(pad_h)
	sb.content_margin_right = px(pad_h)
	sb.content_margin_top = px(pad_v)
	sb.content_margin_bottom = px(pad_v)
	sb.anti_aliasing = true
	sb.corner_detail = 10
	return sb


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = regular_font()
	t.default_font_size = px(15)

	# ---- labels ----
	t.set_color("font_color", "Label", TEXT)
	_label_var(t, "Title", px(30), TEXT, true)
	_label_var(t, "Heading", px(20), TEXT, true)
	_label_var(t, "Subheading", px(17), TEXT, true)
	_label_var(t, "Eyebrow", px(12), ACCENT, true)
	_label_var(t, "Body", px(15), TEXT, false)
	_label_var(t, "Muted", px(14), MUTED, false)
	_label_var(t, "Small", px(13), MUTED, false)
	_label_var(t, "Tiny", px(11), FAINT, false)
	_label_var(t, "BigNumber", px(34), TEXT, true)
	_label_var(t, "StatValue", px(26), TEXT, true)
	_label_var(t, "Stimulus", px(72), TEXT, true)

	# ---- buttons ----
	_button_styles(t, "Button", SURFACE, SURFACE_HI, BORDER, TEXT, 16)
	t.set_font_size("font_size", "Button", px(16))
	t.set_font("font", "Button", bold_font())
	_button_var(t, "PrimaryButton", ACCENT, ACCENT.darkened(0.12), ACCENT, ON_ACCENT, 16)
	_button_var(t, "GhostButton", Color(0, 0, 0, 0), SURFACE, BORDER, MUTED, 16)
	_button_var(t, "OptionTile", SURFACE, SURFACE_HI, BORDER, TEXT, 18)
	_button_var(t, "IconButton", SURFACE, SURFACE_HI, BORDER, TEXT, 22)
	_button_var(t, "NavButton", Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), MUTED, 12)
	_button_var(t, "TextLink", Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0), ACCENT, 12)
	_button_var(t, "DangerButton", ERROR_DIM, ERROR_DIM.lightened(0.08), ERROR, ERROR, 16)
	# chips are toggle buttons: pressed = selected
	t.set_type_variation("Chip", "Button")
	var chip_n := box(SURFACE, 999, BORDER, 2, 14, 8)
	var chip_on := box(ACCENT_DIM, 999, ACCENT, 2, 14, 8)
	for st in ["normal", "hover", "focus", "disabled"]:
		t.set_stylebox(st, "Chip", chip_n)
	for st in ["pressed", "hover_pressed"]:
		t.set_stylebox(st, "Chip", chip_on)
	t.set_color("font_color", "Chip", MUTED)
	t.set_color("font_hover_color", "Chip", TEXT)
	t.set_color("font_pressed_color", "Chip", ACCENT)
	t.set_color("font_hover_pressed_color", "Chip", ACCENT)
	t.set_color("font_focus_color", "Chip", MUTED)
	t.set_color("font_disabled_color", "Chip", FAINT)
	t.set_font_size("font_size", "Chip", px(15))

	# ---- panels ----
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	_panel_var(t, "Card", box(SURFACE, 16, BORDER, 2, 16, 16))
	_panel_var(t, "CardTight", box(SURFACE, 14, BORDER, 2, 12, 10))
	_panel_var(t, "CardTeal", box(ACCENT_DIM, 16, ACCENT_MID, 2, 16, 16))   # 16 Dec: Home's Games card
	_panel_var(t, "CardTip", box(SURFACE, 16, ACCENT, 2, 16, 14))   # 17 Dec (v2 item 1): Home's tip of the day
	_panel_var(t, "Tile", box(SURFACE, 16, BORDER, 2, 8, 14))
	_panel_var(t, "Pill", box(SURFACE_HI, 999, BORDER, 2, 10, 5))
	_panel_var(t, "BannerWarm", box(PROGRESS_DIM, 16, PROGRESS.darkened(0.35), 2, 14, 12))
	_panel_var(t, "BannerCool", box(ACCENT_DIM, 16, ACCENT.darkened(0.45), 2, 14, 12))
	_panel_var(t, "ChipPanel", box(ACCENT_DIM, 999, ACCENT.darkened(0.45), 2, 10, 5))
	var sheet := box(SURFACE, 24, BORDER, 2, 20, 18)
	sheet.corner_radius_bottom_left = 0
	sheet.corner_radius_bottom_right = 0
	_panel_var(t, "Sheet", sheet)
	var nav := box(Color("#121927"), 0, BORDER, 0, 8, 6)
	nav.border_width_top = 2
	nav.border_color = BORDER
	_panel_var(t, "NavPanel", nav)
	_panel_var(t, "Screen", box(GROUND, 0))
	_panel_var(t, "Scrim", box(Color(0.02, 0.03, 0.06, 0.72), 0))

	# ---- inputs ----
	var le := box(SURFACE, 14, BORDER, 2, 14, 12)
	var le_focus := box(SURFACE, 14, ACCENT, 2, 14, 12)
	t.set_stylebox("normal", "LineEdit", le)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_stylebox("read_only", "LineEdit", le)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("font_placeholder_color", "LineEdit", FAINT)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", ACCENT_DIM)
	t.set_font_size("font_size", "LineEdit", px(16))

	# ---- scrolling: thin, quiet bars ----
	var grab := box(BORDER, 999)
	for sb_type in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, box(Color(0, 0, 0, 0), 0))
		t.set_stylebox("scroll_focus", sb_type, box(Color(0, 0, 0, 0), 0))
		t.set_stylebox("grabber", sb_type, grab)
		t.set_stylebox("grabber_highlight", sb_type, grab)
		t.set_stylebox("grabber_pressed", sb_type, box(FAINT, 999))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	t.set_constant("separation", "VBoxContainer", px(12))
	t.set_constant("separation", "HBoxContainer", px(10))
	_theme = t
	return t


static func _label_var(t: Theme, name: String, size: int, color: Color, bold: bool) -> void:
	t.set_type_variation(name, "Label")
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, color)
	if bold:
		t.set_font("font", name, bold_font())


static func _button_styles(t: Theme, type: String, bg: Color, bg_hi: Color, border: Color, fg: Color, radius: float) -> void:
	var n := box(bg, radius, border, 2, 16, 10)
	var h := box(bg_hi, radius, border, 2, 16, 10)
	var d := box(bg.darkened(0.25) if bg.a > 0 else bg, radius, border.darkened(0.3), 2, 16, 10)
	t.set_stylebox("normal", type, n)
	t.set_stylebox("hover", type, h)
	t.set_stylebox("pressed", type, h)
	t.set_stylebox("hover_pressed", type, h)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	t.set_stylebox("disabled", type, d)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		t.set_color(c, type, fg)
	t.set_color("font_disabled_color", type, Color(fg, 0.45))
	t.set_color("icon_normal_color", type, fg)
	t.set_color("icon_pressed_color", type, fg)
	t.set_color("icon_hover_color", type, fg)


static func _button_var(t: Theme, name: String, bg: Color, bg_hi: Color, border: Color, fg: Color, radius: float) -> void:
	t.set_type_variation(name, "Button")
	_button_styles(t, name, bg, bg_hi, border, fg, radius)


static func _panel_var(t: Theme, name: String, sb: StyleBox) -> void:
	t.set_type_variation(name, "PanelContainer")
	t.set_stylebox("panel", name, sb)
