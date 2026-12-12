extends RefCounted
## Old concrete drafts (including seven-pick-four) are checked, never rerolled.
const CATALOG := preload("res://scripts/content/campaigns/campaign_catalog.gd")

static func rules(node: String, extra: bool, final_stage: String = CATALOG.DEFAULT_FINAL_STAGE) -> Dictionary:
	var final := node == final_stage
	return {"count":7 if final else 5, "picks":(3 if final else 2) + int(extra), "important":2 if final else 0}

static func valid(pending: Dictionary, pool: Array, campaign: Dictionary, characters: Dictionary) -> bool:
	if pending.is_empty(): return true
	if not pending.get("candidates") is Array or not pending.get("selected") is Array: return false
	if pending.get("node", "") not in campaign.battle_order or not pending.get("extra") is bool: return false
	if typeof(pending.get("picks")) not in [TYPE_INT, TYPE_FLOAT]: return false
	var spec := rules(pending.node, pending.extra, campaign.final_stage)
	if pending.candidates.size() != spec.count or pending.get("picks") != spec.picks or pending.selected.size() > spec.picks: return false
	var unique := {}
	var important := 0
	for id in pending.candidates:
		if id not in pool or unique.has(id): return false
		unique[id] = true
		if characters[id].kind == "重要人物": important += 1
	if important < spec.important: return false
	for id in pending.selected:
		if not unique.erase(id): return false
	return true

static func draft(node: String, pool: Array, definitions: Dictionary, extra: bool, rng: RandomNumberGenerator,
		final_stage: String = CATALOG.DEFAULT_FINAL_STAGE) -> Dictionary:
	var spec := rules(node, extra, final_stage)
	var shuffled: Array = []
	for id in pool:
		if id not in shuffled and definitions.has(id): shuffled.append(id)
	for i in range(shuffled.size() - 1, 0, -1):
		var other := rng.randi_range(0, i)
		var value: Variant = shuffled[i]
		shuffled[i] = shuffled[other]
		shuffled[other] = value
	if shuffled.size() < spec.count: return {}
	var candidates: Array = []
	if spec.important > 0:
		for id in shuffled:
			if definitions[id].kind == "重要人物" and candidates.size() < spec.important: candidates.append(id)
		if candidates.size() < spec.important: return {}
	for id in shuffled:
		if candidates.size() == spec.count: break
		if id not in candidates: candidates.append(id)
	return {"node":node, "candidates":candidates, "selected":[], "picks":spec.picks, "extra":extra}

static func for_progress(progress: Dictionary, campaign: Dictionary, definitions: Dictionary,
		node: String, extra: bool, rng: RandomNumberGenerator) -> Dictionary:
	rng.seed = int(progress.reward_seed) + int(progress.reward_index) * 104729
	var pool: Array = progress.pool.duplicate()
	# A guaranteed recruit after a battle must not pre-empt their own event.
	for event in campaign.nodes[node].next:
		if event not in progress.completed and campaign.recruits.has(event):
			pool.erase(campaign.recruits[event])
	return draft(node, pool, definitions, extra, rng, campaign.final_stage)
