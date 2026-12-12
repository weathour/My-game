extends RefCounted
## Formal campaign boundary. Only validated victories mutate progression.
## Campaign storage validates its own schema before loading progress.
const STORY_STATE := preload("res://scripts/campaign/campaign_story_state.gd")
const CATALOG := preload("res://scripts/content/campaigns/campaign_catalog.gd")
const GEAR := preload("res://scripts/content/equipment_catalog.gd")
const PROGRESS := preload("res://scripts/campaign/campaign_progress.gd")
const SAVES := preload("res://scripts/campaign/campaign_save.gd")
const STORY_CONDITIONS := preload("res://scripts/content/story_conditions.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const STORE := preload("res://scripts/campaign/campaign_store.gd")
const REWARDS := preload("res://scripts/campaign/reward_rules.gd")
const SUMMARY := preload("res://scripts/campaign/party_summary.gd")
signal changed
signal problem(message: String)
signal battle_requested(request: Dictionary)

const DIRECTORY := "user://chronicle_campaign_v1"
const SCHEMA := 1
const INITIAL_POOL := CONTENT.INITIAL_POOL
# Compatibility for callers inspecting the original chapter's constants.
const SEGMENTS := CATALOG.WHITE_GATE.SEGMENTS
const UNLOCKS := CATALOG.WHITE_GATE.UNLOCKS
const POST_BATTLE_STORIES := CATALOG.WHITE_GATE.POST_BATTLE_STORIES
static var EQUIPMENT: Array = CONTENT.EQUIPMENT

var characters: Dictionary = {}
var _catalog: RefCounted
var _saves: RefCounted
var campaign: Dictionary:
	get: return campaign_for(data)
var nodes: Dictionary:
	get: return campaign.nodes
var stories: Script:
	get: return campaign.stories
var data: Dictionary = {}
var entry_snapshot: Dictionary = {}
var in_battle := false
var directory := DIRECTORY
var active_attempt := ""
var reward_rng := RandomNumberGenerator.new()

func _init(catalog: RefCounted = null) -> void:
	_catalog = catalog if catalog != null else CATALOG.new()
	for character in JSON.parse_string(FileAccess.get_file_as_string("res://assets/data/chronicle/characters.json")):
		characters[character.id] = character
	_saves = SAVES.new(_catalog, characters, SCHEMA)
	_refresh_descriptions()
	reset(false)

func campaign_for(snapshot: Dictionary) -> Dictionary:
	var id: Variant = snapshot.get("campaign_id", CATALOG.DEFAULT_ID)
	return _catalog.find(id) if id is String else {}

func campaign_ids() -> Array:
	return _catalog.ids()

func switch_campaign(id: String) -> bool:
	if in_battle: return false
	var target: Dictionary = _catalog.find(id)
	if target.is_empty() or not valid(data): return false
	if id == data.campaign_id: return true
	# Park even an unclaimed draft or a post-battle scene exactly as it stands.
	# A switch and its two sets of checkpoints commit in the same atomic write.
	var previous := data
	data = previous.duplicate(true)
	PROGRESS.activate(data, target)
	return commit(previous)

func reset(persist: bool = true) -> bool:
	if in_battle: return false
	var previous := data.duplicate(true)
	data = {"schema":SCHEMA, "scope":"campaign", "campaign_id":CATALOG.DEFAULT_ID, "inactive_campaigns":{},
		"owned":{"JIA":new_character("JIA")}, "equipped":GEAR.initial_loadout(), "inventory":GEAR.initial_ids()}
	data.merge(PROGRESS.fresh(campaign))
	entry_snapshot.clear()
	active_attempt = ""
	return commit(previous) if persist else true

func new_character(id: String) -> Dictionary:
	return CONTENT.record(id, CONTENT.entry_level(id))

func commit(previous: Dictionary) -> bool:
	if not save_slot("auto"):
		data = previous
		problem.emit("未能保存行军进度，本次操作未提交。请检查存储空间或目录权限。")
		return false
	changed.emit()
	return true

func begin_campaign() -> bool:
	var previous := data.duplicate(true)
	data.started = true
	return commit(previous)

func roster() -> Array:
	var result: Array = ["JIA"]
	for id in data.party:
		if not str(id).is_empty(): result.append(id)
	return result

func assign(id: String, slot: int) -> bool:
	if in_battle or not data.pending.is_empty() or slot not in [0, 1]: return false
	if id == "JIA" or (id != "" and (not data.owned.has(id) or data.owned[id].dead)): return false
	var previous := data.duplicate(true)
	for index in 2:
		if data.party[index] == id: data.party[index] = ""
	data.party[slot] = id
	return commit(previous)

func can_reposition_party(id: String, target_slot: int, source_slot: int = -1) -> bool:
	if in_battle or not data.pending.is_empty() or target_slot not in [-1, 0, 1] or source_slot not in [-1, 0, 1]: return false
	if id == "JIA" or not data.owned.has(id) or bool(data.owned[id].dead): return false
	if source_slot >= 0 and data.party[source_slot] != id: return false
	return target_slot >= 0 or id in data.party

func reposition_party(id: String, target_slot: int, source_slot: int = -1) -> bool:
	if not can_reposition_party(id, target_slot, source_slot): return false
	var origin: int = data.party.find(id)
	if origin == target_slot: return true
	var previous := data.duplicate(true)
	if target_slot == -1:
		data.party[origin] = ""
	else:
		var displaced: String = data.party[target_slot]
		if origin >= 0: data.party[origin] = displaced
		data.party[target_slot] = id
	return commit(previous)

func equip(id: String) -> bool:
	if in_battle or not data.pending.is_empty() or id not in data.inventory: return false
	var slot := GEAR.slot_of(id)
	if slot.is_empty(): return false
	var previous := data.duplicate(true)
	data.equipped[slot] = id
	return commit(previous)

func choose_node(id: String) -> bool:
	if in_battle or not data.pending.is_empty() or id not in data.available: return false
	if awaiting_battle_story() and id != data.current: return false
	var previous := data.duplicate(true)
	if data.current != id: data.story_checkpoint = {}
	data.current = id
	return commit(previous)

func start_battle() -> Dictionary:
	if in_battle or not data.pending.is_empty() or not data.deferred_reward.is_empty() or data.current not in data.available: return {}
	var stage: Dictionary = campaign.stages.get(data.current, {}).duplicate(true)
	if stage.is_empty():
		problem.emit("这一段关卡尚在制作，当前行军进度已保留。")
		return {}
	entry_snapshot = data.duplicate(true)
	active_attempt = "%s-%s-%s" % [data.current, Time.get_ticks_usec(), randi()]
	in_battle = true
	var request := {"campaign_id":campaign.id, "attempt_id":active_attempt, "node":nodes[data.current].duplicate(true), "members":roster(),
		"completed":entry_snapshot.completed.duplicate(),
		"characters":data.owned.duplicate(true), "equipment":data.equipped.duplicate(true), "stage":stage, "seed":stage.seed}
	battle_requested.emit(request)
	return request

func abandon_battle() -> void:
	if not in_battle: return
	data = entry_snapshot.duplicate(true)
	active_attempt = ""
	in_battle = false
	entry_snapshot.clear()
	changed.emit()

func complete_battle(result: Dictionary) -> bool:
	if not in_battle or result.get("attempt_id", "") != active_attempt or result.get("outcome") != "victory": return false
	if data.last_result == active_attempt or not result.get("characters") is Dictionary: return false
	var updated_roster: Dictionary = data.owned.duplicate(true)
	for member in roster():
		if not SAVES.record_shape(member, result.characters.get(member)): return false
		updated_roster[member] = result.characters[member]
	var bonuses := CONTENT.owned_bonuses(updated_roster)
	for member in roster():
		if not SAVES.valid_record(member, result.characters[member], bonuses, data.equipped): return false
	if result.characters.JIA.dead or result.characters.JIA.hp <= 0: return false
	var previous := entry_snapshot.duplicate(true)
	var id: String = data.current
	STORY_STATE.defaults(data)
	# Actual entrants survive auxiliary death/removal and are committed with victory.
	var entrants: Array = ["JIA"]
	for member in entry_snapshot.party:
		if member != "": entrants.append(member)
	data.battle_story_contexts[id] = entrants
	for member in roster(): data.owned[member] = result.characters[member].duplicate(true)
	for index in 2:
		var member: String = data.party[index]
		if member != "" and data.owned[member].dead: data.party[index] = ""
	if result.get("equipment_elite", false):
		for item in GEAR.reward_ids():
			if item not in data.inventory: data.inventory.append(item); break
	var extra: bool = result.get("card_elite", false)
	data.last_result = active_attempt
	data.log.append("%s · 击破%d · %.1f秒%s" % [nodes[id].name, result.get("kills", 0), result.get("elapsed", 0), " · 速胜经验" if result.get("fast_clear", false) else ""])
	in_battle = false
	if id == campaign.final_stage and not campaign.epilogue.is_empty():
		data.deferred_reward = {"id":id, "extra":extra}
		advance(id)
	elif id in campaign.post_battle_stories:
		# A won battle waits for its authored scene before unlocking the pool and
		# generating a concrete reward. The victory cannot be replayed meanwhile.
		data.deferred_reward = {"id":id, "extra":extra}
		data.available = [id]
		data.story_checkpoint = {}
	else:
		unlock(id)
		if not make_reward(id, extra): data = previous; in_battle = true; return false
	if not commit(previous):
		in_battle = true
		return false
	active_attempt = ""
	entry_snapshot.clear()
	return true

func save_story_checkpoint(event_id: String, line_id: String) -> bool:
	if in_battle or not data.pending.is_empty() or line_id.is_empty(): return false
	if event_id != data.current or event_id not in data.available or event_id not in nodes: return false
	if not event_available(event_id): return false
	var previous := data.duplicate(true)
	STORY_STATE.defaults(data)
	if not data.story_contexts.has(event_id): data.story_contexts[event_id] = _initial_story_context(event_id)
	if not stories.has_line(story_event(event_id), line_id): data = previous; return false
	data.story_checkpoint = {"event":event_id, "line":line_id}
	return commit(previous)

func _initial_story_context(id: String) -> Dictionary:
	# A pre-feature in-progress save has already entered its base scene.
	# Never invent a historical reaction from its later/current inventory.
	if data.get("story_checkpoint", {}).get("event") == id: return {"reactions":[]}
	return stories.select_context(id, data)

func story_event(id: String, replay: bool = false) -> Dictionary:
	var event: Dictionary = stories.for_node(nodes[id]) if nodes.has(id) else stories.optional_events().get(id, {})
	var contexts: Dictionary = data.get("story_contexts", {})
	# Completed old scenes without historical context deliberately contain base lines only.
	var context: Dictionary = contexts.get(id, {}) if replay or contexts.has(id) else _initial_story_context(id)
	return stories.resolved(event, context)

func optional_story_available(id: String) -> bool:
	return _can_read(id, stories.optional_events())

func _can_read(id: String, catalog: Dictionary) -> bool:
	if not catalog.has(id) or id in data.get("optional_story_read", []): return false
	if data.get("optional_story_checkpoints", {}).has(id): return true
	return STORY_CONDITIONS.matches(catalog[id].get("conditions", {}), data)

func can_read_optional_story() -> bool:
	return not in_battle and data.pending.is_empty() and data.deferred_reward.is_empty()

func available_optional_stories() -> Array[String]:
	var result: Array[String] = []
	var catalog: Dictionary = stories.optional_events()
	for id in catalog:
		if _can_read(id, catalog): result.append(id)
	return result

func read_optional_stories() -> Array:
	return data.get("optional_story_read", []).duplicate()

func save_optional_story_checkpoint(event_id: String, line_id: String) -> bool:
	if not can_read_optional_story() or not optional_story_available(event_id): return false
	var previous := data.duplicate(true)
	STORY_STATE.defaults(data)
	if not data.story_contexts.has(event_id): data.story_contexts[event_id] = _initial_story_context(event_id)
	if not stories.has_line(story_event(event_id), line_id): data = previous; return false
	data.optional_story_checkpoints[event_id] = line_id
	return commit(previous)

func complete_optional_story(id: String) -> bool:
	if not can_read_optional_story() or not optional_story_available(id): return false
	var previous := data.duplicate(true)
	STORY_STATE.defaults(data)
	if not data.story_contexts.has(id): data.story_contexts[id] = _initial_story_context(id)
	data.optional_story_read.append(id)
	data.optional_story_checkpoints.erase(id)
	return commit(previous)

func available_story_lore() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry in stories.lore().values():
		if STORY_CONDITIONS.matches(entry.get("conditions", {}), data): result.append(entry.duplicate(true))
	return result

func resolve_event() -> bool:
	if in_battle or not data.pending.is_empty(): return false
	var id: String = data.current
	if not event_available(id): return false
	var previous := data.duplicate(true)
	STORY_STATE.defaults(data)
	if not data.story_contexts.has(id): data.story_contexts[id] = _initial_story_context(id)
	unlock(id)
	if awaiting_battle_story():
		var won: Dictionary = data.deferred_reward.duplicate()
		data.deferred_reward.clear()
		data.story_checkpoint = {}
		if not make_reward(id, won.extra): data = previous; return false
		return commit(previous)
	var recruit: String = campaign.recruits.get(id, "")
	if not recruit.is_empty() and not data.owned.has(recruit):
		data.owned[recruit] = new_character(recruit)
		if campaign.recruit_log.has(id): data.log.append(campaign.recruit_log[id])
	if nodes[id].kind == "spring" or id == campaign.epilogue:
		for member in data.owned:
			data.owned[member].hp = resource_max(member, "hp")
			data.owned[member].mp = resource_max(member, "mp")
			data.owned[member].dead = false
	if data.get("story_checkpoint", {}).get("event", "") == id: data.story_checkpoint = {}
	advance(id)
	if not data.deferred_reward.is_empty():
		var deferred: Dictionary = data.deferred_reward.duplicate()
		data.deferred_reward.clear()
		if not make_reward(deferred.id, deferred.extra): data = previous; return false
	return commit(previous)

func awaiting_battle_story() -> bool:
	return SAVES.awaiting_battle_story(data, campaign)

func event_available(id: String) -> bool:
	if in_battle or not data.pending.is_empty() or id not in data.available or id not in nodes: return false
	return nodes[id].kind in ["event", "spring"] or (id == data.current and awaiting_battle_story())

func is_story_node(id: String) -> bool:
	return nodes.has(id) and (nodes[id].kind in ["event", "spring"] or id in campaign.post_battle_stories)

func unlock(id: String) -> void:
	for card in campaign.unlocks.get(id, []):
		if card not in data.pool: data.pool.append(card)

func advance(id: String) -> void:
	if id not in data.completed:
		data.completed.append(id)
		data.log.append(nodes[id].name)
	data.available = nodes[id].next.duplicate()
	if data.available.is_empty():
		data.finished = true
	else:
		data.current = data.available[0]

func make_reward(id: String, extra: bool) -> bool:
	if in_battle or not data.pending.is_empty() or not data.deferred_reward.is_empty() or id not in campaign.battle_order: return false
	var draft := REWARDS.for_progress(data, campaign, characters, id, extra, reward_rng)
	if draft.is_empty():
		problem.emit("已解锁卡池不足以生成本关奖励，进度保留。")
		return false
	data.pending = draft
	data.reward_index += 1
	return true

func select_card(id: String) -> bool:
	if data.pending.is_empty() or id not in data.pending.candidates: return false
	var previous := data.duplicate(true)
	if id in data.pending.selected: data.pending.selected.erase(id)
	elif data.pending.selected.size() < int(data.pending.picks): data.pending.selected.append(id)
	else: return false
	return commit(previous)

func claim_reward() -> bool:
	if data.pending.is_empty() or data.pending.selected.size() != int(data.pending.picks): return false
	var previous := data.duplicate(true)
	for id in data.pending.selected:
		if data.owned.has(id):
			data.owned[id].level += 1
		else: data.owned[id] = new_character(id)
	# All selected cards contribute before filling newly joined/upgraded bodies.
	# Unchanged bodies keep their resources; dead duplicate cards stay dead.
	for id in data.pending.selected:
		if not data.owned[id].dead:
			data.owned[id].hp = resource_max(id, "hp")
			data.owned[id].mp = resource_max(id, "mp")
	var id: String = data.pending.node
	data.pending.clear()
	if id not in data.completed: advance(id)
	return commit(previous)

func save_slot(slot: String) -> bool:
	var snapshot := entry_snapshot if in_battle else data
	if not valid(snapshot): return false
	return STORE.write(directory, slot, snapshot, valid)

func read_slot(slot: String) -> Dictionary:
	return STORE.read(directory, slot, valid, _saves.normalize)

func load_slot(slot: String) -> bool:
	if in_battle: return false
	var snapshot := read_slot(slot)
	if snapshot.is_empty():
		problem.emit("该行军档为空或内容损坏，当前进度保留。")
		return false
	var previous := data.duplicate(true)
	data = snapshot
	in_battle = false
	entry_snapshot.clear()
	return commit(previous)

func valid(value: Variant) -> bool:
	return _saves.valid(value)

func resource_max(id: String, stat: String) -> float:
	if id not in CONTENT.IDS: return 100.0
	var level: int = int(data.owned[id].level) if data.owned.has(id) else CONTENT.entry_level(id)
	return float(CONTENT.attributes(id, level, CONTENT.owned_bonuses(data.owned), data.equipped)[stat])

func display_stats(id: String) -> Array:
	if id not in CONTENT.IDS: return ["此人物能力尚未制作。"]
	var level: int = int(data.owned[id].level) if data.owned.has(id) else CONTENT.entry_level(id)
	var stats := CONTENT.attributes(id, level, CONTENT.owned_bonuses(data.owned), data.equipped)
	var result: Array = []
	var names := {"hp":"生命上限", "mp":"魔法上限", "attack":"攻击", "armor":"防御", "speed":"攻击速度", "move":"移动速度", "regen":"魔法回复"}
	for key in names: result.append("%s %.2f" % [names[key], stats[key]])
	if data.owned.has(id): result.append("经验 %.1f / %.0f" % [data.owned[id].xp, CONTENT.xp_required(level)])
	return result

func party_summary() -> Dictionary:
	return SUMMARY.build(data, characters)

func battle_available(id: String) -> bool:
	return id in campaign.battle_order and not campaign.stages[id].is_empty()

func _refresh_descriptions() -> void:
	for id in characters:
		if id not in CONTENT.IDS:
			characters[id].front = "设计预览 · 尚未实装\n" + characters[id].front
			continue
		var def := CONTENT.definition(id)
		characters[id].level = CONTENT.entry_level(id)
		characters[id].skills = []
		for ability in def.manual: characters[id].skills.append("%s · Lv.%d · %d魔法" % [ability.title, ability.unlock_level, ability.mana_cost])
		characters[id].back = def.back_text
		characters[id].owned = def.owned_text
		characters[id].front = CONTENT.ability_description(CONTENT.basic(id, {}), characters[id].level)
		var trait_text := CONTENT.trait_description(id)
		if not trait_text.is_empty(): characters[id].front += "\n" + trait_text
