extends "res://presentations/timed_choices.gd"
var entry: LineEdit
var used := {}

func instruction_extra() -> Control:
	var box := UI.vbox(5)
	box.add_child(UI.label("Practice vocabulary", "Subheading"))
	var categories: Dictionary = preload("res://engine/generators/verbal_fluency.gd").GROUPS
	for category in categories:
		box.add_child(UI.label(category + ": " + categories[category], "Small", true))
	return box

func present(stimulus: Dictionary, difficulty: Dictionary) -> int:
	if stimulus.get("reset_words", false):
		used.clear()
	var frame := await super.present(stimulus, difficulty)
	entry = LineEdit.new()
	entry.placeholder_text = "Type one category word"
	entry.custom_minimum_size.y = UIStyle.px(52)
	entry.add_theme_font_size_override("font_size", UIStyle.px(20))
	entry.text_submitted.connect(_typed)
	panel.add_child(entry)
	panel.move_child(entry, panel.get_child_count() - 2)
	panel.add_child(UI.primary("Submit word", func(): _typed(entry.text)))
	choices.hide()
	notice.text = "Use each practice word once per category."
	return frame

func _set_view(look: bool) -> void:
	super._set_view(look)
	choices.hide()

func _typed(text: String) -> void:
	if not is_accepting():
		return
	var word := text.strip_edges().to_lower()
	if word.is_empty():
		return
	var matched := text.strip_edges()
	for candidate in trial.accepted:
		if str(candidate).to_lower() == word:
			matched = str(candidate)
			break
	if used.has(word):
		notice.text = "Already used. Try another word."
		entry.clear()
		return
	if trial.accepted.has(matched):
		used[word] = true
	entry.release_focus()
	_submit([matched])

func _mark(option: Variant, correct: bool) -> void:
	if trial.options.has(option):
		super._mark(option, correct)

func sim_respond(items: Array) -> void:
	if not items.is_empty():
		_typed(str(items[0]))
