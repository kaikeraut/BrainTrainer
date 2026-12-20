extends RefCounted

const LEVELS := [[3,2,6], [4,2,8], [5,3,9], [6,3,12], [7,4,16], [8,4,16], [9,5,20], [10,5,24]]
const WORDS := {
	"Fruit": "Apple Mango Pear Peach Grape Melon Plum Kiwi Papaya Guava Lemon Fig",
	"Vegetables": "Carrot Beet Peas Onion Yam Radish Corn Potato Turnip Leek Kale Celery",
	"Mammals": "Tiger Lion Horse Goat Rabbit Bear Zebra Fox Wolf Panda Deer Camel",
	"Birds": "Eagle Owl Crow Swan Robin Parrot Crane Finch Goose Duck Hawk Dove",
	"Vehicles": "Bus Car Train Van Taxi Truck Jeep Tram Boat Plane Bike Ferry",
	"Tools": "Saw Drill Hammer Pliers Axe Wrench Rake Spade File Chisel Clamp Hoe",
	"Furniture": "Desk Chair Table Sofa Bed Stool Shelf Bench Couch Cot Dresser Crib",
	"Colours": "Red Blue Pink Yellow Green Purple Black White Grey Brown Teal Violet",
	"Clothes": "Shirt Skirt Coat Jeans Dress Scarf Socks Pants Vest Jacket Shorts Cap",
	"Countries": "India Japan Spain Italy Chile Egypt Kenya Peru China Brazil France Nepal",
}

static func generate(d: Dictionary, _params: Dictionary, rng: RandomNumberGenerator, ctx: Dictionary) -> Dictionary:
	if not ctx.has("group_queue") or ctx.group_queue.is_empty():
		ctx.group_queue = _make_set(LEVELS[int(d.stage) - 1], rng)
	return ctx.group_queue.pop_front()


static func _make_set(level: Array, rng: RandomNumberGenerator) -> Array:
	var groups := VisualMemoryShown._shuffle(WORDS.keys(), rng).slice(0, level[1])
	var seen := []
	var spare := []
	var category := {}
	for group in groups:
		var words := VisualMemoryShown._shuffle(Array(WORDS[group].split(" ")), rng)
		var label: String = "Animals" if group == "Mammals" and not groups.has("Birds") else group
		for word in words:
			category[word] = label
		seen.append(words.pop_back())
		spare.append_array(words)
	if not groups.has("Birds"):
		groups = groups.map(func(g): return "Animals" if g == "Mammals" else g)
	spare = VisualMemoryShown._shuffle(spare, rng)
	while seen.size() < level[0]:
		seen.append(spare.pop_back())
	seen = VisualMemoryShown._shuffle(seen, rng)
	var queue := []
	for i in seen.size():
		var word: String = seen[i]
		queue.append({"kind":"sort", "prompt":word, "expected":category[word], "options":groups,
			"label":"Sort · %d of %d" % [i+1, seen.size()], "item_count":1, "timeout_ms":5000})
	var choices := seen + spare.slice(0, level[2] - seen.size())
	queue.append({"kind":"recall", "prompt":"Pick every word you saw.", "expected":seen,
		"accepted":seen, "options":VisualMemoryShown._shuffle(choices, rng), "label":"Recall",
		"item_count":seen.size(), "timeout_ms":15000})
	return queue
