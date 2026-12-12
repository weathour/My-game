extends RefCounted
## Page history is local to the shell. No transition here can write a campaign.
const UTILITY_PAGES := ["saves", "settings", "help", "about", "music"]

var contexts := {}
var previous_page := "world"
var party_return := "route"
var party_preparation := false
var menu_return := "route"

func capture(origin: String, destination: String, started: bool, opener_name: String) -> void:
	var read_only := origin == "home" or not started or bool(contexts.get(origin, {}).get("read_only", false))
	contexts[destination] = {"return_page":origin, "opener_name":opener_name, "read_only":read_only}

func pop_utility(page: String) -> Dictionary:
	var context: Dictionary = contexts.get(page, {})
	contexts.erase(page)
	return context

func saves_read_only(page: String, started: bool) -> bool:
	return not started or bool(contexts.get("saves", {}).get("read_only", page == "home"))

func enter(origin: String, destination: String) -> void:
	if destination == "home": contexts.clear()
	if destination in ["roster", "preparation"] and origin not in ["roster", "preparation"]:
		party_return = "route" if destination == "preparation" else origin
		party_preparation = destination == "preparation"
	if destination == "preparation": party_preparation = true
	if destination in ["event", "preparation"]: previous_page = "route"
	if destination == "music" or (destination in ["roster", "saves", "settings", "journal"] and origin in ["world", "route", "home", "reward", "preparation", "event", "menu"]):
		previous_page = origin

func resume_destination(state: RefCounted, enter_event: bool) -> String:
	contexts.clear()
	var data: Dictionary = state.data
	if not data.pending.is_empty(): return "reward"
	if not data.started or data.finished: return "world"
	if state.awaiting_battle_story(): return "event"
	var checkpoint: Dictionary = data.get("story_checkpoint", {})
	if state.nodes[data.current].kind in ["event", "spring"] and (enter_event or checkpoint.get("event") == data.current):
		return "event"
	return "route"

func back_destination(page: String) -> String:
	match page:
		"roster": return party_return
		"journal": return previous_page
		"optional", "lore": return "journal"
		"event", "preparation", "failure": return "route"
		"menu": return menu_return
		_: return "home"
