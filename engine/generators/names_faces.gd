class_name NamesFaces
extends RefCounted

const NAMES := ["Meera", "Kabir", "Leela", "Dev", "Tara", "Rohan", "Noor", "Vikram", "Asha", "Neel", "Jaya", "Arun"]
const FACTS := ["Plays the violin", "Grows tomatoes", "Collects stamps", "Runs marathons", "Bakes bread", "Plays chess", "Makes pottery", "Keeps a diary", "Flies kites", "Swims in lakes", "Writes poems", "Builds toy trains"]

static func count(stage: int) -> int:
	return [4, 4, 6, 8][stage - 1]

static func trials(stage: int) -> int:
	return count(stage) * (1 if stage == 1 else 2)

static func shuffled(items: Array, rng: RandomNumberGenerator) -> Array:
	var result := items.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = result[i]
		result[i] = result[j]
		result[j] = tmp
	return result

static func recall_order(ids: Array, rng: RandomNumberGenerator) -> Array:
	var result := shuffled(ids, rng)
	if result.front() == ids.back():
		result.push_back(result.pop_front())
	if result == ids:
		result.push_back(result.pop_front())
	return result

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	var stage := int(d.stage)
	var n := count(stage)
	var at := int(ctx.get("block", {}).get("at", ctx.get("index", 0))) % trials(stage)
	if not ctx.has("group") or (at == 0 and not ctx.get("void", false)):
		var ids := shuffled(range(NAMES.size()), rng)
		var facts := shuffled(FACTS, rng)
		var names := [shuffled([0, 2, 4, 6, 8, 10], rng), shuffled([1, 3, 5, 7, 9, 11], rng)]
		var group := []
		for i in n:
			group.append({"face": ids[i], "name": NAMES[names[ids[i] % 2].pop_back()], "fact": facts[i]})
		ctx.group = group
		var order := recall_order(range(n), rng)
		ctx.order = order + recall_order(order, rng)
	ctx.index = at + 1
	ctx.void = false
	var person: Dictionary = ctx.group[ctx.order[at]]
	var key := "name" if at < n else "fact"
	var pool := []
	for other in ctx.group:
		if other != person:
			pool.append(other[key])
	var options := shuffled(pool, rng).slice(0, 3)
	options.append(person[key])
	var stim := {"kind": "face", "face": person.face, "person": person, "key": key,
		"expected": person[key], "options": shuffled(options, rng), "is_target": true, "item_count": 1,
		"next": "See results" if at + 1 == trials(stage) else ("Recall facts" if at + 1 == n else "Next face"),
		"status": "Recall %ss · %d of %d" % [key, at % n + 1, n], "exposure_ms": 0}
	if at == 0:
		stim.meet = ctx.group
		stim.facts = stage > 1
	return stim
