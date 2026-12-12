extends RefCounted
## Validate the player once, then apply the same march rules to the live and
## parked campaigns. Legacy schema-1 snapshots belong to White Gate alone.
const CATALOG := preload("res://scripts/content/campaigns/campaign_catalog.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const GEAR := preload("res://scripts/content/equipment_catalog.gd")
const PROGRESS := preload("res://scripts/campaign/campaign_progress.gd")
const REWARDS := preload("res://scripts/campaign/reward_rules.gd")
const STORY_STATE := preload("res://scripts/campaign/campaign_story_state.gd")

var _catalog: RefCounted
var _characters: Dictionary
var _schema: int

func _init(catalog: RefCounted, characters: Dictionary, schema: int) -> void:
	_catalog = catalog
	_characters = characters
	_schema = schema

func valid(value: Variant) -> bool:
	if not value is Dictionary or value.get("schema") != _schema or value.get("scope") != "campaign": return false
	if not value.get("owned") is Dictionary or not value.owned.has("JIA"): return false
	if not value.get("equipped") is Dictionary or not value.get("inventory") is Array: return false
	var slots := GEAR.slots()
	if slots.size() != value.equipped.size(): return false
	for id in value.inventory:
		if not id is String or GEAR.slot_of(id).is_empty(): return false
	for slot in slots:
		var item: Variant = value.equipped.get(slot)
		if item not in value.inventory or GEAR.slot_of(item) != slot: return false
	for id in value.owned:
		if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME] or not record_shape(id, value.owned[id]): return false
	var bonuses := CONTENT.owned_bonuses(value.owned)
	for id in value.owned:
		if not valid_record(id, value.owned[id], bonuses, value.equipped): return false
	if value.has("campaign_id") != value.has("inactive_campaigns") or value.has("resources"): return false
	var active: Variant = value.get("campaign_id", CATALOG.DEFAULT_ID)
	var inactive: Variant = value.get("inactive_campaigns", {})
	if not active is String or not inactive is Dictionary or inactive.has(active): return false
	if not _valid_progress(value, _catalog.find(active), value.owned): return false
	for key in inactive:
		var progress: Variant = inactive[key]
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or not progress is Dictionary or not progress.get("resources") is Dictionary: return false
		if not progress.has_all(PROGRESS.FIELDS.keys()) or progress.size() != PROGRESS.FIELDS.size() + 1: return false
		for id in progress.resources:
			var body: Variant = progress.resources[id]
			if not value.owned.has(id) or not body is Dictionary or body.size() != PROGRESS.RESOURCES.size(): return false
			if not body.has_all(PROGRESS.RESOURCES): return false
			var record: Dictionary = value.owned[id].duplicate()
			record.merge(body, true)
			if not valid_record(id, record, bonuses, value.equipped): return false
		if not _valid_progress(progress, _catalog.find(key), progress.resources): return false
	return true

func _valid_progress(value: Dictionary, campaign: Dictionary, bodies: Dictionary) -> bool:
	if campaign.is_empty() or not bodies.has("JIA") or bodies.JIA.dead: return false
	if not value.get("pending") is Dictionary or not value.get("deferred_reward") is Dictionary: return false
	for key in ["available","completed","pool","party","log"]:
		if not value.get(key) is Array: return false
	if not value.get("started") is bool or not value.get("finished") is bool or not value.get("last_result") is String: return false
	if value.get("current", "") not in campaign.nodes or value.party.size() != 2: return false
	for key in ["reward_seed","reward_index"]:
		if typeof(value.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value[key])) or value[key] < 0 or value[key] != int(value[key]): return false
	for id in value.party:
		if id != "" and (id == "JIA" or id not in bodies or bodies[id].dead): return false
	if value.party[0] != "" and value.party[0] == value.party[1]: return false
	for id in value.pool:
		if id not in CONTENT.IDS or id == "JIA": return false
	for id in value.available + value.completed:
		if id not in campaign.nodes: return false
	var checkpoint: Variant = value.get("story_checkpoint", {})
	if not checkpoint is Dictionary: return false
	if not checkpoint.is_empty():
		if checkpoint.size() != 2 or not checkpoint.get("event") is String or not checkpoint.get("line") is String: return false
		if checkpoint.line.is_empty() or checkpoint.event != value.current or checkpoint.event not in value.available: return false
		if not value.pending.is_empty(): return false
		if campaign.nodes[checkpoint.event].kind not in ["event","spring"] and not awaiting_battle_story(value, campaign): return false
	if not STORY_STATE.valid(value, _characters, campaign): return false
	if not REWARDS.valid(value.pending, value.pool, campaign, _characters): return false
	var deferred: Dictionary = value.deferred_reward
	if deferred.is_empty(): return true
	if not deferred.get("extra") is bool or not deferred.get("id") is String: return false
	if _legacy_reward(value, campaign): return value.pending.is_empty() or value.pending.node == deferred.id
	if not value.pending.is_empty(): return false
	if deferred.id == campaign.final_stage:
		return value.current == campaign.epilogue and deferred.id in value.completed and value.current in value.available
	return awaiting_battle_story(value, campaign)

static func awaiting_battle_story(snapshot: Dictionary, campaign: Dictionary) -> bool:
	var id: String = str(snapshot.get("deferred_reward", {}).get("id", ""))
	return id in campaign.post_battle_stories and id == snapshot.current and id in snapshot.available and id not in snapshot.completed

static func _legacy_reward(progress: Dictionary, campaign: Dictionary) -> bool:
	return progress.current == campaign.legacy_recruit_event and progress.deferred_reward.get("id") == campaign.first_stage

func normalize(value: Dictionary) -> Dictionary:
	value.schema = int(value.schema)
	if not value.has("campaign_id"):
		value.campaign_id = CATALOG.DEFAULT_ID
		value.inactive_campaigns = {}
	for record in value.owned.values():
		record.level = int(record.level)
		record.xp = roundf(float(record.xp) * 6.0) / 6.0
	if not _normalize_progress(value, _catalog.find(value.campaign_id)): return {}
	for id in value.inactive_campaigns:
		if not _normalize_progress(value.inactive_campaigns[id], _catalog.find(id)): return {}
	return value

func _normalize_progress(progress: Dictionary, campaign: Dictionary) -> bool:
	for key in ["reward_seed", "reward_index"]: progress[key] = int(progress[key])
	if not progress.pending.is_empty(): progress.pending.picks = int(progress.pending.picks)
	if not progress.has("story_checkpoint"): progress.story_checkpoint = {}
	STORY_STATE.defaults(progress)
	# Recover the old pre-recruit deferred draft without consuming live RNG.
	if _legacy_reward(progress, campaign):
		if progress.pending.is_empty():
			progress.pending = REWARDS.for_progress(progress, campaign, _characters, campaign.first_stage,
				progress.deferred_reward.extra, RandomNumberGenerator.new())
			if progress.pending.is_empty(): return false
			progress.reward_index += 1
		progress.deferred_reward.clear()
		progress.story_checkpoint.clear()
	for node in progress.completed:
		for id in campaign.unlocks.get(node, []):
			if id not in progress.pool: progress.pool.append(id)
	return true

static func record_shape(id: String, value: Variant) -> bool:
	if id not in CONTENT.IDS or not value is Dictionary: return false
	for key in ["level", "xp", "hp", "mp"]:
		if typeof(value.get(key)) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value[key])): return false
	if value.level < 1 or value.level > 9999 or value.level != int(value.level) or value.xp < 0 or value.hp < 0 or value.mp < 0: return false
	if value.xp >= CONTENT.xp_required(int(value.level)): return false
	if typeof(value.get("dead")) != TYPE_BOOL or not value.get("cooldowns") is Dictionary: return false
	if value.dead != (value.hp <= 0): return false
	for key in value.cooldowns:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME] or typeof(value.cooldowns[key]) not in [TYPE_INT, TYPE_FLOAT]: return false
		if not is_finite(float(value.cooldowns[key])) or value.cooldowns[key] < 0: return false
	return true

static func valid_record(id: String, value: Variant, bonuses: Dictionary = {}, equipment: Dictionary = {}) -> bool:
	if not record_shape(id, value): return false
	var limits := CONTENT.attributes(id, int(value.level), bonuses, equipment)
	return value.hp <= limits.hp + 0.001 and value.mp <= limits.mp + 0.001
