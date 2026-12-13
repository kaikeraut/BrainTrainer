extends Node
## Autoload "TouchScroll" (13 Dec decision): on a phone, a drag that starts anywhere
## on a scrolling page moves the page (on a card, a row, a chart or a button) and a
## tap still presses. Godot's cards (PanelContainer), buttons and plain controls keep
## a finger to themselves by default (mouse filter STOP), so a page only moved when
## the drag started in the gaps between cards. Every such control that enters a
## ScrollContainer is switched to PASS: it still gets its tap, the page gets the
## drag, and once the page starts moving Godot cancels the button's press
## (NOTIFICATION_SCROLL_BEGIN). A finger may wobble DEADZONE_MOCKUP_PX before a tap
## turns into a scroll: about Android's own touch slop (8 dp) on a phone.
## Scroll bars keep STOP, so dragging a bar does not drag the page as well.

const DEADZONE_MOCKUP_PX := 8.0


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is ScrollContainer:
		(n as ScrollContainer).scroll_deadzone = UIStyle.px(DEADZONE_MOCKUP_PX)
	elif n is Control and not (n is ScrollBar) and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP and _in_scroll(n):
		(n as Control).mouse_filter = Control.MOUSE_FILTER_PASS


func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p != null:
		if p is ScrollBar:
			return false
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
