extends RefCounted
## generator.type == "listening" (v2 item 4, 18 Dec): shared by Listening and Reading.
## A message is d.sentences sentences, each from a pattern ("Meet {name} at {place} at
## {time}.") filled from lists of names, places, times, things, days and numbers. No
## pattern, and no name, place, time, colour, thing, day or number, comes twice in one
## message, so each question has one right answer. After the message come its questions,
## one per trial, with params.choices choices: 3 for a message, 2 for the practice
## message (1 sentence), from different sentences where it can. A sentence asked about
## twice is asked without its other parts ("Who do you meet?"), so one question never
## gives away another's answer. Questions come in the order the sentences were heard.
## The first question carries the spoken lines (listen) or written lines (passage).
## Every question carries set_end, true on the message's last one, where the difficulty
## can change (DifficultyEngine.on_set). Times are read as words ("seven fifteen") and
## shown as digits ("7:15").
## ctx: queue (questions still to ask), queue_practice (they belong to the practice
## message), practice (set by TaskRunner during practice), void (set by TaskRunner when
## back dropped a question: the next question starts a new message).

const QUESTIONS := 3
const PRACTICE_QUESTIONS := 2

const NAMES := ["Ravi", "Priya", "Sam", "Anna", "Meera", "Tom", "Kabir", "Lucy", "Nina", "Omar",
	"Zara", "Ben", "Leo", "Dev", "Rosa", "Ivy", "Ella", "Farah", "Gita", "Hari", "Jay", "Uma",
	"Vikram", "Wendy", "Yash", "Chris", "Asha", "Maya", "Neil", "Kiran"]
const PLACES := ["park", "library", "bank", "station", "cafe", "market", "museum", "bakery",
	"post office", "hotel", "gym", "bus stop", "bridge", "zoo", "pool", "cinema", "bookshop",
	"garden", "temple", "playground", "hospital", "beach", "school gate", "clock tower",
	"toy shop", "fruit stall", "car park", "big tree"]
const COLOURS := ["red", "blue", "green", "yellow", "black", "white", "orange", "purple", "pink", "brown", "grey"]
const OBJECTS := ["folder", "umbrella", "box", "jacket", "notebook", "bottle", "scarf", "cap",
	"torch", "kite", "ball", "pen", "towel", "basket"]
const DAYS := ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
const HOURS := ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve"]
const MINUTES := {0: "o'clock", 15: "fifteen", 30: "thirty", 45: "forty-five"}
const NUMBERS := {"count": [2, 12], "platform": [1, 9], "room": [101, 499], "row": [1, 20]}

## say: the sentence; q: for each part that can be asked, the question, and the question
## without the sentence's other parts (when the sentence is asked about twice).
const PATTERNS := [
	{"say": "Meet {name} at {place} at {time}.", "q": {
		"name": ["Who do you meet at {place}?", "Who do you meet?"],
		"place": ["Where do you meet {name}?", "Where do you meet them?"],
		"time": ["What time do you meet {name}?", "What time do you meet them?"]}},
	{"say": "Bring {thing}.", "q": {"thing": ["What should you bring?"]}},
	{"say": "The bus leaves from {place} at {time}.", "q": {
		"place": ["Where does the bus leave from?"],
		"time": ["What time does the bus leave?"]}},
	{"say": "Call {name} before {time}.", "q": {
		"name": ["Who should you call before {time}?", "Who should you call?"],
		"time": ["By what time should you call {name}?", "By what time should you call?"]}},
	{"say": "{name} will bring {thing}.", "q": {
		"name": ["Who will bring {thing}?", "Who will bring something?"],
		"thing": ["What will {name} bring?", "What will they bring?"]}},
	{"say": "Leave {thing} at {place}.", "q": {
		"thing": ["What should you leave at {place}?", "What should you leave?"],
		"place": ["Where should you leave {thing}?", "Where should you leave it?"]}},
	{"say": "Lunch is at {place} at {time}.", "q": {
		"place": ["Where is lunch?"],
		"time": ["What time is lunch?"]}},
	{"say": "{name} is waiting at {place}.", "q": {
		"name": ["Who is waiting at {place}?", "Who is waiting?"],
		"place": ["Where is {name} waiting?", "Where are they waiting?"]}},
	{"say": "The meeting moved to {day}.", "q": {"day": ["Which day is the meeting now?"]}},
	{"say": "Buy {count} tickets for the show.", "q": {"count": ["How many tickets should you buy?"]}},
	{"say": "Ask {name} for {thing}.", "q": {
		"name": ["Who should you ask for {thing}?", "Who should you ask?"],
		"thing": ["What should you ask {name} for?", "What should you ask for?"]}},
	{"say": "The train leaves at {time} from platform {platform}.", "q": {
		"time": ["What time does the train leave?"],
		"platform": ["Which platform does the train leave from?"]}},
	{"say": "Pick up {name} from {place} on {day}.", "q": {
		"name": ["Who do you pick up from {place}?", "Who do you pick up?"],
		"place": ["Where do you pick up {name}?", "Where do you pick them up?"],
		"day": ["Which day do you pick up {name}?", "Which day do you pick them up?"]}},
	{"say": "The doctor can see you on {day} at {time}.", "q": {
		"day": ["Which day can the doctor see you?"],
		"time": ["What time can the doctor see you?"]}},
	{"say": "The party starts at {time} at {place}.", "q": {
		"time": ["What time does the party start?"],
		"place": ["Where is the party?"]}},
	{"say": "Take {thing} to {name}.", "q": {
		"thing": ["What should you take to {name}?", "What should you take?"],
		"name": ["Who should you take {thing} to?", "Who should you take it to?"]}},
	{"say": "{name} will drive you to {place}.", "q": {
		"name": ["Who will drive you to {place}?", "Who will drive you?"],
		"place": ["Where will {name} drive you?", "Where will they drive you?"]}},
	{"say": "Practice is on {day} at {time}.", "q": {
		"day": ["Which day is practice?"],
		"time": ["What time is practice?"]}},
	{"say": "Your room number is {room}.", "q": {"room": ["What is your room number?"]}},
	{"say": "Water the plants at {time}.", "q": {"time": ["What time should you water the plants?"]}},
	{"say": "{name} has the car keys.", "q": {"name": ["Who has the car keys?"]}},
	{"say": "Send the photos to {name} by {day}.", "q": {
		"name": ["Who should you send the photos to?"],
		"day": ["By which day should you send the photos?"]}},
	{"say": "Your seat is in row {row}.", "q": {"row": ["Which row is your seat in?"]}},
	{"say": "Book a table for {count} at {place}.", "q": {
		"count": ["How many people is the table for?"],
		"place": ["Where should you book the table?"]}},
	{"say": "Return the books to {place} by {day}.", "q": {
		"place": ["Where should you return the books?"],
		"day": ["By which day should you return the books?"]}},
	{"say": "{name}'s birthday is on {day}.", "q": {
		"name": ["Whose birthday is on {day}?", "Whose birthday is it?"],
		"day": ["Which day is {name}'s birthday?", "Which day is the birthday?"]}},
	{"say": "Get off the bus at {place}.", "q": {"place": ["Where should you get off the bus?"]}},
	{"say": "The film starts at {time}.", "q": {"time": ["What time does the film start?"]}},
	{"say": "Put {thing} in {name}'s bag.", "q": {
		"thing": ["What should you put in {name}'s bag?", "What should you put in the bag?"],
		"name": ["Whose bag should {thing} go in?", "Whose bag should it go in?"]}},
	{"say": "Feed the cat at {time}.", "q": {"time": ["What time should you feed the cat?"]}},
	{"say": "The shop opens at {time} on {day}.", "q": {
		"time": ["What time does the shop open?"],
		"day": ["Which day does the shop open?"]}},
	{"say": "Text {name} when you get to {place}.", "q": {
		"name": ["Who should you text when you get to {place}?", "Who should you text?"]}},
	{"say": "Buy {count} eggs at {place}.", "q": {
		"count": ["How many eggs should you buy?"],
		"place": ["Where should you buy the eggs?"]}},
]


static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var practice := bool(ctx.get("practice", false))
	var queue: Array = ctx.get("queue", [])
	if bool(ctx.get("void", false)) or bool(ctx.get("queue_practice", false)) != practice:
		queue = []   # a message cut short is not finished later: a new one starts
	ctx["void"] = false
	if queue.is_empty():
		var n := 1 if practice else clampi(int(d.get("sentences", 1)), 1, PATTERNS.size())
		queue = make_message(n, PRACTICE_QUESTIONS if practice else QUESTIONS, int(params.get("choices", 4)), rng, bool(params.get("written", false)))
		ctx["queue_practice"] = practice
	var stim: Dictionary = queue.pop_front()
	ctx["queue"] = queue
	return stim


static func make_message(n: int, q: int, choices: int, rng: RandomNumberGenerator, written := false) -> Array:
	## The questions of one new message of n sentences, in the order they are asked.
	var used := {"name": [], "initial": [], "place": [], "time": [], "colour": [], "object": [], "day": [], "number": []}
	var order: Array = range(PATTERNS.size())
	_shuffle(order, rng)
	var sentences: Array = []   # {p: pattern index, v: {part: {show, say}}}
	var askable := 0
	for i in n:
		var need := q - askable if i == n - 1 else 0   # the last sentence makes up the questions
		var pick := -1
		for j in order.size():
			var p: Dictionary = PATTERNS[order[j]]
			if (p["q"] as Dictionary).size() >= need and _fits(p, used):
				pick = j
				break
		if pick < 0:
			break
		var pi: int = order[pick]
		order.remove_at(pick)
		var vals := {}
		for part in parts_of(str(PATTERNS[pi]["say"])):
			vals[part] = _draw(part, used, rng)
		sentences.append({"p": pi, "v": vals})
		askable += (PATTERNS[pi]["q"] as Dictionary).size()
	# Which sentences are asked: one question per sentence, in a random order of the
	# sentences, then a second round when there are fewer sentences than questions.
	var idx: Array = range(sentences.size())
	_shuffle(idx, rng)
	var left := {}
	for si in idx:
		var ks: Array = (PATTERNS[sentences[si]["p"]]["q"] as Dictionary).keys()
		_shuffle(ks, rng)
		left[si] = ks
	var picks: Array = []   # [sentence index, part]
	while picks.size() < q:
		var added := false
		for si in idx:
			if picks.size() < q and not (left[si] as Array).is_empty():
				picks.append([si, (left[si] as Array).pop_front()])
				added = true
		if not added:
			break
	var per := {}
	for pk in picks:
		per[pk[0]] = int(per.get(pk[0], 0)) + 1
	picks.sort_custom(func(a, b):
		if a[0] != b[0]:
			return a[0] < b[0]
		var parts := parts_of(str(PATTERNS[sentences[a[0]]["p"]]["say"]))
		return parts.find(a[1]) < parts.find(b[1]))
	var lines: Array = []
	for s in sentences:
		lines.append(fill(str(PATTERNS[s["p"]]["say"]), s["v"], not written))
	var out: Array = []
	for i in picks.size():
		var si: int = picks[i][0]
		var part: String = picks[i][1]
		var s: Dictionary = sentences[si]
		var forms: Array = PATTERNS[s["p"]]["q"][part]
		var form: String = forms[1] if int(per[si]) > 1 and forms.size() > 1 else forms[0]
		var answer: Dictionary = s["v"][part]
		var stim := {
			"kind": "text", "text": fill(form, s["v"], false), "font_size": 44, "wrap": true,
			"expected": str(answer["show"]), "is_target": true, "item_count": 1,
			"options": _options(part, str(answer["show"]), sentences, choices, rng),
			"exposure_ms": 0, "status": "Question %d of %d" % [i + 1, picks.size()],
			"set_end": i == picks.size() - 1, "sentences": sentences.size(),
		}
		if i == 0:
			stim["passage" if written else "listen"] = lines
		out.append(stim)
	return out


static func parts_of(text: String) -> Array:
	## The parts of a pattern in order: "Meet {name} at {place}." -> [name, place]
	var out: Array = []
	var at := text.find("{")
	while at >= 0:
		var end := text.find("}", at)
		out.append(text.substr(at + 1, end - at - 1))
		at = text.find("{", end)
	return out


static func fill(text: String, vals: Dictionary, speech: bool) -> String:
	## Spoken: "seven fifteen", "the park". Written in a question: "7:15", "the park".
	for part in vals:
		var v: Dictionary = vals[part]
		var word := str(v["say"])
		if not speech and part == "time":
			word = str(v["show"])
		text = text.replace("{%s}" % part, word)
	return text


static func _kind(part: String) -> String:
	return "number" if NUMBERS.has(part) else part


static func _fits(p: Dictionary, used: Dictionary) -> bool:
	## Every part of the pattern still has a value not used in this message.
	for part in parts_of(str(p["say"])):
		if _free(part, used).is_empty():
			return false
	return true


static func _free(part: String, used: Dictionary) -> Array:
	## The values of a part not used yet in this message (things: as [colours, objects]).
	var out: Array = []
	match part:
		"name":
			out = NAMES.filter(func(x): return not used["name"].has(x))
		"place":
			out = PLACES.filter(func(x): return not used["place"].has(x))
		"time":
			for h in range(1, 13):
				for m in MINUTES:
					var t := "%d:%02d" % [h, m]
					if not used["time"].has(t):
						out.append(t)
		"thing":
			var cs := COLOURS.filter(func(x): return not used["colour"].has(x))
			var os := OBJECTS.filter(func(x): return not used["object"].has(x))
			if not cs.is_empty() and not os.is_empty():
				out = [cs, os]
		"day":
			out = DAYS.filter(func(x): return not used["day"].has(x))
		_:
			var r: Array = NUMBERS[part]
			for x in range(int(r[0]), int(r[1]) + 1):
				if not used["number"].has(x):
					out.append(x)
	return out


static func _draw(part: String, used: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	## A value not used yet in this message, and marks it used. Names prefer a first
	## letter not heard yet (Ravi and Raj sound alike).
	var free := _free(part, used)
	match part:
		"name":
			var fresh := free.filter(func(x): return not used["initial"].has(str(x).left(1)))
			var pool: Array = fresh if not fresh.is_empty() else free
			var nm := str(pool[rng.randi() % pool.size()])
			used["name"].append(nm)
			used["initial"].append(nm.left(1))
			return {"show": nm, "say": nm}
		"thing":
			var c := str(free[0][rng.randi() % (free[0] as Array).size()])
			var o := str(free[1][rng.randi() % (free[1] as Array).size()])
			used["colour"].append(c)
			used["object"].append(o)
			return _thing(c, o)
		_:
			var v = free[rng.randi() % free.size()]
			used[_kind(part)].append(v)
			return _value(part, v)


static func _value(part: String, v) -> Dictionary:
	match part:
		"place":
			return {"show": _cap(str(v)), "say": "the " + str(v)}
		"time":
			var hm := str(v).split(":")
			var h := int(hm[0])
			var m := int(hm[1])
			var spoken := "%s %s" % [HOURS[h - 1], MINUTES[m]]
			return {"show": str(v), "say": spoken}
		_:
			return {"show": str(v), "say": str(v)}


static func _thing(colour: String, object: String) -> Dictionary:
	return {"show": _cap("%s %s" % [colour, object]), "say": "the %s %s" % [colour, object]}


static func _random_show(part: String, rng: RandomNumberGenerator) -> String:
	## Any value of a part, for a wrong choice.
	match part:
		"name":
			return str(NAMES[rng.randi() % NAMES.size()])
		"place":
			return _cap(str(PLACES[rng.randi() % PLACES.size()]))
		"time":
			return "%d:%02d" % [rng.randi_range(1, 12), [0, 15, 30, 45][rng.randi() % 4]]
		"thing":
			return str(_thing(str(COLOURS[rng.randi() % COLOURS.size()]), str(OBJECTS[rng.randi() % OBJECTS.size()]))["show"])
		"day":
			return str(DAYS[rng.randi() % DAYS.size()])
		_:
			var r: Array = NUMBERS[part]
			return str(rng.randi_range(int(r[0]), int(r[1])))


static func _options(part: String, answer: String, sentences: Array, n: int, rng: RandomNumberGenerator) -> Array:
	## The answer, then the other values of this part heard in the message, then any
	## values of it; shuffled.
	var out: Array = [answer]
	var heard: Array = []
	for s in sentences:
		var v: Dictionary = s["v"]
		if v.has(part) and str(v[part]["show"]) != answer:
			heard.append(str(v[part]["show"]))
	_shuffle(heard, rng)
	for h in heard:
		if out.size() < n and not out.has(h):
			out.append(h)
	var tries := 0
	while out.size() < n and tries < 500:
		tries += 1
		var x := _random_show(part, rng)
		if not out.has(x):
			out.append(x)
	_shuffle(out, rng)
	return out


static func _cap(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
