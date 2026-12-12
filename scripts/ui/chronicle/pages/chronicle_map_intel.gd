extends RefCounted
## Read-only view of one march. Inspection and scrolling never move the frontier.
var notes: Dictionary
var report := ""
var headline := ""
var location := ""
var sites := {}
var completed: Array
var fork := false

func _init(state: RefCounted) -> void:
	notes = state.campaign.get("map_notes", {})
	var data: Dictionary = state.data
	completed = data.completed
	var current: String = state.nodes[data.current].name
	headline = state.campaign.title
	report = state.campaign.description
	for item: Array in notes.get("reports", []):
		if item[0] == "" or item[0] in completed:
			headline = item[1]
			report = item[2]
	for key in notes.get("site_states", {}):
		sites[key] = notes.site_states[key] in completed
	fork = data.available.size() > 1 and data.pending.is_empty() and data.deferred_reward.is_empty()
	if not data.pending.is_empty():
		location = state.nodes[data.pending.node].name + "  ·  待选卡"
	elif data.finished:
		location = "战役告捷"
	elif state.awaiting_battle_story():
		location = current + "  ·  待续剧情"
	elif fork:
		var last: String = state.nodes[completed.back()].name if not completed.is_empty() else state.campaign.title
		location = last + "  ·  前路待选"
	elif data.story_checkpoint.get("event") == data.current:
		location = current + "  ·  待读"
	else:
		location = "下一站　" + current

func effect(id: String) -> String:
	var outcomes: Dictionary = notes.get("effects", {}).get(id, {})
	for cause in outcomes:
		if cause in completed: return outcomes[cause]
	return ""

func comment(id: String, speaker: String, state: String) -> String:
	if state != "available": return ""
	var lines: Dictionary = notes.get("voices", {}).get(speaker, {})
	return lines.get(id, notes.get("aside", {}).get(speaker, ""))

static func invitations(state: RefCounted, speaker: String) -> Array[String]:
	var list: Array[String] = []
	if not state.can_read_optional_story(): return list
	var catalog: Dictionary = state.stories.optional_events()
	var others: Array[String] = []
	for id: String in state.available_optional_stories():
		if state.data.get("optional_story_checkpoints", {}).has(id):
			list.push_front(id)
		elif speaker in catalog[id].get("character_ids", []):
			list.append(id)
		else:
			others.append(id)
	list.append_array(others)
	for id in state.read_optional_stories():
		if catalog.has(id): list.append(id)
	return list
