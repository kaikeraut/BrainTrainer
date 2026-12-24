extends RefCounted
## Stage decks store only question indices. JSON saves can turn numeric indices into floats.
static var banks := {}

static func generate(d: Dictionary, params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var game: String = params.bank
	if not banks.has(game):
		banks[game] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % game))
	var stage := int(d.stage)
	var rows: Array = banks[game][stage - 1]
	var vocabulary := game == "vocabulary"
	var decks: Dictionary = ctx.get_or_add("decks", {})
	var deck: Array = decks.get_or_add(str(stage), [])
	if deck.is_empty():
		if vocabulary:
			# Show each word once before asking for the other relation.
			var first := []
			var second := []
			for i in rows.size():
				var relation := rng.randi_range(0, 1)
				first.append(2 * i + relation)
				second.append(2 * i + 1 - relation)
			first = VisualMemoryShown._shuffle(first, rng)
			second = VisualMemoryShown._shuffle(second, rng)
			if (int(first.back()) >> 1) == (int(second.front()) >> 1):
				second.reverse()
			deck.append_array(first + second)
		else:
			deck.append_array(VisualMemoryShown._shuffle(range(rows.size() * 5), rng))
	var index := int(deck.pop_front())
	var item := _word(rows[index >> 1], index % 2) if vocabulary else _pair(rows, index)
	item.options = VisualMemoryShown._shuffle(item.options, rng)
	item.item_count = 1
	return item


static func _word(row: Array, relation: int) -> Dictionary:
	# Word, similar, opposite, definition, two unrelated choices.
	return {"kind":"word", "prompt":row[0], "expected":row[1 + relation],
		"options":[row[1], row[2], row[4], row[5]], "timeout_ms":10000,
		"label":"Find the similar word" if relation == 0 else "Find the opposite word",
		"rule":"%s means %s." % [row[0], row[3]]}


static func _pair(rows: Array, index: int) -> Dictionary:
	# Each group has five related pairs. Rotate the second pair and omit the
	# example answer so the four remaining choices share the same relationship.
	var group := floori(index / 5.0)
	var pairs: Array = rows[group][0]
	var first: Array = pairs[index % 5]
	var second: Array = pairs[(index + 1 + group) % 5]
	var options := []
	for pair in pairs:
		if pair != first:
			options.append(pair[1])
	return {"kind":"analogy", "label":"Complete the pair", "example":first,
		"prompt":second[0], "expected":second[1], "options":options, "timeout_ms":15000,
		"rule":"%s %s → %s." % [rows[group][1], second[0], second[1]]}
