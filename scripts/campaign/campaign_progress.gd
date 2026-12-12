extends RefCounted
## The active march remains flat for schema-1 clients. A parked march stores
## only local fields. Ownership, levels, XP and equipment have one source.
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const FIELDS := {
	"current":"", "available":[], "completed":[], "pool":[], "party":["",""],
	"pending":{}, "deferred_reward":{}, "story_checkpoint":{},
	"optional_story_read":[], "optional_story_checkpoints":{}, "story_contexts":{}, "battle_story_contexts":{},
	"log":[], "finished":false, "started":false, "reward_seed":0, "reward_index":0, "last_result":"",
}
const RESOURCES := ["hp", "mp", "dead", "cooldowns"]

static func fresh(definition: Dictionary) -> Dictionary:
	var progress := FIELDS.duplicate(true)
	progress.current = definition.start
	progress.available = [definition.start]
	progress.pool = definition.initial_pool.duplicate()
	progress.reward_seed = int(randi() & 0x7fffffff)
	return progress

static func _park(snapshot: Dictionary) -> Dictionary:
	var progress := {"resources":{}}
	for key in FIELDS: progress[key] = snapshot[key]
	for id in snapshot.owned:
		var body := {}
		for stat in RESOURCES: body[stat] = snapshot.owned[id][stat]
		progress.resources[id] = body
	return progress

static func activate(snapshot: Dictionary, definition: Dictionary) -> void:
	var inactive: Dictionary = snapshot.inactive_campaigns
	inactive[snapshot.campaign_id] = _park(snapshot)
	var progress: Dictionary
	if inactive.has(definition.id):
		progress = inactive[definition.id]
		inactive.erase(definition.id)
	else:
		progress = fresh(definition)
		progress.started = true
	snapshot.campaign_id = definition.id
	for key in FIELDS: snapshot[key] = progress[key]
	var resources: Dictionary = progress.get("resources", {})
	var bonuses := CONTENT.owned_bonuses(snapshot.owned)
	for id in snapshot.owned:
		var record: Dictionary = snapshot.owned[id]
		if resources.has(id):
			record.merge(resources[id], true)
		else:
			# First visit for this character. Never restore a previously parked body.
			var stats := CONTENT.attributes(id, record.level, bonuses, snapshot.equipped)
			record.merge({"hp":stats.hp, "mp":stats.mp, "dead":false, "cooldowns":{}}, true)
