class_name Voice
extends RefCounted
## v2 item 4 (18 Dec): the phone's own voice, for the Listening game. Godot's text to
## speech (DisplayServer.tts_*) uses the voice already on the phone, the one phone
## Settings > Text-to-speech > Play reads with: nothing is recorded or downloaded.
## say() reads one sentence and returns when it has ended. Where there is no voice to
## hear (headless tests, the screenshot tool), a silent stand-in waits as long instead.
## Needs the project setting audio/general/text_to_speech = true.

const VOLUME := 100              # 0 to 100 (Godot's default is 50)
const RATE := 1.0                # the phone's normal speed
const FIRST_S_PER_WORD := 0.4    # a first guess, until a sentence has been timed

static var stand_in := false        # true: silent, a timer instead of the voice
static var stand_in_speed := 1.0    # tests: below 1 makes the silent stand-in quicker
static var s_per_word := FIRST_S_PER_WORD   # learnt from the sentences read so far
static var _hub: VoiceHub = null
static var _next_id := 1
static var _stops := 0              # stop() counts up; a say() still waiting then returns


class VoiceHub extends RefCounted:
	var active := -1
	var finished := false
	var canceled := false

	func on_end(id: int) -> void:
		if active == id:
			finished = true

	func on_cancel(id: int) -> void:
		if active == id:
			canceled = true


static func silent() -> bool:
	return stand_in or DisplayServer.get_name() == "headless"


static func warm_up() -> void:
	## Wakes the phone's voice early (on the rules page), so the first sentence isn't late.
	if not silent():
		DisplayServer.tts_get_voices()


static func words(text: String) -> int:
	return maxi(1, text.split(" ", false).size())


static func estimate(sentences: Array, gap_s: float) -> float:
	## Seconds to read the whole message, at the speed learnt so far.
	var w := 0
	for s in sentences:
		w += words(str(s))
	return w * s_per_word + gap_s * maxi(0, sentences.size() - 1)


static func say(text: String, tree: SceneTree) -> bool:
	## Reads one sentence. true once it has ended, false on interruption or timeout.
	var stops := _stops
	var n := words(text)
	var t0 := Time.get_ticks_msec()
	if silent():
		var until := t0 + int(n * s_per_word * stand_in_speed * 1000.0)
		while Time.get_ticks_msec() < until:
			await tree.process_frame
			if stops != _stops:
				return false
		return true
	_hook()
	var id := _next_id
	_next_id += 1
	_hub.active = id
	_hub.finished = false
	_hub.canceled = false
	DisplayServer.tts_speak(text, "", VOLUME, 1.0, RATE, id, false)
	var limit := t0 + int((4.0 + n * s_per_word * 3.0) * 1000.0)   # never wait for ever
	var seen := false
	while true:
		await tree.process_frame
		if stops != _stops:
			return false
		if _hub.canceled:
			return false
		if _hub.finished:
			break
		if DisplayServer.tts_is_speaking():
			seen = true
		elif seen:
			break   # the voice has stopped, and no ended call came
		if Time.get_ticks_msec() > limit:
			push_warning("Voice: no end heard for \"%s\"" % text)
			stop()
			return false
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	if n >= 3 and secs > 0.3:
		s_per_word = clampf(lerpf(s_per_word, secs / n, 0.5), 0.2, 0.9)
	return true


static func stop() -> void:
	## Stops the voice at once (back, or the game's time is up).
	_stops += 1
	if not silent():
		DisplayServer.tts_stop()


static func _hook() -> void:
	if _hub != null:
		return
	_hub = VoiceHub.new()
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_ENDED, _hub.on_end)
	DisplayServer.tts_set_utterance_callback(DisplayServer.TTS_UTTERANCE_CANCELED, _hub.on_cancel)
