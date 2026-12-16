class_name HowToCards
extends Control
## How to play (round 8, 15 Dec, mockup 6): one game's 4 picture cards, shown
## the first time each person meets the game (assessments too) and from "How to
## play" on its rules page. Fills the game screen's page area, the same area as
## the rules page, below the session's top bar; it draws its own ground.
## Each card: "How to play · n of 4", the game's tile and name, a card with the
## picture and the words, page dots, Back and Next; "Got it" on card 4 emits
## finished. First showing: no Skip (mockup 6, choice B). Shown again: "Skip" at
## the right of the top line also emits finished.
## Words: data/howto_cards.json. Pictures: HowToPictures.

signal finished

static var auto := true   # the first-time cards before the rules page; tests that press through the rules page themselves turn it off

const WORDS_PATH := "res://data/howto_cards.json"
const CARDS := 4
const DEFAULT_STEPS := 2   # Dual N-Back starts at 2 steps (mockup 6, note 6)

static var _games: Dictionary = {}

var task_id := ""
var ctx: Dictionary = {}
var first_time := true
var index := 0
var skipped := false   # true when Skip ended it

var _words: PackedStringArray
var _eyebrow: Label
var _pic_slot: VBoxContainer
var _caption: Label
var _dots: _PageDots
var _scroll: ScrollContainer
var _back: Button
var _next: Button
var _skip: Button
var _done := false


func _init(p_task_id: String = "", p_ctx: Dictionary = {}, p_first_time: bool = true) -> void:
	task_id = p_task_id
	ctx = p_ctx
	first_time = p_first_time
	_words = words(task_id, ctx)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build()
	_show(0)


# ---- words ----

static func has_cards(id: String) -> bool:
	return (_all_words().get(id, []) as Array).size() == CARDS


static func words(id: String, p_ctx: Dictionary = {}) -> PackedStringArray:
	## The game's 4 cards' words, placeholders filled.
	var out := PackedStringArray()
	var list: Array = _all_words().get(id, [])
	if list.size() != CARDS:
		push_error("HowToCards: %s needs %d cards in %s" % [id, CARDS, WORDS_PATH])
	for i in CARDS:
		out.append(fill(str(list[i]) if i < list.size() else "", p_ctx))
	return out


static func fill(text: String, p_ctx: Dictionary) -> String:
	## {steps}: the player's number of steps in Dual N-Back (mockup 6, note 6), and
	## the word after it agrees: "2 squares back", "1 square back".
	if not text.contains("{steps}"):
		return text
	var n := int(p_ctx.get("steps", DEFAULT_STEPS))
	if n == 1:
		var plural := RegEx.create_from_string("\\{steps\\}(\\s+)(\\w+?)s\\b")
		text = plural.sub(text, "1${1}${2}", true)
	return text.replace("{steps}", str(n))


static func _all_words() -> Dictionary:
	if _games.is_empty():
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH))
		if typeof(parsed) == TYPE_DICTIONARY:
			_games = parsed.get("games", {})
		else:
			push_error("HowToCards: cannot read %s" % WORDS_PATH)
	return _games


# ---- the page ----

func _build() -> void:
	var bg := PanelContainer.new()
	bg.theme_type_variation = "Screen"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()   # the rules page's margins (presentation_base)
	m.add_theme_constant_override("margin_left", UIStyle.px(20))
	m.add_theme_constant_override("margin_right", UIStyle.px(20))
	m.add_theme_constant_override("margin_top", UIStyle.px(14))
	m.add_theme_constant_override("margin_bottom", UIStyle.px(24))
	bg.add_child(m)
	var col := UI.vbox(14)
	m.add_child(col)
	_scroll = ScrollContainer.new()   # short screens or long words: the card scrolls, the buttons stay
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	var body := UI.vbox(14)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(body)

	_eyebrow = UI.label("", "Eyebrow")
	body.add_child(_eyebrow)
	if not first_time:
		_skip = UI.button("Skip", "TextLink", 44, _on_skip)
		_skip.add_theme_font_size_override("font_size", UIStyle.px(15))
		var sb := StyleBoxEmpty.new()
		sb.content_margin_left = UIStyle.px(12)
		sb.content_margin_right = 0
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			_skip.add_theme_stylebox_override(st, sb)
		# on the top line's right, centred on it, without moving anything (44 px to tap)
		_skip.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_skip.grow_vertical = Control.GROW_DIRECTION_BOTH
		_skip.offset_top = -UIStyle.px(22)
		_skip.offset_bottom = UIStyle.px(22)
		_eyebrow.add_child(_skip)

	var head := UI.hbox(12)
	var tile := GameTile.make(task_id, 48)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tile)
	var spec: TaskSpec = Tasks.get_spec(task_id)
	var title := UI.label(spec.display_name if spec != null else task_id.capitalize(), "Title", true)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	body.add_child(head)

	var card := UI.card(body, "Card", 14)
	_pic_slot = UI.vbox(0)
	card.add_child(_pic_slot)
	_caption = UI.label("", "Body", true)
	_caption.add_theme_font_size_override("font_size", UIStyle.px(17))
	card.add_child(_caption)

	_dots = _PageDots.new()
	body.add_child(_dots)

	var row := UI.hbox(12)
	_back = UI.button("Back", "GhostButton", 56, _on_back)
	_back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_back.add_theme_font_size_override("font_size", UIStyle.px(17))
	row.add_child(_back)
	_next = UI.primary("Next", _on_next)
	row.add_child(_next)
	col.add_child(row)


func _show(i: int) -> void:
	index = clampi(i, 0, CARDS - 1)
	_eyebrow.text = "How to play · %d of %d" % [index + 1, CARDS]
	for c in _pic_slot.get_children():
		_pic_slot.remove_child(c)
		c.queue_free()
	_pic_slot.add_child(HowToPictures.make(task_id, index, ctx))
	_caption.text = _words[index]
	_dots.current = index
	_dots.queue_redraw()
	# card 1: Back keeps its place but is not there (mockup 6: visibility hidden)
	var first := index == 0
	_back.modulate.a = 0.0 if first else 1.0
	_back.disabled = first
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE if first else Control.MOUSE_FILTER_STOP
	_next.text = "Got it" if index == CARDS - 1 else "Next"
	_scroll.scroll_vertical = 0


func _on_back() -> void:
	if index > 0:
		_show(index - 1)


func _on_next() -> void:
	if index < CARDS - 1:
		_show(index + 1)
	else:
		_finish()


func _on_skip() -> void:
	skipped = true
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()


# ---- page dots: 4 dots, 8 px, 8 px apart (mockup 6) ----

class _PageDots extends Control:
	var current := 0

	func _init() -> void:
		custom_minimum_size = Vector2(0, UIStyle.px(8))
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var d := float(UIStyle.px(8))
		var gap := float(UIStyle.px(8))
		var w := CARDS * d + (CARDS - 1) * gap
		var x := (size.x - w) / 2.0 + d / 2.0
		for i in CARDS:
			draw_circle(Vector2(x + i * (d + gap), size.y / 2.0), d / 2.0, UIStyle.ACCENT if i == current else UIStyle.SURFACE_HI, true, -1.0, true)
