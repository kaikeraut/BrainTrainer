extends "res://presentations/timed_choices.gd"
class Board extends Control:
	var state: Array
	func _init(disks: Array) -> void:
		state = disks
		custom_minimum_size.y = UIStyle.px(145)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(queue_redraw)
	func _draw() -> void:
		var height := size.y - UIStyle.px(26)
		var step := UIStyle.px(18)
		var font := UIStyle.bold_font()
		for peg in 3:
			var center := size.x * (peg + 0.5) / 3.0
			draw_line(Vector2(center, UIStyle.px(8)), Vector2(center, height), UIStyle.MUTED, UIStyle.px(3))
			draw_line(Vector2(center - size.x / 7, height), Vector2(center + size.x / 7, height), UIStyle.MUTED, UIStyle.px(3))
			draw_string(font, Vector2(center - UIStyle.px(5), size.y - UIStyle.px(3)), "ABC"[peg], HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(16), UIStyle.TEXT)
			var on_peg := []
			for disk in state.size():
				if int(state[disk]) == peg:
					on_peg.append(disk)
			on_peg.reverse()
			for level in on_peg.size():
				var disk: int = on_peg[level]
				var width := size.x / 3.5 * float(disk + 2) / (state.size() + 1)
				var top := height - step * (level + 1)
				var rect := Rect2(center - width / 2, top, width, step - UIStyle.px(2))
				draw_rect(rect, [UIStyle.ACCENT, UIStyle.PROGRESS, Color("#a99bff"), Color("#78b7ff"), Color("#ff93b5")][disk])
				draw_string(font, Vector2(center - UIStyle.px(4), top + step - UIStyle.px(5)), str(disk + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, UIStyle.px(12), UIStyle.GROUND)

func present(stimulus: Dictionary, difficulty: Dictionary) -> int:
	var frame := await super.present(stimulus, difficulty)
	prompt.text = "Move the tower to C. Which first move starts a shortest solution?"
	prompt.add_theme_font_size_override("font_size", UIStyle.px(18))
	prompt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var board := Board.new(stimulus.tower_state)
	panel.add_child(board)
	panel.move_child(board, 1)
	return frame
