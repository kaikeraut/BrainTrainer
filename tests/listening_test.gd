extends Node

const Generator = preload("res://engine/generators/listening.gd")
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", label)

func _ready() -> void:
	run.call_deferred()

func run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 427
	var spec := Tasks.get_spec("listening")
	var d := spec.start_difficulty()
	var engine := DifficultyEngine.new(spec, d.duplicate())
	engine.on_set(0)
	check(engine.d.sentences == 3, "perfect set adds one")
	engine.on_set(1)
	check(engine.d.sentences == 3, "one miss holds")
	engine.on_set(2)
	check(engine.d.sentences == 2, "two misses shorten")
	var ctx := {"practice": true}
	for i in 2:
		var p := Generator.generate(d, {}, rng, ctx)
		check(p.sentences == 1 and p.set_end == (i == 1), "one practice sentence, two questions")
	ctx.practice = false
	Generator.generate(d, {}, rng, ctx)
	ctx["void"] = true
	for n in range(1, 31):
		d.sentences = n
		for sample in 10:
			for i in 3:
				var item := Generator.generate(d, {}, rng, ctx)
				check(item.sentences == n and item.has("listen") == (i == 0) and item.set_end == (i == 2), "message boundaries at %d" % n)
				var choices := {}
				for option in item.options:
					choices[option] = true
				check(choices.size() == 4 and item.options.count(item.expected) == 1, "four distinct answers")
				check(not item.text.contains("{"), "question filled")
				for line in item.get("listen", []):
					check(not line.contains("{"), "sentence filled")
	var hub := Voice.VoiceHub.new()
	hub.active = 2
	hub.on_end(1)
	hub.on_cancel(2)
	check(hub.canceled and not hub.finished, "late completion cannot mask cancellation")
	Voice.stand_in = true
	Voice.stop.call_deferred()
	check(not await Voice.say("Stop this message", get_tree()), "stop interrupts playback")
	Voice.stand_in = false
	if failures == 0:
		print("ALL PASSED")
	get_tree().quit(1 if failures else 0)
