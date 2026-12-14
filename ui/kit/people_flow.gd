class_name PeopleFlow
extends RefCounted
## Where the people pages lead (13 Dec, people on one phone). The pages hand what
## they need through People.form (the person page) and People.pass_request (the
## passcode page).

const WELCOME := "res://ui/welcome.tscn"
const HOME := "res://ui/main.tscn"
const WHO := "res://ui/who.tscn"
const PASSCODE := "res://ui/passcode.tscn"
const PEOPLE := "res://ui/people.tscn"
const PERSON := "res://ui/person.tscn"


static func start_path() -> String:
	## After the launch screen or a choice: Welcome on a new phone, the one-time
	## questions for a person moved over from a single-person install, Home for the
	## person chosen, otherwise Who's playing.
	if People.count() == 0:
		return WELCOME
	if People.current_id != "":
		if People.needs_setup(People.current_id):
			People.form = {"mode": "update", "id": People.current_id}
			return PERSON
		return HOME
	return WHO


static func play(id: String) -> void:
	People.activate(id)
	UI.go_to(start_path())


static func choose(id: String) -> void:
	## A tile on Who's playing: their passcode first, if they have one.
	if People.has_passcode(id):
		People.pass_request = {"id": id, "purpose": "choose", "back": WHO}
		UI.go_to(PASSCODE)
	else:
		play(id)


static func open_page(id: String) -> void:
	## A row in Settings > People. The page opens with that person's passcode, or
	## with the owner's when the owner is playing; without a passcode it just opens.
	var me := People.current_id
	var asker := ""
	if me != "" and People.is_owner(me):
		asker = me if People.has_passcode(me) else ""
	elif People.has_passcode(id):
		asker = id
	if asker == "":
		edit(id, me)
	else:
		People.pass_request = {"id": asker, "purpose": "open", "target": id, "back": PEOPLE}
		UI.go_to(PASSCODE)


static func edit(id: String, opened_by: String) -> void:
	People.form = {"mode": "edit", "id": id, "back": PEOPLE, "opened_by": opened_by}
	UI.go_to(PERSON)


static func add(back: String) -> void:
	People.form = {"mode": "add", "back": back}
	UI.go_to(PERSON)


static func after_delete(to_people: bool) -> void:
	## Someone left. Back to the People list when someone is still playing and it
	## came from there; Who's playing when others are here; a new start when no
	## one is left.
	if to_people and People.current_id != "":
		UI.go_to(PEOPLE)
	elif People.count() > 0:
		UI.go_to(WHO)
	else:
		UI.go_to("res://ui/launch.tscn")
