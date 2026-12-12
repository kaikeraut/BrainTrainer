class_name StimulusView
extends Control
## Hosts one renderer chosen by stimulus.kind:
##   res://presentations/stimuli/<kind>.gd   (a Control with set_stimulus(stim: Dictionary))
## Renderers draw only what the player should see; they never read stimulus.expected.

var _renderer: Control
var _kind := ""


func show_stimulus(stim: Dictionary) -> void:
	var kind := str(stim.get("kind", "text"))
	if kind != _kind or _renderer == null:
		if _renderer:
			_renderer.queue_free()
		var script = load("res://presentations/stimuli/%s.gd" % kind)
		if script == null:
			push_error("StimulusView: no renderer for kind '%s'" % kind)
			script = load("res://presentations/stimuli/text.gd")
		_renderer = script.new()
		_renderer.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_renderer)
		_kind = kind
	_renderer.visible = true
	_renderer.set_stimulus(stim)


func clear() -> void:
	if _renderer:
		_renderer.visible = false
