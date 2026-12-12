extends RefCounted
## Local IDs (including B01, S01, etc.) are meaningful only within a campaign.
## Additional definitions can be registered on one instance without mutating the game catalog.
const WHITE_GATE := preload("res://scripts/content/chapters/white_gate/campaign.gd")
const STAGES := preload("res://scripts/content/stage_catalog.gd")
const CONTENT := preload("res://scripts/content/combat_catalog.gd")
const DEFAULT_ID := WHITE_GATE.ID
const DEFAULT_FINAL_STAGE := WHITE_GATE.FINAL_STAGE
var _definitions := {}

func _init() -> void:
	if not register(WHITE_GATE.definition()): push_error("Invalid White Gate campaign definition")

func ids() -> Array:
	return _definitions.keys()

func find(id: String) -> Dictionary:
	return _definitions.get(id, {})

func register(definition: Dictionary) -> bool:
	if not definition.has_all(["id","title","start","segments","route","stories","stages","initial_pool","final_stage"]): return false
	if not definition.id is String or definition.id.is_empty() or _definitions.has(definition.id): return false
	if not definition.route is Array or not definition.segments is Array or not definition.stages is Dictionary: return false
	if not definition.stories is Script or not _valid_pool(definition.initial_pool): return false
	var nodes := {}
	var order: Array[String] = []
	var battles: Array[String] = []
	for node in definition.route:
		if not node is Dictionary or not node.has_all(["id","kind","next","name","segment"]): return false
		if not node.id is String or node.id.is_empty() or nodes.has(node.id) or not node.next is Array: return false
		if typeof(node.segment) not in [TYPE_FLOAT,TYPE_INT] or int(node.segment) != node.segment: return false
		if int(node.segment) < 0 or int(node.segment) >= definition.segments.size(): return false
		if node.kind in ["battle", "elite", "boss"]:
			var stage: Variant = definition.stages.get(node.id)
			if not stage is Dictionary or not stage.has("seed"): return false
			battles.append(node.id)
		elif node.kind not in ["spring", "event"]: return false
		nodes[node.id] = node.duplicate(true)
		order.append(node.id)
	if not nodes.has(definition.start) or definition.final_stage not in battles: return false
	# The published order is topological. Reject unknown edges, cycles, and
	# unreachable islands before any node can become a save checkpoint.
	var reachable := {definition.start:true}
	var visited := {}
	for id in order:
		if not reachable.has(id): return false
		visited[id] = true
		for child in nodes[id].next:
			if not nodes.has(child) or visited.has(child): return false
			reachable[child] = true
	if definition.get("battle_order", battles) != battles or definition.get("first_stage", battles[0]) != battles[0]: return false
	if definition.stages.size() != battles.size() or not STAGES.validate(definition.stages, battles).is_empty(): return false
	for key in ["unlocks", "recruits", "map_lanes", "recruit_log"]:
		if not definition.get(key, {}) is Dictionary: return false
		for id in definition.get(key, {}):
			if not nodes.has(id): return false
	for pool in definition.get("unlocks", {}).values():
		if not _valid_pool(pool): return false
	for id in definition.get("recruits", {}):
		if nodes[id].kind not in ["event", "spring"] or not _valid_pool([definition.recruits[id]]): return false
	if not definition.get("post_battle_stories", []) is Array or not definition.get("epilogue", "") is String: return false
	for id in definition.get("post_battle_stories", []):
		if id not in battles or id == definition.final_stage: return false
	var legacy: Variant = definition.get("legacy_recruit_event", "")
	if legacy != "" and legacy not in definition.get("recruits", {}): return false
	var ending: String = definition.get("epilogue", "")
	if not ending.is_empty() and (nodes[definition.final_stage].next != [ending] or nodes[ending].kind != "event"): return false
	var entry := definition.duplicate(true)
	entry.erase("route")
	entry.merge({"unlocks":{}, "recruits":{}, "recruit_log":{}, "post_battle_stories":[],
		"legacy_recruit_event":"", "map_lanes":{}, "map_terrain":"", "province":"", "description":"",
		"ui_key":definition.id, "epilogue":"", "first_stage":battles[0], "battle_order":battles})
	entry.nodes = nodes
	entry.route_order = order
	_freeze(entry)
	_definitions[definition.id] = entry
	return true

static func _valid_pool(pool: Variant) -> bool:
	if not pool is Array: return false
	for id in pool:
		if id not in CONTENT.IDS or id == "JIA": return false
	return true

static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		for child in value.values(): _freeze(child)
		value.make_read_only()
	elif value is Array:
		for child in value: _freeze(child)
		value.make_read_only()
